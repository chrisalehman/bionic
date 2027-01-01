// The guardrail on a shell command.
import { beforeCommand } from "../operations/events/before-shell-command.ts";
import { type Handler, SILENT } from "./handler.ts";

export const beforeShellCommand: Handler<"before-shell-command"> = async (input, course) => ({ ...SILENT, refusals: await beforeCommand(input, course) });
