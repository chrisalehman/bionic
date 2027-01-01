// What a task's own record says that its landing waits for: the places it left open, the class of a fix, and the result of a goal. An agent
// writes the record in Markdown, and only the lines read here have a form.
import { bodyOf } from "../../formats/documents/written-document.ts";

/** What a fix of a finding says of the kind of fault it is a case of: the class, and a case nobody had named, planted for a test to catch. */
export type LineOfFix = "class" | "planted";

export interface TaskRecord {
  /** Each place left open, in the record's own words. */
  readonly open: readonly string[];
  readonly hasLines: readonly LineOfFix[];
  /** Null where no line gives one. */
  readonly result: "reached" | "missed" | null;
}

const LINES_OF_FIX: readonly LineOfFix[] = ["class", "planted"];
const RESULT = /^(?:verdict|result):[ \t]*(reached|missed|pass|fail|met|not met)/i;
const REACHED: ReadonlySet<string> = new Set(["reached", "pass", "met"]);

/** The items under each heading `## Open`. An item goes on in the lines that stand further in than its mark, and ends at any other. */
function openPlaces(lines: readonly string[]): readonly string[] {
  const items: string[] = [];
  let inSection = false;
  let inItem = false;
  for (const line of lines) {
    if (line.startsWith("## ")) {
      inSection = line.trimEnd() === "## Open";
      inItem = false;
    } else if (inSection && line.startsWith("- ")) {
      // A mark with nothing after it begins no item, so the lines under it are none either.
      inItem = line.length > 2;
      if (inItem) items.push(line.slice(2));
    } else if (inItem && /^\s+\S/.test(line)) items.push(`${items.pop() ?? ""} ${line.trimStart()}`);
    else inItem = false;
  }
  return items;
}

/** A line of a block of code counts like any other, so that no place is hidden in one. */
export function taskRecordIn(text: string): TaskRecord {
  const lines = bodyOf(text).lines.map((line) => line.text);
  const result = lines.flatMap((line) => RESULT.exec(line)?.[1]?.toLowerCase() ?? [])[0];
  return {
    open: openPlaces(lines),
    hasLines: LINES_OF_FIX.filter((name) => lines.some((line) => line.startsWith(`${name}:`) && /\S/.test(line.slice(name.length + 1)))),
    result: result === undefined ? null : REACHED.has(result) ? "reached" : "missed",
  };
}
