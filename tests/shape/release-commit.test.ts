// The shell the new code is compared with is the newest one that was released, and this branch holds it. So no rule is carried from
// a build nobody was given, and no change of a later release is missed.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { FINAL_BUILD } from "../../tools/ts/recorded.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { codeHost, git } from "../support/host.ts";

/** The program's first file. A release that ships it is no longer the shell's, and the shell is not compared with it. */
const PROGRAM = "payload/ts/main.ts";

/** The newest release of the shell, by its version and not by its date: a mend of an old version may come out after a new one. */
function newestRelease(repository: string): { readonly name: string; readonly commit: string } {
  const releases = git(repository, "tag", "--list", "--sort=-version:refname").split("\n").filter((tag) => /^v\d+\.\d+\.\d+$/.test(tag));
  const name = releases.find((tag) => git(repository, "ls-tree", "--name-only", `refs/tags/${tag}`, PROGRAM) === "");
  if (name === undefined) throw new Error(`${repository} has no tag of a release of the shell: fetch the tags`);
  return { name, commit: git(repository, "rev-parse", `refs/tags/${name}^{commit}`) };
}

/** What is wrong with the commit named as the shell's, in a repository that has a branch checked out. */
function faults(repository: string, named: string): readonly string[] {
  const { name, commit } = newestRelease(repository);
  return [
    ...(named === commit ? [] : [`${named} is named, and the newest release of the shell is ${name}, ${commit}`]),
    ...(git(repository, "rev-list", "--count", named, "^HEAD") === "0" ? [] : [`this branch does not hold ${named}`]),
  ];
}

describe("RELEASE-COMMIT", () => {
  test("the commit named as the shell's is the newest release of it, and this branch holds that commit", () => {
    expect(faults(ROOT, FINAL_BUILD)).toEqual([]);
  });

  /** A repository on the branch `work`, which holds the release v2.10.0 and the one before it, v2.9.0. */
  function released(): { readonly clone: string; readonly old: string; readonly newest: string; readonly commit: (file?: string) => string } {
    const { clone } = codeHost();
    const commit = (file = "hooks/stop.sh"): string => {
      mkdirSync(dirname(join(clone, file)), { recursive: true });
      writeFileSync(join(clone, file), "one more line\n", { flag: "a" });
      git(clone, "add", file);
      git(clone, "commit", "-q", "-m", `a change to ${file}`);
      return git(clone, "rev-parse", "HEAD");
    };
    const old = commit();
    git(clone, "tag", "v2.9.0");
    const newest = commit();
    git(clone, "tag", "-a", "-m", "a release with words of its own", "v2.10.0");
    git(clone, "switch", "-q", "-c", "work");
    commit(PROGRAM);
    return { clone, old, newest, commit };
  }

  test("a branch that holds the newest release passes, also once the program itself is released or a version is being tried", () => {
    const { clone, old, newest } = released();
    expect(faults(clone, newest)).toEqual([]);
    git(clone, "tag", "v3.0.0");
    git(clone, "tag", "v2.11.0-rc.1", old);
    expect(faults(clone, newest)).toEqual([]);
  });

  test("it finds an older release and a commit that is no release", () => {
    const { clone, old, newest, commit } = released();
    for (const named of [old, commit()]) expect(faults(clone, named)).toEqual([`${named} is named, and the newest release of the shell is v2.10.0, ${newest}`]);
  });

  test("it finds a release that came out since", () => {
    const { clone, newest, commit } = released();
    git(clone, "switch", "-q", "main");
    const later = commit();
    git(clone, "tag", "v2.10.1");
    git(clone, "switch", "-q", "work");
    expect(faults(clone, newest)).toEqual([`${newest} is named, and the newest release of the shell is v2.10.1, ${later}`]);
  });

  test("it finds a branch that does not hold the release, and one that has only its files", () => {
    const { clone, old, newest } = released();
    git(clone, "switch", "-q", "-c", "behind", old);
    expect(faults(clone, newest)).toEqual([`this branch does not hold ${newest}`]);
    git(clone, "merge", "-q", "--squash", newest);
    git(clone, "commit", "-q", "-m", "the release's files, without its commit");
    expect(git(clone, "diff", newest, "HEAD")).toBe("");
    expect(faults(clone, newest)).toEqual([`this branch does not hold ${newest}`]);
  });

  test("a repository without the tags gives no answer", () => {
    const { clone } = codeHost();
    expect(() => faults(clone, git(clone, "rev-parse", "HEAD"))).toThrow("has no tag of a release of the shell: fetch the tags");
  });
});
