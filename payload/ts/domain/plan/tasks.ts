// The tasks of a plan: one for each row of its table, and what the cells of the row say.
import { parseId, type TaskId } from "../../core/ids.ts";
import { trimmed } from "../../core/text/blanks.ts";
import { STEPS } from "../../formats/documents/head.ts";
import { digits, listed, oneWordOf } from "../../formats/documents/settings.ts";
import { COMPLEXITIES, KINDS, REVIEW_QUESTIONS, TASK_COLUMNS } from "../../formats/documents/tasks-table.ts";
import { sectionsNamed, tableIn, type WrittenDocument } from "../../formats/documents/written-document.ts";
import { STEP_OF_THE_PLAN } from "./steps.ts";
import type { Dependency, PlanFault, ReviewQuestion, Step, Task, TaskFile, TaskKind } from "./types.ts";

type Column = (typeof TASK_COLUMNS)[number];
/** A fault of one row. */
type InRow = (column: Column | null, why: PlanFault["why"], found: string | null) => PlanFault;

/** The table of a plan's tasks. */
export interface TasksTable {
  readonly line: number;
  readonly columns: readonly string[];
  readonly rows: readonly {
    readonly line: number;
    /** What a cell says, without the blanks about it. It is empty where the table has no such column. */
    readonly cell: (column: Column) => string;
    /** Whether the row has more cells than the table has columns. Any cell of it may then be another column's. */
    readonly tooWide: boolean;
  }[];
}
/** Null where the plan has no section for it, or none in the section. */
export function tasksTable(document: WrittenDocument): TasksTable | null {
  const [section] = sectionsNamed(document, "Tasks");
  const table = section === undefined ? null : tableIn(section, "id");
  if (table === null) return null;
  const { line, columns, rows, faults } = table;
  const wide = new Set(faults.flatMap((fault) => (fault.how === "too-many-cells" ? [fault.line] : [])));
  // Of two columns of one name the first is read, but of two sizes the last: a plan written with both has always been measured by that.
  const at = (column: Column): number => (column === "size" ? columns.lastIndexOf(column) : columns.indexOf(column));
  return { line, columns, rows: rows.map((row) => ({ line: row.line, cell: (column) => row.cells[at(column)] ?? "", tooWide: wide.has(row.line) })) };
}

/** Every task with no fault of its own, in the order of their rows. A plan with no table of tasks has none, and no fault: at one scale it owes no table. */
export function readTasks(document: WrittenDocument): { readonly tasks: ReadonlyMap<TaskId, Task>; readonly faults: readonly PlanFault[] } {
  const table = tasksTable(document);
  if (table === null) return { tasks: new Map(), faults: [] };

  const { columns, rows } = table;
  const ids = new Set(rows.map(({ cell }) => cell("id")));
  // No other row of the id of a row that is too wide is read either.
  const notRead = new Set(rows.filter(({ tooWide }) => tooWide).map(({ cell }) => cell("id")));

  // The files of a task say too what it leaves, so a table may do without the column for that.
  const faults: PlanFault[] = TASK_COLUMNS.filter((column) => column !== "artifact" && !columns.includes(column))
    .map((column) => ({ line: table.line, in: { part: "tasks", column }, why: "missing", found: null }));
  const tasks = new Map<TaskId, Task>();
  const times = new Map<string, number>();
  for (const { line, cell, tooWide } of rows) {
    const id = cell("id");
    const inRow: InRow = (column, why, found) => ({ line, in: { part: "task", task: id, column }, why, found });
    if (tooWide) faults.push(inRow(null, "not-understood", null));
    if (notRead.has(id)) continue;
    const time = (times.get(id) ?? 0) + 1;
    times.set(id, time);
    if (time === 2) faults.push(inRow("id", "given-twice", id));
    const read = readRow(cell, ids, inRow);
    faults.push(...read.faults);
    if (read.task !== null) tasks.set(read.task.id, read.task);
  }
  return { tasks: new Map([...tasks].filter(([id]) => times.get(id) === 1)), faults };
}

/** Whether a cell's words name anything: one that says there is nothing has a sign and no letter. */
export const namesAnything = (words: string): boolean => /[A-Za-z0-9]/.test(words);

function readRow(cell: (column: Column) => string, ids: ReadonlySet<string>, inRow: InRow): { readonly task: Task | null; readonly faults: readonly PlanFault[] } {
  const does = cell("task");
  const [id, step, kind, questions] = [idIn(cell("id")), stepIn(cell("step")), kindIn(cell("kind")), questionsIn(does)];
  const needs = listed(cell("deps")).filter(namesAnything).map((words) => ({ words, need: needIn(words) }));

  const notUnderstood = (column: Column): PlanFault => (cell(column) === "" ? inRow(column, "missing", null) : inRow(column, "not-understood", cell(column)));
  const faults = [
    ...(id === null ? [notUnderstood("id")] : []),
    ...(step === null ? [notUnderstood("step")] : []),
    ...(kind === null ? [notUnderstood("kind")] : []),
    ...(kind === "review" ? (questions.wrong === null ? [] : [inRow("task", "not-understood", questions.wrong)]) : questions.stated === null ? [] : [inRow("task", "out-of-place", questions.stated)]),
    ...needs.filter(({ words, need }) => (need === null || need.on === "task") && !ids.has(words)).map(({ words }) => inRow("deps", "names-nothing", words)),
  ];
  const understood = needs.flatMap(({ need }) => need ?? []);
  // A wait for a row whose id is no id is a fault of that row, and this task cannot say what it waits for.
  if (faults.length > 0 || id === null || step === null || kind === null || understood.length < needs.length) return { task: null, faults };

  const said = {
    id, step, does, needs: understood, minutes: minutesIn(cell("size")), serves: listed(cell("serves").replaceAll("`", ""), /[ \t,]/),
    files: listed(cell("files")).flatMap(fileIn), artifact: artifactIn(cell("artifact")), complexity: complexityIn(does),
  };
  return { task: kind === "review" ? { ...said, kind, questions: questions.dealt } : { ...said, kind }, faults };
}

// ---- what one cell says

function idIn(words: string): TaskId | null {
  const id = parseId("task", words);
  return id.ok && /^T[0-9]+$/.test(id.value) ? id.value : null;
}

/** A task is of a step that comes after the plan is made. */
function stepIn(words: string): Step | null {
  const { value } = digits(/^[0-9]+$/)(words);
  return STEPS.find((step) => step >= STEP_OF_THE_PLAN && step === value) ?? null;
}

const isKind = (word: string): word is keyof typeof KINDS => Object.hasOwn(KINDS, word);
const kindIn = (word: string): TaskKind | null => (isKind(word) ? KINDS[word] : null);

/** A size may say more after the minutes it begins with, such as how many lines its task may add. */
function minutesIn(words: string): number | null {
  const [figures] = /^[0-9]+/.exec(words) ?? [];
  return figures === undefined ? null : Number(figures);
}

/** Null where the words name neither an approval nor something outside the run, and are no id of a task. */
function needIn(words: string): Dependency | null {
  const [, on, name] = /^(ext|approval):([A-Za-z0-9][A-Za-z0-9._-]*)$/.exec(words) ?? [];
  if (name !== undefined) return { on: on === "ext" ? "outside" : "approval", name };
  const task = idIn(words);
  return task === null ? null : { on: "task", task };
}

/** What the words of a task say after ` · <name>`, up to the next ` · `. */
function markIn(does: string, name: string): string | null {
  const mark = ` · ${name}`;
  const at = does.indexOf(mark);
  return at === -1 ? null : does.slice(at + mark.length).replace(/ · .*$/s, "");
}

/** Why a task waits for another that writes one of its files. Null where it does not say. */
export const reasonToWait = ({ does }: Pick<Task, "does">): string | null => markIn(does, "waits-row: ");

/** What a task is called in a list: its first sentence, or where it has but one what stands before the first ` · `. */
export function titleOf({ does }: Pick<Task, "does">): string {
  const end = does.indexOf(". ");
  const title = trimmed((end === -1 ? does.replace(/ · .*$/s, "") : does.slice(0, end)).replace(/\.$/, ""));
  return title === "" ? trimmed(does) : title;
}

interface Questions {
  /** The questions dealt. Null where none are named, and where what stands there is no list of them. */
  readonly dealt: readonly ReviewQuestion[] | null;
  /** What stands at the mark. Null where there is none. */
  readonly stated: string | null;
  /** What stands at the mark and is no list of questions. */
  readonly wrong: string | null;
}
/** A mark with no blank before its words deals nothing, though its words are held to the same form. */
function questionsIn(does: string): Questions {
  const listIn = (words: string): readonly ReviewQuestion[] | null => {
    const parts = words.split(",");
    const named = parts.flatMap((part) => oneWordOf(REVIEW_QUESTIONS)(part).value ?? []);
    return new Set(named).size === parts.length ? named : null;
  };
  const stated = markIn(does, "questions:")?.replace(/^ /, "") ?? null;
  const dealt = markIn(does, "questions: ");
  return { dealt: dealt === null ? null : listIn(dealt), stated, wrong: [stated, dealt].find((words) => words !== null && listIn(words) === null) ?? null };
}

/** Of several marks the last counts. */
function complexityIn(does: string): Task["complexity"] {
  const [, word = ""] = /^(?:.*[^\p{L}\p{N}_-])?complexity:[ \t\v\f\r]*(\p{L}+)/su.exec(does) ?? [];
  return oneWordOf(COMPLEXITIES)(word).value;
}

const pathIn = (words: string): string => trimmed(words.replaceAll("`", "")).replace(/^\.\//, "");

/** Words are a path where they hold a mark of one and no blank. A `!` after it says that git cannot merge the file. */
function fileIn(words: string): readonly TaskFile[] {
  const path = pathIn(words);
  return !/[/.*?]/.test(path) || /[ \t]/.test(path) ? [] : [{ path: path.replace(/!$/, ""), mergeable: !path.endsWith("!") }];
}

/** An artifact in the project's folder of documents is named from that folder. */
function artifactIn(words: string): string | null {
  const path = pathIn(words).replace(/^\.bionic\/docs\//, "");
  return path === "none" || !namesAnything(path) ? null : path;
}
