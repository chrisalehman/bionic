// The guardrail on a write with the tools for files.
import { beforeWrite } from "../operations/events/before-file-write.ts";
import { type Handler, SILENT } from "./handler.ts";

export const beforeFileWrite: Handler<"before-file-write"> = async (input, course) => ({ ...SILENT, ...(await beforeWrite(input, course)) });
