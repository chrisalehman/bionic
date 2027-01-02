// A plan as it is written, in the one place every reader of a plan asks: where its pointers lead, which design is its own, how far its
// run has come, and what is wrong with its text.
import "./preload.ts";
import { expect, test } from "bun:test";
import { join } from "node:path";
import { designOf, documentOf, documentsOf, faultsOfPlan, planOfRun, pointedFrom, progressOf } from "../payload/ts/operations/plan-written.ts";
import { runOfPlan } from "../payload/ts/operations/runs.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, world } from "./start/planted.ts";
import { directedBy, keepRun } from "./support/recorded-run.ts";
import { SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { put } from "./support/run-on-disk.ts";

const PROJECT = { main: "/home/project" };

test("a pointer leads into the folder of documents by the name of one of its folders", () => {
  expect(documentsOf(PROJECT)).toBe("/home/project/.bionic/docs");
  for (const pointer of ["specs/wave/a.spec.md", "plans/wave/a.plan.md", "adrs/adr-001.md", "incidents/a.plan.md", "record/wave/a.md"]) {
    expect(pointedFrom(pointer, PROJECT)).toBe(`/home/project/.bionic/docs/${pointer}`);
  }
});

test("any other pointer leads into the project, and a whole path to itself", () => {
  const leads = ["docs/a.md", "specs.md", "records/a.md", ".bionic/docs/specs/a.spec.md", "/elsewhere/specs/a.spec.md"].map((pointer) => pointedFrom(pointer, PROJECT));
  expect(leads).toEqual(["/home/project/docs/a.md", "/home/project/specs.md", "/home/project/records/a.md", "/home/project/.bionic/docs/specs/a.spec.md", "/elsewhere/specs/a.spec.md"]);
});

// ---- a plan as it stands

const RUN_OF_IT = { at: at(0), plan: "a.plan.md", entries: [directedBy(SESSION)] };
const COLUMNS = ["| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |"];
const textOf = (head: readonly string[], rows: readonly string[]): string => ["---", "canonical_sdlc_version: 15", ...head, "---", "## Tasks", "", ...COLUMNS, ...rows, ""].join("\n");
const ROW = "| T1 | 4 | build | Dig | - | 30 | - | a.ts | - |";
const faultsIn = async (text: string, file = "/nowhere/a.plan.md"): Promise<number> =>
  faultsOfPlan(await planOfRun({ file, document: documentOf(text), present: text, at: file, pointsTo: (pointer) => pointedFrom(pointer, PROJECT) }, null));

test("the faults of a plan are those of the rules on its text, and what only its head lacks is none", async () => {
  expect(await faultsIn(textOf(["scale: wave"], [ROW]))).toBe(0);
  expect(await faultsIn(textOf(["scale: wave"], [ROW, ROW]))).toBe(1);
  expect(await faultsIn(textOf(["scale: wave"], [ROW.replace("| - | 30", "| T9 | 30")]))).toBe(1);
  expect(await faultsIn(textOf(["scale: wave", "current: 4"], [ROW]))).toBe(1);
  // At the smallest scale nobody works by the table of tasks, unless several agents do and each part is twice reviewed.
  expect(await faultsIn(textOf(["scale: task"], [ROW, ROW]))).toBe(0);
  expect(await faultsIn(textOf(["scale: task", "rigor: double", "multi_agent: true"], [ROW, ROW]))).toBe(1);
});
test("how far a run has come is what its record says of its tasks, the landed ones in the order they landed", async () => {
  const one = world();
  const [T1, T2, T3, T4, T5] = ["T1", "T2", "T3", "T4", "T5"].map((task) => idOf("task", task));
  if (T1 === undefined || T2 === undefined || T3 === undefined || T4 === undefined || T5 === undefined) throw new Error("no task");
  const commit = idOf("commit", "3ed8c0d2aa07f1b16d0a8a2f0e5f6a4d1c2b3a49");
  const started = (task: typeof T1) => ({ kind: "task-started", task, worktree: null }) as const;
  keepRun(one, "a", { ...RUN_OF_IT, entries: [
    ...RUN_OF_IT.entries, started(T1), started(T2), started(T3), [at(5), { kind: "landed", how: "queue", task: T2, commit }], [at(6), { kind: "landed", how: "queue", task: T1, commit }], [at(7), { kind: "task-dropped", task: T4, reason: "no need", direction: null }],
    started(T5), { kind: "task-ready", task: T5, commit }, { kind: "landing-returned", task: T5, reason: "a test failed", direction: null },
  ] });
  const run = await runOfPlan(join(one.project, "a.plan.md"), await storeOf(one));
  if (run.is !== "read") throw new Error("the run was not read");
  expect(progressOf(run.run)).toEqual({ begun: [T3, T5], landed: [T2, T1], dropped: [T4] });
  expect(progressOf(null)).toEqual({ begun: [], landed: [], dropped: [] });
});
test("the design is the page the plan names, and where that is not there the one of its own name beside the plans", async () => {
  const { project } = world();
  const docs = documentsOf({ main: project });
  const plan = join(docs, "plans/wave/a.plan.md");
  const read = async (...head: readonly string[]) => (await designOf(documentOf(textOf(head, [])), plan, (pointer) => pointedFrom(pointer, { main: project })))?.head.values.wave ?? null;
  expect(await read()).toBeNull();
  put(join(docs, "specs/wave/a.spec.md"), "---\nwave: beside\n---\n");
  expect([await read(), await read("spec: specs/other.spec.md")]).toEqual(["beside", "beside"]);
  put(join(docs, "specs/other.spec.md"), "---\nwave: named\n---\n");
  expect(await read("spec: specs/other.spec.md")).toBe("named");
});
