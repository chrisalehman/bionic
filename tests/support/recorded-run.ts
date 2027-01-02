// A world whose runs have records: what stands in the protected store of a run that was begun, put there as text.
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import type { Timestamp } from "../../payload/ts/core/time.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { CORE, keptAt, SESSION } from "./recorded-session.ts";

export interface KeptRun {
  /** When it began. */
  readonly at: Timestamp;
  /** The session its lines are of. */
  readonly session?: string;
  /** The plan it was begun for, by its path from the project's folder. */
  readonly plan?: string;
  /** Each at its own moment, or at the one the run began. Left out, the run has no record yet. */
  readonly entries?: readonly (RunEntry["entry"] | readonly [Timestamp, RunEntry["entry"]])[];
}
const isTimed = (one: NonNullable<KeptRun["entries"]>[number]): one is readonly [Timestamp, RunEntry["entry"]] => Array.isArray(one);

export function keepRun(where: World, run: string, { at, session = SESSION, plan = `${run}.plan.md`, entries }: KeptRun): void {
  const { project } = where;
  const head = { core: CORE, session: idOf("session", session) };
  const begun = keptAt(where, runBegun.place, { run });
  mkdirSync(dirname(begun), { recursive: true, mode: 0o700 });
  writeFileSync(begun, write(runBegun, { ...head, at, bionic: "3.0.0", plan: join(project, plan), project, recordFolder: join(project, "record"), beginsAgain: false }));
  if (entries === undefined) return;
  const lines = entries.map((one) => (isTimed(one) ? one : [at, one] as const)).map(([when, entry]) => `\n${write(runRecord, { ...head, at: when, call: null, override: null, entry })}`);
  writeFileSync(keptAt(where, runRecord.place, { run }), lines.join(""));
}
/** The entry by which a run names the session that directs it, and the one it is taken from, where another did. */
export const directedBy = (session: string, from: string | null = null): RunEntry["entry"] => ({ kind: "orchestrator-named", session: idOf("session", session), from: from === null ? null : idOf("session", from), direction: { how: "typed-command", said: "begin" } });
