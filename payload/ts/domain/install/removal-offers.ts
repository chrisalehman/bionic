// What is taken off a machine with bionic, and why each thing stands as it does: all from what was found there.
import { folderOf } from "../../core/text/paths.ts";
import { readCommand } from "../shell-command/command-text.ts";
import { BIONIC, type DependencyName, dependencyNames, drawsOurStatusLine, isPlugin, pluginNamed, removalOf } from "./dependencies.ts";
import { type ClearText, linesOf } from "./marked-text.ts";
import { type Machine, settingsToTakeOut } from "./offers.ts";
import { changedFunction, clearText, type FileAt, type Lines, noText, readOnly } from "./text-files.ts";
import type { ChangedFile, OwnFolder, RemovalHindrance, RemovalOffer, SetupChange, TextWithOurs } from "./types.ts";

// ---- the export of an earlier version

const EXPORTED = "CLAUDE_CODE_ENABLE_TODO_TOOLS";
/** What an earlier version wrote to the shell's start file, between marks of its own. Claude Code's settings hold it now. */
const EARLIER_EXPORT = `export ${EXPORTED}=1\n`;
export interface EarlierExport {
  readonly path: string;
  readonly text: TextWithOurs;
  /** Whether the file can be read by its shell without those lines. */
  readonly without: "sound" | "not-sound" | "not-sound-with-them-either" | "not-asked";
}
export function exportStays({ path, text, without }: EarlierExport): (Lines & { readonly why: "changed" | Exclude<EarlierExport["without"], "sound"> }) | null {
  const why = text.ours === EARLIER_EXPORT ? without : "changed";
  return why === "sound" ? null : { path, ...linesOf(text), why };
}

/**
 * Whether a shell's file is sound without the lines between the marks. They stand by themselves only where the export is a command of its
 * own, in no loop, branch or function, and ends with its line, and no command above goes on into it. Anything else, text in quotes
 * above all, would be another thing without them.
 */
export function soundWithout({ before, ours, after }: TextWithOurs): Exclude<EarlierExport["without"], "not-asked"> {
  // The marks are comments, so an empty line in the place of each leaves every command what it is.
  const { commands } = readCommand({ raw: `${before}\n${ours}${after}` });
  if (commands.some((one) => one.is === "unread" && one.why === "never-closed")) return "not-sound-with-them-either";
  const at = commands.findIndex((one) => one.is === "command" && one.from === before.length + 1);
  const [above, own] = [at > 0 ? commands[at - 1] : undefined, commands[at]];
  // A line that ends in a backslash takes the next one to itself, which would be another one then.
  const goesOn = /\\\n$/.test(before) || (above?.is === "command" && above.end !== "line");
  return own?.is === "command" && own.inside === null && own.end === "line" && !goesOn ? "sound" : "not-sound";
}

/** The export between its marks, for the rule on it. Null where no clear pair of marks is there. */
export function earlierExportIn({ path, file }: FileAt): EarlierExport | null {
  const text = clearText(file);
  return text?.found === "one" ? { path, text, without: soundWithout(text) } : null;
}
/** The lines that name what it exported and stand outside the marks. bionic wrote none there, so they are the principal's, by number. */
export function exportsOfThePrincipal({ file }: FileAt): readonly string[] {
  const text = clearText(file);
  const named = (lines: string, from: number): readonly string[] => lines.split("\n").flatMap((line, at) => (line.includes(EXPORTED) ? [String(from + at)] : []));
  if (text === null) return [];
  return text.found === "none" ? named(text.text, 1) : [...named(text.before, 1), ...named(text.after, linesOf(text).to)];
}

// ---- the folders bionic made

/** What was found at the place of a folder bionic makes, where anything is there. */
export type FolderFound =
  | {
    readonly is: "there";
    readonly path: string;
    /** The runs whose records lie in it and that are open, or that could not be read. */
    readonly runs: readonly string[];
    /** Whether something stands in it that does not go with it. */
    readonly keeps: boolean;
  }
  /** It is not proved to be bionic's, as where a link stands in its place, or it could not be looked at. */
  | { readonly is: "not-ours"; readonly path: string; readonly why: string };

export type NotOurs = { readonly path: string; readonly why: string };
export function folderNotOurs({ found }: { readonly found: readonly FolderFound[] }): NotOurs | null {
  const wrong = found.find((one) => one.is === "not-ours");
  return wrong === undefined ? null : { path: wrong.path, why: wrong.why };
}

/** The last of them holds bionic's settings of the machine, and what a project without a git folder has. */
export const MACHINE_STORE = "machine-store";
export const FOLDERS = [["agent-scratch", "scratch"], ["worktrees", "worktrees"], ["state-folder", "project-state"], ["protected-store", "project-store"], ["home-store", MACHINE_STORE]] as const satisfies readonly (readonly [OwnFolder, string])[];

// ---- the machine

export interface ToTakeOff {
  readonly machine: Machine;
  /** The shell's start file by the marks round the earlier export. Null where it is not known which file that is. */
  readonly earlierExport: FileAt | null;
  readonly folders: Readonly<Record<OwnFolder, readonly FolderFound[]>>;
}

type WithoutItem<Offer> = Offer extends unknown ? Omit<Offer, "item"> : never;
type State = WithoutItem<RemovalOffer>;
const NOT_THERE: State = { state: "not-there" };
const stopped = (by: RemovalHindrance): State => ({ state: "stopped", by });
const toDo = (changes: readonly SetupChange[]): State => (changes.length === 0 ? NOT_THERE : { state: "to-do", changes });

/** Every item of the removal on this machine, in the order they are taken off in. */
export function removalOn({ machine, earlierExport, folders }: ToTakeOff): readonly RemovalOffer[] {
  const { settings, shellStart, instructions, principles, plugins, disk } = machine;
  const inSettings = (changes: readonly SetupChange[]): State => (settings === null ? stopped("claude-settings-can-be-read") : toDo(changes));
  const ofBionic = settings === null ? [] : settingsToTakeOut(settings);
  const inMember = (first: string): readonly SetupChange[] => ofBionic.filter((one) => one.changes === "claude-setting" && one.member[0] === first);
  // Setup wrote the command only together with the layout, so with another layout it is the principal's.
  const isOurStatusLine = drawsOurStatusLine(settings?.statusLine ?? null) && disk.layout.is === "ours";
  const bionic = pluginNamed(nameOfBionic, plugins ?? []);
  return [
    { item: "environment", ...inSettings(inMember("env")) },
    { item: "earlier-environment", ...inShell(earlierExport, (at) => exportOffer(at)) },
    { item: "claude-proxy", ...inShell(shellStart, (at) => takenOut(at, "shell-start", () => (changedFunction({ ...at, to: "take-out" }) === null ? null : "changed-function-stays"))) },
    { item: "permission-mode", ...inSettings(inMember("permissions")) },
    { item: "working-principles", ...takenOut(instructions, "instructions", () => null, ({ ours }) => (ours === principles ? undefined : ours)) },
    { item: "status-line", ...inSettings(isOurStatusLine ? [{ changes: "claude-setting", member: ["statusLine"], to: null }] : []) },
    ...dependencyNames.map((name) => ({ item: `tool:${name}`, ...toolOffer(name, machine, isOurStatusLine) })),
    ...FOLDERS.map(([folder, item]) => ({ item, ...folderOffer(folder, folders[folder]) })),
    { item: "plugin", ...(plugins === null ? { state: "not-known" } as const : toDo(bionic === undefined ? [] : [{ changes: "program", words: ["claude", "plugin", "uninstall", bionic.id, "--yes"] }])) },
  ];
}
const nameOfBionic = BIONIC.slice(0, BIONIC.indexOf("@"));

const inShell = (at: FileAt | null, state: (at: FileAt) => State): State => (at === null ? stopped("shell-start-file-is-known") : state(at));

/** What stands between two marks. `differs` is what the principal is to see of it. */
function takenOut(at: FileAt, file: ChangedFile, hindered: (text: ClearText) => RemovalHindrance | null, differs: (text: TextWithOurs) => string | undefined = () => undefined): State {
  const text = clearText(at.file);
  if (text === null) return stopped(noText(at) === null ? "marks-pair-up" : "changed-file-is-text");
  if (text.found === "none") return NOT_THERE;
  const by = readOnly(at) === null ? hindered(text) : "read-only-file-stays";
  const takes = differs(text);
  return by === null ? toDo([{ changes: "marked-text", file, to: null, ...(takes === undefined ? {} : { takes }) }]) : stopped(by);
}
function exportOffer(at: FileAt): State {
  const found = earlierExportIn(at);
  return takenOut(at, "earlier-export", () => (found !== null && exportStays(found) !== null ? "earlier-export-goes-alone" : null));
}

/** Nothing on the machine says who installed a program, so none is shown to be bionic's. A plugin's own id says it. */
function toolOffer(name: DependencyName, { plugins, programs, settings, disk }: Machine, isOurStatusLine: boolean): State {
  const removal = removalOf({
    name, plugins, there: isPlugin(name) ? "not-known" : programs[name], byBionic: false,
    statusLine: isOurStatusLine ? null : settings?.statusLine ?? null, disk: { skills: disk.skills, layoutFolder: folderOf(disk.layout.path) },
  });
  switch (removal.is) {
    case "offered": return toDo(removal.changes);
    case "left-to-the-principal": return { state: "by-hand", because: removal.because, with: removal.with };
    case "stays": return { state: "stays", because: removal.because };
    case "not-there": case "not-known": return { state: removal.is };
  }
}

function folderOffer(folder: OwnFolder, found: readonly FolderFound[]): State {
  if (folderNotOurs({ found }) !== null) return stopped("only-own-folders-go");
  const there = found.filter((one) => one.is === "there");
  if (there.some(({ keeps }) => keeps)) return { state: "stays", because: "holds-something" };
  return toDo(there.map(({ path, runs }) => ({ changes: "own-folder-goes", folder, path, runs })));
}

// ---- what of them is done

/**
 * Of everything at once, what is done. bionic's own store of the machine goes last, and only where nothing of bionic's waits for the
 * principal: without it nobody would be told of that again.
 */
export function offeredTogether(offers: readonly RemovalOffer[]): { readonly chosen: readonly RemovalOffer[]; readonly storeWaits: boolean } {
  const storeWaits = offers.some((one) => one.item !== MACHINE_STORE && one.state === "stopped") && offers.some(({ item, state }) => item === MACHINE_STORE && state === "to-do");
  return { chosen: storeWaits ? offers.filter(({ item }) => item !== MACHINE_STORE) : offers, storeWaits };
}
