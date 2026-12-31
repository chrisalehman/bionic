// Statuses, the end of the program, and traps.
import { unwritten } from "./unwritten.ts";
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
export function withOptions<T>(st: Shell, options: Partial<Options>, run: () => Promise<T>): Promise<T>;
export function withOptions<T>(st: Shell, options: Partial<Options>, run: () => T): T;
export function withOptions<T>(st: Shell, options: Partial<Options>, run: () => T): T {
  return unwritten("withOptions");
}
/** `$NAME` of a name that may be unset, with no `:-`: an empty text, or under `set -u` the end of the script, or of the subshell, with 1. */
export function bound(st: Shell, name: string, value: string | undefined): string {
  return unwritten("bound");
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

/** `trap <work> <name>`; `undefined` is `trap - <name>`. A later trap takes the place of the one before it. */
export function trap(st: Shell, name: TrapName, work: TrapWork | undefined): void {
  const { [name]: _, ...others } = st.traps;
  st.traps = work === undefined ? others : { ...others, [name]: work };
}

/** `trap -p <name>`: the work now set, to be put back later with `trap`. */
export function trapOf(st: Shell, name: TrapName): TrapWork | undefined {
  return st.traps[name];
}

/**
 * Runs a script's lines, or a subshell's, to the end: an `exit` at any depth becomes the code, then the EXIT trap runs
 * once, handed that code, and may end with one of its own. A fault of the program runs the trap too and is thrown on.
 */
export async function settle(st: Shell, run: () => number | Promise<number>): Promise<number> {
  const ended = async (work: () => number | Promise<number>): Promise<number> => {
    try {
      return await work();
    } catch (error) {
      if (error instanceof Exit) return error.code;
      throw error;
    }
  };
  const atEnd = async (code: number): Promise<number> => {
    const work = st.traps.EXIT;
    trap(st, "EXIT", undefined);
    return work === undefined ? code : ended(async () => { await work(code); return code; });
  };
  let code: number;
  try {
    code = await ended(run);
  } catch (error) {
    await atEnd(CRASH);
    throw error;
  }
  return atEnd(code);
}
