// What the event before a file write does: it gathers what the disk and the store say of the write, asks the rules on it in their order,
// and records a new plan as the session's before the write goes on. Of two rules that refuse, the first is the one that is told.
import type { FileWriteCall } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import type { AgentId, SessionId, ToolCallId } from "../../core/ids.ts";
import { parseId } from "../../core/ids.ts";
import { type Digest, digestOfValue } from "../../core/text/digest.ts";
import { byBytes } from "../../core/text/order.ts";
import { folderOf, isRooted, nameIn, pathIn, unfolded } from "../../core/text/paths.ts";
import { entryOfAgent } from "../../domain/agents/entries.ts";
import { roleOf } from "../../domain/agents/roles.ts";
import { noWriteByReadOnlyAgent, noWriteWithAgentsNotToldApart, noWriteWithoutRecordedStart } from "../../domain/agents/rules.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { ActiveSession, TaskWorktree } from "../../domain/agents/types.ts";
import { noWriteInAnothersWorktree } from "../../domain/agents/worktrees.ts";
import type { Question, Refusal } from "../../domain/declared.ts";
import { noMisstatedAskedCommandWritten, settingsChangeAsked, settingsChangeIsNoAgents } from "../../domain/permissions/action-rules.ts";
import { noWriteIntoMemoryStore, noWriteIntoProtectedStore } from "../../domain/permissions/places.ts";
import {
  decisionRecordsAreThere, designIsStated, documentHasAHead, documentHasContent, documentOpensOnItsGoal, documentStandsInItsFolder, headHasItsSettings, headIsUnderstood, planHoldsNoState,
  planIsWrittenInTheMainCheckout, requirementsStandUnderThemes, settingChoiceIsRecorded,
} from "../../domain/plan/document-rules.ts";
import { readHeader } from "../../domain/plan/header.ts";
import { readPlan } from "../../domain/plan/reader.ts";
import {
  correctionFollowsTheMerge, criterionNamesATaskOfThePlan, filePatternHasNoBracket, noCircleOfWaits, questionsAreAReviews, taskHasAKind, taskHasAnIdOfItsOwn, taskHasAStep, taskRowFitsItsColumns,
  tasksKeepTheirOrder, tasksTableHasItsColumns, taskWaitsForWhatIsThere,
} from "../../domain/plan/task-rules.ts";
import type { Progress } from "../../domain/plan/waits.ts";
import type { RunState } from "../../domain/run/types.ts";
import { addEntry } from "../../formats/change.ts";
import { runBegun } from "../../formats/claims/run-begun.ts";
import { type Configuration, readConfiguration } from "../../formats/documents/configuration.ts";
import { readWrittenDocument, type WrittenDocument } from "../../formats/documents/written-document.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import { worktreeOwner } from "../../formats/records/worktree-owner.ts";
import { readEnvironment } from "../../system/environment.ts";
import { bytesOf, readBytes } from "../../system/files.ts";
import { askGit, COMMANDS } from "../../system/git.ts";
import { holds, resolved, standing } from "../../system/paths.ts";
import { whereLies } from "../../system/protected.ts";
import { deadlineIn } from "../../system/signals.ts";
import type { Store } from "../../system/store.ts";
import type { Working } from "../apply.ts";
import { byThisCore } from "../caller.ts";
import { type Checkout, checkoutOf, known, projectOf, worktreeOf } from "../checkout.ts";
import { failsOnUnread, idsKept, recordAt, valueAt, valuesOf } from "../kept.ts";
import { runOf } from "../runs.ts";
import { sessionOf } from "../sessions.ts";

export interface ReportedWrite {
  readonly session: SessionId;
  readonly agent: AgentId | null;
  readonly agentType: string | null;
  /** The folder the call was made from. */
  readonly folder: string;
  readonly toolCall: ToolCallId;
  readonly fileWrite: Pick<FileWriteCall, "path" | "change">;
}
interface Answer {
  readonly refusals: readonly Refusal[];
  readonly questions: readonly Question[];
}

export async function beforeWrite(write: ReportedWrite, working: Working): Promise<Answer> {
  const found = await gathered(write, working.store);
  const answer = answerTo(found);
  if (answer.refusals.length === 0 && answer.questions.length === 0 && found.active?.newPlan != null) await recordPlan(found.active.newPlan, write, working);
  return answer;
}

// ---- the rules, in their order

type InputOf<Rule extends { readonly decide: (input: never) => unknown }> = Parameters<Rule["decide"]>[0];
interface PlanWritten extends InputOf<typeof planHoldsNoState>, InputOf<typeof tasksKeepTheirOrder> {
  readonly criteria: InputOf<typeof criterionNamesATaskOfThePlan>;
  readonly choices: InputOf<typeof settingChoiceIsRecorded>;
}
/** A document of a run as the write would leave it. */
interface Judged extends InputOf<typeof documentHasContent>, InputOf<typeof headIsUnderstood> {
  readonly from: InputOf<typeof planIsWrittenInTheMainCheckout> | null;
  /** Null where it is no plan, or where the change does not fit it and so will not be made. */
  readonly plan: PlanWritten | null;
  /** What only the whole text of a page is asked for. An edit may take a page to pieces that the next one puts together. */
  readonly whole: { readonly design: InputOf<typeof designIsStated> & InputOf<typeof decisionRecordsAreThere> | null; readonly owesItsGoal: boolean; readonly isRequirements: boolean } | null;
}
interface Found {
  readonly store: InputOf<typeof noWriteIntoProtectedStore>;
  /** Null in a session in which bionic is not active, where the protected store alone is refused. */
  readonly active: {
    readonly who: InputOf<typeof noWriteWithAgentsNotToldApart> & InputOf<typeof noWriteWithoutRecordedStart> & InputOf<typeof noWriteInAnothersWorktree>;
    /** By the text of the path, and by where it leads. */
    readonly memory: readonly InputOf<typeof noWriteIntoMemoryStore>[];
    /** Null where the write leaves what the principal is asked about as it is. */
    readonly settings: InputOf<typeof settingsChangeAsked> & InputOf<typeof noMisstatedAskedCommandWritten> | null;
    readonly place: InputOf<typeof documentStandsInItsFolder> | null;
    readonly document: Judged | null;
    /** The path of a plan that is the session's once it is written. */
    readonly newPlan: string | null;
  } | null;
}

const WHO = [noWriteWithAgentsNotToldApart, noWriteByReadOnlyAgent, noWriteWithoutRecordedStart, noWriteInAnothersWorktree] as const;
const MEMORY = [noWriteIntoMemoryStore] as const;
const SETTINGS = [settingsChangeIsNoAgents, settingsChangeAsked, noMisstatedAskedCommandWritten] as const;
const STORE = [noWriteIntoProtectedStore] as const;
const PLACE = [documentStandsInItsFolder] as const;
const HEAD = [documentHasContent, documentHasAHead, headHasItsSettings, headIsUnderstood] as const;
const FROM = [planIsWrittenInTheMainCheckout] as const;
const SETTINGS_OF_A_PLAN = [headHasItsSettings] as const;
const STATE = [planHoldsNoState] as const;
const CRITERIA = [criterionNamesATaskOfThePlan] as const;
const TASKS = [
  tasksTableHasItsColumns, taskRowFitsItsColumns, taskHasAnIdOfItsOwn, taskHasAStep, taskHasAKind, correctionFollowsTheMerge, questionsAreAReviews, taskWaitsForWhatIsThere, filePatternHasNoBracket,
  tasksKeepTheirOrder, noCircleOfWaits,
] as const;
const CHOICES = [settingChoiceIsRecorded] as const;
const DESIGN = [designIsStated, decisionRecordsAreThere] as const;
const GOAL = [documentOpensOnItsGoal] as const;
const THEMES = [requirementsStandUnderThemes] as const;

type Asked = () => readonly Refusal[];
/** Each list is asked only where none before it refused, and a refusal takes the place of a question. */
function answerTo({ store, active }: Found): Answer {
  const settings = active?.settings == null ? [] : consult(SETTINGS, active.settings, new Set(), "at-first-refusal");
  const lists: readonly Asked[] = [
    ...(active === null ? [] : listsOnPlaces(active)), () => settings.filter((one) => one.says === "refuse"), () => consult(STORE, store, new Set(), "at-first-refusal"),
    ...(active?.place == null ? [] : [active.place].map((place) => () => consult(PLACE, place, new Set(), "at-first-refusal"))), ...(active?.document == null ? [] : listsOnDocument(active.document)),
  ];
  for (const asked of lists) {
    const refusals = asked();
    if (refusals.length > 0) return { refusals, questions: [] };
  }
  return { refusals: [], questions: settings.filter((one) => one.says === "ask") };
}
const listsOnPlaces = ({ who, memory }: NonNullable<Found["active"]>): readonly Asked[] => [() => consult(WHO, who, new Set(), "at-first-refusal"), ...memory.map((one) => () => consult(MEMORY, one, new Set(), "at-first-refusal"))];
const listsOnDocument = (judged: Judged): readonly Asked[] => {
  const { from, plan, whole } = judged;
  return [
    () => consult(HEAD, { ...judged, isPlan: false }, new Set(), "at-first-refusal"),
    ...(from === null ? [] : [() => consult(FROM, from, new Set(), "at-first-refusal"), () => consult(SETTINGS_OF_A_PLAN, { ...judged, isPlan: true }, new Set(), "at-first-refusal")]),
    ...(plan === null ? [] : [
      () => consult(STATE, plan, new Set(), "at-first-refusal"), () => consult(CRITERIA, plan.criteria, new Set(), "at-first-refusal"),
      ...(owesSoundTasks(plan.document) ? [() => consult(TASKS, plan, new Set(), "at-first-refusal")] : []),
      () => consult(CHOICES, plan.choices, new Set(), "at-first-refusal"),
    ]),
    ...(whole?.design == null ? [] : [whole.design].map((design) => () => consult(DESIGN, design, new Set(), "at-first-refusal"))),
    ...(whole?.owesItsGoal === true ? [() => consult(GOAL, judged, new Set(), "at-first-refusal")] : []),
    ...(whole?.isRequirements === true ? [() => consult(THEMES, judged, new Set(), "at-first-refusal")] : []),
  ];
};

/** At the smallest scale the table of tasks is asked about only where several agents work by it, each part twice reviewed. */
const owesSoundTasks = ({ head: { values: { scale, rigor, multi_agent: several } } }: WrittenDocument): boolean => scale !== "task" || (rigor === "double" && several === true);

// ---- what the disk and the store say

async function gathered(write: ReportedWrite, store: Store): Promise<Found> {
  const session = await sessionOf(write.session, store);
  const environment = readEnvironment();
  const project = projectOf(environment);
  if (!project.ok) throw new Error(`the project is not known: ${project.error.name}`);
  const named = namedPath(write, environment.home);
  const ofStore: Found["store"] = { touched: [{ access: "write", path: named, lies: whereLies({ access: "write", path: named }, project.value).lies }], store: store.protected.path };
  if (!isActive(session)) return { store: ofStore, active: null };

  const at = placeOf(named, checkoutOf(project.value));
  const [who, settings, document] = await Promise.all([whoWrites(write, at, session, store), settingsWritten(write, at), documentWritten(write, at, store)]);
  return { store: ofStore, active: { who, memory: memoryWritten(at, project.value.claudeHome), settings, place: null, document: null, newPlan: null, ...document } };
}

/** The path as the call means it, whole. What goes up in it stays, since behind a link the disk may take it to another place. */
function namedPath({ folder, fileWrite: { path } }: ReportedWrite, home: ReturnType<typeof readEnvironment>["home"]): string {
  if (path.startsWith("~/") && home.ok) return `${home.value}/${path.slice(2)}`;
  return isRooted(path) ? path : `${folder}/${path}`;
}

interface Place {
  /** With nothing in it that goes up, as the harness writes it. */
  readonly path: string;
  /** Where that leads on the disk, and where the disk leads what the call gave, which goes up from the end of a link and not from where it stands. */
  readonly spots: readonly [string, string];
  readonly checkout: Checkout;
  readonly worktree: string | null;
}
function placeOf(named: string, checkout: Checkout): Place {
  const path = unfolded(named);
  const [real, other] = [ledTo(path), ledTo(named)];
  return { path, spots: [real, other], checkout, worktree: worktreeOf(real, checkout) ?? worktreeOf(other, checkout) };
}
const ledTo = (path: string): string => known(resolved(path));
/**
 * A resolved path as it is named from a folder it lies in, or null where it lies in none such. The disk may have a second path to the
 * folder, and may take two cases of a name for one: each name below it that is one of `names` for the disk is given as that one.
 */
function namedFrom(folder: string, path: string, names: readonly string[] = []): string | null {
  if (!holds(folder, path)) return null;
  const above = folderOf(path);
  const from = above === path ? null : namedFrom(folder, above, names);
  return from === null ? folder : pathIn(from, names.find((name) => holds(pathIn(above, name), path)) ?? nameIn(path));
}
/** What is asked about Claude Code's memory folders. One of them may itself be a link, so the text of the path counts beside where it leads. */
function memoryWritten({ path, spots }: Place, claudeHome: string): NonNullable<Found["active"]>["memory"] {
  const projects = pathIn(claudeHome, "projects");
  const real = ledTo(projects);
  return [{ written: [path], projects }, { written: spots.flatMap((spot) => namedFrom(real, spot, ["memory"]) ?? []), projects: real }];
}

/** What a file says, and null where no file is. A letter that cannot be read stands for itself, so that one of them hides nothing of the rest. */
async function textAt(path: string): Promise<string | null> {
  const real = ledTo(path);
  if (known(standing(real))?.isFile() !== true) return null;
  const bytes = known(await readBytes(real));
  return bytes === null ? null : new TextDecoder("utf-8", { ignoreBOM: true }).decode(bytes);
}
/** What the change would make of a text, and null where it does not fit it. The harness then makes no change at all. */
function changed(change: FileWriteCall["change"], text: string): string | null {
  if (change.how === "whole") return change.content.raw;
  if (change.how === "notebook-cell") return null;
  const [from, to] = [change.from.raw, change.to.raw];
  if (from === "") return text === "" ? to : null;
  const parts = text.split(from);
  return parts.length === 2 || (parts.length > 2 && change.every) ? parts.join(to) : null;
}

// ---- who writes

async function whoWrites({ agent, agentType }: ReportedWrite, { worktree }: Place, { agents }: ActiveSession, store: Store): Promise<NonNullable<Found["active"]>["who"]> {
  const entry = agent === null ? null : entryOfAgent(agent, agents.entries.values());
  // Whose a worktree is counts for an agent of bionic's alone, so a name or a record that says nothing of that stops nobody else.
  const isHeld = entry !== null && roleOf(agentType) !== null;
  return { agent, agentType, agents, guarded: true, entry, needsEntry: worktree !== null, worktree: worktree === null || !isHeld ? null : await ownerOf(worktree, store) };
}
/** A worktree is known by its folder's name, and is whose its record says last. One that bionic did not make has no record. */
async function ownerOf(path: string, store: Store): Promise<Pick<TaskWorktree, "id" | "path" | "agentName">> {
  const id = parseId("worktree", nameIn(path));
  if (!id.ok) throw new Error(`the worktree ${path} has a name that is no id`);
  const last = (await recordAt(worktreeOwner, { worktree: id.value }, store, failsOnUnread)).at(-1);
  return { id: id.value, path, agentName: last?.agentName ?? null };
}

// ---- what the principal is asked about

async function settingsWritten({ agent, fileWrite: { change } }: ReportedWrite, { spots, checkout: { main } }: Place): Promise<NonNullable<Found["active"]>["settings"]> {
  const file = ledTo(pathIn(main, ".bionic/config.yaml"));
  if (!spots.some((spot) => holds(file, spot))) return null;
  const text = (await textAt(file)) ?? "";
  const then = changed(change, text);
  if (then === null) return null;
  const [before, after] = [askedBy(text), askedBy(then)];
  const isAgent = agent !== null;
  // Nothing says yet whether the principal confirmed that the question is off, so it stands. What an agent changes is the file's own word.
  const holdsNow = { ...before, asks: isAgent ? before.asks : true };
  return saidBy(holdsNow) === saidBy(after) ? null : { before: holdsNow, after, faults: after.faults, isAgent, prompt: before.asks ? "on" : "off-unconfirmed" };
}
const saidBy = ({ asks, commands, faults }: ReturnType<typeof askedBy>): Digest => digestOfValue({ asks, commands: commands.map((one) => ({ ...one })), faults: faults.map((one) => ({ ...one })) });
/** What a configuration says of the question, with what is wrong in its list whatever line that stands on. */
function askedBy(text: string): { readonly asks: boolean; readonly commands: NonNullable<Configuration["values"]["screen-commands"]>; readonly faults: Configuration["faults"] } {
  const read = readConfiguration<never>({ ok: true, value: bytesOf(text) });
  if (!read.ok) throw new Error(`the configuration was not read: ${read.error.why}`);
  if (!read.value.found) return { asks: true, commands: [], faults: [] };
  const { values, faults } = read.value.value;
  return { asks: values["permission-screen"] !== "off", commands: values["screen-commands"] ?? [], faults: faults.flatMap((one) => ("key" in one && one.key === "screen-commands" ? [{ ...one, line: 0 }] : [])) };
}

// ---- the documents of a run

const isRuns = (name: string): boolean => [".plan.md", ".spec.md", ".requirements.md"].some((ending) => name.endsWith(ending)) || /^(?:continuation|adr-).*\.md$/s.test(name);
const isPlan = (name: string): boolean => name.endsWith(".plan.md");
const isRecord = (name: string): boolean => name.startsWith("adr-");
/** The folders of a run's documents. */
const KINDS = ["specs/", "plans/", "adrs/", "incidents/"];

type Written = Pick<NonNullable<Found["active"]>, "place" | "document" | "newPlan">;
/**
 * Empty for a file that is no document of a run and lies in no other copy of bionic's folder. The name a file has in its folder counts
 * first, also where a link stands under it, and then the file that link leads to, or the one the disk has under another case of the name.
 */
async function documentWritten(write: ReportedWrite, at: Place, store: Store): Promise<Written | null> {
  const { path, spots: [real], checkout: { main } } = at;
  for (const spot of new Set([pathIn(ledTo(folderOf(path)), nameIn(path)), real])) {
    const named = [main, "/"].map((folder) => namedFrom(folder, spot, [".bionic"])).find((one) => one !== null) ?? spot;
    const found = await documentIn(named, write, at, store);
    if (found !== null && (found.document !== null || found.place?.stands !== "there")) return found;
  }
  return null;
}
async function documentIn(spot: string, write: ReportedWrite, at: Place, store: Store): Promise<Written | null> {
  const { path, checkout: { main }, worktree } = at;
  const { path: file, change } = write.fileWrite;
  const folder = pathIn(main, ".bionic/docs");
  const [place, name, docs] = [folderOf(spot), nameIn(spot), ledTo(folder)];
  if (worktree === null && !isOfProject(place, main)) return null;

  const [kind = "", ...below] = namedFrom(docs, spot, KINDS)?.slice(docs.length + 1).split("/") ?? [];
  const isUnder = kind !== "";
  if (isUnder && !(KINDS.includes(`${kind}/`) && isRuns(name))) return null;

  const present = await textAt(path);
  const then = present === null && change.how !== "whole" ? null : changed(change, present ?? "");
  const text = then ?? present;
  if (!isUnder) {
    // Any other file is taken for what it is by the head it has, until a write gives it another whole.
    const isRunsPage = hasHeadOfRun(documentOf((isRuns(name) || change.how === "whole" ? text : present) ?? ""));
    const isTracked = isRunsPage && isRecord(name) && (await isTrackedByGit(place, name));
    const isElsewhere = isRunsPage && !isTracked;
    const holder = /^(.*)\/\.bionic(?:\/.*)?$/s.exec(`${place}/${name}`)?.[1];
    const stands = isElsewhere ? "elsewhere" : holder !== undefined && holder !== main ? "in-another-copy" : "there";
    return { place: { file, folder, stands }, document: isTracked ? await judged(write, at, { name, text, then, present }, store) : null, newPlan: null };
  }
  const isNew = present === null && change.how === "whole" && write.agent === null;
  const startsARun = isPlan(name) && (kind === "plans" || kind === "incidents") && below.length <= 2;
  return { place: null, document: await judged(write, at, { name, text, then, present }, store), newPlan: isNew && startsARun ? pathIn(place, name) : null };
}

/** A file belongs to the nearest project over it, which may be one that stands inside this one. */
function isOfProject(place: string, main: string): boolean {
  for (let folder = place; folder !== main; folder = folderOf(folder)) {
    if (folder === folderOf(folder) || known(standing(pathIn(folder, ".bionic")))?.isDirectory() === true) return false;
  }
  return true;
}
const hasHeadOfRun = ({ head: { stated, values } }: WrittenDocument): boolean => stated.some(({ key }) => key === "canonical_sdlc_version") || values["governing-skill"] === "canonical-sdlc";

/** The longest git is waited for. Where it gives no answer the file counts as one git does not track. */
const GIT_MS = 3000;
async function isTrackedByGit(folder: string, file: string): Promise<boolean> {
  const answer = await askGit(COMMANDS.tracks(folder, { file }), deadlineIn(GIT_MS));
  return answer.ok && answer.value;
}

function documentOf(text: string): WrittenDocument {
  const read = readWrittenDocument({ ok: true, value: bytesOf(text) });
  if (!read.ok || !read.value.found) throw new Error("a text was not read as a document");
  return read.value.value;
}
async function documentAt(path: string): Promise<WrittenDocument | null> {
  const text = await textAt(path);
  return text === null ? null : documentOf(text);
}

interface Texts {
  readonly name: string;
  /** What the file would say, or says where the change does not fit it. Null where no file is and the change makes none. */
  readonly text: string | null;
  readonly then: string | null;
  readonly present: string | null;
}
async function judged(write: ReportedWrite, { path, checkout }: Place, { name, text, then, present }: Texts, store: Store): Promise<Judged> {
  const { agent, agentType, folder, fileWrite: { path: file, change } } = write;
  const { main } = checkout;
  const document = documentOf(text ?? "");
  // A session that was started as an agent of some type gives the type in its main thread too, and may write a plan from where it works.
  const from = isPlan(name) ? { file, byAgent: agent !== null || agentType !== null, worktree: worktreeOf(ledTo(folder), checkout), main } : null;
  const pointsTo = (pointer: string): string => pointedFrom(pointer, main);
  const design = async (): Promise<NonNullable<Judged["whole"]>["design"]> => {
    const { design: pointer, adrs } = document.head.values;
    const at = pointer === null ? null : pointsTo(pointer);
    const pointed = at === null ? null : { file: at, document: await documentAt(at) };
    const found = await Promise.all((adrs ?? []).map(async (stated) => ({ stated, file: pointsTo(stated), isThere: (await textAt(pointsTo(stated))) !== null })));
    return { file, document, pointed, found };
  };
  return {
    file, text, document, from,
    plan: isPlan(name) && then !== null ? await planWritten({ file, document, present, at: ledTo(path), pointsTo }, store) : null,
    whole: change.how !== "whole" ? null : { design: name.endsWith(".spec.md") ? await design() : null, owesItsGoal: isRuns(name) && !isRecord(name) && !name.startsWith("continuation"), isRequirements: name.endsWith(".requirements.md") },
  };
}

/** Where a path in a document's head leads: into the folder of documents by the name of one of its folders, and otherwise into the project. */
const pointedFrom = (pointer: string, main: string): string => pathIn([...KINDS, "record/"].some((one) => pointer.startsWith(one)) ? pathIn(main, ".bionic/docs") : main, pointer);

interface PlanText {
  readonly file: string;
  readonly document: WrittenDocument;
  readonly present: string | null;
  readonly at: string;
  readonly pointsTo: (pointer: string) => string;
}
async function planWritten({ file, document, present, at, pointsTo }: PlanText, store: Store): Promise<PlanWritten> {
  const run = await runOfPlan(at, store);
  // The design is read by the plan that stands: a waiver is recorded in a run, and a run begins with a plan that is written already.
  const design = present === null ? null : await designOf(documentOf(present), at, pointsTo);
  return {
    file, document, reading: readPlan(document), progress: progressOf(run),
    criteria: { plan: document, design: null },
    choices: { plan: document, design, chosen: (run?.settings ?? []).map(({ setting, value, at: when }) => ({ setting, value, by: "the principal", day: when.slice(0, "2026-01-01".length) })) },
  };
}

/** The page a plan names as its design, and where none is there the one that stands for it among the designs, in the same folder and by the same name. */
async function designOf(document: WrittenDocument, plan: string, pointsTo: PlanText["pointsTo"]): Promise<WrittenDocument | null> {
  const { header: { design } } = readHeader(document);
  const [folder, name] = [folderOf(plan), nameIn(plan).slice(0, -".plan.md".length)];
  return (design === null ? null : await documentAt(pointsTo(design))) ?? documentAt(pathIn(folderOf(folderOf(folder)), `specs/${nameIn(folder)}/${name}.spec.md`));
}

/** The run that was begun for a plan, whichever session directs it. */
async function runOfPlan(plan: string, store: Store): Promise<RunState | null> {
  const begun = await valuesOf(await idsKept(runBegun.place, store), (run) => valueAt(runBegun, { run }, store, failsOnUnread));
  const [run] = [...begun].find(([, one]) => holds(one.plan, plan)) ?? [];
  return run === undefined ? null : runOf(run, store);
}
function progressOf(run: RunState | null): Progress {
  const tasks = [...(run?.tasks ?? [])];
  const landed = tasks.flatMap(([task, state]) => (state.is === "landed" ? [{ task, at: state.landed.at }] : [])).toSorted((one, other) => byBytes(one.at, other.at)).map(({ task }) => task);
  const among = (...states: readonly (typeof tasks)[number][1]["is"][]): Progress["begun"] => tasks.filter(([, { is }]) => states.includes(is)).map(([task]) => task);
  return { begun: among("working", "ready", "returned"), landed, dropped: among("dropped") };
}

// ---- what is recorded

/** Before the write, so that a plan whose report is lost is the session's all the same. Where it cannot be recorded the plan is not written. */
async function recordPlan(plan: string, { session, toolCall }: ReportedWrite, working: Working): Promise<void> {
  const kept = await byThisCore(working, (by) => addEntry(sessionRecord, { session }, { ...by, session, call: toolCall, override: null, entry: { kind: "session-plan-set", plan: pathIn("/", plan), run: null } }));
  if (kept.gave !== "done") throw new Error(`the session's plan was not recorded: ${kept.gave === "failed" ? kept.why : kept.gave}`);
}
