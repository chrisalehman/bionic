// What a handoff page leads to: the run its head names, as the store has that run, whether the run's plan is there, and whether the
// plan puts the run off. Who may take a run up, and what is told of a page, is decided from it.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { isPutOff } from "../payload/ts/domain/close-out/put-off.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { readWrittenDocument } from "../payload/ts/formats/documents/written-document.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { handedPage } from "../payload/ts/operations/handoffs.ts";
import { bytesOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { directedBy, keepRun, type KeptRun } from "./support/recorded-run.ts";
import { keptAt } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { keepPage } from "./support/two-runs.ts";
import { valueOf } from "./support/value-of.ts";

const RUN = "payments";
const PAGE = "page.md";
/** A project with a run that the session s-1 directs, its plan, and a page of it. */
function handed(entries: NonNullable<KeptRun["entries"]> = [], plan: string | null = "# Plan\n"): World {
  const where = world();
  keepRun(where, RUN, { at: at(0), entries: [directedBy("s-1"), ...entries] });
  if (plan !== null) writeFileSync(join(where.project, `${RUN}.plan.md`), plan);
  keepPage(where, RUN, PAGE);
  return where;
}
async function leadsTo(where: World, page = PAGE): Promise<unknown> {
  const found = await handedPage(join(where.project, page), await storeOf(where));
  return "unread" in found ? found : { ...found.page, file: found.page.file.slice(where.project.length + 1), directedBy: found.run?.orchestrator ?? null };
}
const closed = (how: "finished" | "abandoned"): NonNullable<KeptRun["entries"]>[number] => ({ kind: "run-closed", how, reason: null });
const WAITS = "# Plan\n\n## Wake Note\n\nThe contract is not signed.\n";

describe("the page of a handoff", () => {
  test("it leads to the run its head names, with the session that directs it", async () => {
    expect(await leadsTo(handed())).toEqual({ file: PAGE, page: { run: RUN, closed: null, isParked: false, isPlanThere: true }, directedBy: "s-1" });
  });
  test("one written outside a run leads to none, and one of a run this project does not hold to one without its plan", async () => {
    const where = handed();
    keepPage(where, null, "alone.md");
    keepPage(where, "invoices", "others.md");
    expect(await leadsTo(where, "alone.md")).toEqual({ file: "alone.md", page: { run: null, closed: null, isParked: false, isPlanThere: false }, directedBy: null });
    expect(await leadsTo(where, "others.md")).toEqual({ file: "others.md", page: { run: "invoices", closed: null, isParked: false, isPlanThere: false }, directedBy: null });
  });
  test("how the run was closed, whether it is put off and whether its plan is there are each told", async () => {
    const page = { run: RUN, closed: null, isParked: false, isPlanThere: true };
    expect(await leadsTo(handed([closed("finished")]))).toMatchObject({ page: { ...page, closed: "finished" } });
    expect(await leadsTo(handed([closed("finished")], WAITS))).toMatchObject({ page: { ...page, closed: "finished", isParked: true } });
    expect(await leadsTo(handed([closed("abandoned")], null))).toMatchObject({ page: { ...page, closed: "abandoned", isPlanThere: false } });
    expect(await leadsTo(handed([], null))).toMatchObject({ page: { ...page, isPlanThere: false } });
  });
  test("a run that cannot be read is said to be so, with which of its two files it is, and not to be without a plan", async () => {
    const damaged = handed();
    writeFileSync(keptAt(damaged, runRecord.place, { run: RUN }), "\n{ damaged\n");
    expect(await leadsTo(damaged)).toEqual({ unread: { run: RUN, record: "not-read", plan: "read" } });
    const unknown = handed();
    writeFileSync(keptAt(unknown, runBegun.place, { run: RUN }), "{ damaged");
    expect(await leadsTo(unknown)).toEqual({ unread: { run: RUN, record: "not-read", plan: "not-read" } });
    const planless = handed([], null);
    mkdirSync(join(planless.project, `${RUN}.plan.md`));
    expect(await leadsTo(planless)).toEqual({ unread: { run: RUN, record: "read", plan: "not-read" } });
    // Nothing is gone on with in a closed run, so its plan holds nothing up.
    const over = handed([closed("finished")], null);
    mkdirSync(join(over.project, `${RUN}.plan.md`));
    expect(await leadsTo(over)).toMatchObject({ page: { closed: "finished", isPlanThere: false } });
  });
});

describe("a page that cannot be read", () => {
  test("it is no page of another form and none that is gone: that it cannot be read is said", async () => {
    const where = handed();
    chmodSync(join(where.project, PAGE), 0);
    expect(await leadsTo(where)).toEqual({ file: PAGE, page: { cause: `it cannot be told what stands at ${join(where.project, PAGE)}: EACCES` }, directedBy: null });
    mkdirSync(join(where.project, "shut"));
    keepPage(where, RUN, "shut/page.md");
    chmodSync(join(where.project, "shut"), 0);
    expect(await leadsTo(where, "shut/page.md")).toEqual({ file: "shut/page.md", page: { cause: `it cannot be told what stands at ${join(where.project, "shut/page.md")}: EACCES` }, directedBy: null });
    chmodSync(join(where.project, "shut"), 0o700);
    expect(await leadsTo(where, "not-there.md")).toMatchObject({ page: "no-file" });
  });
});

describe("a run that is put off", () => {
  const puts = (plan: string): boolean => {
    const document = valueOf(readWrittenDocument({ ok: true, value: bytesOf(plan) }));
    if (!document.found) throw new Error("no plan");
    return isPutOff(document.value);
  };
  test("its plan says what it waits for, in the section or behind the section's name", () => {
    expect([WAITS, "## Wake Note — the contract\n", "## Wake Note - the contract\n\n(none)\n", "## Wake Note\n\n- none of the three signed\n"].map(puts)).toEqual([true, true, true, true]);
  });
  test("a plan without the section, and one whose section says nothing, puts nothing off", () => {
    expect(["# Plan\n\nWake Note: later\n", "## Wake Note\n", "## Wake Note —\n\n", "## Wake Note\n\n(none)\n", "## Wake Note\n\n- None.\n", "### Wake Note\n\nlater\n"].map(puts)).toEqual([false, false, false, false, false, false]);
  });
});
