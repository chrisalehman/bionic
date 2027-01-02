// A command's text as the shell splits it: its commands in their order, each one's words and redirections, and its comments. It says
// where each stands and what each word holds, and nothing of what a command does. A command may stand in a word of another, and hold
// words of its own, to any depth. What it cannot read it names, and reads on after it, so that nothing of the text is passed over.

/** A text less the quotes and the `\` the shell takes away, and for each character left its place in the text it was read from. */
export interface Read {
  readonly text: string;
  readonly places: readonly number[];
}

/** From one place of a text to another, the last not with it. */
export interface Place {
  readonly from: number;
  readonly to: number;
}

/**
 * What the shell puts something else in the place of as it runs the command: a command's output, a variable's value, what a sum
 * comes to, the files a pattern finds, each of a list in braces, a home folder, an array.
 */
export interface Held extends Place {
  readonly by: "`" | "$(" | "<(" | ">(" | "${" | "$" | "$((" | "*" | "{" | "~" | "=(";
  /** What stands in it, as the shell reads it: between backquotes one level of `\` is gone. */
  readonly read: Read;
  /** Where it is a command: what was read of it. Null where it is none, or stands too deep to be read. */
  readonly commands: Scan | null;
  /** What it holds in its turn, where it is no command. */
  readonly holds: readonly Held[];
}

export interface Word extends Place {
  /** As it was typed, its quotes with it. */
  readonly text: string;
  /**
   * With its quotes taken off, and as another shell would read it: its quotes side by side are one text. What it holds stands here
   * as it was typed, so this is what the command is given only where it holds nothing.
   */
  readonly read: Read;
  readonly holds: readonly Held[];
  /** False where nothing closes a quote or a bracket it opens, so that where it ends is a guess. */
  readonly closed: boolean;
}

const MARKS = ["<", ">", ">>", ">|", "<>", ">&", "<&", "&>", "&>>", "<<", "<<-", "<<<"] as const;

export interface Redirected {
  /** The number in front of it. Null where there is none, or a name stands there. */
  readonly descriptor: number | null;
  /** A name in braces stands in front of it, which the shell gives a number of its own choice: it is no input and no output. */
  readonly named: boolean;
  readonly mark: (typeof MARKS)[number];
  /** The file's name or the descriptor; of a here-document, its lines. */
  readonly target: Word;
}

/** What stands between a command and the next one. */
export type End = "line" | "and" | "or" | "pipe" | "background";

/** What a command stands inside. Two commands stand in the same one where it is the same value. */
export interface Compound extends Place {
  readonly kind: "subshell" | "group" | "branch" | "loop" | "case" | "function";
  readonly end: End;
  /** Those behind it, which hold for every command in it. They stand in the text as a command of their own too, one with no words. */
  readonly redirections: readonly Redirected[];
  readonly inside: Compound | null;
}

/** One simple command. The first line of a loop or a `case` is one too, and so is a test in `[[ ]]` or `(( ))`. */
export interface Command extends Place {
  readonly is: "command";
  /** Empty where it only redirects, as after a `}`. */
  readonly words: readonly Word[];
  readonly redirections: readonly Redirected[];
  /** A `!` stands before it. */
  readonly negated: boolean;
  readonly end: End;
  readonly inside: Compound | null;
}

/** A place that cannot be read. */
export interface Fault extends Place {
  readonly is: "unread";
  readonly why: "never-closed" | "not-understood";
}

export interface Scan {
  readonly commands: readonly (Command | Fault)[];
  /** Each with its `#`. */
  readonly comments: readonly Read[];
}

/** One text in another beyond this is not read. Nobody writes so many, and each costs the program's own stack. */
const DEEPEST = 50;

/** A whole text, each character at its own place. */
export const readOf = (text: string): Read => ({ text, places: Array.from({ length: text.length }, (_, at) => at) });

/** What gives a name its value, at the front of a word. */
export const ASSIGNS = /^([A-Za-z_]\w*)(?:\[[^\]\s]*\])?\+?=/;
const REDIRECTION = /(\d+|\{\w+\})?(<<<|<<-|<<|<>|<&|<|>>|>\||>&|>|&>>|&>)/y;
const VARIABLE = /\$(?:[A-Za-z_]\w*|[\d@*#?$!_-])/y;
const HOME = /~[\w.+-]*/y;
const BLANKS = /(?:[ \t]|\\\n)*/y;
/** One escape of a `$'...'`. */
const ESCAPE = /\\(?:([0-7]{1,3})|x([\da-fA-F]{1,2})|u([\da-fA-F]{1,4})|U([\da-fA-F]{1,8})|c([^])|([^]))/y;
const NAMED: Readonly<Record<string, string>> = { a: "\x07", b: "\b", e: "\x1b", E: "\x1b", f: "\f", n: "\n", r: "\r", t: "\t", v: "\v", "\\": "\\", "'": "'", "\"": "\"", "?": "?" };
/** What the shell never fills in. */
const PLAIN = /[^$`\\]+/y;
/** After a function's name. */
const DEFINES = /\([ \t]*\)/y;
/** What ends a test in `[[ ]]`. */
const TEST_ENDS = /\]\](?=[\s;&|<>()]|$)/y;
/** After `time`, where what it times is no simple command. */
const TIMES_MORE = /(?:[ \t]+-p)?[ \t]*[({!]/y;
/** The shell's own words that open a compound, close one or go on with one, each with what that is. */
const OPENS: Readonly<Record<string, Compound["kind"]>> = { "{": "group", if: "branch", while: "loop", until: "loop" };
const CLOSES: Readonly<Record<string, Compound["kind"]>> = { "}": "group", fi: "branch", done: "loop", esac: "case" };
const GOES_ON: Readonly<Record<string, Compound["kind"]>> = { then: "branch", elif: "branch", else: "branch", do: "loop" };

/** One that is still open: what ends it is known once it is closed. */
interface Open extends Compound {
  end: End;
  redirections: readonly Redirected[];
  readonly inside: Open | null;
  /** Where it begins in the text that is read. */
  readonly begins: number;
  /** How much was read before it. */
  readonly after: number;
  /** Of a `case`: the words of its first line, which the patterns of its arms join, for a command may stand in one. */
  readonly words: Word[];
  /** Of a `case`: the next arm's patterns come now. */
  arms: boolean;
}

/** A redirection whose target may still come: the lines of a here-document follow the line it stands in. */
type Coming = Omit<Redirected, "target"> & { target: Word };
interface Waiting {
  readonly tag: string;
  readonly quoted: boolean;
  readonly tabs: boolean;
  readonly into: Coming;
}

/** Made when it is first asked for. Of many texts in each other, each would else be copied once for each level. */
export function once<Made>(make: () => Made): () => Made {
  let made: { readonly one: Made } | undefined;
  return () => (made ??= { one: make() }).one;
}

/** Where the `)` of each `(` stands, as the bare marks count. */
function pairs(text: string): ReadonlyMap<number, number> {
  const found = new Map<number, number>();
  const open: number[] = [];
  for (let at = 0; at < text.length; at++) {
    if (text[at] === "(") open.push(at);
    else if (text[at] === ")") found.set(open.pop() ?? -1, at);
  }
  return found;
}

/** Reads one text. It goes over it once, from its first character to its last, and `at` is where it stands. */
function reading({ text, places }: Read, level: number): { readonly all: () => Scan; readonly filledLines: () => Pick<Word, "read" | "holds" | "closed"> } {
  let [at, depth] = [0, level];
  /** What nothing closes, or stands too deep, runs to the end of the text, and with it all it stands in. The innermost one is kept. */
  let broken: { readonly from: number; readonly why: Fault["why"] } | undefined;
  let found: (Command | Fault)[] = [];
  let pairOf: ReadonlyMap<number, number> | undefined;

  const ended = (): boolean => at >= text.length;
  const place = (one: number): number => places[one] ?? (places.at(-1) ?? -1) + 1;
  const span = (from: number, to: number): Place => ({ from: place(from), to: to > from ? place(to - 1) + 1 : place(from) });
  const part = (from: number, to: number): Read => ({ text: text.slice(from, to), places: places.slice(from, to) });
  const held = (by: Held["by"], from: number, [first, last]: readonly [number, number], commands: Scan | null, holds: readonly Held[]): Held => {
    const read = once(() => part(first, last));
    return { by, ...span(from, at), get read() { return read(); }, commands, holds };
  };
  const fault = (from: number, to: number, why: Fault["why"]): void => {
    found.push({ is: "unread", ...span(from, to), why });
  };
  const match = (one: RegExp): RegExpExecArray | null => {
    one.lastIndex = at;
    return one.exec(text);
  };
  const blanks = (): void => {
    at += match(BLANKS)?.[0].length ?? 0;
  };
  const lineEnd = (): number => {
    const newline = text.indexOf("\n", at);
    return newline === -1 ? text.length : newline;
  };
  const breaks = (from: number, why: Fault["why"] = "never-closed"): void => {
    broken ??= { from, why };
    at = text.length;
  };
  /** Past what closes the one that began at `from`. */
  const past = (from: number, length = 1): void => {
    if (ended()) breaks(from);
    else at += length;
  };
  /** One level further in, or to the end of the text where that is too deep. */
  const deeper = <Inner>(from: number, read: () => Inner): Inner | null => {
    if (depth >= DEEPEST) {
      breaks(from, "not-understood");
      return null;
    }
    depth += 1;
    const one = read();
    depth -= 1;
    return one;
  };
  /** Past the `))` of the `((` that begins there. Where the two do not close together it is a bracket in a bracket, and there is none. */
  const sumEnd = (first: number): number | undefined => {
    if (text[first] !== "(" || text[first + 1] !== "(") return undefined;
    pairOf ??= pairs(text);
    const last = pairOf.get(first);
    return last !== undefined && pairOf.get(first + 1) === last - 1 ? last + 1 : undefined;
  };
  /** What ends a word: in a test in `[[ ]]` a blank alone does. */
  const ends = (char: string | undefined, test = false): boolean => char !== undefined && (test ? " \t\n" : " \t\n;&|<>()").includes(char);
  /** `<(` and `>(` are part of a word. */
  const joins = (): boolean => (text[at] === "<" || text[at] === ">") && text[at + 1] === "(";
  const begins = (): boolean => !ended() && text[at] !== "#" && (!ends(text[at]) || joins());

  // ---- what stands in a word

  /** The commands of a `$(`, a `<(` or a `>(`, which began at `from`, two characters before. */
  function inBrackets(by: "$(" | "<(" | ">(", from: number): Held {
    const first = at;
    const commands = deeper(from, () => list(from));
    const last = at;
    past(from);
    return held(by, from, [first, last], commands, []);
  }

  function inBackquotes(quoted: boolean): Held {
    const from = at;
    let [inner, where]: [string, number[]] = ["", []];
    const keep = (one: number): void => {
      inner += text[one] ?? "";
      where.push(place(one));
    };
    for (at += 1; !ended() && text[at] !== "`"; at += 1) {
      const next = text[at + 1];
      if (text[at] === "\\" && next !== undefined) {
        if (!(quoted ? "\\$`\"" : "\\$`").includes(next)) keep(at);
        at += 1;
      }
      keep(at);
    }
    past(from);
    const read = { text: inner, places: where };
    return { by: "`", ...span(from, at), read, commands: depth >= DEEPEST ? null : reading(read, depth + 1).all(), holds: [] };
  }

  /** Past a text in single quotes. It gives the place after its last character. */
  function single(): number {
    const close = text.indexOf("'", at + 1);
    if (close === -1) breaks(at);
    else at = close + 1;
    return close === -1 ? text.length : close;
  }

  /** What the shell fills in up to an end, which is a place or a mark. */
  function filledUpTo(end: number | string, quoted: boolean): readonly Held[] {
    const holds: Held[] = [];
    while (!ended() && (typeof end === "number" ? at < end : text[at] !== end)) {
      const [char, from] = [text[at], at];
      const one = filled(quoted);
      if (one !== undefined) holds.push(one);
      else if (char === "\\") at += 2;
      else if (char === "\"") {
        at += 1;
        holds.push(...filledUpTo("\"", true));
        past(from);
      } else if (char === "'" && !quoted) single();
      else {
        // Between double quotes an apostrophe is a quote in some `${ }` and a plain character in others, and shells differ.
        if (end === "}" && (char === "'" || (char === "$" && text[at + 1] === "'"))) fault(at, at + 1, "not-understood");
        at += 1;
      }
    }
    at = typeof end === "number" && broken === undefined ? end : Math.min(at, text.length);
    return holds;
  }

  /** What begins here for the shell to fill in, or nothing. */
  function filled(quoted: boolean): Held | undefined {
    const [from, next] = [at, text[at + 1]];
    if (text[at] === "`") return inBackquotes(quoted);
    if (text[at] !== "$") return undefined;
    const upTo = (by: "${" | "$((", first: number, end: number | string, closing: number): Held => {
      at = first;
      const holds = deeper(from, () => filledUpTo(end, quoted)) ?? [];
      const last = at;
      past(from, closing);
      return held(by, from, [first, last], null, holds);
    };
    if (next === "{") {
      // Newer shells run the commands of a `${ ...; }`.
      if (/[\s|]/.test(text[at + 2] ?? "")) fault(from, from + 2, "not-understood");
      return upTo("${", at + 2, "}", 1);
    }
    if (next === "[") return upTo("$((", at + 2, "]", 1);
    const sum = next === "(" ? sumEnd(at + 1) : undefined;
    if (sum !== undefined) return upTo("$((", at + 3, sum - 2, 2);
    if (next === "(") {
      at += 2;
      return inBrackets("$(", from);
    }
    const name = match(VARIABLE)?.[0];
    if (name === undefined) return undefined;
    at += name.length;
    return held("$", from, [from + 1, at], null, []);
  }

  /** A word, from its first character. */
  function word(test = false): Word {
    const first = at;
    /** What is read of it, piece by piece: a part of the text, or a character written by its name with the place it ends at. */
    const pieces: ([from: number, to: number] | { readonly said: string; readonly at: number })[] = [];
    const holds: Held[] = [];
    const keep = (from: number, to: number): void => {
      const last = pieces.at(-1);
      if (Array.isArray(last) && last[1] === from) last[1] = to;
      else pieces.push([from, to]);
    };
    const pattern = (by: "*" | "{" | "~", from: number, inner: readonly Held[] = []): void => {
      holds.push(held(by, from, [from, at], null, inner));
    };
    /** Between double quotes. */
    const doubled = (): void => {
      const from = at;
      for (at += 1; !ended() && text[at] !== "\""; ) {
        const [start, next] = [at, text[at + 1] ?? ""];
        const one = filled(true);
        if (one !== undefined) {
          holds.push(one);
          if (one.by === "`") keepBackquotes(start);
          else keep(start, at);
        } else if (text[at] !== "\\") {
          at += 1;
          keep(start, at);
        } else {
          at = Math.min(at + 2, text.length);
          if (next === "" || !"\\$`\"\n".includes(next)) keep(start, at);
          else if (next !== "\n") keep(start + 1, at);
        }
      }
      past(from);
    };
    /** What a pair of backquotes between double quotes holds stands as the next shell reads it, without the `\` of a `"`. */
    const keepBackquotes = (from: number): void => {
      for (let one = from; one < at; one += 1) {
        if (text[one] === "\\") {
          if (text[one + 1] !== "\"") keep(one, one + 1);
          one += 1;
        }
        if (one < at) keep(one, one + 1);
      }
    };
    /** Between `$'` and `'`, where a character may be written by its name or its number. */
    const escaped = (): void => {
      const from = at;
      for (at += 2; !ended() && text[at] !== "'"; ) {
        const start = at;
        const one = match(ESCAPE);
        at += one?.[0].length ?? 1;
        if (one === null) {
          keep(start, at);
          continue;
        }
        const [, octal, x, u, U, control, plain = ""] = one;
        const number = octal === undefined ? Number(`0x${x ?? u ?? U ?? ""}`) : Number(`0o${octal}`) & 0xff;
        const named = control === undefined ? NAMED[plain] ?? `\\${plain}` : String.fromCharCode(control.charCodeAt(0) & 0x1f);
        const said = Number.isNaN(number) ? named : number > 0x10ffff ? "\0" : String.fromCodePoint(number);
        // At a character of number 0 the text ends in one shell and not in another.
        if (said === "\0") fault(start, at, "not-understood");
        pieces.push({ said, at: at - 1 });
      }
      past(from);
    };
    /** Where a pattern in `[ ]` begins, and a list in `{ }`, how many of the second are open, and whether it has several parts. */
    let [bracket, brace, braces, several] = [-1, -1, 0, false];
    while (!ended()) {
      const [char, next, start] = [text[at], text[at + 1], at];
      if (joins() && !test) {
        at += 2;
        holds.push(inBrackets(char === "<" ? "<(" : ">(", start));
        keep(start, at);
      } else if (char === "(" && !test && start > first) {
        const array = ASSIGNS.exec(text.slice(first, at))?.[0].length === at - first;
        // A function's name ends here. Else it is an array, or a pattern in brackets.
        if (!array && match(DEFINES) !== null) break;
        if (!array && !"?*+@!".includes(text[at - 1] ?? " ")) fault(at, at + 1, "not-understood");
        at += 1;
        const inner = deeper(start, () => bracketed(start)) ?? [];
        if (array) holds.push(held("=(", start, [start + 1, at], null, inner));
        else pattern("*", start, inner);
        keep(start, at);
      } else if (ends(char, test)) break;
      else if (char === "\\") {
        at = Math.min(at + 2, text.length);
        // With nothing after it, one shell takes it away and another keeps it. A text that is cut at its lines goes on after it.
        if (next !== undefined && next !== "\n") keep(start + 1, at);
      } else if (char === "'") {
        const end = single();
        keep(start + 1, end);
      } else if (char === "$" && next === "'") escaped();
      else if (char === "$" && next === "\"") {
        at += 1;
        doubled();
      } else if (char === "\"") doubled();
      else {
        const one = filled(false);
        if (one !== undefined) holds.push(one);
        else if (char === "~" && (start === first || (/[=:]/.test(text[start - 1] ?? "") && ASSIGNS.test(text.slice(first, start))))) {
          at += match(HOME)?.[0].length ?? 1;
          pattern("~", start);
        } else {
          at += 1;
          if (char === "*" || char === "?") pattern("*", start);
          else if (char === "[" && bracket === -1) bracket = start;
          else if (char === "]" && bracket !== -1) {
            pattern("*", bracket);
            bracket = -1;
          } else if (char === "{") {
            if (braces === 0) [brace, several] = [start, false];
            braces += 1;
          } else if (char === "," || (char === "." && next === ".")) several = true;
          else if (char === "}" && braces > 0) {
            braces -= 1;
            if (braces === 0 && several) pattern("{", brace);
          }
        }
        keep(start, at);
      }
    }
    const read = once(() => ({
      text: pieces.map((one) => (Array.isArray(one) ? text.slice(...one) : one.said)).join(""),
      places: pieces.flatMap((one) => (Array.isArray(one) ? places.slice(...one) : Array.from({ length: one.said.length }, () => place(one.at)))),
    }));
    return { ...span(first, at), text: text.slice(first, at), get read() { return read(); }, holds, closed: broken === undefined };
  }

  /** What an array or a pattern in brackets that began at `from` holds, and past its `)`. */
  function bracketed(from: number): readonly Held[] {
    const holds: Held[] = [];
    for (let open = 1; !ended(); ) {
      if (begins()) holds.push(...word().holds);
      else if (text[at] === "#") at = lineEnd();
      else {
        if (text[at] === "(" || text[at] === ")") open += text[at] === "(" ? 1 : -1;
        at += 1;
        if (open === 0) return holds;
      }
    }
    breaks(from);
    return holds;
  }

  // ---- what stands between words

  /** A redirection, from its number or its mark. The lines of a here-document come after the line's end. */
  function redirection([typed, number, mark]: RegExpExecArray, waiting: Waiting[]): Coming | undefined {
    const from = at;
    at += typed.length;
    blanks();
    if (!begins()) {
      fault(from, at, "not-understood");
      return undefined;
    }
    const into: Coming = { descriptor: number !== undefined && /^\d/.test(number) ? Number(number) : null, named: number?.startsWith("{") === true, mark: MARKS.find((one) => one === mark) ?? "<", target: word() };
    if (mark === "<<" || mark === "<<-") waiting.push({ tag: into.target.read.text, quoted: /['"\\]/.test(into.target.text), tabs: mark === "<<-", into });
    return into;
  }

  /** The lines of a here-document, up to the line that is its tag, or to the end. */
  function lines({ tag, quoted, tabs, into }: Waiting): void {
    const from = at;
    const kept: [number, number][] = [];
    let [last, joined] = [at, false];
    while (!ended()) {
      const end = lineEnd();
      const begin = tabs ? at + (/^\t*/.exec(text.slice(at, end))?.[0].length ?? 0) : at;
      last = at;
      at = Math.min(end + 1, text.length);
      if (!joined && text.slice(begin, end) === tag) break;
      const before = kept.at(-1);
      if (before?.[1] === begin) before[1] = at;
      else kept.push([begin, at]);
      last = at;
      // A `\` at a line's end goes on with the next one, which is then no tag.
      joined = !quoted && (/\\*$/.exec(text.slice(begin, end))?.[0].length ?? 0) % 2 === 1;
    }
    const typed = { text: kept.map(([begin, end]) => text.slice(begin, end)).join(""), places: kept.flatMap(([begin, end]) => places.slice(begin, end)) };
    into.target = { ...span(from, last), text: text.slice(from, last), ...(quoted ? { read: typed, holds: [], closed: true } : reading(typed, depth).filledLines()) };
  }

  /** A whole text that is no command, in which the shell still fills in what it knows. */
  function filledLines(): Pick<Word, "read" | "holds" | "closed"> {
    let [read, where]: [string, number[]] = ["", []];
    const holds: Held[] = [];
    while (!ended()) {
      const [from, next] = [at, text[at + 1]];
      const one = filled(true);
      let start = from;
      if (one !== undefined) holds.push(one);
      else if (text[at] === "\\" && next !== undefined && "\\$`\n".includes(next)) {
        at += 2;
        start += next === "\n" ? 2 : 1;
      } else at += match(PLAIN)?.[0].length ?? 1;
      read += text.slice(start, at);
      for (let next = start; next < at; next++) where.push(place(next));
    }
    return { read: { text: read, places: where }, holds, closed: broken === undefined && found.length === 0 };
  }

  /** Commands, up to the `)` of the `$(` they stand in, which began at `opened`, or to the end. */
  function list(opened?: number): Scan {
    const outer = found;
    const mine: (Command | Fault)[] = (found = []);
    const comments: Read[] = [];
    let waiting: Waiting[] = [];
    let inside: Open | null = null;
    /** What was closed last, until what ends it has come. */
    let closed: Open | null = null;
    /** What begins after this line: a loop or a `case`, whose first line it is. */
    let follows: Open | null = null;
    let [words, redirections, negated, from]: [Word[], Coming[], boolean, number] = [[], [], false, -1];

    const innermost = (): Open | null => inside;
    const isClosed = (): boolean => closed !== null;
    const opening = (kind: Compound["kind"], first: number, head: Word[] = []): Open => ({ kind, ...span(first, at), end: "line", redirections: [], inside, begins: first, after: mine.length, words: head, arms: kind === "case" });
    const bare = (): boolean => words.length === 0 && redirections.length === 0;
    /** The body of a function is one command or one compound, and ends with it. */
    const leaveFunction = (): void => {
      if (inside?.kind === "function") inside = inside.inside;
    };
    /** What was read since the last mark is one command. False where there was nothing. */
    const finish = (end: End): boolean => {
      const any = !bare() || closed !== null;
      if (closed !== null) [closed.end, closed.redirections] = [end, redirections];
      const last = Math.max(...words.map(({ to }) => to), ...redirections.map(({ target }) => target.to));
      if (!bare()) mine.push({ is: "command", from: place(from), to: last, words, redirections, negated, end, inside });
      if (follows !== null) inside = follows;
      else if (!bare()) leaveFunction();
      [words, redirections, negated, from, closed, follows] = [[], [], false, -1, null, null];
      return any;
    };
    const close = (kind: Compound["kind"], first: number): void => {
      finish("line");
      if (inside?.kind !== kind) {
        fault(first, at, "not-understood");
        return;
      }
      // The shell refuses one that holds no command.
      if (kind !== "case" && mine.length === inside.after) fault(inside.begins, at, "not-understood");
      [closed, inside] = [inside, inside.inside];
      leaveFunction();
    };
    /** A mark that ends a command. */
    const mark = (length: number, end: End): void => {
      const [first, any] = [at, finish(end)];
      at += length;
      if (!any) fault(first, at, "not-understood");
    };
    const comment = (): void => {
      const first = at;
      at = lineEnd();
      comments.push(part(first, at));
    };
    /** Blanks, lines' ends and comments, where a command may go on over several lines. */
    const apart = (): void => {
      for (blanks(); text[at] === "\n" || text[at] === "#"; blanks()) {
        if (text[at] === "#") comment();
        else at += 1;
      }
    };
    /** The patterns of one arm of a `case`, and past their `)`. */
    const arm = (here: Open): void => {
      apart();
      const first = at;
      if (text[at] === "(") at += 1;
      for (let more = true; more; ) {
        apart();
        const start = at;
        const one = begins() ? word() : undefined;
        if (one?.text === "esac" && start === first) {
          close("case", first);
          return;
        }
        if (one !== undefined) here.words.push(one);
        blanks();
        more = text[at] === "|";
        if (more) at += 1;
      }
      here.arms = false;
      if (text[at] === ")") at += 1;
      else if (!ended()) fault(first, at, "not-understood");
    };
    /** A sum in `(( ))`, as one word. */
    const summed = (end: number): Word => {
      const first = at;
      at += 2;
      const holds = filledUpTo(end - 2, true);
      const last = at;
      if (broken === undefined) at = end;
      return { ...span(first, at), text: text.slice(first, at), read: part(first, at), holds: [held("$((", first, [first + 2, last], null, holds)], closed: broken === undefined };
    };
    /** A function is defined. Its name may be a program's, so what a later command of that name does is not known. */
    const define = (first: number): void => {
      const named = at;
      blanks();
      const brackets = match(DEFINES)?.[0].length ?? 0;
      at += brackets;
      fault(first, brackets === 0 ? named : at, "not-understood");
      inside = opening("function", first);
      [words, from] = [[], -1];
    };
    /** Takes a word of the shell's own, which means something at the front of a command alone. False where it is none. */
    const own = (one: Word, first: number): boolean => {
      const [goesOn, closes, opens] = [GOES_ON[one.text], CLOSES[one.text], OPENS[one.text]];
      if (goesOn !== undefined) {
        finish("line");
        if (inside?.kind !== goesOn) fault(first, at, "not-understood");
      } else if (closes !== undefined) close(closes, first);
      else if (opens !== undefined) inside = opening(opens, first);
      else if (one.text === "!") negated = !negated;
      else if (one.text === "coproc") fault(first, at, "not-understood");
      else if (one.text === "time") return match(TIMES_MORE) !== null;
      else if (one.text === "function") {
        blanks();
        if (begins()) word();
        define(first);
      } else if (one.text === "case") {
        [words, from] = [[one], first];
        apart();
        if (begins()) words.push(word());
        apart();
        if (!begins() || word().text !== "in") fault(first, at, "not-understood");
        follows = opening("case", first, words);
        finish("line");
      } else if (one.text === "for" || one.text === "select") {
        [words, from, follows] = [[one], first, opening("loop", first)];
        blanks();
        const sum = sumEnd(at);
        if (sum === undefined) return true;
        words.push(summed(sum));
        blanks();
        if (text[at] === ";") at += 1;
        finish("line");
      } else if (one.text === "[[") {
        [words, from] = [[one], first];
        for (apart(); !ended(); apart()) {
          const last = match(TEST_ENDS) !== null;
          words.push(word(!last));
          if (last) return true;
        }
        breaks(first);
      } else return false;
      return true;
    };

    while (!ended()) {
      const [char, next, first, here] = [text[at], text[at + 1], at, innermost()];
      if (here !== null && here.arms) arm(here);
      else if (char === " " || char === "\t") at += 1;
      else if (char === "\\" && (next === "\n" || next === undefined)) at = Math.min(at + 2, text.length);
      else if (char === "#") comment();
      else if (char === "\n") {
        finish("line");
        at += 1;
        for (const one of waiting) lines(one);
        waiting = [];
      } else if (char === ")") {
        if (here?.kind !== "subshell" && opened !== undefined) break;
        finish("line");
        at += 1;
        close("subshell", first);
      } else if (char === ";" && here?.kind === "case" && (next === ";" || next === "&" || next === "|")) {
        finish("line");
        at += next === ";" && text[at + 2] === "&" ? 3 : 2;
        here.arms = true;
      } else if (char === ";") mark(1, "line");
      else if (char === "&" && next !== ">") mark(next === "&" ? 2 : 1, next === "&" ? "and" : "background");
      else if (char === "|") mark(next === "|" || next === "&" ? 2 : 1, next === "|" ? "or" : "pipe");
      else if (char === "(") {
        const sum = bare() && !isClosed() ? sumEnd(at) : undefined;
        if (sum !== undefined) {
          from = at;
          words = [{ ...span(at, at + 2), text: "((", read: part(at, at + 2), holds: [], closed: true }, summed(sum)];
        } else if (words.length === 1 && redirections.length === 0 && match(DEFINES) !== null) define(from);
        else {
          if (finish("line")) fault(first, first + 1, "not-understood");
          at += 1;
          inside = opening("subshell", first);
        }
      } else {
        const redirects = joins() ? null : match(REDIRECTION);
        if (from === -1) from = at;
        if (redirects !== null) {
          const one = redirection(redirects, waiting);
          if (one !== undefined) redirections.push(one);
          continue;
        }
        const front = bare();
        const one = word();
        if (!front || !own(one, first)) {
          if (isClosed()) fault(first, at, "not-understood");
          words.push(one);
        } else if (bare()) from = -1;
      }
    }
    finish("line");
    const left = innermost();
    if (!ended()) {
      if (left !== null) fault(at, at + 1, "not-understood");
    } else if (broken === undefined) {
      const first = opened ?? (left !== null && left.kind !== "function" ? left.begins : waiting.length > 0 ? 0 : undefined);
      if (first !== undefined) breaks(first);
    }
    if (broken !== undefined) fault(broken.from, text.length, broken.why);
    found = outer;
    return { commands: mine.toSorted((one, other) => one.from - other.from), comments };
  }

  return { all: () => list(), filledLines };
}

/** The commands of a text. */
export const commandsOf = (text: Read): Scan => reading(text, 0).all();
