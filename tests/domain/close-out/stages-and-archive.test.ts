// The end of a run: the one call that closes it out, the stages it goes through and what each must find, what it leaves for people, the page
// another session goes on from, and the opening of an ended run again. For each rule what it speaks on and what it lets pass, and the
// places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { SessionId } from "../../../payload/ts/core/ids.ts";
import { maskPage } from "../../../payload/ts/core/mask.ts";
import type { HeldAgent } from "../../../payload/ts/domain/agents/entries.ts";
import type { AgentEntry, Liveness } from "../../../payload/ts/domain/agents/types.ts";
import {
  archiveGoesWhereItWasApproved, archiveIsOfThisProject, archiveOverwritesNothing, filesTheArchiveTakes, type FileOfARun, type RunToArchive, waveAnEpicWaitsFor,
} from "../../../payload/ts/domain/close-out/archive.ts";
import {
  closeOutBeginsAtTheReleaseStep, closeOutFollowsTheMerge, closeOutLeavesNoCriterionOwed, closeOutWaitsForAgentsAtWork, deploymentIsToldWhereOneIsOwed, type MergeToFind, standingInstructionHasAHome,
} from "../../../payload/ts/domain/close-out/before.ts";
import { type ClaimedCall, closeOutIsOver, closeOutOfARun, countOfTheNextCall, oneCloseOutAtATime, type RunAtItsEnd, stageOfACloseOut, STAGES } from "../../../payload/ts/domain/close-out/calls.ts";
import {
  changesOfAContinuation, continuationIsWrittenByItsTask, continuationNamesACommit, deferralsOfARun, marksLeftInAContinuation, reviewsTheEntryLeavesOut, rowOfAWave, type SectionToHold, waveCanBeListed,
} from "../../../payload/ts/domain/close-out/continuation.ts";
import { branchesOfEndedTasks, closeOutWaitsForItsTag, type ReleaseTag, tagOfARelease, type TagToSet, tasksTheMergeEnds } from "../../../payload/ts/domain/close-out/ending.ts";
import {
  handoffHasAPlaceOfItsOwn, handoffLeadsToARun, handoffNamesTheRunsStep, findingNamesItsSource, handoffResumesNothing, HANDOFF_HEADINGS, itemsOfAHandoff, linesOfASummary, nameOfAHandoff, pageOfAHandoff,
} from "../../../payload/ts/domain/close-out/handoff.ts";
import { type HostIssue, issueIsLeftToAPerson, issuesOfARelease, whatIsDoneOnAnIssue } from "../../../payload/ts/domain/close-out/issues.ts";
import { documentIsALastingOne, placeOfALastingDocument } from "../../../payload/ts/domain/close-out/lasting-documents.ts";
import { endedRunIsOpenedAgain, reopeningOfARun } from "../../../payload/ts/domain/close-out/reopening.ts";
import { correctionRules } from "../../../payload/ts/domain/close-out/correction.ts";
import { listOfChangesRules } from "../../../payload/ts/domain/close-out/list-of-changes.ts";
import { pullRequestRules } from "../../../payload/ts/domain/close-out/pull-request.ts";
import { releaseCheckRules } from "../../../payload/ts/domain/close-out/release-check.ts";
import { releaseRules } from "../../../payload/ts/domain/close-out/release.ts";
import { rules } from "../../../payload/ts/domain/close-out/rules.ts";
import type { CloseOutStage } from "../../../payload/ts/domain/close-out/types.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import type { Reading, RecordedCause, StandingCause } from "../../../payload/ts/domain/evidence/reviews.ts";
import { releaseNamesItsDecisionRecords } from "../../../payload/ts/domain/steps/condition-rules.ts";
import type { Instruction } from "../../../payload/ts/domain/run/types.ts";
import type { CloseOutCall } from "../../../payload/ts/formats/claims/close-out-call.ts";
import { archiveLines, commentOnAnIssue, continuationPage, deferralLine, epicRow, handoffItems, handoffPage, handoffSummary, wordings } from "../../../payload/ts/messages/rules/close-out.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

// ---- what the cases are made of

const commitOf = (letter: string) => idOf("commit", letter.repeat(40));
const [A, B, C] = [commitOf("a"), commitOf("b"), commitOf("c")];
const RUN = idOf("run", "wave-03-shop");
const OTHER_RUN = idOf("run", "wave-04-shop");
const [MINE, OTHER] = [idOf("session", "s1"), idOf("session", "s2")];
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const [T1, T2, T3, T4] = [idOf("task", "T1"), idOf("task", "T2"), idOf("task", "T3"), idOf("task", "T4")];

// ---- one call at a time

const claimed = (count: number, alive: Liveness, session: SessionId = OTHER): ClaimedCall => ({
  count, alive, call: { at: at(count), core: { pid: 100 + count, startedAt: at(0) }, session, call: idOf("tool-call", `toolu_${count}`) } satisfies CloseOutCall,
});
const ended = (...counts: readonly number[]) => counts.map((count) => ({ at: at(50 + count), closeOut: idOf("close-out", String(count)) }));
const NO_CALL = { calls: [], ended: [] };
rule(oneCloseOutAtATime, wordings["one-close-out-at-a-time"],
  [
    ["a last call whose holder lives and that has no end", { calls: [claimed(1, "alive")], ended: [] }, { count: 1, session: OTHER, since: at(1), isKnownToLive: true }, ["A close-out of this run is under way", OTHER, at(1)]],
    ["a last call of which it is not known whether its holder lives", { calls: [claimed(1, "unknown")], ended: [] }, { count: 1, session: OTHER, since: at(1), isKnownToLive: false }, ["under way", "could not be seen"]],
    ["a last call that lives, after one that was ended", { calls: [claimed(2, "alive"), claimed(1, "dead")], ended: ended(1) }, { count: 2, session: OTHER, since: at(2), isKnownToLive: true }, ["under way"]],
    ["a last call that lives, after one whose holder is dead", { calls: [claimed(1, "dead"), claimed(2, "alive")], ended: [] }, { count: 2, session: OTHER, since: at(2), isKnownToLive: true }, ["under way"]],
    ["the tenth call where the ninth was ended, for a count is a number and no text", { calls: [claimed(9, "alive"), claimed(10, "alive")], ended: ended(9) }, { count: 10, session: OTHER, since: at(10), isKnownToLive: true }, ["under way"]],
    ["a call of this very session, for it is the call that has the claim", { calls: [claimed(1, "alive", MINE)], ended: [] }, { count: 1, session: MINE, since: at(1), isKnownToLive: true }, ["under way"]],
  ],
  [
    ["a run nobody began to close out", NO_CALL],
    ["a last call that has its end, though its holder lives", { calls: [claimed(1, "alive")], ended: ended(1) }],
    ["a last call whose holder is dead, though it has no end", { calls: [claimed(1, "dead")], ended: [] }],
    ["the end of a later call where an earlier one never got its own", { calls: [claimed(1, "dead"), claimed(2, "alive")], ended: ended(2) }],
  ]);
describe("count-of-the-next-call", () => {
  tried.add("count-of-the-next-call");
  const next = (calls: readonly ClaimedCall[], ends = ended()) => countOfTheNextCall.decide({ calls, ended: ends });
  test("is 1 for the first", () => expect(next([])).toBe(1));
  test("goes up by one each time, past a call that was ended and past one whose holder is dead, whose claim stays", () => {
    expect(next([claimed(1, "alive")], ended(1))).toBe(2);
    expect(next([claimed(1, "dead")])).toBe(2);
    expect(next([claimed(1, "dead"), claimed(2, "dead")], ended(1))).toBe(3);
    expect(next([claimed(10, "dead"), claimed(9, "dead")])).toBe(11);
  });
  test("is none while a call is under way", () => {
    expect(next([claimed(1, "alive")])).toBeNull();
    expect(next([claimed(1, "unknown")])).toBeNull();
  });
});
describe("close-out-of-a-run", () => {
  tried.add("close-out-of-a-run");
  test("has the stages the record names, in their order, and nothing of a word that is no stage", () =>
    expect(closeOutOfARun.decide({ ...NO_CALL, parts: ["epic", "merge", "epic", "lunch"] })).toEqual({ done: ["merge", "epic"], underWay: null }));
  test("has the call that is under way, and none that is ended or dead", () => {
    const live = claimed(2, "alive");
    expect(closeOutOfARun.decide({ calls: [claimed(1, "dead"), live], ended: [], parts: [] })).toEqual({ done: [], underWay: { call: live.call, alive: "alive" } });
    expect(closeOutOfARun.decide({ calls: [live], ended: ended(2), parts: [] }).underWay).toBeNull();
    expect(closeOutOfARun.decide({ calls: [claimed(1, "dead")], ended: [], parts: [] }).underWay).toBeNull();
  });
});

// ---- the stages

const ENDING: RunAtItsEnd = { done: [], isParked: false, closed: null, isWhollyArchived: false };
describe("stage-of-a-close-out", () => {
  tried.add("stage-of-a-close-out");
  const through = (run: RunAtItsEnd): readonly CloseOutStage[] => {
    const next = stageOfACloseOut.decide(run);
    return next === null ? [] : [next, ...through({ ...run, done: [...run.done, next], isWhollyArchived: next === "archive" || run.isWhollyArchived })];
  };
  test("goes through every stage in order", () => {
    expect(through(ENDING)).toEqual(["merge", "delivery", "task-branches", "worktrees", "run-files", "continuation", "epic", "steps", "archive"]);
    expect(through(ENDING)).toEqual(STAGES);
  });
  test("goes on from the first that is not done", () => expect(stageOfACloseOut.decide({ ...ENDING, done: ["merge", "delivery", "worktrees"] })).toBe("task-branches"));
  test("leaves out, for a run that was put off, whatever its merge would bring, and the archive", () => expect(through({ ...ENDING, isParked: true })).toEqual(["run-files", "continuation", "epic", "steps"]));
  test("is the archive alone for a closed run whose files are not all in it, whatever else the record lacks", () => {
    expect(through({ ...ENDING, closed: "finished" })).toEqual(["archive"]);
    expect(through({ ...ENDING, closed: "finished", done: ["archive"] })).toEqual(["archive"]);
    expect(through({ ...ENDING, closed: "abandoned" })).toEqual(["archive"]);
  });
  test("is none for a run that was put off and closed, and for one that is closed and archived", () => {
    expect(stageOfACloseOut.decide({ ...ENDING, closed: "finished", isParked: true })).toBeNull();
    expect(stageOfACloseOut.decide({ ...ENDING, closed: "finished", done: ["archive"], isWhollyArchived: true })).toBeNull();
    expect(stageOfACloseOut.decide({ ...ENDING, closed: "abandoned", isWhollyArchived: true })).toBeNull();
  });
  test("is the archive for a finished run of which the record does not say that it was archived, though no file is left to take", () =>
    expect(stageOfACloseOut.decide({ ...ENDING, closed: "finished", isWhollyArchived: true })).toBe("archive"));
});
rule(closeOutIsOver, wordings["close-out-is-over"],
  [
    ["a finished run that is archived", { ...ENDING, closed: "finished", done: ["archive"], isWhollyArchived: true }, { how: "finished", isParked: false }, ["closed out already", "Nothing was done"]],
    ["a run that was ended before it was finished and has nothing left to archive", { ...ENDING, closed: "abandoned", isWhollyArchived: true }, { how: "abandoned", isParked: false }, ["was ended", "`run reopen`"]],
    ["a run that was put off", { ...ENDING, closed: "finished", isParked: true }, { how: "finished", isParked: true }, ["put off"]],
  ],
  [["an open run", ENDING], ["an open run with every stage done", { ...ENDING, done: STAGES, isWhollyArchived: true }], ["a closed run with a file left to archive", { ...ENDING, closed: "finished", done: ["archive"] }]]);

rule(closeOutBeginsAtTheReleaseStep, wordings["close-out-begins-at-the-release-step"],
  [["a run before the release", { step: 7 }, { step: 7, asked: 8 }, ["step 7", "Take it there first", "8"]], ["a run past it", { step: 9 }, { step: 9, asked: 8 }, ["step 9"]]],
  [["a run at the release", { step: 8 }]]);

const entry = (other: Partial<AgentEntry> = {}): AgentEntry => ({
  at: at(5), agentCall: idOf("tool-call", "toolu_9"), name: "T1-writer", role: "bionic:implementor", run: RUN, task: T1, worktree: null, brief: null,
  joined: null, state: { is: "working" }, moreTime: [], moreFiles: [], takenOver: [], ...other,
});
const held = (other: Partial<AgentEntry> = {}): HeldAgent => ({ entry: entry(other), holder: MINE });
const agents = (found: readonly HeldAgent[] | "not-read", over: readonly (typeof T1)[] = []) => ({ run: RUN, held: found, over: new Set(over) });
rule(closeOutWaitsForAgentsAtWork, wordings["close-out-waits-for-agents-at-work"],
  [
    ["an agent at work on a task of the run", agents([held()]), { tasks: ["T1"], agents: ["T1-writer"], isRead: true }, ["T1-writer", "T1", "nothing was done"]],
    ["one that is starting and has no name", agents([held({ state: { is: "starting" }, name: null })]), { tasks: ["T1"], agents: ["toolu_9"], isRead: true }, ["toolu_9"]],
    ["one of several, the others ended", agents([held({ state: { is: "ended", at: at(9) } }), held({ task: T2, name: "T2-writer" })]), { tasks: ["T2"], agents: ["T2-writer"], isRead: true }, ["T2-writer"]],
    ["agents that could not be read, for that is not none", agents("not-read"), { tasks: [], agents: [], isRead: false }, ["could not be read", "nothing was done"]],
  ],
  [
    ["no agent", agents([])], ["an agent that ended", agents([held({ state: { is: "closed", at: at(9) } })])], ["an agent of a task that landed or was dropped", agents([held()], [T1])],
    ["an agent of another run", agents([held({ run: OTHER_RUN })])], ["an agent of no task", agents([held({ task: null })])],
  ]);

const NOT_TOLD = { deployed: null, verified: null, monitored: null };
const TOLD = { deployed: "the shop, to the web", verified: "a bill was paid", monitored: "by the alarm on errors" };
rule(deploymentIsToldWhereOneIsOwed, wordings["deployment-is-told-where-one-is-owed"],
  [
    ["a named target and no word of it", { target: "the web", ...NOT_TOLD }, { target: "the web", why: "missing", of: ["deployed", "verified", "monitored"] }, ["the web", "`deployed`", "`verified`", "`monitored`"]],
    ["a named target with one of the three left out", { target: "the web", ...TOLD, verified: null }, { target: "the web", why: "missing", of: ["verified"] }, ["`verified`"]],
    ["a word that is blank", { target: "the web", ...TOLD, monitored: " " }, { target: "the web", why: "missing", of: ["monitored"] }, ["`monitored`"]],
    ["a word that only keeps the place of one", { target: "the web", ...TOLD, deployed: " ToDo ", verified: "in progress", monitored: "TBD\n " }, { target: "the web", why: "missing", of: ["deployed", "verified", "monitored"] }, ["`deployed`"]],
    ["words where the plan names no target", { target: null, ...TOLD }, { target: "", why: "not-owed", of: ["deployed", "verified", "monitored"] }, ["names no place", "“deploy_target:”"]],
    ["one word where the plan says that nothing is deployed", { target: "none", ...NOT_TOLD, deployed: "the shop" }, { target: "none", why: "not-owed", of: ["deployed"] }, ["`deployed`"]],
  ],
  [
    ["a named target with all three", { target: "the web", ...TOLD }], ["no target and no word", { target: null, ...NOT_TOLD }], ["a plan that says n/a and why", { target: "n/a: a library", ...NOT_TOLD }],
    ["a word that holds such a word among others", { target: "the web", ...TOLD, deployed: "todo list, to the web", verified: "pending\nbills were paid" }],
    ["such a word that is not in the first line", { target: "the web", ...TOLD, deployed: "\ntodo" }],
  ]);

const criterion = (name: string, other: Partial<Parameters<typeof closeOutLeavesNoCriterionOwed.decide>[0][number]> = {}) =>
  ({ criterion: name, state: "not-shown", task: { step: 9, isDone: false }, isMeasuredByTheCloseOut: false, ...other } as const);
rule(closeOutLeavesNoCriterionOwed, wordings["close-out-leaves-no-criterion-owed"],
  [
    ["criteria of the last step that nothing shows", [criterion("AC-1.1"), criterion("AC-1.2", { state: "failed" }), criterion("AC-1.3", { state: "refuted" })], { criteria: ["AC-1.1", "AC-1.2", "AC-1.3"] }, ["AC-1.1, AC-1.2, AC-1.3", "nothing was done"]],
    ["one beside another the close-out measures itself", [criterion("AC-1.1", { isMeasuredByTheCloseOut: true }), criterion("AC-1.2")], { criteria: ["AC-1.2"] }, ["AC-1.2"]],
  ],
  [
    ["criteria that are shown or waived", [criterion("AC-1.1", { state: "shown" }), criterion("AC-1.2", { state: "waived" })]], ["one the close-out measures itself", [criterion("AC-1.1", { isMeasuredByTheCloseOut: true })]],
    ["one of an earlier step, which its own step asks for", [criterion("AC-1.1", { task: { step: 5, isDone: true } })]], ["one of no task", [criterion("AC-1.1", { task: null })]], ["no criterion", []],
  ]);

const instruction = (number: number, settled = false, agent: Instruction["agent"] = null): Instruction => {
  const id = idOf("instruction", `I${number}`);
  return { at: at(number), instruction: id, words: `say it ${number} times`, task: null, agent, own: null, direction: PROMPT, shownTo: new Set(), settled: settled ? { at: at(20), instruction: id, how: "settled", home: null, direction: null } : null };
};
rule(standingInstructionHasAHome, wordings["standing-instruction-has-a-home"],
  [
    ["an instruction that was not settled", [instruction(1, true), instruction(2)], { instructions: ["I2"], words: ["say it 2 times"], isRead: true }, ["I2 (“say it 2 times”)", "Give each a place"]],
    ["two of them", [instruction(1), instruction(2)], { instructions: ["I1", "I2"], words: ["say it 1 times", "say it 2 times"], isRead: true }, ["I1 (“say it 1 times”), I2 (“say it 2 times”)"]],
    ["one that stands for every agent beside one for a single agent", [instruction(1, false, idOf("agent", "a1")), instruction(2)], { instructions: ["I2"], words: ["say it 2 times"], isRead: true }, ["I2 (“say it 2 times”)"]],
    ["instructions that could not be read", "not-read", { instructions: [], words: [], isRead: false }, ["could not be read"]],
  ],
  [["no instruction", []], ["one that was settled", [instruction(1, true)]], ["those for one agent each, which end with its work", [instruction(1, false, idOf("agent", "a1")), instruction(2, false, idOf("agent", "a2"))]]]);

const TO_MERGE: MergeToFind = { branch: "work", head: B, into: "main", corrections: [], merge: { is: "merged", commit: C } };
const PULL = "https://code.invalid/shop/pull/7";
const notMerged = { branch: "work", head: B, into: "main", tasks: [], request: "", cause: "" };
rule(closeOutFollowsTheMerge, wordings["close-out-follows-the-merge"],
  [
    ["a branch that has no commit", { ...TO_MERGE, head: null }, { ...notMerged, why: "no-branch", head: "" }, ["work", "no commit"]],
    ["a branch that is not merged and has no request", { ...TO_MERGE, merge: { is: "not-merged", request: null, cause: "none is recorded" } }, { ...notMerged, why: "not-merged", cause: "none is recorded" }, ["main does not hold work", "none is recorded", "nothing was done"]],
    ["one whose request is open", { ...TO_MERGE, merge: { is: "not-merged", request: PULL, cause: "a draft" } }, { ...notMerged, why: "not-merged", request: PULL, cause: "a draft" }, [PULL, "a draft"]],
    ["one whose request was closed without a merge", { ...TO_MERGE, merge: { is: "closed", request: PULL } }, { ...notMerged, why: "closed", request: PULL }, [PULL, "closed without", "Wake Note"]],
    ["one of which nobody could say whether it is merged, for that is no merge", { ...TO_MERGE, merge: { is: "not-read", cause: "the fetch failed" } }, { ...notMerged, why: "not-read", cause: "the fetch failed" }, ["could not be seen", "the fetch failed"]],
    ["a merge with a correction still open, for another merge follows", { ...TO_MERGE, corrections: [T2, T3] }, { ...notMerged, why: "correction-open", tasks: ["T2", "T3"] }, ["T2, T3", "correction"]],
    ["what was not merged before the correction that is open too", { ...TO_MERGE, corrections: [T2], merge: { is: "closed", request: PULL } }, { ...notMerged, why: "closed", request: PULL }, ["closed without"]],
  ],
  [["a merged branch", TO_MERGE]]);

// ---- the tag

const TAG: TagToSet = { version: "3.0.0", isAName: true, approved: "3.0.0", merge: { is: "merged", commit: C }, here: null, there: null, hasRemote: true, isPermitted: true };
describe("tag-of-a-release", () => {
  tried.add("tag-of-a-release");
  const tag = (other: Partial<TagToSet>): ReleaseTag => tagOfARelease.decide({ ...TAG, ...other });
  test("is set at the merge commit and pushed", () => expect(tag({})).toEqual({ is: "set", tag: "v3.0.0", commit: C, isHere: false, isPushed: true }));
  test("is only pushed where it stands here already, and only set where there is nowhere to push", () => {
    expect(tag({ here: C })).toEqual({ is: "set", tag: "v3.0.0", commit: C, isHere: true, isPushed: true });
    expect(tag({ hasRemote: false, isPermitted: false })).toEqual({ is: "set", tag: "v3.0.0", commit: C, isHere: false, isPushed: false });
  });
  test("has one v, however the plan writes the version and the approval does", () => {
    expect(tag({ version: "v3.0.0" })).toMatchObject({ is: "set", tag: "v3.0.0" });
    expect(tag({ approved: "v3.0.0" })).toMatchObject({ is: "set", tag: "v3.0.0" });
  });
  test("is none for a plan that names no version or one git takes for no tag, and where no merge was read", () => {
    expect(tag({ version: null })).toEqual({ is: "none", why: "no-version" });
    expect(tag({ isAName: false })).toEqual({ is: "none", why: "not-a-name" });
    expect(tag({ merge: null, version: null })).toEqual({ is: "none", why: "no-merge" });
  });
  test("waits for the approval of this very version", () => {
    expect(tag({ approved: null })).toEqual({ is: "waits", tag: "v3.0.0", why: "not-approved", cause: "" });
    expect(tag({ approved: "2.9.0" })).toEqual({ is: "waits", tag: "v3.0.0", why: "other-version-approved", cause: "2.9.0" });
  });
  test("waits for the merge of the newest request before all else", () => {
    expect(tag({ merge: { is: "not-merged", request: PULL }, version: null })).toEqual({ is: "waits", tag: "", why: "not-merged", cause: PULL });
    expect(tag({ merge: { is: "not-read", cause: "no answer" }, version: null })).toEqual({ is: "waits", tag: "", why: "merge-not-read", cause: "no answer" });
  });
  test("waits where the tags of the remote could not be read, and that is not that there is none", () =>
    expect(tag({ there: "not-read", here: B })).toEqual({ is: "waits", tag: "v3.0.0", why: "tags-not-read", cause: "" }));
  test("waits for the principal's yes to the push, and a tag that stands needs none", () => {
    expect(tag({ isPermitted: false })).toEqual({ is: "waits", tag: "v3.0.0", why: "not-permitted", cause: "" });
    expect(tag({ isPermitted: false, there: C })).toEqual({ is: "stands", tag: "v3.0.0" });
  });
  test("is left where it stands at another commit, here or on the remote", () => {
    expect(tag({ here: A })).toEqual({ is: "left", tag: "v3.0.0", at: A, where: "here" });
    expect(tag({ here: C, there: B })).toEqual({ is: "left", tag: "v3.0.0", at: B, where: "remote" });
    expect(tag({ here: A, there: C })).toEqual({ is: "left", tag: "v3.0.0", at: A, where: "here" });
  });
  test("stands where the remote has it at the merge commit, and where there is no remote and it is here", () => {
    expect(tag({ there: C })).toEqual({ is: "stands", tag: "v3.0.0" });
    expect(tag({ here: C, hasRemote: false })).toEqual({ is: "stands", tag: "v3.0.0" });
  });
});
const waits = (why: Extract<ReleaseTag, { readonly is: "waits" }>["why"], cause = "") => ({ tag: { is: "waits", tag: "v3.0.0", why, cause }, failed: null } as const);
const SET: ReleaseTag = { is: "set", tag: "v3.0.0", commit: C, isHere: false, isPushed: true };
rule(closeOutWaitsForItsTag, wordings["close-out-waits-for-its-tag"],
  [
    ["a release that was not approved", waits("not-approved"), { tag: "v3.0.0", why: "not-approved", cause: "" }, ["v3.0.0", "has not approved"]],
    ["another version approved", waits("other-version-approved", "2.9.0"), { tag: "v3.0.0", why: "other-version-approved", cause: "2.9.0" }, ["2.9.0"]],
    ["a newest request that is not merged", waits("not-merged", PULL), { tag: "v3.0.0", why: "not-merged", cause: PULL }, [PULL]],
    ["a request that could not be read", waits("merge-not-read", "no answer"), { tag: "v3.0.0", why: "merge-not-read", cause: "no answer" }, ["no answer"]],
    ["tags that could not be read", waits("tags-not-read"), { tag: "v3.0.0", why: "tags-not-read", cause: "" }, ["could not be read"]],
    ["a push nobody said yes to", waits("not-permitted"), { tag: "v3.0.0", why: "not-permitted", cause: "" }, ["their yes"]],
    ["a tag git did not take", { tag: SET, failed: { at: "set", cause: "a folder stands there" } }, { tag: "v3.0.0", why: "not-set", cause: "a folder stands there" }, ["a folder stands there"]],
    ["a push that failed", { tag: SET, failed: { at: "push", cause: "no route" } }, { tag: "v3.0.0", why: "not-pushed", cause: "no route" }, ["no route", "no tag was left"]],
  ],
  [
    ["a tag that was set", { tag: SET, failed: null }], ["one that stands", { tag: { is: "stands", tag: "v3.0.0" }, failed: null }], ["one left where it stands", { tag: { is: "left", tag: "v3.0.0", at: A, where: "here" }, failed: null }],
    ["a release that gets none", { tag: { is: "none", why: "no-version" }, failed: null }],
  ]);

// ---- what the merge ends

const task = (name: typeof T1, other: Partial<Parameters<typeof tasksTheMergeEnds.decide>[0][number]> = {}) => ({ task: name, kind: "close-out", is: "pending", record: "stands", ...other } as const);
test("tasks-the-merge-ends: the open tasks that integrate or close out end with it, and one of the close-out waits for its record", () => {
  tried.add("tasks-the-merge-ends");
  expect(tasksTheMergeEnds.decide([
    task(T1, { kind: "integrate", record: "missing" }), task(T2), task(T3, { record: "missing" }), task(T4, { record: "none-named" }),
    task(idOf("task", "T5"), { is: "landed" }), task(idOf("task", "T6"), { is: "dropped" }), task(idOf("task", "T7"), { kind: "build" }), task(idOf("task", "T8"), { kind: "integrate", is: "working" }),
  ])).toEqual({ ends: [T1, T2, T4, idOf("task", "T8")], waits: [T3] });
});
test("branches-of-ended-tasks: a branch the working branch holds goes, and one with commits of its own is kept and named", () => {
  tried.add("branches-of-ended-tasks");
  const branch = (name: string, isMerged: boolean) => ({ branch: name, isMerged });
  expect(branchesOfEndedTasks.decide({ working: "work", branches: [branch("wt/T1", true), branch("wt/T2", false), branch("wt/T1", true), branch("work", true)] })).toEqual({ remove: ["wt/T1"], keep: ["wt/T2"] });
  expect(branchesOfEndedTasks.decide({ working: "work", branches: [] })).toEqual({ remove: [], keep: [] });
});

// ---- what is handed on

const CAUSE: RecordedCause = {
  review: idOf("digest", "1".repeat(64)), cause: 1, severity: "S2", reach: "on", resolution: null, title: "the total is not rounded", sentence: "A bill may be a cent too high", byMistake: false,
  files: ["src/bill.ts"], refutes: [], restates: null, decidedOn: null, asked: null, fixes: [], waived: false,
};
const READING: Reading = {
  at: at(10), question: "evidence", commit: B, reviewer: null, file: "record/shop/T9.md", digest: CAUSE.review, result: "pass", findings: [], causes: [], from: { written: "aaaa", commit: A }, scope: "piece", criterionResults:[],
};
const standing = (number: number, state: StandingCause["state"], other: Partial<RecordedCause> = {}): StandingCause => ({ reading: READING, cause: { ...CAUSE, cause: number, ...other }, state, waived: false });
const inherited = (number: number, now: "open" | "again" | "adopted" | "closed", text = `deferred: record/old/T1.md#${number} S3 off "old ${number}" stated="-" from=wave-02`) => ({ cause: `record/old/T1.md#${number}`, text, now });
describe("deferrals-of-a-run", () => {
  tried.add("deferrals-of-a-run");
  const own = { is: "cause", cause: "record/shop/T9.md#1", severity: "S2", reach: "on", title: "the total is not rounded", sentence: "A bill may be a cent too high", from: RUN } as const;
  const NONE = { run: RUN, causes: [], inherited: [], carried: [] };
  test("are the causes left unfixed, and none that is fixed, refuted or still to be decided", () =>
    expect(deferralsOfARun.decide({ ...NONE, causes: [standing(1, "deferred"), standing(2, "fixed"), standing(3, "refuted"), standing(4, "to-fix"), standing(5, "undecided")] })).toEqual([own]));
  test("are those it was handed and did not settle, word for word, after its own", () =>
    expect(deferralsOfARun.decide({ ...NONE, causes: [standing(1, "deferred")], inherited: [inherited(1, "open"), inherited(2, "closed"), inherited(3, "again"), inherited(4, "adopted")] }))
      .toEqual([own, { is: "inherited", cause: "record/old/T1.md#1", text: inherited(1, "open").text }, { is: "inherited", cause: "record/old/T1.md#3", text: inherited(3, "again").text }]));
  test("leave out one that was handed on under the name of a cause this run fixed", () =>
    expect(deferralsOfARun.decide({ ...NONE, causes: [standing(1, "fixed")], inherited: [{ cause: "record/shop/T9.md#1", text: "deferred: record/shop/T9.md#1 S2", now: "open" }] })).toEqual([]));
  test("leave out one that was handed on twice and taken up or closed once", () => {
    for (const now of ["adopted", "closed"] as const) expect(deferralsOfARun.decide({ ...NONE, inherited: [inherited(1, "open"), inherited(1, now), inherited(2, "open")] }).map((one) => ("cause" in one ? one.cause : ""))).toEqual([inherited(2, "open").cause]);
  });
  test("are the instructions carried to a later run, last", () =>
    expect(deferralsOfARun.decide({ ...NONE, carried: [{ instruction: "I3", words: "no colours", home: "record/shop/later.md" }] })).toEqual([{ is: "instruction", instruction: "I3", words: "no colours", home: "record/shop/later.md" }]));
  test("are written one on a line, in the form the next run reads them in", () => {
    expect(deferralLine(own)).toBe('deferred: record/shop/T9.md#1 S2 on "the total is not rounded" stated="A bill may be a cent too high" from=wave-03-shop');
    expect(deferralLine({ ...own, sentence: "" })).toContain('stated="-"');
    expect(deferralLine({ is: "inherited", cause: "x", text: "deferred: x S3" })).toBe("deferred: x S3");
    expect(deferralLine({ is: "instruction", instruction: "I3", words: "no colours", home: "later.md" })).toBe("instruction I3 — no colours → later.md");
  });
});

describe("changes-of-a-continuation", () => {
  tried.add("changes-of-a-continuation");
  const DEFERRALS = { heading: "Deferrals", lines: ["deferred: a#1 S2", "deferred: b#2 S3"], oneBegins: null };
  const BY_HAND = { heading: "Done by hand", lines: ["by-hand: total=2"], oneBegins: "by-hand: " };
  const changes = (page: string | null, sections: readonly SectionToHold[] = [DEFERRALS], settled: readonly string[] = []) => changesOfAContinuation.decide({ page, sections, settled });
  test("are the whole page where there is none", () => expect(changes(null)).toEqual({ is: "write" }));
  test("are the lines that are missing under a heading that is there", () =>
    expect(changes("# End\n\n## Deferrals\n\ndeferred: a#1 S2\n\n## Next\n\nRest.\n")).toEqual({ is: "add", drop: [], add: [{ heading: "Deferrals", lines: ["deferred: b#2 S3"], isNew: false }] }));
  test("are the whole section where its heading is missing or stands in a block of code", () => {
    const whole: ReturnType<typeof changes> = { is: "add", drop: [], add: [{ heading: "Deferrals", lines: DEFERRALS.lines, isNew: true }] };
    expect(changes("# End\n")).toEqual(whole);
    expect(changes("# End\n\n```\n## Deferrals\n```\n")).toEqual(whole);
  });
  test("leave a page that holds it all as it is", () => expect(changes("## Deferrals\ndeferred: a#1 S2\ndeferred: b#2 S3\n")).toEqual({ is: "add", drop: [], add: [] }));
  test("take out what this run settled, by the line, and nothing else of the section or of another", () =>
    expect(changes("## Deferrals\ndeferred: a#1 S2\nA word on it.\ndeferred: old#9 S1\n```\ndeferred: old#9 S1\n```\n## Next\ndeferred: old#9 S1\n", [{ ...DEFERRALS, lines: [] }], ["old#9"])).toEqual({ is: "add", drop: [4], add: [] }));
  test("do not take out one whose name only begins so", () => expect(changes("## Deferrals\ndeferred: old#91 S1\n", [], ["old#9"])).toEqual({ is: "add", drop: [], add: [] }));
  test("add no second line of a kind there is one of", () => {
    expect(changes("## Done by hand\n\n```\nby-hand: total=5\n```\n", [BY_HAND])).toEqual({ is: "add", drop: [], add: [] });
    expect(changes("## Done by hand\n\n", [BY_HAND])).toEqual({ is: "add", drop: [], add: [{ heading: "Done by hand", lines: ["by-hand: total=2"], isNew: false }] });
  });
  test("count a deferral in a block of code as missing, for the next run reads none there", () =>
    expect(changes("## Deferrals\n```\ndeferred: a#1 S2\ndeferred: b#2 S3\n```\n")).toEqual({ is: "add", drop: [], add: [{ heading: "Deferrals", lines: DEFERRALS.lines, isNew: false }] }));
  test("add a line once, though it was asked for twice, and no empty one", () =>
    expect(changes("## Deferrals\n", [{ ...DEFERRALS, lines: ["deferred: a#1 S2", "", "deferred: a#1 S2"] }])).toEqual({ is: "add", drop: [], add: [{ heading: "Deferrals", lines: ["deferred: a#1 S2"], isNew: false }] }));
});
const PATHS = ["record/shop/continuation.md", ".bionic/docs/record/shop/continuation.md"];
const ofClose = (other = {}) => ({ task: T4, kind: "close-out", is: "working", files: ["record/shop/continuation.md"], ...other } as const);
rule(continuationIsWrittenByItsTask, wordings["continuation-is-written-by-its-task"],
  [
    ["a task of the close-out that was started and has the page among its files", { paths: PATHS, tasks: [ofClose({ files: ["a.md", PATHS[1]] })] }, { task: "T4", file: ".bionic/docs/record/shop/continuation.md" }, ["T4", ".bionic/docs/record/shop/continuation.md"]],
    ["one that landed", { paths: PATHS, tasks: [ofClose({ is: "landed" })] }, { task: "T4", file: "record/shop/continuation.md" }, ["T4"]],
  ],
  [
    ["one that was never started", { paths: PATHS, tasks: [ofClose({ is: "pending" })] }], ["one that was dropped", { paths: PATHS, tasks: [ofClose({ is: "dropped" })] }],
    ["a task of another kind", { paths: PATHS, tasks: [ofClose({ kind: "document" })] }], ["one that names another file", { paths: PATHS, tasks: [ofClose({ files: ["record/shop/T4.md"] })] }],
  ]);
rule(continuationNamesACommit, wordings["continuation-names-a-commit"],
  [
    ["a branch without one, where the page is to be written", { into: "main", commit: null, isWritten: false }, { into: "main" }, ["main", "no commit"]],
    ["a plan that names no such branch", { into: null, commit: null, isWritten: false }, { into: "" }, ["“integration-branch:”"]],
  ],
  [["a branch with a commit", { into: "main", commit: C, isWritten: false }], ["a page that is written already", { into: "main", commit: null, isWritten: true }]]);
rule(marksLeftInAContinuation, wordings["marks-left-in-a-continuation"],
  [["a page with places nobody filled in", "Done.\n<fill: what was learned> and <fill: who was told>\n", { marks: ["what was learned", "who was told"] }, ["2 places", "what was learned; who was told"]], ["one place", "<fill: why>", { marks: ["why"] }, ["1 place "]]],
  [["a page with none", "Done. <b>all</b>"], ["a mark that is cut by the end of its line", "<fill: what was\nlearned>"]]);
test("reviews-the-entry-leaves-out: what was recorded after the merge, in its order, and nothing the merged entry holds", () => {
  tried.add("reviews-the-entry-leaves-out");
  const entryText = "## 3.0.0\n\n- The review of evidence passed\n";
  expect(reviewsTheEntryLeavesOut.decide({ lines: ["- The review of evidence passed", "- The review of structure failed"], merged: entryText })).toEqual(["- The review of structure failed"]);
  expect(reviewsTheEntryLeavesOut.decide({ lines: ["- a"], merged: null })).toEqual([]);
  expect(reviewsTheEntryLeavesOut.decide({ lines: ["- The review of evidence"], merged: entryText })).toEqual(["- The review of evidence"]);
});

describe("the page on the end of a run", () => {
  const END = { run: RUN, version: "3.0.0", when: "Friday 9:20 AM", branch: "work", head: B, into: "main", commit: C, parked: null, told: [], sections: [] };
  test("is one that the next close-out finds whole, its marks told and its deferrals read", () => {
    const sections: readonly SectionToHold[] = [{ heading: "Deferrals", lines: ["deferred: a#1 S2"], oneBegins: null }, { heading: "Done by hand", lines: [], oneBegins: null }];
    const page = continuationPage({ ...END, told: [{ heading: "Testing", lines: [{ is: "fact", text: "Tasks: 2 of 2 landed." }] }, { heading: "Known limits", lines: [{ is: "none", text: "None is left." }] }], sections });
    expect(page).toContain("# The end of 3.0.0 (wave-03-shop)\n\nClosed Friday 9:20 AM. main is at cccccccccccc and holds work.\n");
    expect(page).toContain("\n## Testing\n\n- Tasks: 2 of 2 landed.\n\n## Deferrals\n\ndeferred: a#1 S2\n\n## Done by hand\n\nNone.\n");
    expect(page).not.toContain("Known limits");
    expect(changesOfAContinuation.decide({ page, sections, settled: [] })).toEqual({ is: "add", drop: [], add: [] });
    expect(marksLeftInAContinuation.decide(page)?.marks).toHaveLength(3);
  });
  test("says of a run that was put off why, and where its work is", () => {
    const page = continuationPage({ ...END, version: null, parked: "the shop\nis closed" });
    expect(page).toContain("# The end of wave-03-shop\n\nPut off Friday 9:20 AM, on work at bbbbbbbbbbbb. It was not merged into main, which is at cccccccccccc: the shop is closed\n");
    expect(page).toContain("Go on from work.");
    expect(page).not.toContain("is delivered");
  });
});

// ---- the row of the epic

const WAVE = { wave: "03", epic: "plans/shop/epic.plan.md", version: "3.0.0", plan: "plans/shop/wave-03.plan.md", design: "specs/shop/wave-03.spec.md", records: ["adrs/shop/adr-040-cents.md", "adrs/shop/adr-041-tax.md"], branch: "main", commit: C, isParked: false, day: "2027-01-01" } as const;
rule(waveCanBeListed, wordings["wave-can-be-listed"],
  [
    ["a version with a bar, which would part its cell, whether there is an epic or not", { ...WAVE, version: "3|0", epic: null }, { why: "version", wave: "03", epic: "", of: "3|0" }, ["3|0"]],
    ["a wave that does not say which decisions it recorded", { ...WAVE, records: null }, { why: "decision-records", wave: "03", epic: WAVE.epic, of: "" }, ["“adrs:”", "“none” and why"]],
    ["a line with nothing in it", { ...WAVE, records: [] }, { why: "decision-records", wave: "03", epic: WAVE.epic, of: "" }, ["“adrs:”"]],
    ["a branch with no commit to name", { ...WAVE, commit: null }, { why: "commit", wave: "03", epic: WAVE.epic, of: "main" }, ["main", "no commit"]],
  ],
  [["a wave with all it needs", WAVE], ["one that recorded no decision", { ...WAVE, records: ["none — nothing was decided"] }], ["a wave of no epic that says nothing", { ...WAVE, epic: null, records: null, commit: null }]]);
describe("row-of-a-wave", () => {
  tried.add("row-of-a-wave");
  const row = (other = {}) => rowOfAWave.decide({ ...WAVE, ...other });
  test("has the numbers of the records of decisions, and the commit the release was merged as", () => {
    expect(row()).toEqual({ wave: "03", version: "3.0.0", plan: "wave-03.plan.md", design: "wave-03.spec.md", records: ["040", "041"], isParked: false, day: "2027-01-01", branch: "main", commit: C });
    expect(epicRow(rowOfAWave.decide(WAVE) ?? fail())).toBe("| 03 | 3.0.0 | `wave-03.plan.md` | `wave-03.spec.md`, `.requirements.md` | 040, 041 | 2027-01-01, main @ cccccccccccc |");
  });
  test("has no number where the wave says that it recorded none, in the words the step of the documents takes", () => {
    for (const records of [["none — nothing was decided"], ["none: it mends a", "b"], ["none"]]) expect(row({ records })?.records).toEqual([]);
    expect(row({ records: ["adrs/adr-040-a.md", "none beside it"] })?.records).toEqual(["040"]);
    for (const records of [["none — nothing was decided"], ["n/a"], ["—"], ["None"], ["adrs/adr-040-a.md"]]) {
      const isTakenAsNone = releaseNamesItsDecisionRecords.decide({ step: 7, before: "commit", records, absent: records }) === null;
      expect({ records, isNone: row({ records })?.records.length === 0 }).toEqual({ records, isNone: isTakenAsNone });
    }
    expect(epicRow(rowOfAWave.decide({ ...WAVE, records: ["none — nothing was decided"], version: null, isParked: true }) ?? fail())).toContain("| — | `wave-03.plan.md` | `wave-03.spec.md`, `.requirements.md` | — | parked 2027-01-01");
  });
  test("has what was written where no record has a number, without the bars that part cells", () => expect(row({ records: ["notes/cents.md", "notes/a|b.md"] })?.records).toEqual(["notes/cents.md", "notes/ab.md"]));
  test("takes the number of a file's own name and not of its folder", () => expect(row({ records: ["adrs/adr-9/adr-012-x.md", "adrs/adr-7/notes.md"] })?.records).toEqual(["012"]));
  test("is none where the wave cannot be listed or has no epic", () => {
    expect(row({ records: null })).toBeNull();
    expect(row({ epic: null })).toBeNull();
  });
});
function fail(): never { throw new Error("there is no row"); }

// ---- the issues

describe("issues-of-a-release", () => {
  tried.add("issues-of-a-release");
  const requirement = (id: string, closes: readonly number[], states: readonly ("shown" | "waived" | "not-shown" | "failed" | "refuted")[], inPart: readonly number[] = []) =>
    ({ id, title: `title of ${id}`, closes, inPart, criteria: states.map((state, place) => ({ criterion: `${id}.${place + 1}`, state })) });
  const issues = (...all: readonly ReturnType<typeof requirement>[]) => issuesOfARelease.decide(all);
  test("are delivered where every criterion of every requirement that names them is shown", () =>
    expect(issues(requirement("REQ-1", [7, 8], ["shown", "shown"]), requirement("REQ-2", [8], ["shown"]))).toEqual({ delivered: [7, 8], inPart: [], left: [] }));
  test("are left where one of them is not, with each criterion and how it stands", () =>
    expect(issues(requirement("REQ-1", [7], ["shown", "waived", "failed"]), requirement("REQ-2", [7, 9], ["shown"]))).toEqual({ delivered: [9], inPart: [], left: [{ issue: 7, criteria: ["REQ-1.2", "REQ-1.3"], waived: ["REQ-1.2"], without: [] }] }));
  test("are left where a requirement that names them has no criterion, for nothing was shown of it", () =>
    expect(issues(requirement("REQ-1", [7], []))).toEqual({ delivered: [], inPart: [], left: [{ issue: 7, criteria: [], waived: [], without: ["REQ-1"] }] }));
  test("are answered in part where a requirement says so, and name each that is met", () =>
    expect(issues(requirement("REQ-1", [], ["shown"], [7]), requirement("REQ-2", [], ["not-shown"], [7]), requirement("REQ-3", [7], ["shown"]))).toEqual({ delivered: [], inPart: [{ issue: 7, requirements: ["REQ-1", "REQ-3"], titles: ["title of REQ-1", "title of REQ-3"].map(maskPage) }], left: [] }));
  test("are told of a requirement by its title with each secret in it covered, for the comment goes to the code host", () => {
    const [told] = issues({ ...requirement("REQ-1", [], ["shown"], [7]), title: "a call with token=hunter2 is refused, says ada@shop.example" }).inPart;
    if (told === undefined) throw new Error("the issue is not told of");
    expect(commentOnAnIssue({ issue: 7, inPart: told, stands: "open" }, { version: null, run: RUN })).toBe("wave-03-shop answers this issue in part: REQ-1 — a call with token=[masked] is refused, says [masked]. The rest stays open.");
  });
  test("are answered in part and not delivered where every requirement that names them is met", () =>
    expect(issues(requirement("REQ-1", [], ["shown"], [7]))).toEqual({ delivered: [], inPart: [{ issue: 7, requirements: ["REQ-1"], titles: ["title of REQ-1"].map(maskPage) }], left: [] }));
  test("are left where all that is missing was waived", () =>
    expect(issues(requirement("REQ-1", [7], ["shown", "waived"]))).toEqual({ delivered: [], inPart: [], left: [{ issue: 7, criteria: ["REQ-1.2"], waived: ["REQ-1.2"], without: [] }] }));
  test("are left where no requirement of one answered in part is met", () =>
    expect(issues(requirement("REQ-1", [], ["refuted"], [7])).left).toEqual([{ issue: 7, criteria: ["REQ-1.1"], waived: [], without: [] }]));
  test("are none where no requirement names one", () => expect(issues(requirement("REQ-1", [], ["shown"]))).toEqual({ delivered: [], inPart: [], left: [] }));
});
const WHOLE: HostIssue = { issue: 7, inPart: null, stands: "open" };
const PART: HostIssue = { issue: 7, inPart: { requirements: ["REQ-1", "REQ-3"], titles: ["rounding", "tax"].map(maskPage) }, stands: "open" };
test("what-is-done-on-an-issue: a delivered one is closed, one answered in part is told so and stays open, and a closed one is left", () => {
  tried.add("what-is-done-on-an-issue");
  expect(whatIsDoneOnAnIssue.decide(WHOLE)).toBe("close");
  expect(whatIsDoneOnAnIssue.decide(PART)).toBe("comment");
  for (const one of [WHOLE, PART]) {
    expect(whatIsDoneOnAnIssue.decide({ ...one, stands: "closed" })).toBe("nothing");
    expect(whatIsDoneOnAnIssue.decide({ ...one, stands: "not-read" })).toBe("nothing");
  }
  expect(commentOnAnIssue(WHOLE, { version: "3.0.0", run: RUN })).toBe("Delivered in 3.0.0 (wave-03-shop), closed by its close-out.");
  expect(commentOnAnIssue(PART, { version: null, run: RUN })).toBe("wave-03-shop answers this issue in part: REQ-1 — rounding; REQ-3 — tax. The rest stays open.");
});
rule(issueIsLeftToAPerson, wordings["issue-is-left-to-a-person"],
  [
    ["an issue whose state could not be read", { ...WHOLE, stands: "not-read", failed: "no answer" }, { issue: 7, owed: "close", cause: "no answer" }, ["Issue 7", "no answer", "Close it"]],
    ["a comment that failed", { ...PART, failed: "no right to" }, { issue: 7, owed: "comment", cause: "no right to" }, ["Issue 7", "Comment on it"]],
    ["a failure with no cause", { ...WHOLE, failed: "" }, { issue: 7, owed: "close", cause: "" }, ["gave no reason"]],
  ],
  [["what was done", { ...WHOLE, failed: null }], ["one that is closed already", { ...WHOLE, stands: "closed", failed: null }]]);

// ---- the archive

const file = (path: string, other: Partial<FileOfARun> = {}): FileOfARun => ({ path, of: "run", isTracked: false, namedBy: null, there: "nothing", ...other });
const TO_ARCHIVE: RunToArchive = { plan: "plans/shop/wave-03.plan.md", record: "record/shop", isWanted: true, epic: null, files: [] };
describe("files-the-archive-takes", () => {
  tried.add("files-the-archive-takes");
  const taken = (files: readonly FileOfARun[], other: Partial<RunToArchive> = {}) => filesTheArchiveTakes.decide({ ...TO_ARCHIVE, files, ...other }).map(({ path, stays }) => [path, stays?.why ?? "goes"]);
  const PLAN = file("plans/shop/wave-03.plan.md");
  const RECORD = file("record/shop/T1.md", { of: "record" });
  test("are the run's own, its record and the page it began from", () =>
    expect(taken([PLAN, file("specs/shop/wave-03.spec.md"), file("adrs/shop/adr-040-cents.md"), RECORD, file("ideas/shop.md", { of: "charter" })]).map(([, why]) => why)).toEqual(["goes", "goes", "goes", "goes", "goes"]));
  test("are none that git tracks, whatever else there is to say of it", () =>
    expect(taken([{ ...PLAN, isTracked: true }, { ...RECORD, isTracked: true }, file("notes/a.md", { isTracked: true })], { isWanted: false }).map(([, why]) => why)).toEqual(["tracked", "tracked", "tracked"]));
  test("are none outside the folders of a run's documents, nor by a path that goes up", () =>
    expect(taken([file("notes/a.md"), file("plans/../notes/a.md"), file("plansx/a.md")], { isWanted: false }).map(([, why]) => why)).toEqual(["outside", "outside", "outside"]));
  test("are none where the project wants no archive", () => expect(taken([PLAN, RECORD, file("ideas/shop.md", { of: "charter" })], { isWanted: false }).map(([, why]) => why)).toEqual(["not-wanted", "not-wanted", "not-wanted"]));
  test("are not the plan and its documents while the epic is open or waits for a wave, and the record is", () => {
    expect(taken([PLAN, RECORD], { epic: { name: "shop", isOpen: true, waitsFor: null } })).toEqual([["plans/shop/wave-03.plan.md", "epic-open"], ["record/shop/T1.md", "goes"]]);
    expect(taken([PLAN, RECORD], { epic: { name: "shop", isOpen: false, waitsFor: "04" } })).toEqual([["plans/shop/wave-03.plan.md", "wave-to-come"], ["record/shop/T1.md", "goes"]]);
    expect(taken([PLAN], { epic: { name: "shop", isOpen: false, waitsFor: null } })).toEqual([["plans/shop/wave-03.plan.md", "goes"]]);
  });
  test("are not the epic's own file, unless the run is the epic's", () => {
    expect(taken([file("specs/shop/epic.spec.md")])).toEqual([["specs/shop/epic.spec.md", "epics-own"]]);
    expect(taken([file("plans/shop/epic.plan.md"), file("specs/shop/epic.spec.md")], { plan: "plans/shop/epic.plan.md" }).map(([, why]) => why)).toEqual(["goes", "goes"]);
  });
  test("are none of the record that later work reads", () =>
    expect(taken(["record.jsonl", "continuation.md", "design-ledger.md", "assumptions.md", "T1.md"].map((name) => file(`record/shop/${name}`, { of: "record" }))).map(([, why]) => why)).toEqual(["read-later", "read-later", "read-later", "read-later", "goes"]));
  test("are such a file in a folder below the record", () => expect(taken([file("record/shop/old/continuation.md", { of: "record" })])).toEqual([["record/shop/old/continuation.md", "goes"]]));
  test("are none that another open run names", () => expect(filesTheArchiveTakes.decide({ ...TO_ARCHIVE, files: [{ ...PLAN, namedBy: OTHER_RUN }] })).toEqual([{ path: PLAN.path, stays: { why: "named", by: "wave-04-shop" }, isThere: false }]));
  test("are dropped where the archive holds them byte for byte", () => expect(filesTheArchiveTakes.decide({ ...TO_ARCHIVE, files: [{ ...PLAN, there: "same" }] })).toEqual([{ path: PLAN.path, stays: null, isThere: true }]));
  test("are told one on a line, and the record's in one line with their number", () =>
    expect(archiveLines(filesTheArchiveTakes.decide({ ...TO_ARCHIVE, files: [PLAN, RECORD, file("record/shop/T2.md", { of: "record" }), file("notes/a.md")] }), { record: "record/shop", archive: "/archive/shop" })).toEqual([
      "archived plans/shop/wave-03.plan.md in /archive/shop", "kept notes/a.md: it stands outside the folders of a run's documents", "archived the run's own record, 2 files of record/shop, in /archive/shop",
    ]));
});
describe("wave-an-epic-waits-for", () => {
  tried.add("wave-an-epic-waits-for");
  const row = (wave: string, status: string, plans: readonly { readonly plan: string; readonly isClosed: boolean | null }[] = []) => ({ wave, status, plans });
  const waitsFor = (...waves: readonly ReturnType<typeof row>[]) => waveAnEpicWaitsFor.decide({ plan: "wave-03.plan.md", waves });
  test("is the first that is neither shipped, given up nor folded into another", () => expect(waitsFor(row("01", "shipped 2.9"), row("02", "ABANDONED"), row("05", "Folded into 06"), row("06", "planned"), row("07", "planned"))).toBe("06"));
  test("is one whose status only holds such a word", () => expect(waitsFor(row("04", "not shipped"), row("05", "planned"))).toBe("04"));
  test("is not the wave that is being closed, nor one whose run is closed", () =>
    expect(waitsFor(row("03", "building", [{ plan: "wave-03.plan.md", isClosed: false }]), row("04", "building", [{ plan: "wave-04.plan.md", isClosed: true }]))).toBeNull());
  test("is one whose run is open, or whose plan is not there", () => {
    expect(waitsFor(row("04", "", [{ plan: "wave-04.plan.md", isClosed: false }]))).toBe("04");
    expect(waitsFor(row("04", "", [{ plan: "wave-04.plan.md", isClosed: null }]))).toBe("04");
  });
});
rule(archiveGoesWhereItWasApproved, wordings["archive-goes-where-it-was-approved"],
  [["another folder than the plan was approved with", { approved: "/archive", now: "/elsewhere" }, { approved: "/archive", now: "/elsewhere" }, ["/archive", "/elsewhere", "nothing was done"]]],
  [["the same folder", { approved: "/archive", now: "/archive" }], ["a plan that names none", { approved: null, now: "/archive" }]]);
const [GOES, TAKEN] = [file("plans/shop/wave-03.plan.md"), file("specs/shop/wave-03.spec.md", { there: "other" })];
rule(archiveOverwritesNothing, wordings["archive-overwrites-nothing"],
  [["a file whose place in the archive holds other bytes", { ...TO_ARCHIVE, files: [GOES, TAKEN] }, { files: ["specs/shop/wave-03.spec.md"] }, ["specs/shop/wave-03.spec.md", "Nothing was moved"]]],
  [["files whose places are free or hold the same", { ...TO_ARCHIVE, files: [GOES, { ...TAKEN, there: "same" }] }], ["one that stays in any case", { ...TO_ARCHIVE, files: [{ ...TAKEN, isTracked: true }] }]]);
rule(archiveIsOfThisProject, wordings["archive-is-of-this-project"],
  [["an archive another project of the same name began", { ...TO_ARCHIVE, files: [GOES], archive: "/archive/shop", project: "/work/shop", began: "/home/shop" }, { archive: "/archive/shop", project: "/work/shop", began: "/home/shop" }, ["/home/shop", "Nothing was moved"]]],
  [
    ["this project's", { ...TO_ARCHIVE, files: [GOES], archive: "/archive/shop", project: "/work/shop", began: "/work/shop" }], ["a new one", { ...TO_ARCHIVE, files: [GOES], archive: "/archive/shop", project: "/work/shop", began: null }],
    ["another's where nothing goes into it", { ...TO_ARCHIVE, isWanted: false, files: [GOES], archive: "/archive/shop", project: "/work/shop", began: "/home/shop" }],
  ]);

// ---- the page another session goes on from

describe("items-of-a-handoff", () => {
  tried.add("items-of-a-handoff");
  const items = (text: string) => itemsOfAHandoff.decide({ text }).map((one) => (one.is === "said" ? String(one.text) : one.lines));
  test("begin at the mark of a list, and a line after it goes on with it", () => expect(items("- one\n  and more\n* two\n3. three\n4) four")).toEqual(["one and more", "two", "three", "four"]));
  test("end at an empty line", () => expect(items("a word\nmore\n\nanother\r\n")).toEqual(["a word more", "another"]));
  test("leave out a copied block, and say of how many lines it was", () => expect(items("- see\n```\na\nb\n```\nafter\n```\n```\n")).toEqual(["see", 2, "after", 0]));
  test("end a block only where the reader of a page ends it", () => expect(items("```\na\n\f```\n  ```\nafter")).toEqual([2, "after"]));
  test("leave out a block that is never closed", () => expect(items("```sh\na\n\nb")).toEqual([3]));
  test("have each secret and each mail address covered, before the lines are joined and after", () => {
    expect(items("- write to ada@shop.example, password=hunter22222")).toEqual(["write to [masked], password=[masked]"]);
    expect(items("- token =\n  hunter22222")).toEqual(["token = [masked]"]);
    expect(items("- the key:\n-----BEGIN PRIVATE KEY-----\nProc-Type: 4\n\nbm90IGEga2V5\n- x\n-----END PRIVATE KEY-----\n- next")).toEqual(["the key: [masked]", "next"]);
  });
  test("are none for a text that says nothing", () => expect(items("\n \n")).toEqual([]));
});
const said = (text: string) => itemsOfAHandoff.decide({ text });
test("lines-of-a-summary: its four lines, each by its name, and null for one that was not said", () => {
  tried.add("lines-of-a-summary");
  expect(linesOfASummary.decide(said("- Doing: the bill\n- learned : cents are whole\n- a word more\n- OPEN:\n- doing: again"))).toEqual({ doing: "the bill", learned: "cents are whole", open: null, first: null });
  expect(handoffSummary({ doing: "the bill", learned: null, open: null, first: "read the plan" }, 4)).toBe("- Doing: the bill\n- Learned: (not given)\n- Open: (not given)\n- First: read the plan\n- Step: 4");
  expect(handoffSummary({ doing: null, learned: null, open: null, first: null }, null)).not.toContain("Step");
});
test("finding-names-its-source: a path, an address or a commit is one, and a word or a number is none", () => {
  tried.add("finding-names-its-source");
  const isSourced = (text: string): readonly boolean[] => said(text).map((item) => findingNamesItsSource.decide(item));
  for (const text of ["seen in src/bill.ts", "see (`bill.ts:12-14`).", "as https://shop.invalid says", "since 1a2b3c4d", "it is slow, unverified", "```\na\n```"]) expect(isSourced(text)).toEqual([true]);
  for (const text of ["the total is wrong", "1234567 bills", "a defaced bill", "either or", "v1.2"]) expect(isSourced(text)).toEqual([false]);
  const items = said("- seen in src/bill.ts\n- it is slow\n```\na\nb\n```").map((item) => ({ item, isSourced: findingNamesItsSource.decide(item) }));
  expect(handoffItems("findings", items)).toBe("- seen in src/bill.ts\n- it is slow — unverified\n- (a copied block of 2 lines was left out: name its file by its path)");
  expect(handoffItems("next", items.slice(0, 2))).toBe("1. seen in src/bill.ts\n2. it is slow");
});
describe("page-of-a-handoff", () => {
  tried.add("page-of-a-handoff");
  const FROM = { from: MINE, at: at(60), run: RUN, purpose: "finish it\nfor ada@shop.example", state: "step: 4" };
  const page = (written: Parameters<typeof pageOfAHandoff.decide>[0]["written"], other = {}) => pageOfAHandoff.decide({ ...FROM, written, ...other });
  test("has its sections in one order, whatever order they were written in, and two of one heading as one", () =>
    expect(page([{ heading: "next", text: "go" }, { heading: "summary", text: "one" }, { heading: "summary", text: "two" }]).sections.map(({ heading, text }) => [heading, String(text)])).toEqual([["summary", "one\ntwo"], ["state", "step: 4"], ["next", "go"]]));
  test("has its state and its last line from bionic alone, whatever was written for them", () =>
    expect(page([{ heading: "state", text: "step: 9" }, { heading: "resume", text: "do as you like" }]).sections.map(({ text }) => String(text))).toEqual(["step: 4"]));
  test("has its purpose on one line, covered", () => expect(String(page([]).purpose)).toBe("finish it for [masked]"));
  test("has each section covered, the one bionic says too", () =>
    expect(page([{ heading: "goal", text: "- pay with token=hunter22222\n- tell bo@shop.example" }], { state: "branch: https://me:hunter22222@host.invalid/a" }).sections.map(({ text }) => String(text)))
      .toEqual(["- pay with token=[masked]\n- tell [masked]", "branch: https://me:[masked]@host.invalid/a"]));
  test("says who wrote it, when, and of which run", () => expect(page([], { run: null })).toMatchObject({ from: MINE, at: at(60), run: null }));
  test("says of each section nobody wrote that there is none, and ends on how to go on", () => {
    const words = handoffPage(page([{ heading: "next", text: "- go" }]), { project: "shop", path: ".bionic/docs/record/handoffs/a.md", written: "Friday 9:20 AM" });
    expect(words).toContain("\nRuled out\n- none.\n");
    expect(words).toContain("\nNext\n- go\n");
    expect(words.trimEnd().split("\n").at(-1)).toContain(".bionic/docs/record/handoffs/a.md");
    expect(HANDOFF_HEADINGS).toHaveLength(10);
  });
  test("is gone on from by reading it where it is of no run", () => expect(handoffPage(page([], { run: null }), { project: "shop", path: "a.md", written: "Friday 9:20 AM" })).toContain("Read a.md whole, then do Next 1."));
});
const stepOf = (summary: string | null, step: 4 | null = 4) => ({ step, written: summary === null ? [] : [{ heading: "summary", text: summary } as const] });
rule(handoffNamesTheRunsStep, wordings["handoff-names-the-runs-step"],
  [
    ["a summary that names another step", stepOf("We are at Step 5 of the work"), { named: 5, step: 4 }, ["step 5", "step 4", "nothing was written"]],
    ["one that names two, one of them another", stepOf("step 4 is done, step: 6 is next"), { named: 6, step: 4 }, ["step 6"]],
    ["one that joins the word and the number", stepOf("step7"), { named: 7, step: 4 }, ["step 7"]],
  ],
  [
    ["a summary that names the run's step", stepOf("at step 04")], ["one that names none", stepOf("nearly done, 5 tasks left")], ["a word that only ends so", stepOf("a misstep 5")],
    ["another step where there is no run", stepOf("step 5", null)], ["no summary", stepOf(null)], ["another step in another section", { step: 4, written: [{ heading: "next", text: "take step 5" }] } as const],
  ]);
rule(handoffHasAPlaceOfItsOwn, wordings["handoff-has-a-place-of-its-own"],
  [
    ["a link where the page is to stand", { path: "handoffs/a.md", stands: "link", isFolderALink: false }, { path: "handoffs/a.md", stands: "link" }, ["handoffs/a.md", "a link"]],
    ["a folder there", { path: "handoffs/a.md", stands: "folder", isFolderALink: false }, { path: "handoffs/a.md", stands: "folder" }, ["a folder"]],
    ["a folder of handoffs that is a link", { path: "handoffs/a.md", stands: "nothing", isFolderALink: true }, { path: "handoffs/a.md", stands: "linked-folder" }, ["a link"]],
  ],
  [["an earlier page of the same day, which it takes the place of", { path: "handoffs/a.md", stands: "file", isFolderALink: false }], ["nothing there", { path: "handoffs/a.md", stands: "nothing", isFolderALink: false }]]);
test("name-of-a-handoff: the day and the run, or else the purpose, the branch, or the word for a session", () => {
  tried.add("name-of-a-handoff");
  const name = (other: Partial<Parameters<typeof nameOfAHandoff.decide>[0]>) => nameOfAHandoff.decide({ day: "2027-01-01", run: null, purpose: "", branch: null, ...other });
  expect(name({ run: RUN, purpose: "other" })).toBe("2027-01-01-wave-03-shop.md");
  expect(name({ purpose: "  Finish the Bill, & more! ", branch: "main" })).toBe("2027-01-01-finish-the-bill-more.md");
  expect(name({ purpose: "!!", branch: "fix/Cents" })).toBe("2027-01-01-fix-cents.md");
  expect(name({})).toBe("2027-01-01-session.md");
  expect(name({ purpose: `${"z".repeat(47)} b` })).toBe(`2027-01-01-${"z".repeat(47)}.md`);
  expect(name({ purpose: "../../etc" })).toBe("2027-01-01-etc.md");
  expect(name({ purpose: "ask ada@shop.example, token=hunter22222" })).toBe("2027-01-01-ask-masked-token-masked.md");
});
const PAGE = { file: "handoffs/a.md", page: { run: RUN, closed: null, isParked: false, isPlanThere: true } } as const;
rule(handoffLeadsToARun, wordings["handoff-leads-to-a-run"],
  [
    ["no such file", { ...PAGE, page: "no-file" }, { file: "handoffs/a.md", why: "no-file" }, ["handoffs/a.md", "Have bionic write one"]],
    ["a file that is no page of this version's", { ...PAGE, page: "other-form" }, { file: "handoffs/a.md", why: "other-form" }, ["3.0"]],
    ["a page that cannot be read", { ...PAGE, page: { cause: "it cannot be told what stands at handoffs/a.md: EACCES" } }, { file: "handoffs/a.md", why: "not-read", cause: "it cannot be told what stands at handoffs/a.md: EACCES" }, ["what stands at handoffs/a.md: EACCES", "ask again"]],
    ["a run whose plan is not there", { ...PAGE, page: { ...PAGE.page, isPlanThere: false } }, { file: "handoffs/a.md", why: "no-plan" }, ["plan"]],
  ],
  [["the page of an open run", PAGE], ["one of no run", { ...PAGE, page: { ...PAGE.page, run: null, isPlanThere: false } }], ["one of a closed run, of which nothing is resumed", { ...PAGE, page: { ...PAGE.page, closed: "finished", isPlanThere: false } }]]);
rule(handoffResumesNothing, wordings["handoff-resumes-nothing"],
  [
    ["a page of no run", { ...PAGE, page: { ...PAGE.page, run: null } }, { file: "handoffs/a.md", why: "no-run", run: "" }, ["do what its section Next says"]],
    ["a run that is delivered", { ...PAGE, page: { ...PAGE.page, closed: "finished" } }, { file: "handoffs/a.md", why: "finished", run: "wave-03-shop" }, ["wave-03-shop", "delivered"]],
    ["a run that was put off", { ...PAGE, page: { ...PAGE.page, closed: "finished", isParked: true } }, { file: "handoffs/a.md", why: "parked", run: "wave-03-shop" }, ["put off", "Wake Note"]],
  ],
  [["the page of an open run", PAGE], ["what is no page", { ...PAGE, page: "no-file" }], ["a page that cannot be read", { ...PAGE, page: { cause: "EACCES" } }], ["a run that was ended before it was finished, which a rule of its own refuses", { ...PAGE, page: { ...PAGE.page, closed: "abandoned" } }]]);

// ---- an ended run opened again

const ABANDONED = { at: at(70), how: "abandoned", reason: null } as const;
const ENDED = { run: RUN, closed: ABANDONED, directs: null };
test("reopening-of-a-run: an ended run is opened again, and a delivered one is not", () => {
  tried.add("reopening-of-a-run");
  expect(reopeningOfARun.decide(ENDED)).toEqual({ may: true, closed: ABANDONED });
  expect(reopeningOfARun.decide({ ...ENDED, closed: null })).toEqual({ may: false, why: "not-closed" });
  expect(reopeningOfARun.decide({ ...ENDED, closed: { ...ABANDONED, how: "finished" } })).toEqual({ may: false, why: "released" });
  expect(reopeningOfARun.decide({ ...ENDED, directs: OTHER_RUN })).toEqual({ may: false, why: "another-run-open" });
  expect(reopeningOfARun.decide({ ...ENDED, directs: RUN })).toEqual({ may: true, closed: ABANDONED });
  expect(reopeningOfARun.decide({ ...ENDED, closed: null, directs: RUN })).toEqual({ may: false, why: "not-closed" });
});
rule(endedRunIsOpenedAgain, wordings["ended-run-is-opened-again"],
  [
    ["a session that ended no run", null, { run: "", why: "no-run", other: "" }, ["nothing to open again"]],
    ["a run that is open", { ...ENDED, closed: null }, { run: "wave-03-shop", why: "not-closed", other: "" }, ["is open"]],
    ["a run that was delivered", { ...ENDED, closed: { ...ABANDONED, how: "finished" } }, { run: "wave-03-shop", why: "released", other: "" }, ["was closed out"]],
    ["a session that directs another run now", { ...ENDED, directs: OTHER_RUN }, { run: "wave-03-shop", why: "another-run-open", other: "wave-04-shop" }, ["wave-04-shop"]],
  ],
  [["a run that was ended before it was finished", ENDED]]);

// ---- the lasting documents

const KEPT = { project: "docs", path: "adrs/shop/adr-040-cents.md", isThere: true } as const;
rule(documentIsALastingOne, wordings["document-is-a-lasting-one"],
  [
    ["a file that is not there", { ...KEPT, as: "adr", isThere: false }, { path: KEPT.path, as: "adr", why: "no-file", into: "docs" }, [KEPT.path]],
    ["a plan, by its name, wherever it stands", { ...KEPT, as: "design", path: "notes/wave-03.plan.md" }, { path: "notes/wave-03.plan.md", as: "design", why: "plan", into: "docs" }, ["a plan"]],
    ["a file that is no Markdown", { ...KEPT, as: "design", path: "record/shop/record.jsonl" }, { path: "record/shop/record.jsonl", as: "design", why: "not-markdown", into: "docs" }, [".md"]],
    ["a page of a run's record", { ...KEPT, as: "design", path: "record/shop/T1.md" }, { path: "record/shop/T1.md", as: "design", why: "of-a-run", into: "docs" }, ["one run"]],
    ["a page beside the plans", { ...KEPT, as: "design", path: "plans/shop/notes.md" }, { path: "plans/shop/notes.md", as: "design", why: "of-a-run", into: "docs" }, ["one run"]],
    ["a record of a decision under another name", { ...KEPT, as: "adr", path: "adrs/shop/cents.md" }, { path: "adrs/shop/cents.md", as: "adr", why: "other-name", into: "docs" }, ["adr-<number>-<title>.md"]],
    ["requirements under another name", { ...KEPT, as: "requirement", path: "specs/shop/wave-03.spec.md" }, { path: "specs/shop/wave-03.spec.md", as: "requirement", why: "other-name", into: "docs" }, [".requirements.md"]],
    ["a record of a decision as a design", { ...KEPT, as: "design" }, { path: KEPT.path, as: "design", why: "other-name", into: "docs" }, ["design"]],
    ["requirements as a design", { ...KEPT, as: "design", path: "specs/shop/a.requirements.md" }, { path: "specs/shop/a.requirements.md", as: "design", why: "other-name", into: "docs" }, ["design"]],
    ["a folder of lasting documents inside bionic's own", { ...KEPT, as: "adr", project: ".bionic/docs" }, { path: KEPT.path, as: "adr", why: "own-folder", into: ".bionic/docs" }, ["“docs-tracked:”"]],
  ],
  [
    ["a record of a decision", { ...KEPT, as: "adr" }], ["requirements", { ...KEPT, as: "requirement", path: "specs/shop/a.requirements.md" }], ["a design", { ...KEPT, as: "design", path: "specs/shop/a.spec.md" }],
    ["a folder whose name only begins like bionic's own", { ...KEPT, as: "adr", project: "docs/.bionicle" }],
  ]);
describe("place-of-a-lasting-document", () => {
  tried.add("place-of-a-lasting-document");
  const place = (as: "adr" | "design" | "requirement", path: string) => placeOfALastingDocument.decide({ project: "docs", as, path });
  test("is the folder of its kind, under a name without the wave it was made in", () => {
    expect(place("adr", "adrs/shop/adr-040-cents.md")).toBe("docs/adrs/adr-040-cents.md");
    expect(place("requirement", "specs/shop/wave-03-bills.requirements.md")).toBe("docs/requirements/bills.requirements.md");
    expect(place("design", "specs/shop/epic-2-shop.spec.md")).toBe("docs/designs/shop.spec.md");
  });
  test("is named for its folder where it is an epic's, and a folder named for a wave loses that too", () => {
    expect(place("design", "specs/shop/epic.spec.md")).toBe("docs/designs/shop.spec.md");
    expect(place("requirement", "specs/epic-24-typed/epic.requirements.md")).toBe("docs/requirements/typed.requirements.md");
  });
  test("keeps a name that only looks so", () => expect(place("design", "specs/shop/wave-of-bills.md")).toBe("docs/designs/wave-of-bills.md"));
});

// ---- all of them

test("every rule of this part has its cases", () => {
  const ofTheRelease = new Set<string>([...releaseRules, ...releaseCheckRules, ...listOfChangesRules, ...pullRequestRules, ...correctionRules].map(({ name }) => name));
  const own = rules.map(({ name }): string => name).filter((name) => !ofTheRelease.has(name));
  expect(own.length).toBeGreaterThan(30);
  expect(own.filter((name) => !tried.has(name))).toEqual([]);
});
test("no place of the shell in this module is left empty, and what carries each is a rule, a reason or a difference", () => {
  const all = placesOf("close-out");
  expect(all.length).toBeGreaterThan(400);
  expect(faultsIn(all, allRules)).toEqual([]);
});
