// What the tools on the criteria of a run do. A criterion is proved by a measurement, gets another test to show it, or is let go unmet by
// the principal, and while a review holds it refuted none of these is recorded of it.
import { consult } from "../../core/consult.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { answeredByAWaiver, isSameTest, type NamedTest } from "../../domain/evidence/criterion.ts";
import {
  correctedCriterionNamesATest, correctedTestIsAtTheWorkingHead, correctionNamesAnotherTest, correctionNamesATest, criterionIsOfTheRequirements, criterionStandsRefutedUntilAnswered,
  evidenceIsOfTheCommitItIsGivenFor, evidenceIsOfTheWorkingBranch, measurementShowsItsCriterion, reasonIsGiven, type WorkingBranch,
} from "../../domain/evidence/rules.ts";
import type { CriterionState } from "../../domain/evidence/types.ts";
import type { ProseOfProject } from "../../domain/landing/changed-paths.ts";
import { testNamedIn } from "../../domain/plan/criteria.ts";
import type { RunState } from "../../domain/run/types.ts";
import { notKept } from "../../formats/change.ts";
import { type MeasurementLine, measurementIn } from "../../formats/documents/measurement.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { FactsByMessage } from "../../messages/message.ts";
import { type Commit, COMMANDS } from "../../system/git.ts";
import { type Called, did, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { commitNamed, evidenceGiven, judged, workingHead } from "../evidence-files.ts";
import { askInTime } from "../git-answers.ts";
import { proseOf, runUnderWay } from "../run-read.ts";
import { addToRun, openRunOf, runAskedAbout } from "../runs.ts";
import { criteriaOfRun, type CriterionOfRun } from "../step-facts.ts";

type Judging<Ready> = Promise<Result<Ready, ToolAnswer>>;

// ---- the criterion a call names

/** A criterion, and what was read of its run. */
interface FoundCriterion {
  readonly run: RunState;
  readonly one: CriterionOfRun;
  /** The folder of the main checkout. */
  readonly main: string;
  readonly working: WorkingBranch;
  readonly prose: ProseOfProject;
}
const KNOWN = [criterionIsOfTheRequirements] as const;
async function criterionIn(run: RunState, criterion: string, { caller: { session }, store }: Pick<Called, "caller" | "store">): Judging<FoundCriterion> {
  const under = await runUnderWay(run, session, store);
  const { criteria, plan: { header }, branch } = await criteriaOfRun(under);
  const one = criteria.find(({ criterion: { id } }) => id === criterion);
  if (one === undefined) return failed(not(...consult(KNOWN, { named: [criterion], criteria: criteria.map(({ criterion: { id } }) => id) }, [], "never")));
  const main = under.begun.project;
  return succeeded({ run, one, main, working: { branch: header.workingBranch, commit: branch.head }, prose: proseOf(main, under.configuration.values) });
}

const ANSWERED = [criterionStandsRefutedUntilAnswered] as const;
/** The criterion of the caller's open run, where something may be recorded of it. */
async function criterionToRecord(criterion: string, called: Called): Judging<FoundCriterion> {
  const own = await openRunOf(called);
  if (!own.ok) return own;
  const found = await criterionIn(own.value.run, criterion, called);
  if (!found.ok) return found;
  const refused = consult(ANSWERED, { criterion, state: found.value.one.state }, openedIn(ANSWERED, called), "never");
  return refused.length > 0 ? failed(not(...refused)) : found;
}
const isRefuted = ({ state }: CriterionOfRun): boolean => state.is === "refuted";

/** The principal's yes to the call. The table has them asked before either tool that needs it is called. */
function directionOf({ direction }: Called): NonNullable<Called["direction"]> {
  if (direction === null) throw new Error("something is to be recorded under the principal's name and they were not asked");
  return direction;
}
/** Adds an entry, and gives what the tool says where that could not be made sure of. */
async function recorded(what: FactsByMessage["criterion-not-recorded"]["what"], criterion: string, run: RunState, entry: RunEntry["entry"], { call, caller: { session }, ...working }: Called): Promise<readonly Said[]> {
  const fault = notKept(await addToRun(run.run, session, entry, working, call));
  return fault === null ? [] : [{ message: "criterion-not-recorded", facts: { what, criterion, fault } }];
}

// ---- what was measured

const SHOWS_IT = [measurementShowsItsCriterion] as const;
const OF_ITS_COMMIT = [evidenceIsOfTheWorkingBranch, evidenceIsOfTheCommitItIsGivenFor] as const;
interface Proof extends Pick<FactsByMessage["criterion-was-proved"], "file" | "measured" | "target" | "isRefuted"> {
  readonly run: RunState;
  readonly commit: Commit;
}
async function proofOf(criterion: string, record: string, called: Called): Judging<Proof> {
  const found = await criterionToRecord(criterion, called);
  if (!found.ok) return found;
  const { run, one, main, working, prose } = found.value;
  const given = await evidenceGiven(record, { main }, called);
  if (!given.ok) return failed(not(...given.error));
  const at = workingHead(working);
  if (!at.ok) return at;

  const { at: file, text } = given.value;
  const lines = measurementIn(text ?? "");
  const unshown = consult(SHOWS_IT, { file, criterion: one.criterion, lines }, openedIn(SHOWS_IT, called), "never");
  if (unshown.length > 0) return failed(not(...unshown));
  const says = (line: MeasurementLine): string => lines.find(({ name }) => name === line)?.says ?? "";
  const { head } = at.value;
  const { commit, between, found: measured } = await commitNamed(says("head"), { ...at.value, main, prose });
  const elsewhere = consult(OF_ITS_COMMIT, { of: "criterion", file, commit, head, between, uncommitted: false, passed: null }, openedIn(OF_ITS_COMMIT, called), "never");
  if (elsewhere.length > 0) return failed(not(...elsewhere));
  // What the principal let through although code was changed since is taken for measured at the head.
  return succeeded({ run, file, commit: between === "no-code" && measured !== null ? measured : head, measured: says("measured"), target: says("target"), isRefuted: isRefuted(one) });
}
/** One measurement shows the criterion, at the commit it was made at. */
export async function prove(criterion: string, record: string, called: Called): Promise<ToolAnswer> {
  const proof = await judged(proofOf(criterion, record, called));
  if (!proof.ok) return proof.error;
  const { run, ...shows } = proof.value;
  const { commit, file } = shows;
  const fault = await recorded("proof", criterion, run, { kind: "evidence-recorded", step: run.step, name: "criterion", value: criterion, failed: [], commit, file }, called);
  return fault.length > 0 ? not(...fault) : did({ message: "criterion-was-proved", facts: { criterion, ...shows } });
}

// ---- the test that shows it

const WITH_A_REASON = [reasonIsGiven] as const;
const CORRECTED = [correctedCriterionNamesATest, correctionNamesATest, correctionNamesAnotherTest, correctedTestIsAtTheWorkingHead] as const;
const BETWEEN = " § ";
const nameOf = ({ file, title }: NamedTest): string => `${file}${BETWEEN}${title}`;
/** The test that words name. Where they name none whole, the part that is missing is empty. */
function testIn(words: string): NamedTest {
  const [before = ""] = words.split(BETWEEN);
  return testNamedIn(words) ?? { file: testNamedIn(nameOf({ file: before, title: "any" }))?.file ?? "", title: "" };
}
interface Correction {
  readonly run: RunState;
  readonly from: NamedTest;
  readonly to: NamedTest;
  readonly isRefuted: boolean;
}
async function correctionOf(criterion: string, test: string, why: string, called: Called): Judging<Correction> {
  const found = await criterionToRecord(criterion, called);
  if (!found.ok) return found;
  const { run, one, main, working: { commit: head } } = found.value;
  const unsaid = consult(WITH_A_REASON, { what: "correction", criterion, reason: why }, openedIn(WITH_A_REASON, called), "never");
  if (unsaid.length > 0) return failed(not(...unsaid));
  const to = testIn(test);
  const there = head !== null && to.file !== "" && await holdsTest(main, head, to);
  const refused = consult(CORRECTED, { criterion: one.criterion, to, corrected: one.corrected, head, there }, openedIn(CORRECTED, called), "at-first-refusal");
  const from = one.criterion.test;
  return refused.length > 0 || from === null ? failed(not(...refused)) : succeeded({ run, from, to, isRefuted: isRefuted(one) });
}
/** Whether the file holds the title at that commit. It throws where git could not be asked, for then it may. */
async function holdsTest(main: string, commit: Commit, { file: path, title }: NamedTest): Promise<boolean> {
  const file = await askInTime(COMMANDS.fileAt(main, { commit, path }));
  if (!file.ok && file.error.why !== "refused") throw new Error(`what ${path} holds is not known: ${file.error.why}`);
  return file.ok && file.value.raw.includes(title);
}
/** The design stays as it is. The correction waits for the evidence review, or for a design that names the test. */
export async function setTest(criterion: string, test: string, why: string, called: Called): Promise<ToolAnswer> {
  const correction = await judged(correctionOf(criterion, test, why, called));
  if (!correction.ok) return correction.error;
  const { run, from, to, ...stands } = correction.value;
  const named = { from: nameOf(from), to: nameOf(to) };
  const fault = await recorded("test", criterion, run, { kind: "criterion-test-changed", criterion, ...named, why, direction: directionOf(called) }, called);
  return fault.length > 0 ? not(...fault) : did({ message: "criterion-test-was-set", facts: { criterion, ...named, isTheDesigns: isSameTest(from, to), ...stands } });
}

// ---- one that goes unmet

interface Waiver {
  readonly run: RunState;
  readonly head: Commit;
}
async function waiverOf(criterion: string, why: string, called: Called): Judging<Waiver> {
  const found = await criterionToRecord(criterion, called);
  if (!found.ok) return found;
  const { run, working } = found.value;
  const unsaid = consult(WITH_A_REASON, { what: "waiver", criterion, reason: why }, openedIn(WITH_A_REASON, called), "never");
  if (unsaid.length > 0) return failed(not(...unsaid));
  const at = workingHead(working);
  return at.ok ? succeeded({ run, head: at.value.head }) : at;
}
/** The questions it answers are closed with it. One that could not be closed is told of, for the waiver stands all the same. */
export async function waive(criterion: string, why: string, called: Called): Promise<ToolAnswer> {
  const waiver = await judged(waiverOf(criterion, why, called));
  if (!waiver.ok) return waiver.error;
  const { run, head: commit } = waiver.value;
  const direction = directionOf(called);
  const fault = await recorded("waiver", criterion, run, { kind: "waiver-given", of: criterion, commit, reason: why, direction }, called);
  if (fault.length > 0) return not(...fault);
  const questions: string[] = [];
  const left: Said[] = [];
  for (const { question } of answeredByAWaiver(criterion, run.questions)) {
    const open = await recorded("question", question, run, { kind: "open-question-closed", question, how: "answered", reason: why, direction }, called);
    if (open.length === 0) questions.push(question);
    left.push(...open);
  }
  return did({ message: "criterion-was-waived", facts: { criterion, why, commit, questions } }, ...left);
}

// ---- where it stands

type Shown = Pick<FactsByMessage["criterion-of-run"], "is" | "by" | "file" | "commit" | "why">;
function told(state: CriterionState): Shown {
  const nothing = { is: state.is, by: "", file: "", commit: "", why: "" };
  if (state.is === "not-shown") return nothing;
  if (state.is === "waived") return { ...nothing, commit: state.by.commit, why: state.by.reason };
  const { file, commit } = state.by;
  return { ...nothing, by: state.is === "refuted" ? "review" : "name" in state.by ? state.by.name : "walk", file: file ?? "", commit: commit ?? "" };
}
/** One criterion of a run, which may be closed. */
export async function show(criterion: string, called: Called): Promise<ToolAnswer> {
  const asked = await runAskedAbout(called);
  if (!asked.ok) return asked.error;
  const found = await judged(criterionIn(asked.value.run, criterion, called));
  if (!found.ok) return found.error;
  const { one: { criterion: { tier, shows }, test, state, word } } = found.value;
  const named = test.from === "nowhere" ? test.waits : test.test;
  return did({ message: "criterion-of-run", facts: { criterion, tier, shows, ...told(state), test: named === null ? "" : nameOf(named), from: test.from, review: word ?? "" } });
}
