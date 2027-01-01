// The guardrail on stopping a background task.
import { beforeStop } from "../operations/events/before-task-stop.ts";
import { type Handler, SILENT } from "./handler.ts";

export const beforeTaskStop: Handler<"before-task-stop"> = async (input, course) => ({ ...SILENT, refusals: await beforeStop(input, course) });
