// The comparison itself: it is silent where a translation is right, and speaks for each way in which one can be wrong. The
// small library below holds one shell function for each thing that is compared.
import "../preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, chmodSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative, resolve } from "node:path";
import { exit, notFound, trap } from "../../payload/ts/kit/codes.ts";
import { capture, thisShell } from "../../payload/ts/kit/out.ts";
import { encode } from "../../payload/ts/kit/text.ts";
import { unwritten } from "../../payload/ts/kit/unwritten.ts";
import { line_value } from "../../payload/ts/scripts/lib/fields.ts";
import { bionic_need } from "../../payload/ts/scripts/lib/loader.ts";
import type { Ends, Prints, PrintsStatus, Said, SetsStatus, Shell, StatusOnly, Voice } from "../../payload/ts/shapes.ts";
import { type Filter, LIBRARIES, startState, type State } from "../../payload/ts/state.ts";
import { moduleText } from "../../tools/ts/declare.ts";
import { ROOT } from "../../tools/ts/fenced.ts";
import { type Call, comparison, differences, emptyBodies, EVERYWHERE, type Module, recordedCommit, shellCopy, type Translated, type Unit } from "./compare.ts";

const place = realpathSync(mkdtempSync(join(tmpdir(), "compare-test.")));
afterAll(() => { rmSync(place, { recursive: true, force: true }); });
const library = join(place, "toy.sh");
const script = join(place, "script.sh");

writeFileSync(library, `TOY_ROW=""; TOY_COUNT=0; TOY_LIST=(); TOY_LOADED="\${TOY_AT_LOAD:-none}"
says() { printf '%s|%s\\n' "$1" "\${2:-none}"; }
bytes_of() { printf '%s' "$1"; }
complains() { echo "no: $1" >&2; return 3; }
stops() { echo before; exit 4; }
returns_four() { echo before; return 4; }
sets() { TOY_ROW="$1"; TOY_COUNT=$((TOY_COUNT + 1)); TOY_LIST[\${#TOY_LIST[@]}]="$1"; }
clears() { unset TOY_ROW; TOY_LIST=(); }
forgets() { helper="$1"; }
exports() { export TOY_SENT="$1"; }
moves() { cd sub && IFS=,; }
turns() { set -f; set -o pipefail; }
guards() { trap 'echo "bye $?"' EXIT; return 5; }
writes() { cat > "$1" <<E
$2
E
}
makes() { mkdir -p made/deep; printf x > made/deep/f; chmod 600 made/deep/f; ln -s f made/deep/l; rm old; }
asks() { local line; while IFS= read -r line; do echo "got $line"; done; cat; }
where() { echo "$PWD $HOME $TMPDIR"; cat "$1"; }
called() { echo "$WORD"; }
clock() { local t; if [ "\${BASH_VERSINFO[0]}" -ge 5 ]; then printf -v t '%(%s)T' -1; echo "$t"; else date +%s; fi; date -u -r 7 +%Y; }
other() { stand_in "$1"; }
names() { local f; f="$(mktemp "$TMPDIR/x.XXXXXX")"; echo "$f"; }
range() { case "$1" in [a-z]) echo in ;; *) echo out ;; esac; }
calls_none() { nothing_there "$1"; }
fails_loud() { cd /nowhere/at/all; echo on; }
number() { echo "$$"; }
tongue() { LC_ALL=C; }
loads() { echo "$TOY_LOADED"; }
starts() { hello; }
waits() { sleep 300; }
`);
writeFileSync(script, `#!/bin/bash
TOP=1
awk_text='
ev() == "tree" { print }
'
first() { echo "first $1"; }   # its end is on its line
second() {
  cat <<E
}
E
  echo "\${TOP:-no top}"
}
body() {
inner() { echo "inner $1"; }
inner x
}
echo "the script ran $*"; read -r line; echo "$line"; exit 6
`);

const NOWHERE = readFileSync(library, "utf8").split("\n").findIndex((line) => line.startsWith("calls_none")) + 1;

type Toy = Shell & { TOY_ROW: string | undefined; TOY_COUNT: number; TOY_LIST: readonly string[] };
const toy: Unit<Toy> = { load: [library], state: (shell) => ({ ...shell, TOY_ROW: "", TOY_COUNT: 0, TOY_LIST: [] }) };
const PLAIN = "bash";

/** A function, a call of it, its right translation, and wrong ones, each with a word of what must be said of it. */
interface Case {
  readonly name: string;
  readonly said: Call<Toy>;
  readonly right: Translated<Toy>;
  readonly wrong: readonly (readonly [string, Translated<Toy>])[];
}
const at = (st: Shell, path: string): string => join(st.PWD, path);
const makes = (st: Shell): void => {
  mkdirSync(at(st, "made/deep"), { recursive: true });
  writeFileSync(at(st, "made/deep/f"), "x", { mode: 0o600 });
  symlinkSync("f", at(st, "made/deep/l"));
  rmSync(at(st, "old"));
};
const sets = (st: Toy, v: string): void => { st.TOY_ROW = v; st.TOY_COUNT += 1; st.TOY_LIST = [...st.TOY_LIST, v]; };
const asks = (): string => readFileSync(0, "utf8").replace(/^/gm, "got ").replace(/got $/, "");
const EVERY_BYTE = Array.from({ length: 255 }, (_, i) => (i < 127 ? String.fromCharCode(i + 1) : String.fromCharCode(0xdc01 + i))).join("");

const cases: readonly Case[] = [
  { name: "says", said: { args: ["é", ""] }, right: (_, a, b) => `${a}|${b || "none"}\n`, wrong: [["printed", (_, a, b) => `${a}|${b || "none"}`], ["printed", (_, a) => `${a}|\n`], ["TOY_ROW", (st, a) => { st.TOY_ROW = a; return `${a}|none\n`; }]] },
  { name: "bytes_of", said: { args: [EVERY_BYTE] }, right: (_, a) => a, wrong: [["printed", (_, a) => a.slice(0, -1)]] },
  {
    name: "complains", said: { args: ["x"] }, right: (st, a) => { st.err(`no: ${a}\n`); return 3; },
    wrong: [["status", (st, a) => { st.err(`no: ${a}\n`); return 1; }], ["standard error", () => 3], ["standard error", (st, a) => { st.out(`no: ${a}\n`); return 3; }]],
  },
  { name: "stops", said: {}, right: (st) => { st.out("before\n"); exit(4); }, wrong: [["how it ended", () => ({ out: "before\n", rc: 4 })]] },
  { name: "returns_four", said: {}, right: () => ({ out: "before\n", rc: 4 }), wrong: [["how it ended", (st) => { st.out("before\n"); exit(4); }], ["the translation broke", () => { throw new Error("not written"); }]] },
  {
    name: "sets", said: { args: ["b\u0001\u007f"], vars: { TOY_COUNT: 4, TOY_LIST: ["a b", "", "\u0001'é"] } }, right: sets,
    wrong: [
      ["TOY_ROW", (st, v) => { sets(st, v); st.TOY_ROW = ""; }], ["TOY_COUNT", (st, v) => { sets(st, v); st.TOY_COUNT = 1; }],
      ["TOY_LIST", (st, v) => { sets(st, v); st.TOY_LIST = [v]; }], ["TOY_LIST", (st, v) => { sets(st, v); st.TOY_LIST = [...st.TOY_LIST.slice(0, -1)]; }],
    ],
  },
  { name: "clears", said: { vars: { TOY_ROW: "x", TOY_LIST: ["y"] } }, right: (st) => { st.TOY_ROW = undefined; st.TOY_LIST = []; }, wrong: [["TOY_ROW", (st) => { st.TOY_LIST = []; }], ["TOY_LIST", (st) => { st.TOY_ROW = ""; }]] },
  { name: "exports", said: { args: ["v"], env: { TOY_SENT: "old" } }, right: (st, v) => { st.env = { ...st.env, TOY_SENT: v }; }, wrong: [["exported TOY_SENT", () => {}]] },
  { name: "moves", said: { files: { "sub/": "" } }, right: (st) => { st.PWD = at(st, "sub"); st.IFS = ","; }, wrong: [["the folder it is in", (st) => { st.IFS = ","; }], ["IFS", (st) => { st.PWD = at(st, "sub"); }]] },
  { name: "turns", said: { options: { nounset: true } }, right: (st) => { st.options = { ...st.options, noglob: true, pipefail: true }; }, wrong: [["options", (st) => { st.options = { ...st.options, pipefail: true }; }]] },
  { name: "guards", said: {}, right: (st) => { trap(st, "EXIT", (rc) => st.out(`bye ${rc}\n`)); return 5; }, wrong: [["traps", () => ({ out: "bye 5\n", rc: 5 })], ["printed", (st) => { trap(st, "EXIT", () => {}); return 5; }]] },
  { name: "writes", said: { args: ["f", "é\udcff"] }, right: (st, f, v) => { writeFileSync(at(st, f), encode(`${v}\n`)); }, wrong: [["f, as it was left", (st, f, v) => { writeFileSync(at(st, f), encode(v)); }], ["f, as it was left", () => {}]] },
  {
    name: "makes", said: { files: { old: "1", kept: { text: "2", at: 60, mode: 0o640 }, points: { link: "{here}/kept" } } }, right: makes,
    wrong: [
      ["made/deep/f, as", (st) => { makes(st); chmodSync(at(st, "made/deep/f"), 0o644); }], ["made/deep/l, as", (st) => { makes(st); rmSync(at(st, "made/deep/l")); }],
      ["old, as", (st) => { makes(st); writeFileSync(at(st, "old"), "1"); }], ["kept, as", (st) => { makes(st); writeFileSync(at(st, "kept"), "2"); }],
      ["tmp/left, as", (st) => { makes(st); writeFileSync(at(st, "tmp/left"), ""); }],
    ],
  },
  { name: "asks", said: { input: "a\nb é\n" }, right: asks, wrong: [["printed", () => ""], ["printed", (st) => { asks(); st.out(asks()); }]] },
  { name: "asks", said: {}, right: asks, wrong: [["printed", () => "got \n"]] },
  {
    name: "where", said: { args: ["{here}/f"], files: { f: "{here} {shell}\n" } }, right: (st, f) => `${st.PWD} ${st.env["HOME"]} ${st.env["TMPDIR"]}\n${readFileSync(f, "utf8")}`,
    wrong: [["printed", (st, f) => `${st.PWD} ${st.env["HOME"]} ${st.env["PWD"]}\n${readFileSync(f, "utf8")}`]],
  },
  { name: "where", said: { args: ["f"], files: { f: "" }, env: { TMPDIR: "/else/where" } }, right: (st) => `${st.PWD} ${st.PWD}/home /else/where\n`, wrong: [] },
  { name: "called", said: { named: { WORD: "w x" }, call: () => "w x\n" }, right: () => "never called", wrong: [] },
  { name: "clock", said: { at: 1_800_000_000 }, right: () => `${Math.floor(Date.now() / 1000)}\n1970\n`, wrong: [["printed", () => "1800000001\n1970\n"]] },
  { name: "other", said: { args: ["x"], before: { shell: "stand_in() { echo \"stood in for $1\"; }", ts: (st) => { st.TOY_ROW = ""; } } }, right: (_, a) => `stood in for ${a}\n`, wrong: [["printed", (_, a) => a]] },
  {
    name: "names", said: { varies: [/x\.[A-Za-z0-9]{6}/] }, right: (st) => { writeFileSync(at(st, "tmp/x.abcdef"), "", { mode: 0o600 }); return `${at(st, "tmp/x.abcdef")}\n`; },
    wrong: [["tmp/*, as", (st) => `${at(st, "tmp/x.abcdef")}\n`], ["printed", (st) => { writeFileSync(at(st, "tmp/x.abcdef"), "", { mode: 0o600 }); return `${at(st, "tmp/y.abcdef")}\n`; }]],
  },
  { name: "calls_none", said: { args: ["x"], bash: "/bin/bash" }, right: (st) => notFound(st, library, NOWHERE, "nothing_there"), wrong: [["standard error", (st) => notFound(st, library, NOWHERE + 1, "nothing_there")]] },
  { name: "fails_loud", said: { tools: ["cd: /nowhere/at/all"] }, right: () => "on\n", wrong: [["standard error", (st) => { st.err("more\n"); return "on\n"; }]] },
  { name: "tongue", said: {}, right: (st) => { st.ownLocale = { LC_ALL: "C" }; }, wrong: [["LC_ALL", () => {}]] },
  { name: "number", said: {}, right: (st) => `${st.pid}\n`, wrong: [["printed", (st) => `${st.pid + 1}\n`]] },
  { name: "starts", said: { files: { "bin/hello": { text: "#!/bin/sh\necho hello $BIONIC_TOY\n", mode: 0o755 } }, env: { BIONIC_TOY: "you" } }, right: (st) => spawnSync("hello", [], { env: st.env, encoding: "utf8" }).stdout, wrong: [["printed", () => "hello\n"]] },
];

async function told(unit: Unit<Toy>, list: readonly (readonly [string, Translated<Toy>, Call<Toy>])[]): Promise<readonly string[]> {
  return (await differences(unit, list.map(([name, call, said]) => ({ name, call, calls: [said] })))).map((one) => one.join("\n"));
}

describe("TELLS", () => {
  test("a right translation is met with silence, under both versions of bash", async () => {
    const said = await told(toy, cases.map(({ name, said, right }) => [name, right, said]));
    expect(cases.map(({ name }, i) => [name, said[i]])).toEqual(cases.map(({ name }) => [name, ""]));
  }, 60_000);

  test("each wrong one is told of, by the thing that differs", async () => {
    const wrong = cases.flatMap(({ name, said, wrong: list }) => list.map(([word, call]) => ({ name, said, word, call })));
    expect(wrong.length).toBeGreaterThan(30);
    const said = await told(toy, wrong.map((one) => [one.name, one.call, { ...one.said, bash: one.said.bash ?? PLAIN }]));
    expect(wrong.map(({ name, word }, i) => ({ name, word, told: said[i]?.includes(word) === true ? "yes" : said[i] }))).toEqual(wrong.map(({ name, word }) => ({ name, word, told: "yes" })));
  }, 60_000);

  test("what the shell alone does is told of: a variable with no field, a mask and a tool's line that are not there", async () => {
    const quiet: Translated<Toy> = () => {};
    const [leak = "", kept, mask = "", tool = ""] = [
      ...(await told(toy, [["forgets", quiet, { args: ["v"], bash: PLAIN }]])),
      ...(await told({ ...toy, leaks: ["helper"] }, [["forgets", quiet, { args: ["v"], bash: PLAIN }]])),
      ...(await told(toy, [["forgets", quiet, { args: ["v"], bash: PLAIN, varies: [/nowhere/] }], ["forgets", quiet, { args: ["v"], bash: PLAIN, tools: ["cd: "] }]])),
    ];
    expect(leak).toContain("the shell set helper to [\"v\"]");
    expect(kept).toBe("");
    expect(mask).toContain("/nowhere/, which `varies` names");
    expect(tool).toContain("\"cd: \", which `tools` names");
  }, 60_000);

  test("a long text is shown from where the two part", async () => {
    const [said = ""] = await told(toy, [["bytes_of", (_, a) => `${a}!`, { args: ["a".repeat(5000)], bash: PLAIN }]]);
    expect(said).toContain("aaa!\"");
    expect(said.length).toBeLessThan(6000);
  }, 60_000);
});

describe("CALLS", () => {
  test("a call is made in each locale and each bash it names, and two names for one bash make it once", async () => {
    // `[a-z]` follows the locale in bash 3.2 alone: that is the answer to be told apart.
    const range: Translated<Toy> = (st, v) => (v === "é" && st.bash.major === 3 && st.env["LANG"] === "en_US.UTF-8" ? "in\n" : "out\n");
    expect(await told(toy, [["range", range, { args: ["é"], ...EVERYWHERE }]])).toEqual([""]);
    const seen: string[] = [];
    const notes: Translated<Toy> = (st, v) => { seen.push(`${st.bash.major} ${st.env["LANG"]}`); return range(st, v); };
    await told(toy, [["range", notes, { args: ["b"], locale: "C", bash: ["/bin/bash", "/bin/bash"] }]]);
    expect(seen).toEqual(["3 C"]);
    seen.length = 0;
    await told(toy, [["range", notes, { args: ["b"], locale: "C" }]]);
    const majors = ["/bin/bash", "bash"].map((bash) => spawnSync(bash, ["-c", "echo ${BASH_VERSINFO[0]} C"], { encoding: "utf8" }).stdout.trim());
    expect(seen).toEqual([...new Set(majors)]);
  }, 60_000);

  test("a name of the environment is there while the libraries load", async () => {
    const heard: Translated<Toy> = (st) => `${st.env["TOY_AT_LOAD"] ?? "none"}\n`;
    expect(await told(toy, [["loads", heard, { env: { TOY_AT_LOAD: "seen" } }], ["loads", heard, {}]])).toEqual(["", ""]);
  }, 60_000);

  test("the state names each loaded file by its path in the repository, so two of one base name are apart", async () => {
    const [lib, poker] = ["payload/scripts/lib/line.sh", "hooks/poker/line.sh"];
    const seen = async (...load: readonly string[]): Promise<readonly string[]> => {
      let loaded: ReadonlySet<string> = new Set();
      expect(await told({ ...toy, load: [library, ...load] }, [["bytes_of", (st, a) => { loaded = st.loaded; return a; }, { args: ["a"], bash: PLAIN }]])).toEqual([""]);
      return [lib, poker, library].filter((path) => loaded.has(path));
    };
    expect(await seen(lib)).toEqual([lib, library]);
    expect(await seen(poker)).toEqual([poker, library]);
    expect(await seen(lib, poker)).toEqual([lib, poker, library]);
  }, 60_000);

  test("of a script the functions are taken and its own lines are not run, or it is run whole by its path", async () => {
    const unit: Unit<Toy> = { ...toy, load: [], take: [script] };
    const said = await told(unit, [
      ["first", (_, v) => `first ${v}\n`, { args: ["a"] }],
      ["second", () => "}\nno top\n", {}],
      ["inner", (_, v) => `inner ${v}\n`, { args: ["a"] }],
      [script, (st, v) => { st.out(`the script ran ${v}\n${readFileSync(0, "utf8")}`); return 6; }, { args: ["a"], input: "in\n" }],
      [script, () => 6, { args: ["a"], input: "in\n", bash: PLAIN }],
    ]);
    expect(said.slice(0, 4)).toEqual(["", "", "", ""]);
    expect(said[4]).toContain("printed");
  }, 60_000);

  test("what is built once is given to both sides alike", async () => {
    const build = (here: string): void => { writeFileSync(join(here, "f"), String(Math.random())); };
    expect(await told(toy, [["where", (st, f) => `${st.PWD} ${st.env["HOME"]} ${st.env["TMPDIR"]}\n${readFileSync(at(st, f), "utf8")}`, { args: ["f"], build }]])).toEqual([""]);
  }, 60_000);

  test("a shell that does not come to its end is ended, and the calls before are judged", async () => {
    const said = await told({ ...toy, limit: 2, each: { bash: PLAIN } }, [["says", (_, a) => `${a}|none\n`, { args: ["a"] }], ["waits", () => {}, {}], ["says", (_, a) => `${a}|none\n`, { args: ["b"] }]]);
    expect(said[0]).toBe("");
    expect(said[1]).toContain("the shell was ended after 2 s");
    expect(said[2]).toContain("the shell made no such call");
  }, 60_000);

  test("a function with no call, and one or a library that is not there, is told of and never passes", async () => {
    expect((await differences(toy, [{ name: "says", call: () => {}, calls: [] }]))[0]?.[0]).toContain("no call of it is given");
    const nothing = (): Said => 127;
    expect((await told(toy, [["not_a_function", nothing, { bash: PLAIN }]]))[0]).toContain("command not found");
    expect((await told({ ...toy, load: [join(place, "none.sh")] }, [["says", nothing, { bash: PLAIN }]]))[0]).toContain("no such file: ");
    const broken = join(place, "broken.sh");
    writeFileSync(broken, "says() { echo a; }\nif then\n");
    expect((await told({ ...toy, load: [broken] }, [["says", () => "a\n", { bash: PLAIN }]]))[0]).toContain("syntax error");
  }, 60_000);
});

describe("COPY", () => {
  test("the shell is that of the commit the one file names, and a call that changes it is told of", async () => {
    const copy = shellCopy();
    expect(spawnSync("git", ["-C", copy, "rev-parse", "HEAD"], { encoding: "utf8" }).stdout.trim()).toBe(recordedCommit());
    expect(shellCopy()).toBe(copy);
    const path = join(copy, "README.md");
    const kept = readFileSync(path);
    let said = "";
    await told(toy, [["says", () => { appendFileSync(path, "x"); }, { args: ["a"], bash: PLAIN }]]).catch((error: unknown) => { said = String(error); });
    writeFileSync(path, kept);
    expect(said).toContain("changed the shell's copy");
    expect(said).toContain("README.md");
  }, 60_000);
});

// ---- a callee that is not written

const answering = join(place, "callees.sh");
const asking = join(place, "callers.sh");
writeFileSync(answering, `answers() { echo "$CAL_ROW|$CAL_N|\${#CAL_LIST[@]}|\${CAL_LIST[1]-}|$1|\${2-none}|$PWD|$IFS|\${CAL_SENT-}|$-" | sed 's/[^f]*$/&/'; echo "err $1" >&2; CAL_ROW=lost; return 3; }
hears() { echo "$1:"; cat; }
puts() { hidden="$hidden+$1\${CAL_OLD-}"; CAL_ROW="$1$hidden"; CAL_N=$((CAL_N + 2)); DP_NAME_AMBIG_SAY=7; CAL_LIST[\${#CAL_LIST[@]}]="$1"; export CAL_SENT="$1"; unset CAL_OLD; cd sub 2>/dev/null; IFS=:; set -f; LC_TIME=C; return 3; }
speaks() { echo "out $1"; echo "err $1" >&2; return 1; }
called() { echo "\${CAL_WORD-none} $*"; }
waits_for() { echo "waited for $1"; }
ends_it() { echo "last words"; exit 7; }
into() { printf -v "$1" '%s' "<$2>"; [ "$2" != none ]; }
handed() { awk "$1"; }
traps() { trap 'echo bye' EXIT; }
finished() { echo "the shell's own"; }
alike() { echo "never asked"; }
loose() { CAL_ROW=(a b); }
`);
writeFileSync(asking, `CAL_ROW=start; CAL_N=0; CAL_LIST=(); DP_NAME_AMBIG_SAY=""
asks_answers() { local got rc; CAL_ROW=mine; CAL_N=$((CAL_N + 1)); CAL_LIST=(a "b c"); set -f; got="$(answers "$1")"; rc=$?; echo "$got $rc $CAL_ROW"; answers "$1" ""; }
asks_hears() { hears one < "$1"; hears two; hears three; }
asks_puts() { puts "$1"; echo "$? $CAL_ROW $CAL_N \${#CAL_LIST[@]} $CAL_SENT \${CAL_OLD-gone} $PWD $((DP_NAME_AMBIG_SAY + 1))"; ( puts lost ); puts "$2"; }
asks_speaks() { speaks "$1" || echo "it said no"; }
asks_called() { CAL_WORD="$1" called a "b  c"; called; }
asks_waits() { waits_for "$1"; }
asks_ends() { ends_it; echo "never reached"; }
asks_into() { local v; into v "$1"; echo "$? $v"; }
asks_finished() { finished; }
asks_own() { own_helper; }
own_helper() { echo mine; }
asks_nothing() { :; }
pulls() { KEYS_STEP=old; . "$1/payload/scripts/lib/keys.sh"; echo "[$KEYS_STEP]"; }
asks_script() { second "$1"; }
reads() ( . "$1/payload/scripts/lib/fields.sh"; line_value "$2" k )
needs() { bionic_need fields.sh line_value; echo "$?"; line_value "$1" k; }
`);

/** A module as the declaring tool writes it: every body is empty. */
function declared(path: string, heads: readonly string[]): string {
  const entries = heads.map((head) => ({ as: /function (\w+)/.exec(head)?.[1] ?? "", head: `export ${head} {`, said: "" }));
  return moduleText(relative(ROOT, path), "callees.sh", entries, undefined).text;
}
const EMPTY_HEADS = [
  "function answers(st: State, word: string, other = \"\"): PrintsStatus<number>", "function hears(st: State, input: string | undefined, word: string): Prints",
  "function puts(st: State, v: string): SetsStatus<\"CAL_ROW\", number>", "function speaks(st: State & Voice, v: string): StatusOnly",
  "function called(st: State, given: { readonly CAL_WORD?: string } = {}, ...args: string[]): Prints", "async function waits_for(st: State, v: string): Later<Prints>",
  "function ends_it(st: State & Voice): Ends", "function into(st: State, v: string): PrintsStatus", "function handed(st: State, program: Filter): Prints",
  "function traps(st: State): Acts", "function loose(st: State): Acts", "function nowhere(st: State): Prints",
];
/** A body that throws what an empty one does is a written one all the same. */
const ALIKE = "the kit does not hold 'alike' yet";
const calleesText = declared(join(place, "callees.ts"), [...EMPTY_HEADS, "function finished(st: State): Prints", "function alike(st: State): Prints"])
  .replace("  return unwritten(\"finished\");", "  return \"written, and other on purpose\\n\";").replace("  return unwritten(\"alike\");", `  throw new Error("${ALIKE}");`);
writeFileSync(join(place, "callees.ts"), calleesText);
writeFileSync(join(place, "scripted.ts"), declared(join(place, "scripted.ts"), ["function second(st: State, v: string): Prints"]));
writeFileSync(join(place, "callers.ts"), declared(join(place, "callers.ts"), ["function own_helper(st: State): Prints"]));

type Cal = State & { CAL_ROW: string; CAL_N: number; CAL_LIST: readonly string[] };
interface Callees {
  readonly answers: (st: Cal, word: string, other?: string) => PrintsStatus<number>;
  readonly hears: (st: Cal, input: string | undefined, word: string) => Prints;
  readonly puts: (st: Cal, v: string) => SetsStatus<"CAL_ROW", number>;
  readonly speaks: (st: Cal & Voice, v: string) => StatusOnly;
  readonly called: (st: Cal, given?: { readonly CAL_WORD?: string }, ...args: string[]) => Prints;
  readonly waits_for: (st: Cal, v: string) => Promise<Prints>;
  readonly ends_it: (st: Cal & Voice) => Ends;
  readonly into: (st: Cal, v: string) => PrintsStatus;
  readonly handed: (st: Cal, program: Filter) => Prints;
  readonly traps: (st: Cal) => void;
  readonly loose: (st: Cal) => void;
  readonly nowhere: (st: Cal) => Prints;
  readonly finished: (st: Cal) => Prints;
  readonly alike: (st: Cal) => Prints;
}
const callees: Callees = await import(join(place, "callees.ts"));
const own: { readonly own_helper: (st: Cal) => Prints } = await import(join(place, "callers.ts"));
const scripted: { readonly second: (st: Cal, v: string) => Prints } = await import(join(place, "scripted.ts"));
const MODULES: readonly Module[] = [{ module: join(place, "callees.ts"), shell: answering }, { module: join(place, "callers.ts"), shell: asking }, { module: join(place, "scripted.ts"), shell: script }];
const cal: Unit<Cal> = { load: [asking, answering], state: (shell) => ({ ...startState(shell), CAL_ROW: "start", CAL_N: 0, CAL_LIST: [] }), callees: MODULES, leaks: ["hidden"] };

const putsLine = (st: Cal, rc: number): string => `${rc} ${st.CAL_ROW} ${st.CAL_N} ${st.CAL_LIST.length} ${st.env["CAL_SENT"]} ${st.env["CAL_OLD"] ?? "gone"} ${st.PWD} ${st.DP_NAME_AMBIG_SAY === "" ? "unset" : st.DP_NAME_AMBIG_SAY + 1}\n`;
/** A function whose callee is not written, its translation, and the callee. */
const asked: readonly (readonly [name: string, said: Call<Cal>, call: Translated<Cal>, callee: string])[] = [
  ["asks_answers", { args: ["é x"], env: { CAL_SENT: "sent" }, vars: { CAL_N: 4 } }, (st, a) => {
    [st.CAL_ROW, st.CAL_N, st.CAL_LIST, st.options] = ["mine", st.CAL_N + 1, ["a", "b c"], { ...st.options, noglob: true }];
    const got = capture(st, (st) => callees.answers(st, a));
    st.out(`${got.out} ${got.rc} ${st.CAL_ROW}\n`);
    return callees.answers(st, a, "");
  }, "answers"],
  ["asks_hears", { args: ["f"], files: { f: "fed\n" }, input: "the program's own\n" }, (st, f) => callees.hears(st, readFileSync(at(st, f), "utf8"), "one") + callees.hears(st, undefined, "two") + callees.hears(st, undefined, "three"), "hears"],
  ["asks_puts", { args: ["v", "w"], files: { "sub/": "" }, env: { CAL_OLD: "old" } }, (st, a, b) => {
    st.out(putsLine(st, callees.puts(st, a)));
    capture(st, (st) => callees.puts(st, "lost"));
    return callees.puts(st, b);
  }, "puts"],
  ["asks_speaks", { args: ["a"] }, (st, a) => { if (callees.speaks(st, a) !== 0) st.out("it said no\n"); }, "speaks"],
  ["asks_called", { args: ["w x"] }, (st, a) => callees.called(st, { CAL_WORD: a }, "a", "b  c") + callees.called(st), "called"],
  ["asks_waits", { args: ["it"] }, (st, a) => callees.waits_for(st, a), "waits_for"],
  ["asks_ends", {}, (st) => callees.ends_it(st), "ends_it"],
  ["asks_into", { args: ["v"] }, (st, a) => { const { out, rc } = callees.into(st, a); return `${rc} ${out}\n`; }, "into"],
  ["asks_into", { args: ["none"] }, (st, a) => { const { out, rc } = callees.into(st, a); return `${rc} ${out}\n`; }, "into"],
];
async function toldOf(unit: Unit<Cal>, list: readonly (readonly [string, Call<Cal>, Translated<Cal>])[], tool = differences): Promise<{ readonly said: readonly string[]; readonly stoodIn: readonly string[] }> {
  const stoodIn = new Set<string>();
  const said = await tool(unit, list.map(([name, one, call]) => ({ name, call, calls: [one] })), stoodIn);
  return { said: said.map((one) => one.join("\n")), stoodIn: [...stoodIn].map((one) => one.replace(`${place}/callees.ts `, "")).sort() };
}
const nothingAsked = (run: (st: Cal & Voice) => Said): readonly [string, Call<Cal>, Translated<Cal>] => ["asks_nothing", { bash: PLAIN }, run];

describe("CALLEES", () => {
  test("a function whose callee is not written is compared through the shell's callee, and the callee is named", async () => {
    const { said, stoodIn } = await toldOf(cal, asked.map(([name, one, call]) => [name, one, call]));
    expect(asked.map(([name], i) => [name, said[i]])).toEqual(asked.map(([name]) => [name, ""]));
    expect(stoodIn).toEqual([...new Set(asked.map(([, , , callee]) => callee))].sort());
  }, 60_000);

  test("a written callee is called as it is, and so is one that throws what an empty one throws", async () => {
    const { said, stoodIn } = await toldOf(cal, [["asks_finished", { bash: PLAIN }, (st) => callees.finished(st)], nothingAsked((st) => callees.alike(st))]);
    expect(said[0]).toContain("translation \"written, and other on purpose\\n\"");
    expect(said[1]).toContain(ALIKE);
    expect(said[1]).not.toContain("the shell cannot answer");
    expect(stoodIn).toEqual([]);
    expect(() => unwritten("alike")).toThrow(new Error(ALIKE));
  }, 60_000);

  test("what the shell cannot answer is refused by name", async () => {
    const refused: readonly (readonly [string, Call<Cal>, Translated<Cal>, string])[] = [
      ["asks_own", { bash: PLAIN }, (st) => own.own_helper(st), "callers.ts own_helper is not written, and the shell cannot answer for it: asks_own, which is compared, is of the same module"],
      [...nothingAsked((st) => callees.nowhere(st)), `callees.ts nowhere is not written, and the shell cannot answer for it: ${answering} of the recorded shell has no such function`],
      [...nothingAsked((st) => callees.handed(st, () => ({ out: "", rc: 0 }))), "callees.ts handed is not written, and the shell cannot answer for it: it is handed a value of type function"],
      [...nothingAsked((st) => { st.standIns = { _units_live: () => ({ out: "", rc: 0 }) }; callees.speaks(st, "a"); }), "the shell knows nothing of the functions in `standIns`: _units_live"],
      [...nothingAsked((st) => { callees.traps(st); }), "callees.ts traps is not written, and the shell cannot answer for it: it set a trap, for EXIT"],
      [...nothingAsked((st) => { callees.loose(st); }), "it made CAL_ROW a list, and the state holds a text"],
      [...nothingAsked((st) => { st.PWD = "/nowhere/at/all"; callees.speaks(st, "a"); }), "there is no folder /nowhere/at/all"],
    ];
    const { said } = await toldOf(cal, refused.map(([name, one, call]) => [name, one, call]));
    expect(refused.map(([, , , word], i) => (said[i]?.includes(word) === true ? word : said[i]))).toEqual(refused.map(([, , , word]) => word));
  }, 60_000);

  test("a fault in what is handed over or taken back is caught", async () => {
    const source = readFileSync(join(import.meta.dir, "compare.ts"), "utf8").replace(/(from|import) "(\.[^"]+)"/g, (_, word: string, path: string) => `${word} "${resolve(import.meta.dir, path)}"`);
    const planted: readonly (readonly [what: string, is: string, fault: string, caught: string])[] = [
      ["nothing", "", "", ""],
      ["the standing in itself", "if (empty.length === 0) continue;", "continue;", "asks_answers"],
      ["a name that is no longer exported", "...one.gone.map((key)", "...[].map((key)", "asks_puts"],
      ["variables going in", "texts.map(text), vars, env,", "texts.map(text), vars: {}, env,", "asks_answers"],
      ["variables coming back", "Object.assign(st, { [name]: fieldOf(", "Object.assign({}, { [name]: fieldOf(", "asks_puts"],
      ["a number coming back", "? Number(text) : refuse(", "? text : refuse(", "asks_puts"],
      ["a variable with no field", "...(st[UNHELD] ?? []),\n    ]);", "]);", "asks_puts"],
      ["exported names coming back", "exportVar(st, name, value);", ";", "asks_puts"],
      ["standard input", "writeFileSync(`${base}.in`, encode(text(feeds)))", "writeFileSync(`${base}.in`, \"\")", "asks_hears"],
      ["the status", "return { out: heard.out, rc: heard.rc };", "return { out: heard.out, rc: 0 };", "asks_answers"],
      ["a status alone", ".test(shape)) return heard.rc;", ".test(shape)) return 0;", "asks_puts"],
      ["standard output", "if (voice) st.out?.(heard.out);", "", "asks_speaks"],
      ["a text", "if (shape === \"Prints\") return heard.out;", "if (shape === \"Prints\") return \"\";", "asks_hears"],
      ["standard error", "  st.err(heard.err);\n", "", "asks_answers"],
      ["the end of the program", "return exit(heard.rc);", "return exit(0);", "asks_ends"],
      ["the folder", "    st.PWD = after.PWD;\n", "", "asks_puts"],
      ["the options going in", "options: st.options, ...", "options: {}, ...", "asks_answers"],
      ["IFS coming back", "  st.IFS = after.IFS;\n", "", "asks_puts"],
    ];
    const caught: string[][] = [];
    for (const [i, [what, is, fault]] of planted.entries()) {
      if (is !== "") expect([what, source.split(is).length - 1]).toEqual([what, 1]);
      const path = join(place, `planted-${i}.ts`);
      writeFileSync(path, is === "" ? source : source.replace(is, () => fault));
      const tool: { readonly differences: typeof differences } = await import(path);
      const { said } = await toldOf({ ...cal, each: { bash: PLAIN } }, asked.map(([name, one, call]) => [name, one, call]), tool.differences);
      caught.push([what, ...asked.flatMap(([name], j) => (said[j] === "" ? [] : [name]))]);
    }
    expect(caught[0]).toEqual(["nothing"]);
    expect(caught.map(([what = "", ...names], i) => [what, names.includes(planted[i]?.[3] ?? "") ? planted[i]?.[3] : names.join(" ")])).toEqual(planted.map(([what, , , name]) => [what, name]));
  }, 120_000);

  test("an empty body is known by the text the declaring tool writes, in every module of the program", async () => {
    expect(emptyBodies(calleesText).map(({ name }) => name)).toEqual(EMPTY_HEADS.map((head) => /function (\w+)/.exec(head)?.[1] ?? ""));
    expect(emptyBodies(calleesText).find(({ name }) => name === "waits_for")).toEqual({ name: "waits_for", voice: false, params: "v: string", shape: "Prints", later: true });
    const st = { ...cal.state({ ...thisShell(), out: () => {}, err: () => {} }) };
    expect(() => callees.hears(st, "", "")).toThrow("the kit does not hold 'hears' yet");
    const modules = ["payload/ts/hooks", "payload/ts/scripts"].flatMap((folder) => readdirSync(join(ROOT, folder), { recursive: true, encoding: "utf8" }).filter((path) => path.endsWith(".ts")).map((path) => join(ROOT, folder, path)));
    expect(modules.length).toBeGreaterThan(90);
    const other = modules.filter((path) => { const text = readFileSync(path, "utf8"); return text.split(/\bunwritten\("/).length - 1 !== emptyBodies(text).length; });
    expect(other).toEqual([]);
  });

  test("a callee of a script is taken out of it, and the script's own lines are not run", async () => {
    const before = { shell: `second() { printf '}\\n%s\\n' "\${TOP:-no top}"; }`, ts: () => {} };
    const { said, stoodIn } = await toldOf(cal, [["asks_script", { args: ["a"], before }, (st, a) => scripted.second(st, a)]]);
    expect(said).toEqual([""]);
    expect(stoodIn).toEqual([`${join(place, "scripted.ts")} second`]);
  }, 60_000);

  test("a library that the shell's own callee loads is loaded, and one met through the table of libraries too", async () => {
    const real: Unit<State> = { load: ["payload/scripts/lib/loader.sh", asking], state: startState, leaks: ["CAL_ROW", "CAL_N", "CAL_LIST", "KEYS_LIST"] };
    const keys = "payload/scripts/lib/keys.sh";
    const loaded: string[] = [];
    const keep = (st: State): void => { loaded.push(...["payload/scripts/lib/fields.sh", keys].filter((path) => st.loaded.has(path))); };
    const stoodIn = new Set<string>();
    const said = await differences(real, [
      { name: "pulls", calls: [{ args: ["{shell}"], bash: PLAIN }], call: (st) => { st.KEYS_STEP = "old"; LIBRARIES.get(keys)?.(st); keep(st); return `[${st.KEYS_STEP}]\n`; } },
      { name: "needs", calls: [{ args: ["a|k=v|"], bash: PLAIN }], call: (st, line) => { st.out(`${bionic_need(st, "fields.sh", "line_value")}\n`); keep(st); return line_value(st, line, "k"); } },
      { name: "reads", calls: [{ args: ["{shell}", "a|k=w|"], bash: PLAIN }], call: (st, _, line) => line_value(st, line, "k") },
    ], stoodIn);
    expect(said.map((one) => one.join("\n"))).toEqual(["", "", ""]);
    // Once these are written nothing stands in for them.
    const empty = (module: string, name: string): readonly string[] => (emptyBodies(readFileSync(join(ROOT, module), "utf8")).some((one) => one.name === name) ? [`${module} ${name}`] : []);
    const [load, need, value] = [empty("payload/ts/scripts/lib/keys.ts", "load"), empty("payload/ts/scripts/lib/fields.ts", "load"), empty("payload/ts/scripts/lib/fields.ts", "line_value")];
    expect([...stoodIn].sort()).toEqual([...load, ...need, ...value].sort());
    if (load.length > 0) expect(loaded).toContain(keys);
    expect(loaded).toContain("payload/scripts/lib/fields.sh");
  }, 60_000);

  test("a unit makes its state by loading its libraries, one that is not written among them, as the shell loaded them", async () => {
    const [owning, needing, showing, log] = [join(place, "owning.sh"), join(place, "needing.sh"), join(place, "showing.sh"), join(place, "loads.log")];
    // What a library's own lines meet: the batch's folder, no home of the call, and what stood before them.
    writeFileSync(owning, `echo owning >> '${log}'
CAL_ROW="$CAL_ROW, in \${PWD##*/}, home \${HOME-none}, sent \${CAL_SENT-}, given \${CAL_GIVEN-none}"; CAL_N=$((CAL_N + 5)); CAL_LIST=(x "y z")
owns() { :; }
`);
    writeFileSync(showing, `shows() { echo "$CAL_ROW|$CAL_N|\${#CAL_LIST[@]}|\${CAL_LIST[1]-}|$PWD|$HOME|$CAL_GIVEN|$OBSERVE_ROSTER"; }
`);
    writeFileSync(needing, `CAL_ROW=first; . '${owning}'; CAL_ROW="$CAL_ROW, and after"\nneeds_it() { :; }\n`);
    const module = join(place, "owning.ts");
    writeFileSync(module, declared(module, ["function owns(st: State): Acts", "function load(st: State): Acts"]));
    const shown: Translated<Cal> = (st) => `${st.CAL_ROW}|${st.CAL_N}|${st.CAL_LIST.length}|${st.CAL_LIST[1] ?? ""}|${st.PWD}|${st.env["HOME"]}|${st.env["CAL_GIVEN"]}|${st.OBSERVE_ROSTER}\n`;
    const calls = ["shows", "shows", "shows"].map((name) => ({ name, call: shown, calls: [{ bash: PLAIN, env: { CAL_SENT: "sent", CAL_GIVEN: "{here}/given", OBSERVE_ROSTER: "{here}/roster" } }] }));
    const made = async (library: string, run: (st: Cal) => void): Promise<readonly string[]> => {
      const state = (shell: Shell & Voice): Cal & Voice => { const st = { ...startState(shell), CAL_ROW: "", CAL_N: 0, CAL_LIST: [] }; expect(st.loaded.size).toBe(0); run(st); return st; };
      return (await differences({ ...cal, load: [library, showing], state, callees: [{ module, shell: owning }] }, calls)).map((one) => one.join("\n"));
    };
    expect(await made(owning, (st) => { LIBRARIES.get(owning)?.(st); expect(st.loaded.has(owning)).toBe(true); })).toEqual(["", "", ""]);
    // Once as the shell loaded it, and once for the three states, which are made alike.
    expect(readFileSync(log, "utf8")).toBe("owning\nowning\n");

    // A written library that needs one that is not: it counts as loaded while its own lines still run, and the other is still seen to load.
    Reflect.apply(Map.prototype.set, LIBRARIES, [needing, (st: Cal) => {
      st.loaded = new Set([...st.loaded, needing]);
      st.CAL_ROW = "first";
      LIBRARIES.get(owning)?.(st);
      st.CAL_ROW += ", and after";
    }]);
    try {
      expect(await made(needing, (st) => { LIBRARIES.get(needing)?.(st); expect([...st.loaded].sort()).toEqual([needing, owning]); })).toEqual(["", "", ""]);
    } finally {
      Reflect.apply(Map.prototype.delete, LIBRARIES, [needing]);
    }
  }, 60_000);

  test("a script whose functions are taken is among the loaded files, so its functions are there to be asked for", async () => {
    let loaded: ReadonlySet<string> = new Set();
    expect(await told({ ...toy, take: [script] }, [["first", (st, a) => { loaded = st.loaded; return `first ${a}\n`; }, { args: ["a"], bash: PLAIN }]])).toEqual([""]);
    expect([...loaded].sort()).toEqual([script, library].sort());
  }, 60_000);

  test("no module of the program or of the workshop reads the comparison", () => {
    const read = (path: string): readonly string[] => [...readFileSync(path, "utf8").matchAll(/(?:from|import|import\() ?"(\.[^"]+)"/g)].map(([, to = ""]) => relative(ROOT, resolve(dirname(path), to)));
    expect(read(join(import.meta.dir, "compare.test.ts"))).toContain("tests/units/compare.ts");
    const modules = ["payload/ts", "tools/ts"].map((folder) => readdirSync(join(ROOT, folder), { recursive: true, encoding: "utf8" }).filter((path) => path.endsWith(".ts")).map((path) => join(ROOT, folder, path)));
    for (const list of modules) expect(list.flatMap(read).length).toBeGreaterThan(list.length / 2);
    expect(modules.flat().filter((path) => read(path).some((to) => to.startsWith("tests/units/")))).toEqual([]);
  });
});

// The list for a whole test file, asked in a test of its own.
const listed = comparison<Cal>({ ...cal, each: { bash: PLAIN } });
listed.same("asks_waits", (st, a) => callees.waits_for(st, a), ["a"], ["b"]);
listed.same("asks_speaks", (st, a) => { if (callees.speaks(st, a) !== 0) st.out("it said no\n"); }, ["a"]);
test("one call gives the callees the shell answered for in a whole test file", async () => {
  expect(await listed.stoodIn()).toEqual(["speaks", "waits_for"].map((name) => `${join(place, "callees.ts")} ${name}`));
});

// What a unit's own test file looks like, on functions of the shell itself.
const shell = (st: Shell & Voice): Shell & Voice => st;
const loader = comparison<Shell>({ load: ["payload/scripts/lib/loader.sh"], state: shell });
loader.same("bionic_unread", (_, what) => `${what} could not be read`, ["the plan"], [""], { args: ["é\udcff\n"], ...EVERYWHERE });
loader.same("log_text", (_, text) => text.replaceAll("|", "¦"), ["a|b||"], ["none"], [""], ["|\n|\n"]);
