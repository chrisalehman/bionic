// What stands at a path, as the file system says and not by the path's text. "Nothing is there" is a value, and "it could not
// be told" is an error, so no caller takes the second for the first.
import { lstatSync, readFileSync, realpathSync, type Stats } from "node:fs";
import { basename, dirname, join, resolve } from "node:path";
import { failed, type Result, succeeded } from "../core/result.ts";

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

function absentOr(path: string, error: unknown): Result<null, Unread> {
  const code = codeOf(error);
  return code === "ENOENT" ? succeeded(null) : failed({ path, code });
}

/** Where a path leads, every link followed. What is not there is taken as written, behind the deepest folder that is. */
export function resolved(path: string): Result<string, Unread> {
  try {
    return succeeded(realpathSync.native(path));
  } catch (error) {
    const [code, above] = [codeOf(error), dirname(path)];
    if (code !== "ENOENT" || above === path) return failed({ path, code });
    const place = resolved(above);
    return place.ok ? succeeded(join(place.value, basename(path))) : place;
  }
}

/** The same thing on the disk, under whatever name each was found. */
export function isSame(a: Stats, b: Stats): boolean {
  return a.dev === b.dev && a.ino === b.ino;
}

/** Whether `path` is the folder or lies in it: by name, or because a folder above it is the same one under another name. Both are resolved paths. */
export function holds(folder: string, path: string): boolean {
  if (path === folder || path.startsWith(folder.endsWith("/") ? folder : `${folder}/`)) return true;
  const known = standing(folder);
  if (!known.ok || known.value === null) return false;
  for (let at = path; at !== dirname(at); at = dirname(at)) {
    const one = standing(at);
    if (one.ok && one.value !== null && isSame(one.value, known.value)) return true;
  }
  return false;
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

/**
 * The git folder that all worktrees of the project share in which a folder lies, or null where the project has no git. One that is
 * there and cannot be followed is an error, for whoever took it for none would keep the project's things in another place.
 */
export function gitFolderOver(folder: string): Result<string | null, Unread> {
  const real = resolved(folder);
  return real.ok ? nearest(real.value, "/", gitFolderAt) : real;
}

/** The same, asked at the top of a worktree alone, by a resolved path: null for any folder that is no top. */
export function gitFolderAt(folder: string): Result<string | null, Unread> {
  const named = standing(join(folder, ".git"));
  if (!named.ok) return named;
  if (named.value === null) {
    const itself = isGitFolder(folder);
    return itself.ok ? succeeded(itself.value ? folder : null) : itself;
  }
  const own = ownGitFolder(folder);
  if (!own.ok) return own;
  // A worktree's git folder says where the shared one is. Any other has no such file and is its own.
  const common = lineIn(join(own.value, "commondir"));
  if (!common.ok) return common;
  const shared = resolved(resolve(own.value, common.value ?? "."));
  if (!shared.ok) return shared;
  const git = isGitFolder(shared.value);
  if (!git.ok) return git;
  return git.value ? shared : failed({ path: shared.value, code: NOT_GIT });
}

/** What `.git` is or leads to: a folder, or a file with the folder's place in it, from the folder the file stands in. */
function ownGitFolder(folder: string): Result<string, Unread> {
  const real = resolved(join(folder, ".git"));
  if (!real.ok) return real;
  const there = standing(real.value);
  if (!there.ok) return there;
  if (there.value?.isDirectory() === true) return real;
  const line = lineIn(real.value);
  if (!line.ok) return line;
  const place = /^gitdir: (.+)$/s.exec(line.value ?? "")?.[1];
  return place === undefined ? failed({ path: real.value, code: NOT_GIT }) : succeeded(resolve(folder, place));
}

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
