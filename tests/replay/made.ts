// Recorded calls made in a test, in the form of the recorder's own: the folder before the call as listings and contents, and the event.
import { mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { put } from "../record/recordings.ts";
import type { RecordedCall } from "./convert.ts";

export const WORLD = "/private/var/folders/00/000000000000000000000000000000/T/bionic-fence.0000000000/r01";
export const PROJECT = `${WORLD}/t/project`;
export const SESSION = "5e4d3c2b-1a09-4876-9b5c-4d3e2f1a0b9c";
export const STATE = ".bionic/tmp";

/** A file's text, or `{ link }` for a link. A name that ends in `/` is an empty folder. */
export type Files = Readonly<Record<string, string | { readonly link: string }>>;
export interface Asked {
  readonly door?: string;
  readonly args?: readonly string[];
  /** The fields of the event that differ from those of a shell command that is about to run. Undefined leaves one out. */
  readonly input?: Readonly<Record<string, unknown>> | string;
  /** By their path in the project, or from `/` in the world. */
  readonly files?: Files;
  readonly env?: Readonly<Record<string, string>>;
}
/** Gives what makes a call. `keep` puts a content where the call's reader finds it, and gives its id. */
export const makerOf = (keep: (text: string) => string) => ({ door = "hooks/bash-walls.sh", args = [], input = {}, files = {}, env = {} }: Asked): RecordedCall => {
  const all = Object.entries({ [`${STATE}/`]: "", ".git/": "", ...files }).map(([path, text]): readonly [readonly string[], Files[string]] => [(path.startsWith("/") ? path : `/t/project/${path}`).slice(1).split("/"), text]);
  const folder = (within: typeof all): string => keep([...Map.groupBy(within.filter(([names]) => names[0] !== ""), ([names]) => names[0] ?? "")].map(([name, below]) => {
    const [only] = below;
    if (only?.[0].length !== 1) return `d 755 1800000000.000000 ${folder(below.map(([names, text]) => [names.slice(1), text]))} ${name}\n`;
    return typeof only[1] === "string" ? `f 644 1800000000.000000 ${keep(only[1])} ${name}\n` : `l 755 1800000000.000000 ${keep(only[1].link)} ${name}\n`;
  }).join(""));
  const event = { session_id: SESSION, cwd: PROJECT, permission_mode: "default", tool_use_id: "toolu_1", hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: { command: "ls" } };
  const sent = typeof input === "string" ? input : JSON.stringify({ ...event, ...input });
  return { test: "made.test.sh", n: 1, door, args, cwd: PROJECT, env: { HOME: `${WORLD}/h`, ...env }, clock: 1_800_000_000, stdin: { id: keep(sent) }, before: folder(all) };
};

/** What the shell answered: words on its standard error and an end with 2, a question of its hook, or nothing. */
export type Answered = { readonly refused: string } | { readonly asked: string } | "nothing";

/** A recording of one test file, in a folder of its own: each call with the shell's answer. */
export function recordingOf(calls: readonly (readonly [Asked, Answered])[]): string {
  const folder = realpathSync(mkdtempSync(join(tmpdir(), "recording-")));
  mkdirSync(join(folder, "calls"));
  writeFileSync(join(folder, "made-in"), `${dirname(WORLD)}\nC\nUTC\n`);
  for (const name of ["objects", "objects.idx"]) writeFileSync(join(folder, name), "");
  // A content is bytes, of which each stands for one character of what is put.
  const keep = (text: string): string => put(folder, Buffer.from(text).toString("latin1"));
  const made = makerOf(keep);
  const question = (why: string): string => JSON.stringify({ hookSpecificOutput: { hookEventName: "PreToolUse", permissionDecision: "ask", permissionDecisionReason: why } });
  const lines = calls.map(([asked, answer], at) => {
    const call = made(asked);
    const [code, out, err] = answer === "nothing" ? [0, "", ""] : "asked" in answer ? [0, question(answer.asked), ""] : [2, "", answer.refused];
    return JSON.stringify({ ...call, n: at + 1, commit: FINAL_BUILD, code, stdin: { kind: "pipe", ...call.stdin }, out: { kind: "pipe", id: keep(out) }, err: { kind: "pipe", id: keep(err) } });
  });
  writeFileSync(join(folder, "calls/made.test.sh.jsonl"), `${lines.join("\n")}\n`);
  return folder;
}

/** A shell command that is about to run in a project that has a git folder, in a session 2.x is active in. The stand-in programs are first on the path, as in every recording. */
export const command = (text: string): Asked => ({ env: { PATH: `${WORLD}/b:/usr/bin:/bin` }, input: { tool_input: { command: text } }, files: { ".git/HEAD": "ref: refs/heads/main\n", ".git/config": "[core]\n\tbare = false\n", ".git/objects/": "", ".git/refs/": "", [`${STATE}/engaged-${SESSION}.state`]: "" } });
/** The shell's refusal of a forced push, and its question before a merge. */
export const FORCED = { refused: "bionic: push refused — this is a force push (push from your own terminal)\nA force push rewrites published history and has no undo from here. Run it from your own terminal if you mean it.\n" } as const;
export const MERGE = { asked: "Merge pull request 5? It runs once if you approve, and not at all if you decline." } as const;
