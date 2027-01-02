// Everything that happened in a run, in the order it happened. What the run has come to is worked out from it and stored nowhere.
import { fixedName } from "../../core/ids.ts";
import { ALLOWANCES } from "../documents/head.ts";
import { type CopiedOut, idPart, type RecordFormat } from "../format.ts";
import { agent, commit, decision, digest, direction, directionAtPrompt, directionToBegin, entryHead, overrideKey, session, task, worktree } from "../parts.ts";
import { absolutePath, addedListOf, addedOrNull, flag, id, listOf, maskedText, members, oneOf, orNull, type Shape, text, type ValueOf, variants, wholeNumber, wordedText } from "../shape.ts";

const reply = id("reply");
const instruction = id("instruction");
const permission = id("permission");
const earlyApproval = id("early-approval");
const opinion = id("opinion");
const question = id("open-question");
const ruling = id("ruling");
/**
 * The orchestrator's call behind a ruling of its own: the cause, where its mend belongs, and the minutes that adds. `kept` says why it
 * stands over an objection of the second opinion, and is null where there was none.
 */
const ownRuling = members({ cause: text, belongs: text, adds: wholeNumber, kept: orNull(text) });
/** Where what an instruction asks lives on after the run: a task that builds it in, a requirement, a file, or the principal's own file of instructions. */
const home = variants("is", { task: { task }, requirement: { requirement: wordedText }, carried: { path: wordedText }, file: {} });
/**
 * What a question is about. What the record says of that thing tells whether the question still waits for the principal, and what it
 * holds. An approval says which document it changes, and null where it is for no change.
 */
const about = variants("is", {
  approval: { approval: wordedText, changes: orNull(oneOf("requirements", "design", "plan")) },
  decision: { decision },
  /** More than a limit leaves the task. */
  limit: { task },
  /** A word of the principal's on the task. */
  task: { task },
  "review-passes": {},
  cause: { review: digest, cause: wholeNumber },
  waiver: { of: wordedText },
  criterion: { criterion: wordedText },
  "held-merge": {},
  /** What the run hands on, and what it delivered. */
  "carried-forward": {},
  delivery: {},
});
/**
 * Whether a landing goes through the landing queue or is made by hand. It is settled when the landing is prepared: the program may end
 * before it adds the entry, and the reader that adds it then knows of the landing only what was prepared.
 */
const wayToLand = oneOf("queue", "by-hand");

const allowance = oneOf(...ALLOWANCES);
/** What an answer to a decision gives beside the ruling, as soon as it is given. */
const grantsOf = <Answer>(answer: Shape<Answer>) => listOf(variants("what", {
  "approval": { answer, approval: text, words: text },
  "allowance": { answer, allowance, to: wholeNumber },
  /** The plan whose change the principal was shown, so that no answer adopts another text. */
  "plan": { answer, shown: digest },
  /** The version, and each bad result of it that the decision showed. */
  "release-over": { answer, commit, bad: listOf(members({ of: text, says: text })) },
  /** By its name, and by the file of its review and its number there. */
  "cause": { answer, cause: text, review: digest, number: wholeNumber, resolution: oneOf("fix", "defer") },
}));
const YES_OR_NO = oneOf("yes", "no");
const wordsOfADecision = { holds: listOf(text), undoing: oneOf("easy", "costly", "never"), undoingWhy: text, principle: orNull(text), facts: listOf(text), why: text, changed: orNull(text) };
/** A decision with every word it was put in, so that it can be shown and put again, and each answer does what the principal was shown. */
const wholeDecision = variants("form", {
  "options": { ...wordsOfADecision, measures: listOf(text), options: listOf(members({ text, patch: flag, values: listOf(text) })), recommends: wholeNumber, grants: grantsOf(wholeNumber) },
  "yes-or-no": { ...wordsOfADecision, yes: text, no: text, recommends: YES_OR_NO, grants: grantsOf(YES_OR_NO) },
});
/** How a decision was settled. `own` is the orchestrator's, with what it rests on and the minutes it adds. */
const settledDecision = variants("how", {
  "option": { option: wholeNumber },
  "yes-or-no": { answer: YES_OR_NO },
  "rejected": { words: text },
  "own": { rule: text, cause: text, belongs: text, adds: wholeNumber, kept: orNull(text) },
});

const shape = members({
  ...entryHead,
  entry: variants("kind", {
    /** The one session that directs the run from here on. It is named only when the principal directs that the run begins or is resumed there. */
    /** `from` is the session that directed the run as this one took it up, and null where none did. Where another directs it by then, the entry does not count. */
    "orchestrator-named": { session, from: orNull(session), direction: directionToBegin },
    "setting-chosen": { setting: text, value: text, direction },
    "setting-withdrawn": { setting: text, direction },
    "step-taken": { step: wholeNumber },

    // ---- what was put to the principal, and what they said

    /**
     * The sentence and the reply line are what the tool printed, to the letter: they are looked for in the turn's last message,
     * and a reply counts only once both were found there. So neither may be empty, for that would be found in any message. The
     * digest is of every document and value the question names.
     */
    "reply-awaited": { reply, turn: wholeNumber, digest, replies: listOf(wordedText), sentence: wordedText, replyLine: wordedText },
    /** Added a second time it changes nothing. */
    "reply-shown": { reply },
    /**
     * The commit it was given at, which a yes to no document counts for. Null where that is not kept. An early one has a number, and its
     * digests are of the text of each task that waited for it, for the document it is of is not there yet.
     */
    "approval-given": { of: text, documents: listOf(digest), commit: addedOrNull(commit), early: flag, number: addedOrNull(earlyApproval), direction },
    /** Of the early approval or of the approval itself, which may both have been given. */
    "approval-withdrawn": { of: text, early: flag, direction },
    "decision-put": { decision, question: text, options: listOf(text), recommended: orNull(text), whole: addedOrNull(wholeDecision) },
    /** The direction is null where the orchestrator ruled itself. */
    "decision-ruled": { decision, ruling: text, settled: addedOrNull(settledDecision), direction: orNull(direction) },
    /** A ruling in the principal's words on what no decision asks yet. It stands until it is withdrawn or the run is closed. */
    "standing-ruling-given": { ruling, words: text, direction },
    "standing-ruling-withdrawn": { ruling, direction },
    "waiver-given": { of: text, commit, reason: text, direction },
    "halt-given": { words: text, direction },
    "halt-ended": { direction },
    /**
     * It binds the agents of its task, or its one agent, and every agent where both are null. The direction is null where the
     * orchestrator gave it itself. `own` is then what it ruled on, where it ruled.
     */
    "instruction-given": { instruction, words: text, task: orNull(task), agent: addedOrNull(agent), direction: orNull(direction), own: addedOrNull(ownRuling) },
    /** To one agent, which has it from here on. Added a second time it changes nothing. */
    "instruction-shown": { instruction, agent },
    /** The home is null for one withdrawn, and the direction where the orchestrator ended it itself. */
    "instruction-ended": { instruction, how: oneOf("withdrawn", "settled"), home: addedOrNull(home), direction: addedOrNull(direction) },
    /** Its use is named by the call the principal was asked about, which the direction holds. */
    "override-given": { key: overrideKey, commit, direction: directionAtPrompt },
    /** The words are the principal's. Null where they were not kept. */
    "standing-permission-given": { permission, action: text, object: text, words: addedOrNull(text), direction: directionAtPrompt },
    "standing-permission-withdrawn": { permission, direction },
    /** The minutes it adds to the run. Null where nobody said. */
    "allowance-raised": { allowance: text, to: wholeNumber, adds: addedOrNull(wholeNumber), direction },
    "action-permitted": { action: text, object: text, question: text, decision: orNull(decision), command: orNull(maskedText), direction: directionAtPrompt },
    /** `why` the design's test was no longer the right one. Null in an entry from before it was kept. */
    "criterion-test-changed": { criterion: text, from: text, to: text, why: addedOrNull(wordedText), direction },
    /** One about nothing the record knows more of is null there, and waits for the principal. */
    "open-question-asked": { question, words: text, about: addedOrNull(about) },
    /** The reason is null where the answer says it, and the direction where the orchestrator closed it itself. */
    "open-question-closed": { question, how: oneOf("answered", "cause-gone"), reason: addedOrNull(wordedText), direction: addedOrNull(direction) },

    // ---- tasks and landings

    "plan-changed": { digest, reason: text },
    /** The worktree is null for a task that changes no file. */
    "task-started": { task, worktree: orNull(worktree) },
    "task-dropped": { task, reason: text, direction: orNull(direction) },
    "task-ready": { task, commit },
    /** The commit a landing would move the working branch to, and the head of that branch it was made on. */
    "landing-prepared": { task, commit, base: commit, how: wayToLand },
    "landed": { task, commit, how: wayToLand },
    /** The direction is theirs where they had the task taken out of the landing queue, and null where its landing failed. */
    "landing-returned": { task, reason: text, direction: addedOrNull(direction) },

    // ---- evidence and reviews

    /** `failed` names the test files that failed in a full test run, as the run names them. */
    "evidence-recorded": { step: wholeNumber, name: text, value: text, failed: addedListOf(text), commit: orNull(commit), file: orNull(absolutePath) },
    /** The environments are those the walk was made in, by the names the plan gives them. */
    "walk-recorded": { criteria: listOf(text), environments: addedListOf(text), commit, passed: flag, file: absolutePath },
    /** The digest is of the review's file, and its findings and causes name the review by it. */
    "review-recorded": { question: text, commit, reviewer: orNull(agent), file: absolutePath, digest, result: text },
    "finding-recorded": { review: digest, finding: wholeNumber, cause: wholeNumber, severity: text, reach: text, title: text },
    "cause-resolved": { review: digest, cause: wholeNumber, resolution: oneOf("fix", "defer", "refute"), reason: text, task: orNull(task), direction: orNull(directionAtPrompt) },
    /** A task made for something else mends this cause too. What is decided for the cause stays in its resolution. */
    "cause-linked": { review: digest, cause: wholeNumber, task },
    /** What the release's known limits say of a cause that ships, where that was given after the decision on the cause. */
    "cause-sentence-given": { review: digest, cause: wholeNumber, sentence: wordedText },
    /**
     * The orchestrator's call on why the fixes for one question of the review do not converge: what the last one missed, the cause,
     * where its mend belongs, what is decided and the minutes that adds. `kept` says why it stands over an objection of the second
     * opinion, and is null where there was none.
     */
    "diagnosis-recorded": { question: text, missed: text, cause: text, belongs: text, adds: wholeNumber, kept: orNull(text), decided: wordedText },
    "opinion-asked": { opinion, question: text, documents: listOf(digest) },
    /** The reason is what the agent said, or why no answer came. */
    "opinion-given": {
      opinion, result: text, reason: addedOrNull(text),
      /** Where the code is that an objection says does the same already, by file and line. Null where it names none. */
      stands: addedOrNull(text),
      file: orNull(absolutePath),
    },
    /** The text stands as it is over what the opinion objects to, for this reason. */
    "opinion-kept": { opinion, reason: text },
    /** The change landed all the same. What the objection says stands in the opinion. */
    "landing-objected-to": { task, commit, opinion },
    /** The task answers what the opinion objects to in a change that landed. The last one it was given to counts. */
    "objection-given-to-task": { opinion, task, reason: text },

    // ---- the rest

    /** Something done outside bionic's tools. The direction is null where the orchestrator decided on it alone. */
    "manual-action": { action: text, reason: text, direction: addedOrNull(direction) },
    "entry-corrected": { of: text, reads: text, reason: text },
    "context-used": { step: wholeNumber, tokens: wholeNumber },
    "pending-action-told": { action: text, about: text },
    /** It was seen and nothing is done for it. That holds while the facts it was found by are the ones of this digest. */
    "pending-action-acknowledged": { action: text, about: text, facts: digest, reason: text },
    /** The failure is null where it was sent. */
    "notification-sent": { about: text, failure: orNull(text) },
    "document-rendered": { document: id("document"), digest },
    /** The page another session goes on from. A later one of the same day stands at the same path. */
    "handoff-written": { page: absolutePath },
    "close-out-part-done": { part: text },
    /** Every ending of a call of the close-out adds it, so that the next call may begin. */
    "close-out-call-ended": { closeOut: id("close-out") },
    "run-closed": { how: oneOf("finished", "abandoned"), reason: orNull(text) },
    /** The run is as it was before it was closed. */
    "run-opened-again": {},
    /** A commit was made, and the event before the call that made it let none through. The commit is the head of its checkout after that call. */
    "commit-not-admitted": { commit },
  }),
});
export interface RunEntry extends ValueOf<typeof shape> {}

export const runRecord: RecordFormat<RunEntry, "run"> & CopiedOut = {
  form: "record",
  name: "run-record",
  version: 1,
  place: { in: "protected-store", names: [fixedName("runs"), idPart("run"), fixedName("record.jsonl")] },
  copy: { in: "record-folder", names: [fixedName("record.jsonl")] },
  shape,
};
