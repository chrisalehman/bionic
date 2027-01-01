// What the text of a typed command asks of the machine: which of its commands are heavy, what each is known by, whether one goes on after
// the call has ended, and which files of tests it runs. Nothing is looked up: what the text does not say is handed in.
import { maskCommand } from "../../core/mask.ts";
import { trimmed } from "../../core/text/blanks.ts";
import { type DeclaredCommands, isRunner, isTestFile, kindsIn, weightOf } from "../shell-command/kinds.ts";
import type { CommandKind, CommandsRun, RunCommand } from "../shell-command/types.ts";
import { doer, prefixName } from "../shell-command/where.ts";
import type { HeavyCommand } from "./types.ts";

export interface TypedCommand {
  readonly run: CommandsRun;
  /** What the configuration of its project names. */
  readonly declared: DeclaredCommands;
  /** The call asks the harness to run it in the background. */
  readonly background: boolean;
  readonly timeLimitMs: number | null;
}

/** One heavy command, as what it is promised is worked out. It is known by the name of the one file of tests it runs, or else by the words it opens on. */
export interface AskedCommand extends Pick<HeavyCommand, "key" | "whole"> {
  readonly kind: CommandKind;
}

/** The letters of a key. The words behind them seldom tell two commands apart, and a longer key would tell two runs of one apart. */
const KEY_LENGTH = 60;
/** The words of a command with its program first. One that only the shell knows is a question mark. */
const wordsOf = ({ command: { program, arguments: words } }: RunCommand): readonly string[] =>
  (program === null ? [] : [program, ...words]).map((word) => (word.is === "given" ? word.value : "?"));
/** A secret is covered before the words are cut, for half of one is no longer known as one. */
const keyOf = (run: RunCommand): AskedCommand["key"] => maskCommand({ raw: maskCommand({ raw: wordsOf(run).join(" ") }).slice(0, KEY_LENGTH) });
const nameOf = (path: string): string => path.slice(path.lastIndexOf("/") + 1);

/** The script of a test run: the runner of the project's tests with what it is told, or one file of tests. Null where it is neither. */
type Script = { readonly is: "runner"; readonly namesFiles: boolean } | { readonly is: "file"; readonly name: string };
function scriptOf(run: RunCommand): Script | null {
  const words = wordsOf(run);
  const script = words.find((word) => isTestFile(word) || isRunner(`/${word}`));
  if (script === undefined) return null;
  return isTestFile(script) ? { is: "file", name: nameOf(script) } : { is: "runner", namesFiles: words.includes("--only") };
}

const isWhole = (run: RunCommand, { "test-command": tests }: DeclaredCommands): boolean => {
  const script = scriptOf(run);
  return (script?.is === "runner" && !script.namesFiles) || (tests !== null && wordsOf(run).join(" ") === trimmed(tests).split(/[ \t]+/).join(" "));
};

/** The heavy commands of a text. A script that may be a test is one of them, for a run nobody counted would take room that was promised. */
export const heavyCommandsIn = ({ run: text, declared }: TypedCommand): readonly AskedCommand[] =>
  kindsIn(text, declared).filter(({ kind }) => weightOf(kind) !== "light").map(({ command: run, kind }) => {
    const script = scriptOf(run);
    return { key: script?.is === "file" ? maskCommand({ raw: script.name }) : keyOf(run), kind, whole: kind === "test-run" && isWhole(run, declared) };
  });

/** The files of tests a text runs by themselves, by their names. */
export const testFilesIn = ({ run: text, declared }: TypedCommand): readonly string[] =>
  kindsIn(text, declared).flatMap(({ command }) => {
    const script = scriptOf(command);
    return script?.is === "file" ? [script.name] : [];
  });
/** Whether a text starts the project's own runner and names no file, so that it runs every test. */
export const hasFullRun = ({ run: text, declared }: TypedCommand): boolean =>
  kindsIn(text, declared).some(({ command }) => {
    const script = scriptOf(command);
    return script?.is === "runner" && !script.namesFiles;
  });

/** These start a program that goes on when the shell has ended, whether or not the shell waits for it. */
const LEAVE_BEHIND: ReadonlySet<string> = new Set(["nohup", "setsid"]);

/** Whether the shell waits for all it sent to the background before this place, in the same group and whatever else went wrong. */
function waitsAfter(sent: RunCommand, { commands }: CommandsRun): boolean {
  const { inside, to } = sent.command;
  return commands.some(({ command }, place) => {
    const before = commands[place - 1]?.command;
    return command.from >= to && command.inside === inside && doer(command).name === "wait" && command.arguments.length === 0
      && command.end !== "pipe" && command.end !== "background" && before?.end !== "and" && before?.end !== "or";
  });
}
/** Whether any of these commands goes on in the background, so that the call ends before it and its end is never told. */
export function isInTheBackground({ run: text, background }: TypedCommand): boolean {
  return background || text.commands.some((run) => {
    const around: string[] = [];
    for (let { inside } = run.command; inside !== null; { inside } = inside) around.push(inside.end);
    return run.command.prefixes.some((prefix) => LEAVE_BEHIND.has(prefixName(prefix))) || around.includes("background") || (run.command.end === "background" && !waitsAfter(run, text));
  });
}

/** What was typed of the programs that fetch much and are no command of the project: told of by these names. */
const FETCHES: readonly (readonly [name: string, program: string, words: readonly string[]])[] = [["git clone", "git", ["clone"]], ["docker run", "docker", ["run", "pull"]]];
export function fetchesIn({ run: { commands } }: TypedCommand): readonly string[] {
  const done = commands.map(({ command }) => doer(command)).map(({ name, words: [first] }) => ({ name, first: first?.is === "given" ? first.value : "" }));
  return FETCHES.flatMap(([name, program, words]) => (done.some((one) => one.name === program && words.includes(one.first)) ? [name] : []));
}
