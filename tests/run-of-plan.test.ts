// The run that was begun for a plan, found in the store by the plan's path. What is done to a plan, and who may take up its run, is
// decided from it.
import "./preload.ts";
import { expect, test } from "bun:test";
import { symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { openRunOfCall, runOfPlan } from "../payload/ts/operations/runs.ts";
import { storeOf, world } from "./start/planted.ts";
import { idOf } from "./formats/samples.ts";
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

test("where one run's beginning cannot be read, no plan is said to have none", async () => {
  const where = world();
  keepRun(where, "payments", { at: at(0), plan: "one.plan.md", entries: [directedBy("s-1")] });
  const store = await storeOf(where);
  const plan = join(where.project, "one.plan.md");
  expect(String((await runOfPlan(plan, store))?.run)).toBe("payments");
  writeFileSync(keptAt(where, runBegun.place, { run: "payments" }), "{ damaged");
  await expect(runOfPlan(plan, store)).rejects.toThrow();
});

test("a plan has its run by whatever name of its folder the run was begun under", async () => {
  const where = world();
  symlinkSync(where.project, join(where.project, "again"));
  keepRun(where, "payments", { at: at(0), plan: "again/one.plan.md", entries: [directedBy("s-1")] });
  writeFileSync(join(where.project, "one.plan.md"), "---\n---\n");
  expect(String((await runOfPlan(join(where.project, "one.plan.md"), await storeOf(where)))?.run)).toBe("payments");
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
