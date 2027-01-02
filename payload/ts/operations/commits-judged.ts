// What the commits of a shell command are held to before they are made: in which checkout of the project each one lands, of which task it
// then is, and what the step asks that it is held to.
import { consult } from "../core/consult.ts";
import { parseId } from "../core/ids.ts";
import { nameIn, pathIn } from "../core/text/paths.ts";
import type { AddedContext, Refusal } from "../domain/declared.ts";
import { readHeader } from "../domain/plan/header.ts";
import type { PlanHeader, Task } from "../domain/plan/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import type { Commit } from "../domain/shell-command/types.ts";
import { commitLandsWhereItCanBeTold, conditionRules, type PlaceOfACommit, releaseGoesWhereItsEpicDoes, stepOfACommit, taskOfACommitIsNotAhead } from "../domain/steps/condition-rules.ts";
import { worktreeOwner } from "../formats/records/worktree-owner.ts";
import { repositoryOver, resolved } from "../system/paths.ts";
import { type Checkout, known, worktreeOf } from "./checkout.ts";
import { failsOnUnread, recordAt } from "./kept.ts";
import { loadedTextGrownBy } from "./loaded-text.ts";
import { documentAt, documentsOf } from "./plan-written.ts";
import type { RunUnderWay } from "./run-read.ts";
import { planUnderWay, stepFacts } from "./step-facts.ts";

export const COMMIT_RULES = [commitLandsWhereItCanBeTold, taskOfACommitIsNotAhead, ...conditionRules];
const PLACE = [commitLandsWhereItCanBeTold] as const;
const AHEAD = [taskOfACommitIsNotAhead] as const;
const EPIC = [releaseGoesWhereItsEpicDoes] as const;

/** A checkout of the project. The worktree is null for the main one. */
export interface InProject {
  readonly worktree: string | null;
}
/** The checkout a folder lies in. Null for one of any other repository, which may stand inside the project's folder. */
export function checkoutAt(folder: string, checkout: Checkout): InProject | null {
  const at = known(resolved(folder));
  const [top, worktree] = [known(repositoryOver(at)), worktreeOf(at, checkout)];
  return top === (worktree ?? checkout.main) ? { worktree } : null;
}

export interface JudgedCommits {
  readonly refusals: readonly Refusal[];
  readonly context: readonly AddedContext[];
  /** Whether one of them is made in the project. */
  readonly inProject: boolean;
}
/** Those made in one checkout are judged as the last of them, with all that was put into any. */
export async function commitsJudged(commits: readonly Commit[], under: RunUnderWay, checkout: Checkout): Promise<JudgedCommits> {
  const placed = commits.map((commit, place) => ({ commit, at: placeOf(commit, { opensOthers: place === 0 && commits.length > 1 }, checkout) }));
  const untold = placed.flatMap(({ at }) => (typeof at === "string" && at !== "elsewhere" ? [at] : []))[0];
  if (untold !== undefined) return { refusals: consult(PLACE, untold, [], "never"), context: [], inProject: true };

  const inside = placed.flatMap(({ commit, at }) => (typeof at === "string" ? [] : [{ commit, worktree: at.worktree }]));
  for (const worktree of new Set(inside.map((one) => one.worktree))) {
    const own = inside.filter((one) => one.worktree === worktree).map(({ commit }) => commit);
    const [last] = own.slice(-1);
    if (last === undefined) continue;
    const judged = await judgedAt(worktree, { ...last, stages: own.flatMap(({ stages }) => stages) }, under);
    if (judged.refusals.length > 0 || worktree === inside.at(-1)?.worktree) return { ...judged, inProject: true };
  }
  return { refusals: [], context: [], inProject: false };
}

/**
 * Where a commit is made, or why nobody can tell. One that is typed in the project is the project's, whatever repository its words name. One
 * of another repository is free only where that is sure, and where no further commit follows it, which would hide behind it.
 */
function placeOf({ git: { where, repositoryNamed } }: Commit, { opensOthers }: { readonly opensOthers: boolean }, checkout: Checkout): InProject | Exclude<PlaceOfACommit, "known"> | "elsewhere" {
  if (where.meant === null) return "move-not-followed";
  const at = checkoutAt(where.meant, checkout);
  if (at !== null) return at;
  return !repositoryNamed && !opensOthers && where.folders?.every((folder) => checkoutAt(folder, checkout) === null) === true ? "elsewhere" : "outside-not-placed";
}

async function judgedAt(worktree: string | null, commit: Commit, under: RunUnderWay): Promise<Omit<JudgedCommits, "inProject">> {
  const { run, begun } = under;
  const { plan: { tasks, header } } = await planUnderWay(under);
  const task = worktree === null ? null : await taskOf(worktree, under, tasks);
  const placed = { step: run.step, tasks: task === null ? [] : [{ id: task.id, step: task.step, kind: task.kind, is: stateOfTask(run, task.id).is }] };
  const { heldTo } = stepOfACommit.decide(placed);
  if (heldTo === null) return { refusals: consult(AHEAD, placed, [], "never"), context: [] };

  const grown = await loadedTextGrownBy(commit, { ofTask: task !== null });
  const asked = { step: heldTo, before: "commit" } as const;
  const facts = await stepFacts({ ...under, ...asked, commit: { grown, task: task?.id ?? null } });
  return {
    refusals: consult(conditionRules, facts, [], "never"),
    context: consult(EPIC, { ...asked, own: header.integrationBranch, ofTheEpic: await branchOfTheEpic(header, begun.project) }, [], "never"),
  };
}

/** The task of the run a worktree was made for, by its record. Null where it was made for none that the plan has. */
async function taskOf(worktree: string, { run, store }: RunUnderWay, tasks: ReadonlyMap<Task["id"], Task>): Promise<Task | null> {
  const id = parseId("worktree", nameIn(worktree));
  const last = id.ok ? (await recordAt(worktreeOwner, { worktree: id.value }, store, failsOnUnread)).at(-1) : undefined;
  return last?.run !== run.run || last.task === null ? null : tasks.get(last.task) ?? null;
}

/** The branch the plan of the epic merges its releases into. */
async function branchOfTheEpic({ epic }: PlanHeader, main: string): Promise<string | null> {
  const document = epic === null ? null : await documentAt(pathIn(documentsOf({ main }), `plans/${nameIn(epic)}/epic.plan.md`));
  return document === null ? null : readHeader(document).header.integrationBranch;
}
