// The program names nothing of Claude Code's outside the adapter: a name that changes there then changes one folder here, and another
// harness is another adapter. What is held is the names of Claude Code's events, of their fields and of its tools, and the methods and
// members of the protocol a tool server speaks. The names of its environment are none of these: they are the system folder's closed list.
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import { Flow } from "./flow.ts";
import { isPlainText, memberNamed, nodesOf, reading, shown, type Source, standsIn, textOf } from "./program.ts";
import { textsOf } from "./texts.ts";

/** The one folder that knows them. */
const ADAPTER = ["claude-code/"];

/** Claude Code's names, by what each is a name of. The adapter's own are among them, which the test holds. */
export const NAMES = {
  event: [
    "PreToolUse", "PostToolUse", "PostToolUseFailure", "PostToolBatch", "PermissionRequest", "PermissionDenied", "UserPromptSubmit", "UserPromptExpansion",
    "SessionStart", "SessionEnd", "SubagentStart", "SubagentStop", "Stop", "StopFailure", "TaskCreated", "TaskCompleted", "TeammateIdle", "Notification",
    "InstructionsLoaded", "ConfigChange", "CwdChanged", "FileChanged", "WorktreeCreate", "WorktreeRemove", "PreCompact", "PostCompact", "Elicitation",
    "ElicitationResult", "Setup",
  ],
  field: [
    "session_id", "agent_id", "agent_type", "agent_transcript_path", "transcript_path", "scratchpad_dir", "cwd", "permission_mode", "hook_event_name",
    "tool_name", "tool_input", "tool_response", "tool_use_id", "error", "is_interrupt", "prompt", "command_name", "command_args", "source",
    "stop_hook_active", "last_assistant_message", "background_tasks", "permission_suggestions", "notification_type",
    "hookSpecificOutput", "hookEventName", "permissionDecision", "permissionDecisionReason", "updatedInput", "updatedToolOutput", "updatedPermissions",
    "additionalContext", "systemMessage", "suppressOutput", "stopReason",
  ],
  tool: [
    "Agent", "AskUserQuestion", "Bash", "BashOutput", "CronCreate", "CronDelete", "CronList", "Edit", "EnterPlanMode", "EnterWorktree", "ExitPlanMode",
    "ExitWorktree", "Glob", "Grep", "KillShell", "ListMcpResourcesTool", "Monitor", "MultiEdit", "NotebookEdit", "PowerShell", "Read", "ReadMcpResourceTool",
    "ScheduleWakeup", "SendMessage", "Skill", "Task", "TaskCreate", "TaskGet", "TaskList", "TaskOutput", "TaskStop", "TaskUpdate", "TeamCreate", "TeamDelete",
    "TodoWrite", "ToolSearch", "WebFetch", "WebSearch", "Write",
  ],
  /** An argument of one of those tools, or a member of what one reports. */
  argument: [
    "file_path", "notebook_path", "old_string", "new_string", "replace_all", "run_in_background", "subagent_type", "task_id", "shell_id", "timeout", "timeout_ms",
    "backgroundTaskId", "isolation",
  ],
  "method or member of the protocol": [
    "initialize", "ping", "tools/list", "tools/call", "notifications/initialized", "notifications/cancelled", "notifications/tools/list_changed",
    "jsonrpc", "protocolVersion", "serverInfo", "clientInfo", "inputSchema", "outputSchema", "structuredContent", "isError", "_meta",
    "claudecode/toolUseId", "anthropic/alwaysLoad",
  ],
  "part of the plugin's list or of a tool's whole name": ["mcp_tool", "onFailure", "mcp__"],
} as const satisfies Readonly<Record<string, readonly string[]>>;

/** Whether a name can be no word of a sentence, nor one a writer comes to alone: it has a sign in it, or a capital behind its first letter, or is the one that is no word at all. */
const isUnmistakable = (name: string): boolean => /[_/]|.[A-Z]/.test(name) || name === "jsonrpc";
/** A name of an event that begins the names of things bionic says by itself. bionic listens for no such event, so none of its files has a use for the name. */
const OWN_WORDS = ["Setup"];
/** Whether a name is a word with a capital, which begins a sentence too. One without a capital is a word of bionic's own as well, such as `prompt`, and is not looked for. */
const isCapitalWord = (name: string): boolean => /^[A-Z][a-z]+$/.test(name) && !OWN_WORDS.includes(name);

const all = Object.entries(NAMES).flatMap(([of, names]) => names.map((name) => ({ of, name })));
const kinds = new Map<string, string>(all.map(({ of, name }) => [name, of]));
const anyOf = (names: readonly string[]): string => names.toSorted((a, b) => b.length - a.length).map((name) => RegExp.escape(name)).join("|");
const UNMISTAKABLE = new RegExp(`(?<![\\w/])(?:${anyOf([...kinds.keys()].filter(isUnmistakable))})(?:(?<=__)|(?!\\w))`, "g");
const CAPITAL = anyOf([...kinds.keys()].filter(isCapitalWord));
/** A text that is such a word and no more, or several with what parts the names of a matcher. */
const ONLY_WORDS = new RegExp(`^[\\s^$()?:,|]*(?:${CAPITAL})(?:[\\s^$()?:,|]+(?:${CAPITAL}))*[\\s^$()?:,|]*$`);
const WORD = new RegExp(`\\b(?:${CAPITAL})\\b`, "g");

/** Whether a word is the name of a member, a key or an argument that is taken out: not of a type, a value or a thing declared here. */
const isMember = (node: Node): boolean => memberNamed(node.parent) === node || (is.isPropertyAssignment(node.parent) || is.isPropertySignatureDeclaration(node.parent)) && node.parent.name === node;

const WHERE = "only claude-code/ knows Claude Code's names, and this is";
const said = (name: string): string => `${WHERE} ${/^[aeiou]/.test(kinds.get(name) ?? "") ? "an" : "a"} ${kinds.get(name) ?? ""}`;

/** The names a file holds as they stand in it, a comment's among them, each line once for a name. */
function written({ path, file }: Source): readonly string[] {
  return file.text.split("\n").flatMap((line, i) => [...new Set([...line.matchAll(UNMISTAKABLE)].map(([name]) => name))].map((name) => `${path}:${i + 1}: ${said(name)}: ${name}`));
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const found: string[] = [];
  const flow = Flow.over(tree);
  for (const source of tree.program.filter((one) => !standsIn(one, ADAPTER))) {
    found.push(...written(source));
    for (const node of nodesOf(source)) {
      const text = isPlainText(node) ? node.text : is.isRegularExpressionLiteral(node) ? textOf(source, node).slice(1).replace(/\/\w*$/, "") : "";
      // A member or a key by such a name holds what is said of the tool or the event. A type may have it.
      if (is.isIdentifier(node) && isMember(node) && isCapitalWord(node.text) && kinds.has(node.text)) found.push(shown(source, node, said(node.text)));
      if (ONLY_WORDS.test(text)) for (const [name] of text.matchAll(WORD)) found.push(shown(source, node, said(name)));
    }
    // A name that is put together stands nowhere in the file.
    for (const { node, text } of await textsOf(flow, source)) {
      for (const [name] of text.matchAll(UNMISTAKABLE)) if (!textOf(source, node).includes(name)) found.push(shown(source, node, said(name)));
    }
  }
  return found;
});
