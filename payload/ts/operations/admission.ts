// Admission control's record, as an operation reads it and ends slots in it. Every session on the machine writes to the one record.
import type { slotsGivenBackAtTheEnd } from "../domain/admission/slot-rules.ts";
import { addEntry } from "../formats/change.ts";
import { type AdmissionEntry, admissionRecord } from "../formats/home-store/admission-record.ts";
import type { Store } from "../system/store.ts";
import { apply, type Working } from "./apply.ts";
import { failsOnUnread, recordAt } from "./kept.ts";

/**
 * A damaged line is passed over: whoever left it may be gone, and no slot of the machine would ever be given back for it. A record that
 * cannot be read at all gives nothing, for then no slot is known.
 */
export const admissionEntries = (store: Store): Promise<readonly AdmissionEntry[]> =>
  recordAt(admissionRecord, {}, store, (one) => { if (typeof one.found === "string") failsOnUnread(one); });

/** Ends these slots, as a rule of admission control chose them. Of two ends of one slot the first counts, so nobody is waited for. */
export async function endSlots(ends: ReturnType<typeof slotsGivenBackAtTheEnd.decide>, working: Working): Promise<void> {
  for (const entry of ends) {
    const kept = await apply(addEntry(admissionRecord, {}, { at: working.clock.now(), entry }), working);
    if (kept.gave !== "done") throw new Error(`the slot ${entry.request} was not given back: ${kept.gave === "failed" ? kept.why : kept.gave}`);
  }
}
