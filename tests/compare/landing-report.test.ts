// The landing report is the shell's, figure for figure as each prints it: how many tasks landed and how, how long that took and what the
// time went into, for all of them and for each, and how many of them were landed by hand between two moments. Both are handed the same
// run, the shell as its own log and the new code as entries: the log of a real run, and made ones.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { parseTimestamp, secondsOf, type Timestamp } from "../../payload/ts/core/time.ts";
import { landingReport } from "../../payload/ts/domain/report/landings.ts";
import { type RecordedRun, upToItsEnd } from "../../payload/ts/domain/report/run-of-a-report.ts";
import type { RunEntry } from "../../payload/ts/formats/records/run-record.ts";
import { type LandingsAsked, linesOfLandings } from "../../payload/ts/operations/tools/report-accounts.ts";
import { worded } from "../../payload/ts/tool-calls/answering.ts";
import { idOf } from "../formats/samples.ts";
import { at } from "../support/rule-cases.ts";
import { some } from "../support/seeded.ts";
import { comparison, type Said } from "./tool.ts";

const RELEASED = "2f45ba49298db9fa3de56d0110d74545a5a429e7";
const FIXTURE = join(import.meta.dir, "../fixtures/run-2.15.0");
const REAL_PLAN = "bionic/docs/plans/epic-23-bionic-tech-debt/wave-66-asked-first-only-yours.plan.md";

// ---- the runs

interface Asked {
  /** The shell's log of the run. */
  readonly log: string;
  readonly plan: string;
  readonly since: Timestamp | null;
  readonly until: Timestamp | null;
}
const PLAN = "---\ncanonical_sdlc_version: 15\nwave: w\n---\n\n## Tasks\n\n| id | step | kind | task | deps | size |\n|---|---|---|---|---|---|\n| T1 | 4 | build | a task | — | 10 min |\n";

/** One made run: tasks that start, are ready, are tested, come back and land, by the queue or by hand, a few seconds or minutes apart. */
const drawn = some<Asked>(7, 140, (pick, below) => {
  const lines: string[] = [];
  let [now, commits, next] = [0, 0, 1];
  // Whole quarters of a minute are where two ways to round a figure part.
  const goOn = (): void => { now += pick([15 * (1 + below(20)), 1 + below(700)]); };
  const say = (event: string, fields: string): void => { lines.push(`run/v1|ev=${event}|${fields}|at=${at(now)}`); };
  const commit = (): string => { commits += 1; return `c${commits}`; };
  const tasks = new Map<string, "working" | "ready" | { readonly merge: string } | "back">();
  if (below(6) > 0) say("approval", "key=step3|by=A Person");
  for (let i = 0; i < 45; i += 1) {
    goOn();
    const open = [...tasks];
    const [task, is] = open[below(open.length)] ?? [null, null];
    if (task === null || is === null || (next < 9 && below(4) === 0)) {
      if (next === 9) break;
      const begun = `T${next}`;
      next += 1;
      say("dispatch", `row=${begun}|name=${begun}`);
      tasks.set(begun, "working");
      continue;
    }
    if (is === "working" && below(7) === 0) {
      say("cancel", `of=dispatch|row=${task}|name=${task}|made=1`);
      goOn();
      say("dispatch", `row=${task}|name=${task}`);
    } else if (is === "working" && below(4) === 0) {
      say("published", `row=${task}|commit=${commit()}|kind=hand`);
      tasks.delete(task);
    } else if (is === "working" || is === "back" || (is === "ready" && below(6) === 0)) {
      say("ready", `row=${task}|name=${task}|commit=${commit()}`);
      tasks.set(task, "ready");
    } else if (is === "ready") {
      const merge = commit();
      say("check", `state=start|row=${task}`);
      say("candidate", `row=${task}|base=b|commit=${merge}|cause=first`);
      tasks.set(task, { merge });
    } else if (below(5) < 2) {
      say("returned", `row=${task}|why=${pick(["lint", "conflict", "refused"] as const)}`);
      tasks.set(task, "back");
    } else {
      say("published", `row=${task}|commit=${is.merge}|kind=queue`);
      tasks.delete(task);
    }
  }
  const end = (): Timestamp | null => (below(2) === 0 ? null : at(below(now + 600)));
  return { log: `${lines.join("\n")}\n`, plan: PLAN, since: end(), until: end() };
});
const REAL = { log: readFileSync(join(FIXTURE, "run.log"), "utf8"), plan: readFileSync(join(FIXTURE, REAL_PLAN), "utf8").replace(/^wave: .*$/m, "wave: w") };
/** The moment both are asked at, after the last line of each log. */
const NOW = at(100 * 24 * 3600);

/**
 * What a line of the shell's log tells, as an entry of the record. What tells nothing of a landing is left out. The shell counts a landing's
 * tests from the line that opens its check, which comes before the merge is made, so that line stands for the merge.
 */
function entriesIn(log: string): readonly RunEntry[] {
  const lines = log.split("\n").filter((line) => line !== "").map((line) => new Map(line.split("|").slice(1).map((field) => [field.slice(0, field.indexOf("=")), field.slice(field.indexOf("=") + 1)])));
  const withNoFiles = new Set(lines.filter((line) => line.get("ev") === "published" && line.get("kind") === "record").map((line) => line.get("row")));
  const commit = (of: string | undefined) => idOf("commit", Bun.SHA1.hash(of ?? "", "hex"));
  const toldBy = (line: ReadonlyMap<string, string>): RunEntry["entry"] | null => {
    const [row, kind] = [line.get("row"), line.get("kind")];
    if (line.get("ev") === "approval" && line.get("key") === "step3") return { kind: "approval-given", of: "plan", documents: [], commit: null, early: false, direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } };
    if (line.get("ev") === "hand" && line.get("what") === "bypass") return { kind: "manual-action", action: "the landing line was gone round", reason: "the log gives none" };
    if (row === undefined || !/^T\d+$/.test(row)) return null;
    const task = idOf("task", row);
    switch (line.get("ev")) {
      case "dispatch": return { kind: "task-started", task, worktree: withNoFiles.has(row) ? null : idOf("worktree", row) };
      case "cancel": return line.get("of") === "dispatch" && line.has("made") ? { kind: "task-dropped", task, reason: "begun anew", direction: null } : null;
      case "ready": return { kind: "task-ready", task, commit: commit(line.get("commit")) };
      case "check": return line.get("state") === "start" ? { kind: "landing-prepared", task, commit: commit(line.get("commit")), base: commit("base"), how: "queue" } : null;
      case "returned": return { kind: "landing-returned", task, reason: line.get("why") ?? "" };
      case "published": return kind === "queue" || kind === "hand" || kind === "record" ? { kind: "landed", task, commit: commit(line.get("commit")), how: kind === "hand" ? "by-hand" : "queue" } : null;
      default: return null;
    }
  };
  return lines.flatMap((line) => {
    const [when, entry] = [parseTimestamp(line.get("at") ?? ""), toldBy(line)];
    return when.ok && entry !== null ? [{ at: when.value, core: { pid: 1, startedAt: at(0) }, session: idOf("session", "s"), call: null, override: null, entry }] : [];
  });
}
function runOf(log: string): RecordedRun {
  const entries = entriesIn(log);
  const begun = { at: entries[0]?.at ?? at(0), core: { pid: 1, startedAt: at(0) }, session: idOf("session", "s"), bionic: "3.0.0", plan: "/p", project: "/", recordFolder: "/r", beginsAgain: false };
  return upToItsEnd({ run: idOf("run", "w"), begun, entries, replyUses: new Map(), sessions: [], kept: { records: new Map(), joins: new Map(), used: new Map() }, testRuns: new Map(), now: NOW });
}
/**
 * Whether a median stands exactly halfway between two figures. The shell adds up fractions of a minute to find it, and their last digit then
 * decides which of the two it prints. So such a run is left out. A task's own time is no such sum, and the runs that are kept have all ties of it.
 */
function hasHalfwayMedian({ log }: Asked): boolean {
  const { medianMinutes, threeQuartersMinutes, medianParts } = landingReport.decide({ run: runOf(log), among: null });
  const halves = [medianMinutes, threeQuartersMinutes, ...Object.values(medianParts ?? {})].map((minutes) => (minutes ?? 0) * 20);
  return halves.some((one) => Math.abs(one - Math.round(one)) < 1e-6 && Math.round(one) % 2 === 1);
}
const made = drawn.filter((one) => !hasHalfwayMedian(one)).slice(0, 60);
const inputs: readonly Asked[] = [{ ...REAL, since: null, until: null }, ...made];

// ---- what they answer

interface Figures {
  readonly landed: readonly [queue: number, byHand: number];
  /** The median, three quarters and the slowest, then the medians of waiting, tests and work done again. */
  readonly times: readonly string[];
  /** Each landing in the order of its moment: its minutes and their three parts, or that it was by hand. */
  readonly tasks: readonly string[];
  /** What was landed or done by hand in the span that was asked for, and the moment that begins at, where one is known. */
  readonly inTheSpan: readonly [byHand: number, since: string];
}

const figuresOf = (line: string | undefined): readonly string[] => [...(line ?? "").matchAll(/([\d.]+) min/g)].map(([, figure]) => figure ?? "");
const NO_TIMES = Array.from({ length: 6 }, () => "0.0");
function ours({ log, since, until }: Asked, isOfTheSpan = true): Figures {
  const asked: LandingsAsked = { tasks: true, byHand: isOfTheSpan ? { since, until } : { since: at(0), until: null } };
  const lines = worded({ did: true, says: linesOfLandings(runOf(log), asked) }).says.flatMap((line) => line.split("\n"));
  const numberIn = (pattern: RegExp): number => Number(lines.flatMap((line) => pattern.exec(line)?.[1] ?? [])[0] ?? 0);
  const [landed, byHand] = [numberIn(/^(\d+) tasks? landed/), numberIn(/, (\d+) of them by hand/)];
  const times = figuresOf(lines.find((line) => line.startsWith("From ready")));
  return {
    landed: [landed - byHand, byHand], times: times.length === 0 ? NO_TIMES : times,
    tasks: lines.flatMap((line) => {
      const task = /^(T\d+) landed at/.exec(line)?.[1];
      return task === undefined ? [] : [`${task} ${line.includes("by hand") ? "by hand" : figuresOf(line).join(" ")}`];
    }),
    inTheSpan: [numberIn(/^(\d+) actions? by hand/), /counted from ([^ ,]+)(?:, when the plan was approved,)? to /.exec(lines.join("\n"))?.[1] ?? "none"],
  };
}
function shells({ out }: Said): Figures {
  const found = (pattern: RegExp): readonly string[] => {
    const [, ...groups] = pattern.exec(out) ?? [];
    if (groups.length === 0) throw new Error(`the shell did not print ${pattern.source}: ${out}`);
    return groups;
  };
  const rows = [...out.matchAll(/^(T\d+) (queue|hand) .*?landed=(\S+) minutes=(\S+) .*?queued=(\S+) gate=(\S+) suites=(\S+) rework=(\S+)/gm)];
  // Where it counts from the log's first line, the shell prints no moment.
  const from = /^hand-holds window: since (\S+Z)/m.exec(out)?.[1] ?? "none";
  return {
    landed: [Number(found(/queue=(\d+)/)[0]), Number(found(/ hand=(\d+)/)[0])],
    // No made run was admitted to run tests, so the shell counts no time as waiting for that, and the tests have all of it.
    times: [...found(/median=([\d.]+)m p75=([\d.]+)m max=([\d.]+)m/), ...found(/^parts: queued median=([\d.]+)m/m), ...found(/suites median=([\d.]+)m/), ...found(/rework median=([\d.]+)m/)],
    tasks: rows.map(([, row, kind, , minutes, queued, , suites, rework]) => `${row} ${kind === "hand" ? "by hand" : [minutes, queued, suites, rework].join(" ")}`),
    inTheSpan: [Number(found(/by-hand=(\d+)/)[0]), from],
  };
}

test("the made runs hold what the report tells of: each way to land, landings sent back, and both ends of a span", () => {
  expect(made.length).toBe(60);
  for (const event of ["kind=hand", "kind=queue", "ev=returned", "ev=cancel"]) expect(made.filter(({ log }) => log.includes(event)).length).toBeGreaterThan(20);
  for (const [since, until] of [[true, true], [true, false], [false, true], [false, false]]) expect(made.filter((one) => (one.since !== null) === since && (one.until !== null) === until).length).toBeGreaterThan(5);
});

describe("the landing report", () => comparison<Asked, Figures>({
  commit: RELEASED,
  load: [],
  ask: `
    git init -q; mkdir -p .bionic/tmp; export BIONIC_NOW_EPOCH="$1"; shift
    bash "$SHELL_TREE/hooks/session-poker.sh" landing-report --rows --hand-holds "$@" .bionic/docs/plans/epic-x/w.plan.md`,
  inputs,
  given: ({ log, plan, since, until }) => ({
    args: [String(secondsOf(NOW)), ...(since === null ? [] : ["--since", since]), ...(until === null ? [] : ["--until", until])],
    files: { ".bionic/docs/plans/epic-x/w.plan.md": plan, ".bionic/docs/record/w/run.log": log },
  }),
  read: shells,
  ours: (one) => ours(one),
  fault: (one) => ours(one, false),
  parts: 2,
}));
