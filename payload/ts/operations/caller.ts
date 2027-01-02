// Who calls a tool of bionic's. The event before the call keeps it in one file under the call's id, and the call takes that file up once:
// the two stand here side by side, because each is the other's only reader or writer.
import { consult } from "../core/consult.ts";
import type { ProcessIdentity, ToolCallId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Question, Refusal } from "../domain/declared.ts";
import { noToolWithoutCaller } from "../domain/permissions/rules.ts";
import { directionFoundIn } from "../domain/steps/direction.ts";
import { type Change, type ChangeResult, claimName } from "../formats/change.ts";
import { toolCallClaim } from "../formats/claims/tool-call-claim.ts";
import { pathOf, read } from "../formats/format.ts";
import { toolCall, type ToolCallFile } from "../formats/records/tool-call.ts";
import { wordingOfQuestions } from "../messages/rule.ts";
import { ownIdentity } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import { readKept } from "../system/store.ts";
import { apply, type Working } from "./apply.ts";

/** Whose call it is, as the event before it kept it. A tool knows its caller from here and from nowhere else. */
export type KeptCaller = Pick<ToolCallFile, "session" | "agent" | "run">;
/** What the event before a call knows of it, and what it answers. */
export interface Announced extends KeptCaller, Pick<ToolCallFile, "tool"> {
  readonly refusals: readonly Refusal[];
  readonly questions: readonly Question[];
}
/** What a call finds when it takes up what was kept of it. */
export interface TakenCall {
  readonly caller: KeptCaller;
  /** The principal's yes to this very call. Null where they were not asked, and then nothing of it stands under their name. */
  readonly direction: ReturnType<typeof directionFoundIn>;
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
export async function keepCaller(id: ToolCallId, { refusals, questions, ...caller }: Announced, working: Working): Promise<readonly Refusal[]> {
  const is = refusals.length > 0 ? "refusal" : questions.length > 0 ? "question" : "no-objection";
  const change = await byThisCore(working, (by) => claimName(toolCall, { "tool-call": id }, {
    ...by, ...caller,
    answer: is === "refusal" ? { is, rules: refusals.map(({ rule }) => rule) } : is === "question" ? { is, question: wordingOfQuestions(questions) } : { is },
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

  const { session, agent, run, answer } = file;
  const change = await byThisCore(working, (by) => claimName(toolCallClaim, ids, { ...by, session }));
  const after = refusalsOf({ tool, file, change });
  return after.length > 0 ? failed(after) : succeeded({ caller: { session, agent, run }, direction: directionFoundIn({ how: "permission-prompt", call: ids["tool-call"], answer }) });
}
