// Who asks for a permission, and the places their grant is made of, as the store, the disk and git say it. Each place is given as where it
// really lies, and one that is not there or cannot be found is left out, since a grant only ever narrows by that.
import type { AgentId, SessionId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { climbs } from "../core/text/paths.ts";
import type { JoinedAgentEntry } from "../domain/agents/types.ts";
import { isWorktreeOf } from "../domain/agents/worktrees.ts";
import type { Asker, GrantPlaces } from "../domain/permissions/grants.ts";
import type { permissionRequestCanBeJudged } from "../domain/permissions/requests.ts";
import { COMMANDS, type NotAnswered } from "../system/git.ts";
import { scratchFolder } from "../system/owned.ts";
import { resolved, standing } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { lastOfWorktree } from "./asked.ts";
import { type Checkout, worktreeOf } from "./checkout.ts";
import { askInTime } from "./git-answers.ts";
import { tried } from "./kept.ts";
import { pointedFrom } from "./plan-written.ts";
import type { RunUnderWay } from "./run-read.ts";
import { briefOf } from "./seen.ts";
import { planUnderWay, worktreesOfRun } from "./step-facts.ts";

/** Why nobody can say who asks or what is granted to them. */
export type NotJudged = NonNullable<Parameters<typeof permissionRequestCanBeJudged.decide>[0]>;
/** What a reading gave, or that nothing can be judged without it. */
export async function orNotJudged<T>(because: NotJudged["because"], reading: Promise<T>): Promise<Result<T, NotJudged>> {
  const read = await tried(reading);
  return read.ok ? read : failed({ because, fault: read.error });
}

interface Asking {
  readonly session: SessionId;
  /** Null for the session's main thread. */
  readonly agent: AgentId | null;
  readonly entry: JoinedAgentEntry | null;
  /** The folder the harness gives the asker for passing files. */
  readonly scratch: string | null;
  readonly checkout: Checkout;
  readonly run: () => Promise<RunUnderWay | null>;
  readonly store: Store;
}
export interface FoundAsker {
  readonly asker: Asker;
  readonly places: GrantPlaces;
  /** Why the places of the run the asker works for are not in the grant. Null where they are, and where there is no run. */
  readonly unread: NotJudged | null;
}
export function askerOf(asking: Asking): Promise<Result<FoundAsker, NotJudged>> {
  const own = scratchFolder(asking.session);
  const scratch = placed([asking.scratch, own.ok ? own.value.path : null]);
  return asking.agent === null ? mainThread(asking, scratch) : agentsOwn(asking, asking.agent, scratch);
}

/** Where each of these really lies, without those of which that could not be told. */
const placed = (paths: readonly (string | null)[]): readonly string[] => paths.flatMap((path) => {
  const real = path === null ? null : resolved(path);
  return real?.ok === true ? [real.value] : [];
});

// ---- the session's main thread

async function mainThread({ run, checkout }: Asking, scratch: readonly string[]): Promise<Result<FoundAsker, NotJudged>> {
  const open = await orNotJudged("run-not-read", run());
  if (!open.ok) return open;
  const ofSession = { asker: { is: "session" }, places: { scratch, record: null, run: [] } } as const;
  if (open.value === null) return succeeded({ ...ofSession, unread: null });
  const under = open.value;
  const plan = await orNotJudged("run-not-read", planUnderWay(under));
  if (!plan.ok) return plan;
  // Only its plan says what is the run's, so without one the grant is that of a session that directs none.
  if (plan.value.text === null) return succeeded({ ...ofSession, unread: { because: "run-not-read", fault: under.begun.plan } });
  const { plan: { header: { workingBranch, requirements, design } } } = plan.value;

  const worktrees = await orNotJudged("record-not-read", ofRun(under, checkout));
  if (!worktrees.ok) return worktrees;
  const pointed = [requirements, design].flatMap((pointer) => (pointer === null ? [] : [pointedFrom(pointer, checkout)]));
  const at = await checkedOutAt(workingBranch, checkout);
  const inRun = [...placed([at.ok ? at.value : null]), ...worktrees.value, ...placed([under.begun.plan, ...pointed])];
  return succeeded({ asker: { is: "orchestrator" }, places: { scratch, record: recordOf(under), run: inRun }, unread: at.ok ? null : { because: "run-not-read", fault: at.error.why } });
}
const recordOf = ({ begun }: RunUnderWay): string | null => placed([begun.recordFolder])[0] ?? null;
const ofRun = async (under: RunUnderWay, checkout: Checkout): Promise<readonly string[]> => (await worktreesOfRun(under)).flatMap(({ path }) => worktreeAt(path, checkout) ?? []);
/** The folder in which the run's branch is checked out. Null where it is in none. */
async function checkedOutAt(branch: string | null, { main }: Checkout): Promise<Result<string | null, NotAnswered>> {
  if (branch === null) return succeeded(null);
  const all = await askInTime(COMMANDS.worktrees(main));
  return all.ok ? succeeded(all.value.find((one) => one.branch === branch)?.path ?? null) : all;
}

// ---- an agent

async function agentsOwn(asking: Asking, agent: AgentId, scratch: readonly string[]): Promise<Result<FoundAsker, NotJudged>> {
  const { entry, checkout, store, run } = asking;
  if (entry === null) return failed({ because: "agent-not-recorded", fault: agent });
  const [open, worktree] = [await orNotJudged("run-not-read", run()), await orNotJudged("record-not-read", worktreeFor(entry, checkout, store))];
  if (!worktree.ok) return worktree;
  const asker: Asker = worktree.value === null ? { is: "read-only-agent", report: await reportOf(entry, checkout, store) } : { is: "writing-agent", worktree: worktree.value };
  return succeeded({ asker, places: { scratch, record: open.ok && open.value !== null ? recordOf(open.value) : null, run: [] }, unread: open.ok ? null : open.error });
}

/** The worktree the agent works in, and null where it has none that still stands. */
async function worktreeFor(entry: JoinedAgentEntry, checkout: Checkout, store: Store): Promise<string | null> {
  const id = entry.worktree;
  const last = id === null ? undefined : await lastOfWorktree(id, store);
  return id === null || last === undefined || !isWorktreeOf(entry, { id, agentName: last.agentName }) ? null : worktreeAt(last.path, checkout);
}
/** The worktree of the project's at a path, where it really lies. What came to stand there in its place, a link to a worktree among it, is none. */
function worktreeAt(path: string, checkout: Checkout): string | null {
  const [there, real] = [standing(path), resolved(path)];
  return there.ok && there.value?.isDirectory() === true && real.ok && worktreeOf(real.value, checkout) === real.value ? real.value : null;
}

/** The one file the agent's brief names for what it is to write. A folder is no file, so nothing is granted in it. */
async function reportOf(entry: JoinedAgentEntry, checkout: Checkout, store: Store): Promise<string | null> {
  const artifact = (await briefOf(entry, store))?.artifact ?? null;
  const [file] = artifact === null || "none" in artifact || climbs(artifact.path) ? [] : placed([pointedFrom(artifact.path, checkout)]);
  const there = file === undefined ? null : standing(file);
  return file === undefined || there?.ok !== true || there.value?.isDirectory() === true ? null : file;
}
