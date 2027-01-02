// What is read of a machine, in homes made for the test: which plugins count for a project, which programs and servers are there, and what
// is not known because only a program could say it. And what a change leaves of a file.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { succeeded } from "../payload/ts/core/result.ts";
import type { Health } from "../payload/ts/domain/install/health-rules.ts";
import { CLAUDE_FUNCTION } from "../payload/ts/domain/install/text-files.ts";
import { changeFiles } from "../payload/ts/operations/machine-changed.ts";
import { changedPlaces, machineFound, type Places, placesOf } from "../payload/ts/operations/machine-found.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { MARKS } from "../payload/ts/system/earlier-version.ts";
import { readEnvironment } from "../payload/ts/system/environment.ts";
import { SHIPPED } from "./start/planted.ts";
import { asSessionIn, type HomeToSetUp, homeToSetUp, jsonAt, put, putJson, putProgram, textAt } from "./support/home-to-set-up.ts";
import { valueOf } from "./support/value-of.ts";

const placesIn = (one: HomeToSetUp): Places => ({ home: one.home, claudeHome: one.claudeHome, plugin: one.plugin, project: one.project, temp: one.temp, shell: "/bin/zsh" });
const found = (one: HomeToSetUp): Promise<Health["machine"]> => asSessionIn(one, () => machineFound(placesIn(one), null));
const listAt = ({ claudeHome }: HomeToSetUp): string => join(claudeHome, "plugins/installed_plugins.json");

describe("where a reading begins", () => {
  test("is what the session's environment says, and a folder it does not name is told by its name", () => {
    const named = { HOME: "/h", CLAUDE_PROJECT_DIR: "/p", CLAUDE_PLUGIN_ROOT: "/b", TMPDIR: "/t", SHELL: "/bin/bash" };
    const places = valueOf(placesOf(readEnvironment(named)));
    expect(places).toEqual({ home: "/h", claudeHome: "/h/.claude", plugin: "/b", project: "/p", temp: "/t", shell: "/bin/bash" });
    expect(changedPlaces(places)).toEqual({ settings: "/h/.claude/settings.json", pluginList: "/h/.claude/plugins/installed_plugins.json", shellStart: "/h/.bashrc", instructions: "/h/.claude/CLAUDE.md" });
    expect(changedPlaces({ ...places, shell: null }).shellStart).toBeNull();
    for (const name of ["HOME", "CLAUDE_PROJECT_DIR", "CLAUDE_PLUGIN_ROOT"] as const) expect(placesOf(readEnvironment({ ...named, [name]: "" }))).toEqual({ ok: false, error: { name, why: "absent" } });
  });
});

describe("the plugins", () => {
  test("are those of the principal and of this project, and the project's settings decide before the principal's whether one is on", async () => {
    const one = homeToSetUp();
    const at = (scope: string, version: string, projectPath?: string) => ({ scope, version, installPath: `/copies/${version}`, ...(projectPath === undefined ? {} : { projectPath }) });
    putJson(listAt(one), { version: 2, plugins: {
      "both@a": [at("project", "1", one.project), at("user", "2")], "theirs@a": [at("project", "3", "/another")], "ours@a": [at("local", "4", one.project)], "single@a": at("user", "5"), "off@a": [at("user", "6")], "unsaid@a": [at("user", "7")],
    } });
    putJson(join(one.claudeHome, "settings.json"), { enabledPlugins: { "both@a": true, "ours@a": false, "single@a": true, "off@a": true } });
    putJson(join(one.project, ".claude/settings.json"), { enabledPlugins: { "ours@a": true, "off@a": true } });
    putJson(join(one.project, ".claude/settings.local.json"), { enabledPlugins: { "off@a": false } });
    expect((await found(one)).plugins).toEqual([
      { id: "both@a", enabled: true, version: "2", folder: "/copies/2" }, { id: "ours@a", enabled: true, version: "4", folder: "/copies/4" }, { id: "single@a", enabled: true, version: "5", folder: "/copies/5" },
      { id: "off@a", enabled: false, version: "6", folder: "/copies/6" }, { id: "unsaid@a", enabled: false, version: "7", folder: "/copies/7" },
    ]);
  });
  test("are none where no list is there, and not known where the list or the settings cannot be read", async () => {
    const one = homeToSetUp();
    expect((await found(one)).plugins).toEqual([]);
    put(listAt(one), "{ cut");
    expect((await found(one)).plugins).toBeNull();
    putJson(listAt(one), {});
    put(join(one.claudeHome, "settings.json"), "[1]");
    expect([(await found(one)).plugins, (await found(one)).settings]).toEqual([null, null]);
  });
});

describe("the programs", () => {
  test("of npm lie beside a place programs are in, and are not known where neither they nor npm is there", async () => {
    const one = homeToSetUp();
    expect((await found(one)).programs).toMatchObject({ "ccstatusline": "not-known", "@playwright/cli": "not-known" });
    putJson(join(one.programs, "../lib/node_modules/@playwright/cli/package.json"), {});
    expect((await found(one)).programs).toMatchObject({ "ccstatusline": "not-known", "@playwright/cli": true });
    putProgram(one, "npm");
    expect((await found(one)).programs).toMatchObject({ "ccstatusline": false, "@playwright/cli": true });
  });
  test.each<readonly [string, string, boolean | "not-known"]>([
    ["its name and a version", "x\u0001motion@12.1.0\u0001", true], ["at the very beginning", "motion@1", true], ["another package whose name ends so", "framer-motion@12.1.0 @a/motion@1", false],
    ["both, the other one first", "framer-motion@12.1.0\u0001motion@3.0.0", true], ["its name and no version", "motion@latest", false],
  ])("of pnpm are read from the index of its store: %s", async (_, index, is) => {
    const one = homeToSetUp();
    put(join(one.home, ".local/share/pnpm/store/v11/index.db"), index);
    expect((await found(one)).programs.motion).toBe("not-known");
    putProgram(one, "pnpm");
    expect((await found(one)).programs.motion).toBe(is);
  });
  test("of pnpm and of npm are not known where a place that may hold them cannot be read", async () => {
    const one = homeToSetUp();
    for (const name of ["pnpm", "npm"]) putProgram(one, name);
    put(join(one.home, ".local/share/pnpm/store/v11/index.db"), "xx other@1.0.0 xx");
    const shut = [join(one.home, "Library/pnpm/store"), join(dirname(one.programs), "lib/node_modules")];
    for (const folder of shut) mkdirSync(folder, { recursive: true });
    for (const folder of shut) chmodSync(folder, 0);
    const { programs } = await found(one);
    for (const folder of shut) chmodSync(folder, 0o700);
    expect([programs.motion, programs["@playwright/cli"]]).toEqual(["not-known", "not-known"]);
    const again = (await found(one)).programs;
    expect([again.motion, again["@playwright/cli"]]).toEqual([false, false]);
  });
  test("of pnpm are not known where its store has no index", async () => {
    const one = homeToSetUp();
    putProgram(one, "pnpm");
    mkdirSync(join(one.home, "Library/pnpm/store/v10"), { recursive: true });
    expect((await found(one)).programs.motion).toBe("not-known");
  });
  test("that are servers of tools are known by the principal's settings, by those for this project and by the project's own, and only by their names", async () => {
    for (const [put, there] of [
      [(one: HomeToSetUp) => putJson(join(one.home, ".claude.json"), { mcpServers: { context7: { env: { KEY: "a-key-of-theirs" } } } }), true],
      [(one: HomeToSetUp) => putJson(join(one.claudeHome, ".claude.json"), { projects: { [one.project]: { mcpServers: { context7: {} } } } }), true],
      [(one: HomeToSetUp) => putJson(join(one.project, ".mcp.json"), { mcpServers: { context7: {} } }), true],
      [(one: HomeToSetUp) => putJson(join(one.home, ".claude.json"), { projects: { "/another": { mcpServers: { context7: {} } } } }), false],
      [() => {}, false],
    ] as const) {
      const one = homeToSetUp();
      put(one);
      const machine = await found(one);
      expect([machine.programs.context7, machine.programs["chrome-devtools"], JSON.stringify(machine).includes("a-key-of-theirs")]).toEqual([there, false, false]);
    }
    const one = homeToSetUp();
    put(join(one.home, ".claude.json"), "{ cut");
    expect((await found(one)).programs.context7).toBe("not-known");
  });
  test("that are skills are there where their page is, and a download that was cut short is none", async () => {
    const one = homeToSetUp();
    mkdirSync(join(one.claudeHome, "skills/humanizer"), { recursive: true });
    expect([(await found(one)).programs.humanizer, (await found(one)).notebookSkill]).toEqual([false, false]);
    for (const name of ["humanizer", "notebooklm"]) put(join(one.claudeHome, "skills", name, "SKILL.md"), "x");
    expect([(await found(one)).programs.humanizer, (await found(one)).notebookSkill]).toEqual([true, true]);
    chmodSync(join(one.claudeHome, "skills"), 0);
    expect([(await found(one)).programs.humanizer, (await found(one)).notebookSkill]).toEqual(["not-known", "not-known"]);
    chmodSync(join(one.claudeHome, "skills"), 0o700);
  });
});

describe("the layout of the status line", () => {
  test("is bionic's whatever version its program wrote into it, and another one where anything else differs or nobody can read it", async () => {
    const one = homeToSetUp();
    const path = join(one.home, ".config/ccstatusline/settings.json");
    const shipped = JSON.parse(readFileSync(join(SHIPPED, "ccstatusline/settings.json"), "utf8")) as Readonly<Record<string, unknown>>;
    expect((await found(one)).disk.layout).toEqual({ path, is: "absent" });
    putJson(path, { ...shipped, version: 99 });
    expect((await found(one)).disk.layout).toEqual({ path, is: "ours" });
    putJson(path, { ...shipped, more: true });
    expect((await found(one)).disk.layout).toEqual({ path, is: "other" });
    put(path, "{ cut");
    expect((await found(one)).disk.layout).toEqual({ path, is: "other" });
  });
});

describe("a change of the principal's files", () => {
  const change = async (one: HomeToSetUp, ...changes: Parameters<typeof changeFiles>[0]) => changeFiles(changes, { ...placesIn(one), ...changedPlaces(placesIn(one)) }, clock);

  test("leaves every other letter of the file, and a file that holds no object, or is not there to take anything out of, as it is", async () => {
    const one = homeToSetUp();
    const path = join(one.claudeHome, "settings.json");
    const auto = { changes: "claude-setting", member: ["permissions", "defaultMode"], to: "auto" } as const;
    expect(await change(one, { ...auto, to: null })).toEqual(succeeded([path]));
    expect(textAt(path)).toBeNull();
    const theirs = '{ "20": 1.0, "3": 12345678901234567890,\n\t"permissions": {"defaultMode": "plan", "allow": [ ]} }';
    put(path, theirs);
    expect(await change(one, auto)).toEqual(succeeded([path]));
    expect(textAt(path)).toBe(theirs.replace("plan", "auto"));
    for (const text of ["[]", "{ cut", "", '{"permissions": "theirs"}']) {
      put(path, text);
      expect([text, await change(one, auto), textAt(path)]).toEqual([text, { ok: false, error: { path, why: "not-settings", answer: "" } }, text]);
    }
  });
  test("takes the text between the marks out again, and the file is what it was before it was put there", async () => {
    const one = homeToSetUp();
    const file = join(one.home, ".zshrc");
    put(file, "export A=1\n\n");
    expect(await change(one, { changes: "marked-text", file: "shell-start", to: CLAUDE_FUNCTION })).toEqual(succeeded([file]));
    expect(textAt(file)).toBe(`export A=1\n\n${MARKS.shellStart.start}\n${CLAUDE_FUNCTION}${MARKS.shellStart.end}\n`);
    expect(await change(one, { changes: "marked-text", file: "shell-start", to: null })).toEqual(succeeded([file]));
    expect(textAt(file)).toBe("export A=1\n\n");
    expect(await change(one, { changes: "marked-text", file: "instructions", to: null })).toEqual(succeeded([join(one.claudeHome, "CLAUDE.md")]));
    expect(textAt(join(one.claudeHome, "CLAUDE.md"))).toBeNull();
  });
  test("stops at the first that cannot be made, and keeps the entries other projects have of a plugin", async () => {
    const one = homeToSetUp();
    putJson(listAt(one), { version: 2, plugins: { "p@a": [{ scope: "project", projectPath: "/another" }] } });
    putJson(join(one.claudeHome, "settings.json"), { enabledPlugins: [] });
    const path = join(one.claudeHome, "settings.json");
    expect(await change(one, { changes: "plugin-list", plugin: "p@a", copy: "/copies/1.2.3" }, { changes: "claude-setting", member: ["enabledPlugins", "p@a"], to: true }, { changes: "claude-setting", member: ["model"], to: "x" }))
      .toEqual({ ok: false, error: { path, why: "not-settings", answer: "" } });
    expect(jsonAt(path)).toEqual({ enabledPlugins: [] });
    expect(jsonAt(listAt(one))).toMatchObject({ version: 2, plugins: { "p@a": [{ scope: "project", projectPath: "/another" }, { scope: "user", installPath: "/copies/1.2.3", version: "1.2.3" }] } });
  });
});
