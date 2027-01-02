// A project in which bionic 2.x left a run open: each tool and each typed command that would begin or resume a run there says so in one
// sentence, binds nothing and leaves every file as it was, until the principal has the run begun again here. The shell itself leaves the runs.
import "../preload.ts";
import { afterEach, describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, realpathSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { read } from "../../payload/ts/formats/format.ts";
import { sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { PAGES_THAT_TAKE_A_RUN_UP, takeUpTyped } from "../../payload/ts/operations/tools/run-course.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { fileAt, FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World, world } from "../start/planted.ts";
import type { Called, ClaudeCode } from "../stub/claude-code.ts";
import { type EarlierState, leftByShell, logByShell } from "../support/earlier-run.ts";
import { keepRun } from "../support/recorded-run.ts";
import { keepLines, keptAt, lineOf } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { put } from "../support/run-on-disk.ts";
import { answer, answerOf, call, not, ruled } from "../support/tool-answers.ts";
import { ALONE, before, inSession } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

const SHOP = ".bionic/docs/plans/shop.plan.md";
const TEXT = "---\ntitle: a plan\n---\n";

/** A project with a plan, and a session that is active in it and directs no run. */
function setOut(...plans: readonly string[]): World {
  const where = world();
  for (const plan of [SHOP, ...plans]) put(join(where.project, plan), TEXT);
  keepLines(where, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }, ALONE)], ALONE);
  return where;
}
/** Has the shell leave the run of a plan, and gives the path of its log. */
function left(where: World, state: EarlierState, plan = SHOP): string {
  const log = logByShell(where.project, join(where.project, plan));
  mkdirSync(dirname(log), { recursive: true });
  return leftByShell(where.project, log, state);
}
/** Every file of a folder with its text, but for what this version keeps for itself. */
function filesOf(top: string): Readonly<Record<string, string>> {
  return Object.fromEntries(readdirSync(top, { recursive: true, withFileTypes: true }).filter((one) => one.isFile()).map(({ parentPath, name }) => join(parentPath, name))
    .filter((path) => !path.includes("/bionic-3/") && !path.includes("/.bionic/state/")).map((path) => [path, readFileSync(path, "utf8")]));
}
const begunOf = (where: World, run = "shop"): boolean => existsSync(keptAt(where, runBegun.place, { run }));
const sessionOf = (where: World): string => readFileSync(keptAt(where, sessionRecord.place, { session: ALONE }), "utf8");
const isOpen = (where: World, plan = SHOP): string => ruled("no-run-beside-an-open-earlier-one", { plan: join(where.project, plan), why: "open" });
const bind = (claude: ClaudeCode, plan = SHOP, beginAgain = false): Promise<Called> => call(claude, "run_bind", beginAgain ? { plan, beginAgain } : { plan });
/** Refused in these words by the event, so that the principal was not asked and the tool did not run. */
const expectRefused = ({ before: { decision, reasons }, asked, ran }: Called, words: string): void => expect({ decision, reasons, asked, ran }).toEqual({ decision: "refused", reasons: [words], asked: null, ran: false });
/** Put to the principal, and then done. */
const expectBegun = ({ asked, result: { failed } }: Called): void => expect([asked === null, failed]).toEqual([false, false]);

describe("RECOGNISED", () => {
  for (const [form, state] of [["whose file of the state says so", "open"], ["whose log has no such file beside it", "none"]] as const) {
    test(`an open run ${form} is refused in one sentence before the principal is asked, and nothing is bound or changed`, async () => {
      const where = setOut();
      left(where, state);
      const [files, session] = [filesOf(where.project), sessionOf(where)];
      expect(Object.keys(files).some((path) => path.includes("/bionic-seal/"))).toBe(true);
      await using claude = inSession(where, ALONE);
      expectRefused(await bind(claude), isOpen(where));
      expect([filesOf(where.project), sessionOf(where), begunOf(where)]).toEqual([files, session, false]);
    });
  }

  test("the sentence is one, and names the plan, 2.x and the call that begins the run again", () => {
    const said = ruled("no-run-beside-an-open-earlier-one", { plan: "/p/shop.plan.md", why: "open" });
    for (const part of ["/p/shop.plan.md", "bionic 2.x", "run_bind", "beginAgain"]) expect(said).toContain(part);
    expect(said.match(/\.(?:\s|$)/g)).toHaveLength(1);
  });

  test("one that 2.x opened after the principal was asked is refused by the tool itself", async () => {
    const where = setOut();
    await using claude = inSession(where, ALONE);
    const { id, heard } = await before(claude, "run_bind", { plan: SHOP });
    expect(heard.decision).toBe("asked");
    left(where, "open");
    const { text, failed } = await claude.send("run_bind", { plan: SHOP }, id);
    expect([text, failed] as const).toEqual(not(isOpen(where)));
    expect(begunOf(where)).toBe(false);
  });

  test("on the principal's direction it begins again here, is not refused a second time, and the files of 2.x stay as they were", async () => {
    const where = setOut();
    left(where, "open");
    const files = filesOf(where.project);
    await using claude = inSession(where, ALONE);
    const called = await bind(claude, SHOP, true);
    expectBegun(called);
    expect(valueOf(read(runBegun, { ok: true, value: new Uint8Array(readFileSync(keptAt(where, runBegun.place, { run: "shop" }))) }))).toMatchObject({ found: true, value: { beginsAgain: true } });
    expect(answerOf(await bind(claude))).toEqual(answerOf(called));
    expect(filesOf(where.project)).toEqual(files);
  });
  test("where the principal says no to that, nothing begins", async () => {
    const where = setOut();
    left(where, "open");
    await using claude = inSession(where, ALONE);
    const called = await call(claude, "run_bind", { plan: SHOP, beginAgain: true }, "person-no");
    expect([called.asked === null, begunOf(where)]).toEqual([false, false]);
  });

  for (const state of ["delivered", "abandoned"] as const) {
    test(`a run that 2.x ended holds none up: ${state}`, async () => {
      const where = setOut();
      const log = left(where, state);
      expect(readFileSync(log.replace(/\.log$/, ".keys"), "utf8")).toContain(`state=${state}\n`);
      await using claude = inSession(where, ALONE);
      expectBegun(await bind(claude));
      expect(begunOf(where)).toBe(true);
    });
  }
  test("neither does a project 2.x never ran in, nor an open run of another plan", async () => {
    for (const others of [[], [".bionic/docs/plans/shop-2.plan.md"]]) {
      const where = setOut(...others);
      for (const plan of others) left(where, "open", plan);
      await using claude = inSession(where, ALONE);
      expectBegun(await bind(claude));
      expect(begunOf(where)).toBe(true);
    }
  });

  test("the plan of an epic, and one whose name no run can have as it is, are known by the record folder 2.x keeps for them", async () => {
    const plans = [".bionic/docs/plans/epic-7/epic.plan.md", ".bionic/docs/incidents/v2.16 fix.plan.md"];
    const where = setOut(...plans);
    for (const plan of plans) left(where, "open", plan);
    await using claude = inSession(where, ALONE);
    for (const plan of plans) expectRefused(await bind(claude, plan), isOpen(where, plan));
  });

  test("another file of that name is not the plan 2.x knows: each is answered as it is where 2.x left nothing", async () => {
    const where = setOut("elsewhere/shop.plan.md", ".bionic/docs/incidents/held.plan.md", ".bionic/docs/plans/held.plan.md");
    left(where, "open");
    left(where, "open", ".bionic/docs/incidents/held.plan.md");
    keepRun(where, "held", { at: at(0), plan: ".bionic/docs/plans/held.plan.md", entries: [] });
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "run_bind", { plan: "elsewhere/shop.plan.md" })).toEqual(not(ruled("named-run-is-of-the-project", { named: join(where.project, "elsewhere/shop.plan.md"), open: ["held"] })));
    expect(await answer(claude, "run_bind", { plan: ".bionic/docs/incidents/held.plan.md" })).toEqual(not(ruled("run-name-is-free", {
      plan: join(where.project, ".bionic/docs/incidents/held.plan.md"), run: "held", taken: join(where.project, ".bionic/docs/plans/held.plan.md"),
    })));
  });

  test("what 2.x left and cannot be read is no missing run: that is said with its path, and the principal's direction goes past it", async () => {
    const where = setOut();
    const keys = left(where, "delivered").replace(/\.log$/, ".keys");
    chmodSync(keys, 0);
    await using claude = inSession(where, ALONE);
    expectRefused(await bind(claude), ruled("no-run-beside-an-open-earlier-one", { plan: join(where.project, SHOP), why: "not-read", path: keys, cause: "EACCES" }));
    expect(begunOf(where)).toBe(false);
    expectBegun(await bind(claude, SHOP, true));
    chmodSync(keys, 0o600);
  });

  test("without a git folder the log in the plan's record folder is the sign", async () => {
    const { claudeHome, git } = world();
    const project = realpathSync(mkdtempSync(join(tmpdir(), "no-git-")));
    const where: World = { project, git, claudeHome };
    for (const plan of [SHOP, ".bionic/docs/plans/free.plan.md"]) put(join(project, plan), TEXT);
    const log = logByShell(project, join(project, SHOP));
    put(log, "");
    await using claude = inSession(where, ALONE);
    expectRefused(await bind(claude), isOpen(where));
    await using other = inSession(where, ALONE.replace("7b", "8b"));
    for (const [session, plan, again] of [[claude, SHOP, true], [other, ".bionic/docs/plans/free.plan.md", false]] as const) {
      await session.happened("PreToolUse", "Skill", { tool_input: { skill: "bionic:canonical-sdlc" }, tool_use_id: `toolu_skill_${again}` });
      expectBegun(await bind(session, plan, again));
    }
    expect(readFileSync(log, "utf8")).toBe("");
  });

  test("a handoff page that 2.x wrote is not gone on from", async () => {
    const where = setOut();
    left(where, "open");
    const first = "bionic-handoff/v1";
    expect(fileAt(FINAL_BUILD, "payload/scripts/lib/handoff.sh")).toContain(`= "${first}" ]`);
    const page = ".bionic/docs/record/handoffs/2026-12-30-shop.md";
    put(join(where.project, page), `${first}\n# Handoff\n`);
    const files = filesOf(where.project);
    await using claude = inSession(where, ALONE);
    expectRefused(await call(claude, "run_resume", { handoff: page }), ruled("handoff-leads-to-a-run", { file: join(where.project, page), why: "other-form" }));
    expect([filesOf(where.project), begunOf(where)]).toEqual([files, false]);
  });

  describe("the typed command", () => {
    const [PAGE = ""] = PAGES_THAT_TAKE_A_RUN_UP;
    const project = process.env["CLAUDE_PROJECT_DIR"];
    afterEach(() => { if (project === undefined) delete process.env["CLAUDE_PROJECT_DIR"]; else process.env["CLAUDE_PROJECT_DIR"] = project; });
    test("is refused in the same words, and leaves the session as it was", async () => {
      const where = setOut();
      left(where, "open");
      const session = sessionOf(where);
      process.env["CLAUDE_PROJECT_DIR"] = where.project;
      const typed = { fits: "typed-command", said: `${PAGE} ${SHOP}` } as const;
      const said = await takeUpTyped({ session: idOf("session", ALONE), folder: where.project, typed }, { store: await storeOf(where), clock, over: new AbortController().signal });
      expect(said).toMatchObject({ did: false, says: [{ rule: "no-run-beside-an-open-earlier-one", facts: { plan: join(where.project, SHOP), why: "open" } }] });
      expect([sessionOf(where), begunOf(where)]).toEqual([session, false]);
    });
  });
});
