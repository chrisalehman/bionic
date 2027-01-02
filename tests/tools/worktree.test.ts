// The tools on worktrees from end to end: what each does where it may, with what git and the store hold of it after, each rule on a call it
// refuses, and who may not call. Each call is put to the plugin as it ships, through the stub.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { read } from "../../payload/ts/formats/format.ts";
import { type WorktreeOwner, worktreeOwner } from "../../payload/ts/formats/records/worktree-owner.ts";
import type { ToolName } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import { instead, planted, session, SHIPPED, type World } from "../start/planted.ts";
import type { ClaudeCode, Result } from "../stub/claude-code.ts";
import { headOf, open, type Setting, worldOf } from "../support/guarded-command.ts";
import { git } from "../support/host.ts";
import { keptAt, SESSION } from "../support/recorded-session.ts";
import { keepBrief, keepOwner, planAt, put, RUN } from "../support/run-on-disk.ts";
import { callLessTheOffer, letThrough, type RuleSaid, ruleSays, says } from "../support/tool-answers.ts";
import { turnedAway } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

const LIMIT = 60_000;
// What stands for a part of a text.
const containing: (text: string) => unknown = expect.stringContaining;
const any: (kind: StringConstructor | ObjectConstructor) => unknown = expect.any;
const [ANY_TIME, ANY_CORE] = [any(String), any(Object)];
type Given = Readonly<Record<string, string>>;
const called = async (claude: ClaudeCode, tool: ToolName, given: Given): Promise<Result> => (await callLessTheOffer(claude, tool, given)).result;

/** Every entry on whose a worktree is, the first one first. */
function ownersOf(one: World, worktree: string): readonly WorktreeOwner[] {
  const path = keptAt(one, worktreeOwner.place, { worktree });
  return existsSync(path) ? valueOf(read(worktreeOwner, { ok: true, value: new Uint8Array(readFileSync(path)) })).entries : [];
}
const branchesOf = ({ project }: World): readonly string[] => git(project, "branch", "--format=%(refname:short)").split("\n");
const worktreesOf = ({ project }: World): readonly string[] => git(project, "worktree", "list", "--porcelain").split("\n").flatMap((line) => (line.startsWith("worktree ") ? [line.slice("worktree ".length)] : [])).slice(1);

const inWords = (said: readonly RuleSaid[]): string => said.map(ruleSays).join("\n\n");

// ---- create

const BRANCH = "wt/T1-pond";
const MADE: Given = { base: "work", branch: BRANCH, agent: "digger-T1" };
const PLACE = ".worktrees/T1-pond";
const withBrief = (one: World): void => keepBrief(one, "digger-T1", "Row: T1");

describe("CREATE", () => {
  test("a worktree for the agent of a task stands on a new branch, is recorded as that agent's, and the main checkout reads clean", async () => {
    const one = worldOf({});
    const { project } = one;
    withBrief(one);
    // Nothing of the project's own hides the folder from git.
    writeFileSync(join(project, ".gitignore"), ".bionic/\n");
    git(project, "commit", "-q", "-am", "the folder is no secret");
    const [base, path] = [headOf(project), join(project, PLACE)];
    await using claude = open(one);
    const { id, result } = await claude.call(`${OWN_TOOL}worktree_create`, MADE);
    expect(result).toEqual({ failed: false, text: says({ message: "worktree-created", facts: { path, branch: BRANCH, base, agent: "digger-T1", task: "T1" } }) });
    expect(result.text).toContain(`the worktree ${path} stands, on the new branch ${BRANCH} from ${base}. It is digger-T1's, for the task T1`);
    expect([git(path, "rev-parse", "HEAD"), git(path, "symbolic-ref", "--short", "HEAD")]).toEqual([base, BRANCH]);
    expect<readonly unknown[]>(ownersOf(one, "T1-pond")).toEqual([{
      at: ANY_TIME, core: ANY_CORE, session: idOf("session", SESSION), call: idOf("tool-call", id), override: null,
      run: idOf("run", RUN), task: idOf("task", "T1"), agentName: "digger-T1", path, branch: BRANCH, base,
    }]);
    expect(git(project, "status", "--porcelain")).toBe("");
    expect(git(path, "status", "--porcelain")).toBe("");
    expect(existsSync(join(path, ".bionic"))).toBe(false);
  }, LIMIT);

  test("one for no agent, and one for an agent whose name is of no task, need no brief, and a commit, a tag and a branch are each a beginning", async () => {
    const one = worldOf({});
    const { project } = one;
    git(project, "tag", "v1");
    const base = headOf(project);
    await using claude = open(one);
    expect(await called(claude, "worktree_create", { base, branch: "try" })).toEqual({ failed: false, text: says({ message: "worktree-created", facts: { path: join(project, ".worktrees/try"), branch: "try", base, agent: "", task: "" } }) });
    expect((await called(claude, "worktree_create", { base: "v1", branch: "wt/a.b", agent: "trier" })).failed).toBe(false);
    expect(ownersOf(one, "try")).toMatchObject([{ agentName: null, task: null, branch: "try" }]);
    // A sign no id has is a dash in the folder's name, and stays in the branch's.
    expect(ownersOf(one, "a-b")).toMatchObject([{ agentName: "trier", task: null, branch: "wt/a.b", path: join(project, ".worktrees/a-b") }]);
    expect(worktreesOf(one).toSorted()).toEqual([join(project, ".worktrees/a-b"), join(project, ".worktrees/try")]);
  }, LIMIT);

  test("in a folder the call names it stands in that folder's own for worktrees, whether the call names this one or the one above", async () => {
    const one = worldOf({});
    const { project } = one;
    const elsewhere = realpathSync(mkdtempSync(join(tmpdir(), "elsewhere-")));
    mkdirSync(join(project, "parts"));
    writeFileSync(join(project, ".gitignore"), ".bionic/\n");
    git(project, "commit", "-q", "-am", "the folders are no secret");
    await using claude = open(one);
    for (const [parent, branch, path] of [
      [elsewhere, "a", join(elsewhere, ".worktrees/a")], [join(elsewhere, ".worktrees"), "b", join(elsewhere, ".worktrees/b")], ["parts", "c", join(project, "parts/.worktrees/c")], [".worktrees", "d", join(project, ".worktrees/d")],
    ] as const) {
      expect((await called(claude, "worktree_create", { base: "work", branch, parent })).text).toContain(`the worktree ${path} stands`);
      expect(ownersOf(one, branch)).toMatchObject([{ path }]);
    }
    expect(git(project, "status", "--porcelain")).toBe("");
  }, LIMIT);

  test("it goes by the store and by git alone: a core that was ended and started again makes the next one, and says the same of one that is refused", async () => {
    const one = worldOf({});
    withBrief(one);
    await using claude = open(one);
    expect((await called(claude, "worktree_create", MADE)).failed).toBe(false);
    const again = await called(claude, "worktree_create", MADE);
    await claude.endCore();
    expect(await called(claude, "worktree_create", MADE)).toEqual(again);
    expect(again.failed).toBe(true);
    expect((await called(claude, "worktree_create", { ...MADE, branch: "wt/T1-more" })).failed).toBe(false);
  }, LIMIT);

  interface Case extends Setting {
    readonly given?: Given;
    readonly refused: (one: World) => readonly RuleSaid[];
  }
  const row = (kind: string): string => `| T1 | 4 | ${kind} | Dig the pond | - | 30 | - | - | - |`;
  const REFUSED: Readonly<Record<string, Case>> = {
    "a task whose brief is not made": { refused: () => [["no-worktree-before-brief", { task: "T1", name: "digger-T1" }]] },
    "a task that brings the work of others together": { tasks: [row("integrate")], then: withBrief, refused: () => [["no-worktree-for-integration", { task: "T1" }]] },
    "the task of the brief, whatever the agent's name": { given: { ...MADE, agent: "digger" }, tasks: [row("integrate")], then: (one) => keepBrief(one, "digger", "Row: T1"), refused: () => [["no-worktree-for-integration", { task: "T1" }]] },
    "a beginning the project does not have": { then: withBrief, given: { ...MADE, base: "nowhere" }, refused: () => [["no-worktree-from-unknown-commit", { base: "nowhere" }]] },
    "a name git takes for no branch": { then: withBrief, given: { ...MADE, branch: "wt/a..b" }, refused: () => [["no-worktree-on-unfit-branch-name", { branch: "wt/a..b" }]] },
    "a branch that stands": {
      then: (one) => { withBrief(one); git(one.project, "branch", BRANCH); git(one.project, "commit", "-q", "--allow-empty", "-m", "a later one"); git(one.project, "branch", "-f", BRANCH); },
      refused: ({ project }) => [["no-worktree-on-existing-branch", { branch: BRANCH, head: headOf(project), subject: "a later one" }]],
    },
    "a place where a file stands": { then: (one) => { withBrief(one); put(join(one.project, PLACE), ""); }, refused: ({ project }) => [["no-worktree-over-what-stands", { path: join(project, PLACE) }]] },
    "a place where a link to nothing stands": {
      then: (one) => { withBrief(one); mkdirSync(join(one.project, ".worktrees")); symlinkSync("nowhere", join(one.project, PLACE)); }, refused: ({ project }) => [["no-worktree-over-what-stands", { path: join(project, PLACE) }]],
    },
    "the name of a worktree that stands in another folder": {
      then: (one) => { withBrief(one); mkdirSync(join(one.project, "parts/.worktrees/T1-pond"), { recursive: true }); keepOwner(one, "T1-pond", { path: join(one.project, "parts/.worktrees/T1-pond") }); },
      refused: ({ project }) => [["no-worktree-over-what-stands", { path: join(project, "parts/.worktrees/T1-pond") }]],
    },
    "a plan that cannot be read": { then: (one) => { withBrief(one); chmodSync(planAt(one), 0); }, refused: () => [["run-can-be-read", { run: RUN, record: "read", plan: "not-read" }]] },
    "much at once": {
      given: { ...MADE, base: "nowhere" }, then: (one) => { git(one.project, "branch", BRANCH); put(join(one.project, PLACE), ""); },
      refused: ({ project }) => [
        ["no-worktree-before-brief", { task: "T1", name: "digger-T1" }], ["no-worktree-from-unknown-commit", { base: "nowhere" }],
        ["no-worktree-on-existing-branch", { branch: BRANCH, head: headOf(project), subject: "a change" }], ["no-worktree-over-what-stands", { path: join(project, PLACE) }],
      ],
    },
  };
  for (const [what, { given = MADE, refused, ...setting }] of Object.entries(REFUSED)) {
    test(`refused: ${what}`, async () => {
      const one = worldOf(setting);
      const before = [branchesOf(one), worktreesOf(one), ownersOf(one, "T1-pond")];
      await using claude = open(one);
      expect(await called(claude, "worktree_create", given)).toEqual({ failed: true, text: inWords(refused(one)) });
      expect([branchesOf(one), worktreesOf(one), ownersOf(one, "T1-pond")]).toEqual(before);
    }, LIMIT);
  }

  test("with the principal's yes to that call one is made before there is a brief, and the next call is refused as the first was", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(await letThrough(claude, "worktree_create", MADE)).toBe("no-worktree-before-brief");
    expect((await called(claude, "worktree_create", { ...MADE, branch: "wt/T1-well" })).failed).toBe(true);
    expect((await called(claude, "worktree_create", MADE)).failed).toBe(false);
    expect(worktreesOf(one)).toEqual([join(one.project, PLACE)]);
  }, LIMIT);

  test("refused where the disk has less room than the largest worktree takes", async () => {
    const one = worldOf({ worktrees: { small: {}, large: {} } });
    withBrief(one);
    writeFileSync(join(one.project, ".worktrees/small/a"), "x".repeat(4096));
    writeFileSync(join(one.project, ".worktrees/large/a"), "x".repeat(2_000_000));
    // No test fills a disk, so the plugin is told of one that is all but full.
    const onAFullDisk = planted({ "ts/system/load.ts": instead("return Math.floor((bavail * bsize) / 1024);", "return Math.min(900, bavail * bsize);") });
    await using claude = session(onAFullDisk, { session: SESSION }, one);
    const { failed, text } = await called(claude, "worktree_create", MADE);
    const [, needed] = /takes (\d+) KB/.exec(text) ?? [];
    expect({ failed, text }).toEqual({ failed: true, text: inWords([["no-worktree-without-room", { freeKb: 900, neededKb: Number(needed) }]]) });
    expect(Number(needed)).toBeGreaterThan(1900);
    expect(worktreesOf(one)).toHaveLength(2);
    // Without the large one there is room.
    git(one.project, "worktree", "remove", "--force", join(one.project, ".worktrees/large"));
    expect((await called(claude, "worktree_create", MADE)).failed).toBe(false);
  }, LIMIT);

  test("where git makes none it says why, and nothing is recorded", async () => {
    const one = worldOf({});
    withBrief(one);
    git(one.project, "config", "filter.planted.smudge", "true");
    await using claude = open(one);
    const { failed, text } = await called(claude, "worktree_create", MADE);
    expect(failed).toBe(true);
    expect(text).toContain("filter.planted.smudge");
    expect([worktreesOf(one), ownersOf(one, "T1-pond"), branchesOf(one).includes(BRANCH)]).toEqual([[], [], false]);
  }, LIMIT);

  test("a folder that is not there holds none, and that is said", async () => {
    const one = worldOf({});
    await using claude = open(one);
    const parent = join(one.project, "none");
    expect(await called(claude, "worktree_create", { base: "work", branch: "a", parent })).toEqual({ failed: true, text: says({ message: "worktree-has-no-place", facts: { parent, why: "absent", path: parent } }) });
    expect(existsSync(parent)).toBe(false);
  }, LIMIT);

  test("one whose record cannot be kept stands, and how it is taken away is said", async () => {
    const one = worldOf({});
    const record = dirname(keptAt(one, worktreeOwner.place, { worktree: "a" }));
    mkdirSync(dirname(record), { recursive: true, mode: 0o700 });
    writeFileSync(record, "");
    await using claude = open(one);
    const { failed, text } = await called(claude, "worktree_create", { base: "work", branch: "b" });
    expect<readonly unknown[]>([failed, text]).toEqual([false, containing("stands, on the new branch b")]);
    chmodSync(dirname(record), 0o500);
    try {
      const { failed: fails, text: why } = await called(claude, "worktree_create", { base: "work", branch: "c" });
      expect(fails).toBe(true);
      expect(why).toContain(`git made the worktree ${join(one.project, ".worktrees/c")} on the branch c, and whose it is could not be recorded`);
      expect(why).toContain(`\`git worktree remove ${join(one.project, ".worktrees/c")}\` and \`git branch -d c\``);
      expect(worktreesOf(one)).toContain(join(one.project, ".worktrees/c"));
    } finally {
      chmodSync(dirname(record), 0o700);
    }
  }, LIMIT);
});

// ---- assign and remove

const ONE: Setting = { worktrees: { w1: { agent: "digger-T1", task: "T1" } } };
const pathOf = ({ project }: World, name = "w1"): string => join(project, ".worktrees", name);

describe("ASSIGN", () => {
  test("a worktree is the agent's that is named, with all else of its record as it was, by its whole path or from the folder of the call", async () => {
    const one = worldOf(ONE);
    const [first] = ownersOf(one, "w1");
    await using claude = open(one);
    const answer = { failed: false, text: says({ message: "worktree-assigned", facts: { path: pathOf(one), agent: "digger-T1-2", before: "digger-T1" } }) };
    const { id, result } = await claude.call(`${OWN_TOOL}worktree_assign`, { path: pathOf(one), agent: "digger-T1-2" });
    expect(result).toEqual(answer);
    expect(result.text).toContain("is digger-T1-2's now, and digger-T1 may no longer write in it");
    const [, second, ...more] = ownersOf(one, "w1");
    expect<readonly unknown[]>([second, more]).toEqual([{ ...first, at: ANY_TIME, core: ANY_CORE, call: idOf("tool-call", id), agentName: "digger-T1-2" }, []]);
    await claude.endCore();
    expect((await called(claude, "worktree_assign", { path: ".worktrees/w1", agent: "digger-T1-3" })).failed).toBe(false);
    expect(ownersOf(one, "w1").at(-1)).toMatchObject({ agentName: "digger-T1-3", task: "T1" });
  }, LIMIT);

  test("where that cannot be recorded it is said, and the worktree stays the other's", async () => {
    const one = worldOf(ONE);
    const record = keptAt(one, worktreeOwner.place, { worktree: "w1" });
    chmodSync(record, 0o400);
    await using claude = open(one);
    const { failed, text } = await called(claude, "worktree_assign", { path: pathOf(one), agent: "other" });
    expect([failed, text.includes("was not given to other, because that could not be recorded: EACCES")]).toEqual([true, true]);
    expect(ownersOf(one, "w1").at(-1)?.agentName).toBe("digger-T1");
  }, LIMIT);
});

describe("REMOVE", () => {
  test("a worktree goes and its branch stays with its commits, and the same call then names nothing, in a core that was started again too", async () => {
    const one = worldOf(ONE);
    const path = pathOf(one);
    git(path, "commit", "-q", "--allow-empty", "-m", "the work");
    const head = headOf(path);
    await using claude = open(one);
    const removed = await called(claude, "worktree_remove", { path });
    expect(removed).toEqual({ failed: false, text: says({ message: "worktree-removed", facts: { path, branch: "wt/w1" } }) });
    expect([existsSync(path), worktreesOf(one), git(one.project, "rev-parse", "wt/w1")]).toEqual([false, [], head]);
    const nothing = { failed: true, text: inWords([["no-change-to-what-is-no-worktree", { given: path, found: "nothing" }]]) };
    expect(await called(claude, "worktree_remove", { path })).toEqual(nothing);
    await claude.endCore();
    expect(await called(claude, "worktree_remove", { path })).toEqual(nothing);
    // One is made again under its name, on a branch of another.
    expect((await called(claude, "worktree_create", { base: "wt/w1", branch: "more/w1" })).failed).toBe(false);
    expect(ownersOf(one, "w1").map(({ branch, agentName }) => [branch, agentName])).toEqual([["wt/w1", "digger-T1"], ["more/w1", null]]);
  }, LIMIT);

  test("one with work in no commit stays, a file git never saw among it, and each is named", async () => {
    const one = worldOf(ONE);
    const path = pathOf(one);
    writeFileSync(join(path, ".gitignore"), "changed\n");
    writeFileSync(join(path, "new.ts"), "");
    await using claude = open(one);
    expect(await called(claude, "worktree_remove", { path })).toEqual({ failed: true, text: inWords([["no-removal-with-uncommitted-work", { worktree: path, changed: [".gitignore", "new.ts"] }]]) });
    expect([existsSync(join(path, "new.ts")), worktreesOf(one)]).toEqual([true, [path]]);
  }, LIMIT);

  test("where git removes none it says why", async () => {
    const one = worldOf(ONE);
    const path = pathOf(one);
    git(one.project, "worktree", "lock", path);
    await using claude = open(one);
    const { failed, text } = await called(claude, "worktree_remove", { path });
    expect(failed).toBe(true);
    expect(text).toStartWith(`bionic: the worktree ${path} was not removed. Git refused: `);
    expect(text).toContain("locked");
    git(one.project, "config", "filter.planted.smudge", "true");
    expect((await called(claude, "worktree_remove", { path })).text).toContain("name a program that git would run: filter.planted.smudge in ");
    expect(existsSync(path)).toBe(true);
  }, LIMIT);
});

describe("WHOSE", () => {
  const OTHER = "a-hedge";
  const cases: Readonly<Record<string, { readonly then?: (one: World) => void; readonly path: (one: World) => string; readonly refused: (one: World) => RuleSaid }>> = {
    "nothing": { path: (one) => pathOf(one, "none"), refused: (one) => ["no-change-to-what-is-no-worktree", { given: pathOf(one, "none"), found: "nothing" }] },
    "the main checkout": { path: ({ project }) => project, refused: ({ project }) => ["no-change-to-what-is-no-worktree", { given: project, found: "no-worktree" }] },
    "a folder inside a worktree": { then: (one) => mkdirSync(join(pathOf(one), "src")), path: (one) => join(pathOf(one), "src"), refused: (one) => ["no-change-to-what-is-no-worktree", { given: join(pathOf(one), "src"), found: "no-worktree" }] },
    "another repository's folder": {
      then: ({ project }) => git(project, "init", "-q", join(project, ".worktrees/own")), path: (one) => pathOf(one, "own"), refused: (one) => ["no-change-to-what-is-no-worktree", { given: pathOf(one, "own"), found: "no-worktree" }],
    },
    "a worktree of another run": { then: (one) => keepOwner(one, "w1", { run: idOf("run", OTHER) }), path: pathOf, refused: (one) => ["no-change-to-worktree-of-another-run", { worktree: pathOf(one), madeFor: OTHER, run: RUN }] },
    "a worktree that was made by hand": {
      then: ({ project }) => git(project, "worktree", "add", "-q", "--detach", join(project, ".worktrees/hand")), path: (one) => pathOf(one, "hand"), refused: (one) => ["no-change-to-worktree-of-another-run", { worktree: pathOf(one, "hand"), madeFor: "", run: RUN }],
    },
    "one that was made by hand inside the folder a record of its name is of": {
      then: (one) => { const inner = join(pathOf(one), "w1"); git(one.project, "worktree", "add", "-q", "--detach", inner); }, path: (one) => join(pathOf(one), "w1"),
      refused: (one) => ["no-change-to-worktree-of-another-run", { worktree: join(pathOf(one), "w1"), madeFor: "", run: RUN }],
    },
    "one that was made by hand under a name that has a record": {
      then: ({ project }) => git(project, "worktree", "add", "-q", "--detach", join(dirname(project), "w1")), path: ({ project }) => join(dirname(project), "w1"),
      refused: ({ project }) => ["no-change-to-worktree-of-another-run", { worktree: join(dirname(project), "w1"), madeFor: "", run: RUN }],
    },
  };
  for (const [what, { then, path, refused }] of Object.entries(cases)) {
    test(`${what} is given to nobody and not removed`, async () => {
      const one = worldOf({ ...ONE, ...(then === undefined ? {} : { then }) });
      const before = [worktreesOf(one), ownersOf(one, "w1"), existsSync(path(one))];
      await using claude = open(one);
      const text = inWords([refused(one)]);
      expect(await called(claude, "worktree_remove", { path: path(one) })).toEqual({ failed: true, text });
      expect(await called(claude, "worktree_assign", { path: path(one), agent: "digger" })).toEqual({ failed: true, text });
      expect([worktreesOf(one), ownersOf(one, "w1"), existsSync(path(one))]).toEqual(before);
    }, LIMIT);
  }

  test("an agent and the main thread of another session may call none of the three, and nothing is done", async () => {
    const one = worldOf({ ...ONE, by: { type: "bionic:implementor", joined: { worktree: "w1", task: "T1" } } });
    const calls = [["worktree_create", { base: "work", branch: "a" }], ["worktree_assign", { path: pathOf(one), agent: "me" }], ["worktree_remove", { path: pathOf(one) }]] as const;
    await using claude = open(one);
    await using other = session(SHIPPED, { session: "6a7d1e0f-1111-4222-8333-444455556666" }, one);
    for (const [name, given] of calls) {
      const before = { tool_input: given, tool_use_id: `toolu_${name}` };
      expect((await claude.happened("PreToolUse", `${OWN_TOOL}${name}`, { ...before, agent_id: "a1", agent_type: "bionic:implementor" })).reasons).toEqual([turnedAway(name, "agent")]);
      expect((await claude.send(name, given, `toolu_${name}`)).failed).toBe(true);
      const { ran, before: heard } = await other.call(`${OWN_TOOL}${name}`, given);
      expect([ran, heard.reasons]).toEqual([false, [turnedAway(name, "another-session")]]);
    }
    expect([worktreesOf(one), ownersOf(one, "w1").length, branchesOf(one).includes("a")]).toEqual([[pathOf(one)], 1, false]);
  }, LIMIT);
});
