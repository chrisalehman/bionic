// A prompt as it is submitted.
import type { Handler } from "./handler.ts";

export const promptSubmitted: Handler<"prompt-submitted"> = async () => "not-built";
