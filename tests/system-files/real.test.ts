// Files and folders on the disk: what is read, what is written and with which mode, and what the removal takes for real, in
// folders this file made itself.
import "../preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fixedName, type OwningFolder } from "../../payload/ts/core/ids.ts";
import { makeDocumentFolder, makeFolder, readBytes, readText, removeOwned, replaceFile } from "../../payload/ts/system/files.ts";
import { homeStore, SANDBOX_RUN, sandboxMark, sandboxStart, stateFolder, worktreesFolder } from "../../payload/ts/system/owned.ts";
import { holds, holdsGit, repositoryOver, resolved } from "../../payload/ts/system/paths.ts";
import { modeOf } from "../support/mode-of.ts";
import { valueOf } from "../support/value-of.ts";

const TMP = realpathSync(mkdtempSync(join(tmpdir(), "real-")));
const fresh = (): string => mkdtempSync(join(TMP, "a-"));

// The modes are held with a default that gives everyone everything.
let mask = 0;
beforeAll(() => { mask = process.umask(0); });
afterAll(() => { process.umask(mask); });

describe("REAL", () => {
  // ---- reading

  test("a file that is not there, one that holds nothing and one that cannot be read are three answers", async () => {
    const folder = fresh();
    writeFileSync(join(folder, "empty"), "");
    writeFileSync(join(folder, "shut"), "x", { mode: 0 });
    expect(await readText(join(folder, "none"))).toEqual({ ok: true, value: null });
    expect(await readText(join(folder, "none/below"))).toEqual({ ok: true, value: null });
    expect(await readText(join(folder, "empty"))).toEqual({ ok: true, value: "" });
    for (const [name, code] of [["shut", "EACCES"], ["", "EISDIR"], ["empty/below", "ENOTDIR"]] as const) {
      const path = join(folder, name);
      expect(await readText(path)).toEqual({ ok: false, error: { path, code } });
      expect(await readBytes(path)).toEqual({ ok: false, error: { path, code } });
    }
  });

  test("text comes back as it was written, and bytes that are no text come back as bytes alone", async () => {
    const path = join(fresh(), "file");
    for (const text of ["\ufeffa\r\nb\n\n", "é 😀\0\n", "no end"]) {
      writeFileSync(path, text);
      expect(await readText(path)).toEqual({ ok: true, value: text });
    }
    const bytes = Uint8Array.from([0x61, 0xff, 0x0a]);
    writeFileSync(path, bytes);
    expect(await readText(path)).toEqual({ ok: false, error: { path, code: "not-text" } });
    expect([...(valueOf(await readBytes(path)) ?? [])]).toEqual([...bytes]);
  });

  // ---- writing

  test("a new file is its owner's alone, and one that is replaced keeps its mode", async () => {
    const folder = fresh();
    expect(await replaceFile(join(folder, "new"), "a")).toEqual({ ok: true, value: "written" });
    expect(await replaceFile(join(folder, "bytes"), Uint8Array.from([0xff]))).toEqual({ ok: true, value: "written" });
    writeFileSync(join(folder, "old"), "old", { mode: 0o664 });
    expect(await replaceFile(join(folder, "old"), "b")).toEqual({ ok: true, value: "written" });
    expect(["new", "bytes", "old"].map((name) => modeOf(join(folder, name)))).toEqual(["600", "600", "664"]);
    expect([readFileSync(join(folder, "new"), "utf8"), readFileSync(join(folder, "old"), "utf8"), readdirSync(folder).sort()]).toEqual(["a", "b", ["bytes", "new", "old"]]);
  });

  test("a link stays a link, and the file it points at is the one replaced", async () => {
    const folder = fresh();
    mkdirSync(join(folder, "kept"));
    writeFileSync(join(folder, "kept/file"), "old", { mode: 0o640 });
    symlinkSync("kept/file", join(folder, "link"));
    expect(await replaceFile(join(folder, "link"), "new")).toEqual({ ok: true, value: "written" });
    expect([lstatSync(join(folder, "link")).isSymbolicLink(), readFileSync(join(folder, "kept/file"), "utf8"), modeOf(join(folder, "kept/file"))]).toEqual([true, "new", "640"]);
    expect(readdirSync(join(folder, "kept"))).toEqual(["file"]);
  });

  test("what is not written leaves the old file and no other", async () => {
    const folder = fresh();
    mkdirSync(join(folder, "a folder"));
    writeFileSync(join(folder, "read-only"), "old", { mode: 0o444 });
    symlinkSync("none", join(folder, "to-nothing"));
    mkdirSync(join(folder, "shut"));
    writeFileSync(join(folder, "shut/file"), "old");
    chmodSync(join(folder, "shut"), 0o500);
    const before = readdirSync(folder).sort();
    for (const [name, code] of [["a folder", "not-a-file"], ["read-only", "EACCES"], ["to-nothing", "ENOENT"], ["shut/file", "EACCES"], ["shut/new", "EACCES"], ["none/new", "ENOENT"]] as const) {
      const path = join(folder, name);
      expect({ name, said: await replaceFile(path, "new") }).toEqual({ name, said: { ok: false, error: { path, code } } });
    }
    expect([readdirSync(folder).sort(), readdirSync(join(folder, "shut")), readFileSync(join(folder, "read-only"), "utf8"), readFileSync(join(folder, "shut/file"), "utf8")]).toEqual([before, ["file"], "old", "old"]);
    chmodSync(join(folder, "shut"), 0o700);
  });

  test("where the new file cannot be put in place, the old one stands and nothing is left beside it", async () => {
    const path = join(fresh(), "file");
    writeFileSync(path, "old");
    // A file that may be written and not taken away: the new one is made beside it, and the system stops there.
    expect(spawnSync("/bin/chmod", ["+a", "everyone deny delete", path]).status).toBe(0);
    expect(await replaceFile(path, "new")).toEqual({ ok: false, error: { path, code: "EACCES" } });
    expect([readdirSync(dirname(path)), readFileSync(path, "utf8")]).toEqual([["file"], "old"]);
    expect(spawnSync("/bin/chmod", ["-N", path]).status).toBe(0);
  });

  test("a reader at any moment meets a whole file", async () => {
    const path = join(fresh(), "file");
    const texts = ["a", "b"].map((letter) => letter.repeat(200_000));
    valueOf(await replaceFile(path, texts[0] ?? ""));
    const met = new Set<string>();
    let writing = true;
    const reads = (async (): Promise<void> => { while (writing) met.add(valueOf(await readText(path)) ?? "none"); })();
    for (let i = 0; i < 60; i++) valueOf(await replaceFile(path, texts[i % 2] ?? ""));
    writing = false;
    await reads;
    expect([...met].filter((one) => !texts.includes(one)).map((one) => one.length)).toEqual([]);
    expect(met.size).toBeGreaterThan(0);
  });

  test("a folder is made with those above it, each its owner's alone, and one that is there keeps its mode", async () => {
    const project = fresh();
    const owner = valueOf(stateFolder(project));
    const made = await makeFolder({ owner, names: [fixedName("deep"), fixedName("run-1")] });
    expect(made).toEqual({ ok: true, value: join(project, ".bionic/state/deep/run-1") });
    expect([".bionic", ".bionic/state", ".bionic/state/deep", ".bionic/state/deep/run-1"].map((name) => modeOf(join(project, name)))).toEqual(["700", "700", "700", "700"]);
    chmodSync(owner.path, 0o755);
    expect(await makeFolder({ owner, names: [] })).toEqual({ ok: true, value: owner.path });
    expect(modeOf(owner.path)).toBe("755");
  });
  test("no folder is made behind a link, or where a file stands", async () => {
    const project = fresh();
    const owner = valueOf(stateFolder(project));
    valueOf(await makeFolder({ owner, names: [] }));
    mkdirSync(join(project, "outside"));
    symlinkSync(join(project, "outside"), join(owner.path, "link"));
    writeFileSync(join(owner.path, "file"), "");
    expect(await makeFolder({ owner, names: [fixedName("link"), fixedName("new")] })).toMatchObject({ ok: false, error: { why: "link" } });
    expect(readdirSync(join(project, "outside"))).toEqual([]);
    expect(await makeFolder({ owner, names: [fixedName("file")] })).toMatchObject({ ok: false, error: { code: "EEXIST" } });
  });
  test("where no folder may be made, or the place cannot be seen, it says so", async () => {
    const project = fresh();
    const owner = valueOf(stateFolder(project));
    const at = { owner, names: [fixedName("new")] };
    mkdirSync(owner.path, { recursive: true });
    chmodSync(owner.path, 0o500);
    expect(await makeFolder(at)).toEqual({ ok: false, error: { path: join(owner.path, "new"), code: "EACCES" } });
    chmodSync(owner.path, 0);
    expect(await makeFolder(at)).toMatchObject({ ok: false, error: { why: "unread", code: "EACCES" } });
    chmodSync(owner.path, 0o700);
    expect(await makeFolder(at)).toEqual({ ok: true, value: join(owner.path, "new") });
  });

  // ---- a folder of documents

  test("a folder of documents is made in the project with those above it, each its owner's alone, and one that is there keeps its mode", async () => {
    const project = fresh();
    const at = join(project, ".bionic/docs/record/handoffs");
    expect(await makeDocumentFolder(at, project)).toEqual({ ok: true, value: at });
    expect([".bionic", ".bionic/docs", ".bionic/docs/record", ".bionic/docs/record/handoffs"].map((name) => modeOf(join(project, name)))).toEqual(["700", "700", "700", "700"]);
    chmodSync(at, 0o755);
    expect(await makeDocumentFolder(at, project)).toEqual({ ok: true, value: at });
    expect(modeOf(at)).toBe("755");
  });
  test("it is made where the path leads: behind a link into the project, and never behind one that leads out of it", async () => {
    const [project, elsewhere] = [fresh(), fresh()];
    for (const name of ["notes", ".bionic"]) mkdirSync(join(project, name));
    symlinkSync("../notes", join(project, ".bionic/docs"));
    symlinkSync(elsewhere, join(project, "away"));
    expect(await makeDocumentFolder(join(project, ".bionic/docs/record"), project)).toEqual({ ok: true, value: join(project, "notes/record") });
    for (const path of ["away/record", "../beside/record", "away/../record"]) expect(await makeDocumentFolder(`${project}/${path}`, project)).toMatchObject({ ok: false, error: { code: "not-in-the-project" } });
    expect(readdirSync(elsewhere)).toEqual([]);
  });
  test("none is made in a protected place, in git's own folder, or where a file stands", async () => {
    const project = fresh();
    for (const name of [".git/objects", ".git/refs", "bare.git/objects", "bare.git/refs"]) mkdirSync(join(project, name), { recursive: true });
    for (const name of [".git/HEAD", "bare.git/HEAD"]) writeFileSync(join(project, name), "ref: refs/heads/main\n");
    symlinkSync(".git", join(project, "docs"));
    for (const path of [".git/bionic-3/record", "bare.git/bionic-3/record", "docs/bionic-3", ".git/notes", "sub/.git/bionic-3"]) expect({ path, made: await makeDocumentFolder(join(project, path), project) }).toMatchObject({ path, made: { ok: false, error: { code: "protected-place" } } });
    expect([".git/bionic-3", "bare.git/bionic-3", ".git/notes", "sub"].filter((name) => existsSync(join(project, name)))).toEqual([]);
    writeFileSync(join(project, "file"), "");
    expect(await makeDocumentFolder(join(project, "file"), project)).toEqual({ ok: false, error: { path: join(project, "file"), code: "EEXIST" } });
  });

  // ---- the removal

  const filled = (owner: OwningFolder, outside: string): void => {
    mkdirSync(join(owner.path, "deep/run-1"), { recursive: true });
    for (const name of ["note.md", "deep/note.md", "deep/run-1/note.md"]) writeFileSync(join(owner.path, name), "x");
    chmodSync(join(owner.path, "note.md"), 0o400);
    symlinkSync(outside, join(owner.path, "deep/out"));
  };
  test("a name goes with all it holds, then the folder itself, and what a link in it points at stays", async () => {
    const world = fresh();
    for (const name of ["project", "claude", "outside", `${SANDBOX_RUN}a`]) mkdirSync(join(world, name));
    for (const path of [join(world, "claude/.claude.json"), join(world, "outside/kept"), sandboxMark(join(world, `${SANDBOX_RUN}a`))]) writeFileSync(path, "x");
    for (const made of [stateFolder(join(world, "project")), worktreesFolder(join(world, "project")), homeStore(join(world, "claude")), sandboxStart(join(world, `${SANDBOX_RUN}a`))]) {
      const owner: OwningFolder = valueOf<OwningFolder>(made);
      filled(owner, join(world, "outside"));
      expect(await removeOwned({ owner, names: [fixedName("deep")] })).toEqual({ ok: true, value: "removed" });
      expect(readdirSync(owner.path)).toEqual(["note.md"]);
      expect(await removeOwned({ owner, names: [fixedName("deep")] })).toEqual({ ok: true, value: "was-absent" });
      expect(await removeOwned({ owner, names: [fixedName("note.md")] })).toEqual({ ok: true, value: "removed" });
      expect(readdirSync(owner.path)).toEqual([]);
      expect(await removeOwned({ owner, names: [] })).toEqual({ ok: true, value: "removed" });
      expect(existsSync(owner.path)).toBe(false);
    }
    expect([readdirSync(world).sort(), readdirSync(join(world, "project")), readdirSync(join(world, "claude")), readdirSync(join(world, "outside"))]).toEqual([
      [`${SANDBOX_RUN}a`, `${SANDBOX_RUN}a.mark`, "claude", "outside", "project"], [".bionic"], [".claude.json"], ["kept"],
    ]);
  });
  test("where the system stops the removal it says so, and why", async () => {
    const project = fresh();
    const owner = valueOf(stateFolder(project));
    mkdirSync(join(owner.path, "deep/held"), { recursive: true });
    writeFileSync(join(owner.path, "deep/held/file"), "x");
    chmodSync(join(owner.path, "deep/held"), 0o500);
    const said = await removeOwned({ owner, names: [fixedName("deep")] });
    expect(said).toMatchObject({ ok: false, error: { path: join(owner.path, "deep"), why: "failed" } });
    expect(said.ok ? "" : said.error.code).toMatch(/^E[A-Z]+$/);
    expect(readdirSync(join(owner.path, "deep/held"))).toEqual(["file"]);
    chmodSync(join(owner.path, "deep/held"), 0o700);
  });

  // ---- where a path leads

  test("a path that is not there leads behind the deepest folder that is, and one that cannot be followed is an error", () => {
    const folder = fresh();
    mkdirSync(join(folder, "real"));
    symlinkSync("real", join(folder, "link"));
    symlinkSync("loop", join(folder, "loop"));
    expect(resolved(join(folder, "link/none/below"))).toEqual({ ok: true, value: join(folder, "real/none/below") });
    expect(resolved(join(folder, "link"))).toEqual({ ok: true, value: join(folder, "real") });
    expect(resolved(join(folder, "loop/x"))).toEqual({ ok: false, error: { path: join(folder, "loop/x"), code: "ELOOP" } });
  });
  test("a folder holds what lies in it, under any name the disk takes for its own, and not what begins as it does", () => {
    const folder = fresh();
    mkdirSync(join(folder, "one/two"), { recursive: true });
    mkdirSync(join(folder, "one-more"));
    const asked = (a: string, b: string): boolean => holds(join(folder, a), join(folder, b));
    expect([asked("one", "one"), asked("one", "one/two"), asked("one", "one/none/x"), asked("one", "one-more"), asked("one/two", "one"), asked("none", "one"), holds("/", folder)]).toEqual([true, true, true, false, false, false, true]);
    const ignoresCase = existsSync(join(folder, "ONE"));
    expect(asked("ONE", "one/two")).toBe(ignoresCase);
    renameSync(join(folder, "one"), join(folder, "three"));
    expect(asked("one", "three/two")).toBe(false);
  });
  test("git is in a folder by a `.git` of any kind, or by the three things it keeps, and the nearest such folder above is the one named", () => {
    const folder = fresh();
    for (const name of ["tree/.git", "tree/deep/in", "own/objects", "own/refs", "own/in", "part/HEAD", "part/refs", "shut"]) mkdirSync(join(folder, name), { recursive: true });
    for (const name of ["tree/deep/.git", "own/HEAD"]) writeFileSync(join(folder, name), "");
    const asked = (name: string): boolean => valueOf(holdsGit(join(folder, name)));
    expect(["tree", "tree/deep", "own", "part", "tree/deep/in", "none"].map(asked)).toEqual([true, true, true, false, false, false]);
    const over = (name: string, top?: string): string | null => valueOf(repositoryOver(join(folder, name), top));
    expect([over("tree/deep/in"), over("own/in"), over("own"), over("part"), over("own/in", join(folder, "own/in"))]).toEqual([join(folder, "tree/deep"), join(folder, "own"), join(folder, "own"), null, null]);
    chmodSync(join(folder, "shut"), 0);
    expect(repositoryOver(join(folder, "shut"))).toEqual({ ok: false, error: { path: join(folder, "shut/.git"), code: "EACCES" } });
    chmodSync(join(folder, "shut"), 0o700);
  });
});
