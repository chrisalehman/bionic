// The deadline of a call, and the end of a program that outlives it. Only a program the core itself started for the call is ended, by
// the handle its start gave: a process a record names is asked about in the system's list and never signalled.
import type { Child, Deadline } from "./start.ts";

/** How long a program may take to end after each signal, in milliseconds. */
const PATIENCE = 1000;

/** A deadline so many milliseconds from now, or as soon as the answer is no longer wanted. */
export function deadlineIn(ms: number, over?: AbortSignal): Deadline {
  const time = after(ms, over);
  return {
    ...time,
    holds: async (child) => {
      await time.passed;
      return end(child);
    },
  };
}

/** Asks a program to end, so that it can tidy up, and makes one that does not. Whether it has ended. */
async function end(child: Child): Promise<boolean> {
  for (const signal of ["SIGTERM", "SIGKILL"] as const) {
    if (child.hasEnded()) return true;
    child.kill(signal);
    await Promise.race([child.ended, after(PATIENCE).passed]);
  }
  return child.hasEnded();
}

/** The timer keeps no program running: what is waited for does. */
function after(ms: number, over?: AbortSignal): Pick<Deadline, "passed" | "isPast"> {
  let past = false;
  const passed = new Promise<void>((resolve) => {
    const pass = (): void => { past = true; resolve(); };
    setTimeout(pass, ms).unref();
    if (over?.aborted === true) pass();
    over?.addEventListener("abort", pass, { once: true });
  });
  return { passed, isPast: () => past };
}
