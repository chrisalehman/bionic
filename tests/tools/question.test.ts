// The tools on the open questions of a run, each from end to end: a call that does its job with the entries it wrote read back, a call
// each of its rules refuses, a call by one who may not make it, and the same call to a core that was started again. Each goes through
// the stub to the plugin as it ships.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdirSync, readFileSync, unlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { TASK_COLUMNS } from "../../payload/ts/formats/documents/tasks-table.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { CONFIGURATION } from "../../payload/ts/operations/run-read.ts";
import { formText } from "../../payload/ts/tool-calls/arguments.ts";
import { TABLE } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { keptAt } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { answer, type Answer, answerOf, call, done, entriesIn, expectOnlyTheOrchestrator, message, not, ruled, testRunsThatCannotGoOn, twice } from "../support/tool-answers.ts";
import { ALONE, before, inSession, keepAgent, OF_PAYMENTS, OF_REFUNDS, PAYMENTS, REFUNDS, twoRuns } from "../support/two-runs.ts";

type Entry = RunEntry["entry"];
type Of<Kind extends Entry["kind"]> = Extract<Entry, { readonly kind: Kind }>;
const atPrompt = (of: string) => ({ how: "permission-prompt", call: idOf("tool-call", of) }) as const;
const asked = (question: string, words: string, about: Of<"open-question-asked">["about"] = null): Of<"open-question-asked"> =>
  ({ kind: "open-question-asked", question: idOf("open-question", question), words, about });
const closed = (question: string, more: Partial<Of<"open-question-closed">> = {}): Of<"open-question-closed"> =>
  ({ kind: "open-question-closed", question: idOf("open-question", question), how: "answered", reason: null, direction: null, ...more });
const closedIn = (where: World) => entriesIn(where, PAYMENTS, "open-question-closed");

// ---- those of a run

describe("question list", () => {
  type Line = FactsByMessage["question-of-run"];
  /** How long ago each was asked turns on the clock, so the minutes are taken out of the answer before it is compared. */
  const ageless = ([words, failed]: Answer): Answer => [words.replace(/asked \d+ minutes? ago/g, "asked 0 minutes ago"), failed];
  const line = (question: string, words: string, more: Partial<Line> = {}): string =>
    message("question-of-run", { question, words, minutes: 0, waitsOn: "principal", entry: "", step: 0, change: "", tasks: [], ends: [], ...more });
  /** The run of payments with a plan that has tasks. Its first six have agents in this world, and one with an agent waits for nothing. */
  function planned(...entries: readonly Entry[]): World {
    const { where } = twoRuns(entries);
    const row = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
    const task = (name: string, step: string, kind: string, files: string, on: string): string => row([name, step, kind, "dig", on, "30m", "REQ-1", files, "none"]);
    writeFileSync(join(where.project, `${PAYMENTS}.plan.md`), [
      "---", "canonical_sdlc_version: 15", "rigor: double", "scale: epic", "integration-branch: main", "working-branch: work", "---", "", "## Tasks", "", row(TASK_COLUMNS), row(TASK_COLUMNS.map(() => "---")),
      task("T11", "4", "build", "a.ts", "approval:D1"), task("T12", "4", "build", "b.ts", "approval:D1"), task("T13", "8", "integrate", "record/T13.md", "T11,T12"), "",
    ].join("\n"));
    return where;
  }
  const D1 = idOf("decision", "D1");
  const ALL: readonly Entry[] = [
    { kind: "decision-put", decision: D1, question: "Round up?", options: ["yes", "no"], recommended: null, whole: null },
    asked("decide-D1", "Round up?\nOr down?", { is: "decision", decision: D1 }), asked("step1", "Are these the requirements?", { is: "approval", approval: "step1", changes: null }),
    asked("amend", "May T4 be added?", { is: "approval", approval: "amend", changes: "plan" }), asked("held", "D1 is open. Merge before?", { is: "held-merge" }),
    asked("carried", "One limit ships.", { is: "carried-forward" }), asked("more-time", "May T12 take longer?", { is: "limit", task: idOf("task", "T12") }), asked("from-before", "And this?"),
    asked("gone", "Is it there?"), closed("gone"), { kind: "task-started", task: idOf("task", "T12"), worktree: null }, { kind: "task-dropped", task: idOf("task", "T12"), reason: "not now", direction: null },
  ];
  const [DECISION, STEP, AMENDMENT, HELD] = [
    line("decide-D1", "Round up?\nOr down?", { tasks: ["T11"], ends: ["merge"] }), line("step1", "Are these the requirements?", { step: 2 }), line("amend", "May T4 be added?", { change: "plan" }),
    line("held", "D1 is open. Merge before?", { tasks: ["T13"] }),
  ];
  const REST = [line("carried", "One limit ships.", { waitsOn: "entry", entry: "approval-given" }), line("more-time", "May T12 take longer?", { waitsOn: "nothing", entry: "task-dropped" }), line("from-before", "And this?")];

  test("it gives each that is open with its words, what it waits for and what it holds back, and after the core was started again the same", async () => {
    const answers = (await twice(planned(...ALL), OF_PAYMENTS, "question_list")).map(ageless);
    const all = done(DECISION, STEP, AMENDMENT, HELD, ...REST);
    expect(answers).toEqual([all, all]);
  });
  test("where the project's configuration cannot be read, what each waits for is not known, and that is the answer", async () => {
    const where = planned(...ALL);
    const configuration = join(where.project, CONFIGURATION);
    mkdirSync(dirname(configuration), { recursive: true });
    writeFileSync(configuration, "");
    await using claude = inSession(where, OF_PAYMENTS);
    expect(ageless(await answer(claude, "question_list", {}))).toEqual(done(DECISION, STEP, AMENDMENT, HELD, ...REST));
    chmodSync(configuration, 0o000);
    expect(await answer(claude, "question_list", {})).toEqual(not(message("questions-not-known", { run: PAYMENTS, fault: "the configuration of the project cannot be read, so what it asks is not known" })));
    chmodSync(configuration, 0o600);
  });
  test("a task that an agent of the run is at work on waits no more, whichever session holds the agent, and an agent of another run is none of them", async () => {
    const where = planned(...ALL);
    const plan = join(where.project, `${PAYMENTS}.plan.md`);
    writeFileSync(plan, readFileSync(plan, "utf8").replaceAll("T11", "T1").replaceAll("T12", "T21"));
    keepAgent(where, OF_REFUNDS, { name: "painter", type: "bionic:implementor", run: REFUNDS, task: "T21" });
    for (const session of [OF_PAYMENTS, ALONE]) {
      await using claude = inSession(where, session);
      expect(ageless(await answer(claude, "question_list", { run: PAYMENTS, holding: true }))[0]).toContain(line("decide-D1", "Round up?\nOr down?", { tasks: ["T21"], ends: ["merge"] }));
    }
  });
  test("asked for those that hold the run back it gives no other, and where none does it says how many are open", async () => {
    await using claude = inSession(planned(...ALL), OF_PAYMENTS);
    expect(ageless(await answer(claude, "question_list", { holding: true }))).toEqual(done(DECISION, STEP, AMENDMENT, HELD));
    await using other = inSession(planned(asked("from-before", "And this?")), OF_PAYMENTS);
    expect(await answer(other, "question_list", { holding: true })).toEqual(done(message("no-questions", { run: PAYMENTS, others: 1 })));
  });
  test("it says how long ago a question was asked, by the minute", async () => {
    const LONG_AGO = -100_000_000;
    await using claude = inSession(twoRuns([[at(LONG_AGO), asked("old", "Well?")], [at(LONG_AGO + 600), asked("new", "And?")]]).where, OF_PAYMENTS);
    const [old, newer] = [...(await answer(claude, "question_list"))[0].matchAll(/asked (\d+) minutes ago/g)].map(([, minutes]) => Number(minutes));
    expect((old ?? 0) - (newer ?? 0)).toBe(10);
  });
  test("where none is open, and on a closed run, it says that there is none", async () => {
    const none = done(message("no-questions", { run: PAYMENTS, others: 0 }));
    for (const entries of [[asked("gone", "Is it there?"), closed("gone")], [asked("left", "Was it?"), [at(5), { kind: "run-closed", how: "abandoned", reason: "no need" }] as const]] as const) {
      await using claude = inSession(twoRuns(entries).where, OF_PAYMENTS);
      expect(await answer(claude, "question_list", { run: PAYMENTS })).toEqual(none);
    }
  });
  test("anyone may ask, of any run of the project, and an agent of its own, and while its plan is gone they are told so and not that nothing is held back", async () => {
    const { where, agents: [agent] } = twoRuns([asked("from-before", "And this?")]);
    await using alone = inSession(where, ALONE);
    await using other = inSession(where, OF_REFUNDS);
    for (const claude of [alone, other]) expect(ageless(await answer(claude, "question_list", { run: PAYMENTS }))).toEqual(done(line("from-before", "And this?")));
    expect(await answer(other, "question_list")).toEqual(done(message("no-questions", { run: REFUNDS, others: 0 })));
    await using own = inSession(where, OF_PAYMENTS);
    const byTheAgent = async (given: Readonly<Record<string, unknown>>): Promise<Answer> => {
      const { id: of } = await before(own, "question_list", given, agent);
      const { text, failed } = await own.send("question_list", given, of);
      return ageless([text, failed]);
    };
    expect(await byTheAgent({})).toEqual(done(line("from-before", "And this?")));
    unlinkSync(join(where.project, `${PAYMENTS}.plan.md`));
    for (const given of [{}, { holding: true }]) expect(await byTheAgent(given)).toEqual(not(ruled("run-can-be-read", { run: PAYMENTS, record: "read", plan: "absent" })));
  });
  test("where the call is in no run it says which are open, and a run whose record cannot be read is not one without questions", async () => {
    const { where } = twoRuns([asked("from-before", "And this?")]);
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "question_list")).toEqual(not(message("run-not-named", { open: [PAYMENTS, REFUNDS] })));
    writeFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), "\n{}\n");
    expect(await answer(claude, "question_list", { run: PAYMENTS })).toEqual(not(ruled("run-can-be-read", { run: PAYMENTS, record: "not-read", plan: "read" })));
  });
});

// ---- one is closed

describe("question close", () => {
  const Q1 = { question: "q1", why: "The task was dropped.\nNobody needs it." };
  const wasClosed = done(message("question-was-closed", Q1));
  const isNotOpen = (given: string, ...open: readonly string[]): Answer => not(ruled("only-an-open-question-is-closed", { given, open }));

  test("the principal is asked, and with their yes it is closed with the reason, and a core started again refuses it, for it is open no more", async () => {
    const { where } = twoRuns([asked("q1", "May T2 take longer?", { is: "limit", task: idOf("task", "T2") }), asked("q2", "And this?")]);
    await using claude = inSession(where, OF_PAYMENTS);
    const no = await call(claude, "question_close", Q1, "person-no");
    expect([no.before.decision, no.before.reasons[0]?.includes("The task was dropped."), no.ran]).toEqual(["asked", true, false]);
    expect(closedIn(where)).toEqual([]);
    const yes = await call(claude, "question_close", Q1);
    expect(answerOf(yes)).toEqual(wasClosed);
    expect(closedIn(where)).toEqual([closed("q1", { how: "cause-gone", reason: Q1.why, direction: atPrompt(yes.id) })]);
    expect((await answer(claude, "question_list"))[0]).toStartWith("q2, asked");
    await using again = inSession(where, OF_PAYMENTS);
    expect(await answer(again, "question_close", Q1)).toEqual(isNotOpen("q1", "q2"));
    expect(closedIn(where)).toHaveLength(1);
  });
  test("the same call in two cores closes one, and asked again it is open and can be closed again", async () => {
    const { where } = twoRuns([asked("q1", "a")]);
    expect(await twice(where, OF_PAYMENTS, "question_close", Q1)).toEqual([wasClosed, isNotOpen("q1")]);
    expect(closedIn(where)).toHaveLength(1);
    const reopened = twoRuns([asked("q1", "a"), closed("q1"), asked("q1", "a")]);
    await using claude = inSession(reopened.where, OF_PAYMENTS);
    expect(await answer(claude, "question_close", Q1)).toEqual(wasClosed);
  });
  test("one that nobody asked is refused, and those that are open are named", async () => {
    const { where } = twoRuns([asked("q1", "a"), asked("q2", "b"), closed("q2")]);
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "question_close", { ...Q1, question: "q2" })).toEqual(isNotOpen("q2", "q1"));
    expect(await answer(claude, "question_close", { ...Q1, question: "what of it?" })).toEqual(isNotOpen("what of it?", "q1"));
    expect(closedIn(where)).toHaveLength(1);
  });
  test("one that asks for a decision is refused, for closing it would rule nothing", async () => {
    const { where } = twoRuns([asked("q1", "Round up?", { is: "decision", decision: idOf("decision", "D1") })]);
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "question_close", Q1)).toEqual(not(ruled("decision-is-ruled-and-not-closed", { decision: "D1" })));
    expect(closedIn(where)).toEqual([]);
  });
  test("of several that close it at once one does, and each other is told that it is open no more", async () => {
    const { where } = twoRuns([asked("q1", "a")]);
    await using claude = inSession(where, OF_PAYMENTS);
    const answers = await Promise.all([1, 2, 3, 4].map(() => answer(claude, "question_close", Q1)));
    expect(answers.toSorted((a, b) => Number(a[1]) - Number(b[1]))).toEqual([wasClosed, ...[1, 2, 3].map(() => isNotOpen("q1"))]);
  });
  test("without a reason none is closed", async () => {
    const { where } = twoRuns([asked("q1", "a")]);
    await using claude = inSession(where, OF_PAYMENTS);
    const unread = not(message("tool-arguments-unread", { tool: "question_close", takes: TABLE.question_close.forms.map(formText), unread: ["why"] }));
    expect(await answer(claude, "question_close", { ...Q1, why: " \n" })).toEqual(unread);
    expect(closedIn(where)).toEqual([]);
  });
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns([asked("q1", "a")]), "question_close", Q1));
  testRunsThatCannotGoOn({ tool: "question_close", given: Q1, standing: [asked("q1", "a")], added: closedIn, isSaid: (fault) => message("question-not-recorded-closed", { question: "q1", fault }) });
});

// ---- the words

test("the answers say it in these words", () => {
  const line = { question: "q1", words: "May it?", minutes: 1, waitsOn: "principal", entry: "", step: 0, change: "", tasks: [], ends: [] } as const;
  const said = (more: Partial<FactsByMessage["question-of-run"]>): string => message("question-of-run", { ...line, ...more }).split("\n")[1] ?? "";
  expect(message("question-of-run", line)).toBe("q1, asked 1 minute ago: May it?\nIt waits for the principal. It holds nothing back.");
  expect(said({ tasks: ["T1", "T2"], ends: ["release", "merge"] })).toBe("It waits for the principal. It holds back T1, T2, the release and the merge.");
  expect(said({ step: 4 })).toBe("It waits for the principal. It holds back step 4.");
  expect(said({ change: "plan" })).toBe("It waits for the principal. It holds back the change to the plan.");
  expect(said({ waitsOn: "entry", entry: "approval-given" })).toBe("It waits for the approval of the release, and for no word of the principal's until then. It holds nothing back.");
  expect(said({ waitsOn: "entry", entry: "landed" })).toBe("It waits for the landing of its task, and for no word of the principal's until then. It holds nothing back.");
  expect(said({ waitsOn: "nothing", entry: "approval-given" })).toBe("It waits for nobody any more: an approval settled it. It holds nothing back.");
  expect(said({ waitsOn: "nothing", entry: "halt-ended" })).toBe("It waits for nobody any more: an entry of the kind halt-ended settled it. It holds nothing back.");
  expect(message("no-questions", { run: "a", others: 0 })).toBe("bionic: no question is open on the run a.");
  expect(message("no-questions", { run: "a", others: 2 })).toBe("bionic: no open question keeps the run a from going on. 2 questions are open all the same.");
  expect(message("question-was-closed", { question: "q1", why: "no need" })).toBe("bionic: q1 is closed without an answer. It is open again as soon as it is asked again. The reason kept with it: no need");
  expect(message("question-not-recorded-closed", { question: "q1", fault: "EACCES" })).toBe("bionic: it could not be made sure that q1 was closed: EACCES. List the questions before you try again.");
});
