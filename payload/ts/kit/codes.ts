// Statuses, the end of the program, and traps.
import { constants } from "node:os";
import type { Answer, BashVersion, Options, Said, Shell, TrapName, TrapWork } from "../shapes.ts";

/** The code of a program that broke. No script exits with it, so a launcher can tell it from an answer. */
export const CRASH = 99;

/** Thrown by `exit`. The entry catches it, and so does the kit wherever the shell had `$( )`, `( )` or a pipe. */
export class Exit extends Error {
  readonly code: number;
  constructor(code: number) {
    super(`exit ${code}`);
    this.code = code;
  }
}

/** `exit <code>`, from any depth. */
export function exit(code: number): never {
  throw new Exit(code);
}

/** Thrown where a script, or a subshell, writes to a reader that has gone. SIGPIPE ends it there, in the middle of a step. */
class NoReader extends Exit {
  constructor() {
    super(128 + constants.signals.SIGPIPE);
  }
}
/** The end SIGPIPE brings: the EXIT trap runs, and its own `exit` is of no account. */
export function noReader(): never {
  throw new NoReader();
}

/** `if f; then`: true when the status is 0. The one way a status is asked. */
export function ok(answer: number | Answer): boolean {
  return rcOf(answer) === 0;
}

/** `$?` after a function of any shape: one that gives no status gives 0. */
export function rcOf(answer: Said): number {
  if (typeof answer === "number") return answer;
  return typeof answer === "object" ? answer.rc : 0;
}

/** The status of a test: `[ … ]` as the last line of a function. */
export function status(truth: boolean): 0 | 1 {
  return truth ? 0 : 1;
}

/** `$?` after a pipe: the last part's status, or under `pipefail` the last that is not 0. Every part's is given, first to last. */
export function pipeStatus(st: Shell, ...parts: readonly number[]): number {
  return (st.options.pipefail ? parts.findLast((rc) => rc !== 0) : parts.at(-1)) ?? 0;
}

/** `set -o pipefail`, `set -u`, `set -f`, `shopt -s nocasematch`, and the same turned off: from here on. */
export function setOptions(st: Shell, options: Partial<Options>): void {
  st.options = { ...st.options, ...options };
}
/** The options turned on or off while `run` runs, then put back as they were. */
export function withOptions(st: Shell, options: Partial<Options>, run: () => never): never;
export function withOptions<T>(st: Shell, options: Partial<Options>, run: () => Promise<T>): Promise<T>;
export function withOptions<T>(st: Shell, options: Partial<Options>, run: () => T): T;
export function withOptions(st: Shell, options: Partial<Options>, run: () => unknown): unknown {
  const before = st.options;
  setOptions(st, options);
  return during(run, () => { st.options = before; });
}
/** What `run` gives, with `after` done once it has ended, however it ends and whether or not it waits. */
export function during(run: () => unknown, after: () => void): unknown {
  return chain(run, (value) => { after(); return value; }, (error) => { after(); throw error; });
}
/** `next` with what `work` gives, or `fail` with what it throws: at once where `work` does not wait, and a promise where it does. */
function chain<A, B>(work: () => A | Promise<A>, next: (value: A) => B | Promise<B>, fail: (error: unknown) => B | Promise<B>): B | Promise<B> {
  let value: A | Promise<A>;
  try {
    value = work();
  } catch (error) {
    return fail(error);
  }
  return value instanceof Promise ? value.then(next, fail) : next(value);
}

/** `$NAME` of a name that may be unset, with no `:-`: an empty text, or under `set -u` the end of the script, or of the subshell, with 1. */
export function bound(st: Shell, name: string, value: string | undefined): string {
  if (value !== undefined || !st.options.nounset) return value ?? "";
  st.err(`${name}: unbound variable\n`);
  return exit(1);
}

/** `[ "${BASH_VERSINFO[0]}${BASH_VERSINFO[1]}" -ge … ]`: whether a script's bash is this version or a later one. */
export function atLeast(bash: BashVersion, major: number, minor: number): boolean {
  return bash.major > major || (bash.major === major && bash.minor >= minor);
}

/** A call of a function that nothing defines: bash says so and goes on. `file` is `$BASH_SOURCE` at the call and `line` its line there. */
export function notFound(st: Shell, file: string, line: number, name: string): 127 {
  st.err(`${file}: line ${line}: ${name}: command not found\n`);
  return 127;
}

// ---- where a tool stops

/** The status each tool ends with where it comes to a text or an expression it does not take. */
export const STOPPED = { awk: 2, sed: 1, grep: 2, sort: 2, cut: 1, tr: 1 } as const;

/** Thrown where a tool stops. It ends the tool's program and not the script's, so it is no `Exit`; where no `asTool` takes it, it is a fault. */
export class ToolStop extends Error {
  readonly rc: 1 | 2;
  /** What an operation over many lines had made before the stop, which the tool had printed by then. */
  printed = "";
  /** `why` says what the tool stops at. */
  constructor(tool: "awk" | "sed" | "grep", why: string) {
    super(`${tool} stops at ${why}, and the kit with it: the program is not run by asTool`);
    this.rc = STOPPED[tool];
  }
}

/**
 * One awk, sed or grep, its whole program as `run`: what it printed and its status. Where the tool stops, that is what was
 * printed by then and the tool's bad status, and nothing behind that place runs, awk's END neither. `run` gives awk's own
 * `exit <n>`, or grep's status; with none it is 0. What the program found leaves it only through `print`, since awk's variables
 * end with it, and an expression is made inside it, since a refused one is a stop.
 */
export function asTool<Rc extends number = 0>(run: (print: (text: string) => void) => Rc | void): Answer<Rc | 0 | 1 | 2> {
  let out = "";
  try {
    const rc = run((text) => { out += text; });
    return { out, rc: typeof rc === "number" ? rc : 0 };
  } catch (error) {
    if (!(error instanceof ToolStop)) throw error;
    return { out: out + error.printed, rc: error.rc };
  }
}

// ---- traps
// The system hands a signal to this program between two of its steps, never in the middle of one, so a trap runs where the
// program waits and at its end. A signal that no trap is set for keeps the system's own answer, which is to end the program
// at once. Only while it waits is such a signal caught, so that the EXIT trap runs first, as bash runs it.

type Caught = Exclude<TrapName, "EXIT">;
/** In the order bash runs them when several have come. */
const SIGNALS: readonly Caught[] = (["HUP", "INT", "QUIT", "ALRM", "TERM", "USR1"] as const).toSorted((a, b) => numberOf(a) - numberOf(b));
/** Those bash runs the EXIT trap for before it dies of them. */
const DEADLY: readonly Caught[] = SIGNALS.filter((name) => name !== "QUIT");
function numberOf(name: Caught): number {
  return constants.signals[`SIG${name}`];
}

/** How many states now have a trap for a signal: a subshell's copy has its own. */
const trapped = new Map<Caught, number>();
/** How many reasons there are to catch a signal: its traps, and the waits that must hear it. */
const listened = new Map<Caught, number>();
/** The signals that came and were not answered yet. */
const came = new Set<Caught>();
const wakers = new Set<() => void>();
/** The script's own state, whose EXIT trap runs when a signal ends the program. */
let main: Shell | undefined;

function hear(signal: NodeJS.Signals): void {
  const name = SIGNALS.find((one) => `SIG${one}` === signal);
  if (name !== undefined) came.add(name);
  for (const wake of wakers) wake();
}
function add(counts: Map<Caught, number>, name: Caught, more: 1 | -1): number {
  const now = (counts.get(name) ?? 0) + more;
  if (now === 0) counts.delete(name);
  else counts.set(name, now);
  return now;
}
function listen(name: Caught, more: 1 | -1): void {
  const now = add(listened, name, more);
  if (more === 1 && now === 1) process.on(`SIG${name}`, hear);
  if (now === 0) {
    process.off(`SIG${name}`, hear);
    came.delete(name);
  }
}

/** `trap <work> <name>`; `undefined` is `trap - <name>`. A later trap takes the place of the one before it. */
export function trap(st: Shell, name: TrapName, work: TrapWork | undefined): void {
  const { [name]: before, ...others } = st.traps;
  st.traps = work === undefined ? others : { ...others, [name]: work };
  if (name === "EXIT" || (before === undefined) === (work === undefined)) return;
  add(trapped, name, work === undefined ? -1 : 1);
  listen(name, work === undefined ? -1 : 1);
}

/** `trap -p <name>`: the work now set, to be put back later with `trap`. */
export function trapOf(st: Shell, name: TrapName): TrapWork | undefined {
  return st.traps[name];
}

/** Thrown where a signal with no trap ends the program: it goes through every subshell, as the end of the whole script does. */
class Killed extends Error {
  readonly code: number;
  constructor(name: Caught) {
    super(`ended by ${name}`);
    this.code = 128 + numberOf(name);
  }
}

/** Runs the traps whose signal has come, and gives the number of the last. */
async function answered(st: Shell): Promise<number | undefined> {
  if (listened.size === 0) return undefined;
  await new Promise((resolve) => { setImmediate(resolve); }); // the system hands over what has come
  let last: number | undefined;
  for (const name of SIGNALS) {
    if (!came.has(name)) continue;
    const work = st.traps[name];
    if (work === undefined && trapped.has(name)) continue; // the script's, which runs it when this subshell has ended
    came.delete(name);
    if (work === undefined) throw new Killed(name);
    last = numberOf(name);
    await work(128 + last);
  }
  return last;
}

/**
 * Waits for `what`, or for a signal: one with a trap in `st` ends a `wait` at once, after the trap ran, and lets a `sleep`
 * go on to its end; one with no trap ends the program.
 */
export async function orSignal<T>(st: Shell, kind: "wait" | "sleep", what: Promise<T>): Promise<{ readonly value: T } | { readonly signal: number }> {
  await answered(st);
  const ends = st.traps.EXIT !== undefined || main?.traps.EXIT !== undefined;
  const deadly = ends ? DEADLY.filter((name) => !trapped.has(name)) : [];
  for (const name of deadly) listen(name, 1);
  let wake = (): void => {};
  const woken = new Promise<undefined>((resolve) => {
    wake = () => { if ([...came].some((name) => !trapped.has(name) || (kind === "wait" && st.traps[name] !== undefined))) resolve(undefined); };
  });
  wakers.add(wake);
  try {
    const got = await Promise.race([what.then((value) => ({ value })), woken]);
    const last = await answered(st);
    return got ?? { signal: 128 + (last ?? 0) };
  } finally {
    wakers.delete(wake);
    for (const name of deadly) listen(name, -1);
  }
}

/**
 * Runs the lines of a script or of a subshell to the end: an `exit` at any depth becomes the code, then the EXIT trap runs
 * once, handed that code, and may end with one of its own. A fault of the program runs the trap too and is thrown on. It is
 * a promise only where something in it waits.
 */
export function toEnd(st: Shell, run: () => number | Promise<number>): number | Promise<number> {
  const caught = (error: unknown): number => {
    if (error instanceof Exit) return error.code;
    throw error;
  };
  const atEnd = (code: number, handed = code): number | Promise<number> => {
    const work = st.traps.EXIT;
    return work === undefined ? code : chain(() => work(handed), () => code, caught);
  };
  const broken = (fault: unknown): number | Promise<number> => {
    if (fault instanceof NoReader) {
      // Bash 3.2 hands the trap the status of the write, and runs none for a subshell of a script that has an EXIT trap too.
      const early = !atLeast(st.bash, 4, 0);
      if (early && st.subshell && main?.traps.EXIT !== undefined) return fault.code;
      return chain(() => atEnd(fault.code, early ? 1 : 0), () => fault.code, () => fault.code);
    }
    if (fault instanceof Exit) return atEnd(fault.code);
    return chain(() => atEnd(fault instanceof Killed ? 0 : CRASH), () => { throw fault; }, (other) => { throw other; });
  };
  const free = (): void => { for (const name of SIGNALS) trap(st, name, undefined); };
  return chain(
    () => chain(run, (code) => atEnd(code), broken),
    (code) => { free(); return code; },
    (fault) => { free(); throw fault; },
  );
}

/** Runs a script's lines to the end, and gives its code: 128 and the number of a signal that ended it. */
export async function settle(st: Shell, run: () => number | Promise<number>): Promise<number> {
  const before = main;
  main = st;
  try {
    return await toEnd(st, async () => {
      const code = await run();
      await answered(st);
      return code;
    });
  } catch (error) {
    if (error instanceof Killed) return error.code;
    throw error;
  } finally {
    main = before;
  }
}
