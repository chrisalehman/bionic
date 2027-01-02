// What kind of command each one is: a start of the project's tests, an install, a build, or work that is heavy for the machine.
import type { Word } from "../../core/command-words.ts";
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import { pathsOf } from "../../core/text/paths.ts";
import type { ConfigurationValues } from "../../formats/documents/configuration.ts";
import { textOf } from "./options.ts";
import { type ShellWords, shellWords } from "./shell-words.ts";
import type { CommandKind, CommandsRun, RunCommand } from "./types.ts";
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

export const isTestFile = (path: string): boolean => /(?:^|\/)(?:[^/]*\.)?test\.sh$/i.test(path);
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

/** A script that is run by its path, from a folder it may run in: the one that is meant, where there is one. Where none is known, `run.sh` may be the runner. */
function ofScript(path: string, words: readonly string[], { where }: RunCommand): CommandKind | null {
  if (isTestFile(path)) return "test-run";
  const runner = pathsOf(where.meant === null ? where.folders : [where.meant], path)?.some(isRunner) ?? (isRunner(`/${path}`) || /^(?:\.\/)?run\.sh$/i.test(path));
  return runner && !runsNone(words) ? "test-run" : null;
}

/** Whether a script may be a test, as far as the end of its name is typed. */
function mayBeTest({ read: { text, places }, holds }: Word): boolean {
  const filled = Math.max(0, ...holds.map(({ to }) => to));
  const typed = text.slice([...places.slice(0, text.length), Infinity].findIndex((place) => place >= filled));
  return typed.includes("/") ? isTestFile(typed) || /\/run\.sh$/i.test(typed) : typed === "" || /\.sh$/i.test(typed);
}

/** What a shell is given to run, where that is a file. */
function ofShell({ script }: ShellWords, run: RunCommand): CommandKind | null {
  if (script === null) return null;
  const { file, words } = script;
  if (file.is === "given") return ofScript(file.value, words.map(textOf), run);
  // What a command prints in the place of a file has been read, and each command in that has a kind of its own.
  const isRead = run.command.runs !== null && file.word.holds.some(({ by }) => by === "<(");
  return !isRead && mayBeTest(file.word) ? "perhaps-test-run" : null;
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
  if (tests !== null && opensOn(tests)) return "test-run";
  const kind = ofProgram(run);
  return kind ?? (heavy?.some(opensOn) === true ? "check" : null);
}

function ofProgram(run: RunCommand): CommandKind | null {
  const { command } = run;
  const { name, words } = doer(command);
  const told = shellWords(name, words);
  if (told !== undefined) return ofShell(told, run);
  const path = textOf(command.program ?? undefined);
  const [first = "", second = ""] = words.map(textOf);
  const script = path.includes("/") ? ofScript(path, words.map(textOf), run) : null;
  if (script !== null) return script;
  const kind = inTable(name, first);
  if (kind !== undefined) return kind;
  if (!/^(?:npm|pnpm|yarn|bun)$/.test(name)) return null;
  if (first === "run" && name !== "bun" && second === "build") return "build";
  if (CHECKS.has(first === "run" ? second : name === "npm" ? "" : first)) return "check";
  // These two start a program of a package by its name alone.
  return name === "pnpm" || name === "yarn" ? (inTable(first, second) ?? null) : null;
}

/** Every command of a text that is of a kind, in the order they stand. */
export const kindsIn = (run: CommandsRun, declared: DeclaredCommands): readonly { readonly command: RunCommand; readonly kind: CommandKind }[] =>
  run.commands.flatMap((command) => {
    const kind = kindOf(command, declared);
    return kind === null ? [] : [{ command, kind }];
  });
