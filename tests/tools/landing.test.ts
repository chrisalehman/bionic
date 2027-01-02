// The tools on landings from end to end: what each does where it may, with what git and the run's record hold of it after, each rule on a
// call it refuses, and who may not call. Each call is put to the plugin as it ships, through the stub.
import "../preload.ts";
import { describe, expect } from "bun:test";
import { appendFileSync, chmodSync, existsSync, readdirSync, readFileSync, symlinkSync, unlinkSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { nameIn } from "../../payload/ts/core/text/paths.ts";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import type { FactsByRule } from "../../payload/ts/domain/declared.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { worktreeOwner } from "../../payload/ts/formats/records/worktree-owner.ts";
import { type DeclaredMessage, type FactsByMessage, wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { questionInWords } from "../../payload/ts/messages/second-opinion.ts";
import { clearLandings, joinedBy } from "../../payload/ts/operations/landings.ts";
import type { Commit } from "../../payload/ts/system/git.ts";
import { idOf } from "../formats/samples.ts";
import { WITH_BUN, type World } from "../start/planted.ts";
import type { Called, Caller, ClaudeCode } from "../stub/claude-code.ts";
import { copiedWorld, copyOf } from "../support/copied-world.ts";
import { type Entry, headOf, heardOf, open as openWith, type Setting, testEntries, TESTS, worldOf as worldMadeOf } from "../support/guarded-command.ts";
import { besideOthers as test } from "../support/few-at-once.ts";
import { codeHost, git } from "../support/host.ts";
import { AGREES, modelStandIn, type ModelStandIn, objecting } from "../support/model-stand-in.ts";
import { CORE, keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { committed, keepInRun, planAt, put, runEntriesOf } from "../support/run-on-disk.ts";
import { offered } from "../support/tool-answers.ts";
import { ALONE, inSession, turnedAway } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

const LIMIT = 60_000;
/** A session where the model that is asked for a second opinion is a stand-in. It agrees, but where a case hands in another. */
const AGREEING = modelStandIn(AGREES);
const open = (one: World, { bin }: Pick<ModelStandIn, "bin"> = AGREEING): ClaudeCode => openWith(one, { env: { PATH: `${bin}:${WITH_BUN}` } });
type Given = Readonly<Record<string, unknown>>;
/** A call with the principal's yes, which a tool that asks for none never sees, and its answer without the offer to have a refusal let through that follows some of them. */
async function call(claude: Caller, tool: string, given: Given = {}): Promise<Called> {
  const { result, ...called } = await claude.call(`${OWN_TOOL}${tool}`, given, { answers: "person-yes" });
  const { answer: [text] } = offered([result.text, result.failed]);
  return { ...called, result: { ...result, text } };
}

type Said = { readonly [Name in keyof FactsByRule]: readonly [Name, FactsByRule[Name]] }[keyof FactsByRule];
const ruleSays = <Name extends keyof FactsByRule>([rule, facts]: readonly [Name, FactsByRule[Name]]): string => wordingOfRule({ rule, facts });
const says = (message: DeclaredMessage): string => wordingOfMessage(message);
const refused = (...said: readonly Said[]) => ({ failed: true, text: said.map(ruleSays).join("\n\n") });
const did = (...said: readonly string[]) => ({ failed: false, text: said.join("\n\n") });

const [T1, T2] = [idOf("task", "T1"), idOf("task", "T2")];
const started = (task: typeof T1, worktree: string | null): Entry => ({ kind: "task-started", task, worktree: worktree === null ? null : idOf("worktree", worktree) });
/** A copy of the world of a setting. What is no more than a file of the project or a line of the session is written in the copy, so that cases that differ in it alone share one. */
function worldOf({ configuration, entries = [], then, ...setting }: Setting, more: (one: World) => void = () => undefined, name = ""): World {
  const one = copiedWorld(JSON.stringify([setting, name]), () => { const made = worldMadeOf(setting); more(made); return made; });
  if (configuration !== undefined) put(join(one.project, ".bionic/config.yaml"), configuration);
  keepLines(one, entries.map((entry) => lineOf(at(2), entry)));
  then?.(one);
  return one;
}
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
    expect(result).toEqual(did(says({ message: "landing-withdrawn", facts: { task: "T1", queue: ["T2"], left: [], isLeftKnown: true } })));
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
  return worldOf({ configuration: "", ...setting, worktrees, ...(then === undefined ? {} : { then }) }, (one) => {
    keep(one, started(T1, "T1-pond"));
    if (Object.keys(files).length > 0) committed(treeOf(one), files);
  }, JSON.stringify(files));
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
/** The code host has another commit than the working branch stands at, as the last fetch told. */
function behind(one: World): void {
  git(one.project, "remote", "add", "origin", codeHost().bare);
  git(one.project, "update-ref", "refs/remotes/origin/work", headOf(treeOf(one)));
}
const landedWith = (commit: string, more: Partial<FactsByMessage["landing-landed"]> = {}): string =>
  says({ message: "landing-landed", facts: { task: "T1", branch: "work", commit, how: "queue", queue: [], left: [], isLeftKnown: true, ...more } });

const SHOWN: SessionEntry["entry"] = { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_failed"), exitLine: "Exit code 1" };
const showFailure = (one: World): void => appendFileSync(keptAt(one, sessionRecord.place, { session: SESSION }), `\n${lineOf(at(3), SHOWN)}`);
/** The orchestrator types the check that was named in the folder of its landing, and it ends so. */
async function typed(claude: ClaudeCode, one: World, as: "passed" | "failed", { id = "toolu_check", folder, command }: { readonly id?: string; readonly folder?: string; readonly command?: string } = {}): Promise<void> {
  const { commit, base } = preparedOf(one);
  const at = folder ?? join(one.project, ".worktrees", readdirSync(join(one.project, ".worktrees")).find((name) => name.startsWith(`landing-${base.slice(0, 16)}`)) ?? "");
  const check = command ?? commandOn(base, commit);
  expect((await heardOf(claude, one, check, {}, { folder: at, call: id })).decision).not.toBe("refused");
  await ended(claude, one, check, as, { folder: at, call: id });
}
/** The harness reports the end of a test run that was typed in this folder, and the event after it keeps that. */
async function ended(claude: ClaudeCode, one: World, command: string, as: "passed" | "failed", { folder = one.project, call: id = "toolu_1" }: { readonly folder?: string; readonly call?: string } = {}): Promise<void> {
  const common = { cwd: folder, tool_use_id: id, tool_input: { command }, duration_ms: 5 };
  const { entries } = as === "passed"
    ? await claude.happened("PostToolUse", "Bash", { ...common, tool_response: { stdout: "", stderr: "", interrupted: false, isImage: false } })
    : await claude.happened("PostToolUseFailure", "Bash", { ...common, error: "Exit code 1", is_interrupt: false });
  expect(entries.map(({ came }) => came)).toEqual(["answer"]);
  expect(testEntries(one, folder === one.project ? "main-checkout" : nameIn(folder)).at(-1)).toMatchObject({ call: id, entry: { kind: "test-run-reported", report: { as } } });
}
const nowish = (): Timestamp => valueOf(timestampAt(Date.now() / 1000));

const SUBMIT = "landing_submit";
/** A landing that waits for its check, as the call that made it left it. It is made once, and each case that begins there gets a copy. */
const waiting = once(async () => {
  const one = atWork({ configuration: WITH_CHECK });
  await using claude = open(one);
  await call(claude, SUBMIT, { task: "T1" });
  return one;
});
async function prepared({ entries = [SHOWN] }: Pick<Setting, "entries"> = {}): Promise<World> {
  const one = copyOf(await waiting());
  keepLines(one, entries.map((entry) => lineOf(at(2), entry)));
  return one;
}
function once<T>(make: () => Promise<T>): () => Promise<T> {
  let made: Promise<T> | null = null;
  return () => (made ??= make());
}
describe("SUBMIT", () => {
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

  test("what a project tracks in bionic's folder itself is no hindrance: a branch that changes it lands", async () => {
    const track = (folder: string, text: string): void => { put(join(folder, ".bionic/notes.md"), text); git(folder, "add", "-f", ".bionic/notes.md"); git(folder, "commit", "-q", "-m", "a note"); };
    const one = atWork({ then: (now) => { track(now.project, "1\n"); git(treeOf(now), "merge", "-q", "-m", "its base", "work"); track(treeOf(now), "2\n"); } });
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(headOf(one.project))));
    expect(readFileSync(join(one.project, ".bionic/notes.md"), "utf8")).toBe("2\n");
  }, LIMIT);

  test("a landing's folder that holds a commit of somebody's beside the merge is made again", async () => {
    const one = atWork();
    const { project } = one;
    const [base, ready] = [headOf(project), headOf(treeOf(one))];
    const folder = madeAt(one, base, ready);
    git(project, "worktree", "add", "-q", "--detach", folder, base);
    committed(folder, { "d.ts": "1\n" });
    git(folder, "merge", "-q", "--no-ff", "-m", "with more", ready);
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(headOf(project))));
    expect(git(project, "log", "-1", "--format=%P")).toBe(`${base} ${ready}`);
    expect(existsSync(join(project, "d.ts"))).toBe(false);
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

  test("the folder a landing was made in stays where it was changed since, and goes where it was not, also when the task is withdrawn", async () => {
    const one = await prepared();
    await using claude = open(one);
    const folder = madeAt(one, headOf(one.project), headOf(treeOf(one)));
    expect(existsSync(folder)).toBe(true);
    expect((await call(claude, "landing_withdraw", { task: "T1" })).result).toEqual(did(says({ message: "landing-withdrawn", facts: { task: "T1", queue: [], left: [], isLeftKnown: true } })));
    expect(existsSync(folder)).toBe(false);
    await call(claude, SUBMIT, { task: "T1" });
    await typed(claude, one, "passed");
    put(join(folder, "a.ts"), "2\n");
    const { commit } = preparedOf(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit, { left: [folder] })));
    expect(readFileSync(join(folder, "a.ts"), "utf8")).toBe("2\n");
  }, LIMIT);

  test("a pass in a session that has shown no failure is answered with the one sentence on it, and counts with no second run once it has", async () => {
    const one = await prepared({ entries: [] });
    const ready = headOf(treeOf(one));
    await using claude = open(one);
    await typed(claude, one, "passed");
    const { commit } = preparedOf(one);
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    expect(result).toEqual(refused(notChecked(one, "no-evidence", ready), ["passing-test-run-needs-a-shown-failure", { commit, type: "false", shell: "not-shown" }]));
    expect(headOf(one.project)).not.toBe(commit);
    showFailure(one);
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit)));
  }, LIMIT);

  test("a pass of another session counts once that session has shown a failure, whatever this one has shown", async () => {
    const one = await prepared();
    const ready = headOf(treeOf(one));
    await using claude = open(one);
    await typed(claude, one, "passed");
    const { commit, base } = preparedOf(one);
    const kept = keptAt(one, testRuns.place, { worktree: nameIn(madeAt(one, base, ready)) });
    put(kept, readFileSync(kept, "utf8").replaceAll(SESSION, "another"));
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(notChecked(one, "no-evidence", ready), ["passing-test-run-needs-a-shown-failure", { commit, type: "false", shell: "not-shown" }]));
    keepLines(one, [lineOf(at(2), SHOWN)], "another");
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit)));
  }, LIMIT);

  test("a check that failed gives the task back once, and a later run that passes lands it", async () => {
    const one = await prepared();
    const ready = headOf(treeOf(one));
    await using claude = open(one);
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

  /** Another session leaves a record that nobody can read. */
  const unread = (one: World): void => { keepLines(one, [lineOf(at(2), { kind: "turn-started", turn: 1 })], ALONE); chmodSync(keptAt(one, sessionRecord.place, { session: ALONE }), 0); };
  const DUE: Setting = { configuration: `regression-command: ${TESTS}\n`, head: ["regression: 1"] };
  const ALSO: Readonly<Record<string, Setting & { readonly says: (commit: Commit) => Said }>> = {
    "is named": { says: (commit) => ["full-test-run-is-told", { run: "full", commit, command: TESTS }] },
    "is named while the agent of the task that landed is still open": { by: DIGGER, says: (commit) => ["full-test-run-is-told", { run: "full", commit, command: TESTS }] },
    "is named while an agent of another run is at work": {
      then: (one) => keepLines(one, [lineOf(at(2), { kind: "agent-started", agentCall: idOf("tool-call", "toolu_other"), name: "other", role: DIGGER.type, run: idOf("run", "wave-2"), brief: null, task: null, worktree: null })], ALONE),
      says: (commit) => ["full-test-run-is-told", { run: "full", commit, command: TESTS }],
    },
    "waits for another agent that is at work": {
      by: { type: DIGGER.type, joined: { task: "T2" } }, says: (commit) => ["full-test-run-waits-for-work-under-way", { commit, atWork: ["digger"], ended: [], isRead: true }],
    },
    "waits where the agents of another session cannot be read": {
      then: unread,
      says: (commit) => ["full-test-run-waits-for-work-under-way", { commit, atWork: [], ended: [], isRead: false }],
    },
  };
  for (const [what, { says: said, ...setting }] of Object.entries(ALSO)) {
    test(`the full test run that is due once it landed ${what}`, async () => {
      const one = atWork({ ...DUE, ...setting });
      await using claude = open(one);
      const { result } = await call(claude, SUBMIT, { task: "T1" });
      const commit = idOf("commit", headOf(one.project));
      expect(result).toEqual(did(landedWith(commit), ruleSays(said(commit))));
    }, LIMIT);
  }

  test("a full test run that is due early, since nobody is at work, is not due where that is not known", async () => {
    for (const isRead of [true, false]) {
      const one = atWork({ ...DUE, head: ["regression: 3"], tasks: ["| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |"], ...(isRead ? {} : { then: unread }) });
      await using claude = open(one);
      const { result } = await call(claude, SUBMIT, { task: "T1" });
      const commit = headOf(one.project);
      expect(result).toEqual(did(landedWith(commit), ...(isRead ? [ruleSays(["full-test-run-is-told", { run: "full", commit, command: TESTS }])] : [])));
    }
  }, LIMIT);

  test("a commit no rule was asked about holds up no landing once the working branch has it", async () => {
    const one = atWork();
    keep(one, { kind: "commit-not-admitted", commit: headOf(one.project) });
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(headOf(one.project))));
  }, LIMIT);

  test("an agent says its own work ready from its worktree, and names no task", async () => {
    const one = atWork({ configuration: WITH_CHECK, by: DIGGER });
    await using claude = open(one);
    await claude.happened("PreToolUse", `${OWN_TOOL}${SUBMIT}`, { tool_input: {}, tool_use_id: "toolu_own", agent_id: "a1", agent_type: DIGGER.type, cwd: treeOf(one) });
    expect(await claude.send(SUBMIT, {}, "toolu_own")).toEqual(did(ruleSays(notChecked(one, "no-run", headOf(treeOf(one))))));
  }, LIMIT);
});

/** What the run holds of a landing that got nowhere: what the lists of rules refuse before the task is said ready leaves no entry. */
const NO_LANDING = ["task-ready", "landing-prepared", "landed", "landing-returned"] as const;
const recordOfT1 = ({ project }: World): string => join(project, ".bionic/docs/record/T1.md");
const edited = (one: World, change: (text: string) => string): void => put(planAt(one), change(readFileSync(planAt(one), "utf8")));
const TASK = (id: string, kind: string, files: string, { step = 4, artifact = "-" } = {}): string => `| ${id} | ${step} | ${kind} | Dig the pond | - | 30 | - | ${files} | ${artifact} |`;
/** One reading of the structure of what was committed between two commits, each cause with the task that is to mend it, or null where nothing was decided of it. */
const readAs = ({ project }: World, name: string, result: "pass" | "flag" | "fail", [base, commit]: readonly [Commit, Commit], ...causes: readonly (typeof T1 | null)[]): readonly Entry[] => {
  const file = join(project, `.bionic/docs/record/${name}.md`);
  put(file, [
    `reviewed: ${base}..${commit}`, "question: structure", `result: ${result}`, "scope: whole", `causes: ${causes.length}`,
    ...causes.flatMap((_, at) => [`cause: ${at + 1} S2 on the pond ${at + 1}`, `met-by: ${at + 1} whoever swims`, `by-mistake: ${at + 1} no`, `sentence: ${at + 1} The pond leaks.`, `shown: ${at + 1} bun test a`, `refutes: ${at + 1} AC-1.1`, `finding: ${at + 1} a.ts:${at + 1} the edge`]), "",
  ].join("\n"));
  const review = digestOf(new Uint8Array(readFileSync(file)));
  return [
    { kind: "review-recorded", question: "structure", commit, reviewer: null, file, digest: review, result },
    ...causes.flatMap((task, at): readonly Entry[] => [
      { kind: "finding-recorded", review, finding: at + 1, cause: at + 1, severity: "high", reach: "likely", title: "the pond leaks" },
      ...(task === null ? [] : [{ kind: "cause-resolved", review, cause: at + 1, resolution: "fix", reason: "it leaks", task, direction: null } as const]),
    ]),
  ];
};
/** What was committed last on the working branch, for a review to read. */
const dug = (one: World, file = "c.ts"): readonly [Commit, Commit] => [headOf(one.project), idOf("commit", committed(one.project, { [file]: "1\n" }))];
/** A cause of a review whose question fails, which a task is to mend. */
const mendedBy = (one: World, task: typeof T1): readonly Entry[] => readAs(one, "review", "fail", dug(one), task);
const INSTRUCTION: Entry = { kind: "instruction-given", instruction: idOf("instruction", "I-1"), words: "dig it deeper", task: null, agent: null, direction: byTheCall("toolu_0"), own: null };

describe("SUBMIT REFUSES", () => {
  type Case = NonNullable<Parameters<typeof atWork>[0]> & { readonly given?: Given; readonly says: (one: World) => Said };
  const CASES: Readonly<Record<string, Case>> = {
    "a worktree that was made for another run": {
      then: (one) => put(keptAt(one, worktreeOwner.place, { worktree: "T1-pond" }), write(worktreeOwner, {
        at: at(1), core: CORE, session: idOf("session", SESSION), call: null, override: null, run: idOf("run", "wave-2"), task: T1, agentName: null, path: treeOf(one), branch: "wt/T1-pond", base: headOf(one.project),
      })),
      says: (one) => ["no-landing-into-another-run", { worktree: treeOf(one), madeFor: "wave-2", run: "wave-1" }],
    },
    "no task, named from no worktree": { given: {}, says: () => ["landing-names-a-task-of-the-plan", { named: "", tasks: ["T1", "T2"] }] },
    "a task the plan has not": { given: { task: "T9" }, says: () => ["landing-names-a-task-of-the-plan", { named: "T9", tasks: ["T1", "T2"] }] },
    "a task nobody began": { given: { task: "T2" }, says: () => ["no-landing-of-task-not-at-work", { task: "T2", is: "pending" }] },
    "a task that was dropped": { then: (one) => keep(one, { kind: "task-dropped", task: T1, reason: "no pond", direction: null }), says: () => ["no-landing-of-task-not-at-work", { task: "T1", is: "dropped" }] },
    "the task that brings the work together, after the reviews": { step: 8, tasks: [TASK("T1", "integrate", "a.ts", { step: 8 })], says: () => ["no-landing-of-integration-task", { task: "T1" }] },
    "other work after the reviews, also where one failed whose cause another task is to mend": {
      step: 8, tasks: [TASK("T1", "build", "a.ts"), TASK("T2", "build", "d.ts")], then: (world) => keep(world, ...mendedBy(world, T2)), says: () => ["no-landing-past-the-reviewed-head", { task: "T1", step: 8 }],
    },
    "a place left open": {
      then: (one) => put(recordOfT1(one), "# T1\n\n## Open\n- fixed: the edge\n- the depth\n- ruled I-9: the width\n"),
      says: (one) => ["no-landing-with-open-places", { task: "T1", record: recordOfT1(one), open: ["the depth", "ruled I-9: the width"], unknown: ["I-9"] }],
    },
    "a fix that names its class and no planted case": {
      then: (one) => { keep(one, ...mendedBy(one, T1)); put(recordOfT1(one), "# T1\n\nclass: what leaks\n"); },
      says: (one) => ["fix-names-its-class", { task: "T1", record: recordOfT1(one), missing: ["planted"] }],
    },
    "a goal whose result the task leaves, with none": {
      head: ["goals: a deep pond · three metres (record/depth.md)"], tasks: [TASK("T1", "build", "a.ts", { artifact: "record/depth.md" })],
      says: (one) => ["goal-has-its-result", { task: "T1", goal: "a deep pond", record: join(one.project, ".bionic/docs/record/depth.md") }],
    },
    "a plan that breaks a rule": { then: (one) => edited(one, (text) => text.replace("Walk round it | T1 |", "Walk round it | T9 |")), says: (one) => ["no-landing-on-invalid-plan", { task: "T1", plan: planAt(one), broken: ["task-waits-for-what-is-there"] }] },
    "a working branch that is not there": { then: ({ project }) => { git(project, "branch", "-m", "work", "renamed"); }, says: () => ["branch-to-land-onto-is-there", { task: "T1", branch: "work" }] },
    "a working branch in two folders": {
      then: (one) => { git(one.project, "worktree", "add", "-q", "--force", treeOf(one, "second"), "work"); },
      says: (one) => ["working-branch-has-one-checkout", { branch: "work", checkouts: [one.project, treeOf(one, "second")] }],
    },
    "a protected branch": {
      then: (one) => { git(one.project, "checkout", "-q", "-B", "main"); edited(one, (text) => text.replace("working-branch: work", "working-branch: main")); },
      says: () => ["no-landing-onto-protected-branch", { branch: "main", isKnown: true }],
    },
    "a worktree on no branch": { then: (one) => { git(treeOf(one), "checkout", "-q", "--detach"); }, says: (one) => ["no-landing-from-no-branch", { worktree: treeOf(one) }] },
    "work that is in no commit": { then: (one) => put(join(treeOf(one), "new.ts"), "1\n"), says: (one) => ["no-landing-of-uncommitted-work", { worktree: treeOf(one), changed: ["new.ts"] }] },
    "a branch with no commit of its own": { files: {}, says: () => ["no-landing-of-nothing", { branch: "wt/T1-pond", onto: "work", isKnown: true }] },
    "a commit none of bionic's rules was asked about": {
      then: (one) => keep(one, { kind: "commit-not-admitted", commit: idOf("commit", headOf(treeOf(one))) }), says: (one) => ["no-landing-of-unadmitted-commit", { task: "T1", commits: [headOf(treeOf(one))] }],
    },
    "a branch that commits in bionic's folder": {
      then: (one) => { put(join(treeOf(one), ".bionic/config.yaml"), "1\n"); git(treeOf(one), "add", "-f", ".bionic/config.yaml"); git(treeOf(one), "commit", "-q", "-m", "ours"); },
      says: (one) => ["no-landing-with-state-folder", { branch: "wt/T1-pond", onto: "work", path: ".bionic/config.yaml", commit: headOf(treeOf(one)) }],
    },
  };
  for (const [what, { given = { task: "T1" }, says: said, ...setting }] of Object.entries(CASES)) {
    test(`and nothing is said ready: ${what}`, async () => {
      const one = atWork(setting);
      const before = git(one.project, "show-ref", "--heads");
      await using claude = open(one);
      expect((await call(claude, SUBMIT, given)).result).toEqual(refused(said(one)));
      expect(entriesOf(one, ...NO_LANDING)).toEqual([]);
      expect(git(one.project, "show-ref", "--heads")).toBe(before);
    }, LIMIT);
  }

  const FIXES: Readonly<Record<string, (one: World) => readonly Entry[]>> = {
    "what a failed review found": (one) => mendedBy(one, T1),
    "a failed review that a later one with no cause did not confirm, as it read none of the other fixes": (one) => {
      const read = dug(one);
      const [, commit] = dug(one, "d.ts");
      return [...readAs(one, "first", "fail", read, T1, T2), started(T2, null), { kind: "landed", task: T2, commit, how: "queue" }, ...readAs(one, "second", "flag", read)];
    },
    "a review that is recorded as passed and has a cause that is to be mended": (one) => readAs(one, "review", "pass", dug(one), T1),
    "a cause that a later review says again, as what was decided of it holds on": (one) => { const read = dug(one); return [...readAs(one, "first", "fail", read, T1), ...readAs(one, "second", "fail", read, null, null)]; },
    "a cause the task was linked to afterwards": (one) => {
      const read = readAs(one, "review", "fail", dug(one), null);
      return [...read, ...read.flatMap((entry) => (entry.kind === "review-recorded" ? [{ kind: "cause-linked", review: entry.digest, cause: 1, task: T1 } as const] : []))];
    },
  };
  for (const [what, recorded] of Object.entries(FIXES)) test(`other work after the reviews, and the fix of ${what} lands then too`, async () => {
    const one = atWork({ step: 8, tasks: [TASK("T1", "build", "a.ts"), TASK("T2", "build", "d.ts")], then: (world) => keep(world, ...recorded(world)) });
    put(recordOfT1(one), "# T1\n\nclass: what leaks\nplanted: the other edge\n");
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(headOf(one.project))));
  }, LIMIT);

  test("an instruction the agent was not shown, which the answer shows, so that the next call lands the task", async () => {
    const one = atWork({ by: DIGGER, run: [INSTRUCTION] });
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["no-landing-under-unread-instructions", { task: "T1", instructions: ["I-1: dig it deeper"] }]));
    expect(entriesOf(one, "instruction-shown", ...NO_LANDING)).toEqual([{ kind: "instruction-shown", instruction: idOf("instruction", "I-1"), agent: idOf("agent", "a1") }]);
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(headOf(one.project))));
  }, LIMIT);

  test("work that does not merge, which goes back to the task with the files, and nothing of the merge stays", async () => {
    const one = atWork({ then: ({ project }) => { committed(project, { "a.ts": "2\n" }); } });
    const { project } = one;
    const [head, ready] = [headOf(project), headOf(treeOf(one))];
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["landing-merge-is-made", { task: "T1", branch: "work", head, files: ["a.ts"], printed: "" }]));
    expect(landingsOf(one)).toEqual([{ kind: "task-ready", task: T1, commit: ready }, { kind: "landing-returned", task: T1, reason: "merge conflict: a.ts", direction: null }]);
    expect(headOf(project)).toBe(head);
    expect(existsSync(madeAt(one, head, ready))).toBe(false);
  }, LIMIT);

  test("a check while a halt stands, and where the project has none the task lands under it", async () => {
    const HALT: Entry = { kind: "halt-given", words: "hold on", direction: byTheCall("toolu_0") };
    const one = atWork({ configuration: WITH_CHECK, run: [HALT] });
    await using claude = open(one);
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    expect(result).toEqual(refused(["no-landing-check-under-a-halt", { task: "T1", words: "hold on", at: at(1) }]));
    expect(landingsOf(one)).toEqual([]);
    put(join(one.project, ".bionic/config.yaml"), "");
    await call(claude, SUBMIT, { task: "T1" });
    expect(entriesOf(one, "landed")).toMatchObject([{ commit: headOf(one.project) }]);
  }, LIMIT);

  test("a landing while the code host is behind, and after one that landed the push that is owed is named", async () => {
    const one = atWork();
    const { project } = one;
    git(project, "remote", "add", "origin", codeHost().bare);
    git(project, "push", "-q", "origin", "work");
    const there = headOf(project);
    const here = committed(project, { "c.ts": "1\n" });
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["no-landing-while-the-code-host-is-behind", { task: "T1", branch: "work", here, there, isRead: true }]));
    expect<string>(headOf(project)).toBe(here);
    expect(landingsOf(one)).toEqual([]);
    git(project, "push", "-q", "origin", "work");
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    const commit = headOf(project);
    expect(result).toEqual(did(landedWith(commit), ruleSays(["copy-at-the-code-host-is-told", { branch: "work", here: commit, there: here, command: "git push origin refs/heads/work:refs/heads/work" }])));
    expect(landingsOf(one).map(({ kind }) => kind)).toEqual(["task-ready", "landing-prepared", "landed"]);
  }, LIMIT);

  test("the code host is asked about once for a landing and a head: what let the merge be made lets it land", async () => {
    const one = await prepared();
    behind(one);
    await using claude = open(one);
    await typed(claude, one, "passed");
    const { commit } = preparedOf(one);
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    expect(result).toEqual(did(landedWith(commit), ruleSays(["copy-at-the-code-host-is-told", { branch: "work", here: commit, there: headOf(treeOf(one)), command: "git push origin refs/heads/work:refs/heads/work" }])));
  }, LIMIT);
  for (const [what, moved] of Object.entries({ "the working branch": ({ project }: World): string => project, "the task": (one: World): string => treeOf(one) })) {
    test(`and the code host is asked about again once ${what} has another commit, where the refused call writes nothing`, async () => {
      const one = await prepared();
      behind(one);
      const there = headOf(treeOf(one));
      committed(moved(one), { "c.ts": "1\n" });
      const before = landingsOf(one);
      await using claude = open(one);
      expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["no-landing-while-the-code-host-is-behind", { task: "T1", branch: "work", here: headOf(one.project), there, isRead: true }]));
      expect(landingsOf(one)).toEqual(before);
    }, LIMIT);
  }

  test("a move while tests of this turn run in the folder that has the branch, until their end is reported", async () => {
    const one = atWork({ configuration: `regression-command: ${TESTS}\n` });
    appendFileSync(keptAt(one, sessionRecord.place, { session: SESSION }), `\n${lineOf(nowish(), { kind: "turn-started", turn: 1 })}`);
    const before = headOf(one.project);
    await using claude = open(one);
    await heardOf(claude, one, TESTS);
    const own = testEntries(one, "main-checkout").at(-1);
    if (own === undefined) throw new Error("the test run was not kept");
    // One of another session and one of an earlier turn, of which nobody knows an end, hold nothing.
    for (const [call, other] of [["toolu_2", { session: idOf("session", "another") }], ["toolu_3", { at: valueOf(timestampAt(Date.now() / 1000 - 3600)) }]] as const) {
      appendFileSync(keptAt(one, testRuns.place, { worktree: "main-checkout" }), `\n${write(testRuns, { ...own, ...other, call: idOf("tool-call", call) })}`);
    }
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["no-move-under-a-test-run", { task: "T1", branch: "work", folder: one.project, running: [TESTS] }]));
    expect(headOf(one.project)).toBe(before);
    await ended(claude, one, TESTS, "failed");
    expect((await call(claude, SUBMIT, { task: "T1" })).result.text).toContain("T1 landed");
    expect(headOf(one.project)).not.toBe(before);
  }, LIMIT);

  test("a session that directs no run, which may not call it", async () => {
    const one = atWork();
    keepLines(one, [lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" })], "another");
    await using claude = inSession(one, "another");
    expect((await claude.happened("PreToolUse", `${OWN_TOOL}${SUBMIT}`, { tool_input: { task: "T1" }, tool_use_id: "toolu_1" })).reasons).toEqual([turnedAway(SUBMIT, "another-session")]);
  }, LIMIT);
});

describe("SUBMIT, ONE AFTER ANOTHER", () => {
  const WALK = { "T2-walk": { agent: "walker-T2", task: "T2" } } as const;
  /** The second task, at work too. */
  const second = (one: World): void => { keep(one, started(T2, "T2-walk")); committed(treeOf(one, "T2-walk"), { "b.ts": "1\n" }); };

  test("a task waits behind the one that was said ready before it, whatever stops that one, and lands on the head that one left", async () => {
    const one = atWork({ configuration: WITH_CHECK, entries: [SHOWN], worktrees: { ...POND, ...WALK }, then: second });
    await using claude = open(one);
    await call(claude, SUBMIT, { task: "T1" });
    behind(one);
    const { result } = await call(claude, SUBMIT, { task: "T2" });
    expect(result).toEqual(did(ruleSays(["landing-waits-its-turn", { task: "T2", behind: ["T1"] }])));
    git(one.project, "remote", "remove", "origin");
    expect(entriesOf(one, "landing-prepared")).toHaveLength(1);
    await typed(claude, one, "passed");
    const { commit } = preparedOf(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit, { queue: ["T2"] })));
    await call(claude, SUBMIT, { task: "T2" });
    expect(preparedOf(one)).toMatchObject({ task: T2, base: commit });
  }, LIMIT);

  test("with a task that is withdrawn goes the folder of its own landing, and not the one of another's", async () => {
    const one = atWork({ configuration: WITH_CHECK, entries: [SHOWN], worktrees: { ...POND, ...WALK }, then: second });
    const withdraw = (claude: ClaudeCode) => call(claude, "landing_withdraw", { task: "T1" });
    const folders = ["T1-pond", "T2-walk"].map((worktree) => madeAt(one, headOf(one.project), headOf(treeOf(one, worktree))));
    const stand = (): readonly boolean[] => folders.map(existsSync);
    await using claude = open(one);
    await call(claude, SUBMIT, { task: "T1" });
    expect(stand()).toEqual([true, false]);
    await withdraw(claude);
    await call(claude, SUBMIT, { task: "T2" });
    await call(claude, SUBMIT, { task: "T1" });
    expect(stand()).toEqual([false, true]);
    expect((await withdraw(claude)).result).toEqual(did(says({ message: "landing-withdrawn", facts: { task: "T1", queue: ["T2"], left: [], isLeftKnown: true } })));
    expect(stand()).toEqual([false, true]);
  }, LIMIT);

  test("a landing whose head moved after its check changes nothing and is decided again on the new head", async () => {
    const one = await prepared();
    const { project } = one;
    const ready = headOf(treeOf(one));
    await using claude = open(one);
    await typed(claude, one, "passed");
    const first = preparedOf(one);
    const head = committed(project, { "c.ts": "1\n" });
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    const again = preparedOf(one);
    expect(again).toMatchObject({ base: head });
    expect(again.commit).not.toBe(first.commit);
    expect(result).toEqual(did(ruleSays(["lost-landing-is-decided-again", { task: "T1", branch: "work", from: first.base }]), ruleSays(notChecked(one, "no-run", ready))));
    expect<string>(headOf(project)).toBe(head);
    expect(existsSync(madeAt(one, first.base, ready))).toBe(false);
    await typed(claude, one, "passed", { id: "toolu_again" });
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(again.commit)));
    expect(landingsOf(one).map(({ kind }) => kind)).toEqual(["task-ready", "landing-prepared", "landing-prepared", "landed"]);
  }, LIMIT);

  test("where the core ended between the move and the entry, the next call adds the entry once and says that the task landed", async () => {
    const one = await prepared();
    await using claude = open(one);
    await typed(claude, one, "passed");
    const { commit } = preparedOf(one);
    git(one.project, "merge", "-q", "--ff-only", commit);
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit)));
    await call(claude, SUBMIT, { task: "T1" });
    expect(entriesOf(one, "landed")).toEqual([{ kind: "landed", task: T1, commit, how: "queue" }]);
  }, LIMIT);

  test("work that somebody merged with git lands by that merge, in the next call on a landing", async () => {
    const one = atWork({ worktrees: { ...POND, ...WALK }, then: second });
    const { project } = one;
    git(project, "merge", "-q", "--no-ff", "-m", "by hand", "wt/T1-pond");
    const merge = headOf(project);
    await using claude = open(one);
    await call(claude, SUBMIT, { task: "T2" });
    expect(entriesOf(one, "landed")).toEqual([{ kind: "landed", task: T1, commit: merge, how: "by-hand" }, { kind: "landed", task: T2, commit: headOf(project), how: "queue" }]);
  }, LIMIT);
  test("so does work the working branch was only moved on to, which nobody could land after, and not where its worktree was taken away", async () => {
    for (const isGone of [false, true]) {
      const one = atWork({ worktrees: { ...POND, ...WALK }, then: second });
      const { project } = one;
      git(project, "merge", "-q", "--ff-only", "wt/T1-pond");
      const head = committed(project, { "c.ts": "1\n" });
      if (isGone) { git(project, "worktree", "remove", treeOf(one)); put(join(treeOf(one), "left.txt"), "1\n"); }
      await using claude = open(one);
      await call(claude, SUBMIT, { task: "T2" });
      expect(entriesOf(one, "landed")).toMatchObject([...isGone ? [] : [{ task: T1, commit: head, how: "by-hand" }], { task: T2, how: "queue" }]);
    }
  }, LIMIT);
  test("and a task that was said ready with nothing but another's work does not land by that other's merge", async () => {
    const one = atWork({ worktrees: { ...POND, ...WALK }, then: (world) => { keep(world, started(T2, "T2-walk")); } });
    const { project } = one;
    git(treeOf(one, "T2-walk"), "merge", "-q", "--ff-only", "wt/T1-pond");
    keep(one, { kind: "task-ready", task: T2, commit: idOf("commit", headOf(treeOf(one, "T2-walk"))) });
    git(project, "merge", "-q", "--no-ff", "-m", "by hand", "wt/T1-pond");
    await using claude = open(one);
    await call(claude, SUBMIT, { task: "T2" });
    expect(entriesOf(one, "landed")).toEqual([{ kind: "landed", task: T1, commit: headOf(project), how: "by-hand" }]);
  }, LIMIT);
  test("and a worktree that only took the working branch in brought nothing there, so its task stays at work", async () => {
    const one = atWork({ files: {}, worktrees: { ...POND, ...WALK }, then: second });
    const { project } = one;
    committed(project, { "c.ts": "1\n" });
    git(treeOf(one), "merge", "-q", "--ff-only", "work");
    await using claude = open(one);
    await call(claude, SUBMIT, { task: "T2" });
    expect(entriesOf(one, "landed")).toEqual([{ kind: "landed", task: T2, commit: headOf(project), how: "queue" }]);
  }, LIMIT);
});

describe("SUBMIT, WITH A SECOND OPINION", () => {
  const OPINION = ["opinion-asked", "opinion-given"] as const;
  const kindsOf = (one: World): readonly string[] => entriesOf(one, ...OPINION, ...LANDINGS).slice(1).map(({ kind }) => kind);
  const givenIn = (one: World) => entriesOf(one, "opinion-given").map((entry) => (entry.kind === "opinion-given" ? [entry.result, entry.reason, entry.stands] : []));
  const codeAt = ({ project }: World, commit: string) => ({ project, commit: idOf("commit", commit) });
  const LEAKS = "A simpler design would do.";
  const told = ruleSays(["objection-is-told-once-it-landed", { task: "T1", reason: LEAKS }]);
  /** The entries from a landing on: its own, and of one that an objection stands against what says so. */
  const landedIn = (one: World) => entriesOf(one, "landed", "landing-objected-to");
  const overObjection = (one: World, how: "queue" | "by-hand" = "queue", commit = idOf("commit", headOf(one.project))): readonly Entry[] => {
    const opinion = entriesOf(one, "opinion-given").map((entry) => (entry.kind === "opinion-given" ? entry.opinion : null))[0] ?? idOf("opinion", "none");
    return [{ kind: "landed", task: T1, commit, how }, { kind: "landing-objected-to", task: T1, commit, opinion }];
  };

  test("before a change lands a fresh model is asked about it, with what its commits say and its lines, in a folder that holds it, and both are in the record", async () => {
    const one = atWork();
    const { project } = one;
    const [base, ready, model] = [headOf(project), headOf(treeOf(one)), modelStandIn(AGREES)];
    await using claude = open(one, model);
    const { id, result } = await call(claude, SUBMIT, { task: "T1" });
    const commit = headOf(project);
    expect(result).toEqual(did(landedWith(commit)));
    const change = { raw: `a change\n\n${git(project, "diff", base, commit)}\n` };
    const [asked] = model.asked();
    expect([model.asked().length, asked?.holds.toSorted()]).toEqual([1, [".git", ".gitignore", "a.ts"]]);
    expect(asked?.question).toBe(questionInWords({ of: "change", change, code: codeAt(one, commit) }, () => "").raw);
    expect(entriesOf(one, ...OPINION)).toEqual([
      { kind: "opinion-asked", opinion: idOf("opinion", id), question: "change", documents: [digestOf(ready)] }, { kind: "opinion-given", opinion: idOf("opinion", id), result: "agrees", reason: "", stands: null, file: null },
    ]);
    expect(kindsOf(one)).toEqual(["task-ready", "landing-prepared", ...OPINION, "landed"]);
    expect(landedIn(one)).toHaveLength(1);
    expect(readdirSync(join(project, ".worktrees"))).toEqual(["T1-pond"]);
  }, LIMIT);

  test("an objection that names no code that stands does not hold the change up, is told once it landed, and is an action owed from then on", async () => {
    const one = atWork();
    await using claude = open(one, modelStandIn(objecting(LEAKS)));
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    expect(result).toEqual(did(told, landedWith(headOf(one.project))));
    expect([givenIn(one), landedIn(one)]).toEqual([[["objects", LEAKS, null]], overObjection(one)]);
    expect((await call(claude, "session_pending")).result.text).toContain(ruleSays(["objection-to-a-landing-is-answered", { task: "T1", commit: headOf(one.project), reason: LEAKS, dropped: "" }]));
    await call(claude, SUBMIT, { task: "T1" });
    expect(landedIn(one)).toHaveLength(2);
  }, LIMIT);

  /** A landing with an objection that waits for its check, whose check passed and whose branch moved with no entry of it. */
  const movedAlone = async (): Promise<{ readonly one: World; readonly claude: ClaudeCode; readonly commit: Commit }> => {
    const one = atWork({ configuration: WITH_CHECK, entries: [SHOWN] });
    const claude = open(one, modelStandIn(objecting(LEAKS)));
    await call(claude, SUBMIT, { task: "T1" });
    await typed(claude, one, "passed");
    const { commit } = preparedOf(one);
    git(one.project, "merge", "-q", "--ff-only", commit);
    await claude.endCore();
    return { one, claude, commit };
  };
  test("where the core ended before the landing had its entry, the next call adds both, and tells the objection with the landing", async () => {
    const { one, claude, commit } = await movedAlone();
    await using _ = claude;
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(told, landedWith(commit)));
    expect(landedIn(one)).toEqual(overObjection(one));
  }, LIMIT);
  test("where it ended between the two entries, the next call on a landing adds the second, once, and for the commit that landed", async () => {
    const { one, claude, commit } = await movedAlone();
    await using _ = claude;
    keep(one, { kind: "landed", task: T1, commit, how: "queue" });
    committed(one.project, { "c.ts": "1\n" });
    for (const _again of [1, 2]) {
      await call(claude, SUBMIT, { task: "T1" });
      expect(landedIn(one)).toEqual(overObjection(one, "queue", commit));
    }
  }, LIMIT);
  test("work somebody merged with git over an objection leaves the same two entries", async () => {
    const one = atWork({ configuration: WITH_CHECK, entries: [SHOWN] });
    await using claude = open(one, modelStandIn(objecting(LEAKS)));
    await call(claude, SUBMIT, { task: "T1" });
    git(one.project, "merge", "-q", "--no-ff", "-m", "by hand", "wt/T1-pond");
    await call(claude, SUBMIT, { task: "T1" });
    expect(landedIn(one)).toEqual(overObjection(one, "by-hand"));
  }, LIMIT);

  test("one that names code that stands gives the task back, nobody is asked again about the same commit, and the principal may let it through", async () => {
    const one = atWork();
    const [before, model] = [headOf(one.project), modelStandIn(objecting(LEAKS, "src/well.ts:12"))];
    await using claude = open(one, model);
    const words = refused(["change-is-not-of-what-stands-already", { task: "T1", stands: "src/well.ts:12", reason: LEAKS }]);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(words);
    expect(entriesOf(one, "landing-returned")).toEqual([{ kind: "landing-returned", task: T1, reason: "code stands already", direction: null }]);
    expect([headOf(one.project), givenIn(one)]).toEqual([before, [["objects", LEAKS, "src/well.ts:12"]]]);

    await claude.endCore();
    const { result } = await claude.call(`${OWN_TOOL}${SUBMIT}`, { task: "T1" });
    expect(offered([result.text, result.failed]).rule).toBe("change-is-not-of-what-stands-already");
    const key = /override_request, key (\S+)\.$/.exec(result.text)?.[1] ?? "";
    expect((await call(claude, "override_request", { key })).result.failed).toBe(false);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(told, landedWith(headOf(one.project))));
    expect([model.asked().length, landedIn(one)]).toEqual([1, overObjection(one)]);
  }, LIMIT);

  test("it is asked once for the commit that is said ready: not again once its check passed, nor on a head that moved meanwhile, and again once the task has another commit", async () => {
    const [one, model] = [atWork({ configuration: WITH_CHECK, entries: [SHOWN] }), modelStandIn(AGREES)];
    await using claude = open(one, model);
    await call(claude, SUBMIT, { task: "T1" });
    expect(kindsOf(one)).toEqual(["task-ready", "landing-prepared", ...OPINION]);
    await typed(claude, one, "passed");
    committed(one.project, { "c.ts": "1\n" });
    await call(claude, SUBMIT, { task: "T1" });
    expect(model.asked()).toHaveLength(1);
    committed(treeOf(one), { "d.ts": "1\n" });
    await call(claude, SUBMIT, { task: "T1" });
    expect(model.asked()).toHaveLength(2);
    expect(entriesOf(one, "landed")).toEqual([]);
  }, LIMIT);

  test("where no answer comes the change lands, and that none came is told", async () => {
    const one = atWork();
    await using claude = open(one, { bin: "/nowhere" });
    const reason = "no program named claude is on the path.";
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(ruleSays(["no-opinion-was-given", { of: "change", reason }]), landedWith(headOf(one.project))));
    expect([givenIn(one), landedIn(one).length]).toEqual([[["no-answer", reason, null]], 1]);
  }, LIMIT);

  test("a change that writes documents alone is asked about by nobody, and one that writes one line of code beside them is", async () => {
    for (const [files, times] of [[{ "docs/a.md": "# A\n", "README.md": "# B\n" }, 0], [{ "docs/a.md": "# A\n", "a.ts": "1\n" }, 1]] as const) {
      const [one, model] = [atWork({ files }), modelStandIn(AGREES)];
      await using claude = open(one, model);
      expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(headOf(one.project))));
      expect([model.asked().length, entriesOf(one, ...OPINION).length]).toEqual([times, 2 * times]);
    }
  }, LIMIT);

  test("the work that lands by hand is asked about too", async () => {
    const one = atWork();
    await using claude = open(one, modelStandIn(objecting(LEAKS)));
    const { result } = await call(claude, "landing_manual", { path: ".worktrees/T1-pond", why: "its agent is gone" });
    expect(result).toEqual(did(told, landedWith(headOf(one.project), { how: "by-hand" })));
    expect(landedIn(one)).toEqual(overObjection(one, "by-hand"));
  }, LIMIT);
});

describe("SUBMIT, WHERE A MERGE STOPS ON GENERATED FILES", () => {
  const MAKE = "sh make.sh";
  const endsOf = (one: World) => [headOf(one.project), headOf(treeOf(one))] as const;
  /** A task and the working branch that both changed the list a command makes. */
  const bothChanged = (): World => atWork({ configuration: `generated list.txt: ${MAKE}\n`, files: { "a.ts": "1\n", "list.txt": "a\n" }, then: ({ project }) => { committed(project, { "list.txt": "c\n" }); } });
  /** The first call, whose merge stops there, with the folder it is left in. */
  async function stopped(claude: ClaudeCode, one: World): Promise<string> {
    const folder = madeAt(one, ...endsOf(one));
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    expect(result).toEqual(did(ruleSays(["generated-files-are-to-be-made-again", { task: "T1", branch: "work", folder, files: ["list.txt"], commands: [MAKE] }])));
    return folder;
  }

  test("the files are named with their commands, and the second call finishes the merge where they alone were made again", async () => {
    const one = bothChanged();
    const ends = endsOf(one);
    await using claude = open(one);
    const folder = await stopped(claude, one);
    expect(landingsOf(one).map(({ kind }) => kind)).toEqual(["task-ready"]);
    put(join(folder, "list.txt"), "a\nc\n");
    await claude.endCore();
    const { result } = await call(claude, SUBMIT, { task: "T1" });
    expect(result).toEqual(did(landedWith(headOf(one.project))));
    expect(git(one.project, "log", "-1", "--format=%P")).toBe(ends.join(" "));
    expect(readFileSync(join(one.project, "list.txt"), "utf8")).toBe("a\nc\n");
  }, LIMIT);

  test("a task that is withdrawn there takes the merge that waits with it", async () => {
    const one = bothChanged();
    await using claude = open(one);
    const folder = await stopped(claude, one);
    expect((await call(claude, "landing_withdraw", { task: "T1" })).result).toEqual(did(says({ message: "landing-withdrawn", facts: { task: "T1", queue: [], left: [], isLeftKnown: true } })));
    expect(existsSync(folder)).toBe(false);
  }, LIMIT);

  const LEFT: Readonly<Record<string, { readonly leaves: (folder: string) => void; readonly says: (folder: string) => Said }>> = {
    "a file that was there and is changed": { leaves: (folder) => { put(join(folder, "list.txt"), "a\nc\n"); put(join(folder, "a.ts"), "2\n"); }, says: (folder) => ["merge-changes-only-generated-files", { task: "T1", folder, others: ["a.ts"], isKnown: true }] },
    "a new file": { leaves: (folder) => { put(join(folder, "list.txt"), "a\nc\n"); put(join(folder, "more.txt"), "2\n"); }, says: (folder) => ["merge-changes-only-generated-files", { task: "T1", folder, others: ["more.txt"], isKnown: true }] },
    "a generated file that is gone": { leaves: (folder) => { unlinkSync(join(folder, "list.txt")); }, says: (folder) => ["generated-file-is-made-again", { task: "T1", folder, missing: ["list.txt"], marked: [], commands: [MAKE] }] },
    "a generated file with the marks in it still": { leaves: () => undefined, says: (folder) => ["generated-file-is-made-again", { task: "T1", folder, missing: [], marked: ["list.txt"], commands: [MAKE] }] },
  };
  for (const [what, { leaves, says: said }] of Object.entries(LEFT)) {
    test(`the merge waits on, with the file named: ${what}`, async () => {
      const one = bothChanged();
      const [head] = endsOf(one);
      await using claude = open(one);
      const folder = await stopped(claude, one);
      leaves(folder);
      expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(said(folder)));
      expect(headOf(one.project)).toBe(head);
      expect(landingsOf(one).map(({ kind }) => kind)).toEqual(["task-ready"]);
    }, LIMIT);
  }
});

describe("SUBMIT, WHERE THE PROJECT HAS A RELEASE CHECK", () => {
  const CHECKED = { configuration: `release-check: sh tests/check.sh\n${WITH_CHECK}`, entries: [SHOWN] } as const;
  /** The check's own file is on the working branch since the task was begun. */
  const WITH_ITS_FILE = { ...CHECKED, then: ({ project }: World) => { committed(project, { "tests/check.sh": "exit 0\n" }); } } as const;
  /** The command a tool named last, which is the last line it printed. */
  const namedIn = ({ result: { text } }: Called): string => text.split("\n").at(-1) ?? "";
  const copyOf = (one: World, commit: string): string => join(one.project, ".worktrees", `checks-${commit}`);

  test("it is a part of the landing's check, over the change that lands, and is read from the commit the release is counted from", async () => {
    const one = atWork(CHECKED);
    const [base, ready] = [headOf(one.project), headOf(treeOf(one))];
    await using claude = open(one);
    const command = namedIn(await call(claude, SUBMIT, { task: "T1" }));
    const { commit } = preparedOf(one);
    for (const part of [`BIONIC_CHECK_BASE=${base} `, `BIONIC_CHECK_HEAD=${commit} `, `BIONIC_CHECK_TREE=${madeAt(one, base, ready)} `, `cd ${copyOf(one, base)} `, "sh tests/check.sh"]) expect(command).toContain(part);
    expect(command.endsWith(` && ${commandOn(base, commit)}`)).toBe(true);
    expect(headOf(copyOf(one, base))).toBe(base);
    await typed(claude, one, "passed", { command });
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit)));
  }, LIMIT);

  test("once another commit was named for the checks it is read from that one, and a check typed as it was before is none", async () => {
    const one = atWork(WITH_ITS_FILE);
    const head = headOf(one.project);
    await using claude = open(one);
    const before = namedIn(await call(claude, SUBMIT, { task: "T1" }));
    await typed(claude, one, "passed", { command: before });
    await call(claude, "landing_set-check", { commit: head });
    const again = await call(claude, SUBMIT, { task: "T1" });
    const command = namedIn(again);
    expect([again.result.failed, command === before, command.includes(`cd ${copyOf(one, head)} `)]).toEqual([false, false, true]);
    expect(entriesOf(one, "landed")).toEqual([]);
    await typed(claude, one, "passed", { command, id: "toolu_again" });
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(preparedOf(one).commit)));
  }, LIMIT);

  test("a check that changed a file in the folder it is read from counts for nothing until the file is put back, and what it only leaves there is no change", async () => {
    const one = atWork(WITH_ITS_FILE);
    await using claude = open(one);
    await call(claude, "landing_set-check");
    const command = namedIn(await call(claude, SUBMIT, { task: "T1" }));
    const { commit, base } = preparedOf(one);
    const folder = copyOf(one, base);
    await typed(claude, one, "passed", { command });
    put(join(folder, "tests/left.txt"), "1\n");
    put(join(folder, "tests/check.sh"), "exit 1\n");
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["release-check-leaves-its-copy", { folder, moved: false, changed: ["tests/check.sh"] }]));
    expect<string>(headOf(one.project)).toBe(base);
    git(folder, "checkout", "-q", "--", "tests/check.sh");
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(commit)));
  }, LIMIT);
});

describe("SUBMIT A RECORD", () => {
  const POND_PAGE = "record/pond.md";
  const pageOf = ({ project }: World, name = POND_PAGE): string => join(project, ".bionic/docs", name);
  /** A run whose first task leaves a record alone, which is there. */
  function ofARecord(kind: string, { page = POND_PAGE, artifact = page, files = "-", ...setting }: Setting & { readonly page?: string; readonly artifact?: string; readonly files?: string } = {}): World {
    const one = worldOf({ configuration: "", tasks: [TASK("T1", kind, files, { artifact, step: setting.step ?? 4 })], ...setting });
    put(pageOf(one, page), "# What was seen\n");
    return one;
  }
  const landedAt = (one: World, record = POND_PAGE) => {
    const commit = headOf(one.project);
    return { answer: did(says({ message: "landing-recorded", facts: { task: "T1", record, branch: "work", commit } })), entry: { kind: "landed", task: T1, commit, how: "queue" } as const };
  };

  test("a task that leaves a record lands at the head, with no agent started and nothing merged, and does so once", async () => {
    const one = ofARecord("doc");
    const { answer, entry } = landedAt(one);
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(answer);
    await claude.endCore();
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["no-landing-of-task-not-at-work", { task: "T1", is: "landed" }]));
    expect(entriesOf(one, ...NO_LANDING)).toEqual([entry]);
  }, LIMIT);

  const review = (one: World, question: string, more: Partial<Extract<Entry, { kind: "review-recorded" }>> = {}): Entry =>
    ({ kind: "review-recorded", question, commit: headOf(one.project), reviewer: null, file: pageOf(one), digest: digestOf(new Uint8Array(readFileSync(pageOf(one)))), result: "pass", ...more });
  const walk = (one: World): Entry => ({ kind: "walk-recorded", criteria: [], environments: ["macOS"], commit: headOf(one.project), passed: true, file: pageOf(one) });
  type Case = { readonly kind: string; readonly says: (one: World) => Said; /** What lets it land after all. */ readonly then?: (one: World) => void } & NonNullable<Parameters<typeof ofARecord>[1]>;
  const CASES: Readonly<Record<string, Case>> = {
    "a task whose files are code and that was begun in no worktree": { kind: "doc", files: "a.ts", run: [started(T1, null)], says: () => ["record-task-has-no-worktree", { task: "T1", worktree: "" }] },
    "two records and none of them named": { kind: "doc", artifact: "-", files: "record/a.md, record/b.md", says: () => ["task-names-its-one-record", { task: "T1", records: ["record/a.md", "record/b.md"] }] },
    "a record that is not there": { kind: "doc", artifact: "record/other.md", says: (one) => ["evidence-file-is-there", { file: pageOf(one, "record/other.md") }], then: (one) => put(pageOf(one, "record/other.md"), "here\n") },
    "a record in no record folder": { kind: "doc", page: "specs/pond.md", says: (one) => ["evidence-file-stands-in-a-record-folder", { file: pageOf(one, "specs/pond.md"), recordFolders: join(one.project, ".bionic/docs/record") }] },
    "a review that was not recorded": { kind: "review", says: () => ["review-task-has-its-review", { task: "T1", record: POND_PAGE }], then: (one) => keep(one, review(one, "evidence")) },
    "a walk that was not recorded": { kind: "walk", says: () => ["walk-task-has-its-walk", { task: "T1", record: POND_PAGE, isRecorded: false }], then: (one) => keep(one, walk(one)) },
    "a check of the whole with no full test run at the head": {
      kind: "test", configuration: `regression-command: ${TESTS}\n`, entries: [SHOWN], says: ({ project }) => ["test-task-waits-for-a-full-test-run", { task: "T1", head: headOf(project) }],
    },
    "the work brought together while the release's entry leaves out a review": {
      kind: "integrate", head: ["release: 1.2.0"], then: (one) => { committed(one.project, { "CHANGELOG.md": "# Changes\n\n## 1.2.0 — a pond\n\n### The reviews\n\n- evidence passed\n\n## 1.1.0 — a hole\n" }); },
      says: () => ["integration-task-waits-for-the-reviews", { task: "T1", release: "1.2.0", branch: "work", missing: 1 }],
    },
  };
  for (const [what, { kind, says: said, then, ...setting }] of Object.entries(CASES)) {
    test(`refused, and nothing is recorded: ${what}`, async () => {
      const one = ofARecord(kind, setting);
      if (kind === "integrate") { committed(one.project, { "CHANGELOG.md": "# Changes\n\n## 1.2.0 — a pond\n\n- It is deep.\n\n## 1.1.0 — a hole\n\n### The reviews\n\n- evidence passed\n" }); keep(one, review(one, "evidence")); }
      await using claude = open(one);
      expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(said(one)));
      expect(entriesOf(one, ...NO_LANDING)).toEqual([]);
      if (kind === "test") { await heardOf(claude, one, TESTS); await ended(claude, one, TESTS, "passed"); } else if (then === undefined) return;
      then?.(one);
      const { answer, entry } = landedAt(one, setting.artifact ?? setting.page);
      expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(answer);
      expect(entriesOf(one, ...NO_LANDING)).toEqual([entry]);
    }, LIMIT);
  }

  test("a walk that was recorded lands once a criterion of the run stands as shown", async () => {
    const one = ofARecord("walk", { tasks: [
      TASK("T1", "walk", "-", { artifact: POND_PAGE }), "", "## Test design", "", "| requirement | approach | criterion | test-type | test | fails-when | task |", "| --- | --- | --- | --- | --- | --- | --- |",
      "| REQ-1 | fill it | AC-1.1 | live | the pond is full | it leaks | T1 |",
    ] });
    const recorded = { kind: "walk-recorded", environments: ["macOS"], commit: headOf(one.project), passed: true, file: pageOf(one) } as const;
    keep(one, { ...recorded, criteria: [] });
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["walk-task-has-its-walk", { task: "T1", record: POND_PAGE, isRecorded: true }]));
    keep(one, { ...recorded, criteria: ["AC-1.1"] });
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(landedAt(one).answer);
  }, LIMIT);

  test("where the plan names no artifact, the record is the one among its files, and neither its progress, the judgment calls nor a log are one", async () => {
    const one = ofARecord("doc", { artifact: "-", files: `record/T1.progress.md, ${POND_PAGE}, record/assumptions.md, record/T1-tests.log` });
    const { answer, entry } = landedAt(one);
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(answer);
    expect(entriesOf(one, ...NO_LANDING)).toEqual([entry]);
  }, LIMIT);

  test("a review at the step of the reviews lands once every question it is dealt is answered for the head, and a link is no record", async () => {
    const one = ofARecord("review", { step: 6 });
    const { project } = one;
    const base = headOf(project);
    const head = idOf("commit", committed(project, { "c.ts": "1\n" }));
    await using claude = open(one);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(refused(["review-task-covers-the-head", { task: "T1", head, questions: ["evidence", "adversarial", "structure"] }]));
    for (const question of ["adversarial", "structure", "evidence"] as const) {
      put(pageOf(one), `reviewed: ${base}..${head}\nquestion: ${question}\nresult: pass\nscope: whole\ncauses: 0\n`);
      const file = pageOf(one, `record/${question}.md`);
      put(file, readFileSync(pageOf(one), "utf8"));
      keep(one, review(one, question, question === "evidence" ? {} : { file }));
    }
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(landedAt(one).answer);

    const linked = ofARecord("doc", { artifact: "record/link.md" });
    symlinkSync(pageOf(linked), pageOf(linked, "record/link.md"));
    await using other = open(linked);
    expect((await call(other, SUBMIT, { task: "T1" })).result).toEqual(refused(["evidence-file-is-no-link", { file: pageOf(linked, "record/link.md") }]));
  }, LIMIT);
});

describe("MANUAL", () => {
  const MANUAL = "landing_manual";
  const PATH = ".worktrees/T1-pond";
  const WHY = "its agent is gone";
  const ofLanding = (one: World) => entriesOf(one, ...LANDINGS, "manual-action").slice(1);

  test("the work of a worktree lands with the reason beside it, also past what only its agent can answer and past a commit no rule was asked about, and asked again it has landed", async () => {
    const one = atWork({ by: DIGGER, run: [INSTRUCTION] });
    put(recordOfT1(one), "# T1\n\n## Open\n- the depth\n");
    const { project } = one;
    const [base, ready] = [headOf(project), headOf(treeOf(one))];
    keep(one, { kind: "commit-not-admitted", commit: idOf("commit", ready) });
    await using claude = open(one);
    const { result } = await call(claude, MANUAL, { path: PATH, why: WHY });
    const commit = headOf(project);
    expect(result).toEqual(did(landedWith(commit, { how: "by-hand" })));
    expect(git(project, "log", "-1", "--format=%P")).toBe(`${base} ${ready}`);
    expect(ofLanding(one)).toEqual([
      { kind: "task-ready", task: T1, commit: ready }, { kind: "landing-prepared", task: T1, commit, base, how: "by-hand" }, { kind: "landed", task: T1, commit, how: "by-hand" },
      { kind: "manual-action", action: "land T1", reason: WHY, direction: null },
    ]);
    await claude.endCore();
    expect((await call(claude, MANUAL, { path: PATH, why: WHY })).result).toEqual(refused(["no-landing-of-task-not-at-work", { task: "T1", is: "landed" }]));
  }, LIMIT);

  test("on the principal's word it is kept as theirs, a task nobody began is begun by it, and the tests that are named stand in the reason", async () => {
    const one = worldOf({ configuration: "", worktrees: POND });
    const commit = committed(treeOf(one), { "a.ts": "1\n" });
    await using claude = open(one);
    const { id } = await call(claude, MANUAL, { path: treeOf(one), why: WHY, byPrincipal: true, tests: ["a.test.ts"], greenAt: commit.slice(0, 10), log: "out.log" });
    const [begun, , , landed, action] = entriesOf(one, ...LANDINGS, "manual-action");
    expect([begun, landed, action]).toMatchObject([
      started(T1, "T1-pond"), { kind: "landed", how: "by-hand", commit: headOf(one.project) }, { kind: "manual-action", reason: `${WHY} (a.test.ts, ${commit.slice(0, 10)}, out.log)`, direction: byTheCall(id) },
    ]);
  }, LIMIT);

  test("it waits for its check as any landing does, and for no task that was ready before it", async () => {
    const one = atWork({ configuration: WITH_CHECK, entries: [SHOWN], worktrees: { ...POND, "T2-walk": { agent: "walker-T2", task: "T2" } } });
    keep(one, started(T2, "T2-walk"), { kind: "task-ready", task: T2, commit: idOf("commit", committed(treeOf(one, "T2-walk"), { "b.ts": "1\n" })) });
    await using claude = open(one);
    behind(one);
    const kept = landingsOf(one);
    const held = await call(claude, MANUAL, { path: PATH, why: WHY });
    expect(held.result).toEqual(refused(["no-landing-while-the-code-host-is-behind", { task: "T1", branch: "work", here: headOf(one.project), there: headOf(treeOf(one)), isRead: true }]));
    expect(landingsOf(one)).toEqual(kept);
    git(one.project, "remote", "remove", "origin");
    const { result } = await call(claude, MANUAL, { path: PATH, why: WHY });
    expect(result).toEqual(did(ruleSays(notChecked(one, "no-run", headOf(treeOf(one))))));
    expect(entriesOf(one, "manual-action")).toEqual([]);
    await typed(claude, one, "passed");
    const { commit } = preparedOf(one);
    expect((await call(claude, MANUAL, { path: PATH, why: WHY })).result).toEqual(did(landedWith(commit, { how: "by-hand", queue: ["T2"] })));
    expect(entriesOf(one, "manual-action")).toHaveLength(1);
  }, LIMIT);
  test("a landing that the queue made and that is finished by hand is recorded as one by hand, and its check counts on", async () => {
    const one = await prepared();
    await using claude = open(one);
    await typed(claude, one, "passed");
    const { commit } = preparedOf(one);
    expect((await call(claude, MANUAL, { path: PATH, why: WHY })).result).toEqual(did(landedWith(commit, { how: "by-hand" })));
    expect(entriesOf(one, "landed")).toEqual([{ kind: "landed", task: T1, commit, how: "by-hand" }]);
    expect(entriesOf(one, "manual-action")).toHaveLength(1);
  }, LIMIT);

  const OWNER = { at: at(1), core: CORE, session: idOf("session", SESSION), call: null, override: null, run: idOf("run", "wave-1"), task: T1, agentName: null, branch: "wt/T1-pond" } as const;
  const madeFor = (one: World, more: { readonly run?: typeof OWNER.run; readonly task?: null; readonly path?: string }): void => put(keptAt(one, worktreeOwner.place, { worktree: "T1-pond" }), write(worktreeOwner, { ...OWNER, path: treeOf(one), base: headOf(one.project), ...more }));
  const CASES: Readonly<Record<string, NonNullable<Parameters<typeof atWork>[0]> & { readonly given?: Given; readonly says: (one: World) => Said }>> = {
    "the main checkout": { given: { path: "." }, says: () => ["no-change-to-what-is-no-worktree", { given: ".", found: "no-worktree" }] },
    "a folder there is not": { given: { path: ".worktrees/none" }, says: () => ["no-change-to-what-is-no-worktree", { given: ".worktrees/none", found: "nothing" }] },
    "a worktree of another run": { then: (one) => madeFor(one, { run: idOf("run", "wave-2") }), says: (one) => ["no-landing-into-another-run", { worktree: treeOf(one), madeFor: "wave-2", run: "wave-1" }] },
    "a worktree whose record is of another place": { then: (one) => madeFor(one, { path: join(one.project, ".worktrees/elsewhere") }), says: () => ["no-change-to-what-is-no-worktree", { given: PATH, found: "no-worktree" }] },
    "a worktree that was made for no task": { then: (one) => madeFor(one, { task: null }), says: () => ["landing-names-a-task-of-the-plan", { named: "", tasks: ["T1", "T2"] }] },
    "a hyphen for a reason": { given: { why: "-" }, says: () => ["manual-action-says-why", { missing: "reason", action: "land T1" }] },
    "a task that was dropped": { then: (one) => keep(one, { kind: "task-dropped", task: T1, reason: "no pond", direction: null }), says: () => ["no-landing-of-task-not-at-work", { task: "T1", is: "dropped" }] },
    "tests that passed at a commit of another branch": {
      then: ({ project }) => { committed(project, { "c.ts": "1\n" }); }, given: { tests: ["a.test.ts"], greenAt: "work", log: "out.log" },
      says: () => ["tests-named-by-hand-passed-in-the-work", { task: "T1", branch: "wt/T1-pond", passedAt: "work", isThere: true }],
    },
    "tests that passed at no commit": { given: { tests: ["a.test.ts"], greenAt: "nowhere", log: "out.log" }, says: () => ["tests-named-by-hand-passed-in-the-work", { task: "T1", branch: "wt/T1-pond", passedAt: "nowhere", isThere: false }] },
    "work that is in no commit": { then: (one) => put(join(treeOf(one), "new.ts"), "1\n"), says: (one) => ["no-landing-of-uncommitted-work", { worktree: treeOf(one), changed: ["new.ts"] }] },
  };
  for (const [what, { given, says: said, ...setting }] of Object.entries(CASES)) {
    test(`refused, and nothing is recorded: ${what}`, async () => {
      const one = atWork(setting);
      await using claude = open(one);
      expect((await call(claude, MANUAL, { path: PATH, why: WHY, ...given })).result).toEqual(refused(said(one)));
      expect(entriesOf(one, ...NO_LANDING, "manual-action")).toEqual([]);
    }, LIMIT);
  }

  test("no agent may call it", async () => {
    const one = worldOf({ by: DIGGER });
    await using claude = open(one);
    expect(await asDigger(claude, MANUAL, { path: PATH, why: WHY }, "toolu_1")).toEqual([turnedAway(MANUAL, "agent")]);
  }, LIMIT);
});

describe("WHAT GIT DOES NOT SAY", () => {
  const kept = ({ project }: World): void => { git(project, "config", "core.editor", "an-editor"); };

  test("that a commit is no landing's merge, or is gone, is an answer, and that git could not be asked is none", async () => {
    const one = worldOf({ noRun: true });
    const { project } = one;
    const base = headOf(project);
    const commit = idOf("commit", committed(project, { "a.ts": "1\n" }));
    git(project, "checkout", "-q", "-b", "side", base);
    const joins = idOf("commit", committed(project, { "b.ts": "1\n" }));
    git(project, "checkout", "-q", "work");
    git(project, "merge", "-q", "--no-ff", "-m", "both", "side");
    const merge = headOf(project);
    expect(await joinedBy(project, { commit: merge, base: commit })).toEqual({ ok: true, value: joins });
    expect(await joinedBy(project, { commit, base })).toEqual({ ok: true, value: null });
    expect(await joinedBy(project, { commit: idOf("commit", "f".repeat(40)), base })).toEqual({ ok: true, value: null });
    expect(await clearLandings(project, [joins], null)).toEqual([]);
    kept(one);
    expect(await joinedBy(project, { commit: merge, base: commit })).toMatchObject({ ok: false });
    expect(await clearLandings(project, [joins], null)).toBe(null);
  }, LIMIT);

  test("a configuration that nobody can read is none without a check: nothing lands by it, and the same call goes on once it can be read", async () => {
    const one = atWork({ configuration: WITH_CHECK, entries: [SHOWN] });
    const [settings, head] = [join(one.project, ".bionic/config.yaml"), headOf(one.project)];
    await using claude = open(one);
    chmodSync(settings, 0);
    const unread = { failed: true, text: says({ message: "landing-configuration-not-read", facts: { file: settings } }) };
    for (const [tool, given] of [[SUBMIT, { task: "T1" }], ["landing_manual", { path: ".worktrees/T1-pond", why: "its agent is gone" }], ["landing_set-check", {}]] as const) expect([tool, (await call(claude, tool, given)).result]).toEqual([tool, unread]);
    expect([headOf(one.project), landingsOf(one)]).toEqual([head, []]);
    chmodSync(settings, 0o644);
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(ruleSays(notChecked(one, "no-run", headOf(treeOf(one))))));
  }, LIMIT);

  test("a landing that passed its check is neither lost nor landed while git cannot be asked, and lands by the same call after", async () => {
    const one = await prepared();
    await using claude = open(one);
    await typed(claude, one, "passed");
    const before = landingsOf(one);
    kept(one);
    for (const [tool, given] of [[SUBMIT, { task: "T1" }], ["landing_withdraw", { task: "T1" }], ["landing_manual", { path: ".worktrees/T1-pond", why: "its agent is gone" }]] as const) {
      const { failed, text } = (await call(claude, tool, given)).result;
      expect([tool, failed, /^bionic: nothing was landed or changed, because .*core\.editor in /.test(text)]).toEqual([tool, true, true]);
    }
    expect(landingsOf(one)).toEqual(before);
    git(one.project, "config", "--unset", "core.editor");
    expect((await call(claude, SUBMIT, { task: "T1" })).result).toEqual(did(landedWith(preparedOf(one).commit)));
  }, LIMIT);
});
