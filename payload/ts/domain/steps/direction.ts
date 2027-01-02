// The one place where the principal's direction is made, from where their words were found. Whoever records something under their name
// is handed it, and can make none.
import type { Id, ToolCallId } from "../../core/ids.ts";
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
/** A prompt as it was read: whether it is one of the replies that wait, and the question stood whole before them, is decided there. */
export interface TypedAnswer {
  readonly how: "waiting-reply";
  readonly typed: TypedReply;
}
export type Way<How extends PrincipalsDirection["how"]> = Extract<PrincipalsDirection, { readonly how: How }>;

/** Null where they said nothing of it. */
export function directionFoundIn(found: AnsweredCall): Way<"permission-prompt"> | null;
export function directionFoundIn(found: TypedCommand): Way<"typed-command"> | null;
export function directionFoundIn(found: TypedAnswer): Way<"waiting-reply"> | null;
export function directionFoundIn(found: AnsweredCall | TypedCommand | TypedAnswer): PrincipalsDirection | null {
  const isTheirs = (said: Said): said is Said & PrincipalsDirection => (found.how === "permission-prompt" ? found.answer.is === "question" : found.typed.fits === found.how);
  const said = saidIn(found);
  return said !== null && isTheirs(said) ? said : null;
}
type Said = { readonly how: "permission-prompt"; readonly call: ToolCallId } | { readonly how: "typed-command"; readonly said: string } | { readonly how: "waiting-reply"; readonly reply: Id<"reply">; readonly said: string };
function saidIn(found: AnsweredCall | TypedCommand | TypedAnswer): Said | null {
  if (found.how === "permission-prompt") return { how: found.how, call: found.call };
  if (found.how === "typed-command") return { how: found.how, said: "said" in found.typed ? found.typed.said : "" };
  return found.typed.fits === found.how ? { how: found.how, reply: found.typed.reply, said: found.typed.said } : null;
}
