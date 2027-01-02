// What bionic 2.x leaves, put there by the released shell itself, for a test of what this version makes of it: a run in a project, and its
// text in the two files of the principal's that it changes.
import { spawnSync } from "node:child_process";
import { mkdtempSync, realpathSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { FINAL_BUILD, writeTree } from "../../tools/ts/recorded.ts";

let home: string | undefined;
/** The folder that is the shell's home, with its tree in it, made at the first use. */
function homeOfTheShell(): string {
  if (home === undefined) {
    home = realpathSync(mkdtempSync(join(tmpdir(), "earlier-")));
    writeTree(FINAL_BUILD, join(home, "shell"));
  }
  return home;
}
/** Runs lines of the shell of the final build with its library loaded, in a folder. Its home is its own, unless another one is given. */
function byShell(folder: string, lines: string, words: readonly string[] = [], homes: Readonly<Record<string, string>> = {}): string {
  const own = homeOfTheShell();
  const ran = spawnSync("/bin/bash", ["-c", `. "${own}/shell/payload/scripts/lib/log.sh" && bionic_need keys.sh keys_at || exit 9\n${lines}`, "bash", ...words], {
    cwd: folder, encoding: "utf8", env: { PATH: process.env["PATH"] ?? "", HOME: own, TMPDIR: own, ...homes },
  });
  if (ran.status !== 0 || ran.stderr !== "") throw new Error(`the shell left no run: ${ran.status} ${ran.stderr}`);
  return ran.stdout;
}

/** How 2.x left the run. With `none` no file says its state, as while 2.x writes that file again. */
export type EarlierState = "open" | "delivered" | "abandoned" | "none";
/** The shell's own act in a project with a git folder: the log of a run put in its place, and the file of its step and state beside it. It gives the log's path there. */
export const leftByShell = (project: string, log: string, state: EarlierState): string =>
  byShell(project, `_log_copy_place "$1" && mkdir -p "$_LC_HOME" && : > "$_LC_COPY" && keys_at "$1" || exit 8\n[ "$2" = none ] || keys_write 4 "$2" || exit 7\nprintf %s "$_LC_COPY"`, [log, state]);
/** Where the shell keeps the log of a plan's run while the project has no git folder, as the shell says it. */
export const logByShell = (project: string, plan: string): string => byShell(project, `bionic_need reader.sh reader_log && reader_log "$1"`, [plan]).trim();
/** The shell's own setup of its text in a home that is made for a test: the function in the shell's start file and the working principles. */
export const textByShell = ({ home, claudeHome }: { readonly home: string; readonly claudeHome: string }): string =>
  byShell(home, "bionic_need env.sh rc_set && rc_set claude-proxy && principles_set", [], { HOME: home, CLAUDE_CONFIG_DIR: claudeHome, SHELL: "/bin/zsh" });
