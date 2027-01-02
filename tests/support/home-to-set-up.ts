// A home for a test of setup, with Claude Code's folder, a project and a folder of programs, all made under the test's own temporary
// folder. Nothing of it is anyone's: each test hands it in as the place that is set up.
import { chmodSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { dependencyNames, isPlugin } from "../../payload/ts/domain/install/dependencies.ts";
import { directionFoundIn } from "../../payload/ts/domain/steps/direction.ts";
import { EVENT_NAMES } from "../../payload/ts/events/table.ts";
import type { Members } from "../../payload/ts/formats/others-object.ts";
import { wordingOfQuestions, wordingOfRule } from "../../payload/ts/messages/rule.ts";
import type { Harness } from "../../payload/ts/operations/machine-found.ts";
import { noAsker } from "../../payload/ts/operations/opinions.ts";
import { beforeSetup, runSetup, type SetupCalled } from "../../payload/ts/operations/tools/setup.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { readEnvironment } from "../../payload/ts/system/environment.ts";
import { worded } from "../../payload/ts/tool-calls/answering.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, storeOf, WITH_BUN, world } from "../start/planted.ts";
import type { ClaudeCode, Setting } from "../stub/claude-code.ts";
import type { Answer } from "./tool-answers.ts";
import { ALONE } from "./two-runs.ts";

export interface HomeToSetUp {
  readonly project: string;
  readonly git: string;
  readonly home: string;
  readonly claudeHome: string;
  readonly temp: string;
  /** The one folder of it that programs are looked for in. */
  readonly programs: string;
  readonly plugin: string;
}
/** A home with nothing in it that setup looks for. */
export function homeToSetUp(plugin = SHIPPED): HomeToSetUp {
  const { project, git, claudeHome } = world();
  const top = dirname(project);
  const [home, temp, programs] = [join(top, "home"), join(top, "temp"), join(top, "programs/bin")];
  for (const folder of [home, temp, programs]) mkdirSync(folder, { recursive: true });
  return { project, git, home, claudeHome, temp, programs, plugin };
}

export function put(path: string, text: string, mode = 0o600): void {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, text, { mode });
  chmodSync(path, mode);
}
export const putJson = (path: string, value: unknown): void => put(path, `${JSON.stringify(value, null, 2)}\n`);
export const textAt = (path: string): string | null => (existsSync(path) ? readFileSync(path, "utf8") : null);
export const jsonAt = (path: string): Members => JSON.parse(readFileSync(path, "utf8")) as Members;
/** A program that leaves a trace of every start, for a test that says that nobody starts it. */
export const putProgram = ({ programs }: HomeToSetUp, name: string): void => put(join(programs, name), `#!/bin/sh\necho "$0 $*" >> ${join(dirname(programs), "started")}\nexit 9\n`, 0o755);
/** What was started of those. */
export const startedOf = ({ programs }: HomeToSetUp): string | null => textAt(join(dirname(programs), "started"));

export interface PluginThere {
  readonly version?: string;
  readonly enabled?: boolean;
}
/** Puts plugins on Claude Code's list, each switched on unless it is said, beside what the settings hold. */
export function putPlugins({ claudeHome }: HomeToSetUp, plugins: Readonly<Record<string, PluginThere>>): void {
  const settings = join(claudeHome, "settings.json");
  const held = existsSync(settings) ? jsonAt(settings) : {};
  putJson(settings, { ...held, enabledPlugins: Object.fromEntries(Object.entries(plugins).map(([id, { enabled = true }]) => [id, enabled])) });
  putJson(join(claudeHome, "plugins/installed_plugins.json"), {
    version: 2, plugins: Object.fromEntries(Object.entries(plugins).map(([id, { version = "1.0.0" }]) => [id, [{ scope: "user", installPath: join(claudeHome, "plugins/cache", id, version), version }]])),
  });
}
/** bionic and the two it cannot do without, as an install of bionic leaves them. */
export const INSTALLED = { "bionic@bionic": { version: "3.0.0" }, "superpowers@bionic": { version: "6.3.0" }, "agent-skills@bionic": { version: "0.6.5" } } as const;
/** Everything setup looks for and does not write itself. git is the machine's own, for the core asks it. */
export function putEveryProgram(one: HomeToSetUp): void {
  const { programs, home, claudeHome } = one;
  for (const name of ["node", "pnpm", "gh", "jq", "rg", "uv", "docker", "aws", "perl", "npm", "notebooklm"]) putProgram(one, name);
  for (const name of ["@playwright/cli", "ccstatusline", "@pencil.dev/cli"]) putJson(join(dirname(programs), "lib/node_modules", name, "package.json"), { name });
  for (const name of ["notebooklm", "humanizer"]) put(join(claudeHome, "skills", name, "SKILL.md"), "# A skill\n");
  putJson(join(home, ".claude.json"), { mcpServers: { "chrome-devtools": {}, "context7": {} } });
  put(join(home, "Library/pnpm/store/v10/index.db"), "xx motion@12.0.0 xx");
  const more = dependencyNames.filter(isPlugin).filter((name) => !Object.hasOwn(INSTALLED, `${name}@bionic`));
  putPlugins(one, { ...INSTALLED, ...Object.fromEntries(more.map((name) => [`${name}@${name === "impeccable" ? "bionic" : "anthropic-agent-skills"}`, { version: "4.1.0" }])) });
}

/** The environment a session in this home has. Its programs are those of the home and the few the core itself is started by. */
export const environmentIn = ({ home, claudeHome, temp, programs }: HomeToSetUp): Readonly<Record<string, string>> =>
  ({ HOME: home, CLAUDE_CONFIG_DIR: claudeHome, TMPDIR: temp, SHELL: "/bin/zsh", PATH: [programs, WITH_BUN].join(":") });
export const sessionIn = (one: HomeToSetUp, setting: Partial<Setting> = {}): ClaudeCode => session(one.plugin, { ...setting, env: { ...environmentIn(one), ...setting.env } }, one);

// ---- a tool asked without a core in between, where a test hands it what a core would not

/** Does some work as a session in this home has it: with its environment and no other. */
export async function asSessionIn<T>(one: HomeToSetUp, work: () => Promise<T>): Promise<T> {
  const before = { ...process.env };
  Object.assign(process.env, environmentIn(one), { CLAUDE_PROJECT_DIR: one.project, CLAUDE_PLUGIN_ROOT: one.plugin });
  try {
    return await work();
  } finally {
    for (const name of Object.keys(process.env)) if (!Object.hasOwn(before, name)) delete process.env[name];
    Object.assign(process.env, before);
  }
}
const CLAUDE_CODE: Harness = { version: "2.1.358", events: EVENT_NAMES };
/** A call as it reaches the tool: with the principal's yes to the words they were shown, where they were shown any. */
export async function calledIn(one: HomeToSetUp, question: string | null, more: Partial<SetupCalled> = {}): Promise<SetupCalled> {
  const call = idOf("tool-call", "toolu_setup");
  return {
    store: await storeOf(one), clock, over: new AbortController().signal, folder: one.project, call, caller: { session: idOf("session", ALONE), agent: null, run: null }, opened: [], ask: noAsker,
    asked: question === null ? null : { question, moves: null }, direction: directionFoundIn({ how: "permission-prompt", call, answer: question === null ? { is: "no-objection" } : { is: "question", question, moves: null } }), harness: CLAUDE_CODE, environment: readEnvironment(), ...more,
  };
}
type Wanted = Parameters<typeof beforeSetup>[0];
export interface Yes {
  /** Comes between the question and the yes. */
  readonly meanwhile?: () => void;
  readonly called?: Partial<SetupCalled>;
}
export interface SetUp {
  /** What the principal was shown. Empty text where they were shown nothing. */
  readonly shown: string;
  /** Why they were not asked. */
  readonly refused: readonly string[];
  readonly answer: Answer;
}
/** What came of asking for an item. The tool is asked also where the call was refused before. */
export const setUp = (one: HomeToSetUp, wanted: Wanted, { meanwhile, called = {} }: Yes = {}): Promise<SetUp> => asSessionIn(one, async () => {
  const first = await calledIn(one, null, called);
  const { refusals, shows } = await beforeSetup(wanted, first.environment, first);
  const shown = shows.length === 0 ? "" : wordingOfQuestions(shows);
  meanwhile?.();
  const { says, failed } = worded(await runSetup(wanted, await calledIn(one, shown, called)));
  return { shown, refused: refusals.map((refusal) => wordingOfRule(refusal)), answer: [says.join("\n\n"), failed] };
});
