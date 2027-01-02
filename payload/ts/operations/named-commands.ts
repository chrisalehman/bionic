// The commands bionic names to have a project's tests run, for the event before a shell call to know one again. bionic starts none of them:
// one is typed, whole and as it was named, in the folder its files are named from, and what it shows is kept under the worktree it ran in.
import type { RawText } from "../core/calls.ts";
import { parseId, type WorktreeId } from "../core/ids.ts";
import { goingBy, nameIn, pathIn } from "../core/text/paths.ts";
import { latestFullTestRun } from "../domain/evidence/test-runs.ts";
import { OF_A_LANDING } from "../domain/landing/check.ts";
import { BESIDE_THE_RUNNER, commandOfATasksTestRun } from "../domain/landing/full-test-runs.ts";
import { landingQueueOf } from "../domain/landing/queue.ts";
import { isNamedForTheTimedTests, isOfTheTimedTests } from "../domain/landing/timed-tests.ts";
import { RUNNER, THESE_ALONE } from "../domain/shell-command/kinds.ts";
import type { ConfigurationValues } from "../formats/documents/configuration.ts";
import { readAnyText } from "../system/files.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { repositoryOver, resolved } from "../system/paths.ts";
import { type Checkout, known, worktreeOf } from "./checkout.ts";
import { ask } from "./git-answers.ts";
import { tried } from "./kept.ts";
import { checkOfALanding } from "./landings.ts";
import { commandOf, type RunUnderWay } from "./run-read.ts";
import { planUnderWay } from "./step-facts.ts";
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
const isComposed = (raw: string): boolean => COMPOSED.some((start) => raw.startsWith(start));

interface Typed {
  readonly command: RawText;
  /** The folder the call is made from. */
  readonly folder: string;
  readonly checkout: Checkout;
  readonly settings: Partial<ConfigurationValues>;
  /** The open run the call is made in. It is asked for only where the command could be the check of a landing, or one for some test files alone. */
  readonly run: () => Promise<RunUnderWay | null>;
}
/**
 * Where the tests run that a typed command was named for. Null for every other command, and for a named one that is typed elsewhere than at
 * the top of a checkout. Where git does not say, it is none: it runs, how it ended is kept nowhere, and no condition is met by it. git is asked only about a text that could be one, since this is asked before each shell call.
 */
export async function namedTestRun({ command: { raw }, folder, checkout, settings, run }: Typed): Promise<PlaceOfARun | null> {
  if (raw !== RUNNER && !isOfTheTimedTests(raw) && raw !== settings["regression-command"] && !isComposed(raw) && !isOfTestFiles(raw)) return null;
  const at = known(resolved(folder));
  const worktree = worktreeOf(at, checkout);
  if (at !== (worktree ?? known(resolved(checkout.main)))) return null;
  const commit = await ask(COMMANDS.commitAt(at, { name: "HEAD" }));
  if (commit === null) return null;
  const isNamed = isNamedForTheTimedTests(raw, { outputs: folderOfOutputs(checkout.main).path, commit }) || await runsAllTests(raw, at, commit, settings) ||
    (isComposed(raw) && (await landingChecks(await run(), at)).includes(raw)) || (isOfTestFiles(raw) && (await commandsForTestFiles(await run(), at, settings)).includes(raw));
  return isNamed ? { folder: at, worktree: testRunsKeptUnder(worktree), commit } : null;
}
/** Whether it is the command of a full test run there. One is none of them where git does not say which files there are. */
async function runsAllTests(raw: string, ...at: Parameters<typeof commandOf>): Promise<boolean> {
  const command = await tried(commandOf(...at));
  return command.ok && raw === command.value;
}

/** Whether a command could be one for some test files alone. */
const isOfTestFiles = (raw: string): boolean => raw.startsWith("sh -c ") || raw.startsWith(`${RUNNER} ${THESE_ALONE} `) || /^bash \S+\.test\.sh(?= |$)/.test(raw);
/** That of each task's own tests, and that of each test that failed in the latest full test run, which may have failed before the run began. */
async function commandsForTestFiles(under: RunUnderWay | null, folder: string, settings: Typed["settings"]): Promise<readonly string[]> {
  if (under === null) return [];
  const { plan: { tasks } } = await planUnderWay(under);
  const failed = latestFullTestRun(under.run)?.failed ?? [];
  const runsTheseAlone = await hasRunnerAt(folder);
  return [...[...tasks.values()].map(({ files }) => files.map(({ path }) => path)), ...failed.map((test) => [goingBy(test, BESIDE_THE_RUNNER)])].flatMap((files) => commandForFiles(files, settings, runsTheseAlone) ?? []);
}
/** The tests among these files, and the command that runs them and no others, as the project's settings have it. */
export const testRunOfFiles = (files: readonly string[], settings: Typed["settings"], runsTheseAlone: boolean): ReturnType<typeof commandOfATasksTestRun.decide> =>
  commandOfATasksTestRun.decide({ files, named: settings["test-files"] ?? null, testCommand: settings["test-command"] ?? null, runsTheseAlone });
/** That command alone. Null where there is none. */
export const commandForFiles = (...asked: Parameters<typeof testRunOfFiles>): string | null => testRunOfFiles(...asked).command;
/** Whether the repository round a folder has the runner of its test files, and that takes files to run alone. */
export async function hasRunnerAt(folder: string): Promise<boolean> {
  const at = known(resolved(folder));
  return known(await readAnyText(pathIn(known(repositoryOver(at)) ?? at, RUNNER)))?.includes(THESE_ALONE) === true;
}

/** That of each landing that was prepared, typed in this folder. The tool that names one has it from the same place, since it is known again by its text alone. */
async function landingChecks(under: RunUnderWay | null, folder: string): Promise<readonly string[]> {
  const prepared = under === null ? [] : landingQueueOf(under.run).flatMap((one) => one.prepared ?? []);
  if (under === null || prepared.length === 0) return [];
  const { plan: { header } } = await planUnderWay(under);
  const checks = await Promise.all(prepared.map((joined) => checkOfALanding({ ...under, header, joined, folder })));
  return checks.flatMap((one) => (one.ok ? one.value.command ?? [] : []));
}
