// A run names the one session that directs it. The main thread of any other session is another session: each tool that is the
// orchestrator's alone is refused to it, and it is served what only reads and what is for anyone.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { directedBy, keepRun } from "../support/recorded-run.ts";
import { at } from "../support/rule-cases.ts";
import { ALONE, before, FORGED, inSession, keepAgent, left, OF_PAYMENTS, OF_REFUNDS, PAYMENTS, plainCall, REFUNDS, turnedAway, twoRuns } from "../support/two-runs.ts";
import { toolsThat } from "./offered.ts";

const ORCHESTRATORS = toolsThat(({ mayCall }) => mayCall === "orchestrator");
const READING = toolsThat(({ onlyReads }) => onlyReads);

describe("ORCHESTRATOR", () => {
  test("another session's main thread is refused each tool of the orchestrator alone, and is served those that only read", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    expect([ORCHESTRATORS.length, READING.length]).toEqual([55, 32]);
    for (const name of ORCHESTRATORS) expect([name, (await before(claude, name, plainCall(name))).heard.reasons]).toEqual([name, [turnedAway(name, "another-session")]]);
    for (const name of READING) expect([name, (await before(claude, name, plainCall(name))).heard.decision]).toEqual([name, "none"]);
    expect(turnedAway("task_start", "another-session")).toBe("bionic: task_start did nothing, because only the orchestrator of the run may call it, and this session directs no open run.");
  }, 60_000);

  test("once the run names another session the one before is another session, and its agents keep their entries", async () => {
    const { where, agents: [agent = FORGED] } = twoRuns([[at(5), directedBy(ALONE, OF_PAYMENTS)]]);
    await using old = inSession(where, OF_PAYMENTS);
    await using now = inSession(where, ALONE);
    expect((await before(old, "task_start", plainCall("task_start"))).heard.reasons).toEqual([turnedAway("task_start", "another-session")]);
    const taken = await before(now, "task_start", plainCall("task_start"));
    expect<unknown>([taken.heard.decision, left(where, taken.id)?.run]).toEqual(["none", PAYMENTS]);
    const own = await before(old, "task_brief", plainCall("task_brief"), agent);
    expect<unknown>([own.heard.decision, left(where, own.id)?.run]).toEqual(["none", PAYMENTS]);
  });

  test("a session keeps its run once that is closed, so that it can open it again", async () => {
    const { where } = twoRuns([[at(5), { kind: "run-closed", how: "abandoned", reason: null }]]);
    await using claude = inSession(where, OF_PAYMENTS);
    const { id, heard } = await before(claude, "run_reopen", {});
    expect<unknown>([heard.decision, left(where, id)?.run]).toEqual(["none", PAYMENTS]);
  });

  test("where the records name one session for two open runs its calls are for neither, and it is told of both", async () => {
    const { where } = twoRuns();
    keepRun(where, REFUNDS, { at: at(0), session: OF_REFUNDS, entries: [directedBy(OF_PAYMENTS)] });
    await using claude = inSession(where, OF_PAYMENTS);
    const several = wordingOfRule({ rule: "call-has-an-open-run", facts: { why: "several", runs: [PAYMENTS, REFUNDS] } });
    for (const name of ["task_start", "task_brief", "agent_add-files"] as const) {
      const { id, heard } = await before(claude, name, plainCall(name));
      expect([name, heard.reasons, left(where, id)?.run]).toEqual([name, [several], null]);
    }
    expect((await before(claude, "run_show", {})).heard.decision).toBe("none");
    // An agent has its entry's run, and an agent on no list none.
    const joined = keepAgent(where, OF_PAYMENTS, { name: "late", type: "bionic:researcher", run: REFUNDS, task: null });
    expect(left(where, (await before(claude, "task_brief", plainCall("task_brief"), joined)).id)?.run).toBe<unknown>(REFUNDS);
    expect(left(where, (await before(claude, "task_brief", plainCall("task_brief"), FORGED)).id)?.run).toBeNull();
  });
});
