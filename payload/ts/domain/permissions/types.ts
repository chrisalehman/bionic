// What an action needs from the principal: nothing, a yes at the permission prompt, or it cannot be done.
import type { BionicToolCall } from "../../core/calls.ts";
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

/**
 * Who may call a tool, as its line in the table says. The own agent may call it for its own task, worktree or entry and for no other, and
 * any agent is one that is on no list too. The main thread is that of any session: beginning a run names its orchestrator, so no session
 * could come to direct one if only its orchestrator might.
 */
export type MayCall = "anyone" | "orchestrator" | "orchestrator-or-own-agent" | "orchestrator-or-any-agent" | "main-thread";

/** A call of one of bionic's own tools, with what the tool's line in the table says of it. */
export interface CalledTool extends BionicToolCall {
  /** What the tool does, in the words Claude is offered it in. */
  readonly does: string;
  /** Each argument by its name and its value, on one line whatever stands in it. No secret is covered in it yet. */
  readonly shown: readonly string[];
  readonly mayCall: MayCall;
  readonly onlyReads: boolean;
  /** It would put something under the principal's name, or change the machine on their word. */
  readonly directs: boolean;
  /** What the principal types to say the same, each as a whole prompt. Empty where it is read from nothing they type. */
  readonly typed: readonly string[];
}
