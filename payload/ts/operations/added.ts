// An entry that ends what stands in a run. Another session may have ended the same thing since the run was read, so the entry is added
// first, and the run as it then stands says whether it is the one that did it.
import type { RunName } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { RunState } from "../domain/run/types.ts";
import { notKept } from "../formats/change.ts";
import type { RunEntry } from "../formats/records/run-record.ts";
import type { Store } from "../system/store.ts";
import type { Adding } from "./numbered.ts";
import { tried } from "./kept.ts";
import { addToRun, runOf } from "./runs.ts";

export interface Added {
  /** The run with the entry in its record. */
  readonly run: RunState;
  /** Whether the entry changed anything. One that came second did not. */
  readonly counts: boolean;
}
/** Adds an entry for a call to an open run, and says what came of it, or in words why that is not known. */
export async function addAndRead({ run }: Pick<RunState, "run">, entry: RunEntry["entry"], { call, caller: { session }, ...working }: Adding): Promise<Result<Added, string>> {
  const fault = notKept(await addToRun(run, session, entry, working, call));
  if (fault !== null) return failed(fault);
  const after = await tried(thereStill(run, working.store));
  return after.ok ? succeeded({ run: after.value, counts: !after.value.notCounted.some(({ entry: one }) => one.call === call && one.entry.kind === entry.kind) }) : after;
}
async function thereStill(run: RunName, store: Store): Promise<RunState> {
  const state = await runOf(run, store);
  if (state === null) throw new Error(`the run ${run} was taken away while it was read`);
  return state;
}
