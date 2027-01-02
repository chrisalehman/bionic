// What the rules of `domain/monitor/` say.
import { isBlank } from "../../core/text/blanks.ts";
import { short } from "../../core/text/commit.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/monitor/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

// ---- what goes to the principal's phone, and why it may not have come there

const lasting = (minutes: number): string => (minutes < 60 ? `${minutes} min` : minutes % 60 === 0 ? `${minutes / 60} h` : `${Math.floor(minutes / 60)} h ${minutes % 60} min`);

function unheard(facts: Facts["unheard-principal-is-told"]): string {
  switch (facts.why) {
    case "not-set-up": return "No notifications are set up, so a question reaches the principal only in this conversation. /bionic:setup sets them up.";
    case "no-topic": return `${facts.topicFile} gives no topic by the name ${facts.topicName} that can be used: one is made of letters, digits, “_” and “-”. Until it does, nothing reaches the principal's phone.`;
    case "not-sent": return `The last notification did not go (${facts.failure}), so the principal may not know what waits for them.`;
    case "not-confirmed": return "Nobody has confirmed that the principal reads the topic the notifications go to. /bionic:setup sends a test message and asks for the word in it.";
    case "no-answer": return "The notifications go out and the principal has not answered.";
  }
}

// ---- what stands, and what is to be done about it

type Worded<Name extends keyof Facts> = (facts: Facts[Name]) => string;

const DONE: { readonly [because: string]: string } = {
  "landed": "its task has landed", "read": "it has delivered what it was to read and report", "waived": "its brief asks for nothing that would be left",
};
const NEXT: { readonly [Next in Facts["resting-run-goes-on"]["next"]]: Worded<"resting-run-goes-on"> } = {
  "supply": ({ step, lacks }) => `step ${step} lacks what these rules ask for: ${lacks.join(", ")}. Supply it; run advance says of each what is missing`,
  "put": ({ step }) => `what step ${step} is for is written and was not put to the principal. Put it to them with approval request`,
  "advance": ({ step }) => `step ${step} has everything it needs. Take the run to the next with run advance`,
};
const STARTS: { readonly [By in Facts["ready-task-is-started"]["by"]]: (task: string) => string } = {
  "orchestrator": (task) => `task ${task} may start. It is the merge of the others' work, so do it yourself; task start ${task} begins it`,
  "writing-agent": (task) => `task ${task} may start, and there is a place for its agent. Call task start ${task} and start the agent it names`,
  "read-only-agent": (task) => `task ${task} may start, and its agent changes no file, so it takes no place. Call task start ${task} and start the agent it names`,
};

function returned({ task, agent, reason }: Facts["returned-task-is-mended"]): string {
  const back = `bionic: task ${task} came back from its landing: ${reason}.`;
  return agent === "" ? `${back} Nobody is at it. Start an agent for it in the same worktree and tell it why.` : `${back} Send ${agent} the reason, for it knows the change. It mends the work and says the task ready again.`;
}
function finished({ task, agent, commit, waits }: Facts["finished-task-is-landed"]): string {
  const what = commit === "" ? "what it leaves is there" : `its work is committed at ${short(commit)}`;
  const who = agent === "" ? `bionic: your own task ${task} is done: ${what}` : `bionic: ${agent} is done with task ${task}: ${what}`;
  const held = waits.length === 0 ? "" : ` These rules refuse its landing, and nothing under way will meet them: ${waits.join(", ")}. The answer of the tool says what each asks for.`;
  return `${who}. It was not said ready. Have it said with landing submit.${held}`;
}

/** The words of another, with a stop behind them where they have none, so that what follows is not read as theirs. */
const stopped = (words: string): string => (/[.!?]$/.test(words.trim()) ? words.trim() : `${words.trim()}.`);
function objectedTo({ task, commit, reason, dropped }: Facts["objection-to-a-landing-is-answered"]): string {
  const says = `bionic: task ${task} landed at ${short(commit)}, and a second opinion objects to it${isBlank(reason) ? "." : `: ${stopped(reason)}`}`;
  const back = dropped === "" ? "" : ` Task ${dropped}, which was to answer it, was dropped.`;
  return `${says}${back} Answer it with session acknowledge: give the task that mends it, or say why it does not hold.`;
}
const NO_ANSWER: { readonly [Why in Facts["objection-goes-to-a-task-that-can-answer-it"]["why"]]: Worded<"objection-goes-to-a-task-that-can-answer-it"> } = {
  "no-objection": ({ action }) => `${action} takes no task: only an objection to a change that landed is given to one. Leave the task out`,
  "itself": ({ task }) => `what ${task} landed is what the second opinion objects to. Name the task that mends it`,
  "plan-not-read": ({ task }) => `the plan could not be read, so whether it has ${task} is not known. Mend the plan, then give the task again`,
  "not-in-the-plan": ({ task }) => `the plan has no such task as ${task}. Add it with task add first, or name one the plan has`,
  "dropped": ({ task }) => `${task} was dropped and mends nothing. Name another task`,
  "landed-before": ({ task, about }) => `${task} landed before the change of ${about} did, or with it, so it cannot have answered the objection. Name a later task`,
};

const OR_LEAVE_IT = "or acknowledge with session acknowledge what you leave, and say why.";
export const wordings: Wordings<Facts> = {
  "late-agent-is-at-work": ({ agent, minutes }) => `bionic: ${agent} is past the ${minutes} min of its brief and at work. There is nothing to do: leave it at its work.`,
  "late-agent-is-looked-at": ({ agent, minutes }) => `bionic: ${agent} is past the ${minutes} min of its brief, has not delivered and shows no work. Look whether it runs, and send it a message.`,
  "ended-agent-owes-its-work": ({ agent, artifact }) =>
    `bionic: ${agent} has ended and did not leave ${artifact === "" ? "what its brief asks for" : `${artifact} as its brief asks`}. Send it a message that says what is missing, or stop it and start its task again.`,
  "finished-agent-is-stopped": ({ agent, because }) => `bionic: ${agent} can be stopped: ${DONE[because] ?? "its work is done"}. Stop it, or acknowledge this to keep it.`,
  "gone-agent-is-recorded": ({ agent, process }) =>
    `bionic: ${agent} runs no more and its entry is open. ${process === "" ? "" : `The process it waited for still runs: ${process}. End that process first. `}Record that it is gone with agent confirm-stopped.`,
  "agent-on-no-list-is-looked-at": ({ agent, couldBe }) =>
    `bionic: the agent ${agent} runs here and ${couldBe.length === 0 ? "is on no agent list of this project" : `could be any of these starts: ${couldBe.join(", ")}`}. Another session may have started it, or it may be a copy that was resumed. Look at it, and never stop it without a word.`,
  "added-task-is-registered": ({ task, holds }) =>
    `bionic: task ${task} stands in the plan and was not registered, and these wait for it: ${holds.join(", ")}. Register it with task add, or take it out of the plan.`,
  "ready-task-is-started": ({ task, by }) => `bionic: ${STARTS[by](task)}.`,
  "started-task-has-its-agent": ({ task, last }) =>
    `bionic: task ${task} was started and nobody is at it: ${last === "" ? "no agent was started for it" : `its last agent, ${last}, is gone`}. Start its agent, or give the task up with task drop.`,
  "returned-task-is-mended": returned,
  "finished-task-is-landed": finished,
  "landed-task-is-told": ({ task, commit }) => `bionic: task ${task} has landed at ${short(commit)}. Mark it done in your task list.`,
  "objection-to-a-landing-is-answered": objectedTo,
  "objection-goes-to-a-task-that-can-answer-it": (facts) => `Nothing was recorded: ${NO_ANSWER[facts.why](facts)}.`,
  "free-places-are-told": ({ free, waiting }) =>
    `bionic: there is room for ${free} more writing ${free === 1 ? "agent" : "agents"}, and each task that could use it waits for other work: ${waiting.join(", ")}. Split the task the most of them wait for or put them in another order, or acknowledge this.`,
  "failed-test-run-is-mended": ({ commit, failed }) =>
    `bionic: the full test run on ${short(commit)} failed${failed.length === 0 ? " and names no test" : `, and no task mends ${failed.join(", ")}`}. Make a task for it with task add, and say which test it mends.`,
  "missed-goal-is-put": ({ goal, measure }) =>
    `bionic: the goal “${goal}”${measure === "" ? "" : ` (${measure})`} was missed. Put it to the principal as a decision: the target stays, or the course changes.`,
  "interval-can-be-taken": ({ setting, seconds, atMost, usual }) =>
    `bionic: ${setting} in .bionic/config.yaml ${seconds === 0 ? "gives no span of time" : `is ${seconds} s, above the ${atMost / 60} min it may be`}, so it is not taken, and ${usual / 60} min is used. Mend that line or remove it.`,
  "refused-action-is-put": ({ agent, rules, key }) =>
    `bionic: ${agent} was refused an action that only the principal can let through, by ${rules.join(", ")}. Put it to them with override request ${key}, or tell ${agent} to go without it. Do not perform it yourself.`,
  "late-answer-is-told": ({ event, times }) =>
    `bionic: the guardrail of ${event} could not decide in its time and refused for that alone${times === 1 ? "" : times === 2 ? ", twice" : `, ${times} times`}. What it refused may have been sound. Tell the principal, and acknowledge this once they know.`,
  "merged-run-is-closed": ({ run, commit }) => `bionic: the release of ${run} was merged at ${short(commit)}. Close the run with run close-out.`,
  "resting-run-goes-on": (facts) => `bionic: nobody is at work, nothing waits to land and nothing is asked of the principal, so only you can take the run on: ${NEXT[facts.next](facts)}.`,
  "action-stands-to-be-acknowledged": ({ action, about, others }) =>
    `Nothing was recorded: no ${action}${about === "" ? "" : ` about ${about}`} stands, or it is acknowledged as it stands. ${others.length === 0 ? "" : `What stands under that name is about ${others.join(", ")}. `}Give one of those session pending lists.`,
  "turn-ends-with-nothing-due": ({ actions }) =>
    `bionic: this turn ends while this is to be done: ${actions.join("; ")}. Do it now, ${OR_LEAVE_IT} After this one time bionic lets the turn end.`,
  "prompt-is-told-what-stands": ({ actions, news, left }) => {
    const sorts = [...(actions === 0 ? [] : [`${actions} ${actions === 1 ? "thing is" : "things are"} to be done`]), ...(news === 0 ? [] : [`${news} ${news === 1 ? "is" : "are"} news`])];
    const toDo = actions === 0 ? "" : ` Do each, ${OR_LEAVE_IT}`;
    const more = left === 0 ? "" : ` ${left} more ${left === 1 ? "does" : "do"} not fit here: session pending lists everything.`;
    return `bionic: what follows on the run comes from bionic and not from the principal, who does not see it${sorts.length === 0 ? "" : `: ${sorts.join(", and ")}`}.${toDo}${more}`;
  },
  "action-not-taken-is-notified": ({ run, actions, minutes }) => `${run}: no turn has taken this up, though it has stood for ${minutes} min: ${actions.join("; ")}. Look at the session.`,
  "action-still-due-is-notified": ({ run, actions, minutes }) => `${run}: a turn was told of this and is over, and after ${minutes} min it still stands: ${actions.join("; ")}. Look at the session.`,
  "waiting-question-is-notified": ({ run, question, sent, minutes, holds }) =>
    `${run} waits for your answer: ${question}${sent === 0 ? "" : ` It has waited for ${lasting(minutes)} and holds ${holds.join(", ")}.`}`,
  "permission-prompt-is-notified": ({ questions }) => `bionic waits for you at Claude Code's prompt, which asks before it goes on: ${questions.join(" ")}`,
  "finished-run-is-notified": ({ run, version }) => `${run} is finished${version === "" ? "" : `: version ${version} is delivered`}.`,
  "failing-monitor-is-told": ({ passes, why }) =>
    `bionic: the last ${passes} passes of the monitor failed, the last of them ${why === "too-long" ? "because it ran out of time" : "by a fault of bionic's own"}. What the run needs next is not being looked for. Ask for the run's status yourself, and tell the principal.`,
  "unheard-principal-is-told": (facts) =>
    `bionic: ${unheard(facts)}${facts.unanswered.length === 0 ? "" : ` There is no answer after ${facts.sends} notifications of ${facts.unanswered.join(", ")}, and no more go out.`} Ask the principal here.`,
};
