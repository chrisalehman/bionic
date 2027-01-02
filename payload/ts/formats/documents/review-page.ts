// The page a reviewer writes: lines that begin with a label, and a table that says of each criterion whether it is met. It is read as it stands and
// never written. Whether what its lines say is right is for the rules to say, so a line that is not as it should be is given as it is.
import { failed, type Result, succeeded } from "../../core/result.ts";
import { trimmed } from "../../core/text/blanks.ts";
import { type Digest, digestOf } from "../../core/text/digest.ts";
import { type Contents, type DamagedFile, textOf, type ValueRead } from "../format.ts";
import { type BodyLine, bodyOf, tableIn } from "./written-document.ts";

/** What a line says of the cause it numbers, beside where the cause is seen. */
export type CausePart = "met-by" | "by-mistake" | "sentence" | "shown" | "restates" | "refutes";

/** The lines of one reading. What a line says has no blanks about it, and is empty where nothing stands there. */
export interface ReadingLines {
  /** The first commit, which was read before, and the last, as they are written. Null where the line names no range. */
  readonly range: { readonly from: string; readonly to: string } | null;
  readonly head: readonly { readonly name: "question" | "result" | "scope"; readonly says: string }[];
  /** The answers of a structure review: to a check of the page it was given, and to a call it was asked about. */
  readonly answers: readonly { readonly of: "check" | "call"; readonly id: string; readonly answer: string; readonly reason: string }[];
  /** What it says of each criterion, once for each, and the whole line, which may name the test. */
  readonly criterionResults: readonly { readonly criterion: string; readonly says: string; readonly line: string }[];
  /** What each line says that counts the causes. */
  readonly counts: readonly string[];
  readonly causes: readonly { readonly cause: string; readonly severity: string; readonly reach: string; readonly title: string }[];
  /** Where a cause is seen: a path, a colon and a line, or a dash where it is in no file. */
  readonly places: readonly { readonly cause: string; readonly place: string; readonly seen: string }[];
  /** A line that refutes several criteria stands here once for each. */
  readonly parts: readonly { readonly cause: string; readonly name: CausePart; readonly says: string }[];
  /** The lines of an older form, as they stand: a count of findings, and a priority. */
  readonly older: readonly string[];
}

/** So many words of a line, each up to the next blank, and the rest of it. */
function wordsOf(says: string, count: number): readonly string[] {
  const words: string[] = [];
  let rest = trimmed(says);
  for (let at = 0; at < count; at += 1) {
    const [word = ""] = /^[^ \t]*/.exec(rest) ?? [];
    words.push(word);
    rest = trimmed(rest.slice(word.length));
  }
  return [...words, rest];
}

const LABEL = /^(reviewed|question|result|scope|check|call|causes|findings|cause|finding|met-by|by-mistake|sentence|shown|restates|refutes|priority):(.*)$/s;
const LAST_OF_A_LINE: Readonly<Record<CausePart, (rest: string) => readonly string[]>> = {
  "met-by": (rest) => [rest], "by-mistake": (rest) => [rest], sentence: (rest) => [rest], shown: (rest) => [rest],
  // What stands after the name of the cause is the writer's own.
  restates: (rest) => [wordsOf(rest, 1)[0] ?? ""],
  refutes: (rest) => { const named = rest.split(/[ ,\t]+/).filter((one) => one !== ""); return named.length === 0 ? [""] : named; },
};

function rangeIn(says: string): ReadingLines["range"] {
  const [range = ""] = wordsOf(says.toLowerCase(), 1);
  const [from, to] = [range.slice(0, range.indexOf("..")), range.slice(range.lastIndexOf("..") + 2)];
  return range.includes("..") && from !== "" && to !== "" ? { from, to } : null;
}

const ROW = /^[ \t]*[|]/;
/** The columns of the table that says something of each criterion: the criterion, and what is said of it. */
const SAYS = ["ac", "verdict"] as const;
const OF_A_CRITERION = /^([A-Za-z]+-[0-9][0-9.]*):(.*)$/s;
/** One row of a table that says something of each criterion, by its line. What a cell does not say is empty. */
export interface ResultRow {
  readonly line: number;
  readonly criterion: string;
  readonly says: string;
}
/** Each table with one column for the criterion and one for what is said of it, with every row that says something, in their order. */
export function resultTablesIn(lines: readonly BodyLine[]): readonly (readonly ResultRow[])[] {
  const prose = lines.map((one) => ({ ...one, isRow: one.is === "prose" && ROW.test(one.text) }));
  return prose.flatMap(({ isRow }, at) => {
    if (!isRow || prose[at - 1]?.isRow === true) return [];
    const end = prose.findIndex((one, other) => other > at && !one.isRow);
    const table = tableIn({ line: 0, level: 0, title: "", lines: prose.slice(at, end < 0 ? undefined : end) }, "ac");
    if (table === null || !SAYS.every((column) => table.columns.includes(column))) return [];
    const rows = table.rows.map(({ line, cells }): ResultRow => {
      const [criterion = "", says = ""] = SAYS.map((column) => cells[table.columns.indexOf(column)]);
      return { line, criterion, says };
    });
    const without = table.faults.flatMap(({ line, how }) => (how === "no-key" ? [{ line, criterion: "", says: "" }] : []));
    return [[...rows, ...without].toSorted((one, other) => one.line - other.line)];
  });
}
/**
 * What is said of the criteria stands in such a table. The last one counts, and the first row of a criterion in it. A criterion that is not
 * in it may have a line of its own, of which the last counts.
 */
function criterionResultsIn(lines: readonly BodyLine[]): ReadingLines["criterionResults"] {
  const found = new Map<string, ReadingLines["criterionResults"][number]>();
  for (const { line, criterion, says } of resultTablesIn(lines).at(-1) ?? []) {
    if (criterion !== "" && !found.has(criterion)) found.set(criterion, { criterion, says, line: lines.find((one) => one.line === line)?.text ?? "" });
  }
  const inTable = new Set(found.keys());
  for (const { is, text } of lines) {
    const [, criterion, says = ""] = (is === "prose" ? OF_A_CRITERION.exec(text) : null) ?? [];
    if (criterion !== undefined && !inTable.has(criterion)) found.set(criterion, { criterion, says: trimmed(says), line: text });
  }
  return [...found.values()];
}

/** A label counts where it begins its line, in a block of code too. */
function readingIn(lines: readonly BodyLine[]): ReadingLines {
  let range: ReadingLines["range"] = null;
  const head: ReadingLines["head"][number][] = [];
  const answers: ReadingLines["answers"][number][] = [];
  const counts: string[] = [];
  const causes: ReadingLines["causes"][number][] = [];
  const places: ReadingLines["places"][number][] = [];
  const parts: ReadingLines["parts"][number][] = [];
  const older: string[] = [];
  for (const { text } of lines) {
    const [, label, rest = ""] = LABEL.exec(text) ?? [];
    switch (label) {
      case undefined: break;
      case "reviewed": range = rangeIn(rest); break;
      case "question": case "result": case "scope": head.push({ name: label, says: trimmed(rest) }); break;
      case "check": case "call": {
        const [id = "", answer = "", reason = ""] = wordsOf(rest, 2);
        answers.push({ of: label, id, answer, reason });
        break;
      }
      case "causes": counts.push(trimmed(rest)); break;
      case "findings": case "priority": older.push(text); break;
      case "cause": {
        const [cause = "", severity = "", reach = "", title = ""] = wordsOf(rest, 3);
        causes.push({ cause, severity, reach, title });
        break;
      }
      case "finding": {
        const [cause = "", place = "", seen = ""] = wordsOf(rest, 2);
        places.push({ cause, place, seen });
        break;
      }
      case "met-by": case "by-mistake": case "sentence": case "shown": case "restates": case "refutes": {
        const [cause = "", said = ""] = wordsOf(rest, 1);
        parts.push(...LAST_OF_A_LINE[label](said).map((says) => ({ cause, name: label, says })));
      }
    }
  }
  return { range, head, answers, criterionResults: criterionResultsIn(lines), counts, causes, places, parts, older };
}

const OPENS_A_READING = /^reviewed:[ \t]/;
/** Every reading of a page, the oldest first. What stands above the first line that names a range is of none. */
export function readingsIn(text: string): readonly ReadingLines[] {
  const { lines } = bodyOf(text);
  const starts = lines.flatMap((line, at) => (OPENS_A_READING.test(line.text) ? [at] : []));
  return starts.map((start, at) => readingIn(lines.slice(start, starts[at + 1])));
}

/**
 * The readings of a page as it stood when its digest was taken. A later reading is added below the earlier ones, so the page may have
 * gone on since, and only what it then held is read. One that was changed in any other way is not the page that was meant.
 */
export function readReviewPage<E>(contents: Contents<E>, digest: Digest): Result<ValueRead<readonly ReadingLines[]>, E | DamagedFile> {
  if (!contents.ok) return contents;
  if (contents.value === null) return succeeded({ found: false });
  const text = textOf(contents.value);
  if (text === null) return failed({ why: "damaged", format: "review-page", how: "not-text" });
  if (digestOf(contents.value) === digest) return succeeded({ found: true, value: readingsIn(text) });
  for (const { index } of text.matchAll(/^reviewed:[ \t]/gm)) {
    const before = text.slice(0, index);
    // An empty line may have been set between the two readings.
    for (let end = before.length; end > 0; end -= 1) {
      if (digestOf(before.slice(0, end)) === digest) return succeeded({ found: true, value: readingsIn(before.slice(0, end)) });
      if (!/[ \t\r\n]/.test(before.charAt(end - 1))) break;
    }
  }
  return failed({ why: "damaged", format: "review-page", how: "not-its-name" });
}
