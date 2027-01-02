// How a task's work reaches the working branch, and when that branch is tested whole: the merge and each way it ends, the move of the branch
// and the entry after it, the full test run that is due and what it holds back, and the timed tests. For each rule what it speaks on and
// what it lets pass.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { commandsOf, readOf } from "../../../payload/ts/core/command-words.ts";
import type { TaskId } from "../../../payload/ts/core/ids.ts";
import { maskCommand } from "../../../payload/ts/core/mask.ts";
import type { AgentEntry } from "../../../payload/ts/domain/agents/types.ts";
import type { CommitsSince, SaidOfHead } from "../../../payload/ts/domain/evidence/test-runs.ts";
import { stateOfALanding } from "../../../payload/ts/domain/landing/check.ts";
import {
  commandOfAFullTestRun, commandOfATasksTestRun, type FollowedBranch, fullTestRunIsDue, fullTestRunRules, fullTestRunIsTold, fullTestRunWaitsForWorkUnderWay, noStartPastTheNextFullTestRun, noStartWhileAFullTestRunIsDue, placesBeforeTheNextFullTestRun,
  workUnderWay,
} from "../../../payload/ts/domain/landing/full-test-runs.ts";
import {
  endOfAMove, landingGetsItsEntry, landingIsRecordedOnceTheBranchMoved, landingMergeIsMade, landingPastTheReleaseHasItsNumbers, lostLandingIsDecidedAgain, mergeRules, moveOfTheWorkingBranch, noMoveUnderATestRun,
} from "../../../payload/ts/domain/landing/merge.ts";
import { landingQueueOf } from "../../../payload/ts/domain/landing/queue.ts";
import {
  isNamedForTheTimedTests, isOfTheTimedTests, limitsMeasured, type MeasuredPair, missedLimitsAreThereToMeasure, missedTimeLimitIsCleared, outputOfTheTimedTests, releaseWaitsForTheTimedTests, resultOfTheTimedTests, stateOfTheTimedTests, timedTestRules, timedTestsHaveAResult,
  timedTestRunsOf, type TimedTests, type TimedVersion,
} from "../../../payload/ts/domain/landing/timed-tests.ts";
import type { BranchMove, FullTestRunDue, QueuedTask } from "../../../payload/ts/domain/landing/types.ts";
import { STEP_OF_THE_PLAN, STEP_OF_THE_WORK } from "../../../payload/ts/domain/plan/steps.ts";
import { stateOf } from "../../../payload/ts/domain/run/state.ts";
import type { RunState } from "../../../payload/ts/domain/run/types.ts";
import type { RunEntry } from "../../../payload/ts/formats/records/run-record.ts";
import { wordings } from "../../../payload/ts/messages/rules/landing.ts";
import { idOf } from "../../formats/samples.ts";
import { at, ruleCases } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

const commit = (letter: string): ReturnType<typeof idOf<"commit">> => idOf("commit", letter.repeat(40));
const [A, B, C, D, MERGED] = [commit("a"), commit("b"), commit("c"), commit("d"), commit("e")];
const short = (one: string): string => one.slice(0, 12);
const T1 = idOf("task", "T1");
const T2 = idOf("task", "T2");
const T3 = idOf("task", "T3");

// ---- the merge

const MERGE = { task: T1, branch: "work", head: B } as const;
const refused = { ending: "refused", printed: { raw: "fatal: https://ada:hunter2@code.invalid/x is no commit" } } as const;
rule(landingMergeIsMade, wordings["landing-merge-is-made"],
  [
    ["a merge with a conflict somebody has to settle", { ...MERGE, ending: refused, left: { underWay: true, conflicts: [{ path: "a.ts", madeBy: null }] } },
      { task: "T1", branch: "work", head: B, files: ["a.ts"], printed: "" }, ["T1", "work", short(B), "a.ts", "worktree"]],
    ["a merge with such a conflict beside one in a file that is made", { ...MERGE, ending: refused, left: { underWay: true, conflicts: [{ path: "made.tsv", madeBy: "make it" }, { path: "a.ts", madeBy: null }] } },
      { task: "T1", branch: "work", head: B, files: ["made.tsv", "a.ts"], printed: "" }, ["made.tsv, a.ts"]],
    ["a merge git never began, with git's own words less a secret in them", { ...MERGE, ending: refused, left: { underWay: false } },
      { task: "T1", branch: "work", head: B, files: [], printed: maskCommand(refused.printed) }, ["T1", "fatal:", "[masked]"]],
    ["a merge that stopped with no file to name", { ...MERGE, ending: refused, left: { underWay: true, conflicts: [] } },
      { task: "T1", branch: "work", head: B, files: [], printed: maskCommand(refused.printed) }, ["fatal:"]],
  ],
  [
    ["a merge that was made", { ...MERGE, ending: { ending: "made", commit: MERGED }, left: { underWay: false } }],
    ["a merge whose every conflict is in a file that is made from others", { ...MERGE, ending: refused, left: { underWay: true, conflicts: [{ path: "made.tsv", madeBy: "make it" }] } }],
  ]);

// ---- the move of the working branch

const MOVE: BranchMove = { branch: "work", from: B, to: MERGED };
const prepared = { is: "prepared", check: { task: T1, worktree: idOf("worktree", "tree-T1"), commit: MERGED }, base: B } as const;
tried.add(moveOfTheWorkingBranch.name);
describe(moveOfTheWorkingBranch.name, () => {
  const { decide } = moveOfTheWorkingBranch;
  test("names the very commit that was checked and the head it was checked on", () => expect(decide({ state: prepared, branch: "work", checkouts: [] })).toEqual({ ...MOVE, folder: null }));
  test("moves with its files where the branch is checked out", () => expect(decide({ state: prepared, branch: "work", checkouts: ["/shop"] })).toEqual({ ...MOVE, folder: "/shop" }));
  test("moves nothing where two folders hold the branch", () => expect(decide({ state: prepared, branch: "work", checkouts: ["/shop", "/other"] })).toBeNull());
  for (const state of [{ is: "not-queued" }, { is: "waits", behind: [T2] }, { is: "to-prepare", because: "branch-moved" }, { is: "to-prepare", because: "first" }] as const) {
    test(`moves nothing for a landing that is ${state.is}${"because" in state ? `, ${state.because}` : ""}`, () => expect(decide({ state, branch: "work", checkouts: [] })).toBeNull());
  }
});

rule(noMoveUnderATestRun, wordings["no-move-under-a-test-run"],
  [["a branch checked out where tests are running", { task: T1, branch: "work", folder: "/shop", running: [maskCommand({ raw: "bun test" })] }, { task: "T1", branch: "work", folder: "/shop", running: ["bun test"] }, ["T1", "work", "/shop", "bun test"]]],
  [
    ["a branch checked out where none is running", { task: T1, branch: "work", folder: "/shop", running: [] }],
    ["a branch that is checked out nowhere, so no run reads its files", { task: T1, branch: "work", folder: null, running: [maskCommand({ raw: "bun test" })] }],
  ]);

tried.add(endOfAMove.name);
describe(endOfAMove.name, () => {
  const { decide } = endOfAMove;
  test("is landed where the branch holds the commit", () => expect(decide({ move: MOVE, since: [MERGED] })).toBe("landed"));
  test("is landed where another landing came after it", () => expect(decide({ move: MOVE, since: [D, MERGED] })).toBe("landed"));
  test("is lost where the branch went on without it", () => expect(decide({ move: MOVE, since: [D] })).toBe("lost"));
  test("is refused where the branch stands as it stood", () => expect(decide({ move: MOVE, since: [] })).toBe("refused"));
  test("is not known where git does not say", () => expect(decide({ move: MOVE, since: null })).toBe("not-known"));
});

rule(lostLandingIsDecidedAgain, wordings["lost-landing-is-decided-again"],
  [["a landing whose branch had moved before it", { task: T1, move: MOVE, end: "lost" }, { task: "T1", branch: "work", from: B }, ["T1", "work", short(B), "nothing"]]],
  [["one that landed", { task: T1, move: MOVE, end: "landed" }], ["one git refused", { task: T1, move: MOVE, end: "refused" }], ["one whose end is not known", { task: T1, move: MOVE, end: "not-known" }]]);

const printed = { raw: "error: Your local changes would be overwritten" };
rule(landingIsRecordedOnceTheBranchMoved, wordings["landing-is-recorded-once-the-branch-moved"],
  [
    ["a move git refused with the branch still there", { task: T1, move: MOVE, end: "refused", printed }, { task: "T1", branch: "work", commit: MERGED, isKnown: true, printed: printed.raw }, ["T1", "work", printed.raw, "did not move"]],
    ["a move whose end git does not say", { task: T1, move: MOVE, end: "not-known", printed }, { task: "T1", branch: "work", commit: MERGED, isKnown: false, printed: printed.raw }, ["T1", short(MERGED), "not known"]],
  ],
  [["a move that was made", { task: T1, move: MOVE, end: "landed", printed }], ["a move that was lost, which is decided again", { task: T1, move: MOVE, end: "lost", printed }]]);

// ---- a landing from its check to its entry

type Said = RunEntry["entry"];
const core = { pid: 1, startedAt: at(0) };
const entryHead = { core, session: idOf("session", "session-own"), call: null, override: null };
const runOf = (...said: readonly Said[]): RunState =>
  stateOf({
    run: idOf("run", "payments"), replyUses: new Map(), entries: said.map((entry, index) => ({ ...entryHead, at: at(index + 1), entry })),
    begun: { at: at(0), core, session: entryHead.session, bionic: "3.0.0", plan: "/shop/plan.md", project: "/shop", recordFolder: "/shop/record", beginsAgain: false },
  });
const readyToLand = (task: typeof T1, made = MERGED, how: "queue" | "by-hand" = "queue"): readonly Said[] => [
  { kind: "task-started", task, worktree: idOf("worktree", `tree-${task}`) }, { kind: "task-ready", task, commit: A }, { kind: "landing-prepared", task, commit: made, base: B, how },
];
const firstOf = (run: RunState): QueuedTask => {
  const [first] = landingQueueOf(run);
  if (first === undefined) throw new Error("no task of this run waits to land");
  return first;
};
/** What a reader of the record adds to it: the entry of a landing whose branch moved, for each task that still waits. */
const readBy = (said: readonly Said[], since: readonly ReturnType<typeof commit>[] | null, passed = true): readonly Said[] =>
  [...said, ...landingQueueOf(runOf(...said)).flatMap((waiting) => landingGetsItsEntry.decide({ waiting, since, passed }) ?? [])];

tried.add(landingGetsItsEntry.name);
describe(landingGetsItsEntry.name, () => {
  const before = readyToLand(T1);
  const entry = { kind: "landed", task: T1, commit: MERGED, how: "queue" } as const;
  test("a landing on the head that was checked moves the branch, and its entry comes after the move", () => {
    const run = runOf(...before);
    const state = stateOfALanding.decide({ queue: landingQueueOf(run), task: T1, head: B, joins: A });
    const move = moveOfTheWorkingBranch.decide({ state, branch: "work", checkouts: [] });
    expect(move).toEqual({ ...MOVE, folder: null });
    expect(readBy(before, [])).toEqual(before);
    expect(endOfAMove.decide({ move: MOVE, since: [MERGED] })).toBe("landed");
    expect(readBy(before, [MERGED])).toEqual([...before, entry]);
  });
  test("a landing whose head had moved adds nothing, and is prepared again on the head as it now is", () => {
    expect(endOfAMove.decide({ move: MOVE, since: [D] })).toBe("lost");
    expect(readBy(before, [D])).toEqual(before);
    const queue = landingQueueOf(runOf(...before));
    expect(stateOfALanding.decide({ queue, task: T1, head: D, joins: A })).toEqual({ is: "to-prepare", because: "branch-moved" });
    expect(moveOfTheWorkingBranch.decide({ state: stateOfALanding.decide({ queue, task: T1, head: D, joins: A }), branch: "work", checkouts: [] })).toBeNull();
  });
  test("a branch that moved with no entry after it gets its entry from whoever reads first, and once", () => {
    const first = readBy(before, [MERGED]);
    expect(first).toEqual([...before, entry]);
    expect(readBy(first, [MERGED])).toEqual(first);
  });
  test("two readers at once give the same entry, and the second changes nothing", () => {
    const both = [...readBy(before, [MERGED]), ...readBy(before, [MERGED]).slice(before.length)];
    const run = runOf(...both);
    expect(run.tasks.get(T1)?.is).toBe("landed");
    expect(run.notCounted.map(({ why }) => why)).toEqual(["stands-already"]);
  });
  test("goes the way it was prepared, whoever adds its entry", () => {
    const byHand = readyToLand(T1, MERGED, "by-hand");
    expect(readBy(byHand, [MERGED])).toEqual([...byHand, { ...entry, how: "by-hand" }]);
  });
  test("is found too where something else was committed after it", () => expect(readBy(before, [D, MERGED])).toEqual([...before, entry]));
  test("is not given to a commit the landing check was not seen to pass on", () => expect(readBy(before, [MERGED], false)).toEqual(before));
  test("is not given where git does not say what the branch holds", () => expect(readBy(before, null)).toEqual(before));
  test("is not given to a task nothing was prepared for", () => expect(readBy(before.slice(0, 2), [MERGED])).toEqual(before.slice(0, 2)));
  test("is given to the task whose commit it is, and to no other that waits", () => {
    const both = [...before, ...readyToLand(T2, C)];
    expect(readBy(both, [MERGED])).toEqual([...both, entry]);
    expect(firstOf(runOf(...readBy(both, [MERGED]))).task).toBe(T2);
  });
});

const NUMBERS = { task: T1, isReleaseTask: false, releaseLanded: true, release: "3.0.0", entryHoldsNumbers: true, commit: MERGED, notMade: "the renderer ended with 1" } as const;
rule(landingPastTheReleaseHasItsNumbers, wordings["landing-past-the-release-has-its-numbers"],
  [["a landing after the release's documents whose numbers could not be made again", NUMBERS, { task: "T1", release: "3.0.0", commit: MERGED, why: "the renderer ended with 1" }, ["T1", "3.0.0", short(MERGED), "the renderer ended with 1"]]],
  [
    ["one whose numbers were made", { ...NUMBERS, notMade: null }],
    ["the task that writes the release's documents", { ...NUMBERS, isReleaseTask: true }],
    ["a landing before the release's documents", { ...NUMBERS, releaseLanded: false }],
    ["a plan that names no release", { ...NUMBERS, release: null }],
    ["a release entry with no such part", { ...NUMBERS, entryHoldsNumbers: false }],
  ]);

// ---- the full test run that is due

const code = (...commits: readonly ReturnType<typeof commit>[]): CommitsSince => commits.map((one) => ({ commit: one, changes: "code" as const }));
const ran = (of: ReturnType<typeof commit>, since: CommitsSince, passed = true): SaidOfHead => ({ kind: "full-test-run", run: { commit: of, at: at(1), passed }, failedBefore: false, since });
const COMMAND = "bun run check";
const BRANCH: FollowedBranch = {
  setting: { when: "after-landings", count: 2 }, head: C, command: COMMAND, underWay: false, said: [ran(A, code(B, C))], sinceTheBase: code(A, B, C),
  step: STEP_OF_THE_WORK, planIsApproved: true, buildIsOpen: true, taskCanStart: true, work: { atWork: ["ada"], ended: [] },
};
const QUIET = { taskCanStart: false, work: { atWork: [], ended: [] } } as const;
const last = { commit: A, at: at(1), passed: true };
const due = (because: "landings" | "nothing-else", landed: number | null, of: typeof last | null = last): FullTestRunDue => ({ due: true, commit: C, command: COMMAND, last: of, because, landed });

tried.add(fullTestRunIsDue.name);
describe(fullTestRunIsDue.name, () => {
  const { decide } = fullTestRunIsDue;
  const cases: readonly (readonly [what: string, FollowedBranch, FullTestRunDue])[] = [
    ["after as many landings as the plan says, on the head, by the exact command", BRANCH, due("landings", 2)],
    ["after one landing where the plan says one", { ...BRANCH, setting: { when: "after-landings", count: 1 }, said: [ran(B, code(C))] }, due("landings", 1, { ...last, commit: B })],
    ["after fewer: later", { ...BRANCH, said: [ran(B, code(C))] }, { due: false, why: "later" }],
    ["after fewer, where nothing can start and nobody is at work", { ...BRANCH, ...QUIET, said: [ran(B, code(C))] }, due("nothing-else", 1, { ...last, commit: B })],
    ["after fewer, where a task can start: later", { ...BRANCH, ...QUIET, taskCanStart: true, said: [ran(B, code(C))] }, { due: false, why: "later" }],
    ["after fewer, where somebody is at work: later", { ...BRANCH, taskCanStart: false, said: [ran(B, code(C))] }, { due: false, why: "later" }],
    ["after fewer, where work that ended waits to land: later", { ...BRANCH, ...QUIET, work: { atWork: [], ended: ["bob"] }, said: [ran(B, code(C))] }, { due: false, why: "later" }],
    ["after fewer, where it cannot be read who is at work: later", { ...BRANCH, ...QUIET, work: null, said: [ran(B, code(C))] }, { due: false, why: "later" }],
    ["since the run began, where there was none", { ...BRANCH, said: [] }, due("landings", 3, null)],
    ["since the run began, where the only one was of another branch", { ...BRANCH, said: [ran(D, "elsewhere")] }, due("landings", 3, { ...last, commit: D })],
    ["on a head it failed on: not again", { ...BRANCH, said: [ran(C, [], false)] }, { due: false, why: "ran-here" }],
    ["on a head it passed on: not again", { ...BRANCH, ...QUIET, said: [ran(C, [])] }, { due: false, why: "ran-here" }],
    ["on a head it ran on, though an earlier commit was run later", { ...BRANCH, ...QUIET, said: [ran(C, []), ran(A, code(B, C), false)] }, { due: false, why: "ran-here" }],
    ["after a failure and its fix", { ...BRANCH, ...QUIET, said: [ran(B, code(C), false)] }, due("nothing-else", 1, { ...last, commit: B, passed: false })],
    ["with the newest run there was, whatever came before it", { ...BRANCH, ...QUIET, said: [ran(A, code(B, C)), ran(B, code(C), false)] }, due("nothing-else", 1, { ...last, commit: B, passed: false })],
    ["a failure counts the landings as a pass does", { ...BRANCH, said: [ran(A, code(B, C)), ran(B, code(C), false)] }, { due: false, why: "later" }],
    ["after prose alone: no", { ...BRANCH, ...QUIET, said: [ran(A, [{ commit: B, changes: "prose" }, { commit: C, changes: "release-documents" }])] }, { due: false, why: "no-landing-since" }],
    ["at a head released over its failure: no", { ...BRANCH, ...QUIET, said: [ran(B, code(C), false), { kind: "released-over", commit: C, since: [] }] }, { due: false, why: "no-landing-since" }],
    ["where the plan has none: never", { ...BRANCH, setting: { when: "never" } }, { due: false, why: "never" }],
    ["where the project has no command for one", { ...BRANCH, command: null }, { due: false, why: "no-command" }],
    ["while one is under way: not beside it", { ...BRANCH, underWay: true }, { due: false, why: "under-way" }],
    ["before the plan is approved: later", { ...BRANCH, ...QUIET, planIsApproved: false }, { due: false, why: "later" }],
    ["before the work begins: later", { ...BRANCH, ...QUIET, step: STEP_OF_THE_PLAN }, { due: false, why: "later" }],
    ["at the end, with a task still to build: later", { ...BRANCH, ...QUIET, setting: { when: "end" } }, { due: false, why: "later" }],
    ["at the end, with every task built", { ...BRANCH, setting: { when: "end" }, buildIsOpen: false, said: [ran(B, code(C))] }, due("landings", 1, { ...last, commit: B })],
    ["where the branch has no head that can be read", { ...BRANCH, head: null }, { due: "not-known" }],
    ["where git could not be asked, so that one may be under way", { ...BRANCH, head: null, command: null, underWay: { unread: "timed-out" } }, { due: "not-asked", why: "timed-out" }],
    ["where git could not be asked, and the plan has none: never", { ...BRANCH, setting: { when: "never" }, underWay: { unread: "timed-out" } }, { due: false, why: "never" }],
    ["where git did not list what landed since a pass", { ...BRANCH, said: [ran(A, "not-read")] }, { due: "not-known" }],
    ["where git did not list what landed since a failure", { ...BRANCH, said: [ran(A, "not-read", false)] }, { due: "not-known" }],
    ["where git did not list what landed, and there is nothing else to do", { ...BRANCH, ...QUIET, said: [ran(A, "not-read")] }, due("nothing-else", null)],
    ["where git did not list what landed since the run began", { ...BRANCH, said: [], sinceTheBase: "not-read" }, { due: "not-known" }],
  ];
  for (const [what, branch, is] of cases) test(what, () => expect(decide(branch)).toEqual(is));
  test("two readers handed the same record and the same merges get the same answer, in whatever order they ask", () => {
    const copies = cases.map(([, branch]) => structuredClone(branch));
    const first = copies.map((one) => decide(one));
    expect(copies.toReversed().map((one) => decide(one)).toReversed()).toEqual(first);
    expect(copies).toEqual(cases.map(([, branch]) => branch));
  });
});

tried.add(commandOfAFullTestRun.name);
describe(commandOfAFullTestRun.name, () => {
  const { decide } = commandOfAFullTestRun;
  const NONE = { testCommand: null, files: null, regressionCommand: null, hasRunner: false };
  test("runs each test file the project names by its own command for one file", () =>
    expect(decide({ ...NONE, testCommand: "bun test", files: ["a.test.ts", "'b c.test.ts'"], regressionCommand: "make all", hasRunner: true })).toEqual({ command: `sh -c 'bun test a.test.ts' && sh -c 'bun test '\\''b c.test.ts'\\'''`, by: "files" }));
  test("starts the next file's tests only where those before passed, whatever the command for one file holds", () => {
    for (const testCommand of ["lint; bun test", "bun test #", "bun test || true;", "(bun test"]) {
      const { commands, comments } = commandsOf(readOf(decide({ ...NONE, testCommand, files: ["a", "b"] })?.command ?? ""));
      expect(comments).toEqual([]);
      expect(commands.map((one) => (one.is === "command" ? [one.end, ...one.words.map(({ read }) => read.text)] : one))).toEqual([["and", "sh", "-c", `${testCommand} a`], ["line", "sh", "-c", `${testCommand} b`]]);
    }
  });
  test("is the project's one command where it names no files", () => expect(decide({ ...NONE, testCommand: "bun test", regressionCommand: "make all", hasRunner: true })).toEqual({ command: "make all", by: "project" }));
  test("is the project's one command where it has none for one file", () => expect(decide({ ...NONE, files: ["a.test.ts"], regressionCommand: "make all" })).toEqual({ command: "make all", by: "project" }));
  test("is the project's own runner where it sets nothing", () => expect(decide({ ...NONE, hasRunner: true })).toEqual({ command: "tests/run.sh", by: "runner" }));
  test("is none where the project has none of these", () => expect(decide(NONE)).toBeNull());
  test("is none where no file is of those the project names, so that nothing is taken for a pass", () => expect(decide({ ...NONE, testCommand: "bun test", files: [], hasRunner: true })).toBeNull());
  test("takes a blank setting for none", () => expect(decide({ ...NONE, testCommand: " ", files: ["a"], regressionCommand: " ", hasRunner: true })).toEqual({ command: "tests/run.sh", by: "runner" }));
});

tried.add(commandOfATasksTestRun.name);
describe(commandOfATasksTestRun.name, () => {
  const { decide } = commandOfATasksTestRun;
  const files = ["src/pond.ts", "tests/pond.test.sh", "tests/deep/well.test.sh", "src/pond.test.ts", "tests/edge.test.ts", "tests/*.test.sh"];
  const NONE = { files, named: null, testCommand: null, runsTheseAlone: false };
  test("takes the test files the task names and no other path, each once", () => {
    expect(decide({ ...NONE, files: [...files, ...files], named: ["*.test.ts"], testCommand: "bun test" }).tests).toEqual(files.slice(1, 5));
    expect(decide({ ...NONE, files: ["src/pond.ts"] })).toEqual({ command: null, tests: [] });
  });
  test("gives the runner all it takes in one call, by their names, and every other shell test a shell of its own", () =>
    expect(decide({ ...NONE, files: ["tests/b.test.sh", "tests/deep/well.test.sh", "tests/a b.test.sh"], runsTheseAlone: true }).command).toBe("tests/run.sh --only b.test.sh 'a b.test.sh' && bash tests/deep/well.test.sh"));
  test("is each shell test by itself where there is no such runner", () => expect(decide(NONE).command).toBe("bash tests/pond.test.sh && bash tests/deep/well.test.sh"));
  test("runs the files the project names by its command for one file, beside the runner or without it", () => {
    const named = { ...NONE, named: ["*.test.ts"], testCommand: "lint; bun test" };
    expect(decide({ ...named, files: ["tests/edge.test.ts", "src/a b.test.ts"] }).command).toBe(`sh -c 'lint; bun test tests/edge.test.ts' && sh -c 'lint; bun test '\\''src/a b.test.ts'\\'''`);
    expect(decide({ ...named, files: ["tests/edge.test.ts", "tests/pond.test.sh"], runsTheseAlone: true }).command).toBe("tests/run.sh --only pond.test.sh && sh -c 'lint; bun test tests/edge.test.ts'");
  });
  test("is none where one of the files has nothing that runs it, which is still named", () => {
    const one = { ...NONE, files: ["src/pond.test.ts", "tests/pond.test.sh"], named: ["*.test.ts"] };
    expect(decide(one)).toEqual({ command: null, tests: one.files });
    expect(decide({ ...one, testCommand: " " }).command).toBeNull();
    // With no command for one file, the runner is asked to run what lies beside it.
    expect(decide({ ...one, files: ["tests/edge.test.ts"], runsTheseAlone: true }).command).toBe("tests/run.sh --only edge.test.ts");
  });
});

// ---- the timed tests

const TIMED: TimedVersion = { head: C, state: { is: "passed", run: { ...last, commit: B } }, hasTimedTests: true, underWay: null, runs: [], reported: new Set(), lastRelease: D, outputs: "/p/.bionic/state", isQuiet: true };
const FIRST_COMMAND = `tests/run.sh --timed >| /p/.bionic/state/timed-tests-first-${short(B)}.log 2>&1`;
const AGAIN_COMMAND = `tests/run.sh --timed --pairs ${short(D)} start land >| /p/.bionic/state/timed-tests-again-${short(B)}.log 2>&1`;
const missedRun = { commit: B, passed: false, missed: ["start", "land"], isAgain: false } as const;
tried.add(stateOfTheTimedTests.name);
describe(stateOfTheTimedTests.name, () => {
  const { decide } = stateOfTheTimedTests;
  const cases: readonly (readonly [string, TimedVersion, TimedTests])[] = [
    ["are to run at the commit the full test run passed on", TIMED, { is: "first", commit: B, command: FIRST_COMMAND, now: true }],
    ["wait while work is under way", { ...TIMED, isQuiet: false }, { is: "first", commit: B, command: FIRST_COMMAND, now: false }],
    ["are not owed where the full test run did not pass", { ...TIMED, state: { is: "never-run" } }, { is: "none" }],
    ["are not owed where the full test run failed", { ...TIMED, state: { is: "failed", run: { ...last, commit: B, passed: false } } }, { is: "none" }],
    ["are not owed where code landed since the pass", { ...TIMED, state: { is: "changed-since", run: { ...last, commit: B }, changed: C } }, { is: "none" }],
    ["are owed by a version whose failed full test run the principal releases over", { ...TIMED, state: { is: "released-over", commit: B } }, { is: "first", commit: B, command: FIRST_COMMAND, now: true }],
    ["are judged at the commit the principal released, where that run failed", { ...TIMED, state: { is: "released-over", commit: B }, runs: [missedRun, { ...missedRun, isAgain: true }] }, { is: "failed", commit: B, why: "measured-again" }],
    ["are not owed where no test is timed", { ...TIMED, hasTimedTests: false }, { is: "none" }],
    ["passed at that commit", { ...TIMED, runs: [{ commit: B, passed: true, missed: [], isAgain: false }] }, { is: "passed" }],
    ["passed at the head itself", { ...TIMED, runs: [{ commit: C, passed: true, missed: [], isAgain: false }] }, { is: "passed" }],
    ["do not pass by a run of another commit", { ...TIMED, runs: [{ commit: A, passed: true, missed: [], isAgain: false }] }, { is: "first", commit: B, command: FIRST_COMMAND, now: true }],
    ["are measured again where they only missed time limits", { ...TIMED, runs: [missedRun] },
      { is: "again", commit: B, command: AGAIN_COMMAND, now: true, missed: ["start", "land"], release: D }],
    ["are measured again once", { ...TIMED, runs: [missedRun, { ...missedRun, isAgain: true }] }, { is: "failed", commit: B, why: "measured-again" }],
    ["pass where the second measure cleared every limit", { ...TIMED, runs: [missedRun, { commit: B, passed: true, missed: [], isAgain: true }] }, { is: "passed" }],
    ["failed where a test failed that is no time limit", { ...TIMED, runs: [{ ...missedRun, missed: null }] }, { is: "failed", commit: B, why: "not-a-limit" }],
    ["failed where a limit has a name no command can take", { ...TIMED, runs: [{ ...missedRun, missed: ["start", "x; touch y"] }] }, { is: "failed", commit: B, why: "not-a-limit" }],
    ["failed where a limit has the name of an option", { ...TIMED, runs: [{ ...missedRun, missed: ["--all"] }] }, { is: "failed", commit: B, why: "not-a-limit" }],
    ["failed where no limit is named", { ...TIMED, runs: [{ ...missedRun, missed: [] }] }, { is: "failed", commit: B, why: "not-a-limit" }],
    ["have not failed where there is no last release to measure beside", { ...TIMED, runs: [missedRun], lastRelease: null }, { is: "no-release", commit: B, missed: ["start", "land"] }],
    ["have not failed where the last release is that very commit", { ...TIMED, runs: [missedRun], lastRelease: B }, { is: "no-release", commit: B, missed: ["start", "land"] }],
    ["are still to be read once a run of them was reported", { ...TIMED, reported: new Set([FIRST_COMMAND]) }, { is: "not-read", commit: B, command: FIRST_COMMAND, again: null }],
    ["are still to be read once the second measure was reported", { ...TIMED, runs: [missedRun], reported: new Set([FIRST_COMMAND, AGAIN_COMMAND]) }, { is: "not-read", commit: B, command: AGAIN_COMMAND, again: ["start", "land"] }],
    ["are found reported under a name that holds what is masked", { ...TIMED, outputs: `/p/${A}`, reported: new Set([`tests/run.sh --timed >| /p/[masked]/timed-tests-first-${short(B)}.log 2>&1`]) }, { is: "not-read", commit: B, command: FIRST_COMMAND.replace("/p/.bionic/state", `/p/${A}`), again: null }],
    ["are measured again by no run that measured other limits", { ...TIMED, runs: [missedRun], reported: new Set([AGAIN_COMMAND.replace(" land", "")]) }, { is: "again", commit: B, command: AGAIN_COMMAND, now: true, missed: ["start", "land"], release: D }],
    ["are not known to be owed where git does not say whether a test is timed", { ...TIMED, hasTimedTests: null }, { is: "not-known", commit: B }],
    ["passed, whatever git says now", { ...TIMED, hasTimedTests: null, runs: [{ commit: B, passed: true, missed: [], isAgain: false }] }, { is: "passed" }],
    ["are not known to have a last release where git does not say", { ...TIMED, runs: [missedRun], lastRelease: "not-read" }, { is: "not-known", commit: B }],
    ["are under way", { ...TIMED, underWay: B }, { is: "under-way", commit: B }],
    ["are under way still where code landed since they were begun", { ...TIMED, underWay: B, state: { is: "changed-since", run: { ...last, commit: B }, changed: C } }, { is: "under-way", commit: B }],
  ];
  for (const [what, version, is] of cases) test(what, () => expect(decide(version)).toEqual(is));
});

const AGAIN = { is: "again", commit: B, command: "tests/run.sh --timed --pairs x start", now: true, missed: ["start"], release: D } as const;
const FIRST = { is: "first", commit: B, command: "tests/run.sh --timed", now: true } as const;
const UNREAD_RUN = { is: "not-read", commit: B, command: FIRST_COMMAND, again: null } as const;
const NOT_KNOWN = { is: "not-known", commit: B } as const;
const NO_RELEASE = { is: "no-release", commit: B, missed: ["start"] } as const;
const NOT_OWED = { missed: [], release: "", why: "" } as const;
rule(releaseWaitsForTheTimedTests, wordings["release-waits-for-the-timed-tests"],
  [
    ["timed tests that did not run", { timed: FIRST, isReleasedOver: false }, { ...NOT_OWED, commit: B, is: "first" }, [short(B), "timed tests"]],
    ["timed tests that are running", { timed: { is: "under-way", commit: B }, isReleasedOver: false }, { ...NOT_OWED, commit: B, is: "under-way" }, [short(B), "running"]],
    ["time limits that are to be measured again", { timed: AGAIN, isReleasedOver: false }, { commit: B, is: "again", missed: ["start"], release: D, why: "" }, ["start", short(D)]],
    ["time limits missed twice", { timed: { is: "failed", commit: B, why: "measured-again" }, isReleasedOver: false }, { ...NOT_OWED, commit: B, is: "failed", why: "measured-again" }, [short(B), "once"]],
    ["a timed test that failed otherwise", { timed: { is: "failed", commit: B, why: "not-a-limit" }, isReleasedOver: false }, { ...NOT_OWED, commit: B, is: "failed", why: "not-a-limit" }, ["no time limit"]],
    ["limits with nothing to measure them beside", { timed: NO_RELEASE, isReleasedOver: false }, { ...NOT_OWED, commit: B, is: "no-release", missed: ["start"] }, ["start", "no last release"]],
    // The principal's word is on a result, so it frees no version that has none yet.
    ["a run that nobody has read, whatever the principal releases over", { timed: UNREAD_RUN, isReleasedOver: true }, { ...NOT_OWED, commit: B, is: "not-read" }, [short(B), "not been read", "measure-again"]],
    ["timed tests of which git does not say, whatever the principal releases over", { timed: NOT_KNOWN, isReleasedOver: true }, { ...NOT_OWED, commit: B, is: "not-known" }, ["git"]],
    ["timed tests that did not run, whatever the principal releases over", { timed: FIRST, isReleasedOver: true }, { ...NOT_OWED, commit: B, is: "first" }, ["have not run"]],
    ["timed tests that are running, whatever the principal releases over", { timed: { is: "under-way", commit: B }, isReleasedOver: true }, { ...NOT_OWED, commit: B, is: "under-way" }, ["running"]],
    ["limits that are to be measured again, whatever the principal releases over", { timed: AGAIN, isReleasedOver: true }, { commit: B, is: "again", missed: ["start"], release: D, why: "" }, ["once more"]],
    ["limits with nothing to measure them beside, whatever the principal releases over", { timed: NO_RELEASE, isReleasedOver: true }, { ...NOT_OWED, commit: B, is: "no-release", missed: ["start"] }, ["no last release"]],
  ],
  [
    ["timed tests that passed", { timed: { is: "passed" }, isReleasedOver: false }],
    ["a version that owes none", { timed: { is: "none" }, isReleasedOver: false }],
    ["a failure the principal releases over", { timed: { is: "failed", commit: B, why: "measured-again" }, isReleasedOver: true }],
    ["a failure that is no time limit, which the principal releases over", { timed: { is: "failed", commit: B, why: "not-a-limit" }, isReleasedOver: true }],
  ]);

const END = { when: "end" } as const;
rule(missedLimitsAreThereToMeasure, wordings["missed-limits-are-there-to-measure"],
  [
    ["a plan that has no full test run made, whatever was missed", { timed: AGAIN, setting: { when: "never" } }, { ...NOT_OWED, commit: "", is: "never" }, ["no full test run"]],
    ["a version that owes no timed tests", { timed: { is: "none" }, setting: END }, { ...NOT_OWED, commit: "", is: "none" }, ["no timed tests"]],
    ["timed tests that passed", { timed: { is: "passed" }, setting: END }, { ...NOT_OWED, commit: "", is: "passed" }, ["passed"]],
    ["timed tests that did not run", { timed: FIRST, setting: END }, { ...NOT_OWED, commit: B, is: "first" }, [short(B), "have not run"]],
    ["timed tests that are running", { timed: { is: "under-way", commit: B }, setting: END }, { ...NOT_OWED, commit: B, is: "under-way" }, ["running"]],
    ["missed limits while a task is at work", { timed: { ...AGAIN, now: false }, setting: END }, { commit: B, is: "again", missed: ["start"], release: D, why: "" }, ["start", "no task is at work"]],
    ["limits with nothing to measure them beside", { timed: NO_RELEASE, setting: END }, { ...NOT_OWED, commit: B, is: "no-release", missed: ["start"] }, ["no last release"]],
    ["limits that were measured again", { timed: { is: "failed", commit: B, why: "measured-again" }, setting: END }, { ...NOT_OWED, commit: B, is: "failed", why: "measured-again" }, ["only once"]],
    ["a failure that is no time limit", { timed: { is: "failed", commit: B, why: "not-a-limit" }, setting: END }, { ...NOT_OWED, commit: B, is: "failed", why: "not-a-limit" }, ["no time limit"]],
    ["timed tests of which git does not say", { timed: NOT_KNOWN, setting: END }, { ...NOT_OWED, commit: B, is: "not-known" }, ["git"]],
  ],
  [["missed limits with no task at work", { timed: AGAIN, setting: END }], ["a run that is still to be read", { timed: UNREAD_RUN, setting: END }], ["a second measure that is still to be read", { timed: { ...UNREAD_RUN, again: ["start"] }, setting: END }]]);

describe("the commands of the timed tests", () => {
  const isNamed = (typed: string): boolean => isNamedForTheTimedTests(typed, { outputs: "/p/.bionic/state", commit: B });
  test("are those a tool names, to the letter, and each is kept as it is typed", () => {
    for (const typed of [FIRST_COMMAND, AGAIN_COMMAND]) expect([isNamed(typed), isOfTheTimedTests(typed), String(maskCommand({ raw: typed }))]).toEqual([true, true, typed]);
  });
  const others: Readonly<Record<string, string>> = {
    "one that writes its output nowhere": "tests/run.sh --timed", "one of another commit": FIRST_COMMAND.replace(short(B), short(C)), "one that writes elsewhere": FIRST_COMMAND.replace("/p/", "/q/"), "one with a command behind it": `${FIRST_COMMAND}; true`,
    "a measure with no limit": AGAIN_COMMAND.replace(" start land", ""), "a measure of a limit whose name does more": AGAIN_COMMAND.replace("start", "$(touch y)"), "a measure with an option": AGAIN_COMMAND.replace("start", "--all"),
    "a measure that writes over the first run's output": AGAIN_COMMAND.replace("again", "first"), "a measure of more spaces": AGAIN_COMMAND.replace(" start", "  start"),
  };
  for (const [what, typed] of Object.entries(others)) test(`are not ${what}`, () => expect(isNamed(typed)).toBe(false));
  test("name a folder with a space so that the shell reads it as one", () => {
    const outputs = "/my p/state";
    const made = stateOfTheTimedTests.decide({ ...TIMED, outputs });
    const command = made.is === "first" ? made.command : "";
    expect(command).toContain(`'${outputOfTheTimedTests(outputs, B, false)}'`);
    expect(isNamedForTheTimedTests(command, { outputs, commit: B })).toBe(true);
  });
});

describe("the runs of the timed tests that were read", () => {
  type Read = RunState["evidence"][number];
  const said: Omit<Read, "value"> = { step: 4, name: "timed-test-run", commit: B, file: null, failed: [], at: at(1) };
  const readOfThem = (...evidence: readonly Partial<Read>[]): readonly unknown[] => timedTestRunsOf({ evidence: evidence.map((one): Read => ({ ...said, value: "passed", ...one })) });
  test("are what the record says of each", () => {
    expect(readOfThem({}, { value: "limits-missed", failed: ["start"] }, { value: "other-failure" }, { value: "cleared" }, { value: "not-cleared", failed: ["start"] })).toEqual([
      { commit: B, passed: true, missed: [], isAgain: false }, { commit: B, passed: false, missed: ["start"], isAgain: false }, { commit: B, passed: false, missed: null, isAgain: false },
      { commit: B, passed: true, missed: [], isAgain: true }, { commit: B, passed: false, missed: ["start"], isAgain: true },
    ]);
  });
  test("are none of another test run, of no commit, or with a word nobody writes", () => expect(readOfThem({ name: "full-test-run" }, { commit: null }, { value: "fine" }, {})).toHaveLength(1));
});

// ---- what a run of the timed tests printed

/** One file of timed tests: its times, then what it says of its checks. */
const fileOf = (name: string, failed: number, ...times: readonly string[]): string => [...times.map((time) => `timed: ${time}`), `${name}: ${9 - failed}/9 passed, ${failed} failed  sections=2 setup=1`].join("\n");
const printedBy = (files: readonly string[], failed: number): string => `Gating suites:\n${files.join("\n")}\n──\nGating: ${files.length - failed} passed, ${failed} failed\nbionic test env: here\n`;
const WELL_OUTPUT = printedBy([fileOf("a.test.sh", 0, "start 9 10")], 0);
const REPORTED = { passed: false, failedBefore: false, again: null, printed: "" } as const;
/** What tests/run.sh prints where it starts no test: while an order of the user's stands, and on a commit whose proof is settled. */
const REFUSED = {
  order: "tests/run.sh: refused — the user's order stands: \"no tests today\" (given 2026-12-31). Nothing was run.\ntests/run.sh: only the user lifts it, in their own words; ask the user.\n",
  settled: "tests/run.sh: refused — the proof of 0123abcd is settled (green); a run nothing owes is the person's: session-poker.sh decisions put, by its parts.\ntests/run.sh: owed, and run: the follower's whole run, any run in a row's own tree. Nothing was run.\n",
} as const;
/** One that began, and ended with no count: a file's own line is all there is of it. */
const CUT_SHORT = fileOf("a.test.sh", 1, "start 11 10");
tried.add(resultOfTheTimedTests.name);
describe(resultOfTheTimedTests.name, () => {
  const { decide } = resultOfTheTimedTests;
  type Cases = Readonly<Record<string, readonly [Partial<Parameters<typeof decide>[0]>, ReturnType<typeof decide>]>>;
  const OTHER = { result: "other-failure", limits: [] } as const;
  const missed = (...limits: readonly string[]) => ({ result: "limits-missed", limits }) as const;
  const cases: Cases = {
    "a run that passed": [{ passed: true, printed: WELL_OUTPUT }, { result: "passed", limits: [] }],
    "a run that passed and judged some files only": [{ passed: true, printed: printedBy([fileOf("a.test.sh", 0, "start 9 10"), "b.test.sh"], 1) }, null],
    "a run that passed and judged none": [{ passed: true, printed: "Gating: 0 passed, 0 failed\n" }, null],
    "a run that passed and does not say how many it judged": [{ passed: true, printed: "tests/run.sh: not admitted\n" }, null],
    "a run that passed after one that failed there": [{ passed: true, failedBefore: true, printed: WELL_OUTPUT }, OTHER],
    "one limit that was missed": [{ printed: printedBy([fileOf("a.test.sh", 1, "start 10.47 10.4", "land 2 5")], 1) }, missed("start")],
    "limits missed in two files": [{ printed: printedBy([fileOf("a.test.sh", 1, "start 11 10"), fileOf("b.test.sh", 2, "land 5 <5", "walk 3.5 3")], 2) }, missed("start", "land", "walk")],
    "a limit met to the letter beside one that was missed": [{ printed: printedBy([fileOf("a.test.sh", 1, "start 10 10", "land 6 5")], 1) }, missed("land")],
    "a time that is no number, which meets no limit": [{ printed: printedBy([fileOf("a.test.sh", 1, "start none 10")], 1) }, missed("start")],
    "a check that failed beside a limit that was missed": [{ printed: printedBy([fileOf("a.test.sh", 2, "start 11 10")], 1) }, OTHER],
    "a check that failed and no limit": [{ printed: printedBy([fileOf("a.test.sh", 1, "start 9 10")], 1) }, OTHER],
    "a file that was cut short beside a limit that was missed": [{ printed: printedBy([fileOf("a.test.sh", 1, "start 11 10"), "timed: land 1 2"], 2) }, OTHER],
    "a limit that was not measured": [{ printed: `not measured: the machine was busy\n${printedBy([fileOf("a.test.sh", 1, "start 11 10")], 1)}` }, OTHER],
    "a limit whose name no command can take": [{ printed: printedBy([fileOf("a.test.sh", 1, "$(x) 11 10")], 1) }, OTHER],
    "a run that was ended before it counted its files": [{ printed: CUT_SHORT }, null],
    "a run that printed nothing": [{ printed: "" }, null],
    "a run the runner refused under an order of the user's": [{ printed: REFUSED.order }, null],
    "a run the runner refused on a settled commit": [{ printed: REFUSED.settled }, null],
  };
  for (const [what, [one, is]] of Object.entries(cases)) test(what, () => expect(decide({ ...REPORTED, ...one })).toEqual(is));

  const pairs = (limit: string, release: string, version: string, count = 5): readonly string[] => Array.from({ length: count }, (_, at) => [`${limit} ${release} last ${at + 1}`, `${limit} ${version} this ${at + 1}`]).flat();
  const both = printedBy([fileOf("a.test.sh", 0, ...pairs("start", "9 10", "9.5 10"), ...pairs("land", "4 <5", "4 <5"))], 0);
  const slow = printedBy([fileOf("a.test.sh", 0, ...pairs("start", "9 10", "9.5 10"), ...pairs("land", "4 <5", "5 <5"))], 0);
  const again = ["start", "land"];
  const measures: Cases = {
    "a second measure that meets every limit": [{ passed: true, again, printed: both }, { result: "cleared", limits: [] }],
    "one that misses a limit still": [{ passed: true, again, printed: slow }, { result: "not-cleared", limits: ["land"] }],
    "one that failed itself": [{ passed: false, again, printed: both }, { result: "not-cleared", limits: again }],
    "one that passed after one that failed": [{ passed: true, failedBefore: true, again, printed: both }, { result: "not-cleared", limits: again }],
    "one that left a limit out": [{ passed: true, again: [...again, "walk"], printed: both }, { result: "not-cleared", limits: ["walk"] }],
    "one of four pairs": [{ passed: true, again: ["start"], printed: printedBy([fileOf("a.test.sh", 0, ...pairs("start", "9 10", "9.5 10", 4))], 0) }, { result: "not-cleared", limits: ["start"] }],
    "one that gave no time in one pair": [{ passed: true, again, printed: both.replace("start 9.5 10 this 3", "start none 10 this 3") }, { result: "not-cleared", limits: ["start"] }],
    "one that judged nothing": [{ passed: true, again, printed: printedBy(["a.test.sh"], 1) }, null],
    "one the runner refused under an order of the user's": [{ again, printed: REFUSED.order }, null],
    "one the runner refused on a settled commit": [{ again, printed: REFUSED.settled }, null],
    "one that was ended before it counted its files": [{ again, printed: both.slice(0, both.indexOf("Gating: ")) }, null],
  };
  for (const [what, [one, is]] of Object.entries(measures)) test(what, () => expect(decide({ ...REPORTED, ...one })).toEqual(is));
  test("each limit of a second measure is judged by its own pairs", () => {
    expect(limitsMeasured({ passed: true, failedBefore: false, printed: slow, again }, again).map((one) => missedTimeLimitIsCleared.decide(one)?.least ?? null)).toEqual([null, 5]);
  });
});

const LIMIT = { bound: "at most", figure: 10, unit: "s" } as const;
const FOUND = { commit: B, command: FIRST_COMMAND, file: "/p/a.log", begunAt: at(10), endedAt: at(20), ran: { passed: true, failedBefore: false, again: null }, output: { at: at(20), printed: WELL_OUTPUT } } as const;
const LOST = { commit: B, command: FIRST_COMMAND, file: "/p/a.log", said: "" } as const;
const FAILED = { passed: false, failedBefore: false, again: null } as const;
rule(timedTestsHaveAResult, wordings["timed-tests-have-a-result"],
  [
    ["a run that wrote no file", { ...FOUND, output: null }, { ...LOST, why: "absent" }, [short(B), "/p/a.log", "not known", FIRST_COMMAND]],
    ["a file nobody can read", { ...FOUND, output: "not-read" }, { ...LOST, why: "not-read" }, ["cannot be read"]],
    ["a file written before the run", { ...FOUND, output: { ...FOUND.output, at: at(9) } }, { ...LOST, why: "other-time" }, ["while that run went on"]],
    ["a file changed after the run", { ...FOUND, output: { ...FOUND.output, at: at(21) } }, { ...LOST, why: "other-time" }, ["not known"]],
    ["a run that judged nothing", { ...FOUND, output: { at: at(20), printed: "" } }, { ...LOST, why: "not-counted" }, ["before it counted", "/p/a.log"]],
    ["a run that passed on a busy machine and judged nothing", { ...FOUND, output: { at: at(20), printed: printedBy(["a.test.sh"], 1) } }, { ...LOST, why: "judged-nothing" }, ["judged"]],
    ["a run the runner refused under an order of the user's", { ...FOUND, ran: FAILED, output: { at: at(20), printed: REFUSED.order } }, { ...LOST, why: "nothing-run", said: maskCommand({ raw: REFUSED.order.trimEnd() }) }, ["nothing was run", "the user's order stands", "ask the user", FIRST_COMMAND]],
    ["a run the runner refused on a settled commit", { ...FOUND, ran: FAILED, output: { at: at(20), printed: REFUSED.settled } }, { ...LOST, why: "nothing-run", said: maskCommand({ raw: REFUSED.settled.trimEnd() }) }, ["nothing was run", "is settled"]],
    ["a refusal that holds a secret", { ...FOUND, ran: FAILED, output: { at: at(20), printed: "tests/run.sh: Nothing was run. token=hunter2" } }, { ...LOST, why: "nothing-run", said: maskCommand({ raw: "tests/run.sh: Nothing was run. token=hunter2" }) }, ["[masked]"]],
    ["a run that was ended before it counted its files", { ...FOUND, ran: FAILED, output: { at: at(20), printed: CUT_SHORT } }, { ...LOST, why: "not-counted" }, ["before it counted"]],
    ["a run whose test says that nothing was run", { ...FOUND, ran: FAILED, output: { at: at(20), printed: `a check: Nothing was run.\n${CUT_SHORT}` } }, { ...LOST, why: "not-counted" }, ["before it counted"]],
  ],
  [["a file written as the run began", { ...FOUND, output: { ...FOUND.output, at: at(10) } }], ["a file written as it ended", FOUND], ["a run that failed and counted its files", { ...FOUND, ran: FAILED, output: { at: at(15), printed: printedBy(["a.test.sh"], 1) } }]]);

const pairsOf = (release: readonly number[], version: readonly number[], limit: MeasuredPair["limit"] = LIMIT): readonly MeasuredPair[] =>
  [...release.map((seconds, index) => ({ pair: index + 1, of: "last-release" as const, seconds, limit })), ...version.map((seconds, index) => ({ pair: index + 1, of: "this-version" as const, seconds, limit }))];
const FIVE = [9, 9, 9, 9, 9] as const;
const measured = (read: readonly MeasuredPair[], runPassed = true): { readonly limit: string; readonly runPassed: boolean; readonly measured: readonly MeasuredPair[] } => ({ limit: "start", runPassed, measured: read });
const WELL = { limit: "start", runFailed: false, isRead: true, least: 9, bound: 10, isUnder: false, isPast: false, releaseLeast: 9, releaseMissed: false, isSlower: false } as const;
const UNREAD = { ...WELL, isRead: false, least: 0, bound: 0, releaseLeast: 0 } as const;
rule(missedTimeLimitIsCleared, wordings["missed-time-limit-is-cleared"],
  [
    ["a limit missed in every pair", measured(pairsOf(FIVE, [11, 12, 10.5, 13, 11])), { ...WELL, least: 10.5, isPast: true, isSlower: true }, ["start", "10.5 s", "its limit of 10 s", "9 s"]],
    ["a limit that says under, met exactly", measured(pairsOf([10, 10, 10, 10, 10], [10, 11, 11, 11, 11], { ...LIMIT, bound: "under" })), { ...WELL, least: 10, isUnder: true, isPast: true, releaseLeast: 10, releaseMissed: true }, ["not under its limit of 10 s", "last release missed it too"]],
    ["a version more than a tenth slower than the last release, inside its limit", measured(pairsOf([8, 9, 9, 9, 9], [9, 9, 9, 9, 9])), { ...WELL, releaseLeast: 8, isSlower: true }, ["more than a tenth", "8 s"]],
    ["fewer than five whole pairs", measured(pairsOf(FIVE, [9, 9, 9, 9])), UNREAD, ["start", "five whole pairs"]],
    ["a reading that gave no time", measured(pairsOf(FIVE, FIVE).map((one) => (one.pair === 3 ? { ...one, seconds: null } : one))), UNREAD, ["five whole pairs"]],
    ["a pair that was read twice", measured([...pairsOf(FIVE, FIVE), { pair: 1, of: "this-version", seconds: 1, limit: LIMIT }]), UNREAD, ["five whole pairs"]],
    ["a pair that was read twice, once with no time", measured([...pairsOf(FIVE, FIVE), { pair: 1, of: "this-version", seconds: null, limit: LIMIT }]), UNREAD, ["five whole pairs"]],
    ["a run that failed itself, whatever it measured", measured(pairsOf(FIVE, FIVE), false), { ...WELL, runFailed: true }, ["start", "failed"]],
    ["a limit that was not read", measured(pairsOf(FIVE, FIVE, null)), UNREAD, ["start"]],
  ],
  [
    ["a limit met to the letter", measured(pairsOf([10, 10, 10, 10, 10], [10, 11, 11, 11, 11]))],
    ["a limit met at least once in five pairs", measured(pairsOf(FIVE, [30, 30, 9.9, 30, 30]))],
    ["a version slower by a tenth and no more", measured(pairsOf([9, 9, 9, 9, 9], [9.9, 12, 12, 12, 12]))],
    ["five pairs beside a sixth, which is not asked for", measured([...pairsOf(FIVE, FIVE), { pair: 6, of: "this-version", seconds: 99, limit: LIMIT }])],
  ]);

// ---- what a run that is due holds back

const DUE = due("landings", 2);
const NOT_DUE: FullTestRunDue = { due: false, why: "later" };
const NO_TIMED: TimedTests = { is: "none" };
rule(noStartWhileAFullTestRunIsDue, wordings["no-start-while-a-full-test-run-is-due"],
  [
    ["a start once enough has landed", { due: DUE, timed: NO_TIMED }, { run: "full", commit: C, landed: 2 }, [short(C), "2", "full test run"]],
    ["a start while a full test run is under way", { due: { due: false, why: "under-way" }, timed: NO_TIMED }, { run: "under-way", commit: "", landed: 0 }, ["under way"]],
    ["a start while the timed tests are to run", { due: NOT_DUE, timed: FIRST }, { run: "first", commit: B, landed: 0 }, [short(B), "timed tests"]],
    ["a start while missed limits are to be measured again", { due: NOT_DUE, timed: AGAIN }, { run: "again", commit: B, landed: 0 }, [short(B), "time limit"]],
    ["a start while the timed tests are running", { due: NOT_DUE, timed: { is: "under-way", commit: B } }, { run: "under-way", commit: B, landed: 0 }, ["under way"]],
    ["a start while git cannot be asked whether a run is under way", { due: { due: "not-asked", why: "git timed out" }, timed: NO_TIMED }, { run: "not-known", why: "git timed out" }, ["may be under way", "git timed out"]],
  ],
  [
    ["a start before enough has landed", { due: NOT_DUE, timed: NO_TIMED }],
    ["a start where the run is due only since nothing else was to do", { due: due("nothing-else", 1), timed: NO_TIMED }],
    ["a start while timed tests are due or running, where the plan has no full test run", { due: { due: false, why: "never" }, timed: FIRST }],
    ["a start while timed tests are running, where the plan has no full test run", { due: { due: false, why: "never" }, timed: { is: "under-way", commit: B } }],
    ["a start while the timed tests wait for the build", { due: NOT_DUE, timed: { ...FIRST, now: false } }],
    ["a start after timed tests that failed, for their fix", { due: NOT_DUE, timed: { is: "failed", commit: B, why: "measured-again" } }],
    ["a start where it is not known whether a run is due", { due: { due: "not-known" }, timed: NO_TIMED }],
  ]);

describe("the work under way", () => {
  const ended = { is: "ended", at: at(5) } as const;
  const agentOf = (name: string, more: Partial<AgentEntry> = {}): AgentEntry => ({
    at: at(1), agentCall: idOf("tool-call", `call-${name}`), name, role: "bionic:implementor", run: idOf("run", "wave-7"), task: T1, worktree: null, brief: null, joined: null, state: { is: "working" },
    moreTime: [], moreFiles: [], takenOver: [], ...more,
  });
  const none = { tasks: new Map() };
  test("is of each open agent that writes, with a task or without", () => {
    expect(workUnderWay(none, [agentOf("ada"), agentOf("bob", { task: null }), agentOf("cleo", { role: "bionic:critic" })])).toEqual({ atWork: ["ada", "bob"], ended: [] });
  });
  test("is left by the last agent of a task that none is at any more", () => {
    expect(workUnderWay(none, [agentOf("ada", { state: ended }), agentOf("bob", { state: ended }), agentOf("cleo", { state: ended, task: null })])).toEqual({ atWork: [], ended: ["bob"] });
    expect(workUnderWay(none, [agentOf("ada", { state: ended }), agentOf("bob")])).toEqual({ atWork: ["bob"], ended: [] });
  });
  test("is none of a task that is over", () => {
    const over: RunState["tasks"] = new Map([[T1, { is: "landed", landed: { at: at(6), task: T1, commit: A, how: "queue" } }], [T2, { is: "dropped", dropped: { at: at(6), task: T2, reason: "no", direction: null } }]]);
    expect(workUnderWay({ tasks: over }, [agentOf("ada"), agentOf("bob", { task: T2, state: ended }), agentOf("cleo", { task: T3 })])).toEqual({ atWork: ["cleo"], ended: [] });
  });
});
rule(fullTestRunWaitsForWorkUnderWay, wordings["full-test-run-waits-for-work-under-way"],
  [
    ["a run with agents at work", { due: DUE, timed: NO_TIMED, work: { atWork: ["ada", "bob"], ended: [] } }, { commit: C, atWork: ["ada", "bob"], ended: [], isRead: true }, [short(C), "ada, bob"]],
    ["a run with work that waits to land", { due: DUE, timed: NO_TIMED, work: { atWork: [], ended: ["cleo"] } }, { commit: C, atWork: [], ended: ["cleo"], isRead: true }, ["cleo", "land"]],
    ["a run with both", { due: DUE, timed: NO_TIMED, work: { atWork: ["ada"], ended: ["cleo"] } }, { commit: C, atWork: ["ada"], ended: ["cleo"], isRead: true }, ["ada", "cleo"]],
    ["a run where it cannot be read who is at work", { due: DUE, timed: NO_TIMED, work: null }, { commit: C, atWork: [], ended: [], isRead: false }, ["could not be read"]],
    ["the timed tests, which are to run alone", { due: NOT_DUE, timed: FIRST, work: { atWork: ["ada"], ended: [] } }, { commit: B, atWork: ["ada"], ended: [], isRead: true }, [short(B), "ada"]],
  ],
  [
    ["a run with nobody at work", { due: DUE, timed: NO_TIMED, work: { atWork: [], ended: [] } }],
    ["work under way where no run is due", { due: NOT_DUE, timed: NO_TIMED, work: { atWork: ["ada"], ended: [] } }],
    ["work under way where a run is under way already", { due: { due: false, why: "under-way" }, timed: NO_TIMED, work: { atWork: ["ada"], ended: [] } }],
  ]);

const THREE: FollowedBranch = { ...BRANCH, setting: { when: "after-landings", count: 3 } };
rule(noStartPastTheNextFullTestRun, wordings["no-start-past-the-next-full-test-run"],
  [
    ["a start where what landed and what is at work fill the count", { branch: THREE, task: T1, open: [T2] }, { task: "T1", count: 3, landed: 2, open: ["T2"] }, ["T1", "3", "2", "T2"]],
    ["a start where work alone fills the count", { branch: { ...THREE, setting: { when: "after-landings", count: 2 }, said: [ran(C, [])] }, task: T1, open: [T2, T3] }, { task: "T1", count: 2, landed: 0, open: ["T2", "T3"] }, ["T2, T3"]],
    ["a start where the work at hand fills the count, though the branch's head could not be read", { branch: { ...THREE, head: null }, task: T1, open: [T2, T3, idOf("task", "T4")] }, { task: "T1", count: 3, landed: 0, open: ["T2", "T3", "T4"] }, ["T4"]],
  ],
  [
    ["a start with a place left", { branch: THREE, task: T1, open: [] }],
    ["another agent for a task that has its place", { branch: THREE, task: T2, open: [T2] }],
    ["landings of prose alone, which take no place", { branch: { ...THREE, said: [ran(A, [{ commit: B, changes: "prose" }, { commit: C, changes: "prose" }])] }, task: T1, open: [T2] }],
    ["a project with no full test run", { branch: { ...THREE, command: null }, task: T1, open: [T2] }],
    ["a plan that has it run at the end", { branch: { ...THREE, setting: { when: "end" } }, task: T1, open: [T2, T3] }],
    ["a run that is not building", { branch: { ...THREE, planIsApproved: false }, task: T1, open: [T2] }],
    ["a start the run that is due holds back already", { branch: BRANCH, task: T1, open: [T2] }],
    ["a branch whose landings git did not list", { branch: { ...THREE, said: [ran(A, "not-read", false)] }, task: T1, open: [T2, T3, idOf("task", "T4")] }],
    ["such a branch where a full test run is due for want of other work", { branch: { ...THREE, ...QUIET, said: [ran(A, "not-read", false)] }, task: T1, open: [T2, T3, idOf("task", "T4")] }],
  ]);

describe("the places before the next full test run", () => {
  const places = (branch: FollowedBranch, ...open: readonly TaskId[]): ReturnType<typeof placesBeforeTheNextFullTestRun> => placesBeforeTheNextFullTestRun({ branch, open });
  const TEN: FollowedBranch = { ...BRANCH, setting: { when: "after-landings", count: 10 } };
  test("are what the landings since the last one and the tasks at work leave of the plan's count", () => {
    expect(places(TEN)).toEqual({ count: 10, landed: 2, free: 8 });
    expect(places(TEN, T1, T2, T3)).toEqual({ count: 10, landed: 2, free: 5 });
  });
  test("are as many where a run is due only since nothing else was to do", () => expect(places({ ...TEN, ...QUIET })).toEqual({ count: 10, landed: 2, free: 8 }));
  test("are never less than none", () => expect(places(THREE, T1, T2, T3)).toEqual({ count: 3, landed: 2, free: 0 }));
  test("are not counted where nothing limits them, or where the run that is due holds every start", () => {
    for (const branch of [{ ...TEN, setting: { when: "end" } }, { ...TEN, setting: { when: "never" } }, BRANCH, { ...TEN, underWay: true }, { ...TEN, planIsApproved: false }] as const) expect(places(branch, T1)).toBeNull();
  });
});

rule(fullTestRunIsTold, wordings["full-test-run-is-told"],
  [
    ["a full test run that is due", { due: DUE, timed: NO_TIMED }, { run: "full", commit: C, command: COMMAND }, [short(C), COMMAND]],
    ["one that is due since nothing else is to do", { due: due("nothing-else", 1), timed: NO_TIMED }, { run: "full", commit: C, command: COMMAND }, [COMMAND]],
    ["timed tests that are to run", { due: NOT_DUE, timed: FIRST }, { run: "first", commit: B, command: FIRST.command }, [FIRST.command, short(B)]],
    ["limits that are to be measured again", { due: NOT_DUE, timed: AGAIN }, { run: "again", commit: B, command: AGAIN.command }, [AGAIN.command]],
  ],
  [["nothing that is due", { due: NOT_DUE, timed: NO_TIMED }], ["timed tests that wait", { due: NOT_DUE, timed: { ...FIRST, now: false } }], ["a run that is under way", { due: { due: false, why: "under-way" }, timed: NO_TIMED }]]);

// ---- all of them

test("every rule of this part has its cases", () =>
  expect([...mergeRules, ...fullTestRunRules, ...timedTestRules].map(({ name }) => String(name)).filter((name) => !tried.has(name))).toEqual([]));
