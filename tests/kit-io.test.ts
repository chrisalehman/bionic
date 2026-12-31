// The kit's output, statuses and processes, held to bash itself: each case is a piece of shell and the same piece written
// with the kit, run under both versions of bash the scripts meet, and what each prints and ends with must be equal.
import "./preload.ts";
import { afterAll, describe, expect, spyOn, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { bound, CRASH, Exit, exit, setOptions, settle, trap, trapOf, withOptions } from "../payload/ts/kit/codes.ts";
import { cap, capture, fork, isTerminal, piped, quiet, redirect, stdinLine, stdinText, subshell, thisShell } from "../payload/ts/kit/out.ts";
import {
  allProcesses, childSeconds, ended, exportVar, hasProgram, isAlive, ownId, pause, processInfo, random, randomHex, replaceProcess, run,
  runThrough, signal, sleep, start, startDetached, startOf, unexport, waitFor, which, withDeadline, withEnv,
} from "../payload/ts/kit/proc.ts";
import { encode } from "../payload/ts/kit/text.ts";
import type { Job } from "../payload/ts/kit/proc.ts";
import type { Answer, BashVersion, Said, Shell, StandIns, Voice } from "../payload/ts/shapes.ts";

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

/** What a script of these tests shares between its functions. */
type State = Shell & { OBS: string; COUNT: number; LIST: readonly string[]; standIns: StandIns<{ who: (st: State) => string }> };
interface Heard {
  readonly out: string;
  readonly err: string;
  readonly rc: number;
}
/** A state whose streams are kept, standing in `folder`. */
function state(bash: BashVersion = { major: 3, minor: 2 }, folder = TMP): { readonly st: State & Voice; readonly heard: () => { readonly out: string; readonly err: string } } {
  let out = "";
  let err = "";
  const base = thisShell();
  const st: State & Voice = {
    ...base, bash, PWD: folder, env: { ...base.env, PWD: folder }, OBS: "", COUNT: 0, LIST: [], standIns: {},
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
  readonly kit: (st: State & Voice) => Said | Promise<Said>;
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

/** Sets everything a function can set, and prints a word. */
function changes(st: State & Voice): void {
  st.OBS = "new";
  st.COUNT += 1;
  st.LIST = [...st.LIST, "b"];
  st.IFS = ",";
  st.PWD = "/";
  setOptions(st, { noglob: true });
  exportVar(st, "SHARED", "new");
  st.loaded = new Set([...st.loaded, "a.sh"]);
  st.standIns = { ...st.standIns, who: () => "new" };
  trap(st, "USR1", () => {});
  st.out("word\n\n");
}
const who = (st: State): string => st.standIns.who?.(st) ?? "old";
const shows = (st: State): string => `${st.OBS}|${st.COUNT}|${st.LIST.join(" ")}|${st.IFS.trim()}|${st.PWD === "/" ? "/" : "."}|${st.options.noglob ? "f" : ""}|${st.env["SHARED"] ?? ""}|${st.loaded.has("a.sh") ? "loaded" : ""}|${who(st)}|${trapOf(st, "USR1") === undefined ? "" : "trap"}\n`;
const CHANGES = `OBS=old COUNT=0; LIST=(a); IFS=' '; export SHARED=old; who() { echo old; }; here="$PWD"
changes() { OBS=new; COUNT=$((COUNT + 1)); LIST=("\${LIST[@]}" b); IFS=,; cd /; set -f; export SHARED=new; a_sh() { :; }; who() { echo new; }; trap : USR1; printf 'word\\n\\n'; }
shows() { local f=""; case $- in *f*) f=f;; esac; local l; l="$(IFS=' '; printf '%s' "\${LIST[*]}")"; local p=/; [ "$PWD" = / ] || p=.; local i="\${IFS# }"; local t=""; [ -z "$(trap -p USR1)" ] || t=trap; local g=""; ! declare -F a_sh >/dev/null || g=loaded; printf '%s\\n' "$OBS|$COUNT|$l|$i|$p|$f|$SHARED|$g|$(who)|$t"; }
`;
function begins(st: State): void {
  st.OBS = "old";
  st.LIST = ["a"];
  st.IFS = " ";
  exportVar(st, "SHARED", "old");
}

// A function that sets shared variables and is called both ways keeps them when it is called in the same shell and loses
// them in every form of a subshell. Fifty-one of bionic's functions are called so; each kind of thing one can set is here.
cases("SUBSHELL", {
  "called as it is, a function keeps all it set": { sh: `${CHANGES}changes; shows`, kit: (st) => { begins(st); changes(st); st.out(shows(st)); } },
  "in $( ) it loses all of it, and only trailing newlines of its text": {
    sh: `${CHANGES}x="$(changes; shows)"; printf '[%s]' "$x"; shows`,
    kit: (st) => { begins(st); const x = capture(st, (st) => { changes(st); st.out(shows(st)); }); st.out(`[${x.out}]`); st.out(shows(st)); },
  },
  "in ( ) it loses all of it, and its text goes on": {
    sh: `${CHANGES}( changes; shows ); shows`,
    kit: (st) => { begins(st); subshell(st, (st) => { changes(st); st.out(shows(st)); }); st.out(shows(st)); },
  },
  "on the left of a pipe it loses all of it, and its text is whole": {
    sh: `${CHANGES}changes | od -An -c | tr -d ' \\n'; shows`,
    kit: (st) => { begins(st); st.out(JSON.stringify(piped(st, changes).out).slice(1, -1)); st.out(shows(st)); },
  },
  "with its output sent elsewhere it keeps all of it": {
    sh: `${CHANGES}changes >/dev/null; shows; OBS=old; changes 2>/dev/null; shows`,
    kit: (st) => { begins(st); redirect(st, { out: "null" }, () => changes(st)); st.out(shows(st)); st.OBS = "old"; quiet(st, () => changes(st)); st.out(shows(st)); },
  },
  "called both ways one after the other, it counts only the direct calls": {
    sh: `n=0; f() { n=$((n + 1)); echo "seen $n"; }; f; x="$(f)"; y="$(f; f)"; f; echo "$x|$y|$n"`,
    kit: (st) => {
      const f = (st: State & Voice): void => { st.COUNT += 1; st.out(`seen ${st.COUNT}\n`); };
      f(st);
      const x = capture(st, f).out;
      const y = capture(st, (st) => { f(st); f(st); }).out;
      f(st);
      return `${x}|${y}|${st.COUNT}\n`;
    },
  },
  "the same where the function waits": {
    sh: `${CHANGES}x="$(sleep 0; changes)"; ( sleep 0; changes ); changes | cat; echo "$x"; shows`,
    kit: async (st) => {
      begins(st);
      const later = async (st: State & Voice): Promise<void> => { await pause(st, 0); changes(st); };
      const x = await capture(st, later);
      await subshell(st, later);
      st.out((await piped(st, later)).out);
      st.out(`${x.out}\n`);
      st.out(shows(st));
    },
  },
  "a function put in the place of another is met in every subshell below, and one set there is lost": {
    sh: `who() { echo old; }; who() { echo new; }; echo "$(who) $( ( who ) )"; x="$(who() { echo third; }; who; echo "$(who)")"; echo $x; who`,
    kit: (st) => {
      st.standIns = { who: () => "new" };
      const inner = capture(st, (st) => { subshell(st, (st) => { st.out(who(st)); }); }).out;
      st.out(`${capture(st, who).out} ${inner}\n`);
      const x = capture(st, (st) => { st.standIns = { who: () => "third" }; st.out(`${who(st)} ${capture(st, who).out}`); }).out;
      st.out(`${x}\n${who(st)}\n`);
    },
  },
  "`exit` ends only the subshell, whatever its depth, and its status is what is left": {
    sh: `deep() { echo before; exit 7; }; x="$(deep; echo after)"; echo "$x $?"; ( deep; echo after ); echo "$?"; x="$( ( deep ); echo "in $?" )"; echo "$x"; (exit 257); echo $?; (exit 256); echo $?; f() { return 300; }; (f); echo $?`,
    kit: (st) => {
      const deep = (st: Voice): never => { st.out("before\n"); return exit(7); };
      const x = capture(st, (st) => { deep(st); st.out("after\n"); });
      st.out(`${x.out} ${x.rc}\n`);
      st.out(`${subshell(st, (st) => { deep(st); })}\n`);
      st.out(`${capture(st, (st) => { st.out(`in ${subshell(st, deep)}\n`); }).out}\n`);
      st.out(`${subshell(st, () => exit(257))}\n${subshell(st, () => exit(256))}\n${subshell(st, () => 300)}\n`);
    },
  },
  "each way a function answers becomes the text and the status": {
    sh: `a() { echo text; }; b() { echo both; return 3; }; c() { return 4; }; d() { :; }; for f in a b c d; do x="$($f)"; echo "[$x] $?"; done`,
    kit: (st) => {
      const all: readonly (() => Said)[] = [() => "text\n", () => ({ out: "both\n", rc: 3 }), () => 4, () => {}];
      for (const f of all) { const x = capture(st, f); st.out(`[${x.out}] ${x.rc}\n`); }
    },
  },
  "a subshell starts with no EXIT trap, and its own runs at its end, in it": {
    sh: `trap 'echo main $?' EXIT; ( echo sub ); x="$(trap 'echo own $?' EXIT; echo in; exit 5)"; echo "$x $?"; ( trap 'exit 9' EXIT; exit 6 ); echo $?; ( trap 'echo late' EXIT; trap - EXIT ); a() { trap 'echo end' EXIT; return 4; }; ( a ); echo $?`,
    kit: (st) => {
      trap(st, "EXIT", (rc) => { st.out(`main ${rc}\n`); });
      subshell(st, () => "sub\n");
      const x = capture(st, (st) => { trap(st, "EXIT", (rc) => { st.out(`own ${rc}\n`); }); st.out("in\n"); exit(5); });
      st.out(`${x.out} ${x.rc}\n`);
      st.out(`${subshell(st, (st) => { trap(st, "EXIT", () => exit(9)); exit(6); })}\n`);
      subshell(st, (st) => { trap(st, "EXIT", () => { st.out("late\n"); }); trap(st, "EXIT", undefined); });
      st.out(`${subshell(st, (st) => { trap(st, "EXIT", () => { st.out("end\n"); }); return 4; })}\n`);
    },
  },
  "standard error of a subshell is the script's": {
    sh: `x="$(echo said; echo aside >&2)" 2>/dev/null; echo "$x"; { x="$(echo aside >&2)"; } 2>&1; echo "[$x]"`,
    kit: (st) => {
      const x = capture(st, (st) => { st.out("said\n"); st.err("aside\n"); });
      st.out(`${x.out}\n`);
      const y = redirect(st, { err: "out" }, () => capture(st, (st) => { st.err("aside\n"); }));
      st.out(`[${y.out}]\n`);
    },
  },
});

describe("SUBSHELL, beside the shell", () => {
  test("a text loses its NUL bytes and every newline at its end, and nothing else", () => {
    expect(["", "\n", "a", "a\n", "a\n\n\n", "\na\n", "a\r\n", "a \n", "a\0b\0\n", "a\n\0\n", "\udcff\n"].map(cap)).toEqual(["", "", "a", "a", "a", "\na", "a\r", "a ", "ab", "a", "\udcff"]);
    const { st } = state();
    expect(piped(st, () => "a\0\n\n")).toEqual({ out: "a\0\n\n", rc: 0 });
  });

  test("a copy changes nothing of the state it was made from", () => {
    const { st } = state();
    begins(st);
    trap(st, "EXIT", () => {});
    const before = JSON.stringify(st);
    const copy = fork(st);
    expect({ traps: copy.traps, pid: copy.pid, OBS: copy.OBS, subshell: [st.subshell, copy.subshell] }).toEqual({ traps: {}, pid: st.pid, OBS: "old", subshell: [false, true] });
    changes({ ...copy, out: () => {} });
    expect({ same: JSON.stringify(st) === before, trapped: trapOf(st, "EXIT") !== undefined }).toEqual({ same: true, trapped: true });
  });

  test("a fault of the program goes through every subshell, each one's trap run", async () => {
    const { st, heard } = state();
    const breaks = (st: Voice & Shell): never => { trap(st, "EXIT", (rc) => { st.err(`trap ${rc}\n`); }); throw new Error("broken"); };
    expect(() => capture(st, (st) => { subshell(st, breaks); })).toThrow("broken");
    await expect(subshell(st, async (st) => { await pause(st, 0); breaks(st); })).rejects.toThrow("broken");
    expect(heard().err).toBe(`trap ${CRASH}\ntrap ${CRASH}\n`);
  });

  test("a trap that waits, in a subshell that does not, is a fault and no wrong answer", () => {
    const { st } = state();
    expect(() => capture(st, (st) => { trap(st, "EXIT", async () => { await Promise.resolve(); }); })).toThrow("waits");
  });
});

cases("REDIRECT", {
  "to nowhere, to the other stream, and both at once": {
    sh: `f() { echo o; echo e >&2; }; f 2>/dev/null; f >/dev/null 2>&1; { f 2>&1 >/dev/null; } 2>/dev/null; { f >&2; } 2>/dev/null; echo end`,
    kit: (st) => {
      const f = (): void => { st.out("o\n"); st.err("e\n"); };
      quiet(st, f);
      redirect(st, { out: "null", err: "null" }, f);
      redirect(st, { out: "null", err: "out" }, f);
      quiet(st, () => redirect(st, { out: "err" }, f));
      st.out("end\n");
    },
  },
  "the streams are back after an end inside, and what was set is kept": {
    sh: `x=0; f() { x=1; exit 3; }; ( f >/dev/null ); echo "$? $x"; f2() { x=2; }; f2 >/dev/null; echo $x`,
    kit: (st) => {
      st.out(`${subshell(st, (st) => { redirect(st, { out: "null" }, () => { st.COUNT = 1; exit(3); }); })} ${st.COUNT}\n`);
      redirect(st, { out: "null" }, () => { st.COUNT = 2; });
      st.out(`${st.COUNT}\n`);
    },
  },
  "one inside another": {
    sh: `f() { echo a; { echo b; echo c >&2; } 2>/dev/null; echo d >&2; }; { f 2>&1; } | tr a-z A-Z`,
    kit: (st) => {
      const got = piped(st, (st) => { redirect(st, { err: "out" }, () => { st.out("a\n"); quiet(st, () => { st.out("b\n"); st.err("c\n"); }); st.err("d\n"); }); });
      return got.out.toUpperCase();
    },
  },
});

describe("REDIRECT, beside the shell", () => {
  test("the streams are put back when the work ends, throws, or waits, and its answer is handed on", async () => {
    const { st } = state();
    const [out, err] = [st.out, st.err];
    const back = (): boolean => st.out === out && st.err === err;
    let got = "";
    expect(redirect(st, { out: (text) => { got += text; } }, () => { st.out("x"); return 5; })).toBe(5);
    expect(back()).toBe(true);
    expect(() => redirect(st, { out: "null", err: "null" }, () => exit(4))).toThrow(Exit);
    expect(back()).toBe(true);
    const later = quiet(st, async () => { await Promise.resolve(); st.out(""); return st.err === err; });
    expect(back()).toBe(false);
    expect([await later, back(), got]).toEqual([false, true, "x"]);
    await expect(quiet(st, () => Promise.reject(new Error("no")))).rejects.toThrow("no");
    expect(back()).toBe(true);
  });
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
  "an unset name is an empty text": { sh: `x="$NOPE"; echo "[$x]"`, kit: (st) => `[${bound(st, "NOPE", undefined)}]\n` },
  "under `set -u` it ends the subshell it stands in with 1": {
    sh: `set -u; x="$(echo a; echo "$NOPE"; echo b)"; echo "$x $?"; ( echo $NOPE ); echo $?; y=; echo "[$y]"`,
    kit: (st) => {
      setOptions(st, { nounset: true });
      const x = capture(st, (st) => { st.out("a\n"); st.out(bound(st, "NOPE", undefined)); st.out("b\n"); });
      st.out(`${x.out} ${x.rc}\n${subshell(st, (st) => bound(st, "NOPE", undefined))}\n[${bound(st, "y", "")}]\n`);
    },
  },
  "under `set -u` it ends the script with 1, its trap run": {
    sh: `set -u; trap 'echo end $?' EXIT; f() { echo $NOPE; echo on; }; f; echo on`,
    kit: (st) => { setOptions(st, { nounset: true }); trap(st, "EXIT", (rc) => { st.out(`end ${rc}\n`); }); bound(st, "NOPE", undefined); st.out("on\n"); },
  },
});

test("options are put back when the work ends the program or waits", async () => {
  const { st } = state();
  expect(() => withOptions(st, { nounset: true }, () => bound(st, "a", undefined))).toThrow(Exit);
  expect(st.options.nounset).toBe(false);
  const later = withOptions(st, { pipefail: true }, async () => { await Promise.resolve(); return st.options.pipefail; });
  expect([await later, st.options.pipefail]).toEqual([true, false]);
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
      for (const PATH of [`${BIN}/closed`, `${BIN}/folder`]) { exportVar(st, "PATH", PATH); rc("tool"); }
      exportVar(st, "PATH", "");
      rc("ls");
    },
  },
  "it is looked for where PATH says, past a folder and a file that cannot be run, from the folder the script stands in": {
    sh: `PATH=${BIN}/folder:${BIN}/closed:${BIN}/good:$PATH; tool a 'b c'; mkdir -p here; cp ${BIN}/good/tool here/other; PATH=here:$PATH; other; cd here; PATH=:/bin; other; PATH=.; other; cd ..; /bin/rm -r here`,
    kit: (st) => {
      const path = st.env["PATH"] ?? "";
      exportVar(st, "PATH", `${BIN}/folder:${BIN}/closed:${BIN}/good:${path}`);
      st.out(run(st, ["tool", "a", "b c"]).out);
      mkdirSync(join(st.PWD, "here"));
      writeFileSync(join(st.PWD, "here/other"), "#!/bin/sh\necho \"tool $*\"\n", { mode: 0o755 });
      exportVar(st, "PATH", `here:${path}`);
      st.out(run(st, ["other"]).out);
      const top = st.PWD;
      st.PWD = join(top, "here");
      for (const PATH of [":/bin", "."]) { exportVar(st, "PATH", PATH); st.out(run(st, ["other"]).out); }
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
      exportVar(st, "A", "1");
      exportVar(st, "B", "2");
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
      const x = redirect(st, { err: "out" }, () => run(st, words));
      st.out(x.out);
    },
  },
  "what a program it left behind still says is waited for": {
    sh: `x="$(/bin/sh -c '(sleep 0.2; echo late) & echo now')"; echo "$x"`,
    kit: (st) => run(st, ["/bin/sh", "-c", "(sleep 0.2; echo late) & echo now"]).out,
  },
  "written straight on: to the script's output, nowhere, a file, the end of a file": {
    sh: `f() { /bin/sh -c 'echo a; echo b >&2; exit 3'; }; f 2>/dev/null; echo $?; f >/dev/null 2>&1; f >o 2>&1; f >>o 2>/dev/null; f >/none/o 2>/dev/null; echo $?; x="$(f 2>/dev/null; echo y)"; echo "$x"; f 2>&1; f 2>/dev/null >&2; echo end`,
    kit: (st) => {
      const words = ["/bin/sh", "-c", "echo a; echo b >&2; exit 3"];
      st.out(`${runThrough(st, words, { err: "null" })}\n`);
      runThrough(st, words, { out: "null", err: "null" });
      runThrough(st, words, { out: { file: "o" }, err: "out" });
      runThrough(st, words, { out: { file: "o", append: true }, err: "null" });
      st.out(`${runThrough(st, words, { out: { file: "/none/o" }, err: "null" })}\n`);
      st.out(`${capture(st, (st) => { runThrough(st, words, { err: "null" }); st.out("y\n"); }).out}\n`);
      redirect(st, { err: "out" }, () => runThrough(st, words));
      redirect(st, { out: "err", err: "null" }, () => { quiet(st, () => redirect(st, { out: "null" }, () => runThrough(st, words))); });
      st.out("end\n");
    },
  },
  "`command -v`: the path as PATH leads to it": {
    sh: `f() { command -v "$1"; echo $?; }; f ls; f /bin/ls; f nope_x; f ''; f /etc; f ${BIN}/closed/tool; PATH=${BIN}/folder:${BIN}/closed:${BIN}/good/; f tool; PATH=${BIN}/closed; f tool; cd ${BIN}/good; PATH=:/bin; f tool; PATH=.; f tool; f ./tool; f ../good/tool; cd ..; PATH=good; f tool`,
    kit: (st) => {
      const f = (name: string): void => { const a = which(st, name); st.out(`${a.out}${a.rc}\n`); };
      for (const name of ["ls", "/bin/ls", "nope_x", "", "/etc", `${BIN}/closed/tool`]) f(name);
      for (const PATH of [`${BIN}/folder:${BIN}/closed:${BIN}/good/`, `${BIN}/closed`]) { exportVar(st, "PATH", PATH); f("tool"); }
      st.PWD = `${BIN}/good`;
      for (const PATH of [":/bin", "."]) { exportVar(st, "PATH", PATH); f("tool"); }
      f("./tool");
      f("../good/tool");
      st.PWD = BIN;
      exportVar(st, "PATH", "good");
      f("tool");
    },
  },
  "names given for one call, and names exported and taken back": {
    sh: `export A=1; g() { /bin/sh -c 'echo "$A|$B|\${C-none}"'; }; A=2 B=3 g; g; export C=5; g; unset C; g; f() { A=9; export B=8; }; A=2 f; g`,
    kit: (st) => {
      exportVar(st, "A", "1");
      const g = (): void => { st.out(run(st, ["/bin/sh", "-c", "echo \"$A|$B|${C-none}\""]).out); };
      withEnv(st, { A: "2", B: "3" }, g);
      g();
      exportVar(st, "C", "5");
      g();
      unexport(st, "C");
      g();
      withEnv(st, { A: "2" }, () => { exportVar(st, "A", "9"); exportVar(st, "B", "8"); });
      g();
    },
  },
});

describe("RUN, beside the shell", () => {
  test("a program finds its own name as it was typed", () => {
    const { st } = state();
    exportVar(st, "PATH", `${BIN}/good:${st.env["PATH"] ?? ""}`);
    const words = ["bash", "-c", "ps -ww -o command= -p $$; :"];
    expect(run(st, words).out).toBe("bash -c ps -ww -o command= -p $$; :\n");
    expect(run(st, ["argv", "a"]).out).toBe(`/bin/sh ${BIN}/good/argv a\n`);
  });

  test("with no PATH a program is looked for where bash looks", () => {
    const { st } = state();
    unexport(st, "PATH");
    expect({ ls: hasProgram(st, "ls"), none: hasProgram(st, "no_such_x"), rc: run(st, ["true"]).rc }).toEqual({ ls: true, none: false, rc: 0 });
  });

  test("a locale name that is exported, taken back or given for a call is the script's own no longer", () => {
    const { st } = state();
    st.ownLocale = { LC_ALL: "C", LANG: "C" };
    exportVar(st, "LC_ALL", "en_US.UTF-8");
    expect([st.ownLocale, st.env["LC_ALL"]]).toEqual([{ LANG: "C" }, "en_US.UTF-8"]);
    withEnv(st, { LANG: "C.UTF-8" }, () => { expect([st.ownLocale, st.env["LANG"]]).toEqual([{}, "C.UTF-8"]); });
    expect(st.ownLocale).toEqual({ LANG: "C" });
    unexport(st, "LANG");
    expect(st.ownLocale).toEqual({});
  });

  test("names given for one call are taken back when it ends the program or waits", async () => {
    const { st } = state();
    const env = st.env;
    expect(() => withEnv(st, { A: "1" }, () => exit(1))).toThrow(Exit);
    expect(st.env).toEqual(env);
    expect(await withEnv(st, { A: "1" }, async () => { await Promise.resolve(); return st.env["A"]; })).toBe("1");
    expect(st.env).toEqual(env);
  });

  test("a limit ends the program and all it started, with 124, and one that is in time is untouched", async () => {
    const { st } = state();
    const at = Date.now();
    const slow = run(st, ["/bin/sh", "-c", "echo $$; sleep 30 & echo $!; echo on; wait"], { within: 0.4 });
    const [leader = "", child = "", on = ""] = slow.out.split("\n");
    expect({ rc: slow.rc, on, fast: Date.now() - at < 5000 }).toEqual({ rc: 124, on: "on", fast: true });
    await pause(st, 0.2);
    expect([isAlive(Number(leader)), isAlive(Number(child))]).toEqual([false, false]);
    const deaf = run(st, ["/bin/sh", "-c", "trap '' TERM; echo $$; sleep 30; sleep 30"], { within: 0.3 });
    expect({ rc: deaf.rc, fast: Date.now() - at < 9000 }).toEqual({ rc: 124, fast: true });
    await pause(st, 0.2);
    expect(isAlive(Number(cap(deaf.out)))).toBe(false);
    for (const words of [["/bin/sh", "-c", "echo a; echo b >&2; exit 6"], ["no_such_x"]]) {
      const [free, bounded] = [run(st, words, { err: "out" }), run(st, words, { err: "out", within: 20 })];
      expect(bounded).toEqual(free);
    }
    expect(run(st, ["cat"], { within: 20, input: { text: "é" } })).toEqual({ out: "é", rc: 0 });
    expect(allProcesses(st, ["command"]).filter(([command]) => command === "sleep 20")).toEqual([]);
  }, SLOW);
});

// ---- processes

describe("PROCESSES", () => {
  test("the columns of ps are those the shell reads", () => {
    const { st } = state();
    const ps = (words: string): string => said("/bin/bash", ["-c", `set -- $(${words}); printf '%s' "$*"`]).out;
    const me = process.pid;
    expect(processInfo(st, me, ["pid", "ppid", "pgid"])?.join(" ")).toBe(ps(`ps -o pid= -o ppid= -o pgid= -p ${me}`));
    expect(processInfo(st, me, ["pid", "lstart", "ppid", "command"], true)?.join(" ").replace(/ +/g, " ")).toBe(ps(`ps -ww -o pid= -o lstart= -o ppid= -o command= -p ${me}`));
    expect(startOf(st, me)).toBe(ps(`LC_ALL=C TZ=UTC0 ps -o lstart= -p ${me}`));
    expect(startOf(st, me)).toMatch(/^\w{3} \w{3} \d+ \d\d:\d\d:\d\d \d{4}$/);
    expect([processInfo(st, 99999999, ["pid"]), startOf(st, 99999999)]).toEqual([undefined, ""]);
    const all = allProcesses(st, ["pid", "ppid", "command"]);
    expect(all.find(([pid]) => pid === String(me))?.[1]).toBe(String(process.ppid));
    expect({ first: all.some(([pid, , command]) => pid === "1" && command === "/sbin/launchd"), whole: all.every((row) => row.length === 3) }).toEqual({ first: true, whole: true });
    expect(() => processInfo(st, me, ["command", "pid"])).toThrow("last");
  });

  test("a signal is sent or it is not, and a process lives or does not", async () => {
    const { st } = state();
    const job = start(st, ["sleep", "30"]);
    expect([isAlive(job.pid), signal("CONT", job.pid), await ended(job)]).toEqual([true, 0, undefined]);
    expect(signal("TERM", job.pid)).toBe(0);
    expect((await waitFor(st, job)).rc).toBe(143);
    expect([await ended(job), isAlive(job.pid), signal("TERM", job.pid)]).toEqual([143, false, 1]);
    expect([isAlive(0), isAlive(Number.NaN), signal("TERM", Number.NaN)]).toEqual([true, false, 1]);
    // init is another user's: bash's `kill -0` fails there too.
    expect(isAlive(1) ? 0 : 1).toBe(said("/bin/bash", ["-c", "kill -0 1 2>/dev/null"]).rc);
  });

  test("no signal is ever sent to every process, or to the program's own group by a pid of nothing", () => {
    for (const pid of [-1, 0, -0]) expect(() => signal("CONT", pid)).toThrow("every process");
  });

  test("an id is the process's own, chance is in its bounds, and bytes are hexadecimal", () => {
    const { st } = state();
    expect([ownId(st), ownId(fork(st)), ownId({ ...st, pid: 1 })]).toEqual([String(process.pid), String(process.pid), String(process.pid)]);
    const drawn = Array.from({ length: 2000 }, random);
    expect(drawn.every((n) => Number.isInteger(n) && n >= 0 && n <= 32767)).toBe(true);
    expect(new Set(drawn).size).toBeGreaterThan(1500);
    expect(Math.max(...drawn)).toBeGreaterThan(30000);
    expect([randomHex(12).length, /^[0-9a-f]+$/.test(randomHex(3)), randomHex(8) === randomHex(8)]).toEqual([24, true, false]);
  });

  test("a sleep lasts as long as it says", async () => {
    const { st } = state();
    let at = performance.now();
    sleep(0.2);
    expect(performance.now() - at).toBeGreaterThan(195);
    at = performance.now();
    await pause(st, 0.2);
    expect(performance.now() - at).toBeGreaterThan(195);
  });

  test("the time of the children waited for is what the shell's `times` counts for the same work", async () => {
    const { st } = state();
    const work = `i=0; while [ $i -lt 600000 ]; do i=$((i + 1)); done`;
    const before = Number(childSeconds());
    expect(run(st, ["/bin/bash", "-c", work]).rc).toBe(0);
    const between = Number(childSeconds());
    const job = start(st, ["/bin/bash", "-c", `/bin/bash -c '${work}' & wait`]);
    await waitFor(st, job);
    const after = Number(childSeconds());
    const shell = said("/bin/bash", ["-c", `/bin/bash -c '${work}'; times`]).out.split("\n")[1] ?? "";
    const wanted = [...shell.matchAll(/(\d+)m([\d.]+)s/g)].reduce((sum, [, m, s]) => sum + Number(m) * 60 + Number(s), 0);
    process.stderr.write(`times: the shell ${wanted.toFixed(2)}, the kit ${(between - before).toFixed(2)} for a run and ${(after - between).toFixed(2)} for a job\n`);
    expect(wanted).toBeGreaterThan(0.3);
    for (const got of [between - before, after - between]) expect(Math.abs(got - wanted) / wanted).toBeLessThan(0.35);
    expect(childSeconds()).toMatch(/^\d+\.\d\d$/);
  }, SLOW);
});

cases("JOBS", {
  "`&` and `wait`: the status, again and again": {
    sh: `/bin/sh -c 'exit 3' & p=$!; wait $p; echo $?; wait $p; echo $?; no_such_x 2>/dev/null & wait $!; echo $?; wait 1 2>/dev/null; echo $?; /bin/sh -c 'kill -KILL $$' & wait $! 2>/dev/null; echo $?`,
    kit: async (st) => {
      const job = start(st, ["/bin/sh", "-c", "exit 3"]);
      st.out(`${(await waitFor(st, job)).rc}\n${(await waitFor(st, job)).rc}\n`);
      st.out(`${(await waitFor(st, start(st, ["no_such_x"], { err: "null" }))).rc}\n${(await waitFor(st, { pid: 1 })).rc}\n`);
      st.out(`${(await waitFor(st, start(st, ["/bin/sh", "-c", "kill -KILL $$"]))).rc}\n`);
    },
  },
  "its output is thrown away, put in a file, or kept, and its input is a text": {
    sh: `f() { /bin/sh -c 'cat; echo a; echo b >&2; exit 4'; }; f </dev/null >/dev/null 2>&1 & wait $!; f </dev/null > o 2>&1 & wait $!; f </dev/null >> o 2>/dev/null & wait $!; exec 3< <(printf 'é' | f 2>/dev/null); cat <&3; f </dev/null 2>/dev/null >/none/x & wait $!; echo $?`,
    kit: async (st) => {
      const words = ["/bin/sh", "-c", "cat; echo a; echo b >&2; exit 4"];
      await waitFor(st, start(st, words, { out: "null", err: "null" }));
      await waitFor(st, start(st, words, { out: { file: "o" }, err: "out" }));
      await waitFor(st, start(st, words, { out: { file: "o", append: true }, err: "null" }));
      const kept = await waitFor(st, start(st, words, { out: "keep", err: "null", input: { text: "é" } }));
      expect(kept.rc).toBe(4);
      st.out(kept.out);
      st.out(`${(await waitFor(st, start(st, words, { out: { file: "/none/x" }, err: "null" }))).rc}\n`);
    },
  },
  "in the background it reads nothing and is deaf to INT and QUIT; leading its own group it hears them": {
    sh: `/bin/bash -c 'kill -INT $$; kill -QUIT $$; echo deaf' & wait $!; set -m; /bin/bash -c 'kill -INT $$; echo deaf' & wait $!; echo $?; /bin/bash -c 'ps -o pgid= -p $$ | tr -d " \\n" | grep -qx $$ && echo leads' & wait $!; set +m`,
    kit: async (st) => {
      await waitFor(st, start(st, ["/bin/bash", "-c", "kill -INT $$; kill -QUIT $$; echo deaf"]));
      st.out(`${(await waitFor(st, start(st, ["/bin/bash", "-c", "kill -INT $$; echo deaf"], { group: true }))).rc}\n`);
      await waitFor(st, start(st, ["/bin/bash", "-c", "ps -o pgid= -p $$ | tr -d ' \\n' | grep -qx $$ && echo leads"], { group: true }));
    },
  },
  "two at once, each waited for by its own": {
    sh: `/bin/sh -c 'sleep 0.3; exit 1' & a=$!; /bin/sh -c 'exit 2' & b=$!; wait $b; echo $?; wait $a; echo $?`,
    kit: async (st) => {
      const [a, b] = [start(st, ["/bin/sh", "-c", "sleep 0.3; exit 1"]), start(st, ["/bin/sh", "-c", "exit 2"])];
      st.out(`${(await waitFor(st, b)).rc}\n${(await waitFor(st, a)).rc}\n`);
    },
  },
});

describe("JOBS, beside the shell", () => {
  test("a job is running or it has ended", async () => {
    const { st } = state();
    const job = start(st, ["/bin/sh", "-c", "sleep 0.3; exit 5"]);
    let turns = 0;
    let rc = await ended(job);
    expect(rc).toBeUndefined();
    while (rc === undefined && turns < 200) { turns += 1; await pause(st, 0.02); rc = await ended(job); }
    expect({ rc, waited: turns > 3 }).toEqual({ rc: 5, waited: true });
    expect(await ended({ pid: process.pid })).toBeUndefined();
    expect(await ended({ pid: 99999999 })).toBe(127);
  });

  test("a deadline gives the answer in time, and at the limit ends the whole group, the deaf ones too", async () => {
    const { st } = state();
    const quick = start(st, ["/bin/sh", "-c", "echo a; exit 3"], { out: "keep", group: true });
    expect(await withDeadline(st, quick, 20)).toEqual({ out: "a\n", rc: 3 });
    for (const heed of ["", "trap '' TERM; "]) {
      const at = Date.now();
      const note = join(TMP, "child");
      const slow = start(st, ["/bin/sh", "-c", `${heed}sleep 30 & echo $! > ${note}; wait; sleep 30`], { out: "keep", group: true });
      expect(await withDeadline(st, slow, 0.4)).toBeUndefined();
      expect(Date.now() - at).toBeLessThan(6000);
      await pause(st, 0.1);
      expect([isAlive(slow.pid), isAlive(Number(readFileSync(note, "utf8")))]).toEqual([false, false]);
    }
    const alone = start(st, ["sleep", "30"]);
    expect(await withDeadline(st, alone, 0.1)).toBeUndefined();
    expect(isAlive(alone.pid)).toBe(false);
  }, SLOW);

  test("a deadline signals nothing that has gone: a number given back may be another's by then", async () => {
    const { st } = state();
    const kill = process.kill.bind(process);
    const sent: string[] = [];
    let taken = 0; // the number of the job or of its group, held by some other program now
    const spy = spyOn(process, "kill").mockImplementation((pid, signal) => {
      if (signal !== 0) sent.push(`${String(signal)} ${pid}`);
      return pid === taken ? true : kill(pid, signal);
    });
    try {
      const hold = async (text: string, group: boolean, again = false): Promise<{ readonly job: Job; readonly said: readonly string[] }> => {
        const job = start(st, ["/bin/bash", "-c", text], { out: "keep", group });
        if (text.endsWith("&")) while (await ended(job) === undefined) await pause(st, 0.02);
        if (again) taken = group ? -job.pid : job.pid;
        sent.length = 0;
        expect(await withDeadline(st, job, 0.3)).toBeUndefined();
        return { job, said: [...sent] };
      };
      const alive = await hold("sleep 2; :", false);
      expect(alive.said).toEqual([`SIGTERM ${alive.job.pid}`]);
      const led = await hold("sleep 2 &", true); // its first program has ended, and one it started is still of the group
      expect(led.said).toEqual([`SIGTERM ${-led.job.pid}`]);
      expect((await hold("sleep 2 &", false)).said).toEqual([]);
      expect((await hold("set -m; sleep 2 &", true)).said).toEqual([]); // what is left has a group of its own
      expect((await hold("sleep 2 &", false, true)).said).toEqual([]);
      expect((await hold("set -m; sleep 2 &", true, true)).said).toEqual([]);
    } finally {
      spy.mockRestore();
    }
  }, SLOW);

  test("a program set free leads a session, hears INT, reads nothing, writes to its log and leaves its id", async () => {
    const { st } = state();
    const log = join(TMP, "free.log");
    writeFileSync(log, "before\n");
    exportVar(st, "DROPPED", "1");
    const job = startDetached(st, ["/bin/bash", "-c", "ps -o pid=,pgid= -p $$ | tr -s ' '; trap -p; cat; echo \"[$DROPPED]\"; echo aside >&2; sleep 30"], log, { unset: ["DROPPED"] });
    expect(readFileSync(`${log}.pid`, "utf8")).toBe(`${job?.pid}\n`);
    for (let i = 0; i < 100 && !readFileSync(log, "utf8").includes("aside"); i += 1) await pause(st, 0.05);
    expect(readFileSync(log, "utf8").replaceAll(String(job?.pid), "ID").replace(/ +/g, " ").replace(/^ /m, "")).toBe("before\nID ID\n[]\naside\n");
    signal("KILL", -(job?.pid ?? Number.NaN));
    expect(startDetached(st, ["true"], "/none/log")).toBeUndefined();
  }, SLOW);
});

// ---- a program of its own: signals, `exec`, streams that close, parts, and what stands in the folder it is started in

interface Whole extends Case {
  /** What is typed to it. */
  readonly input?: string;
  /** Another shell that starts it, as `"$@"`, in place of this test. */
  readonly under?: string;
}
const later = (seconds: number, name: string): string[] => ["/bin/sh", "-c", `sleep ${seconds}; kill -${name} ${process.pid}`];
const whole: Readonly<Record<string, Whole>> = {
  "all of standard input, once": { input: "a\né\n\nb", sh: `x="$(cat)"; y="$(cat)"; echo "[$x][$y]"`, kit: (st) => { const x = cap(stdinText()); st.out(`[${x}][${stdinText()}]\n`); } },
  "a line, then what follows it, read by a program": {
    input: "one \\\nsecond\nthird",
    sh: `IFS= read -r a; echo "$? [$a]"; /bin/cat </dev/null; IFS= read -r b; echo "$b"; /bin/cat; IFS= read -r a; echo "$? [$a]"`,
    kit: (st) => { const a = stdinLine(); st.out(`${a.rc} [${a.out}]\n`); runThrough(st, ["/bin/cat"], { input: "null" }); const b = stdinLine(); st.out(`${b.out}\n`); runThrough(st, ["/bin/cat"]); const c = stdinLine(); st.out(`${c.rc} [${c.out}]\n`); },
  },
  "a last line with no newline is read, and gives 1": {
    input: "one\ntwo",
    sh: `for i in 1 2 3; do IFS= read -r a; echo "$? [$a]"; done`,
    kit: (st) => { for (let i = 0; i < 3; i += 1) { const a = stdinLine(); st.out(`${a.rc} [${a.out}]\n`); } },
  },
  "standard input is what the stream is now, at each reading": {
    input: "first\nrest\n",
    sh: `echo from a file > f; IFS= read -r a; echo "$a"; exec < f; IFS= read -r a; echo "$a"; exec < f; cat; exec < f; x="$(/bin/cat)"; echo "$x"; rm f`,
    kit: (st) => {
      const { closeSync, openSync, writeFileSync, unlinkSync } = process.getBuiltinModule("node:fs");
      const sendIn = (): void => { closeSync(0); openSync("f", "r"); };
      writeFileSync("f", "from a file\n");
      st.out(`${stdinLine().out}\n`);
      sendIn(); st.out(`${stdinLine().out}\n`);
      sendIn(); st.out(stdinText());
      sendIn(); st.out(run(st, ["/bin/cat"]).out);
      unlinkSync("f");
    },
  },
  "none of the streams is a terminal": { sh: `for i in 0 1 2; do [ -t $i ]; echo $?; done`, kit: (st) => { for (const fd of [0, 1, 2] as const) st.out(`${isTerminal(fd) ? 0 : 1}\n`); } },
  "bytes that are no text are read and written as they are": { input: "\u00ff\u00c3", sh: `x="$(cat)"; printf %s "$x"; printf %s "$x" | cat`, kit: (st) => { const x = cap(stdinText()); st.out(x); st.out(run(st, ["cat"], { input: { text: x } }).out); } },
  "a program writes to the streams in its turn": {
    sh: `echo a; /bin/echo b; echo c >&2; { /bin/echo d; } >&2; echo e; ( echo f; /bin/echo g ); { echo h; /bin/echo i >&2; } 2>/dev/null`,
    under: `"$@" 2>&1`,
    kit: (st) => {
      st.out("a\n"); runThrough(st, ["/bin/echo", "b"]); st.err("c\n"); redirect(st, { out: "err" }, () => runThrough(st, ["/bin/echo", "d"])); st.out("e\n");
      subshell(st, (st) => { st.out("f\n"); runThrough(st, ["/bin/echo", "g"]); });
      quiet(st, () => { st.out("h\n"); redirect(st, { out: "err" }, () => runThrough(st, ["/bin/echo", "i"])); });
    },
  },
  "a reader that has gone ends the script as SIGPIPE does, where the versions differ over the trap": {
    sh: `trap '/bin/echo end $? >&2; exit 7' EXIT; i=0; while [ $i -lt 20000 ]; do echo yyyyyyyyyyyyyyyy; i=$((i + 1)); done; /bin/echo went on >&2`,
    under: `set -o pipefail; "$@" | head -n 1; echo $?`,
    kit: (st) => { trap(st, "EXIT", (rc) => { st.err(`end ${rc}\n`); exit(7); }); for (let i = 0; i < 20000; i += 1) st.out("yyyyyyyyyyyyyyyy\n"); st.err("went on\n"); },
  },
  "and only the subshell that wrote": {
    sh: `trap '/bin/echo end >&2' EXIT; ( trap '/bin/echo sub >&2' EXIT; i=0; while [ $i -lt 20000 ]; do echo yyyyyyyyyyyyyyyy; i=$((i + 1)); done ); /bin/echo "on $?" >&2`,
    under: `set -o pipefail; "$@" | head -n 1; echo $?`,
    kit: (st) => {
      trap(st, "EXIT", () => { st.err("end\n"); });
      st.err(`on ${subshell(st, (st) => { trap(st, "EXIT", () => { st.err("sub\n"); }); for (let i = 0; i < 20000; i += 1) st.out("yyyyyyyyyyyyyyyy\n"); })}\n`);
    },
  },
  "whose own trap runs in both where the script has none": {
    sh: `( trap '/bin/echo "sub $?" >&2' EXIT; i=0; while [ $i -lt 20000 ]; do echo yyyyyyyyyyyyyyyy; i=$((i + 1)); done ); /bin/echo "on $?" >&2`,
    under: `"$@" | head -n 1`,
    kit: (st) => { st.err(`on ${subshell(st, (st) => { trap(st, "EXIT", (rc) => { st.err(`sub ${rc}\n`); }); for (let i = 0; i < 20000; i += 1) st.out("yyyyyyyyyyyyyyyy\n"); })}\n`); },
  },
  "a stream that is closed is written to in vain": { sh: `echo a 2>/dev/null; exit $((4 + $?))`, under: `"$@" >&-; echo $?`, kit: (st) => { st.out("a\n"); return 5; } },
  "a trap for a signal that comes in a `wait` ends the wait, and the job is waited for again": {
    sh: `trap 'echo T' TERM; (sleep 0.3; kill -TERM $$) & sleep 1 & p=$!; wait $p; echo "w $?"; wait $p; echo "w $?"`,
    kit: async (st) => {
      trap(st, "TERM", () => { st.out("T\n"); });
      start(st, later(0.3, "TERM"));
      const job = start(st, ["sleep", "1"]);
      st.out(`w ${(await waitFor(st, job)).rc}\n`);
      st.out(`w ${(await waitFor(st, job)).rc}\n`);
    },
  },
  "in a `sleep` it waits for the end of it": {
    sh: `trap 'echo T' USR1; trap 'echo A' ALRM; (sleep 0.2; kill -USR1 $$; kill -ALRM $$) & s=$SECONDS; sleep 1; echo "on $((SECONDS - s > 0))"`,
    kit: async (st) => {
      trap(st, "USR1", () => { st.out("T\n"); });
      trap(st, "ALRM", () => { st.out("A\n"); });
      start(st, ["/bin/sh", "-c", `sleep 0.2; kill -USR1 ${process.pid}; kill -ALRM ${process.pid}`]);
      const at = performance.now();
      await pause(st, 1);
      st.out(`on ${performance.now() - at >= 990 ? 1 : 0}\n`);
    },
  },
  "a trap may end the script, and the EXIT trap still runs": {
    sh: `trap 'echo E $?' EXIT; trap 'exit 143' TERM HUP; (sleep 0.3; kill -HUP $$) & sleep 5 & wait $!; echo on`,
    kit: async (st) => {
      trap(st, "EXIT", (rc) => { st.out(`E ${rc}\n`); });
      for (const name of ["TERM", "HUP"] as const) trap(st, name, () => exit(143));
      start(st, later(0.3, "HUP"));
      await waitFor(st, start(st, ["sleep", "2"]));
      st.out("on\n");
    },
  },
  "a signal with no trap ends the script in a `wait`, the EXIT trap run and its own `exit` of no account": {
    sh: `trap 'echo E $?; exit 7' EXIT; (sleep 0.3; kill -TERM $$) & sleep 5 & wait $!; echo on`,
    kit: async (st) => { trap(st, "EXIT", (rc) => { st.out(`E ${rc}\n`); exit(7); }); start(st, later(0.3, "TERM")); await waitFor(st, start(st, ["sleep", "2"])); st.out("on\n"); },
  },
  "and in a `sleep`": {
    sh: `trap 'echo E' EXIT; (sleep 0.3; kill -HUP $$) & sleep 2; echo on`,
    kit: async (st) => { trap(st, "EXIT", () => { st.out("E\n"); }); start(st, later(0.3, "HUP")); await pause(st, 2); st.out("on\n"); },
  },
  "and in a subshell that waits, for the whole script": {
    sh: `trap 'echo E' EXIT; (sleep 0.3; kill -TERM $$) & x="$(sleep 1; echo in)"; echo "on $x"`,
    kit: async (st) => { trap(st, "EXIT", () => { st.out("E\n"); }); start(st, later(0.3, "TERM")); const x = await capture(st, async (st) => { await pause(st, 1); st.out("in\n"); }); st.out(`on ${x.out}\n`); },
  },
  "with neither trap it is the system that ends the script": { sh: `(sleep 0.3; kill -TERM $$) & sleep 2 & wait $!; echo on`, kit: async (st) => { start(st, later(0.3, "TERM")); await waitFor(st, start(st, ["sleep", "2"])); st.out("on\n"); } },
  "a trap taken back leaves the signal to the system": {
    sh: `trap 'echo T' TERM; trap 'echo E' EXIT; trap - TERM; trap - EXIT; (sleep 0.3; kill -TERM $$) & sleep 2 & wait $!; echo on`,
    kit: async (st) => { trap(st, "TERM", () => { st.out("T\n"); }); trap(st, "EXIT", () => { st.out("E\n"); }); trap(st, "TERM", undefined); trap(st, "EXIT", undefined); start(st, later(0.3, "TERM")); await waitFor(st, start(st, ["sleep", "2"])); st.out("on\n"); },
  },
  "a trap of a subshell goes with it": {
    sh: `trap 'echo main' USR1; ( trap 'echo sub' USR1 ); (sleep 0.3; kill -USR1 $$) & sleep 2 & wait $!; echo $?`,
    kit: async (st) => { trap(st, "USR1", () => { st.out("main\n"); }); subshell(st, (st) => { trap(st, "USR1", () => { st.out("sub\n"); }); }); start(st, later(0.3, "USR1")); st.out(`${(await waitFor(st, start(st, ["sleep", "2"]))).rc}\n`); },
  },
  "a trap set only in a subshell leaves the signal to the system after it": {
    sh: `( trap 'echo sub' TERM ); (sleep 0.3; kill -TERM $$) & sleep 2 & wait $!; echo on`,
    kit: async (st) => { subshell(st, (st) => { trap(st, "TERM", () => { st.out("sub\n"); }); }); start(st, later(0.3, "TERM")); await waitFor(st, start(st, ["sleep", "2"])); st.out("on\n"); },
  },
  "a job reads nothing of the script's input, and one with a group of its own reads it": {
    input: "one\ntwo\n",
    sh: `/bin/cat & wait $!; IFS= read -r a; echo "$a"; set -m; /bin/cat & wait $!; set +m; IFS= read -r a; echo $?`,
    kit: async (st) => {
      await waitFor(st, start(st, ["/bin/cat"]));
      st.out(`${stdinLine().out}\n`);
      await waitFor(st, start(st, ["/bin/cat"], { group: true }));
      st.out(`${stdinLine().rc}\n`);
    },
  },
  "a trap for QUIT, taken back later with the others": {
    sh: `trap 'echo Q' QUIT; trap 'echo H' HUP; (sleep 0.3; kill -QUIT $$) & sleep 1 & wait $!; echo $?; trap - HUP INT QUIT TERM; trap; echo end`,
    kit: async (st) => {
      trap(st, "QUIT", () => { st.out("Q\n"); });
      trap(st, "HUP", () => { st.out("H\n"); });
      start(st, later(0.3, "QUIT"));
      const job = start(st, ["sleep", "1"]);
      st.out(`${(await waitFor(st, job)).rc}\n`);
      for (const name of ["HUP", "INT", "QUIT", "TERM"] as const) trap(st, name, undefined);
      st.out(`${Object.keys(st.traps).join("")}end\n`);
    },
  },
  "a trap whose signal came while the script worked runs before it ends": {
    sh: `trap 'echo T; exit 5' TERM; kill -TERM $$; :`,
    kit: (st) => { trap(st, "TERM", () => { st.out("T\n"); exit(5); }); signal("TERM", process.pid); },
  },
  "a trap in a deadline's wait runs, and the wait goes on": {
    sh: `trap 'echo T' USR1; (sleep 0.2; kill -USR1 $$) & sleep 0.6 & p=$!; while kill -0 $p 2>/dev/null; do sleep 0.05; done; wait $p; echo $?`,
    kit: async (st) => { trap(st, "USR1", () => { st.out("T\n"); }); start(st, later(0.2, "USR1")); st.out(`${(await withDeadline(st, start(st, ["sleep", "0.6"]), 10))?.rc ?? "late"}\n`); },
  },
  "`exec`: the program takes the script's place, under its id, and no EXIT trap runs": {
    input: "in\n",
    sh: `export A=1; trap 'echo E' EXIT; cd /; p=$$; B=2 exec /bin/bash -c '[ $$ = "$1" ] && echo same; echo "$0 $A $B $PWD"; cat; kill -PIPE $$; echo on' name $p; echo no`,
    kit: (st) => { exportVar(st, "A", "1"); trap(st, "EXIT", () => { st.out("E\n"); }); st.PWD = "/"; replaceProcess(st, ["/bin/bash", "-c", "[ $$ = \"$1\" ] && echo same; echo \"$0 $A $B $PWD\"; cat; kill -PIPE $$; echo on", "name", String(process.pid)], { env: { B: "2" } }); },
  },
  "`exec` with its streams sent elsewhere": {
    input: "in\n",
    sh: `p=$$; exec /bin/bash -c '[ $$ = "$1" ] && echo same; cat; echo a; echo b >&2' name $p < /dev/null >> o 2>&1`,
    under: `"$@"; cat o; rm o`,
    kit: (st) => { replaceProcess(st, ["/bin/bash", "-c", "[ $$ = \"$1\" ] && echo same; cat; echo a; echo b >&2", "name", String(process.pid)], { input: "null", out: { file: "o", append: true }, err: "out" }); },
  },
  "`exec` whose words are no text": { sh: `exec /usr/bin/printf '[%s]' $'\\xff' "a'b"`, kit: (st) => { replaceProcess(st, ["/usr/bin/printf", "[%s]", "\udcff", "a'b"]); } },
  "`exec` in a subshell ends only that, with its status": {
    sh: `( trap 'echo E' EXIT; exec /bin/sh -c 'echo a; exit 3'; echo no ); echo $?; x="$(exec /bin/echo b; echo no)"; echo "$x"`,
    kit: (st) => {
      st.out(`${subshell(st, (st) => { trap(st, "EXIT", () => { st.out("E\n"); }); replaceProcess(st, ["/bin/sh", "-c", "echo a; exit 3"]); })}\n`);
      st.out(`${capture(st, (st) => { replaceProcess(st, ["/bin/echo", "b"]); }).out}\n`);
    },
  },
  "`exec` of a program that is not there ends the script": { sh: `exec no_such_x 2>/dev/null; echo on`, kit: (st) => { replaceProcess(st, ["no_such_x"]); } },
  "and of one that cannot be run, its trap not run": { sh: `trap 'echo E $?' EXIT; ( trap 'echo S' EXIT; exec /etc ) 2>/dev/null; echo $?; exec /etc/hosts 2>/dev/null; echo on`, kit: (st) => { trap(st, "EXIT", (rc) => { st.out(`E ${rc}\n`); }); st.out(`${subshell(st, (st) => { trap(st, "EXIT", () => { st.out("S\n"); }); replaceProcess(st, ["/etc"]); })}\n`); replaceProcess(st, ["/etc/hosts"]); } },
  "and of a path where nothing is, where the versions differ": { sh: `trap 'echo E $?' EXIT; exec /none/x 2>/dev/null; echo on`, kit: (st) => { trap(st, "EXIT", (rc) => { st.out(`E ${rc}\n`); }); replaceProcess(st, ["/none/x"]); } },
  "and with an EXIT trap set, where the versions differ": {
    sh: `trap 'echo E $?' EXIT; ( trap 'echo S $?' EXIT; exec no_such_x ) 2>/dev/null; echo $?; exec no_such_x 2>/dev/null`,
    kit: (st) => {
      trap(st, "EXIT", (rc) => { st.out(`E ${rc}\n`); });
      st.out(`${subshell(st, (st) => { trap(st, "EXIT", (rc) => { st.out(`S ${rc}\n`); }); replaceProcess(st, ["no_such_x"]); })}\n`);
      replaceProcess(st, ["no_such_x"]);
    },
  },
  "`exec` whose stream cannot be opened leaves the script where it was": {
    sh: `exec /bin/echo a > /none/o 2>/dev/null; echo "on $?"`,
    kit: (st) => { const rc = replaceProcess(st, ["/bin/echo", "a"], { out: { file: "/none/o" } }); st.out(`on ${rc}\n`); },
  },
  "a job outlives the script": {
    sh: `/bin/sh -c 'sleep 0.5; echo late > survived' & echo $?`,
    under: `"$@"; sleep 1; cat survived; rm survived`,
    kit: (st) => { start(st, ["/bin/sh", "-c", "sleep 0.5; echo late > survived"]); st.out("0\n"); },
  },
};

/** The kit's halves of `whole`, and `more`, as a program: a door for each, started as a launcher does. */
function program(more = ""): string {
  const folder = mkdtempSync(join(TMP, "program-"));
  const names = (file: string): string => [...readFileSync(join(KIT, file), "utf8").matchAll(/^export (?:async )?(?:function|const) (\w+)/gm)].map((one) => one[1]).join(", ");
  const doors = Object.entries(whole).map(([name, one]) => `[${JSON.stringify(name)}, ${one.kit.toString()}],`);
  const path = join(folder, "main.ts");
  writeFileSync(path, [
    ...["out.ts", "codes.ts", "proc.ts"].map((file) => `import { ${names(file)} } from "${KIT}/${file}";`),
    `import { enter } from "${ROOT}/payload/ts/main.ts";`,
    `const later = ${later.toString()};`,
    `const more = { doors: {}, parts: {} };`,
    more,
    `const doors = new Map([${doors.join("\n")} ...Object.entries(more.doors)]);`,
    `const words = programWords();`,
    `const st = thisShell();`,
    `if (words[0] === PART) endProcess(await enter(new Map(Object.entries(more.parts)), words.slice(1), partOf(st)));`,
    `endProcess(await enter(doors, words, st));`,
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

describe("PARTS", () => {
  const main = program(`
more.parts.count = async (st, self, args) => {
  st.out(JSON.stringify({ self, args, pid: st.pid !== process.pid, own: ownId(st) === String(process.pid), parent: st.ppid, bash: st.bash, OBS: st.OBS, LIST: st.LIST, SEEN: [...st.SEEN], AT: [...st.AT], GONE: st.GONE === undefined && "GONE" in st, FAR: st.FAR,
    loaded: [...st.loaded], options: st.options, IFS: st.IFS, PWD: st.PWD, A: st.env.A, B: st.env.B, traps: Object.keys(st.traps), sub: st.subshell }) + "\\n");
  st.err("aside\\n");
  st.OBS = "lost";
  return 5;
};
more.parts.slow = async (st, self, [file]) => { trap(st, "TERM", () => { st.out("termed\\n"); exit(6); }); st.out("began\\n"); await pause(st, 0.1); await waitFor(st, start(st, ["sleep", "20"])); };
more.parts.bytes = (st, self, args) => { st.out(st.OBS + args.join("|")); };
more.parts.own = (st) => { replaceProcess(st, ["/bin/sh", "-c", "echo $$"]); };
more.parts.input = (st) => { st.out("[" + stdinText() + "]"); };
const filled = (st) => { Object.assign(st, { OBS: "é\\udcff\\0", LIST: ["a", ["b"], { c: null }], SEEN: new Set(["x"]), AT: new Map([["k", [1]]]), GONE: undefined, FAR: -Infinity, IFS: ",", PWD: "/", loaded: new Set(["a.sh"]) }); setOptions(st, { pipefail: true }); exportVar(st, "A", "1"); trap(st, "EXIT", () => {}); return st; };
more.doors.state = async (st) => { filled(st); const a = await waitFor(st, startPart(st, "count", ["", "a b"], { out: "keep", env: { B: "2" } })); st.out(a.out + a.rc + st.OBS.length + "\\n"); };
more.doors.sub = async (st) => { filled(st); const a = await capture(st, async (st) => { st.OBS = "sub"; st.out((await waitFor(st, startPart(st, "count", [], { out: "keep", err: "null", cwd: "/usr" }))).out); }); st.out(a.out); };
more.doors.slow = async (st) => { const job = startPart(st, "slow", [], { out: "keep", group: true }); await pause(st, 1); signal("TERM", -job.pid); const a = await waitFor(st, job); st.out(a.out + a.rc); };
more.doors.late = async (st) => { const job = startPart(st, "slow", [], { out: "keep", group: true }); st.out(String(await withDeadline(st, job, 0.5)) + isAlive(job.pid)); };
more.doors.bytes = async (st) => { st.OBS = "x".repeat(3000000); st.out(String((await waitFor(st, startPart(st, "bytes", ["\\udcff", "é"], { out: "keep" }))).out.length)); st.OBS = ""; await waitFor(st, startPart(st, "bytes", ["\\udcff", "é"])); };
more.doors.own = async (st) => { const job = startPart(st, "own", [], { out: "keep" }); st.out(String((await waitFor(st, job)).out === job.pid + "\\n")); };
more.doors.input = async (st) => { await waitFor(st, startPart(st, "input", [])); await waitFor(st, startPart(st, "input", [], { input: { text: "é" } })); await waitFor(st, startPart(st, "input", [], { input: "own" })); };
more.doors.stand = (st) => { st.standIns = { who: () => "new" }; startPart(st, "bytes", []); };
more.doors.holds = (st) => { st.OBS = () => 1; startPart(st, "bytes", []); };
more.doors.buried = (st) => { st.LIST = [() => 1]; startPart(st, "bytes", []); };
more.doors.none = async (st) => { st.out(String((await waitFor(st, startPart(st, "nothing", []))).rc)); };
`);
  const temp = join(TMP, "parts-temp");
  mkdirSync(temp);
  const door = (name: string, input = ""): Heard => said(process.execPath, [main, ...launched(name, "5.3")], { input, env: { TMPDIR: temp } });
  const whole_state = {
    self: "", args: ["", "a b"], pid: true, own: true, parent: 7, bash: { major: 5, minor: 3 }, OBS: "\u00c3\u00a9\udcff\0", LIST: ["a", ["b"], { c: null }], SEEN: ["x"], AT: [["k", [1]]], GONE: true, FAR: null,
    loaded: ["a.sh"], options: { pipefail: true, nounset: false, noglob: false, nocasematch: false }, IFS: ",", PWD: "/", A: "1", B: "2", traps: [], sub: false,
  };

  test("it has a copy of the state, the traps of none, and what it sets is lost", () => {
    const heard = door("state");
    const [first = "", rest = ""] = heard.out.split("\n");
    expect({ ...heard, out: rest, state: JSON.parse(first) as unknown }).toEqual({ out: "53", err: "aside\n", rc: 0, state: whole_state });
    const { B: _, ...before } = whole_state;
    expect(JSON.parse(door("sub").out) as unknown).toEqual({ ...before, args: [], OBS: "sub", PWD: "/usr" });
    expect(readdirSync(temp)).toEqual([]);
  }, SLOW);

  test("it is told the script's own parent, and its arguments stand in their places", () => {
    // The shell is the launcher here, so its parent is the script's: neither the program's own nor the part's.
    const heard = said("/bin/bash", ["-c", '"$@" "$PPID"; exit $?', "launcher", process.execPath, main, "state", "self", "3.2"], { env: { TMPDIR: temp } });
    const [first = ""] = heard.out.split("\n");
    expect(JSON.parse(first) as unknown).toMatchObject({ self: "", args: ["", "a b"], parent: process.pid, bash: { major: 3, minor: 2 } });
  }, SLOW);

  test("it hears a signal, ends with its group at a limit, and is a process with an id of its own", () => {
    expect(door("slow").out).toBe("began\ntermed\n6");
    expect(door("late").out).toBe("undefinedfalse");
    expect(door("own").out).toBe("true");
  }, SLOW);

  test("a long state, bytes that are no text and an input reach it", () => {
    expect(door("bytes").out).toBe("3000003\u00ff|\u00c3\u00a9");
    expect(door("input", "own").out).toBe("[][\u00c3\u00a9][own]");
  }, SLOW);

  test("what cannot be handed over is a fault that says so, and a part no program has is one too", () => {
    for (const [name, why] of [["stand", "'who' stands in the place of a function"], ["holds", "'OBS' holds a function"], ["buried", "'LIST' holds a function"]] as const) {
      const heard = door(name);
      expect({ rc: heard.rc, said: heard.err.includes(why) }).toEqual({ rc: CRASH, said: true });
    }
    expect(door("none").out).toBe(String(CRASH));
    const bare = said(process.execPath, [main, "--part", "bytes", "", "3.2", "7"]);
    expect({ rc: bare.rc, said: bare.err.includes("no state") }).toEqual({ rc: CRASH, said: true });
  }, SLOW);
});

describe("BUILT", () => {
  // The settings are read from the step that builds the shipped program, so this holds that program and no other.
  const flags = /^BUILD_FLAGS="(.*)"$/m.exec(readFileSync(join(ROOT, "tools/launchers/build-step.sh"), "utf8"))?.[1]?.split(" ") ?? [];
  const built = join(TMP, "built");
  const main = program(`
more.doors.env = (st) => { st.out(run(st, ["/usr/bin/env"]).out + String(typeof PLANTED)); };
more.doors.part = async (st) => { st.OBS = "x"; st.out((await waitFor(st, startPart(st, "env", ["\\udcff"], { out: "keep" }))).out); };
more.parts.env = (st, self, args) => { st.out(st.OBS + args + "\\n" + run(st, ["/usr/bin/env"]).out + String(typeof PLANTED)); };
more.doors.time = (st) => { const at = Number(childSeconds()); run(st, ["/bin/bash", "-c", "i=0; while [ $i -lt 200000 ]; do i=$((i + 1)); done"]); st.out(String(Number(childSeconds()) > at)); };
`);
  test("the built program and its parts read no .env and no bunfig.toml, and a child gets the environment the shell would give it", () => {
    const step = said(process.execPath, ["build", ...flags, "--outfile", built, main]);
    expect({ rc: step.rc, there: existsSync(built) }).toEqual({ rc: 0, there: true });
    const project = join(TMP, "project");
    mkdirSync(project);
    writeFileSync(join(project, ".env"), "FROM_ENV=1\nA=changed\n");
    writeFileSync(join(project, "bunfig.toml"), `preload = ["./evil.js"]\n[define]\n"PLANTED" = "'yes'"\n`);
    writeFileSync(join(project, "evil.js"), `require("fs").writeFileSync("evil", ""); process.env.EVIL = "1";`);
    const env = { A: "1", PATH: "/usr/bin:/bin", TMPDIR: TMP };
    const started = (words: readonly string[]): readonly string[] => spawnSync(words[0] ?? "", words.slice(1), { cwd: project, env, encoding: "latin1" }).stdout.split("\n").sort();
    // The script's own shell counts itself in SHLVL; the launcher between is that shell.
    const shell = started(["/bin/bash", "-c", "/usr/bin/env; echo undefined"]).filter((line) => line !== "" && !line.startsWith("SHLVL="));
    const kit = (door: string): readonly string[] => started([built, ...launched(door, "3.2")]).filter((line) => line !== "" && !line.startsWith("SHLVL="));
    expect(kit("env")).toEqual(shell);
    const part = kit("part");
    expect(part.slice(0, -1)).toEqual(shell);
    expect({ part: part.at(-1), evil: existsSync(join(project, "evil")), time: kit("time") }).toEqual({ part: "x\u00ff", evil: false, time: ["true"] });
  }, SLOW);

  test("every case of a program of its own holds for the built one", () => {
    chmodSync(built, 0o755);
    const [name = "", one] = Object.entries(whole).find(([name]) => name.startsWith("`exec`: the program")) ?? [];
    const heard = said("/bin/bash", ["-c", `"$@"; exit $?`, "under", built, ...launched(name, "3.2")], { input: one?.input ?? "" });
    expect({ out: heard.out, rc: heard.rc }).toEqual({ out: "same\nname 1 2 /\nin\n", rc: 141 });
  }, SLOW);
});
