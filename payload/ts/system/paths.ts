// What stands at a path, as the file system says and not by the path's text. "Nothing is there" is a value, and "it could not
// be told" is an error, so no caller takes the second for the first.
import { type Dirent, lstatSync, readdirSync, readFileSync, readlinkSync, realpathSync, type Stats } from "node:fs";
import { basename, dirname, isAbsolute, join } from "node:path";
import { failed, type Result, succeeded } from "../core/result.ts";
import { isWithin } from "../core/text/paths.ts";
import { type Timestamp, timestampAt } from "../core/time.ts";

export interface Unread {
  readonly path: string;
  /** The system's own name for it, such as `EACCES`. */
  readonly code: string;
}

export function codeOf(error: unknown): string {
  return error instanceof Error && "code" in error ? String(error.code) : String(error);
}

/** What the act gives, or null where nothing is at the path. */
export async function whereThere<T>(path: string, act: (path: string) => Promise<T>): Promise<Result<T | null, Unread>> {
  try {
    return succeeded(await act(path));
  } catch (error) {
    return absentOr(path, error);
  }
}

/** What stands at the path itself: a link is a link, whatever it points at. */
export function standing(path: string): Result<Stats | null, Unread> {
  try {
    return succeeded(lstatSync(path));
  } catch (error) {
    return absentOr(path, error);
  }
}

/** Whether a file stands at the path itself, as far as it can be told. */
export function isFile(path: string): boolean {
  const there = standing(path);
  return there.ok && there.value?.isFile() === true;
}

function absentOr(path: string, error: unknown): Result<null, Unread> {
  const code = codeOf(error);
  return code === "ENOENT" ? succeeded(null) : failed({ path, code });
}

/** When what stands at a path was changed last. Null for a moment no timestamp has. */
export function changedAt({ mtimeMs }: Stats): Timestamp | null {
  const at = timestampAt(mtimeMs / 1000);
  return at.ok ? at.value : null;
}

/** How deep a folder is looked through for its files, and how many of them are looked at: a person may name any folder. */
const DEEPEST = 8;
const MOST_FILES = 200;
export interface FilesUnder {
  readonly files: number;
  /** When the newest of them was changed. Null where there is none, and where not all were looked at, so that another may be newer. */
  readonly newest: Timestamp | null;
}
/** The files under a folder. No link is followed out of it, and a folder in it that cannot be read is passed over. */
export function filesUnder(folder: string): Result<FilesUnder, Unread> {
  const top = entriesOf(folder);
  if (!top.ok) return top;
  let files = 0;
  let newest: Timestamp | null = null;
  const left = [{ entries: top.value, depth: 1 }];
  for (const { entries, depth } of left) {
    for (const entry of entries) {
      const path = join(entry.parentPath, entry.name);
      const inside = entry.isDirectory() && depth < DEEPEST ? entriesOf(path) : null;
      if (inside?.ok === true) left.push({ entries: inside.value, depth: depth + 1 });
      if (!entry.isFile()) continue;
      files += 1;
      if (files === MOST_FILES) return succeeded({ files, newest: null });
      const there = standing(path);
      const at = there.ok && there.value !== null ? changedAt(there.value) : null;
      if (at !== null && (newest === null || at > newest)) newest = at;
    }
  }
  return succeeded({ files, newest });
}
function entriesOf(folder: string): Result<readonly Dirent[], Unread> {
  try {
    return succeeded(readdirSync(folder, { withFileTypes: true }));
  } catch (error) {
    return failed({ path: folder, code: codeOf(error) });
  }
}

/**
 * Where a path leads, every link followed, also one to what is not there, since a write through it makes the file it names. What is
 * not there is taken as written, behind the deepest folder that is.
 */
export const resolved = (path: string): Result<string, Unread> => endOf(path, walked(path));
const endOf = (path: string, { end }: Walk): Result<string, Unread> => (end.ok ? asOnDisk(end.value) : failed({ path, code: end.error.code }));
/** The same, with each link it goes through, by where the link stands on the disk. */
function followed(path: string): { readonly end: Result<string, Unread>; readonly links: readonly string[] } {
  const walk = walked(path);
  const links = walk.links.map((link) => {
    const above = asOnDisk(dirname(link));
    return above.ok ? join(above.value, basename(link)) : link;
  });
  return { end: endOf(path, walk), links };
}

/**
 * How many links one path may go through, the system's own limit being as low. It is counted over the whole path: links may name each
 * other in a circle, or each the next one twice, and where what they name is not there the system does not say so.
 */
const MOST_LINKS = 40;

interface Walk {
  readonly end: Result<string, Unread>;
  /** The links on the way, by the names they were met under. */
  readonly links: readonly string[];
}
/** Where the names of a path lead, taken one by one. What a link says is taken before the names behind it, so each name is read once. */
function walked(path: string): Walk {
  const links: string[] = [];
  const left = namesOf(path);
  let at = isAbsolute(path) ? "/" : process.cwd();
  for (let name = left.pop(); name !== undefined; name = left.pop()) {
    const next = join(at, name);
    const link = linkAt(next);
    if (!link.ok) return { end: link, links };
    if (link.value === null) {
      at = next;
      continue;
    }
    links.push(next);
    if (links.length > MOST_LINKS) return { end: failed({ path: next, code: "ELOOP" }), links };
    if (isAbsolute(link.value)) at = "/";
    left.push(...namesOf(link.value));
  }
  return { end: succeeded(at), links };
}
/** The names of a path, the first one last. */
const namesOf = (path: string): string[] => path.split("/").toReversed();

/** A path with no link on it, by the names the disk has for what is there. */
function asOnDisk(path: string): Result<string, Unread> {
  try {
    return succeeded(realpathSync.native(path));
  } catch (error) {
    const [code, above] = [codeOf(error), dirname(path)];
    if (code !== "ENOENT" || above === path) return failed({ path, code });
    const place = asOnDisk(above);
    return place.ok ? succeeded(join(place.value, basename(path))) : place;
  }
}

/** What a link says, word for word, or null where no link stands. */
function linkAt(path: string): Result<string | null, Unread> {
  try {
    return succeeded(readlinkSync(path));
  } catch (error) {
    return codeOf(error) === "EINVAL" ? succeeded(null) : absentOr(path, error);
  }
}

/** The same thing on the disk, under whatever name each was found. */
export function isSame(a: Stats, b: Stats): boolean {
  return a.dev === b.dev && a.ino === b.ino;
}

/**
 * Whether `path` is the folder or lies in it: by name, or because a folder above it is the same one under another name. A folder that is
 * not there would hold what lies behind the same names in the same folder. Both are resolved paths.
 */
export function holds(folder: string, path: string): boolean {
  if (isWithin(folder, path)) return true;
  const known = standing(folder);
  if (!known.ok) return false;
  if (known.value === null) return wouldHold(folder, path);
  for (let at = path; at !== dirname(at); at = dirname(at)) {
    const one = standing(at);
    if (one.ok && one.value !== null && isSame(one.value, known.value)) return true;
  }
  return false;
}

function wouldHold(folder: string, path: string): boolean {
  const [one, other] = [deepest(folder), deepest(path)];
  if (one === null || other === null || !isSame(one.facts, other.facts)) return false;
  const folds = ignoresCase(one.at);
  return one.missing.every((name, i) => {
    const same = other.missing[i];
    return same !== undefined && (same === name || (folds && inOneCase(same) === inOneCase(name)));
  });
}

interface Deepest {
  readonly at: string;
  readonly facts: Stats;
  /** The names from there on. */
  readonly missing: readonly string[];
}
/** The deepest folder on the way to a path that is there, or null where that could not be told. */
function deepest(path: string, missing: readonly string[] = []): Deepest | null {
  const one = standing(path);
  if (!one.ok) return null;
  return one.value === null ? deepest(dirname(path), [basename(path), ...missing]) : { at: path, facts: one.value, missing };
}

/** As a disk that ignores case compares names. By way of the capitals, since `ſ` is such a case of `s`. */
const inOneCase = (name: string): string => name.toUpperCase().toLowerCase();

/**
 * Whether the disk takes two cases of a name for one, by the nearest folder whose name has a letter to ask with. Where none has, it is
 * taken to, so that what may be one place is not called two.
 */
function ignoresCase(folder: string): boolean {
  const [above, name] = [dirname(folder), basename(folder)];
  if (above === folder) return true;
  const other = name.replace(/[a-z]/gi, (letter) => (letter === letter.toLowerCase() ? letter.toUpperCase() : letter.toLowerCase()));
  if (other === name) return ignoresCase(above);
  const [one, same] = [standing(folder), standing(join(above, other))];
  return one.ok && same.ok && one.value !== null && same.value !== null && isSame(one.value, same.value);
}

// ---- whose folder is git's

/** The three things by which git knows a folder for its own, whatever each is, or null where one is not there. */
function keptByGit(folder: string): Result<{ readonly head: Stats; readonly objects: Stats; readonly refs: Stats } | null, Unread> {
  const [head, objects, refs] = [standing(join(folder, "HEAD")), standing(join(folder, "objects")), standing(join(folder, "refs"))];
  if (!head.ok) return head;
  if (!objects.ok) return objects;
  if (!refs.ok) return refs;
  return succeeded(head.value === null || objects.value === null || refs.value === null ? null : { head: head.value, objects: objects.value, refs: refs.value });
}

/** Whether a folder is a git folder itself: each of the three is what git makes of it, since what only has their names is no proof. */
export function isGitFolder(folder: string): Result<boolean, Unread> {
  const kept = keptByGit(folder);
  return kept.ok ? succeeded(kept.value !== null && kept.value.head.isFile() && kept.value.objects.isDirectory() && kept.value.refs.isDirectory()) : kept;
}

/** Whether git, standing here, would take this folder for a repository's: by the `.git` in it, which in a worktree is a file, or as one itself, which needs no `.git`. */
export function holdsGit(folder: string): Result<boolean, Unread> {
  const inside = standing(join(folder, ".git"));
  if (!inside.ok) return inside;
  if (inside.value !== null) return succeeded(true);
  const kept = keptByGit(folder);
  return kept.ok ? succeeded(kept.value !== null) : kept;
}

/** The nearest folder that holds git, from this one up to `top` with both asked, or null. The path is a resolved one. */
export function repositoryOver(path: string, top = "/"): Result<string | null, Unread> {
  return nearest(path, top, (folder) => {
    const found = holdsGit(folder);
    return found.ok ? succeeded(found.value ? folder : null) : found;
  });
}

/** What the nearest folder gives that gives anything, or the first that could not be told. */
function nearest<T>(path: string, top: string, asked: (folder: string) => Result<T | null, Unread>): Result<T | null, Unread> {
  for (let folder = path; ; folder = dirname(folder)) {
    const found = asked(folder);
    if (!found.ok || found.value !== null || folder === top || folder === dirname(folder)) return found;
  }
}

/** The code of a `.git` that is there and leads to no git folder. */
const NOT_GIT = "not-git";
/** The file of a worktree's git folder that says where the one all share is. Any other has none, and is its own. */
const SHARED = "commondir";

/** What the lookup of a project's git folder gave, and what it went by. */
export interface GitLookup {
  readonly found: Result<string | null, Unread>;
  /** The folders it asked before that, nearest first, there or not. One of them that became a git folder would be found in its stead. */
  readonly passed: readonly string[];
  /**
   * What says where the one it found is, each of which would lead to another if it were changed: every link on the way, a `.git` that is
   * a file, and the one that names a shared folder, which may not be there.
   */
  readonly leads: readonly string[];
}

/** Looks for the git folder of the project a folder lies in, from there upwards. */
export function lookForGitFolder(folder: string): GitLookup {
  const real = resolved(folder);
  if (!real.ok) return { found: real, passed: [], leads: [] };
  const passed: string[] = [];
  const leads: string[] = [];
  const found = nearest(real.value, "/", (one) => {
    const { found: git, leads: its } = gitFolderBy(one);
    leads.push(...its);
    const named = join(one, ".git");
    const there = standing(named);
    if (there.ok && there.value === null) passed.push(named, ...(git.ok && git.value === null ? [one] : []));
    return git;
  });
  return { found, passed, leads };
}

/**
 * The git folder that all worktrees of the project share in which a folder lies, or null where the project has no git. One that is
 * there and cannot be followed is an error, for whoever took it for none would keep the project's things in another place.
 */
export const gitFolderOver = (folder: string): Result<string | null, Unread> => lookForGitFolder(folder).found;

/** The same, asked at the top of a worktree alone, by a resolved path: null for any folder that is no top. */
export const gitFolderAt = (folder: string): Result<string | null, Unread> => gitFolderBy(folder).found;
/** The same, with what leads to it. */
function gitFolderBy(folder: string): Pick<GitLookup, "found" | "leads"> {
  const leads: string[] = [];
  const found = gitFolderAlong(folder, {
    follow: (path) => {
      const { end, links } = followed(path);
      leads.push(...links);
      return end;
    },
    lineOf: (path) => {
      leads.push(path);
      return lineIn(path);
    },
  });
  return { found, leads };
}
/** The two ways one place leads to another: by the links of its path, and by what a file of git's says. */
interface Leading {
  readonly follow: (path: string) => Result<string, Unread>;
  readonly lineOf: (path: string) => Result<string | null, Unread>;
}
function gitFolderAlong(folder: string, by: Leading): Result<string | null, Unread> {
  const named = standing(join(folder, ".git"));
  if (!named.ok) return named;
  if (named.value === null) {
    const itself = isGitFolder(folder);
    return itself.ok ? succeeded(itself.value ? folder : null) : itself;
  }
  const own = ownGitFolder(folder, by);
  if (!own.ok) return own;
  const stands = by.follow(own.value);
  if (!stands.ok) return stands;
  const common = by.lineOf(join(stands.value, SHARED));
  if (!common.ok) return common;
  const shared = by.follow(from(stands.value, common.value ?? "."));
  if (!shared.ok) return shared;
  const git = isGitFolder(shared.value);
  if (!git.ok) return git;
  return git.value ? shared : failed({ path: shared.value, code: NOT_GIT });
}

/** What `.git` is or leads to: a folder, or a file with the folder's place in it, from the folder the file stands in. */
function ownGitFolder(folder: string, by: Leading): Result<string, Unread> {
  const named = join(folder, ".git");
  const real = by.follow(named);
  if (!real.ok) return real;
  const there = standing(real.value);
  if (!there.ok) return there;
  if (there.value === null) return failed({ path: named, code: NOT_GIT });
  if (there.value.isDirectory()) return real;
  const line = by.lineOf(real.value);
  if (!line.ok) return line;
  const place = /^gitdir: (.+)$/s.exec(line.value ?? "")?.[1];
  return place === undefined ? failed({ path: real.value, code: NOT_GIT }) : succeeded(from(folder, place));
}

/** A place as a file of git's names it from a folder. A `..` in it stays, for git goes up from where a link leads. */
const from = (folder: string, place: string): string => (isAbsolute(place) ? place : `${folder}/${place}`);

/** The one line of a small file of git's, or null where there is none. What is no file is not opened, since a pipe would be waited for. */
function lineIn(path: string): Result<string | null, Unread> {
  const there = standing(path);
  if (!there.ok || there.value === null) return there.ok ? succeeded(null) : there;
  if (!there.value.isFile()) return failed({ path, code: NOT_GIT });
  try {
    return succeeded(readFileSync(path, "utf8").replace(/[\r\n]+$/, ""));
  } catch (error) {
    return failed({ path, code: codeOf(error) });
  }
}

/**
 * A resolved path as it is named from a folder it lies in, or null where it does not lie there. The disk may take two cases of a name for
 * one, and what is not there yet still has the name it was given: each name below the folder that is one of `names` for the disk is given as that one.
 */
export function namedFrom(folder: string, path: string, names: readonly string[] = []): string | null {
  if (!holds(folder, path)) return null;
  const above = dirname(path);
  const from = above === path ? null : namedFrom(folder, above, names);
  return from === null ? folder : join(from, names.find((name) => holds(join(above, name), path)) ?? basename(path));
}
