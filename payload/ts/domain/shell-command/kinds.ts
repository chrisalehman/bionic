// What kind of command each one is: a start of the project's tests, an install, a build, or work that is heavy for the machine.
import type { Word } from "../../core/command-words.ts";
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import { nameIn, pathsOf } from "../../core/text/paths.ts";
import type { ConfigurationValues } from "../../formats/documents/configuration.ts";
import { textOf } from "./options.ts";
import { shellWords } from "./shell-words.ts";
import type { Argument, CommandKind, CommandsRun, RunCommand, ShellCommand } from "./types.ts";
import { doer, setBy } from "./where.ts";

/** The commands the project names in its configuration. */
export type DeclaredCommands = Pick<ConfigurationValues, "test-command" | "heavy-commands">;

/** What a command of each kind asks of the machine: heavy work waits until there is room. */
const WEIGHT = { "test-run": "heavy", "perhaps-test-run": "perhaps-heavy", browser: "heavy", compile: "heavy", check: "heavy", install: "light", build: "light" } as const satisfies Readonly<Record<CommandKind, string>>;
export const weightOf = (kind: CommandKind): "heavy" | "perhaps-heavy" | "light" => WEIGHT[kind];

/** Each program with the first word that makes it a command of this kind. `*` is any but a question for its version or its help, and the first line that fits counts. */
const KINDS: readonly (readonly [kind: CommandKind | null, program: string, word: string])[] = [
  ["browser", "playwright", "test"], ["browser", "cypress", "run"], ["browser", "lighthouse", "*"],
  ["compile", "next", "dev"], ["compile", "next", "build"], ["compile", "next", "start"],
  ["check", "tsc", "*"], ["check", "vue-tsc", "*"], ["check", "eslint", "*"], ["check", "mypy", "*"], ["check", "pyright", "*"],
  ["check", "next", "lint"], ["check", "cargo", "check"], ["check", "cargo", "clippy"],
  ["test-run", "vitest", ""], ["test-run", "pytest", ""], ["test-run", "jest", ""],
  ["test-run", "npm pnpm yarn", "test"], ["test-run", "go cargo make", "test"], ["test-run", "make", "check"],
  ["install", "npm pnpm yarn", "install"], ["install", "npm pnpm yarn", "add"], ["install", "npm pnpm yarn", "ci"],
  ["install", "pip pip3 brew", "install"], ["install", "uv", "sync"], ["install", "uv", "pip"],
  ["build", "go cargo docker", "build"], [null, "make", "clean"], ["build", "make", ""],
];
/** The scripts of a package that are a check by their names. */
const CHECKS: ReadonlySet<string> = new Set(["typecheck", "type-check", "lint"]);

const inTable = (program: string, word: string): CommandKind | null | undefined =>
  KINDS.find(([, programs, first]) => programs.split(" ").includes(program) && (first === "" || first === word || (first === "*" && !/^(?:-h|--version|--help)$/.test(word))))?.[0];

const isTestFile = (path: string): boolean => /(?:^|\/)(?:[^/]*\.)?test\.sh$/i.test(path);
/** The runner of a project's test files, by its path in the project. A project that names no command for its tests may have this one. */
export const RUNNER = "tests/run.sh";
/** What the runner is told before the files it is to run, and no others. */
export const THESE_ALONE = "--only";
const isRunner = (path: string): boolean => path.toLowerCase().endsWith(`/${RUNNER}`);
/** With one of these it runs no test, and so it does where it is told to run some and none is named. */
const runsNone = (words: readonly string[]): boolean => {
  const only = words.indexOf(THESE_ALONE);
  return words.some((word) => /^(?:--dry-run|-h|--help|--list)$/.test(word)) || (only !== -1 && (words[only + 1] ?? "-").startsWith("-"));
};

/** What is run as a script is one of these where it runs tests: the project's runner, or a file of tests. */
export type TestScript = {
  /** As it was typed, less its quotes: a pattern or a variable stands in it as such. */
  readonly path: string;
} & ({ readonly is: "runner"; /** It is told its files, and else it runs them all. */ readonly namesFiles: boolean } | {
  readonly is: "file";
  /** The file's own name. Null where only the shell knows it. */
  readonly name: string | null;
});

/** What the text gives a name, and where it first does so. */
interface Given {
  readonly from: number;
  readonly values: Argument[];
  /** False where something gives it a value the text does not say. */
  isSaid: boolean;
}
function givenIn({ commands }: CommandsRun): ReadonlyMap<string, Given> {
  const given = new Map<string, Given>();
  for (const { command } of commands) {
    const { name: program, words: [variable, , ...listed] } = doer(command);
    for (const name of setBy(command)) {
      if (name === undefined) continue;
      const values = program === "for" && textOf(variable) === name ? listed : command.assignments.flatMap((one) => (one.name === name ? [one.value] : []));
      const one = given.get(name) ?? { from: command.from, values: [], isSaid: true };
      for (const value of values) one.values.push(value);
      one.isSaid &&= values.length > 0;
      given.set(name, one);
    }
  }
  return given;
}

/** What a word ends on, behind all that the shell fills in. */
function endOf({ read: { text, places }, holds }: Word): string {
  const filled = Math.max(0, ...holds.map(({ to }) => to));
  return text.slice([...places.slice(0, text.length), Infinity].findIndex((place) => place >= filled));
}
/** Whether a path has the name of a file of tests, or of the runner. */
const namesTest = (path: string): boolean => isTestFile(path) || /(?:^|\/)run\.sh$/i.test(path);
/** Whether a word that only the shell knows may name a test: as far as its end is typed. */
function mayNameTest(word: Word): boolean {
  const end = endOf(word);
  return end.includes("/") ? namesTest(end) : end === "" || /\.sh$/i.test(end);
}
/** Whether a value the text gives may name a test. The file `mktemp` makes is a new one, and has no such name. */
const mayBeTest = (value: Argument): boolean =>
  value.is === "given" ? namesTest(value.value) : !/^(?:\$\(mktemp\b[^()`;&|]*\)|`mktemp\b[^()`;&|]*`)$/.test(value.word.read.text) && mayNameTest(value.word);

/** The name of the variable that is all of a path, or all of it behind the last folder. */
const VARIABLE = /(?:^|\/)\$(?:([A-Za-z_]\w*)|\{([A-Za-z_]\w*)\})$/;
/**
 * The script by which a command runs tests, by its path from the folder that is meant, or from any it may run in. Where no folder is known,
 * `run.sh` may be the runner. What only the shell knows is taken for a file of tests where its name ends like one, and where a shell is
 * given a variable of which the text does not say that it names none; of any other such name it is not said. Null for what is neither the
 * runner nor a file of tests, whatever the project names for its tests, and where it runs none.
 */
function testScriptOf({ command, where }: RunCommand, given: ReadonlyMap<string, Given>): TestScript | "perhaps" | null {
  const { name, words } = doer(command);
  const told = shellWords(name, words);
  // What a shell is given, or a program that is typed as a path.
  const started = told === undefined ? (command.program === null ? null : { file: command.program, words }) : told.script;
  if (started === null) return null;
  const { file } = started;
  const path = file.is === "given" ? file.value : file.word.read.text;
  if (told === undefined && !path.includes("/")) return null;
  if (isTestFile(path)) return { is: "file", path, name: file.is === "given" ? nameIn(path) : null };
  const behind = started.words.map(textOf);
  if (pathsOf(where.meant === null ? where.folders : [where.meant], path)?.some(isRunner) ?? (isRunner(`/${path}`) || /^(?:\.\/)?run\.sh$/i.test(path))) return runsNone(behind) ? null : { is: "runner", path, namesFiles: behind.includes(THESE_ALONE) };
  // What a command prints in the place of a file has been read, and each command in that has a kind of its own.
  if (told === undefined || file.is === "given" || (command.runs !== null && file.word.holds.some(({ by }) => by === "<("))) return null;
  const [, bare, braced] = VARIABLE.exec(path) ?? [];
  const variable = bare ?? braced;
  if (variable === undefined) return mayNameTest(file.word) ? "perhaps" : null;
  const known = given.get(variable);
  return known?.isSaid === true && known.from < command.from && !known.values.some(mayBeTest) ? null : { is: "file", path, name: null };
}

/** A word as it was typed where the shell fills in none of it: the program may stand in the word of an option, as in `-mpytest`. */
const asTyped = (one: Argument): string => (one.word.holds.length === 0 ? one.word.read.text : textOf(one));
/** The kind of one command of a text. Null for one that only reads, writes or does what nobody here knows. */
function kindOf({ command }: RunCommand, script: ReturnType<typeof testScriptOf>, { "test-command": tests, "heavy-commands": heavy }: DeclaredCommands): CommandKind | null {
  if (command.program === null) return null;
  const typed = [command.program, ...command.arguments].map(asTyped);
  // A program that starts another may be a part of what the project names.
  const ways = [typed, ...command.prefixes.map((_, at) => [...command.prefixes.slice(at).flatMap(({ program, arguments: own }) => [program.value, ...own.map(asTyped)]), ...typed])];
  const opensOn = (named: string): boolean => {
    const words = trimmed(named).split(/[ \t]+/);
    return !isBlank(named) && ways.some((way) => words.every((word, at) => way[at] === word));
  };
  if ((tests !== null && opensOn(tests)) || (script !== null && script !== "perhaps")) return "test-run";
  const kind = script === "perhaps" ? "perhaps-test-run" : ofProgram(command);
  return kind ?? (heavy?.some(opensOn) === true ? "check" : null);
}

function ofProgram(command: ShellCommand): CommandKind | null {
  const { name, words } = doer(command);
  const [first = "", second = ""] = words.map(textOf);
  const kind = inTable(name, first);
  if (kind !== undefined) return kind;
  if (!/^(?:npm|pnpm|yarn|bun)$/.test(name)) return null;
  if (first === "run" && name !== "bun" && second === "build") return "build";
  if (CHECKS.has(first === "run" ? second : name === "npm" ? "" : first)) return "check";
  // These two start a program of a package by its name alone.
  return name === "pnpm" || name === "yarn" ? (inTable(first, second) ?? null) : null;
}

/** Every command of a text that is of a kind, in the order they stand, each with the script it runs tests by. */
export function kindsIn(run: CommandsRun, declared: DeclaredCommands): readonly { readonly command: RunCommand; readonly kind: CommandKind; readonly script: TestScript | null }[] {
  const given = givenIn(run);
  return run.commands.flatMap((command) => {
    const script = testScriptOf(command, given);
    const kind = kindOf(command, script, declared);
    return kind === null ? [] : [{ command, kind, script: script === "perhaps" ? null : script }];
  });
}
