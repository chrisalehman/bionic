// The tools that look back on a run, called as Claude calls them: what each says of a made run, each call that is refused, who may call
// them, that they write nothing of the run, and the same call after the core was ended.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync, renameSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, type World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { git } from "../support/host.ts";
import { keepRun, keepTestRun } from "../support/recorded-run.ts";
import { keepJoin, keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { approvalOfPlan, beginRun, keepInRun, planAt, put, repositoryWorld, RUN, runEntriesOf } from "../support/run-on-disk.ts";

const LIMIT = 60_000;
const minute = (minutes: number) => at(minutes * 60);
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const COMMAND = "regression-command: make test\n";
const PLAN = (base: string): string => [
  "---", "canonical_sdlc_version: 15", "scale: wave", "rigor: double", "working-branch: main", `base-sha: ${base}`, "---", "## Tasks", "",
  "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
  "| T1 | 4 | build | Dig the pond | - | 20 | - | a.ts | - |", "| T2 | 4 | build | Plant the reeds | - | 10 | - | b.ts | - |", "| T3 | 4 | build | Build the jetty | - | 30 | - | c.ts | - |", "",
].join("\n");
const T = (id: string) => idOf("task", id);

/**
 * A run of three hours that is over. T1 landed through the queue after it was sent back once; T2 landed by hand. The principal approved the
 * plan at minute 10 and answered one question, one decision was ruled as recommended, and the tests of the merge passed in five minutes.
 */
function finished(): World {
  const one = repositoryWorld();
  const head = idOf("commit", git(one.project, "rev-parse", "HEAD"));
  put(join(one.project, ".bionic/config.yaml"), COMMAND);
  beginRun(one, minute(0), PLAN(head));
  const [queue, hand] = [{ how: "queue" }, { how: "by-hand" }] as const;
  keepInRun(one, minute(5), [{ kind: "manual-action", action: "a tag was pushed", reason: "no tool does it" }]);
  keepInRun(one, minute(10), approvalOfPlan(one));
  keepInRun(one, minute(12), [{ kind: "task-started", task: T("T1"), worktree: idOf("worktree", "w1") }, { kind: "task-started", task: T("T2"), worktree: idOf("worktree", "w2") }]);
  keepInRun(one, minute(20), [{ kind: "open-question-asked", question: idOf("open-question", "q1"), words: "How deep?" }, { kind: "decision-put", decision: idOf("decision", "D1"), question: "Which form?", options: ["round", "square"], recommended: "1" }]);
  keepInRun(one, minute(26), [{ kind: "open-question-closed", question: idOf("open-question", "q1"), how: "answered" }, { kind: "decision-ruled", decision: idOf("decision", "D1"), ruling: "1", direction: PROMPT }]);
  keepInRun(one, minute(42), [{ kind: "task-ready", task: T("T1"), commit: head }]);
  keepInRun(one, minute(44), [{ kind: "landing-prepared", task: T("T1"), commit: head, base: head, ...queue }]);
  keepInRun(one, minute(47), [{ kind: "landing-returned", task: T("T1"), reason: "lint" }]);
  keepInRun(one, minute(53), [{ kind: "task-ready", task: T("T1"), commit: head }]);
  keepInRun(one, minute(54), [{ kind: "landing-prepared", task: T("T1"), commit: head, base: head, ...queue }]);
  keepInRun(one, minute(60), [{ kind: "landed", task: T("T1"), commit: head, ...queue }]);
  keepInRun(one, minute(70), [{ kind: "landed", task: T("T2"), commit: head, ...hand }]);
  keepInRun(one, minute(100), [{ kind: "manual-action", action: "the port was freed", reason: "it was stuck" }, { kind: "approval-given", of: "release", documents: [], commit: null, early: false, direction: PROMPT }]);
  keepInRun(one, minute(190), [{ kind: "run-closed", how: "finished", reason: null }]);

  const call = idOf("tool-call", "toolu_reeds");
  keepLines(one, [
    lineOf(minute(0), { kind: "session-activated", page: "canonical-sdlc" }), lineOf(minute(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) }),
    lineOf(minute(1), { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_f"), exitLine: "Exit code 1" }),
    lineOf(minute(12), { kind: "agent-started", agentCall: call, name: "reeds", role: "bionic:implementor", run: idOf("run", RUN), task: T("T1"), worktree: idOf("worktree", "w1"), brief: null }),
    lineOf(minute(42), { kind: "agent-entry-closed", agentCall: call, how: "ended" }), lineOf(minute(43), { kind: "turn-ended", turn: 1 }),
  ]);
  keepJoin(one, call, "a0000000000000002", minute(12));
  keepTestRun(one, "w1", { from: minute(54), to: minute(59), commit: head, configuration: COMMAND });
  return one;
}

const claudeIn = (one: World, id = SESSION): ClaudeCode => session(SHIPPED, { session: id }, one);
const TOOLS = ["report_time", "report_landings", "report_scorecard"] as const;
interface Heard { readonly failed: boolean; readonly lines: readonly string[] }
const ask = async (claude: ClaudeCode, tool: (typeof TOOLS)[number], given: Readonly<Record<string, unknown>> = {}): Promise<Heard> => {
  const { result: { text, failed } } = await claude.call(`${OWN_TOOL}${tool}`, given);
  return { failed, lines: text.split(/\n+/) };
};
const OF = `This is of the run ${RUN}, up to its end at ${minute(190)}.`;

const TIME = [
  OF,
  "The run has taken 3.0 h from the approval of its plan, which is counted to when it was finished.",
  "1 landing was sent back: lint (1, 0.1 h). Until each was ready again took 0.1 h, added up.",
  "Of the runs of all the tests 1 passed and 0 failed. They took 5 min together.",
  "2 landed tasks took 106 min of work against the 30 min the plan gave, which is 3.53 of it.",
  "The principal answered 1 question since the plan was approved. They stood open for 6 min, added up.",
  "1 decision was ruled since the plan was approved: 1 as recommended, 0 another way, 0 by the orchestrator.",
  "1 turn ended while the run was open. At 0 of them bionic's checks ran out of time.",
  "1 agent worked for the run, for 0.5 h added up.",
  "The record of this run holds nothing of: the time from the first review to the last fix; the waits for room on the machine; what bionic asked for; the halts.",
];
const LANDINGS = [
  OF,
  "2 tasks landed, 1 of them by hand. 1 landing was sent back.",
  "From ready to landed it took 18.0 min as the median and up to 18.0 min for three quarters of them. The slowest took 18.0 min (T1). As medians of their own, 3.0 min went into waiting in the queue, 9.0 min into tests and 6.0 min into work done again.",
  "Of the test runs on the merges 1 passed, 0 failed and 0 showed nothing. 0 commits passed after a failure with nothing changed, which a test that cannot be relied on would do.",
];
const OF_TASKS = [
  `T1 landed at ${minute(60)} after 18.0 min: 3.0 min in the queue, 9.0 min in tests, 6.0 min worked on again. It was sent back 1 time.`,
  `T2 landed at ${minute(70)} by hand, so its time from ready to landed is not known.`,
];
const SCORECARD = [
  OF,
  "Questions the principal answered since the plan was approved: 1. The target is at most 1: met.",
  "Time from the yes to the release to the last start of an agent: 0 min. The target is at most 0 min: met.",
  "The slowest landing, from ready to landed: 18 min (T1). The target is under 15 min: missed.",
  "Time those questions stood open, added up: 6 min. It has no target, for it is the principal's own.",
  "Questions put to the principal since the plan was approved: 1. It has no target, for it is the principal's own.",
  "Time in which at least one of them stood open: 6 min. It has no target, for it is the principal's own.",
];

describe("what each report says", () => {
  test("the account of time has a line for each thing the record holds and names the others, and says the same once the core was ended", async () => {
    const one = finished();
    const before = runEntriesOf(one);
    for (const again of [1, 2]) {
      await using claude = claudeIn(one);
      expect([again, await ask(claude, "report_time")]).toEqual([again, { failed: false, lines: TIME }]);
      expect(await ask(claude, "report_scorecard")).toEqual({ failed: false, lines: SCORECARD });
      expect(await ask(claude, "report_landings", { tasks: true })).toEqual({ failed: false, lines: [...LANDINGS, ...OF_TASKS] });
    }
    expect(runEntriesOf(one)).toEqual(before);
  }, LIMIT);

  test("the landing report has a line for each task only where they are asked for, and what was done by hand between the two moments that were named, or since the plan was approved", async () => {
    const one = finished();
    await using claude = claudeIn(one);
    const byHand = async (given: Readonly<Record<string, unknown>>) => (await ask(claude, "report_landings", { manualActions: true, ...given })).lines.slice(LANDINGS.length);
    expect((await ask(claude, "report_landings")).lines).toEqual(LANDINGS);
    const END = `${minute(190)}, when the run ended`;
    const PORT = "- the port was freed: it was stuck";
    expect(await byHand({})).toEqual([`What was done by hand is counted from ${minute(10)}, when the plan was approved, to ${END}.`, "2 actions by hand: 1 landing, 1 recorded as done by hand.", PORT]);
    expect(await byHand({ until: minute(99) })).toEqual([`What was done by hand is counted from ${minute(0)}, when the run began, to ${minute(99)}.`, "2 actions by hand: 1 landing, 1 recorded as done by hand.", "- a tag was pushed: no tool does it"]);
    expect(await byHand({ since: minute(70), tasks: true })).toEqual([`What was done by hand is counted from ${minute(70)} to ${END}.`, "1 action by hand: 1 recorded as done by hand.", PORT, ...OF_TASKS]);
    expect(await byHand({ since: minute(101) })).toEqual([`What was done by hand is counted from ${minute(101)} to ${END}.`, "The record of this run holds nothing of: what was done by hand."]);
  }, LIMIT);

  test("a run of which nothing was recorded has every figure named as one that is not there, and none told as nought", async () => {
    const one = repositoryWorld();
    beginRun(one, minute(0), PLAN(git(one.project, "rev-parse", "HEAD")));
    await using claude = claudeIn(one);
    for (const [tool, given, says] of [
      ["report_time", {}, "the approval of the plan, which the length of the run is counted from; the landings sent back; "], ["report_scorecard", {}, "how many questions the principal answered; "],
      ["report_landings", { manualActions: true }, "the landings; the time landings took; the tests run on the merges; what was done by hand."],
    ] as const) {
      const { failed, lines } = await ask(claude, tool, given);
      expect([tool, failed, lines.length]).toEqual([tool, false, tool === "report_landings" ? 3 : 2]);
      expect(lines[0]).toMatch(new RegExp(`^This is of the run ${RUN}, which is open, up to now, .*Z\\.$`));
      expect(lines.at(-1)).toContain(`The record of this run holds nothing of: ${says}`);
    }
  }, LIMIT);

  test("where no landed task has minutes in a plan that can be read, the account says so and tells all that does not rest on them", async () => {
    const one = finished();
    await using claude = claudeIn(one);
    const plan = readFileSync(planAt(one), "utf8");
    const says = { failed: false, lines: [...TIME.slice(0, 4), "2 tasks landed, and for none of them is both known: how long it was worked on, and the minutes it has in a plan that can be read.", ...TIME.slice(5)] };
    for (const text of ["# Words\n", plan.replaceAll("| T2 |", "| T1 |"), plan.replaceAll(/\| [123]0 \|/g, "| - |")]) {
      writeFileSync(planAt(one), text);
      expect([text, await ask(claude, "report_time")]).toEqual([text, says]);
    }
    renameSync(planAt(one), `${planAt(one)}.away`);
    expect(await ask(claude, "report_time")).toEqual(says);
  }, LIMIT);
});

describe("what each report is refused for, and who may ask for it", () => {
  const rule = (...[one]: Parameters<typeof wordingOfRule<"report-is-of-one-run">>): string => wordingOfRule(one);
  test("a project with no run, and one with several of which none was named", async () => {
    const one = repositoryWorld();
    await using claude = claudeIn(one);
    for (const tool of TOOLS) expect([tool, await ask(claude, tool)]).toEqual([tool, { failed: true, lines: [rule({ rule: "report-is-of-one-run", facts: { why: "none", runs: [] } })] }]);
    for (const run of ["ponds", "reeds"]) keepRun(one, run, { at: minute(0), entries: [] });
    for (const tool of TOOLS) expect([tool, await ask(claude, tool)]).toEqual([tool, { failed: true, lines: [rule({ rule: "report-is-of-one-run", facts: { why: "several", runs: ["ponds", "reeds"] } })] }]);
  }, LIMIT);

  test("a run that is none of the project, and one of which not everything can be read", async () => {
    const one = finished();
    await using claude = claudeIn(one);
    for (const tool of TOOLS) {
      const { failed, lines } = await ask(claude, tool, { run: "gone" });
      expect([tool, failed, lines.join("\n").includes("gone")]).toEqual([tool, true, true]);
    }
    writeFileSync(keptAt(one, testRuns.place, { worktree: "w1" }), "\n{ damaged\n");
    const notMade = wordingOfMessage({ message: "report-not-made", facts: { run: RUN, why: "worktrees/w1/test-runs.jsonl is damaged at line 2" } });
    for (const tool of TOOLS) expect([tool, await ask(claude, tool)]).toEqual([tool, { failed: true, lines: [notMade] }]);
    writeFileSync(keptAt(one, runRecord.place, { run: RUN }), "\n{ damaged\n");
    for (const tool of TOOLS) expect([tool, await ask(claude, tool, { run: RUN })]).toEqual([tool, { failed: true, lines: [wordingOfRule({ rule: "run-can-be-read", facts: { run: RUN, record: "not-read", plan: "read" } })] }]);
  }, LIMIT);

  test("the runs of all the tests are not told apart where git does not say which files there are, so the account is not made, and the other two are", async () => {
    const one = finished();
    put(planAt(one), readFileSync(planAt(one), "utf8").replace("working-branch: main", "working-branch: gone").replace(/base-sha: .*/, "base-sha: none"));
    put(join(one.project, ".git/HEAD"), "damaged\n");
    await using claude = claudeIn(one);
    expect((await ask(claude, "report_time")).failed).toBe(true);
    expect([(await ask(claude, "report_landings")).failed, (await ask(claude, "report_scorecard")).failed]).toEqual([false, false]);
  }, LIMIT);

  test("nobody is turned away: an agent's call is let through as the orchestrator's is, and asks the principal nothing", async () => {
    const one = finished();
    await using claude = claudeIn(one);
    for (const tool of TOOLS) {
      const said = await claude.happened("PreToolUse", `${OWN_TOOL}${tool}`, { tool_input: {}, tool_use_id: `toolu_${tool}`, agent_id: "a0000000000000002", agent_type: "bionic:implementor" });
      expect([tool, said.decision, said.reasons]).toEqual([tool, "none", []]);
    }
  }, LIMIT);

  test("a session that directs no run is told of the one that was closed last, and a mark is no argument of the other form", async () => {
    const one = finished();
    await using claude = claudeIn(one, "11111111-2222-4333-8444-555566667777");
    expect(await ask(claude, "report_landings")).toEqual({ failed: false, lines: LANDINGS });
    const { failed, lines } = await ask(claude, "report_landings", { since: minute(1) });
    expect([failed, lines.join("\n").includes("manualActions")]).toEqual([true, true]);
  }, LIMIT);
});
