// What the monitor's pass says, beside what a rule says: the title of a notification, and why one did not go.
import type { Wordings } from "../wording.ts";

/** What a notification is about, as its title names it. */
export type Titled = "a-question" | "a-prompt" | "an-action" | "the-end" | "a-test";

export type Facts = {
  /** The title goes to the principal's phone, so it names the run and nothing it holds. The run is empty text where none is known. */
  readonly "notification-is-titled": { readonly prefix: string; readonly run: string; readonly of: Titled };
  readonly "notification-did-not-go": {
    readonly why: "no-file" | "no-topic" | "not-a-topic" | "unread" | "refused" | "no-connection" | "late" | "no-longer-wanted";
    readonly topicFile: string;
    readonly topicName: string;
    /** What the system or the service answered, and empty text where neither did. */
    readonly answer: string;
  };
};

const TITLES: { readonly [Of in Titled]: (run: string) => string } = {
  "a-question": (run) => `${run}: waiting on you`, "a-prompt": () => "waiting on you", "an-action": (run) => `${run}: look at the session`, "the-end": (run) => `${run} is finished`, "a-test": () => "setup test",
};
const answered = (answer: string): string => (answer === "" ? "" : ` (${answer})`);

export const wordings: Wordings<Facts> = {
  "notification-is-titled": ({ prefix, run, of }) => `${prefix === "" ? "" : `${prefix} `}${TITLES[of](run)}`,
  "notification-did-not-go": ({ why, topicFile, topicName, answer }) => {
    switch (why) {
      case "no-file": return `${topicFile} is no file`;
      case "no-topic": return `${topicFile} names no ${topicName}`;
      case "not-a-topic": return `${topicName} in ${topicFile} is no topic, which is made of letters, digits, “_” and “-”`;
      case "unread": return `${topicFile} could not be read${answered(answer)}`;
      case "refused": return `the notification service answered ${answer}`;
      case "no-connection": return `the notification service could not be reached${answered(answer)}`;
      case "late": return "the notification service did not answer in time";
      case "no-longer-wanted": return "the core ended before it was sent";
    }
  },
};
