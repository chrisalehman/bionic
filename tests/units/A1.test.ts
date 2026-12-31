// The base unit: its functions beside the shell's own, on the same calls.
import "../preload.ts";
import { expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, relative } from "node:path";
import { bionic_need, bionic_unloaded, bionic_unread, bionic_unwritten } from "../../payload/ts/scripts/lib/loader.ts";
import { capture, thisShell } from "../../payload/ts/kit/out.ts";
import type { Voice } from "../../payload/ts/shapes.ts";
import { isDefined, LIBRARIES, startState, type State } from "../../payload/ts/state.ts";
import { ROOT } from "../../tools/ts/fenced.ts";
import { MAP } from "../../tools/ts/map.ts";
import { type Call, comparison, shellCopy } from "./compare.ts";

// ---- the loader: a function that a script needs

const LIB = "payload/scripts/lib";
const loader = comparison<State>({ load: [`${LIB}/loader.sh`], state: startState });
/** Functions asked for after each call. The program has a `load` in each module, and the shell has none. */
const PROBES = ["line_value", "line_field_v", "run_open", "plan_read_header", "docs_root", "landing_key", "bionic_load", "load", "poker_part_missing"];
/**
 * Asks for each pair of a library and a function in turn, in a subshell, and tells each status, which of the functions are there
 * then, and what a library's own lines set. A word with a `=` in it sets that name.
 */
const NEEDS = `needs() { (
  while [ $# -gt 0 ]; do
    case "$1" in *=*) eval "$1"; shift; continue ;; esac
    bionic_need "$1" "$2"; printf '%s' "$?"; shift 2
    for f in ${PROBES.join(" ")}; do ! declare -F "$f" >/dev/null || printf ' %s' "$f"; done
    printf ' %s\\n' "$PLAN_BUDGETS"
  done
) }`;
function needs(st: State & Voice, ...words: string[]): string {
  return capture(st, (st) => {
    for (let i = 0; i < words.length;) {
      const word = words[i] ?? "";
      if (word.includes("=")) {
        st.PLAN_BUDGETS = word.slice("PLAN_BUDGETS=".length);
        i += 1;
        continue;
      }
      st.out(String(bionic_need(st, word, words[i + 1] ?? "")));
      i += 2;
      st.out(`${PROBES.filter((name) => isDefined(st, name)).map((name) => ` ${name}`).join("")} ${st.PLAN_BUDGETS}\n`);
    }
    return 0;
  }).out + "\n";
}
const asked = (args: readonly string[], more: Call<State> = {}): Call<State> => ({ ...more, args, before: { shell: NEEDS, ts: more.before?.ts ?? (() => {}) } });
loader.same("needs", needs,
  asked(["fields.sh", "line_value"]), // a library that is not loaded
  asked(["fields.sh", "line_value", "fields.sh", "line_field_v"]), // asked for twice
  asked(["plan-read.sh", "plan_read_header", "PLAN_BUDGETS=mine", "plan-read.sh", "plan_read_header", "plan-read.sh", "no_such"]), // its own lines run again only where the function is missing
  asked(["fields.sh", "no_such"]), // loaded for nothing
  asked(["fields.sh", "load"]), // a name of the module, and of no function of the shell
  asked(["no-such.sh", "line_value"]), asked(["fields.sh", "line_value", "no-such.sh", "line_value"]), asked(["", "line_value"]), asked(["fields", "line_value"]), asked(["fields.sh", ""]),
  asked(["run.sh", "plan_read_header"]), asked(["plan-read.sh", "plan_read_header", "run.sh", "plan_read_header"]), // a function of another library than the one named
  asked(["run.sh", "docs_root"]), asked(["line.sh", "landing_key", "line.sh", "line_value"]), asked(["loader.sh", "bionic_load"]),
  asked(["line.sh", "landing_key", "reader.sh", "reader_kinds"]), asked(["reader.sh", "reader_kinds", "line.sh", "landing_key"]), // each needs the other
  // The folder that BIONIC_LIB names: with the same libraries, with none, and not there.
  ...["{shell}/payload/scripts/lib", "{here}/none", "{here}/gone"].map((BIONIC_LIB) => asked(["fields.sh", "line_value", "no-such.sh", "x"], { vars: { BIONIC_LIB }, files: { "none/": "" } })),
);

const worded: readonly Call<State>[] = [{ args: ["the plan"] }, { args: [""] }, { args: ["é\udcff %s\n"] }];
loader.same("bionic_unread", bionic_unread, ...worded);
loader.same("bionic_unwritten", bionic_unwritten, ...worded);
loader.same("bionic_unloaded", bionic_unloaded, ...worded.flatMap((one) => [["/a b", "/c"], ["", "/c"], ["", ""], [undefined, undefined]].map(([BIONIC_LIB, _bionic_loader_dir]): Call<State> => ({
  ...one, before: { shell: BIONIC_LIB === undefined ? "unset BIONIC_LIB _bionic_loader_dir" : `BIONIC_LIB='${BIONIC_LIB}'; _bionic_loader_dir='${_bionic_loader_dir}'`, ts: (st) => { st.BIONIC_LIB = BIONIC_LIB ?? ""; st._bionic_loader_dir = _bionic_loader_dir ?? ""; } },
}))));

const scripted = comparison<State>({ load: [`${LIB}/loader.sh`], take: ["hooks/session-poker.sh"], state: startState });
scripted.same("bionic_need", bionic_need, ["root.sh", "die"], ["fill.sh", "poker_interval_seconds"]); // of the script, so nothing is loaded

test("a library's functions are there while its own lines run, and what those say is not heard", () => {
  const path = `${LIB}/line.sh`;
  const own = LIBRARIES.get(path);
  let [heard, seen] = ["", false];
  Reflect.apply(Map.prototype.set, LIBRARIES, [path, (st: State) => { seen = isDefined(st, "line_held"); st.err("lost"); }]);
  try {
    const st = startState({ ...thisShell(), err: (text) => { heard += text; } });
    expect([bionic_need(st, "line.sh", "line_held"), seen, heard]).toEqual([0, true, ""]);
    st.err("kept");
    expect(heard).toBe("kept");
  } finally {
    Reflect.apply(Map.prototype.set, LIBRARIES, [path, own]);
  }
});

test("a function put in the place of another is there without its library", () => {
  const st = startState({ ...thisShell(), out: () => {} });
  expect([isDefined(st, "line_value"), isDefined(st, "toString")]).toEqual([false, false]);
  st.standIns = { ...st.standIns, bionic_finding_root: () => "" };
  expect([isDefined(st, "bionic_finding_root"), bionic_need(st, "no-such.sh", "bionic_finding_root"), st.loaded.size]).toEqual([true, 0, 0]);
});

test("each library of the shell brings the functions the program says it does, and no other", () => {
  const copy = shellCopy();
  const every = [...new Set(readFileSync(join(ROOT, MAP), "utf8").split("\n").filter((line) => line !== "" && !line.startsWith("#")).slice(1).map((line) => line.split("\t")[1] ?? ""))].sort();
  expect(every.length).toBeGreaterThan(3000);
  for (const path of LIBRARIES.keys()) {
    const ran = spawnSync("bash", ["-c", `. "$1/${LIB}/loader.sh" && . "$1/$2" >/dev/null 2>&1; shopt -s extdebug; declare -F $(compgen -A function)`, "_", copy, path], { cwd: tmpdir(), encoding: "utf8" });
    const found = ran.stdout.trim().split("\n").map((line) => /^(\S+) \d+ (.*)$/.exec(line)?.slice(1) ?? []);
    const st = { ...startState(thisShell()), loaded: new Set(found.map(([, file = ""]) => relative(copy, file))) };
    expect([path, st.loaded.has(path)]).toEqual([path, true]);
    expect([path, every.filter((name) => isDefined(st, name))]).toEqual([path, found.map(([name = ""]) => name).sort()]);
  }
}, 120_000);
