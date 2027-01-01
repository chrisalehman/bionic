// The one clock. It is handed to whatever needs the time, so a test hands in its own; the machine's is the one that ships.
import { performance } from "node:perf_hooks";
import { type Timestamp, timestampAt } from "../core/time.ts";

export interface Clock {
  /** The moment it is. It moves when the machine's clock is set, so how long a thing took is never read from it. */
  readonly now: () => Timestamp;
  /** Seconds, with their parts, since a moment that stays the same while the program runs. Setting the machine's clock does not move it. */
  readonly passed: () => number;
}

export const clock: Clock = {
  now: () => {
    const now = timestampAt(Date.now() / 1000);
    if (!now.ok) throw new Error("the machine's clock stands outside the years 0 to 9999");
    return now.value;
  },
  passed: () => performance.now() / 1000,
};
