// What the handler of a tool is given and what it gives back.
import type { Called, ToolAnswer } from "../operations/caller.ts";
import type { Harness } from "../operations/machine-found.ts";
import type { GivenTo, Group, ToolName } from "./table.ts";

/** What a handler is given: who calls and what it works with, the arguments as the tool's line has them, and what the core knows of the harness it serves. */
export interface ToolCourse<Given> extends Called {
  readonly given: Given;
  readonly harness: Harness;
}
export type ToolHandler<Given> = (course: ToolCourse<Given>) => Promise<ToolAnswer>;

/** What stands for a handler until it is written: the tool then says so and does nothing. */
export const NOT_BUILT = "not-built";
export type Handlers = { readonly [Name in ToolName]: ToolHandler<GivenTo[Name]> | typeof NOT_BUILT };
/** The handlers of tools of one group, as one file holds them. The joined table asks for one of every tool. */
export type HandlersIn<One extends Group> = Partial<Pick<Handlers, Extract<ToolName, `${One}_${string}`>>>;
