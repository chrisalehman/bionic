// What the rules of `domain/permissions/` say.
import { together } from "../../core/text/lists.ts";
import { paragraphs } from "../../core/text/paragraphs.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/permissions/rules.ts";
import type { MayCall } from "../../domain/permissions/types.ts";
import { ACTION_CLASSES } from "../../formats/documents/configuration.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const AGAIN = "Call it again.";
function withoutCaller({ because, fault }: Facts["no-tool-without-caller"]): string {
  switch (because) {
    case "not-told-of": return `bionic was not told of this call before it came, so who calls it is not known. ${AGAIN} If that is refused too, tell the user that the plugin's hooks do not run in this session.`;
    case "unread": return `what was kept of who calls it cannot be read. ${AGAIN}`;
    case "of-another-tool": return `what was kept under this call's id is of another tool. ${AGAIN}`;
    case "refused-before": return "this call was refused before it came. Do what that refusal says.";
    case "used-already": return `this call's id was used already, and a call is carried out once. ${AGAIN}`;
    case "not-kept": return `who calls it could not be kept (${fault}). Mend that, or tell the user of it, and call it again.`;
  }
}

/** Who may call a tool, in the words in which Claude is offered it and in which it is told that a call was not its to make. */
export const MAY_CALL: { readonly [Who in MayCall]: string } = {
  "anyone": "anyone",
  "orchestrator": "the orchestrator of the run",
  "orchestrator-or-own-agent": "the orchestrator of the run or the agent it is about",
  "orchestrator-or-any-agent": "the orchestrator of the run or an agent",
  "main-thread": "the main thread of any session",
};
const CALLED_BY: { readonly [By in Facts["tool-is-for-its-caller"]["by"]]: string } = {
  "agent": "this call is an agent's",
  "agent-not-recorded": "this call is of an agent whose start is not recorded",
  "another-session": "this session directs no open run",
  "not-known": "it cannot be told who calls",
};

/** What the principal is asked, by the action. The command that does it comes after the question. */
const QUESTIONS: Readonly<Record<string, string>> = {
  "merge": "Merge this pull request?",
  "push-to-integration-branch": "Push straight to the integration branch?",
  "rewrite-or-delete": "Rewrite or delete this at the code host, with no way back?",
  "change-code-host": "Run this? It changes something at the code host.",
  "push-tag": "Put this tag on the code host, where everyone sees it?",
  "publish": "Publish this release or package?",
  "change-protection": "Change who can see or reach this at the code host, or its secrets or settings?",
  "change-permission-settings": "Change when you are asked?",
};
/** What a note of an action says. Two of them end on a name of their own. */
const NOTES: Readonly<Record<string, string>> = { "branch-deleted": "its branch deleted", "may-send-more": "it may send more than it names", "at": "at commit", "on": "on branch" };
function noted(note: string): string {
  const [name = "", ...own] = note.split(":");
  return [NOTES[name] ?? name, ...(own.length === 0 ? [] : [own.join(":")])].join(" ");
}
function question(action: string, command: string, notes: string, own: string): string {
  const said = [...(command === "" ? [] : [command]), ...(notes === "" ? [] : notes.split(" ").map(noted))].join(", ");
  return `${own === "" ? (QUESTIONS[action] ?? "Run this?") : own}${said === "" ? "" : ` (${said})`}`;
}
const HIDES: { readonly [Why in Facts["command-is-read-whole-to-be-asked"]["why"]]: (named: string) => string } = {
  "names": (named) => `a part of it cannot be read and names “${named}”`,
  "is-fed": (named) => `${named} runs what comes to it as the command runs, which nobody can read before`,
  "is-made": () => "a shell runs what another program writes as the command runs, which nobody can read before",
};
const UNCONFIRMED = " The settings say that you are not to be asked, but no yes to that is kept, so you are asked still.";
const ROW = `\`<command> | <class> | <question>\`, with one of these as its class: ${ACTION_CLASSES.join(", ")}`;
const OWN_TERMINAL = "If you mean it, ask the user to run it from their own terminal.";

const intoStore = ({ path, access, store, isKnown }: Facts["no-command-into-protected-store"]): string =>
  `bionic: nothing was ${access === "delete" ? "removed" : "written"}, because ${isKnown ? `${path} lies in or holds the protected store` : `it cannot be told whether ${path} lies in the protected store`}, ${store}. Only bionic's own tools change what is kept there. Reading it stays open.`;
const intoMemory = ({ path }: Facts["no-command-into-memory-store"]): string =>
  `bionic: ${path} was not written, because it lies in Claude Code's memory folder and nobody who checks this run reads that. Write a judgment call into the run's \`assumptions.md\`, and put a lesson that should outlive the run to the user as a rule. Reading the folder stays open.`;
const misstated = ({ command }: Facts["no-misstated-asked-command"]): string =>
  (command === "" ? "the list `screen-commands` in .bionic/config.yaml has nothing on its one line" : `the command “${command}” in \`screen-commands\` of .bionic/config.yaml has no class or no question`);

const DESTROYS: { readonly [Does in Facts["no-destructive-database-statement"]["does"]]: string } = {
  "drops": "it holds a DROP of a part of a database",
  "truncates": "it holds a TRUNCATE, which empties a table",
  "deletes-all": "it holds a DELETE FROM with no WHERE on its line, which empties the table. Say which rows go",
  "alters-by-drop": "it holds an ALTER TABLE that drops a column or a key",
  "wipes-collection": "it drops a collection or a database, or deletes every document of a collection",
  "feeds": "it holds a DROP or a TRUNCATE that is fed to a program",
};

// ---- a permission request

type By = Facts["reserved-action-is-not-granted"]["by"];
/** Whom the asker turns to. */
const TURN_TO: { readonly [Who in By]: string } = { "orchestrator": "the user", "session": "the user", "writing-agent": "the orchestrator", "read-only-agent": "the orchestrator" };
const NOT_JUDGED: { readonly [Because in Facts["permission-request-can-be-judged"]["because"]]: (fault: string) => string } = {
  "request-not-read": (fault) => `what was asked cannot be read (${fault})`,
  "agent-not-recorded": (agent) => `it comes from the agent ${agent}, whose start is not recorded, so nothing is granted to it`,
  "record-not-read": (fault) => `what bionic keeps of this session cannot be read (${fault})`,
  "run-not-read": (fault) => `the run of this session cannot be read (${fault})`,
  "project-not-found": (folder) => `it could not be told where the project's folder ${folder} really lies`,
};
const RESERVED: { readonly [Category in Facts["reserved-action-is-not-granted"]["category"]]: string } = {
  "leaves-the-machine": "it leaves this machine",
  "credentials": "it reads or changes credentials",
  "production-infrastructure": "it acts on what runs for others",
  "billing": "it asks for or changes what costs or is billed",
};
type Granted = Pick<Facts["each-file-lies-in-the-grant"], "by" | "write" | "delete" | "more">;
function grantSaid({ write, delete: removes }: Granted): string {
  if (write.length === 0) return "Nothing is granted to you.";
  if (removes.length === 0) return `You may write ${together(write)}, and delete nothing.`;
  return write.join("\n") === removes.join("\n") ? `You may write and delete under ${together(write)}.` : `You may write under ${together(write)}, and delete under ${together(removes)}.`;
}
/** Why the request is denied, how many more parts of it are not covered, what is granted, and what to do. */
const denied = (because: string, granted: Granted, step: string): string =>
  `bionic: denied, because ${because}. ${granted.more === 0 ? "" : `${granted.more} more of what it does is not covered either. `}${grantSaid(granted)} ${granted.write.length === 0 ? `Tell ${TURN_TO[granted.by]} that you have no place to work in.` : step}`;
const askFor = (by: By, access: Facts["each-file-lies-in-the-grant"]["access"], write: readonly string[]): string =>
  (access === "write" ? `Write it under ${write[0] ?? ""} instead, or ask ${TURN_TO[by]} if it has to stand there.` : `Leave it where it is, and ask ${TURN_TO[by]} if it has to go.`);
const NOT_KNOWN: { readonly [Why in Facts["no-grant-for-what-is-not-known"]["why"]]: (part: string) => string } = {
  "never-closed": (part) => `a quotation mark or a bracket in it is never closed: ${part}`,
  "known-only-when-run": (part) => `a part of it is known only as it runs: ${part}`,
  "not-understood": (part) => `a part of it is not understood: ${part}`,
  "program-not-known": (part) => `nobody can say what this program writes and deletes: ${part}`,
  "runs-a-file": (part) => `its commands are the lines of a file: ${part}`,
  "does-more": (part) => `it may do more than read: ${part}`,
  "changes-what-runs": (part) => `it sets what runs, or where: ${part}`,
  "folder-not-known": (part) => `it cannot be told in which folder this runs: ${part}`,
  "link-may-stand-there": (part) => `a link may stand on the way to what it names: ${part}`,
  "no-command": () => "the request names no command",
  "command-too-long": (part) => `the command is too long to be read. It begins: ${part}`,
  "too-many-files": (part) => `the command names too many files to look for each. It begins: ${part}`,
  "no-file": () => "the request names no file",
  "tool-not-known": (tool) => `nobody can say what the tool ${tool} writes and deletes`,
};
const SHARED_BY: { readonly [Because in Facts["no-grant-for-shared-folders"]["because"]]: (path: string) => string } = {
  "git": (path) => `${path} is where git keeps the project, and no grant reaches into it`,
  "shared": (path) => `${path} is in a folder that every run of the project shares, and of that a grant covers only what is this run's by name`,
  "holds-the-project": (path) => `${path} is or holds the whole project`,
};
const NOT_IN_GRANT: { readonly [Because in Facts["each-file-lies-in-the-grant"]["because"]]: (path: string) => string } = {
  "outside": (path) => `${path} is outside of what is granted to you`,
  "the-folder-itself": (path) => `${path} is a folder of your grant: what is in it may go, and the folder itself stays`,
  "may-only-add": (path) => `${path} is in a place that you may only add to`,
};

// ---- a permission given beforehand, and the override

const NOT_ONE: { readonly [Because in Facts["permitted-thing-is-one"]["because"]]: string } = {
  "lines": "it is not written on one line",
  "filled-in": "it holds a variable or a pattern, so it names more than one thing",
  "covered": "it holds a secret, which is kept nowhere",
  "too-long": "with the action and the user's words it is too long to be shown whole",
};
const cutHere = (text: string, cut: number): string => (cut === 0 ? text : `${text}\n(cut here; lines not shown: ${cut})`);

export const wordings: Wordings<Facts> = {
  "no-tool-without-caller": (facts) => `bionic: ${facts.tool} did nothing, because ${withoutCaller(facts)}`,
  "tool-is-for-its-caller": ({ tool, only, by }) => `bionic: ${tool} did nothing, because only ${MAY_CALL[only]} may call it, and ${CALLED_BY[by]}.`,
  "no-yes-at-the-prompt-in-auto-mode": ({ tool, typed }) =>
    `bionic: ${tool} did nothing. It needs the user's yes, and in auto mode a yes at the permission prompt does not count: it is not known that the prompt reaches them. ${typed.length === 0
      ? "Ask the user to leave auto mode for it, and then call it again."
      : `Put the question to them again, and ask them to type exactly ${typed.length === 1 ? "this, with nothing else in the message" : "these, each as a message of its own with nothing else in it"}: ${typed.join("; ")}`}`,
  "directing-call-asks": ({ does, given }) => `bionic: Do this on your word? ${[does, ...given].join("\n")}\nIt is done once if you approve, and not at all if you decline.`,

  "actions-asked": ({ actions, commands, notes, questions, thenReleases, isOffUnconfirmed }) =>
    `bionic: ${actions.map((action, at) => question(action, commands[at] ?? "", notes[at] ?? "", questions[at] ?? "")).join(" ")}${thenReleases === "" ? "" : ` The run's close-out then ${thenReleases}.`} It runs once if you approve, and not at all if you decline.${isOffUnconfirmed ? UNCONFIRMED : ""}`,
  "command-is-read-whole-to-be-asked": ({ why, named }) =>
    `bionic: the command did not run, because ${HIDES[why](named)}. Write what it does as a plain command, with each word of it there. Text that only names it goes into a file, whose path the command is given.`,
  "agent-leaves-it-to-the-orchestrator": ({ asks, orchestrators }) =>
    `bionic: the command did not run, because ${[...(asks.length === 0 ? [] : [`this asks the user first, and an agent's command never does: ${asks.join(", ")}`]), ...(orchestrators.length === 0 ? [] : [`this is the orchestrator's alone: ${orchestrators.join(", ")}`])].join("; and ")}. If it is needed, tell the orchestrator. If the command only names it, put that text into a file and give the command its path.`,
  "merge-names-its-commit": ({ request, command, commit }) =>
    `bionic: the merge did not run, because it names no commit, or waits and may take a later one, and a yes covers one commit. Write: ${command} --match-head-commit ${commit === "" ? "<commit>" : commit}\n${commit === "" ? `Read the commit with: gh pr view ${request === "" ? "<number>" : request} --json headRefOid --jq .headRefOid` : "That is the commit this run published last."}`,
  "no-misstated-asked-command": (facts) => `bionic: the command did not run, because ${misstated(facts)}. Each is written ${ROW}. Mend it there, then run the command again.`,
  "no-misstated-asked-command-written": (facts) => `bionic: the file was not written, because ${misstated(facts)}. Each is written ${ROW}, all of them on one line with \`;\` between two.`,
  "settings-change-asked": ({ asks, commands, isOffUnconfirmed }) =>
    `bionic: Change when you are asked? You would be asked: ${asks ? "on" : "off"}. Commands of the project that ask: ${commands.length === 0 ? "none" : commands.join("; ")}. It changes if you approve, and stays as it is if you decline.${isOffUnconfirmed ? UNCONFIRMED : ""}`,
  "settings-change-is-no-agents": () => "bionic: the file was not written, because it changes when the user is asked, which is no agent's to change. Tell the orchestrator if it is needed.",

  "no-command-into-protected-store": intoStore,
  "no-write-into-protected-store": intoStore,
  "no-command-into-memory-store": intoMemory,
  "no-write-into-memory-store": intoMemory,
  "no-push-to-protected-branch": ({ branch }) => `bionic: nothing was pushed, because it names or takes in a protected branch of the code host: ${branch}. Push the run's own branch. ${OWN_TERMINAL}`,
  "no-forced-push": ({ remote }) => `bionic: nothing was pushed${remote === "" ? "" : ` to ${remote}`}, because a forced push rewrites published history and cannot be taken back from here. Push without force. ${OWN_TERMINAL}`,
  "push-is-written-out": () => "bionic: nothing was pushed, because a word of the push is known only as it runs, and it may force the push or name a protected branch. Write each word of it out.",
  "push-runs-on-its-own-branch": ({ branch, folder }) =>
    `bionic: nothing was pushed, because ${branch === "" ? `it cannot be told where the push runs${folder === "" ? "" : `, or ${folder} is not there`}` : `it runs in ${folder === "" ? "a folder" : folder} on the protected branch ${branch}`}. Push from a worktree on a branch of its own: git -C <worktree> push origin <branch>. ${OWN_TERMINAL}`,
  "no-stash-of-agents": ({ command }) => `bionic: ${command} did not run, because the repository has one stash, which the user and every agent share. Keep your work as a commit on your own branch, and tell the orchestrator if a change has to be put aside.`,
  "no-destructive-database-statement": ({ does }) => `bionic: the command did not run, because ${DESTROYS[does]}. Write a migration for it. ${OWN_TERMINAL}`,

  "permission-request-can-be-judged": ({ because, fault }) => `bionic: denied, because ${NOT_JUDGED[because](fault)}. Tell the orchestrator, or the user if you are it.`,
  "reserved-action-is-not-granted": ({ category, by }) => `bionic: denied, because ${RESERVED[category]}, and that is the user's own to permit. Do not try it again or in another way. Tell ${TURN_TO[by]} what it is needed for.`,
  "no-grant-for-bionics-own-files": ({ path, access, ...granted }) =>
    denied(`${path} ${access === "delete" ? "is or holds" : "is in"} a folder of bionic's own files, where only its own tools write`, granted, `Leave it as it is. Tell ${TURN_TO[granted.by]} if the work needs it changed.`),
  "no-grant-for-what-is-not-known": ({ why, part, ...granted }) =>
    denied(NOT_KNOWN[why](part), granted, `Do it with plain commands on files that are written out, or with the tools for files. If it cannot be done so, tell ${TURN_TO[granted.by]}.`),
  "no-grant-for-a-place-not-found": ({ path, access: _, ...granted }) => denied(`it could not be told where ${path} leads`, granted, "Name the file by its whole path, with no link and no .. on the way."),
  "no-grant-for-shared-folders": ({ path, access, because, ...granted }) => denied(SHARED_BY[because](path), granted, askFor(granted.by, access, granted.write)),
  "each-file-lies-in-the-grant": ({ path, access, because, ...granted }) => denied(NOT_IN_GRANT[because](path), granted, askFor(granted.by, access, granted.write)),

  "permitted-action-is-recorded-first": ({ permission, fault }) =>
    `bionic: the command did not run, because it goes on by permission ${permission}, and that could not be recorded (${fault}). Mend that, or tell the user of it, and run it again.`,
  "permitted-action-is-listed": ({ action, listed }) => `bionic: nothing was recorded, because “${action}” is no action that asks the user, so there is nothing to permit. These ask: ${listed.join(", ")}.`,
  "permitted-thing-is-one": ({ on, because }) => `bionic: nothing was recorded, because ${NOT_ONE[because]}: ${on}. Name one thing in the words in which the user is shown it when they are asked, with the commit of a merge.`,
  "standing-words-are-on-one-line": ({ words }) => `bionic: nothing was recorded, because the user's words are not on one line: ${words}\nGive them again with no line break and no tab in them.`,
  "standing-word-is-there-to-withdraw": ({ number, given }) => `bionic: nothing was withdrawn, because no ruling, no permission and no early approval has the number ${number}. ${given.length === 0 ? "On this run none stands." : `These stand: ${given.join(", ")}.`}`,

  "override-waits-for-its-use-to-be-kept": ({ because, fault }) =>
    `bionic: it stays refused, because ${because === "used" ? "the user's yes to it was used already" : `it could not be kept that the user's yes is used (${fault}). Mend that, or tell the user of it, and try again`}.`,
  "override-is-offered": ({ key }) => `To have it let through once, ask the user with bionic's tool override_request, key ${key}.`,
  "override-is-asked": ({ action, actionCut, refusals, refusalsCut }) =>
    `bionic: Let this through once? It was refused${refusals.length === 1 ? "" : ` for ${refusals.length} reasons, and one yes passes them all`}:\n${cutHere(action, actionCut)}\n\nWhy:\n${paragraphs(refusals.map((refusal, at) => cutHere(refusal, Number(refusalsCut[at]))))}`,
  "no-override-of-what-cannot-be-shown": ({ name, because }) =>
    `bionic: the user was not asked, because ${because === "not-shown" ? `the refusal ${name} cannot be shown to them: this session has no such refusal, or its words are gone. Try the action again, and use the key its refusal gives` : `git names no commit at which the working branch stands, and a yes to ${name} holds at one. See that the branch of the plan is there and that git answers in this repository, then ask again`}.`,
  "opened-refusal-still-asks": ({ opened }) => `bionic: Run this? The user let it past ${opened.join(", ")}, and nobody can say all that it does. It runs once if you approve, and not at all if you decline.`,
};
