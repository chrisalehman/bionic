// What the event before a shell command does: it gathers what the command's text, the disk, git and the store say of it, asks the rules in
// their order, and records what a later event or tool rests on before the command runs. Every rule is asked, so that one answer says all
// that stands against a command and one override can open all of it. What the answer rests on and cannot be read refuses the command.
import type { ShellCommandCall } from "../../core/calls.ts";
import { once } from "../../core/command-words.ts";
import { consult } from "../../core/consult.ts";
import type { AgentId, SessionId, ToolCallId } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
import { digestOf, digestOfValue } from "../../core/text/digest.ts";
import { pathIn, unfolded } from "../../core/text/paths.ts";
import { heavyCommandGoesToAnAgent, heavyCommandIsMoreForAnAgent, heavyCommandRunsInTheForeground, noFullTestRunByAnAgent, testFileRunsThroughTheRunner } from "../../domain/admission/load-rules.ts";
import { entryOfAgent } from "../../domain/agents/entries.ts";
import { roleOf } from "../../domain/agents/roles.ts";
import { noCommandWithAgentsNotToldApart, noCommandWithoutRecordedStart, noCommitByReadOnlyAgent } from "../../domain/agents/rules.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { ActiveSession } from "../../domain/agents/types.ts";
import { noCommandInAnothersWorktree } from "../../domain/agents/worktrees.ts";
import type { AddedContext, Question, Refusal } from "../../domain/declared.ts";
import { FAILING_COMMAND } from "../../domain/evidence/test-runs.ts";
import { USUAL_LONGEST_CALL } from "../../domain/monitor/turn-and-notice.ts";
import { actionsAsked, agentLeavesItToTheOrchestrator, commandIsReadWholeToBeAsked, mergeNamesItsCommit, noMisstatedAskedCommand } from "../../domain/permissions/action-rules.ts";
import { actionsNamed, actionsOf, projectActions } from "../../domain/permissions/actions.ts";
import { noDestructiveDatabaseStatement } from "../../domain/permissions/database.ts";
import { keyOf, openedRefusalStillAsks, overrideIsOffered, overrideStands, overrideWaitsForItsUseToBeKept } from "../../domain/permissions/override.ts";
import { noCommandIntoMemoryStore, noCommandIntoProtectedStore, noForcedPush, noPushToProtectedBranch, noStashOfAgents, pushIsWrittenOut, pushRunsOnItsOwnBranch } from "../../domain/permissions/places.ts";
import { permittedActionIsRecordedFirst, standingPermissionCovers } from "../../domain/permissions/standing.ts";
import type { Override, OverrideKey, StandingPermission } from "../../domain/permissions/types.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { readCommand } from "../../domain/shell-command/command-text.ts";
import { filesTouched } from "../../domain/shell-command/files-touched.ts";
import { commitsIn, gitCommandsIn, makesACommit } from "../../domain/shell-command/git-commands.ts";
import { kindsIn, RUNNER, THESE_ALONE } from "../../domain/shell-command/kinds.ts";
import type { CommandsRun, FilesTouched } from "../../domain/shell-command/types.ts";
import { commandsRun } from "../../domain/shell-command/where.ts";
import { noCommitUnderUnreadInstructions } from "../../domain/steps/question-rules.ts";
import { unreadInstructions } from "../../domain/steps/instructions.ts";
import { addEntry, type ChangeResult, claimName, notKept } from "../../formats/change.ts";
import { overrideUse } from "../../formats/claims/override-use.ts";
import { runRecord } from "../../formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../formats/records/session-record.ts";
import { testRuns } from "../../formats/records/test-runs.ts";
import { wordingToKeep } from "../../messages/tell/before-shell-command.ts";
import { readEnvironment } from "../../system/environment.ts";
import { readAnyText } from "../../system/files.ts";
import { COMMANDS } from "../../system/git.ts";
import { holds, repositoryOver, resolved } from "../../system/paths.ts";
import { whereLies } from "../../system/protected.ts";
import type { Project, Store } from "../../system/store.ts";
import type { Working } from "../apply.ts";
import { askedBy, type InputOf, memoryWritten, ownerOf, type Place, placeOf, placeOfAPush } from "../asked.ts";
import { byThisCore } from "../caller.ts";
import { type Checkout, checkoutOf, known, projectOf } from "../checkout.ts";
import { checkoutAt, COMMIT_RULES, commitsJudged, type JudgedCommits } from "../commits-judged.ts";
import { ask } from "../git-answers.ts";
import { failsOnUnread, recordAt, tried, valueAt, valuesOf } from "../kept.ts";
import { namedTestRun, type PlaceOfARun } from "../named-commands.ts";
import { CONFIGURATION, configurationOf, mustBeRead, type ReadConfiguration, type RunUnderWay, runUnderWay } from "../run-read.ts";
import { addToRun, openRunOfCall } from "../runs.ts";
import { addToSession, sessionOf } from "../sessions.ts";
import { planUnderWay } from "../step-facts.ts";
import { heldForRoom } from "./heavy-command-hold.ts";

export interface ReportedCommand {
  readonly session: SessionId;
  readonly agent: AgentId | null;
  readonly agentType: string | null;
  /** The folder the shell stands in. */
  readonly folder: string;
  readonly toolCall: ToolCallId;
  readonly shellCommand: Pick<ShellCommandCall, "command" | "background" | "timeLimitMs">;
}
interface Answer {
  readonly refusals: readonly Refusal[];
  readonly questions: readonly Question[];
  readonly context: readonly AddedContext[];
  readonly raisedTimeLimitMs: number | null;
}
const QUIET: Answer = { refusals: [], questions: [], context: [], raisedTimeLimitMs: null };

export async function beforeCommand(call: ReportedCommand, working: Working): Promise<Answer> {
  const session = await sessionOf(call.session, working.store);
  const typed = typedCommand(call);
  const ofStore = consult(STORE, storeTouched(typed, working.store), [], "never");
  // In a session in which bionic is not active the store alone is protected, and nothing is recorded.
  if (!isActive(session)) return { ...QUIET, refusals: ofStore };

  const found = await gathered(typed, session, working);
  const refusals = [...ofStore, ...refusalsOf(found)];
  const context = [...found.judged.context, ...(await toldOfHeavyWork(found, working))];
  if (refusals.length === 0) return goesOn(found, { opened: [], context }, working);
  const { key, opened, standing: left } = await overridden(refusals, found, working);
  if (opened.length > 0) return goesOn(found, { opened, context }, working);
  return { ...QUIET, refusals: left, context: [...context, ...(await keptAsRefused({ refusals, key }, found, working))] };
}

// ---- the rules, in their order

const STORE = [noCommandIntoProtectedStore] as const;
const WHO = [noCommandWithAgentsNotToldApart, noCommandWithoutRecordedStart] as const;
const ACTIONS = [commandIsReadWholeToBeAsked, agentLeavesItToTheOrchestrator, mergeNamesItsCommit, noMisstatedAskedCommand] as const;
const PUSHES = [noPushToProtectedBranch, noForcedPush, pushIsWrittenOut, pushRunsOnItsOwnBranch] as const;
const DATABASE = [noDestructiveDatabaseStatement] as const;
const ON_THE_MAIN_THREAD = [heavyCommandGoesToAnAgent] as const;
const OF_AN_AGENT = [noCommitByReadOnlyAgent, noCommandInAnothersWorktree] as const;
const HEAVY = [heavyCommandRunsInTheForeground, noFullTestRunByAnAgent, testFileRunsThroughTheRunner] as const;
const MEMORY = [noCommandIntoMemoryStore] as const;
const STASH = [noStashOfAgents] as const;
const INSTRUCTIONS = [noCommitUnderUnreadInstructions] as const;
/** What an override is known by rests on each of them. */
const REFUSING = [...STORE, ...WHO, ...ACTIONS, ...PUSHES, ...DATABASE, ...COMMIT_RULES, ...ON_THE_MAIN_THREAD, ...OF_AN_AGENT, ...HEAVY, ...MEMORY, ...STASH, ...INSTRUCTIONS];

interface Found extends Typed {
  readonly who: InputOf<typeof noCommandWithAgentsNotToldApart> & InputOf<typeof noCommandWithoutRecordedStart> & InputOf<typeof noCommitByReadOnlyAgent> & InputOf<typeof noCommandInAnothersWorktree>;
  readonly actions: InputOf<typeof actionsAsked> & InputOf<typeof commandIsReadWholeToBeAsked> & InputOf<typeof mergeNamesItsCommit> & InputOf<typeof noMisstatedAskedCommand>;
  readonly pushes: InputOf<typeof noForcedPush>;
  readonly judged: JudgedCommits;
  readonly heavy: InputOf<typeof heavyCommandGoesToAnAgent> & InputOf<typeof noFullTestRunByAnAgent>;
  readonly configuration: ReadConfiguration;
  /** Where the tests run that it was named for. Null where no tool named it. */
  readonly testRun: PlaceOfARun | null;
  /** By the text of each path, and by where it leads. */
  readonly memory: readonly InputOf<typeof noCommandIntoMemoryStore>[];
  /** Null where no agent commits, or no run is open. */
  readonly instructed: InputOf<typeof noCommitUnderUnreadInstructions> | null;
  /** Where the command is heavy it waits for the machine's room, once however often it is asked, and gives why it may not go on. */
  readonly room: () => Promise<readonly Refusal[]>;
  /** The open run the call is made in. It is read where something turns on it, and throws where it is not known. */
  readonly run: () => Promise<RunUnderWay | null>;
}
const refusalsOf = ({ who, actions, pushes, command, judged, heavy, memory, agent, commands, instructed }: Found): readonly Refusal[] => [
  ...consult(WHO, who, [], "never"), ...consult(ACTIONS, actions, [], "never"), ...consult(PUSHES, pushes, [], "never"), ...consult(DATABASE, command, [], "never"), ...judged.refusals,
  ...consult(ON_THE_MAIN_THREAD, heavy, [], "never"), ...consult(OF_AN_AGENT, who, [], "never"), ...consult(HEAVY, heavy, [], "never"),
  ...memory.flatMap((one) => consult(MEMORY, one, [], "never")).slice(0, 1), ...consult(STASH, { isAgent: agent !== null, commands: gitCommandsIn(commands) }, [], "never"),
  ...(instructed === null ? [] : consult(INSTRUCTIONS, instructed, [], "never")),
];

// ---- what the command's text and the disk say

interface Typed extends Omit<ReportedCommand, "shellCommand">, Pick<ShellCommandCall, "command" | "background" | "timeLimitMs"> {
  /** In milliseconds. */
  readonly longestLimit: number;
  readonly project: Project;
  readonly checkout: Checkout;
  readonly commands: CommandsRun;
  readonly files: FilesTouched;
}
function typedCommand({ shellCommand, ...call }: ReportedCommand): Typed {
  const environment = readEnvironment();
  const project = projectOf(environment);
  if (!project.ok) throw new Error(`the project is not known: ${project.error.name}`);
  const { home, longestShellCall } = environment;
  const commands = commandsRun(readCommand(shellCommand.command), { folder: call.folder, variables: home.ok ? { HOME: home.value } : {} });
  return { ...call, ...shellCommand, longestLimit: longestShellCall ?? USUAL_LONGEST_CALL, project: project.value, checkout: checkoutOf(project.value), commands, files: filesTouched(commands) };
}

type Changing = { readonly access: "write" | "delete"; readonly path: string; readonly whole: boolean };
const changing = ({ accesses }: FilesTouched): readonly Changing[] => accesses.flatMap(({ access, ...one }) => (access === "read" ? [] : [{ ...one, access }]));

const storeTouched = ({ files, project }: Typed, store: Store): InputOf<typeof noCommandIntoProtectedStore> =>
  ({ touched: changing(files).map(({ access, path }) => ({ access, path, lies: whereLies({ access, path }, project).lies })), store: store.protected.path });

type Changed = Changing & { readonly at: Place };
async function gathered(typed: Typed, session: ActiveSession, working: Working): Promise<Found> {
  const { store } = working;
  const { agent, checkout, command, commands, files, folder, project } = typed;
  const entry = agent === null ? null : entryOfAgent(agent, session.agents.entries.values());
  const run = once(async () => {
    const open = await openRunOfCall(session, entry, store);
    return open === null ? null : runUnderWay(open, session.session, store);
  });
  const changed = changing(files).map((one) => ({ ...one, at: placeOf(one.path, checkout) }));
  const commits = commitsIn(commands);

  const who = await whoRuns(typed, changed.map(({ at }) => at), { entry, agents: session.agents }, store);
  const actions = await actionsIn(typed, changed, run);
  const open = commits.length === 0 ? null : await run();
  const configuration = mustBeRead(await configurationOf(checkout.main));
  const testRun = await namedTestRun({ command, folder, checkout, settings: configuration.values, run: async () => (await run())?.run ?? null });
  const heavy = await heavyIn(typed, { settings: configuration.values, namedByATool: testRun !== null }, store);
  return {
    ...typed, ...actions, who, run, configuration, testRun, heavy, room: once(() => heldForRoom({ ...typed, typed: heavy.typed }, working)), memory: memoryWritten(changed.flatMap(({ access, at }) => (access === "write" ? [at] : [])), project.claudeHome),
    judged: open === null ? { refusals: [], context: [], inProject: false } : await commitsJudged(commits, open, checkout),
    instructed: open === null || agent === null ? null : { task: entry?.task ?? null, agent, instructions: open.run.instructions },
  };
}

// ---- who runs it

async function whoRuns({ agent, agentType, commands, checkout }: Typed, changed: readonly Place[], { entry, agents }: Pick<Found["who"], "entry" | "agents">, store: Store): Promise<Found["who"]> {
  const made = gitCommandsIn(commands).filter(makesACommit);
  // One whose folder or repository the text does not say may be a commit in the project.
  const placed = made.map(({ where, repositoryNamed }) => (repositoryNamed || where.folders === null ? null : where.folders.flatMap((folder) => checkoutAt(folder, checkout) ?? [])));
  const commits = placed.some((one) => one === null || one.length > 0);
  const worktrees = [...new Set([...changed.map(({ worktree }) => worktree), ...placed.flatMap((one) => (one ?? []).map(({ worktree }) => worktree))])].flatMap((one) => one ?? []);
  // No command is known here to write nothing at all, so each counts as one that may.
  const by = { agents, guarded: true, agent, agentType, entry, needsEntry: commits || worktrees.length > 0, commits };
  // Whose a worktree is counts for an agent of bionic's alone, so a name or a record that says nothing of that stops nobody else.
  const owned = entry === null || roleOf(agentType) === null ? [] : await Promise.all(worktrees.map((one) => ownerOf(one, store)));
  return { ...by, worktree: owned.find((worktree) => noCommandInAnothersWorktree.decide({ ...by, worktree }) !== null) ?? null };
}

// ---- what of it is not free

async function actionsIn({ agent, command, commands, files, checkout }: Typed, changed: readonly Changed[], run: Found["run"]): Promise<Pick<Found, "actions" | "pushes">> {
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

// ---- what of it is heavy for the machine

async function heavyIn({ session, agent, project, folder, commands, background, timeLimitMs }: Typed, { settings, namedByATool }: { readonly settings: ReadConfiguration["values"]; readonly namedByATool: boolean }, store: Store): Promise<Found["heavy"]> {
  const declared = { "test-command": settings["test-command"] ?? null, "heavy-commands": settings["heavy-commands"] ?? null };
  const byAgent = agent !== null;
  const one = {
    typed: { run: commands, declared, background, timeLimitMs }, byAgent, namedByATool, toldBefore: [],
    settings: { "farm-out-mode": settings["farm-out-mode"] ?? null, "farm-out-short-ms": settings["farm-out-short-ms"] ?? null },
    project: project.folder, hasRunner: byAgent && (await Promise.all(kindsIn(commands, declared).flatMap(({ script, command: { where } }) => (script === null ? [] : [hasRunnerAt(where.meant ?? folder)])))).includes(true),
  };
  // What the session was told is read only where it can change what is told.
  return heavyCommandIsMoreForAnAgent.decide(one)?.once === true
    ? { ...one, toldBefore: entriesOfKind(await recordAt(sessionRecord, { session }, store, failsOnUnread), "told").flatMap(({ what, about }) => (what === heavyCommandIsMoreForAnAgent.name ? [about] : [])) } : one;
}
/** Whether the repository round a folder has the runner of its test files, and that takes files to run alone. */
async function hasRunnerAt(folder: string): Promise<boolean> {
  const at = known(resolved(folder));
  return known(await readAnyText(pathIn(known(repositoryOver(at)) ?? at, RUNNER)))?.includes(THESE_ALONE) === true;
}

const TELLING = [heavyCommandIsMoreForAnAgent] as const;
/** What is told once in a session is recorded as told. Where that cannot be done it is told once more. */
async function toldOfHeavyWork({ session, heavy }: Found, working: Working): Promise<readonly AddedContext[]> {
  const told = consult(TELLING, heavy, [], "never");
  for (const { rule, facts } of told) if (facts.once) for (const about of facts.what) await addToSession(session, { kind: "told", what: rule, about }, working);
  return told;
}

// ---- a command that is refused

/** The run, for what only adds to an answer that stands without it. */
async function runIfKnown({ run }: Found): Promise<RunUnderWay | null> {
  const read = await tried(run());
  return read.ok ? read.value : null;
}

interface Overridden {
  readonly key: OverrideKey<Refusal["rule"]> | null;
  /** The rules whose refusals an override opened. */
  readonly opened: readonly string[];
  readonly standing: readonly Refusal[];
}
async function overridden(refusals: readonly Refusal[], found: Found, working: Working): Promise<Overridden> {
  const { session, toolCall, command, folder } = found;
  const key = keyOf(refusals, REFUSING, { kind: "shell-command", digest: digestOfValue({ command: command.raw, folder }) });
  const run = key === null ? null : await runIfKnown(found);
  const one = key === null || run === null || run.run.overrides.length === 0 ? null : await overrideFor(key, run, found, working.store);
  if (key === null || one === null) return { key, opened: [], standing: refusals };
  // Without room the command does not run, and the override is there for the next time it is typed.
  if ((await found.room()).length > 0) return { key, opened: key.rules, standing: [] };

  const claimed = await byThisCore(working, (by) => claimName(overrideUse, { "tool-call": one.direction.call }, { ...by, session, call: toolCall, key }));
  const entry = { kind: "action-let-through", action: "override", object: maskCommand(command) } as const;
  const changes = claimed.gave !== "done" ? [claimed] : [claimed, await byThisCore(working, (by) => addEntry(sessionRecord, { session }, { ...by, session, call: toolCall, override: key, entry }))];
  const notUsed = consult(USE, { changes }, [], "never");
  return notUsed.length > 0 ? { key, opened: [], standing: [...refusals, ...notUsed] } : { key, opened: key.rules, standing: [] };
}
const USE = [overrideWaitsForItsUseToBeKept] as const;
/** The override that stands for these refusals. It was given at one commit of the run's working branch. */
async function overrideFor(key: NonNullable<Overridden["key"]>, under: RunUnderWay, { session, checkout: { main } }: Found, store: Store): Promise<Override | null> {
  const { plan: { header: { workingBranch } } } = await planUnderWay(under);
  const commit = workingBranch === null ? null : await ask(COMMANDS.commitAt(main, { name: `refs/heads/${workingBranch}` }));
  const given = (await recordAt(runRecord, { run: under.run.run }, store, failsOnUnread)).flatMap(({ at, session: by, entry }) => (entry.kind === "override-given" ? [{ ...entry, at, session: by }] : []));
  const uses = await valuesOf(given.map(({ direction }) => direction.call), (call) => valueAt(overrideUse, { "tool-call": call }, store, failsOnUnread));
  return overrideStands.decide({ overrides: given.map((one) => ({ ...one, used: uses.get(one.direction.call) ?? null })), key, session, commit, isDryRun: false });
}

const OFFER = [overrideIsOffered] as const;
/** Keeps what was refused, and gives the way to have it let through, which rests on that: the tool that asks for it shows what was kept. */
async function keptAsRefused({ refusals, key }: Pick<Overridden, "key"> & { readonly refusals: readonly Refusal[] }, found: Found, working: Working): Promise<readonly AddedContext[]> {
  const { session, toolCall, command, instructed } = found;
  const run = await runIfKnown(found);
  // The answer shows them. Where that cannot be recorded they are told once more.
  if (run !== null && instructed !== null) {
    for (const { instruction } of unreadInstructions(instructed.instructions, instructed.task, instructed.agent)) await addToRun(run.run.run, session, { kind: "instruction-shown", instruction, agent: instructed.agent }, working);
  }
  const said = refusals.map((one) => wordingToKeep(one));
  const kept = await addToSession(session, { kind: "refused", rules: refusals.map(({ rule }) => rule), key, action: maskCommand(command), said }, working, toolCall);
  return consult(OFFER, { key: notKept(kept) === null ? key : null, hasRun: run !== null, isDryRun: false }, [], "never");
}

// ---- a command that goes on

const QUESTIONS = [actionsAsked] as const;
const PERMITTED = [permittedActionIsRecordedFirst] as const;
const OPENED = [openedRefusalStillAsks] as const;

interface GoingOn {
  readonly opened: readonly string[];
  readonly context: readonly AddedContext[];
}
async function goesOn(found: Found, { opened, context }: GoingOn, working: Working): Promise<Answer> {
  const noRoom = await found.room();
  if (noRoom.length > 0) return { ...QUIET, refusals: noRoom, context };
  const { actions, judged, command } = found;
  const asking = consult(QUESTIONS, actions, [], "never");
  const permission = asking.length === 0 ? null : await permissionFor(found);
  const change = permission === null ? null : await permitted(permission, found, working);
  const refusals = consult(PERMITTED, { permission, change }, [], "never");
  if (refusals.length > 0) return { ...QUIET, refusals, context };

  // The event after the call looks at each of them again.
  const object = maskCommand(command);
  const later = [...(judged.inProject ? [{ action: "commit", object }] : []), ...(permission !== null || asking.length === 0 ? [] : actions.actions.map((one) => ({ action: one.name, object: one.command })))];
  for (const one of later) await recordedFirst(found, { kind: "action-let-through", ...one }, working);
  const isTestRun = await testIntended(found, working);
  const { timeLimitMs, longestLimit } = found;
  return {
    refusals: [], questions: [...(permission === null ? asking : []), ...consult(OPENED, { opened, readWhole: actions.unread === null }, [], "never")], context,
    raisedTimeLimitMs: isTestRun && (timeLimitMs === null || timeLimitMs < longestLimit) ? longestLimit : null,
  };
}
/** What a later event rests on is there before the command runs, or it does not run. */
async function recordedFirst({ session, toolCall }: Found, entry: SessionEntry["entry"], working: Working): Promise<void> {
  must(await addToSession(session, entry, working, toolCall));
}
function must(change: ChangeResult): void {
  const fault = notKept(change);
  if (fault !== null) throw new Error(`what the command is to do was not recorded: ${fault}`);
}

/** The permission given beforehand that covers the command. The folder is compared as the call names it, since a project may be reached by more than one name. */
async function permissionFor(found: Found): Promise<(StandingPermission & { readonly run: RunUnderWay["run"]["run"] }) | null> {
  const { actions: { actions, unread, misstated }, commands, folder, checkout: { main } } = found;
  const run = await runIfKnown(found);
  const one = run === null ? null : standingPermissionCovers.decide({ permissions: run.run.permissions, actions, unread, misstated, run: commands, root: known(resolved(folder)) === main ? unfolded(folder) : main });
  return run === null || one === null ? null : { ...one, run: run.run.run };
}
const permitted = ({ run, action, object, direction }: NonNullable<Awaited<ReturnType<typeof permissionFor>>>, { session, toolCall, command }: Found, working: Working): Promise<ChangeResult> =>
  byThisCore(working, (by) => addEntry(runRecord, { run }, { ...by, session, call: toolCall, override: null, entry: { kind: "action-permitted", action, object, question: "", decision: null, command: maskCommand(command), direction } }));

/** Records a test run, or the one command that must fail, before it goes on. In the background neither shows how it ended. It gives whether tests are run. */
async function testIntended(found: Found, working: Working): Promise<boolean> {
  const { session, toolCall, command, background, testRun: place, configuration: { bytes } } = found;
  if (background) return false;
  if (command.raw === FAILING_COMMAND) await recordedFirst(found, { kind: "failing-command-intended", shellCall: toolCall }, working);
  if (place === null) return false;
  const changes = await ask(COMMANDS.status(place.folder));
  const state = changes === null ? null : { commit: place.commit, clean: changes.length === 0 };
  const entry = { kind: "test-run-intended", command: maskCommand(command), configuration: digestOf(bytes), state } as const;
  must(await byThisCore(working, (by) => addEntry(testRuns, { worktree: place.worktree }, { ...by, session, call: toolCall, override: null, entry })));
  return true;
}
