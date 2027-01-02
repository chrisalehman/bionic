// The tools on the criteria of a run, each from end to end: a call that does its job with the entries it wrote read back, a call each of
// its rules refuses, a call by one who may not make it, and the same call to a core that was started again. Each goes through the stub to
// the plugin as it ships.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import type { FactsByRule } from "../../payload/ts/domain/declared.ts";
import { directionFoundIn } from "../../payload/ts/domain/steps/direction.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { noAsker } from "../../payload/ts/operations/opinions.ts";
import { waive } from "../../payload/ts/operations/tools/criterion.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World } from "../start/planted.ts";
import { git } from "../support/host.ts";
import { committed, withNoCommit } from "../support/run-on-disk.ts";
import { document, type Entry, expectNothingRecorded, headOf, keepInPayments, LIMIT, onDisk, past, reviewed, shows, withPlan, writePlan } from "../support/run-with-criteria.ts";
import { answer, type Answer, answerOf, call, done, entriesIn, expectOnlyTheOrchestrator, message, not, offered, ruled, twice } from "../support/tool-answers.ts";
import { inSession, OF_PAYMENTS, PAYMENTS } from "../support/two-runs.ts";

const SUITE = "tests/pond.test.ts";
const [POND, LAKE] = [`${SUITE} § POND`, `${SUITE} § LAKE`];
const WAIT = shows("AC-2", "measure", "the pond fills → at most 20 s");
const CRITERIA = [shows("AC-1", "live", `\`${POND}\``), WAIT, shows("AC-3", "human", "look at it")];
const ALL = ["AC-1", "AC-2", "AC-3"];
const containing: (text: string) => unknown = expect.stringContaining;
const PROMPT = (of: string) => ({ how: "permission-prompt", call: idOf("tool-call", of) }) as const;

/** The run with these criteria, and a commit that holds two tests of them. */
function atWork(): World {
  const { where } = withPlan({ criteria: CRITERIA });
  committed(where.project, { [SUITE]: 'test("POND", () => {});\ntest("LAKE", () => {});\n' });
  return where;
}
/** What a tool answers, without the offer to have a refusal let through that follows some of them. */
const ask = async (where: World, tool: Parameters<typeof answer>[1], given: Parameters<typeof answer>[2]): Promise<Answer> => { await using claude = inSession(where, OF_PAYMENTS); return offered(await answer(claude, tool, given)).answer; };
/** A reason of blanks is refused by the form of the arguments, before any rule on it is asked. */
const unread = (tool: string, takes: string): Answer => not(message("tool-arguments-unread", { tool, takes: [takes], unread: ["why"] }));
/** A refutation by a review that read everything so far. */
function refuted(where: World, criterion: string): FactsByRule["criterion-stands-refuted-until-answered"] {
  const review = reviewed(where, git(where.project, "rev-list", "--max-parents=0", "HEAD"), past(5), "fail", `${criterion}: refuted, it leaks`);
  return { criterion, review, commit: headOf(where) };
}

// ---- what was measured

describe("criterion prove", () => {
  const RECORD = "record/w/wait.md";
  const measured = (head: string, more: Readonly<Record<string, string>> = {}): readonly string[] =>
    Object.entries({ criterion: "AC-2", head, target: "at most 20 s", measured: "12 s", result: "met", ...more }).map(([name, says]) => `${name}: ${says}`);
  const proved = (where: World, more: Partial<FactsByMessage["criterion-was-proved"]> = {}): Answer =>
    done(message("criterion-was-proved", { criterion: "AC-2", measured: "12 s", target: "at most 20 s", commit: headOf(where), file: onDisk(where, RECORD), isRefuted: false, ...more }));
  const entry = (where: World, commit: string): Extract<Entry, { kind: "evidence-recorded" }> => ({ kind: "evidence-recorded", step: 0, name: "criterion", value: "AC-2", failed: [], commit: idOf("commit", commit), file: onDisk(where, RECORD) });
  const GIVEN = { criterion: "AC-2", record: RECORD };

  test("a measurement at the head shows its criterion, and after the core was started again it does so again", async () => {
    const where = atWork();
    document(where, RECORD, "The pond was filled.", "", ...measured(headOf(where)));
    expect(await twice(where, OF_PAYMENTS, "criterion_prove", GIVEN)).toEqual([proved(where), proved(where)]);
    expect(entriesIn(where, PAYMENTS, "evidence-recorded")).toEqual([entry(where, headOf(where)), entry(where, headOf(where))]);
    expect((await ask(where, "criterion_show", { criterion: "AC-2" }))[0]).toContain("It is met, shown by a measurement");
  }, LIMIT);
  test("one that was made before prose alone was committed counts at its own commit, and one before code does not", async () => {
    const where = atWork();
    const own = headOf(where);
    document(where, RECORD, ...measured(own.slice(0, 9)));
    committed(where.project, { "README.md": "the pond" });
    expect(await ask(where, "criterion_prove", GIVEN)).toEqual(proved(where, { commit: own }));
    committed(where.project, { "a.ts": "the pond" });
    expect(await ask(where, "criterion_prove", GIVEN)).toEqual(not(ruled("evidence-is-of-the-commit-it-is-given-for", { file: onDisk(where, RECORD), commit: own, head: headOf(where) })));
    expect(entriesIn(where, PAYMENTS, "evidence-recorded")).toEqual([entry(where, own)]);
  }, LIMIT);

  type Case = readonly [what: string, given: Readonly<Record<string, string>>, before: (where: World) => void, answers: (where: World) => Answer];
  const write = (...lines: readonly string[]) => (where: World): void => { document(where, RECORD, ...lines); };
  const unshown = (where: World, more: Partial<FactsByRule["measurement-shows-its-criterion"]>): Answer =>
    not(ruled("measurement-shows-its-criterion", { criterion: "AC-2", file: onDisk(where, RECORD), fault: "line-missing", says: "", against: "", ...more }));
  test.each<Case>([
    ["a criterion the run does not have", { criterion: "AC-9", record: RECORD }, () => {}, () => not(ruled("criterion-is-of-the-requirements", { unknown: ["AC-9"], criteria: ALL }))],
    ["a file that is not there", GIVEN, () => {}, () => not(ruled("evidence-file-is-there", { file: RECORD }))],
    ["a link", GIVEN, (where) => { document(where, "record/w/other.md", ...measured(headOf(where))); symlinkSync("other.md", join(where.project, ".bionic/docs", RECORD)); }, () => not(ruled("evidence-file-is-no-link", { file: RECORD }))],
    ["a file outside the folder of records", { criterion: "AC-2", record: "plans/wait.md" }, (where) => { document(where, "record/w/other.md"); document(where, "plans/wait.md", ...measured(headOf(where))); },
      (where) => not(ruled("evidence-file-stands-in-a-record-folder", { file: "plans/wait.md", recordFolders: onDisk(where, "record") }))],
    ["a record that lacks a line", GIVEN, write("criterion: AC-2"), (where) => unshown(where, { says: "head" })],
    ["a measurement that misses its target", GIVEN, (where) => write(...measured(headOf(where), { measured: "30 s", result: "missed" }))(where), (where) => unshown(where, { fault: "target-missed", says: "30 s", against: "at most 20 s" })],
    ["a commit of no branch", GIVEN, write(...measured("0123456789")), (where) => not(
      ruled("evidence-is-of-the-working-branch", { file: onDisk(where, RECORD), commit: "0123456789", head: headOf(where) }), ruled("evidence-is-of-the-commit-it-is-given-for", { file: onDisk(where, RECORD), commit: "0123456789", head: headOf(where) }),
    )],
    ["a working branch that has no commit", GIVEN, (where) => { write(...measured(headOf(where)))(where); writePlan(where, { criteria: CRITERIA, head: { "working-branch": "gone" } }); }, () => not(ruled("working-branch-has-a-commit", { branch: "gone" }))],
  ])("nothing is recorded from %s", async (_, given, before, answers) => {
    const where = atWork();
    before(where);
    expect(await ask(where, "criterion_prove", given)).toEqual(answers(where));
    expect(entriesIn(where, PAYMENTS, "evidence-recorded")).toEqual([]);
  }, LIMIT);
  test("no measurement answers a review that refuted the criterion", async () => {
    const where = atWork();
    const facts = refuted(where, "AC-2");
    document(where, RECORD, ...measured(headOf(where)));
    expect(await ask(where, "criterion_prove", GIVEN)).toEqual(not(ruled("criterion-stands-refuted-until-answered", facts)));
    expect(entriesIn(where, PAYMENTS, "evidence-recorded")).toEqual([]);
  }, LIMIT);
  test("where git says nothing the tool says so and records nothing, and so it is where the record cannot be written or the run is over", async () => {
    const where = atWork();
    document(where, RECORD, ...measured(headOf(where)));
    const empty = atWork();
    document(empty, RECORD, ...measured(headOf(empty)));
    withNoCommit(empty);
    expect(await ask(empty, "criterion_prove", GIVEN)).toEqual(not(ruled("working-branch-has-a-commit", { branch: "main" })));
    const named = join(where.project, ".git/HEAD");
    const held = readFileSync(named);
    writeFileSync(named, "no branch");
    const [words, failed] = await ask(where, "criterion_prove", GIVEN);
    expect([failed, words.includes("git refused: "), words.includes("nothing was done")]).toEqual([true, true, true]);
    writeFileSync(named, held);
    await expectNothingRecorded(where, { tool: "criterion_prove", given: GIVEN, notRecorded: "bionic: it could not be made sure that the proof of AC-2" });
  }, LIMIT);
  test("it is the orchestrator's alone", async () => expectOnlyTheOrchestrator(withPlan(), "criterion_prove", GIVEN), LIMIT);
});

// ---- the test that shows it

describe("criterion set-test", () => {
  const GIVEN = { criterion: "AC-1", test: LAKE, why: "POND fills the wrong one" };
  const changed = (where: World) => entriesIn(where, PAYMENTS, "criterion-test-changed");
  const set = (to: string, isTheDesigns: boolean): Answer => done(message("criterion-test-was-set", { criterion: "AC-1", from: POND, to, isTheDesigns, isRefuted: false }));

  test("the test is corrected by the principal's yes and waits to be confirmed, and the design's own takes that back", async () => {
    const where = atWork();
    expect(await twice(where, OF_PAYMENTS, "criterion_set-test", GIVEN)).toEqual([set(LAKE, false), set(LAKE, false)]);
    expect((await ask(where, "criterion_show", { criterion: "AC-1" }))[0]).toContain(`Its test was corrected to ${LAKE}. Until the evidence review confirms that`);
    await using claude = inSession(where, OF_PAYMENTS);
    const back = await call(claude, "criterion_set-test", { ...GIVEN, test: POND, why: "it was right" });
    expect(answerOf(back)).toEqual(set(POND, true));
    const entries = changed(where);
    expect(entries).toMatchObject([
      { kind: "criterion-test-changed", criterion: "AC-1", from: POND, to: LAKE, why: GIVEN.why, direction: { how: "permission-prompt" } },
      { kind: "criterion-test-changed", criterion: "AC-1", from: POND, to: LAKE, why: GIVEN.why, direction: { how: "permission-prompt" } },
      { kind: "criterion-test-changed", criterion: "AC-1", from: POND, to: POND, why: "it was right", direction: PROMPT(back.id) },
    ]);
  }, LIMIT);
  test("with the principal's no nothing is recorded", async () => {
    const where = atWork();
    await using claude = inSession(where, OF_PAYMENTS);
    await call(claude, "criterion_set-test", GIVEN, "person-no");
    expect(changed(where)).toEqual([]);
  }, LIMIT);
  test.each<readonly [what: string, given: Readonly<Record<string, string>>, answers: (where: World) => Answer]>([
    ["a criterion the run does not have", { ...GIVEN, criterion: "AC-9" }, () => not(ruled("criterion-is-of-the-requirements", { unknown: ["AC-9"], criteria: ALL }))],
    ["no reason", { ...GIVEN, why: " " }, () => unread("criterion_set-test", "criterion, test, why")],
    ["one that a person looks at", { ...GIVEN, criterion: "AC-3" }, () => not(ruled("corrected-criterion-names-a-test", { criterion: "AC-3", tier: "human" }))],
    ["words that name no file", { ...GIVEN, test: "pond § LAKE" }, () => not(ruled("correction-names-a-test", { criterion: "AC-1", missing: "file" }))],
    ["words that name no title", { ...GIVEN, test: `${SUITE} § , as it was` }, () => not(ruled("correction-names-a-test", { criterion: "AC-1", missing: "title" }))],
    ["the test it has", { ...GIVEN, test: POND }, () => not(ruled("correction-names-another-test", { criterion: "AC-1", file: SUITE, title: "POND" }))],
    ["a test its file does not hold", { ...GIVEN, test: `${SUITE} § SEA` }, (where) => not(ruled("corrected-test-is-at-the-working-head", { criterion: "AC-1", file: SUITE, title: "SEA", head: headOf(where) }))],
    ["a file that is not there", { ...GIVEN, test: "tests/sea.test.ts § SEA" }, (where) => not(ruled("corrected-test-is-at-the-working-head", { criterion: "AC-1", file: "tests/sea.test.ts", title: "SEA", head: headOf(where) }))],
  ])("nothing is corrected for %s", async (_, given, answers) => {
    const where = atWork();
    expect(await ask(where, "criterion_set-test", given)).toEqual(answers(where));
    expect(changed(where)).toEqual([]);
  }, LIMIT);
  test("a test file that is there and cannot be read is no test that is missing", async () => {
    const where = atWork();
    const kept = git(where.project, "rev-parse", `HEAD:${SUITE}`);
    const at = join(where.project, ".git/objects", kept.slice(0, 2), kept.slice(2));
    chmodSync(at, 0o644);
    writeFileSync(at, "spoiled");
    const [words, failed] = await ask(where, "criterion_set-test", GIVEN);
    expect([failed, words.includes("could not be read: git refused: ")]).toEqual([true, true]);
    expect(changed(where)).toEqual([]);
  }, LIMIT);
  test("the test of a criterion that a review refuted stays, and so does one where the working branch has no commit", async () => {
    const where = atWork();
    const facts = refuted(where, "AC-1");
    expect(await ask(where, "criterion_set-test", GIVEN)).toEqual(not(ruled("criterion-stands-refuted-until-answered", facts)));
    const other = atWork();
    writePlan(other, { criteria: CRITERIA, head: { "working-branch": "gone" } });
    expect(await ask(other, "criterion_set-test", GIVEN)).toEqual(not(ruled("corrected-test-is-at-the-working-head", { criterion: "AC-1", file: SUITE, title: "LAKE", head: "" })));
    expect([...changed(where), ...changed(other)]).toEqual([]);
  }, LIMIT);
  test("nothing is recorded where the record cannot be written or the run is over", async () =>
    expectNothingRecorded(atWork(), { tool: "criterion_set-test", given: GIVEN, notRecorded: "bionic: it could not be made sure that the test of AC-1" }), LIMIT);
  test("it is the orchestrator's alone", async () => expectOnlyTheOrchestrator(withPlan(), "criterion_set-test", GIVEN), LIMIT);
});

// ---- one that goes unmet

describe("criterion waive", () => {
  const GIVEN = { criterion: "AC-1", why: "not this year" };
  const waived = (where: World, questions: readonly string[] = []): Answer => done(message("criterion-was-waived", { criterion: "AC-1", why: GIVEN.why, commit: headOf(where), questions }));
  const waivers = (where: World) => entriesIn(where, PAYMENTS, "waiver-given");
  const asked = (question: string, about: Extract<Entry, { kind: "open-question-asked" }>["about"]): Entry => ({ kind: "open-question-asked", question: idOf("open-question", question), words: "May it?", about });

  test("the principal lets a criterion go at the head, and the questions that waited for it are closed", async () => {
    const where = atWork();
    keepInPayments(where, past(1), asked("may-go", { is: "waiver", of: "AC-1" }), asked("is-it-met", { is: "criterion", criterion: "AC-1" }), asked("another", { is: "waiver", of: "AC-2" }), asked("no-matter", null));
    expect(await twice(where, OF_PAYMENTS, "criterion_waive", GIVEN)).toEqual([waived(where, ["may-go", "is-it-met"]), waived(where)]);
    const [waiver, ...more] = waivers(where);
    expect(waiver).toMatchObject({ kind: "waiver-given", of: "AC-1", commit: headOf(where), reason: GIVEN.why, direction: { how: "permission-prompt" } });
    expect(more).toHaveLength(1);
    expect(entriesIn(where, PAYMENTS, "open-question-closed")).toEqual(["may-go", "is-it-met"].map((question) => ({ kind: "open-question-closed", question: idOf("open-question", question), how: "answered", reason: GIVEN.why, direction: waiver?.direction ?? null })));
    expect((await ask(where, "criterion_show", { criterion: "AC-1" }))[0]).toContain("The principal lets it go unmet");
  }, LIMIT);
  test("a question that could not be closed is told of, and the waiver stands", async () => {
    const where = atWork();
    keepInPayments(where, past(1), asked("may-go", { is: "waiver", of: "AC-1" }));
    // No call through Claude Code can be given up between two entries, so this one is made on the operation itself.
    const given = new AbortController();
    const stopping = { ...clock, now: () => { if (waivers(where).length > 0) given.abort(); return past(2); } };
    const caller = { session: idOf("session", OF_PAYMENTS), agent: null, run: idOf("run", PAYMENTS) };
    const own = idOf("tool-call", "toolu_waive");
    const direction = directionFoundIn({ how: "permission-prompt", call: own, answer: { is: "question", question: "May it?", moves: null } });
    const { did, says } = await waive("AC-1", GIVEN.why, { clock: stopping, store: await storeOf(where), over: given.signal, folder: where.project, call: own, caller, asked: null, direction, opened: [], ask: noAsker });
    expect(did).toBe(true);
    expect(says).toMatchObject([
      { message: "criterion-was-waived", facts: { criterion: "AC-1", why: GIVEN.why, commit: headOf(where), questions: [] } },
      { message: "question-not-closed", facts: { question: "may-go", fault: containing("no longer wanted") } },
    ]);
    expect([waivers(where).length, entriesIn(where, PAYMENTS, "open-question-closed")]).toEqual([1, []]);
  }, LIMIT);
  test.each<readonly [what: string, given: Readonly<Record<string, string>>, answers: (where: World) => Answer]>([
    ["one the run does not have", { ...GIVEN, criterion: "AC-9" }, () => not(ruled("criterion-is-of-the-requirements", { unknown: ["AC-9"], criteria: ALL }))],
    ["one without a reason", { ...GIVEN, why: " " }, () => unread("criterion_waive", "criterion, why")],
  ])("%s is not waived", async (_, given, answers) => {
    const where = atWork();
    expect(await ask(where, "criterion_waive", given)).toEqual(answers(where));
    expect(waivers(where)).toEqual([]);
  }, LIMIT);
  test("one that a review refuted is not waived, and none is where the working branch has no commit", async () => {
    const where = atWork();
    const facts = refuted(where, "AC-1");
    expect(await ask(where, "criterion_waive", GIVEN)).toEqual(not(ruled("criterion-stands-refuted-until-answered", facts)));
    const other = atWork();
    writePlan(other, { criteria: CRITERIA, head: { "working-branch": "gone" } });
    expect(await ask(other, "criterion_waive", GIVEN)).toEqual(not(ruled("working-branch-has-a-commit", { branch: "gone" })));
    expect([...waivers(where), ...waivers(other)]).toEqual([]);
  }, LIMIT);
  test("nothing is recorded where the record cannot be written or the run is over", async () =>
    expectNothingRecorded(atWork(), { tool: "criterion_waive", given: GIVEN, notRecorded: "bionic: it could not be made sure that the waiver of AC-1" }), LIMIT);
  test("it is the orchestrator's alone", async () => expectOnlyTheOrchestrator(withPlan(), "criterion_waive", GIVEN), LIMIT);
});

// ---- what comes before the principal's yes

test("the principal is asked for no yes that the tool would then refuse, and for one that it would take", async () => {
  const where = atWork();
  await using claude = inSession(where, OF_PAYMENTS);
  const unknown = ruled("criterion-is-of-the-requirements", { unknown: ["AC-9"], criteria: ALL });
  for (const [tool, given] of [["criterion_set-test", { criterion: "AC-1", test: LAKE, why: "the wrong one" }], ["criterion_waive", { criterion: "AC-1", why: "not this year" }]] as const) {
    const [refused, asked] = [await call(claude, tool, { ...given, criterion: "AC-9" }), await call(claude, tool, given, "person-no")];
    expect([tool, refused.before.decision, refused.before.reasons, refused.ran]).toEqual([tool, "refused", [unknown], false]);
    expect([tool, asked.before.decision, asked.ran]).toEqual([tool, "asked", false]);
  }
}, LIMIT);

// ---- where it stands

describe("criterion show", () => {
  type Shown = FactsByMessage["criterion-of-run"];
  const shown = (more: Partial<Shown>): Answer =>
    done(message("criterion-of-run", { criterion: "AC-1", tier: "live", shows: `\`${POND}\``, is: "not-shown", by: "", file: "", commit: "", why: "", test: POND, from: "design", review: "", ...more }));
  const ofAC1 = { criterion: "AC-1" };

  test("it says what the criterion is, where it stands and what shows it, and after the core was started again the same", async () => {
    const where = atWork();
    expect(await twice(where, OF_PAYMENTS, "criterion_show", ofAC1)).toEqual([shown({}), shown({})]);
    expect(await ask(where, "criterion_show", { criterion: "AC-2" })).toEqual(shown({ criterion: "AC-2", tier: "measured", shows: "the pond fills → at most 20 s", test: "" }));
    const [file, commit] = [onDisk(where, "record/w/walk.md"), headOf(where)];
    const walk = { kind: "walk-recorded", criteria: ["AC-1"], environments: [], commit, file } as const;
    keepInPayments(where, past(1), { ...walk, passed: false });
    expect(await ask(where, "criterion_show", ofAC1)).toEqual(shown({ is: "failed", by: "walk", file, commit }));
    keepInPayments(where, past(2), { ...walk, passed: true });
    expect(await ask(where, "criterion_show", ofAC1)).toEqual(shown({ is: "shown", by: "walk", file, commit }));
    const { review } = refuted(where, "AC-1");
    expect(await ask(where, "criterion_show", ofAC1)).toEqual(shown({ is: "refuted", by: "review", file: review, commit, review: "refuted" }));
    keepInPayments(where, past(9), { kind: "waiver-given", of: "AC-1", commit, reason: "not this year", direction: PROMPT("toolu_w") });
    expect(await ask(where, "criterion_show", ofAC1)).toEqual(shown({ is: "waived", commit, why: "not this year", review: "refuted" }));
  }, LIMIT);
  test("a corrected test counts once the evidence review confirmed the criterion by it", async () => {
    const where = atWork();
    const first = git(where.project, "rev-list", "--max-parents=0", "HEAD");
    keepInPayments(where, past(1), { kind: "criterion-test-changed", criterion: "AC-1", from: POND, to: LAKE, why: "the wrong one", direction: PROMPT("toolu_c") });
    expect(await ask(where, "criterion_show", ofAC1)).toEqual(shown({ test: LAKE, from: "nowhere" }));
    reviewed(where, first, past(2), "pass", `AC-1: confirmed, by ${LAKE}`);
    expect(await ask(where, "criterion_show", ofAC1)).toEqual(shown({ test: LAKE, from: "correction", review: "confirmed" }));
  }, LIMIT);
  test("anyone may ask, also about a closed run by its name, and one the run does not have is said to be none", async () => {
    const { where, agents: [agent] } = withPlan({ criteria: CRITERIA });
    expect(await ask(where, "criterion_show", { criterion: "AC-9" })).toEqual(not(ruled("criterion-is-of-the-requirements", { unknown: ["AC-9"], criteria: ALL })));
    keepInPayments(where, past(3), { kind: "run-closed", how: "finished", reason: null });
    expect(agent).toBeDefined();
    expect(await ask(where, "criterion_show", { ...ofAC1, run: PAYMENTS })).toEqual(shown({}));
    const [words, failed] = await ask(where, "criterion_show", { ...ofAC1, run: "no-such-run" });
    expect([failed, words.includes("no-such-run")]).toEqual([true, true]);
  }, LIMIT);
});
