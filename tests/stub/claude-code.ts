// A stub of Claude Code, for tests that go from end to end. It has two entries: "this event happened" and "Claude calls this tool". It
// reads the plugin's declaration and its list of events and nothing else of bionic, starts the core as the declaration says, picks the
// listed entries by Claude Code's matcher rules, and does with their answers, their failures and their late answers what Claude Code
// does. So a guardrail the plugin does not list is not asked, and the test that needs it fails. It is a model: what it does is read in
// the documentation or was seen on Claude Code 2.1.358, and where neither says it, the comment does.
import { randomUUID } from "node:crypto";
import { join } from "node:path";
import { type Decision, readAnswer, type Said, SAID_NOTHING } from "./answer.ts";
import { type Core, coreOf, type Env, type Reply, type Tool } from "./core.ts";
import { AT_LAUNCH, type EventKind, EVENTS, matches } from "./events.ts";
import { filled } from "./filling.ts";
import { isList, isObject, isText, type Members } from "./json.ts";
import { type Entry, readPlugin } from "./plugin.ts";

export interface Setting {
  /** The plugin's folder. */
  readonly plugin: string;
  /** The folder the session works in. */
  readonly project: string;
  /** The session's id, which its events carry. */
  readonly session?: string;
  /** The session's id as the core's environment has it, which is another one in a session that was continued or cleared. */
  readonly coreSession?: string;
  readonly mode?: "default" | "plan" | "acceptEdits" | "auto" | "dontAsk" | "bypassPermissions";
  /** Claude Code's own version, as it tells the core. */
  readonly version?: string;
  /** What the core's environment holds beside the test's own, or in place of it. An undefined name is left out. */
  readonly env?: Env;
  /** Members every event of the session carries beside the common ones. */
  readonly members?: Members;
}

/** What the picked entries made of an event, joined. */
export interface Heard {
  /** Each entry that was picked, in the list's order, by the tool it calls. As a session starts an entry is picked and not asked. */
  readonly entries: readonly { readonly tool: string; readonly came: "answer" | "failure" | "late" | "not-asked" }[];
  /** "none" leaves it to Claude Code. "refused" is a call that does not run, a prompt that is not sent, and a turn that may not end. */
  readonly decision: Decision;
  /** The reasons given for that decision. */
  readonly reasons: readonly string[];
  readonly context: readonly string[];
  readonly notices: readonly string[];
  readonly input: Members | null;
}

/** How a tool's work ends, and so which event follows it. */
export type Ending =
  | { readonly ends: "passed"; readonly response: unknown; readonly text: string }
  | { readonly ends: "failed"; readonly error: string; readonly interrupted: boolean }
  /** Claude Code itself refused the call after the event before it. */
  | { readonly ends: "unreported"; readonly text: string };

const shellReport = (stdout: string, stderr = "", more: Members = {}): Members => ({ stdout, stderr, interrupted: false, isImage: false, noOutputExpected: false, ...more });
const beside = (): Members => {
  const id = `b${randomUUID().slice(0, 8)}`;
  return { backgroundTaskId: id, backgroundOutputPath: `/tmp/claude/tasks/${id}.output` };
};
/** The ways a shell call ends. */
export const shell = {
  passed: (stdout: string, stderr = ""): Ending => ({ ends: "passed", response: shellReport(stdout, stderr), text: stdout }),
  /** With an exit code of 128 or more it stands for a command that ran out its time limit, which no trial has shown. */
  failed: (code: number, output = ""): Ending => {
    if (!Number.isInteger(code) || code < 1 || code > 255) throw new Error(`no exit code of a command that failed: ${code}`);
    return { ends: "failed", error: `Exit code ${code}${output === "" ? "" : `\n${output}`}`, interrupted: false };
  },
  /** The mark is documented. What the error's text is beside it, no trial has shown. */
  interrupted: (): Ending => ({ ends: "failed", error: "The command was interrupted.", interrupted: true }),
  /** A command begun in the foreground that went on in the background. That its report has this form, no trial has shown. */
  wentOn: (stdout = ""): Ending => ({ ends: "passed", response: shellReport(stdout, "", beside()), text: stdout }),
  /** A report that is marked interrupted, which no trial has shown. */
  cutOff: (stdout = ""): Ending => ({ ends: "passed", response: shellReport(stdout, "", { interrupted: true }), text: stdout }),
  unreported: (text: string): Ending => ({ ends: "unreported", text }),
} as const;

export interface How {
  /**
   * What the tool does, once it may: it is given the input that stands in the end, and the call's id. Left out, it passes and prints
   * nothing. A tool of the plugin's own is done by the core, and this is not asked.
   */
  readonly runs?: (input: Members, id: string) => Ending | Promise<Ending>;
  /** What another hook puts in the place of the input. The events before the call see the input as Claude typed it. */
  readonly rewritten?: Members;
  /** Whether a rule of Claude Code's own asks before this call. */
  readonly needsPermission?: boolean;
  /** Who answers a question. Where nobody does, as in print mode, the answer is no. */
  readonly answers?: "person-yes" | "person-no" | "another-hook";
}
/** What Claude reads as the tool's result. */
export interface Result {
  readonly text: string;
  readonly failed: boolean;
}
export interface Called {
  readonly id: string;
  readonly before: Heard;
  /** Null where no permission was requested. */
  readonly asked: Heard | null;
  readonly ran: boolean;
  readonly result: Result;
  /** Null where no event followed. */
  readonly after: Heard | null;
}

export interface End extends Heard {
  /** Whether the turn goes on. Added context keeps it going as a block does. */
  readonly held: boolean;
  /** The event as it was sent. */
  readonly sent: Members;
}
export interface Started {
  readonly call: Called;
  /** Null where the agent did not start. */
  readonly id: string | null;
  readonly start: Heard | null;
  /** Each end of the agent's: more than one where it was held. It settles when the agent is done. */
  readonly ends: Promise<readonly End[]>;
}
/** An agent's work: it is given what it was told when it was held, and gives its last message, or null for an end without the field. */
export type Work = (agent: Caller, held: readonly string[]) => Promise<string | null>;

/** Whoever calls a tool: the main thread of the session, or one of its agents. */
export interface Caller {
  readonly call: (tool: string, input: Members, how?: How) => Promise<Called>;
  /** A call of the tool `Agent`. One with `run_in_background` is answered at the agent's launch, and any other at its end. */
  readonly startAgent: (input: Members, work: Work, how?: Omit<How, "runs">) => Promise<Started>;
}
export interface ClaudeCode extends Caller {
  readonly session: string;
  /** The tools of the plugin's own that Claude is offered. */
  readonly tools: () => Promise<readonly Tool[]>;
  /** An event, with the value of the field its matcher is held against, or null where it has none, and the rest of its input. */
  readonly happened: (event: EventKind, value: string | null, more: Members) => Promise<Heard>;
  /** The end of the main thread's turn, in each of the forms it can have. A lost one is not sent, and gives null. */
  readonly turnEnds: (how: { readonly said: string } | "without-the-message" | "lost", more?: Members) => Promise<End | null>;
  /**
   * A call put to the core with no event before it, by the core's own name of the tool and whether Claude is offered it or not. With an
   * id it is as Claude would send it, and with none as a hook that is declared elsewhere does.
   */
  readonly send: (tool: string, input: Members, id: string | null) => Promise<Result>;
  /** Ends the core's process as a crash does. It is started again when it is next needed. */
  readonly endCore: () => Promise<void>;
  /** What the core printed that is no message of the protocol. */
  readonly printed: () => string;
  /** The end of the session, which ends the core. */
  readonly close: () => Promise<void>;
  readonly [Symbol.asyncDispose]: () => Promise<void>;
}

const NOTHING: Heard = { entries: [], decision: "none", reasons: [], context: [], notices: [], input: null };
const STRICTEST: readonly Decision[] = ["refused", "asked", "allowed", "none"];

/** The texts of a tool's result. */
const textsOf = (result: Members): readonly string[] => {
  const { content } = result;
  return isList(content) ? content.flatMap((one) => (isObject(one) && isText(one["text"]) ? [one["text"]] : [])) : [];
};
/** A random id in the form Claude Code gives its tool calls and its agents. */
const hex = (length: number): string => `${randomUUID()}${randomUUID()}`.replaceAll("-", "").slice(0, length);

export function claudeCode(setting: Setting): ClaudeCode {
  const { plugin: folder, project, session = randomUUID(), coreSession = session, mode = "default", version = "2.1.358", members = {} } = setting;
  const plugin = readPlugin(folder);
  const home = process.env["CLAUDE_CONFIG_DIR"] ?? join(process.env["HOME"] ?? "/", ".claude");
  const env = Object.fromEntries(Object.entries({
    ...process.env, CLAUDE_PLUGIN_ROOT: folder, CLAUDE_PLUGIN_DATA: join(home, "plugins/data", `${plugin.name}-inline`), CLAUDE_PROJECT_DIR: project,
    CLAUDE_CODE_SESSION_ID: coreSession, AI_AGENT: `claude-code_${version.replaceAll(".", "-")}_harness`, ...setting.env,
  }).filter(([, value]) => value !== undefined));
  const cores = new Map(plugin.servers.map((server) => [server, coreOf(server, { env, folder: project, version })]));
  const coreNamed = (name: string): Core | undefined => [...cores.values()].find((core) => core.name === name);
  const transcripts = join(home, "projects/stub");
  /** Whether the turn goes on because its end was held. */
  let wasHeld = false;

  // ---- an event

  /** What one entry makes of an event. Where it gives no usable answer, it says nothing, or blocks by the words Claude Code was seen to use. */
  async function ask(entry: Entry, sent: Members): Promise<{ readonly came: "answer" | "failure" | "late"; readonly said: Said }> {
    const given = filled(entry.input, sent);
    const reply: Reply = await (coreNamed(entry.server)?.call(entry.tool, isObject(given) ? given : {}, { seconds: entry.seconds }) ?? Promise.resolve({ came: "no-server" }));
    if (reply.came === "result" && reply.result["isError"] !== true) {
      const texts = textsOf(reply.result);
      const said = texts.length > 1 ? null : readAnswer(entry.event, texts[0] ?? "");
      if (said !== null) return { came: "answer", said };
    }
    const came = reply.came === "late" ? "late" : "failure";
    if (!entry.closed || !EVENTS[entry.event].failureBlocks) return { came, said: SAID_NOTHING };
    const reason = `[${entry.server}/${entry.tool}]: ${came === "late" ? "timed out" : "failed"}; blocking because onFailure is "block" and the hook got no usable answer from its MCP server. The user needs to fix the cause (in a session, /mcp shows the server's state) or ask whoever manages the hook; Claude should not change the hook or work around it.`;
    return { came, said: { ...SAID_NOTHING, decision: "refused", reason } };
  }

  async function report(event: EventKind, more: Members): Promise<Heard & { readonly sent: Members }> {
    const { matched, tellsMode } = EVENTS[event];
    const sent: Members = {
      session_id: session, transcript_path: join(transcripts, `${session}.jsonl`), cwd: project, ...(tellsMode ? { permission_mode: mode } : {}), ...members, ...more, hook_event_name: event,
    };
    if (event === "UserPromptSubmit") wasHeld = false;

    const value = matched === null ? null : String(sent[matched]);
    const input = sent["tool_input"];
    const command = value === "Monitor" && isObject(input) && (event === "PreToolUse" || event === "PermissionRequest") ? input["command"] : undefined;
    // A command of Monitor is shown to an entry for Bash as a call of Bash, and what that entry would change has no effect.
    const asBash = command === undefined ? null : { ...sent, tool_name: "Bash", tool_input: { command } };
    const picked = plugin.entries.filter((entry) => entry.event === event).flatMap((entry) =>
      value === null || matches(entry.matcher, value) ? [{ entry, as: sent }] : asBash !== null && matches(entry.matcher, "Bash") ? [{ entry, as: asBash }] : []);
    if (event === "SessionStart" && AT_LAUNCH.includes(value ?? "")) return { ...NOTHING, sent, entries: picked.map(({ entry }) => ({ tool: entry.tool, came: "not-asked" })) };

    const all = await Promise.all(picked.map(async ({ entry, as }) => {
      const { came, said } = await ask(entry, as);
      return { tool: entry.tool, came, said: as === sent ? said : { ...said, input: null, ...(said.decision === "allowed" ? { decision: "none" as const } : {}) } };
    }));
    const said = all.map((one) => one.said);
    const decision = STRICTEST.find((one) => said.some((each) => each.decision === one)) ?? "none";
    const changed = said.flatMap((one): readonly Members[] => (one.input === null ? [] : [one.input]));
    if (changed.length > 1) throw new Error("the stub does not model two entries that change one call");
    return {
      sent, decision, entries: all.map(({ tool, came }) => ({ tool, came })),
      reasons: decision === "none" ? [] : said.flatMap((one) => (one.decision === decision ? (one.reason ?? []) : [])),
      context: said.flatMap((one) => one.context ?? []), notices: said.flatMap((one) => one.notice ?? []),
      input: decision === "refused" ? null : (changed[0] ?? null),
    };
  }
  const heardOf = ({ sent: _, ...heard }: Heard & { readonly sent: Members }): Heard => heard;
  const happened: ClaudeCode["happened"] = async (event, value, more) => {
    const { matched } = EVENTS[event];
    if (matched === null && value !== null) throw new Error(`${event} has no field a matcher is held against`);
    if (matched !== null && value === null) throw new Error(`${event} is matched on ${matched}, and no value was given`);
    return heardOf(await report(event, { ...more, ...(matched === null ? {} : { [matched]: value }) }));
  };
  async function ending(event: "Stop" | "SubagentStop", said: string | null, isHeld: boolean, more: Members): Promise<End> {
    const heard = await report(event, { stop_hook_active: isHeld, ...(said === null ? {} : { last_assistant_message: said }), background_tasks: [], session_crons: [], ...more });
    return { ...heard, held: heard.decision === "refused" || heard.context.length > 0 };
  }

  // ---- a call

  /** The question before a call, and its answer: null is a yes. */
  async function question(tool: string, input: Members, common: Members, before: Heard, { needsPermission = false, answers }: How): Promise<{ readonly asked: Heard | null; readonly no: string | null }> {
    const isPlugins = before.decision === "asked";
    if (!isPlugins && (!needsPermission || before.decision === "allowed" || mode === "auto" || mode === "bypassPermissions")) return { asked: null, no: null };
    const isPerson = answers === "person-yes" || answers === "person-no";
    // A question of the plugin's own is for a person, and without one no other hook and no mode answers it. That a permission is
    // requested where there is one, no trial has shown.
    if (isPlugins && !isPerson) return { asked: null, no: before.reasons.join("\n") };

    const asked = await happened("PermissionRequest", tool, { ...common, tool_input: input });
    if (asked.decision === "refused") return { asked, no: asked.reasons.join("\n") };
    if (asked.decision === "allowed" || answers === "another-hook") return { asked, no: null };
    if (!isPlugins && mode === "dontAsk") return { asked, no: `Permission to use ${tool} has been denied because Claude Code is running in don't ask mode.` };
    if (answers === "person-yes") return { asked, no: null };
    return { asked, no: isPerson ? "The user doesn't want to proceed with this tool use. The tool use was rejected." : `Claude requested permissions to use ${tool}, but you haven't granted it yet.` };
  }

  /** What the core makes of a call of its own tool. */
  async function done(core: Core, tool: string, input: Members, id: string | null): Promise<Ending> {
    const reply = await core.call(tool, input, id === null ? {} : { id });
    if (reply.came !== "result") {
      const error = { error: () => `MCP error: ${reply.came === "error" ? reply.message : ""}`, "no-server": () => `MCP server "${core.name}" is not connected`, "cut-off": () => "Connection closed", late: () => "Request timed out" }[reply.came]();
      return { ends: "failed", error, interrupted: false };
    }
    const text = textsOf(reply.result).join("\n");
    return reply.result["isError"] === true ? { ends: "failed", error: text, interrupted: false } : { ends: "passed", response: reply.result["content"], text };
  }
  const resultOf = (ended: Ending): Result => (ended.ends === "failed" ? { text: ended.error, failed: true } : { text: ended.text, failed: ended.ends === "unreported" });

  function callerOf(agent: { readonly agent_id: string; readonly agent_type: string } | null): Caller {
    const call: Caller["call"] = async (tool, typed, how = {}) => {
      const id = `toolu_${hex(24)}`;
      const not = (text: string, before: Heard, asked: Heard | null = null): Called => ({ id, before, asked, ran: false, result: { text, failed: true }, after: null });
      const owner = [...cores].find(([{ prefix }]) => tool.startsWith(prefix));
      if (owner !== undefined && !(await owner[1].tools()).some(({ name }) => name === tool)) return not(`No such tool available: ${tool}`, NOTHING);
      if (owner === undefined && tool.startsWith("mcp__")) return not(`No such tool available: ${tool}`, NOTHING);

      const common = { ...agent, ...(owner === undefined ? {} : { mcp_server: { name: owner[0].name, source: "plugin" } }) };
      const before = await happened("PreToolUse", tool, { ...common, tool_input: typed, tool_use_id: id });
      if (before.decision === "refused") return not(`PreToolUse:${tool} hook error: ${before.reasons.join("\n")}`, before);
      const input = how.rewritten ?? before.input ?? typed;
      const { asked, no } = await question(tool, input, common, before, how);
      if (no !== null) return not(no, before, asked);

      const from = performance.now();
      const after = (ended: Ending): Promise<Heard | null> => {
        const rest = { ...common, tool_input: input, tool_use_id: id, duration_ms: Math.round(performance.now() - from) };
        if (ended.ends === "passed") return happened("PostToolUse", tool, { ...rest, tool_response: ended.response });
        if (ended.ends === "failed") return happened("PostToolUseFailure", tool, { ...rest, error: ended.error, is_interrupt: ended.interrupted });
        return Promise.resolve(null);
      };
      const works = async (): Promise<Ending> => (owner === undefined ? ((await how.runs?.(input, id)) ?? shell.passed("")) : done(owner[1], tool.slice(owner[0].prefix.length), input, id));
      if (tool === "Bash" && input["run_in_background"] === true) {
        // It is reported as it starts, and how it ends is told by no event.
        const begun: Ending = { ends: "passed", response: shellReport("", "", beside()), text: "Command running in background." };
        const heard = await after(begun);
        await works();
        return { id, before, asked, ran: true, result: resultOf(begun), after: heard };
      }
      const ended = await works();
      return { id, before, asked, ran: true, result: resultOf(ended), after: await after(ended) };
    };

    const startAgent: Caller["startAgent"] = async (input, work, how = {}) => {
      const type = isText(input["subagent_type"]) ? input["subagent_type"] : "general-purpose";
      let begun: { readonly id: string; readonly start: Heard; readonly ends: Promise<readonly End[]> } | null = null;
      const made = await call("Agent", input, {
        ...how,
        runs: async (given) => {
          const own = { agent_id: `a${hex(16)}`, agent_type: type };
          const start = await happened("SubagentStart", type, own);
          let last: string | null = null;
          const live = async (): Promise<readonly End[]> => {
            const ends: End[] = [];
            for (let told: readonly string[] = []; ;) {
              last = await work(callerOf(own), told);
              const end = await ending("SubagentStop", last, ends.length > 0, { ...own, agent_transcript_path: join(transcripts, session, "subagents", `agent-${own.agent_id}.jsonl`) });
              ends.push(end);
              if (!end.held) return ends;
              told = [...end.reasons, ...end.context];
            }
          };
          const ends = live();
          begun = { id: own.agent_id, start, ends };
          const common = { agentId: own.agent_id, prompt: given["prompt"] };
          if (given["run_in_background"] === true) return { ends: "passed", response: { ...common, status: "async_launched", isAsync: true, description: given["description"] }, text: "Async agent launched successfully." };
          await ends;
          const text = last ?? "";
          return { ends: "passed", response: { ...common, status: "completed", agentType: type, content: [{ type: "text", text }] }, text };
        },
      });
      return { call: made, ...(begun ?? { id: null, start: null, ends: Promise.resolve([]) }) };
    };
    return { call, startAgent };
  }

  const close = async (): Promise<void> => { await Promise.all([...cores.values()].map((core) => core.close())); };
  return {
    ...callerOf(null), session, happened, close, [Symbol.asyncDispose]: close,
    tools: async () => (await Promise.all([...cores.values()].map((core) => core.tools()))).flat(),
    turnEnds: async (how, more = {}) => {
      if (how === "lost") return null;
      const end = await ending("Stop", how === "without-the-message" ? null : how.said, wasHeld, more);
      wasHeld = end.held;
      return end;
    },
    send: async (tool, input, id) => {
      const [core, ...others] = cores.values();
      if (core === undefined || others.length > 0) throw new Error("the stub puts a call to the one server of a plugin that has one");
      return resultOf(await done(core, tool, input, id));
    },
    endCore: async () => { await Promise.all([...cores.values()].map((core) => core.kill())); },
    printed: () => [...cores.values()].map((core) => core.printed()).join(""),
  };
}
