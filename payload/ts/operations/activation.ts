// What makes a session active, for each event and tool that does it. The activation is recorded before the page that asks for it is
// opened, since none of bionic's rules holds in a session without that entry.
import { consult } from "../core/consult.ts";
import type { SessionId, ToolCallId } from "../core/ids.ts";
import { mainSkillActivates } from "../domain/agents/rules.ts";
import type { AddedContext, Refusal } from "../domain/declared.ts";
import { openRunsAreTold } from "../domain/run/rules.ts";
import { addEntry, type ChangeResult } from "../formats/change.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import { readEnvironment } from "../system/environment.ts";
import { isRunning, readProcesses } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import type { Store } from "../system/store.ts";
import type { Means, Working } from "./apply.ts";
import { byThisCore } from "./caller.ts";
import { recordAt, tried } from "./kept.ts";
import { runsOf } from "./runs.ts";
import { sessionOf } from "./sessions.ts";
import { runningVersion } from "./tools/setup.ts";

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
  const kept = await byThisCore(working, (by) => addEntry(sessionRecord, { session }, { ...by, session, call: toolCall, override: null, entry: { kind: "session-activated", page } }));
  return { kept, isNew: true };
}

/** What is said as the page opens: the version that runs here, to the principal, and the open runs of the project, to a session that was not active before. */
export async function opening(session: SessionId, { isNew }: Activation, means: Means): Promise<Opening> {
  const version = runningVersion(readEnvironment());
  return { ...(isNew ? await openRuns(session, means) : {}), notice: version.ok ? { message: "setup-version", facts: version.value } : null };
}

/** No run is chosen for the session, and one that could not be read is named, since it may be the one that is meant. */
async function openRuns(session: SessionId, { clock, store }: Means): Promise<Opening> {
  const { runs, unread } = await runsOf(store);
  const directing = runs.flatMap(({ orchestrator, closed }) => (orchestrator === null || closed !== null ? [] : [orchestrator]));
  const context = consult([openRunsAreTold] as const, { session, active: true, runs, living: await livingAmong(directing, store), now: clock.now() }, new Set(), "never");
  return { context, messages: unread.length === 0 ? [] : [{ message: "runs-not-read", facts: { runs: unread } }] };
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
