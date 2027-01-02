// The handlers of release's tools.
import { check, correct, publish, show, writePart } from "../operations/tools/release.ts";
import { type HandlersIn, NOT_BUILT } from "./handler.ts";

export const release = {
  release_propose: NOT_BUILT,
  release_publish: publish,
  release_correct: correct,
  release_check: check,
  "release_write-part": writePart,
  release_show: show,
} as const satisfies HandlersIn<"release">;
