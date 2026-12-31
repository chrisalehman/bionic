// Other programs: run, started beside this one, waited for and signalled. A module never names `process`.
import type { Answer, Shell, TrapName, Voice } from "../shapes.ts";
import { unwritten } from "./unwritten.ts";

export type Signal = Exclude<TrapName, "EXIT"> | "KILL" | "STOP" | "CONT";

/** How a program is run. A field left out is what the shell does with no redirection. */
export interface RunOptions {
  /** `VAR=x cmd`: names given for this one run. */
  readonly env?: Readonly<Record<string, string>>;
  /** `env -u VAR cmd` */
  readonly unset?: readonly string[];
  /** `( cd <dir> && cmd )` */
  readonly cwd?: string;
  /** Standard input: a text, a file, `/dev/null`, or this program's own, which is what a program gets when nothing is said. */
  readonly input?: { readonly text: string } | { readonly file: string } | "null" | "own";
  /** `2>/dev/null` is "null", `2>&1` is "out", `2>file` is a file; left out it is this program's standard error. */
  readonly err?: "null" | "out" | { readonly file: string; readonly append?: boolean };
  /** A limit in seconds. At it the program and its group are sent TERM, then KILL, and the status is 124. */
  readonly within?: number;
}

/** `$( cmd … )` and `cmd … | …`: its standard output caught whole. A program that is not there is status 127, one ended by a signal is 128 and its number. */
export function run(st: Shell, words: readonly string[], options?: RunOptions): Answer {
  return unwritten("run");
}

/** `cmd …` with its output written straight on; `>/dev/null` is "null" and `>file` a file. */
export function runThrough(st: Shell & Voice, words: readonly string[], options?: RunOptions & { readonly out?: "null" | { readonly file: string; readonly append?: boolean } }): number {
  return unwritten("runThrough");
}

/** `exec cmd …`: the program takes this one's place, so nothing after it runs and no EXIT trap does. One that is not there ends the script: with 126 under bash 3.2, 127 later. */
export function replaceProcess(st: Shell & Voice, words: readonly string[], options?: RunOptions): never {
  return unwritten("replaceProcess");
}

/** `command -v <name> >/dev/null` for a program. `declare -F` and `command -v` of a function of the script ask `st.loaded`. */
export function hasProgram(st: Shell, name: string): boolean {
  return unwritten("hasProgram");
}
/** `command -v <name>`: its path, or an empty text and status 1. */
export function which(st: Shell, name: string): Answer<0 | 1> {
  return unwritten("which");
}

/** A program started beside this one: `cmd … &`, with `$!` as its `pid`. */
export interface Job {
  readonly pid: number;
}
export interface StartOptions extends Omit<RunOptions, "within"> {
  /** `keep`: held for `waitFor`, which is `<( cmd … )`. */
  readonly out?: "null" | "keep" | { readonly file: string; readonly append?: boolean };
  /** `set -m`: the job leads a process group of its own, so a signal to `-pid` reaches all it started. */
  readonly group?: boolean;
}
export function start(st: Shell & Voice, words: readonly string[], options?: StartOptions): Job {
  return unwritten("start");
}

/**
 * `f … &`, `( … ) &` and `exec 3< <( f … )` for a function: a program cannot split in two, so it starts itself again on
 * that function, named in the entry's table of parts, with a copy of the state. What it sets is lost, as in the shell.
 * The words after `PART` are those a launcher gives: the part's name, a `$0`, which is empty, the version of bash, the
 * arguments. A stand-in is a function and cannot be handed over, so a part started while one is set is a fault.
 */
export function startPart(st: Shell & Voice, part: string, args: readonly string[], options?: StartOptions): Job {
  return unwritten("startPart");
}
/** `detach_start` and `nohup`: a session of its own, standard input closed, both streams to `log`, its id written to `<log>.pid`. It outlives this program. */
export function startDetached(st: Shell, words: readonly string[], log: string, options?: { readonly unset?: readonly string[] }): Job {
  return unwritten("startDetached");
}
/** The first word of a program started by `startPart`. */
export const PART = "--part";
/** In a program started by `startPart`: the state it was handed, over the one it starts with. */
export function partOf<S extends Shell & Voice>(st: S): S {
  return unwritten("partOf");
}

/** `wait <pid>`: its status, and what it printed where that was kept. A signal with a trap ends the wait at once with 128 and its number, after the trap ran. */
export function waitFor(st: Shell, job: Job): Promise<Answer> {
  return unwritten("waitFor");
}
/** `kill -0 $! || …` for a job of this program: its status when it has ended, undefined while it runs. */
export function ended(job: Job): Promise<number | undefined> {
  return unwritten("ended");
}
/** The hand-made time limits: waits for the job, and at the limit ends its group with TERM and then KILL and gives undefined. */
export function withDeadline(st: Shell, job: Job, seconds: number): Promise<Answer | undefined> {
  return unwritten("withDeadline");
}
/** `sleep <seconds>` in a script that has a trap, and in a loop that watches a job: a trap that is due runs here. */
export function pause(st: Shell, seconds: number): Promise<void> {
  return unwritten("pause");
}
/** `sleep <seconds>` where no trap is set and no job is watched: a short wait for a lock. */
export function sleep(seconds: number): void {
  return unwritten("sleep");
}

/** `kill -<signal> <pid> 2>/dev/null`: a negative number is a process group. */
export function signal(signal: Signal, pid: number): 0 | 1 {
  return unwritten("signal");
}
/** `kill -0 <pid> 2>/dev/null`: true while a process has that id. */
export function isAlive(pid: number): boolean {
  return unwritten("isAlive");
}
/** `ps -o <column>= -o … -p <pid>`: the columns in their order; undefined when there is no such process. */
export function processInfo(st: Shell, pid: number, columns: readonly string[]): readonly string[] | undefined {
  return unwritten("processInfo");
}
/** `ps -A -o <column>= -o …`: a row for each process. */
export function allProcesses(st: Shell, columns: readonly string[]): readonly (readonly string[])[] {
  return unwritten("allProcesses");
}
/** `LC_ALL=C TZ=UTC0 ps -o lstart= -p <pid>`, each run of spaces made one: what tells a holder from a later process of the same id. */
export function startOf(st: Shell, pid: number): string {
  return unwritten("startOf");
}
/** The seconds of processor time of the programs this one has waited for, as `times` counts them, `%.2f`. */
export function childSeconds(): string {
  return unwritten("childSeconds");
}
/** `$BASHPID` as `bionic_id` finds it: this process's id, or in a subshell a text of its own that no other holder has. */
export function ownId(st: Shell): string {
  return unwritten("ownId");
}

/** `export NAME=value` */
export function exportVar(st: Shell, name: string, value: string): void {
  return unwritten("exportVar");
}
/** `unset NAME` and `export -n NAME` for an exported name. */
export function unexport(st: Shell, name: string): void {
  return unwritten("unexport");
}
/** `f` with `NAME=value` before it: the names are exported while `run` runs, then put back as they were. */
export function withEnv<T>(st: Shell, names: Readonly<Record<string, string>>, run: () => Promise<T>): Promise<T>;
export function withEnv<T>(st: Shell, names: Readonly<Record<string, string>>, run: () => T): T;
export function withEnv<T>(st: Shell, names: Readonly<Record<string, string>>, run: () => T): T {
  return unwritten("withEnv");
}

/** `$RANDOM`: 0 to 32767. */
export function random(): number {
  return unwritten("random");
}
/** `od -An -N<bytes> -tx1 /dev/urandom | tr -d ' \n'` */
export function randomHex(bytes: number): string {
  return unwritten("randomHex");
}
