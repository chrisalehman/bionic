// An ended run opened again. One that was ended before it was finished goes on as it was, and one that was closed out does not.
import type { RunName } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import type { RunState } from "../run/types.ts";
import type { Reopening } from "./types.ts";

export interface EndedRun extends Pick<RunState, "run" | "closed"> {
  /** The open run the session directs now. */
  readonly directs: RunName | null;
}
function reopening({ run, closed, directs }: EndedRun): Reopening {
  if (closed === null) return { may: false, why: "not-closed" };
  if (closed.how === "finished") return { may: false, why: "released" };
  return directs !== null && directs !== run ? { may: false, why: "another-run-open" } : { may: true, closed };
}
export const reopeningOfARun = chooses({
  name: "reopening-of-a-run",
  decides: "A run that was ended before it was finished can be opened again. One that was closed out cannot, and neither can any while the session directs another.",
  appliesTo: "tool",
  decide: reopening,
});
export const endedRunIsOpenedAgain = refuses({
  name: "ended-run-is-opened-again",
  decides: "Only the run this session ended is opened again, and only where it can be.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  /** Null where the session has no run at all. */
  decide: (ended: EndedRun | null): { readonly run: string; readonly why: "no-run" | Extract<Reopening, { readonly may: false }>["why"]; readonly other: string } | null => {
    if (ended === null) return { run: "", why: "no-run", other: "" };
    const found = reopening(ended);
    return found.may ? null : { run: ended.run, why: found.why, other: found.why === "another-run-open" ? ended.directs ?? "" : "" };
  },
});

export const reopeningRules = [reopeningOfARun, endedRunIsOpenedAgain] as const;
