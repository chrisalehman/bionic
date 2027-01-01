// What a shell command that failed showed.
import type { Handler } from "./handler.ts";

export const afterFailedShellCommand: Handler<"after-failed-shell-command"> = async () => "not-built";
