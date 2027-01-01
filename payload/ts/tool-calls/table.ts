// The table of tools: what Claude is offered and the reading of a call are both made from it, so no call is accepted that it does not
// show and nothing is offered that it refuses.
import type { ToolCallId } from "../core/ids.ts";
import type { Json } from "../core/text/json.ts";
import { type DeclaredMessage, wordingOfMessage } from "../messages/message.ts";
import { wordingOfRule } from "../messages/rule.ts";
import type { Wording } from "../messages/wording.ts";
import type { Means, Working } from "../operations/apply.ts";
import { type Caller, takeCaller } from "../operations/caller.ts";
import { setupVersion } from "./setup.ts";

/** What a tool did, or why it did not, in one message. */
export interface ToolAnswer {
  readonly did: boolean;
  readonly says: DeclaredMessage;
}
/** What a tool's handler is given: what it works with, and who calls. */
export interface ToolCourse extends Working {
  readonly caller: Caller;
}
export type ToolHandler = (course: ToolCourse) => Promise<ToolAnswer>;

interface Line {
  /** Claude reads it to choose the tool. */
  readonly description: string;
  /** The names of its arguments. No tool has one yet: the first that does brings its type and its reading, and the compiler asks for both here. */
  readonly takes: readonly never[];
  /** To Claude with its arguments from the start, or by its name until it asks for them. */
  readonly offered: "at-once" | "on-demand";
  readonly handler: ToolHandler;
}
export const TOOLS = {
  setup_version: {
    description: "Says which version of bionic runs in this session, and the folder it runs from. It changes nothing.",
    takes: [], offered: "on-demand", handler: setupVersion,
  },
} as const satisfies Readonly<Record<string, Line>>;
type ToolName = keyof typeof TOOLS;
const isToolName = (name: string): name is ToolName => Object.hasOwn(TOOLS, name);

interface OfferedTool extends Pick<Line, "description" | "offered"> {
  readonly name: ToolName;
  /** A JSON Schema of an object. */
  readonly arguments: Readonly<Record<string, Json>>;
}
/** The tools as the core offers them to Claude. */
export const OFFERED: readonly OfferedTool[] = Object.keys(TOOLS).filter(isToolName).map((name) => {
  const { description, offered } = TOOLS[name];
  return { name, description, offered, arguments: { type: "object", properties: {}, additionalProperties: false } };
});

interface ToolCall {
  readonly tool: string;
  /** Unread. */
  readonly arguments: Readonly<Record<string, unknown>>;
  /** Null where the call names none. */
  readonly id: ToolCallId | null;
}
interface Answered {
  readonly text: string;
  readonly failed: boolean;
}

/**
 * The answer to a call of a tool, and null where the table shows no such tool. Before the tool does anything, the call takes up what the
 * event before it kept of the caller: a call that nothing announced, or that comes a second time, is told why it is refused.
 */
export async function answerToolCall({ tool, arguments: given, id }: ToolCall, means: Means, unwanted: AbortSignal): Promise<Answered | null> {
  if (!isToolName(tool)) return null;
  const refused = (why: readonly Wording[]): Answered => ({ text: why.join("\n\n"), failed: true });
  const working: Working = { ...means, over: unwanted };
  const caller = await takeCaller(id, tool, working);
  if (!caller.ok) return refused(caller.error.map((one) => wordingOfRule(one)));
  const { takes, handler } = TOOLS[tool];
  if (Object.keys(given).length > 0) return refused([wordingOfMessage({ message: "tool-arguments-unread", facts: { tool, takes } })]);
  const { did, says } = await handler({ ...working, caller: caller.value });
  return { text: wordingOfMessage(says), failed: !did };
}
