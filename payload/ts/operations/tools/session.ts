// What the tools on a session do: which sessions worked on a run, what waits to be done in the one the session directs, what its last
// held turn was told of, what it leaves undone and why, the session's activation by hand, and the removal of what dead sessions left.
import { consult } from "../../core/consult.ts";
import type { OwnedPath, RunName, SessionId } from "../../core/ids.ts";
import { activationIsForThisProject, deadSessionsCleanedUp, noActivationWithoutFolder, noCleanupWithNothingDead } from "../../domain/agents/rules.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import { actionStandsToBeAcknowledged, factsOf, type NewsAndActions, newsAndActions, type Seen } from "../../domain/monitor/news-and-actions.ts";
import { entriesOfKind } from "../../domain/run/entries.ts";
import { callHasAnOpenRun, runCanBeRead } from "../../domain/run/rules.ts";
import { notKept } from "../../formats/change.ts";
import { pathOf } from "../../formats/format.ts";
import { liveSession } from "../../formats/home-store/live-session.ts";
import { turnRequest } from "../../formats/home-store/turn-request.ts";
import { runRecord } from "../../formats/records/run-record.ts";
import { sessionRecord } from "../../formats/records/session-record.ts";
import { readEnvironment } from "../../system/environment.ts";
import { removeOwned } from "../../system/files.ts";
import { gitFolderOver, holds, resolved, standing } from "../../system/paths.ts";
import type { Store } from "../../system/store.ts";
import { opening } from "../activation.ts";
import { faultOf, folderOf, type Means } from "../apply.ts";
import type { Called, ToolAnswer } from "../caller.ts";
import { checkoutOf, known, projectOf } from "../checkout.ts";
import { failsOnUnread, idsKept, recordAt, tried } from "../kept.ts";
import { addToRun, runNamed, runsOf } from "../runs.ts";
import { readingOf, whatIsSeen } from "../seen.ts";
import { addToSession, livenessOfSessions, sessionOf } from "../sessions.ts";

type Says = ToolAnswer["says"];
const did = (...says: Says): ToolAnswer => ({ did: true, says });
const didNot = (...says: Says): ToolAnswer => ({ did: false, says });

// ---- the sessions of a run

/** Each session that took the run up, in the order of their first times. */
export async function sessionsOfRun(asked: RunName | null, store: Store): Promise<ToolAnswer> {
  if (asked === null) {
    const { runs, unread } = await runsOf(store);
    const open = runs.filter(({ closed }) => closed === null).map(({ run }) => run);
    return didNot({ message: "run-not-named", facts: { open } }, ...toldUnread(unread));
  }
  const found = await runNamed(asked, store);
  if (found.is === "none") throw new Error(`the run ${asked} was taken away while it was read`);
  if (found.is === "not-read") return didNot(...consult([runCanBeRead] as const, found.reading, [], "never"));
  const { run, orchestrator } = found.run;
  const taken = entriesOfKind(await recordAt(runRecord, { run }, store, failsOnUnread), "orchestrator-named");
  const first = new Map(taken.toReversed().map(({ session, at }) => [session, at]));
  const sessions = [...new Set(taken.map(({ session }) => session))];
  if (sessions.length === 0) return did({ message: "run-without-sessions", facts: { run } });
  return did(...sessions.map((session) => ({ message: "session-of-run", facts: { run, session, since: first.get(session) ?? "", directs: session === orchestrator } }) as const));
}
const toldUnread = (unread: readonly string[]): Says => (unread.length === 0 ? [] : [{ message: "runs-not-read", facts: { runs: unread } }]);

// ---- what waits to be done

interface Standing extends NewsAndActions {
  readonly run: RunName;
  readonly seen: Seen;
}
/** What stands in the run the session directs, or what is answered where nothing can be said of it. */
async function standingIn(session: SessionId, means: Means): Promise<Standing | ToolAnswer> {
  const { of } = await whatIsSeen({ session, running: null }, means);
  if (of.is === "none") return did({ message: "session-without-run", facts: {} }, ...toldUnread((await runsOf(means.store)).unread));
  if (of.is === "several") return didNot(...consult([callHasAnOpenRun] as const, { of: { found: "several", runs: of.runs }, runs: [] }, [], "never"));
  const cannot = consult([runCanBeRead] as const, readingOf(of), [], "never");
  if (cannot.length > 0 || of.seen === null) return didNot(...cannot);
  return { run: of.run, seen: of.seen, ...newsAndActions(of.seen) };
}

type Stands = NewsAndActions["standing"][number];
function told(one: Stands, { actions }: NewsAndActions): Says {
  const action = actions.find(({ message }) => message === one.message);
  return [{ message: "pending-action", facts: { action: one.message.message, about: one.about, stands: action === undefined ? "news" : action.isHeld ? "held" : "to-do" } }, { found: one.message }];
}

export async function pendingIn({ caller: { session }, ...means }: Called): Promise<ToolAnswer> {
  const now = await standingIn(session, means);
  if ("says" in now) return now;
  // What is to be done comes before what there is to know.
  const isAction = (one: Stands): boolean => now.actions.some(({ message }) => message === one.message);
  const all = [...now.standing.filter(isAction), ...now.standing.filter((one) => !isAction(one))];
  return all.length === 0 ? did({ message: "nothing-pending", facts: { run: now.run } }) : did(...all.flatMap((one) => told(one, now)));
}

// ---- what the last held turn was told of

/** A turn is held once at most, so what a turn was told of is what was told since it began. */
export async function lastNoticeIn({ caller: { session }, ...means }: Called): Promise<ToolAnswer> {
  const now = await standingIn(session, means);
  if ("says" in now) return now;
  const { run, seen } = now;
  const all = seen.run.pendingActionsTold.filter(({ at }) => at >= seen.takenUpAt);
  const last = all.at(-1);
  if (last === undefined) return did({ message: "no-turn-was-held", facts: { run } });
  const turns = entriesOfKind(await recordAt(sessionRecord, { session }, means.store, failsOnUnread), "turn-started");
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
  readonly why: string;
}
/** All of it stands, or nothing is recorded: whoever acknowledges several together means what they were shown together. */
export async function acknowledge({ action, subjects, why }: Left, { call, caller: { session }, ...working }: Called): Promise<ToolAnswer> {
  const now = await standingIn(session, working);
  if ("says" in now) return now.did ? didNot(...now.says) : now;
  const { run, standing } = now;
  const all = subjects.length === 0 ? [""] : [...new Set(subjects)];
  const refusals = all.flatMap((about) => consult([actionStandsToBeAcknowledged] as const, { action, about, standing }, [], "never"));
  if (refusals.length > 0) return didNot(...refusals);
  const says: Says[number][] = [];
  for (const one of standing.filter(({ message, about }) => message.message === action && all.includes(about))) {
    const { about } = one;
    const fault = notKept(await addToRun(run, session, { kind: "pending-action-acknowledged", action, about, facts: factsOf(one), reason: why }, working, call));
    if (fault !== null) return didNot(...says, { message: "action-not-acknowledged", facts: { action, about, fault } });
    says.push({ message: "action-acknowledged", facts: { action, about, why } });
  }
  return did(...says);
}

// ---- the activation by hand

/** What the entry of an activation names in the place of the page that led to it. */
const BY_HAND = "session_activate";

/** The root is a folder of the project this session's store is of, for no event of this session reads what another project's store holds. */
export async function activateByHand(root: string | null, { call, caller: { session }, ...working }: Called): Promise<ToolAnswer> {
  const project = projectOf(readEnvironment());
  if (!project.ok) throw new Error(`${project.error.name} holds no whole path in the environment`);
  const { main, gitFolder } = checkoutOf(project.value);
  const folder = known(resolved(root ?? project.value.folder));
  const found = known(standing(folder))?.isDirectory() === true;
  const isOfProject = found && known(gitFolderOver(folder)) === gitFolder && (gitFolder !== null || holds(main, folder));
  const refusals = consult([noActivationWithoutFolder, activationIsForThisProject] as const, { folder, found, project: main, isOfProject }, [], "at-first-refusal");
  if (refusals.length > 0) return didNot(...refusals);

  if (isActive(await sessionOf(session, working.store))) return did({ message: "session-is-active", facts: { session, project: main } });
  const kept = await addToSession(session, { kind: "session-activated", page: BY_HAND }, working, call);
  const fault = notKept(kept);
  if (fault !== null) return didNot({ message: "session-not-activated", facts: { session, fault } });
  const { context = [], messages = [] } = await opening(session, { kept, isNew: true }, working);
  return did({ message: "session-was-activated", facts: { session, project: main } }, ...context, ...messages);
}

// ---- what dead sessions left

/** What a session keeps, each in a folder of its own. The record stands last: a removal that stops half-way leaves it, so that the next one finds the session again. */
const KEPT = [turnRequest, liveSession, sessionRecord] as const;
const folderOfSession = (format: (typeof KEPT)[number], session: SessionId, store: Store): OwnedPath => {
  const { owner, names } = pathOf(folderOf(store, format), format.place, { session });
  return { owner, names: names.slice(0, -1) };
};

/**
 * Removes what sessions left whose process is dead, and says of every other one why it stays. What stands of a session in the folder
 * that all projects share is removed with it, and is no reason to look at a session: it may be another project's.
 */
export async function cleanUp(isDryRun: boolean, { caller: { session }, store }: Called): Promise<ToolAnswer> {
  const ids = await idsKept(sessionRecord.place, store);
  const liveness = await livenessOfSessions(ids, store);
  const found = await Promise.all(ids.map(async (one) => ({ session: one, core: liveness.get(one) ?? "unknown" as const, tookFrom: await tookFrom(one, ids, store) })));
  const refusals = consult([noCleanupWithNothingDead] as const, { session, found }, [], "never");
  if (refusals.length > 0) return didNot(...refusals);

  const removable = deadSessionsCleanedUp.decide({ session, found });
  const faults: Says[number][] = [];
  const removed: SessionId[] = [];
  for (const one of removable) {
    const fault = isDryRun ? null : await removalOf(one, store);
    if (fault === null) removed.push(one);
    else faults.push({ message: "session-not-removed", facts: { session: one, fault } });
  }
  const stays = (why: (one: (typeof found)[number]) => boolean): readonly string[] => found.filter((one) => !removable.includes(one.session) && why(one)).map((one) => one.session);
  const living = (one: (typeof found)[number]): boolean => one.session === session || one.core === "alive";
  return {
    did: faults.length === 0,
    says: [{
      message: "sessions-cleaned-up",
      facts: { isDryRun, removed, living: stays(living), unknown: stays((one) => !living(one) && one.core === "unknown"), bound: stays((one) => !living(one) && one.core === "dead") },
    }, ...faults],
  };
}

/** The sessions whose agents this one took over. Where its record is damaged any of them may be meant, so all are. */
async function tookFrom(session: SessionId, all: readonly SessionId[], store: Store): Promise<readonly SessionId[]> {
  const entries = await tried(recordAt(sessionRecord, { session }, store, failsOnUnread));
  return entries.ok ? entriesOfKind(entries.value, "agent-adopted").map(({ from }) => from) : all;
}

/** Why what the session left is still there, or null where all of it is gone. */
async function removalOf(session: SessionId, store: Store): Promise<string | null> {
  for (const format of KEPT) {
    const gone = await removeOwned(folderOfSession(format, session, store));
    if (!gone.ok) return faultOf(gone.error);
  }
  return null;
}
