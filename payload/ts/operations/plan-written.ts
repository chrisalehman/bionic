// A plan as it is written: the document at a path, what its pointers lead to, the run that was begun for it, and the lists of rules its
// text is held to. A write of a plan is held to them, and so is the plan that stands on the disk where a step or a commit is judged by it.
import { consult } from "../core/consult.ts";
import { byBytes } from "../core/text/order.ts";
import { folderOf, nameIn, pathIn } from "../core/text/paths.ts";
import type { Refusal } from "../domain/declared.ts";
import { choiceOf, documentHasAHead, documentHasContent, headHasItsSettings, headIsUnderstood, planHoldsNoState, settingChoiceIsRecorded } from "../domain/plan/document-rules.ts";
import { PLAN_ENDING } from "../domain/plan/documents.ts";
import { readHeader } from "../domain/plan/header.ts";
import { readPlan } from "../domain/plan/reader.ts";
import {
  correctionFollowsTheMerge, criterionNamesATaskOfThePlan, filePatternHasNoBracket, noCircleOfWaits, questionsAreAReviews, taskHasAKind, taskHasAnIdOfItsOwn, taskHasAStep, taskRowFitsItsColumns,
  tasksKeepTheirOrder, tasksTableHasItsColumns, taskWaitsForWhatIsThere,
} from "../domain/plan/task-rules.ts";
import type { Progress } from "../domain/plan/waits.ts";
import { isPlanOfARun, nameOfARun } from "../domain/run/rules.ts";
import type { RunState } from "../domain/run/types.ts";
import { readWrittenDocument, type WrittenDocument } from "../formats/documents/written-document.ts";
import { bytesOf, readAnyText } from "../system/files.ts";
import { isFile, namedFrom } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import type { InputOf } from "./asked.ts";
import { type Checkout, known } from "./checkout.ts";
import { runOfPlan } from "./runs.ts";

// ---- a document of a run

/** The folder of a project's documents. */
export const documentsOf = ({ main }: Pick<Checkout, "main">): string => pathIn(main, ".bionic/docs");
/** The folders of the documents a run is made of, each in the folder of the documents. */
export const RUN_FOLDERS: readonly string[] = ["specs/", "plans/", "adrs/", "incidents/"];
/** Whether a plan is there, and lies where the plans of the project do. */
export function isPlanOf(project: Pick<Checkout, "main">, plan: string): boolean {
  const documents = documentsOf(project);
  return isPlanOfARun(namedFrom(documents, plan, RUN_FOLDERS)?.slice(documents.length + 1).split("/") ?? []) && isFile(plan);
}
/** The folder of the record of a plan's run. */
export const recordFolderOf = (project: Pick<Checkout, "main">, plan: string): string => pathIn(documentsOf(project), `record/${nameOfARun.decide(plan).folder}`);
/** Where a path in a document's head leads: into the folder of documents by the name of one of its folders, the record's among them, and otherwise into the project. */
export const pointedFrom = (pointer: string, project: Pick<Checkout, "main">): string =>
  pathIn([...RUN_FOLDERS, "record/"].some((one) => pointer.startsWith(one)) ? documentsOf(project) : project.main, pointer);

export function documentOf(text: string): WrittenDocument {
  const read = readWrittenDocument({ ok: true, value: bytesOf(text) });
  if (!read.ok || !read.value.found) throw new Error("a text was not read as a document");
  return read.value.value;
}
export async function documentAt(path: string): Promise<WrittenDocument | null> {
  const text = known(await readAnyText(path));
  return text === null ? null : documentOf(text);
}

// ---- the rules its text is held to

type Stop = Parameters<typeof consult>[3];
/** A document by its head. */
export interface DocumentWritten extends InputOf<typeof documentHasContent>, Omit<InputOf<typeof headIsUnderstood>, "andTheProjects"> {}
export interface PlanWritten extends InputOf<typeof planHoldsNoState>, InputOf<typeof tasksKeepTheirOrder> {
  readonly criteria: InputOf<typeof criterionNamesATaskOfThePlan>;
  readonly choices: InputOf<typeof settingChoiceIsRecorded>;
}

const HEAD = [documentHasContent, documentHasAHead, headHasItsSettings, headIsUnderstood] as const;
const SETTINGS = [headHasItsSettings] as const;
const STATE = [planHoldsNoState] as const;
const CRITERIA = [criterionNamesATaskOfThePlan] as const;
const TASKS = [
  tasksTableHasItsColumns, taskRowFitsItsColumns, taskHasAnIdOfItsOwn, taskHasAStep, taskHasAKind, correctionFollowsTheMerge, questionsAreAReviews, taskWaitsForWhatIsThere, filePatternHasNoBracket,
  tasksKeepTheirOrder, noCircleOfWaits,
] as const;
const CHOICES = [settingChoiceIsRecorded] as const;

export const onItsHead = (written: DocumentWritten, stop: Stop): readonly Refusal[] => consult(HEAD, { ...written, andTheProjects: false }, [], stop);
/** The settings of the project that a head names beside those of the run. */
export const onItsSettings = (written: DocumentWritten, stop: Stop): readonly Refusal[] => consult(SETTINGS, { ...written, andTheProjects: true }, [], stop);
/** In the order they are asked, each only where none before it refused. */
export const listsOnPlan = (plan: PlanWritten, stop: Stop): readonly (() => readonly Refusal[])[] => [
  () => consult(STATE, plan, [], stop), () => consult(CRITERIA, plan.criteria, [], stop), ...(owesSoundTasks(plan.document) ? [() => consult(TASKS, plan, [], stop)] : []), () => consult(CHOICES, plan.choices, [], stop),
];
/** At the smallest scale the table of tasks is asked about only where several agents work by it, each part twice reviewed. */
const owesSoundTasks = ({ head: { values: { scale, rigor, multi_agent: several } } }: WrittenDocument): boolean => scale !== "task" || (rigor === "double" && several === true);

/**
 * Each way in which a plan that stands on the disk breaks the rules its write is held to. What its head lacks beside that leaves nothing
 * of the plan in doubt, and is asked when it is written alone.
 */
export const refusalsOfPlan = (plan: PlanWritten): readonly Refusal[] => listsOnPlan(plan, "never").flatMap((asked) => asked());
export const faultsOfPlan = (plan: PlanWritten): number => refusalsOfPlan(plan).length;

// ---- what stands about it

export interface PlanText {
  readonly file: string;
  readonly document: WrittenDocument;
  readonly present: string | null;
  readonly at: string;
  readonly pointsTo: (pointer: string) => string;
}
export async function planWritten(text: PlanText, store: Store): Promise<PlanWritten> {
  const found = await runOfPlan(text.at, store);
  const written = await planOfRun(text, found.is === "read" ? found.run : null);
  return found.is === "not-read" ? { ...written, progress: null } : written;
}
/** The same for whoever has read the run that was begun for it. */
export async function planOfRun({ file, document, present, at, pointsTo }: PlanText, run: RunState | null): Promise<PlanWritten> {
  // The design is read by the plan that stands: a waiver is recorded in a run, and a run begins with a plan that is written already.
  const design = present === null ? null : await designOf(documentOf(present), at, pointsTo);
  return {
    file, document, reading: readPlan(document), progress: progressOf(run),
    criteria: { plan: document, design: null },
    choices: { plan: document, design, chosen: (run?.settings ?? []).map(choiceOf) },
  };
}

/** The page a plan names as its design, and where none is there the one that stands for it among the designs, in the same folder and by the same name. */
export async function designOf(document: WrittenDocument, plan: string, pointsTo: PlanText["pointsTo"]): Promise<WrittenDocument | null> {
  const { header: { design } } = readHeader(document);
  const [folder, name] = [folderOf(plan), nameIn(plan).slice(0, -PLAN_ENDING.length)];
  return (design === null ? null : await documentAt(pointsTo(design))) ?? documentAt(pathIn(folderOf(folderOf(folder)), `specs/${nameIn(folder)}/${name}.spec.md`));
}

export function progressOf(run: RunState | null): Progress {
  const tasks = [...(run?.tasks ?? [])];
  const landed = tasks.flatMap(([task, state]) => (state.is === "landed" ? [{ task, at: state.landed.at }] : [])).toSorted((one, other) => byBytes(one.at, other.at)).map(({ task }) => task);
  const among = (...states: readonly (typeof tasks)[number][1]["is"][]): Progress["begun"] => tasks.filter(([, { is }]) => states.includes(is)).map(([task]) => task);
  return { begun: among("working", "ready", "returned"), landed, dropped: among("dropped") };
}
