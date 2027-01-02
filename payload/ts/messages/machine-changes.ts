// The changes of the machine in words, for whoever is asked about one and for whoever reads what was done.
import type { ShownChanges } from "../domain/install/shown.ts";

const indented = (text: string): string => text.replace(/\n$/, "").split("\n").map((line) => `    ${line}`).join("\n");
/** What a name is for, in words the principal can decide by. */
const SETTINGS: ReadonlyMap<string, string> = new Map([
  ["env.CLAUDE_CODE_ENABLE_TODO_TOOLS", "the task list a plan's steps are followed in"],
  ["env.BASH_MAX_TIMEOUT_MS", "how long a command may run before it is taken away from whoever started it, in milliseconds"],
  ["env.CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS", "the channel an agent reports back through"],
  ["env.CLAUDE_CODE_DISABLE_AUTO_MEMORY", "Claude Code's own memory off: it loads notes nobody has read into every session"],
  ["permissions.defaultMode", "you approve once and not each command. Remote Control sessions override it: they have Manual, Accept edits and Plan only"],
]);

const ONE: { readonly [Kind in ShownChanges["kinds"][number]]: (place: string, name: string, value: string) => string } = {
  "setting": (place, name, value) => `${name} is set to ${value} in ${place}${SETTINGS.has(name) ? `: ${SETTINGS.get(name) ?? ""}` : ""}.`,
  "setting-out": (place, name) => `${name} is taken out of ${place}.`,
  "text": (place, _, value) => `This is put into ${place}, between bionic's two marks, and nothing else in the file changes:\n${indented(value)}`,
  "text-out": (place) => `What stands between bionic's two marks is taken out of ${place}, and the marks with it. Nothing else in the file changes.`,
  "plugin": (place, name, value) => `${name} is put back on Claude Code's list of plugins, ${place}, from the copy in ${value}. Nothing is fetched.`,
  "layout-new": (place) => `bionic's layout of the status line is written to ${place}.`,
  "layout-over": (place) => `bionic's layout of the status line is written over the one that stands in ${place}. That one is not kept.`,
  "notification": (place, name, value) => `One test notification is sent to the topic that ${name} names in ${place}, under a title that begins with “${value}”. The topic stays in that file: it is read each time something is sent, and is copied nowhere.`,
  "folder-goes": (place) => `The folder ${place} is removed with all that is in it.`,
};

/** Each change by itself, in the order they are made in. */
export function changeLines({ command, more, kinds, places, names, values }: ShownChanges): readonly string[] {
  return [
    ...(command === "" ? [] : [`bionic gives this command to type, and does not start it:\n    ${command}`, ...(more ? ["The rest is written once that has run and this item is asked for again."] : [])]),
    ...kinds.map((kind, at) => ONE[kind](places[at] ?? "", names[at] ?? "", values[at] ?? "")),
  ];
}
