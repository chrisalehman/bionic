// How a program's words are told apart: its options, the values they take, and what it is given beside them.
import type { Argument, GivenWord, ToldOption } from "./types.ts";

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

const PLACE = { from: 0, to: 0 } as const;
/** A word made of its text alone, which stands at no place of the command's. */
export const written = (value: string): Argument => ({ is: "given", ...PLACE, value, word: { ...PLACE, text: value, read: { text: value, places: [...value].map(() => 0) }, holds: [], closed: true } });

/** What a word is given as. Empty where that is not known. */
export const textOf = (one: Argument | null | undefined): string => (one?.is === "given" ? one.value : "");

/**
 * The options in the word at this place, which opens on a `-` or a `+`, each with its value, and how many words they are with the values
 * that stand in words of their own. Undefined where nobody knows one of them.
 */
export function optionsAt(words: readonly Argument[], at: number, { takes, alone, attached = "", next = "" }: Options): { readonly options: readonly ToldOption[]; readonly words: number } | undefined {
  const one = words[at];
  if (one?.is !== "given") return undefined;
  const { value: word } = one;
  let end = at + 1;
  const behind = (): Argument | null => words[end++] ?? null;
  const own = (value: string): Argument => ({ ...one, value });
  const told = (...options: readonly ToldOption[]): { readonly options: readonly ToldOption[]; readonly words: number } => ({ options, words: end - at });
  if (isListed(`${takes} ${next}`, word)) return told({ name: word, value: behind() });
  if (isListed(`${alone} ${attached}`, word) || /^-{1,2}\d+$/.test(word)) return told({ name: word, value: null });
  if (word.startsWith("--")) {
    const [name = "", ...value] = word.split("=");
    return value.length > 0 && isListed(`${takes} ${alone} ${attached}`, name) ? told({ name, value: own(value.join("=")) }) : undefined;
  }
  // Several in one word: the first that takes a value takes the rest of the word, or else the next one.
  const options: ToldOption[] = [];
  for (let letter = 1; letter < word.length; letter++) {
    const [name, rest] = [`-${word[letter]}`, word.slice(letter + 1)];
    if (isListed(`${takes} ${attached}`, name)) return told(...options, { name, value: rest !== "" ? own(rest) : isListed(takes, name) ? behind() : null });
    const isNext = isListed(next, name);
    if (!isNext && !isListed(alone, name)) return undefined;
    options.push({ name, value: isNext ? behind() : null });
  }
  return told(...options);
}

/** Whether one of these options is told. */
export const has = ({ options }: Pick<ToldApart, "options">, names: string): boolean => options.some(({ name }) => isListed(names, name));
/** The values these options are given, in their order. */
export const valuesOf = ({ options }: Pick<ToldApart, "options">, names: string): readonly Argument[] => options.flatMap(({ name, value }) => (value !== null && isListed(names, name) ? [value] : []));

/** A program's words, told apart. */
export interface ToldApart {
  readonly options: readonly ToldOption[];
  readonly operands: readonly Argument[];
  /** What looks like an option and is none of the lists. */
  readonly unknown: readonly GivenWord[];
}

/** Tells the words of a program apart. Where its options end at the first operand, all from there on are operands. */
export function toldApart(words: readonly Argument[], known: Options, end: "at-the-first-operand" | "nowhere" = "nowhere"): ToldApart {
  const options: ToldOption[] = [];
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
    const found = optionsAt(words, at - 1, known);
    if (found === undefined) {
      unknown.push(one);
      continue;
    }
    at += found.words - 1;
    options.push(...found.options);
  }
  return { options, operands: [...operands, ...words.slice(at)], unknown };
}
