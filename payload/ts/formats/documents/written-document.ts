// A document a person writes: the requirements, the design or the plan of a run. It is read in the shape people have always given it,
// Markdown under a head of settings, and it is never written: bionic keeps nothing in it. What is wrong with its shape is named by its
// line and takes nothing else with it. Which sections and columns a document owes is for the rules to say.
import { failed, type Result, succeeded } from "../../core/result.ts";
import { trimmed } from "../../core/text/blanks.ts";
import { type Contents, type DamagedFile, textOf, type ValueRead } from "../format.ts";
import { type Head, type HeadFault, readHead } from "./head.ts";

/** A line under a heading or above the first. One of a block of code, with the two lines about the block, is never a heading and never in a table. */
export interface BodyLine {
  readonly is: "prose" | "code";
  readonly line: number;
  readonly text: string;
}
/** A heading, and every line under it up to the next heading of any level. */
export interface Section {
  readonly line: number;
  readonly level: number;
  readonly title: string;
  readonly lines: readonly BodyLine[];
}
/** `code-not-closed`: the block of code that begins at the line goes on to the document's end. */
export type DocumentFault = HeadFault | { readonly line: number; readonly how: "code-not-closed" };
export interface WrittenDocument {
  readonly head: Head;
  /** Every line above the first heading, those of the head among them. With the sections they are the whole document. */
  readonly before: readonly BodyLine[];
  readonly sections: readonly Section[];
  /** In the order of their lines. */
  readonly faults: readonly DocumentFault[];
}

/** A line ends at a line feed, at a carriage return or at the two together. */
const LINE_END = /\r\n|\r|\n/;
const CODE_EDGE = /^[ \t]*```/;
const HEADING = /^(#+)[ \t]+(.*)$/;

/** Every line of a text in Markdown, and the line where a block of code begins that goes on to the end. Null where each is closed. */
export function bodyOf(text: string): { readonly lines: readonly BodyLine[]; readonly codeNotClosed: number | null } {
  const lines: BodyLine[] = [];
  let codeFrom: number | null = null;
  for (const [at, one] of text.split(LINE_END).entries()) {
    const line = at + 1;
    const edge = CODE_EDGE.test(one);
    lines.push({ is: edge || codeFrom !== null ? "code" : "prose", line, text: one });
    if (edge) codeFrom = codeFrom === null ? line : null;
  }
  // What follows the last line end is a line only where there is something.
  return { lines: lines.at(-1)?.text === "" ? lines.slice(0, -1) : lines, codeNotClosed: codeFrom };
}

/** Reads a document. Its one error beside the system's own is that its bytes are no text. */
export function readWrittenDocument<E>(contents: Contents<E>): Result<ValueRead<WrittenDocument>, E | DamagedFile> {
  if (!contents.ok) return contents;
  if (contents.value === null) return succeeded({ found: false });
  const text = textOf(contents.value);
  if (text === null) return failed({ why: "damaged", format: "document", how: "not-text" });

  const { lines, codeNotClosed } = bodyOf(text);
  const { head, faults: ofHead } = readHead(lines.map((one) => one.text));
  const before: BodyLine[] = [];
  const sections: (Section & { readonly lines: BodyLine[] })[] = [];
  for (const one of lines) {
    const [, marks, title] = (one.is === "code" ? null : HEADING.exec(one.text)) ?? [];
    if (marks !== undefined && title !== undefined) sections.push({ line: one.line, level: marks.length, title: trimmed(title), lines: [] });
    else (sections.at(-1)?.lines ?? before).push(one);
  }
  const faults: readonly DocumentFault[] = codeNotClosed === null ? ofHead : [...ofHead, { line: codeNotClosed, how: "code-not-closed" }];
  return succeeded({ found: true, value: { head, before, sections, faults: faults.toSorted((a, b) => a.line - b.line) } });
}

// ---- finding a section

/** The first letter of a name may be of either case, and what follows the name after a blank is no part of it. */
const isNamed = (title: string, name: string): boolean =>
  title.slice(0, 1).toLowerCase() === name.slice(0, 1).toLowerCase() && title.slice(1, name.length) === name.slice(1) && /^([ \t]|$)/.test(title.slice(name.length));
/** The sections of the second level that have one of the names, in their order. Where one is meant, it is the first. */
export const sectionsNamed = (document: WrittenDocument, ...oneOf: readonly string[]): readonly Section[] =>
  document.sections.filter(({ level, title }) => level === 2 && oneOf.some((name) => isNamed(title, name)));
/** The first section, of any level, whose title begins with an id, as `## T1: Dig` does. */
export const sectionOf = (document: WrittenDocument, id: string): Section | null =>
  document.sections.find(({ title }) => title.replace(/[ \t].*$/, "").replace(/[:.,]+$/, "") === id) ?? null;

// ---- a table of a section

export interface TableRow {
  readonly line: number;
  /** One for each column, in their order. A cell the row does not have is empty. */
  readonly cells: readonly string[];
}
/** Two columns of one name; a row with more cells than columns, the last of which are in no column; a row with nothing in the key's column, which is not read. */
export type TableFault = { readonly line: number } & ({ readonly how: "column-again"; readonly column: string } | { readonly how: "too-many-cells" | "no-key" });
export interface Table {
  /** The line that names the columns. */
  readonly line: number;
  /** In small letters, with `-` for a blank. */
  readonly columns: readonly string[];
  readonly rows: readonly TableRow[];
  readonly faults: readonly TableFault[];
}

/** What a line of a table begins with. */
export const ROW = /^[ \t]*[|]/;
/** A line that begins as a heading does ends a table, though it may be none. */
const ENDS_TABLES = /^[ \t]*#/;
const UNDER_THE_NAMES = /^[-: ]+$/;
/** Columns stand under these names too. */
const OTHER_NAMES: ReadonlyMap<string, string> = new Map([["eval-type", "test-type"], ["eval", "test"]]);

/** The cells of a row. A `|` in a cell has a `\` before it. */
const cellsOf = (row: string): readonly string[] =>
  row.replace(ROW, "").replace(/(?<!\\)[|][ \t]*$/, "").split(/(?<!\\)[|]/).map((cell) => trimmed(cell).replaceAll("\\|", "|"));
function columnOf(cell: string): string {
  const name = cell.toLowerCase().replace(/[ \t]+/g, "-");
  return OTHER_NAMES.get(name) ?? name;
}

/** The table of a section that has the key's column: from the first row that names it to the first line that is no row. */
export function tableIn(section: Section, key: string): Table | null {
  const prose = section.lines.filter(({ is }) => is === "prose");
  const end = prose.findIndex(({ text }) => ENDS_TABLES.test(text));
  const lines = end === -1 ? prose : prose.slice(0, end);
  const keyIn = (text: string): number => (ROW.test(text) ? cellsOf(text).findIndex((cell) => cell.toLowerCase() === key.toLowerCase()) : -1);
  const from = lines.findIndex(({ text }) => keyIn(text) !== -1);
  const top = lines[from];
  if (top === undefined) return null;

  const [keyAt, columns] = [keyIn(top.text), cellsOf(top.text).map(columnOf)];
  const faults: TableFault[] = columns.filter((column, at) => columns.indexOf(column) !== at).map((column) => ({ line: top.line, how: "column-again", column }));
  const rows: TableRow[] = [];
  for (const { line, text } of lines.slice(from + 1)) {
    if (!ROW.test(text)) break;
    const cells = cellsOf(text);
    const own = cells[keyAt] ?? "";
    if (own === "") faults.push({ line, how: "no-key" });
    else if (!UNDER_THE_NAMES.test(own)) {
      if (cells.length > columns.length) faults.push({ line, how: "too-many-cells" });
      rows.push({ line, cells: columns.map((_, at) => cells[at] ?? "") });
    }
  }
  return { line: top.line, columns, rows, faults };
}
