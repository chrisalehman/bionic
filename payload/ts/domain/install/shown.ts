// A change of the machine as it is shown, whole, before anyone says yes to it.
import { asks } from "../../core/rule.ts";
import { typedIn } from "../../core/text/typed-command.ts";
import type { SetupChange } from "./types.ts";

/** Where each file stands that setup and the removal change. */
export interface ChangedPlaces {
  readonly settings: string;
  readonly pluginList: string;
  /** Null where it is not known which file the principal's shell reads. */
  readonly shellStart: string | null;
  readonly instructions: string;
}

/** What is done to the thing at a place. `over` stands for a layout of the principal's that is there, `new` for none. */
type ShownKind = "setting" | "setting-out" | "text" | "text-out" | "plugin" | "layout-new" | "layout-over" | "notification" | "folder-goes" | "own-folder-goes";
/** Each change by its kind, its place, its name there and what is put there, the four lists side by side: facts are flat. */
export type ShownChanges = {
  /** What somebody types first, in one line. Empty where nothing is to be typed. bionic starts none of it. */
  readonly command: string;
  /** Whether more is written once the command did its work. */
  readonly more: boolean;
  readonly kinds: readonly ShownKind[];
  readonly places: readonly string[];
  readonly names: readonly string[];
  readonly values: readonly string[];
};

type Written = Exclude<SetupChange, { readonly changes: "program" }>;
/** What of an item comes now. What is written rests on the programs it names, so while one is still to be fetched nothing is written. */
export function comesNow(changes: readonly SetupChange[]): { readonly typed: readonly (readonly string[])[]; readonly written: readonly Written[]; readonly more: boolean } {
  const typed = changes.flatMap((one) => (one.changes === "program" ? [one.words] : []));
  const written = changes.filter((one): one is Written => one.changes !== "program");
  return typed.length === 0 ? { typed, written, more: false } : { typed, written: [], more: written.length > 0 };
}

/** The file a change is made in, or the folder that goes. */
export function placeOf(change: Written, places: ChangedPlaces): string {
  switch (change.changes) {
    case "claude-setting": return places.settings;
    case "marked-text": return change.file === "instructions" ? places.instructions : places.shellStart ?? "";
    case "plugin-list": return places.pluginList;
    case "status-line-layout": case "folder-goes": case "own-folder-goes": return change.path;
    case "notifications": return change.topicFile;
  }
}
function shownAs(change: Written): readonly [ShownKind, string, string] {
  switch (change.changes) {
    case "claude-setting": return [change.to === null ? "setting-out" : "setting", change.member.join("."), String(change.to ?? "")];
    case "marked-text": return [change.to === null ? "text-out" : "text", "", change.to ?? change.takes ?? ""];
    case "plugin-list": return ["plugin", change.plugin, change.copy];
    case "status-line-layout": return [change.over ? "layout-over" : "layout-new", "", ""];
    case "notifications": return ["notification", change.topicName, change.titlePrefix];
    case "folder-goes": return ["folder-goes", "", ""];
    case "own-folder-goes": return ["own-folder-goes", change.folder, change.runs.join(", ")];
  }
}
export function shownChanges(changes: readonly SetupChange[], places: ChangedPlaces): ShownChanges {
  const { typed, written, more } = comesNow(changes);
  const all = written.map((one) => ({ place: placeOf(one, places), is: shownAs(one) }));
  return {
    command: typed.length === 0 ? "" : typedIn(typed), more,
    kinds: all.map(({ is: [kind] }) => kind), places: all.map(({ place }) => place), names: all.map(({ is: [, name] }) => name), values: all.map(({ is: [, , value] }) => value),
  };
}

export const machineChangeIsAsked = asks({
  name: "machine-change-is-asked",
  decides: "Before setup changes the machine the principal is shown each change whole, by its file and by what is written there, and each command that is given to be typed.",
  appliesTo: "tool",
  decide: ({ item, changes, places }: { readonly item: string; readonly changes: readonly SetupChange[]; readonly places: ChangedPlaces }): ({ readonly item: string } & ShownChanges) | null =>
    (changes.length === 0 ? null : { item, ...shownChanges(changes, places) }),
});
