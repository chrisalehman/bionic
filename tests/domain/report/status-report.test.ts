// The status report and the run's sheet of values: what each value is worked out from, by made runs with no file and no clock.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { TaskId } from "../../../payload/ts/core/ids.ts";
import { timeAtWork } from "../../../payload/ts/domain/report/work.ts";
import type { RunEntry } from "../../../payload/ts/formats/records/run-record.ts";
import { idOf } from "../../formats/samples.ts";
import { at } from "../../support/rule-cases.ts";

// ---- the runs these cases are of

type Said = RunEntry["entry"];
const MINUTE = 60;
const OWN = idOf("session", "session-own");
const COMMIT = idOf("commit", "a".repeat(40));
const entryHead = { core: { pid: 1, startedAt: at(0) }, session: OWN, call: null, override: null };
/** An entry so many minutes after the run began. */
const after = (minutes: number, entry: Said): RunEntry => ({ ...entryHead, at: at(minutes * MINUTE), entry });
const [T1, T2, T3] = [idOf("task", "T1"), idOf("task", "T2"), idOf("task", "T3")];
const started = (task: TaskId): Said => ({ kind: "task-started", task, worktree: null });
const landed = (task: TaskId): Said => ({ kind: "landed", task, commit: COMMIT, how: "queue" });
const dropped = (task: TaskId): Said => ({ kind: "task-dropped", task, reason: "not needed", direction: null });

// ---- the time agents were at work

describe("the time a task was worked on", () => {
  test("goes from its first start to its landing, through a start again and a landing that came back", () => {
    const entries = [
      after(0, started(T1)), after(10, { kind: "task-ready", task: T1, commit: COMMIT }), after(12, { kind: "landing-returned", task: T1, reason: "red" }),
      after(20, started(T1)), after(50, landed(T1)),
    ];
    expect(timeAtWork(entries).get(T1)).toEqual({ began: at(0), seconds: 50 * MINUTE, since: null, landedAt: at(50 * MINUTE) });
  });
  test("stops when the task is dropped, and goes on when it is started again", () => {
    const entries = [after(0, started(T1)), after(10, dropped(T1)), after(40, started(T1)), after(45, landed(T1))];
    expect(timeAtWork(entries).get(T1)).toEqual({ began: at(0), seconds: 15 * MINUTE, since: null, landedAt: at(45 * MINUTE) });
  });
  test("ends with the first landing, whatever was written of the task after it", () => {
    const entries = [after(0, started(T1)), after(5, landed(T1)), after(9, started(T1)), after(30, landed(T1))];
    expect(timeAtWork(entries).get(T1)).toEqual({ began: at(0), seconds: 5 * MINUTE, since: null, landedAt: at(5 * MINUTE) });
  });
  test("is open for a task at work, and is not known of one that landed and was never started", () => {
    const times = timeAtWork([after(3, started(T1)), after(4, landed(T2)), after(5, dropped(T3))]);
    expect([...times]).toEqual([[T1, { began: at(3 * MINUTE), seconds: 0, since: at(3 * MINUTE), landedAt: null }]]);
  });
});
