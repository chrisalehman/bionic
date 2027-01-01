// What a pass of the monitor sees: the run a session directs, its plan, its agents and what git says of its branch, all read at one
// moment. It starts nothing and changes nothing. What no record says yet is handed on as not known, and nobody is told of it.
import type { AgentId, RunName, SessionId, TaskId, WorktreeId } from "../core/ids.ts";
import { digestOf } from "../core/text/digest.ts";
import { climbs, isRooted, pathIn } from "../core/text/paths.ts";
import { shellWord } from "../core/text/shell-word.ts";
import { secondsOf, type Timestamp } from "../core/time.ts";
import type { QuestionNow, RunAtAStart } from "../domain/admission/start-order.ts";
import { orderOfTaskStarts, tasksThatStartNow, writersAllowed } from "../domain/admission/start-rules.ts";
import { takesAPlace, writersFree } from "../domain/admission/who-starts.ts";
import { readBrief } from "../domain/agents/brief-reader.ts";
import { type AtPath, deliveryOf } from "../domain/agents/delivery.ts";
import { agentName, agentsHeld, entryOfAgent, type HeldAgent, isOpen } from "../domain/agents/entries.ts";
import { isReadOnly } from "../domain/agents/roles.ts";
import type { AgentEntry, Brief, Delivery, Liveness, SessionState } from "../domain/agents/types.ts";
import { type CommitsSince, fullTestRunsOf, headState, type MadeTestRun, type SaidOfHead, shownFailure, testRunsOf } from "../domain/evidence/test-runs.ts";
import { commitsSinceOf, type ProseOfProject, writesProseAlone } from "../domain/landing/changed-paths.ts";
import { commandOfAFullTestRun, type FollowedBranch, fullTestRunIsDue, noStartWhileAFullTestRunIsDue, placesBeforeTheNextFullTestRun, type WorkUnderWay } from "../domain/landing/full-test-runs.ts";
import { RUNNER } from "../domain/landing/timed-tests.ts";
import type { PlannedWork, Seen, SeenTask } from "../domain/monitor/news-and-actions.ts";
import type { SeenAgent, SeenWorktree, StatedInterval } from "../domain/monitor/what-stands.ts";
import { timeBetweenPasses } from "../domain/monitor/what-stands.ts";
import { matching, writesCode } from "../domain/plan/files.ts";
import { readPlan } from "../domain/plan/reader.ts";
import { USUAL_FULL_TEST_RUNS } from "../domain/plan/scales.ts";
import type { Plan, ReviewQuestion, Task } from "../domain/plan/types.ts";
import type { ReadingOfRun } from "../domain/run/rules.ts";
import { runOfCall } from "../domain/run/session.ts";
import { stateOf } from "../domain/run/state.ts";
import type { RunState } from "../domain/run/types.ts";
import { APPROVED_AT, approvalOf, PLAN } from "../domain/steps/approvals.ts";
import { type RunBegun, runBegun } from "../formats/claims/run-begun.ts";
import { type Configuration, type ConfigurationValues, readConfiguration } from "../formats/documents/configuration.ts";
import { headSettings } from "../formats/documents/head.ts";
import { renderedDocument } from "../formats/documents/rendered-document.ts";
import { settled } from "../formats/documents/settings.ts";
import { REVIEW_QUESTIONS } from "../formats/documents/tasks-table.ts";
import { readWrittenDocument, type WrittenDocument } from "../formats/documents/written-document.ts";
import { pathOf, read } from "../formats/format.ts";
import { type RunEntry, runRecord } from "../formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../formats/records/session-record.ts";
import { testRuns } from "../formats/records/test-runs.ts";
import { worktreeOwner } from "../formats/records/worktree-owner.ts";
import { readBytes } from "../system/files.ts";
import { askGit, type Commit, COMMANDS, type GitCommand } from "../system/git.ts";
import { changedAt, filesUnder, holds, resolved, standing } from "../system/paths.ts";
import { runsWith } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import { readKept, type Store } from "../system/store.ts";
import type { Means } from "./apply.ts";
import { failsOnUnread, idsKept, recordAt, valueAt, valuesOf } from "./kept.ts";
import { runOf, runsOf } from "./runs.ts";
import { otherSessionsOf, sessionOf } from "./sessions.ts";

/** The longest one command of git's or the list of processes is waited for. */
const ANSWER_MS = 20_000;

// ---- one agent

/** What an agent was told to do, by its rendered brief. Null where it has none, or where that could not be read. */
export async function briefOf({ run, brief }: Pick<AgentEntry, "run" | "brief">, store: Store): Promise<Brief | null> {
  if (run === null || brief === null) return null;
  const file = read(renderedDocument, await readKept(pathOf(store.state, renderedDocument.place, { run, document: brief })));
  return file.ok && file.value.found && file.value.value.head.document === "brief" ? readBrief(file.value.value.body) : null;
}

export interface AgentAsked {
  readonly entry: AgentEntry;
  readonly brief: Brief;
  /** The project's folder. */
  readonly project: string;
  readonly now: Timestamp;
  /** The harness has just reported the end of its turn. What it wrote a moment ago then shows no work that goes on, and only its process does. */
  readonly turnHasJustEnded: boolean;
}
export interface AgentJudged {
  readonly delivery: Delivery;
  /** The process its brief says it waits for. Null where the brief names none. */
  readonly process: SeenAgent["process"];
  /** When it last showed that it is there. */
  readonly lastSign: Timestamp;
}
/** Whether an agent did what its brief asks, by what stands on the disk. Whether it answered a message is not known, and no delivery says that one waits. */
export async function deliveryNow({ entry, brief, project, now, turnHasJustEnded }: AgentAsked): Promise<AgentJudged> {
  const { artifact, progress, doneMarker, minutesBetweenReports } = brief;
  const at = (path: string): string => pathOfWork(project, path);
  const found = artifact === null || "none" in artifact || climbs(artifact.path) ? null : whatStandsAt(at(artifact.path));
  const marker = doneMarker === null ? null : standing(at(doneMarker));
  const written = progress === null ? null : changeOf(at(progress));
  const process = brief.process === null ? null : { words: brief.process, is: await livenessOf(brief.process) };
  // Where no file would show that it is done, its turn's end alone says so.
  const isStillToSay = doneMarker === null && artifact === null && isOpen(entry) && !turnHasJustEnded;
  // Until it has written once its time to do so counts from its start.
  const wroteInTime = progress !== null && minutesBetweenReports !== null && secondsOf(now) - secondsOf(written ?? entry.at) <= minutesBetweenReports * 60;
  return {
    delivery: deliveryOf({
      brief, startedAt: entry.at, found, saidDone: isStillToSay ? false : marker?.ok === true ? marker.value !== null : null,
      atWork: process?.is === "alive" || (!turnHasJustEnded && wroteInTime), messageWaits: false,
    }),
    process,
    lastSign: latestOf(entry.at, entry.joined?.at, entry.moreTime.at(-1)?.at, "at" in entry.state ? entry.state.at : null, written, found?.is === "written" ? found.at : null),
  };
}
const latestOf = (first: Timestamp, ...others: readonly (Timestamp | null | undefined)[]): Timestamp => others.reduce<Timestamp>((latest, one) => (one != null && one > latest ? one : latest), first);

async function livenessOf(words: string): Promise<Liveness> {
  const found = await runsWith(words, deadlineIn(ANSWER_MS));
  return !found.ok ? "unknown" : found.value ? "alive" : "dead";
}

/** The folder of a run's documents in a project. */
const DOCUMENTS = ".bionic/docs";
/** Where a path of a brief or a plan leads: one of the record stands among the project's documents, and any other in the project. */
const pathOfWork = (project: string, path: string): string => pathIn(!isRooted(path) && path.startsWith("record/") ? pathIn(project, DOCUMENTS) : project, path);

/** What cannot be looked at is as what is not there: nobody can read it. */
export function whatStandsAt(path: string): AtPath {
  const there = standing(path);
  if (!there.ok || there.value === null) return { is: "missing" };
  if (there.value.isSymbolicLink()) return { is: "a-link" };
  if (!there.value.isDirectory()) return there.value.size === 0 ? { is: "empty" } : { is: "written", at: changedAt(there.value) };
  const inside = filesUnder(path);
  return !inside.ok || inside.value.files === 0 ? { is: "empty" } : { is: "written", at: inside.value.newest };
}
/** When a file was changed last. Null where there is none or it cannot be told. */
export function changeOf(path: string): Timestamp | null {
  const there = standing(path);
  return there.ok && there.value !== null ? changedAt(there.value) : null;
}

// ---- the whole

export interface WhoAsks {
  readonly session: SessionId;
  /** The agents the harness still runs for the session. Null where it was not said, and then none is taken for gone. */
  readonly running: ReadonlySet<AgentId> | null;
}
/** What the session's run is, and all that was seen of it. */
export type RunSeen =
  | { readonly is: "none" }
  /** The records name more than one, and none is taken for the one that was meant. */
  | { readonly is: "several"; readonly runs: readonly RunName[] }
  /**
   * The session's run has no beginning any more, or one of the two files that say what came of it is damaged. What was seen then holds
   * nothing but that, with what was told of it. It is null where the beginning itself cannot be read.
   */
  | { readonly is: "absent" | "damaged"; readonly run: RunName; readonly seen: Seen | null }
  | { readonly is: "read"; readonly run: RunName; readonly seen: Seen };
export interface WhatIsSeen {
  readonly session: SessionState;
  /** Every agent of the project's sessions, each once. */
  readonly held: readonly HeldAgent[];
  /** The project's configuration. A setting it does not state is null. */
  readonly settings: Settings;
  readonly of: RunSeen;
}
type Settings = Partial<ConfigurationValues>;

/** All of it, as it stands now. It throws where the session's own record cannot be read, for nothing could be said then. */
export async function whatIsSeen({ session: id, running }: WhoAsks, { clock, store }: Means): Promise<WhatIsSeen> {
  const session = await sessionOf(id, store);
  const held = agentsHeld([session, ...await otherSessionsOf(id, store)]);
  const entries = await recordAt(sessionRecord, { session: id }, store, failsOnUnread);
  const { runs } = await runsOf(store);
  const last = session.plan?.run ?? null;
  const found = runOfCall({ by: "main-thread", session: id, last, runs });
  const none = { session, held, settings: {} };
  if (found.found === "several") return { ...none, of: { is: "several", runs: found.runs } };
  if (found.found === "none") {
    // A run that stands among those that were read is another session's by now.
    if (last === null || runs.some(({ run }) => run === last)) return { ...none, of: { is: "none" } };
    return { ...none, of: await unreadRun({ run: last, session: id, now: clock.now() }, store) };
  }
  const { run } = found;
  const state = await runOf(run, store);
  const begun = await valueAt(runBegun, { run }, store, failsOnUnread);
  if (state === null || begun === null) throw new Error(`the run ${run} was taken away while it was read`);
  const configuration = await configurationOf(begun.project);
  const asked: Asked = {
    run: state, begun, session, turnBeganAt: entries.findLast(({ entry }) => entry.kind === "turn-started")?.at ?? null, held, now: clock.now(), running, configuration, entries: await recordAt(runRecord, { run }, store, failsOnUnread), store,
  };
  const { work, plan, agents } = await seenOfPlan(asked);
  return {
    session, held, settings: configuration.values,
    of: {
      is: "read", run,
      seen: {
        ...ofNothing(state, asked.now), interval: configuration.interval, stated: configuration.stated, reading: { run, record: "read", plan }, work, agents,
        takenUpAt: asked.entries.findLast(({ entry }) => entry.kind === "orchestrator-named")?.at ?? state.begunAt,
        ...toldIn(entries), questions: (state.closed === null ? [...state.questions, ...session.questions] : []).map(({ question, words, at }) => ({ question, words, at, holds: [] })),
        onNoList: onNoList(asked),
      },
    },
  };
}

/** What nothing was read of. What no record says yet stays so: which refused actions were put to the principal, what changed of the plugin, and whether the release was merged. */
const ofNothing = (run: RunState, now: Timestamp): Seen => ({
  now, interval: timeBetweenPasses.decide({ setting: "watch-interval", seconds: null }), stated: [], reading: { run: run.run, record: "read", plan: "read" }, run, takenUpAt: run.begunAt,
  told: [], late: [], refused: [], questions: [], agents: [], onNoList: [], changed: null, merged: null, work: null,
});
const toldIn = (entries: readonly SessionEntry[]): Pick<Seen, "told" | "late"> => ({
  told: entries.flatMap(({ at, entry }) => (entry.kind === "told" ? [{ at, what: entry.what, about: entry.about }] : [])),
  late: entries.flatMap(({ at, entry }) => (entry.kind === "answer-was-late" ? [{ at, event: entry.event }] : [])),
});

/** What of a damaged record still counts: who directs the run, whether it is closed, and what was told of it. None of these lets anything through. */
const STILL_COUNTS: ReadonlySet<RunEntry["entry"]["kind"]> = new Set(["orchestrator-named", "run-closed", "run-opened-again", "pending-action-told", "pending-action-acknowledged", "notification-sent"]);
async function unreadRun({ run, session, now }: { readonly run: RunName; readonly session: SessionId; readonly now: Timestamp }, store: Store): Promise<RunSeen> {
  let isDamaged = false;
  const unread = (): void => { isDamaged = true; };
  const begun = await valueAt(runBegun, { run }, store, unread);
  if (begun === null) return { is: isDamaged ? "damaged" : "absent", run, seen: null };
  const entries = (await recordAt(runRecord, { run }, store, unread)).filter(({ entry }) => STILL_COUNTS.has(entry.kind));
  const state = stateOf({ run, begun, entries, replyUses: new Map() });
  if (state.orchestrator !== null && state.orchestrator !== session) return { is: "none" };
  return { is: "damaged", run, seen: { ...ofNothing(state, now), reading: { run, record: "not-read", plan: "read" } } };
}

// ---- the project's configuration

interface ReadConfiguration {
  readonly values: Settings;
  /** What an approval or a test run is bound to. */
  readonly bytes: Uint8Array;
  readonly interval: number;
  readonly stated: readonly StatedInterval[];
}
const CONFIGURATION = ".bionic/config.yaml";
/** One that is not there states nothing, and so does one that cannot be read: each setting then has its usual value. */
async function configurationOf(project: string): Promise<ReadConfiguration> {
  const path = pathIn(project, CONFIGURATION);
  const file = await readBytes(path);
  const found = readConfiguration(file);
  const configuration: Partial<Configuration> = found.ok && found.value.found ? found.value.value : {};
  const values: Settings = configuration.values ?? {};
  const at = changeOf(path);
  const isStated = (setting: StatedInterval["setting"]): boolean => values[setting] != null || configuration.faults?.some((one) => one.how === "not-a-value" && one.key === setting) === true;
  return {
    values, bytes: file.ok && file.value !== null ? file.value : new Uint8Array(),
    interval: timeBetweenPasses.decide({ setting: "watch-interval", seconds: values["watch-interval"] ?? null }),
    stated: at === null ? [] : (["watch-interval", "poker-interval"] as const).filter(isStated).map((setting) => ({ setting, seconds: values[setting] ?? null, at })),
  };
}
/** A folder of documents is named from the project, or by its whole path. */
function proseOf(project: string, settings: Settings): ProseOfProject {
  const folder = settings["docs-tracked"] ?? null;
  return { documents: folder !== null && isRooted(folder) ? fromProject(project, folder) : folder, stated: settings.prose ?? [] };
}
/** git names a path from the top of the project, so a folder that lies there on the disk is named so, by whatever names it was reached. Any other stays as it is. */
function fromProject(project: string, folder: string): string {
  const [top, place] = [resolved(project), resolved(folder)];
  return top.ok && place.ok && holds(top.value, place.value) ? place.value.split("/").slice(top.value.split("/").length).join("/") : folder;
}

// ---- the plan, and what is measured against it

interface Asked extends Omit<WhoAsks, "session"> {
  readonly run: RunState;
  readonly begun: RunBegun;
  readonly session: SessionState;
  /** When its latest turn began. Null where none has. */
  readonly turnBeganAt: Timestamp | null;
  readonly held: readonly HeldAgent[];
  readonly now: Timestamp;
  readonly configuration: ReadConfiguration;
  /** Of the run's record. */
  readonly entries: readonly RunEntry[];
  readonly store: Store;
}
interface SeenOfPlan {
  readonly plan: ReadingOfRun["plan"];
  readonly work: PlannedWork | null;
  readonly agents: readonly SeenAgent[];
}
async function seenOfPlan(asked: Asked): Promise<SeenOfPlan> {
  const { run, begun } = asked;
  const agents = await agentsOf(asked);
  const file = readWrittenDocument(await readBytes(begun.plan));
  if (!file.ok) return { plan: "not-read", work: null, agents };
  if (!file.value.found) return { plan: "absent", work: null, agents };
  const document = withChoices(file.value.value, run.settings);
  const reading = readPlan(document);
  // Before the plan is approved it is being written, and what it lacks is no damage.
  const isApproved = run.approvals.some(({ of, early }) => of === PLAN && !early);
  if (!reading.valid) return { plan: isApproved ? "not-read" : "read", work: null, agents };
  return { plan: "read", work: await plannedWork(asked, { plan: reading.plan, writers: writersSetIn(document) }, agents), agents };
}

/** The plan with each setting the principal chose since in the place of the one its head states. */
function withChoices(document: WrittenDocument, choices: RunState["settings"]): WrittenDocument {
  const stated = [...document.head.stated.filter(({ key }) => !choices.some(({ setting }) => setting === key)), ...choices.map(({ setting, value }) => ({ line: 0, key: setting, words: value }))];
  return { ...document, head: { stated, values: settled(headSettings, stated).values } };
}
/** How many agents that write the principal lets work at once. Null where they set no number: one that bionic worked out itself limits nothing. */
export function writersSetIn({ head: { values } }: WrittenDocument): number | null {
  const words = (values["parallel-budget"] ?? "").split(/[ \t]+/);
  const said = (name: string): string | undefined => words.find((one) => one.startsWith(`${name}=`))?.slice(name.length + 1);
  const [by, count] = [said("source"), said("writers")];
  return (by === "user" || by === "override") && count !== undefined && /^\d{1,9}$/.test(count) ? Number(count) : null;
}

/** The agents of the run, in the order they were started. Only those this session holds are known to the harness that runs it. */
async function agentsOf({ run, begun, session, held, now, running, store }: Asked): Promise<readonly SeenAgent[]> {
  const own = held.filter(({ entry }) => entry.run === run.run);
  return Promise.all(own.map(async ({ entry, holder }): Promise<SeenAgent> => {
    const brief = await briefOf(entry, store) ?? readBrief("");
    const isKnown = running !== null && entry.joined !== null && holder === session.session;
    return {
      entry, brief, ...await deliveryNow({ entry, brief, project: begun.project, now, turnHasJustEnded: false }),
      running: !isKnown ? "unknown" : running.has(entry.joined.agent) ? "alive" : "dead",
      hasLanded: entry.task !== null && run.tasks.get(entry.task)?.is === "landed",
    };
  }));
}
/** Since when one runs is known only where its start was seen and fitted several. */
function onNoList({ running, held, session, run, entries }: Asked): Seen["onNoList"] {
  const all = held.map(({ entry }) => entry);
  return [...running ?? []].filter((agent) => entryOfAgent(agent, all) === null).map((agent) => {
    const began = session.agents.notToldApart.find((one) => one.agent === agent);
    const couldBe = all.filter(({ agentCall }) => began?.agentCalls.includes(agentCall) === true).map(agentName);
    return { agent, since: began?.at ?? entries.at(-1)?.at ?? run.begunAt, running: "alive", couldBe };
  });
}

interface ReadPlan {
  readonly plan: Plan;
  /** As the principal set it. */
  readonly writers: number | null;
}
async function plannedWork(asked: Asked, { plan, writers }: ReadPlan, agents: readonly SeenAgent[]): Promise<PlannedWork> {
  const { run, begun, configuration } = asked;
  const { header } = plan;
  const all = [...plan.tasks.values()];
  const prose = proseOf(begun.project, configuration.values);
  const approved = await approvalsThatHold(asked, plan);
  const branch = await branchOf(begun.project, header.workingBranch, header.base, prose);
  const command = branch.head === null ? null : await commandOf(begun.project, branch.head, configuration.values);
  const tests = await fullTestRunsIn(asked, command, branch.since);
  const isOver = (id: TaskId): boolean => ["landed", "dropped"].includes(run.tasks.get(id)?.is ?? "");
  const open = agents.filter(({ entry }) => isOpen(entry));
  const atStart: RunAtAStart = {
    plan, run, withAnAgent: new Set(open.flatMap(({ entry }) => entry.task ?? [])), ofProse: new Set(all.filter((task) => writesProseAlone(task, prose)).map(({ id }) => id)),
    approved, questions: questionsNow(run, branch.since), head: headState(tests.said).is, isHeldByATestRun: false, decisions: [],
  };
  const isHeldByNone = orderOfTaskStarts.decide(atStart);
  const followed: FollowedBranch = {
    setting: header.fullTestRuns ?? USUAL_FULL_TEST_RUNS, head: branch.head, command, underWay: tests.underWay, said: tests.said, sinceTheBase: branch.sinceTheBase,
    step: run.step, planIsApproved: approved.has(PLAN), buildIsOpen: all.some((task) => writesCode(task) && !isOver(task.id)), taskCanStart: isHeldByNone.some(({ waits }) => waits.length === 0), work: workUnderWay(run, agents),
  };
  const runs = { due: fullTestRunIsDue.decide(followed), timed: { is: "none" } } as const;
  const order = noStartWhileAFullTestRunIsDue.decide(runs) === null ? isHeldByNone : orderOfTaskStarts.decide({ ...atStart, isHeldByATestRun: true });
  const begunTasks = all.filter(({ id }) => ["working", "ready", "returned"].includes(run.tasks.get(id)?.is ?? ""));
  const free = writersFree({
    allowed: writersAllowed.decide({ set: writers, scale: header.scale }), atWork: open.filter(({ entry }) => !isReadOnly(entry.role)).length,
    beforeTheTestRun: placesBeforeTheNextFullTestRun({ branch: followed, open: begunTasks.filter(takesAPlace).map(({ id }) => id) })?.free ?? null,
  });
  return {
    plan, order, free, startNow: tasksThatStartNow.decide({ plan, order, places: free }), tasks: await Promise.all(begunTasks.map((task) => seenTask(task, asked, branch.head))),
    testRuns: { ...runs, work: followed.work, said: tests.said, mended: mendedSince(run, all, tests.said) },
    // What only a review's own page, a goal's task and the conditions of a step say is not read yet, so nothing is told of them.
    added: [], reviews: [], goals: [], step: { planIsApproved: false, isWritten: false, lacks: [] },
  };
}

/** The approvals that stand, by their names. One of no document of its own stands once it was given. */
async function approvalsThatHold({ run, begun, configuration }: Asked, { header }: Plan): Promise<ReadonlySet<string>> {
  const digestAt = async (path: string | null): Promise<readonly ReturnType<typeof digestOf>[]> => {
    const file = path === null ? null : await readBytes(path);
    return file?.ok === true && file.value !== null ? [digestOf(file.value)] : [];
  };
  const document = (path: string | null): string | null => (path === null ? null : pathIn(pathIn(begun.project, DOCUMENTS), path));
  const now = new Map([
    [APPROVED_AT[0], [digestOf(configuration.bytes)]], [APPROVED_AT[1], await digestAt(document(header.requirements))], [APPROVED_AT[2], await digestAt(document(header.design))], [APPROVED_AT[3], await digestAt(begun.plan)],
  ] as const);
  const of = (name: string) => [...now].find(([one]) => one === name)?.[1] ?? [];
  const given = [...new Set(run.approvals.map((one) => one.of))];
  return new Set(given.filter((name) => approvalOf({ of: name, given: run.approvals, now: of(name) }).is === "standing"));
}

// ---- what git says

/** What git answered. Null where it refused or could not be asked. */
async function ask<Gives>(command: GitCommand<Gives>): Promise<Gives | null> {
  const answer = await askGit(command, deadlineIn(ANSWER_MS));
  return answer.ok ? answer.value : null;
}

interface SeenBranch {
  readonly head: Commit | null;
  readonly sinceTheBase: CommitsSince;
  /** What was committed after one commit of the branch. */
  readonly since: (commit: Commit) => CommitsSince;
}
/** The branch is listed once from the commit the run began at, and what came after a later one is a part of that list. */
async function branchOf(project: string, name: string | null, base: string | null, prose: ProseOfProject): Promise<SeenBranch> {
  const [head, from] = await Promise.all([name === null ? null : ask(COMMANDS.commitAt(project, { name: `refs/heads/${name}` })), base === null ? null : ask(COMMANDS.commitAt(project, { name: base }))]);
  const changes = name === null || head === null || from === null ? null : await ask(COMMANDS.changesSince(project, { branch: name, since: from }));
  if (changes === null) return { head, sinceTheBase: "not-read", since: () => "not-read" };
  const commits = commitsSinceOf(changes, prose);
  const since = (commit: Commit): CommitsSince => {
    const at = commits.findIndex((one) => one.commit === commit);
    return commit === from ? commits : at < 0 ? "elsewhere" : commits.slice(at + 1);
  };
  return { head, sinceTheBase: commits, since };
}

/** What a task left where it was begun. */
async function seenTask({ id: task, kind, artifact }: Task, { run, begun, entries, store }: Asked, head: Commit | null): Promise<SeenTask> {
  const state = run.tasks.get(task);
  const ready = entries.findLast(({ entry }) => entry.kind === "task-ready" && entry.task === task)?.entry;
  return {
    task, isOwn: kind === "integrate", saidReady: ready?.kind === "task-ready" ? ready.commit : null, isLeft: kind === "integrate" && artifact !== null && whatStandsAt(pathOfWork(begun.project, artifact)).is === "written",
    worktree: state === undefined || !("started" in state) || state.started.worktree === null || head === null ? null : await seenWorktree(state.started.worktree, head, store),
    // What the landing of a task is refused for is not read here, so a finished one is told of without it.
    waits: [],
  };
}
async function seenWorktree(worktree: WorktreeId, head: Commit, store: Store): Promise<SeenWorktree | null> {
  const owner = (await recordAt(worktreeOwner, { worktree }, store, failsOnUnread)).at(-1);
  if (owner === undefined) return null;
  const [own, changes, ahead] = await Promise.all([ask(COMMANDS.commitAt(owner.path, { name: "HEAD" })), ask(COMMANDS.status(owner.path)), ask(COMMANDS.commitsAhead(owner.path, { of: head }))]);
  return own === null || changes === null || ahead === null ? null : { head: own, isClean: changes.every(({ state }) => state === "untracked"), ahead };
}

// ---- the full test runs

async function commandOf(project: string, head: Commit, settings: Settings): Promise<string | null> {
  const files = await ask(COMMANDS.filesAt(project, { commit: head }));
  if (files === null) return null;
  const named = settings["test-files"] ?? null;
  const patterns = named?.map(matching);
  return commandOfAFullTestRun.decide({
    testCommand: settings["test-command"] ?? null, files: patterns === undefined ? null : files.filter((file) => patterns.some((one) => one.test(file))).map(shellWord),
    regressionCommand: settings["regression-command"] ?? null, hasRunner: files.includes(RUNNER),
  })?.command ?? null;
}

interface FullTestRuns {
  readonly said: readonly SaidOfHead[];
  readonly underWay: boolean;
}
/** They are read from every worktree, for a run is typed wherever its commit is checked out. One of this session goes on only as long as its turn does. */
async function fullTestRunsIn({ run, session, turnBeganAt, configuration, store }: Asked, command: string | null, since: SeenBranch["since"]): Promise<FullTestRuns> {
  if (command === null) return { said: [], underWay: false };
  const all = (await Promise.all((await idsKept(testRuns.place, store)).map(async (worktree) => testRunsOf(worktree, await recordAt(testRuns, { worktree }, store, failsOnUnread))))).flat();
  const own = all.filter(({ intended }) => intended.command === command).toSorted((one, other) => secondsOf(one.reported?.at ?? one.intended.at) - secondsOf(other.reported?.at ?? other.intended.at));
  const shown = await valuesOf(own.map((one) => one.session), async (id) => shownFailure(id === session.session ? session : await sessionOf(id, store)));
  const made = own.flatMap((one): readonly MadeTestRun[] => { const by = shown.get(one.session); return by === undefined ? [] : [{ run: one, shown: by }]; });
  const [first] = own;
  const runs = first === undefined ? [] : fullTestRunsOf({ command: first.intended.command, configuration: digestOf(configuration.bytes) }, made);
  const earlier = (commit: Commit): readonly string[] => run.evidence.filter((one) => one.name === "earlier-failure" && one.commit === commit).map(({ value }) => value);
  const failedAt = (commit: Commit): readonly string[] => run.evidence.findLast((one) => one.name === "full-test-run" && one.commit === commit)?.failed ?? [];
  const said = [
    ...runs.map((one) => {
      const [failed, known] = [failedAt(one.commit), earlier(one.commit)];
      return { at: one.at, kind: "full-test-run", run: one, failedBefore: failed.length > 0 && failed.every((test) => known.includes(test)), since: since(one.commit) } as const;
    }),
    ...run.waivers.filter(({ of }) => of === "full-test-run").map(({ at, commit }) => ({ at, kind: "released-over", commit, since: since(commit) } as const)),
  ];
  return {
    said: said.toSorted((one, other) => secondsOf(one.at) - secondsOf(other.at)),
    underWay: session.turn !== null && own.some((one) => one.session === session.session && one.reported === null && turnBeganAt !== null && one.intended.at >= turnBeganAt),
  };
}

/** The tests of the last run that failed which a later task names, in its words or its files. */
function mendedSince(run: RunState, all: readonly Task[], said: readonly SaidOfHead[]): readonly string[] {
  const state = headState(said);
  if (state.is !== "failed") return [];
  const { commit, at } = state.run;
  const failed = run.evidence.findLast((one) => one.name === "full-test-run" && one.commit === commit)?.failed ?? [];
  const mends = all.filter(({ id }) => { const its = run.tasks.get(id); return its?.is !== "dropped" && !(its?.is === "landed" && its.landed.at < at); });
  return failed.filter((test) => mends.some(({ does, files }) => does.includes(test) || files.some(({ path }) => path === test)));
}

/** Who may still change the working branch: each open agent that writes, and the last one of a task whose work is left. */
function workUnderWay({ tasks }: RunState, agents: readonly SeenAgent[]): WorkUnderWay {
  const writing = agents.filter(({ entry, hasLanded }) => !isReadOnly(entry.role) && !hasLanded && (entry.task === null || tasks.get(entry.task)?.is !== "dropped"));
  const open = writing.filter(({ entry }) => isOpen(entry));
  const left = writing.filter(({ entry }) => entry.task !== null && !open.some((one) => one.entry.task === entry.task));
  const last = left.filter((one, at) => !left.slice(at + 1).some(({ entry }) => entry.task === one.entry.task));
  return { atWork: open.map(({ entry }) => agentName(entry)), ended: last.map(({ entry }) => agentName(entry)) };
}

// ---- the questions of the reviews

/**
 * Where each question stands as far as the run's record says it. Only a review's own page tells what of it is answered, so one that did
 * not pass holds what waits for it until something is decided.
 */
function questionsNow({ reviews }: RunState, since: SeenBranch["since"]): ReadonlyMap<ReviewQuestion, QuestionNow> {
  return new Map(REVIEW_QUESTIONS.flatMap((question): readonly (readonly [ReviewQuestion, QuestionNow])[] => {
    const own = reviews.filter((one) => one.question === question);
    const newest = own.at(-1);
    if (newest === undefined) return [];
    if (own.some(({ result }) => result !== "pass")) return [[question, { is: "failing", waits: "decision" }]];
    const after = since(newest.commit);
    if (typeof after === "string" || after.some(({ changes }) => changes === "code")) return [[question, { is: "not-covered", owes: "reading" }]];
    return [[question, after.every(({ changes }) => changes === "prose") ? { is: "covered" } : { is: "not-covered", owes: "release-check" }]];
  }));
}
