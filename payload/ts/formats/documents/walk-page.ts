// The record of a walk, as whoever walked writes it: a table that says of each criterion whether it was met, a line for the whole walk, and
// the commit that was walked. It is read as it stands and never written. Whether it is whole is for the rules to say.
import { trimmed } from "../../core/text/blanks.ts";
import { resultTablesIn } from "./review-page.ts";
import { bodyOf } from "./written-document.ts";

export interface WalkLines {
  /** The commit it says it was made at, as it is written. Null where no line names one. */
  readonly commit: string | null;
  /** How many tables of criteria it holds. Each later one is the walk done again. */
  readonly tables: number;
  /** The rows of the last table, one that lacks its criterion or its result among them. */
  readonly rows: readonly { readonly criterion: string; readonly result: string }[];
  /** What each line says that gives the result of a whole walk, in their order. */
  readonly wholes: readonly string[];
}

const WHOLE = /^verdict:(.*)$/s;
const COMMIT = /^head:[ \t]+(\S+)/;
/** What stands in a block of code is shown and not said. Of two lines that name a commit the last counts. */
export function walkIn(text: string): WalkLines {
  const { lines } = bodyOf(text);
  const prose = lines.filter(({ is }) => is === "prose");
  const all = (label: RegExp): readonly string[] => prose.flatMap((one) => { const [, says] = label.exec(one.text) ?? []; return says === undefined ? [] : [trimmed(says)]; });
  const tables = resultTablesIn(lines);
  return {
    commit: all(COMMIT).at(-1) ?? null, tables: tables.length, wholes: all(WHOLE),
    rows: (tables.at(-1) ?? []).map(({ criterion, says }) => ({ criterion, result: says })),
  };
}
