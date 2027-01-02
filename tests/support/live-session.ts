// The record of the processes a session ran in, in a world, for a test that goes from end to end: put there, and read back.
import { appendFileSync, chmodSync, existsSync, mkdirSync, readFileSync } from "node:fs";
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
