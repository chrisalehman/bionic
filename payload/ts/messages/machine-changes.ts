// The changes of the machine in words, for whoever is asked about one and for whoever reads what was done.
import type { ShownChanges } from "../domain/install/shown.ts";
import type { OwnFolder } from "../domain/install/types.ts";

const indented = (text: string): string => text.replace(/\n$/, "").split("\n").map((line) => `    ${line}`).join("\n");
/** What a name is for, in words the principal can decide by. */
const SETTINGS: ReadonlyMap<string, string> = new Map([
  ["env.CLAUDE_CODE_ENABLE_TODO_TOOLS", "the task list a plan's steps are followed in"],
  ["env.BASH_MAX_TIMEOUT_MS", "how long a command may run before it is taken away from whoever started it, in milliseconds"],
  ["env.CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS", "the channel an agent reports back through"],
  ["env.CLAUDE_CODE_DISABLE_AUTO_MEMORY", "Claude Code's own memory off: it loads notes nobody has read into every session"],
  ["permissions.defaultMode", "you approve once and not each command. Remote Control sessions override it: they have Manual, Accept edits and Plan only"],
]);

/** What bionic keeps in each folder of its own, so that the principal knows what they give up. */
const HOLDS: Readonly<Record<OwnFolder, string>> = {
  "protected-store": "what bionic keeps of this project: the record of each run, with what you approved and ruled in it",
  "state-folder": "what bionic's sessions in this project work with between two calls",
  "home-store": "bionic's settings on this machine, the share of it and the notifications among them, and what it keeps of every session. Of each project that has no git folder it holds the records of the runs too",
  "worktrees": "nothing any more: the worktrees of tasks stood there",
  "agent-scratch": "what the agents of one session wrote for themselves. One that is at work now loses it",
};
const ownFolder = (name: string): string => Object.entries(HOLDS).find(([folder]) => folder === name)?.[1] ?? "";

const ONE: { readonly [Kind in ShownChanges["kinds"][number]]: (place: string, name: string, value: string) => string } = {
  "setting": (place, name, value) => `${name} is set to ${value} in ${place}${SETTINGS.has(name) ? `: ${SETTINGS.get(name) ?? ""}` : ""}.`,
  "setting-out": (place, name) => `${name} is taken out of ${place}.`,
  "text": (place, _, value) => `This is put into ${place}, between bionic's two marks, and nothing else in the file changes:\n${indented(value)}`,
  "text-out": (place, _, value) =>
    `What stands between bionic's two marks is taken out of ${place}, and the marks with it. Nothing else in the file changes.${value === "" ? "" : ` These lines go, which are not as this version of bionic writes them:\n${indented(value)}`}`,
  "plugin": (place, name, value) => `${name} is put back on Claude Code's list of plugins, ${place}, from the copy in ${value}. Nothing is fetched.`,
  "layout-new": (place) => `bionic's layout of the status line is written to ${place}.`,
  "layout-over": (place) => `bionic's layout of the status line is written over the one that stands in ${place}. That one is not kept.`,
  "notification": (place, name, value) => `One test notification is sent to the topic that ${name} names in ${place}, under a title that begins with “${value}”. The topic stays in that file: it is read each time something is sent, and is copied nowhere.`,
  "folder-goes": (place) => `The folder ${place} is removed with all that is in it.`,
  "own-folder-goes": (place, name, value) =>
    `The folder ${place} is removed with all that is in it. It holds ${ownFolder(name)}.${value === "" ? "" : ` These runs are open, or could not be read or listed and count as open. None can be gone on with afterwards: ${value}.`}`,
};

const FOLDER_FAULTS: ReadonlyMap<string, string> = new Map([
  ["link", "a link stands in the place of bionic's folder"],
  ["not-a-folder", "what stands there is no folder"],
  ["git-folder", "a git repository or a worktree stands there, and bionic removes none"],
  ["changed", "it changed while it was being looked at"],
  ["no-proof", "that place cannot be shown to be bionic's own"],
]);
export type FolderLeft = {
  readonly path: string;
  /** As the system said it. */
  readonly why: string;
};
/** That a folder is not removed, and why. */
export const folderFault = ({ path, why }: FolderLeft): string => `${path} stays as it is, because ${FOLDER_FAULTS.get(why) ?? `it could not be looked at or removed whole (${why})`}`;

export type FileLeft = {
  readonly path: string;
  readonly why: "not-settings" | "not-clear" | "outside" | "changed" | "unwritten" | "no-layout";
  /** What the system said, and empty text where it said nothing. */
  readonly answer: string;
};
/** Why a file was left as it was. `who` is whose work it was to change it. */
export function notWritten({ why, path, answer }: FileLeft, who: "setup" | "the removal"): string {
  switch (why) {
    case "not-settings": return `what stands in ${path} cannot be read as settings, or another value stands where this one belongs. Mend the file and try again`;
    case "not-clear": return `what of ${path} is bionic's can no longer be told. Look at the file and try again`;
    case "outside": return `${path} leads out of your home and out of Claude Code's folder, and ${who} writes nowhere else. Make the change there yourself`;
    case "changed": return `${path} changed while it was being written. Try again`;
    case "unwritten": return `${path} could not be written (${answer}). Mend that and try again`;
    case "no-layout": return "the plugin's own layout of the status line is not there. Install bionic again";
  }
}

/** Each change by itself, in the order they are made in. */
export function changeLines({ command, more, kinds, places, names, values }: ShownChanges): readonly string[] {
  return [
    ...(command === "" ? [] : [`bionic gives this command to type, and does not start it:\n    ${command}`, ...(more ? ["The rest is written once that has run and this item is asked for again."] : [])]),
    ...kinds.map((kind, at) => ONE[kind](places[at] ?? "", names[at] ?? "", values[at] ?? "")),
  ];
}
