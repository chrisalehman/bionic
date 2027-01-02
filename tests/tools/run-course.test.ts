// The tools that begin a run and take it through its course, each called as Claude calls it and read back from what it recorded.
import "../preload.ts";
import { afterEach, describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, readFileSync, statSync, unlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { FAILING_COMMAND } from "../../payload/ts/domain/evidence/test-runs.ts";
import { directionFoundIn } from "../../payload/ts/domain/steps/direction.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import type { DeclaredMessage } from "../../payload/ts/messages/message.ts";
import type { Called, ToolAnswer } from "../../payload/ts/operations/caller.ts";
import { noAsker } from "../../payload/ts/operations/opinions.ts";
import { CONFIGURATION } from "../../payload/ts/operations/run-read.ts";
import { advance, bind, declareManual, goOn, halt, PAGES_THAT_TAKE_A_RUN_UP, set, takeUpTyped } from "../../payload/ts/operations/tools/run-course.ts";
import { runOf } from "../../payload/ts/operations/runs.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import type { Refusal } from "../../payload/ts/domain/declared.ts";
import { idOf } from "../formats/samples.ts";
import { planted, session, storeOf, type World } from "../start/planted.ts";
import { type ClaudeCode, shell } from "../stub/claude-code.ts";
import { MEASURES_NOTHING_ITSELF } from "../support/admission-record.ts";
import { headOf, open, TESTS, worldOf } from "../support/guarded-command.ts";
import { CORE, keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { directedBy } from "../support/recorded-run.ts";
import { at } from "../support/rule-cases.ts";
import { put, RUN } from "../support/run-on-disk.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { type Answer, answer, answerOf, call, done, message, not, offered, ruled } from "../support/tool-answers.ts";
import { ALONE, before, inSession, keepPage, OF_PAYMENTS, OF_REFUNDS, PAGE, PAYMENTS, REFUNDS, turnedAway, twoRuns } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

// ---- the world, and a call

const NEW = "shop";
const NEW_PLAN = `.bionic/docs/plans/${NEW}.plan.md`;
/** A project with two runs under way, a plan that has none yet, and a session that is active and directs none. */
function setOut(more: Parameters<typeof twoRuns>[0] = []): ReturnType<typeof twoRuns> {
  const one = twoRuns(more);
  plan(one.where, NEW_PLAN);
  keepLines(one.where, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }, ALONE)], ALONE);
  return one;
}
const plan = (where: World, path: string): void => put(join(where.project, path), "---\ntitle: a plan\n---\n");
const bytesAt = (path: string) => ({ ok: true, value: existsSync(path) ? new Uint8Array(readFileSync(path)) : null }) as const;
const inRun = (where: World, run: string): readonly RunEntry[] => valueOf(read(runRecord, bytesAt(keptAt(where, runRecord.place, { run })))).entries;
const entries = (where: World, run = PAYMENTS): readonly RunEntry["entry"][] => inRun(where, run).map(({ entry }) => entry);
const lastOf = (where: World, run = PAYMENTS): RunEntry | undefined => inRun(where, run).at(-1);
const inSessionRecord = (where: World, session: string): readonly SessionEntry["entry"][] => valueOf(read(sessionRecord, bytesAt(keptAt(where, sessionRecord.place, { session })))).entries.map(({ entry }) => entry);
function begunOf(where: World, run: string) {
  const found = valueOf(read(runBegun, bytesAt(keptAt(where, runBegun.place, { run }))));
  return found.found ? found.value : null;
}
/** An entry the second run's session makes in the record of the first run. */
const addToRecord = (where: World, entry: RunEntry["entry"]): void =>
  appendFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), `\n${write(runRecord, { at: at(9), core: CORE, session: idOf("session", OF_REFUNDS), call: null, override: null, entry })}`);
const project = process.env["CLAUDE_PROJECT_DIR"];
afterEach(() => { if (project === undefined) delete process.env["CLAUDE_PROJECT_DIR"]; else process.env["CLAUDE_PROJECT_DIR"] = project; });
/** What an operation gives in the project of this world. */
function inProject<T>({ project }: World, work: () => T): T {
  process.env["CLAUDE_PROJECT_DIR"] = project;
  return work();
}
/** All that is recorded of a run and of a session, as text. */
const recorded = (where: World, run: string, session: string): readonly string[] =>
  [keptAt(where, runBegun.place, { run }), keptAt(where, runRecord.place, { run }), keptAt(where, sessionRecord.place, { session })].map((path) => (existsSync(path) ? readFileSync(path, "utf8") : ""));

/** A call put to the core after the event before it, by that call's id. */
const sent = async (claude: ClaudeCode, tool: string, given: Arguments, id: string): Promise<Answer> => { const { text, failed } = await claude.send(tool, given, id); return [text, failed]; };
/** A call of the first run's own session as its tool is handed it, for what the arguments of the tool already keep from it. */
const calledIn = async (where: World): Promise<Called> => ({
  store: await storeOf(where), clock, over: new AbortController().signal, call: idOf("tool-call", "toolu_direct"), folder: where.project, opened: [], asked: null,
  caller: { session: idOf("session", OF_PAYMENTS), agent: null, run: idOf("run", PAYMENTS) }, direction: null, ask: noAsker,
});
/** The principal's yes to what this call asked them. */
const yesIn = (call: Called["call"]): Called["direction"] => directionFoundIn({ how: "permission-prompt", call, answer: { is: "question", question: "May it?", moves: null } });
const TAKEN = { step: 0, isFinished: false, halt: "", instructions: [], waiting: [], page: "" } as const;
const takenUp = (where: World, run: string, plan: string, more: Partial<Extract<DeclaredMessage, { readonly message: "run-taken-up" }>["facts"]> = {}): Answer =>
  done(message("run-taken-up", { ...TAKEN, run, plan: join(where.project, plan), ...more }));
const OWN_PLAN = `${PAYMENTS}.plan.md`;

// ---- a run begins, and is taken up

describe("run bind", () => {
  test("begins the run of a plan that has none: what it is, who directs it and by whose word are recorded, and the session has it", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "run_bind", { plan: NEW_PLAN })).toEqual(takenUp(where, NEW, NEW_PLAN));
    expect(begunOf(where, NEW)).toMatchObject({
      session: ALONE, plan: join(where.project, NEW_PLAN), project: where.project, recordFolder: join(where.project, ".bionic/docs/record", NEW), beginsAgain: false,
    });
    const [named, ...rest] = inRun(where, NEW);
    expect(rest).toEqual([]);
    expect(named).toMatchObject({ session: ALONE, entry: { kind: "orchestrator-named", session: ALONE, direction: { how: "permission-prompt", call: named?.call } } });
    expect(inSessionRecord(where, ALONE).at(-1)).toEqual({ kind: "session-plan-set", plan: join(where.project, NEW_PLAN), run: idOf("run", NEW) });
  });

  test("the same call again says the same and records nothing more, also once the core was ended and started", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    const first = await answer(claude, "run_bind", { plan: NEW_PLAN });
    const then = recorded(where, NEW, ALONE);
    expect(await answer(claude, "run_bind", { plan: NEW_PLAN })).toEqual(first);
    await claude.endCore();
    expect(await answer(claude, "run_bind", { plan: join(where.project, NEW_PLAN) })).toEqual(first);
    expect(recorded(where, NEW, ALONE)).toEqual(then);
  });

  test("a plan that is not found from the folder of the call is looked for among the project's documents, as bionic names it", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "run_bind", { plan: `plans/${NEW}.plan.md` })).toEqual(takenUp(where, NEW, NEW_PLAN));
  });

  test("the plan of an epic gives the run the name of the epic's folder, and a name a run cannot have is written with hyphens", async () => {
    const { where } = setOut();
    for (const [plan, run, folder] of [[".bionic/docs/plans/epic-7/epic.plan.md", "epic-7", "epic-7"], [".bionic/docs/incidents/a b.plan.md", "a-b", "a b"]] as const) {
      put(join(where.project, plan), "---\ntitle: a plan\n---\n");
      const session = `7b8e2f1a-1111-4222-8333-44445555${run === "a-b" ? "7777" : "8888"}`;
      keepLines(where, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }, session)], session);
      await using claude = inSession(where, session);
      expect(await answer(claude, "run_bind", { plan })).toEqual(takenUp(where, run, plan));
      expect(begunOf(where, run)?.recordFolder).toBe(join(where.project, ".bionic/docs/record", folder));
    }
  });

  test("a run that is to begin again is recorded so", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    expect((await answer(claude, "run_bind", { plan: NEW_PLAN, beginAgain: true }))[1]).toBe(false);
    expect(begunOf(where, NEW)?.beginsAgain).toBe(true);
  });

  test("an open run of another session is moved here on the principal's yes, with what stands on it told", async () => {
    const { where } = setOut([
      { kind: "step-taken", step: 4 }, { kind: "halt-given", words: "wait for the audit", direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_earlier") } },
      { kind: "instruction-given", instruction: idOf("instruction", "I1"), words: "no new package", task: null, agent: null, direction: null, own: null },
      { kind: "open-question-asked", question: idOf("open-question", "Q1"), words: "Which colour?", about: null },
      { kind: "open-question-asked", question: idOf("open-question", "Q2"), words: "Is the delivery in order?", about: { is: "delivery" } },
    ]);
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "run_bind", { plan: OWN_PLAN })).toEqual(takenUp(where, PAYMENTS, OWN_PLAN, { step: 4, halt: "wait for the audit", instructions: ["I1: no new package"], waiting: ["Q1: Which colour?"] }));
    expect(lastOf(where)).toMatchObject({ session: ALONE, entry: { kind: "orchestrator-named", session: ALONE, direction: { how: "permission-prompt" } } });
  });

  test("where it cannot be told what waits for the principal, the run is taken up and the answer says so", async () => {
    const { where } = setOut([{ kind: "open-question-asked", question: idOf("open-question", "Q1"), words: "Which colour?", about: null }]);
    await using claude = inSession(where, ALONE);
    unlinkSync(join(where.project, OWN_PLAN));
    const [text, failed] = await answer(claude, "run_bind", { plan: OWN_PLAN });
    expect([failed, text]).toEqual([false, [takenUp(where, PAYMENTS, OWN_PLAN)[0], message("questions-not-known", { run: PAYMENTS, fault: "the plan of the run payments was taken away while it was read" })].join("\n\n")]);
    expect(lastOf(where)?.entry).toMatchObject({ kind: "orchestrator-named", session: ALONE });
  });

  test("the session's own run is taken up with nothing to record", async () => {
    const { where } = setOut();
    const then = recorded(where, PAYMENTS, OF_PAYMENTS);
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "run_bind", { plan: OWN_PLAN })).toEqual(takenUp(where, PAYMENTS, OWN_PLAN));
    expect(recorded(where, PAYMENTS, OF_PAYMENTS)).toEqual(then);
  });

  test("a finished run is taken up again for a correction, and the session is its orchestrator", async () => {
    const { where } = setOut([[at(5), { kind: "run-closed", how: "finished", reason: null }]]);
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "run_bind", { plan: OWN_PLAN })).toEqual(takenUp(where, PAYMENTS, OWN_PLAN, { isFinished: true }));
    expect(lastOf(where)?.entry).toMatchObject({ kind: "orchestrator-named", session: ALONE });
  });

  test("a run that was begun and never named a session is taken up where it was left", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    await answer(claude, "run_bind", { plan: NEW_PLAN });
    writeFileSync(keptAt(where, runRecord.place, { run: NEW }), "");
    expect(await answer(claude, "run_bind", { plan: NEW_PLAN })).toEqual(takenUp(where, NEW, NEW_PLAN));
    expect(entries(where, NEW).map(({ kind }) => kind)).toEqual(["orchestrator-named"]);
  });

  test("each of its rules refuses, and nothing is recorded then", async () => {
    const { where } = setOut();
    const open = [PAYMENTS, REFUNDS];
    const notOfProject = (plan: string): string => ruled("named-run-is-of-the-project", { named: join(where.project, plan), open });
    plan(where, `.bionic/docs/incidents/${PAYMENTS}.plan.md`);
    plan(where, ".bionic/docs/plans/.plan.md");
    plan(where, ".bionic/docs/plans/latin.plan.md");
    writeFileSync(join(where.project, ".bionic/docs/plans/latin.plan.md"), new Uint8Array([0xe9, 0x0a]));
    plan(where, "elsewhere/shop.plan.md");
    plan(where, ".bionic/docs/plans/a/b/deep.plan.md");
    plan(where, ".bionic/docs/plans/notes.md");
    await using claude = inSession(where, ALONE);
    await using own = inSession(where, OF_PAYMENTS);
    await using inactive = inSession(where, OF_PAYMENTS.replace("5f", "6f"));
    const CASES: readonly (readonly [ClaudeCode, string, string])[] = [
      [inactive, NEW_PLAN, ruled("no-work-in-inactive-session", { session: inactive.session })],
      ...[".bionic/docs/plans/none.plan.md", "elsewhere/shop.plan.md", ".bionic/docs/plans/a/b/deep.plan.md", ".bionic/docs/plans/notes.md"].map((plan) => [claude, plan, notOfProject(plan)] as const),
      [claude, `.bionic/docs/incidents/${PAYMENTS}.plan.md`, ruled("run-name-is-free", { plan: join(where.project, `.bionic/docs/incidents/${PAYMENTS}.plan.md`), run: PAYMENTS, taken: join(where.project, OWN_PLAN) })],
      [claude, ".bionic/docs/plans/.plan.md", ruled("run-name-is-free", { plan: join(where.project, ".bionic/docs/plans/.plan.md"), run: "", taken: "" })],
      [claude, ".bionic/docs/plans/latin.plan.md", ruled("run-can-be-read", { run: "latin", record: "absent", plan: "not-read" })],
      [own, NEW_PLAN, ruled("session-directs-one-open-run", { asked: NEW, open: [PAYMENTS] })],
      [own, `${REFUNDS}.plan.md`, ruled("session-directs-one-open-run", { asked: REFUNDS, open: [PAYMENTS] })],
    ];
    const then = [PAYMENTS, REFUNDS].map((run) => recorded(where, run, OF_PAYMENTS));
    for (const [session, plan, told] of CASES) expect([plan, await answer(session, "run_bind", { plan })]).toEqual([plan, not(told)]);
    expect([PAYMENTS, REFUNDS].map((run) => recorded(where, run, OF_PAYMENTS))).toEqual(then);
    expect([NEW, "latin", "none", "deep", "notes"].map((run) => begunOf(where, run))).toEqual([null, null, null, null, null]);
  });

  test("a run that cannot be read holds up no other and is named in the answer, and where it would be this plan's own none is begun beside it", async () => {
    const { where } = setOut();
    writeFileSync(keptAt(where, runBegun.place, { run: REFUNDS }), "{ damaged");
    plan(where, `.bionic/docs/plans/${REFUNDS}.plan.md`);
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "run_bind", { plan: `.bionic/docs/plans/${REFUNDS}.plan.md` })).toEqual(not(ruled("run-can-be-read", { run: REFUNDS, record: "not-read", plan: "not-read" })));
    expect(await answer(claude, "run_bind", { plan: NEW_PLAN })).toEqual(done(takenUp(where, NEW, NEW_PLAN)[0], message("runs-not-read", { runs: [`runs/${REFUNDS}/begun.json was not read: damaged`] })));
  });

  test("a run that was given up is not taken up", async () => {
    const { where } = setOut([[at(5), { kind: "run-closed", how: "abandoned", reason: "no need" }]]);
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "run_bind", { plan: OWN_PLAN })).toEqual(not(ruled("abandoned-run-is-not-resumed", { run: PAYMENTS })));
    expect(lastOf(where)?.entry.kind).toBe("run-closed");
  });

  test("the yes covers the move that was asked about and no other: what changed since is asked again", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);

    const first = await before(claude, "run_bind", { plan: OWN_PLAN });
    addToRecord(where, directedBy(OF_REFUNDS, OF_PAYMENTS));
    const why = ruled("yes-covers-the-move", { run: PAYMENTS, why: "another-session", from: OF_REFUNDS, asked: OF_PAYMENTS });
    expect(await sent(claude, "run_bind", { plan: OWN_PLAN }, first.id)).toEqual(not(why));
    expect(lastOf(where)?.entry).toEqual(directedBy(OF_REFUNDS, OF_PAYMENTS));

    // Asked about the beginning of a run that another session has begun since.
    const second = await before(claude, "run_bind", { plan: NEW_PLAN });
    await using other = inSession(where, "6f6c0d9e-1111-4222-8333-444455556666");
    keepLines(where, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }, other.session)], other.session);
    expect((await answer(other, "run_bind", { plan: NEW_PLAN }))[1]).toBe(false);
    expect(await sent(claude, "run_bind", { plan: NEW_PLAN }, second.id)).toEqual(not(ruled("yes-covers-the-move", { run: NEW, why: "not-asked", from: other.session, asked: "" })));
  });

  test("of two sessions that take a run up at the same moment the first directs it, and the other is told and has no run", async () => {
    for (const directs of [OF_PAYMENTS, null]) {
      const { where } = setOut();
      if (directs === null) writeFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), "");
      const other = directedBy(OF_REFUNDS, directs);
      const called = await calledIn(where);
      const from = directs === null ? null : { run: idOf("run", PAYMENTS), from: idOf("session", directs) };
      // The other session's entry comes once this one has found that it may, and as its own is made.
      const before = { ...clock, now: () => { if (entries(where).length < (directs === null ? 1 : 2)) addToRecord(where, other); return clock.now(); } };
      const answer = await inProject(where, () => bind({ plan: join(where.project, OWN_PLAN), beginAgain: false }, {
        ...called, clock: before, caller: { ...called.caller, session: idOf("session", ALONE), run: null }, asked: { question: "May it?", moves: from }, direction: yesIn(called.call),
      }));
      expect(answer).toMatchObject({ did: false, says: [{ rule: "yes-covers-the-move", facts: { run: PAYMENTS, why: "not-asked", from: OF_REFUNDS } }] });
      expect(entries(where).slice(-2)).toMatchObject([other, { kind: "orchestrator-named", session: ALONE, from: directs }]);
      expect(inSessionRecord(where, ALONE)).toEqual([{ kind: "session-activated", page: "canonical-sdlc" }]);
      expect((await runOf(idOf("run", PAYMENTS), called.store))?.orchestrator).toBe(idOf("session", OF_REFUNDS));
    }
  });
});

describe("run resume", () => {
  test("the run of a handoff page is moved to this session, which is active from then on, and the page is named to be read", async () => {
    const { where } = twoRuns([{ kind: "step-taken", step: 4 }]);
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "run_resume", { handoff: PAGE })).toEqual(takenUp(where, PAYMENTS, OWN_PLAN, { step: 4, page: join(where.project, PAGE) }));
    expect(lastOf(where)?.entry).toMatchObject({ kind: "orchestrator-named", session: ALONE, direction: { how: "permission-prompt" } });
    expect(inSessionRecord(where, ALONE)).toEqual([{ kind: "session-activated", page: "canonical-sdlc" }, { kind: "session-plan-set", plan: join(where.project, OWN_PLAN), run: idOf("run", PAYMENTS) }]);
  });

  test("the same call again says the same and records nothing more, also once the core was ended and started", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    const first = await answer(claude, "run_resume", { handoff: PAGE });
    const then = recorded(where, PAYMENTS, ALONE);
    await claude.endCore();
    expect(await answer(claude, "run_resume", { handoff: PAGE })).toEqual(first);
    expect(recorded(where, PAYMENTS, ALONE)).toEqual(then);
  });

  test("a page that was written outside a run resumes none, and says so", async () => {
    const { where } = twoRuns();
    keepPage(where, null, "alone.md");
    await using claude = inSession(where, ALONE);
    const [text, failed] = await answer(claude, "run_resume", { handoff: "alone.md" });
    expect([failed, text]).toEqual([false, ruled("handoff-resumes-nothing", { file: join(where.project, "alone.md"), why: "no-run", run: "" })]);
    expect(existsSync(keptAt(where, sessionRecord.place, { session: ALONE }))).toBe(false);
  });

  test("each of its rules refuses, at the tool too where what it reads has changed since the principal was asked", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    await using own = inSession(where, OF_REFUNDS);
    const then = recorded(where, PAYMENTS, ALONE);
    expect(await answer(own, "run_resume", { handoff: PAGE })).toEqual(not(ruled("session-directs-one-open-run", { asked: PAYMENTS, open: [REFUNDS] })));

    keepPage(where, PAYMENTS, "other.md");
    const { id } = await before(claude, "run_resume", { handoff: "other.md" });
    writeFileSync(join(where.project, "other.md"), "# Handoff\n");
    expect(await sent(claude, "run_resume", { handoff: "other.md" }, id)).toEqual(not(ruled("handoff-leads-to-a-run", { file: join(where.project, "other.md"), why: "other-form" })));
    expect(recorded(where, PAYMENTS, ALONE)).toEqual(then);

    const given = setOut([[at(5), { kind: "run-closed", how: "abandoned", reason: "no need" }]]).where;
    await using third = inSession(given, ALONE);
    expect(await answer(third, "run_resume", { handoff: PAGE })).toEqual(not(ruled("abandoned-run-is-not-resumed", { run: PAYMENTS })));
  });
});

describe("the typed command", () => {
  const [PAGE_NAME = ""] = PAGES_THAT_TAKE_A_RUN_UP;
  async function typed(where: World, said: string, session: string = ALONE): ReturnType<typeof takeUpTyped> {
    process.env["CLAUDE_PROJECT_DIR"] = where.project;
    return takeUpTyped({ session: idOf("session", session), folder: where.project, typed: { fits: "typed-command", said } }, { store: await storeOf(where), clock, over: new AbortController().signal });
  }

  test("begins the run of a plan, or takes up that of a page, under the words the principal typed, and makes the session active", async () => {
    for (const [what, run, ofRun, page] of [[NEW_PLAN, NEW, NEW_PLAN, ""], [PAGE, PAYMENTS, OWN_PLAN, PAGE]] as const) {
      const { where } = twoRuns();
      plan(where, NEW_PLAN);
      // The run was begun and names no session yet, so nobody has to be asked whether it may be moved.
      writeFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), "");
      const answer = await typed(where, `${PAGE_NAME} ${what}`);
      expect(answer).toMatchObject({ did: true, says: [{ message: "run-taken-up", facts: { run, plan: join(where.project, ofRun), page: page === "" ? "" : join(where.project, page) } }] });
      expect(lastOf(where, run)).toMatchObject({ call: null, entry: { kind: "orchestrator-named", session: ALONE, direction: { how: "typed-command", said: `${PAGE_NAME} ${what}` } } });
      expect(inSessionRecord(where, ALONE).map(({ kind }) => kind)).toEqual(["session-activated", "session-plan-set"]);
    }
  });

  test("moves no run from another session, for nobody was asked", async () => {
    const { where } = twoRuns();
    const then = recorded(where, PAYMENTS, ALONE);
    for (const what of [OWN_PLAN, PAGE]) {
      expect(await typed(where, `${PAGE_NAME} ${what}`)).toMatchObject({ did: false, says: [{ rule: "yes-covers-the-move", facts: { run: PAYMENTS, why: "not-asked", from: OF_PAYMENTS, asked: "" } }] });
    }
    expect(recorded(where, PAYMENTS, ALONE)).toEqual(then);
  });

  test("a second run is refused in a session that directs an open one, with that run's name", async () => {
    const { where } = twoRuns();
    plan(where, NEW_PLAN);
    expect(await typed(where, `${PAGE_NAME} ${NEW_PLAN}`, OF_PAYMENTS)).toMatchObject({ did: false, says: [{ rule: "session-directs-one-open-run", facts: { asked: NEW, open: [PAYMENTS] } }] });
    expect(begunOf(where, NEW)).toBeNull();
  });

  test("with no path, or with words beside it, it takes nothing up, and neither does what is not the principal's command", async () => {
    const { where } = twoRuns();
    plan(where, NEW_PLAN);
    for (const said of [PAGE_NAME, `${PAGE_NAME} build me a shop`, `${PAGE_NAME} ${NEW_PLAN} and be quick`]) expect([said, await typed(where, said)]).toEqual([said, null]);
    process.env["CLAUDE_PROJECT_DIR"] = where.project;
    const words = `${PAGE_NAME} ${NEW_PLAN}`;
    for (const typed of [{ fits: "nothing" }, { fits: "waiting-reply", reply: idOf("reply", "r1"), said: words, answer: words }] as const) {
      expect(await takeUpTyped({ session: idOf("session", ALONE), folder: where.project, typed }, { store: await storeOf(where), clock, over: new AbortController().signal })).toBeNull();
    }
    expect(begunOf(where, NEW)).toBeNull();
    expect((await typed(where, `${PAGE_NAME} ${NEW_PLAN}`))?.did).toBe(true);
  });
});

// ---- what the principal says of the run, and what was done by hand

describe("run halt and run continue", () => {
  test("a halt is recorded with the principal's words and their yes, and ended by their yes", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const words = "stop all work\nuntil Monday";
    expect(await answer(claude, "run_halt", { text: words })).toEqual(done(message("halt-recorded", { run: PAYMENTS, words })));
    const given = lastOf(where);
    expect(given).toMatchObject({ session: OF_PAYMENTS, entry: { kind: "halt-given", words, direction: { how: "permission-prompt", call: given?.call } } });
    await claude.endCore();
    expect(await answer(claude, "run_continue", {})).toEqual(done(message("halt-was-ended", { run: PAYMENTS })));
    const ended = lastOf(where);
    expect(ended).toMatchObject({ entry: { kind: "halt-ended", direction: { how: "permission-prompt", call: ended?.call } } });
  });

  test("a halt with no words is refused, and so is the end of one that does not stand", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const then = entries(where);
    expect((await answer(claude, "run_halt", { text: " \n" }))[0]).toContain("It cannot take what came as text.");
    expect(await halt(" \n", await calledIn(where))).toMatchObject({ did: false, says: [{ rule: "direction-has-words", facts: { given: "halt" } }] });
    expect(await answer(claude, "run_continue", {})).toEqual(not(ruled("halt-stands-to-be-ended", { run: PAYMENTS })));
    expect(entries(where)).toEqual(then);
  });
});

describe("a word of the principal's that two calls take back at once", () => {
  const given = (tool: string) => ({ call: idOf("tool-call", tool), direction: yesIn(idOf("tool-call", tool)) });
  const byTwo = async (where: World, act: (called: Called) => Promise<ToolAnswer>) => {
    const called = await calledIn(where);
    return (await Promise.all(["toolu_one", "toolu_two"].map((tool) => act({ ...called, ...given(tool) })))).toSorted((one, other) => Number(other.did) - Number(one.did));
  };
  test("is taken back by one, and the other is refused as it is once nothing stands", async () => {
    const { where } = setOut([HALTED, { kind: "setting-chosen", setting: "rigor", value: "single", direction: HALTED.direction }]);
    expect(await byTwo(where, goOn)).toMatchObject([{ did: true, says: [{ message: "halt-was-ended" }] }, { did: false, says: [{ rule: "halt-stands-to-be-ended", facts: { run: PAYMENTS } }] }]);
    expect(await byTwo(where, (called) => set({ setting: "rigor", value: null }, called))).toMatchObject([
      { did: true, says: [{ message: "setting-taken-back" }] }, { did: false, says: [{ rule: "setting-choice-stands-to-be-taken-back", facts: { setting: "rigor", standing: [] } }] },
    ]);
  });
});

describe("run set", () => {
  const day = (where: World): string => lastOf(where)?.at.slice(0, 10) ?? "";
  test("records what the principal chose, and says which lines of which document say so", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    for (const [setting, value, document, lines] of [
      ["regression", "no", "plan", (who: string) => ["regression: no", `regression-override: ${who}`]],
      ["rigor", "single", "plan", (who: string) => ["rigor: single", `rigor-override: ${who}`]],
      ["design-interview", "false", "plan", (who: string) => [`design-interview: false ${who}`]],
      ["design", "waived", "design", (who: string) => [`design-waived: ${who}`]],
      ["design", "required", "design", () => []],
    ] as const) {
      const result = await answer(claude, "run_set", { setting, value });
      expect(lastOf(where)?.entry).toMatchObject({ kind: "setting-chosen", setting, value, direction: { how: "permission-prompt" } });
      expect(result).toEqual(done(message("setting-recorded", { run: PAYMENTS, setting, value, document, lines: lines(`by the principal on ${day(where)}`) })));
    }
  });

  test("takes a choice back with the lines that said it, and refuses where none was made", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    await answer(claude, "run_set", { setting: "rigor", value: "single" });
    const lines = ["rigor: single", `rigor-override: by the principal on ${day(where)}`];
    await claude.endCore();
    expect(await answer(claude, "run_set", { setting: "design", undo: true })).toEqual(not(ruled("setting-choice-stands-to-be-taken-back", { setting: "design", standing: ["rigor"] })));
    expect(await answer(claude, "run_set", { setting: "rigor", undo: true })).toEqual(done(message("setting-taken-back", { run: PAYMENTS, setting: "rigor", document: "plan", lines })));
    expect(lastOf(where)?.entry).toMatchObject({ kind: "setting-withdrawn", setting: "rigor", direction: { how: "permission-prompt" } });
    const then = entries(where);
    expect(await answer(claude, "run_set", { setting: "rigor", undo: true })).toEqual(not(ruled("setting-choice-stands-to-be-taken-back", { setting: "rigor", standing: [] })));
    expect(entries(where)).toEqual(then);
  });
});

describe("run declare-manual", () => {
  test("records what was done by hand and why, and asks nobody", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const given = { text: "pushed the tag", why: "the host was down" };
    const called = await call(claude, "run_declare-manual", given);
    expect([called.asked, answerOf(called)]).toEqual([null, done(message("manual-action-recorded", { run: PAYMENTS, action: given.text, why: given.why }))]);
    expect(lastOf(where)).toMatchObject({ call: called.id, entry: { kind: "manual-action", action: given.text, reason: given.why } });
  });

  test("with no action or no reason it is refused", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const then = entries(where);
    for (const [text, why, missing] of [["  ", "x", "action"], ["pushed", " ", "reason"]] as const) {
      expect((await answer(claude, "run_declare-manual", { text, why }))[0]).toContain(`It cannot take what came as ${missing === "action" ? "text" : "why"}.`);
      expect(await declareManual({ action: text, reason: why }, await calledIn(where))).toMatchObject({ did: false, says: [{ rule: "manual-action-says-why", facts: { missing } }] });
    }
    expect(entries(where)).toEqual(then);
  });
});

// ---- a run takes its steps

/** A run of all the tests that passes, as the shell tool reports it, with what bionic keeps of it. */
const runTheTests = async (claude: ClaudeCode): Promise<void> => expect((await claude.call("Bash", { command: TESTS }, { runs: () => shell.passed("all passed") })).ran).toBe(true);
const needsAFailure = (one: World): string => ruled("passing-test-run-needs-a-shown-failure", { commit: headOf(one.project), type: "false", shell: "not-shown" });
const notRun = (step: number): string => ruled("step-has-its-full-test-run", { step, why: "never-run", ran: "" });
const wasTried = (step: number, canBeTaken: boolean, ...told: readonly string[]): string => [message("step-was-tried", { step, canBeTaken }), ...told].join("\n\n");
const stepsOf = (one: World): readonly number[] => entries(one, RUN).flatMap((entry) => (entry.kind === "step-taken" ? [entry.step] : []));

describe("run advance", () => {
  const LIMIT = 60_000;
  test("a passing test run in a session that has shown no failure takes the run nowhere yet: the answer names `false`, and once the shell reported it as failed the same call counts that run", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(offered(await answer(claude, "run_advance", { steps: [5] })).answer).toEqual(not(notRun(5)));

    await runTheTests(claude);
    const unproved = await answer(claude, "run_advance", { steps: [5] });
    expect(offered(unproved).answer).toEqual(not(notRun(5), needsAFailure(one)));
    expect(unproved[0]).toContain("type `false` through the shell tool");
    await claude.endCore();
    expect(await answer(claude, "run_advance", { steps: [5] })).toEqual(unproved);
    expect(stepsOf(one)).toEqual([4]);

    await claude.call("Bash", { command: "false" }, { runs: () => shell.failed(1) });
    expect(await answer(claude, "run_advance", { steps: [5], dryRun: true })).toEqual(done(wasTried(5, true)));
    expect(await answer(claude, "run_advance", { steps: [5] })).toEqual(done(message("step-was-taken", { run: RUN, from: 4, step: 5 })));
    expect(lastOf(one, RUN)).toMatchObject({ session: SESSION, entry: { kind: "step-taken", step: 5 } });
  }, LIMIT);

  test("where what the step needs cannot be read, the answer says what that is, and the run stays where it is", async () => {
    const one = worldOf({});
    await using claude = open(one);
    const configuration = join(one.project, CONFIGURATION);
    const before = await answer(claude, "run_advance", { steps: [5] });
    expect(offered(before).answer).toEqual(not(notRun(5)));
    chmodSync(configuration, 0o000);
    const unread = not(message("step-not-judged", { run: RUN, step: 5, fault: "the configuration of the project cannot be read, so what it asks is not known" }));
    expect(await answer(claude, "run_advance", { steps: [5] })).toEqual(unread);
    expect(await answer(claude, "run_advance", { steps: [5, 6], dryRun: true })).toEqual(unread);
    chmodSync(configuration, 0o600);
    expect(await answer(claude, "run_advance", { steps: [5] })).toEqual(before);
    expect(stepsOf(one)).toEqual([4]);
  }, LIMIT);

  test("a passing run of another session is not said to count by what this session's shell shows", async () => {
    const one = worldOf({});
    keepLines(one, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }, ALONE)], ALONE);
    await using claude = open(one);
    await using other = session(planted(MEASURES_NOTHING_ITSELF), { session: ALONE }, one);
    await runTheTests(other);
    expect(offered(await answer(claude, "run_advance", { steps: [5] })).answer).toEqual(not(notRun(5)));
    await runTheTests(claude);
    expect(offered(await answer(claude, "run_advance", { steps: [5] })).answer).toEqual(not(notRun(5), needsAFailure(one)));

    // A later run of a session whose shell loses a failure changes nothing of what is said of this one's.
    await runTheTests(other);
    await other.call("Bash", { command: FAILING_COMMAND }, { runs: () => shell.passed("") });
    const counts = "passed and does not count";
    expect((await answer(claude, "run_advance", { steps: [5] }))[0]).toContain(`${counts} yet, because the shell of this session has not shown`);
    expect((await answer(claude, "run_advance", { steps: [6] }))[0]).toContain(counts);
    // Once that other run counts the head passes, and what still stands against a step is no test run.
    await other.call("Bash", { command: FAILING_COMMAND }, { runs: () => shell.failed(1) });
    const [words, failed] = await answer(claude, "run_advance", { steps: [6] });
    expect([failed, words.includes(counts)]).toEqual([true, false]);
  }, LIMIT);

  test("where the run is already, nothing is recorded, also once the core was ended and started", async () => {
    const one = worldOf({});
    await using claude = open(one);
    const there = done(ruled("run-stands-at-the-step", { step: 4 }));
    expect(await answer(claude, "run_advance", { steps: [4] })).toEqual(there);
    await claude.endCore();
    expect(await answer(claude, "run_advance", { steps: [4] })).toEqual(there);
    expect(stepsOf(one)).toEqual([4]);
  }, LIMIT);

  test("the step of the release is judged again where the run stands at it, for what it needs can have changed since", async () => {
    const one = worldOf({ step: 8 });
    await using claude = open(one);
    const [text, failed] = await answer(claude, "run_advance", { steps: [8] });
    expect([failed, text.includes(notRun(8))]).toEqual([true, true]);
    expect(stepsOf(one)).toEqual([8]);
  }, LIMIT);

  test("tried, it says of each step whether it could be taken and why not, and records nothing", async () => {
    const one = worldOf({});
    await using claude = open(one);
    const then = recorded(one, RUN, SESSION);
    expect(await answer(claude, "run_advance", { steps: [4, 5], dryRun: true })).toEqual(done(wasTried(4, true, ruled("run-stands-at-the-step", { step: 4 })), wasTried(5, false, notRun(5))));
    expect(recorded(one, RUN, SESSION)).toEqual(then);
  }, LIMIT);

  test("several steps are not taken together, none is no step, and the last is the close-out's", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(await answer(claude, "run_advance", { steps: [4, 5] })).toEqual(not(ruled("several-steps-are-only-tried", { steps: ["4", "5"] })));
    for (const dryRun of [{}, { dryRun: true }]) expect((await answer(claude, "run_advance", { steps: [], ...dryRun }))[0]).toContain("It cannot take what came as steps.");
    const [words, failed] = await answer(claude, "run_advance", { steps: [9] });
    expect([failed, words.startsWith(ruled("last-step-is-the-close-outs", { step: 9 }))]).toEqual([true, true]);
    expect(stepsOf(one)).toEqual([4]);
  }, LIMIT);

  test("what the principal lets through of this call is passed over, and nothing else", async () => {
    const one = worldOf({});
    const working = { store: await storeOf(one), clock, over: new AbortController().signal };
    const called: Called = { ...working, call: idOf("tool-call", "toolu_direct"), folder: one.project, opened: [], asked: null, direction: null, ask: noAsker, caller: { session: idOf("session", SESSION), agent: null, run: idOf("run", RUN) } };
    const { did, says: against } = await advance({ steps: [5], isOnlyTried: false }, called);
    expect([did, against.length]).toEqual([false, 1]);
    const opened = against.flatMap((one): readonly Refusal[] => ("says" in one && one.says === "refuse" ? [one] : []));
    expect(await advance({ steps: [6], isOnlyTried: false }, { ...called, opened })).toMatchObject({ did: false });
    expect(await advance({ steps: [5], isOnlyTried: false }, { ...called, opened })).toMatchObject({ did: true, says: [{ message: "step-was-taken" }] });
  }, LIMIT);
});

// ---- what cannot be recorded

/** The answer to a call while one file or folder of the store takes no change. */
async function whileShut(path: string, act: () => Promise<Answer>): Promise<Answer> {
  const mode = statSync(path).mode;
  chmodSync(path, 0o500);
  try { return await act(); } finally { chmodSync(path, mode); }
}
describe("what cannot be recorded", () => {
  test("a run that could be taken up in part is said to be, with the part that is missing, and the same call then does the rest", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    const kept = (part: "beginning" | "session"): string => message("run-not-taken-up", { run: NEW, part, fault: "|" }).split("|")[0] ?? "";
    const bind = (): Promise<Answer> => answer(claude, "run_bind", { plan: NEW_PLAN });
    const [notBegun, fails] = await whileShut(join(where.git, "bionic-3/runs"), bind);
    expect([fails, notBegun.startsWith(kept("beginning")), begunOf(where, NEW)]).toEqual([true, true, null]);
    const [inPart, failsToo] = await whileShut(keptAt(where, sessionRecord.place, { session: ALONE }), bind);
    expect([failsToo, inPart.startsWith(kept("session")), entries(where, NEW).length]).toEqual([true, true, 1]);
    expect(await bind()).toEqual(takenUp(where, NEW, NEW_PLAN));
    expect(entries(where, NEW)).toHaveLength(1);

    const other = twoRuns().where;
    await using resuming = inSession(other, ALONE);
    const shut = (part: "activation" | "orchestrator"): string => message("run-not-taken-up", { run: PAYMENTS, part, fault: "|" }).split("|")[0] ?? "";
    const resume = (): Promise<Answer> => answer(resuming, "run_resume", { handoff: PAGE });
    expect((await whileShut(join(other.git, "bionic-3/sessions"), resume))[0]).toStartWith(shut("activation"));
    expect((await whileShut(keptAt(other, runRecord.place, { run: PAYMENTS }), resume))[0]).toStartWith(shut("orchestrator"));
    expect((await resume())[1]).toBe(false);
  });

  test("a word of the principal's that could not be recorded is not said to be", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const halted = (): Promise<Answer> => answer(claude, "run_halt", { text: "stop" });
    const [text, failed] = await whileShut(keptAt(where, runRecord.place, { run: PAYMENTS }), halted);
    expect([failed, text.startsWith(message("entry-not-recorded", { run: PAYMENTS, fault: "|" }).split("|")[0] ?? "?")]).toEqual([true, true]);
    expect((await halted())[1]).toBe(false);
  });
});

// ---- who calls, and where

const ON_A_RUN = [["run_advance", { steps: [0] }], ["run_set", { setting: "rigor", value: "single" }], ["run_halt", { text: "stop" }], ["run_continue", {}], ["run_declare-manual", { text: "pushed", why: "in haste" }]] as const;
const TAKE_UP = [["run_bind", { plan: OWN_PLAN }], ["run_resume", { handoff: PAGE }]] as const;
const HALTED = { kind: "halt-given", words: "wait", direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_earlier") } } as const;

describe("each of them", () => {
  test("is refused to an agent, with nothing recorded", async () => {
    const { where, agents: [agent] } = setOut([HALTED]);
    if (agent === undefined) throw new Error("no agent");
    await using claude = inSession(where, OF_PAYMENTS);
    const then = recorded(where, PAYMENTS, OF_PAYMENTS);
    for (const [tool, given] of [...TAKE_UP, ...ON_A_RUN]) {
      const { id, heard } = await before(claude, tool, given, agent);
      expect([tool, heard.decision, heard.reasons]).toEqual([tool, "refused", [turnedAway(tool, "agent")]]);
      expect([tool, (await sent(claude, tool, given, id))[1]]).toEqual([tool, true]);
    }
    expect(recorded(where, PAYMENTS, OF_PAYMENTS)).toEqual(then);
  });

  test("but for the two that take a run up, is refused to a session that directs none", async () => {
    const { where } = setOut([HALTED]);
    await using claude = inSession(where, ALONE);
    for (const [tool, given] of ON_A_RUN) expect([tool, (await before(claude, tool, given)).heard.decision]).toEqual([tool, "refused"]);
  });

  test("goes by what was kept and not by what the core remembers: ended between the question and the call, it answers the same", async () => {
    for (const [tool, given] of [...TAKE_UP, ...ON_A_RUN]) {
      const answers: Answer[] = [];
      for (const ends of [false, true]) {
        const { where } = setOut([HALTED]);
        await using claude = inSession(where, tool === "run_bind" || tool === "run_resume" ? ALONE : OF_PAYMENTS);
        const { id } = await before(claude, tool, given);
        if (ends) await claude.endCore();
        const [text, failed] = await sent(claude, tool, given, id);
        answers.push([text.replaceAll(where.project, ""), failed]);
      }
      const [first, second] = answers;
      expect([tool, first?.[1], second]).toEqual([tool, false, first]);
    }
  }, 60_000);
});
