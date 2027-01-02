// What git says of the branch a run follows, and of the command that runs all its tests: an answer that there is none is told apart from no
// answer, which leaves it open whether a full test run goes on.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { unlinkSync } from "node:fs";
import { join } from "node:path";
import { branchOf, commandOf, followedBranchOf, runUnderWay as underWayOf } from "../payload/ts/operations/run-read.ts";
import { runNamed } from "../payload/ts/operations/runs.ts";
import { planUnderWay } from "../payload/ts/operations/step-facts.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { git } from "./support/host.ts";
import { runUnderWay, session, TESTS } from "./support/monitored-run.ts";
import { committed, repositoryWorld, RUN } from "./support/run-on-disk.ts";

const PROSE = { documents: null, stated: [] } as const;
const headOf = ({ project }: World) => idOf("commit", git(project, "rev-parse", "HEAD"));
/** git then starts nothing here, for the project's own settings name a program. */
const keepsGitBack = ({ project }: World): void => { git(project, "config", "filter.one.clean", "cat"); };
/** git then knows the commit and cannot say which files it holds. */
function losesTheFilesOf({ project }: World, commit: string): void {
  const tree = git(project, "rev-parse", `${commit}^{tree}`);
  unlinkSync(join(project, ".git/objects", tree.slice(0, 2), tree.slice(2)));
}
async function followed(one: World) {
  const store = await storeOf(one);
  const found = await runNamed(idOf("run", RUN), store);
  if (found.is !== "read") throw new Error("the run was not read");
  const under = await underWayOf(found.run, session, store);
  return followedBranchOf(under, (await planUnderWay(under)).plan, []);
}

describe("THE COMMAND OF A FULL TEST RUN", () => {
  test("a project that names none has none", async () => {
    const one = repositoryWorld();
    expect(await commandOf(one.project, headOf(one), {})).toBeNull();
    expect(await commandOf(one.project, headOf(one), { "regression-command": TESTS })).toBe(TESTS);
  });
  test("where git was not asked for the files of the commit, or refuses them, it is not known, and none is no answer", async () => {
    const one = repositoryWorld();
    const head = idOf("commit", committed(one.project, { "a.ts": "1" }));
    keepsGitBack(one);
    await expect(commandOf(one.project, head, {})).rejects.toThrow("name a program that git would run");
    git(one.project, "config", "--unset", "filter.one.clean");
    losesTheFilesOf(one, head);
    await expect(commandOf(one.project, head, { "regression-command": TESTS })).rejects.toThrow("git refused");
  });
});

describe("THE BRANCH", () => {
  test("one that is not there has no head, and neither has any in a project that is no repository", async () => {
    const none = { base: null, head: null, sinceTheBase: "not-read" } as const;
    expect(await branchOf(repositoryWorld().project, "gone", "gone", PROSE)).toEqual(none);
    expect(await branchOf(world().project, "main", "HEAD", PROSE)).toEqual(none);
  });
  test("where git was not asked nothing of it is known", async () => {
    const one = repositoryWorld();
    keepsGitBack(one);
    await expect(branchOf(one.project, "main", null, PROSE)).rejects.toThrow("name a program that git would run");
    await expect(branchOf(one.project, null, "HEAD", PROSE)).rejects.toThrow("name a program that git would run");
  });
});

describe("A FULL TEST RUN", () => {
  test("none goes on and one is due where git says what has landed", async () => {
    const one = runUnderWay({ head: ["regression: 1"] });
    committed(one.project, { "a.ts": "1" });
    expect(await followed(one)).toMatchObject({ followed: { command: TESTS, underWay: false }, runs: { due: { due: true } } });
  });
  for (const [what, befalls, why] of [
    ["git was not asked", keepsGitBack, "name a program that git would run"],
    ["git refuses the files of the head alone", (one: World) => { losesTheFilesOf(one, headOf(one)); }, "git refused"],
  ] as const) {
    test(`where ${what} it is not known whether one goes on or is due, and why is handed on`, async () => {
      const one = runUnderWay({ head: ["regression: 1"] });
      committed(one.project, { "a.ts": "1" });
      befalls(one);
      const seen = await followed(one);
      expect([Object.keys(seen.followed.underWay), JSON.stringify(seen.followed.underWay).includes(why)]).toEqual([["unread"], true]);
      expect([seen.runs.due.due, seen.runs.timed]).toEqual(["not-asked", { is: "none" }]);
    });
  }
  test("a plan that has none made owes none all the same", async () => {
    const one = runUnderWay({ head: ["regression: no"] });
    keepsGitBack(one);
    expect((await followed(one)).runs.due).toEqual({ due: false, why: "never" });
  });
});
