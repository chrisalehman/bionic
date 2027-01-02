// The tools on a release from end to end: what each does where it may, with what git and the run's record hold of it after, each rule on a
// call it refuses, and who may not call. Each call is put to the plugin as it ships, through the stub.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, existsSync, mkdirSync } from "node:fs";
import { dirname, join } from "node:path";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { type Entry, headOf, heardOf, open, type Setting, testEntries, worldOf } from "../support/guarded-command.ts";
import { git } from "../support/host.ts";
import { CORE, keptAt, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, put, runEntriesOf } from "../support/run-on-disk.ts";
import { answer, done, expectOnlyTheOrchestrator, message, not, ruled } from "../support/tool-answers.ts";
import { twoRuns } from "../support/two-runs.ts";

const LIMIT = 60_000;
/** The entries of these kinds, as the record has them. */
const entriesOf = (one: World, ...kinds: readonly Entry["kind"][]): readonly Entry[] => runEntriesOf(one).filter(({ kind }) => kinds.includes(kind));

// ---- a release check

/** What a failure of an earlier command left in the session: a check that passes after it counts. */
const FAILURE = { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_0"), exitLine: "Exit code 1" } as const;
const CHECK = "release-check: sh check.sh\n";
/** A run with a release check and one commit of code since it began. */
const CHECKED: Setting = { configuration: CHECK, entries: [FAILURE], then: ({ project }) => { committed(project, { "a.ts": "1\n" }); } };
const baseOf = (one: World): string => git(one.project, "rev-list", "--max-parents=0", "HEAD");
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

test("only the orchestrator of the run may call them", async () => { await expectOnlyTheOrchestrator(twoRuns(), "release_check", {}); }, LIMIT);
