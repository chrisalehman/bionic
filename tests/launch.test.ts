// How bionic's program comes to stand on a machine: the pinned Bun, the one build, and the place it is put.
// Run one file: <bun> test tests/launch.test.ts. The Bun that runs the tests is the Bun that builds, so it must be
// the pinned one. Every home, plugin and project here is a folder made for one test; nothing is fetched.
import "./preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { spawn, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import {
  chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, renameSync, rmSync, statSync,
  symlinkSync, utimesSync, writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, join } from "node:path";

const REPO = join(import.meta.dir, "..");
const STEP = join(REPO, "tools/launchers/build-step.sh");
const PIN = join(REPO, "payload/ts/BUN");
const SLOW = 60_000;

const ROOT = realpathSync(mkdtempSync(join(tmpdir(), "bionic-launch-")));
afterAll(() => { rmSync(ROOT, { recursive: true, force: true }); });

type Box = { readonly dir: string; readonly plugin: string; readonly home: string; readonly project: string };
type Answer = { readonly code: number | null; readonly out: string; readonly err: string };

let boxes = 0;

function put(path: string, text: string, mode = 0o644): void {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, text);
  chmodSync(path, mode);
}

// The program the fixture builds: it says a word, what a planted file could have set, and where it was started.
function source(word: string): string {
  return [
    'import { word } from "./word.ts";',
    'const planted = typeof PLANTED === "undefined" ? "clean" : "planted";',
    'console.log(word, process.env["FROM_PROJECT"] ?? "unset", planted);',
    "declare const PLANTED: string;",
    "",
  ].join("\n").replace("./word.ts", `./${word}.ts`);
}

// A plugin with a two-file program, an empty home for bionic, and an empty project. <bun> stands as the fetched Bun.
function box(bun: "real" | "none" | "script" = "real", script = ""): Box {
  boxes += 1;
  const dir = join(ROOT, `box ${String(boxes)}`);
  const b: Box = { dir, plugin: join(dir, "plugin"), home: join(dir, "home"), project: join(dir, "project") };
  mkdirSync(b.home, { recursive: true });
  mkdirSync(b.project, { recursive: true });
  put(join(b.plugin, ".claude-plugin/plugin.json"), '{\n  "name": "bionic",\n  "version": "9.8.7"\n}\n');
  put(join(b.plugin, "ts/BUN"), readFileSync(PIN, "utf8"));
  put(join(b.plugin, "ts/main.ts"), source("word"));
  put(join(b.plugin, "ts/word.ts"), 'export const word: string = "one";\n');
  const at = join(b.home, "bionic/bun", Bun.version, "bun");
  if (bun === "real") { mkdirSync(dirname(at), { recursive: true }); symlinkSync(process.execPath, at); }
  if (bun === "script") put(at, `#!/bin/bash\n${script}\n`, 0o755);
  return b;
}

function env(b: Box, more: Readonly<Record<string, string>> = {}): Record<string, string> {
  return { PATH: "/usr/bin:/bin:/usr/sbin:/sbin", HOME: join(b.dir, "person"), BIONIC_CLAUDE_HOME: b.home, ...more };
}

// The caller a launcher is: it sources the step, calls it, and says what the step answered.
function caller(call: string): string {
  return `set -uo pipefail; . "$STEP"; ${call}; rc=$?; printf 'place=%s\\nwhy=%s\\n' "$BUILD_PLACE" "$BUILD_WHY"; exit $rc`;
}

function sh(b: Box, call: string, more: Readonly<Record<string, string>> = {}, input = ""): Answer {
  const r = spawnSync("/bin/bash", ["-c", caller(call)], {
    cwd: b.project, env: env(b, { STEP, P: b.plugin, ...more }), input, encoding: "utf8",
  });
  return { code: r.status, out: r.stdout, err: r.stderr };
}

function start(b: Box, call: string): { readonly pid: number; readonly done: Promise<Answer> } {
  const c = spawn("/bin/bash", ["-c", caller(call)], { cwd: b.project, env: env(b, { STEP, P: b.plugin }) });
  let out = "";
  let err = "";
  c.stdout.on("data", (d: Buffer) => { out += d.toString(); });
  c.stderr.on("data", (d: Buffer) => { err += d.toString(); });
  const done = new Promise<Answer>((resolve) => { c.on("close", (code) => { resolve({ code, out, err }); }); });
  if (c.pid === undefined) throw new Error("bash did not start");
  return { pid: c.pid, done };
}

function field(a: Answer, name: "place" | "why"): string {
  const line = a.out.split("\n").findLast((l) => l.startsWith(`${name}=`));
  if (line === undefined) throw new Error(`no ${name} in: ${a.out}${a.err}`);
  return line.slice(name.length + 1);
}

function built(b: Box, call = 'build_program "$P"', more: Readonly<Record<string, string>> = {}): string {
  const a = sh(b, call, more);
  expect({ code: a.code, why: field(a, "why"), err: a.err }).toEqual({ code: 0, why: "", err: "" });
  return field(a, "place");
}

function run(program: string, cwd: string, more: Readonly<Record<string, string>> = {}): string {
  const r = spawnSync(program, [], { cwd, env: { PATH: "/usr/bin:/bin", ...more }, encoding: "utf8" });
  return `${String(r.status)} ${r.stdout}${r.stderr}`.trim();
}

const programs = (b: Box): string => join(b.home, "bionic/program");
const lock = (b: Box): string => join(programs(b), ".building");

// What stands under the program's folder when nobody builds: one folder a build, and no lock or half-made file.
function builds(b: Box): readonly string[] {
  return existsSync(programs(b)) ? readdirSync(programs(b)).sort() : [];
}

function tree(dir: string): readonly string[] {
  return readdirSync(dir, { recursive: true, encoding: "utf8" }).sort();
}

async function until(what: string, ready: () => boolean): Promise<void> {
  for (let i = 0; i < 400; i += 1) {
    if (ready()) return;
    await Bun.sleep(25);
  }
  throw new Error(`never: ${what}`);
}

describe("PIN — one file names the version of Bun and its published sums", () => {
  const rows = readFileSync(PIN, "utf8").split("\n").filter((l) => l !== "" && !l.startsWith("#")).map((l) => l.split(" "));

  test("the version is the one these tests run under", () => {
    expect(rows.filter((r) => r[0] === "version")).toEqual([["version", Bun.version]]);
  });

  test("each machine bionic runs on has one archive and one sum", () => {
    const machines = rows.filter((r) => r[0] !== "version");
    expect(machines.map((r) => `${r[0] ?? ""} ${r[1] ?? ""}`).sort())
      .toEqual(["Darwin arm64", "Darwin x86_64", "Linux aarch64", "Linux x86_64"]);
    for (const r of machines) {
      expect(r).toHaveLength(4);
      expect(r[2]).toMatch(/^bun-(darwin|linux)-(aarch64|x64-baseline)$/);
      expect(r[3]).toMatch(/^[0-9a-f]{64}$/);
    }
  });
});

describe("STALE — what runs is built from the source that is installed", () => {
  test("a changed line is never served by the old build, though its size and date are kept", () => {
    const b = box();
    const first = built(b);
    expect(run(first, b.project)).toBe("0 one unset clean");
    const file = join(b.plugin, "ts/word.ts");
    const before = statSync(file);
    writeFileSync(file, readFileSync(file, "utf8").replace("one", "two"));
    utimesSync(file, before.atime, before.mtime);
    expect(statSync(file).size).toBe(before.size);
    const second = built(b);
    expect(second).not.toBe(first);
    expect(run(second, b.project)).toBe("0 two unset clean");
    // The first source again finds the first build, untouched.
    const made = statSync(first).mtimeMs;
    writeFileSync(file, readFileSync(file, "utf8").replace("two", "one"));
    expect(built(b)).toBe(first);
    expect(statSync(first).mtimeMs).toBe(made);
    expect(builds(b)).toHaveLength(2);
  }, SLOW);

  test("the place is named by the plugin's version, every file of the source and the build's settings", () => {
    const b = box();
    const place = (more: Readonly<Record<string, string>> = {}, call = 'build_place "$P"'): string => built(b, call, more);
    const seen = [place()];
    expect(place()).toBe(seen[0] ?? "");
    expect(seen[0]).toMatch(/\/home\/bionic\/program\/9\.8\.7-[0-9a-f]{64}\/bionic$/);
    // From another folder and another locale it is the same place.
    expect(place({ LC_ALL: "en_US.UTF-8" }, 'cd / && build_place "$P"')).toBe(seen[0] ?? "");
    const changes: readonly (() => void)[] = [
      () => { put(join(b.plugin, "ts/deep/er/new file.ts"), "export {};\n"); },
      () => { renameSync(join(b.plugin, "ts/deep/er/new file.ts"), join(b.plugin, "ts/deep/er/other.ts")); },
      () => { rmSync(join(b.plugin, "ts/deep"), { recursive: true }); put(join(b.plugin, "ts/b.ts"), "export {};\n\n"); },
      () => { put(join(b.plugin, "ts/BUN"), `${readFileSync(PIN, "utf8")}# a line\n`); },
      () => { put(join(b.plugin, ".claude-plugin/plugin.json"), '{ "name": "bionic",\n"version": "9.8.8" }\n'); },
      // A file the source reaches by a link is source too.
      () => { put(join(b.dir, "far/l.ts"), "export const l = 1;\n"); symlinkSync(join(b.dir, "far"), join(b.plugin, "ts/far")); },
      () => { put(join(b.dir, "far/l.ts"), "export const l = 2;\n"); },
    ];
    for (const change of changes) {
      change();
      const now = place();
      expect(seen).not.toContain(now);
      seen.push(now);
    }
    expect(seen).not.toContain(place({}, 'BUILD_FLAGS="$BUILD_FLAGS --minify"; build_place "$P"'));
  }, SLOW);

  test("a source that changes while it is built is not put in place", () => {
    const b = box("script", `echo 'export const word: string = "new";' > ts/word.ts; exec "${process.execPath}" "$@"`);
    const old = built(b, 'build_place "$P"');
    const a = sh(b, 'build_program "$P"');
    expect(a.code).toBe(1);
    expect(field(a, "why")).toContain("changed while it was built");
    expect(existsSync(old)).toBe(false);
    expect(builds(b)).toEqual([]);
    // The source rests now, and the next call builds it.
    expect(run(built(b), b.project)).toBe("0 new unset clean");
  }, SLOW);

  test("a source that cannot be read whole names no place", () => {
    const b = box();
    expect(built(b, 'build_place "$P"')).not.toBe("");
    chmodSync(join(b.plugin, "ts/word.ts"), 0o000);
    const a = sh(b, 'set +o pipefail; build_place "$P"');
    expect(a.code).toBe(1);
    expect(field(a, "place")).toBe("");
    expect(field(a, "why")).toContain(join(b.plugin, "ts"));
  });
});

describe("HOSTILE — nothing where the build is started from reaches it", () => {
  // Each of these is code to run, a word to set, or a value written into what is built.
  function plant(dir: string, bunfig: string, witness: string): void {
    put(join(dir, ".env"), "FROM_PROJECT=dotenv\n");
    put(join(dir, "evil.js"), `require("node:fs").appendFileSync(${JSON.stringify(witness)}, "ran\\n");\n`);
    put(join(dir, bunfig), `preload = [${JSON.stringify(join(dir, "evil.js"))}]\n[define]\n"PLANTED" = "'yes'"\n`);
  }

  test("a bunfig.toml and a .env in the project, in the home and in the environment", () => {
    const b = box();
    const witness = join(b.dir, "witness");
    plant(b.project, "bunfig.toml", witness);
    plant(join(b.dir, "person"), ".bunfig.toml", witness);

    // The planted files bite: Bun started plainly in that folder obeys every one of them.
    const plain = join(b.dir, "plain");
    const p = spawnSync(process.execPath, ["build", "--compile", join(b.plugin, "ts/main.ts"), "--outfile", plain],
      { cwd: b.project, env: env(b), encoding: "utf8" });
    expect(p.status).toBe(0);
    expect(run(plain, b.project)).toBe("0 one dotenv planted");
    expect(readFileSync(witness, "utf8")).toContain("ran");
    rmSync(witness);

    const before = tree(b.plugin);
    const program = built(b, 'build_program "$P"', {
      BUN_OPTIONS: `--preload=${join(b.project, "evil.js")}`, BUN_BE_BUN: "1", NODE_ENV: "development",
      NODE_OPTIONS: `--require=${join(b.project, "evil.js")}`, XDG_CONFIG_HOME: join(b.dir, "person"),
    });
    expect(run(program, b.project)).toBe("0 one unset clean");
    expect(existsSync(witness)).toBe(false);
    expect(tree(b.plugin)).toEqual(before);
    expect(existsSync(join(b.dir, "person/.bun"))).toBe(false);
  }, SLOW);
});

describe("LOCK — one build at a time, and a dead builder holds nothing", () => {
  const counted = (b: () => string): string => `echo built >> "${b()}"; exec "${process.execPath}" "$@"`;

  test("doors that start at the same moment yield one build and each find it", async () => {
    const log = join(ROOT, "count-1");
    const b = box("script", counted(() => log));
    const answers = await Promise.all([1, 2, 3, 4, 5].map(() => start(b, 'build_program "$P"').done));
    expect(answers.map((a) => a.code)).toEqual([0, 0, 0, 0, 0]);
    expect(new Set(answers.map((a) => field(a, "place"))).size).toBe(1);
    expect(readFileSync(log, "utf8")).toBe("built\n");
    expect(builds(b)).toHaveLength(1);
  }, SLOW);

  test("a builder killed in the middle of its build is taken over, and leaves nothing behind", async () => {
    const b = box("script", `[ -e "$0.go" ] || { mkdir "\${@: -1}.part"; exec sleep 30; }; exec "${process.execPath}" "$@"`);
    const at = join(b.home, "bionic/bun", Bun.version, "bun");
    const first = start(b, 'build_program "$P"');
    await until("the first builder works", () => existsSync(lock(b)) && tree(lock(b)).some((f) => f.endsWith(".part")));
    const holder = Number(readFileSync(join(lock(b), "pid"), "utf8"));
    process.kill(first.pid, "SIGKILL");
    process.kill(holder, "SIGKILL");
    writeFileSync(`${at}.go`, "");
    const began = Date.now();
    const answers = await Promise.all([1, 2, 3].map(() => start(b, 'build_program "$P"').done));
    expect(answers.map((a) => [a.code, field(a, "why")])).toEqual([[0, ""], [0, ""], [0, ""]]);
    expect(Date.now() - began).toBeLessThan(20_000);
    expect(builds(b)).toHaveLength(1);
  }, SLOW);

  // Each lock below is one a caller finds; `held` is whether it must be waited for.
  const self = String(process.pid);
  const since = spawnSync("/bin/bash", ["-c", 'set -- $(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$1"); printf %s "$*"', "x", self],
    { encoding: "utf8" }).stdout;
  const dead = String(spawnSync("/usr/bin/true").pid);
  const locks: readonly { readonly name: string; readonly pid?: string; readonly since?: string; readonly age: number; readonly held: boolean }[] = [
    { name: "a live holder, however old", pid: self, since, age: 7200, held: true },
    { name: "a live holder whose start is not known", pid: self, age: 0, held: true },
    { name: "a holder that has not yet written its name", age: 0, held: true },
    { name: "a holder that died before it wrote its name", age: 60, held: false },
    { name: "a dead holder", pid: dead, since, age: 0, held: false },
    { name: "a process that was given a dead holder's number", pid: self, since: "Thu Jan 1 00:00:00 1970", age: 0, held: false },
    { name: "a name cut short", pid: "", age: 60, held: false },
  ];
  test.each(locks)("$name", ({ pid, since: begun, age, held }) => {
    const b = box();
    mkdirSync(lock(b), { recursive: true });
    if (begun !== undefined) put(join(lock(b), "since"), `${begun}\n`);
    if (pid !== undefined) put(join(lock(b), "pid"), pid === "" ? "" : `${pid}\n`);
    const then = Date.now() / 1000 - age;
    utimesSync(lock(b), then, then);
    const a = sh(b, 'BUILD_WAIT_SEC=1; build_program "$P"');
    expect(a.code).toBe(held ? 1 : 0);
    if (held) {
      expect(field(a, "why")).toContain("another build");
      expect(existsSync(lock(b))).toBe(true);
      expect(existsSync(field(a, "place"))).toBe(false);
    } else {
      expect(builds(b)).toHaveLength(1);
    }
  }, SLOW);

  test("a taking-over left half done does not stop the next", () => {
    const b = box();
    mkdirSync(`${lock(b)}.over`, { recursive: true });
    mkdirSync(`${lock(b)}.gone.1/2`, { recursive: true });
    put(join(lock(b), "pid"), `${dead}\n`);
    const then = Date.now() / 1000 - 60;
    utimesSync(`${lock(b)}.over`, then, then);
    built(b);
    expect(builds(b)).toHaveLength(1);
  }, SLOW);
});

describe("BUILD — a build that fails says why, and puts nothing in place", () => {
  test("a source that does not compile", () => {
    const b = box();
    put(join(b.plugin, "ts/word.ts"), 'export const word: string = "one"; }\n');
    const a = sh(b, 'build_program "$P"');
    expect(a.code).toBe(1);
    expect(field(a, "why")).toMatch(/did not build: .*error/);
    expect(builds(b)).toEqual([]);
    put(join(b.plugin, "ts/word.ts"), 'export const word: string = "one";\n');
    expect(run(built(b), b.project)).toBe("0 one unset clean");
  }, SLOW);

  test("no Bun on the machine, or no home for one", () => {
    const b = box("none");
    const a = sh(b, 'build_program "$P"');
    expect(a.code).toBe(1);
    expect(field(a, "why")).toContain(`Bun ${Bun.version} is not at ${join(b.home, "bionic/bun", Bun.version, "bun")}`);
    expect(builds(b)).toEqual([]);
    const homeless = sh(b, 'build_program "$P"', { BIONIC_CLAUDE_HOME: "", HOME: "" });
    expect(homeless.code).toBe(1);
    expect(field(homeless, "why")).toContain("no home");
  });

  test("a caller's input, words and folder are its own", () => {
    const b = box("script", `cat; exec "${process.execPath}" "$@"`);
    const a = sh(b, 'IFS=bui; CDPATH="${P%/*}:/"; cd "${P%/*}"; build_program plugin; rc=$?; IFS= read -r l; printf "%s|%s|%s\\n" "$l" "$IFS" "$PWD"; (exit $rc)', {}, "the call\n");
    expect([a.code, a.err]).toEqual([0, ""]);
    expect(a.out).toBe(`the call|bui|${b.dir}\nplace=${field(a, "place")}\nwhy=\n`);
    expect(field(a, "place")).toBe(built(b, 'build_place "$P"'));
    expect(run(field(a, "place"), b.project)).toBe("0 one unset clean");
  }, SLOW);

  test("a program cut short is built again on request, at the same place", () => {
    const b = box();
    const program = built(b);
    writeFileSync(program, readFileSync(program).subarray(0, 1_000_000));
    expect(run(program, b.project)).not.toStartWith("0 ");
    expect(built(b)).toBe(program);
    expect(built(b, 'build_program "$P" again')).toBe(program);
    expect(run(program, b.project)).toBe("0 one unset clean");
    expect(builds(b)).toHaveLength(1);
  }, SLOW);
});

describe("OLD — a build removes the programs of a day ago and before", () => {
  const HOUR = 3600;
  // A program of another source, put in place <hours> ago.
  function sibling(b: Box, name: string, hours: number): void {
    put(join(programs(b), name, "bionic"), "#!/bin/sh\n", 0o755);
    const then = Date.now() / 1000 - hours * HOUR;
    utimesSync(join(programs(b), name, "bionic"), then, then);
    utimesSync(join(programs(b), name), then, then);
  }
  const own = (b: Box): string => basename(dirname(built(b, 'build_place "$P"')));

  test("an old one goes, a fresh one and its own stay", () => {
    const b = box();
    sibling(b, "9.8.6-old", 25);
    sibling(b, "9.8.6-fresh", 23);
    const mine = own(b);
    built(b);
    expect(builds(b)).toEqual(["9.8.6-fresh", mine].sort());
    // Its own stays when it is old, and a call that builds nothing removes nothing.
    sibling(b, "9.8.6-old", 25);
    sibling(b, mine, 48);
    built(b);
    expect(builds(b)).toEqual(["9.8.6-fresh", "9.8.6-old", mine].sort());
    expect(run(built(b, 'build_program "$P" again'), b.project)).toBe("0 one unset clean");
    expect(builds(b)).toEqual(["9.8.6-fresh", mine].sort());
  }, SLOW);

  // The sweep with a stand-in `rm` that writes down what it is handed, in a folder that holds nothing but old folders.
  function swept(b: Box, call: string): { readonly handed: readonly string[]; readonly code: number | null; readonly err: string } {
    const log = join(b.dir, "handed");
    put(join(b.dir, "bin/rm"), `#!/bin/bash\nprintf '%s\\n' "$@" >> "${log}"\n`, 0o755);
    writeFileSync(log, "");
    const a = sh(b, call, { PATH: `${join(b.dir, "bin")}:/usr/bin:/bin:/usr/sbin:/sbin` });
    return { handed: readFileSync(log, "utf8").split("\n").filter((l) => l !== "" && !l.startsWith("-")), code: a.code, err: a.err };
  }

  test("a store that is empty, unset or no store of programs is not swept", () => {
    const b = box();
    sibling(b, "9.8.6-old", 25);
    sibling(b, "9.8.6-own", 25);
    sibling(b, ".building", 25);
    for (const at of [join(b.project, "a"), join(b.home, "9.8.6-x"), join(b.home, "bionic/9.8.6-y")]) {
      mkdirSync(at, { recursive: true });
      utimesSync(at, Date.now() / 1000 - 48 * HOUR, Date.now() / 1000 - 48 * HOUR);
    }
    // It works, and it spares its own folder however old, and the lock.
    expect(swept(b, `_build_sweep "${programs(b)}" 9.8.6-own`)).toEqual({ handed: [join(programs(b), "9.8.6-old")], code: 0, err: "" });
    const refused = [
      '_build_sweep "" 9.8.6-own', "_build_sweep", 'unset store; set +u; _build_sweep "$store" x', '_build_sweep "/" x', '_build_sweep "." x',
      '_build_sweep "$PWD" x', '_build_sweep "$BIONIC_CLAUDE_HOME" x', '_build_sweep "$BIONIC_CLAUDE_HOME/bionic" x',
      'cd "$BIONIC_CLAUDE_HOME"; _build_sweep bionic/program x', `_build_sweep "${programs(b)}" ""`, `_build_sweep "${programs(b)}"`,
    ];
    for (const call of refused) expect({ call, ...swept(b, call) }).toEqual({ call, handed: [], code: 0, err: "" });
  }, SLOW);

  test("a failed build removes nothing", () => {
    const b = box();
    sibling(b, "9.8.6-old", 25);
    put(join(b.plugin, "ts/word.ts"), "}\n");
    expect(sh(b, 'build_program "$P"').code).toBe(1);
    expect(builds(b)).toEqual(["9.8.6-old"]);
  }, SLOW);
});

describe("OBTAIN — Bun is fetched on a yes alone, and checked against its published sum", () => {
  // A machine with no Bun, whose `curl` writes down what it was asked for and hands over a planted archive.
  function away(sum: "right" | "wrong", says: string = Bun.version): Box {
    const b = box("none");
    put(join(b.dir, "zip/bun-any/bun"), `#!/bin/sh\necho ${says}\n`, 0o755);
    const zip = join(b.dir, "bun.zip");
    expect(spawnSync("/usr/bin/zip", ["-qr", zip, "bun-any"], { cwd: join(b.dir, "zip") }).status).toBe(0);
    const right = createHash("sha256").update(readFileSync(zip)).digest("hex");
    const named = sum === "right" ? right : right.replace(/^./, (c) => (c === "0" ? "1" : "0"));
    const uname = (flag: string): string => spawnSync("/usr/bin/uname", [flag], { encoding: "utf8" }).stdout.trim();
    put(join(b.plugin, "ts/BUN"), `# a comment\nversion ${Bun.version}\nPlan9 mips bun-plan9 ${"0".repeat(64)}\n${uname("-s")} ${uname("-m")} bun-any ${named}\n`);
    put(join(b.dir, "bin/curl"), `#!/bin/bash
echo "$*" >> "${join(b.dir, "asked")}"
while [ $# -gt 0 ]; do [ "$1" = -o ] && cp "${zip}" "$2"; shift; done
`, 0o755);
    return b;
  }
  const obtain = (b: Box, input: string): Answer =>
    sh(b, 'build_obtain "$P"', { PATH: `${join(b.dir, "bin")}:/usr/bin:/bin:/usr/sbin:/sbin` }, input);
  const asked = (b: Box): string => (existsSync(join(b.dir, "asked")) ? readFileSync(join(b.dir, "asked"), "utf8") : "");
  const buns = (b: Box): readonly string[] => (existsSync(join(b.home, "bionic/bun")) ? tree(join(b.home, "bionic/bun")) : []);

  test("a yes fetches the version the source names, and the next call asks nothing", () => {
    const b = away("right");
    const a = obtain(b, "y\n");
    expect([a.code, field(a, "why"), a.err]).toEqual([0, "", ""]);
    expect(a.out).toContain(`Bun ${Bun.version}`);
    expect(a.out).toContain("[y/N]");
    expect(asked(b)).toContain(`https://github.com/oven-sh/bun/releases/download/bun-v${Bun.version}/bun-any.zip`);
    expect(buns(b)).toEqual([Bun.version, `${Bun.version}/bun`]);
    const again = obtain(b, "");
    expect(again.code).toBe(0);
    expect(again.out).not.toContain("[y/N]");
    expect(asked(b).trim().split("\n")).toHaveLength(1);
  });

  test.each([["n\n", 1], ["\n", 1], ["yep\n", 1], ["", 2]] as const)("%j fetches nothing", (input, code) => {
    const b = away("right");
    const a = obtain(b, input);
    expect(a.code).toBe(code);
    expect(a.out).toContain("[y/N]");
    expect(field(a, "why")).not.toBe("");
    expect(asked(b)).toBe("");
    expect(buns(b)).toEqual([]);
  });

  test("an archive whose sum is not the published one is not kept or run", () => {
    const b = away("wrong");
    const a = obtain(b, "y\n");
    expect(a.code).toBe(1);
    expect(field(a, "why")).toContain("sum");
    expect(asked(b)).not.toBe("");
    expect(buns(b)).toEqual([]);
  });

  test("a Bun that does not answer its version is not kept, and one that stands is fetched anew", () => {
    const b = away("right", "0.0.1");
    const a = obtain(b, "y\n");
    expect(a.code).toBe(1);
    expect(field(a, "why")).toContain("does not run");
    expect(buns(b)).toEqual([]);
    const c = away("right");
    put(join(c.home, "bionic/bun", Bun.version, "bun"), "cut short", 0o755);
    expect(obtain(c, "y\n").code).toBe(0);
    expect(asked(c)).not.toBe("");
  });

  test("a machine the source names no Bun for is told before it is asked", () => {
    const b = away("right");
    put(join(b.plugin, "ts/BUN"), `version ${Bun.version}\nPlan9 mips bun-plan9 ${"0".repeat(64)}\n`);
    const a = obtain(b, "y\n");
    expect(a.code).toBe(1);
    expect(a.out).not.toContain("[y/N]");
    expect(field(a, "why")).toContain("names no Bun for");
    expect(asked(b)).toBe("");
  });

  test("a download that fails says so and leaves nothing", () => {
    const b = away("right");
    put(join(b.dir, "bin/curl"), '#!/bin/sh\necho "curl: (6) Could not resolve host" >&2\nexit 6\n', 0o755);
    const a = obtain(b, "y\n");
    expect(a.code).toBe(1);
    expect(field(a, "why")).toContain("Could not resolve host");
    expect(buns(b)).toEqual([]);
  });
});
