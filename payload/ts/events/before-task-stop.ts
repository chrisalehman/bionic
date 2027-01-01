// The guardrail on stopping a background task.
import type { Handler } from "./handler.ts";

export const beforeTaskStop: Handler<"before-task-stop"> = async () => "not-built";
