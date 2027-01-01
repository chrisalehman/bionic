// What makes a session active, for each event and tool that does it. The activation is recorded before the page that asks for it is
// opened, since none of bionic's rules holds in a session without that entry.
import type { SessionId, ToolCallId } from "../core/ids.ts";
import { mainSkillActivates } from "../domain/agents/rules.ts";
import type { SessionState } from "../domain/agents/types.ts";
import type { Refusal } from "../domain/declared.ts";
import { addEntry, type ChangeResult } from "../formats/change.ts";
import { sessionRecord } from "../formats/records/session-record.ts";
import type { DeclaredMessage } from "../messages/message.ts";
import { readEnvironment } from "../system/environment.ts";
import type { Working } from "./apply.ts";
import { byThisCore } from "./caller.ts";
import { sessionOf } from "./sessions.ts";
import { runningVersion } from "./tools/setup.ts";

/** What is said as a page is opened. Where a part is left out there is nothing of it. */
export interface Opening {
  readonly refusals?: readonly Refusal[];
  readonly notice?: DeclaredMessage | null;
}
interface Opened {
  readonly session: SessionId;
  /** The name the main skill was called by. */
  readonly page: string;
  /** Null where the page was typed, which is no tool call. */
  readonly toolCall: ToolCallId | null;
}

/**
 * Records that the session is active from here on, where it is not yet, and says what came of it. In a session whose record cannot be
 * read whole no guardrail could decide, so its page is not opened either, with the reason that reading gave.
 */
export async function activate({ session, page, toolCall }: Opened, working: Working): Promise<ChangeResult> {
  let state: SessionState;
  try {
    state = await sessionOf(session, working.store);
  } catch (fault) {
    return { gave: "failed", why: fault instanceof Error ? fault.message : String(fault) };
  }
  if (!mainSkillActivates.decide({ page, session: state })) return { gave: "done" };
  return byThisCore(working, (by) => addEntry(sessionRecord, { session }, { ...by, session, call: toolCall, override: null, entry: { kind: "session-activated", page } }));
}

/** Which bionic runs here, for the principal to see. Where that is not known nothing is shown, and the page is opened all the same. */
export function versionLine(): DeclaredMessage | null {
  const version = runningVersion(readEnvironment());
  return version.ok ? { message: "setup-version", facts: version.value } : null;
}
