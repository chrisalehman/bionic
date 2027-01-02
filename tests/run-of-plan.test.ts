// The run that was begun for a plan, found in the store by the plan's path, and the open run a tool's call is for. What is done to a plan,
// who may take up its run and what a tool goes on with is decided from them.
import "./preload.ts";
import { expect, test } from "bun:test";
import { chmodSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { openRunOf, openRunOfCall, runAskedAbout, runOfPlan, runsOf, toldOfUnread } from "../payload/ts/operations/runs.ts";
import { projectHere } from "../payload/ts/operations/checkout.ts";
import { worded } from "../payload/ts/tool-calls/answering.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { idOf } from "./formats/samples.ts";
import { directedBy, keepRun } from "./support/recorded-run.ts";
import { keptAt } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";

const OPERATIONS = join(import.meta.dir, "../payload/ts/operations");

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

test("each run that cannot be read is told of, and where every one is read nothing is said", async () => {
  const where = world();
  keepRun(where, "payments", { at: at(0), entries: [directedBy("s-1")] });
  const store = await storeOf(where);
  expect(toldOfUnread((await runsOf(store)).unread)).toEqual([]);
  writeFileSync(keptAt(where, runBegun.place, { run: "payments" }), "{ damaged");
  const { unread } = await runsOf(store);
  expect(unread).toHaveLength(1);
  expect(toldOfUnread(unread)).toEqual([{ message: "runs-not-read", facts: { runs: unread } }]);
});

test("the project is where Claude Code was started, and where that is not said nothing goes on without it", () => {
  const { project, claudeHome } = world();
  expect(projectHere({ project: succeeded(project), claudeHome: succeeded(claudeHome) })).toMatchObject({ folder: project, claudeHome });
  expect(() => projectHere({ project: failed({ name: "CLAUDE_PROJECT_DIR", why: "absent" }), claudeHome: succeeded(claudeHome) })).toThrow("the project's folder is not known: CLAUDE_PROJECT_DIR is absent");
});
test("no operation says in words of its own that the project is not known", async () => {
  const asking: string[] = [];
  for await (const name of new Bun.Glob("**/*.ts").scan(OPERATIONS)) if ((await Bun.file(join(OPERATIONS, name)).text()).includes("projectOf(")) asking.push(name);
  expect(asking).toEqual(["checkout.ts"]);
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

test("a tool is given the open run its call is for, with its plan, and otherwise what it answers: that there is none, that it is closed, or what of it cannot be read", async () => {
  const where = world();
  for (const run of ["payments", "refunds", "invoices", "orders"]) {
    keepRun(where, run, { at: at(0), entries: [directedBy("s-1"), ...(run === "refunds" ? [{ kind: "run-closed", how: "finished", reason: null } as const] : [])] });
    if (run !== "orders") writeFileSync(join(where.project, `${run}.plan.md`), "# Plan\n");
  }
  writeFileSync(keptAt(where, runRecord.place, { run: "invoices" }), "\n{ damaged\n");
  const store = await storeOf(where);
  const ofCall = (run: string | null) => openRunOf({ store, caller: { session: idOf("session", "s-1"), agent: null, run: run === null ? null : idOf("run", run) } });
  const own = await ofCall("payments");
  expect(own).toMatchObject({ ok: true, value: { run: { run: "payments", orchestrator: "s-1" }, plan: { sections: [{ title: "Plan" }] } } });
  const noRun = (facts: Parameters<typeof wordingOfRule<"call-has-an-open-run">>[0]["facts"]) => wordingOfRule({ rule: "call-has-an-open-run", facts });
  const unread = (facts: Parameters<typeof wordingOfRule<"run-can-be-read">>[0]["facts"]) => wordingOfRule({ rule: "run-can-be-read", facts });
  for (const [run, words] of [
    [null, noRun({ why: "none", runs: [] })], ["of-another-project", noRun({ why: "none", runs: ["of-another-project"] })], ["refunds", noRun({ why: "closed", runs: ["refunds"] })],
    ["invoices", unread({ run: "invoices", record: "not-read", plan: "read" })], ["orders", unread({ run: "orders", record: "read", plan: "absent" })],
  ] as const) {
    const none = await ofCall(run);
    expect([run, none.ok ? none : worded(none.error)]).toEqual([run, { failed: true, says: [words] }]);
  }
});

test("a tool that only reads is given the run its call is about, a closed one too, and otherwise what it answers: which are open, that it is none of the project, or what of it cannot be read", async () => {
  const where = world();
  const store = await storeOf(where);
  const about = (run: string | null) => runAskedAbout({ store, caller: { session: idOf("session", "s-1"), agent: null, run: run === null ? null : idOf("run", run) } });
  const answer = async (run: string | null) => { const one = await about(run); return one.ok ? one : worded(one.error); };
  const notNamed = (...open: readonly string[]) => wordingOfMessage({ message: "run-not-named", facts: { open } });
  expect(await answer(null)).toEqual({ failed: true, says: [notNamed()] });
  expect(notNamed()).toContain("no run of this project is open");
  keepRun(where, "payments", { at: at(0), entries: [directedBy("s-1")] });
  keepRun(where, "refunds", { at: at(0), entries: [{ kind: "run-closed", how: "finished", reason: null }] });
  keepRun(where, "orders", { at: at(0), entries: [] });
  writeFileSync(join(where.project, "payments.plan.md"), "# Plan\n");
  expect(await about("payments")).toMatchObject({ ok: true, value: { is: "read", run: { run: "payments", closed: null }, plan: { sections: [{ title: "Plan" }] } } });
  expect(await about("refunds")).toMatchObject({ ok: true, value: { run: { run: "refunds", closed: { how: "finished" } }, plan: null } });
  expect(await answer(null)).toEqual({ failed: true, says: [notNamed("orders", "payments")] });
  expect(notNamed("orders", "payments")).toContain("Open here: orders, payments.");
  expect(await answer("gone")).toEqual({ failed: true, says: [wordingOfRule({ rule: "named-run-is-of-the-project", facts: { named: "gone", open: ["orders", "payments"] } })] });
  writeFileSync(keptAt(where, runRecord.place, { run: "orders" }), "\n{ damaged\n");
  expect(await answer("orders")).toEqual({ failed: true, says: [wordingOfRule({ rule: "run-can-be-read", facts: { run: "orders", record: "not-read", plan: "absent" } })] });
  expect(await answer(null)).toEqual({ failed: true, says: [notNamed("payments"), wordingOfMessage({ message: "runs-not-read", facts: { runs: ["runs/orders/record.jsonl is damaged at line 2"] } })] });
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

test("a tool is given the open run its call is for, with its plan, and otherwise what it answers: that there is none, that it is closed, or what of it cannot be read", async () => {
  const where = world();
  for (const run of ["payments", "refunds", "invoices", "orders"]) {
    keepRun(where, run, { at: at(0), entries: [directedBy("s-1"), ...(run === "refunds" ? [{ kind: "run-closed", how: "finished", reason: null } as const] : [])] });
    if (run !== "orders") writeFileSync(join(where.project, `${run}.plan.md`), "# Plan\n");
  }
  writeFileSync(keptAt(where, runRecord.place, { run: "invoices" }), "\n{ damaged\n");
  const store = await storeOf(where);
  const ofCall = (run: string | null) => openRunOf({ store, caller: { session: idOf("session", "s-1"), agent: null, run: run === null ? null : idOf("run", run) } });
  const own = await ofCall("payments");
  expect(own).toMatchObject({ ok: true, value: { run: { run: "payments", orchestrator: "s-1" }, plan: { sections: [{ title: "Plan" }] } } });
  const noRun = (facts: Parameters<typeof wordingOfRule<"call-has-an-open-run">>[0]["facts"]) => wordingOfRule({ rule: "call-has-an-open-run", facts });
  const unread = (facts: Parameters<typeof wordingOfRule<"run-can-be-read">>[0]["facts"]) => wordingOfRule({ rule: "run-can-be-read", facts });
  for (const [run, words] of [
    [null, noRun({ why: "none", runs: [] })], ["of-another-project", noRun({ why: "none", runs: ["of-another-project"] })], ["refunds", noRun({ why: "closed", runs: ["refunds"] })],
    ["invoices", unread({ run: "invoices", record: "not-read", plan: "read" })], ["orders", unread({ run: "orders", record: "read", plan: "absent" })],
  ] as const) {
    const none = await ofCall(run);
    expect([run, none.ok ? none : worded(none.error)]).toEqual([run, { failed: true, says: [words] }]);
  }
});

test("a tool that only reads is given the run its call is about, a closed one too, and otherwise what it answers: which are open, that it is none of the project, or what of it cannot be read", async () => {
  const where = world();
  const store = await storeOf(where);
  const about = (run: string | null) => runAskedAbout({ store, caller: { session: idOf("session", "s-1"), agent: null, run: run === null ? null : idOf("run", run) } });
  const answer = async (run: string | null) => { const one = await about(run); return one.ok ? one : worded(one.error); };
  const notNamed = (...open: readonly string[]) => wordingOfMessage({ message: "run-not-named", facts: { open } });
  expect(await answer(null)).toEqual({ failed: true, says: [notNamed()] });
  expect(notNamed()).toContain("no run of this project is open");
  keepRun(where, "payments", { at: at(0), entries: [directedBy("s-1")] });
  keepRun(where, "refunds", { at: at(0), entries: [{ kind: "run-closed", how: "finished", reason: null }] });
  keepRun(where, "orders", { at: at(0), entries: [] });
  writeFileSync(join(where.project, "payments.plan.md"), "# Plan\n");
  expect(await about("payments")).toMatchObject({ ok: true, value: { is: "read", run: { run: "payments", closed: null }, plan: { sections: [{ title: "Plan" }] } } });
  expect(await about("refunds")).toMatchObject({ ok: true, value: { run: { run: "refunds", closed: { how: "finished" } }, plan: null } });
  expect(await answer(null)).toEqual({ failed: true, says: [notNamed("orders", "payments")] });
  expect(notNamed("orders", "payments")).toContain("Open here: orders, payments.");
  expect(await answer("gone")).toEqual({ failed: true, says: [wordingOfRule({ rule: "named-run-is-of-the-project", facts: { named: "gone", open: ["orders", "payments"] } })] });
  writeFileSync(keptAt(where, runRecord.place, { run: "orders" }), "\n{ damaged\n");
  expect(await answer("orders")).toEqual({ failed: true, says: [wordingOfRule({ rule: "run-can-be-read", facts: { run: "orders", record: "not-read", plan: "absent" } })] });
  expect(await answer(null)).toEqual({ failed: true, says: [notNamed("payments"), wordingOfMessage({ message: "runs-not-read", facts: { runs: ["runs/orders/record.jsonl is damaged at line 2"] } })] });
});
