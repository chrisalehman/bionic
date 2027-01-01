// The figures a person writes in words: a target such as "at most 5 s", and what was measured. A target is read in the spellings a
// design uses, and one that is not plain is never guessed at.

export type Bound = "at most" | "at least" | "under" | "over";
/** How a figure is held to a target. The unit is the word after the number, and empty where there is none. */
export interface Target {
  readonly bound: Bound;
  readonly figure: number;
  readonly unit: string;
}
export type Figure = Omit<Target, "bound">;

/** Small letters, no marks of Markdown, and no comma between thousands. */
const plain = (words: string): string => words.toLowerCase().replace(/[`*]/g, "").replace(/(\d),(?=\d{3}(?!\d))/g, "$1");

const FIGURE = /^(-?\d+(?:\.\d+)?) *([a-z%]*)$/;
/** Null where the words are anything but one number and a unit. */
export function figureIn(words: string): Figure | null {
  const [, figure, unit] = FIGURE.exec(plain(words)) ?? [];
  return figure === undefined || unit === undefined ? null : { figure: Number(figure), unit };
}

/** Each spelling of a bound and the one it is read as. "no more than" goes before "more than", which it holds. */
const SPELLINGS: readonly (readonly [RegExp, Bound])[] = [
  [/(?:no|not) (?:more|higher|greater|longer) than|at or (?:under|below)|up to|<=|≤/g, "at most"],
  [/(?:no|not) (?:less|fewer|lower) than|at or (?:over|above)|>=|≥/g, "at least"],
  [/(?:less|fewer|lower) than|below/g, "under"],
  [/(?:more|higher|greater) than|above/g, "over"],
];
const AFTER_THE_NUMBER = /(-?\d[\d.]*(?: [a-z%]+)?) or (under|less|fewer|lower|over|more|higher)/g;
const STATED = /(at most|at least|under|over) (-?\d+(?:\.\d+)?(?: ?[a-z%]+)?)/g;
/** A "no" or "never" with nothing that ends its clause after it. */
const NEGATED = /(?:^|[^a-z])(?:no|not|never|none|nothing)(?: [^.;:,]*)?$/;

const isBound = (words: string | undefined): words is Bound => words === "at most" || words === "at least" || words === "under" || words === "over";

/** The one target the words state. With two of them, or with one under a "not", what is meant is not known. */
export function targetIn(words: string): Target | "none" | "unclear" {
  const text = SPELLINGS.reduce((read, [spelling, bound]) => read.replace(spelling, bound), plain(words))
    .replace(AFTER_THE_NUMBER, (_, number: string, side: string) => `${/^[omh]/.test(side) ? "at least" : "at most"} ${number}`);
  const found: Target[] = [];
  for (const { 0: whole, 1: bound, 2: number, index } of text.matchAll(STATED)) {
    const before = text.slice(0, index);
    // The end of a longer word, or the beginning of a longer number such as a version's.
    if (/[a-z]$/.test(before) || /^[.,-]?\d/.test(text.slice(index + whole.length))) continue;
    const figure = figureIn(number ?? "");
    if (!isBound(bound) || figure === null || NEGATED.test(before)) return "unclear";
    found.push({ bound, ...figure });
  }
  const [only, another] = found;
  return only === undefined ? "none" : another === undefined ? only : "unclear";
}

/** Whether the words are a target and nothing else. */
const ALONE = /^[a-z<>=≤≥ ]+ -?\d+(?:\.\d+)?(?: ?[a-z%]+)?$/;
export const isTargetAlone = (words: string): boolean => ALONE.test(plain(words));

/** A unit that changes what the number means, so that a target without it is another target. */
const MEASURES = /^(?:ms|s|secs?|seconds?|m|mins?|minutes?|h|hours?|days?|%|percent|[kmg]?i?b|bytes?)$/;
/** What is counted may be left out, as in "at most 3" for "at most 3 files". */
export const isSameTarget = (given: Target, approved: Target): boolean =>
  given.bound === approved.bound && given.figure === approved.figure
  && (given.unit === approved.unit || (given.unit === "" && !MEASURES.test(approved.unit)));

export function meets({ bound, figure }: Target, measured: number): boolean {
  switch (bound) {
    case "at most": return measured <= figure;
    case "at least": return measured >= figure;
    case "under": return measured < figure;
    case "over": return measured > figure;
  }
}
