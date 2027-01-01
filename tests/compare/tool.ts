// A comparison: the shell and the new code are handed the same inputs, and the two answers are held to be the same value.
//
//   comparison({
//     commit: FINAL_BUILD,
//     load: ["payload/scripts/lib/plan.sh", …],                     // files of the shell, loaded in this order
//     ask: 'plan_scale a.plan.md',                                  // the shell text that answers one input
//     inputs: plans,
//     given: (plan) => ({ files: { "a.plan.md": plan } }),          // how the shell is handed an input
//     read: ({ out }) => out.trimEnd() || undefined,                // what the shell printed, as a value
//     ours: (plan) => readPlan(plan).scale,                         // the new code's answer, as the same value
//     fault: (plan) => …,                                           // new code with one fault, which has to be told of
//   });
//
// The shell is the whole tree of the commit, since a library loads its sisters from beside itself. The tree is written once in a
// run, in the run's own folder, and every comparison reads that one. A call that changes anything in it is an error, and the tree
// is written anew, so no answer rests on what an earlier call left. One bash loads the files once and answers every input, each
// in a subshell and in an empty folder of its own, so that starting bash is paid for once. Where each answer takes a second or
// more, `parts` has several do so side by side. A variable a function sets is printed by `ask`.
//
// A shell that was not asked must never look like one that answered: a file that does not load, a function that is not there, a
// shell that is ended and a text that one of the two sides would hold otherwise are each an error, and no difference. What the
// shell itself silences stays silent: a missing function whose status and words a library throws away is for `read` to see.
import { expect, test } from "bun:test";
import { spawn, spawnSync } from "node:child_process";
import { closeSync, existsSync, mkdirSync, mkdtempSync, openSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { writeTree } from "../../tools/ts/recorded.ts";

/** What the shell is handed for one input. */
export interface Given {
  /** `$1`, `$2` and on in `ask`. */
  readonly args?: readonly string[];
  /** Standard input; empty when nothing is said. */
  readonly input?: string;
  /** Files by their paths in the folder `ask` starts in. */
  readonly files?: Readonly<Record<string, string>>;
}
/** What the shell printed for one input, and its status. */
export interface Said {
  readonly out: string;
  readonly err: string;
  readonly rc: number;
}
export interface Comparison<Input, Value> {
  /** The commit whose shell answers. */
  readonly commit: string;
  /** Shell files by their paths in the repository. They are loaded whole, and say nothing while they load. */
  readonly load: readonly string[];
  /**
   * Shell text, run as the body of a function for each input. $HOME and $TMPDIR are folders of that input alone, and
   * $SHELL_TREE is the whole tree of the commit, for a script that is to be started and not loaded. A call that is
   * to change it copies it first.
   */
  readonly ask: string;
  readonly inputs: readonly Input[];
  readonly given: (input: Input) => Given;
  readonly read: (said: Said) => Value;
  readonly ours: (input: Input) => Value;
  readonly fault: (input: Input) => Value;
  /** The seconds after which the shell is ended. */
  readonly limit?: number;
  /** How many shells answer at once, each its part of the inputs. One where it is not said. */
  readonly parts?: number;
}
/** The shell's answer to one input. */
export interface Answer<Input, Value> {
  /** Which input it is, in words. */
  readonly of: string;
  readonly input: Input;
  readonly value: Value;
}

/** Seconds: enough for a thousand inputs that each start a few programs. */
const LIMIT = 300;

/** Two tests: the new code gives the shell's answer to every input, and the kept fault does not. */
export function comparison<Input, Value>(one: Comparison<Input, Value>): void {
  let asked: Promise<readonly Answer<Input, Value>[]> | undefined;
  const shell = (): Promise<readonly Answer<Input, Value>[]> => (asked ??= shellAnswers(one));
  const wait = ((one.limit ?? LIMIT) + 60) * 1000;
  test("the new code gives the shell's answer to every input", async () => {
    const answers = await shell();
    expect(answers.length).toBe(one.inputs.length);
    expect(differences(answers, one.ours).join("\n")).toBe("");
  }, wait);
  test("the fault kept beside it is told of", async () => {
    expect(differences(await shell(), one.fault)).not.toEqual([]);
  }, wait);
}

/** Each input on which the new code gives another value than the shell gave. */
export function differences<Input, Value>(shell: readonly Answer<Input, Value>[], mine: (input: Input) => Value): readonly string[] {
  return shell.flatMap(({ of, input, value }) => {
    const own = on(of, () => mine(input));
    return Bun.deepEquals(value, own, true) ? [] : [`${of}:\n${apart(shown(value), shown(own))}`];
  });
}

// ---- the shell's side

/** The shell's answer to each input, in their order. */
export async function shellAnswers<Input, Value>({ commit, load, ask, inputs, given, read, limit = LIMIT, parts = 1 }: Omit<Comparison<Input, Value>, "ours" | "fault">): Promise<readonly Answer<Input, Value>[]> {
  if (inputs.length === 0) throw new Error("no input is given, so nothing is shown");
  const batch = realpathSync(mkdtempSync(join(tmpdir(), "compare.")));
  const tree = treeOf(commit);

  const calls = inputs.map((input, i) => {
    const [of, place] = [`input ${i + 1} of ${inputs.length}, ${cut(shown(input), 0)}`, join(batch, String(i))];
    return { of, input, place, text: on(of, () => callText(place, given(input))) };
  });
  const shells = await Promise.all(Array.from({ length: parts }, async (_, part) => {
    const [script, loading, saying] = [join(batch, `ask-${part}.sh`), join(batch, `loading-${part}`), join(batch, `saying-${part}`)];
    writeFileSync(script, [
      "{", ":", ...load.map((path) => `. ${quoted(join(tree, path))}`), `} > ${quoted(loading)} 2>&1`,
      "_compare_ask() {", ask, "}",
      ...calls.filter((_call, i) => i % parts === part).map(({ text }) => text), "",
    ].join("\n"));
    const ended = await bash(script, saying, { PATH: process.env["PATH"], LANG: "C.UTF-8", HOME: batch, TMPDIR: batch, SHELL_TREE: tree }, batch, limit);
    return { loaded: existsSync(loading) ? textOf(loading) : "", why: (): string => `${ended ? `the shell was ended after ${limit} s` : "the shell did not come to its end"}: ${textOf(saying)}` };
  }));

  const changed = spawnSync("/usr/bin/find", [tree, "-cnewer", endOf(tree)], { encoding: "utf8" });
  if (changed.status !== 0 || changed.stdout !== "") {
    trees.delete(commit);
    throw new Error(`a call changed the shell's tree, which every call reads: ${changed.stdout}${changed.stderr}`);
  }
  const loaded = shells.map((one) => one.loaded).find((text) => text !== "");
  if (loaded !== undefined) throw new Error(`the shell's files did not load: ${loaded}`);
  return calls.map(({ of, input, place }, i) => on(of, () => {
    const said = saidIn(place);
    if (said === undefined) throw new Error(shells[i % parts]?.why());
    if (said.rc === 127 || /: command not found$/m.test(said.err)) throw new Error(`the shell did not find what it was to run, status ${said.rc}: ${said.err}`);
    return { of, input, value: read(said) };
  }));
}

/** The trees written so far, each by its commit. Bun keeps this module from one test file to the next. */
const trees = new Map<string, string>();
/** The one tree of a commit. */
function treeOf(commit: string): string {
  const written = trees.get(commit);
  if (written !== undefined) return written;
  const tree = join(realpathSync(mkdtempSync(join(tmpdir(), "compared."))), "tree");
  writeTree(commit, tree);
  // It is not closed to writing: a folder that is closed cannot be emptied, so the run's folder would stay behind, and a shell
  // that was quietly kept from a write would give another answer than it gives elsewhere.
  writeFileSync(endOf(tree), "");
  trees.set(commit, tree);
  return tree;
}
/** The file written after the tree: what is newer in the tree was changed since. */
const endOf = (tree: string): string => `${tree}.written`;

/** The lines of one call, whose files are laid out in `place`. */
function callText(place: string, { args = [], input = "", files = {} }: Given): string {
  const here = join(place, "here");
  for (const folder of [here, join(place, "home"), join(place, "tmp")]) mkdirSync(folder, { recursive: true });
  writeFileSync(join(place, "in"), sound(input));
  for (const [name, text] of Object.entries(files)) {
    mkdirSync(dirname(join(here, name)), { recursive: true });
    writeFileSync(join(here, name), sound(text));
  }
  const words = args.map((word) => {
    if (word.includes("\0")) throw new Error("an argument holds a NUL, which bash drops");
    return ` ${quoted(sound(word))}`;
  });
  const at = (name: string): string => quoted(join(place, name));
  return [
    `( cd ${quoted(here)} || exit; export HOME=${at("home")} TMPDIR=${at("tmp")}`,
    `_compare_ask${words.join("")}`,
    `) < ${at("in")} > ${at("out")} 2> ${at("err")}`,
    `echo "$?" > ${at("status")}`,
  ].join("\n");
}
/** What a call left; undefined when the shell did not come to its end. */
function saidIn(place: string): Said | undefined {
  const status = join(place, "status");
  return existsSync(status) ? { out: textOf(join(place, "out")), err: textOf(join(place, "err")), rc: Number(textOf(status)) } : undefined;
}

/** Runs a script by the bash its own files name in their first line. True when it had to be ended. */
async function bash(script: string, saying: string, env: Readonly<Record<string, string | undefined>>, cwd: string, limit: number): Promise<boolean> {
  const said = openSync(saying, "w");
  const child = spawn("/bin/bash", [script], { cwd, env, detached: true, stdio: ["ignore", said, said] });
  closeSync(said);
  // The whole group goes, at the limit and after the end, so that nothing a call started runs on.
  const endAll = (): void => {
    try {
      if (child.pid !== undefined) process.kill(-child.pid, "SIGKILL");
    } catch {
      // Nothing of the group is left.
    }
  };
  let ended = false;
  const timer = setTimeout(() => {
    ended = true;
    endAll();
  }, limit * 1000);
  await new Promise((done, failed) => {
    child.on("error", failed);
    child.on("exit", done);
  });
  clearTimeout(timer);
  endAll();
  return ended;
}

const quoted = (text: string): string => `'${text.replaceAll("'", "'\\''")}'`;
/** A text both sides hold alike: half of a character would be written as another. */
function sound(text: string): string {
  if (!text.isWellFormed()) throw new Error("a text holds half of a character, which no file can hold");
  return text;
}
function textOf(path: string): string {
  try {
    return new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(readFileSync(path));
  } catch (error) {
    throw new Error(`what the shell printed is not UTF-8, or cannot be read: ${path}`, { cause: error });
  }
}

// ---- what is said of an input

/** Does something for an input, and says in an error which one it was. */
function on<T>(of: string, act: () => T): T {
  try {
    return act();
  } catch (error) {
    throw new Error(`${of}: ${error instanceof Error ? error.message : String(error)}`, { cause: error });
  }
}
const shown = (value: unknown): string => Bun.inspect(value, { depth: Infinity, compact: true, sorted: true });
function apart(right: string, own: string): string {
  let same = 0;
  while (same < right.length && right[same] === own[same]) same += 1;
  return `  shell    ${cut(right, same)}\n  new code ${cut(own, same)}`;
}
/** A long text from shortly before one place in it. */
function cut(text: string, at: number): string {
  const from = text.length <= 400 ? 0 : Math.max(at - 80, 0);
  return `${from > 0 ? "…" : ""}${text.slice(from, from + 400)}${text.length > from + 400 ? "…" : ""}`;
}
