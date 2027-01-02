// What a check of the project's own is taken from: the releases a repository of git's holds before a head, and the folder that holds the
// commit a check is read from. Which of them a check then begins at is the domain's own rule.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, mkdtempSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { startOfTheReleaseRange } from "../payload/ts/domain/close-out/release-check.ts";
import { CHECKS_FROM, copyOfChecks, releaseHistoryOf } from "../payload/ts/operations/release-checks.ts";
import type { Commit } from "../payload/ts/system/git.ts";
import { idOf } from "./formats/samples.ts";
import { git } from "./support/host.ts";
import { committed, repositoryWorld } from "./support/run-on-disk.ts";
import { valueOf } from "./support/value-of.ts";

/** A project with a release on `main`, the branch the next one goes into, and the work for it on `work`, where a tag was made too. */
function releases() {
  const { project } = repositoryWorld();
  git(project, "branch", "-M", "main");
  const commit = (name: string): Commit => idOf("commit", committed(project, { [name]: `${name}\n` }));
  const began = commit("a.ts");
  const released = commit("b.ts");
  git(project, "tag", "-a", "-m", "a release", "v1");
  git(project, "checkout", "-q", "-b", "work");
  const named = commit("c.ts");
  git(project, "tag", "trial");
  const head = commit("d.ts");
  const ask = (other: Partial<Parameters<typeof releaseHistoryOf>[0]> = {}): ReturnType<typeof releaseHistoryOf> =>
    releaseHistoryOf({ project, header: { integrationBranch: "main", base: began }, settings: [], head, ...other });
  return { project, began, released, named, head, ask };
}

describe("the releases before a head", () => {
  test("are the tags of the branch the release goes into, and not one that is on the work alone", async () => {
    const { ask, began, released, head } = releases();
    const found = valueOf(await ask());
    expect(found).toEqual({ head, tags: [{ tag: "v1", commit: released, behind: 2 }], began, checksFrom: null });
    expect(startOfTheReleaseRange.decide(found)).toEqual({ base: released, from: { is: "tag", tag: "v1" }, release: released });
  });
  test("are none where the plan names no such branch or one that is not there, and the run's first commit is given by any name of it", async () => {
    const { ask, began, project } = releases();
    for (const integrationBranch of [null, "none"]) expect(valueOf(await ask({ header: { integrationBranch, base: git(project, "rev-parse", "--short", began) } }))).toMatchObject({ tags: [], began });
    for (const base of [null, "none"]) expect(valueOf(await ask({ header: { integrationBranch: "main", base } }))).toMatchObject({ tags: [{ tag: "v1" }], began: null });
  });
  test("go with the commit the principal named last, as long as the head holds it", async () => {
    const { ask, began, released, named } = releases();
    const chosen = (...values: readonly string[]) => values.map((value) => ({ setting: CHECKS_FROM, value }));
    expect(valueOf(await ask({ settings: chosen(began, named) }))).toMatchObject({ checksFrom: named });
    expect(valueOf(await ask({ settings: chosen(named), head: released }))).toMatchObject({ checksFrom: null });
    expect(valueOf(await ask({ settings: [{ setting: "walk", value: named }] }))).toMatchObject({ checksFrom: null });
  });
  test("are not told where git does not say, rather than that there are none", async () => {
    const { ask, project } = releases();
    expect((await ask()).ok).toBe(true);
    git(project, "config", "core.editor", "an-editor");
    expect(await ask()).toMatchObject({ ok: false, error: { why: "names-a-program" } });
    git(project, "config", "--unset", "core.editor");
    // A git that counts no commits beside a tag, as one that is older than the count.
    const [folder, path] = [realpathSync(mkdtempSync(join(tmpdir(), "git-"))), process.env["PATH"]];
    writeFileSync(join(folder, "git"), `#!/bin/sh\ncase "$*" in *ahead-behind*) exit 128 ;; esac\nexec '${git("/", "--exec-path")}/git' "$@"\n`, { mode: 0o755 });
    process.env["PATH"] = `${folder}:${path}`;
    try {
      expect(await ask()).toMatchObject({ ok: false, error: { why: "refused", code: 128 } });
      expect(valueOf(await ask({ header: { integrationBranch: null, base: null } }))).toMatchObject({ tags: [] });
    } finally {
      process.env["PATH"] = path;
    }
  });
});

describe("the folder that holds a commit for its checks", () => {
  test("is made once for each commit, and given again as it stands", async () => {
    const { project, released, began } = releases();
    const first = valueOf(await copyOfChecks(project, released));
    expect(first).toEqual({ folder: join(project, `.worktrees/checks-${released}`), commit: released, now: released, changed: [] });
    expect([existsSync(join(first.folder, "b.ts")), existsSync(join(first.folder, "c.ts"))]).toEqual([true, false]);
    writeFileSync(join(first.folder, "left.log"), "");
    expect(valueOf(await copyOfChecks(project, released))).toEqual(first);
    expect(valueOf(await copyOfChecks(project, began)).folder).toBe(join(project, `.worktrees/checks-${began}`));
  });
  test("is told as it was left where a check changed a file there or moved it, and is not made anew", async () => {
    const { project, released, began } = releases();
    const { folder } = valueOf(await copyOfChecks(project, released));
    writeFileSync(join(folder, "b.ts"), "changed\n");
    expect(valueOf(await copyOfChecks(project, released))).toMatchObject({ now: released, changed: ["b.ts"] });
    git(folder, "checkout", "-q", "--", "b.ts");
    git(folder, "checkout", "-q", began);
    expect(valueOf(await copyOfChecks(project, released))).toMatchObject({ now: began, changed: [] });
  });
  test("is not given where something else stands in its place", async () => {
    const { project, released, began } = releases();
    mkdirSync(join(project, `.worktrees/checks-${released}`), { recursive: true });
    writeFileSync(join(project, `.worktrees/checks-${began}`), "");
    for (const commit of [released, began]) expect((await copyOfChecks(project, commit)).ok).toBe(false);
  });
});
