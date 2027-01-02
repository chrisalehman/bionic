// The settings people write, `<key>: <value>`, each on a line of its own: in the head of a document and in the project's
// configuration. A table declares for each key how its words are read, and the type of what is read follows from it. Of two lines of
// one key the first stands. Words that are none of their setting's leave it without a value and are named as a fault, since what then
// holds is for a rule to say.
import { trimmed } from "../../core/text/blanks.ts";
import { parseSpan } from "../../core/text/span.ts";

/** One setting as its line states it. */
export interface Stated {
  readonly line: number;
  readonly key: string;
  readonly words: string;
}
/** What is wrong with a setting: its key stands on an earlier line too, nothing follows the key, or `part` of the `words` that do is no value of it. */
export type SettingFault = { readonly line: number; readonly key: string } & ({ readonly how: "again" | "no-value" } | { readonly how: "not-a-value"; readonly part: string; readonly words: string });

/** What words say: the value, null where they say none, and each part of them that is no part of a value. */
export interface Says<T> {
  readonly value: T | null;
  readonly wrong: readonly string[];
}
export type Kind<T> = (words: string) => Says<T>;
/** A setting that may be stated on several lines, each with a value of its own. */
export interface EachLine<T> {
  readonly each: Kind<T>;
}
export type Settings = Readonly<Record<string, Kind<unknown> | EachLine<unknown>>>;
/** The values of a table of settings: null where none is stated, or what is stated is no value. */
export type ValuesOf<S extends Settings> = { readonly [Key in keyof S]: S[Key] extends EachLine<infer T> ? readonly T[] : S[Key] extends Kind<infer T> ? T | null : never };

// ---- the kinds of value

const says = <T>(value: T): Says<T> => ({ value, wrong: [] });
const saysNone = (...wrong: readonly string[]): Says<never> => ({ value: null, wrong });

export const anyWords: Kind<string> = says;
export const oneWordOf = <const Word extends string>(words: readonly Word[]): Kind<Word> => (stated) => {
  const word = words.find((one) => one === stated);
  return word === undefined ? saysNone(stated) : says(word);
};
export const trueOrFalse: Kind<boolean> = (words) => (words === "true" ? says(true) : words === "false" ? says(false) : saysNone(words));
/** A number, in the digits the pattern takes. */
export const digits = (taken: RegExp): Kind<number> => (words) => (taken.test(words) ? says(Number(words)) : saysNone(words));
/** A whole number, which a person may write with commas among its digits. */
export const wholeNumber: Kind<number> = (words) => {
  const { value } = digits(/^[0-9]+$/)(words.replaceAll(",", ""));
  return value === null ? saysNone(words) : says(value);
};
/** One span of time, in seconds. */
export const spanOfTime: Kind<number> = (words) => {
  const span = parseSpan(words);
  return span.ok ? says(span.value) : saysNone(words);
};
/** What stands between two parts of a list that has only blanks there. */
export const blanks = /[ \t]/;
/** The parts of a list, each without the blanks about it. An empty part is none. */
export const listed = (words: string, between: RegExp | string = ","): readonly string[] => words.split(between).map(trimmed).filter((part) => part !== "");
export const listBetween = (between: RegExp | string): Kind<readonly string[]> => (words) => says(listed(words, between));
/** Spans of time with blanks between. They stand together or not at all, since each has its place in an order. */
export const spansOfTime: Kind<readonly number[]> = (words) => {
  const spans = listed(words, blanks).map(spanOfTime);
  const wrong = spans.flatMap((span) => span.wrong);
  return wrong.length > 0 ? saysNone(...wrong) : says(spans.flatMap(({ value }) => value ?? []));
};

export const RIGORS = ["single", "double"] as const;
/** When the whole of the tests runs: after so many tasks, at the end alone, or as the word says. */
export const regression: Kind<"yes" | "no" | "end" | number> = (words) => {
  const word = oneWordOf(["yes", "no", "end"])(words);
  return word.value === null ? digits(/^[1-9][0-9]{0,3}$/)(words) : word;
};

// ---- a table of settings read

export interface Settled<Values> {
  readonly values: Values;
  readonly faults: readonly SettingFault[];
}

/** The values of a table's settings from the lines that state them. A key the table does not have gives no value, and is a fault only where it stands again. */
export function settled<const S extends Settings>(settings: S, stated: readonly Stated[]): Settled<ValuesOf<S>>;
export function settled(settings: Settings, stated: readonly Stated[]): Settled<unknown> {
  const faults: SettingFault[] = [];
  const found = new Map<string, unknown[]>();
  for (const { line, key, words } of stated) {
    const setting = Object.hasOwn(settings, key) ? settings[key] : undefined;
    const several = setting !== undefined && "each" in setting;
    const earlier = found.get(key);
    const values = earlier ?? [];
    found.set(key, values);
    if (earlier !== undefined && !several) faults.push({ line, key, how: "again" });
    else if (setting !== undefined && words === "") faults.push({ line, key, how: "no-value" });
    else if (setting !== undefined) {
      const { value, wrong } = several ? setting.each(words) : setting(words);
      if (value !== null) values.push(value);
      for (const part of wrong) faults.push({ line, key, how: "not-a-value", part, words });
    }
  }
  const values = Object.entries(settings).map(([key, setting]) => [key, "each" in setting ? (found.get(key) ?? []) : (found.get(key)?.[0] ?? null)] as const);
  return { values: Object.fromEntries(values), faults };
}
