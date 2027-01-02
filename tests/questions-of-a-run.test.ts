// What each open question of a run waits on and what it holds, as the record, the plan, the pages of the reviews and git say it. The
// project is a repository of git's with the run's plan and the pages in it. A case says what the record holds.
import "./preload.ts";
import { beforeAll, expect, test } from "bun:test";
import { readFileSync, unlinkSync } from "node:fs";
import { join } from "node:path";
import { type Digest, digestOf } from "../payload/ts/core/text/digest.ts";
import { waitingReviewOf } from "../payload/ts/domain/report/open-questions.ts";
import type { HeldQuestion } from "../payload/ts/domain/report/types.ts";
import { stateOf } from "../payload/ts/domain/run/state.ts";
import type { RunState } from "../payload/ts/domain/run/types.ts";
import { textOfTask } from "../payload/ts/domain/steps/approvals.ts";
import { TASK_COLUMNS } from "../payload/ts/formats/documents/tasks-table.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import type { RunEntry } from "../payload/ts/formats/records/run-record.ts";
import { sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { failsOnUnread, tried, valueAt } from "../payload/ts/operations/kept.ts";
import { questionsNow } from "../payload/ts/operations/questions.ts";
import { questionsReviewed } from "../payload/ts/operations/reviews.ts";
import { runUnderWay } from "../payload/ts/operations/run-read.ts";
import { planUnderWay } from "../payload/ts/operations/step-facts.ts";
import type { Commit } from "../payload/ts/system/git.ts";
import type { Store } from "../payload/ts/system/store.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf } from "./start/planted.ts";
import { git } from "./support/host.ts";
import { CORE, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { beginRun, committed, planAt, put, repositoryWorld, RUN } from "./support/run-on-disk.ts";
import { ALONE } from "./support/two-runs.ts";

type Entry = RunEntry["entry"];
type Of<Kind extends Entry["kind"]> = Extract<Entry, { readonly kind: Kind }>;
type About = NonNullable<Of<"open-question-asked">["about"]>;
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const [T1, T2] = [idOf("task", "T1"), idOf("task", "T2")];

const one = repositoryWorld();
let store: Store;
let base: Commit = idOf("commit", "0".repeat(40));
let first = base;
/** What T2 says, as an approval given in advance keeps it. */
let saidByT2: Digest;
beforeAll(async () => {
  base = idOf("commit", committed(one.project, { "a.ts": "one\n" }));
  first = idOf("commit", committed(one.project, { "a.ts": "two\n" }));
  const line = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
  const row = (name: string, step: string, kind: string, files: string, on: string): string => line([name, step, kind, "dig", on, "30m", "REQ-1", files, "none"]);
  beginRun(one, at(0), [
    "---", "canonical_sdlc_version: 15", "rigor: double", "scale: epic", "integration-branch: main", "working-branch: main", `base: ${base}`, "---", "", "## Tasks", "", line(TASK_COLUMNS), line(TASK_COLUMNS.map(() => "---")),
    row("T1", "4", "build", "a.ts", "approval:D1"), row("T2", "4", "build", "b.ts", "approval:paint"), row("T3", "6", "review", "record/T3.md", "-"), row("T4", "8", "integrate", "record/T4.md", "T1,T2"), "",
  ].join("\n"));
  store = await storeOf(one);
  const { plan } = await planUnderWay(await runUnderWay(await runWith([]), idOf("session", SESSION), store));
  const t2 = plan.tasks.get(T2);
  if (t2 === undefined) throw new Error("the plan has no T2");
  saidByT2 = textOfTask(t2);
});

async function runWith(entries: readonly Entry[]): Promise<RunState> {
  const begun = await valueAt(runBegun, { run: idOf("run", RUN) }, store, failsOnUnread);
  if (begun === null) throw new Error("no run was begun");
  return stateOf({ run: idOf("run", RUN), begun, replyUses: new Map(), entries: entries.map((entry, i) => ({ core: CORE, session: idOf("session", SESSION), call: null, override: null, at: at(i), entry })) });
}
const open = async (...entries: readonly Entry[]): Promise<readonly HeldQuestion[]> => questionsNow(await runWith(entries), idOf("session", SESSION), store);
const asks = (about: About | null, name = "q1", words = "May it?"): Entry => ({ kind: "open-question-asked", question: idOf("open-question", name), words, about });
const on = ({ wait }: HeldQuestion): string => (wait.waitsOn === "principal" ? "principal" : wait.waitsOn === "entry" ? `entry ${wait.kind}` : `settled by ${wait.settledBy}`);
const back = ({ holds }: HeldQuestion): string => (holds.is === "nothing" ? "nothing" : holds.is === "step" ? `step ${String(holds.step)}` : holds.is === "change" ? `change to ${holds.to}` : [...holds.tasks, ...holds.ends].join(" "));
/** What the first question of the record waits on, and what it holds. */
async function said(...entries: readonly Entry[]): Promise<string> {
  const [question] = await open(...entries);
  return question === undefined ? "none is open" : `${on(question)}; holds ${back(question)}`;
}

// ---- entries of the record

const started = (task: typeof T1): Entry => ({ kind: "task-started", task, worktree: null });
const landed = (task: typeof T1): Entry => ({ kind: "landed", how: "queue", task, commit: first });
const dropped = (task: typeof T1): Entry => ({ kind: "task-dropped", task, reason: "not now", direction: null });
const put1 = (decision: string): Entry => ({ kind: "decision-put", decision: idOf("decision", decision), question: "Which?", options: ["a", "b"], recommended: null, whole: null });
/** One put to hold a task whose own cell does not name it. */
const holding = (...holds: readonly string[]): Entry => ({
  kind: "decision-put", decision: idOf("decision", "D2"), question: "Which?", options: [], recommended: null, whole: { form: "yes-or-no", holds, undoing: "easy", undoingWhy: "it is a word", principle: null, facts: ["none"], why: "it is small", changed: null, yes: "it is painted", no: "it is not", recommends: "yes", grants: [] },
});
const ruled = (decision: string, direction: typeof PROMPT | null): Entry => ({ kind: "decision-ruled", decision: idOf("decision", decision), ruling: "1", settled: null, direction });
const approved = (of: string, early = false, documents: readonly Digest[] = []): Entry => ({ kind: "approval-given", of, documents, commit: null, early, number: null, direction: PROMPT });
const waived = (of: string): Entry => ({ kind: "waiver-given", of, commit: first, reason: "not this year", direction: PROMPT });
/** Writes the page of one reading, and gives its entry. */
function read(name: string, result: string, ...causes: readonly string[]): Of<"review-recorded"> {
  const file = join(one.project, ".bionic/docs/record", name);
  put(file, [`reviewed: ${base.slice(0, 9)}..${first}`, "question: structure", `result: ${result}`, "scope: piece", `causes: ${causes.length}`, ...causes.flatMap((title, i) => [
    `cause: ${i + 1} S2 on ${title}`, `met-by: ${i + 1} whoever pays`, `by-mistake: ${i + 1} no`, `sentence: ${i + 1} A bill is a cent too high.`, `shown: ${i + 1} bun test a`, `refutes: ${i + 1} AC-1.1`, `finding: ${i + 1} a.ts:1 the sum, as ${name} says`,
  ]), ""].join("\n"));
  return { kind: "review-recorded", question: "structure", commit: first, reviewer: null, file, digest: digestOf(new Uint8Array(readFileSync(file))), result };
}
const resolved = ({ digest: review }: Of<"review-recorded">, more: Partial<Of<"cause-resolved">> = {}): Entry => ({ kind: "cause-resolved", review, cause: 1, resolution: "fix", reason: "it is wrong", task: null, direction: null, ...more });
const diagnosed: Entry = { kind: "diagnosis-recorded", question: "structure", missed: "a", cause: "b", belongs: "c", adds: 1, kept: null, decided: "d" };

// ---- what it waits on, and what it holds

const WAIVER: About = { is: "waiver", of: "structure" };
const D1: About = { is: "decision", decision: idOf("decision", "D1") };
const found = (): Of<"review-recorded"> => read("found.md", "flag", "the total is wrong");
const ofCause = ({ digest: review }: Of<"review-recorded">): About => ({ is: "cause", review, cause: 1 });
const CASES: readonly (readonly [string, () => readonly Entry[], string])[] = [
  ["one that says nothing of what it is about", () => [asks(null)], "principal; holds nothing"],
  ["a word on a task", () => [asks({ is: "task", task: T2 })], "principal; holds T2"],
  ["a criterion", () => [asks({ is: "criterion", criterion: "AC-1.1" })], "principal; holds T4"],
  ["what is carried forward", () => [asks({ is: "carried-forward" })], "entry approval-given; holds nothing"],
  ["a delivery", () => [asks({ is: "delivery" })], "entry run-closed; holds nothing"],

  ["a decision", () => [put1("D1"), asks(D1)], "principal; holds T1"],
  ["a decision that was put to hold a task", () => [holding("T2"), asks({ is: "decision", decision: idOf("decision", "D2") })], "principal; holds T2"],
  ["a decision the principal ruled", () => [put1("D1"), asks(D1), ruled("D1", PROMPT)], "settled by decision-ruled; holds T1"],
  ["a decision the orchestrator ruled, for whose answer by the principal a task waits", () => [put1("D1"), asks(D1), ruled("D1", null)], "principal; holds T1"],
  ["the same once no such task is open", () => [put1("D1"), asks(D1), ruled("D1", null), started(T1), landed(T1)], "settled by decision-ruled; holds nothing"],
  ["a decision the orchestrator ruled, for which no task waits", () => [put1("D2"), asks({ is: "decision", decision: idOf("decision", "D2") }), ruled("D2", null)], "settled by decision-ruled; holds nothing"],
  ["a decision that the release and the merge name", () => [put1("D2"), asks({ is: "decision", decision: idOf("decision", "D2") }), asks({ is: "approval", approval: "release", changes: null }, "q2", "Release it, and D2?"), asks({ is: "held-merge" }, "q3", "Merge before D2 is ruled?")], "principal; holds release merge"],
  ["a decision another approval names", () => [put1("D2"), asks({ is: "decision", decision: idOf("decision", "D2") }), asks({ is: "approval", approval: "paint", changes: null }, "q2", "Paint it as D2 says?")], "principal; holds nothing"],
  ["a decision the orchestrator ruled, and whose answer the principal approved", () => [put1("D1"), asks(D1), ruled("D1", null), approved("D1")], "settled by decision-ruled; holds nothing"],
  ["a decision whose number begins another's", () => [put1("D2"), asks({ is: "decision", decision: idOf("decision", "D2") }), asks({ is: "held-merge" }, "q3", "Merge before D21 or AD2 is ruled?")], "principal; holds nothing"],

  ["the approval of a step", () => [asks({ is: "approval", approval: "step1", changes: null })], "principal; holds step 2"],
  ["a change to the approved plan", () => [asks({ is: "approval", approval: "amend", changes: "plan" })], "principal; holds change to plan"],
  ["an approval of its own", () => [asks({ is: "approval", approval: "paint", changes: null })], "principal; holds T2"],
  ["one that was given since", () => [asks({ is: "approval", approval: "paint", changes: null }), approved("paint")], "settled by approval-given; holds nothing"],
  ["one that was given before, to an earlier question", () => [approved("paint"), asks({ is: "approval", approval: "paint", changes: null })], "principal; holds nothing"],
  ["one where another was given since", () => [asks({ is: "approval", approval: "paint", changes: null }), approved("roof")], "principal; holds T2"],
  ["one that was given in advance since, for its task as it is", () => [asks({ is: "approval", approval: "paint", changes: null }), approved("paint", true, [saidByT2])], "settled by approval-given; holds nothing"],
  ["one that was given in advance before, for its task as it is", () => [approved("paint", true, [saidByT2]), asks({ is: "approval", approval: "paint", changes: null })], "settled by approval-given; holds nothing"],
  ["one that was given in advance, for its task as it was", () => [asks({ is: "approval", approval: "paint", changes: null }), approved("paint", true, [digestOf(new Uint8Array([1]))])], "principal; holds T2"],
  ["one whose task was dropped", () => [asks({ is: "approval", approval: "paint", changes: null }), started(T2), dropped(T2)], "settled by task-dropped; holds nothing"],

  ["a limit", () => [asks({ is: "limit", task: T1 })], "principal; holds nothing"],
  ["a limit of a task that landed", () => [asks({ is: "limit", task: T1 }), started(T1), landed(T1)], "settled by landed; holds nothing"],

  ["a cause nobody decided", () => { const by = found(); return [by, asks(ofCause(by))]; }, "principal; holds T4"],
  ["a cause that is to be fixed and has no task", () => { const by = found(); return [by, resolved(by), asks(ofCause(by))]; }, "principal; holds T4"],
  ["a cause with a task to fix it", () => { const by = found(); return [by, resolved(by, { task: T1 }), asks(ofCause(by))]; }, "settled by cause-resolved; holds T4"],
  ["a cause whose task was dropped", () => { const by = found(); return [by, resolved(by, { task: T1 }), started(T1), dropped(T1), asks(ofCause(by))]; }, "principal; holds T4"],
  ["a cause another task mends too", () => { const by = found(); return [by, resolved(by), { kind: "cause-linked", review: by.digest, cause: 1, task: T2 }, asks(ofCause(by))]; }, "settled by cause-linked; holds T4"],
  ["a cause beside one that is settled", () => { const by = read("two.md", "flag", "the tax is wrong", "the sum is wrong"); return [by, resolved(by, { cause: 2, task: T1 }), { kind: "cause-linked", review: by.digest, cause: 2, task: T2 }, asks(ofCause(by))]; }, "principal; holds T4"],
  ["a cause with its like on another page that is settled", () => { const [other, by] = [found(), read("like.md", "flag", "the tax is wrong")]; return [by, other, resolved(other, { task: T1 }), { kind: "cause-linked", review: other.digest, cause: 1, task: T2 }, asks(ofCause(by))]; }, "principal; holds T4"],
  ["a cause whose fix landed, though a later page says it again", () => { const [first1, by] = [found(), read("later.md", "flag", "the total is wrong")]; return [first1, { kind: "cause-linked", review: first1.digest, cause: 1, task: T1 }, started(T1), landed(T1), by, asks(ofCause(first1))]; }, "settled by cause-linked; holds T4"],
  ["a cause whose criteria were waived", () => { const by = found(); return [by, resolved(by), waived("AC-1.1"), asks(ofCause(by))]; }, "settled by waiver-given; holds T4"],
  ["a cause that is put off", () => { const by = found(); return [by, resolved(by, { resolution: "defer" }), asks(ofCause(by))]; }, "entry approval-given; holds T4"],
  ["a cause that is put off, and that a later reading says no more", () => { const by = found(); return [by, resolved(by, { resolution: "defer" }), read("later.md", "pass"), asks(ofCause(by))]; }, "entry approval-given; holds T4"],
  ["a cause that is none, and that a later reading says no more", () => { const by = found(); return [by, resolved(by, { resolution: "refute" }), read("later.md", "pass"), asks(ofCause(by))]; }, "settled by cause-resolved; holds T4"],
  ["a cause that a page answered which was added to since", () => { const by = found(); return [by, resolved(by, { resolution: "refute" }), read("found.md", "flag", "the total is wrong", "the tax is wrong"), asks(ofCause(by))]; }, "settled by cause-resolved; holds T4"],
  ["a cause nobody decided, where a later page says it again and that one is none", () => { const [by, later] = [found(), read("later.md", "flag", "the total is wrong")]; return [by, later, resolved(later, { resolution: "refute" }), asks(ofCause(by))]; }, "principal; holds T4"],
  ["a cause nobody decided, beside one that is none, where a later page says it again", () => { const [by, later] = [read("two.md", "flag", "the total is wrong", "the sum is wrong"), read("later.md", "flag", "the total is wrong")]; return [by, resolved(by, { cause: 2, resolution: "refute" }), later, asks(ofCause(by))]; }, "principal; holds T4"],
  ["a cause that is none", () => { const by = found(); return [by, resolved(by, { resolution: "refute" }), asks(ofCause(by))]; }, "settled by cause-resolved; holds T4"],
  ["a cause whose review was waived", () => { const by = found(); return [by, resolved(by), waived("structure"), asks(ofCause(by))]; }, "settled by waiver-given; holds T4"],
  ["a cause of a page nobody recorded", () => [asks({ is: "cause", review: digestOf(new Uint8Array([1])), cause: 1 })], "principal; holds T4"],

  ["a waiver of a review nobody read", () => [asks(WAIVER)], "entry review-recorded; holds T4"],
  ["a waiver where a cause is to be decided", () => [found(), asks(WAIVER)], "entry cause-resolved; holds T4"],
  ["a waiver where a fix has no task", () => { const by = found(); return [by, resolved(by), asks(WAIVER)]; }, "entry plan-changed; holds T4"],
  ["a waiver where a fix is made", () => { const by = found(); return [by, resolved(by, { task: T1 }), started(T1), asks(WAIVER)]; }, "entry landed; holds T4"],
  ["a waiver where a fix has landed", () => { const by = found(); return [by, resolved(by, { task: T1 }), started(T1), landed(T1), asks(WAIVER)]; }, "entry review-recorded; holds T4"],
  ["a waiver of a review that failed and names no cause", () => [read("none.md", "fail"), asks(WAIVER)], "principal; holds T4"],
  ["a waiver of a review that passed and says a cause", () => [read("passed.md", "pass", "the tax is wrong"), asks(WAIVER)], "entry review-recorded; holds T4"],
  ["a waiver of a criterion that the reading refutes", () => [found(), asks({ is: "waiver", of: "AC-1.1" })], "entry cause-resolved; holds T4"],
  ["a waiver of a criterion no reading speaks of", () => [found(), asks({ is: "waiver", of: "AC-9.9" })], "principal; holds T4"],

  ["a held merge with no waiver open", () => [asks({ is: "held-merge" })], "principal; holds T4"],
  ["a held merge whose waiver waits for work", () => [asks({ is: "held-merge" }), asks(WAIVER, "q2")], "entry review-recorded; holds T4"],
  ["a held merge with a waiver that waits for the principal", () => [asks({ is: "held-merge" }), asks(WAIVER, "q2"), asks({ is: "waiver", of: "full-test-run" }, "q3")], "principal; holds T4"],
];
for (const [name, entries, holds] of CASES) test(`${name}: ${holds}`, async () => expect(await said(...entries())).toBe(holds));

test("the passes of the reviews are spent once a question failed again after its last diagnosis, and no more once it is waived or given another", async () => {
  const [one1, again] = [found(), read("again.md", "flag", "the tax is wrong")];
  const failedTwice = [one1, resolved(one1), again, resolved(again)];
  // Each diagnosis is of a failure before the last one, so the last has none.
  const spent = [...failedTwice.slice(0, 2), diagnosed, diagnosed, diagnosed, ...failedTwice.slice(2), asks({ is: "review-passes" }), asks(WAIVER, "q2")];
  expect((await open(...spent)).map(on)).toEqual(["principal", "principal"]);
  const inside = [...spent.slice(0, 3), ...failedTwice.slice(2), asks({ is: "review-passes" }), asks(WAIVER, "q2")];
  expect((await open(...inside)).map(on)).toEqual(["settled by review-recorded", "entry diagnosis-recorded"]);
  const ofAnother = { ...diagnosed, question: "evidence" };
  expect((await open(...spent.slice(0, 2), ofAnother, ofAnother, ofAnother, ...spent.slice(5))).map(on)).toEqual(["settled by review-recorded", "entry diagnosis-recorded"]);
  expect((await open(...spent, waived("structure"))).map(on)[0]).toBe("settled by review-recorded");
  expect((await open({ kind: "allowance-raised", allowance: "review-passes", to: 1, adds: null, direction: PROMPT }, ...spent)).map(on)[0]).toBe("settled by review-recorded");
});

test("only one that holds something and waits for the principal keeps the run from going on, and they come in the order they were asked", async () => {
  const all = await open(asks({ is: "task", task: T2 }, "late"), asks({ is: "delivery" }, "early"), asks(null, "other"), asks({ is: "approval", approval: "step1", changes: null }, "step"));
  expect(all.map(({ wait, blocks }) => [String(wait.question.question), blocks])).toEqual([["late", true], ["early", false], ["other", false], ["step", true]]);
  expect(await open()).toEqual([]);
});

test("where the plan is gone it is not known what a question waits on or holds, and none is given as one that holds nothing", async () => {
  const run = await runWith([asks({ is: "decision", decision: idOf("decision", "D1") })]);
  const gone = repositoryWorld();
  beginRun(gone, at(0), "");
  unlinkSync(planAt(gone));
  const ofThat = await storeOf(gone);
  expect((await questionsNow(run, idOf("session", SESSION), store)).map(back)).toEqual(["T1"]);
  expect(await tried(questionsNow(run, idOf("session", SESSION), ofThat))).toEqual({ ok: false, error: `the plan of the run ${RUN} was taken away while it was read` });
});

test("where git cannot be asked each question is told as before, with the task it holds, for none rests on whether a full test run goes on", async () => {
  const asked = [asks({ is: "decision", decision: idOf("decision", "D1") }), asks(null, "other")];
  const before = await open(...asked);
  expect(before.map(back)).toEqual(["T1", "nothing"]);
  git(one.project, "config", "filter.one.clean", "cat");
  const then = await tried(open(...asked));
  git(one.project, "config", "--unset", "filter.one.clean");
  expect(then).toEqual({ ok: true, value: before });
});

test("where the record of the session that directs the run is damaged, another session is told each question as before", async () => {
  const asked = [{ kind: "orchestrator-named", session: idOf("session", ALONE), direction: PROMPT } as const, asks({ is: "decision", decision: idOf("decision", "D1") }), asks(null, "other")];
  keepLines(one, [lineOf(at(1), { kind: "turn-started", turn: 1 }, ALONE)], ALONE);
  const before = await open(...asked);
  expect(before.map(back)).toEqual(["T1", "nothing"]);
  put(keptAt(one, sessionRecord.place, { session: ALONE }), "\n{ damaged\n\n{ more\n");
  const then = await tried(open(...asked));
  unlinkSync(keptAt(one, sessionRecord.place, { session: ALONE }));
  expect(then).toEqual({ ok: true, value: before });
});

// ---- the next reading of a review

test("a review waits for the ruling that holds its next reading, and for none that holds other work, and without full test runs a landed fix waits for the principal", async () => {
  const by = found();
  const run = await runWith([by, resolved(by, { task: T1 }), started(T1), landed(T1)]);
  const { plan } = await planUnderWay(await runUnderWay(run, idOf("session", SESSION), store));
  const [reviewed] = (await questionsReviewed({ run, plan, main: one.project, branch: { base, since: [{ commit: first, changes: "code" }] }, tests: [] })).filter(({ question }) => question === "structure");
  if (reviewed === undefined) throw new Error("the plan has no such review");
  const holding = (task: string) => [{ task: idOf("task", task), place: 1, waits: [{ for: "decision", decision: idOf("decision", "D7") }] }] as const;
  expect([holding("T3"), holding("T4"), []].map((order) => waitingReviewOf(reviewed, { run, plan, order }).heldBy)).toEqual([idOf("decision", "D7"), null, null]);
  const without = { ...plan, header: { ...plan.header, fullTestRuns: { when: "never" } as const } };
  expect([plan, without].map((of) => waitingReviewOf(reviewed, { run, plan: of, order: [] }).fullTestRuns)).toEqual([true, false]);
});
