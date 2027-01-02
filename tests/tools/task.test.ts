// The tools on tasks from end to end: what each does where it may, with what the run's record and the disk hold of it after, each rule on a
// call it refuses, and who may not call. Each call is put to the plugin as it ships, through the stub.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, readFileSync, unlinkSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { readBrief } from "../../payload/ts/domain/agents/brief-reader.ts";
import { commandOfALandingCheck } from "../../payload/ts/domain/landing/check.ts";
import { documentCopy } from "../../payload/ts/formats/claims/document-copy.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import type { ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, type World } from "../start/planted.ts";
import type { Called, Caller } from "../stub/claude-code.ts";
import { type Entry, headOf, kept, open, type Setting, worldOf } from "../support/guarded-command.ts";
import { git } from "../support/host.ts";
import { keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, keepInRun, planAt, put, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { callLessTheOffer as call, did, letThrough, refused, type RuleSaid, ruleSays, says } from "../support/tool-answers.ts";
import { ALONE, keepAgent, turnedAway } from "../support/two-runs.ts";

const LIMIT = 60_000;
// What stands for a part of a text.
const containing: (text: string) => unknown = expect.stringContaining;
const matching: (pattern: RegExp) => unknown = expect.stringMatching;
const answerOf = async (claude: Caller, tool: ToolName, given: Arguments = {}): Promise<Called["result"]> => (await call(claude, tool, given)).result;


const [T1, T2] = [idOf("task", "T1"), idOf("task", "T2")];
const started = (task: typeof T1, worktree: string | null = null): Entry => ({ kind: "task-started", task, worktree: worktree === null ? null : idOf("worktree", worktree) });
const ready = (one: World, task: typeof T1): Entry => ({ kind: "task-ready", task, commit: headOf(one.project) });
const landed = (one: World, task: typeof T1): Entry => ({ kind: "landed", task, commit: headOf(one.project), how: "queue" });
/** The entries of these kinds, as the record has them. */
const entriesOf = (one: World, ...kinds: readonly Entry["kind"][]): readonly Entry[] => runEntriesOf(one).filter(({ kind }) => kinds.includes(kind));
const keep = (one: World, ...entries: readonly Entry[]): void => keepInRun(one, at(2), entries);
const digger = (one: World, task = "T1", name = `digger-${task}`) => keepAgent(one, SESSION, { name, type: "bionic:implementor", run: RUN, task });
/** A row of the plan's table, by what differs from a task that builds something. */
const row = (id: string, { step = "4", kind = "build", does = "Dig the pond", deps = "-", size = "30", serves = "-", files = `${id.toLowerCase()}.ts`, artifact = "-" } = {}): string => `| ${[id, step, kind, does, deps, size, serves, files, artifact].join(" | ")} |`;

/** One who may not call it is told so, and nothing is recorded: an agent, where only the orchestrator may, and the main thread of another session. */
function notForOthers(tool: "task_drop" | "task_brief" | "task_start", given: Arguments, by: readonly ("agent" | "another-session")[]): void {
  for (const who of by) {
    test(`${who === "agent" ? "an agent" : "the main thread of another session"} is turned away, and nothing is recorded`, async () => {
      const one = worldOf({});
      const agent = digger(one);
      const before = runEntriesOf(one);
      await using claude = who === "agent" ? open(one) : session(SHIPPED, { session: "6a7d1e0f-1111-4222-8333-444455556666" }, one);
      const { reasons } = await claude.happened("PreToolUse", `${OWN_TOOL}${tool}`, { tool_input: given, tool_use_id: "toolu_not", ...(who === "agent" ? agent : {}) });
      expect(reasons).toEqual([turnedAway(tool, who)]);
      expect((await claude.send(tool, given, "toolu_not")).failed).toBe(true);
      expect(runEntriesOf(one)).toEqual(before);
    }, LIMIT);
  }
}

// ---- drop

describe("DROP", () => {
  const DROP = "task_drop";
  const GIVEN = { task: "T2", why: "the pond was enough" };
  const dropped = (one: World): readonly Entry[] => entriesOf(one, "task-dropped");

  test("a task is recorded as dropped with its reason and the principal's word, the plan stays as it is, and dropped again it is so again", async () => {
    const one = worldOf({});
    await using claude = open(one);
    const { id, result } = await call(claude, DROP, GIVEN);
    expect(result).toEqual(did(says({ message: "task-recorded-as-dropped", facts: { task: "T2", worktrees: [] } })));
    expect(result.text).toContain("T2 is dropped");
    expect(dropped(one)).toEqual([{ kind: "task-dropped", task: T2, reason: GIVEN.why, direction: { how: "permission-prompt", call: idOf("tool-call", id) } }]);
    await claude.endCore();
    expect(await answerOf(claude, DROP, GIVEN)).toEqual(result);
    expect(dropped(one)).toHaveLength(2);
  }, LIMIT);

  test("one that was started and whose agent is gone is dropped, and each worktree of it that stands is named", async () => {
    const one = worldOf({ worktrees: { "T1-pond": { agent: "digger-T1", task: "T1" }, "T2-walk": { agent: "walker-T2", task: "T2" } }, run: [started(T1, "T1-pond")] });
    await using claude = open(one);
    const { failed, text } = await answerOf(claude, DROP, { ...GIVEN, task: "T1" });
    expect(failed).toBe(false);
    expect(text).toContain(join(one.project, ".worktrees/T1-pond"));
    expect(text).toContain("worktree remove");
    expect(text).not.toContain("T2-walk");
  }, LIMIT);

  const REFUSED: Readonly<Record<string, Setting & { readonly task?: string; readonly says: RuleSaid }>> = {
    "no task of the plan": { task: "T9", says: ["named-task-is-of-the-plan", { task: "T9", tasks: ["T1", "T2"] }] },
    "a task of a plan that is not in force": { step: 3, unapproved: true, says: ["drop-follows-the-approved-plan", { task: "T1", step: 3 }] },
    "a task that has landed": { then: (one) => keep(one, started(T1), landed(one, T1)), says: ["no-drop-of-landed-task", { task: "T1" }] },
    "a task its agent works on": { then: (one) => { digger(one); keep(one, started(T1)); }, says: ["no-drop-of-task-at-work", { task: "T1", agents: ["digger-T1"], waitsToLand: false }] },
    "a task that waits to land": { then: (one) => keep(one, started(T1, "T1-pond"), ready(one, T1)), says: ["no-drop-of-task-at-work", { task: "T1", agents: [], waitsToLand: true }] },
  };
  for (const [what, { task = "T1", says: why, ...setting }] of Object.entries(REFUSED)) {
    test(`${what} is not dropped, and the same call after the core was ended says the same`, async () => {
      const one = worldOf(setting);
      await using claude = open(one);
      expect(await answerOf(claude, DROP, { ...GIVEN, task })).toEqual(refused(why));
      await claude.endCore();
      expect(await answerOf(claude, DROP, { ...GIVEN, task })).toEqual(refused(why));
      expect(dropped(one)).toEqual([]);
    }, LIMIT);
  }
  test("a task whose row is not understood is one of the plan's all the same", async () => {
    const one = worldOf({ tasks: [row("T1", { kind: "digging" }), row("T2")] });
    await using claude = open(one);
    expect((await answerOf(claude, DROP, { ...GIVEN, task: "T1" })).failed).toBe(false);
  }, LIMIT);
  notForOthers(DROP, GIVEN, ["agent", "another-session"]);
});

// ---- what cannot be read

describe("UNREAD", () => {
  const CALLS: readonly (readonly [ToolName, Arguments])[] = [["task_list", {}], ["task_show", { task: "T1" }], ["task_brief", { task: "T1" }], ["task_drop", { task: "T1", why: "no need" }]];

  test("where the record of another session cannot be read whole, each answer says that there may be an agent it does not name", async () => {
    const one = worldOf({});
    keepPlan(one);
    await using claude = open(one);
    for (const [tool, given] of CALLS.slice(0, 2)) expect((await answerOf(claude, tool, given)).text).not.toContain("could not be read whole");
    keepLines(one, ["{}"], ALONE);
    for (const [tool, given] of CALLS) {
      const { failed, text } = await answerOf(claude, tool, given);
      expect({ tool, failed }).toEqual({ tool, failed: false });
      expect(text).toEndWith(`\n\n${says({ message: "agents-not-read", facts: { sessions: [ALONE] } })}`);
    }
  }, LIMIT);

  test("where the project's configuration cannot be read, each of them says so, and none does anything", async () => {
    const one = worldOf({});
    keepPlan(one);
    const settings = join(one.project, ".bionic/config.yaml");
    if (existsSync(settings)) unlinkSync(settings);
    mkdirSync(settings);
    await using claude = open(one);
    const before = runEntriesOf(one);
    for (const [tool, given] of [...CALLS, ["task_start", { task: "T1" }] as const]) expect({ tool, ...await answerOf(claude, tool, given) }).toEqual({ tool, failed: true, text: says({ message: "configuration-of-tasks-not-read", facts: { file: settings } }) });
    expect(runEntriesOf(one)).toEqual(before);
  }, LIMIT);
});

// ---- list

describe("LIST", () => {
  const LIST = "task_list";
  /** What the list says of each task, by its id. */
  const linesIn = (text: string): Readonly<Record<string, string>> => Object.fromEntries(text.split("\n").flatMap((line) => { const [, id] = /^(T\d+) · /.exec(line) ?? []; return id === undefined ? [] : [[id, line] as const]; }));
  const ROWS = [row("T1", { does: "Dig the pond. It is deep" }), row("T2", { does: "Fill it · waits-row: the hole", deps: "T1", size: "10" }), row("T3", { size: "90" }), row("T4", { deps: "T3", size: "60" }), row("T5", { deps: "ext:the-digger" })];

  test("each task of the plan is told with its state, its agent and what it waits for, in the order of the plan", async () => {
    const one = worldOf({ tasks: ROWS, run: [started(T1)] });
    digger(one);
    await using claude = open(one);
    const result = await answerOf(claude, LIST);
    expect(result.failed).toBe(false);
    expect(linesIn(result.text)).toEqual({
      T1: "T1 · Dig the pond · build, step 4, 30 min · at work, with digger-T1",
      T2: "T2 · Fill it · build, step 4, 10 min · not started, waits for T1",
      T3: "T3 · Dig the pond · build, step 4, 90 min · may start",
      T4: "T4 · Dig the pond · build, step 4, 60 min · not started, waits for T3",
      T5: "T5 · Dig the pond · build, step 4, 30 min · not started, waits for the-digger, outside the run",
    });
    expect(Object.keys(linesIn(result.text))).toEqual(["T1", "T2", "T3", "T4", "T5"]);
    await claude.endCore();
    expect(await answerOf(claude, LIST)).toEqual(result);
  }, LIMIT);

  test("in the order they can be done in, what is over comes first, then what is at work, then the longest line of work", async () => {
    const one = worldOf({ tasks: [row("T1", { size: "5" }), ...ROWS.slice(1)], then: (world) => keep(world, started(T2), landed(world, T2), started(idOf("task", "T5"))) });
    await using claude = open(one);
    expect(Object.keys(linesIn((await answerOf(claude, LIST, { ordered: true })).text))).toEqual(["T2", "T5", "T3", "T1", "T4"]);
  }, LIMIT);

  test("what is over stands in the order in which it ended, whether it landed or was dropped", async () => {
    const one = worldOf({ tasks: ROWS });
    const T5 = idOf("task", "T5");
    keepInRun(one, at(3), [started(T5), landed(one, T5)]);
    keepInRun(one, at(4), [{ kind: "task-dropped", task: T2, reason: "no need", direction: null }]);
    await using claude = open(one);
    expect(Object.keys(linesIn((await answerOf(claude, LIST, { ordered: true })).text))).toEqual(["T5", "T2", "T3", "T1", "T4"]);
  }, LIMIT);

  test("asked for what has landed it tells of nothing else, and where nothing has it says so", async () => {
    const one = worldOf({ tasks: ROWS });
    await using claude = open(one);
    expect((await answerOf(claude, LIST, { landed: true })).text).toContain("no task of the run wave-1 has landed.");
    keep(one, started(T1), landed(one, T1), { kind: "task-dropped", task: T2, reason: "no need", direction: null });
    const { text } = await answerOf(claude, LIST, { landed: true });
    expect(Object.keys(linesIn(text))).toEqual(["T1"]);
    expect(linesIn(text)["T1"]).toContain(`landed at ${headOf(one.project)}`);
  }, LIMIT);

  test("what became of a task is told: one that came back with its reason, one that waits to land, one that was dropped", async () => {
    const one = worldOf({
      tasks: [...ROWS.slice(0, 3)],
      then: (world) => keep(world, started(T1, "w1"), ready(world, T1), { kind: "landing-returned", task: T1, reason: "its test fails", direction: null }, started(T2, "w2"), ready(world, T2), { kind: "task-dropped", task: idOf("task", "T3"), reason: "no need", direction: null }),
    });
    await using claude = open(one);
    const lines = linesIn((await answerOf(claude, LIST)).text);
    expect([lines["T1"], lines["T2"], lines["T3"]].map((line) => line?.split(" · ").at(-1))).toEqual(["came back from its landing: its test fails", "waits to land", "dropped: no need"]);
  }, LIMIT);

  test("a row that is not understood is named, and so is a task of the record that the plan no longer has", async () => {
    const one = worldOf({ tasks: [row("T1", { kind: "digging" }), row("T2")], run: [started(idOf("task", "T8"))] });
    await using claude = open(one);
    const { text } = await answerOf(claude, LIST);
    expect(text).toContain("these rows of the plan are not understood, so nothing is told of them: T1.");
    expect(linesIn(text)).toMatchObject({ T2: containing("may start"), T8: "T8 · no longer in the plan · at work, with no agent" });
  }, LIMIT);

  test("while the principal's halt stands that is told once, and no task is said to wait for it", async () => {
    const one = worldOf({ run: [{ kind: "halt-given", words: "stop", direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } }] });
    await using claude = open(one);
    const { text } = await answerOf(claude, LIST);
    expect(text.match(/halted the run/g)).toHaveLength(1);
    expect(linesIn(text)["T1"]).toEndWith("not started");
  }, LIMIT);

  test("of a closed run nothing waits, and anyone may read it, also in a session that directs no run", async () => {
    const one = worldOf({ then: (world) => keep(world, started(T1), landed(world, T1), { kind: "run-closed", how: "abandoned", reason: null }) });
    await using claude = session(SHIPPED, { session: "6a7d1e0f-1111-4222-8333-444455556666" }, one);
    const { failed, text } = await answerOf(claude, LIST, { run: RUN });
    expect(failed).toBe(false);
    expect(linesIn(text)).toMatchObject({ T1: containing("landed at"), T2: matching(/not started$/) });
    expect((await answerOf(claude, LIST)).failed).toBe(true);
  }, LIMIT);
});

// ---- show

describe("SHOW", () => {
  const SHOW = "task_show";
  const show = (claude: Caller, task = "T1") => answerOf(claude, SHOW, { task });
  const RUNS = "test-files: tests/*.test.ts\ntest-command: bun test\n";

  test("a task is shown as the plan has it, with its state, its agent and the worktree it is done in, and the same after the core was ended", async () => {
    const one = worldOf({
      tasks: [row("T1", { does: "Dig the pond. It is deep", serves: "R1, AC-1.2", files: "a.ts, b.ts", artifact: "record/w/T1.md" }), row("T2")],
      // A task of another run may have the same id, and its worktree is none of this run's.
      worktrees: { "T1-pond": { agent: "digger-T1", task: "T1" }, "T2-walk": { agent: "walker", task: "T2" }, "T1-well": { task: "T1", run: "another" } }, run: [started(T1, "T1-pond")],
    });
    digger(one);
    const path = join(one.project, ".worktrees/T1-pond");
    await using claude = open(one);
    const result = await show(claude);
    expect(result.failed).toBe(false);
    expect(result.text).toContain("T1 · Dig the pond · build, step 4, 30 min · at work, with digger-T1");
    for (const part of ["Dig the pond. It is deep", "R1, AC-1.2", "a.ts, b.ts", "record/w/T1.md"]) expect(result.text).toContain(part);
    expect(result.text).toContain(`Its worktree is ${path}, on the branch wt/T1-pond from ${headOf(path)}. It is digger-T1's.`);
    expect(result.text).not.toContain("T2-walk");
    expect(result.text).not.toContain("T1-well");
    await claude.endCore();
    expect(await show(claude)).toEqual(result);
  }, LIMIT);

  test("one that has not started is shown with what it waits for, and the halt that keeps every task back is told", async () => {
    const one = worldOf({ run: [{ kind: "halt-given", words: "stop", direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } }] });
    await using claude = open(one);
    const { text } = await show(claude, "T2");
    expect(text).toContain("not started, waits for T1");
    expect(text).toContain("halted the run");
    // Of one that is at work it keeps nothing back.
    keep(one, started(T1));
    expect((await show(claude)).text).not.toContain("halted the run");
  }, LIMIT);

  test("its test run is one command for the test files it names, and it is said where that is typed", async () => {
    const files = "a.ts, tests/a.test.ts, tests/b.test.ts";
    const one = worldOf({ configuration: RUNS, tasks: [row("T1", { files }), row("T2")], worktrees: { "T1-pond": { agent: "digger-T1", task: "T1" }, "T1-well": { task: "T1" }, "A-T1": { task: "T1" } }, run: [started(T1, "T1-pond")] });
    await using claude = open(one);
    const { text } = await show(claude);
    expect(text).not.toContain("It serves");
    expect(text).toContain("\nsh -c 'bun test tests/a.test.ts' && sh -c 'bun test tests/b.test.ts'");
    expect(text).toContain(`at the top of ${join(one.project, ".worktrees/T1-pond")}`);
    expect((await show(claude, "T2")).text).toContain("T2 names no test file");
  }, LIMIT);
  test("the project's own runner takes the files that lie beside it, where the worktree has one that runs these alone", async () => {
    const tasks = [row("T1", { files: "tests/a.test.sh" })];
    const one = worldOf({ tasks, then: ({ project }) => { committed(project, { "tests/run.sh": "case $1 in --only) ;; esac\n" }); } });
    await using claude = open(one);
    expect((await show(claude)).text).toContain("\ntests/run.sh --only a.test.sh");
    committed(one.project, { "tests/run.sh": "every one\n" });
    expect((await show(claude)).text).toContain("\nbash tests/a.test.sh");
  }, LIMIT);
  test("where a test file of it is run by nothing the project says, there is no command, and the file is named", async () => {
    const one = worldOf({ configuration: "test-files: tests/**\n", tasks: [row("T1", { files: "tests/a.test.ts" })] });
    await using claude = open(one);
    const { text } = await show(claude);
    expect(text).toContain("all of its test files: tests/a.test.ts.");
    expect(text).toContain("`test-command:`");
  }, LIMIT);

  test("once its landing is prepared the command of the check is shown, and the worktree it is typed in", async () => {
    const one = worldOf({ configuration: "landing-command: sh check.sh\n", worktrees: { "T1-pond": { agent: "digger-T1", task: "T1" } }, run: [started(T1, "T1-pond")] });
    const { project } = one;
    const [base, path] = [headOf(project), join(project, ".worktrees/T1-pond")];
    committed(path, { "a.ts": "1\n" });
    const work = headOf(path);
    git(project, "checkout", "-q", "--detach");
    git(project, "merge", "-q", "--no-ff", "-m", "land T1", "wt/T1-pond");
    const commit = headOf(project);
    git(project, "checkout", "-q", "work");
    keep(one, ready(one, T1));
    await using claude = open(one);
    expect((await show(claude)).text).not.toContain("check.sh");
    keep(one, { kind: "landing-prepared", task: T1, commit, base, how: "queue" });
    const { text } = await show(claude);
    expect(text).toContain(`\n${commandOfALandingCheck.decide({ base, commit, releaseCheck: null, command: "sh check.sh" })}`);
    expect(text).toContain(`at the top of ${join(project, `.worktrees/landing-${base.slice(0, 16)}-${work.slice(0, 16)}`)}`);
  }, LIMIT);

  test("where git does not say what the merge of a prepared landing joins, that is told in place of the check", async () => {
    const one = worldOf({ run: [started(T1, "T1-pond")] });
    const [base, commit] = [headOf(one.project), idOf("commit", "e".repeat(40))];
    keep(one, ready(one, T1), { kind: "landing-prepared", task: T1, commit, base, how: "queue" });
    await using claude = open(one);
    expect((await show(claude)).text).toContain(says({ message: "landing-check-not-known", facts: { task: "T1", why: "its-merge-was-not-read", said: commit } }));
  }, LIMIT);

  test("a task the plan no longer has is shown from the record, and one that nobody has is refused, as one whose row is not understood", async () => {
    const one = worldOf({ tasks: [row("T1", { kind: "digging" }), row("T2")], run: [started(idOf("task", "T8"))] });
    await using claude = open(one);
    expect(await show(claude, "T8")).toMatchObject({ failed: false, text: containing("T8 · no longer in the plan · at work, with no agent") });
    expect(await show(claude, "T9")).toEqual(refused(["named-task-is-of-the-plan", { task: "T9", tasks: ["T2", "T1", "T8"] }]));
    expect(await show(claude)).toEqual(refused(["named-task-can-be-read", { task: "T1", columns: ["kind"], why: ["not-understood"], found: ["digging"] }]));
  }, LIMIT);

  test("anyone may read it, an agent among them", async () => {
    const one = worldOf({});
    const agent = digger(one);
    await using claude = open(one);
    const { reasons } = await claude.happened("PreToolUse", `${OWN_TOOL}${SHOW}`, { tool_input: { task: "T1" }, tool_use_id: "toolu_agent", ...agent });
    expect(reasons).toEqual([]);
    expect(await claude.send(SHOW, { task: "T1" }, "toolu_agent")).toMatchObject({ failed: false, text: containing("digger-T1") });
  }, LIMIT);
});

// ---- brief

/** What the principal approved is kept beside the yes to it. */
const keepPlan = (one: World): void => {
  const bytes = readFileSync(planAt(one));
  put(keptAt(one, documentCopy.place, { digest: digestOf(new Uint8Array(bytes)) }), bytes.toString());
};
const approvedWorld = (setting: Setting = {}): World => worldOf({ ...setting, then: (one) => { keepPlan(one); setting.then?.(one); } });
const REUSE = "Reuse: searched 'pond' in src · none fits: there is no water yet";
/** A section of the plan for a task, which stands after the table. */
const section = (task: string, ...lines: readonly string[]): readonly string[] => ["", `## ${task}: what to know`, "", ...lines];
const briefAt = (one: World, name: string): string => join(one.project, ".bionic/state/runs", RUN, name, "document.md");
const briefOf = (one: World, name: string): string => readFileSync(briefAt(one, name), "utf8");
const madeAs = (task: string, name: string, other: Partial<FactsByMessage["task-brief-made"]> = {}): string =>
  says({ message: "task-brief-made", facts: { task, name, path: `.bionic/state/runs/${RUN}/${name}/document.md`, lacks: [], hasSection: true, ...other } });

describe("BRIEF", () => {
  const BRIEF = "task_brief";
  const brief = (claude: Caller, given: Arguments = { task: "T1" }) => answerOf(claude, BRIEF, given);
  const rendered = (one: World): readonly Entry[] => entriesOf(one, "document-rendered");
  const T1_ROW = row("T1", { does: "Dig the pond. It is deep", serves: "R1, AC-1.2", files: "a.ts, record/w/T1.md" });

  test("it says what the plan says of the task, is kept under its agent's name with its digest, and made again it is the same", async () => {
    const one = approvedWorld({ tasks: [T1_ROW, row("T2"), ...section("T1", "Dig where it is wet.", "", REUSE)] });
    const [records, head] = [join(one.project, ".bionic/docs/record"), headOf(one.project)];
    await using claude = open(one);
    const result = await brief(claude, { task: "T1", agent: "digger-T1" });
    expect(result).toEqual(did(madeAs("T1", "digger-T1")));
    const text = briefOf(one, "digger-T1");
    expect(text.slice(text.indexOf("Expected duration"))).toBe([
      "Expected duration: 30 minutes", `Expected artifact: ${records}/w/T1.md`, `Progress artifact: ${records}/T1.progress.md`, "Cadence: 15 min", `Files: a.ts, ${records}/w/T1.md`, "Row: T1",
      "Lands-by: call the tool landing submit once the work is committed in your worktree and its tests pass", "", "## The task", "", "Dig the pond. It is deep", "",
      "Task T1: build, step 4, serves R1, AC-1.2, waits for nothing the plan names.", `Project: ${one.project}. What is under \`.bionic/\` is there alone, and no worktree has it.`, `Plan: ${planAt(one)}`, `Working head: ${head} (work)`,
      "Your work is read against the checks you are given at your start. Hold it to each of them before you say that it is ready.", "", "## What the plan says of it", "", "Dig where it is wet.", "", REUSE, "",
    ].join("\n"));
    const entry = { kind: "document-rendered", document: idOf("document", "digger-T1"), digest: digestOf(new Uint8Array(readFileSync(briefAt(one, "digger-T1")))) };
    expect<readonly unknown[]>(rendered(one)).toEqual([entry]);
    await claude.endCore();
    expect(await brief(claude, { task: "T1", agent: "digger-T1" })).toEqual(result);
    expect(briefOf(one, "digger-T1")).toBe(text);
    expect<readonly unknown[]>(rendered(one)).toEqual([entry, entry]);
  }, LIMIT);

  test("the reader of briefs reads in it what the plan says", async () => {
    const one = approvedWorld({ tasks: [T1_ROW, row("T2"), ...section("T1", REUSE)] });
    await using claude = open(one);
    await brief(claude);
    const records = join(one.project, ".bionic/docs/record");
    expect(readBrief(briefOf(one, "T1"))).toMatchObject({
      task: T1, minutes: 30, minutesBetweenReports: 15, artifact: { path: `${records}/w/T1.md` }, progress: `${records}/T1.progress.md`, files: ["a.ts", `${records}/w/T1.md`], reuse: REUSE.slice("Reuse: ".length),
      notUnderstood: { task: null, minutes: null, files: null },
    });
  }, LIMIT);

  test("where no name is given the agent has the task's, and one that is started again has the next", async () => {
    const one = approvedWorld({ tasks: [T1_ROW, row("T2"), ...section("T1", REUSE)] });
    await using claude = open(one);
    expect(await brief(claude)).toEqual(did(madeAs("T1", "T1")));
    digger(one, "T1", "T1");
    expect(await brief(claude)).toEqual(did(madeAs("T1", "T1-r2")));
  }, LIMIT);

  test("the files an agent of the task was given since are in each later brief of it, and those of another task's agent are not", async () => {
    const one = approvedWorld({ tasks: [T1_ROW, row("T2")] });
    for (const task of ["T1", "T2"]) {
      digger(one, task);
      keepLines(one, [lineOf(at(3), { kind: "agent-files-added", agentCall: idOf("tool-call", `toolu_digger-${task}`), files: [`added-${task}.ts`, "a.ts"], reason: "it is needed" })]);
    }
    await using claude = open(one);
    await brief(claude, { task: "T1", agent: "digger-T1-r2" });
    expect(readBrief(briefOf(one, "digger-T1-r2")).files).toEqual(["a.ts", join(one.project, ".bionic/docs/record/w/T1.md"), "added-T1.ts"]);
  }, LIMIT);

  test("the files a shell test of the task says it reads are the task's too, each with the test that reads it", async () => {
    const tasks = [row("T1", { files: "a.ts, tests/a.test.sh, tests/b.test.sh" }), row("T2")];
    const one = approvedWorld({ tasks, then: ({ project }) => { committed(project, { "tests/a.test.sh": "#!/bin/sh\n# pins: a.ts lib/one.sh\n\n# pins: lib/two.sh\necho\n# pins: none.sh\n", "tests/b.test.sh": "# pins: lib/two.sh\n" }); } });
    await using claude = open(one);
    await brief(claude);
    const text = briefOf(one, "T1");
    expect(text).toContain("\nFiles: a.ts, tests/a.test.sh, tests/b.test.sh\nlib/one.sh  # (pinned by a.test.sh)\nlib/two.sh  # (pinned by a.test.sh, b.test.sh)\nRow: T1\n");
    expect(readBrief(text).files).toEqual(["a.ts", "tests/a.test.sh", "tests/b.test.sh", "lib/one.sh", "lib/two.sh"]);
  }, LIMIT);

  test("what the plan does not say is no line of the brief, and the answer says what is missing", async () => {
    const one = approvedWorld({ tasks: [row("T1", { size: "-" }), row("T2")] });
    await using claude = open(one);
    expect(await brief(claude)).toEqual(did(madeAs("T1", "T1", { lacks: ["minutes", "artifact"], hasSection: false })));
    const text = briefOf(one, "T1");
    expect(text).not.toMatch(/Expected|Progress|Cadence/);
    expect(text).toContain("a section that is written now is refused");
    expect(text).toContain("agent rule");
  }, LIMIT);

  test("a task that came back says why, and before the plan is approved its section may still be written", async () => {
    const one = worldOf({ unapproved: true, step: 3, tasks: [T1_ROW, row("T2")], then: (world) => keep(world, started(T1, "w1"), ready(world, T1), { kind: "landing-returned", task: T1, reason: "its test fails", direction: null }) });
    await using claude = open(one);
    expect(await brief(claude)).toEqual(did(madeAs("T1", "T1", { hasSection: false })));
    expect(briefOf(one, "T1")).toContain("\nIt came back from its landing: its test fails\n");
    expect(briefOf(one, "T1")).toContain("Write it into the plan under a heading that begins with T1");
  }, LIMIT);

  test("a task that was registered after the approval is briefed from what the plan said of it then", async () => {
    const one = approvedWorld({ tasks: [T1_ROW, ...section("T1", REUSE)] });
    const register = (): void => { keepPlan(one); keepInRun(one, at(3), [{ kind: "plan-changed", digest: digestOf(new Uint8Array(readFileSync(planAt(one)))), reason: "one more" }]); };
    const plan = readFileSync(planAt(one), "utf8");
    put(planAt(one), plan.replace(T1_ROW, `${T1_ROW}\n${row("T3")}`) + `${section("T3", "As registered.").join("\n")}\n`);
    register();
    await using claude = open(one);
    expect((await brief(claude, { task: "T3" })).failed).toBe(false);
    put(planAt(one), readFileSync(planAt(one), "utf8").replace("As registered.", "Otherwise."));
    expect(await brief(claude, { task: "T3" })).toEqual(refused(["no-brief-from-changed-section", { task: "T3" }]));
    // A later text of the plan does not stand for the one the task was approved with.
    register();
    expect(await brief(claude, { task: "T3" })).toEqual(refused(["no-brief-from-changed-section", { task: "T3" }]));
  }, LIMIT);

  const change = (from: string, to: string) => (one: World): void => put(planAt(one), readFileSync(planAt(one), "utf8").replace(from, to));
  const WITH_SECTION = [T1_ROW, row("T2"), ...section("T1", "Dig.", REUSE)];
  const REFUSED: Readonly<Record<string, Setting & { readonly given?: Arguments; readonly says: RuleSaid }>> = {
    "no task of the plan": { given: { task: "T9" }, says: ["no-brief-for-unknown-task", { task: "T9", tasks: ["T1", "T2"] }] },
    "a task whose row is not understood": { tasks: [row("T1", { kind: "digging" }), row("T2")], says: ["named-task-can-be-read", { task: "T1", columns: ["kind"], why: ["not-understood"], found: ["digging"] }] },
    "an agent's name of another task": { given: { task: "T1", agent: "walker-T2" }, says: ["no-brief-under-name-not-of-its-task", { name: "walker-T2", task: "T1", ofName: ["T2"] }] },
    "a document that bionic did not make there": { then: (one) => put(briefAt(one, "T1"), "by hand\n"), says: ["no-brief-over-another-document", { path: `.bionic/state/runs/${RUN}/T1/document.md` }] },
    "a section that is not as it was approved": { then: change("Dig.", "Fill."), says: ["no-brief-from-changed-section", { task: "T1" }] },
    "a section that types a label of bionic's": { tasks: [T1_ROW, row("T2"), ...section("T1", "Files: b.ts")], says: ["no-label-in-task-section", { task: "T1", labels: ["Files"] }] },
    "a section that names no tool of bionic's": { tasks: [T1_ROW, row("T2"), ...section("T1", `Call ${OWN_TOOL}task_fly, and then ${OWN_TOOL}task_show.`)], says: ["no-brief-naming-unknown-tool", { task: "T1", tools: ["task_fly"] }] },
  };
  for (const [what, { given = { task: "T1" }, says: why, ...setting }] of Object.entries(REFUSED)) {
    test(`no brief is made for ${what}, and the same call after the core was ended says the same`, async () => {
      const one = approvedWorld({ tasks: WITH_SECTION, ...setting });
      const before = existsSync(briefAt(one, "T1")) ? briefOf(one, "T1") : null;
      await using claude = open(one);
      expect(await brief(claude, given)).toEqual(refused(why));
      await claude.endCore();
      expect(await brief(claude, given)).toEqual(refused(why));
      expect(rendered(one)).toEqual([]);
      expect(existsSync(briefAt(one, "T1")) ? briefOf(one, "T1") : null).toBe(before);
    }, LIMIT);
  }
  test("where no copy of the approved plan is kept no brief is made, and a name that is no name of an agent is said to be none", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(await brief(claude)).toEqual(refused(["approved-text-is-kept", { run: RUN, approved: "plan", missing: [digestOf(new Uint8Array(readFileSync(planAt(one))))] }]));
    keepPlan(one);
    expect(await brief(claude, { task: "T1", agent: "a.b-T1" })).toEqual({ failed: true, text: says({ message: "task-brief-has-no-name", facts: { task: "T1", name: "a.b-T1" } }) });
    expect(rendered(one)).toEqual([]);
  }, LIMIT);

  test("where git does not say at which commit the working branch stands, no brief is made and no task started, and why git said nothing is told", async () => {
    const one = approvedWorld({ tasks: WITH_SECTION });
    git(one.project, "config", "core.editor", "an-editor");
    await using claude = open(one);
    for (const answer of [await brief(claude), await answerOf(claude, "task_start", { task: "T1" })]) expect(answer).toMatchObject({ failed: true, text: matching(/^bionic: nothing was done for T1, .* core\.editor in /) });
    expect([rendered(one), entriesOf(one, "task-started")]).toEqual([[], []]);
    git(one.project, "config", "--unset", "core.editor");
    expect((await brief(claude)).failed).toBe(false);
  }, LIMIT);

  test("an agent of the run may make one", async () => {
    const one = approvedWorld({ tasks: WITH_SECTION });
    const agent = digger(one);
    await using claude = open(one);
    const { reasons } = await claude.happened("PreToolUse", `${OWN_TOOL}${BRIEF}`, { tool_input: { task: "T2" }, tool_use_id: "toolu_agent", ...agent });
    expect(reasons).toEqual([]);
    expect(await claude.send(BRIEF, { task: "T2" }, "toolu_agent")).toMatchObject({ failed: false });
    expect(rendered(one)).toHaveLength(1);
  }, LIMIT);
  notForOthers(BRIEF, { task: "T1" }, ["another-session"]);

  // ---- a review and its fixes

  /** A page of a review with one cause, in the folder of the records, and its entry. */
  const reviewed = (one: World, name: string, { question = "evidence", result = "fail", commit = headOf(one.project) }: { readonly question?: "evidence" | "structure"; readonly result?: "pass" | "fail"; readonly commit?: string } = {}): Extract<Entry, { kind: "review-recorded" }> => {
    const path = join(one.project, ".bionic/docs/record", name);
    put(path, [
      `reviewed: ${headOf(one.project).slice(0, 9)}..${commit}`, `question: ${question}`, `result: ${result}`, "scope: piece",
      ...(result === "pass" ? ["causes: 0"] : ["causes: 1", "cause: 1 S2 on the sum", "met-by: 1 whoever pays", "by-mistake: 1 no", "sentence: 1 A bill is a cent too high.", "shown: 1 bun test a", "refutes: 1 AC-1.1", "finding: 1 a.ts:1 the sum"]), "",
    ].join("\n"));
    return { kind: "review-recorded", question, commit: idOf("commit", commit), reviewer: null, file: path, digest: digestOf(new Uint8Array(readFileSync(path))), result };
  };
  const REVIEW = row("T2", { step: "6", kind: "review", does: "Read it · questions: evidence,structure", files: "record/w/critic-evidence.md, record/w/critic-structure.md" });

  test("a review is told its questions and, for each, the range it reads: the whole at first, and later what came after the last reading", async () => {
    const one = approvedWorld({ tasks: [T1_ROW, REVIEW] });
    const base = headOf(one.project);
    await using claude = open(one);
    expect((await brief(claude, { task: "T2" })).text).toContain("is made");
    expect(readBrief(briefOf(one, "T2"))).toMatchObject({ questions: ["evidence", "structure"], artifact: { path: join(one.project, ".bionic/docs/record/w/critic-evidence.md") } });
    expect(briefOf(one, "T2")).toContain(`\nReviewed range (evidence): ${base}..${base} (scope: whole)\nReviewed range (structure): ${base}..${base} (scope: whole)\n`);
    const read = committed(one.project, { "a.ts": "1\n" });
    keep(one, reviewed(one, "w/critic-evidence-2.md", { result: "pass", commit: read }));
    const head = committed(one.project, { "a.ts": "2\n" });
    expect(await brief(claude, { task: "T2" })).toMatchObject({ failed: false });
    const text = briefOf(one, "T2");
    expect(text).toContain(`\nReviewed range (evidence): ${read}..${head} (scope: piece)\nReviewed range (structure): ${base}..${head} (scope: whole)\n`);
    expect(text).not.toContain("that failed");
    // A question that is read on a second page goes on there.
    expect(readBrief(text).files).toEqual(["critic-evidence-2.md", "critic-structure.md"].map((name) => join(one.project, ".bionic/docs/record/w", name)));
  }, LIMIT);

  test("the task of a fix is told each finding it mends and what a fix owes, and the next review every finding with its fix and why the last one missed", async () => {
    const one = approvedWorld({ tasks: [T1_ROW, REVIEW, row("T3")] });
    const read = committed(one.project, { "a.ts": "1\n" });
    const entry = reviewed(one, "w/critic-evidence.md", { commit: read });
    keep(one, entry, { kind: "cause-resolved", review: entry.digest, cause: 1, resolution: "fix", reason: "it is wrong", task: T1, direction: null });
    const finding = `Finding ${entry.file}#1: S2 on, in a.ts: A bill is a cent too high.`;
    await using claude = open(one);
    await brief(claude);
    expect(briefOf(one, "T1")).toContain(`\n${finding}\nA fix answers its finding's class:`);
    const fix = committed(one.project, { "a.ts": "2\n" });
    keepInRun(one, at(3), [
      { kind: "diagnosis-recorded", question: "evidence", missed: "one caller was not seen", cause: "two sums", belongs: "the sum", adds: 5, kept: null, decided: "one sum" },
      started(T1), { kind: "landed", task: T1, commit: idOf("commit", fix), how: "queue" },
    ]);
    expect(await brief(claude, { task: "T2" })).toMatchObject({ failed: false });
    const text = briefOf(one, "T2");
    expect(text).toContain(`\nReviewed range (evidence): ${read}..${fix} (scope: piece)\n`);
    expect(text).toContain(`\nThe reading of evidence that failed is ${entry.file}, at ${read}.`);
    expect(text).toContain(`\n${finding}\nFix T1 of ${entry.file}#1 landed at ${fix}\nWhy the fixes of evidence did not hold: the cause is two sums; its mend belongs in the sum; the last attempt missed it because one caller was not seen; what the fixes change is one sum.`);
    // A task that was put to the same finding later mends it as much.
    keep(one, { kind: "cause-linked", review: entry.digest, cause: 1, task: idOf("task", "T3") });
    await brief(claude, { task: "T3" });
    expect(briefOf(one, "T3")).toContain(`\n${finding}\nA fix answers its finding's class:`);
    // A page that was changed since says nothing of its finding any more, and the finding is named all the same.
    put(entry.file, "changed\n");
    await brief(claude);
    expect(briefOf(one, "T1")).toContain(`\nFinding ${entry.file}#1: its page can no longer be read\n`);
  }, LIMIT);

  test("a review of the structure is asked about what the orchestrator decided alone since the approval, and no other review is", async () => {
    const one = approvedWorld({
      tasks: [T1_ROW, REVIEW, row("T3", { step: "6", kind: "review", does: "Read it · questions: adversarial" })],
      then: (world) => keep(world, { kind: "instruction-given", instruction: idOf("instruction", "i1"), words: "one sum", task: T1, agent: null, own: null, direction: null }, { kind: "instruction-given", instruction: idOf("instruction", "i2"), words: "by hand", task: null, agent: null, own: null, direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } }),
    });
    await using claude = open(one);
    expect(await brief(claude, { task: "T2" })).toMatchObject({ failed: false });
    expect(briefOf(one, "T2")).toContain("\ncall i1: one sum\n");
    expect(briefOf(one, "T2")).not.toContain("by hand");
    await brief(claude, { task: "T3" });
    expect(briefOf(one, "T3")).not.toContain("call i1");
    expect(readBrief(briefOf(one, "T3")).artifact).toEqual({ path: join(one.project, ".bionic/docs/record/T3.md") });
  }, LIMIT);
});

// ---- start

describe("START", () => {
  const START = "task_start";
  const start = (claude: Caller, given: Arguments = { task: "T1" }) => answerOf(claude, START, given);
  const begun = (one: World): readonly Entry[] => entriesOf(one, "task-started");
  const ARTIFACT = "record/w/T1.md";
  const T1_ROW = row("T1", { does: "Dig the pond. It is deep · complexity: standard", files: `a.ts, ${ARTIFACT}` });
  const WITH_SECTION = [T1_ROW, row("T2"), ...section("T1", "Dig.", REUSE)];
  const readyWorld = (setting: Setting = {}): World => approvedWorld({ tasks: WITH_SECTION, ...setting });
  /** The call an answer tells to make, as the tool takes it. */
  const callIn = (text: string): Readonly<Record<string, unknown>> => {
    const lines = text.split("\n");
    const said = (name: string): string | undefined => lines.find((line) => line.startsWith(`${name}: `))?.slice(name.length + 2);
    const prompt = lines.indexOf("prompt, these three lines as they stand:") + 1;
    return { name: said("name"), subagent_type: said("type of the agent"), description: said("description"), prompt: lines.slice(prompt, prompt + 3).join("\n"), run_in_background: text.includes("start its agent, in the background,") };
  };
  const briefPath = (name: string): string => `.bionic/state/runs/${RUN}/${name}/document.md`;
  const branches = (one: World): readonly string[] => git(one.project, "for-each-ref", "--format=%(refname:short)", "refs/heads/wt").split("\n").filter((name) => name !== "");

  test("a task gets its brief, its worktree and the call that starts its agent, is recorded as started, and asked again the answer is the same", async () => {
    const one = readyWorld({ head: ["epic: epic-24-typed-program"] });
    const [head, path] = [headOf(one.project), join(one.project, ".worktrees/24-1-T1")];
    await using claude = open(one);
    const result = await start(claude);
    expect(result).toEqual(did(says({
      message: "task-started", facts: { task: "T1", step: 4, title: "Dig the pond", name: "T1", agentType: "bionic:implementor", brief: briefPath("T1"), project: one.project, worktree: path, branch: "wt/24-1-T1", base: head },
    })));
    expect(callIn(result.text)).toEqual({
      name: "T1", subagent_type: "bionic:implementor", description: "T1: Dig the pond", run_in_background: true,
      prompt: [
        `brief: ${briefPath("T1")}`, "Read the brief first, whole: it is your contract.",
        `Project root ${one.project}. Your worktree is ${path}, on the branch wt/24-1-T1, made from ${head}. Write code only there, and open every command with \`cd ${path} || exit 1\`.`,
      ].join("\n"),
    });
    expect(result.text).toContain("your task list, unless it is there: 4/T1: Dig the pond\n");
    expect(briefOf(one, "T1")).toContain("Dig the pond. It is deep");
    expect([git(path, "branch", "--show-current").trim(), headOf(path)]).toEqual(["wt/24-1-T1", head]);
    expect(begun(one)).toEqual([started(T1, "24-1-T1")]);
    await claude.endCore();
    expect(await start(claude)).toEqual(result);
    expect(branches(one)).toEqual(["wt/24-1-T1"]);
    expect(begun(one)).toEqual([started(T1, "24-1-T1"), started(T1, "24-1-T1")]);
  }, LIMIT);

  test("the event before the agent's start takes the call as it is told, and a second agent for the task is then refused", async () => {
    const one = readyWorld();
    await using claude = open(one);
    const { text } = await start(claude);
    expect((await claude.happened("PreToolUse", "Agent", { tool_input: callIn(text), tool_use_id: "toolu_agent" })).reasons).toEqual([]);
    expect(kept(one, "agent-started")).toMatchObject([{ name: "T1", task: T1, worktree: "1-T1", brief: "T1" }]);
    const again = await start(claude);
    expect(again.failed).toBe(true);
    expect(again.text).toStartWith(says({ message: "task-not-started", facts: { task: "T1", brief: briefPath("T1-r2") } }));
    expect(begun(one)).toHaveLength(1);
  }, LIMIT);

  test("a task whose agent is gone goes on in the worktree it was started in, whichever others it has, under the next name, and waits for nothing again", async () => {
    const one = readyWorld({ worktrees: { "T1-pond": { agent: "T1", task: "T1" }, "T1-well": { task: "T1" }, "A-T1": { task: "T1" } }, run: [started(T1, "T1-pond")], tasks: [row("T1", { deps: "T2", files: "a.ts", artifact: ARTIFACT, does: "Dig · complexity: complex" }), row("T2"), ...section("T1", REUSE)] });
    digger(one, "T1", "T1");
    keepLines(one, [lineOf(at(3), { kind: "agent-entry-closed", agentCall: idOf("tool-call", "toolu_T1"), how: "ended" })]);
    await using claude = open(one);
    const { failed, text } = await start(claude);
    expect({ failed, text }).toMatchObject({ failed: false });
    expect(callIn(text)).toMatchObject({ name: "T1-r2", subagent_type: "bionic:senior-implementor", prompt: containing(`Your worktree is ${join(one.project, ".worktrees/T1-pond")}, on the branch wt/T1-pond`) });
    expect(branches(one)).toEqual(["wt/A-T1", "wt/T1-pond", "wt/T1-well"]);
  }, LIMIT);

  test("a task that writes no file of the project has no worktree, and the name and the role a call gives are its agent's", async () => {
    const one = readyWorld({ tasks: [row("T1", { kind: "verify", files: "record/w/T1.md" })] });
    await using claude = open(one);
    const { failed, text } = await start(claude, { task: "T1", agent: "walker-T1", role: "test-runner" });
    expect({ failed, text }).toMatchObject({ failed: false });
    expect(callIn(text)).toMatchObject({ name: "walker-T1", subagent_type: "bionic:test-runner", prompt: containing("has no worktree: work from the project root.") });
    expect(begun(one)).toEqual([started(T1)]);
    expect(branches(one)).toEqual([]);
  }, LIMIT);

  test("the worktree of a correction begins at the merge of the release, and before the merge was seen none is started", async () => {
    const one = readyWorld({ step: 8, tasks: [row("T1", { step: "8", kind: "correction", does: "Mend it · complexity: standard", files: "a.ts", artifact: ARTIFACT }), ...section("T1", REUSE)] });
    const { project } = one;
    git(project, "branch", "trunk", "work~0");
    committed(project, { "a.ts": "1\n" });
    await using claude = open(one);
    expect(await start(claude)).toEqual(refused(["no-correction-before-the-merge", { task: "T1", merge: "not-seen" }]));
    git(project, "checkout", "-q", "trunk");
    git(project, "merge", "-q", "--no-ff", "-m", "release", "work");
    const merge = headOf(project);
    git(project, "checkout", "-q", "work");
    const { failed, text } = await start(claude);
    expect({ failed, text }).toMatchObject({ failed: false, text: containing(`made from ${merge}.`) });
    expect(headOf(join(project, ".worktrees/1-T1"))).toBe(merge);
  }, LIMIT);

  const REVIEW = row("T1", { step: "6", kind: "review", does: "Read it · questions: evidence", files: "record/w/critic-evidence.md" });
  test("nobody is started to read for a question whose last review is written and not recorded, and once it is recorded somebody is", async () => {
    const one = readyWorld({ step: 6, tasks: [REVIEW, row("T2")], run: [started(T1)] });
    const page = join(one.project, ".bionic/docs/record/w/critic-evidence.md");
    const read = headOf(one.project);
    // A page with no result is one its reader still writes.
    put(page, `reviewed: ${read.slice(0, 9)}..${read}\nquestion: evidence\n`);
    await using claude = open(one);
    expect((await start(claude)).failed).toBe(false);
    put(page, `reviewed: ${read.slice(0, 9)}..${read}\nquestion: evidence\nresult: pass\nscope: piece\ncauses: 0\n`);
    expect(await start(claude)).toEqual(refused(["no-second-reader-of-an-unrecorded-review", { task: "T1", questions: ["evidence"], files: [page] }]));
    keep(one, { kind: "review-recorded", question: "evidence", commit: read, reviewer: null, file: page, digest: digestOf(new Uint8Array(readFileSync(page))), result: "pass" });
    expect((await start(claude)).text).not.toContain("not recorded");
  }, LIMIT);

  const HALT = { words: "stop", at: at(1) } as const;
  const REFUSED: Readonly<Record<string, Setting & { readonly given?: Arguments; readonly brief?: string; readonly says: readonly RuleSaid[] | ((one: World) => readonly RuleSaid[]) }>> = {
    "no task of the plan": { given: { task: "T9" }, says: [["named-task-is-of-the-plan", { task: "T9", tasks: ["T1", "T2"] }]] },
    "a task whose row is not understood": { tasks: [row("T1", { kind: "digging" }), row("T2")], says: [["named-task-can-be-read", { task: "T1", columns: ["kind"], why: ["not-understood"], found: ["digging"] }]] },
    "a task that has landed": { then: (one) => keep(one, started(T1), landed(one, T1)), says: [["no-start-of-landed-task", { task: "T1" }]] },
    "a task that came into the plan after its approval": { then: (one) => put(planAt(one), readFileSync(planAt(one), "utf8").replace(row("T2"), `${row("T2")}\n${row("T3", { does: "Fill it · complexity: standard" })}`)), given: { task: "T3" }, says: [["no-start-outside-the-approved-plan", { task: "T3", isApproved: true }]] },
    "a task that tells no role": { tasks: [row("T1"), row("T2")], says: [["task-tells-its-role", { task: "T1", kind: "build", roles: ["implementor", "senior-implementor"] }]] },
    "a task that waits, while the run is halted": {
      tasks: [row("T1", { deps: "T2", does: "Dig · complexity: standard" }), row("T2")], run: [{ kind: "halt-given", words: HALT.words, direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } }],
      says: [["no-start-before-its-waits-are-met", { task: "T1", tasks: ["T2"], outside: [], decisions: [], files: [], also: [] }], ["no-start-under-a-halt", HALT]],
    },
    "a task that a decision holds which nobody ruled on": {
      run: [{ kind: "decision-put", decision: idOf("decision", "D1"), question: "Is it deep", options: [], recommended: "no", whole: { form: "yes-or-no", holds: ["T1"], undoing: "easy", undoingWhy: "it can be filled", principle: null, facts: ["none"], why: "Children play there", changed: null, yes: "It is", no: "It is not", recommends: "no", grants: [] } }],
      says: [["no-start-before-its-waits-are-met", { task: "T1", tasks: [], outside: [], decisions: ["D1"], files: [], also: [] }]],
    },
    "a task while a full test run is due": {
      head: ["regression: 1"], then: ({ project }) => { committed(project, { "c.ts": "1\n" }); },
      says: ({ project }) => [["no-start-while-a-full-test-run-is-due", { run: "full", commit: headOf(project), landed: 1 }]],
    },
    "a task whose section says nothing of what there is": { tasks: [T1_ROW, row("T2"), ...section("T1", "Dig.")], brief: "T1", says: [["no-start-without-search-for-reuse", { task: "T1", stated: "" }]] },
    "a task under the name of another's agent": { given: { task: "T1", agent: "walker-T2" }, says: [["no-brief-under-name-not-of-its-task", { name: "walker-T2", task: "T1", ofName: ["T2"] }]] },
  };
  for (const [what, { given = { task: "T1" }, says: why, brief, ...setting }] of Object.entries(REFUSED)) {
    test(`${what} is not started, and the same call after the core was ended says the same`, async () => {
      const one = readyWorld(setting);
      const before = begun(one);
      await using claude = open(one);
      const result = await start(claude, given);
      const text = [...(brief === undefined ? [] : [says({ message: "task-not-started", facts: { task: "T1", brief: briefPath(brief) } })]), ...(typeof why === "function" ? why(one) : why).map(ruleSays)].join("\n\n");
      expect(result).toEqual({ failed: true, text });
      await claude.endCore();
      expect(await start(claude, given)).toEqual(result);
      expect(begun(one)).toEqual(before);
      expect(branches(one)).toEqual([]);
      expect(entriesOf(one, "document-rendered")).toHaveLength(brief === undefined ? 0 : 2);
    }, LIMIT);
  }

  test("a task whose working branch has no commit is not started, and one whose worktree cannot be made keeps its brief and is not recorded", async () => {
    const one = readyWorld();
    git(one.project, "checkout", "-q", "--detach");
    git(one.project, "branch", "-q", "-D", "work");
    await using claude = open(one);
    expect(await start(claude)).toEqual({ failed: true, text: says({ message: "task-has-no-base", facts: { task: "T1", branch: "work" } }) });
    git(one.project, "checkout", "-q", "-b", "work");
    const head = headOf(one.project);
    git(one.project, "branch", "wt/1-T1");
    const { failed, text } = await start(claude);
    expect({ failed, text }).toMatchObject({ failed: true, text: containing(ruleSays(["no-worktree-on-existing-branch", { branch: "wt/1-T1", head, subject: git(one.project, "log", "-1", "--format=%s").trim() }])) });
    expect(text).toStartWith(says({ message: "task-not-started", facts: { task: "T1", brief: briefPath("T1") } }));
    expect(begun(one)).toEqual([]);
  }, LIMIT);

  test("a task starts before what it waits for with the principal's yes to that call, which counts once", async () => {
    const one = readyWorld({ tasks: [row("T1", { deps: "T2", does: "Dig · complexity: standard", files: "a.ts", artifact: ARTIFACT }), row("T2"), ...section("T1", REUSE)] });
    await using claude = open(one);
    expect(await letThrough(claude, START, { task: "T1" })).toBe("no-start-before-its-waits-are-met");
    expect((await start(claude, { task: "T1", agent: "T1-other" })).failed).toBe(true);
    expect(await start(claude)).toMatchObject({ failed: false });
    expect(begun(one)).toHaveLength(1);
  }, LIMIT);

  notForOthers(START, { task: "T1" }, ["agent", "another-session"]);
});
