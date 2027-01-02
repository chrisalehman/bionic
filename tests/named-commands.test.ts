// Which typed command is one that bionic named for a project's tests, where it has to be typed, and under which name its runs are kept.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, symlinkSync } from "node:fs";
import { join } from "node:path";
import { succeeded } from "../payload/ts/core/result.ts";
import { commandOfALandingCheck } from "../payload/ts/domain/landing/check.ts";
import type { RunEntry } from "../payload/ts/formats/records/run-record.ts";
import { checkoutOf } from "../payload/ts/operations/checkout.ts";
import { checkOfALanding } from "../payload/ts/operations/landings.ts";
import { namedTestRun, testRunsKeptUnder } from "../payload/ts/operations/named-commands.ts";
import { type RunUnderWay, runUnderWay } from "../payload/ts/operations/run-read.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World } from "./start/planted.ts";
import { git } from "./support/host.ts";
import { SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { beginRun, committed, keepInRun, keepWorktree, put, repositoryWorld, RUN } from "./support/run-on-disk.ts";
import { valueOf } from "./support/value-of.ts";

const LIMIT = 60_000;
type Settings = Parameters<typeof namedTestRun>[0]["settings"];
const head = (folder: string) => idOf("commit", git(folder, "rev-parse", "HEAD"));
async function found(one: World, raw: string, settings: Settings, { folder = one.project, withRun = false }: { readonly folder?: string; readonly withRun?: boolean } = {}) {
  const checkout = checkoutOf({ folder: one.project, gitFolder: succeeded(one.git), claudeHome: one.claudeHome });
  return namedTestRun({ command: { raw }, folder, checkout, settings, run: async () => (withRun ? underWay(one) : null) });
}
async function underWay(one: World): Promise<RunUnderWay> {
  const store = await storeOf(one);
  const run = await runOf(idOf("run", RUN), store);
  if (run === null) throw new Error("no run was begun");
  return runUnderWay(run, idOf("session", SESSION), store);
}

describe("NAMED", () => {
  test("the project's one command for all its tests, whole", async () => {
    const one = repositoryWorld();
    const settings = { "regression-command": "sh all.sh" };
    expect(await found(one, "sh all.sh", settings)).toEqual({ folder: one.project, worktree: idOf("worktree", "main-checkout"), commit: head(one.project) });
    for (const other of ["sh all.sh ", " sh all.sh", "sh all.sh 2>&1", "cd . && sh all.sh", "sh other.sh", "tests/run.sh"]) expect(await found(one, other, settings)).toBeNull();
    expect(await found(one, "sh all.sh", {})).toBeNull();
  }, LIMIT);
  test("the command for each test file the commit holds, and not the one of an earlier commit", async () => {
    const one = repositoryWorld();
    const settings = { "test-command": "sh one.sh", "test-files": ["tests/*.sh"], "regression-command": "sh all.sh" };
    committed(one.project, { "tests/a.sh": "", "b.sh": "" });
    const first = "sh -c 'sh one.sh tests/a.sh'";
    expect(await found(one, first, settings)).toMatchObject({ commit: head(one.project) });
    expect(await found(one, "sh all.sh", settings)).toBeNull();
    committed(one.project, { "tests/c.sh": "" });
    expect(await found(one, first, settings)).toBeNull();
    expect(await found(one, `${first} && sh -c 'sh one.sh tests/c.sh'`, settings)).toMatchObject({ commit: head(one.project) });
  }, LIMIT);
  test("the project's own runner, where the commit holds it", async () => {
    const one = repositoryWorld();
    expect(await found(one, "tests/run.sh", {})).toBeNull();
    committed(one.project, { "tests/run.sh": "" });
    expect(await found(one, "tests/run.sh", {})).toMatchObject({ worktree: "main-checkout" });
    expect(await found(one, "tests/run.sh --only a", {})).toBeNull();
    expect(await found(one, "tests/run.sh", { "regression-command": "sh all.sh" })).toBeNull();
  }, LIMIT);
  test("the timed tests, and their second measure, at the commit they are named for, with the file their output goes to", async () => {
    const one = repositoryWorld();
    const [first, next] = [head(one.project), idOf("commit", committed(one.project, { "tests/run.sh": "" }))];
    const timed = (commit: string, more = "", file = "first"): string => `tests/run.sh --timed${more} >| ${join(one.project, ".bionic/state", `timed-tests-${file}-${commit.slice(0, 12)}.log`)} 2>&1`;
    for (const typed of [timed(next), timed(next, ` --pairs ${first.slice(0, 12)} start land`, "again")]) expect(await found(one, typed, {})).toMatchObject({ commit: next, worktree: "main-checkout" });
    for (const typed of ["tests/run.sh --timed", timed(first), timed(next, ` --pairs ${first.slice(0, 12)}`, "again"), `${timed(next)}; true`]) expect(await found(one, typed, {})).toBeNull();
  }, LIMIT);
  /** A landing of one task that was prepared in a worktree, under this configuration. */
  function prepared(configuration: string) {
    const one = repositoryWorld();
    put(join(one.project, ".bionic/config.yaml"), configuration);
    const [base, folder] = [head(one.project), keepWorktree(one, "w1", null, at(0))];
    const commit = idOf("commit", committed(folder, { "a.ts": "" }));
    beginRun(one, at(0), `---\ncanonical_sdlc_version: 15\nscale: wave\nintegration-branch: main\nbase-sha: ${base}\n---\n`);
    keepInRun(one, at(1), [
      { kind: "task-started", task: idOf("task", "T1"), worktree: idOf("worktree", "w1") }, { kind: "task-ready", task: idOf("task", "T1"), commit },
      { kind: "landing-prepared", how: "queue", task: idOf("task", "T1"), commit, base },
    ]);
    return { one, base, commit, folder };
  }
  test("the landing check of a landing that was prepared, by its two ends", async () => {
    const { one, base, commit, folder } = prepared("landing-command: sh land.sh\n");
    const check = (of: { readonly base: typeof base; readonly commit: typeof base }): string => commandOfALandingCheck.decide({ ...of, releaseCheck: null, command: "sh land.sh" }) ?? "";
    expect(await found(one, check({ base, commit }), {}, { folder, withRun: true })).toMatchObject({ commit, worktree: "w1" });
    expect(await found(one, check({ base: commit, commit: base }), {}, { folder, withRun: true })).toBeNull();
    expect(await found(one, check({ base, commit }), {}, { folder })).toBeNull();
  }, LIMIT);
  test("the one that the release check is a part of, or is the whole of, in the folder it names alone", async () => {
    for (const more of ["landing-command: sh land.sh\n", ""]) {
      const { one, base, commit, folder } = prepared(`release-check: sh check.sh\n${more}`);
      const under = await underWay(one);
      const check = await checkOfALanding({ ...under, header: { integrationBranch: "main", base }, joined: { base, commit }, folder });
      const command = valueOf(check).command ?? "";
      expect([command.startsWith("sh -c "), command.includes("sh check.sh"), command.includes("BIONIC_LANDING_BASE="), command.includes(folder)]).toEqual([true, true, more !== "", true]);
      expect(await found(one, command, {}, { folder, withRun: true })).toMatchObject({ commit, worktree: "w1" });
      expect(await found(one, command, {}, { withRun: true })).toBeNull();
      expect(await found(one, command.replace("sh check.sh", "true"), {}, { folder, withRun: true })).toBeNull();
      expect(await found(one, command, {}, { folder })).toBeNull();
    }
  }, LIMIT);
  test("the tests of a task, and one that failed in the latest full test run, each alone and as the checkout runs it", async () => {
    const one = repositoryWorld();
    const settings = { "test-command": "bun test", "test-files": ["*.test.ts"] };
    const full = (...failed: readonly string[]): RunEntry["entry"] => ({ kind: "evidence-recorded", step: 4, name: "full-test-run", value: "failed", failed, commit: head(one.project), file: null });
    beginRun(one, at(0), ["---", 'canonical_sdlc_version: "15"', "scale: wave", "rigor: double", "---", "## Tasks", "", "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
      "| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts, tests/p.test.sh, a.test.ts | - |", ""].join("\n"));
    keepInRun(one, at(1), [full("old.test.sh"), full("q.test.sh", "src/r.test.sh")]);
    const isFound = (typed: string, folder = one.project) => found(one, typed, settings, { withRun: true, folder });
    for (const typed of ["bash tests/p.test.sh && sh -c 'bun test a.test.ts'", "bash tests/q.test.sh", "bash src/r.test.sh"]) {
      expect([typed, await isFound(typed)]).toEqual([typed, { folder: one.project, worktree: idOf("worktree", "main-checkout"), commit: head(one.project) }]);
      expect([typed, await found(one, typed, settings)]).toEqual([typed, null]);
    }
    for (const typed of ["bash tests/p.test.sh", "sh -c 'bun test a.test.ts'", "bash tests/old.test.sh", "bash q.test.sh", "bash tests/q.test.sh 2>&1", "bash fill.sh"]) expect([typed, await isFound(typed)]).toEqual([typed, null]);
    const worktree = keepWorktree(one, "w1", null, at(0));
    committed(worktree, { "tests/run.sh": "takes --only" });
    expect(await isFound("tests/run.sh --only q.test.sh", worktree)).toMatchObject({ worktree: "w1" });
    expect(await isFound("tests/run.sh --only q.test.sh")).toBeNull();
    expect(await isFound("bash tests/q.test.sh", worktree)).toBeNull();
  }, LIMIT);
});

describe("PLACE", () => {
  test("it is typed at the top of the main checkout or of a worktree, whose commit and whose name are the run's", async () => {
    const one = repositoryWorld();
    const settings = { "regression-command": "sh all.sh" };
    const worktree = keepWorktree(one, "w1", null, at(0));
    committed(worktree, { "a.ts": "" });
    mkdirSync(join(worktree, "below"));
    symlinkSync(worktree, join(one.project, "to-w1"));
    expect(await found(one, "sh all.sh", settings, { folder: worktree })).toEqual({ folder: worktree, worktree: idOf("worktree", "w1"), commit: head(worktree) });
    expect(head(worktree)).not.toBe(head(one.project));
    expect(await found(one, "sh all.sh", settings, { folder: join(one.project, "to-w1") })).toMatchObject({ worktree: "w1" });
    for (const folder of [join(worktree, "below"), one.claudeHome]) expect(await found(one, "sh all.sh", settings, { folder })).toBeNull();
  }, LIMIT);
  test("a worktree whose folder's name is no id shares the main checkout's name", () => {
    expect([testRunsKeptUnder(null), testRunsKeptUnder("/a/w1"), testRunsKeptUnder("/a/w 1")].map(String)).toEqual(["main-checkout", "w1", "main-checkout"]);
  });
});
