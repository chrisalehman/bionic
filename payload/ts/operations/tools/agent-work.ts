// What the tools on an agent's start and its work do: whether an agent can be started, the agents earlier sessions left and their takeover,
// more time and more files for an agent, the rulings for one, and whether an agent delivered what its brief asks.
import { consult } from "../../core/consult.ts";
import { parseId, type RunName, type SessionId, type TaskId } from "../../core/ids.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { digestOfValue } from "../../core/text/digest.ts";
import { parseSpan } from "../../core/text/span.ts";
import { secondsIn } from "../../core/time.ts";
import { filesIn } from "../../domain/agents/brief-reader.ts";
import { noAddedFilesNotUnderstood, noStartWhereNothingCanBeWritten } from "../../domain/agents/briefs.ts";
import { agentName, agentsHeld, filesAdded, type HeldAgent, isOpen } from "../../domain/agents/entries.ts";
import { binds } from "../../domain/agents/instructions.ts";
import { noChangeToUnlistedAgent, noFilesAlreadyHeld, noFilesForClosedEntry, noFilesForTaskNotStarted, noRulingForAgentNotReached, noWorkInInactiveSession, openAgentsTakenOver } from "../../domain/agents/rules.ts";
import type { AgentEntry } from "../../domain/agents/types.ts";
import { readPlan, soundOf } from "../../domain/plan/reader.ts";
import { stateOfTask } from "../../domain/report/work.ts";
import { callHasAnOpenRun, type ReadingOfRun, runCanBeRead, runOfACall } from "../../domain/run/rules.ts";
import type { RunState } from "../../domain/run/types.ts";
import { isAtWork } from "../../domain/steps/asked.ts";
import type { AskForOpinion } from "../../domain/steps/opinions.ts";
import { notKept } from "../../formats/change.ts";
import type { Found } from "../../messages/tell/agent-work.ts";
import { agentNamed, type AgentsOfRun, agentsHeldBy, agentsOfRun, type AllSessions, allSessions, notReadTold } from "../agents-named.ts";
import { type BeforeAsking, type Called, type CallToCome, did, not, openedIn, type ToolAnswer } from "../caller.ts";
import { checkoutOf, projectHere } from "../checkout.ts";
import { giveInstruction } from "../numbered.ts";
import { secondOpinionOn } from "../opinions.ts";
import { isRefusal } from "../overrides.ts";
import { probedNow } from "../readiness.ts";
import { type OpenRun, openRunOf, runAskedAbout, runNamed, runOf, runsOf, toldOfUnread } from "../runs.ts";
import { briefOf, deliveryNow } from "../seen.ts";
import { addToSession } from "../sessions.ts";

type Says = ToolAnswer["says"];

/** What `notReadTold` says, of an agent that was looked for on this session's list: one of them may have it, whether it is on the list or not. */
const doubtOf = (entry: AgentEntry | null, sessions: ReadonlySet<SessionId>): Says =>
  entry === null || sessions.size === 0 ? notReadTold(sessions) : [{ message: "agent-perhaps-taken-over", facts: { agent: agentName(entry), sessions: [...sessions] } }];

// ---- whether an agent can be started

const START_RULES = [noStartWhereNothingCanBeWritten] as const;
const found = <T extends string | number>(value: T | null): Found<T> => value ?? "not known";
/** What was found is recorded also where no agent can be started on it, for it takes the place of what was found before. */
export async function checkReadiness(isDryRun: boolean, called: Called): Promise<ToolAnswer> {
  const { call, caller: { session }, ...working } = called;
  const probe = await probedNow({ session, project: checkoutOf(projectHere()).main }, working.store);
  const fault = isDryRun ? null : notKept(await addToSession(session, probe, working, call));
  const refusals = consult(START_RULES, { probe }, openedIn(START_RULES, called), "never");
  const notRecorded: Says = fault === null ? [] : [{ message: "readiness-not-recorded", facts: { fault } }];
  if (refusals.length > 0 || fault !== null) return not(...refusals, ...notRecorded);
  const { branch, commit, uncommitted, otherSessions, cores, memoryKb, freeDiskKb } = probe;
  return did({ message: "readiness-seen", facts: {
    isRecorded: !isDryRun, branch: found(branch), commit: found(commit), uncommitted: found(uncommitted), otherSessions: found(otherSessions), cores: found(cores), memoryKb: found(memoryKb), freeDiskKb: found(freeDiskKb),
  } });
}

// ---- the agents earlier sessions left

interface ByOthers extends AllSessions {
  /** The run this session directs. Null where it directs none. */
  readonly run: RunState | null;
}
/** What is taken over and what is left. Where the task of a reader that has ended is still at work, nobody has registered its reading. */
export function takenOver({ run, ...sessions }: ByOthers): ReturnType<typeof openAgentsTakenOver.decide> {
  const waitsForIt = ({ run: of, task }: AgentEntry): boolean => run !== null && of === run.run && task !== null && isAtWork(stateOfTask(run, task).is);
  const unregistered = new Set(agentsHeld([sessions.session, ...sessions.others]).flatMap(({ entry }) => (waitsForIt(entry) ? [entry.agentCall] : [])));
  return openAgentsTakenOver.decide({ ...sessions, run: run?.run ?? null, unregistered });
}

const ADOPTION_RULES = [noWorkInInactiveSession] as const;
/** Asked only where the records name the session for several runs. */
const ONE_RUN = [callHasAnOpenRun] as const;

interface Adoption {
  readonly isDryRun: boolean;
  readonly why: string | null;
}
export async function adopt({ isDryRun, why }: Adoption, called: Called): Promise<ToolAnswer> {
  const { call, caller: { session: id }, ...working } = called;
  const [{ session, others, notRead }, { runs, unread }] = await Promise.all([allSessions(id, called.store), runsOf(called.store)]);
  const refusals = consult(ADOPTION_RULES, { session }, openedIn(ADOPTION_RULES, called), "never");
  if (refusals.length > 0) return not(...refusals);

  // A session with no run takes the agents of every run, so that it has none must be known.
  const of = runOfACall.decide({ by: "session", session: id, last: session.plan?.run ?? null, runs });
  if (of.found === "several") return not(...consult(ONE_RUN, { of, runs }, openedIn(ONE_RUN, called), "never"));
  if (of.found === "none" && unread.length > 0) return not(...toldOfUnread(unread));
  const { take, leave } = takenOver({ session, others, notRead, run: of.found === "one" ? await runOf(of.run, called.store) : null });

  const taken: HeldAgent[] = [];
  const faults: Says[number][] = [];
  for (const one of take) {
    const fault = isDryRun ? null : notKept(await addToSession(id, { kind: "agent-adopted", agentCall: one.entry.agentCall, from: one.holder, reason: why }, working, call));
    if (fault === null) taken.push(one);
    else faults.push({ message: "agent-not-taken-over", facts: { agent: agentName(one.entry), from: one.holder, fault } });
  }
  // Another session may have taken one in the same moment, and only the records say which of the two has it.
  const after = isDryRun ? null : await allSessions(id, called.store);
  const holders = new Map(after === null ? [] : agentsHeld([after.session, ...after.others]).map(({ entry, holder }) => [entry.agentCall, holder]));
  const main = checkoutOf(projectHere()).main;
  const told = await Promise.all(taken.map((one) => takeoverTold(one, holders.get(one.entry.agentCall) ?? id, { isDryRun, session: id, main, called })));
  const says: Says = [
    ...told.flat(), ...faults,
    ...leave.map(({ entry, holder, because }) => ({ message: "agent-left-to-others", facts: { agent: agentName(entry), role: entry.role ?? "", from: holder, because, run: entry.run ?? "" } }) as const),
  ];
  return { did: faults.length === 0, says: [...(says.length === 0 ? [{ message: "nothing-to-take-over", facts: {} } as const] : says), ...notReadTold(notRead)] };
}
interface InAdoption {
  readonly isDryRun: boolean;
  readonly session: SessionId;
  readonly main: string;
  readonly called: Called;
}
async function takeoverTold({ entry, holder: from }: HeldAgent, by: SessionId, { isDryRun, session, main, called }: InAdoption): Promise<Says> {
  const [agent, { role, task, name, joined }] = [agentName(entry), entry];
  if (by !== session) return [{ message: "agent-taken-by-another", facts: { agent, by } }];
  if (joined === null) throw new Error(`${agent} was taken over though its id is not known`);
  return [{ message: "agent-taken-over", facts: { isDryRun, agent, role: role ?? "", task: task ?? "", from, id: joined.agent, address: name ?? joined.agent } }, await deliveryTold(entry, main, called)];
}

// ---- what an agent delivered

/** What is said of an agent's delivery, as the disk has it now. */
async function deliveryTold(entry: AgentEntry, project: string, { clock, store }: Pick<Called, "clock" | "store">): Promise<Says[number]> {
  const { state, task } = entry;
  const of = { agent: agentName(entry), task: task ?? "", ...("at" in state ? { closed: state.is, closedAt: state.at } : { closed: "", closedAt: "" }) };
  const brief = await briefOf(entry, store);
  if (brief === null) {
    const lastSign = "at" in state ? state.at : entry.joined?.at ?? entry.at;
    return { message: "agent-delivery", facts: { ...of, is: entry.brief === null ? "no-brief" : "brief-not-read", artifact: "", because: "", why: "", progress: "", lastSign } };
  }
  const { delivery, lastSign } = await deliveryNow({ entry, brief, project, now: clock.now(), turnHasJustEnded: false });
  return {
    message: "agent-delivery",
    facts: {
      ...of, is: delivery.is, artifact: "artifact" in delivery ? delivery.artifact ?? "" : "", because: "because" in delivery ? delivery.because : "",
      why: "why" in delivery ? delivery.why : "", progress: brief.progress ?? "", lastSign,
    },
  };
}

interface AskedAbout extends AgentsOfRun {
  readonly run: RunState;
}
/** The agents of the run a call is about, or what is answered where nothing can be said of it. */
async function agentsAskedAbout(called: Called): Promise<AskedAbout | ToolAnswer> {
  const about = await runAskedAbout(called);
  if (!about.ok) return about.error;
  const { run } = about.value;
  return { run, ...await agentsOfRun(run.run, called.caller.session, called.store) };
}
const notOfRun = (given: string, { run: { run }, agents, notRead }: AskedAbout): ToolAnswer => not({ message: "agent-not-of-run", facts: { agent: given, run, agents: agents.map(agentName) } }, ...notReadTold(notRead));

export async function checkDelivery(given: string | null, called: Called): Promise<ToolAnswer> {
  const asked = await agentsAskedAbout(called);
  if ("says" in asked) return asked;
  const { run: { run }, agents, notRead } = asked;
  const one = given === null ? null : agentNamed(given, agents);
  if (given !== null && one === null) return notOfRun(given, asked);
  const main = checkoutOf(projectHere()).main;
  const told = await Promise.all((one === null ? agents : [one]).map((entry) => deliveryTold(entry, main, called)));
  return did(...(told.length === 0 ? [{ message: "run-without-agents", facts: { run } } as const] : told), ...notReadTold(notRead));
}

// ---- more time

const TIME_RULES = [noWorkInInactiveSession, noChangeToUnlistedAgent] as const;

interface MoreTime {
  readonly agent: string;
  readonly why: string;
  /** A span of time in words. Null where the time it had begins again. */
  readonly to: string | null;
}
export async function extend({ agent: given, why, to }: MoreTime, called: Called): Promise<ToolAnswer> {
  const { call, caller: { session: id }, ...working } = called;
  const { session, agents, notRead } = await agentsHeldBy(id, working.store);
  const entry = agentNamed(given, agents);
  const doubt = doubtOf(entry, notRead);
  const refusals = consult(TIME_RULES, { session, given, entry }, openedIn(TIME_RULES, called), "at-first-refusal");
  if (refusals.length > 0 || entry === null) return not(...refusals, ...doubt);

  const span = to === null ? null : parseSpan(to);
  if (span?.ok === false) throw new Error(`${to} was taken for a span of time and is none`);
  const minutes = span === null ? null : Math.ceil(span.value / secondsIn(0, 1, 0));
  const { agentCall } = entry;
  const [agent, wasOpened] = [agentName(entry), !isOpen(entry)];
  const notOpened = wasOpened ? notKept(await addToSession(id, { kind: "agent-entry-opened-again", agentCall }, working, call)) : null;
  if (notOpened !== null) return not({ message: "agent-not-opened", facts: { agent, fault: notOpened } });
  const fault = notKept(await addToSession(id, { kind: "agent-time-extended", agentCall, minutes, reason: why }, working, call));
  if (fault !== null) return not({ message: "agent-not-given-time", facts: { agent, wasOpened, fault } });
  return did({ message: "agent-given-time", facts: { agent, minutes: minutes ?? "", wasOpened, why } }, ...doubt);
}

// ---- more files

/** Whether the call can be judged and names paths is asked before whose they are to be, which may rest on a plan that cannot be read. */
const PATH_RULES = [noWorkInInactiveSession, noAddedFilesNotUnderstood] as const;
const FILE_RULES = [noFilesForTaskNotStarted, noChangeToUnlistedAgent, noFilesForClosedEntry, noFilesAlreadyHeld] as const;

interface MoreFiles {
  readonly agent: string;
  readonly files: readonly string[];
  readonly why: string;
}
export async function addFiles({ agent: given, files: named, why }: MoreFiles, called: Called): Promise<ToolAnswer> {
  const { call, caller: { session: id, run }, ...working } = called;
  const { store } = working;
  const { session, agents, notRead } = await agentsHeldBy(id, store);
  const entry = agentNamed(given, agents);
  const doubt = doubtOf(entry, notRead);
  const { paths, notPaths } = filesIn(named);
  const first = consult(PATH_RULES, { session, notPaths }, openedIn(PATH_RULES, called), "at-first-refusal");
  if (first.length > 0) return not(...first);

  const task = entry === null ? await taskNotStarted(given, run, agents, store) : succeeded(null);
  if (!task.ok) return not(...consult([runCanBeRead] as const, task.error, [], "never"), ...doubt);
  const brief = entry === null ? null : await briefOf(entry, store);
  const briefed = brief?.files ?? [];
  const refusals = consult(FILE_RULES, { task: task.value, given, entry, briefed, files: paths }, openedIn(FILE_RULES, called), "at-first-refusal");
  if (refusals.length > 0 || entry === null) return not(...refusals, ...doubt);

  const held = [...new Set([...briefed, ...filesAdded(entry)])];
  const added = paths.filter((file) => !held.includes(file));
  const agent = agentName(entry);
  const fault = notKept(await addToSession(id, { kind: "agent-files-added", agentCall: entry.agentCall, files: added, reason: why }, working, call));
  if (fault !== null) return not({ message: "agent-not-given-files", facts: { agent, files: added, fault } });
  return did({ message: "agent-given-files", facts: { agent, added, all: [...held, ...added], isBriefRead: entry.brief === null || brief !== null, why } }, ...doubt);
}
/** The task of the run's plan that is named, where this session holds no agent for it. It fails where the plan cannot be read, for it may be one all the same. */
async function taskNotStarted(given: string, run: RunName | null, agents: readonly AgentEntry[], store: Called["store"]): Promise<Result<TaskId | null, ReadingOfRun>> {
  const named = parseId("task", given);
  const own = run === null || !named.ok || agents.some(({ task }) => task === given) ? null : await runNamed(run, store);
  if (own === null || own.is === "none" || !named.ok) return succeeded(null);
  if (own.is === "not-read") return failed(own.reading);
  // Nobody reads the plan of a run that is closed, and it starts no agent any more.
  if (own.plan === null) return own.run.closed === null ? failed({ run: own.run.run, record: "read", plan: "absent" }) : succeeded(null);
  const reading = readPlan(own.plan);
  // A row with a fault is a task of the plan too.
  const isOfPlan = soundOf(reading).tasks.has(named.value) || (!reading.valid && reading.faults.some(({ in: at }) => at.part === "task" && at.task === given));
  return succeeded(isOfPlan ? named.value : null);
}

// ---- rulings

const RULING_RULES = [noChangeToUnlistedAgent, noRulingForAgentNotReached] as const;

interface Ruling {
  readonly agent: string;
  readonly text: string;
  readonly cause: string;
  readonly belongs: string;
  /** In minutes. */
  readonly adds: number;
  /** Why it stands over an objection. Null where that is not said. */
  readonly keep: string | null;
}
interface ToBeRuled {
  readonly entry: AgentEntry;
  /** The one the agent works for, which need not be the run its session directs. */
  readonly run: OpenRun["run"];
  readonly doubt: Says;
}
/** Whom a ruling is for and in which run, or what is answered where none can be recorded. */
async function toBeRuled(given: string, call: CallToCome): Promise<Result<ToBeRuled, ToolAnswer>> {
  const { caller, store } = call;
  const { agents, notRead } = await agentsHeldBy(caller.session, store);
  const entry = agentNamed(given, agents);
  const doubt = doubtOf(entry, notRead);
  const refusals = consult(RULING_RULES, { given, entry }, openedIn(RULING_RULES, call), "never");
  if (refusals.length > 0 || entry === null) return failed(not(...refusals, ...doubt));
  const own = await openRunOf({ store, caller: { ...caller, run: entry.run ?? caller.run } });
  return own.ok ? succeeded({ entry, run: own.value.run, doubt }) : failed(own.error);
}
/** Why a ruling under the principal's name would not be recorded, before they are asked for their yes to it. */
export async function beforeRule(given: string, call: CallToCome): Promise<BeforeAsking> {
  const judged = await toBeRuled(given, call);
  return { refusals: judged.ok ? [] : judged.error.says.filter(isRefusal), shows: [] };
}
/**
 * A ruling is an instruction. It is kept for the agent's task, so that the next agent of the task has it too, and for the one agent where it
 * has none. The orchestrator's own is put to a second opinion first. What the principal said yes to is theirs, and nobody is asked about it.
 */
export async function rule({ agent: given, text, cause, belongs, adds, keep }: Ruling, called: Called, ask: AskForOpinion): Promise<ToolAnswer> {
  const { direction } = called;
  const judged = await toBeRuled(given, called);
  if (!judged.ok) return judged.error;
  const { entry, run, doubt } = judged.value;
  const { task, joined } = entry;
  const [agent, to] = [agentName(entry), task === null ? joined?.agent ?? null : null];
  const decided = { decided: text, cause, belongs };
  const opinion = direction !== null ? null
    : await secondOpinionOn({ of: "call", documents: [digestOfValue(decided)], whole: false, keep, isKept: () => false, question: () => Promise.resolve({ of: "call", ...decided }) }, run, called, ask);
  if (opinion?.ok === false) return not({ message: "agent-not-ruled", facts: { agent, fault: opinion.error } });
  const heard = opinion?.value.says ?? [];
  if (heard.some(({ says }) => says === "refuse")) return not(...heard);

  const ruling = await giveInstruction({ words: text, task, agent: to, direction, own: direction === null ? { cause, belongs, adds, kept: keep } : null }, run.run, called);
  if (!ruling.ok) return not(...heard, { message: "agent-not-ruled", facts: { agent, fault: ruling.error } });
  return did(...heard, { message: "agent-ruled", facts: { agent, ruling: ruling.value, task: task ?? "", byPrincipal: direction !== null, isClosed: !isOpen(entry) } }, ...doubt);
}

/** Every instruction that binds the agent, with whether it was shown it. */
export async function rulingsFor(given: string, called: Called): Promise<ToolAnswer> {
  const asked = await agentsAskedAbout(called);
  if ("says" in asked) return asked;
  const { run: { run, instructions }, agents, notRead } = asked;
  const entry = agentNamed(given, agents);
  if (entry === null) return notOfRun(given, asked);
  const agent = entry.joined?.agent ?? null;
  const told = instructions.filter((one) => binds(one, { task: entry.task, agent })).map((one) => ({
    message: "ruling-of-agent", facts: {
      ruling: one.instruction, words: one.words, to: one.agent !== null ? "the-agent" : one.task !== null ? "the-task" : "every-agent",
      byPrincipal: one.direction !== null, isShown: agent !== null && one.shownTo.has(agent),
    },
  }) as const);
  return did(...(told.length === 0 ? [{ message: "no-rulings-for-agent", facts: { agent: agentName(entry), run } } as const] : told), ...notReadTold(notRead));
}
