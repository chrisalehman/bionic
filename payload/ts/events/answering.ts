// How a listed event is answered whatever its handler does: before the harness stops waiting, and where the event fails closed never
// with "no objection" in place of a decision that was not made.
import type { SessionId, ToolCallId } from "../core/ids.ts";
import { pathOf, write } from "../formats/format.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import { wordingOfMessage } from "../messages/message.ts";
import type { OnHeard } from "../operations/activation.ts";
import type { Means } from "../operations/apply.ts";
import { ownIdentity } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import { putEntry } from "../system/store.ts";
import type { Handler } from "./handler.ts";
import { joined } from "./joining.ts";
import { type EventResult, NOTHING, undecided } from "./event-result.ts";
import { deadlineOf, type EventInput, type EventName, TABLE } from "./table.ts";

/** The longest the system is waited for when it is asked which process this is. */
const IDENTITY_MS = 5000;

/** Told of each guardrail that refused because its time was over. It gives nothing back, so that the answer does not wait for it. */
export type OnLate = (event: EventName, of: { readonly session: SessionId; readonly toolCall?: ToolCallId }) => void;

/**
 * Adds to the session's record that a guardrail refused late, so that a person who asks why a call was blocked finds it. No rule
 * rests on the entry, and the refusal stands without it: where it cannot be written it is let go.
 */
export function lateEntries({ store, clock }: Means): OnLate {
  return (event, { session, toolCall = null }) => {
    const at = clock.now();
    const add = async (): Promise<void> => {
      const core = await ownIdentity(deadlineIn(IDENTITY_MS));
      if (!core.ok) return;
      await putEntry(pathOf(store.protected, sessionRecord.place, { session }), write(sessionRecord, { at, core: core.value, session, call: toolCall, override: null, entry: { kind: "answer-was-late", event } }));
    };
    void add().catch(() => {});
  };
}

/**
 * It is the handler's own answer where that comes before the deadline. A handler that fails fails this call too, unless it had told of
 * a refusal: the harness is then given a failed answer, on which an event that fails closed blocks.
 */
export async function answerEvent<Name extends EventName>(name: Name, handler: Handler<Name>, input: EventInput<Name>, means: Means, unwanted: AbortSignal, late: OnLate = () => {}, heard: OnHeard = () => {}): Promise<EventResult> {
  heard(input);
  const { clock } = means;
  const seconds = deadlineOf(name);
  const deadline = clock.passed() + seconds;
  const stop = new AbortController();
  if (unwanted.aborted) stop.abort();
  unwanted.addEventListener("abort", () => stop.abort(), { once: true });

  const told: { refusal: EventResult | null } = { refusal: null };
  const refused = (one: EventResult): boolean => one.decision === "refused";
  const own = async (): Promise<EventResult> => {
    const answer = await handler(input, {
      ...means, deadline, over: stop.signal,
      refused: (one) => {
        const outcome = joined(one);
        if (refused(outcome)) told.refusal ??= outcome;
      },
    });
    return answer === "not-built" ? undecided(name, wordingOfMessage({ message: "event-not-built", facts: { event: name } })) : joined(answer);
  };
  let callOff = (): void => {};
  const overdue = new Promise<null>((giveUp) => {
    callOff = clock.after(seconds, () => {
      // Given up first: a handler that ends at once when it is stopped is late all the same.
      giveUp(null);
      stop.abort();
    });
  });
  try {
    const outcome = await Promise.race([own(), overdue]);
    // A long computation keeps the timer from firing, so the clock is asked too.
    if (outcome !== null && clock.passed() < deadline) return outcome;
    if (!TABLE[name].closed) return NOTHING;
    if (outcome !== null && refused(outcome)) return outcome;
    if (told.refusal !== null) return told.refusal;
    late(name, input);
    return undecided(name, wordingOfMessage({ message: "event-late", facts: { seconds } }));
  } catch (fault) {
    if (told.refusal !== null) return told.refusal;
    throw fault;
  } finally {
    callOff();
  }
}
