// What an idle session must be told, as each pass of the monitor works it out afresh. Which messages there are is a parameter of each
// type, so that the rule that finds something and the wording of it are held to the same names.
import type { FactsShape, Message } from "../../core/rule.ts";
import type { Timestamp } from "../../core/time.ts";
import type { MachineSettings } from "../../formats/home-store/machine-settings.ts";

type AnyMessage = Message<string, FactsShape>;

/** What a message is about tells it from the same message about something else, at every pass. */
interface About<Says extends AnyMessage> {
  readonly message: Says;
  readonly about: string;
}

/** What the record shows and nobody has been told yet. */
export interface News<Says extends AnyMessage> extends About<Says> {
  readonly at: Timestamp;
}

/** Something the session must do. */
export interface PendingAction<Says extends AnyMessage> extends About<Says> {
  readonly since: Timestamp;
  /** When an idle session is started for it. */
  readonly due: Timestamp;
}

/** What goes to the principal's phone. */
export interface Notification<Says extends AnyMessage> extends About<Says> {
  readonly to: NonNullable<MachineSettings["notifications"]>;
}

/** What one pass decides. */
export interface PassDecision<Says extends AnyMessage> {
  readonly pending: readonly PendingAction<Says>[];
  /** An idle session has something due, so a turn is asked for. */
  readonly requestTurn: boolean;
  readonly notify: readonly Notification<Says>[];
}
