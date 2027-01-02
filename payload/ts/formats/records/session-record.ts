// Everything that happened in a session and belongs to no run: its plan, its agents, what the principal chose at the permission
// prompt, what was seen before an agent started, and what the harness reported of its shell.
import { fixedName } from "../../core/ids.ts";
import { idPart, type RecordFormat } from "../format.ts";
import { agent, call, commit, entryHead, overrideKey, run, session, task, worktree } from "../parts.ts";
import { absolutePath, addedListOf, addedOrNull, flag, id, listOf, maskedText, members, oneOf, orNull, processIdentity, text, type ValueOf, variants, wholeNumber } from "../shape.ts";

const request = id("stop-request");
const question = id("open-question");

const shape = members({
  ...entryHead,
  entry: variants("kind", {
    /**
     * The versions of bionic and of the harness, and the process that started the core, with the name of its program: a core that
     * the harness did not start can be told by that name afterwards.
     */
    "core-started": { bionic: text, harness: text, startedBy: members({ process: processIdentity, program: text }) },
    /** The guardrails apply from here on. */
    "session-activated": { page: text },
    "session-plan-set": { plan: absolutePath, run: orNull(run) },
    "turn-started": { turn: wholeNumber },
    "turn-ended": { turn: wholeNumber },

    /**
     * What was seen of the project and the machine before an agent starts. Each part but the first is null where it could not be
     * read, which is no figure. The latest entry of a session counts, so one that found a place it cannot write takes back an
     * earlier one that could.
     */
    "readiness-probed": {
      canWrite: members({ project: flag, stateFolder: flag }), branch: orNull(text), commit: orNull(commit), uncommitted: orNull(wholeNumber),
      otherSessions: orNull(wholeNumber), cores: orNull(wholeNumber), memoryKb: orNull(wholeNumber), freeDiskKb: orNull(wholeNumber),
    },

    // ---- the agent list. An agent's entry is known by the tool call that starts the agent.

    /** The name is the one that call gave, and null where it gave none. */
    "agent-started": { agentCall: call, name: orNull(text), role: orNull(text), run: orNull(run), task: orNull(task), worktree: orNull(worktree), brief: orNull(id("document")) },
    /**
     * `not-started`: the start was refused after its entry was made, because another start stands before it in this record, and no
     * agent came of it.
     */
    "agent-entry-closed": { agentCall: call, how: oneOf("ended", "closed", "confirmed-stopped", "not-started") },
    /** A message set the agent to work again. */
    "agent-entry-opened-again": { agentCall: call },
    /** An agent of another session works for this one from here on. Its entry stands in the record of that session alone. */
    "agent-adopted": { agentCall: call, from: session, reason: orNull(text) },
    /** The agent's time begins again at this entry. The minutes are null where it is as long as it was. */
    "agent-time-extended": { agentCall: call, minutes: orNull(wholeNumber), reason: text },
    /** Beside those its brief names and those added before. */
    "agent-files-added": { agentCall: call, files: listOf(text), reason: text },
    /** More than one start waits for its agent, and nothing says which of them this agent is of. */
    "agents-not-told-apart": { agentCalls: listOf(call), agent },
    /**
     * The harness reported an agent's start with no id for the agent. A tool call with no agent's id is the session's own, so from
     * here on no call can be told from an agent's, until another core starts in the session.
     */
    "agent-started-without-id": {},
    /**
     * Whether the agent was on the agent list as the request was made. One for an agent that was not lets a single stop go on, and
     * is used by it; so the two are never taken for each other.
     */
    "stop-requested": { request, agent, listed: flag, reason: text },

    // ---- what the harness reported, and what was answered

    "permission-chosen": { question: text, chosen: oneOf("allowed", "denied") },
    /** A completed shell call in the foreground was reported as failed. Its command is not kept. */
    "failure-shown": { shellCall: call, exitLine: text },
    /** The one command that must fail is about to run. Added before the call, so that one that is never reported on is seen to be missing. */
    "failing-command-intended": { shellCall: call },
    /** How that command was reported. */
    "failing-command-reported": { shellCall: call, as: oneOf("passed", "failed") },
    /**
     * What was refused and the words of each refusal, in the order of the rules: who asks the principal for an override shows them both.
     * The action is null where nobody can show it, as in an entry from before it was kept.
     */
    "refused": { rules: listOf(text), key: orNull(overrideKey), action: addedOrNull(maskedText), said: addedListOf(maskedText) },
    "answer-was-late": { event: text },
    /** An action that is looked at again once its call is over. */
    "action-let-through": { action: text, object: text },
    "told": { what: text, about: text },
    "open-question-asked": { question, words: text },
    "open-question-closed": { question, how: oneOf("answered", "cause-gone") },
  }),
});
export interface SessionEntry extends ValueOf<typeof shape> {}

export const sessionRecord: RecordFormat<SessionEntry, "session"> = {
  form: "record",
  name: "session-record",
  version: 1,
  place: { in: "protected-store", names: [fixedName("sessions"), idPart("session"), fixedName("record.jsonl")] },
  shape,
};
