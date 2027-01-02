// The name of a run's one orchestrator session moves only on the principal's yes at the permission prompt: a process nobody attends
// changes nothing, and in a second attended session the name stays where it was until the prompt is answered.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { runOf } from "../../payload/ts/operations/runs.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World } from "../start/planted.ts";
import { keptAt } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { ALONE, before, inSession, left, OF_PAYMENTS, PAYMENTS, plainCall, REFUNDS, twoRuns } from "../support/two-runs.ts";
import { lineOf } from "./offered.ts";

const PRINT = { CLAUDE_CODE_ENTRYPOINT: "sdk-cli", CLAUDE_CODE_SESSION_ATTENDED: "0" };
const recordOf = (where: World): string => readFileSync(keptAt(where, runRecord.place, { run: PAYMENTS }), "utf8");
const orchestratorOf = async (where: World): Promise<string | null | undefined> => (await runOf(idOf("run", PAYMENTS), await storeOf(where)))?.orchestrator;
const moving = wordingOfRule({ rule: "moving-a-run-asks", facts: { run: PAYMENTS, from: OF_PAYMENTS } });
const bind = { plan: `${PAYMENTS}.plan.md` };
const resume = { handoff: "record/handoffs/2026-12-31-payments.md" };
function planOf(where: World): void {
  const plan = join(where.project, bind.plan);
  mkdirSync(dirname(plan), { recursive: true });
  writeFileSync(plan, "---\ntitle: payments\n---\n");
}

describe("NAMED", () => {
  test("in a process started in print mode neither the typed command nor the tool moves the name", async () => {
    const { where } = twoRuns();
    planOf(where);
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
    planOf(where);
    const then = recordOf(where);
    await using claude = inSession(where, ALONE);
    for (const plan of [bind.plan, join(where.project, bind.plan)]) {
      const { id, heard } = await before(claude, "run_bind", { plan });
      const [asked = "", ...more] = heard.reasons;
      expect([plan, heard.decision, more]).toEqual([plan, "asked", []]);
      expect(asked).toStartWith("bionic: Do this on your word? ");
      expect(asked).toEndWith(`\n\n${moving}`);
      expect(left(where, id)).toMatchObject({ run: null, answer: { is: "question", question: heard.reasons.join("\n\n") } });
    }
    for (const [tool, given] of [["run_bind", bind], ["run_resume", resume]] as const) {
      expect((await before(claude, tool, given)).heard.decision).toBe("asked");
      expect([tool, (await claude.call(`${OWN_TOOL}${tool}`, given, { answers: "person-no" })).ran]).toEqual([tool, false]);
      expect([tool, (await claude.call(`${OWN_TOOL}${tool}`, given, { answers: "another-hook" })).ran]).toEqual([tool, false]);
      expect([recordOf(where) === then, await orchestratorOf(where)]).toEqual([true, OF_PAYMENTS]);
      // The yes brings the call to its tool, which then has the name to move.
      expect([tool, (await claude.call(`${OWN_TOOL}${tool}`, given, { answers: "person-yes" })).ran]).toEqual([tool, true]);
    }
  });

  test("a plan is looked for from the folder the call is made in, by where its path leads", async () => {
    const { where } = twoRuns();
    planOf(where);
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
    planOf(where);
    writeFileSync(keptAt(where, runBegun.place, { run: REFUNDS }), "{ damaged");
    const unread = [wordingOfMessage({ message: "runs-not-read", facts: { runs: [`runs/${REFUNDS}/begun.json was not read: damaged`] } })];
    await using own = inSession(where, OF_PAYMENTS);
    await using other = inSession(where, ALONE);
    for (const [claude, plan, moves] of [[own, bind.plan, false], [other, bind.plan, true], [other, "new.plan.md", false]] as const) {
      const { heard } = await before(claude, "run_bind", { plan });
      expect([plan, heard.decision, heard.reasons.join().endsWith(moving), heard.context]).toEqual([plan, "asked", moves, unread]);
    }
  });

  test("nobody is asked about moving a run that the session directs itself, that none directs yet or that is closed, and an agent is asked nothing", async () => {
    const { where, agents } = twoRuns();
    planOf(where);
    await using own = inSession(where, OF_PAYMENTS);
    await using other = inSession(where, ALONE);
    /** What is asked of the beginning of a run, and nothing beside it. */
    const alone = (given: string): readonly string[] => [`bionic: Do this on your word? ${lineOf("run_bind").says}\n${given}\nIt is done once if you approve, and not at all if you decline.`];
    expect((await before(own, "run_bind", bind)).heard.reasons).toEqual(alone(`plan: "${bind.plan}"`));
    expect((await before(other, "run_bind", { plan: "new.plan.md" })).heard.reasons).toEqual(alone('plan: "new.plan.md"'));
    expect((await before(own, "run_bind", plainCall("run_bind"), agents[0])).heard.decision).toBe("refused");
    const over = twoRuns([[at(5), { kind: "run-closed", how: "finished", reason: null }]]);
    await using after = inSession(over.where, ALONE);
    expect((await before(after, "run_bind", { ...bind, beginAgain: true })).heard.reasons).toEqual(alone(`plan: "${bind.plan}"\nbeginAgain: true`));
  });
});
