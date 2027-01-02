// The tools on tasks from end to end: what each does where it may, with what the run's record and the disk hold of it after, each rule on a
// call it refuses, and who may not call. Each call is put to the plugin as it ships, through the stub.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import type { FactsByRule, Refusal } from "../../payload/ts/domain/declared.ts";
import { commandOfALandingCheck } from "../../payload/ts/domain/landing/check.ts";
import { type DeclaredMessage, wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, type World } from "../start/planted.ts";
import type { Called, Caller } from "../stub/claude-code.ts";
import { type Entry, headOf, open, type Setting, worldOf } from "../support/guarded-command.ts";
import { git } from "../support/host.ts";
import { SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, keepInRun, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import { keepAgent, turnedAway } from "../support/two-runs.ts";

const LIMIT = 60_000;
type Given = Readonly<Record<string, unknown>>;
/** A call with the principal's yes, which a tool that asks for none never sees. */
const call = (claude: Caller, tool: string, given: Given = {}): Promise<Called> => claude.call(`${OWN_TOOL}${tool}`, given, { answers: "person-yes" });
const answerOf = async (claude: Caller, tool: string, given: Given = {}): Promise<Called["result"]> => (await call(claude, tool, given)).result;

type Of<Name extends Refusal["rule"] & keyof FactsByRule> = readonly [Name, FactsByRule[Name]];
type Said = { readonly [Name in Refusal["rule"] & keyof FactsByRule]: Of<Name> }[Refusal["rule"] & keyof FactsByRule];
const ruleSays = ([rule, facts]: Said): string => wordingOfRule({ rule, facts } as never);
const says = (message: DeclaredMessage): string => wordingOfMessage(message as never);
const refused = (...said: readonly Said[]) => ({ failed: true, text: said.map(ruleSays).join("\n\n") });
const did = (...said: readonly string[]) => ({ failed: false, text: said.join("\n\n") });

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
function notForOthers(tool: "task_drop" | "task_brief" | "task_start", given: Given, by: readonly ("agent" | "another-session")[]): void {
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
    expect(text).toContain("`worktree remove`");
    expect(text).not.toContain("T2-walk");
  }, LIMIT);

  const REFUSED: Readonly<Record<string, Setting & { readonly task?: string; readonly says: Said }>> = {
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
    expect(linesIn(text)).toMatchObject({ T2: expect.stringContaining("may start"), T8: "T8 · no longer in the plan · at work, with no agent" });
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
    expect(linesIn(text)).toMatchObject({ T1: expect.stringContaining("landed at"), T2: expect.stringMatching(/not started$/) });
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
      worktrees: { "T1-pond": { agent: "digger-T1", task: "T1" }, "T2-walk": { agent: "walker", task: "T2" } }, run: [started(T1, "T1-pond")],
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
    const one = worldOf({ configuration: RUNS, tasks: [row("T1", { files }), row("T2")], worktrees: { "T1-pond": { agent: "digger-T1", task: "T1" } } });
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

  test("a task the plan no longer has is shown from the record, and one that nobody has is refused, as one whose row is not understood", async () => {
    const one = worldOf({ tasks: [row("T1", { kind: "digging" }), row("T2")], run: [started(idOf("task", "T8"))] });
    await using claude = open(one);
    expect(await show(claude, "T8")).toMatchObject({ failed: false, text: expect.stringContaining("T8 · no longer in the plan · at work, with no agent") });
    expect(await show(claude, "T9")).toEqual(refused(["named-task-is-of-the-plan", { task: "T9", tasks: ["T2", "T1", "T8"] }]));
    expect(await show(claude)).toEqual(refused(["named-task-can-be-read", { task: "T1", columns: ["kind"], why: ["not-understood"], found: ["digging"] }]));
  }, LIMIT);

  test("anyone may read it, an agent among them", async () => {
    const one = worldOf({});
    const agent = digger(one);
    await using claude = open(one);
    const { reasons } = await claude.happened("PreToolUse", `${OWN_TOOL}${SHOW}`, { tool_input: { task: "T1" }, tool_use_id: "toolu_agent", ...agent });
    expect(reasons).toEqual([]);
    expect(await claude.send(SHOW, { task: "T1" }, "toolu_agent")).toMatchObject({ failed: false, text: expect.stringContaining("digger-T1") });
  }, LIMIT);
});
