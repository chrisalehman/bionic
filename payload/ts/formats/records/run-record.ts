// Everything that happened in a run, in the order it happened. What the run has come to is worked out from it and stored nowhere.
import { fixedName } from "../../core/ids.ts";
import { type CopiedOut, idPart, type RecordFormat } from "../format.ts";
import { agent, commit, decision, digest, direction, directionAtPrompt, directionToBegin, entryHead, overrideKey, session, task, worktree } from "../parts.ts";
import { absolutePath, flag, id, listOf, maskedText, members, oneOf, orNull, text, type ValueOf, variants, wholeNumber, wordedText } from "../shape.ts";

const reply = id("reply");
const instruction = id("instruction");
const permission = id("permission");
const opinion = id("opinion");
const question = id("open-question");
const ruling = id("ruling");

const shape = members({
  ...entryHead,
  entry: variants("kind", {
    /** The one session that directs the run from here on. It is named only when the principal directs that the run begins or is resumed there. */
    "orchestrator-named": { session, direction: directionToBegin },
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
    "approval-given": { of: text, documents: listOf(digest), early: flag, direction },
    /** Of the early approval or of the approval itself, which may both have been given. */
    "approval-withdrawn": { of: text, early: flag, direction },
    "decision-put": { decision, question: text, options: listOf(text), recommended: orNull(text) },
    /** The direction is null where the orchestrator ruled itself. */
    "decision-ruled": { decision, ruling: text, direction: orNull(direction) },
    /** A ruling in the principal's words on what no decision asks yet. It stands until it is withdrawn or the run is closed. */
    "standing-ruling-given": { ruling, words: text, direction },
    "standing-ruling-withdrawn": { ruling, direction },
    "waiver-given": { of: text, commit, reason: text, direction },
    "halt-given": { words: text, direction },
    "halt-ended": { direction },
    /** The task is null where it binds every agent, and the direction where the orchestrator gave it itself. */
    "instruction-given": { instruction, words: text, task: orNull(task), direction: orNull(direction) },
    /** To one agent, which has it from here on. Added a second time it changes nothing. */
    "instruction-shown": { instruction, agent },
    "instruction-ended": { instruction, how: oneOf("withdrawn", "settled") },
    /** Its use is named by the call the principal was asked about, which the direction holds. */
    "override-given": { key: overrideKey, commit, direction: directionAtPrompt },
    "standing-permission-given": { permission, action: text, object: text, direction: directionAtPrompt },
    "standing-permission-withdrawn": { permission, direction },
    "allowance-raised": { allowance: text, to: wholeNumber, direction },
    "action-permitted": { action: text, object: text, question: text, decision: orNull(decision), command: orNull(maskedText), direction },
    "criterion-test-changed": { criterion: text, from: text, to: text, direction },
    "open-question-asked": { question, words: text },
    "open-question-closed": { question, how: oneOf("answered", "cause-gone") },

    // ---- tasks and landings

    "plan-changed": { digest, reason: text },
    /** The worktree is null for a task that changes no file. */
    "task-started": { task, worktree: orNull(worktree) },
    "task-dropped": { task, reason: text, direction: orNull(direction) },
    "task-ready": { task, commit },
    /** The commit a landing would move the working branch to, and the head of that branch it was made on. */
    "landing-prepared": { task, commit, base: commit },
    "landed": { task, commit },
    "landing-returned": { task, reason: text },

    // ---- evidence and reviews

    "evidence-recorded": { step: wholeNumber, name: text, value: text, commit: orNull(commit), file: orNull(absolutePath) },
    "walk-recorded": { criteria: listOf(text), commit, passed: flag, file: absolutePath },
    /** The digest is of the review's file, and its findings and causes name the review by it. */
    "review-recorded": { question: text, commit, reviewer: orNull(agent), file: absolutePath, digest, result: text },
    "finding-recorded": { review: digest, finding: wholeNumber, cause: wholeNumber, severity: text, reach: text, title: text },
    "cause-resolved": { review: digest, cause: wholeNumber, resolution: oneOf("fix", "defer", "refute"), reason: text, task: orNull(task), direction: orNull(directionAtPrompt) },
    "opinion-asked": { opinion, question: text, documents: listOf(digest) },
    "opinion-given": { opinion, result: text, file: orNull(absolutePath) },

    // ---- the rest

    /** Something done outside bionic's tools. */
    "manual-action": { action: text, reason: text },
    "entry-corrected": { of: text, reads: text, reason: text },
    "context-used": { step: wholeNumber, tokens: wholeNumber },
    "pending-action-told": { action: text, about: text },
    /** It was seen and nothing is done for it. That holds while the facts it was found by are the ones of this digest. */
    "pending-action-acknowledged": { action: text, about: text, facts: digest, reason: text },
    /** The failure is null where it was sent. */
    "notification-sent": { about: text, failure: orNull(text) },
    "document-rendered": { document: id("document"), digest },
    "close-out-part-done": { part: text },
    /** Every ending of a call of the close-out adds it, so that the next call may begin. */
    "close-out-call-ended": { closeOut: id("close-out") },
    "run-closed": { how: oneOf("finished", "abandoned"), reason: orNull(text) },
    /** The run is as it was before it was closed. */
    "run-opened-again": {},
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
