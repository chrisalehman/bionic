// The open questions of a run, each with what it waits on and what it holds, as the record, the plan, the reviews and git say it now.
// There is no second place that says so: whoever lists, reports or repeats them asks here.
import type { SessionId } from "../core/ids.ts";
import { agentsHeld } from "../domain/agents/entries.ts";
import type { AgentEntry } from "../domain/agents/types.ts";
import type { Plan } from "../domain/plan/types.ts";
import { heldQuestions } from "../domain/report/held.ts";
import { askedQuestions } from "../domain/report/open-questions.ts";
import type { HeldQuestion } from "../domain/report/types.ts";
import type { RunQuestion, RunState } from "../domain/run/types.ts";
import type { Store } from "../system/store.ts";
import { type BranchFollowed, followedBranchOf, mustBeRead, type RunUnderWay, runUnderWay } from "./run-read.ts";
import { otherSessionsOf } from "./sessions.ts";
import { planUnderWay } from "./step-facts.ts";

/** An open run with what its plan, its reviews and git say of it now, and every open question with what it waits on and what it holds. */
export interface RunNow extends BranchFollowed {
  readonly under: RunUnderWay;
  readonly plan: Plan;
  /** False where the plan has a fault. It is then read as far as it is sound. */
  readonly isSound: boolean;
  /** The agents of the run, each once, whoever holds them. */
  readonly agents: readonly AgentEntry[];
  readonly held: readonly HeldQuestion[];
}
/** As a session asks that may direct another run. It throws where the plan is gone: what waits for an answer is then not known. */
export async function runNow(run: RunState, asking: SessionId, store: Store): Promise<RunNow> {
  const under = await runUnderWay(run, asking, store);
  const [{ text, plan, reading }, others] = await Promise.all([planUnderWay(under), otherSessionsOf(asking, store)]);
  if (text === null) throw new Error(`the plan of the run ${run.run} was taken away while it was read`);
  const agents = agentsHeld([under.session, ...others]).map(({ entry }) => entry).filter((entry) => entry.run === run.run);
  const followed = await followedBranchOf(under, plan, agents);
  const { atStart: { approved }, order, reviewed } = followed;
  return { ...followed, under, plan, isSound: reading.valid, agents, held: heldQuestions(askedQuestions({ run, plan, approved, order, reviewed }), { plan, run, next: order }) };
}
/** Every open question of an open run with what it waits on and what it holds. It throws where the configuration cannot be read too. */
export async function questionsNow(run: RunState, asking: SessionId, store: Store): Promise<readonly HeldQuestion[]> {
  if (run.questions.length === 0) return [];
  const { under, held } = await runNow(run, asking, store);
  mustBeRead(under.configuration);
  return held;
}
/** Those of them that wait for the principal now, as the record holds them. */
export async function questionsForThePrincipal(run: RunState, asking: SessionId, store: Store): Promise<readonly RunQuestion[]> {
  const waiting = new Set((await questionsNow(run, asking, store)).flatMap(({ wait }) => (wait.waitsOn === "principal" ? [wait.question.question] : [])));
  return run.questions.filter(({ question }) => waiting.has(question));
}
