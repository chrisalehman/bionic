// What of a call is not free: what its command does that the principal is asked about, whether it changes the settings that say so, and
// the permission given beforehand that covers it. The guardrails on a command and on a file write go by it, and so does the answer to a
// permission request, so that none of them lets through what another would ask about.
import type { FileWriteCall, ShellCommandCall } from "../core/calls.ts";
import { once } from "../core/command-words.ts";
import type { AgentId } from "../core/ids.ts";
import { type Digest, digestOfValue } from "../core/text/digest.ts";
import { pathIn, unfolded } from "../core/text/paths.ts";
import type { AgentEntry, SessionState } from "../domain/agents/types.ts";
import type { actionsAsked, commandIsReadWholeToBeAsked, mergeNamesItsCommit, noMisstatedAskedCommand, noMisstatedAskedCommandWritten, settingsChangeAsked } from "../domain/permissions/action-rules.ts";
import { actionsNamed, actionsOf, projectActions } from "../domain/permissions/actions.ts";
import type { noForcedPush } from "../domain/permissions/places.ts";
import { standingPermissionCovers } from "../domain/permissions/standing.ts";
import type { StandingPermission } from "../domain/permissions/types.ts";
import { readCommand } from "../domain/shell-command/command-text.ts";
import { filesTouched } from "../domain/shell-command/files-touched.ts";
import type { CommandsRun, FilesTouched } from "../domain/shell-command/types.ts";
import { commandsRun } from "../domain/shell-command/where.ts";
import type { Environment } from "../system/environment.ts";
import { readAnyText } from "../system/files.ts";
import { holds, resolved } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { askedBy, type InputOf, type Place, placeOfAPush } from "./asked.ts";
import { type Checkout, known } from "./checkout.ts";
import { tried } from "./kept.ts";
import { CONFIGURATION, type RunUnderWay, runUnderWay } from "./run-read.ts";
import { openRunOfCall } from "./runs.ts";
import { planUnderWay } from "./step-facts.ts";

// ---- the run a call is made in

/** The open run a call is made in, with what it was begun with. It is read at the first time it is asked for, and throws where it is not known. */
export const runOfTheCall = (session: Pick<SessionState, "session" | "plan">, entry: Pick<AgentEntry, "run"> | null, store: Store): (() => Promise<RunUnderWay | null>) => once(async () => {
  const open = await openRunOfCall(session, entry, store);
  return open === null ? null : runUnderWay(open, session.session, store);
});
interface InARun {
  /** The open run the call is made in. It is read where something turns on it, and throws where it is not known. */
  readonly run: () => Promise<RunUnderWay | null>;
}
/** The run, for what only adds to an answer that stands without it. */
export async function runIfKnown({ run }: InARun): Promise<RunUnderWay | null> {
  const read = await tried(run());
  return read.ok ? read.value : null;
}

// ---- a command

type Changing = { readonly access: "write" | "delete"; readonly path: string; readonly whole: boolean };
export const changing = ({ accesses }: FilesTouched): readonly Changing[] => accesses.flatMap(({ access, ...one }) => (access === "read" ? [] : [{ ...one, access }]));
export type Changed = Changing & { readonly at: Place };

interface TypedFrom extends Pick<Environment, "home"> {
  /** The folder the shell stands in. */
  readonly folder: string;
}
/** What a typed command runs, and the files that touches. */
export function readTyped(command: ShellCommandCall["command"], { folder, home }: TypedFrom): Pick<ReadCall, "commands" | "files"> {
  const commands = commandsRun(readCommand(command), { folder, variables: home.ok ? { HOME: home.value } : {} });
  return { commands, files: filesTouched(commands) };
}

/** A command as it was read, and where it was typed. */
export interface ReadCall extends Pick<ShellCommandCall, "command"> {
  readonly agent: AgentId | null;
  readonly commands: CommandsRun;
  readonly files: FilesTouched;
  readonly checkout: Checkout;
}
export interface ActionsFound {
  readonly actions: InputOf<typeof actionsAsked> & InputOf<typeof commandIsReadWholeToBeAsked> & InputOf<typeof mergeNamesItsCommit> & InputOf<typeof noMisstatedAskedCommand>;
  readonly pushes: InputOf<typeof noForcedPush>;
}
export async function actionsIn({ agent, command, commands, files, checkout }: ReadCall, changed: readonly Changed[], run: InARun["run"]): Promise<ActionsFound> {
  const settings = pathIn(checkout.main, CONFIGURATION);
  const { asks, commands: listed, faults } = askedBy(known(await readAnyText(settings)) ?? "");
  const named = actionsNamed({ text: command, run: commands, files }, projectActions(listed, faults));
  const pushes = await Promise.all(named.pushes.map(async (push) => ({ ...push, place: await placeOfAPush(push.git.where.meant) })));
  const file = known(resolved(settings));
  const actions = actionsOf(named, {
    // Where the command names a repository, what stands in its folder says nothing of it.
    places: pushes.map(({ git, place }) => (git.repositoryNamed ? null : place)),
    integrationBranch: pushes.length === 0 ? null : await integrationBranchOf(await run()),
    changesSettings: changed.some(({ access, whole, at }) => at.spots.some((spot) => holds(file, spot) || ((whole || access === "delete") && holds(spot, file)))),
  });
  return {
    pushes: { pushes },
    actions: {
      // No entry holds the pull request of a run, so none is known to be this one's, nor what its close-out would do after it.
      actions, isAgent: agent !== null, unread: named.unread, misstated: named.misstated, published: null, thenReleases: null,
      // Nothing says yet whether the principal confirmed that the question is off, so it stands.
      prompt: asks ? "on" : "off-unconfirmed",
    },
  };
}
/** Without its plan nobody knows which branch the release of a run goes to. */
async function integrationBranchOf(run: RunUnderWay | null): Promise<string | null> {
  if (run === null) return null;
  const { text, plan } = await planUnderWay(run);
  if (text === null) throw new Error("the plan of the run is not there, so it is not known which branch its release goes to");
  return plan.header.integrationBranch;
}

interface ForPermission extends InARun, Pick<ActionsFound, "actions">, Pick<ReadCall, "commands" | "checkout"> {
  /** The folder the shell stands in. */
  readonly folder: string;
}
/** The permission given beforehand that covers the command. The folder is compared as the call names it, since a project may be reached by more than one name. */
export async function permissionFor(found: ForPermission): Promise<(StandingPermission & { readonly run: RunUnderWay["run"]["run"] }) | null> {
  const { actions: { actions, unread, misstated }, commands, folder, checkout: { main } } = found;
  const run = await runIfKnown(found);
  const one = run === null ? null : standingPermissionCovers.decide({ permissions: run.run.permissions, actions, unread, misstated, run: commands, root: known(resolved(folder)) === main ? unfolded(folder) : main });
  return run === null || one === null ? null : { ...one, run: run.run.run };
}

// ---- a file write

/** What the change would make of a text, and null where it does not fit it. The harness then makes no change at all. */
export function changed(change: FileWriteCall["change"], text: string): string | null {
  if (change.how === "whole") return change.content.raw;
  if (change.how === "notebook-cell") return null;
  const [from, to] = [change.from.raw, change.to.raw];
  if (from === "") return text === "" ? to : null;
  const parts = text.split(from);
  return parts.length === 2 || (parts.length > 2 && change.every) ? parts.join(to) : null;
}

/** What the write changes of what the principal is asked about. Null where it leaves that as it is. */
export async function settingsWritten(
  { agent, fileWrite: { change } }: { readonly agent: AgentId | null; readonly fileWrite: Pick<FileWriteCall, "change"> }, { spots, checkout: { main } }: Place,
): Promise<(InputOf<typeof settingsChangeAsked> & InputOf<typeof noMisstatedAskedCommandWritten>) | null> {
  const file = known(resolved(pathIn(main, CONFIGURATION)));
  if (!spots.some((spot) => holds(file, spot))) return null;
  const text = known(await readAnyText(file)) ?? "";
  const then = changed(change, text);
  if (then === null) return null;
  const [before, after] = [askedBy(text), askedBy(then)];
  const isAgent = agent !== null;
  // Nothing says yet whether the principal confirmed that the question is off, so it stands. What an agent changes is the file's own word.
  const holdsNow = { ...before, asks: isAgent ? before.asks : true };
  return saidBy(holdsNow) === saidBy(after) ? null : { before: holdsNow, after, faults: after.faults, isAgent, prompt: before.asks ? "on" : "off-unconfirmed" };
}
const saidBy = ({ asks, commands, faults }: ReturnType<typeof askedBy>): Digest => digestOfValue({ asks, commands: commands.map((one) => ({ ...one })), faults: faults.map((one) => ({ ...one })) });
