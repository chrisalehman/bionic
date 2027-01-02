// What the text of a typed command asks of the machine: which of its commands are heavy, what each is known by, whether one goes on after
// the call has ended, and which files of tests it runs. Nothing is looked up: what the text does not say is handed in.
import { maskCommand } from "../../core/mask.ts";
import { folderOf, isRooted, nameIn } from "../../core/text/paths.ts";
import { gitCommandsIn } from "../shell-command/git-commands.ts";
import { type DeclaredCommands, kindsIn, RUNNER, type TestScript, weightOf } from "../shell-command/kinds.ts";
import { textOf } from "../shell-command/options.ts";
import type { CommandKind, CommandsRun, RunCommand } from "../shell-command/types.ts";
import { compoundsAround, doer, prefixName } from "../shell-command/where.ts";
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
export const isWhole = (script: TestScript | null): boolean => script?.is === "runner" && !script.namesFiles;

/** The heavy commands of a text. A script that may be a test is one of them, for a run nobody counted would take room that was promised. */
export const heavyCommandsIn = ({ run: text, declared }: TypedCommand): readonly AskedCommand[] =>
  kindsIn(text, declared).filter(({ kind }) => weightOf(kind) !== "light").map(({ command, kind, script }) =>
    ({ key: script?.is === "file" && script.name !== null ? maskCommand({ raw: script.name }) : keyOf(command), kind, whole: isWhole(script) }));

/**
 * Whether a script that runs tests is one of the project: one of its folder of tests, by its whole path or by the one from the project's
 * folder, which is taken to be where the command stands. One given by its name alone is, and one in a folder that only the shell knows.
 */
function isOfProject({ path }: TestScript, project: string): boolean {
  const typed = path.replace(/^\.\//, "").toLowerCase();
  if (/[$`]/.test(typed) || !typed.includes("/")) return true;
  const own = `${folderOf(RUNNER)}/${nameIn(typed)}`;
  return typed === (isRooted(typed) ? `${project.toLowerCase()}/${own}` : own);
}
/** The scripts of the project by which a text runs tests. */
export const testScriptsIn = ({ run: text, declared }: TypedCommand, project: string): readonly TestScript[] =>
  kindsIn(text, declared).flatMap(({ script }) => (script !== null && isOfProject(script, project) ? [script] : []));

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
/** What sends a command to the background: its own text, by `&` or by a program that leaves another behind, or the setting of the tool it is typed in. */
export type SentBy = "its-text" | "the-tool";
/** What sends any of these commands there, so that the call ends before it and its end is never told. Null where nothing does. */
export function sentToTheBackgroundBy({ run: text, background }: TypedCommand): SentBy | null {
  const byItsText = text.commands.some((run) =>
    run.command.prefixes.some((prefix) => LEAVE_BEHIND.has(prefixName(prefix))) || compoundsAround(run.command).some(({ end }) => end === "background") || (run.command.end === "background" && !waitsAfter(run, text)));
  return byItsText ? "its-text" : background ? "the-tool" : null;
}
export const isInTheBackground = (typed: TypedCommand): boolean => sentToTheBackgroundBy(typed) !== null;

/** What was typed of the programs that fetch much and are no command of the project: told of by these names. */
export function fetchesIn({ run }: TypedCommand): readonly string[] {
  const clones = gitCommandsIn(run).some(({ name }) => name === "clone");
  const pulls = run.commands.map(({ command }) => doer(command)).some(({ name, words: [first] }) => name === "docker" && /^(?:run|pull)$/.test(textOf(first)));
  return [...(clones ? ["git clone"] : []), ...(pulls ? ["docker run"] : [])];
}
