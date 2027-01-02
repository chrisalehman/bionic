// What a call of Claude's asks for, before any rule is asked about it: where the paths it names lead on a disk with links and worktrees,
// whose a worktree is, and what the configuration says of the actions the principal is asked about.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, symlinkSync } from "node:fs";
import { join } from "node:path";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { askedBy, namedPath, ownerOf, placeOf } from "../payload/ts/operations/asked.ts";
import { checkoutOf } from "../payload/ts/operations/checkout.ts";
import { storeOf } from "./start/planted.ts";
import { at } from "./support/rule-cases.ts";
import { keepWorktree, put, repositoryWorld } from "./support/run-on-disk.ts";

test("a path is taken from the folder of the call, from the home folder where it says so, and as it stands where it is whole", () => {
  const from = { folder: "/work/a", home: succeeded("/home/me") };
  const noHome = { folder: "/work/a", home: failed({ why: "no-folder", name: "HOME" }) } as unknown as Parameters<typeof namedPath>[1];
  expect(["b.ts", "../c.ts", "/etc/hosts", "~/notes.md", "~other/notes.md"].map((path) => namedPath(path, from))).toEqual(["/work/a/b.ts", "/work/a/../c.ts", "/etc/hosts", "/home/me/notes.md", "/work/a/~other/notes.md"]);
  expect(namedPath("~/notes.md", noHome)).toBe("/work/a/~/notes.md");
});

describe("PLACE", () => {
  const made = async () => {
    const one = repositoryWorld();
    const worktree = keepWorktree(one, "w1", "digger", at(1));
    const store = await storeOf(one);
    return { one, worktree, store, checkout: checkoutOf({ folder: one.project, gitFolder: succeeded(one.git), claudeHome: one.claudeHome }) };
  };
  test("it is the main checkout's or a worktree's, also where a link leads there and where the path goes up from the end of one", async () => {
    const { one: { project }, worktree, checkout } = await made();
    expect(placeOf(join(project, "a.ts"), checkout)).toMatchObject({ path: join(project, "a.ts"), worktree: null });
    expect(placeOf(join(worktree, "deep/a.ts"), checkout).worktree).toBe(worktree);
    mkdirSync(join(worktree, "deep"), { recursive: true });
    symlinkSync(join(worktree, "deep"), join(project, "link"));
    expect(placeOf(join(project, "link/a.ts"), checkout)).toMatchObject({ spots: [join(worktree, "deep/a.ts"), join(worktree, "deep/a.ts")], worktree });
    // Written so, the harness goes up from where the link stands, and the disk from where it leads.
    const up = placeOf(`${project}/link/../a.ts`, checkout);
    expect(up).toMatchObject({ path: join(project, "a.ts"), spots: [join(project, "a.ts"), join(worktree, "a.ts")], worktree });
  });
  test("a worktree is whose its record says last, and one without a record is nobody's", async () => {
    const { one, worktree, store } = await made();
    expect(await ownerOf(worktree, store)).toMatchObject({ id: "w1", path: worktree, agentName: "digger" });
    expect(await ownerOf(join(one.project, ".worktrees/w2"), store)).toMatchObject({ id: "w2", agentName: null });
    put(join(one.git, "bionic-3/worktrees/w1/owner.jsonl"), "\nno entry\n");
    await expect(ownerOf(worktree, store)).rejects.toThrow("damaged");
  });
});

test("the configuration says whether the principal is asked, for which commands beside bionic's own, and what of that list is wrong", () => {
  expect(askedBy("")).toMatchObject({ asks: true, commands: [], faults: [] });
  expect(askedBy("permission-screen: off\n").asks).toBe(false);
  expect(askedBy("permission-screen: perhaps\n").asks).toBe(true);
  const one = askedBy("# a word\nscreen-commands: make ship | public | May it ship?; make more\n");
  expect(one.commands).toEqual([{ command: "make ship", class: "public", question: "May it ship?" }]);
  // Where the line stands is no part of what is wrong, so a line put above it makes it no other list.
  expect(one.faults).toEqual([{ line: 0, key: "screen-commands", how: "not-a-value", part: "make more" }]);
  expect(askedBy("# a word\nwatch-interval: nonsense\n").faults).toEqual([]);
});
