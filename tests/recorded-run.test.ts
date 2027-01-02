// A run as a report looks back on it, read from the disk: which run is meant, what of other sessions and of the worktrees belongs to it,
// and that nothing is told of a run of which not everything can be read.
import "./preload.ts";
import { expect, test } from "bun:test";
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { maskCommand } from "../payload/ts/core/mask.ts";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import type { Timestamp } from "../payload/ts/core/time.ts";
import { write } from "../payload/ts/formats/format.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { type TestRunEntry, testRuns } from "../payload/ts/formats/records/test-runs.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { planReportedOn, recordedRun, runReportedOn, timeOf } from "../payload/ts/operations/recorded-run.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { worded } from "../payload/ts/tool-calls/answering.ts";
import { bytesOf, idOf } from "./formats/samples.ts";
import { documentOf } from "./formats/documents/reading.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { directedBy, keepRun } from "./support/recorded-run.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { committed, repositoryWorld } from "./support/run-on-disk.ts";

const [FIRST, SECOND, TESTER, EARLIER] = ["s-1", "s-2", "s-tester", "s-earlier"];
const NOW = at(1000);
const closedAt = (moment: Timestamp) => [moment, { kind: "run-closed", how: "finished", reason: null }] as const;
const run = (name: string) => idOf("run", name);

interface KeptTestRun {
  readonly session: string;
  readonly from: number;
  readonly to: number;
  readonly commit?: string;
  readonly configuration?: string;
}
/** What the two events beside a shell call keep of a run of the tests that passed. */
function keepTestRun(one: World, worktree: string, { session, from, to, commit = "a".repeat(40), configuration = "" }: KeptTestRun): void {
  const head = { core: CORE, session: idOf("session", session), call: idOf("tool-call", `toolu_${session}_${from}`), override: null };
  const state = { commit: idOf("commit", commit), clean: true };
  const command = maskCommand({ raw: "make test" });
  const entries: readonly TestRunEntry[] = [
    { ...head, at: at(from), entry: { kind: "test-run-intended", command, configuration: digestOf(bytesOf(configuration)), state } },
    { ...head, at: at(to), entry: { kind: "test-run-reported", report: { as: "passed" }, ran: command, state } },
  ];
  put(keptAt(one, testRuns.place, { worktree }), entries.map((entry) => `\n${write(testRuns, entry)}`).join(""));
}
function put(path: string, text: string): void {
  mkdirSync(dirname(path), { recursive: true, mode: 0o700 });
  writeFileSync(path, text);
}
const started = (call: string, name: string, of: string) =>
  ({ kind: "agent-started", agentCall: idOf("tool-call", call), name, role: "bionic:implementor", run: run(of), task: idOf("task", "T1"), worktree: null, brief: null }) as const;

/** A run that one session began and another took up, each with an agent of it, and whose tests a third session ran. */
function handedOver(): World {
  const one = world();
  keepRun(one, "payments", { at: at(100), session: FIRST, entries: [directedBy(FIRST), [at(300), directedBy(SECOND)], closedAt(at(900))] });
  keepLines(one, [lineOf(at(110), started("toolu_reeds", "reeds", "payments"), FIRST), lineOf(at(120), started("toolu_other", "other", "refunds"), FIRST), lineOf(at(130), { kind: "turn-ended", turn: 1 }, FIRST)], FIRST);
  keepJoin(one, "toolu_reeds", "a0000000000000001", at(111));
  keepLines(one, [lineOf(at(50), { kind: "turn-ended", turn: 1 }, SECOND), lineOf(at(310), started("toolu_frogs", "frogs", "payments"), SECOND), lineOf(at(320), { kind: "turn-ended", turn: 2 }, SECOND)], SECOND);
  keepLines(one, [lineOf(at(200), { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_f"), exitLine: "Exit code 1" }, TESTER)], TESTER);
  keepTestRun(one, "w1", { session: TESTER, from: 400, to: 460 });
  keepTestRun(one, "w2", { session: EARLIER, from: 10, to: 20 });
  return one;
}

test("all that was recorded of a run is read: the agents and the turns of every session that directed it, and the runs of its tests by what their own session had shown", async () => {
  const one = handedOver();
  const recorded = await recordedRun(run("payments"), NOW, await storeOf(one));
  expect(recorded.until).toBe(at(900));
  expect(recorded.agents.map(({ name, joined }) => [name, joined?.agent ?? null])).toEqual([["reeds", "a0000000000000001"], ["frogs", null]]);
  expect(recorded.ofSessions.filter(({ entry }) => entry.kind === "turn-ended").map((entry) => entry.at)).toEqual([at(130), at(320)]);
  expect(recorded.testRuns.map(({ run: { worktree, session }, shown }): readonly unknown[] => [worktree, session, shown.shown])).toEqual([["w1", TESTER, true]]);
});

test("a run of which anything cannot be read is not told of by what is left, and a session that only ran tests before it began is none of it", async () => {
  const files: readonly (readonly [string, (one: World) => string])[] = [
    [`sessions/${FIRST}/record.jsonl`, (one) => keptAt(one, sessionRecord.place, { session: FIRST })], [`sessions/${TESTER}/record.jsonl`, (one) => keptAt(one, sessionRecord.place, { session: TESTER })],
    ["worktrees/w1/test-runs.jsonl", (one) => keptAt(one, testRuns.place, { worktree: "w1" })], ["runs/payments/record.jsonl", (one) => keptAt(one, runRecord.place, { run: "payments" })],
  ];
  for (const [file, path] of files) {
    const one = handedOver();
    put(path(one), "\n{ damaged\n");
    await expect(recordedRun(run("payments"), NOW, await storeOf(one))).rejects.toThrow(`${file} is damaged at line 2`);
  }
  const one = handedOver();
  put(keptAt(one, sessionRecord.place, { session: EARLIER }), "\n{ damaged\n");
  expect((await recordedRun(run("payments"), NOW, await storeOf(one))).testRuns).toHaveLength(1);
});

test("a report is of the run its call found, and otherwise of the one closed last; where that leaves none or several, or one that cannot be read may be meant, it says so", async () => {
  const one = world();
  const store = await storeOf(one);
  const of = async (name: string | null): Promise<unknown> => {
    const found = await runReportedOn({ store, clock, caller: { session: idOf("session", FIRST), agent: null, run: name === null ? null : run(name) } });
    return found.ok ? found.value.recorded.state.run : worded(found.error);
  };
  const refused = (...says: readonly string[]) => ({ failed: true, says });
  expect(await of(null)).toEqual(refused(wordingOfRule({ rule: "report-is-of-one-run", facts: { why: "none", runs: [] } })));
  keepRun(one, "old", { at: at(1), entries: [closedAt(at(50))] });
  keepRun(one, "last", { at: at(0), entries: [closedAt(at(90))] });
  expect([await of(null), await of("old")]).toEqual(["last", "old"]);

  put(keptAt(one, sessionRecord.place, { session: FIRST }), "\n{ damaged\n");
  keepRun(one, "directed", { at: at(2), entries: [directedBy(FIRST), closedAt(at(3))] });
  expect(await of("directed")).toEqual(refused(wordingOfMessage({ message: "report-not-made", facts: { run: "directed", why: `sessions/${FIRST}/record.jsonl is damaged at line 2` } })));

  put(keptAt(one, runRecord.place, { run: "old" }), "\n{ damaged\n");
  const unread = wordingOfMessage({ message: "runs-not-read", facts: { runs: ["runs/old/record.jsonl is damaged at line 2"] } });
  expect(await of(null)).toEqual(refused(wordingOfMessage({ message: "run-not-named", facts: { open: [] } }), unread));
  expect(await of("last")).toBe("last");

  keepRun(one, "a", { at: at(0), entries: [] });
  keepRun(one, "b", { at: at(0), entries: [] });
  expect(await of(null)).toEqual(refused(wordingOfRule({ rule: "report-is-of-one-run", facts: { why: "several", runs: ["a", "b"] } }), unread));
});

const PLAN = (...head: readonly string[]): string => [
  "---", "canonical_sdlc_version: 15", "rigor: double", "scale: wave", ...head, "---", "", "## Tasks", "", "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
  "| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "",
].join("\n");
test("the account of a run's time holds the landed tasks against the minutes of its plan, and counts the runs of all the tests by the command the project has for them now", async () => {
  const one = repositoryWorld();
  const COMMAND = "regression-command: make test\n";
  const commit = committed(one.project, { "a.ts": "1" });
  const began = (): void => keepRun(one, "payments", { at: at(0), session: TESTER, entries: [directedBy(TESTER)] });
  const landed = (): void => keepRun(one, "payments", { at: at(0), session: TESTER, entries: [directedBy(TESTER), { kind: "task-started", task: idOf("task", "T1"), worktree: idOf("worktree", "w1") }, [at(600), { kind: "landed", task: idOf("task", "T1"), commit: idOf("commit", commit), how: "queue" }]] });
  keepLines(one, [lineOf(at(1), { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_f"), exitLine: "Exit code 1" }, TESTER)], TESTER);
  const store = await storeOf(one);
  const account = async (head: readonly string[] | null) => {
    const recorded = await recordedRun(run("payments"), NOW, store);
    const { fullTestRuns, tasks, waitingForRoom } = await timeOf(recorded, planReportedOn({ recorded, plan: head === null ? null : documentOf(PLAN(...head)) }), store);
    return [fullTestRuns.passed, fullTestRuns.seconds, tasks.planned, waitingForRoom];
  };
  // With no test run there is nothing to ask git of, so a plan that names no commit is no fault either.
  began();
  expect(await account(["working-branch: gone"])).toEqual([0, 0, 0, null]);
  landed();
  keepTestRun(one, "w1", { session: TESTER, from: 400, to: 460, commit, configuration: COMMAND });
  expect(await account(["working-branch: main"])).toEqual([0, 0, 30, null]);
  put(join(one.project, ".bionic/config.yaml"), COMMAND);
  // The branch is there; it is gone and the newest landing says it; and there is no plan at all.
  for (const [head, planned] of [[["working-branch: main"], 30], [["working-branch: gone"], 30], [null, 0]] as const) expect(await account(head)).toEqual([1, 60, planned, null]);

  began();
  for (const head of ["working-branch: main", `base-sha: ${commit}`]) expect(await account([head])).toEqual([1, 60, 0, null]);
  await expect(account(["working-branch: gone"])).rejects.toThrow("is not known");
});
