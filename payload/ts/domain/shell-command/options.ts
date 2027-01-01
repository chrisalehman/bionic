// How a program's words are told apart: its options, the values they take, and what it is given beside them.
import type { Argument, GivenWord } from "./types.ts";

/** The options of a program, each list with a blank between two. */
export interface Options {
  /** Those that take a value, in their own word or the next one. */
  readonly takes: string;
  readonly alone: string;
  /** Those that take a value in their own word alone, where they take one at all. */
  readonly attached?: string;
  /** Those whose value is always the next word. What stands behind such a letter in its own word are more options. */
  readonly next?: string;
}

export const isListed = (options: string, one: string): boolean => ` ${options} `.includes(` ${one} `);

/** One option of a word. */
interface Option {
  readonly name: string;
  /** What stands of its value in the same word. Null where nothing does. */
  readonly attached: string | null;
}

/** The options that stand in one word behind its first letter, a `-` or a `+`, and how many words they are: one, and one more for each value in a word behind it. Undefined where nobody knows one of them. */
export function optionsIn(word: string, { takes, alone, attached = "", next = "" }: Options): { readonly options: readonly Option[]; readonly words: number } | undefined {
  if (isListed(takes, word)) return { options: [{ name: word, attached: null }], words: 2 };
  if (isListed(`${alone} ${attached}`, word) || /^-{1,2}\d+$/.test(word)) return { options: [{ name: word, attached: null }], words: 1 };
  if (word.startsWith("--")) {
    const [name = "", ...value] = word.split("=");
    return value.length > 0 && isListed(`${takes} ${alone}`, name) ? { options: [{ name, attached: value.join("=") }], words: 1 } : undefined;
  }
  // Several in one word: the first that takes a value takes the rest of the word, or else the next one.
  const options: Option[] = [];
  let words = 1;
  for (let at = 1; at < word.length; at++) {
    const [name, rest] = [`-${word[at]}`, word.slice(at + 1)];
    if (isListed(`${takes} ${attached}`, name)) return { options: [...options, { name, attached: rest === "" ? null : rest }], words: rest === "" && isListed(takes, name) ? words + 1 : words };
    // What stands after one of these is its own value, as in `xargs -i{}`.
    if (isListed(next, name)) words += 1;
    else if (!isListed(alone, name)) return undefined;
    options.push({ name, attached: null });
  }
  return { options, words };
}

/** A program's words, told apart. */
export interface ToldApart {
  readonly options: readonly { readonly name: string; readonly value: Argument | null }[];
  readonly operands: readonly Argument[];
  /** What looks like an option and is none of the lists. */
  readonly unknown: readonly GivenWord[];
}

/** Tells the words of a program apart. Where its options end at the first operand, all from there on are operands. */
export function toldApart(words: readonly Argument[], known: Options, end: "at-the-first-operand" | "nowhere" = "nowhere"): ToldApart {
  const options: { readonly name: string; readonly value: Argument | null }[] = [];
  const operands: Argument[] = [];
  const unknown: GivenWord[] = [];
  let at = 0;
  for (let one = words[at]; one !== undefined; one = words[at]) {
    at += 1;
    if (one.is === "given" && one.value === "--") break;
    if (one.is === "unread" || !/^-./.test(one.value)) {
      operands.push(one);
      if (end === "at-the-first-operand") break;
      continue;
    }
    const found = optionsIn(one.value, known);
    if (found === undefined) {
      unknown.push(one);
      continue;
    }
    const next = found.words === 2 ? (words[at] ?? null) : null;
    at += found.words - 1;
    for (const { name, attached } of found.options) options.push({ name, value: attached === null ? next : { ...one, value: attached } });
  }
  return { options, operands: [...operands, ...words.slice(at)], unknown };
}
