// The whole program but its entry, which loads this file inside its catch. What stands here opens the project's store once, as the core
// starts, and hands each call to what answers it.
import { failed, type Result, succeeded } from "../core/result.ts";
import { paragraphs } from "../core/text/paragraphs.ts";
import { lateEntries } from "../events/answering.ts";
import { HANDLERS } from "../events/handlers.ts";
import type { CannotRun } from "../messages/cannot-run.ts";
import { clock } from "../system/clock.ts";
import { type Environment, readEnvironment } from "../system/environment.ts";
import { gitFolderOver } from "../system/paths.ts";
import { makeStore, type Store } from "../system/store.ts";
import { answerToolCall } from "../tool-calls/answering.ts";
import { OFFERED } from "../tool-calls/table.ts";
import { answerEntrance } from "./events-in.ts";
import { ENTRANCES } from "./list-source.ts";
import type { Answer, IncomingCall } from "./protocol.ts";
import type { Program } from "./serve.ts";

/** The store of the project Claude Code was started in, made where it is not there yet. */
async function openStore({ project, claudeHome }: Environment): Promise<Result<Store, CannotRun>> {
  if (!project.ok) return failed({ why: "no-folder", name: project.error.name });
  if (!claudeHome.ok) return failed({ why: "no-folder", name: claudeHome.error.name });
  const store = await makeStore({ folder: project.value, gitFolder: gitFolderOver(project.value), claudeHome: claudeHome.value });
  if (store.ok) return store;
  const { path, ...fault } = store.error;
  return failed({ why: "no-store", place: path, fault: "why" in fault ? fault.code ?? fault.why : fault.code });
}

/** An event's entrance is asked first, so a tool of the same name would never be reached. */
function answerWith(store: Store): (call: IncomingCall, unwanted: AbortSignal) => Promise<Answer | null> {
  const means = { clock, store };
  return async (call, unwanted) => {
    const ofEvent = await answerEntrance(call, HANDLERS, means, unwanted, lateEntries(means));
    if (ofEvent !== null) return ofEvent;
    const ofTool = await answerToolCall(call, means, unwanted);
    return ofTool === null ? null : { text: paragraphs(ofTool.says), failed: ofTool.failed };
  };
}

export async function openProgram(): Promise<Program> {
  const store = await openStore(readEnvironment());
  return { offered: async () => [...ENTRANCES, ...OFFERED], answer: store.ok ? succeeded(answerWith(store.value)) : store };
}
