// The comparison itself: it is silent where a translation is right, and speaks for each way in which one can be wrong. The
// small library below holds one shell function for each thing that is compared.
import "../preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, chmodSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, relative, resolve } from "node:path";
import { exit, notFound, trap } from "../../payload/ts/kit/codes.ts";
import { encode } from "../../payload/ts/kit/text.ts";
import type { Said, Shell, Voice } from "../../payload/ts/shapes.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { type Call, comparison, differences, EVERYWHERE, recordedCommit, shellCopy, type Translated, type Unit } from "./compare.ts";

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

// What a unit's own test file looks like, on functions of the shell itself.
const shell = (st: Shell & Voice): Shell & Voice => st;
const loader = comparison<Shell>({ load: ["payload/scripts/lib/loader.sh"], state: shell });
loader.same("bionic_unread", (_, what) => `${what} could not be read`, ["the plan"], [""], { args: ["é\udcff\n"], ...EVERYWHERE });
loader.same("log_text", (_, text) => text.replaceAll("|", "¦"), ["a|b||"], ["none"], [""], ["|\n|\n"]);
