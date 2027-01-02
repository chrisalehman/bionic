// § SHELL-STRINGS: no command of a shell is put together from values, and git runs by the commands of one closed list.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { FRONTS, SHELLS } from "../../payload/ts/domain/shell-command/programs.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { beyondKnown } from "./known.ts";
import { plant } from "./program.ts";
import { faults } from "./shell-strings.ts";

const START = "export const start = (program: \"git\" | \"ps\", words: readonly string[]): string => program + words.length;\n";
/** A list of git's commands as system/git.ts has it, with what is given in it. */
const git = (commands: string, more = ""): string => `import { start } from "./start.ts";
const LISTED = Symbol("a command of the list");
type Words = (at: string) => readonly string[];
interface GitCommand { readonly [LISTED]: true; readonly words: Words; readonly at: string | null }
function command(folder: string, words: readonly string[] | Words, reads: () => null, particular: { readonly at?: string | null } = {}): GitCommand {
  return { [LISTED]: true, words: typeof words === "function" ? words : () => [folder, ...words], at: null, ...particular };
}
const nothing = (): null => null;
export const COMMANDS = {
  top: (folder: string) => command(folder, ["rev-parse", "--show-toplevel"], nothing),
  ${commands}
} as const;
export const run = ({ words, at }: GitCommand): string => start("git", words(at ?? ""));
${more}`;

describe("SHELL-STRINGS", () => {
  test("the program puts no command together and starts git by its closed list alone", async () => {
    expect(beyondKnown("SHELL-STRINGS", await faults(ROOT))).toEqual([]);
  }, 60_000);

  const JOINED = "a command is put together from values";
  const texts: readonly (readonly [string, string, string])[] = [
    ["a template", "export const a = (branch: string): string => `git push origin ${branch}`;", "`git push origin ${branch}`"],
    ["a sign", "export const a = (branch: string): string => \"git push origin \" + branch;", "\"git push origin \" + branch"],
    ["a list that is joined", "export const a = (branch: string): string => [\"git\", \"push\", branch].join(\" \");", "[\"git\", \"push\", branch].join(\" \")"],
    ["a list that grew", "export function a(branch: string): string { const all = [\"git\", \"push\"]; all.push(branch); return all.join(\" \"); }", "all.join(\" \")"],
    ["a list with a value whose first one is known", "export const a = (given: string): string => { let branch = \"main\"; branch = given; return [\"git push\", branch].join(\" \"); };", "[\"git push\", branch].join(\" \")"],
    ["a sign before such a value", "export const a = (given: string): string => { let branch = \"main\"; branch = given; return \"git push \" + branch; };", "\"git push \" + branch"],
    ["a text with more behind it", "export const a = (branch: string): string => \"git push \".concat(branch);", "\"git push \".concat(branch)"],
    ["a text that grew", "export function a(branch: string): string { let all = \"git push \"; all += branch; return all; }", "all += branch"],
    ["a word filled in", "export const a = (branch: string): string => \"git push X\".replace(\"X\", branch);", "\"git push X\".replace(\"X\", branch)"],
    ["pieces that go by a name", "const PUSH = \"git push\";\nexport const a = (branch: string): string => `${PUSH} ${branch}`;", "`${PUSH} ${branch}`"],
    ["a piece a function gives back", "const push = (): string => \"git push\";\nexport const a = (branch: string): string => `${push()} ${branch}`;", "`${push()} ${branch}`"],
    ["a function inside another", "export const a = (branch: string): (() => string) => () => `git push ${branch}`;", "`git push ${branch}`"],
    ["what an object works out", "export const a = { branch: \"\" as string, get b(): string { return `git push ${this.branch}`; } };", "`git push ${this.branch}`"],
    ["a value with a first one that is known", "export const a = (given: string): string => { let branch = \"main\"; branch = given; return `git push ${branch}`; };", "`git push ${branch}`"],
    ["a command behind another", "export const a = (folder: string, run: string): string => `${folder} && ${run}`;", "`${folder} && ${run}`"],
    ["a command with its environment before it", "export const a = (head: string, run: string): string => `HEAD=${head} ${run}`;", "`HEAD=${head} ${run}`"],
    ["a command inside a command", "export const a = (run: string): string => `$(${run})`;", "`$(${run})`"],
    ["a program by its whole path", "export const a = (file: string): string => `/bin/cp -R ${file}`;", "`/bin/cp -R ${file}`"],
    ["a list of commands that was handed over", "export const a = (all: readonly string[]): string => all.join(\" && \");", "all.join(\" && \")"],
    ["such a list by a sign that goes by a name", "const OR = \" || \";\nexport const a = (all: readonly string[]): string => all.map((one) => one.trim()).join(OR);", "all.map((one) => one.trim()).join(OR)"],
    ["a text handed to a plain shell", "export const a = (run: string): string => `sh -c ${run}`;", "`sh -c ${run}`"],
    ["a command in brackets", "export const a = (folder: string): string => `(cd ${folder})`;", "`(cd ${folder})`"],
  ];
  const messages: readonly (readonly [string, string, string])[] = [
    ["a command in the code of a wording", "export const a = (branch: string): string => `Type \\`git push ${branch}\\` now.`;", "`Type \\`git push ${branch}\\` now.`"],
  ];
  const at = (i: number): string => `payload/ts/operations/case${i}.ts`;
  const atMessage = (i: number): string => `payload/ts/messages/case${i}.ts`;

  test("each way to put a command together is found", async () => {
    const found = await faults(plant({ ...Object.fromEntries(texts.map(([, text], i) => [at(i), `${text}\n`])), ...Object.fromEntries(messages.map(([, text], i) => [atMessage(i), `${text}\n`])) }));
    for (const [all, pathOf] of [[texts, at], [messages, atMessage]] as const) {
      for (const [i, [name, , shown]] of all.entries()) {
        const mine = found.filter((one) => one.startsWith(`${pathOf(i)}:`)).map((one) => one.slice(one.indexOf(" ") + 1));
        expect({ name, mine }).toEqual({ name, mine: [`${JOINED}: ${shown}`] });
      }
    }
  }, 60_000);

  test("a command that begins with any shell, or with any program that starts another one, is found", async () => {
    const names = [...SHELLS, ...FRONTS.keys()];
    expect(names).toContain("sh");
    const found = await faults(plant(Object.fromEntries(names.map((name) => [`payload/ts/operations/${name}.ts`, `export const a = (given: string): string => \`${name} ${"${given}"}\`;\n`]))));
    expect(names.filter((name) => !found.some((one) => one.startsWith(`payload/ts/operations/${name}.ts:1: ${JOINED}: `)))).toEqual([]);
  }, 60_000);

  test("words for a program's list, a command that is written whole, a sentence and a sum are let pass", async () => {
    expect(await faults(plant({
      "payload/ts/operations/a.ts": `export const a = (branch: string): readonly string[] => ["push", \`refs/heads/\${branch}\`, \`^\${branch}\`, "--", branch];
export const b = "git push && git status";
export const i = "git config user.name value";
export const j = "git push origin " + "main";
export const c = ["git push", "git status"].join(" && ");
const LINES = ["git push || true", "echo done"] as const;
export const d = LINES.map((line) => \`\${line}\\n\`).join("");
export const e = (of: string): string => \`\${of}: no environment; see \${of}\`;
export const f = (all: readonly string[]): number => all.indexOf("git push && git status") + 1;
export const g = (from: number): number => "git push X".indexOf("X", from);
export const h = "git push X".replace("X", "main");
export const k = (all: readonly string[]): string => all.join("; and ") + all.join("|");
`,
      "payload/ts/messages/b.ts": "export const a = (why: string): string => `git could not say it: ${why}. Close the line with \\`-${why}\\`.`;\n",
    }))).toEqual([]);
  }, 60_000);

  test("a place that may put a command together may do no more than that, and has to do it", async () => {
    const path = "payload/ts/domain/close-out/release-check.ts";
    const long = "function typedIn(run: string): string { return `A=1 ${run}`; }\nexport const two = (run: string): string => `${typedIn(run)} && ${typedIn(run)}`;\nexport const more = (run: string): string => `${typedIn(run)} && ${run}`;\n";
    expect(await faults(plant({ [path]: long }))).toEqual([`${path}:3: ${JOINED}: \`\${typedIn(run)} && \${run}\``]);
    // The leave is that one file's.
    const other = "payload/ts/operations/a.ts";
    expect(await faults(plant({ [other]: long.split("\n").slice(0, 2).join("\n") }))).toEqual([`${other}:2: ${JOINED}: \`\${typedIn(run)} && \${typedIn(run)}\``]);
    expect(await faults(plant({ [path]: "export const other = 1;\n" }))).toEqual([`${path}: may put a command together, and does not: typedIn`]);
  }, 60_000);

  const GIT = "payload/ts/system/git.ts";
  const UNOWNED = "a git command that may remove or throw away takes no path that is proved to be bionic's";
  const UNWRITTEN = "the words of a git command are not written out";
  const OUTSIDE = "a command of git outside its closed list";
  const TWICE = "git is started outside the one place that starts its listed commands";
  const commands: readonly (readonly [name: string, commands: string, why: string, more?: string])[] = [
    ["a worktree that goes without a proved path", "a: (folder: string, path: string) => command(folder, [\"worktree\", \"remove\", path], nothing),", UNOWNED],
    ["a proved path that is not in the words", "a: (folder: string, { at, path }: { at: string; path: string }) => command(folder, () => [\"worktree\", \"remove\", path], nothing, { at }),", UNOWNED],
    ["a path in the words that is not the proved one", "a: (folder: string) => command(folder, (place) => [\"worktree\", \"remove\", place], nothing),", UNOWNED],
    ["a proved path that the words leave out", "a: (folder: string, { at, path }: { at: string; path: string }) => command(folder, (_place) => [\"worktree\", \"remove\", path], nothing, { at }),", UNOWNED],
    ["a place in the words with something other than its proof", "a: (folder: string, { at }: { at: string }) => command(folder, (place) => [\"worktree\", \"remove\", place], nothing, { from: at }),", UNOWNED],
    ["a command nobody weighed", "a: (folder: string) => command(folder, [\"gc\"], nothing),", UNOWNED],
    ["a reset", "a: (folder: string, to: string) => command(folder, [\"reset\", \"--hard\", to], nothing),", UNOWNED],
    ["a merge given up without a proved path", "a: (folder: string) => command(folder, [\"merge\", \"--abort\"], nothing),", UNOWNED],
    ["a worktree that goes by force", "a: (folder: string, { at }: { at: string }) => command(folder, (place) => [\"worktree\", \"remove\", \"--force\", place], nothing, { at }),", "a git command is forced"],
    ["the same by one letter", "a: (folder: string, { at }: { at: string }) => command(folder, (place) => [\"worktree\", \"remove\", \"-f\", place], nothing, { at }),", "a git command is forced"],
    ["force in one branch of a choice", "a: (folder: string, { at, hard }: { at: string; hard: boolean }) => command(folder, (place) => [\"worktree\", \"add\", ...(hard ? [\"--force\"] : []), place], nothing, { at }),", "a git command is forced"],
    ["a push that writes over", "a: (folder: string, { at, name }: { at: string; name: string }) => command(folder, (place) => [\"-C\", place, \"push\", \"origin\", `+${name}`], nothing, { at }),", "a git command is forced"],
    ["a push that takes a branch away", "a: (folder: string, { name }: { name: string }) => command(folder, [\"push\", \"origin\", `:refs/heads/${name}`], nothing),", "a git command is forced"],
    ["force with a value", "a: (folder: string, { at, name }: { at: string; name: string }) => command(folder, (place) => [\"-C\", place, \"push\", `--force=${name}`], nothing, { at }),", "a git command is forced"],
    ["a commit in the place of another", "a: (folder: string) => command(folder, [\"commit\", \"--amend\"], nothing),", "a git command is forced"],
    ["a branch moved from anywhere", "a: (folder: string, to: string) => command(folder, [\"update-ref\", \"refs/heads/main\", to], nothing),", "a branch is moved from wherever it stands"],
    ["words that come from elsewhere", "a: (folder: string, words: readonly string[]) => command(folder, words, nothing),", UNWRITTEN],
    ["a command that is a value", "a: (folder: string, name: string) => command(folder, [name, \"--show-toplevel\"], nothing),", UNWRITTEN],
    ["further words that come from elsewhere", "a: (folder: string, more: readonly string[]) => command(folder, [\"status\", ...more], nothing),", UNWRITTEN],
    ["further words in one branch of a choice", "a: (folder: string, { more, all }: { more: readonly string[]; all: boolean }) => command(folder, [\"status\", ...(all ? more : [])], nothing),", UNWRITTEN],
    ["no words", "a: (folder: string) => command(folder, [], nothing),", UNWRITTEN],
    ["a command in a list of another function's", "", OUTSIDE, "export function beside(folder: string): GitCommand { const COMMANDS = { a: command(folder, [\"status\"], nothing) }; return COMMANDS.a; }"],
    ["a command made by another function", "", OUTSIDE, "export function beside(): GitCommand { return { [LISTED]: true, words: () => [\"gc\"], at: null }; }"],
    ["a command beside the list", "", OUTSIDE, "export const beside = (folder: string) => command(folder, [\"status\"], nothing);"],
    ["a command made by hand", "", OUTSIDE, "export const beside: GitCommand = { [LISTED]: true, words: () => [\"gc\"], at: null };"],
    ["a second start", "", TWICE, "export const beside = (): string => start(\"git\", [\"gc\"]);"],
  ];
  for (const [name, text, why, more] of commands) {
    test(`${name} is found`, async () => {
      const found = await faults(plant({ "payload/ts/system/start.ts": START, [GIT]: git(text, more) }));
      expect(found.map((one) => one.startsWith(`${GIT}:`) && one.includes(`: ${why}: `))).toContain(true);
    }, 60_000);
  }

  test("a start of git in another file is found, by whatever name, and a start of another program is none", async () => {
    const path = "payload/ts/operations/a.ts";
    const text = "import * as all from \"../system/start.ts\";\nimport { start as begin } from \"../system/start.ts\";\nexport const a = (): string => all.start(\"git\", [\"gc\"]);\nexport const b = (): string => begin(\"git\", [\"gc\"]);\nexport const c = (): string => begin(\"ps\", []);\n";
    expect(await faults(plant({ "payload/ts/system/start.ts": START, [GIT]: git(""), [path]: text }))).toEqual([`${path}:3: ${TWICE}: all.start("git", ["gc"])`, `${path}:4: ${TWICE}: begin("git", ["gc"])`]);
  }, 60_000);

  test("a list of git's commands that cannot be read is no pass", async () => {
    const start = { "payload/ts/system/start.ts": START };
    expect(await faults(plant({ [GIT]: git("") }))).toEqual([`${GIT}: starts git by no function of system/start.ts, so no start of git is seen`]);
    expect(await faults(plant({ ...start, [GIT]: "import { start } from \"./start.ts\";\nexport const run = (words: readonly string[]): string => start(\"git\", words);\n" }))).toEqual([`${GIT}: has no command in a list this rule reads`]);
  }, 60_000);

  test("what reads, what git itself refuses to do over unkept work, and what goes at a proved path is let pass", async () => {
    const fine = `a: (folder: string, { at }: { at: string }) => command(folder, (place) => ["worktree", "remove", place], nothing, { at }),
  b: (folder: string, { at }: { at: string }) => command(folder, (place) => ["-C", place, "merge", "--abort"], nothing, { at: at }),
  f: (folder: string, { path }: { path: string }) => command(folder, ["-C", path, "status"], nothing),
  c: (folder: string, { files }: { files: readonly string[] }) => command(folder, ["--literal-pathspecs", "commit", "--no-edit", "--", ...files], nothing),
  d: (folder: string, { from, to }: { from: string; to: string }) => command(folder, ["update-ref", "refs/heads/main", to, from], nothing),
  e: (folder: string, { at, branch }: { at: string; branch: string | null }) => command(folder, (place) => ["worktree", "add", ...(branch === null ? ["--detach"] : ["-b", branch]), place], nothing, { at }),`;
    expect(await faults(plant({ "payload/ts/system/start.ts": START, [GIT]: git(fine) }))).toEqual([]);
  }, 60_000);
});
