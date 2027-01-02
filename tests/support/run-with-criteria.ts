// A project under git with a run whose plan names criteria, for a test of a tool that records what shows the work. The run is the first of
// the two that `twoRuns` begins, so the callers of that world may make the calls here too.
import { expect } from "bun:test";
import { appendFileSync, chmodSync, existsSync, readFileSync, realpathSync, unlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import type { Timestamp } from "../../payload/ts/core/time.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type TestRunEntry, testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import type { ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { git } from "./host.ts";
import { CORE, keepLines, keptAt, lineOf } from "./recorded-session.ts";
import { at } from "./rule-cases.ts";
import { inRepository, put } from "./run-on-disk.ts";
import type { Arguments } from "./sample-calls.ts";
import { answer, type Answer, not, ruled } from "./tool-answers.ts";
import { inSession, OF_PAYMENTS, PAYMENTS, type TwoRuns, twoRuns } from "./two-runs.ts";
import { valueOf } from "./value-of.ts";

export type Entry = RunEntry["entry"];
export const LIMIT = 60_000;
/** A moment so many seconds after one that lies before the test is run, so that what a tool adds is always the newest. */
export const past = (seconds: number): Timestamp => at(seconds - 5_000_000);

// ---- the world

export interface PlanOfPayments {
  /** Further lines of its head. One of a name that stands there already counts in its place. */
  readonly head?: Readonly<Record<string, string>>;
  /** Rows of the table of tasks. */
  readonly tasks?: readonly string[];
  /** Rows of the table of criteria. */
  readonly criteria?: readonly string[];
  readonly configuration?: string;
}
/** A criterion with its type, what must be seen of it and its test. */
export const shows = (id: string, type: string, named: string): string => `| REQ-1 | fill it | ${id} | ${type} | ${named} | it leaks | T1 |`;
const TASKS = ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |"];
const planText = ({ head = {}, tasks = TASKS, criteria = [] }: PlanOfPayments, base: string): string => [
  "---", ...Object.entries({ "canonical_sdlc_version": "15", "scale": "wave", "rigor": "double", "working-branch": "main", "base-sha": base, ...head }).map(([name, value]) => `${name}: ${value}`), "---", "## Tasks", "",
  "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |", ...tasks, "",
  "## Test design", "", "| requirement | approach | criterion | test-type | test | fails-when | task |", "| --- | --- | --- | --- | --- | --- | --- |", ...criteria, "",
].join("\n");
export const planOf = ({ project }: World): string => join(project, `${PAYMENTS}.plan.md`);
export const writePlan = (where: World, plan: PlanOfPayments): void => writeFileSync(planOf(where), planText(plan, headOf(where)));

/** Both runs in a repository with one commit on `main`, the first with this plan. */
export function withPlan({ configuration, ...plan }: PlanOfPayments = {}): TwoRuns {
  const both = twoRuns();
  const { where } = both;
  inRepository(where, "*.plan.md", "*.handoff.md");
  writePlan(where, plan);
  if (configuration !== undefined) put(join(where.project, ".bionic/config.yaml"), configuration);
  return both;
}
export const headOf = ({ project }: World) => idOf("commit", git(project, "rev-parse", "HEAD"));

// ---- what stands in it

/** The path a file of the folder of documents has on the disk, which an entry names it by. */
export const onDisk = ({ project }: World, name: string): string => join(realpathSync(project), ".bionic/docs", name);
/** Puts a file in the folder of documents, and gives that path. */
export function document(where: World, name: string, ...lines: readonly string[]): string {
  put(join(where.project, ".bionic/docs", name), `${lines.join("\n")}\n`);
  return onDisk(where, name);
}
/** Adds entries to the run's record, each group at one moment. */
export function keepInPayments(where: World, when: Timestamp, ...entries: readonly Entry[]): void {
  const head = { at: when, core: CORE, session: idOf("session", OF_PAYMENTS), call: null, override: null };
  appendFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), entries.map((entry) => `\n${write(runRecord, { ...head, entry })}`).join(""));
}
export const everyEntry = (where: World): readonly Entry[] =>
  valueOf(read(runRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }))) })).entries.map(({ entry }) => entry);
/** A reading by the evidence review of everything from the first commit to the head, as its page and its entry say it. */
export function reviewed(where: World, from: string, when: Timestamp, result: "pass" | "fail", ...says: readonly string[]): string {
  const page = document(where, `record/evidence-${result}.md`, `reviewed: ${from}..${headOf(where)}`, "question: evidence", `result: ${result}`, "scope: whole", "causes: 0", ...says);
  keepInPayments(where, when, { kind: "review-recorded", question: "evidence", commit: headOf(where), reviewer: null, file: page, digest: digestOf(new Uint8Array(readFileSync(page))), result });
  return page;
}

export interface KeptTestRun {
  readonly command: string;
  readonly when: Timestamp;
  readonly report: Extract<TestRunEntry["entry"], { readonly kind: "test-run-reported" }>["report"];
  readonly commit?: string;
  readonly clean?: boolean;
  readonly session?: string;
}
/** Adds one run of a command that a tool named to what is kept of a worktree's, and how it was reported. */
export function keepTestRun(where: World, { command, when, report, commit = headOf(where), clean = true, session = OF_PAYMENTS }: KeptTestRun): void {
  const state = { commit: idOf("commit", commit), clean };
  const ran = maskCommand({ raw: command });
  const line = (entry: TestRunEntry["entry"]): string => write(testRuns, { at: when, core: CORE, session: idOf("session", session), call: idOf("tool-call", `t${when}`.replace(/[^A-Za-z0-9]/g, "")), override: null, entry });
  const configuration = digestOf(new Uint8Array(readFileSync(join(where.project, ".bionic/config.yaml"))));
  const place = keptAt(where, testRuns.place, { worktree: "w1" });
  if (!existsSync(place)) put(place, "");
  appendFileSync(place, [line({ kind: "test-run-intended", command: ran, typed: digestOf(command), configuration, state }), line({ kind: "test-run-reported", report, ran, state })].map((text) => `\n${text}`).join(""));
}
/** The shell of a session was seen to report a command that failed. */
export const keepShownFailure = (where: World, when: Timestamp, session: string = OF_PAYMENTS): void =>
  keepLines(where, [lineOf(when, { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_false"), exitLine: "Exit code 1" }, session)], session);

// ---- where a tool cannot go on

export interface RecordsInARun {
  readonly tool: ToolName;
  readonly given: Arguments;
  /** The words with which the tool says that it could not add its entry, up to the reason. */
  readonly notRecorded: string;
}
/** What a tool that adds to an open run answers where its record cannot be written, git says nothing, its plan is gone, or it is closed. */
export async function expectNothingRecorded(where: World, { tool, given, notRecorded }: RecordsInARun): Promise<void> {
  const record = keptAt(where, runRecord.place, { run: PAYMENTS });
  const held = everyEntry(where).length;
  const ask = async (): Promise<Answer> => { await using claude = inSession(where, OF_PAYMENTS); return await answer(claude, tool, given); };
  chmodSync(record, 0o400);
  const [words, failed] = await ask();
  expect([failed, words.startsWith(notRecorded), words.includes("EACCES")]).toEqual([true, true, true]);
  chmodSync(record, 0o600);

  const plan = readFileSync(planOf(where));
  unlinkSync(planOf(where));
  expect(await ask()).toEqual(not(ruled("run-can-be-read", { run: PAYMENTS, record: "read", plan: "absent" })));
  writeFileSync(planOf(where), plan);
  expect(everyEntry(where)).toHaveLength(held);
  keepInPayments(where, past(900), { kind: "run-closed", how: "finished", reason: null });
  expect(await ask()).toEqual(not(ruled("call-has-an-open-run", { why: "closed", runs: [PAYMENTS] })));
  expect(everyEntry(where)).toHaveLength(held + 1);
}
