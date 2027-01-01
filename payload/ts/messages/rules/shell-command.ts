// What the rules of `domain/shell-command/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/shell-command/rules.ts";
import type { Wordings } from "../wording.ts";

export const wordings: Wordings<FactsIn<typeof rules>> = {};
