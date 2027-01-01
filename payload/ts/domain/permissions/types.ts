// What an action needs from the principal: nothing, a yes at the permission prompt, or it cannot be done.
import type { AgentId, OwningFolder, RunName, SessionId } from "../../core/ids.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { OverrideUse } from "../../formats/claims/override-use.ts";
import type { ACTION_CLASSES } from "../../formats/documents/configuration.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { AgentEntry } from "../agents/types.ts";
import type { EntryOf } from "../run/types.ts";

/** Something a session does that a rule decides on. The digest is of all it would do, so the same action is known again. */
export interface Action {
  readonly kind: "file-write" | "shell-command" | "tool" | "landing";
  readonly digest: Digest;
}

/**
 * What an override is known by. The names of the rules are a parameter: the list of every rule stands after this module, and who
 * keeps a key gives the names it has.
 */
export interface OverrideKey<Rule extends string> {
  /** In the order they refused in. */
  readonly rules: readonly Rule[];
  readonly action: Action;
  /** Of the refusal's facts, less each its rule marks as measured afresh. */
  readonly facts: Digest;
}

/** The principal's yes to one refused action. It counts once. */
export interface Override extends EntryOf<RunEntry, "override-given"> {
  /** The one it was given in, as the head of its entry says. */
  readonly session: SessionId;
  readonly used: OverrideUse | null;
}

// ---- the actions that ask

/** Why an action asks: it cannot be undone, it costs money, others see it, or it weakens what protects the project. */
export type ActionClass = (typeof ACTION_CLASSES)[number];

export interface ListedAction {
  readonly name: string;
  readonly class: ActionClass;
  /** The principal may permit it beforehand, for one named thing. */
  readonly standing: boolean;
}
/** The actions that ask the principal. One that is not here does not ask. */
export type ActionTable = readonly ListedAction[];

/** A permission given beforehand for one listed action on one thing, until it is withdrawn. */
export interface StandingPermission extends EntryOf<RunEntry, "standing-permission-given"> {}

// ---- where a session may write

/** A place no agent writes to. Only the folder `system/` proved to be one counts, never a path that looks like it. */
export type ProtectedPlace = OwningFolder<"protected-store">;

/** What a session may do without the principal being asked. Each is an absolute path, and reaches what is under it. */
export interface Grant {
  readonly write: readonly string[];
  readonly delete: readonly string[];
}

/** The answer to a permission request. Only this may allow, and where it says nothing the principal is asked. */
export type PermissionAnswer = "allow" | "deny" | "nothing";

// ---- who calls a tool

export type Caller =
  | { readonly is: "orchestrator"; readonly session: SessionId; readonly run: RunName }
  /** The entry is null where the agent is on no list. It is then the agent of no task and no worktree. */
  | { readonly is: "agent"; readonly session: SessionId; readonly agent: AgentId; readonly entry: AgentEntry | null }
  | { readonly is: "another-session"; readonly session: SessionId };

/** Who may call a tool. The last lets an agent call it for its own task, worktree or entry and for no other. */
export type MayCall = "anyone" | "orchestrator" | "orchestrator-or-own-agent";

/** What the line of a tool says of who may call it. */
export interface ForWhom {
  readonly mayCall: MayCall;
  /**
   * It adds to a run, which another session than the one that directs it may not do. Null where no other session may call it at all,
   * so that nothing hangs on it.
   */
  readonly writesToRun: boolean | null;
  /** The kinds of entry it puts the principal's direction into. */
  readonly directed: readonly string[];
}
