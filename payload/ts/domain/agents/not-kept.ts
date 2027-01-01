// Why a change to the store was not made.
import type { ChangeResult } from "../../formats/change.ts";

/** Null where it was made. */
export const notKept = (result: ChangeResult): string | null => (result.gave === "done" ? null : result.gave === "failed" ? result.why : result.gave);
