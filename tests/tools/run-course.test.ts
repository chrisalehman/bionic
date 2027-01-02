// The tools that begin a run and take it through its course, each called as Claude calls it and read back from what it recorded.
import "../preload.ts";
import { afterEach, describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, readFileSync, statSync, unlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { directionFoundIn } from "../../payload/ts/domain/steps/direction.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type TestRunEntry, testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { type DeclaredMessage, wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { idsKept } from "../../payload/ts/operations/kept.ts";
import type { Called, ToolAnswer } from "../../payload/ts/operations/caller.ts";
import { CONFIGURATION } from "../../payload/ts/operations/run-read.ts";
import { advance, declareManual, goOn, halt, PAGES_THAT_TAKE_A_RUN_UP, set, takeUpTyped } from "../../payload/ts/operations/tools/run-course.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import type { Refusal } from "../../payload/ts/domain/declared.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World } from "../start/planted.ts";
import { type ClaudeCode, type Result, shell } from "../stub/claude-code.ts";
import { CORE, keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { approvalOfPlan, beginRun, keepInRun, planAt, put, repositoryWorld, RUN } from "../support/run-on-disk.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { ALONE, before, inSession, keepPage, OF_PAYMENTS, OF_REFUNDS, PAGE, PAYMENTS, REFUNDS, turnedAway, twoRuns } from "../support/two-runs.ts";
import { git } from "../support/host.ts";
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
/** All that is recorded of a run and of a session, as text. */
const recorded = (where: World, run: string, session: string): readonly string[] =>
  [keptAt(where, runBegun.place, { run }), keptAt(where, runRecord.place, { run }), keptAt(where, sessionRecord.place, { session })].map((path) => (existsSync(path) ? readFileSync(path, "utf8") : ""));

/** A call that is answered with the principal's yes where they are asked. */
const call = async (claude: ClaudeCode, tool: string, given: Arguments): Promise<Result> => (await claude.call(`${OWN_TOOL}${tool}`, given, { answers: "person-yes" })).result;
/** A call of the first run's own session as its tool is handed it, for what the arguments of the tool already keep from it. */
const calledIn = async (where: World): Promise<Called> => ({
  store: await storeOf(where), clock, over: new AbortController().signal, call: idOf("tool-call", "toolu_direct"), folder: where.project, opened: [], asked: null,
  caller: { session: idOf("session", OF_PAYMENTS), agent: null, run: idOf("run", PAYMENTS) }, direction: null,
});
const says = (...these: readonly string[]): string => these.join("\n\n");
const done = (...messages: readonly DeclaredMessage[]): Result => ({ text: says(...messages.map((one) => String(wordingOfMessage(one)))), failed: false });
type Told = Parameters<typeof wordingOfRule>[0];
const refused = (...told: readonly Told[]): Result => ({ text: says(...told.map((one) => String(wordingOfRule(one)))), failed: true });

const TAKEN = { step: 0, isFinished: false, halt: "", instructions: [], waiting: [], page: "" } as const;
const takenUp = (where: World, run: string, plan: string, more: Partial<Extract<DeclaredMessage, { readonly message: "run-taken-up" }>["facts"]> = {}): Result =>
  done({ message: "run-taken-up", facts: { ...TAKEN, run, plan: join(where.project, plan), ...more } });
const OWN_PLAN = `${PAYMENTS}.plan.md`;

// ---- a run begins, and is taken up

describe("run bind", () => {
  test("begins the run of a plan that has none: what it is, who directs it and by whose word are recorded, and the session has it", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    expect(await call(claude, "run_bind", { plan: NEW_PLAN })).toEqual(takenUp(where, NEW, NEW_PLAN));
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
    const first = await call(claude, "run_bind", { plan: NEW_PLAN });
    const then = recorded(where, NEW, ALONE);
    expect(await call(claude, "run_bind", { plan: NEW_PLAN })).toEqual(first);
    await claude.endCore();
    expect(await call(claude, "run_bind", { plan: join(where.project, NEW_PLAN) })).toEqual(first);
    expect(recorded(where, NEW, ALONE)).toEqual(then);
  });

  test("a plan that is not found from the folder of the call is looked for among the project's documents, as bionic names it", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    expect(await call(claude, "run_bind", { plan: `plans/${NEW}.plan.md` })).toEqual(takenUp(where, NEW, NEW_PLAN));
  });

  test("the plan of an epic gives the run the name of the epic's folder, and a name a run cannot have is written with hyphens", async () => {
    const { where } = setOut();
    for (const [plan, run, folder] of [[".bionic/docs/plans/epic-7/epic.plan.md", "epic-7", "epic-7"], [".bionic/docs/incidents/a b.plan.md", "a-b", "a b"]] as const) {
      put(join(where.project, plan), "---\ntitle: a plan\n---\n");
      const session = `7b8e2f1a-1111-4222-8333-44445555${run === "a-b" ? "7777" : "8888"}`;
      keepLines(where, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }, session)], session);
      await using claude = inSession(where, session);
      expect(await call(claude, "run_bind", { plan })).toEqual(takenUp(where, run, plan));
      expect(begunOf(where, run)?.recordFolder).toBe(join(where.project, ".bionic/docs/record", folder));
    }
  });

  test("a run that is to begin again is recorded so", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    expect((await call(claude, "run_bind", { plan: NEW_PLAN, beginAgain: true })).failed).toBe(false);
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
    expect(await call(claude, "run_bind", { plan: OWN_PLAN })).toEqual(takenUp(where, PAYMENTS, OWN_PLAN, { step: 4, halt: "wait for the audit", instructions: ["I1: no new package"], waiting: ["Q1: Which colour?"] }));
    expect(lastOf(where)).toMatchObject({ session: ALONE, entry: { kind: "orchestrator-named", session: ALONE, direction: { how: "permission-prompt" } } });
  });

  test("where it cannot be told what waits for the principal, the run is taken up and the answer says so", async () => {
    const { where } = setOut([{ kind: "open-question-asked", question: idOf("open-question", "Q1"), words: "Which colour?", about: null }]);
    await using claude = inSession(where, ALONE);
    unlinkSync(join(where.project, OWN_PLAN));
    const { text, failed } = await call(claude, "run_bind", { plan: OWN_PLAN });
    expect([failed, text]).toEqual([false, says(takenUp(where, PAYMENTS, OWN_PLAN).text, String(wordingOfMessage({ message: "questions-not-known", facts: { run: PAYMENTS, fault: "the plan of the run payments was taken away while it was read" } })))]);
    expect(lastOf(where)?.entry).toMatchObject({ kind: "orchestrator-named", session: ALONE });
  });

  test("the session's own run is taken up with nothing to record", async () => {
    const { where } = setOut();
    const then = recorded(where, PAYMENTS, OF_PAYMENTS);
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await call(claude, "run_bind", { plan: OWN_PLAN })).toEqual(takenUp(where, PAYMENTS, OWN_PLAN));
    expect(recorded(where, PAYMENTS, OF_PAYMENTS)).toEqual(then);
  });

  test("a finished run is taken up again for a correction, and the session is its orchestrator", async () => {
    const { where } = setOut([[at(5), { kind: "run-closed", how: "finished", reason: null }]]);
    await using claude = inSession(where, ALONE);
    expect(await call(claude, "run_bind", { plan: OWN_PLAN })).toEqual(takenUp(where, PAYMENTS, OWN_PLAN, { isFinished: true }));
    expect(lastOf(where)?.entry).toMatchObject({ kind: "orchestrator-named", session: ALONE });
  });

  test("a run that was begun and never named a session is taken up where it was left", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    await call(claude, "run_bind", { plan: NEW_PLAN });
    writeFileSync(keptAt(where, runRecord.place, { run: NEW }), "");
    expect(await call(claude, "run_bind", { plan: NEW_PLAN })).toEqual(takenUp(where, NEW, NEW_PLAN));
    expect(entries(where, NEW).map(({ kind }) => kind)).toEqual(["orchestrator-named"]);
  });

  test("each of its rules refuses, and nothing is recorded then", async () => {
    const { where } = setOut();
    const open = [PAYMENTS, REFUNDS];
    const notOfProject = (plan: string): Told => ({ rule: "named-run-is-of-the-project", facts: { named: join(where.project, plan), open } });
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
    const CASES: readonly (readonly [ClaudeCode, string, Told])[] = [
      [inactive, NEW_PLAN, { rule: "no-work-in-inactive-session", facts: { session: inactive.session } }],
      ...[".bionic/docs/plans/none.plan.md", "elsewhere/shop.plan.md", ".bionic/docs/plans/a/b/deep.plan.md", ".bionic/docs/plans/notes.md"].map((plan) => [claude, plan, notOfProject(plan)] as const),
      [claude, `.bionic/docs/incidents/${PAYMENTS}.plan.md`, { rule: "run-name-is-free", facts: { plan: join(where.project, `.bionic/docs/incidents/${PAYMENTS}.plan.md`), run: PAYMENTS, taken: join(where.project, OWN_PLAN) } }],
      [claude, ".bionic/docs/plans/.plan.md", { rule: "run-name-is-free", facts: { plan: join(where.project, ".bionic/docs/plans/.plan.md"), run: "", taken: "" } }],
      [claude, ".bionic/docs/plans/latin.plan.md", { rule: "run-can-be-read", facts: { run: "latin", record: "absent", plan: "not-read" } }],
      [own, NEW_PLAN, { rule: "session-directs-one-open-run", facts: { asked: NEW, open: [PAYMENTS] } }],
      [own, `${REFUNDS}.plan.md`, { rule: "session-directs-one-open-run", facts: { asked: REFUNDS, open: [PAYMENTS] } }],
    ];
    const then = [PAYMENTS, REFUNDS].map((run) => recorded(where, run, OF_PAYMENTS));
    for (const [session, plan, told] of CASES) expect([plan, await call(session, "run_bind", { plan })]).toEqual([plan, refused(told)]);
    expect([PAYMENTS, REFUNDS].map((run) => recorded(where, run, OF_PAYMENTS))).toEqual(then);
    expect([NEW, "latin", "none", "deep", "notes"].map((run) => begunOf(where, run))).toEqual([null, null, null, null, null]);
  });

  test("a run that cannot be read holds up no other and is named in the answer, and where it would be this plan's own none is begun beside it", async () => {
    const { where } = setOut();
    writeFileSync(keptAt(where, runBegun.place, { run: REFUNDS }), "{ damaged");
    plan(where, `.bionic/docs/plans/${REFUNDS}.plan.md`);
    await using claude = inSession(where, ALONE);
    expect(await call(claude, "run_bind", { plan: `.bionic/docs/plans/${REFUNDS}.plan.md` })).toEqual(refused({ rule: "run-can-be-read", facts: { run: REFUNDS, record: "not-read", plan: "not-read" } }));
    const { text } = takenUp(where, NEW, NEW_PLAN);
    expect(await call(claude, "run_bind", { plan: NEW_PLAN })).toEqual({
      failed: false, text: says(text, String(wordingOfMessage({ message: "runs-not-read", facts: { runs: [`runs/${REFUNDS}/begun.json was not read: damaged`] } }))),
    });
  });

  test("a run that was given up is not taken up", async () => {
    const { where } = setOut([[at(5), { kind: "run-closed", how: "abandoned", reason: "no need" }]]);
    await using claude = inSession(where, ALONE);
    expect(await call(claude, "run_bind", { plan: OWN_PLAN })).toEqual(refused({ rule: "abandoned-run-is-not-resumed", facts: { run: PAYMENTS } }));
    expect(lastOf(where)?.entry.kind).toBe("run-closed");
  });

  test("the yes covers the move that was asked about and no other: what changed since is asked again", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    const moved = (session: string): RunEntry["entry"] => ({ kind: "orchestrator-named", session: idOf("session", session), direction: { how: "typed-command", said: "begin" } });
    const add = (entry: RunEntry["entry"]): void =>
      appendFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), `\n${write(runRecord, { at: at(9), core: CORE, session: idOf("session", OF_REFUNDS), call: null, override: null, entry })}`);

    const first = await before(claude, "run_bind", { plan: OWN_PLAN });
    add(moved(OF_REFUNDS));
    const why = { rule: "yes-covers-the-move", facts: { run: PAYMENTS, why: "another-session", from: OF_REFUNDS, asked: OF_PAYMENTS } } as const;
    expect(await claude.send("run_bind", { plan: OWN_PLAN }, first.id)).toEqual(refused(why));
    expect(lastOf(where)?.entry).toEqual(moved(OF_REFUNDS));

    // Asked about the beginning of a run that another session has begun since.
    const second = await before(claude, "run_bind", { plan: NEW_PLAN });
    await using other = inSession(where, "6f6c0d9e-1111-4222-8333-444455556666");
    keepLines(where, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }, other.session)], other.session);
    expect((await call(other, "run_bind", { plan: NEW_PLAN })).failed).toBe(false);
    expect(await claude.send("run_bind", { plan: NEW_PLAN }, second.id)).toEqual(refused({ rule: "yes-covers-the-move", facts: { run: NEW, why: "not-asked", from: other.session, asked: "" } }));
  });
});

describe("run resume", () => {
  test("the run of a handoff page is moved to this session, which is active from then on, and the page is named to be read", async () => {
    const { where } = twoRuns([{ kind: "step-taken", step: 4 }]);
    await using claude = inSession(where, ALONE);
    expect(await call(claude, "run_resume", { handoff: PAGE })).toEqual(takenUp(where, PAYMENTS, OWN_PLAN, { step: 4, page: join(where.project, PAGE) }));
    expect(lastOf(where)?.entry).toMatchObject({ kind: "orchestrator-named", session: ALONE, direction: { how: "permission-prompt" } });
    expect(inSessionRecord(where, ALONE)).toEqual([{ kind: "session-activated", page: "canonical-sdlc" }, { kind: "session-plan-set", plan: join(where.project, OWN_PLAN), run: idOf("run", PAYMENTS) }]);
  });

  test("the same call again says the same and records nothing more, also once the core was ended and started", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    const first = await call(claude, "run_resume", { handoff: PAGE });
    const then = recorded(where, PAYMENTS, ALONE);
    await claude.endCore();
    expect(await call(claude, "run_resume", { handoff: PAGE })).toEqual(first);
    expect(recorded(where, PAYMENTS, ALONE)).toEqual(then);
  });

  test("a page that was written outside a run resumes none, and says so", async () => {
    const { where } = twoRuns();
    keepPage(where, null, "alone.md");
    await using claude = inSession(where, ALONE);
    const { text, failed } = await call(claude, "run_resume", { handoff: "alone.md" });
    expect([failed, text]).toEqual([false, String(wordingOfRule({ rule: "handoff-resumes-nothing", facts: { file: join(where.project, "alone.md"), why: "no-run", run: "" } }))]);
    expect(existsSync(keptAt(where, sessionRecord.place, { session: ALONE }))).toBe(false);
  });

  test("each of its rules refuses, at the tool too where what it reads has changed since the principal was asked", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    await using own = inSession(where, OF_REFUNDS);
    const then = recorded(where, PAYMENTS, ALONE);
    expect(await call(own, "run_resume", { handoff: PAGE })).toEqual(refused({ rule: "session-directs-one-open-run", facts: { asked: PAYMENTS, open: [REFUNDS] } }));

    keepPage(where, PAYMENTS, "other.md");
    const { id } = await before(claude, "run_resume", { handoff: "other.md" });
    writeFileSync(join(where.project, "other.md"), "# Handoff\n");
    expect(await claude.send("run_resume", { handoff: "other.md" }, id)).toEqual(refused({ rule: "handoff-leads-to-a-run", facts: { file: join(where.project, "other.md"), why: "other-form" } }));
    expect(recorded(where, PAYMENTS, ALONE)).toEqual(then);

    const given = setOut([[at(5), { kind: "run-closed", how: "abandoned", reason: "no need" }]]).where;
    await using third = inSession(given, ALONE);
    expect(await call(third, "run_resume", { handoff: PAGE })).toEqual(refused({ rule: "abandoned-run-is-not-resumed", facts: { run: PAYMENTS } }));
  });
});

describe("the typed command", () => {
  const [PAGE_NAME = ""] = PAGES_THAT_TAKE_A_RUN_UP;
  const project = process.env["CLAUDE_PROJECT_DIR"];
  afterEach(() => { if (project === undefined) delete process.env["CLAUDE_PROJECT_DIR"]; else process.env["CLAUDE_PROJECT_DIR"] = project; });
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
    expect(await call(claude, "run_halt", { text: words })).toEqual(done({ message: "halt-recorded", facts: { run: PAYMENTS, words } }));
    const given = lastOf(where);
    expect(given).toMatchObject({ session: OF_PAYMENTS, entry: { kind: "halt-given", words, direction: { how: "permission-prompt", call: given?.call } } });
    await claude.endCore();
    expect(await call(claude, "run_continue", {})).toEqual(done({ message: "halt-was-ended", facts: { run: PAYMENTS } }));
    const ended = lastOf(where);
    expect(ended).toMatchObject({ entry: { kind: "halt-ended", direction: { how: "permission-prompt", call: ended?.call } } });
  });

  test("a halt with no words is refused, and so is the end of one that does not stand", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const then = entries(where);
    expect((await call(claude, "run_halt", { text: " \n" })).text).toContain("It cannot take what came as text.");
    expect(await halt(" \n", await calledIn(where))).toMatchObject({ did: false, says: [{ rule: "direction-has-words", facts: { given: "halt" } }] });
    expect(await call(claude, "run_continue", {})).toEqual(refused({ rule: "halt-stands-to-be-ended", facts: { run: PAYMENTS } }));
    expect(entries(where)).toEqual(then);
  });
});

describe("a word of the principal's that two calls take back at once", () => {
  const given = (tool: string) => ({ call: idOf("tool-call", tool), direction: directionFoundIn({ how: "permission-prompt", call: idOf("tool-call", tool), answer: { is: "question", question: "May it?", moves: null } }) });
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
      const result = await call(claude, "run_set", { setting, value });
      expect(lastOf(where)?.entry).toMatchObject({ kind: "setting-chosen", setting, value, direction: { how: "permission-prompt" } });
      expect(result).toEqual(done({ message: "setting-recorded", facts: { run: PAYMENTS, setting, value, document, lines: lines(`by the principal on ${day(where)}`) } }));
    }
  });

  test("takes a choice back with the lines that said it, and refuses where none was made", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    await call(claude, "run_set", { setting: "rigor", value: "single" });
    const lines = ["rigor: single", `rigor-override: by the principal on ${day(where)}`];
    await claude.endCore();
    expect(await call(claude, "run_set", { setting: "design", undo: true })).toEqual(refused({ rule: "setting-choice-stands-to-be-taken-back", facts: { setting: "design", standing: ["rigor"] } }));
    expect(await call(claude, "run_set", { setting: "rigor", undo: true })).toEqual(done({ message: "setting-taken-back", facts: { run: PAYMENTS, setting: "rigor", document: "plan", lines } }));
    expect(lastOf(where)?.entry).toMatchObject({ kind: "setting-withdrawn", setting: "rigor", direction: { how: "permission-prompt" } });
    const then = entries(where);
    expect(await call(claude, "run_set", { setting: "rigor", undo: true })).toEqual(refused({ rule: "setting-choice-stands-to-be-taken-back", facts: { setting: "rigor", standing: [] } }));
    expect(entries(where)).toEqual(then);
  });
});

describe("run declare-manual", () => {
  test("records what was done by hand and why, and asks nobody", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const given = { text: "pushed the tag", why: "the host was down" };
    const called = await claude.call(`${OWN_TOOL}run_declare-manual`, given);
    expect([called.asked, called.result]).toEqual([null, done({ message: "manual-action-recorded", facts: { run: PAYMENTS, action: given.text, why: given.why } })]);
    expect(lastOf(where)).toMatchObject({ call: called.id, entry: { kind: "manual-action", action: given.text, reason: given.why } });
  });

  test("with no action or no reason it is refused", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const then = entries(where);
    for (const [text, why, missing] of [["  ", "x", "action"], ["pushed", " ", "reason"]] as const) {
      expect((await call(claude, "run_declare-manual", { text, why })).text).toContain(`It cannot take what came as ${missing === "action" ? "text" : "why"}.`);
      expect(await declareManual({ action: text, reason: why }, await calledIn(where))).toMatchObject({ did: false, says: [{ rule: "manual-action-says-why", facts: { missing } }] });
    }
    expect(entries(where)).toEqual(then);
  });
});

// ---- a run takes its steps

const TESTS = "sh all-tests.sh";
/** The session that directs the run, in a repository whose plan is approved and whose run stands at step 4. Its shell has shown no failure. */
function atWork(more: readonly RunEntry["entry"][] = []): { readonly one: World; readonly head: string } {
  const one = repositoryWorld();
  const head = git(one.project, "rev-parse", "HEAD");
  put(join(one.project, ".bionic/config.yaml"), `regression-command: ${TESTS}\n`);
  beginRun(one, at(0), [
    "---", "canonical_sdlc_version: 15", "scale: wave", "rigor: double", "working-branch: main", `base-sha: ${head}`, "---", "## Tasks", "",
    "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |", "| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "",
  ].join("\n"));
  keepInRun(one, at(1), [...approvalOfPlan(one), { kind: "step-taken", step: 4 }, ...more]);
  keepLines(one, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }), lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) })]);
  return { one, head };
}
/** Adds that a test run passed to what the event before its call recorded of it. */
async function keepReport(one: World, toolCall: string, commit: string): Promise<void> {
  const [worktree, ...others] = await idsKept(testRuns.place, await storeOf(one));
  if (worktree === undefined || others.length > 0) throw new Error("the event before the call recorded no test run, or several");
  appendFileSync(keptAt(one, testRuns.place, { worktree }), lineOfARun(SESSION, toolCall, passedAt(commit)));
}
const lineOfARun = (session: string, toolCall: string, entry: TestRunEntry["entry"]): string =>
  `\n${write(testRuns, { at: at(8), core: CORE, session: idOf("session", session), call: idOf("tool-call", toolCall), override: null, entry })}`;
const passedAt = (commit: string): TestRunEntry["entry"] => ({ kind: "test-run-reported", report: { as: "passed" }, ran: maskCommand({ raw: TESTS }), state: { commit: idOf("commit", commit), clean: true } });
const notRun = (step: number): Told => ({ rule: "step-has-its-full-test-run", facts: { step, why: "never-run", ran: "" } });
const wasTried = (step: number, canBeTaken: boolean, ...told: readonly Told[]): string => says(String(wordingOfMessage({ message: "step-was-tried", facts: { step, canBeTaken } })), ...told.map((one) => String(wordingOfRule(one))));
const stepsOf = (one: World): readonly number[] => entries(one, RUN).flatMap((entry) => (entry.kind === "step-taken" ? [entry.step] : []));

describe("run advance", () => {
  const LIMIT = 60_000;
  test("a passing test run in a session that has shown no failure takes the run nowhere yet: the answer names `false`, and once the shell reported it as failed the same call counts that run", async () => {
    const { one, head } = atWork();
    await using claude = inSession(one, SESSION);
    expect(await call(claude, "run_advance", { steps: [5] })).toEqual(refused(notRun(5)));

    const { id, ran } = await claude.call("Bash", { command: TESTS }, { runs: () => shell.passed("all passed") });
    expect(ran).toBe(true);
    await keepReport(one, id, head);
    const unproved = await call(claude, "run_advance", { steps: [5] });
    expect(unproved).toEqual(refused(notRun(5), { rule: "passing-test-run-needs-a-shown-failure", facts: { commit: head, type: "false", shell: "not-shown" } }));
    expect(unproved.text).toContain("type `false` through the shell tool");
    await claude.endCore();
    expect(await call(claude, "run_advance", { steps: [5] })).toEqual(unproved);
    expect(stepsOf(one)).toEqual([4]);

    const failing = await claude.call("Bash", { command: "false" }, { runs: () => shell.failed(1) });
    keepLines(one, [lineOf(at(9), { kind: "failing-command-reported", shellCall: idOf("tool-call", failing.id), as: "failed" })]);
    expect(await call(claude, "run_advance", { steps: [5], dryRun: true })).toEqual({ failed: false, text: wasTried(5, true) });
    expect(await call(claude, "run_advance", { steps: [5] })).toEqual(done({ message: "step-was-taken", facts: { run: RUN, from: 4, step: 5 } }));
    expect(lastOf(one, RUN)).toMatchObject({ session: SESSION, entry: { kind: "step-taken", step: 5 } });
  }, LIMIT);

  test("where what the step needs cannot be read, the answer says what that is, and the run stays where it is", async () => {
    const { one } = atWork();
    await using claude = inSession(one, SESSION);
    const configuration = join(one.project, CONFIGURATION);
    const before = await call(claude, "run_advance", { steps: [5] });
    expect(before).toEqual(refused(notRun(5)));
    chmodSync(configuration, 0o000);
    const unread = { failed: true, text: String(wordingOfMessage({ message: "step-not-judged", facts: { run: RUN, step: 5, fault: "the configuration of the project cannot be read, so what it asks is not known" } })) };
    expect(await call(claude, "run_advance", { steps: [5] })).toEqual(unread);
    expect(await call(claude, "run_advance", { steps: [5, 6], dryRun: true })).toEqual(unread);
    chmodSync(configuration, 0o600);
    expect(await call(claude, "run_advance", { steps: [5] })).toEqual(before);
    expect(stepsOf(one)).toEqual([4]);
  }, LIMIT);

  test("a passing run of another session is not said to count by what this session's shell shows", async () => {
    const { one, head } = atWork();
    const configuration = digestOf(new Uint8Array(readFileSync(join(one.project, ".bionic/config.yaml"))));
    const intended = { kind: "test-run-intended", command: maskCommand({ raw: TESTS }), configuration, state: { commit: idOf("commit", head), clean: true } } as const;
    await using claude = inSession(one, SESSION);
    for (const [session, more] of [[ALONE, []], [SESSION, [{ rule: "passing-test-run-needs-a-shown-failure", facts: { commit: head, type: "false", shell: "not-shown" } }]]] as const) {
      put(keptAt(one, testRuns.place, { worktree: "w1" }), lineOfARun(session, "toolu_run", intended) + lineOfARun(session, "toolu_run", passedAt(head)));
      expect([session, await call(claude, "run_advance", { steps: [5] })]).toEqual([session, refused(notRun(5), ...more)]);
    }

    // A later run of a session whose shell loses a failure changes nothing of what is said of this one's.
    const record = keptAt(one, testRuns.place, { worktree: "w1" });
    const byOther = lineOfARun(ALONE, "toolu_other", intended) + lineOfARun(ALONE, "toolu_other", passedAt(head));
    appendFileSync(record, byOther);
    const reported = (as: "passed" | "failed"): void => keepLines(one, [lineOf(at(9), { kind: "failing-command-reported", shellCall: idOf("tool-call", "toolu_false"), as }, ALONE)], ALONE);
    const counts = "passed and does not count";
    reported("passed");
    expect((await call(claude, "run_advance", { steps: [5] })).text).toContain(`${counts} yet, because the shell of this session has not shown`);
    expect((await call(claude, "run_advance", { steps: [6] })).text).toContain(counts);
    // Once that other run counts the head passes, and what still stands against a step is no test run.
    reported("failed");
    const { text, failed } = await call(claude, "run_advance", { steps: [6] });
    expect([failed, text.includes(counts)]).toEqual([true, false]);
  }, LIMIT);

  test("where the run is already, nothing is recorded, also once the core was ended and started", async () => {
    const { one } = atWork();
    await using claude = inSession(one, SESSION);
    const there: Result = { text: String(wordingOfRule({ rule: "run-stands-at-the-step", facts: { step: 4 } })), failed: false };
    expect(await call(claude, "run_advance", { steps: [4] })).toEqual(there);
    await claude.endCore();
    expect(await call(claude, "run_advance", { steps: [4] })).toEqual(there);
    expect(stepsOf(one)).toEqual([4]);
  }, LIMIT);

  test("the step of the release is judged again where the run stands at it, for what it needs can have changed since", async () => {
    const { one } = atWork([{ kind: "step-taken", step: 8 }]);
    await using claude = inSession(one, SESSION);
    const { text, failed } = await call(claude, "run_advance", { steps: [8] });
    expect([failed, text.includes(String(wordingOfRule(notRun(8))))]).toEqual([true, true]);
    expect(stepsOf(one)).toEqual([4, 8]);
  }, LIMIT);

  test("tried, it says of each step whether it could be taken and why not, and records nothing", async () => {
    const { one } = atWork();
    await using claude = inSession(one, SESSION);
    const then = recorded(one, RUN, SESSION);
    expect(await call(claude, "run_advance", { steps: [4, 5], dryRun: true })).toEqual({
      failed: false, text: says(wasTried(4, true, { rule: "run-stands-at-the-step", facts: { step: 4 } }), wasTried(5, false, notRun(5))),
    });
    expect(recorded(one, RUN, SESSION)).toEqual(then);
  }, LIMIT);

  test("several steps are not taken together, none is no step, and the last is the close-out's", async () => {
    const { one } = atWork();
    await using claude = inSession(one, SESSION);
    expect(await call(claude, "run_advance", { steps: [4, 5] })).toEqual(refused({ rule: "several-steps-are-only-tried", facts: { steps: ["4", "5"] } }));
    for (const dryRun of [{}, { dryRun: true }]) expect((await call(claude, "run_advance", { steps: [], ...dryRun })).text).toContain("It cannot take what came as steps.");
    const last = await call(claude, "run_advance", { steps: [9] });
    expect([last.failed, last.text.startsWith(String(wordingOfRule({ rule: "last-step-is-the-close-outs", facts: { step: 9 } })))]).toEqual([true, true]);
    expect(stepsOf(one)).toEqual([4]);
  }, LIMIT);

  test("what the principal lets through of this call is passed over, and nothing else", async () => {
    const { one } = atWork();
    const working = { store: await storeOf(one), clock, over: new AbortController().signal };
    const called: Called = { ...working, call: idOf("tool-call", "toolu_direct"), folder: one.project, opened: [], asked: null, direction: null, caller: { session: idOf("session", SESSION), agent: null, run: idOf("run", RUN) } };
    const { did, says: against } = await advance({ steps: [5], isOnlyTried: false }, called);
    expect([did, against.length]).toEqual([false, 1]);
    const opened = against.flatMap((one): readonly Refusal[] => ("says" in one && one.says === "refuse" ? [one] : []));
    expect(await advance({ steps: [6], isOnlyTried: false }, { ...called, opened })).toMatchObject({ did: false });
    expect(await advance({ steps: [5], isOnlyTried: false }, { ...called, opened })).toMatchObject({ did: true, says: [{ message: "step-was-taken" }] });
  }, LIMIT);
});

// ---- what cannot be recorded

/** The answer to a call while one file or folder of the store takes no change. */
async function whileShut(path: string, act: () => Promise<Result>): Promise<Result> {
  const mode = statSync(path).mode;
  chmodSync(path, 0o500);
  try { return await act(); } finally { chmodSync(path, mode); }
}
describe("what cannot be recorded", () => {
  test("a run that could be taken up in part is said to be, with the part that is missing, and the same call then does the rest", async () => {
    const { where } = setOut();
    await using claude = inSession(where, ALONE);
    const kept = (part: "beginning" | "session"): string => String(wordingOfMessage({ message: "run-not-taken-up", facts: { run: NEW, part, fault: "|" } })).split("|")[0] ?? "";
    const bind = (): Promise<Result> => call(claude, "run_bind", { plan: NEW_PLAN });
    const none = await whileShut(join(where.git, "bionic-3/runs"), bind);
    expect([none.failed, none.text.startsWith(kept("beginning")), begunOf(where, NEW)]).toEqual([true, true, null]);
    const half = await whileShut(keptAt(where, sessionRecord.place, { session: ALONE }), bind);
    expect([half.failed, half.text.startsWith(kept("session")), entries(where, NEW).length]).toEqual([true, true, 1]);
    expect(await bind()).toEqual(takenUp(where, NEW, NEW_PLAN));
    expect(entries(where, NEW)).toHaveLength(1);

    const other = twoRuns().where;
    await using resuming = inSession(other, ALONE);
    const shut = (part: "activation" | "orchestrator"): string => String(wordingOfMessage({ message: "run-not-taken-up", facts: { run: PAYMENTS, part, fault: "|" } })).split("|")[0] ?? "";
    const resume = (): Promise<Result> => call(resuming, "run_resume", { handoff: PAGE });
    expect((await whileShut(join(other.git, "bionic-3/sessions"), resume)).text).toStartWith(shut("activation"));
    expect((await whileShut(keptAt(other, runRecord.place, { run: PAYMENTS }), resume)).text).toStartWith(shut("orchestrator"));
    expect((await resume()).failed).toBe(false);
  });

  test("a word of the principal's that could not be recorded is not said to be", async () => {
    const { where } = setOut();
    await using claude = inSession(where, OF_PAYMENTS);
    const halted = (): Promise<Result> => call(claude, "run_halt", { text: "stop" });
    const { text, failed } = await whileShut(keptAt(where, runRecord.place, { run: PAYMENTS }), halted);
    expect([failed, text.startsWith(String(wordingOfMessage({ message: "entry-not-recorded", facts: { run: PAYMENTS, fault: "|" } })).split("|")[0] ?? "?")]).toEqual([true, true]);
    expect((await halted()).failed).toBe(false);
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
      expect([tool, (await claude.send(tool, given, id)).failed]).toEqual([tool, true]);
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
      const answers: Result[] = [];
      for (const ends of [false, true]) {
        const { where } = setOut([HALTED]);
        await using claude = inSession(where, tool === "run_bind" || tool === "run_resume" ? ALONE : OF_PAYMENTS);
        const { id } = await before(claude, tool, given);
        if (ends) await claude.endCore();
        const { text, failed } = await claude.send(tool, given, id);
        answers.push({ failed, text: text.replaceAll(where.project, "") });
      }
      const [first, second] = answers;
      expect([tool, first?.failed, second]).toEqual([tool, false, first]);
    }
  }, 60_000);
});
