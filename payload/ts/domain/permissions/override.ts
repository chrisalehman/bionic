// The override: the principal's yes to one refused action, which counts once. It is known by a key, which holds what was refused and why,
// so that a yes to one refusal is none to another.
import type { RawText } from "../../core/calls.ts";
import type { Id, SessionId } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
import { asks, chooses, type ConsultedRule, type FactsShape, refuses, stableFacts, tells } from "../../core/rule.ts";
import { digestOfValue } from "../../core/text/digest.ts";
import type { ChangeResult } from "../../formats/change.ts";
import type { commandIsReadWholeToBeAsked } from "./action-rules.ts";
import type { noDestructiveDatabaseStatement } from "./database.ts";
import type { Action, Override, OverrideKey } from "./types.ts";

// ---- the key

/**
 * The key of an action's refusals, in the order they were given. Null where there is none, or where one of them may not be passed: with
 * that one left the action would still be refused.
 */
export function keyOf<Rule extends string>(refusals: readonly { readonly rule: Rule; readonly facts: FactsShape }[], rules: readonly Omit<ConsultedRule<never>, "consult">[], action: Action): OverrideKey<Rule> | null {
  const facts = refusals.flatMap((refusal) => {
    const rule = rules.find(({ name }) => name === refusal.rule);
    return rule?.override === "allowed" ? [stableFacts(rule, refusal.facts)] : [];
  });
  return facts.length === 0 || facts.length < refusals.length ? null : { rules: refusals.map(({ rule }) => rule), action, facts: digestOfValue(facts) };
}

/** A key as a record gives it back, which knows the kind of the action as a word. */
interface KeptKey extends Pick<OverrideKey<string>, "rules" | "facts"> {
  readonly action: { readonly kind: string; readonly digest: Action["digest"] };
}
const digestOfKey = ({ rules, action: { kind, digest }, facts }: KeptKey): string => digestOfValue({ rules, action: { kind, digest }, facts });
/** How much of a digest tells two refusals of one session apart. */
const SHORT = 12;
/** What a refusal calls its key, for the one who asks for the override: the first rule that refused, and the beginning of the key's digest. */
export const shortNameOf = (key: OverrideKey<string>): string => `${key.rules[0] ?? ""}.${digestOfKey(key).slice(0, SHORT)}`;
/** The key a short name is of. Null stands for a refusal that had none. */
export const keyNamed = <Rule extends string>(name: string, keys: readonly (OverrideKey<Rule> | null)[]): OverrideKey<Rule> | null => keys.find((key) => key !== null && shortNameOf(key) === name) ?? null;

// ---- which one stands

interface Standing {
  /** Those given in the session's open run, each with its use. None where the record could not be read. */
  readonly overrides: readonly Override[];
  /** Of what is refused now. Null where that may not be passed. */
  readonly key: OverrideKey<string> | null;
  readonly session: SessionId;
  /** The commit the working branch stands at. Null where there is none, or where it could not be read. */
  readonly commit: Id<"commit"> | null;
  readonly isDryRun: boolean;
}
export const overrideStands = chooses({
  name: "override-stands",
  decides: "An override counts for the refusal it was given for, in the session and at the working commit it was given at, and once. Where that cannot be read there is none, and a session that only tries something has none.",
  appliesTo: "shell-command",
  decide: ({ overrides, key, session, commit, isDryRun }: Standing): Override | null =>
    (key === null || commit === null || isDryRun ? null : overrides.find((one) => one.used === null && one.session === session && one.commit === commit && digestOfKey(one.key) === digestOfKey(key)) ?? null),
});

type NotKept = { readonly because: "used" | "failed"; readonly fault: string };
/** The use is one file, which only one call can make, and one entry of the log. */
export const overrideWaitsForItsUseToBeKept = refuses({
  name: "override-waits-for-its-use-to-be-kept",
  decides: "An override lets nothing go on until its use is kept. Where that fails, or another call was first, the refusal stands.",
  appliesTo: "shell-command", override: "never", measuredAfresh: [],
  decide: ({ changes }: { readonly changes: readonly ChangeResult[] }): NotKept | null => {
    const change = changes.find(({ gave }) => gave !== "done");
    return change === undefined ? null : change.gave === "failed" ? { because: "failed", fault: change.why } : { because: "used", fault: "" };
  },
});

// ---- asking for it

export const overrideIsOffered = tells({
  name: "override-is-offered",
  decides: "A refusal the principal may pass ends with the tool that asks them for it. A session with no run, and one that only tries something, is told of none.",
  appliesTo: "shell-command",
  decide: ({ key, hasRun, isDryRun }: { readonly key: OverrideKey<string> | null; readonly hasRun: boolean; readonly isDryRun: boolean }): { readonly key: string } | null =>
    (key === null || !hasRun || isDryRun ? null : { key: shortNameOf(key) }),
});

/** A refused action as it is put to the principal. */
interface Shown {
  /** What a yes opens. */
  readonly key: OverrideKey<string>;
  /** As it was asked. */
  readonly action: RawText;
  /** What each rule of the key said of it, in the key's order. */
  readonly refusals: readonly string[];
}
/** A yes opens every refusal of its key, so the principal is asked with each of them before them or not at all. */
const isWhole = ({ key, refusals }: Shown): boolean => refusals.length === key.rules.length;

/** In characters: about what a screen shows. */
const LONGEST_SHOWN = 2000;
/** A text as far as it is shown, cut between two words, with how many of its lines are not shown whole. */
function shownOf(text: string): { readonly shown: string; readonly cut: number } {
  if (text.length <= LONGEST_SHOWN) return { shown: text, cut: 0 };
  const from = text.slice(0, LONGEST_SHOWN + 1);
  const end = Math.max(...[...from.matchAll(/\s+/g)].map(({ index }) => index), 0);
  const shown = text.slice(0, end === 0 ? LONGEST_SHOWN : end).trimEnd();
  return { shown, cut: text.slice(shown.length).replace(/^\n/, "").split("\n").length };
}

type AskedOnce = { readonly action: string; readonly actionCut: number; readonly refusals: readonly string[]; /** Of each refusal, in the same order, as a count. */ readonly refusalsCut: readonly string[] };
export const overrideIsAsked = asks({
  name: "override-is-asked",
  decides: "The principal is asked for an override with the refused action and every refusal of it before them, each cut to about a screen with what is left out said. Their yes opens those refusals and no other.",
  appliesTo: "tool",
  decide: (one: Shown | null): AskedOnce | null => {
    if (one === null || !isWhole(one)) return null;
    const [action, refusals] = [shownOf(maskCommand(one.action)), one.refusals.map(shownOf)];
    return { action: action.shown, actionCut: action.cut, refusals: refusals.map(({ shown }) => shown), refusalsCut: refusals.map(({ cut }) => String(cut)) };
  },
});

type NotAsked = { readonly name: string; readonly because: "not-shown" | "no-commit" };
export const noOverrideOfWhatCannotBeShown = refuses({
  name: "no-override-of-what-cannot-be-shown",
  decides: "The principal is asked for no override where the refused action or one of its refusals cannot be shown to them, or where the working branch has no commit for it to hold at.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ name, shown, commit }: { /** The key's, as the call gave it. */ readonly name: string; readonly shown: Shown | null; readonly commit: Id<"commit"> | null }): NotAsked | null =>
    shown === null || !isWhole(shown) ? { name, because: "not-shown" } : commit === null ? { name, because: "no-commit" } : null,
});

// ---- what it does not open

/** What these refuse is not understood, so the principal sees the command once more before it runs. */
const UNDERSTOOD_BY_NOBODY: readonly string[] = ["command-is-read-whole-to-be-asked", "no-destructive-database-statement"] satisfies readonly [(typeof commandIsReadWholeToBeAsked)["name"], (typeof noDestructiveDatabaseStatement)["name"]];
export const openedRefusalStillAsks = asks({
  name: "opened-refusal-still-asks",
  decides: "An override opens a refusal and never the permission prompt: a command that was not read whole, or that was refused for that or for what it does to a database, still asks before it runs.",
  appliesTo: "shell-command",
  decide: ({ opened, readWhole }: { /** The rules whose refusals an override opened for this command. */ readonly opened: readonly string[]; readonly readWhole: boolean }): { readonly opened: readonly string[] } | null =>
    opened.length > 0 && (!readWhole || opened.some((rule) => UNDERSTOOD_BY_NOBODY.includes(rule))) ? { opened } : null,
});

export const overrideRules = [overrideStands, overrideWaitsForItsUseToBeKept, overrideIsOffered, overrideIsAsked, noOverrideOfWhatCannotBeShown, openedRefusalStillAsks] as const;
