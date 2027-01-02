// The plugin as it ships, started through the stub by its own declaration, and copies of it with a change planted in one file.
import { spawnSync } from "node:child_process";
import { cpSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { succeeded } from "../../payload/ts/core/result.ts";
import { makeStore, type Store } from "../../payload/ts/system/store.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { type ClaudeCode, claudeCode, type Setting } from "../stub/claude-code.ts";
import { valueOf } from "../support/value-of.ts";

export const SHIPPED = join(ROOT, "payload");

/** A copy of what starts the core, with each file named by its path in the plugin changed. A change that changes nothing is a fault of the test. */
export function planted(changes: Readonly<Record<string, (text: string) => string>>): string {
  const folder = realpathSync(mkdtempSync(join(tmpdir(), "planted-plugin-")));
  for (const part of [".claude-plugin/plugin.json", "hooks/hooks.json", "ts"]) cpSync(join(SHIPPED, part), join(folder, part), { recursive: true });
  for (const [path, change] of Object.entries(changes)) {
    const text = readFileSync(join(folder, path), "utf8");
    const changed = change(text);
    if (changed === text) throw new Error(`nothing was changed in ${path}`);
    writeFileSync(join(folder, path), changed);
  }
  return folder;
}
/** Puts one text in place of another that must be there. */
export const instead = (from: string, to: string) => (text: string): string => text.replace(from, () => to);

/** The folder git itself lies in. The one in `/usr/bin` of a Mac looks up where that is at each start, which takes longer than most of what git is asked. */
const GIT_ITSELF = spawnSync("/usr/bin/git", ["--exec-path"], { encoding: "utf8" }).stdout.trim();
/** The path on which the Bun that runs this test is found, as the declaration asks for it. */
export const WITH_BUN = [dirname(process.execPath), ...(GIT_ITSELF === "" ? [] : [GIT_ITSELF]), "/usr/bin", "/bin"].join(":");

/** A project with a git folder, and the folder of a Claude Code that has run before. */
export interface World {
  readonly project: string;
  readonly git: string;
  readonly claudeHome: string;
}
export function world(): World {
  const top = realpathSync(mkdtempSync(join(tmpdir(), "world-")));
  const [project, claudeHome] = [join(top, "project"), join(top, "claude")];
  const git = join(project, ".git");
  for (const folder of [join(git, "objects"), join(git, "refs"), join(claudeHome, "sessions")]) mkdirSync(folder, { recursive: true });
  writeFileSync(join(git, "HEAD"), "ref: refs/heads/main\n");
  writeFileSync(join(claudeHome, "history.jsonl"), "");
  return { project, git, claudeHome };
}

/** A session with this plugin, in a project of its own where none is given. */
export function session(plugin: string = SHIPPED, setting: Partial<Setting> = {}, { project, claudeHome }: World = world()): ClaudeCode {
  return claudeCode({ plugin, project, ...setting, env: { PATH: WITH_BUN, CLAUDE_CONFIG_DIR: claudeHome, ...setting.env } });
}

/** The store of a world, for a test that looks into it or hands it to a part of the program. */
export const storeOf = async ({ project, git, claudeHome }: World): Promise<Store> => valueOf(await makeStore({ folder: project, gitFolder: succeeded(git), claudeHome }));
