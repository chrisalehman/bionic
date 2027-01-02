// The adapter to Claude Code: each field of a listed event read into a value of bionic's own, what is damaged refused there, and an
// answer written in Claude Code's fields.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { writeAnswer } from "../payload/ts/claude-code/answers.ts";
import { answerEntrance, readEvent, toolsOf } from "../payload/ts/claude-code/events-in.ts";
import { HANDLERS } from "../payload/ts/events/handlers.ts";
import { type EventResult, joined, NOTHING } from "../payload/ts/events/joining.ts";
import { EVENT_NAMES, type EventInput, type EventName, TABLE } from "../payload/ts/events/table.ts";
import { type Wording, wording } from "../payload/ts/messages/wording.ts";
import { saysBefore } from "../payload/ts/tool-calls/before.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { storeOf, world } from "./start/planted.ts";
import { handedOver, SAMPLES, type Sent } from "./support/listed-event.ts";
import { plantedProgram, refusals, SILENT } from "./support/planted-rules.ts";

const wanted = new AbortController().signal;
const means = { clock, store: await storeOf(world()) };
const TOOL_CALL = "toolu_01KvcV1JSZvaLQeRPCCXQqWu";
const SESSION = "5f6c0d9e-1111-4222-8333-444455556666";

/** The sample of an event with some of its members changed, or taken away where they are undefined. */
const sample = (name: EventName, changed: Sent = {}): Sent => ({ ...SAMPLES[name], ...changed });
/** What bionic reads of it, or the name of the field it cannot read. */
function read<Name extends EventName>(name: Name, changed: Sent = {}): EventInput<Name> | string {
  const input = readEvent(name, handedOver(name, sample(name, changed)));
  return input.ok ? input.value : input.error.field;
}
/** One field of what was read. */
function field<Name extends EventName, Field extends keyof EventInput<Name>>(name: Name, of: Field, changed: Sent = {}): EventInput<Name>[Field] {
  const input = readEvent(name, handedOver(name, sample(name, changed)));
  if (!input.ok) throw new Error(`${name} was not read: ${input.error.field}`);
  return input.value[of];
}
const call = (tool_name: string, tool_input: unknown): Sent => ({ tool_name, tool_input });

describe("FIELDS", () => {
  const core = { session: SESSION, agent: null, folder: "/work" };
  test("each of the seventeen events is read whole", () => {
    const inputs: { readonly [Name in EventName]: unknown } = {
      "before-shell-command": { ...core, agentType: null, toolCall: TOOL_CALL, shellCommand: { kind: "shell-command", command: { raw: "echo post-ok" }, background: false, timeLimitMs: null } },
      "before-file-write": { ...core, agentType: null, toolCall: TOOL_CALL, fileWrite: { kind: "file-write", path: "/work/a.txt", change: { how: "whole", content: { raw: "one\n" } } } },
      "before-agent-start": {
        ...core, agentType: null, toolCall: TOOL_CALL, transcript: "/home/p/.claude/projects/-work/5f6c.jsonl",
        agentStart: { kind: "agent-start", how: "new", agentType: "bionic:implementor", name: "T1", model: "opus", brief: { raw: "Build the row." }, background: true },
      },
      "before-task-stop": { ...core, toolCall: TOOL_CALL, transcript: "/home/p/.claude/projects/-work/5f6c.jsonl", taskStop: { kind: "task-stop", target: "b7x2k9" } },
      "before-skill": { ...core, toolCall: TOOL_CALL, skillStart: { kind: "skill-start", skill: "bionic:canonical-sdlc", arguments: { raw: "the plan" } } },
      "before-bionic-tool": { ...core, agentType: null, toolCall: TOOL_CALL, permission: "asked", bionicTool: { tool: "setup_doctor", arguments: { updates: true }, does: "Reports whether everything bionic needs is there and works.", shown: ["updates: true"], mayCall: "anyone", onlyReads: true, directs: false, typed: [], beforeQuestion: saysBefore } },
      "after-tool-call": { ...core, toolCall: TOOL_CALL, ended: { of: "shell-command", call: { kind: "shell-command", command: { raw: "echo post-ok" }, background: false, timeLimitMs: null }, report: "completed" } },
      "after-failed-shell-command": { ...core, toolCall: TOOL_CALL, shellCommand: { kind: "shell-command", command: { raw: "ls no-such-file.txt" }, background: false, timeLimitMs: null }, failure: { interrupted: false, exitCode: 1 } },
      "agent-start": { ...core, agent: "a1b2c3d4e5f6", agentType: "bionic:implementor" },
      "agent-start-task-pages": { ...core, agent: "a1b2c3d4e5f6", agentType: "bionic:implementor" },
      "agent-start-review-pages": { ...core, agent: "a1b2c3d4e5f6", agentType: "bionic:implementor" },
      "turn-end": { session: SESSION, folder: "/work", transcript: "/home/p/.claude/projects/-work/5f6c.jsonl", heldBefore: false, lastMessage: { raw: "OSPREY-7" }, stillRunning: [] },
      "agent-turn-end": { ...core, agent: "a1b2c3d4e5f6", agentType: "bionic:implementor", heldBefore: false },
      "prompt-submitted": { session: SESSION, agent: null, folder: "/work", prompt: { raw: "approve plan" } },
      "command-page-expanded": { session: SESSION, folder: "/work", commandPage: { name: "bionic:setup", arguments: { raw: "here" } } },
      "permission-request": { ...core, permission: "asked", scratch: null, requested: { of: "bionic-tool", call: { tool: "report_status", arguments: { run: "wave-1" } } } },
      "session-start-again": { session: SESSION, folder: "/work", startedAgainAfter: "compaction" },
    };
    for (const name of EVENT_NAMES) expect<unknown>([name, read(name)]).toEqual([name, inputs[name]]);
    for (const name of EVENT_NAMES) expect([name, Object.keys(read(name))]).toEqual([name, [...TABLE[name].fields]]);
  });

  test("the recipient of a message to an agent is read as the call gave it, and a call without one has none, and the call says whether the message is text", () => {
    const recipient = (input: Sent): unknown => {
      const start = field("before-agent-start", "agentStart", call("SendMessage", input));
      return start.how === "message" ? [start.recipient, start.message.raw, start.isText] : "no message";
    };
    expect(recipient({ to: "a1b2c3d4e5f6", message: "Go on." })).toEqual(["a1b2c3d4e5f6", "Go on.", true]);
    expect(recipient({ to: "the builder", message: "Go on." })).toEqual(["the builder", "Go on.", true]);
    expect(recipient({ message: "Go on." })).toEqual([null, "Go on.", true]);
    expect(recipient({ to: "", message: "Go on." })).toEqual([null, "Go on.", true]);
    expect(recipient({ to: 7, message: { type: "shutdown_request" } })).toEqual([null, "{\"type\":\"shutdown_request\"}", false]);
    // A text that is written like such an object is a text.
    expect(recipient({ to: "a1b2c3d4e5f6", message: "{\"type\":\"shutdown_request\"}" })).toEqual(["a1b2c3d4e5f6", "{\"type\":\"shutdown_request\"}", true]);
  });

  test("a shell call's time limit is a whole number of milliseconds or none, and the tool that watches names it its own way", () => {
    const shell = (input: Sent, tool = "Bash"): unknown => {
      const { background, timeLimitMs } = field("before-shell-command", "shellCommand", call(tool, { command: "ls", ...input }));
      return [background, timeLimitMs];
    };
    expect(shell({ timeout: 600000 })).toEqual([false, 600000]);
    expect(shell({})).toEqual([false, null]);
    expect(shell({ timeout: "600000", run_in_background: true })).toEqual([true, null]);
    expect(shell({ timeout_ms: 30000 }, "Monitor")).toEqual([true, 30000]);
    expect(shell({ timeout: 0 })).toEqual([false, 0]);
    for (const limit of [700000.5, -1, 1e21]) expect([limit, shell({ timeout: limit }), shell({ timeout_ms: limit }, "Monitor")]).toEqual([limit, [false, null], [true, null]]);
  });

  test("a report is of a completed call only in the form Claude Code is known to send, with nothing left running and not cut off", () => {
    const whole = { stdout: "", stderr: "", interrupted: false, isImage: false };
    const report = (tool_response: unknown): unknown => {
      const ended = field("after-tool-call", "ended", { tool_response });
      return ended.of === "shell-command" ? ended.report : ended.of;
    };
    expect(report(whole)).toBe("completed");
    expect(report({ ...whole, backgroundTaskId: "b7x2k9", backgroundOutputPath: "/tmp/o" })).toBe("not-completed");
    expect(report({ ...whole, interrupted: true })).toBe("not-completed");
    for (const unknown of [undefined, "post-ok", [], {}, { stdout: "post-ok" }, { ...whole, interrupted: undefined }, { ...whole, interrupted: "no" }]) expect(report(unknown)).toBe("unknown");
    // An id in a form nobody has seen may still be of a command that runs on.
    for (const backgroundTaskId of [7, "", {}, true]) expect(report({ ...whole, backgroundTaskId })).toBe("unknown");
    expect(report({ ...whole, backgroundTaskId: null })).toBe("completed");
  });

  test("a failed call yields the mark of an interruption, and the exit code where the error's first line is exactly that", () => {
    const failure = (error: string, mark: unknown = false): unknown => {
      const { interrupted, exitCode } = field("after-failed-shell-command", "failure", { error, is_interrupt: mark });
      return [exitCode, interrupted];
    };
    expect(failure("Exit code 1\nls: no-such-file.txt: No such file or directory")).toEqual([1, false]);
    expect(failure("Exit code 137\nkilled")).toEqual([137, false]);
    expect(failure("Exit code 2")).toEqual([2, false]);
    expect(failure("The user stopped it", true)).toEqual([null, true]);
    for (const other of ["", "Command timed out\nExit code 1", "Exit code 1 and more", "exit code 1", "Exit code"]) expect(failure(other, undefined)).toEqual([null, false]);
  });

  test("what a file's write did and which agent was started are read of their reports, and nothing is guessed", () => {
    const ended = (tool: string, input: unknown, tool_response: unknown): unknown => {
      const one = field("after-tool-call", "ended", { ...call(tool, input), tool_response });
      return one.of === "file-write" ? one.newFile : one.of === "agent-start" ? one.agent : one.of;
    };
    const write = { file_path: "/work/a", content: "" };
    expect([{ type: "create" }, { type: "update" }, { type: "other" }, undefined].map((report) => ended("Write", write, report))).toEqual([true, false, null, null]);
    const agent = { prompt: "Build." };
    expect([{ agentId: "a1" }, { agent_id: "a2" }, { agentId: "no id of ours" }, undefined].map((report) => ended("Agent", agent, report))).toEqual(["a1", "a2", null, null]);
    expect([ended("Read", { file_path: "/work/a" }, {}), ended("Skill", { skill: "x" }, {}), ended("mcp__plugin_bionic_core__report_status", {}, {})]).toEqual(["other", "other", "other"]);
  });

  test("each tool that writes a file yields its path and its change", () => {
    const write = (tool: string, input: unknown): unknown => field("before-file-write", "fileWrite", call(tool, input));
    expect(write("Edit", { file_path: "a", old_string: "x", new_string: "", replace_all: true })).toEqual({ kind: "file-write", path: "a", change: { how: "replace", from: { raw: "x" }, to: { raw: "" }, every: true } });
    expect(write("Edit", { file_path: "a", old_string: "x", new_string: "y" })).toMatchObject({ change: { every: false } });
    expect(write("NotebookEdit", { notebook_path: "/n.ipynb", new_source: "1" })).toEqual({ kind: "file-write", path: "/n.ipynb", change: { how: "notebook-cell" } });
  });

  test("the last message of a turn is read whole, a long one too, and a turn that gives none has none", () => {
    const long = `first\n${"many words, 7 of them: äöü \"quoted\" \\ and so on\n".repeat(20000)}last`;
    for (const text of ["OSPREY-7", " ", long]) expect(field("turn-end", "lastMessage", { last_assistant_message: text })?.raw === text).toBe(true);
    expect(field("turn-end", "lastMessage", { last_assistant_message: undefined })).toBeNull();
  });

  test("what still runs is a list of ids, and is not known where the event does not say or says it in another form", () => {
    const running = (background_tasks: unknown): unknown => field("turn-end", "stillRunning", { background_tasks });
    expect(running([{ id: "b1", type: "shell" }, { id: "b2" }])).toEqual(["b1", "b2"]);
    expect(running([])).toEqual([]);
    for (const unknown of [undefined, "none", {}, [{ id: "b1" }, { name: "b2" }], ["b1"]]) expect(running(unknown)).toBeNull();
  });

  test("whether questions reach the person is read of the mode, and an unknown mode is one in which they may", () => {
    const modes = ["auto", "bypassPermissions", "default", "plan", "acceptEdits", "dontAsk", "bubble", "one of next year's"];
    expect(modes.map((permission_mode) => field("before-bionic-tool", "permission", { permission_mode }))).toEqual(["judged", "never-asked", "asked", "asked", "asked", "asked", "asked", "asked"]);
  });

  test("a permission request says what it is for, by the tool's name and its input, since it carries no tool call id", () => {
    expect(SAMPLES["permission-request"]).not.toHaveProperty("tool_use_id");
    const asked = (tool: string, input: unknown): unknown => field("permission-request", "requested", call(tool, input));
    expect(asked("Bash", { command: "git push" })).toEqual({ of: "call", call: { kind: "shell-command", command: { raw: "git push" }, background: false, timeLimitMs: null } });
    expect(asked("Read", { file_path: "/work/a" })).toEqual({ of: "file-read", path: "/work/a" });
    expect(asked("ExitPlanMode", { plan: "x" })).toEqual({ of: "question" });
    expect(asked("WebFetch", { url: "x" })).toEqual({ of: "other", tool: "WebFetch" });
    // The same call, before it was asked about, yields the same value, so the two are matched by it.
    const same = call("mcp__plugin_bionic_core__report_status", { run: "wave-2" });
    const { tool, arguments: given } = field("before-bionic-tool", "bionicTool", same);
    expect(field("permission-request", "requested", same)).toEqual({ of: "bionic-tool", call: { tool, arguments: given } });
    expect(field("permission-request", "scratch", { scratchpad_dir: "/tmp/s" })).toBe("/tmp/s");
  });

  test("the four events that carry no tool call id are read and answered", async () => {
    const without = ["agent-turn-end", "permission-request", "command-page-expanded", "session-start-again"] as const;
    const reached: string[] = [];
    const handlers = {
      ...HANDLERS,
      "agent-turn-end": async ({ session }: EventInput<"agent-turn-end">) => { reached.push(session); return SILENT; },
      "command-page-expanded": async ({ session }: EventInput<"command-page-expanded">) => { reached.push(session); return SILENT; },
      "permission-request": async ({ session }: EventInput<"permission-request">) => { reached.push(session); return "allow" as const; },
      "session-start-again": async ({ session }: EventInput<"session-start-again">) => { reached.push(session); return SILENT; },
    };
    const said: unknown[] = [];
    for (const name of without) {
      const given = handedOver(name, SAMPLES[name]);
      expect(Object.keys(given)).not.toContain("tool_use_id");
      said.push((await answerEntrance({ tool: name, arguments: given, id: null }, handlers, means, wanted))?.text);
    }
    expect(reached).toEqual(without.map(() => SESSION));
    expect(said).toEqual(["{}", "{\"hookSpecificOutput\":{\"hookEventName\":\"PermissionRequest\",\"decision\":{\"behavior\":\"allow\"}}}", "{}", "{}"]);
  });

  test("the session is the one the event names, whatever the environment says", () => {
    const before = process.env["CLAUDE_CODE_SESSION_ID"];
    process.env["CLAUDE_CODE_SESSION_ID"] = "another-session";
    try {
      expect(EVENT_NAMES.map((name) => field(name, "session"))).toEqual(EVENT_NAMES.map(() => parsed(SESSION)));
    } finally {
      if (before === undefined) delete process.env["CLAUDE_CODE_SESSION_ID"];
      else process.env["CLAUDE_CODE_SESSION_ID"] = before;
    }
  });
});

/** The id as the type of an event's field has it. */
function parsed(id: string): EventInput<"turn-end">["session"] {
  const input = readEvent("turn-end", handedOver("turn-end", { ...SAMPLES["turn-end"], session_id: id }));
  if (!input.ok) throw new Error("the sample is damaged");
  return input.value.session;
}

describe("EDGE", () => {
  /** What a closed and an open event answer to what was handed over. */
  const answered = async (name: EventName, given: Readonly<Record<string, unknown>>): Promise<string> => (await answerEntrance({ tool: name, arguments: given, id: null }, HANDLERS, means, wanted))?.text ?? "no such event";

  test("with any one of its fields not handed over, or not as text, an event is not read, and its handler is not asked", async () => {
    let tried = 0;
    for (const name of EVENT_NAMES) {
      const whole = handedOver(name, SAMPLES[name]);
      expect([name, readEvent(name, whole).ok]).toEqual([name, true]);
      for (const member of Object.keys(whole)) {
        const { [member]: _, ...without } = whole;
        for (const given of [without, ...[null, 7, true, [], {}].map((value) => ({ ...whole, [member]: value }))]) {
          tried += 1;
          expect([name, member, readEvent(name, given).ok]).toEqual([name, member, false]);
          const text = await answered(name, given);
          expect([name, member, TABLE[name].closed ? text.includes("is missing or damaged") : text === "{}"]).toEqual([name, member, true]);
        }
      }
    }
    expect(tried).toBeGreaterThan(400);
  });

  test("a field that must be there is refused when it is empty, by its own name", () => {
    const empty = (name: EventName, member: string): unknown => read(name, { [member]: "" });
    expect(empty("before-shell-command", "session_id")).toBe("session");
    expect(empty("before-shell-command", "cwd")).toBe("folder");
    expect(empty("before-shell-command", "tool_use_id")).toBe("toolCall");
    expect(empty("before-shell-command", "tool_name")).toBe("shellCommand");
    expect(empty("before-shell-command", "tool_input")).toBe("shellCommand");
    expect(empty("before-bionic-tool", "permission_mode")).toBe("permission");
    expect(empty("permission-request", "tool_name")).toBe("requested");
    expect(empty("turn-end", "stop_hook_active")).toBe("heldBefore");
    expect(empty("session-start-again", "source")).toBe("startedAgainAfter");
    expect(empty("command-page-expanded", "command_name")).toBe("commandPage");
  });

  test("a damaged agent id is never taken for the main thread, and no id is a way out of a folder", () => {
    for (const agent_id of [" ", "../a", "a b", "a\n", "ä", "a".repeat(129)]) expect([agent_id, read("before-shell-command", { agent_id })]).toEqual([agent_id, "agent"]);
    for (const session_id of ["../../x", "a/b", ".", "a".repeat(129)]) expect([session_id, read("prompt-submitted", { session_id })]).toEqual([session_id, "session"]);
    expect(field("before-shell-command", "agent", { agent_id: undefined })).toBeNull();
    expect(read("before-shell-command", { tool_use_id: "toolu/1" })).toBe("toolCall");
  });

  test("a folder and a file of Claude Code's own are whole paths, and an agent's type is one short line", () => {
    for (const cwd of ["work", "./work", "/work\0/x"]) expect(read("prompt-submitted", { cwd })).toBe("folder");
    expect(read("turn-end", { transcript_path: "5f6c.jsonl" })).toBe("transcript");
    expect(field("turn-end", "transcript", { transcript_path: undefined })).toBeNull();
    expect(read("permission-request", { scratchpad_dir: "tmp" })).toBe("scratch");
    for (const agent_type of ["a\nb", "\u001b[2J", "x".repeat(201)]) expect(read("agent-start", { agent_type })).toBe("agentType");
    expect(field("agent-start", "agentType", { agent_type: "x".repeat(200) })).toBe("x".repeat(200));
  });

  test("a call's input that is no object, is nested without end, or lacks what the call is about, is refused", () => {
    const deep = `${"{\"a\":".repeat(200)}1${"}".repeat(200)}`;
    for (const tool_input of ["ls", "[]", "null", "7", "{", "{\"command\":\"ls\"", deep, {}, { command: "" }, { command: ["ls"] }]) expect(read("before-shell-command", { tool_input })).toBe("shellCommand");
    for (const input of [{ content: "x" }, { file_path: "", content: "x" }, { file_path: "/a" }, { file_path: "/a", content: 7 }]) expect(read("before-file-write", call("Write", input))).toBe("fileWrite");
    for (const input of [{ file_path: "/a", old_string: "x" }, { file_path: "/a", new_string: "x" }]) expect(read("before-file-write", call("Edit", input))).toBe("fileWrite");
    expect(read("before-file-write", call("NotebookEdit", { file_path: "/a" }))).toBe("fileWrite");
    expect(read("before-agent-start", call("Agent", { subagent_type: "x" }))).toBe("agentStart");
    expect(read("before-agent-start", call("SendMessage", { to: "x" }))).toBe("agentStart");
    expect(read("before-skill", call("Skill", { args: "x" }))).toBe("skillStart");
    expect(read("permission-request", call("Read", {}))).toBe("requested");
    expect(read("permission-request", call("Bash", {}))).toBe("requested");
  });

  test("a tool an event is not listed for is refused there, and a name of every object is no tool and no word", () => {
    for (const tool_name of ["Write", "toString", "constructor", "__proto__", "bash"]) expect(read("before-shell-command", { tool_name })).toBe("shellCommand");
    for (const tool_name of ["Bash", "mcp__plugin_bionic_core__", "mcp__plugin_other_core__report_status", "mcp__plugin_bionic_core__no_such-tool", "mcp__plugin_bionic_core__toString"]) expect(read("before-bionic-tool", { tool_name })).toBe("bionicTool");
    expect(read("session-start-again", { source: "constructor" })).toBe("startedAgainAfter");
    expect(read("turn-end", { stop_hook_active: "TRUE" })).toBe("heldBefore");
    expect(read("after-failed-shell-command", { is_interrupt: "perhaps" })).toBe("failure");
    const { arguments: given } = field("before-bionic-tool", "bionicTool", { tool_input: "{\"__proto__\":{\"run\":\"x\"}}" });
    expect([Object.keys(given), "run" in given, "toString" in given]).toEqual([["__proto__"], false, false]);
  });

  test("a refusal for what could not be read names bionic's own field and repeats nothing of what came in", async () => {
    const given = { ...handedOver("before-shell-command", SAMPLES["before-shell-command"]), agent_id: "a secret, perhaps" };
    const text = await answered("before-shell-command", given);
    expect(text).toContain(String.raw`\"agent\" is missing or damaged`);
    expect(text).not.toContain("secret");
    expect(await answered("prompt-submitted", {})).toBe("{}");
  });
});

describe("ANSWERS", () => {
  const words = (...all: readonly string[]): readonly Wording[] => all.map((one) => wording(one));
  const write = (name: EventName, outcome: Partial<EventResult>,changed: Sent = {}): unknown => JSON.parse(writeAnswer(name, { ...NOTHING, ...outcome }, handedOver(name, sample(name, changed)))) as unknown;
  const own = (hookEventName: string, more: Sent): unknown => ({ hookSpecificOutput: { hookEventName, ...more } });

  test("an answer that says nothing is exactly the empty object, for every event", () => {
    for (const name of EVENT_NAMES) expect(writeAnswer(name, NOTHING, {})).toBe("{}");
  });

  test("a refusal is written in the form its event has", () => {
    const refused = { decision: "refused", reasons: words("No.", "And no.") } as const;
    for (const name of ["before-shell-command", "before-file-write", "before-agent-start", "before-task-stop", "before-skill", "before-bionic-tool"] as const) {
      expect(write(name, refused)).toEqual(own("PreToolUse", { permissionDecision: "deny", permissionDecisionReason: "No.\n\nAnd no." }));
    }
    for (const name of ["turn-end", "agent-turn-end", "command-page-expanded"] as const) expect(write(name, refused)).toEqual({ decision: "block", reason: "No.\n\nAnd no." });
    expect(write("permission-request", refused)).toEqual(own("PermissionRequest", { decision: { behavior: "deny", message: "No.\n\nAnd no." } }));
  });

  test("a question, a yes, added context and a notice each have their own place", () => {
    expect(write("before-bionic-tool", { decision: "asked", reasons: words("May it?", "And this?"), context: words("Know this.") }))
      .toEqual(own("PreToolUse", { permissionDecision: "ask", permissionDecisionReason: "May it?\n\nAnd this?", additionalContext: "Know this." }));
    expect(write("permission-request", { decision: "allowed" })).toEqual(own("PermissionRequest", { decision: { behavior: "allow" } }));
    const events = { "after-tool-call": "PostToolUse", "after-failed-shell-command": "PostToolUseFailure", "agent-start": "SubagentStart", "prompt-submitted": "UserPromptSubmit", "session-start-again": "SessionStart", "turn-end": "Stop" } as const;
    for (const name of EVENT_NAMES) if (name in events) expect(write(name, { context: words("One.", "Two.") })).toMatchObject({ hookSpecificOutput: { hookEventName: Object.entries(events).find(([one]) => one === name)?.[1], additionalContext: "One.\n\nTwo." } });
    expect(write("prompt-submitted", { notice: wording("To the person.") })).toEqual({ systemMessage: "To the person." });
    expect(write("command-page-expanded", { decision: "refused", reasons: words("No."), context: words("Why.") })).toEqual({ decision: "block", reason: "No.", hookSpecificOutput: { hookEventName: "UserPromptExpansion", additionalContext: "Why." } });
  });

  test("an event that cannot carry a decision throws, and is not written without it", () => {
    for (const [name, decision] of [["prompt-submitted", "refused"], ["turn-end", "asked"], ["before-shell-command", "allowed"], ["permission-request", "asked"]] as const) {
      expect(() => write(name, { decision, reasons: words("No.") })).toThrow("cannot carry");
    }
  });

  test("a raised time limit is the call's input with that one member changed, and no decision beside it", () => {
    const tool_input = { command: "echo \"ä\" > a", description: "Say so", timeout: 1000, run_in_background: false, more: { kept: [1, null] } };
    expect(write("before-shell-command", joined({ ...SILENT, raisedTimeLimitMs: 600000 }), { tool_input })).toEqual(own("PreToolUse", { updatedInput: { ...tool_input, timeout: 600000 } }));
    const { timeout: _, ...without } = tool_input;
    expect(write("before-shell-command", joined({ ...SILENT, raisedTimeLimitMs: 600000 }), { tool_input: without })).toEqual(own("PreToolUse", { updatedInput: { ...without, timeout: 600000 } }));
    expect(writeAnswer("before-shell-command", joined(SILENT), handedOver("before-shell-command", sample("before-shell-command", { tool_input })))).toBe("{}");
  });

  test("a raised time limit stands in the field the call's own tool has for it, where it is read from too", () => {
    const raised = joined({ ...SILENT, raisedTimeLimitMs: 600000 });
    const fields = { Bash: "timeout", Monitor: "timeout_ms" };
    expect(Object.keys(fields)).toEqual([...toolsOf("shell-command")]);
    for (const [tool, member] of Object.entries(fields)) {
      const changed = { command: "ls", description: "List", [member]: 600000 };
      expect([tool, write("before-shell-command", raised, call(tool, { ...changed, [member]: 1000 }))]).toEqual([tool, own("PreToolUse", { updatedInput: changed })]);
      expect([tool, field("before-shell-command", "shellCommand", call(tool, changed)).timeLimitMs]).toEqual([tool, 600000]);
    }
    for (const tool of ["Write", "toString"]) expect(() => write("before-shell-command", raised, call(tool, { command: "ls" }))).toThrow("no time limit to raise");
  });

  test("joined with a refusal, a raised time limit is gone and the answer is the refusal", async () => {
    const { joined: join } = await plantedProgram();
    expect(write("before-shell-command", join({ ...SILENT, refusals: refusals("No."), raisedTimeLimitMs: 600000 }))).toEqual(own("PreToolUse", { permissionDecision: "deny", permissionDecisionReason: "No." }));
  });
});
