// The tools on the instructions of a run, each from end to end: a call that does its job with the entries it wrote read back, a call each
// of its rules refuses, a call by one who may not make it, and the same call to a core that was started again. Each goes through the stub
// to the plugin as it ships.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { writeFileSync } from "node:fs";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { formText } from "../../payload/ts/tool-calls/arguments.ts";
import { TABLE, type ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { keptAt } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { answer, type Answer, answerOf, call, done, entriesIn, expectOnlyTheOrchestrator, message, not, ruled, testRunsThatCannotGoOn, twice } from "../support/tool-answers.ts";
import { ALONE, before, inSession, OF_PAYMENTS, PAYMENTS, REFUNDS, twoRuns } from "../support/two-runs.ts";

type Entry = RunEntry["entry"];
type Of<Kind extends Entry["kind"]> = Extract<Entry, { readonly kind: Kind }>;
const id = (number: string) => idOf("instruction", number);
const atPrompt = (of: string) => ({ how: "permission-prompt", call: idOf("tool-call", of) }) as const;
const given = (number: string, words: string, more: Partial<Of<"instruction-given">> = {}): Of<"instruction-given"> =>
  ({ kind: "instruction-given", instruction: id(number), words, task: null, agent: null, direction: null, own: null, ...more });
const ended = (number: string, how: "withdrawn" | "settled", more: Partial<Of<"instruction-ended">> = {}): Of<"instruction-ended"> =>
  ({ kind: "instruction-ended", instruction: id(number), how, home: null, direction: null, ...more });
const givenIn = (where: World) => entriesIn(where, PAYMENTS, "instruction-given");
const endedIn = (where: World) => entriesIn(where, PAYMENTS, "instruction-ended");
/** The arguments are refused before the tool does anything. */
const unread = (tool: ToolName, ...wrong: readonly string[]): Answer => not(message("tool-arguments-unread", { tool, takes: TABLE[tool].forms.map(formText), unread: wrong }));
const standsNot = (number: string, how: "withdrawn" | "settled", ...standing: readonly string[]): Answer => not(ruled("instruction-stands", { instruction: number, how, standing }));

/** The three that change a run, each where there is none to go on with. */
const onARunThatCannotGoOn = (tool: ToolName, given_: Arguments, added: (where: World) => readonly unknown[], isSaid: (fault: string) => string): void =>
  testRunsThatCannotGoOn({ tool, given: given_, standing: [given("I1", "no tabs")], added, isSaid });

// ---- one is given

describe("instruction add", () => {
  const WORDS = "Write no card number into a test.\nNot a made-up one either.";
  const wasGiven = (number: string, byPrincipal = false): Answer => done(message("instruction-was-given", { instruction: number, byPrincipal }));

  test("it is recorded in the words it is given in, for every agent, as the orchestrator's own, and a core started again gives the next number", async () => {
    const { where } = twoRuns();
    expect(await twice(where, OF_PAYMENTS, "instruction_add", { text: WORDS })).toEqual([wasGiven("I1"), wasGiven("I2")]);
    expect(givenIn(where)).toEqual([given("I1", WORDS), given("I2", WORDS)]);
    expect(entriesIn(where, REFUNDS, "instruction-given")).toEqual([]);
  });
  test("one under the principal's name is asked about first, and is recorded with their yes to this very call, and not at all without one", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    const no = await call(claude, "instruction_add", { text: WORDS, byPrincipal: true }, "person-no");
    expect([no.before.decision, no.before.reasons[0]?.includes("Write no card number into a test."), no.ran]).toEqual(["asked", true, false]);
    expect(givenIn(where)).toEqual([]);
    const yes = await call(claude, "instruction_add", { text: WORDS, byPrincipal: true });
    expect(answerOf(yes)).toEqual(wasGiven("I1", true));
    expect(givenIn(where)).toEqual([given("I1", WORDS, { direction: atPrompt(yes.id) })]);
    expect((await call(claude, "instruction_add", { text: WORDS })).before.decision).toBe("none");
  });
  test("one whose number was given by another session first has the one after it, also after a withdrawn one", async () => {
    const { where } = twoRuns([given("I1", "a"), given("I2", "b"), ended("I2", "withdrawn")]);
    await using claude = inSession(where, OF_PAYMENTS);
    const answers = await Promise.all(["c", "d", "e"].map((text) => answer(claude, "instruction_add", { text })));
    expect(new Set(answers)).toEqual(new Set([wasGiven("I3"), wasGiven("I4"), wasGiven("I5")]));
  });
  test("one without words is no instruction", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    for (const text of ["", " \n\t"]) expect(await answer(claude, "instruction_add", { text })).toEqual(unread("instruction_add", "text"));
    expect(givenIn(where)).toEqual([]);
  });
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "instruction_add", { text: WORDS }));
  onARunThatCannotGoOn("instruction_add", { text: WORDS }, givenIn, (fault) => message("instruction-not-recorded", { what: "given", instruction: "", fault }));
});

// ---- one is withdrawn

describe("instruction withdraw", () => {
  const I1 = { instruction: "I1" };
  const wasWithdrawn = done(message("instruction-was-withdrawn", { instruction: "I1" }));

  test("one that stands is withdrawn, a settled one and the principal's too, and a core started again refuses it, for it stands no more", async () => {
    for (const before of [[given("I1", "a")], [given("I1", "a"), ended("I1", "settled", { home: { is: "file" } })], [given("I1", "a", { direction: atPrompt("toolu_0") })]]) {
      const { where } = twoRuns([...before, given("I2", "b")]);
      expect(await twice(where, OF_PAYMENTS, "instruction_withdraw", I1)).toEqual([wasWithdrawn, standsNot("I1", "withdrawn", "I2")]);
      expect(endedIn(where).slice(before.length - 1)).toEqual([ended("I1", "withdrawn")]);
    }
  });
  test("under the principal's name it is asked about, and recorded with their yes", async () => {
    const { where } = twoRuns([given("I1", "a")]);
    await using claude = inSession(where, OF_PAYMENTS);
    const yes = await call(claude, "instruction_withdraw", { ...I1, byPrincipal: true });
    expect([yes.before.decision, answerOf(yes)]).toEqual(["asked", wasWithdrawn]);
    expect(endedIn(where)).toEqual([ended("I1", "withdrawn", { direction: atPrompt(yes.id) })]);
  });
  test("one that was never given is refused, and those that stand are named", async () => {
    const { where } = twoRuns([given("I1", "a"), given("I2", "b"), ended("I2", "settled")]);
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "instruction_withdraw", { instruction: "I7" })).toEqual(standsNot("I7", "withdrawn", "I1", "I2"));
    expect(endedIn(where)).toHaveLength(1);
  });
  test("of several that withdraw it at once one does, and each other is told that it stands no more", async () => {
    const { where } = twoRuns([given("I1", "a")]);
    await using claude = inSession(where, OF_PAYMENTS);
    const answers = await Promise.all([1, 2, 3, 4].map(() => answer(claude, "instruction_withdraw", I1)));
    expect(answers.toSorted((a, b) => Number(a[1]) - Number(b[1]))).toEqual([wasWithdrawn, ...[1, 2, 3].map(() => standsNot("I1", "withdrawn"))]);
  });
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns([given("I1", "a")]), "instruction_withdraw", I1));
  onARunThatCannotGoOn("instruction_withdraw", I1, endedIn, (fault) => message("instruction-not-recorded", { what: "withdrawn", instruction: "I1", fault }));
});

// ---- one is given a home

describe("instruction settle", () => {
  const I1 = { instruction: "I1" };
  const wasSettled = (home: "task" | "requirement" | "carried" | "file", where = ""): Answer => done(message("instruction-was-settled", { instruction: "I1", home, at: where }));
  const IN_A_TASK = { ...I1, home: "task", ref: "T4" };

  for (const [arguments_, home, says] of [
    [IN_A_TASK, { is: "task", task: idOf("task", "T4") }, wasSettled("task", "T4")],
    [{ ...I1, home: "requirement", ref: "REQ-2" }, { is: "requirement", requirement: "REQ-2" }, wasSettled("requirement", "REQ-2")],
    [{ ...I1, home: "carried", ref: "plans/next.plan.md" }, { is: "carried", path: "plans/next.plan.md" }, wasSettled("carried", "plans/next.plan.md")],
    [{ ...I1, home: "file" }, { is: "file" }, wasSettled("file")],
  ] as const) {
    test(`it lives on in a home that is ${home.is}, and a core started again refuses another home, for it has one`, async () => {
      const { where } = twoRuns([given("I1", "a"), given("I2", "b")]);
      expect(await twice(where, OF_PAYMENTS, "instruction_settle", arguments_)).toEqual([says, standsNot("I1", "settled", "I2")]);
      expect(endedIn(where)).toEqual([ended("I1", "settled", { home })]);
    });
  }
  test("under the principal's name it is asked about in each of the four ways, and recorded with their yes", async () => {
    const { where } = twoRuns(["I1", "I2", "I3", "I4"].map((number) => given(number, "a")));
    await using claude = inSession(where, OF_PAYMENTS);
    const ways = [{ home: "task", ref: "T4" }, { home: "requirement", ref: "REQ-2" }, { home: "carried", ref: "next.md" }, { home: "file" }];
    const asked: string[] = [];
    for (const [i, way] of ways.entries()) {
      const yes = await call(claude, "instruction_settle", { instruction: `I${String(i + 1)}`, ...way, byPrincipal: true });
      expect([yes.before.decision, yes.result.failed]).toEqual(["asked", false]);
      asked.push(yes.id);
    }
    expect(endedIn(where).map(({ direction }) => direction)).toEqual(asked.map(atPrompt));
  });
  test("what is no id of a requirement or of a task is refused there, and so is a place beside the project's own file", async () => {
    const { where } = twoRuns([given("I1", "a")]);
    await using claude = inSession(where, OF_PAYMENTS);
    for (const [wrong, unreadArguments] of [
      [{ ...I1, home: "requirement", ref: " " }, ["ref"]], [{ ...I1, home: "requirement", ref: "AC-2.1" }, []], [{ ...I1, home: "requirement", ref: "REQ-2b" }, []],
      [{ ...I1, home: "task", ref: "the next one" }, []], [{ ...I1, home: "carried" }, []], [{ ...I1, home: "file", ref: "CLAUDE.md" }, []], [{ ...I1, home: "elsewhere", ref: "a" }, ["home"]],
    ] as const) {
      expect([wrong, await answer(claude, "instruction_settle", wrong)]).toEqual([wrong, unread("instruction_settle", ...unreadArguments)]);
    }
    expect(endedIn(where)).toEqual([]);
  });
  test("of several that settle it at once one does, and its home stands", async () => {
    const { where } = twoRuns([given("I1", "a")]);
    await using claude = inSession(where, OF_PAYMENTS);
    const answers = await Promise.all(["T1", "T2", "T3"].map((ref) => answer(claude, "instruction_settle", { ...I1, home: "task", ref })));
    const [first] = endedIn(where);
    const task = first?.home?.is === "task" ? String(first.home.task) : "";
    expect(answers.toSorted((a, b) => Number(a[1]) - Number(b[1]))).toEqual([wasSettled("task", task), standsNot("I1", "settled"), standsNot("I1", "settled")]);
    expect((await answer(claude, "instruction_list"))[0]).toContain(`the task ${task}`);
  });
  test("one that was withdrawn has no home", async () => {
    const { where } = twoRuns([given("I1", "a"), ended("I1", "withdrawn")]);
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "instruction_settle", IN_A_TASK)).toEqual(standsNot("I1", "settled"));
  });
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns([given("I1", "a")]), "instruction_settle", IN_A_TASK));
  onARunThatCannotGoOn("instruction_settle", IN_A_TASK, endedIn, (fault) => message("instruction-not-recorded", { what: "settled", instruction: "I1", fault }));
});

// ---- those of a run

describe("instruction list", () => {
  type Line = FactsByMessage["instruction-of-run"];
  const line = (instruction: string, words: string, more: Partial<Line> = {}): string =>
    message("instruction-of-run", { instruction, words, byPrincipal: false, to: "every-agent", of: "", home: "none", at: "", withdrawn: false, ...more });
  const RUN: readonly Entry[] = [
    given("I1", "no tabs"), given("I2", "two\nlines", { direction: atPrompt("toolu_0") }), given("I3", "round up", { task: idOf("task", "T4") }), given("I4", "take the other path", { agent: idOf("agent", "a7f3c21") }),
    given("I5", "from before"), given("I6", "never mind"), given("I7", "dig on", { task: idOf("task", "T4"), agent: idOf("agent", "a7f3c21") }),
    ended("I2", "settled", { home: { is: "requirement", requirement: "REQ-2" } }), ended("I5", "settled"), ended("I1", "withdrawn"), ended("I6", "settled", { home: { is: "carried", path: "next.md" } }), ended("I6", "withdrawn"),
  ];
  const [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN] = [
    line("I1", "no tabs", { withdrawn: true }), line("I2", "two\nlines", { byPrincipal: true, home: "requirement", at: "REQ-2" }), line("I3", "round up", { to: "task", of: "T4" }),
    line("I4", "take the other path", { to: "agent", of: "a7f3c21" }), line("I5", "from before", { home: "not-kept" }), line("I6", "never mind", { home: "carried", at: "next.md", withdrawn: true }),
    // A message to an agent is kept with its task, and is for that agent alone all the same.
    line("I7", "dig on", { to: "agent", of: "a7f3c21" }),
  ];

  test("it gives those that stand, with their words, whom they bind and where they live on, and after the core was started again the same", async () => {
    const { where } = twoRuns(RUN);
    const standing = done(TWO, THREE, FOUR, FIVE, SEVEN);
    expect(await twice(where, OF_PAYMENTS, "instruction_list")).toEqual([standing, standing]);
  });
  test("asked for those without a home it gives no settled one and none for a single agent, which needs no home, and asked for all it gives the withdrawn ones in their place", async () => {
    const { where } = twoRuns(RUN);
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "instruction_list", { unsettled: true })).toEqual(done(THREE));
    expect(await answer(claude, "instruction_list", { all: true })).toEqual(done(ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN));
  });
  test("where there are none it says of which there are none", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    for (const [asked, which] of [[{}, "standing"], [{ unsettled: true }, "unsettled"], [{ all: true }, "all"]] as const) {
      expect(await answer(claude, "instruction_list", asked)).toEqual(done(message("no-instructions", { run: PAYMENTS, which })));
    }
  });
  test("anyone may ask, of any run of the project, a closed one too, and an agent of its own", async () => {
    const { where, agents: [agent] } = twoRuns([given("I1", "no tabs"), [at(5), { kind: "run-closed", how: "finished", reason: null }]]);
    await using alone = inSession(where, ALONE);
    expect(await answer(alone, "instruction_list", { run: PAYMENTS })).toEqual(done(line("I1", "no tabs")));
    await using own = inSession(where, OF_PAYMENTS);
    const { id: call } = await before(own, "instruction_list", {}, agent);
    expect(await own.send("instruction_list", {}, call)).toEqual({ text: line("I1", "no tabs"), failed: false });
  });
  test("where the call is in no run it says which are open, and a run whose record cannot be read is not one without instructions", async () => {
    const { where } = twoRuns([given("I1", "no tabs")]);
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "instruction_list")).toEqual(not(message("run-not-named", { open: [PAYMENTS, REFUNDS] })));
    writeFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), "\n{}\n");
    expect(await answer(claude, "instruction_list", { run: PAYMENTS })).toEqual(not(ruled("run-can-be-read", { run: PAYMENTS, record: "not-read", plan: "read" })));
  });
});

// ---- the words

test("the answers say it in these words", () => {
  const line = { instruction: "I1", words: "no tabs", byPrincipal: false, to: "every-agent", of: "", home: "none", at: "", withdrawn: false } as const;
  const said = (more: Partial<FactsByMessage["instruction-of-run"]>): string => message("instruction-of-run", { ...line, ...more });
  expect(said({})).toBe("I1, given by the orchestrator to every agent: no tabs\nIt has no home yet.");
  expect(said({ byPrincipal: true, to: "task", of: "T4", home: "task", at: "T5" })).toBe("I1, given by the principal to every agent of T4: no tabs\nIt lives on in the task T5.");
  expect(said({ to: "agent", of: "a7", home: "requirement", at: "REQ-2" })).toBe("I1, given by the orchestrator to the agent a7: no tabs\nIt lives on in the requirement REQ-2.");
  expect(said({ home: "carried", at: "next.md" })).toEndWith("\nIt lives on in the file next.md.");
  expect(said({ home: "file" })).toEndWith("\nIt lives on in the project's own file of instructions.");
  expect(said({ home: "not-kept" })).toEndWith("\nIt is settled. Where it lives on was not kept.");
  expect(said({ home: "file", withdrawn: true })).toEndWith("\nIt was withdrawn and binds nobody.");
  expect(message("instruction-was-given", { instruction: "I1", byPrincipal: true })).toStartWith("bionic: I1 is recorded as the principal's instruction. ");
  expect(message("instruction-was-given", { instruction: "I1", byPrincipal: false })).toStartWith("bionic: I1 is recorded as the orchestrator's instruction. ");
  expect(message("instruction-was-withdrawn", { instruction: "I1" })).toStartWith("bionic: I1 is withdrawn, and no agent is told it from here on. ");
  expect(message("instruction-was-settled", { instruction: "I1", home: "file", at: "" })).toBe("bionic: I1 is settled and lives on in the project's own file of instructions. It binds every agent of this run as before.");
  const OF_RUN = { instruction: "I1", words: "dig on", byPrincipal: false, home: "none", at: "", withdrawn: false } as const;
  expect(message("instruction-of-run", { ...OF_RUN, to: "agent", of: "a1" })).toBe("I1, given by the orchestrator to the agent a1: dig on\nIt needs no home, for it ends with the work of that agent.");
  expect(message("instruction-of-run", { ...OF_RUN, to: "task", of: "T1" })).toEndWith("dig on\nIt has no home yet.");
  expect(message("instruction-not-recorded", { what: "given", instruction: "", fault: "EACCES" })).toStartWith("bionic: it could not be made sure that the instruction was given: EACCES.");
  expect(message("instruction-not-recorded", { what: "settled", instruction: "I1", fault: "EACCES" })).toStartWith("bionic: it could not be made sure that I1 was settled: EACCES.");
  expect((["standing", "unsettled", "all"] as const).map((which) => message("no-instructions", { run: "a", which }))).toEqual([
    "bionic: on the run a no instruction stands.", "bionic: on the run a no instruction waits for a home.", "bionic: on the run a no instruction was given.",
  ]);
});
