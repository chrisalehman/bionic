// How the call of a tool is answered: the caller is taken up, the arguments are read by the tool's line, and then its handler is asked.
import type { ToolCallId } from "../core/ids.ts";
import { wordingOfSaid } from "../messages/said.ts";
import type { Wording } from "../messages/wording.ts";
import type { Means, Working } from "../operations/apply.ts";
import { type Called, takeCaller, type ToolAnswer } from "../operations/caller.ts";
import { askerWith } from "../operations/fresh-model.ts";
import type { Harness } from "../operations/machine-found.ts";
import type { FreshModel } from "../system/fresh-model.ts";
import { answeredPast } from "../operations/overrides.ts";
import { formText } from "./arguments.ts";
import { shownArguments } from "./called.ts";
import { NOT_BUILT, type ToolCourse, type ToolHandler } from "./handler.ts";
import { HANDLERS } from "./handlers.ts";
import { type GivenTo, isToolName, readCall, TABLE, type ToolName } from "./table.ts";

interface ToolCall {
  readonly tool: string;
  /** Unread. */
  readonly arguments: Readonly<Record<string, unknown>>;
  /** Null where the call names none. */
  readonly id: ToolCallId | null;
}
/** One wording for each thing there is to say: what a rule said, and what the tool did or did not do. */
interface Answered {
  readonly says: readonly Wording[];
  readonly failed: boolean;
}

const handled = async <Given>(tool: ToolName, handler: ToolHandler<Given> | typeof NOT_BUILT, course: ToolCourse<Given>): Promise<ToolAnswer> =>
  handler === NOT_BUILT ? { did: false, says: [{ message: "tool-not-built", facts: { tool } }] } : handler(course);

async function answerOf<Name extends ToolName>(tool: Name, given: ToolCall["arguments"], called: Called & { readonly harness: Harness }): Promise<ToolAnswer> {
  const read = readCall(tool, given);
  if (!read.ok) return { did: false, says: [{ message: "tool-arguments-unread", facts: { tool, takes: TABLE[tool].forms.map(formText), unread: read.error.arguments } }] };
  return handled<GivenTo[Name]>(tool, HANDLERS[tool], { ...called, given: read.value });
}

/** An answer without a word would leave its reader to guess, so a tool that gives one is at fault, and it throws. */
export function worded({ did, says }: ToolAnswer): Answered {
  if (says.length === 0) throw new Error("a tool answered nothing");
  return { says: says.map(wordingOfSaid), failed: !did };
}

/**
 * The answer to a call of a tool, and null where the table shows no such tool. Before the tool does anything, the call takes up what the
 * event before it kept of the caller: a call that nothing announced, or that comes a second time, is told why it is refused.
 */
export async function answerToolCall({ tool, arguments: given, id }: ToolCall, harness: Harness, { model, ...means }: Means & { readonly model: FreshModel }, unwanted: AbortSignal): Promise<Answered | null> {
  if (!isToolName(tool)) return null;
  const working: Working = { ...means, over: unwanted };
  const call = await takeCaller(id, tool, working);
  if (!call.ok) return worded({ did: false, says: call.error });
  const called = { ...working, ...call.value };
  const ask = askerWith(model, called);
  return worded(await answeredPast({ tool, shown: shownArguments(given) }, { ...called, opened: [] }, (opened) => answerOf(tool, given, { ...called, ask, opened, harness })));
}
