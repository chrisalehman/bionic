// What the tools on what the principal gives in advance say, beside what a rule says.
import { together } from "../../core/text/lists.ts";
import type { Wordings } from "../wording.ts";

type Given = {
  /** The first is 1, and 0 says that the record kept none. */
  readonly number: number;
  /** When, in the machine's own zone. */
  readonly given: string;
};
export type Facts = {
  readonly "ruling-stands": { readonly number: number };
  readonly "permission-stands": { readonly number: number; readonly action: string; readonly on: string };
  readonly "early-approval-was-given": { readonly number: number; readonly of: string; readonly tasks: readonly string[] };
  readonly "given-in-advance-was-withdrawn": { readonly number: number; readonly what: "ruling" | "permission" | "early-approval" };
  /** The configuration of the project is there and cannot be read. */
  readonly "permission-configuration-not-read": { readonly file: string };
  readonly "given-in-advance-not-recorded": { readonly what: "ruling" | "permission" | "early-approval" | "question" | "withdrawal"; readonly fault: string };
  readonly "question-stays-open": { readonly question: string; readonly fault: string };

  readonly "nothing-given-in-advance": { readonly run: string };
  readonly "ruling-of-run": Given & { readonly words: string };
  /** The words are empty where they were not kept. */
  readonly "permission-of-run": Given & { readonly action: string; readonly on: string; readonly words: string };
  /** The tasks that wait for it, and those of them that were added or changed after it. Both are empty where the run is closed, for nothing waits in it. */
  readonly "early-approval-of-run": Given & { readonly of: string; readonly tasks: readonly string[]; readonly changed: readonly string[] };
};

const NAMES: { readonly [Of in Facts["given-in-advance-not-recorded"]["what"]]: string } = {
  "ruling": "the ruling", "permission": "the permission", "early-approval": "the approval in advance", "question": "the question for an approval in advance", "withdrawal": "the withdrawal",
};
const numbered = (number: number, what: string): string => (number === 0 ? `${what}, with no number to withdraw it by until it is asked for again` : `${number}. ${what}`);
const waits = (tasks: readonly string[]): string => `${together(tasks)} ${tasks.length === 1 ? "waits" : "wait"}`;

/** A task that waits for an approval the principal is asked for in advance. */
interface WaitingTask {
  readonly of: string;
  readonly id: string;
  readonly does: string;
}
/** The question for a yes in advance: the words a list names it by, the question itself by each task, and the line that says what to reply. */
export const earlyApprovalInWords = ({ waiting, reply }: { readonly waiting: readonly WaitingTask[]; readonly reply: string }) => ({
  words: `A yes in advance to ${together([...new Set(waiting.map(({ of }) => of))])}`,
  sentence: [
    "May these go on when they are reached, with no further question to you?",
    ...waiting.map(({ of, id, does }) => `- **${of}**, which ${id} waits for: ${does}`),
    "Your yes stands until you take it back or the run ends. You are asked again about a task that is added or changed after it.",
  ].join("\n"),
  replyLine: `Reply **${reply}**, or say what to change.`,
});

export const wordings: Wordings<Facts> = {
  "ruling-stands": ({ number }) => `bionic: the principal's ruling is recorded as number ${number}. It stands until it is withdrawn or the run is closed.`,
  "permission-stands": ({ number, action, on }) =>
    `bionic: the principal's permission is recorded as number ${number}: ${action}, done to ${on}. A command that does this and nothing else, from the project's folder, goes on with no question, until the permission is withdrawn or the run is closed.`,
  "early-approval-was-given": ({ number, of, tasks }) =>
    `bionic: the principal's yes to ${of} in advance is recorded as number ${number}. ${waits(tasks)} for it no more. A task that is added for it or changed after this is asked about again.`,
  "given-in-advance-was-withdrawn": ({ number, what }) =>
    `bionic: number ${number} is withdrawn. ${what === "ruling" ? "The ruling binds nobody from here on." : what === "permission" ? "The principal is asked again each time." : "A task that waits for the approval and has not started waits for the principal again."}`,
  "permission-configuration-not-read": ({ file }) =>
    `bionic: no permission was recorded, because the project's configuration, ${file}, cannot be read, so which of its own commands ask the principal is not known. Make this call again once it can be read.`,
  "given-in-advance-not-recorded": ({ what, fault }) => `bionic: it could not be made sure that ${NAMES[what]} was recorded: ${fault}. List what stands before you try again.`,
  "question-stays-open": ({ question, fault }) => `bionic: the question ${question} is answered, and could not be closed: ${fault}. Close it.`,

  "nothing-given-in-advance": ({ run }) => `bionic: on the run ${run} nothing stands that the principal gave in advance.`,
  "ruling-of-run": ({ number, given, words }) => `${numbered(number, "A ruling")}, given ${given}: ${words}`,
  "permission-of-run": ({ number, given, action, on, words }) => `${numbered(number, "A permission")}, given ${given}: ${action}, done to ${on}.${words === "" ? " The principal's words were not kept." : ` In the principal's words: ${words}`}`,
  "early-approval-of-run": ({ number, given, of, tasks, changed }) =>
    `${numbered(number, "An approval in advance")}, given ${given}: ${of}.${tasks.length === 0 ? "" : changed.length === 0 ? ` It covers ${together(tasks)}.` : ` It covers no task now, for ${together(changed)} ${changed.length === 1 ? "was" : "were"} added or changed after it. The principal is asked again about ${together(tasks)}.`}`,
};
