// What the landings of a run came to: how each went, how long it took from ready to landed and what that time went into, and what was done
// by hand beside the queue. All of it is worked out from entries that others added.
import type { Id, TaskId } from "../../core/ids.ts";
import { chooses, tells } from "../../core/rule.ts";
import type { Timestamp } from "../../core/time.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { AgentEntry } from "../agents/types.ts";
import { type MadeTestRun, testRunEvidence } from "../evidence/test-runs.ts";
import { landingByHandLeavesItsReason } from "../landing/by-hand.ts";
import { countedIn, type RecordedRun, secondsFrom } from "./run-of-a-report.ts";
import type { ActsByHand, LandingChecks, LandingParts, LandingReport, ReturnedLanding, TaskLanding } from "./types.ts";

// ---- one task's way to its landing

/** A merge that was made to be tested and landed, from then until it landed, came back or was made again. */
interface TestedMerge {
  readonly commit: Id<"commit">;
  readonly from: Timestamp;
  /** Null while it waits. */
  readonly to: Timestamp | null;
}
interface WayToLand {
  readonly wasReady: boolean;
  readonly landing: TaskLanding | null;
  readonly returns: readonly ReturnedLanding[];
  readonly merges: readonly TestedMerge[];
}

const NO_TIME: LandingParts = { queued: 0, checked: 0, reworked: 0 };
const inMinutes = (seconds: number): number => seconds / 60;

type Landed = Extract<RunEntry["entry"], { readonly kind: "landed" }>;
/** The landing tool prepares a landing by hand as it does any other, and what it leaves beside the entry is all that tells the two apart. */
const actionOf = (landed: Landed): string | undefined => landingByHandLeavesItsReason.decide({ landed, why: "" })?.action;
const actionsIn = (counted: readonly RunEntry[]): readonly string[] => counted.flatMap(({ entry }) => (entry.kind === "manual-action" ? [entry.action] : []));

/**
 * The way of one task, from its own entries. Its time begins when it is first said ready, and is then of one of three parts at each moment:
 * it waits in the queue, its merge is tested, or it is worked on again. A task that was dropped and begun anew begins its time anew.
 */
function wayToLand(task: TaskId, entries: readonly RunEntry[], byHand: readonly string[]): WayToLand {
  // The orchestrator may make a record itself with no agent started, and a task that changes files never lands unstarted.
  let worktree: Id<"worktree"> | null = null;
  let readyAt: Timestamp | null = null;
  let parts = NO_TIME;
  let now: { readonly in: keyof LandingParts; readonly since: Timestamp } | null = null;
  let prepared: Id<"commit"> | null = null;
  let landing: TaskLanding | null = null;
  const returns: { readonly at: Timestamp; readonly reason: string; readonly reworkedSeconds: number | null }[] = [];
  const merges: TestedMerge[] = [];

  const goOnTo = (next: keyof LandingParts, at: Timestamp): void => {
    if (now !== null) parts = { ...parts, [now.in]: parts[now.in] + inMinutes(secondsFrom(now.since, at)) };
    now = { in: next, since: at };
    const merge = merges.at(-1);
    if (merge?.to === null) merges.splice(-1, 1, { ...merge, to: at });
  };

  for (const { at, entry } of entries) {
    switch (entry.kind) {
      case "task-started":
        ({ worktree } = entry);
        // Before it was ever ready this is the work itself, which is no part of a landing.
        if (readyAt !== null) goOnTo("reworked", at);
        prepared = null;
        break;
      case "task-dropped":
        // It closes a merge that waited.
        goOnTo("queued", at);
        [readyAt, now, prepared, parts] = [null, null, null, NO_TIME];
        break;
      case "task-ready": {
        readyAt ??= at;
        const last = returns.at(-1);
        if (last?.reworkedSeconds === null) returns.splice(-1, 1, { ...last, reworkedSeconds: secondsFrom(last.at, at) });
        // Said again while it waits or is tested, it stays where it is.
        if (prepared === null) goOnTo("queued", at);
        break;
      }
      case "landing-prepared":
        goOnTo("checked", at);
        prepared = entry.commit;
        merges.push({ commit: entry.commit, from: at, to: null });
        break;
      case "landing-returned":
        goOnTo("reworked", at);
        prepared = null;
        returns.push({ at, reason: entry.reason, reworkedSeconds: null });
        break;
      case "landed": {
        goOnTo("queued", at);
        const isThroughTheQueue = prepared === entry.commit && !byHand.some((action) => action === actionOf(entry));
        const how = worktree === null ? "no-files" : isThroughTheQueue ? "queue" : "by-hand";
        const went = how === "queue" && readyAt !== null ? { minutes: inMinutes(secondsFrom(readyAt, at)), parts } : { minutes: null, parts: null };
        landing = { task, at, how, ...went, returned: returns.length };
        break;
      }
    }
  }
  return { wasReady: entries.some(({ entry }) => entry.kind === "task-ready"), landing, returns: returns.map(({ reason, reworkedSeconds }) => ({ task, reason, reworkedSeconds })), merges };
}

/** The ways of the tasks there are entries of, in the order of the first entry of each. `byHand` is what was recorded as done by hand in the whole run. */
function waysToLand(counted: readonly RunEntry[], byHand: readonly string[]): readonly WayToLand[] {
  const ofTasks = Map.groupBy(counted, ({ entry }) => {
    switch (entry.kind) {
      case "task-started": case "task-dropped": case "task-ready": case "landing-prepared": case "landing-returned": case "landed": return entry.task;
      default: return null;
    }
  });
  return [...ofTasks].flatMap(([task, entries]) => (task === null ? [] : [wayToLand(task, entries, byHand)]));
}

/** In the order they landed. */
const landingsIn = (ways: readonly WayToLand[]): readonly TaskLanding[] =>
  ways.flatMap(({ landing }) => (landing === null ? [] : [landing])).toSorted((a, b) => secondsFrom(b.at, a.at));

// ---- all of them

/** The value that so large a share of them is not above, read between the two next to it. Null where there are none. */
function valueAt(share: number, values: readonly number[]): number | null {
  const sorted = values.toSorted((a, b) => a - b);
  const place = share * (sorted.length - 1);
  const below = sorted[Math.floor(place)];
  return below === undefined ? null : below + ((sorted[Math.ceil(place)] ?? below) - below) * (place - Math.floor(place));
}

/** What the tests showed that were run on a merge while it waited to land. Another run on the same commit is no check of a landing. */
function checksOf(merges: readonly TestedMerge[], made: readonly MadeTestRun[]): LandingChecks {
  const checks = merges.map(({ commit, from, to }) =>
    made.filter(({ run: { intended } }) => intended.state?.commit === commit && intended.at >= from && (to === null || intended.at <= to)).map(({ run, shown }) => testRunEvidence(run, shown).shows));
  const howMany = (shows: "passed" | "failed" | "nothing"): number => checks.flat().filter((one) => one === shows).length;
  const passedAfterFailing = checks.filter((all) => all.includes("failed") && all.lastIndexOf("passed") > all.indexOf("failed")).length;
  return { passed: howMany("passed"), failed: howMany("failed"), nothing: howMany("nothing"), passedAfterFailing };
}

interface Landings {
  readonly run: RecordedRun;
  /** The test runs of the run's project, in the order of their results. */
  readonly made: readonly MadeTestRun[];
  /** The last moment that counts. Null for all there is. */
  readonly until: Timestamp | null;
  /** The tasks it is about. Null for all of them. */
  readonly among: readonly TaskId[] | null;
}
export function landingReportOf({ run, made, until, among }: Landings): LandingReport {
  const counted = countedIn(run);
  const ways = waysToLand(counted.filter(({ at, entry }) => (until === null || at <= until) && (among === null || ("task" in entry && among.some((task) => task === entry.task)))), actionsIn(counted));
  const tasks = landingsIn(ways);
  const timed = tasks.flatMap(({ task, minutes, parts }) => (minutes === null || parts === null ? [] : [{ task, minutes, parts }]));
  const slowest = timed.reduce<(typeof timed)[number] | null>((most, one) => (most === null || one.minutes > most.minutes ? one : most), null);
  const median = (part: keyof LandingParts): number => valueAt(0.5, timed.map(({ parts }) => parts[part])) ?? 0;
  const returns = ways.flatMap((way) => way.returns);
  return {
    madeReady: ways.filter(({ wasReady }) => wasReady).length,
    landed: tasks.filter(({ how }) => how !== "no-files").length,
    returned: returns.length,
    byHand: tasks.filter(({ how }) => how === "by-hand").length,
    medianMinutes: valueAt(0.5, timed.map(({ minutes }) => minutes)),
    threeQuartersMinutes: valueAt(0.75, timed.map(({ minutes }) => minutes)),
    slowest: slowest === null ? null : { task: slowest.task, minutes: slowest.minutes },
    medianParts: slowest === null ? null : { queued: median("queued"), checked: median("checked"), reworked: median("reworked") },
    checks: checksOf(ways.flatMap(({ merges }) => merges), made),
    tasks,
    returns,
  };
}
export const landingReport = chooses({
  name: "landing-report",
  decides: "A landing takes the time from when its task is first said ready to when it lands through the queue. One by hand and a task that changes no file have no such time.",
  appliesTo: "tool",
  decide: landingReportOf,
});

export const landingsAreTold = tells({
  name: "landings-are-told",
  decides: "A landing report says how many tasks landed, how many of them by hand, and how many landings were sent back.",
  appliesTo: "tool",
  decide: ({ landed, byHand, returned }: LandingReport): { readonly landed: number; readonly byHand: number; readonly returned: number } | null =>
    landed + returned === 0 ? null : { landed, byHand, returned },
});

type Times = LandingParts & { readonly median: number; readonly threeQuarters: number; readonly slowest: number; readonly slowestTask: string };
export const landingTimesAreTold = tells({
  name: "landing-times-are-told",
  decides: "A landing report says how long the landings through the queue took, which was the slowest, and how much of it went into waiting, tests and work done again.",
  appliesTo: "tool",
  decide: ({ medianMinutes, threeQuartersMinutes, slowest, medianParts }: LandingReport): Times | null =>
    medianMinutes === null || threeQuartersMinutes === null || slowest === null || medianParts === null
      ? null
      : { median: medianMinutes, threeQuarters: threeQuartersMinutes, slowest: slowest.minutes, slowestTask: slowest.task, ...medianParts },
});

export const landingChecksAreTold = tells({
  name: "landing-checks-are-told",
  decides: "A landing report says what the tests run on the merges showed, and how many merges passed after they had failed with nothing changed.",
  appliesTo: "tool",
  decide: ({ checks }: LandingReport): LandingChecks | null => (checks.passed + checks.failed + checks.nothing === 0 ? null : checks),
});

type OfTask = LandingParts & { readonly task: string; readonly at: string; readonly minutes: number; readonly returned: number };
export const landingIsTold = tells({
  name: "landing-is-told",
  decides: "Each landing through the queue has a line of its own, with its time and what that went into.",
  appliesTo: "tool",
  decide: ({ task, at, minutes, parts, returned }: TaskLanding): OfTask | null => (minutes === null || parts === null ? null : { task, at, minutes, ...parts, returned }),
});

export const landingByHandIsTold = tells({
  name: "landing-by-hand-is-told",
  decides: "Each landing by hand has a line of its own. It has no time, for bionic saw only its end.",
  appliesTo: "tool",
  decide: ({ task, at, how }: TaskLanding): { readonly task: string; readonly at: string } | null => (how === "by-hand" ? { task, at } : null),
});

// ---- what was done by hand

interface HandedTime {
  readonly run: RecordedRun;
  /** The agents that worked for the run. */
  readonly agents: readonly Pick<AgentEntry, "moreTime" | "takenOver">[];
  /** What was done at that moment is not counted. Null for all from the beginning. */
  readonly since: Timestamp | null;
  /** What was done at that moment is. Null for all there is. */
  readonly until: Timestamp | null;
}
export const actsByHand = chooses({
  name: "acts-by-hand",
  decides: "By hand is what went round bionic's own way: a landing without the queue, a refusal let through, a waiver, a halt, more time for an agent, an agent taken over, and what was recorded as done by hand.",
  appliesTo: "tool",
  decide: ({ run, agents, since, until }: HandedTime): ActsByHand => {
    const counts = ({ at }: { readonly at: Timestamp }): boolean => (since === null || at > since) && (until === null || at <= until);
    const counted = countedIn(run);
    const entries = counted.filter(counts);
    // A landing by hand is counted as one, so what it left beside its entry is no second act.
    const ofLandings = counted.flatMap(({ entry }) => (entry.kind === "landed" ? [actionOf(entry)] : []));
    const howMany = (kind: RunEntry["entry"]["kind"]): number => entries.filter(({ entry }) => entry.kind === kind).length;
    return {
      landings: landingsIn(waysToLand(counted, actionsIn(counted))).filter((one) => one.how === "by-hand" && counts(one)).length,
      overrides: howMany("override-given"), waivers: howMany("waiver-given"), halts: howMany("halt-given"),
      moreTime: agents.flatMap(({ moreTime }) => moreTime).filter(counts).length,
      takenOver: agents.flatMap(({ takenOver }) => takenOver).filter(counts).length,
      others: entries.flatMap(({ entry }) => (entry.kind === "manual-action" && !ofLandings.includes(entry.action) ? [`${entry.action}: ${entry.reason}`] : [])),
    };
  },
});

export const actsByHandAreTold = tells({
  name: "acts-by-hand-are-told",
  decides: "A landing report says how often bionic's own way was gone round, and each thing that was recorded as done by hand.",
  appliesTo: "tool",
  decide: (acts: ActsByHand): (ActsByHand & { readonly total: number }) | null => {
    const { landings, overrides, waivers, halts, moreTime, takenOver, others } = acts;
    const total = landings + overrides + waivers + halts + moreTime + takenOver + others.length;
    return total === 0 ? null : { ...acts, total };
  },
});

export const landingRules = [landingReport, landingsAreTold, landingTimesAreTold, landingChecksAreTold, landingIsTold, landingByHandIsTold, actsByHand, actsByHandAreTold] as const;
