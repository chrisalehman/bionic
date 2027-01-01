// One tool server of a plugin, started and spoken to as Claude Code was seen to do it: one process for the session, over its standard
// streams, one message of JSON to a line.
import { type ChildProcessWithoutNullStreams, spawn } from "node:child_process";
import { createInterface } from "node:readline";
import { isList, isObject, isText, type Members, parsed } from "./json.ts";
import type { Server } from "./plugin.ts";

export type Env = Readonly<Record<string, string | undefined>>;
/** A tool the server offers to Claude. */
export interface Tool {
  /** The name Claude calls it by. */
  readonly name: string;
  readonly description: string;
  /** The JSON Schema of its arguments. */
  readonly input: Members;
  /** With its arguments from the start, or by its name until Claude asks for the rest. */
  readonly atOnce: boolean;
}
/** What comes of a request: its result, the server's own refusal, no answer in time, no server to ask, or a server that ended under it. */
export type Reply =
  | { readonly came: "result"; readonly result: Members }
  | { readonly came: "error"; readonly message: string }
  | { readonly came: "late" | "no-server" | "cut-off" };

export interface Core {
  readonly name: string;
  /** What it offers to Claude, which stays known when it has ended. None where it never came up. */
  readonly tools: () => Promise<readonly Tool[]>;
  /** The limit counts from now, and so takes in the start of a server that is not up. */
  readonly call: (tool: string, given: Members, about: { readonly id?: string; readonly seconds?: number }) => Promise<Reply>;
  /** Ends its process as a crash does. */
  readonly kill: () => Promise<void>;
  /** Ends it as the session's end does. */
  readonly close: () => Promise<void>;
  /** What it wrote that is no message, and its standard error. */
  readonly printed: () => string;
}

/** The seconds Claude Code gives a server to come up. */
const TO_START = 30;
/** The seconds a server has to end after the session's own signal. */
const TO_END = 5;

/** `${NAME}` and `${NAME:-this if it is not set}`, from the environment. */
function expanded(text: string, env: Env): string {
  return text.replace(/\$\{([A-Za-z_]\w*)(?::-([^}]*))?\}/g, (_, name: string, otherwise?: string) => {
    const value = env[name] ?? otherwise;
    if (value === undefined) throw new Error(`the plugin's declaration names ${name}, which is not in the environment`);
    return value;
  });
}

interface Running {
  readonly ask: (method: string, params: Members, seconds?: number) => Promise<Reply>;
  readonly tell: (method: string, params?: Members) => void;
  readonly end: (signal: "SIGINT" | "SIGKILL") => Promise<void>;
  readonly hasEnded: () => boolean;
}

function run(child: ChildProcessWithoutNullStreams, print: (text: string) => void): Running {
  const waiting = new Map<unknown, (reply: Reply) => void>();
  let count = 0;
  let gone = false;
  const ended = new Promise<void>((resolve) => {
    const end = (): void => {
      gone = true;
      for (const give of waiting.values()) give({ came: "cut-off" });
      waiting.clear();
      resolve();
    };
    // A program that is not there ends by an error alone, and any other closes once all it wrote has been read.
    child.on("error", end);
    child.on("close", end);
  });
  // A write to a server that has ended fails, and its end has answered already.
  child.stdin.on("error", () => {});
  child.stderr.on("data", (bytes: Buffer) => print(bytes.toString()));
  createInterface({ input: child.stdout }).on("line", (line) => {
    const message = parsed(line);
    const give = isObject(message) ? waiting.get(message["id"]) : undefined;
    if (!isObject(message) || give === undefined) {
      // An answer that comes after its request was given up is dropped.
      if (!isObject(message) || message["jsonrpc"] !== "2.0") print(`${line}\n`);
      return;
    }
    waiting.delete(message["id"]);
    const { result, error } = message;
    give(isObject(result) ? { came: "result", result } : { came: "error", message: isObject(error) ? String(error["message"]) : "no answer of the protocol" });
  });

  const write = (message: Members): void => { child.stdin.write(`${JSON.stringify({ jsonrpc: "2.0", ...message })}\n`); };
  const tell: Running["tell"] = (method, params) => write({ method, ...(params === undefined ? {} : { params }) });
  return {
    tell, hasEnded: () => gone,
    ask: async (method, params, seconds) => {
      if (gone) return { came: "no-server" };
      const id = method === "server/discover" ? "server-discover-probe-1" : count++;
      const answer = new Promise<Reply>((resolve) => waiting.set(id, resolve));
      write({ id, method, params });
      if (seconds === undefined) return answer;
      const reply = await within(seconds, answer);
      if (reply !== null) return reply;
      waiting.delete(id);
      tell("notifications/cancelled", { requestId: id, reason: "AbortError: The operation was aborted." });
      return { came: "late" };
    },
    end: (signal) => {
      child.kill(signal);
      return ended;
    },
  };
}

/** What a promise gives, and null where it gives nothing in so many seconds. */
async function within<T>(seconds: number, promise: Promise<T>): Promise<T | null> {
  let timer: ReturnType<typeof setTimeout> | undefined;
  const over = new Promise<null>((resolve) => { timer = setTimeout(() => resolve(null), seconds * 1000); });
  try {
    return await Promise.race([promise, over]);
  } finally {
    clearTimeout(timer);
  }
}

/** The tools of a server's list. One whose marks keep it from the model is for entries of the list alone, and Claude never sees it. */
function offered(prefix: string, list: unknown): readonly Tool[] {
  if (!isList(list)) throw new Error("the server's list of tools is none");
  return list.flatMap((one): readonly Tool[] => {
    const { name, description, inputSchema: input, _meta: marks = {} } = isObject(one) ? one : {};
    if (!isText(name) || !isText(description) || !isObject(input) || !isObject(marks)) throw new Error(`the server offers what is no tool: ${JSON.stringify(one)}`);
    const visibility = isObject(marks["ui"]) ? marks["ui"]["visibility"] : undefined;
    if (isList(visibility) && !visibility.includes("model")) return [];
    return [{ name: `${prefix}${name}`, description, input, atOnce: marks["anthropic/alwaysLoad"] === true }];
  });
}

export function coreOf(server: Server, { env: given, folder, version }: { readonly env: Env; readonly folder: string; readonly version: string }): Core {
  let running: Promise<Running | null> | null = null;
  let latest: Running | null = null;
  let tools: readonly Tool[] = [];
  /** A server that failed to start is not tried again in the session. */
  let isGivenUp = false;
  let isClosed = false;
  let printed = "";

  async function start(): Promise<Running | null> {
    const env = { ...given, ...Object.fromEntries(Object.entries(server.env).map(([name, value]) => [name, expanded(value, given)])) };
    const child = spawn(expanded(server.command, given), server.words.map((word) => expanded(word, given)), { cwd: folder, env, stdio: "pipe" });
    const one = run(child, (text) => { printed += text; });
    latest = one;
    // It asks for a newer form of the protocol first. A server that does not know it says so, and is opened in the older one.
    await one.ask("server/discover", { _meta: { "io.modelcontextprotocol/protocolVersion": "2026-07-28" } });
    const opening = await one.ask("initialize", {
      protocolVersion: "2025-11-25", capabilities: { roots: { listChanged: true }, elicitation: { form: {}, url: {} } }, clientInfo: { name: "claude-code", title: "Claude Code", version },
    });
    if (opening.came !== "result") return null;
    one.tell("notifications/initialized");
    const list = await one.ask("tools/list", {});
    if (list.came !== "result") return null;
    tools = offered(server.prefix, list.result["tools"]);
    return one;
  }
  async function begun(): Promise<Running | null> {
    const one = await within(TO_START, start());
    if (one === null) {
      isGivenUp = true;
      await latest?.end("SIGKILL");
    }
    return one;
  }
  async function up(): Promise<Running | null> {
    if (isClosed) throw new Error("the session has ended");
    if (running !== null && latest?.hasEnded() !== true) return running;
    if (isGivenUp) return null;
    return (running = begun());
  }

  return {
    name: server.name, printed: () => printed,
    tools: async () => {
      if (running === null) await up();
      await running;
      return tools;
    },
    call: async (tool, input, { id, seconds }) => {
      const from = performance.now();
      const one = seconds === undefined ? await up() : await within(seconds, up().then((there) => there ?? "no-server"));
      if (one === null && seconds !== undefined) return { came: "late" };
      if (one === null || one === "no-server") return { came: "no-server" };
      const params = { name: tool, arguments: input, ...(id === undefined ? {} : { _meta: { "claudecode/toolUseId": id, progressToken: 1 } }) };
      return one.ask("tools/call", params, seconds === undefined ? undefined : Math.max(0, seconds - (performance.now() - from) / 1000));
    },
    kill: async () => { await latest?.end("SIGKILL"); },
    close: async () => {
      isClosed = true;
      if (latest === null) return;
      if ((await within(TO_END, latest.end("SIGINT").then(() => true))) === null) await latest.end("SIGKILL");
    },
  };
}
