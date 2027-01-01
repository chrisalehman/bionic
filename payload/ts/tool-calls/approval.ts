// The handlers of approval's tools.
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const approval = {
  approval_request: NOT_BUILT,
  approval_record: NOT_BUILT,
  approval_raise: NOT_BUILT,
  approval_show: NOT_BUILT,
} as const satisfies HandlersIn<"approval">;
