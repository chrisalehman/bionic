// The deadline of a call, and the one place a signal is sent from. What is signalled is a program the core started for the call, by
// the identity kept since then and only once the deadline has passed. A process a kept file names is never one of these.
import type { ProcessIdentity } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { codeOf } from "../kit/fs.ts";
import { isRunning, type Processes, readProcesses, type Unlisted } from "./processes.ts";
import type { Child, Deadline } from "./start.ts";

type Signal = "SIGTERM" | "SIGKILL";
export interface NotSent {
  /** `no-one-process`: an id that addresses a group, every process or the system's first. `another`: not running, or its id is now another's. */
  readonly why: "no-one-process" | "unread" | "another" | "refused";
}

/** How long a program may take to end after each signal, and the list of processes to answer, in milliseconds. */
const PATIENCE = 1000;
/** When the identity of a program that still runs is read, in milliseconds. Most end sooner, and are not worth a second process. */
const SOON = 250;

/** A deadline so many milliseconds from now. */
export function deadlineIn(ms: number): Deadline {
  const time = after(ms);
  return {
    ...time,
    holds: async (child) => {
      let kept: Promise<ProcessIdentity | null> | undefined;
      const identity = (): Promise<ProcessIdentity | null> => (kept ??= identityOf(child));
      const soon = setTimeout(() => { void identity(); }, SOON);
      void child.ended.then(() => { clearTimeout(soon); });
      await time.passed;
      for (const signal of ["SIGTERM", "SIGKILL"] as const) {
        const who = await identity();
        if (child.hasEnded()) return true;
        if (who === null) return false;
        await sendSignal(who, signal);
        await Promise.race([child.ended, after(PATIENCE).passed]);
      }
      return child.hasEnded();
    },
  };
}

/** Sends a signal to one process if it is still the one that was kept, which is asked just before. */
export async function sendSignal(
  to: ProcessIdentity,
  signal: Signal,
  read: (pid: number) => Promise<Result<Processes, Unlisted>> = readNow,
  send: (pid: number, signal: Signal) => void = (pid, name) => { process.kill(pid, name); },
): Promise<Result<null, NotSent>> {
  // 0 and a negative number address a group, -1 every process of the account, and 1 is the system's first.
  if (!Number.isSafeInteger(to.pid) || to.pid <= 1) return failed({ why: "no-one-process" });
  const processes = await read(to.pid);
  if (!processes.ok) return failed({ why: "unread" });
  if (!isRunning(to, processes.value)) return failed({ why: "another" });
  try {
    send(to.pid, signal);
    return succeeded(null);
  } catch (error) {
    return failed({ why: codeOf(error) === "ESRCH" ? "another" : "refused" });
  }
}

/** The identity of a program that runs. While it has not ended its id can be no other's, so an answer that came before its end is its own. */
async function identityOf(child: Child): Promise<ProcessIdentity | null> {
  const processes = await readNow(child.pid);
  return child.hasEnded() || !processes.ok ? null : (processes.value.get(child.pid)?.who ?? null);
}

/**
 * The list of processes is not itself ended by a signal, for that would ask the list first: it is waited for so long and no longer.
 */
function readNow(pid: number): Promise<Result<Processes, Unlisted>> {
  const patience = after(PATIENCE);
  return readProcesses([pid], { ...patience, holds: async (child) => { await patience.passed; return child.hasEnded(); } });
}

/** The timer keeps no program running: what is waited for does. */
function after(ms: number): Pick<Deadline, "passed" | "isPast"> {
  let past = false;
  const passed = new Promise<void>((resolve) => { setTimeout(() => { past = true; resolve(); }, ms).unref(); });
  return { passed, isPast: () => past };
}
