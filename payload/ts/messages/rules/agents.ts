// What the rules of `domain/agents/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/agents/rules.ts";
import type { Wordings } from "../wording.ts";

export const wordings: Wordings<FactsIn<typeof rules>> = {};
