// The system's list of processes, asked about by id. Whether a session, the holder of a slot or the holder of a claim still runs is
// answered from here; none of them is ever signalled.
import type { RawText } from "../core/calls.ts";
import type { ProcessIdentity } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { isBlank } from "../core/text/blanks.ts";
import { parseTimestamp, type Timestamp } from "../core/time.ts";
import { type Deadline, type NotRun, start } from "./start.ts";

export interface Running {
  readonly who: ProcessIdentity;
  /** The name or the path of its program, as the system tells it. */
  readonly program: string;
}
/** By process id. One that has ended is not in it, also where its parent has not yet taken note of its end. */
export type Processes = ReadonlyMap<number, Running>;

/** The list could not be read, which says nothing of any process. */
export type Unlisted = NotRun | { readonly why: "unread"; readonly said: RawText };

/** The ids of this process and of the one that started it, which is Claude Code's. */
export const ownIds = (): { readonly core: number; readonly host: number } => ({ core: process.pid, host: process.ppid });

const COLUMNS = ["pid", "stat", "lstart", "comm"].flatMap((column) => ["-o", `${column}=`]);

/** What runs under these ids. There may be more in the answer than was asked. */
export async function readProcesses(pids: readonly number[], deadline: Deadline): Promise<Result<Processes, Unlisted>> {
  const asked = pids.filter((pid) => Number.isSafeInteger(pid) && pid > 0);
  if (asked.length === 0) return succeeded(new Map());
  let said: RawText = { raw: "" };
  // One id past what the system can have makes it refuse them all. The whole list, which costs ten times as much, has no such id.
  for (const which of [["-p", asked.join(",")], ["-A"]]) {
    const ran = await start("ps", [...which, ...COLUMNS], { folder: "/", deadline });
    if (!ran.ok) return ran;
    const { code, out, err } = ran.value;
    if (code === 0 || (out.raw === "" && err.raw === "")) return listed(out);
    said = err;
  }
  return failed({ why: "unread", said });
}

/** The core's own process, by its id and the moment it began. Where the system's list does not hold it, that is an error too. */
export async function ownIdentity(deadline: Deadline): Promise<Result<ProcessIdentity, Unlisted | { readonly why: "not-listed" }>> {
  const { core } = ownIds();
  const found = await readProcesses([core], deadline);
  if (!found.ok) return found;
  const own = found.value.get(core);
  return own === undefined ? failed({ why: "not-listed" }) : succeeded(own.who);
}

/** Whether this very process runs, and not a later one that was given its id. */
export const isRunning = (who: ProcessIdentity, processes: Processes): boolean => processes.get(who.pid)?.who.startedAt === who.startedAt;

/**
 * Whether the command of any process holds these words, which are read as a pattern where they are one. The answer is all that is given:
 * a command may hold a secret, so none leaves this function.
 */
export async function runsWith(words: string, deadline: Deadline): Promise<Result<boolean, Unlisted>> {
  const ran = await start("ps", ["-A", "-ww", "-o", "stat=", "-o", "command="], { folder: "/", deadline });
  if (!ran.ok) return ran;
  const { code, out, err } = ran.value;
  if (code !== 0) return failed({ why: "unread", said: err });
  const isIn = heldIn(words);
  return succeeded(out.raw.split("\n").some((line) => {
    const [, state, command] = /^ *(\S+) +(.*)$/.exec(line) ?? [];
    return command !== undefined && state?.startsWith("Z") === false && isIn(command);
  }));
}
function heldIn(words: string): (command: string) => boolean {
  try {
    const pattern = new RegExp(words);
    return (command) => pattern.test(command);
  } catch {
    return (command) => command.includes(words);
  }
}

const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

/** The moment a process began, as the system writes it in its list: `Sat Jan  2 07:37:21 2027`. Null for a text of another form. */
export function startOf(text: string): Timestamp | null {
  const [, month = "", day = "", time, year] = /^\w+ +(\w+) +(\d+) +([\d:]+) +(\d+)$/.exec(text) ?? [];
  const at = parseTimestamp(`${year}-${String(MONTHS.indexOf(month) + 1).padStart(2, "0")}-${day.padStart(2, "0")}T${time}Z`);
  return at.ok ? at.value : null;
}

/** A line of another form fails the whole reading, or its process would pass for one that has ended. */
function listed({ raw }: RawText): Result<Processes, Unlisted> {
  const found = new Map<number, Running>();
  for (const line of raw.split("\n").filter((one) => !isBlank(one))) {
    const [, pid, state, began = "", program] = /^ *(\d+) +(\S+) +(\w+ +\w+ +\d+ +[\d:]+ +\d+) *(.*)$/.exec(line) ?? [];
    const startedAt = startOf(began);
    if (pid === undefined || state === undefined || program === undefined || startedAt === null) return failed({ why: "unread", said: { raw: line } });
    if (!state.startsWith("Z")) found.set(Number(pid), { who: { pid: Number(pid), startedAt }, program });
  }
  return succeeded(found);
}
