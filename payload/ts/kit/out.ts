// What a function prints: caught, sent elsewhere, or written; and the state a subshell takes with it.
import { writeSync } from "node:fs";
import type { Answer, Said, Shell, Voice } from "../shapes.ts";
import { firstPwd } from "./fs.ts";
import { encode } from "./text.ts";
import { unwritten } from "./unwritten.ts";

/** `$( … )` of a function that returned its text: NUL bytes and every trailing newline dropped. */
export function cap(printed: string): string {
  return unwritten("cap");
}

/** The copy of the state a subshell works in. What is set in it is lost, and it starts with no traps. */
export function fork<S extends Shell>(st: S): S {
  return unwritten("fork");
}

/**
 * `$( f … )` for a function of any shape: it runs in a copy of the state with its output caught, an `exit` inside ends
 * only it, and its EXIT trap runs at its end. `out` is the text without trailing newlines, `rc` is `$?`.
 */
export function capture<S extends Shell>(st: S, run: (st: S & Voice) => Promise<Said>): Promise<Answer>;
export function capture<S extends Shell>(st: S, run: (st: S & Voice) => Said): Answer;
export function capture<S extends Shell>(st: S, run: (st: S & Voice) => Said | Promise<Said>): Answer | Promise<Answer> {
  return unwritten("capture");
}

/** The left side of a pipe, and `<( f … )`: as `capture`, with every byte of the text kept. */
export function piped<S extends Shell>(st: S, run: (st: S & Voice) => Promise<Said>): Promise<Answer>;
export function piped<S extends Shell>(st: S, run: (st: S & Voice) => Said): Answer;
export function piped<S extends Shell>(st: S, run: (st: S & Voice) => Said | Promise<Said>): Answer | Promise<Answer> {
  return unwritten("piped");
}

/** `( f … )`: as `capture`, with what is printed written on, not caught. The status is what is left. */
export function subshell<S extends Shell & Voice>(st: S, run: (st: S) => Promise<Said>): Promise<number>;
export function subshell<S extends Shell & Voice>(st: S, run: (st: S) => Said): number;
export function subshell<S extends Shell & Voice>(st: S, run: (st: S) => Said | Promise<Said>): number | Promise<number> {
  return unwritten("subshell");
}

/** Where a stream is sent: nowhere (`/dev/null`), to the other stream as it stands now, or to a function. */
export type Sink = "null" | "out" | "err" | ((text: string) => void);

/** `f … >… 2>…` in the same shell: what `run` sets is kept, and both streams are put back however it ends. */
export function redirect<S extends Shell & Voice, T>(st: S, to: { readonly out?: Sink; readonly err?: Sink }, run: () => Promise<T>): Promise<T>;
export function redirect<S extends Shell & Voice, T>(st: S, to: { readonly out?: Sink; readonly err?: Sink }, run: () => T): T;
export function redirect<S extends Shell & Voice, T>(st: S, to: { readonly out?: Sink; readonly err?: Sink }, run: () => T): T {
  return unwritten("redirect");
}

/** `f … 2>/dev/null` in the same shell. */
export function quiet<T>(st: Shell, run: () => Promise<T>): Promise<T>;
export function quiet<T>(st: Shell, run: () => T): T;
export function quiet<T>(st: Shell, run: () => T): T {
  return unwritten("quiet");
}

/** All of standard input, once: `$(cat)`, `IFS= read -r -d ''`. A second call gives an empty text. */
export function stdinText(): string {
  return unwritten("stdinText");
}

/** `read -r` from the person or from what is piped in: one line, what follows it left unread; undefined at the end. */
export function stdinLine(): string | undefined {
  return unwritten("stdinLine");
}

/** `[ -t <fd> ]` */
export function isTerminal(fd: 0 | 1 | 2): boolean {
  return unwritten("isTerminal");
}

/** Writes all of the text at once, so the two streams keep their order; a reader that has gone ends the program as SIGPIPE does. */
function writer(fd: number): (text: string) => void {
  return (text) => {
    const bytes = encode(text);
    let at = 0;
    while (at < bytes.length) {
      try {
        at += writeSync(fd, bytes, at);
      } catch (error) {
        const code = error instanceof Error && "code" in error ? error.code : undefined;
        if (code === "EAGAIN") continue;
        if (code === "EPIPE") endProcess(141);
        return;
      }
    }
  };
}

/** The shell this process starts as: its environment, folder, id and streams, with nothing loaded and no trap set. The entry puts the launcher's bash and parent in. */
export function thisShell(): Shell & Voice {
  const env: Record<string, string> = {};
  for (const [name, value] of Object.entries(process.env)) if (value !== undefined) env[name] = value;
  const PWD = firstPwd(env["PWD"], process.cwd());
  return {
    env: { ...env, PWD }, ownLocale: {}, IFS: " \t\n",
    options: { pipefail: false, nounset: false, noglob: false, nocasematch: false },
    bash: { major: 3, minor: 2 }, PWD, pid: process.pid, ppid: process.ppid, loaded: new Set(), traps: {}, standIns: {},
    out: writer(1), err: writer(2),
  };
}

/** The words this program was started with: the script's name, its `$0`, the version of its bash, its arguments. */
export function programWords(): readonly string[] {
  return process.argv.slice(2);
}

/** Ends the process. Only the entry calls it; a module calls `exit`. */
export function endProcess(code: number): never {
  process.exit(code & 255);
}
