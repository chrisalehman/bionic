// The files a command would write, remove, move or read, and why it may touch more than these. A program is here only where all it does
// to files is told by its words; any other is in doubt, and so is a word that only the shell knows. What a path leads to is not asked:
// each is given as the command names it.
import type { Held } from "../../core/command-words.ts";
import { pathsOf } from "../../core/text/paths.ts";
import { gitWords } from "./git-commands.ts";
import { isListed, type Options, type ToldApart, toldApart } from "./options.ts";
import { FRONTS, SHELLS } from "./programs.ts";
import type { Argument, CommandsRun, FileAccess, FileDoubt, FilesTouched, GivenWord, PrefixCommand, RunCommand, ShellCommand, Where } from "./types.ts";
import { doer, prefixName, setBy, setsUnknown } from "./where.ts";

/** What one command does to one path, or why that is in doubt. */
type Touch = { readonly access: FileAccess["access"]; readonly path: Argument | string; readonly whole?: boolean } | { readonly doubt: FileDoubt["why"]; readonly at?: Pick<GivenWord, "from" | "to"> };

const MORE: Touch = { doubt: "does-more" };
const each = (access: FileAccess["access"], paths: readonly (Argument | string)[], whole = false): readonly Touch[] => paths.map((path) => ({ access, path, whole }));
const has = ({ options }: ToldApart, names: string): boolean => options.some(({ name }) => ` ${names} `.includes(` ${name} `));
const valuesOf = ({ options }: ToldApart, names: string): readonly Argument[] => options.flatMap(({ name, value }) => (value !== null && ` ${names} `.includes(` ${name} `) ? [value] : []));
const textOf = (one: Argument | undefined): string => (one?.is === "given" ? one.value : "");

/**
 * A program whose words say all it does to files. An option by which it touches a path that no word of it names stands in none of
 * its lists, or is told as one that does more.
 */
interface FileProgram extends Options {
  /** With an option of no list it may do anything. One that only reads does no harm by any. */
  readonly onlyReads?: true;
  /** Every kind of it takes an option behind an operand for one. Of any other, some take all behind the first operand for operands. */
  readonly anyOrder?: true;
  /** The options of the kind that stops at the first operand, where they are others. That kind does nothing with one it does not know. */
  readonly stopping?: Options;
  readonly does: (told: ToldApart, words: readonly Argument[], stops: boolean) => readonly Touch[];
}

/** What is put into the last of the words, or into a folder an option names. */
function copied(told: ToldApart, from: (sources: readonly Argument[]) => readonly Touch[]): readonly Touch[] {
  const into = valuesOf(told, "-t --target-directory");
  const sources = into.length > 0 ? told.operands : told.operands.slice(0, -1);
  return [...from(sources), ...each("write", into.length > 0 ? into : told.operands.slice(1).slice(-1), true)];
}

/** The folders a path names one in another, from the innermost. */
const parents = (path: string): readonly string[] => [...path.matchAll(/(?<=[^/])\/+(?=[^/])/g)].map(({ index }) => path.slice(0, index)).reverse();

/** The folders a path goes into and leaves again by a `..`. */
function left(path: string): readonly string[] {
  const up = [...path.matchAll(/\/\.\.(?=\/|$)/g)].at(-1)?.index ?? -1;
  return parents(path).filter((folder) => folder.length <= up && !/(?:^|\/)\.\.?$/.test(folder));
}

const copy = { takes: "-t --target-directory", does: (told: ToldApart) => copied(told, (sources) => each("read", sources, has(told, "-a -r -R --archive --recursive"))) };
const remove = { takes: "", does: (told: ToldApart) => each("delete", told.operands, has(told, "-r -R --recursive")) };
const reads = { alone: "", onlyReads: true } as const;
const firstLines = { ...reads, takes: "-n -c -b --lines --bytes", does: ({ operands }: ToldApart) => each("read", operands) };
const nothing = { ...reads, takes: "", does: () => [] };

const PROGRAMS: ReadonlyMap<string, FileProgram> = new Map<string, FileProgram>([
  ...["echo", "printf", "test", "[", "true", "pwd", "exit", "return", "for", "select", "case", "env"].map((name) => [name, nothing] as const),
  ["cat", { ...reads, takes: "", does: ({ operands }) => each("read", operands) }],
  ["head", firstLines],
  ["tail", firstLines],
  ["wc", { ...reads, takes: "--files0-from", does: (told) => [...each("read", told.operands), ...each("read", valuesOf(told, "--files0-from")), ...(has(told, "--files0-from") ? [MORE] : [])] }],
  ["ls", { ...reads, takes: "", alone: "-a -A -C -d -F -G -h -i -l -L -n -o -p -q -r -R -s -S -t -u -U -w -x -1 --recursive", does: (told) => each("read", told.operands.length === 0 ? ["."] : told.operands, has(told, "-R --recursive")) }],
  ["grep", {
    onlyReads: true,
    anyOrder: true,
    takes: "-e -f -m -A -B -D -d --regexp --file --max-count --after-context --before-context --devices --directories --include --exclude --exclude-dir --include-dir --exclude-from --label --binary-files",
    alone: "-a -b -c -E -F -G -H -h -I -i -L -l -n -o -P -q -R -r -s -S -U -v -w -x -y -Z -z --recursive --dereference-recursive",
    does(told) {
      const whole = has(told, "-r -R --recursive --dereference-recursive") || valuesOf(told, "-d --directories").some((value) => textOf(value) === "recurse");
      const named = has(told, "-e -f --regexp --file") ? told.operands : told.operands.slice(1);
      return [...each("read", valuesOf(told, "-f --file --exclude-from")), ...each("read", whole && named.length === 0 ? ["."] : named, whole)];
    },
  }],
  // A word that is no option and no form may set the clock.
  ["date", { takes: "-d -f -r -v -z --date --file --reference", alone: "-j -n -R -u --debug --rfc-email --universal --utc", attached: "-I --iso-8601 --rfc-3339", does: (told) => [...each("read", valuesOf(told, "-f -r --file --reference")), ...(told.operands.every((word) => textOf(word).startsWith("+")) ? [] : [MORE])] }],
  ["sed", {
    takes: "-e -f -l --expression --file --line-length",
    alone: "-a -E -n -r -s -u -z --in-place --quiet --silent --regexp-extended --separate --unbuffered --null-data --posix",
    attached: "-i -I",
    // One kind takes an ending for the copy it keeps in a word of its own, which may be empty, and another takes no such word.
    stopping: { takes: "-e -f -i -I", alone: "-a -E -l -n -r -s -u" },
    does(told, _, stops) {
      const given = told.operands.filter((word) => word.is === "unread" || word.value !== "");
      const own = valuesOf(told, "-e --expression");
      const [scripts, files] = own.length > 0 || has(told, "-f --file") ? [own, given] : [given.slice(0, 1), given.slice(1)];
      const read = scripts.map((script) => (script.is === "given" ? sedScript(script.value) : { touches: each("read", [script]), ends: "read" as const }));
      const byScript = read.flatMap(({ touches }) => touches);
      // What is a script to one kind is the name of a file to the other. What can be no script is none, and nothing is done to a file.
      if (stops && read.some(({ ends }) => ends === "wrong")) return byScript;
      const endings = valuesOf(told, "-i -I --in-place").map(textOf).filter((ending) => ending !== "");
      const written = (path: Argument): readonly (Argument | string)[] => [path, ...(path.is === "given" ? endings.map((ending) => `${path.value}${ending}`) : [])];
      const known = !has(told, "-f --file") && read.every(({ ends }) => ends === "read") && (stops || !endings.some((ending) => ending.includes("*")));
      return [...byScript, ...files.flatMap((path) => [...each("read", [path]), ...(has(told, "-i -I --in-place") ? each("write", written(path)) : [])]), ...(known ? [] : [MORE])];
    },
  }],
  ["tee", { takes: "", alone: "-a -i -p --append --ignore-interrupts --output-error", does: ({ operands }) => each("write", operands) }],
  ["touch", { takes: "-d -t -r -A --date --reference --time", alone: "-a -c -f -h -m --no-create --no-dereference", does: (told) => [...each("read", valuesOf(told, "-r --reference")), ...each("write", told.operands)] }],
  ["mkdir", { takes: "-m --mode", alone: "-p -v --parents --verbose", does: (told) => each("write", told.operands.flatMap((path) => [path, ...(path.is === "given" && has(told, "-p --parents") ? left(path.value) : [])])) }],
  ["cp", { ...copy, alone: "-a -c -d -f -H -i -L -l -n -P -p -R -r -s -T -u -v -X -x --archive --force --interactive --link --no-clobber --no-dereference --dereference --no-target-directory --one-file-system --parents --preserve --no-preserve --recursive --reflink --remove-destination --sparse --strip-trailing-slashes --symbolic-link --update --verbose" }],
  ["mv", {
    takes: copy.takes,
    alone: "-f -h -i -n -T -u -v --force --interactive --no-clobber --no-target-directory --strip-trailing-slashes --update --verbose",
    does: (told) => copied(told, (sources) => each("delete", sources, true)),
  }],
  ["ln", {
    takes: copy.takes,
    alone: "-d -f -F -h -i -L -n -P -r -s -T -v -w --directory --force --interactive --logical --no-dereference --no-target-directory --physical --relative --symbolic --verbose",
    does(told) {
      const [only, ...others] = told.operands;
      const own = only !== undefined && others.length === 0 && !has(told, "-t --target-directory");
      return [...(own ? each("write", [only.is === "given" ? only.value.split("/").findLast((part) => part !== "") ?? "" : only], true) : copied(told, () => [])), { doubt: "link-may-stand-there" }];
    },
  }],
  ["rm", { ...remove, alone: "-d -f -i -I -P -R -r -v -W -x --dir --force --interactive --no-preserve-root --one-file-system --preserve-root --recursive --verbose" }],
  ["rmdir", {
    takes: "",
    alone: "-p -v --ignore-fail-on-non-empty --parents --verbose",
    does: (told) => told.operands.flatMap((path) => each("delete", [path, ...(path.is === "given" && has(told, "-p --parents") ? parents(path.value) : [])])),
  }],
  ["unlink", { takes: "", alone: "", does: ({ operands }) => each("delete", operands) }],
  ["find", { ...reads, takes: "", does: (_, words) => searched(words) }],
]);

/** What `find` reads and removes. What it runs stands among the commands by itself. */
function searched(words: readonly Argument[]): readonly Touch[] {
  let at = 0;
  const first = (): string => textOf(words[at]);
  for (; /^-(?:[HLPEXdsx]+|O\d*|D)$/.test(first()); at += 1) if (first() === "-D") at += 1;
  const follows = words.slice(0, at).some((word) => /^-\w*[HL]/.test(textOf(word)));
  const roots: Argument[] = [];
  for (let root = words[at]; root !== undefined && !/^(?:-(?!f$|-$)|[()!,]$)/.test(textOf(root)); root = words[at]) {
    const named = textOf(root) === "-f" ? words[++at] : textOf(root) === "--" ? undefined : root;
    if (named !== undefined) roots.push(named);
    at += 1;
  }
  const tests = words.slice(at).map(textOf);
  const from = roots.length === 0 ? ["."] : roots;
  const beside = words.slice(at).filter((_, one) => /^-(?:[acm]?newer|newer[aBcm][aBcm]|samefile)$/.test(tests[one - 1] ?? ""));
  const more = follows || tests.some((one) => /^-(?:fprint0?|fprintf|fls|follow|files0-from)$/.test(one));
  return [...each("read", from, true), ...each("read", beside), ...(tests.includes("-delete") ? each("delete", from, true) : []), ...(more ? [MORE] : [])];
}

// ---- a script of sed

/** What a script does to the files it names, as far as it was read, and whether that was to its end, to what is not known here, or to what is no script. */
interface SedScript {
  readonly touches: readonly Touch[];
  readonly ends: "read" | "more" | "wrong";
}

/** In brackets one kind of `sed` takes the mark that ends an expression for a character of it, and another does not. */
function isOpen(expression: string): boolean {
  const plain = expression.replaceAll(/\\[^]/g, "");
  const at = plain.lastIndexOf("[");
  return at !== -1 && !plain.slice(at + 1).replace(/^\^?\]?/, "").includes("]");
}

/** Reads a script one command at a time, each character once. */
function sedScript(text: string): SedScript {
  const touches: Touch[] = [];
  let at = 0;
  const take = (one: RegExp): string => {
    one.lastIndex = at;
    const [found = ""] = one.exec(text) ?? [];
    at += found.length;
    return found;
  };
  /** What stands before the next such mark with no `\` in front of it. */
  const upTo = (mark: string): string | undefined => {
    for (const from = at; at < text.length; at += 1) {
      if (text[at] === "\\") at += 1;
      else if (text[at] === mark) return text.slice(from, at++);
    }
    return undefined;
  };
  /** The rest of the line is the name of a file, whatever stands in it. */
  const touch = (access: FileAccess["access"]): void => {
    take(/[ \t]+/y);
    touches.push(...each(access, [take(/[^\n]+/y)]));
  };
  /** The lines a command is for. */
  const address = (): SedScript["ends"] | "none" => {
    if (take(/\d+|\$/y) !== "") return "read";
    if (take(/\\/y) !== "") return "more";
    if (take(/\//y) === "") return "none";
    const expression = upTo("/");
    take(/I/y);
    return expression === undefined ? "wrong" : isOpen(expression) ? "more" : "read";
  };
  const is = (ends: SedScript["ends"]): SedScript => ({ touches, ends });
  for (;;) {
    take(/[\s;{}]+/y);
    if (at >= text.length) return is("read");
    const first = address();
    const last = first === "read" && take(/~\d+|\s*,\s*[+~]?/y).includes(",") ? address() : "read";
    for (const one of [first, last]) if (one === "more" || one === "wrong") return is(one);
    if (last === "none") return is("wrong");
    take(/[\s!]+/y);
    const name = text[at++] ?? "";
    if (name === "{") continue;
    if (/[rR]/.test(name)) touch("read");
    else if (/[wW]/.test(name)) touch("write");
    else if (/[sy]/.test(name)) {
      const mark = text[at++] ?? "\n";
      if (/[\\\n]/.test(mark)) return is("wrong");
      const [expression, other] = [upTo(mark), upTo(mark)];
      if (expression === undefined || other === undefined) return is("wrong");
      if (name === "s" && isOpen(expression)) return is("more");
      if (name === "s") take(/[gpiI\d]+/y);
      if (name === "s" && take(/w/y) !== "") touch("write");
    } else if (/[lqQ]/.test(name)) take(/\d+/y);
    // What these three add to the output, and where the others go to, is read by each kind in a way of its own.
    else if (/[aic]/.test(name)) return is(take(/\s*\\/y) === "" ? "wrong" : "more");
    else if (/[bt]/.test(name)) return is(text.includes(":") ? "more" : "wrong");
    else if (/[:#]/.test(name)) return is("more");
    else if (!/[dDgGhHnNpPxz=]/.test(name)) return is("wrong");
    if (at < text.length && !/[\s;}]/.test(text[at] ?? "")) return is("wrong");
  }
}

// ---- git

const GIT_READS: ReadonlySet<string> = new Set(["status", "log", "diff", "show", "rev-parse"]);
/** What git reads is the repository of its folder, and the files it is told to compare. */
function byGit({ options, name, words: own }: ReturnType<typeof gitWords>): readonly Touch[] {
  const named = own.flatMap((word) => (word.is === "given" && /^-./.test(word.value) ? [] : [word]));
  const known = GIT_READS.has(name ?? "");
  return [
    ...valuesOf(options, "--git-dir --work-tree").flatMap((path) => each("read", [path], true)),
    ...(known ? each("read", ["."], true) : []),
    // Two paths of which one leaves the repository are compared as they are, though nothing says so.
    ...(known && own.some((word) => textOf(word) === "--no-index" || (name === "diff" && /^(?:\/|\.\.(?:\/|$))/.test(textOf(word)))) ? each("read", named) : known ? named.flatMap((word): readonly Touch[] => (word.is === "unread" ? [{ doubt: word.why, at: word }] : [])) : []),
    ...(!known ? [{ doubt: "program-not-known" } as const] : []),
    ...(has(options, "-c --config-env --exec-path") || options.unknown.length > 0 || (known && own.some((word) => /^(?:--output(?:=|$)|-O)/.test(textOf(word)))) ? [MORE] : []),
  ];
}

// ---- a text that the shell runs though no command is handed it

/** What makes a shell run what stands in a value, or a text for each file a pattern finds. */
const runsValue = ({ by, read: { text }, holds }: Held): boolean =>
  (by === "${" && /^(?:\$\{)?\([^)]*e|@P\}?$/.test(text)) || (by === "*" && /\([^()|]*(?:e[^\w\s)|]|\+)/.test(text)) || holds.some(runsValue);
/** Where a shell takes a value for a sum or for a name, in which each place of an array is a word of its own. */
const isSum = ({ by, read: { text }, holds }: Held): boolean =>
  by === "$((" || (by === "${" && /^(?:\$\{)?(?:!\w|#?\w+(?:\[(?![@*]\]|\d+\])|:(?![-+=?])))/.test(text)) || holds.some(isSum);
/** Where it takes a word for a name. */
const namesPlace = (command: ShellCommand): boolean => command.assignments.some(({ whole }) => !whole) || /^(?:printf|test|\[)$/.test(doer(command).name) && doer(command).words.some((word) => textOf(word).startsWith("-v"));
const wordsOf = ({ program, prefixes, arguments: words, assignments, redirections }: ShellCommand): readonly Argument[] =>
  [...(program === null ? [] : [program]), ...prefixes.flatMap((prefix) => prefix.arguments), ...words, ...assignments.map(({ value }) => value), ...redirections.map(({ target }) => target)];

// ---- a command

/** What a program in front does to files by its own options. One that stands in neither list may do more. */
interface FrontFiles {
  /** Its options that touch no file, and change nothing of what the next program does to files. */
  readonly none: string;
  /** Those whose value is a file it writes. */
  readonly writes?: string;
}
const TIMEOUT: FrontFiles = { none: "-s -k -f -p -v --signal --kill-after --foreground --preserve-status --verbose" };
/** With one of these in front a program does what it does without. */
const TRANSPARENT: ReadonlyMap<string, FrontFiles> = new Map<string, FrontFiles>([
  ["env", { none: "-i -0 -v - -u -C --ignore-environment --null --debug --unset --chdir --block-signal --default-signal --ignore-signal --list-signal-handling" }],
  ["command", { none: "-p -v -V" }],
  ["exec", { none: "-c" }],
  ["nohup", { none: "" }],
  ["setsid", { none: "-c -f -w --ctty --fork --wait" }],
  ["time", { none: "-f -p -l -a -h -v --format --append --portability --verbose", writes: "-o --output" }],
  ["nice", { none: "-n --adjustment" }],
  ["timeout", TIMEOUT],
  ["gtimeout", TIMEOUT],
]);
/** What one program in front touches itself. Of one that is not known here the command as a whole is in doubt. */
function byFront(prefix: PrefixCommand): readonly Touch[] {
  const [front, files] = [FRONTS.get(prefixName(prefix)), TRANSPARENT.get(prefixName(prefix))];
  if (front === undefined || files === undefined) return [];
  const told = toldApart(prefix.arguments, front);
  const { none, writes = "" } = files;
  const isTold = (name: string): boolean => isListed(`${none} ${writes}`, name) || /^-{1,2}\d+$/.test(name);
  return [...each("write", valuesOf(told, writes)), ...(told.unknown.length > 0 || !told.options.every(({ name }) => isTold(name)) ? [MORE] : [])];
}
/** The folders in which a program of a known name is the one that is known. */
const SYSTEM = /^(?:(?:\/usr(?:\/local)?|\/opt\/homebrew)?\/s?bin\/)?[^/]+$/;
/** What says which programs run, where a command looks for files, or what a program does beside what its words say. */
const DECIDES = /^(?:HOME|BIONIC_CLAUDE_HOME|CLAUDE_CONFIG_DIR|PATH|CDPATH|IFS|ENV|BASH_ENV|SHELLOPTS|BASHOPTS|GREP_OPTIONS|(?:LD|DYLD|GIT)_\w*)$/;
const RUNS_TEXT: ReadonlySet<string> = new Set(["eval", "source", "."]);

const redirected = ({ redirections }: ShellCommand): readonly Touch[] =>
  redirections.flatMap(({ does, target }) => (does === "read" ? each("read", [target]) : does === "write" || does === "append" ? each("write", [target]) : []));

function byProgram(command: ShellCommand, told: ReturnType<typeof gitWords>): readonly Touch[] {
  const { program } = command;
  if (program === null) return [];
  if (program.is === "unread") return [{ doubt: program.why, at: program }];
  const { name, words } = doer(command);
  const elsewhere = !SYSTEM.test(program.value) || command.prefixes.some((prefix) => !TRANSPARENT.has(prefixName(prefix)) || !SYSTEM.test(prefix.program.value));
  const unknown: readonly Touch[] = elsewhere ? [{ doubt: "program-not-known" }] : [];
  if (SHELLS.has(name) || RUNS_TEXT.has(name)) return command.runs === null ? [{ doubt: "runs-a-file" }] : unknown;
  if (/^(?:cd|chdir|pushd|popd)$/.test(name)) {
    const named = words.filter((word) => word.is === "unread" || !/^-[LPeq@-]+$/.test(word.value));
    const isTold = name === "popd" || (named.length === 0 && name === "pushd") ? false : named.length < 2 && named.every((word) => word.is === "given" && !/^[-+]/.test(word.value));
    return [...unknown, ...(isTold ? [] : [{ doubt: "folder-not-known" } as const])];
  }
  if (name === "git") return [...byGit(told), ...unknown];
  const known = PROGRAMS.get(name);
  if (known === undefined) return [{ doubt: "program-not-known" }];
  const own = toldApart(words, known);
  const stopping = known.anyOrder === true ? undefined : toldApart(words, known.stopping ?? known, "at-the-first-operand");
  // A long option may be cut short, and one of these may take a file.
  const isCut = (word: string): boolean => /^--\w/.test(word) && `${known.takes} ${known.alone}`.split(" ").some((name) => name.startsWith(word.split("=")[0] ?? ""));
  return [
    ...known.does(own, words, false),
    ...(stopping === undefined || (known.stopping !== undefined && stopping.unknown.length > 0) ? [] : known.does(stopping, words, true)),
    ...(own.unknown.some((word) => known.onlyReads === undefined || isCut(word.value)) ? [MORE] : []),
    ...unknown,
  ];
}

/** What puts a link in place, or may: a copy and a move carry one along. */
const places = (command: ShellCommand): boolean => /^(?:cp|mv|ln)$/.test(doer(command).name);

/** The first command that may meet a link another one put in place: the next one, or any where the order they run in is not that of the text. */
function afterPlacing(commands: readonly RunCommand[]): number {
  const first = commands.findIndex(({ command }) => places(command));
  if (first === -1) return commands.length;
  const at = commands[first]?.command.from ?? 0;
  const piped = commands.reduce((least, { command }) => (command.end === "pipe" ? Math.min(least, command.to) : least), Infinity);
  const anywhere = commands.some(({ command }) => {
    const around: string[] = [];
    for (let { inside } = command; inside !== null; { inside } = inside) around.push(inside.kind, inside.end);
    return places(command)
      ? around.some((one) => one === "loop" || one === "pipe") || command.end === "pipe" || piped <= command.from
      : command.from < at && (command.end === "background" || around.includes("background"));
  });
  return anywhere ? 0 : first + 1;
}

/** Every path the commands of a text would touch. Its doubts are all reasons why there may be more. */
export function filesTouched({ commands, unread }: CommandsRun): FilesTouched {
  const accesses: FileAccess[] = [];
  const doubts: FileDoubt[] = unread.map(({ from, to, why }) => ({ from, to, why }));
  const met = new Set(doubts.map(({ from, to, why }) => `${from} ${to} ${why}`));
  /** Whether it is met for the first time. */
  const isNew = (one: string): boolean => met.size < met.add(one).size;
  const doubt = ({ from, to }: Pick<GivenWord, "from" | "to">, why: FileDoubt["why"]): void => {
    if (isNew(`${from} ${to} ${why}`)) doubts.push({ from, to, why });
  };
  const late = afterPlacing(commands);
  /** A text in quotes that holds a command, which nobody read since no shell was seen to run it. */
  const hidesCommand = commands.some(({ command }) => wordsOf(command).some((word) => /`|\$\(/.test(textOf(word))));
  for (const [at, run] of commands.entries()) {
    // What another machine does to its files is none of this one's, and `ssh` itself is in doubt.
    if (!run.here) continue;
    const { command, where, fronts } = run;
    if (setsUnknown(command) || setBy(command).some((name = "") => DECIDES.test(name))) doubt(command, "changes-what-runs");
    const words = wordsOf(command);
    for (const word of words) if (word.word.holds.some(runsValue)) doubt(word, "known-only-when-run");
    if (hidesCommand && (namesPlace(command) || words.some(({ word }) => word.holds.some(isSum)))) doubt(command, "known-only-when-run");
    const told = gitWords(doer(command).words, where);
    const works = doer(command).name === "git" ? told.where : where;
    const touches: readonly (readonly [Where, Touch])[] = [
      ...redirected(command).map((touch) => [fronts[0] ?? where, touch] as const),
      ...command.prefixes.flatMap((prefix, at) => byFront(prefix).map((touch) => [fronts[at] ?? where, touch] as const)),
      ...byProgram(command, told).map((touch) => [works, touch] as const),
    ];
    for (const [from, touch] of touches) {
      if ("doubt" in touch) {
        doubt(touch.at ?? command, touch.doubt);
        continue;
      }
      const { access, path, whole = false } = touch;
      if (typeof path !== "string" && path.is === "unread") {
        doubt(path, path.why);
        continue;
      }
      const named = typeof path === "string" ? path : path.value;
      if (named === "") continue;
      const paths = pathsOf(from.folders, named);
      if (paths === null) doubt(command, "folder-not-known");
      if (at >= late) doubt(command, "link-may-stand-there");
      for (const one of (paths ?? []).map((each) => ({ access, path: each, whole }))) {
        if (isNew(`${access} ${whole} ${one.path}`)) accesses.push(one);
      }
    }
  }
  return { accesses, doubts };
}
