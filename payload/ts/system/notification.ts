// What leaves the machine for the principal's phone: one message to a topic of ntfy.sh, and nowhere else is anything sent. Whoever knows
// the topic reads what goes there, so it is read from the principal's own file at each send and kept nowhere, and no failure holds it: what
// the runtime says of a send that failed may name the address, and the address is the topic.
import { randomBytes } from "node:crypto";
import { failed, type Result, succeeded } from "../core/result.ts";
import { bytesOf, readAnyText } from "./files.ts";
import { deadlineIn } from "./signals.ts";

/** The file of settings that holds the topic, and the topic's name in it. */
export interface TopicPlace {
  readonly topicFile: string;
  readonly topicName: string;
}
export type NoTopic =
  | { readonly why: "no-file" | "no-topic" | "not-a-topic" }
  | { readonly why: "unread"; readonly code: string };
/** Why a message did not go. */
export type NotSent =
  | NoTopic
  | { readonly why: "refused"; readonly status: number }
  | { readonly why: "no-connection"; readonly code: string | null }
  | { readonly why: "late" | "no-longer-wanted" };

export interface PhoneMessage {
  readonly title: string;
  readonly text: string;
  readonly priority: "normal" | "high" | "urgent";
}

/** A word for a test message, which nobody can guess and no one takes for a yes or a no: six letters from a to p. */
export const wordToTypeBack = (): string => randomBytes(3).toString("hex").replace(/./g, (one) => String.fromCharCode(97 + Number.parseInt(one, 16)));

/** The longest one send may take, in milliseconds. */
export const SEND_MS = 5000;
const SERVICE = "https://ntfy.sh";

/** The topic as the file gives it now: of several lines that name it the last, without the quotes around it. */
export async function topicAt({ topicFile, topicName }: TopicPlace): Promise<Result<string, NoTopic>> {
  const file = await readAnyText(topicFile);
  if (!file.ok) return failed({ why: "unread", code: file.error.code });
  if (file.value === null) return failed({ why: "no-file" });
  const named = file.value.replaceAll("\r", "").split("\n").map((line) => line.replace(/^[ \t]+|[ \t]+$/g, "").replace(/^export[ \t]+/, "")).filter((line) => line.startsWith(`${topicName}=`));
  const topic = (named.at(-1) ?? "").slice(topicName.length + 1).replace(/^"|"$/g, "").replace(/^'|'$/g, "");
  if (topic === "") return failed({ why: "no-topic" });
  return /^[A-Za-z0-9_-]+$/.test(topic) ? succeeded(topic) : failed({ why: "not-a-topic" });
}

/** A header is one line of plain letters. The service reads any other letter where the title is written in the form mail has for it. */
function headerOf(title: string): string {
  const line = title.replace(/\p{Cc}+/gu, " ");
  return /^[ -~]*$/.test(line) ? line : `=?UTF-8?B?${Buffer.from(bytesOf(line)).toString("base64")}?=`;
}

/** Sends one message, and says that it went only where the service says that it took it. */
export async function sendToPhone(place: TopicPlace, { title, text, priority }: PhoneMessage, over: AbortSignal, service = SERVICE): Promise<Result<"sent", NotSent>> {
  const topic = await topicAt(place);
  if (!topic.ok) return topic;
  const late = deadlineIn(SEND_MS);
  const stop = new AbortController();
  const end = (): void => stop.abort();
  void late.passed.then(end);
  over.addEventListener("abort", end);
  if (over.aborted) end();
  try {
    const answer = await fetch(`${service}/${topic.value}`, {
      method: "POST", body: text, redirect: "manual", signal: stop.signal,
      headers: { Title: headerOf(title), ...(priority === "normal" ? {} : { Priority: priority }) },
    });
    return answer.ok ? succeeded("sent") : failed({ why: "refused", status: answer.status });
  } catch (fault) {
    if (over.aborted) return failed({ why: "no-longer-wanted" });
    if (late.isPast()) return failed({ why: "late" });
    const code = fault instanceof Error && "code" in fault ? fault.code : null;
    return failed({ why: "no-connection", code: typeof code === "string" && /^\w+$/.test(code) ? code : null });
  } finally {
    over.removeEventListener("abort", end);
  }
}
