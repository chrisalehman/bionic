// The tools of setup, each in a home made for the test: what they find, what they show before anyone says yes, what they write then, and
// what they leave. No program is started by any of them, and nothing goes out but to a stand-in on this machine.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, readdirSync, readFileSync, symlinkSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { BIONIC_VERSION } from "../../payload/ts/core/version.ts";
import { dependencyNames } from "../../payload/ts/domain/install/dependencies.ts";
import { digestOfTopicAndWord } from "../../payload/ts/domain/install/offers.ts";
import { CLAUDE_FUNCTION } from "../../payload/ts/domain/install/text-files.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type MachineSettings, machineSettings } from "../../payload/ts/formats/home-store/machine-settings.ts";
import { under } from "../../payload/ts/operations/machine-found.ts";
import { dependency, doctor, runSetup } from "../../payload/ts/operations/tools/setup.ts";
import { MARKS } from "../../payload/ts/system/earlier-version.ts";
import { worded } from "../../payload/ts/tool-calls/answering.ts";
import { SHIPPED } from "../start/planted.ts";
import {
  asSessionIn, calledIn, type HomeToSetUp, homeToSetUp, INSTALLED, jsonAt, put, putEveryProgram, putJson, putPlugins, putProgram, sessionIn, setUp, startedOf, textAt,
} from "../support/home-to-set-up.ts";
import { modeOf } from "../support/mode-of.ts";
import { type Answer, answer, call, done, message, not, ruled } from "../support/tool-answers.ts";
import { valueOf } from "../support/value-of.ts";

const settingsAt = ({ claudeHome }: HomeToSetUp): string => join(claudeHome, "settings.json");
const startFile = ({ home }: HomeToSetUp): string => join(home, ".zshrc");
const instructionsAt = ({ claudeHome }: HomeToSetUp): string => join(claudeHome, "CLAUDE.md");
const layoutAt = ({ home }: HomeToSetUp): string => join(home, ".config/ccstatusline/settings.json");
const keptAt = ({ claudeHome }: HomeToSetUp): string => join(claudeHome, "bionic-3/settings.json");
const topicAt = ({ claudeHome }: HomeToSetUp): string => join(claudeHome, "cron.env");
const keptOf = (one: HomeToSetUp): MachineSettings | null => {
  const file = valueOf(read(machineSettings, { ok: true, value: existsSync(keptAt(one)) ? new Uint8Array(readFileSync(keptAt(one))) : null }));
  return file.found ? file.value : null;
};
const SETTINGS = { CLAUDE_CODE_ENABLE_TODO_TOOLS: "1", BASH_MAX_TIMEOUT_MS: "1800000", CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS: "1", CLAUDE_CODE_DISABLE_AUTO_MEMORY: "1" } as const;
const between = (text: string, { start, end }: { readonly start: string; readonly end: string }): string => `${start}\n${text}${end}\n`;
const PRINCIPLES = (readFileSync(join(SHIPPED, "context/working-principles.md"), "utf8").split(`${MARKS.instructions.start}\n`)[1] ?? "").split(MARKS.instructions.end)[0] ?? "";

/** Every file of a home with what it holds, but for bionic's own store there and what Bun keeps of each source it read, by its digest. */
function everythingIn(one: HomeToSetUp): Readonly<Record<string, string>> {
  const walk = (folder: string): readonly (readonly [string, string])[] => readdirSync(folder, { withFileTypes: true }).flatMap((entry) => {
    const path = join(folder, entry.name);
    if (["bionic-3", "Caches"].includes(entry.name)) return [];
    return entry.isDirectory() ? walk(path) : [[path, entry.isSymbolicLink() ? "a link" : readFileSync(path, "utf8")] as const];
  });
  return Object.fromEntries([...walk(one.home), ...walk(one.claudeHome)]);
}
const item = (name: string) => ({ item: name, word: null });
/** Keeps the notifications as a setup left them. */
function keepNotified(one: HomeToSetUp, reader: NonNullable<MachineSettings["notifications"]>["reader"]): void {
  put(keptAt(one), write(machineSettings, { sharePercent: 60, coresKeptBack: 2, notifications: { topicFile: topicAt(one), topicName: "BIONIC_NTFY_TOPIC", titlePrefix: "bionic", reader } }));
}
/** A home in which everything is there and every item was done. */
async function homeSetUp(): Promise<HomeToSetUp> {
  const one = homeToSetUp();
  putEveryProgram(one);
  put(topicAt(one), "BIONIC_NTFY_TOPIC=a-topic\n");
  keepNotified(one, { is: "confirmed", topic: digestOf("a-topic") });
  for (const name of ["tool:ccstatusline", "environment", "claude-proxy", "permission-mode", "working-principles"]) {
    const { answer: [words, failed] } = await setUp(one, item(name));
    expect([name, failed, words.includes(`${name} is set up. Written: `)]).toEqual([name, false, true]);
  }
  return one;
}
const IS_READY = message("setup-listed", { toDo: 0, isReady: true });

describe("setup run with no item, and setup list", () => {
  test("in a home with nothing each item is listed with what it would do, and nothing is changed", async () => {
    const one = homeToSetUp();
    const before = everythingIn(one);
    await using claude = sessionIn(one);
    const [listed, isFailed] = await answer(claude, "setup_list");
    expect(isFailed).toBe(false);
    for (const line of ["dependency:superpowers: waits for you", "tool:git: done", "tool:gh: to do", "tool:motion: not known to be there", "environment: to do", "notify: waits for you"]) expect(listed.split("\n")).toContain(`  ${line}`);
    const [words, failed] = await answer(claude, "setup_run");
    expect(failed).toBe(false);
    for (const part of ["brew install gh --quiet", "claude plugin install impeccable@bionic", "env.BASH_MAX_TIMEOUT_MS is set to 1800000", CLAUDE_FUNCTION.split("\n")[6] ?? "", "**Ask first**",
      ruled("missing-plugin-comes-back-with-bionic", { plugin: "superpowers", bionic: "bionic@bionic" }), message("setup-listed", { toDo: 22, isReady: false })]) expect(words).toContain(part);
    expect(everythingIn(one)).toEqual(before);
  });

  test("with every program there and each item done the machine is set up, in a core that was started again too", async () => {
    const one = await homeSetUp();
    for (const _ of ["once", "again"]) {
      await using claude = sessionIn(one);
      expect(await answer(claude, "setup_run")).toEqual(done(IS_READY));
    }
    expect(startedOf(one)).toBeNull();
  });

  test("on a Claude Code or a git older than bionic needs the machine is not called ready, and where git says no version neither", async () => {
    const one = await homeSetUp();
    const listed = (version: string): Promise<string> => asSessionIn(one, async () => worded(await runSetup(null, await calledIn(one, null, { harness: { version, events: [] } }))).says.join("\n"));
    expect(await listed("2.1.358")).toBe(IS_READY);
    for (const [version, git, says] of [["2.1.300", null, "this is Claude Code 2.1.300"], ["2.1.358", "git version 2.1.0", "this is git 2.1.0"], ["2.1.358", "git is at work", "the version of git is not known"]] as const) {
      if (git !== null) put(join(one.programs, "git"), `#!/bin/sh\ncase "$*" in *version) echo "${git}" ;; esac\n`, 0o755);
      const words = await listed(version);
      expect(words).toContain(says);
      expect(words).not.toContain(IS_READY);
    }
  });

  test("the folders an earlier version left are named and stay, and no other one is named", async () => {
    const one = homeToSetUp();
    const left = [join(one.claudeHome, "bionic"), join(one.claudeHome, "logs"), join(one.project, ".bionic/tmp"), join(one.temp, "bionic-scratch-1"), join(one.temp, "bionic-held-2")];
    for (const folder of [...left, join(one.claudeHome, "bionic-more"), join(one.temp, "other")]) mkdirSync(folder, { recursive: true });
    put(join(one.claudeHome, "bionic/notify"), "title-prefix=bionic\n");
    await using claude = sessionIn(one);
    expect((await answer(claude, "setup_run"))[0]).toContain(message("setup-earlier-folders", { folders: left }));
    expect(left.map((folder) => existsSync(folder))).toEqual(left.map(() => true));
    // What nobody can look into is called neither empty nor left behind.
    const shut = join(one.project, ".bionic");
    chmodSync(shut, 0);
    try {
      expect((await answer(claude, "setup_run"))[0]).toContain(message("setup-earlier-not-known", { folders: [shut] }));
    } finally {
      chmodSync(shut, 0o700);
    }
  });

  test("bionic's own settings that cannot be read are said, and nothing throws", async () => {
    const one = homeToSetUp();
    put(keptAt(one), "{ damaged");
    await using claude = sessionIn(one);
    for (const tool of ["setup_run", "setup_list", "setup_doctor", "setup_dependency"] as const) {
      const [words, failed] = await answer(claude, tool, tool === "setup_dependency" ? { name: "gh" } : {});
      expect([tool, failed, words.startsWith(message("setup-settings-unread", { fault: "" }).slice(0, 80))]).toEqual([tool, true, true]);
    }
  });
});

describe("setup run with an item writes", () => {
  test("the names every session starts with, and leaves the rest of the settings as it is", async () => {
    const one = homeToSetUp();
    putJson(settingsAt(one), { model: "opus", env: { MINE: "1", BASH_MAX_TIMEOUT_MS: "5" }, hooks: { Stop: [] } });
    const { shown, refused, answer: said } = await setUp(one, item("environment"));
    for (const [name, value] of Object.entries(SETTINGS)) expect(shown).toContain(`env.${name} is set to ${value} in ${settingsAt(one)}`);
    expect([refused, said]).toEqual([[], done(message("setup-item-written", { item: "environment", files: [settingsAt(one)] }))]);
    const env = { MINE: "1", BASH_MAX_TIMEOUT_MS: "1800000", CLAUDE_CODE_ENABLE_TODO_TOOLS: "1", CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS: "1", CLAUDE_CODE_DISABLE_AUTO_MEMORY: "1" };
    expect(textAt(settingsAt(one))).toBe(`${JSON.stringify({ model: "opus", env, hooks: { Stop: [] } }, null, 2)}\n`);
    expect((await setUp(one, item("environment"))).answer).toEqual(done(message("setup-item-done-before", { item: "environment" })));
  });

  test("the permission mode into a file that was not there, with a note that one place overrides it", async () => {
    const one = homeToSetUp();
    expect((await setUp(one, item("permission-mode"))).shown).toContain("Remote Control sessions override it");
    expect([jsonAt(settingsAt(one)), modeOf(settingsAt(one))]).toEqual([{ permissions: { defaultMode: "auto" } }, "600"]);
  });

  test("the function between its marks in the shell's start file, in the place of an earlier one, and every other line stays", async () => {
    const one = homeToSetUp();
    put(startFile(one), `export A=1\n${between('claude() { command claude --dangerously-skip-permissions "$@"; }\n', MARKS.shellStart)}alias b=c\n`, 0o640);
    const { shown, answer: said } = await setUp(one, item("claude-proxy"));
    for (const line of CLAUDE_FUNCTION.trimEnd().split("\n")) expect(shown).toContain(line);
    expect(said).toEqual(done(message("setup-item-written", { item: "claude-proxy", files: [startFile(one)] })));
    expect([textAt(startFile(one)), modeOf(startFile(one))]).toEqual([`export A=1\n${between(CLAUDE_FUNCTION, MARKS.shellStart)}alias b=c\n`, "640"]);
  });

  test("the working principles, shown whole first, at the end of a file that has others", async () => {
    const one = homeToSetUp();
    put(instructionsAt(one), "# Mine");
    const { shown } = await setUp(one, item("working-principles"));
    expect(PRINCIPLES.split("\n").length).toBeGreaterThan(20);
    for (const line of PRINCIPLES.split("\n")) expect(shown).toContain(line);
    expect(textAt(instructionsAt(one))).toBe(`# Mine\n${between(PRINCIPLES, MARKS.instructions)}`);
  });

  test("the status line's settings and its layout once its program is there, and only gives the command while it is not", async () => {
    const one = homeToSetUp();
    putProgram(one, "npm");
    putJson(layoutAt(one), { version: 3, lines: [] });
    expect((await setUp(one, item("tool:ccstatusline"))).answer).toEqual(done(message("setup-command-to-type", { item: "tool:ccstatusline", command: "npm install -g ccstatusline --silent", more: true })));
    expect([textAt(settingsAt(one)), startedOf(one)]).toEqual([null, null]);
    putJson(join(one.programs, "../lib/node_modules/ccstatusline/package.json"), {});
    putJson(settingsAt(one), { statusLine: { padding: 0 } });
    const { shown, answer: said } = await setUp(one, item("tool:ccstatusline"));
    expect(shown).toContain(`written over the one that stands in ${layoutAt(one)}`);
    expect(said).toEqual(done(message("setup-item-written", { item: "tool:ccstatusline", files: [settingsAt(one), layoutAt(one)] })));
    expect(jsonAt(settingsAt(one))).toEqual({ statusLine: { padding: 0, type: "command", command: "ccstatusline" } });
    expect(textAt(layoutAt(one))).toBe(readFileSync(join(SHIPPED, "ccstatusline/settings.json"), "utf8"));
  });

  test("a plugin that fell off Claude Code's list back on it, from the copy that is whole, and fetches nothing", async () => {
    const one = homeToSetUp();
    putPlugins(one, INSTALLED);
    const cache = join(one.claudeHome, "plugins/cache/bionic/impeccable");
    for (const [folder, version] of [["4.1.0", "4.1.0"], ["tmp", "9"]] as const) putJson(join(cache, folder, ".claude-plugin/plugin.json"), { version });
    const catalog = join(one.claudeHome, "plugins/marketplaces/bionic");
    putJson(join(one.claudeHome, "plugins/known_marketplaces.json"), { bionic: { source: { source: "github" }, installLocation: catalog } });
    putJson(join(catalog, ".claude-plugin/marketplace.json"), { plugins: [{ name: "impeccable", source: { source: "github", sha: "a".repeat(40) } }] });
    const { shown, answer: [, failed] } = await setUp(one, item("tool:impeccable"));
    expect([shown.includes("Nothing is fetched"), failed]).toEqual([true, false]);
    const list = join(one.claudeHome, "plugins/installed_plugins.json");
    const at = /"lastUpdated": "(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ)"/.exec(textAt(list) ?? "")?.[1] ?? "";
    const entry = { scope: "user", installPath: join(cache, "4.1.0"), version: "4.1.0", installedAt: at, lastUpdated: at, gitCommitSha: "a".repeat(40) };
    expect(Object.keys(under(jsonAt(list), "plugins") ?? {})).toEqual([...Object.keys(INSTALLED), "impeccable@bionic"]);
    expect(jsonAt(list)).toMatchObject({ version: 2, plugins: { "impeccable@bionic": [entry] } });
    expect(jsonAt(settingsAt(one))).toEqual({ enabledPlugins: { "bionic@bionic": true, "superpowers@bionic": true, "agent-skills@bionic": true, "impeccable@bionic": true } });
    expect((await setUp(one, item("tool:impeccable"))).answer).toEqual(done(message("setup-item-done-before", { item: "tool:impeccable" })));
  });
});

describe("setup run leaves as it is", () => {
  test.each<readonly [string, string, (one: HomeToSetUp) => void, (one: HomeToSetUp) => string]>([
    ["settings that cannot be read", "environment", (one) => put(settingsAt(one), "{ // mine\n}"), (one) => ruled("claude-settings-can-be-read", { path: settingsAt(one) })],
    ["a start file that is a folder", "claude-proxy", (one) => { mkdirSync(startFile(one)); }, (one) => ruled("changed-file-is-text", { path: startFile(one), why: "folder" })],
    ["a start file with one mark alone", "claude-proxy", (one) => put(startFile(one), `a\n${MARKS.shellStart.start}\n`), (one) => ruled("marks-pair-up", { path: startFile(one), line: 2 })],
    ["a start file the principal made read-only", "claude-proxy", (one) => put(startFile(one), "a\n", 0o400), (one) => ruled("read-only-file-stays", { path: startFile(one) })],
    ["a function the principal changed", "claude-proxy", (one) => put(startFile(one), between("one more line\n", MARKS.shellStart)), (one) => ruled("changed-function-stays", { path: startFile(one), from: 1, to: 3 })],
    ["instructions that hold no text", "working-principles", (one) => put(instructionsAt(one), "a\0b"), (one) => ruled("changed-file-is-text", { path: instructionsAt(one), why: "not-text" })],
    ["a plugin that comes with bionic", "dependency:superpowers", () => {}, () => ruled("missing-plugin-comes-back-with-bionic", { plugin: "superpowers", bionic: "bionic@bionic" })],
    ["a list of plugins that cannot be read", "dependency:superpowers", (one) => put(join(one.claudeHome, "plugins/installed_plugins.json"), "[]"), () => ruled("plugin-list-can-be-read", { item: "dependency:superpowers" })],
    ["two copies of a plugin of which none is bionic's", "duplicate:lint", (one) => putPlugins(one, { "lint@a": {}, "lint@b": {} }), () => ruled("copies-of-others-are-not-chosen-between", { plugin: "lint", ids: ["lint@a", "lint@b"] })],
    ["notifications without a topic", "notify", () => {}, (one) => ruled("notifications-have-a-topic", { topicFile: topicAt(one), topicName: "BIONIC_NTFY_TOPIC" })],
  ])("%s, and says so before anyone is asked", async (_, name, make, says) => {
    const one = homeToSetUp();
    make(one);
    const before = everythingIn(one);
    const { shown, refused, answer: said } = await setUp(one, item(name));
    expect([shown, refused, said]).toEqual(["", [says(one)], not(says(one))]);
    expect(everythingIn(one)).toEqual(before);
  });

  test("the function where the principal's shell is none it knows", async () => {
    const one = homeToSetUp();
    await using claude = sessionIn(one, { env: { SHELL: "/usr/bin/fish" } });
    expect((await answer(claude, "setup_run"))[0]).toContain(ruled("shell-start-file-is-known", { shell: "/usr/bin/fish" }));
  });

  test("a file whose change is another than the one that was shown, and says to look again", async () => {
    const one = homeToSetUp();
    putJson(settingsAt(one), { env: { ...SETTINGS, BASH_MAX_TIMEOUT_MS: "5" } });
    const { shown, answer: said } = await setUp(one, item("environment"), { meanwhile: () => putJson(settingsAt(one), { env: {} }) });
    expect(shown).toContain("BASH_MAX_TIMEOUT_MS is set to");
    expect(said).toEqual(not(ruled("file-is-as-it-was-shown", { path: settingsAt(one) })));
    expect(jsonAt(settingsAt(one))).toEqual({ env: {} });
  });

  test("a start file that is a link out of the home, and settings where another value takes the place", async () => {
    const one = homeToSetUp();
    const outside = join(one.project, "shared.zshrc");
    put(outside, "theirs\n");
    symlinkSync(outside, startFile(one));
    expect((await setUp(one, item("claude-proxy"))).answer).toEqual(not(message("setup-item-not-written", { item: "claude-proxy", path: startFile(one), why: "outside", answer: "" })));
    expect(textAt(outside)).toBe("theirs\n");
    putJson(settingsAt(one), { permissions: "mine" });
    expect((await setUp(one, item("permission-mode"))).answer).toEqual(not(message("setup-item-not-written", { item: "permission-mode", path: settingsAt(one), why: "not-settings", answer: "" })));
    expect(jsonAt(settingsAt(one))).toEqual({ permissions: "mine" });
  });

  test("what the system does not let it write, with what the system said", async () => {
    const one = homeToSetUp();
    putJson(settingsAt(one), {});
    const { answer: said } = await setUp(one, item("permission-mode"), { meanwhile: () => chmodSync(one.claudeHome, 0o500) });
    chmodSync(one.claudeHome, 0o700);
    expect(said).toEqual(not(message("setup-item-not-written", { item: "permission-mode", path: settingsAt(one), why: "unwritten", answer: "EACCES" })));
    expect(jsonAt(settingsAt(one))).toEqual({});
  });

  test("everything, for a name that is no item, and for a word that goes with another item", async () => {
    const one = homeToSetUp();
    const before = everythingIn(one);
    const { shown, refused, answer: [words, failed] } = await setUp(one, item("environmant"));
    expect([shown, refused, failed]).toEqual(["", [words], true]);
    expect(words).toStartWith("bionic: Setup has no item “environmant” on this machine, so nothing was done.");
    expect((await setUp(one, { item: "environment", word: "abcdef" })).answer).toEqual(not(message("setup-word-is-for-notify", { item: "environment" })));
    expect(everythingIn(one)).toEqual(before);
  });
});

describe("the principal", () => {
  test("is shown each change whole before it is made, a yes makes it, and with a no or with nobody there nothing changes", async () => {
    const one = homeToSetUp();
    put(startFile(one), "export A=1\n");
    const before = everythingIn(one);
    await using claude = sessionIn(one);
    const declined = await call(claude, "setup_run", { all: true }, "person-no");
    const nobody = await claude.call(`${OWN_TOOL}setup_run`, { item: "environment" }, { answers: "another-hook" });
    expect([declined.before.decision, declined.ran, nobody.before.decision, nobody.ran]).toEqual(["asked", false, "asked", false]);
    expect(everythingIn(one)).toEqual(before);

    const accepted = await call(claude, "setup_run", { item: "claude-proxy" });
    for (const line of ["Do this on your word?", `is put into ${startFile(one)}`, ...CLAUDE_FUNCTION.trimEnd().split("\n")]) expect(accepted.before.reasons.join("\n")).toContain(line);
    expect(accepted.result).toEqual({ text: message("setup-item-written", { item: "claude-proxy", files: [startFile(one)] }), failed: false });
    expect(textAt(startFile(one))).toBe(`export A=1\n${between(CLAUDE_FUNCTION, MARKS.shellStart)}`);
  });

  test("is not asked where the tool would refuse, nor in auto mode, nor where the call only looks", async () => {
    const one = homeToSetUp();
    put(settingsAt(one), "{ // mine\n}");
    await using claude = sessionIn(one);
    for (const [tool, given, says] of [
      ["setup_run", { item: "environment" }, ruled("claude-settings-can-be-read", { path: settingsAt(one) })],
      ["setup_run", { item: "notify" }, ruled("notifications-have-a-topic", { topicFile: topicAt(one), topicName: "BIONIC_NTFY_TOPIC" })],
      ["setup_dependency", { name: "fzf", install: true }, ruled("setup-item-is-known", { job: "setup", item: "fzf", items: dependencyNames })],
    ] as const) {
      const { before: { decision, reasons }, ran } = await call(claude, tool, given);
      expect([tool, decision, ran, reasons]).toEqual([tool, "refused", false, [says]]);
    }
    for (const [tool, given] of [["setup_run", {}], ["setup_list", {}], ["setup_doctor", {}], ["setup_dependency", { name: "gh" }]] as const) expect([tool, (await call(claude, tool, given)).before.decision]).toEqual([tool, "none"]);

    await using auto = sessionIn(one, { mode: "auto" });
    const { before: { decision }, ran } = await call(auto, "setup_run", { item: "claude-proxy" });
    expect([decision, ran, existsSync(startFile(one))]).toEqual(["refused", false, false]);
  });

  test("says yes to a command, and it is given and not started", async () => {
    const one = homeToSetUp();
    putProgram(one, "brew");
    await using claude = sessionIn(one);
    const { before: { reasons }, result } = await call(claude, "setup_dependency", { name: "gh", install: true });
    expect([reasons.join("\n").includes("brew install gh --quiet"), result, startedOf(one)])
      .toEqual([true, { text: message("setup-command-to-type", { item: "tool:gh", command: "brew install gh --quiet", more: false }), failed: false }, null]);
  });
});

describe("setup run with every item", () => {
  test("writes what it can, gives each command, says what waits, and is asked about once", async () => {
    const one = homeToSetUp();
    putPlugins(one, { ...INSTALLED, "superpowers@bionic": { enabled: false } });
    put(startFile(one), "a\n", 0o400);
    const { shown, answer: [words, failed] } = await setUp(one, { item: null, word: null });
    for (const part of ["claude plugin enable superpowers@bionic", "brew install gh --quiet", "env.BASH_MAX_TIMEOUT_MS is set to", "**Ask first**"]) expect(shown).toContain(part);
    expect(failed).toBe(false);
    for (const part of [
      message("setup-command-to-type", { item: "dependency:superpowers", command: "claude plugin enable superpowers@bionic", more: false }),
      message("setup-item-written", { item: "environment", files: [settingsAt(one)] }), message("setup-item-written", { item: "working-principles", files: [instructionsAt(one)] }),
      ruled("read-only-file-stays", { path: startFile(one) }),
    ]) expect(words).toContain(part);
    expect(jsonAt(settingsAt(one))).toMatchObject({ env: SETTINGS, permissions: { defaultMode: "auto" } });
    expect([textAt(startFile(one)), startedOf(one)]).toEqual(["a\n", null]);
  });
});

describe("setup dependency", () => {
  const installed = (one: HomeToSetUp, name: string): Promise<Answer> => asSessionIn(one, async () => {
    const { says, failed } = worded(await dependency({ name, install: true }, await calledIn(one, "")));
    return [says.join("\n\n"), failed];
  });
  test("says whether a program is there, by its own name", async () => {
    const one = homeToSetUp();
    putProgram(one, "gh");
    await using claude = sessionIn(one);
    for (const [name, is] of [["gh", "there"], ["docker", "not-there"], ["motion", "not-known"]] as const) expect(await answer(claude, "setup_dependency", { name })).toEqual(done(message("setup-dependency", { name, is })));
    expect(await answer(claude, "setup_dependency", { name: "superpowers" })).toEqual(done(message("setup-dependency", { name: "superpowers", is: "waits" }), ruled("missing-plugin-comes-back-with-bionic", { plugin: "superpowers", bionic: "bionic@bionic" })));
    expect(await answer(claude, "setup_dependency", { name: "fzf" })).toEqual(not(ruled("setup-item-is-known", { job: "setup", item: "fzf", items: dependencyNames })));
    expect(startedOf(one)).toBeNull();
  });

  test.each<readonly [string, string]>([
    ["gh", "brew install gh --quiet"], ["@playwright/cli", "npm install -g @playwright/cli --silent"], ["notebooklm", "uv tool install notebooklm-py --quiet && notebooklm skill install"],
    ["motion", "pnpm store add motion@latest"], ["context7", "claude mcp add context7 -s user -- npx -y @upstash/context7-mcp@latest"],
    ["impeccable", "claude plugin install impeccable@bionic --scope user --yes"], ["document-skills", "claude plugin marketplace add anthropics/skills && claude plugin install document-skills@anthropic-agent-skills --scope user --yes"],
  ])("gives the command that installs %s and starts nothing", async (name, command) => {
    const one = homeToSetUp();
    for (const program of ["brew", "npm", "uv", "pnpm", "claude", "npx"]) putProgram(one, program);
    // With uv there its own tool is the one thing that is missing.
    expect(await installed(one, name)).toEqual(done(message("setup-command-to-type", { item: `tool:${name}`, command, more: false })));
    expect([startedOf(one), textAt(settingsAt(one))]).toEqual([null, null]);
  });
  test("has nothing to install where the program is there", async () => {
    const one = homeToSetUp();
    putProgram(one, "gh");
    expect(await installed(one, "gh")).toEqual(done(message("setup-item-done-before", { item: "tool:gh" })));
  });
});

describe("setup run with notify", () => {
  const TOPIC = "a-topic-of-this-test";
  function withTopic(): HomeToSetUp {
    const one = homeToSetUp();
    put(topicAt(one), `BIONIC_NTFY_TOPIC=${TOPIC}\n`);
    return one;
  }
  interface Got {
    readonly path: string;
    readonly title: string | null;
    readonly text: string;
    readonly kept: MachineSettings | null;
  }
  /** The service's stand-in on this machine, with what was kept as each message came. */
  async function withService<T>(one: HomeToSetUp, status: number, work: (service: string, got: readonly Got[]) => Promise<T>): Promise<T> {
    const got: Got[] = [];
    const server = Bun.serve({
      port: 0, hostname: "127.0.0.1",
      fetch: async (request) => {
        got.push({ path: new URL(request.url).pathname, title: request.headers.get("title"), text: await request.text(), kept: keptOf(one) });
        return new Response("{}", { status });
      },
    });
    try {
      return await work(`http://127.0.0.1:${server.port}`, got);
    } finally {
      await server.stop(true);
    }
  }
  const placeIn = (one: HomeToSetUp) => ({ topicFile: topicAt(one), topicName: "BIONIC_NTFY_TOPIC" });
  const readerOf = (one: HomeToSetUp) => keptOf(one)?.notifications?.reader;

  test("sends one message with a word, keeps before that what the word is judged by, and the word typed back sets it up", async () => {
    const one = withTopic();
    await withService(one, 200, async (service, got) => {
      const { shown, answer: said } = await setUp(one, item("notify"), { called: { service } });
      const word = /The word: ([a-p]{6})$/.exec(got[0]?.text ?? "")?.[1] ?? "";
      expect([got.length, got[0]?.path, got[0]?.title, word.length]).toEqual([1, `/${TOPIC}`, "bionic setup test", 6]);
      expect(got[0]?.kept?.notifications).toEqual({ ...placeIn(one), titlePrefix: "bionic", reader: { is: "asked", topicAndWord: digestOfTopicAndWord(TOPIC, word) } });
      expect(said).toEqual(done(message("setup-test-sent", placeIn(one))));
      expect([shown.includes(topicAt(one)), textAt(keptAt(one))?.includes(topicAt(one))]).toEqual([true, true]);
      for (const secret of [word, TOPIC]) expect([shown.includes(secret), said[0].includes(secret), textAt(keptAt(one))?.includes(secret)]).toEqual([false, false, false]);

      const isWrong = ruled("typed-word-is-the-one-sent", { topicName: "BIONIC_NTFY_TOPIC" });
      const wrong = await setUp(one, { item: "notify", word: "qqqqqq" });
      expect([wrong.refused, wrong.answer, readerOf(one)?.is]).toEqual([[isWrong], not(isWrong), "asked"]);
      const { refused, answer: right } = await setUp(one, { item: "notify", word: ` ${word.toUpperCase()} ` });
      expect([refused, right, readerOf(one)]).toEqual([[], done(message("setup-notify-confirmed", placeIn(one))), { is: "confirmed", topic: digestOf(TOPIC) }]);
      expect((await setUp(one, item("notify"), { called: { service } })).answer).toEqual(done(message("setup-item-done-before", { item: "notify" })));
      expect(got).toHaveLength(1);
    });
  });
  test("leaves the share of the machine that is kept beside it", async () => {
    const one = withTopic();
    keepNotified(one, { is: "confirmed", topic: digestOf("another topic") });
    await withService(one, 200, async (service) => { await setUp(one, item("notify"), { called: { service } }); });
    expect(keptOf(one)).toMatchObject({ sharePercent: 60, coresKeptBack: 2, notifications: { reader: { is: "asked" } } });
  });
  test("says that a message did not go and why, and nothing counts as read", async () => {
    const one = withTopic();
    await withService(one, 429, async (service) => {
      expect((await setUp(one, item("notify"), { called: { service } })).answer).toEqual(not(message("setup-test-not-sent", { ...placeIn(one), why: "refused", answer: "429" })));
    });
    expect(readerOf(one)?.is).toBe("asked");
  });
  test("sends nothing where what the word is judged by cannot be kept", async () => {
    const one = withTopic();
    const store = join(one.claudeHome, "bionic-3");
    await withService(one, 200, async (service, got) => {
      const { answer: [words, failed] } = await setUp(one, item("notify"), { called: { service }, meanwhile: () => chmodSync(store, 0o500) });
      chmodSync(store, 0o700);
      expect([failed, words.startsWith(message("setup-notify-not-kept", { fault: "" }).slice(0, 60)), words.includes("EACCES"), got.length]).toEqual([true, true, true, 0]);
    });
  });
  test("takes no word where none was sent", async () => {
    expect((await setUp(withTopic(), { item: "notify", word: "abcdef" })).answer).toEqual(not(message("setup-no-word-was-sent", {})));
  });
});

describe("setup doctor", () => {
  test("names what is wrong first, then what is not known, then what is worth knowing, and changes nothing", async () => {
    const one = homeToSetUp();
    const before = everythingIn(one);
    await using claude = sessionIn(one);
    const [words, failed] = await answer(claude, "setup_doctor");
    const at = ["things are wrong, and they come first", ruled("bionic-is-on-the-plugin-list", { bionic: "bionic@bionic", is: "absent" }), ruled("fact-is-known", { about: "bionic", what: "changes" }), ruled("choice-is-offered", { item: "working-principles" })].map((part) => words.indexOf(part));
    expect([failed, at.every((place) => place > 0), at]).toEqual([false, true, at.toSorted((a, b) => a - b)]);
    expect(words).toContain("In order: Bun, Claude Code, git, bionic:files, bionic:events, bionic:pages,");
    expect([words.includes("brew outdated"), everythingIn(one)]).toEqual([false, before]);
  });
  test("with updates it gives the two commands and starts neither", async () => {
    const one = homeToSetUp();
    for (const name of ["brew", "npm"]) putProgram(one, name);
    await using claude = sessionIn(one);
    const [words] = await answer(claude, "setup_doctor", { updates: true });
    expect(words).toEndWith(message("doctor-newer", { commands: ["env HOMEBREW_NO_AUTO_UPDATE=1 brew outdated --verbose", "npm outdated -g --json"] }));
    expect(startedOf(one)).toBeNull();
  });

  const report = (one: HomeToSetUp, events: readonly string[] = []): Promise<string> => asSessionIn(one, async () => worded(await doctor(false, await calledIn(one, null, { harness: { version: "2.1.358", events } }))).says.join("\n"));
  test("finds a page that was changed, a file that is missing and an event the list does not name, in a copy of the plugin", async () => {
    const one = homeToSetUp();
    const plugin = join(one.home, "plugin");
    for (const [path, text] of [
      [".claude-plugin/plugin.json", "{}"], ["hooks/hooks.json", JSON.stringify({ hooks: { Stop: [{ hooks: [{ tool: "turn-end" }] }] } })], ["ts/main.ts", "x"], ["context/working-principles.md", ""], ["commands/a.md", "b"],
      ["integrity/rendered.sha256", `${digestOf("a")}  commands/a.md\n${digestOf("b")}  commands/gone.md\n`],
    ] as const) put(join(plugin, path), text);
    const words = await report({ ...one, plugin }, ["turn-end", "before-skill"]);
    expect(words).toContain(ruled("pages-are-as-shipped", { pages: ["commands/a.md", "commands/gone.md"] }));
    expect(words).toContain(ruled("plugin-is-whole", { files: ["context/working-principles.md", "ccstatusline/settings.json", "commands/gone.md"], from: "not-known" }));
    expect(words).toContain(ruled("every-event-is-listed", { events: ["before-skill"], from: "not-known" }));
  });
  test("finds Claude Code's own memory switched on by the project, and the notes it kept", async () => {
    const one = homeToSetUp();
    const settings = join(one.project, ".claude/settings.json");
    putJson(settings, { env: { CLAUDE_CODE_DISABLE_AUTO_MEMORY: "0" } });
    const folder = join(one.claudeHome, "projects", one.project.replace(/[^A-Za-z0-9]/g, "-"), "memory");
    for (const name of ["a.md", "deep/b.md"]) put(join(folder, name), "x");
    expect(await report(one)).toContain(ruled("memory-stays-off-in-the-project", { name: "CLAUDE_CODE_DISABLE_AUTO_MEMORY", settings, folder, notes: 2 }));
    chmodSync(folder, 0);
    try {
      expect(await report(one)).toContain(ruled("fact-is-known", { about: folder, what: "project-notes" }));
    } finally {
      chmodSync(folder, 0o700);
    }
  });
  test("finds a later version in the catalog, another copy that runs, and a plugin of a version nobody tried", async () => {
    const one = homeToSetUp();
    putPlugins(one, { ...INSTALLED, "superpowers@bionic": { version: "7.1.0" } });
    const catalog = join(one.claudeHome, "plugins/marketplaces/bionic");
    putJson(join(one.claudeHome, "plugins/known_marketplaces.json"), { bionic: { source: { source: "github" }, installLocation: catalog } });
    putJson(join(catalog, ".claude-plugin/marketplace.json"), { plugins: [{ name: "bionic", source: "./payload" }] });
    putJson(join(catalog, "payload/.claude-plugin/plugin.json"), { version: "3.1.0" });
    const words = await report(one);
    expect(words).toContain(ruled("bionic-is-up-to-date", { installed: "3.0.0", offered: "3.1.0", is: "older" }));
    expect(words).toContain(ruled("session-runs-the-installed-copy", { runs: BIONIC_VERSION, from: SHIPPED, installed: join(one.claudeHome, "plugins/cache/bionic@bionic/3.0.0") }));
    expect(words).toContain(ruled("plugin-is-of-a-tried-version", { id: "superpowers@bionic", found: "7.1.0", from: "6.3.0", before: "7.0.0" }));
  });
});
