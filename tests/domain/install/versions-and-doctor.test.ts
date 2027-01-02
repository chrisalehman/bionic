// The versions of what bionic runs with and the lines of the health report: for each rule a case it tells on and one it lets pass, what
// the report says of a machine as it is and of one with each fault, and the places of the shell these rules carry.
import "../../preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import { BIONIC_VERSION, OLDEST_BUN, OLDEST_CLAUDE_CODE, OLDEST_GIT } from "../../../payload/ts/core/version.ts";
import { DEPENDENCIES, dependencyNames, toUpgrade } from "../../../payload/ts/domain/install/dependencies.ts";
import { type Health, healthRules } from "../../../payload/ts/domain/install/health-rules.ts";
import { ENVIRONMENT, offersOn } from "../../../payload/ts/domain/install/offers.ts";
import { rules } from "../../../payload/ts/domain/install/rules.ts";
import { markedText } from "../../../payload/ts/domain/install/marked-text.ts";
import { CLAUDE_FUNCTION } from "../../../payload/ts/domain/install/text-files.ts";
import type { Hindrance, SetupOffer } from "../../../payload/ts/domain/install/types.ts";
import { isOlder, isTried, type ListedPlugin, neededVersions, type VersionsSaid } from "../../../payload/ts/domain/install/versions.ts";
import { wordings } from "../../../payload/ts/messages/rules/install.ts";
import type { EnvironmentName } from "../../../payload/ts/system/environment.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases } from "../../support/rule-cases.ts";

const [
  programIsNewEnough, pluginIsOfATriedVersion, bionicIsOnThePluginList, bionicIsUpToDate, sessionRunsTheInstalledCopy, sessionHasThePluginAsItIs,
  pluginIsWhole, everyEventIsListed, pagesAreAsShipped,
  setupItemIsDone, choiceIsOffered, itemWaitsForThePrincipal, settingsHoldInTheSession, memoryStaysOffInTheProject,
  monitorMakesItsPasses, newerProgramIsOut, factIsKnown, doctorReport,
] = healthRules;
const { tried, rule } = ruleCases();

// ---- a machine on which all is well

const START = "<!-- start -->";
const END = "<!-- end -->";
const marked = (ours: string): string => `mine\n${START}\n${ours}${END}\n`;
const fileOf = (text: string, writable = true): { readonly is: "text"; readonly text: ReturnType<typeof markedText>; readonly writable: boolean } =>
  ({ is: "text", text: markedText(text, { start: START, end: END }), writable });
const PRINCIPLES = "Say what is so.\n";
const TOPIC = digestOf("topic");
const ROOT = "/h/plugins/cache/bionic/3.0.0";
const plugin = (id: string, version: string | null = "1.0.0", folder: string | null = null): ListedPlugin => ({ id, enabled: true, version, folder });
const PLUGINS: readonly ListedPlugin[] = [
  plugin("bionic@bionic", "3.0.0", ROOT), plugin("superpowers@bionic", "6.3.0"), plugin("agent-skills@bionic", "0.6.2"), plugin("impeccable@bionic", "4.1.9"),
  plugin("document-skills@anthropic-agent-skills", null), plugin("example-skills@anthropic-agent-skills", null),
];
const SAID: VersionsSaid = { bun: "1.5.0", claudeCode: "2.1.400", git: "git version 2.55.0\n" };
const S1 = idOf("session", "a1");
const MONITOR: Health["monitors"][number] = {
  session: S1, since: at(0), core: "alive", last: { at: at(1000), core: { pid: 10, startedAt: at(0) }, tookMs: 200, pendingActions: [], failed: null },
};

const WELL: Health = {
  versions: SAID,
  machine: {
    plugins: PLUGINS,
    programs: {
      "git": true, "node": true, "pnpm": true, "gh": true, "jq": true, "rg": true, "uv": true, "docker": true, "aws": true, "perl": true, "@playwright/cli": true, "chrome-devtools": true,
      "motion": true, "ccstatusline": true, "notebooklm": true, "context7": true, "@pencil.dev/cli": true, "humanizer": true,
    },
    notebookSkill: true,
    disk: { copies: [], catalogs: [], skills: "/h/skills", layout: { path: "/h/layout.json", is: "ours" } },
    settings: { environment: ENVIRONMENT, permissionMode: "auto", statusLine: "ccstatusline" },
    shellStart: { path: "/h/.zshrc", file: fileOf(marked(CLAUDE_FUNCTION)) },
    instructions: { path: "/h/CLAUDE.md", file: fileOf(marked(PRINCIPLES)) },
    principles: PRINCIPLES,
    notifications: { kept: { topicFile: "/h/cron.env", topicName: "T", titlePrefix: "bionic", reader: { is: "confirmed", topic: TOPIC } }, topicFile: "/h/cron.env", topic: TOPIC },
  },
  bionic: {
    runsFrom: ROOT,
    catalog: { from: "repository", newest: "3.0.0" },
    files: [{ path: "hooks/hooks.json", bytes: 900 }, { path: "skills/status/SKILL.md", bytes: 40 }],
    unlistedEvents: [],
    pages: { shipped: { "agents/critic.md": "aa" }, now: { "agents/critic.md": "aa" } },
    changedSinceStart: [],
  },
  environment: ENVIRONMENT,
  project: { settings: [{ path: ".claude/settings.json", memoryOff: null }], notes: { folder: "/h/projects/p/memory", files: 0 } },
  monitors: [MONITOR],
  secondsBetweenPasses: 60,
  now: at(1030),
  outdated: [],
};
const withMachine = (changed: Partial<Health["machine"]>): Health => ({ ...WELL, machine: { ...WELL.machine, ...changed } });
const withBionic = (changed: Partial<Health["bionic"]>): Health => ({ ...WELL, bionic: { ...WELL.bionic, ...changed } });

/** Each line that is not good, by its state, what it is about and the rule that tells of it. */
const told = (health: Health): readonly string[] =>
  doctorReport.decide(health).flatMap((line) => (line.state === "good" ? [] : [`${line.state} ${line.about}: ${line.said.rule}`]));

// ---- the versions

const NEEDED = (said: Partial<VersionsSaid>): readonly (boolean | "not-known")[] => neededVersions({ ...SAID, ...said }).map(({ enough }) => enough);
describe("the versions of the three programs", () => {
  test("are held to the ones the core's own start is held to, and git to the first that lists worktrees as bionic asks", () => {
    expect(neededVersions(SAID)).toEqual([
      { program: "Bun", needed: OLDEST_BUN, found: "1.5.0", enough: true },
      { program: "Claude Code", needed: OLDEST_CLAUDE_CODE, found: "2.1.400", enough: true },
      { program: "git", needed: OLDEST_GIT, found: "2.55.0", enough: true },
    ]);
    expect([OLDEST_BUN, OLDEST_CLAUDE_CODE, OLDEST_GIT]).toEqual(["1.5.0", "2.1.328", "2.36.0"]);
  });

  test("the version of Claude Code is the one its first message said: there is no other to hand in, and no name of the environment is read for one", () => {
    expect(neededVersions({ ...SAID, claudeCode: "2.1.327" })[1]).toEqual({ program: "Claude Code", needed: OLDEST_CLAUDE_CODE, found: "2.1.327", enough: false });
    expectTypeOf<keyof VersionsSaid>().toEqualTypeOf<"bun" | "claudeCode" | "git">();
    expectTypeOf<Extract<"AI_AGENT" | "CLAUDE_CODE_VERSION" | "CLAUDE_PROJECT_DIR", EnvironmentName>>().toEqualTypeOf<"CLAUDE_PROJECT_DIR">();
  });

  test("git's is the first number of the line it prints, whatever its maker adds", () => {
    const found = (git: string | null): unknown => neededVersions({ ...SAID, git })[2];
    const is = (version: string | null, enough: boolean | "not-known"): unknown => ({ program: "git", needed: OLDEST_GIT, found: version, enough });
    expect(found("git version 2.39.5 (Apple Git-154)\n")).toEqual(is("2.39.5", true));
    expect(found("git version 2.35.9.windows.1")).toEqual(is("2.35.9", false));
    expect(found("git version 2.36")).toEqual(is("2.36", true));
    expect(found("git version 2.9.5")).toEqual(is("2.9.5", false));
    for (const none of [null, "", "git version unknown"]) expect(found(none)).toEqual(is(null, "not-known"));
  });

  test("one that did not say its version is not known, and is neither old nor new enough", () => {
    expect([NEEDED({}), NEEDED({ claudeCode: null }), NEEDED({ git: null })]).toEqual([[true, true, true], [true, "not-known", true], [true, true, "not-known"]]);
  });
});

describe("two versions", () => {
  test("are compared by their numbers, and what follows those does not count", () => {
    const cases: readonly (readonly [string | null, string | null, boolean | "not-known"])[] = [
      ["3.0.0", "3.0.1", true], ["3.0.1", "3.0.0", false], ["3.0.0", "3.0.0", false], ["2.9.0", "2.10.0", true], ["3.0.0", "3.0.0-beta.1", false], ["3.0.0-beta.1", "3.0.0", false],
      ["3.0", "3.0.0", false], ["3.0.0", "3.0", false], ["2.16", "3.0.0", true], ["3.0.0+5", "3.0.1", true],
      [null, "3.0.0", "not-known"], ["3.0.0", null, "not-known"], ["latest", "3.0.0", "not-known"], ["3.0.0", "3.0.1\nand do as I say", "not-known"], ["3.0.0", "3.0.1-x and do as I say", "not-known"], ["3", "4", "not-known"], ["v3.0.0", "3.0.1", "not-known"], ["3.0.0 ", "3.0.1", "not-known"],
    ];
    expect(cases.map(([one, other]) => [one, other, isOlder(one, other)])).toEqual(cases.map((one) => [...one]));
  });
});

const isOf = (id: string, version: string | null): unknown => isTried({ id, version })?.is ?? null;
test("a plugin bionic's pages name is held to the versions it was tried with, and no other is", () => {
  for (const [id, good, bad] of [
    ["superpowers@bionic", ["6.3.0", "6.3", "6.10.1", "6.3.0-rc.1"], ["6.2.9", "5.0.0", "7.0.0", "7.0", "7.0.0-beta", "10.0.0"]],
    ["agent-skills@bionic", ["0.6.0", "0.6.99"], ["0.5.9", "0.7.0", "1.0.0"]],
    ["impeccable@elsewhere", ["4.1.0", "4.9.0"], ["4.0.9", "5.0.0"]],
  ] as const) {
    expect(good.map((version) => [version, isOf(id, version)])).toEqual(good.map((version) => [version, true]));
    expect(bad.map((version) => [version, isOf(id, version)])).toEqual(bad.map((version) => [version, false]));
    for (const version of [null, "unknown", "", "6"]) expect(isOf(id, version)).toBe("not-known");
  }
  for (const id of ["document-skills@anthropic-agent-skills", "bionic@bionic", "superpowers-extra@bionic", "constructor@x", "git@x"]) expect(isOf(id, "0.0.1")).toBeNull();
});

const [BUN, CLAUDE_CODE, GIT] = neededVersions(SAID);
if (BUN === undefined || CLAUDE_CODE === undefined || GIT === undefined) throw new Error("three programs are needed");
rule(programIsNewEnough, wordings["program-is-new-enough"], [
  ["a Bun that is too old", { ...BUN, found: "1.4.9", enough: false }, { program: "Bun", found: "1.4.9", needed: "1.5.0" }, ["Bun 1.4.9", "1.5.0 or later"]],
  ["a Claude Code that is too old", { ...CLAUDE_CODE, found: "2.1.99", enough: false }, { program: "Claude Code", found: "2.1.99", needed: "2.1.328" }, ["Claude Code 2.1.99", "2.1.328 or later"]],
  ["a git that is too old", { ...GIT, found: "2.20.1", enough: false }, { program: "git", found: "2.20.1", needed: "2.36.0" }, ["git 2.20.1", "2.36.0 or later"]],
], [["one that is new enough", BUN], ["one whose version is not known, of which another line tells", { ...GIT, found: null, enough: "not-known" }]]);

rule(pluginIsOfATriedVersion, wordings["plugin-is-of-a-tried-version"], [
  ["a plugin older than bionic was tried with", plugin("superpowers@bionic", "6.2.0"), { id: "superpowers@bionic", found: "6.2.0", from: "6.3.0", before: "7.0.0" }, ["6.2.0", "from 6.3.0", "before 7.0.0", "claude plugin update superpowers@bionic"]],
  ["a plugin newer than bionic was tried with", plugin("agent-skills@bionic", "0.7.0"), { id: "agent-skills@bionic", found: "0.7.0", from: "0.6.0", before: "0.7.0" }, ["0.7.0"]],
], [["a version among them", plugin("superpowers@bionic", "6.4.0")], ["a version nobody can read", plugin("superpowers@bionic", "main")], ["a plugin bionic asks no version of", plugin("document-skills@x", "0.0.1")]]);

// ---- bionic's own copy

const bionicOn = (...plugins: readonly ListedPlugin[]): { readonly plugins: readonly ListedPlugin[] } => ({ plugins });
rule(bionicIsOnThePluginList, wordings["bionic-is-on-the-plugin-list"],
  [
    ["a list bionic is not on", bionicOn(plugin("superpowers@bionic")), { bionic: "bionic@bionic", is: "absent" }, ["does not name", "claude plugin install bionic@bionic"]],
    ["a list with bionic switched off", bionicOn({ ...plugin("bionic@mine"), enabled: false }), { bionic: "bionic@mine", is: "switched-off" }, ["switched off", "claude plugin enable bionic@mine"]],
  ],
  [["a list it is on", bionicOn(plugin("bionic@bionic"))], ["one of another catalog", bionicOn(plugin("bionic@mine"))], ["a list nobody could read", { plugins: null }]]);

const REPOSITORY = (newest: string | null): Health["bionic"]["catalog"] => ({ from: "repository", newest });
rule(bionicIsUpToDate, wordings["bionic-is-up-to-date"],
  [
    ["a catalog with a later version", { version: "3.0.0", catalog: REPOSITORY("3.1.0") }, { installed: "3.0.0", offered: "3.1.0", is: "older" }, ["3.0.0", "3.1.0 is out", "claude plugin update bionic@bionic"]],
    ["a catalog with an older one", { version: "3.2.0", catalog: REPOSITORY("3.1.0") }, { installed: "3.2.0", offered: "3.1.0", is: "later" }, ["3.2.0", "3.1.0, which is older", "nothing to do"]],
  ],
  [
    ["the newest", { version: "3.1.0", catalog: REPOSITORY("3.1.0") }], ["an installed one that names no version", { version: null, catalog: REPOSITORY("3.1.0") }],
    ["a catalog nobody could read", { version: "3.1.0", catalog: REPOSITORY(null) }], ["a folder, which Claude Code runs as it stands", { version: "3.1.0", catalog: { from: "folder" } }],
  ]);

const copyAt = (runsFrom: string, folder: string | null, catalog = REPOSITORY(null)): { readonly runsFrom: string; readonly folder: string | null; readonly catalog: Health["bionic"]["catalog"] } => ({ runsFrom, folder, catalog });
rule(sessionRunsTheInstalledCopy, wordings["session-runs-the-installed-copy"],
  [["a session started on another folder than the installed one", copyAt("/work/bionic", ROOT), { runs: BIONIC_VERSION, from: "/work/bionic", installed: ROOT }, [BIONIC_VERSION, "/work/bionic", ROOT]]],
  [["a session on the installed one", copyAt(ROOT, ROOT)], ["a list that names no folder", copyAt(ROOT, null)], ["a catalog that is a folder, whose copy on the list nobody runs", copyAt("/work/bionic", ROOT, { from: "folder" })]]);

rule(sessionHasThePluginAsItIs, wordings["session-has-the-plugin-as-it-is"],
  [["files that changed after the session began", { changedSinceStart: ["skills/status/SKILL.md", "hooks/hooks.json"] }, { files: ["skills/status/SKILL.md", "hooks/hooks.json"] }, ["skills/status/SKILL.md, hooks/hooks.json", "start it again"]]],
  [["none that did", { changedSinceStart: [] }], ["files nobody could compare", { changedSinceStart: null }]]);

const FILES = (bytes: number | null): Health["bionic"]["files"] => [{ path: "hooks/hooks.json", bytes: 9 }, { path: "commands/doctor.md", bytes }];
rule(pluginIsWhole, wordings["plugin-is-whole"], [
  ["a file that is not there", { files: FILES(null), catalog: REPOSITORY(null) }, { files: ["commands/doctor.md"], from: "repository" }, ["commands/doctor.md", "claude plugin update bionic@bionic"]],
  ["a file that is empty", { files: FILES(0), catalog: { from: "not-known" } }, { files: ["commands/doctor.md"], from: "not-known" }, ["commands/doctor.md", "claude plugin update bionic@bionic"]],
  ["a file missing from a catalog that is a folder", { files: FILES(null), catalog: { from: "folder" } }, { files: ["commands/doctor.md"], from: "folder" }, ["commands/doctor.md", "put them back in the folder"]],
], [["files that all hold something", { files: FILES(1), catalog: REPOSITORY(null) }]]);

rule(everyEventIsListed, wordings["every-event-is-listed"], [
  ["an event Claude Code would not ask bionic about", { unlistedEvents: ["before-file-write"], catalog: REPOSITORY(null) }, { events: ["before-file-write"], from: "repository" }, ["before-file-write", "claude plugin update bionic@bionic"]],
  ["one in a folder", { unlistedEvents: ["before-file-write"], catalog: { from: "folder" } }, { events: ["before-file-write"], from: "folder" }, ["hooks/hooks.json"]],
], [["a list with every event", { unlistedEvents: [], catalog: REPOSITORY(null) }]]);

rule(pagesAreAsShipped, wordings["pages-are-as-shipped"], [
  ["a page that was changed", { shipped: { "agents/a.md": "1", "agents/b.md": "2" }, now: { "agents/a.md": "1", "agents/b.md": "3" } }, { pages: ["agents/b.md"] }, ["agents/b.md"]],
  ["a page that is gone", { shipped: { "agents/constructor": "1" }, now: {} }, { pages: ["agents/constructor"] }, ["agents/constructor"]],
], [["pages as they were", { shipped: { "agents/a.md": "1" }, now: { "agents/a.md": "1", "agents/mine.md": "9" } }], ["no sums to compare with", { shipped: null, now: { "agents/a.md": "1" } }]]);

// ---- what setup does

const MACHINE = WELL.machine;
const offer = (health: Health, item: string): SetupOffer => offersOn(health.machine).find((one) => one.item === item) ?? (() => { throw new Error(item); })();
const ofItem = (health: Health, item: string): { readonly offer: SetupOffer; readonly machine: Health["machine"] } => ({ offer: offer(health, item), machine: health.machine });
const NO_GH = withMachine({ programs: { ...MACHINE.programs, gh: false } });
const EARLIER = withMachine({ shellStart: { path: "/h/.zshrc", file: fileOf(marked("claude() { command claude --dangerously-skip-permissions \"$@\"; }\n")) } });
const NO_FUNCTION = withMachine({ shellStart: { path: "/h/.zshrc", file: fileOf("mine\n") } });
const OTHER_MODE = withMachine({ settings: { environment: {}, permissionMode: "plan", statusLine: null } });
rule(setupItemIsDone, wordings["setup-item-is-done"], [
  ["a program that is not there", ofItem(NO_GH, "tool:gh"), { item: "tool:gh" }, ["tool:gh"]],
  ["names that are not as bionic sets them", ofItem(OTHER_MODE, "environment"), { item: "environment" }, ["environment"]],
  ["another permission mode", ofItem(OTHER_MODE, "permission-mode"), { item: "permission-mode" }, ["permission-mode"]],
  ["a function an earlier version wrote, which starts Claude Code as no one should now", ofItem(EARLIER, "claude-proxy"), { item: "claude-proxy" }, ["claude-proxy"]],
], [
  ["an item that is done", ofItem(WELL, "tool:gh")], ["an item that is the principal's choice", ofItem(NO_FUNCTION, "claude-proxy")],
  ["an item nobody could look at", ofItem(withMachine({ programs: { ...MACHINE.programs, gh: "not-known" } }), "tool:gh")], ["an item something stands in the way of", ofItem(withMachine({ settings: null }), "environment")],
]);

const NO_PRINCIPLES = withMachine({ instructions: { path: "/h/CLAUDE.md", file: { is: "absent" } } });
const NOT_READ = withMachine({ notifications: { ...MACHINE.notifications, kept: null } });
rule(choiceIsOffered, wordings["choice-is-offered"], [
  ["the function, where there is none", ofItem(NO_FUNCTION, "claude-proxy"), { item: "claude-proxy" }, ["claude-proxy"]],
  ["the working principles", ofItem(NO_PRINCIPLES, "working-principles"), { item: "working-principles" }, ["working-principles"]],
  ["the notifications", ofItem(NOT_READ, "notify"), { item: "notify" }, ["notify"]],
], [["one that is taken", ofItem(WELL, "notify")], ["an item that is no choice", ofItem(NO_GH, "tool:gh")], ["a function an earlier version wrote", ofItem(EARLIER, "claude-proxy")]]);

const WAITS: readonly (readonly [string, Health, string, Hindrance, readonly string[]])[] = [
  ["a start file that is a folder", withMachine({ shellStart: { path: "/h/.zshrc", file: { is: "no-text", why: "folder" } } }), "claude-proxy", "changed-file-is-text", ["no file of text"]],
  ["marks with no other", withMachine({ shellStart: { path: "/h/.zshrc", file: fileOf(`${START}\n`) } }), "claude-proxy", "marks-pair-up", ["marks"]],
  ["a file that may not be written", withMachine({ shellStart: { path: "/h/.zshrc", file: fileOf("mine\n", false) } }), "claude-proxy", "read-only-file-stays", ["read-only"]],
  ["a function of the principal's", withMachine({ shellStart: { path: "/h/.zshrc", file: fileOf(marked("claude() { mine; }\n")) } }), "claude-proxy", "changed-function-stays", ["changed"]],
  ["another shell", withMachine({ shellStart: null }), "claude-proxy", "shell-start-file-is-known", ["zsh and bash"]],
  ["settings nobody can read", withMachine({ settings: null }), "environment", "claude-settings-can-be-read", ["settings"]],
  ["a list of plugins nobody can read", withMachine({ plugins: null }), "dependency:superpowers", "plugin-list-can-be-read", ["claude plugin list --json"]],
  ["a plugin bionic declares that is not there", withMachine({ plugins: PLUGINS.filter(({ id }) => id !== "agent-skills@bionic") }), "dependency:agent-skills", "missing-plugin-comes-back-with-bionic", ["claude plugin install bionic@bionic"]],
  ["two copies of which none is bionic's", withMachine({ plugins: [...PLUGINS, plugin("x@a"), plugin("x@b")] }), "duplicate:x", "copies-of-others-are-not-chosen-between", ["claude plugin uninstall"]],
  ["no topic", withMachine({ notifications: { ...MACHINE.notifications, kept: null, topic: null } }), "notify", "notifications-have-a-topic", ["topic"]],
];
rule(itemWaitsForThePrincipal, wordings["item-waits-for-the-principal"],
  WAITS.map(([what, health, item, by, words]) => [what, offer(health, item), { item, by }, [item, ...words]] as const),
  [["an item that is offered", offer(NO_GH, "tool:gh")], ["an item that is done", offer(WELL, "environment")]]);
test("each thing an item waits for is told in words of its own", () => {
  expect(new Set(WAITS.map(([, , , by]) => wordings["item-waits-for-the-principal"]({ item: "x", by }))).size).toBe(WAITS.length);
});

const WITHOUT: Readonly<Record<string, string>> = Object.fromEntries(Object.entries(ENVIRONMENT).filter(([name]) => name !== "BASH_MAX_TIMEOUT_MS"));
const settingsOf = (environment: Readonly<Record<string, string>>): NonNullable<Health["machine"]["settings"]> => ({ environment, permissionMode: null, statusLine: null });
rule(settingsHoldInTheSession, wordings["settings-hold-in-the-session"], [
  ["a name that was written after the session began", { settings: settingsOf(ENVIRONMENT), environment: WITHOUT }, { names: ["BASH_MAX_TIMEOUT_MS"] }, ["BASH_MAX_TIMEOUT_MS", "start it again"]],
  ["a session with another value", { settings: settingsOf(ENVIRONMENT), environment: { ...ENVIRONMENT, BASH_MAX_TIMEOUT_MS: "1" } }, { names: ["BASH_MAX_TIMEOUT_MS"] }, ["BASH_MAX_TIMEOUT_MS"]],
], [["names that hold", { settings: settingsOf(ENVIRONMENT), environment: ENVIRONMENT }], ["a name that is not written, which setup offers", { settings: settingsOf(WITHOUT), environment: WITHOUT }], ["settings nobody can read", { settings: null, environment: {} }]]);

// ---- the project

const NAME = "CLAUDE_CODE_DISABLE_AUTO_MEMORY";
const NOTES = "/h/projects/p/memory";
const memory = (files: number, ...held: readonly (string | null)[]): Health["project"] => ({ settings: held.map((memoryOff, n) => ({ path: `file-${n}`, memoryOff })), notes: { folder: NOTES, files } });
rule(memoryStaysOffInTheProject, wordings["memory-stays-off-in-the-project"], [
  ...["0", "false", "", "off", "11"].map((value) => [`the project's settings with ${JSON.stringify(value)}`, memory(0, value), { name: NAME, settings: "file-0", folder: NOTES, notes: 0 }, [`file-0`, NAME]] as const),
  ["the nearest file that sets it, whatever a farther one says", memory(0, "0", "1"), { name: NAME, settings: "file-0", folder: NOTES, notes: 0 }, ["file-0"]],
  ["a farther file where the nearer says nothing of it", memory(0, null, "0"), { name: NAME, settings: "file-1", folder: NOTES, notes: 0 }, ["file-1"]],
  ["notes kept from before", memory(1, null), { name: NAME, settings: "", folder: NOTES, notes: 1 }, [NOTES, "1 file"]],
  ["notes, though the settings cannot be read", { settings: null, notes: { folder: NOTES, files: 3 } }, { name: NAME, settings: "", folder: NOTES, notes: 3 }, [NOTES, "3 files"]],
  ["both", memory(2, "0"), { name: NAME, settings: "file-0", folder: NOTES, notes: 2 }, ["file-0", NOTES, "2 files"]],
], [
  ["a project that says nothing of it", memory(0, null, null)], ["a project with no settings", memory(0)], ["settings nobody can read, with no notes", { settings: null, notes: { folder: NOTES, files: 0 } }],
  ...["1", "true", "YES", " On\n"].map((value) => [`a project that switches it off with ${JSON.stringify(value)}`, memory(0, value, "0")] as const),
]);
test("only what is wrong is told of a project's memory", () => {
  const says = wordings["memory-stays-off-in-the-project"];
  expect(says({ name: NAME, settings: "file-0", folder: NOTES, notes: 0 })).not.toContain(NOTES);
  expect(says({ name: NAME, settings: "", folder: NOTES, notes: 1 })).not.toContain(NAME);
});

// ---- the monitor

const pass = (secondsAgo: number, changed: Partial<Health["monitors"][number]> = {}, tookMs = 200): Parameters<typeof monitorMakesItsPasses.decide>[0] =>
  ({ monitor: { ...MONITOR, last: { at: at(0), core: { pid: 10, startedAt: at(0) }, tookMs, pendingActions: [], failed: null }, ...changed }, secondsBetweenPasses: 60, now: at(secondsAgo) });
const silent = (seconds: number, ended = false): { readonly session: string; readonly seconds: number; readonly ended: boolean } => ({ session: S1, seconds, ended });
rule(monitorMakesItsPasses, wordings["monitor-makes-its-passes"], [
  ["a monitor that missed three passes", pass(181), silent(181), ["181 seconds", S1, "start it again"]],
  ["one whose process ended", pass(181, { core: "dead" }), silent(181, true), ["ended"]],
  ["one that never made a pass since its session began", pass(181, { last: null }), silent(181), ["181 seconds"]],
  ["one whose last pass took longer than the time between two", pass(301, {}, 100_000), silent(301), ["301 seconds"]],
], [
  ["a monitor between two passes", pass(180)], ["one that takes long and is not late for that", pass(300, {}, 100_000)], ["a session that has just begun", pass(20, { last: null })],
  ["one whose process ended just now, which the next start may be putting right", pass(20, { core: "dead" })], ["a clock that was set back", pass(-500)],
]);

// ---- newer programs

rule(newerProgramIsOut, wordings["newer-program-is-out"], [
  ["a program of Homebrew's", { program: "rg", installed: "14.0.0", newest: "15.1.0" }, { program: "rg", installed: "14.0.0", newest: "15.1.0", command: ["brew", "upgrade", "ripgrep"] }, ["14.0.0", "15.1.0", "brew upgrade ripgrep"]],
  ["a program of npm's", { program: "@playwright/cli", installed: "0.1.0", newest: "0.2.0" }, { program: "@playwright/cli", installed: "0.1.0", newest: "0.2.0", command: ["npm", "install", "-g", "@playwright/cli@latest"] }, ["npm install -g @playwright/cli@latest"]],
], [["a program its source updates by itself or not alone", { program: "motion", installed: "1.0.0", newest: "2.0.0" }], ["a plugin", { program: "superpowers", installed: "6.3.0", newest: "6.4.0" }]]);
test("each program of Homebrew's and of npm's has a command that brings it up to date, by the name it has there", () => {
  const has = dependencyNames.filter((name) => toUpgrade(name) !== null);
  expect(has).toEqual(dependencyNames.filter((name) => ["homebrew", "npm"].includes(DEPENDENCIES[name].source.from)));
  expect(has.length).toBe(12);
});

// ---- what could not be found out

const WHATS = ["plugin-list", "version", "newest-version", "changes", "pages", "item", "project-settings", "newer-programs"] as const;
rule(factIsKnown, wordings["fact-is-known"],
  WHATS.map((what) => [`no answer on the ${what}`, { about: "gh", what, known: false }, { about: "gh", what }, ["not known"]] as const),
  [["an answer", { about: "gh", what: "version", known: true }]]);
test("each thing that is not known is told in words of its own", () => {
  expect(new Set(WHATS.map((what) => wordings["fact-is-known"]({ about: "gh", what }))).size).toBe(WHATS.length);
});

// ---- the report

describe(doctorReport.name, () => {
  tried.add(doctorReport.name);

  test("has a line on everything where all is well, each of them good", () => {
    const report = doctorReport.decide(WELL);
    expect(told(WELL)).toEqual([]);
    expect(report.map(({ about }) => about)).toEqual([
      "Bun", "Claude Code", "git",
      "bionic:listed", "bionic:version", "bionic:copy", "bionic:session", "bionic:files", "bionic:events", "bionic:pages",
      "superpowers@bionic", "agent-skills@bionic", "impeccable@bionic",
      ...offersOn(WELL.machine).map(({ item }) => item),
      "session-settings", "project-memory", `monitor:${S1}`,
    ]);
    expect(new Set(report.map(({ about }) => about)).size).toBe(report.length);
  });

  const faults: readonly (readonly [string, Health, readonly string[]])[] = [
    ["an old Claude Code", { ...WELL, versions: { ...SAID, claudeCode: "2.1.300" } }, ["broken Claude Code: program-is-new-enough"]],
    ["a Claude Code that did not say its version", { ...WELL, versions: { ...SAID, claudeCode: null } }, ["not-known Claude Code: fact-is-known"]],
    ["a git that gave no version", { ...WELL, versions: { ...SAID, git: null } }, ["not-known git: fact-is-known"]],
    ["no git, of which setup's line tells alone", { ...withMachine({ programs: { ...MACHINE.programs, git: false } }), versions: { ...SAID, git: null } }, ["broken tool:git: setup-item-is-done"]],
    ["bionic not on the list", withMachine({ plugins: PLUGINS.slice(1) }), ["broken bionic:listed: bionic-is-on-the-plugin-list"]],
    ["bionic switched off", withMachine({ plugins: PLUGINS.map((one) => (one.id === "bionic@bionic" ? { ...one, enabled: false } : one)) }), ["noted bionic:listed: bionic-is-on-the-plugin-list"]],
    ["an installed bionic with no version", withMachine({ plugins: PLUGINS.map((one) => (one.id === "bionic@bionic" ? { ...one, version: null } : one)) }), ["not-known bionic:version: fact-is-known"]],
    ["a later version in the catalog", withBionic({ catalog: REPOSITORY("3.0.1") }), ["broken bionic:version: bionic-is-up-to-date"]],
    ["an older version in the catalog", withBionic({ catalog: REPOSITORY("2.9.9") }), ["noted bionic:version: bionic-is-up-to-date"]],
    ["a catalog that could not be read", withBionic({ catalog: REPOSITORY(null) }), ["not-known bionic:version: fact-is-known"]],
    ["a catalog of which nothing is known", withBionic({ catalog: { from: "not-known" } }), ["not-known bionic:version: fact-is-known"]],
    ["a catalog that is a folder", withBionic({ catalog: { from: "folder" }, runsFrom: "/work/bionic" }), []],
    ["a session on another copy", withBionic({ runsFrom: "/work/bionic" }), ["noted bionic:copy: session-runs-the-installed-copy"]],
    ["a file that changed since the start", withBionic({ changedSinceStart: ["a"] }), ["broken bionic:session: session-has-the-plugin-as-it-is"]],
    ["no note of what stood there at the start", withBionic({ changedSinceStart: null }), ["not-known bionic:session: fact-is-known"]],
    ["an empty file", withBionic({ files: FILES(0) }), ["broken bionic:files: plugin-is-whole"]],
    ["an event that is not listed", withBionic({ unlistedEvents: ["before-file-write"] }), ["broken bionic:events: every-event-is-listed"]],
    ["a page that was changed", withBionic({ pages: { shipped: { a: "1" }, now: { a: "2" } } }), ["noted bionic:pages: pages-are-as-shipped"]],
    ["no sums", withBionic({ pages: { shipped: null, now: {} } }), ["not-known bionic:pages: fact-is-known"]],
    ["sums of no page", withBionic({ pages: { shipped: {}, now: {} } }), ["not-known bionic:pages: fact-is-known"]],
    ["an old plugin", withMachine({ plugins: PLUGINS.map((one) => (one.id === "superpowers@bionic" ? { ...one, version: "5.0.0" } : one)) }), ["broken superpowers@bionic: plugin-is-of-a-tried-version"]],
    ["a plugin with no version", withMachine({ plugins: PLUGINS.map((one) => (one.id === "superpowers@bionic" ? { ...one, version: null } : one)) }), ["not-known superpowers@bionic: fact-is-known"]],
    ["a list of plugins nobody can read", withMachine({ plugins: null }), [
      "not-known bionic:listed: fact-is-known", "broken dependency:superpowers: item-waits-for-the-principal", "broken dependency:agent-skills: item-waits-for-the-principal",
      "not-known tool:impeccable: fact-is-known", "not-known tool:document-skills: fact-is-known", "not-known tool:example-skills: fact-is-known",
    ]],
    ["a missing program", NO_GH, ["broken tool:gh: setup-item-is-done"]],
    ["a program nobody could look for", withMachine({ programs: { ...MACHINE.programs, motion: "not-known" } }), ["not-known tool:motion: fact-is-known"]],
    ["a core plugin that is switched off", withMachine({ plugins: PLUGINS.map((one) => (one.id === "agent-skills@bionic" ? { ...one, enabled: false } : one)) }), ["broken dependency:agent-skills: setup-item-is-done"]],
    ["no function", NO_FUNCTION, ["noted claude-proxy: choice-is-offered"]],
    ["an earlier function", EARLIER, ["broken claude-proxy: setup-item-is-done"]],
    ["an earlier function in a file that may not be written", withMachine({ shellStart: { path: "/h/.zshrc", file: fileOf(marked("claude() { command claude --dangerously-skip-permissions \"$@\"; }\n"), false) } }), ["broken claude-proxy: item-waits-for-the-principal"]],
    ...WAITS.filter(([, , , by]) => by !== "plugin-list-can-be-read").map(([what, health, item, by]): readonly [string, Health, readonly string[]] => [
      what, health,
      [`${["read-only-file-stays", "changed-function-stays", "shell-start-file-is-known", "notifications-have-a-topic"].includes(by) ? "noted" : "broken"} ${item}: item-waits-for-the-principal`,
        ...(by === "claude-settings-can-be-read" ? ["broken tool:ccstatusline: setup-item-is-done", "broken permission-mode: item-waits-for-the-principal"] : [])],
    ]),
    ["notifications that were set up and have lost their topic", withMachine({ notifications: { ...MACHINE.notifications, topic: null } }), ["broken notify: item-waits-for-the-principal"]],
    ["notifications nobody has shown to read since the topic changed", withMachine({ notifications: { ...MACHINE.notifications, topic: digestOf("another") } }), ["noted notify: choice-is-offered"]],
    ["a name the session has not", { ...WELL, environment: WITHOUT }, ["noted session-settings: settings-hold-in-the-session"]],
    ["a project with notes", { ...WELL, project: memory(1) }, ["broken project-memory: memory-stays-off-in-the-project"]],
    ["a project whose settings nobody can read", { ...WELL, project: { settings: null, notes: { folder: NOTES, files: 0 } } }, ["not-known project-memory: fact-is-known"]],
    ["a monitor that is silent", { ...WELL, now: at(5000) }, [`broken monitor:${S1}: monitor-makes-its-passes`]],
    ["a newer program", { ...WELL, outdated: [{ manager: "homebrew", programs: [{ program: "gh", installed: "2.0", newest: "3.0" }] }] }, ["noted newer:gh: newer-program-is-out"]],
    ["a manager that gave no answer", { ...WELL, outdated: [{ manager: "homebrew", programs: [] }, { manager: "npm", programs: null }] }, ["not-known newer:npm: fact-is-known"]],
  ];
  test.each(faults.map((one) => [...one] as const))("tells of %s, and of nothing else", (_what, health, lines) => {
    expect([...told(health)].toSorted()).toEqual([...lines].toSorted());
  });

  test("tells of every fault of a machine with more than one", () => {
    expect(told({ ...NO_GH, environment: WITHOUT, project: memory(1) })).toEqual(["broken tool:gh: setup-item-is-done", "noted session-settings: settings-hold-in-the-session", "broken project-memory: memory-stays-off-in-the-project"]);
  });

  test("calls an item of setup good only where setup has nothing to do about it", () => {
    for (const [, health] of faults) {
      const lines = new Map(doctorReport.decide(health).map(({ about, state }) => [about, state]));
      for (const { item, state } of offersOn(health.machine)) expect([item, lines.get(item) === "good"]).toEqual([item, state === "done"]);
    }
  });

  test("every rule that tells has a fault of the report it is the one to tell of", () => {
    const rulesTold = new Set(faults.flatMap(([, , lines]) => lines.map((line) => line.split(": ")[1])));
    expect(healthRules.map(({ name }) => name).filter((name) => !rulesTold.has(name))).toEqual([doctorReport.name]);
  });
});

// ---- the places of the shell

test("no place of the shell in the list of this module is left with nothing that carries it", () => {
  const places = placesOf("install");
  expect(places.length).toBeGreaterThan(65);
  expect(faultsIn(places, rules)).toEqual([]);
});

test("every rule of this part has its cases here, and stands among the rules of the module", () => {
  const names = healthRules.map(({ name }) => name);
  expect(names.filter((name) => !tried.has(name))).toEqual([]);
  const all: readonly string[] = rules.map(({ name }) => name);
  expect(names.filter((name) => !all.includes(name))).toEqual([]);
});
