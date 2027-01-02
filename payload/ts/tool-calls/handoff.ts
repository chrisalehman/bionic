// The handlers of handoff's tools.
import { writeHandoff } from "../operations/tools/handoff.ts";
import type { HandlersIn } from "./handler.ts";

export const handoff = {
  handoff_write: ({ given: { purpose, sections }, ...called }) => writeHandoff({ purpose: purpose ?? null, sections }, called),
} as const satisfies HandlersIn<"handoff">;
