// What the rules of `domain/run/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/run/rules.ts";
import type { Wordings } from "../wording.ts";

export const wordings: Wordings<FactsIn<typeof rules>> = {};
