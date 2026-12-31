// Files and folders. Nothing here throws: a failure is the status or the empty text the shell got, and says nothing.
// A relative path is taken from `$PWD`, so each takes the state first.
import { statSync } from "node:fs";
import { isAbsolute, normalize } from "node:path/posix";
import type { Shell } from "../shapes.ts";
import type { Locale } from "./text.ts";
import { unwritten } from "./unwritten.ts";

// ---- tests

/** `[ -f <path> ]`: a link is followed. */
export function isFile(st: Shell, path: string): boolean {
  return unwritten("isFile");
}
/** `[ -d <path> ]`: a link is followed. */
export function isDir(st: Shell, path: string): boolean {
  return unwritten("isDir");
}
/** `[ -L <path> ]` */
export function isLink(st: Shell, path: string): boolean {
  return unwritten("isLink");
}
/** `[ -e <path> ]`: a link to nothing does not exist. */
export function exists(st: Shell, path: string): boolean {
  return unwritten("exists");
}
/** `[ -s <path> ]` */
export function hasContent(st: Shell, path: string): boolean {
  return unwritten("hasContent");
}
/** `[ -r <path> ]` */
export function isReadable(st: Shell, path: string): boolean {
  return unwritten("isReadable");
}
/** `[ -w <path> ]` */
export function isWritable(st: Shell, path: string): boolean {
  return unwritten("isWritable");
}
/** `[ -x <path> ]` */
export function isRunnable(st: Shell, path: string): boolean {
  return unwritten("isRunnable");
}
/** `[ -O <path> ]` */
export function ownedByMe(st: Shell, path: string): boolean {
  return unwritten("ownedByMe");
}
/** `[ <a> -nt <b> ]`: true too when only `a` exists. Whole seconds are compared, as the bash that runs the scripts does. */
export function isNewer(st: Shell, a: string, b: string): boolean {
  return unwritten("isNewer");
}
/** `[ <a> -ot <b> ]`: true too when only `b` exists. */
export function isOlder(st: Shell, a: string, b: string): boolean {
  return unwritten("isOlder");
}
/** `[ <a> -ef <b> ]` */
export function sameFile(st: Shell, a: string, b: string): boolean {
  return unwritten("sameFile");
}
/** `cmp -s <a> <b>`: 2 when one cannot be read. */
export function sameBytes(st: Shell, a: string, b: string): 0 | 1 | 2 {
  return unwritten("sameBytes");
}

/** What `stat` prints. */
export interface Facts {
  readonly size: number;
  /** `%m`: whole seconds. */
  readonly mtime: number;
  /** `%B`: when it was made, in whole seconds. */
  readonly birth: number;
  /** `%i`, as text: it may be larger than a number holds. */
  readonly inode: string;
  readonly device: string;
  readonly owner: number;
  /** `%Lp`: the permissions in octal, as `600`. */
  readonly mode: string;
}
/** `stat`: a link is not followed, unlike `[ -f ]`; `follow` is `-L`. Undefined when the path is not there. */
export function fileFacts(st: Shell, path: string, options?: { readonly follow?: boolean }): Facts | undefined {
  return unwritten("fileFacts");
}

// ---- reading

/** `cat <path>` and `$(<path)` before trimming; undefined when it cannot be read. */
export function readText(st: Shell, path: string): string | undefined {
  return unwritten("readText");
}
/** Each line of a file, held one at a time: for a transcript or a log too large to hold. A last line with no newline is given; none when it cannot be read. */
export function eachLine(st: Shell, path: string): Iterable<string> {
  return unwritten("eachLine");
}
/** `tail -<n> <path>`, as lines, without holding the file. */
export function tailLines(st: Shell, path: string, n: number): readonly string[] {
  return unwritten("tailLines");
}
/** `read -r v < <path>`: the first line, an empty text when there is none or it cannot be read. */
export function firstLine(st: Shell, path: string): string {
  return unwritten("firstLine");
}

// ---- writing. Each gives the command's status.

/** `… > <path>`: the file is emptied, then written. Another reader can see it half written, as in the shell. */
export function writeText(st: Shell, path: string, text: string): 0 | 1 {
  return unwritten("writeText");
}
/** `… >> <path>`: one write for the whole text, so two sessions' lines do not mix. */
export function appendText(st: Shell, path: string, text: string): 0 | 1 {
  return unwritten("appendText");
}
/** The text put under a fresh name in the same folder, then moved over `<path>`: a reader sees the old file or the new one. */
export function writeWhole(st: Shell, path: string, text: string): 0 | 1 {
  return unwritten("writeWhole");
}
/** `mv -f <from> <to>`: a rename in place; into `to` when that is a folder. */
export function moveInto(st: Shell, from: string, to: string): 0 | 1 {
  return unwritten("moveInto");
}
/** `cp [-p] [-R] [-n] <from> <to>`: `keep` is `-p`, `tree` is `-R`, `fresh` is `-n`. */
export function copy(st: Shell, from: string, to: string, options?: { readonly keep?: boolean; readonly tree?: boolean; readonly fresh?: boolean }): 0 | 1 {
  return unwritten("copy");
}
/** `ln [-s] <target> <path>` where the name need not be won: a lock uses `linkInto`. */
export function link(st: Shell, target: string, path: string, options?: { readonly symbolic?: boolean }): 0 | 1 {
  return unwritten("link");
}
/** `readlink <path>`; undefined when it is no link. */
export function readLink(st: Shell, path: string): string | undefined {
  return unwritten("readLink");
}
/** `rm -f <path> …`: a path that is not there is no failure. */
export function removeFile(st: Shell, ...paths: readonly string[]): 0 | 1 {
  return unwritten("removeFile");
}
/** `rm -rf <path> …`: a link is removed, not followed. */
export function removeTree(st: Shell, ...paths: readonly string[]): 0 | 1 {
  return unwritten("removeTree");
}
/** `mkdir -p <path>`; a lock uses `makeFolderOnly`. */
export function makeFolders(st: Shell, path: string): 0 | 1 {
  return unwritten("makeFolders");
}
/** `rmdir <path>` */
export function removeEmpty(st: Shell, path: string): 0 | 1 {
  return unwritten("removeEmpty");
}
/** `touch [-t … | -r <like>] <path>`: with no time, now by the machine's clock. */
export function touch(st: Shell, path: string, options?: { readonly at?: number; readonly like?: string }): 0 | 1 {
  return unwritten("touch");
}
/** `chmod <mode> <path>`, the mode in octal or as `u+x`. */
export function setMode(st: Shell, mode: string, path: string): 0 | 1 {
  return unwritten("setMode");
}
/** `umask <mask>` while `run` runs: `077` makes files that only the owner reads. */
export function withMask<T>(mask: string, run: () => T): T {
  return unwritten("withMask");
}
/** `mktemp <template>`: the new file's path, its `X`s replaced; an empty text when it cannot be made. With no template, a name in `TMPDIR`. */
export function tempFile(st: Shell, template?: string): string {
  return unwritten("tempFile");
}
/** `mktemp -d <template>` */
export function tempFolder(st: Shell, template?: string): string {
  return unwritten("tempFolder");
}

// ---- names

/**
 * An unquoted file pattern: `"$d"/roster-*.state` is `globUnder(loc, st, d, "roster-*.state")`; the folder is taken as it
 * stands. The paths in the locale's order, a leading dot passed over unless the pattern writes it, and the pattern itself
 * when nothing fits.
 */
export function globUnder(loc: Locale, st: Shell, folder: string, pattern: string): readonly string[] {
  return unwritten("globUnder");
}
/** An unquoted `$v` with no `set -f`: split as `splitWords` does, then each word that is a pattern replaced by the names it fits. */
export function expandWords(loc: Locale, st: Shell, value: string, ifs?: string): readonly string[] {
  return unwritten("expandWords");
}

/** One path `find` came to, below or at the path it was given, as it prints it. */
export interface Found {
  readonly path: string;
  readonly name: string;
  readonly kind: "file" | "dir" | "link" | "other";
  readonly depth: number;
}
/**
 * `find <path>`: every path, itself first, in the order find gives them. `into` false is `-prune`: the folder is given,
 * not entered. `follow` is `-L`. Its other tests, `-name`, `-newer`, `-mmin`, are the loop's: `glob`, `isNewer`, `olderThan`.
 */
export function walk(st: Shell, path: string, options?: { readonly mindepth?: number; readonly maxdepth?: number; readonly into?: (found: Found) => boolean; readonly follow?: boolean }): Iterable<Found> {
  return unwritten("walk");
}
/** `ls [-A] [-t] <folder>`: names in the locale's order, or newest first. */
export function list(loc: Locale, st: Shell, path: string, options?: { readonly hidden?: boolean; readonly newest?: boolean }): readonly string[] {
  return unwritten("list");
}

/** The program `dirname`, without its newline. */
export function dirname(path: string): string {
  return unwritten("dirname");
}
/** The program `basename <path> [<suffix>]`, without its newline. */
export function basename(path: string, suffix?: string): string {
  return unwritten("basename");
}

// ---- the folder

/** `cd <path>`: sets `$PWD` and `OLDPWD`, links kept; 1 when it cannot be entered. */
export function cd(st: Shell, path: string): 0 | 1 {
  return unwritten("cd");
}
/** `$( cd <path> 2>/dev/null && pwd )`: the logical path, empty when it cannot be entered. */
export function cdPwd(st: Shell, path: string): string {
  return unwritten("cdPwd");
}
/** `$( cd <path> 2>/dev/null && pwd -P )`: the path with every link followed, empty when it cannot be entered. */
export function physical(st: Shell, path: string): string {
  return unwritten("physical");
}

/** `$PWD` at the start: the one handed on when it is a clean path that still names this folder, else the physical one. */
export function firstPwd(handed: string | undefined, physical: string): string {
  if (handed === undefined || normalize(handed) !== handed || !isAbsolute(handed) || (handed !== "/" && handed.endsWith("/"))) return physical;
  try {
    const [a, b] = [statSync(handed), statSync(physical)];
    return a.dev === b.dev && a.ino === b.ino ? handed : physical;
  } catch {
    return physical;
  }
}
