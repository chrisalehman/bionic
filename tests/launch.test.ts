// How bionic's program comes to stand on a machine: the pinned Bun, the one build, and the place it is put. Then the
// launchers, which start it in each script's name.
// Run one file: <bun> test tests/launch.test.ts. The Bun that runs the tests is the Bun that builds, so it must be
// the pinned one. Every home, plugin and project here is a folder made for one test; nothing is fetched.
import "./preload.ts";
import { afterAll, describe, expect, setDefaultTimeout, test } from "bun:test";
import { spawn, spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import {
  chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, renameSync, rmSync, statSync,
  symlinkSync, utimesSync, writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { basename, dirname, join } from "node:path";
import { filled, launcher, launchers, readLimits, readTable, type Row, SHARED, TABLE, take, writeAll } from "../tools/ts/launchers.ts";
import { fileAt, filesAt, recordedCommit } from "../tools/ts/recorded.ts";

const REPO = join(import.meta.dir, "..");
const STEP = join(REPO, "tools/launchers/build-step.sh");
const PIN = join(REPO, "payload/ts/BUN");
// Each test starts programs, and most build one: on a busy machine that is many times slower than the runner's own limit
// of five seconds allows. A test that hangs still ends.
setDefaultTimeout(60_000);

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
  });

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
  });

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
  });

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

// Each of these is code to run, a word to set, or a value written into what is built.
function plant(dir: string, bunfig: string, witness: string): void {
  put(join(dir, ".env"), "FROM_PROJECT=dotenv\n");
  put(join(dir, "evil.js"), `require("node:fs").appendFileSync(${JSON.stringify(witness)}, "ran\\n");\n`);
  put(join(dir, bunfig), `preload = [${JSON.stringify(join(dir, "evil.js"))}]\n[define]\n"PLANTED" = "'yes'"\n`);
}

describe("HOSTILE — nothing where the build is started from reaches it", () => {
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
  });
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
  });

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
  });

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
  });

  test("a taking-over left half done does not stop the next", () => {
    const b = box();
    mkdirSync(`${lock(b)}.over`, { recursive: true });
    mkdirSync(`${lock(b)}.gone.1/2`, { recursive: true });
    put(join(lock(b), "pid"), `${dead}\n`);
    const then = Date.now() / 1000 - 60;
    utimesSync(`${lock(b)}.over`, then, then);
    built(b);
    expect(builds(b)).toHaveLength(1);
  });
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
  });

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
  });

  test("a program cut short is built again on request, at the same place", () => {
    const b = box();
    const program = built(b);
    writeFileSync(program, readFileSync(program).subarray(0, 1_000_000));
    expect(run(program, b.project)).not.toStartWith("0 ");
    expect(built(b)).toBe(program);
    expect(built(b, 'build_program "$P" again')).toBe(program);
    expect(run(program, b.project)).toBe("0 one unset clean");
    expect(builds(b)).toHaveLength(1);
  });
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
  });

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
  });

  test("a failed build removes nothing", () => {
    const b = box();
    sibling(b, "9.8.6-old", 25);
    put(join(b.plugin, "ts/word.ts"), "}\n");
    expect(sh(b, 'build_program "$P"').code).toBe(1);
    expect(builds(b)).toEqual(["9.8.6-old"]);
  });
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

// ---- the launchers

const recorded = (path: string): string => fileAt(recordedCommit(), path);
const DOORS = readTable(readFileSync(join(REPO, TABLE), "utf8"));
const ROWS = DOORS.filter((row) => row.start === "program");
const row = (path: string): Row => {
  const found = ROWS.find((one) => one.path === path);
  if (found === undefined) throw new Error(`${path} has no row`);
  return found;
};
const WRITTEN = launchers();
const inPlugin = (path: string): string => path.replace(/^payload\//, "");
// `bash <script>` takes the first bash on the caller's path, and a hook's own line takes /bin/bash: both must answer alike.
const BASHES = ["/bin/bash", "/opt/homebrew/bin/bash", "/usr/local/bin/bash"].filter((path) => existsSync(path));

// The program a launcher starts here: it says what it was handed, and does what DO asks.
const PROGRAM = `import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { spawn } from "node:child_process";
const e = process.env;
const words = process.argv.slice(2);
if (words.length === 0) process.exit(99);
if (e.DO === "die") throw new Error("it dies as it starts");
if (e.DO === "killed") process.kill(process.pid, "SIGKILL");
if (e.DO === "hang") {
  const held = spawn("/bin/sleep", ["300"], { stdio: "inherit" });
  writeFileSync(e.SAW ?? "/dev/null", \`\${process.pid} \${held.pid}\`);
  setInterval(() => {}, 1000);
} else if (e.DO === "wait") {
  process.on("SIGTERM", () => { console.log("heard TERM"); process.exit(Number(e.CODE ?? 0)); });
  writeFileSync(e.SAW ?? "/dev/null", String(process.pid));
  setInterval(() => {}, 1000);
} else {
  const stdin = e.DO === "deaf" ? "" : readFileSync(0, "latin1");
  for (let i = 0; e.DO === "late" && !existsSync(e.SAW ?? "") && i < 400; i += 1) Bun.sleepSync(25);
  console.log(JSON.stringify({ words, stdin, env: e, word: "one" }));
  process.exit(Number(e.CODE ?? 0));
}
`;
interface Said {
  readonly words: readonly string[];
  readonly stdin: string;
  readonly env: Readonly<Record<string, string>>;
  readonly word: string;
}
const said = (a: Answer): Said => JSON.parse(a.out) as Said;

// A box whose plugin is laid out as an install is, with every launcher in its script's place.
function install(bun: "real" | "none" | "script" = "real", script = ""): Box {
  const b = box(bun, script);
  put(join(b.plugin, "ts/main.ts"), PROGRAM);
  for (const [path, text] of WRITTEN) put(join(b.plugin, inPlugin(path)), text, 0o755);
  return b;
}

interface Call {
  readonly args?: readonly string[];
  readonly input?: string;
  readonly env?: Readonly<Record<string, string>>;
  readonly bash?: string;
}
interface Ended extends Answer {
  readonly signal: string | null;
  readonly took: number;
}
function command(b: Box, script: string, c: Call): { readonly program: string; readonly words: readonly string[]; readonly options: { cwd: string; env: Record<string, string> } } {
  const path = script.startsWith("/") ? script : join(b.plugin, script);
  const args = c.args ?? [];
  return {
    ...(c.bash === undefined ? { program: path, words: args } : { program: c.bash, words: [path, ...args] }),
    options: { cwd: b.project, env: env(b, { CLAUDE_PROJECT_DIR: b.project, ...c.env }) },
  };
}
/** Calls a script to its end. */
function ask(b: Box, script: string, c: Call = {}): Answer {
  const { program, words, options } = command(b, script, c);
  const r = spawnSync(program, [...words], { ...options, input: c.input ?? "", encoding: "utf8", maxBuffer: 1 << 28 });
  return { code: r.status, out: r.stdout, err: r.stderr };
}
/** Starts a script; `done` waits until nothing holds its output any more. */
function begin(b: Box, script: string, c: Call = {}): { readonly pid: number; readonly done: Promise<Ended> } {
  const { program, words, options } = command(b, script, c);
  const began = Date.now();
  const p = spawn(program, [...words], options);
  let out = "";
  let err = "";
  p.stdout.on("data", (d: Buffer) => { out += d.toString(); });
  p.stderr.on("data", (d: Buffer) => { err += d.toString(); });
  p.stdin.on("error", () => {});
  p.stdin.end(c.input ?? "");
  const done = new Promise<Ended>((resolve) => {
    p.on("close", (code, signal) => { resolve({ code, out, err, signal, took: Date.now() - began }); });
  });
  if (p.pid === undefined) throw new Error("the launcher did not start");
  return { pid: p.pid, done };
}

const json = (value: object): string => JSON.stringify(value);
const line = (text: string): string => json({ hook_event_name: "PreToolUse", tool_name: "Bash", tool_input: { command: text } });
/** Every process below that one. */
const kin = (pid: string): readonly string[] => spawnSync("/bin/ps", ["-axo", "pid=,ppid="], { encoding: "utf8" }).stdout.split("\n")
  .map((one) => one.trim().split(/\s+/)).filter((one) => one[1] === pid).flatMap((one) => [one[0] ?? "", ...kin(one[0] ?? "")]);
const gone = (pid: string): boolean => spawnSync("/bin/kill", ["-0", pid]).status !== 0;

// A call each refusing script refuses when its library is missing.
const REFUSED: readonly { readonly script: string; readonly name: string; readonly input: string }[] = [
  { script: "hooks/bash-walls.sh", name: "bash-walls", input: line("git push --force") },
  { script: "hooks/stop.sh", name: "stop", input: json({ hook_event_name: "Stop", stop_hook_active: false }) },
  { script: "hooks/stop.sh", name: "stop", input: json({ hook_event_name: "PreToolUse", tool_name: "TaskStop" }) },
  { script: "hooks/dispatch-preflight.sh", name: "dispatch-preflight", input: json({ hook_event_name: "PreToolUse", tool_name: "Agent", tool_input: {} }) },
  { script: "hooks/canonical-sdlc-governing-skill.sh", name: "canonical-sdlc-governing…|canonical-sdlc-governing-", input: json({ hook_event_name: "PreToolUse", tool_name: "Write", tool_input: { file_path: "/x/a.md" } }) },
  { script: "hooks/permission-answer.sh", name: "permission-answer", input: json({ hook_event_name: "PermissionRequest", tool_name: "Bash" }) },
];
function refused(a: Answer, name: string, why: RegExp): void {
  const lines = a.err.split("\n").filter((one) => one.startsWith("bionic: "));
  expect({ code: a.code, lines: lines.length }).toEqual({ code: 2, lines: 2 });
  expect(lines[0]).toMatch(new RegExp(`^bionic: load refused — (${name}).* cannot load the bionic library \\(run /bionic:doctor\\)$`));
  expect(lines[1]).toMatch(why);
}

describe("MISSING — a program that cannot start, or that dies, never opens a wall", () => {
  const sound = install();
  const LATE = /had not answered when the time was up/;
  const cut = (size: number) => (): { readonly b: Box } => {
    const b = install();
    const program = built(b);
    writeFileSync(program, readFileSync(program).subarray(0, size));
    return { b };
  };

  // Each way the program can fail to answer, and what the person is then told.
  const broken: readonly { readonly name: string; readonly why: RegExp; readonly make: () => { readonly b: Box; readonly more?: Readonly<Record<string, string>> } }[] = [
    { name: "there is no Bun and no program", why: /Bun \S+ is not at .*\/bionic:setup/, make: () => ({ b: install("none") }) },
    { name: "the source does not compile", why: /did not build: .*error.*\/bionic:setup/, make: () => {
      const b = install();
      put(join(b.plugin, "ts/main.ts"), "}\n");
      return { b };
    } },
    { name: "the plugin has no source", why: /its source is in none of /, make: () => {
      const b = install();
      rmSync(join(b.plugin, "ts/main.ts"));
      return { b };
    } },
    { name: "the built program is empty", why: /is cut short .*\/bionic:setup/, make: cut(0) },
    { name: "the built program is cut to three bytes", why: /is cut short .*\/bionic:setup/, make: cut(3) },
    { name: "the built program is cut to a page", why: /it ended with \d+, which is no answer.*\/bionic:setup/, make: cut(4096) },
    { name: "the built program is cut to a megabyte", why: /it ended with \d+, which is no answer.*\/bionic:setup/, make: cut(1_000_000) },
    { name: "the built program lacks its last thousand bytes", why: /it ended with \d+, which is no answer.*\/bionic:setup/, make: cut(-1000) },
    { name: "a folder stands in the program's place", why: /is cut short .*\/bionic:setup/, make: () => {
      const b = install();
      mkdirSync(built(b, 'build_place "$P"'), { recursive: true });
      return { b };
    } },
    { name: "it dies as it starts", why: /it ended with 1, which is no answer/, make: () => ({ b: sound, more: { DO: "die" } }) },
    { name: "it breaks and ends with 99", why: /it ended with 99, which is no answer/, make: () => ({ b: sound, more: { CODE: "99" } }) },
    { name: "it is killed", why: /it ended with 137, which is no answer/, make: () => ({ b: sound, more: { DO: "killed" } }) },
  ];

  test.each(broken)("$name: what the walls refuse is still refused, and the repairs pass", ({ why, make }) => {
    const { b, more = {} } = make();
    const root = realpathSync(b.plugin);
    const passes = [
      "claude plugin update bionic@bionic", "claude plugin install bionic@bionic", `bash ${root}/scripts/doctor.sh`, `bash ${root}/scripts/setup.sh`,
      `printf 'y\\n' | bash ${root}/scripts/setup.sh --only tool:bun`,
    ];
    const stopped = [
      ...passes.map((one) => `${one}; git push`), `printf 'y\\n' | bash ${root}/scripts/setup.sh --all`, `printf 'y\\n' | bash ${root}/scripts/setup.sh --only tool:jq`,
      "printf 'y\\n' | bash /elsewhere/scripts/setup.sh --only tool:bun", `bash ${root}/scripts/setup.sh --only tool:bun`,
    ];
    for (const bash of BASHES) {
      for (const { script, name, input } of REFUSED) refused(ask(b, script, { input, env: more, bash }), name, why);
      for (const one of passes) expect({ one, code: ask(b, "hooks/bash-walls.sh", { input: line(one), env: more, bash }).code }).toEqual({ one, code: 0 });
      for (const one of stopped) refused(ask(b, "hooks/bash-walls.sh", { input: line(one), env: more, bash }), "bash-walls", why);
      // A turn can still end.
      expect(ask(b, "hooks/stop.sh", { input: json({ hook_event_name: "Stop", stop_hook_active: true }), env: more, bash }).code).toBe(0);
      // A script that steps aside does so, and says why.
      const aside = ask(b, "hooks/session-start.sh", { input: "{}", env: more, bash });
      expect(aside.code).toBe(0);
      expect(aside.err).toMatch(/session-start: library context\.sh not found at .* — hook stepping aside; run \/bionic:doctor\n/);
      expect(aside.err).toMatch(why);
    }
  });

  test("a script whose lines come to their end refuses, whatever its caller exported", () => {
    const b = install("none");
    const git = (...words: readonly string[]): void => {
      const a = spawnSync("git", ["-c", "user.name=a", "-c", "user.email=a@b", ...words], { cwd: b.project, env: env(b), encoding: "utf8" });
      expect({ words, code: a.status, err: a.stderr }).toEqual({ words, code: 0, err: "" });
    };
    git("init", "-q");
    git("commit", "-q", "--allow-empty", "-m", "one");
    // This script has no library to miss: with a revision that is there its lines find nothing wrong.
    const ended = ask(b, "scripts/readings.sh", { args: ["HEAD"] });
    expect(ended).toMatchObject({ code: 2, out: "" });
    expect(ended.err).toMatch(/^bionic: scripts\/readings\.sh was answered without its program: Bun .*\n$/);
    // One that lets a call go before it looks for its library has nothing to say of it.
    expect(ask(b, "hooks/opening-line.sh", { input: "{}", env: { BIONIC_LIB_MISSING: "x" } })).toEqual({ code: 0, out: "", err: "" });
  });

  test("the doctor says what is wrong in its own words and in the launcher's", () => {
    const a = ask(install("none"), "scripts/doctor.sh");
    expect(a.code).toBe(2);
    expect(a.err).toMatch(/^doctor\.sh: cannot find \S.*\/lib\/detect\.sh — the payload looks incomplete\.\n .*\nbionic: scripts\/doctor\.sh was answered without its program: Bun .*\n$/);
  });

  // What turns each script's lines before its library: a call for each way through them.
  const hook = (value: object): Call => ({ input: json(value) });
  const ENGAGED = { env: { CLAUDE_CODE_SESSION_ID: "s" } };
  const asked: Readonly<Record<string, readonly Call[]>> = {
    "hooks/bash-walls.sh": [{}, { input: "no json" }, { input: line("ls") }, { input: `${line("claude plugin update bionic@bionic")}\n\n` }, { input: line("ls"), env: { BIONIC_WALL_VERBOSE: "1" } }, { input: line("ls"), env: { PATH: "/bin" } }],
    "hooks/canonical-sdlc-governing-skill.sh": [{}, { input: "no json" }, hook({ tool_name: "Read" }), hook({ tool_name: "Edit", tool_input: { file_path: "/x" } }), hook({ tool_name: "Edit", tool_input: {} })],
    "hooks/dispatch-preflight.sh": [{}, { input: "no json" }, { args: ["--admitted-before-approval"] }, hook({ tool_name: "Agent" }), hook({ tool_name: "Bash" }),
      hook({ tool_name: "SendMessage", agent_id: "a1", tool_input: { to: "main", message: "m" } }), hook({ tool_name: "SendMessage", tool_input: { to: "T1", message: "two\nlines" } })],
    "hooks/engage.sh": [{}, { args: ["--root"] }, { args: ["--root", "/none such"], ...ENGAGED }, { args: ["--root", "/"], ...ENGAGED }, { args: ["--root", "/"] },
      hook({ hook_event_name: "PreToolUse", tool_name: "Skill", tool_input: { skill: "bionic:canonical-sdlc" } }), hook({ hook_event_name: "UserPromptExpansion", command_name: "/canonical-sdlc" }), hook({ hook_event_name: "UserPromptExpansion", command_name: "other" })],
    "hooks/execution-recorder.sh": [{}, hook({ tool_name: "Bash", tool_input: { command: "ls" } }), hook({ tool_name: "Bash", tool_input: { command: "git commit" } }), hook({ tool_name: "Agent", tool_use_id: "u", tool_response: { agentId: "a" } }),
      { ...hook({ hook_event_name: "SubagentStart", agent_id: "a" }), args: ["build"] }, { ...hook({ tool_name: "Agent" }), args: ["build"] }],
    "hooks/opening-line.sh": [{}, hook({ hook_event_name: "UserPromptExpansion", command_name: "canonical-sdlc" }), hook({ hook_event_name: "Stop" })],
    "hooks/permission-answer.sh": [{}, hook({ tool_name: "Bash" }), { input: "x", env: { PATH: "/bin" } }],
    "hooks/preflight-probe.sh": [{}, { args: ["--read"] }, { args: ["--read", "/none"] }, { args: ["--read", "attest"] }, { args: ["--read", "bare"] }],
    "hooks/ruling-push.sh": [{}, ENGAGED],
    "hooks/session-poker.sh": [{}, { args: ["tick"] }, { args: ["fill", "a b"], input: "left alone\n" }],
    "hooks/session-start.sh": [{}, hook({ source: "startup" })],
    "hooks/session-sweeper.sh": [{}, { args: ["verdict"] }, { args: ["ack"] }, { args: ["ack", "a", "--by", "x"] }, { args: ["none"] }],
    "hooks/stop-check.sh": [{}, { args: ["-x"] }, { args: ["a"] }, { args: ["a", "--progress"] }],
    "hooks/stop-orders.sh": [{}, { args: ["order", "a"] }, { args: ["order"] }, { args: ["standdown", "x"] }],
    "hooks/stop.sh": [{}, { input: "no json" }, hook({ hook_event_name: "Stop", stop_hook_active: false }), hook({ hook_event_name: "Stop", stop_hook_active: true }), hook({ hook_event_name: "Stop" }),
      hook({ hook_event_name: "PreToolUse", tool_name: "Bash" }), hook({ hook_event_name: "SubagentStop" }), hook({ hook_event_name: "SubagentStop", agent_id: "a", stop_hook_active: false })],
    "hooks/watch-witness.sh": [{}, { args: ["/none", "/r", "s", "1", "2"] }],
    "hooks/watch.sh": [{}, hook({ hook_event_name: "Stop" }), { env: { PATH: "/bin" } }],
    "scripts/booked.sh": [{}, { args: ["--", "exit 0"] }],
    "scripts/close-out.sh": [{}, { args: ["a.plan.md", "check"] }],
    "scripts/doctor.sh": [{}, { args: ["--other"] }, { env: { BIONIC_DOCTOR_ONLY: "NONE" } }],
    "scripts/one-reader-check.sh": [{}, { args: ["."] }, { args: ["tree"] }],
    "scripts/reader.sh": [{}, { args: ["a.plan.md", "step"] }],
    "scripts/readings.sh": [{}, { args: ["no-such-revision"] }],
    "scripts/spawn-worktree.sh": [{}, { args: ["ready"] }],
    "scripts/version.sh": [{}],
  };
  const WHY = "was answered without its program: ";
  // The two installs in which a script finds no library: its folder is gone, and its loader alone is left.
  test.each(ROWS.map(({ path }) => ({ script: inPlugin(path), path })))("$script answers as the script itself does without its library", ({ script, path }) => {
    const calls = asked[script] ?? [];
    expect(calls.length).toBeGreaterThan(0);
    const old = recorded(path);
    const loader = recorded("payload/scripts/lib/loader.sh");
    const b = install("none");
    put(join(b.project, "attest"), "version=2\n# a comment\nhost=x\n");
    put(join(b.project, "bare"), "host=x\n");
    mkdirSync(join(b.project, "tree/hooks"), { recursive: true });
    mkdirSync(join(b.project, "tree/payload/scripts"), { recursive: true });
    const lib = join(b.plugin, "scripts/lib");
    // Bash names the line of the file it runs, and the launcher's lines are others.
    const said = (bash: string): readonly Answer[] =>
      calls.map((call) => ask(b, script, { ...call, bash })).map((a) => ({ ...a, err: a.err.replaceAll(/: line \d+: /g, ": line N: ") }));
    let spoke = 0;
    for (const bash of BASHES) {
      for (const loads of [false, true]) {
        rmSync(lib, { recursive: true, force: true });
        if (loads) put(join(lib, "loader.sh"), loader);
        put(join(b.plugin, script), old, 0o755);
        const wanted = said(bash);
        put(join(b.plugin, script), WRITTEN.get(path) ?? "", 0o755);
        if (loads) for (const shared of SHARED.keys()) put(join(b.plugin, inPlugin(shared)), WRITTEN.get(shared) ?? "");
        const given = said(bash);
        const bare = given.map((a) => ({ ...a, err: a.err.split("\n").filter((one) => !one.includes(WHY)).join("\n") }));
        expect({ bash, loads, answers: bare }).toEqual({ bash, loads, answers: [...wanted] });
        // Where the script fails and the launchers' shared file is there, the person is told what is wrong, once.
        if (loads) for (const [i, a] of given.entries()) if (a.code !== 0) expect({ call: calls[i], whys: a.err.split(WHY).length - 1 }).toEqual({ call: calls[i], whys: 1 });
        spoke += wanted.filter((a) => a.code !== 0 || a.err !== "" || a.out !== "").length;
      }
    }
    if (!["hooks/opening-line.sh", "hooks/ruling-push.sh"].includes(script)) expect(spoke).toBeGreaterThan(0);
  });

  test("the monitor's own call idles where there is no program, as its script does, and a signal ends it", async () => {
    const relay = begin(install("none"), "hooks/watch.sh", { args: ["--relay"] });
    // The idling sleep outlives a killed shell, as it does today, and holds the output: it is found by its parent.
    await until("the call idles", () => kin(String(relay.pid)).length > 1);
    const below = kin(String(relay.pid));
    process.kill(relay.pid, "SIGTERM");
    await until("the idling shell is gone", () => gone(below[0] ?? ""));
    for (const pid of below) spawnSync("/bin/kill", ["-9", pid]);
    expect(await relay.done).toMatchObject({ signal: "SIGTERM", out: "" });
  });

  test("a shared file that is damaged leaves every wall shut", () => {
    const b = install();
    built(b);
    const file = join(b.plugin, "scripts/lib/loader.sh");
    const whole = readFileSync(file, "utf8");
    for (const size of [0, 1, ...Array.from({ length: 24 }, (_, i) => Math.floor((whole.length * (i + 1)) / 25))]) {
      writeFileSync(file, whole.slice(0, size));
      for (const bash of BASHES) for (const { script, input } of REFUSED) expect({ size, script, bash, code: ask(b, script, { input, bash }).code }).toEqual({ size, script, bash, code: 2 });
    }
    writeFileSync(file, whole);
    expect(ask(b, "hooks/stop.sh", { input: "{}" }).code).toBe(0);
    writeFileSync(join(b.plugin, "scripts/lib/build.sh"), "build_program() {\n");
    for (const { script, name, input } of REFUSED) refused(ask(b, script, { input }), name, /build\.sh cannot be read/);
  });

  test("a program that hangs, and a build that never comes, are answered before the host's limit, and nothing is left running", async () => {
    built(sound);
    const calls = REFUSED.filter(({ script }) => script !== "hooks/bash-walls.sh" && script !== "hooks/dispatch-preflight.sh");
    const waiting = install();
    // A virus scanner reads a new script before its first start, which is no part of the wait measured here.
    for (const { script } of calls) ask(waiting, script);
    rmSync(programs(waiting), { recursive: true });
    // The lock of a holder that lives is waited for.
    put(join(lock(waiting), "pid"), `${String(process.pid)}\n`);
    const saw = join(sound.dir, "saw");
    const hung = calls.map(({ script, input }, i) => begin(sound, script, { input, env: { DO: "hang", SAW: `${saw}${String(i)}` } }).done);
    const kept = calls.map(({ script, input }) => begin(waiting, script, { input }).done);
    for (const [i, a] of [...await Promise.all(hung), ...await Promise.all(kept)].entries()) {
      refused(a, calls[i % calls.length]?.name ?? "", LATE);
      expect(a.took).toBeGreaterThan(5500);
      expect(a.took).toBeLessThan(9800);
    }
    for (const i of calls.keys()) for (const pid of readFileSync(`${saw}${String(i)}`, "utf8").split(" ")) expect(gone(pid)).toBe(true);
    // A caller's lower limit is the launcher's too.
    const low = await Promise.all(REFUSED.map(({ script, input }) => begin(sound, script, { input, env: { DO: "hang", BIONIC_DEADLINE_S: "1" } }).done));
    for (const [i, a] of low.entries()) {
      refused(a, REFUSED[i]?.name ?? "", LATE);
      expect(a.took).toBeLessThan(5000);
    }
  });

  test("where the system refuses the program a process group, one that hangs still ends in time, and an answered call is not held", async () => {
    // Bash goes on without a group when the system refuses it one, which leaves the program where a shell with no job control does.
    const [b, waiting] = [install(), install()];
    built(b);
    put(join(lock(waiting), "pid"), `${String(process.pid)}\n`);
    for (const { plugin } of [b, waiting]) {
      const step = join(plugin, "scripts/lib/loader.sh");
      const whole = readFileSync(step, "utf8");
      expect(whole.split("    set -m\n")).toHaveLength(2);
      writeFileSync(step, whole.replace("    set -m\n", ""));
    }
    const bin = join(b.dir, "bin");
    const clocks = join(b.dir, "clocks");
    put(join(bin, "sleep"), `#!/bin/bash\necho $$ >> "${clocks}"\nexec /bin/sleep "$@"\n`, 0o755);
    const PATH = `${bin}:/usr/bin:/bin`;
    const { script, name, input } = REFUSED[1] ?? { script: "", name: "", input: "" };
    expect(script).toBe("hooks/stop.sh");
    for (const bash of BASHES) {
      const saw = join(b.dir, `groupless${bash.replaceAll("/", "-")}`);
      const hung = begin(b, script, { bash, input, env: { PATH, DO: "hang", SAW: saw } });
      await until("the program hangs", () => existsSync(saw) && readFileSync(saw, "utf8") !== "");
      const [pid = "", held = ""] = readFileSync(saw, "utf8").split(" ");
      const group = spawnSync("/bin/ps", ["-o", "pgid=", "-p", pid], { encoding: "utf8" }).stdout.trim();
      expect(group).toMatch(/^\d+$/);
      expect(group).not.toBe(pid);
      // One that still waits for a build is several processes deep, and has none of the program's.
      const kept = begin(waiting, script, { bash, input });
      await until("it waits for the build", () => kin(String(kept.pid)).length > 3);
      const below = kin(String(kept.pid));
      const left = setTimeout(() => { for (const one of [pid, held, ...below]) spawnSync("/bin/kill", ["-9", one]); }, 12_000);
      const a = await hung.done;
      expect(a.took).toBeLessThan(9800);
      refused(a, name, LATE);
      const late = await kept.done;
      clearTimeout(left);
      expect(late.took).toBeLessThan(9800);
      refused(late, name, LATE);
      for (const one of [pid, held, ...below]) await until(`${one} is gone`, () => gone(one));

      rmSync(clocks, { force: true });
      const answered = await begin(b, script, { bash, input, env: { PATH, DO: "late", SAW: clocks } }).done;
      expect({ code: answered.code, err: answered.err }).toEqual({ code: 0, err: "" });
      const clock = readFileSync(clocks, "utf8").trim();
      expect(clock).toMatch(/^\d+$/);
      expect(answered.took).toBeLessThan(5500);
      await until("the clock is gone", () => gone(clock));
    }
  });

  test("the program is handed the time left, a second less than the launcher keeps", () => {
    built(sound);
    const left = (b: Box, script: string, c: Call = { input: "{}" }): string | undefined => said(ask(b, script, c)).env["BIONIC_DEADLINE_S"];
    // What the start itself took may be gone from it, and no more.
    const near = (whole: number, script: string, limit?: string): void => {
      const began = Date.now();
      const value = Number(left(sound, script, limit === undefined ? {} : { env: { BIONIC_DEADLINE_S: limit } }));
      expect({ script, limit, value, late: value > whole || value < whole - Math.ceil((Date.now() - began) / 1000) }).toEqual({ script, limit, value, late: false });
    };
    near(56, "hooks/bash-walls.sh");
    near(21, "hooks/dispatch-preflight.sh");
    near(6, "hooks/stop.sh");
    near(86396, "hooks/watch.sh");
    near(4, "hooks/stop.sh", "4");
    for (const odd of ["0", "", "x", "08", "99999", "123456789012345678901234567890"]) near(6, "hooks/stop.sh", odd);
    near(8, "hooks/dispatch-preflight.sh", "08");
    // What a build took is gone from it.
    const slow = install("script", `sleep 3; exec "${process.execPath}" "$@"`);
    expect(Number(left(slow, "hooks/bash-walls.sh"))).toBeLessThanOrEqual(53);
    // A call the host did not register has no limit, and is told of none.
    expect(left(sound, "hooks/session-poker.sh", { args: ["tick"] })).toBeUndefined();
    expect(left(sound, "hooks/watch.sh", { args: ["--relay"] })).toBeUndefined();
    expect(left(sound, "hooks/watch.sh", { args: ["--relay"], env: { BIONIC_DEADLINE_S: "3" } })).toBe("3");
  });

  test("with no build in place, the monitor, the watcher and a wall started at once yield one build and three answers", async () => {
    const log = join(ROOT, "count-doors");
    const b = install("script", `echo built >> "${log}"; exec "${process.execPath}" "$@"`);
    const answers = await Promise.all([
      begin(b, "hooks/watch.sh", { args: ["--relay"] }).done, begin(b, "hooks/watch.sh", { input: "{}" }).done, begin(b, "hooks/bash-walls.sh", { input: line("ls") }).done,
    ]);
    expect(answers.map((a) => [a.code, a.err, said(a).words[0]])).toEqual([[0, "", "hooks/watch.sh"], [0, "", "hooks/watch.sh"], [0, "", "hooks/bash-walls.sh"]]);
    expect(readFileSync(log, "utf8")).toBe("built\n");
    expect(builds(b)).toHaveLength(1);
  });

  test("a build lock a killed builder left is taken over by the next call", () => {
    const b = install();
    put(join(lock(b), "pid"), `${String(spawnSync("/usr/bin/true").pid)}\n`);
    expect(ask(b, "hooks/bash-walls.sh", { input: line("ls") })).toMatchObject({ code: 0, err: "" });
    expect(builds(b)).toHaveLength(1);
  });

  test("setup's build over a cut-short one leaves a working program", () => {
    const { b } = cut(500_000)();
    const input = line("git push");
    expect(ask(b, "hooks/bash-walls.sh", { input }).code).toBe(2);
    built(b, 'build_program "$P" again');
    expect(ask(b, "hooks/bash-walls.sh", { input })).toMatchObject({ code: 0, err: "" });
  });

  test("a project's bunfig.toml and .env reach neither the build nor the program", () => {
    const b = install();
    const witness = join(b.dir, "witness");
    plant(b.project, "bunfig.toml", witness);
    plant(join(b.dir, "person"), ".bunfig.toml", witness);
    // First the call that builds, then one that finds the program.
    for (const script of ["hooks/bash-walls.sh", "hooks/stop.sh"]) {
      const a = ask(b, script, { input: "{}" });
      expect({ code: a.code, planted: said(a).env["FROM_PROJECT"] }).toEqual({ code: 0, planted: undefined });
    }
    expect(existsSync(witness)).toBe(false);
  });

  test("a call that asks Bun to be Bun, or hands it options, still runs bionic", () => {
    const program = built(sound);
    const evil = join(sound.dir, "evil.js");
    put(evil, 'console.log("evil");\n');
    for (const one of ROWS) {
      const heard = said(ask(sound, inPlugin(one.path), { env: { BUN_BE_BUN: "1", BUN_OPTIONS: `--preload=${evil}` } }));
      expect([heard.words[0], heard.env["BUN_BE_BUN"], heard.env["BUN_OPTIONS"]]).toEqual([inPlugin(one.path), undefined, undefined]);
    }
    // It bites where nothing clears it.
    expect(spawnSync(program, ["--version"], { env: { BUN_BE_BUN: "1" }, encoding: "utf8" }).stdout.trim()).toBe(Bun.version);
  });
});

describe("LAUNCH — neither side sees the launcher", () => {
  const b = install();

  test("the program is told its script, the $0 it was run by, its bash and its parent, then the arguments as they came", () => {
    built(b);
    const words = ["", "two words", "-n", "*", "é\n", "$x`y`\\"];
    for (const one of ROWS) {
      const script = inPlugin(one.path);
      expect(said(ask(b, script, { args: words })).words).toEqual([script, join(b.plugin, script), "3.2", String(process.pid), ...words]);
      for (const bash of BASHES) {
        const version = spawnSync(bash, ["-c", 'printf "%s.%s" "${BASH_VERSINFO[0]}" "${BASH_VERSINFO[1]}"'], { encoding: "utf8" }).stdout;
        expect(said(ask(b, script, { bash })).words).toEqual([script, join(b.plugin, script), version, String(process.pid)]);
      }
    }
    // Run by a name with no folder in it, and by a relative one.
    for (const [cwd, name, script] of [["hooks", "stop.sh", "hooks/stop.sh"], ["ts", "../scripts/version.sh", "scripts/version.sh"]] as const) {
      const a = spawnSync("/bin/bash", [name], { cwd: join(b.plugin, cwd), env: env(b), input: "{}", encoding: "utf8" });
      expect(said({ code: a.status, out: a.stdout, err: a.stderr }).words.slice(0, 2)).toEqual([script, name]);
    }
  });

  test("the input reaches the program as it came, whatever its length and end", () => {
    built(b);
    for (const input of ["", "\n", "{}", "{}\n\n\n", "é\u{1f600} \\ % \t\r\n", "x".repeat(3_000_000)]) {
      for (const script of ["hooks/bash-walls.sh", "hooks/session-poker.sh"]) {
        const heard = Buffer.from(said(ask(b, script, { input })).stdin, "latin1").toString("utf8");
        expect({ script, length: heard.length, same: heard === input }).toEqual({ script, length: input.length, same: true });
      }
    }
    // A program that reads none of it is not held up.
    expect(ask(b, "hooks/stop.sh", { input: "x".repeat(3_000_000), env: { DO: "deaf" } })).toMatchObject({ code: 0, err: "" });
  });

  test("the caller's variables reach the program unchanged, whatever they are named", () => {
    built(b);
    const OWN = /^(BIONIC_DEADLINE_S|PATH|HOME|BIONIC_CLAUDE_HOME|CDPATH|IFS|LC_ALL|TMPDIR|BUN_\w+|_(launch|LAUNCH|rp)_\w+)$/;
    const names = [...new Set([...[...WRITTEN.values()].join("\n").matchAll(/(?:^|[\s;{(])(?:local |export )?([A-Za-z_]\w*)=/gm)].map((one) => one[1] ?? ""))].filter((name) => !OWN.test(name));
    for (const name of ["rc", "plugin", "place", "BUILD_FLAGS", "BUILD_PLACE", "BIONIC_LIB", "BIONIC_LIB_WANT", "_bl_dir"]) expect(names).toContain(name);
    const planted = Object.fromEntries(names.map((name) => [name, `was ${name}`]));
    for (const one of ROWS) {
      const heard = said(ask(b, inPlugin(one.path), { env: planted })).env;
      expect(Object.fromEntries(names.map((name) => [name, heard[name]]))).toEqual(planted);
      expect(Object.keys(heard).filter((name) => /launch/i.test(name))).toEqual([]);
    }
  });

  test("a code the script may end with is handed on, and any other is the program's failure", () => {
    built(b);
    for (const one of ROWS) {
      const script = inPlugin(one.path);
      const listed = /^\d/.test(one.codes);
      const ends = (code: number): Answer => ask(b, script, { env: { CODE: String(code) } });
      for (const code of listed ? one.codes.split(" ").map(Number) : [0, 1, 2, 3, 75, 127, 141]) expect(ends(code)).toMatchObject({ code, err: "" });
      // The script's own answer says what is wrong, or is silent where the script lets the call go.
      for (const code of one.codes === "command" ? [] : listed ? [1, 3, 99, 127, 137] : [99, 126, 137]) {
        const a = ends(code);
        expect({ script, code, own: a.err.includes(`${script} was answered without its program: it ended with ${String(code)},`) || (a.code === 0 && a.err === "") }).toEqual({ script, code, own: true });
      }
    }
  });

  test("a wrapped command's own code is handed on, unless the program behind the wrapper cannot start", () => {
    built(b);
    const call = { args: ["--", "x"] };
    for (const code of [99, 126, 137, 143, 255]) expect(ask(b, "scripts/booked.sh", { ...call, env: { CODE: String(code) } })).toMatchObject({ code, err: "" });
    const c = install();
    const program = built(c);
    writeFileSync(program, readFileSync(program).subarray(0, 1_000_000));
    const a = ask(c, "scripts/booked.sh", call);
    expect(a.code).toBe(2);
    expect(a.err).toContain("scripts/booked.sh was answered without its program");
  });

  test("a signal to the launcher reaches the program, and its ending is the launcher's", async () => {
    built(b);
    const saw = join(b.dir, "saw");
    const reads = async (): Promise<readonly string[]> => {
      await until("the program has started", () => existsSync(saw) && readFileSync(saw, "utf8") !== "");
      return readFileSync(saw, "utf8").split(" ");
    };
    for (const script of ["hooks/stop.sh", "hooks/session-poker.sh", "scripts/booked.sh"]) {
      for (const bash of BASHES) {
        rmSync(saw, { force: true });
        const chosen = begin(b, script, { bash, env: { DO: "wait", CODE: "2", SAW: saw } });
        await reads();
        process.kill(chosen.pid, "SIGTERM");
        expect(await chosen.done).toMatchObject({ code: 2, out: "heard TERM\n", err: "", signal: null });
        rmSync(saw);
        const struck = begin(b, script, { bash, env: { DO: "hang", SAW: saw } });
        const [pid = "", held = ""] = await reads();
        process.kill(struck.pid, "SIGTERM");
        await until("the program is gone", () => gone(pid));
        spawnSync("/bin/kill", ["-9", held]);
        expect(await struck.done).toMatchObject({ err: "", ...(script === "scripts/booked.sh" ? { code: 143 } : { signal: "SIGTERM" }) });
      }
    }
  });

  test("a call that is answered leaves nothing running", async () => {
    built(b);
    // The launcher's clock is a sleep: this one writes down its number.
    const bin = join(b.dir, "bin");
    const log = join(b.dir, "clocks");
    put(join(bin, "sleep"), `#!/bin/bash\necho $$ >> "${log}"\nexec /bin/sleep "$@"\n`, 0o755);
    for (const bash of BASHES) {
      for (const script of ["hooks/bash-walls.sh", "hooks/watch.sh"]) {
        rmSync(log, { force: true });
        // The program answers once the clock is running.
        expect(ask(b, script, { bash, input: "{}", env: { PATH: `${bin}:/usr/bin:/bin`, DO: "late", SAW: log } }).code).toBe(0);
        const clock = readFileSync(log, "utf8").trim();
        expect(clock).toMatch(/^\d+$/);
        await until(`the clock of ${script} is gone`, () => gone(clock));
      }
    }
  });

  test("the program can be interrupted, under either bash", () => {
    const c = install();
    put(join(c.plugin, "ts/main.ts"), 'process.kill(process.pid, "SIGINT"); setTimeout(() => { process.exit(3); }, 1000);\n');
    built(c);
    for (const script of ["scripts/doctor.sh", "hooks/watch.sh"]) for (const bash of BASHES) expect({ script, bash, slept: ask(c, script, { bash }).code === 3 }).toEqual({ script, bash, slept: false });
  });

  test("a hook that stands alone finds the program where its script found its library: the marketplace's folder, then the newest in the cache", () => {
    const c = install();
    rmSync(join(c.plugin, "ts/main.ts"));
    const plugins = join(c.dir, "plugins");
    put(join(plugins, "installed_plugins.json"), json({ plugins: { "bionic@fork": [] } }));
    put(join(plugins, "known_marketplaces.json"), json({ fork: { source: { path: join(c.dir, "market") } } }));
    const lay = (at: string): void => {
      put(join(at, "scripts/lib/loader.sh"), "exit 7\n");
      put(join(at, "scripts/lib/build.sh"), readFileSync(STEP, "utf8"));
      put(join(at, ".claude-plugin/plugin.json"), '{\n"version": "9.8.7"\n}\n');
      put(join(at, "ts/BUN"), readFileSync(PIN, "utf8"));
      put(join(at, "ts/main.ts"), PROGRAM.replace('word: "one"', `word: ${JSON.stringify(basename(at))}`));
    };
    const more = { BIONIC_PLUGINS_DIR: plugins };
    const call = (): Answer => ask(c, "hooks/bash-walls.sh", { input: line("git push"), env: more });
    // An older version, whose library is shell and which holds no program, is named and not used.
    const [, want = ""] = /BIONIC_LIB_WANT="([^"]+)"/.exec(recorded("hooks/bash-walls.sh")) ?? [];
    expect(want).toContain("context.sh");
    for (const name of ["loader.sh", ...want.split(" ")]) put(join(plugins, "cache/fork/bionic/2.15.1/scripts/lib", name), "exit 7\n");
    refused(call(), "bash-walls", /its source is in none of .*cache\/fork\/bionic\/2\.15\.1\/scripts\/lib/);
    lay(join(plugins, "cache/fork/bionic/3.2.0"));
    lay(join(plugins, "cache/fork/bionic/3.10.0"));
    expect(said(call()).word).toBe("3.10.0");
    lay(join(c.dir, "market/payload"));
    expect(said(call()).word).toBe("payload");
    // A script that looks no further than its own folder does not find it.
    expect(ask(c, "scripts/version.sh", { env: more }).code).toBe(2);
  });

  test("in a checkout, where the hooks stand beside payload/, a launcher finds the same", () => {
    const c = box();
    const repo = join(c.dir, "repo");
    for (const [path, text] of WRITTEN) put(join(repo, path), text, 0o755);
    put(join(c.plugin, "ts/main.ts"), PROGRAM);
    renameSync(join(c.plugin, "ts"), join(repo, "payload/ts"));
    renameSync(join(c.plugin, ".claude-plugin"), join(repo, "payload/.claude-plugin"));
    symlinkSync("../hooks", join(repo, "payload/hooks"));
    for (const at of ["hooks/bash-walls.sh", "payload/hooks/bash-walls.sh", "payload/scripts/version.sh"]) {
      const a = ask(c, join(repo, at), { input: "{}" });
      expect({ code: a.code, words: said(a).words.slice(0, 2) }).toEqual({ code: 0, words: [inPlugin(at), join(repo, at)] });
    }
    expect(builds(c)).toHaveLength(1);
  });

  test("a writer's ruling is looked for by the shell alone, so a call with none starts no program", () => {
    built(b);
    const call = { input: "{}", env: { CLAUDE_CODE_SESSION_ID: "s" } };
    expect(ask(b, "hooks/ruling-push.sh", call)).toEqual({ code: 0, out: "", err: "" });
    put(join(b.project, ".bionic/tmp/ruling-pending-s.state"), "");
    expect(said(ask(b, "hooks/ruling-push.sh", call)).words[0]).toBe("hooks/ruling-push.sh");
  });
});

describe("TABLE — one row for each script, its words the script's own", () => {
  test("each written launcher holds its script's own lines up to its mark, whole, in order and once", () => {
    for (const one of ROWS) {
      const [, first = "", text = ""] = /^#!.*\n#.*\n([\s\S]*?)launch_door\(\) \{\n(?:# Setup's line .*\n_launch_root=.*\n.*tool:bun.*\n)?([\s\S]*?)\}\n_launch_script=/.exec(WRITTEN.get(one.path) ?? "") ?? [];
      const script = `\n${recorded(one.path)}`;
      const above = script.slice(0, script.indexOf(`\n${one.until}`) + 1);
      const early = one.early === "" ? 0 : above.indexOf(`\n${one.early}`) + 1;
      expect([one.path, first !== "", text.startsWith(one.early) && text !== ""]).toEqual([one.path, one.early !== "", true]);
      for (const [part, own] of [[above.slice(0, early), first], [above.slice(early), text]] as const) {
        const at = part.indexOf(own);
        expect([one.path, at >= 0]).toEqual([one.path, true]);
        // What is left out on either side says nothing to bash, and neither end of what is kept is such a line.
        expect(`${part.slice(0, at)}${part.slice(at + own.length)}`).toMatch(/^(\s*(#.*)?\n)*$/);
        if (own !== "") expect(own).toMatch(/^[^\s#][\s\S]*\n[^#\n]*[^\s#][^\n]*\n$|^[^\s#][^\n]*\n$/);
      }
    }
  });

  test("the walls' launcher alone carries setup's line for Bun, and a word the generator does not know is refused", () => {
    expect(ROWS.filter((one) => one.passes !== "").map((one) => [one.path, one.passes])).toEqual([["hooks/bash-walls.sh", "bun"]]);
    expect([...WRITTEN].filter(([, text]) => text.includes("tool:bun")).map(([path]) => path)).toEqual(["hooks/bash-walls.sh"]);
    const [stop, script] = [row("hooks/stop.sh"), recorded("hooks/stop.sh")];
    expect(launcher({ ...stop, passes: "bun" }, script, new Map())).toContain("--only tool:bun");
    expect(launcher(stop, script, new Map())).not.toContain("tool:bun");
    expect(() => launcher({ ...stop, passes: "jq" }, script, new Map())).toThrow("passes 'jq', which is no word for a call");
  });

  test("a mark that does not stand once in its script is refused by name", () => {
    const [push, script] = [row("hooks/ruling-push.sh"), recorded("hooks/ruling-push.sh")];
    expect(take(push, script).text).toStartWith(push.early);
    for (const mark of [push.early, push.until]) {
      expect(() => take(push, script.replaceAll(`\n${mark}`, "\n: "))).toThrow(`${push.path} has 0 lines that begin '${mark}', not one`);
      expect(() => take(push, `${script}${mark}\n`)).toThrow(`${push.path} has 2 lines that begin '${mark}', not one`);
    }
    expect(() => take({ ...push, until: "" }, script)).toThrow("has 0 lines that begin ''");
    expect(() => take({ ...push, early: push.until, until: push.early }, script)).toThrow("has no line of its own before");
  });

  test("no line of the recorded shell is kept by the table, the step or the generator", () => {
    const shell = new Set(filesAt(recordedCommit()).filter((path) => /^(hooks|payload)\/.*\.sh$/.test(path)).flatMap((path) => recorded(path).split("\n").map((one) => one.trim())));
    // A shorter line is any script's: a trap, a test for digits.
    const kept = (text: string): readonly string[] => text.split(/[\n\t]/).map((one) => one.trim()).filter((one) => one.length > 32 && shell.has(one));
    const ours = [TABLE, "tools/launchers/launch-step.sh", "tools/ts/launchers.ts"].map((path) => readFileSync(join(REPO, path), "utf8")).join("\n");
    expect(kept(ours)).toEqual([]);
    const copied = 'for _bl_f in $_bl_want; do [ -r "$1/$_bl_f" ] || return 1; done';
    expect(kept(`${ours}\n  ${copied}\n`)).toEqual([copied]);
  });

  test("every script that is started has a row; setup and the remover have none, and a workshop tool's is not written here", () => {
    const shipped = filesAt(recordedCommit()).filter((path) => /^(hooks|payload\/scripts)\/[^/]+\.sh$/.test(path));
    expect(shipped).toHaveLength(27);
    expect(ROWS.map((one) => one.path)).toEqual(shipped.filter((path) => !/\/(setup|remove)\.sh$/.test(path)));
    const tools = DOORS.filter((one) => one.start !== "program").map((one) => [one.path, one.start]);
    expect(tools).toEqual([
      ["agents-src/render.sh", "tools/ts/render.ts"], ["tests/lib/lint.sh", "tools/ts/lint.ts"], ["tests/lib/release-check.sh", "tools/ts/release-check.ts"], ["tests/run.sh", "tools/ts/run.ts"],
    ]);
    expect([...WRITTEN.keys()].sort()).toEqual([...ROWS.map((one) => one.path), ...SHARED.keys()].sort());
  });

  test("a script that refuses without its library ends in a refusal whatever is left of it", () => {
    const closed = ROWS.filter((one) => /\bloader_fail_closed "/.test(WRITTEN.get(one.path) ?? ""));
    expect(closed.map((one) => one.path)).toEqual([...new Set(REFUSED.map((one) => one.script))].sort());
    for (const one of closed) expect([one.codes, one.after]).toEqual(["0 2", "2"]);
    for (const one of ROWS) if (/^\d/.test(one.codes)) expect(one.codes.split(" ")).toContain(one.after);
  });

  test("the written step holds the recorded loader's block and margin, and a mark or a source that is not there once is refused", () => {
    const [path, from, limits] = ["payload/scripts/lib/loader.sh", "tools/launchers/launch-step.sh", "payload/scripts/lib/ceilings.sh"];
    const block = (text: string): readonly string[] => text.match(/^# --- bionic-loader\/v2 BEGIN\n[\s\S]*?^# --- bionic-loader\/v2 END\n/gm) ?? [];
    const margin = (text: string): readonly string[] => text.match(/^(SC|_LAUNCH)_MARGIN_S=.*$/gm) ?? [];
    const [loader, ceilings, step, written] = [recorded(path), recorded(limits), readFileSync(join(REPO, from), "utf8"), WRITTEN.get(path) ?? ""];
    expect(block(loader)).toHaveLength(1);
    expect(block(loader)[0]).toContain("\nbionic_load() {\n");
    expect([block(step), block(written)]).toEqual([[], block(loader)]);
    const seconds = /^SC_MARGIN_S=(\d+)$/m.exec(ceilings)?.[1] ?? "none";
    expect([margin(step), margin(written)]).toEqual([[], [`_LAUNCH_MARGIN_S=${seconds}`]]);
    expect(margin(filled(step, loader, ceilings.replace(/^SC_MARGIN_S=/m, "$&1")))).toEqual([`_LAUNCH_MARGIN_S=1${seconds}`]);
    const [mark, kept] = ["# --- the recorded loader stands here\n", "# --- the recorded margin stands here\n"];
    // Nothing else of the step is changed.
    expect(written.replace(block(loader)[0] ?? "", mark).replace(`${margin(written)[0] ?? ""}\n`, kept)).toBe(step);
    const [begin, end, source] = ["# --- bionic-loader/v2 BEGIN\n", "# --- bionic-loader/v2 END\n", `SC_MARGIN_S=${seconds}\n`];
    const files = [step, loader, ceilings] as const;
    for (const [i, file, one] of [[0, from, mark], [0, from, kept], [1, path, begin], [1, path, end], [2, limits, source]] as const) {
      for (const [count, text] of [[0, files[i].replace(one, "")], [2, files[i] + one]] as const) {
        const [a, b, c] = files.map((was, at) => (at === i ? text : was));
        expect(() => filled(a ?? "", b ?? "", c ?? "")).toThrow(`${file} has ${String(count)} lines that begin '${one.trim().replace(/\d+$/, "")}', not one`);
      }
    }
    expect(() => filled(step, `${end}${loader.replace(end, "")}`, ceilings)).toThrow("ends its block before it begins");
    expect(() => filled(step, loader, ceilings.replace(source, "SC_MARGIN_S=few\n"))).toThrow("gives no number of seconds");
  });

  test("each registered call's limit is the registrations' own", () => {
    const hooks = readFileSync(join(REPO, "hooks/hooks.json"), "utf8");
    const limits = readLimits(hooks);
    expect([limits.get("hooks/bash-walls.sh")?.get(""), limits.get("hooks/execution-recorder.sh")?.get("build")]).toEqual([60, 10]);
    for (const [script, calls] of limits) for (const [args, limit] of calls) expect(WRITTEN.get(script)).toMatch(new RegExp(`'${args}'(\\|'[^']*')*\\) _launch_limit=${String(limit)} ;;`));
    expect(launcher(row("hooks/bash-walls.sh"), recorded("hooks/bash-walls.sh"), readLimits(hooks.replace('"timeout": 60', '"timeout": 30')))).toContain("_launch_limit=30");
  });

  test("the generator writes every file at its path, each launcher ready to run", () => {
    const to = join(ROOT, "written");
    writeAll(to);
    const files = tree(to).filter((path) => path.endsWith(".sh"));
    expect(files).toEqual([...WRITTEN.keys()].sort());
    for (const path of files) {
      expect(readFileSync(join(to, path), "utf8")).toBe(WRITTEN.get(path) ?? "");
      expect((statSync(join(to, path)).mode & 0o111) !== 0).toBe(!SHARED.has(path));
      for (const bash of BASHES) expect(spawnSync(bash, ["-n", join(to, path)], { encoding: "utf8" })).toMatchObject({ status: 0, stderr: "" });
    }
  });
});
