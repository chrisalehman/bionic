// The all-or-nothing acts every lock of bionic is made of. A shell session may hold or want the same lock at the same
// moment, so each is the system call the shell's own command makes, and what stands in a lock is what the shell writes.
import { mkdirSync } from "node:fs";
import type { Shell } from "../shapes.ts";
import { now } from "./clock.ts";
import { ok } from "./codes.ts";
import { at, fileFacts, isDir, link, moveInto, put, removable, removeEmpty, removeTree, writeText } from "./fs.ts";
import { isAlive, random, startOf } from "./proc.ts";
import { encode } from "./text.ts";

/** `mkdir <path> 2>/dev/null`, with no `-p`: true for the one asker that made it. */
export function makeFolderOnly(st: Shell, path: string): boolean {
  try {
    mkdirSync(at(st, path));
    return true;
  } catch {
    return false;
  }
}
/** `( set -C; printf … > <path> ) 2>/dev/null`: true for the one asker that made the file, which then holds the text. */
export function createOnly(st: Shell, path: string, text: string): boolean {
  return ok(put(st, path, "wx", encode(text)));
}
/** `ln <ready> <path> 2>/dev/null`: true for the one asker whose finished file took the name. */
export function linkInto(st: Shell, ready: string, path: string): boolean {
  return ok(link(st, ready, path));
}
/**
 * One try at the common lock, a folder: `mkdir`, then the holder's start in `since`, its id in `pid`, and `what` when it
 * is given, in that order, since whoever can read the id must find the start. An empty start leaves no `since`. Read the
 * start before this call, so that the lock stands without its id for as short a time as can be. Waiting, and taking a dead
 * holder's lock, are the caller's: each kind has its own rule.
 */
export function takeLock(st: Shell, path: string, holder: { readonly pid: string; readonly start: string; readonly what?: string }): boolean {
  if (!makeFolderOnly(st, path)) return false;
  if (holder.start !== "") writeText(st, `${path}/since`, `${holder.start}\n`);
  writeText(st, `${path}/pid`, `${holder.pid}\n`);
  if (holder.what !== undefined && holder.what !== "") writeText(st, `${path}/what`, `${holder.what}\n`);
  return true;
}
/**
 * `_slots_drop <store> <path>`: gives the common lock back. It is renamed into a new folder of its store, `.gone.` and a name
 * by chance, and deleted with that, so nobody meets it half gone. Where no folder can be made there, the lock stays and
 * nothing is said, as in the shell. A lock that is not in its store is a fault of the program, refused before it is moved.
 */
export function dropLock(st: Shell, store: string, path: string): void {
  if (path === "" || !isDir(st, store)) return;
  removable(st, store, [path]);
  for (let tries = 0; tries < 32; tries++) {
    const fresh = `${store}/.gone.${st.pid}.${random()}.${tries}`;
    if (!makeFolderOnly(st, fresh)) continue;
    if (ok(moveInto(st, path, `${fresh}/d`))) removeTree(st, store, [fresh]);
    else removeEmpty(st, fresh);
    return;
  }
}
/**
 * Whether the process that wrote `<pid>` and its start still lives: false when the id is free or now another's. With no
 * start on record, or none that `ps` can tell now, a process of that id is enough.
 */
export function holderAlive(st: Shell, pid: string, start: string): boolean {
  if (!/^[0-9]+$/.test(pid) || !isAlive(Number(pid))) return false;
  if (start === "") return true;
  const found = startOf(st, Number(pid));
  return found === "" || found === start;
}
/** `find <path> -maxdepth 0 -mmin +<minutes>`: true when the path itself last changed longer ago. find counts a begun minute as a whole one, so it is true from one second past. */
export function olderThan(st: Shell, path: string, minutes: number): boolean {
  const facts = fileFacts(st, path);
  return facts !== undefined && now(st) - facts.mtime > minutes * 60;
}
