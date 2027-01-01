// The protocol of a tool server, as far as bionic speaks it: one message of JSON to a line, in and out. It reads each message into a
// typed value or refuses it with a reason, and it stays up whatever comes in. Nothing else may write to the stream it writes to, for
// one stray line breaks it. Its sentences stand here and not with the other wordings, because it must be able to speak when nothing
// else of the program loads, and none of them repeats what came in.
import { parseId, type ToolCallId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Clock } from "../system/clock.ts";
import { LIMITS } from "./limits.ts";

// ---- what the rest of the program gives and is given

export interface Offered {
  readonly name: string;
  readonly description: string;
  /** A JSON Schema of an object. */
  readonly arguments: Readonly<Record<string, unknown>>;
  /** To Claude with its arguments from the start, to Claude by its name until it asks for them, or to listed events and never to Claude. */
  readonly offered: "at-once" | "on-demand" | "to-events";
}

export interface IncomingCall {
  /** As the call gave it: no table has been asked whether there is such a tool. */
  readonly tool: string;
  /** Unread. The object has no prototype, so a member that was not sent is not there, whatever its name. */
  readonly arguments: Readonly<Record<string, unknown>>;
  /** Null where the call names none, as an event's call never does. */
  readonly id: ToolCallId | null;
}

export interface Answer {
  readonly text: string;
  /** The harness takes the call for failed, and a listed event that fails closed then blocks. */
  readonly failed: boolean;
}

export interface Service {
  /** bionic's own. */
  readonly version: string;
  /** Told the harness's version when it opens the exchange: null where it gave none that can be read. */
  readonly opened: (harness: string | null) => void;
  readonly offered: () => Promise<readonly Offered[]>;
  /**
   * Null where there is no such tool. Once the signal is aborted the answer is no longer wanted: the handler stops, applies nothing
   * more and gives back what it reserved.
   */
  readonly answer: (call: IncomingCall, unwanted: AbortSignal) => Promise<Answer | null>;
}

// ---- JSON from outside

type Members = Readonly<Record<string, unknown>>;
/** The language's own, which has no type for what it gives back. */
const setPrototype: (of: object, prototype: null) => unknown = Object.setPrototypeOf;
const isMembers = (value: unknown): value is Members => typeof value === "object" && value !== null && !Array.isArray(value);

/**
 * The one reader of JSON the harness sends, a whole message or a text inside one. No object it gives has a prototype, so no key that
 * was sent leads to an object the program shares. What is nested too deep comes back as far as the limit, for the id it may hold.
 */
export function readJson(text: string): Result<unknown, { readonly why: "not-json" } | { readonly why: "too-deep"; readonly of: unknown }> {
  let whole: unknown;
  try {
    whole = JSON.parse(text) as unknown;
  } catch {
    return failed({ why: "not-json" });
  }
  let level: readonly unknown[] = [whole];
  for (let depth = 0; ; depth += 1) {
    const inside: object[] = [];
    for (const one of level) if (typeof one === "object" && one !== null) inside.push(one);
    if (inside.length === 0) return succeeded(whole);
    if (depth === LIMITS.depth) return failed({ why: "too-deep", of: whole });
    const next: unknown[] = [];
    for (const one of inside) {
      if (!Array.isArray(one)) setPrototype(one, null);
      const members: readonly unknown[] = Object.values(one);
      for (const member of members) next.push(member);
    }
    level = next;
  }
}

// ---- a message

type RequestId = string | number;
type Message =
  | { readonly is: "request"; readonly id: RequestId; readonly method: string; readonly params: Members }
  | { readonly is: "notice"; readonly method: string; readonly params: unknown }
  /** To a question, and the core asks none. */
  | { readonly is: "answer" };

/** What the protocol refuses, with the protocol's number for it. */
const REFUSED = {
  notJson: { code: -32700, message: "bionic: this line is not JSON." },
  tooDeep: { code: -32600, message: `bionic: this message is nested more than ${LIMITS.depth} levels deep.` },
  noMessage: { code: -32600, message: "bionic: this is no message of the protocol." },
  notOpened: { code: -32600, message: "bionic: the opening exchange has not been made yet." },
  idInUse: { code: -32600, message: "bionic: a request with this id is not answered yet." },
  noMethod: { code: -32601, message: "bionic: there is no such method." },
  badCall: { code: -32602, message: "bionic: this tool call is malformed." },
  noTool: { code: -32602, message: "bionic: there is no such tool." },
} as const;
type Refused = (typeof REFUSED)[keyof typeof REFUSED];

/** Why a request that was sound got no answer of its own. */
const FAILED = {
  tooMany: `bionic: too many calls are being answered already, ${LIMITS.calls} of them. Try again when one has ended.`,
  tooLong: `bionic: this took too long and was stopped after ${LIMITS.callSeconds} seconds.`,
  broken: "bionic: this could not be answered, because a part of bionic failed.",
} as const;

const idOf = (message: unknown): RequestId | null => {
  const id = isMembers(message) ? message["id"] : null;
  return typeof id === "string" || (typeof id === "number" && Number.isSafeInteger(id)) ? id : null;
};

/** A message, or what is said of a line that is none, under its id where that can be read. */
function readMessage(line: string | null): Result<Message, { readonly id: RequestId | null; readonly why: Refused }> {
  const read = line === null ? failed({ why: "not-json" } as const) : readJson(line);
  if (!read.ok) return failed(read.error.why === "too-deep" ? { id: idOf(read.error.of), why: REFUSED.tooDeep } : { id: null, why: REFUSED.notJson });
  const message = read.value;
  const id = idOf(message);
  const none = failed({ id, why: REFUSED.noMessage });
  if (!isMembers(message)) return none;
  const { method, params } = message;
  if (method === undefined && (message["result"] !== undefined || message["error"] !== undefined)) return succeeded({ is: "answer" });
  if (message["jsonrpc"] !== "2.0" || typeof method !== "string") return none;
  if (message["id"] === undefined) return succeeded({ is: "notice", method, params });
  if (id === null || !(params === undefined || isMembers(params))) return none;
  return succeeded({ is: "request", id, method, params: params ?? {} });
}
/** The tool call of a request's parameters, and null where a part of it is not as it must be. */
function readCall({ name, arguments: given = { __proto__: null }, _meta: marks = {} }: Members): IncomingCall | null {
  if (typeof name !== "string" || name === "" || !isMembers(given) || !isMembers(marks)) return null;
  const mark = marks["claudecode/toolUseId"];
  if (mark === undefined) return { tool: name, arguments: given, id: null };
  const id = typeof mark === "string" ? parseId("tool-call", mark) : null;
  return id?.ok === true ? { tool: name, arguments: given, id: id.value } : null;
}

// ---- what goes out

type Reply = { readonly result: Members } | { readonly error: { readonly code: number; readonly message: string } };

const answered = ({ text, failed: isError }: Answer): Reply => ({ result: { content: [{ type: "text", text }], isError } });
/** How a request that fails is told so. A tool call's failure is an answer, so that Claude reads its sentence and a listed event that fails closed blocks. */
const failedCall = (text: string): Reply => answered({ text, failed: true });
const failedRequest = (message: string): Reply => ({ error: { code: -32603, message } });

/** The one version spoken. A harness that speaks another is told this one, and goes on or leaves. */
const SPOKEN = "2025-11-25";

function listed({ name, description, arguments: inputSchema, offered }: Offered): Members {
  const marks = { "at-once": { "anthropic/alwaysLoad": true }, "on-demand": null, "to-events": { ui: { visibility: ["app"] } } }[offered];
  return { name, description, inputSchema, ...(marks === null ? {} : { _meta: marks }) };
}

// ---- the lines

/** Each whole line, and null for one that is not UTF-8. A line over the limit is read to its end and dropped, and what follows the last line feed is no line. */
async function* linesOf(input: AsyncIterable<Uint8Array>): AsyncGenerator<string | null> {
  const LINE_FEED = 10;
  let parts: Uint8Array[] = [];
  let size = 0;
  for await (const chunk of input) {
    for (let from = 0; ;) {
      const end = chunk.indexOf(LINE_FEED, from);
      const part = chunk.subarray(from, end === -1 ? chunk.length : end);
      size += part.length;
      if (size > LIMITS.messageBytes) parts = [];
      else parts.push(part);
      if (end === -1) break;
      if (size <= LIMITS.messageBytes) yield textOf(parts);
      parts = [];
      size = 0;
      from = end + 1;
    }
  }
}
function textOf(parts: readonly Uint8Array[]): string | null {
  // A mark of the byte order is kept, so that it is refused as the JSON it is not.
  const decoder = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
  try {
    return parts.map((part) => decoder.decode(part, { stream: true })).join("") + decoder.decode();
  } catch {
    return null;
  }
}

// ---- the conversation

/**
 * Serves one harness until its stream ends and every handler has ended or run out its time. Requests are served beside one another.
 * It writes a message whole, in one call of `write`.
 */
export async function serve(input: AsyncIterable<Uint8Array>, write: (line: string) => void, clock: Pick<Clock, "after">, service: Service): Promise<void> {
  /** The requests whose handlers still work, with what tells each that its answer is no longer wanted. */
  const inFlight = new Map<RequestId, () => void>();
  const working = new Set<Promise<void>>();
  let opened = false;

  const reply = (id: RequestId | null, one: Reply): void => write(`${JSON.stringify({ jsonrpc: "2.0", ...(id === null ? {} : { id }), ...one })}\n`);

  async function work(id: RequestId, fail: (text: string) => Reply, handle: (unwanted: AbortSignal) => Promise<Reply>): Promise<void> {
    const stop = new AbortController();
    let wanted = true;
    inFlight.set(id, () => {
      wanted = false;
      stop.abort();
    });
    let callOff = (): void => {};
    const late = new Promise<Reply>((give) => {
      callOff = clock.after(LIMITS.callSeconds, () => {
        stop.abort();
        give(fail(FAILED.tooLong));
      });
    });
    const own = async (): Promise<Reply> => {
      try {
        return await handle(stop.signal);
      } catch {
        return fail(FAILED.broken);
      }
    };
    const one = await Promise.race([own(), late]);
    callOff();
    inFlight.delete(id);
    if (wanted) reply(id, one);
  }
  function begin(id: RequestId, fail: (text: string) => Reply, handle: (unwanted: AbortSignal) => Promise<Reply>): void {
    if (inFlight.has(id)) return reply(id, { error: REFUSED.idInUse });
    if (inFlight.size >= LIMITS.calls) return reply(id, fail(FAILED.tooMany));
    const one = work(id, fail, handle).finally(() => working.delete(one));
    working.add(one);
  }

  function request(id: RequestId, method: string, params: Members): void {
    switch (method) {
      case "initialize": {
        opened = true;
        const client = params["clientInfo"];
        const harness = isMembers(client) ? client["version"] : null;
        return begin(id, failedRequest, async () => {
          service.opened(typeof harness === "string" && harness !== "" ? harness : null);
          return { result: { protocolVersion: SPOKEN, capabilities: { tools: {} }, serverInfo: { name: "bionic", version: service.version } } };
        });
      }
      case "ping":
        return reply(id, { result: {} });
      case "tools/list":
        if (!opened) return reply(id, { error: REFUSED.notOpened });
        return begin(id, failedRequest, async () => ({ result: { tools: (await service.offered()).map(listed) } }));
      case "tools/call": {
        if (!opened) return reply(id, { error: REFUSED.notOpened });
        const call = readCall(params);
        if (call === null) return reply(id, { error: REFUSED.badCall });
        return begin(id, failedCall, async (unwanted) => {
          const answer = await service.answer(call, unwanted);
          return answer === null ? { error: REFUSED.noTool } : answered(answer);
        });
      }
      default:
        return reply(id, { error: REFUSED.noMethod });
    }
  }
  function notice(method: string, params: unknown): void {
    if (method !== "notifications/cancelled" || !isMembers(params)) return;
    const id = params["requestId"];
    if (typeof id === "string" || typeof id === "number") inFlight.get(id)?.();
  }

  try {
    for await (const line of linesOf(input)) {
      const read = readMessage(line);
      if (!read.ok) reply(read.error.id, { error: read.error.why });
      else if (read.value.is === "request") request(read.value.id, read.value.method, read.value.params);
      else if (read.value.is === "notice") notice(read.value.method, read.value.params);
    }
  } finally {
    for (const stop of inFlight.values()) stop();
    await Promise.all(working);
  }
}
