// What is known of a file given as evidence, and the walks a plan still owes, as they stand on the disk.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, realpathSync, symlinkSync } from "node:fs";
import { join } from "node:path";
import type { RunEntry } from "../payload/ts/formats/records/run-record.ts";
import { commitNamed, evidenceFileAt, walksOwed } from "../payload/ts/operations/evidence-files.ts";
import { runUnderWay } from "../payload/ts/operations/run-read.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { criteriaOfRun } from "../payload/ts/operations/step-facts.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { git } from "./support/host.ts";
import { SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { beginRun, committed, keepInRun, put, repositoryWorld, RUN } from "./support/run-on-disk.ts";

const docs = ({ project }: World, name: string): string => join(project, ".bionic/docs", name);

describe("EVIDENCE-FILE", () => {
  test("it is named from the folder of documents or by its whole path, and is given by the one path it has on the disk", async () => {
    const one = world();
    const [main, file] = [one.project, docs(one, "record/w/a.md")];
    put(file, "a walk");
    const records = realpathSync(docs(one, "record"));
    const found = { at: join(records, "w/a.md"), text: "a walk", is: "file", inARecordFolder: true, recordFolders: records } as const;
    for (const path of ["record/w/a.md", "./record//w/a.md", file]) expect(await evidenceFileAt(path, { main })).toEqual({ path, ...found });
  });
  test("what is not there, a folder, and a file nobody can read are absent alike", async () => {
    const one = world();
    put(docs(one, "record/w/closed.md"), "a");
    chmodSync(docs(one, "record/w/closed.md"), 0o000);
    for (const path of ["record/w/none.md", "record/w", "record/w/closed.md"]) expect([path, (await evidenceFileAt(path, { main: one.project })).is]).toEqual([path, "absent"]);
  });
  test("a link is a link, also one that leads nowhere, and where it leads is looked at for the record folder", async () => {
    const one = world();
    const main = one.project;
    put(docs(one, "record/w/a.md"), "a");
    put(docs(one, "a.md"), "a");
    for (const [name, to] of [["in.md", "a.md"], ["out.md", "../../a.md"], ["none.md", "gone.md"]] as const) symlinkSync(to, docs(one, `record/w/${name}`));
    expect(await evidenceFileAt("record/w/in.md", { main })).toMatchObject({ is: "link", inARecordFolder: true, at: realpathSync(docs(one, "record/w/a.md")), text: "a" });
    expect(await evidenceFileAt("record/w/out.md", { main })).toMatchObject({ is: "link", inARecordFolder: false });
    expect(await evidenceFileAt("record/w/none.md", { main })).toMatchObject({ is: "link", text: null });
  });
  test("a file beside the record folder stands in none, and neither does one whose way leads out of it", async () => {
    const one = world();
    put(docs(one, "records/a.md"), "a");
    put(docs(one, "plans/a.md"), "a");
    put(docs(one, "record/w/a.md"), "a");
    for (const path of ["records/a.md", "plans/a.md", "record/../plans/a.md", "record"]) expect([path, (await evidenceFileAt(path, { main: one.project })).inARecordFolder]).toEqual([path, false]);
  });
});

describe("WALKS-OWED", () => {
  const PLAN = (base: string): string => [
    "---", "scale: wave", "rigor: double", "working-branch: main", `base-sha: ${base}`, "---", "## Tasks", "",
    "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
    "| T1 | 4 | build | Dig | - | 30 | - | a.ts | - |", "| T2 | 5 | walk | Walk round it | T1 | 30 | - | record/w/walk.md | record/w/walk.md |",
    "| T3 | 5 | walk | Walk over it | T1 | 30 | - | .bionic/docs/record/w/other.md | - |", "", "## Test design", "",
    "| requirement | approach | criterion | test-type | test | fails-when | task |", "| --- | --- | --- | --- | --- | --- | --- |", "| REQ-1 | fill it | AC-1 | live | tests/a.test.ts § ONE | it leaks | T2 |", "",
  ].join("\n");
  const COMMIT = idOf("commit", "1".repeat(40));
  const walked = (file: string): RunEntry["entry"] => ({ kind: "walk-recorded", criteria: [], environments: [], commit: COMMIT, passed: true, file });

  async function owedIn(one: World, entries: readonly RunEntry["entry"][]): Promise<readonly string[]> {
    beginRun(one, at(0), PLAN(git(one.project, "rev-parse", "HEAD")));
    keepInRun(one, at(1), entries);
    const store = await storeOf(one);
    const run = await runOf(idOf("run", RUN), store);
    if (run === null) throw new Error("no run");
    const { plan, criteria, questions, branch } = await criteriaOfRun(await runUnderWay(run, idOf("session", SESSION), store));
    // One gathering has all that the tools on criteria and on reviews ask about.
    expect([criteria.map(({ criterion, state, test: shown }) => [criterion.id, state.is, shown.from]), questions.map(({ question }) => question), branch.head]).toEqual([
      [["AC-1", "not-shown", "design"]], ["evidence", "adversarial", "structure"], idOf("commit", git(one.project, "rev-parse", "HEAD")),
    ]);
    return walksOwed(plan, run, { main: one.project });
  }
  const onDisk = (one: World, name: string): string => join(realpathSync(one.project), ".bionic/docs/record/w", name);

  test("each walk of the plan is owed until one is recorded from a file its task names, in either way a plan names it", async () => {
    expect(await owedIn(repositoryWorld(), [])).toEqual(["T2", "T3"]);
    const first = repositoryWorld();
    expect(await owedIn(first, [walked(onDisk(first, "walk.md"))])).toEqual(["T3"]);
    const second = repositoryWorld();
    expect(await owedIn(second, [walked(onDisk(second, "other.md")), walked(onDisk(second, "elsewhere.md"))])).toEqual(["T2"]);
  });
  test("one that has landed or was dropped is owed by nobody", async () => {
    const task = (id: string) => idOf("task", id);
    expect(await owedIn(repositoryWorld(), [
      { kind: "task-dropped", task: task("T2"), reason: "not needed", direction: null }, { kind: "task-started", task: task("T3"), worktree: null },
    ])).toEqual(["T3"]);
  });
});

describe("COMMIT-NAMED", () => {
  const prose = { documents: null, stated: [] };
  const headOf = ({ project }: World) => idOf("commit", git(project, "rev-parse", "HEAD"));
  test("only prose, code, or no way lies between a commit of the branch and its head, however much of its id is written", async () => {
    const one = repositoryWorld();
    const first = headOf(one);
    committed(one.project, { "README.md": "read" });
    const second = headOf(one);
    const at = { main: one.project, branch: "main", prose };
    for (const written of [first, first.slice(0, 5), first.toUpperCase()]) expect(await commitNamed(written, { ...at, head: second })).toEqual({ commit: first, between: "no-code", found: first });
    expect(await commitNamed(second, { ...at, head: second })).toEqual({ commit: second, between: "no-code", found: second });
    committed(one.project, { "a.ts": "code" });
    expect(await commitNamed(second, { ...at, head: headOf(one) })).toEqual({ commit: second, between: "code", found: second });
    git(one.project, "checkout", "-q", "-b", "other");
    committed(one.project, { "b.ts": "code" });
    const other = headOf(one);
    expect(await commitNamed(other, { ...at, head: first })).toEqual({ commit: other, between: "another-branch", found: other });
  });
  test("a name that is no id is no commit, for it could mean another one tomorrow, and where git cannot be asked nothing is said", async () => {
    const one = repositoryWorld();
    const at = { main: one.project, branch: "main", head: headOf(one), prose };
    for (const written of ["main", "HEAD", "abcd", "0123456789", ""]) expect(await commitNamed(written, at)).toEqual({ commit: written, between: "another-branch", found: null });
    await expect(commitNamed(at.head, { ...at, main: join(one.project, "gone") })).rejects.toThrow("git did not say what the evidence is of");
  });
});
