// Everything that happened in a session and belongs to no run: its plan, its agents, what the principal chose at the permission
// prompt, and what the harness reported of its shell.
import { fixedName } from "../../core/ids.ts";
import { idPart, type RecordFormat } from "../format.ts";
import { agent, call, entryHead, overrideKey, run, task, worktree } from "../parts.ts";
import { absolutePath, id, listOf, members, oneOf, orNull, processIdentity, text, type ValueOf, variants, wholeNumber } from "../shape.ts";

const request = id("stop-request");
const question = id("open-question");

const shape = members({
  ...entryHead,
  entry: variants("kind", {
    /** The versions of bionic and of the harness, and the harness's own process, which started the core. */
    "core-started": { bionic: text, harness: text, startedBy: processIdentity },
    /** The guardrails apply from here on. */
    "session-activated": { page: text },
    "session-plan-set": { plan: absolutePath, run: orNull(run) },
    "turn-started": { turn: wholeNumber },
    "turn-ended": { turn: wholeNumber },

    // ---- the agent list. An agent's entry is known by the tool call that starts the agent.

    /** The name is the one that call gave, and null where it gave none. */
    "agent-started": { agentCall: call, name: orNull(text), role: orNull(text), run: orNull(run), task: orNull(task), worktree: orNull(worktree), brief: orNull(id("document")) },
    "agent-entry-closed": { agentCall: call, how: oneOf("ended", "closed", "confirmed-stopped") },
    /** A message set the agent to work again. */
    "agent-entry-opened-again": { agentCall: call },
    /** More than one start waits for its agent, and nothing says which of them this agent is of. */
    "agents-not-told-apart": { agentCalls: listOf(call), agent },
    "stop-requested": { request, agent, reason: text },

    // ---- what the harness reported, and what was answered

    "permission-chosen": { question: text, chosen: oneOf("allowed", "denied") },
    /** A completed shell call in the foreground was reported as failed. Its command is not kept. */
    "failure-shown": { shellCall: call, exitLine: text },
    /** How the one command that must fail was reported. */
    "failing-command-reported": { shellCall: call, as: oneOf("passed", "failed") },
    "refused": { rules: listOf(text), key: orNull(overrideKey) },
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
