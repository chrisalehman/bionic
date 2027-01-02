// Which typed command is one that bionic named for a project's tests, where it has to be typed, and under which name its runs are kept.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, symlinkSync } from "node:fs";
import { join } from "node:path";
import { succeeded } from "../payload/ts/core/result.ts";
import { commandOfALandingCheck } from "../payload/ts/domain/landing/check.ts";
import { checkoutOf } from "../payload/ts/operations/checkout.ts";
import { namedTestRun, testRunsKeptUnder } from "../payload/ts/operations/named-commands.ts";
import { type RunUnderWay, runUnderWay } from "../payload/ts/operations/run-read.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World } from "./start/planted.ts";
import { git } from "./support/host.ts";
import { SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { beginRun, committed, keepInRun, keepWorktree, repositoryWorld, RUN } from "./support/run-on-disk.ts";

const LIMIT = 60_000;
type Settings = Parameters<typeof namedTestRun>[0]["settings"];
const head = (folder: string) => idOf("commit", git(folder, "rev-parse", "HEAD"));
/** The run as the event before a shell call hands it over. */
async function underWay(one: World): Promise<RunUnderWay | null> {
  const store = await storeOf(one);
  const run = await runOf(idOf("run", RUN), store);
  return run === null ? null : runUnderWay(run, idOf("session", SESSION), store);
}
async function found(one: World, raw: string, settings: Settings, { folder = one.project, withRun = false }: { readonly folder?: string; readonly withRun?: boolean } = {}) {
  const checkout = checkoutOf({ folder: one.project, gitFolder: succeeded(one.git), claudeHome: one.claudeHome });
  return namedTestRun({ command: { raw }, folder, checkout, settings, run: async () => (withRun ? underWay(one) : null) });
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
  test("the landing check of a landing that was prepared, by its two ends", async () => {
    const one = repositoryWorld();
    const [base, next] = [head(one.project), idOf("commit", committed(one.project, { "a.ts": "" }))];
    const settings = { "landing-command": "sh land.sh" };
    const check = (of: { readonly base: typeof base; readonly commit: typeof base }): string => commandOfALandingCheck.decide({ ...of, releaseCheck: null, command: "sh land.sh" }) ?? "";
    beginRun(one, at(0), "");
    keepInRun(one, at(1), [
      { kind: "task-started", task: idOf("task", "T1"), worktree: idOf("worktree", "w1") }, { kind: "task-ready", task: idOf("task", "T1"), commit: next },
      { kind: "landing-prepared", how: "queue", task: idOf("task", "T1"), commit: next, base },
    ]);
    expect(await found(one, check({ base, commit: next }), settings, { withRun: true })).toMatchObject({ commit: next });
    expect(await found(one, check({ base: next, commit: base }), settings, { withRun: true })).toBeNull();
    expect(await found(one, check({ base, commit: next }), settings)).toBeNull();
    expect(await found(one, check({ base, commit: next }), { ...settings, "release-check": "sh check.sh" }, { withRun: true })).toBeNull();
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
