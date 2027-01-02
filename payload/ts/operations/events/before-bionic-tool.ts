// What the event before one of bionic's own tools does: it gathers who calls and for which run, asks the rules whether they may and
// whether the principal is asked first, and keeps all of it in one file under the call's id, from which the tool takes it.
import type { PermissionMode } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import { type AgentId, parseId, type SessionId, type ToolCallId } from "../../core/ids.ts";
import type { Result } from "../../core/result.ts";
import { pathIn } from "../../core/text/paths.ts";
import { entryOfAgent } from "../../domain/agents/entries.ts";
import { noToolWithAgentsNotToldApart } from "../../domain/agents/rules.ts";
import type { AgentEntry, SessionState } from "../../domain/agents/types.ts";
import { handoffLeadsToARun } from "../../domain/close-out/handoff.ts";
import type { Question, Refusal } from "../../domain/declared.ts";
import { directingCallAsks, noYesAtThePromptInAutoMode, toolIsForItsCaller } from "../../domain/permissions/callers.ts";
import type { CalledTool, Caller } from "../../domain/permissions/types.ts";
import { callHasAnOpenRun, movingARunAsks, namedRunIsOfTheProject, type ReadingOfRun, runCanBeRead, runOfACall, runOfAReading } from "../../domain/run/rules.ts";
import type { RunOfCall, RunState } from "../../domain/run/types.ts";
import { runBegun } from "../../formats/claims/run-begun.ts";
import type { DeclaredMessage } from "../../messages/message.ts";
import { resolved } from "../../system/paths.ts";
import type { Store } from "../../system/store.ts";
import type { Working } from "../apply.ts";
import { keepCaller } from "../caller.ts";
import { known } from "../checkout.ts";
import { handedPage } from "../handoffs.ts";
import { idsKept, tried } from "../kept.ts";
import { runOfPlan, type RunsOfProject, runsOf } from "../runs.ts";
import { sessionOf } from "../sessions.ts";

interface BeforeTool {
  readonly session: SessionId;
  /** Null for the main thread of the session. */
  readonly agent: AgentId | null;
  readonly agentType: string | null;
  /** The folder the call is made in, from which a plan may be named. */
  readonly folder: string;
  readonly toolCall: ToolCallId;
  readonly permission: PermissionMode;
  readonly bionicTool: CalledTool;
}
interface Answered {
  readonly refusals: readonly Refusal[];
  readonly questions: readonly Question[];
  readonly messages: readonly DeclaredMessage[];
}

export async function beforeTool(call: BeforeTool, working: Working): Promise<Answered> {
  const { session, agent, agentType, toolCall, permission, bionicTool: called } = call;
  const who = await gathered(call, working.store);
  const turnedAway = turnedAwayBy(called, who);
  const about = called.onlyReads ? await readingOf(called, who, working.store) : { run: who.own, refusals: [] };
  const takenUp = turnedAway.length > 0 ? { run: null, refusals: [] } : await takenUpBy(call, working.store);
  const mayNot = [...turnedAway, ...about.refusals, ...takenUp.refusals];
  const refusals = mayNot.length > 0 ? mayNot : consult([noYesAtThePromptInAutoMode] as const, { called, permission }, [], "never");
  const questions = [...consult([directingCallAsks] as const, { called }, [], "never"), ...questionsOfMoving(session, takenUp)];

  const notKept = await keepCaller(toolCall, {
    session, agent: agent === null ? null : { id: agent, type: agentType ?? "" }, run: about.run.found === "one" ? about.run.run : null,
    tool: called.tool, refusals, questions,
  }, working);
  return { refusals: [...refusals, ...notKept], questions, messages: turnedAway.length > 0 || called.mayCall === "main-thread" ? notReadOf(called, who) : [] };
}

/** What is known of the one who calls. */
interface Who extends Pick<BeforeTool, "session" | "agent"> {
  /** Or why it could not be read. Nobody can then say who calls. */
  readonly state: Result<SessionState, string>;
  /** Null for the main thread, and for an agent that is on no list. */
  readonly entry: AgentEntry | null;
  readonly project: RunsOfProject;
  /** The run its call belongs to. */
  readonly own: RunOfCall;
}
async function gathered({ session, agent }: BeforeTool, store: Store): Promise<Who> {
  const [state, project] = await Promise.all([tried(sessionOf(session, store)), runsOf(store)]);
  if (!state.ok) return { session, agent, state, entry: null, project, own: { found: "none" } };
  const { agents, plan } = state.value;
  const entry = agent === null ? null : entryOfAgent(agent, agents.entries.values());
  const own = runOfACall.decide(entry === null ? { by: "session", session, last: plan?.run ?? null, runs: project.runs } : { by: "agent", entryRun: entry.run });
  return { session, agent, state, entry, project, own };
}
function callerOf({ session, agent, state, entry, own }: Who): Caller | null {
  if (!state.ok) return null;
  if (agent !== null) return { is: "agent", session, agent, entry };
  return own.found === "one" ? { is: "orchestrator", session, run: own.run } : { is: "another-session", session };
}

/** Why this tool is not carried out for this caller. */
function turnedAwayBy({ tool, mayCall, arguments: given }: CalledTool, who: Who): readonly Refusal[] {
  const input = { tool, mayCall, caller: callerOf(who), about: { agent: textOf(given["agent"]), task: textOf(given["task"]) } };
  if (!who.state.ok) return consult([toolIsForItsCaller] as const, input, [], "never");
  const isMainThread = who.agent === null;
  // The records name this session for several runs. It is then no other session, and is taken for the orchestrator of none.
  if (isMainThread && who.own.found === "several" && mayCall !== "anyone" && mayCall !== "main-thread") {
    return consult([callHasAnOpenRun] as const, { of: who.own, runs: who.project.runs }, [], "never");
  }
  const guarded = isMainThread && mayCall !== "anyone" && mayCall !== "orchestrator-or-any-agent";
  return consult([noToolWithAgentsNotToldApart, toolIsForItsCaller] as const, { ...input, agents: who.state.value.agents, guarded }, [], "at-first-refusal");
}
/** What could not be read, where that may be why the caller was turned away, or where a run is to be taken up and it may be that one. */
function notReadOf({ tool, mayCall }: CalledTool, { state, own, project: { unread } }: Who): readonly DeclaredMessage[] {
  if (!state.ok) return [{ message: "caller-not-told", facts: { tool, why: state.error } }];
  return (own.found === "none" || mayCall === "main-thread") && unread.length > 0 ? [{ message: "runs-not-read", facts: { runs: unread } }] : [];
}

interface Reading {
  readonly run: RunOfCall;
  readonly refusals: readonly Refusal[];
}
/** The run a tool that only reads is about. A run it was given is one of the project also where it cannot be read, which is for the tool to say. */
async function readingOf({ arguments: given }: CalledTool, { own, project: { runs } }: Who, store: Store): Promise<Reading> {
  const open = runs.filter(({ closed }) => closed === null).map(({ run }) => run);
  const named = textOf(given["run"]);
  if (named === null) return { run: runOfAReading.decide({ named, own, open }), refusals: [] };
  const id = parseId("run", named);
  const kept = await tried(idsKept(runBegun.place, store));
  const isOfProject = id.ok && (!kept.ok || kept.value.includes(id.value));
  return {
    run: runOfAReading.decide({ named: id.ok && isOfProject ? id.value : null, own, open }),
    refusals: consult([namedRunIsOfTheProject] as const, { named, isOfProject, open }, [], "never"),
  };
}

interface TakenUp {
  /** Null where there is none yet, and where one is refused. */
  readonly run: RunState | null;
  readonly refusals: readonly Refusal[];
}
/**
 * The run that the session is to take up by this call: the one of the plan, or of the handoff page, that it was given. A call that does
 * not direct takes none up, one whose arguments cannot be read among them.
 */
async function takenUpBy({ folder, bionicTool: { directs, arguments: given } }: BeforeTool, store: Store): Promise<TakenUp> {
  const [plan, handoff] = directs ? [textOf(given["plan"]), textOf(given["handoff"])] : [null, null];
  if (handoff !== null) {
    const handed = await handedPage(pathIn(folder, handoff), store);
    return "unread" in handed ? notTakenUp(handed.unread) : { run: handed.run, refusals: consult([handoffLeadsToARun] as const, handed.page, [], "never") };
  }
  if (plan === null) return { run: null, refusals: [] };
  const found = await runOfPlan(known(resolved(pathIn(folder, plan))), store);
  return found.is === "not-read" ? notTakenUp(found.reading) : { run: found.is === "read" ? found.run : null, refusals: [] };
}
/** The principal is not asked about a run that cannot be read: the question could not say which session it is taken from. */
const notTakenUp = (reading: ReadingOfRun): TakenUp => ({ run: null, refusals: consult([runCanBeRead] as const, reading, [], "never") });
/** To take up an open run that another session directs is to move it, and whoever is asked for that is told which session it is taken from. */
const questionsOfMoving = (session: SessionId, { run }: TakenUp): readonly Question[] =>
  (run === null || run.closed !== null ? [] : consult([movingARunAsks] as const, { session, run }, [], "never"));

const textOf = (given: unknown): string | null => (typeof given === "string" ? given : null);
