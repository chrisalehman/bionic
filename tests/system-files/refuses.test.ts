// What the removal refuses. It is handed a recorder in place of the system's removal, and nothing in this file can remove a
// thing. An owned folder with a path its kind did not give is made here by changing one that was proved, as no other code may.
import "../preload.ts";
import { afterAll, describe, expect, mock, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, realpathSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import * as os from "node:os";
import { dirname, join } from "node:path";
import { fixedName, type OwnedPath, type OwningFolder, parseId } from "../../payload/ts/core/ids.ts";
import type { Result } from "../../payload/ts/core/result.ts";
import { removeOwned } from "../../payload/ts/system/files.ts";
import { homeStore, type NotOwned, protectedStore, protectedStoreInHome, SANDBOX_RUN, sandboxFolder, sandboxMark, sandboxStart, scratchFolder, stateFolder, worktreesFolder } from "../../payload/ts/system/owned.ts";
import { valueOf } from "../support/value-of.ts";

// world/ holds the home, people/person, and in it Claude's folder and two projects, one with a git folder; and other/ beside it.
const world = realpathSync(mkdtempSync(join(os.tmpdir(), "refuses-")));
const home = join(world, "people/person");
const claude = join(home, ".claude");
const project = join(home, "work/project");
const plain = join(home, "work/plain");
const git = join(project, ".git");
const run = join(world, `${SANDBOX_RUN}abc`);
const temp = join(world, "temp");

function lay(folders: readonly string[], files: readonly string[] = []): void {
  for (const folder of folders) mkdirSync(folder, { recursive: true });
  for (const file of files) {
    mkdirSync(dirname(file), { recursive: true });
    writeFileSync(file, "x\n");
  }
}
lay([join(git, "objects"), join(git, "refs"), plain, run, temp, join(world, "other/in")], [join(git, "HEAD"), join(claude, "plugins/installed_plugins.json"), sandboxMark(run)]);

// The home this process is given, and the one the account has.
const real = { ...os };
const before = { given: process.env["HOME"], temp: process.env["TMPDIR"], account: os.userInfo().homedir, number: os.userInfo().uid };
let { account, number } = before;
process.env["HOME"] = home;
process.env["TMPDIR"] = temp;
void mock.module("node:os", () => ({ ...real, userInfo: () => ({ ...real.userInfo(), homedir: account, uid: number }) }));
afterAll(() => {
  process.env["HOME"] = before.given;
  process.env["TMPDIR"] = before.temp;
  void mock.module("node:os", () => real);
});

const taken: string[] = [];
/** What is to go stands under a fresh name beside the one it had. It is known here by that one, and put back under it. */
const record = async (path: string): Promise<void> => {
  const had = path.replace(/\.[0-9a-f-]{36}$/, "");
  expect(path).not.toBe(had);
  taken.push(had);
  renameSync(path, had);
};
/** Why the removal refused, or what it said, and what reached the recorder. */
async function asked(at: OwnedPath): Promise<{ readonly said: string; readonly taken: readonly string[] }> {
  taken.length = 0;
  const answer = await removeOwned(at, record);
  return { said: answer.ok ? answer.value : answer.error.why, taken: [...taken] };
}
const why = (answer: Result<OwningFolder, NotOwned>): string => (answer.ok ? "given" : answer.error.why);
const at = (owner: OwningFolder, ...names: OwnedPath["names"]): OwnedPath => ({ owner, names });
const moved = (owner: OwningFolder, path: string, ...names: OwnedPath["names"]): OwnedPath => at({ ...owner, path }, ...names);
/** Names no maker gave. */
const forged = (owner: OwningFolder, ...names: readonly string[]): OwnedPath => at(owner, ...(JSON.parse(JSON.stringify(names)) as OwnedPath["names"]));

const key = valueOf(parseId("project", "a-key"));
const state = (): OwningFolder => valueOf(stateFolder(project));
const store = (): OwningFolder => valueOf(homeStore(claude));
const [RUN, NOTE, DEEP] = [valueOf(parseId("run", "run-1")), fixedName("note.md"), fixedName("deep")];
/** One of each kind. */
const kinds = (): readonly (readonly [OwningFolder, string])[] => [
  [valueOf(protectedStore(git)), join(git, "bionic-3")], [valueOf(protectedStoreInHome(claude, key)), join(claude, "bionic-3/projects/a-key")],
  [state(), join(project, ".bionic/state")], [store(), join(claude, "bionic-3")], [valueOf(worktreesFolder(project)), join(project, ".worktrees")],
  [valueOf(scratchFolder("session-1")), join(temp, `bionic-3-scratch-${number}/session-1`)],
];

describe("REFUSES", () => {
  test("what each kind owns reaches the recorder by its whole path, a name in it and the folder itself", async () => {
    for (const [owner, path] of kinds()) {
      expect(owner.path).toBe(path);
      expect(await asked(at(owner, RUN))).toEqual({ said: "was-absent", taken: [] });
      lay([join(path, RUN)]);
      expect(await asked(at(owner, RUN))).toEqual({ said: "removed", taken: [join(path, RUN)] });
      expect(await asked(at(owner))).toEqual({ said: "removed", taken: [path] });
    }
  });

  test("a start of the sandbox is owned in a folder named as a run with its mark beside it, whatever was put in it, and in no other", async () => {
    const start = valueOf(sandboxStart(run));
    expect([dirname(start.path), start.path === valueOf(sandboxStart(run)).path]).toEqual([run, false]);
    lay([join(start.path, "tmp/clone/.git")]);
    expect(await asked(at(start))).toEqual({ said: "removed", taken: [start.path] });
    lay([join(world, `${SANDBOX_RUN}unmarked`), join(world, "marked")], [sandboxMark(join(world, "marked"))]);
    for (const other of [`${SANDBOX_RUN}unmarked`, "marked", "other"]) {
      expect(sandboxStart(join(world, other))).toMatchObject({ ok: false, error: { why: "no-proof" } });
      expect(await asked(moved(start, join(world, other, "start-1")))).toEqual({ said: "no-proof", taken: [] });
    }
    expect(await asked(moved(start, run))).toEqual({ said: "no-proof", taken: [] });
  });
  test("a folder directly in a run is owned by its name, and no name leads elsewhere", async () => {
    lay([join(run, "g/objects"), join(run, "deep/er")], [join(run, "g/HEAD")]);
    expect(await asked(at(valueOf(sandboxFolder(run, "g"))))).toEqual({ said: "removed", taken: [join(run, "g")] });
    for (const name of ["", ".", "..", "deep/er", "../other", "/", "a b"]) expect({ name, said: why(sandboxFolder(run, name)) }).toEqual({ name, said: "no-proof" });
    symlinkSync(join(world, "other"), join(run, "link"));
    expect(why(sandboxFolder(run, "link"))).toBe("link");
  });

  const ofAccount = (one: number): string => join(temp, `bionic-3-scratch-${one}`);
  test("the agents' scratch folder is owned in the temp folder alone, under this account's own number, and nothing above a session's part is", async () => {
    const own = valueOf(scratchFolder("session-1"));
    for (const path of [join(ofAccount(number + 1), "session-1"), join(ofAccount(number)), join(temp, "session-1"), join(temp, "bionic-3-scratch-/session-1"), join(temp, "deep", `bionic-3-scratch-${number}`, "session-1"), join(world, "other", `bionic-3-scratch-${number}`, "session-1")]) {
      lay([path]);
      expect({ path, ...(await asked(moved(own, path))) }).toEqual({ path, said: "no-proof", taken: [] });
      expect({ path, ...(await asked(moved(own, path, RUN))) }).toEqual({ path, said: "no-proof", taken: [] });
    }
    for (const given of ["temp", join(world, "none")]) {
      process.env["TMPDIR"] = given;
      const said = why(scratchFolder("session-1"));
      process.env["TMPDIR"] = temp;
      expect({ given, said }).toEqual({ given, said: given === "temp" ? "not-a-whole-path" : "absent" });
    }
  });
  test("no session's name leads out of the scratch folder, and no link at a session's part or above it is followed", async () => {
    lay([join(ofAccount(number), "session-1/in")]);
    for (const name of ["", ".", "..", "session-1/in", "../session-1", "/", "/etc", "a b", "a.b"]) expect({ name, said: why(scratchFolder(name)) }).toEqual({ name, said: "name" });
    symlinkSync(join(world, "other"), join(ofAccount(number), "session-2"));
    expect(why(scratchFolder("session-2"))).toBe("link");
    const own = valueOf(scratchFolder("session-1"));
    renameSync(ofAccount(number), join(temp, "away"));
    symlinkSync(join(temp, "away"), ofAccount(number));
    expect([why(scratchFolder("session-1")), await asked(at(own, fixedName("in")))]).toEqual(["no-proof", { said: "no-proof", taken: [] }]);
    renameSync(ofAccount(number), join(temp, "link"));
    renameSync(join(temp, "away"), ofAccount(number));
    expect(await asked(at(own, fixedName("in")))).toEqual({ said: "removed", taken: [join(own.path, "in")] });
  });
  test("a scratch folder of this account's number that another account made is not owned, nor is a file of that name", async () => {
    // Nobody can make a folder another account's here, so the account is given another number than the folder's owner has.
    number += 1;
    lay([join(ofAccount(number), "session-1")]);
    const said = why(scratchFolder("session-1"));
    number = before.number;
    expect([said, why(scratchFolder("session-1"))]).toEqual(["no-proof", "given"]);
    process.env["TMPDIR"] = join(world, "shared");
    lay([], [join(world, "shared", `bionic-3-scratch-${number}`)]);
    const file = why(scratchFolder("session-1"));
    process.env["TMPDIR"] = temp;
    expect(file).toBe("not-a-folder");
  });

  // ---- a folder no function of owned.ts gave

  const folders: readonly (readonly [string, string])[] = [
    ["an empty path", ""], ["the root", "/"], ["the current folder", "."], ["the parent", ".."], ["a path that is not whole", ".bionic/state"],
    ["the home", home], ["the home with a slash", `${home}/`], ["a folder that holds the home", join(world, "people")], ["one far above it", world],
    ["the account's home, whatever home was given", os.userInfo().homedir], ["the folder that holds it", dirname(os.userInfo().homedir)],
    ["a folder directly in the home", join(home, "work")], ["a project", project], ["a git folder", git], ["Claude's own folder", claude],
    ["the folder 2.x kept", join(claude, "bionic")], ["the folder above an owned one, by ..", `${project}/.bionic/state/..`],
    ["the owned folder by ..", `${project}/../project/.bionic/state`], ["the owned folder with a slash", `${project}/.bionic/state/`],
    ["a folder of bionic's name, with bionic's files in it, where no kind stands", join(world, "other/bionic-3")],
  ];
  test.each(folders)("%s is no owned folder, of any kind and with any name below it", async (_, path) => {
    lay([join(project, ".bionic/state/deep"), join(claude, "bionic/deep")], [join(world, "other/bionic-3/record.jsonl")]);
    for (const [owner] of [...kinds(), [valueOf(sandboxStart(run))] as const]) {
      for (const one of [moved(owner, path), moved(owner, path, DEEP)]) expect(await asked(one)).toEqual({ said: "no-proof", taken: [] });
    }
  });

  test("a folder of one kind is not one of another, and a kind nobody named owns nothing", async () => {
    lay([state().path, store().path]);
    expect(await asked(moved(store(), state().path))).toEqual({ said: "no-proof", taken: [] });
    expect(await asked(moved(state(), store().path))).toEqual({ said: "no-proof", taken: [] });
    for (const kind of ["anything", "toString", ""]) expect(await asked(at({ ...state(), kind }))).toEqual({ said: "no-proof", taken: [] });
  });

  // ---- what each function refuses to give

  test("the home store stands only in a folder that holds a file of Claude Code's own", () => {
    const places: readonly (readonly [string, string, string])[] = [
      ["nothing", "", "no-proof"], ["what a person writes", "settings.json", "no-proof"], ["a page", "CLAUDE.md", "no-proof"], ["bionic's store alone", "bionic-3/record.jsonl", "no-proof"],
      ["its state", ".claude.json", "given"], ["its history", "history.jsonl", "given"], ["its list of plugins", "plugins/installed_plugins.json", "given"],
    ];
    for (const [name, file, said] of places) {
      const folder = join(home, "claude", name);
      lay([folder], file === "" ? [] : [join(folder, file)]);
      expect({ name, home: why(homeStore(folder)), project: why(protectedStoreInHome(folder, key)) }).toEqual({ name, home: said, project: said });
    }
    lay([join(home, "claude/a folder of that name/.claude.json")]);
    expect(why(homeStore(join(home, "claude/a folder of that name")))).toBe("no-proof");
  });

  test("the protected store stands only in a git folder", () => {
    for (const missing of ["HEAD", "objects", "refs"]) {
      const folder = join(world, "git", missing);
      lay([folder, ...["objects", "refs"].filter((one) => one !== missing).map((one) => join(folder, one))], missing === "HEAD" ? [] : [join(folder, "HEAD")]);
      expect({ missing, said: why(protectedStore(folder)) }).toEqual({ missing, said: "no-proof" });
    }
    // The three names with one of the wrong kind: a file where git keeps a folder, or the other way.
    for (const odd of ["HEAD", "objects", "refs"]) {
      const folder = join(world, "git-odd", odd);
      const isFolder = (one: string): boolean => (one === "HEAD") === (one === odd);
      const names = ["HEAD", "objects", "refs"];
      lay(names.filter(isFolder).map((one) => join(folder, one)), names.filter((one) => !isFolder(one)).map((one) => join(folder, one)));
      expect({ odd, said: why(protectedStore(folder)) }).toEqual({ odd, said: "no-proof" });
    }
    expect([why(protectedStore(project)), why(protectedStore(git))]).toEqual(["no-proof", "given"]);
  });

  test("a folder that is not there, one not named whole and a file give nothing", () => {
    lay([], [join(world, "file")]);
    for (const make of [stateFolder, worktreesFolder, homeStore, protectedStore, sandboxStart]) {
      expect([why(make(join(world, "none"))), why(make("")), why(make("project"))]).toEqual(["absent", "not-a-whole-path", "not-a-whole-path"]);
      expect(["no-proof", "not-a-folder"]).toContain(why(make(join(world, "file"))));
    }
  });

  test("nothing directly in the home is owned, though the home holds Claude Code's own file", async () => {
    lay([join(home, "bionic-3")], [join(home, ".claude.json")]);
    expect([why(homeStore(home)), why(worktreesFolder(home)), why(stateFolder(home))]).toEqual(["directly-in-home", "directly-in-home", "given"]);
    expect(await asked(moved(store(), join(home, "bionic-3")))).toEqual({ said: "directly-in-home", taken: [] });
    symlinkSync(home, join(world, "to-home"));
    expect(why(homeStore(join(world, "to-home")))).toBe("directly-in-home");
  });

  test("an owned folder that holds the home is owned no longer, whichever home it is and however it is named", async () => {
    const own = state();
    const person = fixedName("person");
    lay([join(own.path, "person/in")]);
    expect(await asked(at(own, person))).toEqual({ said: "removed", taken: [join(own.path, "person")] });
    symlinkSync(join(own.path, "person"), join(world, "to-person"));
    for (const place of [own.path, join(own.path, "person"), join(own.path, "person/gone/far"), join(world, "to-person")]) {
      for (const homes of [[place, before.account], [home, place]] as const) {
        [process.env["HOME"], account] = homes;
        const answers = [await asked(at(own, person)), await asked(at(own, DEEP)), await asked(at(own))];
        const again = why(stateFolder(project));
        [process.env["HOME"], account] = [home, before.account];
        expect({ homes, answers, again }).toEqual({ homes, answers: answers.map(() => ({ said: "is-home-or-holds-it", taken: [] })), again: "is-home-or-holds-it" });
      }
    }
    expect((await asked(at(own, person))).said).toBe("removed");
  });

  test("with no home given, an empty one, one not named whole or one that is not there, the account's is refused still and nothing else is", async () => {
    const own = state();
    lay([join(own.path, "person")]);
    for (const given of [undefined, "", "person", join(world, "none/person")]) {
      if (given === undefined) delete process.env["HOME"];
      else process.env["HOME"] = given;
      const said = [(await asked(at(own, DEEP))).said];
      account = join(own.path, "person");
      said.push((await asked(at(own, DEEP))).said);
      [process.env["HOME"], account] = [home, before.account];
      expect({ given, said }).toEqual({ given, said: ["removed", "is-home-or-holds-it"] });
    }
  });
  test("where the disk takes a name in other letters for the same, the home is known by them, and an owned folder is not named by them", async () => {
    const own = state();
    lay([join(own.path, "person")]);
    const same = existsSync(join(own.path, "PERSON"));
    process.env["HOME"] = join(own.path, "PERSON");
    const said = (await asked(at(own))).said;
    process.env["HOME"] = home;
    expect(said).toBe(same ? "is-home-or-holds-it" : "removed");
    for (const path of [join(home, "work/PROJECT/.bionic/state"), join(project, ".BIONIC/state")]) expect((await asked(moved(own, path))).said).toBe(same || path.includes("BIONIC") ? "no-proof" : "was-absent");
  });

  // ---- a name

  test.each(["", ".", "..", "a/b", "../x", "/", "deep/", "/etc"])("the name '%s' is refused wherever it stands, and no id is made of it", async (name) => {
    lay([join(state().path, "deep/b"), join(state().path, "a/b")]);
    for (const names of [[name], ["deep", name], [name, "deep"]]) expect(await asked(forged(state(), ...names))).toEqual({ said: "name", taken: [] });
    expect(parseId("agent", name).ok).toBe(false);
  });
  test("an id with a character outside the allowed ones is never made, so it is part of no path", () => {
    for (const text of ["a.b", "a b", "a@b", "é", "a\0", "a\n", "~", "*"]) expect(parseId("agent", text)).toMatchObject({ ok: false, error: { why: "character" } });
    expect(parseId("agent", "a-B_9").ok).toBe(true);
  });

  // ---- a link

  test("a link on the way or at the end is refused, wherever it leads", async () => {
    const own = state();
    lay([join(own.path, "deep/run-1")], [join(own.path, "other/note.md")]);
    for (const [name, to] of [["out", "../../../../../other"], ["in", "deep"], ["nowhere", "none"], ["loop", "loop"], ["file", "other/note.md"]] as const) {
      symlinkSync(to, join(own.path, name));
      expect({ name, ...(await asked(forged(own, name))) }).toEqual({ name, said: "link", taken: [] });
      expect({ name, ...(await asked(forged(own, name, "run-1"))) }).toEqual({ name, said: "link", taken: [] });
      expect(await asked(at(own, DEEP, RUN))).toEqual({ said: "removed", taken: [join(own.path, "deep/run-1")] });
    }
  });
  test("an owned folder that is a link, or lies behind one, is given to nobody and refused to who had it", async () => {
    for (const name of [".bionic", ".bionic/state"]) {
      const place = join(home, "linked", name.replace("/", "-"));
      lay([join(place, ".bionic/state/run-1")]);
      const had = valueOf(stateFolder(place));
      expect((await asked(at(had, RUN))).said).toBe("removed");
      renameSync(join(place, name), join(place, "away"));
      symlinkSync(join(place, "away"), join(place, name));
      expect(why(stateFolder(place))).toBe("link");
      for (const one of [at(had), at(had, RUN)]) expect(await asked(one)).toEqual({ said: "link", taken: [] });
    }
  });
  test("a link above the folder a kind stands under is followed once, and the path without it is the one that is owned", async () => {
    symlinkSync(project, join(world, "to-project"));
    lay([state().path]);
    expect(valueOf(stateFolder(join(world, "to-project"))).path).toBe(join(project, ".bionic/state"));
    expect(await asked(moved(state(), join(world, "to-project/.bionic/state")))).toEqual({ said: "no-proof", taken: [] });
  });

  // ---- a git folder

  test("a git folder that bionic did not make is refused, in what is to go and on the way to it", async () => {
    const laid = (name: string, folders: readonly string[], files: readonly string[] = []): OwningFolder => {
      const own = join(home, "gits", name, ".bionic/state");
      lay(["deep/run-1", ...folders].map((one) => join(own, one)), files.map((one) => join(own, one)));
      return valueOf(stateFolder(join(home, "gits", name)));
    };
    const cases: readonly (readonly [string, OwningFolder, OwnedPath["names"]])[] = [
      ["in it", laid("in", ["deep/.git"]), [DEEP]], ["deep in it", laid("deep", ["deep/run-1/a/b/.git"]), [DEEP]], ["a worktree", laid("worktree", [], ["deep/run-1/.git"]), [DEEP, RUN]],
      ["a repository with no files of its own", laid("bare", ["deep/run-1/host.git/objects", "deep/run-1/host.git/refs"], ["deep/run-1/host.git/HEAD"]), [DEEP]],
      ["in the folder on the way", laid("way", ["deep/.git"]), [DEEP, RUN]], ["in the owned folder", laid("owned", [".git"]), [DEEP, RUN]], ["in the whole", laid("whole", ["a/.git"]), []],
    ];
    for (const [name, owner, names] of cases) expect({ name, ...(await asked(at(owner, ...names))) }).toEqual({ name, said: "git-folder", taken: [] });
    // A name in other letters is git's where the disk takes it for the same, as git itself finds it there.
    const letters = laid("letters", ["deep/.GIT"]);
    expect((await asked(at(letters, DEEP))).said).toBe(existsSync(join(letters.path, "deep/.git")) ? "git-folder" : "removed");
    const clean = laid("clean", ["deep/run-1/refs", "deep/run-1/objects"], ["deep/run-1/git", "deep/run-1/a.git"]);
    expect(await asked(at(clean, DEEP))).toEqual({ said: "removed", taken: [join(clean.path, "deep")] });
  });

  // ---- what is gone, or could not be seen

  test("where the proof of the folder is gone the folder is owned no longer", async () => {
    const folder = join(home, "gone/claude");
    lay([join(folder, "bionic-3/run-1")], [join(folder, "history.jsonl")]);
    const had = valueOf(homeStore(folder));
    expect((await asked(at(had, RUN))).said).toBe("removed");
    renameSync(join(folder, "history.jsonl"), join(folder, "history.old"));
    expect(await asked(at(had, RUN))).toEqual({ said: "no-proof", taken: [] });
  });
  test("a name below a file is refused, and a file in place of an owned folder too", async () => {
    lay([], [join(state().path, "note.md"), join(plain, ".worktrees")]);
    expect(await asked(at(state(), NOTE))).toEqual({ said: "removed", taken: [join(state().path, "note.md")] });
    expect(await asked(at(state(), NOTE, RUN))).toEqual({ said: "not-a-folder", taken: [] });
    expect(why(worktreesFolder(plain))).toBe("not-a-folder");
  });
  test("a folder that cannot be read is refused, since what it holds is not known", async () => {
    const owner = valueOf(stateFolder(plain));
    lay([join(owner.path, "deep")]);
    expect((await asked(at(owner, DEEP))).said).toBe("removed");
    mkdirSync(join(owner.path, "deep/shut"), { mode: 0 });
    expect(await asked(at(owner, DEEP))).toEqual({ said: "unread", taken: [] });
    expect(await asked(at(owner, DEEP, fixedName("shut"), RUN))).toEqual({ said: "unread", taken: [] });
    chmodSync(join(owner.path, "deep/shut"), 0o700);
  });
});
