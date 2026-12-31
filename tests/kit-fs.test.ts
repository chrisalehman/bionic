// The kit's files and folders. REFUSES hands the removal a recorder in place of the system's removal, so nothing it asks can
// remove anything; REMOVES removes for real, in folders it made itself, and is held to what the shell's own rm does there.
import "./preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { chmodSync, mkdirSync, mkdtempSync, realpathSync, rmSync, symlinkSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { join } from "node:path";
import { CRASH } from "../payload/ts/kit/codes.ts";
import { removeFile, removeTree } from "../payload/ts/kit/fs.ts";
import { thisShell } from "../payload/ts/kit/out.ts";
import { enter } from "../payload/ts/main.ts";
import type { Shell, Voice } from "../payload/ts/shapes.ts";

const TMP = realpathSync(mkdtempSync(join(tmpdir(), "kit-fs-")));
afterAll(() => {
  spawnSync("/bin/chmod", ["-R", "u+rwx", TMP]);
  rmSync(TMP, { recursive: true, force: true });
});

/** A state that stands in `folder`, with `home` for its home. */
function shell(folder: string, home: string): Shell & Voice {
  const st = thisShell();
  return { ...st, PWD: folder, env: { ...st.env, HOME: home, PWD: folder }, out: () => {}, err: () => {} };
}

describe("REFUSES", () => {
  // top/ holds the home, homes/person; the owner, own; and other/ and own-2/ beside it.
  const top = join(TMP, "refuses");
  for (const folder of ["homes/person/in", "own/sub/deep", "own/sub/x", "own/two words", "other/in", "own-2"]) mkdirSync(join(top, folder), { recursive: true });
  for (const [name, to] of [
    ["own/out", "../other"], ["own/out-in", "../other/in"], ["own/deep", "sub/deep"], ["own/nowhere", "../gone"], ["own/loop", "loop"],
    ["to-own", "own"], ["to-homes", "homes"], ["to-root", "/"], ["to-home", "homes/person"],
  ] as const) symlinkSync(to, join(top, name));
  const own = join(top, "own");
  const home = join(top, "homes/person");

  let taken: string[] = [];
  const record = (path: string): void => { taken.push(path); };
  /** What the removal says, and what reached the recorder. */
  function asked(owner: string, paths: readonly string[], st: Shell = shell(own, home)): { readonly said: string; readonly taken: readonly string[] } {
    taken = [];
    try {
      return { said: String(removeTree(st, owner, paths, record)), taken };
    } catch (error) {
      return { said: error instanceof Error ? error.message : String(error), taken };
    }
  }

  const FIXED = "is empty, the root, `.` or `..`";
  const HOLDS = "is the home or holds it";
  const AWAY = "is not in its owner";
  const refusedPaths: readonly (readonly [string, string, string])[] = [
    ["an empty path", "", FIXED],
    ["the root", "/", FIXED],
    ["the root written twice", "//", FIXED],
    ["the current folder", ".", FIXED],
    ["the current folder with a slash", "./", FIXED],
    ["the parent", "..", FIXED],
    ["a path ending in .", `${own}/sub/.`, FIXED],
    ["a path ending in ..", `${own}/sub/..`, FIXED],
    ["a path ending in .. and slashes", `${own}/sub/..//`, FIXED],
    ["a path ending in ./", "sub/./", FIXED],
    ["the root's parent", "/..", FIXED],
    ["the home", home, HOLDS],
    ["the home with a slash", `${home}/`, HOLDS],
    ["the home through a link", `${top}/to-homes/person`, HOLDS],
    ["the home in other letters, which this disk takes for the same", `${top}/homes/PERSON`, HOLDS],
    ["the home from the folder beside it", "../homes/person", HOLDS],
    ["the folder that holds the home", join(top, "homes"), HOLDS],
    ["a folder far above the home", TMP, HOLDS],
    ["the account's home, whatever $HOME says", userInfo().homedir, HOLDS],
    ["the folder that holds the account's home", "/Users", HOLDS],
    ["a path beside the owner", join(top, "other"), AWAY],
    ["a path beside the owner, by ..", "../other/in", AWAY],
    ["a path whose name begins as the owner's does", join(top, "own-2/x"), AWAY],
    ["a path through a link that leads out", `${own}/out/in`, AWAY],
    ["a path through a link that leads out and is not there", `${own}/out/none/x`, AWAY],
    ["a path through a link and back by ..", `${own}/out-in/../x`, AWAY],
    ["the owner itself", own, AWAY],
    ["a folder above the owner that is not there", `${top}/none/x`, AWAY],
    ["the system's own folder", "/usr/bin", AWAY],
  ];
  for (const [name, path, why] of refusedPaths) {
    test(`${name} is refused, and a good path beside it stays`, () => {
      for (const paths of [[path], ["sub", path], [path, "sub"]]) {
        const { said, taken } = asked(own, paths);
        expect({ said: said.includes(why), names: said.includes(`'${path}'`) && said.includes(`'${own}'`), taken }).toEqual({ said: true, names: true, taken: [] });
      }
    });
  }

  const refusedOwners: readonly (readonly [string, string, string])[] = [
    ["empty", "", "sub"],
    ["the root", "/", "/none"],
    ["the root by a link", join(top, "to-root"), "/none"],
    ["the home", home, join(home, "in")],
    ["the home by a link", join(top, "to-home"), join(home, "in")],
    ["the home in other letters", join(top, "homes/PERSON"), join(home, "in")],
    ["the folder that holds the home", top, join(top, "other")],
    ["a folder that holds the home, by ..", "..", "../other"],
    ["the folder that holds the account's home", "/Users", "/Users/none"],
    ["the account's home", userInfo().homedir, join(userInfo().homedir, "none")],
  ];
  for (const [name, owner, path] of refusedOwners) {
    test(`an owner that is ${name} is refused`, () => {
      const { said, taken } = asked(owner, [path]);
      expect({ said: said.includes("its owner is no folder a removal may work in"), names: said.includes(`'${path}'`) && said.includes(`'${owner}'`), taken }).toEqual({ said: true, names: true, taken: [] });
    });
  }

  test("a home that is not set, not there or empty takes nothing from the refusal", () => {
    expect(asked(own, ["sub"], shell(own, "")).taken).toEqual([join(own, "sub")]);
    const away = asked(own, [join(top, "gone")], shell(own, join(top, "gone/person")));
    expect({ said: away.said.includes(HOLDS), taken: away.taken }).toEqual({ said: true, taken: [] });
  });

  const handed: readonly (readonly [string, string, string, readonly string[]])[] = [
    ["a folder in the owner", own, `${own}/sub`, ["sub"]],
    ["a folder deep in the owner", own, `${own}/sub/deep`, ["sub/deep"]],
    ["a path from the current folder", own, "two words", ["two words"]],
    ["an owner from the current folder", ".", "sub", ["sub"]],
    ["an owner by a link", join(top, "to-own"), `${own}/sub`, ["sub"]],
    ["a path by a link to its owner", own, `${top}/to-own/sub`, ["sub"]],
    ["a folder named with a slash", own, "sub/", ["sub"]],
    ["a link that points out of the owner, and never what it points at", own, `${own}/out`, ["out"]],
    ["that link named with a slash", own, `${own}/out/`, ["out"]],
    ["a link to nothing", own, "nowhere", ["nowhere"]],
    ["a path by a link and .., as the system reads it", own, "deep/../x", ["sub/x"]],
    ["nothing, for a name that is not there", own, "none", []],
    ["nothing, where the folder it sits in is not there", own, "none/x", []],
    ["nothing, where .. leads back from a folder that is not there", own, "none/../sub", []],
    ["nothing, where the folder it sits in cannot be found", own, "loop/x", []],
  ];
  for (const [name, owner, path, reached] of handed) {
    test(`the removal is handed ${name}`, () => {
      expect(asked(owner, [path])).toEqual({ said: "0", taken: reached.map((one) => join(own, one)) });
    });
  }

  test("a removal of nothing is no failure, and one that fails gives 1 and goes on to the next", () => {
    expect(asked(own, [])).toEqual({ said: "0", taken: [] });
    const tried: string[] = [];
    const record = (path: string): void => { tried.push(path); throw new Error("held"); };
    expect(removeTree(shell(own, home), own, ["sub", "out"], record)).toBe(1);
    expect(tried).toEqual([join(own, "sub"), join(own, "out")]);
  });

  test("a refusal ends the program as a fault does, with one line that names the path and the owner", async () => {
    let err = "";
    const st: Shell & Voice = { ...shell(own, home), err: (text) => { err += text; } };
    taken = [];
    const rc = await enter(new Map([["a", (st: Shell) => { removeTree(st, own, ["/"], record); }]]), ["a", "a", "3.2", "7"], st);
    expect({ rc, taken, first: err.split("\n")[0] }).toEqual({ rc: CRASH, taken: [], first: `bionic: a removal was refused: '/' ${FIXED}; its owner is '${own}'` });
  });
});

describe("REMOVES", () => {
  const LAY = `mkdir -p tree/a tree/b/c many/1 many/2 "two words" shut/in half/a half/b half/c
echo x > tree/a/f; echo x > tree/b/c/f; echo x > file; echo x > read-only; chmod 400 read-only; echo x > half/a/f; echo x > half/b/f; echo x > half/c/f
ln -s tree to-tree; ln -s file to-file; ln -s none to-none; ln -s ../tree/a many/1/out; ln -s loop loop
chmod 500 half/b; chmod 000 shut`;
  /** Two folders with the same things in them: one for the shell's rm, one for the kit. */
  function twins(): readonly [string, string] {
    const two = ["shell", "kit"].map((name) => {
      const folder = join(realpathSync(mkdtempSync(join(TMP, "twin-"))), name);
      mkdirSync(folder);
      expect(spawnSync("/bin/sh", ["-c", LAY], { cwd: folder }).status).toBe(0);
      return folder;
    });
    return [two[0] ?? "", two[1] ?? ""];
  }
  function left(folder: string): readonly string[] {
    chmodSync(join(folder, "shut"), 0o700);
    return spawnSync("/usr/bin/find", ["."], { cwd: folder, encoding: "utf8" }).stdout.split("\n").sort();
  }
  function same(option: "-rf" | "-f", paths: readonly string[], kit: (st: Shell) => number): void {
    const [a, b] = twins();
    const before = left(a);
    chmodSync(join(a, "shut"), 0o000);
    const rc = spawnSync("/bin/rm", [option, ...paths], { cwd: a }).status;
    expect({ rc: kit(shell(b, TMP + "/home")), left: left(b) }).toEqual({ rc: rc ?? -1, left: left(a) });
    if (paths.includes("tree") && option === "-rf") expect(left(b).length).toBeLessThan(before.length);
  }

  for (const paths of [["tree"], ["to-tree"], ["to-none", "file"], ["none"], ["none/x"], ["file/x"], ["loop/x"], ["many", "none", "two words"], ["read-only"], ["file/"], ["half"], ["half", "tree"], ["shut/in"], ["shut", "tree"], []]) {
    test(`removeTree leaves what \`rm -rf ${paths.join(" ")}\` leaves, and gives its status`, () => {
      same("-rf", paths, (st) => removeTree(st, ".", paths));
    });
  }
  for (const paths of [["file"], ["read-only"], ["to-file"], ["to-tree"], ["to-none"], ["tree"], ["tree", "file"], ["tree/"], ["to-tree/"], ["file/"], ["file/x"], ["none"], ["none/x"], [""], ["."], ["shut/in"], ["half/b/f", "half/a/f"], []]) {
    test(`removeFile leaves what \`rm -f ${paths.map((one) => one || "''").join(" ")}\` leaves, and gives its status`, () => {
      same("-f", paths, (st) => removeFile(st, ...paths));
    });
  }
});
