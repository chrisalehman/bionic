// The name of a run's one orchestrator session moves only on the principal's yes at the permission prompt: a process nobody attends
// changes nothing, and in a second attended session the name stays where it was until the prompt is answered.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdirSync, readFileSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { runOf } from "../../payload/ts/operations/runs.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World } from "../start/planted.ts";
import { keepLines, keptAt, lineOf as sessionLine } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { ALONE, before, inSession, keepPage, left, OF_PAYMENTS, PAGE, PAYMENTS, plainCall, REFUNDS, turnedAway, twoRuns } from "../support/two-runs.ts";
import { lineOf } from "./offered.ts";

const PRINT = { CLAUDE_CODE_ENTRYPOINT: "sdk-cli", CLAUDE_CODE_SESSION_ATTENDED: "0" };
const recordOf = (where: World): string => readFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), "utf8");
const orchestratorOf = async (where: World): Promise<string | null | undefined> => (await runOf(idOf("run", PAYMENTS), await storeOf(where)))?.orchestrator;
const moving = wordingOfRule({ rule: "moving-a-run-asks", facts: { run: PAYMENTS, from: OF_PAYMENTS } });
const bind = { plan: `${PAYMENTS}.plan.md` };
const resume = { handoff: PAGE };

describe("NAMED", () => {
  test("in a process started in print mode neither the typed command nor the tool moves the name", async () => {
    const { where } = twoRuns();
    const then = recordOf(where);
    await using claude = inSession(where, ALONE, { env: PRINT });
    for (const [page, words] of [["bionic:canonical-sdlc", bind.plan], ["bionic:handoff", resume.handoff]] as const) {
      await claude.happened("UserPromptExpansion", page, { command_args: words });
      await claude.happened("UserPromptSubmit", null, { prompt: `/${page} ${words}` });
    }
    for (const [tool, given] of [["run_bind", bind], ["run_resume", resume]] as const) {
      const called = await claude.call(`${OWN_TOOL}${tool}`, given);
      // It asks, and nobody is there to answer.
      expect([tool, called.before.decision, called.ran, called.result.failed]).toEqual([tool, "asked", false, true]);
    }
    expect([recordOf(where) === then, await orchestratorOf(where)]).toEqual([true, OF_PAYMENTS]);
  });

  test("in a second attended session the prompt names the run and the session that directs it, and the name stays until the prompt is answered", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    for (const [tool, given] of [["run_bind", bind], ["run_bind", { plan: join(where.project, bind.plan) }], ["run_resume", resume], ["run_resume", { handoff: join(where.project, PAGE) }]] as const) {
      const { id, heard } = await before(claude, tool, given);
      const [asked = "", ...more] = heard.reasons;
      expect([given, heard.decision, more]).toEqual([given, "asked", []]);
      expect(asked).toStartWith("bionic: Do this on your word? ");
      expect(asked).toEndWith(`\n\n${moving}`);
      expect(left(where, id)).toMatchObject({ run: null, folder: where.project, answer: { is: "question", question: heard.reasons.join("\n\n"), moves: { run: PAYMENTS, from: OF_PAYMENTS } } });
    }
    for (const [tool, given] of [["run_bind", bind], ["run_resume", resume]] as const) {
      const { where } = twoRuns();
      keepLines(where, [sessionLine(at(0), { kind: "session-activated", page: "canonical-sdlc" }, ALONE)], ALONE);
      const then = recordOf(where);
      await using claude = inSession(where, ALONE);
      expect((await before(claude, tool, given)).heard.decision).toBe("asked");
      expect([tool, (await claude.call(`${OWN_TOOL}${tool}`, given, { answers: "person-no" })).ran]).toEqual([tool, false]);
      expect([tool, (await claude.call(`${OWN_TOOL}${tool}`, given, { answers: "another-hook" })).ran]).toEqual([tool, false]);
      expect([recordOf(where) === then, await orchestratorOf(where)]).toEqual([true, OF_PAYMENTS]);
      expect([tool, (await claude.call(`${OWN_TOOL}${tool}`, given, { answers: "person-yes" })).ran, await orchestratorOf(where)]).toEqual([tool, true, ALONE]);
    }
  });

  test("a page written outside a run asks nothing about moving one, and neither does a page of a run that is closed or that the session directs", async () => {
    const { where } = twoRuns();
    keepPage(where, null, "alone.md");
    const asked = (handoff: string): readonly string[] => [`bionic: Do this on your word? ${lineOf("run_resume").says}\nhandoff: "${handoff}"\nIt is done once if you approve, and not at all if you decline.`];
    await using other = inSession(where, ALONE);
    expect((await before(other, "run_resume", { handoff: "alone.md" })).heard.reasons).toEqual(asked("alone.md"));
    await using own = inSession(where, OF_PAYMENTS);
    expect((await before(own, "run_resume", resume)).heard.reasons).toEqual(asked(PAGE));
    for (const how of ["finished", "abandoned"] as const) {
      const over = twoRuns([[at(5), { kind: "run-closed", how, reason: null }]]);
      await using after = inSession(over.where, ALONE);
      expect([how, (await before(after, "run_resume", resume)).heard.reasons]).toEqual([how, asked(PAGE)]);
    }
  });

  test("a handoff whose run cannot be told is refused, and nobody is asked", async () => {
    const { where } = twoRuns();
    const put = (page: string, text: string): string => { writeFileSync(join(where.project, page), text); return page; };
    const head = (members: Readonly<Record<string, unknown>>): string => `<!-- ${JSON.stringify({ format: "rendered-document", version: 1, ...members })} -->\n# Handoff\n`;
    mkdirSync(join(where.project, "folder"));
    symlinkSync(join(where.project, PAGE), join(where.project, "link.md"));
    keepPage(where, "invoices", "of-another-project.md");
    await using claude = inSession(where, ALONE);
    const why = async (handoff: string): Promise<readonly [decision: string, reasons: readonly string[], left: string | undefined]> => {
      const { id, heard } = await before(claude, "run_resume", { handoff });
      return [heard.decision, heard.reasons, left(where, id)?.answer.is];
    };
    const refused = (page: string, reason: "no-file" | "other-form" | "no-plan"): Awaited<ReturnType<typeof why>> =>
      ["refused", [wordingOfRule({ rule: "handoff-leads-to-a-run", facts: { file: join(where.project, page), why: reason } })], "refusal"];
    for (const [page, reason] of [
      ["none.md", "no-file"], ["folder", "no-file"], ["link.md", "no-file"],
      [put("words.md", "# Handoff\n\nGo on with payments.\n"), "other-form"],
      // As 2.16.0 writes it.
      [put("earlier.md", `bionic-handoff/v1\nHandoff · shop\n\nplan: ${bind.plan}\n`), "other-form"],
      // Of this form but for the run, which is not the same as one of no run.
      [put("no-member.md", head({ document: "handoff" })), "other-form"],
      [put("brief.md", head({ document: "brief" })), "other-form"],
      ["of-another-project.md", "no-plan"],
    ] as const) expect([page, await why(page)]).toEqual([page, refused(page, reason)]);

    renameSync(join(where.project, bind.plan), join(where.project, "moved.plan.md"));
    expect(await why(PAGE)).toEqual(refused(PAGE, "no-plan"));
    renameSync(join(where.project, "moved.plan.md"), join(where.project, bind.plan));
    expect((await why(PAGE))[0]).toBe("asked");
    writeFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), "\n{ damaged\n");
    expect(await why(PAGE)).toEqual(["refused", [wordingOfRule({ rule: "run-can-be-read", facts: { run: PAYMENTS, record: "not-read", plan: "read" } })], "refusal"]);
  });

  test("a handoff page that is there and cannot be read is refused with what the disk said of it, and nobody is asked", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    expect((await before(claude, "run_resume", resume)).heard.decision).toBe("asked");
    chmodSync(join(where.project, PAGE), 0);
    const { id, heard } = await before(claude, "run_resume", resume);
    const file = join(where.project, PAGE);
    expect([heard.decision, heard.reasons, left(where, id)?.answer.is]).toEqual(["refused", [wordingOfRule({ rule: "handoff-leads-to-a-run", facts: { file, why: "not-read", cause: `it cannot be told what stands at ${file}: EACCES` } })], "refusal"]);
  });

  test("a call with arguments its tool does not take is the tool's to refuse: nobody is asked, and no page is looked for", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    for (const [tool, given] of [["run_bind", bind], ["run_resume", resume], ["run_resume", { handoff: "none.md" }]] as const) {
      const { heard } = await before(claude, tool, { ...given, invented: "zzz" });
      expect([given, heard.decision, heard.reasons]).toEqual([given, "none", []]);
    }
  });

  test("a plan is looked for from the folder the call is made in, by where its path leads", async () => {
    const { where } = twoRuns();
    mkdirSync(join(where.project, "docs/plans"), { recursive: true });
    await using claude = inSession(where, ALONE);
    const asked = async (cwd: string, plan: string): Promise<string> => (await claude.happened("PreToolUse", `${OWN_TOOL}run_bind`, { tool_input: { plan }, tool_use_id: `toolu_from_${plan.length}`, cwd })).reasons.join();
    expect(await asked(join(where.project, "docs/plans"), `../../${bind.plan}`)).toEndWith(`\n\n${moving}`);
    expect(await asked(join(where.project, "docs/plans"), bind.plan)).not.toContain(moving);
    expect(await asked(where.project, `no-such-folder/../${bind.plan}`)).toEndWith(`\n\n${moving}`);
    expect(await asked(where.project, `${bind.plan}/../another.plan.md`)).not.toContain(moving);
  });

  test("a run that cannot be read holds up no other: a run is begun or moved as before, and Claude is told which cannot be read", async () => {
    const { where } = twoRuns();
    writeFileSync(keptAt(where, runBegun.place, { run: REFUNDS }), "{ damaged");
    const unread = [wordingOfMessage({ message: "runs-not-read", facts: { runs: [`runs/${REFUNDS}/begun.json was not read: damaged`] } })];
    await using own = inSession(where, OF_PAYMENTS);
    await using other = inSession(where, ALONE);
    for (const [claude, plan, moves] of [[own, bind.plan, false], [other, bind.plan, true], [other, "new.plan.md", false]] as const) {
      const { heard } = await before(claude, "run_bind", { plan });
      expect([plan, heard.decision, heard.reasons.join().endsWith(moving), heard.context]).toEqual([plan, "asked", moves, unread]);
    }
  });

  test("a run that is there and cannot be read is not taken up, by its plan or by its page, in its own session or another, and nobody is asked", async () => {
    const calls = [["run_bind", bind], ["run_resume", resume]] as const;
    const not = (reading: { readonly record: "read" | "not-read"; readonly plan: "read" | "not-read" }): string => wordingOfRule({ rule: "run-can-be-read", facts: { run: PAYMENTS, ...reading } });
    async function refused(where: World, reason: string): Promise<void> {
      await using own = inSession(where, OF_PAYMENTS);
      await using other = inSession(where, ALONE);
      for (const claude of [own, other]) for (const [tool, given] of calls) {
        const { id, heard } = await before(claude, tool, given);
        expect([tool, heard.decision, heard.reasons]).toEqual([tool, "refused", [reason]]);
        expect(left(where, id)).toMatchObject({ answer: { is: "refusal", rules: ["run-can-be-read"] } });
      }
    }
    const damaged = twoRuns().where;
    writeFileSync(keptAt(damaged, runRecord.place, { run: PAYMENTS }), "\n{ damaged\n");
    await refused(damaged, not({ record: "not-read", plan: "read" }));
    // The other run is taken up as ever.
    await using alone = inSession(damaged, ALONE);
    expect((await before(alone, "run_bind", { plan: `${REFUNDS}.plan.md` })).heard.decision).toBe("asked");
    const planless = twoRuns().where;
    renameSync(join(planless.project, bind.plan), join(planless.project, "moved.plan.md"));
    mkdirSync(join(planless.project, bind.plan));
    await refused(planless, not({ record: "read", plan: "not-read" }));
  });

  test("where it cannot be told where the path of a plan leads, nobody is asked about it", async () => {
    const { where } = twoRuns();
    symlinkSync(join(where.project, bind.plan), join(where.project, "link.plan.md"));
    symlinkSync(join(where.project, "round.plan.md"), join(where.project, "round.plan.md"));
    await using claude = inSession(where, ALONE);
    const { heard } = await before(claude, "run_bind", { plan: "link.plan.md" });
    expect([heard.decision, heard.reasons.join().endsWith(moving)]).toEqual(["asked", true]);
    expect((await before(claude, "run_bind", { plan: "round.plan.md" })).heard.decision).toBe("refused");
  });

  test("where it cannot be listed which runs there are, none is begun or taken up, and nobody is asked", async () => {
    const { where } = twoRuns();
    const runs = dirname(dirname(keptAt(where, runRecord.place, { run: PAYMENTS })));
    await using claude = inSession(where, ALONE);
    const decided = async (): Promise<readonly string[]> =>
      Promise.all(([["run_bind", bind], ["run_bind", { plan: "new.plan.md" }], ["run_resume", resume]] as const).map(async ([tool, given]) => (await before(claude, tool, given)).heard.decision));
    expect(await decided()).toEqual(["asked", "asked", "asked"]);
    chmodSync(runs, 0);
    try {
      expect(await decided()).toEqual(["refused", "refused", "refused"]);
    } finally {
      chmodSync(runs, 0o700);
    }
  });

  test("nobody is asked about moving a run that the session directs itself, that none directs yet or that is closed, and an agent is asked nothing", async () => {
    const { where, agents } = twoRuns();
    await using own = inSession(where, OF_PAYMENTS);
    await using other = inSession(where, ALONE);
    /** What is asked of the beginning of a run, and nothing beside it. */
    const alone = (given: string): readonly string[] => [`bionic: Do this on your word? ${lineOf("run_bind").says}\n${given}\nIt is done once if you approve, and not at all if you decline.`];
    const direct = await before(own, "run_bind", bind);
    expect(direct.heard.reasons).toEqual(alone(`plan: "${bind.plan}"`));
    expect(left(where, direct.id)?.answer).toMatchObject({ is: "question", moves: null });
    expect((await before(other, "run_bind", { plan: "new.plan.md" })).heard.reasons).toEqual(alone('plan: "new.plan.md"'));
    for (const tool of ["run_bind", "run_resume"] as const) expect([tool, (await before(own, tool, plainCall(tool), agents[0])).heard.reasons]).toEqual([tool, [turnedAway(tool, "agent")]]);
    const over = twoRuns([[at(5), { kind: "run-closed", how: "finished", reason: null }]]);
    await using after = inSession(over.where, ALONE);
    expect((await before(after, "run_bind", { ...bind, beginAgain: true })).heard.reasons).toEqual(alone(`plan: "${bind.plan}"\nbeginAgain: true`));
  });
});
