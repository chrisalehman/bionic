// What the event before the stop of a background task does: it gathers what the sessions' records and the conversation say of what is to
// be stopped, asks the rules on a stop in their order, and keeps the use of the request a stop rests on before the stop goes on.
import { consult } from "../../core/consult.ts";
import type { SessionId, ToolCallId } from "../../core/ids.ts";
import { isActive } from "../../domain/agents/session-state.ts";
import { targetOfStop } from "../../domain/agents/stop-target.ts";
import {
  noStopAtWrongAddress, noStopOfAgentWithoutId, noStopOfSeveralAgents, noStopOfUnknownTarget, noStopWithoutTarget, noStopWithoutUseOfItsRequest,
} from "../../domain/agents/stops.ts";
import type { Refusal } from "../../domain/declared.ts";
import { claimName } from "../../formats/change.ts";
import { stopRequestUse } from "../../formats/claims/stop-request-use.ts";
import { readBytes } from "../../system/files.ts";
import { standing } from "../../system/paths.ts";
import type { Working } from "../apply.ts";
import { byThisCore } from "../caller.ts";
import { otherSessionsOf, sessionOf } from "../sessions.ts";

const RULES = [noStopWithoutTarget, noStopOfUnknownTarget, noStopOfSeveralAgents, noStopAtWrongAddress, noStopOfAgentWithoutId] as const;
const ONCE_USED = [noStopWithoutUseOfItsRequest] as const;

interface BeforeStop {
  readonly session: SessionId;
  readonly toolCall: ToolCallId;
  /** Where the harness keeps the session's conversation. */
  readonly transcript: string | null;
  readonly taskStop: { readonly target: string | null };
}
export async function beforeStop({ session, toolCall, transcript, taskStop: { target } }: BeforeStop, working: Working): Promise<readonly Refusal[]> {
  const { clock, store } = working;
  const own = await sessionOf(session, store);
  if (!isActive(own)) return [];
  const [others, shellCommands] = await Promise.all([otherSessionsOf(session, store), shellCommandNamed(target, transcript)]);
  const found = targetOfStop({ target, session: own, others, shellCommands, now: clock.now() });
  // Nothing reads yet whether an agent's work is done, so none counts as done.
  const refusals = consult(RULES, { target, found, delivery: null }, new Set(), "never");

  // A request for an agent that is on the list is not used up.
  if (refusals.length > 0 || target === null || found.is !== "asked-for" || found.request.listed) return refusals;
  const { request, agent } = found.request;
  const kept = await byThisCore(working, (by) => claimName(stopRequestUse, { session, "stop-request": request }, { ...by, session, call: toolCall, agent }));
  return consult(ONCE_USED, { target, kept }, new Set(), "never");
}

/**
 * The target alone where the conversation tells of a shell command in the background with that id, and otherwise none. The bytes are
 * searched as they stand, since a conversation can be long and the answer is waited for. One that cannot be read tells of none, and
 * the stop is then refused.
 */
async function shellCommandNamed(target: string | null, transcript: string | null): Promise<ReadonlySet<string>> {
  const none: ReadonlySet<string> = new Set();
  if (target === null || transcript === null) return none;
  const there = standing(transcript);
  if (!there.ok || there.value?.isFile() !== true) return none;
  const bytes = await readBytes(transcript);
  if (!bytes.ok || bytes.value === null) return none;
  return Buffer.from(bytes.value.buffer, bytes.value.byteOffset, bytes.value.byteLength).includes(`"backgroundTaskId":${JSON.stringify(target)}`) ? new Set([target]) : none;
}
