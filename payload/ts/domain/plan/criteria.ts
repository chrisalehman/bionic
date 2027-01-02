// The criteria of a run as its table states them: which each row is for, and the test a cell names.
import { trimmed } from "../../core/text/blanks.ts";
import { CRITERIA_SECTIONS, type CRITERIA_COLUMNS, TEST_TIERS, TEST_TYPES, type TestType } from "../../formats/documents/criteria-table.ts";
import { listed } from "../../formats/documents/settings.ts";
import { sectionsNamed, type Table, tableIn, type WrittenDocument } from "../../formats/documents/written-document.ts";
import type { NamedTest } from "./types.ts";

type Column = (typeof CRITERIA_COLUMNS)[number];

export interface CriteriaRow {
  readonly line: number;
  /** Null where the cell holds words that are no criterion, or nothing. */
  readonly criteria: readonly string[] | null;
  /** What a cell says. It is empty where the table has no such column. */
  readonly cell: (column: Column) => string;
}
export interface Criterion {
  readonly id: string;
  readonly cell: CriteriaRow["cell"];
}

const isCriterion = (words: string): boolean => /^[A-Za-z0-9._-]+$/.test(words);
function rowIn(columns: Table["columns"], line: number, cells: readonly string[]): CriteriaRow {
  const cell = (column: Column): string => cells[columns.indexOf(column)] ?? "";
  const ids = listed(cell("criterion"));
  return { line, criteria: ids.length > 0 && ids.every(isCriterion) ? ids : null, cell };
}

/** The rows of a document's own table, those that name no criterion among them. */
export function criteriaRows(document: WrittenDocument): readonly CriteriaRow[] {
  const [section] = sectionsNamed(document, ...CRITERIA_SECTIONS);
  const table = section === undefined ? null : tableIn(section, "criterion");
  if (table === null) return [];
  const without = table.faults.flatMap(({ line, how }) => (how === "no-key" ? [rowIn(table.columns, line, [])] : []));
  return [...table.rows.map(({ line, cells }) => rowIn(table.columns, line, cells)), ...without].toSorted((a, b) => a.line - b.line);
}

/** The plan as it is written, and the design it is made from. Null where it has none. */
export interface PlanAndDesign {
  readonly plan: WrittenDocument;
  readonly design: WrittenDocument | null;
}
/** Every criterion of a run, by its first row. They stand in the plan where it has a section for them, and in the design where it has none. */
export function criteriaOf({ plan, design }: PlanAndDesign): readonly Criterion[] {
  const from = sectionsNamed(plan, ...CRITERIA_SECTIONS).length > 0 ? plan : design;
  const criteria = new Map<string, Criterion>();
  for (const { criteria: named, cell } of from === null ? [] : criteriaRows(from)) {
    const words = cell("criterion");
    for (const id of named ?? (words === "" ? [] : [words])) if (!criteria.has(id)) criteria.set(id, { id, cell });
  }
  return [...criteria.values()];
}

const TYPES: ReadonlyMap<string, TestType> = new Map(Object.entries({ ...TEST_TYPES, ...TEST_TIERS }));
/** Null where the words are no type of test. */
export const testTypeIn = (words: string): TestType | null => TYPES.get(words.toLowerCase()) ?? null;

/** What stands between the file of a test and its title. */
const BEFORE_THE_TITLE = " §";
/** A test as everybody writes it who names one. */
export const testInWords = ({ file, title }: NamedTest): string => `${file}${BEFORE_THE_TITLE} ${title}`;
/** What a cell says of the test after its title. */
const AFTER_THE_TITLE = / → .*$|,.*$/s;
/** The test a cell names: a file, which is the last word before the mark that has the form of one, and a title. Null where it names none. */
export function testNamedIn(cell: string): NamedTest | null {
  const words = ` ${cell.replaceAll("`", " ")}`;
  const mark = words.indexOf(BEFORE_THE_TITLE);
  if (mark === -1) return null;
  const file = words.slice(0, mark).split(/[ \t]+/).findLast((word) => /[./]/.test(word) && !word.startsWith("-"));
  const title = trimmed(trimmed(words.slice(mark + BEFORE_THE_TITLE.length).replace(AFTER_THE_TITLE, "")).replace(/^§/, ""));
  return file === undefined || title === "" ? null : { file, title };
}
/** The test a cell says stands. Null too where it says, by the word before the mark, that the test is still to be written. */
export const standingTestNamedIn = (cell: string): NamedTest | null => (/[ \t]new$/.test(cell.replaceAll("`", " ").split(BEFORE_THE_TITLE)[0] ?? "") ? null : testNamedIn(cell));
