// What the text of a typed command asks of the machine: which of its commands are heavy, what each is known by, whether one goes on after
// the call has ended, and which files of tests it runs. Nothing is looked up: what the text does not say is handed in.
import { maskCommand } from "../../core/mask.ts";
import { gitCommandsIn } from "../shell-command/git-commands.ts";
import { type DeclaredCommands, kindsIn, type TestScript, weightOf } from "../shell-command/kinds.ts";
import { textOf } from "../shell-command/options.ts";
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

/** Whether tests are run by the project's own runner with no file named, so that it runs them all. */
const isWhole = (script: TestScript | null): boolean => script?.is === "runner" && !script.namesFiles;

/** The heavy commands of a text. A script that may be a test is one of them, for a run nobody counted would take room that was promised. */
export const heavyCommandsIn = ({ run: text, declared }: TypedCommand): readonly AskedCommand[] =>
  kindsIn(text, declared).filter(({ kind }) => weightOf(kind) !== "light").map(({ command, kind, script }) =>
    ({ key: script?.is === "file" ? maskCommand({ raw: script.name }) : keyOf(command), kind, whole: isWhole(script) }));

/** The files of tests a text runs by themselves, by their names. */
export const testFilesIn = ({ run: text, declared }: TypedCommand): readonly string[] =>
  kindsIn(text, declared).flatMap(({ script }) => (script?.is === "file" ? [script.name] : []));
/** Whether a text starts the project's own runner and names no file, so that it runs every test. */
export const hasFullRun = ({ run: text, declared }: TypedCommand): boolean =>
  kindsIn(text, declared).some(({ script }) => isWhole(script));

/** These start a program that goes on when the shell has ended, whether or not the shell waits for it. */
const LEAVE_BEHIND: ReadonlySet<string> = new Set(["nohup", "setsid"]);

/** Whether the shell waits for all it sent to the background before this place, in the same group and whatever else went wrong. */
function waitsAfter(sent: RunCommand, { commands }: CommandsRun): boolean {
  const { inside, to } = sent.command;
  return commands.some(({ command }, place) => {
    const before = commands[place - 1]?.command;
    return command.from >= to && command.inside === inside && doer(command).name === "wait" && command.arguments.length === 0
      && command.end !== "pipe" && before?.end !== "and" && before?.end !== "or";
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
export function fetchesIn({ run }: TypedCommand): readonly string[] {
  const clones = gitCommandsIn(run).some(({ name }) => name === "clone");
  const pulls = run.commands.map(({ command }) => doer(command)).some(({ name, words: [first] }) => name === "docker" && /^(?:run|pull)$/.test(textOf(first)));
  return [...(clones ? ["git clone"] : []), ...(pulls ? ["docker run"] : [])];
}
