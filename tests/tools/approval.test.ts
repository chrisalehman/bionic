// The tools on approvals, each from end to end: a call that does its job with the entries it wrote read back, a call each of its rules
// refuses, a call by one who may not make it, and the same call to a core that was started again. Each goes through the stub to the plugin
// as it ships.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { readPlan, soundOf } from "../../payload/ts/domain/plan/reader.ts";
import { tasksWaitingFor, textOfTask } from "../../payload/ts/domain/steps/approvals.ts";
import { documentCopy } from "../../payload/ts/formats/claims/document-copy.ts";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { questionInWords } from "../../payload/ts/messages/second-opinion.ts";
import { documentOf } from "../../payload/ts/operations/plan-written.ts";
import type { ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import { WITH_BUN, type World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { AGREES, modelStandIn, objecting } from "../support/model-stand-in.ts";
import { keptAt } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, digestAt, keepInRun, planAt, put, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import { CONFIGURATION, configurationAt, DESIGN, designAt, fileAt, headOf, inRun, planText, REQUIREMENTS, requirementsAt, runToApprove, SESSION, TASKS } from "../support/run-to-approve.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { type Answer, answer, answerOf, atPrompt, call, done, type Entry, expectOnlyTheOrchestrator, message, not, type Of, offered, ruled } from "../support/tool-answers.ts";
import { ALONE, before, inSession, twoRuns } from "../support/two-runs.ts";

const LIMIT = 60_000;
const session = (where: World): ClaudeCode => inSession(where, SESSION);

type Document = keyof typeof fileAt;
const filesOf = (where: World, of: Document): readonly string[] => (of === "step0" ? [configurationAt(where), planAt(where)] : [fileAt[of](where)]);
/** The two texts of the question for a document, as they are to stand in front of the principal. */
const textsOf = (where: World, of: Document, amends = false) => ({ sentence: ruled("approval-is-asked", { of, amends, documents: filesOf(where, of) }), replyLine: `Reply **approve ${of}**, or say what to change.` });
/** What every answer ends on that puts a question. */
function isPut(where: World, of: Document, amends = false): string {
  const { sentence, replyLine } = textsOf(where, of, amends);
  return [message("question-to-show", {}), sentence, replyLine].join("\n\n");
}
const ask = (claude: ClaudeCode, name: string, more: Arguments = {}) => answer(claude, "approval_request", { name, ...more });
const record = (claude: ClaudeCode, name: string, more: Arguments = {}) => call(claude, "approval_record", { name, ...more });
/** Puts a document to the principal, who says yes to it at the prompt. */
async function approve(claude: ClaudeCode, name: string): Promise<void> {
  expect((await ask(claude, name))[1]).toBe(false);
  expect(answerOf(await record(claude, name))[1]).toBe(false);
}
/** A call the event before it refuses, so that the principal is asked nothing. */
async function expectRefusedBefore(claude: ClaudeCode, tool: ToolName, given: Arguments, ...reasons: readonly string[]): Promise<void> {
  const came = await call(claude, tool, given);
  expect([came.before.decision, came.before.reasons, came.ran]).toEqual(["refused", [...reasons], false]);
}

// ---- one is asked for

describe("approval request", () => {
  test("each document is put with what the principal needs to know of it, and the reply that waits holds the two texts as the answer printed them", async () => {
    for (const [of, told] of [
      ["step0", ["- scale: task", "Goal: A pond that holds water."]], ["step1", ["REQ-1 — It is deep (asked by the owner)"]], ["step2", ["- Dig it by hand (D1; REQ-1).", "AC-1.2: human"]],
      ["plan", ["T1 (step 4, build, 30 min, for REQ-1)", "2 tasks, 50 minutes of work in all, 2 criteria."]],
    ] as const) {
      const where = runToApprove();
      await using claude = session(where);
      const [words, failed] = await ask(claude, of);
      expect([of, failed, words.endsWith(isPut(where, of)), told.filter((one) => !words.includes(one))]).toEqual([of, false, true, []]);
      const [waiting] = inRun(where, "reply-awaited");
      const { sentence, replyLine } = textsOf(where, of);
      expect(waiting).toMatchObject({ sentence, replyLine, replies: [`approve ${of}`] });
      const lines = words.split("\n");
      expect([...sentence.split("\n"), replyLine].filter((one) => !lines.includes(one))).toEqual([]);
      if (of !== "step0") expect(String(waiting?.digest)).toBe(String(digestAt(fileAt[of](where))));
      expect(inRun(where, "open-question-asked")).toMatchObject([{ question: `approval-${of}`, about: { is: "approval", approval: of, changes: null } }]);
      expect(inRun(where, "approval-given")).toEqual([]);
    }
  }, LIMIT);
  test("put again to a core that was started again it is the same question, and the earlier steps' questions are closed by the later one", async () => {
    const where = runToApprove();
    const once = async (name: string): Promise<Answer> => { await using claude = session(where); return await ask(claude, name); };
    expect(await once("step1")).toEqual(await once("step1"));
    expect([inRun(where, "reply-awaited").length, inRun(where, "open-question-closed").length]).toEqual([2, 0]);
    await once("step2");
    expect(inRun(where, "open-question-closed")).toEqual([{ kind: "open-question-closed", question: idOf("open-question", "approval-step1"), how: "answered", reason: null, direction: null }]);
  }, LIMIT);
  test("a second opinion is asked for a design, and where nobody can be asked it is told and the design goes on", async () => {
    const where = runToApprove();
    await using claude = session(where);
    const [words] = await ask(claude, "step2");
    expect([words.includes("No second opinion on the design was given"), words.includes("No second opinion was asked")]).toEqual([true, false]);
    expect(inRun(where, "opinion-asked", "opinion-given")).toMatchObject([{ question: "design", documents: [digestAt(designAt(where)), digestAt(requirementsAt(where))] }, { result: "no-answer" }]);
  }, LIMIT);

  const judged = (where: World, result: "objects" | "agrees"): void => keepInRun(where, at(2), [
    { kind: "opinion-asked", opinion: idOf("opinion", "o1"), question: "design", documents: [digestAt(designAt(where)), digestAt(requirementsAt(where))] },
    { kind: "opinion-given", opinion: idOf("opinion", "o1"), result, reason: "It will leak.", stands: null, file: null },
  ]);
  test("a design a second opinion objects to is not put, until the objection is answered by a reason to keep it", async () => {
    const where = runToApprove();
    judged(where, "objects");
    await using claude = session(where);
    const [refused, failed] = await ask(claude, "step2");
    expect([failed, refused.includes("It will leak."), inRun(where, "reply-awaited", "opinion-kept")]).toEqual([true, true, []]);
    const [words, failedThen] = await ask(claude, "step2", { keepDesign: "The clay holds." });
    expect([failedThen, words.endsWith(isPut(where, "step2")), words.includes("The reason to keep it: The clay holds.")]).toEqual([false, true, true]);
    expect(inRun(where, "opinion-kept")).toEqual([{ kind: "opinion-kept", opinion: idOf("opinion", "o1"), reason: "The clay holds." }]);
  }, LIMIT);
  test("a fresh model is asked about the design, the file it points to and the requirements, where the code stands, and about the change alone once they were changed", async () => {
    const where = runToApprove();
    const DEEPER = "The clay is a hand deep.\n";
    const deeper = join(where.project, "docs/deeper.md");
    put(deeper, DEEPER);
    put(designAt(where), DESIGN.replace("scale: task", "scale: task\ndesign: docs/deeper.md"));
    const [objects, agrees] = [modelStandIn(objecting("It will leak.")), modelStandIn(AGREES)];
    const asking = (bin: string): ClaudeCode => inSession(where, SESSION, { env: { PATH: `${bin}:${WITH_BUN}` } });
    const textOf = (at: string): string => readFileSync(at, "utf8");
    const design = { of: "design", code: null, requirements: REQUIREMENTS } as const;
    const whole = `${textOf(designAt(where))}\n${DEEPER}`;
    {
      await using claude = asking(objects.bin);
      const [words, failed] = await ask(claude, "step2");
      expect([failed, words.includes("It will leak.")]).toEqual([true, true]);
    }
    expect(objects.asked().map(({ question, holds }) => ({ question, holds: holds.toSorted() }))).toEqual([{ question: questionInWords({ ...design, design: whole, change: null }, () => "").raw, holds: [".git", ".gitignore"] }]);
    for (const at of [designAt(where), deeper, requirementsAt(where)]) expect(textOf(keptAt(where, documentCopy.place, { digest: digestAt(at) }))).toBe(textOf(at));

    put(deeper, "The clay is two hands deep.\n");
    await using claude = asking(agrees.bin);
    expect((await ask(claude, "step2"))[1]).toBe(false);
    const [asked] = agrees.asked();
    expect([agrees.asked().length, asked?.question.includes("<open>\nIt will leak.\n</open>")]).toEqual([1, true]);
    const changed = /<change>\n([^]*?)\n<\/change>/.exec(asked?.question ?? "")?.[1] ?? "";
    expect(changed.split("\n").filter((line) => /^[-+]/.test(line))).toEqual(["-The clay is a hand deep.", "+The clay is two hands deep."]);
  }, LIMIT);
  test("a design is kept over an objection only, and an opinion that stands on the same text is not asked again", async () => {
    const where = runToApprove();
    judged(where, "agrees");
    await using claude = session(where);
    const [words, failed] = await ask(claude, "step2", { keepDesign: "The clay holds." });
    expect([failed, words.length > 0, inRun(where, "reply-awaited", "opinion-kept")]).toEqual([true, true, []]);
    expect((await ask(claude, "step2"))[0]).toContain("The second opinion on it agrees.");
    expect(inRun(where, "opinion-asked")).toHaveLength(1);
  }, LIMIT);

  test("a document with faults is refused with each fault in its words, nothing is put, and the principal may let it through", async () => {
    const where = runToApprove();
    put(requirementsAt(where), REQUIREMENTS.replace("provenance: asked by the owner\n", ""));
    await using claude = session(where);
    const { answer: said, rule } = offered(await ask(claude, "step1"));
    expect(said).toEqual(not(ruled("document-is-sound-before-it-is-approved", { of: "step1", faults: [ruled("requirement-says-where-it-comes-from", { requirements: ["REQ-1"] })] })));
    expect([rule, inRun(where, "reply-awaited", "open-question-asked")]).toEqual(["document-is-sound-before-it-is-approved", []]);
  }, LIMIT);
  test("the checks of each of the other documents are asked too", async () => {
    const plan = (more: Parameters<typeof planText>[1] = {}): string => planText("0".repeat(40), more);
    for (const [of, text, fault] of [
      ["step0", plan().replace("architecture: exempt\n", ""), "architecture"], ["step2", DESIGN.replace(" (D1; REQ-1)", ""), "Dig it by hand"],
      ["step2", DESIGN.replace("`tests/pond.test.ts` new §", "`tests/pond.test.ts` §"), "tests/pond.test.ts"], ["plan", plan().replace("fix-forecast: 2\n", ""), "fix-forecast"],
      ["plan", plan({ tasks: [...TASKS, "| T3 | 4 | digging | More | - | 5 | - | b.ts | - |"] }), "T3"],
    ] as const) {
      const where = runToApprove();
      put(of === "step0" ? planAt(where) : fileAt[of](where), text);
      await using claude = session(where);
      const { answer: [words, failed], rule } = offered(await ask(claude, of));
      expect([of, fault, failed, rule, words.includes(fault)]).toEqual([of, fault, true, "document-is-sound-before-it-is-approved", true]);
    }
  }, LIMIT);
  test("a page that is not there is named, and nothing is asked", async () => {
    const where = runToApprove();
    put(planAt(where), planText(headOf(where)).replace("docs/requirements.md", "docs/gone.md"));
    await using claude = session(where);
    expect(await ask(claude, "step1")).toEqual(not(message("page-not-there", { of: "step1", files: [`${where.project}/docs/gone.md`] })));
    expect(inRun(where, "reply-awaited")).toEqual([]);
  }, LIMIT);
  test("what stands approved is not asked again, and neither is what a step waited for that the run is past", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await approve(claude, "step1");
    expect(await ask(claude, "step1")).toEqual(done(ruled("approval-stands-already", { of: "step1" })));
    expect(inRun(where, "reply-awaited")).toHaveLength(1);
    const past = runToApprove([{ kind: "step-taken", step: 4 }]);
    await using later = session(past);
    expect(await ask(later, "step2")).toEqual(done(message("approval-not-asked", { of: "step2", step: 4 })));
    expect(inRun(past, "reply-awaited")).toEqual([]);
  }, LIMIT);

  test("a page that changed after its approval is put as a change, with the lines that changed since", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await approve(claude, "step1");
    put(requirementsAt(where), REQUIREMENTS.replace("two metres", "three metres"));
    const [words, failed] = await ask(claude, "step1");
    expect([failed, words.endsWith(isPut(where, "step1", true)), words.includes("-- AC-1.1 It is two metres deep."), words.includes("+- AC-1.1 It is three metres deep.")]).toEqual([false, true, true, true]);
    expect(inRun(where, "open-question-asked").at(-1)?.about).toEqual({ is: "approval", approval: "step1", changes: "requirements" });
  }, LIMIT);
  test("a plan that changed after its approval is put only as a change with its reason, which shows what of the tasks is other", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await approve(claude, "plan");
    put(planAt(where), planText(headOf(where), { tasks: [...TASKS, "| T3 | 8 | doc | Write more | - | 5 | REQ-1 | more.md | - |"] }));
    expect(offered(await ask(claude, "plan")).answer).toEqual(not(ruled("changed-plan-is-approved-as-an-amendment", { changed: 2 })));
    const [words, failed] = await ask(claude, "plan", { amend: true, why: "The owner wants a guide." });
    expect([failed, words.endsWith(isPut(where, "plan", true)), words.includes("Tasks added:\n- T3"), words.includes("The reason for the change: The owner wants a guide.")]).toEqual([false, true, true, true]);
    expect(inRun(where, "plan-changed")).toEqual([{ kind: "plan-changed", digest: digestAt(planAt(where)), reason: "The owner wants a guide." }]);
    expect(answerOf(await record(claude, "plan"))).toEqual(done(message("approval-was-given", { of: "plan", commit: headOf(where), amends: true })));
    expect(inRun(where, "approval-given").at(-1)).toMatchObject({ of: "plan", documents: [digestAt(planAt(where))] });
  }, LIMIT);
  test("a change is of an approved plan that is other than it was, and moves no limit", async () => {
    const change = { amend: true, why: "More." };
    const where = runToApprove();
    await using claude = session(where);
    expect((await ask(claude, "plan", change))[1]).toBe(true);
    await approve(claude, "plan");
    expect((await ask(claude, "plan", change))[1]).toBe(true);
    put(planAt(where), planText(headOf(where)).replace("overrun-code: 50", "overrun-code: 500"));
    const [words, failed] = await ask(claude, "plan", change);
    expect([failed, words.includes(ruled("amendment-moves-no-limit", { raisable: ["code"], fixed: [] }))]).toEqual([true, true]);
    expect([inRun(where, "plan-changed").length, inRun(where, "reply-awaited").length]).toEqual([0, 1]);
  }, LIMIT);

  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "approval_request", { name: "step1" }), LIMIT);
});

// ---- one is recorded, or taken back

describe("approval record", () => {
  const nothingPut = (of: string): string => ruled("approval-answers-a-request", { of });
  const asked = (of: string): Entry => ({ kind: "open-question-asked", question: idOf("open-question", `approval-${of}`), words: of, about: { is: "approval", approval: of, changes: null } });

  test("the principal's yes is recorded with the text it is of and the commit, its question is closed, and without their yes nothing is", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await ask(claude, "step2");
    const no = await call(claude, "approval_record", { name: "step2" }, "person-no");
    expect([no.before.decision, no.ran, inRun(where, "approval-given")]).toEqual(["asked", false, []]);
    const yes = await record(claude, "step2");
    expect(answerOf(yes)).toEqual(done(message("approval-was-given", { of: "step2", commit: headOf(where), amends: false })));
    expect(inRun(where, "approval-given", "open-question-closed")).toEqual([
      { kind: "approval-given", of: "step2", documents: [digestAt(designAt(where))], commit: headOf(where), early: false, number: null, direction: atPrompt(yes.id) },
      { kind: "open-question-closed", question: idOf("open-question", "approval-step2"), how: "answered", reason: null, direction: atPrompt(yes.id) },
    ]);
  }, LIMIT);
  test("the same call to a core that was started again says that the approval stands, and records nothing", async () => {
    const where = runToApprove();
    const once = async (): Promise<Answer> => { await using claude = session(where); return answerOf(await record(claude, "step1")); };
    {
      await using claude = session(where);
      await ask(claude, "step1");
    }
    expect(await once()).toEqual(done(message("approval-was-given", { of: "step1", commit: headOf(where), amends: false })));
    const stands = done(ruled("approval-stands-already", { of: "step1" }));
    expect([await once(), await once()]).toEqual([stands, stands]);
    expect(inRun(where, "approval-given")).toHaveLength(1);
  }, LIMIT);
  test("a yes to the plan answers what was asked of the steps before it", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await ask(claude, "plan");
    keepInRun(where, at(2), [asked("step1"), asked("step2")]);
    await record(claude, "plan");
    expect(inRun(where, "open-question-closed").map(({ question }) => String(question)).toSorted()).toEqual(["approval-plan", "approval-step1", "approval-step2"]);
  }, LIMIT);
  test("what was never put is refused before the principal is asked, and so is what changed since it was put", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await expectRefusedBefore(claude, "approval_record", { name: "step1" }, nothingPut("step1"));
    await ask(claude, "step1");
    put(requirementsAt(where), `${REQUIREMENTS}More.\n`);
    await expectRefusedBefore(claude, "approval_record", { name: "step1" }, ruled("approval-is-of-what-was-put", { of: "step1" }));
    expect(inRun(where, "approval-given")).toEqual([]);
  }, LIMIT);

  test("an approval a task waits for is given by its name, once at a commit, and under no name that nothing waits for", async () => {
    const where = runToApprove();
    await using claude = session(where);
    const yes = await record(claude, "deploy-window");
    expect(answerOf(yes)).toEqual(done(message("approval-was-given", { of: "deploy-window", commit: headOf(where), amends: false })));
    expect(inRun(where, "approval-given")).toEqual([{ kind: "approval-given", of: "deploy-window", documents: [], commit: headOf(where), early: false, number: null, direction: atPrompt(yes.id) }]);
    await expectRefusedBefore(claude, "approval_record", { name: "deploy-window" }, ruled("approval-is-given-once-at-a-commit", { of: "deploy-window", head: headOf(where) }));
    await expectRefusedBefore(claude, "approval_record", { name: "deploy" }, ruled("approval-is-waited-for", { of: "deploy", waitedFor: ["deploy-window"] }));
    committed(where.project, { "guide.md": "dig\n" });
    expect(answerOf(await record(claude, "deploy-window"))).toEqual(done(message("approval-was-given", { of: "deploy-window", commit: headOf(where), amends: false })));
  }, LIMIT);
  test("the principal confirms what a person is to see, and not what a test shows", async () => {
    const where = runToApprove();
    await using claude = session(where);
    expect(answerOf(await record(claude, "AC-1.2"))[1]).toBe(false);
    await expectRefusedBefore(claude, "approval_record", { name: "AC-1.1" }, ruled("principal-confirms-what-a-person-sees", { criterion: "AC-1.1", tier: "unit" }));
  }, LIMIT);
  test("a release is approved only where it was put", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await expectRefusedBefore(claude, "approval_record", { name: "release" }, nothingPut("release"));
  }, LIMIT);

  test("one that was given is taken back on the principal's word, and what was not given is not", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await expectRefusedBefore(claude, "approval_record", { name: "step1", undo: true }, ruled("approval-stands-to-be-taken-back", { of: "step1", standing: [] }));
    await approve(claude, "step1");
    await expectRefusedBefore(claude, "approval_record", { name: "step2", undo: true }, ruled("approval-stands-to-be-taken-back", { of: "step2", standing: ["step1"] }));
    const yes = await record(claude, "step1", { undo: true });
    expect([yes.before.decision, answerOf(yes)]).toEqual(["asked", done(message("approval-was-taken-back", { of: "step1" }))]);
    expect(inRun(where, "approval-withdrawn")).toEqual([{ kind: "approval-withdrawn", of: "step1", early: false, direction: atPrompt(yes.id) }]);
    expect((await answer(claude, "approval_show", { name: "step1" }))[0]).toStartWith("The principal did not approve the requirements.");
  }, LIMIT);
  test("one that was given in advance is not taken back as if it were given for the thing itself", async () => {
    const early: Of<"approval-given"> = { kind: "approval-given", of: "deploy-window", documents: [digestOf("T2")], commit: null, early: true, number: idOf("early-approval", "standing-1"), direction: atPrompt("toolu_0") };
    const where = runToApprove([early]);
    await using claude = session(where);
    await expectRefusedBefore(claude, "approval_record", { name: "deploy-window", undo: true }, ruled("approval-stands-to-be-taken-back", { of: "deploy-window", standing: [] }));
    expect(inRun(where, "approval-given", "approval-withdrawn")).toEqual([early]);
  }, LIMIT);
  test("where the record can be written no more, it is said that taking an approval back was not recorded", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await approve(claude, "step1");
    const file = keptAt(where, runRecord.place, { run: RUN });
    chmodSync(file, 0o400);
    const [words, failed] = answerOf(await record(claude, "step1", { undo: true }));
    chmodSync(file, 0o600);
    expect([failed, words.startsWith(message("approval-not-recorded", { of: "step1", what: "taken-back", fault: "§" }).split("§")[0] ?? "-")]).toEqual([true, true]);
    expect([inRun(where, "approval-given").length, inRun(where, "approval-withdrawn")]).toEqual([1, []]);
  }, LIMIT);
  test("where no copy of the text can be kept nothing is approved, and the question waits on", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await ask(claude, "step1");
    const folder = dirname(keptAt(where, documentCopy.place, { digest: digestAt(requirementsAt(where)) }));
    mkdirSync(folder, { recursive: true, mode: 0o700 });
    chmodSync(folder, 0o500);
    const [words, failed] = answerOf(await record(claude, "step1"));
    chmodSync(folder, 0o700);
    expect([failed, words.startsWith(message("approval-not-recorded", { of: "step1", what: "given", fault: "§" }).split("§")[0] ?? "-")]).toEqual([true, true]);
    expect(inRun(where, "approval-given", "open-question-closed")).toEqual([]);
    expect(answerOf(await record(claude, "step1"))[1]).toBe(false);
    expect(inRun(where, "approval-given")).toHaveLength(1);
  }, LIMIT);
  test("the configuration is approved as its file stands", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await approve(claude, "step0");
    expect(inRun(where, "approval-given")[0]?.documents).toEqual([digestOf(CONFIGURATION)]);
  }, LIMIT);
  test("where the configuration cannot be read nothing is put, shown or recorded, and it is said why", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await ask(claude, "step1");
    chmodSync(configurationAt(where), 0o000);
    const said = not(message("configuration-not-read", { file: ".bionic/config.yaml" }));
    expect(await ask(claude, "step1")).toEqual(said);
    expect(await answer(claude, "approval_show", { name: "step0" })).toEqual(said);
    expect((await record(claude, "step1")).ran).toBe(false);
    expect([inRun(where, "reply-awaited").length, inRun(where, "approval-given")]).toEqual([1, []]);
  }, LIMIT);
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "approval_record", { name: "step1" }), LIMIT);
});

// ---- a limit is raised

describe("approval raise", () => {
  const raise = (claude: ClaudeCode, given: Arguments) => call(claude, "approval_raise", given);

  test("a limit is raised on the principal's word, with the minutes it adds, from what the approved plan gives it", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await approve(claude, "plan");
    // A line somebody wrote into the plan since gives no limit.
    put(planAt(where), planText(headOf(where)).replace("overrun-code: 50", "overrun-code: 500"));
    const yes = await raise(claude, { allowance: "code", to: 80, adds: 30 });
    expect([yes.before.decision, answerOf(yes)]).toEqual(["asked", done(message("limit-was-raised", { allowance: "code", to: 80, adds: 30 }))]);
    expect(inRun(where, "allowance-raised")).toEqual([{ kind: "allowance-raised", allowance: "code", to: 80, adds: 30, direction: atPrompt(yes.id) }]);
  }, LIMIT);
  test("one that does not go above the limit is refused before the principal is asked, and so is the same raise to a core started again", async () => {
    const where = runToApprove();
    const given = { allowance: "tests", to: 60, adds: 5 };
    {
      await using first = session(where);
      expect(answerOf(await raise(first, given))[1]).toBe(false);
    }
    await using claude = session(where);
    await expectRefusedBefore(claude, "approval_raise", given, ruled("raise-goes-above-the-limit", { allowance: "tests", now: 60, to: 60 }));
    await expectRefusedBefore(claude, "approval_raise", { allowance: "code", to: 40, adds: 5 }, ruled("raise-goes-above-the-limit", { allowance: "code", now: 50, to: 40 }));
    expect(inRun(where, "allowance-raised")).toHaveLength(1);
  }, LIMIT);
  test("one the plan gives no value is not raised, and how far a landing may grow is given by the principal's first word", async () => {
    const where = runToApprove();
    await using claude = session(where);
    await expectRefusedBefore(claude, "approval_raise", { allowance: "live-spend", to: 20 }, ruled("limit-has-a-value-to-raise", { allowance: "live-spend" }));
    const yes = await raise(claude, { allowance: "landing-size", to: 400 });
    expect(answerOf(yes)).toEqual(done(message("limit-was-raised", { allowance: "landing-size", to: 400, adds: 0 })));
    expect(inRun(where, "allowance-raised")).toEqual([{ kind: "allowance-raised", allowance: "landing-size", to: 400, adds: null, direction: atPrompt(yes.id) }]);
  }, LIMIT);
  test("what may be spent is told as money, where it is raised and where it is not", async () => {
    const where = runToApprove([], { head: ["live-spend: 10"] });
    await using claude = session(where);
    const [raised] = answerOf(await raise(claude, { allowance: "live-spend", to: 25 }));
    expect(raised).toStartWith("bionic: the limit “live-spend” is raised to $25.");
    const again = await raise(claude, { allowance: "live-spend", to: 20 });
    expect([again.before.decision, again.before.reasons[0]?.includes("stands at $25, and $20 is not above it")]).toEqual(["refused", true]);
  }, LIMIT);
  test("another session and an agent may not", () => expectOnlyTheOrchestrator(twoRuns(), "approval_raise", { allowance: "landing-size", to: 9 }), LIMIT);
});

// ---- one is shown

describe("approval show", () => {
  const show = (claude: ClaudeCode, name: string) => answer(claude, "approval_show", { name });

  test("one is absent until it is given, stands while its page is as it was, and is out of date after, with what changed", async () => {
    const where = runToApprove();
    await using claude = session(where);
    expect((await show(claude, "step1"))[0]).toStartWith("The principal did not approve the requirements.\n\nThe requirements, from ");
    await ask(claude, "step1");
    expect((await show(claude, "step1"))[0]).toContain("waits for their answer.");
    await record(claude, "step1");
    const [stands] = await show(claude, "step1");
    expect([stands.includes("and it stands."), stands.includes(headOf(where).slice(0, 7)), stands.includes("waits for their answer")]).toEqual([true, true, false]);
    put(requirementsAt(where), REQUIREMENTS.replace("two metres", "three metres"));
    const [changed] = await show(claude, "step1");
    expect([changed.includes("that approval no longer counts"), changed.includes("+- AC-1.1 It is three metres deep.")]).toEqual([true, true]);
  }, LIMIT);
  test("when it was given is told by the clock of the machine, and in no other zone", async () => {
    const given = { kind: "approval-given", of: "deploy-window", documents: [], commit: null, early: false, number: null, direction: atPrompt("toolu_0") } as const;
    await using claude = inSession(runToApprove([[at(0), given]]), SESSION, { env: { TZ: "America/Denver" } });
    expect((await show(claude, "deploy-window"))[0]).toStartWith("The principal approved “deploy-window” on 2027-01-15 1:00 AM, and it stands.");
  }, LIMIT);
  test("one given in advance is shown as that while it covers what waits for it, and as one that counts no longer once a task is another", async () => {
    const where = runToApprove();
    const documents = tasksWaitingFor("deploy-window", soundOf(readPlan(documentOf(readFileSync(planAt(where), "utf8"))))).map(textOfTask);
    expect(documents).toHaveLength(1);
    keepInRun(where, at(2), [{ kind: "approval-given", of: "deploy-window", documents, commit: null, early: true, number: idOf("early-approval", "standing-1"), direction: atPrompt("toolu_0") }]);
    await using claude = session(where);
    expect((await show(claude, "deploy-window"))[0]).toStartWith("The principal gave a yes to “deploy-window” in advance on ");
    put(planAt(where), readFileSync(planAt(where), "utf8").replace("| Write of it |", "| Write much of it |"));
    const [words] = await show(claude, "deploy-window");
    expect([words.startsWith("The principal did not approve “deploy-window”."), words.includes("which counts only while")]).toEqual([true, true]);
  }, LIMIT);
  test("one by a name is shown too, in the same words by a core that was started again, and to a session that directs no run", async () => {
    const where = runToApprove([{ kind: "approval-given", of: "deploy-window", documents: [], commit: null, early: false, number: null, direction: atPrompt("toolu_0") }]);
    const held = runEntriesOf(where).length;
    const once = async (): Promise<Answer> => { await using claude = session(where); return await show(claude, "deploy-window"); };
    const first = await once();
    expect(first[0]).toStartWith("The principal approved “deploy-window” on ");
    expect(await once()).toEqual(first);
    await using claude = session(where);
    expect((await before(claude, "approval_show", { name: "deploy-window" })).heard.decision).toBe("none");
    await using alone = inSession(where, ALONE);
    expect(await answer(alone, "approval_show", { name: "deploy-window", run: RUN })).toEqual(first);
    expect(runEntriesOf(where)).toHaveLength(held);
  }, LIMIT);
});
