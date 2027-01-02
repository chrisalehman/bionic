// A notification on its way to the principal's phone: what the domain says goes there is put into words here and sent. The monitor's pass,
// the close of a run and the event of a permission prompt send theirs by this one function.
import type { Message } from "../core/rule.ts";
import type { FactsByRule } from "../domain/declared.ts";
import type { finishedRunNotification, PassNotice, permissionPromptNotification } from "../domain/monitor/turn-and-notice.ts";
import type { Notification } from "../domain/monitor/types.ts";
import { wordingOfMessage } from "../messages/message.ts";
import { wordingOfRule } from "../messages/rule.ts";
import type { Facts, Titled } from "../messages/tell/monitor.ts";
import type { Wording } from "../messages/wording.ts";
import { type NotSent, sendToPhone, type TopicPlace } from "../system/notification.ts";

/** Every notification bionic sends of a run. */
export type Notice = Notification<PassNotice> | NonNullable<ReturnType<typeof permissionPromptNotification> | ReturnType<typeof finishedRunNotification>>;

const TITLED: { readonly [Name in Notice["message"]["message"]]: Titled } = {
  "waiting-question-is-notified": "a-question", "permission-prompt-is-notified": "a-prompt",
  "action-not-taken-is-notified": "an-action", "action-still-due-is-notified": "an-action", "finished-run-is-notified": "the-end",
};
const wordsOf = <Name extends Notice["message"]["message"]>({ message, facts }: Message<Name, FactsByRule[Name]>): Wording => wordingOfRule({ rule: message, facts });

/** Sends one, and gives why it did not go, in words that may be kept, or null where it went. The topic is read as it is sent. */
export async function notify({ message, to, priority }: Notice, over: AbortSignal, service?: string): Promise<Wording | null> {
  const title = wordingOfMessage({ message: "notification-is-titled", facts: { prefix: to.titlePrefix.trimEnd(), run: "run" in message.facts ? message.facts.run : "", of: TITLED[message.message] } });
  const sent = await sendToPhone(to, { title, text: wordsOf(message), priority }, over, service);
  return sent.ok ? null : wordingOfMessage({ message: "notification-did-not-go", facts: notGone(to, sent.error) });
}

/** Why one did not go. */
export const notGone = ({ topicFile, topicName }: TopicPlace, fault: NotSent): Facts["notification-did-not-go"] => ({ why: fault.why, topicFile, topicName, answer: answerOf(fault) });

const answerOf = (fault: NotSent): string => ("status" in fault ? String(fault.status) : "code" in fault ? fault.code ?? "" : "");
