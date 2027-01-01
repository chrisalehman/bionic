// The edge where the harness's messages come in: what is malformed is refused there and reaches no handler, and the protocol keeps
// its rules and its limits.
import "./preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { LIMITS } from "../payload/ts/claude-code/limits.ts";
import { type Answer, type IncomingCall, type Offered, readJson, serve, type Service } from "../payload/ts/claude-code/protocol.ts";
import { parseId } from "../payload/ts/core/ids.ts";
import { EVENT_NAMES } from "../payload/ts/events/table.ts";
import { ROOT } from "../tools/ts/sandbox.ts";
import { sources } from "./shape/sources.ts";

/** The test runner's and the language's own, which have no type for what they give back. */
const matching: (pattern: RegExp) => unknown = expect.stringMatching;
const prototypeOf: (of: object) => unknown = Object.getPrototypeOf;
const bytes = (text: string): Uint8Array<ArrayBuffer> => new TextEncoder().encode(text);
const line = (message: unknown): string => `${JSON.stringify(message)}\n`;

const OFFERED: readonly Offered[] = [
  { name: "setup_version", description: "Says the version.", arguments: { type: "object", properties: {} }, offered: "at-once" },
  { name: "run_status", description: "Says where a run stands.", arguments: { type: "object" }, offered: "on-demand" },
  { name: "before_shell_command", description: "An event entrance.", arguments: { type: "object" }, offered: "to-events" },
];

/** A call that reached the handler, held until the test answers it. */
interface Held {
  readonly call: IncomingCall;
  readonly unwanted: AbortSignal;
  readonly answer: (answer: Answer | null) => void;
  readonly fail: (fault: unknown) => void;
}
interface Timer {
  readonly seconds: number;
  readonly act: () => void;
  off: boolean;
}
interface Conversation {
  readonly send: (...parts: readonly (string | Uint8Array<ArrayBuffer>)[]) => void;
  /** The next message the core writes. */
  readonly next: () => Promise<unknown>;
  /** Waits until so many calls in all have reached the handler, and gives the last. */
  readonly reached: (count: number) => Promise<Held>;
  readonly calls: readonly Held[];
  readonly timers: readonly Timer[];
  readonly versions: readonly (string | null)[];
  readonly close: () => void;
  readonly ended: Promise<void>;
  /** Every line written and not yet taken by `next`. */
  readonly unread: readonly string[];
}

async function until(holds: () => boolean, what: string): Promise<void> {
  for (let i = 0; !holds(); i += 1) {
    if (i > 2000) throw new Error(`waited in vain for ${what}`);
    await Bun.sleep(1);
  }
}

/** The protocol on a stream of the test's own, with a clock that stands still. */
function converse(part: Partial<Service> = {}): Conversation {
  const calls: Held[] = [];
  const timers: Timer[] = [];
  const versions: (string | null)[] = [];
  const unread: string[] = [];
  const { readable, writable } = new TransformStream<Uint8Array<ArrayBuffer>, Uint8Array<ArrayBuffer>>(undefined, { highWaterMark: 1000 }, { highWaterMark: 1000 });
  const writer = writable.getWriter();
  const service: Service = {
    version: "3.0.0",
    opened: (harness) => { versions.push(harness); },
    offered: () => Promise.resolve(OFFERED),
    answer: (call, unwanted) => {
      const { promise, resolve, reject } = Promise.withResolvers<Answer | null>();
      calls.push({ call, unwanted, answer: resolve, fail: reject });
      return promise;
    },
    ...part,
  };
  const after = (seconds: number, act: () => void): (() => void) => {
    const timer: Timer = { seconds, act, off: false };
    timers.push(timer);
    return () => { timer.off = true; };
  };
  const ended = serve(readable, (text) => { unread.push(text); }, { after }, service);
  return {
    send: (...parts) => { for (const one of parts) void writer.write(typeof one === "string" ? bytes(one) : one); },
    next: async () => {
      await until(() => unread.length > 0, "a message of the core");
      const text = unread.shift() ?? "";
      expect(text).toMatch(/^[^\n]+\n$/);
      return JSON.parse(text) as unknown;
    },
    reached: async (count) => {
      await until(() => calls.length >= count, `${count} calls`);
      const last = calls.at(-1);
      if (last === undefined) throw new Error("no call");
      return last;
    },
    calls, timers, versions, ended, unread,
    close: () => { void writer.close(); },
  };
}

// The messages as Claude Code 2.1.358 was seen to send them.
const INITIALIZE = {
  method: "initialize",
  params: { protocolVersion: "2025-11-25", capabilities: { roots: { listChanged: true }, elicitation: { form: {}, url: {} } }, clientInfo: { name: "claude-code", title: "Claude Code", version: "2.1.358" } },
  jsonrpc: "2.0", id: 0,
};
const INITIALIZED = { jsonrpc: "2.0", method: "notifications/initialized" };
const OPENED = { jsonrpc: "2.0", id: 0, result: { protocolVersion: "2025-11-25", capabilities: { tools: {} }, serverInfo: { name: "bionic", version: "3.0.0" } } };
const request = (id: unknown, method: string, params?: unknown): unknown => ({ jsonrpc: "2.0", id, method, params });
const call = (id: unknown, args?: unknown, name: unknown = "run_status"): unknown => request(id, "tools/call", { name, arguments: args });
const said = (id: unknown, text: unknown, isError = false): unknown => ({ jsonrpc: "2.0", id, result: { content: [{ type: "text", text }], isError } });
const refused = (id: string | number | undefined, code: number): unknown => ({ jsonrpc: "2.0", ...(id === undefined ? {} : { id }), error: { code, message: matching(/^bionic: [a-z].*\.$/) } });
const pong = (id: unknown): unknown => ({ jsonrpc: "2.0", id, result: {} });
const cancel = (requestId: unknown): unknown => ({ jsonrpc: "2.0", method: "notifications/cancelled", params: { requestId, reason: "AbortError: The operation was aborted." } });

/** A conversation past its opening exchange. */
async function open(part: Partial<Service> = {}): Promise<Conversation> {
  const talk = converse(part);
  talk.send(line(INITIALIZE), line(INITIALIZED));
  expect(await talk.next()).toEqual(OPENED);
  return talk;
}
/** Holds that the core is up, and that it wrote nothing before this answer. */
async function up(talk: Conversation, id = "still-up"): Promise<void> {
  talk.send(line(request(id, "ping")));
  expect(await talk.next()).toEqual(pong(id));
}

/** The files whose code, its comments left out, holds the form. */
const found = (files: ReadonlyMap<string, string>, form: RegExp): readonly string[] =>
  [...files].filter(([path, text]) => form.test(text.split("\n").filter((one) => !/^\s*(\/\/|\/?\*)/.test(one)).join("\n"))).map(([path]) => path);

describe("EDGE", () => {
  const ID = "toolu_01R34vKffTDHffotQY4CPKLP";
  const meta = (value: unknown): unknown => ({ name: "run_status", arguments: {}, _meta: value });

  test("a call arrives as a typed value: its tool, its arguments and its id, and no name of the protocol", async () => {
    const talk = await open();
    talk.send(line(request(1, "tools/call", { name: "run_status", arguments: { run: "a" }, _meta: { "claudecode/toolUseId": ID, progressToken: 7 } })));
    const { call: one } = await talk.reached(1);
    expect({ ...one, arguments: { ...one.arguments }, id: String(one.id) }).toEqual({ tool: "run_status", arguments: { run: "a" }, id: ID });
    expectTypeOf<IncomingCall["arguments"][string]>().toBeUnknown();

    // An event's call carries no id, and a tool that takes nothing may be called with no arguments.
    talk.send(line(call(2)));
    expect((await talk.reached(2)).call).toMatchObject({ tool: "run_status", id: null });
    expect(Object.keys(talk.calls[1]?.call.arguments ?? { none: "" })).toEqual([]);
    expect(talk.calls[1]?.call.arguments["toString"]).toBeUndefined();
  });

  const malformed: readonly (readonly [string, unknown, number])[] = [
    ["a call with no tool", request(5, "tools/call", { arguments: {} }), -32602],
    ["a tool that is no text", call(5, {}, 7), -32602],
    ["a tool whose name is empty", call(5, {}, ""), -32602],
    ["arguments that are a list", call(5, []), -32602],
    ["arguments that are text", call(5, "{}"), -32602],
    ["arguments that are null", call(5, null), -32602],
    ["a call with no parameters", request(5, "tools/call"), -32602],
    ["parameters that are a list", request(5, "tools/call", ["run_status"]), -32600],
    ["a mark that is no object", request(5, "tools/call", meta("x")), -32602],
    ["a tool call id that is no text", request(5, "tools/call", meta({ "claudecode/toolUseId": 7 })), -32602],
    ["a tool call id that is a way out of a folder", request(5, "tools/call", meta({ "claudecode/toolUseId": "../../x" })), -32602],
    ["a tool call id that is empty", request(5, "tools/call", meta({ "claudecode/toolUseId": "" })), -32602],
    ["a tool call id that is null", request(5, "tools/call", meta({ "claudecode/toolUseId": null })), -32602],
    ["another version of the envelope", { jsonrpc: "1.0", id: 5, method: "tools/call", params: { name: "run_status" } }, -32600],
    ["no version of the envelope", { id: 5, method: "tools/call", params: { name: "run_status" } }, -32600],
    ["a method that is no text", { jsonrpc: "2.0", id: 5, method: 7 }, -32600],
    ["no method", { jsonrpc: "2.0", id: 5 }, -32600],
  ];
  for (const [name, message, code] of malformed) {
    test(`${name} is refused under its own id and reaches no handler`, async () => {
      const talk = await open();
      talk.send(line(message));
      expect(await talk.next()).toEqual(refused(5, code));
      talk.send(line(call(6, {})));
      expect((await talk.reached(1)).call.tool).toBe("run_status");
      expect(talk.calls).toHaveLength(1);
    });
  }

  for (const [name, id] of [["null", null], ["a part of a number", 1.5], ["a list", [1]], ["an object", {}], ["true", true], ["a number past the whole ones", 2 ** 60]] as const) {
    test(`a request whose id is ${name} is refused with no id`, async () => {
      const talk = await open();
      talk.send(line(call(id, {})));
      expect(await talk.next()).toEqual(refused(undefined, -32600));
      await up(talk);
      expect(talk.calls).toHaveLength(0);
    });
  }

  for (const [name, text] of [["a list of messages", line([call(5, {})])], ["a text", "\"tools/call\"\n"], ["a number", "5\n"], ["null", "null\n"]] as const) {
    test(`${name} is no message and is refused`, async () => {
      const talk = await open();
      talk.send(text);
      expect(await talk.next()).toEqual(refused(undefined, -32600));
      await up(talk);
      expect(talk.calls).toHaveLength(0);
    });
  }

  test("a version of the harness that cannot be read is null, and the core opens all the same so that it can say so", async () => {
    for (const params of [undefined, {}, { clientInfo: null }, { clientInfo: [] }, { clientInfo: { version: 2 } }, { clientInfo: { version: "" } }]) {
      const talk = converse();
      talk.send(line(request(0, "initialize", params)));
      expect(await talk.next()).toEqual(OPENED);
      expect(talk.versions).toEqual([null]);
    }
    expect((await open()).versions).toEqual(["2.1.358"]);
  });

  test("what the protocol refuses holds nothing of what came in", async () => {
    const talk = await open();
    for (const message of [request("i", "marker/method"), request("i", "tools/call", { name: "run_status", arguments: "marker" }), { jsonrpc: "marker", id: "i", method: "ping" }]) talk.send(line(message));
    talk.send("marker\n");
    for (let i = 0; i < 4; i += 1) {
      const text = JSON.stringify(await talk.next());
      expect(text).toContain("bionic: ");
      expect(text).not.toContain("marker");
    }
  });

  test("one file reads the environment", () => {
    const READS_IT = /\b(?:process|Bun)\b\s*(?:\??\.\s*env\b|\[)|\benv\b[^;]*\}\s*=\s*(?:process|Bun)\b|\bimport\b[^;]*\benv\b/;
    expect(found(sources("payload/ts"), READS_IT)).toEqual(["payload/ts/system/environment.ts"]);
    for (const text of ["process.env[\"HOME\"];", "process[\"env\"];", "const { env } = process;", "import { env } from \"node:process\";", "Bun.env.HOME;"]) expect({ text, found: found(new Map([["payload/ts/domain/a.ts", `${text}\n`]]), READS_IT) }).toEqual({ text, found: ["payload/ts/domain/a.ts"] });
  });

  test("a name for a path is refused where it is no name", () => {
    expect(parseId("tool-call", ID).ok).toBe(true);
    for (const wrong of ["", ".", "..", "a/b", "a\0", "a b", "x".repeat(129)]) expect(parseId("tool-call", wrong).ok).toBe(false);
  });
});

describe("PROTOCOL", () => {
  test("the opening exchange as Claude Code makes it: a method not known first, then the opening, the list and a call", async () => {
    const talk = converse();
    talk.send(line(request("server-discover-probe-1", "server/discover", { _meta: { "io.modelcontextprotocol/protocolVersion": "2026-07-28" } })));
    expect(await talk.next()).toEqual(refused("server-discover-probe-1", -32601));
    talk.send(line(INITIALIZE));
    expect(await talk.next()).toEqual(OPENED);
    talk.send(line(INITIALIZED), line(request(1, "tools/list", { _meta: { "com.anthropic/tool-search": {} } })));
    expect(await talk.next()).toEqual({ jsonrpc: "2.0", id: 1, result: { tools: [
      { name: "setup_version", description: "Says the version.", inputSchema: { type: "object", properties: {} }, _meta: { "anthropic/alwaysLoad": true } },
      { name: "run_status", description: "Says where a run stands.", inputSchema: { type: "object" } },
      { name: "before_shell_command", description: "An event entrance.", inputSchema: { type: "object" }, _meta: { ui: { visibility: ["app"] } } },
    ] } });
    talk.send(line(call(2, { command: "ls" }, "before_shell_command")));
    (await talk.reached(1)).answer({ text: "{}", failed: false });
    expect(await talk.next()).toEqual(said(2, "{}"));
    talk.send(line(call(3, {})));
    (await talk.reached(2)).answer({ text: "line one\nline two \u2028 \ud800", failed: true });
    expect(await talk.next()).toEqual(said(3, "line one\nline two \u2028 \ud800", true));
  });

  test("another version of the protocol is answered with the one the core speaks", async () => {
    const talk = converse();
    talk.send(line({ ...INITIALIZE, params: { ...INITIALIZE.params, protocolVersion: "2030-01-01" } }));
    expect(await talk.next()).toEqual(OPENED);
  });

  test("a method not known is refused and a notice not known is passed over, and the core stays up", async () => {
    const talk = await open();
    for (const method of ["resources/list", "tools/calls", "constructor", ""]) {
      talk.send(line(request("m", method)));
      expect(await talk.next()).toEqual(refused("m", -32601));
    }
    // A request is one by its method, whatever else it carries.
    talk.send(line({ jsonrpc: "2.0", id: "both", method: "ping", result: {} }));
    expect(await talk.next()).toEqual(pong("both"));
    talk.send(line({ jsonrpc: "2.0", method: "notifications/other", params: [] }), line({ jsonrpc: "2.0", method: "tools/call", params: { name: "run_status" } }));
    await up(talk);
    expect(talk.calls).toHaveLength(0);
  });

  test("a call before the opening exchange is refused, and so is the list; the notice of the opening opens nothing", async () => {
    const talk = converse();
    talk.send(line(INITIALIZED), line(call(1, {})), line(request(2, "tools/list")));
    expect(await talk.next()).toEqual(refused(1, -32600));
    expect(await talk.next()).toEqual(refused(2, -32600));
    await up(talk);
    expect(talk.calls).toHaveLength(0);
    // The opening and a call in one write: the call stands behind the opening.
    talk.send(line(INITIALIZE) + line(call(3, {})));
    (await talk.reached(1)).answer({ text: "a", failed: false });
    expect([await talk.next(), await talk.next()]).toEqual([OPENED, said(3, "a")]);
  });

  // ---- how bytes become messages

  test("two messages in one write are two, and one message in many writes is one, cut inside a letter too", async () => {
    const talk = await open();
    talk.send(line(call(1, { text: "a" })) + line(call(2, { text: "b" })));
    await talk.reached(2);
    expect(talk.calls.map((one) => one.call.arguments["text"])).toEqual(["a", "b"]);
    for (const byte of bytes(line(call(3, { text: "é漢🙂" })))) talk.send(Uint8Array.of(byte));
    expect((await talk.reached(3)).call.arguments["text"]).toBe("é漢🙂");
    talk.send(`${JSON.stringify(call(4, { text: "c" }))}\r\n`);
    expect((await talk.reached(4)).call.arguments["text"]).toBe("c");
  });

  test("a message cut short by the end of the stream is no message", async () => {
    const talk = await open();
    talk.send(line(call(1, {})), JSON.stringify(call(2, {})));
    (await talk.reached(1)).answer({ text: "a", failed: false });
    expect(await talk.next()).toEqual(said(1, "a"));
    talk.close();
    await talk.ended;
    expect(talk.calls).toHaveLength(1);
    expect(talk.unread).toEqual([]);
  });

  test("a line that is not JSON gets an error with no id, and the core stays up", async () => {
    const talk = await open();
    const whole = bytes(line(call(1, { text: "é" })));
    const wrong: readonly (string | Uint8Array<ArrayBuffer>)[] = ["{\n", "\n", "{\"jsonrpc\":\n", "undefined\n", `\ufeff${line(call(1, {}))}`, whole.filter((byte) => byte !== 0xa9), Uint8Array.of(...whole.slice(0, -1), 0xc3, 0x0a)];
    for (const one of wrong) {
      talk.send(one);
      expect(await talk.next()).toEqual(refused(undefined, -32700));
    }
    await up(talk);
    expect(talk.calls).toHaveLength(0);
  });

  // ---- the limits

  /** A call whose line has so many bytes without its line feed. */
  const sized = (id: number, size: number, letter = "x"): string => {
    const empty = bytes(JSON.stringify(call(id, { text: "" }))).length;
    const wide = bytes(letter).length;
    const room = size - empty;
    return line(call(id, { text: letter.repeat(Math.floor(room / wide)) + "x".repeat(room % wide) }));
  };

  test("a message of the largest size is answered, and one a byte over it is read to its end and dropped", async () => {
    expect(LIMITS.messageBytes).toBe(16 * 1024 * 1024);
    const talk = await open();
    for (const [i, [size, letter]] of ([[LIMITS.messageBytes - 1, "x"], [LIMITS.messageBytes, "x"], [LIMITS.messageBytes, "漢"]] as const).entries()) {
      const text = sized(i, size, letter);
      expect(bytes(text).length).toBe(size + 1);
      talk.send(text);
      (await talk.reached(i + 1)).answer({ text: "a", failed: false });
      expect(await talk.next()).toEqual(said(i, "a"));
    }
    for (const letter of ["x", "漢"]) {
      talk.send(sized(9, LIMITS.messageBytes + 1, letter));
      await up(talk);
    }
    // In many writes, with the next message in the write that ends it.
    const over = bytes(sized(9, LIMITS.messageBytes * 2) + line(request("after", "ping")));
    for (let at = 0; at < over.length; at += 1 << 20) talk.send(over.slice(at, at + (1 << 20)));
    expect(await talk.next()).toEqual(pong("after"));
    expect(talk.calls).toHaveLength(3);
  });

  /** A call whose message is so many levels deep: the message, its parameters and its arguments are three of them. */
  const deep = (id: number, levels: number, [from, to] = ["[", "]"]): string => line(call(id, { text: "DEEP" })).replace("\"DEEP\"", `${from.repeat(levels - 3)}${to.repeat(levels - 3)}`);

  test("a message of the deepest nesting is answered, and one a level deeper is refused under its id", async () => {
    expect(LIMITS.depth).toBe(128);
    const talk = await open();
    for (const [i, levels] of [LIMITS.depth - 1, LIMITS.depth].entries()) {
      talk.send(deep(i, levels));
      (await talk.reached(i + 1)).answer({ text: "a", failed: false });
      expect(await talk.next()).toEqual(said(i, "a"));
    }
    for (const levels of [LIMITS.depth + 1, 1_000_000]) {
      talk.send(deep(7, levels));
      expect(await talk.next()).toEqual(refused(7, -32600));
    }
    talk.send(deep(8, LIMITS.depth + 1, ["[{\"a\":", "}]"]).replace("{\"a\":}", "{}"));
    expect(await talk.next()).toEqual(refused(8, -32600));
    talk.send(`${"[".repeat(1_000_000)}${"]".repeat(1_000_000)}\n`);
    expect(await talk.next()).toEqual(refused(undefined, -32600));
    expect(talk.calls).toHaveLength(2);
  });

  test("so many calls may be in flight and the next one is refused, until one of them ends", async () => {
    expect(LIMITS.calls).toBe(256);
    const talk = await open();
    for (let id = 1; id <= LIMITS.calls; id += 1) talk.send(line(call(id, {})));
    await talk.reached(LIMITS.calls);
    expect(talk.unread).toEqual([]);
    talk.send(line(call("over", {})));
    expect(await talk.next()).toEqual(said("over", matching(/^bionic: .*again.*\.$/), true));
    talk.send(line(request("list", "tools/list")));
    expect(await talk.next()).toEqual(refused("list", -32603));
    await up(talk);

    // A call whose answer is no longer wanted still counts, for its handler still works.
    talk.send(line(cancel(1)), line(call("over", {})));
    expect(await talk.next()).toMatchObject({ id: "over", result: { isError: true } });
    expect(talk.calls).toHaveLength(LIMITS.calls);
    talk.calls[0]?.answer({ text: "a", failed: false });
    talk.calls[1]?.answer({ text: "b", failed: false });
    expect(await talk.next()).toEqual(said(2, "b"));
    talk.send(line(call("next", {})), line(call("last", {})), line(call("over", {})));
    await talk.reached(LIMITS.calls + 2);
    expect(await talk.next()).toMatchObject({ id: "over", result: { isError: true } });
  });

  test("a call that takes longer than it may is answered with an error, its handler is told, and what the handler says then is dropped", async () => {
    expect(LIMITS.callSeconds).toBe(600);
    const talk = await open();
    const before = talk.timers.length;
    talk.send(line(call(1, {})), line(call(2, {})));
    await talk.reached(2);
    const [first, second] = talk.timers.slice(before);
    const [one, other] = talk.calls;
    expect([first?.seconds, second?.seconds]).toEqual([LIMITS.callSeconds, LIMITS.callSeconds]);
    expect([first?.off, one?.unwanted.aborted]).toEqual([false, false]);
    // In time: its timer is called off.
    other?.answer({ text: "b", failed: false });
    expect(await talk.next()).toEqual(said(2, "b"));
    expect([first?.off, second?.off, other?.unwanted.aborted]).toEqual([false, true, false]);

    first?.act();
    expect(one?.unwanted.aborted).toBe(true);
    expect(await talk.next()).toEqual(said(1, matching(/^bionic: .*too long.*\.$/), true));
    one?.answer({ text: "late", failed: false });
    await up(talk);
    // Its place is free again, and so is its id.
    talk.send(line(call(1, {})));
    (await talk.reached(3)).answer({ text: "c", failed: false });
    expect(await talk.next()).toEqual(said(1, "c"));
  });

  // ---- calls beside one another

  test("a call that arrives while another is in flight is served beside it, and each answer goes out under its own id", async () => {
    const talk = await open();
    talk.send(line(call(1, { n: 1 })));
    await talk.reached(1);
    talk.send(line(call("1", { n: 2 })), line(call(0, { n: 3 })), line(request("list", "tools/list")));
    expect(await talk.next()).toMatchObject({ id: "list", result: { tools: [{}, {}, {}] } });
    await talk.reached(3);
    for (const at of [1, 2, 0]) talk.calls[at]?.answer({ text: String(talk.calls[at]?.call.arguments["n"]), failed: false });
    const heard = [await talk.next(), await talk.next(), await talk.next()];
    for (const one of [said(1, "1"), said("1", "2"), said(0, "3")]) expect(heard).toContainEqual(one);
  });

  test("a second call under an id in flight is refused and the first goes on", async () => {
    const talk = await open();
    talk.send(line(call(1, {})), line(call(1, {})));
    expect(await talk.next()).toEqual(refused(1, -32600));
    (await talk.reached(1)).answer({ text: "a", failed: false });
    expect(await talk.next()).toEqual(said(1, "a"));
    expect(talk.calls).toHaveLength(1);
  });

  test("on the notice that an answer is no longer wanted its handler alone is told, and no answer goes out", async () => {
    const talk = await open();
    talk.send(line(call(1, {})), line(call(2, {})));
    await talk.reached(2);
    for (const wrong of [cancel(3), cancel("1"), cancel(undefined), cancel({}), { jsonrpc: "2.0", method: "notifications/cancelled" }, { jsonrpc: "2.0", method: "notifications/progress", params: { requestId: 1 } }]) talk.send(line(wrong));
    await up(talk);
    expect(talk.calls.map((one) => one.unwanted.aborted)).toEqual([false, false]);
    talk.send(line(cancel(1)));
    await up(talk);
    expect(talk.calls.map((one) => one.unwanted.aborted)).toEqual([true, false]);
    talk.calls[0]?.answer({ text: "a", failed: false });
    await up(talk);
    talk.calls[1]?.answer({ text: "b", failed: false });
    expect(await talk.next()).toEqual(said(2, "b"));
    // The notice may come after the answer.
    talk.send(line(cancel(2)));
    await up(talk);
  });

  test("an answer to a question the core never asked is dropped", async () => {
    const talk = await open();
    for (const answer of [{ jsonrpc: "2.0", id: 1, result: { action: "accept" } }, { jsonrpc: "2.0", id: "ask-1", error: { code: -1, message: "" } }, { id: 1, result: null }]) talk.send(line(answer));
    await up(talk);
    expect(talk.calls).toHaveLength(0);
  });

  test("the end of the stream stops every call, writes no answer, and the protocol ends once the handlers have", async () => {
    const talk = await open();
    talk.send(line(call(1, {})), line(call(2, {})));
    await talk.reached(2);
    let over = false;
    const ended = talk.ended.then(() => { over = true; });
    talk.close();
    await until(() => talk.calls.every((one) => one.unwanted.aborted), "the handlers to be told");
    talk.calls[0]?.answer({ text: "a", failed: false });
    await Bun.sleep(5);
    expect(over).toBe(false);
    talk.calls[1]?.fail(new Error("stopped"));
    await ended;
    expect(talk.unread).toEqual([]);
    expect(talk.timers.every((one) => one.off)).toBe(true);
  });

  // ---- what the handler may do

  test("a tool nobody has is refused, and a handler that fails is an error that says nothing of the fault", async () => {
    const talk = await open();
    talk.send(line(call(1, {}, "no_such_tool")));
    (await talk.reached(1)).answer(null);
    expect(await talk.next()).toEqual(refused(1, -32602));
    talk.send(line(call(2, {})));
    (await talk.reached(2)).fail(new Error("marker"));
    expect(await talk.next()).toEqual(said(2, matching(/^bionic: (?!.*marker).*\.$/), true));

    const broken = await open({ answer: () => { throw new Error("marker"); }, offered: () => { throw new Error("marker"); } });
    broken.send(line(call(1, {})), line(request(2, "tools/list")));
    expect(await broken.next()).toMatchObject({ id: 1, result: { isError: true } });
    expect(await broken.next()).toEqual(refused(2, -32603));
    await up(broken);
  });

  // ---- the keys of an incoming object

  test("no key of an incoming object reaches a shared object", async () => {
    const talk = await open();
    talk.send(`{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"run_status","arguments":{"__proto__":{"planted":1},"list":[{"constructor":{"prototype":{"planted":2}}}],"run":"a"}}}\n`);
    const { arguments: given } = (await talk.reached(1)).call;
    expect(given["run"]).toBe("a");
    expect(Object.keys(given).sort()).toEqual(["__proto__", "list", "run"]);
    expect(given["planted"]).toBeUndefined();
    for (const name of ["constructor", "toString", "hasOwnProperty"]) expect(given[name]).toBeUndefined();
    // Even code that follows the keys it was sent, as a careless merge does, finds no shared object behind one.
    const followed: unknown[] = [];
    const follow = (value: unknown): void => {
      if (typeof value !== "object" || value === null) return;
      if (!Array.isArray(value)) followed.push(prototypeOf(value));
      const members: readonly unknown[] = Object.values(value);
      members.forEach(follow);
    };
    follow(given);
    expect(followed).toEqual([null, null, null, null, null]);
    expect("planted" in {}).toBe(false);

    // The envelope's own members are read the same way.
    talk.send(`{"__proto__":{"jsonrpc":"2.0","id":2,"method":"ping"}}\n`);
    expect(await talk.next()).toEqual(refused(undefined, -32600));
  });

  test("JSON inside a text is read by the same reader: with no shared object, and to the same depth", () => {
    const read = readJson(`{"__proto__":{"file_path":"a"}}`);
    expect(read.ok && typeof read.value === "object" && read.value !== null && prototypeOf(read.value) === null).toBe(true);
    expect(readJson("5")).toEqual({ ok: true, value: 5 });
    expect(readJson("")).toMatchObject({ ok: false, error: { why: "not-json" } });
    expect(readJson("[".repeat(LIMITS.depth) + "]".repeat(LIMITS.depth)).ok).toBe(true);
    expect(readJson("[".repeat(LIMITS.depth + 1) + "]".repeat(LIMITS.depth + 1))).toMatchObject({ ok: false, error: { why: "too-deep" } });
  });

  // ---- standard output

  /** Each way a file could write to standard output or hand it to a child. A child's own `stdout` is another stream and passes. */
  const NAMES_IT = /\b(?:process|Bun)\b\s*(?:\??\.\s*stdout\b|\[)|\bstdout\b[^;]*\}\s*=\s*(?:process|Bun)\b|\bimport\b[^;]*\bstdout\b|\bconsole\b|\bwrite(?:v|Sync|vSync)?\(\s*1\b|\/dev\/(?:stdout|fd\/1)\b|["'`]inherit["'`]|\bstdio:\s*(?:\[[^\]]*\b1\b|1\b)|\bstdout:\s*1\b/;
  test("only the adapter names standard output, and no child is handed it", () => {
    const files = sources("payload/ts");
    expect(files.has("payload/ts/claude-code/protocol.ts")).toBe(true);
    expect(found(files, NAMES_IT).filter((path) => !path.startsWith("payload/ts/claude-code/"))).toEqual([]);
    const planted = ["process.stdout.write(a);", "process.stdout[\"write\"](a);", "process[\"stdout\"].write(a);", "const { stdout } = process;", "import { stdout } from \"node:process\";", "Bun.stdout.writer();", "console.log(a);", "writeSync(1, a);", "open(\"/dev/stdout\");", "open(\"/dev/fd/1\");", "spawn(a, [], { stdio: \"inherit\" });", "spawn(a, [], { stdio: [\"ignore\", 1, 2] });", "Bun.spawn(a, { stdout: 1 });", "spawn(a, [], { stdio: [\"ignore\", \"inherit\", \"pipe\"] });"];
    for (const text of planted) expect({ text, found: found(new Map([["payload/ts/system/a.ts", `${text}\n`]]), NAMES_IT) }).toEqual({ text, found: ["payload/ts/system/a.ts"] });
    for (const text of ["const text = ran.stdout;", "child.stdout.on(\"data\", take);", "const { stdout } = run(a);", "// console.log(a)", "writeSync(2, a);", "spawn(a, [], { stdio: [\"ignore\", \"pipe\", \"pipe\"] });"]) expect(found(new Map([["payload/ts/system/a.ts", `${text}\n`]]), NAMES_IT)).toEqual([]);
  });

  test("on the streams of a real process: the bytes, a held call beside another, and the end", async () => {
    const script = join(tmpdir(), "core.ts");
    writeFileSync(script, `import { serve } from ${JSON.stringify(join(ROOT, "payload/ts/claude-code/protocol.ts"))};
import { clock } from ${JSON.stringify(join(ROOT, "payload/ts/system/clock.ts"))};
await serve(process.stdin, (text) => { process.stdout.write(text); }, clock, {
  version: "3.0.0", opened: () => {}, offered: async () => [],
  answer: async ({ arguments: { text, wait } }) => { if (wait === true) await Bun.sleep(200); return { text: String(text), failed: false }; },
});
`);
    const core = Bun.spawn([process.execPath, script], { stdin: "pipe", stdout: "pipe", stderr: "pipe" });
    const big = "é".repeat(3_000_000);
    core.stdin.write(line(INITIALIZE) + line(call(1, { text: "slow", wait: true })) + line(call(2, { text: big })));
    await core.stdin.flush();
    const heard: unknown[] = [];
    let text = "";
    for await (const chunk of core.stdout.pipeThrough(new TextDecoderStream())) {
      text += chunk;
      const lines = text.split("\n");
      text = lines.pop() ?? "";
      for (const one of lines) heard.push(JSON.parse(one) as unknown);
      if (heard.length === 3) void core.stdin.end();
    }
    expect(heard).toEqual([OPENED, said(2, big), said(1, "slow")]);
    expect([text, await new Response(core.stderr).text(), await core.exited]).toEqual(["", "", 0]);
  });

  // ---- the core itself, as it ships

  /** The entry on pipes of the test's own, past its opening exchange, with what it writes still to be read. */
  async function entry() {
    const core = Bun.spawn([process.execPath, join(ROOT, "payload/ts/main.ts")], { stdin: "pipe", stdout: "pipe", stderr: "pipe" });
    const answers = core.stdout.getReader();
    const ask = async (...messages: readonly unknown[]): Promise<void> => {
      core.stdin.write(messages.map(line).join(""));
      await core.stdin.flush();
    };
    const decoder = new TextDecoder();
    const heard = async (): Promise<string | null> => {
      const part = await answers.read();
      return part.done ? null : decoder.decode(part.value, { stream: true });
    };
    await ask(INITIALIZE);
    expect(await heard()).toContain('"id":0,"result"');
    return { core, answers, ask, heard };
  }
  /** How the core ended and what it printed beside the protocol. */
  const end = async (core: Bun.Subprocess<"pipe", "pipe", "pipe">): Promise<readonly unknown[]> => [await core.exited, core.signalCode, await new Response(core.stderr).text()];

  test("a reader who is slow gets every answer whole, though the core has no more to do once it has written them", async () => {
    const { core, ask, heard } = await entry();
    // Once the list was given the rest of the program is loaded, and every answer below is written before the end is read.
    await ask(request("first", "tools/list"));
    let list = "";
    while (!list.endsWith("\n")) list += await heard() ?? "\n";
    const { result: { tools } } = JSON.parse(list) as { readonly result: { readonly tools: readonly unknown[] } };
    expect(tools.length).toBeGreaterThanOrEqual(EVENT_NAMES.length);
    const asked = Array.from({ length: 200 }, (_, i) => i + 1);
    await ask(...asked.map((id) => request(id, "tools/list")));
    void core.stdin.end();
    await Bun.sleep(300);
    let text = "";
    for (let part = await heard(); part !== null; part = await heard()) text += part;
    // More than the pipe and the stream before it hold, so that the last of it waits on the reader.
    expect(text.length).toBeGreaterThan(500_000);
    expect(text.trimEnd().split("\n").map((one) => JSON.parse(one) as unknown)).toEqual(asked.map((id) => ({ jsonrpc: "2.0", id, result: { tools } })));
    expect(await end(core)).toEqual([0, null, ""]);
  });

  test("a core whose reader has gone ends and prints nothing, though nobody closed what it reads", async () => {
    const { core, answers, ask } = await entry();
    await answers.cancel();
    for (let i = 1; core.exitCode === null && i <= 100; i += 1) {
      await ask(request(i, "ping"));
      await Bun.sleep(20);
    }
    const ended = core.exitCode;
    core.kill("SIGKILL");
    expect([ended, await new Response(core.stderr).text()]).toEqual([0, ""]);
  });

  test("a signal that asks the core to end ends it at once", async () => {
    for (const signal of ["SIGINT", "SIGTERM", "SIGHUP"] as const) {
      const { core } = await entry();
      core.kill(signal);
      expect([signal, (await end(core)).slice(1)]).toEqual([signal, [signal, ""]]);
    }
  });
});
