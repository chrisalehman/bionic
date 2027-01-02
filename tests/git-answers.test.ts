// What a tool says where git did nothing: why, in git's own words or by the settings it was kept back for, with no secret in them.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { join } from "node:path";
import { faultInWords } from "../payload/ts/messages/fault-of-git.ts";
import { askInTime, faultOfGit, toldByGit } from "../payload/ts/operations/git-answers.ts";
import { COMMANDS, type NotAnswered } from "../payload/ts/system/git.ts";
import { git } from "./support/host.ts";
import { headOf, worldOf } from "./support/guarded-command.ts";

const LIMIT = 60_000;
const saidOf = (error: NotAnswered): string => faultInWords(faultOfGit(error));

describe("A FAULT OF GIT", () => {
  test("where git refuses it is git's own words", async () => {
    const { project } = worldOf({ noRun: true });
    const answer = await askInTime(COMMANDS.fileAt(project, { commit: headOf(project), path: "nowhere.ts" }));
    expect(answer.ok).toBe(false);
    if (!answer.ok) expect(saidOf(answer.error)).toMatch(/^git refused: .*nowhere\.ts/);
  }, LIMIT);

  test("is thrown in these words at whoever can do nothing without the answer, and the answer is given where there is one", async () => {
    const { project } = worldOf({ noRun: true });
    expect(await toldByGit(COMMANDS.commitAt(project, { name: "HEAD" }))).toBe(headOf(project));
    await expect(toldByGit(COMMANDS.fileAt(project, { commit: headOf(project), path: "nowhere.ts" }))).rejects.toThrow(/^git refused: .*nowhere\.ts/);
  }, LIMIT);

  test("where a setting names a program it is the setting with its file, and what to do with it", async () => {
    const { project } = worldOf({ noRun: true });
    git(project, "config", "core.editor", "an-editor");
    const answer = await askInTime(COMMANDS.status(project));
    expect(answer.ok).toBe(false);
    if (!answer.ok) expect(saidOf(answer.error)).toContain(`core.editor in ${join(project, ".git/config")}. bionic starts no such program. Take the setting out`);
  }, LIMIT);

  test("a setting that holds on a condition is named with its file too", () => {
    expect(saidOf({ why: "on-a-condition", settings: [{ name: "includeif.onbranch:x.path", file: "/p/.git/config" }, { name: "includeif.gitdir:y.path", file: "/p/more" }] }))
      .toContain("includeif.onbranch:x.path in /p/.git/config, includeif.gitdir:y.path in /p/more. What that file says cannot be known");
  });

  test("a password in what git prints is covered", () => {
    const { said } = faultOfGit({ why: "refused", code: 128, said: { raw: "fatal: no access to https://someone:hunter2hunter2@host.invalid/a.git" } });
    expect(said).toContain("host.invalid/a.git");
    expect(said).not.toContain("hunter2");
  });

  test("where git was not asked the reason stands alone, or with the place it is about", () => {
    expect(saidOf({ why: "not-the-worktree", path: "/p/w" })).toBe("git was not asked or did not answer: not-the-worktree, /p/w");
  });
});
