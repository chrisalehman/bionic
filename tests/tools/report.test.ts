// The tool that says where a run stands, called as Claude calls it: each value it tells of a run at work, everything the record holds under
// the principal's name, an agent bionic cannot name with the tool that stops it, the full test run that is due with its command, a test run
// that passed and does not count yet, each call that gets no report, and the same call after the core was ended.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync, renameSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import { documentCopy } from "../../payload/ts/formats/claims/document-copy.ts";
import { read } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { localMoment } from "../../payload/ts/system/clock.ts";
import { TABLE } from "../../payload/ts/tool-calls/table.ts";
import { idOf, samplesOf } from "../formats/samples.ts";
import { session, SHIPPED, type World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { git } from "../support/host.ts";
import { keepJoin, keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { keepTestRun } from "../support/recorded-run.ts";
import { approvalOfPlan, beginRun, committed, keepBrief, keepInRun, keepWorktree, planAt, put, repositoryWorld, RUN } from "../support/run-on-disk.ts";
import { ALONE, inSession, PAYMENTS, REFUNDS, twoRuns } from "../support/two-runs.ts";
import { ruled } from "../support/tool-answers.ts";
import { valueOf } from "../support/value-of.ts";

const LIMIT = 60_000;
type Entry = RunEntry["entry"];
/** A moment so many minutes after one that is over, for what a report says of an open run ends now. */
const at = (minutes: number): Timestamp => valueOf(timestampAt(1_798_704_000 + 60 * minutes));
const TESTS = "sh all-tests.sh";
const T = (id: string) => idOf("task", id);
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } as const;

// ---- the world

interface Setting {
  readonly head?: readonly string[];
  readonly run?: readonly Entry[];
  readonly list?: readonly SessionEntry["entry"][];
}
const plan = (base: string, more: readonly string[]): string => [
  "---", "canonical_sdlc_version: 15", "scale: wave", "rigor: double", "working-branch: main", `base-sha: ${base}`, "requirements: specs/pond.requirements.md", ...more, "---", "## Goal", "", "A pond that holds", "its water.", "", "## Tasks", "",
  "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
  "| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T2 | 4 | build | Plant the reeds | - | 30 | - | b.ts | - |", "| T3 | 4 | build | Build the jetty | T2 | 20 | - | c.ts | - |", "| T4 | 4 | build | Set the bench | - | 10 | - | d.ts | - |", "",
  "## Test design", "", "| requirement | approach | criterion | test-type | test | fails-when | task |", "| --- | --- | --- | --- | --- | --- | --- |", "| REQ-1 | fill it | AC-1 | live | - | it leaks | T1 |", "| REQ-1 | fill it | AC-2 | live | - | it smells | T2 |", "",
].join("\n");
const headOf = ({ project }: World) => idOf("commit", git(project, "rev-parse", "HEAD"));
/** A project whose run builds: one task landed, one at work with its agent, one that waits for it and one that may start. */
function atWork({ head: more = [], run = [], list = [] }: Setting = {}): World {
  const one = repositoryWorld();
  const base = headOf(one);
  put(join(one.project, ".bionic/config.yaml"), `regression-command: ${TESTS}\n`);
  put(join(one.project, ".bionic/docs/specs/pond.requirements.md"), "# A pond\n\n## It holds water\n\nThe pond stays full in summer.\n\n### REQ-1 Fill it\n\nIt is filled.\n");
  beginRun(one, at(0), plan(base, more));
  keepInRun(one, at(10), [...approvalOfPlan(one), { kind: "step-taken", step: 4 }]);
  keepInRun(one, at(20), [{ kind: "task-started", task: T("T1"), worktree: idOf("worktree", "w1") }, { kind: "task-started", task: T("T2"), worktree: idOf("worktree", "w2") }]);
  const landed = idOf("commit", committed(one.project, { "a.ts": "1" }));
  keepInRun(one, at(40), [{ kind: "task-ready", task: T("T1"), commit: landed }]);
  keepInRun(one, at(50), [{ kind: "landed", task: T("T1"), commit: landed, how: "queue" }, ...run]);
  keepWorktree(one, "w2", "reeds", at(20));
  keepBrief(one, "b2", "Expected artifact: .bionic/docs/record/T2.md", "Cadence: 15 min");
  keepLines(one, [
    lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }), lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) }),
    lineOf(at(20), { kind: "agent-started", agentCall: idOf("tool-call", "toolu_reeds"), name: "reeds", role: "bionic:implementor", run: idOf("run", RUN), task: T("T2"), worktree: idOf("worktree", "w2"), brief: idOf("document", "b2") }),
    ...list.map((entry) => lineOf(at(30), entry)),
  ]);
  keepJoin(one, "toolu_reeds", "a0000000000000002", at(21));
  return one;
}
/** The tests have the zone UTC, which is that of the moments they name, and so has the program they start. */
const claudeIn = (one: World, id = SESSION): ClaudeCode => session(SHIPPED, { session: id, env: { TZ: "UTC" } }, one);
async function statusIn(claude: ClaudeCode, given: Readonly<Record<string, unknown>> = {}): Promise<string> {
  const { result } = await claude.call(`${OWN_TOOL}report_status`, given);
  if (result.failed) throw new Error(result.text);
  return result.text;
}
/** What the tool says of this world to a session of its own. */
async function statusOf(one: World, given: Readonly<Record<string, unknown>> = {}): Promise<string> {
  await using claude = claudeIn(one);
  return await statusIn(claude, given);
}
/** The line that begins so, with those that stand in under it. */
function told(text: string, start: string): readonly string[] {
  const lines = text.split("\n");
  const from = lines.findIndex((line) => line.startsWith(start));
  if (from < 0) throw new Error(`no line begins with ${start}:\n${text}`);
  const under = lines.slice(from + 1);
  const end = under.findIndex((line) => !line.startsWith("  "));
  return [lines[from] ?? "", ...under.slice(0, end < 0 ? undefined : end)];
}

// ---- where a run stands

const ASKED: Entry = { kind: "open-question-asked", question: idOf("open-question", "q1"), words: "How deep is the pond to be?", about: null };

describe("a run at work", () => {
  test("the report says where it stands: its tasks, its agents, its criteria, what waits and what the next step lacks", async () => {
    const text = await statusOf(atWork({ run: [ASKED] }));
    expect(text).toContain(`The run ${RUN}, `);
    expect(told(text, "What it is for")).toEqual(["What it is for: A pond that holds its water."]);
    expect(told(text, "Step:")).toEqual(["Step: 4"]);
    expect(told(text, "Tasks (")).toEqual(["Tasks (4):", `  - T1 · landed ${localMoment(at(50))} · Dig the pond`, "  - T2 · at work · Plant the reeds", "  - T3 · not begun · Build the jetty", "  - T4 · not begun · Set the bench"]);
    expect(told(text, "Tasks that may start now")).toEqual(["Tasks that may start now: T4"]);
    expect(told(text, "Tasks that wait")).toEqual(["Tasks that wait (1):", "  - T3 waits for T2"]);
    expect(told(text, "Agents at work")).toEqual(["Agents at work (1):", `  - reeds · bionic:implementor · T2 · started ${localMoment(at(20))}`]);
    expect(told(text, "Tasks waiting to land")).toEqual(["Tasks waiting to land, in their order: none"]);
    expect(told(text, "Criteria:")).toEqual(["Criteria: 0 of 2 shown. nothing shows AC-1, AC-2"]);
    expect(told(text, "What the reviews found")).toEqual(["What the reviews found that is open: none"]);
    expect(told(text, "Last full test run")).toEqual(["Last full test run: none gave a result"]);
    expect(told(text, "Questions open to the principal: 1")).toHaveLength(1);
    expect(told(text, "Step 5 is the next")[0]).toMatch(/^Step 5 is the next, and it lacks [1-9]\d* of the [1-9]\d* things it asks:$/);
    expect(text).not.toMatch(/Halted since|Agents that bionic cannot tell|could not read all/);
  }, LIMIT);

  test("the report gives each figure with what it measures", async () => {
    const one = atWork({ head: ["forecast: 90m", "goals: Landing is fast · median under 30 min (landing-report)"], run: [ASKED, { kind: "manual-action", action: "pump", reason: "dry", direction: null }] });
    keepInRun(one, at(52), [{ kind: "walk-recorded", criteria: ["AC-1"], environments: [], commit: headOf(one), passed: true, file: join(one.project, ".bionic/docs/record/walk.md") }]);
    const text = await statusOf(one);
    expect(told(text, "Steps (")).toContain("  - 4 · under way · 4 tasks");
    expect(told(text, "Plan approved")[0]).toBe(`Plan approved: ${localMoment(at(10))} — when the principal approved the plan first`);
    expect(told(text, "Forecast:")[0]).toContain(`90 min, ends ${localMoment(at(100))}, by the plan's own forecast`);
    expect(told(text, "Landed:")[0]).toContain("1 task, 30 min");
    expect(told(text, "Work landed")[0]).toContain("33%");
    expect(told(text, "Left:")[0]).toContain("3 tasks, 60 min");
    expect(told(text, "Last landing")[0]).toContain(localMoment(at(50)));
    expect(told(text, "Time the landed tasks took")[0]).toContain("30 min for 1 task the plan gave 30 min");
    expect(told(text, "Longest line")[0]).toContain("T2, then T3: 50 min");
    expect(told(text, "Done by hand")[0]).toContain("1 — ");
    expect(told(text, "Questions open to the principal (")).toEqual(["Questions open to the principal (1):", `  - “How deep is the pond to be?” (q1, put ${localMoment(at(50))}). It waits for the principal. It holds nothing back.`]);
    expect(told(text, "Goals of the plan")).toEqual(["Goals of the plan (1):", "  - Landing is fast, measured by median under 30 min: met, 10 min from ready to landed, the median of 1 landing"]);
    expect(told(text, "Sections of the requirements")).toEqual(["Sections of the requirements (1):", "  - It holds water: on course, 1 of 2 shown, open in REQ-1 · The pond stays full in summer."]);
    expect(told(text, "Time of a landing")[0]).toContain("10 min as the median");
    expect(told(text, "Landings:")[0]).toContain("1, 0 sent back");
    expect(told(text, "Planned:")[0]).toContain("not known, for no copy of the approved plan can be read");
  }, LIMIT);

  test("with a copy of the plan as it was approved the report says what was planned and what was added since", async () => {
    const one = atWork();
    const approved = readFileSync(planAt(one));
    put(keptAt(one, documentCopy.place, { digest: digestOf(new Uint8Array(approved)) }), approved.toString("utf8"));
    writeFileSync(planAt(one), approved.toString("utf8").replace("| T4 | 4 |", "| T5 | 4 | build | Mend the pump | - | 15 | - | e.ts | - |\n| T4 | 4 |"));
    const text = await statusOf(one);
    expect(told(text, "Planned:")[0]).toContain("4 tasks, 90 min");
    expect(told(text, "Added:")[0]).toContain("1 task, 15 min");
    expect(told(text, "Added tasks by their reason")).toEqual(["Added tasks by their reason (1):", "  - T5 · by the orchestrator's own call · Mend the pump"]);
  }, LIMIT);

  test("a question of what the record knows more of is told with what it holds back and what it waits on", async () => {
    const asks = (question: string, about: Extract<Entry, { kind: "open-question-asked" }>["about"]): Entry => ({ kind: "open-question-asked", question: idOf("open-question", question), words: `${question}?`, about });
    const text = await statusOf(atWork({ run: [asks("q1", { is: "approval", approval: "design", changes: "design" }), asks("q2", { is: "limit", task: T("T1") }), asks("q3", { is: "delivery" })] }));
    const [, design, limit, delivery] = told(text, "Questions open to the principal (");
    expect(design).toEndWith("). It waits for the principal. It holds back the change to the design.");
    expect(limit).toEndWith("). It waits for nobody any more: the landing of its task settled it. It holds nothing back. Close it with bionic's tool question_close.");
    expect(delivery).toContain("). It waits for the close of the run, and for no word of the principal's until then. ");
  }, LIMIT);

  test("asked for one line it gives that line alone", async () => {
    const text = await statusOf(atWork(), { line: true });
    expect(text.split("\n")).toHaveLength(1);
    expect(text).toMatch(new RegExp(`^${RUN}: 1 of 4 tasks landed · 0 questions on the principal · 0 on the run's own record · expected to end `));
  }, LIMIT);

  test("a plan with a fault is said to have it, and the rest is told", async () => {
    const one = atWork();
    writeFileSync(planAt(one), readFileSync(planAt(one), "utf8").replace("| T4 | 4 | build |", "| T4 | 4 | no-kind |"));
    const text = await statusOf(one);
    expect(text).toMatch(/could not read all of it[^]*- the plan has 1 fault, /);
    expect(told(text, "Tasks (")[0]).toBe("Tasks (3):");
    expect(await statusOf(one, { line: true })).toMatch(/ · not all of it could be read$/);
    expect(text).toMatch(/the plan it is judged by has one fault, told with this[^]*no-kind/);
  }, LIMIT);
});

test("a design that is gone and a brief that cannot be read are named, for criteria and the expected end rest on them", async () => {
  const one = atWork({ head: ["spec: specs/gone.spec.md"] });
  expect(await statusOf(one)).toContain("- the design is not there, so a criterion that stands there alone is left out: specs/gone.spec.md");
  expect(await statusOf(one)).not.toContain("the brief of the agent");
  put(join(one.project, ".bionic/state/runs", RUN, "b2/document.md"), "no head\n");
  expect(await statusOf(one)).toContain("- the brief of the agent reeds cannot be read, so what it is to do and when it reports is not known");
}, LIMIT);

// ---- under the principal's name

/** An entry of each kind that stands under the principal's name, as the samples of the record have it, and with a yes that was given at the prompt. */
function directedEntries(): readonly Entry[] {
  const entries = samplesOf(runRecord).flatMap(({ bytes }) => { const file = read(runRecord, { ok: true, value: bytes }); return file.ok ? file.value.entries.map(({ entry }) => entry) : []; });
  const kinds = new Map<string, Entry>();
  for (const entry of entries) if ("direction" in entry && entry.kind !== "orchestrator-named") kinds.set(entry.kind, { ...entry, direction: PROMPT });
  return [...kinds.values()];
}
const keepDirected = (one: World, entries: readonly Entry[]): void => entries.forEach((entry, i) => keepInRun(one, at(60 + i), [entry]));

test("every entry under the principal's name is told with its moment, how it was given and how it is undone, those that count for nothing too", async () => {
  const one = atWork();
  const entries = directedEntries();
  expect(entries.length).toBeGreaterThan(15);
  keepDirected(one, entries);
  keepInRun(one, at(200), [{ kind: "approval-given", of: "plan", documents: [], commit: null, early: false, number: null, direction: { how: "waiting-reply", reply: idOf("reply", "never-shown"), said: "approve" } }]);
  const lines = told(await statusOf(one), "Recorded under the principal's name");
  // Beside these stand the direction to begin the run and the approval of its plan.
  expect(lines[0]).toBe(`Recorded under the principal's name (${entries.length + 3}):`);
  for (const [i, { kind }] of entries.entries()) {
    const line = lines.find((each) => each.startsWith(`  - ${localMoment(at(60 + i))}, by a yes at the permission prompt: `));
    expect([kind, line?.includes("Undone by ") === true || line?.includes("It counts for nothing, because ") === true]).toEqual([kind, true]);
  }
  expect(lines.at(-1)).toBe(`  - ${localMoment(at(200))}, by a reply that was waited for: approval of plan. It counts for nothing, because its question never stood whole in front of the principal.`);
}, LIMIT);

test("an approval in advance is told apart from the approval itself, and so are the ways each is taken back", async () => {
  const one = atWork();
  const given = (of: string, early: boolean): Entry => ({ kind: "approval-given", of, documents: [], commit: null, early, number: null, direction: PROMPT });
  const withdrawn = (of: string, early: boolean): Entry => ({ kind: "approval-withdrawn", of, early, direction: PROMPT });
  keepDirected(one, [given("deploy", true), given("design", false), withdrawn("deploy", true), withdrawn("design", false)]);
  const how = (i: number): string => `  - ${localMoment(at(60 + i))}, by a yes at the permission prompt: `;
  expect(told(await statusOf(one), "Recorded under the principal's name").slice(-4)).toEqual([
    `${how(0)}approval of deploy in advance. Undone by bionic's tool standing_withdraw.`,
    `${how(1)}approval of design. Undone by bionic's tool approval_record, with undo.`,
    `${how(2)}the approval of deploy in advance is taken back. Undone by giving again what it took back.`,
    `${how(3)}the approval of design is taken back. Undone by giving again what it took back.`,
  ]);
}, LIMIT);

test("a task the principal took out of the landing queue and what was done by hand on their word stand there, and what nobody had their word for does not", async () => {
  const one = atWork();
  const byHand = (action: string, direction: typeof PROMPT | null): Entry => ({ kind: "manual-action", action, reason: "its agent is gone", direction });
  keepInRun(one, at(59), [{ kind: "task-ready", task: T("T2"), commit: headOf(one) }]);
  keepDirected(one, [byHand("land T1", null), byHand("land T2", PROMPT), { kind: "landing-returned", task: T("T2"), reason: "withdrawn", direction: PROMPT }]);
  const how = (i: number): string => `  - ${localMoment(at(60 + i))}, by a yes at the permission prompt: `;
  const lines = told(await statusOf(one), "Recorded under the principal's name");
  expect(lines.slice(-2)).toEqual([
    `${how(1)}land T2, by hand, because its agent is gone. Undone by nothing: what was done by hand is undone by hand.`,
    `${how(2)}T2 is out of the landing queue, because withdrawn. Undone by bionic's tool landing_submit, once its work is to land.`,
  ]);
  expect(lines.join()).not.toContain("land T1");
}, LIMIT);

// ---- who the agents are

const startOf = (call: string, name: string): SessionEntry["entry"] =>
  ({ kind: "agent-started", agentCall: idOf("tool-call", call), name, role: "bionic:implementor", run: idOf("run", RUN), task: T("T4"), worktree: null, brief: null });

test("an agent that was joined to no start stands on the report with the tool that stops it, on the session's list or on none", async () => {
  const one = atWork({ list: [startOf("toolu_lost", "lost"), startOf("toolu_found", "found"), { kind: "agents-not-told-apart", agentCalls: [idOf("tool-call", "toolu_lost"), idOf("tool-call", "toolu_found")], agent: idOf("agent", "a0000000000000009") }] });
  const text = await statusOf(one);
  const lines = told(text, "Agents that bionic cannot tell who they are");
  expect(lines[0]).toBe("Agents that bionic cannot tell who they are (3):");
  for (const stop of ["agent_request-stop, agent lost,", "agent_request-stop, agent found,", "agent_stop-unlisted, agent a0000000000000009,"]) {
    expect([stop, lines.filter((line) => line.includes(`bionic's tool ${stop}`)).length]).toEqual([stop, 1]);
  }
  expect(told(text, "Agents at work")).toHaveLength(2);
}, LIMIT);

test("each tool the report sends its reader to is one of bionic's", async () => {
  const one = atWork({ list: [startOf("toolu_lost", "lost")] });
  keepDirected(one, directedEntries());
  const named = [...new Set((await statusOf(one)).match(/\b(?:agent|run|approval|decision|standing|instruction|criterion|task|finding|question)_[a-z]+(?:-[a-z]+)*/g))];
  expect(named.length).toBeGreaterThan(8);
  expect(named.filter((tool) => !Object.hasOwn(TABLE, tool))).toEqual([]);
}, LIMIT);

// ---- the tests

/** One run of the whole test command at the head, by the settings as they are, and how it was reported. */
const keepFullTestRun = (one: World, minute: number, as: "passed" | "failed" | "begun", { of = SESSION, worktree = "w1" } = {}): void =>
  keepTestRun(one, worktree, { session: of, from: at(minute), to: at(minute), commit: headOf(one), configuration: readFileSync(join(one.project, ".bionic/config.yaml"), "utf8"), command: TESTS, hasFailed: as === "failed", goesOn: as === "begun" });
const dropped = (...tasks: readonly string[]): readonly Entry[] => tasks.map((task) => ({ kind: "task-dropped", task: T(task), reason: "not wanted", direction: null }));
const DUE = "1 commit after the one the run began on, for as much has landed as the plan lets land between two.";
describe("the full test run", () => {
  const SENTENCE = "type `false` through the shell tool in the foreground, and the run counts with no second one";
  test("one that is due is told with its commit and the exact command, and is none once a run there gave a result", async () => {
    const one = atWork({ head: ["regression: 1"], run: dropped("T2") });
    await using claude = claudeIn(one);
    const head = headOf(one).slice(0, 12);
    const due = await statusIn(claude);
    expect(told(due, "Full test run:")).toEqual([`Full test run: due, on the commit ${head}, ${DUE}`]);
    expect(due).toContain(ruled("full-test-run-is-told", { run: "full", commit: headOf(one), command: TESTS }));
    keepFullTestRun(one, 55, "failed");
    const after = await statusIn(claude);
    expect(told(after, "Full test run:")).toEqual(["Full test run: not due, for the head of the working branch has a result"]);
    expect(told(after, "Last full test run")).toEqual([`Last full test run: it failed on the commit ${head}, ${localMoment(at(55))}`]);
    expect(after).not.toContain(SENTENCE);
  }, LIMIT);

  test("one that is due while an agent that writes is at work waits for it, and no command is told", async () => {
    const one = atWork({ head: ["regression: 1"] });
    const text = await statusOf(one);
    expect(told(text, "Full test run:")[0]).toEndWith(DUE);
    expect(text).toContain(ruled("full-test-run-waits-for-work-under-way", { commit: headOf(one), atWork: ["reeds"], ended: [], isRead: true }));
    expect(text).not.toContain(TESTS);
  }, LIMIT);

  test("one is due since nothing else can go on only where the agents of every session are known", async () => {
    const one = atWork({ head: ["regression: 5"], run: dropped("T2", "T3", "T4") });
    expect(told(await statusOf(one), "Full test run:")[0]).toEndWith("for nothing else can go on.");
    keepLines(one, [lineOf(at(2), { kind: "turn-started", turn: 1 }, ALONE)], ALONE);
    expect(told(await statusOf(one), "Full test run:")[0]).toEndWith("for nothing else can go on.");
    put(keptAt(one, sessionRecord.place, { session: ALONE }), "\n{ damaged\n\n{ more\n");
    const text = await statusOf(one);
    expect(told(text, "Full test run:")).toEqual(["Full test run: not due yet"]);
    expect(text).not.toContain(TESTS);
    expect(text).toContain(`- the record of the session ${ALONE} is damaged`);
  }, LIMIT);

  test("one that the run's own session has under way is told so to another session that asks, and no command with it", async () => {
    const one = atWork({ head: ["regression: 1"], run: dropped("T2") });
    keepLines(one, [lineOf(at(54), { kind: "turn-started", turn: 1 })]);
    await using another = claudeIn(one, ALONE);
    expect(await statusIn(another, { run: RUN })).toContain(TESTS);
    keepFullTestRun(one, 55, "begun");
    const text = await statusIn(another, { run: RUN });
    expect(told(text, "Full test run:")).toEqual(["Full test run: one is under way"]);
    expect(text).not.toContain(TESTS);
    expect(told(await statusOf(one), "Full test run:")).toEqual(["Full test run: one is under way"]);
  }, LIMIT);

  test("of a run that is closed none is said to be due", async () => {
    const one = atWork({ head: ["regression: 1"], run: dropped("T2") });
    expect(await statusOf(one)).toContain(TESTS);
    keepInRun(one, at(70), [{ kind: "run-closed", how: "finished", reason: null }]);
    const text = await statusOf(one, { run: RUN });
    expect(text).toContain("Last full test run: none gave a result");
    expect(text).not.toMatch(/^Full test run:/m);
    expect(text).not.toContain(TESTS);
  }, LIMIT);

  test("one that passed where the session has shown no failure is answered with the one sentence, and counts with no second run once one was shown", async () => {
    const one = atWork({ head: ["regression: 1"] });
    keepFullTestRun(one, 55, "passed");
    await using claude = claudeIn(one);
    const before = await statusIn(claude);
    expect(before.split(SENTENCE)).toHaveLength(2);
    expect(told(before, "Last full test run")).toEqual(["Last full test run: none gave a result"]);
    expect(told(before, "Full test run:")[0]).toContain("due, on the commit");
    keepLines(one, [lineOf(at(56), { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_false"), exitLine: "Exit code 1" })]);
    const after = await statusIn(claude);
    expect(after).not.toContain(SENTENCE);
    expect(told(after, "Last full test run")).toEqual([`Last full test run: it passed on the commit ${headOf(one).slice(0, 12)}, ${localMoment(at(55))}`]);
    expect(told(after, "Full test run:")).toEqual(["Full test run: not due, for the head of the working branch has a result"]);
  }, LIMIT);

  test("one that passed and does not count is not asked about where another session's run of the same commit shows what it would show", async () => {
    const one = atWork({ head: ["regression: 1"] });
    keepFullTestRun(one, 55, "passed");
    await using claude = claudeIn(one);
    expect(await statusIn(claude)).toContain(SENTENCE);
    keepFullTestRun(one, 57, "passed", { of: ALONE, worktree: "w2" });
    expect((await statusIn(claude)).split(SENTENCE)).toHaveLength(3);
    keepLines(one, [lineOf(at(58), { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_false"), exitLine: "Exit code 1" }, ALONE)], ALONE);
    expect(await statusIn(claude)).not.toContain(SENTENCE);
  }, LIMIT);
});

// ---- of which run

describe("the run a report is of", () => {
  const refusedIn = async (claude: ClaudeCode, given: Readonly<Record<string, unknown>> = {}): Promise<string> => {
    const { result } = await claude.call(`${OWN_TOOL}report_status`, given);
    expect(result.failed).toBe(true);
    return result.text;
  };
  test("a project with no run has none, and one with several open runs asks for the name of one", async () => {
    await using empty = claudeIn(repositoryWorld());
    expect(await refusedIn(empty)).toContain("This project has no run to report on");
    await using alone = inSession(twoRuns().where, ALONE);
    const text = await refusedIn(alone);
    expect(text).toContain(PAYMENTS);
    expect(text).toContain(REFUNDS);
  }, LIMIT);

  test("where no run is open it is of the one that was closed last, as it was at its end, and no step is said to lack a thing", async () => {
    const one = atWork();
    keepInRun(one, at(70), [{ kind: "run-closed", how: "finished", reason: null }]);
    await using claude = claudeIn(one, ALONE);
    const text = await statusIn(claude);
    expect(told(text, "Expected end")[0]).toContain(`it ended ${localMoment(at(70))}`);
    expect(told(text, "Time since the approval")[0]).toContain("60 min");
    expect(text).not.toMatch(/is the next, and it lacks|could be taken now/);
  }, LIMIT);

  test("one whose record is damaged gets no report, nor does one of whose test runs not all can be read", async () => {
    const one = atWork();
    await using claude = claudeIn(one);
    put(keptAt(one, testRuns.place, { worktree: "w1" }), "\n{ damaged\n\n{ more\n");
    expect(await refusedIn(claude, { run: RUN })).toMatch(/no report of wave-1 was made/);
    const damaged = atWork();
    writeFileSync(keptAt(damaged, runRecord.place, { run: RUN }), "\n{ damaged\n\n{ more\n");
    await using other = claudeIn(damaged);
    const text = await refusedIn(other, { run: RUN });
    expect(text).toContain(RUN);
    expect(text).not.toContain("no run to report on");
  }, LIMIT);

  test("one of which git cannot be asked gets no report, and the answer says what keeps git back", async () => {
    const one = atWork();
    await using claude = claudeIn(one);
    git(one.project, "config", "filter.one.clean", "cat");
    expect(await refusedIn(claude, { run: RUN })).toMatch(/no report of wave-1 was made.*filter\.one\.clean/s);
  }, LIMIT);

  test("an open run whose plan was taken away is not reported on as one with no tasks", async () => {
    const one = atWork();
    renameSync(planAt(one), `${planAt(one)}.away`);
    await using claude = claudeIn(one);
    const { result } = await claude.call(`${OWN_TOOL}report_status`, {});
    expect(result.text).toContain(planAt(one));
    expect(result.text).toMatch(/is not there|is gone/);
  }, LIMIT);

  test("an agent of the run may ask too", async () => {
    await using claude = claudeIn(atWork());
    const heard = await claude.happened("PreToolUse", `${OWN_TOOL}report_status`, { tool_input: {}, tool_use_id: "toolu_by_agent", agent_id: "a0000000000000002", agent_type: "bionic:implementor" });
    expect(heard.decision).not.toBe("refused");
    expect((await claude.send("report_status", {}, "toolu_by_agent")).text).toContain(`The run ${RUN}, `);
  }, LIMIT);
});

test("after the core was ended the same call gives the same answer, and no call changed the run's record", async () => {
  const one = atWork();
  await using claude = claudeIn(one);
  const record = (): string => readFileSync(keptAt(one, runRecord.place, { run: RUN }), "utf8");
  const was = record();
  const timeless = (text: string): string => text.replace(/^(?:The run|Time since|Forecast|Expected end|Tasks at once).*$/gm, "");
  const first = timeless(await statusIn(claude));
  expect(first).toContain("T1 · landed");
  await claude.endCore();
  expect(timeless(await statusIn(claude))).toBe(first);
  expect(record()).toBe(was);
}, LIMIT);
