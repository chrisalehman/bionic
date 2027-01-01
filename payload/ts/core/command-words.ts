// The words of a command's text: where each command, each word and each text a word holds begins and ends. A quoted text may
// hold a command whose output is taken, and that command quotes of its own, to any depth.

/** What begins a text inside a word: a quote, or a command or a value the shell puts in its place. */
type Opening = "'" | "$'" | "\"" | "`" | "$(" | "${";

/** A text less the quotes and the `\` the shell takes away, and for each character left its place in the text it was read from. */
export interface Read {
  readonly text: string;
  readonly places: readonly number[];
}

/** What the shell puts a text in the place of, inside a word: a command's output or a variable's value. */
export interface Held {
  readonly by: "`" | "$(" | "${";
  /** As the shell reads it: between backquotes one level of `\` is gone. */
  readonly read: Read;
}

export interface Word {
  readonly from: number;
  readonly to: number;
  /** As it was typed, its quotes with it. */
  readonly text: string;
  /**
   * As the command is given it, and as another shell would read it: its quotes side by side are one text. What it holds stands
   * here as it was typed, so a command in double quotes is held by a word of this text.
   */
  readonly read: Read;
  /** Of what stands outside its quotes. */
  readonly holds: readonly Held[];
}

/** What closes each. A `(` counts only inside a command, where it has a `)` of its own. */
const CLOSES: Readonly<Record<Opening | "(", string>> = { "'": "'", "$'": "'", "\"": "\"", "`": "`", "$(": ")", "${": "}", "(": ")" };
/** Inside these nothing else begins. What stands between backquotes is found first and read after. */
const FLAT: ReadonlySet<string> = new Set(["'", "$'", "`"]);

/** What begins here, inside what was begun before; at the top of a text that is nothing. */
function openingAt(text: string, at: number, inside: Opening | "(" | ""): Opening | "(" | undefined {
  const char = text[at];
  if (char === "`") return char;
  if (char === "$" && (text[at + 1] === "(" || text[at + 1] === "{")) return text[at + 1] === "(" ? "$(" : "${";
  if (inside === "\"") return undefined;
  if (char === "\"") return char;
  if (inside === "${") return undefined;
  if (char === "$" && text[at + 1] === "'") return "$'";
  if (char === "'") return char;
  return char === "(" && inside !== "" ? char : undefined;
}

/** The place of what closes a text that begins at `from`, or the end. It keeps its own list of what is open, so no depth is too much. */
function endOf(text: string, from: number, first: Opening): number {
  const open: (Opening | "(")[] = [first];
  let at = from;
  for (let inside = open.at(-1); inside !== undefined && at < text.length; inside = open.at(-1)) {
    if (text[at] === "\\" && inside !== "'") at += 2;
    else if (text[at] === CLOSES[inside]) {
      open.pop();
      at += open.length === 0 ? 0 : 1;
    } else {
      const next = FLAT.has(inside) ? undefined : openingAt(text, at, inside);
      if (next !== undefined) open.push(next);
      at += next?.length ?? 1;
    }
  }
  return Math.min(at, text.length);
}

/** Takes a text as it is read, piece by piece. */
function reader(typed: string): { readonly keep: (from: number, to: number) => void; readonly bare: (from: number, to: number, marks: string) => void; readonly taken: () => Read } {
  let [text, places]: [string, number[]] = ["", []];
  const keep = (from: number, to: number): void => {
    text += typed.slice(from, to);
    for (let at = from; at < to; at++) places.push(at);
  };
  /** One level of `\` taken away before itself and the marks given. At a line's end the line goes on, and both are gone. */
  const bare = (from: number, to: number, marks: string): void => {
    for (let at = from; at < to; at += typed[at] === "\\" ? 2 : 1) {
      if (typed[at] !== "\\") keep(at, at + 1);
      else if (at + 1 < to && marks.includes(typed[at + 1] ?? "")) keep(typed[at + 1] === "\n" ? at + 2 : at + 1, at + 2);
      else keep(at, Math.min(at + 2, to));
    }
  };
  const taken = (): Read => {
    const read = { text, places };
    [text, places] = ["", []];
    return read;
  };
  return { keep, bare, taken };
}

/** The commands of a text in their order, each as its words. A redirection ends a word and no command. */
export function commandsOf(text: string): readonly (readonly Word[])[] {
  const commands: Word[][] = [[]];
  const { keep, bare, taken } = reader(text);
  const inner = reader(text);
  let holds: Held[] = [];
  let [at, from] = [0, -1];
  const endWord = (): void => {
    if (from !== -1) commands.at(-1)?.push({ from, to: at, text: text.slice(from, at), read: taken(), holds });
    [from, holds] = [-1, []];
  };
  /** Between double quotes a command in `$( )` is read as it stands, and one in backquotes loses only the `\` of a `"`. */
  const quoted = (first: number, to: number): void => {
    let start = first;
    for (let place = first; place < to; ) {
      const opening = openingAt(text, place, "\"");
      if (opening !== "$(" && opening !== "`") {
        place += text[place] === "\\" ? 2 : 1;
        continue;
      }
      const end = Math.min(endOf(text, place + opening.length, opening) + 1, to);
      bare(start, place, "\\$`\"\n");
      if (opening === "$(") keep(place, end);
      else for (let one = place; one < end; one += text[one] === "\\" ? 2 : 1) keep(text[one] === "\\" && text[one + 1] === "\"" ? one + 1 : one, Math.min(one + (text[one] === "\\" ? 2 : 1), end));
      start = place = end;
    }
    bare(start, to, "\\$`\"\n");
  };
  while (at < text.length) {
    const char = text[at] ?? "";
    const redirects = char === "<" || char === ">" || (char === "&" && (text[at - 1] === "<" || text[at - 1] === ">" || text[at + 1] === ">"));
    if (redirects || /[\s;|&()]/.test(char)) {
      endWord();
      if (!redirects && /[\n;|&()]/.test(char)) commands.push([]);
      at += 1;
    } else if (char === "\\") {
      // At a line's end it goes on with the command, and begins no word.
      const goesOn = (text[at + 1] ?? "\n") === "\n";
      if (from === -1 && !goesOn) from = at;
      if (!goesOn) keep(at + 1, at + 2);
      at = Math.min(at + 2, text.length);
    } else {
      if (from === -1) from = at;
      const by = openingAt(text, at, "");
      if (by === undefined || by === "(") {
        keep(at, at + 1);
        at += 1;
        continue;
      }
      const first = at + by.length;
      const to = endOf(text, first, by);
      const end = Math.min(to + 1, text.length);
      if (by === "\"") quoted(first, to);
      else if (by === "'") keep(first, to);
      else if (by === "$'") bare(first, to, "\\'");
      else {
        if (by === "`") inner.bare(first, to, "\\$`");
        else inner.keep(first, to);
        holds.push({ by, read: inner.taken() });
        keep(at, end);
      }
      at = end;
    }
  }
  endWord();
  return commands.filter((words) => words.length > 0);
}
