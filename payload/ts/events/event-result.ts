// What goes back to the harness, and what does where no rule decided. It loads only types and the table, because the core must be able
// to refuse when nothing else of the program loads.
import type { Wording } from "../messages/wording.ts";
import { type EventName, TABLE } from "./table.ts";

/** What goes back to the harness. The adapter writes it in the harness's fields. */
export interface EventResult {
  /** "none" says neither yes nor no: the harness goes on as it would without bionic. */
  readonly decision: "refused" | "asked" | "allowed" | "none";
  /** One for each refusal, or for each question, in the order of the rules. */
  readonly reasons: readonly Wording[];
  readonly context: readonly Wording[];
  readonly raisedTimeLimitMs: number | null;
  readonly notice: Wording | null;
}

export const NOTHING: EventResult ={ decision: "none", reasons: [], context: [], raisedTimeLimitMs: null, notice: null };

/** The result where no rule decided: an event that fails closed refuses with these words, and any other says nothing. */
export const undecided = (name: EventName, why: Wording): EventResult =>(TABLE[name].closed ? { ...NOTHING, decision: "refused", reasons: [why] } : NOTHING);
