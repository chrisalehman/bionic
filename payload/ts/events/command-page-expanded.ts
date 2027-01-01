// Activation by a command page of bionic's.
import { atCommandPage } from "../operations/events/command-page-expanded.ts";
import { type Handler, SILENT } from "./handler.ts";

export const commandPageExpanded: Handler<"command-page-expanded"> = async (input, course) => ({ ...SILENT, ...(await atCommandPage(input, course)) });
