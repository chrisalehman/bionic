// Each yes of the principal that belongs to no run.
import { fixedName } from "../../core/ids.ts";
import type { RecordFormat } from "../format.ts";
import { directionAtPrompt, entryHead } from "../parts.ts";
import { id, members, text, type ValueOf } from "../shape.ts";

const shape = members({ ...entryHead, consent: id("consent"), action: text, object: text, direction: directionAtPrompt });
export interface Consent extends ValueOf<typeof shape> {}

export const consents: RecordFormat<Consent, never> = {
  form: "record",
  name: "consents",
  version: 1,
  place: { in: "protected-store", names: [fixedName("consents.jsonl")] },
  shape,
};
