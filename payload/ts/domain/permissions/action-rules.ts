// The rules on an action that is not free: who may do it, and when the principal is asked. An agent's never goes to the principal, and
// the principal is asked only about what was read whole.
import { asks, refuses } from "../../core/rule.ts";
import type { AskedCommand, ConfigurationFault } from "../../formats/documents/configuration.ts";
import type { FoundAction } from "./actions.ts";
import type { Hidden } from "./hidden-actions.ts";

/** Whether the question stands: the principal may switch it off, and a file that says so without their yes to it changes nothing. */
type Prompt = "on" | "off" | "off-unconfirmed";

/** A shell command, with what it does that is not free. */
interface ActionsOfCommand {
  readonly actions: readonly FoundAction[];
  readonly isAgent: boolean;
  readonly prompt: Prompt;
  /** What a part nobody can read may hide. */
  readonly unread: Hidden | null;
  readonly misstated: string | null;
  /** The pull request this run opened, by each name a command may give it, with the commit it was last pushed at. */
  readonly published: { readonly request: readonly string[]; readonly commit: string } | null;
  /** What the run's close-out does at the code host once its pull request is merged, since one yes covers it. */
  readonly thenReleases: string | null;
}

const isForPrincipal = ({ needs }: FoundAction): boolean => needs === "the-principal";

/** Each action with the command that does it, its notes with a blank between two, and the project's own question, all in one order. */
type Asked = { readonly actions: readonly string[]; readonly commands: readonly string[]; readonly notes: readonly string[]; readonly questions: readonly string[]; readonly thenReleases: string; readonly isOffUnconfirmed: boolean };
export const actionsAsked = asks({
  name: "actions-asked",
  decides: "A command that does something of the action table runs only on the principal's yes, which covers that one call and every such action in it.",
  appliesTo: "shell-command",
  decide: ({ actions, isAgent, prompt, thenReleases }: Pick<ActionsOfCommand, "actions" | "isAgent" | "prompt" | "thenReleases">): Asked | null => {
    const all = actions.filter(isForPrincipal);
    if (isAgent || prompt === "off" || all.length === 0) return null;
    return {
      actions: all.map(({ name }) => name), commands: all.map(({ command }) => command), notes: all.map(({ notes }) => notes.join(" ")), questions: all.map(({ question }) => question),
      thenReleases: all.some(({ merge }) => merge !== null) ? (thenReleases ?? "") : "", isOffUnconfirmed: prompt === "off-unconfirmed",
    };
  },
});

type NotRead = { readonly why: Hidden["why"]; readonly named: string };
export const commandIsReadWholeToBeAsked = refuses({
  name: "command-is-read-whole-to-be-asked",
  decides: "A command with a part nobody can read does not run where that part may hold an action of the action table, since nobody could say what a yes to it allows.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: ({ unread, isAgent, prompt }: Pick<ActionsOfCommand, "unread" | "isAgent" | "prompt">): NotRead | null => (unread === null || (prompt === "off" && !isAgent) ? null : { ...unread }),
});

type NoAgents = { readonly asks: readonly string[]; readonly orchestrators: readonly string[] };
export const agentLeavesItToTheOrchestrator = refuses({
  name: "agent-leaves-it-to-the-orchestrator",
  decides: "An agent does nothing at the code host and nothing of the action table: the orchestrator does it, and asks the principal where that is needed.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: ({ actions, isAgent }: Pick<ActionsOfCommand, "actions" | "isAgent">): NoAgents | null =>
    (!isAgent || actions.length === 0 ? null : { asks: actions.filter(isForPrincipal).map(({ name }) => name), orchestrators: actions.filter((one) => !isForPrincipal(one)).map(({ name }) => name) }),
});

type NoCommit = { readonly request: string; readonly command: string; readonly commit: string };
export const mergeNamesItsCommit = refuses({
  name: "merge-names-its-commit",
  decides: "A merge at the code host names the one commit it merges and does not wait for a later one, since a yes covers one commit.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: ({ actions, isAgent, prompt, published }: Pick<ActionsOfCommand, "actions" | "isAgent" | "prompt" | "published">): NoCommit | null => {
    const merge = isAgent || prompt === "off" ? undefined : actions.find((one) => one.merge !== null && one.merge.commit === null)?.merge;
    if (merge === undefined || merge === null) return null;
    const request = merge.request ?? "";
    return { request, command: merge.command, commit: published?.request.includes(request) === true ? published.commit : "" };
  },
});

type Misstated = { readonly command: string };
export const noMisstatedAskedCommand = refuses({
  name: "no-misstated-asked-command",
  decides: "A command of the project's own that the configuration lists without a class or a question does not run, since it was meant to ask and nobody can say what.",
  appliesTo: "shell-command", override: "allowed", measuredAfresh: [],
  decide: ({ misstated }: Pick<ActionsOfCommand, "misstated">): Misstated | null => (misstated === null ? null : { command: misstated }),
});

// ---- the settings of the table, written with a tool for files

interface PermissionSettings {
  /** Whether the principal is asked. Before the write it is what holds: a switch nobody said yes to has not been thrown. */
  readonly asks: boolean;
  readonly commands: readonly AskedCommand[];
}
/** A file write to the configuration file, with what it says of the action table before and after. */
interface SettingsWritten {
  readonly before: PermissionSettings;
  readonly after: PermissionSettings;
  /** Of the file as it would be. */
  readonly faults: readonly ConfigurationFault[];
  readonly isAgent: boolean;
  readonly prompt: Prompt;
}
const rowsOf = ({ commands }: PermissionSettings): readonly string[] => commands.map(({ command, class: why, question }) => `${command} | ${why} | ${question}`);
const isChanged = ({ before, after }: Pick<SettingsWritten, "before" | "after">): boolean => before.asks !== after.asks || rowsOf(before).join("\n") !== rowsOf(after).join("\n");

/** An override was never given for it: the file is mended by the same write. */
export const noMisstatedAskedCommandWritten = refuses({
  name: "no-misstated-asked-command-written",
  decides: "No write leaves the configuration with a command that is to ask and has no class or no question.",
  appliesTo: "file-write", override: "never", measuredAfresh: [],
  decide: ({ faults }: Pick<SettingsWritten, "faults">): Misstated | null => {
    const [fault] = faults.flatMap((one) => (one.how === "no-value" || one.how === "not-a-value" ? (one.key === "screen-commands" ? [one] : []) : []));
    return fault === undefined ? null : { command: fault.how === "not-a-value" ? fault.part : "" };
  },
});

type SettingsAsked = { readonly asks: boolean; readonly commands: readonly string[]; readonly isOffUnconfirmed: boolean };
export const settingsChangeAsked = asks({
  name: "settings-change-asked",
  decides: "A write that changes whether the principal is asked, or about which commands of the project, waits for the principal's yes.",
  appliesTo: "file-write",
  decide: (written: Omit<SettingsWritten, "faults">): SettingsAsked | null =>
    (written.isAgent || written.prompt === "off" || !isChanged(written) ? null : { asks: written.after.asks, commands: rowsOf(written.after), isOffUnconfirmed: written.prompt === "off-unconfirmed" }),
});

export const settingsChangeIsNoAgents = refuses({
  name: "settings-change-is-no-agents",
  decides: "No agent changes whether the principal is asked, or about what, in either direction.",
  appliesTo: "file-write", override: "never", measuredAfresh: [],
  decide: (written: Pick<SettingsWritten, "before" | "after" | "isAgent">): Readonly<Record<never, never>> | null => (written.isAgent && isChanged(written) ? {} : null),
});

export const actionRules = [
  noMisstatedAskedCommand, actionsAsked, commandIsReadWholeToBeAsked, agentLeavesItToTheOrchestrator, mergeNamesItsCommit,
  noMisstatedAskedCommandWritten, settingsChangeAsked, settingsChangeIsNoAgents,
] as const;
