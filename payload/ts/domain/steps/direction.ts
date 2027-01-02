// The one place where the principal's direction is made, from where their words were found. Whoever records something under their name
// is handed it, and can make none.
import type { ToolCallId } from "../../core/ids.ts";
import type { ToolCallFile } from "../../formats/records/tool-call.ts";
import type { PrincipalsDirection } from "./types.ts";

/** A file of a tool call that the call itself has taken up. The harness runs a call that was asked about only on their yes. */
export interface TakenUp {
  readonly how: "permission-prompt";
  readonly call: ToolCallId;
  readonly answer: ToolCallFile["answer"];
}
type Way<How extends PrincipalsDirection["how"]> = Extract<PrincipalsDirection, { readonly how: How }>;

/** Null where they said nothing of it. */
export function directionFoundIn({ how, call, answer }: TakenUp): Way<"permission-prompt"> | null {
  const isTheirs = (said: { readonly how: "permission-prompt"; readonly call: ToolCallId }): said is Way<"permission-prompt"> => answer.is === "question";
  const said = { how, call };
  return isTheirs(said) ? said : null;
}
