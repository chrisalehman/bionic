// Files and folders. Nothing here throws: a failure is the status or the empty text the shell got, and says nothing.
// A relative path is taken from `$PWD`, so each takes the state first.
import { type Stats, lstatSync, realpathSync, rmSync, statSync, unlinkSync } from "node:fs";
import { homedir, userInfo } from "node:os";
import { basename as lastPart, dirname as folderOf, isAbsolute, join, normalize } from "node:path/posix";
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
/** `[ <a> -nt <b> ]`: true too when only `a` exists. Bash 3.2 compares whole seconds, later ones fractions too. */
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
/** `rm -f <path> …`: a path that is not there is no failure, a folder is one and stays. */
export function removeFile(st: Shell, ...paths: readonly string[]): 0 | 1 {
  let rc: 0 | 1 = 0;
  for (const path of paths) {
    if (path === "") continue;
    try {
      const full = fromPwd(st, path);
      if (lstatSync(full).isDirectory()) rc = 1;
      else unlinkSync(full);
    } catch (error) {
      if (codeOf(error) !== "ENOENT") rc = 1;
    }
  }
  return rc;
}

/**
 * `rm -rf <path> …`: a link is removed, not followed. `owner` is the folder the shell built the paths under. A path that is
 * not in it, and one that no script may remove whoever owns it, is a fault of the program: the whole call is refused before
 * the disk is touched. The links of the folder a path sits in are followed to tell where it is, and never the path's last part.
 */
export function removeTree(st: Shell, owner: string, paths: readonly string[], remove: (path: string) => void = removeWhole): 0 | 1 {
  const homes = [st.env["HOME"] ?? "", homedir(), userInfo().homedir].filter((home) => home !== "").map((home) => placed(fromPwd(st, home)).path);
  const place = owner === "" ? "/" : placed(fromPwd(st, owner)).path;
  const refuse = (path: string, why: string): never => {
    throw new Error(`a removal was refused: '${path}' ${why}; its owner is '${owner}'`);
  };
  const found = paths.map((path) => {
    const bare = path.replace(/\/+$/, "");
    const last = lastPart(bare);
    if (bare === "" || last === "." || last === "..") return refuse(path, "is empty, the root, `.` or `..`");
    const parent = placed(folderOf(fromPwd(st, bare)));
    const full = join(parent.path, last);
    if (homes.some((home) => holds(full, home))) return refuse(path, "is the home or holds it");
    if (place === "/" || homes.some((home) => holds(place, home))) return refuse(path, "cannot be removed: its owner is no folder a removal may work in");
    if (!isIn(place, parent.path)) return refuse(path, "is not in its owner");
    const facts = seen(full);
    return { full, there: parent.there && facts !== undefined && !(path !== bare && facts.isFile()) }; // `file/` names nothing
  });
  let rc: 0 | 1 = 0;
  for (const { full, there } of found) {
    if (!there) continue; // `rm -rf` says 0 for a path it cannot come to, whatever the reason
    try {
      remove(full);
    } catch {
      rc = 1;
    }
  }
  return rc;
}
/** The one place where a folder goes with all it holds. */
function removeWhole(path: string): void {
  rmSync(path, { recursive: true, force: true });
}

/** The path as the system would take it: from `$PWD`, with no `..` worked out, since `..` after a link leads elsewhere. */
function fromPwd(st: Shell, path: string): string {
  return isAbsolute(path) ? path : `${st.PWD}/${path}`;
}
/** Where a folder is, every link in it followed; what is not there is taken as written, after the part that is. */
function placed(folder: string): { readonly path: string; readonly there: boolean } {
  try {
    return { path: realpathSync.native(folder), there: true };
  } catch {
    const up = folderOf(folder);
    return { path: up === folder ? folder : join(placed(up).path, lastPart(folder)), there: false };
  }
}
/** Whether `path` is `folder` or lies in it, by their names. */
function isIn(folder: string, path: string): boolean {
  return path === folder || path.startsWith(`${folder}/`);
}
/** Whether `folder` is `home` or a folder above it, by name or as the same folder under another one. */
function holds(folder: string, home: string): boolean {
  if (isIn(folder, home)) return true;
  const known = seen(folder);
  if (known === undefined) return false;
  for (let at = home; at !== folderOf(at); at = folderOf(at)) {
    const one = seen(at);
    if (one !== undefined && one.dev === known.dev && one.ino === known.ino) return true;
  }
  return false;
}
/** What stands at a path, a link not followed; undefined when nothing does or it cannot be reached. */
function seen(path: string): Stats | undefined {
  try {
    return lstatSync(path);
  } catch {
    return undefined;
  }
}
export function codeOf(error: unknown): unknown {
  return error instanceof Error && "code" in error ? error.code : undefined;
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
 * when nothing fits. `.*` gives `.` and `..` under bash 3.2 and not under 5.3.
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
