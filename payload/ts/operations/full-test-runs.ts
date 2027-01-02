// The full test run and the timed tests of a run, for every tool that says what is to be typed next: where the working branch stands now, who
// is at work on it, and the command, or what that waits for.
import { consult } from "../core/consult.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { agentsHeld } from "../domain/agents/entries.ts";
import type { AgentEntry } from "../domain/agents/types.ts";
import { fullTestRunIsDue, fullTestRunIsTold, fullTestRunWaitsForWorkUnderWay } from "../domain/landing/full-test-runs.ts";
import type { Plan } from "../domain/plan/types.ts";
import { type Called, openedIn, type ToolAnswer } from "./caller.ts";
import { type BranchFollowed, followedBranchOf, type RunUnderWay } from "./run-read.ts";
import { otherSessionsOf } from "./sessions.ts";

export interface BranchNow {
  /** The agents of the run, each once, whoever holds them. */
  readonly agents: readonly AgentEntry[];
  /** Or why git could not be asked of it: what has landed, and whether a full test run goes on, is then not known. */
  readonly branch: Result<BranchFollowed, string>;
}
/** The working branch as the session that is asked about follows it. */
export async function branchNow(under: RunUnderWay, plan: Plan): Promise<BranchNow> {
  const { run, session, store } = under;
  let isWhole = true;
  const others = await otherSessionsOf(session.session, store, () => { isWhole = false; });
  const agents = agentsHeld([session, ...others]).flatMap(({ entry }) => (entry.run === run.run ? [entry] : []));
  const seen = await followedBranchOf(under, plan, agents);
  const { underWay } = seen.followed;
  if (typeof underWay !== "boolean") return { agents, branch: failed(underWay.unread) };
  // An agent of a session that cannot be read may be at work.
  const followed = isWhole ? seen.followed : { ...seen.followed, work: null };
  return { agents, branch: succeeded({ ...seen, followed, runs: { ...seen.runs, due: fullTestRunIsDue.decide(followed) } }) };
}

const WAITS = [fullTestRunWaitsForWorkUnderWay] as const;
const TOLD = [fullTestRunIsTold] as const;
/** The command that is to be typed now, or what it waits for. Nothing where none is due. */
export function nextCommand({ runs, followed: { work } }: BranchFollowed, called: Pick<Called, "opened">): { readonly waits: boolean; readonly says: ToolAnswer["says"] } {
  const waits = consult(WAITS, { ...runs, work }, openedIn(WAITS, called), "never");
  return waits.length > 0 ? { waits: true, says: waits } : { waits: false, says: consult(TOLD, runs, [], "never") };
}
