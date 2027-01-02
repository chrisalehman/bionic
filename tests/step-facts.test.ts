// What the conditions of a step are read from: a plan, a record, pages and a repository of git's that stand on the disk, and the facts
// that are made of them. The rules on a step have tests of their own, so a case here says only what was read.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, readFileSync, unlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { maskCommand } from "../payload/ts/core/mask.ts";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import { readPlan, soundOf } from "../payload/ts/domain/plan/reader.ts";
import { approvalIn, tasksWaitingFor, textOfTask } from "../payload/ts/domain/steps/approvals.ts";
import { conditionsOf, type FactsOfAStep } from "../payload/ts/domain/steps/conditions.ts";
import { write } from "../payload/ts/formats/format.ts";
import type { RunEntry } from "../payload/ts/formats/records/run-record.ts";
import { type TestRunEntry, testRuns } from "../payload/ts/formats/records/test-runs.ts";
import { worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { documentOf } from "../payload/ts/operations/plan-written.ts";
import { followedBranchOf, runUnderWay } from "../payload/ts/operations/run-read.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { type AskedFacts, planUnderWay, stepFacts } from "../payload/ts/operations/step-facts.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World } from "./start/planted.ts";
import { codeHost, git } from "./support/host.ts";
import { CORE, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { approvalOfPlan, beginRun, committed, keepInRun, keepWorktree, planAt, put, repositoryWorld, RUN, withNoCommit } from "./support/run-on-disk.ts";

const LIMIT = 60_000;
type Entry = RunEntry["entry"];
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const SUITE = "tests/pond.test.ts";
const TESTS = "sh all-tests.sh";

// ---- the world

interface Setting {
  readonly head?: readonly string[];
  readonly tasks?: readonly string[];
  /** Rows of the table of criteria. */
  readonly criteria?: readonly string[];
  /** What follows the tables of the plan. */
  readonly after?: readonly string[];
  readonly run?: readonly Entry[];
  readonly configuration?: string;
}
const TASKS = ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T2 | 5 | verify | Walk round it | T1 | 30 | - | b.ts | - |"];
/** A criterion with its type, its test and the task that shows it. */
const shows = (id: string, type: string, named: string, task: string): string => `| REQ-1 | fill it | ${id} | ${type} | ${named} | it leaks | ${task} |`;
const planText = (base: string, { head: more = [], tasks = TASKS, criteria = [], after = [] }: Setting): string => [
  "---", "canonical_sdlc_version: 15", "scale: wave", "rigor: double", "working-branch: main", `base-sha: ${base}`, ...more, "---", "## Tasks", "",
  "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |", ...tasks, "",
  "## Test design", "", "| requirement | approach | criterion | test-type | test | fails-when | task |", "| --- | --- | --- | --- | --- | --- | --- |", ...criteria, "", ...after, "",
].join("\n");
/** A project whose run is at work on `main`, with an approved plan. */
function atWork(setting: Setting = {}): World {
  const one = repositoryWorld();
  put(join(one.project, ".bionic/config.yaml"), setting.configuration ?? `regression-command: ${TESTS}\n`);
  beginRun(one, at(0), planText(head(one), setting));
  keepInRun(one, at(1), [...approvalOfPlan(one), { kind: "step-taken", step: 4 }, ...(setting.run ?? [])]);
  keepLines(one, [
    lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) }), lineOf(at(1), { kind: "failure-shown", shellCall: idOf("tool-call", "s1"), exitLine: "Exit code 1" }),
  ]);
  return one;
}
const head = ({ project }: World) => idOf("commit", git(project, "rev-parse", "HEAD"));
const docs = ({ project }: World, name: string): string => join(project, ".bionic/docs", name);

async function factsOf(one: World, { step = 5, before = "next-step", commit = null }: Partial<Pick<AskedFacts, "step" | "before" | "commit">> = {}): Promise<FactsOfAStep> {
  const store = await storeOf(one);
  const run = await runOf(idOf("run", RUN), store);
  if (run === null) throw new Error("no run");
  return stepFacts({ ...await runUnderWay(run, idOf("session", SESSION), store), step, before, commit });
}
const criterion = ({ evident, judged }: FactsOfAStep, id: string) => ({ ...evident.find((one) => one.criterion === id), ...judged.find((one) => one.criterion === id) });

// ---- the plan

describe("PLAN", () => {
  test("a sound plan has no fault, and one that breaks a rule on its text, or is gone, has", async () => {
    const one = atWork();
    expect(await factsOf(one)).toMatchObject({ step: 5, before: "next-step", faults: 0, header: { rigor: "double", workingBranch: "main" }, scale: "wave", rigor: "double", isMultiAgent: false, head: head(one) });
    put(planAt(one), planText(head(one), {}).replace("| build |", "| no-kind |"));
    expect((await factsOf(one)).faults).toBeGreaterThan(0);
    unlinkSync(planAt(one));
    expect(await factsOf(one)).toMatchObject({ faults: 1, scale: null, criteria: [] });
  }, LIMIT);
  test("a setting the principal chose stands over the plan's", async () => {
    const one = atWork({ head: ["regression: 3"] });
    expect((await factsOf(one)).runs).toMatchObject({ when: "after-landings" });
    keepInRun(one, at(2), [{ kind: "setting-chosen", setting: "regression", value: "no", direction: PROMPT }]);
    expect((await factsOf(one)).runs).toEqual({ when: "never" });
  }, LIMIT);
  test("the criteria name their tasks, and the requirements and the records are looked for where their names lead", async () => {
    const one = atWork({
      head: ["multi_agent: true", "requirements: specs/a.requirements.md", "adrs: adrs/adr-001.md · adrs/adr-002.md", "environments: macOS · Linux (fog cure: a later wave)"],
      criteria: [shows("AC-1", "live", "-", "T1,T2"), shows("AC-2", "live", "-", "9")],
    });
    put(docs(one, "adrs/adr-001.md"), "one");
    const found = await factsOf(one);
    expect(found.shownBy.map(({ criterion: id, task }) => [id, task.id])).toEqual([["AC-1", "T1"], ["AC-1", "T2"]]);
    expect(found).toMatchObject({
      isMultiAgent: true, requirements: { file: "specs/a.requirements.md", isThere: false }, records: ["adrs/adr-001.md", "adrs/adr-002.md"], absent: ["adrs/adr-002.md"],
      stated: [{ name: "macOS", untried: null }, { name: "Linux", untried: { until: "a later wave" } }],
    });
    put(docs(one, "specs/a.requirements.md"), "what is asked");
    expect((await factsOf(one)).requirements).toEqual({ file: "specs/a.requirements.md", isThere: true });
  }, LIMIT);
  test("the full tests come before the reviews where a task runs them by then and the documents follow", async () => {
    const [tested, documented] = ["| T8 | 5 | test | Run all | T1 | 30 | - | c.ts | - |", "| T9 | 7 | doc | Say so | T1 | 30 | - | d.md | - |"];
    expect((await factsOf(atWork({ tasks: [...TASKS, tested, documented] }))).isBeforeTheReviews).toBe(true);
    expect((await factsOf(atWork({ tasks: [...TASKS, documented] }))).isBeforeTheReviews).toBe(false);
    expect((await factsOf(atWork({ tasks: [...TASKS, tested] }))).isBeforeTheReviews).toBe(false);
    const dropped: Entry = { kind: "task-dropped", task: idOf("task", "T8"), reason: "not needed", direction: null };
    expect((await factsOf(atWork({ tasks: [...TASKS, tested, documented], run: [dropped] }))).isBeforeTheReviews).toBe(false);
  }, LIMIT);
  test.each<readonly [string, readonly string[], boolean]>([
    ["no note", [], false], ["a note that says what it waits for", ["## Wake Note", "", "- the vendor's answer"], true], ["a heading that says it", ["## Wake Note — the vendor's answer"], true],
    ["a heading that says it over a note that says none", ["## Wake Note — the vendor's answer", "", "(none)"], true],
    ["a note that says none", ["## Wake Note", "", "(none)"], false], ["a heading alone", ["## Wake Note", ""], false],
  ])("whether the release was put off, with %s", async (_, after, isParked) => expect((await factsOf(atWork({ after }))).isParked).toBe(isParked), LIMIT);
  test("the task whose worktree a commit is made in is given with its state and whether it waits to let the loaded text grow", async () => {
    const one = atWork({ tasks: [...TASKS, "| T3 | 4 | build | Say more | approval:doctrine-growth | 30 | - | e.md | - |"], run: [{ kind: "task-started", task: idOf("task", "T3"), worktree: idOf("worktree", "w3") }] });
    const grown = { bytes: 12, files: ["agents/a.md"] };
    const of = async (task: string | null) => {
      const { task: found, grown: by } = await factsOf(one, { step: 4, before: "commit", commit: { grown, task: task === null ? null : idOf("task", task) } });
      return [found, by];
    };
    expect(await of("T3")).toEqual([{ id: idOf("task", "T3"), is: "working", waits: true }, grown]);
    expect(await of("T1")).toEqual([{ id: idOf("task", "T1"), is: "pending", waits: false }, grown]);
    expect(await of(null)).toEqual([null, grown]);
    expect(await factsOf(one)).toMatchObject({ task: null, grown: { bytes: 0, files: [] } });
  }, LIMIT);
});

// ---- the record

const evidence = (name: string, value: string, more: Partial<Extract<Entry, { kind: "evidence-recorded" }>> = {}): Entry => ({ kind: "evidence-recorded", step: 5, name, value, failed: [], commit: null, file: null, ...more });
const walk = (one: World, name: string, more: Partial<Extract<Entry, { kind: "walk-recorded" }>> = {}): Entry =>
  ({ kind: "walk-recorded", criteria: ["AC-1"], environments: ["macOS"], commit: head(one), passed: true, file: docs(one, `record/${name}`), ...more });

describe("RECORD", () => {
  test("the newest walk's record is there, empty or absent, and it says in which environments it was made", async () => {
    const one = atWork();
    expect(await factsOf(one)).toMatchObject({ newest: null, covered: [] });
    keepInRun(one, at(2), [walk(one, "first.md", { environments: [] }), walk(one, "walk.md")]);
    const file = docs(one, "record/walk.md");
    expect(await factsOf(one)).toMatchObject({ newest: { file, is: "absent" }, covered: ["macOS"] });
    put(file, "");
    expect((await factsOf(one)).newest).toEqual({ file, is: "empty" });
    put(file, "it was walked");
    expect((await factsOf(one)).newest).toEqual({ file, is: "there" });
  }, LIMIT);
  test("the release check counts at the very head, and one that passed before is behind", async () => {
    expect((await factsOf(atWork())).releaseCheck).toBe("none");
    const one = atWork({ configuration: "release-check: sh check.sh\n" });
    expect((await factsOf(one)).releaseCheck).toBe("not-run");
    const check = (value: string): Entry => evidence("release-check", value, { commit: head(one) });
    keepInRun(one, at(2), [check("failed")]);
    expect((await factsOf(one)).releaseCheck).toBe("failed");
    keepInRun(one, at(3), [check("passed")]);
    expect((await factsOf(one)).releaseCheck).toBe("passed");
    committed(one.project, { "README.md": "1" });
    expect((await factsOf(one)).releaseCheck).toBe("behind");
  }, LIMIT);
  test("a configuration that nobody can read is none that says nothing: no step is judged by it, and one letter that cannot be read hides nothing of the rest", async () => {
    const one = atWork({ configuration: "release-check: sh check.sh\n" });
    const settings = join(one.project, ".bionic/config.yaml");
    writeFileSync(settings, Buffer.concat([Buffer.from("# caf\xe9\n", "latin1"), Buffer.from("release-check: sh check.sh\n")]));
    expect((await factsOf(one)).releaseCheck).toBe("not-run");
    chmodSync(settings, 0);
    await expect(factsOf(one)).rejects.toThrow("the configuration of the project cannot be read");
    unlinkSync(settings);
    expect((await factsOf(one)).releaseCheck).toBe("none");
  }, LIMIT);
  test("an entry whose name or step is none of a run's is no evidence", async () => {
    const one = atWork({ run: [evidence("delivered", "yes", { step: 9 }), evidence("something", "yes"), evidence("cleanup", "yes", { step: 77 })] });
    expect((await factsOf(one)).evidence).toMatchObject([{ step: 9, name: "delivered", value: "yes" }]);
  });
  test("a worktree of the run that is still there is left, and one that was taken away is not", async () => {
    const one = atWork();
    expect((await factsOf(one)).standing).toEqual([]);
    const path = keepWorktree(one, "w1", null, at(2));
    expect((await factsOf(one)).standing).toEqual([{ worktree: "w1", kind: "build" }]);
    const record = keptAt(one, worktreeOwner.place, { worktree: "w1" });
    const own = readFileSync(record, "utf8");
    put(record, own.replaceAll(`"${RUN}"`, '"another"'));
    expect((await factsOf(one)).standing).toEqual([]);
    put(record, own);
    expect((await factsOf(one)).standing).toHaveLength(1);
    // Of one that cannot be looked at nobody knows whether it is gone.
    const folder = dirname(path);
    chmodSync(folder, 0);
    try { await expect(factsOf(one)).rejects.toThrow("it cannot be told what stands at"); } finally { chmodSync(folder, 0o755); }
    git(one.project, "worktree", "remove", path);
    expect((await factsOf(one)).standing).toEqual([]);
  }, LIMIT);
});

// ---- the branch

describe("BRANCH", () => {
  const MERGED = { tasks: [...TASKS, "| T9 | 8 | integrate | Merge it | T1 | 30 | - | - | - |"], head: ["integration-branch: line"] };
  test("the release is merged once the branch it goes to holds the head", async () => {
    expect(await factsOf(atWork())).toMatchObject({ merge: "no-branch", isMerged: false, integrations: [] });
    const one = atWork(MERGED);
    expect(await factsOf(one)).toMatchObject({ merge: "not-known", isMerged: true, integrations: ["pending"] });
    git(one.project, "branch", "line");
    expect((await factsOf(one)).merge).toBe("seen");
    committed(one.project, { "a.ts": "1" });
    expect((await factsOf(one)).merge).toBe("not-seen");
    // With an `origin` the branch counts as it was last fetched, and this one never was.
    git(one.project, "remote", "add", "origin", codeHost().bare);
    git(one.project, "branch", "-f", "line");
    expect((await factsOf(one)).merge).toBe("not-known");
    git(one.project, "update-ref", "refs/remotes/origin/line", head(one));
    expect((await factsOf(one)).merge).toBe("seen");
  }, LIMIT);
  test("a repository with no commit has no head, and nothing that was shown, tested or checked stands for one", async () => {
    const one = atWork({ ...MERGED, configuration: `regression-command: ${TESTS}\nrelease-check: sh check.sh\n`, criteria: [shows("AC-1", "live", `\`${SUITE} § POND\``, "T1")] });
    const before = head(one);
    keepInRun(one, at(2), [evidence("release-check", "passed", { commit: before }), { kind: "approval-given", of: "release", documents: [], commit: before, early: false, number: null, direction: PROMPT }]);
    withNoCommit(one);
    expect(() => git(one.project, "cat-file", "-e", before)).toThrow();
    const found = await factsOf(one);
    expect(found).toMatchObject({ head: null, faults: 0, state: { is: "never-run" }, releaseCheck: "behind", merge: "not-known", approvedAt: before, since: "not-read" });
    expect(criterion(found, "AC-1")).toMatchObject({ state: "not-shown", isDue: true });
    git(one.project, "commit", "-q", "--allow-empty", "-m", "the first");
    git(one.project, "branch", "line");
    expect(await factsOf(one)).toMatchObject({ head: head(one), merge: "seen" });
  }, LIMIT);
  test("where the branch it goes to has a commit and the run's own has none, the release is not merged there", async () => {
    const one = atWork(MERGED);
    git(one.project, "branch", "line");
    git(one.project, "update-ref", "-d", "refs/heads/main");
    expect(await factsOf(one)).toMatchObject({ head: null, merge: "not-seen" });
  }, LIMIT);
  test("where git cannot be asked, no step is judged by what it did not say", async () => {
    const one = atWork();
    writeFileSync(join(one.project, ".git/HEAD"), "no branch");
    await expect(factsOf(one)).rejects.toThrow("git refused");
  }, LIMIT);
  test("what was committed since the approved version is told, as prose or as code", async () => {
    const one = atWork(MERGED);
    expect(await factsOf(one)).toMatchObject({ approvedAt: null, since: [] });
    const approved = head(one);
    keepInRun(one, at(2), [{ kind: "approval-given", of: "release", documents: [], commit: approved, early: false, number: null, direction: PROMPT }]);
    const prose = committed(one.project, { "README.md": "1" });
    const code = idOf("commit", committed(one.project, { "a.ts": "1" }));
    expect(await factsOf(one)).toMatchObject({ approvedAt: approved, head: code, since: [{ commit: prose, changes: "prose" }, { commit: code, changes: "code" }] });
  }, LIMIT);
});

// ---- an approval given in advance

test("an approval given in advance lets the tasks that waited for it start, and none once one of them changed, came new, or it was withdrawn", async () => {
  const waits = (id: string, does: string): string => `| ${id} | 4 | build | ${does} | approval:deploy-db | 30 | - | ${id}.ts | - |`;
  const [six, eight] = [waits("T6", "Fill the pond"), waits("T8", "Stock it")];
  const one = atWork({ tasks: [...TASKS, six, eight] });
  const written = (...tasks: readonly string[]): void => put(planAt(one), planText(head(one), { tasks: [...TASKS, ...tasks] }));
  /** What is known of the approval, and the tasks that still wait for it. */
  const seen = async () => {
    const store = await storeOf(one);
    const run = await runOf(idOf("run", RUN), store);
    if (run === null) throw new Error("no run");
    const under = await runUnderWay(run, idOf("session", SESSION), store);
    const { plan } = await planUnderWay(under);
    const { order } = await followedBranchOf(under, plan, []);
    const waiting = order.filter((start) => start.waits.some((wait) => wait.for === "dependency" && wait.dependency.on === "approval" && wait.dependency.name === "deploy-db"));
    return [approvalIn((await factsOf(one)).approvals, "deploy-db").is, waiting.map(({ task }) => String(task)).toSorted(), plan] as const;
  };
  const [before, held, plan] = await seen();
  expect([before, held]).toEqual(["absent", ["T6", "T8"]]);
  keepInRun(one, at(2), [{ kind: "approval-given", of: "deploy-db", documents: tasksWaitingFor("deploy-db", plan).map(textOfTask), commit: null, early: true, number: idOf("early-approval", "standing-1"), direction: PROMPT }]);
  expect((await seen()).slice(0, 2)).toEqual(["standing", []]);
  // The size of a task and another task's text are not what was said yes to.
  written(six.replace("| 30 |", "| 45 |"), eight, "| T9 | 4 | build | Weed it | - | 30 | - | w.ts | - |");
  expect((await seen()).slice(0, 2)).toEqual(["standing", []]);
  written(six, eight.replace("Stock it", "Stock it with carp"));
  expect((await seen()).slice(0, 2)).toEqual(["absent", ["T6", "T8"]]);
  written(six, eight, waits("T9", "Fill the second pond"));
  expect((await seen()).slice(0, 2)).toEqual(["absent", ["T6", "T8", "T9"]]);
  written(six);
  expect((await seen()).slice(0, 2)).toEqual(["standing", []]);
  keepInRun(one, at(3), [{ kind: "approval-withdrawn", of: "deploy-db", early: true, direction: PROMPT }]);
  expect((await seen()).slice(0, 2)).toEqual(["absent", ["T6"]]);
}, LIMIT);

// ---- test runs, criteria and reviews

/** The record of one run of the whole test command at this commit, and how it was reported. */
function keepTestRun(one: World, commit: string, seconds: number, as: "passed" | "failed"): void {
  const state = { commit: idOf("commit", commit), clean: true };
  const line = (entry: TestRunEntry["entry"]): string => write(testRuns, { at: at(seconds), core: CORE, session: idOf("session", SESSION), call: idOf("tool-call", "t1"), override: null, entry });
  put(keptAt(one, testRuns.place, { worktree: "w1" }), [
    line({ kind: "test-run-intended", command: maskCommand({ raw: TESTS }), typed: null, configuration: digestOf(new Uint8Array(readFileSync(join(one.project, ".bionic/config.yaml")))), state }),
    line({ kind: "test-run-reported", report: as === "passed" ? { as } : { as, exitLine: "Exit code 1" }, ran: maskCommand({ raw: TESTS }), state }),
  ].map((text) => `\n${text}`).join(""));
}
const NAMED = `\`${SUITE} § POND\``;
const landed = (one: World, task: string): Entry => ({ kind: "landed", how: "queue", task: idOf("task", task), commit: head(one) });

describe("CRITERIA", () => {
  test("a full test run shows a criterion whose test its commit holds, for as long as only prose follows", async () => {
    const one = atWork({ criteria: [shows("AC-1", "live", NAMED, "T1"), shows("AC-2", "live", `\`${SUITE} § LAKE\``, "T1"), shows("AC-3", "human", "-", "T1")] });
    const states = async () => { const found = await factsOf(one); return [found.state.is, ...found.criteria.map(({ state }) => state)]; };
    const tested = committed(one.project, { [SUITE]: 'test("POND", () => {});\n' });
    expect(await states()).toEqual(["never-run", "not-shown", "not-shown", "not-shown"]);
    keepTestRun(one, tested, 5, "passed");
    expect(await states()).toEqual(["passed", "shown", "not-shown", "not-shown"]);
    committed(one.project, { "README.md": "1" });
    expect(await states()).toEqual(["passed", "shown", "not-shown", "not-shown"]);
    committed(one.project, { "a.ts": "1" });
    expect(await states()).toEqual(["changed-since", "not-shown", "not-shown", "not-shown"]);
  }, LIMIT);
  test("a full test run counts for the configuration it was made with, and for the branch its commit is on", async () => {
    const one = atWork();
    keepTestRun(one, head(one), 5, "passed");
    expect((await factsOf(one)).state.is).toBe("passed");
    put(join(one.project, ".bionic/config.yaml"), `regression-command: ${TESTS}\n# with another word in it\n`);
    expect((await factsOf(one)).state.is).toBe("never-run");
    git(one.project, "checkout", "-q", "-b", "side");
    const beside = committed(one.project, { "a.ts": "1" });
    git(one.project, "checkout", "-q", "main");
    keepTestRun(one, beside, 6, "passed");
    expect((await factsOf(one)).state.is).toBe("run-elsewhere");
  }, LIMIT);
  test("a criterion that several tasks show is due once all of them are over, at the step of the last", async () => {
    const one = atWork({ criteria: [shows("AC-1", "live", "-", "T1, T2")] });
    const due = async () => criterion(await factsOf(one), "AC-1").isDue;
    expect(await due()).toBe(false);
    keepInRun(one, at(2), [landed(one, "T1")]);
    expect(await due()).toBe(false);
    keepInRun(one, at(3), [landed(one, "T2")]);
    expect(await due()).toBe(true);
  }, LIMIT);
  test("a criterion is due once its task is over, and the file that shows it is looked for", async () => {
    const one = atWork({ criteria: [shows("AC-1", "measure", "-", "T2"), shows("AC-2", "live", "-", "9")] });
    expect(criterion(await factsOf(one), "AC-1")).toMatchObject({ tier: "measured", state: "not-shown", isDue: false, isFileThere: null });
    const file = docs(one, "record/measured.md");
    keepInRun(one, at(2), [landed(one, "T2")]);
    expect(criterion(await factsOf(one), "AC-1")).toMatchObject({ state: "not-shown", isDue: true });
    expect(criterion(await factsOf(one), "AC-2")).toMatchObject({ isDue: false });
    keepInRun(one, at(3), [evidence("criterion", "AC-1", { commit: head(one), file })]);
    expect(criterion(await factsOf(one), "AC-1")).toMatchObject({ state: "shown", isFileThere: false });
    put(file, "12");
    expect(criterion(await factsOf(one), "AC-1")).toMatchObject({ state: "shown", isFileThere: true });
    expect(criterion(await factsOf(one, { step: 9 }), "AC-2")).toMatchObject({ isDue: false });
    keepInRun(one, at(4), [evidence("delivered", "yes", { step: 9 })]);
    expect(criterion(await factsOf(one, { step: 9 }), "AC-2")).toMatchObject({ isDue: true });
  }, LIMIT);
  test("a later walk that fails takes the evidence back, and the principal's waiver stands over it", async () => {
    const one = atWork({ criteria: [shows("AC-1", "live", "-", "T1")] });
    const state = async () => criterion(await factsOf(one), "AC-1").state;
    keepInRun(one, at(2), [walk(one, "a.md")]);
    expect(await state()).toBe("shown");
    keepInRun(one, at(3), [walk(one, "b.md", { passed: false })]);
    expect(await state()).toBe("failed");
    keepInRun(one, at(4), [{ kind: "waiver-given", of: "AC-1", commit: head(one), reason: "not this year", direction: PROMPT }]);
    expect(await state()).toBe("waived");
  }, LIMIT);
  test("one a person is to see is seen once the principal said so", async () => {
    const one = atWork({ criteria: [shows("AC-1", "human", "-", "T1")] });
    expect(criterion(await factsOf(one, { step: 8 }), "AC-1")).toMatchObject({ tier: "human", isSeen: false, owes: "ruling" });
    keepInRun(one, at(2), [{ kind: "approval-given", of: "AC-1", documents: [], commit: head(one), early: false, number: null, direction: PROMPT }]);
    expect(criterion(await factsOf(one, { step: 8 }), "AC-1")).toMatchObject({ isSeen: true, owes: "nothing" });
  }, LIMIT);
  test("a yes in advance to the name of a criterion, where a task waits for it, is not that the principal saw it", async () => {
    const one = atWork({ criteria: [shows("AC-1", "human", "-", "T1")], tasks: [...TASKS, "| T9 | 4 | build | Open the gate | approval:AC-1 | 30 | - | g.ts | - |"] });
    const document = documentOf(readFileSync(planAt(one), "utf8"));
    const documents = tasksWaitingFor("AC-1", soundOf(readPlan(document))).map(textOfTask);
    keepInRun(one, at(2), [{ kind: "approval-given", of: "AC-1", documents, commit: null, early: true, number: idOf("early-approval", "standing-1"), direction: PROMPT }]);
    const facts = await factsOf(one, { step: 8 });
    expect([approvalIn(facts.approvals, "AC-1").is, criterion(facts, "AC-1")]).toMatchObject(["standing", { isSeen: false, owes: "ruling" }]);
  }, LIMIT);
  test("a corrected test shows the criterion once an evidence review confirmed it by that test, and until then none does", async () => {
    const one = atWork({ criteria: [shows("AC-1", "live", NAMED, "T1")] });
    const base = head(one);
    const commit = committed(one.project, { [SUITE]: 'test("POND", () => {});\ntest("LAKE", () => {});\n' });
    keepTestRun(one, commit, 5, "passed");
    expect(criterion(await factsOf(one), "AC-1").state).toBe("shown");
    keepInRun(one, at(6), [{ kind: "criterion-test-changed", criterion: "AC-1", from: `${SUITE} § POND`, to: `${SUITE} § LAKE`, why: null, direction: PROMPT }]);
    expect(criterion(await factsOf(one), "AC-1").state).toBe("not-shown");
    const page = docs(one, "record/evidence.md");
    put(page, [`reviewed: ${base}..${commit}`, "question: evidence", "result: pass", "scope: whole", "causes: 0", `AC-1: confirmed, by ${SUITE} § LAKE`, ""].join("\n"));
    keepInRun(one, at(7), [{ kind: "review-recorded", question: "evidence", commit: idOf("commit", commit), reviewer: null, file: page, digest: digestOf(new Uint8Array(readFileSync(page))), result: "pass" }]);
    const found = await factsOf(one, { step: 6 });
    expect(criterion(found, "AC-1")).toMatchObject({ state: "shown", owes: "nothing" });
    expect(found.questions.map(({ question, state }) => [question, state.is])).toContainEqual(["evidence", "covered"]);
  }, LIMIT);
  test("a review that refutes a criterion stands over the evidence for it, and a later step then asks for a ruling", async () => {
    const one = atWork({ criteria: [shows("AC-1", "live", "-", "T1")], head: ["scale: epic"] });
    const base = head(one);
    const commit = committed(one.project, { "a.ts": "1" });
    const page = docs(one, "record/evidence.md");
    put(page, [`reviewed: ${base}..${commit}`, "question: evidence", "result: fail", "scope: whole", "causes: 0", "AC-1: refuted, it leaks", ""].join("\n"));
    keepInRun(one, at(7), [
      { kind: "review-recorded", question: "evidence", commit: idOf("commit", commit), reviewer: null, file: page, digest: digestOf(new Uint8Array(readFileSync(page))), result: "fail" },
      evidence("criterion", "AC-1", { commit: idOf("commit", commit), file: page }),
    ]);
    expect(criterion(await factsOf(one, { step: 8 }), "AC-1")).toMatchObject({ state: "refuted", owes: "ruling" });
  }, LIMIT);
});

describe("WHOLE", () => {
  test("every condition of every step is read from the facts, and a run that has just begun to build meets what a commit owes", async () => {
    const one = atWork();
    for (const step of [0, 1, 2, 3, 4, 5, 6, 7, 8, 9] as const) {
      for (const before of ["next-step", "commit"] as const) expect({ step, before, asks: conditionsOf(await factsOf(one, { step, before })).length > 0 }).toEqual({ step, before, asks: true });
    }
    expect(conditionsOf(await factsOf(one, { step: 4, before: "commit" })).filter(({ state }) => state !== "met")).toEqual([]);
    expect(conditionsOf(await factsOf(one, { step: 6 })).filter(({ state }) => state !== "met").map(({ name }) => name)).toContain("step-has-its-reviews");
  }, LIMIT);
});
