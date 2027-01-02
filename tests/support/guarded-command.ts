// The world in which a shell command is put to the guardrail, through the stub and with the plugin as it ships but for the core's own
// measuring of the machine, which would end the quiet of this one: a project under git with a run at work, the session and its agents,
// and the worktrees of its tasks. Each test changes what its case turns on.
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { read, write } from "../../payload/ts/formats/format.ts";
import type { RunEntry } from "../../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { type TestRunEntry, testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { worktreeOwner } from "../../payload/ts/formats/records/worktree-owner.ts";
import { idOf } from "../formats/samples.ts";
import { planted, session as sessionWith, type World } from "../start/planted.ts";
import type { ClaudeCode, Heard } from "../stub/claude-code.ts";
import { MEASURES_NOTHING_ITSELF, quiet } from "./admission-record.ts";
import { git } from "./host.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf, SESSION } from "./recorded-session.ts";
import { at } from "./rule-cases.ts";
import { approvalOfPlan, beginRun, keepInRun, keepWorktree, planAt, put, repositoryWorld, RUN } from "./run-on-disk.ts";
import { valueOf } from "./value-of.ts";

export type Entry = RunEntry["entry"];

// ---- the world of a case

export interface Agent {
  readonly type: string;
  /** What its start was for. None where no entry was made for it. */
  readonly joined?: { readonly worktree?: string; readonly task?: string };
}
export interface Setting {
  /** No run is begun. */
  readonly noRun?: true;
  readonly head?: readonly string[];
  readonly tasks?: readonly string[];
  readonly run?: readonly Entry[];
  readonly step?: number;
  readonly configuration?: string;
  readonly unapproved?: true;
  readonly entries?: readonly SessionEntry["entry"][];
  readonly inactive?: true;
  readonly by?: Agent;
  /** The branch checked out. */
  readonly branch?: string;
  /** The worktrees there are, each with the agent and the task it is of. */
  readonly worktrees?: Readonly<Record<string, { readonly agent?: string; readonly task?: string }>>;
  readonly env?: Readonly<Record<string, string>>;
  readonly then?: (one: World) => void;
}
const TASKS = ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T2 | 5 | verify | Walk round it | T1 | 30 | - | b.ts | - |"];
const planText = (base: string, { head = [], tasks = TASKS }: Setting): string => [
  "---", "canonical_sdlc_version: 15", "scale: wave", "rigor: double", "working-branch: work", "integration-branch: trunk", `base-sha: ${base}`, ...head, "---", "## Tasks", "",
  "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |", ...tasks, "",
].join("\n");
export const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } as const;
export const TESTS = "sh all-tests.sh";
export const headOf = (folder: string) => idOf("commit", git(folder, "rev-parse", "HEAD"));

export function worldOf(setting: Setting): World {
  const one = repositoryWorld();
  const { project } = one;
  git(project, "checkout", "-q", "-b", "work");
  put(join(project, ".bionic/config.yaml"), setting.configuration ?? `regression-command: ${TESTS}\n`);
  if (setting.noRun !== true) {
    beginRun(one, at(0), planText(headOf(project), setting));
    keepInRun(one, at(1), [...(setting.unapproved === true ? [] : approvalOfPlan(one)), { kind: "step-taken", step: setting.step ?? 4 }, ...(setting.run ?? [])]);
  }
  for (const [name, { agent = null, task = null }] of Object.entries(setting.worktrees ?? {})) {
    const path = keepWorktree(one, name, agent, at(1));
    if (task !== null) put(keptAt(one, worktreeOwner.place, { worktree: name }), write(worktreeOwner, {
      at: at(1), core: CORE, session: idOf("session", SESSION), call: null, override: null, run: idOf("run", RUN), task: idOf("task", task), agentName: agent, path, branch: `wt/${name}`, base: headOf(path),
    }));
  }
  const { by } = setting;
  const run = setting.noRun === true ? null : idOf("run", RUN);
  keepLines(one, [
    ...(setting.inactive === true ? [] : [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" })]),
    ...(run === null ? [] : [lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run })]),
    ...(by?.joined === undefined ? [] : [lineOf(at(1), {
      kind: "agent-started", agentCall: idOf("tool-call", "toolu_start"), name: "digger", role: by.type, run, brief: null,
      task: by.joined.task === undefined ? null : idOf("task", by.joined.task), worktree: by.joined.worktree === undefined ? null : idOf("worktree", by.joined.worktree),
    })]),
    ...(setting.entries ?? []).map((entry) => lineOf(at(2), entry)),
  ]);
  if (by?.joined !== undefined) keepJoin(one, "toolu_start", "a1", at(1));
  if (setting.branch !== undefined) git(project, "checkout", "-q", "-B", setting.branch);
  quiet(one);
  setting.then?.(one);
  return one;
}
export interface Typed {
  readonly folder?: string;
  readonly background?: boolean;
  readonly timeout?: number;
  readonly tool?: "Bash" | "Monitor";
  readonly call?: string;
}
let plugin: string | null = null;
export const open = (one: World, { env = {} }: Setting = {}): ClaudeCode => sessionWith(plugin ??= planted(MEASURES_NOTHING_ITSELF), { session: SESSION, env }, one);
/** What the guardrail says of a command, which nothing then runs. */
export const heardOf = (claude: ClaudeCode, one: World, command: string, { by }: Setting = {}, { folder = one.project, background, timeout, tool = "Bash", call = "toolu_1" }: Typed = {}): Promise<Heard> =>
  claude.happened("PreToolUse", tool, {
    cwd: folder, tool_use_id: call, tool_input: { command, ...(background === undefined ? {} : { run_in_background: background }), ...(timeout === undefined ? {} : { timeout }) },
    ...(by === undefined ? {} : { agent_id: "a1", agent_type: by.type }),
  });
export type Command = string | ((one: World) => string);
export async function saidOf(command: Command, setting: Setting = {}, typed: Typed | ((one: World) => Typed) = {}): Promise<{ readonly one: World; readonly heard: Heard }> {
  const one = worldOf(setting);
  await using claude = open(one, setting);
  return { one, heard: await heardOf(claude, one, typeof command === "string" ? command : command(one), setting, typeof typed === "function" ? typed(one) : typed) };
}

export function kept<const Kind extends SessionEntry["entry"]["kind"]>(one: World, kind: Kind): readonly Extract<SessionEntry["entry"], { readonly kind: Kind }>[] {
  const { entries } = valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }))) }));
  const isOfKind = (entry: SessionEntry["entry"]): entry is Extract<SessionEntry["entry"], { readonly kind: Kind }> => entry.kind === kind;
  return entries.map(({ entry }) => entry).filter(isOfKind);
}
export function testEntries(one: World, worktree: string): readonly TestRunEntry[] {
  const path = keptAt(one, testRuns.place, { worktree });
  return existsSync(path) ? valueOf(read(testRuns, { ok: true, value: new Uint8Array(readFileSync(path)) })).entries : [];
}
