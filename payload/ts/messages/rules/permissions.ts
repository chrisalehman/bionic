// What the rules of `domain/permissions/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/permissions/rules.ts";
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

export const wordings: Wordings<Facts> = {
  "no-tool-without-caller": (facts) => `bionic: ${facts.tool} did nothing, because ${withoutCaller(facts)}`,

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
};
