// What the tools on a session do: which sessions worked on a run, what waits to be done in the one the session directs, what its last
// held turn was told of, what it leaves undone and why, the session's activation by hand, and the removal of what dead sessions left.
import { consult } from "../../core/consult.ts";
import type { RunName, SessionId, TaskId } from "../../core/ids.ts";
import { pathIn } from "../../core/text/paths.ts";
import { activationIsForThisProject, deadSessionsCleanedUp, noActivationWithoutFolder, noCleanupWithNothingDead } from "../../domain/agents/rules.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import type { Liveness } from "../../domain/agents/types.ts";
import { actionStandsToBeAcknowledged, factsOf, type NewsAndActions, newsAndActions, objectionGoesToATaskThatCanAnswerIt, type Seen } from "../../domain/monitor/news-and-actions.ts";
import { stateOfTask } from "../../domain/report/work.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { callHasAnOpenRun, runCanBeRead } from "../../domain/run/rules.ts";
import { clearFolder, notKept } from "../../formats/change.ts";
import { pathOf } from "../../formats/format.ts";
import { liveSession } from "../../formats/home-store/live-session.ts";
import { turnRequest } from "../../formats/home-store/turn-request.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import { gitFolderOver, holds, resolved, standing } from "../../system/paths.ts";
import type { Store } from "../../system/store.ts";
import { activate, opening } from "../activation.ts";
import { apply, type Working } from "../apply.ts";
import { type Called, did, not, openedIn, type ToolAnswer } from "../caller.ts";
import { checkoutOf, known, projectHere } from "../checkout.ts";
import { failsOnUnread, idsKept, recordAt, tried } from "../kept.ts";
import { addToRun, runAskedAbout, runsOf, toldOfUnread } from "../runs.ts";
import { readingOf, whatIsSeen } from "../seen.ts";
import { livenessOfSessions } from "../sessions.ts";

type Says = ToolAnswer["says"];

// ---- the sessions of a run

/** Each session that took the run up, in the order of their first times. */
export async function sessionsOfRun(called: Called): Promise<ToolAnswer> {
  const found = await runAskedAbout(called);
  if (!found.ok) return found.error;
  const { run, orchestrator, takenUp } = found.value.run;
  const first = new Map(takenUp.toReversed().map(({ session, at }) => [session, at]));
  const sessions = [...new Set(takenUp.map(({ session }) => session))];
  if (sessions.length === 0) return did({ message: "run-without-sessions", facts: { run } });
  return did(...sessions.map((session) => ({ message: "session-of-run", facts: { run, session, since: first.get(session) ?? "", directs: session === orchestrator } }) as const));
}

// ---- what waits to be done

interface Standing extends NewsAndActions {
  readonly run: RunName;
  readonly seen: Seen;
}
const OF_ONE_RUN = [callHasAnOpenRun] as const;
const RUN_IS_READ = [runCanBeRead] as const;
/** What stands in the run the session directs, or what is answered where nothing can be said of it. */
async function standingIn(called: Called): Promise<Standing | ToolAnswer> {
  const read = await tried(whatIsSeen({ session: called.caller.session, running: null }, called));
  if (!read.ok) return not({ message: "session-not-read", facts: { fault: read.error } });
  const { of } = read.value;
  if (of.is === "none") {
    // One that cannot be read may be this session's.
    const { unread } = await runsOf(called.store);
    return did({ message: "session-without-run", facts: {} }, ...toldOfUnread(unread));
  }
  if (of.is === "several") return not(...consult(OF_ONE_RUN, { of: { found: "several", runs: of.runs }, runs: [] }, openedIn(OF_ONE_RUN, called), "never"));
  const cannot = consult(RUN_IS_READ, readingOf(of), openedIn(RUN_IS_READ, called), "never");
  if (cannot.length > 0 || of.seen === null) return not(...cannot);
  return { run: of.run, seen: of.seen, ...newsAndActions(of.seen) };
}

type Stands = NewsAndActions["standing"][number];
function told(one: Stands, { actions }: NewsAndActions): Says {
  const action = actions.find(({ message }) => message === one.message);
  return [{ message: "pending-action", facts: { action: one.message.message, about: one.about, stands: action === undefined ? "news" : action.isHeld ? "held" : "to-do" } }, { found: one.message }];
}

export async function pendingIn(called: Called): Promise<ToolAnswer> {
  const now = await standingIn(called);
  if ("says" in now) return now;
  // What is to be done comes before what there is to know.
  const isAction = (one: Stands): boolean => now.actions.some(({ message }) => message === one.message);
  const all = [...now.standing.filter(isAction), ...now.standing.filter((one) => !isAction(one))];
  return all.length === 0 ? did({ message: "nothing-pending", facts: { run: now.run } }) : did(...all.flatMap((one) => told(one, now)));
}

// ---- what the last held turn was told of

/** A turn is held once at most, so what a turn was told of is what was told since it began. */
export async function lastNoticeIn(called: Called): Promise<ToolAnswer> {
  const now = await standingIn(called);
  if ("says" in now) return now;
  const { run, seen } = now;
  const all = seen.run.pendingActionsTold.filter(({ at }) => at >= seen.takenUpAt);
  const last = all.at(-1);
  if (last === undefined) return did({ message: "no-turn-was-held", facts: { run } });
  const turns = entriesOfKind(await recordAt(sessionRecord, { session: called.caller.session }, called.store, failsOnUnread), "turn-started");
  const began = turns.findLast(({ at }) => at <= last.at)?.at ?? last.at;
  const those = all.filter(({ at }) => at >= began);
  return did({ message: "turn-was-held", facts: { at: last.at, actions: those.length } }, ...those.flatMap(({ action, about }): Says => {
    const stands = now.standing.find((one) => one.message.message === action && one.about === about);
    return stands === undefined ? [{ message: "action-stands-no-more", facts: { action, about } }] : told(stands, now);
  }));
}

// ---- what is left undone

interface Left {
  readonly action: string;
  /** What it is about, by each of the names it is pending under. None for one that is about nothing. */
  readonly subjects: readonly string[];
  /** The task that answers the objection it is about. Null where nothing is done for it. */
  readonly task: TaskId | null;
  readonly why: string;
}
const LEFT_UNDONE = [actionStandsToBeAcknowledged] as const;
const GIVEN = [objectionGoesToATaskThatCanAnswerIt] as const;
/** All of it stands, or nothing is recorded: whoever acknowledges several together means what they were shown together. */
export async function acknowledge({ action, subjects, task, why }: Left, called: Called): Promise<ToolAnswer> {
  const now = await standingIn(called);
  if ("says" in now) return now.did ? not(...now.says) : now;
  const { run, seen, standing } = now;
  const all = subjects.length === 0 ? [""] : [...new Set(subjects)];
  const refusals = all.flatMap((about) => consult(LEFT_UNDONE, { action, about, standing }, openedIn(LEFT_UNDONE, called), "never"));
  if (refusals.length > 0) return not(...refusals);
  const { landingObjections: objections } = seen.run;
  const to = task === null ? null : { task, plan: seen.work?.plan ?? null, to: stateOfTask(seen.run, task), objections };
  const cannot = to === null ? [] : all.flatMap((about) => consult(GIVEN, { ...to, action, about }, openedIn(GIVEN, called), "never"));
  if (cannot.length > 0) return not(...cannot);
  const says: Says[number][] = [];
  for (const one of standing.filter(({ message, about }) => message.message === action && all.includes(about))) {
    const { about } = one;
    const given = task === null ? undefined : objections.find((objection) => objection.task === about);
    const entry = task === null || given === undefined
      ? { kind: "pending-action-acknowledged", action, about, facts: factsOf(one), reason: why } as const
      : { kind: "objection-given-to-task", opinion: given.opinion, task, reason: why } as const;
    const fault = notKept(await addToRun(run, called.caller.session, entry, called, called.call));
    if (fault !== null) return not(...says, { message: "action-not-acknowledged", facts: { action, about, fault } });
    says.push(entry.kind === "objection-given-to-task" ? { message: "objection-was-given", facts: { about, task: entry.task, why } } : { message: "action-acknowledged", facts: { action, about, why } });
  }
  return did(...says);
}

// ---- the activation by hand

/** What the entry of an activation names in the place of the page that led to it. */
const BY_HAND = "session_activate";

const ACTIVATION = [noActivationWithoutFolder, activationIsForThisProject] as const;
/** The root is a folder of the project this session's store is of, for no event of this session reads what another project's store holds. */
export async function activateByHand(root: string | null, called: Called): Promise<ToolAnswer> {
  const { session } = called.caller;
  const project = projectHere();
  const { main, gitFolder } = checkoutOf(project);
  const folder = known(resolved(root ?? project.folder));
  const found = known(standing(folder))?.isDirectory() === true;
  const isOfProject = found && known(gitFolderOver(folder)) === gitFolder && (gitFolder !== null || holds(main, folder));
  const refusals = consult(ACTIVATION, { folder, found, project: main, isOfProject }, openedIn(ACTIVATION, called), "at-first-refusal");
  if (refusals.length > 0) return not(...refusals);

  const activation = await activate({ session, page: BY_HAND, toolCall: called.call }, called, (state) => !isActive(state));
  const fault = notKept(activation.kept);
  if (fault !== null) return not({ message: "session-not-activated", facts: { session, fault } });
  if (!activation.isNew) return did({ message: "session-is-active", facts: { session, project: main } });
  const { context = [], messages = [] } = await opening(session, activation, called);
  return did({ message: "session-was-activated", facts: { session, project: main } }, ...context, ...messages);
}

// ---- what dead sessions left

/**
 * What a session keeps, each in a folder of its own, in the order it goes. A session is found by its record and is known to be dead by its
 * processes, so a removal that stops before the record is gone leaves both, and the next one ends it.
 */
const KEPT = [turnRequest, sessionRecord, liveSession] as const;
interface Found {
  readonly session: SessionId;
  readonly core: Liveness;
  readonly tookFrom: readonly SessionId[];
  /** Why it is not known whom it took agents from. Null where it is. */
  readonly fault: string | null;
}
/**
 * What is found of these sessions, among all there are. One of which no start was recorded is not known to be dead: a process it was
 * continued in would not have been recorded either, and what is removed does not come back.
 */
async function foundOf(sessions: readonly SessionId[], all: readonly SessionId[], store: Store): Promise<readonly Found[]> {
  const liveness = await livenessOfSessions(sessions, store);
  return Promise.all(sessions.map(async (session) => {
    const [starts, taken] = await Promise.all([recordAt(liveSession, { session }, store, () => {}), takenOverBy(session, all, store)]);
    const core = liveness.get(session) ?? "unknown";
    return { session, core: core === "dead" && starts.length === 0 ? "unknown" : core, ...taken };
  }));
}

const CLEANUP = [noCleanupWithNothingDead] as const;
/**
 * Removes what sessions left whose process is dead, and says of every other one why it stays. Each is looked at again just before it
 * goes, for it may have been continued while others were removed. What stands of a session in the folder that all projects share is
 * removed with it, and is no reason to look at a session: it may be another project's.
 */
export async function cleanUp(isDryRun: boolean, called: Called): Promise<ToolAnswer> {
  const { store, caller: { session } } = called;
  const ids = await idsKept(sessionRecord.place, store);
  let found = await foundOf(ids, ids, store);
  const notKnown = found.flatMap(({ session: one, fault }): Says => (fault === null ? [] : [{ message: "takers-not-known", facts: { session: one, record: pathIn(store.protected.path, pathOf(store.protected, sessionRecord.place, { session: one }).names.join("/")), fault } }]));
  const refusals = consult(CLEANUP, { session, found }, openedIn(CLEANUP, called), "never");
  if (refusals.length > 0) return not(...refusals, ...notKnown);

  const isToGo = (one: SessionId): boolean => deadSessionsCleanedUp.decide({ session, found }).includes(one);
  const faults: Says[number][] = [];
  const removed: SessionId[] = [];
  for (const one of ids.filter(isToGo)) {
    if (!isDryRun) {
      const [now] = await foundOf([one], ids, store);
      found = found.map((before) => (before.session === one && now !== undefined ? now : before));
      if (!isToGo(one)) continue;
    }
    const fault = isDryRun ? null : await removalOf(one, called);
    if (fault === null) removed.push(one);
    else faults.push({ message: "session-not-removed", facts: { session: one, fault } });
  }
  const stays = (why: (one: Found) => boolean): readonly string[] => found.filter((one) => !removed.includes(one.session) && !isToGo(one.session) && why(one)).map((one) => one.session);
  const living = (one: Found): boolean => one.session === session || one.core === "alive";
  return {
    did: faults.length === 0,
    says: [{
      message: "sessions-cleaned-up",
      facts: { isDryRun, removed, living: stays(living), unknown: stays((one) => !living(one) && one.core === "unknown"), bound: stays((one) => !living(one) && one.core === "dead") },
    }, ...faults],
  };
}

/** The sessions whose agents this one took over. Where its record is damaged any of them may be meant, so all are. */
async function takenOverBy(session: SessionId, all: readonly SessionId[], store: Store): Promise<Pick<Found, "tookFrom" | "fault">> {
  const entries = await tried(recordAt(sessionRecord, { session }, store, failsOnUnread));
  return entries.ok ? { tookFrom: entriesOfKind(entries.value, "agent-adopted").map(({ from }) => from), fault: null } : { tookFrom: all, fault: entries.error };
}

/** Why what the session left is still there, or null where all of it is gone. */
async function removalOf(session: SessionId, working: Working): Promise<string | null> {
  for (const format of KEPT) {
    const fault = notKept(await apply(clearFolder(format, { session }), working));
    if (fault !== null) return fault;
  }
  return null;
}
