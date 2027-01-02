// What setup's tools say, beside what a rule says.
import type { DependencyName } from "../../domain/install/dependencies.ts";
import type { ShownChanges } from "../../domain/install/shown.ts";
import type { SetupOffer } from "../../domain/install/types.ts";
import { changeLines } from "../machine-changes.ts";
import type { Wordings } from "../wording.ts";
import { type Facts as OfNotifications, wordings as notifications } from "./monitor.ts";

export type Facts = {
  readonly "setup-version": { readonly version: string; readonly folder: string };
  readonly "setup-version-no-folder": { readonly name: string };
  /** A folder whose files setup looks at is not known. */
  readonly "setup-no-folder": { readonly name: string };
  /** bionic's own settings of the machine are there and cannot be read. */
  readonly "setup-settings-unread": { readonly fault: string };

  /** Every item with how it stands, the two lists side by side. */
  readonly "setup-items": { readonly items: readonly string[]; readonly states: readonly SetupOffer["state"][] };
  readonly "setup-item-to-do": { readonly item: string; readonly state: "to-do" | "not-known" } & ShownChanges;
  /** What the list ends with. `isReady`: nothing is left and nothing is too old. */
  readonly "setup-listed": { readonly toDo: number; readonly isReady: boolean };
  readonly "setup-earlier-folders": { readonly folders: readonly string[] };
  readonly "setup-earlier-not-known": { readonly folders: readonly string[] };

  readonly "setup-item-done-before": { readonly item: string };
  readonly "setup-item-written": { readonly item: string; readonly files: readonly string[] };
  readonly "setup-item-not-written": {
    readonly item: string;
    readonly path: string;
    readonly why: "not-settings" | "not-clear" | "outside" | "changed" | "unwritten" | "no-layout";
    readonly answer: string;
  };
  readonly "setup-command-to-type": { readonly item: string; readonly command: string; readonly more: boolean };

  readonly "setup-test-text": { readonly word: string };
  readonly "setup-test-sent": { readonly topicFile: string; readonly topicName: string };
  readonly "setup-test-not-sent": OfNotifications["notification-did-not-go"];
  readonly "setup-notify-not-kept": { readonly fault: string };
  readonly "setup-no-word-was-sent": {};
  readonly "setup-word-is-for-notify": { readonly item: string };
  readonly "setup-notify-confirmed": { readonly topicFile: string; readonly topicName: string };

  readonly "setup-dependency": { readonly name: string; readonly is: "there" | "not-there" | "not-known" | "waits" };

  /** What is in order, by name, and how many lines there are of each other state. */
  readonly "doctor-found": { readonly good: readonly string[]; readonly broken: number; readonly notKnown: number; readonly noted: number };
  readonly "doctor-newer": { readonly commands: readonly string[] };
};

/** What each extra is, for a choice nobody has to make. */
const WHY: Partial<Readonly<Record<DependencyName | "environment" | "claude-proxy" | "permission-mode" | "working-principles" | "notify", string>>> = {
  "ccstatusline": "a status line in Claude Code that shows the model, how full the context is and what the session costs",
  "notebooklm": "a command-line client for Google NotebookLM, for research over sources",
  "context7": "up-to-date documentation of libraries, fetched inside a session as it is needed",
  "@pencil.dev/cli": "the command line of the design tool Pencil, which turns design files into code",
  "@playwright/cli": "the browser driver bionic checks a page with. Without it those checks are skipped",
  "chrome-devtools": "the browser server for a deeper look at a page: Lighthouse, traces and profiles",
  "motion": "an animation library kept in pnpm's store, so that design work does not stop to fetch it",
  "impeccable": "the design skills bionic's pages use for work on a page. Without them that work runs on defaults",
  "humanizer": "a skill that rewrites text that reads as if a model wrote it",
  "document-skills": "skills that read and write Word, Excel, PowerPoint and PDF files",
  "example-skills": "Anthropic's own example skills: art, canvas design, brand guidelines and more",
  "environment": "what bionic needs every session to start with",
  "claude-proxy": "a shell function that keeps the mode without permission prompts among those you can switch to. A session still starts in your own mode. In a checkout of bionic it runs that checkout's plugin instead of the installed one",
  "permission-mode": "the permission mode every session starts in",
  "working-principles": "seven short rules for how a session works. One of them, “Decide what is yours”, lets an agent make a call it can take back without asking you first",
  "notify": "a message on your phone when a run waits for you",
};
const named = (item: string): string => item.slice(item.indexOf(":") + 1);
function why(item: string): string {
  const said = Object.entries(WHY).find(([name]) => name === named(item))?.[1];
  return said === undefined ? "" : `: ${said}`;
}

const STATES = { "done": "done", "to-do": "to do", "not-known": "not known to be there", "stopped": "waits for you" } as const satisfies Readonly<Record<SetupOffer["state"], string>>;
/** When what was written counts. */
const COUNTS_FROM = (item: string): string => (item === "claude-proxy" ? "a new shell has it" : "a new session has it");

const NOT_WRITTEN: { readonly [Why in Facts["setup-item-not-written"]["why"]]: (path: string, answer: string) => string } = {
  "not-settings": (path) => `what stands in ${path} cannot be read as settings, or another value stands where this one belongs. Mend the file and try again`,
  "not-clear": (path) => `what of ${path} is bionic's can no longer be told. Look at the file and try again`,
  "outside": (path) => `${path} leads out of your home and out of Claude Code's folder, and setup writes nowhere else. Make the change there yourself`,
  "changed": (path) => `${path} changed while it was being written. Try again`,
  "unwritten": (path, answer) => `${path} could not be written (${answer}). Mend that and try again`,
  "no-layout": () => "the plugin's own layout of the status line is not there. Install bionic again",
};
const IS = {
  "there": "is there", "not-there": "is not there. Ask this tool for its installation to get the command",
  "not-known": "may be there or not: what would say it gave no answer. Ask this tool for its installation to get the command",
  "waits": "cannot be set up yet",
} as const satisfies Readonly<Record<Facts["setup-dependency"]["is"], string>>;

export const wordings: Wordings<Facts> = {
  "setup-version": ({ version, folder }) => `bionic ${version}. This session runs it, from ${folder}.`,
  "setup-version-no-folder": ({ name }) => `bionic: which version runs in this session is not known, because ${name} holds no whole path in its environment.`,
  "setup-no-folder": ({ name }) => `bionic: nothing was looked at and nothing was done, because ${name} holds no whole path in this session's environment.`,
  "setup-settings-unread": ({ fault }) => `bionic: nothing was done, because bionic's own settings of this machine cannot be read: ${fault}. Mend that file, or move it away to begin with none.`,

  "setup-items": ({ items, states }) => `bionic: the items of setup on this machine.\n${items.map((item, at) => `  ${item}: ${STATES[states[at] ?? "not-known"]}`).join("\n")}`,
  "setup-item-to-do": ({ item, state, ...changes }) =>
    `${item}${why(item)}.${state === "not-known" ? " Whether it is there already could not be found out." : ""}\n${changeLines(changes).map((line) => `  ${line}`).join("\n")}`,
  "setup-listed": ({ toDo, isReady }) =>
    `bionic: ${isReady ? "nothing is left to do. This machine is set up." : toDo === 0 ? "setup itself has nothing to do. What is said above is yours to settle." : `nothing was changed. ${toDo === 1 ? "The item above is" : `Each of the ${toDo} items above is`} done once setup is asked for it by its name and you say yes.`}`,
  "setup-earlier-folders": ({ folders }) =>
    `bionic: an earlier version of bionic left ${folders.length === 1 ? "this folder" : "these folders"}: ${folders.join(", ")}. This version does not use them and removes none. Once none of that version's runs is open any more you can delete them. Look into the one named logs first, for other programs may write there too.`,
  "setup-earlier-not-known": ({ folders }) => `bionic: whether an earlier version of bionic left anything in ${folders.join(" or in ")} is not known, because nobody could read what is there.`,

  "setup-item-done-before": ({ item }) => `bionic: ${item} is set up already, so nothing was changed.`,
  "setup-item-written": ({ item, files }) => `bionic: ${item} is set up. Written: ${files.join(", ")}. From now on ${COUNTS_FROM(item)}.`,
  "setup-item-not-written": ({ item, path, why: because, answer }) => `bionic: ${item} was not set up, because ${NOT_WRITTEN[because](path, answer)}.`,
  "setup-command-to-type": ({ item, command, more }) =>
    `bionic: for ${item} type this through the shell tool, where it is judged like any other command:\n  ${command}\nbionic did not start it.${more ? ` Once it has run, ask setup for ${item} again: the rest is written then.` : ""} A plugin counts after /reload-plugins or in a new session.`,

  "setup-test-text": ({ word }) => `bionic setup: the run can reach you here once you type this back in the session. The word: ${word}`,
  "setup-test-sent": ({ topicFile, topicName }) =>
    `bionic: one test notification was sent to the topic that ${topicName} names in ${topicFile}. It counts as read by you once you type back the word it carries: ask setup for notify again, with that word.`,
  "setup-test-not-sent": (facts) => `bionic: the test notification did not go, because ${notifications["notification-did-not-go"](facts)}. Nothing counts as read by you yet. Mend that and ask setup for notify again.`,
  "setup-notify-not-kept": ({ fault }) => `bionic: notifications stay as they were, because that could not be kept: ${fault}.`,
  "setup-no-word-was-sent": () => "bionic: no test notification waits for its word. Ask setup for notify without a word, and one is sent.",
  "setup-word-is-for-notify": ({ item }) => `bionic: nothing was done, because a word goes only with the item notify, and this call names ${item}.`,
  "setup-notify-confirmed": ({ topicFile, topicName }) => `bionic: notifications are set up. You read the topic that ${topicName} names in ${topicFile}, so a run can reach you there.`,

  "setup-dependency": ({ name, is }) => `bionic: ${name} ${IS[is]}.`,

  "doctor-found": ({ good, broken, notKnown, noted }) =>
    `bionic: ${broken === 0 ? "nothing is wrong" : broken === 1 ? "one thing is wrong, and it comes first" : `${broken} things are wrong, and they come first`}. ${notKnown} could not be found out, and ${noted} ${noted === 1 ? "is" : "are"} only worth knowing. In order: ${good.length === 0 ? "nothing" : good.join(", ")}.`,
  "doctor-newer": ({ commands }) => `bionic: whether a program has a later version only its own manager can say, and bionic starts none. Type ${commands.length === 1 ? "this" : "these"}, which change nothing:\n${commands.map((one) => `  ${one}`).join("\n")}`,
};
