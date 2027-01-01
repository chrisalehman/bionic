// An answer to a listed event, written in Claude Code's own fields. Claude Code has one form for each event and drops what is not of it.
import type { Json } from "../core/text/json.ts";
import { jsonLine } from "../core/text/json.ts";
import type { Outcome } from "../events/joining.ts";
import { type EventName, type Line, TABLE } from "../events/table.ts";
import { isObject } from "../formats/shape.ts";
import { readJson } from "./protocol.ts";

/** Claude Code's name of the event a line of the table is reported by. */
export const CLAUDE_CODE_EVENT = {
  "shell-command": "PreToolUse",
  "file-write": "PreToolUse",
  "agent-start": "PreToolUse",
  "task-stop": "PreToolUse",
  "skill-start": "PreToolUse",
  tool: "PreToolUse",
  "tool-call-ended": "PostToolUse",
  "shell-command-failed": "PostToolUseFailure",
  "agent-started": "SubagentStart",
  "turn-end": "Stop",
  "agent-turn-end": "SubagentStop",
  prompt: "UserPromptSubmit",
  "command-page": "UserPromptExpansion",
  "permission-request": "PermissionRequest",
  "session-started": "SessionStart",
} as const satisfies Readonly<Record<Line["on"], string>>;
type ClaudeCodeEvent = (typeof CLAUDE_CODE_EVENT)[keyof typeof CLAUDE_CODE_EVENT];

type Part = Readonly<Record<string, Json>>;
/** Where a decision stands: beside the event's own fields, or among them. */
interface Written {
  readonly beside?: Part;
  readonly among?: Part;
}
const paragraphs = (words: readonly string[]): string => words.join("\n\n");

function decision(event: ClaudeCodeEvent, { decision: is, reasons }: Outcome): Written {
  if (is === "none") return {};
  if (event === "PreToolUse") {
    if (is === "asked") return { among: { permissionDecision: "ask", permissionDecisionReason: reasons.join(" ") } };
    if (is === "refused") return { among: { permissionDecision: "deny", permissionDecisionReason: paragraphs(reasons) } };
  }
  if (event === "PermissionRequest") {
    if (is === "allowed") return { among: { decision: { behavior: "allow" } } };
    if (is === "refused") return { among: { decision: { behavior: "deny", message: paragraphs(reasons) } } };
  }
  if ((event === "Stop" || event === "SubagentStop" || event === "UserPromptExpansion") && is === "refused") return { beside: { decision: "block", reason: paragraphs(reasons) } };
  // The types of the handlers' answers have no place for it, so this is a fault of the program.
  throw new Error(`${event} cannot carry "${is}"`);
}

/** The argument in which each tool that runs a shell command takes its time limit, in milliseconds. It is read and written by this one table. */
export const TIME_LIMIT_FIELD = { Bash: "timeout", Monitor: "timeout_ms" } as const;
const takesTimeLimit = (tool: unknown): tool is keyof typeof TIME_LIMIT_FIELD => typeof tool === "string" && Object.hasOwn(TIME_LIMIT_FIELD, tool);

/** The call's input with its time limit alone changed. Claude Code puts it in place of the whole input, and a call it does not decide on still asks as it would have. */
function withTimeLimit({ tool_name: tool, tool_input: input }: Readonly<Record<string, unknown>>, limitMs: number): Json {
  if (!takesTimeLimit(tool)) throw new Error("the call has no time limit to raise");
  const read = typeof input === "string" ? readJson(input) : null;
  if (read?.ok !== true || !isObject(read.value)) throw new Error("the call whose time limit was raised has no input");
  return { ...read.value, [TIME_LIMIT_FIELD[tool]]: limitMs };
}

/** `given` is what the event's entrance was called with. An answer that says nothing is an empty object, which is "no objection". */
export function writeAnswer(name: EventName, outcome: Outcome, given: Readonly<Record<string, unknown>>): string {
  const event = CLAUDE_CODE_EVENT[TABLE[name].on];
  const { beside = {}, among = {} } = decision(event, outcome);
  const own: Part = {
    ...among,
    ...(outcome.context.length === 0 ? {} : { additionalContext: paragraphs(outcome.context) }),
    ...(outcome.raisedTimeLimitMs === null ? {} : { updatedInput: withTimeLimit(given, outcome.raisedTimeLimitMs) }),
  };
  return jsonLine({
    ...beside,
    ...(Object.keys(own).length === 0 ? {} : { hookSpecificOutput: { hookEventName: event, ...own } }),
    ...(outcome.notice === null ? {} : { systemMessage: outcome.notice }),
  }).trimEnd();
}
