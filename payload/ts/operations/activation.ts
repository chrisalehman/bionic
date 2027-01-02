// What makes a session active, for each event and tool that does it. The activation is recorded before the page that asks for it is
// opened, since none of bionic's rules holds in a session without that entry.
import { consult } from "../core/consult.ts";
import type { SessionId, ToolCallId } from "../core/ids.ts";
import type { Result } from "../core/result.ts";
import { mainSkillActivates } from "../domain/agents/rules.ts";
import { isActive } from "../domain/agents/session-state.ts";
import type { SessionState } from "../domain/agents/types.ts";
import type { AddedContext, Refusal } from "../domain/declared.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import { openRunsAreTold } from "../domain/run/rules.ts";
import type { RunsSeen } from "../domain/run/types.ts";
import { addEntry, type ChangeResult, notKept } from "../formats/change.ts";
import { liveSession } from "../formats/home-store/live-session.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import { readEnvironment } from "../system/environment.ts";
import { ownIds, readProcesses } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import type { Store } from "../system/store.ts";
import { apply, type Means, type Working } from "./apply.ts";
import { checkoutOf, projectHere } from "./checkout.ts";
import { recordAt, tried } from "./kept.ts";
import { runsOf, toldOfUnread } from "./runs.ts";
import { addToSession, livingAmong, sessionOf, SYSTEM_MS } from "./sessions.ts";
import { runningVersion } from "./tools/setup.ts";

export type FoundSession = Result<SessionState, string>;
/**
 * A session, with whether bionic is active in it. Where its record is damaged nothing can rest on its state, and it is active where what is
 * sound of the record says so.
 */
export async function sessionFound(session: SessionId, store: Store): Promise<{ readonly found: FoundSession; readonly active: boolean }> {
  const found = await tried(sessionOf(session, store));
  return { found, active: found.ok ? isActive(found.value) : entriesOfKind(await recordAt(sessionRecord, { session }, store, () => {}), "session-activated").length > 0 };
}

/** What is said as a page is opened. Where a part is left out there is nothing of it. */
export interface Opening {
  readonly refusals?: readonly Refusal[];
  readonly context?: readonly AddedContext[];
  readonly messages?: readonly DeclaredMessage[];
  readonly notice?: DeclaredMessage | null;
}
interface Opened {
  readonly session: SessionId;
  /** The name the main skill was called by, or the tool's that activates by hand. */
  readonly page: string;
  /** Null where the page was typed, which is no tool call. */
  readonly toolCall: ToolCallId | null;
}
export interface Activation {
  readonly kept: ChangeResult;
  /** Whether the session was not active before. */
  readonly isNew: boolean;
  /** What else came of it that is to be said. */
  readonly messages: readonly DeclaredMessage[];
}

/**
 * Records the processes the session runs in from here on, which is how another session can tell that it lives: one that is continued has
 * new ones, and may record nothing else for long. Where that fails the session goes on, and what may come of it is said.
 */
async function processKept(session: SessionId, working: Working): Promise<readonly DeclaredMessage[]> {
  const kept = await tried(keepProcess(session, working));
  const fault = kept.ok ? notKept(kept.value) : kept.error;
  return fault === null ? [] : [{ message: "session-process-not-kept", facts: { session, fault } }];
}
async function keepProcess(session: SessionId, working: Working): Promise<ChangeResult> {
  const ids = ownIds();
  const running = await readProcesses([ids.core, ids.host], deadlineIn(SYSTEM_MS));
  if (!running.ok) return { gave: "failed", why: running.error.why };
  const [core, harness] = [running.value.get(ids.core)?.who, running.value.get(ids.host)?.who];
  if (core === undefined || harness === undefined) return { gave: "failed", why: "not-listed" };
  return apply(addEntry(liveSession, { session }, { at: working.clock.now(), core, harness, project: checkoutOf(projectHere()).main }), working);
}
/** What a session that starts again records of it. One that bionic is not active in leaves nothing, for no cleanup would ever find it. */
export const startedAgain = async (session: SessionId, working: Working): Promise<readonly DeclaredMessage[]> =>
  ((await sessionFound(session, working.store)).active ? processKept(session, working) : []);

/**
 * Records that the session is active from here on, where it is not yet, and in which process it runs, and says what came of it. In a
 * session whose record cannot be read whole no guardrail could decide, so its page is not opened either, with the reason that reading gave.
 */
export async function activate({ session, page, toolCall }: Opened, working: Working, isToBe = (state: SessionState): boolean => mainSkillActivates.decide({ page, session: state })): Promise<Activation> {
  const state = await tried(sessionOf(session, working.store));
  if (!state.ok) return { kept: { gave: "failed", why: state.error }, isNew: false, messages: [] };
  if (!isToBe(state.value)) return { kept: { gave: "done" }, isNew: false, messages: await processKept(session, working) };
  const kept = await addToSession(session, { kind: "session-activated", page }, working, toolCall);
  return { kept, isNew: true, messages: notKept(kept) === null ? await processKept(session, working) : [] };
}

/** What is said as the page opens: the version that runs here, to the principal, and the open runs of the project, to a session that was not active before. */
export async function opening(session: SessionId, { isNew, messages }: Activation, means: Means): Promise<Opening> {
  const version = runningVersion(readEnvironment());
  const runs = isNew ? await openRuns(session, means) : {};
  return { ...runs, messages: [...runs.messages ?? [], ...messages], notice: version.ok ? { message: "setup-version", facts: version.value } : null };
}

/** No run is chosen for the session. */
async function openRuns(session: SessionId, means: Means): Promise<Opening> {
  const { seen, messages } = await runsSeen({ session, active: true }, means);
  return { context: consult([openRunsAreTold] as const, seen, [], "never"), messages };
}

/** What a session could be told of the project's runs. One that could not be read is named in a message, since it may be the one that is meant. */
export async function runsSeen(of: Pick<RunsSeen, "session" | "active">, { clock, store }: Means): Promise<{ readonly seen: RunsSeen; readonly messages: readonly DeclaredMessage[] }> {
  const { runs, unread } = await runsOf(store);
  const directing = runs.flatMap(({ orchestrator, closed }) => (orchestrator === null || closed !== null ? [] : [orchestrator]));
  const seen = { ...of, runs, living: await livingAmong(directing, store), now: clock.now() };
  return { seen, messages: toldOfUnread(unread) };
}
