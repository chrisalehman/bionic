// The principal's own files: how each is found, and that one is written only inside the home that is handed in, only over what was read,
// and with everything a person set about it kept. Every home here is a folder this file made itself.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, lstatSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { foldersIn, type Homes, principalsFile, putPrincipalsFile } from "../payload/ts/system/claude-home.ts";
import { makeFoldersAbove } from "../payload/ts/system/files.ts";
import { modeOf } from "./support/mode-of.ts";
import { valueOf } from "./support/value-of.ts";

const TMP = realpathSync(mkdtempSync(join(tmpdir(), "claude-home-")));
/** A home with a folder of Claude Code's in it, and a folder beside it that is nobody's home. */
function homes(): Homes & { readonly beside: string } {
  const top = mkdtempSync(join(TMP, "a-"));
  const [home, beside] = [join(top, "home"), join(top, "beside")];
  for (const folder of [join(home, ".claude"), beside]) mkdirSync(folder, { recursive: true });
  return { home, claudeHome: join(home, ".claude"), beside };
}

describe("a file of the principal's is read", () => {
  test("as its text, with whether it may be written", async () => {
    const { home } = homes();
    writeFileSync(join(home, "a"), "one\n");
    writeFileSync(join(home, "shut"), "two\n", { mode: 0o400 });
    writeFileSync(join(home, "empty"), "");
    symlinkSync("a", join(home, "link"));
    expect(await Promise.all(["a", "shut", "empty", "link", "none", "none/below"].map((name) => principalsFile(join(home, name))))).toEqual([
      { is: "text", text: "one\n", writable: true }, { is: "text", text: "two\n", writable: false }, { is: "text", text: "", writable: true }, { is: "text", text: "one\n", writable: true },
      { is: "absent" }, { is: "absent" },
    ]);
  });

  test("and what is no text is told by what it is", async () => {
    const { home } = homes();
    writeFileSync(join(home, "nul"), "a\0b");
    writeFileSync(join(home, "bytes"), new Uint8Array([0x61, 0xff, 0x62]));
    writeFileSync(join(home, "locked"), "x", { mode: 0 });
    mkdirSync(join(home, "folder"));
    symlinkSync("nowhere", join(home, "to-nothing"));
    symlinkSync("folder", join(home, "to-a-folder"));
    symlinkSync("circle", join(home, "circle"));
    const told = [
      ["nul", "not-text"], ["bytes", "not-text"], ["locked", "no-permission"], ["folder", "folder"], ["to-nothing", "link-to-nothing"], ["to-a-folder", "link-to-a-folder"], ["circle", "link-to-nothing"],
      ["nul/below", "no-regular-file"],
    ] as const;
    for (const [name, why] of told) expect([name, await principalsFile(join(home, name))]).toEqual([name, { is: "no-text", why }]);
  });
});

describe("a file of the principal's is written", () => {
  test("whole, over what was read, and keeps its mode and the link that leads to it", async () => {
    const { home, claudeHome } = homes();
    writeFileSync(join(home, "real"), "old\n", { mode: 0o644 });
    chmodSync(join(home, "real"), 0o644);
    symlinkSync("real", join(home, "named"));
    expect(valueOf(await putPrincipalsFile({ home, claudeHome }, join(home, "named"), { was: "old\n", becomes: "new\n" }))).toBe("written");
    expect([readFileSync(join(home, "real"), "utf8"), modeOf(join(home, "real")), lstatSync(join(home, "named")).isSymbolicLink()]).toEqual(["new\n", "644", true]);
  });

  test("where none is, with the folders above it, for its owner alone", async () => {
    const { home, claudeHome } = homes();
    const path = join(home, ".config/a/settings.json");
    expect(valueOf(await putPrincipalsFile({ home, claudeHome }, path, { was: null, becomes: "{}\n" }))).toBe("written");
    expect([readFileSync(path, "utf8"), modeOf(path), readdirSync(join(home, ".config/a"))]).toEqual(["{}\n", "600", ["settings.json"]]);
  });

  test("never where it is no longer what was read, be it changed, made or gone", async () => {
    const { home, claudeHome } = homes();
    const path = join(home, "a");
    writeFileSync(path, "mine\n");
    for (const was of ["other\n", null]) expect(await putPrincipalsFile({ home, claudeHome }, path, { was, becomes: "x" })).toEqual({ ok: false, error: { path, why: "changed" } });
    expect(readFileSync(path, "utf8")).toBe("mine\n");
    const gone = join(home, "gone");
    expect(await putPrincipalsFile({ home, claudeHome }, gone, { was: "it was there\n", becomes: "x" })).toEqual({ ok: false, error: { path: gone, why: "changed" } });
    expect(existsSync(gone)).toBe(false);
  });
  test("never over what is no text, though no text was read of it", async () => {
    const { home, claudeHome } = homes();
    const path = join(home, "picture");
    writeFileSync(path, new Uint8Array([0x61, 0xff]));
    mkdirSync(join(home, "folder"));
    for (const one of [path, join(home, "folder")]) expect(await putPrincipalsFile({ home, claudeHome }, one, { was: null, becomes: "x" })).toEqual({ ok: false, error: { path: one, why: "changed" } });
    expect([...readFileSync(path)]).toEqual([0x61, 0xff]);
  });

  test("never where its owner may not write it, and the system's own word for it is given", async () => {
    const { home, claudeHome } = homes();
    const path = join(home, "shut");
    writeFileSync(path, "mine\n", { mode: 0o400 });
    expect(await putPrincipalsFile({ home, claudeHome }, path, { was: "mine\n", becomes: "x" })).toEqual({ ok: false, error: { path, why: "unwritten", code: "EACCES" } });
    expect(readFileSync(path, "utf8")).toBe("mine\n");
  });
});

describe("no file outside the home that was handed in is written", () => {
  test("by its path, by a way up, or by a link on the way or at the end, and nothing is made there", async () => {
    const { home, claudeHome, beside } = homes();
    writeFileSync(join(beside, "theirs"), "theirs\n");
    symlinkSync(beside, join(home, "way-out"));
    symlinkSync(join(beside, "theirs"), join(home, "file-out"));
    symlinkSync(join(beside, "not-there"), join(home, "nothing-out"));
    const paths: readonly (readonly [string, string | null])[] = [
      [join(beside, "theirs"), "theirs\n"], [join(beside, "new"), null], [join(beside, "new/folder/file"), null], [`${home}/../beside/theirs`, "theirs\n"], [`${home}-more/file`, null],
      [join(home, "way-out/theirs"), "theirs\n"], [join(home, "way-out/new"), null], [join(home, "file-out"), "theirs\n"], [join(home, "nothing-out"), null], ["/", null], ["theirs", null],
    ];
    for (const [path, was] of paths) expect([path, await putPrincipalsFile({ home, claudeHome }, path, { was, becomes: "x" })]).toEqual([path, { ok: false, error: { path, why: "outside" } }]);
    expect([readdirSync(beside), readFileSync(join(beside, "theirs"), "utf8"), existsSync(`${home}-more`)]).toEqual([["theirs"], "theirs\n", false]);
  });

  test("a folder of Claude Code's that lies elsewhere is a home of its own, and what lies beside it is not", async () => {
    const { home, beside } = homes();
    const claudeHome = join(beside, "claude");
    expect(await putPrincipalsFile({ home, claudeHome }, join(claudeHome, "settings.json"), { was: null, becomes: "{}\n" })).toEqual({ ok: true, value: "written" });
    expect(await putPrincipalsFile({ home, claudeHome }, join(beside, "settings.json"), { was: null, becomes: "{}\n" })).toEqual({ ok: false, error: { path: join(beside, "settings.json"), why: "outside" } });
    expect(readdirSync(beside)).toEqual(["claude"]);
  });

  test("a home that is the top of the disk, or is no whole path, holds nothing", async () => {
    const { beside } = homes();
    for (const home of ["/", "", "home"]) {
      const path = join(beside, "new");
      expect([home, await putPrincipalsFile({ home, claudeHome: home }, path, { was: null, becomes: "x" })]).toEqual([home, { ok: false, error: { path, why: "outside" } }]);
    }
    expect(readdirSync(beside)).toEqual([]);
  });
});

test("the folders above a file are made in its home alone, and nowhere a link leads out of it", async () => {
  const { home, beside } = homes();
  symlinkSync(beside, join(home, "way-out"));
  expect(await makeFoldersAbove(join(home, "a/b/file"), home)).toEqual({ ok: true, value: realpathSync(join(home, "a/b")) });
  for (const path of [join(beside, "new/file"), join(home, "way-out/new/file"), `${home}/../beside/new/file`]) expect([path, await makeFoldersAbove(path, home)]).toEqual([path, { ok: false, error: { path, code: "not-in-the-home" } }]);
  expect(readdirSync(beside)).toEqual([]);
});

test("the folders in a folder are given by name, the one that was changed last first, and a file or a link is none", async () => {
  const { home } = homes();
  for (const [name, at] of [["old", 100], ["new", 300], ["middle", 200]] as const) {
    mkdirSync(join(home, "all", name), { recursive: true });
    utimesSync(join(home, "all", name), at, at);
  }
  writeFileSync(join(home, "all/file"), "");
  symlinkSync("old", join(home, "all/link"));
  expect([await foldersIn(join(home, "all")), await foldersIn(join(home, "none"))]).toEqual([{ ok: true, value: ["new", "middle", "old"] }, { ok: true, value: [] }]);
  chmodSync(join(home, "all"), 0);
  expect(await foldersIn(join(home, "all"))).toEqual({ ok: false, error: { path: join(home, "all"), code: "EACCES" } });
  chmodSync(join(home, "all"), 0o700);
});
