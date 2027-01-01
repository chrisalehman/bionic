// What the handler of a tool is given and what it gives back.
import type { DeclaredMessage } from "../messages/message.ts";
import type { Working } from "../operations/apply.ts";
import type { Caller } from "../operations/caller.ts";

/** What a handler works with, and who calls. */
export interface ToolCourse extends Working {
  readonly caller: Caller;
}
/** What a tool did, or why it did not, in one message. */
export interface ToolAnswer {
  readonly did: boolean;
  readonly says: DeclaredMessage;
}
export type ToolHandler = (course: ToolCourse) => Promise<ToolAnswer>;
