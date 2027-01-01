// § HARNESS-NAMES: only the adapter knows Claude Code's names.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { CLAUDE_CODE_EVENT, TIME_LIMIT_FIELD } from "../../payload/ts/claude-code/answers.ts";
import { namesOf, toolsOf } from "../../payload/ts/claude-code/events-in.ts";
import { EVENT_NAMES } from "../../payload/ts/events/table.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { faults, NAMES } from "./harness-names.ts";
import { beyondKnown } from "./known.ts";
import { plant } from "./program.ts";

const WHERE = "only claude-code/ knows Claude Code's names, and this is";

describe("HARNESS-NAMES", () => {
  test("no folder but the adapter holds a name of Claude Code's", async () => {
    expect(beyondKnown("HARNESS-NAMES", await faults(ROOT))).toEqual([]);
  }, 60_000);

  test("the list has every name the adapter reads an event, a tool and an argument by", () => {
    const has = (kind: keyof typeof NAMES, names: readonly string[]): void => {
      const listed: readonly string[] = NAMES[kind];
      expect(names.length).toBeGreaterThan(0);
      expect(names.filter((name) => !listed.includes(name))).toEqual([]);
    };
    has("event", Object.values(CLAUDE_CODE_EVENT));
    has("field", EVENT_NAMES.flatMap(namesOf));
    has("tool", (["shell-command", "file-write", "agent-start", "task-stop", "skill-start"] as const).flatMap(toolsOf));
    has("argument", Object.values(TIME_LIMIT_FIELD));
  });

  const planted: readonly (readonly [name: string, text: string, kind: string, shown: string])[] = [
    ["an event", "export const a = \"PreToolUse\";", "an event", "PreToolUse"],
    ["an event of one word", "export const a = (on: string): boolean => on === \"Stop\";", "an event", "\"Stop\""],
    ["a field", "export const a = (given: { readonly tool_name: string }): string => given.tool_name;", "a field", "tool_name"],
    ["a field that is taken out", "export const a = ({ transcript_path: path }: Readonly<Record<string, string>>): unknown => path;", "a field", "transcript_path"],
    ["a field in brackets", "export const a = (given: Readonly<Record<string, string>>): unknown => given[\"hook_event_name\"];", "a field", "hook_event_name"],
    ["a field of an answer", "export const a = { hookSpecificOutput: 1 };", "a field", "hookSpecificOutput"],
    ["a field in a type alone", "export interface A { readonly session_id: string }", "a field", "session_id"],
    ["a tool", "export const a = [\"AskUserQuestion\"];", "a tool", "AskUserQuestion"],
    ["a tool of one word", "export const a = (tool: string): boolean => tool === \"Bash\";", "a tool", "\"Bash\""],
    ["a tool of one word as a key", "export const a = { Write: 1 };", "a tool", "Write"],
    ["a tool of one word as a member of a type", "export interface A { readonly Edit: string }", "a tool", "Edit"],
    ["a tool of one word as a member", "export const a = (all: Readonly<Record<\"b\" | \"c\", number>> & { readonly [key: string]: number }): unknown => all.Edit;", "a tool", "Edit"],
    ["a matcher", "export const a = \"Bash|Monitor\";", "a tool", "\"Bash|Monitor\""],
    ["a matcher that is a pattern", "export const a = /^(?:Read|Glob)$/;", "a tool", "/^(?:Read|Glob)$/"],
    ["a tool in a pattern", "export const a = /^TaskStop\\b/;", "a tool", "TaskStop"],
    ["an argument of a tool", "export const a = (given: { readonly file_path: string }): string => given.file_path;", "an argument", "file_path"],
    ["a method of the protocol", "export const a = (method: string): boolean => method === \"tools/call\";", "a method or member of the protocol", "tools/call"],
    ["a member of the protocol", "export const a = { jsonrpc: \"2.0\" };", "a method or member of the protocol", "jsonrpc"],
    ["a tool's whole name", "export const a = \"mcp__plugin_bionic_core__run_show\";", "a part of the plugin's list or of a tool's whole name", "mcp__"],
    ["a name in a comment", "// Read from the field last_assistant_message.\nexport const a = 1;", "a field", "last_assistant_message"],
    ["a name that is put together", "export const a = `Pre${\"ToolUse\"}`;", "an event", "`Pre${\"ToolUse\"}`"],
    ["a name of pieces that go by a name", "const PRE = \"Pre\";\nconst name = (): string => `${PRE}ToolUse`;\nexport const a = (): string => name();", "an event", "`${PRE}ToolUse`"],
    ["what a function inside gives", "export const a = (): (() => string) => () => \"SubagentStop\";", "an event", "SubagentStop"],
    ["what an object works out", "export const a = { get b(): string { return \"SessionStart\"; } };", "an event", "SessionStart"],
    ["a name that is passed on", "export { PreToolUse } from \"./names.ts\";", "an event", "PreToolUse"],
  ];
  test("each way to name one is found, in a handler, in the core and beside the folders", async () => {
    const pathOf = (i: number): string => `payload/ts/${["events/", "core/", ""][i % 3]}case${i}.ts`;
    const names = Object.fromEntries(["events/", "core/", ""].map((folder) => [`payload/ts/${folder}names.ts`, "export const PreToolUse = 1;\n"]));
    const found = await faults(plant({ ...names, ...Object.fromEntries(planted.map(([, text], i) => [pathOf(i), `${text}\n`])) }));
    for (const [i, [name, , kind, shown]] of planted.entries()) {
      const mine = found.filter((one) => one.startsWith(`${pathOf(i)}:`)).map((one) => one.slice(one.indexOf(" ") + 1));
      const due = `${WHERE} ${kind}: ${shown}`;
      expect({ name, found: mine.includes(due) ? due : mine }).toEqual({ name, found: due });
    }
  }, 60_000);

  test("the adapter may, and a word of bionic's own, of a sentence or of a type is none", async () => {
    const names = "export const a = [\"PreToolUse\", \"Bash\", \"tool_name\", \"tools/call\"];\n";
    const passes = `export type Read = string;
export interface Stop { readonly prompt: string; readonly source: string; readonly cwd: string; readonly error: string }
export const b = "Stop the agent before its task is taken.";
export const c = "Setup";
export const d = ["Task", "Id"].join(" ");
export const e = "the writer of toolNames and tool name";
export const f = (one: Read): Read => one;
const Monitor = { Hello: 1 };
export const g = { one: Monitor };
`;
    const found = await faults(plant({ "payload/ts/claude-code/a.ts": names, "payload/ts/events/b.ts": passes, "payload/ts/core/claude-code/a.ts": names }));
    expect([...new Set(found.map((one) => one.split(":")[0]))]).toEqual(["payload/ts/core/claude-code/a.ts", "payload/ts/events/b.ts"]);
    expect(found.filter((one) => one.startsWith("payload/ts/events/"))).toEqual([`payload/ts/events/b.ts:5: ${WHERE} a tool: "Task"`]);
    expect(found).toHaveLength(5);
  }, 60_000);
});
