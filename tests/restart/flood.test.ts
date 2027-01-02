// Whether a guardrail's answer is on time while the monitor's pass is made in the same process: the core as it ships is started through
// the stub with a run whose record is large, and checks are sent to it without pause while passes go on. How long an answer may take is
// what the event itself is given, so the test is no measure of a machine: a core that waits, by however many files and programs, is on
// time under any load a person works with, and one that computes or reads in one piece is not.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { statSync } from "node:fs";
import { loadavg } from "node:os";
import { join } from "node:path";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { deadlineOf } from "../../payload/ts/events/table.ts";
import { instead, planted, session, SHIPPED } from "../start/planted.ts";
import type { Heard } from "../stub/claude-code.ts";
import { lastPassOf, runUnderWay, started, taskStarted, type Told } from "../support/monitored-run.ts";
import { keptAt, SESSION } from "../support/recorded-session.ts";
import { keepInRun, RUN } from "../support/run-on-disk.ts";
import { at } from "../support/rule-cases.ts";

/** How many checks are on their way at once, each followed by the next as soon as it is answered. */
const AT_ONCE = 4;
/** Entries enough for a record far longer than a run leaves. */
const ENTRIES = 20_000;
/** The passes that must have been made while checks were sent. */
const PASSES = 3;
const TOLD: Told = { kind: "pending-action-told", action: "ready-task-is-started", about: "a task whose name is as long as the sentences that stand in a record" };

interface Flood {
  /** What one check was answered before any pass was made. */
  readonly alone: Heard;
  readonly answers: readonly { readonly heard: Heard; readonly seconds: number }[];
}
/** Sends checks to this plugin's core without pause until so many passes were made, or the seconds are over. */
async function flood(plugin: string, atMost: number): Promise<Flood & { readonly passes: number; readonly bytes: number }> {
  const one = runUnderWay({ run: [taskStarted("T1")], session: [started("c1", "T1")], configuration: "watch-interval: 1s\n" });
  keepInRun(one, at(2), Array.from({ length: ENTRIES }, () => TOLD));
  const claude = session(plugin, { session: SESSION }, one);
  let sent = 0;
  const check = () => claude.happened("PreToolUse", "Write", { tool_use_id: `toolu_flood${sent += 1}`, tool_name: "Write", tool_input: { file_path: join(one.project, "a.ts"), content: "1\n" } });
  try {
    const alone = await check();
    const answers: Flood["answers"][number][] = [];
    const moments = new Set<string>();
    const began = performance.now();
    const isOver = (): boolean => moments.size >= PASSES || performance.now() - began > atMost * 1000;
    const lane = async (): Promise<void> => {
      while (!isOver()) {
        const from = performance.now();
        const heard = await check();
        answers.push({ heard, seconds: (performance.now() - from) / 1000 });
        const pass = await lastPassOf(one);
        if (pass !== null) moments.add(`${pass.at} ${pass.tookMs}`);
      }
    };
    await Promise.all(Array.from({ length: AT_ONCE }, lane));
    return { alone, answers, passes: moments.size, bytes: statSync(keptAt(one, runRecord.place, { run: RUN })).size };
  } finally {
    await claude.close();
  }
}

describe("FLOOD", () => {
  const allowed = deadlineOf("before-file-write");
  test("each check sent while passes go over a large record is answered as it is without one, inside the time its event has", async () => {
    const { alone, answers, passes, bytes } = await flood(SHIPPED, 90);
    const slowest = Math.max(...answers.map(({ seconds }) => seconds));
    console.log(`flood: ${answers.length} checks, ${passes} passes, a record of ${bytes} bytes, the slowest answer after ${slowest.toFixed(2)} s of ${allowed} s, at a load of ${loadavg()[0]?.toFixed(1)}`);
    expect([alone.entries.map(({ came }) => came), alone.decision, alone.reasons]).toEqual([["answer"], "none", []]);
    expect(passes).toBeGreaterThanOrEqual(PASSES);
    expect(answers.length).toBeGreaterThanOrEqual(passes);
    expect(answers.filter(({ heard }) => JSON.stringify(heard) !== JSON.stringify(alone))).toEqual([]);
    expect(slowest).toBeLessThan(allowed);
  }, 150_000);
  test("a pass that computes in one piece makes an answer late, and the flood shows it", async () => {
    const blocking = planted({ "ts/operations/monitor.ts": instead("  goesOn(means);\n  const slots", `  for (const until = means.clock.passed() + ${allowed + 2}; means.clock.passed() < until;);\n  goesOn(means);\n  const slots`) });
    const { alone, answers } = await flood(blocking, allowed + 4);
    expect([alone.entries.map(({ came }) => came), alone.decision, alone.reasons]).toEqual([["answer"], "none", []]);
    expect(Math.max(...answers.map(({ seconds }) => seconds))).toBeGreaterThan(allowed);
  }, 90_000);
});
