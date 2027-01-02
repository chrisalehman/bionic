// Who calls a tool of bionic's. The event before the call keeps it in one file under the call's id, and the call takes that file up once:
// the two stand here side by side, because each is the other's only reader or writer.
import { consult } from "../core/consult.ts";
import type { ProcessIdentity, ToolCallId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Question, Refusal } from "../domain/declared.ts";
import { noToolWithoutCaller } from "../domain/permissions/rules.ts";
import type { CalledTool } from "../domain/permissions/types.ts";
import { directionFoundIn, type Way } from "../domain/steps/direction.ts";
import type { AskForOpinion } from "../domain/steps/opinions.ts";
import { type Change, type ChangeResult, claimName } from "../formats/change.ts";
import { toolCallClaim } from "../formats/claims/tool-call-claim.ts";
import { pathOf, read } from "../formats/format.ts";
import { toolCall, type ToolCallFile } from "../formats/records/tool-call.ts";
import { wordingOfQuestions } from "../messages/rule.ts";
import type { Said } from "../messages/said.ts";
import { ownIdentity } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import { readKept } from "../system/store.ts";
import { apply, type Working } from "./apply.ts";

export type { Said };

/** Whose call it is, as the event before it kept it. A tool knows its caller from here and from nowhere else. */
export type KeptCaller = Pick<ToolCallFile, "session" | "agent" | "run">;
/** What the event before a call knows of it, and what it answers. */
export interface Announced extends KeptCaller, Pick<ToolCallFile, "tool" | "folder"> {
  readonly refusals: readonly Refusal[];
  readonly questions: readonly Question[];
  /** The move of a run that is asked about among the questions. */
  readonly moves: Asked["moves"];
}
/** What the principal was asked before a call, in the words they were shown, and the move of a run it spoke of. */
export type Asked = Omit<Extract<ToolCallFile["answer"], { readonly is: "question" }>, "is">;
/** What a call finds when it takes up what was kept of it. */
export interface TakenCall extends Pick<ToolCallFile, "folder"> {
  readonly call: ToolCallId;
  readonly caller: KeptCaller;
  /** Null where they were asked nothing. */
  readonly asked: Asked | null;
  /** The principal's yes to this very call. Null where they were not asked, and then nothing of it stands under their name. */
  readonly direction: Way<"permission-prompt"> | null;
}
/** What a call is worked with, who makes it, the principal's direction where they were asked, and what they let through of it. */
export interface Called extends Working, TakenCall {
  /** Asks a fresh agent for a second opinion. Every tool asks by this one. */
  readonly ask: AskForOpinion;
  /** The refusals of this very call that an override of theirs opens. A tool hands them on by `openedIn` with each list of rules it consults, and reads no override itself. */
  readonly opened: readonly Refusal[];
}
/** A call before the principal is asked about it. What it finds of the run may have changed once they have answered. */
export type CallToCome = Omit<Called, "ask" | "asked" | "direction">;
/** What a tool says of a call to come. */
export interface BeforeAsking {
  /** Why it would do nothing. With any, the principal is not asked. */
  readonly refusals: readonly Refusal[];
  /** What they are asked beside the question every call in their name has. */
  readonly shows: readonly Question[];
}
/** A call of a tool as its event has it. */
export interface ToolToCome extends CalledTool {
  /** What the tool says of a call before the principal is asked about it. */
  readonly beforeQuestion: (of: Pick<CalledTool, "tool" | "arguments">, call: CallToCome) => Promise<BeforeAsking>;
}
type RefusalsOf<Rules extends readonly { readonly name: string }[]> = Extract<Refusal, { readonly rule: Rules[number]["name"] }>;
/** Those of them that the rules of one list gave, as `consult` takes them. */
export const openedIn = <const Rules extends readonly { readonly name: string }[]>(rules: Rules, { opened }: Pick<Called, "opened">): readonly RefusalsOf<Rules>[] =>
  opened.filter((one): one is RefusalsOf<Rules> => rules.some(({ name }) => name === one.rule));
/** What a tool did, or why it did not, in the order it is to be read. */
export interface ToolAnswer {
  readonly did: boolean;
  readonly says: readonly Said[];
}
export const did = (...says: readonly Said[]): ToolAnswer => ({ did: true, says });
export const not = (...says: readonly Said[]): ToolAnswer => ({ did: false, says });
/** The principal's yes, for what a tool records under their name. Such a tool asks at each call, so one that comes with none was let through by a fault of bionic's. */
export function directed({ direction }: Pick<Called, "direction">): NonNullable<Called["direction"]> {
  if (direction === null) throw new Error("something is to be recorded under the principal's name and they were not asked");
  return direction;
}

const RULES = [noToolWithoutCaller] as const;
type Input = Parameters<typeof noToolWithoutCaller.decide>[0];
const refusalsOf = (input: Input): readonly Refusal[] => consult(RULES, input, [], "at-first-refusal");

/** The longest the system is waited for when it is asked which process this is. */
const IDENTITY_MS = 5000;
/** Makes a change that says which core made it. A core that cannot be told from another changes nothing. */
export async function byThisCore(working: Working, change: (by: { readonly at: ToolCallFile["at"]; readonly core: ProcessIdentity }) => Change): Promise<ChangeResult> {
  const core = await ownIdentity(deadlineIn(IDENTITY_MS));
  return core.ok ? apply(change({ at: working.clock.now(), core: core.value }), working) : { gave: "failed", why: core.error.why };
}

/**
 * Keeps who makes a call and what was answered, before the call comes. What it gives back is why the call may not come, and is empty
 * where it may. A refusal stands whether or not it could be kept, for with no file the call does nothing either.
 */
export async function keepCaller(id: ToolCallId, { refusals, questions, moves, ...caller }: Announced, working: Working): Promise<readonly Refusal[]> {
  const is = refusals.length > 0 ? "refusal" : questions.length > 0 ? "question" : "no-objection";
  const change = await byThisCore(working, (by) => claimName(toolCall, { "tool-call": id }, {
    ...by, ...caller,
    answer: is === "refusal" ? { is, rules: refusals.map(({ rule }) => rule) } : is === "question" ? { is, question: wordingOfQuestions(questions), moves } : { is },
  }));
  return is === "refusal" ? [] : refusalsOf({ tool: caller.tool, file: { tool: caller.tool, answer: { is } }, change });
}

/** Takes up what the event before this call kept, and gives it, or why the tool does nothing. */
export async function takeCaller(id: ToolCallId | null, tool: string, working: Working): Promise<Result<TakenCall, readonly Refusal[]>> {
  const ids = id === null ? null : { "tool-call": id };
  const kept = ids === null ? succeeded({ found: false } as const) : read(toolCall, await readKept(pathOf(working.store.protected, toolCall.place, ids)));
  const file = !kept.ok ? "unread" : kept.value.found ? kept.value.value : null;
  const before = refusalsOf({ tool, file, change: null });
  if (before.length > 0 || ids === null || file === null || file === "unread") return failed(before);

  const { session, agent, run, folder, answer } = file;
  const change = await byThisCore(working, (by) => claimName(toolCallClaim, ids, { ...by, session }));
  const after = refusalsOf({ tool, file, change });
  if (after.length > 0) return failed(after);
  const call = ids["tool-call"];
  const asked = answer.is === "question" ? { question: answer.question, moves: answer.moves } : null;
  return succeeded({ call, folder, caller: { session, agent, run }, asked, direction: directionFoundIn({ how: "permission-prompt", call, answer }) });
}
