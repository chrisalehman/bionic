// What is seen of the project and the machine before an agent starts: the readiness probe, made and recorded for the guardrail on an
// agent's start and for whoever asks for it by name. Whether an agent may start on what it found is the domain's to say.
import type { SessionId } from "../core/ids.ts";
import type { ReadinessProbe } from "../domain/agents/types.ts";
import { entriesOfKind } from "../domain/run/entries.ts";
import { type SessionEntry, sessionRecord } from "../formats/records/session-record.ts";
import { takesAFile } from "../system/files.ts";
import { COMMANDS } from "../system/git.ts";
import { coresOfTheMachine, freeDiskAt, memoryOfTheMachine } from "../system/load.ts";
import type { Store } from "../system/store.ts";
import { failsOnUnread, idsKept, recordAt } from "./kept.ts";
import { ask } from "./git-answers.ts";
import { livingAmong } from "./sessions.ts";

/** What the session's last probe found. Null where it made none. */
export const lastProbeOf = async (session: SessionId, store: Store): Promise<ReadinessProbe | null> =>
  entriesOfKind(await recordAt(sessionRecord, { session }, store, failsOnUnread), "readiness-probed").at(-1) ?? null;

/** What is found now, as the entry that records it. `project` is the project's own folder, and not that of a worktree made for a task. */
export async function probedNow({ session, project }: { readonly session: SessionId; readonly project: string }, store: Store): Promise<Extract<SessionEntry["entry"], { readonly kind: "readiness-probed" }>> {
  const others = (await idsKept(sessionRecord.place, store)).filter((one) => one !== session);
  const [ofProject, ofState, branch, commit, changes, living, cores, freeDiskKb] = await Promise.all([
    takesAFile(project), takesAFile(store.state.path), ask(COMMANDS.branchAt(project)), ask(COMMANDS.commitAt(project, { name: "HEAD" })), ask(COMMANDS.status(project)),
    livingAmong(others, store), coresOfTheMachine(), freeDiskAt(project),
  ]);
  return {
    kind: "readiness-probed", canWrite: { project: ofProject, stateFolder: ofState }, branch, commit, uncommitted: changes?.length ?? null,
    otherSessions: living.size, cores, memoryKb: memoryOfTheMachine(), freeDiskKb,
  };
}
