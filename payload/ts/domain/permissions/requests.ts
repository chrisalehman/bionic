// The rules on a permission request: who answers it, and what the grant covers. Where bionic answers, it allows what is covered whole and
// denies everything else, since an agent that waits for a prompt nobody attends stands still.
import { chooses, refuses } from "../../core/rule.ts";
import { climbs, isRooted } from "../../core/text/paths.ts";
import type { CommandsRun } from "../shell-command/types.ts";
import type { FoundAction } from "./actions.ts";
import { type Asker, isUnder, type NotKnown } from "./grants.ts";
import type { Hidden } from "./hidden-actions.ts";
import { type ReservedCategory, reservedIn, type TouchedFile } from "./reserved.ts";
import type { Grant, StandingPermission } from "./types.ts";

// ---- who answers

interface Requested {
  /** Whether bionic is active in the session. */
  readonly isActive: boolean;
  /** Whether the principal leaves it to bionic to answer, by the setting `permission-answers`. */
  readonly isOn: boolean;
  /** Whether Claude Code answers permission questions by itself, as the principal chose for the session. */
  readonly permission: "judged" | "never-asked" | "asked";
  readonly requested: "a-call" | "a-question" | "a-tool-of-bionics";
  /** What the command does that is not free, and what a part of it may hide that nobody can read. */
  readonly actions: readonly FoundAction[];
  readonly unread: Hidden | null;
  /** It is a file write that changes when the principal is asked. */
  readonly changesSettings: boolean;
  /** The permission given beforehand that covers the command. */
  readonly standing: StandingPermission | null;
  readonly isAgent: boolean;
}
/** A tool of bionic's own asks where it has something to ask, and a yes to that is the principal's alone. */
export const permissionRequestIsAnsweredBy = chooses({
  name: "permission-request-is-answered-by",
  decides: "bionic answers a permission request by the grant where the principal set the session to run without being asked. It leaves the request to them where they chose to be asked, where the tool puts something to them or is bionic's own, and where the action is one that asks them. One they permitted beforehand it allows their own session.",
  appliesTo: "permission-request",
  decide: ({ isActive, isOn, permission, requested, actions, unread, changesSettings, standing, isAgent }: Requested): "the-grant" | "the-permission" | "the-principal" => {
    if (!isActive || !isOn || permission === "asked" || requested !== "a-call") return "the-principal";
    if (standing !== null) return isAgent ? "the-principal" : "the-permission";
    return actions.length > 0 || unread !== null || changesSettings ? "the-principal" : "the-grant";
  },
});

// ---- what the grant covers

type NotJudged = { readonly because: "request-not-read" | "agent-not-recorded" | "record-not-read" | "run-not-read" | "project-not-found"; readonly fault: string };
export const permissionRequestCanBeJudged = refuses({
  name: "permission-request-can-be-judged",
  decides: "A permission request is denied where it cannot be read, or where nobody can say who asks or what their grant is.",
  appliesTo: "permission-request", override: "never", measuredAfresh: [],
  decide: (fault: NotJudged | null): NotJudged | null => fault,
});

/** A request the grant answers, with where each of its files really lies. */
export interface Asking {
  readonly asker: Asker;
  readonly grant: Grant;
  /** Null for an action that is no shell command. */
  readonly command: CommandsRun | null;
  readonly touched: readonly TouchedFile[];
  readonly notKnown: readonly NotKnown[];
  /** The person's home folder. Null where it is not known. */
  readonly home: string | null;
  /** The project's main checkout. */
  readonly project: string;
  /** The folders only bionic's own tools write to. */
  readonly own: readonly string[];
}

type Reserved = { readonly category: ReservedCategory; readonly by: Asker["is"] };
export const reservedActionIsNotGranted = refuses({
  name: "reserved-action-is-not-granted",
  decides: "No grant covers what leaves this machine, touches credentials, acts on what runs for others or on what is billed. That is the principal's own.",
  appliesTo: "permission-request", override: "never", measuredAfresh: [],
  decide: ({ asker, command, touched, home }: Pick<Asking, "asker" | "command" | "touched" | "home">): Reserved | null => {
    const category = reservedIn(command, touched, home);
    return category === null ? null : { category, by: asker.is };
  },
});

/** What is written there is kept on no disk. */
const isDevice = (path: string): boolean => /^\/dev\/(?:null|stdout|stderr|tty|fd\/[0-9]+)$/.test(path);
const holds = (folder: string, path: string): boolean => path === folder || isUnder(folder, path);

/** The folders every run of a project shares. What a run has there is in its grant by a place of its own, and never by a folder round it. */
const SHARED: ReadonlySet<string> = new Set([".bionic", ".worktrees"]);
/** The first name under the project on the way to a path, in small letters, since a disk may take another case for the same name. Null where the path lies elsewhere. */
const firstUnder = (project: string, path: string): string | null => (isUnder(project, path) ? (path.slice(project.length + 1).split("/")[0] ?? "").toLowerCase() : null);

/** Why a file is not covered. */
type Uncovered = { readonly path: string; readonly access: "write" | "delete" } & (
  | { readonly kind: "own" }
  | { readonly kind: "not-found" }
  | { readonly kind: "shared"; readonly because: "git" | "shared" | "holds-the-project" }
  | { readonly kind: "outside"; readonly because: "outside" | "the-folder-itself" | "may-only-add" }
);
function uncovered({ access, path: named, lies }: TouchedFile, { grant, project, own }: Pick<Asking, "grant" | "project" | "own">): Uncovered | null {
  if (access === "read") return null;
  const path = lies ?? named;
  const at = { path, access };
  if (access === "delete" && lies !== null && holds(path, project)) return { ...at, kind: "shared", because: "holds-the-project" };
  if (own.some((folder) => holds(folder, path) || (access === "delete" && isUnder(path, folder)))) return { ...at, kind: "own" };
  if (access === "write" && isDevice(named)) return null;
  if (lies === null || !isRooted(lies) || climbs(lies)) return { ...at, kind: "not-found" };
  const first = firstUnder(project, path);
  if (first === ".git") return { ...at, kind: "shared", because: "git" };
  const counting = (places: readonly string[]): readonly string[] => (first !== null && SHARED.has(first) ? places.filter((place) => firstUnder(project, place) === first) : places);
  const isIn = (places: readonly string[]): boolean => places.some((place) => holds(place, path));
  const isBelow = (places: readonly string[]): boolean => places.some((place) => isUnder(place, path));
  if (access === "write" ? isIn(counting(grant.write)) : isBelow(counting(grant.delete))) return null;
  if (access === "delete" && isIn(counting(grant.delete))) return { ...at, kind: "outside", because: "the-folder-itself" };
  if (access === "delete" && isIn(counting(grant.write))) return { ...at, kind: "outside", because: "may-only-add" };
  return (access === "write" ? isIn(grant.write) : isBelow(grant.delete)) ? { ...at, kind: "shared", because: "shared" } : { ...at, kind: "outside", because: "outside" };
}

/** Who asks and what is granted to them, and how many more parts of the action are not covered. */
type Grants = { readonly by: Asker["is"]; readonly write: readonly string[]; readonly delete: readonly string[]; readonly more: number };
type Denied = Omit<Asking, "command" | "home">;
const uncoveredOf = (asking: Denied): readonly Uncovered[] => asking.touched.flatMap((one) => uncovered(one, asking) ?? []);
const grantsOf = ({ asker, grant, notKnown }: Denied, files: readonly Uncovered[]): Grants => ({ by: asker.is, write: grant.write, delete: grant.delete, more: files.length + notKnown.length - 1 });
/** The first file that is not covered for a reason of this kind, with what is said beside it. */
function firstOf<Kind extends Uncovered["kind"]>(asking: Denied, kind: Kind): { readonly file: Extract<Uncovered, { readonly kind: Kind }>; readonly grants: Grants } | null {
  const all = uncoveredOf(asking);
  const file = all.find((one): one is Extract<Uncovered, { readonly kind: Kind }> => one.kind === kind);
  return file === undefined ? null : { file, grants: grantsOf(asking, all) };
}

type AtFile = Grants & { readonly path: string; readonly access: "write" | "delete" };
type AtFileBecause<Because extends string> = AtFile & { readonly because: Because };

export const noGrantForBionicsOwnFiles = refuses({
  name: "no-grant-for-bionics-own-files",
  decides: "No grant covers the folders bionic keeps its own files in, nor the removal of what holds one, for only its own tools write there.",
  appliesTo: "permission-request", override: "never", measuredAfresh: [],
  decide: (asking: Denied): AtFile | null => {
    const first = firstOf(asking, "own");
    return first === null ? null : { path: first.file.path, access: first.file.access, ...first.grants };
  },
});

type NotToldOf = Grants & { readonly why: NotKnown["why"]; readonly part: string };
export const noGrantForWhatIsNotKnown = refuses({
  name: "no-grant-for-what-is-not-known",
  decides: "No grant covers an action of which nobody can say what it writes and deletes.",
  appliesTo: "permission-request", override: "never", measuredAfresh: [],
  decide: (asking: Denied): NotToldOf | null => {
    const [first] = asking.notKnown;
    return first === undefined ? null : { why: first.why, part: first.part, ...grantsOf(asking, uncoveredOf(asking)) };
  },
});

export const noGrantForPlaceNotFound = refuses({
  name: "no-grant-for-a-place-not-found",
  decides: "No grant covers a path of which it could not be told where it leads.",
  appliesTo: "permission-request", override: "never", measuredAfresh: [],
  decide: (asking: Denied): AtFile | null => {
    const first = firstOf(asking, "not-found");
    return first === null ? null : { path: first.file.path, access: first.file.access, ...first.grants };
  },
});

export const noGrantForSharedFolders = refuses({
  name: "no-grant-for-shared-folders",
  decides: "Of the folders all runs of a project share, a grant covers only the places a run has there by name. Nothing in the project's git folder is granted, and nobody deletes the project or what it stands in.",
  appliesTo: "permission-request", override: "never", measuredAfresh: [],
  decide: (asking: Denied): AtFileBecause<"git" | "shared" | "holds-the-project"> | null => {
    const first = firstOf(asking, "shared");
    return first === null ? null : { path: first.file.path, access: first.file.access, because: first.file.because, ...first.grants };
  },
});

export const eachFileLiesInTheGrant = refuses({
  name: "each-file-lies-in-the-grant",
  decides: "A permission request is allowed only where each file it writes lies in the grant of the one who asks, and each it deletes lies under a folder of it. The folder itself stays.",
  appliesTo: "permission-request", override: "never", measuredAfresh: [],
  decide: (asking: Denied): AtFileBecause<"outside" | "the-folder-itself" | "may-only-add"> | null => {
    const first = firstOf(asking, "outside");
    return first === null ? null : { path: first.file.path, access: first.file.access, because: first.file.because, ...first.grants };
  },
});

/** The rules on the grant are in the order in which the first of them that denies gives its reason. */
export const requestRules = [
  permissionRequestIsAnsweredBy, permissionRequestCanBeJudged, reservedActionIsNotGranted, noGrantForBionicsOwnFiles, noGrantForWhatIsNotKnown, noGrantForPlaceNotFound, noGrantForSharedFolders, eachFileLiesInTheGrant,
] as const;
