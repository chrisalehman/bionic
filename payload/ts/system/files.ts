// Files and folders: reading, writing, and the one removal of the program. None of them holds the program up while the disk works.
// What is made here only its owner may read, whatever the account's default is, and a file that is replaced keeps its mode.
import { randomUUID } from "node:crypto";
import { constants, type Stats } from "node:fs";
import { access, chmod, mkdir, readdir, readFile, realpath, rename, rm, stat, unlink, writeFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import type { OwnedPath, OwningFolder } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { liesInProtectedStore, locate, type NotOwned } from "./owned.ts";
import { codeOf, holds, holdsGit, isSame, namedFrom, repositoryOver, resolved, standing, type Unread, whereThere } from "./paths.ts";

// ---- reading

/** A file's bytes, or null where there is none. */
export const readBytes = (path: string): Promise<Result<Uint8Array | null, Unread>> => whereThere(path, (at) => readFile(at));

/** A text as a file would hold it, for what reads a kept file's bytes and is asked about a file that is still to be written. */
export const bytesOf = (text: string): Uint8Array => new TextEncoder().encode(text);

/** What bytes say. A letter that cannot be read stands for itself, so that one of them hides nothing of the rest. */
export const textIn = (bytes: Uint8Array): string => new TextDecoder("utf-8", { ignoreBOM: true }).decode(bytes);

/** A file's text, or null where there is none. Bytes that are no text are an error, since a letter in their place would hide the damage. */
export async function readText(path: string): Promise<Result<string | null, Unread>> {
  const bytes = await readBytes(path);
  if (!bytes.ok) return bytes;
  if (bytes.value === null) return succeeded(null);
  try {
    return succeeded(new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(bytes.value));
  } catch {
    return failed({ path, code: "not-text" });
  }
}

/**
 * What the file says that a path leads to, and null where no file is. A letter that cannot be read stands for itself, so that one of them
 * hides nothing of the rest: this is for a text that is judged, and never for one that is written back.
 */
export async function readAnyText(path: string): Promise<Result<string | null, Unread>> {
  const real = resolved(path);
  if (!real.ok) return real;
  const there = standing(real.value);
  if (!there.ok) return there;
  if (there.value?.isFile() !== true) return succeeded(null);
  const bytes = await readBytes(real.value);
  return !bytes.ok ? bytes : succeeded(bytes.value === null ? null : textIn(bytes.value));
}

// ---- writing

/** The mode of a file its owner alone may read. */
export const OWNERS_FILE = 0o600;
const FOLDER = 0o700;

/** A file that was not written. The one that was there stands as it stood. */
export interface Unwritten {
  readonly path: string;
  readonly code: string;
}

/**
 * Writes a new file whole beside a path, under a name nothing has, and hands it over to be put in place there. So nobody meets a
 * file half written. Nothing of it stays under that name, unless the process is ended meanwhile.
 */
export async function throughFreshFile(path: string, content: string | Uint8Array, mode: number, putInPlace: (fresh: string) => Promise<void>): Promise<void> {
  const fresh = `${path}.${randomUUID()}`;
  try {
    await writeFile(fresh, content, { flag: "wx", mode: OWNERS_FILE });
    await chmod(fresh, mode);
    await putInPlace(fresh);
  } finally {
    await whereThere(fresh, unlink);
  }
}

/**
 * Puts a file in place whole: a reader meets the old one or the new one. A link at the path stays, and the file it points at is
 * replaced. A file its owner may not write is refused, though the system would allow it: that is a person's way to keep programs out.
 */
export async function replaceFile(path: string, content: string | Uint8Array): Promise<Result<"written", Unwritten>> {
  try {
    const there = standing(path);
    if (!there.ok) return there;
    const target = there.value === null ? path : await realpath(path);
    const before = there.value === null ? null : await stat(target);
    if (before?.isFile() === false) return failed({ path, code: "not-a-file" });
    if (before !== null) await access(target, constants.W_OK);
    await throughFreshFile(target, content, before === null ? OWNERS_FILE : before.mode & 0o7777, (fresh) => rename(fresh, target));
    return succeeded("written");
  } catch (error) {
    return failed({ path, code: codeOf(error) });
  }
}

/** Whether a folder takes a file. One is written there and taken away again, since what the modes say is not all that may keep it out. */
export async function takesAFile(folder: string): Promise<boolean> {
  try {
    await throughFreshFile(join(folder, ".bionic-write-check"), "1", OWNERS_FILE, async () => {});
    return true;
  } catch {
    return false;
  }
}

/** Makes a folder bionic owns, with the folders above it that are not there, and gives its path. One that is there keeps its mode. */
export const makeFolder = (at: OwnedPath): Promise<Result<string, NotOwned | Unwritten>> => folderMade(at, (path) => path);
/** Makes the folder this one is to stand in, and not this one yet. */
export const makeFolderAbove = (at: OwnedPath): Promise<Result<string, NotOwned | Unwritten>> => folderMade(at, dirname);
async function folderMade(at: OwnedPath, which: (path: string) => string): Promise<Result<string, NotOwned | Unwritten>> {
  const place = locate(at);
  if (!place.ok) return place;
  return madeFolder(which(place.value.path));
}
async function madeFolder(path: string): Promise<Result<string, Unwritten>> {
  try {
    await mkdir(path, { recursive: true, mode: FOLDER });
    return succeeded(path);
  } catch (error) {
    return failed({ path, code: codeOf(error) });
  }
}

/**
 * Makes a folder for documents of the project, with the folders above it that are not there, and gives the path it leads to. Documents are
 * the person's: no folder of them is bionic's, so nothing bionic removes can reach them, and a folder of them may be a link to another one
 * of the project. None is made outside the project, in git's own folder, or where a protected store may stand.
 */
export async function makeDocumentFolder(path: string, project: string): Promise<Result<string, Unwritten>> {
  const [top, at] = [resolved(project), resolved(path)];
  if (!top.ok) return top;
  if (!at.ok) return at;
  const named = namedFrom(top.value, at.value, [".git"]);
  if (named === null) return failed({ path, code: "not-in-the-project" });
  if (named.slice(top.value.length).split("/").includes(".git") || liesInProtectedStore(at.value)) return failed({ path, code: "protected-place" });
  return madeFolder(at.value);
}

/** Makes the folders above a file of the principal's that are not there, and gives the path they lead to. None is made outside the home that file lies in. */
export async function makeFoldersAbove(path: string, home: string): Promise<Result<string, Unwritten>> {
  const [top, at] = [resolved(home), resolved(dirname(path))];
  if (!top.ok) return top;
  if (!at.ok) return at;
  return holds(top.value, at.value) ? madeFolder(at.value) : failed({ path, code: "not-in-the-home" });
}

// ---- the removal

export interface NotRemoved {
  readonly path: string;
  readonly why:
    /** The path, which is on the way or in what is to go, holds a git folder bionic did not make, or is a worktree. */
    | "git-folder"
    /** It is not what it was at the first look. */
    | "changed"
    /** The system stopped: some of it may be gone. */
    | "unread" | "failed"
    /** It is not removed, or not whole, and stands at this path now: its own could not be given back to it. */
    | "not-put-back";
  readonly code?: string;
}

/**
 * Removes what stands at a place bionic owns, with all it holds: a file, a folder, or the whole owned folder where no name is given.
 * What can be refused at once is refused before the disk is touched. Then the place is moved to a fresh name beside its own, and
 * looked at again there: whoever works by its own name reaches it no longer, so nothing that is made meanwhile, a repository above
 * all, goes with it. Where that look refuses, it is put back. Left open is only who stands in the folder itself, or holds it open.
 */
export async function removeOwned(at: OwnedPath, remove: (path: string) => Promise<void> = removeWhole): Promise<Result<"removed" | "was-absent", NotOwned | NotRemoved>> {
  const first = locate(at);
  if (!first.ok) return first;
  const { path, facts } = first.value;
  if (facts === null) return succeeded("was-absent");
  const clear = await holdsNoGit(at.owner, path, path, facts);
  if (!clear.ok) return clear;

  const last = locate(at);
  if (!last.ok) return last;
  if (last.value.facts === null || !isSame(facts, last.value.facts)) return failed({ path, why: "changed" });
  const aside = `${path}.${randomUUID()}`;
  try {
    await rename(path, aside);
  } catch (error) {
    return failed({ path, why: "failed", code: codeOf(error) });
  }
  const gone = await removeAside(at.owner, path, aside, facts, remove);
  return gone.ok ? gone : putBack(aside, path, gone.error);
}

/** Removes what was moved aside, where it is what was looked at and holds no git. Its faults are told by the name it had. */
async function removeAside(owner: OwningFolder, path: string, aside: string, facts: Stats, remove: (path: string) => Promise<void>): Promise<Result<"removed", NotRemoved>> {
  const moved = standing(aside);
  if (!moved.ok) return failed({ path, why: "unread", code: moved.error.code });
  if (moved.value === null || !isSame(facts, moved.value)) return failed({ path, why: "changed" });
  const clear = await holdsNoGit(owner, path, aside, facts);
  if (!clear.ok) return clear;
  try {
    await remove(aside);
    return succeeded("removed");
  } catch (error) {
    return failed({ path, why: "failed", code: codeOf(error) });
  }
}

/** Gives a place its name back, and the refusal on. Where something has taken the name since, nothing is put over it. */
async function putBack(aside: string, path: string, refusal: NotRemoved): Promise<Result<never, NotRemoved>> {
  const there = standing(path);
  let code = there.ok ? "EEXIST" : there.error.code;
  if (there.ok && there.value === null) {
    try {
      await rename(aside, path);
      return failed(refusal);
    } catch (error) {
      code = codeOf(error);
    }
  }
  return failed({ path: aside, why: "not-put-back", code });
}
/** The one place where a folder goes with all it holds. */
function removeWhole(path: string): Promise<void> {
  return rm(path, { recursive: true });
}

/** Whether no folder holds git, on the way from an owned folder to a path in it or in what is to go, which stands at `now`. */
async function holdsNoGit(owner: OwningFolder, path: string, now: string, facts: Stats): Promise<Result<null, NotRemoved>> {
  // A run of the sandbox holds the repositories its own tests made.
  if (owner.kind === "sandbox-run") return succeeded(null);
  const over = path === owner.path ? succeeded(null) : repositoryOver(dirname(path), owner.path);
  const found = !over.ok || over.value !== null || !facts.isDirectory() ? over : await repositoryIn(now);
  const named = (place: string): string => (place.startsWith(now) ? `${path}${place.slice(now.length)}` : place);
  if (!found.ok) return failed({ path: named(found.error.path), why: "unread", code: found.error.code });
  return found.value === null ? succeeded(null) : failed({ path: named(found.value), why: "git-folder" });
}
async function repositoryIn(folder: string): Promise<Result<string | null, Unread>> {
  const here = holdsGit(folder);
  if (!here.ok) return here;
  if (here.value) return succeeded(folder);
  const listed = await whereThere(folder, (at) => readdir(at, { withFileTypes: true }));
  if (!listed.ok) return listed;
  for (const one of (listed.value ?? []).filter((each) => each.isDirectory())) {
    const found = await repositoryIn(join(folder, one.name));
    if (!found.ok || found.value !== null) return found;
  }
  return succeeded(null);
}
