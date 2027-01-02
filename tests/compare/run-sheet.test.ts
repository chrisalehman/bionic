// The figures of the run's sheet of values are the shell's: what became of the tasks and the minutes they came to, how many were at work at
// once, what is left of each, and the longest line of them. The shell's own functions are handed what its readers would have read of the
// same made run, and both answer in whole minutes.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import type { TaskId } from "../../payload/ts/core/ids.ts";
import { secondsOf } from "../../payload/ts/core/time.ts";
import { startOrderOf } from "../../payload/ts/domain/admission/start-order.ts";
import type { TaskStart } from "../../payload/ts/domain/admission/types.ts";
import { readPlan } from "../../payload/ts/domain/plan/reader.ts";
import type { Plan } from "../../payload/ts/domain/plan/types.ts";
import { longestLineOf, measuredBy, minutesLeft } from "../../payload/ts/domain/report/forecast.ts";
import { atWorkAtOnce, timeAtWork, timeTakenBy, workAdded, workDone } from "../../payload/ts/domain/report/work.ts";
import type { RunState, TaskState } from "../../payload/ts/domain/run/types.ts";
import { TASK_COLUMNS } from "../../payload/ts/formats/documents/tasks-table.ts";
import type { RunEntry } from "../../payload/ts/formats/records/run-record.ts";
import { documentOf } from "../formats/documents/reading.ts";
import { idOf } from "../formats/samples.ts";
import { at } from "../support/rule-cases.ts";
import { some } from "../support/seeded.ts";
import { comparison } from "./tool.ts";

const RELEASED = "2f45ba49298db9fa3de56d0110d74545a5a429e7";

// ---- the made runs

interface MadeTask {
  readonly id: TaskId;
  readonly kind: string;
  readonly step: number;
  readonly needs: readonly string[];
  readonly files: string;
  readonly size: number;
  readonly is: "pending" | "working" | "landed" | "dropped";
  /** Seconds after the run began. Null where the record shows no start. */
  readonly began: number | null;
  readonly ended: number;
  readonly reportEvery: number | null;
  readonly isAdded: boolean;
  readonly isHeld: boolean;
}
interface MadeRun {
  readonly tasks: readonly MadeTask[];
  readonly plan: Plan;
  readonly run: Pick<RunState, "tasks">;
  readonly entries: readonly RunEntry[];
  readonly next: readonly TaskStart[];
}
const NOW = 20_000;
const STEP_OF: Readonly<Record<string, number>> = { build: 4, prototype: 4, verify: 5, walk: 5, review: 6, doc: 7, integrate: 8 };
const COMMIT = idOf("commit", "a".repeat(40));
const HEAD = { core: { pid: 1, startedAt: at(0) }, session: idOf("session", "own"), call: null, override: null };

function planOf(tasks: readonly MadeTask[], head: readonly string[]): Plan {
  const line = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
  const reading = readPlan(documentOf([
    "---", "canonical_sdlc_version: 15", "rigor: double", "scale: wave", ...head, "---", "", "## Tasks", "", line(TASK_COLUMNS), line(TASK_COLUMNS.map(() => "---")),
    ...tasks.map(({ id, step, kind, needs, size, files }) => line([id, String(step), kind, "dig", needs.join(", "), `${size}m`, "REQ-1", files, "none"])), "",
  ].join("\n")));
  if (!reading.valid) throw new Error(`no plan: ${Bun.inspect(reading.faults)}`);
  return reading.plan;
}
const stateOf = ({ id, is, began, ended }: MadeTask): TaskState => {
  const started = { at: at(began ?? 0), task: id, worktree: null };
  switch (is) {
    case "pending": return { is };
    case "working": return { is, started };
    case "landed": return { is, landed: { at: at(ended), task: id, commit: COMMIT, how: "queue" } };
    case "dropped": return { is, dropped: { at: at(ended), task: id, reason: "not needed", direction: null } };
  }
};
const runs = some<MadeRun>(3, 600, (pick, below) => {
  const tasks = Array.from({ length: 1 + below(9) }, (_, index): MadeTask => {
    const kind = pick(["build", "build", "build", "build", "prototype", "verify", "walk", "review", "doc", "integrate"] as const);
    const is = kind === "integrate" ? "pending" : pick(["pending", "pending", "working", "landed", "landed", "landed", "dropped"] as const);
    const began = below(NOW);
    return {
      id: idOf("task", `T${index + 1}`), kind, step: STEP_OF[kind] ?? 4, size: 5 * below(20), is,
      needs: kind === "build" || kind === "prototype" ? Array.from({ length: index }, (__, before) => `T${before + 1}`).filter(() => below(4) === 0) : [],
      files: kind === "build" || kind === "prototype" ? (below(5) === 0 ? "pack.json!" : `src/${index}.ts`) : `record/w/T${index + 1}.md`,
      began: is === "working" || (is !== "pending" && below(6) > 0) ? began : null, ended: began + 1 + below(NOW - began),
      reportEvery: below(3) === 0 ? 5 * (1 + below(8)) : null, isAdded: below(3) === 0, isHeld: below(5) === 0,
    };
  });
  // Work that needs what has not landed has not begun either, and what waits for a later row would make a circle with it.
  const sound = tasks.map((task) => ({ ...task, needs: task.needs.filter((id) => ["build", "prototype"].includes(tasks.find((other) => other.id === id)?.kind ?? "")) }));
  // A walk or a check may wait for the merge, and then it comes after it. That makes a circle where a review or a full test run waits for it too.
  const merge = sound.find(({ kind }) => kind === "integrate");
  const isAfter = below(2) === 0;
  const linked = sound.map((task) => (merge !== undefined && isAfter && ["walk", "verify"].includes(task.kind) && task.is === "pending" && below(2) === 0 ? { ...task, needs: [merge.id] } : task));
  const plan = planOf(linked, below(3) === 0 ? ["regression: no"] : []);
  const run = { tasks: new Map(linked.map((task) => [task.id, stateOf(task)])) };
  const entries = linked.flatMap(({ id, is, began, ended }): readonly RunEntry[] => [
    ...(began === null ? [] : [{ ...HEAD, at: at(began), entry: { kind: "task-started", task: id, worktree: null } } as const]),
    ...(is === "landed" ? [{ ...HEAD, at: at(ended), entry: { kind: "landed", task: id, commit: COMMIT, how: "queue" } } as const] : []),
    ...(is === "dropped" ? [{ ...HEAD, at: at(ended), entry: { kind: "task-dropped", task: id, reason: "not needed", direction: null } } as const] : []),
  ]);
  const next = startOrderOf({
    plan, run: { tasks: run.tasks, step: pick([4, 8] as const), halt: null, reviews: [] }, withAnAgent: new Set(), ofProse: new Set(), approved: new Set(["plan"]), questions: new Map(), head: "never-run",
    isHeldByATestRun: false, decisions: [],
  });
  return { tasks: linked, plan, run, entries, next };
});

// ---- the two answers

interface Figures {
  /** Tasks and minutes: planned, added, dropped, landed, then the minutes of all that was not dropped, then what is left. */
  readonly work: readonly number[];
  /** Tasks, the minutes they took and the minutes they had, then the landed ones with no start. */
  readonly timed: readonly number[];
  /** The median and the most at work at once. */
  readonly atOnce: readonly number[] | null;
  readonly left: readonly string[];
  readonly longest: number;
}
function ours({ tasks, plan, run, entries, next }: MadeRun, isMeasured = true): Figures {
  const worked = timeAtWork(entries);
  const approved = { ...plan, tasks: new Map([...plan.tasks].filter(([id]) => tasks.some((one) => one.id === id && !one.isAdded))) };
  const { planned, added } = workAdded({ plan, run: { ...run, resolutions: [], causeLinks: [] }, approvedPlans: [approved] });
  const { dropped, landed, left } = workDone({ plan, run: { ...run, resolutions: [], causeLinks: [] } });
  const landedTasks = [...plan.tasks.values()].filter(({ id }) => run.tasks.get(id)?.is === "landed");
  const timed = timeTakenBy(landedTasks, worked);
  const atOnce = atWorkAtOnce({ plan, run: { ...run, resolutions: [], causeLinks: [] } }, worked, at(NOW));
  const facts = { plan, run, next, worked, now: at(NOW), reportEvery: new Map(tasks.flatMap(({ id, reportEvery }) => (reportEvery === null ? [] : [[id, reportEvery] as const]))) };
  const minutes = minutesLeft(facts, isMeasured ? measuredBy(facts) : null, new Set(tasks.filter(({ isHeld }) => isHeld).map(({ id }) => id)));
  const line = longestLineOf(facts, minutes);
  return {
    work: [planned, added, dropped, landed].flatMap((one) => [one?.tasks ?? -1, one?.minutes ?? -1]).concat(landed.minutes + left.minutes, left.tasks, left.minutes),
    timed: [timed.tasks, timed.minutes, timed.planned, landedTasks.length - timed.tasks], atOnce: atOnce === null ? null : [atOnce.median, atOnce.most],
    left: [...minutes].map(([id, left_]) => `${id} ${left_}`), longest: line.is === "chain" ? line.minutes : -1,
  };
}
function shells(out: string): Figures {
  const [work = "", ...rest] = out.trimEnd().split("\n");
  const cells = work.split("\t");
  const numbers = (from: number, to: number): readonly number[] => cells.slice(from, to).map(Number);
  const line = rest.find((one) => /^(?:chain|none|cycle)/.test(one)) ?? "";
  return {
    work: numbers(0, 11), timed: numbers(11, 15), atOnce: cells[15] === "-" ? null : numbers(15, 17),
    left: rest.filter((one) => one.startsWith("W\t")).map((one) => one.slice(2).replace("\t", " ")), longest: line === "none" ? 0 : line.startsWith("chain") ? Number(line.split("\t")[2]) : -1,
  };
}

/** What the shell's readers print of a run: its rows, who waits for whom, and when each task was begun and landed. */
function asRead({ tasks, entries, next, plan }: MadeRun): Readonly<Record<string, string>> {
  const epoch = (seconds: number): number => secondsOf(at(seconds));
  const lines = (rows: readonly (readonly (string | number)[])[]): string => rows.map((cells) => `${cells.join("\t")}\n`).join("");
  const worked = timeAtWork(entries);
  const STATUS = { pending: "pending", working: "active", landed: "landed", dropped: "dropped" } as const;
  return {
    "rows": lines(tasks.map(({ id, step, kind, needs, size, files, is }) => [id, step, kind, "dig", "-", needs.join(","), `${size}m`, "REQ-1", files, STATUS[is]])),
    "edges": lines(next.flatMap(({ task, waits }) => waits.flatMap((wait) => {
      const isOfCode = wait.for === "dependency" && wait.dependency.on === "code" && plan.tasks.get(task)?.kind === "review";
      return (wait.for === "file" ? [wait.task] : wait.for === "dependency" && !isOfCode ? wait.tasks : []).map((before) => [before, task, "a wait"]);
    }))),
    "launches": lines(tasks.flatMap(({ id, began, reportEvery }) => (began === null ? [] : [[id, epoch(began), reportEvery === null ? "" : reportEvery * 60]]))),
    "growth": lines(tasks.filter(({ isAdded }) => isAdded).map(({ id }) => [id, "added"])),
    "own": lines(tasks.flatMap(({ id, is }) => (is === "landed" && worked.has(id) ? [[id, "-", (worked.get(id)?.seconds ?? 0) / 60]] : []))),
    "landed": lines(tasks.filter(({ is }) => is === "landed").map(({ id, ended }) => [id, at(ended)])),
    "held": lines(tasks.filter(({ isHeld }) => isHeld).map(({ id }) => [id])),
  };
}

test("the made runs hold walks and checks on either side of the merge, with a full test run and without, and the merge's step", () => {
  const withMerge = runs.filter(({ tasks }) => tasks.some(({ kind }) => kind === "integrate") && tasks.some(({ kind, is }) => ["walk", "verify"].includes(kind) && is !== "landed" && is !== "dropped"));
  const isAfter = ({ tasks }: MadeRun): boolean => tasks.some(({ kind, needs }) => ["walk", "verify"].includes(kind) && needs.length > 0);
  const waitsForStep = ({ next }: MadeRun): boolean => next.some(({ waits }) => waits.some((wait) => wait.for === "dependency" && wait.dependency.on === "earlier-steps"));
  const isNoCircle = (run: MadeRun): boolean => ours(run).longest >= 0;
  for (const of of [withMerge.filter(({ plan }) => plan.header.fullTestRuns?.when === "never"), withMerge.filter((run) => !waitsForStep(run)), withMerge.filter((run) => isAfter(run) && isNoCircle(run))]) {
    expect(of.length).toBeGreaterThan(8);
  }
});

describe("the figures of the run's sheet of values", () => comparison<MadeRun, Figures>({
  commit: RELEASED,
  load: ["payload/scripts/lib/loader.sh", "payload/scripts/lib/time.sh", "payload/scripts/lib/plan-read.sh", "payload/scripts/lib/units.sh", "payload/scripts/lib/reader.sh", "payload/scripts/lib/patrol.sh", "hooks/poker/sitrep.sh"],
  // Its readers are replaced by what they would print of the run; what it makes of that is its own.
  ask: `
    _sitrep_reader() { :; }; _sitrep_facts_at() { :; }; past_tasks() { cat own; }; _proof_facts_awk() { cat landed; }; units_growth_said() { :; }
    bionic_need() { :; }
    rows="$(cat rows)"; launches="$(cat launches)"
    work="$(sitrep_work plan record root "$rows" "$1" "$launches" "$(cat growth)")"; work="\${work%%$'\\n'*}"
    printf '%s\\n' "$work"
    IFS=$'\\t' read -r _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ bn bo bs _ <<< "$work"
    if [ "$bn" -ge 3 ] && [ "$bs" -gt 0 ]; then ratio="$bo/$bs"; else ratio=1/1; fi
    left="$(sitrep_close_weights "$rows" "$1" "$ratio" "$(cat held)" "$launches")"
    printf '%s\\n' "$left"
    sitrep_chain plan "$rows" "$left" "$(cat edges)"`,
  inputs: runs,
  given: (run) => ({ args: [String(secondsOf(at(NOW)))], files: asRead(run) }),
  read: ({ out }) => shells(out),
  ours: (run) => ours(run),
  fault: (run) => ours(run, false),
}));
