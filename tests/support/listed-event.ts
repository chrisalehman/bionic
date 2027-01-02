// A sample of each listed event as Claude Code sends it, and what an entry of the plugin's list makes of it. A test of a handler
// changes the one member it is about.
import { pluginList } from "../../payload/ts/claude-code/list-source.ts";
import type { EventName } from "../../payload/ts/events/table.ts";
import type { ClaudeCode, Heard } from "../stub/claude-code.ts";
import { EVENTS, isEventKind } from "../stub/events.ts";
import { filledText } from "../stub/filling.ts";

/** An event of Claude Code's, by its own names for everything. */
export type Sent = Readonly<Record<string, unknown>>;

const COMMON = { session_id: "5f6c0d9e-1111-4222-8333-444455556666", transcript_path: "/home/p/.claude/projects/-work/5f6c.jsonl", cwd: "/work" };
const CALL = { ...COMMON, permission_mode: "default", tool_use_id: "toolu_01KvcV1JSZvaLQeRPCCXQqWu" };
const SHELL = { tool_name: "Bash", tool_input: { command: "echo post-ok", description: "Say so" } };
const AGENT = { agent_id: "a1b2c3d4e5f6", agent_type: "bionic:implementor" };

/** One sample of each event, with the members Claude Code gives and no other. */
export const SAMPLES = {
  "before-shell-command": { ...CALL, hook_event_name: "PreToolUse", ...SHELL },
  "before-file-write": { ...CALL, hook_event_name: "PreToolUse", tool_name: "Write", tool_input: { file_path: "/work/a.txt", content: "one\n" } },
  "before-agent-start": { ...CALL, hook_event_name: "PreToolUse", tool_name: "Agent", tool_input: { description: "Build it", prompt: "Build the row.", subagent_type: "bionic:implementor", name: "T1", model: "opus", run_in_background: true } },
  "before-task-stop": { ...CALL, hook_event_name: "PreToolUse", tool_name: "TaskStop", tool_input: { task_id: "b7x2k9" } },
  "before-skill": { ...CALL, hook_event_name: "PreToolUse", tool_name: "Skill", tool_input: { skill: "bionic:canonical-sdlc", args: "the plan" } },
  "before-bionic-tool": { ...CALL, hook_event_name: "PreToolUse", tool_name: "mcp__plugin_bionic_core__setup_doctor", tool_input: { updates: true } },
  "after-tool-call": {
    ...CALL, hook_event_name: "PostToolUse", ...SHELL, duration_ms: 50,
    tool_response: { stdout: "post-ok", stderr: "", interrupted: false, isImage: false, noOutputExpected: false },
  },
  "after-failed-shell-command": {
    ...CALL, hook_event_name: "PostToolUseFailure", ...SHELL, tool_input: { command: "ls no-such-file.txt" },
    error: "Exit code 1\nls: no-such-file.txt: No such file or directory", is_interrupt: false, duration_ms: 46,
  },
  "agent-start": { ...COMMON, ...AGENT, hook_event_name: "SubagentStart" },
  "agent-start-task-pages": { ...COMMON, ...AGENT, hook_event_name: "SubagentStart" },
  "agent-start-review-pages": { ...COMMON, ...AGENT, hook_event_name: "SubagentStart" },
  "turn-end": { ...COMMON, permission_mode: "default", hook_event_name: "Stop", stop_hook_active: false, last_assistant_message: "OSPREY-7", background_tasks: [] },
  "agent-turn-end": { ...COMMON, ...AGENT, permission_mode: "default", hook_event_name: "SubagentStop", stop_hook_active: false, last_assistant_message: "Done." },
  "prompt-submitted": { ...COMMON, permission_mode: "default", hook_event_name: "UserPromptSubmit", prompt: "approve plan" },
  "command-page-expanded": { ...COMMON, permission_mode: "default", hook_event_name: "UserPromptExpansion", command_name: "bionic:setup", command_args: "here" },
  "permission-request": { ...COMMON, permission_mode: "default", hook_event_name: "PermissionRequest", tool_name: "mcp__plugin_bionic_core__report_status", tool_input: { run: "wave-1" } },
  "session-start-again": { ...COMMON, hook_event_name: "SessionStart", source: "compact" },
} as const satisfies { readonly [Name in EventName]: Sent };

/** Sends the sample of an event through the stub, with these members in place of its own, and gives what the entries of the plugin's list made of it. */
export async function reported(claude: ClaudeCode, name: EventName, own: Sent = {}): Promise<Heard> {
  const sample: Sent = { ...SAMPLES[name], ...own };
  const kind = String(sample["hook_event_name"]);
  if (!isEventKind(kind)) throw new Error(`no event for ${name}`);
  const { matched } = EVENTS[kind];
  return claude.happened(kind, matched === null ? null : String(sample[matched]), sample);
}

interface Entry {
  readonly tool: string;
  readonly input: Readonly<Record<string, string>>;
}
const entries = new Map(
  Object.values((JSON.parse(JSON.stringify(pluginList())) as { readonly hooks: Readonly<Record<string, readonly { readonly hooks: readonly Entry[] }[]>> }).hooks)
    .flatMap((groups) => groups.flatMap(({ hooks }) => hooks.map(({ tool, input }) => [tool, input] as const))),
);

/** What the event's entrance is called with: each value is text, an object is its JSON, and a field that is not there is empty. */
export function handedOver(name: EventName, sent: Sent): Readonly<Record<string, string>> {
  return Object.fromEntries(Object.entries(entries.get(name) ?? {}).map(([argument, text]) => [argument, filledText(text, sent)]));
}
