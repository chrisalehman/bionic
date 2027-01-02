// The rules on what is still to be said: a second opinion, a question that is open, a yes given before its time, and an instruction that an
// agent was not shown.
import type { AgentId, DecisionId, TaskId } from "../../core/ids.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import { PLAN, RELEASE } from "../plan/steps.ts";
import type { Instruction, OpenQuestion } from "../run/types.ts";
import { isDecisionNumber } from "./decisions.ts";
import { unreadInstructions } from "./instructions.ts";
import { type GivenOpinionOnAText, isOpen, type OpinionToAsk, opinionToAsk, type OpinionWanted } from "./opinions.ts";
import { type QuestionAbout, whatItWaitsOn } from "./questions.ts";
import type { QuestionWait } from "./types.ts";

// ---- a second opinion

export const opinionToAskFor = chooses({
  name: "opinion-to-ask-for",
  decides: "A fresh agent is asked about a text once: about all of it the first time, and after a change about the change, with what the last answer left open. Where nobody answered it is asked again.",
  appliesTo: "tool",
  decide: (wanted: OpinionWanted): OpinionToAsk => opinionToAsk(wanted),
});

/** What is to go on with a second opinion on it, and that opinion as it stands. */
export interface OnAnOpinion {
  readonly of: "call" | "design";
  /** Null where none was given on the text as it is. */
  readonly stands: GivenOpinionOnAText | null;
}
type Opinion = { readonly of: "call" | "design"; readonly reason: string };
export const objectionIsAnsweredBeforeACall = refuses({
  name: "objection-is-answered-before-a-call",
  decides: "What the orchestrator decides by itself, and a design, go no further while a second opinion objects: they are changed, or kept with the reason why the better design it names does not fit.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ of, stands }: OnAnOpinion): Opinion | null => (stands !== null && isOpen(stands) ? { of, reason: stands.reason } : null),
});
export const onlyAnObjectionIsKeptOver = refuses({
  name: "only-an-objection-is-kept-over",
  decides: "A reason to keep a text over an objection is taken only where a second opinion on that very text objects.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ of, stands }: OnAnOpinion): { readonly of: "call" | "design" } | null => (stands?.result === "objects" ? null : { of }),
});
export const noOpinionWasGiven = tells({
  name: "no-opinion-was-given",
  decides: "Where a second opinion was asked for and none came, the work goes on without one and the agent is told why none came.",
  appliesTo: "tool",
  decide: ({ of, stands }: OnAnOpinion): Opinion | null => (stands?.result === "no-answer" ? { of, reason: stands.reason } : null),
});

// ---- an open question

export const whatAnOpenQuestionWaitsOn = chooses({
  name: "what-an-open-question-waits-on",
  decides: "An open question waits on the principal unless the run's record settles it, or will: a question whose cause is gone is closed without them.",
  appliesTo: "tool",
  decide: ({ question, on }: { readonly question: OpenQuestion; readonly on: QuestionAbout }): QuestionWait => whatItWaitsOn(question, on),
});
export const decisionIsRuledAndNotClosed = refuses({
  name: "decision-is-ruled-and-not-closed",
  decides: "The question of a decision is ended by a ruling on it. Closing it would rule nothing.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision }: { /** The one the question asks. Null where it asks none. */ readonly decision: DecisionId | null }): { readonly decision: string } | null => (decision === null ? null : { decision }),
});
export const onlyAnOpenQuestionIsClosed = refuses({
  name: "only-an-open-question-is-closed",
  decides: "A question is closed only while it is open.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, open }: { readonly given: string; readonly open: readonly OpenQuestion["question"][] }): { readonly given: string; readonly open: readonly string[] } | null => {
    const names: readonly string[] = open;
    return names.includes(given) ? null : { given, open: names };
  },
});

// ---- a yes before its time

/** What the principal is asked about each time, whatever they said before: what cannot be taken back, and the steps of the run itself. */
const EACH_TIME: ReadonlySet<string> = new Set(["merge", "push", "rewrite", "tag", RELEASE, "judge", "check-from", PLAN, "amend"]);
export const earlyApprovalLeavesOutWhatIsAskedEachTime = refuses({
  name: "early-approval-leaves-out-what-is-asked-each-time",
  decides: "No yes is given in advance to a step of the run, to its plan or a change of it, to its release, to a merge, a push, a tag or a rewriting of history, nor to a decision, which has an answer of its own.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ of }: { readonly of: string }): { readonly of: string } | null => (EACH_TIME.has(of) || of.startsWith("step") || isDecisionNumber(of) ? { of } : null),
});

export const earlyApprovalIsOfWhatATaskWaitsFor = refuses({
  name: "early-approval-is-of-what-a-task-waits-for",
  decides: "A yes is given in advance only to an approval that a task of the plan waits for, by the very name the task has for it. It would cover nothing else.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ of, waitedFor }: { readonly of: string; readonly waitedFor: readonly string[] }): { readonly of: string; readonly waitedFor: readonly string[] } | null => (waitedFor.includes(of) ? null : { of, waitedFor }),
});

// ---- an instruction to an agent

/** An agent at work, and the instructions of its run. */
export interface InstructedAgent {
  /** Null for an agent that was started for no task. */
  readonly task: TaskId | null;
  readonly agent: AgentId;
  readonly instructions: readonly Instruction[];
}
type Instructed = { readonly instructions: readonly string[] };
const unread = ({ task, agent, instructions }: InstructedAgent): Instructed | null => {
  const found = unreadInstructions(instructions, task, agent);
  return found.length === 0 ? null : { instructions: found.map(({ instruction, words }) => `${instruction}: ${words}`) };
};
export const instructionIsToldToItsAgent = tells({
  name: "instruction-is-told-to-its-agent",
  decides: "An agent is told each instruction that is to every agent or to its task once, with the next call of a tool it makes.",
  appliesTo: "tool-call-ended",
  decide: unread,
});
/** The answer shows them, so the commit that is tried again after it is let through. */
export const noCommitUnderUnreadInstructions = refuses({
  name: "no-commit-under-unread-instructions",
  decides: "An agent commits only once it was shown every instruction that binds it.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [],
  decide: unread,
});

export const questionRules = [
  opinionToAskFor, objectionIsAnsweredBeforeACall, onlyAnObjectionIsKeptOver, noOpinionWasGiven,
  whatAnOpenQuestionWaitsOn, decisionIsRuledAndNotClosed, onlyAnOpenQuestionIsClosed, earlyApprovalLeavesOutWhatIsAskedEachTime, earlyApprovalIsOfWhatATaskWaitsFor,
  instructionIsToldToItsAgent, noCommitUnderUnreadInstructions,
] as const;
