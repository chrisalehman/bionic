// Each part of the program below the handlers has tests of its own, which need neither the shell nor a recording, and which fail when
// the part does nothing. A part is a folder of the program, and in the domain a module of it. The operations are none: each is run with
// its tool or its event by the process that serves them.
import { spawn } from "node:child_process";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { type Node, SyntaxKind } from "typescript/ast";
import * as is from "typescript/ast/is";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { MODULES } from "../../tools/ts/modules.ts";
import { OVER } from "./emptied.ts";
import { FOLDERS } from "./imports.ts";
import { Flow } from "./flow.ts";
import { isFunction, membersOf, nodesOf, reading, type Source, standsIn, type Tree, wordOf, write } from "./program.ts";
import { textsOf } from "./texts.ts";

/** In the order of their imports. The wordings stand before the modules, for a module's test may ask how what its rules say is worded. */
const PARTS = ["core", "formats", "messages", "system", ...MODULES.map((one) => `domain/${one}`)];
/** The other folders stand above every part: a test that imports one is a handler's. */
const ABOVE = Object.keys(FOLDERS).filter((folder) => !PARTS.some((part) => part.split("/")[0] === folder));

/** The part a test is of: the last of those whose files it takes more than types from, and null where it takes none or is a handler's. */
function subjectOf(files: readonly string[]): string | null {
  const of = (part: string): boolean => files.some((path) => standsIn({ path }, [`${part}/`]));
  return ABOVE.some(of) ? null : (PARTS.findLast(of) ?? null);
}

/** What reads the shell or a recording of it. */
const OF_THE_SHELL = ["tools/ts/recorded.ts", "tools/ts/record.ts", "tests/compare/tool.ts"];
/** The fence each run of the tests stands in. Every test reaches it, and what it starts for the run is no need of the test's. */
const FENCE = "tools/ts/sandbox.ts";
const NAMES_A_SHELL = /^(?:\S*\/)?(?:env )?(?:ba|z|da|k|c|tc|fi)?sh(?: |$)/;
/** A file of the shell's, which is run by its name alone. */
const IS_A_SCRIPT = /^\S*\.sh(?: |$)/;
/** What starts a shell without naming one. */
const STARTS_ONE = new Set(["exec", "execSync", "$"]);
/** Whether a file can start anything at all. A test that reaches none that can starts no shell, whatever files of the shell it names. */
async function startsAProcess({ project }: Tree, source: Source): Promise<boolean> {
  return source.imports.some(({ from, file, names }) => file === null && (/^(?:node:)?child_process$/.test(from ?? "") || names.some((one) => /^(?:\$|spawn)/.test(one))))
    || (await membersOf(project, source)).some(({ name }) => /^(?:\$$|spawn)/.test(name));
}
async function namesAShell(flow: Flow, source: Source): Promise<boolean> {
  if (source.imports.some(({ file, names }) => file === null && names.some((one) => STARTS_ONE.has(one)))) return true;
  const isAsked = (node: Node): boolean => (is.isShorthandPropertyAssignment(node) || (is.isPropertyAssignment(node) && node.initializer.kind !== SyntaxKind.FalseKeyword)) && wordOf(node.name) === "shell";
  if (nodesOf(source).some(isAsked)) return true;
  if ((await membersOf(flow.tree.project, source)).some(({ name }) => /^(?:SHELL|execSync|\$)$/.test(name))) return true;
  return (await textsOf(flow, source)).some(({ text }) => NAMES_A_SHELL.test(text) || IS_A_SCRIPT.test(text));
}

/** The functions of a file that do something, each with the text it does it by. */
const bodiesOf = (source: Source): readonly Node[] => nodesOf(source).flatMap((node) => (isFunction(node) ? [node.body] : []));

/** A file whose functions do nothing once the mark is set. */
export function emptied(source: Source): string {
  const at = (node: Node): number => node.getStart(source.file);
  const put = bodiesOf(source).flatMap((body): readonly (readonly [number, string])[] =>
    (is.isBlock(body) ? [[at(body) + 1, ` if (globalThis.${OVER}) return;`]] : [[at(body), `(globalThis.${OVER} ? undefined : (`], [body.end, "))"]]));
  // Where one text ends and another begins at one place, the inner one closes first.
  let [text, from] = ["", 0];
  for (const [place, more] of put.toSorted(([one], [other]) => one - other)) {
    text += source.file.text.slice(from, place) + more;
    from = place;
  }
  return text + source.file.text.slice(from);
}

interface Ran {
  readonly code: number | null;
  /** The name of the first test that failed, and null where none did. */
  readonly failed: string | null;
  readonly said: string;
}
function run(root: string, words: readonly string[], more: Readonly<Record<string, string>> = {}): Promise<Ran> {
  return new Promise((resolve, reject) => {
    const child = spawn(process.execPath, ["test", ...words], { cwd: root, env: { ...process.env, ...more }, stdio: ["ignore", "pipe", "pipe"] });
    let said = "";
    child.stdout.on("data", (bytes: Buffer) => { said += bytes.toString(); });
    child.stderr.on("data", (bytes: Buffer) => { said += bytes.toString(); });
    child.on("error", reject);
    child.on("close", (code) => resolve({ code, failed: /^\(fail\) (.*?)(?: \[[\d.]+m?s\])?$/m.exec(said)?.[1] ?? null, said }));
  });
}

/** What is wrong with a part's tests: it has none, or none of them fails when the part does nothing. */
async function faultOf(root: string, part: string, own: readonly Source[], tests: readonly string[]): Promise<string | null> {
  if (tests.length === 0) return `${part}: has no test of its own that needs neither the shell nor a recording`;
  const folder = mkdtempSync(join(tmpdir(), "emptied-"));
  write(folder, Object.fromEntries(own.map((source) => [source.path, emptied(source)])));
  for (const test of tests) {
    const empty = await run(root, ["--bail=1", "--preload", join(ROOT, "tests/shape/emptied.ts"), `./${test}`], { BIONIC_TEST_EMPTIED: folder, BIONIC_TEST_ROOT: root });
    if (empty.code === 0) continue;
    if (empty.failed === null) return `${part}: ${test} ended with ${empty.code} and no test that failed: ${empty.said.slice(-2000)}`;
    // The same test passes with the part as it is, so the emptied part is why it failed.
    const whole = await run(root, ["-t", `^${RegExp.escape(empty.failed.replaceAll(" > ", " "))}$`, `./${test}`]);
    return whole.code === 0 ? null : `${part}: ${test} fails with the part as it is too: ${empty.failed}`;
  }
  return `${part}: its tests pass when it does nothing: ${tests.join(", ")}`;
}

export const faults = (root: string): Promise<readonly string[]> => reading(root, async (tree) => {
  const { sources, program } = tree;
  const byPath = new Map(sources.map((source) => [source.path, source]));
  /** A file, and the files it reaches by its imports. What is not followed is among them, and nothing behind it. */
  const reached = (path: string, follows: (path: string) => boolean): readonly string[] => {
    const all = new Set([path]);
    for (const one of all) {
      const source = byPath.get(one);
      if (source !== undefined && follows(one)) for (const { file, typesOnly } of source.imports) if (file !== null && !typesOnly) all.add(file);
    }
    return [...all];
  };
  const starts = new Set<string>();
  for (const source of sources.filter(({ path }) => path !== FENCE)) if (await startsAProcess(tree, source)) starts.add(source.path);
  const all = sources
    .filter(({ path }) => path.startsWith("tests/") && path.endsWith(".test.ts") && !path.startsWith("tests/shape/"))
    .map(({ path }) => ({ path, files: reached(path, () => true) }));
  const isStarting = (files: readonly string[]): boolean => files.some((one) => starts.has(one));
  // To read the texts of a file takes long, and what a test that starts nothing names is asked by nobody.
  const starting = new Set(all.flatMap(({ files }) => (isStarting(files) ? files : [])));
  // What the tests start, and not what the program does: a test of the system folder starts what that folder is there to start.
  const around = sources.filter(({ path }) => path !== FENCE && /^(?:tests|tools)\//.test(path));
  const flow = new Flow(tree, around);
  const names = new Set<string>();
  for (const source of around) if (starting.has(source.path) && await namesAShell(flow, source)) names.add(source.path);
  const needsTheShell = (files: readonly string[]): boolean => files.some((one) => OF_THE_SHELL.includes(one)) || (isStarting(files) && files.some((one) => names.has(one)));
  const tests = all
    .filter(({ files }) => !needsTheShell(files))
    .map(({ path }) => ({ path, of: subjectOf(reached(path, (one) => one.startsWith("tests/"))) }));
  const asked = PARTS.flatMap((part) => {
    const own = program.filter((source) => standsIn(source, [`${part}/`]) && bodiesOf(source).length > 0);
    return own.length === 0 ? [] : [{ part, own, tests: tests.filter(({ of }) => of === part).map(({ path }) => path) }];
  });
  if (asked.length === 0) throw new Error(`${root}: no part of the program has a function`);
  const found = await Promise.all(asked.map(({ part, own, tests: its }) => faultOf(root, part, own, its)));
  return found.filter((one) => one !== null);
});
