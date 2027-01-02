// Which tasks of a run start now and in what order, and what each of the others waits for, is decided as the shell decides it. The plan
// and the state of its run are drawn together; the shell is handed the state as the log it keeps and as what its judges would say.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import type { TaskId } from "../../payload/ts/core/ids.ts";
import { type QuestionNow, type RunAtAStart, startOrderOf } from "../../payload/ts/domain/admission/start-order.ts";
import type { TaskStart, TaskWait } from "../../payload/ts/domain/admission/types.ts";
import { tasksToStartNow, writersFree } from "../../payload/ts/domain/admission/who-starts.ts";
import { type FollowedBranch, fullTestRunIsDue, noStartWhileAFullTestRunIsDue, placesBeforeTheNextFullTestRun } from "../../payload/ts/domain/landing/full-test-runs.ts";
import { readPlan } from "../../payload/ts/domain/plan/reader.ts";
import type { Plan, ReviewQuestion, Task } from "../../payload/ts/domain/plan/types.ts";
import { circlesIn } from "../../payload/ts/domain/plan/waits.ts";
import type { TaskState } from "../../payload/ts/domain/run/types.ts";
import { REVIEW_QUESTIONS, TASK_COLUMNS } from "../../payload/ts/formats/documents/tasks-table.ts";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { documentOf } from "../formats/documents/reading.ts";
import { idOf } from "../formats/samples.ts";
import { at } from "../support/rule-cases.ts";
import { type Draws, some } from "../support/seeded.ts";
import { plans, row } from "./plans.ts";
import { comparison } from "./tool.ts";

const LIBRARIES = [
  "run.sh", "plan-read.sh", "plan.sh", "reader.sh", "line.sh", "log.sh", "proof.sh", "scale.sh", "prose.sh", "roots.sh", "units.sh", "fill.sh", "follow.sh", "owed.sh",
].map((name) => `payload/scripts/lib/${name}`);

// ---- the plans

const STEPS_OF: Readonly<Record<string, readonly string[]>> = {
  build: ["4", "4", "7"], prototype: ["4", "3"], test: ["5", "5", "6", "7"], verify: ["5"], walk: ["5", "7"], review: ["6", "6", "5", "8"], doc: ["6", "7", "8"], integrate: ["8"], correction: ["8"], close: ["9"],
};
const FILES = [
  "src/a.ts", "src/b.ts", "src/c.ts", "src/*.ts", "src/", "src/a.ts!", "b.lock!", "b.lock", "*.lock", "src/b.ts, b.lock!", "./src/a.ts", "tests/a.test.ts", "CHANGELOG.md", "README.md, .claude/rules/a.md", "CHANGELOG.md, src/c.ts", "none", "",
] as const;
const RECORDS = ["record/w/a.md", "record/w/a.md", "record/w/b.md", "record/w/c.md!"] as const;
const QUESTIONS = ["evidence", "structure", "adversarial", "adversarial,structure", "evidence,structure"] as const;
const KINDS = ["build", "build", "build", "build", "build", "build", "test", "review", "review", "review", "doc", "integrate", "integrate", "correction", "walk", "close", "verify", "prototype"] as const;
/** A plan of every kind of task; one of many that build, of which several may start at once and the lines of work behind them differ; or one that ends on a merge. */
type Shape = "mixed" | "wide" | "ends-on-a-merge";
function planOf(one: Draws["pick"], below: Draws["below"], shape: Shape): string {
  const isWide = shape === "wide";
  const count = isWide ? 5 + below(5) : 2 + below(7);
  const rows = Array.from({ length: count }, (_, index) => {
    const kind = one(shape === "ends-on-a-merge" ? (index === count - 1 ? ["integrate"] : ["build", "build", "review", "verify", "walk"]) : isWide && below(5) > 0 ? ["build"] : KINDS);
    const earlier = (): string => (index === 0 ? "" : `T${1 + below(index)}`);
    const does = `Dig${kind === "review" && below(4) > 0 ? ` · questions: ${one(QUESTIONS)}` : ""}`;
    const files = below(3) === 0 || ["build", "prototype", "correction"].includes(kind) ? one(FILES) : one(RECORDS);
    return row([
      `T${index + 1}`, one(STEPS_OF[kind] ?? []), kind, does, one(["", "", "", "", "", earlier(), earlier(), earlier(), earlier(), ...(isWide ? [] : [`T${1 + below(count)}`, "ext:dns", "approval:release", "approval:pond"])]), one(["5", "30", "30", "45 min", "120", "60", ""]),
      "AC-1.1", files, "record/w/a.md",
    ]);
  });
  // Of two lines of work as long the lower number goes first, and not the higher place, so some tables are not in the order of the numbers.
  return [
    "---", "canonical_sdlc_version: 15", `rigor: ${one(["single", "double"])}`, `scale: ${one(["task", "wave", "epic"])}`, ...(below(4) === 0 ? ["regression: no"] : []), "---", "",
    "## Tasks", "", row(TASK_COLUMNS), row(TASK_COLUMNS.map(() => "---")), ...(below(3) === 0 ? rows.toReversed() : rows), "",
  ].join("\n");
}

// ---- the state of a run

/** A moment of a run, with what limits the agents that write: the landings since the last full test run, the tasks at work, and a number of agents. */
interface Moment {
  readonly text: string;
  readonly at: RunAtAStart;
  readonly branch: FollowedBranch;
  /** Of other tasks than the plan's, so that how many there are is free of what its tasks do. */
  readonly open: readonly TaskId[];
  readonly atMost: number;
  readonly atWork: number;
}
const COMMIT = idOf("commit", "a".repeat(40));
const TESTED = idOf("commit", "c".repeat(40));
const PROSE = /^(?:(?:CHANGELOG|README|CLAUDE)\.md|\.bionic\/.*|\.claude\/rules\/.*|tests\/timing\.tsv)$/;
const isOfProse = ({ files }: Task): boolean => files.length > 0 && files.every(({ path }) => PROSE.test(path));

type Is = "pending" | "working" | "landed" | "dropped";
function stateOf(id: TaskId, is: Is): TaskState {
  switch (is) {
    case "pending": return { is };
    case "working": return { is, started: { at: at(900), task: id, worktree: null } };
    case "landed": return { is, landed: { at: at(100), task: id, commit: COMMIT, how: "queue" } };
    case "dropped": return { is, dropped: { at: at(100), task: id, reason: "not needed", direction: null } };
  }
}
const ANSWERS: readonly QuestionNow[] = [
  { is: "not-read" }, { is: "not-read" }, { is: "covered" }, { is: "covered" }, { is: "covered" }, { is: "failing", waits: "fix" }, { is: "failing", waits: "ruling" }, { is: "failing", waits: "confirming-reading" },
  { is: "not-covered", owes: "reading" }, { is: "not-covered", owes: "release-check" },
];
/** How far the tasks of a run are: those that build, and those that follow on them. At the end most is done but for the merge and what follows it. */
const PHASES: readonly { readonly steps: readonly RunAtAStart["run"]["step"][]; readonly early: readonly Is[]; readonly late: readonly Is[] }[] = [
  { steps: [4, 4, 4, 4, 4, 4, 5, 3], early: ["pending", "pending", "pending", "working", "landed", "dropped"], late: ["pending", "pending", "pending", "pending", "working", "dropped", "landed"] },
  { steps: [5, 6, 7, 8, 8, 9], early: ["landed", "landed", "landed", "landed", "working", "dropped", "pending"], late: ["pending", "pending", "pending", "pending", "working", "dropped", "landed"] },
  { steps: [8, 8, 8, 8, 9, 7], early: ["landed"], late: ["landed", "landed", "landed", "landed", "landed", "landed", "dropped", "working", "pending"] },
];
/**
 * The shell counts a landing of prose as one until the places run out, and then no more, so it may offer fewer tasks at once than there are
 * places, and the others on its next look. Such landings are drawn only where the places would run out.
 */
function branchOf(open: number, { step, planIsApproved }: Pick<FollowedBranch, "step" | "planIsApproved">, below: Draws["below"]): FollowedBranch {
  const [isCounted, count, landed, underWay] = [below(2) === 0, 1 + below(5), below(3), below(12) === 0];
  const changes = isCounted && landed + open >= count && below(2) === 0 ? "prose" : "code";
  const since = Array.from({ length: landed }, (_, index) => ({ commit: idOf("commit", String(index).repeat(40)), changes } as const));
  return {
    setting: isCounted ? { when: "after-landings", count } : { when: "end" }, head: COMMIT, command: "tests/run.sh", underWay, said: [{ kind: "full-test-run", run: { commit: TESTED, at: at(50), passed: true }, failedBefore: false, since }],
    sinceTheBase: since, step, planIsApproved, buildIsOpen: true, taskCanStart: true, work: null,
  };
}
function momentOf(text: string, plan: Plan, one: Draws["pick"], below: Draws["below"], phases: typeof PHASES): Moment {
  const all = [...plan.tasks.values()];
  const phase = one(phases);
  const isAtTheEnd = phase === PHASES.at(-1);
  const states = all.map((task): readonly [Task, Is] => {
    const is = one(task.kind === "build" || task.kind === "prototype" ? phase.early : phase.late);
    return [task, is === "landed" && (task.kind === "review" || (isAtTheEnd && task.step > 7)) ? "pending" : is];
  });
  // The record may not say yet that an agent started, and an open entry of the agent list says it then.
  const unsaid = new Set(states.filter(([, is]) => is === "working" && below(4) === 0).map(([{ id }]) => id));
  const halt = { at: at(7), words: "stop for now", direction: { how: "permission-prompt", call: idOf("tool-call", "c") } } as const;
  const step = one(phase.steps);
  const approved = new Set([...(below(20) === 0 ? [] : ["plan"]), ...(below(isAtTheEnd ? 6 : 2) === 0 ? [] : ["release"]), ...(below(2) === 0 ? ["pond"] : [])]);
  const open = [idOf("task", "T90"), idOf("task", "T91")].slice(below(3));
  const branch = branchOf(open.length, { step, planIsApproved: approved.has("plan") }, below);
  return {
    text, branch, open, atMost: 1 + below(4), atWork: below(3),
    at: {
      plan, withAnAgent: unsaid, ofProse: new Set(all.filter(isOfProse).map(({ id }) => id)),
      run: {
        step, halt: below(20) === 0 ? halt : null,
        tasks: new Map(states.map(([{ id }, is]) => [id, stateOf(id, unsaid.has(id) ? "pending" : is)])), reviews: [],
      },
      approved,
      questions: new Map(below(isAtTheEnd ? 4 : 3) === 0 !== isAtTheEnd ? REVIEW_QUESTIONS.map((question) => [question, { is: "covered" }]) : REVIEW_QUESTIONS.map((question) => [question, one(ANSWERS)])),
      head: one(["passed", "passed", "passed", "passed", "passed", "released-over", "failed", "changed-since", "not-known", "run-elsewhere", "never-run"]),
      isHeldByATestRun: noStartWhileAFullTestRunIsDue.decide({ due: fullTestRunIsDue.decide(branch), timed: { is: "none" } }) !== null,
      decisions: below(6) === 0 ? [{ decision: idOf("decision", "D1"), holds: [one(all).id] }] : [],
    },
  };
}
/** A plan whose tasks wait for each other in a circle never stands, so no run is of one. */
function momentsOf(text: string, one: Draws["pick"], below: Draws["below"], phases = PHASES): readonly Moment[] {
  const reading = readPlan(documentOf(text));
  if (!reading.valid || reading.plan.tasks.size === 0 || circlesIn(reading.plan, { begun: [], landed: [], dropped: [] }).length > 0) return [];
  return [momentOf(text, reading.plan, one, below, phases)];
}
/** The same moment where every question was read and nobody can tell what that came to, which the shell says of them all at once. */
const ofNothingKnown = ({ at: now, ...rest }: Moment): Moment => ({ ...rest, at: { ...now, questions: new Map(REVIEW_QUESTIONS.map((question) => [question, { is: "not-known" }])) } });
const moments: readonly Moment[] = [
  ...some(41, 1, (one, below) => plans.flatMap((text) => momentsOf(text, one, below))).flat(),
  ...some(42, 140, (one, below) => momentsOf(planOf(one, below, "mixed"), one, below)).flat(),
  ...some(43, 130, (one, below) => momentsOf(planOf(one, below, "wide"), one, below, PHASES.slice(0, 1))).flat(),
  ...some(44, 180, (one, below) => momentsOf(planOf(one, below, "ends-on-a-merge"), one, below, PHASES.slice(1))).flat(),
  ...some(45, 120, (one, below) => momentsOf(planOf(one, below, one(["mixed", "ends-on-a-merge"])), one, below, PHASES.slice(1)).map(ofNothingKnown)).flat(),
];

// ---- what the shell is handed

const [HEAD, EARLIER]: readonly [string, string] = [COMMIT, "b".repeat(40)];
/** What the shell's judge says of a question: null where no reading of it is owed. */
function judgedAs(question: ReviewQuestion, now: QuestionNow): string | null {
  const line = (...rest: readonly string[]): string => ["review", question, "critic", "piece", ...rest].join(" ");
  switch (now.is) {
    case "not-read": return line("absent");
    case "covered": return null;
    case "not-known": return "its page was not read";
    case "failing": return now.waits === "confirming-reading" ? line("failing", "r.md", "unconfirmed") : line("failing", "r.md#1");
    case "not-covered": return now.owes === "reading" ? line("uncovered") : null;
  }
}
function logOf({ plan, run, approved, questions, head, decisions, withAnAgent }: RunAtAStart): string {
  const ids = [...plan.tasks.keys()];
  // A review of every question at once is offered by the shell only where code landed past the newest reading, whatever question that was
  // of. So the newest is one of a question that owes another, and where a question was never read code has landed past them all.
  const isUnread = REVIEW_QUESTIONS.some((question) => (questions.get(question)?.is ?? "not-read") === "not-read");
  const readings = [...questions].flatMap(([question, { is }]) => (is === "not-read" ? [] : [{ question, is, head: is === "not-covered" || is === "not-known" || isUnread ? EARLIER : HEAD }]));
  const started = (id: TaskId): string => `dispatch|row=${id}|name=w-${id}|brief=b|sum=s`;
  const events = [
    `step|n=${run.step}`, ...[...approved].map((name) => `approval|key=${name === "plan" ? "step3" : name}|by=me`),
    ...ids.flatMap((id) => {
      const is = run.tasks.get(id)?.is;
      return is === "landed" ? [started(id), `published|row=${id}|commit=c1|by=w`] : is === "dropped" ? [`drop|row=${id}|why=not needed`] : [];
    }),
    ...[...readings.filter(({ head: read }) => read === HEAD), ...readings.filter(({ head: read }) => read === EARLIER)]
      .map(({ question, is, head: read }) => `proof|kind=review|head=${read}|question=${question}|result=${is === "failing" ? "fail" : "pass"}|scope=piece`),
    ...(head === "never-run" ? [] : [`proof|kind=regression|head=${HEAD}|evidence=whole.log`]),
    ...ids.filter((id) => withAnAgent.has(id) || run.tasks.get(id)?.is === "working").map(started),
    ...decisions.map(({ decision, holds }) => `decision|d=${decision}|verb=put|holds=${holds.join(" ")}`),
    ...(run.halt === null ? [] : [`order|act=given|said=${run.halt.words}`]),
  ];
  const two = (number: number): string => String(number).padStart(2, "0");
  return events.map((event, index) => `run/v1|ev=${event}|at=2026-11-01T00:${two(Math.floor(index / 60))}:${two(index % 60)}Z\n`).join("");
}
function stateForTheShell({ at: now, branch, open, atMost, atWork }: Moment): string {
  const owed = REVIEW_QUESTIONS.flatMap((question) => judgedAs(question, now.questions.get(question) ?? { is: "not-read" }) ?? []);
  const isCovered = REVIEW_QUESTIONS.every((question) => now.questions.get(question)?.is === "covered");
  const [landed] = branch.said.map(({ since }) => since);
  const owesARun = typeof landed === "object" && landed.some(({ changes }) => changes === "code");
  return [
    `UNITS_LIVE_HEAD=${HEAD}`, `UNITS_READINGS_STATE='${owed.length === 0 ? "covered" : owed.join("; ")}'`, `UNITS_FACTS_STATE='${isCovered ? "covered" : "a reading is owed"}'`,
    `FLOOR='${now.head === "passed" || now.head === "released-over" ? "covered" : "uncovered\tit does not hold"}'`, `HELD=${now.isHeldByATestRun ? 0 : 1}`,
    `BATCH=${branch.setting.when === "after-landings" ? branch.setting.count : "end"}`, `STOOD=${typeof landed === "object" ? landed.length : ""}`, `DUE='${owesARun ? `whole ${HEAD}` : "-"}'`, `ROWS='${open.map((id) => `s1\tw-${id}\t${id}\t-\n`).join("")}'`,
    `AT_MOST=${atMost}`, `AT_WORK=${atWork}`, "",
  ].join("\n");
}

// ---- the two answers

/** What a task still waits for, a line each, as the shell names it. A review that waits for the code is told of the first task alone. */
function waitLines({ task, waits }: TaskStart, plan: Plan): readonly string[] {
  return withoutTheTestsOfALaterStep(waits.flatMap((wait): readonly string[] => {
    const [name, tasks] = named(wait, plan.tasks.get(task)?.kind === "review");
    return name === null ? [] : tasks.length === 0 ? [`${task} ${name} -`] : tasks.map((id) => `${task} ${name} ${id}`);
  }));
}
function named(wait: TaskWait, isReview: boolean): readonly [string | null, readonly TaskId[]] {
  switch (wait.for) {
    case "file": return [`${wait.path}!`, [wait.task]];
    case "decision": return [`approval:${wait.decision}`, []];
    // The shell offers no task then, and tells of it once for them all.
    case "halt": case "full-test-run": return [null, []];
    case "dependency": {
      const { dependency: on, tasks } = wait;
      switch (on.on) {
        case "task": return [on.task, tasks];
        case "approval": return [`approval:${on.name}`, tasks];
        case "outside": return [`ext:${on.name}`, tasks];
        case "earlier-steps": return ["step", tasks];
        case "full-test-run": return ["proof:regression", tasks];
        case "reviews": return ["proof:review", tasks];
        case "merge": return ["merge", tasks];
        case "code": return isReview ? ["live:head", tasks.slice(0, 1)] : ["head", tasks];
      }
    }
  }
}
/** Of a task whose step is not reached the shell does not say that the full tests are to pass, for it would have to work that out. */
const withoutTheTestsOfALaterStep = (lines: readonly string[]): readonly string[] =>
  (lines.some((line) => line.endsWith(" step -")) ? lines.filter((line) => !line.endsWith(" proof:regression -")) : lines);

interface Started {
  /** The tasks that start now, in their order, each with who does it. */
  readonly start: readonly string[];
  /** Those an agent is started for, where a number of agents may write at once and some do. */
  readonly within: readonly string[];
  /** Nothing before the plan is approved and its work has begun, when the shell asks for none. */
  readonly waits: readonly string[];
}
const BY = { "orchestrator": "o", "writing-agent": "w", "read-only-agent": "r" } as const;
function ours({ at: now, branch, open, atMost, atWork }: Moment, order = startOrderOf(now)): Started {
  const { plan } = now;
  const beforeTheTestRun = placesBeforeTheNextFullTestRun({ branch, open })?.free ?? null;
  const places = writersFree({ allowed: null, atWork, beforeTheTestRun });
  const free = writersFree({ allowed: { atMost, by: "principal" }, atWork, beforeTheTestRun });
  return {
    start: tasksToStartNow({ plan, order, places }).map(({ task, by }) => `${task} ${BY[by]}`),
    within: tasksToStartNow({ plan, order, places: free }).flatMap(({ task, by }) => (by === "orchestrator" ? [] : [task])),
    waits: now.approved.has("plan") && now.run.step >= 4 ? [...new Set(order.flatMap((one) => waitLines(one, plan)))].toSorted() : [],
  };
}
function shells(out: string): Started {
  const of = (name: string): readonly string[] => out.split("\n").filter((line) => line.startsWith(`${name} `)).map((line) => line.slice(name.length + 1));
  const waits = of("wait").map((line): readonly [string, string] => {
    const [id = "", on = "", writer = ""] = line.split("\t");
    if (on.startsWith("live:head")) return [id, `${id} live:head ${/\b(T[0-9]+) (?:is open|goes first)/.exec(on)?.[1] ?? "-"}`];
    return [id, `${id} ${on.startsWith("step:") ? "step" : on.replace(/^(proof:\w+): .*$/, "$1")} ${writer}`];
  });
  const byTask = [...Map.groupBy(waits, ([id]) => id).values()].map((lines) => lines.map(([, line]) => line));
  return { start: of("start").map((line) => line.replace("\t", " ")), within: of("within"), waits: [...new Set(byTask.flatMap(withoutTheTestsOfALaterStep))].toSorted() };
}

describe("TASK-ORDER", () => {
  test("the moments hold every kind of wait, and tasks that start for each who does them", () => {
    const waits = new Set(moments.flatMap(({ at: now }) => startOrderOf(now)).flatMap((one) => one.waits).map((wait) => (wait.for === "dependency" ? wait.dependency.on : wait.for)));
    expect([...waits].toSorted()).toEqual(["approval", "code", "decision", "earlier-steps", "file", "full-test-run", "halt", "merge", "outside", "reviews", "task"]);
    const starts = moments.map((one) => ours(one).start);
    for (const by of Object.values(BY)) expect(starts.filter((lines) => lines.some((line) => line.endsWith(` ${by}`))).length).toBeGreaterThan(8);
    expect(starts.filter((lines) => lines.length > 1).length).toBeGreaterThan(30);
    expect(starts.filter((lines) => lines.length > 2).length).toBeGreaterThan(10);
    const places = moments.map(({ branch, open }) => String(placesBeforeTheNextFullTestRun({ branch, open })?.free ?? null));
    for (const free of ["null", "0", "1", "2", "3"]) expect(places.filter((one) => one === free).length).toBeGreaterThan(8);
  });

  describe("the tasks that start, their order, and what the others wait for", () => comparison<Moment, Started>({
    commit: FINAL_BUILD, load: LIBRARIES, inputs: moments, limit: 900, parts: 4,
    given: (moment) => ({ files: { ".bionic/docs/plans/a.plan.md": moment.text, "log": logOf(moment.at), "state": stateForTheShell(moment) } }),
    ask: `
      p=.bionic/docs/plans/a.plan.md; l="$(reader_log $p)" && mkdir -p "\${l%/*}" && cp log "$l" && . ./state || exit 9
      _units_floor_kept() { printf '%s' "$FLOOR"; }
      follow_hold() { FOLLOW_BATCH="$BATCH" FOLLOW_STOOD="$STOOD" FOLLOW_DUE=""; return "$HELD"; }
      _follow_due() { printf '%s\\n' "$DUE"; }
      _fill_rows() { FOLLOW_ROWS="$ROWS"; }
      detach_able() { :; }
      fill_writers_open() { cat; }
      fill_ready_tagged $p | sed 's/^/start /'
      fill_ready_set $p "$AT_MOST" "$AT_WORK" | sed 's/^/within /'
      ! fill_ledger_live $p || units_waiting $p "$(fill_step_token $p)" | sed 's/^/wait /'`,
    read: ({ out, err, rc }) => {
      if (rc === 9 || err !== "") throw new Error(`the shell did not answer, status ${rc}: ${err}`);
      return shells(out);
    },
    ours: (moment) => ours(moment),
    // The line of work that waits for a task is forgotten, so the tasks start by their numbers alone.
    fault: (moment) => ours(moment, startOrderOf(moment.at).toSorted((one, other) => Number(one.task.slice(1)) - Number(other.task.slice(1)))),
  }));
});
