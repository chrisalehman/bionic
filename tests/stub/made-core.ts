// A tool server for a made-up plugin, which does what its plan says and keeps everything it was sent. It is started as the plugin
// declares it, with the folder its plan lies in: bun made-core.ts <folder>
import { appendFileSync, existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { createInterface } from "node:readline";
import { isObject, type Members, parsed } from "./json.ts";

/** What comes of one call of a tool. */
export interface Act {
  /** The text it answers with. Left out, it is "no objection". */
  readonly says?: string;
  readonly fails?: boolean;
  /** The seconds it waits first. */
  readonly after?: number;
  /** The whole result it gives, in place of one text. */
  readonly result?: Members;
  /** Answers only once so many calls are waiting together. */
  readonly together?: number;
  /** Ends, and answers nothing. */
  readonly dies?: boolean;
}
export interface Plan {
  readonly tools: readonly Members[];
  /** By the tool's name, what comes of each call in turn. The last stands for every later one. A tool that is not named is refused as unknown. */
  readonly acts: Readonly<Record<string, readonly Act[]>>;
  /** How many times it can be started. */
  readonly starts?: number;
  /** The seconds it waits before it reads anything. */
  readonly opensAfter?: number;
  /** A line it writes that is none of the protocol's. */
  readonly stray?: string;
}
/** What it keeps: one line at its start, and every message it was sent. */
export interface Started {
  readonly pid: number;
  readonly folder: string;
  readonly words: readonly string[];
  readonly env: Readonly<Record<string, string>>;
}

export const PLAN = "plan.json";
export const STARTS = "starts.jsonl";
export const SENT = "sent.jsonl";

async function main(folder: string): Promise<void> {
  const plan = JSON.parse(readFileSync(join(folder, PLAN), "utf8")) as Plan;
  const starts = join(folder, STARTS);
  const before = existsSync(starts) ? readFileSync(starts, "utf8").trimEnd().split("\n").length : 0;
  const started = { pid: process.pid, folder: process.cwd(), words: process.argv.slice(2), env: process.env };
  appendFileSync(starts, `${JSON.stringify(started)}\n`);
  if (plan.starts !== undefined && before >= plan.starts) process.exit(1);
  process.on("SIGINT", () => {
    writeFileSync(join(folder, "told-to-end"), "");
    process.exit(0);
  });
  await Bun.sleep((plan.opensAfter ?? 0) * 1000);

  const say = (message: Members): void => { process.stdout.write(`${JSON.stringify({ jsonrpc: "2.0", ...message })}\n`); };
  if (plan.stray !== undefined) process.stdout.write(`${plan.stray}\n`);
  const calls = new Map<string, number>();
  let waiting: (() => void)[] = [];

  async function call(id: unknown, tool: string): Promise<void> {
    const acts = plan.acts[tool];
    if (acts === undefined) return say({ id, error: { code: -32602, message: "there is no such tool" } });
    const count = calls.get(tool) ?? 0;
    calls.set(tool, count + 1);
    const act = acts[Math.min(count, acts.length - 1)] ?? {};
    if (act.dies === true) process.exit(3);
    if (act.together !== undefined) {
      const { promise, resolve } = Promise.withResolvers<void>();
      waiting.push(resolve);
      if (waiting.length === act.together) {
        for (const go of waiting) go();
        waiting = [];
      }
      await promise;
    }
    await Bun.sleep((act.after ?? 0) * 1000);
    say({ id, result: act.result ?? { content: [{ type: "text", text: act.says ?? "{}" }], isError: act.fails === true } });
  }

  for await (const line of createInterface({ input: process.stdin })) {
    appendFileSync(join(folder, SENT), `${line}\n`);
    const message = parsed(line);
    if (!isObject(message) || message["id"] === undefined) continue;
    const { id, method, params } = message;
    if (method === "initialize") say({ id, result: { protocolVersion: "2025-11-25", capabilities: { tools: {} }, serverInfo: { name: "made", version: "1" } } });
    else if (method === "tools/list") say({ id, result: { tools: plan.tools } });
    else if (method === "tools/call" && isObject(params)) void call(id, String(params["name"]));
    else say({ id, error: { code: -32601, message: "there is no such method" } });
  }
}

if (import.meta.main) await main(process.argv[2] ?? "");
