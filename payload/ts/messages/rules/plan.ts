// What the rules of `domain/plan/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/plan/rules.ts";
import type { Wordings } from "../wording.ts";

export const wordings: Wordings<FactsIn<typeof rules>> = {};
