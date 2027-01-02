// What the event before a file write does: it gathers what the disk and the store say of the write, asks the rules on it in their order,
// and records a new plan as the session's before the write goes on. Of two rules that refuse, the first is the one that is told.
import type { FileWriteCall } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import type { AgentId, SessionId, ToolCallId } from "../../core/ids.ts";
import { type Digest, digestOfValue } from "../../core/text/digest.ts";
import { folderOf, nameIn, pathIn } from "../../core/text/paths.ts";
import { entryOfAgent } from "../../domain/agents/entries.ts";
import { roleOf } from "../../domain/agents/roles.ts";
import { noWriteByReadOnlyAgent, noWriteWithAgentsNotToldApart, noWriteWithoutRecordedStart } from "../../domain/agents/rules.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { ActiveSession } from "../../domain/agents/types.ts";
import { noWriteInAnothersWorktree } from "../../domain/agents/worktrees.ts";
import type { Question, Refusal } from "../../domain/declared.ts";
import { noMisstatedAskedCommandWritten, settingsChangeAsked, settingsChangeIsNoAgents } from "../../domain/permissions/action-rules.ts";
import { noWriteIntoMemoryStore, noWriteIntoProtectedStore } from "../../domain/permissions/places.ts";
import {
  decisionRecordsAreThere, designIsStated, documentOpensOnItsGoal, documentStandsInItsFolder, planIsWrittenInTheMainCheckout, requirementsStandUnderThemes,
} from "../../domain/plan/document-rules.ts";
import { notKept } from "../../formats/change.ts";
import type { WrittenDocument } from "../../formats/documents/written-document.ts";
import { readEnvironment } from "../../system/environment.ts";
import { readAnyText } from "../../system/files.ts";
import { askGit, COMMANDS } from "../../system/git.ts";
import { holds, namedFrom, resolved, standing } from "../../system/paths.ts";
import { whereLies } from "../../system/protected.ts";
import { deadlineIn } from "../../system/signals.ts";
import type { Store } from "../../system/store.ts";
import type { Working } from "../apply.ts";
import { askedBy, memoryWritten, namedPath, ownerOf, type Place, placeOf } from "../asked.ts";
import { checkoutOf, known, projectOf, worktreeOf } from "../checkout.ts";
import { documentAt, documentOf, documentsOf, type DocumentWritten, listsOnPlan, onItsHead, onItsSettings, planWritten, type PlanWritten, pointedFrom, RUN_FOLDERS } from "../plan-written.ts";
import { addToSession, sessionOf } from "../sessions.ts";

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
/** A document of a run as the write would leave it. */
interface Judged extends DocumentWritten {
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
const FROM = [planIsWrittenInTheMainCheckout] as const;
const DESIGN = [designIsStated, decisionRecordsAreThere] as const;
const GOAL = [documentOpensOnItsGoal] as const;
const THEMES = [requirementsStandUnderThemes] as const;

type Asked = () => readonly Refusal[];
/** Each list is asked only where none before it refused, and a refusal takes the place of a question. */
function answerTo({ store, active }: Found): Answer {
  const settings = active?.settings == null ? [] : consult(SETTINGS, active.settings, [], "at-first-refusal");
  const lists: readonly Asked[] = [
    ...(active === null ? [] : listsOnPlaces(active)), () => settings.filter((one) => one.says === "refuse"), () => consult(STORE, store, [], "at-first-refusal"),
    ...(active?.place == null ? [] : [active.place].map((place) => () => consult(PLACE, place, [], "at-first-refusal"))), ...(active?.document == null ? [] : listsOnDocument(active.document)),
  ];
  for (const asked of lists) {
    const refusals = asked();
    if (refusals.length > 0) return { refusals, questions: [] };
  }
  return { refusals: [], questions: settings.filter((one) => one.says === "ask") };
}
const listsOnPlaces = ({ who, memory }: NonNullable<Found["active"]>): readonly Asked[] => [() => consult(WHO, who, [], "at-first-refusal"), ...memory.map((one) => () => consult(MEMORY, one, [], "at-first-refusal"))];
const listsOnDocument = (judged: Judged): readonly Asked[] => {
  const { from, plan, whole } = judged;
  return [
    () => onItsHead(judged, "at-first-refusal"),
    ...(from === null ? [] : [() => consult(FROM, from, [], "at-first-refusal"), () => onItsSettings(judged, "at-first-refusal")]),
    ...(plan === null ? [] : listsOnPlan(plan, "at-first-refusal")),
    ...(whole?.design == null ? [] : [whole.design].map((design) => () => consult(DESIGN, design, [], "at-first-refusal"))),
    ...(whole?.owesItsGoal === true ? [() => consult(GOAL, judged, [], "at-first-refusal")] : []),
    ...(whole?.isRequirements === true ? [() => consult(THEMES, judged, [], "at-first-refusal")] : []),
  ];
};

// ---- what the disk and the store say

async function gathered(write: ReportedWrite, store: Store): Promise<Found> {
  const session = await sessionOf(write.session, store);
  const environment = readEnvironment();
  const project = projectOf(environment);
  if (!project.ok) throw new Error(`the project is not known: ${project.error.name}`);
  const named = namedPath(write.fileWrite.path, { folder: write.folder, home: environment.home });
  const ofStore: Found["store"] = { touched: [{ access: "write", path: named, lies: whereLies({ access: "write", path: named }, project.value).lies }], store: store.protected.path };
  if (!isActive(session)) return { store: ofStore, active: null };

  const at = placeOf(named, checkoutOf(project.value));
  const [who, settings, document] = await Promise.all([whoWrites(write, at, session, store), settingsWritten(write, at), documentWritten(write, at, store)]);
  return { store: ofStore, active: { who, memory: memoryWritten([at], project.value.claudeHome), settings, place: null, document: null, newPlan: null, ...document } };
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
// ---- what the principal is asked about

async function settingsWritten({ agent, fileWrite: { change } }: ReportedWrite, { spots, checkout: { main } }: Place): Promise<NonNullable<Found["active"]>["settings"]> {
  const file = known(resolved(pathIn(main, ".bionic/config.yaml")));
  if (!spots.some((spot) => holds(file, spot))) return null;
  const text = known(await readAnyText(file)) ?? "";
  const then = changed(change, text);
  if (then === null) return null;
  const [before, after] = [askedBy(text), askedBy(then)];
  const isAgent = agent !== null;
  // Nothing says yet whether the principal confirmed that the question is off, so it stands. What an agent changes is the file's own word.
  const holdsNow = { ...before, asks: isAgent ? before.asks : true };
  return saidBy(holdsNow) === saidBy(after) ? null : { before: holdsNow, after, faults: after.faults, isAgent, prompt: before.asks ? "on" : "off-unconfirmed" };
}
const saidBy = ({ asks, commands, faults }: ReturnType<typeof askedBy>): Digest => digestOfValue({ asks, commands: commands.map((one) => ({ ...one })), faults: faults.map((one) => ({ ...one })) });
// ---- the documents of a run

const isRuns = (name: string): boolean => [".plan.md", ".spec.md", ".requirements.md"].some((ending) => name.endsWith(ending)) || /^(?:continuation|adr-).*\.md$/s.test(name);
const isPlan = (name: string): boolean => name.endsWith(".plan.md");
const isRecord = (name: string): boolean => name.startsWith("adr-");

type Written = Pick<NonNullable<Found["active"]>, "place" | "document" | "newPlan">;
/**
 * Empty for a file that is no document of a run and lies in no other copy of bionic's folder. The name a file has in its folder counts
 * first, also where a link stands under it, and then the file that link leads to, or the one the disk has under another case of the name.
 */
async function documentWritten(write: ReportedWrite, at: Place, store: Store): Promise<Written | null> {
  const { path, spots: [real] } = at;
  for (const spot of new Set([pathIn(known(resolved(folderOf(path))), nameIn(path)), real])) {
    const found = await documentIn(namedFrom("/", spot, [".bionic"]) ?? spot, write, at, store);
    if (found !== null && (found.document !== null || found.place?.stands !== "there")) return found;
  }
  return null;
}
async function documentIn(spot: string, write: ReportedWrite, at: Place, store: Store): Promise<Written | null> {
  const { path, checkout: { main }, worktree } = at;
  const { path: file, change } = write.fileWrite;
  const folder = documentsOf({ main });
  const [place, name, docs] = [folderOf(spot), nameIn(spot), known(resolved(folder))];
  if (worktree === null && !isOfProject(place, main)) return null;

  const [kind = "", ...below] = namedFrom(docs, spot, RUN_FOLDERS)?.slice(docs.length + 1).split("/") ?? [];
  const isUnder = kind !== "";
  if (isUnder && !(RUN_FOLDERS.includes(`${kind}/`) && isRuns(name))) return null;

  const present = known(await readAnyText(path));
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
  const from = isPlan(name) ? { file, byAgent: agent !== null || agentType !== null, worktree: worktreeOf(known(resolved(folder)), checkout), main } : null;
  const pointsTo = (pointer: string): string => pointedFrom(pointer, checkout);
  const design = async (): Promise<NonNullable<Judged["whole"]>["design"]> => {
    const { design: pointer, adrs } = document.head.values;
    const at = pointer === null ? null : pointsTo(pointer);
    const pointed = at === null ? null : { file: at, document: await documentAt(at) };
    const found = await Promise.all((adrs ?? []).map(async (stated) => ({ stated, file: pointsTo(stated), isThere: known(await readAnyText(pointsTo(stated))) !== null })));
    return { file, document, pointed, found };
  };
  return {
    file, text, document, from,
    plan: isPlan(name) && then !== null ? await planWritten({ file, document, present, at: known(resolved(path)), pointsTo }, store) : null,
    whole: change.how !== "whole" ? null : { design: name.endsWith(".spec.md") ? await design() : null, owesItsGoal: isRuns(name) && !isRecord(name) && !name.startsWith("continuation"), isRequirements: name.endsWith(".requirements.md") },
  };
}

// ---- what is recorded

/** Before the write, so that a plan whose report is lost is the session's all the same. Where it cannot be recorded the plan is not written. */
async function recordPlan(plan: string, { session, toolCall }: ReportedWrite, working: Working): Promise<void> {
  const fault = notKept(await addToSession(session, { kind: "session-plan-set", plan: pathIn("/", plan), run: null }, working, toolCall));
  if (fault !== null) throw new Error(`the session's plan was not recorded: ${fault}`);
}
