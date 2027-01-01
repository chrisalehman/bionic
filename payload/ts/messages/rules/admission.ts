// What the rules of `domain/admission/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/admission/rules.ts";
import type { Wordings } from "../wording.ts";

export const wordings: Wordings<FactsIn<typeof rules>> = {};
