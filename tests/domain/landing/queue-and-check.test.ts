// What a task must show before it lands: which tasks of a run wait and in what order, what was found of the worktree, the record and the
// change of each, the landing check with what its evidence must say, and the tasks whose work is a record. For each rule what it speaks on
// and what it lets pass.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { commandsOf, readOf } from "../../../payload/ts/core/command-words.ts";
import { maskCommand } from "../../../payload/ts/core/mask.ts";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import type { NamedTest } from "../../../payload/ts/domain/evidence/criterion.ts";
import type { CutLine } from "../../../payload/ts/domain/evidence/rules.ts";
import { type MadeTestRun, shownFailure, testRunsOf } from "../../../payload/ts/domain/evidence/test-runs.ts";
import {
  branchToLandOntoIsThere, changeIsNotOfWhatStandsAlready, criterionKeepsItsTest, cutTestHasItsLine, cutTestHoldsInTheChange, cutTestsOf, documentsOfAChange, landingOverAnObjectionGetsItsEntry,
  commitWasAskedAbout, noCommitOverAnUnadmittedOne, noLandingOfUnadmittedCommit, noLandingOfUncommittedWork, noLandingOfNothing, noLandingOntoProtectedBranch, noLandingFromNoBranch, changeRules, objectionIsToldOnceItLanded, workingBranchHasOneCheckout,
} from "../../../payload/ts/domain/landing/change.ts";
import { checkRules, releaseCheckIsTakenFromTheWorkingBranch,commandOfALandingCheck, landingCheckPassed, noLandingCheckUnderAHalt, stateOfALanding } from "../../../payload/ts/domain/landing/check.ts";
import { landingQueueOf, landingWaitsItsTurn, noWithdrawalOfLandedTask, noWithdrawalOfTaskNotQueued, queueRules } from "../../../payload/ts/domain/landing/queue.ts";
import {
  integrationTaskWaitsForTheReviews, recordTaskHasNoWorktree, recordTaskRules, reviewTaskCoversTheHead, reviewTaskHasItsReview, taskNamesItsOneRecord, testTaskWaitsForAFullTestRun, walkTaskHasItsWalk,
} from "../../../payload/ts/domain/landing/record-tasks.ts";
import { taskRecordIn } from "../../../payload/ts/domain/landing/task-record.ts";
import {
  fixNamesItsClass, goalHasItsResult, landingNamesATaskOfThePlan, noLandingIntoAnotherRun, noLandingOfIntegrationTask, noLandingOfTaskNotAtWork, noLandingOnInvalidPlan, noLandingPastTheReviewedHead,
  noLandingUnderUnreadInstructions, noLandingWithOpenPlaces, taskRules,
} from "../../../payload/ts/domain/landing/task-rules.ts";
import type { QueuedTask } from "../../../payload/ts/domain/landing/types.ts";
import { stateOf } from "../../../payload/ts/domain/run/state.ts";
import type { RunState } from "../../../payload/ts/domain/run/types.ts";
import { toldByAnother, unreadInstructions } from "../../../payload/ts/domain/steps/instructions.ts";
import type { RunEntry } from "../../../payload/ts/formats/records/run-record.ts";
import type { SessionEntry } from "../../../payload/ts/formats/records/session-record.ts";
import type { TestRunEntry } from "../../../payload/ts/formats/records/test-runs.ts";
import { wordings } from "../../../payload/ts/messages/rules/landing.ts";
import { idOf } from "../../formats/samples.ts";
import { at, ruleCases } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

const A = idOf("commit", "a".repeat(40));
const B = idOf("commit", "b".repeat(40));
const C = idOf("commit", "c".repeat(40));
const MERGED = idOf("commit", "d".repeat(64));
const OWN = idOf("session", "session-own");
const T1 = idOf("task", "T1");
const T2 = idOf("task", "T2");
const T3 = idOf("task", "T3");
const PAYMENTS = idOf("run", "payments");
const REFUNDS = idOf("run", "refunds");
const ADA = idOf("agent", "agent-ada");
const BOB = idOf("agent", "agent-bob");

// ---- the runs these cases are of, each read from its own record

type Said = RunEntry["entry"];
const entryHead = { core: { pid: 1, startedAt: at(0) }, session: OWN, call: null, override: null };
const runOf = (run: typeof PAYMENTS, ...said: readonly Said[]): RunState =>
  stateOf({
    run, replyUses: new Map(), entries: said.map((entry, index) => ({ ...entryHead, at: at(index + 1), entry })),
    begun: { at: at(0), core: entryHead.core, session: OWN, bionic: "3.0.0", plan: "/shop/plan.md", project: "/shop", recordFolder: "/shop/record", beginsAgain: false },
  });
const started = (task: typeof T1, worktree: string | null = `tree-${task}`): Said => ({ kind: "task-started", task, worktree: worktree === null ? null : idOf("worktree", worktree) });
const ready = (task: typeof T1, commit = A): Said => ({ kind: "task-ready", task, commit });
const prepared = (task: typeof T1, commit = MERGED, base = B): Said => ({ kind: "landing-prepared", task, commit, base, how: "queue" });
const landed = (task: typeof T1): Said => ({ kind: "landed", task, commit: MERGED, how: "queue" });
const returned = (task: typeof T1): Said => ({ kind: "landing-returned", task, reason: "its landing check failed", direction: null });
const queued = (run: RunState): readonly string[] => landingQueueOf(run).map(({ task }) => task);

// ---- the queue

describe("the landing queue", () => {
  test("holds the tasks that wait to land, in the order each was first said ready, with the worktree its work is in", () => {
    const run = runOf(PAYMENTS, started(T1), started(T2), started(T3), ready(T3), ready(T1));
    expect(queued(run)).toEqual(["T3", "T1"]);
    expect(landingQueueOf(run)[0]?.worktree).toBe(idOf("worktree", "tree-T3"));
  });
  test("keeps the place of a task that is said ready again while it waits, with its new commit", () => {
    const run = runOf(PAYMENTS, started(T1), started(T2), ready(T1), ready(T2), ready(T1, B));
    expect(queued(run)).toEqual(["T1", "T2"]);
    expect(landingQueueOf(run)[0]?.ready.commit).toBe(B);
  });
  test("gives a task that came back a new place at the end", () => {
    expect(queued(runOf(PAYMENTS, started(T1), started(T2), ready(T1), ready(T2), returned(T1), ready(T1)))).toEqual(["T2", "T1"]);
  });
  for (const [what, entry] of [["landed", landed(T1)], ["came back", returned(T1)], ["was dropped", { kind: "task-dropped", task: T1, reason: "not needed", direction: null } satisfies Said]] as const) {
    test(`no longer holds a task that ${what}`, () => {
      const before = [started(T1), started(T2), ready(T1), ready(T2)];
      expect(queued(runOf(PAYMENTS, ...before))).toEqual(["T1", "T2"]);
      expect(queued(runOf(PAYMENTS, ...before, entry))).toEqual(["T2"]);
    });
  }
  test("holds no task that has no worktree, since there is nothing to merge", () => {
    expect(queued(runOf(PAYMENTS, started(T1, null), ready(T1), started(T2), ready(T2)))).toEqual(["T2"]);
  });
  test("is one for each run: a task that waits in one run is in no other run's queue, though both have a task of that name", () => {
    const payments = runOf(PAYMENTS, started(T1), started(T2), ready(T1));
    const refunds = runOf(REFUNDS, started(T1), started(T2), ready(T2));
    expect(queued(payments)).toEqual(["T1"]);
    expect(queued(refunds)).toEqual(["T2"]);
  });
});

const waiting = landingQueueOf(runOf(PAYMENTS, started(T1), started(T2), started(T3), ready(T1), ready(T2)));

rule(landingWaitsItsTurn, wordings["landing-waits-its-turn"],
  [["the task behind another that waits to land", { queue: waiting, task: T2 }, { task: "T2", behind: ["T1"] }, ["T2", "T1", "bionic"]]],
  [["the first task that waits", { queue: waiting, task: T1 }], ["a task that does not wait", { queue: waiting, task: T3 }]]);
rule(noWithdrawalOfLandedTask, wordings["no-withdrawal-of-landed-task"],
  [["a task whose work is in the branch already", { task: T1, is: "landed" }, { task: "T1" }, ["T1", "landed"]]],
  [["a task that waits", { task: T1, is: "ready" }], ["a task at work", { task: T1, is: "working" }]]);
rule(noWithdrawalOfTaskNotQueued, wordings["no-withdrawal-of-task-not-queued"],
  [
    ["a task that does not wait to land", { queue: waiting, task: T3, is: "working" }, { task: "T3", queue: ["T1", "T2"] }, ["T3", "T1, T2"]],
    ["any task where none waits", { queue: [], task: T1, is: "pending" }, { task: "T1", queue: [] }, ["T1", "No task"]],
  ],
  [["a task that waits", { queue: waiting, task: T2, is: "ready" }], ["a landed task, of which another rule speaks", { queue: [], task: T1, is: "landed" }]]);

// ---- the task that is to land

rule(landingNamesATaskOfThePlan, wordings["landing-names-a-task-of-the-plan"],
  [
    ["a task the plan does not have", { named: "T9", plan: { tasks: new Set([T1, T2]) } }, { named: "T9", tasks: ["T1", "T2"] }, ["T9", "T1, T2"]],
    ["a call that names none from a worktree of no task", { named: null, plan: { tasks: new Set([T1]) } }, { named: "", tasks: ["T1"] }, ["no task", "T1"]],
  ],
  [["a task of the plan", { named: "T1", plan: { tasks: new Set([T1]) } }]]);

const AT_WORK = { task: T1, leaves: "commits" } as const;
rule(noLandingOfTaskNotAtWork, wordings["no-landing-of-task-not-at-work"],
  [
    ["a task no agent was started for", { ...AT_WORK, is: "pending" }, { task: "T1", is: "pending" }, ["T1", "no agent was started"]],
    ["a task that was dropped", { ...AT_WORK, is: "dropped" }, { task: "T1", is: "dropped" }, ["T1", "dropped"]],
    ["a task that landed", { ...AT_WORK, is: "landed" }, { task: "T1", is: "landed" }, ["T1", "landed already"]],
    ["a dropped task whose work is a record", { task: T1, leaves: "record", is: "dropped" }, { task: "T1", is: "dropped" }, ["T1"]],
    ["a landed task whose work is a record", { task: T1, leaves: "record", is: "landed" }, { task: "T1", is: "landed" }, ["T1"]],
  ],
  [
    ["a task at work", { ...AT_WORK, is: "working" }],
    ["a task that waits already, whose agent made another commit", { ...AT_WORK, is: "ready" }],
    ["a task that came back", { ...AT_WORK, is: "returned" }],
    ["a task whose work is a record and for which the orchestrator started nobody", { task: T1, leaves: "record", is: "pending" }],
  ]);
rule(noLandingIntoAnotherRun, wordings["no-landing-into-another-run"],
  [["the worktree of another run", { worktree: "/p/.worktrees/a", madeFor: REFUNDS, run: PAYMENTS }, { worktree: "/p/.worktrees/a", madeFor: "refunds", run: "payments" }, ["/p/.worktrees/a", "refunds", "payments"]]],
  [["a worktree of the run", { worktree: "/p/.worktrees/a", madeFor: PAYMENTS, run: PAYMENTS }]]);

for (const step of [8, 9] as const) {
  rule(noLandingOfIntegrationTask, wordings["no-landing-of-integration-task"],
    [[`a worktree of the integration task at step ${step}`, { task: T1, kind: "integrate", step }, { task: "T1" }, ["T1", "record"]]],
    [["it before the work was reviewed", { task: T1, kind: "integrate", step: 7 }], ["any other task", { task: T1, kind: "build", step }]]);
  rule(noLandingPastTheReviewedHead, wordings["no-landing-past-the-reviewed-head"],
    [
      [`a task at step ${step}`, { task: T1, kind: "build", step, answersAFailedReview: false, isMerged: false }, { task: "T1", step }, ["T1", String(step)]],
      [`a correction at step ${step} before the merge`, { task: T1, kind: "correction", step, answersAFailedReview: false, isMerged: false }, { task: "T1", step }, ["T1"]],
      [`another task at step ${step} after the merge`, { task: T1, kind: "build", step, answersAFailedReview: false, isMerged: true }, { task: "T1", step }, ["T1"]],
    ],
    [
      ["a task before that step", { task: T1, kind: "build", step: 7, answersAFailedReview: false, isMerged: false }],
      ["the fix of what a failed review found", { task: T1, kind: "build", step, answersAFailedReview: true, isMerged: false }],
      ["a correction after the release was merged", { task: T1, kind: "correction", step, answersAFailedReview: false, isMerged: true }],
      ["the integration task, of which another rule speaks", { task: T1, kind: "integrate", step, answersAFailedReview: false, isMerged: false }],
    ]);
}

const instruct = (name: string, task: typeof T1 | null, words = `do ${name}`, agent: typeof ADA | null = null): Said => ({ kind: "instruction-given", instruction: idOf("instruction", name), words, task, agent, own: null, direction: null });
const show = (name: string, agent: typeof ADA): Said => ({ kind: "instruction-shown", instruction: idOf("instruction", name), agent });
const instructed = runOf(PAYMENTS, instruct("i1", T1), instruct("i2", T2), instruct("i3", null), instruct("i4", T1), show("i4", ADA), show("i1", BOB));
describe("the instructions an agent has not read", () => {
  test("are those for its task and for everybody that were not shown to it, in their order", () => {
    expect(unreadInstructions(instructed.instructions, T1, ADA).map(({ instruction }) => String(instruction))).toEqual(["i1", "i3"]);
  });
  test("are all of them for an agent that was shown none", () => {
    expect(unreadInstructions(instructed.instructions, T2, BOB).map(({ instruction }) => String(instruction))).toEqual(["i2", "i3"]);
  });
  test("hold one that is for this agent alone, and none that is for another", () => {
    const run = runOf(PAYMENTS, instruct("i1", null, "one", ADA), instruct("i2", null, "two", BOB));
    expect([ADA, BOB].map((agent) => unreadInstructions(run.instructions, null, agent).map(({ instruction }) => String(instruction)))).toEqual([["i1"], ["i2"]]);
  });
  test("hold one whose work is done and that still binds, and none that was taken back", () => {
    const run = runOf(PAYMENTS, instruct("i1", T1), instruct("i2", T1), { kind: "instruction-ended", instruction: idOf("instruction", "i1"), how: "withdrawn", home: null, direction: null }, { kind: "instruction-ended", instruction: idOf("instruction", "i2"), how: "settled", home: null, direction: null });
    expect(unreadInstructions(run.instructions, T1, ADA).map(({ instruction }) => String(instruction))).toEqual(["i2"]);
  });
});
describe("the instructions another call tells an agent", () => {
  const by = (call: string | null, name: string, agent = ADA): RunEntry => ({ ...entryHead, at: at(1), entry: show(name, agent), call: call === null ? null : idOf("tool-call", call) });
  const told = (...entries: readonly RunEntry[]) => [...toldByAnother(entries, { agent: ADA, call: idOf("tool-call", "own") })].map(String);
  test("are those the first entry of which is not of the call", () => {
    expect(told(by("other", "i1"), by("own", "i1"), by("own", "i2"), by("other", "i2"), by(null, "i3"), by("own", "i3"))).toEqual(["i1", "i3"]);
  });
  test("hold none that was shown to another agent, or that nobody was shown", () => {
    expect(told(by("other", "i1", BOB), by("own", "i1"), { ...entryHead, at: at(1), entry: instruct("i2", null) })).toEqual([]);
  });
});
rule(noLandingUnderUnreadInstructions, wordings["no-landing-under-unread-instructions"],
  [["a landing by an agent that was not shown an instruction", { task: T1, agent: ADA, instructions: instructed.instructions }, { task: "T1", instructions: ["i1: do i1", "i3: do i3"] }, ["T1", "i1: do i1", "i3: do i3"]]],
  [
    ["a landing by an agent that was shown each of them", { task: T1, agent: ADA, instructions: runOf(PAYMENTS, instruct("i1", T1), show("i1", ADA)).instructions }],
    ["a task with no agent, which is the orchestrator's own", { task: T1, agent: null, instructions: instructed.instructions }],
  ]);

// ---- what the task's record says

const RECORD = "/p/.bionic/docs/record/payments/T1.md";
describe("the record of a task", () => {
  const openOf = (text: string): readonly string[] => taskRecordIn(text).open;
  test("lists each place left open, with the lines an item goes on in", () => {
    expect(openOf("# T1\n\n## Open\n\n- the first\n  goes on\n- fixed: the second\n\n## Else\n- not one\n")).toEqual(["the first goes on", "fixed: the second"]);
  });
  test("ends an item at an empty line and at a line that is neither an item nor further in", () => {
    expect(openOf("## Open\n- one\n\n  not of it\n- two\nbeside it\n  nor this\n")).toEqual(["one", "two"]);
  });
  test("takes a mark with nothing after it for no item, with what stands under it", () => {
    expect(openOf("## Open\n- one\n- \n  not of one\n- two\n")).toEqual(["one", "two"]);
  });
  test("reads every section of that name, and no heading of another level or name", () => {
    expect(openOf("## Open  \n- one\n### Open\n- two\n## Opened\n- three\n## Open\n- four\n")).toEqual(["one", "two", "four"]);
  });
  test("says none where there is no such section, or only words that are no item", () => {
    expect(openOf("# T1\n- one\n")).toEqual([]);
    expect(openOf("## Open\n\nNone.\n")).toEqual([]);
  });
  test("has the lines of a fix only where they begin the line and say something", () => {
    expect(taskRecordIn("class: a path with a blank\nplanted: one — the test\n").hasLines).toEqual(["class", "planted"]);
    expect(taskRecordIn("class:\nplanted: \t\n class: in\nit says planted: x\n").hasLines).toEqual([]);
  });
  for (const [line, result] of [
    ["verdict: reached", "reached"], ["Verdict:\tPASS", "reached"], ["result: met", "reached"],
    ["verdict: missed", "missed"], ["result: fail", "missed"], ["RESULT: not met", "missed"],
    ["verdict: perhaps", null], ["  verdict: reached", null], ["the verdict: reached", null],
  ] as const) {
    test(`has ${result ?? "no"} result by the line ${JSON.stringify(line)}`, () => expect(taskRecordIn(`# goal\n${line}\n`).result).toBe(result));
  }
  test("has the result of its first such line", () => expect(taskRecordIn("verdict: missed\nverdict: reached\n").result).toBe("missed"));
});

const KNOWN = ["i1", "i3"];
const openPlaces = (...open: readonly string[]) => ({ task: T1, record: RECORD, open, instructions: KNOWN });
rule(noLandingWithOpenPlaces, wordings["no-landing-with-open-places"],
  [
    ["a place nobody answered", openPlaces("the name is not settled"), { task: "T1", record: RECORD, open: ["the name is not settled"], unknown: [] }, ["T1", RECORD, "the name is not settled", "fixed:"]],
    ["each of several", openPlaces("one", "fixed: two", "three"), { task: "T1", record: RECORD, open: ["one", "three"], unknown: [] }, ["one", "three"]],
    ["one answered by an instruction the run does not hold", openPlaces("ruled i2: as it was"), { task: "T1", record: RECORD, open: ["ruled i2: as it was"], unknown: ["i2"] }, ["i2", "no instruction"]],
    ["one with the word fixed and no colon", openPlaces("fixed in the next commit"), { task: "T1", record: RECORD, open: ["fixed in the next commit"], unknown: [] }, ["fixed in the next commit"]],
    ["one that says it is ruled and by nothing", openPlaces("ruled : yes"), { task: "T1", record: RECORD, open: ["ruled : yes"], unknown: [] }, ["ruled : yes"]],
  ],
  [["a record with no open place", openPlaces()], ["places that are fixed or answered", openPlaces("fixed: one", "ruled i3: as it was")]]);
rule(fixNamesItsClass, wordings["fix-names-its-class"],
  [
    ["a fix that names neither", { task: T1, record: RECORD, answersAFinding: true, hasLines: [] }, { task: "T1", record: RECORD, missing: ["class", "planted"] }, ["T1", RECORD, "class:", "planted:"]],
    ["a fix with no planted case", { task: T1, record: RECORD, answersAFinding: true, hasLines: ["class"] }, { task: "T1", record: RECORD, missing: ["planted"] }, ["planted:"]],
    ["a fix with no class", { task: T1, record: RECORD, answersAFinding: true, hasLines: ["planted"] }, { task: "T1", record: RECORD, missing: ["class"] }, ["class:"]],
  ],
  [["a fix that names both", { task: T1, record: RECORD, answersAFinding: true, hasLines: ["planted", "class"] }], ["a task that answers no finding", { task: T1, record: RECORD, answersAFinding: false, hasLines: [] }]]);
rule(goalHasItsResult, wordings["goal-has-its-result"],
  [["the record a goal is read from, with no result", { task: T1, goal: "fast", record: RECORD, result: null }, { task: "T1", goal: "fast", record: RECORD }, ["fast", RECORD, "verdict: reached", "verdict: missed"]]],
  [["a goal that was reached", { task: T1, goal: "fast", record: RECORD, result: "reached" }], ["a goal that was missed, which is a result", { task: T1, goal: "fast", record: RECORD, result: "missed" }]]);
rule(noLandingOnInvalidPlan, wordings["no-landing-on-invalid-plan"],
  [["a landing while a rule of the plan refuses it", { task: T1, plan: "/p/plan.md", broken: ["task-has-a-step"] }, { task: "T1", plan: "/p/plan.md", broken: ["task-has-a-step"] }, ["T1", "/p/plan.md", "task-has-a-step"]]],
  [["a landing on a plan no rule refuses", { task: T1, plan: "/p/plan.md", broken: [] }]]);

// ---- the branch, the worktree and the change

rule(branchToLandOntoIsThere, wordings["branch-to-land-onto-is-there"],
  [
    ["a plan that names no working branch", { task: T1, branch: null, commit: null }, { task: "T1", branch: "" }, ["T1", "names no working branch"]],
    ["a working branch with no commit", { task: T1, branch: "work", commit: null }, { task: "T1", branch: "work" }, ["T1", "work"]],
  ],
  [["a branch that is there", { task: T1, branch: "work", commit: A }]]);
rule(workingBranchHasOneCheckout, wordings["working-branch-has-one-checkout"],
  [
    ["a branch checked out twice", { branch: "work", checkouts: ["/p", "/p/.worktrees/b"] }, { branch: "work", checkouts: ["/p", "/p/.worktrees/b"] }, ["work", "/p, /p/.worktrees/b"]],
    ["checkouts that could not be read", { branch: "work", checkouts: null }, { branch: "work", checkouts: [] }, ["work", "could not"]],
  ],
  [["a branch checked out once", { branch: "work", checkouts: ["/p"] }], ["a branch that is checked out nowhere", { branch: "work", checkouts: [] }]]);
rule(noLandingOntoProtectedBranch, wordings["no-landing-onto-protected-branch"],
  [
    ["a protected branch", { branch: "main", isProtected: true }, { branch: "main", isKnown: true }, ["main", "protected"]],
    ["a branch of which nobody can say", { branch: "work", isProtected: null }, { branch: "work", isKnown: false }, ["work", "not known"]],
  ],
  [["any other branch", { branch: "work", isProtected: false }]]);
rule(noLandingFromNoBranch, wordings["no-landing-from-no-branch"],
  [["a worktree at a bare commit", { worktree: "/p/.worktrees/a", branch: null }, { worktree: "/p/.worktrees/a" }, ["/p/.worktrees/a", "branch"]]],
  [["a worktree on its branch", { worktree: "/p/.worktrees/a", branch: "wt/a" }]]);
rule(noLandingOfUncommittedWork, wordings["no-landing-of-uncommitted-work"],
  [["a change in no commit", { worktree: "/p/.worktrees/a", changed: ["src/a.ts", "b.ts"] }, { worktree: "/p/.worktrees/a", changed: ["src/a.ts", "b.ts"] }, ["/p/.worktrees/a", "src/a.ts, b.ts"]]],
  [["a clean worktree", { worktree: "/p/.worktrees/a", changed: [] }]]);
rule(noLandingOfNothing, wordings["no-landing-of-nothing"],
  [
    ["a branch with no commit of its own", { branch: "wt/a", onto: "work", commits: 0 }, { branch: "wt/a", onto: "work", isKnown: true }, ["wt/a", "work", "no commit"]],
    ["a branch whose commits could not be counted", { branch: "wt/a", onto: "work", commits: null }, { branch: "wt/a", onto: "work", isKnown: false }, ["wt/a", "could not"]],
  ],
  [["a branch with one commit", { branch: "wt/a", onto: "work", commits: 1 }]]);
rule(noLandingOfUnadmittedCommit, wordings["no-landing-of-unadmitted-commit"],
  [["a commit no rule was asked about", { task: T1, unadmitted: [A, B] }, { task: "T1", commits: [A, B] }, ["T1", A, B]]],
  [["a change each commit of which was let through", { task: T1, unadmitted: [] }]]);
rule(noCommitOverAnUnadmittedOne, wordings["no-commit-over-an-unadmitted-one"],
  [["a commit over two no rule was asked about", { unadmitted: [A, B] }, { commits: [A, B] }, [A, B, "by hand"]]],
  [["a commit over none", { unadmitted: [] }]]);
test("a commit was asked about where its own call was let through with one, and not where another call was or this one with something else", () => {
  tried.add(commitWasAskedAbout.name);
  const [own, other] = [idOf("tool-call", "toolu_1"), idOf("tool-call", "toolu_2")];
  const through = (call: typeof own | null, action: string): SessionEntry => ({ at: at(1), core: { pid: 1, startedAt: at(0) }, session: OWN, call, override: null, entry: { kind: "action-let-through", action, object: maskCommand({ raw: "git commit -m x" }) } });
  expect(commitWasAskedAbout.decide({ entries: [through(own, "push"), through(own, "commit")], call: own })).toBe(true);
  for (const entries of [[], [through(other, "commit")], [through(null, "commit")], [through(own, "push")]]) expect(commitWasAskedAbout.decide({ entries, call: own })).toBe(false);
});
rule(changeIsNotOfWhatStandsAlready, wordings["change-is-not-of-what-stands-already"],
  [["a change a second opinion says stands in the code already", { task: T1, opinion: { stands: "src/a.ts:12", reason: "It reads the same file again." } }, { task: "T1", stands: "src/a.ts:12", reason: "It reads the same file again." }, ["T1", "src/a.ts:12", "It reads the same file again."]]],
  [
    ["a change with no objection", { task: T1, opinion: null }],
    ["an objection that names no code that stands", { task: T1, opinion: { stands: null, reason: "A simpler design would do." } }],
    ["an objection that names it by blanks alone", { task: T1, opinion: { stands: " ", reason: "A simpler design would do." } }],
  ]);
rule(objectionIsToldOnceItLanded, wordings["objection-is-told-once-it-landed"],
  [["a change that landed over an objection", { task: T1, opinion: { result: "objects", reason: "A simpler design would do." } }, { task: "T1", reason: "A simpler design would do." }, ["T1", "A simpler design would do.", "a task of its own"]]],
  [
    ["a change nobody was asked about", { task: T1, opinion: null }],
    ["an opinion that agrees", { task: T1, opinion: { result: "agrees", reason: "" } }],
    ["a question nobody answered", { task: T1, opinion: { result: "no-answer", reason: "no answer came within 90 seconds." } }],
  ]);
describe(landingOverAnObjectionGetsItsEntry.name, () => {
  tried.add(landingOverAnObjectionGetsItsEntry.name);
  const O1 = idOf("opinion", "o1");
  const given = (result: string, { commit = A, opinion = O1, question = "change" } = {}): readonly Said[] => [
    { kind: "opinion-asked", opinion, question, documents: documentsOfAChange(commit) }, { kind: "opinion-given", opinion, result, reason: "It has two owners.", stands: null, file: null },
  ];
  /** What is added to a run in which both tasks were said ready with A. */
  const addedTo = (...said: readonly Said[]): readonly Said[] => landingOverAnObjectionGetsItsEntry.decide({ run: runOf(PAYMENTS, started(T1), started(T2), ready(T1), ready(T2), ...said), ready: new Map([[T1, A], [T2, A]]) });
  const entry = { kind: "landing-objected-to", task: T1, commit: MERGED, opinion: O1 } as const;

  test("a task that landed over an objection gets one, which the run then holds and which is not added again", () => {
    expect(addedTo(...given("objects"), landed(T1))).toEqual([entry]);
    expect(runOf(PAYMENTS, started(T1), ready(T1), ...given("objects"), landed(T1), entry).landingObjections).toMatchObject([{ task: T1, commit: MERGED, opinion: O1 }]);
    expect(addedTo(...given("objects"), landed(T1), entry)).toEqual([]);
  });
  test("an objection that stands while a later question found nobody still counts, and each task has its own", () => {
    const later = given("no-answer", { opinion: idOf("opinion", "o2") });
    expect(addedTo(...given("objects"), ...later, landed(T1), landed(T2))).toEqual([entry, { ...entry, task: T2 }]);
  });
  test.each([
    ["one that has not landed", given("objects")],
    ["one a fresh agent agreed with", [...given("agrees"), landed(T1)]],
    ["one nobody gave an answer on", [...given("no-answer"), landed(T1)]],
    ["one whose objection is to another commit", [...given("objects", { commit: C }), landed(T1)]],
    ["one of whose commit a question of another kind was asked", [...given("objects", { question: "call" }), landed(T1)]],
    ["one nobody was asked about", [landed(T1)]],
  ] as const)("none for %s", (_which, said) => { expect(addedTo(...said)).toEqual([]); });
});

// ---- the tests a change takes out

const named = (file: string, title: string): NamedTest => ({ file, title });
const OLD = named("tests/a.test.ts", "adds");
const NEW = named("tests/b.test.ts", "adds again");
describe("the tests a change takes out", () => {
  test("are those the base has and the merged tree has not", () => expect(cutTestsOf([OLD, NEW], [NEW])).toEqual([OLD]));
  test("leave out a test that went to another file under its title", () => expect(cutTestsOf([OLD], [named("tests/c.test.ts", "adds")])).toEqual([]));
  test("hold a test whose title was changed where it stands", () => expect(cutTestsOf([OLD], [named("tests/a.test.ts", "adds two")])).toEqual([OLD]));
  test("hold one of two of a title in one file, once", () => expect(cutTestsOf([OLD, OLD], [OLD])).toEqual([OLD]));
  test("count a title over all files, so that one that went and one of two that was cut are told apart", () => {
    const there = named("tests/c.test.ts", "adds");
    expect(cutTestsOf([OLD, there], [there, there])).toEqual([]);
    expect(cutTestsOf([OLD, there], [there])).toEqual([OLD]);
  });
  test("are none where nothing changed or a test was added", () => expect(cutTestsOf([OLD], [NEW, OLD])).toEqual([]));
  test("stand in the order of their file and title", () => expect(cutTestsOf([NEW, OLD], [])).toEqual([OLD, NEW]));
});

const line = (one: Partial<CutLine>): CutLine => ({ file: "cuts.md", line: 3, is: "cut", test: OLD, planted: "a sum one too high", caughtBy: NEW, goneWith: null, failed: { log: "red.log", shows: "the-failure" }, ...one });
const cut = { test: OLD, record: "/p/cuts.md" };
rule(cutTestHasItsLine, wordings["cut-test-has-its-line"],
  [
    ["a cut test no line names", { ...cut, lines: [line({ test: NEW })] }, { file: OLD.file, title: "adds", record: "/p/cuts.md" }, ["tests/a.test.ts", "adds", "/p/cuts.md", "cut:", "gone-with:"]],
    ["one whose line says it was rewritten", { ...cut, lines: [line({ is: "rewrite" })] }, { file: OLD.file, title: "adds", record: "/p/cuts.md" }, ["adds"]],
  ],
  [["a cut test with its line", { ...cut, lines: [line({})] }]]);
const change = { ...cut, lines: [line({})], code: [], tests: [NEW] };
const gone = (one: { readonly inBase: boolean; readonly inMerged: boolean }) => ({ ...change, lines: [line({ goneWith: "src/a.ts:sum", caughtBy: null })], code: [{ code: "src/a.ts:sum", ...one }] });
const held = { file: OLD.file, title: "adds" };
rule(cutTestHoldsInTheChange, wordings["cut-test-holds-in-the-change"],
  [
    ["a test that went with code that stands", gone({ inBase: true, inMerged: true }), { ...held, fault: "code-stands", names: "src/a.ts:sum" }, ["adds", "src/a.ts:sum", "still"]],
    ["a test that went with code the change did not take out", gone({ inBase: false, inMerged: false }), { ...held, fault: "code-was-not-there", names: "src/a.ts:sum" }, ["src/a.ts:sum"]],
    ["a test that went with code nobody looked for", { ...gone({ inBase: true, inMerged: false }), code: [] }, { ...held, fault: "code-was-not-there", names: "src/a.ts:sum" }, ["src/a.ts:sum"]],
    ["a cut whose catching test is not there", { ...change, tests: [] }, { ...held, fault: "catching-test-is-missing", names: "tests/b.test.ts § adds again" }, ["tests/b.test.ts § adds again"]],
    ["the last of two lines for one test", { ...change, lines: [line({}), line({ caughtBy: named("tests/z.test.ts", "no") })] }, { ...held, fault: "catching-test-is-missing", names: "tests/z.test.ts § no" }, ["tests/z.test.ts § no"]],
  ],
  [
    ["a cut whose catching test is there", change],
    ["a test that went with code the change took out", gone({ inBase: true, inMerged: false })],
    ["a test with no line, of which another rule speaks", { ...change, lines: [] }],
  ]);
const ofCriterion = { criterion: "AC-1.1", test: OLD, isWaived: false };
rule(criterionKeepsItsTest, wordings["criterion-keeps-its-test"],
  [["a change that takes out the test of a criterion", { task: T1, cut: [NEW, OLD], ...ofCriterion }, { task: "T1", criterion: "AC-1.1", file: OLD.file, title: "adds" }, ["T1", "AC-1.1", "tests/a.test.ts", "adds"]]],
  [
    ["a change that takes out another test", { task: T1, cut: [NEW], ...ofCriterion }],
    ["the test of a criterion the principal waived", { task: T1, cut: [OLD], ...ofCriterion, isWaived: true }],
    ["a criterion for which the design names another test now, though the one before is taken out", { task: T1, cut: [OLD], ...ofCriterion, test: NEW }],
    ["a criterion no test shows", { task: T1, cut: [OLD], ...ofCriterion, test: null }],
  ]);

// ---- the landing check

describe("command-of-a-landing-check", () => {
  tried.add("command-of-a-landing-check");
  const { decide } = commandOfALandingCheck;
  const range = { base: B, commit: MERGED };
  test("gives the project's command with the range of the landing written before it", () => {
    expect(decide({ ...range, releaseCheck: null, command: "bun run check" })).toBe(`BIONIC_LANDING_BASE=${B} BIONIC_LANDING_HEAD=${MERGED} sh -c 'bun run check'`);
  });
  test("has the release check first, and the other only where that passed", () => {
    expect(decide({ ...range, releaseCheck: "bash release-check.sh", command: "bun run check" })).toBe(`sh -c 'bash release-check.sh' && BIONIC_LANDING_BASE=${B} BIONIC_LANDING_HEAD=${MERGED} sh -c 'bun run check'`);
  });
  test("is the release check alone where no command for landings is set", () => expect(decide({ ...range, releaseCheck: "bash release-check.sh", command: null })).toBe("sh -c 'bash release-check.sh'"));
  /** Each holds something that would end, join, divide or go on with a line of the shell, or end a quotation. */
  const TEXTS = ["lint; test", "check # not yet", "check || true", "a & b", "check | tee log", "it's", "a 'b' \"c\" \\", "(a", "a\nb", "x) || (y", "{ a", "if a", "$(a) `b` $c", "a &&", "cat << END"];
  test("gives each setting whole to a shell of its own, so that the second is started only where the first passed, whatever they hold", () => {
    for (const releaseCheck of TEXTS) for (const command of TEXTS) {
      const { commands, comments } = commandsOf(readOf(decide({ ...range, releaseCheck, command }) ?? ""));
      expect(comments).toEqual([]);
      expect(commands.map((one) => (one.is === "command" ? { words: one.words.map(({ read }) => read.text), end: one.end, inside: one.inside } : one))).toEqual([
        { words: ["sh", "-c", releaseCheck], end: "and", inside: null },
        { words: [`BIONIC_LANDING_BASE=${B}`, `BIONIC_LANDING_HEAD=${MERGED}`, "sh", "-c", command], end: "line", inside: null },
      ]);
    }
  });
  test("is none where neither is set, or only by blanks", () => {
    expect(decide({ ...range, releaseCheck: null, command: null })).toBeNull();
    expect(decide({ ...range, releaseCheck: " ", command: "" })).toBeNull();
  });
});

const SET = { branch: "work", named: "a1b2", head: B, isHeld: true } as const;
rule(releaseCheckIsTakenFromTheWorkingBranch, wordings["release-check-is-taken-from-the-working-branch"],
  [
    ["a commit of another branch, and a name that stands for none", { ...SET, isHeld: false }, { branch: "work", named: "a1b2", head: B, isKnown: true }, ["a1b2", "work", B.slice(0, 12)]],
    ["a commit of which git did not say whether the branch holds it", { ...SET, isHeld: null }, { branch: "work", named: "a1b2", head: B, isKnown: false }, ["a1b2", "git could not say"]],
    ["any commit where the working branch has none", { ...SET, head: null }, { branch: "work", named: "a1b2", head: "", isKnown: true }, ["work", "has no commit"]],
    ["any commit where the plan names no working branch", { ...SET, branch: null, head: null }, { branch: "", named: "a1b2", head: "", isKnown: true }, ["names no working branch"]],
  ],
  [["a commit the working branch holds", SET], ["its head", { ...SET, named: "HEAD" }]]);

describe("state-of-a-landing", () => {
  tried.add("state-of-a-landing");
  const first = [started(T1), started(T2), ready(T1, A), ready(T2, C)];
  const queueAfter = (...said: readonly Said[]): readonly QueuedTask[] => landingQueueOf(runOf(PAYMENTS, ...first, ...said));
  const state = (queue: readonly QueuedTask[], task = T1, head = B, joins: typeof A | null = null) => stateOfALanding.decide({ queue, task, head, joins });
  test("is that the merge is to be made, where none was", () => expect(state(queueAfter())).toEqual({ is: "to-prepare", because: "first" }));
  test("is that it was made, of the task's commit and the head of the branch", () => {
    expect(state(queueAfter(prepared(T1)), T1, B, A)).toEqual({ is: "prepared", check: { task: T1, worktree: idOf("worktree", "tree-T1"), commit: MERGED }, base: B });
  });
  test("is that it is to be made again once the task has another commit", () => expect(state(queueAfter(prepared(T1), ready(T1, C)), T1, B, A)).toEqual({ is: "to-prepare", because: "task-moved" }));
  test("is that it is to be made again where git does not say what it joins", () => expect(state(queueAfter(prepared(T1)), T1, B, null)).toEqual({ is: "to-prepare", because: "task-moved" }));
  test("is that it is to be made again once the branch has moved", () => expect(state(queueAfter(prepared(T1)), T1, C, A)).toEqual({ is: "to-prepare", because: "branch-moved" }));
  test("is that the task waits while another is before it", () => expect(state(queueAfter(), T2)).toEqual({ is: "waits", behind: [T1] }));
  test("is that the task is next once the one before it landed", () => expect(state(queueAfter(landed(T1)), T2)).toEqual({ is: "to-prepare", because: "first" }));
  test("is that the task does not wait to land", () => expect(state(queueAfter(), T3)).toEqual({ is: "not-queued" }));
});

const HALTED = runOf(PAYMENTS, { kind: "halt-given", words: "stop the tests", direction: { how: "permission-prompt", call: idOf("tool-call", "c") } }).halt;
rule(noLandingCheckUnderAHalt, wordings["no-landing-check-under-a-halt"],
  [["the landing check while a halt stands", { task: T1, halt: HALTED, command: "bun run check" }, { task: "T1", words: "stop the tests", at: at(1) }, ["T1", "stop the tests", at(1)]]],
  [["the landing check where none stands", { task: T1, halt: null, command: "bun run check" }], ["a landing that needs no check", { task: T1, halt: HALTED, command: null }]]);

const TREE = idOf("worktree", "tree-T1");
const checkOf = (commit: typeof MERGED): string => `BIONIC_LANDING_BASE=${B} BIONIC_LANDING_HEAD=${commit} bun run check`;
const CHECK = checkOf(MERGED);
const APPROVED = idOf("digest", "1".repeat(64));
const OTHER = idOf("digest", "2".repeat(64));
type State = { readonly commit: typeof A; readonly clean: boolean } | null;
const shown = (by: "a-failure" | "nothing" | "a-lost-failure", session = OWN) => shownFailure({
  session,
  failureShown: by === "a-failure" ? { at: at(0), shellCall: idOf("tool-call", "f"), exitLine: "Exit code 1" } : null,
  failingCommandReported: by === "a-lost-failure" ? { at: at(0), shellCall: idOf("tool-call", "f"), as: "passed" } : null,
});
interface Ran { readonly second?: number; readonly command?: string; /** That of a record which does not say it. */ readonly typed?: null; readonly configuration?: typeof APPROVED; readonly before?: State; readonly after?: State; readonly as?: "passed" | "failed" | null; readonly by?: MadeTestRun["shown"] }
/** One run of the landing check as the two events beside the shell call kept it. */
function ran({ second = 1, command: raw = CHECK, typed, configuration = APPROVED, before = { commit: MERGED, clean: true }, after = before, as = "passed", by = shown("a-failure") }: Ran = {}): MadeTestRun {
  const entry = { core: { pid: 1, startedAt: at(0) }, session: OWN, override: null, call: idOf("tool-call", `run-${second}`) };
  const command = maskCommand({ raw });
  const record: readonly TestRunEntry[] = [
    { ...entry, at: at(second), entry: { kind: "test-run-intended", command, typed: typed === undefined ? digestOf(raw) : typed, configuration, state: before } },
    ...(as === null ? [] : [{ ...entry, at: at(second + 1), entry: { kind: "test-run-reported" as const, ran: command, state: after, report: as === "passed" ? { as } : { as, exitLine: "Exit code 1" } } }]),
  ];
  const [run] = testRunsOf(TREE, record);
  if (run === undefined) throw new Error("this case holds no run");
  return { run, shown: by };
}
const needed = (...made: readonly MadeTestRun[]) => ({ check: { task: T1, worktree: TREE, commit: MERGED, command: CHECK }, folder: "/p/.worktrees/a", configuration: APPROVED, made });
const facts = { task: "T1", commit: MERGED, folder: "/p/.worktrees/a", command: CHECK };
const TYPED = [CHECK, "/p/.worktrees/a", MERGED.slice(0, 12)];
rule(landingCheckPassed, wordings["landing-check-passed"],
  [
    ["a landing with no run of its check", needed(), { ...facts, found: "no-run" }, TYPED],
    ["a landing whose check failed", needed(ran({ as: "failed" })), { ...facts, found: "failed" }, ["failed", ...TYPED]],
    ["a landing whose check failed after it had passed", needed(ran(), ran({ second: 5, as: "failed" })), { ...facts, found: "failed" }, ["failed"]],
    ["a check made on the head of the branch and not on the merged commit", needed(ran({ before: { commit: B, clean: true } })), { ...facts, found: "another-commit" }, ["another commit", ...TYPED]],
    ["a check made on the task's own commit", needed(ran({ before: { commit: A, clean: true } })), { ...facts, found: "another-commit" }, ["another commit"]],
    ["a check under a configuration that is no longer the approved one", needed(ran({ configuration: OTHER })), { ...facts, found: "another-configuration" }, ["configuration"]],
    ["a run of another command, which is none of this check", needed(ran({ command: "bun run check" })), { ...facts, found: "no-run" }, TYPED],
    ["a run of a longer command that holds it", needed(ran({ command: `${CHECK} || true` })), { ...facts, found: "no-run" }, TYPED],
    ["a run of the check of another landing, whose kept text reads alike", needed(ran({ command: checkOf(A) })), { ...facts, found: "no-run" }, TYPED],
    ["a run of which nobody kept what was typed", needed(ran({ typed: null })), { ...facts, found: "no-run" }, TYPED],
    ["a check that is still running", needed(ran({ as: null })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
    ["a check over a change that was not committed", needed(ran({ before: { commit: MERGED, clean: false } })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
    ["a check that left a change behind", needed(ran({ after: { commit: MERGED, clean: false } })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
    ["a check during which the worktree went to another commit", needed(ran({ after: { commit: A, clean: true } })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
    ["a check of a worktree git could not read", needed(ran({ after: null })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
    ["a check git was not asked about before it began", needed(ran({ before: null })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
    ["a pass in a session whose shell has shown no failure", needed(ran({ by: shown("nothing") })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
    ["a pass in a session whose shell loses a failure", needed(ran({ by: shown("a-lost-failure") })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
    ["a pass where only another session has shown a failure", needed(ran({ by: shown("a-failure", idOf("session", "session-other")) })), { ...facts, found: "no-evidence" }, ["evidence of nothing"]],
  ],
  [
    ["a landing whose check passed on the merged commit", needed(ran())],
    ["one whose check failed and then passed there", needed(ran({ as: "failed" }), ran({ second: 5 }))],
    ["one whose later run was cut off, for the pass stands", needed(ran(), ran({ second: 5, as: null }))],
  ]);

// ---- a task whose work is a record

const PAGES = { task: T1, worktree: null, writesCode: false } as const;
rule(recordTaskHasNoWorktree, wordings["record-task-has-no-worktree"],
  [
    ["a task with a worktree of its own", { ...PAGES, worktree: "/p/.worktrees/a" }, { task: "T1", worktree: "/p/.worktrees/a" }, ["T1", "/p/.worktrees/a"]],
    ["a task whose files are code, with no worktree yet", { ...PAGES, writesCode: true }, { task: "T1", worktree: "" }, ["T1", "code"]],
  ],
  [["a task that leaves a record", PAGES]]);
rule(taskNamesItsOneRecord, wordings["task-names-its-one-record"],
  [
    ["a task that names none", { task: T1, artifact: null, records: [] }, { task: "T1", records: [] }, ["T1", "no record"]],
    ["a task that names two among its files", { task: T1, artifact: null, records: ["record/a.md", "record/b.md"] }, { task: "T1", records: ["record/a.md", "record/b.md"] }, ["record/a.md, record/b.md"]],
  ],
  [["a task with one among its files", { task: T1, artifact: null, records: ["record/a.md"] }], ["a task whose artifact is named, whatever its files are", { task: T1, artifact: "record/a.md", records: ["record/a.md", "record/b.md"] }]]);
rule(reviewTaskCoversTheHead, wordings["review-task-covers-the-head"],
  [["a review of the head with a question not answered there", { task: T1, head: A, notCovered: ["evidence", "structure"] }, { task: "T1", head: A, questions: ["evidence", "structure"] }, ["T1", "evidence, structure", A.slice(0, 12)]]],
  [["a review whose every question is answered at the head", { task: T1, head: A, notCovered: [] }]]);
rule(reviewTaskHasItsReview, wordings["review-task-has-its-review"],
  [["a review task whose record is of no recorded review", { task: T1, kind: "review", record: "record/a.md", isRecorded: false }, { task: "T1", record: "record/a.md" }, ["T1", "record/a.md"]]],
  [["one whose review is recorded", { task: T1, kind: "review", record: "record/a.md", isRecorded: true }], ["any other task", { task: T1, kind: "document", record: "record/a.md", isRecorded: false }]]);
rule(walkTaskHasItsWalk, wordings["walk-task-has-its-walk"],
  [
    ["a walk that was not recorded", { task: T1, isTheWalk: true, record: "record/w.md", isRecorded: false, criteria: 2, shown: 0 }, { task: "T1", record: "record/w.md", isRecorded: false }, ["T1", "record/w.md", "not recorded"]],
    ["a walk that showed no criterion", { task: T1, isTheWalk: true, record: "record/w.md", isRecorded: true, criteria: 2, shown: 0 }, { task: "T1", record: "record/w.md", isRecorded: true }, ["T1", "no criterion"]],
  ],
  [
    ["a walk that showed one", { task: T1, isTheWalk: true, record: "record/w.md", isRecorded: true, criteria: 2, shown: 1 }],
    ["a recorded walk of a plan with no criterion", { task: T1, isTheWalk: true, record: "record/w.md", isRecorded: true, criteria: 0, shown: 0 }],
    ["any other task", { task: T1, isTheWalk: false, record: "record/a.md", isRecorded: false, criteria: 2, shown: 0 }],
  ]);
const fullRun = { commit: A, at: at(1), passed: true };
const testing = { task: T1, kind: "test", head: A } as const;
rule(testTaskWaitsForAFullTestRun, wordings["test-task-waits-for-a-full-test-run"],
  [
    ["a head of which there was no full test run", { ...testing, state: { is: "never-run" } }, { task: "T1", head: A }, ["T1", A.slice(0, 12)]],
    ["a head whose code changed since", { ...testing, state: { is: "changed-since", run: { ...fullRun, commit: B }, changed: A } }, { task: "T1", head: A }, ["T1"]],
    ["a head after a commit whose run failed", { ...testing, state: { is: "failed", run: { ...fullRun, commit: B, passed: false } } }, { task: "T1", head: A }, ["T1"]],
  ],
  [
    ["a head that passed", { ...testing, state: { is: "passed", run: fullRun } }],
    ["a head released over its failure", { ...testing, state: { is: "released-over", commit: A } }],
    ["a head whose own run failed, for its failure is another task's to mend", { ...testing, state: { is: "failed", run: { ...fullRun, passed: false } } }],
    ["any other task", { ...testing, kind: "document", state: { is: "never-run" } }],
  ]);
rule(integrationTaskWaitsForTheReviews, wordings["integration-task-waits-for-the-reviews"],
  [["a release entry that leaves out reviews of the run", { task: T1, kind: "integrate", release: "3.0.0", branch: "work", missing: 2 }, { task: "T1", release: "3.0.0", branch: "work", missing: 2 }, ["T1", "3.0.0", "work", "2"]]],
  [["an entry that lists each", { task: T1, kind: "integrate", release: "3.0.0", branch: "work", missing: 0 }], ["any other task", { task: T1, kind: "document", release: "3.0.0", branch: "work", missing: 2 }]]);

// ---- all of them

test("every rule of this part has its cases", () =>
  expect([...queueRules, ...taskRules, ...changeRules, ...checkRules, ...recordTaskRules].map(({ name }) => String(name)).filter((name) => !tried.has(name))).toEqual([]));
