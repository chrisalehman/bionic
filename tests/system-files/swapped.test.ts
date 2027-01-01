// A place that changes while the removal looks at it. The change is made while the removal reads what the place holds, once under its
// own name and once under the fresh one it is moved to, or as it is moved. A recorder stands in place of the system's removal.
import "../preload.ts";
import { afterAll, describe, expect, mock, test } from "bun:test";
import { existsSync, lstatSync, mkdirSync, mkdtempSync, readdirSync, realpathSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import { readdir, rename } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fixedName } from "../../payload/ts/core/ids.ts";
import { removeOwned } from "../../payload/ts/system/files.ts";
import { stateFolder } from "../../payload/ts/system/owned.ts";
import { valueOf } from "../support/value-of.ts";

const real = { readdir, rename };
afterAll(() => { void mock.module("node:fs/promises", () => real); });

const RUN = ".bionic/state/deep/run-1";

describe("SWAPPED", () => {
  interface Said {
    readonly said: string;
    /** From the project. */
    readonly at: string | null;
    readonly taken: number;
    readonly swaps: number;
  }
  /** How often the last removal moved something. */
  let moves = 0;
  /** `place` is where what is to go stands at that moment, and `part` the one of its two parts that was read first. */
  type Change = (at: { readonly project: string; readonly other: string; readonly place: string; readonly part: string }) => void;
  /**
   * Lays a world with the folder deep/run-1 in a project's state folder and the same names in another one beside it, asks for the
   * removal of run-1, and makes the change once: when the folder has been read under the name it has or under its fresh one, before
   * its two parts are or after, or just before it is moved.
   */
  async function asked(change: Change, during: "first look" | "second look" | "move" = "first look", after: "the folder" | "its parts" = "the folder"): Promise<Said & { readonly project: string }> {
    const world = realpathSync(mkdtempSync(join(tmpdir(), "swapped-")));
    const [project, other] = [join(world, "project"), join(world, "other")];
    for (const one of [project, other]) for (const name of ["a", "b"]) mkdirSync(join(one, RUN, name), { recursive: true });
    const owner = valueOf(stateFolder(project));

    const target = join(project, RUN);
    let [swaps, taken] = [0, 0];
    const parts: string[] = [];
    const swap = (place: string): void => {
      swaps += 1;
      change({ project, other, place, part: parts[0] ?? "a" });
    };
    const reading = async (path: string, options: { readonly withFileTypes: true }): Promise<unknown> => {
      const found = await real.readdir(path, options);
      const place = /^.*\/run-1(?:\.[0-9a-f-]{36})?(?=\/|$)/.exec(path)?.[0] ?? "";
      if (during !== (place === target ? "first look" : "second look")) return found;
      if (path === place) {
        if (after === "the folder") swap(place);
      } else if (parts.push(path.slice(place.length + 1)) === 2 && after === "its parts") swap(place);
      return found;
    };
    moves = 0;
    const moving = async (from: string, to: string): Promise<void> => {
      moves += 1;
      if (during === "move" && from === target) swap(target);
      return real.rename(from, to);
    };
    void mock.module("node:fs/promises", () => ({ ...real, readdir: reading, rename: moving }));
    const record = async (path: string): Promise<void> => {
      taken += 1;
      expect(dirname(path)).toBe(dirname(target));
      // Nobody who knows the place by its name reaches what goes.
      expect(path).not.toBe(target);
    };
    const answer = await removeOwned({ owner, names: [fixedName("deep"), fixedName("run-1")] }, record);
    return { said: answer.ok ? answer.value : answer.error.why, at: answer.ok ? null : answer.error.path.slice(project.length + 1), taken, swaps, project };
  }
  const only = ({ said, taken, swaps }: Said): Omit<Said, "at"> => ({ said, taken, swaps });
  /** Puts a folder aside, and a link to another in its place. */
  function swap(place: string, to: string): void {
    renameSync(place, join(dirname(place), "aside"));
    symlinkSync(to, place);
    expect(lstatSync(place).isSymbolicLink()).toBe(true);
  }

  test("with no change the place reaches the recorder, once", async () => {
    for (const during of ["first look", "second look", "move"] as const) expect(only(await asked(() => {}, during))).toEqual({ said: "removed", taken: 1, swaps: 1 });
  });

  const links: readonly (readonly [string, string, string])[] = [
    ["the folder itself", RUN, "link"], ["the folder it is in", ".bionic/state/deep", "link"], ["the owned folder", ".bionic/state", "link"], ["the folder above the owned one", ".bionic", "link"],
  ];
  test.each(links)("%s swapped for a link to the same names elsewhere is refused", async (_, place, said) => {
    expect(only(await asked(({ project, other }) => { swap(join(project, place), join(other, place)); }))).toEqual({ said, taken: 0, swaps: 1 });
  });
  test("the project swapped for a link is refused", async () => {
    expect(only(await asked(({ project, other }) => { swap(project, other); }))).toEqual({ said: "no-proof", taken: 0, swaps: 1 });
  });

  test("another folder in its place is refused, whatever moved it there, and a place that is gone too", async () => {
    for (const place of [RUN, ".bionic/state/deep", ".bionic"]) {
      const answer = await asked(({ project, other }) => {
        renameSync(join(project, place), join(project, "aside"));
        renameSync(join(other, place), join(project, place));
      });
      expect({ place, ...only(answer) }).toEqual({ place, said: "changed", taken: 0, swaps: 1 });
    }
    expect(only(await asked(({ project }) => { renameSync(join(project, ".bionic/state/deep"), join(project, "aside")); }))).toEqual({ said: "changed", taken: 0, swaps: 1 });
  });

  // ---- a repository made meanwhile

  /** What git would make of a place, or take for its own there. */
  const repositories: readonly (readonly [string, (place: string) => void])[] = [
    ["a repository", (place) => { mkdirSync(join(place, ".git")); }],
    ["a worktree", (place) => { writeFileSync(join(place, ".git"), "gitdir: /elsewhere\n"); }],
    ["a repository with no files of its own", (place) => {
      for (const name of ["objects", "refs"]) mkdirSync(join(place, name));
      writeFileSync(join(place, "HEAD"), "ref: refs/heads/main\n");
    }],
  ];
  test.each(repositories)("%s made in a part that was read already is not removed, and everything stands where it stood", async (_, make) => {
    for (const during of ["first look", "move"] as const) {
      let made = "";
      const { project, ...answer } = await asked(({ place, part }) => { make(join(place, part)); made = part; }, during, "its parts");
      expect({ during, ...answer }).toEqual({ during, said: "git-folder", at: join(RUN, made), taken: 0, swaps: 1 });
      expect([readdirSync(join(project, ".bionic/state/deep")), readdirSync(join(project, RUN)).sort()]).toEqual([["run-1"], ["a", "b"]]);
    }
  });
  test("what is seen to be a repository where it stands is not moved at all, for somebody may be at work in it", async () => {
    for (const [, make] of repositories) {
      expect(only(await asked(({ place, part }) => { make(join(place, part)); }))).toEqual({ said: "git-folder", taken: 0, swaps: 1 });
      expect(moves).toBe(0);
    }
    expect(only(await asked(() => {}))).toEqual({ said: "removed", taken: 1, swaps: 1 });
    expect(moves).toBe(1);
  });
  test("one that comes to stand round the place is found too, and the place is put back in it", async () => {
    for (const during of ["first look", "move"] as const) {
      const { project, ...answer } = await asked(({ project: top }) => { mkdirSync(join(top, ".bionic/state/deep/.git")); }, during);
      expect({ during, ...answer }).toEqual({ during, said: "git-folder", at: ".bionic/state/deep", taken: 0, swaps: 1 });
      expect(readdirSync(join(project, ".bionic/state/deep")).sort()).toEqual([".git", "run-1"]);
    }
  });
  test("once the last look has begun, one that is made by the place's own name stands beside what goes, and stays", async () => {
    const { project, ...answer } = await asked(({ project: top }) => { mkdirSync(join(top, RUN, "a/.git"), { recursive: true }); }, "second look", "its parts");
    expect(answer).toEqual({ said: "removed", at: null, taken: 1, swaps: 1 });
    expect(readdirSync(join(project, RUN, "a"))).toEqual([".git"]);
  });

  test("what was moved in the place's stead is not removed, and is put back", async () => {
    const { project, ...answer } = await asked(({ project: top, other }) => {
      renameSync(join(top, RUN), join(top, "aside"));
      renameSync(join(other, RUN), join(top, RUN));
      writeFileSync(join(top, RUN, "theirs"), "");
    }, "move");
    expect(answer).toEqual({ said: "changed", at: RUN, taken: 0, swaps: 1 });
    expect([readdirSync(join(project, ".bionic/state/deep")), readdirSync(join(project, RUN)).sort()]).toEqual([["run-1"], ["a", "b", "theirs"]]);
  });
  test("where the name was taken meanwhile nothing is put over what stands there, and it says where the place is now", async () => {
    // The system itself puts a folder over one that is empty.
    for (const theirs of ["file", "folder"] as const) {
      const { project, ...answer } = await asked(({ project: top, place }) => {
        mkdirSync(join(place, "a/.git"));
        if (theirs === "file") writeFileSync(join(top, RUN), "theirs");
        else mkdirSync(join(top, RUN));
      }, "second look");
      expect({ theirs, ...answer }).toMatchObject({ theirs, said: "not-put-back", taken: 0, swaps: 1 });
      expect(answer.at).toMatch(/^\.bionic\/state\/deep\/run-1\.[0-9a-f-]{36}$/);
      expect(existsSync(join(project, answer.at ?? "", "a/.git"))).toBe(true);
      expect(theirs === "file" ? lstatSync(join(project, RUN)).isFile() : readdirSync(join(project, RUN)).length === 0).toBe(true);
    }
  });
});
