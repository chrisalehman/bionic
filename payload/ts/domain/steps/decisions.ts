// A decision as it is put to the principal and what its answer does: its words, its options, what an answer grants, and which of it stands
// once it was ruled. The same words make the frame the principal reads, so what would break that frame is a fault of the decision.
import { type DecisionId, parseId, type TaskId } from "../../core/ids.ts";
import { isNone } from "../../core/text/lists.ts";
import { RAISED_AT_THE_PROMPT } from "../../formats/documents/head.ts";
import type { AllowanceName } from "../plan/types.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";

/** How a decision is numbered: by the letter and a number from one on. */
const NUMBER = /^D[1-9][0-9]*$/;
export const isDecisionNumber = (name: string): boolean => NUMBER.test(name);

/** Where a design gives a number to a decision of its own: at the end of it, before what it serves, or in front of it, in heavy type. */
const GIVEN_AWAY = /(?:\(|\*\*)(D[1-9][0-9]*)(?=[; ])/g;
/** The numbers of decisions that a design has given away. */
export const numbersInADesign = (design: string): readonly DecisionId[] => [...design.matchAll(GIVEN_AWAY)].flatMap(([, number = ""]) => {
  const id = parseId("decision", number);
  return id.ok ? [id.value] : [];
});

/** What the principal answers: the number of an option, or yes or no. */
export type Answer = number | "yes" | "no";

/** What an answer gives beside the ruling itself, as soon as it is given. */
export type Granted =
  | { readonly what: "approval"; readonly approval: string; readonly words: string }
  | { readonly what: "allowance"; readonly allowance: AllowanceName; readonly to: number }
  /** The change to the plan that the principal was shown. */
  | { readonly what: "plan" }
  /** The release, over the bad results that the decision shows. */
  | { readonly what: "release-over" }
  | { readonly what: "cause"; readonly cause: string; readonly resolution: "fix" | "defer" };
/** What one answer grants. A decision between options is answered by a number, and one that asks yes or no by one of the two. */
export type GrantOf<A extends Answer> = Granted & { readonly answer: A };
export type Grant = GrantOf<Answer>;

export interface PutOption {
  readonly text: string;
  /** It only mends what shows, and leaves the cause. */
  readonly patch: boolean;
  /** One for each measure, in their order. */
  readonly values: readonly string[];
}
interface PutWords {
  readonly title: string;
  /** How often the decision was put, with this time counted. */
  readonly round: number;
  readonly undoing: "easy" | "costly" | "never";
  readonly undoingWhy: string;
  readonly principle: string | null;
  readonly facts: readonly string[];
  readonly why: string;
  /** What changed since it was put before. */
  readonly changed: string | null;
}
/** A decision, whole, as the call that puts it says it. */
export type DecisionToPut = PutWords & (
  | { readonly form: "options"; readonly measures: readonly string[]; readonly options: readonly PutOption[]; readonly recommends: number; readonly grants: readonly GrantOf<number>[] }
  | { readonly form: "yes-or-no"; readonly yes: string; readonly no: string; readonly recommends: "yes" | "no"; readonly grants: readonly GrantOf<"yes" | "no">[] }
);

// ---- the words

/** One piece of words of a decision, and how many letters it may have. */
interface Part {
  readonly part: "title" | "undoing" | "principle" | "fact" | "measure" | "option" | "value" | "yes" | "no" | "why" | "changed";
  /** Which of several it is, from 1 on. 0 where there is but one. */
  readonly at: number;
  /** The option a value is of. 0 for anything else. */
  readonly option: number;
  readonly words: string;
  readonly atMost: number;
}
/** A measure's name stands before each value, and what changed at the end of a line that holds more. */
const MEASURE = 24;
const CHANGED = 60;
/** Every piece of words a decision has, in the order they are read in. `longest` is what a line of the frame holds. */
function partsOf(put: DecisionToPut, longest: number): readonly Part[] {
  const line = (part: Part["part"], words: string | null, atMost = longest): readonly Part[] => (words === null ? [] : [{ part, at: 0, option: 0, words, atMost }]);
  const several = (part: Part["part"], all: readonly string[], option = 0, atMost = longest): readonly Part[] => all.map((words, at) => ({ part, at: at + 1, option, words, atMost }));
  const answers = put.form === "yes-or-no" ? [...line("yes", put.yes), ...line("no", put.no)] : [
    ...several("measure", put.measures, 0, MEASURE), ...several("option", put.options.map(({ text }) => text)),
    ...put.options.flatMap(({ values }, at) => several("value", values, at + 1)),
  ];
  return [...line("title", put.title), ...line("undoing", put.undoingWhy), ...line("principle", put.principle), ...several("fact", isNone(put.facts) ? [] : put.facts), ...answers, ...line("why", put.why), ...line("changed", put.changed, CHANGED)];
}

/** What a program that draws formatted text would take for a mark: one that opens a line, and one that may stand anywhere. */
const OPENS_A_LINE = /^(?:#{1,6}(?: |$)|>|[-+](?: |$)|---|[0-9]{1,9}[.)](?: |$)| )/;
const IN_A_LINE = /[*`~\\]|\]\(|<[A-Za-z!/]/;
const AT_A_WORDS_EDGE = /(?:^|[^\p{L}\p{N}])_|_(?:[^\p{L}\p{N}]|$)/u;
const isMarked = (words: string): boolean => [OPENS_A_LINE, IN_A_LINE, AT_A_WORDS_EDGE].some((mark) => mark.test(words));
/** What the frame itself says before what an answer grants. */
const SAYS_WHAT_IS_GRANTED = /^a yes also grants$/i;

export type WhyNoFit = "not-one-line" | "mark" | "capital" | "name-taken" | "too-long";
export interface NoFit extends Omit<Part, "words"> {
  readonly why: WhyNoFit;
  readonly has: number;
}
/**
 * The first piece of words the frame cannot hold. A decision put again as it was keeps its words: a fact that opens on a capital letter
 * was let through once and is not asked for anew.
 */
export function noFitIn(put: DecisionToPut, { longest, isAsItWas }: { readonly longest: number; readonly isAsItWas: boolean }): NoFit | null {
  for (const { words, ...place } of partsOf(put, longest)) {
    const has = [...words].length;
    const why = ([
      ["not-one-line", /\p{Cc}/u.test(words) || words.trim() === ""], ["mark", isMarked(words)], ["capital", place.part === "fact" && !isAsItWas && /^\p{Lu}/u.test(words)],
      ["name-taken", place.part === "measure" && SAYS_WHAT_IS_GRANTED.test(words)], ["too-long", has > place.atMost],
    ] as const).find(([, isSo]) => isSo);
    if (why !== undefined) return { ...place, has, why: why[0] };
  }
  return null;
}

/** Two titles ask one question where they differ in nothing but blanks and the case of letters. */
export const isSameQuestion = (...titles: readonly [string, string]): boolean => new Set(titles.map((title) => title.replace(/\s/g, "").toLowerCase())).size === 1;

// ---- what an answer grants

/** What the principal says yes to only where the prompt of the call itself showed it: no reply they type can hold all of it. */
const SHOWN_AT_THE_PROMPT: ReadonlySet<Granted["what"]> = new Set<Granted["what"]>(["release-over", "cause"]);
export const needsThePrompt = (grant: Granted): boolean => SHOWN_AT_THE_PROMPT.has(grant.what) || (grant.what === "allowance" && grant.allowance === RAISED_AT_THE_PROMPT);
/** A decision waits for a typed reply only where every answer to it may be given by one. */
export const mayBeTyped = ({ grants }: { readonly grants: readonly Grant[] }): boolean => !grants.some(needsThePrompt);

export const grantedBy = (grants: readonly Grant[], answer: Answer): readonly Grant[] => grants.filter((one) => one.answer === answer);

/** What only one of several answers given together can grant, by its name. What may be granted more than once has none. */
export function onceName(grant: Granted): string | null {
  switch (grant.what) {
    case "plan": case "release-over": return grant.what;
    case "allowance": return grant.allowance === "landing-size" ? grant.allowance : null;
    case "approval": case "cause": return null;
  }
}

// ---- the ruling

/** How a decision was settled: by the principal's answer, by their words that it was asked wrongly, or by the orchestrator, by a rule it names. */
export type Ruling =
  | { readonly by: "principal"; readonly answer: Answer }
  | { readonly by: "principal"; readonly rejects: string }
  | { readonly by: "orchestrator"; readonly rule: string };

/** What a ruling does beside standing in the record. */
export interface RulingDoes {
  /** What may now go on that waited for the decision. Null where nothing may. */
  readonly approves: DecisionId | null;
  /** Whether the principal said no to what waits for it. */
  readonly declines: boolean;
  readonly grants: readonly Grant[];
}
/**
 * A no and a question sent back approve nothing. Neither does a ruling of the orchestrator's own: what waits for the decision waits for
 * the principal's direction. Only the newest time it was put counts, so one that was put again and not yet ruled approves nothing either.
 */
export function whatARulingDoes(decision: DecisionId, ruling: Ruling | null, grants: readonly Grant[]): RulingDoes {
  if (ruling === null || ruling.by === "orchestrator") return { approves: null, declines: false, grants: [] };
  if (!("answer" in ruling) || ruling.answer === "no") return { approves: null, declines: true, grants: [] };
  return { approves: decision, declines: false, grants: grantedBy(grants, ruling.answer) };
}

// ---- what waits for the answer

/** What holds the last task of a plan back longest, as the report of the run works it out. */
export type LongestChain =
  | { readonly is: "chain" | "circle"; readonly tasks: readonly TaskId[] }
  | { readonly is: "not-read" };
export interface WaitingForAnAnswer {
  readonly decision: DecisionId;
  readonly hasTasks: boolean;
  /** The tasks that wait for the decision, those it was put with among them. */
  readonly waiting: readonly TaskId[];
  /** Whether the release or the merge waits for it. Either ends the run, so it stands on the longest chain whatever the tasks do. */
  readonly ends: readonly ("release" | "merge")[];
  readonly chain: LongestChain;
  /** The tasks an agent is at work on. */
  readonly working: readonly TaskId[];
}
/** What an answer given an hour later moves. */
export interface Moves {
  readonly moves: "end" | "starts" | "nothing" | "not-known";
  /** What moves, and what of it stands on the longest chain. */
  readonly onTheChain: readonly string[];
  readonly offTheChain: readonly string[];
  /** The tasks that wait for each other in a circle, where that is why the end is not known. */
  readonly circle: readonly TaskId[];
  readonly working: readonly TaskId[];
}
export function whatAnAnswerMoves({ waiting, ends, chain, working: atWork }: WaitingForAnAnswer): Moves {
  const working = waiting.filter((task) => atWork.includes(task));
  if (chain.is !== "chain") return { moves: "not-known", onTheChain: [], offTheChain: [...ends, ...waiting], circle: chain.is === "circle" ? chain.tasks : [], working };
  const isOn = (task: TaskId): boolean => chain.tasks.includes(task);
  const onTheChain = [...waiting.filter(isOn), ...ends];
  const offTheChain = waiting.filter((task) => !isOn(task));
  return { moves: onTheChain.length > 0 ? "end" : offTheChain.length > 0 ? "starts" : "nothing", onTheChain, offTheChain, circle: [], working };
}

/** How the principal may have said something. */
export type HowSaid = Extract<RunEntry["entry"], { readonly direction: object }>["direction"]["how"];
