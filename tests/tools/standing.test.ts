// The tools on what the principal gives in advance, each from end to end: a call that does its job with the entries it wrote read back, a
// call each of its rules refuses, a call by one who may not make it, and the same call to a core that was started again. Each goes
// through the stub to the plugin as it ships. What a typed yes to an early approval records has no tool of its own, and is recorded as the
// event of the prompt records it.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { ACTION_TABLE } from "../../payload/ts/domain/permissions/actions.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type FactsByMessage, wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import type { Called, Said } from "../../payload/ts/operations/caller.ts";
import { recordTypedAnswer } from "../../payload/ts/operations/principals-answers.ts";
import { openRunOf, runOf } from "../../payload/ts/operations/runs.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { formText } from "../../payload/ts/tool-calls/arguments.ts";
import { TABLE, type ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World } from "../start/planted.ts";
import { CORE, keptAt } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { answer, type Answer, answerOf, call, done, entriesIn, expectOnlyTheOrchestrator, message, not, ruled, testRunsThatCannotGoOn, twice } from "../support/tool-answers.ts";
import { ALONE, before, inSession, OF_PAYMENTS, PAYMENTS, REFUNDS, type TwoRuns, twoRuns } from "../support/two-runs.ts";

/** For a test that starts three cores on a machine with much else to do. */
const LIMIT = 60_000;
type Entry = RunEntry["entry"];
type Of<Kind extends Entry["kind"]> = Extract<Entry, { readonly kind: Kind }>;
const atPrompt = (of: string) => ({ how: "permission-prompt", call: idOf("tool-call", of) }) as const;
const YES = atPrompt("toolu_0");
const ruling = (number: number, words = "keep the old ledger", direction: Of<"standing-ruling-given">["direction"] = YES): Of<"standing-ruling-given"> =>
  ({ kind: "standing-ruling-given", ruling: idOf("ruling", `standing-${number}`), words, direction });
const permission = (number: number, more: Partial<Of<"standing-permission-given">> = {}): Of<"standing-permission-given"> =>
  ({ kind: "standing-permission-given", permission: idOf("permission", `standing-${number}`), action: "push-tag", object: "git push origin v1", words: "that tag may go", direction: YES, ...more });
const early = (number: number, of = "deploy-db", more: Partial<Of<"approval-given">> = {}): Of<"approval-given"> =>
  ({ kind: "approval-given", of, documents: [], commit: null, early: true, number: idOf("early-approval", `standing-${number}`), direction: YES, ...more });
const unread = (tool: ToolName, ...wrong: readonly string[]): Answer => not(message("tool-arguments-unread", { tool, takes: TABLE[tool].forms.map(formText), unread: wrong }));
const overLines = (words: string): Answer => not(ruled("standing-words-are-on-one-line", { words }));

const TASK_ROW = (id: string, does: string, needs: string): string => `| ${id} | 4 | build | ${does} | ${needs} | 30 | REQ-1 | ${id}.sh | - |`;
const ROWS = [TASK_ROW("T6", "deploy the database", "approval:deploy-db"), TASK_ROW("T7", "deploy the web", "T6, approval:deploy-web"), TASK_ROW("T8", "drop the old tables", "approval:deploy-db"), TASK_ROW("T9", "warm the cache", "T7")];
/** Writes the plan of the first run with these tasks. */
function planOf({ where }: Pick<TwoRuns, "where">, rows: readonly string[]): void {
  writeFileSync(join(where.project, `${PAYMENTS}.plan.md`), ["---", "title: payments", "---", "", "## Tasks", "", "| id | step | kind | task | deps | size | serves | files | status |", "|---|---|---|---|---|---|---|---|---|", ...rows, ""].join("\n"));
}
function withPlan(rows: readonly string[] = ROWS, more: Parameters<typeof twoRuns>[0] = []): TwoRuns {
  const both = twoRuns(more);
  planOf(both, rows);
  return both;
}
function configure({ where }: TwoRuns, text: string): void {
  const file = join(where.project, ".bionic", "config.yaml");
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, text);
}

// ---- a ruling

describe("standing rule", () => {
  const WORDS = "A failed charge is tried once more, and then given up.";
  const given = (where: World) => entriesIn(where, PAYMENTS, "standing-ruling-given");

  test("it is asked about, and recorded in the principal's words with their yes to this very call, and not at all without one", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    const no = await call(claude, "standing_rule", { text: WORDS }, "person-no");
    expect([no.before.decision, no.before.reasons[0]?.includes(WORDS), no.ran]).toEqual(["asked", true, false]);
    expect(given(where)).toEqual([]);
    const yes = await call(claude, "standing_rule", { text: WORDS });
    expect(answerOf(yes)).toEqual(done(message("ruling-stands", { number: 1 })));
    expect(given(where)).toEqual([ruling(1, WORDS, atPrompt(yes.id))]);
    expect(entriesIn(where, REFUNDS, "standing-ruling-given")).toEqual([]);
  });
  test("its number is of one row with the permissions and the early approvals, those withdrawn too, and a core started again gives the next", async () => {
    const { where } = twoRuns([ruling(1), permission(2), early(3), { kind: "standing-permission-withdrawn", permission: idOf("permission", "standing-2"), direction: YES }]);
    expect(await twice(where, OF_PAYMENTS, "standing_rule", { text: WORDS })).toEqual([done(message("ruling-stands", { number: 4 })), done(message("ruling-stands", { number: 5 }))]);
  });
  test("of several things given at once each has a number of its own, whatever it is", async () => {
    const { where } = twoRuns([ruling(1)]);
    await using claude = inSession(where, OF_PAYMENTS);
    const answers = await Promise.all([
      ...["a", "b"].map((text) => answer(claude, "standing_rule", { text })),
      ...["v1", "v2"].map((tag) => answer(claude, "standing_permit", { text: "yes", action: "push-tag", on: `git push origin ${tag}` })),
    ]);
    expect(answers.map(([, failed]) => failed)).toEqual([false, false, false, false]);
    const run = await runOf(idOf("run", PAYMENTS), await storeOf(where));
    expect([...run?.standingRulings.slice(1).map((one) => String(one.ruling)) ?? [], ...run?.permissions.map((one) => String(one.permission)) ?? []].toSorted()).toEqual([2, 3, 4, 5].map((number) => `standing-${number}`));
  });
  test("words over more than one line, with a tab, or none at all are refused, and nothing is recorded", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    for (const text of ["one\ntwo", "one\rtwo", "one\ttwo"]) expect(await answer(claude, "standing_rule", { text })).toEqual(overLines(text));
    expect(await answer(claude, "standing_rule", { text: "  " })).toEqual(unread("standing_rule", "text"));
    const secret = "k".repeat(36);
    const [told, failed] = await answer(claude, "standing_rule", { text: `the key is\nAPI_TOKEN=${secret}` });
    expect([failed, told.includes("not on one line"), told.includes("API_TOKEN=[masked]"), told.includes(secret)]).toEqual([true, true, true, false]);
    expect(given(where)).toEqual([]);
  });
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "standing_rule", { text: WORDS }));
  testRunsThatCannotGoOn({ tool: "standing_rule", given: { text: WORDS }, standing: [ruling(1)], added: given, isSaid: (fault) => message("given-in-advance-not-recorded", { what: "ruling", fault }) });
});

// ---- a permission

describe("standing permit", () => {
  const TAG = { text: "that tag may go", action: "push-tag", on: "git push origin v1" };
  const given = (where: World) => entriesIn(where, PAYMENTS, "standing-permission-given");
  const LISTED = ACTION_TABLE.map(({ name }) => name);
  const stands = (number: number, { action, on }: Pick<typeof TAG, "action" | "on"> = TAG): Answer => done(message("permission-stands", { number, action, on }));

  test("it is asked about, and recorded with the action, the one thing, the principal's words and their yes, and a core started again gives the next number", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    const no = await call(claude, "standing_permit", TAG, "person-no");
    expect([no.before.decision, Object.values(TAG).every((one) => no.before.reasons[0]?.includes(one)), no.ran]).toEqual(["asked", true, false]);
    const yes = await call(claude, "standing_permit", TAG);
    expect(answerOf(yes)).toEqual(stands(1));
    expect(given(where)).toEqual([permission(1, { direction: atPrompt(yes.id) })]);
    expect(await twice(where, OF_PAYMENTS, "standing_permit", TAG)).toEqual([stands(2), stands(3)]);
  });
  test("a command of the project's own that asks may be permitted, and one that is stated wrong or is not there may not", async () => {
    const both = twoRuns();
    configure(both, "screen-commands: make ship | public | May it ship?; make more\n");
    await using claude = inSession(both.where, OF_PAYMENTS);
    const ship = { text: "ship it when it is ready", action: "make ship", on: "make ship --to staging" };
    expect(await answer(claude, "standing_permit", ship)).toEqual(stands(1, ship));
    for (const action of ["make more", "make tea"]) expect(await answer(claude, "standing_permit", { ...ship, action })).toEqual(not(ruled("permitted-action-is-listed", { action, listed: [...LISTED, "make ship"] })));
    configure(both, "watch-interval: 300\n");
    expect(await answer(claude, "standing_permit", ship)).toEqual(not(ruled("permitted-action-is-listed", { action: ship.action, listed: LISTED })));
    expect(given(both.where)).toHaveLength(1);
  });
  test("what is no one thing, is not on one line, holds a secret or is too long to be shown whole is refused, and a secret is not told again", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    const long = "git push origin v1 ".repeat(16);
    for (const [on, because] of [["git push origin $TAG", "filled-in"], ["git push origin 'v*'", "filled-in"], ["git push\norigin v1", "lines"], [long, "too-long"]] as const) {
      expect(await answer(claude, "standing_permit", { ...TAG, on })).toEqual(not(ruled("permitted-thing-is-one", { on, because })));
    }
    const secret = "k".repeat(36);
    const [words, failed] = await answer(claude, "standing_permit", { ...TAG, on: `gh api -f token=${secret}` });
    expect([failed, words.includes("it holds a secret"), words.includes(secret)]).toEqual([true, true, false]);
    expect(await answer(claude, "standing_permit", { ...TAG, text: "one\ntwo" })).toEqual(overLines("one\ntwo"));
    expect((await answer(claude, "standing_permit", { ...TAG, text: `one\nAPI_TOKEN=${secret}` }))[0]).toBe(overLines("one\nAPI_TOKEN=[masked]")[0]);
    expect(await answer(claude, "standing_permit", { ...TAG, on: " " })).toEqual(unread("standing_permit", "on"));
    expect(given(where)).toEqual([]);
  });
  test("each thing that is wrong is said, not the first alone", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "standing_permit", { text: "a\nb", action: "tea", on: "$X" })).toEqual(not(
      ruled("standing-words-are-on-one-line", { words: "a\nb" }), ruled("permitted-action-is-listed", { action: "tea", listed: LISTED }), ruled("permitted-thing-is-one", { on: "$X", because: "filled-in" }),
    ));
  });
  test("where the project's configuration cannot be read nothing is recorded, for which commands ask is not known", async () => {
    const both = twoRuns();
    configure(both, "screen-commands: make ship | public | May it ship?\n");
    await using claude = inSession(both.where, OF_PAYMENTS);
    chmodSync(join(both.where.project, ".bionic", "config.yaml"), 0o000);
    const said = await answer(claude, "standing_permit", TAG);
    chmodSync(join(both.where.project, ".bionic", "config.yaml"), 0o600);
    expect([said, given(both.where)]).toEqual([not(message("permission-configuration-not-read", { file: ".bionic/config.yaml" })), []]);
  });
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "standing_permit", TAG));
  testRunsThatCannotGoOn({ tool: "standing_permit", given: TAG, standing: [permission(1)], added: given, isSaid: (fault) => message("given-in-advance-not-recorded", { what: "permission", fault }) });
});

// ---- a yes before its time

/** The calls of a tool as an operation is given them. */
async function calledIn({ where }: TwoRuns, of = "toolu_give"): Promise<Called> {
  return { clock, store: await storeOf(where), over: new AbortController().signal, call: idOf("tool-call", of), folder: where.project, caller: { session: idOf("session", OF_PAYMENTS), agent: null, run: idOf("run", PAYMENTS) }, asked: null, direction: null, opened: [] };
}
const wordsOf = (says: readonly Said[]): readonly string[] => says.map((one: Said) => ("message" in one ? wordingOfMessage(one) : "rule" in one ? wordingOfRule(one) : ""));
/** What a typed yes to these names records: the reply of that name waited for it and was shown. */
async function giving(both: TwoRuns, reply: string, names: readonly string[], more: Partial<Called> = {}): Promise<readonly [readonly string[], boolean]> {
  const called = { ...await calledIn(both), ...more };
  const own = await openRunOf(called);
  if (!own.ok) throw new Error("no open run");
  const shown: RunEntry = { at: at(9), core: CORE, session: idOf("session", OF_PAYMENTS), call: null, override: null, entry: { kind: "reply-shown", reply: idOf("reply", reply) } };
  appendFileSync(keptAt(both.where, runRecord.place, { run: PAYMENTS }), `\n${write(runRecord, shown)}`);
  const answer = `approve early ${names.join(", ")}`;
  const came = await recordTypedAnswer(own.value.run, { fits: "waiting-reply", reply: idOf("reply", reply), said: answer, answer }, { clock: called.clock, store: called.store, over: called.over, session: called.caller.session });
  return ["says" in came ? wordsOf(came.says) : [], came.is !== "recorded"];
}

describe("standing approve-early", () => {
  const BOTH = { names: ["deploy-db", "deploy-web"] };
  const given = (where: World) => entriesIn(where, PAYMENTS, "approval-given");
  const replies = (where: World) => entriesIn(where, PAYMENTS, "reply-awaited");
  const SENTENCE = [
    "May these go on when they are reached, with no further question to you?", "- **deploy-db**, which T6 waits for: deploy the database", "- **deploy-db**, which T8 waits for: drop the old tables",
    "- **deploy-web**, which T7 waits for: deploy the web", "Your yes stands until you take it back or the run ends. You are asked again about a task that is added or changed after it.",
  ].join("\n");
  const PUT = done(message("question-to-show", {}), SENTENCE, "Reply **approve early deploy-db, deploy-web**, or say what to change.");
  const isAskedEachTime = (of: string): string => ruled("early-approval-leaves-out-what-is-asked-each-time", { of });
  const isNotWaitedFor = (of: string, ...waitedFor: readonly string[]): string => ruled("early-approval-is-of-what-a-task-waits-for", { of, waitedFor });

  test("it puts one question that names each approval and each task that waits for it, gives nothing yet, and a core started again puts it again", async () => {
    const { where } = withPlan();
    expect(await twice(where, OF_PAYMENTS, "standing_approve-early", { names: ["deploy-db", "deploy-web", "deploy-db"] })).toEqual([PUT, PUT]);
    expect(given(where)).toEqual([]);
    const waiting = replies(where);
    expect(waiting.map((one) => one.replies)).toEqual([["approve early deploy-db, deploy-web"], ["approve early deploy-db, deploy-web"]]);
    expect(new Set(waiting.map(({ digest }) => digest)).size).toBe(1);
    const run = await runOf(idOf("run", PAYMENTS), await storeOf(where));
    expect(run?.questions.map(({ words, about }) => [words, about])).toEqual([["A yes in advance to deploy-db and deploy-web", null]]);
  });
  test("what is asked each time and what no task waits for are refused by name, and nothing is asked", async () => {
    const { where } = withPlan([...ROWS, TASK_ROW("T10", "ship", "approval:release, approval:D1")]);
    await using claude = inSession(where, OF_PAYMENTS);
    for (const of of ["release", "D1", "plan", "amend", "step2", "merge", "push", "tag", "rewrite"]) expect(await answer(claude, "standing_approve-early", { names: [of] })).toEqual(not(isAskedEachTime(of)));
    const waited = ["deploy-db", "deploy-web", "release", "D1"];
    for (const of of ["deploy-*", "budget:tests", "deploy-nothing", "deploy-db,deploy-web"]) expect(await answer(claude, "standing_approve-early", { names: [of] })).toEqual(not(isNotWaitedFor(of, ...waited)));
    expect(await answer(claude, "standing_approve-early", { names: ["deploy-db", "push", "x"] })).toEqual(not(isAskedEachTime("push"), isNotWaitedFor("x", ...waited)));
    expect(replies(where)).toEqual([]);
  });
  test("no name at all is none to ask about", async () => {
    const { where } = withPlan();
    await using claude = inSession(where, OF_PAYMENTS);
    expect((await answer(claude, "standing_approve-early", { names: [] }))[1]).toBe(true);
    expect((await answer(claude, "standing_approve-early", { names: ["deploy-db", " "] }))[1]).toBe(true);
    expect(replies(where)).toEqual([]);
  });
  test("the principal's yes gives each name a number of its own, with the text of each task that waits for it, and closes the question", async () => {
    const both = withPlan(ROWS, [ruling(1)]);
    await using claude = inSession(both.where, OF_PAYMENTS);
    const put = await call(claude, "standing_approve-early", BOTH);
    expect([put.before.decision, answerOf(put)]).toEqual(["none", PUT]);
    expect(await giving(both, put.id, BOTH.names)).toEqual([[
      message("early-approval-was-given", { number: 2, of: "deploy-db", tasks: ["T6", "T8"] }), message("early-approval-was-given", { number: 3, of: "deploy-web", tasks: ["T7"] }),
    ], false]);
    expect(given(both.where).map(({ of, documents, early: isEarly, number, direction }) => [of, documents.length, isEarly, String(number), direction.how])).toEqual([["deploy-db", 2, true, "standing-2", "waiting-reply"], ["deploy-web", 1, true, "standing-3", "waiting-reply"]]);
    const run = await runOf(idOf("run", PAYMENTS), await storeOf(both.where));
    expect([run?.questions, run?.approvals.map(({ of }) => of), run?.notCounted]).toEqual([[], ["deploy-db", "deploy-web"], []]);
  });
  test("where the record can be written no more, it says what was recorded before that, and what was not", async () => {
    const wasGiven = [message("early-approval-was-given", { number: 1, of: "deploy-db", tasks: ["T6", "T8"] }), message("early-approval-was-given", { number: 2, of: "deploy-web", tasks: ["T7"] })];
    for (const [entries, failed, says] of [[1, false, "that the approval in advance was recorded"], [2, false, "is answered, and could not be closed"]] as const) {
      const both = withPlan();
      await using claude = inSession(both.where, OF_PAYMENTS);
      const { id } = await call(claude, "standing_approve-early", BOTH);
      const file = keptAt(both.where, runRecord.place, { run: PAYMENTS });
      let asked = -1; // The reply is used up first, which asks for the time once.
      const [words, isFailure] = await giving(both, id, BOTH.names, { clock: { ...clock, now: () => { if (asked++ === entries) chmodSync(file, 0o400); return clock.now(); } } });
      chmodSync(file, 0o600);
      expect([words.slice(0, entries), isFailure, given(both.where).length]).toEqual([wasGiven.slice(0, entries), failed, entries]);
      expect([words.length, words[entries]?.includes(says)]).toEqual([entries + 1, true]);
    }
  });
  test("where a task that waits changed, came or went since it was asked, the yes gives nothing, and where another task did it gives all", async () => {
    const isOfAnother = [[ruled("approval-is-of-what-was-put", { of: "deploy-db, deploy-web" })], true] as const;
    for (const [rows, gives] of [
      [ROWS.map((row) => row.replace("deploy the web", "deploy the web and the mail")), false], [[...ROWS, TASK_ROW("T10", "deploy it twice", "approval:deploy-db")], false], [ROWS.slice(1), null], [ROWS.filter((row) => !row.includes("T8")), false],
      [ROWS.map((row) => row.replace("| T6.sh |", "| T6.sh, b.sh |")), false], [ROWS.map((row) => row.replace("warm the cache", "warm it").replace("| 30 |", "| 45 |")), true],
    ] as const) {
      const both = withPlan();
      await using claude = inSession(both.where, OF_PAYMENTS);
      const { id } = await call(claude, "standing_approve-early", BOTH);
      planOf(both, rows);
      const [words, failed] = await giving(both, id, BOTH.names);
      if (gives === false) expect([words, failed]).toEqual([...isOfAnother]);
      expect([gives, failed, given(both.where).length]).toEqual([gives, gives !== true, gives === true ? 2 : 0]);
    }
  });
  test("a yes to other names than were asked about, and one that answers no question, gives nothing", async () => {
    const both = withPlan();
    await using claude = inSession(both.where, OF_PAYMENTS);
    const { id } = await call(claude, "standing_approve-early", { names: ["deploy-db"] });
    expect(await giving(both, id, BOTH.names)).toEqual([[ruled("approval-is-of-what-was-put", { of: "deploy-db, deploy-web" })], true]);
    expect(await giving(both, "r-none", ["deploy-db"])).toEqual([[ruled("approval-answers-a-request", { of: "deploy-db" })], true]);
    expect(await giving(both, id, ["release"])).toEqual([[isAskedEachTime("release"), ruled("approval-is-of-what-was-put", { of: "release" })], true]);
    expect(given(both.where)).toEqual([]);
  });
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(withPlan(), "standing_approve-early", BOTH));
});

// ---- one is withdrawn

describe("standing withdraw", () => {
  const notThere = (number: number, ...given: readonly number[]): Answer => not(ruled("standing-word-is-there-to-withdraw", { number, given: given.map(String) }));
  const wasWithdrawn = (number: number, what: FactsByMessage["given-in-advance-was-withdrawn"]["what"]): Answer => done(message("given-in-advance-was-withdrawn", { number, what }));
  const ends = (where: World) => entriesIn(where, PAYMENTS, "standing-ruling-withdrawn", "standing-permission-withdrawn", "approval-withdrawn");

  for (const [what, number, ended] of [
    ["ruling", 1, { kind: "standing-ruling-withdrawn", ruling: idOf("ruling", "standing-1") }], ["permission", 2, { kind: "standing-permission-withdrawn", permission: idOf("permission", "standing-2") }],
    ["early-approval", 3, { kind: "approval-withdrawn", of: "deploy-db", early: true }],
  ] as const) {
    test(`by its number ${what === "early-approval" ? "an" : "a"} ${what} is withdrawn with the principal's yes, and a core started again refuses it, for it stands no more`, async () => {
      const { where } = twoRuns([ruling(1), permission(2), early(3)]);
      await using claude = inSession(where, OF_PAYMENTS);
      const no = await call(claude, "standing_withdraw", { number }, "person-no");
      expect([no.before.decision, no.ran, ends(where)]).toEqual(["asked", false, []]);
      const yes = await call(claude, "standing_withdraw", { number });
      expect(answerOf(yes)).toEqual(wasWithdrawn(number, what));
      expect(ends(where)).toEqual([{ ...ended, direction: atPrompt(yes.id) }]);
      const left = [1, 2, 3].filter((one) => one !== number);
      expect(await twice(where, OF_PAYMENTS, "standing_withdraw", { number })).toEqual([notThere(number, ...left), notThere(number, ...left)]);
    }, LIMIT);
  }
  test("a number nothing has is refused, and those that stand are named, an approval that was not given early not among them", async () => {
    const { where } = twoRuns([ruling(1), early(4), { ...early(9), of: "plan", early: false, number: null }]);
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "standing_withdraw", { number: 9 })).toEqual(notThere(9, 1, 4));
    expect(await answer(claude, "standing_withdraw", { number: 0 })).toEqual(unread("standing_withdraw", "number"));
    expect(ends(where)).toEqual([]);
  });
  test("of several that withdraw it at once one does, and each other is told that it stands no more", async () => {
    const { where } = twoRuns([permission(1)]);
    await using claude = inSession(where, OF_PAYMENTS);
    const answers = await Promise.all([1, 2, 3].map(() => answer(claude, "standing_withdraw", { number: 1 })));
    expect(answers.toSorted((a, b) => Number(a[1]) - Number(b[1]))).toEqual([wasWithdrawn(1, "permission"), notThere(1), notThere(1)]);
  });
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns([ruling(1)]), "standing_withdraw", { number: 1 }));
  testRunsThatCannotGoOn({ tool: "standing_withdraw", given: { number: 1 }, standing: [ruling(1)], added: ends, isSaid: (fault) => message("given-in-advance-not-recorded", { what: "withdrawal", fault }) });
});

// ---- what stands

describe("standing list", () => {
  /** The core has a zone of its own here, in which the moment everything was given at is an hour after midnight. */
  const inDenver = (where: World, of: string) => inSession(where, of, { env: { TZ: "America/Denver" } });
  const when = "2027-01-15 1:00 AM";

  test("it gives each thing that stands by its number, with its words and when it was given, and after the core was started again the same", async () => {
    const { where } = twoRuns([ruling(1), permission(2), ruling(3, "gone"), permission(4, { words: null }), { kind: "standing-ruling-withdrawn", ruling: idOf("ruling", "standing-3"), direction: YES }]);
    const all = done(
      message("ruling-of-run", { number: 1, given: when, words: "keep the old ledger" }), message("permission-of-run", { number: 2, given: when, action: "push-tag", on: "git push origin v1", words: "that tag may go" }),
      message("permission-of-run", { number: 4, given: when, action: "push-tag", on: "git push origin v1", words: "" }),
    );
    for (const _ of ["first", "started again"]) {
      await using claude = inDenver(where, OF_PAYMENTS);
      expect(await answer(claude, "standing_list")).toEqual(all);
    }
  });
  test("they stand in the order of their numbers, whatever each is, and an approval that was given at its time is none of them", async () => {
    const { where } = twoRuns([permission(1), { ...early(9), of: "deploy-web", early: false, number: null }, early(2), ruling(3)]);
    await using claude = inDenver(where, OF_PAYMENTS);
    const [words] = await answer(claude, "standing_list");
    expect(words.split("\n\n").map((line) => line.slice(0, 15))).toEqual(["1. A permission", "2. An approval ", "3. A ruling, gi"]);
  });
  test("of an early approval it says which tasks it covers, and that it covers none once one that waits was added or changed after it", async () => {
    const both = withPlan();
    await using claude = inSession(both.where, OF_PAYMENTS);
    const { id } = await call(claude, "standing_approve-early", { names: ["deploy-db"] });
    await giving(both, id, ["deploy-db"]);
    const line = async (): Promise<string> => (await answer(claude, "standing_list"))[0];
    expect(await line()).toContain("deploy-db. It covers T6 and T8.");
    expect(await line()).not.toContain("asked again");
    planOf(both, [...ROWS.map((row) => row.replace("drop the old tables", "drop all tables")), TASK_ROW("T10", "deploy the second database", "approval:deploy-db")]);
    expect(await line()).toContain("It covers no task now, for T8 and T10 were added or changed after it. The principal is asked again about T6, T8 and T10.");
  });
  test("what the record kept without its number or its words is listed with that said, and is not withdrawn by a number", async () => {
    const { where } = twoRuns([early(1, "deploy-db", { number: null }), permission(1, { words: null })]);
    await using claude = inDenver(where, OF_PAYMENTS);
    const [first, second] = await answer(claude, "standing_list");
    expect(first).toContain("An approval in advance, with no number to withdraw it by until it is asked for again, given 2027-01-15 1:00 AM: deploy-db.");
    expect(first).toContain("1. A permission, given 2027-01-15 1:00 AM: push-tag, done to git push origin v1. The principal's words were not kept.");
    expect(second).toBe(false);
    expect(await answer(claude, "standing_withdraw", { number: 2 })).toEqual(not(ruled("standing-word-is-there-to-withdraw", { number: 2, given: ["1"] })));
  });
  test("where nothing stands it says so, and anyone may ask, of a closed run too, and an agent of its own", async () => {
    const { where, agents: [agent] } = twoRuns([ruling(1), early(2), [at(5), { kind: "run-closed", how: "finished", reason: null }]]);
    await using alone = inDenver(where, ALONE);
    expect(await answer(alone, "standing_list", { run: REFUNDS })).toEqual(done(message("nothing-given-in-advance", { run: REFUNDS })));
    const both = [message("ruling-of-run", { number: 1, given: when, words: "keep the old ledger" }), message("early-approval-of-run", { number: 2, given: when, of: "deploy-db", tasks: [], changed: [] })];
    expect(await answer(alone, "standing_list", { run: PAYMENTS })).toEqual(done(...both));
    await using own = inDenver(where, OF_PAYMENTS);
    const { id } = await before(own, "standing_list", {}, agent);
    expect(await own.send("standing_list", {}, id)).toEqual({ text: both.join("\n\n"), failed: false });
  });
  test("where the call is in no run it says which are open, and a run whose record cannot be read is not one in which nothing stands", async () => {
    const { where } = twoRuns([ruling(1)]);
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "standing_list")).toEqual(not(message("run-not-named", { open: [PAYMENTS, REFUNDS] })));
    writeFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), "\n{}\n");
    expect(await answer(claude, "standing_list", { run: PAYMENTS })).toEqual(not(ruled("run-can-be-read", { run: PAYMENTS, record: "not-read", plan: "read" })));
  });
});

// ---- what is known before the principal is asked

test("what each tool would refuse is said before the principal is asked, who is asked about no such call, and nothing is recorded by it", async () => {
  const { where } = twoRuns([ruling(1)]);
  await using claude = inSession(where, OF_PAYMENTS);
  const told = async (tool: ToolName, given: Arguments): Promise<readonly [string, readonly string[]]> => { const { heard } = await before(claude, tool, given); return [heard.decision, heard.reasons]; };
  for (const [tool, wrong, words, right] of [
    ["standing_rule", { text: "a\nb" }, [ruled("standing-words-are-on-one-line", { words: "a\nb" })], { text: "a" }],
    ["standing_withdraw", { number: 4 }, [ruled("standing-word-is-there-to-withdraw", { number: 4, given: ["1"] })], { number: 1 }],
  ] as const) {
    expect([tool, await told(tool, wrong)]).toEqual([tool, ["refused", words]]);
    expect([tool, (await told(tool, right))[0]]).toEqual([tool, "asked"]);
  }
  const [decision, reasons] = await told("standing_permit", { text: "yes", action: "tea", on: "$X" });
  expect([decision, reasons]).toEqual(["refused", [[ruled("permitted-action-is-listed", { action: "tea", listed: ACTION_TABLE.map(({ name }) => name) }), ruled("permitted-thing-is-one", { on: "$X", because: "filled-in" })].join("\n\n")]]);
  expect((await told("standing_permit", { text: "yes", action: "push-tag", on: "git push origin v1" }))[0]).toBe("asked");
  expect(entriesIn(where, PAYMENTS, "standing-ruling-given", "standing-permission-given", "standing-ruling-withdrawn")).toHaveLength(1);
});
