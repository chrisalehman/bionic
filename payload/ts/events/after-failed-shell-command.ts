// What a shell command that failed showed.
import { afterFailedCommand } from "../operations/events/after-failed-shell-command.ts";
import { type Handler, SILENT } from "./handler.ts";

export const afterFailedShellCommand: Handler<"after-failed-shell-command"> = async (input, course) => ({ ...SILENT, context: await afterFailedCommand(input, course) });
