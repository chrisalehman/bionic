// What Claude Code makes of an entry's answer, by the documentation's "JSON output" and the decision control of each event. An answer
// that is not as it must be is no answer. A field that is known to Claude Code and not to the stub ends the test.
import type { EventKind } from "./events.ts";
import { isObject, isText, type Members, only, parsed } from "./json.ts";

export type Decision = "none" | "allowed" | "asked" | "refused";
export interface Said {
  readonly decision: Decision;
  readonly reason: string | null;
  /** What Claude is told beside what it does. */
  readonly context: string | null;
  /** What the person is shown. */
  readonly notice: string | null;
  /** What takes the place of the call's input. */
  readonly input: Members | null;
}
export const SAID_NOTHING: Said = { decision: "none", reason: null, context: null, notice: null, input: null };

/** Every outer field of an answer. One that sets none of them but `reason` is no answer. */
const OUTER = ["continue", "stopReason", "suppressOutput", "systemMessage", "terminalSequence", "decision", "hookSpecificOutput"];
/** The events a `decision` beside the event's own fields can block. */
const BLOCKED_OUTSIDE: readonly EventKind[] = ["Stop", "SubagentStop", "UserPromptSubmit", "UserPromptExpansion"];
const BEFORE_CALL: Readonly<Record<string, Decision>> = { allow: "allowed", ask: "asked", deny: "refused" };

const CAP = 10_000;
const PREVIEW = 2_000;
/** Claude Code puts a text over its cap in a file and gives the file's place and the text's beginning. */
const capped = (text: string): string => (text.length <= CAP ? text : `[a text of ${text.length} characters, over the ${CAP} that are passed on; it begins:]\n${text.slice(0, PREVIEW)}`);

/** The fields of the event's own, and null where one is not as it must be. */
function readOwn(event: EventKind, own: unknown): Said | null {
  if (own === undefined) return SAID_NOTHING;
  if (!isObject(own) || own["hookEventName"] !== event) return null;
  const what = `an answer to ${event}`;
  if (event === "PermissionRequest") {
    only(own, ["hookEventName", "decision"], what);
    const { decision } = own;
    if (decision === undefined) return SAID_NOTHING;
    if (!isObject(decision)) return null;
    only(decision, ["behavior", "message"], what);
    const { behavior, message = null } = decision;
    if ((behavior !== "allow" && behavior !== "deny") || (message !== null && !isText(message))) return null;
    return { ...SAID_NOTHING, decision: behavior === "allow" ? "allowed" : "refused", reason: message };
  }
  const isCall = event === "PreToolUse";
  only(own, ["hookEventName", "additionalContext", ...(isCall ? ["permissionDecision", "permissionDecisionReason", "updatedInput"] : [])], what);
  const { additionalContext: context = null, permissionDecision: word, permissionDecisionReason: reason = null, updatedInput: input = null } = own;
  if (word === "defer") throw new Error(`the stub does not model "defer" in ${what}`);
  const decision = word === undefined ? "none" : isText(word) && Object.hasOwn(BEFORE_CALL, word) ? BEFORE_CALL[word] : undefined;
  if (decision === undefined || (context !== null && !isText(context)) || (reason !== null && !isText(reason)) || (input !== null && !isObject(input))) return null;
  return { decision, reason, context: context === null ? null : capped(context), notice: null, input };
}

/** What an answer's text says, and null where it is none that can be used. */
export function readAnswer(event: EventKind, text: string): Said | null {
  if (text.trim() === "") return SAID_NOTHING;
  const whole = parsed(text);
  if (!isObject(whole)) return null;
  const fields = Object.keys(whole);
  if (fields.length === 0) return SAID_NOTHING;
  if (!fields.some((name) => OUTER.includes(name))) return null;

  only(whole, ["systemMessage", "hookSpecificOutput", ...(BLOCKED_OUTSIDE.includes(event) ? ["decision", "reason"] : [])], `an answer to ${event}`);
  const own = readOwn(event, whole["hookSpecificOutput"]);
  const { decision, reason = null, systemMessage: notice = null } = whole;
  if (own === null || (decision !== undefined && decision !== "block") || (reason !== null && !isText(reason)) || (notice !== null && !isText(notice))) return null;
  return { ...own, notice: notice === null ? null : capped(notice), ...(decision === "block" ? { decision: "refused", reason } : {}) };
}
