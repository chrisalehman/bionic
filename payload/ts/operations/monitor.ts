// The monitor: the core's periodic check of the run its session directs. One pass reads what stands, has the one function of the domain
// say what follows, and makes the changes that asks for. It keeps nothing for the next pass, which works everything out anew, and it is
// handed its clock and its sender, so that it is the same pass wherever it runs. When it runs is the timers' to say.
import type { SessionId } from "../core/ids.ts";
import { slotsOfClosedAgentsGivenBack } from "../domain/admission/slot-rules.ts";
import { newsAndActions } from "../domain/monitor/news-and-actions.ts";
import { entryOfAction, type PassNotice, turnAndNotices } from "../domain/monitor/turn-and-notice.ts";
import type { Notification } from "../domain/monitor/types.ts";
import { type Change, type ChangeResult, clearValue, replaceValue } from "../formats/change.ts";
import { type CoresInUse, coresInUse } from "../formats/home-store/cores-in-use.ts";
import { machineSettings } from "../formats/home-store/machine-settings.ts";
import { monitorPass } from "../formats/home-store/monitor-pass.ts";
import { turnRequest } from "../formats/home-store/turn-request.ts";
import { type Look, measureCoresInUse } from "../system/load.ts";
import type { Store } from "../system/store.ts";
import { admissionEntries, endSlots } from "./admission.ts";
import { apply, type Working } from "./apply.ts";
import { byThisCore } from "./caller.ts";
import { failsOnUnread, tried, valueAt } from "./kept.ts";
import { addToRun } from "./runs.ts";
import { changeOf, type WhatIsSeen, whatIsSeen } from "./seen.ts";

/** The session the core serves, as an event named it. */
export interface NamedSession {
  readonly session: SessionId;
  /** Its transcript, which is written to as long as the session is at something. Null where no event named it. */
  readonly transcript: string | null;
}
/** Sends one notification to the principal's phone, and gives why it did not go, or null where it went. It reads the topic itself and keeps nothing. */
export type Send = (notification: Notification<PassNotice>) => Promise<string | null>;
export interface PassMeans extends Working {
  readonly send: Send;
  /** The longest a shell call of the session may last, in milliseconds, where it is set. */
  readonly longestCall: number | null;
}

/**
 * Makes one pass, and gives the seconds until the next. Before an event has named the session there is nothing to read, and it gives null
 * at once. What fails of one part keeps nothing from the others: it is thrown once they are done.
 */
export async function pass(named: NamedSession | null, means: PassMeans): Promise<number | null> {
  if (named === null) return null;
  const began = means.clock.passed();
  const seen = await whatIsSeen({ session: named.session, running: null }, means);
  const slots = await tried(giveSlotsBack(seen, means));
  const told = await tried(askForATurn(named, seen, means));
  const pendingActions = told.ok ? [...told.value] : [];
  const kept = await byThisCore(means, (by) => replaceValue(monitorPass, { session: named.session }, { ...by, tookMs: Math.round((means.clock.passed() - began) * 1000), pendingActions }));
  const faults = [slots, told].flatMap((one) => (one.ok ? [] : [one.error])).concat(notDone(kept) ?? []);
  if (faults.length > 0) throw new Error(`the monitor's pass was not made whole: ${faults.join("; ")}`);
  return "seen" in seen.of && seen.of.seen !== null ? seen.of.seen.interval : null;
}

const notDone = (result: ChangeResult): string | null => (result.gave === "done" ? null : result.gave === "failed" ? result.why : result.gave);
async function done(change: Change, working: Working): Promise<void> {
  const fault = notDone(await apply(change, working));
  if (fault !== null) throw new Error(fault);
}

/** An agent's end may never have been reported. Its slot then stands until its entry is closed, and is given back here. */
async function giveSlotsBack({ held }: WhatIsSeen, means: PassMeans): Promise<void> {
  const ends = slotsOfClosedAgentsGivenBack.decide({ entries: await admissionEntries(means.store), agents: held.map(({ entry }) => entry) });
  await endSlots(ends, means);
}

/** Leaves the turn request, or takes it away, and notifies the principal. It gives what the session has to do, by the name of each action. */
async function askForATurn({ session, transcript }: NamedSession, { session: { turn }, settings, of }: WhatIsSeen, means: PassMeans): Promise<readonly string[]> {
  const { clock, store, longestCall } = means;
  // One that cannot be read asks for nothing, and the next one takes its place.
  const request = await valueAt(turnRequest, { session }, store, () => {});
  if (of.is === "none" || of.is === "several") {
    // With no run nothing is due, and a request that was left for one would start a turn for nothing.
    if (request !== null) await done(clearValue(turnRequest, { session }), means);
    return [];
  }
  if (of.seen === null) throw new Error(`what began the run ${of.run} is ${of.is}`);
  const { now, run, questions } = of.seen;
  const { actions } = newsAndActions(of.seen);
  const own = await tried(valueAt(machineSettings, {}, store, failsOnUnread));
  const { turnRequest: what, notify } = turnAndNotices({
    now, session: { turn, lastSign: transcript === null ? null : changeOf(transcript), longestCall }, requestedAt: request?.at ?? null, actions, run, questions,
    // No record says what a question holds up, so none is taken to hold up everything.
    waitsOnlyOnThePrincipal: false, repeats: settings["notify-repeat"] ?? [],
    to: own.ok ? own.value?.notifications ?? null : null,
  });
  if (what === "ask") await done(replaceValue(turnRequest, { session }, { at: clock.now() }), means);
  if (what === "take-away") await done(clearValue(turnRequest, { session }), means);
  await sendAll(notify, { session, run: run.run }, means);
  if (!own.ok) throw new Error(own.error);
  return actions.map(entryOfAction);
}

/** Each is recorded by what it is about as soon as it was tried, so that none is sent twice. After one that did not go the others wait for the next pass. */
async function sendAll(notifications: readonly Notification<PassNotice>[], { session, run }: { readonly session: SessionId; readonly run: Parameters<typeof addToRun>[0] }, means: PassMeans): Promise<void> {
  for (const notification of notifications) {
    if (means.over.aborted) return;
    const failure = await means.send(notification);
    for (const about of notification.about) {
      const fault = notDone(await addToRun(run, session, { kind: "notification-sent", about, failure }, means));
      if (fault !== null) throw new Error(fault);
    }
    if (failure !== null) return;
  }
}

// ---- the cores in use

/**
 * Measures the cores in use and keeps the figure for whoever asks. It takes as long as the measuring, so the core's faster timer alone
 * calls it, and no event and no tool waits for it. Where nothing could be measured the last figure stays, and its time says how old it is.
 */
export async function keepCoresInUse(working: Working, look?: Look): Promise<void> {
  const measured = await measureCoresInUse(working.clock, look);
  if (measured.ok) await done(replaceValue(coresInUse, {}, measured.value), working);
}
/** The figure as it was kept last, for a caller that only reports: it never waits for a measuring. Null where none can be read, which is not an idle machine. */
export const coresInUseKept = (store: Store): Promise<CoresInUse | null> => valueAt(coresInUse, {}, store, () => {});
