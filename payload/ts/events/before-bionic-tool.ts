// The guardrail on every tool of bionic's own. It says who may call which, and it is the one place where the principal is asked.
import { beforeTool } from "../operations/events/before-bionic-tool.ts";
import { type Handler, SILENT } from "./handler.ts";

export const beforeBionicTool: Handler<"before-bionic-tool"> = async (input, course) => ({ ...SILENT, ...(await beforeTool(input, course)) });
