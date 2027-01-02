// The tools on the evidence of a run, each from end to end: a call that does its job with the entries it wrote read back, a call each of
// its rules refuses, a call by one who may not make it, and the same call to a core that was started again. Each goes through the stub to
// the plugin as it ships.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import type { FactsByRule } from "../../payload/ts/domain/declared.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { git } from "../support/host.ts";
import { committed } from "../support/run-on-disk.ts";
import {
  document, type Entry, expectNothingRecorded, headOf, keepInPayments, keepShownFailure, keepTestRun, type KeptTestRun, LIMIT, onDisk, past, reviewed, shows, withPlan, writePlan,
} from "../support/run-with-criteria.ts";
import { answer, type Answer, done, entriesIn, expectOnlyTheOrchestrator, message, not, ruled, twice } from "../support/tool-answers.ts";
import { inSession, OF_PAYMENTS, PAYMENTS } from "../support/two-runs.ts";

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
const ask = async (where: World, tool: Parameters<typeof answer>[1], given: Parameters<typeof answer>[2]): Promise<Answer> => { await using claude = inSession(where, OF_PAYMENTS); return await answer(claude, tool, given); };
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
  test("none is recorded where the working branch has no commit, git says nothing, the record cannot be written or the run is over", async () => {
    const where = atWork();
    document(where, LOG, "all is well");
    keepShownFailure(where, past(1));
    keepTestRun(where, { command: ALL, when: past(2), report: PASSED });
    writePlan(where, { criteria: CRITERIA, head: { "working-branch": "gone" } });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("working-branch-has-a-commit", { branch: "gone" })));
    writePlan(where, { criteria: CRITERIA });
    const named = join(where.project, ".git/HEAD");
    const held = readFileSync(named);
    writeFileSync(named, "no branch");
    const [words, failed] = await ask(where, "evidence_add", GIVEN);
    expect([failed, words.includes("git did not say at which commit the project stands"), words.includes("nothing was done")]).toEqual([true, true, true]);
    writeFileSync(named, held);
    await expectNothingRecorded(where, { tool: "evidence_add", given: GIVEN, notRecorded: "bionic: it could not be made sure that the evidence in" });
  }, LIMIT);
  test("it is the orchestrator's alone", async () => expectOnlyTheOrchestrator(withPlan(), "evidence_add", GIVEN), LIMIT);
});

// ---- a task

describe("evidence add, a task", () => {
  const GIVEN = { kind: "task", evidence: [LOG] };
  const entry = (where: World, file = LOG): Recorded => ({ kind: "evidence-recorded", step: 0, name: "task", value: "passed", failed: [], commit: headOf(where), file: onDisk(where, file) });
  const shown = (where: World, command: string, file = LOG): Answer => done(message("task-was-shown", { file: onDisk(where, file), commit: headOf(where), command }));
  const facts = (where: World) => ({ file: onDisk(where, LOG), commit: headOf(where), head: headOf(where) });

  test("the newest run at the head that showed something shows it, whatever its command", async () => {
    const where = atWork();
    document(where, LOG, "all is well");
    keepTestRun(where, { command: "sh some.sh", when: past(2), report: PASSED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("passing-test-run-needs-a-shown-failure", { commit: headOf(where), type: "false", shell: "not-shown" })));
    keepShownFailure(where, past(3));
    keepTestRun(where, { command: ALL, when: past(4), report: PASSED, clean: false });
    expect(await twice(where, OF_PAYMENTS, "evidence_add", GIVEN)).toEqual([shown(where, "sh some.sh"), shown(where, "sh some.sh")]);
    expect(evidence(where)).toEqual([entry(where), entry(where)]);
    keepTestRun(where, { command: ALL, when: past(5), report: FAILED });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-says-that-it-passed", { file: onDisk(where, LOG), ended: "failed" })));
    committed(where.project, { "README.md": "1" });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(message("task-has-no-run-at-the-head", { head: headOf(where) })));
  }, LIMIT);
  test("one over a change that was not committed shows nothing", async () => {
    const where = atWork();
    document(where, LOG, "all is well");
    keepTestRun(where, { command: ALL, when: past(4), report: PASSED, clean: false });
    expect(await ask(where, "evidence_add", GIVEN)).toEqual(not(ruled("evidence-is-of-committed-work", { file: onDisk(where, LOG) })));
    expect(evidence(where)).toEqual([]);
  }, LIMIT);
  test("a review shows it that read up to the head and did not fail the work, with no test run", async () => {
    const where = atWork();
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
    expect([await stands(where, "AC-1"), await stands(where, "AC-2"), await stands(where, "AC-3")]).toEqual([
      expect.stringContaining("It is met, shown by a walk"), expect.stringContaining("It is not met: a walk"), expect.stringContaining("Nothing shows yet"),
    ]);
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
    expect((await ask(where, "evidence_add", { ...GIVEN, evidence: [WALK, other] }))[1]).toBe(false);
    expect(walks(where)).toEqual([entry(where, ["AC-1"]), entry(where, ["AC-1"]), entry(where, ["AC-2"], { file: onDisk(where, other) })]);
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
