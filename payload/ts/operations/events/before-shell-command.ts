// What the event before a shell command does: it gathers what the command's text, the disk, git and the store say of it, asks the rules in
// their order, and records what a later event or tool rests on before the command runs. Every rule is asked, so that one answer says all
// that stands against a command and one override can open all of it. What the answer rests on and cannot be read refuses the command.
import type { ShellCommandCall } from "../../core/calls.ts";
import { once } from "../../core/command-words.ts";
import { consult } from "../../core/consult.ts";
import type { AgentId, SessionId, ToolCallId } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
import { digestOf, digestOfValue } from "../../core/text/digest.ts";
import { heavyCommandGoesToAnAgent, heavyCommandIsMoreForAnAgent, heavyCommandRunsInTheForeground, noFullTestRunByAnAgent, testFileRunsThroughTheRunner } from "../../domain/admission/load-rules.ts";
import { entryOfAgent } from "../../domain/agents/entries.ts";
import { roleOf } from "../../domain/agents/roles.ts";
import { noCommandWithAgentsNotToldApart, noCommandWithoutRecordedStart, noCommitByReadOnlyAgent } from "../../domain/agents/rules.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { ActiveSession } from "../../domain/agents/types.ts";
import { noCommandInAnothersWorktree } from "../../domain/agents/worktrees.ts";
import type { AddedContext, Question, Refusal } from "../../domain/declared.ts";
import { FAILING_COMMAND } from "../../domain/evidence/test-runs.ts";
import { COMMIT_LET_THROUGH, noCommitOverAnUnadmittedOne } from "../../domain/landing/change.ts";
import { USUAL_LONGEST_CALL } from "../../domain/monitor/turn-and-notice.ts";
import { actionsAsked, agentLeavesItToTheOrchestrator, commandIsReadWholeToBeAsked, mergeNamesItsCommit, noMisstatedAskedCommand } from "../../domain/permissions/action-rules.ts";
import { noDestructiveDatabaseStatement } from "../../domain/permissions/database.ts";
import { openedRefusalStillAsks } from "../../domain/permissions/override.ts";
import { noCommandIntoMemoryStore, noCommandIntoProtectedStore, noForcedPush, noPushToProtectedBranch, noStashOfAgents, pushIsWrittenOut, pushRunsOnItsOwnBranch } from "../../domain/permissions/places.ts";
import { permittedActionIsRecordedFirst } from "../../domain/permissions/standing.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { commitsIn, gitCommandsIn, makesACommit } from "../../domain/shell-command/git-commands.ts";
import { kindsIn } from "../../domain/shell-command/kinds.ts";
import type { CommandsRun, FilesTouched } from "../../domain/shell-command/types.ts";
import { noCommitUnderUnreadInstructions } from "../../domain/steps/question-rules.ts";
import { addEntry, type ChangeResult, notKept } from "../../formats/change.ts";
import { runRecord } from "../../formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../formats/records/session-record.ts";
import { testRuns } from "../../formats/records/test-runs.ts";
import { readEnvironment } from "../../system/environment.ts";
import { whereLies } from "../../system/protected.ts";
import type { Project, Store } from "../../system/store.ts";
import { type ActionsFound, actionsIn, changing, permissionFor, readTyped, runIfKnown, runOfTheCall } from "../actions-asked.ts";
import type { Working } from "../apply.ts";
import { type InputOf, memoryWritten, ownerOf, type Place, placeOf } from "../asked.ts";
import { byThisCore } from "../caller.ts";
import { type Checkout, checkoutOf, projectHere } from "../checkout.ts";
import { checkoutAt, COMMIT_RULES, commitsJudged, type JudgedCommits } from "../commits-judged.ts";
import { markShown } from "../instructions.ts";
import { failsOnUnread, recordAt } from "../kept.ts";
import { hasRunnerAt, namedTestRun, type PlaceOfARun, stateOfAWorktree } from "../named-commands.ts";
import { keptAsRefused, overrideFor, passedBy, type RefusedAction } from "../overrides.ts";
import { configurationOf, mustBeRead, type ReadConfiguration, type RunUnderWay } from "../run-read.ts";
import { addToSession, sessionOf } from "../sessions.ts";
import { unadmittedUnder } from "../unadmitted-commits.ts";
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
  return refusals.length === 0 ? goesOn(found, { opened: [], context }, working) : refusedFor(refusals, context, found, working);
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
const UNADMITTED = [noCommitOverAnUnadmittedOne] as const;
/** What an override is known by rests on each of them. */
const REFUSING = [...STORE, ...WHO, ...ACTIONS, ...PUSHES, ...DATABASE, ...COMMIT_RULES, ...ON_THE_MAIN_THREAD, ...OF_AN_AGENT, ...HEAVY, ...MEMORY, ...STASH, ...INSTRUCTIONS, ...UNADMITTED];

interface Found extends Typed, ActionsFound {
  readonly who: InputOf<typeof noCommandWithAgentsNotToldApart> & InputOf<typeof noCommandWithoutRecordedStart> & InputOf<typeof noCommitByReadOnlyAgent> & InputOf<typeof noCommandInAnothersWorktree>;
  readonly judged: JudgedCommits;
  readonly heavy: InputOf<typeof noFullTestRunByAnAgent>;
  /** The same for the rules that keep the orchestrator's thread free. An agent is one that gives a type there, as a session that was started as one does, and not one that gives an id alone. */
  readonly onTheMainThread: InputOf<typeof heavyCommandGoesToAnAgent>;
  readonly configuration: ReadConfiguration;
  /** Where the tests run that it was named for. Null where no tool named it. */
  readonly testRun: PlaceOfARun | null;
  /** By the text of each path, and by where it leads. */
  readonly memory: readonly InputOf<typeof noCommandIntoMemoryStore>[];
  /** Null where no agent commits, or no run is open. */
  readonly instructed: InputOf<typeof noCommitUnderUnreadInstructions> | null;
  readonly built: InputOf<typeof noCommitOverAnUnadmittedOne>;
  /** Where the command is heavy it waits for the machine's room, once however often it is asked, and gives why it may not go on. */
  readonly room: () => Promise<readonly Refusal[]>;
  /** The open run the call is made in. It is read where something turns on it, and throws where it is not known. */
  readonly run: () => Promise<RunUnderWay | null>;
}
const refusalsOf = ({ who, actions, pushes, command, judged, heavy, onTheMainThread, memory, agent, commands, instructed, built }: Found): readonly Refusal[] => [
  ...consult(WHO, who, [], "never"), ...consult(ACTIONS, actions, [], "never"), ...consult(PUSHES, pushes, [], "never"), ...consult(DATABASE, command, [], "never"), ...judged.refusals,
  ...consult(ON_THE_MAIN_THREAD, onTheMainThread, [], "never"), ...consult(OF_AN_AGENT, who, [], "never"), ...consult(HEAVY, heavy, [], "never"),
  ...memory.flatMap((one) => consult(MEMORY, one, [], "never")).slice(0, 1), ...consult(STASH, { isAgent: agent !== null, commands: gitCommandsIn(commands) }, [], "never"),
  ...(instructed === null ? [] : consult(INSTRUCTIONS, instructed, [], "never")), ...consult(UNADMITTED, built, [], "never"),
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
  const project = projectHere(environment);
  const { home, longestShellCall } = environment;
  return { ...call, ...shellCommand, longestLimit: longestShellCall ?? USUAL_LONGEST_CALL, project, checkout: checkoutOf(project), ...readTyped(shellCommand.command, { folder: call.folder, home }) };
}

const storeTouched = ({ files, project }: Typed, store: Store): InputOf<typeof noCommandIntoProtectedStore> =>
  ({ touched: changing(files).map(({ access, path }) => ({ access, path, lies: whereLies({ access, path }, project).lies })), store: store.protected.path });

async function gathered(typed: Typed, session: ActiveSession, working: Working): Promise<Found> {
  const { store } = working;
  const { agent, checkout, command, commands, files, folder, project } = typed;
  const entry = agent === null ? null : entryOfAgent(agent, session.agents.entries.values());
  const run = runOfTheCall(session, entry, store);
  const changed = changing(files).map((one) => ({ ...one, at: placeOf(one.path, checkout) }));
  const commits = commitsIn(commands);

  const who = await whoRuns(typed, changed.map(({ at }) => at), { entry, agents: session.agents }, store);
  const actions = await actionsIn(typed, changed, run);
  const open = commits.length === 0 ? null : await run();
  const configuration = mustBeRead(await configurationOf(checkout.main));
  const testRun = await namedTestRun({ command, folder, checkout, settings: configuration.values, run });
  const { heavy, onTheMainThread } = await heavyIn(typed, { settings: configuration.values, namedByATool: testRun !== null }, store);
  return {
    ...typed, ...actions, who, run, configuration, testRun, heavy, onTheMainThread, room: once(() => heldForRoom({ ...typed, typed: heavy.typed }, working)), memory: memoryWritten(changed.flatMap(({ access, at }) => (access === "write" ? [at] : [])), project.claudeHome),
    judged: open === null ? { refusals: [], context: [], inProject: false } : await commitsJudged(commits, open, checkout),
    instructed: open === null || agent === null ? null : { task: entry?.task ?? null, agent, instructions: open.run.instructions },
    built: { unadmitted: open === null ? [] : await unadmittedUnder(commits, { folder, under: open, checkout }) },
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

// ---- what of it is heavy for the machine

async function heavyIn({ session, agent, agentType, project, folder, commands, background, timeLimitMs }: Typed, { settings, namedByATool }: { readonly settings: ReadConfiguration["values"]; readonly namedByATool: boolean }, store: Store): Promise<Pick<Found, "heavy" | "onTheMainThread">> {
  const declared = { "test-command": settings["test-command"] ?? null, "heavy-commands": settings["heavy-commands"] ?? null };
  const typed = { run: commands, declared, background, timeLimitMs };
  const byAgent = agent !== null;
  const heavy = {
    typed, byAgent,
    project: project.folder, hasRunner: byAgent && (await Promise.all(kindsIn(commands, declared).flatMap(({ script, command: { where } }) => (script === null ? [] : [hasRunnerAt(where.meant ?? folder)])))).includes(true),
  };
  const onTheMainThread = {
    typed, byAgent: agentType !== null, namedByATool, toldBefore: [],
    settings: { "farm-out-mode": settings["farm-out-mode"] ?? null, "farm-out-short-ms": settings["farm-out-short-ms"] ?? null },
  };
  // What the session was told is read only where it can change what is told.
  if (heavyCommandIsMoreForAnAgent.decide(onTheMainThread)?.once !== true) return { heavy, onTheMainThread };
  const told = entriesOfKind(await recordAt(sessionRecord, { session }, store, failsOnUnread), "told").flatMap(({ what, about }) => (what === heavyCommandIsMoreForAnAgent.name ? [about] : []));
  return { heavy, onTheMainThread: { ...onTheMainThread, toldBefore: told } };
}

const TELLING = [heavyCommandIsMoreForAnAgent] as const;
/** What is told once in a session is recorded as told. Where that cannot be done it is told once more. */
async function toldOfHeavyWork({ session, onTheMainThread }: Found, working: Working): Promise<readonly AddedContext[]> {
  const told = consult(TELLING, onTheMainThread, [], "never");
  for (const { rule, facts } of told) if (facts.once) for (const about of facts.what) await addToSession(session, { kind: "told", what: rule, about }, working);
  return told;
}

// ---- a command that is refused

/** The command as an override knows it: by its text and the folder it is typed in. */
async function asRefused(found: Found): Promise<RefusedAction> {
  const { session, toolCall: call, command, folder } = found;
  return { action: { kind: "shell-command", digest: digestOfValue({ command: command.raw, folder }) }, shown: maskCommand(command), session, call, run: await runIfKnown(found) };
}
async function refusedFor(refusals: readonly Refusal[], context: readonly AddedContext[], found: Found, working: Working): Promise<Answer> {
  const of = await asRefused(found);
  const standing = await overrideFor(refusals, REFUSING, of, working.store);
  // Without room the command does not run, and the override is there for the next time it is typed.
  const noRoom = standing.override === null ? [] : await found.room();
  if (noRoom.length > 0) return { ...QUIET, refusals: noRoom, context };
  const { key, opened, standing: left } = await passedBy(refusals, standing, of, working);
  if (opened.length > 0) return goesOn(found, { opened: opened.map(({ rule }) => rule), context }, working);
  // The answer shows them. Where that cannot be recorded they are told once more.
  if (of.run !== null && found.instructed !== null) await markShown(found.instructed, { run: of.run.run.run, session: of.session, call: of.call }, working);
  return { ...QUIET, refusals: left, context: [...context, ...(await keptAsRefused(refusals, key, of, working))] };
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
  const later = [...(judged.inProject ? [{ action: COMMIT_LET_THROUGH, object }] : []), ...(permission !== null || asking.length === 0 ? [] : actions.actions.map((one) => ({ action: one.name, object: one.command })))];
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

const permitted = ({ run, action, object, direction }: NonNullable<Awaited<ReturnType<typeof permissionFor>>>, { session, toolCall, command }: Found, working: Working): Promise<ChangeResult> =>
  byThisCore(working, (by) => addEntry(runRecord, { run }, { ...by, session, call: toolCall, override: null, entry: { kind: "action-permitted", action, object, question: "", decision: null, command: maskCommand(command), direction } }));

/** Records a test run, or the one command that must fail, before it goes on. In the background neither shows how it ended. It gives whether tests are run. */
async function testIntended(found: Found, working: Working): Promise<boolean> {
  const { session, toolCall, command, background, testRun: place, configuration: { bytes } } = found;
  if (background) return false;
  if (command.raw === FAILING_COMMAND) await recordedFirst(found, { kind: "failing-command-intended", shellCall: toolCall }, working);
  if (place === null) return false;
  const entry = {
    kind: "test-run-intended", command: maskCommand(command), typed: digestOf(command.raw), configuration: digestOf(bytes), state: await stateOfAWorktree(place.folder, place.commit),
  } as const;
  must(await byThisCore(working, (by) => addEntry(testRuns, { worktree: place.worktree }, { ...by, session, call: toolCall, override: null, entry })));
  return true;
}
