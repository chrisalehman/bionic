// What makes a session active, for each event and tool that does it. The activation is recorded before the page that asks for it is
// opened, since none of bionic's rules holds in a session without that entry.
import { consult } from "../core/consult.ts";
import type { AgentId, SessionId, ToolCallId } from "../core/ids.ts";
import type { Result } from "../core/result.ts";
import { folderOf } from "../core/text/paths.ts";
import { mainSkillActivates } from "../domain/agents/rules.ts";
import { isActive } from "../domain/agents/session-state.ts";
import type { SessionState } from "../domain/agents/types.ts";
import type { AddedContext, Refusal } from "../domain/declared.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import { openRunsAreTold } from "../domain/run/rules.ts";
import type { RunsSeen } from "../domain/run/types.ts";
import type { ChangeResult } from "../formats/change.ts";
import { pathOf, write } from "../formats/format.ts";
import { liveSession } from "../formats/home-store/live-session.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import { readEnvironment } from "../system/environment.ts";
import { ownIds, readProcesses } from "../system/processes.ts";
import { deadlineIn } from "../system/signals.ts";
import { putEntry, type Store } from "../system/store.ts";
import type { Means, Working } from "./apply.ts";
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
}

/** Of an event, what tells who is at work. An event that is never an agent's has no field for one, and few name the transcript. */
export interface HeardEvent {
  readonly session: SessionId;
  readonly agent?: AgentId | null;
  readonly transcript?: string | null;
}
/** Told of each event as it comes in. It gives nothing back, so that no answer waits for it. */
export type OnHeard = (event: HeardEvent) => void;

/**
 * Records the processes each active session runs in, once for this core: another session can tell by them that it is at work. One that is
 * continued has new ones, and may record nothing else for long. One that bionic is not active in leaves nothing, for no cleanup would
 * ever find it. What is not recorded, for either reason or by a fault, is tried again at the session's next event.
 */
export function startsKept({ clock, store }: Means): OnHeard {
  const kept = new Set<SessionId>();
  const keep = async (session: SessionId): Promise<boolean> => (await sessionFound(session, store)).active && keepStart(session, { clock, store });
  return ({ session }) => {
    if (kept.has(session)) return;
    // Before it is done: events come at once.
    kept.add(session);
    void tried(keep(session)).then((done) => {
      if (!done.ok || !done.value) kept.delete(session);
    });
  };
}
async function keepStart(session: SessionId, { clock, store }: Means): Promise<boolean> {
  const ids = ownIds();
  const running = await readProcesses([ids.core, ids.host], deadlineIn(SYSTEM_MS));
  const [core, harness] = running.ok ? [running.value.get(ids.core)?.who, running.value.get(ids.host)?.who] : [];
  if (core === undefined || harness === undefined) return false;
  // The state folder stands two names below the project's own.
  const project = folderOf(folderOf(store.state.path));
  return (await putEntry(pathOf(store.home, liveSession.place, { session }), write(liveSession, { at: clock.now(), core, harness, project }))).ok;
}

/**
 * Records that the session is active from here on, where it is not yet, and says what came of it. In a session whose record cannot be
 * read whole no guardrail could decide, so its page is not opened either, with the reason that reading gave.
 */
export async function activate({ session, page, toolCall }: Opened, working: Working, isToBe = (state: SessionState): boolean => mainSkillActivates.decide({ page, session: state })): Promise<Activation> {
  const state = await tried(sessionOf(session, working.store));
  if (!state.ok) return { kept: { gave: "failed", why: state.error }, isNew: false };
  if (!isToBe(state.value)) return { kept: { gave: "done" }, isNew: false };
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
  return { seen, messages: toldOfUnread(unread) };
}
