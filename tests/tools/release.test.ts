// The tools on a release from end to end: what each does where it may, with what git and the run's record hold of it after, each rule on a
// call it refuses, and who may not call. Each call is put to the plugin as it ships, through the stub.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, existsSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { short } from "../../payload/ts/core/text/commit.ts";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { documentCopy } from "../../payload/ts/formats/claims/document-copy.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { idOf } from "../formats/samples.ts";
import { session as sessionWith, SHIPPED, WITH_BUN, type World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { type Entry, headOf, heardOf, open, type Setting, testEntries, worldOf } from "../support/guarded-command.ts";
import { type Answer as GhAnswer, type Asked, ghStandIn, type StandIn } from "../support/gh-stand-in.ts";
import { git } from "../support/host.ts";
import { CORE, keptAt, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, keepInRun, planAt, put, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import { baseOf, changes, FAILURE, hosted, HOSTED, keepApproval, keepFullTestRun, keepReading, pageOf, readyWorld, releaseWorld, VERSION } from "../support/release-world.ts";
import { answer, answerOf, call, done, expectOnlyTheOrchestrator, message, not, ruled } from "../support/tool-answers.ts";
import { twoRuns } from "../support/two-runs.ts";

const LIMIT = 60_000;
/** The entries of these kinds, as the record has them. */
const entriesOf = (one: World, ...kinds: readonly Entry["kind"][]): readonly Entry[] => runEntriesOf(one).filter(({ kind }) => kinds.includes(kind));

/** The session, at work in another folder than the project's. */
const openIn = (one: World, cwd: string): ClaudeCode => sessionWith(SHIPPED, { session: SESSION, members: { cwd } }, one);

// ---- a release check

const CHECK = "release-check: sh check.sh\n";
/** A run with a release check and one commit of code since it began. */
const CHECKED: Setting = { configuration: CHECK, entries: [FAILURE], then: ({ project }) => { committed(project, { "a.ts": "1\n" }); } };
const copyOf = (one: World, commit = baseOf(one)): string => join(one.project, ".worktrees", `checks-${commit}`);
/** The command of the check from one commit to the head, as the person's shell is to read it. */
const commandOf = (one: World, { base = baseOf(one), release = base, folder = one.project }: { readonly base?: string; readonly release?: string; readonly folder?: string } = {}): string =>
  `(cd ${copyOf(one, base)} && BIONIC_CHECK_PROJECT=${one.project} BIONIC_CHECK_BASE=${base} BIONIC_CHECK_HEAD=${headOf(folder)} BIONIC_CHECK_TREE=${folder} BIONIC_CHECK_RELEASE=${release} BIONIC_CHECK_BRANCH=work sh -c 'sh check.sh')`;

/** The event after a shell call, which reports how a check ended that was typed in the main checkout. */
function reported(one: World, call: string, as: "passed" | "failed", clean = true): void {
  const path = keptAt(one, testRuns.place, { worktree: "main-checkout" });
  mkdirSync(dirname(path), { recursive: true, mode: 0o700 });
  appendFileSync(path, `\n${write(testRuns, {
    at: at(50), core: CORE, session: idOf("session", SESSION), call: idOf("tool-call", call), override: null,
    entry: { kind: "test-run-reported", report: as === "passed" ? { as } : { as, exitLine: "Exit code 1" }, ran: maskCommand({ raw: "as it ran" }), state: { commit: headOf(one.project), clean } },
  })}`);
}
/** Types the command in the main checkout, and reports it. */
async function ran(claude: ClaudeCode, one: World, command: string, as: "passed" | "failed", call = "toolu_check"): Promise<void> {
  expect((await heardOf(claude, one, command, {}, { call })).decision).toBe("none");
  expect(testEntries(one, "main-checkout").at(-1)?.call).toBe(idOf("tool-call", call));
  reported(one, call, as);
}
const notRun = (one: World, command = commandOf(one)) => not(
  ruled("release-check-passed", { commit: headOf(one.project), command, found: "not-run" }),
  message("release-check-to-run", { folder: one.project, copy: copyOf(one) }),
);
const results = (one: World): readonly unknown[] => entriesOf(one, "evidence-recorded").map((entry) => (entry.kind === "evidence-recorded" ? [entry.name, entry.value, entry.commit, entry.step] : entry));

describe("CHECK", () => {
  const TOOL = "release_check";

  test("before it was run it names the command to the letter, makes the folder the check is read from, starts nothing and records nothing", async () => {
    const one = worldOf(CHECKED);
    await using claude = open(one);
    expect(existsSync(copyOf(one))).toBe(false);
    expect(await answer(claude, TOOL)).toEqual(notRun(one));
    expect(headOf(copyOf(one))).toBe(idOf("commit", baseOf(one)));
    expect(results(one)).toEqual([]);
    await claude.endCore();
    expect(await answer(claude, TOOL)).toEqual(notRun(one));
  }, LIMIT);

  test("typed as it was named and reported as passed it is recorded for that commit, once, and the same call says so again", async () => {
    const one = worldOf(CHECKED);
    await using claude = open(one);
    await answer(claude, TOOL);
    await ran(claude, one, commandOf(one), "passed");
    const passed = done(message("release-check-counts", { commit: headOf(one.project), base: baseOf(one), from: "run-start", tag: "" }));
    expect(await answer(claude, TOOL)).toEqual(passed);
    expect(results(one)).toEqual([["release-check", "passed", headOf(one.project), 4]]);
    await claude.endCore();
    expect(await answer(claude, TOOL)).toEqual(passed);
    expect(results(one)).toHaveLength(1);
  }, LIMIT);

  test("a check that failed is recorded as failed, and one of a later commit has to be run anew", async () => {
    const one = worldOf(CHECKED);
    await using claude = open(one);
    await answer(claude, TOOL);
    await ran(claude, one, commandOf(one), "failed");
    const failedAt = headOf(one.project);
    expect(await answer(claude, TOOL)).toEqual(not(ruled("release-check-passed", { commit: failedAt, command: commandOf(one), found: "failed" }), message("release-check-to-run", { folder: one.project, copy: copyOf(one) })));
    expect(results(one)).toEqual([["release-check", "failed", failedAt, 4]]);
    committed(one.project, { "a.ts": "2\n" });
    expect(await answer(claude, TOOL)).toEqual(notRun(one));
  }, LIMIT);

  test("it is over what came since the last tag of the branch it goes into, and a version that changes its own check is told of it", async () => {
    const one = worldOf({ ...CHECKED, then: ({ project }) => {
      const last = committed(project, { "check.sh": "exit 0\n", "tools/judge.sh": "1\n" });
      git(project, "branch", "-f", "trunk", last);
      git(project, "tag", "v1.9.0", last);
      committed(project, { "check.sh": "exit 1\n", "tools/judge.sh": "2\n", "a.ts": "1\n" });
    }, configuration: `${CHECK}release-check-files: tools/*.sh\n` });
    const last = git(one.project, "rev-parse", "v1.9.0");
    await using claude = open(one);
    const weaker = ruled("release-changes-its-own-check", { base: last, files: ["check.sh", "tools/judge.sh"] });
    const command = commandOf(one, { base: last });
    expect(await answer(claude, TOOL)).toEqual(not(
      ruled("release-check-passed", { commit: headOf(one.project), command, found: "not-run" }), weaker, message("release-check-to-run", { folder: one.project, copy: copyOf(one, last) }),
    ));
    await ran(claude, one, command, "passed");
    expect(await answer(claude, TOOL)).toEqual(done(message("release-check-counts", { commit: headOf(one.project), base: last, from: "tag", tag: "v1.9.0" }), weaker));
  }, LIMIT);

  test("where a worktree has the working branch checked out, it is typed there and read there", async () => {
    const one = worldOf({ ...CHECKED, then: ({ project }) => {
      committed(project, { "a.ts": "1\n" });
      git(project, "checkout", "-q", "-b", "elsewhere");
      git(project, "worktree", "add", "-q", join(project, ".worktrees/wave"), "work");
    } });
    const folder = join(one.project, ".worktrees/wave");
    await using claude = open(one);
    const command = commandOf(one, { folder });
    expect(await answer(claude, TOOL)).toEqual(not(ruled("release-check-passed", { commit: headOf(folder), command, found: "not-run" }), message("release-check-to-run", { folder, copy: copyOf(one) })));
    await heardOf(claude, one, command, {}, { folder, call: "toolu_check" });
    expect([testEntries(one, "wave").length, testEntries(one, "main-checkout").length]).toEqual([1, 0]);
  }, LIMIT);

  test("a check over fewer commits is no check of the release: typed by hand it is not even kept", async () => {
    const one = worldOf({ ...CHECKED, then: ({ project }) => { committed(project, { "a.ts": "1\n" }); committed(project, { "a.ts": "2\n" }); } });
    await using claude = open(one);
    await answer(claude, TOOL);
    const shorter = commandOf(one).replace(`BIONIC_CHECK_BASE=${baseOf(one)}`, `BIONIC_CHECK_BASE=${git(one.project, "rev-parse", "HEAD~1")}`);
    await heardOf(claude, one, shorter);
    expect(testEntries(one, "main-checkout")).toEqual([]);
  }, LIMIT);

  test("a check that passed and changed the folder it was read from is recorded as failed", async () => {
    const one = worldOf(CHECKED);
    await using claude = open(one);
    await answer(claude, TOOL);
    await ran(claude, one, commandOf(one), "passed");
    put(join(copyOf(one), ".gitignore"), "more\n");
    expect(await answer(claude, TOOL)).toEqual(not(
      ruled("release-check-leaves-its-copy", { folder: copyOf(one), moved: false, changed: [".gitignore"] }), message("release-check-to-run", { folder: one.project, copy: copyOf(one) }),
    ));
    expect(results(one)).toEqual([["release-check", "failed", headOf(one.project), 4]]);
  }, LIMIT);

  const REFUSED: Readonly<Record<string, { readonly setting: Setting; readonly says: (one: World) => string }>> = {
    "a working branch that is checked out nowhere": {
      setting: { ...CHECKED, branch: "elsewhere" }, says: () => ruled("release-check-reads-one-commit", { branch: "work", folder: "", uncommitted: [] }),
    },
    "a change that waits to be committed": {
      setting: { ...CHECKED, then: ({ project }) => { committed(project, { "a.ts": "1\n" }); put(join(project, "a.ts"), "2\n"); } },
      says: ({ project }) => ruled("release-check-reads-one-commit", { branch: "work", folder: project, uncommitted: ["a.ts"] }),
    },
    "a release of nothing": {
      setting: { configuration: CHECK }, says: (one) => ruled("release-range-holds-commits", { into: "trunk", base: baseOf(one), head: headOf(one.project) }),
    },
  };
  for (const [what, { setting, says }] of Object.entries(REFUSED)) {
    test(`refused, with no folder made and nothing recorded: ${what}`, async () => {
      const one = worldOf(setting);
      await using claude = open(one);
      expect(await answer(claude, TOOL)).toEqual(not(says(one)));
      expect([existsSync(copyOf(one)), results(one)]).toEqual([false, []]);
    }, LIMIT);
  }

  test("a project without a release check owes none", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(await answer(claude, TOOL)).toEqual(done(message("release-has-no-check", {})));
  }, LIMIT);
  test("where git is kept back that is said, and nothing is recorded", async () => {
    const one = worldOf(CHECKED);
    git(one.project, "config", "core.editor", "an-editor");
    await using claude = open(one);
    const [text, failed] = await answer(claude, TOOL);
    expect([text.includes("core.editor"), failed, results(one)]).toEqual([true, true, []]);
  }, LIMIT);
});

// ---- a part of the entry

describe("WRITE-PART", () => {
  const TOOL = "release_write-part";
  const entryOf = (folder: string, commit = "HEAD"): string => `${git(folder, "show", `${commit}:CHANGELOG.md`)}\n`;
  const partsOf = (one: World): readonly unknown[] => entriesOf(one, "release-part-written").map((entry) => (entry.kind === "release-part-written" ? [entry.part, entry.task, entry.commit, entry.branch] : entry));
  const LIMITS = "### Known limits\n\nWritten by bionic from what the reviews found and the release leaves as it is, in the order it was recorded.\n\n";
  const leaky = (one: World): void => { keepReading(one, "adversarial", { result: "flag", causes: [{ title: "The bank gives way", becomes: "defer" }, { title: "Frogs", becomes: "defer" }] }); };
  const written = (one: World, part: "reviews" | "known-limits", items: number, branch = "work", folder = one.project) =>
    done(message("release-part-in-entry", { part, version: VERSION, branch, commit: headOf(folder), items }));
  const reviewed = (one: World, seconds: number): string => `- The review of evidence (whole) passed at ${baseOfHead(one)}, ${at(seconds)} (\`evidence.md\`)\n`;
  const baseOfHead = (one: World): string => short(git(one.project, "rev-parse", "HEAD~1"));

  test("the known limits are committed alone into the version's entry on the working branch, and the record names the commit", async () => {
    const one = releaseWorld({ then: (it) => { leaky(it); put(join(it.project, "b.ts"), "not yet\n"); } });
    const before = headOf(one.project);
    await using claude = open(one);
    expect(await answer(claude, TOOL, { task: "T7", part: "known-limits" })).toEqual(written(one, "known-limits", 2));
    expect(entryOf(one.project)).toBe(changes(`${LIMITS}- The bank gives way.\n- Frogs.\n\n`));
    expect([git(one.project, "rev-parse", "HEAD~1"), git(one.project, "show", "--name-only", "--format=", "HEAD"), git(one.project, "status", "--porcelain")]).toEqual([before, "CHANGELOG.md", "?? b.ts"]);
    expect(git(one.project, "worktree", "list").split("\n")).toHaveLength(1);
    expect(partsOf(one)).toEqual([["known-limits", "T7", headOf(one.project), "work"]]);
    await claude.endCore();
    expect(await answer(claude, TOOL, { task: "T7", part: "known-limits" })).toEqual(done(ruled("part-needs-no-writing", { part: "known-limits", version: VERSION, why: "as-it-is" })));
    expect(partsOf(one)).toHaveLength(1);
  }, LIMIT);

  test("the reviews are written after the approval, and the approval holds over them", async () => {
    const one = releaseWorld({ then: (it) => { keepReading(it, "evidence"); } });
    await using claude = open(one);
    expect(await answer(claude, TOOL, { task: "T8", part: "reviews" })).toEqual(not(ruled("reviews-part-follows-the-approval", { task: "T8" })));
    keepApproval(one);
    expect(await answer(claude, TOOL, { task: "T8", part: "reviews" })).toEqual(written(one, "reviews", 1));
    expect(entryOf(one.project)).toContain(reviewed(one, 10));
    expect(partsOf(one)).toEqual([["reviews", "T8", headOf(one.project), "work"]]);
  }, LIMIT);

  test("what a task of its own writes goes on that task's branch, and what is asked from another branch's folder on that one", async () => {
    const one = releaseWorld({
      worktrees: { entry: { agent: "writer", task: "T7" }, beside: { agent: "other", task: "T1" } },
      run: [{ kind: "task-started", task: idOf("task", "T7"), worktree: idOf("worktree", "entry") }],
      then: (it) => { leaky(it); for (const name of ["entry", "beside"]) git(join(it.project, ".worktrees", name), "merge", "-q", "work"); },
    });
    const [main, entry, beside] = [one.project, join(one.project, ".worktrees/entry"), join(one.project, ".worktrees/beside")];
    const before = headOf(main);
    await using claude = open(one);
    expect(await answer(claude, TOOL, { task: "T7", part: "known-limits" })).toEqual(written(one, "known-limits", 2, "wt/entry", entry));
    expect([headOf(main), headOf(beside)]).toEqual([before, before]);
    await using there = openIn(one, beside);
    expect(await answer(there, TOOL, { task: "T8", part: "known-limits" })).toEqual(written(one, "known-limits", 2, "wt/beside", beside));
    expect(headOf(main)).toBe(before);
  }, LIMIT);

  test("a branch that no folder has is moved all the same, and a limit that is fixed leaves the entry", async () => {
    const one = releaseWorld({ then: ({ project }) => {
      committed(project, { "CHANGELOG.md": changes(`${LIMITS}- By hand.\n\n`) });
      git(project, "checkout", "-q", "trunk");
    } });
    await using claude = open(one);
    const said = await answer(claude, TOOL, { task: "T7", part: "known-limits" });
    expect(said).toEqual(done(message("release-part-in-entry", { part: "known-limits", version: VERSION, branch: "work", commit: git(one.project, "rev-parse", "work"), items: 0 })));
    expect([entryOf(one.project, "work"), git(one.project, "symbolic-ref", "--short", "HEAD")]).toEqual([changes(), "trunk"]);
  }, LIMIT);

  const REFUSED: Readonly<Record<string, { readonly setting: Setting; readonly given: { readonly task: string; readonly part: string }; readonly says: (one: World) => string }>> = {
    "a task the plan has not": { setting: {}, given: { task: "T99", part: "reviews" }, says: () => ruled("part-is-written-for-its-task", { part: "reviews", task: "T99", kind: "", why: "no-task" }) },
    "the reviews for the task that writes the entry": { setting: {}, given: { task: "T7", part: "reviews" }, says: () => ruled("part-is-written-for-its-task", { part: "reviews", task: "T7", kind: "document", why: "other-kind" }) },
    "a task that is over": {
      setting: { run: [{ kind: "task-dropped", task: idOf("task", "T7"), reason: "no need", direction: null }] }, given: { task: "T7", part: "known-limits" },
      says: () => ruled("part-is-written-for-its-task", { part: "known-limits", task: "T7", kind: "document", why: "over" }),
    },
    "known limits where the page of a review is no longer the one that was recorded": {
      setting: { then: (one) => { leaky(one); put(pageOf(one, "adversarial"), "gone\n"); } }, given: { task: "T7", part: "known-limits" },
      says: () => message("release-reviews-unread", { questions: ["adversarial"] }),
    },
    "a known limit with no entry to stand in": {
      setting: { then: (one) => { committed(one.project, { "CHANGELOG.md": "# Changes\n" }); leaky(one); } }, given: { task: "T7", part: "known-limits" },
      says: () => ruled("part-has-its-entry", { part: "known-limits", version: VERSION, items: 2 }),
    },
    "a list of changes somebody is writing in": {
      setting: { then: (one) => { leaky(one); put(join(one.project, "CHANGELOG.md"), "mine\n"); } }, given: { task: "T7", part: "known-limits" },
      says: ({ project }) => ruled("branch-can-take-a-part", { branch: "work", folders: [project], why: "uncommitted" }),
    },
  };
  for (const [what, { setting, given, says }] of Object.entries(REFUSED)) {
    test(`refused, with nothing committed and nothing recorded: ${what}`, async () => {
      const one = releaseWorld(setting);
      const before = headOf(one.project);
      await using claude = open(one);
      expect(await answer(claude, TOOL, given)).toEqual(not(says(one)));
      expect([headOf(one.project), partsOf(one), git(one.project, "worktree", "list").split("\n").length]).toEqual([before, [], 1]);
    }, LIMIT);
  }
});

// ---- a correction of it

describe("CORRECT", () => {
  const TOOL = "release_correct";
  /** An approved release whose entry was reworded since. */
  const reworded = (text = changes().replace("It holds water.", "It holds all the water.")): Setting => ({ then: (it) => { keepApproval(it); committed(it.project, { "CHANGELOG.md": text, "docs/guide.md": "How to swim\n" }); } });
  const approvedAt = (one: World) => idOf("commit", git(one.project, "rev-parse", "HEAD~1"));

  test("the principal is asked, and on their yes the approval is kept over the change of the entry, once", async () => {
    const one = releaseWorld(reworded());
    await using claude = open(one);
    const made = await call(claude, TOOL);
    expect(made.before.decision).toBe("asked");
    const stands = done(message("release-correction-stands", { version: VERSION, approved: approvedAt(one), corrected: headOf(one.project) }));
    expect(answerOf(made)).toEqual(stands);
    expect(entriesOf(one, "release-corrected")).toEqual([{
      kind: "release-corrected", approved: approvedAt(one), corrected: headOf(one.project), files: ["CHANGELOG.md", "docs/guide.md"], direction: { how: "permission-prompt", call: idOf("tool-call", made.id) },
    }]);
    await claude.endCore();
    expect(await answer(claude, TOOL)).toEqual(stands);
    expect(entriesOf(one, "release-corrected")).toHaveLength(1);
  }, LIMIT);
  test("on their no nothing is recorded", async () => {
    const one = releaseWorld(reworded());
    await using claude = open(one);
    await call(claude, TOOL, {}, "person-no");
    expect(entriesOf(one, "release-corrected")).toEqual([]);
  }, LIMIT);

  const REFUSED: Readonly<Record<string, { readonly setting: Setting; readonly says: (one: World) => string }>> = {
    "a release nobody approved": { setting: {}, says: (one) => ruled("correction-follows-an-approved-release", { version: VERSION, approved: "", head: headOf(one.project) }) },
    "a working branch that stands where the release was approved": {
      setting: { then: (one) => { keepApproval(one); } }, says: (one) => ruled("correction-follows-an-approved-release", { version: VERSION, approved: headOf(one.project), head: headOf(one.project) }),
    },
    "code that changed since": {
      setting: { then: (one) => { keepApproval(one); committed(one.project, { "a.ts": "2\n", "CHANGELOG.md": changes("More.\n\n") }); } },
      says: (one) => ruled("correction-changes-documents-alone", { approved: approvedAt(one), files: ["a.ts"] }),
    },
    "other prose alone": {
      setting: { then: (one) => { keepApproval(one); committed(one.project, { "docs/guide.md": "How to swim\n" }); } }, says: (one) => ruled("correction-changes-the-entry", { version: VERSION, approved: approvedAt(one) }),
    },
    "a line of another entry": { setting: reworded(changes().replace("It drains.", "It dries.")), says: (one) => ruled("correction-stays-in-its-entry", { version: VERSION, approved: approvedAt(one), line: 9, side: "corrected" }) },
  };
  for (const [what, { setting, says }] of Object.entries(REFUSED)) {
    test(`refused, with nothing recorded: ${what}`, async () => {
      const one = releaseWorld(setting);
      await using claude = open(one);
      expect(await answer(claude, TOOL)).toEqual(not(says(one)));
      expect(entriesOf(one, "release-corrected")).toEqual([]);
    }, LIMIT);
  }
});

// ---- its pull request

describe("PUBLISH", () => {
  const TOOL = "release_publish";
  const PULL = `${HOSTED}/pull/7`;
  const PAGE = "# A pond to swim in\n\n## Summary\n\nIt holds water.\n\n## What changed\n\nA pond was dug.\n\n## Upgrade notes\n\nNone.\n";
  const page = (one: World, text = PAGE): void => { put(join(one.project, ".bionic/docs/record/pr-summary.md"), text); };
  /** A host at which no pull request is open and one can be opened. */
  const NONE_OPEN: readonly GhAnswer[] = [{ to: ["pr", "list"], out: "[]" }, { to: ["pr", "create"], out: `${PULL}\n` }];
  const withGh = (one: World, gh: StandIn): ClaudeCode => open(one, { env: { PATH: `${dirname(gh.program)}:${WITH_BUN}` } });
  const bareOf = ({ project }: World): string => git(project, "config", "remote.origin.pushurl");
  const pushedTo = (one: World): string => git(bareOf(one), "for-each-ref", "--format=%(refname:short) %(objectname)");
  const requests = (one: World): readonly Entry[] => entriesOf(one, "pull-request-recorded");
  const named = ({ words }: Asked, option: string): string | undefined => words[words.indexOf(option) + 1];
  const carried = (one: World, address = PULL) => ({ address, branch: "work", commit: headOf(one.project), into: "trunk" });
  const reviewsIn = (one: World): string => message("release-part-in-entry", { part: "reviews", version: VERSION, branch: "work", commit: headOf(one.project), items: 3 });

  test("the approved version is pushed with its reviews in the entry, one pull request is opened with the page and the facts, and the record names it", async () => {
    const one = readyWorld({ then: page });
    const approved = headOf(one.project);
    const gh = ghStandIn(NONE_OPEN);
    await using claude = withGh(one, gh);
    const made = await call(claude, TOOL, { version: VERSION });
    expect(made.before.decision).toBe("none");
    expect(answerOf(made)).toEqual(done(reviewsIn(one), message("release-published", { version: VERSION, how: "opened", ...carried(one) })));
    expect([git(one.project, "rev-parse", "HEAD~1"), pushedTo(one)]).toEqual([approved, `work ${headOf(one.project)}`]);
    expect(requests(one)).toEqual([{ kind: "pull-request-recorded", ...carried(one), byHand: false }]);
    const create = gh.asked().at(-1);
    if (create === undefined) throw new Error("gh was not asked");
    expect([named(create, "--title"), named(create, "--head"), named(create, "--base"), create.words.includes("--draft")]).toEqual(["A pond to swim in", "work", "trunk", false]);
    for (const part of ["## Summary\n\nIt holds water.", "## Testing\n\n- ", "## Review\n\n- evidence: passed", "## Known limits\n\n- "]) expect(named(create, "--body")).toContain(part);
  }, LIMIT);

  test("gh stands in a folder outside every repository and is told the repository and the branch, and nothing outside the closed list is started", async () => {
    const one = readyWorld({ then: page });
    const gh = ghStandIn(NONE_OPEN);
    await using claude = withGh(one, gh);
    await answer(claude, TOOL, { version: VERSION });
    expect(gh.asked().map(({ words }) => words.slice(0, 2).join(" "))).toEqual(["pr list", "pr create"]);
    for (const asked of gh.asked()) {
      expect([named(asked, "--repo"), named(asked, "--head")]).toEqual(["code.invalid/shop/app", "work"]);
      expect(spawnSync("git", ["rev-parse", "--git-dir"], { cwd: asked.folder }).status).toBe(128);
    }
  }, LIMIT);

  test("the same call again, in a core started anew, pushes and opens nothing more", async () => {
    const one = readyWorld({ then: page });
    const gh = ghStandIn(NONE_OPEN);
    await using claude = withGh(one, gh);
    await answer(claude, TOOL, { version: VERSION });
    const before = gh.asked().length;
    await claude.endCore();
    const again = done(message("release-request-recorded", carried(one)));
    expect(await answer(claude, TOOL, { version: VERSION })).toEqual(again);
    await claude.endCore();
    expect(await answer(claude, TOOL, { version: VERSION })).toEqual(again);
    expect([gh.asked().length, requests(one).length]).toEqual([before, 1]);
  }, LIMIT);
});

// ---- what is said of it

describe("SHOW", () => {
  const TOOL = "release_show";
  const section = (heading: string, ...lines: readonly string[]): string => message("release-section", { heading, lines });
  const NOT_KNOWN = "Added by the orchestrator itself: not known, for a plan that was approved is not there any more.";

  test("the facts of the pull request are told section by section, from the record and the reviews, and nothing is recorded", async () => {
    const one = releaseWorld({
      run: [{ kind: "task-started", task: idOf("task", "T1"), worktree: null }],
      then: (it) => {
        keepReading(it, "evidence", { causes: [{ title: "The bank gives way", becomes: "defer" }] });
        keepInRun(it, at(11), [{ kind: "landed", task: idOf("task", "T1"), commit: headOf(it.project), how: "queue" }, { kind: "diagnosis-recorded", question: "structure", missed: "a", cause: "b", belongs: "c", adds: 1, kept: null, decided: "d" }]);
      },
    });
    const before = runEntriesOf(one).length;
    const told = done(
      message("release-facts", { run: RUN }),
      section("Testing", "No full test run of this version has a result.", "Tasks: 1 of 5 landed.", NOT_KNOWN, "Full test runs in all: 0.", "Decided by the orchestrator itself: 1 reason why a review failed again."),
      section("Review", "evidence: passed, evidence.md"), section("Known limits", "The bank gives way."), section("Decision records", "None was written."),
    );
    await using claude = open(one);
    expect(await answer(claude, TOOL, { part: "pull-request-facts" })).toEqual(told);
    await claude.endCore();
    expect(await answer(claude, TOOL, { part: "pull-request-facts" })).toEqual(told);
    expect(runEntriesOf(one)).toHaveLength(before);
  }, LIMIT);

  test("a task the approved plan had not is the orchestrator's own, and the records the plan names are told", async () => {
    const one = releaseWorld({ head: ["adrs: adrs/adr-007-ponds.md"], then: (it) => {
      const [approved] = entriesOf(it, "approval-given").flatMap((entry) => (entry.kind === "approval-given" ? entry.documents : []));
      const text = readFileSync(planAt(it), "utf8");
      if (approved === undefined) throw new Error("the plan was approved with no text");
      put(keptAt(it, documentCopy.place, { digest: approved }), text);
      put(planAt(it), `${text.trimEnd()}\n| T9 | 4 | build | Plant reeds | - | 30 | - | b.ts | - |\n`);
    } });
    await using claude = open(one);
    const [text] = await answer(claude, TOOL, { part: "pull-request-facts" });
    expect(text).toContain("Added by the orchestrator itself: T9.");
    expect(text).toContain("adr-007-ponds.md");
  }, LIMIT);

  test("the release check is told with its exact command and how it stands, and nothing is made or recorded", async () => {
    const one = worldOf(CHECKED);
    await using claude = open(one);
    const missing = message("release-check-needs-its-folder", { copy: copyOf(one) });
    const unmade = not(ruled("release-check-passed", { commit: headOf(one.project), command: commandOf(one), found: "not-run" }), missing);
    expect(await answer(claude, TOOL, { part: "release-check" })).toEqual(done(...unmade[0].split("\n\n")));
    expect(existsSync(copyOf(one))).toBe(false);
    await answer(claude, "release_check");
    await ran(claude, one, commandOf(one), "passed");
    expect(await answer(claude, TOOL, { part: "release-check" })).toEqual(done(message("release-check-seen", { commit: headOf(one.project), base: baseOf(one), from: "run-start", tag: "", isRecorded: false })));
    expect(results(one)).toEqual([]);
    await answer(claude, "release_check");
    expect(await answer(claude, TOOL, { part: "release-check" })).toEqual(done(message("release-check-seen", { commit: headOf(one.project), base: baseOf(one), from: "run-start", tag: "", isRecorded: true })));
  }, LIMIT);
  test("a project without a release check has none to show", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(await answer(claude, TOOL, { part: "release-check" })).toEqual(done(message("release-has-no-check", {})));
  }, LIMIT);
  test("another session of the project may read it, and with no run there is none to tell of", async () => {
    const one = worldOf({ noRun: true });
    await using claude = open(one);
    const [text, failed] = await answer(claude, TOOL, { part: "pull-request-facts" });
    expect([text, failed]).toEqual([message("run-not-named", { open: [] }), true]);
  }, LIMIT);
});

test("only the orchestrator of the run may call them", async () => { await expectOnlyTheOrchestrator(twoRuns(), "release_check", {}); await expectOnlyTheOrchestrator(twoRuns(), "release_correct", {}); }, LIMIT);
