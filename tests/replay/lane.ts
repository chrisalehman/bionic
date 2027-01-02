// One lane of the replay, in a thread of its own: it converts its calls, puts back the world of each, and puts it to a core. Laying a world
// fills a thread for a second and more. Were two lanes in one thread, the answer one waits for would be read when the other has laid its
// world, and the time of an answer, or that it came too late, would be the replay's own doing and not the program's.
import { mkdirSync, mkdtempSync, statSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { contentsOf, lines } from "../record/recordings.ts";
import { type ClaudeCode, claudeCode } from "../stub/claude-code.ts";
import { EVENTS, isEventKind } from "../stub/events.ts";
import { type Converted, converter, type RecordedCall } from "./convert.ts";
import { ASKED_IN, NOTED, type Noted, SECOND } from "./pinned.ts";
import { putBack } from "./put-back.ts";
import type { Now } from "./run.ts";

/** Calls of one test file, each as its line of the recording, for one folder. */
export interface Work {
  readonly recordings: string;
  readonly plugin: string;
  readonly calls: readonly string[];
}
/** What came of a call. What a script heard after a file was written asks for no decision. */
export type Did = { readonly is: "not-carried"; readonly why: string } | { readonly is: "no-decision" } | {
  readonly is: "answered";
  readonly now: Now;
  /** How long the last answer took. */
  readonly ms: number;
  /** How often its time ran out. */
  readonly late: number;
};
/** What a lane says of its work: what came of each call in their order, or why the replay cannot go on. */
export type Done = { readonly did: readonly Did[] } | { readonly failed: string };

/** How often a call is put whose time runs out. */
const TRIES = 3;

interface Asker {
  /** Puts a call to a core. `ranOut` is whether its time ran out and nothing else came. */
  readonly ask: (call: RecordedCall, converted: Converted) => Promise<{ readonly now: Now; readonly ms: number; readonly ranOut: boolean }>;
  readonly close: () => Promise<void>;
}
/** Puts calls to the plugin through the stub, each in the world it was recorded in. `folder` is for the replay and its cores alone. */
function asker(plugin: string, folder: string, given: (text: string) => string): Asker {
  mkdirSync(folder, { recursive: true });
  const own = Object.fromEntries(Object.keys(process.env).map((name) => [name, undefined]));
  let open: { readonly as: string; readonly code: ClaudeCode } | undefined;
  const close = async (): Promise<void> => {
    await open?.code.close();
    open = undefined;
  };
  /** The core that is open, where this call would start one just like it. A project's folder that was made anew is another folder. */
  async function coreFor(project: string, session: string, env: Readonly<Record<string, string>>): Promise<ClaudeCode> {
    const as = JSON.stringify([project, statSync(project, { throwIfNoEntry: false })?.ino, session, env]);
    if (open?.as === as) return open.code;
    await close();
    const code = claudeCode({
      plugin, project, session,
      env: { ...own, ...env, PATH: `${dirname(process.execPath)}:${env["PATH"] ?? ""}`, BUN_OPTIONS: `--preload=${join(ROOT, "tests/replay/pinned.ts")}`, [ASKED_IN]: folder },
    });
    open = { as, code };
    // The core is up before the event, so that the time is the answer's alone.
    await code.tools();
    return code;
  }
  return {
    close,
    ask: async (call, { sent, project: ofCall, claudeHome }) => {
      const { session_id: session, hook_event_name: event, ...more } = JSON.parse(given(JSON.stringify(sent))) as Record<string, unknown>;
      const kind = String(event);
      if (!isEventKind(kind)) throw new Error(`no event of Claude Code's: ${kind}`);
      const recorded = Object.fromEntries(Object.entries(call.env).map(([name, value]) => [name, given(value)]));
      const project = given(ofCall);
      const { matched } = EVENTS[kind];
      writeFileSync(join(folder, SECOND), String(call.clock));
      writeFileSync(join(folder, NOTED), "");
      const code = await coreFor(project, String(session), { ...recorded, CLAUDE_PROJECT_DIR: project, CLAUDE_CONFIG_DIR: given(claudeHome) });
      const from = performance.now();
      const { entries, decision, reasons } = await code.happened(kind, matched === null ? null : String(more[matched]), more);
      const ms = Math.round(performance.now() - from);
      if (entries.length === 0) throw new Error(`the plugin lists nothing for ${kind}`);
      // A core that gave no answer may still be at work on this call, or be gone.
      if (entries.some(({ came }) => came !== "answer")) await close();
      // What it notes when its time has run out is heard by nobody.
      if (entries.some(({ came }) => came === "late")) return { now: { decision, rules: [], fault: "its time ran out" }, ms, ranOut: entries.every(({ came }) => came === "late") };
      const noted = lines(join(folder, NOTED)).map((line) => JSON.parse(line) as Noted);
      const rules = [...new Set(noted.flatMap((one) => ("failed" in one ? [] : decision === "refused" ? one.refused : decision === "asked" ? one.asked : [])))];
      const [failed] = noted.flatMap((one) => ("failed" in one ? [one.failed] : []));
      const said = reasons.join(" ");
      const cannotRun = /^bionic cannot run, because [^(]*\(([\w-]+)/.exec(said)?.[1];
      // No path of a recording goes into what is kept of an answer.
      const fault = decision === "none" || rules.length > 0 ? null : (failed ?? (cannotRun === undefined ? said : `the core cannot run (${cannotRun})`)).replaceAll(/\/\S+/g, "…");
      return { now: { decision, rules, fault }, ms, ranOut: false };
    },
  };
}

/** The converter of each recording this lane has worked on. It keeps what it has read of the folders. */
const converters = new Map<string, ReturnType<typeof converter>>();

async function work({ recordings, plugin, calls }: Work): Promise<readonly Did[]> {
  const { read } = contentsOf(recordings);
  const convert = converters.get(recordings) ?? converter(read);
  converters.set(recordings, convert);
  const did = new Map<number, Did>();
  const carried: { readonly at: number; readonly call: RecordedCall; readonly converted: Converted }[] = [];
  for (const [at, line] of calls.entries()) {
    const call = JSON.parse(line) as RecordedCall;
    const converted = convert(call);
    if (!converted.carried) did.set(at, { is: "not-carried", why: converted.why[0] ?? "" });
    else if (converted.sent["hook_event_name"] !== "PreToolUse") did.set(at, { is: "no-decision" });
    else carried.push({ at, call, converted });
  }

  const fixed = lines(join(recordings, "made-in"))[0] ?? "";
  const [first] = carried;
  if (first !== undefined) {
    const world = /\/(r\d+)(?:\/|$)/.exec(first.call.cwd.slice(fixed.length))?.[1];
    if (world === undefined) throw new Error(`${first.call.test} worked in no world of the recording`);
    const folder = mkdtempSync(join(process.env["BIONIC_FENCE_RUN"] ?? "", "replay-"));
    const back = putBack(read, fixed, world, folder);
    const cores = asker(plugin, join(folder, "asked"), back.given);
    try {
      // Those of one core come one after the other, whatever stands between them in the file.
      const alike = Map.groupBy(carried, ({ call, converted: { sent, project, claudeHome } }) => JSON.stringify([project, claudeHome, sent["session_id"], call.env]));
      for (const { at, call, converted } of [...alike.values()].flat()) {
        // A time that ran out says nothing of a rule, and may be the machine's that stood still. Any other answer stands as it came.
        for (let late = 0, tries = 1; ; tries++) {
          await back.put(call, converted);
          const { now, ms, ranOut } = await cores.ask(call, converted);
          if (ranOut) late++;
          did.set(at, { is: "answered", now, ms, late });
          if (!ranOut || tries === TRIES) break;
        }
      }
    } finally {
      await cores.close();
      await back.remove();
    }
  }
  return calls.map((_, at) => {
    const one = did.get(at);
    if (one === undefined) throw new Error("a call was passed over");
    return one;
  });
}

declare const self: Worker;
self.onmessage = async ({ data }: MessageEvent<Work>) => {
  let done: Done;
  try {
    done = { did: await work(data) };
  } catch (error) {
    done = { failed: error instanceof Error ? error.message : String(error) };
  }
  postMessage(done);
};
