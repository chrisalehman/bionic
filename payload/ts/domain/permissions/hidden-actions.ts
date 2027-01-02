// What can hide an action in a command: a word only the shell knows, a program of another language, or a program that is handed another
// one's name. The words of such a text are looked through for the name of an action, since what it does cannot be told.
import { nameIn } from "../../core/text/paths.ts";
import { shellWord } from "../../core/text/shell-word.ts";
import { isMade, nameOf, readCommand } from "../shell-command/command-text.ts";
import { FEEDS, SHELLS, VERSION } from "../shell-command/programs.ts";
import { shellWords } from "../shell-command/shell-words.ts";
import type { Argument, ShellCommand } from "../shell-command/types.ts";
import { commandsRun, doer } from "../shell-command/where.ts";
import { OUTWARD_PROGRAMS } from "./host-changes.ts";

/** A command of the project's own that asks. Its question is null where the configuration states it wrong: then it cannot be asked. */
export interface ProjectAction {
  readonly command: string;
  readonly question: string | null;
  /** What it runs. The name is empty where it runs nothing. */
  readonly runs: { readonly name: string; readonly words: readonly string[] };
}

/**
 * What a part nobody can read may hide: an action whose name stands there, or whatever comes to a program as it runs. `named` is then
 * that program, and empty where no word of the text says which.
 */
export interface Hidden {
  readonly why: "names" | "is-fed" | "is-made";
  readonly named: string;
}
/** What a name that was found stands for. */
export const naming = (named: string | null): Hidden | null => (named === null ? null : { why: "names", named });

/** A word as it was given, and as it was typed where only the shell knows it. */
export const typed = (one: Argument): string => (one.is === "given" ? one.value : one.word.text);

/** The program that does the work of a command, without its version, and the words it is given. */
export function programOf(command: ShellCommand): { readonly name: string; readonly words: readonly string[] } {
  const { name, words } = doer(command);
  return { name: name.replace(VERSION, ""), words: words.map(typed) };
}

/** A command of the project's list, read once for every command that is held against it. */
export function projectAction(command: string, question: string | null): ProjectAction {
  const [first] = commandsRun(readCommand({ raw: command }), { folder: "/", variables: {} }).commands;
  return { command, question, runs: first === undefined ? { name: "", words: [] } : programOf(first.command) };
}
/** The project's own command that these words run: it has the same program, and they hold each of its words. */
export function projectsOwn(program: string, words: readonly string[], listed: readonly ProjectAction[]): ProjectAction | undefined {
  const held = new Set(words.flatMap((word) => word.split("=")));
  return listed.find(({ runs }) => runs.name !== "" && runs.name === program && runs.words.flatMap((word) => word.split("=")).every((word) => held.has(word)));
}

// ---- the name of an action in a text

const HOST = new RegExp(`(?:^|[^a-z0-9_.-]|-[a-z]*m)(${[...OUTWARD_PROGRAMS].join("|")})(?![a-z0-9_.-])`, "i");
const GIT = /(?<![a-z0-9_.-])git(?![a-z0-9_.-])/i;
/** A command of git's that the shell finishes may be any, such as `git pu{sh,}`. */
const isFinishedByTheShell = (text: string): boolean => text.split(/[;&|]/).some((part) => {
  const from = part.search(/git\s/i);
  return from >= 0 && /\s[a-z-]+[$`{*?]/i.test(part.slice(from));
});
const QUOTES = /[\\'"\n]/g;

/**
 * The name of an action that stands in a text, in any case and with its quotes taken out. `push` and `tag` are words of their own, and
 * count `beside-git` only where the text names git too. Null where none stands there.
 */
export function actionNamedIn(text: string, listed: readonly ProjectAction[], where: "beside-git" | "anywhere"): string | null {
  for (const words of [text, text.replace(QUOTES, "")]) {
    const small = words.toLowerCase();
    const row = listed.find(({ command }) => command.toLowerCase().split(" ").every((word) => small.includes(word.replace(/^.*[/=]/s, ""))));
    if (row !== undefined) return row.command;
    const host = HOST.exec(words)?.[1];
    if (host !== undefined) return host.toLowerCase();
    if (isFinishedByTheShell(words)) return "git";
    if (where === "beside-git" && !GIT.test(words)) continue;
    if (/push|send-pack/.test(small)) return "push";
    if (small.includes("tag")) return "tag";
  }
  return null;
}

// ---- the programs of another language

const opensWithPipe = (text: string): boolean => text.split(";").some((part) => /open/i.test(part) && part.includes("|", part.search(/open/i)));
/** A language: the programs that run it, and how a program in it starts a command. One that holds none of it starts none. */
interface Language {
  readonly programs: readonly string[];
  readonly starts: (text: string) => boolean;
  /** Its program is a word, so what comes by a pipe is what it works on. */
  readonly readsData?: true;
}
const LANGUAGES: readonly Language[] = [
  { programs: ["python", "pypy"], starts: (text) => /subprocess|os\.(?:system|popen|exec|spawn)|pty\.spawn|commands\./i.test(text) },
  { programs: ["node", "nodejs", "deno", "bun"], starts: (text) => /child_process|execSync|spawnSync|Deno\.(?:run|Command)|Bun\.(?:spawn|\$)/i.test(text) },
  { programs: ["perl"], starts: (text) => /\b(?:system|exec|qx)\b/i.test(text) || opensWithPipe(text) },
  { programs: ["ruby"], starts: (text) => /\b(?:system|exec|spawn)\b|`|%x|Open3|IO\.popen/i.test(text) },
  { programs: ["php"], starts: (text) => /\b(?:system|exec|passthru|shell_exec|popen|proc_open)\b|`/i.test(text) },
  { programs: ["osascript"], starts: (text) => /do shell script/i.test(text) },
  { programs: ["lua"], starts: (text) => /os\.execute|io\.popen/i.test(text) },
  { programs: ["rscript"], starts: (text) => /system|shell/i.test(text) },
  { programs: ["tclsh"], starts: (text) => /exec/i.test(text) || opensWithPipe(text) },
  // A bar in one of awk's texts is no pipe.
  { programs: ["awk", "gawk", "mawk", "nawk"], starts: (text) => /system\s*\(|\|&?\s*(?:getline|[;}]|$)/i.test(text.replace(/"[^"]*"/g, "")), readsData: true },
  { programs: ["sed"], starts: (text) => /(?:^|[\s;{}0-9$/])e(?:[\s;}]|$)|(?:^|[\s;{}0-9$])s\/[^/]*\/[^/]*\/[gpIiMmw0-9]*e/.test(text), readsData: true },
  { programs: ["vim", "nvim", "ex"], starts: (text) => /!|system\s*\(/i.test(text), readsData: true },
];
const languageOf = (name: string): Language | undefined => LANGUAGES.find(({ programs }) => programs.includes(name.replace(/[0-9].*$/s, "")));

/** The program of another language that a command starts, and every text that may be one. Null where it starts none. */
function foreign(command: ShellCommand, before: ShellCommand | undefined): { readonly language: Language; readonly texts: readonly string[]; readonly fed: boolean } | null {
  const { name, words } = doer(command);
  const language = languageOf(name);
  if (language === undefined) return null;
  const given = command.redirections.filter(({ does }) => does === "here-text").map(({ target }) => typed(target));
  const piped = before?.end === "pipe" && given.length === 0 && language.readsData !== true && words.every((one) => /^-(?![cem]$)/.test(typed(one)));
  const says = before === undefined ? null : doer(before);
  const known = says !== null && (says.name === "echo" || says.name === "printf") && says.words.every(({ is }) => is === "given");
  return { language, texts: [...words.map(typed), ...given, ...(piped && known ? [says.words.map(typed).join(" ")] : [])], fed: piped && !known && says?.name !== "cat" };
}

/** Whether a command is a program of another language that starts a command whose text names an action, or one whose text nobody knows. */
export function hiddenInForeign(command: ShellCommand, before: ShellCommand | undefined, listed: readonly ProjectAction[]): Hidden | null {
  const one = foreign(command, before);
  if (one === null) return null;
  if (one.fed) return { why: "is-fed", named: doer(command).name };
  for (const text of one.texts) {
    const hidden = one.language.starts(text) ? naming(actionNamedIn(text, listed, "beside-git")) : null;
    if (hidden !== null) return hidden;
  }
  return null;
}

// ---- a program handed what another command makes

/** With these a language is given a text in the place of a script. */
const TAKES_A_TEXT = /^-(?:[cEerp]|-eval|-print|[^-].*[ce])$/;
/** What a shell or the program of a language runs by its words: a script, or the text in its place. */
function scriptOf(command: ShellCommand): Argument | undefined {
  const { name, words } = doer(command);
  if (name === "source" || name === ".") return words[0];
  const language = languageOf(name);
  if (language === undefined) return shellWords(name, words)?.script?.file;
  if (language.readsData === true) return undefined;
  const at = words.findIndex((one) => TAKES_A_TEXT.test(typed(one)) || !/^-(?!m$)./.test(typed(one)));
  const first = words[at];
  return first !== undefined && TAKES_A_TEXT.test(typed(first)) ? words[at + 1] : first;
}
/** Whether a command runs what another one makes, and nobody has read: neither the lines nor the name of it is in the text. */
export function runsWhatIsMade(command: ShellCommand): boolean {
  const script = scriptOf(command);
  if (script !== undefined && typed(script) !== "-") return isMade(script);
  // A language that is given no script runs what it reads, as a shell does, whose input is read with the command.
  const language = languageOf(doer(command).name);
  return language !== undefined && language.readsData !== true && command.redirections.some(({ does, target }) => (does === "read" || does === "here-text") && isMade(target));
}

// ---- a program handed the name of another

/** What these are told is what they work on, and never starts a command. */
const DATA: ReadonlySet<string> = new Set([
  ...["grep", "egrep", "fgrep", "rg"],
  ...["printf", "echo", "cat", "head", "tail", "wc", "diff"],
  ...["test", "[", "[[", "for"],
  ...["which", "whereis", "type"],
  ...["gh"],
]);
const WORKS_ON_FILES = /^(?:ls|stat|chmod|cp|mv|rm|touch)$/;
const DATA_OF_GIT: ReadonlySet<string> = new Set(["commit", "log", "show", "diff", "grep", "blame", "add", "status"]);
/** What a package manager installs is the name of a package. */
const INSTALLS: ReadonlySet<string> = new Set([
  ...["npm i", "npm install", "pnpm add", "yarn add"],
  ...["pip install", "pip3 install"],
  ...["gem install"],
  ...["apt install", "apt-get install", "brew install"],
]);

const startsSomething = (name: string): boolean => name === "git" || OUTWARD_PROGRAMS.has(name) || SHELLS.has(name) || FEEDS.has(name) || languageOf(name) !== undefined;

/** A text that a command may run though nothing says so: the words from another program's name on, or one word that is a command of its own. */
export type Handed = { readonly is: "tail" | "word"; readonly text: string };

/** A text with each program by its name alone: it is the same one in whatever folder, and that may be what only the shell knows. */
const withoutFolders = (text: string): string => text.replace(/(?:\$\([^()]*\)|`[^`]*`|[^\s;&|=])+/g, (path) => (startsSomething(nameIn(path).replace(VERSION, "")) ? nameIn(path) : path));
/** What a command that no list knows is handed, in the order it stands there. A shell's own texts are read with the command and stand in none of these. */
export function handedOn(command: ShellCommand, gitCommand: string | null, listed: readonly ProjectAction[]): readonly Handed[] {
  const { name, words } = doer(command);
  const programs = new Set(listed.map(({ runs }) => runs.name));
  if (command.runs !== null || DATA.has(name) || WORKS_ON_FILES.test(name) || languageOf(name) !== undefined || (gitCommand !== null && DATA_OF_GIT.has(gitCommand)) || INSTALLS.has(`${name} ${words[0] === undefined ? "" : typed(words[0])}`)) return [];
  const handed: Handed[] = [];
  for (const [at, one] of words.entries()) {
    const word = typed(one);
    const program = (one.is === "given" ? nameOf(one) : nameIn(word)).replace(VERSION, "");
    if (startsSomething(program) || (programs.has(program) && projectsOwn(program, words.slice(at + 1).map(typed), listed) !== undefined)) return [...handed, { is: "tail", text: [program, ...words.slice(at + 1).map((each) => (each.is === "given" ? shellWord(each.value) : each.word.text))].join(" ") }];
    const whole = withoutFolders(one.word.read.text);
    if (/[\s;&|]/.test(whole)) for (const text of [whole, whole.replace(/^[^=]*=/, ""), whole.replace(/^-./, "")]) handed.push({ is: "word", text });
  }
  return handed;
}
