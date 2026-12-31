// What a function prints: caught, sent elsewhere, or written; and the state a subshell takes with it.
import { dlopen, read } from "bun:ffi";
import { readFileSync, readSync, writeSync } from "node:fs";
import { isatty } from "node:tty";
import type { Answer, Said, Shell, Voice } from "../shapes.ts";
import { during, noReader, rcOf, toEnd } from "./codes.ts";
import { firstPwd } from "./fs.ts";
import { sleep } from "./proc.ts";
import { decode, encode } from "./text.ts";

/** `$( … )` of a function that returned its text: NUL bytes and every trailing newline dropped. */
export function cap(printed: string): string {
  return printed.replaceAll("\0", "").replace(/\n+$/, "");
}

/**
 * The copy of the state a subshell works in. What is set in it is lost. It starts with no traps, and with every function
 * that stands in the place of another. A trap for a signal set in a copy that none of the operations below made stays for
 * good, since nothing says when that copy ends.
 */
export function fork<S extends Shell>(st: S): S {
  return { ...st, traps: {}, subshell: true };
}

/** Runs `run` in `own`, a subshell's state, writes what it returned, and hands on what is left of it. */
function inSubshell<S extends Shell & Voice, Left>(own: S, run: (st: S) => Said | Promise<Said>, left: (rc: number) => Left): Left | Promise<Left> {
  const heard = (said: Said): number => {
    if (typeof said === "string") own.out(said);
    else if (typeof said === "object") own.out(said.out);
    return rcOf(said);
  };
  let waits = false;
  const rc = toEnd(own, () => {
    const said = run(own);
    if (!(said instanceof Promise)) return heard(said);
    waits = true;
    return said.then(heard);
  });
  if (!(rc instanceof Promise)) return left(rc & 255);
  if (waits) return rc.then((code) => left(code & 255));
  void rc.catch(() => {});
  throw new Error("the EXIT trap of a subshell waits, and the subshell is called as one that does not");
}

/**
 * `$( f … )` for a function of any shape: it runs in a copy of the state with its output caught, an `exit` inside ends
 * only it, and its EXIT trap runs at its end. `out` is the text without trailing newlines, `rc` is `$?`.
 */
export function capture<S extends Shell>(st: S, run: (st: S & Voice) => never): Answer;
export function capture<S extends Shell>(st: S, run: (st: S & Voice) => Promise<Said>): Promise<Answer>;
export function capture<S extends Shell>(st: S, run: (st: S & Voice) => Said): Answer;
export function capture<S extends Shell>(st: S, run: (st: S & Voice) => Said | Promise<Said>): Answer | Promise<Answer> {
  let text = "";
  return inSubshell({ ...fork(st), out: (more: string) => { text += more; } }, run, (rc) => ({ out: cap(text), rc }));
}

/** The left side of a pipe, and `<( f … )`: as `capture`, with every byte of the text kept. */
export function piped<S extends Shell>(st: S, run: (st: S & Voice) => never): Answer;
export function piped<S extends Shell>(st: S, run: (st: S & Voice) => Promise<Said>): Promise<Answer>;
export function piped<S extends Shell>(st: S, run: (st: S & Voice) => Said): Answer;
export function piped<S extends Shell>(st: S, run: (st: S & Voice) => Said | Promise<Said>): Answer | Promise<Answer> {
  let text = "";
  return inSubshell({ ...fork(st), out: (more: string) => { text += more; } }, run, (rc) => ({ out: text, rc }));
}

/** `( f … )`: as `capture`, with what is printed written on, not caught. The status is what is left. */
export function subshell<S extends Shell & Voice>(st: S, run: (st: S) => never): number;
export function subshell<S extends Shell & Voice>(st: S, run: (st: S) => Promise<Said>): Promise<number>;
export function subshell<S extends Shell & Voice>(st: S, run: (st: S) => Said): number;
export function subshell<S extends Shell & Voice>(st: S, run: (st: S) => Said | Promise<Said>): number | Promise<number> {
  return inSubshell(fork(st), run, (rc) => rc);
}

/** Where a stream is sent: nowhere (`/dev/null`), to the other stream as it stands now, or to a function. */
export type Sink = "null" | "out" | "err" | ((text: string) => void);
const nowhere = (): void => {};
/** The stream of this process that a writer writes to. */
const streams = new WeakMap<(text: string) => void, 1 | 2>();
/** Where a writer's text goes, so that a program started now is given that very stream; undefined when a function takes it. */
export function streamOf(write: (text: string) => void): 1 | 2 | "null" | undefined {
  return write === nowhere ? "null" : streams.get(write);
}

/** `f … >… 2>…` in the same shell: what `run` sets is kept, and both streams are put back however it ends. */
export function redirect<S extends Shell & Voice>(st: S, to: { readonly out?: Sink; readonly err?: Sink }, run: () => never): never;
export function redirect<S extends Shell & Voice, T>(st: S, to: { readonly out?: Sink; readonly err?: Sink }, run: () => Promise<T>): Promise<T>;
export function redirect<S extends Shell & Voice, T>(st: S, to: { readonly out?: Sink; readonly err?: Sink }, run: () => T): T;
export function redirect(st: Shell & Voice, to: { readonly out?: Sink; readonly err?: Sink }, run: () => unknown): unknown {
  const { out, err } = st;
  const place = (sink: Sink): ((text: string) => void) => (sink === "null" ? nowhere : sink === "out" ? out : sink === "err" ? err : sink);
  st.out = place(to.out ?? "out");
  st.err = place(to.err ?? "err");
  return during(run, () => { st.out = out; st.err = err; });
}

/** `f … 2>/dev/null` in the same shell. */
export function quiet(st: Shell, run: () => never): never;
export function quiet<T>(st: Shell, run: () => Promise<T>): Promise<T>;
export function quiet<T>(st: Shell, run: () => T): T;
export function quiet(st: Shell, run: () => unknown): unknown {
  const err = st.err;
  st.err = nowhere;
  return during(run, () => { st.err = err; });
}

/** The next bytes of standard input, at most as many as `into` holds; 0 at its end, or where it cannot be read. */
function readInput(into: Uint8Array): number {
  for (;;) {
    try {
      return readSync(0, into);
    } catch (error) {
      if (!(error instanceof Error && "code" in error && error.code === "EAGAIN")) return 0;
      sleep(0.005); // a stream that does not wait, and has nothing yet
    }
  }
}

/** All that is left of standard input: `$(cat)`, `IFS= read -r -d ''`. A second call finds nothing. */
export function stdinText(): string {
  const parts: Uint8Array[] = [];
  for (;;) {
    const part = new Uint8Array(65536);
    const n = readInput(part);
    if (n === 0) return decode(Buffer.concat(parts));
    parts.push(part.subarray(0, n));
  }
}

/**
 * `IFS= read -r` from the person or from what is piped in: one line without its newline, and nothing read past it, since a
 * program started next reads on from there. At the end the status is 1 beside what stood there with no newline.
 */
export function stdinLine(): Answer<0 | 1> {
  const line: number[] = [];
  const one = new Uint8Array(1);
  while (readInput(one) === 1) {
    if (one[0] === 10) return { out: decode(Uint8Array.from(line)), rc: 0 };
    line.push(one[0] ?? 0);
  }
  return { out: decode(Uint8Array.from(line)), rc: 1 };
}

/** `[ -t <fd> ]` */
export function isTerminal(fd: 0 | 1 | 2): boolean {
  return isatty(fd);
}

/** Writes all of the text at once, so the two streams keep their order. Where the reader has gone, the script or the subshell that writes ends as SIGPIPE ends it. */
function writer(fd: 1 | 2): (text: string) => void {
  const write = (text: string): void => {
    const bytes = encode(text);
    let at = 0;
    while (at < bytes.length) {
      try {
        at += writeSync(fd, bytes, at);
      } catch (error) {
        const code = error instanceof Error && "code" in error ? error.code : undefined;
        if (code === "EPIPE") noReader();
        if (code !== "EAGAIN") return;
        sleep(0.001); // a stream that does not wait, and is full
      }
    }
  };
  streams.set(write, fd);
  return write;
}

/** The shell this process starts as: its environment, folder, id and streams, with nothing loaded and no trap set. The entry puts the launcher's bash in. */
export function thisShell(): Shell & Voice {
  const env: Record<string, string> = {};
  for (const [name, value] of Object.entries(process.env)) if (value !== undefined) env[name] = value;
  const PWD = firstPwd(env["PWD"], process.cwd());
  return {
    env: { ...env, PWD }, ownLocale: {}, IFS: " \t\n",
    options: { pipefail: false, nounset: false, noglob: false, nocasematch: false },
    bash: { major: 3, minor: 2 }, PWD, pid: process.pid, subshell: false, loaded: new Set(), traps: {}, standIns: {},
    out: writer(1), err: writer(2),
  };
}

/** The words this program was started with: the script's name, its `$0`, the version of its bash, its arguments. */
export function programWords(): readonly string[] {
  const words = process.argv.slice(2);
  // Bun has put this mark in the place of each byte that is no text, so such a word is read again as it was given.
  return words.some((word) => word.includes("\ufffd")) ? givenWords().slice(-words.length) : words;
}
/** Every word of this process, from the system. */
function givenWords(): readonly string[] {
  if (process.platform !== "darwin") return decode(readFileSync("/proc/self/cmdline")).split("\0").slice(0, -1);
  const { symbols } = dlopen("/usr/lib/libSystem.B.dylib", { _NSGetArgc: { args: [], returns: "ptr" }, _NSGetArgv: { args: [], returns: "ptr" } });
  const [count, list] = [symbols._NSGetArgc(), symbols._NSGetArgv()];
  if (count === null || list === null) throw new Error("the system does not tell the words of this program");
  return Array.from({ length: read.i32(count) }, (_, i) => {
    const word = read.ptr(read.ptr(list, 0), i * 8);
    const bytes: number[] = [];
    for (let at = 0, byte = read.u8(word, 0); byte !== 0; at += 1, byte = read.u8(word, at)) bytes.push(byte);
    return decode(Uint8Array.from(bytes));
  });
}

/** Ends the process. Only the entry calls it; a module calls `exit`. */
export function endProcess(code: number): never {
  process.exit(code & 255);
}
