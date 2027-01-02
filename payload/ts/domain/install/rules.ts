// The rules on what the machine has and what bionic needs of it. Those on whether the install is in order stand in `health-rules.ts`.
import { chooses, refuses } from "../../core/rule.ts";
import type { Digest } from "../../core/text/digest.ts";
import { type InstalledPlugin, missingPlugin, otherCopies, removalOf } from "./dependencies.ts";
import { healthRules } from "./health-rules.ts";
import { digestOfTopicAndWord, offersOn, settingsToTakeOut } from "./offers.ts";
import { exportStays, folderNotOurs, removalOn } from "./removal-offers.ts";
import { machineChangeIsAsked } from "./shown.ts";
import { changedFunction, noText, readOnly, unpairedMark } from "./text-files.ts";

// ---- what setup offers

export const setupOffers = chooses({
  name: "setup-offers",
  decides: "What setup offers on a machine: what is missing there or is not known to be there, and nothing that is done or that the principal must settle first.",
  appliesTo: "tool",
  decide: offersOn,
});

/** An item named in a call, and those there are on this machine. */
interface NamedItem {
  readonly for: "setup" | "removal";
  readonly item: string;
  readonly items: readonly string[];
}
export const setupItemIsKnown = refuses({
  name: "setup-item-is-known",
  decides: "Setup and the removal do an item only where it is one of this machine's: a name that is none would read as a machine with nothing left to do.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ for: job, item, items }: NamedItem): { readonly job: NamedItem["for"]; readonly item: string; readonly items: readonly string[] } | null =>
    items.includes(item) ? null : { job, item, items },
});

// ---- the plugins

export const pluginListCanBeRead = refuses({
  name: "plugin-list-can-be-read",
  decides: "No plugin is switched on, uninstalled or taken off while Claude Code's list of plugins cannot be read.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ item, plugins }: { readonly item: string; readonly plugins: readonly InstalledPlugin[] | null }): { readonly item: string } | null => (plugins === null ? { item } : null),
});

export const missingPluginComesBackWithBionic = refuses({
  name: "missing-plugin-comes-back-with-bionic",
  decides: "A plugin bionic declares and that is not there comes back by installing bionic again, and not by itself, which would make it the principal's own.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: missingPlugin,
});

export const copiesOfOthersAreNotChosenBetween = refuses({
  name: "copies-of-others-are-not-chosen-between",
  decides: "Of the copies of one plugin setup uninstalls those of other catalogs where bionic's own is there. Where none is bionic's, the choice is the principal's.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ plugin, ids }: { readonly plugin: string; readonly ids: readonly string[] }): { readonly plugin: string; readonly ids: readonly string[] } | null =>
    otherCopies(ids) === null ? { plugin, ids } : null,
});

// ---- the principal's text files

export const changedFileIsText = refuses({
  name: "changed-file-is-text",
  decides: "bionic reads and writes only a file of text, or a link to one: anything else at the path is left, and nothing is put in its place.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: noText,
});

export const marksPairUp = refuses({
  name: "marks-pair-up",
  decides: "Nothing is written to a file or taken out of it where bionic's two marks do not stand there once each and in their order: which lines are bionic's cannot be told.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: unpairedMark,
});

export const readOnlyFileStays = refuses({
  name: "read-only-file-stays",
  decides: "A file the principal made read-only is not written, though the folder it is in would allow it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: readOnly,
});

export const changedFunctionStays = refuses({
  name: "changed-function-stays",
  decides: "The function in the shell's start file is written over only where it is one bionic wrote, and taken out only where no line between the marks is the principal's.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: changedFunction,
});

export const earlierExportGoesAlone = refuses({
  name: "earlier-export-goes-alone",
  decides: "The export an earlier version put in the shell's start file is taken out only where it stands as it was written and the file is sound without it: lines of the principal's may have grown round it.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: exportStays,
});

export const fileIsAsItWasShown = refuses({
  name: "file-is-as-it-was-shown",
  decides: "A yes is to the text that was shown: where the file has changed since, nothing is written.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ path, shown, now }: { readonly path: string; readonly shown: Digest; readonly now: Digest }): { readonly path: string } | null => (shown === now ? null : { path }),
});

const START_FILES: ReadonlyMap<string, string> = new Map([["zsh", ".zshrc"], ["bash", ".bashrc"]]);
const startFileOf = (shell: string | null): string | null => START_FILES.get(/\/([^/]+)$/.exec(shell ?? "")?.[1] ?? "") ?? null;
export const shellStartFile = chooses({
  name: "shell-start-file",
  decides: "Which file of the principal's home their shell reads as it starts, for zsh and for bash.",
  appliesTo: "tool",
  decide: startFileOf,
});
export const shellStartFileIsKnown = refuses({
  name: "shell-start-file-is-known",
  decides: "The function is written for zsh and bash alone: where another shell keeps its own is not guessed at.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ shell }: { readonly shell: string | null }): { readonly shell: string } | null => (startFileOf(shell) === null ? { shell: shell ?? "" } : null),
});

// ---- Claude Code's settings

export const claudeSettingsCanBeRead = refuses({
  name: "claude-settings-can-be-read",
  decides: "Claude Code's settings are written only where the file that is there can be read, so that nothing of the principal's in it is lost.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ path, read }: { readonly path: string; readonly read: boolean }): { readonly path: string } | null => (read ? null : { path }),
});

const settingsTakenOut = chooses({
  name: "settings-taken-out",
  decides: "What of Claude Code's settings goes with bionic: the names it set for every session, and the permission mode while it is the one setup offers.",
  appliesTo: "tool",
  decide: settingsToTakeOut,
});

// ---- the notifications

export const notificationsHaveATopic = refuses({
  name: "notifications-have-a-topic",
  decides: "Notifications are set up only where the topic they go to stands in a file of the principal's: bionic makes up none and keeps none.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ topicFile, topicName, topic }: { readonly topicFile: string; readonly topicName: string; readonly topic: Digest | null }): { readonly topicFile: string; readonly topicName: string } | null =>
    topic === null ? { topicFile, topicName } : null,
});

export const typedWordIsTheOneSent = refuses({
  name: "typed-word-is-the-one-sent",
  decides: "Notifications count as read by a person only when the word of the last test message is typed back.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ topicName, topic, asked, typed }: { readonly topicName: string; readonly topic: string; readonly asked: Digest; readonly typed: string }): { readonly topicName: string } | null =>
    digestOfTopicAndWord(topic, typed) === asked ? null : { topicName },
});

// ---- taking bionic off

const toolTakenOff = chooses({
  name: "tool-taken-off",
  decides: "What becomes of each plugin and program when bionic is taken off: one bionic is shown to have put there is offered, one that others share stays, and any other is named with what takes it off.",
  appliesTo: "tool",
  decide: removalOf,
});

export const removalOffers = chooses({
  name: "removal-offers",
  decides: "What is taken off a machine with bionic: what bionic is shown to have put there, and nothing that is the principal's, that others share or that the principal must settle first.",
  appliesTo: "tool",
  decide: removalOn,
});

export const onlyOwnFoldersGo = refuses({
  name: "only-own-folders-go",
  decides: "No folder is removed but one that is proved to be bionic's by where it stands: a link in its place, or one nobody can look at, is left.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: folderNotOurs,
});

/** Those on setup, on the removal and on the files both write. */
export const setupRules = [
  setupOffers, setupItemIsKnown,
  pluginListCanBeRead, missingPluginComesBackWithBionic, copiesOfOthersAreNotChosenBetween,
  changedFileIsText, marksPairUp, readOnlyFileStays, changedFunctionStays, earlierExportGoesAlone, fileIsAsItWasShown,
  shellStartFile, shellStartFileIsKnown, claudeSettingsCanBeRead, settingsTakenOut,
  notificationsHaveATopic, typedWordIsTheOneSent,
  toolTakenOff,
  machineChangeIsAsked,
] as const;

/** Those on what goes with bionic, each item by the rules on its own kind. */
export const removalRules = [removalOffers, onlyOwnFoldersGo] as const;

export const rules = [...setupRules, ...healthRules, ...removalRules] as const;
