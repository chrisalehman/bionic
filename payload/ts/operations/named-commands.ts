// The commands bionic names to have a project's tests run, for the event before a shell call to know one again. bionic starts none of them:
// one is typed, whole and as it was named, in the folder its files are named from, and what it shows is kept under the worktree it ran in.
import type { RawText } from "../core/calls.ts";
import { parseId, type WorktreeId } from "../core/ids.ts";
import { nameIn } from "../core/text/paths.ts";
import { isBlank } from "../core/text/blanks.ts";
import { commandOfALandingCheck, OF_A_LANDING } from "../domain/landing/check.ts";
import { landingQueueOf } from "../domain/landing/queue.ts";
import { TIMED } from "../domain/landing/timed-tests.ts";
import { RUNNER } from "../domain/shell-command/kinds.ts";
import type { ConfigurationValues } from "../formats/documents/configuration.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { resolved } from "../system/paths.ts";
import { type Checkout, known, worktreeOf } from "./checkout.ts";
import { ask } from "./git-answers.ts";
import { checkOfTheVersion, toRelease, versionOf } from "./releases.ts";
import { commandOf, type RunUnderWay } from "./run-read.ts";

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

/** A release check goes first into the folder it is read from. */
const OF_A_RELEASE = "(cd ";
/** What the named commands begin with that are made of more than one of the project's own. */
const COMPOSED = ["sh -c ", OF_A_LANDING, OF_A_RELEASE];

interface Typed {
  readonly command: RawText;
  /** The folder the call is made from. */
  readonly folder: string;
  readonly checkout: Checkout;
  readonly settings: Partial<ConfigurationValues>;
  /** The open run the call is made in. It is asked for only where the command could be the check of a landing or of a release. */
  readonly run: () => Promise<RunUnderWay | null>;
}
/**
 * Where the tests run that a typed command was named for. Null for every other command, and for a named one that is typed elsewhere than at
 * the top of a checkout. Where git does not say, it is none: it runs, how it ended is kept nowhere, and no condition is met by it. git is asked only about a text that could be one, since this is asked before each shell call.
 */
export async function namedTestRun({ command: { raw }, folder, checkout, settings, run }: Typed): Promise<PlaceOfARun | null> {
  if (raw !== RUNNER && raw !== TIMED && raw !== settings["regression-command"] && !COMPOSED.some((start) => raw.startsWith(start))) return null;
  const at = known(resolved(folder));
  const worktree = worktreeOf(at, checkout);
  if (at !== (worktree ?? known(resolved(checkout.main)))) return null;
  const commit = await ask(COMMANDS.commitAt(at, { name: "HEAD" }));
  if (commit === null) return null;
  const isNamed = (raw.startsWith(OF_A_LANDING) && landingChecks(await run(), settings).includes(raw)) || (raw.startsWith(OF_A_RELEASE) && raw === (await releaseCheck(await run()))) || (raw === TIMED ? await hasRunner(at, commit) : raw === (await commandOf(at, commit, settings)));
  return isNamed ? { folder: at, worktree: testRunsKeptUnder(worktree), commit } : null;
}
const hasRunner = async (folder: string, commit: Commit): Promise<boolean> => (await ask(COMMANDS.filesAt(folder, { commit })))?.includes(RUNNER) === true;

/** That of each landing that was prepared. Where the project has a release check it is a part of the command, and the one that names the command says which. */
function landingChecks(under: RunUnderWay | null, settings: Typed["settings"]): readonly string[] {
  const [releaseCheck, command] = [settings["release-check"] ?? null, settings["landing-command"] ?? null];
  if (under === null || (releaseCheck !== null && !isBlank(releaseCheck))) return [];
  return landingQueueOf(under.run).flatMap(({ prepared }) => (prepared === null ? [] : commandOfALandingCheck.decide({ base: prepared.base, commit: prepared.commit, releaseCheck: null, command }) ?? []));
}
/** That of the version the run's working branch holds now. */
async function releaseCheck(under: RunUnderWay | null): Promise<string | null> {
  if (under === null) return null;
  const at = await toRelease(under);
  const version = await versionOf(at);
  const check = version.ok ? await checkOfTheVersion(at, version.value) : version;
  return check.ok ? check.value?.command ?? null : null;
}
