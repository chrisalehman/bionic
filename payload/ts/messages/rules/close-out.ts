// What the rules of `domain/close-out/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/close-out/rules.ts";
import type { Wordings } from "../wording.ts";

export const wordings: Wordings<FactsIn<typeof rules>> = {};
