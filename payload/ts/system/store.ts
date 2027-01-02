// The store on the disk: its three places, and the two ways of changing what several processes share. An entry is added at the end of
// a record, and a name that is not there yet is claimed. Neither reads before it writes, so none of them waits for another and there
// is no lock. What stands in a file is the formats' to say: text comes in as they wrote it, and bytes go out for them to read.
import { constants } from "node:fs";
import { link, open, readdir } from "node:fs/promises";
import { basename, dirname, join } from "node:path";
import { type Id, type OwnedPath, type OwningFolder, parseId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { digestOf } from "../core/text/digest.ts";
import { byBytes } from "../core/text/order.ts";
import { makeFolder, makeFolderAbove, OWNERS_FILE, readAnyText, readBytes, replaceFile, throughFreshFile, type Unwritten } from "./files.ts";
import { homeStore, locate, type NotOwned, protectedStore, protectedStoreInHome, type Spot, stateFolder } from "./owned.ts";
import { codeOf, lookForGitFolder, resolved, type Unread, whereThere } from "./paths.ts";

// ---- the three places

/** What says where a project's store lies. */
export interface Project {
  /** The project's own folder, and not that of a worktree made for a task. */
  readonly folder: string;
  /** The git folder all its worktrees share, null where there is none, or why that could not be told. */
  readonly gitFolder: Result<string | null, Unread>;
  /** Claude Code's own folder. */
  readonly claudeHome: string;
}
export interface Store {
  readonly protected: OwningFolder<"protected-store">;
  readonly state: OwningFolder<"state-folder">;
  readonly home: OwningFolder<"home-store">;
}

/** What a project is known by outside its own folder: its name for a person who looks, and a part of its path's digest, since two may have one name. */
export function projectKey(folder: string): Result<Id<"project">, Unread> {
  const path = resolved(folder);
  if (!path.ok) return path;
  const key = parseId("project", `${basename(path.value).replace(/[^A-Za-z0-9_-]/g, "-").slice(0, 100)}-${digestOf(path.value).slice(0, 8)}`);
  if (!key.ok) throw new Error("a project's key is no id");
  return key;
}

/** A place a store may stand in, or what stands against it there. */
type PlaceOfStore = Result<OwningFolder<"protected-store">, NotOwned | Unread>;
export interface ProtectedPlaces {
  readonly inGit: PlaceOfStore;
  readonly inHome: PlaceOfStore;
  /** Where the store would be taken to stand if a git folder came to one of the places that are asked for it first. */
  readonly planted: readonly PlaceOfStore[];
  /** The files that say where the git folder is, so that another one is the project's once they say so. */
  readonly leads: readonly string[];
}
/**
 * The two places a project's protected store may stand in, and what could move it to another. All are protected at all times, since a
 * place that is not used would be taken for the store once something stood in it. Where there is no git folder, git's is the one in
 * the folder git would make.
 */
export function protectedPlacesOf({ folder, gitFolder, claudeHome }: Project): ProtectedPlaces {
  const key = projectKey(folder);
  const { passed, leads } = lookForGitFolder(folder);
  return {
    inGit: gitFolder.ok ? protectedStore(gitFolder.value ?? join(folder, ".git")) : gitFolder,
    inHome: key.ok ? protectedStoreInHome(claudeHome, key.value) : key,
    planted: passed.map(protectedStore), leads,
  };
}

const isThere = (owner: OwningFolder): Result<boolean, NotOwned> => {
  const spot = locate({ owner, names: [] });
  return spot.ok ? succeeded(spot.value.facts !== null) : spot;
};

/**
 * Where what the rules trust of a project is kept. Nothing else says it, so what is written there and what is protected are one
 * place. It need not be there yet. Where it could not be told whether the project has a git folder there is no answer, or its runs
 * would be looked for in the wrong place and not be found. A project that gets its git folder later keeps the store it has, or a
 * run begun before would be lost.
 */
export function protectedStoreOf(project: Project): Result<OwningFolder<"protected-store">, NotOwned | Unread> {
  const { gitFolder } = project;
  if (!gitFolder.ok) return gitFolder;
  const { inGit, inHome } = protectedPlacesOf(project);
  if (gitFolder.value === null) return inHome;
  if (!inGit.ok) return inGit;
  const isInGit = isThere(inGit.value);
  if (!isInGit.ok) return isInGit;
  if (isInGit.value) return inGit;
  if (!inHome.ok) return inHome;
  const isInHome = isThere(inHome.value);
  if (!isInHome.ok) return isInHome;
  return isInHome.value ? inHome : inGit;
}

const IGNORE = ".gitignore";
/** What tells git to pass over the whole folder it stands in, and itself. */
const PASS_OVER = "*\n";

/**
 * Makes the three places where they are not there, each its owner's alone. Where the project had no folder of bionic's before, git is
 * told to pass over the new one, before anything else comes to stand in it: a start that was cut off is known by a folder that holds
 * nothing but that file, whole or half written. Any other that was there is the person's: who took the file away keeps the documents in git.
 */
export async function makeStore(project: Project): Promise<Result<Store, NotOwned | Unread | Unwritten>> {
  const trusted = protectedStoreOf(project);
  if (!trusted.ok) return trusted;
  const state = stateFolder(project.folder);
  if (!state.ok) return state;
  const home = homeStore(project.claudeHome);
  if (!home.ok) return home;
  const bionics = dirname(state.value.path);
  const before = await whereThere(bionics, (path) => readdir(path));
  // One that cannot be read holds what nobody here knows. Whether it takes a folder is told as that is made.
  if (before.ok && (before.value ?? []).every((name) => name.startsWith(IGNORE))) {
    const above = await makeFolderAbove({ owner: state.value, names: [] });
    if (!above.ok) return above;
    const hidden = await claim(join(bionics, IGNORE), PASS_OVER);
    if (!hidden.ok) return hidden;
  }
  for (const owner of [trusted.value, state.value, home.value]) {
    const made = await makeFolder({ owner, names: [] });
    if (!made.ok) return made;
  }
  return succeeded({ protected: trusted.value, state: state.value, home: home.value });
}

// ---- changing it

/** In bytes. */
const LONGEST_ENTRY = 1024 * 1024;

/** A link is never followed here, not even one that came after the place was looked at. */
const AT_THE_END = constants.O_WRONLY | constants.O_APPEND | constants.O_CREAT | constants.O_NOFOLLOW;

/**
 * Adds one entry, a whole line as its format wrote it, at the end of a record. It is one write, and the system lets one at a time
 * write at a file's end, so entries never mix. The line feed before it ends what a writer that was stopped may have left, which
 * would otherwise take this entry with it. Where only a part was written, as on a full disk, that is said and nothing is added to
 * it: what is there stands as a damaged line, unless only its last line feed was missing, which the next entry brings.
 */
export async function putEntry(at: OwnedPath, line: string): Promise<Result<"added", NotOwned | Unwritten>> {
  if (line.indexOf("\n") !== line.length - 1 || line.length < 2) throw new Error("an entry is one whole line");
  const place = await placeFor(at);
  if (!place.ok) return place;
  const { path, facts } = place.value;
  if (facts?.isFile() === false) return failed({ path, code: "not-a-file" });
  const bytes = Buffer.from(`\n${line}`);
  return bytes.length - 2 > LONGEST_ENTRY ? failed({ path, code: "too-long" }) : append(path, bytes);
}
/** One write at a file's end. */
async function append(path: string, bytes: Uint8Array): Promise<Result<"added", Unwritten>> {
  try {
    const record = await open(path, AT_THE_END, OWNERS_FILE);
    try {
      const { bytesWritten } = await record.write(bytes);
      return bytesWritten === bytes.length ? succeeded("added") : failed({ path, code: "cut-short" });
    } finally {
      await record.close();
    }
  } catch (error) {
    return failed({ path, code: codeOf(error) });
  }
}

/**
 * Puts a file under a name that is not there yet. Of all who try for it at once the system gives it to one, and with the name stands
 * the whole file, so it says from its first moment whose it is. It is never given back: whoever finds it taken was not the first,
 * also where the one who was has died.
 */
export async function putClaim(at: OwnedPath, content: string | Uint8Array): Promise<Result<"claimed" | "taken", NotOwned | Unwritten>> {
  const place = await placeFor(at);
  return place.ok ? claim(place.value.path, content) : place;
}
async function claim(path: string, content: string | Uint8Array): Promise<Result<"claimed" | "taken", Unwritten>> {
  try {
    await throughFreshFile(path, content, OWNERS_FILE, (fresh) => link(fresh, path));
    return succeeded("claimed");
  } catch (error) {
    const code = codeOf(error);
    return code === "EEXIST" ? succeeded("taken") : failed({ path, code });
  }
}

/**
 * Tells git to pass over the folder the worktrees stand in, by its path from the top of the project. It is one line more in the list the
 * repository keeps for itself, which is the person's: nothing that stands there is changed, and where the line is there already nothing
 * is added.
 */
export async function passOverWorktrees(gitFolder: string, folder: string): Promise<Result<"added" | "there", Unread | Unwritten>> {
  const path = join(gitFolder, "info/exclude");
  const list = await readAnyText(path);
  if (!list.ok) return list;
  // git reads some signs in a line as a pattern, and a path is none.
  const line = `/${folder.replace(/[\\[\]*? ]/g, "\\$&")}/`;
  return list.value?.split(/\r?\n/).includes(line) === true ? succeeded("there") : append(path, Buffer.from(`\n${line}\n`));
}

/** Puts a file in place whole, over the one that is there. Only for a file with one kind of writer: of two who read it and then replace it, one would undo the other. */
export async function putWhole(at: OwnedPath, content: string): Promise<Result<"written", NotOwned | Unwritten>> {
  const place = await placeFor(at);
  return place.ok ? replaceFile(place.value.path, content) : place;
}

/** Where a file is to be written, in a folder that is there by now. */
async function placeFor(at: OwnedPath): Promise<Result<Spot, NotOwned | Unwritten>> {
  const folder = await makeFolder({ owner: at.owner, names: at.names.slice(0, -1) });
  return folder.ok ? locate(at) : folder;
}

// ---- reading it

/** The bytes of a kept file, or null where there is none. What they hold, and which lines of a record are damaged, is for its format to say. */
export async function readKept(at: OwnedPath): Promise<Result<Uint8Array | null, NotOwned | Unread>> {
  const spot = locate(at);
  if (!spot.ok) return spot;
  const { path, facts } = spot.value;
  // One that stands for a program at its other end would be waited for.
  return facts?.isFile() === false ? failed({ path, code: "not-a-file" }) : readBytes(path);
}

/** The names in a folder, in the order of their bytes, and none where there is no such folder. A link among them is one name more, and what it leads to is not looked at. */
export async function namesKept(at: OwnedPath): Promise<Result<readonly string[], NotOwned | Unread>> {
  const spot = locate(at);
  if (!spot.ok) return spot;
  const { path, facts } = spot.value;
  if (facts?.isDirectory() === false) return failed({ path, code: "not-a-folder" });
  const names = await whereThere(path, (folder) => readdir(folder));
  return names.ok ? succeeded((names.value ?? []).toSorted(byBytes)) : names;
}
