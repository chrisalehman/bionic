// By how much a typed commit makes the text longer that every session is given, read from real repositories of git's: one that is
// bionic's source by its manifest, and one that is not.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { unlinkSync } from "node:fs";
import { join } from "node:path";
import { readCommand } from "../payload/ts/domain/shell-command/command-text.ts";
import { commitsIn } from "../payload/ts/domain/shell-command/git-commands.ts";
import { commandsRun } from "../payload/ts/domain/shell-command/where.ts";
import { loadedTextGrownBy } from "../payload/ts/operations/loaded-text.ts";
import { git } from "./support/host.ts";
import { committed, put, repositoryWorld } from "./support/run-on-disk.ts";

const LIMIT = 60_000;
const MANIFEST = "payload/.claude-plugin/plugin.json";
const [AGENT, STEP] = ["agents/one.md", "skills/canonical-sdlc/steps/4.md"];
/** A source of this name with two files of the text, of ten bytes each, and one file that is none of it. */
function source(name = "bionic"): string {
  const { project } = repositoryWorld();
  committed(project, { [MANIFEST]: `{ "name": "${name}", "version": "1" }\n`, [AGENT]: "123456789\n", [STEP]: "123456789\n", "agents/notes.txt": "1\n" });
  return project;
}
/** What the last commit of a command grows the text by, typed in this folder. */
async function grown(folder: string, command: string, ofTask = false): Promise<unknown> {
  const commit = commitsIn(commandsRun(readCommand({ raw: command }), { folder, variables: {} })).at(-1);
  if (commit === undefined) throw new Error(`no commit: ${command}`);
  return loadedTextGrownBy(commit, { ofTask });
}
const by = (bytes: number, ...files: readonly string[]): unknown => ({ bytes, files });

describe("LOADED-TEXT", () => {
  test("what is staged counts, and not what stands beside it in the worktree", async () => {
    const at = source();
    put(join(at, AGENT), "123456789\n12345\n");
    expect(await grown(at, "git commit -m x")).toEqual(by(0));
    git(at, "add", AGENT);
    put(join(at, AGENT), "a text that is longer still, and is not staged\n");
    expect(await grown(at, "git commit -m x")).toEqual(by(6, AGENT));
    expect(await grown(join(at, "agents"), "git commit -m x")).toEqual(by(6, AGENT));
  }, LIMIT);

  test("another file may be as much longer as it likes, and so may the text of any other project", async () => {
    const at = source();
    committed(at, { [AGENT]: "1234\n" });
    put(join(at, "agents/notes.txt"), "1".repeat(100));
    put(join(at, "agents/more/two.md"), "1".repeat(100));
    git(at, "add", ".");
    expect(await grown(at, "git commit -m x")).toEqual(by(0));
    const other = source("pond");
    put(join(other, AGENT), "123456789\n12345\n");
    expect(await grown(other, "git commit -am x")).toEqual(by(0));
    expect(await grown(at, `git -C ${other} commit -am x`)).toEqual(by(0));
  }, LIMIT);

  test("a git that cannot be asked is none that says the text does not grow", async () => {
    const at = source();
    put(join(at, AGENT), "123456789\n12345\n");
    expect(await grown(at, "git commit -am x")).toEqual(by(6, AGENT));
    git(at, "config", "filter.one.clean", "cat");
    await expect(grown(at, "git commit -am x")).rejects.toThrow("git did not say how long the text is");
  }, LIMIT);

  test("what one file grows by, another may pay for, and only the ones that grew are named", async () => {
    const at = source();
    put(join(at, AGENT), "123456789\n12345\n");
    put(join(at, STEP), "1234\n");
    expect(await grown(at, "git commit -am x")).toEqual(by(1, AGENT));
    unlinkSync(join(at, STEP));
    expect(await grown(at, "git commit -am x")).toEqual(by(0));
  }, LIMIT);

  test("what the command itself stages is measured where it stands", async () => {
    const at = source();
    put(join(at, AGENT), "123456789\n12345\n");
    put(join(at, "agents/two.md"), "1234\n");
    const [tracked, both] = [by(6, AGENT), by(11, AGENT, "agents/two.md")];
    for (const [command, gives] of [
      ["git add -A && git commit -m x", both], ["git add . && git commit -m x", both], ["git add agents/ && git commit -m x", both], [`git add ${at}/agents && git commit -m x`, both],
      ["git add -u && git commit -m x", tracked], ["git commit -a -m x", tracked], [`git add ${AGENT} && git commit -m x`, tracked], [`git commit -m x ${AGENT}`, tracked],
      ["git add skills && git commit -m x", by(0)], ["git add && git commit -m x", by(0)], ["cd agents && git add ../skills && git commit -m x", by(0)], ["cd agents && git add . && git commit -m x", both],
      // Where the words do not say what is taken, all counts that may be.
      ["git add 'agents/*.md' && git commit -m x", both], ["git add \"$FILES\" && git commit -m x", both], ["git add -p && git commit -m x", both], [`git add :/agents && git commit -m x`, both],
    ] as const) expect([command, await grown(at, command)]).toEqual([command, gives]);
  }, LIMIT);

  test("where the words do not say whether a file is taken, a shorter text on the disk takes nothing off what is staged", async () => {
    const at = source();
    put(join(at, AGENT), "123456789\n12345\n");
    git(at, "add", AGENT);
    put(join(at, AGENT), "1\n");
    expect(await grown(at, "git add \"$FILES\" && git commit -m x")).toEqual(by(6, AGENT));
    expect(await grown(at, "git add . && git commit -m x")).toEqual(by(0));
  }, LIMIT);

  test("a merge in a task's worktree is measured from what is merged in, and any other from the head", async () => {
    const at = source();
    git(at, "branch", "task");
    committed(at, { [AGENT]: "123456789\n12345\n" });
    git(at, "worktree", "add", "-q", join(at, ".worktrees/t1"), "task");
    const tree = join(at, ".worktrees/t1");
    committed(tree, { [STEP]: "123456789\n1\n" });
    git(tree, "merge", "-q", "--no-ff", "--no-commit", git(at, "rev-parse", "HEAD"));
    expect(await grown(tree, "git commit -m x", true)).toEqual(by(2, STEP));
    expect(await grown(tree, "git commit -m x")).toEqual(by(6, AGENT));
  }, LIMIT);

  test("a folder git knows no file of, which may hold some of the text, leaves it unknown", async () => {
    const at = source();
    put(join(at, "payload/context/new.md"), "1\n");
    const isRefused = (command: string): Promise<boolean> => grown(at, command).then(() => false, () => true);
    expect(await isRefused("git add -A && git commit -m x")).toBe(true);
    expect(await isRefused("git commit -m x")).toBe(false);
    git(at, "add", "payload/context/new.md");
    expect(await isRefused("git add -A && git commit -m x")).toBe(false);
  }, LIMIT);
});
