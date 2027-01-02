// What takes bionic off a machine: what stands there is put to the rules, what they offer is shown, and what the principal said yes to is
// taken out of their files or removed. A folder goes only by the owner that was proved for it, and never by a path from anywhere else.
import { consult } from "../../core/consult.ts";
import { type OwningFolder, parseId } from "../../core/ids.ts";
import { failed, type Result, succeeded } from "../../core/result.ts";
import { folderOf } from "../../core/text/paths.ts";
import { typedIn } from "../../core/text/typed-command.ts";
import type { Refusal } from "../../domain/declared.ts";
import { type EarlierExport, earlierExportIn, exportsOfThePrincipal, type FolderFound, FOLDERS, MACHINE_STORE, offeredTogether, type ToTakeOff } from "../../domain/install/removal-offers.ts";
import {
  changedFunctionStays, claudeSettingsCanBeRead, earlierExportGoesAlone, onlyOwnFoldersGo, removalOffers, setupItemIsKnown, shellStartFile, shellStartFileIsKnown,
} from "../../domain/install/rules.ts";
import { type ChangedPlaces, comesNow, shownChanges } from "../../domain/install/shown.ts";
import type { FileAt } from "../../domain/install/text-files.ts";
import type { RemovalHindrance, RemovalOffer, SetupChange } from "../../domain/install/types.ts";
import { openAmong } from "../../domain/run/session.ts";
import { runBegun } from "../../formats/claims/run-begun.ts";
import { foldersIn } from "../../system/claude-home.ts";
import { MARKS } from "../../system/earlier-version.ts";
import type { Environment } from "../../system/environment.ts";
import { removeOwned } from "../../system/files.ts";
import { locate, type NotOwned, PROJECTS, protectedStoreInHome, scratchFolder, worktreesFolder } from "../../system/owned.ts";
import type { Unread } from "../../system/paths.ts";
import { namesKept, type Store } from "../../system/store.ts";
import { type BeforeAsking, type Called, did, not, type Said, type ToolAnswer } from "../caller.ts";
import { checkoutOf, projectHere } from "../checkout.ts";
import { valueAt, why } from "../kept.ts";
import { changeFiles, hinderedByFile, isFileChange, notAsShown, questionOn } from "../machine-changed.ts";
import { changedPlaces, earlierFolders, fileWithMarks, machineFound, type Places, placesOf } from "../machine-found.ts";
import { runsOf } from "../runs.ts";

// ---- what is found

interface Found extends ToTakeOff {
  readonly places: Places & ChangedPlaces;
  /** The project's git folder, and the folder its documents and bionic's own folder stand in. */
  readonly gitFolder: string | null;
  readonly bionics: string;
  readonly offers: readonly RemovalOffer[];
  /** Each folder that was proved to be bionic's, by its path. */
  readonly owners: ReadonlyMap<string, OwningFolder>;
}
type Caller = Pick<Called, "store" | "caller">;

/** The shell whose start file is meant where nobody can say which one the principal uses: bash, as earlier versions took it. */
const OTHER_SHELL = "/bin/bash";

async function found(environment: Environment, { store, caller }: Caller): Promise<Result<Found, Said>> {
  const at = placesOf(environment);
  if (!at.ok) return failed({ message: "setup-no-folder", facts: { name: at.error.name } });
  const from: Places = shellStartFile.decide(at.value.shell) === null ? { ...at.value, shell: OTHER_SHELL } : at.value;
  const places = { ...from, ...changedPlaces(from) };
  const { main, gitFolder } = checkoutOf(projectHere(environment));
  const { runs, unread } = await runsOf(store);
  const looked = {
    "agent-scratch": places.temp === null ? [] : await scratchFolders(caller.session),
    "worktrees": [await worktreesAt(main)],
    "state-folder": [lookAt(succeeded(store.state))],
    "protected-store": [lookAt(succeeded(store.protected), [...openAmong(runs), ...unread])],
    "home-store": [lookAt(succeeded(store.home), await openOnMachine(store))],
  } as const satisfies Readonly<Record<keyof ToTakeOff["folders"], readonly Looked[]>>;
  const only = (all: readonly Looked[]): readonly FolderFound[] => all.flatMap(({ is }) => (is === null ? [] : [is]));
  const folders = {
    "agent-scratch": only(looked["agent-scratch"]), "worktrees": only(looked.worktrees), "state-folder": only(looked["state-folder"]),
    "protected-store": only(looked["protected-store"]), "home-store": only(looked["home-store"]),
  };
  // What was kept of the notifications goes with the folder it is kept in, so nothing is asked of it.
  const [machine, earlierExport] = await Promise.all([machineFound(places, null), places.shellStart === null ? null : fileWithMarks(places.shellStart, MARKS.exports)]);
  const all = { machine, earlierExport, folders };
  return succeeded({
    ...all, places, gitFolder, bionics: folderOf(store.state.path), offers: removalOffers.decide(all),
    owners: new Map(Object.values(looked).flat().flatMap(({ is, owner }) => (is === null || owner === null ? [] : [[is.path, owner] as const]))),
  });
}

/**
 * The open runs of every project that keeps them in the machine's store, as one with no git folder does, and those that could not be read,
 * each with its project. Where a store cannot be looked into its place is given instead, since a run may be open in it.
 */
async function openOnMachine(store: Store): Promise<readonly string[]> {
  const unlisted = (fault: NotOwned | Unread): readonly string[] => [`${fault.path}: ${why(fault)}`];
  const names = await namesKept({ owner: store.home, names: [PROJECTS] });
  if (!names.ok) return unlisted(names.error);
  const all = await Promise.all(names.value.map(async (name): Promise<readonly string[]> => {
    const project = parseId("project", name);
    // bionic makes no folder under any other name there.
    if (!project.ok) return [];
    const owner = protectedStoreInHome(folderOf(store.home.path), project.value);
    return owner.ok ? openWithProject({ ...store, protected: owner.value }, name) : unlisted(owner.error);
  }));
  return all.flat();
}
/** A project goes by its folder, as each of its runs holds it, and by the name of its store where the run could not be read. */
async function openWithProject(store: Store, name: string): Promise<readonly string[]> {
  const { runs, unread } = await runsOf(store);
  const open = await Promise.all(openAmong(runs).map(async (run) => `${run} (${(await valueAt(runBegun, { run }, store, () => {}))?.project ?? name})`));
  return [...open, ...unread.map((one) => `${one} (${name})`)];
}

/** One place of a folder of bionic's, looked at: what stands there, null for nothing, and its owner where that was proved. */
interface Looked {
  readonly is: FolderFound | null;
  readonly owner: OwningFolder | null;
}
const notOurs = ({ path, ...fault }: NotOwned | Unread): Looked => ({ is: { is: "not-ours", path, why: "why" in fault ? fault.code ?? fault.why : fault.code }, owner: null });
function lookAt(owned: Result<OwningFolder, NotOwned>, runs: readonly string[] = [], keeps = false): Looked {
  if (!owned.ok) return notOurs(owned.error);
  const spot = locate({ owner: owned.value, names: [] });
  if (!spot.ok) return notOurs(spot.error);
  return spot.value.facts === null ? { is: null, owner: null } : { is: { is: "there", path: spot.value.path, runs, keeps }, owner: owned.value };
}
async function worktreesAt(project: string): Promise<Looked> {
  const owner = worktreesFolder(project);
  const names = owner.ok ? await namesKept({ owner: owner.value, names: [] }) : owner;
  return names.ok ? lookAt(owner, [], names.value.length > 0) : notOurs(names.error);
}
/** The folder of each session of this account whose agents were given one. They stand beside that of the session that asks. */
async function scratchFolders(session: string): Promise<readonly Looked[]> {
  const own = scratchFolder(session);
  if (!own.ok) return [notOurs(own.error)];
  const beside = await foldersIn(folderOf(own.value.path));
  return beside.ok ? beside.value.toSorted().map((name) => lookAt(scratchFolder(name))) : [notOurs(beside.error)];
}

/** What keeps an item from being taken off, with its particulars. */
function hindered(item: string, by: RemovalHindrance, { machine, earlierExport, folders, places }: Found): readonly Refusal[] {
  const file: FileAt | null = item === "working-principles" ? machine.instructions : item === "earlier-environment" ? earlierExport : machine.shellStart;
  const kept: EarlierExport | null = earlierExport === null ? null : earlierExportIn(earlierExport);
  const folder = FOLDERS.find(([, name]) => name === item)?.[0];
  switch (by) {
    case "changed-file-is-text": case "marks-pair-up": case "read-only-file-stays": return file === null ? [] : hinderedByFile(file);
    case "changed-function-stays": return file === null ? [] : consult([changedFunctionStays] as const, { ...file, to: "take-out" }, [], "never");
    case "earlier-export-goes-alone": return kept === null ? [] : consult([earlierExportGoesAlone] as const, kept, [], "never");
    case "shell-start-file-is-known": return consult([shellStartFileIsKnown] as const, places, [], "never");
    case "claude-settings-can-be-read": return consult([claudeSettingsCanBeRead] as const, { path: places.settings, read: machine.settings !== null }, [], "never");
    case "only-own-folders-go": return folder === undefined ? [] : consult([onlyOwnFoldersGo] as const, { found: folders[folder] }, [], "never");
  }
}

// ---- what is said of it

type Of<State extends RemovalOffer["state"]> = Extract<RemovalOffer, { readonly state: State }>;
const ofState = <State extends RemovalOffer["state"]>(offers: readonly RemovalOffer[], state: State): readonly Of<State>[] => offers.filter((one): one is Of<State> => one.state === state);

function byHand({ item, because, with: changes }: Of<"by-hand">): Said {
  const { typed } = comesNow(changes);
  return { message: "removal-by-hand", facts: {
    item, because, command: typed.length === 0 ? "" : typedIn(typed),
    settings: changes.flatMap((one) => (one.changes === "claude-setting" ? [one.member.join(".")] : [])), folders: changes.flatMap((one) => (one.changes === "folder-goes" ? [one.path] : [])),
  } };
}
/** What of these is not done by the removal: what the principal must settle, what they may do by hand, and what stays. */
function leftAlone(offers: readonly RemovalOffer[], now: Found): readonly Said[] {
  const stays = ofState(offers, "stays");
  const notKnown = ofState(offers, "not-known").map(({ item }) => item);
  return [
    ...ofState(offers, "stopped").flatMap(({ item, by }) => hindered(item, by, now)),
    ...ofState(offers, "by-hand").map(byHand),
    ...[...new Set(stays.map(({ because }) => because))].map((because): Said => ({ message: "removal-stays", facts: { because, items: stays.filter((one) => one.because === because).map(({ item }) => item) } })),
    ...(notKnown.length === 0 ? [] : [{ message: "removal-not-known", facts: { items: notKnown } } as const]),
  ];
}
/** What bionic did not make, or an earlier version did, is named and left. */
async function named({ places, gitFolder, earlierExport }: Found): Promise<readonly Said[]> {
  const { folders, unread } = await earlierFolders(places, gitFolder);
  const lines = earlierExport === null ? [] : exportsOfThePrincipal(earlierExport);
  return [
    ...(earlierExport === null || lines.length === 0 ? [] : [{ message: "removal-lines-of-yours", facts: { path: earlierExport.path, lines } } as const]),
    ...(folders.length === 0 ? [] : [{ message: "setup-earlier-folders", facts: { folders } } as const]),
    ...(unread.length === 0 ? [] : [{ message: "setup-earlier-not-known", facts: { folders: unread } } as const]),
  ];
}
async function listed(now: Found): Promise<ToolAnswer> {
  const toDo = ofState(now.offers, "to-do");
  return did(
    ...toDo.map(({ item, changes }): Said => ({ message: "removal-item-to-do", facts: { item, ...shownChanges(changes, now.places) } })),
    ...leftAlone(now.offers, now), ...(await named(now)), { message: "removal-listed", facts: { toDo: toDo.length } },
  );
}

// ---- what is done

/** An item by its name, every item at once, or only the list of them. */
export type WantedRemoval = { readonly is: "list" } | { readonly is: "all" } | { readonly is: "item"; readonly item: string };
interface Judged {
  /** Why what was asked for is not done at all. */
  readonly refusals: readonly Refusal[];
  readonly chosen: readonly RemovalOffer[];
  readonly storeWaits: boolean;
}
/** What becomes of a call, judged before the principal is asked and once more when they have answered. */
function judged(wanted: Exclude<WantedRemoval, { readonly is: "list" }>, now: Found): Judged {
  if (wanted.is === "all") return { refusals: [], ...offeredTogether(now.offers) };
  const chosen = now.offers.filter(({ item }) => item === wanted.item);
  const refusals = consult([setupItemIsKnown] as const, { for: "removal", item: wanted.item, items: now.offers.map(({ item }) => item) }, [], "never");
  return { refusals: [...refusals, ...ofState(chosen, "stopped").flatMap(({ item, by }) => hindered(item, by, now))], chosen, storeWaits: false };
}

/** What a call says before the principal is asked: why it would do nothing, and each change whole. */
export async function beforeRemoval(wanted: WantedRemoval, environment: Environment, called: Caller): Promise<BeforeAsking> {
  const now = wanted.is === "list" ? null : await found(environment, called);
  if (wanted.is === "list" || now?.ok !== true) return { refusals: [], shows: [] };
  const { refusals, chosen } = judged(wanted, now.value);
  return { refusals, shows: refusals.length > 0 ? [] : ofState(chosen, "to-do").flatMap((one) => questionOn(one, now.value.places)) };
}

export interface RemovalCalled extends Called {
  readonly environment: Environment;
}
export async function runRemoval(wanted: WantedRemoval, { environment, ...called }: RemovalCalled): Promise<ToolAnswer> {
  const at = await found(environment, called);
  if (!at.ok) return not(at.error);
  const now = at.value;
  if (wanted.is === "list") return listed(now);
  const { refusals, chosen, storeWaits } = judged(wanted, now);
  if (refusals.length > 0) return not(...refusals);
  const toDo = ofState(chosen, "to-do");
  // What stays by a name is read before anything goes, for the folders of an earlier version stand among those that go.
  const after = wanted.is === "all" ? await named(now) : [];
  const answers: ToolAnswer[] = [];
  for (const one of toDo) {
    // Whoever asked has gone on without the answer and would not know of what goes from here on.
    if (called.over.aborted) return not(...answers.flatMap(({ says }) => says), { message: "removal-stopped", facts: { items: toDo.slice(answers.length).map(({ item }) => item) } });
    const isBefore = one.item !== MACHINE_STORE || wanted.is === "item" || answers.every((each) => each.did);
    answers.push(isBefore ? await takenOff(one, now, called) : not({ message: "removal-store-waits", facts: { item: one.item } }));
  }
  const emptied = toDo.flatMap(({ changes }, at) => (answers[at]?.did === true ? changes : [])).find((one) => one.changes === "own-folder-goes" && one.folder === "agent-scratch");
  const says = [
    ...answers.flatMap((one) => one.says), ...leftAlone(chosen, now), ...(storeWaits ? [{ message: "removal-store-waits", facts: { item: MACHINE_STORE } } as const] : []), ...after,
    ...(wanted.is === "all" ? [{ message: "removal-ends", facts: { bionics: now.bionics, emptied: emptied?.changes === "own-folder-goes" ? [folderOf(emptied.path)] : [] } } as const] : []),
  ];
  if (says.length === 0 && wanted.is === "item") return did({ message: "removal-item-not-there", facts: { item: wanted.item } });
  return answers.every((one) => one.did) && !storeWaits ? did(...says) : not(...says);
}

/** One item. Nothing of it is changed where what the principal was shown is not what would be changed now. */
async function takenOff({ item, changes }: Of<"to-do">, { places, owners }: Found, { asked, clock }: Called): Promise<ToolAnswer> {
  const { typed, written } = comesNow(changes);
  if (typed.length > 0) return did({ message: "removal-command-to-type", facts: { item, command: typedIn(typed) } });
  const changed = notAsShown({ item, changes }, asked?.question ?? "", places);
  if (changed.length > 0) return not(...changed);
  const files = await changeFiles(written.filter(isFileChange), places, clock);
  if (!files.ok) return not({ message: "removal-file-left", facts: { item, ...files.error } });
  const gone = [...files.value];
  for (const { path } of written.filter(isOwnFolder)) {
    const owner = owners.get(path);
    if (owner === undefined) throw new Error(`no owner was proved for the folder of ${item}`);
    const one = await removeOwned({ owner, names: [] });
    if (!one.ok) return not({ message: "removal-folder-left", facts: { item, path: one.error.path, why: one.error.code ?? one.error.why, places: gone } });
    gone.push(path);
  }
  return did({ message: "removal-item-gone", facts: { item, places: gone } });
}
const isOwnFolder = (change: SetupChange): change is Extract<SetupChange, { readonly changes: "own-folder-goes" }> => change.changes === "own-folder-goes";
