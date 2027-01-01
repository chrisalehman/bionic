// The events of Claude Code the stub can report, each with what Claude Code's documentation says of it, and the matcher rules. Read
// at code.claude.com/docs/en/hooks on 2027-01-01, in "Matcher patterns", "Match Monitor commands", "Block the action when a hook
// fails" and "Exit code 2 behavior per event"; what the page leaves open was tried on Claude Code 2.1.358.

interface Rules {
  /** The field of the event a matcher is held against. Null where the event has none, and a matcher written there is ignored. */
  readonly matched: string | null;
  /** Whether an entry that fails, and says that its failure blocks, stops what the event reports. */
  readonly failureBlocks: boolean;
  /** The time limit, in seconds, of an entry that names none. */
  readonly seconds: number;
  /** Whether the event carries the session's permission mode. */
  readonly tellsMode: boolean;
}
export const EVENTS = {
  PreToolUse: { matched: "tool_name", failureBlocks: true, seconds: 600, tellsMode: true },
  PermissionRequest: { matched: "tool_name", failureBlocks: true, seconds: 600, tellsMode: true },
  PostToolUse: { matched: "tool_name", failureBlocks: false, seconds: 600, tellsMode: true },
  PostToolUseFailure: { matched: "tool_name", failureBlocks: false, seconds: 600, tellsMode: true },
  SubagentStart: { matched: "agent_type", failureBlocks: false, seconds: 600, tellsMode: false },
  SubagentStop: { matched: "agent_type", failureBlocks: false, seconds: 600, tellsMode: true },
  Stop: { matched: null, failureBlocks: false, seconds: 600, tellsMode: true },
  UserPromptSubmit: { matched: null, failureBlocks: true, seconds: 30, tellsMode: true },
  UserPromptExpansion: { matched: "command_name", failureBlocks: true, seconds: 600, tellsMode: true },
  SessionStart: { matched: "source", failureBlocks: false, seconds: 600, tellsMode: false },
} as const satisfies Readonly<Record<string, Rules>>;
export type EventKind = keyof typeof EVENTS;
export const isEventKind = (name: string): name is EventKind => Object.hasOwn(EVENTS, name);

/** As a session starts or is resumed no tool server can be reached yet, so an entry that calls a tool is passed over. */
export const AT_LAUNCH: readonly string[] = ["startup", "resume", "fork"];

/**
 * Whether a matcher takes a value. None, an empty one and `*` take every value. One of letters, digits, `_`, `-`, blanks, `,` and `|`
 * alone is a list of whole names. Any other is a pattern, and it may match in the middle.
 */
export function matches(matcher: string | null, value: string): boolean {
  if (matcher === null || matcher === "" || matcher === "*") return true;
  if (/^[\w\- ,|]+$/.test(matcher)) return matcher.split(/[|,]/).map((name) => name.trim()).includes(value);
  return new RegExp(matcher).test(value);
}
