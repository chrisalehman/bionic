// Nothing but the harness reports an event: the plugin's list is a fresh print of the table, it starts no program, and a call of an
// entrance that Claude makes itself reaches no handler.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { answerEntrance, OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { ENTRANCES, pluginList } from "../../payload/ts/claude-code/list-source.ts";
import { serve } from "../../payload/ts/claude-code/protocol.ts";
import { parseId } from "../../payload/ts/core/ids.ts";
import { HANDLERS } from "../../payload/ts/events/handlers.ts";
import { EVENT_NAMES, TABLE } from "../../payload/ts/events/table.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { PLUGIN_LIST, printed } from "../../tools/ts/plugin-list.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { session, SHIPPED, storeOf, world } from "../start/planted.ts";
import { matches as picks } from "../stub/events.ts";
import { handedOver, SAMPLES } from "../support/listed-event.ts";

/** The test runner's own, which has no type for what it gives back. */
const containing: (text: string) => unknown = expect.stringContaining;

interface Entry {
  readonly type: string;
  readonly server: string;
  readonly tool: string;
  readonly input: Readonly<Record<string, string>>;
  readonly timeout: number;
  readonly onFailure?: string;
}
interface Group {
  readonly matcher?: string;
  readonly hooks: readonly Entry[];
}
const file = readFileSync(join(ROOT, PLUGIN_LIST), "utf8");
const list = JSON.parse(file) as { readonly hooks: Readonly<Record<string, readonly Group[]>> };
const entries = Object.entries(list.hooks).flatMap(([event, groups]) => groups.flatMap(({ matcher, hooks }) => hooks.map((entry) => ({ event, matcher: matcher ?? null, entry }))));
const ofTool = (tool: string): (typeof entries)[number] => {
  const [found, ...more] = entries.filter(({ entry }) => entry.tool === tool);
  if (found === undefined || more.length > 0) throw new Error(`the list has not one entry for ${tool}`);
  return found;
};

describe("HARNESS-ONLY", () => {
  test("the plugin's list is a fresh print of the table", () => {
    expect(file).toBe(printed());
    expect(JSON.stringify(list)).toBe(JSON.stringify(pluginList()));
  });

  test("no entry is a command: each calls an entrance of the core, and there is one for each of the seventeen events", () => {
    expect(entries.map(({ entry }) => entry.type)).toEqual(Array.from({ length: 17 }, () => "mcp_tool"));
    expect(entries.map(({ entry }) => entry.server)).toEqual(Array.from({ length: 17 }, () => "plugin:bionic:core"));
    expect(entries.map(({ entry }) => entry.tool).sort()).toEqual([...EVENT_NAMES].sort());
    expect(file).not.toContain("\"command\":");
  });

  test("each event stands in the list as the design's table of events says", () => {
    const own = "^mcp__plugin_bionic_core__.+$";
    const rows = EVENT_NAMES.map((name) => {
      const { event, matcher, entry } = ofTool(name);
      return [TABLE[name].row, name, event, matcher, entry.timeout, entry.onFailure ?? null] as const;
    });
    expect(rows).toEqual([
      ["H1", "before-shell-command", "PreToolUse", "Bash|Monitor", 60, "block"],
      ["H2", "before-file-write", "PreToolUse", "Write|Edit|NotebookEdit", 10, "block"],
      ["H3", "before-agent-start", "PreToolUse", "Agent|SendMessage", 25, "block"],
      ["H4", "before-task-stop", "PreToolUse", "TaskStop", 10, "block"],
      ["H5", "before-skill", "PreToolUse", "Skill", 10, "block"],
      ["H23", "before-bionic-tool", "PreToolUse", own, 10, "block"],
      ["H6", "after-tool-call", "PostToolUse", null, 10, null],
      ["H24", "after-failed-shell-command", "PostToolUseFailure", "Bash", 10, null],
      ["H7", "agent-start", "SubagentStart", null, 10, null],
      ["H8", "agent-start-task-pages", "SubagentStart", null, 10, null],
      ["H9", "agent-start-review-pages", "SubagentStart", null, 10, null],
      ["H13", "turn-end", "Stop", null, 10, null],
      ["H15", "agent-turn-end", "SubagentStop", null, 10, null],
      ["H18", "prompt-submitted", "UserPromptSubmit", null, 10, null],
      ["H19", "command-page-expanded", "UserPromptExpansion", "^(bionic:.+|canonical-sdlc)$", 10, "block"],
      ["H20", "permission-request", "PermissionRequest", null, 10, null],
      ["H21", "session-start-again", "SessionStart", "clear|compact", 10, null],
    ]);
  });

  test("only an agent's start has more than one entry for one event and matcher", () => {
    const shared = Object.entries(list.hooks).flatMap(([event, groups]) => groups.filter(({ hooks }) => hooks.length > 1).map(({ hooks }) => [event, hooks.map(({ tool }) => tool)] as const));
    expect(shared).toEqual([["SubagentStart", ["agent-start", "agent-start-task-pages", "agent-start-review-pages"]]]);
    for (const [event, groups] of Object.entries(list.hooks)) expect([event, new Set(groups.map(({ matcher }) => matcher)).size]).toEqual([event, groups.length]);
  });

  test("a pattern matches the names it is for and none beside them", () => {
    const matches = (tool: string, name: string): boolean => picks(ofTool(tool).matcher, name);
    expect(["bionic:setup", "canonical-sdlc", "bionic:canonical-sdlc"].filter((name) => !matches("command-page-expanded", name))).toEqual([]);
    expect(["setup", "other:canonical-sdlc", "canonical-sdlc-2", "notbionic:setup"].filter((name) => matches("command-page-expanded", name))).toEqual([]);
    expect(matches("before-bionic-tool", `${OWN_TOOL}run_status`)).toBe(true);
    expect(["mcp__other__core__x", `x${OWN_TOOL}run_status`, "Bash"].filter((name) => matches("before-bionic-tool", name))).toEqual([]);
  });

  test("an entry hands over each field under Claude Code's own name for it, once, and a call's input and its report whole", () => {
    for (const { entry } of entries) expect(entry.input).toEqual(Object.fromEntries(Object.keys(entry.input).map((name) => [name, `\${${name}}`])));
    expect(Object.keys(ofTool("before-shell-command").entry.input)).toEqual(["session_id", "agent_id", "agent_type", "cwd", "tool_use_id", "tool_name", "tool_input"]);
    expect(Object.keys(ofTool("after-tool-call").entry.input)).toEqual(["session_id", "agent_id", "cwd", "tool_use_id", "tool_name", "tool_input", "tool_response"]);
    expect(Object.keys(ofTool("turn-end").entry.input)).toEqual(["session_id", "cwd", "transcript_path", "stop_hook_active", "last_assistant_message", "background_tasks"]);
    expect(Object.keys(ofTool("after-failed-shell-command").entry.input)).toEqual(["session_id", "agent_id", "cwd", "tool_use_id", "tool_name", "tool_input", "error", "is_interrupt"]);
  });

  test("the core offers an entrance for each entry, which takes what the entry hands over and is hidden from Claude", async () => {
    expect(ENTRANCES.map(({ name, arguments: { properties } }) => [name, Object.keys(properties ?? {})])).toEqual(EVENT_NAMES.map((name) => [name, Object.keys(ofTool(name).entry.input)]));
    const written: string[] = [];
    const asked = [{ id: 1, method: "initialize", params: {} }, { id: 2, method: "tools/list" }].map((one) => `${JSON.stringify({ jsonrpc: "2.0", ...one })}\n`).join("");
    // The exchange stays open until both answers are written.
    async function* harness(): AsyncGenerator<Uint8Array> {
      yield new TextEncoder().encode(asked);
      while (written.length < 2) await Bun.sleep(1);
    }
    const service = { version: "3.0.0", opened: () => {}, offered: () => Promise.resolve(ENTRANCES), answer: () => Promise.resolve(null) };
    await serve(harness(), (line) => written.push(line), clock, service);
    const said = JSON.parse(written.find((line) => line.includes("\"id\":2")) ?? "null") as { readonly result: { readonly tools: readonly { readonly _meta: unknown }[] } };
    expect(said.result.tools.map(({ _meta: marks }) => marks)).toEqual(EVENT_NAMES.map(() => ({ ui: { visibility: ["app"] } })));
  });

  test("a call of an entrance that carries a tool call id is Claude's: it fails, and no handler sees it", async () => {
    let seen = 0;
    const handlers = { ...HANDLERS, "prompt-submitted": () => { seen += 1; return Promise.resolve("not-built" as const); } };
    const id = parseId("tool-call", "toolu_01");
    const call = { tool: "prompt-submitted", arguments: { session_id: "s1", agent_id: "", cwd: "/work", prompt: "approve plan" } };
    const unwanted = new AbortController().signal;
    const means = { clock, store: await storeOf(world()) };
    expect<unknown>(await answerEntrance({ ...call, id: id.ok ? id.value : null }, handlers, means, unwanted)).toEqual({ text: containing("this is no tool"), failed: true });
    expect(seen).toBe(0);
    expect(await answerEntrance({ ...call, id: null }, handlers, means, unwanted)).toEqual({ text: "{}", failed: false });
    expect(seen).toBe(1);
    expect(await answerEntrance({ ...call, tool: "toString", id: null }, handlers, means, unwanted)).toBeNull();
  });

  test("an entrance called by its name as Claude would call it is refused by the core that ships, and an entry's own call of it is answered", async () => {
    const one = world();
    await using claude = session(SHIPPED, {}, one);
    const calls = join(one.git, "bionic-3/calls");
    for (const name of EVENT_NAMES) {
      const given = handedOver(name, SAMPLES[name]);
      expect<unknown>([name, await claude.send(name, given, "toolu_by_claude")]).toEqual([name, { text: containing("this is no tool"), failed: true }]);
      const { ran, result } = await claude.call(`${OWN_TOOL}${name}`, given);
      expect([ran, result]).toEqual([false, { text: `No such tool available: ${OWN_TOOL}${name}`, failed: true }]);
    }
    expect(existsSync(calls)).toBe(false);
    for (const name of EVENT_NAMES) expect([name, (await claude.send(name, handedOver(name, SAMPLES[name]), null)).failed]).toEqual([name, false]);
    expect(existsSync(calls)).toBe(true);
  });
});
