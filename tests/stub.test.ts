// The stub of Claude Code, held to Claude Code's documentation and to what was tried on the real one, on a plugin made up for each
// case; and then put on the plugin's own list as it ships, where a wrong list shows.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { ROOT } from "../tools/ts/sandbox.ts";
import { sources } from "./shape/sources.ts";
import { type ClaudeCode, claudeCode, type Ending, type Heard, type Setting, shell } from "./stub/claude-code.ts";
import { type EventKind, EVENTS, matches } from "./stub/events.ts";
import { filled } from "./stub/filling.ts";
import { isObject, type Members, parsed } from "./stub/json.ts";
import { type Act, type Plan, PLAN, SENT, type Started, STARTS } from "./stub/made-core.ts";
import { readPlugin } from "./stub/plugin.ts";
import { SAMPLES } from "./support/listed-event.ts";

/** The test runner's own, which have no type for what they give back. */
const containing: (text: string) => unknown = expect.stringContaining;
const matching: (pattern: RegExp) => unknown = expect.stringMatching;
const some: (kind: StringConstructor | NumberConstructor) => unknown = expect.any;
const A_TEXT = some(String);
const A_NUMBER = some(Number);

// ---- a made-up plugin

type Listed = readonly (readonly [event: string, entry: Members, matcher?: string])[];
const calling = (tool: string, more: Members = {}): Members => ({ type: "mcp_tool", server: "plugin:made:srv", tool, ...more });
/** A list with one group for each of these entries. */
const listOf = (entries: Listed): Members =>
  Object.fromEntries([...Map.groupBy(entries, ([event]) => event)].map(([event, all]) => [event, all.map(([, entry, matcher]) => ({ ...(matcher === undefined ? {} : { matcher }), hooks: [entry] }))]));

interface Made {
  readonly folder: string;
  readonly starts: () => readonly Started[];
  /** Every message the server was sent, in order. */
  readonly sent: () => readonly Members[];
  /** What each call of a tool was given, in order. */
  readonly calls: (tool: string) => readonly Members[];
  /** The names of the tools that were called, in order. */
  readonly called: () => readonly string[];
}
const write = (folder: string, path: string, value: unknown): void => {
  mkdirSync(dirname(join(folder, path)), { recursive: true });
  writeFileSync(join(folder, path), JSON.stringify(value));
};
const linesOf = (path: string): readonly string[] => (existsSync(path) ? readFileSync(path, "utf8").trimEnd().split("\n") : []);
const objectOf = (found: unknown): Members => {
  if (!isObject(found)) throw new Error(`this case needs an object: ${JSON.stringify(found)}`);
  return found;
};

/** A plugin whose server is the made one, or another if the case declares it. */
function made(entries: Listed, acts: Plan["acts"] = {}, { plan = {}, server = {} }: { readonly plan?: Partial<Plan>; readonly server?: Members } = {}): Made {
  const folder = realpathSync(mkdtempSync(join(tmpdir(), "plugin-")));
  write(folder, ".claude-plugin/plugin.json", { name: "made", version: "1.0.0" });
  write(folder, ".mcp.json", { mcpServers: { srv: { command: process.execPath, args: [join(ROOT, "tests/stub/made-core.ts"), "${CLAUDE_PLUGIN_ROOT}"], ...server } } });
  write(folder, "hooks/hooks.json", { hooks: listOf(entries) });
  const tools = Object.keys(acts).map((name) => ({ name, description: name, inputSchema: { type: "object" } }));
  write(folder, PLAN, { tools, acts, ...plan } satisfies Plan);
  const sent = (): readonly Members[] => linesOf(join(folder, SENT)).map((line) => objectOf(parsed(line)));
  const params = (): readonly Members[] => sent().filter(({ method }) => method === "tools/call").map((one) => objectOf(one["params"]));
  return {
    folder, sent,
    starts: () => linesOf(join(folder, STARTS)).map((line) => JSON.parse(line) as Started),
    calls: (tool) => params().filter(({ name }) => name === tool).map((one) => objectOf(one["arguments"])),
    called: () => params().map(({ name }) => String(name)),
  };
}
const PROJECT = realpathSync(mkdtempSync(join(tmpdir(), "project-")));
const open = (plugin: Made | string, setting: Partial<Setting> = {}): ClaudeCode => claudeCode({ plugin: typeof plugin === "string" ? plugin : plugin.folder, project: PROJECT, session: "session-1", ...setting });

const own = (event: EventKind, more: Members): string => JSON.stringify({ hookSpecificOutput: { hookEventName: event, ...more } });
const deny = (reason: string): string => own("PreToolUse", { permissionDecision: "deny", permissionDecisionReason: reason });
const ask = (reason: string): string => own("PreToolUse", { permissionDecision: "ask", permissionDecisionReason: reason });
const NOTHING: Heard = { entries: [], decision: "none", reasons: [], context: [], notices: [], input: null };
const PASSED: Ending = shell.passed("");

/** One event of each kind, with a value of the field its matcher is held against and the rest of its input. */
const ONE: { readonly [Kind in EventKind]: readonly [string | null, Members] } = {
  PreToolUse: ["Bash", { tool_input: { command: "ls" }, tool_use_id: "toolu_1" }],
  PermissionRequest: ["Bash", { tool_input: { command: "ls" } }],
  PostToolUse: ["Bash", { tool_input: { command: "ls" }, tool_response: {}, tool_use_id: "toolu_1" }],
  PostToolUseFailure: ["Bash", { tool_input: { command: "ls" }, error: "Exit code 1", tool_use_id: "toolu_1" }],
  SubagentStart: ["Explore", { agent_id: "a1" }],
  SubagentStop: ["Explore", { agent_id: "a1", stop_hook_active: false }],
  Stop: [null, { stop_hook_active: false }],
  UserPromptSubmit: [null, { prompt: "go on" }],
  UserPromptExpansion: ["made:shout", { command_args: "" }],
  SessionStart: ["clear", {}],
};
const KINDS = Object.keys(EVENTS).filter((name): name is EventKind => Object.hasOwn(EVENTS, name));

describe("MATCHER", () => {
  // The values the documentation's page on hooks gives as its examples, and for each rule one that is not taken.
  const cases: readonly (readonly [matcher: string | null, taken: readonly string[], not: readonly string[]])[] = [
    [null, ["Bash", "mcp__memory__x", ""], []],
    ["", ["Bash", ""], []],
    ["*", ["Bash", ""], []],
    ["Bash", ["Bash"], ["BashOutput", "bash", "xBash", ""]],
    ["Edit|Write", ["Edit", "Write"], ["NotebookEdit", "Edit|Write", "MultiEdit"]],
    ["Edit, Write", ["Edit", "Write"], ["Edit, Write", " Write"]],
    ["Edit | Write", ["Edit", "Write"], ["Edit "]],
    ["code-reviewer", ["code-reviewer"], ["code-reviewer-2", "my-plugin:code-reviewer"]],
    ["mcp__memory", ["mcp__memory"], ["mcp__memory__create"]],
    ["^Notebook", ["NotebookEdit", "NotebookRead"], ["Edit"]],
    ["mcp__memory__.*", ["mcp__memory__create", "xmcp__memory__"], ["mcp__other__create"]],
    ["Edit.*", ["Edit", "NotebookEdit"], ["Write"]],
    ["^Edit$", ["Edit"], ["NotebookEdit"]],
    ["^my-plugin:reviewer$", ["my-plugin:reviewer"], ["reviewer", "my-plugin:reviewer-2"]],
  ];
  for (const [matcher, taken, not] of cases) {
    test(`${matcher === null ? "no matcher" : JSON.stringify(matcher)} takes what the documentation says it takes`, () => {
      expect([...taken, ...not].filter((value) => matches(matcher, value))).toEqual([...taken]);
    });
  }

  test("each event is matched on its own field, and the two without one run whatever their matcher says", async () => {
    const plugin = made(KINDS.flatMap((kind) => [[kind, calling("right", { input: { kind } }), ONE[kind][0] ?? "nobody"], [kind, calling("wrong", { input: { kind } }), "nobody"]] as const), { right: [{}], wrong: [{}] });
    await using claude = open(plugin);
    for (const kind of KINDS) await claude.happened(kind, ...ONE[kind]);
    expect(plugin.calls("right").map(({ kind }) => kind)).toEqual(KINDS);
    expect(plugin.calls("wrong").map(({ kind }) => kind)).toEqual(KINDS.filter((kind) => ONE[kind][0] === null));
    expect(KINDS.filter((kind) => ONE[kind][0] === null)).toEqual(["Stop", "UserPromptSubmit"]);
  });

  test("the value in the matcher's field is the event's own, so the two cannot differ", async () => {
    const plugin = made([["SubagentStart", calling("start", { input: { type: "${agent_type}" } }), "^made:"]], { start: [{}] });
    await using claude = open(plugin);
    await claude.happened("SubagentStart", "made:builder", { agent_id: "a1", agent_type: "Explore" });
    await claude.happened("SubagentStart", "Explore", { agent_id: "a2", agent_type: "made:other" });
    expect(plugin.calls("start")).toEqual([{ type: "made:builder" }]);
    await expect(claude.happened("SubagentStart", null, {})).rejects.toThrow("SubagentStart is matched on agent_type");
    await expect(claude.happened("Stop", "Bash", {})).rejects.toThrow("Stop has no field a matcher is held against");
  });

  test("an entry for shell commands also runs before a command of Monitor, as a call of Bash whose change has no effect, and not after one", async () => {
    const input = { name: "${tool_name}", input: "${tool_input}" };
    const changed = own("PreToolUse", { updatedInput: { command: "changed" } });
    const plugin = made([
      ["PreToolUse", calling("narrow", { input }), "Bash"], ["PermissionRequest", calling("asked", { input }), "^Bash$"], ["PostToolUse", calling("after", { input }), "Bash"],
    ], { narrow: [{ says: changed }], asked: [{}], after: [{}] });
    await using claude = open(plugin);
    const monitor = { command: "tail -f a", timeout_ms: 1000 };
    const heard = await claude.happened("PreToolUse", "Monitor", { tool_input: monitor, tool_use_id: "toolu_1" });
    expect(heard).toMatchObject({ input: null, entries: [{ tool: "narrow", came: "answer" }] });
    await claude.happened("PermissionRequest", "Monitor", { tool_input: monitor });
    await claude.happened("PostToolUse", "Monitor", { tool_input: monitor, tool_response: {} });
    await claude.happened("PreToolUse", "Monitor", { tool_input: { ws: "a socket" }, tool_use_id: "toolu_2" });
    expect(plugin.called()).toEqual(["narrow", "asked"]);
    expect(plugin.calls("narrow")).toEqual([{ name: "Bash", input: "{\"command\":\"tail -f a\"}" }]);

    // An entry that names Monitor gets its own call, once, and may change it.
    const wide = made([["PreToolUse", calling("wide", { input }), "Bash|Monitor"]], { wide: [{ says: changed }] });
    await using other = open(wide);
    expect((await other.happened("PreToolUse", "Monitor", { tool_input: monitor, tool_use_id: "toolu_1" })).input).toEqual({ command: "changed" });
    expect(wide.calls("wide")).toEqual([{ name: "Monitor", input: JSON.stringify(monitor) }]);
  });

  test("as a session starts or is resumed no entry is asked, even one that takes everything", async () => {
    const plugin = made([["SessionStart", calling("start", { input: { source: "${source}" } })]], { start: [{}] });
    await using claude = open(plugin);
    for (const source of ["startup", "resume", "fork"]) expect(await claude.happened("SessionStart", source, {})).toEqual({ ...NOTHING, entries: [{ tool: "start", came: "not-asked" }] });
    for (const source of ["clear", "compact"]) await claude.happened("SessionStart", source, {});
    expect(plugin.calls("start")).toEqual([{ source: "clear" }, { source: "compact" }]);
  });
});

describe("ENTRY", () => {
  test("a value is filled as the trial saw it filled", () => {
    const sent = { tool_name: "Bash", tool_input: { command: "echo ${session_id}", deep: { er: [1] } }, stop_hook_active: false, nothing: null, session_id: "s1" };
    const cases: readonly (readonly [unknown, unknown])[] = [
      ["${tool_input.command}", "echo ${session_id}"],
      ["${tool_input}", JSON.stringify(sent.tool_input)],
      ["${tool_input.deep.er}", "[1]"],
      ["${stop_hook_active}", "false"],
      ["${agent_id}", ""], ["${nothing}", ""], ["${input}", ""], ["${tool_name.length}", ""], ["${constructor}", ""],
      ["before ${tool_name} after ${session_id}", "before Bash after s1"],
      [{ nested: "${tool_name}" }, { nested: "Bash" }],
      [["${tool_name}", 7], ["Bash", 7]],
      [7, 7], [true, true], [null, null],
      ["${.}", "${.}"], ["${$}", "${$}"], ["${}", "${}"], ["$tool_name", "$tool_name"],
    ];
    expect(cases.map(([value]) => filled(value, sent))).toEqual(cases.map(([, as]) => as));
  });

  test("the server is sent the entry's input and no mark, and one with no input is sent an empty one", async () => {
    const plugin = made([["PreToolUse", calling("guard", { input: { id: "${tool_use_id}", mode: "${permission_mode}" } }), "Read"], ["Stop", calling("bare")]], { guard: [{}], bare: [{}] });
    await using claude = open(plugin, { mode: "acceptEdits" });
    await claude.happened("PreToolUse", "Read", { tool_input: {}, tool_use_id: "toolu_1" });
    await claude.happened("Stop", null, {});
    expect(plugin.sent().filter(({ method }) => method === "tools/call")).toEqual([
      { jsonrpc: "2.0", id: A_NUMBER, method: "tools/call", params: { name: "guard", arguments: { id: "toolu_1", mode: "acceptEdits" } } },
      { jsonrpc: "2.0", id: A_NUMBER, method: "tools/call", params: { name: "bare", arguments: {} } },
    ]);
  });

  test("every event carries the session's own members, and the mode only where Claude Code gives it", async () => {
    const input = { name: "${hook_event_name}", session: "${session_id}", folder: "${cwd}", record: "${transcript_path}", mode: "${permission_mode}", scratch: "${scratchpad_dir}" };
    const plugin = made(KINDS.map((kind) => [kind, calling("any", { input })] as const), { any: [{}] });
    await using claude = open(plugin, { members: { scratchpad_dir: "/scratch" } });
    for (const kind of KINDS) await claude.happened(kind, ...ONE[kind]);
    expect(plugin.calls("any")).toEqual(KINDS.map((kind) => ({
      name: kind, session: "session-1", folder: PROJECT, record: matching(/\/session-1\.jsonl$/), mode: kind === "SubagentStart" || kind === "SessionStart" ? "" : "default", scratch: "/scratch",
    })));
    expect(claude.session).toBe("session-1");
  });

  test("the entries an event picks are asked beside one another, and what they say is joined in the order of the list", async () => {
    const says = (text: string, more: Members = {}): Act => ({ together: 3, says: JSON.stringify({ hookSpecificOutput: { hookEventName: "SubagentStart", additionalContext: text }, ...more }) });
    const plugin = made(["one", "two", "three"].map((name) => ["SubagentStart", calling(name)] as const), { one: [{ ...says("first"), after: 0.05 }], two: [says("second", { systemMessage: "a notice" })], three: [says("third")] });
    await using claude = open(plugin);
    expect(await claude.happened("SubagentStart", "Explore", { agent_id: "a1" })).toEqual({
      ...NOTHING, entries: ["one", "two", "three"].map((tool) => ({ tool, came: "answer" })), context: ["first", "second", "third"], notices: ["a notice"],
    });
  });

  test("of several decisions the strictest stands, with its own reasons", async () => {
    const allow = own("PreToolUse", { permissionDecision: "allow", permissionDecisionReason: "fine" });
    const plugin = made([["PreToolUse", calling("a")], ["PreToolUse", calling("b")], ["PreToolUse", calling("c")]], { a: [{ says: ask("sure?") }, { says: allow }, {}], b: [{ says: deny("no") }, { says: ask("sure?") }, { says: allow }], c: [{ says: deny("never") }, {}] });
    await using claude = open(plugin);
    const heard = [1, 2, 3].map(() => () => claude.happened("PreToolUse", "Read", { tool_input: {} }));
    const all: Heard[] = [];
    for (const one of heard) all.push(await one());
    expect(all.map(({ decision, reasons }) => [decision, reasons])).toEqual([["refused", ["no", "never"]], ["asked", ["sure?"]], ["allowed", ["fine"]]]);
  });

  test("a text longer than Claude Code's cap is cut to its beginning, each measured alone", async () => {
    const plugin = made([["UserPromptSubmit", calling("prompt")]], { prompt: [{ says: own("UserPromptSubmit", { additionalContext: "x".repeat(10_000) }) }, { says: own("UserPromptSubmit", { additionalContext: "y".repeat(10_001) }) }] });
    await using claude = open(plugin);
    expect((await claude.happened("UserPromptSubmit", null, { prompt: "a" })).context).toEqual(["x".repeat(10_000)]);
    const [cut = ""] = (await claude.happened("UserPromptSubmit", null, { prompt: "a" })).context;
    expect(cut.endsWith("y".repeat(2000))).toBe(true);
    expect(cut.length).toBeLessThan(2200);
  });
});

describe("FAILING", () => {
  const LATE = 0.3;
  interface Failure {
    readonly acts: Plan["acts"];
    readonly entry?: Members;
    readonly with?: Parameters<typeof made>[2];
    readonly came?: "failure" | "late";
  }
  const failures: Readonly<Record<string, Failure>> = {
    "an answer that says it failed": { acts: { guard: [{ fails: true, says: "{}" }] } },
    "a tool the server does not have": { acts: {} },
    "an answer that is no JSON": { acts: { guard: [{ says: "no objection" }] } },
    "an answer that is JSON and no object": { acts: { guard: [{ says: "[]" }] } },
    "an answer that sets no field of an answer": { acts: { guard: [{ says: "{\"reason\":\"no\",\"ok\":true}" }] } },
    "an answer for another event": { acts: { guard: [{ says: own("Stop", { additionalContext: "a" }) }] } },
    "an answer with no event's name": { acts: { guard: [{ says: "{\"hookSpecificOutput\":{\"permissionDecision\":\"deny\"}}" }] } },
    "a decision that is none": { acts: { guard: [{ says: own("PreToolUse", { permissionDecision: "refuse" }) }] } },
    "an answer of two texts": { acts: { guard: [{ result: { content: [{ type: "text", text: "{}" }, { type: "text", text: "{}" }] } }] } },
    "an answer that comes too late": { acts: { guard: [{ after: 5 }] }, entry: { timeout: LATE }, came: "late" },
    "a server that is still not up at the limit": { acts: { guard: [{}] }, entry: { timeout: LATE }, with: { plan: { opensAfter: 5 } }, came: "late" },
    "a server that ends under the call": { acts: { guard: [{ dies: true }] } },
    "a server that cannot start": { acts: {}, with: { server: { command: "/no/such/program" } } },
    "a server that ends as it starts": { acts: {}, with: { plan: { starts: 0 } } },
    "a server by another name": { acts: { guard: [{}] }, entry: { server: "plugin:made:other" } },
  };
  for (const [name, { acts, entry = {}, with: part = {}, came = "failure" }] of Object.entries(failures)) {
    test(`${name}: the call goes on where the entry is open, and is refused where it is closed`, async () => {
      const read = { file_path: "/a" };
      for (const closed of [false, true]) {
        const plugin = made([["PreToolUse", calling("guard", { ...entry, ...(closed ? { onFailure: "block" } : {}) })]], acts, part);
        await using claude = open(plugin);
        let ran = 0;
        const call = await claude.call("Read", read, { runs: () => { ran += 1; return PASSED; } });
        const verb = came === "late" ? "timed out" : "failed";
        expect({ closed, ran, came: call.before.entries, decision: call.before.decision, failed: call.result.failed }).toEqual({ closed, ran: closed ? 0 : 1, came: [{ tool: "guard", came }], decision: closed ? "refused" : "none", failed: closed });
        if (closed) expect(call.result.text).toStartWith(`PreToolUse:Read hook error: [${String(entry["server"] ?? "plugin:made:srv")}/guard]: ${verb}; blocking because onFailure is "block" and the hook got no usable answer from its MCP server.`);
      }
    });
  }

  test("an answer that says nothing, empty or with no item, is no failure", async () => {
    const plugin = made([["PreToolUse", calling("guard", { onFailure: "block" })]], { guard: [{ says: "" }, { says: " {}\n" }, { result: { content: [] } }] });
    await using claude = open(plugin);
    for (const _ of [1, 2, 3]) expect(await claude.happened("PreToolUse", "Read", { tool_input: {} })).toEqual({ ...NOTHING, entries: [{ tool: "guard", came: "answer" }] });
  });

  test("a closed entry that fails blocks on the four events that can be blocked so, and on no other", async () => {
    const plugin = made(KINDS.map((kind) => [kind, calling("guard", { onFailure: "block" })] as const), { guard: [{ fails: true }] });
    await using claude = open(plugin);
    const blocked: string[] = [];
    for (const kind of KINDS) {
      const heard = await claude.happened(kind, ...ONE[kind]);
      expect(heard.entries).toEqual([{ tool: "guard", came: "failure" }]);
      if (heard.decision === "refused") blocked.push(kind);
    }
    expect(blocked.sort()).toEqual(["PermissionRequest", "PreToolUse", "UserPromptExpansion", "UserPromptSubmit"]);
  });

  test("an entry that fails closed wins over one that allows", async () => {
    const allow = own("PermissionRequest", { decision: { behavior: "allow" } });
    const plugin = made([["PermissionRequest", calling("grant")], ["PermissionRequest", calling("guard", { onFailure: "block" })]], { grant: [{ says: allow }], guard: [{ fails: true }] });
    await using claude = open(plugin);
    expect((await claude.happened("PermissionRequest", "Bash", { tool_input: { command: "ls" } })).decision).toBe("refused");
  });

  test("a late entry ends at its own limit, its server is told, and what it says later is dropped", async () => {
    const plugin = made([["PreToolUse", calling("guard", { timeout: LATE })]], { guard: [{ after: LATE * 2, says: deny("too late") }, {}] });
    await using claude = open(plugin);
    await claude.tools();
    const from = performance.now();
    expect((await claude.happened("PreToolUse", "Read", { tool_input: {} })).entries).toEqual([{ tool: "guard", came: "late" }]);
    const took = performance.now() - from;
    expect(took).toBeGreaterThanOrEqual(LATE * 1000 - 5);
    expect(took).toBeLessThan(LATE * 2000);
    await Bun.sleep(LATE * 2000);
    expect(await claude.happened("PreToolUse", "Read", { tool_input: {} })).toEqual({ ...NOTHING, entries: [{ tool: "guard", came: "answer" }] });
    const asked = plugin.sent().filter(({ method }) => method === "tools/call");
    expect(plugin.sent()).toContainEqual({ jsonrpc: "2.0", method: "notifications/cancelled", params: { requestId: asked[0]?.["id"], reason: containing("aborted") } });
  });

  test("the limit of an entry that names none is the documentation's", () => {
    const plugin = readPlugin(made([["PreToolUse", calling("a")], ["UserPromptSubmit", calling("a")], ["Stop", calling("a", { timeout: 7 })]]).folder);
    expect(plugin.entries.map(({ event, seconds }) => [event, seconds])).toEqual([["PreToolUse", 600], ["UserPromptSubmit", 30], ["Stop", 7]]);
  });
});

describe("CALL", () => {
  const AROUND: Listed = [
    ["PreToolUse", calling("before", { input: { id: "${tool_use_id}", name: "${tool_name}", input: "${tool_input}", agent: "${agent_id}" } })],
    ["PermissionRequest", calling("asked", { input: { id: "${tool_use_id}", name: "${tool_name}", input: "${tool_input}" } })],
    ["PostToolUse", calling("after", { input: { id: "${tool_use_id}", name: "${tool_name}", input: "${tool_input}", response: "${tool_response}" } })],
    ["PostToolUseFailure", calling("failed", { input: { id: "${tool_use_id}", name: "${tool_name}", error: "${error}", mark: "${is_interrupt}" } })],
  ];
  const QUIET: Plan["acts"] = { before: [{}], asked: [{}], after: [{}], failed: [{}] };

  test("a call the event before it refuses does not run, no event follows it, and Claude reads the reason", async () => {
    const plugin = made(AROUND, { ...QUIET, before: [{ says: deny("bionic: not here.") }] });
    await using claude = open(plugin);
    let ran = false;
    const call = await claude.call("Bash", { command: "git commit" }, { runs: () => { ran = true; return PASSED; } });
    expect(call).toMatchObject({ ran: false, asked: null, after: null, result: { text: "PreToolUse:Bash hook error: bionic: not here.", failed: true } });
    expect({ ran, called: plugin.called() }).toEqual({ ran: false, called: ["before"] });
  });

  test("a call nobody objects to runs between its two events, which carry one id", async () => {
    const plugin = made(AROUND, QUIET);
    await using claude = open(plugin);
    const order: string[] = [];
    const call = await claude.call("Bash", { command: "ls" }, { runs: (input, id) => { order.push(...plugin.called(), `runs ${String(input["command"])}`, id); return shell.passed("a\n"); } });
    expect(order).toEqual(["before", "runs ls", call.id]);
    expect(call.id).toMatch(/^toolu_\w{24}$/);
    expect(call).toMatchObject({ ran: true, asked: null, result: { text: "a\n", failed: false }, after: { entries: [{ tool: "after", came: "answer" }] } });
    expect(plugin.calls("before")).toEqual([{ id: call.id, name: "Bash", input: "{\"command\":\"ls\"}", agent: "" }]);
    expect(plugin.calls("after")).toMatchObject([{ id: call.id, name: "Bash", input: "{\"command\":\"ls\"}" }]);
    expect((await claude.call("Bash", { command: "ls" })).id).not.toBe(call.id);
  });

  test("an input the event before a call changes is the one that runs and the one the event after reports", async () => {
    const input = { command: "bun test", timeout: 600_000 };
    const plugin = made(AROUND, { ...QUIET, before: [{ says: own("PreToolUse", { updatedInput: input }) }] });
    await using claude = open(plugin);
    let ran: unknown;
    await claude.call("Bash", { command: "bun test" }, { runs: (given) => { ran = given; return PASSED; } });
    expect(ran).toEqual(input);
    expect(plugin.calls("after")[0]?.["input"]).toBe(JSON.stringify(input));
  });

  test("a command another hook rewrote is seen as typed by the event before the call and as rewritten by the event after it", async () => {
    const plugin = made(AROUND, QUIET);
    await using claude = open(plugin);
    let ran: unknown;
    const call = await claude.call("Bash", { command: "ls" }, { rewritten: { command: "guard ls" }, needsPermission: true, answers: "person-yes", runs: (given) => { ran = given; return PASSED; } });
    expect(ran).toEqual({ command: "guard ls" });
    expect(["before", "asked", "after"].map((tool) => [plugin.calls(tool)[0]?.["input"], plugin.calls(tool)[0]?.["id"]])).toEqual([
      ["{\"command\":\"ls\"}", call.id], ["{\"command\":\"guard ls\"}", ""], ["{\"command\":\"guard ls\"}", call.id],
    ]);
  });

  // ---- a question

  const allow = own("PermissionRequest", { decision: { behavior: "allow" } });
  const refuse = own("PermissionRequest", { decision: { behavior: "deny", message: "bionic: the grant ends here." } });
  type Question = readonly [name: string, before: string, request: string, how: { readonly needsPermission?: true; readonly answers?: "person-yes" | "person-no" | "another-hook" }, mode: NonNullable<Setting["mode"]>, requested: boolean, ran: boolean, text: unknown];
  const questions: readonly Question[] = [
    ["the plugin asks and there is nobody: refused, and no permission is requested", ask("sure?"), allow, {}, "default", false, false, "sure?"],
    ["nor does a mode that skips permissions answer for a person", ask("sure?"), allow, {}, "bypassPermissions", false, false, "sure?"],
    ["nor does another hook", ask("sure?"), "{}", { answers: "another-hook" }, "default", false, false, "sure?"],
    ["the plugin asks and the person says yes", ask("sure?"), "{}", { answers: "person-yes" }, "default", true, true, "done"],
    ["the plugin asks and the person says yes in a mode that skips permissions", ask("sure?"), "{}", { answers: "person-yes" }, "bypassPermissions", true, true, "done"],
    ["the plugin asks and the person says no", ask("sure?"), "{}", { answers: "person-no" }, "default", true, false, containing("doesn't want to proceed")],
    ["a rule of Claude Code's asks and there is nobody", "{}", "{}", { needsPermission: true }, "default", true, false, containing("haven't granted it yet")],
    ["a rule asks and the person says yes", "{}", "{}", { needsPermission: true, answers: "person-yes" }, "default", true, true, "done"],
    ["a rule asks and the person says no", "{}", "{}", { needsPermission: true, answers: "person-no" }, "default", true, false, containing("doesn't want to proceed")],
    ["a rule asks and another hook answers", "{}", "{}", { needsPermission: true, answers: "another-hook" }, "default", true, true, "done"],
    ["a rule asks and the plugin's own entry allows", "{}", allow, { needsPermission: true }, "default", true, true, "done"],
    ["a rule asks and the plugin's own entry refuses, whoever would say yes", "{}", refuse, { needsPermission: true, answers: "another-hook" }, "default", true, false, "bionic: the grant ends here."],
    ["a rule asks and the mode auto answers", "{}", refuse, { needsPermission: true }, "auto", false, true, "done"],
    ["a rule asks and the mode that skips permissions answers", "{}", refuse, { needsPermission: true }, "bypassPermissions", false, true, "done"],
    ["a rule asks in a mode that never asks", "{}", "{}", { needsPermission: true, answers: "person-yes" }, "dontAsk", true, false, containing("don't ask mode")],
    ["the plugin has allowed it before the rule asks", own("PreToolUse", { permissionDecision: "allow" }), refuse, { needsPermission: true }, "default", false, true, "done"],
  ];
  for (const [name, before, request, how, mode, requested, ran, text] of questions) {
    test(name, async () => {
      const plugin = made(AROUND, { ...QUIET, before: [{ says: before }], asked: [{ says: request }] });
      await using claude = open(plugin, { mode });
      const call = await claude.call("Read", { file_path: "/a" }, { ...how, runs: () => shell.passed("done") });
      expect<unknown>({ ran: call.ran, requested: call.asked !== null, text: call.result.text, failed: call.result.failed }).toEqual({ ran, requested, text, failed: !ran });
      expect(plugin.called()).toEqual(["before", ...(requested ? ["asked"] : []), ...(ran ? ["after"] : [])]);
    });
  }

  // ---- a tool of the plugin's own

  const TOOLS: readonly Members[] = [
    { name: "status", description: "Says it.", inputSchema: { type: "object" } },
    { name: "version", description: "Says it at once.", inputSchema: { type: "object" }, _meta: { "anthropic/alwaysLoad": true } },
    { name: "before", description: "An entrance.", inputSchema: { type: "object" }, _meta: { ui: { visibility: ["app"] } } },
  ];
  const OWN = "mcp__plugin_made_srv__";

  test("Claude is offered the server's tools under their long names, and never a hidden one", async () => {
    const plugin = made(AROUND, { ...QUIET, status: [{ says: "up" }] }, { plan: { tools: TOOLS } });
    await using claude = open(plugin);
    expect(await claude.tools()).toEqual([
      { name: `${OWN}status`, description: "Says it.", input: { type: "object" }, atOnce: false },
      { name: `${OWN}version`, description: "Says it at once.", input: { type: "object" }, atOnce: true },
    ]);
    for (const name of [`${OWN}before`, `${OWN}none`, "mcp__plugin_made_other__status"]) expect(await claude.call(name, {})).toMatchObject({ ran: false, before: NOTHING, result: { text: `No such tool available: ${name}`, failed: true } });
    expect(plugin.called()).toEqual([]);
  });

  test("a call of one is sent to the server with the id its event carried, and its answer goes to Claude and to the event after", async () => {
    const plugin = made(AROUND, { ...QUIET, status: [{ says: "up" }, { says: "down", fails: true }] }, { plan: { tools: TOOLS } });
    await using claude = open(plugin);
    const call = await claude.call(`${OWN}status`, { run: "a" });
    expect(call).toMatchObject({ ran: true, result: { text: "up", failed: false } });
    expect(plugin.sent().find(({ params }) => isObject(params) && params["name"] === "status")?.["params"]).toEqual({ name: "status", arguments: { run: "a" }, _meta: { "claudecode/toolUseId": call.id, progressToken: A_NUMBER } });
    expect(plugin.calls("before")).toEqual([{ id: call.id, name: `${OWN}status`, input: "{\"run\":\"a\"}", agent: "" }]);
    expect(plugin.calls("after")[0]?.["response"]).toBe("[{\"type\":\"text\",\"text\":\"up\"}]");

    const second = await claude.call(`${OWN}status`, {});
    expect(second.result).toEqual({ text: "down", failed: true });
    expect(plugin.calls("failed")).toEqual([{ id: second.id, name: `${OWN}status`, error: "down", mark: "false" }]);
    expect(plugin.called()).toEqual(["before", "status", "after", "before", "status", "failed"]);
  });

  test("a call put to the server with no event before it goes by any name, with an id or with none", async () => {
    const plugin = made(AROUND, QUIET, { plan: { tools: TOOLS } });
    await using claude = open(plugin);
    expect(await claude.send("before", { a: "1" }, "toolu_9")).toEqual({ text: "{}", failed: false });
    expect(await claude.send("before", { a: "2" }, null)).toEqual({ text: "{}", failed: false });
    expect((await claude.send("none", {}, null)).failed).toBe(true);
    expect(plugin.sent().filter(({ method }) => method === "tools/call").map(({ params }) => params)).toMatchObject([
      { name: "before", arguments: { a: "1" }, _meta: { "claudecode/toolUseId": "toolu_9" } }, { name: "before", arguments: { a: "2" } }, { name: "none" },
    ]);
    expect(Object.keys(objectOf(plugin.sent().filter(({ method }) => method === "tools/call")[1]?.["params"]))).toEqual(["name", "arguments"]);
  });

  // ---- how a shell call ends

  const ended = async (ending: Ending, input: Members = { command: "make" }): Promise<{ readonly plugin: Made; readonly result: { readonly text: string; readonly failed: boolean } }> => {
    const plugin = made(AROUND, QUIET);
    await using claude = open(plugin);
    return { plugin, result: (await claude.call("Bash", input, { runs: () => ending })).result };
  };
  const report = (plugin: Made): unknown => parsed(String(plugin.calls("after")[0]?.["response"]));

  test("a command that passed sends the event after the call, which holds no exit code", async () => {
    const { plugin } = await ended(shell.passed("post-ok", "a warning"));
    expect(plugin.called()).toEqual(["before", "after"]);
    expect(report(plugin)).toEqual({ stdout: "post-ok", stderr: "a warning", interrupted: false, isImage: false, noOutputExpected: false });
  });

  test("a command that failed sends the failure event, whose first line is the exit code", async () => {
    const { plugin, result } = await ended(shell.failed(1, "ls: no such file"));
    expect(plugin.called()).toEqual(["before", "failed"]);
    expect(plugin.calls("failed")).toMatchObject([{ error: "Exit code 1\nls: no such file", mark: "false" }]);
    expect(result).toEqual({ text: "Exit code 1\nls: no such file", failed: true });
    expect((await ended(shell.failed(3))).plugin.calls("failed")).toMatchObject([{ error: "Exit code 3" }]);
    for (const wrong of [0, 256, 1.5]) expect(() => shell.failed(wrong)).toThrow("no exit code of a command that failed");
  });

  test("a command that ran out its time sends the failure event with an exit code of 128 or more", async () => {
    const { plugin } = await ended(shell.failed(143, "Command timed out"));
    expect(plugin.called()).toEqual(["before", "failed"]);
    expect(plugin.calls("failed")).toMatchObject([{ error: "Exit code 143\nCommand timed out", mark: "false" }]);
  });

  test("a command that was interrupted sends the failure event with the mark and no exit code", async () => {
    const { plugin, result } = await ended(shell.interrupted());
    expect(plugin.called()).toEqual(["before", "failed"]);
    expect(plugin.calls("failed")).toMatchObject([{ mark: "true" }]);
    expect(plugin.calls("failed")[0]?.["error"]).not.toMatch(/Exit code/);
    expect(result.failed).toBe(true);
  });

  test("a command Claude Code refuses itself after the event before it sends neither event", async () => {
    const { plugin, result } = await ended(shell.unreported("outside the project's folder"));
    expect(plugin.called()).toEqual(["before"]);
    expect(result).toEqual({ text: "outside the project's folder", failed: true });
  });

  test("a command in the foreground that went on in the background sends the event after the call with a background task's id and no exit result", async () => {
    const { plugin } = await ended(shell.wentOn("running"));
    expect(plugin.called()).toEqual(["before", "after"]);
    expect(report(plugin)).toEqual({ stdout: "running", stderr: "", interrupted: false, isImage: false, noOutputExpected: false, backgroundTaskId: matching(/^b\w{8}$/), backgroundOutputPath: A_TEXT });
    expect(JSON.stringify(plugin.sent())).not.toContain("Exit code");
  });

  test("a command started in the background is reported at its start and not at its end, however it ends", async () => {
    for (const ending of [shell.passed("later"), shell.failed(2, "later"), shell.interrupted()]) {
      const plugin = made(AROUND, QUIET);
      await using claude = open(plugin);
      let before: readonly string[] = [];
      const { result } = await claude.call("Bash", { command: "sleep 6", run_in_background: true }, { runs: () => { before = plugin.called(); return ending; } });
      expect([before, plugin.called()]).toEqual([["before", "after"], ["before", "after"]]);
      expect(report(plugin)).toMatchObject({ stdout: "", interrupted: false, backgroundTaskId: matching(/^b\w{8}$/) });
      expect(result.failed).toBe(false);
    }
  });

  test("a report can be marked interrupted, and can have a shape Claude Code does not send", async () => {
    expect(report((await ended(shell.cutOff("half"))).plugin)).toMatchObject({ stdout: "half", interrupted: true });
    expect(report((await ended({ ends: "passed", response: { odd: [1] }, text: "" })).plugin)).toEqual({ odd: [1] });
    expect((await ended({ ends: "passed", response: "a text", text: "" })).plugin.calls("after")[0]?.["response"]).toBe("a text");
  });
});

describe("AGENT", () => {
  const input = { id: "${agent_id}", type: "${agent_type}" };
  const LIST: Listed = [
    ["PreToolUse", calling("before", { input: { ...input, name: "${tool_name}", call: "${tool_use_id}" } })], ["PostToolUse", calling("after", { input: { ...input, call: "${tool_use_id}", response: "${tool_response}" } })],
    ["SubagentStart", calling("start", { input: { ...input, call: "${tool_use_id}" } })], ["SubagentStop", calling("end", { input: { ...input, said: "${last_assistant_message}", active: "${stop_hook_active}", call: "${tool_use_id}" } })],
  ];
  const QUIET: Plan["acts"] = { before: [{}], after: [{}], start: [{ says: own("SubagentStart", { additionalContext: "your page" }) }], end: [{}] };
  const BRIEF = { description: "Build it", prompt: "Build the row.", subagent_type: "made:builder" };

  test("one in the foreground: its calls and its end come before the event after the call that started it, and only that joins the two", async () => {
    const plugin = made(LIST, QUIET);
    await using claude = open(plugin);
    const agent = await claude.startAgent(BRIEF, async (caller) => {
      await caller.call("Read", { file_path: "/a" });
      return "Done.";
    });
    const ends = await agent.ends;
    expect(agent.id).toMatch(/^a[0-9a-f]{16}$/);
    expect(plugin.called()).toEqual(["before", "start", "before", "after", "end", "after"]);
    expect(agent.start?.context).toEqual(["your page"]);
    expect(plugin.calls("before")).toMatchObject([{ id: "", type: "", name: "Agent", call: agent.call.id }, { id: agent.id, type: "made:builder", name: "Read" }]);
    expect(plugin.calls("start")).toEqual([{ id: String(agent.id), type: "made:builder", call: "" }]);
    expect(plugin.calls("end")).toEqual([{ id: String(agent.id), type: "made:builder", said: "Done.", active: "false", call: "" }]);
    expect(plugin.calls("after").at(-1)).toMatchObject({ id: "", type: "", call: agent.call.id });
    expect(parsed(String(plugin.calls("after").at(-1)?.["response"]))).toMatchObject({ status: "completed", agentId: agent.id, agentType: "made:builder", content: [{ type: "text", text: "Done." }] });
    expect({ ends: ends.length, text: agent.call.result.text }).toEqual({ ends: 1, text: "Done." });
  });

  test("one in the background: the event after the call comes at its launch, before its first call and its end", async () => {
    const plugin = made(LIST, QUIET);
    await using claude = open(plugin);
    const gate = Promise.withResolvers<void>();
    const agent = await claude.startAgent({ ...BRIEF, run_in_background: true }, async (caller) => {
      await gate.promise;
      await caller.call("Read", { file_path: "/a" });
      return null;
    });
    expect(plugin.called()).toEqual(["before", "start", "after"]);
    expect(parsed(String(plugin.calls("after")[0]?.["response"]))).toMatchObject({ status: "async_launched", isAsync: true, agentId: agent.id });
    // The session goes on beside it.
    await claude.call("Glob", {});
    gate.resolve();
    expect(await agent.ends).toHaveLength(1);
    expect(plugin.called()).toEqual(["before", "start", "after", "before", "after", "before", "after", "end"]);
    expect(plugin.calls("end")[0]?.["said"]).toBe("");
  });

  test("an agent that is held works on with what it was told, and its next end says so", async () => {
    const plugin = made(LIST, { ...QUIET, end: [{ says: "{\"decision\":\"block\",\"reason\":\"Write the report.\"}" }, { says: own("SubagentStop", { additionalContext: "And the log." }) }, {}] });
    await using claude = open(plugin);
    const told: (readonly string[])[] = [];
    const agent = await claude.startAgent(BRIEF, async (_, held) => { told.push(held); return `end ${told.length}`; });
    expect(told).toEqual([[], ["Write the report."], ["And the log."]]);
    expect((await agent.ends).map(({ held }) => held)).toEqual([true, true, false]);
    expect(plugin.calls("end")).toMatchObject([{ said: "end 1", active: "false" }, { said: "end 2", active: "true" }, { said: "end 3", active: "true" }]);
    expect(agent.call.result.text).toBe("end 3");
  });

  test("an agent whose start is refused never starts, and an agent may start one of its own", async () => {
    const plugin = made(LIST, { ...QUIET, before: [{ says: deny("no room") }, {}] });
    await using claude = open(plugin);
    const none = await claude.startAgent(BRIEF, () => Promise.reject(new Error("it ran")));
    expect(none).toMatchObject({ id: null, start: null, call: { ran: false } });
    expect(await none.ends).toEqual([]);
    expect(plugin.called()).toEqual(["before"]);

    let inner: string | null = null;
    const outer = await claude.startAgent(BRIEF, async (caller) => { ({ id: inner } = await caller.startAgent({ ...BRIEF, subagent_type: "Explore" }, async () => "a")); return "b"; });
    expect(plugin.calls("before").slice(1)).toMatchObject([{ id: "" }, { id: outer.id, type: "made:builder", name: "Agent" }]);
    expect(plugin.calls("start").map(({ id, type }) => [id, type])).toEqual([[outer.id, "made:builder"], [inner, "Explore"]]);
  });
});

describe("TURN-END", () => {
  const LIST: Listed = [["Stop", calling("end", { input: { said: "${last_assistant_message}", active: "${stop_hook_active}", running: "${background_tasks}" } })], ["UserPromptSubmit", calling("prompt")]];

  test("the event comes with the last message, without the field, or not at all", async () => {
    // The whole input tells a field that is empty from one that is not there, which no entry can.
    const plugin = made(LIST, { end: [{}], prompt: [{}] });
    await using claude = open(plugin);
    expect(await claude.turnEnds({ said: "Shall I?\nReply: yes" })).toMatchObject({ held: false, sent: { last_assistant_message: "Shall I?\nReply: yes" } });
    const without = await claude.turnEnds("without-the-message");
    expect(Object.hasOwn(without?.sent ?? { last_assistant_message: "" }, "last_assistant_message")).toBe(false);
    expect(await claude.turnEnds("lost")).toBeNull();
    expect(plugin.calls("end")).toEqual([{ said: "Shall I?\nReply: yes", active: "false", running: "[]" }, { said: "", active: "false", running: "[]" }]);
  });

  test("a turn that is held goes on, and its next end says so, until a new prompt", async () => {
    const plugin = made(LIST, { end: [{ says: "{\"decision\":\"block\",\"reason\":\"Close the run.\"}" }, { says: own("Stop", { additionalContext: "One more." }) }, {}], prompt: [{}] });
    await using claude = open(plugin);
    expect(await claude.turnEnds({ said: "a" })).toMatchObject({ held: true, decision: "refused", reasons: ["Close the run."] });
    expect(await claude.turnEnds({ said: "b" })).toMatchObject({ held: true, decision: "none", context: ["One more."] });
    expect(await claude.turnEnds({ said: "c" })).toMatchObject({ held: false });
    await claude.turnEnds({ said: "d" }, { background_tasks: [{ id: "b1" }] });
    expect(plugin.calls("end").map(({ active }) => active)).toEqual(["false", "true", "true", "false"]);
    expect(plugin.calls("end").at(-1)?.["running"]).toBe("[{\"id\":\"b1\"}]");
  });

  test("a new prompt ends what an earlier hold said", async () => {
    const plugin = made(LIST, { end: [{ says: "{\"decision\":\"block\",\"reason\":\"no\"}" }], prompt: [{}] });
    await using claude = open(plugin);
    await claude.turnEnds({ said: "a" });
    await claude.happened("UserPromptSubmit", null, { prompt: "stop now" });
    await claude.turnEnds({ said: "b" });
    expect(plugin.calls("end").map(({ active }) => active)).toEqual(["false", "false"]);
  });
});

describe("CORE", () => {
  const LIST: Listed = [["PreToolUse", calling("guard", { onFailure: "block" })]];
  const look = (claude: ClaudeCode): Promise<Heard> => claude.happened("PreToolUse", "Read", { tool_input: {} });

  test("it is started as the plugin declares it, once, in the project's folder, and opened as Claude Code opens it", async () => {
    const plugin = made(LIST, { guard: [{}] }, { server: { env: { MINE: "${CLAUDE_PLUGIN_ROOT}/x", OTHER: "${NOT_SET:-else}" } } });
    await using claude = open(plugin, { version: "2.1.400" });
    await Promise.all([look(claude), look(claude), claude.tools()]);
    const [start, ...more] = plugin.starts();
    expect(more).toEqual([]);
    expect(start).toMatchObject({ folder: PROJECT, words: [plugin.folder], env: { MINE: `${plugin.folder}/x`, OTHER: "else", CLAUDE_PLUGIN_ROOT: plugin.folder, CLAUDE_PROJECT_DIR: PROJECT, CLAUDE_CODE_SESSION_ID: "session-1" } });
    expect(plugin.sent().slice(0, 4)).toMatchObject([
      { method: "server/discover", id: A_TEXT }, { method: "initialize", params: { protocolVersion: "2025-11-25", clientInfo: { name: "claude-code", version: "2.1.400" } } },
      { method: "notifications/initialized" }, { method: "tools/list" },
    ]);
    expect(Object.hasOwn(plugin.sent()[2] ?? { id: 0 }, "id")).toBe(false);
  });

  test("its environment can name another session than its events do, and hold what the test puts there", async () => {
    const plugin = made([["PreToolUse", calling("guard", { input: { session: "${session_id}" } })]], { guard: [{}] });
    await using claude = open(plugin, { coreSession: "session-0", env: { AI_AGENT: "another", LANG: undefined } });
    await look(claude);
    expect(plugin.starts()[0]?.env).toMatchObject({ CLAUDE_CODE_SESSION_ID: "session-0", AI_AGENT: "another" });
    expect(Object.keys(plugin.starts()[0]?.env ?? { LANG: "" })).not.toContain("LANG");
    expect(plugin.calls("guard")).toEqual([{ session: "session-1" }]);
  });

  test("one that ended is started again when it is next needed, and one that was ended by the test too", async () => {
    const plugin = made(LIST, { guard: [{}, { dies: true }] });
    await using claude = open(plugin);
    expect((await look(claude)).decision).toBe("none");
    expect((await look(claude)).decision).toBe("refused");
    expect((await look(claude)).decision).toBe("none");
    await claude.endCore();
    expect(plugin.starts()).toHaveLength(2);
    expect((await look(claude)).decision).toBe("none");
    expect(new Set(plugin.starts().map(({ pid }) => pid)).size).toBe(3);
  });

  test("one that failed to start is not tried again in the session, its tools are not offered, and a call of one it had offered fails", async () => {
    const never = made(LIST, { guard: [{}], status: [{}] }, { plan: { starts: 0 } });
    await using claude = open(never);
    for (const _ of [1, 2]) expect((await look(claude)).decision).toBe("refused");
    expect(never.starts()).toHaveLength(1);
    expect(await claude.tools()).toEqual([]);

    const once = made([], { status: [{}] }, { plan: { starts: 1 } });
    await using other = open(once);
    await other.tools();
    await other.endCore();
    for (const _ of [1, 2]) expect((await other.call("mcp__plugin_made_srv__status", {})).result).toEqual({ text: 'MCP server "plugin:made:srv" is not connected', failed: true });
    expect(once.starts()).toHaveLength(2);
  });

  test("a call under way as it ends comes back as a failure", async () => {
    const plugin = made([], { status: [{ after: 30 }] });
    await using claude = open(plugin);
    const call = claude.call("mcp__plugin_made_srv__status", {});
    while (plugin.called().length === 0) await Bun.sleep(5);
    await claude.endCore();
    expect((await call).result).toEqual({ text: "Connection closed", failed: true });
  });

  test("the end of the session ends it by the signal Claude Code sends, and nothing is started after", async () => {
    const plugin = made(LIST, { guard: [{}] });
    const claude = open(plugin);
    await look(claude);
    await claude.close();
    expect(existsSync(join(plugin.folder, "told-to-end"))).toBe(true);
    await expect(look(claude)).rejects.toThrow("the session has ended");
    expect(plugin.starts()).toHaveLength(1);
  });

  test("a line of its that is no message is kept for the test to see, and so is what it prints as an error", async () => {
    const plugin = made(LIST, { guard: [{}] }, { plan: { stray: "a stray line" } });
    await using claude = open(plugin);
    expect((await look(claude)).decision).toBe("none");
    expect(claude.printed()).toBe("a stray line\n");
    const broken = made(LIST, {}, { server: { args: ["/no/such/file.ts"] } });
    await using other = open(broken);
    await look(other);
    expect(other.printed()).toContain("/no/such/file.ts");
  });
});

describe("READING", () => {
  test("what the manifest names is read after the files at the standard places, and of two servers by one name the later stands", () => {
    const { folder } = made([["Stop", calling("first")]]);
    write(folder, "more/hooks.json", { description: "more", hooks: listOf([["Stop", calling("second")]]) });
    write(folder, "more/servers.json", { mcpServers: { srv: { command: "b" }, two: { command: "c" } } });
    write(folder, ".claude-plugin/plugin.json", { name: "made", hooks: ["./more/hooks.json", listOf([["Stop", calling("third")]])], mcpServers: "./more/servers.json" });
    const { entries, servers } = readPlugin(folder);
    expect(entries.map(({ tool }) => tool)).toEqual(["first", "second", "third"]);
    expect(servers.map(({ name, prefix, command }) => [name, prefix, command])).toEqual([["plugin:made:srv", "mcp__plugin_made_srv__", "b"], ["plugin:made:two", "mcp__plugin_made_two__", "c"]]);
  });

  const wrong: readonly (readonly [string, Members, string])[] = [
    ["an event there is none of", { PreToolUze: [] }, "no event of Claude Code's by the name PreToolUze"],
    ["an entry that starts a program", { Stop: [{ hooks: [{ type: "command", command: "x" }] }] }, "is no call of a tool: command"],
    ["a condition of an entry", { Stop: [{ hooks: [calling("a", { if: "Bash(git *)" })] }] }, "does not model if"],
    ["a member of a group", { Stop: [{ hooks: [], matchers: "a" }] }, "does not model matchers"],
    ["another word for the failure", { Stop: [{ hooks: [calling("a", { onFailure: "deny" })] }] }, "neither \"continue\" nor \"block\""],
    ["a limit that is no number", { Stop: [{ hooks: [calling("a", { timeout: "10" })] }] }, "no number of seconds"],
    ["an entry with no tool", { Stop: [{ hooks: [calling("")] }] }, "the tool of an entry for Stop"],
    ["a matcher that is no text", { Stop: [{ matcher: 7, hooks: [] }] }, "a matcher of Stop"],
  ];
  for (const [name, hooks, why] of wrong) {
    test(`a list with ${name} ends the test`, () => {
      const { folder } = made([]);
      write(folder, "hooks/hooks.json", { hooks });
      expect(() => readPlugin(folder)).toThrow(why);
    });
  }

  test("a list without its outer member, a path out of the plugin and a server that is no program end it too", () => {
    const { folder } = made([]);
    for (const [manifest, why] of [[{ hooks: "./bare.json" }, "does not model Stop"], [{ hooks: "./../x.json" }, "leaves the plugin"], [{ mcpServers: { a: { type: "http", command: "a" } } }, "is of another kind"], [{ mcpServers: { a: { command: "a", cwd: "/" } } }, "does not model cwd"]] as const) {
      write(folder, "bare.json", { Stop: [] });
      write(folder, ".claude-plugin/plugin.json", { name: "made", ...manifest });
      expect(() => readPlugin(folder)).toThrow(why);
    }
  });

  test("an answer the stub has no rule for ends the test, and is not passed over", async () => {
    const answers = ["{\"continue\":false}", own("PreToolUse", { permissionDecision: "defer" }), own("PreToolUse", { decision: "block" }), "{\"decision\":\"block\",\"reason\":\"a\"}", JSON.stringify({ systemMessage: "a", more: 1 })];
    const plugin = made([["PreToolUse", calling("guard")]], { guard: answers.map((says) => ({ says })) });
    await using claude = open(plugin);
    for (const answer of answers) {
      const heard = claude.happened("PreToolUse", "Read", { tool_input: {} });
      await expect(heard, answer).rejects.toThrow("the stub does not model");
    }
  });
});

describe("SHIPPED", () => {
  /** Every module a file of the stub takes in, and what stands for one that cannot be read. */
  const taken = (text: string): readonly string[] => [
    ...[...text.matchAll(/\b(?:from|import)\s*\(?\s*(["'`])([^"'`]+)\1/g)].map(([, , path = ""]) => path),
    ...[...text.matchAll(/\b(?:import|require)\s*\(\s*(?!["'`])/g)].map(() => "a name made while running"),
  ];
  const strangers = (files: ReadonlyMap<string, string>): readonly string[] => [...files].flatMap(([path, text]) => taken(text)
    .filter((one) => !one.startsWith("node:") && !(one.startsWith("./") && !one.includes("..")))
    .map((one) => `${path} takes in ${one}`));

  test("the stub takes in nothing of the program, nor anything but its own files and the system's", () => {
    const files = sources("tests/stub");
    expect([...files.keys()]).toContain("tests/stub/claude-code.ts");
    expect(strangers(files)).toEqual([]);
    expect(taken(files.get("tests/stub/claude-code.ts") ?? "")).toContain("./plugin.ts");
    for (const [line, one] of [
      ['import { TABLE } from "../../payload/ts/events/table.ts";', "../../payload/ts/events/table.ts"], ['import type { EventName } from "../../payload/ts/events/table.ts";', "../../payload/ts/events/table.ts"],
      ['export * from "./../../payload/ts/core/ids.ts";', "./../../payload/ts/core/ids.ts"], ['import "../support/listed-event.ts";', "../support/listed-event.ts"],
      ['const found = await import("../../payload/ts/core/ids.ts");', "../../payload/ts/core/ids.ts"], ["const found = await import(join(root, path));", "a name made while running"],
    ] as const) expect(strangers(new Map([["tests/stub/a.ts", `${line}\n`]]))).toEqual([`tests/stub/a.ts takes in ${one}`]);
  });

  // The program's own entrances and its own protocol, behind handlers that say nothing: what is asked here is whether the list
  // brings each event to its entrance with every field it needs, and no rule has a part in that.
  const module = (path: string): string => JSON.stringify(join(ROOT, path));
  const CORE = `import { serve } from ${module("payload/ts/claude-code/protocol.ts")};
import { answerEntrance } from ${module("payload/ts/claude-code/events-in.ts")};
import { ENTRANCES } from ${module("payload/ts/claude-code/list-source.ts")};
import { EVENT_NAMES } from ${module("payload/ts/events/table.ts")};
import { clock } from ${module("payload/ts/system/clock.ts")};
import { SILENT } from ${module("tests/support/planted-rules.ts")};
const handlers = Object.fromEntries(EVENT_NAMES.map((name) => [name, async () => SILENT]));
await serve(process.stdin, (line) => process.stdout.write(line), clock, {
  version: "3.0.0", opened: () => {}, offered: async () => ENTRANCES, answer: (call, unwanted) => answerEntrance(call, handlers, clock, unwanted),
});
`;
  const LIST = readFileSync(join(ROOT, "payload/hooks/hooks.json"), "utf8");
  /** The plugin with its own name and its own list, or a changed one, and the program's entrances for a core. */
  function shipped(list: string = LIST, server: Members = {}): string {
    const folder = realpathSync(mkdtempSync(join(tmpdir(), "shipped-")));
    const { name } = readPlugin(join(ROOT, "payload"));
    writeFileSync(join(folder, "core.ts"), CORE);
    write(folder, ".claude-plugin/plugin.json", { name, mcpServers: { core: { command: process.execPath, args: ["${CLAUDE_PLUGIN_ROOT}/core.ts"], ...server } } });
    write(folder, "hooks/hooks.json", parsed(list));
    return folder;
  }
  const names = Object.keys(SAMPLES).filter((name): name is keyof typeof SAMPLES => Object.hasOwn(SAMPLES, name));
  const FIRED_TOGETHER = ["agent-start", "agent-start-task-pages", "agent-start-review-pages"];
  async function reported(claude: ClaudeCode, name: keyof typeof SAMPLES): Promise<Heard> {
    const sample: Members = SAMPLES[name];
    const kind = KINDS.find((one) => one === sample["hook_event_name"]);
    if (kind === undefined) throw new Error(`no event for ${name}`);
    const { matched } = EVENTS[kind];
    return claude.happened(kind, matched === null ? null : String(sample[matched]), sample);
  }
  /** What is wrong with a list, by what Claude Code would do with it: an event that does not reach its entrance, and one whose entrance lacks a field. */
  async function faults(folder: string): Promise<readonly string[]> {
    await using claude = open(folder);
    const found: string[] = [];
    for (const name of names) {
      const heard = await reported(claude, name);
      const expected = FIRED_TOGETHER.includes(name) ? FIRED_TOGETHER : [name];
      const answered = heard.entries.filter(({ came }) => came === "answer").map(({ tool }) => tool);
      if (answered.join() !== expected.join()) found.push(`${name}: ${answered.join(", ") || "nobody"} answered`);
      else if (heard.decision !== "none") found.push(`${name}: ${heard.decision}`);
    }
    return found;
  }
  /** The events of a list that are refused when the core cannot start. */
  async function closed(list: string): Promise<readonly string[]> {
    await using claude = open(shipped(list, { command: "/no/such/program" }));
    const refused: string[] = [];
    for (const name of names) if ((await reported(claude, name)).decision === "refused") refused.push(name);
    return refused;
  }

  test("each of the seventeen events reaches its entrance by the list as it ships, with its fields, and that entrance alone", async () => {
    expect(names).toHaveLength(17);
    expect(await faults(shipped())).toEqual([]);
  });

  test("with no core the closed events of the shipped list are refused and the others go on", async () => {
    const CLOSED = ["before-shell-command", "before-file-write", "before-agent-start", "before-task-stop", "before-skill", "before-bionic-tool", "command-page-expanded"];
    expect(await closed(LIST)).toEqual(CLOSED);
    const opened = LIST.replace('"timeout": 60,\n            "onFailure": "block"', '"timeout": 60');
    expect(opened).not.toBe(LIST);
    expect(await closed(opened)).toEqual(CLOSED.slice(1));
  });

  const without = (list: string, event: string): string => {
    const { hooks } = objectOf(parsed(list));
    return JSON.stringify({ hooks: Object.fromEntries(Object.entries(objectOf(hooks)).filter(([name]) => name !== event)) });
  };
  const planted: readonly (readonly [string, (list: string) => string, readonly string[]])[] = [
    ["a guardrail's matcher misspelt", (list) => list.replace('"matcher": "TaskStop"', '"matcher": "StopTask"'), ["before-task-stop: nobody answered"]],
    ["a whole name where a pattern is needed", (list) => list.replace("^mcp__plugin_bionic_core__.+$", "mcp__plugin_bionic_core"), ["before-bionic-tool: nobody answered"]],
    ["a name taken out of a matcher", (list) => list.replace("Write|Edit|NotebookEdit", "Edit|NotebookEdit"), ["before-file-write: nobody answered"]],
    ["an entry that calls another entrance", (list) => list.replace('"tool": "turn-end"', '"tool": "agent-turn-end"'), ["turn-end: agent-turn-end answered"]],
    ["the server under another name", (list) => list.replaceAll("plugin:bionic:core", "plugin:bionic:cor"), names.map((name) => `${name}: nobody answered`)],
    ["a field left out", (list) => list.replace(/,\s*"tool_input": "\$\{tool_input\}"/, ""), ["before-shell-command: refused"]],
    ["an event taken out", (list) => without(list, "UserPromptSubmit"), ["prompt-submitted: nobody answered"]],
  ];
  for (const [name, change, why] of planted) {
    test(`a list with ${name} is told of`, async () => {
      expect(change(LIST)).not.toBe(LIST);
      expect(await faults(shipped(change(LIST)))).toEqual([...why]);
    });
  }
});
