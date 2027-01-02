// The runs bionic 2.x left open in the project, gathered for the rules that keep a run from beginning beside one and that tell a session
// of them. What their signs are is for the one file that knows 2.x by name. Nothing of 2.x is written here, or read beyond those signs.
import { consult } from "../core/consult.ts";
import { type Result, succeeded } from "../core/result.ts";
import { nameIn } from "../core/text/paths.ts";
import type { AddedContext, Refusal } from "../domain/declared.ts";
import { earlierRunsAreTold, noRunBesideAnOpenEarlierOne } from "../domain/run/rules.ts";
import type { OwnRun } from "../domain/run/session.ts";
import { runBegun } from "../formats/claims/run-begun.ts";
import { earlierLogIn, earlierRunsIn } from "../system/earlier-version.ts";
import type { Unread } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { type Checkout, checkoutOf, known, projectHere } from "./checkout.ts";
import { idsKept } from "./kept.ts";
import { isPlanOf, recordFolderOf } from "./plan-written.ts";

/** A plan that a run is to begin for, by its path. */
export interface PlanToBegin {
  readonly plan: string;
  /** Whether the principal has it begun here whatever 2.x left. */
  readonly beginAgain: boolean;
}
/** Why no run begins for the plan because of one that 2.x left open. */
export async function heldByAnEarlierRun({ plan, beginAgain }: PlanToBegin, store: Store): Promise<readonly Refusal[]> {
  const checkout = checkoutOf(projectHere());
  const [here, earlier] = await Promise.all([idsKept(runBegun.place, store), leftFor(plan, checkout)]);
  return consult([noRunBesideAnOpenEarlierOne] as const, { plan, isOfProject: isPlanOf(checkout, plan), here, earlier, beginAgain }, [], "never");
}
/** Without a git folder 2.x keeps a run's log in the record folder of its plan, where it lies also once the run has ended. */
async function leftFor(plan: string, { main, gitFolder }: Checkout): Promise<Result<readonly string[], Unread>> {
  if (gitFolder !== null) return earlierRunsIn(gitFolder);
  const folder = recordFolderOf({ main }, plan);
  const log = await earlierLogIn(folder);
  return log.ok ? succeeded(log.value ? [nameIn(folder)] : []) : log;
}

/**
 * What a session is told of them as it opens. It throws where they cannot be read. Without a git folder nothing says which of 2.x's runs
 * have ended, so none is told of there: each is looked for as its plan is named.
 */
export async function toldOfEarlierRuns({ session, runs }: Pick<OwnRun, "session" | "runs">, store: Store): Promise<readonly AddedContext[]> {
  const { gitFolder } = checkoutOf(projectHere());
  const earlier = gitFolder === null ? [] : known(await earlierRunsIn(gitFolder));
  return earlier.length === 0 ? [] : consult([earlierRunsAreTold] as const, { session, runs, here: await idsKept(runBegun.place, store), earlier }, [], "never");
}
