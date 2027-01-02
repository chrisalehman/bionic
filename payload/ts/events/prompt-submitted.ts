// A prompt as it is submitted.
import { atPrompt } from "../operations/events/prompt-submitted.ts";
import { type Handler, SILENT } from "./handler.ts";

export const promptSubmitted: Handler<"prompt-submitted"> = async ({ session, agent, folder, prompt }, course) =>
  ({ ...SILENT, says: await atPrompt({ session, agent, folder, text: prompt.raw }, course) });
