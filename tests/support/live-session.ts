// What says in which processes a session runs, in a world, for a test that goes from end to end: bionic's record, put there and read
// back, and the file Claude Code keeps of each of its processes.
import { appendFileSync, chmodSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import type { ProcessIdentity } from "../../payload/ts/core/ids.ts";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type LiveSession, liveSession } from "../../payload/ts/formats/home-store/live-session.ts";
import type { World } from "../start/planted.ts";
import { CORE } from "./recorded-session.ts";
import { valueOf } from "./value-of.ts";

export const processesAt = ({ claudeHome }: World, of: string): string => join(claudeHome, "bionic-3/sessions", of, "processes.jsonl");
const AT: Timestamp = valueOf(timestampAt(1_798_704_000));
/** Adds a start of this session to its record, in processes that are gone where none is named. */
export function keepProcesses(one: World, of: string, { core = CORE, harness = CORE }: { readonly core?: ProcessIdentity; readonly harness?: ProcessIdentity } = {}): void {
  const record = processesAt(one, of);
  mkdirSync(dirname(record), { recursive: true, mode: 0o700 });
  appendFileSync(record, `\n${write(liveSession, { at: AT, core, harness, project: one.project })}`);
}
/** Makes the folder of this session's record one nobody writes to, and gives what opens it again. */
export function shutProcesses(one: World, of: string): () => void {
  const folder = dirname(processesAt(one, of));
  mkdirSync(folder, { recursive: true, mode: 0o700 });
  chmodSync(folder, 0o500);
  return () => chmodSync(folder, 0o700);
}
/** The starts that were recorded of a session, and null where it has no such record. */
export const processesOf = (one: World, of: string): readonly LiveSession[] | null =>
  (existsSync(processesAt(one, of)) ? valueOf(read(liveSession, { ok: true, value: new Uint8Array(readFileSync(processesAt(one, of))) })).entries : null);

/** The starts of a session once there are so many, or what there is of them after five seconds: no answer waits until one is recorded. */
export async function startsOf(one: World, of: string, many: number): Promise<readonly LiveSession[]> {
  const began = Date.now();
  while ((processesOf(one, of)?.length ?? 0) < many && Date.now() - began < 5000) await Bun.sleep(10);
  return processesOf(one, of) ?? [];
}

/** The file Claude Code keeps of one of its processes. */
export const harnessFile = ({ claudeHome }: World, pid: number): string => join(claudeHome, "sessions", `${pid}.json`);
/** A moment as Claude Code writes it there: `Sat Jan  2 07:37:21 2027`. */
export function asHarnessWrites(at: Timestamp): string {
  const [day = "", date = "", month = "", year = "", time = ""] = new Date(at).toUTCString().replace(",", "").split(" ");
  return `${day} ${month} ${String(Number(date)).padStart(2)} ${time} ${year}`;
}
/** Puts that file there for a process that works on this session, with the other members Claude Code writes. */
export const keepHarness = (one: World, { pid, startedAt }: ProcessIdentity, of: string): void =>
  writeFileSync(harnessFile(one, pid), JSON.stringify({ pid, sessionId: of, cwd: one.project, startedAt: Date.parse(startedAt), procStart: asHarnessWrites(startedAt), version: "2.1.358", kind: "interactive" }));
