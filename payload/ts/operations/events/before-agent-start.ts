// What the event before an agent's start does: it gathers what the brief, the plan, the disk, git and the store say of the start, asks the
// rules in their order, and where none refuses asks for the machine's room and makes the agent's entry. Every rule is asked, so that one
// answer says all that is to be mended. A message sets an agent to work that is on the list already, so of it only the room is asked.
// What the answer rests on and cannot be read refuses the start, and the message.
import type { AgentStartCall, RawText } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import { type AgentId, type Id, parseId, type SessionId, type TaskId, type ToolCallId, type WorktreeId } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
import { type Digest, digestOf } from "../../core/text/digest.ts";
import { folderOf, isUnder, isWithin, nameIn, pathIn } from "../../core/text/paths.ts";
import type { Timestamp } from "../../core/time.ts";
import { coresForAWritingAgent, noWritingAgentWithoutRoom, roomOfTheMachine } from "../../domain/admission/load-rules.ts";
import { messageTakesASlot } from "../../domain/admission/slot-rules.ts";
import { timesOfCommands, writersAtWork } from "../../domain/admission/slots.ts";
import { noMoreWritingAgentsThanAllowed, noStartUnderAHalt, writingAgentsAllowed } from "../../domain/admission/start-rules.ts";
import type { SlotRequest } from "../../domain/admission/types.ts";
import { placesTaken, takesAPlace } from "../../domain/admission/who-starts.ts";
import { briefNamedIn, readBrief } from "../../domain/agents/brief-reader.ts";
import {
  noPrototypeForTask, noPrototypeWithoutItsWorktree, noPrototypeWriteWhereItShips, noStartForUnknownTask, noStartUnderNameOfAnotherTask, noStartUnderNameOfSeveralTasks, noStartWhereNothingCanBeWritten,
  noStartWithArtifactOutside, noStartWithBriefOfAnother, noStartWithChangedBrief, noStartWithFilesNotUnderstood, noStartWithoutArtifact, noStartWithoutDuration, noStartWithoutItsBrief,
  noStartWithoutSearchForReuse, taskOfStart,
} from "../../domain/agents/briefs.ts";
import { agentName, agentOfMessage, agentsHeld, beforeTheStart, entryOfAgent, isOpen } from "../../domain/agents/entries.ts";
import { isAnInstruction } from "../../domain/agents/instructions.ts";
import { isReadOnly } from "../../domain/agents/roles.ts";
import { agentListNotRead, noAgentStartedFromWorktree, noAgentWorkWithoutEntry, noForegroundStartOfRoleAgent, noNameInUse, noWritingAgentStartedByAgent, oneWritingAgentForTask } from "../../domain/agents/rules.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { ActiveSession, AgentEntry, Brief, JoinedAgentEntry, SessionState } from "../../domain/agents/types.ts";
import type { AddedContext, Refusal } from "../../domain/declared.ts";
import { noStartPastTheNextFullTestRun, noStartWhileAFullTestRunIsDue } from "../../domain/landing/full-test-runs.ts";
import type { Plan, Task } from "../../domain/plan/types.ts";
import { approvalsNamedBy } from "../../domain/plan/waits.ts";
import { hasLanded, stateOfTask } from "../../domain/report/work.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { callHasAnOpenRun, runCanBeRead } from "../../domain/run/rules.ts";
import { runOfCall } from "../../domain/run/session.ts";
import type { RunState } from "../../domain/run/types.ts";
import { approvalIn, latestApproval, PLAN } from "../../domain/steps/approvals.ts";
import { taskHasTheApprovalsItWaitsFor, writingAgentStartsOnAnApprovedPlan } from "../../domain/steps/condition-rules.ts";
import { addEntry, type ChangeResult, notKept, writeDocument } from "../../formats/change.ts";
import { renderedDocument } from "../../formats/documents/rendered-document.ts";
import { pathOf, read } from "../../formats/format.ts";
import { runRecord } from "../../formats/records/run-record.ts";
import { worktreeOwner } from "../../formats/records/worktree-owner.ts";
import type { DeclaredMessage } from "../../messages/message.ts";
import { type Environment, readEnvironment } from "../../system/environment.ts";
import { readAnyText, readBytes } from "../../system/files.ts";
import { COMMANDS } from "../../system/git.ts";
import { holds, resolved } from "../../system/paths.ts";
import type { Store } from "../../system/store.ts";
import { admissionEntries, costsMeasured, endSlots, machineNow, requestForAgent, settledEntries, type WorkAsking } from "../admission.ts";
import { apply, type Working } from "../apply.ts";
import { type InputOf, namedPath, ownerOf } from "../asked.ts";
import { byThisCore } from "../caller.ts";
import { type Checkout, checkoutOf, known, projectHere, worktreeOf } from "../checkout.ts";
import { askOrThrow } from "../git-answers.ts";
import { markShown } from "../instructions.ts";
import { failsOnUnread, recordAt, tried } from "../kept.ts";
import { giveInstruction } from "../numbered.ts";
import { pointedFrom } from "../plan-written.ts";
import { lastProbeOf, probedNow } from "../readiness.ts";
import { approvalsOf, type BranchFollowed, followedBranchOf, type RunUnderWay, runUnderWay } from "../run-read.ts";
import { openRunOfCall, runOf, runsOf } from "../runs.ts";
import { writersSetIn } from "../seen.ts";
import { addToSession, otherSessionsOf, sessionOf } from "../sessions.ts";
import { planUnderWay } from "../step-facts.ts";

export interface ReportedAgentStart {
  readonly session: SessionId;
  /** The agent that makes the call. Null for the main thread. */
  readonly agent: AgentId | null;
  /** The folder the call is made in. */
  readonly folder: string;
  readonly toolCall: ToolCallId;
  readonly start: Extract<AgentStartCall, { readonly how: "new" }>;
}
interface Answer {
  readonly refusals: readonly Refusal[];
  readonly context: readonly AddedContext[];
}
/** A start that is asked about, which may have no tool call yet. */
export type StartAsked = Omit<ReportedAgentStart, "toolCall">;

export async function beforeStart({ toolCall, ...start }: ReportedAgentStart, working: Working): Promise<Answer> {
  const { refusals, context, probe, found } = await judgeStart(start, working);
  const kept = probe === null ? null : await addToSession(start.session, probe, working);
  if (found === null) return { refusals, context };
  const unkept = kept === null ? [] : consult(KEPT, { kept }, [], "never");
  if (unkept.length > 0) return { refusals: unkept, context: [] };
  return { refusals: refusals.length > 0 ? refusals : await admitted({ ...found, toolCall }, working), context };
}

interface Judged extends Answer {
  /** The one that was made for this answer, which no record holds yet. Null where an earlier one holds. */
  readonly probe: Probe | null;
  /** What the answer rests on. Null where no rule but that of the probe was asked. */
  readonly found: Found | null;
}
/**
 * Whether a start would be refused, and by what: the one answer, for the event and for whoever asks before there is an agent. It claims
 * no slot and writes nothing. A start that it lets go on may still be refused at the event, where many ask for the same room at once.
 */
export async function judgeStart(call: StartAsked, working: Working): Promise<Judged> {
  const askedAt = working.clock.now();
  const session = await sessionOf(call.session, working.store);
  if (!isActive(session)) return { refusals: [], context: [], probe: null, found: null };
  const where = whereOf(call);
  const { probe, cannotWrite } = await probed(session, where, working);
  if (cannotWrite.length > 0) return { refusals: cannotWrite, context: [], probe, found: null };
  const found = await gathered(call, { session, where, askedAt }, working);
  return { refusals: refusalsOf(found), context: consult(TELLING, { unread: found.unread }, [], "never"), probe, found };
}

// ---- the rules, in their order

const PROBE = [noStartWhereNothingCanBeWritten] as const;
const READ = [runCanBeRead] as const;
const HALT = [noStartUnderAHalt] as const;
const APPROVED = [writingAgentStartsOnAnApprovedPlan] as const;
const BOUND = [callHasAnOpenRun] as const;
const NAMED = [noStartUnderNameOfSeveralTasks] as const;
const WAITS = [taskHasTheApprovalsItWaitsFor] as const;
const CALLED = [noWritingAgentStartedByAgent, noAgentStartedFromWorktree, noForegroundStartOfRoleAgent] as const;
const DUE = [noStartWhileAFullTestRunIsDue] as const;
const PLACES = [noStartPastTheNextFullTestRun] as const;
const ROOM = [noWritingAgentWithoutRoom] as const;
const ALLOWED = [noMoreWritingAgentsThanAllowed] as const;
const NAME = [noNameInUse] as const;
const ARTIFACT = [noStartWithArtifactOutside] as const;
const PROTOTYPE = [noPrototypeForTask, noPrototypeWithoutItsWorktree, noPrototypeWriteWhereItShips] as const;
const BRIEF = [noStartWithoutArtifact, noStartWithoutDuration, noStartWithFilesNotUnderstood] as const;
const TASK = [noStartForUnknownTask, noStartUnderNameOfAnotherTask] as const;
const WRITER = [oneWritingAgentForTask] as const;
const MADE = [noStartWithoutItsBrief, noStartWithChangedBrief, noStartWithBriefOfAnother] as const;
const REUSE = [noStartWithoutSearchForReuse] as const;
const KEPT = [noAgentWorkWithoutEntry] as const;
const TELLING = [agentListNotRead] as const;

/** What is asked only where a run, its plan or a task of it is there is null where it is not. */
interface Found extends Asked {
  readonly reading: InputOf<typeof runCanBeRead> | null;
  readonly approved: InputOf<typeof writingAgentStartsOnAnApprovedPlan> | null;
  readonly unbound: InputOf<typeof callHasAnOpenRun> | null;
  readonly waits: InputOf<typeof taskHasTheApprovalsItWaitsFor> | null;
  readonly place: InputOf<typeof noAgentStartedFromWorktree>["place"];
  readonly runs: InputOf<typeof noStartWhileAFullTestRunIsDue> | null;
  /** Null too where the start takes no place among the agents that write, and where a test run holds it. */
  readonly room: Room | null;
  readonly artifact: InputOf<typeof noStartWithArtifactOutside>;
  readonly prototype: InputOf<typeof noPrototypeWithoutItsWorktree> & InputOf<typeof noPrototypeWriteWhereItShips>;
}
function refusalsOf(found: Found): readonly Refusal[] {
  const { agent, start, brief, plan, task, made, reading, approved, unbound, waits, place, runs, room, artifact, prototype } = found;
  const named = { brief, name: start.name, plan };
  const beside = besideOthers(found, found);
  const ofBrief = consult(MADE, made, [], "never");
  return [
    ...(reading === null ? [] : consult(READ, reading, [], "never")), ...consult(HALT, { halt: found.run?.run.halt ?? null }, [], "never"),
    ...(approved === null ? [] : consult(APPROVED, approved, [], "never")), ...(unbound === null ? [] : consult(BOUND, unbound, [], "never")),
    ...consult(NAMED, named, [], "never"), ...(waits === null ? [] : consult(WAITS, waits, [], "never")), ...consult(CALLED, { agent, start, place }, [], "never"),
    ...(runs === null ? [] : consult(DUE, runs, [], "never")), ...(room === null ? [] : withoutPlace(room)), ...consult(NAME, beside, [], "never"),
    ...consult(ARTIFACT, artifact, [], "never"), ...consult(PROTOTYPE, prototype, [], "never"), ...consult(BRIEF, { brief }, [], "never"),
    ...consult(TASK, named, [], "never"), ...consult(WRITER, beside, [], "never"),
    // A brief that is to be made again will say what was searched for.
    ...(ofBrief.length > 0 ? ofBrief : consult(REUSE, { task: made.task, kind: task?.kind ?? null, brief }, [], "never")),
  ];
}
/** Where a full test run is to come first, room on the machine is of no use, so only one of the two is told. */
function withoutPlace({ places, asked, allowed }: Room): readonly Refusal[] {
  const past = places === null ? [] : consult(PLACES, places, [], "never");
  return [...(past.length > 0 ? past : consult(ROOM, asked, [], "never")), ...consult(ALLOWED, { writes: true, allowed, atWork: asked.atWork }, [], "never")];
}
const besideOthers = ({ start, run, made: { task } }: Asked, { session, others }: Sessions): InputOf<typeof oneWritingAgentForTask> => ({ start, run: run?.run.run ?? null, task, session, others });

// ---- where the call is made

interface Where {
  readonly home: Environment["home"];
  readonly checkout: Checkout;
  /** The worktree the call is made in. */
  readonly worktree: string | null;
}
function whereOf({ folder }: StartAsked): Where {
  const environment = readEnvironment();
  const project = projectHere(environment);
  const checkout = checkoutOf(project);
  return { home: environment.home, checkout, worktree: worktreeOf(known(resolved(folder)), checkout) };
}
/** Where a path of the brief leads, from the project's folder. */
const ledTo = (path: string, { home, checkout: { main } }: Where): string => known(resolved(namedPath(path, { folder: main, home })));

type Probe = Awaited<ReturnType<typeof probedNow>>;
/** A probe that lets the session's agents start holds for all of them. Where there is none it is made now, and again where the last one found no place to write. */
async function probed({ session }: ActiveSession, { checkout: { main } }: Where, { store }: Working): Promise<{ readonly probe: Probe | null; readonly cannotWrite: readonly Refusal[] }> {
  const last = consult(PROBE, { probe: await lastProbeOf(session, store) }, [], "never");
  if (last.length === 0) return { probe: null, cannotWrite: last };
  const probe = await probedNow({ session, project: main }, store);
  return { probe, cannotWrite: consult(PROBE, { probe }, [], "never") };
}

// ---- what is gathered

interface Sessions {
  readonly session: SessionState;
  /** Every other of the project. */
  readonly others: readonly SessionState[];
}
interface Asked extends Omit<StartAsked, "session">, Sessions {
  readonly unread: readonly SessionId[];
  readonly run: RunUnderWay | null;
  /** Null without a run, and where its plan cannot be read. */
  readonly plan: Plan | null;
  /** The task of the plan the agent is started for. */
  readonly task: Task | null;
  readonly brief: Brief;
  /** What the agent is told, whole. */
  readonly text: string;
  /** What the call's first line names, and what the run's record holds of it. */
  readonly made: InputOf<typeof noStartWithoutItsBrief>;
  /** The worktree the agent is to work in: its task's, or the one a prototype's brief names. */
  readonly worktree: WorktreeId | null;
}
interface From {
  readonly session: ActiveSession;
  readonly where: Where;
  readonly askedAt: Timestamp;
}
async function gathered({ session: id, ...call }: StartAsked, { session, where, askedAt }: From, working: Working): Promise<Found> {
  const { agent, start } = call;
  const { store } = working;
  const unread = new Set<SessionId>();
  const others = await otherSessionsOf(id, store, (one) => unread.add(one));
  const open = await openRunOfCall(session, agent === null ? null : entryOfAgent(agent, session.agents.entries.values()), store);
  const run = open === null ? null : await runUnderWay(open, id, store);
  const { read, reading } = run === null ? { read: null, reading: null } : await planOf(run);
  const plan = read?.plan ?? null;

  const { text, named, file } = await textOf(start, where, run, store);
  const brief = readBrief(text);
  const made = { task: taskOfStart({ brief, name: start.name, plan }), name: start.name, isPrototype: brief.isPrototype, named, ...file };
  const task = taskIn(plan, made.task);
  const { worktree: own, ...prototype } = await prototypeOf(brief, where, store);
  const state = task === null || run === null ? null : stateOfTask(run.run, task.id);
  const asked: Asked = {
    ...call, session, others, unread: [...unread], run, plan, task, brief, text, made, worktree: own?.id ?? (state !== null && "started" in state ? state.started.worktree : null),
  };

  const writes = !isReadOnly(start.agentType);
  const approvals = run === null || plan === null ? [] : await approvalsOf(run, plan.header);
  const followed = run === null || plan === null ? null : await followedBranchOf(run, plan, agentsIn(asked));
  const runs = followed?.runs ?? null;
  const takesOne = agent === null && isInAPlace(start.agentType, task) && runs !== null && noStartWhileAFullTestRunIsDue.decide(runs) === null;
  const artifact = brief.artifact !== null && "path" in brief.artifact ? ledTo(brief.artifact.path, where) : null;
  const { main } = where.checkout;
  return {
    ...asked, runs, reading,
    approved: plan === null ? null : { agentType: start.agentType ?? "", writes, isPrototype: brief.isPrototype, plan: approvalIn(approvals, PLAN) },
    unbound: run === null && writes ? await unboundIn(session, store) : null,
    // No entry holds an approval the principal was asked for and did not give.
    waits: task === null ? null : { task: task.id, waitsFor: approvalsNamedBy(task), approvals, declined: [] },
    place: where.worktree === null ? null : { worktree: where.worktree, checkout: main },
    room: takesOne && run !== null && read !== null && followed !== null ? await roomFor({ ...asked, run, plan: read.plan }, { set: writersSetIn(read.document), followed, askedAt }, working) : null,
    artifact: { brief, leadsTo: artifact, project: main, isInProject: artifact !== null && artifact !== main && holds(main, artifact) },
    prototype: { brief, name: start.name, worktree: own, ...prototype },
  };
}
/** The plan of a run, null where there is none to go by, and what the rule on a run that cannot be read is asked of it. */
async function planOf(run: RunUnderWay): Promise<{ readonly read: Awaited<ReturnType<typeof planUnderWay>> | null; readonly reading: InputOf<typeof runCanBeRead> }> {
  const found = await tried(planUnderWay(run));
  const read = found.ok && found.value.text !== null ? found.value : null;
  return { read, reading: { run: run.run.run, record: "read", plan: !found.ok ? "not-read" : read === null ? "absent" : "read" } };
}
/** The task of this id. Null for an agent of no task, and for a task the plan does not hold. */
const taskIn = (plan: Plan | null, task: TaskId | null): Task | null => (task === null ? undefined : plan?.tasks.get(task)) ?? null;
/** Whether an agent takes a place among those that write: by its task, and where it has none by its role. */
const isInAPlace = (role: string | null, task: Task | null): boolean => (task === null ? !isReadOnly(role) : takesAPlace(task));
const agentsIn = ({ session, others }: Sessions): readonly AgentEntry[] => agentsHeld([session, ...others]).map(({ entry }) => entry);

/** The runs of the project, where the session directs none and one of them is open. It may be meant to be this session's, and a session whose own run is closed is not taken to mean it. */
async function unboundIn({ session, plan }: ActiveSession, store: Store): Promise<Found["unbound"]> {
  const { runs } = await runsOf(store);
  const of = runOfCall({ by: "session", session, last: plan?.run ?? null, runs });
  return of.found === "none" && runs.some(({ closed }) => closed === null) ? { of, runs } : null;
}

// ---- the brief

interface ReadText extends Pick<Asked, "text"> {
  readonly named: string | null;
  readonly file: Pick<Asked["made"], "made" | "found">;
}
/** The brief the call names is the whole of what the agent is told. Where it names none, its own text is, and where that one cannot be read the agent would be told nothing. */
async function textOf({ brief }: ReportedAgentStart["start"], where: Where, run: RunUnderWay | null, store: Store): Promise<ReadText> {
  const named = briefNamedIn(brief);
  if (named === null) return { text: brief.raw, named, file: { made: null, found: null } };
  const at = ledTo(named, where);
  const bytes = await readBytes(at);
  const found = bytes.ok ? bytes.value : null;
  const rendered = read(renderedDocument, { ok: true, value: found });
  const other = rendered.ok ? null : await readAnyText(at);
  const text = rendered.ok ? (rendered.value.found ? rendered.value.value.body : "") : other?.ok === true ? other.value ?? "" : "";
  const made = run === null ? null : await madeAt(at, run, store);
  return { text, named, file: { made: made === null ? null : { ...made, task: readBrief(text).task }, found: found === null ? null : digestOf(found) } };
}
/** What the run's record says of the document at a path. Null where bionic made none there for this run. */
async function madeAt(path: string, { run: { run } }: RunUnderWay, store: Store): Promise<{ readonly name: string; readonly digest: Digest } | null> {
  const document = parseId("document", nameIn(folderOf(path)));
  if (!document.ok || known(resolved(pathIn(store.state.path, pathOf(store.state, renderedDocument.place, { run, document: document.value }).names.join("/")))) !== path) return null;
  const made = entriesOfKind(await recordAt(runRecord, { run }, store, failsOnUnread), "document-rendered").findLast((one) => one.document === document.value);
  return made === undefined ? null : { name: made.document, digest: made.digest };
}

/** What stands where a prototype's brief says it writes. Of any other brief nothing is asked there. */
async function prototypeOf({ isPrototype, worktree, files }: Brief, where: Where, store: Store): Promise<{ readonly worktree: Awaited<ReturnType<typeof ownerOf>> | null; readonly files: Found["prototype"]["files"] }> {
  if (!isPrototype) return { worktree: null, files: [] };
  const { checkout } = where;
  const { main } = checkout;
  const folder = worktree === null ? null : ledTo(worktree, where);
  const places = [pointedFrom("record/", checkout), ...(folder === null ? [] : [folder])];
  const tracked = files.length === 0 ? [] : await trackedIn(main);
  return {
    worktree: folder !== null && worktreeOf(folder, checkout) === folder ? await ownerOf(folder, store) : null,
    files: files.map((path) => {
      const at = ledTo(path, where);
      return { path, isInItsPlaces: places.some((place) => place !== at && holds(place, at)), isTracked: isUnder(main, at) && tracked.some((file) => isWithin(at.slice(main.length + 1), file)) };
    }),
  };
}
/** The files of the project's last commit. */
async function trackedIn(main: string): Promise<readonly string[]> {
  const head = await askOrThrow(COMMANDS.commitAt(main, { name: "HEAD" }));
  const files = head === null ? [] : await askOrThrow(COMMANDS.filesAt(main, { commit: head }));
  if (files === null) throw new Error("git refused to say which files it tracks");
  return files;
}

// ---- the places of agents that write, and the machine's room

interface MachineRoom {
  /** The tasks that were begun, are not over and take a place among those that write. */
  readonly open: readonly TaskId[];
  readonly asked: InputOf<typeof noWritingAgentWithoutRoom>;
  readonly capacity: WorkAsking["room"];
}
interface Room extends MachineRoom {
  /** Null where no task of the plan is started. */
  readonly places: InputOf<typeof noStartPastTheNextFullTestRun> | null;
  readonly allowed: InputOf<typeof noMoreWritingAgentsThanAllowed>["allowed"];
}
type OfARun = Asked & { readonly run: RunUnderWay };
interface Limits {
  /** As the principal set it. */
  readonly set: number | null;
  readonly followed: BranchFollowed;
  readonly askedAt: Timestamp;
}
async function roomFor(asked: OfARun & { readonly plan: Plan }, { set, followed, askedAt }: Limits, working: Working): Promise<Room> {
  const { run, plan, task } = asked;
  const entries = await settledEntries(working.clock.now(), working.store);
  const room = await machineRoomFor({ run, task, agents: agentsIn(asked), entries }, { followed, askedAt }, working);
  return { ...room, places: task === null ? null : { branch: followed.followed, task: task.id, open: room.open }, allowed: writingAgentsAllowed.decide({ set, scale: plan.header.scale }) };
}
/** An agent that is to be set to work, by its task, and who else there is. */
interface ToSetToWork extends Pick<OfARun, "run" | "task"> {
  /** Every other agent, each once. */
  readonly agents: readonly AgentEntry[];
  /** Admission control's record. */
  readonly entries: Awaited<ReturnType<typeof admissionEntries>>;
}
async function machineRoomFor(one: ToSetToWork, { followed: { begunTasks }, askedAt }: Omit<Limits, "set">, working: Working): Promise<MachineRoom> {
  const { run, entries } = one;
  const open = begunTasks.filter(takesAPlace).map(({ id }) => id);
  const costs = await costsMeasured(working.store);
  const agent = { needs: coresForAWritingAgent.decide({ costs, plan: run.begun.plan }), ...timesOfCommands(entries, working.clock.now()), atWork: atWorkBeside(one, open) };
  const machine = await machineNow({ entries, costs, askedAt, isShortOfCores: (now) => noWritingAgentWithoutRoom.decide({ ...agent, machine: now })?.why === "cores" }, working);
  return { open, asked: { ...agent, machine }, capacity: roomOfTheMachine.decide(machine) };
}
/** Who takes a place in the run beside this agent. Its own task, which may be begun, takes none from it. */
const atWorkBeside = ({ run: { run }, task, agents, entries }: ToSetToWork, open: MachineRoom["open"]): readonly string[] =>
  placesTaken({ run: run.run, agents, begun: open.filter((one) => one !== task?.id), entries });

// ---- a start that no rule refuses

interface Admitting extends Found, Pick<ReportedAgentStart, "toolCall"> {}
/** Asks for the machine's room and puts the agent on the list. What is refused on the way leaves neither a slot nor an open entry. */
async function admitted(found: Admitting, working: Working): Promise<readonly Refusal[]> {
  const { session: { session }, toolCall, room } = found;
  const slot = room === null ? null : await requestForAgent({ work: { kind: "agent-start", session, call: toolCall }, cores: room.asked.needs, room: room.capacity, lone: room.asked.atWork.length === 0 }, working);
  if (slot !== null && slot.refusals.length > 0) return slot.refusals;

  const placed = await tried(placedOnTheList(found, working));
  if (placed.ok && placed.value.length === 0) return [];
  // Where this cannot be kept either, the start is refused all the same.
  await addToSession(session, { kind: "agent-entry-closed", agentCall: toolCall, how: "not-started" }, working, toolCall);
  if (slot !== null) await endSlots([{ kind: "slot-given-back", request: slot.request }], working);
  if (!placed.ok) throw new Error(placed.error);
  return placed.value;
}

async function placedOnTheList(found: Admitting, working: Working): Promise<readonly Refusal[]> {
  const { session: { session }, toolCall, start, run, task, worktree } = found;
  const brief = run === null ? null : await briefKept(found, run, working);
  const entry = { kind: "agent-started", agentCall: toolCall, name: start.name, role: start.agentType, run: run?.run.run ?? null, task: task?.id ?? null, worktree, brief: brief?.document ?? null } as const;
  const kept = brief !== null && notKept(brief.change) !== null ? brief.change : await addToSession(session, entry, working, toolCall);
  const refusals = consult(KEPT, { kept }, [], "never");
  if (refusals.length > 0) return refusals;
  const lost = await lostToAnother(found, working);
  return lost.length > 0 ? lost : consult(KEPT, { kept: await worktreeHandedOver(found, working) }, [], "never");
}

/** The document the agent's entry names. A brief that was written by hand is kept under the call's own id, for its agent is judged by it at its end. */
async function briefKept({ toolCall, text, made }: Admitting, { run: { run } }: RunUnderWay, working: Working): Promise<{ readonly document: Id<"document">; readonly change: ChangeResult }> {
  const document = parseId("document", made.made?.name ?? toolCall);
  if (!document.ok) throw new Error(`no document has the name ${made.made?.name ?? toolCall}`);
  return { document: document.value, change: made.made !== null ? { gave: "done" } : await apply(writeDocument(renderedDocument, { run, document: document.value }, { head: { document: "brief" }, body: maskCommand({ raw: text }) }), working) };
}

/** Two starts may be let in at one moment by the same list. Each has its entry by now, so the one that stands later in the record sees the other, and goes. */
async function lostToAnother(found: Admitting, { store }: Working): Promise<readonly Refusal[]> {
  const { session: { session: id }, toolCall, run, room } = found;
  const [session, others, entries] = await Promise.all([sessionOf(id, store), otherSessionsOf(id, store), admissionEntries(store)]);
  const before: Sessions = { session: beforeTheStart(toolCall, session), others };
  const beside = besideOthers(found, before);
  const atWork = room === null || run === null ? null : atWorkBeside({ run, task: found.task, agents: agentsIn(before), entries }, room.open);
  return [...consult(NAME, beside, [], "never"), ...consult(WRITER, beside, [], "never"), ...(atWork === null || room === null ? [] : consult(ALLOWED, { writes: true, allowed: room.allowed, atWork }, [], "never"))];
}

/** The worktree of a task is its agent's, and one that is started again for the task may have another name. Until it has the worktree, it may not write there. */
async function worktreeHandedOver({ session: { session }, toolCall, start: { name, agentType }, worktree }: Admitting, working: Working): Promise<ChangeResult> {
  const last = worktree === null || name === null || isReadOnly(agentType) ? undefined : (await recordAt(worktreeOwner, { worktree }, working.store, failsOnUnread)).at(-1);
  if (worktree === null || last === undefined || last.agentName === name) return { gave: "done" };
  return byThisCore(working, (by) => addEntry(worktreeOwner, { worktree }, { ...last, ...by, session, call: toolCall, override: null, agentName: name }));
}

// ---- a message to an agent

export interface ReportedMessage extends Omit<ReportedAgentStart, "folder" | "start"> {
  readonly start: Extract<AgentStartCall, { readonly how: "message" }>;
}
/**
 * A message that reaches a joined agent of the run sets it to work, though it had ended. So where the agent holds no slot, the message is
 * let in as its start was, and where its entry is closed, the message opens it. What the orchestrator writes to an agent at its task is
 * recorded as that agent's instruction too. Any other message takes nothing and is not refused.
 */
export async function beforeMessage({ session: id, agent, toolCall, start: { recipient, message, isText } }: ReportedMessage, working: Working): Promise<Answer & { readonly messages: readonly DeclaredMessage[] }> {
  const askedAt = working.clock.now();
  const session = await sessionOf(id, working.store);
  if (!isActive(session) || recipient === null) return NOTHING_SAID;
  const agents = [...session.agents.entries.values()];
  const run = await openRunOfCall(session, agent === null ? null : entryOfAgent(agent, agents), working.store);
  const entry = run === null ? null : agentOfMessage(recipient, run.run, agents);
  if (run === null || entry === null) return NOTHING_SAID;

  const { refusals, context, slot, isAtWork } = await slotForMessage({ session, run, entry, toolCall, askedAt }, working);
  if (refusals.length > 0) return { ...NOTHING_SAID, refusals, context };
  const unkept = isOpen(entry) ? [] : consult(KEPT, { kept: await addToSession(id, { kind: "agent-entry-opened-again", agentCall: entry.agentCall }, working, toolCall) }, [], "never");
  if (unkept.length > 0 && slot !== null) await endSlots([{ kind: "slot-given-back", request: slot }], working);
  if (unkept.length > 0) return { ...NOTHING_SAID, refusals: unkept, context };

  const binds = isAnInstruction({
    from: agent, isText, words: message.raw, role: entry.role, isOpen: isOpen(entry), isApproved: latestApproval(run.approvals, PLAN) !== null,
    hasLanded: hasLanded(run, entry.task),
  });
  return { refusals: [], context, messages: binds ? await instructed({ session, run, entry, toolCall, words: message, isAtWork }, working) : [] };
}
const NOTHING_SAID = { refusals: [], context: [], messages: [] } as const;

interface Reached {
  readonly session: ActiveSession;
  readonly run: RunState;
  /** The entry of the agent the message reaches. */
  readonly entry: JoinedAgentEntry;
  readonly toolCall: ToolCallId;
  readonly askedAt: Timestamp;
}
interface SlotOfMessage extends Answer {
  /** Null where it asked for none, and where it was not let in. */
  readonly slot: SlotRequest["request"] | null;
  /** Whether the agent was at work before the message, and not at the end of its turn. */
  readonly isAtWork: boolean;
}
/** Asks for a slot for the agent a message reaches, as its start would. */
async function slotForMessage({ session, run: open, entry, toolCall, askedAt }: Reached, working: Working): Promise<SlotOfMessage> {
  const { store } = working;
  const entries = await settledEntries(working.clock.now(), store);
  const none = { ...NOTHING_SAID, slot: null, isAtWork: writersAtWork(open.run, [entry], entries).length > 0 };
  const agent = messageTakesASlot.decide({ entries, recipient: entry });
  // For an agent without a task its role decides, and no plan is read.
  if (agent === null || (entry.task === null && !isInAPlace(entry.role, null))) return none;

  const run = await runUnderWay(open, session.session, store);
  const { read, reading } = await planOf(run);
  if (read === null) return { ...none, refusals: consult(READ, reading, [], "never") };
  const task = taskIn(read.plan, entry.task);
  if (!isInAPlace(entry.role, task)) return none;

  const unread = new Set<SessionId>();
  const agents = agentsIn({ session, others: await otherSessionsOf(session.session, store, (one) => unread.add(one)) });
  const followed = await followedBranchOf(run, read.plan, agents);
  const { asked, capacity } = await machineRoomFor({ run, task, agents: agents.filter(({ agentCall }) => agentCall !== entry.agentCall), entries }, { followed, askedAt }, working);
  const context = consult(TELLING, { unread: [...unread] }, [], "never");
  const full = consult(ROOM, asked, [], "never");
  if (full.length > 0) return { ...none, refusals: full, context };
  const { request, refusals } = await requestForAgent({ work: { kind: "agent-message", session: session.session, call: toolCall, agent }, cores: asked.needs, room: capacity, lone: asked.atWork.length === 0 }, working);
  return { ...none, refusals, context, slot: refusals.length > 0 ? null : request };
}

interface ToInstruct extends Omit<Reached, "askedAt"> {
  readonly words: RawText;
  readonly isAtWork: boolean;
}
/**
 * Records the message as an instruction for its agent alone. An agent at work reads a message only once its turn ends, so it is told this one
 * with its next tool call. One whose turn has ended wakes up to the message itself and is not told it again. The message goes on where it
 * cannot be recorded, for the agent is to read it all the same.
 */
async function instructed({ session: { session }, run: { run }, entry, toolCall: call, words, isAtWork }: ToInstruct, working: Working): Promise<readonly DeclaredMessage[]> {
  const { task, joined: { agent } } = entry;
  const given = await giveInstruction({ words: maskCommand(words), task, agent, direction: null, own: null }, run, { ...working, call, caller: { session, agent: null, run } });
  if (!given.ok) return [{ message: "message-not-recorded", facts: { agent: agentName(entry), fault: given.error } }];
  if (isAtWork) return [];
  // Where its record cannot be read again the agent is told the message twice, which loses nothing.
  const after = await tried(runOf(run, working.store));
  const instructions = after.ok && after.value !== null ? after.value.instructions.filter(({ instruction }) => instruction === given.value) : [];
  await markShown({ instructions, task, agent }, { run, session, call }, working);
  return [];
}
