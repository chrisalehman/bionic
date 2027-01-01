// The guardrail on a file write.
import type { Handler } from "./handler.ts";

export const beforeFileWrite: Handler<"before-file-write"> = async () => "not-built";
