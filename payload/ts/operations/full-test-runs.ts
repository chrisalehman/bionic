// The full test run and the timed tests of a run, for every tool that says what is to be typed next: where the working branch stands now, who
// is at work on it, and the command, or what that waits for.
import { consult } from "../core/consult.ts";
import type { SessionId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { agentsHeld } from "../domain/agents/entries.ts";
import type { AgentEntry, SessionState } from "../domain/agents/types.ts";
import { fullTestRunIsDue, fullTestRunIsTold, fullTestRunWaitsForWorkUnderWay } from "../domain/landing/full-test-runs.ts";
import type { Plan } from "../domain/plan/types.ts";
import { type Called, openedIn, type ToolAnswer } from "./caller.ts";
import { tried } from "./kept.ts";
import { type BranchFollowed, followedBranchOf, type RunUnderWay, runUnderWay } from "./run-read.ts";
import { otherSessionsOf } from "./sessions.ts";

export interface BranchNow {
  /** The agents of the run, each once, whoever holds them. */
  readonly agents: readonly AgentEntry[];
  /** Every session of the project, the one that asks first. */
  readonly sessions: readonly SessionState[];
  /** Those of which not every entry could be read. An agent of theirs may be missing. */
  readonly notRead: ReadonlySet<SessionId>;
  /** Or why it is not known what has landed and whether a full test run goes on: git could not be asked of it, or the session that directs the run cannot be read. */
  readonly branch: Result<BranchFollowed, string>;
  /** The same as far as it is known, for whoever asks neither what has landed nor whether a full test run goes on. */
  readonly seen: BranchFollowed;
}
/**
 * The run as the session follows it that directs it, whoever asks: a run of its tests goes on in that session's turn. One that no session
 * directs is followed by the one that asks.
 */
const asItIsDirected = async (under: RunUnderWay): Promise<RunUnderWay> =>
  (under.run.orchestrator === null || under.run.orchestrator === under.session.session ? under : runUnderWay(under.run, under.run.orchestrator, under.store));
/** The working branch of a run now, and who is at work on it. */
export async function branchNow(under: RunUnderWay, plan: Plan): Promise<BranchNow> {
  const { run, session, store } = under;
  const notRead = new Set<SessionId>();
  const others = await otherSessionsOf(session.session, store, (one) => { notRead.add(one); });
  const sessions = [session, ...others];
  const agents = agentsHeld(sessions).flatMap(({ entry }) => (entry.run === run.run ? [entry] : []));
  const directed = await tried(asItIsDirected(under));
  const found = await followedBranchOf(directed.ok ? directed.value : under, plan, agents);
  // An agent of a session that cannot be read may be at work.
  const followed = { ...found.followed, ...(notRead.size === 0 ? {} : { work: null }), ...(directed.ok ? {} : { underWay: { unread: directed.error } }) };
  const seen = { ...found, followed, runs: { ...found.runs, due: fullTestRunIsDue.decide(followed) } };
  const { underWay } = followed;
  return { agents, sessions, notRead, seen, branch: typeof underWay === "boolean" ? succeeded(seen) : failed(underWay.unread) };
}

const WAITS = [fullTestRunWaitsForWorkUnderWay] as const;
const TOLD = [fullTestRunIsTold] as const;
/** The command that is to be typed now, or what it waits for. Nothing where none is due. */
export function nextCommand({ runs, followed: { work } }: BranchFollowed, called: Pick<Called, "opened">): { readonly waits: boolean; readonly says: ToolAnswer["says"] } {
  const waits = consult(WAITS, { ...runs, work }, openedIn(WAITS, called), "never");
  return waits.length > 0 ? { waits: true, says: waits } : { waits: false, says: consult(TOLD, runs, [], "never") };
}
