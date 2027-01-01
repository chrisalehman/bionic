// Who is working and where: the sessions, the agents each started, what each was told to do, and the worktree it does it in.
import type { AgentId, SessionId, TaskId, ToolCallId, WorktreeId } from "../../core/ids.ts";
import type { Timestamp } from "../../core/time.ts";
import type { StopRequestUse } from "../../formats/claims/stop-request-use.ts";
import type { MonitorPass } from "../../formats/home-store/monitor-pass.ts";
import type { SessionEntry } from "../../formats/records/session-record.ts";
import type { WorktreeOwner } from "../../formats/records/worktree-owner.ts";
import type { EntryOf, OpenQuestion } from "../run/types.ts";

/** A role whose agents may change files, each in a worktree of its own. */
export type WritingRole = "implementor" | "senior-implementor";
/** A role whose agents change no file. */
export type ReadOnlyRole = "researcher" | "test-runner" | "auditor" | "critic";
export type Role = WritingRole | ReadOnlyRole;

/** What an agent is in at one moment: its entry is open until it is closed, and a closed one is opened again by a message to the agent alone. */
export type AgentState =
  | { readonly is: "starting" | "working" }
  | { readonly is: EntryOf<SessionEntry, "agent-entry-closed">["how"]; readonly at: Timestamp };

/** A session took an agent over from another. The one that took it last has it. */
export interface Takeover extends EntryOf<SessionEntry, "agent-adopted"> {
  readonly by: SessionId;
}

/** One agent's record in the list, known by the tool call that started it. */
export interface AgentEntry extends EntryOf<SessionEntry, "agent-started"> {
  /** The agent the call turned out to be of. Null until the harness has reported the agent's start. */
  readonly joined: { readonly agent: AgentId; readonly at: Timestamp } | null;
  readonly state: AgentState;
  /** Each time the agent was given more time. Its time begins again at the last. */
  readonly moreTime: readonly EntryOf<SessionEntry, "agent-time-extended">[];
  /** What it may write beside the files its brief names. */
  readonly moreFiles: readonly EntryOf<SessionEntry, "agent-files-added">[];
  /** Each time a session took the agent over, in their order. Empty while it works for the one that started it. */
  readonly takenOver: readonly Takeover[];
}
/** An entry whose agent is known. */
export interface JoinedAgentEntry extends AgentEntry {
  readonly joined: NonNullable<AgentEntry["joined"]>;
}

/** The agents a session started and those it took over. */
export interface AgentList {
  readonly entries: ReadonlyMap<ToolCallId, AgentEntry>;
  /** Agents that began while several starts waited, so that none of them has an entry of its own. */
  readonly notToldApart: readonly EntryOf<SessionEntry, "agents-not-told-apart">[];
  /** The report of an agent's start that named no agent. While it stands, a call that names no agent may be one's all the same. */
  readonly startedWithoutId: EntryOf<SessionEntry, "agent-started-without-id"> | null;
}

/** Whom a message is for. A name may fit an agent that has ended and one that works, so it is told from an id. */
export type Recipient =
  | { readonly by: "id"; readonly agent: AgentId }
  | { readonly by: "name"; readonly name: string };

/** What a brief says, by its labels. A member is null where the brief has no such label. */
export interface Brief {
  readonly task: TaskId | null;
  readonly minutes: number | null;
  /** How long an agent may go without writing what it has done. */
  readonly minutesBetweenReports: number | null;
  /** The file that shows the work is done, or why there is none. */
  readonly artifact: { readonly path: string } | { readonly none: string } | null;
  readonly progress: string | null;
  /** The file whose presence says the agent has ended its work. */
  readonly doneMarker: string | null;
  /** The only paths it may write. */
  readonly files: readonly string[];
  readonly questions: string | null;
  /** The tests it may leave failing, and the file that shows they failed before it began. */
  readonly failingTests: { readonly names: readonly string[]; readonly shownIn: string } | null;
  readonly reuse: string | null;
}

/** A request that an agent stop. For an agent that is on no list it lets one stop go on, and is then used. */
export interface StopRequest extends EntryOf<SessionEntry, "stop-requested"> {
  readonly used: StopRequestUse | null;
}

/** The worktree of a task, with whose it is. */
export interface TaskWorktree extends WorktreeOwner {
  readonly id: WorktreeId;
}

/** What a session's entries add up to. */
export interface SessionState {
  readonly session: SessionId;
  readonly activated: EntryOf<SessionEntry, "session-activated"> | null;
  /** The plan it works on, as set last. */
  readonly plan: EntryOf<SessionEntry, "session-plan-set"> | null;
  /** The turn under way. Null between turns. */
  readonly turn: number | null;
  readonly agents: AgentList;
  readonly stopRequests: readonly StopRequest[];
  readonly questions: readonly OpenQuestion[];
  /** The latest of each. A test run that passed is evidence only where the shell was seen to report one that failed. */
  readonly failureShown: EntryOf<SessionEntry, "failure-shown"> | null;
  readonly failingCommandReported: EntryOf<SessionEntry, "failing-command-reported"> | null;
}

/** A session in which the guardrails apply. */
export interface ActiveSession extends SessionState {
  readonly activated: EntryOf<SessionEntry, "session-activated">;
}

/** Whether a process lives. A list of processes that could not be read says nothing of any, which is never taken for death. */
export type Liveness = "alive" | "dead" | "unknown";

/** What was read of a session's monitor: its last pass, and whether the process that made it still lives. */
export interface MonitorOfSession {
  readonly session: SessionId;
  /** Null where no pass was ever made. */
  readonly last: MonitorPass | null;
  readonly core: Liveness;
}

/** What was seen of the project and the machine before an agent starts. */
export interface ReadinessProbe extends EntryOf<SessionEntry, "readiness-probed"> {}
