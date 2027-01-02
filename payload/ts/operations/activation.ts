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
import type { ChangeResult } from "../formats/change.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import { readEnvironment } from "../system/environment.ts";
import { isRunning, readProcesses } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import type { Store } from "../system/store.ts";
import type { Means, Working } from "./apply.ts";
import { recordAt, tried } from "./kept.ts";
import { runsOf } from "./runs.ts";
import { addToSession, sessionOf } from "./sessions.ts";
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
  /** The name the main skill was called by. */
  readonly page: string;
  /** Null where the page was typed, which is no tool call. */
  readonly toolCall: ToolCallId | null;
}
export interface Activation {
  readonly kept: ChangeResult;
  /** Whether the session was not active before. */
  readonly isNew: boolean;
}

/**
 * Records that the session is active from here on, where it is not yet, and says what came of it. In a session whose record cannot be
 * read whole no guardrail could decide, so its page is not opened either, with the reason that reading gave.
 */
export async function activate({ session, page, toolCall }: Opened, working: Working): Promise<Activation> {
  const state = await tried(sessionOf(session, working.store));
  if (!state.ok) return { kept: { gave: "failed", why: state.error }, isNew: false };
  if (!mainSkillActivates.decide({ page, session: state.value })) return { kept: { gave: "done" }, isNew: false };
  const kept = await addToSession(session, { kind: "session-activated", page }, working, toolCall);
  return { kept, isNew: true };
}

/** What is said as the page opens: the version that runs here, to the principal, and the open runs of the project, to a session that was not active before. */
export async function opening(session: SessionId, { isNew }: Activation, means: Means): Promise<Opening> {
  const version = runningVersion(readEnvironment());
  return { ...(isNew ? await openRuns(session, means) : {}), notice: version.ok ? { message: "setup-version", facts: version.value } : null };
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
  return { seen, messages: unread.length === 0 ? [] : [{ message: "runs-not-read", facts: { runs: unread } }] };
}

/** The longest the system is waited for when it is asked which processes run. */
const PROCESSES_MS = 2000;
/** Those of these sessions whose core still runs, by the last entry of each one's record. One of which that cannot be told is not among them. */
async function livingAmong(sessions: readonly SessionId[], store: Store): Promise<ReadonlySet<SessionId>> {
  const last = await Promise.all(sessions.map(async (session) => ({ session, core: (await recordAt(sessionRecord, { session }, store, () => {})).at(-1)?.core })));
  const cores = last.flatMap(({ session, core }) => (core === undefined ? [] : [{ session, core }]));
  const running = await readProcesses(cores.map(({ core }) => core.pid), deadlineIn(PROCESSES_MS));
  return new Set(running.ok ? cores.filter(({ core }) => isRunning(core, running.value)).map(({ session }) => session) : []);
}
