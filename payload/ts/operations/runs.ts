// What the store holds of a run, gathered for whoever handles an event or a tool call. It reads the files; what the entries add up to
// is the domain's to say.
import type { RunName } from "../core/ids.ts";
import { stateOf } from "../domain/run/state.ts";
import type { RunState } from "../domain/run/types.ts";
import { replyUse } from "../formats/claims/reply-use.ts";
import { runBegun } from "../formats/claims/run-begun.ts";
import { runRecord } from "../formats/records/run-record.ts";
import type { Store } from "../system/store.ts";
import { type OnUnread, recordAt, valueAt, valuesOf } from "./kept.ts";

/**
 * The state of a run, for a rule to rest on, and null where no run of this name was begun in the project. A damaged line may be the very
 * one the rule would rest on, so with one there is none.
 */
export async function runOf(run: RunName, store: Store): Promise<RunState | null> {
  const unread: OnUnread = (what) => { throw new Error(what); };
  const begun = await valueAt(runBegun, { run }, "the file of the run's beginning", store, unread);
  if (begun === null) return null;
  const entries = await recordAt(runRecord, { run }, "the run's record", store, unread);
  const replies = entries.flatMap(({ entry }) => (entry.kind === "reply-awaited" ? [entry.reply] : []));
  const replyUses = await valuesOf(replies, (reply) => valueAt(replyUse, { run, reply }, `the use of reply ${reply}`, store, unread));
  return stateOf({ run, begun, entries, replyUses });
}
