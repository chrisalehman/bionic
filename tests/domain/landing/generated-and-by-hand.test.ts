// How a landing ends that does not go through by itself: a merge that stops only on files a command makes, a landing made by hand, a merge
// somebody made with git, and the copy of the working branch at the code host. For each rule what it speaks on and what it lets pass,
// and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { byHandRules, landingByHandLeavesItsReason, landingByHandSaysItsTaskReady, landingByHandWaitsForNone, mergeByHandLandsItsTasks, testsNamedByHandPassedInTheWork } from "../../../payload/ts/domain/landing/by-hand.ts";
import { stateOfALanding } from "../../../payload/ts/domain/landing/check.ts";
import { codeHostRules, copyAtTheCodeHostIsTold, noLandingWhileTheCodeHostIsBehind } from "../../../payload/ts/domain/landing/code-host.ts";
import { generatedFileIsMadeAgain, generatedFileRules, generatedFilesAreToBeMadeAgain, mergeChangesOnlyGeneratedFiles, unfinishedMergeOfALanding } from "../../../payload/ts/domain/landing/generated-files.ts";
import { landingMergeIsMade } from "../../../payload/ts/domain/landing/merge.ts";
import { landingQueueOf } from "../../../payload/ts/domain/landing/queue.ts";
import type { CodeHostCopy, MergeStatus } from "../../../payload/ts/domain/landing/types.ts";
import { stateOf } from "../../../payload/ts/domain/run/state.ts";
import type { RunState, TaskState } from "../../../payload/ts/domain/run/types.ts";
import type { RunEntry } from "../../../payload/ts/formats/records/run-record.ts";
import { wordings } from "../../../payload/ts/messages/rules/landing.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

const commit = (letter: string): ReturnType<typeof idOf<"commit">> => idOf("commit", letter.repeat(40));
const [A, B, C, D, MERGED] = [commit("a"), commit("b"), commit("c"), commit("d"), commit("e")];
const short = (one: string): string => one.slice(0, 12);
const T1 = idOf("task", "T1");
const T2 = idOf("task", "T2");
const TREE = idOf("worktree", "tree-T1");

type Said = RunEntry["entry"];
const head = { core: { pid: 1, startedAt: at(0) }, session: idOf("session", "s1") };
/** A run of these entries, one second after another. */
const runOf = (...said: readonly Said[]): RunState => stateOf({
  run: idOf("run", "payments"), replyUses: new Map(), entries: said.map((entry, index) => ({ ...head, at: at(index + 1), call: null, override: null, entry })),
  begun: { ...head, at: at(0), bionic: "3.0.0", plan: "/shop/plan.md", project: "/shop", recordFolder: "/shop/record", beginsAgain: false },
});
const started = (task: typeof T1): Said => ({ kind: "task-started", task, worktree: idOf("worktree", `tree-${task}`) });
const ready = (task: typeof T1, of = A): Said => ({ kind: "task-ready", task, commit: of });
const taskIn = (run: RunState, task = T1): TaskState => run.tasks.get(task) ?? { is: "pending" };

// ---- a merge that stops only on files a command makes

const FOLDER = "/p/.bionic/landing/1";
const ROWS = { path: "rows.tsv", madeBy: "bun tools/rows.ts" } as const;
const PAGE = { path: "docs/page.md", madeBy: "bash render.sh" } as const;
const stopped = (...conflicts: Extract<MergeStatus, { readonly underWay: true }>["conflicts"]): MergeStatus => ({ underWay: true, conflicts });
const MERGE = { task: T1, branch: "work", folder: FOLDER } as const;

rule(generatedFilesAreToBeMadeAgain, wordings["generated-files-are-to-be-made-again"],
  [
    ["a merge whose one conflict is in such a file", { ...MERGE, left: stopped(ROWS) }, { task: "T1", branch: "work", folder: FOLDER, files: ["rows.tsv"], commands: [ROWS.madeBy] }, ["T1", "work", FOLDER, "rows.tsv: bun tools/rows.ts"]],
    ["one with several, each with its own command", { ...MERGE, left: stopped(ROWS, PAGE) }, { task: "T1", branch: "work", folder: FOLDER, files: ["rows.tsv", "docs/page.md"], commands: [ROWS.madeBy, PAGE.madeBy] },
      ["rows.tsv: bun tools/rows.ts\n", "docs/page.md: bash render.sh"]],
  ],
  [
    ["a merge with a conflict in another file too", { ...MERGE, left: stopped(ROWS, { path: "a.ts", madeBy: null }) }],
    ["a merge that stopped with no file to name", { ...MERGE, left: stopped() }],
    ["a merge that is over", { ...MERGE, left: { underWay: false } }],
  ]);
describe("a merge that stopped", () => {
  const spoken = (left: MergeStatus): readonly string[] => [
    ...(landingMergeIsMade.decide({ task: T1, branch: "work", head: B, ending: { ending: "refused", printed: { raw: "stopped" } }, left }) === null ? [] : ["ended"]),
    ...(generatedFilesAreToBeMadeAgain.decide({ ...MERGE, left }) === null ? [] : ["left unfinished"]),
  ];
  const cases: readonly (readonly [string, MergeStatus, string])[] = [
    ["on generated files alone is left unfinished", stopped(ROWS, PAGE), "left unfinished"],
    ["on one other file beside them is ended", stopped(ROWS, { path: "a.ts", madeBy: null }), "ended"],
    ["on other files alone is ended", stopped({ path: "a.ts", madeBy: null }), "ended"],
    ["with no conflict is ended", stopped(), "ended"],
    ["before it began is ended", { underWay: false }, "ended"],
  ];
  for (const [what, left, is] of cases) test(`${what}, and never both`, () => expect(spoken(left)).toEqual([is]));
});

describe(unfinishedMergeOfALanding.name, () => {
  tried.add(unfinishedMergeOfALanding.name);
  const at2nd = { left: stopped(ROWS), of: { base: B, joins: A }, head: B, ready: A } as const;
  const { decide } = unfinishedMergeOfALanding;
  test("is finished where it is of the two commits a landing would join now", () => expect(decide(at2nd)).toBe("to-finish"));
  test("is begun again once the working branch has another commit", () => expect(decide({ ...at2nd, head: C })).toBe("begin-again"));
  test("is begun again once the task has another commit", () => expect(decide({ ...at2nd, ready: C })).toBe("begin-again"));
  test("is begun again where git does not say what it joins", () => expect(decide({ ...at2nd, of: null })).toBe("begin-again"));
  test("is begun again where a conflict is in a file nothing makes", () => expect(decide({ ...at2nd, left: stopped(ROWS, { path: "a.ts", madeBy: null }) })).toBe("begin-again"));
  test("is begun again where it has no conflict", () => expect(decide({ ...at2nd, left: stopped() })).toBe("begin-again"));
  test("is none where no merge is under way", () => expect(decide({ ...at2nd, left: { underWay: false } })).toBe("none"));
});

const AGAIN = { task: T1, folder: FOLDER, conflicts: [ROWS, PAGE] } as const;
rule(mergeChangesOnlyGeneratedFiles, wordings["merge-changes-only-generated-files"],
  [
    ["another file that was changed since the merge stopped", { ...AGAIN, changed: ["rows.tsv", "src/a.ts"] }, { task: "T1", folder: FOLDER, others: ["src/a.ts"], isKnown: true }, ["T1", FOLDER, "src/a.ts"]],
    ["another file where none was made again", { ...AGAIN, changed: ["src/a.ts", "new.txt"] }, { task: "T1", folder: FOLDER, others: ["src/a.ts", "new.txt"], isKnown: true }, ["src/a.ts, new.txt"]],
    ["a file a command makes too, where the merge did not stop on it", { ...AGAIN, conflicts: [ROWS], changed: ["rows.tsv", "docs/page.md"] }, { task: "T1", folder: FOLDER, others: ["docs/page.md"], isKnown: true }, ["docs/page.md", "worktree"]],
    ["a file of that name in another folder", { ...AGAIN, changed: ["docs/rows.tsv"] }, { task: "T1", folder: FOLDER, others: ["docs/rows.tsv"], isKnown: true }, ["docs/rows.tsv"]],
    ["a tree git could not compare", { ...AGAIN, changed: null }, { task: "T1", folder: FOLDER, others: [], isKnown: false }, ["T1", FOLDER, "git could not say"]],
  ],
  [["those files alone", { ...AGAIN, changed: ["docs/page.md", "rows.tsv"] }], ["one of them, where the other was made as it stood", { ...AGAIN, changed: ["rows.tsv"] }]]);

const MARKED = "one\n<<<<<<< HEAD\ntwo\n=======\nthree\n>>>>>>> abc\n";
const holds = (path: typeof ROWS | typeof PAGE, text: string | null) => ({ ...path, text: text === null ? null : { raw: text } });
const made = (rows: string | null, page: string | null = "page\n") => ({ task: T1, folder: FOLDER, files: [holds(ROWS, rows), holds(PAGE, page)] });
const marked = { task: "T1", folder: FOLDER, missing: [], marked: ["rows.tsv"], commands: [ROWS.madeBy] } as const;
rule(generatedFileIsMadeAgain, wordings["generated-file-is-made-again"],
  [
    ["a file that is not there", made(null), { task: "T1", folder: FOLDER, missing: ["rows.tsv"], marked: [], commands: [ROWS.madeBy] }, ["T1", FOLDER, "rows.tsv", "not there", ROWS.madeBy]],
    ["a file as git left it", made(MARKED), marked, ["rows.tsv", "marks", ROWS.madeBy]],
    ["one whose first mark alone is left", made("<<<<<<< HEAD\ntwo\n"), marked, []],
    ["one whose last mark alone is left", made("two\n>>>>>>> abc"), marked, []],
    ["one with the ends of lines of another system", made(MARKED.replaceAll("\n", "\r\n")), marked, []],
    ["one whose marks have no name", made("<<<<<<<\r\na\n>>>>>>>\n"), marked, []],
    ["one whose marks a setting of git made longer", made("<<<<<<<<<< HEAD\na\n"), marked, []],
    ["one that is there beside one that is not", made(MARKED, null), { task: "T1", folder: FOLDER, missing: ["docs/page.md"], marked: ["rows.tsv"], commands: [ROWS.madeBy, PAGE.madeBy] }, ["docs/page.md", "rows.tsv", PAGE.madeBy]],
  ],
  [
    ["files that were made again", made("one\ntwo\n")],
    ["a file that was made with nothing in it", made("")],
    ["a heading with a line of = under it", made("Title\n=======\n")],
    ["such marks within a line, and shorter ones", made("a <<<<<<< b\n<<<<<< c\n>> d\n")],
  ]);
test("one command that makes two files is told once", () =>
  expect(generatedFileIsMadeAgain.decide({ task: T1, folder: FOLDER, files: [{ ...ROWS, text: null }, { path: "more.tsv", madeBy: ROWS.madeBy, text: null }] })?.commands).toEqual([ROWS.madeBy]));

// ---- a landing by hand

describe(landingByHandSaysItsTaskReady.name, () => {
  tried.add(landingByHandSaysItsTaskReady.name);
  const entries = (state: TaskState, of = A): readonly Said[] => landingByHandSaysItsTaskReady.decide({ task: T1, state, worktree: TREE, commit: of });
  const START: Said = { kind: "task-started", task: T1, worktree: TREE };
  test("starts a task no agent was started for, and says it ready", () => expect(entries({ is: "pending" })).toEqual([START, ready(T1)]));
  test("says a task at work ready", () => expect(entries(taskIn(runOf(started(T1))))).toEqual([ready(T1)]));
  test("says a task ready that came back", () => expect(entries(taskIn(runOf(started(T1), ready(T1), { kind: "landing-returned", task: T1, reason: "a check failed", direction: null })))).toEqual([ready(T1)]));
  test("says one ready again that waits with another commit", () => expect(entries(taskIn(runOf(started(T1), ready(T1, C))))).toEqual([ready(T1)]));
  test("adds nothing for one that waits with this commit", () => expect(entries(taskIn(runOf(started(T1), ready(T1))))).toEqual([]));
  for (const [what, over] of [["landed", { kind: "landed", task: T1, commit: A, how: "queue" }], ["was dropped", { kind: "task-dropped", task: T1, reason: "not needed", direction: null }]] as const satisfies readonly (readonly [string, Said])[]) {
    test(`adds nothing for one that ${what}, of which another rule speaks`, () => expect(entries(taskIn(runOf(started(T1), over)))).toEqual([]));
  }
  test("leaves each task it speaks of waiting to land with this commit", () => {
    for (const before of [[], [started(T1)], [started(T1), ready(T1, C)]]) {
      const after = runOf(...before, ...entries(taskIn(runOf(...before))));
      expect(after.notCounted).toEqual([]);
      expect(landingQueueOf(after).map(({ task, worktree, ready: { commit: of } }) => ({ task, worktree, of }))).toEqual([{ task: T1, worktree: TREE, of: A }]);
    }
  });
});

describe(landingByHandWaitsForNone.name, () => {
  tried.add(landingByHandWaitsForNone.name);
  const queue = landingQueueOf(runOf(started(T1), started(T2), ready(T2, C), ready(T1)));
  const own = landingByHandWaitsForNone.decide({ queue, task: T1 });
  test("takes the task alone, so that it is merged though another waits before it", () => {
    expect(stateOfALanding.decide({ queue, task: T1, head: B, joins: null })).toEqual({ is: "waits", behind: [T2] });
    expect(own.map(({ task }) => task)).toEqual([T1]);
    expect(stateOfALanding.decide({ queue: own, task: T1, head: B, joins: null })).toEqual({ is: "to-prepare", because: "first" });
  });
  test("has nothing to land once the task was taken out of the queue", () =>
    expect(stateOfALanding.decide({ queue: landingByHandWaitsForNone.decide({ queue, task: idOf("task", "T3") }), task: idOf("task", "T3"), head: B, joins: null })).toEqual({ is: "not-queued" }));
});

const NAMED = { task: T1, branch: "wt/T1", passedAt: "a1b2" } as const;
rule(testsNamedByHandPassedInTheWork, wordings["tests-named-by-hand-passed-in-the-work"],
  [
    ["tests that passed at a commit of another branch", { ...NAMED, isHeld: false }, { task: "T1", branch: "wt/T1", passedAt: "a1b2", isThere: true }, ["T1", "wt/T1", "a1b2"]],
    ["tests that passed at what is no commit", { ...NAMED, isHeld: null }, { task: "T1", branch: "wt/T1", passedAt: "a1b2", isThere: false }, ["a1b2", "no commit"]],
  ],
  [["tests that passed at a commit the branch holds", { ...NAMED, isHeld: true }]]);

describe(landingByHandLeavesItsReason.name, () => {
  tried.add(landingByHandLeavesItsReason.name);
  const { decide } = landingByHandLeavesItsReason;
  const landed = { kind: "landed", task: T1, commit: MERGED, how: "by-hand" } as const;
  test("adds what was done and why beside the entry of the landing, and whose word it was done on", () => {
    for (const direction of [null, { how: "permission-prompt", call: idOf("tool-call", "toolu_1") }] as const) {
      expect(decide({ landed, why: "the agent is gone", direction })).toEqual({ kind: "manual-action", action: "land T1", reason: "the agent is gone", direction });
    }
  });
  test("adds nothing where nothing landed", () => expect(decide({ landed: null, why: "the agent is gone", direction: null })).toBeNull());
});

// ---- a merge somebody made with git

describe(mergeByHandLandsItsTasks.name, () => {
  tried.add(mergeByHandLandsItsTasks.name);
  const { decide } = mergeByHandLandsItsTasks;
  const MINE = { task: T1, hasLanded: false, holdsReadyWork: false, made: [A] } as const;
  const MERGE_OF = { head: MERGED, isLanding: false, brought: [MERGED, D, A], tasks: [MINE] } as const;
  const landed = (task: typeof T1) => ({ kind: "landed", task, commit: MERGED, how: "by-hand" }) as const;
  test("lands the task whose commit the branch got", () => expect(decide(MERGE_OF)).toEqual([landed(T1)]));
  test("lands one that waited, whose commit the branch holds already", () => expect(decide({ ...MERGE_OF, brought: [MERGED], tasks: [{ ...MINE, holdsReadyWork: true }] })).toEqual([landed(T1)]));
  test("lands one that waited, though git did not say what the branch got", () => expect(decide({ ...MERGE_OF, brought: null, tasks: [{ ...MINE, holdsReadyWork: true }] })).toEqual([landed(T1)]));
  test("lands each task whose work one merge brought, and no other beside them", () => {
    const tasks = [{ ...MINE, holdsReadyWork: true }, { ...MINE, task: idOf("task", "T3"), made: [B] }, { ...MINE, task: T2, made: [B, D] }];
    expect(decide({ ...MERGE_OF, tasks })).toEqual([landed(T1), landed(T2)]);
  });
  const not: readonly (readonly [string, Parameters<typeof decide>[0]])[] = [
    ["of whose commits the branch got none", { ...MERGE_OF, brought: [MERGED, D] }],
    ["whose worktree made no commit", { ...MERGE_OF, tasks: [{ ...MINE, made: [] }] }],
    ["where git did not say what the branch got", { ...MERGE_OF, brought: null }],
    ["that landed already", { ...MERGE_OF, tasks: [{ ...MINE, hasLanded: true }] }],
    ["that landed already and waited with work the branch holds", { ...MERGE_OF, tasks: [{ ...MINE, hasLanded: true, holdsReadyWork: true }] }],
    ["where the head is that of a landing", { ...MERGE_OF, isLanding: true }],
    ["that waits, where the head is that of a landing", { ...MERGE_OF, isLanding: true, tasks: [{ ...MINE, holdsReadyWork: true }] }],
  ];
  for (const [what, one] of not) test(`lands no task ${what}`, () => expect(decide(one)).toEqual([]));
  test("is counted in the run, and a second entry for it counts for nothing", () => {
    const run = runOf(started(T1), landed(T1), landed(T1));
    expect(taskIn(run)).toMatchObject({ is: "landed", landed: { commit: MERGED } });
    expect(run.notCounted.map(({ why }) => why)).toEqual(["stands-already"]);
  });
});

// ---- the copy at the code host

const COPY: CodeHostCopy = { branch: "work", here: C, there: B, readAt: at(9) };
const LEVEL: CodeHostCopy = { ...COPY, there: C };
const PUSH = "git push origin refs/heads/work:refs/heads/work";
rule(copyAtTheCodeHostIsTold, wordings["copy-at-the-code-host-is-told"],
  [
    ["a branch whose copy is behind", { copy: COPY, remote: "origin" }, { branch: "work", here: C, there: B, command: PUSH }, ["work", short(C), short(B), PUSH]],
    ["a branch the code host does not have yet", { copy: { ...COPY, there: null }, remote: "origin" }, { branch: "work", here: C, there: "", command: PUSH }, ["work", "has no such branch", PUSH]],
    ["a branch and a remote whose names the shell would read otherwise", { copy: { ...COPY, branch: "a;b" }, remote: "my host" }, { branch: "a;b", here: C, there: B, command: "git push 'my host' 'refs/heads/a;b:refs/heads/a;b'" }, ["'my host'"]],
  ],
  [["a copy that is level", { copy: LEVEL, remote: "origin" }], ["a project with no code host", { copy: null, remote: "origin" }]]);
test("the push that is told is never forced and names one branch alone", () => {
  for (const branch of ["work", "+work", "-f", "a b"]) {
    const command = copyAtTheCodeHostIsTold.decide({ copy: { ...COPY, branch }, remote: "origin" })?.command ?? "";
    expect(command).toContain(`refs/heads/${branch}:refs/heads/${branch}`);
    expect(command).not.toMatch(/ -|\s'?\+|--|\*/);
  }
});
rule(noLandingWhileTheCodeHostIsBehind, wordings["no-landing-while-the-code-host-is-behind"],
  [
    ["the next landing while the copy is behind", { task: T2, branch: "work", copy: COPY }, { task: "T2", branch: "work", here: C, there: B, isRead: true }, ["T2", "work", short(C), short(B)]],
    ["the next landing where the copy could not be read", { task: T2, branch: "work", copy: "not-read" }, { task: "T2", branch: "work", here: "", there: "", isRead: false }, ["T2", "work", "could not be read"]],
  ],
  [
    ["a copy that is level", { task: T2, branch: "work", copy: LEVEL }],
    ["a branch the code host never had", { task: T2, branch: "work", copy: { ...COPY, there: null } }],
    ["a project with no code host", { task: T2, branch: "work", copy: null }],
  ]);

// ---- all of them

test("every rule of this part has its cases", () =>
  expect([...generatedFileRules, ...byHandRules, ...codeHostRules].map(({ name }) => String(name)).filter((name) => !tried.has(name))).toEqual([]));

describe("the places of the shell", () => {
  const places = placesOf("landing");
  test("every place of the module has what carries it", () => {
    expect(places.length).toBeGreaterThan(210);
    expect(faultsIn(places, allRules)).toEqual([]);
  });
  test("one that is carried by nothing, or by what is no rule, would be told", () => {
    const [place] = places;
    if (place === undefined) throw new Error("the list has no place");
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn([{ ...place, carriedBy }], allRules)).toHaveLength(1);
  });
});
