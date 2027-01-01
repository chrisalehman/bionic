// The guardrail on a shell command.
import type { Handler } from "./handler.ts";

export const beforeShellCommand: Handler<"before-shell-command"> = async () => "not-built";
