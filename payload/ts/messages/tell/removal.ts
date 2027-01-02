// What the removal tool says, beside what a rule says.
import type { ShownChanges } from "../../domain/install/shown.ts";
import type { RemovalOffer } from "../../domain/install/types.ts";
import { changeLines, type FileLeft, type FolderLeft, folderFault, notWritten } from "../machine-changes.ts";
import type { Wordings } from "../wording.ts";

type Of<State extends RemovalOffer["state"]> = Extract<RemovalOffer, { readonly state: State }>;
export type Facts = {
  readonly "removal-item-to-do": { readonly item: string } & ShownChanges;
  /** What the list ends with. */
  readonly "removal-listed": { readonly toDo: number };
  readonly "removal-stays": { readonly items: readonly string[]; readonly because: Of<"stays">["because"] };
  /** What the principal does themselves if they want a thing gone. */
  readonly "removal-by-hand": { readonly item: string; readonly because: Of<"by-hand">["because"]; readonly command: string; readonly folders: readonly string[]; readonly settings: readonly string[] };
  readonly "removal-not-known": { readonly items: readonly string[] };
  readonly "removal-lines-of-yours": { readonly path: string; readonly lines: readonly string[] };

  readonly "removal-item-not-there": { readonly item: string };
  readonly "removal-item-gone": { readonly item: string; readonly places: readonly string[] };
  readonly "removal-file-left": { readonly item: string } & FileLeft;
  /** `places` are what of the item is gone already. */
  readonly "removal-folder-left": { readonly item: string; readonly places: readonly string[] } & FolderLeft;
  readonly "removal-command-to-type": { readonly item: string; readonly command: string };
  readonly "removal-store-waits": { readonly item: string };
  /** The call was given up by whoever made it. */
  readonly "removal-stopped": { readonly items: readonly string[] };
  /** `emptied` is the folder the sessions' scratch folders stood in, and none where none did. It is the account's and no session's. */
  readonly "removal-ends": { readonly bionics: string; readonly emptied: readonly string[] };
};

const STAYS = {
  "shared-with-other-programs": "other programs use them too",
  "goes-with-bionic": "they came with bionic, and Claude Code can take them off once bionic is gone",
  "of-another-catalog": "they are of another catalog than bionic's setup takes them from, so they are yours",
  "holds-something": "something stands in that folder still. Git removes a worktree, and what is not one is yours to look at",
} as const satisfies Readonly<Record<Of<"stays">["because"], string>>;
const BY_HAND = {
  "not-known-to-be-ours": "nothing says whether bionic's setup or you put it there",
  "in-a-shared-store": "it lies in a store that other projects use too",
} as const satisfies Readonly<Record<Of<"by-hand">["because"], string>>;

export const wordings: Wordings<Facts> = {
  "removal-item-to-do": ({ item, ...changes }) => `${item}:\n${changeLines(changes).map((line) => `  ${line}`).join("\n")}`,
  "removal-listed": ({ toDo }) =>
    `bionic: nothing was changed. ${toDo === 0 ? "There is nothing for the removal to do." : `${toDo === 1 ? "The item above is" : `Each of the ${toDo} items above is`} taken off once the removal is asked for it by its name, or for all of them at once, and you say yes.`}`,
  "removal-stays": ({ items, because }) => `bionic: ${items.join(", ")} ${items.length === 1 ? "stays" : "stay"}, because ${STAYS[because]}.`,
  "removal-by-hand": ({ item, because, command, folders, settings }) =>
    `bionic: ${item} stays, because ${BY_HAND[because]}. If you want it gone:${[
      ...(command === "" ? [] : [`type this: ${command}`]), ...settings.map((name) => `take ${name} out of Claude Code's settings`), ...folders.map((path) => `delete ${path}`),
    ].map((one) => `\n  ${one}`).join("")}`,
  "removal-not-known": ({ items }) => `bionic: whether ${items.length === 1 ? "this is" : "these are"} on the machine could not be found out, so nothing is done about ${items.length === 1 ? "it" : "them"}: ${items.join(", ")}.`,
  "removal-lines-of-yours": ({ path, lines }) =>
    `bionic: line ${lines.join(", ")} of ${path} ${lines.length === 1 ? "names" : "name"} CLAUDE_CODE_ENABLE_TODO_TOOLS outside bionic's marks. bionic wrote it only between them, so that is yours and stays.`,

  "removal-item-not-there": ({ item }) => `bionic: nothing of ${item} is on this machine, so nothing was changed.`,
  "removal-item-gone": ({ item, places }) => `bionic: ${item} is taken off. Changed or removed: ${places.join(", ")}.`,
  "removal-file-left": ({ item, ...left }) => `bionic: ${item} was not taken off whole, because ${notWritten(left, "the removal")}.`,
  "removal-folder-left": ({ item, places, ...left }) =>
    `bionic: ${item} was not taken off whole: ${folderFault(left)}.${places.length === 0 ? "" : ` Gone already: ${places.join(", ")}.`}`,
  "removal-command-to-type": ({ item, command }) => `bionic: for ${item} type this through the shell tool, where it is judged like any other command:\n  ${command}\nbionic did not start it.`,
  "removal-store-waits": ({ item }) =>
    `bionic: ${item} stays for now, because something above is not taken off yet. It holds bionic's settings of this machine and goes last. Settle what is said above and ask for the removal again.`,
  "removal-stopped": ({ items }) => `bionic: the removal was stopped, and nothing was changed of ${items.join(", ")}.`,
  "removal-ends": ({ bionics, emptied }) =>
    `bionic: what is left is yours to do, in this order. Type the commands above, if any. Exit every Claude Code session, this one too: one that is open still runs bionic and may make a folder of its own again, which you can delete by hand. “claude plugin prune” then takes off the plugins nothing needs any more. Open a new shell if the file it starts with was changed. Each other project keeps its own folders of bionic's until the removal is asked for in a session of that project. Your documents in ${bionics} are your work and stay.${emptied.map((path) => ` The folder ${path} stays too, with nothing of bionic's in it, and you can delete it.`).join("")} “claude plugin install bionic@bionic” brings bionic back.`,
};
