// What Claude Code reports at a listed event, read into bionic's own values. This is the one file that knows the fields of an event and
// the arguments of Claude Code's tools. Every value of an entry's input arrives as text: an object as its JSON, and a field the event
// does not have as empty text. So empty text is read as "not there", and any other text that is not as it must be is refused, whatever
// the field: a damaged agent id taken for none would be the main thread's.
import type { AgentStartCall, BionicToolCall, Call, Requested, ShellReport } from "../core/calls.ts";
import { parseId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { answerEvent, type OnLate } from "../events/answering.ts";
import type { EndedCall, Fields } from "../events/fields.ts";
import type { Handlers } from "../events/handler.ts";
import { type EventResult, undecided } from "../events/event-result.ts";
import { type EventInput, type EventName, isEventName, TABLE } from "../events/table.ts";
import { absolutePath, fitted, isList, isObject, orNull } from "../formats/shape.ts";
import { wordingOfMessage } from "../messages/message.ts";
import type { Means } from "../operations/apply.ts";
import type { HeardSession } from "../operations/monitor-timers.ts";
import { calledTool } from "../tool-calls/called.ts";
import { TIME_LIMIT_FIELD, writeAnswer } from "./answers.ts";
import { type Answer, type IncomingCall, readJson } from "./protocol.ts";

/** bionic's tool server, by the name the plugin declares it under. Claude Code makes the names of its tools from it. */
export const SERVER = "core";
/** What Claude Code puts before the name of a tool of bionic's own. */
export const OWN_TOOL = `mcp__plugin_bionic_${SERVER}__`;

/** A failure says nothing of what it could not read, which comes from outside and may hold anything. */
type AsRead<Value> = Result<Value, unknown>;
const DAMAGED: AsRead<never> = failed("damaged");
type Members = Readonly<Record<string, unknown>>;

const textOrNull = (found: unknown): string | null => (typeof found === "string" && found !== "" ? found : null);
function objectIn(text: string): Members | null {
  const read = readJson(text);
  return read.ok && isObject(read.value) ? read.value : null;
}

// ---- the calls

type CallOf<Kind extends Call["kind"]> = Extract<Call, { readonly kind: Kind }>;

function shellCommand(command: unknown, background: boolean, limit: unknown): AsRead<CallOf<"shell-command">> {
  const text = textOrNull(command);
  return text === null ? DAMAGED : succeeded({ kind: "shell-command", command: { raw: text }, background, timeLimitMs: typeof limit === "number" ? limit : null });
}
function fileWrite(place: unknown, change: CallOf<"file-write">["change"] | null): AsRead<CallOf<"file-write">> {
  const path = textOrNull(place);
  return path === null || change === null ? DAMAGED : succeeded({ kind: "file-write", path, change });
}
function newAgent({ prompt, subagent_type: type, name, model, run_in_background: background }: Members): AsRead<AgentStartCall> {
  if (typeof prompt !== "string") return DAMAGED;
  return succeeded({
    kind: "agent-start", how: "new", agentType: textOrNull(type), name: textOrNull(name), model: textOrNull(model), brief: { raw: prompt }, background: background === true,
  });
}
/** A message is text, or an object of Claude Code's own protocol between agents, which is handed on as its JSON. */
function messageToAgent({ to, message }: Members): AsRead<AgentStartCall> {
  if (message === undefined) return DAMAGED;
  return succeeded({ kind: "agent-start", how: "message", recipient: textOrNull(to), message: { raw: typeof message === "string" ? message : JSON.stringify(message) } });
}

/** The tools of each of the five kinds of call, each with the reading of its arguments. Any other tool makes none of the five. */
const TOOLS: { readonly [Kind in Call["kind"]]: Readonly<Record<string, (input: Members) => AsRead<CallOf<Kind>>>> } = {
  "shell-command": {
    Bash: ({ command, run_in_background: background, [TIME_LIMIT_FIELD.Bash]: limit }) => shellCommand(command, background === true, limit),
    // It always runs beside the turn.
    Monitor: ({ command, [TIME_LIMIT_FIELD.Monitor]: limit }) => shellCommand(command, true, limit),
  },
  "file-write": {
    Write: ({ file_path: path, content }) => fileWrite(path, typeof content === "string" ? { how: "whole", content: { raw: content } } : null),
    Edit: ({ file_path: path, old_string: from, new_string: to, replace_all: every }) =>
      fileWrite(path, typeof from === "string" && typeof to === "string" ? { how: "replace", from: { raw: from }, to: { raw: to }, every: every === true } : null),
    NotebookEdit: ({ notebook_path: path }) => fileWrite(path, { how: "notebook-cell" }),
  },
  "agent-start": { Agent: newAgent, SendMessage: messageToAgent },
  "task-stop": { TaskStop: ({ task_id: target }) => succeeded({ kind: "task-stop", target: textOrNull(target) }) },
  "skill-start": {
    Skill: ({ skill, args }) => {
      const name = textOrNull(skill);
      return name === null ? DAMAGED : succeeded({ kind: "skill-start", skill: name, arguments: typeof args === "string" ? { raw: args } : null });
    },
  },
};
const KINDS = ["shell-command", "file-write", "agent-start", "task-stop", "skill-start"] as const satisfies readonly Call["kind"][];
/** The names of the tools that make a kind of call. */
export const toolsOf = (kind: Call["kind"]): readonly string[] => Object.keys(TOOLS[kind]);
const kindOf = (tool: string): Call["kind"] | null => KINDS.find((kind) => Object.hasOwn(TOOLS[kind], tool)) ?? null;

/** A call of one kind. It is damaged where the tool makes no such call. */
function callOf<Kind extends Call["kind"]>(kind: Kind, tool: string, input: string): AsRead<CallOf<Kind>> {
  const tools = TOOLS[kind];
  const read = Object.hasOwn(tools, tool) ? tools[tool] : undefined;
  const given = objectIn(input);
  return read === undefined || given === null ? DAMAGED : read(given);
}
function bionicCall(tool: string, input: string): AsRead<BionicToolCall> {
  const given = objectIn(input);
  return given === null || !tool.startsWith(OWN_TOOL) || tool === OWN_TOOL ? DAMAGED : succeeded({ tool: tool.slice(OWN_TOOL.length), arguments: given });
}

// ---- what was reported of a call, and what is asked

/** A command that runs on beside the turn has an id in the report. Only a report in the known form, with no id and of a command that was not cut off, is of a completed call. */
function shellReport(report: Members | null): ShellReport {
  if (report === null) return "unknown";
  const { stdout, stderr, interrupted, backgroundTaskId: beside } = report;
  if (textOrNull(beside) !== null || interrupted === true) return "not-completed";
  const known = typeof stdout === "string" && typeof stderr === "string" && interrupted === false && (beside === undefined || beside === null);
  return known ? "completed" : "unknown";
}
function endedCall(tool: string, input: string, response: string): AsRead<EndedCall> {
  const report = objectIn(response);
  const kind = kindOf(tool);
  if (kind === "shell-command") {
    const call = callOf(kind, tool, input);
    return call.ok ? succeeded({ of: kind, call: call.value, report: shellReport(report) }) : call;
  }
  if (kind === "file-write") {
    const call = callOf(kind, tool, input);
    const wrote = report?.["type"];
    return call.ok ? succeeded({ of: kind, call: call.value, newFile: wrote === "create" ? true : wrote === "update" ? false : null }) : call;
  }
  if (kind === "agent-start") {
    const call = callOf(kind, tool, input);
    // Claude Code spells it in one of two ways, by the kind of agent.
    const agent = parseId("agent", textOrNull(report?.["agentId"] ?? report?.["agent_id"]) ?? "");
    return call.ok ? succeeded({ of: kind, call: call.value, agent: agent.ok ? agent.value : null }) : call;
  }
  return succeeded({ of: "other" });
}

/** The tools that put something to the person themselves. */
const QUESTIONS: readonly string[] = ["AskUserQuestion", "ExitPlanMode"];
function requested(tool: string, input: string): AsRead<Requested> {
  if (tool === "") return DAMAGED;
  if (QUESTIONS.includes(tool)) return succeeded({ of: "question" });
  if (tool === "Read") {
    const path = textOrNull(objectIn(input)?.["file_path"]);
    return path === null ? DAMAGED : succeeded({ of: "file-read", path });
  }
  if (tool.startsWith(OWN_TOOL)) {
    const call = bionicCall(tool, input);
    return call.ok ? succeeded({ of: "bionic-tool", call: call.value }) : call;
  }
  const kind = kindOf(tool);
  if (kind === null) return succeeded({ of: "other", tool });
  const call = callOf(kind, tool, input);
  return call.ok ? succeeded({ of: "call", call: call.value }) : call;
}

/** The id of each task of a list, and null where it is no list of things that all have one. */
function idsIn(text: string): readonly string[] | null {
  const read = readJson(text);
  if (!read.ok || !isList(read.value)) return null;
  const ids = read.value.map((task) => (isObject(task) ? textOrNull(task["id"]) : null));
  const found = ids.filter((id) => id !== null);
  return found.length === ids.length ? found : null;
}

// ---- the fields

interface Reading<Value> {
  /** The fields of Claude Code's it is read from. An entry hands over these and no other. */
  readonly names: readonly string[];
  readonly read: (given: Members) => AsRead<Value>;
}
function from<const Name extends string, Value>(names: readonly Name[], read: (given: Readonly<Record<Name, string>>) => AsRead<Value>): Reading<Value> {
  const holdsAll = (given: Members): given is Readonly<Record<Name, string>> => names.every((name) => typeof given[name] === "string");
  return { names, read: (given) => (holdsAll(given) ? read(given) : DAMAGED) };
}
/** What one of a few words of Claude Code's means here. */
function meaning<Value>(words: Readonly<Record<string, Value>>, text: string): AsRead<Value> {
  const meant = Object.hasOwn(words, text) ? words[text] : undefined;
  return meant === undefined ? DAMAGED : succeeded(meant);
}
const pathOrNone = (text: string): AsRead<string | null> => fitted(orNull(absolutePath), text === "" ? null : text);
/** An agent's type is free text, and some of it is shown: one line, and no longer than a name. */
const isTypeName = (text: string): boolean => text.length <= 200 && !/\p{Cc}/u.test(text);
const ofCall = <Kind extends Call["kind"]>(kind: Kind): Reading<CallOf<Kind>> =>
  from(["tool_name", "tool_input"], ({ tool_name: tool, tool_input: input }) => callOf(kind, tool, input));

const FIELDS: { readonly [Name in keyof Fields]: Reading<Fields[Name]> } = {
  session: from(["session_id"], ({ session_id: id }) => parseId("session", id)),
  agent: from(["agent_id"], ({ agent_id: id }) => (id === "" ? succeeded(null) : parseId("agent", id))),
  agentType: from(["agent_type"], ({ agent_type: type }) => (type === "" ? succeeded(null) : isTypeName(type) ? succeeded(type) : DAMAGED)),
  folder: from(["cwd"], ({ cwd }) => fitted(absolutePath, cwd)),
  toolCall: from(["tool_use_id"], ({ tool_use_id: id }) => parseId("tool-call", id)),
  // In a mode bionic does not know, a question may still reach the person.
  permission: from(["permission_mode"], ({ permission_mode: mode }) =>
    mode === "" ? DAMAGED : succeeded(mode === "auto" ? "judged" : mode === "bypassPermissions" ? "never-asked" : "asked")),
  transcript: from(["transcript_path"], ({ transcript_path: path }) => pathOrNone(path)),
  scratch: from(["scratchpad_dir"], ({ scratchpad_dir: path }) => pathOrNone(path)),

  shellCommand: ofCall("shell-command"),
  fileWrite: ofCall("file-write"),
  agentStart: ofCall("agent-start"),
  taskStop: ofCall("task-stop"),
  skillStart: ofCall("skill-start"),
  bionicTool: from(["tool_name", "tool_input"], ({ tool_name: tool, tool_input: input }) => {
    const call = bionicCall(tool, input);
    const called = call.ok ? calledTool(call.value) : null;
    return called === null ? DAMAGED : succeeded(called);
  }),
  ended: from(["tool_name", "tool_input", "tool_response"], ({ tool_name: tool, tool_input: input, tool_response: response }) => endedCall(tool, input, response)),
  failure: from(["error", "is_interrupt"], ({ error, is_interrupt: mark }) => {
    const interrupted = meaning({ "": false, false: false, true: true }, mark);
    const code = /^Exit code (\d{1,3})(?:\n|$)/.exec(error)?.[1];
    return interrupted.ok ? succeeded({ interrupted: interrupted.value, exitCode: code === undefined ? null : Number(code) }) : interrupted;
  }),
  requested: from(["tool_name", "tool_input"], ({ tool_name: tool, tool_input: input }) => requested(tool, input)),

  prompt: from(["prompt"], ({ prompt }) => succeeded({ raw: prompt })),
  commandPage: from(["command_name", "command_args"], ({ command_name: name, command_args: words }) => (name === "" ? DAMAGED : succeeded({ name, arguments: { raw: words } }))),
  startedAgainAfter: from(["source"], ({ source }) => meaning({ clear: "clear", compact: "compaction" } as const, source)),
  heldBefore: from(["stop_hook_active"], ({ stop_hook_active: active }) => meaning({ false: false, true: true }, active)),
  lastMessage: from(["last_assistant_message"], ({ last_assistant_message: text }) => succeeded(text === "" ? null : { raw: text })),
  stillRunning: from(["background_tasks"], ({ background_tasks: tasks }) => succeeded(idsIn(tasks))),
};

/** The fields of Claude Code's an event's entry hands over, each once. */
export const namesOf = (name: EventName): readonly string[] => [...new Set(TABLE[name].fields.flatMap((field) => FIELDS[field].names))];

/** An event's input, or bionic's own name of the first field that is missing or damaged. */
export function readEvent<Name extends EventName>(name: Name, given: Members): Result<EventInput<Name>, { readonly field: string }> {
  const fields: readonly (keyof Fields)[] = TABLE[name].fields;
  const input: Record<string, unknown> = {};
  for (const field of fields) {
    const read = FIELDS[field].read(given);
    if (!read.ok) return failed({ field });
    input[field] = read.value;
  }
  const isWhole = (found: Members): found is EventInput<Name> => fields.every((field) => Object.hasOwn(found, field));
  if (!isWhole(input)) throw new Error("a field of the table was not read");
  return succeeded(input);
}

/** The session a listed event names, for whoever is at work between events. Null for any other call, and where the event's own reading refuses what it names. */
export function sessionHeard({ tool, id, arguments: given }: IncomingCall): HeardSession | null {
  if (id !== null || !isEventName(tool)) return null;
  const [session, agent, transcript] = [FIELDS.session.read(given), FIELDS.agent.read(given), FIELDS.transcript.read(given)];
  if (!session.ok) return null;
  // An event that is never an agent's has no such field.
  const isOfMain = agent.ok ? agent.value === null : !namesOf(tool).includes("agent_id");
  return { session: session.value, transcript: transcript.ok ? transcript.value : null, by: isOfMain ? "main-thread" : "agent" };
}

/**
 * The answer to a call of an event's entrance, and null where the call names no listed event. An entry of the plugin's list calls its
 * entrance with no tool call id, so a call that has one is Claude's, and no handler sees it.
 * `late` is told of each guardrail that refused because its time was over.
 */
export async function answerEntrance(call: IncomingCall, handlers: Handlers, means: Means, unwanted: AbortSignal, late: OnLate = () => {}): Promise<Answer | null> {
  const name = call.tool;
  if (!isEventName(name)) return null;
  if (call.id !== null) return { text: wordingOfMessage({ message: "event-entrance-called", facts: {} }), failed: true };
  const outcome = async <Name extends EventName>(one: Name): Promise<EventResult> => {
    const read = readEvent(one, call.arguments);
    if (!read.ok) return undecided(one, wordingOfMessage({ message: "event-unread", facts: { missing: read.error.field } }));
    return answerEvent(one, handlers[one], read.value, means, unwanted, late);
  };
  return { text: writeAnswer(name, await outcome(name), call.arguments), failed: false };
}
