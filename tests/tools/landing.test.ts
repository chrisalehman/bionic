// The tools on landings from end to end: what each does where it may, with what git and the run's record hold of it after, each rule on a
// call it refuses, and who may not call. Each call is put to the plugin as it ships, through the stub.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, existsSync, readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import type { FactsByRule } from "../../payload/ts/domain/declared.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { type DeclaredMessage, type FactsByMessage, wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import type { Called, Caller, ClaudeCode } from "../stub/claude-code.ts";
import { type Entry, headOf, heardOf, open, type Setting, testEntries, worldOf } from "../support/guarded-command.ts";
import { git } from "../support/host.ts";
import { keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, keepInRun, runEntriesOf } from "../support/run-on-disk.ts";
import { turnedAway } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

const LIMIT = 60_000;
type Given = Readonly<Record<string, unknown>>;
/** A call with the principal's yes, which a tool that asks for none never sees. */
const call = (claude: Caller, tool: string, given: Given = {}): Promise<Called> => claude.call(`${OWN_TOOL}${tool}`, given, { answers: "person-yes" });

type Said = { readonly [Name in keyof FactsByRule]: readonly [Name, FactsByRule[Name]] }[keyof FactsByRule];
const ruleSays = ([rule, facts]: Said): string => wordingOfRule({ rule, facts } as never);
const says = (message: DeclaredMessage): string => wordingOfMessage(message as never);
const refused = (...said: readonly Said[]) => ({ failed: true, text: said.map(ruleSays).join("\n\n") });
const did = (...said: readonly string[]) => ({ failed: false, text: said.join("\n\n") });

const [T1, T2] = [idOf("task", "T1"), idOf("task", "T2")];
const started = (task: typeof T1, worktree: string | null): Entry => ({ kind: "task-started", task, worktree: worktree === null ? null : idOf("worktree", worktree) });
/** The entries of these kinds, as the record has them. */
const entriesOf = (one: World, ...kinds: readonly Entry["kind"][]): readonly Entry[] => runEntriesOf(one).filter(({ kind }) => kinds.includes(kind));
const keep = (one: World, ...entries: readonly Entry[]): void => keepInRun(one, at(2), entries);
const byTheCall = (id: string) => ({ how: "permission-prompt", call: idOf("tool-call", id) }) as const;

/** An agent of the run that is at work in this session, which may call what its role may. */
const DIGGER = { type: "bionic:implementor", joined: { worktree: "T1-pond", task: "T1" } } as const;
/** The call of that agent, as the stub reports it. */
const asDigger = async (claude: ClaudeCode, tool: string, given: Given, id: string): Promise<readonly string[]> =>
  (await claude.happened("PreToolUse", `${OWN_TOOL}${tool}`, { tool_input: given, tool_use_id: id, agent_id: "a1", agent_type: DIGGER.type })).reasons;

// ---- set-check

describe("SET-CHECK", () => {
  const SET = "landing_set-check";
  const CHECKED: Setting = { configuration: "release-check: sh check.sh\n" };
  const chosen = (one: World): readonly Entry[] => entriesOf(one, "setting-chosen");

  test("the commit it names is recorded by its whole id as the one the checks are read from, on the principal's word, and named again it is so again", async () => {
    const one = worldOf(CHECKED);
    const first = headOf(one.project);
    committed(one.project, { "a.ts": "1\n" });
    await using claude = open(one);
    const { id, result } = await call(claude, SET, { commit: first.slice(0, 10) });
    expect(result).toEqual(did(says({ message: "landing-checks-set", facts: { commit: first, hasCheck: true } })));
    expect(chosen(one)).toEqual([{ kind: "setting-chosen", setting: "release-check-from", value: first, direction: byTheCall(id) }]);
    await claude.endCore();
    expect((await call(claude, SET, { commit: first.slice(0, 10) })).result).toEqual(result);
    expect(chosen(one)).toHaveLength(2);
  }, LIMIT);

  test("without a commit it is the head of the working branch, and a project that has no release check is told that none is read from it", async () => {
    const one = worldOf({});
    const head = committed(one.project, { "a.ts": "1\n" });
    git(one.project, "checkout", "-q", "-b", "elsewhere");
    committed(one.project, { "b.ts": "1\n" });
    await using claude = open(one);
    const { result } = await call(claude, SET);
    expect(result).toEqual(did(says({ message: "landing-checks-set", facts: { commit: head, hasCheck: false } })));
    expect(result.text).toContain("has no release check");
    expect(chosen(one)).toMatchObject([{ value: head }]);
  }, LIMIT);

  const NOT_HELD: Readonly<Record<string, Setting & { readonly named?: string; readonly says: (one: World) => Said }>> = {
    "a commit of another branch": {
      then: ({ project }) => { git(project, "checkout", "-q", "-b", "elsewhere"); committed(project, { "b.ts": "1\n" }); git(project, "branch", "of-the-other"); git(project, "checkout", "-q", "work"); },
      named: "of-the-other", says: ({ project }) => ["release-check-is-taken-from-the-working-branch", { branch: "work", named: "of-the-other", head: headOf(project), isKnown: true }],
    },
    "a name of no commit": { named: "nowhere", says: ({ project }) => ["release-check-is-taken-from-the-working-branch", { branch: "work", named: "nowhere", head: headOf(project), isKnown: true }] },
    "a working branch that is not there": {
      then: ({ project }) => { git(project, "branch", "-m", "work", "renamed"); }, says: () => ["release-check-is-taken-from-the-working-branch", { branch: "work", named: "", head: "", isKnown: true }],
    },
  };
  for (const [what, { named, says: said, ...setting }] of Object.entries(NOT_HELD)) {
    test(`refused, and nothing is recorded: ${what}`, async () => {
      const one = worldOf(setting);
      await using claude = open(one);
      expect((await call(claude, SET, named === undefined ? {} : { commit: named })).result).toEqual(refused(said(one)));
      expect(chosen(one)).toEqual([]);
    }, LIMIT);
  }
  test("where git is kept back it is not known what the branch holds, and that is said", async () => {
    const one = worldOf({});
    git(one.project, "config", "core.editor", "an-editor");
    await using claude = open(one);
    const { failed, text } = (await call(claude, SET, { commit: "work" })).result;
    expect(failed).toBe(true);
    expect(text).toContain("core.editor");
    expect(chosen(one)).toEqual([]);
  }, LIMIT);

  test("no agent may call it", async () => {
    const one = worldOf({ by: DIGGER });
    await using claude = open(one);
    expect(await asDigger(claude, SET, {}, "toolu_1")).toEqual([turnedAway(SET, "agent")]);
  }, LIMIT);
});

// ---- withdraw

describe("WITHDRAW", () => {
  const WITHDRAW = "landing_withdraw";
  const returned = (one: World): readonly Entry[] => entriesOf(one, "landing-returned");
  /** Two tasks that wait to land, each with a commit of its own. */
  function twoReady(more: (one: World) => readonly Entry[] = () => []): World {
    const one = worldOf({ worktrees: { "T1-pond": { agent: "digger-T1", task: "T1" }, "T2-walk": { agent: "walker-T2", task: "T2" } } });
    for (const [task, worktree] of [[T1, "T1-pond"], [T2, "T2-walk"]] as const) {
      const commit = idOf("commit", committed(join(one.project, ".worktrees", worktree), { [`${task}.ts`]: "1\n" }));
      keep(one, started(task, worktree), { kind: "task-ready", task, commit });
    }
    keep(one, ...more(one));
    return one;
  }

  test("a task that waits leaves the queue on the principal's word, and asked again it does not wait, also of a core that was started anew", async () => {
    const one = twoReady();
    await using claude = open(one);
    const { id, result } = await call(claude, WITHDRAW, { task: "T1" });
    expect(result).toEqual(did(says({ message: "landing-withdrawn", facts: { task: "T1", queue: ["T2"] } })));
    expect(returned(one)).toEqual([{ kind: "landing-returned", task: T1, reason: "withdrawn", direction: byTheCall(id) }]);
    await claude.endCore();
    expect((await call(claude, WITHDRAW, { task: "T1" })).result).toEqual(refused(["no-withdrawal-of-task-not-queued", { task: "T1", queue: ["T2"] }]));
    expect(returned(one)).toHaveLength(1);
  }, LIMIT);

  test("refused: a task that never waited, and one that landed", async () => {
    const one = twoReady(({ project }) => [{ kind: "landed", task: T2, commit: headOf(project), how: "queue" }]);
    await using claude = open(one);
    expect((await call(claude, WITHDRAW, { task: "T9" })).result).toEqual(refused(["no-withdrawal-of-task-not-queued", { task: "T9", queue: ["T1"] }]));
    expect((await call(claude, WITHDRAW, { task: "T2" })).result).toEqual(refused(["no-withdrawal-of-landed-task", { task: "T2" }]));
    expect(returned(one)).toEqual([]);
  }, LIMIT);

  test("refused, and its landing is recorded: a task whose landing moved the working branch before the core ended", async () => {
    const one = twoReady();
    const { project } = one;
    const base = headOf(project);
    git(project, "merge", "-q", "--no-ff", "-m", "a landing", "wt/T1-pond");
    const commit = headOf(project);
    keep(one, { kind: "landing-prepared", task: T1, commit, base, how: "queue" });
    await using claude = open(one);
    expect((await call(claude, WITHDRAW, { task: "T1" })).result).toEqual(refused(["no-withdrawal-of-landed-task", { task: "T1" }]));
    expect(entriesOf(one, "landed", "landing-returned")).toEqual([{ kind: "landed", task: T1, commit, how: "queue" }]);
  }, LIMIT);

  test("no agent may call it", async () => {
    const one = worldOf({ by: DIGGER });
    await using claude = open(one);
    expect(await asDigger(claude, WITHDRAW, { task: "T1" }, "toolu_1")).toEqual([turnedAway(WITHDRAW, "agent")]);
  }, LIMIT);
});

// ---- submit

/** The landing check of most projects here. */
const WITH_CHECK = "landing-command: sh check.sh\n";
const POND: NonNullable<Setting["worktrees"]> = { "T1-pond": { agent: "digger-T1", task: "T1" } };
const treeOf = (one: World, worktree = "T1-pond"): string => join(one.project, ".worktrees", worktree);
/** A task at work in its worktree, where these files are committed. */
function atWork({ worktrees = POND, files = { "a.ts": "1\n" }, then, ...setting }: Setting & { readonly files?: Readonly<Record<string, string>> } = {}): World {
  const one = worldOf({ configuration: "", ...setting, worktrees });
  keep(one, started(T1, "T1-pond"));
  if (Object.keys(files).length > 0) committed(treeOf(one), files);
  then?.(one);
  return one;
}
const LANDINGS = ["task-started", "task-ready", "landing-prepared", "landed", "landing-returned"] as const;
/** The entries of landings since the task was begun. */
const landingsOf = (one: World): readonly Entry[] => entriesOf(one, ...LANDINGS).slice(1);
/** Where the landing of a commit on a head is made. */
const madeAt = (one: World, base: string, joins: string): string => join(one.project, ".worktrees", `landing-${base.slice(0, 16)}-${joins.slice(0, 16)}`);
const commandOn = (base: string, commit: string, command = "sh check.sh"): string => `BIONIC_LANDING_BASE=${base} BIONIC_LANDING_HEAD=${commit} sh -c '${command}'`;
const preparedOf = (one: World) => {
  const last = entriesOf(one, "landing-prepared").at(-1);
  if (last?.kind !== "landing-prepared") throw new Error("no landing was prepared");
  return last;
};
const notChecked = (one: World, found: FactsByRule["landing-check-passed"]["found"], joins: string): Said => {
  const { commit, base, task } = preparedOf(one);
  return ["landing-check-passed", { task, commit, folder: madeAt(one, base, joins), command: commandOn(base, commit), found }];
};
const landedWith = (commit: string, more: Partial<FactsByMessage["landing-landed"]> = {}): string =>
  says({ message: "landing-landed", facts: { task: "T1", branch: "work", commit, how: "queue", queue: [], left: [], ...more } });

const SHOWN: SessionEntry["entry"] = { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_failed"), exitLine: "Exit code 1" };
const showFailure = (one: World): void => appendFileSync(keptAt(one, sessionRecord.place, { session: SESSION }), `\n${lineOf(at(3), SHOWN)}`);
/** The orchestrator types the check that was named, and the harness reports its end. What is kept after the call is written here, as the event that keeps it is another's. */
async function typed(claude: ClaudeCode, one: World, as: "passed" | "failed", { id = "toolu_check", folder, command }: { readonly id?: string; readonly folder?: string; readonly command?: string } = {}): Promise<void> {
  const { commit, base } = preparedOf(one);
  const at = folder ?? join(one.project, ".worktrees", readdirSync(join(one.project, ".worktrees")).find((name) => name.startsWith(`landing-${base.slice(0, 16)}`)) ?? "");
  const heard = await heardOf(claude, one, command ?? commandOn(base, commit), {}, { folder: at, call: id });
  expect(heard.decision).not.toBe("refused");
  const [worktree = ""] = at.split("/").slice(-1);
  const last = testEntries(one, worktree).at(-1);
  if (last?.entry.kind !== "test-run-intended") throw new Error("the check was not known again");
  const report = as === "passed" ? { as } : { as, exitLine: "Exit code 1" };
  appendFileSync(keptAt(one, testRuns.place, { worktree }), `\n${write(testRuns, { ...last, at: nowish(), entry: { kind: "test-run-reported", ran: last.entry.command, state: last.entry.state, report } })}`);
}
const nowish = (): Timestamp => valueOf(timestampAt(Date.now() / 1000));

describe("SUBMIT", () => {
  const SUBMIT = "landing_submit";

  test("with no check a task lands in one call: its work is merged with the head, the branch is moved, and each step has its entry", async () => {
    const one = atWork();
    const { project } = one;
    const [base, ready] = [headOf(project), headOf(treeOf(one))];
    await using claude = open(one);
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    const commit = headOf(project);
    expect(result).toEqual(did(landedWith(commit)));
    expect(git(project, "log", "-1", "--format=%P %s")).toBe(`${base} ${ready} merge wt/T1-pond (land)`);
    expect(readFileSync(join(project, "a.ts"), "utf8")).toBe("1\n");
    expect(landingsOf(one)).toEqual([
      { kind: "task-ready", task: T1, commit: ready }, { kind: "landing-prepared", task: T1, commit, base, how: "queue" }, { kind: "landed", task: T1, commit, how: "queue" },
    ]);
    expect(existsSync(madeAt(one, base, ready))).toBe(false);
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["no-landing-of-task-not-at-work", { task: "T1", is: "landed" }]));
  }, LIMIT);

  test("a check is named to the letter and waited for, by every call alike, and once it passed the task lands", async () => {
    const one = atWork({ configuration: WITH_CHECK, entries: [SHOWN] });
    const { project } = one;
    const [base, ready] = [headOf(project), headOf(treeOf(one))];
    await using claude = open(one);
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    const prepared = preparedOf(one);
    expect(result).toEqual(did(ruleSays(notChecked(one, "no-run", ready))));
    expect(result.text).toContain(`\n${commandOn(base, prepared.commit)}`);
    expect(headOf(madeAt(one, base, ready))).toBe(prepared.commit);
    expect(headOf(project)).toBe(base);
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(result);
    expect(landingsOf(one).map(({ kind }) => kind)).toEqual(["task-ready", "landing-prepared"]);

    await typed(claude, one, "passed");
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(prepared.commit)));
    expect(headOf(project)).toBe(prepared.commit);
    expect(landingsOf(one).map(({ kind }) => kind)).toEqual(["task-ready", "landing-prepared", "landed"]);
  }, LIMIT);

  test("a pass in a session that has shown no failure is answered with the one sentence on it, and counts with no second run once it has", async () => {
    const one = atWork({ configuration: WITH_CHECK });
    const ready = headOf(treeOf(one));
    await using claude = open(one);
    await call(claude, SUBMIT, { task: "T1" });
    await typed(claude, one, "passed");
    const { commit } = preparedOf(one);
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    expect(result).toEqual(refused(notChecked(one, "no-evidence", ready), ["passing-test-run-needs-a-shown-failure", { commit, type: "false", shell: "not-shown" }]));
    expect(headOf(one.project)).not.toBe(commit);
    showFailure(one);
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit)));
  }, LIMIT);

  test("a check that failed gives the task back once, and a later run that passes lands it", async () => {
    const one = atWork({ configuration: WITH_CHECK, entries: [SHOWN] });
    const ready = headOf(treeOf(one));
    await using claude = open(one);
    await call(claude, SUBMIT, { task: "T1" });
    await typed(claude, one, "failed");
    const { commit } = preparedOf(one);
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    expect(result).toEqual(refused(notChecked(one, "failed", ready)));
    const returned = { kind: "landing-returned", task: T1, reason: `landing check failed: ${commit.slice(0, 12)}`, direction: null } as const;
    expect(entriesOf(one, "landing-returned")).toEqual([returned]);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(result);
    expect(entriesOf(one, "landing-returned")).toEqual([returned]);
    await typed(claude, one, "passed", { id: "toolu_again" });
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit)));
  }, LIMIT);

  test("an agent says its own work ready from its worktree, and names no task", async () => {
    const one = atWork({ configuration: WITH_CHECK, by: DIGGER });
    await using claude = open(one);
    await claude.happened("PreToolUse", `${OWN_TOOL}${SUBMIT}`, { tool_input: {}, tool_use_id: "toolu_own", agent_id: "a1", agent_type: DIGGER.type, cwd: treeOf(one) });
    expect(await claude.send(SUBMIT, {}, "toolu_own")).toEqual(did(ruleSays(notChecked(one, "no-run", headOf(treeOf(one))))));
  }, LIMIT);
});
