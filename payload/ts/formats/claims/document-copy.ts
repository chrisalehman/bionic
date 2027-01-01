// A document as it stood when it was approved or handed to a reviewer: its own bytes, named by their SHA-256.
import { createHash } from "node:crypto";
import { fixedName, type Id, parseId } from "../../core/ids.ts";
import { type CopyFormat, idPart } from "../format.ts";

function digestOf(bytes: Uint8Array): Id<"digest"> {
  const digest = parseId("digest", createHash("sha256").update(bytes).digest("hex"));
  if (!digest.ok) throw new Error("a digest in hex is no id");
  return digest.value;
}

export const documentCopy: CopyFormat = {
  form: "copy",
  name: "document-copy",
  place: { in: "protected-store", names: [fixedName("copies"), idPart("digest")] },
  digestOf,
};
