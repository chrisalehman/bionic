// How the call of a tool is answered: the caller is taken up, the arguments are read by the tool's line, and then its handler is asked.
import type { ToolCallId } from "../core/ids.ts";
import { wordingOfMessage } from "../messages/message.ts";
import { wordingOfRule } from "../messages/rule.ts";
import type { Wording } from "../messages/wording.ts";
import type { Means, Working } from "../operations/apply.ts";
import { takeCaller } from "../operations/caller.ts";
import { formText } from "./arguments.ts";
import { type Called, NOT_BUILT, type ToolAnswer, type ToolCourse, type ToolHandler } from "./handler.ts";
import { HANDLERS } from "./handlers.ts";
import { type GivenTo, isToolName, readCall, TABLE, type ToolName } from "./table.ts";

interface ToolCall {
  readonly tool: string;
  /** Unread. */
  readonly arguments: Readonly<Record<string, unknown>>;
  /** Null where the call names none. */
  readonly id: ToolCallId | null;
}
/** One wording for each rule that refused, or the one of what the tool did or did not do. */
interface Answered {
  readonly says: readonly Wording[];
  readonly failed: boolean;
}

const handled = async <Given>(tool: ToolName, handler: ToolHandler<Given> | typeof NOT_BUILT, course: ToolCourse<Given>): Promise<ToolAnswer> =>
  handler === NOT_BUILT ? { did: false, says: { message: "tool-not-built", facts: { tool } } } : handler(course);

async function answerOf<Name extends ToolName>(tool: Name, given: ToolCall["arguments"], called: Called): Promise<ToolAnswer> {
  const read = readCall(tool, given);
  if (!read.ok) return { did: false, says: { message: "tool-arguments-unread", facts: { tool, takes: TABLE[tool].forms.map(formText), unread: read.error.arguments } } };
  return handled<GivenTo[Name]>(tool, HANDLERS[tool], { ...called, given: read.value });
}

/**
 * The answer to a call of a tool, and null where the table shows no such tool. Before the tool does anything, the call takes up what the
 * event before it kept of the caller: a call that nothing announced, or that comes a second time, is told why it is refused.
 */
export async function answerToolCall({ tool, arguments: given, id }: ToolCall, means: Means, unwanted: AbortSignal): Promise<Answered | null> {
  if (!isToolName(tool)) return null;
  const working: Working = { ...means, over: unwanted };
  const caller = await takeCaller(id, tool, working);
  if (!caller.ok) return { says: caller.error.map((one) => wordingOfRule(one)), failed: true };
  const { did, says } = await answerOf(tool, given, { ...working, caller: caller.value });
  return { says: [wordingOfMessage(says)], failed: !did };
}
