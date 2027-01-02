// The rules on a decision: how it is put to the principal, which of their typed words answer it, and how it is ruled.
import type { DecisionId, Id, TaskId } from "../../core/ids.ts";
import { numberAfter } from "../../core/numbers.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import type { Digest } from "../../core/text/digest.ts";
import { isNone } from "../../core/text/lists.ts";
import type { CauseState } from "../evidence/reviews.ts";
import { PLAN, RELEASE } from "../plan/steps.ts";
import type { PutDecision } from "../run/types.ts";
import { APPROVED_AT } from "./approvals.ts";
import {
  type Answer, type DecisionToPut, type Grant, type HowSaid, isDecisionNumber, isSameQuestion, mayBeTyped, type Moves, needsThePrompt, type NoFit, noFitIn, onceName, type Ruling, type RulingDoes,
  type WaitingForAnAnswer, whatAnAnswerMoves, whatARulingDoes,
} from "./decisions.ts";
import { isAttendedBy, type PromptInRun, readPrompt, type ShownText, type StartOfProcess, wasShown } from "./principal-directions.ts";
import type { TypedReply } from "./types.ts";

interface Of {
  readonly decision: DecisionId;
}
type Fact = { readonly decision: string };

// ---- what the principal types

export const replyIsShown = chooses({
  name: "reply-is-shown",
  decides: "A question counts as put before the principal once the last message of a turn holds its sentence and, after it, its reply line, each whole and to the letter. Until then no reply to it is read.",
  appliesTo: "turn-end",
  decide: (text: ShownText): boolean => wasShown(text),
});

export const personSitsAtTheProcess = chooses({
  name: "person-sits-at-the-process",
  decides: "A person sits at Claude Code's process where an entry for people started it, it does not say that nobody attends it, and no other session started it. Only there is anything typed taken for the principal's.",
  appliesTo: "prompt",
  decide: (start: StartOfProcess): boolean => isAttendedBy(start),
});

export const promptIsReadAsAReply = chooses({
  name: "prompt-is-read-as-a-reply",
  decides: "A prompt is the principal's reply only where all of it is a reply that a question waits for, in the session that directs the run and at a process a person sits at. The short form counts only where one question alone waits and was put in the turn before. A question that never stood whole in front of them has no reply.",
  appliesTo: "prompt",
  decide: (asked: PromptInRun): TypedReply => readPrompt(asked),
});

export const replyToAQuestionNotShown = tells({
  name: "reply-to-a-question-not-shown",
  decides: "A reply to a question that was put and did not stand whole in front of the principal is not read, and the agent is told how to ask them instead.",
  appliesTo: "prompt",
  decide: (typed: TypedReply): { readonly answer: string } | null => (typed.fits === "reply-not-shown" ? { answer: typed.answer } : null),
});

export const decisionWaitsForATypedReply = chooses({
  name: "decision-waits-for-a-typed-reply",
  decides: "A decision waits for a typed reply unless an answer to it releases over bad results, decides a cause or raises what the run may spend: the principal says yes to those only where the prompt of the call shows them.",
  appliesTo: "tool",
  decide: (put: { readonly grants: readonly Grant[] }): boolean => mayBeTyped(put),
});

// ---- its number

export const decisionHasANumber = refuses({
  name: "decision-has-a-number",
  decides: "A decision goes by the letter D and a number from one on.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ given }: { readonly given: string }): { readonly given: string } | null => (isDecisionNumber(given) ? null : { given }),
});
export const numberOfTheNextDecision = chooses({
  name: "number-of-the-next-decision",
  decides: "A new decision has the number after the highest one in use, those the design has given away among them, so that no number ever means two decisions.",
  appliesTo: "tool",
  decide: ({ used }: { /** Every decision the run's record and its design name. */ readonly used: readonly DecisionId[] }): number => numberAfter("D", used),
});

// ---- its words

type Put = Of & { readonly put: DecisionToPut };

export const wordsOfADecisionFitItsFrame = refuses({
  name: "words-of-a-decision-fit-its-frame",
  decides: "Each piece of a decision is one line of plain words, no longer than its place in the frame, with no mark that a program drawing the frame would take for its own.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, put, longest, isAsItWas }: Put & { /** How many letters a line of the frame holds, by the project's setting. */ readonly longest: number; readonly isAsItWas: boolean }):
    Fact & { readonly [Name in keyof NoFit]: NoFit[Name] } | null => {
    const found = noFitIn(put, { longest, isAsItWas });
    return found === null ? null : { decision, ...found };
  },
});
export const decisionHasItsPrinciple = refuses({
  name: "decision-has-its-principle",
  decides: "A decision that is costly to undo, or cannot be undone, says the principle that decides it.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, put }: Put): Fact | null => (put.undoing !== "easy" && put.principle === null ? { decision } : null),
});
export const decisionHasTwoOptions = refuses({
  name: "decision-has-two-options",
  decides: "A decision between options has at least two.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, put }: Put): Fact & { readonly options: number } | null => (put.form === "options" && put.options.length < 2 ? { decision, options: put.options.length } : null),
});
export const decisionHasTwoToFourMeasures = refuses({
  name: "decision-has-two-to-four-measures",
  decides: "The options of a decision are compared by two to four measures.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, put }: Put): Fact & { readonly measures: number } | null =>
    put.form === "options" && (put.measures.length < 2 || put.measures.length > 4) ? { decision, measures: put.measures.length } : null,
});
export const optionAnswersEachMeasure = refuses({
  name: "option-answers-each-measure",
  decides: "Each option of a decision has one value for each measure, and none beyond.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, put }: Put): Fact & { readonly option: number; readonly values: number; readonly measures: readonly string[] } | null => {
    if (put.form !== "options") return null;
    const at = put.options.findIndex(({ values }) => values.length !== put.measures.length);
    return at < 0 ? null : { decision, option: at + 1, values: put.options[at]?.values.length ?? 0, measures: put.measures };
  },
});
export const decisionSaysWhatChanged = refuses({
  name: "decision-says-what-changed",
  decides: "A decision that is put again says what changed since, and one that is put for the first time has nothing to say there.",
  appliesTo: "tool", override: "allowed", measuredAfresh: ["round"],
  decide: ({ decision, put: { round, changed } }: Put): Fact & { readonly round: number } | null => ((changed === null) === (round > 1) ? { decision, round } : null),
});
export const decisionRestsOnThreeFactsAtMost = refuses({
  name: "decision-rests-on-three-facts-at-most",
  decides: "A decision names the one to three facts that would change its answer, or says that there is none.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, put: { facts } }: Put): Fact & { readonly facts: number } | null => {
    const isSaid = isNone(facts) || (facts.length >= 1 && facts.length <= 3 && !facts.some((one) => isNone([one])));
    return isSaid ? null : { decision, facts: facts.length };
  },
});
export const cleanDesignComesFirst = refuses({
  name: "clean-design-comes-first",
  decides: "An option that only mends what shows is not the first while another mends the cause.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, put }: Put): Fact | null => (put.form === "options" && put.options[0]?.patch === true && put.options.some(({ patch }) => !patch) ? { decision } : null),
});
export const recommendationIsOneOfTheAnswers = refuses({
  name: "recommendation-is-one-of-the-answers",
  decides: "What a decision recommends is the number of one of its options.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, put }: Put): Fact & { readonly recommends: number; readonly options: number } | null =>
    put.form === "yes-or-no" || (put.recommends >= 1 && put.recommends <= put.options.length) ? null : { decision, recommends: put.recommends, options: put.options.length },
});
export const rejectedQuestionComesInNewWords = refuses({
  name: "rejected-question-comes-in-new-words",
  decides: "A question the principal sent back as wrongly asked is not put again in the same words, under whatever number.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ put: { title }, rejected }: Pick<Put, "put"> & { readonly rejected: readonly (Of & { readonly title: string })[] }): { readonly as: string } | null => {
    const same = rejected.find((one) => isSameQuestion(one.title, title));
    return same === undefined ? null : { as: same.decision };
  },
});

// ---- what waits for it

interface Holding extends Of {
  /** The tasks that wait for it, or `none` alone. */
  readonly holds: readonly string[];
}
export const decisionHoldsTasksOfThePlan = refuses({
  name: "decision-holds-tasks-of-the-plan",
  decides: "What a decision is said to hold back are tasks of the plan.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, holds, tasks }: Holding & { readonly tasks: readonly TaskId[] }): Fact & { readonly unknown: readonly string[] } | null => {
    const names: readonly string[] = tasks;
    const unknown = isNone(holds) ? [] : holds.filter((one) => !names.includes(one));
    return unknown.length === 0 ? null : { decision, unknown };
  },
});
export const decisionSaysWhichWorkItHolds = refuses({
  name: "decision-says-which-work-it-holds",
  decides: "While an agent changes files, a decision says which tasks wait for it, or that none does.",
  appliesTo: "tool", override: "allowed", measuredAfresh: ["working"],
  decide: ({ decision, holds, working }: Holding & { /** The tasks an agent that changes files is at work on. */ readonly working: readonly TaskId[] }): Fact & { readonly working: readonly string[] } | null =>
    holds.length === 0 && working.length > 0 ? { decision, working } : null,
});
export const whatAnAnswerMovesIsTold = tells({
  name: "what-an-answer-moves",
  decides: "With a decision it is told what an answer given an hour later would move: the end of the run, the start of some tasks, or nothing.",
  appliesTo: "tool",
  decide: (waiting: WaitingForAnAnswer): Fact & { readonly hasTasks: boolean } & { readonly [Name in keyof Moves]: Moves[Name] } =>
    ({ decision: waiting.decision, hasTasks: waiting.hasTasks, ...whatAnAnswerMoves(waiting) }),
});

// ---- what its answers grant

interface Granting extends Of {
  readonly grants: readonly Grant[];
}
/** These are put to the principal by themselves, each with the document or the version it is of. */
const BY_ITSELF: ReadonlySet<string> = new Set([...Object.values(APPROVED_AT), PLAN, RELEASE]);
export const grantIsOfWhatIsWaitedFor = refuses({
  name: "grant-is-of-what-is-waited-for",
  decides: "An answer may give an approval that a task of the plan waits for, but not one that is put to the principal by itself, nor the answer to another decision.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, grants, waitedFor }: Granting & { readonly waitedFor: readonly string[] }): Fact & { readonly approval: string; readonly why: "by-itself" | "not-waited-for" } | null => {
    for (const grant of grants) {
      if (grant.what !== "approval") continue;
      const { approval } = grant;
      if (BY_ITSELF.has(approval) || isDecisionNumber(approval)) return { decision, approval, why: "by-itself" };
      if (!waitedFor.includes(approval)) return { decision, approval, why: "not-waited-for" };
    }
    return null;
  },
});
export const grantedPlanChangeWasShown = refuses({
  name: "granted-plan-change-was-shown",
  decides: "An answer adopts a change to the plan only where the principal was shown that change and the plan did not change since.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision, grants, shown, now }: Granting & { /** The plan whose change was put to them last. Null where none was. */ readonly shown: Digest | null; readonly now: Digest | null }): Fact | null =>
    grants.some(({ what }) => what === "plan") && (shown === null || shown !== now) ? { decision } : null,
});
/** What is known of a version that is to be released over bad results. */
export interface ResultsOfAVersion {
  readonly head: Id<"commit"> | null;
  /** Null where they could not be read. */
  readonly results: { readonly bad: readonly string[]; readonly missing: readonly string[] } | null;
}
export const releaseOverHasBadResultsToShow = refuses({
  name: "release-over-has-bad-results-to-show",
  decides: "An answer releases over bad results only where there is a version, all its results are there, and one of them is bad: the yes covers what was shown and nothing else.",
  appliesTo: "tool", override: "never", measuredAfresh: ["missing"],
  decide: ({ decision, grants, head, results }: Granting & ResultsOfAVersion):
    Fact & { readonly why: "no-version" | "not-read" | "missing" | "none-bad"; readonly head: string; readonly missing: readonly string[] } | null => {
    if (!grants.some(({ what }) => what === "release-over")) return null;
    const why = head === null ? "no-version" : results === null ? "not-read" : results.missing.length > 0 ? "missing" : results.bad.length === 0 ? "none-bad" : null;
    return why === null ? null : { decision, why, head: head ?? "", missing: results?.missing ?? [] };
  },
});
/** A cause that an answer decides, as it stands now. */
export interface GrantedCause {
  readonly cause: string;
  readonly state: CauseState;
  /** The open decision that asks it. */
  readonly asked: DecisionId | null;
}
export const causeIsCalledOnceAndStands = refuses({
  name: "cause-is-called-once-and-stands",
  decides: "An answer decides a cause only while it stands unfixed and no other open decision asks it, and decides it in one way.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ decision, grants, causes }: Granting & { readonly causes: readonly GrantedCause[] }):
    Fact & { readonly cause: string; readonly why: "asked" | "fixed" | "twice"; /** The other decision, or the answer that decides it twice. */ readonly by: string } | null => {
    const called = grants.filter((one) => one.what === "cause");
    for (const [at, { cause, answer }] of called.entries()) {
      const one = causes.find((each) => each.cause === cause);
      const asked = one?.asked ?? null;
      if (asked !== null && asked !== decision) return { decision, cause, why: "asked", by: asked };
      if (one?.state === "fixed") return { decision, cause, why: "fixed", by: "" };
      if (called.slice(0, at).some((earlier) => earlier.cause === cause && earlier.answer === answer)) return { decision, cause, why: "twice", by: String(answer) };
    }
    return null;
  },
});
export const causeIsCalledBeforeAReleaseOverIt = refuses({
  name: "cause-is-called-before-a-release-over-it",
  decides: "One decision does not both decide a cause and release over bad results: until the cause is decided, what is released over is not known.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision, grants }: Granting): Fact | null => (grants.some(({ what }) => what === "cause") && grants.some(({ what }) => what === "release-over") ? { decision } : null),
});

// ---- putting it again

export interface PutAgain {
  readonly grants: readonly Grant[];
  readonly isOpen: boolean;
  /** Whether a change to the plan stands shown that the plan still reads as. */
  readonly planChangeIsShown: boolean;
}
export const decisionPutAgainIsAsItWas = chooses({
  name: "decision-put-again-is-as-it-was",
  decides: "A decision that is put again is put with every word and grant it had, but the grant of a plan change that is adopted or no longer shown. It says what changed: that its ruling is undone, or nothing.",
  appliesTo: "tool",
  decide: ({ grants, isOpen, planChangeIsShown }: PutAgain): { readonly grants: readonly Grant[]; readonly changed: "ruling-undone" | "nothing" } =>
    ({ grants: grants.filter(({ what }) => what !== "plan" || planChangeIsShown), changed: isOpen ? "nothing" : "ruling-undone" }),
});

// ---- ruling it

/** How a decision was last put. */
export type PutAs = { readonly form: "options"; readonly options: number } | { readonly form: "yes-or-no" };
interface RuledAs extends Of {
  readonly ruling: Ruling;
  /** Null where it was never put. */
  readonly put: PutAs | null;
}

export const decisionWasPut = refuses({
  name: "decision-was-put",
  decides: "Only a decision that was put is answered by the principal, sent back or put again. One the orchestrator takes by itself needs no question before it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision, by, put }: Of & Pick<RuledAs, "put"> & { readonly by: Ruling["by"] }): Fact | null => (put === null && by === "principal" ? { decision } : null),
});
const isAnswerOf = (answer: Answer, put: PutAs): boolean =>
  (put.form === "yes-or-no" ? typeof answer === "string" : typeof answer === "number" && answer >= 1 && answer <= put.options);
export const answerIsOneOfTheDecisions = refuses({
  name: "answer-is-one-of-the-decisions",
  decides: "The answer that is recorded is one the decision was put with: the number of an option it had, or yes or no where it asked for that.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision, ruling, put }: RuledAs): Fact & { readonly answer: string; /** 0 where yes or no is asked. */ readonly options: number } | null =>
    put === null || !("answer" in ruling) || isAnswerOf(ruling.answer, put) ? null : { decision, answer: String(ruling.answer), options: put.form === "options" ? put.options : 0 },
});

export interface RuledAgain extends Of {
  readonly by: Ruling["by"];
  /** The ruling on the decision as it was put last. Null while it is open. */
  readonly ruled: PutDecision["ruled"];
  /** Whether that ruling sent the question back. */
  readonly rejected: boolean;
  /** Whether an open task waits for the principal's own answer. */
  readonly isWaitedFor: boolean;
}
export const rejectedDecisionTakesNoAnswer = refuses({
  name: "rejected-decision-takes-no-answer",
  decides: "A decision the principal sent back is not ruled by anyone until it is put in new words.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision, ruled, rejected }: RuledAgain): Fact | null => (ruled !== null && rejected ? { decision } : null),
});
export const decisionIsRuledOnce = refuses({
  name: "decision-is-ruled-once",
  decides: "A ruling stands until the decision is put again. Only what the orchestrator ruled by itself may still be answered by the principal, while a task waits for their word.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision, by, ruled, rejected, isWaitedFor }: RuledAgain): Fact & { readonly by: Ruling["by"] } | null => {
    if (ruled === null || rejected) return null;
    const first: Ruling["by"] = ruled.direction === null ? "orchestrator" : "principal";
    return first === "orchestrator" && by === "principal" && isWaitedFor ? null : { decision, by: first };
  },
});

export const releaseOverIsOfTheResultsShown = refuses({
  name: "release-over-is-of-the-results-shown",
  decides: "A yes to a release over bad results counts for the version and the results the decision was put with, and for no others.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision, grants, put, now }: Granting & {
    /** Of the version and each bad result, as the decision showed them, and as they are. Null where there was none to take. */
    readonly put: Digest | null; readonly now: Digest | null;
  }): Fact | null => (grants.some(({ what }) => what === "release-over") && (put === null || put !== now) ? { decision } : null),
});
export const grantIsShownAtThePrompt = refuses({
  name: "grant-is-shown-at-the-prompt",
  decides: "An answer that releases over bad results, decides a cause or raises what the run may spend counts only where the principal gave it at the prompt that showed them so.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ decision, grants, how }: Granting & { /** How the principal gave the answer. */ readonly how: HowSaid }): Fact & { readonly grants: readonly string[] } | null => {
    const unseen = how === "permission-prompt" ? [] : grants.filter(needsThePrompt);
    return unseen.length === 0 ? null : { decision, grants: [...new Set(unseen.map(({ what }) => what))] };
  },
});
export const whatARulingDoesIsChosen = chooses({
  name: "what-a-ruling-does",
  decides: "The principal's answer approves what waits for the decision and gives what that answer grants. A no, a question sent back and a ruling of the orchestrator's own give nothing, and putting a decision again takes back what its last answer approved.",
  appliesTo: "tool",
  decide: ({ decision, ruling, grants }: Granting & { /** The ruling since it was put last. */ readonly ruling: Ruling | null }): RulingDoes => whatARulingDoes(decision, ruling, grants),
});

// ---- several at once

interface Round extends Of {
  readonly round: number;
}
const named = (rounds: readonly Round[]): readonly string[] => rounds.map(({ decision, round }) => `${decision}.${round}`).toSorted();
export const everyOpenDecisionIsAnswered = refuses({
  name: "every-open-decision-is-answered",
  decides: "Several decisions answered at once are all that are open, each once and as it was put last, so that no answer goes to a question the principal did not see.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ open, answered }: { readonly open: readonly Round[]; readonly answered: readonly Round[] }): { readonly open: readonly string[]; readonly answered: readonly string[] } | null => {
    const [waits, given] = [named(open), named(answered)];
    return waits.length === given.length && waits.every((one, at) => one === given[at]) ? null : { open: waits, answered: given };
  },
});
export const oneAnswerAloneGrantsIt = refuses({
  name: "one-answer-alone-grants-it",
  decides: "Of several answers given at once, one alone may adopt the plan's change, release over bad results, or say how far a landing may grow.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ answers }: { /** What each answer grants. */ readonly answers: readonly (readonly Grant[])[] }): { readonly grant: string } | null => {
    const names = answers.flatMap((grants) => grants.map(onceName)).filter((name) => name !== null);
    const twice = names.find((name, at) => names.indexOf(name) !== at);
    return twice === undefined ? null : { grant: twice };
  },
});

export const decisionRules = [
  replyIsShown, personSitsAtTheProcess, promptIsReadAsAReply, replyToAQuestionNotShown, decisionWaitsForATypedReply,
  decisionHasANumber, numberOfTheNextDecision, wordsOfADecisionFitItsFrame, decisionHasItsPrinciple, decisionHasTwoOptions, decisionHasTwoToFourMeasures, optionAnswersEachMeasure,
  decisionSaysWhatChanged, decisionRestsOnThreeFactsAtMost, cleanDesignComesFirst, recommendationIsOneOfTheAnswers, rejectedQuestionComesInNewWords,
  decisionHoldsTasksOfThePlan, decisionSaysWhichWorkItHolds, whatAnAnswerMovesIsTold,
  grantIsOfWhatIsWaitedFor, grantedPlanChangeWasShown, releaseOverHasBadResultsToShow, causeIsCalledOnceAndStands, causeIsCalledBeforeAReleaseOverIt, decisionPutAgainIsAsItWas,
  decisionWasPut, answerIsOneOfTheDecisions, rejectedDecisionTakesNoAnswer, decisionIsRuledOnce, releaseOverIsOfTheResultsShown, grantIsShownAtThePrompt, whatARulingDoesIsChosen,
  everyOpenDecisionIsAnswered, oneAnswerAloneGrantsIt,
] as const;
