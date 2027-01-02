// The commits none of bionic's rules was asked about: how one is found once its call is over, and which of them stand in the way of what
// is to be built on a branch. A rule is asked before a call, about the command as it was typed, so another plugin that rewrites the
// command afterwards can have a commit made of which the guardrail knew nothing.
import type { RawText } from "../core/calls.ts";
import type { AgentId, ToolCallId } from "../core/ids.ts";
import { entryOfAgent } from "../domain/agents/entries.ts";
import type { ActiveSession } from "../domain/agents/types.ts";
import { commitWasAskedAbout } from "../domain/landing/change.ts";
import type { RunState } from "../domain/run/types.ts";
import { commitsIn } from "../domain/shell-command/git-commands.ts";
import type { Commit as TypedCommit } from "../domain/shell-command/types.ts";
import { notKept } from "../formats/change.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import { readEnvironment } from "../system/environment.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { readTyped } from "./actions-asked.ts";
import type { Working } from "./apply.ts";
import { type Checkout, checkoutOf, projectHere } from "./checkout.ts";
import { checkoutAt } from "./commits-judged.ts";
import { askOrThrow } from "./git-answers.ts";
import { failsOnUnread, recordAt } from "./kept.ts";
import type { RunUnderWay } from "./run-read.ts";
import { addToRun, openRunOfCall } from "./runs.ts";
import { planUnderWay } from "./step-facts.ts";

/** The tops of the project's checkouts these commits are made in. One whose text does not say where is taken to be made where the shell stands. */
const topsOf = (commits: readonly TypedCommit[], folder: string, checkout: Checkout): readonly string[] =>
  [...new Set(commits.flatMap(({ git: { where } }) => { const at = checkoutAt(where.meant ?? folder, checkout); return at === null ? [] : [at.worktree ?? checkout.main]; }))];

// ---- after a call

interface CallThatRan {
  readonly session: ActiveSession;
  readonly agent: AgentId | null;
  readonly toolCall: ToolCallId;
  readonly folder: string;
  readonly command: RawText;
}
/** Records the head of each checkout of the project in which a call made a commit that none of bionic's rules was asked about. A call outside an open run is held to nothing. */
export async function keepUnadmittedCommits({ session, agent, toolCall, folder, command }: CallThatRan, working: Working): Promise<void> {
  const { store } = working;
  const environment = readEnvironment();
  const commits = commitsIn(readTyped(command, { folder, home: environment.home }).commands);
  if (commits.length === 0) return;
  if (commitWasAskedAbout.decide({ entries: await recordAt(sessionRecord, { session: session.session }, store, failsOnUnread), call: toolCall })) return;
  const run = await openRunOfCall(session, agent === null ? null : entryOfAgent(agent, session.agents.entries.values()), store);
  if (run === null) return;
  for (const top of topsOf(commits, folder, checkoutOf(projectHere(environment)))) {
    const commit = await askOrThrow(COMMANDS.commitAt(top, { name: "HEAD" }));
    const fault = commit === null ? null : notKept(await addToRun(run.run, session.session, { kind: "commit-not-admitted", commit }, working, toolCall));
    if (fault !== null) throw new Error(`the commit no rule was asked about was not recorded: ${fault}`);
  }
}

// ---- before something is built on them

/**
 * Those of these commits that what is checked out at a top holds and another commit, the head of the branch it goes to, does not. With
 * no such head all it holds are given. A commit git no longer knows is held by nothing.
 */
export async function unadmittedCommitsAt(top: string, { unadmittedCommits }: Pick<RunState, "unadmittedCommits">, onto: Commit | null): Promise<readonly Commit[]> {
  const head = unadmittedCommits.length === 0 ? null : await askOrThrow(COMMANDS.commitAt(top, { name: "HEAD" }));
  if (head === null) return [];
  const isHeld = async (commit: Commit, by: Commit): Promise<boolean> => (await askOrThrow(COMMANDS.isHeldBy(top, { commit, by }))) === true;
  const standing = await Promise.all(unadmittedCommits.map(async (commit) => (await isHeld(commit, head)) && !(onto !== null && (await isHeld(commit, onto)))));
  return unadmittedCommits.filter((_, place) => standing[place]);
}
/** Those that stand under the commits a command makes, which the run's working branch does not hold. */
export async function unadmittedUnder(commits: readonly TypedCommit[], { folder, under, checkout }: { readonly folder: string; readonly under: RunUnderWay; readonly checkout: Checkout }): Promise<readonly Commit[]> {
  if (under.run.unadmittedCommits.length === 0) return [];
  const { plan: { header: { workingBranch } } } = await planUnderWay(under);
  const onto = workingBranch === null ? null : await askOrThrow(COMMANDS.commitAt(checkout.main, { name: `refs/heads/${workingBranch}` }));
  return [...new Set((await Promise.all(topsOf(commits, folder, checkout).map((top) => unadmittedCommitsAt(top, under.run, onto)))).flat())];
}
