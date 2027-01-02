// Whether a run is put off, which its plan says and no record does.
import { trimmed } from "../../core/text/blanks.ts";
import { sectionsNamed, type WrittenDocument } from "../../formats/documents/written-document.ts";

const HEADING = "Wake Note";
/** A section that is there to be filled in says this, and a run with it is not put off by that alone. */
const NOTHING = /^(?:- )?\(?none\)?\.?$/i;

/** A plan puts its run off by saying what the run waits for: in the section for it, or behind the section's name. */
export function isPutOff(plan: WrittenDocument): boolean {
  const [section] = sectionsNamed(plan, HEADING);
  if (section === undefined) return false;
  const first = section.lines.map(({ text }) => trimmed(text)).find((text) => text !== "");
  return (first !== undefined && !NOTHING.test(first)) || /[^\s—:-]/.test(section.title.slice(HEADING.length));
}
