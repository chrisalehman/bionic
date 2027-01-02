// The guardrail on a shell command from end to end: each of its rules on a command it refuses or asks about and on one it lets through, in
// which order several are told, what it records, and what it does to the time limit of a test run. Each case is put to the plugin as it
// ships, through the stub.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { maskCommand } from "../payload/ts/core/mask.ts";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import type { FactsByRule, Question, Refusal } from "../payload/ts/domain/declared.ts";
import { overrideUse } from "../payload/ts/formats/claims/override-use.ts";
import { read, write } from "../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { type TestRunEntry, testRuns } from "../payload/ts/formats/records/test-runs.ts";
import { worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { idOf } from "./formats/samples.ts";
import { session as sessionWith, SHIPPED, type World } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { git } from "./support/host.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { approvalOfPlan, beginRun, keepInRun, keepWorktree, planAt, put, repositoryWorld, RUN, runEntriesOf } from "./support/run-on-disk.ts";
import { valueOf } from "./support/value-of.ts";

const LIMIT = 60_000;
type Entry = RunEntry["entry"];

// ---- the world of a case

interface Agent {
  readonly type: string;
  /** What its start was for. None where no entry was made for it. */
  readonly joined?: { readonly worktree?: string; readonly task?: string };
}
interface Setting {
  /** No run is begun. */
  readonly noRun?: true;
  readonly head?: readonly string[];
  readonly tasks?: readonly string[];
  readonly run?: readonly Entry[];
  readonly step?: number;
  readonly configuration?: string;
  readonly unapproved?: true;
  readonly entries?: readonly SessionEntry["entry"][];
  readonly inactive?: true;
  readonly by?: Agent;
  /** The branch checked out. */
  readonly branch?: string;
  /** The worktrees there are, each with the agent and the task it is of. */
  readonly worktrees?: Readonly<Record<string, { readonly agent?: string; readonly task?: string }>>;
  readonly env?: Readonly<Record<string, string>>;
  readonly then?: (one: World) => void;
}
const TASKS = ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T2 | 5 | verify | Walk round it | T1 | 30 | - | b.ts | - |"];
const planText = (base: string, { head = [], tasks = TASKS }: Setting): string => [
  "---", "canonical_sdlc_version: 15", "scale: wave", "rigor: double", "working-branch: work", "integration-branch: trunk", `base-sha: ${base}`, ...head, "---", "## Tasks", "",
  "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |", ...tasks, "",
].join("\n");
const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } as const;
const TESTS = "sh all-tests.sh";
const headOf = (folder: string) => idOf("commit", git(folder, "rev-parse", "HEAD"));

function worldOf(setting: Setting): World {
  const one = repositoryWorld();
  const { project } = one;
  git(project, "checkout", "-q", "-b", "work");
  put(join(project, ".bionic/config.yaml"), setting.configuration ?? `regression-command: ${TESTS}\n`);
  if (setting.noRun !== true) {
    beginRun(one, at(0), planText(headOf(project), setting));
    keepInRun(one, at(1), [...(setting.unapproved === true ? [] : approvalOfPlan(one)), { kind: "step-taken", step: setting.step ?? 4 }, ...(setting.run ?? [])]);
  }
  for (const [name, { agent = null, task = null }] of Object.entries(setting.worktrees ?? {})) {
    const path = keepWorktree(one, name, agent, at(1));
    if (task !== null) put(keptAt(one, worktreeOwner.place, { worktree: name }), write(worktreeOwner, {
      at: at(1), core: CORE, session: idOf("session", SESSION), call: null, override: null, run: idOf("run", RUN), task: idOf("task", task), agentName: agent, path, branch: `wt/${name}`, base: headOf(path),
    }));
  }
  const { by } = setting;
  const run = setting.noRun === true ? null : idOf("run", RUN);
  keepLines(one, [
    ...(setting.inactive === true ? [] : [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" })]),
    ...(run === null ? [] : [lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run })]),
    ...(by?.joined === undefined ? [] : [lineOf(at(1), {
      kind: "agent-started", agentCall: idOf("tool-call", "toolu_start"), name: "digger", role: by.type, run, brief: null,
      task: by.joined.task === undefined ? null : idOf("task", by.joined.task), worktree: by.joined.worktree === undefined ? null : idOf("worktree", by.joined.worktree),
    })]),
    ...(setting.entries ?? []).map((entry) => lineOf(at(2), entry)),
  ]);
  if (by?.joined !== undefined) keepJoin(one, "toolu_start", "a1", at(1));
  if (setting.branch !== undefined) git(project, "checkout", "-q", "-B", setting.branch);
  setting.then?.(one);
  return one;
}
interface Typed {
  readonly folder?: string;
  readonly background?: boolean;
  readonly timeout?: number;
  readonly tool?: "Bash" | "Monitor";
  readonly call?: string;
}
const open = (one: World, { env = {} }: Setting = {}): ClaudeCode => sessionWith(SHIPPED, { session: SESSION, env }, one);
/** What the guardrail says of a command, which nothing then runs. */
const heardOf = (claude: ClaudeCode, one: World, command: string, { by }: Setting = {}, { folder = one.project, background, timeout, tool = "Bash", call = "toolu_1" }: Typed = {}): Promise<Heard> =>
  claude.happened("PreToolUse", tool, {
    cwd: folder, tool_use_id: call, tool_input: { command, ...(background === undefined ? {} : { run_in_background: background }), ...(timeout === undefined ? {} : { timeout }) },
    ...(by === undefined ? {} : { agent_id: "a1", agent_type: by.type }),
  });
type Command = string | ((one: World) => string);
async function saidOf(command: Command, setting: Setting = {}, typed: Typed | ((one: World) => Typed) = {}): Promise<{ readonly one: World; readonly heard: Heard }> {
  const one = worldOf(setting);
  await using claude = open(one, setting);
  return { one, heard: await heardOf(claude, one, typeof command === "string" ? command : command(one), setting, typeof typed === "function" ? typed(one) : typed) };
}

function kept<const Kind extends SessionEntry["entry"]["kind"]>(one: World, kind: Kind): readonly Extract<SessionEntry["entry"], { readonly kind: Kind }>[] {
  const { entries } = valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }))) }));
  const isOfKind = (entry: SessionEntry["entry"]): entry is Extract<SessionEntry["entry"], { readonly kind: Kind }> => entry.kind === kind;
  return entries.map(({ entry }) => entry).filter(isOfKind);
}
function testEntries(one: World, worktree: string): readonly TestRunEntry[] {
  const path = keptAt(one, testRuns.place, { worktree });
  return existsSync(path) ? valueOf(read(testRuns, { ok: true, value: new Uint8Array(readFileSync(path)) })).entries : [];
}

// ---- each rule, on a command it stops and on one it does not

/** What a rule says, by its name and its facts. */
type Said<Spoken extends { readonly rule: string }> = { readonly [Name in Spoken["rule"] & keyof FactsByRule]: readonly [Name, FactsByRule[Name]] }[Spoken["rule"] & keyof FactsByRule];
interface Case extends Setting {
  readonly command: Command;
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
const DEEPER: Entry = { kind: "instruction-given", instruction: idOf("instruction", "1"), words: "dig deeper", task: null, direction: PROMPT };
const anotherRepository = ({ claudeHome }: World): void => { git(claudeHome, "init", "-q"); };
const MERGE = `gh pr merge 7 --merge --match-head-commit ${"a".repeat(40)}`;

const CASES: Readonly<Record<string, Case>> = {
  "a command that only reads": { command: "ls -la" },
  "a command that writes a file of the project": { command: "echo one > a.txt" },

  // the protected store
  "the store is written": { command: "echo x > .git/bionic-3/a", refused: [inStore] },
  "the store is removed, in a session that is not active": { command: "rm -rf .git", inactive: true, refused: [["no-command-into-protected-store", { path: "<project>/.git", access: "delete", store: STORE, isKnown: true }]] },
  "the store is read": { command: "cat .git/bionic-3/a" },

  // who it is
  "an agent of a read-only role commits": { command: "git commit -m x", by: { type: "bionic:critic" }, refused: [["no-commit-by-read-only-agent", { role: "bionic:critic" }]] },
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
  "the folder of the configuration file is removed": { command: "rm -rf .bionic", asked: asks("change-permission-settings", "") },
  "the configuration file is read": { command: "cat .bionic/config.yaml" },
  "the question is switched off, which nobody confirmed": { command: "echo x >> .bionic/config.yaml", configuration: "permission-screen: off\n", asked: asks("change-permission-settings", "", { isOffUnconfirmed: true }) },
  "a push to the branch the release goes to": { command: "git push origin trunk", asked: asks("push-to-integration-branch", "git push origin trunk") },

  // a push
  "a push of the branch it stands on": { command: "git push origin work" },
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
  "a commit in another repository, which an option names": { command: ({ claudeHome }) => `git --git-dir=${claudeHome}/.git commit -m x`, refused: [["commit-lands-where-it-can-be-told", { why: "outside-not-placed" }]] },
  "a commit in another repository": { command: ({ claudeHome }) => `git -C ${claudeHome} commit -m x`, unapproved: true, then: anotherRepository },
  "two commits, one of them in another repository": { command: ({ claudeHome }) => `git commit -m x && git -C ${claudeHome} commit -m x`, then: anotherRepository, refused: [["commit-lands-where-it-can-be-told", { why: "outside-not-placed" }]] },
  "a commit in the worktree of a task that is ahead of the run": { command: "git -C .worktrees/w1 commit -m x", worktrees: { w1: { agent: "digger", task: "T2" } }, refused: [["task-of-a-commit-is-not-ahead", { task: "T2", itsStep: 5, step: 4 }]] },
  "a commit in the main checkout at a step that owes more": { command: "git commit -m x", step: 5, refused: [["step-has-its-full-test-run", { step: 5, why: "never-run", ran: "" }]] },
  "a commit in the worktree of a task at work, which the later step does not hold up": { command: "git -C .worktrees/w1 commit -m x", worktrees: OF_T1, run: AT_WORK, step: 5 },

  // places, and the stash
  "a memory file is written": { command: ({ claudeHome }) => `echo x > ${claudeHome}/projects/-work/memory/a.md`, refused: [["no-command-into-memory-store", { path: "<top>/claude/projects/-work/memory/a.md" }]] },
  "a memory file is written by a path that goes up": { command: ({ claudeHome }) => `echo x > ${claudeHome}/skills/../projects/-work/memory/a.md`, refused: [["no-command-into-memory-store", { path: "<top>/claude/projects/-work/memory/a.md" }]] },
  "a memory file is read": { command: ({ claudeHome }) => `cat ${claudeHome}/projects/-work/memory/a.md` },
  "an agent looks into the stash": { command: "git stash list", by: ownsW1, worktrees: OF_T1, refused: [["no-stash-of-agents", { command: "git stash list" }]] },
  "the main thread looks into the stash": { command: "git stash list" },

  // an instruction
  "an agent commits under an instruction it was not shown": { command: "git -C .worktrees/w1 commit -m x", by: ownsW1, worktrees: OF_T1, run: [...AT_WORK, DEEPER], refused: [["no-commit-under-unread-instructions", { instructions: ["1: dig deeper"] }]] },
  "an agent commits under one it was shown": { command: "git -C .worktrees/w1 commit -m x", by: ownsW1, worktrees: OF_T1, run: [...AT_WORK, DEEPER, { kind: "instruction-shown", instruction: idOf("instruction", "1"), agent: idOf("agent", "a1") }] },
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
      const { one: there, heard } = await saidOf(one.command, one);
      const { refused = [], asked = [] } = one;
      expect(heard.reasons).toEqual(inWords([...refused, ...asked], there));
      expect([heard.decision, heard.input]).toEqual([refused.length > 0 ? "refused" : asked.length > 0 ? "asked" : "none", null]);
      expect(heard.entries).toEqual([{ tool: "before-shell-command", came: "answer" }]);
    }, LIMIT);
  }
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
    expect(entry?.action).toContain("git push --force https://");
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
    expect(JSON.parse(readFileSync(used(one), "utf8"))).toMatchObject({ call: "toolu_1", key: { rules: ["no-stash-of-agents"] } });
    expect(kept(one, "action-let-through")).toEqual([{ kind: "action-let-through", action: "override", object: maskCommand({ raw: "git stash list" }) }]);
    expect((await again()).decision).toBe("refused");
  }, LIMIT);
  test("it opens neither another command nor the same one once the working branch went on", async () => {
    const { one, claude, again } = await given("git stash list", STASH);
    await using _ = claude;
    expect((await heardOf(claude, one, "git stash show", STASH)).decision).toBe("refused");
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
  const permission: Entry = { kind: "standing-permission-given", permission: idOf("permission", "P1"), action: "push-to-integration-branch", object: "git push origin trunk", direction: PROMPT };
  const command = "git push origin trunk";
  test("an action the principal permitted beforehand goes on unasked, by no word of its command, and is recorded first", async () => {
    const { one, heard } = await saidOf(command, { run: [permission] });
    expect(heard).toMatchObject({ decision: "none", reasons: [] });
    expect(runEntriesOf(one).at(-1)).toEqual({ kind: "action-permitted", action: "push-to-integration-branch", object: command, question: "", decision: null, command: maskCommand({ raw: command }), direction: PROMPT });
    expect(kept(one, "action-let-through")).toEqual([]);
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
      call: "toolu_1", session: SESSION, entry: { kind: "test-run-intended", command: TESTS, configuration: digestOf(CONFIGURATION), state: { commit: headOf(one.project), clean } },
    });
  }, LIMIT);
  test("one that is typed in a worktree is kept under it", async () => {
    const { one } = await saidOf(TESTS, { worktrees: OF_T1 }, ({ project }) => ({ folder: join(project, ".worktrees/w1") }));
    expect([testEntries(one, "w1").length, testEntries(one, "main-checkout").length]).toEqual([1, 0]);
  }, LIMIT);
  test.each<readonly [string, string, Typed, Setting, number | null]>([
    ["with no limit", TESTS, {}, {}, LONGEST], ["with a shorter one", TESTS, { timeout: 120_000 }, {}, LONGEST], ["with a longer one", TESTS, { timeout: LONGEST + 1 }, {}, null], ["with the longest", TESTS, { timeout: LONGEST }, {}, null],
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
