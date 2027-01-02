// The run that was begun for a plan, found in the store by the plan's path. What is done to a plan, and who may take up its run, is
// decided from it.
import "./preload.ts";
import { expect, test } from "bun:test";
import { chmodSync, mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { runOfPlan } from "../payload/ts/operations/runs.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { directedBy, keepRun } from "./support/recorded-run.ts";
import { keptAt } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";

/** What is found for the plan at this path of the project. */
async function found(where: World, plan: string): Promise<unknown> {
  const one = await runOfPlan(join(where.project, plan), await storeOf(where));
  return one.is === "read" ? [one.run.run, one.run.orchestrator, one.run.closed?.how ?? null] : one;
}

test("a plan has the run that was begun for it, with what its record holds, whichever session directs it, and any other path has none", async () => {
  const where = world();
  keepRun(where, "payments", { at: at(0), plan: "plans/one.plan.md", entries: [directedBy("s-1")] });
  keepRun(where, "refunds", { at: at(0), plan: "plans/two.plan.md", entries: [directedBy("s-2"), { kind: "run-closed", how: "abandoned", reason: "no longer needed" }] });
  expect(await found(where, "plans/one.plan.md")).toEqual(["payments", "s-1", null]);
  expect(await found(where, "plans/two.plan.md")).toEqual(["refunds", "s-2", "abandoned"]);
  expect(await found(where, "plans/three.plan.md")).toEqual({ is: "none" });
  expect(await runOfPlan("plans/one.plan.md", await storeOf(where))).toEqual({ is: "none" });
});

test("a run whose beginning cannot be read hides no other, and is found for no plan", async () => {
  const where = world();
  keepRun(where, "invoices", { at: at(0), plan: "other.plan.md", entries: [] });
  keepRun(where, "payments", { at: at(0), plan: "one.plan.md", entries: [directedBy("s-1")] });
  expect(await found(where, "other.plan.md")).toEqual(["invoices", null, null]);
  writeFileSync(keptAt(where, runBegun.place, { run: "invoices" }), "{ damaged");
  expect(await found(where, "one.plan.md")).toEqual(["payments", "s-1", null]);
  expect(await found(where, "other.plan.md")).toEqual({ is: "none" });
});

test("a run that its beginning names and that cannot be read is no missing one: it is told which of its two files that is", async () => {
  const where = world();
  for (const run of ["payments", "refunds"]) keepRun(where, run, { at: at(0), entries: [directedBy("s-1")] });
  writeFileSync(join(where.project, "payments.plan.md"), "# Plan\n");
  writeFileSync(keptAt(where, runRecord.place, { run: "payments" }), "\n{ damaged\n");
  expect(await found(where, "payments.plan.md")).toEqual({ is: "not-read", reading: { run: "payments", record: "not-read", plan: "read" } });
  expect(await found(where, "refunds.plan.md")).toEqual(["refunds", "s-1", null]);
  keepRun(where, "invoices", { at: at(0), entries: [] });
  writeFileSync(keptAt(where, runRecord.place, { run: "invoices" }), "\n{ damaged\n");
  expect(await found(where, "invoices.plan.md")).toEqual({ is: "not-read", reading: { run: "invoices", record: "not-read", plan: "absent" } });
  mkdirSync(join(where.project, "refunds.plan.md"));
  expect(await found(where, "refunds.plan.md")).toEqual({ is: "not-read", reading: { run: "refunds", record: "read", plan: "not-read" } });
});

test("where it cannot be listed which runs there are, no plan is said to have none", async () => {
  const where = world();
  keepRun(where, "payments", { at: at(0), plan: "one.plan.md", entries: [directedBy("s-1")] });
  const runs = dirname(dirname(keptAt(where, runBegun.place, { run: "payments" })));
  expect(await found(where, "one.plan.md")).toEqual(["payments", "s-1", null]);
  chmodSync(runs, 0);
  try {
    await expect(found(where, "one.plan.md")).rejects.toThrow("could not be listed");
  } finally {
    chmodSync(runs, 0o700);
  }
});
