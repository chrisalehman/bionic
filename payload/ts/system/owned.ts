// The folders bionic owns. Each kind has one function, which takes the folder it stands under, proves that one, and adds fixed
// names of bionic's own. The proof is that path and never what the owned folder holds. What is made here is proved again at each
// use, from its kind and its path alone, so a value with a changed path is worth nothing.
import { randomUUID } from "node:crypto";
import { realpathSync, type Stats } from "node:fs";
import { userInfo } from "node:os";
import { basename, dirname, isAbsolute, join, resolve } from "node:path";
import { fixedName, type FixedName, type Id, type OwnedPath, type OwningFolder, parseId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { readEnvironment } from "./environment.ts";
import { codeOf, holds, isGitFolder, resolved, standing } from "./paths.ts";

export type OwningKind = "protected-store" | "state-folder" | "home-store" | "worktrees" | "agent-scratch" | "sandbox-run";

export interface NotOwned {
  readonly kind: string;
  /** Where it was found. */
  readonly path: string;
  readonly why:
    | "not-a-whole-path" | "absent"
    /** The folder it stands under is not the one this kind stands under, or the names below it are not this kind's. */
    | "no-proof"
    | "is-home-or-holds-it" | "directly-in-home"
    | "link" | "not-a-folder"
    /** A name that is more than one name, or none. */
    | "name"
    | "unread";
  /** Where the system would not say: its own name for the reason. */
  readonly code?: string;
}

// ---- the kinds

const STORE = fixedName("bionic-3");
const PROJECTS = fixedName("projects");
const BIONIC = fixedName(".bionic");
const STATE = fixedName("state");
const WORKTREES = fixedName(".worktrees");

/** Where a kind stands: the folder it is under, by what proves that one, and the names from there. Null is an id. */
interface Place {
  readonly under: (folder: string) => boolean;
  readonly names: readonly (FixedName | null)[];
}
const PLACES: Readonly<Record<OwningKind, readonly Place[]>> = {
  "protected-store": [{ under: isGits, names: [STORE] }, { under: isClaudeHome, names: [STORE, PROJECTS, null] }],
  "state-folder": [{ under: isAnyFolder, names: [BIONIC, STATE] }],
  "home-store": [{ under: isClaudeHome, names: [STORE] }],
  worktrees: [{ under: isAnyFolder, names: [WORKTREES] }],
  "agent-scratch": [{ under: isScratchOfAccount, names: [null] }],
  "sandbox-run": [{ under: isSandboxRun, names: [null] }],
};

/** What the rules trust of a project, in the git folder all its worktrees share. */
export const protectedStore = (gitFolder: string): Result<OwningFolder<"protected-store">, NotOwned> => under("protected-store", gitFolder, STORE);
/** The same for a project with no git folder. */
export const protectedStoreInHome = (claudeHome: string, project: Id<"project">): Result<OwningFolder<"protected-store">, NotOwned> => under("protected-store", claudeHome, STORE, PROJECTS, project);
export const stateFolder = (project: string): Result<OwningFolder<"state-folder">, NotOwned> => under("state-folder", project, BIONIC, STATE);
/** What belongs to the machine, in Claude Code's own folder. */
export const homeStore = (claudeHome: string): Result<OwningFolder<"home-store">, NotOwned> => under("home-store", claudeHome, STORE);
/** The folder the tasks' worktrees stand in. Git removes a worktree and the removal refuses one, by the git file in it. */
export const worktreesFolder = (project: string): Result<OwningFolder<"worktrees">, NotOwned> => under("worktrees", project, WORKTREES);

/** The folder in the system's temp folder for what the agents of this account write and nobody keeps. The account's number keeps two accounts apart where all share one temp folder. */
const scratchOfAccount = (): string => `bionic-3-scratch-${userInfo().uid}`;
/** The part of it for the agents of one session. */
export function scratchFolder(session: string): Result<OwningFolder<"agent-scratch">, NotOwned> {
  const [kind, { temp }] = ["agent-scratch" as const, readEnvironment()];
  if (!temp.ok) return failed({ kind, path: temp.error.name, why: temp.error.why });
  return parseId("session", session).ok ? under(kind, temp.value, scratchOfAccount(), session) : failed({ kind, path: temp.value, why: "name" });
}

/** How the name of the developer tools' run folder begins, and the mark that whoever makes one puts beside it. */
export const SANDBOX_RUN = "bionic-fence.";
export const sandboxMark = (run: string): string => `${run}.mark`;
/** A folder directly in a run's folder, which is no owned folder itself: it holds the home while a test runs. */
export const sandboxFolder = (run: string, name: string): Result<OwningFolder<"sandbox-run">, NotOwned> => under("sandbox-run", run, name);
/** A new one for one start. A start may stand inside another's run, so each has a name nothing has. */
export const sandboxStart = (run: string): Result<OwningFolder<"sandbox-run">, NotOwned> => sandboxFolder(run, `start-${randomUUID()}`);

// ---- what proves the folder a kind stands under

const isFile = (path: string): boolean => {
  const one = standing(path);
  return one.ok && one.value?.isFile() === true;
};
function isGits(folder: string): boolean {
  const git = isGitFolder(folder);
  return git.ok && git.value;
}
/** By files only Claude Code writes. Its settings prove nothing: a person writes those, and other programs have files of that name. */
function isClaudeHome(folder: string): boolean {
  return [".claude.json", ".credentials.json", "history.jsonl", "plugins/installed_plugins.json", "plugins/known_marketplaces.json"].some((name) => isFile(join(folder, name)));
}
/** A project is the folder Claude Code was started in, and may be any. The names below it are bionic's own. */
function isAnyFolder(): boolean {
  return true;
}
/** Where the folder is there it has to be the account's: in a temp folder everyone writes to, another account can make one of that name first. */
function isScratchOfAccount(folder: string): boolean {
  const { temp } = readEnvironment();
  const [real, one] = [temp.ok ? resolved(temp.value) : temp, standing(folder)];
  return real.ok && folder === join(real.value, scratchOfAccount()) && one.ok && (one.value === null || one.value.uid === userInfo().uid);
}
function isSandboxRun(folder: string): boolean {
  return basename(folder).startsWith(SANDBOX_RUN) && isFile(sandboxMark(folder));
}

// ---- the proof

function under<Kind extends OwningKind>(kind: Kind, folder: string, ...names: readonly string[]): Result<OwningFolder<Kind>, NotOwned> {
  if (!isAbsolute(folder)) return failed({ kind, path: folder, why: "not-a-whole-path" });
  try {
    return prove(kind, join(realpathSync.native(folder), ...names));
  } catch (error) {
    const code = codeOf(error);
    return failed(code === "ENOENT" ? { kind, path: folder, why: "absent" } : { kind, path: folder, why: "unread", code });
  }
}

function prove<Kind extends OwningKind>(kind: Kind, path: string): Result<OwningFolder<Kind>, NotOwned> {
  const folder = { kind, path };
  const fault = faultOf(kind, path);
  if (isOwned(folder, fault)) return succeeded(folder);
  return failed(fault ?? { kind, path, why: "no-proof" });
}
/** The compiler takes a folder for an owned one only by the answer of such a question, and this is the one place that asks it. */
function isOwned<Kind extends OwningKind>(_: { readonly kind: Kind; readonly path: string }, fault: NotOwned | null): _ is OwningFolder<Kind> {
  return fault === null;
}

/** Why a path is no owned folder of a kind, or null where it is one. */
function faultOf(kind: OwningKind, path: string): NotOwned | null {
  const root = PLACES[kind].map((place) => rootOf(place, path)).find((one) => one !== null);
  if (root === undefined || resolve(path) !== path) return { kind, path, why: "no-proof" };
  const there = walk(kind, root, path.slice(root.length).split("/").filter((name) => name !== ""));
  if (!there.ok) return there.error;
  if (there.value?.isDirectory() === false) return { kind, path, why: "not-a-folder" };
  const above = dirname(path);
  if (homes().some((home) => holds(path, home))) return { kind, path, why: "is-home-or-holds-it" };
  return homes().some((home) => holds(home, above) && holds(above, home)) ? { kind, path, why: "directly-in-home" } : null;
}

/** The folder a path of this place stands under, where the names fit and that folder is proved and no link leads to it. */
function rootOf({ names, under }: Place, path: string): string | null {
  let root = path;
  for (const name of names.toReversed()) {
    const last = basename(root);
    if (name === null ? !parseId("name", last).ok : last !== name) return null;
    root = dirname(root);
  }
  const real = resolved(root);
  return real.ok && real.value === root && under(root) ? root : null;
}

/**
 * Whether a path lies where the folders of the protected-store kind stand, of whatever project they are and whether or not one is
 * there yet. Those that are told apart by an id stand in one folder, and all of it counts. The path is a resolved one.
 */
export function liesInProtectedStore(path: string): boolean {
  for (let above = path; ; above = dirname(above)) {
    if (PLACES["protected-store"].some(({ under, names }) => under(above) && holds(join(above, ...names.filter((name) => name !== null)), path))) return true;
    if (above === dirname(above)) return false;
  }
}

/** The homes of the person: the one this process was given and the account's own. */
function homes(): readonly string[] {
  const given = readEnvironment().home;
  return [...(given.ok ? [given.value] : []), userInfo().homedir].map((home) => {
    const real = resolved(home);
    return real.ok ? real.value : home;
  });
}

/** What stands at the end of the names, each a folder in the one before it and none a link. Null where one of them is not there. */
function walk(kind: string, from: string, names: readonly string[]): Result<Stats | null, NotOwned> {
  let path = from;
  let one = standing(path);
  for (const name of names) {
    if (!one.ok || one.value === null) break;
    if (!one.value.isDirectory()) return failed({ kind, path, why: "not-a-folder" });
    path = join(path, name);
    one = standing(path);
    if (one.ok && one.value?.isSymbolicLink() === true) return failed({ kind, path, why: "link" });
  }
  return one.ok ? one : failed({ kind, why: "unread", ...one.error });
}

// ---- a place in an owned folder

export interface Spot {
  readonly path: string;
  /** What stands there, or null. */
  readonly facts: Stats | null;
}

/** Where an owned path is on the disk now. The folder is proved anew, and a link on the way or at the end is refused. */
export function locate({ owner, names }: OwnedPath): Result<Spot, NotOwned> {
  const { kind, path: start } = owner;
  if (!isKind(kind)) return failed({ kind, path: start, why: "no-proof" });
  const proved = prove(kind, start);
  if (!proved.ok) return proved;
  const odd = names.find((name) => name !== basename(name) || name === "" || name === "." || name === "..");
  if (odd !== undefined) return failed({ kind, path: start, why: "name" });
  const facts = walk(kind, start, names);
  return facts.ok ? succeeded({ path: join(start, ...names), facts: facts.value }) : facts;
}
function isKind(kind: string): kind is OwningKind {
  return Object.hasOwn(PLACES, kind);
}
