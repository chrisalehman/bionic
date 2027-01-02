// What a pass of the monitor sees: the run a session directs, its plan, its agents and what git says of its branch, all read at one
// moment. It starts nothing and changes nothing. What no record says yet is handed on as not known, and nobody is told of it.
import type { AgentId, Id, RunName, SessionId, WorktreeId } from "../core/ids.ts";
import { type Result, succeeded } from "../core/result.ts";
import { climbs } from "../core/text/paths.ts";
import { secondsBetween, type Timestamp } from "../core/time.ts";
import { orderOfTaskStarts, tasksThatStartNow, writingAgentsAllowed } from "../domain/admission/start-rules.ts";
import { placesTaken, takesAPlace, writersFree } from "../domain/admission/who-starts.ts";
import { readBrief } from "../domain/agents/brief-reader.ts";
import { deliveryOf } from "../domain/agents/delivery.ts";
import { agentName, agentsHeld, entryOfAgent, type HeldAgent, isOpen } from "../domain/agents/entries.ts";
import type { AgentEntry, Brief, Delivery, Liveness, SessionState } from "../domain/agents/types.ts";
import { headState } from "../domain/evidence/test-runs.ts";
import { noStartWhileAFullTestRunIsDue, placesBeforeTheNextFullTestRun } from "../domain/landing/full-test-runs.ts";
import type { PlannedWork, Seen, SeenTask } from "../domain/monitor/news-and-actions.ts";
import { mendedSince, type SeenAgent, type SeenWorktree, timeBetweenPasses } from "../domain/monitor/what-stands.ts";
import { readPlan } from "../domain/plan/reader.ts";
import type { Plan, Task } from "../domain/plan/types.ts";
import { hasLanded, stateOfTask } from "../domain/report/work.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import type { ReadingOfRun } from "../domain/run/rules.ts";
import { runOfCall } from "../domain/run/session.ts";
import { stateOf } from "../domain/run/state.ts";
import type { RunState } from "../domain/run/types.ts";
import { approvalOf, PLAN } from "../domain/steps/approvals.ts";
import { runBegun } from "../formats/claims/run-begun.ts";
import { renderedDocument } from "../formats/documents/rendered-document.ts";
import { readWrittenDocument, type WrittenDocument } from "../formats/documents/written-document.ts";
import { type NotRead, pathOf, read } from "../formats/format.ts";
import { type RunEntry, runRecord } from "../formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../formats/records/session-record.ts";
import { readBytes } from "../system/files.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import type { NotOwned } from "../system/owned.ts";
import { standing, type Unread } from "../system/paths.ts";
import { runsWith } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import { readKept, type Store } from "../system/store.ts";
import { settledEntries } from "./admission.ts";
import type { Means } from "./apply.ts";
import { lastOfWorktree } from "./asked.ts";
import { ask } from "./git-answers.ts";
import { failsOnUnread, recordAt, valueAt } from "./kept.ts";
import { pointedFrom } from "./plan-written.ts";
import { changeOf, configurationOf, followedBranchOf, type ReadConfiguration, type RunUnderWay, whatStandsAt, withChoices } from "./run-read.ts";
import { runOf, runsOf } from "./runs.ts";
import { otherSessionsOf, sessionOf } from "./sessions.ts";

/** The longest the list of processes is waited for. */
const ANSWER_MS = 20_000;

// ---- one agent

/** The text of the brief that stands under a name in a run. Null where there is none. */
export async function briefKept(ids: { readonly run: RunName; readonly document: Id<"document"> }, store: Store): Promise<Result<string | null, NotOwned | Unread | NotRead>> {
  const file = read(renderedDocument, await readKept(pathOf(store.state, renderedDocument.place, ids)));
  return !file.ok ? file : succeeded(file.value.found && file.value.value.head.document === "brief" ? file.value.value.body : null);
}
/** What an agent was told to do, by its rendered brief. Null where it has none, or where that could not be read. */
export async function briefOf({ run, brief }: Pick<AgentEntry, "run" | "brief">, store: Store): Promise<Brief | null> {
  if (run === null || brief === null) return null;
  const text = await briefKept({ run, document: brief }, store);
  return text.ok && text.value !== null ? readBrief(text.value) : null;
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
  const at = (path: string): string => pointedFrom(path, { main: project });
  const found = artifact === null || "none" in artifact || climbs(artifact.path) ? null : whatStandsAt(at(artifact.path));
  const marker = doneMarker === null ? null : standing(at(doneMarker));
  const written = progress === null ? null : changeOf(at(progress));
  const process = brief.process === null ? null : { words: brief.process, is: await livenessOf(brief.process) };
  // Where no file would show that it is done, its turn's end alone says so.
  const isStillToSay = doneMarker === null && artifact === null && isOpen(entry) && !turnHasJustEnded;
  // Until it has written once its time to do so counts from its start.
  const wroteInTime = progress !== null && minutesBetweenReports !== null && secondsBetween(written ?? entry.at, now) <= minutesBetweenReports * 60;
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
/** How the session's run was read. Where its beginning is not there or cannot be read, its plan was not looked for. */
export const readingOf = (of: Exclude<RunSeen, { readonly is: "none" | "several" }>): ReadingOfRun =>
  of.seen?.reading ?? { run: of.run, record: of.is === "absent" ? "absent" : "not-read", plan: "read" };
export interface WhatIsSeen {
  readonly session: SessionState;
  /** Every agent of the project's sessions, each once. */
  readonly held: readonly HeldAgent[];
  /** The project's configuration. A setting it does not state is null. */
  readonly settings: ReadConfiguration["values"];
  readonly of: RunSeen;
}
/** All of it, as it stands now. It throws where the session's own record cannot be read, for nothing could be said then. */
export async function whatIsSeen({ session: id, running }: WhoAsks, { clock, store }: Means): Promise<WhatIsSeen> {
  const session = await sessionOf(id, store);
  const held = agentsHeld([session, ...await otherSessionsOf(id, store)]);
  const entries = await recordAt(sessionRecord, { session: id }, store, failsOnUnread);
  const { runs } = await runsOf(store);
  const last = session.plan?.run ?? null;
  const found = runOfCall({ by: "session", session: id, last, runs });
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
    run: state, begun, session, turnBeganAt: entriesOfKind(entries, "turn-started").at(-1)?.at ?? null, held, now: clock.now(), running, configuration, entries: await recordAt(runRecord, { run }, store, failsOnUnread), store,
  };
  const { work, plan, agents } = await seenOfPlan(asked);
  return {
    session, held, settings: configuration.values,
    of: {
      is: "read", run,
      seen: {
        ...ofNothing(state, asked.now), interval: configuration.interval, stated: configuration.stated, reading: { run, record: "read", plan }, work, agents,
        takenUpAt: state.takenUp.at(-1)?.at ?? state.begunAt,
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
  told: entriesOfKind(entries, "told"), late: entriesOfKind(entries, "answer-was-late"),
});

/** What of a damaged record still counts: who directs the run, whether it is closed, and what was told of it. None of these lets anything through. */
const STILL_COUNTS: ReadonlySet<RunEntry["entry"]["kind"]> = new Set(["orchestrator-named", "run-closed", "run-opened-again", "pending-action-told", "pending-action-acknowledged", "notification-sent"]);
async function unreadRun({ run, session, now }: { readonly run: RunName; readonly session: SessionId; readonly now: Timestamp }, store: Store): Promise<RunSeen> {
  let isDamaged = false;
  const unread = (): void => { isDamaged = true; };
  const begun = await valueAt(runBegun, { run }, store, unread);
  if (begun === null) return { is: isDamaged ? "damaged" : "absent", run, seen: null };
  const entries = (await recordAt(runRecord, { run }, store, unread)).filter(({ entry }) => STILL_COUNTS.has(entry.kind));
  // A line that cannot be read may be the one by which a session took the run up, and the entry of the next one rests on it.
  const orchestrator = entriesOfKind(entries, "orchestrator-named").at(-1)?.session ?? null;
  if (orchestrator !== null && orchestrator !== session) return { is: "none" };
  const state = { ...stateOf({ run, begun, entries, replyUses: new Map() }), orchestrator };
  return { is: "damaged", run, seen: { ...ofNothing(state, now), reading: { run, record: "not-read", plan: "read" } } };
}

// ---- the plan, and what is measured against it

interface Asked extends RunUnderWay, Pick<WhoAsks, "running"> {
  readonly held: readonly HeldAgent[];
  readonly now: Timestamp;
  /** Of the run's record. */
  readonly entries: readonly RunEntry[];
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
  const isApproved = approvalOf({ of: PLAN, given: run.approvals, now: [] }).is !== "absent";
  if (!reading.valid) return { plan: isApproved ? "not-read" : "read", work: null, agents };
  return { plan: "read", work: await plannedWork(asked, { plan: reading.plan, writers: writersSetIn(document) }, agents), agents };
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
      hasLanded: hasLanded(run, entry.task),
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
  const { run } = asked;
  const all = [...plan.tasks.values()];
  const entries = agents.map(({ entry }) => entry);
  const { followed, runs, begunTasks, atStart, order: isHeldByNone } = await followedBranchOf(asked, plan, entries);
  const order = noStartWhileAFullTestRunIsDue.decide(runs) === null ? isHeldByNone : orderOfTaskStarts.decide({ ...atStart, isHeldByATestRun: true });
  const begun = begunTasks.filter(takesAPlace).map(({ id }) => id);
  const free = writersFree({
    allowed: writingAgentsAllowed.decide({ set: writers, scale: plan.header.scale }),
    atWork: placesTaken({ run: run.run, agents: entries, begun, entries: await settledEntries(asked.now, asked.store) }).length,
    beforeTheTestRun: placesBeforeTheNextFullTestRun({ branch: followed, open: begun })?.free ?? null,
  });
  return {
    plan, order, free, startNow: tasksThatStartNow.decide({ plan, order, places: free }), tasks: await Promise.all(begunTasks.map((task) => seenTask(task, asked, followed.head))),
    testRuns: { ...runs, work: followed.work, said: followed.said, mended: mendedSince(headState(followed.said), run, all) },
    // What only a review's own page, a goal's task and the conditions of a step say is not read yet, so nothing is told of them.
    added: [], reviews: [], goals: [], step: { planIsApproved: false, isWritten: false, lacks: [] },
  };
}

/** What a task left where it was begun. */
async function seenTask({ id: task, kind, artifact }: Task, { run, begun, entries, store }: Asked, head: Commit | null): Promise<SeenTask> {
  const state = stateOfTask(run, task);
  const ready = entriesOfKind(entries, "task-ready").findLast((one) => one.task === task);
  return {
    task, isOwn: kind === "integrate", saidReady: ready?.commit ?? null, isLeft: kind === "integrate" && artifact !== null && whatStandsAt(pointedFrom(artifact, { main: begun.project })).is === "written",
    worktree: !("started" in state) || state.started.worktree === null || head === null ? null : await seenWorktree(state.started.worktree, head, store),
    // What the landing of a task is refused for is not read here, so a finished one is told of without it.
    waits: [],
  };
}
async function seenWorktree(worktree: WorktreeId, head: Commit, store: Store): Promise<SeenWorktree | null> {
  const made = await lastOfWorktree(worktree, store);
  if (made === undefined) return null;
  const [own, changes, ahead] = await Promise.all([ask(COMMANDS.commitAt(made.path, { name: "HEAD" })), ask(COMMANDS.status(made.path)), ask(COMMANDS.commitsAhead(made.path, { of: head }))]);
  return own === null || changes === null || ahead === null ? null : { head: own, isClean: changes.every(({ state }) => state === "untracked"), ahead };
}
