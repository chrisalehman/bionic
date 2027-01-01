// The kit's files, locks and clock. Each is held to what the shell and its programs do with the same question in a folder of
// the same things. REFUSES hands the removal a recorder in place of the system's removal, so nothing it asks can remove
// anything; REMOVES removes for real, in folders it made itself. LOCKS puts a shell with bionic's own functions on one side
// of a lock and the kit's acts on the other.
import "./preload.ts";
import { afterAll, afterEach, describe, expect, mock, setDefaultTimeout, setSystemTime, spyOn, test } from "bun:test";
import { spawnSync } from "node:child_process";
import * as fs from "node:fs";
import { chmodSync, mkdirSync, mkdtempSync, realpathSync, rmSync, symlinkSync, utimesSync, writeFileSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { join } from "node:path";
import { localText, now, pinnedNow, utcText, zoneOffset } from "../payload/ts/kit/clock.ts";
import { atLeast, CRASH, status, withOptions } from "../payload/ts/kit/codes.ts";
import {
  appendText, basename, cd, cdPwd, copy, dirname, eachLine, exists, expandWords, fileFacts, firstLine, globUnder, hasContent, isDir, isFile, isLink, isNewer, isOlder,
  isReadable, isRunnable, isWritable, link, list, makeFolders, moveInto, newerThan, ownedByMe, physical, readText, removeEmpty, removeFile, removeTree, sameBytes,
  sameFile, setMode, tailLines, tempFile, tempFolder, touch, walk, withMask, writeText, writeWhole,
} from "../payload/ts/kit/fs.ts";
import { createOnly, dropLock, holderAlive, linkInto, makeFolderOnly, olderThan, takeLock } from "../payload/ts/kit/lock.ts";
import { thisShell } from "../payload/ts/kit/out.ts";
import { startOf, unexport } from "../payload/ts/kit/proc.ts";
import { bashLocale, encode, readFields, toolLocale } from "../payload/ts/kit/text.ts";
import { enter } from "../payload/ts/main.ts";
import type { BashVersion, Shell, Voice } from "../payload/ts/shapes.ts";
import { BASHES } from "./real.ts";

setDefaultTimeout(60_000); // most start shells and other programs, which a busy machine makes slow

const TMP = realpathSync(mkdtempSync(join(tmpdir(), "kit-fs-")));
afterAll(() => {
  spawnSync("/bin/chmod", ["-R", "u+rwx", TMP]);
  rmSync(TMP, { recursive: true, force: true });
}, 60_000); // it removes thousands of files, and the limit above does not hold for a hook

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

// ---- the same act by the shell and by the kit

const OLD_BASH = "/bin/bash";
const LANG = "en_US.UTF-8";

/** What a shell prints for a script, its errors dropped; `$0` is `x` and the words follow it. */
function said(bash: string, folder: string, script: string, words: readonly string[] = [], env: Readonly<Record<string, string>> = {}): string {
  return bytesSaid(bash, folder, script, words, env).toString("utf8");
}
function bytesSaid(bash: string, folder: string, script: string, words: readonly string[] = [], env: Readonly<Record<string, string>> = {}): Buffer {
  return spawnSync(bash, ["-c", script, "x", ...words], { cwd: folder, env: { ...process.env, OLDPWD: undefined, LC_ALL: LANG, PWD: folder, ...env }, maxBuffer: 1 << 28 }).stdout;
}
/** A new folder named `it`, with what the script lays in it. */
function laid(script: string): string {
  const folder = join(realpathSync(mkdtempSync(join(TMP, "laid-"))), "it");
  mkdirSync(folder);
  expect(spawnSync(OLD_BASH, ["-ec", script], { cwd: folder }).status).toBe(0);
  return folder;
}
function under(folder: string, bash: BashVersion = { major: 3, minor: 2 }, env: Readonly<Record<string, string>> = {}): Shell & Voice {
  const st = shell(folder, `${TMP}/home`);
  return { ...st, bash, env: { ...st.env, LC_ALL: LANG, ...env } };
}
/** Every path of a folder with its kind, mode, link and content. */
function holding(folder: string): string {
  return said(OLD_BASH, folder, `find . -exec stat -f '%N %HT %Lp %Y' {} + | sort; chmod -R u+rwx . ; find . -type f -exec cksum {} + | sort`);
}
const LAY_TESTS = `echo hi > f; : > empty; mkdir d shut; echo x > d/in; echo x > shut/in; ln -s f lf; ln -s d ld; ln -s none dead; ln f hard
echo x > run; chmod 755 run; echo x > noread; chmod 000 noread; ln -s loop loop; echo x > "é x"; echo x > ro; chmod 444 ro; chmod 000 shut`;

describe("ASKS", () => {
  const PATHS = ["f", "empty", "d", "lf", "ld", "dead", "loop", "none", "", "shut", "shut/in", "noread", "run", "f/", "d/", "ld/", "é x", "ro", "/dev/null", "/usr/bin/true", ".", "..", "hard"];
  const TESTS: readonly (readonly [string, (st: Shell, path: string) => boolean])[] = [
    ["-f", isFile], ["-d", isDir], ["-L", isLink], ["-e", exists], ["-s", hasContent], ["-r", isReadable], ["-w", isWritable], ["-x", isRunnable], ["-O", ownedByMe],
  ];
  test("each file test answers as `[` does", () => {
    const folder = laid(LAY_TESTS);
    for (const { path: bash, version } of BASHES) {
      const theirs = said(bash, folder, `for p; do for o in ${TESTS.map(([option]) => option).join(" ")}; do [ $o "$p" ] && printf 1 || printf 0; done; echo; done`, PATHS);
      const st = under(folder, version);
      const ours = PATHS.map((path) => `${TESTS.map(([, ask]) => (ask(st, path) ? "1" : "0")).join("")}\n`).join("");
      expect(ours).toBe(theirs);
      expect(new Set(theirs.split("\n")).size).toBeGreaterThan(8);
    }
  });

  test("-nt, -ot and -ef go by whole seconds in bash 3.2 and by fractions later, and find's -newer by fractions always", () => {
    const folder = laid("for f in a b c d; do echo x > $f; done; ln -s c lc; ln -s a la; ln -s none dead; ln a hard; mkdir dir; ln -s b before; sleep 0.02");
    for (const [name, time] of [["a", 1700000000.25], ["b", 1700000000.75], ["c", 1700000001.25], ["d", 1700000000.25], ["dir", 1700000000.5]] as const) utimesSync(join(folder, name), time, time);
    const all = ["a", "b", "c", "d", "lc", "la", "dead", "hard", "none", "dir", "", "before"];
    const pairs = all.flatMap((a) => all.map((b) => [a, b] as const));
    for (const { path: bash, version } of BASHES) {
      const st = under(folder, version);
      const theirs = said(bash, folder, `while [ $# -gt 1 ]; do for o in -nt -ot -ef; do [ "$1" $o "$2" ] && printf 1 || printf 0; done; [ -n "$(find "$1" -maxdepth 0 -newer "$2" 2>/dev/null)" ] && echo 1 || echo 0; shift 2; done`, pairs.flat());
      const ours = pairs.map(([a, b]) => `${[isNewer, isOlder, sameFile, newerThan].map((ask) => (ask(st, a, b) ? "1" : "0")).join("")}\n`).join("");
      expect(ours).toBe(theirs);
    }
    expect([isNewer(under(folder), "b", "a"), isNewer(under(folder, { major: 5, minor: 3 }), "b", "a"), newerThan(under(folder), "b", "a")]).toEqual([false, true, true]);
  });

  test("sameBytes answers as `cmp -s` does", () => {
    const folder = laid(`${LAY_TESTS}; echo hi > same; echo hj > other; echo hi2 > longer; : > empty2`);
    const all = ["f", "same", "other", "longer", "empty", "empty2", "none", "noread", "d", "lf", ""];
    const pairs = all.flatMap((a) => all.map((b) => [a, b] as const));
    const theirs = said(OLD_BASH, folder, `while [ $# -gt 1 ]; do cmp -s "$1" "$2"; echo $?; shift 2; done`, pairs.flat());
    expect(pairs.map(([a, b]) => `${sameBytes(under(folder), a, b)}\n`).join("")).toBe(theirs);
  });

  test("fileFacts gives what stat prints, a link followed only when asked", () => {
    const folder = laid(`${LAY_TESTS}; chmod 044 ro; chmod 1777 d`);
    const asked = PATHS.filter((path) => path !== "/dev/null"); // any program of the machine may write there between the two
    for (const follow of [false, true]) {
      const theirs = said(OLD_BASH, folder, `for p; do stat ${follow ? "-L" : ""} -f '%z %m %Fm %B %i %d %u %Lp' "$p" 2>/dev/null || echo none; done`, asked);
      const ours = asked.map((path) => {
        const facts = fileFacts(under(folder), path, { follow });
        return facts === undefined ? "none\n" : `${facts.size} ${facts.mtime} ${facts.mtimeExact} ${facts.birth} ${facts.inode} ${facts.device} ${facts.owner} ${facts.mode}\n`;
      }).join("");
      expect(ours).toBe(theirs);
    }
    expect(fileFacts(under(folder), "lf")?.inode).not.toBe(fileFacts(under(folder), "f")?.inode);
  });
});

describe("READS", () => {
  const long = `${"é".repeat(40000)}\n`; // its two-byte letters fall across the blocks a file is read in, after one odd byte
  const TEXTS: Readonly<Record<string, Uint8Array>> = Object.fromEntries(Object.entries({
    empty: "", newline: "\n", bare: "a", one: "a\n", gap: "a\n\nb\n\n", blanks: " \t two  words \t\nnext\n", open: "a\nb\nlast é", long: `x${long}y\n${long}end`,
    many: Array.from({ length: 30000 }, (_, i) => `line ${i} ${"z".repeat(i % 7)}\n`).join(""), zero: "a\0b\nc\n",
    late: "\nb\n", wide: `a\n${long}`, // its last block begins inside the last line
  }).map(([name, text]) => [name, Buffer.from(text)]));
  const files: Readonly<Record<string, Uint8Array>> = { ...TEXTS, bad: Buffer.from([0x61, 0xff, 0x0a, 0xc3, 0x0a, 0xe2, 0x82]) };
  const folder = join(TMP, "reads");
  mkdirSync(join(folder, "dir"), { recursive: true });
  for (const [name, bytes] of Object.entries(files)) writeFileSync(join(folder, name), bytes);
  const st = under(folder);

  for (const name of Object.keys(files)) {
    test(`${name}: the whole, the first line, each line and the last lines are cat's, head's, awk's and tail's`, () => {
      const same = (ours: string, script: string): void => {
        expect(Buffer.from(encode(ours)).equals(bytesSaid(OLD_BASH, folder, script, [name], { LC_ALL: "C" }))).toBe(true);
      };
      same(readText(st, name) ?? "none", `cat "$1"`);
      same(`${firstLine(st, name)}|`, `head -n 1 "$1" | perl -0777 -pe 's/\\n\\z//'; printf '|'`);
      same([...eachLine(st, name)].map((line) => `${line}\n`).join(""), `perl -ne 'chomp; print "$_\\n"' "$1"`);
      for (const n of [0, 1, 2, 3, 400, 40000]) same(tailLines(st, name, n).map((line) => `${line}\n`).join(""), `tail -n ${n} "$1" | perl -ne 'chomp; print "$_\\n"'`);
    });
  }
  test("a file that is not there, a folder and a closed file give nothing", () => {
    writeFileSync(join(folder, "closed"), "x\n", { mode: 0 });
    for (const path of ["none", "dir", "closed", "", "one/"]) {
      expect({ path, all: readText(st, path), first: firstLine(st, path), each: [...eachLine(st, path)], tail: tailLines(st, path, 3) }).toEqual({ path, all: undefined, first: "", each: [], tail: [] });
    }
    expect(readText(st, "one")).toBe("a\n");
  });
  test("a plain `read -r v` is firstLine cut by readFields", () => {
    for (const name of ["blanks", "one", "bare", "empty", "newline", "none"]) {
      expect(`${readFields(firstLine(st, name), st.IFS, 1)[0]}|`).toBe(said(OLD_BASH, folder, `v=; { read -r v < "$1"; } 2>/dev/null; printf '%s|' "$v"`, [name]));
    }
  });
});

describe("WRITES", () => {
  const LAY = `mkdir d d/full shut full; echo a > a; echo bb > b; chmod 640 a; chmod 600 b; echo x > d/full/x; ln -s d ld; ln -s a la; ln -s none dead; ln -s gone/x deeper
echo ro > ro; chmod 444 ro; echo no > noread; chmod 000 noread; echo r > run; chmod 777 run; ln a hard; echo same > d/a; mkdir e; chmod 500 shut`;
  const CASES: readonly (readonly [string, (st: Shell) => number])[] = [
    ...([["a", "b"], ["a", "a"], ["a", "new"], ["a", "d"], ["a", "d/"], ["a", "ld"], ["la", "b"], ["none", "x"], ["full", "d"], ["e", "a"], ["d", "d"], ["d", "d/full"], ["a", "dead"], ["a", "gone/x"],
      ["d/a", "new/"], ["", "x"], ["a", ""], ["e/", "e2"], ["ld/", "e3"], ["d/a", "ro"], ["a", "shut/x"], ["shut", "e"], ["a", "hard"], ["b", "é ü"], ["dead", "e"], ["d/a", "d"], ["d/a", "ld"]] as const)
      .map(([from, to]) => [`mv -f '${from}' '${to}'`, (st: Shell) => moveInto(st, from, to)] as const),
    ...([["a", "b"], ["a", "new"], ["d", "x"], ["a", "e"], ["a", "e/"], ["a", "a"], ["a", "hard"], ["a", "dead"], ["a", "deeper"], ["none", "y"], ["a", "gone/x"], ["la", "y"], ["a", "ro"], ["noread", "z"], ["", "z"],
      ["run", "z"], ["a", "new/"], ["a", "shut/x"], ["b", "la"]] as const)
      .map(([from, to]) => [`cp '${from}' '${to}'`, (st: Shell) => copy(st, from, to)] as const),
    ...([["a", "new"], ["a", "b"], ["a", "e"], ["none", "x"], ["e", "x"], ["la", "x"], ["a", "gone/x"], ["a", "ld"], ["a", "dead"]] as const)
      .map(([from, to]) => [`ln '${from}' '${to}'`, (st: Shell) => link(st, from, to)] as const),
    ...([["x", "a"], ["x y/é", "new"], ["x", "dead"], ["../x", "e"], ["x", "gone/x"], ["a", "shut/x"]] as const)
      .map(([from, to]) => [`ln -s '${from}' '${to}'`, (st: Shell) => link(st, from, to, { symbolic: true })] as const),
    ...["new", "new/deep/er", "d", "ld", "a", "a/x", "dead", "", "new/", "shut/x", "new/../other"].map((path) => [`mkdir -p '${path}'`, (st: Shell) => makeFolders(st, path)] as const),
    ...["e", "d", "a", "ld", "none", "", "e/"].map((path) => [`rmdir '${path}'`, (st: Shell) => removeEmpty(st, path)] as const),
    ...["new", "gone/x", "a", "e", "dead", "ro", "noread", "", "shut/x"].flatMap((path) => [
      [`touch -t 202001010000.00 '${path}'`, (st: Shell) => touch(st, path, { at: 1577836800 })] as const, [`touch -r d/a '${path}'`, (st: Shell) => touch(st, path, { like: "d/a" })] as const,
    ]),
    ...([["600", "a"], ["0755", "b"], ["1755", "e"], ["9", "a"], ["", "a"], ["600", "none"], ["600", "dead"], ["400", "la"], ["44", "ro"]] as const)
      .map(([mode, path]) => [`chmod '${mode}' '${path}'`, (st: Shell) => setMode(st, mode, path)] as const),
    ...["new", "a", "e", "dead", "deeper", "ro", "gone/x", "la", "", "shut/x", "/dev/null"].flatMap((path) => [
      [`printf 'é\\n' > '${path}'`, (st: Shell) => writeText(st, path, "é\n")] as const,
      [`printf 'é\\n' >> '${path}'`, (st: Shell) => appendText(st, path, "é\n")] as const,
      [`( umask 077; printf x > '${path}' )`, (st: Shell) => withMask("077", () => writeText(st, path, "x"))] as const,
      [`( umask 027; printf x > '${path}' ); printf x > after`, (st: Shell) => (withMask("027", () => writeText(st, path, "x")), writeText(st, "after", "x"))] as const,
      [`( set -C; printf x > '${path}' )`, (st: Shell) => status(createOnly(st, path, "x"))] as const,
      [`mkdir '${path}'`, (st: Shell) => status(makeFolderOnly(st, path))] as const,
      [`ln b '${path}'`, (st: Shell) => status(linkInto(st, "b", path))] as const,
      [`t="$(mktemp '${path}.XXXXXX')" && printf x > "$t" && mv -f "$t" '${path}'`, (st: Shell) => writeWhole(st, path, "x")] as const,
    ]).filter(([command]) => !/(mv|ln|mktemp|set -C).*\/dev\/null|XXXXXX'\)" .* '(e|)'$/.test(command)),
  ];
  test.each(CASES)("%s: the kit leaves the same and gives the same status", (command, kit) => {
    const [theirs, ours] = [laid(LAY), laid(LAY)];
    const rc = spawnSync(OLD_BASH, ["-c", command], { cwd: theirs }).status;
    expect({ rc: kit(under(ours)), left: holding(ours) }).toEqual({ rc: rc ?? -1, left: holding(theirs) });
  });

  test("the time a file is given is touch's, to the last of its digits", () => {
    // Another program reads a newly made file and moves its access time, so the comparison waits until that has passed.
    const folder = laid("echo a > a; sleep 0.01; echo b > b; for f in to-r kit-r to-t kit-t; do echo x > $f; done; sleep 0.3; touch -r b to-r; touch -r a new-r; TZ=UTC0 touch -t 202311142213.21 to-t");
    const st = under(folder);
    expect([touch(st, "kit-r", { like: "b" }), touch(st, "kit-new", { like: "a" }), touch(st, "kit-t", { at: 1700000001 }), touch(st, "x", { like: "none" }), exists(st, "x")]).toEqual([0, 0, 0, 1, false]);
    const times = (...paths: readonly string[]): readonly string[] => said(OLD_BASH, folder, "stat -f '%Fa %Fm' \"$@\"", paths).trimEnd().split("\n");
    expect(times("kit-r", "kit-new", "kit-t")).toEqual(times("to-r", "new-r", "to-t"));
    expect(new Set(times("to-r", "new-r", "to-t")).size).toBe(3);
  });

  test("the mask holds until work that waits has ended", async () => {
    const st = under(laid(":"));
    const before = process.umask();
    expect(await withMask("077", async () => { await Bun.sleep(1); return writeText(st, "a", "x"); })).toBe(0);
    expect([fileFacts(st, "a")?.mode, process.umask()]).toEqual(["600", before]);
  });

  test("a failed writeWhole leaves the old file and no other", () => {
    const folder = laid("mkdir to; mkdir to/f; echo x > to/f/x");
    const st = under(folder);
    expect([writeWhole(st, "gone/f", "new"), [...walk(st, ".")].length]).toEqual([1, 4]);
    setMode(st, "500", "to"); // the new file is made beside it, and cannot go in
    expect([writeWhole(st, "to", "new"), [...walk(st, ".")].length]).toEqual([1, 4]);
  });

  test("where the system will not rename across two disks, mv itself moves", () => {
    const moves = [["la", "l2"], ["d", "stays"], ["none", "n"], ["a", "b"], ["e", "e2"], ["ro", "e2"], ["shut/x", "y"]] as const;
    const [theirs, ours] = [laid(LAY), laid(LAY)];
    const st = under(ours);
    const real = { ...fs };
    const other = Object.assign(new Error("cross-device link"), { code: "EXDEV" });
    void mock.module("node:fs", () => ({ ...real, renameSync: () => { throw other; } }));
    try {
      expect(moves.map(([from, to]) => moveInto(st, from, to))).toEqual(moves.map(([from, to]) => spawnSync("/bin/mv", ["-f", from, to], { cwd: theirs }).status ?? -1));
    } finally {
      void mock.module("node:fs", () => real);
    }
    expect(holding(ours)).toBe(holding(theirs));
    expect(exists(st, "e2/ro")).toBe(true);
  });

  test("a copy is new, whatever the age of what it was made from, and holds bytes that are no text", () => {
    const folder = laid("printf 'a\\377b' > a; touch -t 202001010000 a");
    const st = under(folder);
    expect(copy(st, "a", "b")).toBe(0);
    expect([sameBytes(st, "a", "b"), isNewer(st, "b", "a")]).toEqual([0, true]);
    expect([writeText(st, "c", readText(st, "a") ?? ""), sameBytes(st, "a", "c")]).toEqual([0, 0]);
  });

  test("lines added by two shells and the kit at once are whole", async () => {
    const folder = laid(": > log");
    const st = under(folder);
    const others = ["one", "two"].map((name) => Bun.spawn([OLD_BASH, "-c", `for i in {1..300}; do printf '%s\\n' "${name} ${"y".repeat(200)}" >> log; done`], { cwd: folder }));
    for (let i = 0; i < 300; i++) {
      appendText(st, "log", `kit ${"y".repeat(200)}\n`);
      if (i % 20 === 0) await Bun.sleep(1);
    }
    await Promise.all(others.map((one) => one.exited));
    const lines = [...eachLine(st, "log")];
    expect([lines.length, lines.filter((line) => !/^(one|two|kit) y{200}$/.test(line))]).toEqual([900, []]);
  });
});

describe("TEMPS", () => {
  test("a template's last Xs are replaced, only the owner reads what is made, and a name that is taken is passed over", () => {
    const folder = laid("mkdir d; : > plain");
    const st = under(folder);
    const made = [tempFile(st, "d/n.XXXXXX"), tempFolder(st, `${folder}/d/n.XXXXXX`), tempFile(st, "XX/no.XXXX"), tempFile(st, "plain"), tempFile(st, "aXXXb"), tempFile(st, "aXXXb"), tempFolder(st, "")];
    expect(made.map((path) => path.replace(folder, "/it").replace(/\.[A-Za-z0-9]{6}$/, ".*"))).toEqual(["d/n.*", "/it/d/n.*", "", "", "aXXXb", "", ""]);
    expect([fileFacts(st, made[0] ?? "")?.mode, fileFacts(st, made[1] ?? "")?.mode, isDir(st, made[1] ?? "")]).toEqual(["600", "700", true]);
    const theirs = said(OLD_BASH, folder, `for t in d/n.XXXXXX XX/no.XXXX plain cXXXb cXXXb ''; do p="$(mktemp "$t")" 2>/dev/null; echo "$? $(printf %s "$p" | sed 's/\\.[A-Za-z0-9]\\{6\\}$/.*/')"; done`);
    expect(theirs).toBe("0 d/n.*\n1 \n1 \n0 cXXXb\n1 \n1 \n");
    const names = new Set(Array.from({ length: 12 }, () => tempFile(st, "d/xX"))); // 36 names at most, since this disk takes `A` for `a`
    expect([names.has(""), names.size]).toEqual([false, 12]);
  });
  test("with no template the name is the one the machine's mktemp gives", () => {
    const st = under(TMP);
    const theirs = said(OLD_BASH, TMP, "mktemp; mktemp -d").split("\n");
    const ours = [tempFile(st), tempFolder(st)];
    const shape = (path: string | undefined): string => (path ?? "").replace(/[A-Za-z0-9]+$/, "*");
    expect(ours.map(shape)).toEqual([shape(theirs[0]), shape(theirs[1])]);
    expect([shape(ours[0]).endsWith("/tmp.*"), isFile(st, ours[0] ?? ""), isDir(st, ours[1] ?? "")]).toEqual([true, true, true]);
    expect(tempFile({ ...st, env: { ...st.env, PATH: "/usr/bin:/bin" } })).toBe(""); // the system's own folder, which the fence closes
  });
});

describe("NAMES", () => {
  test("dirname and basename answer as the programs do", () => {
    const paths = ["a", "a/", "/", "//", "a/b", "a/b/", "a//b", "/a", "//a", "", ".", "..", "a/.", "a/b//", "a/b.md", ".md", "a/.md", "b.md/", "é/ü x", "///a//b//", " "];
    const theirs = said(OLD_BASH, TMP, `for p; do echo "$(dirname "$p")|$(basename "$p")|$(basename "$p" .md)"; done`, paths);
    expect(paths.map((path) => `${dirname(path)}|${basename(path)}|${basename(path, ".md")}\n`).join("")).toBe(theirs);
  });

  const LAY = `mkdir -p p/a p/b/c p/.h/in .d "two words" z; touch p/a/f.md p/a/G.md p/b/f.md p/b/c/f.md p/.h/f.md p/é.md p/B.txt p/a.txt p/Z.txt p/z.txt p/_x p/1 p/10 p/9 .hid 'st*r' 'q?' 'b[1]' b1 "two words/x"
ln -s a p/la; ln -s none p/dead.md; mkdir shut; touch shut/x; chmod 000 shut`;
  test("a file pattern gives what bash gives, in its order", () => {
    const folder = laid(LAY);
    const patterns = ["*", "*.md", "*/", "*/*.md", "*/f.md", "a/*.md", ".*", ".[!.]*", ".[!.]*/", "*.none", "[a-z]*", "[A-Z]*", "[0-9]*", "?", "*/c/*", "la/*", "dead*", "é*", "[é]*", "*/none.md", "f", "*//f.md", "?????", "[!a-z]*", "[[:upper:]]*", "*[", "a*/", "*/*/*"];
    for (const { path: bash, version } of BASHES) {
      for (const locale of ["C", LANG]) {
        const st = under(folder, version, { LC_ALL: locale });
        const theirs = said(bash, folder, patterns.map((pattern) => `printf '%s|' "$PWD/p"/${pattern}; echo`).join("\n"), [], { LC_ALL: locale });
        const ours = patterns.map((pattern) => `${globUnder(bashLocale(st), st, `${folder}/p`, pattern).join("|")}|\n`).join("");
        expect({ bash, locale, said: ours.split("\n") }).toEqual({ bash, locale, said: theirs.split("\n") });
      }
    }
  });
  test("an unquoted value is split and its patterns opened, but for `set -f`", () => {
    const folder = laid(LAY);
    const values = ["p/*.txt  .h*", "*", "st*r q?", "b[1]", "b[2]", " p/a/f.md\tnone ", "", "/usr/bin/tru? x", "p/none* *.no", "shut/*", "two words/*", "./z*", "b\\1", "p/*/f.md:z", ".*", "p//*/f.md", "p/*//f.md", "p/*//", "//usr//bi?//"];
    for (const { path: bash, version } of BASHES) {
      const st = under(folder, version);
      const theirs = said(bash, folder, `for v; do printf '%s|' $v; echo; done; set -f; for v; do printf '%s|' $v; echo; done; set +f; IFS=:; for v; do printf '%s|' $v; echo; done`, values);
      const ours = (words: (value: string) => readonly string[]): string => values.map((value) => `${words(value).join("|")}|\n`).join("");
      const loc = bashLocale(st);
      const said_by_kit = ours((value) => expandWords(loc, st, value)) + ours((value) => withOptions(st, { noglob: true }, () => expandWords(loc, st, value))) + ours((value) => expandWords(loc, st, value, ":"));
      expect(said_by_kit.split("\n")).toEqual(theirs.split("\n"));
    }
  });

  test("walk gives find's paths, in find's order", () => {
    const folder = laid(`${LAY}; mkdir many; i=0; while [ $i -lt 300 ]; do : > many/n$i; i=$((i+1)); done; ln -s .. many/up; ln -s ../p many/to-p`);
    const st = under(folder);
    const ways: readonly (readonly [string, () => Iterable<{ readonly path: string }>])[] = [
      ["find p", () => walk(st, "p")], ["find .", () => walk(st, ".")], ["find p/", () => walk(st, "p/")], ["find -L many", () => walk(st, "many", { follow: true })], ["find p/la", () => walk(st, "p/la")],
      ["find p/la/", () => walk(st, "p/la/")], ["find none", () => walk(st, "none")], ["find ''", () => walk(st, "")], ["find p -mindepth 1 -maxdepth 1", () => walk(st, "p", { mindepth: 1, maxdepth: 1 })],
      ["find p -maxdepth 0", () => walk(st, "p", { maxdepth: 0 })], ["find many/n1", () => walk(st, "many/n1")], ["find shut", () => walk(st, "shut")],
      ["find p -name b -prune -o -print; find p -name b", () => [...walk(st, "p", { into: (found) => found.name !== "b" })].sort((a, b) => Number(a.path === "p/b") - Number(b.path === "p/b"))],
      ["find . -mindepth 1 -type d ! -path ./p -prune -o -print; echo ./p", () => [...walk(st, ".", { mindepth: 1, into: (found) => found.path === "./p" })].filter((found) => found.kind !== "dir" || found.path === "./p").sort((a, b) => Number(a.path === "./p") - Number(b.path === "./p"))],
      ["find p -type l", () => [...walk(st, "p")].filter((found) => found.kind === "link")], ["find -L p -type f", () => [...walk(st, "p", { follow: true })].filter((found) => found.kind === "file")],
    ];
    for (const [command, kit] of ways) {
      const theirs = said(OLD_BASH, folder, command);
      const left = command.includes("! -path") ? theirs.split("\n").filter((line, i, all) => line !== "./p" || i === all.length - 2).join("\n") : theirs;
      expect({ command, said: [...kit()].map((found) => `${found.path}\n`).join("") }).toEqual({ command, said: left });
    }
  });

  test("list gives what ls prints", () => {
    const folder = laid(LAY);
    for (const [name, time] of [["a.txt", 1700000000.25], ["B.txt", 1700000000.5], ["é.md", 1700000000.5], ["1", 1700000900]] as const) utimesSync(join(folder, "p", name), time, time);
    const asked: readonly (readonly string[])[] = [["p"], ["p/la"], ["p/a.txt"], ["none"], ["p/a.txt", "p/B.txt", "p/é.md", "none", "p/1", "p/dead.md"], ["shut"], ["z"], [""]];
    for (const locale of ["C", LANG]) {
      const st = under(folder, { major: 3, minor: 2 }, { LC_ALL: locale });
      for (const paths of asked) {
        for (const newest of [false, true]) {
          const theirs = said(OLD_BASH, folder, `ls ${newest ? "-t" : ""} "$@"`, paths, { LC_ALL: locale });
          expect({ locale, paths, newest, said: list(toolLocale(st), st, paths, { newest }).map((name) => `${name}\n`).join("") }).toEqual({ locale, paths, newest, said: theirs });
        }
      }
    }
  });

  test("cd, `cd && pwd` and `cd && pwd -P` go where bash goes and print what it prints, whatever CDPATH holds", () => {
    const folder = laid(`mkdir -p a/b B 'two words' shut home/b '~nobody-here/b' B/b/b 'two words/b' a/.hid; ln -s a/b lab; ln -s ../B a/up; ln -s "$PWD/a" all; ln -s "/$PWD/a" all2; echo x > f; chmod 600 shut`);
    const paths = ["a", "a/b", "./a//b/", "..", "../it/a", "a/..", "lab", "lab/..", "a/up", "a/up/..", "a/up/../b", "all", "all/b/..", "all2/b", "LAB", "none", "none/..", "f", "f/..", "shut", "", ".", "/", "//", "///usr//bin/", "//usr", "//tmp", "//usr/..", "/usr/..", "/../..", "b", "two words", "A", "lab/../../it", "b/", "b//..", "...", ".hid", ".hid/..", "lab/../.hid", "lab/../up/b", "LAB/../.HID", "a/up/../none", "db", "tmp", "~"];
    const places = [undefined, "", ":", "a", `${folder}/a`, "none:B", "B:a", ":a", "a:", ".", "a::B", "./a/", "two words", "lab/..", "~", "~/", "~nobody-here", "~root/..", "/", "//", "/private:/usr", "a//", "../it/B:~:"];
    for (const { path: bash, version } of BASHES) {
      for (const place of places) {
        const env = { HOME: `${folder}/home`, ...(place === undefined ? {} : { CDPATH: place }) };
        const theirs = said(bash, folder, `for p; do ( cd "$p" 2>/dev/null; echo "$?|$PWD|$OLDPWD|$(printenv PWD)|$(printenv OLDPWD)" ); echo "$(cd "$p" 2>/dev/null && pwd)|$(cd "$p" 2>/dev/null && pwd -P)"; done`, paths, env);
        const ours = paths.map((path) => {
          let printed = "";
          const st: Shell & Voice = { ...under(folder, version, env), out: (text) => { printed += text; } };
          unexport(st, "OLDPWD");
          const [pwd, real] = [cdPwd(st, path), physical(st, path)];
          const rc = cd(st, path);
          return `${printed}${rc}|${st.PWD}|${st.env["OLDPWD"] ?? ""}|${st.env["PWD"]}|${st.env["OLDPWD"] ?? ""}\n${pwd}|${real}\n`;
        }).join("");
        expect(`${version} ${place}\n${ours}`.split("\n")).toEqual(`${version} ${place}\n${theirs}`.split("\n"));
      }
    }
  });
});

// ---- the clock

describe("CLOCK", () => {
  afterEach(() => { setSystemTime(); });
  const pinned = (names: Readonly<Record<string, string>>): Shell => under(TMP, { major: 3, minor: 2 }, names);

  test("now is the machine's second at each call, or runs on from the judge's", () => {
    const [before, read, after] = [Math.floor(Date.now() / 1000), now(pinned({})), Math.floor(Date.now() / 1000)];
    expect([read >= before, read <= after]).toEqual([true, true]);
    setSystemTime(new Date(1700000000_900));
    expect(now(pinned({}))).toBe(1700000000);
    setSystemTime(new Date(1700000001_000));
    expect(now(pinned({}))).toBe(1700000001);
    const since = Math.floor(performance.now() / 1000);
    expect(now(pinned({ BIONIC_CLOCK_EPOCH: "1600000000" })) - 1600000000 - since).toBeWithin(0, 2);
    for (const pin of ["", "12x", "-5", " 7", "1.5"]) expect(now(pinned({ BIONIC_CLOCK_EPOCH: pin }))).toBe(1700000001);
  });
  test("only pinnedNow obeys the shell's own pin, and gives it as it was written", () => {
    setSystemTime(new Date(1700000000_000));
    for (const [pin, said] of [["1600000000", "1600000000"], ["007", "007"], ["", "1700000000"], ["1e3", "1700000000"], ["-1", "1700000000"]] as const) {
      const st = pinned({ BIONIC_NOW_EPOCH: pin });
      expect({ pin, said: pinnedNow(st), now: now(st) }).toEqual({ pin, said, now: 1700000000 });
      const time = said_time_now(pin);
      expect(said === "1700000000" ? Number(time) > 1700000000 : time === `${said}\n`).toBe(true);
    }
    const st = pinned({ BIONIC_NOW_EPOCH: "5", BIONIC_CLOCK_EPOCH: "1600000000" });
    expect([pinnedNow(st), now(st) >= 1600000000]).toEqual(["5", true]);
    // The shell's `iso_now` and `clock_epoch` pass the pin by, which is what `now` is for.
    expect(Number(said(OLD_BASH, TMP, `. "$1"; BIONIC_NOW_EPOCH=5 clock_epoch`, [`${LIB}/time.sh`]))).toBeGreaterThan(1700000000);
  });
  const said_time_now = (pin: string): string => said(OLD_BASH, TMP, `. "$1"; time_now`, [`${LIB}/time.sh`], { BIONIC_NOW_EPOCH: pin });

  test("$SECONDS counts from one second of the clock to another, as bash counts", async () => {
    const script = join(TMP, "seconds.ts");
    writeFileSync(script, `import { seconds } from "${import.meta.dir}/../payload/ts/kit/clock.ts";\nimport { thisShell } from "${import.meta.dir}/../payload/ts/kit/out.ts";\nconst st = thisShell();\nconst first = seconds(st);\nawait Bun.sleep(1100);\nconsole.log(first, seconds(st) - first);\n`);
    for (const pin of ["", "1600000000"]) {
      const [first, passed] = (await new Response(Bun.spawn([process.execPath, script], { env: { ...process.env, BIONIC_CLOCK_EPOCH: pin } }).stdout).text()).trim().split(" ").map(Number);
      expect({ pin, first: first === 0 || first === 1, passed: passed === 1 || passed === 2 }).toEqual({ pin, first: true, passed: true });
    }
  });

  const TIMES: readonly (number | bigint)[] = [0, 1, 951782399, 951782400, 1709164800, 1709251199, 1735689599, 1735689600, 1767225599, 1767225600, 1798687783, 1773046799, 1773050399, 1773050400, 1793523599, 1793523600, 1793527199, 1793527200,
    1774745999, 1774746000, 1792889999, 1792890000, 2114380800, 2172204000, 3500000000, 4102444800, 2208000000, 1143953999, 1143954000, 1162094399, 1162094400, 4107542400, 18918316800, 18949852800, 253386403200, 4118040000, 4138992000, 4139078400, 7263129600, 7263216000, 13574563200, 253402300799, 253402300800, 1767000000000,
    // Before 1970, before 1900, before the year 1 and before the year 0.
    -3, -86401, -15724800, -100000000, -2147483648, -2147483649, -2208988800, -2208988801, -2208960000, -3000000000, -5000000000, -62135596801, -62167219200, -62167219201, -62482752000, -99999999999,
    // Past what a number holds, about the last year the system counts, and at the ends of 64 bits.
    9007199254740993n, 67767976233446400n, 67768036191676799n, 67768036191676800n, 67768040609740800n, -67768040609740800n, -67768040609740801n, 9223372036854775807n, 9223372036854775808n, -9223372036854775808n];
  const FORM = "%Y-%m-%dT%H:%M:%SZ|%Y%m%d%H%M.%S|%-I:%M %p|%I|%A|%Z|%s|%%|%-m/%-d %-H";
  /** Every time in every zone, as time.sh has it: `date` prints it under bash 3.2, and bash itself from 4.2 on. */
  const inBash = { old: `t="$(date -r "$t" '+${FORM}' 2>/dev/null)" || t=none; echo "$t"`, later: `printf -v v '%(${FORM})T' "$t" 2>/dev/null || v=none; echo "$v"` };
  const inKit = (answer: { readonly out: string; readonly rc: number }): string => (answer.rc === 0 ? answer.out : "none");
  const zonesSaid = (bash: string, how: string, zones: readonly string[], names: Readonly<Record<string, string>> = {}): readonly string[] =>
    said(bash, TMP, `n=$1; shift; z=("\${@:1:n}"); shift $n; for TZ in "\${z[@]}"; do export TZ; [ "$TZ" != unset ] || unset TZ; for t; do ${how}; done; done`, [String(zones.length), ...zones, ...TIMES.map(String)], names).slice(0, -1).split("\n");
  const NAMED = ["unset", "", "UTC0", "UTC", "America/Los_Angeles", ":Europe/Paris", "Australia/Lord_Howe", "Asia/Kolkata", "America/Sao_Paulo", "Europe/Dublin", "Africa/Casablanca", "Asia/Tokyo", "Nope/Zone", "EST5EDT", "PST8PDT,M3.2.0,M11.1.0",
    "<+03>-3", "XXX-1:30", "AAA3BBB,J60/0,J300/3:30", "AAA-10BBB,M10.1.0,M4.1.0/3", "AAA4BBB,M10.1.0,M4.1.0/3", "AAA0BBB-2,59/2,299", "CET-1CEST,M3.5.0,M10.5.0/3", "/var/db/timezone/zoneinfo/Asia/Tokyo", "../../../../etc/hosts",
    "AAA3BBB", "AAA-3BBB1", "CET-1CEST", "AAA167BBB", "AAA168BBB", "AAA2:59:60", "AAA2:60", "AAA2BBB,M3.5.0/-1,M10.5.0/0", "AAA2BBB,M3.5.0/167,M10.5.0/0", "AAA2BBB,M3.5.0/168,M10.5.0", "AAA2BBB,M13.5.0,M10.5.0", "AAA2BBB,M3.6.0,M10.5.0",
    "AAA2BBB,J0,J300", "AAA2BBB,J365,J300", "AAA2BBB,J366,J300", "AAA2BBB,0,365", "AAA2BBB,366,300", "AAA2BBB;M3.2.0,M11.1.0", "AAA2BBB,", "AAA2BBB,M3.2.0", "AAA2x", "AA+2", "3", "<>3", "<A", "AAA3<BB", "AAA 3", "é3", "A*A3",
    "AAA3,", "AAA3BBB1", "AAA2BBB,M10.1.0,M4.1.0", "<A\t(B>2", "<A>B>2", `${"A".repeat(256)}2`, `${"A".repeat(511)}2`, `${"A".repeat(512)}2`, `${"A".repeat(255)}2${"B".repeat(255)},M3.2.0,M11.1.0`, `${"A".repeat(255)}2${"B".repeat(256)},M3.2.0,M11.1.0`,
    ":AAA3", "::UTC", "Etc", "utc", "UTC+3", "America/Nuuk"];
  const everyZone = said(OLD_BASH, "/usr/share/zoneinfo", "find . -type f -name '[A-Z]*' | cut -c3- | sort").trimEnd().split("\n");
  const kitSaid = (version: BashVersion, zones: readonly string[]): readonly string[] => zones.flatMap((zone) => {
    const st = under(TMP, version, { TZ: zone });
    if (zone === "unset") unexport(st, "TZ");
    return TIMES.map((time) => inKit(localText(st, time, FORM)));
  });
  /** The first few that differ, each with what it is. */
  function sameTimes(zones: readonly string[], ours: readonly string[], theirs: readonly string[]): void {
    expect(ours.flatMap((line, i) => (line === theirs[i] ? [] : [{ zone: zones[Math.floor(i / TIMES.length)], time: TIMES[i % TIMES.length], line, theirs: theirs[i] }])).slice(0, 12)).toEqual([]);
    expect(theirs.length).toBe(zones.length * TIMES.length);
  }
  for (const { path: bash, version } of BASHES) {
    const own = atLeast(version, 4, 2);
    const how = own ? inBash.later : inBash.old;
    // `date` is a program to start for each time, so only bash's own printing is asked for every zone there is.
    test(`a time in a zone is what bash ${version.major}.${version.minor} has: the machine's, a named one, a rule, and none`, () => {
      if (own) expect(everyZone.length).toBeGreaterThan(400);
      // macOS mistakes an empty TZ for an earlier one of the same process, so each of these has a bash of its own that starts with it.
      sameTimes(NAMED, kitSaid(version, NAMED), NAMED.flatMap((zone) => zonesSaid(bash, how, [zone], zone === "unset" ? {} : { TZ: zone })));
      if (own) sameTimes(everyZone, kitSaid(version, everyZone), zonesSaid(bash, how, everyZone));
    });
    test(`a time in UTC is what bash ${version.major}.${version.minor} has`, () => {
      const st = under(TMP, version, { TZ: "Asia/Tokyo" });
      sameTimes(["UTC0"], TIMES.map((time) => inKit(utcText(st, time, FORM))), zonesSaid(bash, how, ["UTC0"]));
      expect([1.5, 1e300, NaN, Infinity].map((time) => utcText(st, time, "%s"))).toEqual(Array.from({ length: 4 }, () => ({ out: "", rc: 1 })));
    });
  }
  test("-1 is now and -2 the start of the program where bash prints a time itself, and a time like another where date does", () => {
    for (const { path: bash, version } of BASHES) {
      const st = under(TMP, version);
      const own = atLeast(version, 4, 2);
      const theirs = own ? said(bash, TMP, "printf '%(%s)T %(%s)T' -1 -2") : said(bash, TMP, 'echo "$(date -r -1 +%s) $(date -r -2 +%s)"');
      const [last = 0, first = 0] = theirs.split(" ").map(Number);
      setSystemTime(new Date(1900000000_000));
      const ours = [utcText(st, -1, "%s").out, utcText(st, -2, "%s").out].map(Number);
      setSystemTime();
      expect(own ? [last > 1700000000, first > 1700000000] : [last, first]).toEqual(own ? [true, true] : [-1, -2]);
      expect(ours).toEqual(own ? [1900000000, Math.floor(performance.timeOrigin / 1000)] : [-1, -2]);
    }
  });
  test("a text too long for bash's own printing is empty, one that date prints is whole, and one that date cuts is refused", () => {
    for (const { path: bash, version } of BASHES) {
      const own = atLeast(version, 4, 2);
      for (const form of [`%Y${"x".repeat(123)}`, `%Y${"x".repeat(124)}`, `%Y${"é".repeat(61)}x`, `%Y${"é".repeat(62)}`]) {
        expect({ version, form, said: inKit(utcText(under(TMP, version, {}), 0, form)) }).toEqual({ version, form, said: said(bash, TMP, own ? `printf '%(${form})T' 0` : `printf %s "$(date -r 0 '+${form}')"`, [], { TZ: "UTC0" }) });
      }
      if (!own) expect(() => utcText(under(TMP, version, {}), 0, "x".repeat(1024))).toThrow("1023 bytes");
    }
  });
  test("a zone whose summer has no name is refused, where the system takes a name of another zone for it", () => {
    for (const zone of ["AAA3,M3.2.0,M11.1.0", "AAA3<>,M3.2.0,M11.1.0", "AAA3<>2", "AAA3-4"]) {
      expect(() => localText(pinned({ TZ: zone }), 1782864000, "%Z")).toThrow("summer has no name");
      expect(said(OLD_BASH, TMP, "date -r 1782864000 +%Z", [], { TZ: zone })).toBe("EDT\n");
    }
  });
  test("zoneOffset is perl's, in every zone of this machine", () => {
    const perl = 'use POSIX qw(tzset); use Time::Local qw(timegm); chomp(my @z = <STDIN>); for my $z (@z) { $ENV{TZ} = $z; tzset(); for my $t (@ARGV) { my @l = localtime($t); print "$z $t ", timegm(@l[0 .. 4], $l[5] + 1900) - $t, "\\n" } }';
    const times = [0, 951782400, 1709251199, 1773050399, 1773050400, 1793523599, 1793527200, 1798687783, 2000000000];
    const theirs = spawnSync("/usr/bin/perl", ["-e", perl, ...times.map(String)], { input: `${everyZone.join("\n")}\n`, encoding: "utf8", maxBuffer: 1 << 28 }).stdout.trimEnd().split("\n");
    expect(everyZone.flatMap((zone) => times.map((time) => `${zone} ${time} ${zoneOffset(pinned({ TZ: zone }), time)}`))).toEqual([...theirs]);
    expect(theirs.length).toBeGreaterThan(4000);
  });
  test("the names of days are the locale's: date's by what is exported, bash's own from 4.2 on by the script's names too", () => {
    const times = Array.from({ length: 7 }, (_, i) => i * 90000);
    for (const env of [{ LC_ALL: "fr_FR.UTF-8" }, { LC_ALL: "", LC_TIME: "ja_JP.UTF-8", LANG: "fr_FR.UTF-8" }, { LC_ALL: "", LC_TIME: "", LANG: "de_DE.ISO8859-1" }, { LC_ALL: "C" }, { LC_ALL: "nn_XX" }, { LC_ALL: "../locale/fr_FR.UTF-8" }, { LC_ALL: "", LC_TIME: "", LANG: "" }]) {
      const theirs = bytesSaid(OLD_BASH, TMP, `for t; do date -r "$t" '+%A %p'; done`, times.map(String), { TZ: "UTC0", ...env });
      expect(Buffer.from(encode(times.map((time) => `${localText(pinned({ TZ: "UTC0", ...env }), time, "%A %p").out}\n`).join(""))).equals(theirs)).toBe(true);
    }
  });
  test("bash's own printing obeys its own names before the exported ones, passes an unknown LC_TIME over, and with no name set takes the language of the Mac", () => {
    const wants: readonly (readonly [string, Readonly<Record<string, string>>, Shell["ownLocale"]])[] = [
      ["", {}, {}], ["", { LC_ALL: "", LANG: "", LC_TIME: "" }, {}], ["", { LC_TIME: "fr_FR.UTF-8", LANG: "de_DE.UTF-8" }, {}], ["", { LC_TIME: "xx", LANG: "de_DE.UTF-8" }, {}], ["", { LC_TIME: "xx", LANG: "xx" }, {}],
      ["", { LC_ALL: "xx", LANG: "de_DE.UTF-8" }, {}], ["", { LC_CTYPE: "xx", LC_COLLATE: "xx", LANG: "de_DE.UTF-8" }, {}], ["", { LC_CTYPE: "fr_FR.UTF-8" }, {}], ["", { LANG: "C.UTF-8", LC_TIME: "ja_JP.UTF-8" }, {}],
      ["LC_ALL=fr_FR.UTF-8", {}, { LC_ALL: "fr_FR.UTF-8" }], ["LC_ALL=C", { LANG: "fr_FR.UTF-8", LC_TIME: "de_DE.UTF-8" }, { LC_ALL: "C" }], ["LANG=fr_FR.UTF-8", { LC_TIME: "C" }, { LANG: "fr_FR.UTF-8" }], ["LC_CTYPE=C", { LANG: "fr_FR.UTF-8" }, { LC_CTYPE: "C" }],
    ];
    const answers = new Set<string>();
    for (const { path: bash, version } of BASHES) {
      for (const [set, env, ownLocale] of wants) {
        const own = atLeast(version, 4, 2);
        const theirs = spawnSync(bash, ["-c", `${set}\n${own ? "printf '%(%A %p)T' 0" : 'printf %s "$(date -r 0 "+%A %p")"'}`], { env: { PATH: "/usr/bin:/bin", TZ: "UTC0", ...env }, encoding: "utf8" }).stdout;
        const st: Shell = { ...under(TMP, version), env: { TZ: "UTC0", ...env }, ownLocale };
        const ours = localText(st, 0, "%A %p").out;
        expect({ version, set, env, said: ours }).toEqual({ version, set, env, said: theirs });
        answers.add(`${version.major} ${ours}`);
      }
    }
    expect(answers.size).toBeGreaterThan(5);
  });
  test("a bash 5 on a Mac whose language is French names the days in French when no name is set, and date does not", () => {
    const language = spyOn(Intl.DateTimeFormat.prototype, "resolvedOptions").mockImplementation(() => ({ locale: "fr-FR", calendar: "gregory", numberingSystem: "latn", timeZone: "UTC" }));
    try {
      const [none, french] = [{ TZ: "UTC0" }, { TZ: "UTC0", LANG: "fr_FR.UTF-8" }];
      for (const { path: bash, version } of BASHES) {
        const own = atLeast(version, 5, 0);
        const theirs = spawnSync(bash, ["-c", own ? "printf '%(%A %p)T' 0" : 'printf %s "$(date -r 0 "+%A %p")"'], { env: { PATH: "/usr/bin:/bin", ...(own ? french : none) }, encoding: "utf8" }).stdout;
        expect({ version, said: localText({ ...under(TMP, version), env: none, ownLocale: {} }, 0, "%A %p").out }).toEqual({ version, said: theirs });
        expect(theirs.startsWith("jeudi")).toBe(own);
      }
    } finally {
      language.mockRestore();
    }
  });
  test("a mark no form of the shell holds is a fault, and not a wrong word", () => {
    expect(() => utcText(pinned({}), 0, "%Q")).toThrow("%Q");
    expect(() => localText(pinned({}), 0, "%z")).toThrow("%z");
  });
});

// ---- the locks. A shell with bionic's own functions on one side, the kit's acts on the other.

const REPO = realpathSync(join(import.meta.dir, ".."));
const LIB = join(REPO, "payload/scripts/lib");
/** The lines of a script from one that fits to the next that fits another. */
const cut = (file: string, from: string, to: string): string => `eval "$(sed -n '/${from}/,/${to}/p' '${REPO}/${file}')"`;

/** A kind of lock: how the shell takes it once and gives it back, and the same by the kit. Each answers with status 0 when it has it. */
interface Kind {
  readonly name: string;
  readonly path: string;
  /** Loads what is called, in the folder of the lock. */
  readonly load: string;
  readonly take: string;
  readonly give: string;
  readonly kitTakes: (st: Shell, me: Me) => boolean;
  readonly kitGives: (st: Shell) => void;
  /** The kit's turn where the holder is dead, by the shell's rule for this kind. */
  readonly kitSteals: (st: Shell, me: Me) => boolean;
  /** Whether a dead holder is known by its age alone: how old, in seconds. */
  readonly byAge?: number;
  /** What must stand in it once one has it, `ME` for the holder's id and its start. */
  readonly holds: Readonly<Record<string, string>>;
}
interface Me {
  readonly pid: string;
  readonly start: string;
}
const SLOTS = `. '${LIB}/slots.sh'`;
const LINE = `. '${LIB}/line.sh'; bionic_need slots.sh _slots_take_one`;

/** `_slots_take_one`'s taking over: the holder of a common lock is dead, and it goes under the store's `.reap`. */
function reaps(path: string): (st: Shell, me: Me) => boolean {
  return (st, me) => {
    const [pid, since] = [firstLine(st, `${path}/pid`), firstLine(st, `${path}/since`)];
    if (holderAlive(st, pid, since) || !makeFolderOnly(st, ".reap")) return false;
    dropLock(st, ".", path);
    removeTree(st, ".", [".reap"]);
    return takeLock(st, path, { ...me, what: "w" });
  };
}
const common = (path: string, more: Omit<Partial<Kind>, "path"> & Pick<Kind, "name" | "load" | "take" | "give">): Kind => ({
  path,
  kitTakes: (st, me) => takeLock(st, path, { ...me, what: "w" }),
  kitGives: (st) => { dropLock(st, ".", path); },
  kitSteals: reaps(path),
  holds: { since: "START\n", pid: "PID\n", what: "w\n" },
  ...more,
});
const linked = (path: string): Pick<Kind, "path" | "kitTakes" | "kitGives" | "kitSteals" | "holds"> => {
  const ready = (st: Shell, me: Me): string => {
    const temp = tempFile(st, `${dirname(path)}/.ready.XXXXXX`);
    writeText(st, temp, `pid=${me.pid}\nstart=${me.start}\n`);
    return temp;
  };
  return {
    path,
    kitTakes: (st, me) => {
      const temp = ready(st, me);
      const won = linkInto(st, temp, path);
      removeFile(st, temp);
      return won;
    },
    kitGives: (st) => { removeFile(st, path); },
    kitSteals: (st, me) => {
      const [pid = "", start = ""] = [...eachLine(st, path)].map((line) => line.replace(/^\w+=/, ""));
      return !holderAlive(st, pid, start) && moveInto(st, ready(st, me), path) === 0;
    },
    holds: { "": "pid=PID\nstart=START\n" },
  };
};

const KINDS: readonly Kind[] = [
  common("lock", { name: "the gate's", load: `. '${LIB}/gate.sh'; _GD=$PWD; BIONIC_GATE_LOCK_TRIES=2`, take: "_gate_lock", give: "_gate_unlock", kitTakes: (st, me) => takeLock(st, "lock", me), holds: { since: "START\n", pid: "PID\n" } }),
  common("publish.lock", { name: "the publish", load: `${LINE}; BIONIC_LINE_LOCK_WAIT=0`, take: `_line_lock_take "$PWD/publish.lock" T1`, give: `_line_lock_drop "$PWD/publish.lock"`, holds: { since: "START\n", pid: "PID\n" } }),
  common("check-T1.lock", { name: "a row's check", load: `${LINE}; _line_me`, take: `_line_take "$PWD/check-T1.lock" w`, give: `_line_lock_drop "$PWD/check-T1.lock"` }),
  common("follow.lock", { name: "the follower's", load: `${LINE}; _line_me`, take: `_line_take "$PWD/follow.lock" w`, give: `_line_lock_drop "$PWD/follow.lock"` }),
  common("close.lock", { name: "the close's", load: SLOTS, take: `_slots_take_one "$PWD" "$PWD/close.lock" $$ w`, give: `_slots_drop "$PWD" "$PWD/close.lock"` }),
  {
    name: "a store's reap lock, and the keys'", path: ".reap", load: `. '${LIB}/keys.sh'; . '${LIB}/loader.sh'; bionic_need slots.sh _slots_lock; sleep() { :; }; _KEYS_HOME=$PWD`, take: "keys_lock", give: "keys_unlock",
    kitTakes: (st, me) => makeFolderOnly(st, ".reap") && writeText(st, ".reap/pid", `${me.pid}\n`) === 0,
    kitGives: (st) => { removeTree(st, ".", [".reap"]); },
    kitSteals: (st, me) => {
      if (holderAlive(st, firstLine(st, ".reap/pid"), "")) return false;
      dropLock(st, ".", ".reap");
      return makeFolderOnly(st, ".reap") && writeText(st, ".reap/pid", `${me.pid}\n`) === 0;
    },
    holds: { pid: "PID\n" },
  },
  {
    name: "the probe's", path: "probe.lock", load: `LOCK_DIR=probe.lock; sleep() { :; }; die() { :; }; take() { ( ${cut("hooks/preflight-probe.sh", "^if \\[ -d \"\\$LOCK_DIR\" \\]", "^LOCK_HELD=1")} ); }`, take: "take", give: "rmdir probe.lock",
    kitTakes: (st) => makeFolderOnly(st, "probe.lock"), kitGives: (st) => { removeEmpty(st, "probe.lock"); }, byAge: 121,
    kitSteals: (st) => olderThan(st, "probe.lock", 2) && removeEmpty(st, "probe.lock") === 0 && makeFolderOnly(st, "probe.lock"), holds: {},
  },
  {
    name: "a landing tree's", path: "1.held", load: `. '${LIB}/worktree.sh'; bionic_need slots.sh _slots_since; _wt_landing_dir() { printf '%s' "$PWD"; }; mkdir -p 1 2; : > 1/.git; : > 2/.git
      take() { local t; t="$(landing_tree_take "$PWD")"; [ "\${t##*/}" = 1 ] || { rm -f 2.held; return 1; }; }`, take: "take", give: `landing_tree_free "$PWD/1"`,
    kitTakes: (st, me) => createOnly(st, "1.held", `${me.pid}:${me.start}\n`), kitGives: (st) => { removeFile(st, "1.held"); },
    kitSteals: (st, me) => {
      const [pid = "", ...start] = firstLine(st, "1.held").split(":");
      return !holderAlive(st, pid, start.join(":")) && removeFile(st, "1.held") === 0 && createOnly(st, "1.held", `${me.pid}:${me.start}\n`);
    },
    holds: { "": "PID:START\n" },
  },
  { name: "a tick's record", load: `. '${LIB}/patrol.sh'; . '${LIB}/alive.sh'`, take: `tick_run_claim "$PWD" s1 $$ > /dev/null`, give: `tick_run_release "$PWD" s1 $$`, ...linked(".bionic/tmp/tick-run-s1.state") },
];

/** A shell in the folder of a lock that does what it is told, one act at a time. */
async function told(folder: string, kind: Kind): Promise<{ readonly pid: number; ask(act: "take" | "give"): Promise<number>; kill(): Promise<void> }> {
  const job = Bun.spawn([OLD_BASH, "-c", `cd "$1"; ${kind.load}\necho ready; while read -r act; do case "$act" in take) ${kind.take} ;; give) ${kind.give} ;; esac 1>&2; echo "$?"; done`, "x", folder],
    { cwd: folder, env: { ...process.env, PWD: folder }, stdin: "pipe", stdout: "pipe", stderr: "ignore" });
  const reader = job.stdout.getReader();
  const line = async (): Promise<string> => new TextDecoder().decode((await reader.read()).value).trim();
  expect(await line()).toBe("ready");
  return {
    pid: job.pid,
    ask: async (act) => {
      job.stdin.write(`${act}\n`);
      await job.stdin.flush();
      return Number(await line());
    },
    kill: async () => {
      job.kill("SIGKILL");
      await job.exited;
    },
  };
}
function start(kind: Kind): { readonly folder: string; readonly st: Shell; readonly me: Me } {
  const folder = laid(`mkdir -p .bionic/tmp`);
  const st = under(folder);
  expect(kind.path.startsWith("/")).toBe(false);
  return { folder, st, me: { pid: String(process.pid), start: startOf(st, process.pid) } };
}
function holds(st: Shell, kind: Kind, me: Me): void {
  for (const [name, text] of Object.entries(kind.holds)) expect({ name, text: readText(st, name === "" ? kind.path : `${kind.path}/${name}`) }).toEqual({ name, text: text.replace("PID", me.pid).replace("START", me.start) });
}

describe("LOCKS", () => {
  test.each(KINDS.map((kind) => [kind.name, kind] as const))("%s lock: while one side has it the other has not, and gets it after", async (_, kind) => {
    const { folder, st, me } = start(kind);
    const other = await told(folder, kind);
    const them: Me = { pid: String(other.pid), start: startOf(st, other.pid) };
    try {
      expect(them.start).toMatch(/^\w{3} \w{3} \d+ \d\d:\d\d:\d\d \d{4}$/);
      expect(await other.ask("take")).toBe(0);
      holds(st, kind, them);
      expect([kind.kitTakes(st, me), kind.kitSteals(st, me)]).toEqual([false, false]);
      holds(st, kind, them);
      await other.ask("give");
      expect(kind.kitTakes(st, me)).toBe(true);
      holds(st, kind, me);
      expect(await other.ask("take")).not.toBe(0);
      holds(st, kind, me);
      kind.kitGives(st);
      expect(exists(st, kind.path)).toBe(false);
      expect(await other.ask("take")).toBe(0);
      holds(st, kind, them);
      await other.ask("give");
      // Neither leaves a thing of its own behind.
      expect([...walk(st, ".", { mindepth: 1 })].map((found) => found.path).filter((path) => !/^\.\/(\.bionic(\/tmp)?|[12](\/\.git)?)$/.test(path))).toEqual([]);
    } finally {
      await other.kill();
    }
  });

  test.each(KINDS.map((kind) => [kind.name, kind] as const))("%s lock: a dead holder's is taken over, by the kit from a shell and by a shell from the kit", async (_, kind) => {
    const { folder, st, me } = start(kind);
    const old = (): void => { if (kind.byAge !== undefined) touch(st, kind.path, { at: Math.floor(Date.now() / 1000) - kind.byAge - 1 }); };
    const dead = await told(folder, kind);
    const them: Me = { pid: String(dead.pid), start: startOf(st, dead.pid) };
    expect(await dead.ask("take")).toBe(0);
    await dead.kill();
    expect(exists(st, kind.path)).toBe(true);
    if (kind.byAge !== undefined) expect(kind.kitSteals(st, me)).toBe(false);
    old();
    expect(kind.kitSteals(st, me)).toBe(true);
    holds(st, kind, me);
    kind.kitGives(st);
    const other = await told(folder, kind);
    try {
      expect(kind.kitTakes(st, them)).toBe(true); // the kit's own words, of a process that is gone
      old();
      expect(await other.ask("take")).toBe(0);
      holds(st, kind, { pid: String(other.pid), start: startOf(st, other.pid) });
    } finally {
      await other.kill();
    }
  });

  test("a holder is known by its id and its start together", async () => {
    const st = under(TMP);
    const mine = startOf(st, process.pid);
    const gone = Bun.spawn(["/usr/bin/true"]);
    await gone.exited;
    const asked: readonly (readonly [string, string])[] = [[String(process.pid), mine], [String(process.pid), "Thu Jan 1 00:00:00 1970"], [String(process.pid), ""], [String(gone.pid), mine], [String(gone.pid), ""], ["", mine], ["x1", ""], ["-1", ""], ["1", ""]];
    const theirs = said(OLD_BASH, TMP, `${SLOTS}; while [ $# -gt 1 ]; do case "$1" in ''|*[!0-9]*) false ;; *) _slots_live "$1" "$2" ;; esac && echo true || echo false; shift 2; done`, asked.flat());
    expect(asked.map(([pid, start]) => `${holderAlive(st, pid, start)}\n`).join("")).toBe(theirs);
    expect(theirs.split("\n").slice(0, 4)).toEqual(["true", "false", "true", "false"]);
  });

  test("a lock with no start, no word and no leftovers is the shell's too", () => {
    const [theirs, ours] = [laid(""), laid("")];
    said(OLD_BASH, theirs, `${SLOTS}; _slots_since() { :; }; _slots_claim "$PWD/l" 77; echo stale >> l/pid; mkdir m; _slots_claim "$PWD/m" 77; _slots_drop "$PWD" "$PWD/none"`);
    const st = under(ours);
    expect(takeLock(st, "l", { pid: "77", start: "", what: "" })).toBe(true);
    appendText(st, "l/pid", "stale\n");
    makeFolderOnly(st, "m");
    expect(takeLock(st, "m", { pid: "77", start: "s" })).toBe(false);
    dropLock(st, ".", "none");
    expect(holding(ours)).toBe(holding(theirs));
  });

  test("a lock is given back inside its store and nowhere else: where no folder can be made there, it stays", () => {
    const lay = "mkdir -p store/l other/l; echo 7 > store/l/pid; echo 8 > other/l/pid";
    const cases = [["store", "store/l"], ["./store/", "store//l"], ["store", "store/none"], ["store", ""], ["", "store/l"], ["", ""], ["none", "store/l"], ["store/l/pid", "store/l"], ["shut", "store/l"]] as const;
    const real = { ...fs };
    for (const [store, path] of cases) {
      const shut = store === "shut";
      const [theirs, ours] = [laid(lay), laid(lay)];
      for (const folder of [theirs, ours]) if (shut) chmodSync(join(folder, "store"), 0o500);
      const from = shut ? "store" : store;
      const names = said(OLD_BASH, theirs, `${SLOTS}; bionic_need root.sh bionic_new; mkdir() { echo "$1"; command mkdir "$@"; }; _slots_drop "$1" "$2"; echo "$?"`, [from, path]).replace(/(?<=\.gone\.)\d+\.\d+/g, "ID.CHANCE").split("\n");
      const made: string[] = [];
      const named: string[] = [];
      const seen = <A extends readonly unknown[], R>(call: (...args: A) => R) => (...args: A): R => { named.push(...args.filter((one) => typeof one === "string")); return call(...args); };
      void mock.module("node:fs", () => ({ ...real, mkdirSync: (name: string) => { made.push(name); named.push(name); return real.mkdirSync(name); },
        renameSync: seen(real.renameSync), rmSync: seen(real.rmSync), rmdirSync: seen(real.rmdirSync), unlinkSync: seen(real.unlinkSync) }));
      try {
        dropLock(under(ours), from, path);
      } finally {
        void mock.module("node:fs", () => real);
      }
      for (const folder of [theirs, ours]) if (shut) chmodSync(join(folder, "store"), 0o700);
      expect({ store, path, left: holding(ours) }).toEqual({ store, path, left: holding(theirs) });
      const place = `${ours}/${from}`;
      const tries = made.map((name) => name.slice(ours.length + 1).replace(new RegExp(`(?<=\\.gone\\.)${process.pid}\\.\\d+`), "ID.CHANCE"));
      if (path !== "") expect([...tries, "0", ""]).toEqual(names);
      expect(named.filter((name) => from === "" || !name.startsWith(`${place}/`) && !name.startsWith(`${ours}/store/`))).toEqual([]);
      if (store === "store" && path === "store/l") expect([named.length > 2, holding(ours).includes("store/l")]).toEqual([true, false]);
      if (shut) expect([made.length, holding(ours).includes("store/l/pid")]).toEqual([32, true]);
    }
  });
  test("a lock that is not in its store, and a store no removal may work in, are refused before anything is touched", () => {
    const folder = laid("mkdir -p store/l other/l home/l; echo 7 > store/l/pid; echo 8 > other/l/pid; ln -s ../other store/out; chmod -R u+rwx .");
    const st = shell(folder, join(folder, "home"));
    const before = holding(folder);
    for (const [store, path] of [["store", "other/l"], ["store", "store"], ["store", "store/../other/l"], ["store", "store/out/l"], ["store", "."], ["store", "/none"], ["/", "store/l"], ["home", "home/l"], [".", "home"]] as const) {
      expect(() => { dropLock(st, store, path); }).toThrow("a removal was refused");
      expect({ store, path, left: holding(folder) }).toEqual({ store, path, left: before });
    }
  });

  test("an age in minutes is find's, to the second, of the path itself", () => {
    const folder = laid("mkdir l; ln -s l link");
    const st = under(folder);
    for (const minutes of [0, 1, 2]) {
      for (const past of [-30, 0, 1, 59, 60, 61, 119, 120, 121, 200]) {
        const at = (): number => Math.floor(Date.now() / 1000);
        let [before, after, ours, theirs] = [0, 1, false, ""];
        while (before !== after) { // within one second of the clock, or it is asked again
          before = at();
          touch(st, "l", { at: before - past });
          ours = olderThan(st, "l", minutes);
          theirs = said(OLD_BASH, folder, `find l -maxdepth 0 -mmin +${minutes}`);
          after = at();
        }
        expect({ minutes, past, ours }).toEqual({ minutes, past, ours: theirs !== "" });
      }
    }
    touch(st, "l", { at: 1000 });
    expect([olderThan(st, "l", 1), olderThan(st, "link", 1), olderThan(st, "none", 1)]).toEqual([true, false, false]);
    expect(olderThan({ ...st, env: { ...st.env, BIONIC_CLOCK_EPOCH: String(900 - Math.floor(performance.now() / 1000)) } }, "l", 1)).toBe(false);
  });

  test("the shared start clock and a run's log are won by one asker, the shell or the kit", () => {
    const folder = laid("mkdir logs");
    const st = under(folder);
    const clock = `STATE_DIR=$PWD; BIONIC_SID=s; START_ID=i; START_NOW=; START_CLOCK_SHARE_S=10; START_CLOCK_KEEP_S=30; . '${LIB}/time.sh'; ${["start_clock_path", "start_clock_sweep", "clock_share", "start_clock"].map((name) => cut("hooks/execution-recorder.sh", `^  ${name}() {`, "^  }")).join("; ")}; start_clock; echo "$START_NOW"`;
    const first = tempFile(st, ".start-clock.XXXXXX");
    writeText(st, first, "1700000005\n");
    expect(linkInto(st, first, "start-clock-s.i.state")).toBe(true);
    expect(said(OLD_BASH, folder, clock, [], { BIONIC_NOW_EPOCH: "1700000000" })).toBe("1700000005\n");
    removeFile(st, first, "start-clock-s.i.state");
    expect(said(OLD_BASH, folder, clock, [], { BIONIC_NOW_EPOCH: "1700000000" })).toBe("1700000000\n");
    writeText(st, "later", "1\n");
    expect([linkInto(st, "later", "start-clock-s.i.state"), firstLine(st, "start-clock-s.i.state")]).toEqual([false, "1700000000"]);

    const log = `${cut("payload/scripts/booked.sh", "^booked_claim_log() {", "^}")}; booked_claim_log logs a; echo "$BOOKED_CLAIM"`;
    expect(createOnly(st, "logs/a.log", "")).toBe(true);
    expect(said(OLD_BASH, folder, log)).toBe("logs/a-2.log\n");
    expect([createOnly(st, "logs/a-2.log", ""), createOnly(st, "logs/a-3.log", "")]).toEqual([false, true]);
    expect(said(OLD_BASH, folder, log)).toBe("logs/a-4.log\n");
  });

  test("of many askers at once, shells and the kit, one makes the folder", async () => {
    const folder = laid(": > won");
    const st = under(folder);
    const shells = Array.from({ length: 4 }, () => Bun.spawn([OLD_BASH, "-c", `i=0; while [ $i -lt 200 ]; do mkdir l$i 2>/dev/null && printf '%s\\n' $i >> won; i=$((i+1)); done`], { cwd: folder }));
    for (let i = 0; i < 200; i++) {
      if (makeFolderOnly(st, `l${i}`)) appendText(st, "won", `${i}\n`);
      if (i % 5 === 0) await Bun.sleep(1);
    }
    await Promise.all(shells.map((one) => one.exited));
    const won = [...eachLine(st, "won")];
    expect([won.length, new Set(won).size]).toEqual([200, 200]);
  });
});
