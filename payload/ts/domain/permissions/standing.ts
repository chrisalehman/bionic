// A permission the principal gives beforehand: what it may be of, which command it covers, and how it is taken back. A command names none:
// the guardrail finds the permission by the action and the thing it is done to.
import { isCovered } from "../../core/mask.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { endNumber } from "../../core/text/numbers.ts";
import { type ChangeResult, notKept } from "../../formats/change.ts";
import type { CommandsRun } from "../shell-command/types.ts";
import { ACTION_TABLE, type FoundAction } from "./actions.ts";
import type { Hidden, ProjectAction } from "./hidden-actions.ts";
import type { StandingPermission } from "./types.ts";

// ---- which command one covers

/**
 * The one thing an action is done to, in the words of its command, with the commit of a merge and the branch of a push that names none.
 * Null where nobody could say that it is one thing: no command alone does it, it may send more than it names, or a secret in it is
 * covered, which would stand for any other.
 */
function thingOf({ command, notes }: FoundAction): string | null {
  if (command === "" || isCovered(command) || notes.includes("may-send-more")) return null;
  return [command, ...notes.flatMap((note) => (/^(?:at|on):/.test(note) ? [note.replace(":", " ")] : []))].join(" ");
}

/**
 * A command that is one action and nothing beside it: no other command before, after, round or in it, no program that starts it, no
 * value set for it, no file it writes as well, and it runs in the project's own folder. Any of these would change what was permitted.
 */
function standsAlone({ commands, unread }: CommandsRun, root: string): boolean {
  const [one, ...others] = commands;
  if (one === undefined || others.length > 0 || unread.length > 0) return false;
  const { command: { assignments, prefixes, redirections, runs, negated, end, inside }, where, here } = one;
  return here && where.meant === root && assignments.length === 0 && prefixes.length === 0 && redirections.every(({ does }) => does === "join-descriptor")
    && runs === null && !negated && end !== "background" && inside === null;
}

interface Covering {
  /** Those that stand. */
  readonly permissions: readonly StandingPermission[];
  readonly actions: readonly FoundAction[];
  readonly unread: Hidden | null;
  readonly misstated: string | null;
  readonly run: CommandsRun;
  /** The project's folder. */
  readonly root: string;
}
export const standingPermissionCovers = chooses({
  name: "standing-permission-covers",
  decides: "A permission given beforehand covers a command that does that one action to that one thing, alone and from the project's folder. Of two that cover it the one with the lower number decides.",
  appliesTo: "shell-command",
  decide: ({ permissions, actions, unread, misstated, run, root }: Covering): StandingPermission | null => {
    const [action, ...others] = actions;
    if (action === undefined || others.length > 0 || unread !== null || misstated !== null || (action.merge !== null && action.merge.commit === null) || !standsAlone(run, root)) return null;
    const thing = thingOf(action);
    return permissions.filter((one) => one.action === action.name && one.object === thing).toSorted((a, b) => endNumber(a.permission) - endNumber(b.permission))[0] ?? null;
  },
});

type NotRecorded = { readonly permission: string; readonly fault: string };
export const permittedActionIsRecordedFirst = refuses({
  name: "permitted-action-is-recorded-first",
  decides: "An action that goes on by a permission given beforehand is recorded before it runs. Where it cannot be, it does not run.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [],
  decide: ({ permission, change }: { readonly permission: StandingPermission | null; readonly change: ChangeResult | null }): NotRecorded | null => {
    const fault = change === null ? null : notKept(change);
    return permission === null || fault === null ? null : { permission: permission.permission, fault };
  },
});

// ---- what may be permitted

type NotListed = { readonly action: string; readonly listed: readonly string[] };
export const permittedActionIsListed = refuses({
  name: "permitted-action-is-listed",
  decides: "Only an action that asks the principal can be permitted beforehand: one of the action table that allows it, or a command of the project's own that asks.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ action, own }: { readonly action: string; readonly own: readonly ProjectAction[] }): NotListed | null => {
    const listed = [...ACTION_TABLE.filter(({ standing }) => standing).map(({ name }) => name), ...own.filter(({ question }) => question !== null).map(({ command }) => command)];
    return listed.includes(action) ? null : { action, listed };
  },
});

/** A tab is as a further line, for a list parts what it shows by both. */
const isOverLines = (text: string): boolean => /[\r\n\t]/.test(text);
/** In characters. What is longer the permission prompt may cut, and the principal would permit what they did not see. */
const LONGEST_SHOWN = 300;
type NoOneThing = { readonly on: string; readonly because: "lines" | "filled-in" | "covered" | "too-long" };
export const permittedThingIsOne = refuses({
  name: "permitted-thing-is-one",
  decides: "What is permitted beforehand is one thing, written out on one line and short enough to be shown whole: no variable, no pattern, and no secret, which is never kept.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ action, on, text }: { readonly action: string; readonly on: string; /** The principal's words. */ readonly text: string }): NoOneThing | null => {
    const because = isOverLines(on) ? "lines" : isCovered(on) ? "covered" : /[$`*?[]/.test(on) ? "filled-in" : [action, on, text].join(" ").length >= LONGEST_SHOWN ? "too-long" : null;
    return because === null ? null : { on, because };
  },
});

export const standingWordsAreOnOneLine = refuses({
  name: "standing-words-are-on-one-line",
  decides: "What the principal gives in advance is kept in words on one line: a list shows it beside the others, and a further line would be taken for another of them.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ words }: { readonly words: string }): { readonly words: string } | null => (isOverLines(words) ? { words } : null),
});

type NotThere = { readonly number: number; readonly given: readonly string[] };
export const standingWordIsThereToWithdraw = refuses({
  name: "standing-word-is-there-to-withdraw",
  decides: "What the principal gave in advance, a ruling, a permission or an early approval, is withdrawn only where one with that number stands.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ number, given }: { readonly number: number; readonly given: readonly number[] }): NotThere | null => (given.includes(number) ? null : { number, given: given.map(String) }),
});

export const standingRules = [standingPermissionCovers, permittedActionIsRecordedFirst, permittedActionIsListed, permittedThingIsOne, standingWordsAreOnOneLine, standingWordIsThereToWithdraw] as const;
