// The rules on places that are not a session's to change: the protected store, Claude Code's memory folders, the protected branches of the
// code host, and git's stash. Where a path leads is the disk's to say, so each path comes with that answer.
import { refuses } from "../../core/rule.ts";
import { isUnder } from "../../core/text/paths.ts";
import type { FileAccess, GitCommand } from "../shell-command/types.ts";
import { typed } from "./hidden-actions.ts";
import { branchesPushed, type FoundPush, isFilledIn, type PushPlace, takesInProtected } from "./pushes.ts";

// ---- the protected store

/** Every path that is written or removed, each with where it lies. */
interface Touched {
  readonly touched: readonly { readonly access: Exclude<FileAccess["access"], "read">; readonly path: string; readonly lies: "inside" | "outside" | "not-known" }[];
  /** The folder of the store that this project has. */
  readonly store: string;
}
type InStore = { readonly path: string; readonly access: string; readonly store: string; readonly isKnown: boolean };
/** A path of which nobody knows where it lies is none that lies outside. */
function inStore({ touched, store }: Touched): InStore | null {
  const one = touched.find(({ lies }) => lies === "inside") ?? touched.find(({ lies }) => lies === "not-known");
  return one === undefined ? null : { path: one.path, access: one.access, store, isKnown: one.lies === "inside" };
}
const STORE = "what the rules trust is kept there, and only bionic's own tools write it, whether a run is open or not";
export const noCommandIntoProtectedStore = refuses({
  name: "no-command-into-protected-store",
  decides: `A shell command writes and removes nothing in the protected store: ${STORE}.`,
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [], decide: inStore,
});
export const noWriteIntoProtectedStore = refuses({
  name: "no-write-into-protected-store",
  decides: `A file write changes nothing in the protected store: ${STORE}.`,
  appliesTo: "file-write", override: "allowed", measuredAfresh: [], decide: inStore,
});

// ---- the memory folders

interface Written {
  /** Each path that is written, whole and with nothing in it that goes up. */
  readonly written: readonly string[];
  /** The folder in which Claude Code keeps one folder for each project. */
  readonly projects: string;
}
type InMemory = { readonly path: string };
function inMemory({ written, projects }: Written): InMemory | null {
  const over = `${projects.replace(/(?<!\/)\/+$/, "")}/`;
  const path = written.find((one) => isUnder(over, one) && one.slice(over.length).split("/").indexOf("memory", 1) > 0);
  return path === undefined ? null : { path };
}
const MEMORY = "what it learns is kept where the run and its reviews can see it";
export const noCommandIntoMemoryStore = refuses({
  name: "no-command-into-memory-store",
  decides: `A shell command of an active session writes nothing into Claude Code's memory folders: ${MEMORY}.`,
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [], decide: inMemory,
});
export const noWriteIntoMemoryStore = refuses({
  name: "no-write-into-memory-store",
  decides: `A file write of an active session goes to none of Claude Code's memory folders: ${MEMORY}.`,
  appliesTo: "file-write", override: "allowed", measuredAfresh: [], decide: inMemory,
});

// ---- the protected branches

/** Each push of a command, with what git says of the place it runs in. */
interface Pushes {
  readonly pushes: readonly (FoundPush & {
    /** Null where the folder is not there, or the text does not say which it is. */
    readonly place: PushPlace | null;
  })[];
}
/** What a program nobody knows is told may be no push at all. It asks the principal and is not refused. */
const ownPushes = ({ pushes }: Pushes): Pushes["pushes"] => pushes.filter(({ isHandedOn }) => !isHandedOn);
/** What stands for the place of a push that runs in no repository. */
export const NOWHERE: PushPlace = { branch: null, branches: new Set(), tags: new Set(), settings: [] };

type ToProtected = { readonly branch: string };
export const noPushToProtectedBranch = refuses({
  name: "no-push-to-protected-branch",
  decides: "Nothing is pushed to main or master at the code host, not even to see what it would do: that is the principal's own act.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: (all: Pushes): ToProtected | null => {
    // Where the push names no branch it is the one it runs on, which another rule holds.
    const branch = ownPushes(all).filter(({ push }) => push.references.some(({ kind }) => kind !== "configured")).flatMap(({ push, place }) => branchesPushed(push, place ?? NOWHERE)).find(takesInProtected);
    return branch === undefined ? null : { branch };
  },
});

type Forced = { readonly remote: string };
export const noForcedPush = refuses({
  name: "no-forced-push",
  decides: "No push overwrites what stands at the code host: that rewrites published history and cannot be taken back from here.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: (all: Pushes): Forced | null => {
    const forced = ownPushes(all).find(({ push }) => push.references.some(({ does }) => does === "rewrite"));
    return forced === undefined ? null : { remote: forced.push.remote ?? "" };
  },
});

type NoFacts = Readonly<Record<never, never>>;
export const pushIsWrittenOut = refuses({
  name: "push-is-written-out",
  decides: "A push stands in plain words, since a word that is known only as it runs may force it or name a protected branch.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: (all: Pushes): NoFacts | null => (ownPushes(all).some(isFilledIn) ? {} : null),
});

type PushNotOnItsOwnBranch = { readonly branch: string; readonly folder: string };
export const pushRunsOnItsOwnBranch = refuses({
  name: "push-runs-on-its-own-branch",
  decides: "A push runs in a folder its command names, which is there and stands on no protected branch.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: (all: Pushes): PushNotOnItsOwnBranch | null => {
    const one = ownPushes(all).find(({ place }) => place === null || (place.branch !== null && takesInProtected(place.branch)));
    return one === undefined ? null : { branch: one.place?.branch ?? "", folder: one.git.where.meant ?? "" };
  },
});

// ---- the stash

/** What a command of git's does to the stash. A log of references is no stash by its name, but the stash is kept in one. */
function stashed({ name, arguments: words }: GitCommand): string | null {
  const [first = "", ...others] = words.map(typed);
  if (name === "stash") return first === "" || first.startsWith("-") ? "git stash" : `git stash ${first}`;
  if (name === "update-ref") return [first, ...others].includes("refs/stash") ? "git update-ref refs/stash" : null;
  return name === "reflog" && !/^(?:$|-|(?:show|list|exists)$)/.test(first) ? `git reflog ${first}` : null;
}
type Stashed = { readonly command: string };
export const noStashOfAgents = refuses({
  name: "no-stash-of-agents",
  decides: "No agent touches git's stash, not even to look: the whole repository has one, which the principal and every agent share.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: ({ isAgent, commands }: { readonly isAgent: boolean; readonly commands: readonly GitCommand[] }): Stashed | null => {
    const command = isAgent ? commands.map(stashed).find((one) => one !== null) : undefined;
    return command === undefined || command === null ? null : { command };
  },
});

export const placeRules = [
  noCommandIntoProtectedStore, noWriteIntoProtectedStore, noPushToProtectedBranch, noForcedPush, pushIsWrittenOut, pushRunsOnItsOwnBranch,
  noCommandIntoMemoryStore, noWriteIntoMemoryStore, noStashOfAgents,
] as const;
