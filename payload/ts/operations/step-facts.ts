// What the conditions of a step are read from, for the step a run stands at and for the one it is to take: its plan, its record, the
// files these name, and what git says of its working branch. It judges nothing. What nobody can read is handed on as not met or as not
// known, never as met.
import type { TaskId } from "../core/ids.ts";
import { isBlank } from "../core/text/blanks.ts";
import { byBytes } from "../core/text/order.ts";
import { type CriterionResult, criterionState, evidenceIn, type NamedTest, type SaidOfCriterion, type TestInForce, testInForce } from "../domain/evidence/criterion.ts";
import { changesSinceAnApproval } from "../domain/close-out/correction.ts";
import { confirmsTheTest, questionState, type Reading, type ReviewedQuestion, standingRefutations, wordOfTheEvidenceReview, wordOwed } from "../domain/evidence/reviews.ts";
import { type CommitsSince, headState, type SaidOfHead } from "../domain/evidence/test-runs.ts";
import type { Criterion, CriterionState, Evidence, FullTestRun } from "../domain/evidence/types.ts";
import { changedOfARelease, isOfTheRelease, isProse } from "../domain/landing/changed-paths.ts";
import { type Criterion as PlannedCriterion, criteriaOf, testNamedIn, testTypeIn } from "../domain/plan/criteria.ts";
import { recordsStated } from "../domain/plan/header.ts";
import { readPlan } from "../domain/plan/reader.ts";
import { USUAL_FULL_TEST_RUNS } from "../domain/plan/scales.ts";
import { LAST_STEP, STEP_OF_THE_DOCUMENTS, STEP_OF_THE_EVIDENCE } from "../domain/plan/steps.ts";
import type { Plan, PlanHeader, Step, Task } from "../domain/plan/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import type { RunState } from "../domain/run/types.ts";
import { APPROVED_AT, approvalIn, RELEASE } from "../domain/steps/approvals.ts";
import { type AskedStep, environmentsIn, isDue } from "../domain/steps/asked.ts";
import type { FactsOfAStep } from "../domain/steps/conditions.ts";
import { isOver } from "../domain/steps/questions.ts";
import { listed } from "../formats/documents/settings.ts";
import { sectionsNamed, type WrittenDocument } from "../formats/documents/written-document.ts";
import { worktreeOwner } from "../formats/records/worktree-owner.ts";
import { readAnyText } from "../system/files.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { standing } from "../system/paths.ts";
import { known } from "./checkout.ts";
import { ask, askInTime } from "./git-answers.ts";
import { failsOnUnread, idsKept, recordAt } from "./kept.ts";
import { designOf, documentOf, faultsOfPlan, planOfRun, pointedFrom } from "./plan-written.ts";
import { questionsReviewed } from "./reviews.ts";
import { approvalsOf, branchOf, commandOf, fullTestRunsIn, proseOf, type RunUnderWay, type SeenBranch, withChoices } from "./run-read.ts";

export interface AskedFacts extends RunUnderWay, AskedStep {
  /** What only a commit brings with it. Null where the run is to take the step. */
  readonly commit: {
    /** By how much the text every session is given is longer with it. */
    readonly grown: FactsOfAStep["grown"];
    /** The task whose worktree it is made in. */
    readonly task: TaskId | null;
  } | null;
}

/** The plan a run works by, with what the principal chose since in its place. What has a fault is left out of it. */
export async function planUnderWay({ run, begun }: Pick<RunUnderWay, "run" | "begun">) {
  const text = known(await readAnyText(begun.plan));
  const written = documentOf(text ?? "");
  const document = withChoices(written, run.settings);
  const reading = readPlan(document);
  return { text, written, document, reading, plan: reading.valid ? reading.plan : reading.sound };
}

export async function stepFacts(asked: AskedFacts): Promise<FactsOfAStep> {
  const { run, begun, step, before, configuration, commit } = asked;
  const main = begun.project;
  const pointsTo = (pointer: string): string => pointedFrom(pointer, { main });
  const { text, written, document, reading, plan, approvals, branch, head, said, questions, criteria } = await criteriaOfRun(asked);
  const { header } = plan;
  const values = document.head.values;
  const faults = text === null ? 1 : faultsOfPlan(await planOfRun({ file: begun.plan, document: written, present: text, at: begun.plan, pointsTo }, run));

  const judged = judgedCriteria({ asked, plan, criteria, isSeen: (criterion) => approvalIn(approvals, criterion).is === "standing" });
  const states = judged.map(({ criterion, state }) => ({ criterion, state }));

  const tasks = [...plan.tasks.values()];
  const integrations = tasks.filter(({ kind }) => kind === "integrate").map(({ id }) => stateOfTask(run, id).is);
  const release = approvalIn(approvals, RELEASE);
  const approvedAt = release.is === "absent" ? null : release.given.commit;
  const environments = environmentsIn(values.environments ?? "");
  const records = recordsStated(values.adrs);

  return {
    step, before, header, approvals,
    faults: reading.valid ? faults : Math.max(faults, 1),
    shownBy: criteria.flatMap(({ criterion, cell }) => tasksNamed(cell("task"), plan).map((task) => ({ criterion: criterion.id, task }))),
    grown: commit?.grown ?? { bytes: 0, files: [] }, task: commit === null ? null : committingTask(commit.task, plan, run),
    scale: header.scale, rigor: header.rigor, isMultiAgent: values.multi_agent === true,
    requirements: header.requirements === null ? null : { file: header.requirements, isThere: isThere(pointsTo(header.requirements)) },
    runs: header.fullTestRuns ?? USUAL_FULL_TEST_RUNS, isBeforeTheReviews: testsBeforeItsReviews(tasks, run), state: headState(said),
    walk: header.walk, criteria: states, newest: await newestWalk(run), stated: environments, covered: run.walks.at(-1)?.environments ?? [],
    releaseCheck: releaseCheckAt(head, configuration.values["release-check"] ?? null, run),
    questions: questions.map((one) => ({ question: one.question, state: questionState(one) })),
    // No entry says yet that a test file landed failing, so none is known to be owed.
    owed: [],
    records: values.adrs, absent: records.is === "named" ? records.records.filter((record) => !isThere(pointsTo(record))) : [],
    integrations, merge: await mergeOf({ main, head, integration: header.integrationBranch }), isParked: isParked(document), isMerged: integrations.length > 0,
    standing: await standingWorktrees(asked, plan),
    evidence: run.evidence.flatMap((one) => evidenceIn(one) ?? []), deployTarget: header.deployTarget,
    evident: judged, judged,
    approvedAt, head, since: approvedAt === null ? [] : await sinceAnApproval(approvedAt, asked, header, branch),
  };
}

const isThere = (path: string): boolean => {
  const found = standing(path);
  return found.ok && found.value !== null;
};

// ---- the plan

/** The tasks a cell of the criteria names that the plan has. */
const tasksNamed = (cell: string, { tasks }: Plan): readonly Task[] => {
  const names = new Set(listed(cell));
  return [...tasks.values()].filter(({ id }) => names.has(id));
};
/** The words by which a criterion is shown at the close. */
const AT_THE_CLOSE = String(LAST_STEP);
/** The step at which a criterion is owed, which is that of the last of its tasks, and whether all of these are over. */
function owingTask(cell: string, plan: Plan, run: RunState): { readonly step: Step; readonly isDone: boolean } | null {
  if (cell === AT_THE_CLOSE) return { step: LAST_STEP, isDone: false };
  const named = tasksNamed(cell, plan);
  const last = named.toSorted((one, other) => one.step - other.step).at(-1);
  return last === undefined ? null : { step: last.step, isDone: named.every(({ id }) => isOver(stateOfTask(run, id).is)) };
}

/** The name of the approval by which the text every session is given may grow. */
const GROWTH = "doctrine-growth";
function committingTask(id: TaskId | null, plan: Plan, run: RunState): FactsOfAStep["task"] {
  const task = id === null ? undefined : plan.tasks.get(id);
  return task === undefined ? null : { id: task.id, is: stateOfTask(run, task.id).is, waits: task.needs.some((need) => need.on === "approval" && need.name === GROWTH) };
}

/** A plan that tests the whole before it is reviewed has a task that does, and writes the release's documents after the reviews. */
export function testsBeforeItsReviews(tasks: readonly Task[], run: RunState): boolean {
  const open = tasks.filter(({ id }) => stateOfTask(run, id).is !== "dropped");
  return open.some(({ kind, step }) => kind === "test" && step <= STEP_OF_THE_EVIDENCE) && open.some(({ kind, step }) => kind === "document" && step >= STEP_OF_THE_DOCUMENTS);
}

const WAKE_NOTE = "Wake Note";
/** The run was put off where its plan says what it waits for before it goes on. */
function isParked(document: WrittenDocument): boolean {
  const [note] = sectionsNamed(document, WAKE_NOTE);
  const first = note?.lines.find(({ text }) => !isBlank(text))?.text ?? note?.title.slice(WAKE_NOTE.length) ?? "";
  return !/^[ \t—:-]*(?:\(?none\)?\.?)?[ \t]*$/i.test(first);
}

// ---- what the record says

async function newestWalk({ walks }: RunState): Promise<FactsOfAStep["newest"]> {
  const walk = walks.at(-1);
  if (walk === undefined) return null;
  const text = await readAnyText(walk.file);
  return { file: walk.file, is: !text.ok || text.value === null ? "absent" : text.value === "" ? "empty" : "there" };
}

/** The last result of the project's own check at this very version, and otherwise whether one was made before. */
function releaseCheckAt(head: Commit, command: string | null, { evidence }: RunState): FactsOfAStep["releaseCheck"] {
  if (command === null || isBlank(command)) return "none";
  const made = evidence.filter(({ name }) => name === "release-check");
  const here = made.findLast(({ commit }) => commit === head);
  if (here === undefined) return made.some(({ value }) => value === "passed") ? "behind" : "not-run";
  return here.value === "passed" ? "passed" : "failed";
}

/** The worktrees of the run whose folders are still there. One whose task the plan does not have is no correction's, and is left behind as much as any. */
async function standingWorktrees({ run, store }: RunUnderWay, { tasks }: Plan): Promise<FactsOfAStep["standing"]> {
  const all = await Promise.all((await idsKept(worktreeOwner.place, store)).map(async (worktree) => ({ worktree, last: (await recordAt(worktreeOwner, { worktree }, store, failsOnUnread)).at(-1) })));
  return all.flatMap(({ worktree, last }) => {
    if (last?.run !== run.run || !isThere(last.path)) return [];
    return [{ worktree, kind: (last.task === null ? undefined : tasks.get(last.task))?.kind ?? "build" }];
  });
}

// ---- what came after an approval of the release

/** What was committed since, as an approval of the release takes it: neither what the principal said of the entry as a correction ends it, nor the reviews bionic wrote there. */
export async function sinceAnApproval(approved: Commit, { run, begun: { project }, configuration: { values } }: Pick<RunUnderWay, "run" | "begun" | "configuration">, { workingBranch: branch }: Pick<PlanHeader, "workingBranch">, seen: Pick<SeenBranch, "since">): Promise<CommitsSince> {
  const since = seen.since(approved);
  const changes = branch === null || typeof since === "string" ? null : await ask(COMMANDS.changesSince(project, { branch, since: approved }));
  if (typeof since === "string") return since;
  const paths = new Map(changes?.map((one) => [one.commit, one.paths]));
  const prose = proseOf(project, values);
  const parts = new Set(run.releaseParts.flatMap(({ part, commit }) => (part === "reviews" ? [commit] : [])));
  const all = since.flatMap(({ commit }) => {
    const own = paths.get(commit);
    return own === undefined ? [] : [{
      commit, changes: changedOfARelease(own, prose), isReviewsPart: parts.has(commit), files: own.map((path) => ({ path, isProse: isProse(path, prose), isOfTheRelease: isOfTheRelease(path) })),
    }];
  });
  return all.length < since.length ? "not-read" : changesSinceAnApproval.decide({ approved, correction: run.corrections.at(-1) ?? null, since: all });
}

// ---- the branch the release goes to

/** Whether the branch holds the head, as it was last fetched where the project has an `origin`. */
async function mergeOf({ main, head, integration }: { readonly main: string; readonly head: Commit; readonly integration: string | null }): Promise<FactsOfAStep["merge"]> {
  if (integration === null) return "no-branch";
  const remote = await askInTime(COMMANDS.remoteAddress(main, { remote: "origin" }));
  if (!remote.ok) return "not-known";
  const tip = await ask(COMMANDS.commitAt(main, { name: `${remote.value === null ? "refs/heads" : "refs/remotes/origin"}/${integration}` }));
  const isHeld = tip === null ? null : await ask(COMMANDS.isHeldBy(main, { commit: head, by: tip }));
  return isHeld === null ? "not-known" : isHeld ? "seen" : "not-seen";
}

// ---- the criteria

/** A criterion of a run: what its documents say of it, and where it stands by everything that was said of it since. */
export interface CriterionOfRun extends Pick<PlannedCriterion, "cell"> {
  /** As the design gives it now. */
  readonly criterion: Criterion;
  /** Whether the test the design names was ever corrected. */
  readonly corrected: boolean;
  readonly test: TestInForce;
  readonly state: CriterionState;
  /** What the evidence review says of it. Null where none has said anything that still stands. */
  readonly word: CriterionResult | null;
}
/**
 * The criteria of a run, with the plan they are judged by, its approvals, its working branch, the full test runs made of it and its reviews.
 * It throws where git does not say at which commit the project stands, since nothing is then known of any.
 */
export async function criteriaOfRun(under: RunUnderWay) {
  const { run, begun, configuration } = under;
  const main = begun.project;
  const planned = await planUnderWay(under);
  const { document, plan } = planned;
  const { header } = plan;
  const [approvals, design, branch] = await Promise.all([
    approvalsOf(under, header), designOf(document, begun.plan, (pointer) => pointedFrom(pointer, { main })), branchOf(main, header.workingBranch, header.base, proseOf(main, configuration.values)),
  ]);
  const head = branch.head ?? await ask(COMMANDS.commitAt(main, { name: "HEAD" }));
  if (head === null) throw new Error("git did not say at which commit the project stands");
  const command = await commandOf(main, head, configuration.values);
  const { said } = await fullTestRunsIn(under, command, branch.since);

  const all = criteriaOf({ plan: document, design });
  const named = all.flatMap(({ cell }) => testNamedIn(cell("test")) ?? []);
  const questions = await questionsReviewed({ run, plan, main, branch: branch.base === null || typeof branch.sinceTheBase === "string" ? null : { base: branch.base, since: branch.sinceTheBase }, tests: named });
  const criteria = await standingCriteria({ under, all, questions, said, command, head, branch, isOfTheDesign: approvalIn(approvals, APPROVED_AT[2]).is === "standing" });
  return { ...planned, approvals, branch, head, command, said, questions, criteria };
}

interface AskedCriteria {
  readonly under: RunUnderWay;
  readonly all: readonly PlannedCriterion[];
  readonly questions: readonly ReviewedQuestion[];
  readonly said: readonly SaidOfHead[];
  /** That of the full test run. */
  readonly command: string | null;
  readonly head: Commit;
  readonly branch: SeenBranch;
  /** Whether the design, as it stands, is the one that was approved. */
  readonly isOfTheDesign: boolean;
}
async function standingCriteria({ under: { run, begun }, all, questions, said, command, head, branch, isOfTheDesign }: AskedCriteria): Promise<readonly CriterionOfRun[]> {
  const readings = questions.flatMap(({ links }) => links.flatMap((link): readonly Reading[] => (link.is === "reading" ? [link.reading] : []))).toSorted((one, other) => byBytes(one.at, other.at));
  const line = questions[0]?.branch ?? [];
  const refuted = standingRefutations(readings, line);
  const tested = testedLike(head, branch.sinceTheBase, branch.base);
  const shown = all.map(({ id, cell }) => {
    const criterion: Criterion = { id, tier: testTypeIn(cell("test-type")) ?? "live", shows: cell("test"), test: testNamedIn(cell("test")) };
    return { cell, criterion, ...testOf(criterion, run, readings, isOfTheDesign) };
  });
  const isHeld = await heldAt(head, begun.project, shown.flatMap(({ test }) => (test.from === "nowhere" ? [] : test.test ?? [])));
  const inTheRecord: readonly SaidOfCriterion[] = [
    ...run.evidence.flatMap((one) => { const by = evidenceIn(one); return by === null ? [] : [{ kind: "evidence", by } as const]; }),
    ...run.walks.map((by) => ({ kind: "walk", by }) as const),
    ...(command === null ? [] : said.flatMap((one): readonly SaidOfCriterion[] => (one.kind === "full-test-run" ? [{ kind: "test-run", by: evidenceOf(one.run, run.step), command, passed: one.run.passed }] : []))),
    ...run.waivers.map((by) => ({ kind: "waiver", by }) as const),
  ];
  return shown.map((one) => {
    const { criterion: { id }, test } = one;
    const ofThis = [...inTheRecord, ...refuted.filter(({ criterion }) => criterion === id).map(({ by }) => ({ kind: "refutation", by }) as const)];
    const isRun = test.from !== "nowhere" && test.test !== null && isHeld(test.test);
    const state = criterionState({ criterion: id, tested, command: isRun ? command : null, said: ofThis.toSorted((first, other) => byBytes(first.by.at, other.by.at)) });
    return { ...one, state, word: wordOfTheEvidenceReview(id, readings, line, refuted) };
  });
}

interface JudgedCriteria {
  readonly asked: Pick<AskedFacts, "run" | "step">;
  readonly plan: Plan;
  readonly criteria: readonly CriterionOfRun[];
  /** Whether the principal said that they saw it. */
  readonly isSeen: (criterion: string) => boolean;
}
type JudgedFacts = FactsOfAStep["evident"][number] & FactsOfAStep["judged"][number];
export const judgedCriteria = ({ asked: { run, step }, plan, criteria, isSeen }: JudgedCriteria): readonly JudgedFacts[] => criteria.map(({ criterion: { id, tier }, cell, state, word }) => ({
  criterion: id, tier, state: state.is, isSeen: isSeen(id),
  isDue: isDue({ step, state: state.is, task: owingTask(cell("task"), plan, run), isDelivered: run.evidence.some(({ name }) => name === "delivered") }),
  isFileThere: "by" in state && "file" in state.by && state.by.file !== null ? isThere(state.by.file) : null,
  owes: wordOwed({ step, rigor: plan.header.rigor ?? "double", tier, state: state.is, word, seenByThePrincipal: isSeen(id) }),
}));

/** What a full test run says of a criterion, as the entry it would be. */
const evidenceOf = ({ at, commit, passed }: FullTestRun, step: Step): Evidence => ({ at, step, name: "full-test-run", value: passed ? "passed" : "failed", failed: [], commit, file: null });

/** The commits a test run of which says what one of the head would: after each of them only prose was committed. */
function testedLike(head: Commit, since: CommitsSince, base: Commit | null): ReadonlySet<Commit> {
  if (typeof since === "string" || base === null) return new Set([head]);
  const code = since.findLastIndex(({ changes }) => changes !== "prose");
  return new Set([head, ...(code < 0 ? [base] : []), ...since.slice(Math.max(code, 0)).map(({ commit }) => commit)]);
}

/** The test that shows a criterion, the design's or the one it was given in its place. */
function testOf(criterion: Criterion, { criterionTests }: RunState, readings: readonly Reading[], approved: boolean): Pick<CriterionOfRun, "test" | "corrected"> {
  const latest = criterionTests.findLast((one) => one.criterion === criterion.id);
  const [from, to] = [testNamedIn(latest?.from ?? ""), testNamedIn(latest?.to ?? "")];
  return {
    corrected: latest !== undefined,
    test: testInForce({
      criterion, approved, correction: from === null || to === null ? null : { from, to },
      confirmed: to !== null && confirmsTheTest({ criterion: criterion.id, test: to, readings }),
    }),
  };
}

/** Which of these tests a commit holds: the file is there, and the title stands in it. */
async function heldAt(commit: Commit, main: string, tests: readonly NamedTest[]): Promise<(test: NamedTest) => boolean> {
  const files = new Map(await Promise.all([...new Set(tests.map(({ file }) => file))].map(async (path) => [path, await ask(COMMANDS.fileAt(main, { commit, path }))] as const)));
  return ({ file, title }) => files.get(file)?.raw.includes(title) === true;
}
