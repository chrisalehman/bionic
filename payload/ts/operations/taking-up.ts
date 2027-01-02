// Which run a session is to take up by a call, by the plan or the handoff page the call names, and what of it is another session's. The
// event before the call and its tool find both here, so that the tool takes up what the principal was asked about.
import { consult } from "../core/consult.ts";
import type { SessionId } from "../core/ids.ts";
import { isRooted, pathIn } from "../core/text/paths.ts";
import { handoffLeadsToARun, handoffResumesNothing } from "../domain/close-out/handoff.ts";
import type { AddedContext, Question, Refusal } from "../domain/declared.ts";
import { movingARunAsks, type ReadingOfRun, runCanBeRead } from "../domain/run/rules.ts";
import type { RunState } from "../domain/run/types.ts";
import { resolved, standing } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import type { Asked } from "./caller.ts";
import { checkoutOf, known, projectHere } from "./checkout.ts";
import { heldByAnEarlierRun } from "./earlier-version.ts";
import { handedPage } from "./handoffs.ts";
import { documentsOf } from "./plan-written.ts";
import { runOfPlan } from "./runs.ts";

/** What a call names to take a run up by. The plan and the page are null where it names none. */
export interface NamedToTakeUp {
  /** The folder the call is made in, from which a path is taken. */
  readonly folder: string;
  readonly plan: string | null;
  /** Whether a run begins for the plan although bionic 2.x left one of it open. */
  readonly beginAgain: boolean;
  readonly handoff: string | null;
}
export interface TakenUp {
  /** Null where there is none yet, and where one is refused. */
  readonly run: RunState | null;
  readonly refusals: readonly Refusal[];
  /** Why a page leads to nothing that is to be gone on with. The run is not taken up then, and nothing is refused. */
  readonly told: readonly AddedContext[];
}
export const NOTHING_TAKEN_UP: TakenUp = { run: null, refusals: [], told: [] };

/** The main checkout of the project Claude Code was started in. */
export const mainCheckout = (): string => checkoutOf(projectHere()).main;
/**
 * The file a call names: from the folder the call is made in, and where nothing is there from the folder of the project's documents, as
 * bionic names its documents to Claude. A place that cannot be looked at is not passed over for another.
 */
export function placeNamed({ folder }: Pick<NamedToTakeUp, "folder">, named: string): string {
  const own = pathIn(folder, named);
  const there = standing(own);
  if (isRooted(named) || !there.ok || there.value !== null) return own;
  const document = pathIn(documentsOf({ main: mainCheckout() }), named);
  const other = standing(document);
  return other.ok && other.value === null ? own : document;
}
/** The plan a call names, where its path leads. */
export const planNamed = (from: Pick<NamedToTakeUp, "folder">, plan: string): string => known(resolved(placeNamed(from, plan)));

export async function takenUpBy(named: NamedToTakeUp, store: Store): Promise<TakenUp> {
  const { plan, handoff } = named;
  if (handoff !== null) {
    const handed = await handedPage(placeNamed(named, handoff), store);
    if ("unread" in handed) return notTakenUp(handed.unread);
    return { run: handed.run, refusals: consult([handoffLeadsToARun] as const, handed.page, [], "never"), told: consult([handoffResumesNothing] as const, handed.page, [], "never") };
  }
  if (plan === null) return NOTHING_TAKEN_UP;
  const own = planNamed(named, plan);
  const found = await runOfPlan(own, store);
  if (found.is === "not-read") return notTakenUp(found.reading);
  return found.is === "read" ? { ...NOTHING_TAKEN_UP, run: found.run } : { ...NOTHING_TAKEN_UP, refusals: await heldByAnEarlierRun({ plan: own, beginAgain: named.beginAgain }, store) };
}
/** The principal is not asked about a run that cannot be read: the question could not say which session it is taken from. */
const notTakenUp = (reading: ReadingOfRun): TakenUp => ({ run: null, refusals: consult([runCanBeRead] as const, reading, [], "never"), told: [] });

interface Moving {
  readonly questions: readonly Question[];
  readonly moves: Asked["moves"];
}
/** To take up an open run that another session directs is to move it, and whoever is asked for that is told which session it is taken from. */
export function movingOf(session: SessionId, run: RunState | null): Moving {
  const questions = run === null || run.closed !== null ? [] : consult([movingARunAsks] as const, { session, run }, [], "never");
  return { questions, moves: questions.length === 0 || run === null || run.orchestrator === null ? null : { run: run.run, from: run.orchestrator } };
}
