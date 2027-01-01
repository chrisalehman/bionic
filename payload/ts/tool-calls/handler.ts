// What the handler of a tool is given and what it gives back.
import type { DeclaredMessage } from "../messages/message.ts";
import type { Working } from "../operations/apply.ts";
import type { Caller } from "../operations/caller.ts";
import type { GivenTo, Group, ToolName } from "./table.ts";

/** What a call is worked with, and who makes it. */
export interface Called extends Working {
  readonly caller: Caller;
}
/** What a handler is given: beside that, the arguments as the tool's line has them. */
export interface ToolCourse<Given> extends Called {
  readonly given: Given;
}
/** What a tool did, or why it did not, in one message. */
export interface ToolAnswer {
  readonly did: boolean;
  readonly says: DeclaredMessage;
}
export type ToolHandler<Given> = (course: ToolCourse<Given>) => Promise<ToolAnswer>;

/** What stands for a handler until it is written: the tool then says so and does nothing. */
export const NOT_BUILT = "not-built";
export type Handlers = { readonly [Name in ToolName]: ToolHandler<GivenTo[Name]> | typeof NOT_BUILT };
/** The handlers of tools of one group, as one file holds them. The joined table asks for one of every tool. */
export type HandlersIn<One extends Group> = Partial<Pick<Handlers, Extract<ToolName, `${One}_${string}`>>>;
