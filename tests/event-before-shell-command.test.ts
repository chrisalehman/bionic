// The guardrail on a shell command from end to end: each of its rules on a command it refuses or asks about and on one it lets through, in
// which order several are told, what it records, and what it does to the time limit of a test run. Each case is put to the plugin as it
// ships, through the stub.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, readFileSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { maskCommand } from "../payload/ts/core/mask.ts";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import type { FactsByRule, Question, Refusal } from "../payload/ts/domain/declared.ts";
import { overrideUse } from "../payload/ts/formats/claims/override-use.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { idOf } from "./formats/samples.ts";
import type { World } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { type Agent, type Command, type Entry, headOf, heardOf, kept, open, PROMPT, saidOf, type Setting, TESTS, testEntries, type Typed, worldOf } from "./support/guarded-command.ts";
import { git } from "./support/host.ts";
import { keptAt, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { committed, keepInRun, planAt, put, RUN, runEntriesOf, withNoCommit } from "./support/run-on-disk.ts";

const LIMIT = 60_000;

// ---- each rule, on a command it stops and on one it does not

/** What a rule says, by its name and its facts. */
type Said<Spoken extends { readonly rule: string }> = { readonly [Name in Spoken["rule"] & keyof FactsByRule]: readonly [Name, FactsByRule[Name]] }[Spoken["rule"] & keyof FactsByRule];
interface Case extends Setting {
  readonly command: Command;
  readonly typed?: Typed | ((one: World) => Typed);
  /** All of them, in the order they are told. */
  readonly refused?: readonly Said<Refusal>[];
  readonly asked?: readonly Said<Question>[];
}
const asks = (name: string, command: string, more: Partial<FactsByRule["actions-asked"]> = {}): readonly Said<Question>[] =>
  [["actions-asked", { actions: [name], commands: [command], notes: [""], questions: [""], thenReleases: "", isOffUnconfirmed: false, ...more }]];
// In a fact: <project> is the project's folder, and <top> the one that holds it and Claude Code's own.
const STORE = "<project>/.git/bionic-3";
const W1 = "<project>/.worktrees/w1";
const inStore: Said<Refusal> = ["no-command-into-protected-store", { path: `${STORE}/a`, access: "write", store: STORE, isKnown: true }];
const DROPPED: Said<Refusal> = ["no-destructive-database-statement", { does: "drops" }];
const WRITER = "bionic:implementor";
const ownsW1: Agent = { type: WRITER, joined: { worktree: "w1", task: "T1" } };
const ownsW2 = { by: { type: WRITER, joined: { worktree: "w2" } }, worktrees: { w1: { agent: "other" }, w2: { agent: "digger" } } } as const;
const OF_T1 = { w1: { agent: "digger", task: "T1" } } as const;
const AT_WORK: readonly Entry[] = [{ kind: "task-started", task: idOf("task", "T1"), worktree: idOf("worktree", "w1") }];
const DEEPER: Entry = { kind: "instruction-given", instruction: idOf("instruction", "1"), words: "dig deeper", task: null, agent: null, own: null, direction: PROMPT };
const anotherRepository = ({ claudeHome }: World): void => { git(claudeHome, "init", "-q"); };
const LOADED = "agents/one.md";
/** The project is bionic's own source, and a file that every session is given became six letters longer. */
const withLoadedText = ({ project }: World): void => { committed(project, { "payload/.claude-plugin/plugin.json": '{ "name": "bionic" }\n', [LOADED]: "1\n" }); put(join(project, LOADED), "1\n12345\n"); };
const MERGE = `gh pr merge 7 --merge --match-head-commit ${"a".repeat(40)}`;

const forAnAgent = (more: Partial<FactsByRule["heavy-command-goes-to-an-agent"]> = {}): Said<Refusal> => ["heavy-command-goes-to-an-agent", { kinds: ["test-run"], role: "test-runner", shortMs: 120_000, inTheBackground: false, ...more }];
const withRunner = (text: string) => ({ project }: World): void => put(join(project, "tests/run.sh"), text);
const FILES_TAKEN = "case $1 in --only) shift ;; esac\n";
const TAKES_FILES = withRunner(FILES_TAKEN);

const CASES: Readonly<Record<string, Case>> = {
  "a command that only reads": { command: "ls -la" },
  "a command that writes a file of the project": { command: "echo one > a.txt" },

  // the protected store
  "the store is written": { command: "echo x > .git/bionic-3/a", refused: [inStore] },
  "the store is removed, in a session that is not active": { command: "rmdir .git", inactive: true, refused: [["no-command-into-protected-store", { path: "<project>/.git", access: "delete", store: STORE, isKnown: true }]] },
  "the store is read": { command: "cat .git/bionic-3/a" },

  // who it is
  "an agent's start was reported without its id": { command: "echo one > a.txt", entries: [{ kind: "agent-started-without-id" }], refused: [["no-command-with-agents-not-told-apart", { since: at(2) }]] },
  "an agent of a read-only role commits": { command: "git commit -m x", by: { type: "bionic:critic" }, refused: [["no-commit-by-read-only-agent", { role: "bionic:critic" }]] },
  "an agent of a read-only role merges": { command: "git merge trunk", by: { type: "bionic:critic" }, refused: [["no-commit-by-read-only-agent", { role: "bionic:critic" }]] },
  "an agent of a read-only role picks a commit": { command: "git cherry-pick trunk", by: { type: "bionic:critic" }, refused: [["no-commit-by-read-only-agent", { role: "bionic:critic" }]] },
  "an agent of a read-only role commits in another repository": { command: ({ claudeHome }) => `git -C ${claudeHome} commit -m x`, by: { type: "bionic:critic" }, then: anotherRepository },
  "an agent of a read-only role looks": { command: "git log -1", by: { type: "bionic:critic" } },
  "a writer whose start is not recorded commits": { command: "git commit -m x", by: { type: WRITER }, refused: [["no-command-without-recorded-start", { agent: "a1" }]] },
  "a writer whose start is not recorded writes in a worktree": { command: "echo x > .worktrees/w1/a", by: { type: WRITER }, worktrees: OF_T1, refused: [["no-command-without-recorded-start", { agent: "a1" }]] },
  "a writer whose start is not recorded writes in the main checkout": { command: "echo x > a", by: { type: WRITER } },
  "a writer writes in its own worktree": { command: "echo x > .worktrees/w1/a", by: ownsW1, worktrees: OF_T1 },
  "a writer writes in the worktree of another": { command: "echo x > .worktrees/w1/a", ...ownsW2, refused: [["no-command-in-anothers-worktree", { agent: "a1", worktree: W1, of: "other" }]] },
  "a writer writes in its own worktree and then in that of another": { command: "echo x > .worktrees/w2/a; echo x > .worktrees/w1/a", ...ownsW2, refused: [["no-command-in-anothers-worktree", { agent: "a1", worktree: W1, of: "other" }]] },
  "a writer commits in the worktree of another": { command: "cd .worktrees/w1 && git commit --allow-empty -m x", ...ownsW2, refused: [["no-command-in-anothers-worktree", { agent: "a1", worktree: W1, of: "other" }]] },

  // what the principal is asked
  "a merge at the code host": { command: MERGE, asked: asks("merge", "gh pr merge 7 --merge", { notes: ["at:aaaaaaaaaaaa"] }) },
  "a merge that names no commit": { command: "gh pr merge 7 --merge", refused: [["merge-names-its-commit", { request: "7", command: "gh pr merge 7 --merge", commit: "" }]] },
  "a merge by an agent": { command: MERGE, by: ownsW1, worktrees: OF_T1, refused: [["agent-leaves-it-to-the-orchestrator", { asks: ["merge"], orchestrators: [] }]] },
  "a command that hides an action": { command: "$RUN gh pr merge 7", refused: [["command-is-read-whole-to-be-asked", { why: "names", named: "gh" }]] },
  "a command of the project's own that asks": { command: "deploy.sh --live", configuration: "screen-commands: deploy.sh | public | Put it live?\n", asked: asks("deploy.sh", "deploy.sh --live", { questions: ["Put it live?"] }) },
  "a command of the project's own that is stated wrong": { command: "deploy.sh --live", configuration: "screen-commands: deploy.sh\n", refused: [["no-misstated-asked-command", { command: "deploy.sh" }]] },
  "the configuration file is written": { command: "echo x >> .bionic/config.yaml", asked: asks("change-permission-settings", "") },
  "the folder of the configuration file is removed": { command: "rmdir .bionic", asked: asks("change-permission-settings", "") },
  "the configuration file is read": { command: "cat .bionic/config.yaml" },
  "the question is switched off, which nobody confirmed": { command: "echo x >> .bionic/config.yaml", configuration: "permission-screen: off\n", asked: asks("change-permission-settings", "", { isOffUnconfirmed: true }) },
  "a push to the branch the release goes to": { command: "git push origin trunk", asked: asks("push-to-integration-branch", "git push origin trunk") },

  // a push
  "a push of the branch it stands on": { command: "git push origin work" },
  "a push of a branch of the project, in a repository that an option names": { command: ({ claudeHome }) => `git --git-dir=${claudeHome}/.git push origin work`, asked: asks("change-code-host", "git push origin work") },
  "a push to main": { command: "git push origin work:main", refused: [["no-push-to-protected-branch", { branch: "main" }]] },
  "a forced push": { command: "git push --force origin work", refused: [["no-forced-push", { remote: "origin" }]] },
  "a push whose words are known only as it runs": { command: "git push origin $B", refused: [["push-is-written-out", {}]] },
  "a push from the branch main": { command: "git push", branch: "main", refused: [["push-runs-on-its-own-branch", { branch: "main", folder: "<project>" }]] },
  "a push in a folder that is not there": { command: "git -C gone push origin work", refused: [["push-runs-on-its-own-branch", { branch: "", folder: "<project>/gone" }]] },
  "a push to main in a session that is not active": { command: "git push origin work:main", inactive: true },

  // a database
  "a table is dropped": { command: "psql -c 'DROP TABLE ducks'", refused: [DROPPED] },
  "a table is read": { command: "psql -c 'SELECT * FROM ducks'" },

  // a commit
  "a commit under an approved plan": { command: "git commit -m x" },
  "a commit under a plan nobody approved": { command: "git commit -m x", unapproved: true, refused: [["work-begins-on-an-approved-plan", { step: 4 }]] },
  "a commit where no run is begun": { command: "git commit -m x", noRun: true },
  "a commit whose folder nobody can tell": { command: "cd \"$D\" && git commit -m x", refused: [["commit-lands-where-it-can-be-told", { why: "move-not-followed" }]] },
  // The step and the instructions are asked of `git commit` alone. Who the caller is counts for each of them.
  "what else of git's makes a commit, under a plan nobody approved": { command: "git merge trunk; git cherry-pick trunk; git revert --no-edit HEAD; git rebase trunk; git am a.patch", unapproved: true },
  "a commit typed in the project, whose option names another repository": { command: ({ claudeHome }) => `git --git-dir=${claudeHome}/.git commit -m x`, unapproved: true, refused: [["work-begins-on-an-approved-plan", { step: 4 }]] },
  "a commit in another repository, which an option names as well": { command: ({ claudeHome }) => `git -C ${claudeHome} --git-dir=.git commit -m x`, then: anotherRepository, refused: [["commit-lands-where-it-can-be-told", { why: "outside-not-placed" }]] },
  "a commit in the home folder, which the command names by its variable": { command: "git -C $HOME commit -m x", unapproved: true, env: { HOME: "/usr" } },
  "a commit in another repository": { command: ({ claudeHome }) => `git -C ${claudeHome} commit -m x`, unapproved: true, then: anotherRepository },
  "a commit in a repository that stands in the project's folder": { command: "cd vendor && git commit -m x", unapproved: true, then: ({ project }) => { put(join(project, "vendor/a"), "1"); git(join(project, "vendor"), "init", "-q"); } },
  "two commits, of which only the first is refused": { command: "git -C .worktrees/w1 commit -m x; git commit -m x", worktrees: { w1: { agent: "digger", task: "T2" } }, refused: [["task-of-a-commit-is-not-ahead", { task: "T2", itsStep: 5, step: 4 }]] },
  "two commits, of which the first takes the longer text in": {
    command: `git add ${LOADED} && git commit -m x; git commit --allow-empty -m y`, then: withLoadedText, refused: [["loaded-text-grows-by-approval", { bytes: 6, files: [LOADED], task: "", lacks: ["task", "approval"] }]],
  },
  "two commits, the second in another repository": { command: ({ claudeHome }) => `git commit -m x && git -C ${claudeHome} commit -m x`, unapproved: true, then: anotherRepository, refused: [["work-begins-on-an-approved-plan", { step: 4 }]] },
  "two commits, the first in another repository": { command: ({ claudeHome }) => `git -C ${claudeHome} commit -m x && git commit -m x`, then: anotherRepository, refused: [["commit-lands-where-it-can-be-told", { why: "outside-not-placed" }]] },
  "a commit in the worktree of a task that is ahead of the run": { command: "git -C .worktrees/w1 commit -m x", worktrees: { w1: { agent: "digger", task: "T2" } }, refused: [["task-of-a-commit-is-not-ahead", { task: "T2", itsStep: 5, step: 4 }]] },
  "a commit in a worktree that was made for another run": {
    command: "git -C .worktrees/w1 commit -m x", worktrees: { w1: { agent: "digger", task: "T2" } },
    then: (one) => { const at = keptAt(one, worktreeOwner.place, { worktree: "w1" }); writeFileSync(at, readFileSync(at, "utf8").replaceAll(`"run":"${RUN}"`, '"run":"other"')); },
  },
  "a commit in the main checkout at a step that owes more": { command: "git commit -m x", step: 5, refused: [["step-has-its-full-test-run", { step: 5, why: "never-run", ran: "" }]] },
  // No commit is a fact of the repository: the first one is judged by the rules as any other, and nothing was shown of a version that is not there.
  "the first commit of a repository": { command: "git commit -m x", then: withNoCommit },
  "the first commit of a repository, under a plan nobody approved": { command: "git commit -m x", unapproved: true, then: withNoCommit, refused: [["work-begins-on-an-approved-plan", { step: 4 }]] },
  "the first commit of a repository at a step that owes more": { command: "git commit -m x", step: 5, then: withNoCommit, refused: [["step-has-its-full-test-run", { step: 5, why: "never-run", ran: "" }]] },
  "a commit in the worktree of a task at work, which the later step does not hold up": { command: "git -C .worktrees/w1 commit -m x", worktrees: OF_T1, run: AT_WORK, step: 5 },

  // what is heavy for the machine
  "tests on the main thread": { command: "npm test", refused: [forAnAgent()] },
  "tests on the main thread, with a limit that is short": { command: "npm test", typed: { timeout: 120_000 } },
  "tests on the main thread, with a limit longer than the project calls short": { command: "npm test", typed: { timeout: 60_000 }, configuration: "farm-out-short-ms: 30000\n", refused: [forAnAgent({ shortMs: 30_000 })] },
  "tests on the main thread of a project that wants nothing said": { command: "npm test", configuration: "farm-out-mode: off\n" },
  "the project's own tests, on the main thread": { command: "weigh the ducks", configuration: "test-command: weigh the\n", refused: [forAnAgent()] },
  "a check the project names, on the main thread": { command: "weigh all", configuration: "heavy-commands: weigh all\n", refused: [forAnAgent({ kinds: ["check"], role: "implementor" })] },
  "tests that are watched": { command: "npm test", typed: { tool: "Monitor" }, refused: [forAnAgent(), ["heavy-command-runs-in-the-foreground", { kinds: ["test-run"] }]] },
  "tests of an agent": { command: "npm test", by: ownsW1, worktrees: OF_T1 },
  "tests of an agent in the background": { command: "npm test &", by: ownsW1, worktrees: OF_T1, refused: [["heavy-command-runs-in-the-foreground", { kinds: ["test-run"] }]] },
  "every test, by an agent": { command: "tests/run.sh", by: ownsW1, worktrees: OF_T1, then: TAKES_FILES, refused: [["no-full-test-run-by-an-agent", { instead: "tests/run.sh --only <file> <file>" }]] },
  "a file of tests, by an agent": { command: "cd .worktrees/w1/../.. && bash tests/a.test.sh", by: ownsW1, worktrees: OF_T1, then: TAKES_FILES, refused: [["test-file-runs-through-the-runner", { instead: "tests/run.sh --only a.test.sh" }]] },
  "a file of tests, by an agent, typed in the folder it stands in": { command: "cd tests && bash a.test.sh", by: ownsW1, worktrees: OF_T1, then: TAKES_FILES, refused: [["test-file-runs-through-the-runner", { instead: "tests/run.sh --only a.test.sh" }]] },
  "every test, by an agent, by the whole path of the runner": { command: ({ project }) => `bash ${project}/tests/run.sh`, by: ownsW1, worktrees: OF_T1, then: TAKES_FILES, refused: [["no-full-test-run-by-an-agent", { instead: "tests/run.sh --only <file> <file>" }]] },
  "a file of tests, by an agent, by its whole path, typed in a worktree": {
    command: ({ project }) => `bash ${project}/tests/a.test.sh`, typed: ({ project }) => ({ folder: join(project, ".worktrees/w1") }), by: ownsW1, worktrees: OF_T1,
    then: ({ project }) => put(join(project, ".worktrees/w1/tests/run.sh"), FILES_TAKEN),
    refused: [["test-file-runs-through-the-runner", { instead: "tests/run.sh --only a.test.sh" }]],
  },
  "a file of tests of another project, by an agent": { command: ({ claudeHome }) => `bash ${claudeHome}/tests/a.test.sh`, by: ownsW1, worktrees: OF_T1, then: TAKES_FILES },
  "a file of tests, by an agent, where the runner takes none": { command: "bash tests/a.test.sh", by: ownsW1, worktrees: OF_T1, then: withRunner("make all\n") },
  "a file of tests, by an agent, in a worktree with no runner": { command: "cd .worktrees/w1 && bash tests/a.test.sh", by: ownsW1, worktrees: OF_T1, then: TAKES_FILES },
  "a commit and then tests": { command: "git commit -m x; npm test", unapproved: true, refused: [["work-begins-on-an-approved-plan", { step: 4 }], forAnAgent()] },

  // places, and the stash
  "a memory file is written": { command: ({ claudeHome }) => `echo x > ${claudeHome}/projects/-work/memory/a.md`, refused: [["no-command-into-memory-store", { path: "<top>/claude/projects/-work/memory/a.md" }]] },
  "a memory file is written by a path that goes up": { command: ({ claudeHome }) => `echo x > ${claudeHome}/skills/../projects/-work/memory/a.md`, refused: [["no-command-into-memory-store", { path: "<top>/claude/projects/-work/memory/a.md" }]] },
  "a memory file is read": { command: ({ claudeHome }) => `cat ${claudeHome}/projects/-work/memory/a.md` },
  "an agent looks into the stash": { command: "git stash list", by: ownsW1, worktrees: OF_T1, refused: [["no-stash-of-agents", { command: "git stash list" }]] },
  "the main thread looks into the stash": { command: "git stash list" },

  // an instruction
  "an agent commits under an instruction it was not shown": { command: "git -C .worktrees/w1 commit -m x", by: ownsW1, worktrees: OF_T1, run: [...AT_WORK, DEEPER], refused: [["no-commit-under-unread-instructions", { instructions: ["1: dig deeper"] }]] },
  "an agent commits under one it was shown": { command: "git -C .worktrees/w1 commit -m x", by: ownsW1, worktrees: OF_T1, run: [...AT_WORK, DEEPER, { kind: "instruction-shown", instruction: idOf("instruction", "1"), agent: idOf("agent", "a1") }] },
  "an agent picks a commit under one it was not shown": { command: "git -C .worktrees/w1 cherry-pick trunk", by: ownsW1, worktrees: OF_T1, run: [...AT_WORK, DEEPER] },
  "an agent runs another command under one it was not shown": { command: "ls", by: ownsW1, worktrees: OF_T1, run: [...AT_WORK, DEEPER] },

  // of several that speak each is told, in their order
  "the store, a push to main and a table, in the other order": {
    command: "psql -c 'DROP TABLE ducks'; git push --force origin main; echo x > .git/bionic-3/a",
    refused: [inStore, ["no-push-to-protected-branch", { branch: "main" }], ["no-forced-push", { remote: "origin" }], DROPPED],
  },
  "a question beside a refusal is not put": { command: "git push origin trunk; psql -c 'DROP TABLE ducks'", refused: [DROPPED] },
};
/** What they say, in words, with each place in the facts filled in. Of several the one reason holds them all. */
const inWords = (said: readonly Said<Refusal | Question>[], { project }: World): readonly string[] =>
  said.length === 0 ? [] : [said.map(([rule, facts]) => wordingOfRule({ rule, facts: JSON.parse(JSON.stringify(facts).replaceAll("<project>", project).replaceAll("<top>", project.replace(/\/project$/, ""))) as never })).join("\n\n")];

describe("RULES", () => {
  for (const [what, one] of Object.entries(CASES)) {
    test(what, async () => {
      const { one: there, heard } = await saidOf(one.command, one, one.typed);
      const { refused = [], asked = [] } = one;
      expect(heard.reasons).toEqual(inWords([...refused, ...asked], there));
      expect([heard.decision, heard.input]).toEqual([refused.length > 0 ? "refused" : asked.length > 0 ? "asked" : "none", null]);
      expect(heard.entries).toEqual([{ tool: "before-shell-command", came: "answer" }]);
    }, LIMIT);
  }
});

describe("TOLD", () => {
  const toldOf = (what: readonly string[], once: boolean): string => wordingOfRule({ rule: "heavy-command-is-more-for-an-agent", facts: { what, role: once ? "implementor" : "test-runner", once } });
  test("what fetches much is told of once in a session, and the command runs", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect(await heardOf(claude, one, "docker run a")).toMatchObject({ decision: "none", context: [toldOf(["docker run"], true)] });
    expect(kept(one, "told")).toEqual([{ kind: "told", what: "heavy-command-is-more-for-an-agent", about: "docker run" }]);
    expect(await heardOf(claude, one, "git clone https://host.invalid/a c; docker run d")).toMatchObject({ decision: "none", context: [toldOf(["git clone"], true)] });
    expect((await heardOf(claude, one, "docker run b")).context).toEqual([]);
  }, LIMIT);
  test("a commit of a release that goes elsewhere than its epic's plan says is told of it", async () => {
    const epic = (branch: string) => ({ project }: World): void => put(join(project, ".bionic/docs/plans/ponds/epic.plan.md"), `---\nintegration-branch: ${branch}\n---\n`);
    const told = async (branch: string) => (await saidOf("git commit -m x", { head: ["epic: ponds"], step: 8, then: epic(branch) })).heard.context;
    expect((await told("line")).join("\n")).toContain(wordingOfRule({ rule: "release-goes-where-its-epic-does", facts: { own: "trunk", ofTheEpic: "line" } }));
    expect((await told("trunk")).join("\n")).not.toContain("epic");
  }, LIMIT);
  test("where the project only wants it said, tests on the main thread run and it is said each time", async () => {
    const setting = { configuration: "farm-out-mode: advisory\n" };
    const one = worldOf(setting);
    await using claude = open(one);
    for (const _ of [1, 2]) expect(await heardOf(claude, one, "npm test")).toMatchObject({ decision: "none", context: [toldOf(["test-run"], false)] });
    expect(kept(one, "told")).toEqual([]);
  }, LIMIT);
  test("heavy work is kept from a thread that has no type of agent, whatever id it gives, and from no other", async () => {
    const said = async (command: string, by: { readonly agent_id?: string; readonly agent_type?: string }, configuration?: string) => {
      const one = worldOf(configuration === undefined ? {} : { configuration });
      await using claude = open(one);
      const { decision, reasons, context } = await claude.happened("PreToolUse", "Bash", { cwd: one.project, tool_use_id: "toolu_1", tool_input: { command }, ...by });
      return [decision, ...(decision === "refused" ? reasons : context)];
    };
    const refused = wordingOfRule({ rule: "heavy-command-goes-to-an-agent", facts: { kinds: ["test-run"], role: "test-runner", shortMs: 120_000, inTheBackground: false } });
    const [noType, noId] = [{ agent_id: "a1" }, { agent_type: "general-purpose" }];
    expect(await said("npm test", noType)).toEqual(["refused", refused]);
    expect(await said("npm test", noId)).toEqual(["none"]);
    expect(await said("docker run a", noType)).toEqual(["none", toldOf(["docker run"], true)]);
    expect(await said("docker run a", noId)).toEqual(["none"]);
    const advisory = "farm-out-mode: advisory\n";
    expect(await said("npm test", noType, advisory)).toEqual(["none", toldOf(["test-run"], false)]);
    expect(await said("npm test", noId, advisory)).toEqual(["none"]);
  }, LIMIT);
});

// ---- what is recorded

const later = (one: World, ...entries: readonly Entry[]): void => keepInRun(one, at(3), entries);
const STASH = { by: ownsW1, worktrees: OF_T1 } as const;

describe("REFUSED", () => {
  test("what was refused is kept with its words, each secret in them covered, and the answer names the tool that has it let through", async () => {
    const { one, heard } = await saidOf("git push --force https://digger:pond-water@code.invalid/a.git work");
    const [entry, ...others] = kept(one, "refused");
    expect(others).toEqual([]);
    expect(entry).toMatchObject({ rules: ["no-forced-push"], key: { rules: ["no-forced-push"], action: { kind: "shell-command" } } });
    expect(entry?.action).toContain("git push --force https");
    expect(JSON.stringify(entry)).not.toContain("pond-water");
    expect(entry?.said.map(String)).toEqual(heard.reasons.map((reason) => maskCommand({ raw: reason })));
    expect(heard.context).toHaveLength(1);
    expect(heard.context[0]).toContain("override_request, key no-forced-push.");
  }, LIMIT);
  test("a refusal nobody may pass is kept without a key, and no tool is named for it", async () => {
    const { one, heard } = await saidOf("git commit -m x; git stash list", { by: { type: "bionic:critic" } });
    expect(kept(one, "refused")).toMatchObject([{ rules: ["no-commit-by-read-only-agent", "no-stash-of-agents"], key: null }]);
    expect(heard.context).toEqual([]);
  }, LIMIT);
  test("where the refusal cannot be kept it is told all the same, and no tool is named, for the tool would show nothing of it", async () => {
    const one = worldOf({});
    await using claude = open(one);
    chmodSync(keptAt(one, sessionRecord.place, { session: SESSION }), 0o400);
    expect(await heardOf(claude, one, "git push --force origin work")).toMatchObject({ decision: "refused", context: [] });
  }, LIMIT);
  test("where no run is open no tool is named, and in a session that is not active nothing is kept", async () => {
    const { one, heard } = await saidOf("git push --force origin work", { noRun: true });
    expect([heard.decision, heard.context, kept(one, "refused").length]).toEqual(["refused", [], 1]);
    const { one: other, heard: quiet } = await saidOf("echo x > .git/bionic-3/a", { inactive: true });
    expect([quiet.decision, quiet.context, kept(other, "refused").length]).toEqual(["refused", [], 0]);
  }, LIMIT);
  test("the instructions an agent is told with a refusal are shown to it, so the commit tried again goes on", async () => {
    const setting: Setting = { by: ownsW1, worktrees: OF_T1, run: [...AT_WORK, DEEPER] };
    const one = worldOf(setting);
    await using claude = open(one);
    const command = "git -C .worktrees/w1 commit -m x";
    expect((await heardOf(claude, one, command, setting)).decision).toBe("refused");
    expect(runEntriesOf(one).at(-1)).toEqual({ kind: "instruction-shown", instruction: idOf("instruction", "1"), agent: idOf("agent", "a1") });
    expect((await heardOf(claude, one, command, setting)).decision).toBe("none");
  }, LIMIT);
});

describe("OVERRIDE", () => {
  /** A command refused once, and then given by the principal at the commit the working branch stands at. */
  async function given(command: string, setting: Setting): Promise<{ readonly one: World; readonly claude: ClaudeCode; readonly again: () => Promise<Heard> }> {
    const one = worldOf(setting);
    const claude = open(one);
    const again = (): Promise<Heard> => heardOf(claude, one, command, setting);
    expect((await again()).decision).toBe("refused");
    const key = kept(one, "refused")[0]?.key;
    if (key == null) throw new Error("the refusal has no key");
    later(one, { kind: "override-given", key, commit: headOf(one.project), direction: PROMPT });
    return { one, claude, again };
  }
  const used = (one: World): string => keptAt(one, overrideUse.place, { "tool-call": "toolu_yes" });
  test("it lets the refused command go on once, and is used up by it", async () => {
    const { one, claude, again } = await given("git stash list", STASH);
    await using _ = claude;
    expect(await again()).toMatchObject({ decision: "none", reasons: [] });
    expect(JSON.parse(readFileSync(used(one), "utf8")) as unknown).toMatchObject({ call: "toolu_1", key: { rules: ["no-stash-of-agents"] } });
    expect(kept(one, "action-let-through")).toEqual([{ kind: "action-let-through", action: "override", object: maskCommand({ raw: "git stash list" }) }]);
    // The entry of what was let through names the override it was let through by.
    expect(readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }), "utf8")).toMatch(/"override":\{[^}]*"no-stash-of-agents"[^\n]*"action-let-through"/);
    const heard = await again();
    expect([heard.decision, heard.reasons]).toEqual(["refused", [wordingOfRule({ rule: "no-stash-of-agents", facts: { command: "git stash list" } })]]);
  }, LIMIT);
  test("it opens neither another command nor the same one once the working branch went on", async () => {
    const { one, claude, again } = await given("git stash list", STASH);
    await using _ = claude;
    expect((await heardOf(claude, one, "git stash show", STASH)).decision).toBe("refused");
    expect((await heardOf(claude, one, "git stash list", STASH, { folder: join(one.project, ".worktrees/w1") })).decision).toBe("refused");
    git(one.project, "commit", "-q", "--allow-empty", "-m", "more");
    expect((await again()).decision).toBe("refused");
    expect(existsSync(used(one))).toBe(false);
  }, LIMIT);
  test("a command refused for what it does to a database still asks", async () => {
    const { claude, again } = await given("psql -c 'DROP TABLE ducks'", {});
    await using _ = claude;
    expect(await again()).toMatchObject({ decision: "asked", reasons: [wordingOfRule({ rule: "opened-refusal-still-asks", facts: { opened: ["no-destructive-database-statement"] } })] });
  }, LIMIT);
  test("where its use cannot be kept the refusal stands, and the answer says why", async () => {
    const { one, claude, again } = await given("git stash list", STASH);
    await using _ = claude;
    chmodSync(join(one.git, "bionic-3"), 0o500);
    const heard = await again();
    chmodSync(join(one.git, "bionic-3"), 0o700);
    expect(heard.decision).toBe("refused");
    const [first, second, ...others] = (heard.reasons[0] ?? "").split("\n\n");
    expect([first, others]).toEqual([wordingOfRule({ rule: "no-stash-of-agents", facts: { command: "git stash list" } }), []]);
    expect(second).toContain("bionic: ");
    expect(kept(one, "refused").at(-1)?.rules).toEqual(["no-stash-of-agents"]);
  }, LIMIT);
});

describe("PERMITTED", () => {
  const permission: Entry = { kind: "standing-permission-given", permission: idOf("permission", "P1"), action: "push-to-integration-branch", object: "git push origin trunk", words: null, direction: PROMPT };
  const command = "git push origin trunk";
  test("an action the principal permitted beforehand goes on unasked, by no word of its command, and is recorded first", async () => {
    const { one, heard } = await saidOf(command, { run: [permission] });
    expect(heard).toMatchObject({ decision: "none", reasons: [] });
    expect(runEntriesOf(one).at(-1)).toEqual({ kind: "action-permitted", action: "push-to-integration-branch", object: command, question: "", decision: null, command: maskCommand({ raw: command }), direction: PROMPT });
    expect(kept(one, "action-let-through")).toEqual([]);
  }, LIMIT);
  test("it covers the command also where the project is reached by another name of its folder", async () => {
    const one = worldOf({ run: [permission] });
    const other = `${one.project}-by-another-name`;
    symlinkSync(one.project, other);
    await using claude = open(one);
    expect((await heardOf(claude, one, command, {}, { folder: other })).decision).toBe("none");
  }, LIMIT);
  test("where its use cannot be recorded the command does not run", async () => {
    const one = worldOf({ run: [permission] });
    await using claude = open(one);
    chmodSync(keptAt(one, runRecord.place, { run: RUN }), 0o400);
    const heard = await heardOf(claude, one, command);
    expect([heard.decision, heard.reasons.length, heard.entries.map(({ came }) => came)]).toEqual(["refused", 1, ["answer"]]);
  }, LIMIT);
  test.each<readonly [string, string, readonly Entry[]]>([
    ["of another thing", "git push origin trunk:refs/heads/trunk", [permission]], ["beside another command", "git push origin trunk && ls", [permission]],
    ["that was withdrawn", command, [permission, { kind: "standing-permission-withdrawn", permission: idOf("permission", "P1"), direction: PROMPT }]],
  ])("one %s asks", async (_, typed, run) => {
    const { one, heard } = await saidOf(typed, { run });
    expect(heard.decision).toBe("asked");
    expect(runEntriesOf(one).some(({ kind }) => kind === "action-permitted")).toBe(false);
    expect(kept(one, "action-let-through").map(({ action }) => action)).toEqual(["push-to-integration-branch"]);
  }, LIMIT);
});

describe("RECORDED", () => {
  test("a commit of the run is kept to be looked at again, and one that is refused or is of no run is not", async () => {
    const entry = { kind: "action-let-through", action: "commit", object: maskCommand({ raw: "git commit -m x" }) } as const;
    expect(kept((await saidOf("git commit -m x")).one, "action-let-through")).toEqual([entry]);
    expect(kept((await saidOf("git commit -m x", { unapproved: true })).one, "action-let-through")).toEqual([]);
    expect(kept((await saidOf("git commit -m x", { noRun: true })).one, "action-let-through")).toEqual([]);
  }, LIMIT);
  test("a commit does not run where that cannot be kept, and a command of which nothing is kept does", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect((await heardOf(claude, one, "ls")).decision).toBe("none");
    chmodSync(keptAt(one, sessionRecord.place, { session: SESSION }), 0o400);
    expect(await heardOf(claude, one, "git commit -m x")).toMatchObject({ decision: "refused", entries: [{ came: "failure" }] });
    expect((await heardOf(claude, one, "ls")).decision).toBe("none");
  }, LIMIT);
  test("a commit does not run where the run's record cannot be read whole, and another command does", async () => {
    const one = worldOf({});
    await using claude = open(one);
    appendFileSync(keptAt(one, runRecord.place, { run: RUN }), "\n{\"cut");
    expect(await heardOf(claude, one, "git commit -m x")).toMatchObject({ decision: "refused", entries: [{ came: "failure" }] });
    expect((await heardOf(claude, one, "ls")).decision).toBe("none");
  }, LIMIT);
  test("a push does not run where the plan that says which branch the release goes to is not there", async () => {
    const one = worldOf({});
    await using claude = open(one);
    expect((await heardOf(claude, one, "git push origin work")).decision).toBe("none");
    renameSync(planAt(one), `${planAt(one)}.away`);
    expect(await heardOf(claude, one, "git push origin work")).toMatchObject({ decision: "refused", entries: [{ came: "failure" }] });
    expect((await heardOf(claude, one, "ls")).decision).toBe("none");
  }, LIMIT);
  test("the one command that must fail leaves an entry under its call, typed whole and no other way", async () => {
    const one = worldOf({});
    await using claude = open(one);
    for (const [number, command] of ["true && false", "false ", "false; true", "FALSE"].entries()) expect((await heardOf(claude, one, command, {}, { call: `toolu_${number}` })).decision).toBe("none");
    expect(kept(one, "failing-command-intended")).toEqual([]);
    expect(await heardOf(claude, one, "false", {}, { call: "toolu_f" })).toMatchObject({ decision: "none", input: null });
    expect(kept(one, "failing-command-intended")).toEqual([{ kind: "failing-command-intended", shellCall: idOf("tool-call", "toolu_f") }]);
  }, LIMIT);
});

// ---- a test run

const LONGEST = 600_000;
describe("TESTS", () => {
  const CONFIGURATION = `regression-command: ${TESTS}\n`;
  test.each<readonly [string, (one: World) => void, boolean]>([
    ["clean", () => {}, true], ["changed", ({ project }) => put(join(project, ".gitignore"), ".bionic/\n.worktrees/\nmore\n"), false], ["with a file git does not know", ({ project }) => put(join(project, "new.txt"), "x"), false],
  ])("one in a worktree that is %s goes on, and its record says so", async (_, then, clean) => {
    const { one, heard } = await saidOf(TESTS, { then });
    expect(heard).toMatchObject({ decision: "none", reasons: [], context: [] });
    const [entry, ...others] = testEntries(one, "main-checkout");
    expect(others).toEqual([]);
    expect(entry).toMatchObject({
      call: "toolu_1", session: SESSION, entry: { kind: "test-run-intended", command: TESTS, typed: digestOf(TESTS), configuration: digestOf(CONFIGURATION), state: { commit: headOf(one.project), clean } },
    });
  }, LIMIT);
  test("one the main thread was named goes on there, though tests are an agent's", async () => {
    const { one, heard } = await saidOf("npm test", { configuration: "regression-command: npm test\n" });
    expect(heard).toMatchObject({ decision: "none", reasons: [], context: [], input: { command: "npm test", timeout: LONGEST } });
    expect(testEntries(one, "main-checkout")).toHaveLength(1);
  }, LIMIT);
  test("one that is typed in a worktree is kept under it", async () => {
    const { one } = await saidOf(TESTS, { worktrees: OF_T1 }, ({ project }) => ({ folder: join(project, ".worktrees/w1") }));
    expect([testEntries(one, "w1").length, testEntries(one, "main-checkout").length]).toEqual([1, 0]);
  }, LIMIT);
  test.each<readonly [string, string, Typed, Setting, number | null]>([
    ["with no limit", TESTS, {}, {}, LONGEST], ["with a shorter one", TESTS, { timeout: 120_000 }, {}, LONGEST], ["with a longer one", TESTS, { timeout: LONGEST + 1 }, {}, null], ["with the longest", TESTS, { timeout: LONGEST }, {}, null],
    ["with a longer one that is no whole number", TESTS, { timeout: 700_000.5 }, {}, LONGEST],
    ["where the harness allows more", TESTS, { timeout: LONGEST }, { env: { BASH_MAX_TIMEOUT_MS: "1800000" } }, 1_800_000], ["in the background", TESTS, { background: true }, {}, null],
    ["as any other command", `${TESTS} | tail`, { timeout: 1000 }, {}, null], ["in a session that is not active", TESTS, {}, { inactive: true }, null],
  ])("the limit of one %s", async (_, command, typed, setting, limit) => {
    const { heard } = await saidOf(command, setting, typed);
    expect(heard.decision).toBe("none");
    expect(heard.input).toEqual(limit === null ? null : { command, timeout: limit });
  }, LIMIT);
  test("one that is refused leaves its limit as it was, and no record", async () => {
    const [refused, passed] = ["psql -c 'DROP TABLE ducks' pond", "psql -c 'DROP VOTE ducks' pond"];
    const { one, heard } = await saidOf(refused, { configuration: `regression-command: ${refused}\n` });
    expect([heard.decision, heard.input, testEntries(one, "main-checkout").length]).toEqual(["refused", null, 0]);
    const { one: other, heard: gone } = await saidOf(passed, { configuration: `regression-command: ${passed}\n` });
    expect([gone.decision, gone.input, testEntries(other, "main-checkout").length]).toEqual(["none", { command: passed, timeout: LONGEST }, 1]);
  }, LIMIT);
});
