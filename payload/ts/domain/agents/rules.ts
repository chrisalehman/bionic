// The rules on who is working and where: sessions, agent entries, briefs, stop requests and a task's worktree.
import type { AgentStartCall } from "../../core/calls.ts";
import type { AgentId, RunName, SessionId, TaskId, ToolCallId } from "../../core/ids.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import { type ChangeResult, notKept } from "../../formats/change.ts";
import { startRules } from "./at-start.ts";
import { briefRules } from "./briefs.ts";
import { agentName, agentsHeld, filesHeld, type HeldAgent, isOpen, leftByOthers } from "./entries.ts";
import { isReadOnly, READ_ONLY_TYPES, roleOf } from "./roles.ts";
import { isActive, isMainSkill } from "./session-state.ts";
import { stopRules } from "./stops.ts";
import type { AgentEntry, AgentList, JoinedAgentEntry, Liveness, SessionState } from "./types.ts";
import { worktreeRules } from "./worktrees.ts";

// ---- a session and its activation

/** The handler of a command page asks it too. */
export const mainSkillActivates = chooses({
  name: "main-skill-activates",
  decides: "A session becomes active when bionic's main skill is used in it, by its page or by its command, and by no other page.",
  appliesTo: "skill-start",
  decide: ({ page, session }: { readonly page: string; readonly session: SessionState }): boolean => isMainSkill(page) && !isActive(session),
});

interface Activation {
  readonly page: string;
  readonly kept: ChangeResult;
}
type NotActivated = { readonly page: string; readonly why: string };
function notActivated({ page, kept }: Activation): NotActivated | null {
  const why = notKept(kept);
  return why === null ? null : { page, why };
}
export const noSkillWithoutActivation = refuses({
  name: "no-skill-without-activation",
  decides: "A skill that activates the session does not load where the activation could not be recorded.",
  appliesTo: "skill-start", override: "never", measuredAfresh: [], decide: notActivated,
});
export const noPageWithoutActivation = refuses({
  name: "no-page-without-activation",
  decides: "A command page that activates the session does not expand where the activation could not be recorded.",
  appliesTo: "command-page", override: "never", measuredAfresh: [], decide: notActivated,
});

type Folder = { readonly folder: string };
export const noActivationWithoutFolder = refuses({
  name: "no-activation-without-folder",
  decides: "A session is not activated by hand for a project folder that is not there.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ folder, found }: { readonly folder: string; readonly found: boolean }): Folder | null => (found ? null : { folder }),
});

/** A folder that is there, and the project whose store this session's events read. */
interface ForFolder {
  readonly folder: string;
  readonly project: string;
  /** Whether it lies in that project or in a worktree of it. */
  readonly isOfProject: boolean;
}
type OfAnother = { readonly folder: string; readonly project: string };
export const activationIsForThisProject = refuses({
  name: "activation-is-for-this-project",
  decides: "A session is activated by hand for the project it was started in and for no other: what another project keeps of it, no event of the session reads.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ folder, project, isOfProject }: ForFolder): OfAnother | null => (isOfProject ? null : { folder, project }),
});

type InSession = { readonly session: string };
export const noWorkInInactiveSession = refuses({
  name: "no-work-in-inactive-session",
  decides: "A tool that works on a session's plan or its agents does nothing in a session in which bionic is not active.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ session }: { readonly session: SessionState }): InSession | null => (isActive(session) ? null : { session: session.session }),
});

// ---- whose call it is

interface ByWhomever {
  readonly agents: AgentList;
  /** Whether the call is one a rule keeps from some callers: a tool for the orchestrator alone, or something that writes. */
  readonly guarded: boolean;
}
type Since = { readonly since: string };
const notToldApart = ({ agents, guarded }: ByWhomever): Since | null => (guarded && agents.startedWithoutId !== null ? { since: agents.startedWithoutId.at } : null);
export const noToolWithAgentsNotToldApart = refuses({
  name: "no-tool-with-agents-not-told-apart",
  decides: "Once an agent's start was reported without its id, no tool that is the orchestrator's alone is served until the core is started again.",
  appliesTo: "tool", override: "never", measuredAfresh: [], decide: notToldApart,
});
export const noWriteWithAgentsNotToldApart = refuses({
  name: "no-write-with-agents-not-told-apart",
  decides: "Once an agent's start was reported without its id, no file is written until the core is started again.",
  appliesTo: "file-write", override: "never", measuredAfresh: [], decide: notToldApart,
});
export const noCommandWithAgentsNotToldApart = refuses({
  name: "no-command-with-agents-not-told-apart",
  decides: "Once an agent's start was reported without its id, no shell command that writes runs until the core is started again.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [], decide: notToldApart,
});

interface FromAgent {
  /** Null for the main thread, whatever its type. */
  readonly agent: AgentId | null;
  /** As the event gives it. An entry may be missing, and this is there all the same. */
  readonly agentType: string | null;
}
interface ByAgent extends FromAgent {
  /** The entry the agent is joined to. */
  readonly entry: JoinedAgentEntry | null;
  /** Whether the call needs the agent's identity, its task or its worktree. */
  readonly needsEntry: boolean;
}
type OfAgent = { readonly agent: string };
const unrecorded = ({ agent, entry, needsEntry }: ByAgent): OfAgent | null => (needsEntry && agent !== null && entry === null ? { agent } : null);
/** An agent of no writing role is held here by nothing: it is any helper, and the rules for every agent hold it. */
function unrecordedWriter(by: ByAgent): OfAgent | null {
  return roleOf(by.agentType) === null || isReadOnly(by.agentType) ? null : unrecorded(by);
}
export const noToolWithoutRecordedStart = refuses({
  name: "no-tool-without-recorded-start",
  decides: "A tool that needs to know which agent calls it refuses an agent whose start is not recorded.",
  appliesTo: "tool", override: "never", measuredAfresh: [], decide: unrecorded,
});
export const noWriteWithoutRecordedStart = refuses({
  name: "no-write-without-recorded-start",
  decides: "An agent of a writing role writes in no worktree where its start is not recorded, for then none is known to be its own.",
  appliesTo: "file-write", override: "never", measuredAfresh: [], decide: unrecordedWriter,
});
export const noCommandWithoutRecordedStart = refuses({
  name: "no-command-without-recorded-start",
  decides: "An agent of a writing role commits nothing, and writes in no worktree by a command, where its start is not recorded.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [], decide: unrecordedWriter,
});

type OfRole = { readonly role: string };
const readOnly = ({ agent, agentType }: FromAgent): OfRole | null => (agent !== null && agentType !== null && isReadOnly(agentType) ? { role: agentType } : null);
export const noWriteByReadOnlyAgent = refuses({
  name: "no-write-by-read-only-agent",
  decides: "An agent of a read-only role writes no file, whether its start is recorded or not.",
  appliesTo: "file-write", override: "never", measuredAfresh: [], decide: readOnly,
});
export const noCommitByReadOnlyAgent = refuses({
  name: "no-commit-by-read-only-agent",
  decides: "An agent of a read-only role commits nothing in the project or in a worktree of it.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [],
  decide: ({ commits, ...by }: FromAgent & { readonly commits: boolean }): OfRole | null => (commits ? readOnly(by) : null),
});

// ---- the start of an agent. A message sets an agent to work that is on the list already, so only the last of these asks about one.

interface Start {
  readonly start: AgentStartCall;
}
type StartedByAgent = { readonly agent: string; readonly type: string; readonly mayStart: readonly string[] };
export const noWritingAgentStartedByAgent = refuses({
  name: "no-writing-agent-started-by-agent",
  decides: "An agent starts only agents that change no file; any other is the orchestrator's to start.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ agent, start }: Start & { readonly agent: AgentId | null }): StartedByAgent | null =>
    (agent === null || start.how !== "new" || isReadOnly(start.agentType) ? null : { agent, type: start.agentType ?? "", mayStart: READ_ONLY_TYPES }),
});

/** The worktree a call came from, and the checkout it was made from. */
type FromWorktree = { readonly worktree: string; readonly checkout: string };
export const noAgentStartedFromWorktree = refuses({
  name: "no-agent-started-from-worktree",
  decides: "The main thread starts no agent from inside a worktree, which belongs to the agent it was made for.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ agent, start, place }: Start & { readonly agent: AgentId | null; readonly place: FromWorktree | null }): FromWorktree | null => (agent === null && start.how === "new" ? place : null),
});

interface StartBesideOthers extends Start {
  readonly session: SessionState;
  /** Every other session of the project whose record could be read. */
  readonly others: readonly SessionState[];
}
type NameHeld = { readonly name: string; readonly state: string };
export const noNameInUse = refuses({
  name: "no-name-in-use",
  decides: "No agent is started under the name of an open agent this session holds; the name of a closed one, or of one another session took over, may be used again.",
  appliesTo: "agent-start", override: "never", measuredAfresh: ["state"],
  decide: ({ start, session, others }: StartBesideOthers): NameHeld | null => {
    if (start.how !== "new" || start.name === null) return null;
    const { name } = start;
    const inUse = agentsHeld([session, ...others]).find(({ entry, holder }) => holder === session.session && entry.name === name && isOpen(entry));
    return inUse === undefined ? null : { name, state: inUse.entry.state.is };
  },
});

interface StartForTask extends StartBesideOthers {
  /** The run and the task the agent is started for. A task is known only within its run. */
  readonly run: RunName | null;
  readonly task: TaskId | null;
}
type WritingAgentOfTask = { readonly task: string; readonly writer: string; readonly session: string; readonly ofThisSession: boolean };
export const oneWritingAgentForTask = refuses({
  name: "one-writing-agent-for-task",
  decides: "No second writing agent is started on a task while the entry of one that may write is open on it, in this session or another.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ start, run, task, session, others }: StartForTask): WritingAgentOfTask | null => {
    if (start.how !== "new" || task === null || isReadOnly(start.agentType)) return null;
    // An entry's role is the type its start gave.
    const isWriter = (entry: AgentEntry): boolean => entry.run === run && entry.task === task && isOpen(entry) && !isReadOnly(entry.role);
    const isOwn = ({ holder }: HeldAgent): boolean => holder === session.session;
    // The rule on names answers for its own name in this session.
    const isNamedAgain = (one: HeldAgent): boolean => isOwn(one) && one.entry.name !== null && one.entry.name === start.name;
    const writers = agentsHeld([session, ...others]).filter((one) => isWriter(one.entry) && !isNamedAgain(one));
    const writer = writers.find(isOwn) ?? writers[0];
    return writer === undefined ? null : { task, writer: writer.entry.name ?? "", session: writer.holder, ofThisSession: isOwn(writer) };
  },
});

type OfType = { readonly type: string };
export const noForegroundStartOfRoleAgent = refuses({
  name: "no-foreground-start-of-role-agent",
  decides: "An agent of a role of bionic's is started in the background, for only then is its id known while it works.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ start }: Start): OfType | null => (start.how === "new" && !start.background && start.agentType !== null && roleOf(start.agentType) !== null ? { type: start.agentType } : null),
});

type NotKept = { readonly why: string };
export const noAgentWorkWithoutEntry = refuses({
  name: "no-agent-work-without-entry",
  decides: "No agent is set to work, by a start or by a message, where its entry on the agent list could not be kept.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ kept }: { readonly kept: ChangeResult }): NotKept | null => {
    const why = notKept(kept);
    return why === null ? null : { why };
  },
});

type NotRead = { readonly sessions: readonly string[] };
/** A known fault: a session whose agents nobody can read may well have a writer on the task. */
export const agentListNotRead = tells({
  name: "agent-list-not-read",
  decides: "A session whose agent list cannot be read is counted as one with no open agent, and the start of an agent says so.",
  appliesTo: "agent-start",
  decide: ({ unread }: { readonly unread: readonly SessionId[] }): NotRead | null => (unread.length === 0 ? null : { sessions: unread }),
});

// ---- what the orchestrator does with an agent

interface OnList {
  /** The agent as the call gave it. */
  readonly given: string;
  /** Null where this session holds no such agent, though it may have an entry of one that another session took over. */
  readonly entry: AgentEntry | null;
}
export const noChangeToUnlistedAgent = refuses({
  name: "no-change-to-unlisted-agent",
  decides: "An agent that is not on the session's agent list is given no time and no files, and its entry is not closed.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given, entry }: OnList): OfAgent | null => (entry === null ? { agent: given } : null),
});

export const noRulingForAgentNotReached = refuses({
  name: "no-ruling-for-agent-not-reached",
  decides: "An agent that was started for no task is given no ruling while its id is not known, for the ruling would bind every agent of the run.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ entry }: Pick<OnList, "entry">): OfAgent | null => (entry !== null && entry.task === null && entry.joined === null ? { agent: agentName(entry) } : null),
});

type OfTask = { readonly task: string };
export const noFilesForTaskNotStarted = refuses({
  name: "no-files-for-task-not-started",
  decides: "The files of a task no agent was started for are changed in the plan and not on the agent list.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ entry, task }: { readonly entry: AgentEntry | null; readonly task: TaskId | null }): OfTask | null => (entry === null && task !== null ? { task } : null),
});

type Closed = { readonly agent: string; readonly how: string; readonly at: string };
export const noFilesForClosedEntry = refuses({
  name: "no-files-for-closed-entry",
  decides: "No file is added to what an agent may write once its entry is closed.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ given, entry }: OnList): Closed | null => (entry !== null && "at" in entry.state ? { agent: given, how: entry.state.is, at: entry.state.at } : null),
});

interface FilesToAdd {
  readonly entry: AgentEntry | null;
  /** Those its brief names. */
  readonly briefed: readonly string[];
  readonly files: readonly string[];
}
type Files = { readonly files: readonly string[] };
export const noFilesAlreadyHeld = refuses({
  name: "no-files-already-held",
  decides: "An addition that gives an agent no file it may not write already is refused.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ entry, briefed, files }: FilesToAdd): Files | null => {
    if (entry === null) return null;
    const held = filesHeld(entry, briefed);
    return files.every((file) => held.includes(file)) ? { files } : null;
  },
});

// ---- what earlier sessions left

interface ToTakeOver {
  readonly session: SessionState;
  readonly others: readonly SessionState[];
  /** The run this session works on. */
  readonly run: RunName | null;
  /** The agents whose reading the run still waits for, by the calls that started them. */
  readonly unregistered: ReadonlySet<ToolCallId>;
  /** The sessions of which not every entry could be read. */
  readonly notRead: ReadonlySet<SessionId>;
}
interface TakenAndLeft {
  readonly take: readonly HeldAgent[];
  readonly leave: readonly (HeldAgent & { readonly because: "another-run" | "no-run" | "record-not-read" | "no-agent-id" })[];
}
export const openAgentsTakenOver = chooses({
  name: "open-agents-taken-over",
  decides: "A session takes over the open agents other sessions left on its run, or on any run where it works on none, and a closed read-only one whose reading the run has not registered; an agent of another run, of none, of a session whose record could not be read whole or with no id is named and left.",
  appliesTo: "tool",
  decide: ({ session, others, run, unregistered, notRead }: ToTakeOver): TakenAndLeft => {
    const isOwed = (entry: AgentEntry): boolean => isOpen(entry) || (isReadOnly(entry.role) && unregistered.has(entry.agentCall));
    const found = leftByOthers(session, others, isOwed);
    const why = ({ entry, holder }: HeldAgent): TakenAndLeft["leave"][number]["because"] | null => {
      if (run !== null && entry.run !== run) return entry.run === null ? "no-run" : "another-run";
      // What is damaged there may be that the agent ended or what it was given to write, so nobody takes it over on the rest.
      if (notRead.has(holder)) return "record-not-read";
      return entry.joined === null ? "no-agent-id" : null;
    };
    return {
      take: found.filter((one) => why(one) === null),
      leave: found.flatMap((one) => {
        const because = why(one);
        return because === null ? [] : [{ ...one, because }];
      }),
    };
  },
});

interface ToCleanUp {
  readonly session: SessionId;
  /** Every session that left something, this one too, with those it took agents from. */
  readonly found: readonly { readonly session: SessionId; readonly core: Liveness; readonly tookFrom: readonly SessionId[] }[];
}
/** A process that could not be asked after is never taken for dead. */
function toCleanUp({ session, found }: ToCleanUp): readonly SessionId[] {
  const stays = new Set(found.filter((one) => one.session === session || one.core !== "dead").map((one) => one.session));
  const gaveTo = new Map(found.map((one) => [one.session, one.tookFrom]));
  const tookFrom = (taker: SessionId, giver: SessionId): boolean => gaveTo.get(taker)?.includes(giver) ?? false;
  // Of an agent that was taken over, the start stands only in the record of the session it came from, and that this session no longer
  // holds it only in the record of the one that took it. So neither goes while the other stays.
  for (const one of stays) for (const { session: other } of found) if (tookFrom(one, other) || tookFrom(other, one)) stays.add(other);
  return found.map((one) => one.session).filter((one) => !stays.has(one));
}
export const deadSessionsCleanedUp = chooses({
  name: "dead-sessions-cleaned-up",
  decides: "A cleanup removes what dead sessions left, and never what this session or a living one left, nor what a session left that took an agent from one that stays or had one taken by it.",
  appliesTo: "tool", decide: toCleanUp,
});

type Kept = { readonly sessions: number };
export const noCleanupWithNothingDead = refuses({
  name: "no-cleanup-with-nothing-dead",
  decides: "A cleanup is refused where every session that left something stays.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (input: ToCleanUp): Kept | null => (input.found.length > 0 && toCleanUp(input).length === 0 ? { sessions: input.found.length } : null),
});

type LeftOpen = { readonly sessions: readonly string[]; readonly agents: number };
export const agentsOfEarlierSessions = tells({
  name: "agents-of-earlier-sessions",
  decides: "A session is told as it opens which other sessions left agents open, so that it takes them over before it starts one.",
  appliesTo: "prompt",
  decide: ({ session, others }: { readonly session: SessionState; readonly others: readonly SessionState[] }): LeftOpen | null => {
    const left = leftByOthers(session, others, isOpen);
    return left.length === 0 ? null : { sessions: [...new Set(left.map(({ holder }) => holder))], agents: left.length };
  },
});

export const rules = [
  mainSkillActivates, noSkillWithoutActivation, noPageWithoutActivation, noActivationWithoutFolder, activationIsForThisProject, noWorkInInactiveSession,
  noToolWithAgentsNotToldApart, noWriteWithAgentsNotToldApart, noCommandWithAgentsNotToldApart,
  noToolWithoutRecordedStart, noWriteWithoutRecordedStart, noCommandWithoutRecordedStart, noWriteByReadOnlyAgent, noCommitByReadOnlyAgent,
  noWritingAgentStartedByAgent, noAgentStartedFromWorktree, noNameInUse, oneWritingAgentForTask,noForegroundStartOfRoleAgent, noAgentWorkWithoutEntry, agentListNotRead,
  noChangeToUnlistedAgent, noRulingForAgentNotReached, noFilesForTaskNotStarted, noFilesForClosedEntry, noFilesAlreadyHeld,
  openAgentsTakenOver, deadSessionsCleanedUp, noCleanupWithNothingDead, agentsOfEarlierSessions,
  ...briefRules, ...stopRules, ...worktreeRules, ...startRules,
] as const;
