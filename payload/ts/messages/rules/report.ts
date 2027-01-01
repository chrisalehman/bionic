// What the rules of `domain/report/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/report/rules.ts";
import type { Wordings } from "../wording.ts";

export const wordings: Wordings<FactsIn<typeof rules>> = {};
