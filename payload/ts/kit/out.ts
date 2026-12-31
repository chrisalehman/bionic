// What a function prints: caught or written; and the state a program starts with.
import { dlopen, read } from "bun:ffi";
import { readFileSync, writeSync } from "node:fs";
import type { Shell, Voice } from "../shapes.ts";
import { noReader } from "./codes.ts";
import { codeOf, firstPwd } from "./fs.ts";
import { sleep } from "./proc.ts";
import { decode, encode } from "./text.ts";

/** `$( … )` of a function that returned its text: NUL bytes and every trailing newline dropped. */
export function cap(printed: string): string {
  return printed.replaceAll("\0", "").replace(/\n+$/, "");
}

/** The stream of this process that a writer writes to. */
const streams = new WeakMap<(text: string) => void, 1 | 2>();
/** Where a writer's text goes, so that a program started now is given that very stream; undefined when a function takes it. */
export function streamOf(write: (text: string) => void): 1 | 2 | undefined {
  return streams.get(write);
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
        const code = codeOf(error);
        if (code === "EPIPE") noReader();
        if (code !== "EAGAIN") return;
        sleep(0.001); // a stream that does not wait, and is full
      }
    }
  };
  streams.set(write, fd);
  return write;
}

/** The shell this process starts as: its environment, folder, id and streams, with nothing loaded and no trap set. The entry puts the launcher's bash and parent in. */
export function thisShell(): Shell & Voice {
  const env: Record<string, string> = {};
  for (const [name, value] of Object.entries(process.env)) if (value !== undefined) env[name] = value;
  const PWD = firstPwd(env["PWD"], process.cwd());
  return {
    env: { ...env, PWD }, ownLocale: {}, IFS: " \t\n",
    options: { pipefail: false, nounset: false, noglob: false, nocasematch: false },
    bash: { major: 3, minor: 2 }, PWD, pid: process.pid, ppid: process.ppid, subshell: false, loaded: new Set(), traps: {}, standIns: {},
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
