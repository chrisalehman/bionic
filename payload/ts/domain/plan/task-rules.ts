// The rules on the tasks of a plan: whether each row can be read, what a task owes by its kind, and whether the tasks can be done in
// some order. A task with a fault in its row is judged by nothing else here, since its other cells may not say what was meant.
import type { TaskId } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import { digits, listBetween } from "../../formats/documents/settings.ts";
import { REVIEW_QUESTIONS, TASK_COLUMNS } from "../../formats/documents/tasks-table.ts";
import { CRITERIA_SECTIONS } from "../../formats/documents/criteria-table.ts";
import { sectionOf, type WrittenDocument } from "../../formats/documents/written-document.ts";
import { criteriaOf, type PlanAndDesign, testTypeIn } from "./criteria.ts";
import { sectionTitled } from "./documents.ts";
import { ifAny } from "./facts.ts";
import { soundOf } from "./reader.ts";
import { growthOf, MEASURED } from "./sizes.ts";
import { markIn, tasksTable } from "./tasks.ts";
import type { Plan, PlanFault, PlanReading, ReviewQuestion, Rigor, Task, TaskKind } from "./types.ts";
import { circlesIn, isRelease, type Progress, waitsOf, waitsOnSharedFiles } from "./waits.ts";

/** A plan as it is written, and what was read from it. */
export interface PlanText {
  readonly document: WrittenDocument;
  readonly reading: PlanReading;
}
type Column = (typeof TASK_COLUMNS)[number];
type Tasks = { readonly tasks: readonly string[] };
type Found = { readonly tasks: readonly string[]; readonly found: readonly string[] };

const inTasks = (found: readonly { readonly task: string; readonly found: string }[]): Found | null => ifAny(found, { tasks: found.map(({ task }) => task), found: found.map((one) => one.found) });
/** What the reading has against one cell of each task: null for the whole row. */
function faultsOf({ reading }: PlanText, column: Column | null): readonly { readonly task: string; readonly found: string; readonly why: PlanFault["why"] }[] {
  const faults = reading.valid ? [] : reading.faults;
  return faults.flatMap(({ in: at, found, why }) => (at.part === "task" && at.column === column ? [{ task: at.task, found: found ?? "", why }] : []));
}
/** The tasks with no fault, each with what two of its cells say in the plan's own words. */
function soundRows({ document, reading }: PlanText): readonly { readonly task: Task; readonly files: string; readonly artifact: string }[] {
  const { tasks } = soundOf(reading);
  return (tasksTable(document)?.rows ?? []).flatMap(({ cell }) => {
    const task = [...tasks.values()].find(({ id }) => id === cell("id"));
    return task === undefined ? [] : [{ task, files: cell("files"), artifact: cell("artifact") }];
  });
}

// ---- the table and its rows

export const planHasItsTasks = refuses({
  name: "plan-has-its-tasks",
  decides: "A plan has a section for its tasks, with their table where a task is added to it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document, adding }: { readonly document: WrittenDocument; readonly adding: boolean }): { readonly missing: "section" | "table" } | null => {
    if (sectionTitled(document, "Tasks") === null) return { missing: "section" };
    return adding && tasksTable(document) === null ? { missing: "table" } : null;
  },
});

export const tasksTableHasItsColumns = refuses({
  name: "tasks-table-has-its-columns",
  decides: "The table of tasks has each of its columns. It may do without the one for what a task leaves, which its files say too.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ reading }: PlanText): { readonly columns: readonly string[] } | null => {
    const columns = (reading.valid ? [] : reading.faults).flatMap(({ in: at }) => (at.part === "tasks" ? [at.column] : []));
    return ifAny(columns, { columns });
  },
});

export const taskRowFitsItsColumns = refuses({
  name: "task-row-fits-its-columns",
  decides: "A row of the table of tasks has no more cells than the table has columns.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: (plan: PlanText): Tasks | null => {
    const faults = faultsOf(plan, null);
    return ifAny(faults, { tasks: faults.map(({ task }) => task) });
  },
});

type WrongId = { readonly tasks: readonly string[]; readonly wrong: readonly ("form" | "twice")[] };
export const taskHasAnIdOfItsOwn = refuses({
  name: "task-has-an-id-of-its-own",
  decides: "The id of a task is `T` and a number, and no other task has it.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: (plan: PlanText): WrongId | null => {
    const faults = faultsOf(plan, "id");
    return ifAny(faults, { tasks: faults.map(({ task }) => task), wrong: faults.map(({ why }) => (why === "given-twice" ? "twice" : "form")) });
  },
});

export const taskHasAStep = refuses({
  name: "task-has-a-step",
  decides: "A task is of one of the steps from 3 to 9, which come after the design.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: (plan: PlanText): Found | null => inTasks(faultsOf(plan, "step")),
});

export const taskHasAKind = refuses({
  name: "task-has-a-kind",
  decides: "A task is of one of the kinds there are.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: (plan: PlanText): Found | null => inTasks(faultsOf(plan, "kind")),
});

type WrongQuestions = Found & { readonly wrong: readonly ("no-review" | "no-list")[] };
export const questionsAreAReviews = refuses({
  name: "questions-are-a-reviews",
  decides: "Only a review is dealt questions, each once and by a name there is.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: (plan: PlanText): WrongQuestions | null => {
    const faults = faultsOf(plan, "task");
    const found = inTasks(faults);
    return found === null ? null : { ...found, wrong: faults.map(({ why }) => (why === "out-of-place" ? "no-review" : "no-list")) };
  },
});

export const taskWaitsForWhatIsThere = refuses({
  name: "task-waits-for-what-is-there",
  decides: "What a task is said to wait for is another task of the plan, an approval by its name, or something outside the run by its name.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: (plan: PlanText): Found | null => inTasks(faultsOf(plan, "deps")),
});

/** What follows the merge is of this step. */
const STEP_AFTER_THE_MERGE = 8;
export const correctionFollowsTheMerge = refuses({
  name: "correction-follows-the-merge",
  decides: "A correction comes after the merge, so it is of step 8.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ reading }: PlanText): Tasks | null => {
    const tasks = [...soundOf(reading).tasks.values()].filter(({ kind, step }) => kind === "correction" && step !== STEP_AFTER_THE_MERGE).map(({ id }) => id);
    return ifAny(tasks, { tasks });
  },
});

export const filePatternHasNoBracket = refuses({
  name: "file-pattern-has-no-bracket",
  decides: "A file a task may write is named with no marks but `*` and `?`. A bracket would stand for itself and match no file that was meant.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ reading }: PlanText): Found | null =>
    inTasks([...soundOf(reading).tasks.values()].flatMap(({ id, files }) => files.filter(({ path }) => /[[\]]/.test(path)).map(({ path }) => ({ task: id, found: path })))),
});

/** The whole cell where the criterion is shown by the close of the run and by no task. */
const AT_THE_CLOSE = "9";
export const criterionNamesATaskOfThePlan = refuses({
  name: "criterion-names-a-task-of-the-plan",
  decides: "A task a criterion is shown by is one of the plan's, or the close of the run alone.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: (documents: PlanAndDesign): { readonly criteria: readonly string[]; readonly found: readonly string[] } | null => {
    const ids = new Set((tasksTable(documents.plan)?.rows ?? []).map(({ cell }) => cell("id")));
    const wrong = criteriaOf(documents).flatMap(({ id, cell }) => {
      const words = cell("task");
      if (words === AT_THE_CLOSE || !/[A-Za-z0-9]/.test(words)) return [];
      return (listBetween(",")(words).value ?? []).filter((task) => !ids.has(task)).map((found) => ({ id, found }));
    });
    return ifAny(wrong, { criteria: wrong.map(({ id }) => id), found: wrong.map(({ found }) => found) });
  },
});

// ---- the order of the tasks

interface PlanInRun extends PlanText {
  /** Null where the run's record cannot be read. */
  readonly progress: Progress | null;
}
type Placed = "test" | "review" | "release";
/** The order of the three: what is tested is reviewed, and what was reviewed is released. */
const ORDER: readonly Placed[] = ["test", "review", "release"];
const placeOf = (task: Task): Placed | null => (task.kind === "test" || task.kind === "review" ? task.kind : isRelease(task) ? "release" : null);

/** Whether a review reads only what landed after the release, so that it is no review the release should have waited for. */
function readsOnlyLaterWork(review: Task, release: TaskId, { landed, dropped }: Progress): boolean {
  const named = review.needs.filter((need) => need.on !== "approval" || need.name !== "plan");
  const isLater = (task: TaskId): boolean => !landed.includes(task) || landed.indexOf(task) > landed.indexOf(release);
  return named.length > 0 && named.every((need) => need.on === "task" && need.task !== review.id && !dropped.includes(need.task) && isLater(need.task));
}

type OutOfOrder = { readonly tasks: readonly string[]; readonly are: readonly Placed[]; readonly of: readonly string[]; readonly is: readonly Placed[] };
export const tasksKeepTheirOrder = refuses({
  name: "tasks-keep-their-order",
  decides: "The tests come before the reviews and the reviews before the release, by their steps and, within a step, by their rows. A review of what landed after the release may follow it.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ reading, progress }: PlanInRun): OutOfOrder | null => {
    if (progress === null) return null;
    const isOpen = ({ id }: Task): boolean => !progress.landed.includes(id) && !progress.dropped.includes(id);
    const placed = [...soundOf(reading).tasks.values()].flatMap((task, at) => {
      const is = placeOf(task);
      return is === null || progress.dropped.includes(task.id) ? [] : [{ task, at, is }];
    });
    type One = (typeof placed)[number];
    const isAhead = (one: One, other: One): boolean => one.task.step < other.task.step || (one.task.step === other.task.step && one.at < other.at);
    const isWrong = (one: One, other: One): boolean => {
      if (ORDER.indexOf(one.is) >= ORDER.indexOf(other.is) || isAhead(one, other) || !(isOpen(one.task) || isOpen(other.task))) return false;
      return !(one.is === "review" && progress.landed.includes(other.task.id) && readsOnlyLaterWork(one.task, other.task.id, progress));
    };
    // A test is told of by itself, since it is the one to move, and so is a release that stands ahead of a review.
    const wrong = placed.flatMap((one) => {
      const other = one.is === "test" ? placed.find((two) => isWrong(one, two)) : one.is === "release" ? placed.find((two) => two.is === "review" && isWrong(two, one)) : undefined;
      return other === undefined ? [] : [{ one, other }];
    });
    return ifAny(wrong, { tasks: wrong.map(({ one }) => one.task.id), are: wrong.map(({ one }) => one.is), of: wrong.map(({ other }) => other.task.id), is: wrong.map(({ other }) => other.is) });
  },
});

const NOT_BEGUN: Progress = { begun: [], landed: [], dropped: [] };
export const noCircleOfWaits = refuses({
  name: "no-circle-of-waits",
  decides: "No tasks wait for each other in a circle, since none of them could ever start.",
  appliesTo: "file-write", override: "allowed", measuredAfresh: [],
  decide: ({ reading, progress }: PlanInRun): { readonly circles: readonly string[] } | null => {
    const circles = circlesIn(soundOf(reading), progress ?? NOT_BEGUN).map((circle) => circle.join(", "));
    return ifAny(circles, { circles });
  },
});

export const taskWaitsFor = chooses({
  name: "task-waits-for",
  decides: "A task waits for what its cell names and for what its kind asks: a build for the plan's approval, a test, a walk or a document for the code, the merge for the tests, the reviews and every earlier step.",
  appliesTo: "tool",
  decide: waitsOf,
});

// ---- whether the plan can be carried out

export const planHasCriteria = refuses({
  name: "plan-has-criteria",
  decides: "The plan or its design has a table of criteria with a criterion in it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (documents: PlanAndDesign): { readonly section: string } | null => (criteriaOf(documents).length === 0 ? { section: CRITERIA_SECTIONS[0] } : null),
});

/** What a person writes where there is nothing to say. */
const isNothing = (words: string): boolean => ["", "—", "-"].includes(words);
type NotTested = { readonly criteria: readonly string[]; readonly wrong: readonly ("type" | "fault")[]; readonly found: readonly string[] };
export const criterionSaysHowItIsTested = refuses({
  name: "criterion-says-how-it-is-tested",
  decides: "Each criterion has a type of test there is, and says what fault its test would find.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (documents: PlanAndDesign): NotTested | null => {
    const wrong = criteriaOf(documents).flatMap(({ id, cell }) => [
      ...(testTypeIn(cell("test-type")) === null ? [{ id, how: "type", found: cell("test-type") } as const] : []),
      ...(isNothing(cell("fails-when")) ? [{ id, how: "fault", found: cell("fails-when") } as const] : []),
    ]);
    return ifAny(wrong, { criteria: wrong.map(({ id }) => id), wrong: wrong.map(({ how }) => how), found: wrong.map(({ found }) => found) });
  },
});

export const walkIsPlanned = refuses({
  name: "walk-is-planned",
  decides: "A plan that owes a walk has a task for it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document, reading }: PlanText): { readonly walk: "required" } | null => {
    const hasOne = tasksTable(document)?.rows.some(({ cell }) => cell("kind") === "walk") === true;
    return soundOf(reading).header.walk === "required" && !hasOne ? { walk: "required" } : null;
  },
});

export const waitOnASharedFileSaysWhy = refuses({
  name: "wait-on-a-shared-file-says-why",
  decides: "A task that waits for another with which it shares a file of the program says what it needs from it. Git may merge the file, so the file alone is no reason.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ reading }: PlanText): { readonly tasks: readonly string[]; readonly waitFor: readonly string[] } | null => {
    const plan = soundOf(reading);
    // Tasks in a circle are told of as that: which of the waits is the one too many is then not known.
    if (circlesIn(plan, NOT_BEGUN).length > 0) return null;
    const waits = waitsOnSharedFiles(plan).filter(({ task }) => isBlank(markIn(task.does, "waits-row: ") ?? ""));
    return ifAny(waits, { tasks: waits.map(({ task }) => task.id), waitFor: waits.map(({ waitsFor }) => waitsFor) });
  },
});

/** The entries of a cell of files, each once. */
const entriesOf = (cell: string): readonly string[] => [...new Set(listBetween(",")(cell.replaceAll("`", "")).value ?? [])];
export const filesArePaths = refuses({
  name: "files-are-paths",
  decides: "Each file a task may write is named by a path.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (plan: PlanText): Found | null => {
    const isPath = (entry: string): boolean => !/[ \t]|<[^>]*>/.test(entry) && !["none", "-"].includes(entry);
    return inTasks(soundRows(plan).flatMap(({ task, files }) => (isNothing(files) ? [] : entriesOf(files).filter((entry) => !isPath(entry)).map((found) => ({ task: task.id, found })))));
  },
});

/** The kinds that write a part of the program, which may be there already. */
const WRITES_A_PART: ReadonlySet<TaskKind> = new Set<TaskKind>(["build", "test", "correction"]);
const REUSE = /^searched '.*[\p{L}\p{N}].*' in .*[\p{L}\p{N}].* · (?:reused|none fits:) (.*[\p{L}\p{N}].*)$/u;
const NOT_FILLED_IN = /<(?:pattern|paths|site|why)>/;
/** Whether words say what was searched for and what came of it. */
function saysWhatIsReused(words: string): boolean {
  const [, site] = NOT_FILLED_IN.test(words) ? [] : REUSE.exec(words) ?? [];
  return site !== undefined && site !== "none" && site !== "none.";
}
export const taskSaysWhatItReuses = refuses({
  name: "task-says-what-it-reuses",
  decides: "A task that writes a part of the program says in its section what was searched for, and what of it the task reuses or why nothing fits.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document, reading }: PlanText): Tasks | null => {
    const tasks = [...soundOf(reading).tasks.values()].filter(({ id, kind }) => {
      if (!WRITES_A_PART.has(kind)) return false;
      const said = (sectionOf(document, id)?.lines ?? []).flatMap(({ is, text }) => (is === "prose" ? /^[ \t]*(?:[-*+][ \t]+)?reuse:(.*)$/i.exec(text)?.[1] ?? [] : []));
      return !saysWhatIsReused(trimmed(said[0] ?? ""));
    }).map(({ id }) => id);
    return ifAny(tasks, { tasks });
  },
});

// ---- the reviews and the records

type Reader = "auditor" | "critic";
export const rigorDealsTheQuestions = chooses({
  name: "rigor-deals-the-questions",
  decides: "The critic reads for every question of a review. At the higher rigor the auditor reads the evidence in its place.",
  appliesTo: "tool",
  decide: (rigor: Rigor): Readonly<Record<ReviewQuestion, Reader>> => ({ evidence: rigor === "double" ? "auditor" : "critic", adversarial: "critic", structure: "critic" }),
});

/** What a review is to answer: the questions it names, else every one. Where the plan has no rigor or no scale none is dealt. */
function dealtTo(task: Task & { readonly kind: "review" }, { header }: Plan): readonly ReviewQuestion[] {
  return task.questions ?? (header.rigor === null || header.scale === null ? [] : REVIEW_QUESTIONS);
}
/** The records a cell of files names. The list of what an agent goes through and the one of its judgment calls are no record of a task. */
const recordsIn = (files: string): readonly string[] => entriesOf(files).filter((entry) => entry.includes("record/") && entry.endsWith(".md") && !/\.progress\.md$|(?:^|\/)assumptions\.md$/.test(entry));
const LEAVES_A_RECORD: ReadonlySet<TaskKind> = new Set<TaskKind>(["verify", "walk", "test", "review"]);

type Records = { readonly tasks: readonly string[]; readonly named: readonly string[]; readonly owed: readonly string[] };
export const taskNamesItsRecords = refuses({
  name: "task-names-its-records",
  decides: "A check, a walk and a test each name among their files the record they will leave, and a review one for each question it is to answer.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (plan: PlanText): Records | null => {
    const few = soundRows(plan).filter(({ task }) => LEAVES_A_RECORD.has(task.kind))
      .map(({ task, files }) => ({ task, named: recordsIn(files).length, owed: task.kind === "review" ? dealtTo(task, soundOf(plan.reading)).length : 1 })).filter(({ named, owed }) => named < owed);
    return ifAny(few, { tasks: few.map(({ task }) => task.id), named: few.map(({ named }) => String(named)), owed: few.map(({ owed }) => String(owed)) });
  },
});

export const reviewLeavesItsFirstRecord = refuses({
  name: "review-leaves-its-first-record",
  decides: "What a review is said to leave is the first of its records.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (plan: PlanText): Found & { readonly first: readonly string[] } | null => {
    const wrong = soundRows(plan).flatMap(({ task, files, artifact }) => {
      const [first] = task.kind === "review" ? recordsIn(files) : [];
      return first === undefined || first === artifact ? [] : [{ task: task.id, found: artifact, first }];
    });
    const found = inTasks(wrong);
    return found === null ? null : { ...found, first: wrong.map(({ first }) => first) };
  },
});

type ManyReaders = { readonly tasks: readonly string[]; readonly questions: readonly string[]; readonly rigor: string; readonly scale: string };
export const reviewIsOneRoles = refuses({
  name: "review-is-one-roles",
  decides: "The questions of one review are all read by one role, since one agent does it. A plan with no rigor or no scale deals none.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ reading }: PlanText): ManyReaders | null => {
    const plan = soundOf(reading);
    const { rigor, scale } = plan.header;
    const wrong = [...plan.tasks.values()].flatMap((task) => {
      if (task.kind !== "review") return [];
      const questions = dealtTo(task, plan);
      const readers = rigor === null || scale === null ? [] : questions.map((question) => rigorDealsTheQuestions.decide(rigor)[question]);
      return new Set(readers).size === 1 ? [] : [{ task: task.id, questions: questions.join(", ") }];
    });
    return ifAny(wrong, { tasks: wrong.map(({ task }) => task), questions: wrong.map(({ questions }) => questions), rigor: rigor ?? "", scale: scale ?? "" });
  },
});

export const questionsEndTheTask = refuses({
  name: "questions-end-the-task",
  decides: "The questions of a review are the last words of its cell, so that nothing after them is taken for one.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ reading }: PlanText): Tasks | null => {
    const tasks = [...soundOf(reading).tasks.values()].filter(({ kind, does }) => kind === "review" && / · questions: .* · /s.test(does)).map(({ id }) => id);
    return ifAny(tasks, { tasks });
  },
});

// ---- sizes and forecasts

/** What the tasks are said to do. The figures of every row count, those of a row with a fault too. */
const wordsOfTasks = ({ document }: Pick<PlanText, "document">): readonly string[] => (tasksTable(document)?.rows ?? []).map(({ cell }) => cell("task"));

export const growthLimitIsStated = refuses({
  name: "growth-limit-is-stated",
  decides: "A plan whose tasks state lines of the program, its tests or its tools says how far each may go over that.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: PlanText): { readonly limits: readonly string[] } | null => {
    const stated = new Set(document.head.stated.map(({ key }) => key));
    const limits = MEASURED.filter((measured) => growthOf(measured, wordsOfTasks({ document })).isStated && !stated.has(`overrun-${measured}`));
    return ifAny(limits, { limits });
  },
});

export const testsGrowWithAReason = refuses({
  name: "tests-grow-with-a-reason",
  decides: "A plan whose tests grow by more lines than its program says why they must.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: PlanText): { readonly tests: number; readonly code: number } | null => {
    const [tests, code] = [growthOf("tests", wordsOfTasks({ document })).net, growthOf("code", wordsOfTasks({ document })).net];
    return tests > 0 && tests > code && (document.head.values["tests-growth-reason"] ?? "") === "" ? { tests, code } : null;
  },
});

export const fixesAreForecast = refuses({
  name: "fixes-are-forecast",
  decides: "A plan says how many fixes it expects.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ document }: Pick<PlanText, "document">): { readonly found: string } | null => {
    const said = document.head.values["fix-forecast"] ?? "";
    return digits(/^[0-9]+$/)(said).value === null ? { found: said } : null;
  },
});
