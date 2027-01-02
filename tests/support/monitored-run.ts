// A run of a session on the disk as the monitor meets it, with the clock and the sender a test hands in, and what a pass left of it.
import { join } from "node:path";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { replaceValue } from "../../payload/ts/formats/change.ts";
import { type MachineSettings, machineSettings } from "../../payload/ts/formats/home-store/machine-settings.ts";
import { monitorPass } from "../../payload/ts/formats/home-store/monitor-pass.ts";
import { turnRequest } from "../../payload/ts/formats/home-store/turn-request.ts";
import type { RunEntry } from "../../payload/ts/formats/records/run-record.ts";
import type { SessionEntry } from "../../payload/ts/formats/records/session-record.ts";
import { apply } from "../../payload/ts/operations/apply.ts";
import { failsOnUnread, valueAt } from "../../payload/ts/operations/kept.ts";
import type { Send } from "../../payload/ts/operations/monitor.ts";
import type { Clock } from "../../payload/ts/system/clock.ts";
import type { Store } from "../../payload/ts/system/store.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World } from "../start/planted.ts";
import { git } from "./host.ts";
import { keepLines, lineOf, SESSION } from "./recorded-session.ts";
import { approvalOfPlan, beginRun, keepInRun, planAt, put, repositoryWorld, RUN } from "./run-on-disk.ts";
import { at } from "./rule-cases.ts";

/** A clock that stands at a moment until it is moved. What waits by it is done once it was moved as far. */
export interface HandedClock extends Clock {
  readonly move: (by: number) => void;
  /** How much still waits by it. */
  readonly waiting: () => number;
}
export function handed(seconds: number): HandedClock {
  let now = seconds;
  const waiting = new Set<{ readonly until: number; readonly work: () => void }>();
  return {
    now: () => at(now), passed: () => now,
    after: (wait, work) => { const one = { until: now + wait, work }; waiting.add(one); return () => { waiting.delete(one); }; },
    move: (by) => {
      now += by;
      for (const one of [...waiting].filter(({ until }) => until <= now)) if (waiting.delete(one)) one.work();
    },
    waiting: () => waiting.size,
  };
}

// ---- the run

export const TESTS = "sh all-tests.sh";
export const CONFIGURATION = `regression-command: ${TESTS}\n`;
export const session = idOf("session", SESSION);
export type Told = RunEntry["entry"];

/** Two tasks, of which the second waits for the first. */
export const TASKS = ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T2 | 4 | build | Fill it | T1 | 30 | - | b.ts | - |"];
/** The plan of a run whose branch is the project's `main`. */
export function planText(base: string, head: readonly string[] = [], tasks: readonly string[] = TASKS): string {
  return [
    "---", "scale: wave", "rigor: single", "working-branch: main", `base-sha: ${base}`, ...head, "---", "## Tasks", "",
    "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
    ...tasks, "",
  ].join("\n");
}
export interface Setting {
  /** Lines of the plan's head beside the usual ones. */
  readonly head?: readonly string[];
  /** The rows of its tasks, where they are not the usual two. */
  readonly tasks?: readonly string[];
  /** What the run's record holds after the yes to the plan. */
  readonly run?: readonly Told[];
  readonly session?: readonly SessionEntry["entry"][];
  readonly configuration?: string;
}
/** A run at its fourth step, begun at the moment 0. Everything else that is given happened a second later. */
export function runUnderWay({ head = [], tasks = TASKS, run = [], session: entries = [], configuration = CONFIGURATION }: Setting = {}): World {
  const one = repositoryWorld();
  put(join(one.project, ".bionic/config.yaml"), configuration);
  beginRun(one, at(0), planText(git(one.project, "rev-parse", "HEAD"), head, tasks));
  keepInRun(one, at(1), [...approvalOfPlan(one), { kind: "step-taken", step: 4 }, ...run]);
  keepLines(one, [lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) }), ...entries.map((entry) => lineOf(at(1), entry))]);
  return one;
}
export const workingAt = (store: Store, seconds: number) => ({ clock: handed(seconds), store, over: new AbortController().signal });

export const started = (agentCall: string, task: string | null, brief: string | null = null): SessionEntry["entry"] => ({
  kind: "agent-started", agentCall: idOf("tool-call", agentCall), name: null, role: "implementor", run: idOf("run", RUN),
  task: task === null ? null : idOf("task", task), worktree: null, brief: brief === null ? null : idOf("document", brief),
});
export const taskStarted = (task: string, worktree: string | null = null): Told => ({ kind: "task-started", task: idOf("task", task), worktree: worktree === null ? null : idOf("worktree", worktree) });
export const requestedIn = async (one: World) => (await valueAt(turnRequest, { session }, await storeOf(one), failsOnUnread))?.at ?? null;
export const lastPassOf = async (one: World) => valueAt(monitorPass, { session }, await storeOf(one), failsOnUnread);
export const ownFile = (one: World, name: string): string => join(one.project, ".bionic/state/sessions", SESSION, name);
/** Something the session has to do from the first second on. */
export const LATE = { kind: "answer-was-late", event: "before-shell-command" } as const;
export const LATE_ACTION = `late-answer-is-told ${LATE.event}`;
/** A run in which nothing is to be done: an agent is at its one task that can go on. */
export const atWork = (): World => runUnderWay({ run: [taskStarted("T1")], session: [started("c1", "T1")] });

// ---- the phone

/** The sender of a test: it keeps what it was given, and says of each why it did not go, or that it went. */
export function sender(...answers: readonly (string | null)[]) {
  const sent: string[] = [];
  const left = [...answers];
  const send: Send = async ({ about }) => { sent.push(about.join()); return left.shift() ?? null; };
  return { sent, send };
}

const TO: NonNullable<MachineSettings["notifications"]> = { topicFile: "/none/topic", topicName: "TOPIC", titlePrefix: "", reader: { is: "confirmed", topic: digestOf(new Uint8Array()) } };
export const question = (id: string): Told => ({ kind: "open-question-asked", question: idOf("open-question", id), words: `May ${id}?`, about: null });
export async function withPhone(one: World): Promise<World> {
  await apply(replaceValue(machineSettings, {}, { sharePercent: 50, coresKeptBack: 1, notifications: TO }), workingAt(await storeOf(one), 0));
  return one;
}
