// Which run a session is to take up by a call, by the plan or the handoff page the call names, and what of it is another session's. The
// event before the call and its tool find both here, so that the tool takes up what the principal was asked about.
import { consult } from "../core/consult.ts";
import type { SessionId } from "../core/ids.ts";
import { pathIn } from "../core/text/paths.ts";
import { handoffLeadsToARun } from "../domain/close-out/handoff.ts";
import type { Question, Refusal } from "../domain/declared.ts";
import { movingARunAsks, type ReadingOfRun, runCanBeRead } from "../domain/run/rules.ts";
import type { RunState } from "../domain/run/types.ts";
import { resolved } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import type { Asked } from "./caller.ts";
import { known } from "./checkout.ts";
import { handedPage } from "./handoffs.ts";
import { runOfPlan } from "./runs.ts";

/** What a call names to take a run up by, each null where it names none. */
export interface NamedToTakeUp {
  /** The folder the call is made in, from which a path is taken. */
  readonly folder: string;
  readonly plan: string | null;
  readonly handoff: string | null;
}
export interface TakenUp {
  /** Null where there is none yet, and where one is refused. */
  readonly run: RunState | null;
  readonly refusals: readonly Refusal[];
}
export const NOTHING_TAKEN_UP: TakenUp = { run: null, refusals: [] };

export async function takenUpBy({ folder, plan, handoff }: NamedToTakeUp, store: Store): Promise<TakenUp> {
  if (handoff !== null) {
    const handed = await handedPage(pathIn(folder, handoff), store);
    return "unread" in handed ? notTakenUp(handed.unread) : { run: handed.run, refusals: consult([handoffLeadsToARun] as const, handed.page, [], "never") };
  }
  if (plan === null) return NOTHING_TAKEN_UP;
  const found = await runOfPlan(known(resolved(pathIn(folder, plan))), store);
  return found.is === "not-read" ? notTakenUp(found.reading) : { run: found.is === "read" ? found.run : null, refusals: [] };
}
/** The principal is not asked about a run that cannot be read: the question could not say which session it is taken from. */
const notTakenUp = (reading: ReadingOfRun): TakenUp => ({ run: null, refusals: consult([runCanBeRead] as const, reading, [], "never") });

interface Moving {
  readonly questions: readonly Question[];
  readonly moves: Asked["moves"];
}
/** To take up an open run that another session directs is to move it, and whoever is asked for that is told which session it is taken from. */
export function movingOf(session: SessionId, run: RunState | null): Moving {
  const questions = run === null || run.closed !== null ? [] : consult([movingARunAsks] as const, { session, run }, [], "never");
  return { questions, moves: questions.length === 0 || run === null || run.orchestrator === null ? null : { run: run.run, from: run.orchestrator } };
}
