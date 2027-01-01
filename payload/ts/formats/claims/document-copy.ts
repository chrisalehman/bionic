// A document as it stood when it was approved or handed to a reviewer: its own bytes, named by their digest.
import { fixedName } from "../../core/ids.ts";
import { digestOf } from "../../core/text/digest.ts";
import { type CopyFormat, idPart } from "../format.ts";

export const documentCopy: CopyFormat = {
  form: "copy",
  name: "document-copy",
  place: { in: "protected-store", names: [fixedName("copies"), idPart("digest")] },
  digestOf,
};
