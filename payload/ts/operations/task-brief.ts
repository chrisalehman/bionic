// The brief of a task: what the plan, the run's record, its reviews and git say of it, put into the document its agent works by. The tool
// that makes one and the tool that starts a task make it here. Nothing of it is kept but the document and the entry that names it.
import { consult } from "../core/consult.ts";
import { type OwnedPath, parseId, type TaskId } from "../core/ids.ts";
import { type Result, succeeded } from "../core/result.ts";
import { type Digest, digestOf } from "../core/text/digest.ts";
import type { Timestamp } from "../core/time.ts";
import {
  noBriefForUnknownTask, noBriefFromChangedSection, noBriefNamingUnknownTool, noBriefOverAnotherDocument, noBriefUnderNameNotOfItsTask, noLabelInTaskSection,
} from "../domain/agents/briefs.ts";
import { agentName, agentsHeld, filesAdded, isOpen } from "../domain/agents/entries.ts";
import { nameForTheTask, type PagesRead, pathsOfATask, pinsIn, shellTestsOf, toolsNamedIn } from "../domain/agents/task-brief.ts";
import type { AgentEntry } from "../domain/agents/types.ts";
import { ownCallsSince, rangeToRead } from "../domain/evidence/reading-asked.ts";
import { causeName, type QuestionAsRead, type Reading, readingsIn, type RecordedCause, toldAs } from "../domain/evidence/reviews.ts";
import { namedTaskCanBeRead } from "../domain/plan/drop-rules.ts";
import { readPlan } from "../domain/plan/reader.ts";
import { questionsOf } from "../domain/plan/readers.ts";
import type { Plan, PlanFault, ReviewQuestion, Task } from "../domain/plan/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import { approvedTextIsKept } from "../domain/run/rules.ts";
import type { RunState } from "../domain/run/types.ts";
import { approvalIn, PLAN } from "../domain/steps/approvals.ts";
import { notKept, writeDocument } from "../formats/change.ts";
import { documentCopy } from "../formats/claims/document-copy.ts";
import { renderedDocument } from "../formats/documents/rendered-document.ts";
import { REVIEW_QUESTIONS } from "../formats/documents/tasks-table.ts";
import { sectionOf, type WrittenDocument } from "../formats/documents/written-document.ts";
import { type IdsOf, pathOf, read, textOf, write } from "../formats/format.ts";
import { runRecord } from "../formats/records/run-record.ts";
import { faultInWords } from "../messages/fault-of-git.ts";
import { briefToKeep, type PartOfABrief } from "../messages/tell/task.ts";
import { bytesOf } from "../system/files.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { readKept, type Store } from "../system/store.ts";
import { apply, folderOf } from "./apply.ts";
import { type Called, openedIn, type Said } from "./caller.ts";
import { askInTime, faultOfGit, toldByGit } from "./git-answers.ts";
import { failsOnUnread, recordAt, tried, why } from "./kept.ts";
import { documentOf, pointedFrom } from "./plan-written.ts";
import { questionsReviewed } from "./reviews.ts";
import { approvalsOf, branchOf, proseOf, type RunUnderWay, runUnderWay } from "./run-read.ts";
import { addToRun } from "./runs.ts";
import { otherSessionsOf } from "./sessions.ts";
import { planUnderWay } from "./step-facts.ts";

// ---- what the work of a run is told by

export interface Work {
  readonly under: RunUnderWay;
  /** The plan as it is in force, with what the principal chose since. */
  readonly document: WrittenDocument;
  /** Its tasks, without a row that is not understood. */
  readonly plan: Plan;
  readonly faults: readonly PlanFault[];
  /** The agents of the run, each once, whoever holds them. */
  readonly agents: readonly AgentEntry[];
}
export async function workOf(run: RunState, { caller: { session }, store }: Called): Promise<Work> {
  const under = await runUnderWay(run, session, store);
  const [{ document, reading, plan }, others] = await Promise.all([planUnderWay(under), otherSessionsOf(session, store)]);
  return { under, document, plan, faults: reading.valid ? [] : reading.faults, agents: agentsHeld([under.session, ...others]).map(({ entry }) => entry).filter((entry) => entry.run === run.run) };
}
/** The rows that are not understood, by their ids as they are written. */
export const rowsNotRead = (faults: readonly PlanFault[]): readonly string[] => [...new Set(faults.flatMap(({ in: at }) => (at.part === "task" ? [at.task] : [])))];
/** The agents that have a task and have not ended, by their names. */
export const agentsWith = (task: TaskId, agents: readonly AgentEntry[]): readonly string[] => agents.filter((entry) => entry.task === task && isOpen(entry)).map(agentName);
/** Where the working branch stands, null where the plan names none or where it has no commit, or why git did not say. */
export const workingHeadOf = async ({ under: { begun: { project } }, plan: { header: { workingBranch } } }: Pick<Work, "under" | "plan">): Promise<Result<Commit | null, string>> =>
  (workingBranch === null ? succeeded(null) : tried(toldByGit(COMMANDS.commitAt(project, { name: `refs/heads/${workingBranch}` }))));
/** What a task is for. A cell that says there is nothing has a sign and no letter. */
export const servedBy = ({ serves }: Task): readonly string[] => serves.filter((one) => /[A-Za-z0-9]/.test(one));

// ---- the plan as it was approved

/** The texts of the plan that count: the one the principal approved last, and each that a task was registered with since, in their order. */
export interface ApprovedPlan {
  /** When that was. Null where the plan was not approved, and then there is no text. */
  readonly at: Timestamp | null;
  readonly texts: readonly WrittenDocument[];
  readonly refused: readonly Said[];
}
const KEPT = [approvedTextIsKept] as const;
export async function approvedPlanOf({ under, plan: { header } }: Work, called: Called): Promise<ApprovedPlan> {
  const { run } = under;
  const approval = approvalIn(await approvalsOf(under, header), PLAN);
  if (approval.is === "absent") return { at: null, texts: [], refused: [] };
  const { given } = approval;
  const documents = [...given.documents, ...run.planChanges.filter(({ at }) => at >= given.at).map(({ digest }) => digest)];
  const copies = await Promise.all(documents.map(async (digest) => ({ digest, text: await copyOf(digest, called.store) })));
  const kept = new Set(copies.flatMap(({ digest, text }) => (text === null ? [] : [digest])));
  const refused = consult(KEPT, { run: run.run, approval: { ...given, documents }, kept }, openedIn(KEPT, called), "never");
  return { at: given.at, texts: copies.flatMap(({ text }) => (text === null ? [] : [documentOf(text)])), refused };
}
/** What a document held when it was approved or a task was registered with it. Null where no copy of it is there. */
async function copyOf(digest: Digest, store: Store): Promise<string | null> {
  const copy = read(documentCopy, await readKept(pathOf(folderOf(store, documentCopy), documentCopy.place, { digest })), digest);
  if (!copy.ok) throw new Error(`the copy ${digest} of a document was not read: ${why(copy.error)}`);
  return copy.value.found ? textOf(copy.value.value) : null;
}
/** The tasks a text of the plan has, without a row that is not understood. */
export function tasksIn(text: WrittenDocument): Plan["tasks"] {
  const reading = readPlan(text);
  return (reading.valid ? reading.plan : reading.sound).tasks;
}

// ---- making one

export interface AskedBrief {
  readonly task: TaskId;
  /** The name of its agent. Null where the next free one of the task is to be taken. */
  readonly agent: string | null;
  /** Every tool bionic has, by its name. */
  readonly tools: readonly string[];
}
export interface MadeBrief {
  readonly name: string;
  /** From the project's folder, so that it is one word wherever the project lies. */
  readonly path: string;
  readonly lacks: readonly ("minutes" | "artifact")[];
  readonly hasSection: boolean;
}

const OF_THE_PLAN = [noBriefForUnknownTask, namedTaskCanBeRead] as const;
const OF_ITS_TASK = [noBriefUnderNameNotOfItsTask] as const;
const OVER = [noBriefOverAnotherDocument] as const;
const AS_APPROVED = [noBriefFromChangedSection] as const;
const SECTION = [noLabelInTaskSection] as const;
const TOOLS = [noBriefNamingUnknownTool] as const;

export async function briefMade(work: Work, { task: id, agent, tools }: AskedBrief, called: Called): Promise<{ readonly made: MadeBrief } | { readonly refused: readonly Said[] }> {
  const { under: { run: { run } }, document, plan, faults, agents } = work;
  const task = plan.tasks.get(id);
  // A row that is not understood is a row of the plan all the same, and the second rule says what is wrong with it.
  const isNotRead = rowsNotRead(faults).includes(id);
  const unknown = consult(OF_THE_PLAN, { task: id, plan: isNotRead ? { tasks: new Map([[id, null]]) } : plan, faults }, openedIn(OF_THE_PLAN, called), "at-first-refusal");
  if (unknown.length > 0 || task === undefined) return { refused: unknown };

  const name = agent ?? nameForTheTask(task, agents.map(agentName));
  const misnamed = consult(OF_ITS_TASK, { name, task: id, plan }, openedIn(OF_ITS_TASK, called), "never");
  if (misnamed.length > 0) return { refused: misnamed };
  const named = parseId("document", name);
  if (!named.ok) return { refused: [{ message: "task-brief-has-no-name", facts: { task: id, name } }] };

  const ids = { run, document: named.value };
  const at = pathOf(folderOf(called.store, renderedDocument), renderedDocument.place, ids);
  const path = `.bionic/state/${at.names.join("/")}`;
  const approved = await approvedPlanOf(work, called);
  if (approved.refused.length > 0) return { refused: approved.refused };
  const section = sectionIn(document, id);
  const first = approved.texts.find((text) => tasksIn(text).has(id));
  const against = [
    ...consult(OVER, { path, standing: await standingAt(at, ids, called.store) }, openedIn(OVER, called), "never"),
    ...consult(AS_APPROVED, { task: id, section, approved: first === undefined ? null : { section: sectionIn(first, id) } }, openedIn(AS_APPROVED, called), "never"),
    ...consult(SECTION, { task: id, section }, openedIn(SECTION, called), "never"),
  ];
  if (against.length > 0) return { refused: against };

  const head = await workingHeadOf(work);
  if (!head.ok) return { refused: [{ message: "working-head-not-told", facts: { task: id, why: head.error } }] };
  const { parts, lacks } = await partsOf(task, { work, name, section, approvedAt: approved.at, head: head.value });
  const body = briefToKeep(parts);
  const unfit = consult(TOOLS, { task: id, named: toolsNamedIn({ raw: body }), tools: new Set(tools) }, openedIn(TOOLS, called), "never");
  if (unfit.length > 0) return { refused: unfit };

  const rendered = { head: { document: "brief" }, body } as const;
  const unkept = notKept(await apply(writeDocument(renderedDocument, ids, rendered), called))
    ?? notKept(await addToRun(run, called.caller.session, { kind: "document-rendered", document: named.value, digest: digestOf(bytesOf(write(renderedDocument, rendered))) }, called, called.call));
  if (unkept !== null) return { refused: [{ message: "task-brief-not-made", facts: { task: id, path, why: unkept } }] };
  return { made: { name, path, lacks, hasSection: section !== null } };
}

/** What the plan says of a task under its own heading. Null where it says nothing there. */
function sectionIn(document: WrittenDocument, task: TaskId): string | null {
  const lines = sectionOf(document, task)?.lines.map(({ text }) => text) ?? [];
  const words = lines.join("\n").replace(/^(?:[ \t]*\n)+/, "").trimEnd();
  return words === "" ? null : words;
}

/** What stands where the brief is to be. One that was changed since bionic made it is that brief all the same, and is made again. */
async function standingAt(at: OwnedPath, { run, document }: IdsOf<"run" | "document">, store: Store): Promise<"nothing" | "this-brief" | "another"> {
  const file = await readKept(at);
  if (!file.ok) throw new Error(`what stands at ${at.names.join("/")} was not read: ${why(file.error)}`);
  if (file.value === null) return "nothing";
  return entriesOfKind(await recordAt(runRecord, { run }, store, failsOnUnread), "document-rendered").some((one) => one.document === document) ? "this-brief" : "another";
}

// ---- what it says

interface OfThisBrief {
  readonly work: Work;
  readonly name: string;
  readonly section: string | null;
  readonly approvedAt: Timestamp | null;
  /** Where the working branch stands. */
  readonly head: Commit | null;
}
/** The pages that were recorded for each question. */
export const pagesRead = ({ reviews }: Pick<RunState, "reviews">): PagesRead => new Map(REVIEW_QUESTIONS.map((one) => [one, reviews.filter(({ question }) => question === one).map(({ file }) => file)]));
/** An agent on a task of this many minutes or more writes down how far it is, each time as many have gone by. */
const REPORT_MINUTES = 15;
async function partsOf(task: Task, { work, name, section, approvedAt, head }: OfThisBrief): Promise<Pick<MadeBrief, "lacks"> & { readonly parts: readonly PartOfABrief[] }> {
  const { under: { run, begun: { project, plan, recordFolder }, configuration }, plan: { header }, agents } = work;
  const branch = await branchOf(project, header.workingBranch, header.base, proseOf(project, configuration.values));
  const mended = [...run.resolutions, ...run.causeLinks].filter((one) => one.task === task.id);
  const questions = task.kind !== "review" && mended.length === 0 ? []
    : await questionsReviewed({ run, plan: work.plan, main: project, branch: branch.base === null || typeof branch.sinceTheBase === "string" ? null : { base: branch.base, since: branch.sinceTheBase }, tests: [] });

  const paths = pathsOfATask(task, { folder: recordFolder, pages: pagesRead(run) });
  const files = [...new Set([...paths.files, ...agents.filter((entry) => entry.task === task.id).flatMap(filesAdded)])];
  const pinned = await pinnedFor(files, project, head);
  const state = stateOfTask(run, task.id);
  const placed = (path: string): string => placedIn(path, project);
  return {
    lacks: [...(task.minutes === null || task.minutes === 0 ? ["minutes"] as const : []), ...(paths.artifact === null ? ["artifact"] as const : [])],
    parts: [
      {
        message: "brief-labels", facts: {
          task: task.id, minutes: task.minutes ?? 0, artifact: paths.artifact === null ? "" : placed(paths.artifact), progress: (task.minutes ?? 0) >= REPORT_MINUTES ? placed(paths.progress) : "", reportMinutes: REPORT_MINUTES, files: files.map(placed),
          pinned: pinned.map(({ path }) => path), pinnedBy: pinned.map(({ by }) => by.join(", ")), questions: task.kind === "review" ? questionsOf(task) : [],
        },
      },
      {
        message: "brief-task", facts: {
          task: task.id, does: task.does, kind: task.kind, step: task.step, serves: servedBy(task), needs: task.needs.map((need) => ("task" in need ? need.task : "name" in need ? need.name : need.on)),
          project, plan, branch: header.workingBranch ?? "", head: head ?? "",
        },
      },
      ...(state.is === "returned" ? [{ message: "brief-returned", facts: { reason: state.returned.reason } } as const] : []),
      ...(task.kind === "review" ? partsOfAReview(questionsOf(task), { questions, run, head, approvedAt }) : partsOfAFix(mended, questions)),
      ...(task.kind === "build" ? [{ message: "brief-work-is-read", facts: {} } as const] : []),
      section === null ? { message: "brief-has-no-section", facts: { task: task.id, name, isApproved: approvedAt !== null } } : { message: "brief-section", facts: { section } },
    ],
  };
}

/**
 * A record lies in the main checkout alone, so a brief gives its whole path, which leads there from a worktree too. Where the project's
 * own folder has a sign that ends a path in a brief, it is given from that folder.
 */
function placedIn(path: string, project: string): string {
  if (!["record/", ".bionic/", `${project}/.bionic/`].some((start) => path.startsWith(start))) return path;
  const whole = pointedFrom(path, { main: project });
  return /[\s,;()#"'`[\]]/.test(project) ? whole.slice(project.length + 1) : whole;
}

interface Pinned {
  readonly path: string;
  /** The tests that read it, by their names. */
  readonly by: readonly string[];
}
/** The files a shell test reads, beside those the task has: what it is about may be changed there. */
async function pinnedFor(files: readonly string[], project: string, head: Commit | null): Promise<readonly Pinned[]> {
  if (head === null) return [];
  const read = await Promise.all(shellTestsOf({ files }).map(async (test) => {
    const answer = await askInTime(COMMANDS.fileAt(project, { commit: head, path: `tests/${test}` }));
    // git refuses where there is no such file yet. Any other reason leaves it unknown what the test reads.
    if (!answer.ok && answer.error.why !== "refused") throw new Error(faultInWords(faultOfGit(answer.error)));
    return { test, text: answer.ok ? answer.value : null };
  }));
  const pins = read.flatMap(({ test, text }) => (text === null ? [] : pinsIn(text).map((path) => ({ test, path }))));
  const paths = new Set(pins.map(({ path }) => path).filter((path) => !files.includes(path)));
  return [...paths].map((path) => ({ path, by: [...new Set(pins.filter((one) => one.path === path).map(({ test }) => test))] }));
}

// ---- what a review reads, and what a fix mends

interface OfAReview extends Pick<OfThisBrief, "approvedAt" | "head"> {
  readonly questions: readonly QuestionAsRead[];
  readonly run: RunState;
}
function partsOfAReview(asked: readonly ReviewQuestion[], { questions, run, head, approvedAt }: OfAReview): readonly PartOfABrief[] {
  const ranges = questions.filter(({ question }) => asked.includes(question)).map(rangeToRead);
  const calls = asked.includes("structure") ? ownCallsSince(run, approvedAt) : [];
  return [
    ...ranges.map(({ question, from, scope }): PartOfABrief => ({ message: "brief-range", facts: { question, from: from ?? "", to: head ?? "", scope } })),
    ...ranges.flatMap(({ question, confirms }): readonly PartOfABrief[] => (confirms === null ? [] : [
      { message: "brief-failed-reading", facts: { question, file: confirms.file, commit: confirms.commit } }, ...confirms.causes.map((cause) => findingOf(confirms, cause, cause.fixes)),
      ...run.diagnoses.filter((one) => one.question === question && one.at >= confirms.at).map(({ cause, belongs, missed, decided }): PartOfABrief => ({ message: "brief-diagnosis", facts: { question, cause, belongs, missed, decided } })),
    ])),
    ...(calls.length === 0 ? [] : [{ message: "brief-own-calls", facts: { ids: calls.map(({ id }) => id), says: calls.map(({ says }) => says) } } as const]),
  ];
}

/** Each finding a task answers, as its review says it, and then what a fix owes. Of a page that changed or went the finding has its name alone. */
function partsOfAFix(mended: readonly { readonly review: Digest; readonly cause: number }[], questions: readonly QuestionAsRead[]): readonly PartOfABrief[] {
  const readings = questions.flatMap(({ links }) => readingsIn(links));
  const found = new Map(mended.map(({ review, cause: number }): readonly [string, PartOfABrief] => {
    const reading = readings.find(({ digest }) => digest === review);
    const cause = reading?.causes.find((one) => one.cause === number);
    const finding = causeName({ file: reading?.file ?? review }, { cause: number });
    return [finding, reading === undefined || cause === undefined ? { message: "brief-finding", facts: { finding, severity: "", reach: "", says: "", files: [], fixedBy: [], landedAt: [] } } : findingOf(reading, cause, [])];
  }));
  return found.size === 0 ? [] : [...found.values(), { message: "brief-fix-answers-its-class", facts: {} }];
}
const findingOf = (reading: Reading, cause: RecordedCause, fixes: RecordedCause["fixes"]): PartOfABrief => ({
  message: "brief-finding",
  facts: { finding: causeName(reading, cause), severity: cause.severity, reach: cause.reach, says: toldAs(cause), files: cause.files, fixedBy: fixes.map(({ task }) => task), landedAt: fixes.map(({ commit }) => commit) },
});
