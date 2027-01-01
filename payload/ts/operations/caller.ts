// Who calls a tool of bionic's. The event before the call keeps it in one file under the call's id, and the call takes that file up once:
// the two stand here side by side, because each is the other's only reader or writer.
import { consult } from "../core/consult.ts";
import type { ProcessIdentity, ToolCallId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import type { Refusal } from "../domain/declared.ts";
import { noToolWithoutCaller } from "../domain/permissions/rules.ts";
import { type Change, type ChangeResult, claimName } from "../formats/change.ts";
import { toolCallClaim } from "../formats/claims/tool-call-claim.ts";
import { pathOf, read } from "../formats/format.ts";
import { toolCall, type ToolCallFile } from "../formats/records/tool-call.ts";
import { ownIdentity } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import { readKept } from "../system/store.ts";
import { apply, type Working } from "./apply.ts";

/** Whose call it is, as the event before it kept it. A tool knows its caller from here and from nowhere else. */
export type Caller = Pick<ToolCallFile, "session" | "agent" | "run">;
/** What the event before a call knows of it. */
export type Announced = Caller & Pick<ToolCallFile, "tool" | "answer">;

const RULES = [noToolWithoutCaller] as const;
type Input = Parameters<typeof noToolWithoutCaller.decide>[0];
const refusalsOf = (input: Input): readonly Refusal[] => consult(RULES, input, new Set(), "at-first-refusal");

/** The longest the system is waited for when it is asked which process this is. */
const IDENTITY_MS = 5000;
/** Makes a change that says which core made it. A core that cannot be told from another changes nothing. */
export async function byThisCore(working: Working, change: (by: { readonly at: ToolCallFile["at"]; readonly core: ProcessIdentity }) => Change): Promise<ChangeResult> {
  const core = await ownIdentity(deadlineIn(IDENTITY_MS));
  return core.ok ? apply(change({ at: working.clock.now(), core: core.value }), working) : { gave: "failed", why: core.error.why };
}

/** Keeps who makes a call, before the call comes. What it gives back is why the call may not come, and is empty where it may. */
export async function keepCaller(id: ToolCallId, announced: Announced, working: Working): Promise<readonly Refusal[]> {
  const change = await byThisCore(working, (by) => claimName(toolCall, { "tool-call": id }, { ...by, ...announced }));
  return refusalsOf({ tool: announced.tool, file: announced, change });
}

/** Takes up what the event before this call kept, and gives the caller, or why the tool does nothing. */
export async function takeCaller(id: ToolCallId | null, tool: string, working: Working): Promise<Result<Caller, readonly Refusal[]>> {
  const ids = id === null ? null : { "tool-call": id };
  const kept = ids === null ? succeeded({ found: false } as const) : read(toolCall, await readKept(pathOf(working.store.protected, toolCall.place, ids)));
  const file = !kept.ok ? "unread" : kept.value.found ? kept.value.value : null;
  const before = refusalsOf({ tool, file, change: null });
  if (before.length > 0 || ids === null || file === null || file === "unread") return failed(before);

  const { session, agent, run } = file;
  const change = await byThisCore(working, (by) => claimName(toolCallClaim, ids, { ...by, session }));
  const after = refusalsOf({ tool, file, change });
  return after.length > 0 ? failed(after) : succeeded({ session, agent, run });
}
