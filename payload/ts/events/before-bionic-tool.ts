// The guardrail on a call of one of bionic's own tools.
import { beforeTool } from "../operations/events/before-bionic-tool.ts";
import { type Handler, SILENT } from "./handler.ts";

export const beforeBionicTool: Handler<"before-bionic-tool"> = async (input, course) => ({ ...SILENT, refusals: await beforeTool(input, course) });
