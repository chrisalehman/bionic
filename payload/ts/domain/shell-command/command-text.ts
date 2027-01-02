// The one reader of a command's text. The scanner of core/ says where each word stands; here each command gets its program, and the
// commands a program is handed as text are read too. It always answers, and what it cannot read stands in the answer as a value of
// its own. It refuses nothing: how much doubt a command may hold is for each guardrail to say.
import type { RawText } from "../../core/calls.ts";
import { ASSIGNS, type Command, commandsOf, type Compound, type Held, type Place, type Read, readOf, type Redirected, type Scan, type Word } from "../../core/command-words.ts";
import { nameIn } from "../../core/text/paths.ts";
import { isListed, optionsAt, textOf } from "./options.ts";
import { AS_TYPED, FEEDS, type Front, FRONTS, IN_THIS_SHELL, SSH_TAKES, VERSION } from "./programs.ts";
import { type ShellWords, shellWords } from "./shell-words.ts";
import type { Argument, Assignment, GivenWord, ParsedCommand, PrefixCommand, Redirection, ShellCommand, ToldOption, Unread } from "./types.ts";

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
function programName(typed: string): string {
  const name = nameIn(typed).replace(/^=/, "");
  return AS_TYPED.has(name.toLowerCase()) ? name : name.replace(/[A-Z]+/g, (capitals) => capitals.toLowerCase());
}
/** The name a command is known by, from the word that names its program. Empty where only the shell knows it. */
export const nameOf = (one: Argument | undefined): string => (isGiven(one) ? programName(one.value) : "");

/** What a command does of itself: its name and its words, `builtin` taken off. Empty where only the shell knows the name. */
export function doer({ program, arguments: words }: Pick<ShellCommand, "program" | "arguments">): { readonly name: string; readonly words: readonly Argument[] } {
  const name = nameOf(program ?? undefined);
  const [first, ...others] = words;
  return name === "builtin" && isGiven(first) ? doer({ program: first, arguments: others }) : { name, words };
}

/** Texts as one, with a mark between each two. */
const joined = (texts: readonly Read[], mark: string): Read => ({
  text: texts.map(({ text }) => text).join(mark),
  places: texts.flatMap(({ places }, at) => (at === 0 ? places : [texts[at - 1]?.places.at(-1) ?? places[0] ?? 0, ...places])),
});

// ---- what stands in front of a program

interface Started {
  readonly prefix: PrefixCommand;
  /** Where the program it starts stands, or the option that hands it a text in that one's place. Behind all the words where there is neither. */
  readonly next: number;
  /** What of that word is the program, where an option stands in it too. Null where the word is the program. */
  readonly program: Argument | null;
  readonly ofPackages: boolean;
  readonly text: Handed | undefined;
  readonly doubts: readonly Unread[];
}

/** A program that starts another one, and where that one stands. Undefined where it is none. */
function started(words: readonly Argument[], from: number): Started | undefined {
  const [program, second, third] = words.slice(from, from + 3);
  if (!isGiven(program)) return undefined;
  const typed = nameOf(program).replace(VERSION, "").replace(/^(?:python|pypy)[\d.]*$/, "python").replace(/^bundler$/, "bundle");
  const tool = typed === "uv" && isGiven(second) && second.value === "tool" && isGiven(third) && third.value === "run";
  const front = FRONTS.get(tool ? "uvx" : typed);
  if (front === undefined) return undefined;
  const doubts: Unread[] = [];
  const told: ToldOption[] = [];
  let hasUnknown = false;
  let [at, subcommands] = [from + (tool ? 3 : 1), front.subcommands];
  const isText = (one: Argument | undefined): boolean => isGiven(one) && front.text?.test(one.value) === true;
  /** Past its options: whether they ended with a `--`, and the program where that is the value of one of them. */
  const options = (): { readonly ended: boolean; readonly named: Argument | null } => {
    for (let one = words[at]; isGiven(one) && !isText(one); one = words[at]) {
      if (one.value === "--") {
        at += 1;
        return { ended: true, named: null };
      }
      if (one.value.startsWith("-")) {
        const read = optionsAt(words, at, front);
        told.push(...(read?.options ?? []));
        hasUnknown ||= read === undefined;
        // Asked for its version or its help it starts nothing.
        if (read === undefined && !/^--(?:version|help)$/.test(one.value)) doubts.push(unread(one, "not-understood"));
        at += read?.words ?? 1;
        const subcommand = read?.options.find(({ name }) => isListed(subcommands ?? "", name));
        if (subcommand === undefined) continue;
        subcommands = undefined;
        if (subcommand.value === null) continue;
        at -= 1;
        return { ended: true, named: subcommand.value };
      } else if (isListed(subcommands ?? "", one.value)) {
        subcommands = undefined;
        at += 1;
      } else break;
    }
    return { ended: false, named: null };
  };
  const { ended, named } = options();
  const first = words[at];
  if (front.first !== undefined && first !== undefined && !isText(first) && (front.first !== "duration" || isGiven(first))) {
    // One that only the shell knows may come to an option, or to no word at all.
    if (!isGiven(first)) doubts.push(unread(first, "known-only-when-run"));
    at += 1;
  }
  if (front.anyOrder === true && !ended) options();
  if (subcommands !== undefined) return undefined;
  // Of two texts the last one counts, and what a program behind it is told by such an option one kind takes for its own.
  const other = front.anyOrder === true ? words.slice(at + 1).find(isText) : undefined;
  if (other !== undefined) doubts.push(unread(other, "not-understood"));
  const option = words[at];
  const ofPackages = front.ofPackages === true;
  if (ofPackages && option !== undefined && /\s/.test(option.word.read.text)) return undefined;
  const text = isText(option) ? textBehind(words.slice(at), front) : undefined;
  // The letters that stand before the text's own in its word are options like others.
  const [, letters] = (isGiven(option) && text !== undefined ? /^-(\w+)\w$/.exec(front.text?.exec(option.value)?.[0] ?? "") : null) ?? [];
  if (isGiven(option) && letters !== undefined) told.push(...(optionsAt([{ ...option, value: `-${letters}` }], 0, front)?.options ?? []));
  return { prefix: { program, name: tool ? "uvx" : typed, arguments: words.slice(from + 1, at), options: told, hasUnknown }, next: at, program: named, ofPackages, text, doubts };
}

/** What stands in a word behind so many of its letters. */
const readBehind = ({ word: { read: { text, places } } }: Argument, skipped: number): Read => ({ text: text.slice(skipped), places: places.slice(skipped) });
/** What a word is given as: of the value of an option that is the end of the option's own word. */
const givenIn = (one: Argument): Read => readBehind(one, isGiven(one) ? one.word.read.text.length - one.value.length : 0);

/** The text an option of a program in front hands on, and the words that are added to it. */
function textBehind([option, ...words]: readonly Argument[], { text: form, oneText }: Front): Handed {
  const attached = option === undefined ? joined([], "") : readBehind(option, form?.exec(option.word.read.text)?.[0].length ?? 0);
  const own = attached.text === "" ? [] : [attached];
  if (oneText === true) return own[0] === undefined && words[0] !== undefined ? fromWord(words[0]) : { text: own[0] ?? joined([], ""), doubt: null };
  const all = joined([...own, ...words.map(({ word }) => word.read)], " ");
  // A text that opens on an option goes on with those of the program in front.
  return { text: all, doubt: inDoubt(words) ?? (/^\s*-/.test(all.text) ? option ?? null : null) };
}

/** The text xargs was told to put what it reads in the place of. Undefined where it puts it after all the words, or where that text is not known. */
export function replaced({ options }: PrefixCommand): string | undefined {
  const told = options.find(({ name }) => isListed("-I -i --replace", name));
  return told === undefined || (told.value === null && told.name === "-I") || told.value?.is === "unread" ? undefined : textOf(told.value) || "{}";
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
const seenFrom = (place: Place, one: Handed): Handed =>
  one.doubt !== null && (one.text === null || one.doubt === ITS_READER) ? { text: one.text, doubt: place } : one;
/** What a group is fed beside a text of its own is in doubt for each program in it that reads there, and is told of that program. */
const ITS_READER: Place = { from: -1, to: -1 };
const inDoubt = (words: readonly Argument[]): Place | null => words.find((one) => !isGiven(one)) ?? null;

/** What a word is that is all one `$( )` or `<( )`: what the command in it prints. Undefined for any other. */
function madeOf(one: Argument, by: "$(" | "<("): Handed | undefined {
  const [held] = one.word.holds;
  return held?.by === by && held.commands !== null && held.to - held.from === one.word.read.text.length ? seenFrom(one, printed(held.commands)) : undefined;
}
/** Whether a word is all made by a command that does not say what it prints. The lines of a file are the file's own, whichever it is. */
export function isMade(one: Argument): boolean {
  const [only] = one.word.holds[0]?.commands?.commands ?? [];
  const ofAFile = only?.is === "command" && only.words[0]?.read.text === "cat" && only.words.some(({ holds }) => holds.length > 0);
  return !ofAFile && [madeOf(one, "$("), madeOf(one, "<(")].some((made) => made?.text === null && made.doubt !== null);
}

const fromWord = (one: Argument): Handed => madeOf(one, "$(") ?? { text: givenIn(one), doubt: isGiven(one) ? null : one };
const fromWords = (words: readonly Argument[]): Handed => ({ text: joined(words.map(({ word }) => word.read), " "), doubt: inDoubt(words) });

/** What the one command in a `$( )` or a `<( )` prints. */
function printed({ commands }: Scan): Handed {
  const [only, ...others] = commands;
  return only?.is === "command" && others.length === 0 ? printedBy(only, undefined) : unknown({ from: 0, to: 0 });
}

/** The number of an input that a word names, `-` with it. `perhaps` where it may lead to one: from another folder, or by another spelling. */
function inputIn(word: string): number | "perhaps" | null {
  const [named, number = "0"] = /^(?:-|\/dev\/stdin|\/dev\/fd\/(\d+))$/.exec(word) ?? [];
  if (named !== undefined) return Number(number);
  return /(?:^|\/)(?:stdin|\d+)$/.test(word) ? "perhaps" : null;
}

/** A script of `sed` that prints lines by their number or a pattern, and changes none. */
const PRINTS_LINES = /^(?:(?:\d+|\$|\/[^/]*\/)(?:,(?:\d+|\$|\/[^/]*\/))?p[\s;]*)+$/;

/** What a command prints, where its words say it. */
function printedBy(command: Command, fed: Fed | undefined): Handed {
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
    case "cat": {
      const inputs = texts.filter((text) => !/^-./.test(text)).map(inputIn);
      if (inDoubt(rest) !== null) return unknown(command);
      if (inputs.length > 0 && inputs.every((one) => one === null)) return FROM_A_FILE;
      const [number = 0, ...others] = inputs;
      // With any other option it may change what it hands on.
      return typeof number === "number" && others.length === 0 && texts.every((text) => text === "-u" || !/^-./.test(text)) ? input(command, fed, number) : unknown(command);
    }
    case "sed": {
      const [option, script = "", ...files] = texts;
      const isFile = (text: string): boolean => !text.startsWith("-") && inputIn(text) === null;
      return option === "-n" && PRINTS_LINES.test(script) && files.length > 0 && files.every(isFile) && inDoubt(rest) === null ? FROM_A_FILE : unknown(command);
    }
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

/** What a command or a group is fed from outside it. */
interface Fed {
  readonly text: Handed;
  /** It stands itself behind a pipe, and not only in what a pipe or a program feeds. */
  readonly byPipe: boolean;
}
/** The redirections that say what comes to this number. */
const redirected = (redirections: readonly Redirected[], number: number): readonly Redirected[] =>
  redirections.filter(({ descriptor, named, mark }) => !named && (descriptor ?? (mark.startsWith("<") ? 0 : 1)) === number);
/** What a redirection gives to read. */
function givenBy(one: Redirected, place: Place): Handed {
  if (readsHere(one)) return fromWord(argument(one.target));
  const [held] = one.target.holds;
  return seenFrom(place, held?.by === "<(" && held.commands !== null ? printed(held.commands) : unknown(place));
}
/**
 * What comes from several places to one input. One shell reads the last of them alone, and another reads them all, each after the one
 * before, so that all are named.
 */
function together(all: readonly Handed[], place: Place): Handed {
  const [only, ...others] = all;
  if (only === undefined) return unknown(place);
  if (others.length === 0) return only;
  const texts = all.flatMap(({ text }) => text ?? []).toSorted((one, other) => (one.places[0] ?? 0) - (other.places[0] ?? 0));
  return { text: texts.length === 0 ? null : joined(texts, "\n"), doubt: all.find(({ doubt }) => doubt !== null)?.doubt ?? (texts.length < all.length ? place : null) };
}
/** What a command reads from one of its inputs: a text of its own, or what it is fed from outside, by a pipe or by the program that runs it. */
function input({ redirections, words, from, to }: Command, fed: Fed | undefined, number = 0): Handed {
  const program = words[0] ?? { from, to };
  const own = redirected(redirections, number).map((one) => givenBy(one, program));
  const outside = number === 0 && fed !== undefined && (own.length === 0 || fed.byPipe) ? [seenFrom(program, fed.text)] : [];
  return together([...outside, ...own], program);
}

/** What a program reads from the input of each number. */
type Inputs = (number: number) => Handed;

/** What a shell runs that is given the name of a script, which may be one of its inputs. */
function scriptIn(one: Argument, reads: Inputs): Handed | undefined {
  // To a shell a `-` is a name like another.
  const number = isGiven(one) && one.value !== "-" ? inputIn(one.value) : null;
  if (number !== null) return number === "perhaps" ? unknown(one) : reads(number);
  const [held] = one.word.holds;
  return held?.by === "<(" && held.commands !== null ? seenFrom(one, printed(held.commands)) : undefined;
}

/** What a shell runs. Undefined where that is nothing, or the lines of a file, which are no part of the command. */
function shellText(shell: Argument, { texts, input: isRead, script, doubt }: ShellWords, reads: Inputs): Handed | undefined {
  const perhaps = script !== null && doubt === script.file;
  const scripted = script === null ? undefined : scriptIn(script.file, reads);
  const all = [...texts.map(fromWord), ...(isRead ? [reads(0)] : []), ...(scripted === undefined ? [] : [scripted])].filter(({ text }) => !perhaps || text !== null);
  if (all.length === 0) return doubt === null || perhaps ? undefined : unknown(doubt);
  const whole = together(all, shell);
  return doubt === null ? whole : { text: whole.text, doubt };
}

/** Past the options of `ssh`, from a place among its words. */
function pastOptions(words: readonly Argument[], from: number): number {
  let at = from;
  for (let one = words[at]; isGiven(one) && one.value.startsWith("-"); one = words[at]) at += optionsAt(words, at, { takes: SSH_TAKES, alone: "" })?.words ?? 1;
  return at;
}

/** Whether a word, or the value that stands in the word of an option, may name what a program reads. A number alone is a time or a count. */
function mayNameInput({ word: { read: { text } } }: Argument): boolean {
  const named = text.replace(/^(?:-[A-Za-z]|--[\w-]+=)/, "");
  return /\D/.test(named) && inputIn(named) !== null;
}

/** What a program is handed as text to run, or nothing. */
function handed([program, ...given]: readonly Argument[], reads: Inputs): Handed | undefined {
  if (program === undefined) return undefined;
  const { name, words } = doer({ program, arguments: given });
  if (IN_THIS_SHELL.has(name)) {
    const ended = isGiven(words[0]) && words[0].value === "--";
    const own = ended ? words.slice(1) : words;
    const [first] = own;
    if (first === undefined) return undefined;
    if (name === "eval") return own.length > 1 ? fromWords(own) : fromWord(first);
    return !ended && isGiven(first) && first.value.startsWith("-") ? unknown(first) : scriptIn(first, reads);
  }
  const told = shellWords(name, words);
  if (told !== undefined) return shellText(program, told, reads);
  if (name === "ssh") {
    // It takes options on both sides of the machine's name.
    const told = words.slice(pastOptions(words, pastOptions(words, 0) + 1));
    return told.length === 0 ? reads(0) : fromWords(told);
  }
  const form = FEEDS.get(name);
  if (form === undefined) return undefined;
  if (form.test(words.map(({ word }) => ` ${word.read.text}`).join(""))) return reads(0);
  // `su` starts a shell whatever it is told, and the others may be told to read a file that is their input.
  return name === "su" || words.some(mayNameInput) ? unknown(program) : undefined;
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

/** What `find` is told to run: the words of each command, and whether it runs in the folder of what was found. */
export function foundIn(words: readonly Argument[]): readonly { readonly words: readonly Argument[]; readonly isAway: boolean }[] {
  const found = [];
  for (let at = 0; at < words.length; at++) {
    const told = /^-(?:exec|ok)(dir)?$/.exec(textOf(words[at]));
    if (told === null) continue;
    const end = words.findIndex((other, place) => place > at && (textOf(other) === ";" || (textOf(other) === "+" && textOf(words[place - 1]) === "{}")));
    const own = words.slice(at + 1, end === -1 ? undefined : end);
    found.push({ words: own, isAway: told[1] !== undefined });
    at += own.length;
  }
  return found;
}
/** Each of those as a command, in which `{}` is a file that was found. */
function foundRuns(words: readonly Argument[], command: Command, depth: number): ParsedCommand | null {
  const commands = foundIn(words).flatMap((one) => simple(one.words.map(filledBy(FOUND)), { ...command, redirections: [], negated: false, end: "line" }, undefined, depth));
  return commands.length === 0 ? null : { commands, comments: [] };
}

/** One command, and beside it what is in doubt of it. */
function simple(typed: readonly Argument[], command: Command, fed: Fed | undefined, depth: number): readonly (ShellCommand | Unread)[] {
  const assignments: Assignment[] = [];
  const prefixes: PrefixCommand[] = [];
  const doubts: Unread[] = [];
  /** The texts a program in front puts another in the place of. */
  const places = new Set<string>();
  const filledIn = (words: readonly Argument[]): readonly Argument[] => (places.size === 0 ? words : words.map(filledBy(places)));
  let text: Handed | undefined;
  let handsOn: PrefixCommand | null = null;
  let [given, at, ofPackages] = [typed, 0, false];
  for (let first = given[at]; first !== undefined; first = given[at]) {
    // A `name==6` that a runner of packages starts is no assignment.
    const [assigned, name] = (ofPackages ? null : ASSIGNS.exec(first.word.text)) ?? [];
    if (assigned !== undefined && name !== undefined) {
      assignments.push({ name, value: argument(valueOf(first.word, assigned.length)), whole: assigned === `${name}=` });
      at += 1;
      continue;
    }
    const one = started(filledIn(given), at);
    doubts.push(...(one?.doubts ?? []));
    text = one?.text;
    if (one !== undefined && text !== undefined) handsOn = one.prefix;
    if (one === undefined || text !== undefined || one.next >= given.length) break;
    prefixes.push(one.prefix);
    at = one.next;
    ofPackages = one.ofPackages;
    if (one.program !== null) given = given.with(at, one.program);
    if (one.prefix.name !== "xargs") continue;
    const place = replaced(one.prefix);
    if (place === undefined) doubts.push(unread(one.prefix.program, "known-only-when-run"));
    else places.add(place);
  }
  const words = filledIn(given.slice(at));
  const [program = null, ...rest] = words;
  const inputs = (number: number): Handed => seenFrom(program ?? command, input(command, fed, number));
  const reads = inputs(0);
  text ??= handed(words, (number) => (number === 0 ? reads : inputs(number)));
  const all = [...given.map(({ word }) => word), ...command.redirections.map(({ target }) => target)];
  const { from, to, negated, end, inside } = command;
  return [
    ...doubts,
    {
      is: "command", from, to, assignments, prefixes, handsOn, program, arguments: rest, redirections: command.redirections.map(redirection),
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

/**
 * The innermost of a compound and those it stands in that says itself what is read in it. The body of a function is one: it is fed by
 * what calls it, and by nothing that stands round it. Null where none does.
 */
function feeder(inside: Compound | null): Compound | null {
  let one = inside;
  while (one !== null && one.kind !== "function" && redirected(one.redirections, 0).length === 0) one = one.inside;
  return one;
}
/** Whether a group is one of a compound and those it stands in. The whole text, which is null, always is. */
function standsIn(inside: Compound | null, group: Compound | null): boolean {
  let one = inside;
  while (one !== group && one !== null) one = one.inside;
  return one === group;
}
function isInAFunction(inside: Compound | null): boolean {
  let one = inside;
  while (one !== null && one.kind !== "function") one = one.inside;
  return one !== null;
}
/** Whether a command stands in the loop or the `case` of which this is the first line. */
function isHeadOf(head: Command, one: Command): boolean {
  let level = one.inside;
  while (level !== null && level.from !== head.from) level = level.inside;
  return level !== null;
}

function parsed({ commands, comments }: Scan, depth: number, fed?: Handed): ParsedCommand {
  const found: (ShellCommand | Unread)[] = [];
  const outside: Fed | undefined = fed === undefined ? undefined : { text: fed, byPipe: false };
  let [before, head, feeds]: [Command | undefined, Command | undefined, Fed | undefined] = [undefined, undefined, outside];
  /**
   * After a pipe, and after `exec` gave the shell another input, nobody knows who reads what comes from outside. Each is the group whose
   * input that is, or null for what comes from outside the text.
   */
  const lost = new Set<Compound | null>();
  const lose = (inside: Compound | null): void => {
    const own = feeder(inside);
    lost.add(own);
    // What a function reads it takes from its caller, which may be what it stands in.
    if (own?.kind === "function") lose(own.inside);
  };
  /** A function gives the shell another input, and whatever calls it has that input from then on. */
  let changedByAFunction = false;
  /** What is read in each group that has an input of its own. */
  const groups = new Map<Compound, Fed>();
  for (const one of commands) {
    if (one.is === "unread") {
      found.push(one);
      continue;
    }
    // The first line of a loop or a `case` reads nothing: what stands before it feeds the first command in it.
    if (head !== undefined && !isHeadOf(head, one)) before = head;
    head = undefined;
    const own = feeder(one.inside);
    if (before !== undefined) {
      if (before.words.some(({ read }) => read.text === "exec") && redirected(before.redirections, 0).length > 0) {
        lose(before.inside);
        changedByAFunction ||= isInAFunction(before.inside);
      }
      for (let at: Command | Compound | null = before; at !== null; at = at.inside) if (at.end === "pipe") lose(at.inside);
    }
    const piped = before?.end === "pipe" ? { level: before.inside, text: printedBy(before, feeds) } : undefined;
    if (own !== null && !groups.has(own)) {
      // What calls a function may pipe a text into it beside the one its body has of its own.
      const isCalled = own.kind === "function" || own.inside?.kind === "function";
      const before = isCalled ? [unknown(ITS_READER)] : piped?.level === own.inside ? [seenFrom(ITS_READER, piped.text)] : [];
      // The lines of a file are the file's own where another text comes before them.
      const texts = redirected(own.redirections, 0).map((each) => givenBy(each, before.length === 0 ? ITS_READER : each.target));
      groups.set(own, { text: together([...before, ...texts], own), byPipe: false });
    }
    // Of a group it is the first command that reads what is piped in, where the group has no input of its own.
    if (piped !== undefined && standsIn(piped.level, own)) feeds = { text: piped.text, byPipe: piped.level === one.inside };
    else feeds = changedByAFunction || lost.has(own) ? undefined : own === null ? outside : groups.get(own);
    found.push(...simple(one.words.map(argument), one, feeds, depth));
    if (/^(?:for|select|case)$/.test(one.words[0]?.text ?? "")) head = one;
    else before = one;
  }
  return { commands: found, comments: comments.map(placeOf) };
}

/** What a command's text says. It takes the text and nothing else. */
export const readCommand = ({ raw }: RawText): ParsedCommand => parsed(commandsOf(readOf(raw)), 0);
