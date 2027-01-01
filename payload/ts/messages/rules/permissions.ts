// What the rules of `domain/permissions/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/permissions/rules.ts";
import type { Wordings } from "../wording.ts";

export const wordings: Wordings<FactsIn<typeof rules>> = {};
