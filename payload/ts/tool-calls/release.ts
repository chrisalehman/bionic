// The handlers of release's tools.
import { check, correct, propose, publish, show, writePart } from "../operations/tools/release.ts";
import type { HandlersIn } from "./handler.ts";

export const release = {
  release_propose: propose,
  release_publish: publish,
  release_correct: correct,
  release_check: check,
  "release_write-part": writePart,
  release_show: show,
} as const satisfies HandlersIn<"release">;
