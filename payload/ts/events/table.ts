// The table of listed events: the one place that says which events the harness reports to the core, what each hands over, how long it
// may take and whether it fails closed. The plugin's list and the adapter's reading are both made from it.
import type { AppliesTo } from "../core/rule.ts";
import type { Fields } from "./fields.ts";

export interface Line {
  /** The row of the design's table of events. */
  readonly row: `H${number}`;
  /** What it is reported for. The adapter knows the harness's event and matcher for each. */
  readonly on: Exclude<AppliesTo, "monitor">;
  /** After so many seconds the harness stops waiting. */
  readonly limitSeconds: number;
  /** With no usable answer the harness stops what it was about to do, and a late answer is a refusal. The harness holds no turn's end for a missing answer. */
  readonly closed: boolean;
  /** Every field the event's rules need and no other. What is not named here is not handed over. */
  readonly fields: readonly (keyof Fields)[];
}

export const TABLE = {
  "before-shell-command": { row: "H1", on: "shell-command", limitSeconds: 60, closed: true, fields: ["session", "agent", "agentType", "folder", "toolCall", "shellCommand"] },
  "before-file-write": { row: "H2", on: "file-write", limitSeconds: 10, closed: true, fields: ["session", "agent", "agentType", "folder", "toolCall", "fileWrite"] },
  "before-agent-start": { row: "H3", on: "agent-start", limitSeconds: 25, closed: true, fields: ["session", "agent", "agentType", "folder", "toolCall", "transcript", "agentStart"] },
  "before-task-stop": { row: "H4", on: "task-stop", limitSeconds: 10, closed: true, fields: ["session", "agent", "folder", "toolCall", "transcript", "taskStop"] },
  "before-skill": { row: "H5", on: "skill-start", limitSeconds: 10, closed: true, fields: ["session", "agent", "folder", "toolCall", "skillStart"] },
  "before-bionic-tool": { row: "H23", on: "tool", limitSeconds: 10, closed: true, fields: ["session", "agent", "agentType", "folder", "toolCall", "permission", "bionicTool"] },
  "after-tool-call": { row: "H6", on: "tool-call-ended", limitSeconds: 10, closed: false, fields: ["session", "agent", "folder", "toolCall", "ended"] },
  "after-failed-shell-command": { row: "H24", on: "shell-command-failed", limitSeconds: 10, closed: false, fields: ["session", "agent", "folder", "toolCall", "shellCommand", "failure"] },
  "agent-start": { row: "H7", on: "agent-started", limitSeconds: 10, closed: false, fields: ["session", "agent", "agentType", "folder"] },
  "agent-start-task-pages": { row: "H8", on: "agent-started", limitSeconds: 10, closed: false, fields: ["session", "agent", "agentType", "folder"] },
  "agent-start-review-pages": { row: "H9", on: "agent-started", limitSeconds: 10, closed: false, fields: ["session", "agent", "agentType", "folder"] },
  "turn-end": { row: "H13", on: "turn-end", limitSeconds: 10, closed: false, fields: ["session", "folder", "transcript", "heldBefore", "lastMessage", "stillRunning"] },
  "agent-turn-end": { row: "H15", on: "agent-turn-end", limitSeconds: 10, closed: false, fields: ["session", "agent", "agentType", "folder", "heldBefore"] },
  "prompt-submitted": { row: "H18", on: "prompt", limitSeconds: 10, closed: false, fields: ["session", "agent", "folder", "prompt"] },
  "command-page-expanded": { row: "H19", on: "command-page", limitSeconds: 10, closed: true, fields: ["session", "folder", "commandPage"] },
  // Open on purpose: with the core down, the harness's own question to the principal still stands.
  "permission-request": { row: "H20", on: "permission-request", limitSeconds: 10, closed: false, fields: ["session", "agent", "folder", "permission", "scratch", "requested"] },
  "session-start-again": { row: "H21", on: "session-started", limitSeconds: 10, closed: false, fields: ["session", "folder", "startedAgainAfter"] },
} as const satisfies Readonly<Record<string, Line>>;

export type EventName = keyof typeof TABLE;
type Inputs = { readonly [Name in EventName]: Pick<Fields, (typeof TABLE)[Name]["fields"][number]> };
export type EventInput<Name extends EventName> = Inputs[Name];

export const isEventName = (name: string): name is EventName => Object.hasOwn(TABLE, name);
export const EVENT_NAMES: readonly EventName[] = Object.keys(TABLE).filter(isEventName);

/** An answer given this long before the limit still reaches the harness in time. */
const MARGIN_SECONDS = 3;
/** The seconds after which the core itself answers. */
export const deadlineOf = (name: EventName): number => TABLE[name].limitSeconds - MARGIN_SECONDS;
