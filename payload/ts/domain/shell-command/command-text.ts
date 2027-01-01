// The one reader of a command's text. The scanner of core/ says where each word stands; here each command gets its program, and the
// commands a program is handed as text are read too. It always answers, and what it cannot read stands in the answer as a value of
// its own. It refuses nothing: how much doubt a command may hold is for each guardrail to say.
import type { RawText } from "../../core/calls.ts";
import { ASSIGNS, type Command, commandsOf, type Compound, type Held, type Place, type Read, readOf, type Redirected, type Scan, type Word } from "../../core/command-words.ts";
import { AS_TYPED, FEEDS, type Front, FRONTS, SHELLS, SSH_TAKES } from "./programs.ts";
import type { Argument, Assignment, GivenWord, ParsedCommand, PrefixCommand, Redirection, ShellCommand, Unread } from "./types.ts";

/** A text handed to a shell inside a text handed to a shell is read, and no third one. */
const DEEPEST = 2;

const isGiven = (one: Argument | undefined): one is GivenWord => one?.is === "given";
const unread = ({ from, to }: Place, why: Unread["why"]): Unread => ({ is: "unread", from, to, why });

const argument = (word: Word): Argument => {
  const { from, to } = word;
  if (!word.closed) return { ...unread(word, "never-closed"), word };
  return word.holds.length > 0 ? { ...unread(word, "known-only-when-run"), word } : { is: "given", from, to, value: word.read.text, word };
};

/** The name a program is known by: without its folder, and in small letters, since a file system may not tell capitals apart. */
export function programName(typed: string): string {
  const name = typed.slice(typed.lastIndexOf("/") + 1).replace(/^=/, "");
  return AS_TYPED.has(name.toLowerCase()) ? name : name.replace(/[A-Z]+/g, (capitals) => capitals.toLowerCase());
}
const nameOf = (one: Argument | undefined): string => (isGiven(one) ? programName(one.value) : "");

/** Texts as one, with a mark between each two. */
const joined = (texts: readonly Read[], mark: string): Read => ({
  text: texts.map(({ text }) => text).join(mark),
  places: texts.flatMap(({ places }, at) => (at === 0 ? places : [texts[at - 1]?.places.at(-1) ?? places[0] ?? 0, ...places])),
});

// ---- what stands in front of a program

const lists = (options: string, one: string): boolean => ` ${options} `.includes(` ${one} `);

/** How many words an option is: one, or two with its value. Undefined where nobody knows it. */
function wordsOf(option: string, { takes, alone }: Pick<Front, "takes" | "alone">): 1 | 2 | undefined {
  if (lists(takes, option)) return 2;
  if (lists(alone, option) || /^-{1,2}\d+$/.test(option)) return 1;
  if (option.startsWith("--")) return option.includes("=") && lists(`${takes} ${alone}`, option.slice(0, option.indexOf("="))) ? 1 : undefined;
  // Several in one word: the first that takes a value takes the rest of the word, or else the next one.
  for (let at = 1; at < option.length; at++) {
    const one = `-${option[at]}`;
    if (lists(takes, one)) return at + 1 === option.length ? 2 : 1;
    // What stands after one of these is its own value, as in `xargs -i{}`.
    if (!lists(alone, one)) return undefined;
  }
  return 1;
}

interface Started {
  readonly prefix: PrefixCommand;
  /** Where the program it starts stands, or the option that hands it a text in that one's place. */
  readonly next: number;
  readonly text: RegExp | undefined;
  readonly doubts: readonly Unread[];
}

/** A program that starts another one, and where that one stands. Undefined where it is none, or nothing follows that it would start. */
function started(words: readonly Argument[], from: number): Started | undefined {
  const [program, second, third] = words.slice(from, from + 3);
  if (!isGiven(program)) return undefined;
  const typed = nameOf(program).replace(/@.*/, "").replace(/^(?:python|pypy)[\d.]*$/, "python").replace(/^bundler$/, "bundle");
  const tool = typed === "uv" && isGiven(second) && second.value === "tool" && isGiven(third) && third.value === "run";
  const front = FRONTS.get(tool ? "uvx" : typed);
  if (front === undefined) return undefined;
  const doubts: Unread[] = [];
  let [at, verbs] = [from + (tool ? 3 : 1), front.verbs];
  const isText = (one: Argument | undefined): boolean => isGiven(one) && front.text?.test(one.value) === true;
  for (let one = words[at]; isGiven(one) && !isText(one); one = words[at]) {
    if (one.value === "--") {
      at += 1;
      break;
    }
    if (verbs !== undefined && lists(verbs, one.value)) {
      verbs = undefined;
      at += 1;
    } else if (one.value.startsWith("-")) {
      const length = wordsOf(one.value, front);
      if (length === undefined) doubts.push(unread(one, "not-understood"));
      at += length ?? 1;
    } else break;
  }
  const next = words[at];
  if (front.first === "lock" || (front.first === "duration" && isGiven(next) && /^\d/.test(next.value))) at += 1;
  if (verbs !== undefined || at >= words.length) return undefined;
  return { prefix: { program, arguments: words.slice(from + 1, at) }, next: at, text: isText(words[at]) ? front.text : undefined, doubts };
}

/** The words xargs was told to put what it reads in the place of. Undefined where it puts it after them all. */
function replaced({ arguments: own }: PrefixCommand): string | undefined {
  for (const [at, one] of own.entries()) {
    const [, attached] = (isGiven(one) ? /^(?:-[Ii]|--replace=)(.*)$/.exec(one.value) : null) ?? [];
    const next = own[at + 1];
    if (attached !== undefined) return attached !== "" ? attached : isGiven(next) && isGiven(one) && one.value === "-I" ? next.value : "{}";
  }
  return undefined;
}

// ---- what a program is handed as text

/**
 * A text a program runs as commands. Nothing of it may be known, or a part, which may then hold any command. Where neither a text nor
 * a doubt is here, they are the lines of a file the command names, and no part of the command.
 */
interface Handed {
  readonly text: Read | null;
  /** Where there is doubt: the place of what the shell fills in. */
  readonly doubt: Place | null;
}

const FROM_A_FILE: Handed = { text: null, doubt: null };
const unknown = (doubt: Place): Handed => ({ text: null, doubt });
/** With the doubt at this place, where nothing of the text is known. */
const seenFrom = (place: Place, one: Handed): Handed => (one.text === null && one.doubt !== null ? unknown(place) : one);
const inDoubt = (words: readonly Argument[]): Place | null => words.find((one) => !isGiven(one)) ?? null;

const fromWord = (one: Argument): Handed => {
  // A word that is all one `$( )` is what that command prints.
  const [held] = one.word.holds;
  if (held?.by === "$(" && held.commands !== null && held.to - held.from === one.word.read.text.length) return seenFrom(one, printed(held.commands));
  return { text: one.word.read, doubt: isGiven(one) ? null : one };
};
const fromWords = (words: readonly Argument[]): Handed => ({ text: joined(words.map(({ word }) => word.read), " "), doubt: inDoubt(words) });

/** What the one command in a `$( )` or a `<( )` prints. */
function printed({ commands }: Scan): Handed {
  const [only, ...others] = commands;
  return only?.is === "command" && others.length === 0 ? printedBy(only, undefined) : unknown({ from: 0, to: 0 });
}

/** A script of `sed` that prints lines by their number or a pattern, and changes none. */
const PRINTS_LINES = /^(?:(?:\d+|\$|\/[^/]*\/)(?:,(?:\d+|\$|\/[^/]*\/))?p[\s;]*)+$/;

/** What a command prints, where its words say it. */
function printedBy(command: Command, fed: Handed | undefined): Handed {
  const [program, ...rest] = command.words.map(argument);
  const texts = rest.map(({ word }) => word.read.text);
  switch (nameOf(program)) {
    case "echo": {
      const first = texts.findIndex((text) => !/^-[neE]+$/.test(text));
      const said = first === -1 ? [] : rest.slice(first);
      // One shell writes `\n` as a new line and another as it stands.
      return { text: fromWords(said).text, doubt: inDoubt(said) ?? said.find(({ word }) => word.read.text.includes("\\")) ?? null };
    }
    case "printf": {
      const [format, ...filling] = texts[0] === "--" ? rest.slice(1) : rest;
      if (format === undefined) return unknown(command);
      const text = formatted(format.word.read, filling.map(({ word }) => word.read));
      return { text: text ?? joined(rest.map(({ word }) => word.read), "\n"), doubt: inDoubt(rest) ?? (text === null ? format : null) };
    }
    case "cat":
      if (texts.every((text) => text === "-")) return input(command, fed);
      return texts.includes("-") || inDoubt(rest) !== null ? unknown(command) : FROM_A_FILE;
    case "sed":
      return texts[0] === "-n" && PRINTS_LINES.test(texts[1] ?? "") && texts.length > 2 && inDoubt(rest) === null ? FROM_A_FILE : unknown(command);
    default:
      return unknown(command);
  }
}

/** What `printf` writes: the format, once more for as long as there are words to fill in. Null where it holds more than `%s` and `\n`. */
function formatted({ text, places }: Read, filling: readonly Read[]): Read | null {
  const pieces: Read[] = [];
  let next = 0;
  do {
    const before = next;
    for (const { 0: piece, index } of text.matchAll(/%s|\\n|[^%\\]+|[^]/g)) {
      const where = places.slice(index, index + piece.length);
      if (piece === "%s") pieces.push(filling[next++] ?? { text: "", places: [] });
      else if (piece === "\\n") pieces.push({ text: "\n", places: where.slice(1) });
      else if (piece === "%" || piece === "\\") return null;
      else pieces.push({ text: piece, places: where });
    }
    if (next === before) break;
  } while (next < filling.length);
  return joined(pieces, "");
}

const readsHere = ({ mark }: Redirected): boolean => mark.startsWith("<<");

/** What a command reads on its input: a text of its own, or what it is fed from outside, by a pipe or by the program that runs it. */
function input({ redirections, words, from, to }: Command, fed: Handed | undefined): Handed {
  const program = words[0] ?? { from, to };
  const own = redirections.findLast(({ descriptor, mark }) => (descriptor ?? 0) === 0 && mark.startsWith("<"));
  if (own === undefined) return seenFrom(program, fed ?? unknown(program));
  if (readsHere(own)) return fromWord(argument(own.target));
  const [held] = own.target.holds;
  return seenFrom(program, held?.by === "<(" && held.commands !== null ? printed(held.commands) : unknown(program));
}

/** What a shell runs. */
function shellText(words: readonly Argument[], reads: Handed): Handed | undefined {
  let [at, text, lines] = [0, false, false];
  for (let one = words[at]; isGiven(one); one = words[at]) {
    const { value } = one;
    at += 1;
    if (value === "--") break;
    if (value === "--version" || value === "--help") return undefined;
    if (/^(?:[-+][oO]|--rcfile|--init-file)$/.test(value)) at += 1;
    else if (/^(?:-C|--command|--init-command)$/.test(value)) text = true;
    else if (/^-[^-]/.test(value)) {
      if (value.includes("c")) text = true;
      else if (value.includes("s")) lines = true;
      if (/[oO]$/.test(value)) at += 1;
    } else if (!/^[-+]./.test(value)) {
      at -= 1;
      break;
    }
  }
  const one = words[at];
  if (text) return one === undefined ? undefined : fromWord(one);
  if (one === undefined || lines || (isGiven(one) && /^(?:-|\/dev\/stdin|\/dev\/fd\/0)$/.test(one.value))) return reads;
  const [held] = one.word.holds;
  return held?.by === "<(" && held.commands !== null ? seenFrom(one, printed(held.commands)) : undefined;
}

/** The text one of these options hands on, and the words after it. */
function textOf([option, ...words]: readonly Argument[], form: RegExp): Handed {
  const { text, places } = option?.word.read ?? { text: "", places: [] };
  const skipped = form.exec(text)?.[0].length ?? 0;
  const attached = { text: text.slice(skipped), places: places.slice(skipped) };
  return { text: joined([...(attached.text === "" ? [] : [attached]), ...words.map(({ word }) => word.read)], " "), doubt: inDoubt(words) };
}

/** What a program is handed as text to run, or nothing. */
function handed([program, ...words]: readonly Argument[], reads: Handed): Handed | undefined {
  const name = nameOf(program);
  if (name === "eval") return words.length > 1 ? fromWords(words) : words[0] === undefined ? undefined : fromWord(words[0]);
  if (SHELLS.has(name) || name === "source" || name === ".") return shellText(words, reads);
  if (name === "ssh") {
    let at = 0;
    for (let one = words[at]; isGiven(one) && one.value.startsWith("-"); one = words[at]) at += wordsOf(one.value, { takes: SSH_TAKES, alone: "" }) ?? 1;
    const told = words.slice(at + 1);
    return told.length === 0 ? reads : fromWords(told);
  }
  return FEEDS.get(name)?.test(words.map(({ word }) => ` ${word.read.text}`).join("")) ? reads : undefined;
}

// ---- a command

const DOES: Readonly<Record<Redirected["mark"], Redirection["does"]>> = {
  "<": "read", ">": "write", ">|": "write", "<>": "write", "&>": "write", ">>": "append", "&>>": "append", "<<": "here-text", "<<-": "here-text", "<<<": "here-text", "<&": "join-descriptor", ">&": "join-descriptor",
};

function redirection({ descriptor, mark, target: word }: Redirected): Redirection {
  const target = argument(word);
  // `>& file` is the older way to write both outputs to a file.
  const file = mark === ">&" && !(isGiven(target) && /^(?:\d+-?|-)$/.test(target.value));
  return { descriptor, does: file ? "write" : DOES[mark], target };
}

/** The commands that stand in a word, and in what it holds. One between backquotes that stands too deep is read by nobody. */
const substituted = (holds: readonly Held[], depth: number): readonly ParsedCommand[] =>
  holds.flatMap((held) => {
    if (held.commands !== null) return [parsed(held.commands, depth)];
    return held.by === "`" ? [{ commands: [unread(held, "not-understood")], comments: [] }] : substituted(held.holds, depth);
  });

/** What stands after the name of an assignment. */
function valueOf(word: Word, skipped: number): Word {
  const { text, places } = word.read;
  const from = word.from + skipped;
  return { ...word, from, text: word.text.slice(skipped), read: { text: text.slice(skipped), places: places.slice(skipped) }, holds: word.holds.filter((held) => held.from >= from) };
}

/** A word that holds one of these texts is filled in by a program in front of it. */
const filledBy = (texts: ReadonlySet<string>) => (one: Argument): Argument =>
  isGiven(one) && [...texts].some((text) => one.value.includes(text)) ? { ...unread(one, "known-only-when-run"), word: one.word } : one;

const FOUND: ReadonlySet<string> = new Set(["{}"]);

/** What `find` runs: each command between an `-exec` and its end, where `{}` is a file it found. */
function foundRuns(words: readonly Argument[], command: Command, depth: number): ParsedCommand | null {
  const commands: (ShellCommand | Unread)[] = [];
  for (let at = 0; at < words.length; at++) {
    const one = words[at];
    if (!isGiven(one) || !/^-(?:exec|ok)(?:dir)?$/.test(one.value)) continue;
    const end = words.findIndex((other, place) => place > at && isGiven(other) && (other.value === ";" || (other.value === "+" && nameOf(words[place - 1]) === "{}")));
    const own = words.slice(at + 1, end === -1 ? undefined : end);
    commands.push(...simple(own.map(filledBy(FOUND)), { ...command, redirections: [], negated: false, end: "line" }, undefined, depth));
    at += own.length;
  }
  return commands.length === 0 ? null : { commands, comments: [] };
}

/** One command, and beside it what is in doubt of it. */
function simple(given: readonly Argument[], command: Command, fed: Handed | undefined, depth: number): readonly (ShellCommand | Unread)[] {
  const assignments: Assignment[] = [];
  const prefixes: PrefixCommand[] = [];
  const doubts: Unread[] = [];
  /** The texts a program in front puts another in the place of. */
  const places = new Set<string>();
  const filledIn = (words: readonly Argument[]): readonly Argument[] => (places.size === 0 ? words : words.map(filledBy(places)));
  let text: Handed | undefined;
  let at = 0;
  for (let first = given[at]; first !== undefined; first = given[at]) {
    const [assigned, name] = ASSIGNS.exec(first.word.text) ?? [];
    if (assigned !== undefined && name !== undefined) {
      assignments.push({ name, value: argument(valueOf(first.word, assigned.length)) });
      at += 1;
      continue;
    }
    const one = started(given, at);
    if (one?.text !== undefined) text = textOf(filledIn(given.slice(one.next)), one.text);
    if (one === undefined || text !== undefined) break;
    prefixes.push({ ...one.prefix, arguments: filledIn(one.prefix.arguments) });
    doubts.push(...one.doubts);
    at = one.next;
    if (nameOf(one.prefix.program) !== "xargs") continue;
    const place = replaced(one.prefix);
    if (place === undefined) doubts.push(unread(one.prefix.program, "known-only-when-run"));
    else places.add(place);
  }
  const words = filledIn(given.slice(at));
  const [program = null, ...rest] = words;
  const reads = seenFrom(program ?? command, input(command, fed));
  text ??= handed(words, reads);
  const all = [...given.map(({ word }) => word), ...command.redirections.map(({ target }) => target)];
  const { from, to, negated, end, inside } = command;
  return [
    ...doubts,
    {
      is: "command", from, to, assignments, prefixes, program, arguments: rest, redirections: command.redirections.map(redirection),
      substituted: all.flatMap(({ holds }) => substituted(holds, depth)),
      runs: text !== undefined ? runs(text, text === reads ? undefined : reads, depth) : nameOf(program ?? undefined) === "find" ? foundRuns(rest, command, depth) : null,
      negated, end, inside,
    },
  ];
}

/** What is read of a text a program runs. What that program reads on its input its commands read, where it is not the text itself. */
function runs({ text, doubt }: Handed, fed: Handed | undefined, depth: number): ParsedCommand | null {
  const before = doubt === null ? [] : [unread(doubt, "known-only-when-run")];
  if (text === null) return doubt === null ? null : { commands: before, comments: [] };
  if (depth >= DEEPEST) return { commands: [...before, unread(placeOf(text), "not-understood")], comments: [] };
  const { commands, comments } = parsed(commandsOf(text), depth + 1, fed);
  return { commands: [...before, ...commands], comments };
}

const placeOf = ({ places }: Read): Place => ({ from: places[0] ?? 0, to: (places.at(-1) ?? -1) + 1 });

/** Whether what it stands in is handed on by a pipe. */
const inPipe = (one: Compound | null): boolean => one !== null && (one.end === "pipe" || inPipe(one.inside));

function parsed({ commands, comments }: Scan, depth: number, fed?: Handed): ParsedCommand {
  const found: (ShellCommand | Unread)[] = [];
  /** What the command before hands on, and whether there was a pipe, after which nobody knows who reads what comes from outside. */
  let [before, feeds, piped]: [Command | undefined, Handed | undefined, boolean] = [undefined, fed, false];
  for (const one of commands) {
    if (one.is === "unread") {
      found.push(one);
      continue;
    }
    if (before !== undefined) {
      piped ||= before.end === "pipe" || inPipe(before.inside);
      // Of a group it is the first command that reads what is piped in.
      feeds = before.end === "pipe" ? printedBy(before, feeds) : piped ? undefined : fed;
    }
    found.push(...simple(one.words.map(argument), one, feeds, depth));
    before = one;
  }
  return { commands: found, comments: comments.map(placeOf) };
}

/** What a command's text says. It takes the text and nothing else. */
export const readCommand = ({ raw }: RawText): ParsedCommand => parsed(commandsOf(readOf(raw)), 0);
