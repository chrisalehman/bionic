// What the tools on the evidence of a run do. A file that shows the work is recorded with the commit it is of, and what a test run showed
// is worked out each time from the harness's report of it: no tool here starts a test, and none takes a log's word for how a run ended.
import { consult } from "../../core/consult.ts";
import type { TaskId } from "../../core/ids.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { digestOf } from "../../core/text/digest.ts";
import { byBytes } from "../../core/text/order.ts";
import { goingBy, nameIn, pathIn } from "../../core/text/paths.ts";
import { type CriterionResult, criterionResultIn } from "../../domain/evidence/criterion.ts";
import { REVIEW_RESULTS } from "../../domain/evidence/review-page.ts";
import {
  commitTheRunBeganFromIsKnown, criterionIsOfTheRequirements, type CutLine, cutTestNamesWhatTakesItsPlace, earlierFailureFailedAtTheStart, earlierFailureFailedInTheFullTestRun, earlierFailureFollowsAFullTestRun, earlierFailureWasThereAtTheStart,
  evidenceIsOfCommittedWork, evidenceIsOfTheCommitItIsGivenFor, evidenceFileIsThere, evidenceIsOfTheWorkingBranch, evidenceOfATaskIsAFileItNames, evidenceSaysThatItPassed, type GivenEvidence, headPassesItsFullTestRun, logIsOfTheFullTestRun,
  type TestAtTheStart, testThatTakesItsPlaceWasSeenToFail, walkKeepsWhatItShowed, walkRecordHasItsForm,
} from "../../domain/evidence/rules.ts";
import { failedFirstIn, failedTestsIn, headState, latestFullTestRun, type MadeTestRun, newestRunAt, testRunAt, testRunEvidence } from "../../domain/evidence/test-runs.ts";
import type { EvidenceName } from "../../domain/evidence/types.ts";
import { BESIDE_THE_RUNNER } from "../../domain/landing/full-test-runs.ts";
import { namedTaskIsOfThePlan } from "../../domain/plan/drop-rules.ts";
import { filesNamedBy } from "../../domain/plan/files.ts";
import type { ReviewQuestion, Task } from "../../domain/plan/types.ts";
import type { RunState } from "../../domain/run/types.ts";
import { RUNNER, THESE_ALONE } from "../../domain/shell-command/kinds.ts";
import { notKept } from "../../formats/change.ts";
import { cutTestsIn, failsUnder } from "../../formats/documents/cut-tests.ts";
import { readingsIn } from "../../formats/documents/review-page.ts";
import { failuresIn } from "../../formats/documents/test-run-log.ts";
import { walkIn, type WalkLines } from "../../formats/documents/walk-page.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { FactsByMessage } from "../../messages/message.ts";
import { readAnyText } from "../../system/files.ts";
import { type Commit, COMMANDS } from "../../system/git.ts";
import { type Called, did, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { type Checkout, checkoutOf, known, projectHere } from "../checkout.ts";
import { commitCalled, commitNamed, evidenceFileAt, evidenceGiven, type FoundEvidence, type HeadOfBranch, isInHistory, judged, type Judging, type NamedCommit, placeNamed, textAt, workingHead } from "../evidence-files.ts";
import { toldByGit } from "../git-answers.ts";
import { commandForFiles } from "../named-commands.ts";
import { madeRunsOf, proseOf, type RunUnderWay, runUnderWay } from "../run-read.ts";
import { documentsOf } from "../plan-written.ts";
import { landedOf, reviewGiven } from "../reviews.ts";
import { addToRun, openRunOf, runAskedAbout } from "../runs.ts";
import { SHOWS_NOTHING } from "../shell-call-ended.ts";
import { criteriaOfRun, planUnderWay } from "../step-facts.ts";

// ---- what a call is judged by

/** The caller's open run, its criteria as they stand, and the head of its working branch. */
interface Standing extends HeadOfBranch {
  readonly under: RunUnderWay;
  readonly all: Awaited<ReturnType<typeof criteriaOfRun>>;
}
async function standingOf(called: Called): Judging<Standing> {
  const own = await openRunOf(called);
  if (!own.ok) return own;
  const under = await runUnderWay(own.value.run, called.caller.session, called.store);
  const all = await criteriaOfRun(under);
  const at = workingHead({ branch: all.plan.header.workingBranch, commit: all.branch.head });
  const main = under.begun.project;
  return at.ok ? succeeded({ ...at.value, under, all, main, prose: proseOf(main, under.configuration.values) }) : at;
}

/** Why a test run that was made shows nothing. It is empty where the run shows something, or was made under another configuration. */
const whyNothing = (made: MadeTestRun | null | undefined): readonly Said[] => (made == null ? [] : consult(SHOWS_NOTHING, made, [], "never"));

/** What is to be recorded, and what the tool says once it is. */
interface Ready {
  readonly under: RunUnderWay;
  readonly entries: readonly RunEntry["entry"][];
  /** As it is named where it could not be recorded. */
  readonly of: string;
  readonly says: readonly Said[];
}
/** One after the other, and none after one that could not be made sure of. */
async function recorded(what: FactsByMessage["evidence-not-recorded"]["what"], judging: Judging<Ready>, { call, caller: { session }, ...working }: Called): Promise<ToolAnswer> {
  const ready = await judged(judging);
  if (!ready.ok) return ready.error;
  const { under: { run }, entries, of, says } = ready.value;
  for (const entry of entries) {
    const fault = notKept(await addToRun(run.run, session, entry, working, call));
    if (fault !== null) return not({ message: "evidence-not-recorded", facts: { what, of, fault } });
  }
  return did(...says);
}

// ---- what shows the work

export type KindOfEvidence = "full-test-run" | "walk" | "task";
type Kinds = { readonly [Kind in KindOfEvidence]: (standing: Standing, files: readonly FoundEvidence[], environments: readonly string[], called: Called) => Judging<Omit<Ready, "under">> };
const KINDS: Kinds = { "full-test-run": fullTestRun, "walk": walks, "task": shownTask };

export function add(kind: KindOfEvidence, files: readonly string[], environments: readonly string[], called: Called): Promise<ToolAnswer> {
  return recorded(kind, (async () => {
    const standing = await standingOf(called);
    if (!standing.ok) return standing;
    const found = await Promise.all([...new Set(files)].map((file) => evidenceGiven(file, standing.value, called)));
    const refused = found.flatMap((one) => (one.ok ? [] : one.error));
    if (refused.length > 0) return failed(not(...refused));
    const ready = await KINDS[kind](standing.value, found.flatMap((one) => (one.ok ? [one.value] : [])), environments, called);
    return ready.ok ? succeeded({ under: standing.value.under, ...ready.value }) : ready;
  })(), called);
}

const TESTED = [headPassesItsFullTestRun] as const;
const ITS_LOG = [logIsOfTheFullTestRun, evidenceIsOfCommittedWork] as const;
/** The run stands by the harness's report alone. What failed in it only its log says. */
async function fullTestRun({ under, all: { said, command }, head }: Standing, files: readonly FoundEvidence[], _: readonly string[], called: Called): ReturnType<Kinds["full-test-run"]> {
  // That the principal releases over a failure changes nothing of what the run was.
  const state = headState(said.filter(({ kind }) => kind === "full-test-run"));
  const refused = consult(TESTED, { head, state }, [], "never");
  if (state.is !== "passed" && state.is !== "failed") {
    const why = whyNothing(command === null ? null : (await madeRunsOf(under, (typed) => typed === command)).at(-1));
    // A run that was made and shows nothing is told of by itself: that none was made would be wrong.
    return failed(not(...(why.length > 0 && state.is === "never-run" ? [] : refused), ...why));
  }
  const { commit, passed } = state.run;
  const logs = files.map(({ at: file, text }) => ({ file, ...failuresIn(text ?? "") }));
  const names = passed ? [] : failedTestsIn(logs);
  const paths = files.map(({ at }) => at);
  if (names === null) return failed(not(...refused, { message: "full-test-run-names-no-failures", facts: { files: paths } }));
  const ofAnother = logs.flatMap((one) => consult(ITS_LOG, { ...one, ran: commit, passed }, openedIn(ITS_LOG, called), "at-first-refusal"));
  if (ofAnother.length > 0) return failed(not(...ofAnother));
  return succeeded({
    of: paths.join(", "), says: [{ message: "full-test-run-was-recorded", facts: { commit, passed, failed: names, files: paths } }],
    entries: paths.map((file) => ({ kind: "evidence-recorded", step: under.run.step, name: "full-test-run", value: passed ? "passed" : "failed", failed: names, commit, file })),
  });
}

// ---- a walk

const HAS_ITS_FORM = [walkRecordHasItsForm] as const;
const ON_THE_BRANCH = [evidenceIsOfTheWorkingBranch] as const;
const OF_THE_RUN = [criterionIsOfTheRequirements] as const;
const KEEPS = [walkKeepsWhatItShowed] as const;
interface FoundWalk {
  readonly file: string;
  readonly commit: Commit;
  readonly whole: string;
  readonly confirmed: readonly string[];
  readonly refuted: readonly string[];
  /** What it says nothing for or against. */
  readonly left: readonly string[];
}
async function walks(standing: Standing, files: readonly FoundEvidence[], environments: readonly string[], called: Called): ReturnType<Kinds["walk"]> {
  const pages = files.map(({ at: file, text }) => ({ file, page: walkIn(text ?? "") }));
  const malformed = pages.flatMap((one) => consult(HAS_ITS_FORM, one, [], "never"));
  if (malformed.length > 0) return failed(not(...malformed));
  const { all: { criteria } } = standing;
  const ids = criteria.map(({ criterion: { id } }) => id);
  const shown = criteria.flatMap(({ criterion: { id }, state }) => (state.is === "shown" && !("name" in state.by) ? [id] : []));
  // What one of them leaves out another may hold.
  const named = pages.flatMap(({ page }) => page.rows.map(({ criterion }) => criterion));
  const found = await Promise.all(pages.map(({ file, page }) => walkAt(file, page, standing)));
  const refused = [
    ...found.flatMap((one) => (one.ok ? [] : one.error)),
    ...consult(OF_THE_RUN, { named, criteria: ids }, [], "never"), ...consult(KEEPS, { file: pages.map(({ file }) => file).join(", "), named, shown, criteria: ids }, openedIn(KEEPS, called), "never"),
  ];
  if (refused.length > 0) return failed(not(...refused));
  const made = found.flatMap((one) => (one.ok ? [one.value] : []));
  const isHeld = new Set(criteria.flatMap(({ criterion: { id }, state }) => (state.is === "refuted" ? [id] : [])));
  return succeeded({
    of: made.map(({ file }) => file).join(", "),
    says: made.map((one) => ({ message: "walk-was-recorded", facts: { ...one, held: one.confirmed.filter((id) => isHeld.has(id)) } })),
    entries: made.flatMap(({ file, commit, confirmed, refuted }) => {
      const entry = (passed: boolean, of: readonly string[]): RunEntry["entry"] => ({ kind: "walk-recorded", criteria: of, environments, commit, passed, file });
      // A walk that neither met nor refuted anything was made all the same.
      return [...(refuted.length === 0 ? [] : [entry(false, refuted)]), ...(confirmed.length === 0 && refuted.length > 0 ? [] : [entry(true, confirmed)])];
    }),
  });
}
/** A walk is recorded at the commit its record names, and at the head where it names none. */
async function walkAt(file: string, page: WalkLines, standing: Standing): Promise<Result<FoundWalk, readonly Said[]>> {
  const { head } = standing;
  const { found: commit, ...made }: NamedCommit = page.commit === null ? { commit: head, found: head, between: "no-code" } : await commitNamed(page.commit, standing);
  const refused = consult(ON_THE_BRANCH, { of: "walk", file, head, ...made, uncommitted: false, passed: null }, [], "never");
  if (refused.length > 0 || commit === null) return failed(refused);
  const as = (...results: readonly CriterionResult[]): readonly string[] => page.rows.flatMap(({ criterion, result }) => (results.some((one) => one === criterionResultIn(result)) ? [criterion] : []));
  return succeeded({ file, commit, whole: page.wholes.at(-1) ?? "", confirmed: as("confirmed"), refuted: as("refuted"), left: as("unverifiable", "waived") });
}

// ---- a task

const IS_NAMED = [evidenceOfATaskIsAFileItNames] as const;
const SHOWS_A_TASK = [evidenceIsOfTheCommitItIsGivenFor, evidenceIsOfCommittedWork, evidenceSaysThatItPassed] as const;
const placesNamedBy = (task: Task, project: Pick<Checkout, "main">): ReadonlySet<string> => new Set(filesNamedBy(task).map((named) => placeNamed(named, project)));
/** A page that says which commits were read is a review. Of any other file a run of the tests of the task that names it is what shows that task. */
async function shownTask(standing: Standing, files: readonly FoundEvidence[], _: readonly string[], called: Called): ReturnType<Kinds["task"]> {
  const { head, main, all: { plan }, under: { run } } = standing;
  const all = [...plan.tasks.values()].map((task) => ({ task, places: placesNamedBy(task, { main }) }));
  const named = files.map((file) => ({ file, tasks: all.flatMap(({ task, places }) => (places.has(file.at) ? [task] : [])) }));
  const unnamed = named.flatMap(({ file: { at: file }, tasks }) => consult(IS_NAMED, { file, tasks: tasks.map(({ id }) => id) }, openedIn(IS_NAMED, called), "never"));
  if (unnamed.length > 0) return failed(not(...unnamed));

  const read = await Promise.all(named.map(async (one) => ({ ...one, review: await asAReview(one.file, standing) })));
  const runs = await runsAtTheHead(read.flatMap(({ review, tasks }) => (review === null ? tasks : [])), standing);
  if (!runs.ok) return runs;
  const shown = read.flatMap(({ file: { at: file }, tasks, review }): readonly { readonly given: GivenEvidence; readonly tasks: readonly TaskId[]; readonly command: string }[] => {
    const ids = tasks.map(({ id }) => id);
    if (review !== null) return [{ given: review, tasks: ids, command: "" }];
    return [...Map.groupBy(runs.value.filter(({ task }) => ids.includes(task)), ({ made }) => made)].map(([made, of]) => {
      const { shows } = testRunEvidence(made.run, made.shown);
      const as = made.run.reported?.report.as;
      const passed = as === "passed" ? true : as === "failed" ? false : null;
      return { given: { of: "task", file, head, commit: head, between: "no-code", uncommitted: shows === "nothing", passed }, tasks: of.map(({ task }) => task), command: made.run.intended.command };
    });
  });
  const refused = shown.flatMap(({ given }) => consult(SHOWS_A_TASK, given, openedIn(SHOWS_A_TASK, called), "never"));
  if (refused.length > 0) return failed(not(...refused));
  const paths = files.map(({ at }) => at);
  return succeeded({
    of: paths.join(", "), says: shown.map(({ given: { file }, tasks, command }) => ({ message: "task-was-shown", facts: { tasks, file, commit: head, command } })),
    entries: paths.map((file) => ({ kind: "evidence-recorded", step: run.step, name: "task", value: "passed", failed: [], commit: head, file })),
  });
}
async function asAReview({ at: file, text }: FoundEvidence, standing: Standing): Promise<GivenEvidence | null> {
  const last = readingsIn(text ?? "").at(-1);
  if (last === undefined) return null;
  const { commit, between } = await commitNamed(last.range?.to ?? "", standing);
  const says = last.head.find(({ name }) => name === "result")?.says ?? "";
  // A review that found something was made, and what it found is decided where it is recorded.
  return { of: "task", file, head: standing.head, commit, between, uncommitted: false, passed: REVIEW_RESULTS.some((result) => result === says) ? says !== "fail" : null };
}
interface RunOfATask {
  readonly task: TaskId;
  readonly made: MadeTestRun;
}
/** The newest run at the head of each task's own tests, or of them all. One over changes that were not committed is given too, for a rule to refuse. */
async function runsAtTheHead(tasks: readonly Task[], { under, all, main, head }: Standing): Judging<readonly RunOfATask[]> {
  const { values, bytes } = under.configuration;
  const asked = await Promise.all([...new Set(tasks)].map(async ({ id: task, files }) =>
    ({ task, commands: [await commandAt(head, files.map(({ path }) => path), { main, values }), all.command].filter((one) => one !== null) })));
  const made = await madeRunsOf(under, (typed) => asked.some(({ commands }) => commands.includes(typed)));
  const found = asked.map((one) => ({ ...one, made: newestRunAt({ commands: one.commands, configuration: digestOf(bytes), commit: head }, made) }));
  const lacking = [
    ...found.flatMap(({ made: run, ...one }): readonly Said[] => (run === null ? [{ message: "task-has-no-run-at-the-head", facts: { ...one, head } }] : [])),
    // One run may be that of several tasks.
    ...[...new Set(found.map(({ made: run }) => run))].flatMap((run) => {
      const showed = run === null ? null : testRunEvidence(run.run, run.shown);
      return showed?.shows === "nothing" && showed.why !== "uncommitted-change" ? whyNothing(run) : [];
    }),
  ];
  return lacking.length > 0 ? failed(not(...lacking)) : succeeded(found.flatMap(({ task, made: run }) => (run === null ? [] : [{ task, made: run }])));
}
/** The command that runs the tests among these files alone, where a checkout stands at this commit. Null where there is none. */
const commandAt = async (commit: Commit, files: readonly string[], { main, values }: { readonly main: string; readonly values: RunUnderWay["configuration"]["values"] }): Promise<string | null> =>
  commandForFiles(files, values, (await textAt(main, { commit, path: RUNNER }))?.includes(THESE_ALONE) === true);

// ---- a test that failed before the run began

const FAILED_NOW = [earlierFailureFollowsAFullTestRun, earlierFailureFailedInTheFullTestRun, commitTheRunBeganFromIsKnown] as const;
const FAILED_THEN = [earlierFailureWasThereAtTheStart, earlierFailureFailedAtTheStart] as const;
/** The test is run where the run began by whoever asks, for bionic starts none. What that run showed is read from its report. */
export const addInherited = (named: string, called: Called): Promise<ToolAnswer> => recorded("earlier-failure", (async () => {
  const standing = await standingOf(called);
  if (!standing.ok) return standing;
  const { under, all: { branch: { base }, plan: { header } }, main } = standing.value;
  const { run, configuration: { values, bytes } } = under;
  const fullTestRun = latestFullTestRun(run);
  const path = goingBy(named, BESIDE_THE_RUNNER);
  // A file may be named by its path where the log names it by its name alone.
  const test = fullTestRun?.failed.find((one) => goingBy(one, BESIDE_THE_RUNNER) === path) ?? named;
  const refused = consult(FAILED_NOW, { test, fullTestRun, base: { written: header.base, commit: base } }, openedIn(FAILED_NOW, called), "at-first-refusal");
  if (refused.length > 0 || base === null || fullTestRun === null) return failed(not(...refused));

  const [command, file] = await Promise.all([commandAt(base, [path], { main, values }), textAt(main, { commit: base, path })]);
  const there = file !== null;
  if (there && command === null) return failed(not({ message: "earlier-failure-has-no-command", facts: { file: path } }));
  const made = there ? await madeRunsOf(under, (typed) => typed === command) : [];
  const first = made[0]?.run.intended.command;
  const configuration = digestOf(bytes);
  const showed = first === undefined ? null : testRunAt({ command: first, configuration }, base, made);
  const found: TestAtTheStart["found"] = !there ? "no-such-test" : showed === null || showed.shows === "nothing" ? "not-run" : showed.shows;
  const against = consult(FAILED_THEN, { test, base, found }, openedIn(FAILED_THEN, called), "never");
  if (against.length > 0) {
    const why = found === "not-run" ? whyNothing(newestRunAt({ commands: command === null ? [] : [command], configuration, commit: base }, made)) : [];
    return failed(not(...(why.length > 0 ? why : against), ...(found === "not-run" && why.length === 0 ? [{ message: "earlier-failure-is-to-be-run", facts: { base, command: command ?? "" } } as const] : [])));
  }
  return succeeded({
    under, of: test, says: [{ message: "earlier-failure-was-recorded", facts: { test, base, commit: fullTestRun.commit, left: failedFirstIn(fullTestRun.commit, run).filter((one) => one !== test) } }],
    entries: [{ kind: "evidence-recorded", step: run.step, name: "earlier-failure", value: test, failed: [], commit: fullTestRun.commit, file: null }],
  });
})(), called);

// ---- what was recorded

export type ListedKind = EvidenceName | "walk" | "review";
type Shown = FactsByMessage["evidence-in-the-list"];
interface Listed extends Shown {
  readonly commit: Commit | null;
}
function everyOf({ evidence, walks: made, reviews }: RunState): readonly Listed[] {
  const all = [
    ...evidence.map(({ at, name, value, failed: names, commit, file }) => ({ at, what: name, says: value, names, commit, file: file ?? "" })),
    ...made.map(({ at, passed, criteria, commit, file }) => ({ at, what: "walk", says: passed ? "confirmed" : "refuted", names: criteria, commit, file })),
    ...reviews.map(({ at, question, result, commit, file }) => ({ at, what: "review", says: result, names: [question], commit, file })),
  ];
  return all.toSorted((one, other) => byBytes(one.at, other.at)).map(({ at: _, ...one }) => one);
}
interface AskedList {
  /** As it is named. Null asks for the newest of the working branch. */
  readonly commit: string | null;
  readonly kind: ListedKind | null;
  readonly task: TaskId | null;
}
const OF_THE_PLAN = [namedTaskIsOfThePlan] as const;
interface FoundList {
  readonly run: string;
  readonly commit: Commit;
  readonly here: readonly Listed[];
  readonly elsewhere: readonly Commit[];
}
async function listOf({ commit: named, kind, task }: AskedList, called: Called): Judging<FoundList> {
  const asked = await runAskedAbout(called);
  if (!asked.ok) return asked;
  const under = await runUnderWay(asked.value.run, called.caller.session, called.store);
  const { run, begun: { project: main } } = under;
  const { plan } = await planUnderWay(under);
  const unknown = task === null ? [] : consult(OF_THE_PLAN, { task, plan }, [], "never");
  if (unknown.length > 0) return failed(not(...unknown));
  const branch = plan.header.workingBranch;
  const at = named === null ? workingHead({ branch, commit: branch === null ? null : await toldByGit(COMMANDS.commitAt(main, { name: `refs/heads/${branch}` })) }) : null;
  if (at?.ok === false) return at;
  const commit = at === null ? await commitCalled(named ?? "", { main }) : at.value.head;
  if (commit === null) return failed(not({ message: "evidence-of-an-unknown-commit", facts: { commit: named ?? "" } }));

  const own = task === null ? null : plan.tasks.get(task) ?? null;
  const files = own === null ? null : placesNamedBy(own, { main });
  const landed = task === null ? null : landedOf(run.tasks, task);
  const all = everyOf(run).filter((one) => (kind === null || one.what === kind) && (files === null || files.has(one.file) || (one.what === "landing-check" && one.commit === landed)));
  return succeeded({ run: run.run, commit, here: all.filter((one) => one.commit === commit), elsewhere: [...new Set(all.flatMap((one) => (one.commit === null || one.commit === commit ? [] : [one.commit])))] });
}
/** The evidence of a run, which may be closed, at one commit. */
export async function list(asked: AskedList, called: Called): Promise<ToolAnswer> {
  const found = await judged(listOf(asked, called));
  if (!found.ok) return found.error;
  const { here, ...of } = found.value;
  return did({ message: "evidence-of-run", facts: { ...of, count: here.length } }, ...here.map(({ commit: _, ...facts }): Said => ({ message: "evidence-in-the-list", facts })));
}

// ---- the form of a file

const IS_THERE = [evidenceFileIsThere] as const;
const CUTS = [cutTestNamesWhatTakesItsPlace, testThatTakesItsPlaceWasSeenToFail] as const;
/** A record of cut tests is told from the others by its file's name alone. */
const CUT_TESTS = "cuts.md";
type Form = Pick<FactsByMessage["evidence-has-its-form"], "as" | "count">;
/** What can be held against a file before it is recorded. What rests on the run and on who made it is asked as it is recorded. */
async function formOf(record: string, asked: ReviewQuestion | null, called: Called): Judging<Form & { readonly file: string }> {
  const project = checkoutOf(projectHere());
  const given = await evidenceFileAt(record, project);
  const { at: file, text } = given;
  if (text === null) return failed(not(...consult(IS_THERE, { ...given, is: "absent" }, [], "never")));
  const isReview = asked !== null || readingsIn(text).length > 0;
  const form = isReview ? await review(file, asked, project, called) : nameIn(file) === CUT_TESTS ? await cutTests(file, text, project) : await walkOfAFile(file, text, project);
  return form.ok ? succeeded({ file, ...form.value }) : form;
}
async function review(file: string, asked: ReviewQuestion | null, { main }: Pick<Checkout, "main">, called: Called): Judging<Form> {
  const given = await reviewGiven(file, asked, { main, branch: null, tests: [], calls: [] }, called);
  return given.ok ? succeeded({ as: given.value.asked.question, count: given.value.page.causes.length }) : given;
}
async function cutTests(file: string, text: string, project: Pick<Checkout, "main">): Judging<Form> {
  const lines = await Promise.all(cutTestsIn(text).map(async ({ log, ...words }): Promise<CutLine> => {
    const line = { ...words, file, failed: null };
    if (log === null) return line;
    const red = known(await readAnyText(pathIn(documentsOf(project), log)));
    const title = (line.is === "cut" ? line.caughtBy : line.test)?.title ?? "";
    return { ...line, failed: { log, shows: red === null ? "no-such-file" : failsUnder(title, red) ? "the-failure" : "no-failure" } };
  }));
  const refused = lines.flatMap((line) => consult(CUTS, line, [], "at-first-refusal"));
  return refused.length > 0 ? failed(not(...refused)) : succeeded({ as: "cut-tests", count: lines.length });
}
/** The commit it names is held against where the main checkout stands, which is on the working branch while a run is open. */
async function walkOfAFile(file: string, text: string, { main }: Pick<Checkout, "main">): Judging<Form> {
  const page = walkIn(text);
  const malformed = consult(HAS_ITS_FORM, { file, page }, [], "never");
  if (malformed.length > 0) return failed(not(...malformed));
  if (page.commit !== null) {
    const at = workingHead({ branch: await toldByGit(COMMANDS.branchAt(main)) ?? "HEAD", commit: await toldByGit(COMMANDS.commitAt(main, { name: "HEAD" })) });
    if (!at.ok) return at;
    const { head } = at.value;
    const commit = await commitCalled(page.commit, { main });
    const between = commit !== null && await isInHistory(commit, { main, head }) ? "no-code" : "another-branch";
    const elsewhere = consult(ON_THE_BRANCH, { of: "walk", file, commit: commit ?? page.commit, head, between, uncommitted: false, passed: null }, [], "never");
    if (elsewhere.length > 0) return failed(not(...elsewhere));
  }
  return succeeded({ as: "walk", count: page.rows.length });
}
export async function check(record: string, asked: ReviewQuestion | null, called: Called): Promise<ToolAnswer> {
  const form = await judged(formOf(record, asked, called));
  return form.ok ? did({ message: "evidence-has-its-form", facts: form.value }) : form.error;
}
