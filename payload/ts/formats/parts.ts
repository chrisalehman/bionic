// What more than one format holds: the ids, who wrote, and how the principal said something.
import { id, listOf, members, orNull, processIdentity, text, timestamp, variants } from "./shape.ts";

export const session = id("session");
export const run = id("run");
export const task = id("task");
export const call = id("tool-call");
export const agent = id("agent");
export const worktree = id("worktree");
export const decision = id("decision");
/** A commit, by the whole name git gives it. */
export const commit = id("commit");
/** The SHA-256 of some bytes, in hex. */
export const digest = id("digest");

/** What an override is known by. The rules stand in the order they refused in, and the facts leave out each one its rule marks as measured afresh. */
export const overrideKey = members({ rules: listOf(text), action: members({ kind: text, digest }), facts: digest });

/** What every claimed name holds first: when it was claimed, by which core and in which session. */
export const claimHead = { at: timestamp, core: processIdentity, session };

/** What an entry of a record in the protected store begins with: who wrote it, for which tool call, and the override that call used. */
export const entryHead = { ...claimHead, call: orNull(call), override: orNull(overrideKey) };

/** How the principal said something: by an exact reply that was waited for, by a command typed as a prompt, or by a yes at the permission prompt of one tool call. */
const ways = {
  "waiting-reply": { reply: id("reply"), said: text },
  "typed-command": { said: text },
  "permission-prompt": { call },
};
/** The principal's direction, where nothing below narrows how it may be given. A typed command is none: it directs the beginning and the resuming of a run and nothing else. */
export const direction = variants("how", { "waiting-reply": ways["waiting-reply"], "permission-prompt": ways["permission-prompt"] });
/** Their direction that a run begins or is resumed in a session. No question that waits for a reply asks it. */
export const directionToBegin = variants("how", { "typed-command": ways["typed-command"], "permission-prompt": ways["permission-prompt"] });
/** Their yes to what is asked at the permission prompt every time. It is read from nothing they type, because a program that submits text into the session could type it. */
export const directionAtPrompt = variants("how", { "permission-prompt": ways["permission-prompt"] });
