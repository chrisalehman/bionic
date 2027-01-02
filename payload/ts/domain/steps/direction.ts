// The one place where the principal's direction is made, from where their words were found. Whoever records something under their name
// is handed it, and can make none.
import type { ToolCallId } from "../../core/ids.ts";
import type { ToolCallFile } from "../../formats/records/tool-call.ts";
import type { PrincipalsDirection, TypedReply } from "./types.ts";

/** A file of a tool call that the call itself has taken up. The harness runs a call that was asked about only on their yes. */
export interface AnsweredCall {
  readonly how: "permission-prompt";
  readonly call: ToolCallId;
  readonly answer: ToolCallFile["answer"];
}
/** A prompt as it was read: whether it may be theirs and is the call of a page that begins or resumes a run is decided there. */
export interface TypedCommand {
  readonly how: "typed-command";
  readonly typed: TypedReply;
}
export type Way<How extends PrincipalsDirection["how"]> = Extract<PrincipalsDirection, { readonly how: How }>;

/** Null where they said nothing of it. */
export function directionFoundIn(found: AnsweredCall): Way<"permission-prompt"> | null;
export function directionFoundIn(found: TypedCommand): Way<"typed-command"> | null;
export function directionFoundIn(found: AnsweredCall | TypedCommand): PrincipalsDirection | null {
  const isTheirs = (said: Said): said is Said & PrincipalsDirection => (found.how === "permission-prompt" ? found.answer.is === "question" : found.typed.fits === "typed-command");
  const said = found.how === "permission-prompt" ? { how: found.how, call: found.call } : { how: found.how, said: "said" in found.typed ? found.typed.said : "" };
  return isTheirs(said) ? said : null;
}
type Said = { readonly how: "permission-prompt"; readonly call: ToolCallId } | { readonly how: "typed-command"; readonly said: string };
