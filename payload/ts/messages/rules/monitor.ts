// What the rules of `domain/monitor/` say.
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

export const wordings: Wordings<Facts> = {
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
