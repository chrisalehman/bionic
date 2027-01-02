// The commands bionic names to have a project's tests run, for the event before a shell call to know one again. bionic starts none of them:
// one is typed, whole and as it was named, in the folder its files are named from, and what it shows is kept under the worktree it ran in.
import type { RawText } from "../core/calls.ts";
import { parseId, type WorktreeId } from "../core/ids.ts";
import { nameIn } from "../core/text/paths.ts";
import { isBlank } from "../core/text/blanks.ts";
import { commandOfALandingCheck, OF_A_LANDING } from "../domain/landing/check.ts";
import { landingQueueOf } from "../domain/landing/queue.ts";
import { isNamedForTheTimedTests, isOfTheTimedTests } from "../domain/landing/timed-tests.ts";
import { RUNNER } from "../domain/shell-command/kinds.ts";
import type { RunState } from "../domain/run/types.ts";
import type { ConfigurationValues } from "../formats/documents/configuration.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { resolved } from "../system/paths.ts";
import { type Checkout, known, worktreeOf } from "./checkout.ts";
import { ask } from "./git-answers.ts";
import { commandOf } from "./run-read.ts";
import { folderOfOutputs } from "./timed-tests.ts";

/** Where a test run is typed. */
export interface PlaceOfARun {
  /** The top of the checkout. */
  readonly folder: string;
  /** What its runs are kept under. */
  readonly worktree: WorktreeId;
  readonly commit: Commit;
}

/**
 * What the test runs of a checkout are kept under: the worktree's id, and one name for the main checkout, which has none. A worktree whose
 * folder's name is no id is none that bionic made, and shares that name.
 */
export function testRunsKeptUnder(worktree: string | null): WorktreeId {
  const own = worktree === null ? null : parseId("worktree", nameIn(worktree));
  const id = own?.ok === true ? own : parseId("worktree", "main-checkout");
  if (!id.ok) throw new Error("the main checkout has a name that is no id");
  return id.value;
}

/** As a test run keeps it: the commit a checkout is at, and whether it holds no change that is not committed. Null where git did not say both. */
export type StateOfAWorktree = { readonly commit: Commit; readonly clean: boolean } | null;
export async function stateOfAWorktree(top: string, commit: Commit | null): Promise<StateOfAWorktree> {
  const changes = commit === null ? null : await ask(COMMANDS.status(top));
  return commit === null || changes === null ? null : { commit, clean: changes.length === 0 };
}

/** What the named commands begin with that are made of more than one of the project's own. */
const COMPOSED = ["sh -c ", OF_A_LANDING];

interface Typed {
  readonly command: RawText;
  /** The folder the call is made from. */
  readonly folder: string;
  readonly checkout: Checkout;
  readonly settings: Partial<ConfigurationValues>;
  /** The open run the call is made in. It is asked for only where the command could be the check of a landing. */
  readonly run: () => Promise<RunState | null>;
}
/**
 * Where the tests run that a typed command was named for. Null for every other command, and for a named one that is typed elsewhere than at
 * the top of a checkout. Where git does not say, it is none: it runs, how it ended is kept nowhere, and no condition is met by it. git is asked only about a text that could be one, since this is asked before each shell call.
 */
export async function namedTestRun({ command: { raw }, folder, checkout, settings, run }: Typed): Promise<PlaceOfARun | null> {
  if (raw !== RUNNER && !isOfTheTimedTests(raw) && raw !== settings["regression-command"] && !COMPOSED.some((start) => raw.startsWith(start))) return null;
  const at = known(resolved(folder));
  const worktree = worktreeOf(at, checkout);
  if (at !== (worktree ?? known(resolved(checkout.main)))) return null;
  const commit = await ask(COMMANDS.commitAt(at, { name: "HEAD" }));
  if (commit === null) return null;
  const isNamed = (raw.startsWith(OF_A_LANDING) && landingChecks(await run(), settings).includes(raw)) || isNamedForTheTimedTests(raw, { outputs: folderOfOutputs(checkout.main).path, commit }) || raw === (await commandOf(at, commit, settings));
  return isNamed ? { folder: at, worktree: testRunsKeptUnder(worktree), commit } : null;
}

/** That of each landing that was prepared. Where the project has a release check it is a part of the command, and the one that names the command says which. */
function landingChecks(run: RunState | null, settings: Typed["settings"]): readonly string[] {
  const [releaseCheck, command] = [settings["release-check"] ?? null, settings["landing-command"] ?? null];
  if (run === null || (releaseCheck !== null && !isBlank(releaseCheck))) return [];
  return landingQueueOf(run).flatMap(({ prepared }) => (prepared === null ? [] : commandOfALandingCheck.decide({ base: prepared.base, commit: prepared.commit, releaseCheck: null, command }) ?? []));
}
