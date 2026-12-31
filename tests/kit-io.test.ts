// The kit's output, statuses and processes, held to bash itself: each case is a piece of shell and the same piece written
// with the kit, run under both versions of bash the scripts meet, and what each prints and ends with must be equal.
import "./preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { exit, setOptions, settle, trap, withOptions } from "../payload/ts/kit/codes.ts";
import { cap, thisShell } from "../payload/ts/kit/out.ts";
import { isAlive, random, run, sleep, startOf, unexport } from "../payload/ts/kit/proc.ts";
import { encode } from "../payload/ts/kit/text.ts";
import type { Answer, BashVersion, Said, Shell, Voice } from "../payload/ts/shapes.ts";

const ROOT = realpathSync(join(import.meta.dir, ".."));
const KIT = join(ROOT, "payload/ts/kit");
const TMP = realpathSync(mkdtempSync(join(tmpdir(), "kit-io-")));
afterAll(() => { rmSync(TMP, { recursive: true, force: true }); });
/** Enough for a file that starts many programs on a busy machine. */
const SLOW = 60_000;
// The folder a shell came from is told by the shell above it, and bash 3.2 forgets what it was told.
delete process.env["OLDPWD"];

/** Both versions of bash that run a script on this Mac. The later one may be missing; 3.2 is always here. */
const LATER = ["/opt/homebrew/bin/bash", "/usr/local/bin/bash"].find((path) => existsSync(path));
const BASHES: readonly (readonly [string, BashVersion])[] = [["/bin/bash", { major: 3, minor: 2 }], ...(LATER === undefined ? [] : [[LATER, { major: 5, minor: 3 }] as const])];

type State = Shell & Voice;
interface Heard {
  readonly out: string;
  readonly err: string;
  readonly rc: number;
}
/** A state whose streams are kept, standing in `folder`. */
function state(bash: BashVersion = { major: 3, minor: 2 }, folder = TMP): { readonly st: State; readonly heard: () => { readonly out: string; readonly err: string } } {
  let out = "";
  let err = "";
  const base = thisShell();
  const st: State = {
    ...base, bash, PWD: folder, env: { ...base.env, PWD: folder },
    out: (text) => { out += text; }, err: (text) => { err += text; },
  };
  return { st, heard: () => ({ out, err }) };
}
function said(program: string, words: readonly string[], how: { readonly cwd?: string; readonly input?: string; readonly env?: Record<string, string> } = {}): Heard {
  const ran = spawnSync(program, words, { cwd: how.cwd ?? TMP, input: how.input ?? "", env: { ...process.env, ...how.env }, maxBuffer: Infinity, timeout: SLOW });
  return { out: ran.stdout.toString("latin1"), err: ran.stderr.toString("latin1"), rc: ran.status ?? 128 + (ran.signal === "SIGTERM" ? 15 : ran.signal === "SIGKILL" ? 9 : ran.signal === "SIGPIPE" ? 13 : 99) };
}
/** The words a launcher gives before the script's own arguments. */
const launched = (door: string, bash: string): readonly string[] => [door, "self", bash, "7"];
const latin = (text: string): string => Buffer.from(encode(text)).toString("latin1");
/** Bash runs a script from a file, as it runs every script this program stands in for: with `-c` some of its statuses differ. */
function script(text: string): string {
  const file = join(mkdtempSync(join(TMP, "script-")), "script.sh");
  writeFileSync(file, text);
  return file;
}
/** The files a case left in its folder. */
const left = (folder: string): readonly string[] => readdirSync(folder, { withFileTypes: true }).map((one) => `${one.name}: ${one.isFile() ? readFileSync(join(folder, one.name), "latin1") : ""}`);

// ---- one process: a case is run here, on a state with its own streams

interface Case {
  readonly sh: string;
  readonly kit: (st: State) => Said | Promise<Said>;
}
const cases = (title: string, all: Readonly<Record<string, Case>>): void => {
  describe(title, () => {
    for (const [name, one] of Object.entries(all)) {
      for (const [bash, version] of BASHES) {
        test(`${name} (${version.major}.${version.minor})`, async () => {
          const folder = mkdtempSync(join(TMP, "case-"));
          const shell = said(bash, [script(one.sh)], { cwd: folder });
          const there = left(folder);
          for (const file of readdirSync(folder)) rmSync(join(folder, file), { recursive: true });
          const { st, heard } = state(version, folder);
          const rc = await settle(st, async () => {
            const answer = await one.kit(st);
            if (typeof answer === "string") st.out(answer);
            else if (typeof answer === "object") st.out(answer.out);
            return typeof answer === "number" ? answer : typeof answer === "object" ? answer.rc : 0;
          });
          expect({ out: latin(heard().out), rc, files: left(folder) }).toEqual({ out: shell.out, rc: shell.rc, files: there });
        }, SLOW);
      }
    }
  });
};

/** `export NAME=value` */
const given = (st: Shell, names: Readonly<Record<string, string>>): void => { st.env = { ...st.env, ...names }; };

test("a text loses its NUL bytes and every newline at its end, and nothing else", () => {
  expect(["", "\n", "a", "a\n", "a\n\n\n", "\na\n", "a\r\n", "a \n", "a\0b\0\n", "a\n\0\n", "\udcff\n"].map(cap)).toEqual(["", "", "a", "a", "a", "\na", "a\r", "a ", "ab", "a", "\udcff"]);
});

cases("CODES", {
  "options for a few lines hold in what they call and are put back": {
    sh: `on() { case A in a) echo yes ;; *) echo no ;; esac; }; on; shopt -s nocasematch; on; shopt -u nocasematch; on; ( set -f; case $- in *f*) echo f ;; esac ); case $- in *f*) echo f ;; *) echo - ;; esac`,
    kit: (st) => {
      const on = (): string => (st.options.nocasematch ? "yes\n" : "no\n");
      st.out(on());
      withOptions(st, { nocasematch: true }, () => { st.out(on()); });
      st.out(on());
      withOptions(st, { noglob: true }, () => { st.out(st.options.noglob ? "f\n" : ""); });
      st.out(st.options.noglob ? "f\n" : "-\n");
    },
  },
  "`exit` at any depth ends the script with its own code": {
    sh: `deep() { echo before; exit 7; }; f() { deep; echo after; }; f; echo on`,
    kit: (st) => { const deep = (): never => { st.out("before\n"); return exit(7); }; const f = (): void => { deep(); st.out("after\n"); }; f(); },
  },
  "the EXIT trap runs once at the end, is handed the code, and leaves it as it was": {
    sh: `trap 'echo end $?' EXIT; echo in; exit 5`,
    kit: (st) => { trap(st, "EXIT", (rc) => { st.out(`end ${rc}\n`); }); st.out("in\n"); exit(5); },
  },
  "it may end the script with a code of its own": { sh: `trap 'exit 9' EXIT; exit 6`, kit: (st) => { trap(st, "EXIT", () => exit(9)); exit(6); } },
  "a later one takes its place, and one taken back does not run": {
    sh: `trap 'echo one' EXIT; trap 'echo two' EXIT; trap 'echo H' HUP; trap - HUP`,
    kit: (st) => { trap(st, "EXIT", () => { st.out("one\n"); }); trap(st, "EXIT", () => { st.out("two\n"); }); trap(st, "HUP", () => { st.out("H\n"); }); trap(st, "HUP", undefined); },
  },
  "none is left where it was taken back": { sh: `trap 'echo late' EXIT; trap - EXIT; echo end`, kit: (st) => { trap(st, "EXIT", () => { st.out("late\n"); }); trap(st, "EXIT", undefined); st.out("end\n"); } },
});

test("options are put back when the work ends the program or waits", async () => {
  const { st } = state();
  expect(() => withOptions(st, { nounset: true }, () => exit(1))).toThrow("exit 1");
  expect(st.options.nounset).toBe(false);
  setOptions(st, { noglob: true });
  const later = withOptions(st, { pipefail: true }, async () => { await Promise.resolve(); return st.options.pipefail; });
  expect([await later, st.options.pipefail, st.options.noglob]).toEqual([true, false, true]);
});

test("a fault of the program runs the EXIT trap, handed 99, and is thrown on", async () => {
  const { st, heard } = state();
  trap(st, "EXIT", (rc) => { st.err(`trap ${rc}\n`); });
  await expect(settle(st, () => { throw new Error("broken"); })).rejects.toThrow("broken");
  expect(heard().err).toBe("trap 99\n");
});

// ---- programs

const BIN = join(TMP, "bin");
mkdirSync(join(BIN, "folder/tool"), { recursive: true });
mkdirSync(join(BIN, "closed"), { recursive: true });
mkdirSync(join(BIN, "good"), { recursive: true });
writeFileSync(join(BIN, "closed/tool"), "#!/bin/sh\necho closed\n", { mode: 0o644 });
writeFileSync(join(BIN, "good/tool"), "#!/bin/sh\necho \"tool $*\"\n", { mode: 0o755 });
writeFileSync(join(BIN, "good/plain"), "echo \"plain $1 ${BASH_VERSINFO[0]}\"\n", { mode: 0o755 });
writeFileSync(join(BIN, "good/argv"), "#!/bin/sh\nps -ww -o command= -p $$\n", { mode: 0o755 });
const SHOW = `/usr/bin/env | grep -E '^(A|B|C|PWD|OLDPWD|_)=' | sort`;
const show = (text: string): string => text.split("\n").filter((line) => /^(A|B|C|PWD|OLDPWD|_)=/.test(line)).sort().map((line) => `${line}\n`).join("");

cases("RUN", {
  "a program's text is whole, and its status is its own": {
    sh: `printf 'a\\n\\n'; echo 0; /bin/sh -c 'echo x; exit 7'; echo $?`,
    kit: (st) => { const a = run(st, ["printf", "a\\n\\n"]); st.out(`${a.out}${a.rc}\n`); const b = run(st, ["/bin/sh", "-c", "echo x; exit 7"]); st.out(`${b.out}${b.rc}\n`); },
  },
  "ended by a signal it gives 128 and the signal's number": {
    sh: `for s in TERM KILL INT PIPE HUP; do /bin/sh -c "kill -$s \\$\\$; sleep 1"; echo $?; done 2>/dev/null`,
    kit: (st) => { for (const s of ["TERM", "KILL", "INT", "PIPE", "HUP"]) st.out(`${run(st, ["/bin/sh", "-c", `kill -${s} $$; sleep 1`]).rc}\n`); },
  },
  "one that is not there gives 127, one that cannot be run 126": {
    sh: `{ no_such_program_x; echo $?; /no/such/x; echo $?; ${BIN}/closed/tool; echo $?; ${BIN}/folder; echo $?; PATH=${BIN}/closed; tool; echo $?; PATH=${BIN}/folder; tool; echo $?; PATH=; ls; echo $?; } 2>/dev/null`,
    kit: (st) => {
      const rc = (...words: string[]): void => { st.out(`${run(st, words, { err: "null" }).rc}\n`); };
      rc("no_such_program_x"); rc("/no/such/x"); rc(`${BIN}/closed/tool`); rc(`${BIN}/folder`);
      for (const PATH of [`${BIN}/closed`, `${BIN}/folder`]) { given(st, { PATH }); rc("tool"); }
      given(st, { PATH: "" });
      rc("ls");
    },
  },
  "it is looked for where PATH says, past a folder and a file that cannot be run, from the folder the script stands in": {
    sh: `PATH=${BIN}/folder:${BIN}/closed:${BIN}/good:$PATH; tool a 'b c'; mkdir -p here; cp ${BIN}/good/tool here/other; PATH=here:$PATH; other; cd here; PATH=:/bin; other; PATH=.; other; cd ..; /bin/rm -r here`,
    kit: (st) => {
      const path = st.env["PATH"] ?? "";
      given(st, { PATH: `${BIN}/folder:${BIN}/closed:${BIN}/good:${path}` });
      st.out(run(st, ["tool", "a", "b c"]).out);
      mkdirSync(join(st.PWD, "here"));
      writeFileSync(join(st.PWD, "here/other"), "#!/bin/sh\necho \"tool $*\"\n", { mode: 0o755 });
      given(st, { PATH: `here:${path}` });
      st.out(run(st, ["other"]).out);
      const top = st.PWD;
      st.PWD = join(top, "here");
      for (const PATH of [":/bin", "."]) { given(st, { PATH }); st.out(run(st, ["other"]).out); }
      st.PWD = top;
      rmSync(join(top, "here"), { recursive: true });
    },
  },
  "a script with no first line is run by bash": { sh: `${BIN}/good/plain é; echo $?`, kit: (st) => { const a = run(st, [`${BIN}/good/plain`, "é"]); return `${a.out}${a.rc}\n`; } },
  "its words reach it as they are": {
    sh: `f() { /usr/bin/printf '[%s]' "$@"; }; f '' ' ' 'a b' '-n' '*' '$HOME' "'" '"' '\\' $'\\n' $'a\\n' é $'\\xff' $'\\xc3\\n\\xa9'`,
    kit: (st) => run(st, ["/usr/bin/printf", "[%s]", "", " ", "a b", "-n", "*", "$HOME", "'", "\"", "\\", "\n", "a\n", "é", "\udcff", "\udcc3\n\udca9"]).out,
  },
  "its environment is the exported names, the folder and the program's path": {
    sh: `export A=1 B=2; ${SHOW}; A=3 ${SHOW}; env -u B C=4 /bin/sh -c '${SHOW.replaceAll("'", "'\\''")}' | grep -v ^_; ( cd / && ${SHOW} ); unset A; ${SHOW}`,
    kit: (st) => {
      given(st, { A: "1" });
      given(st, { B: "2" });
      const env = ["/usr/bin/env"];
      st.out(show(run(st, env).out));
      st.out(show(run(st, env, { env: { A: "3" } }).out));
      st.out(show(run(st, env, { unset: ["B"], env: { C: "4" } }).out).replace(/^_=.*\n/m, ""));
      st.out(show(run(st, env, { cwd: "/" }).out));
      unexport(st, "A");
      st.out(show(run(st, env).out));
    },
  },
  "it stands in the folder the script stands in, or the one it is given": {
    sh: `mkdir in; /bin/pwd | sed 's|.*/||; s/case-.*/case/'; ( cd in && /bin/pwd ) | sed 's|.*/||'; ( cd none 2>/dev/null && echo x ); echo $?; rmdir in`,
    kit: (st) => {
      mkdirSync(join(st.PWD, "in"));
      const last = (a: Answer): string => cap(a.out).replace(/.*\//, "").replace(/case-.*/, "case");
      st.out(`${last(run(st, ["/bin/pwd"]))}\n${last(run(st, ["/bin/pwd"], { cwd: "in" }))}\n${run(st, ["/bin/echo", "x"], { cwd: "none" }).rc}\n`);
      rmSync(join(st.PWD, "in"), { recursive: true });
    },
  },
  "where that folder is gone it is started all the same, and finds nothing there": {
    sh: `mkdir gone; cd gone; rmdir ../gone; /bin/echo hi; echo $?; git rev-parse 2>/dev/null; echo $?`,
    kit: (st) => { st.PWD = join(st.PWD, "gone"); st.out(run(st, ["/bin/echo", "hi"]).out); st.out(`0\n${run(st, ["git", "rev-parse"], { err: "null" }).rc}\n`); },
  },
  "its input is a text, a file, nothing, or the script's own": {
    sh: `printf 'é\\nx' | cat; printf %s '' | wc -c | tr -d ' '; printf 'in\\n' > f; cat < f; cat < /dev/null; cat < none; echo $?; cat; rm f`,
    kit: (st) => {
      st.out(run(st, ["cat"], { input: { text: "é\nx" } }).out);
      st.out(run(st, ["wc", "-c"], { input: { text: "" } }).out.replaceAll(" ", ""));
      writeFileSync(join(st.PWD, "f"), "in\n");
      st.out(run(st, ["cat"], { input: { file: "f" } }).out);
      st.out(run(st, ["cat"], { input: "null" }).out);
      st.out(`${run(st, ["cat"], { input: { file: "none" } }).rc}\n`);
      rmSync(join(st.PWD, "f"));
    },
  },
  "a program that reads none of a long input, and one that says as much as it is given": {
    sh: `head -c 5000000 /dev/zero | tr '\\0' a > f; { /usr/bin/true; echo $?; } < f; cat f | wc -c | tr -d ' '; rm f`,
    kit: (st) => { const text = "a".repeat(5_000_000); st.out(`${run(st, ["/usr/bin/true"], { input: { text } }).rc}\n${run(st, ["cat"], { input: { text } }).out.length}\n`); },
  },
  "its standard error is thrown away, joined to its text in order, put in a file, or the script's": {
    sh: `f() { /bin/sh -c 'echo a; echo b >&2; echo c; echo d >&2; exit 3'; }; x="$(f 2>/dev/null)"; echo "$x $?"; x="$(f 2>&1)"; echo "$x $?"; x="$(f 2>e)"; echo "$x"; x="$(f 2>>e)"; x="$(f 2>/none/e)"; echo "[$x] $?"; { x="$(f)"; } 2>&1; echo "$x"`,
    kit: (st) => {
      const words = ["/bin/sh", "-c", "echo a; echo b >&2; echo c; echo d >&2; exit 3"];
      for (const err of ["null", "out"] as const) { const x = run(st, words, { err }); st.out(`${cap(x.out)} ${x.rc}\n`); }
      st.out(`${cap(run(st, words, { err: { file: "e" } }).out)}\n`);
      run(st, words, { err: { file: "e", append: true } });
      const none = run(st, words, { err: { file: "/none/e" } });
      st.out(`[${none.out}] ${none.rc}\n`);
      st.err = st.out;
      const x = run(st, words);
      st.out(x.out);
    },
  },
  "what a program it left behind still says is waited for": {
    sh: `x="$(/bin/sh -c '(sleep 0.2; echo late) & echo now')"; echo "$x"`,
    kit: (st) => run(st, ["/bin/sh", "-c", "(sleep 0.2; echo late) & echo now"]).out,
  },
  "names given for one call, and names exported and taken back": {
    sh: `export A=1; g() { /bin/sh -c 'echo "$A|$B|\${C-none}"'; }; A=2 B=3 g; g; export C=5; g; unset C; g`,
    kit: (st) => {
      given(st, { A: "1" });
      const g = (env: Record<string, string> = {}): void => { st.out(run(st, ["/bin/sh", "-c", "echo \"$A|$B|${C-none}\""], { env }).out); };
      g({ A: "2", B: "3" });
      g();
      given(st, { C: "5" });
      g();
      unexport(st, "C");
      g();
    },
  },
});

describe("RUN, beside the shell", () => {
  test("a program finds its own name as it was typed", () => {
    const { st } = state();
    given(st, { PATH: `${BIN}/good:${st.env["PATH"] ?? ""}` });
    const words = ["bash", "-c", "ps -ww -o command= -p $$; :"];
    expect(run(st, words).out).toBe("bash -c ps -ww -o command= -p $$; :\n");
    expect(run(st, ["argv", "a"]).out).toBe(`/bin/sh ${BIN}/good/argv a\n`);
  });

  test("with no PATH a program is looked for where bash looks", () => {
    const { st } = state();
    unexport(st, "PATH");
    expect([run(st, ["true"]).rc, run(st, ["no_such_x"]).rc]).toEqual([0, 127]);
  });

  test("a locale name that is taken back is the script's own no longer", () => {
    const { st } = state();
    given(st, { LANG: "C.UTF-8" });
    st.ownLocale = { LC_ALL: "C", LANG: "C" };
    unexport(st, "LANG");
    expect([st.ownLocale, st.env["LANG"]]).toEqual([{ LC_ALL: "C" }, undefined]);
  });

  test("a limit ends the program and all it started, with 124, and one that is in time is untouched", () => {
    const { st } = state();
    const at = Date.now();
    const slow = run(st, ["/bin/sh", "-c", "echo $$; sleep 30 & echo $!; echo on; wait"], { within: 0.4 });
    const [leader = "", child = "", on = ""] = slow.out.split("\n");
    expect({ rc: slow.rc, on, fast: Date.now() - at < 5000 }).toEqual({ rc: 124, on: "on", fast: true });
    sleep(0.2);
    expect([isAlive(Number(leader)), isAlive(Number(child))]).toEqual([false, false]);
    const deaf = run(st, ["/bin/sh", "-c", "trap '' TERM; echo $$; sleep 30; sleep 30"], { within: 0.3 });
    expect({ rc: deaf.rc, fast: Date.now() - at < 9000 }).toEqual({ rc: 124, fast: true });
    sleep(0.2);
    expect(isAlive(Number(cap(deaf.out)))).toBe(false);
    for (const words of [["/bin/sh", "-c", "echo a; echo b >&2; exit 6"], ["no_such_x"]]) {
      const [free, bounded] = [run(st, words, { err: "out" }), run(st, words, { err: "out", within: 20 })];
      expect(bounded).toEqual(free);
    }
    expect(run(st, ["cat"], { within: 20, input: { text: "é" } })).toEqual({ out: "é", rc: 0 });
    expect(run(st, ["ps", "-Awwo", "command="]).out.split("\n").filter((line) => /^(?:sleep 20|\/sbin\/launchd)$/.test(line))).toEqual(["/sbin/launchd"]);
  }, SLOW);
});

// ---- processes

describe("PROCESSES", () => {
  test("a start is the one the shell reads from ps, and a process that is not there has none", () => {
    const { st } = state();
    const me = process.pid;
    expect(startOf(st, me)).toBe(said("/bin/bash", ["-c", `set -- $(LC_ALL=C TZ=UTC0 ps -o lstart= -p ${me}); printf '%s' "$*"`]).out);
    expect(startOf(st, me)).toMatch(/^\w{3} \w{3} \d+ \d\d:\d\d:\d\d \d{4}$/);
    expect(startOf(st, 99999999)).toBe("");
  });

  test("a process lives or it does not", () => {
    const gone = spawnSync("/usr/bin/true").pid;
    expect([isAlive(process.pid), isAlive(gone), isAlive(0), isAlive(Number.NaN)]).toEqual([true, false, true, false]);
    // init is another user's: bash's `kill -0` fails there too.
    expect(isAlive(1) ? 0 : 1).toBe(said("/bin/bash", ["-c", "kill -0 1 2>/dev/null"]).rc);
  });

  test("chance is in its bounds", () => {
    const drawn = Array.from({ length: 2000 }, random);
    expect(drawn.every((n) => Number.isInteger(n) && n >= 0 && n <= 32767)).toBe(true);
    expect(new Set(drawn).size).toBeGreaterThan(1500);
    expect(Math.max(...drawn)).toBeGreaterThan(30000);
  });

  test("a sleep lasts as long as it says", () => {
    const at = performance.now();
    sleep(0.2);
    expect(performance.now() - at).toBeGreaterThan(195);
  });
});

// ---- a program of its own: signals, streams that close, and the words it is started with

interface Whole extends Case {
  /** What is typed to it. */
  readonly input?: string;
  /** Another shell that starts it, as `"$@"`, in place of this test. */
  readonly under?: string;
}
const whole: Readonly<Record<string, Whole>> = {
  "a program reads the script's input, and bytes that are no text are read and written as they are": { input: "\u00ff\u00c3", sh: `x="$(cat)"; printf %s "$x"; printf %s "$x" | cat`, kit: (st) => { const x = cap(run(st, ["cat"]).out); st.out(x); st.out(run(st, ["cat"], { input: { text: x } }).out); } },
  "a program writes to standard error in its turn": {
    sh: `echo a; x="$(/bin/sh -c 'echo b >&2; echo c')"; echo "$x"; echo d >&2; echo e`,
    under: `"$@" 2>&1`,
    kit: (st) => { st.out("a\n"); const x = run(st, ["/bin/sh", "-c", "echo b >&2; echo c"]); st.out(x.out); st.err("d\n"); st.out("e\n"); },
  },
  "a reader that has gone ends the script as SIGPIPE does, where the versions differ over the trap": {
    sh: `trap '/bin/echo end $? >&2; exit 7' EXIT; i=0; while [ $i -lt 20000 ]; do echo yyyyyyyyyyyyyyyy; i=$((i + 1)); done; /bin/echo went on >&2`,
    under: `set -o pipefail; "$@" | head -n 1; echo $?`,
    kit: (st) => { trap(st, "EXIT", (rc) => { st.err(`end ${rc}\n`); exit(7); }); for (let i = 0; i < 20000; i += 1) st.out("yyyyyyyyyyyyyyyy\n"); st.err("went on\n"); },
  },
  "a stream that is closed is written to in vain": { sh: `echo a 2>/dev/null; exit $((4 + $?))`, under: `"$@" >&-; echo $?`, kit: (st) => { st.out("a\n"); return 5; } },
  "a trap taken back leaves the signal to the system": {
    sh: `trap 'echo T' TERM; trap 'echo E' EXIT; trap - TERM; trap - EXIT; kill -TERM $$; sleep 2; echo on`,
    kit: (st) => { trap(st, "TERM", () => { st.out("T\n"); }); trap(st, "EXIT", () => { st.out("E\n"); }); trap(st, "TERM", undefined); trap(st, "EXIT", undefined); process.kill(process.pid, "SIGTERM"); run(st, ["sleep", "2"]); st.out("on\n"); },
  },
  "a trap whose signal came while the script worked runs before it ends": {
    sh: `trap 'echo T; exit 5' TERM; kill -TERM $$; :`,
    kit: (st) => { trap(st, "TERM", () => { st.out("T\n"); exit(5); }); process.kill(process.pid, "SIGTERM"); },
  },
  "several signals are answered in the order of their numbers, and then the EXIT trap": {
    sh: `trap 'echo E $?' EXIT; trap 'echo T' TERM; trap 'echo H' HUP; kill -HUP $$; kill -TERM $$; :`,
    kit: (st) => { trap(st, "EXIT", (rc) => { st.out(`E ${rc}\n`); }); trap(st, "TERM", () => { st.out("T\n"); }); trap(st, "HUP", () => { st.out("H\n"); }); process.kill(process.pid, "SIGHUP"); process.kill(process.pid, "SIGTERM"); },
  },
};

/** The kit's halves of `whole`, and `more`, as a program: a door for each, started as a launcher does. */
function program(more = ""): string {
  const folder = mkdtempSync(join(TMP, "program-"));
  const doors = Object.entries(whole).map(([name, one]) => `[${JSON.stringify(name)}, ${one.kit.toString()}],`);
  const path = join(folder, "main.ts");
  writeFileSync(path, [
    `import { cap, endProcess, programWords, thisShell } from "${KIT}/out.ts";`,
    `import { exit, trap } from "${KIT}/codes.ts";`,
    `import { run } from "${KIT}/proc.ts";`,
    `import { enter } from "${ROOT}/payload/ts/main.ts";`,
    `const more = { doors: {} };`,
    more,
    `const doors = new Map([${doors.join("\n")} ...Object.entries(more.doors)]);`,
    `endProcess(await enter(doors, programWords(), thisShell()));`,
  ].join("\n"));
  return path;
}

describe("PROGRAM", () => {
  const main = program();
  for (const [name, one] of Object.entries(whole)) {
    for (const [bash, version] of BASHES) {
      test(`${name} (${version.major}.${version.minor})`, () => {
        const under = one.under ?? `"$@"`;
        const ran = (words: readonly string[]): Heard => {
          const cwd = mkdtempSync(join(TMP, "whole-"));
          const input = one.input ?? "";
          // The shell between is there to say how the script ended as a shell sees it, a signal's end included.
          const heard = spawnSync("/bin/bash", ["-c", `${under}; exit $?`, "under", ...words], { cwd, input: Buffer.from(input, input.includes("é") ? "utf8" : "latin1"), timeout: SLOW });
          return { out: heard.stdout.toString("latin1"), err: heard.stderr.toString("latin1").split("\n").filter((line) => !/^under: line|^\/.*: line \d+: +\d+ |Terminated: 15|Interrupt: 2|User defined|^\/.*: (?:write error|No such file)/.test(line)).join("\n"), rc: heard.status ?? -1 };
        };
        const shell = ran([bash, script(one.sh)]);
        const kit = ran([process.execPath, main, ...launched(name, `${version.major}.${version.minor}`)]);
        expect(kit).toEqual(shell);
      }, SLOW);
    }
  }
});

test("all of a text reaches a slow reader of a stream that does not wait", () => {
  const main = program(`more.doors.long = (st) => { st.out("x".repeat(1000000)); st.err("whole"); };`);
  const free = "use Fcntl; fcntl(STDOUT, F_SETFL, O_NONBLOCK) or die; exec @ARGV";
  const heard = said("/bin/bash", ["-c", `/usr/bin/perl -e '${free}' "$@" | { sleep 0.5; wc -c | tr -d ' '; }`, "under", process.execPath, main, ...launched("long", "3.2")]);
  expect(heard).toEqual({ out: "1000000\n", err: "whole", rc: 0 });
}, SLOW);

test("the words a program is started with reach the script as they were given, the bytes that are no text too", () => {
  const main = program(`more.doors.words = (st, self, args) => st.out(JSON.stringify({ self, args, parent: st.ppid, bash: st.bash }));`);
  const heard = said("/bin/bash", ["-c", `"$@" '' 'a b' $'\\xff' é`, "under", process.execPath, main, ...launched("words", "5.3")]);
  expect({ rc: heard.rc, words: JSON.parse(Buffer.from(heard.out, "latin1").toString()) as unknown }).toEqual({ rc: 0, words: { self: "self", args: ["", "a b", "\udcff", "é"], parent: 7, bash: { major: 5, minor: 3 } } });
}, SLOW);
