// A project in which two runs are open, each with its own orchestrator session and its own agents, for a test of who calls a tool and
// for which run.
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import type { Timestamp } from "../../payload/ts/core/time.ts";
import type { MayCall } from "../../payload/ts/domain/permissions/types.ts";
import { renderedDocument } from "../../payload/ts/formats/documents/rendered-document.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import type { RunEntry } from "../../payload/ts/formats/records/run-record.ts";
import type { SessionEntry } from "../../payload/ts/formats/records/session-record.ts";
import { toolCall, type ToolCallFile } from "../../payload/ts/formats/records/tool-call.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import type { Form } from "../../payload/ts/tool-calls/arguments.ts";
import type { ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, type World, world } from "../start/planted.ts";
import type { ClaudeCode, Heard, Setting } from "../stub/claude-code.ts";
import { lineOf } from "../tool-table/offered.ts";
import { directedBy, keepRun } from "./recorded-run.ts";
import { keepJoin, keepLines, keptAt, lineOf as sessionLine } from "./recorded-session.ts";
import { at } from "./rule-cases.ts";
import { type Arguments, callIn } from "./sample-calls.ts";
import { valueOf } from "./value-of.ts";

export const PAYMENTS = "payments";
export const REFUNDS = "refunds";
/** The session that directs each of the two, and one that directs none. */
export const [OF_PAYMENTS, OF_REFUNDS, ALONE] = ["5f6c0d9e-1111-4222-8333-444455556666", "6a7d1e0f-1111-4222-8333-444455556666", "7b8e2f1a-1111-4222-8333-444455556666"] as const;
/** The handoff page of the first run, by its path from the project's folder. */
export const PAGE = "payments.handoff.md";
/** Puts a handoff page of this run there, or one that was written outside a run. */
export const keepPage = (where: World, run: string | null, page: string): void =>
  writeFileSync(join(where.project, page), write(renderedDocument, { head: { document: "handoff", run: run === null ? null : idOf("run", run) }, body: "# Handoff\n" }));
export const ROLES = ["implementor", "senior-implementor", "researcher", "test-runner", "auditor", "critic"] as const;

export interface Agent {
  readonly agent_id: string;
  readonly agent_type: string;
}
/** An agent no session started. */
export const FORGED: Agent = { agent_id: "a0000000000000000", agent_type: "bionic:implementor" };
/** The agent of this name in a session, which `keepAgent` puts there. */
const agentNamed = (name: string, type: string): Agent => ({ agent_id: `a${Buffer.from(name).toString("hex")}`, agent_type: type });

/** Puts an agent on a session's list, started for a task of a run and joined. */
export function keepAgent(where: World, of: string, { name, type, run, task }: { readonly name: string; readonly type: string; readonly run: string | null; readonly task: string | null }): Agent {
  const call = `toolu_${name}`;
  const agent = agentNamed(name, type);
  const started: SessionEntry["entry"] = {
    kind: "agent-started", agentCall: idOf("tool-call", call), name, role: type, run: run === null ? null : idOf("run", run), task: task === null ? null : idOf("task", task), worktree: null, brief: null,
  };
  keepLines(where, [sessionLine(at(1), started, of)], of);
  keepJoin(where, call, agent.agent_id, at(2));
  return agent;
}

/** Two runs with their plans, and a handoff page of the first. An agent of each role for the first run, by its role, and one of the second run that holds the same task's id. */
export interface TwoRuns {
  readonly where: World;
  readonly agents: readonly Agent[];
  readonly ofRefunds: Agent;
}
export function twoRuns(more: readonly (RunEntry["entry"] | readonly [Timestamp, RunEntry["entry"]])[] = []): TwoRuns {
  const where = world();
  for (const run of [PAYMENTS, REFUNDS]) writeFileSync(join(where.project, `${run}.plan.md`), `---\ntitle: ${run}\n---\n`);
  keepPage(where, PAYMENTS, PAGE);
  keepRun(where, PAYMENTS, { at: at(0), session: OF_PAYMENTS, entries: [directedBy(OF_PAYMENTS), ...more] });
  keepRun(where, REFUNDS, { at: at(0), session: OF_REFUNDS, entries: [directedBy(OF_REFUNDS)] });
  for (const [of, run] of [[OF_PAYMENTS, PAYMENTS], [OF_REFUNDS, REFUNDS]] as const) {
    keepLines(where, [sessionLine(at(0), { kind: "session-activated", page: "canonical-sdlc" }, of), sessionLine(at(0), { kind: "session-plan-set", plan: `${where.project}/${run}.plan.md`, run: idOf("run", run) }, of)], of);
  }
  const agents = ROLES.map((role, i) => keepAgent(where, OF_PAYMENTS, { name: role, type: `bionic:${role}`, run: PAYMENTS, task: `T${i + 1}` }));
  return { where, agents, ofRefunds: keepAgent(where, OF_REFUNDS, { name: "mender", type: "bionic:implementor", run: REFUNDS, task: "T1" }) };
}

// ---- the event before a call

/** A session of this world, by its id. */
export const inSession = (where: World, id: string, setting: Partial<Setting> = {}): ClaudeCode => session(SHIPPED, { session: id, ...setting }, where);

let calls = 0;
export interface Reported {
  readonly id: string;
  readonly heard: Heard;
}
/** The event before a call, and no call. */
export async function before(claude: ClaudeCode, tool: string, given: Arguments, agent: Agent | null = null): Promise<Reported> {
  const id = `toolu_before_${calls += 1}`;
  return { id, heard: await claude.happened("PreToolUse", `${OWN_TOOL}${tool}`, { tool_input: given, tool_use_id: id, ...agent }) };
}
/** What the event left under the call's id, and null where it left nothing. */
export function left(where: World, id: string): ToolCallFile | null {
  const path = keptAt(where, toolCall.place, { "tool-call": id });
  if (!existsSync(path)) return null;
  const file = valueOf(read(toolCall, { ok: true, value: new Uint8Array(readFileSync(path)) }));
  return file.found ? file.value : null;
}
/** A call in this form. A run it names, or has a page of, is the first of the two. */
export const madeIn = (form: Form, which: "every" | "needed"): Arguments => {
  const given = callIn(form, which);
  return { ...given, ...(Object.hasOwn(given, "run") ? { run: PAYMENTS } : {}), ...(Object.hasOwn(given, "handoff") ? { handoff: PAGE } : {}) };
};
/** A call of the tool with what it needs and nothing more, which directs nothing where the tool has such a form. */
export const plainCall = (name: ToolName): Arguments => madeIn(lineOf(name).forms[0] ?? {}, "needed");

/** The words in which a caller is turned away. */
export const turnedAway = (tool: ToolName, by: "agent" | "another-session" | "not-known" | "agent-not-recorded"): string => {
  const { mayCall } = lineOf(tool);
  const only = (who: MayCall): who is Exclude<MayCall, "anyone"> => who !== "anyone";
  if (!only(mayCall)) throw new Error(`${tool} is for anyone`);
  return wordingOfRule({ rule: "tool-is-for-its-caller", facts: { tool, only: mayCall, by } });
};
