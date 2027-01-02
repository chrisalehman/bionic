// What a call of Claude's asks for, before any rule is asked about it: where the paths it names lead on a disk with links and worktrees,
// whose a worktree is, and what the configuration says of the actions the principal is asked about.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { failed, succeeded } from "../payload/ts/core/result.ts";
import { askedBy, memoryWritten, namedPath, ownerOf, placeOf, placeOfAPush } from "../payload/ts/operations/asked.ts";
import { checkoutOf } from "../payload/ts/operations/checkout.ts";
import { worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { storeOf } from "./start/planted.ts";
import { keptAt } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { keepWorktree, put, repositoryWorld } from "./support/run-on-disk.ts";

test("a path is taken from the folder of the call, from the home folder where it says so, and as it stands where it is whole", () => {
  const from = { folder: "/work/a", home: succeeded("/home/me") };
  const noHome = { folder: "/work/a", home: failed({ why: "absent", name: "HOME" } as const) };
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
    const record = keptAt(one, worktreeOwner.place, { worktree: "w1" });
    writeFileSync(record, `${readFileSync(record, "utf8")}${readFileSync(record, "utf8").replaceAll('"digger"', '"weeder"')}`);
    expect((await ownerOf(worktree, store)).agentName).toBe("weeder");
    put(join(one.git, "bionic-3/worktrees/w1/owner.jsonl"), "\nno entry\n");
    await expect(ownerOf(worktree, store)).rejects.toThrow("damaged");
  });
});

test("a push from a folder in no repository has no branch and no name to push, and one from a folder that is not there has no place", async () => {
  const { claudeHome, project } = repositoryWorld();
  expect(await placeOfAPush(claudeHome)).toEqual({ branch: null, branches: new Set(), tags: new Set(), settings: [] });
  expect(await placeOfAPush(project)).toMatchObject({ branch: "main", branches: new Set(["main"]) });
  expect([await placeOfAPush(join(project, "gone")), await placeOfAPush(null)]).toEqual([null, null]);
});

test("a memory file is known by where its path leads beside its text, by whatever case its folder's name has there", () => {
  const { project, claudeHome } = repositoryWorld();
  const checkout = checkoutOf({ folder: project, gitFolder: succeeded(join(project, ".git")), claudeHome });
  const file = join(claudeHome, "projects/-work/memory/a.md");
  put(file, "1");
  symlinkSync(join(claudeHome, "projects/-work"), join(project, "link"));
  const [byText, byPlace] = memoryWritten([placeOf(join(project, "link/memory/a.md"), checkout)], claudeHome);
  expect(byText).toEqual({ written: [join(project, "link/memory/a.md")], projects: join(claudeHome, "projects") });
  expect(byPlace).toEqual({ written: [file, file], projects: join(claudeHome, "projects") });
});

test("the configuration says whether the principal is asked, for which commands beside bionic's own, and what of that list is wrong", () => {
  expect(askedBy("")).toMatchObject({ asks: true, commands: [], faults: [] });
  expect(askedBy("permission-screen: off\n").asks).toBe(false);
  expect(askedBy("permission-screen: perhaps\n").asks).toBe(true);
  const one = askedBy("# a word\nscreen-commands: make ship | public | May it ship?; make more\n");
  expect(one.commands).toEqual([{ command: "make ship", class: "public", question: "May it ship?" }]);
  // Where the line stands is no part of what is wrong, so a line put above it makes it no other list. What it says is.
  expect(one.faults).toEqual([{ line: 0, key: "screen-commands", how: "not-a-value", part: "make more", words: "make ship | public | May it ship?; make more" }]);
  const faults = (line: string): unknown => askedBy(`${line}\n`).faults;
  expect(faults("screen-commands: make more | paid")).not.toEqual(faults("screen-commands: make more"));
  for (const same of ["screen-commands:  make more", "screen-commands: \"make more\"", "screen-commands: 'make more'"]) expect([same, faults(same)]).toEqual([same, faults("screen-commands: make more")]);
  expect(askedBy("# a word\nwatch-interval: nonsense\n").faults).toEqual([]);
});
