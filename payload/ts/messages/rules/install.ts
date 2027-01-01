// What the rules of `domain/install/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/install/rules.ts";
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

const lines = ({ path, from, to }: { readonly path: string; readonly from: number; readonly to: number }): string => `lines ${from} to ${to} of ${path}`;

export const wordings: Wordings<Facts> = {
  "setup-item-is-known": ({ job, item, items }) =>
    `bionic: ${JOB[job]} has no item “${item}” on this machine, so nothing was done. ${items.length === 0 ? "It has none at all." : `It has: ${items.join(", ")}.`}`,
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
  "file-is-as-it-was-shown": ({ path }) => `bionic: ${path} has changed since its new text was shown to you, so nothing was written to it. Look at it again and say yes to what it would be now.`,
  "shell-start-file-is-known": ({ shell }) =>
    `bionic: ${shell === "" ? "which shell you use is not known, since SHELL is not set" : `your shell is ${shell}`}, and the function is written only for zsh and bash, so no file was changed.`,
  "claude-settings-can-be-read": ({ path }) => `bionic: nothing was written to ${path}, because what stands there cannot be read as settings. Mend the file and try again.`,
  "notifications-have-a-topic": ({ topicFile, topicName }) =>
    `bionic: notifications were not set up, because ${topicFile} holds no topic that can be used. Write a line “${topicName}=<your topic>” into it. Whoever knows the topic can read what is sent, so choose one that nobody guesses.`,
  "typed-word-is-the-one-sent": ({ topicName }) =>
    `bionic: that is not the word of the last test notification, so notifications do not count as read by you. Look at the topic that ${topicName} names, type the word of the newest message, or have another one sent.`,
};
