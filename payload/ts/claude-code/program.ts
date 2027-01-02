// The whole program but its entry, which loads this file inside its catch. What stands here opens the project's store once, as the core
// starts, and hands each call to what answers it.
import { failed, type Result, succeeded } from "../core/result.ts";
import { paragraphs } from "../core/text/paragraphs.ts";
import { lateEntries } from "../events/answering.ts";
import { HANDLERS } from "../events/handlers.ts";
import { EVENT_NAMES } from "../events/table.ts";
import type { CannotRun } from "../messages/cannot-run.ts";
import { type OnHeard, startsKept } from "../operations/activation.ts";
import { projectOf } from "../operations/checkout.ts";
import { setTimers } from "../operations/monitor-timers.ts";
import { notify } from "../operations/notifications.ts";
import { clock } from "../system/clock.ts";
import { type Environment, readEnvironment } from "../system/environment.ts";
import { makeStore, type Project, type Store } from "../system/store.ts";
import { answerToolCall } from "../tool-calls/answering.ts";
import { OFFERED } from "../tool-calls/table.ts";
import { answerEntrance } from "./events-in.ts";
import { FRESH_MODEL } from "./fresh-model.ts";
import { ENTRANCES } from "./list-source.ts";
import type { Answer, IncomingCall } from "./protocol.ts";
import type { Program } from "./serve.ts";

/** The store of the project Claude Code was started in, made where it is not there yet. */
async function openStore(environment: Environment): Promise<Result<{ readonly store: Store; readonly project: Project }, CannotRun>> {
  const project = projectOf(environment);
  if (!project.ok) return failed({ why: "no-folder", name: project.error.name });
  const store = await makeStore(project.value);
  if (store.ok) return succeeded({ store: store.value, project: project.value });
  const { path, ...fault } = store.error;
  return failed({ why: "no-store", place: path, fault: "why" in fault ? fault.code ?? fault.why : fault.code });
}

/** An event's entrance is asked first, so a tool of the same name would never be reached. */
function answerWith(store: Store, timers: OnHeard): (call: IncomingCall, unwanted: AbortSignal, version: string | null) => Promise<Answer | null> {
  const means = { clock, store };
  const [late, starts] = [lateEntries(means), startsKept(means)];
  const heard: OnHeard = (event) => { starts(event); timers(event); };
  return async (call, unwanted, version) => {
    const ofEvent = await answerEntrance(call, HANDLERS, means, unwanted, late, heard);
    if (ofEvent !== null) return ofEvent;
    const ofTool = await answerToolCall(call, { version, events: EVENT_NAMES }, { ...means, model: FRESH_MODEL }, unwanted);
    return ofTool === null ? null : { text: paragraphs(ofTool.says), failed: ofTool.failed };
  };
}

/** The program, whose own work between calls goes on until `over`. */
export async function openProgram(over: AbortSignal): Promise<Program> {
  const environment = readEnvironment();
  const opened = await openStore(environment);
  const offered = async () => [...ENTRANCES, ...OFFERED];
  if (!opened.ok) return { offered, answer: opened };
  const { store, project } = opened.value;
  const timers = await setTimers({ clock, store, over, project, longestCall: environment.longestShellCall, send: (one) => notify(one, over) });
  return { offered, answer: succeeded(answerWith(store, timers)) };
}
