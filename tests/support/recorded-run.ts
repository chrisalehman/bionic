// A world whose runs have records: what stands in the protected store of a run that was begun, put there as text.
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import type { Timestamp } from "../../payload/ts/core/time.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type TestRunEntry, testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { bytesOf, idOf } from "../formats/samples.ts";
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
export interface KeptTestRun {
  readonly session?: string;
  readonly from: Timestamp;
  readonly to: Timestamp;
  readonly commit?: string;
  /** The project's configuration as it was then. */
  readonly configuration?: string;
  /** What was typed, where it is not `make test`. */
  readonly command?: string;
  readonly hasFailed?: boolean;
  /** Nothing was reported of it. */
  readonly goesOn?: boolean;
}
/** What the two events beside a shell call keep of a run of the tests in this worktree, which passed where nothing else is said, on a clean state of the commit. */
export function keepTestRun(where: World, worktree: string, { session = SESSION, from, to, commit = "a".repeat(40), configuration = "", command: typed = "make test", hasFailed = false, goesOn = false }: KeptTestRun): void {
  const head = { core: CORE, session: idOf("session", session), call: idOf("tool-call", `toolu_tests_${worktree}`), override: null };
  const state = { commit: idOf("commit", commit), clean: true };
  const command = maskCommand({ raw: typed });
  const entries: readonly TestRunEntry[] = [
    { ...head, at: from, entry: { kind: "test-run-intended", command, typed: digestOf(typed), configuration: digestOf(bytesOf(configuration)), state } },
    { ...head, at: to, entry: { kind: "test-run-reported", report: hasFailed ? { as: "failed", exitLine: "Exit code 1" } : { as: "passed" }, ran: command, state } },
  ];
  const record = keptAt(where, testRuns.place, { worktree });
  mkdirSync(dirname(record), { recursive: true, mode: 0o700 });
  writeFileSync(record, entries.slice(0, goesOn ? 1 : undefined).map((entry) => `\n${write(testRuns, entry)}`).join(""));
}
/** The entry by which a run names the session that directs it. */
export const directedBy = (session: string): RunEntry["entry"] => ({ kind: "orchestrator-named", session: idOf("session", session), direction: { how: "typed-command", said: "begin" } });
