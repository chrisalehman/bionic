// Files and folders: reading, writing, and the one removal of the program. None of them holds the program up while the disk works.
// What is made here only its owner may read, whatever the account's default is, and a file that is replaced keeps its mode.
import { randomUUID } from "node:crypto";
import { constants } from "node:fs";
import { access, chmod, mkdir, readdir, readFile, realpath, rename, rm, stat, unlink, writeFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import type { OwnedPath } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { locate, type NotOwned } from "./owned.ts";
import { codeOf, isSame, standing, type Unread, whereThere } from "./paths.ts";

// ---- reading

/** A file's bytes, or null where there is none. */
export const readBytes = (path: string): Promise<Result<Uint8Array | null, Unread>> => whereThere(path, (at) => readFile(at));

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

// ---- writing

const FILE = 0o600;
const FOLDER = 0o700;

/** A file that was not written. The one that was there stands as it stood. */
export interface Unwritten {
  readonly path: string;
  readonly code: string;
}

/**
 * Puts a file in place whole: a reader meets the old one or the new one. A link at the path stays, and the file it points at is
 * replaced. A file its owner may not write is refused, though the system would allow it: that is a person's way to keep programs out.
 */
export async function replaceFile(path: string, content: string | Uint8Array): Promise<Result<"written", Unwritten>> {
  let fresh: string | null = null;
  try {
    const there = standing(path);
    if (!there.ok) return there;
    const target = there.value === null ? path : await realpath(path);
    const before = there.value === null ? null : await stat(target);
    if (before?.isFile() === false) return failed({ path, code: "not-a-file" });
    if (before !== null) await access(target, constants.W_OK);

    fresh = `${target}.${randomUUID()}`;
    await writeFile(fresh, content, { flag: "wx", mode: FILE });
    await chmod(fresh, before === null ? FILE : before.mode & 0o7777);
    await rename(fresh, target);
    return succeeded("written");
  } catch (error) {
    if (fresh !== null) await whereThere(fresh, unlink);
    return failed({ path, code: codeOf(error) });
  }
}

/** Makes a folder bionic owns, with the folders above it that are not there, and gives its path. One that is there keeps its mode. */
export async function makeFolder(at: OwnedPath): Promise<Result<string, NotOwned | Unwritten>> {
  const place = locate(at);
  if (!place.ok) return place;
  const { path } = place.value;
  try {
    await mkdir(path, { recursive: true, mode: FOLDER });
    return succeeded(path);
  } catch (error) {
    return failed({ path, code: codeOf(error) });
  }
}

// ---- the removal

export interface NotRemoved {
  readonly path: string;
  readonly why:
    /** What is there is, or holds, a git folder bionic did not make, or a worktree of one. */
    | "git-folder"
    /** It is not what it was at the first look. */
    | "changed"
    /** The system stopped: some of it may be gone. */
    | "unread" | "failed";
  readonly code?: string;
}

/**
 * Removes what stands at a place bionic owns, with all it holds: a file, a folder, or the whole owned folder where no name is given.
 * Everything is refused before the disk is touched. The place is looked at a second time as the last thing before the removal, with
 * no wait between the two, which makes the moment for a change small and not none: the system has no removal that checks.
 */
export async function removeOwned(at: OwnedPath, remove: (path: string) => Promise<void> = removeWhole): Promise<Result<"removed" | "was-absent", NotOwned | NotRemoved>> {
  const first = locate(at);
  if (!first.ok) return first;
  const { path, facts } = first.value;
  if (facts === null) return succeeded("was-absent");
  // A run of the sandbox holds the repositories its own tests made.
  const git = at.owner.kind === "sandbox-run" ? succeeded(null) : await gitFolderOf(at.owner.path, path, facts.isDirectory());
  if (!git.ok) return failed({ why: "unread", ...git.error });
  if (git.value !== null) return failed({ path: git.value, why: "git-folder" });

  const last = locate(at);
  if (!last.ok) return last;
  if (last.value.facts === null || !isSame(facts, last.value.facts)) return failed({ path, why: "changed" });
  try {
    await remove(path);
    return succeeded("removed");
  } catch (error) {
    return failed({ path, why: "failed", code: codeOf(error) });
  }
}
/** The one place where a folder goes with all it holds. */
function removeWhole(path: string): Promise<void> {
  return rm(path, { recursive: true });
}

/** The first git folder on the way from an owned folder to a path in it, or in what stands there. */
async function gitFolderOf(owner: string, path: string, isFolder: boolean): Promise<Result<string | null, Unread>> {
  for (let on = path; on !== owner; ) {
    on = dirname(on);
    const found = await gitFolderIn(on, false);
    if (!found.ok || found.value !== null) return found;
  }
  return isFolder ? gitFolderIn(path, true) : succeeded(null);
}
async function gitFolderIn(folder: string, deep: boolean): Promise<Result<string | null, Unread>> {
  const listed = await whereThere(folder, (at) => readdir(at, { withFileTypes: true }));
  if (!listed.ok) return listed;
  const inside = listed.value ?? [];
  const names = new Set(inside.map(({ name }) => name.toLowerCase()));
  // In a worktree `.git` is a file; a repository with no files of its own is known by what git keeps in it.
  if (names.has(".git")) return succeeded(join(folder, ".git"));
  if (["head", "objects", "refs"].every((name) => names.has(name))) return succeeded(folder);
  for (const one of deep ? inside.filter((each) => each.isDirectory()) : []) {
    const found = await gitFolderIn(join(folder, one.name), true);
    if (!found.ok || found.value !== null) return found;
  }
  return succeeded(null);
}
