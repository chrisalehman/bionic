// What the guardrail on a shell command says, beside what a rule says.
import { type MaskedText, maskCommand } from "../../core/mask.ts";
import { wordingOfRule } from "../rule.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {};
export const wordings: Wordings<Facts> = {};

/** The words of a refusal as they are kept beside it. They may hold a part of the command, so each secret in them is covered as it is there. */
export const wordingToKeep = (said: Parameters<typeof wordingOfRule>[0]): MaskedText => maskCommand({ raw: wordingOfRule(said) });
