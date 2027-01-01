// A document bionic renders for somebody to read: a brief, the page a release is approved on, the end of a run in words. What it says
// is in the records, and no fact is read back from it but the principal's reply on the page a release is approved on.
import { fixedName } from "../../core/ids.ts";
import { type CopiedOut, type DocumentFormat, idPart } from "../format.ts";
import { members, oneOf, type ValueOf } from "../shape.ts";

const shape = members({ document: oneOf("brief", "continuation", "handoff", "manual-actions", "release-approval", "resume-recap") });
export interface DocumentHead extends ValueOf<typeof shape> {}

/** The copy in the record folder is of one document of the run, its continuation. */
export const renderedDocument: DocumentFormat<DocumentHead, "run" | "document"> & CopiedOut = {
  form: "document",
  name: "rendered-document",
  version: 1,
  place: { in: "state-folder", names: [fixedName("runs"), idPart("run"), idPart("document"), fixedName("document.md")] },
  copy: { in: "record-folder", names: [fixedName("continuation.md")] },
  shape,
};
