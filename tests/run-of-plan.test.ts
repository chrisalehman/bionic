// The run that was begun for a plan, found in the store by the plan's path. What is done to a plan, and who may take up its run, is
// decided from it.
import "./preload.ts";
import { expect, test } from "bun:test";
import { chmodSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { openRunOfCall, runOfPlan } from "../payload/ts/operations/runs.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { idOf } from "./formats/samples.ts";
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

test("a plan has its run by whatever name of its folder the run was begun under", async () => {
  const where = world();
  symlinkSync(where.project, join(where.project, "again"));
  keepRun(where, "payments", { at: at(0), plan: "again/one.plan.md", entries: [directedBy("s-1")] });
  writeFileSync(join(where.project, "one.plan.md"), "---\n---\n");
  expect(await found(where, "one.plan.md")).toEqual(["payments", "s-1", null]);
});

test("a call is made in the open run its agent was started for, and otherwise in the one its session directs", async () => {
  const where = world();
  const closed = { kind: "run-closed", how: "abandoned", reason: "no longer needed" } as const;
  keepRun(where, "payments", { at: at(0), entries: [directedBy("s-1")] });
  keepRun(where, "refunds", { at: at(0), entries: [directedBy("s-2")] });
  keepRun(where, "old", { at: at(0), entries: [directedBy("s-3"), closed] });
  const store = await storeOf(where);
  const of = async (session: string, run?: string | null): Promise<unknown> =>
    (await openRunOfCall({ session: idOf("session", session), plan: null }, run === undefined ? null : { run: run === null ? null : idOf("run", run) }, store))?.run ?? null;
  expect([await of("s-1"), await of("s-1", null), await of("s-1", "refunds")]).toEqual(["payments", "payments", "refunds"]);
  // A run that was closed is none that a call is made in, whoever names it.
  expect([await of("s-3"), await of("s-1", "old"), await of("s-9")]).toEqual([null, null, null]);
  writeFileSync(keptAt(where, runBegun.place, { run: "refunds" }), "{ damaged");
  expect(await of("s-1")).toBe("payments");
  await expect(of("s-2")).rejects.toThrow("is not known");
  await expect(of("s-1", "refunds")).rejects.toThrow();
});
