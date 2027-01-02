// The tools on a release from end to end: what each does where it may, with what git and the run's record hold of it after, each rule on a
// call it refuses, and who may not call. Each call is put to the plugin as it ships, through the stub.
import "../preload.ts";
import { describe, expect } from "bun:test";
import { spawnSync } from "node:child_process";
import { appendFileSync, chmodSync, existsSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { short } from "../../payload/ts/core/text/commit.ts";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { digestOfValue } from "../../payload/ts/core/text/digest.ts";
import { documentCopy } from "../../payload/ts/formats/claims/document-copy.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { wordingOfSaid } from "../../payload/ts/messages/said.ts";
import type { Called } from "../../payload/ts/operations/caller.ts";
import { knownLimitsAnew } from "../../payload/ts/operations/releases.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { idOf } from "../formats/samples.ts";
import { session as sessionWith, SHIPPED, storeOf, type World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { type Entry, headOf, heardOf, open, PROMPT, type Setting, testEntries, TESTS, worldOf } from "../support/guarded-command.ts";
import { besideOthers } from "../support/few-at-once.ts";
import { type Answer as GhAnswer, type Asked, ghStandIn } from "../support/gh-stand-in.ts";
import { git } from "../support/host.ts";
import { CORE, keepLines, keptAt, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, keepInRun, planAt, put, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import { baseOf, changes, FAILURE, HOSTED, keepApproval, keepFullTestRun, keepReading, NONE_OPEN, PAGE, page, pageOf, PULL, QUESTIONS, type Ready, readyWorld, RELEASE_TASKS, releaseWorld, TIMED, VERSION, withGh } from "../support/release-world.ts";
import { answer, answerOf, call, done, expectOnlyTheOrchestrator, message, not, ruled } from "../support/tool-answers.ts";
import { ALONE, before, inSession, keepAgent, OF_PAYMENTS, turnedAway, twoRuns } from "../support/two-runs.ts";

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

  besideOthers("before it was run it names the command to the letter, makes the folder the check is read from, starts nothing and records nothing", async () => {
    const one = worldOf(CHECKED);
    await using claude = open(one);
    expect(existsSync(copyOf(one))).toBe(false);
    expect(await answer(claude, TOOL)).toEqual(notRun(one));
    expect(headOf(copyOf(one))).toBe(idOf("commit", baseOf(one)));
    expect(results(one)).toEqual([]);
    await claude.endCore();
    expect(await answer(claude, TOOL)).toEqual(notRun(one));
  }, LIMIT);

  besideOthers("typed as it was named and reported as passed it is recorded for that commit, once, and the same call says so again", async () => {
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

  besideOthers("a check that failed is recorded as failed, and one of a later commit has to be run anew", async () => {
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

  besideOthers("it is over what came since the last tag of the branch it goes into, and a version that changes its own check is told of it", async () => {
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

  besideOthers("where a worktree has the working branch checked out, it is typed there and read there", async () => {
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

  besideOthers("a check over fewer commits is no check of the release: typed by hand it is not even kept", async () => {
    const one = worldOf({ ...CHECKED, then: ({ project }) => { committed(project, { "a.ts": "1\n" }); committed(project, { "a.ts": "2\n" }); } });
    await using claude = open(one);
    await answer(claude, TOOL);
    const shorter = commandOf(one).replace(`BIONIC_CHECK_BASE=${baseOf(one)}`, `BIONIC_CHECK_BASE=${git(one.project, "rev-parse", "HEAD~1")}`);
    await heardOf(claude, one, shorter);
    expect(testEntries(one, "main-checkout")).toEqual([]);
  }, LIMIT);

  besideOthers("a check that passed and changed the folder it was read from is recorded as failed", async () => {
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
    besideOthers(`refused, with no folder made and nothing recorded: ${what}`, async () => {
      const one = worldOf(setting);
      await using claude = open(one);
      expect(await answer(claude, TOOL)).toEqual(not(says(one)));
      expect([existsSync(copyOf(one)), results(one)]).toEqual([false, []]);
    }, LIMIT);
  }

  besideOthers("a project without a release check owes none", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(await answer(claude, TOOL)).toEqual(done(message("release-has-no-check", {})));
  }, LIMIT);
  besideOthers("where git is kept back that is said, and nothing is recorded", async () => {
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

  besideOthers("the known limits are committed alone into the version's entry on the working branch, and the record names the commit", async () => {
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

  besideOthers("the reviews are written after the approval, and the approval holds over them", async () => {
    const one = releaseWorld({ then: (it) => { keepReading(it, "evidence"); } });
    await using claude = open(one);
    expect(await answer(claude, TOOL, { task: "T8", part: "reviews" })).toEqual(not(ruled("reviews-part-follows-the-approval", { task: "T8" })));
    keepApproval(one);
    expect(await answer(claude, TOOL, { task: "T8", part: "reviews" })).toEqual(written(one, "reviews", 1));
    expect(entryOf(one.project)).toContain(reviewed(one, 10));
    expect(partsOf(one)).toEqual([["reviews", "T8", headOf(one.project), "work"]]);
  }, LIMIT);

  besideOthers("what a task of its own writes goes on that task's branch, and what is asked from another branch's folder on that one", async () => {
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

  besideOthers("a branch that no folder has is moved all the same, and a limit that is fixed leaves the entry", async () => {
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
    besideOthers(`refused, with nothing committed and nothing recorded: ${what}`, async () => {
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

  besideOthers("the principal is asked, and on their yes the approval is kept over the change of the entry, once", async () => {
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
  besideOthers("on their no nothing is recorded", async () => {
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
    besideOthers(`refused, with nothing recorded: ${what}`, async () => {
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
  const bareOf = ({ project }: World): string => git(project, "remote", "get-url", "--push", "origin");
  /** What the host holds beside the branch it began with. */
  const pushedTo = (one: World): string => git(bareOf(one), "for-each-ref", "--format=%(refname:short) %(objectname)").split("\n").filter((ref) => !ref.startsWith("main ")).join("\n");
  const requests = (one: World): readonly Entry[] => entriesOf(one, "pull-request-recorded");
  const named = ({ words }: Asked, option: string): string | undefined => words[words.indexOf(option) + 1];
  const carried = (one: World, address = PULL) => ({ address, branch: "work", commit: headOf(one.project), into: "trunk" });
  const reviewsIn = (one: World): string => message("release-part-in-entry", { part: "reviews", version: VERSION, branch: "work", commit: headOf(one.project), items: 3 });

  besideOthers("the approved version is pushed with its reviews in the entry, one pull request is opened with the page and the facts, and the record names it", async () => {
    const one = readyWorld({ then: page });
    const approved = headOf(one.project);
    const gh = ghStandIn(NONE_OPEN);
    await using claude = withGh(one, gh);
    const made = await call(claude, TOOL, { version: VERSION });
    expect(made.before.decision).toBe("none");
    expect(answerOf(made)).toEqual(done(reviewsIn(one), message("release-pushed", { version: VERSION, how: "opened", ...carried(one) })));
    expect([git(one.project, "rev-parse", "HEAD~1"), pushedTo(one)]).toEqual([approved, `work ${headOf(one.project)}`]);
    expect(requests(one)).toEqual([{ kind: "pull-request-recorded", ...carried(one), byHand: false }]);
    const create = gh.asked().at(-1);
    if (create === undefined) throw new Error("gh was not asked");
    expect([named(create, "--title"), named(create, "--head"), named(create, "--base"), create.words.includes("--draft")]).toEqual(["A pond to swim in", "work", "trunk", false]);
    for (const part of ["## Summary\n\nIt holds water.", "## Testing\n\n- ", "## Review\n\n- evidence: passed", "## Known limits\n\n- "]) expect(named(create, "--body")).toContain(part);
  }, LIMIT);

  besideOthers("gh stands in a folder outside every repository and is told the repository and the branch, and nothing outside the closed list is started", async () => {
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

  besideOthers("the same call again, in a core started anew, pushes and opens nothing more", async () => {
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

  const TESTED = `regression-command: ${TESTS}\n`;
  besideOthers("where the project wants a draft it is opened as one, and how it is made ready is said", async () => {
    const one = readyWorld({ configuration: `${TESTED}pr-draft: true\n`, then: page });
    const gh = ghStandIn(NONE_OPEN);
    await using claude = withGh(one, gh);
    expect(await answer(claude, TOOL, { version: VERSION })).toEqual(done(reviewsIn(one), message("release-pushed", { version: VERSION, how: "opened-as-a-draft", ...carried(one) })));
    expect(gh.asked().at(-1)?.words).toContain("--draft");
  }, LIMIT);

  besideOthers("a pull request that is open for the branch already carries the version, and no page is asked for", async () => {
    const one = readyWorld();
    const gh = ghStandIn([{ to: ["pr", "list"], out: JSON.stringify([{ url: PULL }]) }]);
    await using claude = withGh(one, gh);
    expect(await answer(claude, TOOL, { version: VERSION })).toEqual(done(reviewsIn(one), message("release-pushed", { version: VERSION, how: "carried", ...carried(one) })));
    expect([gh.asked().length, pushedTo(one), requests(one)]).toEqual([1, `work ${headOf(one.project)}`, [{ kind: "pull-request-recorded", ...carried(one), byHand: false }]]);
  }, LIMIT);

  /** The record of a pull request that carried an earlier commit of the branch. */
  const carriedBefore = (one: World): void => { keepInRun(one, at(4), [{ kind: "pull-request-recorded", ...carried(one, `${HOSTED}/pull/3`), commit: idOf("commit", baseOf(one)), byHand: false }]); };
  const stateOf = (one: World, state: "OPEN" | "MERGED"): GhAnswer => ({ to: ["pr", "view", "3"], out: JSON.stringify({ state, isDraft: false, headRefOid: baseOf(one), mergeCommit: state === "MERGED" ? { oid: baseOf(one) } : null }) });
  besideOthers("the recorded pull request takes the new commits while it is open, and once it is merged another is opened", async () => {
    for (const state of ["OPEN", "MERGED"] as const) {
      const one = readyWorld({ then: (it) => { page(it); carriedBefore(it); } });
      const gh = ghStandIn([stateOf(one, state), ...NONE_OPEN]);
      await using claude = withGh(one, gh);
      const [how, address] = state === "OPEN" ? ["carried", `${HOSTED}/pull/3`] as const : ["opened", PULL] as const;
      expect(await answer(claude, TOOL, { version: VERSION })).toEqual(done(reviewsIn(one), message("release-pushed", { version: VERSION, how, ...carried(one, address) })));
      expect(gh.asked().map(({ words }) => words[1])).toEqual(state === "OPEN" ? ["view"] : ["view", "list", "create"]);
      expect(requests(one).at(-1)).toEqual({ kind: "pull-request-recorded", ...carried(one, address), byHand: false });
    }
  }, LIMIT);

  besideOthers("one that was opened by hand is recorded, once, and nothing is sent or asked of the host", async () => {
    const one = readyWorld();
    const gh = ghStandIn([]);
    await using claude = withGh(one, gh);
    const says = done(message("release-request-recorded", carried(one)), message("release-entry-lacks-its-reviews", { version: VERSION, branch: "work" }));
    expect(await answer(claude, TOOL, { version: VERSION, pullRequest: PULL })).toEqual(says);
    await claude.endCore();
    expect(await answer(claude, TOOL, { version: VERSION, pullRequest: `${PULL}/` })).toEqual(says);
    expect([gh.asked(), pushedTo(one), requests(one)]).toEqual([[], "", [{ kind: "pull-request-recorded", ...carried(one), byHand: true }]]);
  }, LIMIT);

  besideOthers("the page follows the project's template, and its proof is filled from what the run shows", async () => {
    const one = readyWorld({ configuration: `${TESTED}pr-template: docs/pr.md\n`, then: (it) => { page(it, "# A pond\n\n## Why\n\nIt is hot.\n"); put(join(it.project, "docs/pr.md"), "## Why\n\n## Proof\n\n| What | How |\n| --- | --- |\n"); } });
    const gh = ghStandIn(NONE_OPEN);
    await using claude = withGh(one, gh);
    expect((await answer(claude, TOOL, { version: VERSION }))[1]).toBe(false);
    const create = gh.asked().at(-1);
    expect(create === undefined ? "" : named(create, "--body")).toContain("## Why\n\nIt is hot.\n\n## Proof\n\n| What | How |\n| --- | --- |\n| Testing");
  }, LIMIT);

  besideOthers("a push the host refuses opens nothing and records no pull request, and is told with git's own words", async () => {
    const one = readyWorld({ then: (it) => {
      page(it);
      git(it.project, "push", "-q", bareOf(it), `${git(it.project, "commit-tree", "-m", "of another", "HEAD^{tree}")}:refs/heads/work`);
    } });
    const before = pushedTo(one);
    const gh = ghStandIn(NONE_OPEN);
    await using claude = withGh(one, gh);
    const [text, failed] = await answer(claude, TOOL, { version: VERSION });
    expect([failed, text.startsWith(reviewsIn(one)), text.includes(`work at ${short(headOf(one.project))} was not pushed`), text.includes("git refused: ")]).toEqual([true, true, true, true]);
    expect([pushedTo(one), requests(one), gh.asked().map(({ words }) => words[1])]).toEqual([before, [], ["list"]]);
  }, LIMIT);
  besideOthers("a pull request the host does not open is none in the record, what the host said is told without its secrets, and the same call goes on from there", async () => {
    const said = "no more today for https://someone:hunter2@host.invalid/it";
    const one = readyWorld({ then: page });
    const gh = ghStandIn([{ to: ["pr", "list"], out: "[]" }, { to: ["pr", "create"], err: said, code: 1 }]);
    const failing = withGh(one, gh);
    expect(await answer(failing, TOOL, { version: VERSION })).toEqual(not(reviewsIn(one), message("release-not-opened", { branch: "work", commit: headOf(one.project), why: "refused", said: maskCommand({ raw: said }), account: "" })));
    expect([maskCommand({ raw: said }).includes("no more today"), maskCommand({ raw: said }).includes("hunter2")]).toEqual([true, false]);
    expect([pushedTo(one), requests(one)]).toEqual([`work ${headOf(one.project)}`, []]);
    await failing[Symbol.asyncDispose]();
    await using claude = withGh(one, ghStandIn(NONE_OPEN));
    expect(await answer(claude, TOOL, { version: VERSION })).toEqual(done(ruled("part-needs-no-writing", { part: "reviews", version: VERSION, why: "as-it-is" }), message("release-pushed", { version: VERSION, how: "opened", ...carried(one) })));
  }, LIMIT);

  const AS_ACCOUNT = `${TESTED}host-account: shop-bot\n`;
  const unreadAt = (question: string) => (one: World): string => ruled("release-holds-nothing-unread", { question, after: "", head: headOf(one.project) });
  const approvalOf = (one: World, why: "absent" | "changed-since", approved = ""): string => ruled("version-is-approved-for-release", { head: headOf(one.project), approved, why });
  const pageAt = (one: World): string => join(one.project, ".bionic/docs/record/pr-summary.md");
  const SECTIONS = ["Summary", "What changed", "Upgrade notes"];
  interface Refused { readonly world: () => World; readonly given?: Record<string, string>; readonly says: (one: World) => string; readonly gh?: readonly GhAnswer[] }
  const REFUSED: Readonly<Record<string, Refused>> = {
    "another version than the plan's": { world: () => readyWorld({ then: page }), given: { version: "1.3.0" }, says: () => ruled("version-is-the-plans", { asked: "1.3.0", planned: VERSION, byHand: false, approved: "" }) },
    "a version other than the one that was put to the principal": {
      world: () => readyWorld({ then: (one) => { page(one); keepInRun(one, at(19), [{ kind: "release-proposed", version: "1.1.9", commit: headOf(one.project), against: [] }]); } }),
      says: () => ruled("version-is-the-plans", { asked: VERSION, planned: VERSION, byHand: false, approved: "1.1.9" }),
    },
    "a setting that says neither yes nor no to a draft": { world: () => readyWorld({ configuration: `${TESTED}pr-draft: perhaps\n`, then: page }), says: () => message("release-setting-not-read", { setting: "pr-draft", line: 2 }) },
    "a version no full test run was made of": { world: () => readyWorld({ then: page }, "tests"), says: (one) => ruled("head-passes-its-full-test-run", { head: headOf(one.project), why: "never-run", ran: "", changed: "" }) },
    "a version whose newest full test run failed": {
      world: () => readyWorld({ then: (one) => { page(one); keepFullTestRun(one, "failed", 15); } }), says: (one) => ruled("head-passes-its-full-test-run", { head: headOf(one.project), why: "failed", ran: headOf(one.project), changed: "" }),
    },
    "a version whose timed tests were not run": {
      world: () => readyWorld({ ...TIMED, then: page }), says: (one) => ruled("release-waits-for-the-timed-tests", { commit: headOf(one.project), is: "first", missed: [], release: "", why: "" }),
    },
    "a question nobody read": { world: () => readyWorld({ then: page }, "structure"), says: unreadAt("structure") },
    "a release opened by hand with a question nobody read": { world: () => readyWorld({}, "structure"), given: { version: VERSION, pullRequest: PULL }, says: unreadAt("structure") },
    "a version the principal did not approve": { world: () => readyWorld({ then: page }, "approval"), says: (one) => approvalOf(one, "absent") },
    "an entry that was written over after the approval": {
      world: () => readyWorld({ then: (one) => { page(one); committed(one.project, { "CHANGELOG.md": changes("More.\n\n") }); } }), says: (one) => approvalOf(one, "changed-since", git(one.project, "rev-parse", "HEAD~1")),
    },
    "a project without a remote": {
      world: () => readyWorld({ then: (one) => { page(one); git(one.project, "config", "--remove-section", "remote.origin"); } }), says: () => message("release-has-no-host", { remote: "origin", address: "" }),
    },
    "a remote that is no code host's": {
      world: () => readyWorld({ then: (one) => { page(one); const bare = bareOf(one); git(one.project, "config", "remote.origin.url", bare); } }), says: (one) => message("release-has-no-host", { remote: "origin", address: bareOf(one) }),
    },
    "an account where the remote can be reached as none": { world: () => readyWorld({ configuration: AS_ACCOUNT, then: page }), says: (one) => ruled("push-can-be-made-as-the-account", { account: "shop-bot", address: bareOf(one) }) },
    "a host that does not say which pull requests are open": {
      world: () => readyWorld({ then: page }), gh: [{ to: ["pr", "list"], err: "sign in first", code: 4 }], says: () => message("release-host-not-answered", { asked: "open-request", why: "refused", said: "sign in first", account: "" }),
    },
    "a recorded pull request at an address that is none": {
      world: () => readyWorld({ then: (one) => { page(one); keepInRun(one, at(4), [{ kind: "pull-request-recorded", ...carried(one, `${HOSTED}/issues/3`), commit: idOf("commit", baseOf(one)), byHand: true }]); } }),
      says: () => message("release-host-not-answered", { asked: "state", why: "no-request", said: `${HOSTED}/issues/3`, account: "" }),
    },
    "no page for the pull request": { world: () => readyWorld(), says: (one) => ruled("pull-request-page-is-whole", { file: pageAt(one), fault: "no-page", of: [], sections: SECTIONS }) },
    "a page that nobody can read": { world: () => readyWorld({ then: (one) => { page(one); chmodSync(pageAt(one), 0); } }), says: (one) => message("release-page-not-read", { file: pageAt(one) }) },
    "a page with no title": { world: () => readyWorld({ then: (one) => { page(one, PAGE.replace("# A pond to swim in\n\n", "")); } }), says: (one) => ruled("pull-request-has-a-title", { file: pageAt(one), length: 0, atMost: 72 }) },
    "a count that the run does not show": { world: () => readyWorld({ then: (one) => { page(one, PAGE.replace("It holds", "4 of 9 hold")); } }), says: (one) => ruled("pull-request-counts-what-the-run-shows", { file: pageAt(one), counts: ["4 of 9"] }) },
    "a template that is not there": { world: () => readyWorld({ configuration: `${TESTED}pr-template: docs/pr.md\n`, then: page }), says: () => ruled("template-has-its-sections", { template: "docs/pr.md", isRead: false }) },
    "a list of changes somebody is writing in": {
      world: () => readyWorld({ then: (one) => { page(one); put(join(one.project, "CHANGELOG.md"), "mine\n"); } }), says: ({ project }) => ruled("branch-can-take-a-part", { branch: "work", folders: [project], why: "uncommitted" }),
    },
  };
  for (const [what, { world, given = { version: VERSION }, says, gh = NONE_OPEN }] of Object.entries(REFUSED)) {
    besideOthers(`refused, with nothing committed, pushed, opened or recorded: ${what}`, async () => {
      const one = world();
      const [before, of] = [headOf(one.project), requests(one)];
      const host = ghStandIn(gh);
      await using claude = withGh(one, host);
      expect(await answer(claude, TOOL, given)).toEqual(not(says(one)));
      expect([headOf(one.project), requests(one), host.asked().filter(({ words }) => words[1] === "create"), what === "a project without a remote" ? "" : pushedTo(one)]).toEqual([before, of, [], ""]);
    }, LIMIT);
  }
  besideOthers("a plan with a fault publishes nothing, and each fault is told", async () => {
    const one = readyWorld({ tasks: [...RELEASE_TASKS, "| T8 | 8 | integrate | Once more | T7 | 30 | - | record/T9.md | - |"], then: page });
    const gh = ghStandIn(NONE_OPEN);
    await using claude = withGh(one, gh);
    const [text, failed] = await answer(claude, TOOL, { version: VERSION });
    expect([failed, text.split("\n\n")[0], text.split("\n\n").length, gh.asked()]).toEqual([true, ruled("commit-is-judged-by-a-sound-plan", { step: 8, faults: 1 }), 2, []]);
  }, LIMIT);
  besideOthers("without gh on the machine nothing is pushed", async () => {
    const one = readyWorld({ then: page });
    await using claude = open(one);
    expect(await answer(claude, TOOL, { version: VERSION })).toEqual(not(message("release-host-not-answered", { asked: "open-request", why: "no-program", said: "", account: "" })));
    expect([pushedTo(one), requests(one)]).toEqual(["", []]);
  }, LIMIT);
});

// ---- what is said of it

describe("PROPOSE", () => {
  const TOOL = "release_propose";

  /** At which nothing but the principal's word is missing. */
  const NOTHING_DECIDED = ["adrs: none, nothing had to be decided"];
  type Without = Parameters<typeof readyWorld>[1];
  const proposable = ({ head = NOTHING_DECIDED, ...setting }: Ready = {}, without: Without = "approval"): World => readyWorld({ ...setting, head }, without);
  const stands = (one: World) => ({ version: VERSION, commit: headOf(one.project), branch: "work", into: "trunk" });
  const pageSaid = (one: World, is: "asked" | "approved" | "not-asked", isShownAlone = false): string => message("release-page", { ...stands(one), is, isShownAlone });
  const section = (heading: string, ...lines: readonly string[]): string => message("release-section", { heading, lines });
  const SHOWN = ["evidence", "adversarial", "structure"].map((question) => `${question}: passed, ${question}.md`);
  const facts = (one: World, { limits = ["None is left."], run = "passed" }: { readonly limits?: readonly string[]; readonly run?: string } = {}): readonly string[] => [
    section("Testing", `The full test run at ${short(headOf(one.project))}: it ${run}.`, "Tasks: 0 of 5 landed.", "Added by the orchestrator itself: not known, for a plan that was approved is not there any more.", "Full test runs in all: 1.", "Decided by the orchestrator itself: nothing."),
    section("Review", ...SHOWN), section("Known limits", ...limits), section("Decision records", "None was written."),
  ];
  const asks = (one: World, isAgain = false): readonly string[] => {
    const sentence = `Do you approve the release of ${VERSION}: work at ${short(headOf(one.project))}, to be merged into trunk?${isAgain ? " You approved it at an earlier commit, and what was committed since ended that." : ""}`;
    return [message("question-to-show", {}), sentence, "Reply **approve release**, or say what to change."];
  };
  const timed = (): World => proposable(TIMED);
  const proposed = (one: World): readonly Entry[] => entriesOf(one, "release-proposed");
  const questions = (one: World): readonly Entry[] => entriesOf(one, "open-question-asked", "reply-awaited", "open-question-closed").filter((entry) => entry.kind !== "reply-awaited" || entry.replies.includes("approve release"));
  const ofTheRelease = { kind: "release-proposed", version: VERSION, against: [] } as const;
  /** What a call refuses of a release that is too early, with what it says of each thing beside. */
  async function expectEarly(one: World, why: string, ...more: readonly string[]): Promise<void> {
    const before = runEntriesOf(one).length;
    await using claude = open(one);
    expect(await answer(claude, TOOL)).toEqual(not(why, ...more));
    await claude.endCore();
    expect(await answer(claude, TOOL)).toEqual(not(why, ...more));
    expect(runEntriesOf(one)).toHaveLength(before);
    const [text, failed] = await answer(claude, TOOL, { dryRun: true });
    expect([text.startsWith(pageSaid(one, "not-asked", true)), text.includes(why), failed]).toEqual([true, true, false]);
  }
  const early = (why: "reviewer-at-work" | "review-not-recorded" | "question-not-read" | "work-can-pass-a-review" | "step-asks-for-more", ...of: readonly string[]): string =>
    ruled("release-is-put-once-only-the-principal-holds-it", { why, of });

  besideOthers("it is put with what the run shows and one question, and the record has the version, the question and the reply it waits for", async () => {
    const one = proposable();
    await using claude = open(one);
    const made = await call(claude, TOOL);
    expect(made.before.decision).toBe("none");
    expect(answerOf(made)).toEqual(done(pageSaid(one, "asked"), ...facts(one), ...asks(one)));
    expect(proposed(one)).toEqual([{ ...ofTheRelease, commit: headOf(one.project) }]);
    const [, sentence, replyLine] = asks(one);
    expect(questions(one)).toMatchObject([
      { kind: "open-question-asked", question: idOf("open-question", "approval-release"), words: `The principal's approval of the release of ${VERSION}`, about: { is: "approval", approval: "release", changes: null } },
      { kind: "reply-awaited", replies: ["approve release"], digest: digestOfValue({ commit: headOf(one.project) }), sentence, replyLine },
    ]);
    await claude.endCore();
    expect(await answer(claude, TOOL)).toEqual(answerOf(made));
    expect([proposed(one).length, questions(one).length]).toEqual([1, 4]);
  }, LIMIT);

  besideOthers("only its page is shown where no more is asked for, and nothing is recorded", async () => {
    const one = proposable();
    const before = runEntriesOf(one).length;
    await using claude = open(one);
    expect(await answer(claude, TOOL, { dryRun: true })).toEqual(done(pageSaid(one, "asked", true), ...facts(one)));
    expect(runEntriesOf(one)).toHaveLength(before);
  }, LIMIT);

  besideOthers("one that is approved as it stands is shown and not asked again, also with its reviews written after it, and once code came after it is asked again", async () => {
    const one = proposable();
    keepApproval(one);
    await using claude = open(one);
    expect(await answer(claude, TOOL)).toEqual(done(pageSaid(one, "approved"), ...facts(one)));
    const approved = headOf(one.project);
    expect((await answer(claude, "release_write-part", { task: "T8", part: "reviews" }))[1]).toBe(false);
    expect((await answer(claude, TOOL))[0].startsWith(pageSaid(one, "approved"))).toBe(true);
    expect([git(one.project, "rev-parse", "HEAD~1"), proposed(one), questions(one)]).toEqual([approved, [], []]);
    committed(one.project, { "a.ts": "2\n" });
    keepFullTestRun(one, "passed", 30);
    QUESTIONS.forEach((question, i) => { keepReading(one, question, { seconds: 40 + i }); });
    const [text] = await answer(claude, TOOL);
    expect(text.split("\n\n").slice(-3)).toEqual([...asks(one, true)]);
  }, LIMIT);

  besideOthers("what a step before the close still asks for is told, and nothing is asked of the principal", async () => {
    await expectEarly(proposable({ head: [] }), early("step-asks-for-more", "release-names-its-decision-records"), ruled("release-names-its-decision-records", { step: 7, why: "not-said", records: [] }));
  }, LIMIT);
  besideOthers("a reviewer that is still at work is waited for, whichever session started it", async () => {
    for (const of of [SESSION, "6a7d1e0f-1111-4222-8333-444455556666"]) {
      const one = proposable();
      keepAgent(one, of, { name: "reader", type: "bionic:critic", run: RUN, task: "T6" });
      await expectEarly(one, early("reviewer-at-work", "reader"));
    }
    const one = proposable();
    keepAgent(one, SESSION, { name: "digger", type: "bionic:implementor", run: RUN, task: "T1" });
    await using claude = open(one);
    expect((await answer(claude, TOOL))[1]).toBe(false);
  }, LIMIT);
  besideOthers("where another session's record cannot be read whole, it is told that a reviewer of its may be missing, put or not", async () => {
    const other = "6a7d1e0f-1111-4222-8333-444455556666";
    const notRead = message("agents-not-read", { sessions: [other] });
    for (const [one, isPut] of [[proposable(), true], [proposable({}, "evidence"), false]] as const) {
      keepAgent(one, other, { name: "digger", type: "bionic:implementor", run: RUN, task: "T1" });
      keepLines(one, ["{}"], other);
      await using claude = open(one);
      const [text, failed] = await answer(claude, TOOL);
      expect([text.includes(notRead), failed]).toEqual([true, !isPut]);
    }
  }, LIMIT);
  besideOthers("a question that nobody read up to this version is read first", async () => {
    await expectEarly(proposable({ then: (it) => { keepApproval(it); } }, "evidence"), early("question-not-read", "evidence"));
  }, LIMIT);
  besideOthers("a failed review that work can still pass is mended first", async () => {
    await expectEarly(proposable({ then: (it) => { keepReading(it, "structure", { result: "fail", causes: [{ title: "The bank gives way", becomes: "fix" }], seconds: 20 }); } }), early("work-can-pass-a-review", "structure"));
  }, LIMIT);
  besideOthers("a review of what landed after the release's documents is recorded first", async () => {
    await expectEarly(proposable({
      tasks: [...RELEASE_TASKS, "| T9 | 8 | review | Read what came since | T8 | 30 | - | record/T9.md | - |"],
      then: (it) => { keepInRun(it, at(3), [{ kind: "task-started", task: idOf("task", "T7"), worktree: null }, { kind: "landed", task: idOf("task", "T7"), commit: headOf(it.project), how: "queue" }]); },
    }), early("review-not-recorded", "T9"));
  }, LIMIT);

  besideOthers("a question that still stands open is taken back once the release is too early again", async () => {
    const one = proposable();
    await using claude = open(one);
    await answer(claude, TOOL);
    keepAgent(one, SESSION, { name: "reader", type: "bionic:auditor", run: RUN, task: "T6" });
    expect(await answer(claude, TOOL)).toEqual(not(early("reviewer-at-work", "reader"), message("release-question-taken-back", {})));
    expect(questions(one).at(-1)).toEqual({ kind: "open-question-closed", question: idOf("open-question", "approval-release"), how: "cause-gone", reason: null, direction: null });
    expect(await answer(claude, TOOL)).toEqual(not(early("reviewer-at-work", "reader")));
  }, LIMIT);

  besideOthers("the approval of a version whose full test run failed is not asked for, and why is told with its page", async () => {
    const one = proposable({ then: (it) => { keepFullTestRun(it, "failed", 15); } });
    await using claude = open(one);
    const [text, failed] = await answer(claude, TOOL);
    expect([text.startsWith(pageSaid(one, "not-asked")), text.includes(ruled("head-passes-its-full-test-run", { head: headOf(one.project), why: "failed", ran: headOf(one.project), changed: "" })), failed]).toEqual([true, true, false]);
    expect([proposed(one), questions(one)]).toEqual([[], []]);
  }, LIMIT);
  besideOthers("a version that owes its timed tests is asked for once they passed, or once the principal released over their failure", async () => {
    const waits = (one: World, is: "first" | "failed"): string => ruled("release-waits-for-the-timed-tests", { commit: headOf(one.project), is, missed: [], release: "", why: is === "failed" ? "not-a-limit" : "" });
    const read = (one: World, seconds: number, value: string): void => { keepInRun(one, at(seconds), [{ kind: "evidence-recorded", step: 6, name: "timed-test-run", value, failed: [], commit: headOf(one.project), file: null }]); };
    const releasedOver = (one: World, seconds: number): void => { keepInRun(one, at(seconds), [{ kind: "waiver-given", of: "timed-test-run", commit: headOf(one.project), reason: "the machine was slow", direction: PROMPT }]); };
    const expectHeld = async (one: World, is: "first" | "failed"): Promise<void> => {
      await using claude = open(one);
      const [text] = await answer(claude, TOOL);
      expect([text.startsWith(pageSaid(one, "not-asked")), text.includes(waits(one, is)), proposed(one)]).toEqual([true, true, []]);
    };
    const one = timed();
    await expectHeld(one, "first");
    read(one, 30, "other-failure");
    await expectHeld(one, "failed");
    releasedOver(one, 31);
    read(one, 32, "other-failure");
    await expectHeld(one, "failed");
    releasedOver(one, 33);
    const passed = timed();
    read(passed, 30, "passed");
    for (const free of [one, passed]) {
      await using claude = open(free);
      expect((await answer(claude, TOOL))[0].startsWith(pageSaid(free, "asked"))).toBe(true);
    }
  }, LIMIT);
  besideOthers("a review that no work can pass is asked about by a decision, and the release waits for that", async () => {
    const gives = { result: "fail", causes: [{ title: "The bank gives way", becomes: "fix" }] } as const;
    const diagnosed: Entry = { kind: "diagnosis-recorded", question: "structure", missed: "a", cause: "b", belongs: "c", adds: 1, kept: null, decided: "d" };
    const spent = proposable({ then: (it) => {
      keepReading(it, "structure", { ...gives, seconds: 20 });
      keepInRun(it, at(21), [diagnosed, diagnosed, diagnosed]);
      committed(it.project, { "a.ts": "2\n" });
      keepFullTestRun(it, "passed", 30);
      QUESTIONS.forEach((question, i) => { keepReading(it, question, { ...(question === "structure" ? gives : {}), seconds: 40 + i }); });
    } });
    const noCause = proposable({ then: (it) => { keepReading(it, "structure", { result: "fail", seconds: 20 }); } });
    for (const [one, cause, sentence] of [[spent, `${pageOf(spent, "structure")}#1`, "The bank gives way."], [noCause, "", ""]] as const) {
      await using claude = open(one);
      const [text, failed] = await answer(claude, TOOL);
      expect([text.startsWith(pageSaid(one, "not-asked")), failed]).toEqual([true, false]);
      expect(text).toContain(message("release-asks-over-a-review", { key: "review:structure", question: "structure", by: "decision", cause, sentence }));
      expect(proposed(one)).toEqual([]);
    }
  }, LIMIT);

  besideOthers("a known limit the orchestrator would rather have fixed is asked about until the principal let it stand", async () => {
    const limited = (it: World, seconds: number): void => { keepReading(it, "structure", { causes: [{ title: "The bank gives way", becomes: "defer" }], seconds }); };
    const one = proposable({ then: (it) => { limited(it, 20); } });
    const cause = `${pageOf(one, "structure")}#1`;
    const key = `finding:${cause}`;
    await using claude = open(one);
    const [text] = await answer(claude, TOOL, { against: [key] });
    expect(text).toContain(message("release-asks-of-a-known-limit", { key, cause, sentence: "The bank gives way." }));
    expect(text).toContain(message("release-recommended-against", { keys: [key] }));
    expect(proposed(one)).toEqual([{ ...ofTheRelease, commit: headOf(one.project), against: [key] }]);

    keepApproval(one, 3600);
    committed(one.project, { "a.ts": "2\n" });
    keepFullTestRun(one, "passed", 3700);
    QUESTIONS.forEach((question, i) => { keepReading(one, question, { seconds: 3710 + i }); });
    limited(one, 3720);
    const [later] = await answer(claude, TOOL, { against: [key] });
    expect([later.includes(asks(one, true)[1] ?? "-"), later.includes("you recommend to fix this before the release")]).toEqual([true, false]);
  }, LIMIT);
  besideOthers("the same version put with another recommendation is kept anew, and with the same one is not", async () => {
    const one = proposable({ then: (it) => { keepReading(it, "structure", { causes: [{ title: "The bank gives way", becomes: "defer" }], seconds: 20 }); } });
    const key = `finding:${pageOf(one, "structure")}#1`;
    await using claude = open(one);
    for (const given of [{}, { against: [key] }, { against: [key] }]) expect((await answer(claude, TOOL, given))[1]).toBe(false);
    expect(proposed(one)).toEqual([[], [key]].map((against) => ({ ...ofTheRelease, commit: headOf(one.project), against })));
  }, LIMIT);
  besideOthers("a recommendation against what neither the release nor the run has is refused, also where only the page is asked for", async () => {
    const one = proposable();
    await using claude = open(one);
    const refused = not(ruled("recommendation-is-of-the-release", { unknown: ["finding:pond"], asked: ["approval:release"] }));
    for (const how of [{}, { dryRun: true }]) expect(await answer(claude, TOOL, { ...how, against: ["finding:pond", "task:T1"] })).toEqual(refused);
    expect(proposed(one)).toEqual([]);
  }, LIMIT);

  const criteria = (...rows: readonly string[]): readonly string[] => [
    ...RELEASE_TASKS, "", "## Test design", "", "| requirement | approach | criterion | test-type | test | fails-when | task |", "| --- | --- | --- | --- | --- | --- | --- |", ...rows,
  ];
  besideOthers("a criterion the principal is to see is asked about beside the release", async () => {
    const one = proposable({
      head: [...NOTHING_DECIDED, "walk: exempt"], tasks: criteria("| REQ-1 | look at it | AC-1.1 | human | - | it is dark | T1 |"),
      then: (it) => {
        put(join(it.project, ".bionic/docs/record/walk.md"), "It was seen.\n");
        keepInRun(it, at(5), [{ kind: "walk-recorded", criteria: ["AC-1.1"], environments: [], commit: headOf(it.project), passed: true, file: join(it.project, ".bionic/docs/record/walk.md") }]);
      },
    });
    await using claude = open(one);
    const [text] = await answer(claude, TOOL);
    expect(text).toContain(message("release-asks-of-a-criterion", { key: "criterion:AC-1.1", criterion: "AC-1.1", why: "to-be-confirmed", cause: "", sentence: "" }));
    expect(text.split("\n\n").slice(-3)).toEqual([...asks(one)]);
  }, LIMIT);
  besideOthers("a plan that breaks a rule holds the release back, and each fault is told", async () => {
    const one = proposable();
    put(planAt(one), readFileSync(planAt(one), "utf8").replace("| build |", "| no-kind |"));
    await using claude = open(one);
    const [text, failed] = await answer(claude, TOOL);
    expect([text.startsWith(early("step-asks-for-more", "commit-is-judged-by-a-sound-plan")), text.includes("no-kind"), failed]).toEqual([true, true, true]);
  }, LIMIT);
  besideOthers("a criterion of no requirement is named and the release is not put", async () => {
    const one = proposable({ tasks: criteria("| - | look at it | AC-one | human | - | it is dark | 9 |") });
    await using claude = open(one);
    expect(await answer(claude, TOOL)).toEqual(not(ruled("criterion-names-its-requirement", { criteria: ["AC-one"] })));
  }, LIMIT);
  besideOthers("another approval a task waits for is asked beside it, and a decision's is not", async () => {
    const one = proposable({ tasks: [...RELEASE_TASKS, "| T9 | 8 | integrate | Merge it | T8, approval:merge, approval:D1 | 30 | - | record/T9.md | - |"],
      run: [{ kind: "decision-put", decision: idOf("decision", "D1"), question: "How deep?", options: ["knee", "neck"], recommended: null }] });
    await using claude = open(one);
    const [text] = await answer(claude, TOOL);
    expect(text).toContain(message("release-asks-an-approval", { key: "approval:merge", of: "merge", again: false }));
    expect(text).not.toContain("approval:D1");
  }, LIMIT);
  besideOthers("a plan that names no branch to merge into has nothing to put", async () => {
    const one = proposable();
    put(planAt(one), readFileSync(planAt(one), "utf8").replace("integration-branch: trunk\n", ""));
    await using claude = open(one);
    expect(await answer(claude, TOOL)).toEqual(not(ruled("release-names-its-branches", { missing: ["integration-branch"], empty: "" })));
  }, LIMIT);
  besideOthers("an agent of the run may put it, and a session that directs no run may not", async () => {
    const runs = twoRuns();
    await using alone = inSession(runs.where, ALONE);
    expect((await before(alone, TOOL, {})).heard.reasons).toEqual([turnedAway(TOOL, "another-session")]);
    await using own = inSession(runs.where, OF_PAYMENTS);
    expect((await before(own, TOOL, {}, runs.agents[0] ?? null)).heard.decision).toBe("none");
  }, LIMIT);
});

describe("KNOWN LIMITS ANEW", () => {
  /** What is said once something was recorded of a cause, each part in its words. */
  async function after(one: World): Promise<readonly string[]> {
    const called: Called = {
      clock, store: await storeOf(one), over: new AbortController().signal, call: idOf("tool-call", "toolu_resolve"), caller: { session: idOf("session", SESSION), agent: null, run: idOf("run", RUN) },
      folder: one.project, asked: null, direction: null, opened: [],
    };
    return (await knownLimitsAnew(called)).map(wordingOfSaid);
  }
  const limited = (one: World): void => { keepReading(one, "structure", { causes: [{ title: "The bank gives way", becomes: "defer" }], seconds: 13 }); };

  besideOthers("the entry lists them as they now are, and a release that was approved before is to be approved anew, once", async () => {
    const one = readyWorld({ then: limited });
    const said = await after(one);
    expect(said).toEqual([message("release-part-in-entry", { part: "known-limits", version: VERSION, branch: "work", commit: headOf(one.project), items: 1 }), message("release-to-be-approved-anew", {})]);
    expect(git(one.project, "show", "HEAD:CHANGELOG.md")).toContain("- The bank gives way.");
    await using claude = open(one);
    expect((await answer(claude, "release_publish", { version: VERSION }))[1]).toBe(true);
    expect(await after(one)).toEqual([]);
  }, LIMIT);
  besideOthers("a release nobody approved yet loses no approval", async () => {
    const one = readyWorld({ then: limited }, "approval");
    expect(await after(one)).toEqual([message("release-part-in-entry", { part: "known-limits", version: VERSION, branch: "work", commit: headOf(one.project), items: 1 })]);
  }, LIMIT);
  besideOthers("nothing is done before the entry is written, once the release was made, or where the list is as it was", async () => {
    const before = readyWorld({ then: (it) => { committed(it.project, { "CHANGELOG.md": "# Changes\n" }); limited(it); } });
    const made = readyWorld({ then: limited, run: [{ kind: "task-started", task: idOf("task", "T8"), worktree: null }, { kind: "task-dropped", task: idOf("task", "T8"), reason: "made", direction: null }] });
    for (const one of [before, made, readyWorld()]) {
      const [head, count] = [headOf(one.project), runEntriesOf(one).length];
      expect(await after(one)).toEqual([]);
      expect([headOf(one.project), runEntriesOf(one).length]).toEqual([head, count]);
    }
  }, LIMIT);
  besideOthers("where they cannot be written, what was recorded stands and why is told", async () => {
    const one = readyWorld({ then: (it) => { limited(it); put(pageOf(it, "structure"), "another page\n"); } });
    expect(await after(one)).toEqual([message("release-known-limits-are-old", {}), message("release-reviews-unread", { questions: ["structure"] })]);
  }, LIMIT);
});

describe("SHOW", () => {
  const TOOL = "release_show";
  const section = (heading: string, ...lines: readonly string[]): string => message("release-section", { heading, lines });
  const NOT_KNOWN = "Added by the orchestrator itself: not known, for a plan that was approved is not there any more.";

  besideOthers("the facts of the pull request are told section by section, from the record and the reviews, and nothing is recorded", async () => {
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

  besideOthers("a task the approved plan had not is the orchestrator's own, and the records the plan names are told", async () => {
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

  besideOthers("the release check is told with its exact command and how it stands, and nothing is made or recorded", async () => {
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
  besideOthers("a project without a release check has none to show", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(await answer(claude, TOOL, { part: "release-check" })).toEqual(done(message("release-has-no-check", {})));
  }, LIMIT);
  besideOthers("another session of the project may read it, and with no run there is none to tell of", async () => {
    const one = worldOf({ noRun: true });
    await using claude = open(one);
    const [text, failed] = await answer(claude, TOOL, { part: "pull-request-facts" });
    expect([text, failed]).toEqual([message("run-not-named", { open: [] }), true]);
  }, LIMIT);
});

besideOthers("where nobody can read the project's configuration none of them goes on, since what it asks is not known, and nothing is changed", async () => {
  const one = readyWorld({ configuration: CHECK });
  const before = [headOf(one.project), runEntriesOf(one)];
  chmodSync(join(one.project, ".bionic/config.yaml"), 0);
  await using claude = open(one);
  const calls: readonly (readonly [Parameters<typeof answer>[1], Record<string, unknown>])[] = [
    ["release_propose", {}], ["release_publish", { version: VERSION }], ["release_correct", {}], ["release_check", {}], ["release_write-part", { task: "T7", part: "reviews" }], ["release_show", { part: "release-check" }], ["release_show", { part: "pull-request-facts" }],
  ];
  for (const [tool, given] of calls) expect([tool, await answer(claude, tool, given)]).toEqual([tool, not(message("release-configuration-not-read", { file: join(one.project, ".bionic/config.yaml") }))]);
  expect([headOf(one.project), runEntriesOf(one)]).toEqual(before);
}, LIMIT);
besideOthers("only the orchestrator of the run may call them", async () => { await expectOnlyTheOrchestrator(twoRuns(), "release_check", {}); await expectOnlyTheOrchestrator(twoRuns(), "release_correct", {}); await expectOnlyTheOrchestrator(twoRuns(), "release_publish", { version: VERSION }); }, LIMIT);
