// What must hold of the source as text, whatever it does when it runs.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { declare, type Place, places } from "../tools/ts/declare.ts";
import { recordedCommit } from "../tools/ts/recorded.ts";
import { shellAt, tableOf } from "../tools/ts/table.ts";

const ROOT = join(import.meta.dir, "..");

/** Every TypeScript file under the folders, by its path in the repository. */
function sources(...folders: readonly string[]): Map<string, string> {
  const found = new Map<string, string>();
  for (const folder of folders) {
    for (const name of readdirSync(join(ROOT, folder), { recursive: true, encoding: "utf8" })) {
      if (name.endsWith(".ts")) found.set(`${folder}/${name}`, readFileSync(join(ROOT, folder, name), "utf8"));
    }
  }
  return found;
}

describe("REMOVAL", () => {
  const KIT = "payload/ts/kit/fs.ts";
  const REFUSAL = "tests/kit-fs.test.ts";

  /**
   * Each way a file could remove a folder with what it holds, other than by the kit's removal. What may pass is named: the
   * system's calls come by name from "node:fs", `rmSync` stands once in the kit, and `rmdirSync` takes a path and no more.
   */
  function faults(files: ReadonlyMap<string, string>): readonly string[] {
    const found: string[] = [];
    for (const [path, whole] of files) {
      const text = whole.split("\n").filter((line) => !/^\s*(\/\/|\/\*|\*)/.test(line)).join("\n");
      const say = (why: string): void => { found.push(`${path}: ${why}`); };
      const named = [...text.matchAll(/^import \{([^}]*)\} from "node:fs";$/gm)].flatMap((one) => (one[1] ?? "").split(",")).map((one) => one.trim());
      if ([...text.matchAll(/["'`](?:node:)?fs(?:\/\w+)?["'`]/g)].length !== [...text.matchAll(/^import \{[^}]*\} from "node:fs";$/gm)].length) say("reaches the file calls in a way this test cannot read");
      for (const name of named) {
        if (/^(rm|promises|rmdir)\b/.test(name) || /^\w+ as /.test(name) || (name === "rmSync" && path !== KIT)) say(`takes ${name}`);
      }
      const uses = [...text.matchAll(/\brmSync\b/g)].length;
      if (uses !== (path === KIT ? 2 : 0)) say(`names rmSync ${uses} times`);
      if (/\brmdirSync\((?!\w+\))/.test(text)) say("hands rmdirSync more than a path");
      if (/["'`](?:\/usr)?(?:\/bin\/)?rm["'`]|\$`[^`]*\brm\b/.test(text)) say("starts the program rm");
    }
    return found;
  }

  test("the kit's removal is the one caller of the system's recursive removal", () => {
    const files = sources("payload/ts", "tools/ts");
    expect(files.get(KIT)).toMatch(/\nfunction removeWhole\(path: string\): void \{\n {2}rmSync\(path, \{ recursive: true, force: true \}\);\n\}\n/);
    expect([...(files.get(KIT) ?? "").matchAll(/\bremoveWhole\b/g)].length).toBe(2);
    expect(files.has("tools/ts/fenced.ts")).toBe(true);
    expect(faults(files)).toEqual([]);
  });

  const HEAD = 'import { rmSync } from "node:fs";\n';
  const planted: readonly (readonly [string, string, string, string])[] = [
    ["a module's own rmSync", "payload/ts/a.ts", `${HEAD}rmSync("a", { recursive: true });\n`, "takes rmSync"],
    ["another file of the kit", "payload/ts/kit/a.ts", `${HEAD}rmSync("a", { recursive: true });\n`, "takes rmSync"],
    ["a tool", "tools/ts/a.ts", `${HEAD}rmSync("a", { recursive: true });\n`, "takes rmSync"],
    ["a second call in the kit", KIT, `${HEAD}rmSync("a");\nrmSync("b");\n`, "names rmSync 3 times"],
    ["another name for it", "payload/ts/a.ts", 'import { rmSync as gone } from "node:fs";\ngone("a");\n', "takes rmSync as gone"],
    ["the call that answers later", "payload/ts/a.ts", 'import { rm } from "node:fs";\nrm("a", () => {});\n', "takes rm"],
    ["the promised calls", "payload/ts/a.ts", 'import { rm } from "node:fs/promises";\nawait rm("a");\n', "cannot read"],
    ["the promised calls by the first module", "payload/ts/a.ts", 'import { promises } from "node:fs";\nawait promises.rm("a");\n', "takes promises"],
    ["the whole module", "payload/ts/a.ts", 'import * as fs from "node:fs";\nfs["rm" + "Sync"]("a");\n', "cannot read"],
    ["the module as its default", "payload/ts/a.ts", 'import fs from "fs";\nfs.rmSync("a");\n', "cannot read"],
    ["the module while running", "payload/ts/a.ts", 'const fs = await import("node:fs");\nfs.rmSync("a");\n', "cannot read"],
    ["rmdirSync with a wish", "payload/ts/a.ts", 'import { rmdirSync } from "node:fs";\nrmdirSync("a", { recursive: true });\n', "more than a path"],
    ["the program", "payload/ts/a.ts", 'run(st, ["rm", "-rf", "a"]);\n', "starts the program rm"],
    ["the program by its path", "tools/ts/a.ts", 'spawnSync("/bin/rm", ["-rf", "a"]);\n', "starts the program rm"],
    ["the program by Bun's shell", "tools/ts/a.ts", "await Bun.$`rm -rf a`;\n", "starts the program rm"],
  ];
  for (const [name, path, text, why] of planted) {
    test(`it finds ${name}`, () => {
      expect(faults(new Map([[path, text]])).filter((one) => one.startsWith(`${path}: `) && one.includes(why))).not.toEqual([]);
    });
  }
  test("it lets pass a file that removes one file or an empty folder, and words about rm", () => {
    const text = '// as `rm -rf` does\nimport { mkdirSync, rmdirSync, unlinkSync } from "node:fs";\nmkdirSync("a", { recursive: true });\nrmdirSync(path);\nunlinkSync("b");\nst.out("rm -rf it yourself\\n");\n';
    expect(faults(new Map([["payload/ts/a.ts", text]]))).toEqual([]);
  });

  /** What is wrong with the refusal's test: it must stand, and be able to remove nothing. */
  function refusalFaults(text: string): readonly string[] {
    const block = /\ndescribe\("REFUSES", \(\) => \{\n[\s\S]*?\n\}\);\n/.exec(text)?.[0];
    if (block === undefined) return ["§ REFUSES is not there"];
    const calls = [...block.matchAll(/removeTree\((?:[^()]|\([^()]*\))*\)/g)].map((one) => one[0]);
    return [
      ...(calls.length === 0 ? ["it asks the removal nothing"] : []),
      ...calls.filter((one) => !one.endsWith(", record)")).map((one) => `a call with no recorder: ${one}`),
      ...[...block.matchAll(/\b(?:rm|rmSync|rmdirSync|unlinkSync|removeFile|removeEmpty|spawnSync)\(/g)].map((one) => `it can remove: ${one[0]}`),
    ];
  }
  test("the refusal's test stands, and hands the removal a recorder and never the system's own", () => {
    const text = readFileSync(join(ROOT, REFUSAL), "utf8");
    expect(refusalFaults(text)).toEqual([]);
    expect(refusalFaults(text.replace('describe("REFUSES"', 'describe.skip("REFUSES"'))).toEqual(["§ REFUSES is not there"]);
    expect(refusalFaults(text.replace("owner, paths, record)", "owner, paths)"))).toEqual(["a call with no recorder: removeTree(st, owner, paths)"]);
    expect(refusalFaults(text.replace("taken.push(path);", "rmSync(path);"))).toEqual(["it can remove: rmSync("]);
  });
});

describe("MAP", () => {
  // Reading the whole shell takes about fifteen seconds, and several times that on a busy machine.
  const LONG = 240_000;
  let kept: readonly Place[] | undefined;
  const all = (): readonly Place[] => (kept ??= places(tableOf(shellAt(recordedCommit()))));
  const textOf = (path: string): string => (existsSync(join(ROOT, path)) ? readFileSync(join(ROOT, path), "utf8") : "");

  /** The functions with no entry at the place that is theirs: an exported function of a module, or the shell file that stays. */
  function without(found: readonly Place[], read: (path: string) => string): readonly string[] {
    const held = new Map<string, ReadonlySet<string>>();
    for (const { module } of found) {
      if (held.has(module)) continue;
      const entry = module.endsWith(".sh") ? /^[ \t]*(\w+)\(\)/gm : /^export (?:async )?function (\w+)/gm;
      held.set(module, new Set([...read(module).matchAll(entry)].map(([, name = ""]) => name)));
    }
    return found.filter(({ module, as }) => !(held.get(module)?.has(as) ?? false)).map(({ file, name, module, as }) => `${file} ${name}: no ${as} in ${module}`);
  }

  test("every function of the shell has an entry, and no two share one but the two forms of time_local", () => {
    const found = all();
    expect(found.length).toBeGreaterThan(3000);
    expect(without(found, textOf)).toEqual([]);
    const taken = new Map<string, string[]>();
    for (const { file, name, module, as } of found) taken.set(`${module} ${as}`, [...(taken.get(`${module} ${as}`) ?? []), `${file} ${name}`]);
    expect([...taken.values()].filter((some) => some.length > 1 && !some.every((one) => one.startsWith("payload/scripts/remove.sh ")))).toEqual([["payload/scripts/lib/time.sh time_local", "payload/scripts/lib/time.sh time_local"]]);
  }, LONG);

  test("it finds a function whose entry is gone, one that is there under another name, and a module that is not there", () => {
    const found = all().filter(({ file }) => file === "payload/scripts/lib/time.sh");
    expect(without(found, textOf)).toEqual([]);
    const planted = (change: (text: string) => string): readonly string[] => without(found, (path) => change(textOf(path)));
    expect(planted((text) => text.replace("export function iso_now(", "function iso_now("))).toEqual(["payload/scripts/lib/time.sh iso_now: no iso_now in payload/ts/scripts/lib/time.ts"]);
    expect(planted((text) => text.replace("export function iso_now(", "export function isoNow("))).toEqual(["payload/scripts/lib/time.sh iso_now: no iso_now in payload/ts/scripts/lib/time.ts"]);
    expect(planted(() => "").length).toBe(found.length);
  }, LONG);

  test("the script that takes bionic away stays shell, and its functions' entries are in it", () => {
    const stays = all().filter(({ module }) => module.endsWith(".sh"));
    expect([...new Set(stays.map(({ module }) => module))]).toEqual(["payload/scripts/remove.sh"]);
    expect(stays.length).toBeGreaterThan(70);
  }, LONG);
});

describe("DECLARE", () => {
  const LIB = "payload/scripts/lib/small.sh";
  const HOOK = "hooks/small.sh";
  const [LIB_TS, HOOK_TS] = ["payload/ts/scripts/lib/small.ts", "payload/ts/hooks/small.ts"];
  const MAIN = "// The entry.\n// The modules of the doors and the parts.\n// What follows is written by hand.\nrun();\n";
  const SMALL = `said() { printf '%s\\n' "$1"; }
sm_mark() {  # <name> [<the value>] -> name: value
  said "$1: \${2:-none}"
}
sm_has() { grep -q "$2" "$1"; }
sm_set() { local v="$1"; SM_ROW="$v"; SM_LIST=(a b); }
sm_last() { [ $# -gt 1 ] || return 2; tail -n "$2" "$1"; }
sm_count() { grep -c .; }
sm_stop() { said "$1"; exit 3; }
sm_try() { [ -n "$1" ] || sm_stop "nothing"; said "$1"; }
sm_over() { ( said() { printf 'over %s\\n' "$1"; }; sm_mark a b ); }
SM_ROW=""
`;
  const SCRIPT = `#!/bin/bash
. "$BIONIC_LIB/small.sh"
sm_mark a; sm_mark a b
sm_has f x && sm_set "$1" && echo "$SM_ROW" "\${SM_LIST[0]}"
x="$(sm_last a)" || exit 1
printf 'a\\n' | sm_count
sm_try "$x"; sm_over
SM_ROW=mine
SM_WAY=quick sm_way
`;
  const shell = (lib = SMALL, hook = SCRIPT): ReadonlyMap<string, string> => new Map([[LIB, `${lib}sm_way() { echo "$SM_WAY"; }\n`], [HOOK, hook]]);
  const made = (texts: ReadonlyMap<string, string>, there: Readonly<Record<string, string>> = {}): ReturnType<typeof declare> => declare(texts, "", (path) => ({ "payload/ts/main.ts": MAIN, ...there })[path]);
  const heads = (text = ""): readonly string[] => text.split("\n").filter((line) => line.startsWith("export "));

  test("each function is declared as the shell uses it: its shape, its arguments, what it is fed, who may write", () => {
    const { files, differs } = made(shell());
    expect(differs).toEqual([]);
    expect(heads(files.get(LIB_TS))).toEqual([
      "export function said(st: State, arg1: string): Prints {",
      'export function sm_mark(st: State, name: string, value = ""): Prints {',
      "export function sm_has(st: State, arg1: string, arg2: string): StatusOnly<number> {",
      'export function sm_set(st: State, v: string): Sets<"SM_LIST" | "SM_ROW"> {',
      "export function sm_last(st: State, arg1: string, arg2?: string): PrintsStatus<number> {",
      "export function sm_count(st: State, input: string): Prints {",
      "export function sm_stop(st: State & Voice, arg1: string): Ends {",
      "export function sm_try(st: State & Voice, arg1: string): Acts {",
      "export function sm_over(st: State): Prints {",
      "export function sm_over__said(st: State, arg1: string): Prints {",
      "export function sm_way(st: State, given: { readonly SM_WAY?: string } = {}): Prints {",
      "export function load(st: State): Acts {",
    ]);
    expect(heads(files.get(HOOK_TS))).toEqual(["export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {"]);
  });

  test("the state has each shared variable once, under its owner, and the functions that others stand in for; the entry has the doors", () => {
    const { files } = made(shell());
    const state = files.get("payload/ts/state.ts") ?? "";
    expect(state).toContain(`  // ${LIB}\n  SM_LIST: readonly string[]; SM_ROW: string;\n`);
    expect(state).toContain('    SM_LIST: [], SM_ROW: env["SM_ROW"] ?? "",\n');
    expect(state).toContain("  said: typeof said;\n");
    expect(state).not.toContain("SM_WAY");
    expect(state).toContain(`  ["${LIB}", load_lib_small],\n`);
    const main = files.get("payload/ts/main.ts") ?? "";
    expect(main).toContain(`  ["${HOOK}", door_hooks_small],\n`);
    expect(main.startsWith("// The entry.\n") && main.endsWith("\n// What follows is written by hand.\nrun();\n")).toBe(true);
  });

  test("what waits is a promise, and so is all that calls it; what it starts beside itself makes nobody wait", () => {
    const at = "payload/scripts/lib/opinion.sh";
    const { files } = made(new Map([[at, `opinion_ask() { sleep 1; echo "$1"; }
op_on() { opinion_ask a; }
op_in() { local t; t="$(opinion_ask a)"; echo "$t"; }
op_beside() { opinion_ask a & }
op_none() { echo a; }
op_on; op_in; op_beside; op_none
`]]));
    expect(heads(files.get("payload/ts/scripts/lib/opinion.ts"))).toEqual([
      "export async function opinion_ask(st: State & Voice, arg1: string): Later<Acts> {",
      "export async function op_on(st: State & Voice): Later<Acts> {",
      "export async function op_in(st: State): Later<Prints> {",
      "export function op_beside(st: State & Voice): Acts {",
      "export function op_none(st: State): Prints {",
      "export function load(st: State): Acts {",
    ]);
    expect(files.get("payload/ts/main.ts")).toContain('  ["opinion_ask", (st, _, [arg1 = ""]) => opinion_ask(st, arg1)],\n');
  });

  test("run again, it adds what the shell gained, keeps every body, and names a declaration that is another now", () => {
    const first = made(shell()).files;
    const lib = (first.get(LIB_TS) ?? "").replace('  return unwritten("sm_has");', "  // Written by a person.\n  return 1;");
    const again = made(shell(), { ...Object.fromEntries(first), [LIB_TS]: lib });
    expect([again.files.get(LIB_TS), again.differs, again.files.get("payload/ts/main.ts")]).toEqual([lib, [], first.get("payload/ts/main.ts")]);
    const more = made(shell(SMALL.replace("sm_set() {", "sm_new() { printf 'a' >&2; exit 4; }\nsm_set() {").replace('sm_has() { grep -q "$2" "$1"; }', "sm_has() { grep -c a f; }"), SCRIPT), { ...Object.fromEntries(first), [LIB_TS]: lib });
    const text = more.files.get(LIB_TS) ?? "";
    expect(text).toContain("  // Written by a person.\n  return 1;\n}\n\n/** Can end the program with 4. */\nexport function sm_new(st: State): Ends {\n");
    expect(text.replace(/\/\*\* Can end the program with 4\. \*\/\nexport function sm_new[^}]*\}\n\n/, "")).toBe(lib);
    expect(more.differs.length).toBe(1);
    expect(more.differs[0]).toStartWith(`${LIB_TS} sm_has: is\n`);
  });

  test("it refuses a function that waits, or runs what it is handed, until a person has said how", () => {
    expect(() => made(shell(`${SMALL}sm_wait() { sleep 1; }\n`))).toThrow(`${LIB} sm_wait: waits, and nothing here says how`);
    expect(() => made(shell(`${SMALL}sm_run() { "$1" < /dev/null > /dev/null; }\n`))).toThrow(`${LIB} sm_run: runs or sets what it is handed by name`);
    expect(() => made(new Map([["payload/scripts/lib/slots.sh", "a() { :; }\n"]]))).toThrow("payload/scripts/lib/slots.sh _slots_lock: settled here, and the shell has no such function");
  });
});
