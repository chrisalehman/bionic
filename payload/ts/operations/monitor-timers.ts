// When the core does its own work: a pass of the monitor each time the configured interval has passed, and a measuring of the cores in
// use more often than that, so that no guardrail waits for one. The core that answers the events is the process all of it runs in, so a
// core that starts again sets its timers again, and nothing of them is left once it has ended. A pass is handed the store, a clock and
// its sender and nothing else of the core, so that to make it on a second thread would be a change of this file alone.
import type { SessionId } from "../core/ids.ts";
import { FIGURE_SECONDS } from "../domain/admission/capacity.ts";
import { longestPass, timeBetweenPasses } from "../domain/monitor/what-stands.ts";
import type { Clock } from "../system/clock.ts";
import type { Look } from "../system/load.ts";
import type { Project } from "../system/store.ts";
import type { Working } from "./apply.ts";
import { checkoutOf } from "./checkout.ts";
import { tried } from "./kept.ts";
import { keepCoresInUse, keepFailure, type NamedSession, pass, type PassMeans } from "./monitor.ts";
import { configurationOf } from "./run-read.ts";

/** The session an event names, as the timers are told of it. */
export interface HeardSession {
  readonly session: SessionId;
  /** Null where the event names none. */
  readonly transcript: string | null;
  /** Who was at what the event tells of. An agent goes on after the session's turn has ended, so what one does is no sign of that turn. */
  readonly by: "main-thread" | "agent";
}
export interface Timers {
  readonly heard: (session: HeardSession) => void;
}
export interface TimerMeans extends Working, Pick<PassMeans, "send" | "longestCall"> {
  readonly project: Project;
  readonly look?: Look;
}

/** The seconds between two measurings. Three fall into the time a figure is good for, so that one that fails leaves no guardrail without. */
const BETWEEN_MEASURINGS = FIGURE_SECONDS / 3;

/** Sets both timers, and gives what tells them which session the core serves. They end with `over`, and so does what a firing has under way. */
export async function setTimers({ clock: given, store, over, project, send, longestCall, look }: TimerMeans): Promise<Timers> {
  const clock = endingWith(over, given);
  const working: Working = { clock, store, over };
  let named: NamedSession | null = null;
  // Kept from one firing to the next are when the next is due and how many have failed, and of what a pass found nothing.
  let interval = await firstInterval(project);
  let failures = 0;
  let isToldOfThem = false;

  async function onePass(): Promise<void> {
    const [serves, began] = [named, clock.passed()];
    const until = began + longestPass(interval);
    const limit = givenUpAt(until, working);
    const made = await tried(Promise.race([pass(serves, { ...working, over: limit.over, until, send, longestCall }), limit.reached]));
    limit.callOff();
    if (over.aborted) return;
    if (made.ok) {
      interval = made.value ?? interval;
      failures = 0;
      isToldOfThem = false;
    } else if (serves !== null) {
      failures += 1;
      const took = clock.passed() - began;
      isToldOfThem = await keepFailure(serves, { failures, last: began + took >= until ? "too-long" : "fault", fault: made.error, tookMs: Math.round(took * 1000) }, { ...working, longestCall, isToldOf: isToldOfThem });
    }
  }

  repeating(clock, () => BETWEEN_MEASURINGS, () => keepCoresInUse(working, look))();
  clock.after(interval, repeating(clock, () => interval, onePass));
  return {
    heard: ({ session, transcript, by }) => {
      const before = named?.session === session ? named : null;
      named = { session, transcript: transcript ?? before?.transcript ?? null, heardAt: by === "main-thread" ? clock.now() : before?.heardAt ?? null };
    },
  };
}

/**
 * The seconds until the first pass, by the configuration of the main checkout. A project whose disk does not say where that is keeps the
 * core from nothing: the usual time stands until a pass has read the run's own project, and a pass tells of what it cannot read.
 */
async function firstInterval(project: Project): Promise<number> {
  const configuration = await tried((async () => configurationOf(checkoutOf(project).main))());
  return configuration.ok ? configuration.value.interval : timeBetweenPasses.decide({ setting: "watch-interval", seconds: null });
}

/**
 * The firing of a timer that sets itself again. One that finds the work of an earlier one still under way starts none. Work that throws
 * has nobody to tell: what it did not keep stays as old as it is, which whoever reads it sees by its time, and the next firing tries again.
 */
function repeating(clock: Clock, seconds: () => number, work: () => Promise<void>): () => void {
  let isUnderWay = false;
  return function fire() {
    clock.after(seconds(), fire);
    if (isUnderWay) return;
    isUnderWay = true;
    void tried(work()).then(() => { isUnderWay = false; });
  };
}

/** A clock whose waits are all called off once the core is over, for one that still waited would keep its process alive. */
function endingWith(over: AbortSignal, clock: Clock): Clock {
  const waits = new Set<() => void>();
  over.addEventListener("abort", () => { for (const callOff of waits) callOff(); });
  return {
    now: clock.now, passed: clock.passed,
    after: (seconds, work) => {
      if (over.aborted) return () => {};
      const callOff = clock.after(seconds, () => { waits.delete(callOff); work(); });
      waits.add(callOff);
      return () => { waits.delete(callOff); callOff(); };
    },
  };
}

/**
 * The end of the time a pass has. A pass reads the clock between its steps, and one that hangs in a step never comes to that: it is then
 * left where it is, what it started is stopped, and it can change nothing more.
 */
function givenUpAt(until: number, { clock, over }: Working): { readonly over: AbortSignal; readonly reached: Promise<never>; readonly callOff: () => void } {
  const limit = new AbortController();
  const stop = (): void => limit.abort();
  const reached = new Promise<void>((resolve) => { limit.signal.addEventListener("abort", () => resolve()); }).then((): never => { throw new Error("the pass was given up"); });
  const callOff = clock.after(until - clock.passed(), stop);
  over.addEventListener("abort", stop);
  return { over: limit.signal, reached, callOff: () => { callOff(); over.removeEventListener("abort", stop); } };
}
