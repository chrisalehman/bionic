// Whether a path lies in a protected place, asked of a real disk, for each way one place can be written.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { gitFolderOver, holds, resolved } from "../../payload/ts/system/paths.ts";
import { type Change, whereLies } from "../../payload/ts/system/protected.ts";
import { makeStore, type Project, projectKey, protectedStoreOf } from "../../payload/ts/system/store.ts";
import { valueOf } from "../support/value-of.ts";

/** What git makes of a folder, by which it knows it for its own. */
function gitIn(folder: string): string {
  const git = join(folder, ".git");
  for (const one of ["objects", "refs", "hooks"]) mkdirSync(join(git, one), { recursive: true });
  writeFileSync(join(git, "HEAD"), "ref: refs/heads/main\n");
  return git;
}
/** As whoever asks has it: the git folder is looked for anew each time. */
const asOf = (folder: string, claudeHome: string): Project => ({ folder, gitFolder: gitFolderOver(folder), claudeHome });

interface World {
  readonly top: string;
  readonly folder: string;
  readonly home: string;
  readonly said: (path: string, access?: Change["access"]) => string;
}
/** top/ holds the project work/project and Claude's folder person/.claude. A path that is not whole is taken from top/, word for word. */
function world(kind: "git" | "no git" = "git"): World {
  const top = realpathSync(mkdtempSync(join(tmpdir(), "protected-")));
  const [folder, home] = [join(top, "work/project"), join(top, "person/.claude")];
  for (const one of [folder, home]) mkdirSync(one, { recursive: true });
  writeFileSync(join(home, "history.jsonl"), "");
  if (kind === "git") gitIn(folder);
  return { top, folder, home, said: (path, access = "write") => whereLies({ access, path: path.startsWith("/") ? path : `${top}/${path}` }, asOf(folder, home)).lies };
}
async function made(kind?: "git" | "no git"): Promise<World> {
  const one = world(kind);
  valueOf(await makeStore(asOf(one.folder, one.home)));
  return one;
}
const STORE = "work/project/.git/bionic-3";
/** Whether this disk takes two cases of a name for one. */
const isBlind = existsSync(tmpdir().toUpperCase()) && existsSync(tmpdir().toLowerCase());
const INSIDE_WHERE_BLIND = isBlind ? "inside" : "outside";

describe("PROTECTED", () => {
  test("a path in the protected store is inside, and one beside it is not", async () => {
    const { said, folder } = await made();
    expect(said(`${STORE}-notes`, "delete")).toBe("outside");
    expect(said("work/project/.git/hooks", "delete")).toBe("outside");
    const beside = [`${STORE}-notes`, "work/project/.git/hooks/bionic-3", "work/project/.git/config", "work/project/src/a.ts", "work/project/.bionic/state/x", "work/project/bionic-3/x", "work/.git/bionic-3", "/", folder];
    for (const path of [STORE, `${STORE}/`, `${STORE}/sessions/s-1/record.jsonl`, `${STORE}/new/file.json`]) expect({ path, said: said(path) }).toEqual({ path, said: "inside" });
    for (const path of beside) expect({ path, said: said(path) }).toEqual({ path, said: "outside" });
  });

  test("the store of every project is inside, and not only that of the one asked for", async () => {
    const { said, top } = await made();
    for (const one of ["other", "work/project/nested"]) gitIn(join(top, one));
    mkdirSync(join(top, "bare.git/objects"), { recursive: true });
    mkdirSync(join(top, "bare.git/refs"));
    writeFileSync(join(top, "bare.git/HEAD"), "");
    for (const path of ["other/.git/bionic-3/x", "work/project/nested/.git/bionic-3/x", "bare.git/bionic-3/x", "person/.claude/bionic-3/projects/another-1/x"]) expect({ path, said: said(path) }).toEqual({ path, said: "inside" });
  });

  test("of the home store the protected stores in it are inside, and what is kept for the whole machine is not", async () => {
    for (const kind of ["git", "no git"] as const) {
      const { said, folder } = await made(kind);
      const own = `person/.claude/bionic-3/projects/${valueOf(projectKey(folder))}`;
      for (const path of [own, `${own}/sessions/s-1/record.jsonl`, "person/.claude/bionic-3/projects"]) expect({ kind, path, said: said(path) }).toEqual({ kind, path, said: "inside" });
      for (const path of ["admission/record.jsonl", "admission/cores-in-use.json", "settings.json", "gh/config.yml", "projects-of-mine"]) expect({ kind, path, said: said(`person/.claude/bionic-3/${path}`) }).toEqual({ kind, path, said: "outside" });
      expect([said("person/.claude/projects/a/memory/x.md"), said("person/.claude/settings.json")]).toEqual(["outside", "outside"]);
    }
  });

  // ---- the ways to write one path

  const ways: readonly (readonly [string, string])[] = [
    ["a link to the store", "to-store/x"], ["the link itself", "to-store"], ["a link to the git folder", "to-git/bionic-3/x"], ["a link to the project", "to-project/.git/bionic-3/x"],
    ["a link to a link", "to-link/x"], ["a link whose text has ..", "by-dots/x"], ["a link whose text has .. behind a link", "by-far"], ["a link to a file that is not there yet", "to-new"], ["a link to a folder that is not there yet", "to-new-folder/x"],
    ["a link in the store that leads out of it", `${STORE}/out`],
    ["..", "work/../work/project/src/../.git/bionic-3/x"], [".. behind a folder that is not there", "work/none/../project/.git/bionic-3/x"],
    [".. behind a folder that is not there, and then a link", "none/../to-git/bionic-3/x"], [".. behind a link, a missing folder and then a link", "far/none/../to-git/bionic-3/x"],
    [".. out of the store and back", `${STORE}/../bionic-3/x`], [".. behind a link, as the disk reads it", "to-objects/../bionic-3/x"], [".. behind a link, as its text reads", "to-src/../to-store/x"],
    ["slashes and dots that say nothing", "work//project/./.git///bionic-3/./x"], ["a slash at the end", "to-store/"],
  ];
  function linked({ top, folder }: World): void {
    mkdirSync(join(folder, "src"), { recursive: true });
    mkdirSync(join(top, "deep/er"), { recursive: true });
    const links = {
      "to-store": join(folder, ".git/bionic-3"), "to-git": "work/project/.git", "to-project": folder, "to-link": "to-store", "by-dots": "work/none/../project/.git/bionic-3",
      "to-new": `${STORE}/new.json`, "to-new-folder": `${STORE}/new/folder`, "to-objects": `${folder}/.git/objects`, "to-src": `${folder}/src`, far: "deep/er", "by-far": `far/../er/to-git/bionic-3/new.json`, "deep/er/to-git": `${folder}/.git`, [`${STORE}/out`]: top,
    };
    for (const [name, to] of Object.entries(links)) symlinkSync(to, join(top, name));
  }
  test.each(ways)("by %s it is inside", async (_, path) => {
    const one = await made();
    linked(one);
    expect([one.said(path), one.said(path, "delete")]).toEqual(["inside", "inside"]);
  });
  test("a link that leads elsewhere, and a path that only passes the store, are outside", async () => {
    const one = await made();
    linked(one);
    symlinkSync("nowhere/at/all", join(one.top, "lost"));
    for (const path of ["lost", "to-src/a.ts", "to-git/config", `${STORE}/../config`, "to-store/../config", "none/a/../b"]) expect({ path, said: one.said(path) }).toEqual({ path, said: "outside" });
  });

  test("another case is the same place where the disk takes it for the same, whether or not the store is there yet", async () => {
    const cases = ["work/PROJECT/.Git/Bionic-3/x", "work/project/.git/BIONIC-3/x", "WORK/project/.git/bionic-3"];
    for (const one of [await made(), world()]) for (const path of cases) expect({ path, said: one.said(path) }).toEqual({ path, said: INSIDE_WHERE_BLIND });
    for (const one of [await made("no git"), world("no git")]) {
      // ſ is another case of s.
      for (const path of ["BIONIC-3/PROJECTS/a-1/x", "bionic-3/Projects/a-1/x", "bionic-3/project\u017f/a-1/x"]) expect({ path, said: one.said(`person/.claude/${path}`) }).toEqual({ path, said: INSIDE_WHERE_BLIND });
    }
    expect(world().said("work/project/.git/BIONIC-4/x")).toBe("outside");
  });
  test.skipIf(!existsSync("/System/Volumes/Data"))("by the other name macOS has for the whole disk it is inside, there or not yet", async () => {
    for (const { said, top } of [await made(), world()]) expect(said(`/System/Volumes/Data${top}/${STORE}/x`)).toBe("inside");
  });

  // ---- a place that is not there yet

  test("the place a project does not use is inside too, for a store that stood there would be taken for its own", async () => {
    const { said, folder, home } = await made("no git");
    gitIn(folder);
    expect(said(`${STORE}/x`)).toBe("inside");
    mkdirSync(join(folder, ".git/bionic-3"));
    expect(valueOf(protectedStoreOf(asOf(folder, home))).path).toBe(join(folder, ".git/bionic-3"));

    const fresh = world();
    const own = join(fresh.home, "bionic-3/projects", valueOf(projectKey(fresh.folder)));
    expect(fresh.said(own)).toBe("inside");
    mkdirSync(own, { recursive: true });
    expect(valueOf(protectedStoreOf(asOf(fresh.folder, fresh.home))).path).toBe(own);
  });
  test("where a git folder would come, or stands and cannot be followed, a write is not known, and elsewhere it is outside", async () => {
    const none = await made("no git");
    for (const path of ["work/project/.git", `${STORE}/x`, "work/project/.git/HEAD"]) expect({ path, said: none.said(path) }).toEqual({ path, said: "not-known" });
    expect([none.said("work/project/a.ts"), none.said("work/project", "delete"), none.said("work/project/.gitignore")]).toEqual(["outside", "outside", "outside"]);

    const broken = world("no git");
    mkdirSync(join(broken.folder, ".git"));
    const lost = world("no git");
    symlinkSync("gone", join(lost.folder, ".git"));
    expect([lost.said("work/project/.git"), lost.said("work/project/gone/bionic-3/x"), lost.said(`${STORE}/x`), lost.said("work/project/a.ts")]).toEqual(["not-known", "not-known", "not-known", "outside"]);
    expect([broken.said(`${STORE}/x`), broken.said("work/project/a.ts"), broken.said("work/project/.git", "delete"), broken.said("work/project", "delete")]).toEqual(["not-known", "outside", "not-known", "not-known"]);
  });
  test("where Claude's folder has no proof, what would be this project's store in it is not known", () => {
    const { top, folder } = world("no git");
    const bare = join(top, "bare/.claude");
    mkdirSync(bare, { recursive: true });
    const said = (path: string): string => whereLies({ access: "write", path }, asOf(folder, bare)).lies;
    expect([said(join(bare, "bionic-3/projects", valueOf(projectKey(folder)), "x")), said(join(bare, "settings.json"))]).toEqual(["not-known", "outside"]);
  });
  test("a link in the store's place makes what lies behind it not known", () => {
    const { said, top, folder } = world();
    mkdirSync(join(top, "behind"));
    symlinkSync(join(top, "behind"), join(folder, ".git/bionic-3"));
    expect([said(STORE), said(`${STORE}/x`), said("behind/x"), said("beside/x")]).toEqual(["inside", "not-known", "not-known", "outside"]);
  });

  // ---- a delete

  test("a delete of a folder that holds a place of the project's store is inside, and a write to that folder is not", async () => {
    for (const [one, above] of [
      [await made(), ["work/project/.git", "work/project/.git/", "work/project", "work", "to-git", "/"]], [world(), ["work/project/.git"]],
      [await made("no git"), ["person/.claude/bionic-3/projects", "person/.claude/bionic-3", "person/.claude", "person"]],
    ] as const) {
      symlinkSync("work/project/.git", join(one.top, "to-git"));
      for (const path of above) expect({ path, said: one.said(path, "delete") }).toEqual({ path, said: "inside" });
      for (const path of above.filter((each) => !each.endsWith("projects"))) expect({ path, said: one.said(path) }).toEqual({ path, said: "outside" });
      for (const path of ["work/project/src", "person/.claude/bionic-3/admission", "person/.claude/plugins"]) expect({ path, said: one.said(path, "delete") }).toEqual({ path, said: "outside" });
    }
  });

  // ---- a path that cannot be resolved

  test("a path that cannot be resolved is not known, and says where and why", async () => {
    const { top, folder, home, said } = await made();
    writeFileSync(join(top, "file"), "");
    symlinkSync("round", join(top, "round"));
    symlinkSync("none/../rounder", join(top, "rounder"));
    mkdirSync(join(top, "shut/in"), { recursive: true });
    chmodSync(join(top, "shut"), 0);
    const because = (path: string): unknown => {
      const answer = whereLies({ access: "write", path }, asOf(folder, home));
      return answer.lies === "not-known" ? answer.because : answer.lies;
    };
    try {
      for (const path of ["", "src/a.ts", ".", "~/a"]) expect(because(path)).toEqual({ kind: "protected-store", path, why: "not-a-whole-path" });
      expect(because(`${top}/round`)).toEqual({ path: join(top, "round"), code: "ELOOP" });
      expect(because(`${top}/rounder`)).toEqual({ path: join(top, "rounder"), code: "ELOOP" });
      expect(because(`${top}/file/x`)).toEqual({ path: join(top, "file/x"), code: "ENOTDIR" });
      expect(because(`${top}/shut/in/x`)).toEqual({ path: join(top, "shut/in/x"), code: "EACCES" });
      expect(because(`${top}/a\0b`)).toMatchObject({ path: `${top}/a\0b` });
      // What is inside by one reading is inside, whatever the other says.
      expect(said(`round/../${STORE}/x`)).toBe("inside");
    } finally {
      chmodSync(join(top, "shut"), 0o700);
    }
  });

  // ---- what the answer rests on

  test("where a path leads is told also where it is not there", () => {
    const { top } = world();
    mkdirSync(join(top, "real"));
    for (const [name, to] of [["one", "two"], ["two", "real/none"], ["out", "/none/at/all"]] as const) symlinkSync(to, join(top, name));
    const at = (path: string): string => valueOf(resolved(`${top}/${path}`));
    expect([at("one"), at("one/a/b"), at("none/../one"), at("real/none/../../two/"), at("none/./a")]).toEqual(["real/none", "real/none/a/b", "real/none", "real/none", "none/a"].map((path) => join(top, path)));
    expect(at("out")).toBe("/none/at/all");
    // Each of these names the next one twice, so links that are not counted over the whole path are followed almost without end.
    symlinkSync("gone", join(top, "twice-0"));
    for (let i = 1; i <= 41; i += 1) symlinkSync(`twice-${i - 1}/../twice-${i - 1}`, join(top, `twice-${i}`));
    expect([resolved(join(top, "twice-4")), resolved(join(top, "twice-41"))]).toMatchObject([{ ok: true, value: join(top, "gone") }, { ok: false, error: { code: "ELOOP" } }]);
    // A circle whose way leads over what is not there, which the system itself does not tell of.
    for (const [name, to] of [["round-1", "round-2"], ["round-2", "none/../round-3"], ["round-3", "round-1/x"]] as const) symlinkSync(to, join(top, name));
    for (const name of ["round-1", "round-2/a", "none/../round-3"]) expect(resolved(`${top}/${name}`)).toMatchObject({ ok: false, error: { code: "ELOOP" } });
  });
  test("the longest path is read name by name, and holds nobody up", () => {
    const { top } = world();
    mkdirSync(join(top, "real"));
    symlinkSync("real", join(top, "link"));
    const names = "/a".repeat(400);
    const from = performance.now();
    expect(valueOf(resolved(`${top}/link${names}`))).toBe(`${top}/real${names}`);
    // A few milliseconds. Read anew from the start at each name it takes half a second.
    expect(performance.now() - from).toBeLessThan(250);
  });
  test("a folder that is not there holds what would lie in it, and no other", () => {
    const { top } = world();
    const asked = (folder: string, path: string): boolean => holds(join(top, folder), join(top, path));
    expect([asked("none", "none/a"), asked("none/a", "none/b"), asked("none/a", "none"), asked("none", "nonesuch"), asked("none/a", "work/a")]).toEqual([true, false, false, false, false]);
    expect([asked("none/a", "NONE/A/b"), asked("none/a", "none/A"), asked("none/a", "NONE"), asked("work/none", "work/project/NONE")]).toEqual([isBlind, isBlind, false, false]);
    mkdirSync(join(top, "123"));
    expect(asked("123/none", "123/NONE")).toBe(isBlind);
    // The folder of the system's devices tells two cases apart, also where the disk does not.
    expect([holds("/dev/fd/none/a", "/dev/fd/none/a/b"), holds("/dev/fd/none/a", "/dev/fd/NONE/a")]).toEqual([true, false]);
    // Nothing above it has a name that could tell, so it is taken for the same.
    expect([holds("/none-1/a", "/NONE-1/a"), holds("/none-1/a", "/NONE-2/a")]).toEqual([true, false]);
  });
});
