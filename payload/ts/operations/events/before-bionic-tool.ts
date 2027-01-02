// What the event before one of bionic's own tools does: it gathers who calls and for which run, asks the rules whether they may and
// whether the principal is asked first, and keeps all of it in one file under the call's id, from which the tool takes it.
import type { PermissionMode } from "../../core/calls.ts";
import { consult } from "../../core/consult.ts";
import { type AgentId, parseId, type SessionId, type ToolCallId } from "../../core/ids.ts";
import type { Result } from "../../core/result.ts";
import { entryOfAgent } from "../../domain/agents/entries.ts";
import { noToolWithAgentsNotToldApart } from "../../domain/agents/rules.ts";
import type { AgentEntry, SessionState } from "../../domain/agents/types.ts";
import type { AddedContext, Question, Refusal } from "../../domain/declared.ts";
import { directingCallAsks, noYesAtThePromptInAutoMode, toolIsForItsCaller } from "../../domain/permissions/callers.ts";
import type { CalledTool, Caller } from "../../domain/permissions/types.ts";
import { callHasAnOpenRun, namedRunIsOfTheProject, runOfACall, runOfAReading } from "../../domain/run/rules.ts";
import { openAmong } from "../../domain/run/session.ts";
import type { RunOfCall } from "../../domain/run/types.ts";
import { runBegun } from "../../formats/claims/run-begun.ts";
import type { DeclaredMessage } from "../../messages/message.ts";
import type { Store } from "../../system/store.ts";
import type { Working } from "../apply.ts";
import { keepCaller, type ToolToCome } from "../caller.ts";
import { idsKept, tried } from "../kept.ts";
import { saidBefore } from "../overrides.ts";
import { type RunsOfProject, runsOf, toldOfUnread } from "../runs.ts";
import { sessionOf } from "../sessions.ts";
import { movingOf, NOTHING_TAKEN_UP, takenUpBy } from "../taking-up.ts";

interface BeforeTool {
  readonly session: SessionId;
  /** Null for the main thread of the session. */
  readonly agent: AgentId | null;
  readonly agentType: string | null;
  /** The folder the call is made in, from which a plan may be named. */
  readonly folder: string;
  readonly toolCall: ToolCallId;
  readonly permission: PermissionMode;
  readonly bionicTool: ToolToCome;
}
interface Answered {
  readonly refusals: readonly Refusal[];
  readonly questions: readonly Question[];
  readonly context: readonly AddedContext[];
  readonly messages: readonly DeclaredMessage[];
}
const NOTHING_SAID = { refusals: [], shows: [], context: [] } as const;

export async function beforeTool(call: BeforeTool, working: Working): Promise<Answered> {
  const { session, agent, agentType, folder, toolCall, permission, bionicTool: called } = call;
  const who = await gathered(call, working.store);
  const turnedAway = turnedAwayBy(called, who);
  const about = called.onlyReads ? await readingOf(called, who, working.store) : { run: who.own, refusals: [] };
  // A call that does not direct takes no run up, one whose arguments cannot be read among them.
  const takenUp = turnedAway.length > 0 || !called.directs
    ? NOTHING_TAKEN_UP
    : await takenUpBy({ folder, plan: textOf(called.arguments["plan"]), beginAgain: called.arguments["beginAgain"] === true, handoff: textOf(called.arguments["handoff"]) }, working.store);
  const mayNot = [...turnedAway, ...about.refusals, ...takenUp.refusals];
  const turned = mayNot.length > 0 ? mayNot : consult([noYesAtThePromptInAutoMode] as const, { called, permission }, [], "never");
  const moving = movingOf(session, takenUp.run);
  const caller = { session, agent: agent === null ? null : { id: agent, type: agentType ?? "" }, run: about.run.found === "one" ? about.run.run : null };
  // No yes is asked for what the tool would then refuse.
  const own = turned.length > 0 || !called.directs ? NOTHING_SAID : await saidBefore(called, { ...working, call: toolCall, folder, caller, opened: [] });
  const refusals = [...turned, ...own.refusals];
  const questions = [...consult([directingCallAsks] as const, { called }, [], "never"), ...moving.questions, ...own.shows];

  const notKept = await keepCaller(toolCall, { ...caller, tool: called.tool, folder, refusals, questions, moves: moving.moves }, working);
  return { refusals: [...refusals, ...notKept], questions, context: own.context, messages: turnedAway.length > 0 || called.mayCall === "main-thread" ? notReadOf(called, who) : [] };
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
  return own.found === "none" || mayCall === "main-thread" ? toldOfUnread(unread) : [];
}

interface Reading {
  readonly run: RunOfCall;
  readonly refusals: readonly Refusal[];
}
/** The run a tool that only reads is about. A run it was given is one of the project also where it cannot be read, which is for the tool to say. */
async function readingOf({ arguments: given }: CalledTool, { own, project: { runs } }: Who, store: Store): Promise<Reading> {
  const open = openAmong(runs);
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

const textOf = (given: unknown): string | null => (typeof given === "string" ? given : null);
