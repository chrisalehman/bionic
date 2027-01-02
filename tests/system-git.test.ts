// git, as the core starts it: nothing a repository keeps for git to run runs inside any command of the list, and what git prints is a
// value or a refusal.
import "./preload.ts";
import { afterEach, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, renameSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, join } from "node:path";
import { fixedName, type OwnedPath } from "../payload/ts/core/ids.ts";
import { maskCommand } from "../payload/ts/core/mask.ts";
import { failed, type Result, succeeded } from "../payload/ts/core/result.ts";
import { askGit, COMMANDS, type Commit, type GitCommand, type NotAnswered, type ProgramKind, type Setting } from "../payload/ts/system/git.ts";
import { protectedStore, worktreesFolder } from "../payload/ts/system/owned.ts";
import { gitFolderOver } from "../payload/ts/system/paths.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import { codeHost, git } from "./support/host.ts";

/** Milliseconds for one test. Each starts git some dozens of times, which a busy machine can draw out past the runner's own limit. */
const LIMIT = 120_000;
const fresh = (): string => realpathSync(mkdtempSync(join(tmpdir(), "git-")));
const ask = <Gives>(command: GitCommand<Gives>): Promise<Result<Gives, NotAnswered>> => askGit(command, deadlineIn(60_000));
/** A commit as git's own answer gives it, which is the one way to have one. */
function commitNamed(text: string): Commit {
  const read = COMMANDS.commitAt("/", { name: "HEAD" }).reads({ raw: `${text}\n` });
  if (!read.ok || read.value === null) throw new Error(`no commit: ${text}`);
  return read.value;
}
const at = (folder: string, name: string): Commit => commitNamed(git(folder, "rev-parse", name));

// ---- a repository with work for every command of the list

interface Repository {
  readonly clone: string;
  readonly bare: string;
  readonly place: (name: "landing" | "behind" | "gone") => OwnedPath;
  readonly folder: (name: "landing" | "behind" | "gone") => string;
  readonly first: Commit;
  readonly main: Commit;
  readonly task: Commit;
  readonly clash: Commit;
}
const NAMES = { landing: fixedName("landing"), behind: fixedName("behind"), gone: fixedName("gone") } as const;

/** With links, a nested repository stands in the index as `x`: at one commit from the first file on, and at another in the clash. */
function repository(links?: { readonly first: string; readonly later: string }): Repository {
  const { clone, bare } = codeHost();
  const write = (name: string, text: string, message: string): void => {
    writeFileSync(join(clone, name), text);
    git(clone, "add", name);
    git(clone, "commit", "-q", "-m", message);
  };
  const link = (commit: string | undefined): void => { if (commit !== undefined) git(clone, "update-index", "--add", "--cacheinfo", `160000,${commit},x`); };
  git(clone, "config", "extensions.worktreeConfig", "true");
  writeFileSync(join(clone, ".git/info/exclude"), ".worktrees/\n");
  write(".gitattributes", "*.txt filter=planted diff=planted merge=planted\n", "the attributes");
  link(links?.first);
  write("a.txt", "one\n", "the first file");
  const first = at(clone, "HEAD");
  git(clone, "checkout", "-q", "-b", "task");
  write("b.txt", "task\n", "a task");
  git(clone, "checkout", "-q", "-b", "clash", first);
  link(links?.later);
  write("a.txt", "two\n", "a clash");
  git(clone, "checkout", "-q", "main");
  write("a.txt", "three\n", "the head");
  git(clone, "branch", "side", first);
  const folder = (name: keyof typeof NAMES): string => join(clone, ".worktrees", name);
  git(clone, "worktree", "add", "-q", "-b", "behind", folder("behind"), first);
  git(clone, "worktree", "add", "-q", "-b", "gone", folder("gone"), first);
  const owner = worktreesFolder(clone);
  if (!owner.ok) throw new Error(owner.error.why);
  return { clone, bare, folder, place: (name) => ({ owner: owner.value, names: [NAMES[name]] }), first, main: at(clone, "main"), task: at(clone, "task"), clash: at(clone, "clash") };
}

/** git's refusal of a merge it could not finish. */
const STOPPED = Symbol("stopped");
/** The settings of a repository as git prints them in lines, with those of the file that one of this machine may ship with, which has no scope: a test's own git is told to leave that file out. */
const settingsOf = (folder: string): readonly Setting[] =>
  spawnSync("env", ["-u", "GIT_CONFIG_NOSYSTEM", "git", "config", "--list", "--show-scope", "--show-origin"], { cwd: folder, encoding: "utf8" }).stdout.split("\n").flatMap((line) => {
    const [, scope, file = "", name = "", value = ""] = /^(local|unknown)\tfile:([^\t]+)\t([^=]+)=(.*)$/.exec(line) ?? [];
    return scope === undefined ? [] : [{ name, value, file, scope: scope === "unknown" ? "unknown" : "repository" }];
  });

const matching: (pattern: RegExp) => unknown = expect.stringMatching;
/** One of each command of the list, and what it does where nothing stops it. They follow on from each other. */
type Sample = readonly [command: GitCommand<unknown>, gives: unknown, before?: () => void];
function samples({ clone, bare, place, folder, first, main, task, clash }: Repository): Readonly<Record<keyof typeof COMMANDS, readonly Sample[]>> {
  const landing = folder("landing");
  const top = git(clone, "ls-tree", task).split("\n").map((line) => ({ name: line.split("\t")[1] ?? "", line }));
  return {
    version: [[COMMANDS.version(clone), spawnSync("git", ["--version"], { encoding: "utf8" }).stdout.trimEnd()]],
    top: [[COMMANDS.top(folder("behind")), folder("behind")]],
    settings: [[COMMANDS.settings(clone), settingsOf(clone)]],
    nested: [[COMMANDS.nested(clone), []]],
    status: [[COMMANDS.status(clone), []]],
    tracks: [[COMMANDS.tracks(clone, { file: "a.txt" }), true], [COMMANDS.tracks(clone, { file: "none.txt" }), false], [COMMANDS.tracks(clone, { file: "*.txt" }), false]],
    commitAt: [[COMMANDS.commitAt(clone, { name: "HEAD" }), main], [COMMANDS.commitAt(clone, { name: "refs/heads/task" }), task], [COMMANDS.commitAt(clone, { name: "none" }), null], [COMMANDS.commitAt(clone, { name: "--help" }), null]],
    commitsSince: [[COMMANDS.commitsSince(clone, { branch: "main", since: first }), [main]], [COMMANDS.commitsSince(clone, { branch: "main", since: main }), []]],
    everyCommitSince: [[COMMANDS.everyCommitSince(clone, { branch: "task", since: first }), [task]], [COMMANDS.everyCommitSince(clone, { branch: "main", since: main }), []]],
    commitsMadeIn: [[COMMANDS.commitsMadeIn(folder("behind")), []], [COMMANDS.commitsMadeIn(clone), [main, clash, task, first, at(clone, `${first}~1`), at(clone, `${first}~2`)]]],
    changesSince: [[COMMANDS.changesSince(clone, { branch: "main", since: first }), [{ commit: main, paths: ["a.txt"] }]], [COMMANDS.changesSince(clone, { branch: "main", since: main }), []]],
    commitsAhead: [[COMMANDS.commitsAhead(folder("behind"), { of: main }), 0], [COMMANDS.commitsAhead(clone, { of: first }), 1]],
    filesAhead: [[COMMANDS.filesAhead(folder("behind"), { of: main }), []], [COMMANDS.filesAhead(clone, { of: task }), ["a.txt"]]],
    filesAt: [[COMMANDS.filesAt(folder("behind"), { commit: task }), [".gitattributes", "a.txt", "b.txt"]]],
    sizesAt: [[COMMANDS.sizesAt(folder("behind"), { commit: task }), [{ path: ".gitattributes", bytes: 48 }, { path: "a.txt", bytes: 4 }, { path: "b.txt", bytes: 5 }]]],
    sizesInIndex: [[COMMANDS.sizesInIndex(clone), [{ path: ".gitattributes", bytes: 48 }, { path: "a.txt", bytes: 6 }]]],
    fileAt: [[COMMANDS.fileAt(folder("behind"), { commit: task, path: "b.txt" }), { raw: "task\n" }], [COMMANDS.fileAt(clone, { commit: first, path: "a.txt" }), { raw: "one\n" }]],
    isHeldBy: [[COMMANDS.isHeldBy(clone, { commit: first, by: task }), true], [COMMANDS.isHeldBy(clone, { commit: main, by: main }), true], [COMMANDS.isHeldBy(clone, { commit: task, by: main }), false]],
    holdsLine: [[COMMANDS.holdsLine(clone, { commit: task, files: "*.txt", pattern: "^task$" }), true], [COMMANDS.holdsLine(clone, { commit: main, files: "*.txt", pattern: "^task$" }), false]],
    remoteAddress: [[COMMANDS.remoteAddress(clone, { remote: "origin" }), { raw: bare }], [COMMANDS.remoteAddress(clone, { remote: "none" }), null]],
    branchAt: [[COMMANDS.branchAt(clone), "main"], [COMMANDS.branchAt(folder("behind")), "behind"]],
    branchesAndTags: [[COMMANDS.branchesAndTags(clone), ["behind", "clash", "gone", "main", "side", "task"].map((name) => `refs/heads/${name}`)]],
    takesForABranch: [
      ...["wt/T1", "main", "a.b"].map((name) => [COMMANDS.takesForABranch(clone, { name }), true] as const),
      // The last is git's own shorthand for the branch that was checked out before, and no name.
      ...["a..b", "HEAD", "a b", "a.lock", "-b", "", "@{-1}"].map((name) => [COMMANDS.takesForABranch(clone, { name }), false] as const),
    ],
    headOf: [
      [COMMANDS.headOf(clone, { branch: "task" }), { branch: "task", commit: task, subject: { raw: "a task" } }], [COMMANDS.headOf(clone, { branch: "none" }), null],
      // git answers for a name with what stands below it as well.
      [COMMANDS.headOf(clone, { branch: "wt" }), null, () => { mkdirSync(join(clone, ".git/refs/heads/wt"), { recursive: true }); writeFileSync(join(clone, ".git/refs/heads/wt/below"), `${task}\n`); }],
    ],
    pushSettings: [[COMMANDS.pushSettings(clone), []]],
    // The tag is written where git keeps one, since git's own making of it runs a hook.
    tagsOf: [[COMMANDS.tagsOf(clone, { branch: "main", head: main }), [{ tag: "begun", commit: first, behind: 1 }], () => { writeFileSync(join(clone, ".git/refs/tags/begun"), `${first}\n`); }]],
    lineage: [[COMMANDS.lineage(clone, { from: main, since: first }), [{ commit: main, tree: git(clone, "rev-parse", `${main}^{tree}`), parents: [first] }]], [COMMANDS.lineage(clone, { from: main, since: main }), []]],
    mergedTree: [[COMMANDS.mergedTree(clone, { into: first, commit: task }), git(clone, "rev-parse", `${task}^{tree}`)], [COMMANDS.mergedTree(clone, { into: task, commit: clash }), git(clone, "merge-tree", "--write-tree", task, clash)], [COMMANDS.mergedTree(clone, { into: main, commit: clash }), null]],
    worktrees: [[COMMANDS.worktrees(clone), [{ path: clone, commit: main, branch: "main" }, { path: folder("behind"), commit: first, branch: "behind" }, { path: folder("gone"), commit: first, branch: "gone" }]]],
    addWorktree: [[COMMANDS.addWorktree(clone, { at: place("landing"), branch: null, commit: main }), null]],
    merge: [[COMMANDS.merge(landing, { commit: task, message: maskCommand({ raw: "a landing" }) }), null], [COMMANDS.merge(landing, { commit: clash, message: maskCommand({ raw: "a landing that stops" }) }), STOPPED]],
    changedSinceTheMerge: [[COMMANDS.changedSinceTheMerge(landing), []], [COMMANDS.changedSinceTheMerge(landing), ["b.txt"], () => { writeFileSync(join(landing, "b.txt"), "changed\n"); }]],
    abandonMerge: [[COMMANDS.abandonMerge(clone, { at: place("landing") }), null]],
    commitMerge: [
      [COMMANDS.merge(landing, { commit: clash, message: maskCommand({ raw: "a landing that stops" }) }), STOPPED],
      [COMMANDS.commitMerge(landing, { files: ["a.txt"] }), null, () => { writeFileSync(join(landing, "a.txt"), "settled\n"); }],
    ],
    moveBranch: [[COMMANDS.moveBranch(clone, { branch: "side", from: first, to: main }), null]],
    fastForward: [[COMMANDS.fastForward(folder("behind"), { to: main }), null]],
    removeWorktree: [[COMMANDS.removeWorktree(clone, { at: place("gone") }), null]],
    messagesSince: [[COMMANDS.messagesSince(clone, { head: task, since: first }), { raw: "a task\n\n" }], [COMMANDS.messagesSince(clone, { head: first, since: first }), { raw: "" }]],
    linesBetween: [[COMMANDS.linesBetween(clone, { from: first, to: task }), { raw: `${git(clone, "diff", first, task)}\n` }], [COMMANDS.linesBetween(clone, { from: first, to: first }), { raw: "" }]],
    topOf: [[COMMANDS.topOf(folder("behind"), { commit: task }), top]],
    makeTree: [[COMMANDS.makeTree(clone, { listed: top }), git(clone, "rev-parse", `${task}^{tree}`)]],
    commitOfTree: [[COMMANDS.commitOfTree(clone, { tree: git(clone, "rev-parse", `${task}^{tree}`), message: maskCommand({ raw: "the files alone" }) }), matching(/^[0-9a-f]{40}$/)]],
  };
}

/** Every command of the list, in an order in which each has its work: what it was to give, and what it gave. */
async function walk(one: Repository, after: (asked: string) => void = () => {}): Promise<{ readonly asked: string; readonly gives: unknown; readonly gave: Result<unknown, NotAnswered> }[]> {
  const found: { readonly asked: string; readonly gives: unknown; readonly gave: Result<unknown, NotAnswered> }[] = [];
  for (const [asked, list] of Object.entries(samples(one))) {
    for (const [command, gives, before] of list) {
      before?.();
      found.push({ asked, gives: gives === STOPPED ? failed({ why: "refused", code: 1, said: { raw: "" } }) : succeeded(gives), gave: await ask(command) });
    }
    after(asked);
  }
  return found;
}

/** A program that leaves its name behind when it runs, and does nothing more that matters. */
function witness(): { readonly program: (name: string, rest?: string) => string; readonly ran: () => readonly string[]; readonly forget: () => void } {
  const [programs, left] = [fresh(), fresh()];
  return {
    program: (name, rest = "cat") => {
      const path = join(programs, name);
      writeFileSync(path, `#!/bin/sh\n: > '${left}/${name}'\n${rest}\n`, { mode: 0o755 });
      return path;
    },
    ran: () => readdirSync(left).sort(),
    forget: () => { for (const name of readdirSync(left)) unlinkSync(join(left, name)); },
  };
}

// ---- what does not run

const PATH = process.env["PATH"];
afterEach(() => { process.env["PATH"] = PATH; });

describe("GIT-CHILD", () => {
  const HOOKS = ["post-checkout", "pre-commit", "pre-merge-commit", "prepare-commit-msg", "commit-msg", "post-commit", "post-merge", "post-index-change", "reference-transaction", "pre-auto-gc", "post-rewrite"];

  test("every command of the list does its work, and no hook and no file-system monitor of the repository runs in any", async () => {
    for (const own of [false, true]) {
      const one = repository();
      const { program, ran } = witness();
      const hooks = join(one.clone, own ? "hooks" : ".git/hooks");
      mkdirSync(hooks, { recursive: true });
      for (const name of HOOKS) writeFileSync(join(hooks, name), readFileSync(program(name, "exit 0")), { mode: 0o755 });
      if (own) {
        git(one.clone, "config", "core.hooksPath", hooks);
        appendFileSync(join(one.clone, ".git/info/exclude"), "hooks/\n");
      }
      git(one.clone, "config", "core.fsmonitor", program("monitor", "exit 1"));

      for (const { asked, gives, gave } of await walk(one)) expect<unknown>({ asked, gave }).toEqual({ asked, gave: gives });
      expect(ran()).toEqual([]);

      // git itself runs them in these very commands.
      git(one.clone, "merge", "-q", "--no-ff", "-m", "by git itself", "task");
      git(one.clone, "worktree", "remove", one.folder("behind"));
      for (const name of ["monitor", "post-merge", "pre-merge-commit", "reference-transaction"]) expect(ran()).toContain(name);
    }
  }, LIMIT);

  /** For each kind of the closed table the settings that are of it, and what stands round the program where that is not all. */
  const PLANTED: Readonly<Record<ProgramKind, readonly (readonly [setting: string, before?: string, after?: string])[]>> = {
    filter: [["filter.planted.clean"], ["filter.planted.smudge"], ["filter.planted.process"]],
    "merge driver": [["merge.planted.driver"]],
    "outside diff": [["diff.external"], ["diff.planted.command"]],
    "conversion to text": [["diff.planted.textconv"]],
    ssh: [["core.sshcommand"]],
    proxy: [["core.gitproxy", "", " for host.invalid"]],
    "password prompt": [["core.askpass"]],
    editor: [["core.editor"], ["sequence.editor"]],
    pager: [["core.pager"], ["pager.status"]],
    signing: [["gpg.program"], ["gpg.ssh.program"], ["gpg.ssh.defaultkeycommand"]],
    "branches of another store": [["core.alternaterefscommand"]],
    "credential helper": [["credential.helper"], ["credential.https://host.invalid/.helper"]],
    "remote's own program": [["remote.origin.uploadpack"], ["remote.origin.receivepack"], ["remote.origin.vcs"]],
    "submodule's update": [["submodule.a.b.update", "!"]],
    hook: [["hook.planted.command"]],
  };
  /** As a file of settings has it. */
  function lines(setting: string, value: string): string {
    const [, section = "", between, name = ""] = /^([^.]+)\.(?:(.*)\.)?([^.]+)$/.exec(setting) ?? [];
    return `[${section}${between === undefined ? "" : ` "${between}"`}]\n\t${name} = ${value}\n`;
  }
  /** Each puts the lines in its place, and says in which file they stand for a command that starts in a folder. */
  const PLACES: readonly (readonly [string, (clone: string, text: string) => (folder: string) => string])[] = [
    ["the repository's own settings", (clone, text) => {
      appendFileSync(join(clone, ".git/config"), text);
      return () => join(clone, ".git/config");
    }],
    ["the worktree's settings", (clone, text) => {
      const file = (folder: string): string => join(clone, ".git", folder === clone ? "" : join("worktrees", basename(folder)), "config.worktree");
      for (const folder of [clone, "landing", "behind", "gone"]) writeFileSync(file(folder), text);
      return file;
    }],
    ["a file the settings include", (clone, text) => {
      appendFileSync(join(clone, ".git/config"), "[include]\n\tpath = more/included\n");
      mkdirSync(join(clone, ".git/more"), { recursive: true });
      writeFileSync(join(clone, ".git/more/included"), text);
      return () => join(clone, ".git/more/included");
    }],
  ];
  for (const [where, plant] of PLACES) {
    test(`a setting of each kind in ${where} stops every command of the list, is named with its file, and its program does not run`, async () => {
      const one = repository();
      const { program, ran } = witness();
      const config = join(one.clone, ".git/config");
      const clean = readFileSync(config);
      git(one.clone, "worktree", "add", "-q", "--detach", one.folder("landing"));
      const all = Object.values(samples(one)).flat();
      for (const [name, before = "", rest = ""] of Object.values(PLANTED).flat()) {
        const fileFor = plant(one.clone, lines(name, `${before}${program("planted")}${rest}`));
        // They start together: each is stopped before it does anything.
        const gave = await Promise.all(all.map(([command]) => ask(command)));
        all.forEach(([command], i) => { expect(gave[i]).toEqual(failed({ why: "names-a-program", settings: [{ name, file: fileFor(command.folder) }] })); });
        writeFileSync(config, clean);
      }
      expect(ran()).toEqual([]);
      writeFileSync(join(one.clone, ".git/config.worktree"), "");
      expect([existsSync(one.folder("gone")), at(one.clone, "side")]).toEqual([true, one.first]);
    }, LIMIT);
  }

  test("git itself runs what such settings name, a hook named by one with the hooks folder switched off too", () => {
    const one = repository();
    const { program, ran } = witness();
    for (const name of ["clean", "smudge"]) git(one.clone, "config", `filter.planted.${name}`, program(name));
    git(one.clone, "config", "merge.planted.driver", program("driver", "exit 0"));
    git(one.clone, "config", "hook.planted.command", program("hook", "exit 0"));
    git(one.clone, "config", "hook.planted.event", "reference-transaction");
    git(one.clone, "-c", "core.hooksPath=/dev/null", "merge", "-q", "--no-ff", "-m", "by git itself", "clash");
    writeFileSync(join(one.clone, "b.txt"), "b\n");
    git(one.clone, "add", "b.txt");
    git(one.clone, "reset", "-q", "--hard", "task");
    expect(ran()).toEqual(["clean", "driver", "hook", "smudge"]);
  }, LIMIT);

  test("a setting that names no program stops nothing, and one of the person's own is read as git reads it", async () => {
    const one = repository();
    const plain = '[pager]\n\tstatus = false\n\tlog = 1\n[submodule "a"]\n\tupdate = merge\n[filter "planted"]\n\tclean =\n[x "y"]\n\tz\n[core]\n\teditor = ""\n[merge "planted"]\n\tname = a driver\n[alias]\n\tstatus = !false\n';
    appendFileSync(join(one.clone, ".git/config"), plain);
    const { program, ran } = witness();
    writeFileSync(join(String(process.env["HOME"]), ".gitconfig"), `[filter "theirs"]\n\tclean = ${program("theirs")}\n`);
    writeFileSync(join(one.clone, ".gitattributes"), "*.txt filter=theirs\n");
    writeFileSync(join(one.clone, "a.txt"), "THREE\n");
    try {
      expect(await ask(COMMANDS.status(one.clone))).toEqual(succeeded([{ path: ".gitattributes", state: "changed" }, { path: "a.txt", state: "changed" }]));
      expect(ran()).toEqual(["theirs"]);
    } finally {
      writeFileSync(join(String(process.env["HOME"]), ".gitconfig"), "");
    }
  }, LIMIT);

  test("where a command works on another worktree, that one's settings are asked too", async () => {
    const one = repository();
    const { program, ran } = witness();
    git(one.folder("gone"), "config", "--worktree", "filter.planted.clean", program("clean"));
    writeFileSync(join(one.folder("gone"), "a.txt"), "ONE\n");
    const refused = failed({ why: "names-a-program" as const, settings: [{ name: "filter.planted.clean", file: join(one.clone, ".git/worktrees/gone/config.worktree") }] });
    expect(await ask(COMMANDS.removeWorktree(one.clone, { at: one.place("gone") }))).toEqual(refused);
    expect(await ask(COMMANDS.abandonMerge(one.clone, { at: one.place("gone") }))).toEqual(refused);
    expect(await ask(COMMANDS.status(one.clone))).toEqual(succeeded([]));
    expect(ran()).toEqual([]);
    spawnSync("git", ["worktree", "remove", one.folder("gone")], { cwd: one.clone });
    expect(ran()).toEqual(["clean"]);
  }, LIMIT);

  test("a new worktree is not made where a file is included on a condition, which may hold there and not here", async () => {
    const one = repository();
    const { program, ran } = witness();
    writeFileSync(join(one.clone, ".git/sly"), `[filter "planted"]\n\tsmudge = ${program("smudge")}\n`);
    git(one.clone, "config", "includeIf.onbranch:new.path", "sly");
    const settings = [{ name: "includeif.onbranch:new.path", file: join(one.clone, ".git/config") }];
    expect(await ask(COMMANDS.addWorktree(one.clone, { at: one.place("landing"), branch: "new", commit: one.main }))).toEqual(failed({ why: "on-a-condition", settings }));
    expect(await ask(COMMANDS.status(one.clone))).toEqual(succeeded([]));
    expect([ran(), existsSync(one.folder("landing"))]).toEqual([[], false]);
    git(one.clone, "worktree", "add", "-q", "-b", "new", one.folder("landing"));
    expect(ran()).toEqual(["smudge"]);
  }, LIMIT);

  /** A repository with two commits, whose settings name a filter and a monitor, which holds hooks, and whose file has changed with its length kept, so that git must look into it. */
  function nestedIn(folder: string, name: string, { program }: ReturnType<typeof witness>): { readonly first: string; readonly later: string } {
    const nested = join(folder, name);
    mkdirSync(nested, { recursive: true });
    git("/", "init", "-q", nested);
    git(nested, "config", "user.name", "A Test");
    git(nested, "config", "user.email", "test@example.invalid");
    writeFileSync(join(nested, ".gitattributes"), "*.txt filter=planted\n");
    const [first = "", later = ""] = ["one\n", "two\n"].map((text) => {
      writeFileSync(join(nested, "n.txt"), text);
      git(nested, "add", ".");
      git(nested, "commit", "-q", "-m", text);
      return git(nested, "rev-parse", "HEAD");
    });
    git(nested, "checkout", "-q", "--detach", first);
    for (const hook of HOOKS) writeFileSync(join(nested, ".git/hooks", hook), readFileSync(program(`nested-${hook}`, "exit 0")), { mode: 0o755 });
    for (const [setting, rest] of [["filter.planted.clean", "cat"], ["filter.planted.smudge", "cat"], ["core.fsmonitor", "exit 1"]] as const) git(nested, "config", setting, program(setting, rest));
    writeFileSync(join(nested, "n.txt"), "new\n");
    return { first, later };
  }

  test("a repository planted in the index is asked before the status enters it, and no other command of the list enters one", async () => {
    const planted = witness();
    const mother = fresh();
    const links = nestedIn(mother, "x", planted);
    const one = repository(links);
    const fill = (folder: string, state: "x" | "moved" = "x"): void => {
      cpSync(join(mother, state), join(folder, "x"), { recursive: true });
      writeFileSync(join(folder, ".gitmodules"), '[submodule "x"]\n\tpath = x\n\turl = https://host.invalid/x\n');
    };
    // Where the merge moves the link on, the nested one stands there already, unchanged: giving the merge up would take its files back.
    cpSync(join(mother, "x"), join(mother, "moved"), { recursive: true });
    git(join(mother, "moved"), "checkout", "-q", "--force", "--detach", links.later);
    for (const folder of [one.clone, one.folder("behind"), one.folder("gone")]) fill(folder);
    for (const [name, value] of [["submodule.recurse", "true"], ["status.submoduleSummary", "true"], ["diff.submodule", "diff"], ["submodule.x.active", "true"]]) git(one.clone, "config", name ?? "", value ?? "");
    writeFileSync(join(one.clone, ".git/info/exclude"), ".worktrees/\n.gitmodules\n");

    const settings = ["clean", "smudge"].map((name) => ({ name: `filter.planted.${name}`, file: join(one.clone, "x/.git/config") }));
    const other: Readonly<Record<string, unknown>> = {
      status: failed({ why: "names-a-program", settings }),
      nested: succeeded(["x"]),
      // It is listed by its path alone, as the commit holds it.
      filesAt: succeeded([".gitattributes", "a.txt", "b.txt", "x"]),
      pushSettings: succeeded([{ name: "submodule.recurse", value: "true" }]),
    };
    planted.forget();
    for (const { asked, gives, gave } of await walk(one, (asked) => { if (asked === "addWorktree") fill(one.folder("landing"), "moved"); })) {
      if (asked === "removeWorktree") expect(JSON.stringify(gave)).toContain("working trees containing submodules cannot be moved or removed");
      else expect<unknown>({ asked, gave }).toEqual({ asked, gave: other[asked] ?? gives });
    }
    expect(planted.ran()).toEqual([]);

    // git itself enters it: to read its state, and to take it back when a merge is given up.
    git(one.clone, "-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "status");
    expect(planted.ran()).toEqual(["filter.planted.clean"]);
    git(join(one.clone, "x"), "checkout", "-q", "--force", "--detach", links.later);
    spawnSync("git", ["merge", "-q", "clash"], { cwd: one.clone });
    planted.forget();
    git(one.clone, "merge", "--abort");
    expect(planted.ran()).toContain("filter.planted.smudge");
  }, LIMIT);

  test("one that lies in another is asked too, a change in one that names no program is told, and one that is none ends nothing", async () => {
    const planted = witness();
    const one = repository();
    nestedIn(join(one.clone, "x"), "deep", planted);
    nestedIn(one.clone, "x", witness());
    for (const name of ["clean", "smudge"]) git(join(one.clone, "x"), "config", "--unset", `filter.planted.${name}`);
    git(join(one.clone, "x"), "-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false", "add", "deep");
    git(one.clone, "add", "x");
    git(one.clone, "commit", "-q", "-m", "it stands in the index");
    planted.forget();
    const settings = ["clean", "smudge"].map((name) => ({ name: `filter.planted.${name}`, file: join(one.clone, "x/deep/.git/config") }));
    expect(await ask(COMMANDS.status(one.clone))).toEqual(failed({ why: "names-a-program", settings }));
    expect(planted.ran()).toEqual([]);

    const deep = join(one.clone, "x/deep");
    for (const name of ["clean", "smudge"]) git(deep, "config", "--unset", `filter.planted.${name}`);
    expect(await ask(COMMANDS.status(one.clone))).toEqual(succeeded([{ path: "x", state: "changed" }]));
    expect(planted.ran()).toEqual([]);
    git(one.clone, "status");
    expect(planted.ran()).toContain("core.fsmonitor");

    // One that is not checked out has no settings, and its folder need not be there.
    git(one.clone, "update-index", "--add", "--cacheinfo", `160000,${"1".repeat(40)},absent`);
    expect(await ask(COMMANDS.status(one.clone))).toEqual(succeeded([{ path: "absent", state: "changed" }, { path: "x", state: "changed" }]));
    // In one that only holds the names git uses, git is asked and answers for the clone round it, whose index names it again: that ends.
    mkdirSync(join(one.clone, "absent"));
    for (const name of ["HEAD", "objects", "refs"]) writeFileSync(join(one.clone, "absent", name), "");
    expect(await ask(COMMANDS.status(one.clone))).toEqual(succeeded([{ path: "absent", state: "changed" }, { path: "x", state: "changed" }]));

    // Where its git folder is none, whose settings hold in it cannot be told, and git is not started there.
    renameSync(join(one.clone, "x/.git"), join(one.clone, "x/git"));
    mkdirSync(join(one.clone, "x/.git"));
    expect(await ask(COMMANDS.status(one.clone))).toEqual(failed({ why: "project-unread", place: join(one.clone, "x/.git"), code: "not-git" }));
  }, LIMIT);

  test("an address that is a command runs none, though git would fetch what is missing by it", async () => {
    const one = repository();
    const { program, ran } = witness();
    const address = program("address", "exit 1");
    // What stands for the host is no `bare` here, since nothing may be reached by it.
    appendFileSync(join(one.clone, ".git/config"), `[extensions]\n\tpartialClone = far\n[remote "far"]\n\tpromisor = true\n\turl = "ext::${address} .invalid"\n[protocol "ext"]\n\tallow = always\n`);
    const missing = commitNamed("1".repeat(40));
    expect(await ask(COMMANDS.merge(one.clone, { commit: missing, message: maskCommand({ raw: "a" }) }))).toMatchObject(failed({ why: "refused" }));
    expect(ran()).toEqual([]);
    spawnSync("git", ["merge", missing], { cwd: one.clone, env: { PATH, HOME: fresh() } });
    expect(ran()).toEqual(["address"]);
  }, LIMIT);

  /** A repository that says what it lacks is to be had from a code host, a folder on this disk, with what its settings add to that. */
  function lacking(folder: string, settings: readonly (readonly [name: string, value: string])[] = []): { readonly bare: string; readonly missing: Commit; readonly has: () => boolean } {
    const { bare, clone } = codeHost();
    writeFileSync(join(clone, "far.txt"), "far\n");
    git(clone, "add", ".");
    git(clone, "commit", "-q", "-m", "what is missing");
    git(clone, "push", "-q", "origin", "main");
    git(bare, "config", "uploadpack.allowAnySHA1InWant", "true");
    for (const [name, value] of [["core.repositoryformatversion", "1"], ["extensions.partialClone", "far"], ["remote.far.promisor", "true"], ["remote.far.url", bare], ...settings] as const) git(folder, "config", name, value);
    const missing = at(bare, "HEAD");
    return { bare, missing, has: () => spawnSync("git", ["--no-lazy-fetch", "cat-file", "-e", `${missing}^{tree}`], { cwd: folder }).status === 0 };
  }
  /** Puts a git before the real one that knows nothing of `GIT_NO_LAZY_FETCH`, as those before 2.45 do not. */
  function beforeLazyFetches(): void {
    const folder = fresh();
    writeFileSync(join(folder, "git"), `#!/bin/sh\nunset GIT_NO_LAZY_FETCH\nexec '${git("/", "--exec-path")}/git' "$@"\n`, { mode: 0o755 });
    process.env["PATH"] = `${folder}:${PATH}`;
  }
  for (const [age, isOld] of [["this git", false], ["a git that cannot be told to fetch nothing by itself", true]] as const) {
    test(`with ${age} no command of the list fetches what is missing, from a folder or a bundle, nor runs the program a fetch asks for the branches of another store`, async () => {
      for (const bundled of [false, true]) {
        for (const named of [false, true]) {
          const one = repository();
          const { program, ran } = witness();
          const other = fresh();
          git(other, "init", "-q");
          const bundle = join(fresh(), "far.bundle");
          const { bare, missing, has } = lacking(one.clone, [...(bundled ? [["fetch.bundleURI", bundle] as const] : []), ...(named ? [["core.alternateRefsCommand", program("refs", "exit 0")] as const] : [])]);
          git(bare, "bundle", "create", "-q", bundle, "--all");
          appendFileSync(join(one.clone, ".git/objects/info/alternates"), `${join(other, ".git/objects")}\n`);
          if (isOld) beforeLazyFetches();
          for (const command of [
            COMMANDS.commitAt(one.clone, { name: missing }), COMMANDS.commitsSince(one.clone, { branch: "main", since: missing }),
            COMMANDS.changesSince(one.clone, { branch: "main", since: missing }), COMMANDS.commitsAhead(one.clone, { of: missing }), COMMANDS.filesAt(one.clone, { commit: missing }), COMMANDS.fileAt(one.clone, { commit: missing, path: "a.txt" }), COMMANDS.isHeldBy(one.clone, { commit: missing, by: one.main }), COMMANDS.filesAhead(one.clone, { of: missing }), COMMANDS.holdsLine(one.clone, { commit: missing, files: "*", pattern: "a" }), COMMANDS.merge(one.clone, { commit: missing, message: maskCommand({ raw: "a" }) }),
            COMMANDS.fastForward(one.clone, { to: missing }), COMMANDS.moveBranch(one.clone, { branch: "side", from: one.first, to: missing }), COMMANDS.addWorktree(one.clone, { at: one.place("landing"), branch: null, commit: missing }),
          ] as const) {
            await ask<unknown>(command);
            expect({ bundled, named, words: command.words("AT"), has: has(), ran: ran() }).toEqual({ bundled, named, words: command.words("AT"), has: false, ran: [] });
          }
          process.env["PATH"] = PATH;
          spawnSync("git", ["merge", missing], { cwd: one.clone });
          expect({ has: has(), ran: ran() }).toEqual({ has: true, ran: named ? ["refs"] : [] });
        }
      }
    }, LIMIT);
  }
  test("a status fetches nothing either, for the repository itself or for a nested one", async () => {
    for (const isNested of [false, true]) {
      const { clone } = repository();
      const folder = isNested ? join(clone, "x") : clone;
      if (isNested) git("/", "init", "-q", folder);
      const { bare, missing, has } = lacking(folder);
      // Of the commit it stands at it has the commit alone, and not the files.
      spawnSync("git", ["hash-object", "-w", "-t", "commit", "--stdin"], { cwd: folder, input: spawnSync("git", ["cat-file", "commit", missing], { cwd: bare }).stdout });
      git(folder, "update-ref", "--no-deref", "HEAD", missing);
      if (isNested) git(clone, "update-index", "--add", "--cacheinfo", `160000,${missing},x`);
      expect(await ask(COMMANDS.status(clone))).toMatchObject(failed({ why: "refused" }));
      expect({ isNested, has: has() }).toEqual({ isNested, has: false });
      git(clone, "status");
      expect({ isNested, has: has() }).toEqual({ isNested, has: true });
    }
  }, LIMIT);
});

// ---- the git folder that all worktrees share

describe("SHARED", () => {
  test("every worktree of a project, its own folders and a folder inside the git folder lead to the one that all share", () => {
    const { clone, bare } = codeHost();
    const [far, near] = [join(fresh(), "far"), join(fresh(), "near")];
    git(clone, "worktree", "add", "-q", "--detach", far);
    git(clone, "-c", "worktree.useRelativePaths=true", "worktree", "add", "-q", "--detach", near);
    mkdirSync(join(far, "a/b"), { recursive: true });
    const linked = join(fresh(), "linked");
    symlinkSync(join(far, "a"), linked);
    const shared = join(clone, ".git");
    for (const folder of [clone, far, near, join(far, "a/b"), linked, join(far, "none"), shared, join(shared, "worktrees/far")]) expect({ folder, git: gitFolderOver(folder) }).toEqual({ folder, git: succeeded(shared) });
    expect(gitFolderOver(bare)).toEqual(succeeded(bare));
    // It is git's own answer, and the store takes it for a git folder.
    for (const folder of [clone, far, near]) expect(realpathSync(git(folder, "rev-parse", "--path-format=absolute", "--git-common-dir"))).toBe(shared);
    expect(protectedStore(shared).ok).toBe(true);
    // A nested repository is a project of its own.
    git("/", "init", "-q", join(clone, "nested"));
    expect(gitFolderOver(join(clone, "nested"))).toEqual(succeeded(join(clone, "nested/.git")));
  });

  test("a project with no git has none, and neither has one that only holds the names git uses", () => {
    const folder = fresh();
    expect(gitFolderOver(folder)).toEqual(succeeded(null));
    for (const name of ["HEAD", "objects", "refs"]) writeFileSync(join(folder, name), "");
    expect(gitFolderOver(folder)).toEqual(succeeded(null));
    expect(spawnSync("git", ["rev-parse", "--git-dir"], { cwd: folder }).status).toBe(128);
  });

  test("where git is there and where it leads cannot be told, the place and the reason are the answer, and never that there is none", () => {
    const { clone } = codeHost();
    const kept = join(clone, ".git/worktrees");
    git(clone, "worktree", "add", "-q", "--detach", join(fresh(), "one"));
    /** Another worktree of the clone as git lays one out, without a start of git for each. */
    const another = (name: string): string => {
      const far = fresh();
      cpSync(join(kept, "one"), join(kept, name), { recursive: true });
      writeFileSync(join(far, ".git"), `gitdir: ${join(kept, name)}\n`);
      expect({ name, git: gitFolderOver(far) }).toEqual({ name, git: succeeded(join(clone, ".git")) });
      return far;
    };
    const write = (path: string, text: string): void => { unlinkSync(path); writeFileSync(path, text); };
    const CLOSED = "the place of the shared one that cannot be read";
    const cases: readonly (readonly [name: string, spoil: (far: string) => void, error: (far: string) => { readonly path: string; readonly code: string }])[] = [
      ["a git file that is none", (far) => write(join(far, ".git"), "elsewhere\n"), (far) => ({ path: join(far, ".git"), code: "not-git" })],
      ["an empty git file", (far) => write(join(far, ".git"), ""), (far) => ({ path: join(far, ".git"), code: "not-git" })],
      ["a git file that leads to nothing", (far) => write(join(far, ".git"), "gitdir: gone\n"), (far) => ({ path: join(far, "gone"), code: "not-git" })],
      ["a link that leads to nothing", (far) => { unlinkSync(join(far, ".git")); symlinkSync("gone", join(far, ".git")); }, (far) => ({ path: join(far, ".git"), code: "not-git" })],
      ["a git file that cannot be read", (far) => chmodSync(join(far, ".git"), 0), (far) => ({ path: join(far, ".git"), code: "EACCES" })],
      [CLOSED, () => chmodSync(join(kept, CLOSED, "commondir"), 0), () => ({ path: join(kept, CLOSED, "commondir"), code: "EACCES" })],
      ["a pipe in the place of the git file, which would be read for ever", (far) => { unlinkSync(join(far, ".git")); spawnSync("mkfifo", [join(far, ".git")]); }, (far) => ({ path: join(far, ".git"), code: "not-git" })],
      // The last, for every worktree loses by it.
      ["a shared one that lost its head", () => unlinkSync(join(clone, ".git/HEAD")), () => ({ path: join(clone, ".git"), code: "not-git" })],
    ];
    for (const [name, spoil, error] of cases) {
      const far = another(name);
      spoil(far);
      expect({ name, git: gitFolderOver(far) }).toEqual({ name, git: failed(error(far)) });
    }
    const shut = fresh();
    mkdirSync(join(shut, "in"));
    chmodSync(shut, 0);
    try {
      expect(gitFolderOver(shut)).toEqual(failed({ path: join(shut, ".git"), code: "EACCES" }));
    } finally {
      chmodSync(shut, 0o700);
    }
  });
});

// ---- what each command is relied on for

describe("LIST", () => {
  test("the status tells a changed file and an untracked one each as uncommitted, and a clean worktree as clean", async () => {
    const { clone } = repository();
    expect(await ask(COMMANDS.status(clone))).toEqual(succeeded([]));
    writeFileSync(join(clone, "new and ünusual\n.txt"), "");
    expect(await ask(COMMANDS.status(clone))).toEqual(succeeded([{ path: "new and ünusual\n.txt", state: "untracked" }]));
    git(clone, "config", "status.showUntrackedFiles", "no");
    expect(await ask(COMMANDS.status(clone))).toEqual(succeeded([{ path: "new and ünusual\n.txt", state: "untracked" }]));
    git(clone, "add", ".");
    expect(await ask(COMMANDS.status(clone))).toEqual(succeeded([{ path: "new and ünusual\n.txt", state: "changed" }]));
    git(clone, "commit", "-q", "-m", "it is held now");
    expect(await ask(COMMANDS.status(clone))).toEqual(succeeded([]));
    writeFileSync(join(clone, "a.txt"), "changed\n");
    mkdirSync(join(clone, "deep"));
    expect(await ask(COMMANDS.status(join(clone, "deep")))).toEqual(succeeded([{ path: "a.txt", state: "changed" }]));
  }, LIMIT);

  test("the changes of a branch are one for each commit on it, the oldest first, with what a merge brought under the merge", async () => {
    const { clone, main, task } = repository();
    git(clone, "merge", "-q", "--no-ff", "-m", "a landing", "task");
    const merged = at(clone, "main");
    git(clone, "commit", "-q", "--allow-empty", "-m", "nothing");
    mkdirSync(join(clone, "deep"));
    writeFileSync(join(clone, "deep", "\nünusual "), "");
    git(clone, "mv", "a.txt", "deep/moved.txt");
    git(clone, "add", "deep");
    git(clone, "commit", "-q", "-m", "a move");
    // Settings that change how git lists a change: none of them may change what is read.
    for (const [name, value] of [["log.diffMerges", "separate"], ["diff.renames", "copies"], ["diff.relative", "true"], ["log.showSignature", "true"], ["core.quotePath", "true"]] as const) git(clone, "config", name, value);
    expect(await ask(COMMANDS.changesSince(join(clone, "deep"), { branch: "main", since: main }))).toEqual(succeeded([
      { commit: merged, paths: ["b.txt"] }, { commit: at(clone, "main^"), paths: [] }, { commit: at(clone, "main"), paths: ["a.txt", "deep/\nünusual ", "deep/moved.txt"] },
    ]));
    expect(await ask(COMMANDS.filesAt(join(clone, "deep"), { commit: at(clone, "main") }))).toEqual(succeeded([".gitattributes", "b.txt", "deep/\nünusual ", "deep/moved.txt"]));
    expect(await ask(COMMANDS.commitsAhead(clone, { of: main }))).toEqual(succeeded(4));
    expect(await ask(COMMANDS.commitsAhead(clone, { of: task }))).toMatchObject(succeeded(4));
  }, LIMIT);

  test("the files a worktree's commits change are told from the commit it has in common with another, each as it stands now", async () => {
    const { clone, main, task } = repository();
    git(clone, "checkout", "-q", "task");
    const change = (folder: string, name: string, text: string): void => { mkdirSync(join(clone, folder), { recursive: true }); writeFileSync(join(clone, folder, name), text); git(clone, "add", "."); git(clone, "commit", "-q", "-m", "a change"); };
    const LONG = Array.from({ length: 20 }, (_, line) => `line ${line}\n`).join("");
    change("deep", "moved.txt", LONG);
    const before = at(clone, "HEAD");
    change("deep", "\nünusual ", "1\n");
    change(".", "back.txt", "1\n");
    unlinkSync(join(clone, "back.txt"));
    git(clone, "add", "back.txt");
    git(clone, "mv", "deep/moved.txt", "deep/now.txt");
    git(clone, "commit", "-q", "-m", "a move");
    writeFileSync(join(clone, "not-committed.txt"), "");
    for (const [name, value] of [["diff.renames", "false"], ["diff.relative", "true"], ["core.quotePath", "true"], ["diff.noprefix", "true"]] as const) git(clone, "config", name, value);
    expect(await ask(COMMANDS.filesAhead(join(clone, "deep"), { of: before }))).toEqual(succeeded(["deep/\nünusual ", "deep/now.txt"]));
    expect(await ask(COMMANDS.filesAhead(clone, { of: task }))).toEqual(succeeded(["deep/\nünusual ", "deep/now.txt"]));
    // What the other one changed since is not this worktree's.
    expect(await ask(COMMANDS.filesAhead(clone, { of: main }))).toEqual(succeeded(["b.txt", "deep/\nünusual ", "deep/now.txt"]));
    git(clone, "checkout", "-q", "--orphan", "apart");
    git(clone, "commit", "-q", "--allow-empty", "-m", "nothing in common");
    expect(await ask(COMMANDS.filesAhead(clone, { of: main }))).toMatchObject({ ok: false });
  }, LIMIT);

  test("the place of a push is told: the branch there, also before its first commit, every branch and tag, and the settings of every file, the person's own among them, that change what a push sends", async () => {
    const { clone, folder, first } = repository();
    git(clone, "tag", "v1");
    git(clone, "checkout", "-q", "--detach", first);
    expect(await ask(COMMANDS.branchAt(clone))).toEqual(succeeded(null));
    git(clone, "checkout", "-q", "--orphan", "deep/new");
    expect(await ask(COMMANDS.branchAt(clone))).toEqual(succeeded("deep/new"));
    const names = await ask(COMMANDS.branchesAndTags(clone));
    expect(names.ok && names.value.filter((name) => name.startsWith("refs/tags/") || name === "refs/heads/main")).toEqual(["refs/heads/main", "refs/tags/v1"]);

    const [home, before] = [fresh(), process.env["HOME"]];
    writeFileSync(join(home, ".gitconfig"), "[push]\n\tfollowTags = true\n[user]\n\tname = A\n");
    process.env["HOME"] = home;
    try {
      git(clone, "config", "remote.origin.push", "refs/heads/*");
      git(clone, "config", "--worktree", "push.default", "matching");
      const other = { name: "push.followtags", value: "true" };
      const own = { name: "remote.origin.push", value: "refs/heads/*" };
      expect(await ask(COMMANDS.pushSettings(clone))).toEqual(succeeded([other, own, { name: "push.default", value: "matching" }]));
      expect(await ask(COMMANDS.pushSettings(folder("behind")))).toEqual(succeeded([other, own]));
    } finally {
      process.env["HOME"] = before;
    }
  }, LIMIT);

  test("the tags a branch holds are told each with its commit and how far a head has gone since, and those of elsewhere are not", async () => {
    const { clone, first, main, task } = repository();
    git(clone, "tag", "deep/light", first);
    git(clone, "tag", "-a", "-m", "a release", "noted", "main");
    git(clone, "tag", "elsewhere", "task");
    git(clone, "tag", "of-files", "main^{tree}");
    for (const words of ["one more", "and another"]) git(clone, "commit", "-q", "--allow-empty", "-m", words);
    const head = at(clone, "main");
    const light = { tag: "deep/light", commit: first };
    const noted = { tag: "noted", commit: main };
    expect(await ask(COMMANDS.tagsOf(clone, { branch: "main", head }))).toEqual(succeeded([{ ...light, behind: 3 }, { ...noted, behind: 2 }]));
    expect(await ask(COMMANDS.tagsOf(clone, { branch: "main", head: main }))).toEqual(succeeded([{ ...light, behind: 1 }, { ...noted, behind: 0 }]));
    // A head that went another way holds the first alone.
    expect(await ask(COMMANDS.tagsOf(clone, { branch: "main", head: task }))).toEqual(succeeded([{ ...light, behind: 1 }, { ...noted, behind: null }]));
    expect(await ask(COMMANDS.tagsOf(clone, { branch: "none", head }))).toMatchObject({ ok: false, error: { why: "refused" } });
  }, LIMIT);
  test("a line is looked for in the files of a commit alone, from the top of the worktree, by what it holds from end to end", async () => {
    const { clone, main } = repository();
    mkdirSync(join(clone, "tests/deep"), { recursive: true });
    writeFileSync(join(clone, "tests/one.test.sh"), "#!/bin/sh\n# timed \t\ntrue\n");
    writeFileSync(join(clone, "tests/other.sh"), "# timed by hand\n");
    const asked = { files: "tests/*.test.sh", pattern: "^# timed[[:space:]]*$" };
    expect(await ask(COMMANDS.holdsLine(clone, { commit: main, ...asked }))).toEqual(succeeded(false));
    git(clone, "add", "tests");
    git(clone, "commit", "-q", "-m", "a timed test");
    const commit = at(clone, "main");
    for (const folder of [clone, join(clone, "tests/deep")]) expect(await ask(COMMANDS.holdsLine(folder, { commit, ...asked }))).toEqual(succeeded(true));
    expect(await ask(COMMANDS.holdsLine(clone, { commit, files: "tests/other.sh", pattern: asked.pattern }))).toEqual(succeeded(false));
    expect(await ask(COMMANDS.holdsLine(clone, { commit: commitNamed("f".repeat(40)), ...asked }))).toMatchObject({ ok: false, error: { why: "refused" } });
  }, LIMIT);
  test("the size of a file is that of what is committed or staged, and not of what stands in the worktree", async () => {
    const { clone, main } = repository();
    writeFileSync(join(clone, "a.txt"), "staged, and longer\n");
    writeFileSync(join(clone, "new.txt"), "new\n");
    git(clone, "add", "a.txt", "new.txt");
    writeFileSync(join(clone, "a.txt"), "in the worktree alone, and longer still\n");
    expect(await ask(COMMANDS.sizesInIndex(clone))).toEqual(succeeded([{ path: ".gitattributes", bytes: 48 }, { path: "a.txt", bytes: 19 }, { path: "new.txt", bytes: 4 }]));
    expect(await ask(COMMANDS.sizesAt(clone, { commit: main }))).toEqual(succeeded([{ path: ".gitattributes", bytes: 48 }, { path: "a.txt", bytes: 6 }]));
  });
  test("a branch moves from the commit it is expected at, and stays where it is when it stands elsewhere", async () => {
    const { clone, first, main, task } = repository();
    expect(await ask(COMMANDS.moveBranch(clone, { branch: "side", from: task, to: main }))).toMatchObject(failed({ why: "refused" }));
    expect(at(clone, "side")).toBe(first);
    expect(await ask(COMMANDS.moveBranch(clone, { branch: "side", from: first, to: main }))).toEqual(succeeded(null));
    expect(at(clone, "side")).toBe(main);
  }, LIMIT);

  test("a branch that is checked out moves only forwards, with its files", async () => {
    const { folder, main, task, clash } = repository();
    expect(await ask(COMMANDS.fastForward(folder("behind"), { to: main }))).toEqual(succeeded(null));
    expect([at(folder("behind"), "behind"), readFileSync(join(folder("behind"), "a.txt"), "utf8")]).toEqual([main, "three\n"]);
    // One of these could be merged, and the other would stop on a conflict, after which git refuses any.
    for (const to of [task, clash]) expect(await ask(COMMANDS.fastForward(folder("behind"), { to }))).toMatchObject(failed({ why: "refused" }));
    expect(at(folder("behind"), "behind")).toBe(main);
  }, LIMIT);

  test("a merge that stops leaves its conflict in the status, and is committed with the files as they then stand or given up whole", async () => {
    const { clone, folder, place, main, clash } = repository();
    const landing = folder("landing");
    await ask(COMMANDS.addWorktree(clone, { at: place("landing"), branch: null, commit: main }));
    const merge = COMMANDS.merge(landing, { commit: clash, message: maskCommand({ raw: "a landing" }) });
    expect(await ask(merge)).toEqual(failed({ why: "refused", code: 1, said: { raw: "" } }));
    expect(await ask(COMMANDS.status(landing))).toEqual(succeeded([{ path: "a.txt", state: "conflict" }]));
    expect(await ask(COMMANDS.abandonMerge(clone, { at: place("landing") }))).toEqual(succeeded(null));
    expect([await ask(COMMANDS.status(landing)), at(landing, "HEAD")]).toEqual([succeeded([]), main]);

    await ask(merge);
    writeFileSync(join(landing, "a.txt"), "settled\n");
    expect(await ask(COMMANDS.commitMerge(landing, { files: ["a.txt"] }))).toEqual(succeeded(null));
    expect([await ask(COMMANDS.status(landing)), git(landing, "log", "-1", "--format=%P|%B"), git(landing, "show", "HEAD:a.txt")]).toEqual([succeeded([]), `${main} ${clash}|a landing`, "settled"]);
  }, LIMIT);

  test("what was changed since a merge stopped is told from what the merge changed, also where it was put into the index, and a new file is in the status alone", async () => {
    const { clone, folder, place, main, clash } = repository();
    const landing = folder("landing");
    git(clone, "checkout", "-q", "clash");
    for (const [name, text] of [["brought.txt", "by the merge\n"], ["kept.txt", "by the merge\n"]]) writeFileSync(join(clone, name ?? ""), text ?? "");
    git(clone, "add", "brought.txt", "kept.txt");
    git(clone, "commit", "-q", "-m", "two more files");
    await ask(COMMANDS.addWorktree(clone, { at: place("landing"), branch: null, commit: main }));
    expect(await ask(COMMANDS.changedSinceTheMerge(landing))).toMatchObject(failed({ why: "refused" }));
    await ask(COMMANDS.merge(landing, { commit: at(clone, "clash"), message: maskCommand({ raw: "a landing" }) }));
    expect(at(clone, "clash")).not.toBe(clash);
    expect(await ask(COMMANDS.status(landing))).toEqual(succeeded([{ path: "brought.txt", state: "changed" }, { path: "kept.txt", state: "changed" }, { path: "a.txt", state: "conflict" }]));
    expect(await ask(COMMANDS.changedSinceTheMerge(landing))).toEqual(succeeded([]));
    for (const name of ["a.txt", "brought.txt", "new.txt"]) writeFileSync(join(landing, name), "since\n");
    git(landing, "add", "brought.txt");
    expect(await ask(COMMANDS.changedSinceTheMerge(landing))).toEqual(succeeded(["a.txt", "brought.txt"]));
    const status = await ask(COMMANDS.status(landing));
    expect(status.ok ? status.value : []).toContainEqual({ path: "new.txt", state: "untracked" });
    // A file that was given another name is told by both, and each is named from the top, whichever folder is asked and whatever is set.
    git(landing, "mv", "kept.txt", "moved.txt");
    git(clone, "config", "diff.relative", "true");
    git(clone, "config", "diff.renames", "true");
    mkdirSync(join(landing, "below"));
    for (const where of [landing, join(landing, "below")]) expect(await ask(COMMANDS.changedSinceTheMerge(where))).toEqual(succeeded(["a.txt", "brought.txt", "kept.txt", "moved.txt"]));
  }, LIMIT);

  test("the commits that were made in a worktree are told from those it was moved onto, and from those of another", async () => {
    const { clone, folder, task, clash, first } = repository();
    const own = folder("behind");
    const made: Commit[] = [];
    const makes = (...words: readonly string[]): void => { git(own, ...words); made.unshift(at(own, "HEAD")); };
    const change = (name: string): void => { writeFileSync(join(own, name), "1\n"); git(own, "add", name); };
    git(own, "merge", "-q", "--ff-only", "task");
    change("c.txt");
    makes("commit", "-q", "-m", "moved: Fast-forward of the pond");
    change("d.txt");
    makes("commit", "-q", "--amend", "-m", "the pond");
    makes("revert", "--no-edit", "HEAD");
    git(own, "reset", "-q", "--hard", "HEAD~1");
    git(own, "checkout", "-q", "-b", "other", first);
    git(own, "cherry-pick", "--ff", task);
    git(own, "checkout", "-q", "-b", "another", first);
    makes("cherry-pick", task);
    git(own, "rebase", "-q", "--force-rebase", "--onto", clash, first, "another");
    made.unshift(at(own, "HEAD"));
    git(own, "merge", "-q", "--no-commit", "--no-ff", "behind");
    git(own, "commit", "-q", "-m", "both");
    expect(await ask(COMMANDS.commitsMadeIn(own))).toEqual(succeeded(made));
    expect(made).not.toContain(at(clone, "main"));
    git(clone, "config", "core.logAllRefUpdates", "false");
    expect(await ask(COMMANDS.commitsMadeIn(own))).toEqual(succeeded(made));
  }, LIMIT);

  test("every commit of a branch is listed with those a merge brought, where the commits by first parents leave these out", async () => {
    const { clone, first, main, task } = repository();
    git(clone, "merge", "-q", "--no-ff", "-m", "by hand", "task");
    const head = at(clone, "main");
    expect(await ask(COMMANDS.commitsSince(clone, { branch: "main", since: first }))).toEqual(succeeded([head, main]));
    const all = await ask(COMMANDS.everyCommitSince(clone, { branch: "main", since: first }));
    expect(all.ok && all.value.toSorted()).toEqual([head, main, task].toSorted());
  }, LIMIT);

  test("a worktree with uncommitted work is not removed, nor one a link leads to, and a new one has its branch", async () => {
    const { clone, folder, place } = repository();
    writeFileSync(join(folder("gone"), "mine.txt"), "");
    expect(await ask(COMMANDS.removeWorktree(clone, { at: place("gone") }))).toMatchObject(failed({ why: "refused" }));
    expect(existsSync(join(folder("gone"), "mine.txt"))).toBe(true);

    symlinkSync(folder("behind"), folder("landing"));
    for (const command of [COMMANDS.removeWorktree(clone, { at: place("landing") }), COMMANDS.abandonMerge(clone, { at: place("landing") })]) {
      expect(await ask(command)).toEqual(failed({ kind: "worktrees", path: folder("landing"), why: "link" }));
    }
    expect(existsSync(folder("behind"))).toBe(true);

    const other = repository();
    expect(await ask(COMMANDS.addWorktree(other.clone, { at: other.place("landing"), branch: "task-2", commit: other.first }))).toEqual(succeeded(null));
    const list = await ask(COMMANDS.worktrees(other.clone));
    expect(list.ok && list.value.find(({ path }) => path === other.folder("landing"))).toEqual({ path: other.folder("landing"), commit: other.first, branch: "task-2" });
  }, LIMIT);

  test("a place that is no worktree, or whose settings name other files, is not emptied in the name of the repository round it", async () => {
    const one = repository();
    spawnSync("git", ["merge", "-q", "clash"], { cwd: one.clone });
    const unmerged = git(one.clone, "ls-files", "--unmerged");
    expect(unmerged).not.toBe("");
    mkdirSync(one.folder("landing"));
    expect(await ask(COMMANDS.abandonMerge(one.clone, { at: one.place("landing") }))).toEqual(failed({ why: "not-the-worktree", path: one.folder("landing") }));
    git(one.folder("gone"), "config", "--worktree", "core.worktree", one.clone);
    expect(await ask(COMMANDS.abandonMerge(one.clone, { at: one.place("gone") }))).toEqual(failed({ why: "not-the-worktree", path: one.folder("gone") }));
    expect(git(one.clone, "ls-files", "--unmerged")).toBe(unmerged);
  }, LIMIT);

  test("outside a repository git's own refusal is the answer, as raw text", async () => {
    const said = await ask(COMMANDS.status(fresh()));
    expect(said).toMatchObject(failed({ why: "refused", code: 128 }));
    expect(!said.ok && said.error.why === "refused" && said.error.said.raw).toStartWith("fatal: not a git repository");
  }, LIMIT);
});

// ---- what is not what git prints

describe("EDGE", () => {
  const ID = "3ed8c0d2aa07f1b16d0a8a2f0e5f6a4d1c2b3a49";
  const CHANGED = `1 .M N... 100644 100644 100644 ${ID} ${ID} a.txt`;
  const line = { raw: "" };
  /** For each command that reads what git prints: what it usually prints, and beside it texts that hold a line it never prints, with that line. */
  const READS: Readonly<Record<keyof typeof COMMANDS, null | { readonly usual: string; readonly odd: readonly (readonly [text: string, line: string])[] }>> = {
    version: { usual: "git version 2.50.1 (Apple Git-155)\n", odd: [["2.50.1\n", "2.50.1"], ["git version 2.50.1", "git version 2.50.1"], ["", ""]] },
    top: { usual: "/a b/c\n", odd: [["a/b\n", "a/b"], ["/a\uFFFD\n", "/a\uFFFD"], ["/a", "/a"], ["/a\n/b\n", "/a\n/b\n"], ["", ""]] },
    settings: {
      usual: "unknown\0file:/Library/git-core/gitconfig\0credential.helper\nosxkeychain\0system\0file:/etc/gitconfig\0a.b\nc\0local\0file:.git/config\0filter.a\nb\0worktree\0file:/w\0x.Y z.v\0",
      odd: [
        ["local\0file:.git/config\0a.b\nc\0elsewhere\0file:a\0a.b\nc\0", "elsewhere"], ["local\0.git/config\0a.b\nc\0", ".git/config"],
        ["local\0file:.git/config\0no name\nc\0", "no name\nc"], ["local\0file:.git/config\0", ""], ["local\0file:.git/config\0a.b\nc", "a.b\nc"],
      ],
    },
    nested: {
      usual: `100644 ${ID} 0\ta\uFFFD\n.txt\x00160000 ${ID} 0\tx\0`,
      odd: [[`160000 ${ID} 0\tx\x00040000 ${ID} 0\ty\0`, `040000 ${ID} 0\ty`], [`160000 ${ID} 0\tx\uFFFD\0`, `160000 ${ID} 0\tx\uFFFD`], [`160000 ${ID} 0\tx`, `160000 ${ID} 0\tx`]],
    },
    tracks: { usual: "a\uFFFD\n.txt\0", odd: [["", ""], ["a.txt", "a.txt"], ["a.txt\n", "a.txt\n"]] },
    status: {
      usual: `${CHANGED}\0? new\0u UU N... 100644 100644 100644 100644 ${ID} ${ID} ${ID} c.txt\x001 .M SCMU 160000 160000 160000 ${ID} ${ID} x\0`,
      odd: [
        [`${CHANGED}\0M a.txt\0`, "M a.txt"], [`? new\0${CHANGED.replace("N...", "N")}\0`, CHANGED.replace("N...", "N")], [`? a\uFFFD\0`, "? a\uFFFD"], ["? \0", "? "],
        [`${CHANGED}\0? ne`, "? ne"], [`${CHANGED}\n`, `${CHANGED}\n`], ["? new\0\0", ""],
      ],
    },
    commitAt: { usual: `${ID}\n`, odd: [[`${ID.slice(1)}\n`, ID.slice(1)], [`${ID.toUpperCase()}\n`, ID.toUpperCase()], [`${ID}`, ID], ["HEAD\n", "HEAD"], ["", ""]] },
    commitsSince: { usual: `${ID}\n${ID}\n`, odd: [[`${ID}\nmerge ${ID}\n`, `merge ${ID}`], [`${ID}\n${ID.slice(0, 7)}`, ID.slice(0, 7)], [`${ID}\n\n`, ""]] },
    commitsMadeIn: { usual: `${ID} commit: a\n${ID} checkout: moving from a to b\n${ID} \n`, odd: [[`${ID} commit: a\ncommit: b\n`, "commit: b"], [`${ID}\n`, ID], [`${ID} commit: a`, `${ID} commit: a`]] },
    lineage: {
      usual: `${ID} ${ID} ${ID} ${ID}\n${ID} ${ID} \n`,
      odd: [[`${ID} ${ID}\n`, `${ID} ${ID}`], [`${ID} ${ID} ${ID} \n`, `${ID} ${ID} ${ID} `], [`${ID} tree ${ID}\n`, `${ID} tree ${ID}`], [`${ID} ${ID} ${ID} HEAD\n`, `${ID} ${ID} ${ID} HEAD`], [`${ID} ${ID} ${ID}`, `${ID} ${ID} ${ID}`]],
    },
    mergedTree: { usual: `${ID}\n`, odd: [[`${ID}\nCONFLICT\n`, "CONFLICT"], [`${ID.slice(1)}\n`, ID.slice(1)], [ID, ID], ["", ""]] },
    changesSince: {
      usual: `\0${ID}\0\na b.txt\0d/\uFFFD\0\0${ID}\0\0${ID}\0\n\nc\0`,
      odd: [[`${ID}\0\na\0`, ID], [`\0${ID.slice(1)}\0\na\0`, ID.slice(1)], [`\0${ID}\0a\0`, "a"], [`\0${ID}\0\na`, "\na"], ["\0", ""], [`\0${ID}\0\n\0`, "\n"], [`\0${ID}\0\0`, ""]],
    },
    commitsAhead: { usual: "12\n", odd: [["-1\n", "-1"], ["1.5\n", "1.5"], ["3", "3"], ["", ""], ["1\n2\n", "1\n2\n"]] },
    everyCommitSince: { usual: `${ID}\n${ID}\n`, odd: [[`${ID}\nmerge ${ID}\n`, `merge ${ID}`], [`${ID}\n${ID.slice(0, 7)}`, ID.slice(0, 7)], [`${ID}\n\n`, ""]] },
    changedSinceTheMerge: { usual: "a b\0d/\n\uFFFD\0", odd: [["a\0b", "b"], ["\0", ""]] },
    filesAhead: { usual: "a b\0d/\n\uFFFD\0", odd: [["a\0b", "b"], ["\0", ""]] },
    filesAt: { usual: "a b\0d/\n\uFFFD\0", odd: [["a\0b", "b"], ["\0", ""]] },
    sizesAt: {
      usual: `100644 blob ${ID}    3357\ta b\n\uFFFD\x00160000 commit ${ID}       -\tx\0`,
      odd: [[`100644 blob ${ID}\ta\0`, `100644 blob ${ID}\ta`], [`100644 tree ${ID} -\ta\0`, `100644 tree ${ID} -\ta`], [`100644 blob ${ID} 3\ta`, `100644 blob ${ID} 3\ta`]],
    },
    sizesInIndex: { usual: "0 12 a b\n\uFFFD\x002 9 c\x000 - x\0", odd: [["4 12 a\0", "4 12 a"], ["0 big a\0", "0 big a"], ["0 12 \0", "0 12 "], ["0 12 a", "0 12 a"]] },
    // Every text may stand in a file, and in the message of a commit.
    fileAt: { usual: "a\n\0\uFFFD", odd: [] },
    messagesSince: { usual: "a\n\n\uFFFD\n", odd: [] },
    linesBetween: { usual: "diff --git a/a b/a\n-\0\n+\uFFFD\n", odd: [] },
    topOf: {
      usual: `100644 blob ${ID}\ta b\n.txt\x00040000 tree ${ID}\td\x00160000 commit ${ID}\tx\0`,
      odd: [[`100644 blob ${ID}\0`, `100644 blob ${ID}`], [`100644 blob ${ID}\ta\uFFFD\0`, `100644 blob ${ID}\ta\uFFFD`], [`100644 tag ${ID}\ta\0`, `100644 tag ${ID}\ta`], [`100644 blob ${ID}\ta`, `100644 blob ${ID}\ta`]],
    },
    makeTree: { usual: `${ID}\n`, odd: [[`${ID}\n${ID}\n`, `${ID}\n${ID}\n`], [`${ID.slice(1)}\n`, ID.slice(1)], [ID, ID], ["", ""]] },
    commitOfTree: { usual: `${ID}\n`, odd: [[`${ID.slice(1)}\n`, ID.slice(1)], [ID, ID], ["", ""]] },
    remoteAddress: { usual: "/a b\n", odd: [["/a\n/b\n", "/a\n/b\n"], ["\n", ""], ["/a", "/a"]] },
    branchAt: { usual: "refs/heads/a/b\n", odd: [["main\n", "main"], ["refs/heads/\n", "refs/heads/"], ["refs/heads/a", "refs/heads/a"], ["", ""]] },
    branchesAndTags: { usual: "refs/heads/a/b\nrefs/tags/v1\n", odd: [["refs/heads/a\nrefs/notes/b\n", "refs/notes/b"], ["refs/heads/\n", "refs/heads/"], ["refs/tags/v1", "refs/tags/v1"]] },
    takesForABranch: { usual: "a/b\n", odd: [["a/b", "a/b"], ["", ""], ["a/b\na\n", "a/b\na\n"]] },
    headOf: { usual: `${ID} refs/heads/a/b A subject: of two\uFFFD words\n${ID} refs/heads/a/b/c \n`, odd: [["a\n", "a"], [`none refs/heads/a b\n`, "none refs/heads/a b"], [`${ID} refs/tags/a b\n`, `${ID} refs/tags/a b`], [`${ID} refs/heads/a b`, `${ID} refs/heads/a b`]] },
    pushSettings: {
      usual: "local\0push.default\nmatching\0global\0remote.A b.c.push\nrefs/heads/*\0command\0submodule.recurse\nfalse\0unknown\0push.followtags\0",
      odd: [["elsewhere\0push.default\nx\0", "elsewhere"], ["local\0user.name\nA\0", "user.name\nA"], ["local\0", ""], ["local\0push.default\nx", "push.default\nx"]],
    },
    tagsOf: {
      usual: `${ID}  0 12 v1\n${ID} ${ID} 3 0 a/v2\n`,
      odd: [[`${ID}  0 12 v1\n${ID} 0 12 v1\n`, `${ID} 0 12 v1`], [`${ID}  0 v1\n`, `${ID}  0 v1`], [`${ID} none 0 1 v1\n`, `${ID} none 0 1 v1`], [`${ID}  0 1 \n`, `${ID}  0 1 `], [`${ID}  0 1 v1`, `${ID}  0 1 v1`]],
    },
    worktrees: {
      usual: `worktree /a\0HEAD ${ID}\0branch refs/heads/b/c\0\0worktree /d\0HEAD ${ID}\0detached\0locked for a reason\0prunable\0\0worktree /e\0bare\0\0`,
      odd: [
        [`worktree /a\0HEAD ${ID}\0branch main\0\0`, "branch main"], [`worktree a\0HEAD ${ID}\0\0`, "worktree a"], [`HEAD ${ID}\0\0`, `HEAD ${ID}`], ["worktree /a\0HEAD none\0\0", "HEAD none"],
        ["worktree /a\0odd\0\0", "odd"], [`worktree /a\0HEAD ${ID}\0`, "/a"], ["worktree /a\uFFFD\0\0", "worktree /a\uFFFD"], [`worktree /a\0HEAD ${ID}\0worktree /b\0\0`, "worktree /b"],
      ],
    },
    // These print nothing that is read: that they ended well is their answer.
    addWorktree: null, removeWorktree: null, merge: null, commitMerge: null, abandonMerge: null, moveBranch: null, fastForward: null, isHeldBy: null, holdsLine: null,
  };

  test("a line git never prints is the refusal, and no value comes out of what stands round it", () => {
    const some = commitNamed(ID);
    const made: Readonly<Record<string, GitCommand<unknown>>> = {
      version: COMMANDS.version("/"), top: COMMANDS.top("/"), settings: COMMANDS.settings("/"), nested: COMMANDS.nested("/"), tracks: COMMANDS.tracks("/", { file: "a.txt" }), status: COMMANDS.status("/"), commitAt: COMMANDS.commitAt("/", { name: "HEAD" }),
      commitsSince: COMMANDS.commitsSince("/", { branch: "a", since: some }), changesSince: COMMANDS.changesSince("/", { branch: "a", since: some }), commitsAhead: COMMANDS.commitsAhead("/", { of: some }), commitsMadeIn: COMMANDS.commitsMadeIn("/"), filesAhead: COMMANDS.filesAhead("/", { of: some }), filesAt: COMMANDS.filesAt("/", { commit: some }), fileAt: COMMANDS.fileAt("/", { commit: some, path: "a" }), remoteAddress: COMMANDS.remoteAddress("/", { remote: "a" }), worktrees: COMMANDS.worktrees("/"),
      lineage: COMMANDS.lineage("/", { from: some, since: some }), mergedTree: COMMANDS.mergedTree("/", { into: some, commit: some }),
      sizesAt: COMMANDS.sizesAt("/", { commit: some }), sizesInIndex: COMMANDS.sizesInIndex("/"), branchAt: COMMANDS.branchAt("/"), branchesAndTags: COMMANDS.branchesAndTags("/"), pushSettings: COMMANDS.pushSettings("/"), tagsOf: COMMANDS.tagsOf("/", { branch: "a", head: some }),
      takesForABranch: COMMANDS.takesForABranch("/", { name: "a/b" }), headOf: COMMANDS.headOf("/", { branch: "a" }),
      everyCommitSince: COMMANDS.everyCommitSince("/", { branch: "a", since: some }), changedSinceTheMerge: COMMANDS.changedSinceTheMerge("/"),
      messagesSince: COMMANDS.messagesSince("/", { head: some, since: some }), linesBetween: COMMANDS.linesBetween("/", { from: some, to: some }), topOf: COMMANDS.topOf("/", { commit: some }),
      makeTree: COMMANDS.makeTree("/", { listed: [] }), commitOfTree: COMMANDS.commitOfTree("/", { tree: ID, message: maskCommand({ raw: "a" }) }),
    };
    const read = Object.entries(READS).flatMap(([name, one]) => (one === null ? [] : [[name, one] as const]));
    expect(read.map(([name]) => name).sort()).toEqual(Object.keys(made).sort());
    for (const [name, { usual, odd }] of read) {
      expect({ name, ok: made[name]?.reads({ raw: usual }).ok }).toEqual({ name, ok: true });
      for (const [text, bad] of odd) expect({ name, text, said: made[name]?.reads({ raw: text }) }).toEqual({ name, text, said: failed({ ...line, raw: bad }) });
    }
  });

  /** A git outside every project that is the real one, but for one of its commands. */
  function odd(command: string, prints: string): { readonly asked: () => readonly string[] } {
    const folder = fresh();
    const kept = join(folder, "asked");
    const real = git("/", "--exec-path");
    writeFileSync(join(folder, "says"), prints);
    writeFileSync(join(folder, "git"), `#!/bin/sh\necho "$*" >> '${kept}'\ncase " $* " in *" ${command} "*) exec cat '${folder}/says' ;; esac\nexec '${real}/git' "$@"\n`, { mode: 0o755 });
    process.env["PATH"] = `${folder}:${PATH}`;
    return { asked: () => readFileSync(kept, "utf8").trimEnd().split("\n") };
  }
  test("through the one git function such a line is the answer, and where it stands in the settings the command is not started", async () => {
    const { clone } = repository();
    odd("status", `${CHANGED}\0odd\0`);
    expect(await ask(COMMANDS.status(clone))).toEqual(failed({ why: "not-understood", said: { raw: "odd" } }));
    const { asked } = odd("config", "local\0odd\0a.b\nc\0");
    expect(await ask(COMMANDS.status(clone))).toEqual(failed({ why: "not-understood", said: { raw: "odd" } }));
    expect(asked().length).toBe(1);
    const nested = odd("ls-files", "odd\0");
    expect(await ask(COMMANDS.status(clone))).toEqual(failed({ why: "not-understood", said: { raw: "odd" } }));
    expect(nested.asked().some((words) => words.includes(" status "))).toBe(false);
  });

  describe("a setting whose scope git cannot name", () => {
    /** What Apple's git prints first in every folder: two settings of the file it ships with. */
    const FILE = "/Library/Developer/CommandLineTools/usr/share/git-core/gitconfig";
    const setting = (origin: string, text: string): string => `unknown\0${origin}\0${text}\0`;
    const shipped = (file: string): string => setting(`file:${file}`, "credential.helper\nosxkeychain") + setting(`file:${file}`, "init.defaultbranch\nmain");
    const LOCAL = "local\0file:.git/config\0core.bare\nfalse\0";

    test("stops nothing where its file lies outside the repository", async () => {
      const { clone, folder, main } = repository();
      const beside = join(fresh(), "gitconfig");
      for (const file of [FILE, "/Applications/Xcode.app/Contents/Developer/usr/share/git-core/gitconfig", beside, `${clone}-beside/gitconfig`]) {
        odd("config", shipped(file) + setting(`file:${file}`, "includeif.onbranch:new.path\nmore") + LOCAL);
        for (const from of [clone, folder("behind")]) expect(await ask(COMMANDS.status(from))).toEqual(succeeded([]));
        // No worktree stands here, though the repository does.
        expect(await ask(COMMANDS.commitAt(join(clone, ".git"), { name: "refs/heads/main" }))).toEqual(succeeded(main));
      }
      const outside = await ask(COMMANDS.commitAt(fresh(), { name: "HEAD" }));
      expect(outside).toMatchObject(failed({ why: "refused", code: 128 }));
    }, LIMIT);

    test("is judged as one of the repository's where its file lies inside it, by whatever name, or is not a whole path", async () => {
      const one = repository();
      const { clone } = one;
      const outside = fresh();
      // A link out of the repository is the repository's word, and a link into it leads to the repository's file.
      symlinkSync(join(outside, "gitconfig"), join(clone, "leads-out"));
      symlinkSync(clone, join(outside, "leads-in"));
      // One worktree lies in the checkout it was made from, and one beside it.
      const [behind, apart] = [one.folder("behind"), join(outside, "apart")];
      git(clone, "worktree", "add", "-q", "--detach", apart, one.first);
      const inside: readonly (readonly [from: string, file: string, named?: string])[] = [
        [clone, join(clone, ".git/config")], [clone, join(clone, "deep/gitconfig")], [clone, join(clone, "leads-out")], [clone, join(outside, "leads-in/gitconfig")],
        [clone, ".git/config", join(clone, ".git/config")], [behind, join(behind, "gitconfig")], [behind, join(clone, ".git/gitconfig")], [behind, join(clone, "gitconfig")],
        [apart, join(apart, "gitconfig")], [apart, join(clone, "gitconfig")],
      ];
      for (const [from, file, named = file] of inside) {
        odd("config", shipped(FILE) + setting(`file:${file}`, "filter.a.clean\nplanted") + LOCAL);
        expect(await ask(COMMANDS.status(from))).toEqual(failed({ why: "names-a-program", settings: [{ name: "filter.a.clean", file: named }] }));
        odd("config", shipped(FILE) + setting(`file:${file}`, "includeif.onbranch:new.path\nmore") + LOCAL);
        expect(await ask(COMMANDS.addWorktree(from, { at: one.place("landing"), branch: null, commit: one.main }))).toEqual(failed({ why: "on-a-condition", settings: [{ name: "includeif.onbranch:new.path", file: named }] }));
      }
    }, LIMIT);

    test("is a line git never prints where no file is named, as it is for one of the repository's", async () => {
      const { clone } = repository();
      for (const scope of ["unknown", "local"]) {
        for (const origin of ["", "command line:", "blob:HEAD:.gitmodules", "standard input:"]) {
          odd("config", `${scope}\0${origin}\0credential.helper\nosxkeychain\0`);
          expect(await ask(COMMANDS.status(clone))).toEqual(failed({ why: "not-understood", said: { raw: origin } }));
        }
      }
    }, LIMIT);
  });

  test("git is started in the folder it is for, by a list of arguments, and with no name of git's own from the environment of the call", async () => {
    const { clone } = repository();
    const folder = fresh();
    writeFileSync(join(folder, "git"), `#!/bin/sh\n{ pwd; env; } > '${folder}/seen'\nexit 3\n`, { mode: 0o755 });
    process.env["PATH"] = `${folder}:${PATH}`;
    process.env["GIT_DIR"] = "/elsewhere";
    try {
      expect(await ask(COMMANDS.status(clone))).toEqual(failed({ why: "refused", code: 3, said: { raw: "" } }));
    } finally {
      delete process.env["GIT_DIR"];
    }
    const [stood, ...names] = readFileSync(join(folder, "seen"), "utf8").split("\n");
    expect(stood).toBe(clone);
    expect(names.some((name) => name.startsWith("HOME="))).toBe(true);
    // What it is told is that nothing is to be fetched, and by no transport.
    expect(names.filter((name) => name.startsWith("GIT_")).sort()).toEqual(["GIT_ALLOW_PROTOCOL=", "GIT_NO_LAZY_FETCH=1"]);
  });
});
