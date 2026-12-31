// The all-or-nothing acts every lock of bionic is made of. A shell session may hold or want the same lock at the same
// moment, so each is the system call the shell's own command makes, and what stands in a lock is what the shell writes.
import type { Shell } from "../shapes.ts";
import { unwritten } from "./unwritten.ts";

/** `mkdir <path> 2>/dev/null`, with no `-p`: true for the one asker that made it. */
export function makeFolderOnly(st: Shell, path: string): boolean {
  return unwritten("makeFolderOnly");
}
/** `( set -C; printf … > <path> ) 2>/dev/null`: true for the one asker that made the file, which then holds the text. */
export function createOnly(st: Shell, path: string, text: string): boolean {
  return unwritten("createOnly");
}
/** `ln <ready> <path> 2>/dev/null`: true for the one asker whose finished file took the name. */
export function linkInto(st: Shell, ready: string, path: string): boolean {
  return unwritten("linkInto");
}
/**
 * One try at the common lock, a folder: `mkdir`, then the holder's start in `since`, its id in `pid`, and `what` when it
 * is given, in that order, since whoever can read the id must find the start. Waiting, and taking a dead holder's lock,
 * are the caller's: each kind has its own rule.
 */
export function takeLock(st: Shell, path: string, holder: { readonly pid: string; readonly start: string; readonly what?: string }): boolean {
  return unwritten("takeLock");
}
/** Gives the common lock back: renamed to `aside`, a name in a fresh folder beside it, and then deleted, so nobody meets it half gone. */
export function dropLock(st: Shell, path: string, aside: string): void {
  return unwritten("dropLock");
}
/** Whether the process that wrote `<pid>` and its start still lives: false when the id is free or now another's. */
export function holderAlive(st: Shell, pid: string, start: string): boolean {
  return unwritten("holderAlive");
}
/** `find <path> -maxdepth 0 -mmin +<minutes>`: true when the path itself last changed longer ago. Its rounding is find's. */
export function olderThan(st: Shell, path: string, minutes: number): boolean {
  return unwritten("olderThan");
}
