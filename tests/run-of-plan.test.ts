// The run that was begun for a plan, found in the store by the plan's path. What is done to a plan, and who may take up its run, is
// decided from it.
import "./preload.ts";
import { expect, test } from "bun:test";
import { writeFileSync } from "node:fs";
import { join } from "node:path";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { runOfPlan } from "../payload/ts/operations/runs.ts";
import { storeOf, world } from "./start/planted.ts";
import { directedBy, keepRun } from "./support/recorded-run.ts";
import { keptAt } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";

test("a plan has the run that was begun for it, with what its record holds, whichever session directs it, and any other path has none", async () => {
  const where = world();
  keepRun(where, "payments", { at: at(0), plan: "plans/one.plan.md", entries: [directedBy("s-1")] });
  keepRun(where, "refunds", { at: at(0), plan: "plans/two.plan.md", entries: [directedBy("s-2"), { kind: "run-closed", how: "abandoned", reason: "no longer needed" }] });
  const store = await storeOf(where);
  const of = async (plan: string): Promise<unknown> => {
    const run = await runOfPlan(plan, store);
    return run === null ? null : [run.run, run.orchestrator, run.closed?.how ?? null];
  };
  expect(await of(join(where.project, "plans/one.plan.md"))).toEqual(["payments", "s-1", null]);
  expect(await of(join(where.project, "plans/two.plan.md"))).toEqual(["refunds", "s-2", "abandoned"]);
  expect(await of(join(where.project, "plans/three.plan.md"))).toBeNull();
  expect(await of("plans/one.plan.md")).toBeNull();
});

test("a run that is there is found beside one that cannot be read, and a plan that has none is then not said to have none", async () => {
  const where = world();
  keepRun(where, "invoices", { at: at(0), plan: "other.plan.md", entries: [] });
  keepRun(where, "payments", { at: at(0), plan: "one.plan.md", entries: [directedBy("s-1")] });
  writeFileSync(keptAt(where, runBegun.place, { run: "invoices" }), "{ damaged");
  const store = await storeOf(where);
  expect(String((await runOfPlan(join(where.project, "one.plan.md"), store))?.run)).toBe("payments");
  await expect(runOfPlan(join(where.project, "new.plan.md"), store)).rejects.toThrow("runs/invoices/");
});

test("where one run's beginning cannot be read, no plan is said to have none", async () => {
  const where = world();
  keepRun(where, "payments", { at: at(0), plan: "one.plan.md", entries: [directedBy("s-1")] });
  const store = await storeOf(where);
  const plan = join(where.project, "one.plan.md");
  expect(String((await runOfPlan(plan, store))?.run)).toBe("payments");
  writeFileSync(keptAt(where, runBegun.place, { run: "payments" }), "{ damaged");
  await expect(runOfPlan(plan, store)).rejects.toThrow();
});
