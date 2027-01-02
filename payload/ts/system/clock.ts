// The one clock. It is handed to whatever needs the time, so a test hands in its own; the machine's is the one that ships.
import { performance } from "node:perf_hooks";
import { secondsOf, type Timestamp, timestampAt } from "../core/time.ts";

export interface Clock {
  /** The moment it is. It moves when the machine's clock is set, so how long a thing took is never read from it. */
  readonly now: () => Timestamp;
  /** Seconds, with their parts, since a moment that stays the same while the program runs. Setting the machine's clock does not move it. */
  readonly passed: () => number;
  /** Does the work once, when so many seconds have passed, and gives back what calls it off. */
  readonly after: (seconds: number, work: () => void) => () => void;
}

export const clock: Clock = {
  now: () => {
    const now = timestampAt(Date.now() / 1000);
    if (!now.ok) throw new Error("the machine's clock stands outside the years 0 to 9999");
    return now.value;
  },
  passed: () => performance.now() / 1000,
  after: (seconds, work) => {
    const timer = setTimeout(work, seconds * 1000);
    return () => clearTimeout(timer);
  },
};

/** A moment as a person at the machine reads it off a clock and a calendar. */
export interface LocalTime {
  /** Such as `2026-12-31`. */
  readonly day: string;
  readonly weekday: string;
  /** Such as `11:59 PM`. */
  readonly time: string;
}
const WEEKDAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"] as const;
/** The moment in the machine's own zone. What is kept and compared is never this but the timestamp. */
export function localTime(at: Timestamp): LocalTime {
  const here = new Date(secondsOf(at) * 1000);
  const [hour, filled] = [here.getHours(), (value: number, figures: number): string => String(value).padStart(figures, "0")];
  return {
    day: `${filled(here.getFullYear(), 4)}-${filled(here.getMonth() + 1, 2)}-${filled(here.getDate(), 2)}`, weekday: WEEKDAYS[here.getDay()] ?? "",
    time: `${hour % 12 === 0 ? 12 : hour % 12}:${filled(here.getMinutes(), 2)} ${hour < 12 ? "AM" : "PM"}`,
  };
}
/** The same in the words a sentence has for it. */
export function localMoment(at: Timestamp): string {
  const { day, time } = localTime(at);
  return `${day} ${time}`;
}
