// Files and folders. Nothing here throws: a failure is the status or the empty text the shell got, and says nothing.
// A relative path is taken from `$PWD`, so each takes the state first; an empty one is a path to nothing, as in the shell.
import { Buffer } from "node:buffer";
import { randomInt } from "node:crypto";
import {
  type BigIntStats, type Stats, accessSync, chmodSync, closeSync, constants, fstatSync, linkSync, lstatSync, mkdirSync, openSync, readdirSync,
  readFileSync, readlinkSync, readSync, realpathSync, renameSync, rmdirSync, rmSync, statSync, symlinkSync, unlinkSync, utimesSync, writeSync,
} from "node:fs";
import { homedir, userInfo } from "node:os";
import { basename as lastPart, dirname as folderOf, isAbsolute, join, normalize } from "node:path/posix";
import type { Shell, Voice } from "../shapes.ts";
import { atLeast, during, ok } from "./codes.ts";
import { cap } from "./out.ts";
import { glob } from "./pattern.ts";
import { run } from "./proc.ts";
import { compare, decode, encode, type Locale, splitWords } from "./text.ts";

// ---- tests

/** `[ -f <path> ]`: a link is followed. */
export function isFile(st: Shell, path: string): boolean {
  return stats(st, path)?.isFile() ?? false;
}
/** `[ -d <path> ]`: a link is followed. */
export function isDir(st: Shell, path: string): boolean {
  return stats(st, path)?.isDirectory() ?? false;
}
/** `[ -L <path> ]` */
export function isLink(st: Shell, path: string): boolean {
  return stats(st, path, false)?.isSymbolicLink() ?? false;
}
/** `[ -e <path> ]`: a link to nothing does not exist. */
export function exists(st: Shell, path: string): boolean {
  return stats(st, path) !== undefined;
}
/** `[ -s <path> ]` */
export function hasContent(st: Shell, path: string): boolean {
  return (stats(st, path)?.size ?? 0n) > 0n;
}
/** `[ -r <path> ]` */
export function isReadable(st: Shell, path: string): boolean {
  return may(st, path, constants.R_OK);
}
/** `[ -w <path> ]` */
export function isWritable(st: Shell, path: string): boolean {
  return may(st, path, constants.W_OK);
}
/** `[ -x <path> ]` */
export function isRunnable(st: Shell, path: string): boolean {
  return may(st, path, constants.X_OK);
}
/** `[ -O <path> ]` */
export function ownedByMe(st: Shell, path: string): boolean {
  return stats(st, path)?.uid === BigInt(process.geteuid?.() ?? -1);
}
/** `[ <a> -nt <b> ]`: true too when only `a` exists. Bash 3.2 compares whole seconds, later ones fractions too; find's `-newer` is `newerThan`. */
export function isNewer(st: Shell, a: string, b: string): boolean {
  return isLater(stats(st, a), stats(st, b), atLeast(st.bash, 4, 0));
}
/** `[ <a> -ot <b> ]`: true too when only `b` exists. */
export function isOlder(st: Shell, a: string, b: string): boolean {
  return isNewer(st, b, a);
}
/** `find <path> -newer <than>` for the path itself: fractions of a second count, whatever bash runs. A link at `path` is not followed, one at `than` is. */
export function newerThan(st: Shell, path: string, than: string): boolean {
  const reference = stats(st, than);
  return reference !== undefined && isLater(stats(st, path, false), reference, true);
}
/** `[ <a> -ef <b> ]` */
export function sameFile(st: Shell, a: string, b: string): boolean {
  return areSame(stats(st, a), stats(st, b));
}
/** `cmp -s <a> <b>`: 2 when one cannot be read. */
export function sameBytes(st: Shell, a: string, b: string): 0 | 1 | 2 {
  try {
    return readFileSync(at(st, a)).equals(readFileSync(at(st, b))) ? 0 : 1;
  } catch {
    return 2;
  }
}

/** What `stat` prints. */
export interface Facts {
  readonly size: number;
  /** `%m`: whole seconds. */
  readonly mtime: number;
  /** `%Fm`: the seconds with their nine decimals, as text: a number does not hold them. */
  readonly mtimeExact: string;
  /** `%B`: when it was made, in whole seconds. */
  readonly birth: number;
  /** `%i`, as text: it may be larger than a number holds. */
  readonly inode: string;
  readonly device: string;
  readonly owner: number;
  /** `%Lp`: the permissions in octal, as `600`. */
  readonly mode: string;
}
/** `stat`: a link is not followed, unlike `[ -f ]`; `follow` is `-L`, which gives a link to nothing its own facts. Undefined when the path is not there. */
export function fileFacts(st: Shell, path: string, options?: { readonly follow?: boolean }): Facts | undefined {
  const facts = stats(st, path, options?.follow ?? false, true);
  if (facts === undefined) return undefined;
  const { mtimeNs, birthtimeNs } = facts;
  return {
    size: Number(facts.size), mtime: Number(mtimeNs / SECOND), mtimeExact: `${mtimeNs / SECOND}.${String(mtimeNs % SECOND).padStart(9, "0")}`,
    birth: Number(birthtimeNs / SECOND), inode: String(facts.ino), device: String(facts.dev), owner: Number(facts.uid), mode: (facts.mode & 0o777n).toString(8),
  };
}
const SECOND = 1_000_000_000n;

/** What stands at a path, its times and numbers whole; undefined when nothing does or it cannot be reached. `orLink`: a link to nothing is itself. */
function stats(st: Shell, path: string, follow = true, orLink = false): BigIntStats | undefined {
  try {
    return follow ? statSync(at(st, path), { bigint: true }) : lstatSync(at(st, path), { bigint: true });
  } catch (error) {
    return follow && orLink && codeOf(error) === "ENOENT" ? stats(st, path, false) : undefined;
  }
}
function areSame(a: BigIntStats | undefined, b: BigIntStats | undefined): boolean {
  return a !== undefined && b !== undefined && a.dev === b.dev && a.ino === b.ino;
}
function isLater(a: BigIntStats | undefined, b: BigIntStats | undefined, fractions: boolean): boolean {
  if (a === undefined || b === undefined) return a !== undefined;
  return fractions ? a.mtimeNs > b.mtimeNs : a.mtimeNs / SECOND > b.mtimeNs / SECOND;
}
function may(st: Shell, path: string, what: number): boolean {
  try {
    accessSync(at(st, path), what);
    return true;
  } catch {
    return false;
  }
}

// ---- reading

/** `cat <path>` and `$(<path)` before trimming; undefined when it cannot be read. */
export function readText(st: Shell, path: string): string | undefined {
  try {
    return decode(readFileSync(at(st, path)));
  } catch {
    return undefined;
  }
}
/** Each line of a file, held one at a time: for a transcript or a log too large to hold. A last line with no newline is given; none when it cannot be read. */
export function eachLine(st: Shell, path: string): Iterable<string> {
  return linesOf(st, path);
}
function* linesOf(st: Shell, path: string): Generator<string, void> {
  const fd = opened(st, path);
  if (fd === undefined) return;
  try {
    const block = Buffer.allocUnsafe(BLOCK);
    let rest: Buffer[] = []; // the start of a line whose end is still to come
    for (;;) {
      const read = block.subarray(0, readAt(fd, block, null));
      if (read.length === 0) break;
      const end = read.lastIndexOf(NEWLINE);
      if (end < 0) {
        rest.push(Buffer.from(read));
        continue;
      }
      const text = decode(Buffer.concat([...rest, read.subarray(0, end)]));
      rest = [Buffer.from(read.subarray(end + 1))];
      yield* text.split("\n");
    }
    const last = Buffer.concat(rest);
    if (last.length > 0) yield decode(last);
  } finally {
    closeSync(fd);
  }
}
/** `tail -<n> <path>`, as lines, without holding the file. */
export function tailLines(st: Shell, path: string, n: number): readonly string[] {
  const fd = opened(st, path);
  if (fd === undefined) return [];
  try {
    const parts: Buffer[] = [];
    // One newline more than the lines asked for: the last ends the last line, the first ends the line before them.
    for (let from = Number(fstatSync(fd).size), newlines = 0; from > 0 && newlines <= n;) {
      const block = Buffer.alloc(Math.min(BLOCK, from));
      from -= block.length;
      const read = block.subarray(0, readAt(fd, block, from));
      parts.unshift(read);
      for (const byte of read) if (byte === NEWLINE) newlines += 1;
    }
    const all = decode(Buffer.concat(parts)).split("\n");
    if (all.at(-1) === "") all.pop();
    return all.slice(Math.max(0, all.length - n));
  } finally {
    closeSync(fd);
  }
}
/**
 * `head -n 1 <path>` and `IFS= read -r v < <path>`: the first line as it stands, an empty text when there is none or it
 * cannot be read. A plain `read -r v < <path>` cuts the blanks of `$IFS` off it: `readFields(firstLine(st, path), st.IFS, 1)[0]`.
 */
export function firstLine(st: Shell, path: string): string {
  for (const line of eachLine(st, path)) return line;
  return "";
}
const BLOCK = 65536;
const NEWLINE = 10;

function opened(st: Shell, path: string): number | undefined {
  try {
    return openSync(at(st, path), "r");
  } catch {
    return undefined;
  }
}
/** How many bytes came: none at the end, and none from a folder, which opens and cannot be read. */
function readAt(fd: number, into: Buffer, from: number | null): number {
  try {
    return readSync(fd, into, 0, into.length, from);
  } catch {
    return 0;
  }
}

// ---- writing. Each gives the command's status.

/** `… > <path>`: the file is emptied, then written. Another reader can see it half written, as in the shell. */
export function writeText(st: Shell, path: string, text: string): 0 | 1 {
  return put(st, path, "w", encode(text));
}
/** `… >> <path>`: one write for the whole text, so two sessions' lines do not mix. */
export function appendText(st: Shell, path: string, text: string): 0 | 1 {
  return put(st, path, "a", encode(text));
}
/**
 * `t="$(mktemp <path>.XXXXXX)" && … > "$t" && mv -f "$t" <path>`: a reader sees the old file or the new one. The new one is
 * mktemp's, so only the owner may read it. Where the shell made its temporary file otherwise, write the three acts out.
 */
export function writeWhole(st: Shell, path: string, text: string): 0 | 1 {
  const temp = tempFile(st, `${path}.XXXXXX`);
  if (temp === "") return 1;
  if (ok(writeText(st, temp, text)) && ok(moveInto(st, temp, path))) return 0;
  removeFile(st, temp);
  return 1;
}
/** Opens as asked, writes every byte and closes: `wx` makes the file or fails. */
export function put(st: Shell, path: string, how: "w" | "a" | "wx", bytes: Uint8Array, mode = 0o666): 0 | 1 {
  let fd: number;
  try {
    fd = openSync(at(st, path), how, mode);
  } catch {
    return 1;
  }
  try {
    for (let done = 0; done < bytes.length;) done += writeSync(fd, bytes, done);
    return 0;
  } catch {
    return 1;
  } finally {
    closeSync(fd);
  }
}
/** `mv -f <from> <to>`: a rename in place; into `to` when that is a folder. To another disk `mv` itself is started, which copies and removes. */
export function moveInto(st: Shell, from: string, to: string): number {
  const target = within(st, from, to);
  if (target !== to && areSame(stats(st, from, false), stats(st, target, false))) return 2;
  try {
    renameSync(at(st, from), at(st, target));
    return 0;
  } catch (error) {
    return codeOf(error) === "EXDEV" ? run(st, ["mv", "-f", from, to], { err: "null" }).rc : 1;
  }
}
/** `cp <from> <to>`, one file: into `to` when that is a folder. A new file gets the mode of `from`, one that is there keeps its own. */
export function copy(st: Shell, from: string, to: string): 0 | 1 {
  const target = within(st, from, to);
  const facts = stats(st, from);
  if (facts === undefined || areSame(facts, stats(st, target))) return 1;
  try {
    return put(st, target, "w", readFileSync(at(st, from)), Number(facts.mode & 0o777n));
  } catch {
    return 1;
  }
}
/** `ln [-s] <target> <path>` where the name need not be won: a lock uses `linkInto`. Into `path` when that is a folder. */
export function link(st: Shell, target: string, path: string, options?: { readonly symbolic?: boolean }): 0 | 1 {
  return done(() => {
    const name = at(st, within(st, target, path));
    if (options?.symbolic === true) symlinkSync(asGiven(target), name);
    else linkSync(at(st, target), name);
  });
}
/** Where mv, cp and ln put `from`: at `to`, or under its own name in it when it is a folder. */
function within(st: Shell, from: string, to: string): string {
  return isDir(st, to) ? `${to}/${basename(from)}` : to;
}
/** `readlink <path>`; undefined when it is no link. */
export function readLink(st: Shell, path: string): string | undefined {
  try {
    return decode(readlinkSync(at(st, path), { encoding: "buffer" }));
  } catch {
    return undefined;
  }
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
  let rc: 0 | 1 = 0;
  for (const { full, there } of removable(st, owner, paths)) {
    if (!there) continue; // `rm -rf` says 0 for a path it cannot come to, whatever the reason
    try {
      remove(full);
    } catch {
      rc = 1;
    }
  }
  return rc;
}
/** Where each path is and whether it is there, once all of them may be removed for that owner: the refusal of `removeTree`, for one who must know it before it moves a thing. */
export function removable(st: Shell, owner: string, paths: readonly string[]): readonly { readonly full: string; readonly there: boolean }[] {
  const homes = [st.env["HOME"] ?? "", homedir(), userInfo().homedir].filter((home) => home !== "").map((home) => placed(fromPwd(st, home)).path);
  const place = owner === "" ? "/" : placed(fromPwd(st, owner)).path;
  const refuse = (path: string, why: string): never => {
    throw new Error(`a removal was refused: '${path}' ${why}; its owner is '${owner}'`);
  };
  return paths.map((path) => {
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
  return done(() => mkdirSync(at(st, path), { recursive: true }));
}
/** `rmdir <path>` */
export function removeEmpty(st: Shell, path: string): 0 | 1 {
  const folder = at(st, path);
  return done(() => rmdirSync(folder));
}
/**
 * `touch -t <time> <path>` and `touch -r <like> <path>`: a file that is not there is made. The program is started for `like`:
 * a time set from here goes through a number that is exact to a ten-millionth of a second, and a file's is finer.
 */
export function touch(st: Shell, path: string, to: { readonly at: number } | { readonly like: string }): 0 | 1 {
  if ("like" in to) return ok(run(st, ["touch", "-r", to.like, path], { err: "null" })) ? 0 : 1;
  if (!exists(st, path) && !ok(appendText(st, path, ""))) return 1;
  return done(() => utimesSync(at(st, path), to.at, to.at));
}
/** `chmod <mode> <path>`, the mode in octal. */
export function setMode(st: Shell, mode: string, path: string): 0 | 1 {
  return /^[0-7]+$/.test(mode) ? done(() => chmodSync(at(st, path), parseInt(mode, 8))) : 1;
}
/** `umask <mask>` while `run` runs: `077` makes files that only the owner reads. */
export function withMask(mask: string, run: () => never): never;
export function withMask<T>(mask: string, run: () => Promise<T>): Promise<T>;
export function withMask<T>(mask: string, run: () => T): T;
export function withMask(mask: string, run: () => unknown): unknown {
  const before = process.umask(parseInt(mask, 8));
  return during(run, () => { process.umask(before); });
}
/**
 * `mktemp <template>`: the new file's path, the `X`s at its end replaced; an empty text when it cannot be made. With no
 * template macOS's mktemp takes the system's own temp folder, whatever TMPDIR says, and Linux's takes TMPDIR. Only the
 * program knows that folder, so it is started for this one form.
 */
export function tempFile(st: Shell, template?: string): string {
  if (template === undefined) return printed(st, ["mktemp"]);
  return fresh(template, (path) => closeSync(openSync(at(st, path), "wx", 0o600)));
}
/** `mktemp -d <template>`: the same for a folder. */
export function tempFolder(st: Shell, template?: string): string {
  if (template === undefined) return printed(st, ["mktemp", "-d"]);
  return fresh(template, (path) => mkdirSync(at(st, path), 0o700));
}
function printed(st: Shell, words: readonly string[]): string {
  const answer = run(st, words, { err: "null" });
  return ok(answer) ? cap(answer.out) : "";
}
function fresh(template: string, make: (path: string) => void): string {
  const stem = template.replace(/X+$/, "");
  const marks = template.length - stem.length;
  for (let tries = 0; tries < 100; tries++) {
    let path = stem;
    for (let i = 0; i < marks; i++) path += LETTERS[randomInt(LETTERS.length)] ?? "";
    try {
      make(path);
      return path;
    } catch (error) {
      if (codeOf(error) !== "EEXIST" || marks === 0) return "";
    }
  }
  return "";
}
const LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789";

function done(act: () => void): 0 | 1 {
  try {
    act();
    return 0;
  } catch {
    return 1;
  }
}
/** The path a call of the system is handed. A name that is not UTF-8 is handed over by its bytes. */
export function at(st: Shell, path: string): string | Buffer {
  return asGiven(path === "" ? "" : fromPwd(st, path));
}
function asGiven(path: string): string | Buffer {
  return path.isWellFormed() ? path : Buffer.from(encode(path));
}

// ---- names

/**
 * An unquoted file pattern: `"$d"/roster-*.state` is `globUnder(loc, st, d, "roster-*.state")`; the folder is taken as it
 * stands. The paths in the locale's order, a leading dot passed over unless the pattern writes it, and the pattern itself
 * when nothing fits or under `set -f`. One that ends in `/` finds folders, and keeps the slash. `.*` gives `.` and `..`
 * under bash 3.2 and not under 5.3.
 */
export function globUnder(loc: Locale, st: Shell, folder: string, pattern: string): readonly string[] {
  return expanded(loc, st, `${folder}/`, pattern);
}
/** An unquoted `$v`: split as `splitWords` does, then, but for `set -f`, each word that is a pattern replaced by the names it fits. */
export function expandWords(loc: Locale, st: Shell, value: string, ifs: string = st.IFS): readonly string[] {
  return splitWords(value, ifs).flatMap((word) => expanded(loc, st, "", word));
}
function expanded(loc: Locale, st: Shell, start: string, pattern: string): readonly string[] {
  if (st.options.noglob || !isPattern(pattern)) return [start + pattern];
  let found: readonly string[] = [start];
  const parts = pattern.split("/");
  for (const [i, part] of parts.entries()) {
    const last = i === parts.length - 1;
    // Slashes past the first are kept after a plain name and not after a pattern, as in bash.
    if (part === "") found = last || isPattern(parts[i - 1] ?? "") ? found : found.map((base) => `${base}/`);
    else {
      const names = found.flatMap((base) => fitting(loc, st, base, part).map((name) => base + name));
      found = last ? names : names.filter((path) => isDir(st, path)).map((path) => `${path}/`);
    }
  }
  // The order is the locale's in every bash, where `[[ a < b ]]` goes by byte in 3.2.
  const order: Locale = { ctype: loc.ctype, collate: loc.collate, nocase: false };
  return found.length === 0 ? [start + pattern] : [...found].sort((a, b) => compare(order, a, b));
}
/** The names in the folder `base` that one part of a pattern fits. `nocasematch` does not reach file names. */
function fitting(loc: Locale, st: Shell, base: string, part: string): readonly string[] {
  if (!isPattern(part)) {
    const name = part.replace(/\\(.)/g, "$1");
    return stats(st, base + name, false) === undefined ? [] : [name];
  }
  const hidden = /^\\?\./.test(part);
  const names = [...(hidden && !atLeast(st.bash, 5, 2) ? [".", ".."] : []), ...namesIn(st, base === "" ? "." : base)];
  return names.filter((name) => (hidden || !name.startsWith(".")) && glob({ ...loc, nocase: false }, name, part));
}
function isPattern(text: string): boolean {
  return /[*?]|\[.*\]/s.test(text.replace(/\\./gs, ""));
}
/** The names in a folder in the disk's own order, which is find's; none when it cannot be read. */
function namesIn(st: Shell, folder: string): readonly string[] {
  try {
    return readdirSync(at(st, folder), { encoding: "buffer" }).map((name) => decode(name));
  } catch {
    return [];
  }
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
 * not entered. `follow` is `-L`. Its other tests, `-name`, `-newer`, `-mmin`, are the loop's: `glob`, `newerThan`, `olderThan`.
 */
export function walk(st: Shell, path: string, options: { readonly mindepth?: number; readonly maxdepth?: number; readonly into?: (found: Found) => boolean; readonly follow?: boolean } = {}): Iterable<Found> {
  const { mindepth = 0, maxdepth = Infinity, into = () => true, follow = false } = options;
  function* from(path: string, name: string, depth: number, above: readonly BigIntStats[]): Generator<Found, void> {
    const facts = (follow ? stats(st, path) : undefined) ?? stats(st, path, false);
    // macOS's find leaves out a folder it was handed and may not enter, and gives one it comes to.
    if (facts === undefined || (depth === 0 && facts.isDirectory() && !isRunnable(st, path))) return;
    const found: Found = { path, name, depth, kind: facts.isDirectory() ? "dir" : facts.isFile() ? "file" : facts.isSymbolicLink() ? "link" : "other" };
    if (depth >= mindepth) yield found;
    // A link followed back to a folder it lies in is given and not entered.
    if (found.kind !== "dir" || depth >= maxdepth || above.some((one) => areSame(one, facts)) || (depth >= mindepth && !into(found))) return;
    const base = path.endsWith("/") ? path : `${path}/`;
    for (const next of namesIn(st, path)) yield* from(base + next, next, depth + 1, [...above, facts]);
  }
  return from(path, basename(path), 0, []);
}
/**
 * `ls [-t] <path> …`: the paths that are there, in the locale's order, or newest first. One folder alone gives the names in
 * it, but for those that begin with a dot.
 */
export function list(loc: Locale, st: Shell, paths: readonly string[], options?: { readonly newest?: boolean }): readonly string[] {
  const [folder = ""] = paths;
  const inside = paths.length === 1 && isDir(st, folder);
  const names = inside ? namesIn(st, folder).filter((name) => !name.startsWith(".")) : paths;
  const found = names.flatMap((name) => {
    const facts = inside ? stats(st, `${folder}/${name}`, false) : stats(st, name) ?? stats(st, name, false);
    return facts === undefined ? [] : [{ name, time: options?.newest === true ? facts.mtimeNs : 0n }];
  });
  return found.sort((a, b) => (a.time === b.time ? compare(loc, a.name, b.name) : a.time < b.time ? 1 : -1)).map(({ name }) => name);
}

/** The program `dirname`, without its newline. */
export function dirname(path: string): string {
  const bare = path.replace(/\/+$/, "");
  if (bare === "") return path === "" ? "." : "/";
  const cut = bare.lastIndexOf("/");
  return cut < 0 ? "." : bare.slice(0, cut).replace(/\/+$/, "") || "/";
}
/** The program `basename <path> [<suffix>]`, without its newline. */
export function basename(path: string, suffix = ""): string {
  const bare = path.replace(/\/+$/, "");
  if (bare === "") return path === "" ? "" : "/";
  const name = bare.slice(bare.lastIndexOf("/") + 1);
  return suffix !== "" && name !== suffix && name.endsWith(suffix) ? name.slice(0, -suffix.length) : name;
}

// ---- the folder

/**
 * `cd <path>`: sets `$PWD` and `OLDPWD`, links kept; 1 when it cannot be entered. A path that begins with a name is looked
 * for in the folders of CDPATH first, and where one of them has it `cd` prints the folder it came to.
 */
export function cd(st: Shell & Voice, path: string): 0 | 1 {
  const to = entered(st, path);
  if (to === undefined) return 1;
  st.env = { ...st.env, OLDPWD: st.PWD, PWD: to.folder };
  st.PWD = to.folder;
  st.out(to.said);
  return 0;
}
/** `$( cd <path> 2>/dev/null && pwd )`: the logical path, after what `cd` printed of it; empty when it cannot be entered. */
export function cdPwd(st: Shell, path: string): string {
  const to = entered(st, path);
  return to === undefined ? "" : to.said + to.folder;
}
/** `$( cd <path> 2>/dev/null && pwd -P )`: the same with every link of the path followed. */
export function physical(st: Shell, path: string): string {
  const to = entered(st, path);
  if (to === undefined) return "";
  const names: string[] = [];
  let root = rootOf(to.folder);
  const left = to.folder.split("/");
  for (let name = left.shift(); name !== undefined; name = left.shift()) {
    if (name === "..") names.pop();
    if (name === "" || name === "." || name === "..") continue;
    names.push(name); // as it was written: a disk that ignores letter case is not asked for its own
    const link = readLink(st, root + names.join("/"));
    if (link === undefined) continue;
    left.unshift(...link.split("/"));
    names.pop();
    if (!link.startsWith("/")) continue;
    root = rootOf(link);
    names.length = 0;
  }
  return to.said + root + names.join("/");
}
/** Two slashes at the start of a path, and no more, are kept by bash. */
function rootOf(path: string): "/" | "//" {
  return /^\/\/(?!\/)/.test(path) ? "//" : "/";
}
/** Where `cd <path>` goes and what it prints. An empty path is a failure from bash 5.3 on; before, the folder of CDPATH or this one. */
function entered(st: Shell, path: string): { readonly folder: string; readonly said: string } | undefined {
  if (path === "" && atLeast(st.bash, 5, 3)) return undefined;
  const places = st.env["CDPATH"] ?? "";
  if (places !== "" && !/^(\/|\.\.?(\/|$))/.test(path)) {
    for (const place of places.split(":")) {
      const folder = folderAt(st, `${(ofHome(st, place) || st.PWD).replace(/\/?$/, "/")}${path}`);
      if (folder !== undefined) return { folder, said: place === "" ? "" : `${folder}\n` };
    }
  }
  const folder = folderAt(st, path);
  return folder === undefined ? undefined : { folder, said: "" };
}
/** A leading `~` or `~name` replaced by that person's home; one of a name nobody has stays. */
function ofHome(st: Shell, path: string): string {
  const [tilde = "", name = ""] = /^~([^/]*)/.exec(path) ?? [];
  if (tilde === "") return path;
  const home = name === "" ? st.env["HOME"] ?? userInfo().homedir : /^[\w.-]+$/.test(name) ? run(st, ["/bin/sh", "-c", `printf %s ~${name}`]).out : tilde;
  return home + path.slice(tilde.length);
}
/** What `$PWD` is in the folder at a path. Where the names do not lead to one, bash asks the system, to which `link/..` is above the link's end. */
function folderAt(st: Shell, path: string): string | undefined {
  const full = fromPwd(st, path);
  const named = byName(st, full);
  if (named !== undefined) return named;
  return isDir(st, full) && isRunnable(st, full) ? decode(realpathSync.native(at(st, full), "buffer")) : undefined;
}
/** A `..` takes away the name before it, link or not, once that is a folder. */
function byName(st: Shell, full: string): string | undefined {
  const root = rootOf(full);
  const names: string[] = [];
  for (const name of full.split("/")) {
    if (name === "" || name === ".") continue;
    if (name !== "..") names.push(name);
    else if (isDir(st, root + names.join("/"))) names.pop();
    else return undefined;
  }
  const to = root + names.join("/");
  return isDir(st, to) && isRunnable(st, to) ? to : undefined;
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
