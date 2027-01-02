// The tools on the evidence of a run, each from end to end: a call that does its job with the entries it wrote read back, a call each of
// its rules refuses, a call by one who may not make it, and the same call to a core that was started again. Each goes through the stub to
// the plugin as it ships.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import type { FactsByRule } from "../../payload/ts/domain/declared.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { git } from "../support/host.ts";
import { committed, withNoCommit } from "../support/run-on-disk.ts";
import {
  document, type Entry, expectNothingRecorded, headOf, keepInPayments, keepShownFailure, keepTestRun, type KeptTestRun, LIMIT, onDisk, past, reviewed, shows, withPlan, writePlan,
} from "../support/run-with-criteria.ts";
import { answer, type Answer, done, entriesIn, expectOnlyTheOrchestrator, message, not, offered, ruled, twice } from "../support/tool-answers.ts";
import { ALONE, inSession, OF_PAYMENTS, PAYMENTS, REFUNDS } from "../support/two-runs.ts";

const ALL = "sh all.sh";
const CONFIGURATION = `regression-command: ${ALL}\n`;
const IDS = ["AC-1", "AC-2", "AC-3"];
const CRITERIA = IDS.map((id) => shows(id, "human", "look at it"));
const LOG = "record/w/all.log";
const PASSED: KeptTestRun["report"] = { as: "passed" };
const FAILED: KeptTestRun["report"] = { as: "failed", exitLine: "Exit code 1" };

function atWork(configuration = CONFIGURATION): World {
  return withPlan({ criteria: CRITERIA, configuration }).where;
}
/** What a tool answers, without the offer to have a refusal let through that follows some of them. */
const ask = async (where: World, tool: Parameters<typeof answer>[1], given: Parameters<typeof answer>[2]): Promise<Answer> => { await using claude = inSession(where, OF_PAYMENTS); return offered(await answer(claude, tool, given)).answer; };
const evidence = (where: World) => entriesIn(where, PAYMENTS, "evidence-recorded");
type Recorded = Extract<Entry, { kind: "evidence-recorded" }>;
const root = ({ project }: World) => idOf("commit", git(project, "rev-list", "--max-parents=0", "HEAD"));
/** A log of the runner's that counts these files as failed. */
const log = (commit: string, ...failed: readonly string[]): readonly string[] =>
  [`head=${commit} dirty=0`, `Gating: 9 passed, ${failed.length} failed`, ...(failed.length === 0 ? [] : ["Failed:", ...failed.map((one) => `    - ${one}`)])];

// ---- a full test run

describe("evidence add, a full test run", () => {
  const GIVEN = { kind: "full-test-run", evidence: [LOG] };
  const entry = (where: World, more: Partial<Recorded> = {}): Recorded =>
    ({ kind: "evidence-recorded", step: 0, name: "full-test-run", value: "passed", failed: [], commit: headOf(where), file: onDisk(where, LOG), ...more });
  const recorded = (where: World, more: Partial<FactsByMessage["full-test-run-was-recorded"]> = {}): Answer =>
    done(message("full-test-run-was-recorded", { commit: headOf(where), passed: true, failed: [], files: [onDisk(where, LOG)], ...more }));
  const unpassed = (where: World, more: Partial<FactsByRule["head-passes-its-full-test-run"]>): string => ruled("head-passes-its-full-test-run", { head: headOf(where), why: "never-run", ran: "", changed: "", ...more });

  test("one that passed is recorded at its commit, and after the core was started again it is so again", async () => {
    const where = atWork();
    document(where, LOG, ...log(headOf(where)));
    keepShownFailure(where, past(1));
    keepTestRun(where, { command: ALL, when: past(2), report: PASSED });
    expect(await twice(where, OF_PAYMENTS, "evidence_add", GIVEN)).toEqual([recorded(where), recorded(where)]);
    expect(evidence(where)).toEqual([entry(where), entry(where)]);
  }, LIMIT);
  test("one that passed waits for a command that failed in its session, and counts once there is one, with no second run", async () => {
    const where = atWork();
    document(where, LOG, ...log(headOf(where)));
    keepTestRun(where, { command: ALL, when: past(2), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("passing-test-run-needs-a-shown-failure", { commit: headOf(where), type: "false", shell: "not-shown" })));
    expect(evidence(where)).toEqual([]);
    keepShownFailure(where, past(3));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(recorded(where));
    expect(evidence(where)).toEqual([entry(where)]);
  }, LIMIT);
  test("one that failed is recorded with every test file its logs name, and only where they name as many as they count", async () => {
    const where = atWork();
    const second = "record/w/more.log";
    keepTestRun(where, { command: ALL, when: past(2), report: FAILED });
    document(where, LOG, ...log(headOf(where), "a.test.sh", "b.test.sh"));
    document(where, second, ...log(headOf(where)));
    const files = [LOG, second].map((one) => onDisk(where, one));
    expect(await ask(where, "evidence_add", { ...GIVEN, evidence: [LOG, second, LOG] })).toEqual(recorded(where, { passed: false, failed: ["a.test.sh", "b.test.sh"], files }));
    expect(evidence(where)).toEqual(files.map((file) => entry(where, { value: "failed", failed: ["a.test.sh", "b.test.sh"], file })));
    for (const lines of [log(headOf(where)), [...log(headOf(where), "a.test.sh"), "Gating: 9 passed, 2 failed"], ["it broke"]]) {
      document(where, LOG, ...lines);
      expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(unpassed(where, { why: "failed", ran: headOf(where) }), message("full-test-run-names-no-failures", { files: [onDisk(where, LOG)] })));
    }
    expect(evidence(where)).toHaveLength(2);
  }, LIMIT);

  test("the log of another run names no failure of this one, and nothing is recorded by it", async () => {
    const where = atWork();
    const older = root(where);
    committed(where.project, { "a.ts": "1" });
    keepTestRun(where, { command: ALL, when: past(2), report: FAILED });
    document(where, LOG, ...log(older, "a.test.sh"));
    const ofAnother = (commit: string): Answer => not(ruled("log-is-of-the-full-test-run", { file: onDisk(where, LOG), commit, ran: headOf(where) }));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(ofAnother(older));
    document(where, LOG, ...log("none", "a.test.sh").map((line) => line.replace("head=none dirty=0", "head=none dirty=none")));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(ofAnother(""));
    document(where, LOG, ...log(headOf(where), "a.test.sh").map((line) => line.replace("dirty=0", "dirty=1")));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-is-of-committed-work", { file: onDisk(where, LOG) })));
    expect(evidence(where)).toEqual([]);
    document(where, LOG, ...log(headOf(where), "a.test.sh"));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(recorded(where, { passed: false, failed: ["a.test.sh"] }));
  }, LIMIT);

  type Case = readonly [what: string, before: (where: World) => void, answers: (where: World) => Answer];
  test.each<Case>([
    ["where none was made", () => {}, (where) => not(unpassed(where, {}))],
    ["over a change that was not committed", (where) => keepTestRun(where, { command: ALL, when: past(2), report: PASSED, clean: false }), (where) => not(ruled("test-run-is-of-committed-code", { commit: headOf(where), found: "uncommitted-change" }))],
    ["that another command made", (where) => keepTestRun(where, { command: "sh some.sh", when: past(2), report: FAILED }), (where) => not(unpassed(where, {}))],
    ["before code was changed", (where) => { keepTestRun(where, { command: ALL, when: past(2), report: PASSED }); committed(where.project, { "a.ts": "1" }); },
      (where) => not(unpassed(where, { why: "changed-since", ran: root(where), changed: headOf(where) }))],
    ["that the configuration was changed after", (where) => { keepTestRun(where, { command: ALL, when: past(2), report: PASSED }); writeFileSync(join(where.project, ".bionic/config.yaml"), `${CONFIGURATION}# more\n`); }, (where) => not(unpassed(where, {}))],
  ])("nothing is recorded of one %s", async (_, before, answers) => {
    const where = atWork();
    document(where, LOG, ...log(headOf(where)));
    keepShownFailure(where, past(1));
    before(where);
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(answers(where));
    expect(evidence(where)).toEqual([]);
  }, LIMIT);
  test("a run whose tests all failed before already passed, and that the principal releases over it changes nothing of it", async () => {
    const where = atWork();
    document(where, LOG, ...log(headOf(where), "a.test.sh"));
    keepTestRun(where, { command: ALL, when: past(2), report: FAILED });
    keepInPayments(where, past(3), { kind: "waiver-given", of: "full-test-run", commit: headOf(where), reason: "go", direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } });
    const failed = recorded(where, { passed: false, failed: ["a.test.sh"] });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(failed);
    keepInPayments(where, past(4), entry(where, { name: "earlier-failure", value: "a.test.sh", file: null }));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(failed);
  }, LIMIT);
});

// ---- what every file of evidence owes

describe("evidence add, its files", () => {
  const GIVEN = { kind: "task", evidence: [LOG] };
  test("each file that is no evidence is told of, and with one of them nothing is recorded", async () => {
    const where = atWork();
    document(where, LOG, "all is well");
    document(where, "plans/all.log", "all is well");
    symlinkSync("all.log", join(where.project, ".bionic/docs/record/w/link.log"));
    keepTestRun(where, { command: ALL, when: past(2), report: FAILED });
    expect(await ask(where, "evidence_add", { ...GIVEN, evidence: [LOG, "record/w/none.log", "record/w/link.log", "plans/all.log"] })).toEqual(not(
      ruled("evidence-file-is-there", { file: "record/w/none.log" }), ruled("evidence-file-is-no-link", { file: "record/w/link.log" }),
      ruled("evidence-file-stands-in-a-record-folder", { file: "plans/all.log", recordFolders: onDisk(where, "record") }),
    ));
    expect(evidence(where)).toEqual([]);
  }, LIMIT);
  test("none is recorded where the working branch has no commit, git says nothing, the configuration cannot be read, the record cannot be written or the run is over", async () => {
    const where = atWork();
    document(where, LOG, "all is well");
    keepShownFailure(where, past(1));
    keepTestRun(where, { command: ALL, when: past(2), report: PASSED });
    writePlan(where, { criteria: CRITERIA, head: { "working-branch": "gone" } });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("working-branch-has-a-commit", { branch: "gone" })));
    writePlan(where, { criteria: CRITERIA, tasks: [`| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | ${LOG} |`] });
    const empty = atWork();
    document(empty, LOG, "all is well");
    withNoCommit(empty);
    expect(await ask(empty, "evidence_add", GIVEN)).toEqual(not(ruled("working-branch-has-a-commit", { branch: "main" })));
    const named = join(where.project, ".git/HEAD");
    const held = readFileSync(named);
    writeFileSync(named, "no branch");
    const [words, failed] = await ask(where, "evidence_add", GIVEN);
    expect([failed, words.includes("git refused: "), words.includes("nothing was done")]).toEqual([true, true, true]);
    writeFileSync(named, held);
    const settings = join(where.project, ".bionic/config.yaml");
    chmodSync(settings, 0o000);
    const [unread, refused] = await ask(where, "evidence_add", GIVEN);
    expect([refused, unread.includes("the configuration of the project cannot be read"), unread.includes("nothing was done")]).toEqual([true, true, true]);
    chmodSync(settings, 0o600);
    await expectNothingRecorded(where, { tool: "evidence_add", given: GIVEN, notRecorded: "bionic: it could not be made sure that the evidence in" });
  }, LIMIT);
  test("it is the orchestrator's alone", async () => expectOnlyTheOrchestrator(withPlan(), "evidence_add", GIVEN), LIMIT);
});

// ---- a task

describe("evidence add, a task", () => {
  const GIVEN = { kind: "task", evidence: [LOG] };
  const OWN = "bash a.test.sh";
  const OTHER = "bash b.test.sh";
  const row = (id: string, files: string, artifact: string): string => `| ${id} | 4 | build | Dig the pond | - | 30 | - | ${files} | ${artifact} |`;
  const TASKS = [row("T1", "a.test.sh", LOG), row("T2", "b.test.sh, record/w/t2.log", "-")];
  function planned(tasks: readonly string[] = TASKS, configuration = CONFIGURATION): World {
    const { where } = withPlan({ criteria: CRITERIA, configuration, tasks });
    document(where, LOG, "all is well");
    keepShownFailure(where, past(1));
    return where;
  }
  const entry = (where: World, file = LOG): Recorded => ({ kind: "evidence-recorded", step: 0, name: "task", value: "passed", failed: [], commit: headOf(where), file: onDisk(where, file) });
  const shown = (where: World, command: string, file = LOG, tasks = ["T1"]): Answer => done(message("task-was-shown", { tasks, file: onDisk(where, file), commit: headOf(where), command }));
  const unrun = (where: World, task = "T1", commands = [OWN, ALL]): string => message("task-has-no-run-at-the-head", { task, commands, head: headOf(where) });
  const facts = (where: World) => ({ file: onDisk(where, LOG), commit: headOf(where), head: headOf(where) });

  test("its own tests show it that passed at the head, and count only once their session has shown a failure", async () => {
    const { where } = withPlan({ criteria: CRITERIA, configuration: CONFIGURATION, tasks: TASKS });
    document(where, LOG, "all is well");
    keepTestRun(where, { command: OWN, when: past(2), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("passing-test-run-needs-a-shown-failure", { commit: headOf(where), type: "false", shell: "not-shown" })));
    keepShownFailure(where, past(3));
    keepTestRun(where, { command: OWN, when: past(4), report: PASSED, clean: false });
    expect(await twice(where, OF_PAYMENTS, "evidence_add", GIVEN)).toEqual([shown(where, OWN), shown(where, OWN)]);
    expect(evidence(where)).toEqual([entry(where), entry(where)]);
    committed(where.project, { "README.md": "1" });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(unrun(where)));
  }, LIMIT);
  test("a full test run shows it, and the newest of the two counts", async () => {
    const where = planned();
    keepTestRun(where, { command: ALL, when: past(2), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(shown(where, ALL));
    keepTestRun(where, { command: OWN, when: past(3), report: FAILED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-says-that-it-passed", { file: onDisk(where, LOG), ended: "failed" })));
    keepTestRun(where, { command: OWN, when: past(4), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(shown(where, OWN));
  }, LIMIT);
  test("a run of another task's tests, or of one other file, neither shows it nor takes anything back", async () => {
    const where = planned();
    for (const [at, command] of [OTHER, "bash c.test.sh"].entries()) keepTestRun(where, { command, when: past(2 + at), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(unrun(where)));
    expect(evidence(where)).toEqual([]);
    keepTestRun(where, { command: OWN, when: past(4), report: PASSED });
    keepTestRun(where, { command: OTHER, when: past(5), report: FAILED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(shown(where, OWN));
  }, LIMIT);
  test("a file that no task names is refused, a review among them, and with it the others that were given", async () => {
    const where = planned();
    const [stray, page] = ["record/w/stray.log", "record/w/page.md"];
    keepTestRun(where, { command: ALL, when: past(2), report: PASSED });
    document(where, stray, "all is well");
    document(where, page, `reviewed: ${root(where)}..${headOf(where)}`, "result: pass");
    const unnamed = (file: string): string => ruled("evidence-of-a-task-is-a-file-it-names", { file: onDisk(where, file) });
    expect(await ask(where, "evidence_add", { kind: "task", evidence: [LOG, stray, page] })).toEqual(not(unnamed(stray), unnamed(page)));
    expect(evidence(where)).toEqual([]);
  }, LIMIT);
  test("one that two tasks name is shown for each of them by a run of its own", async () => {
    const where = planned([row("T1", "a.test.sh", LOG), row("T2", `b.test.sh, ${LOG}`, "-")]);
    keepTestRun(where, { command: OWN, when: past(2), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(unrun(where, "T2", [OTHER, ALL])));
    keepTestRun(where, { command: OTHER, when: past(3), report: PASSED });
    const [one, other] = [message("task-was-shown", { tasks: ["T1"], file: onDisk(where, LOG), commit: headOf(where), command: OWN }), message("task-was-shown", { tasks: ["T2"], file: onDisk(where, LOG), commit: headOf(where), command: OTHER })];
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(done(one, other));
    expect(evidence(where)).toEqual([entry(where)]);
    keepTestRun(where, { command: ALL, when: past(4), report: FAILED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-says-that-it-passed", { file: onDisk(where, LOG), ended: "failed" })));
  }, LIMIT);
  test("what one run lacks is said once, whichever of the tasks it is of", async () => {
    const { where } = withPlan({ criteria: CRITERIA, configuration: CONFIGURATION, tasks: [row("T1", "a.test.sh", LOG), row("T2", `b.test.sh, ${LOG}`, "-")] });
    document(where, LOG, "all is well");
    keepTestRun(where, { command: ALL, when: past(2), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("passing-test-run-needs-a-shown-failure", { commit: headOf(where), type: "false", shell: "not-shown" })));
  }, LIMIT);
  test("where the project's runner takes the files it is to run, a task's own tests are run by it", async () => {
    const where = planned([row("T1", "tests/a.test.sh", LOG)]);
    committed(where.project, { "tests/run.sh": "case $1 in --only) ;; esac" });
    keepTestRun(where, { command: "bash tests/a.test.sh", when: past(2), report: PASSED });
    const byTheRunner = "tests/run.sh --only a.test.sh";
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(unrun(where, "T1", [byTheRunner, ALL])));
    keepTestRun(where, { command: byTheRunner, when: past(3), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(shown(where, byTheRunner));
  }, LIMIT);
  test("where no command runs its tests the full test run alone shows it, and where the project names none either that is said", async () => {
    const [where, bare] = [planned([row("T1", "a.ts", LOG)]), planned([row("T1", "a.ts", LOG)], "")];
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(unrun(where, "T1", [ALL])));
    const [said] = await ask(bare, "evidence_add", GIVEN);
    expect(said).toBe(unrun(bare, "T1", []));
    expect(said).toContain("regression-command");
  }, LIMIT);
  test("one over a change that was not committed shows nothing", async () => {
    const where = planned();
    keepTestRun(where, { command: ALL, when: past(4), report: PASSED, clean: false });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-is-of-committed-work", { file: onDisk(where, LOG) })));
    expect(evidence(where)).toEqual([]);
  }, LIMIT);
  test("a review shows it that read up to the head and did not fail the work, with no test run", async () => {
    const where = planned();
    const page = (to: string, result: string): string => document(where, LOG, `reviewed: ${root(where).slice(0, 9)}..${to}`, `result: ${result}`);
    committed(where.project, { "a.ts": "1" });
    page(headOf(where).slice(0, 9), "flag");
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(shown(where, ""));
    page(headOf(where), "fail");
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-says-that-it-passed", { file: onDisk(where, LOG), ended: "failed" })));
    page(headOf(where), "well");
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-says-that-it-passed", { file: onDisk(where, LOG), ended: "not-told" })));
    page(root(where), "pass");
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-is-of-the-commit-it-is-given-for", { ...facts(where), commit: root(where) })));
    expect(evidence(where)).toEqual([entry(where)]);
  }, LIMIT);
});

// ---- a walk

describe("evidence add, a walk", () => {
  const WALK = "record/w/walk.md";
  const GIVEN = { kind: "walk", evidence: [WALK], environments: ["staging"] };
  const page = (rows: Readonly<Record<string, string>>, whole: string, ...more: readonly string[]): readonly string[] =>
    ["# The walk", ...more, "", "| AC | verdict |", "| --- | --- |", ...Object.entries(rows).map(([id, says]) => `| ${id} | ${says} |`), "", `verdict: ${whole}`];
  const walks = (where: World) => entriesIn(where, PAYMENTS, "walk-recorded");
  type Walked = Extract<Entry, { kind: "walk-recorded" }>;
  const entry = (where: World, criteria: readonly string[], more: Partial<Walked> = {}): Walked => ({ kind: "walk-recorded", criteria, environments: ["staging"], commit: headOf(where), passed: true, file: onDisk(where, WALK), ...more });
  const recorded = (where: World, more: Partial<FactsByMessage["walk-was-recorded"]>): Answer =>
    done(message("walk-was-recorded", { file: onDisk(where, WALK), commit: headOf(where), whole: "CONFIRMED", confirmed: [], refuted: [], left: [], held: [], ...more }));
  const stands = async (where: World, criterion: string): Promise<string> => (await ask(where, "criterion_show", { criterion }))[0];

  test("what it met and what it refuted are recorded apart, and the criteria stand so", async () => {
    const where = atWork();
    document(where, WALK, ...page({ "AC-1": "CONFIRMED", "AC-2": "refuted, it leaks", "AC-3": "Unverifiable" }, "REFUTED — it leaks"));
    const answers = recorded(where, { whole: "REFUTED — it leaks", confirmed: ["AC-1"], refuted: ["AC-2"], left: ["AC-3"] });
    expect(await twice(where, OF_PAYMENTS, "evidence_add", GIVEN)).toEqual([answers, answers]);
    const both = [entry(where, ["AC-2"], { passed: false }), entry(where, ["AC-1"])];
    expect(walks(where)).toEqual([...both, ...both]);
    expect(await stands(where, "AC-1")).toContain("It is met, shown by a walk");
    expect(await stands(where, "AC-2")).toContain("It is not met: a walk");
    expect(await stands(where, "AC-3")).toContain("Nothing shows yet");
  }, LIMIT);
  test("one that only refutes, and one that says nothing of any, are each one walk", async () => {
    const where = atWork();
    for (const [says, whole] of [["REFUTED", "REFUTED"], ["UNVERIFIABLE", "UNVERIFIABLE"]] as const) {
      document(where, WALK, ...page({ "AC-1": says }, whole));
      await ask(where, "evidence_add", { kind: "walk", evidence: [WALK] });
    }
    expect(walks(where)).toEqual([entry(where, ["AC-1"], { passed: false, environments: [] }), entry(where, [], { environments: [] })]);
  }, LIMIT);
  test("it is of the commit its record names, whatever came after", async () => {
    const where = atWork();
    const own = headOf(where);
    committed(where.project, { "a.ts": "1" });
    document(where, WALK, ...page({ "AC-1": "CONFIRMED" }, "CONFIRMED", `head: ${own.slice(0, 9)}`));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(recorded(where, { commit: own, confirmed: ["AC-1"] }));
    expect(walks(where)).toEqual([entry(where, ["AC-1"], { commit: own })]);
  }, LIMIT);
  test("what a review refuted stays refuted, and the answer says so", async () => {
    const where = atWork();
    reviewed(where, root(where), past(5), "fail", "AC-1: refuted, it leaks");
    document(where, WALK, ...page({ "AC-1": "CONFIRMED", "AC-2": "CONFIRMED" }, "CONFIRMED"));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(recorded(where, { confirmed: ["AC-1", "AC-2"], held: ["AC-1"] }));
    expect(await stands(where, "AC-1")).toContain("refuted it");
  }, LIMIT);
  test("recorded again it still names all it showed, in this file or in another that is given with it", async () => {
    const where = atWork();
    const other = "record/w/other.md";
    document(where, WALK, ...page({ "AC-1": "CONFIRMED" }, "CONFIRMED"));
    await ask(where, "evidence_add", GIVEN);
    document(where, other, ...page({ "AC-2": "CONFIRMED" }, "CONFIRMED"));
    expect(await ask(where, "evidence_add", { ...GIVEN, evidence: [other] })).toEqual(not(ruled("walk-keeps-what-it-showed", { file: onDisk(where, other), missing: ["AC-1"] })));
    expect(walks(where)).toHaveLength(1);
    expect((await ask(where, "evidence_add", { ...GIVEN, evidence: [other, WALK] }))[1]).toBe(false);
    expect(walks(where)).toEqual([entry(where, ["AC-1"]), entry(where, ["AC-2"], { file: onDisk(where, other) }), entry(where, ["AC-1"])]);
  }, LIMIT);
  test("one without its form, of a commit of no branch, or of a criterion nobody asked for is not recorded", async () => {
    const where = atWork();
    const file = onDisk(where, WALK);
    document(where, WALK, "verdict: CONFIRMED");
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("walk-record-has-its-form", { file, fault: "no-table", of: "" })));
    document(where, WALK, ...page({ "AC-9": "CONFIRMED" }, "CONFIRMED", "head: 0123456789"));
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(
      ruled("evidence-is-of-the-working-branch", { file, commit: "0123456789", head: headOf(where) }), ruled("criterion-is-of-the-requirements", { unknown: ["AC-9"], criteria: IDS }),
    ));
    expect(walks(where)).toEqual([]);
  }, LIMIT);
});

// ---- a test that failed before the run began

describe("evidence add-inherited", () => {
  const TEST = "tests/a.test.sh";
  const COMMAND = `bash ${TEST}`;
  const GIVEN = { test: TEST };
  /** A run that began at a commit that holds the test, and whose full test run at a later one failed in it and in another. */
  function failing(): { readonly where: World; readonly base: string } {
    const where = atWork();
    const base = committed(where.project, { [TEST]: "false", "tests/c.test.sh": "true" });
    writePlan(where, { criteria: CRITERIA });
    committed(where.project, { "a.ts": "1" });
    keepInPayments(where, past(1), { kind: "evidence-recorded", step: 0, name: "full-test-run", value: "failed", failed: ["a.test.sh", "b.test.sh"], commit: headOf(where), file: onDisk(where, LOG) });
    return { where, base };
  }
  const earlier = (where: World) => evidence(where).filter(({ name }) => name === "earlier-failure");
  const entry = (where: World): Recorded => ({ kind: "evidence-recorded", step: 0, name: "earlier-failure", value: "a.test.sh", failed: [], commit: headOf(where), file: null });

  test("a test that fails where the run began is recorded at the commit of the full test run, by the name its log gives it", async () => {
    const { where, base } = failing();
    keepTestRun(where, { command: COMMAND, when: past(2), report: FAILED, commit: base });
    const answers = done(message("earlier-failure-was-recorded", { test: "a.test.sh", base, commit: headOf(where), left: ["b.test.sh"] }));
    expect(await twice(where, OF_PAYMENTS, "evidence_add-inherited", GIVEN)).toEqual([answers, answers]);
    expect(earlier(where)).toEqual([entry(where), entry(where)]);
  }, LIMIT);
  test("where it was not run there, the command and the commit are named, and one that passed there is the run's own", async () => {
    const { where, base } = failing();
    const facts = { test: "a.test.sh", base };
    const unrun = not(ruled("earlier-failure-failed-at-the-start", { ...facts, found: "not-run" }), message("earlier-failure-is-to-be-run", { base, command: COMMAND }));
    expect(await ask(where, "evidence_add-inherited", GIVEN)).toEqual(unrun);
    keepTestRun(where, { command: COMMAND, when: past(2), report: FAILED });
    expect(await ask(where, "evidence_add-inherited", GIVEN)).toEqual(unrun);
    keepTestRun(where, { command: COMMAND, when: past(3), report: PASSED, commit: base });
    expect(await ask(where, "evidence_add-inherited", GIVEN)).toEqual(not(ruled("passing-test-run-needs-a-shown-failure", { commit: base, type: "false", shell: "not-shown" })));
    keepShownFailure(where, past(4));
    expect(await ask(where, "evidence_add-inherited", GIVEN)).toEqual(not(ruled("earlier-failure-failed-at-the-start", { ...facts, found: "passed" })));
    expect(earlier(where)).toEqual([]);
  }, LIMIT);
  test("one that did not fail in the full test run, was not there when the run began, or that no command runs is not recorded", async () => {
    const { where, base } = failing();
    expect(await ask(where, "evidence_add-inherited", { test: "c.test.sh" })).toEqual(not(ruled("earlier-failure-failed-in-the-full-test-run", { test: "c.test.sh", commit: headOf(where), failed: ["a.test.sh", "b.test.sh"] })));
    expect(await ask(where, "evidence_add-inherited", { test: "b.test.sh" })).toEqual(not(ruled("earlier-failure-was-there-at-the-start", { test: "b.test.sh", base })));
    keepInPayments(where, past(2), { kind: "evidence-recorded", step: 0, name: "full-test-run", value: "failed", failed: ["./a.ts"], commit: headOf(where), file: null });
    writePlan(where, { criteria: CRITERIA });
    expect(await ask(where, "evidence_add-inherited", { test: "./a.ts" })).toEqual(not(message("earlier-failure-has-no-command", { file: "a.ts" })));
    expect(earlier(where)).toEqual([]);
  }, LIMIT);
  test("it follows a full test run, and the commit the run began from is one", async () => {
    const where = atWork();
    expect(await ask(where, "evidence_add-inherited", GIVEN)).toEqual(not(ruled("earlier-failure-follows-a-full-test-run", { test: TEST })));
    const { where: other } = failing();
    writePlan(other, { criteria: CRITERIA, head: { "base-sha": "nowhere" } });
    expect(await ask(other, "evidence_add-inherited", GIVEN)).toEqual(not(ruled("commit-the-run-began-from-is-known", { test: "a.test.sh", written: "nowhere" })));
    expect([...earlier(where), ...earlier(other)]).toEqual([]);
  }, LIMIT);
  test("nothing is recorded where the record cannot be written or the run is over, and it is the orchestrator's alone", async () => {
    const { where, base } = failing();
    keepTestRun(where, { command: COMMAND, when: past(2), report: FAILED, commit: base });
    await expectNothingRecorded(where, { tool: "evidence_add-inherited", given: GIVEN, notRecorded: "bionic: it could not be made sure that the earlier failure of a.test.sh" });
    await expectOnlyTheOrchestrator(withPlan(), "evidence_add-inherited", GIVEN);
  }, LIMIT);
});

// ---- what was recorded

describe("evidence list", () => {
  const TASKS = ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | record/w/t1.log |", "| T2 | 4 | build | Dig the lake | - | 30 | - | b.ts | - |"];
  type Line = FactsByMessage["evidence-in-the-list"];
  const line = (what: string, says: string, more: Partial<Line> = {}): string => message("evidence-in-the-list", { what, says, names: [], file: "", ...more });
  const listed = (run: string, commit: string, lines: readonly string[], elsewhere: readonly string[] = []): Answer => done(message("evidence-of-run", { run, commit, count: lines.length, elsewhere }), ...lines);
  const entry = (commit: string, name: string, value: string, file: string | null, failed: readonly string[] = []): Entry => ({ kind: "evidence-recorded", step: 4, name, value, failed, commit: idOf("commit", commit), file });
  /** A run with evidence of each kind at its first commit, and some at a later one. */
  function shown(): { readonly where: World; readonly first: string; readonly head: string; readonly file: (name: string) => string } {
    const { where } = withPlan({ criteria: CRITERIA, tasks: TASKS });
    const first = headOf(where);
    const file = (name: string): string => onDisk(where, `record/w/${name}`);
    document(where, "record/w/t1.log", "all is well");
    keepInPayments(where, past(1), entry(first, "task", "passed", file("t1.log")), entry(first, "full-test-run", "failed", file("all.log"), ["a.test.sh"]),
      { kind: "walk-recorded", criteria: ["AC-1"], environments: [], commit: first, passed: true, file: file("walk.md") }, { kind: "walk-recorded", criteria: ["AC-2"], environments: [], commit: first, passed: false, file: file("walk.md") });
    const review = reviewed(where, first, past(2), "pass");
    keepInPayments(where, past(3), entry(first, "deployed", "on the web", null));
    committed(where.project, { "a.ts": "1" });
    keepInPayments(where, past(3), { kind: "task-started", task: idOf("task", "T2"), worktree: idOf("worktree", "w1") }, { kind: "landed", how: "queue", task: idOf("task", "T2"), commit: headOf(where) }, entry(headOf(where), "landing-check", "passed", null));
    return { where, first, head: headOf(where), file: (name) => (name === "review" ? review : file(name)) };
  }

  test("all of one commit in the order it was recorded, and of the newest where none is named", async () => {
    const { where, first, head, file } = shown();
    const lines = [
      line("task", "passed", { file: file("t1.log") }), line("full-test-run", "failed", { names: ["a.test.sh"], file: file("all.log") }),
      line("walk", "confirmed", { names: ["AC-1"], file: file("walk.md") }), line("walk", "refuted", { names: ["AC-2"], file: file("walk.md") }), line("review", "pass", { names: ["evidence"], file: file("review") }),
      line("deployed", "on the web"),
    ];
    const own = listed(PAYMENTS, first, lines);
    expect(own[0]).toContain("- the deployment: on the web");
    expect(await twice(where, OF_PAYMENTS, "evidence_list", { commit: first.slice(0, 9) })).toEqual([own, own]);
    expect(await ask(where, "evidence_list", {})).toEqual(listed(PAYMENTS, head, [line("landing-check", "passed")]));
    expect(await ask(where, "evidence_list", { commit: first, kind: "walk" })).toEqual(listed(PAYMENTS, first, lines.slice(2, 4)));
  }, LIMIT);
  test("that of a task is what its files show and the check of its landing, and where there is none the other commits are named", async () => {
    const { where, first, head, file } = shown();
    expect(await ask(where, "evidence_list", { task: "T1", commit: first })).toEqual(listed(PAYMENTS, first, [line("task", "passed", { file: file("t1.log") })]));
    expect(await ask(where, "evidence_list", { task: "T1" })).toEqual(listed(PAYMENTS, head, [], [first]));
    expect(await ask(where, "evidence_list", { task: "T2" })).toEqual(listed(PAYMENTS, head, [line("landing-check", "passed")]));
    expect(await ask(where, "evidence_list", { kind: "release-check" })).toEqual(listed(PAYMENTS, head, []));
  }, LIMIT);
  test("a task the plan does not have and a commit git does not know are told of, and so is a branch with no commit", async () => {
    const { where } = shown();
    expect(await ask(where, "evidence_list", { task: "T9" })).toEqual(not(ruled("named-task-is-of-the-plan", { task: "T9", tasks: ["T1", "T2"] })));
    for (const commit of ["0123456789", "main"]) expect(await ask(where, "evidence_list", { commit })).toEqual(not(message("evidence-of-an-unknown-commit", { commit })));
    writePlan(where, { criteria: CRITERIA, head: { "working-branch": "gone" } });
    expect(await ask(where, "evidence_list", {})).toEqual(not(ruled("working-branch-has-a-commit", { branch: "gone" })));
  }, LIMIT);
  test("a session that directs no run names one, which may be closed", async () => {
    const { where, head } = shown();
    const own = listed(PAYMENTS, head, [line("landing-check", "passed")]);
    await using alone = inSession(where, ALONE);
    expect(await answer(alone, "evidence_list", { run: PAYMENTS })).toEqual(own);
    expect(await answer(alone, "evidence_list", {})).toEqual(not(message("run-not-named", { open: [PAYMENTS, REFUNDS] })));
    keepInPayments(where, past(900), { kind: "run-closed", how: "finished", reason: null });
    expect(await answer(alone, "evidence_list", { run: PAYMENTS })).toEqual(own);
  }, LIMIT);
});

// ---- the form of a file

describe("evidence check", () => {
  const CHECKS = ["reuse", "one-site", "first-principles"];
  const held = (where: World, name: string, as: FactsByMessage["evidence-has-its-form"]["as"], count: number): Answer => done(message("evidence-has-its-form", { file: onDisk(where, name), as, count }));
  const everywhere = (where: World) => entriesIn(where, PAYMENTS, "evidence-recorded", "walk-recorded", "review-recorded");

  describe("a review", () => {
    const PAGE = "record/w/review.md";
    const pageOf = (where: World, question: string, ...more: readonly string[]): readonly string[] => [`reviewed: ${headOf(where)}..${headOf(where)}`, `question: ${question}`, "scope: whole", ...more];
    const CLEAN = ["result: pass", "causes: 0"];
    const CAUSE = ["result: flag", "causes: 1", "cause: 1 S2 on It leaks", "finding: 1 a.ts:3 the wall is thin", "met-by: 1 whoever fills it", "by-mistake: 1 no", "sentence: 1 The pond leaks.", "shown: 1 sh fill.sh"];

    test("one with its form is held to be a review of the question it says, and after the core was started again it is so again", async () => {
      const where = atWork();
      document(where, PAGE, ...pageOf(where, "adversarial", ...CAUSE));
      expect(await twice(where, OF_PAYMENTS, "evidence_check", { record: PAGE })).toEqual([held(where, PAGE, "adversarial", 1), held(where, PAGE, "adversarial", 1)]);
      document(where, PAGE, ...pageOf(where, "structure", ...CLEAN, ...CHECKS.map((one) => `check: ${one} PASS it is so`)));
      expect(await ask(where, "evidence_check", { record: PAGE, kind: "structure" })).toEqual(held(where, PAGE, "structure", 0));
      expect(everywhere(where)).toEqual([]);
    }, LIMIT);
    test("each thing that is wrong with one is told of by its rule", async () => {
      const where = atWork();
      const nothing = { of: "", says: "", against: "" };
      document(where, PAGE, ...pageOf(where, "evidence", ...CLEAN));
      expect(await ask(where, "evidence_check", { record: PAGE, kind: "adversarial" })).toEqual(not(ruled("review-record-says-what-it-read", { file: onDisk(where, PAGE), fault: "other-question", of: "question", says: "evidence", against: "adversarial" })));
      document(where, PAGE, "All is well.");
      expect(await ask(where, "evidence_check", { record: PAGE, kind: "evidence" })).toEqual(not(ruled("review-record-says-what-it-read", { ...nothing, file: onDisk(where, PAGE), fault: "no-range" })));
      document(where, PAGE, ...pageOf(where, "structure", ...CLEAN, "check: reuse PASS it is so"));
      expect(await ask(where, "evidence_check", { record: PAGE })).toEqual(not(ruled("structure-review-answers-every-check", { file: onDisk(where, PAGE), checks: CHECKS.slice(1), calls: [] })));
      document(where, PAGE, ...pageOf(where, "evidence", "result: pass"));
      expect(await ask(where, "evidence_check", { record: PAGE })).toEqual(not(ruled("review-cause-is-told-whole", { ...nothing, file: onDisk(where, PAGE), fault: "no-count" })));
      document(where, PAGE, ...pageOf(where, "evidence", "result: flag", "causes: 0"));
      expect(await ask(where, "evidence_check", { record: PAGE })).toEqual(not(ruled("review-result-follows-from-what-it-found", { ...nothing, file: onDisk(where, PAGE), fault: "other-result", says: "flag", against: "pass" })));
      document(where, PAGE, ...pageOf(where, "evidence", ...CAUSE, "AC-1: refuted, it leaks"));
      expect(await ask(where, "evidence_check", { record: PAGE })).toEqual(not(ruled("refuted-criterion-has-its-cause", { file: onDisk(where, PAGE), criteria: ["AC-1"] })));
    }, LIMIT);
  });

  describe("the record of a walk", () => {
    const WALK = "record/w/walk.md";
    const page = (...more: readonly string[]): readonly string[] => ["| AC | verdict |", "| --- | --- |", "| AC-9 | CONFIRMED |", "", "verdict: CONFIRMED", ...more];
    test("one with its form is held to be a walk, by a session that directs no run, and by its whole path outside the records", async () => {
      const where = atWork();
      document(where, WALK, ...page());
      document(where, "walk.md", ...page(`head: ${headOf(where).slice(0, 9)}`));
      await using alone = inSession(where, ALONE);
      expect(await answer(alone, "evidence_check", { record: WALK })).toEqual(held(where, WALK, "walk", 1));
      expect(await answer(alone, "evidence_check", { record: onDisk(where, "walk.md") })).toEqual(held(where, "walk.md", "walk", 1));
      expect(everywhere(where)).toEqual([]);
    }, LIMIT);
    test("one without its form, of a commit of another branch, or that is not there is told of", async () => {
      const where = atWork();
      const file = onDisk(where, WALK);
      expect(await ask(where, "evidence_check", { record: WALK })).toEqual(not(ruled("evidence-file-is-there", { file: WALK })));
      document(where, WALK, "All is well.");
      expect(await ask(where, "evidence_check", { record: WALK })).toEqual(not(ruled("walk-record-has-its-form", { file, fault: "no-table", of: "" })));
      git(where.project, "switch", "--quiet", "--create", "other");
      const other = committed(where.project, { "a.ts": "1" });
      git(where.project, "switch", "--quiet", "main");
      for (const commit of [other, "0123456789"]) {
        document(where, WALK, ...page(`head: ${commit}`));
        expect(await ask(where, "evidence_check", { record: WALK })).toEqual(not(ruled("evidence-is-of-the-working-branch", { file, commit, head: headOf(where) })));
      }
      withNoCommit(where);
      expect(await ask(where, "evidence_check", { record: WALK })).toEqual(not(ruled("working-branch-has-a-commit", { branch: "main" })));
    }, LIMIT);
  });

  describe("the record of cut tests", () => {
    const CUTS = "record/w/cuts.md";
    const RED = "record/w/red.log";
    const cut = (log: string): string => `cut: tests/a.test.sh § POND · fault: a hole · caught-by: tests/b.test.sh § LAKE · red: ${log}`;
    test("each test is held to its form, and the log it names to the failure it is to show", async () => {
      const where = atWork();
      const file = onDisk(where, CUTS);
      document(where, RED, "── POND", "ok", "── LAKE", "FAIL: it leaks");
      document(where, CUTS, "# Cut", cut(RED), cut(onDisk(where, RED)), "rewrite: tests/b.test.sh § LAKE · fault: a hole · red: " + RED, "cut: tests/c.test.sh § SEA · gone-with: sea.sh");
      expect(await ask(where, "evidence_check", { record: CUTS })).toEqual(held(where, CUTS, "cut-tests", 4));
      document(where, CUTS, cut("record/w/none.log"), `rewrite: tests/a.test.sh § POND · fault: a hole · red: ${RED}`, "cut: tests/a.test.sh § POND", "tests/a.test.sh went");
      expect(await ask(where, "evidence_check", { record: CUTS })).toEqual(not(
        ruled("test-that-takes-its-place-was-seen-to-fail", { file, line: 1, log: "record/w/none.log", title: "LAKE", shows: "no-such-file" }),
        ruled("test-that-takes-its-place-was-seen-to-fail", { file, line: 2, log: RED, title: "POND", shows: "no-failure" }),
        ruled("cut-test-names-what-takes-its-place", { file, line: 3, fault: "no-fault" }), ruled("cut-test-names-what-takes-its-place", { file, line: 4, fault: "neither-cut-nor-rewrite" }),
      ));
    }, LIMIT);
  });
});
