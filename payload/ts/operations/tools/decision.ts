// What the tools on decisions do: one puts a decision to the principal in the one form every decision has, or puts it again as it was, and
// the others show the decisions of a run and how each stands.
import { consult } from "../../core/consult.ts";
import { type DecisionId, named, type TaskId } from "../../core/ids.ts";
import { isNone, NONE } from "../../core/text/lists.ts";
import { writersAtWork } from "../../domain/admission/slots.ts";
import type { Refusal } from "../../domain/declared.ts";
import { longestLineOf, minutesLeft } from "../../domain/report/forecast.ts";
import { stateOfTask } from "../../domain/report/work.ts";
import type { PutDecision, Putting, RunState } from "../../domain/run/types.ts";
import { APPROVED_AT } from "../../domain/steps/approvals.ts";
import {
  cleanDesignComesFirst, decisionHasANumber, decisionHasItsPrinciple, decisionHasTwoOptions, decisionHasTwoToFourMeasures, decisionHoldsTasksOfThePlan, decisionPutAgainIsAsItWas,
  decisionRestsOnThreeFactsAtMost, decisionSaysWhatChanged, decisionSaysWhichWorkItHolds, decisionWaitsForATypedReply, decisionWasPut, numberOfTheNextDecision, optionAnswersEachMeasure,
  recommendationIsOneOfTheAnswers, rejectedQuestionComesInNewWords, whatAnAnswerMovesIsTold, wordsOfADecisionFitItsFrame,
} from "../../domain/steps/decision-rules.ts";
import { isOver } from "../../domain/steps/questions.ts";
import { type Answer, type DecisionToPut, type GrantOf, type Granted, numbersInADesign } from "../../domain/steps/decisions.ts";
import { decisionIn, isRejected, putAs } from "../../domain/steps/recorded-decisions.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { CHANGED, decisionFrame, decisionInAList, decisionReplyLine } from "../../messages/tell/decision.ts";
import { textIn } from "../../system/files.ts";
import { addAndRead } from "../added.ts";
import { settledEntries } from "../admission.ts";
import { unlessRead } from "../approvals-given.ts";
import { documentToPut } from "../approved-documents.ts";
import { type Called, did, not, openedIn, type Said, type ToolAnswer } from "../caller.ts";
import { againstGranting, causeNamed, digestOfDecision, grantsToKeep, knownOfGrants, type RunOfGrants, runOfGrants, shownChange } from "../decision-grants.ts";
import { tried } from "../kept.ts";
import { addNumbered } from "../numbered.ts";
import { putToPrincipal, questionOfDecision } from "../put-to-principal.ts";
import { runNow } from "../questions.ts";
import { openRunOf, runOf } from "../runs.ts";

// ---- a decision as a call asks for it

/** What one answer grants, as a call says it: a cause by its review, and the release over whatever bad results there are. */
export type AskedGrant<A extends Answer> = { readonly answer: A } & (
  | Extract<Granted, { readonly what: "approval" | "allowance" | "plan" }>
  | { readonly what: "release-over-finding" }
  | { readonly what: "finding"; readonly finding: string; readonly resolution: "fix" | "defer" }
);
interface AskedWords extends Omit<Extract<DecisionToPut, { readonly form: "options" }>, "round" | "form" | "measures" | "options" | "recommends" | "grants"> {
  /** The tasks that wait for it, or `none`. */
  readonly holds: readonly string[];
}
type FormOf<Form extends DecisionToPut["form"]> = Extract<DecisionToPut, { readonly form: Form }>;
export type AskedDecision = AskedWords & (
  | Pick<FormOf<"options">, "form" | "measures" | "options" | "recommends"> & { readonly grants: readonly AskedGrant<number>[] }
  | Pick<FormOf<"yes-or-no">, "form" | "yes" | "no" | "recommends"> & { readonly grants: readonly AskedGrant<"yes" | "no">[] }
);

/** What is put: the decision whole, and what waits for it. */
interface Putable {
  readonly put: DecisionToPut;
  readonly holds: readonly string[];
  /** Whether it is put with the words it had. */
  readonly isAsItWas: boolean;
}

// ---- one is put

const NUMBER = [decisionHasANumber] as const;
const WORDS = [
  wordsOfADecisionFitItsFrame, decisionHasItsPrinciple, decisionHasTwoOptions, decisionHasTwoToFourMeasures, optionAnswersEachMeasure, decisionSaysWhatChanged, decisionRestsOnThreeFactsAtMost, cleanDesignComesFirst,
  recommendationIsOneOfTheAnswers, rejectedQuestionComesInNewWords,
] as const;
const HOLDS = [decisionHoldsTasksOfThePlan, decisionSaysWhichWorkItHolds] as const;
const WAS_PUT = [decisionWasPut] as const;
/** How many letters a line of the frame holds where the project does not say. */
const USUAL_LINE = 160;

/** The open run a decision is of, as its grants are looked at in it. Where its configuration cannot be read, that is said and nothing is done. */
async function runToDecide(called: Called): Promise<{ readonly of: RunOfGrants } | { readonly answer: ToolAnswer }> {
  const own = await openRunOf(called);
  if (!own.ok) return { answer: own.error };
  const of = await runOfGrants(own.value.run, { session: called.caller.session, store: called.store });
  const unread = unlessRead(of.now.under);
  return unread === null ? { of } : { answer: unread };
}
/** How often a decision was put, this time counted. */
const roundOf = (decision: DecisionId, { decisions }: Pick<RunState, "decisions">): number => {
  const before = decisions.get(decision);
  return before?.isAsked === true ? before.earlier.length + 2 : 1;
};

/** `decision` is null for a new one. */
export async function put(decision: DecisionId | null, asked: AskedDecision, called: Called): Promise<ToolAnswer> {
  const wrong = decision === null ? [] : consult(NUMBER, { given: decision }, [], "never");
  if (wrong.length > 0) return not(...wrong);
  const found = await runToDecide(called);
  if ("answer" in found) return found.answer;
  const { of } = found;
  const refused: Said[] = [];
  const grantsOf = async <A extends Answer>(grants: readonly AskedGrant<A>[]): Promise<readonly GrantOf<A>[]> => {
    const all: GrantOf<A>[] = [];
    for (const grant of grants) {
      const { answer } = grant;
      if (grant.what === "release-over-finding") all.push({ what: "release-over", answer });
      else if (grant.what === "finding") {
        const cause = await causeNamed(grant.finding, of);
        if (cause.ok) all.push({ what: "cause", answer, cause: cause.value, resolution: grant.resolution });
        else refused.push(cause.error);
      } else all.push(grant);
    }
    return all;
  };
  const { holds, ...words } = asked;
  const round = decision === null ? 1 : roundOf(decision, of.run);
  const whole: DecisionToPut = words.form === "options" ? { ...words, round, grants: await grantsOf(words.grants) } : { ...words, round, grants: await grantsOf(words.grants) };
  return refused.length > 0 ? not(...refused) : putWhole(decision, { put: whole, holds, isAsItWas: false }, of, called);
}

export async function putAgain(decision: DecisionId, called: Called): Promise<ToolAnswer> {
  const found = await runToDecide(called);
  if ("answer" in found) return found.answer;
  const { of } = found;
  const before = of.run.decisions.get(decision);
  const refused = consult(WAS_PUT, { decision, by: "principal", put: before?.isAsked === true ? putAs(before) : null }, [], "never");
  if (before === undefined || refused.length > 0) return not(...refused);
  const was = decisionIn(before, roundOf(decision, of.run));
  if (was === null || before.whole === null) return not({ message: "decision-cannot-be-put-again", facts: { decision } });
  const change = shownChange(of);
  const again = decisionPutAgainIsAsItWas.decide({ grants: was.grants, isOpen: isOpen(before), planChangeIsShown: change !== null && change === of.planText.digest });
  const changed = CHANGED[again.changed];
  const stays = (grant: DecisionToPut["grants"][number]): boolean => again.grants.includes(grant);
  const same: DecisionToPut = was.form === "options" ? { ...was, changed, grants: was.grants.filter(stays) } : { ...was, changed, grants: was.grants.filter(stays) };
  const { holds } = before.whole;
  return putWhole(decision, { put: same, holds: holds.length === 0 ? [NONE] : holds, isAsItWas: true }, of, called);
}

/** What stands against putting it. Nothing is recorded before all of it was asked. */
async function againstPutting(decision: DecisionId, { put: whole, holds, isAsItWas }: Putable, of: RunOfGrants, working: readonly TaskId[], called: Called): Promise<readonly Refusal[]> {
  const { run, now: { plan, under } } = of;
  const rejected = [...run.decisions.values()].flatMap((one) => [...one.earlier, one].filter(isRejected)).map((one) => ({ decision: one.decision, title: one.question }));
  return [
    ...consult(WORDS, { decision, put: whole, longest: under.configuration.values["decision-line"] ?? USUAL_LINE, isAsItWas, rejected }, openedIn(WORDS, called), "never"),
    ...consult(HOLDS, { decision, holds, tasks: [...plan.tasks.keys()], working }, openedIn(HOLDS, called), "never"),
    ...await againstGranting(decision, whole.grants, of, { ...called, session: called.caller.session }),
  ];
}
/** The tasks an agent that changes files is at work on. */
async function workIn({ run, now: { agents } }: Pick<RunOfGrants, "run" | "now">, { clock, store }: Pick<Called, "clock" | "store">): Promise<readonly TaskId[]> {
  return writersAtWork(run.run, agents, await settledEntries(clock.now(), store)).flatMap(({ task }) => task ?? []);
}

type PutEntry = Extract<RunEntry["entry"], { readonly kind: "decision-put" }>;
/** The decision as the record keeps it: with every word, and with what the principal is shown of each grant. */
function kept(decision: DecisionId, { put: words, holds }: Putable, of: RunOfGrants): PutEntry {
  const { title: question, undoing, undoingWhy, principle, facts, why, changed } = words;
  const common = { holds: isNone(holds) ? [] : holds, undoing, undoingWhy, principle, facts, why, changed };
  return words.form === "options"
    ? {
      kind: "decision-put", decision, question, options: words.options.map(({ text }) => text), recommended: String(words.recommends),
      whole: { ...common, form: "options", measures: words.measures, options: words.options, recommends: words.recommends, grants: grantsToKeep(words.grants, of) },
    }
    : { kind: "decision-put", decision, question, options: [], recommended: words.recommends, whole: { ...common, form: "yes-or-no", yes: words.yes, no: words.no, recommends: words.recommends, grants: grantsToKeep(words.grants, of) } };
}
const isOpen = ({ ruled }: Pick<PutDecision, "ruled">): boolean => ruled === null;
/** The answers a decision is put with, each as the principal gives it. */
const answersTo = ({ options }: Pick<Putting, "options">): readonly string[] => (putAs({ options }).form === "options" ? options.map((_, at) => String(at + 1)) : ["yes", "no"]);

async function putWhole(given: DecisionId | null, asked: Putable, of: RunOfGrants, called: Called): Promise<ToolAnswer> {
  const { run } = of;
  const design = (await documentToPut(APPROVED_AT[2], of.now.under)).stands;
  const elsewhere = design === null ? [] : numbersInADesign(textIn(design.bytes));
  const next = (used: readonly DecisionId[]): number => numberOfTheNextDecision.decide({ used });
  const expected = given ?? named("decision", `D${next([...elsewhere, ...run.decisions.keys()])}`);
  const working = await workIn(of, called);
  const against = await againstPutting(expected, asked, of, working, called);
  if (against.length > 0) return not(...against);

  const notPut = (decision: string, fault: string): ToolAnswer => not({ message: "decision-not-put", facts: { decision, fault } });
  const entry = (decision: DecisionId): PutEntry => kept(decision, asked, of);
  const added = given === null
    ? await addNumbered({ kind: "decision", letter: "D", next, named: (one) => (one.kind === "decision-put" || one.kind === "decision-ruled" ? one.decision : null), entry, elsewhere }, run.run, called)
    : await addAndRead(run, entry(given), called);
  if (!added.ok) return notPut(expected, added.error);
  const decision = typeof added.value === "string" ? added.value : expected;

  const { put: { round, title, grants } } = asked;
  const put = entry(decision);
  const isTyped = decisionWaitsForATypedReply.decide({ grants });
  const answers = answersTo(put);
  const isAlone = ![...run.decisions.values()].some((one) => one.decision !== decision && isOpen(one));
  const shown = await putToPrincipal({
    question: questionOfDecision(decision), about: { is: "decision", decision }, words: decisionInAList({ decision, title }), digest: digestOfDecision(put, round),
    replies: isTyped ? answers.map((answer) => `${decision}: ${answer}`) : [], sentence: put.whole === null ? title : decisionFrame({ decision, round, title, whole: put.whole, ...knownOfGrants(of) }),
    replyLine: decisionReplyLine({ decision, answers, isAlone }),
  }, run.run, called);
  if (!shown.ok) return notPut(decision, shown.error);
  return did(
    { message: "decision-is-put", facts: { decision, round, title } }, ...await movesWith(put, run, working, called),
    ...(isTyped ? [] : [{ message: "decision-to-show-for-a-call", facts: { decision } } as const]), ...shown.value,
  );
}

const MOVES = [whatAnAnswerMovesIsTold] as const;
/** What an answer an hour later moves, by the run with the decision in it. */
async function movesWith({ decision, whole }: PutEntry, { run }: Pick<RunState, "run">, working: readonly TaskId[], called: Called): Promise<readonly Said[]> {
  const { clock, store, caller: { session } } = called;
  const read = await tried((async () => {
    const after = await runOf(run, store);
    if (after === null) throw new Error(`the run ${run} was taken away while it was read`);
    return { after, now: await runNow(after, session, store) };
  })());
  // The decision is put whatever becomes of this reading, and what moves with it is then not known.
  if (!read.ok) return consult(MOVES, { decision, hasTasks: true, waiting: [], ends: [], chain: { is: "not-read" }, working }, [], "never");
  const { after, now: { plan, order: next, isSound, held } } = read.value;
  const holds = held.find(({ wait: { question } }) => question.question === questionOfDecision(decision))?.holds;
  const at = { plan, run: after, next };
  const open = (whole?.holds ?? []).flatMap((id) => [...plan.tasks.keys()].filter((task) => task === id && !isOver(stateOfTask(after, task).is)));
  const line = longestLineOf(at, minutesLeft({ ...at, worked: new Map(), now: clock.now(), reportEvery: new Map() }, null, new Set()));
  return consult(MOVES, {
    decision, hasTasks: plan.tasks.size > 0, waiting: [...new Set([...(holds?.is === "work" ? holds.tasks : []), ...open])], ends: holds?.is === "work" ? holds.ends : [], chain: isSound ? line : { is: "not-read" }, working,
  }, [], "never");
}
