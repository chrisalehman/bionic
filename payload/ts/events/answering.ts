// How a listed event is answered whatever its handler does: before the harness stops waiting, and where the event fails closed never
// with "no objection" in place of a decision that was not made.
import { type DeclaredMessage, wordingOfMessage } from "../messages/message.ts";
import type { Clock } from "../system/clock.ts";
import type { Handler } from "./handler.ts";
import { joined, NOTHING, type Outcome } from "./joining.ts";
import { deadlineOf, type EventInput, type EventName, TABLE } from "./table.ts";

/** The outcome where no rule decided: an event that fails closed refuses with the message, and any other says nothing. */
export const undecided = (name: EventName, why: DeclaredMessage): Outcome => (TABLE[name].closed ? { ...NOTHING, decision: "refused", reasons: [wordingOfMessage(why)] } : NOTHING);

/**
 * It is the handler's own answer where that comes before the deadline. A handler that fails fails this call too, unless it had told of
 * a refusal: the harness is then given a failed answer, on which an event that fails closed blocks.
 */
export async function answerEvent<Name extends EventName>(name: Name, handler: Handler<Name>, input: EventInput<Name>, clock: Clock, unwanted: AbortSignal): Promise<Outcome> {
  const seconds = deadlineOf(name);
  const deadline = clock.passed() + seconds;
  const stop = new AbortController();
  if (unwanted.aborted) stop.abort();
  unwanted.addEventListener("abort", () => stop.abort(), { once: true });

  const told: { refusal: Outcome | null } = { refusal: null };
  const refused = (one: Outcome): boolean => one.decision === "refused";
  const own = async (): Promise<Outcome> => {
    const answer = await handler(input, {
      clock, deadline, over: stop.signal,
      refused: (one) => {
        const outcome = joined(one);
        if (refused(outcome)) told.refusal ??= outcome;
      },
    });
    return answer === "not-built" ? undecided(name, { message: "event-not-built", facts: { event: name } }) : joined(answer);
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
    return told.refusal ?? undecided(name, { message: "event-late", facts: { seconds } });
  } catch (fault) {
    if (told.refusal !== null) return told.refusal;
    throw fault;
  } finally {
    callOff();
  }
}
