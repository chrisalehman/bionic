// What kind of command each one is: a start of the project's tests, an install, a build, or work that is heavy for the machine.
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import { nameIn, pathsOf } from "../../core/text/paths.ts";
import type { ConfigurationValues } from "../../formats/documents/configuration.ts";
import { textOf } from "./options.ts";
import { type ShellWords, shellWords } from "./shell-words.ts";
import type { Argument, CommandKind, CommandsRun, RunCommand } from "./types.ts";
import { doer } from "./where.ts";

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

/** The file a command runs as a script, with the words behind it: what a shell is given, or a program that is typed as a path. */
function startedBy({ command }: RunCommand): ShellWords["script"] {
  const { name, words } = doer(command);
  const told = shellWords(name, words);
  if (told !== undefined) return told.script;
  return command.program !== null && textOf(command.program).includes("/") ? { file: command.program, words } : null;
}

/** The script by which a command runs tests: the project's runner, which is told its files or runs them all, or one file of tests by its name. */
export type TestScript = { readonly is: "runner"; readonly namesFiles: boolean } | { readonly is: "file"; readonly name: string };
/**
 * The script by which a command runs tests, by its path from the folder that is meant, or from any it may run in. Where no folder is known,
 * `run.sh` may be the runner. Null where it is neither the runner nor a file of tests, whatever the project names for its tests, and where
 * it runs none.
 */
function testScriptOf(run: RunCommand): TestScript | null {
  const started = startedBy(run);
  if (started?.file.is !== "given") return null;
  const { where } = run;
  const path = started.file.value;
  const words = started.words.map(textOf);
  if (isTestFile(path)) return { is: "file", name: nameIn(path) };
  const runner = pathsOf(where.meant === null ? where.folders : [where.meant], path)?.some(isRunner) ?? (isRunner(`/${path}`) || /^(?:\.\/)?run\.sh$/i.test(path));
  return runner && !runsNone(words) ? { is: "runner", namesFiles: words.includes(THESE_ALONE) } : null;
}

/** Whether what a shell is given to run may be a test, where only the shell knows its name: as far as the end of that is typed. */
function mayBeTest(file: Argument, { command }: RunCommand): boolean {
  const { read: { text, places }, holds } = file.word;
  // What a command prints in the place of a file has been read, and each command in that has a kind of its own.
  if (file.is === "given" || (command.runs !== null && holds.some(({ by }) => by === "<("))) return false;
  const filled = Math.max(0, ...holds.map(({ to }) => to));
  const typed = text.slice([...places.slice(0, text.length), Infinity].findIndex((place) => place >= filled));
  return typed.includes("/") ? isTestFile(typed) || /\/run\.sh$/i.test(typed) : typed === "" || /\.sh$/i.test(typed);
}

/** The kind of one command of a text. Null for one that only reads, writes or does what nobody here knows. */
export function kindOf(run: RunCommand, { "test-command": tests, "heavy-commands": heavy }: DeclaredCommands): CommandKind | null {
  const { command } = run;
  if (command.program === null) return null;
  const typed = [command.program, ...command.arguments].map(textOf);
  // A program that starts another may be a part of what the project names.
  const ways = [typed, ...command.prefixes.map((_, at) => [...command.prefixes.slice(at).flatMap(({ program, arguments: own }) => [program.value, ...own.map(textOf)]), ...typed])];
  const opensOn = (named: string): boolean => {
    const words = trimmed(named).split(/[ \t]+/);
    return !isBlank(named) && ways.some((way) => words.every((word, at) => way[at] === word));
  };
  if ((tests !== null && opensOn(tests)) || testScriptOf(run) !== null) return "test-run";
  const kind = ofProgram(run);
  return kind ?? (heavy?.some(opensOn) === true ? "check" : null);
}

function ofProgram(run: RunCommand): CommandKind | null {
  const { command } = run;
  const { name, words } = doer(command);
  const told = shellWords(name, words);
  if (told !== undefined) return told.script !== null && mayBeTest(told.script.file, run) ? "perhaps-test-run" : null;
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
export const kindsIn = (run: CommandsRun, declared: DeclaredCommands): readonly { readonly command: RunCommand; readonly kind: CommandKind; readonly script: TestScript | null }[] =>
  run.commands.flatMap((command) => {
    const kind = kindOf(command, declared);
    return kind === null ? [] : [{ command, kind, script: testScriptOf(command) }];
  });
