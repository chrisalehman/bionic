// What the rules of `domain/install/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/install/rules.ts";
import { changeLines, folderFault } from "../machine-changes.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const NO_TEXT = {
  "link-to-nothing": "is a link to nothing. Make what it points to, or remove the link",
  "link-to-a-folder": "is a link to a folder. Point it at a file",
  "folder": "is a folder, and a file belongs there. Move the folder away",
  "no-regular-file": "is neither a file nor a link to one. Move it away",
  "no-permission": "may not be read. Give yourself permission to read it",
  "not-text": "holds bytes that are no text. Take them out, or move the file away",
} as const satisfies Readonly<Record<Facts["changed-file-is-text"]["why"], string>>;

const EXPORT_LEFT = {
  "changed": "they are not as bionic wrote them",
  "not-sound": "without them the file could no longer be read by your shell: lines of yours have grown round them",
  "not-sound-with-them-either": "the file cannot be read as it is by your shell, so what taking them out would do is not known",
  "not-asked": "your shell could not be asked whether the file is sound without them",
} as const satisfies Readonly<Record<Facts["earlier-export-goes-alone"]["why"], string>>;

const JOB = { setup: "Setup", removal: "The removal" } as const satisfies Readonly<Record<Facts["setup-item-is-known"]["job"], string>>;

/** Who brings each program up to date, and what has to be started again for it. */
const NEWER_PROGRAM = {
  "Bun": "Update Bun, exit Claude Code and start it again",
  "Claude Code": "Exit Claude Code, type “claude update” and start it again",
  "git": "Update git",
} as const satisfies Readonly<Record<Facts["program-is-new-enough"]["program"], string>>;

const UPDATE = "Type “claude plugin update bionic@bionic”, exit Claude Code and start it again";
const MENDED_COPY = {
  "repository": UPDATE,
  "not-known": UPDATE,
  "folder": "bionic is installed from a folder and runs what stands in it, so put them back in the folder, exit Claude Code and start it again",
} as const satisfies Readonly<Record<Facts["plugin-is-whole"]["from"], string>>;

/** What each item waits for, and what settles it. */
const SETTLED_BY = {
  "changed-file-is-text": "what stands at the path of its file is no file of text. Move that away, or make the link there point to a file",
  "marks-pair-up": "bionic's two marks do not stand in its file once each and in their order. Take out the marks that are too many, or put the missing one back",
  "read-only-file-stays": "its file is read-only. Make it writable if bionic may change it",
  "changed-function-stays": "the lines between bionic's marks were changed, so some of them may be yours. Take them out if none is to stay",
  "shell-start-file-is-known": "it is written only for zsh and bash, and your shell is neither",
  "claude-settings-can-be-read": "Claude Code's settings file cannot be read as settings. Mend the file",
  "plugin-list-can-be-read": "Claude Code's list of plugins could not be read. Type “claude plugin list --json” and mend what it says",
  "missing-plugin-comes-back-with-bionic": "the plugin is not installed, and bionic needs it. Type “claude plugin install bionic@bionic”: Claude Code then installs it again with bionic",
  "copies-of-others-are-not-chosen-between": "more than one copy is installed, a session loads only one of them, and none is bionic's own. Type “claude plugin uninstall” with the one you do not want",
  "notifications-have-a-topic": "no file of yours holds a topic they could go to. Choose a topic that nobody guesses and write it into one",
} as const satisfies Readonly<Record<Facts["item-waits-for-the-principal"]["by"], string>>;

/** What could not be found out, each with what may help. */
const NOT_KNOWN = {
  "plugin-list": (about) => `whether ${about} stands on Claude Code's list of plugins is not known, because the list could not be read. Type “claude plugin list --json” and mend what it says`,
  "version": (about) => `the version of ${about} is not known, because it names none that can be read`,
  "newest-version": (about) => `whether there is a later version of ${about} is not known, because its own version or the one its catalog offers could not be read. Type “claude plugin marketplace update bionic” and ask again`,
  "changes": (about) => `whether the files of ${about} changed since this session started is not known, because what stood there then was not kept`,
  "pages": (about) => `whether the pages of ${about} are as they were shipped is not known, because the plugin has no list of their digests`,
  "item": (about) => `whether ${about} is there is not known, because what would say it gave no answer`,
  "project-settings": () => "whether this project switches Claude Code's own memory on again is not known, because one of its settings files cannot be read. Mend the file",
  "project-notes": (about) => `whether Claude Code has kept notes on this project is not known, because the folder ${about} cannot be read`,
  "newer-programs": (about) => `which programs of ${about} have a later version is not known, because it gave no answer`,
} as const satisfies Readonly<Record<Facts["fact-is-known"]["what"], (about: string) => string>>;

const memoryIsOn = ({ name, settings }: Facts["memory-stays-off-in-the-project"]): readonly string[] =>
  settings === "" ? [] : [`${settings} of this project switches Claude Code's own memory on again. Set ${name} to "1" there, or take the name out.`];
const memoryHasNotes = ({ folder, notes }: Facts["memory-stays-off-in-the-project"]): readonly string[] =>
  notes === 0 ? [] : [`Claude Code has kept notes on this project, ${notes} ${notes === 1 ? "file" : "files"} in ${folder}, which come into a session unread. Move them away.`];

const lines = ({ path, from, to }: { readonly path: string; readonly from: number; readonly to: number }): string => `lines ${from} to ${to} of ${path}`;

export const wordings: Wordings<Facts> = {
  "setup-item-is-known": ({ job, item, items }) =>
    `bionic: ${JOB[job]} has no item “${item}” on this machine, so nothing was done. ${items.length === 0 ? "It has none at all." : `It has: ${items.join(", ")}.`}`,
  "machine-change-is-asked": ({ item, ...changes }) => `bionic: ${item}\n${changeLines(changes).join("\n")}`,
  "plugin-list-can-be-read": ({ item }) => `bionic: ${item} was left as it is, because Claude Code's list of plugins could not be read. Run “claude plugin list --json”, mend what it says, and try again.`,
  "missing-plugin-comes-back-with-bionic": ({ plugin, bionic }) =>
    `bionic: the plugin ${plugin} is not installed, and bionic needs it. Type “claude plugin install ${bionic}”: Claude Code then installs it again with bionic. Installed by itself it would count as yours, and would stay when bionic goes.`,
  "copies-of-others-are-not-chosen-between": ({ plugin, ids }) =>
    `bionic: the plugin ${plugin} is installed more than once (${ids.join(", ")}), a session loads only one of them, and bionic does not choose which. Type “claude plugin uninstall” with the one you do not want.`,
  "changed-file-is-text": ({ path, why }) => `bionic: ${path} was left as it is: it ${NO_TEXT[why]}, and try again.`,
  "marks-pair-up": ({ path, line }) =>
    `bionic: ${path} was left as it is, because bionic's two marks do not stand there once each and in their order, so which lines are bionic's cannot be told. Look at line ${line} of ${path}, take out the marks that are too many or put the missing one back, and try again.`,
  "read-only-file-stays": ({ path }) => `bionic: ${path} is read-only, so nothing was written to it. Type “chmod u+w ${path}” if bionic may change it, and try again.`,
  "changed-function-stays": (facts) =>
    `bionic: ${lines(facts)} were left as they are: they are not as bionic wrote them, so some of them may be yours. Take out what stands between the two marks, and the marks, if none of it is to stay, and try again.`,
  "earlier-export-goes-alone": (facts) =>
    `bionic: ${lines(facts)}, which an earlier version of bionic put there, were left as they are: ${EXPORT_LEFT[facts.why]}. Take them out by hand. They are needed no more.`,
  "only-own-folders-go": (facts) => `bionic: ${folderFault(facts)}. Look at what stands there, and move it away if it is yours.`,
  "file-is-as-it-was-shown": ({ path }) => `bionic: ${path} has changed since its new text was shown to you, so nothing was written to it. Look at it again and say yes to what it would be now.`,
  "shell-start-file-is-known": ({ shell }) =>
    `bionic: ${shell === "" ? "which shell you use is not known, since SHELL is not set" : `your shell is ${shell}`}, and the function is written only for zsh and bash, so no file was changed.`,
  "claude-settings-can-be-read": ({ path }) => `bionic: nothing was written to ${path}, because what stands there cannot be read as settings. Mend the file and try again.`,
  "notifications-have-a-topic": ({ topicFile, topicName }) =>
    `bionic: notifications were not set up, because ${topicFile} holds no topic that can be used. Write a line “${topicName}=<your topic>” into it. Whoever knows the topic can read what is sent, so choose one that nobody guesses.`,
  "typed-word-is-the-one-sent": ({ topicName }) =>
    `bionic: that is not the word of the last test notification, so notifications do not count as read by you. Look at the topic that ${topicName} names, type the word of the newest message, or have another one sent.`,

  "program-is-new-enough": ({ program, found, needed }) => `bionic: this is ${program} ${found}, and bionic needs ${needed} or later. ${NEWER_PROGRAM[program]}.`,
  "plugin-is-of-a-tried-version": ({ id, found, from, before }) =>
    `bionic: the plugin ${id} is of version ${found}, and bionic was tried with the versions from ${from} on that come before ${before}. Type “claude plugin update ${id}”, exit Claude Code and start it again.`,
  "bionic-is-on-the-plugin-list": ({ bionic, is }) =>
    `bionic: ${is === "absent" ? "Claude Code's list of plugins does not name bionic" : "bionic is switched off on Claude Code's list of plugins"}, so a new session has none of its rules unless it is started on bionic's folder. Type “claude plugin ${is === "absent" ? "install" : "enable"} ${bionic}”.`,
  "bionic-is-up-to-date": ({ installed, offered, is }) =>
    `bionic: bionic ${installed} is installed, and ${is === "older" ? `${offered} is out. ${UPDATE}` : `its catalog offers ${offered}, which is older. There is nothing to do`}.`,
  "session-runs-the-installed-copy": ({ runs, from, installed }) =>
    `bionic: this session runs bionic ${runs} from ${from}, and the installed copy is ${installed}. Exit Claude Code and start it again to run the installed one. Nothing is wrong if you started this session on that folder yourself.`,
  "session-has-the-plugin-as-it-is": ({ files }) => `bionic: these files of the plugin have changed since this session started, and it still goes by what they held: ${files.join(", ")}. Exit Claude Code and start it again.`,
  "plugin-is-whole": ({ files, from }) => `bionic: these files of the plugin are missing or empty: ${files.join(", ")}. ${MENDED_COPY[from]}.`,
  "every-event-is-listed": ({ events, from }) =>
    `bionic: the plugin's hooks/hooks.json does not name these events, so Claude Code does not ask bionic about them and no guardrail stands there: ${events.join(", ")}. ${MENDED_COPY[from]}.`,
  "pages-are-as-shipped": ({ pages }) => `bionic: these pages of the plugin are not as they were shipped: ${pages.join(", ")}. That is no fault if you changed them. Installing bionic again brings back the pages it came with.`,
  "setup-item-is-done": ({ item }) => `bionic: ${item} is not as bionic needs it on this machine. Ask Claude for bionic's setup of “${item}”: it shows each change before you say yes.`,
  "choice-is-offered": ({ item }) => `bionic: ${item} is not set up. That is your choice and no fault. Ask Claude for bionic's setup of “${item}” if you want it.`,
  "item-waits-for-the-principal": ({ item, by }) => `bionic: setup cannot do ${item} yet: ${SETTLED_BY[by]}.`,
  "settings-hold-in-the-session": ({ names }) => `bionic: this session does not have what is written for every session under ${names.join(", ")}. Exit Claude Code and start it again. If it is so again, a settings file of this project says otherwise.`,
  "memory-stays-off-in-the-project": (facts) => `bionic: ${[...memoryIsOn(facts), ...memoryHasNotes(facts)].join(" ")}`,
  "monitor-makes-its-passes": ({ session, seconds, ended }) =>
    `bionic: nothing watches over the session ${session}: its monitor made no pass for ${seconds} seconds${ended ? ", and the process it ran in has ended" : ""}. Exit Claude Code in that session and start it again.`,
  "newer-program-is-out": ({ program, installed, newest, command }) => `bionic: ${program} ${installed} is installed, and ${newest} is out. Type “${command.join(" ")}” if you want it.`,
  "fact-is-known": ({ about, what }) => `bionic: ${NOT_KNOWN[what](about)}.`,
};
