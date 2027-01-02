// The tools on a session, each from end to end: a call that does its job with the entries it wrote read back, a call each of its rules
// refuses, a call by one who may not make it, and the same call answered the same by a core that was started again. Each goes through the
// stub to the plugin as it ships, with real git under it where the tool reads a run as it stands.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, readFileSync, renameSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import type { ProcessIdentity, SessionId } from "../../payload/ts/core/ids.ts";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import { factsOf } from "../../payload/ts/domain/monitor/news-and-actions.ts";
import { clearFolder } from "../../payload/ts/formats/change.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { TASK_COLUMNS } from "../../payload/ts/formats/documents/tasks-table.ts";
import { liveSession } from "../../payload/ts/formats/home-store/live-session.ts";
import { turnRequest } from "../../payload/ts/formats/home-store/turn-request.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { apply } from "../../payload/ts/operations/apply.ts";
import type { Called } from "../../payload/ts/operations/caller.ts";
import { noAsker } from "../../payload/ts/operations/opinions.ts";
import { cleanUp } from "../../payload/ts/operations/tools/session.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { ownIdentity } from "../../payload/ts/system/processes.ts";
import { deadlineIn } from "../../payload/ts/system/signals.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, storeOf, type World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { git } from "../support/host.ts";
import { harnessFile, keepHarness, keepProcesses, processesAt, processesOf, startsOf } from "../support/live-session.ts";
import { directedBy } from "../support/recorded-run.ts";
import { keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { beginRun, keepInRun, keepWorktree, planAt, put, repositoryWorld, RUN, runEntriesOf } from "../support/run-on-disk.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { type Answer, answer, call, done, expectOnlyTheOrchestrator, message, not, ruled, twice } from "../support/tool-answers.ts";
import { ALONE, before, inSession, OF_PAYMENTS, OF_REFUNDS, PAYMENTS, REFUNDS, twoRuns } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

/** Milliseconds for one test: a case starts git some dozens of times. */
const LIMIT = 60_000;
const MINUTE = 60;
const ago = (seconds: number): Timestamp => valueOf(timestampAt(Date.now() / 1000 - seconds));

// ---- the sessions of a run

describe("session list", () => {
  const moved: RunEntry["entry"] = directedBy(ALONE, OF_PAYMENTS);
  const line = (of: string, since: Timestamp, directs: boolean): string => message("session-of-run", { run: PAYMENTS, session: of, since, directs });

  test("it gives each session that took up the run once, by its first time, and says which directs it, also after the core was started again", async () => {
    const { where } = twoRuns([[at(60), moved], [at(90), directedBy(OF_REFUNDS, OF_PAYMENTS)], [at(120), directedBy(OF_PAYMENTS, ALONE)]]);
    const all = done(line(OF_PAYMENTS, at(0), true), line(ALONE, at(60), false));
    expect(await twice(where, OF_PAYMENTS, "session_list")).toEqual([all, all]);
  });
  test("it is asked by anyone of any run of the project, by its name", async () => {
    const { where, agents } = twoRuns();
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "session_list", { run: PAYMENTS })).toEqual(done(line(OF_PAYMENTS, at(0), true)));
    const [agent] = agents;
    await using own = inSession(where, OF_PAYMENTS);
    const { id } = await before(own, "session_list", {}, agent);
    expect(await own.send("session_list", {}, id)).toEqual({ text: line(OF_PAYMENTS, at(0), true), failed: false });
  });
  test("a run nobody took up yet has none, and that is said", async () => {
    const { where } = twoRuns();
    put(keptAt(where, runRecord.place, { run: PAYMENTS }), "");
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "session_list", { run: PAYMENTS })).toEqual(done(message("run-without-sessions", { run: PAYMENTS })));
  });
  test("where the call is in no run and the project has several, it says which are open and names none of its own choice", async () => {
    await using claude = inSession(twoRuns().where, ALONE);
    expect(await answer(claude, "session_list")).toEqual(not(message("run-not-named", { open: [PAYMENTS, REFUNDS] })));
  });
  test("a run that is none of the project is refused, and so is one whose record cannot be read, which is not taken for one without sessions", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    const other = await call(claude, "session_list", { run: "elsewhere" });
    expect([other.ran, other.before.reasons]).toEqual([false, [ruled("named-run-is-of-the-project", { named: "elsewhere", open: [PAYMENTS, REFUNDS] })]]);
    const record = keptAt(where, runRecord.place, { run: PAYMENTS });
    writeFileSync(record, `${readFileSync(record, "utf8")}\n{}\n`);
    expect(await answer(claude, "session_list", { run: PAYMENTS })).toEqual(not(ruled("run-can-be-read", { run: PAYMENTS, record: "not-read", plan: "read" })));
    expect(await answer(claude, "session_list", { run: REFUNDS })).toEqual(done(message("session-of-run", { run: REFUNDS, session: OF_REFUNDS, since: at(0), directs: true })));
  });
});

// ---- what waits to be done

type Told = SessionEntry["entry"];
const keep = (one: World, seconds: number, ...entries: readonly Told[]): void => keepLines(one, entries.map((entry) => lineOf(ago(seconds), entry)));
const LATE: Told = { kind: "answer-was-late", event: "before-shell-command" };
const LATE_FACTS = { event: "before-shell-command", times: 1 } as const;
const LATE_NAME = "late-answer-is-told";
/** A session an hour into its run, whose plan says nothing yet. */
function underWay(...entries: readonly Told[]): World {
  const one = repositoryWorld();
  beginRun(one, ago(60 * MINUTE), "# A plan\n");
  keep(one, 60 * MINUTE, { kind: "session-activated", page: "canonical-sdlc" }, { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) });
  keep(one, 5 * MINUTE, { kind: "turn-started", turn: 3 }, ...entries);
  return one;
}
const waiting = (action: string, about: string, stands: "to-do" | "held" | "news", words: string): readonly [string, string] => [message("pending-action", { action, about, stands }), words];
const LATE_WAITS = waiting(LATE_NAME, LATE_FACTS.event, "to-do", ruled(LATE_NAME, LATE_FACTS));
const inWorld = (one: World): ClaudeCode => session(SHIPPED, { session: SESSION }, one);

describe("session pending", () => {
  test("it gives each action by the name and the subject an acknowledgement takes, with the words of the rule that found it, and writes nothing", async () => {
    const one = underWay(LATE);
    const before = runEntriesOf(one);
    expect(await twice(one, SESSION, "session_pending")).toEqual([done(...LATE_WAITS), done(...LATE_WAITS)]);
    expect(runEntriesOf(one)).toEqual(before);
  }, LIMIT);
  test("where nothing waits it says so", async () => {
    await using claude = inWorld(underWay());
    expect(await answer(claude, "session_pending")).toEqual(done(message("nothing-pending", { run: RUN })));
  }, LIMIT);
  test("where the session's own record is damaged that is said, and not that nothing waits", async () => {
    const one = underWay(LATE);
    keepLines(one, ["{}"]);
    await using claude = inWorld(one);
    for (const tool of ["session_pending", "session_notice"] as const) {
      const [words, failed] = await answer(claude, tool);
      expect([tool, failed, words.includes("damaged at line") ? "" : words]).toEqual([tool, true, ""]);
    }
  }, LIMIT);
  test("a session that directs no run has nothing to do for one, and what may be its run and cannot be read is told", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    expect(await answer(claude, "session_pending")).toEqual(done(message("session-without-run", {})));
    const record = keptAt(where, runRecord.place, { run: PAYMENTS });
    writeFileSync(record, `${readFileSync(record, "utf8")}\n{}\n`);
    const [words, failed] = await answer(claude, "session_pending");
    expect([failed, words.startsWith(message("session-without-run", {})), words.includes(PAYMENTS)]).toEqual([false, true, true]);
  });
  test("a session the records name for two open runs is told both, and nothing is worked out for either", async () => {
    const { where } = twoRuns();
    const record = keptAt(where, runRecord.place, { run: REFUNDS });
    writeFileSync(record, readFileSync(record, "utf8").replaceAll(OF_REFUNDS, OF_PAYMENTS));
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "session_pending")).toEqual(not(ruled("call-has-an-open-run", { why: "several", runs: [PAYMENTS, REFUNDS] })));
  });
  for (const [what, harm, facts] of [
    ["its plan is gone", (one: World) => unlinkSync(planAt(one)), { record: "read", plan: "absent" }],
    ["its plan may not be read", (one: World) => chmodSync(planAt(one), 0), { record: "read", plan: "not-read" }],
    ["its record has a damaged line", (one: World) => put(keptAt(one, runRecord.place, { run: RUN }), "\n{}\n"), { record: "not-read", plan: "read" }],
  ] as const) {
    test(`a run of which ${what} is not one with nothing to do`, async () => {
      const one = underWay(LATE);
      harm(one);
      await using claude = inWorld(one);
      expect(await answer(claude, "session_pending")).toEqual(not(ruled("run-can-be-read", { run: RUN, ...facts })));
    }, LIMIT);
  }
});

// ---- an action nothing is done for

describe("session acknowledge", () => {
  const why = "the call was made again and went through";
  const given = (subjects: readonly string[] | null, action: string = LATE_NAME): Arguments => ({ action, why, ...(subjects === null ? {} : { subjects }) });
  const kept = (one: World): readonly unknown[] => valueOf(read(runRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, runRecord.place, { run: RUN }))) })).entries
    .filter(({ entry }) => entry.kind === "pending-action-acknowledged").map(({ entry, session: of, call }) => [entry, of, call !== null]);

  test("it records the action with the facts it stands by and the reason, and the action waits no more until one of them changes", async () => {
    const one = underWay(LATE);
    await using claude = inWorld(one);
    expect(await answer(claude, "session_acknowledge", given([LATE_FACTS.event]))).toEqual(done(message("action-acknowledged", { action: LATE_NAME, about: LATE_FACTS.event, why })));
    expect(kept(one)).toEqual([[{ kind: "pending-action-acknowledged", action: LATE_NAME, about: LATE_FACTS.event, facts: factsOf({ message: { message: LATE_NAME, facts: LATE_FACTS }, since: ago(0) }), reason: why }, SESSION, true]]);
    expect(await answer(claude, "session_pending")).toEqual(done(message("nothing-pending", { run: RUN })));
    keep(one, 2 * MINUTE, LATE);
    expect(await answer(claude, "session_pending")).toEqual(done(...waiting(LATE_NAME, LATE_FACTS.event, "to-do", ruled(LATE_NAME, { ...LATE_FACTS, times: 2 }))));
  }, LIMIT);
  test("one of several that does not stand refuses them all, and each that does not is named with those that do", async () => {
    const one = underWay(LATE, { ...LATE, event: "before-skill" });
    await using claude = inWorld(one);
    const others = ["before-shell-command", "before-skill"];
    const standsNot = (about: string, action: string = LATE_NAME, those: readonly string[] = others): string => ruled("action-stands-to-be-acknowledged", { action, about, others: those });
    expect(await answer(claude, "session_acknowledge", given(["before-skill", "turn-end"]))).toEqual(not(standsNot("turn-end")));
    expect(await answer(claude, "session_acknowledge", given(null))).toEqual(not(standsNot("")));
    expect(await answer(claude, "session_acknowledge", given(["before-skill"], "tidy-the-pond"))).toEqual(not(standsNot("before-skill", "tidy-the-pond", [])));
    expect(kept(one)).toEqual([]);
    expect(await answer(claude, "session_acknowledge", given(others))).toEqual(done(...others.map((about) => message("action-acknowledged", { action: LATE_NAME, about, why }))));
    expect(kept(one)).toHaveLength(2);
  }, LIMIT);
  test("the same acknowledgement again is refused by a core that was started again, for it stands no more", async () => {
    const one = underWay(LATE);
    const again = not(ruled("action-stands-to-be-acknowledged", { action: LATE_NAME, about: LATE_FACTS.event, others: [] }));
    expect((await twice(one, SESSION, "session_acknowledge", given([LATE_FACTS.event])))[1]).toEqual(again);
    expect(await twice(one, SESSION, "session_acknowledge", given([LATE_FACTS.event]))).toEqual([again, again]);
    expect(kept(one)).toHaveLength(1);
  }, LIMIT);
  test("another session and an agent may not", async () => {
    await expectOnlyTheOrchestrator(twoRuns(), "session_acknowledge", given([]));
  });
  test("nothing is recorded in a run that cannot be read, nor where its record cannot be written, which is said", async () => {
    const one = underWay(LATE);
    unlinkSync(planAt(one));
    await using claude = inWorld(one);
    expect(await answer(claude, "session_acknowledge", given([LATE_FACTS.event]))).toEqual(not(ruled("run-can-be-read", { run: RUN, record: "read", plan: "absent" })));
    put(planAt(one), "# A plan\n");
    const record = keptAt(one, runRecord.place, { run: RUN });
    chmodSync(record, 0o400);
    const [words, failed] = await answer(claude, "session_acknowledge", given([LATE_FACTS.event]));
    expect([failed, words.includes("EACCES")]).toEqual([true, true]);
    chmodSync(record, 0o600);
    expect(kept(one)).toEqual([]);
  }, LIMIT);
});

describe("an objection to a change that landed", () => {
  const [T1, T2, T3] = [idOf("task", "T1"), idOf("task", "T2"), idOf("task", "T3")];
  const [LANDED, O1] = [idOf("commit", "1".repeat(40)), idOf("opinion", "o1")];
  const ACTION = "objection-to-a-landing-is-answered";
  const why = "T2 gives the queue one owner";
  const facts = { task: "T1", commit: LANDED, reason: "The queue has two owners", dropped: "" };
  /** A run whose plan has three tasks: what T1 landed is objected to, and T3 was dropped. */
  function objectedRun(): World {
    const one = underWay();
    const line = (cells: readonly string[]): string => `| ${cells.join(" | ")} |`;
    const row = (name: string): string => line([name, "4", "build", "dig", "-", "30m", "REQ-1", `${name}.ts`, "none"]);
    put(planAt(one), ["---", "canonical_sdlc_version: 15", "rigor: double", "scale: epic", "integration-branch: main", "working-branch: main", "---", "", "## Tasks", "", line(TASK_COLUMNS), line(TASK_COLUMNS.map(() => "---")), row("T1"), row("T2"), row("T3"), ""].join("\n"));
    keepInRun(one, ago(4 * MINUTE), [
      { kind: "task-dropped", task: T3, reason: "no use", direction: null }, { kind: "opinion-asked", opinion: O1, question: "T1", documents: [] }, { kind: "opinion-given", opinion: O1, result: "objects", reason: facts.reason, stands: null, file: null },
      { kind: "landed", task: T1, commit: LANDED, how: "queue" }, { kind: "landing-objected-to", task: T1, commit: LANDED, opinion: O1 },
    ]);
    return one;
  }
  const pending = async (claude: ClaudeCode): Promise<boolean> => (await answer(claude, "session_pending"))[0].includes(message("pending-action", { action: ACTION, about: "T1", stands: "to-do" }));

  test("is pending until it is given to a task that can answer it, and again once that task is dropped", async () => {
    const one = objectedRun();
    await using claude = inWorld(one);
    expect((await answer(claude, "session_pending"))[0]).toContain(ruled(ACTION, facts));
    for (const [task, no] of [["T1", "itself"], ["T3", "dropped"], ["T9", "not-in-the-plan"]] as const) {
      expect(await answer(claude, "session_acknowledge", { action: ACTION, subjects: ["T1"], task, why })).toEqual(not(ruled("objection-goes-to-a-task-that-can-answer-it", { action: ACTION, about: "T1", task, why: no })));
    }
    expect(await pending(claude)).toBe(true);
    expect(await answer(claude, "session_acknowledge", { action: ACTION, subjects: ["T1"], task: "T2", why })).toEqual(done(message("objection-was-given", { about: "T1", task: "T2", why })));
    expect(runEntriesOf(one).at(-1)).toEqual({ kind: "objection-given-to-task", opinion: O1, task: T2, reason: why });
    expect(await pending(claude)).toBe(false);
    keepInRun(one, ago(0), [{ kind: "task-dropped", task: T2, reason: "no use either", direction: null }]);
    expect((await answer(claude, "session_pending"))[0]).toContain(ruled(ACTION, { ...facts, dropped: "T2" }));
  }, LIMIT);
  test("is answered by a reason alone, which is acknowledged as any other action is", async () => {
    const one = objectedRun();
    await using claude = inWorld(one);
    expect(await answer(claude, "session_acknowledge", { action: ACTION, subjects: ["T1"], why: "it has one" })).toEqual(done(message("action-acknowledged", { action: ACTION, about: "T1", why: "it has one" })));
    expect([runEntriesOf(one).at(-1)?.kind, await pending(claude)]).toEqual(["pending-action-acknowledged", false]);
  }, LIMIT);
  test("is the one action that is given to a task", async () => {
    const one = underWay(LATE);
    await using claude = inWorld(one);
    const given = { action: LATE_NAME, subjects: [LATE_FACTS.event], task: "T2", why };
    expect(await answer(claude, "session_acknowledge", given)).toEqual(not(ruled("objection-goes-to-a-task-that-can-answer-it", { action: LATE_NAME, about: LATE_FACTS.event, task: "T2", why: "no-objection" })));
  }, LIMIT);
});

// ---- what the last turn was held for

describe("session notice", () => {
  const told = (action: string, about: string): RunEntry["entry"] => ({ kind: "pending-action-told", action, about });

  test("it gives what the last held turn was told of, in full as it stands now, and of what stands no more only that", async () => {
    const one = underWay(LATE);
    keepInRun(one, ago(4.5 * MINUTE), [told("gone-agent-is-recorded", "w1")]);
    keep(one, 4 * MINUTE, { kind: "turn-started", turn: 4 });
    keepInRun(one, ago(3 * MINUTE), [told(LATE_NAME, LATE_FACTS.event), told("gone-agent-is-recorded", "w2")]);
    const all = done(message("turn-was-held", { at: ago(3 * MINUTE), actions: 2 }), ...LATE_WAITS, message("action-stands-no-more", { action: "gone-agent-is-recorded", about: "w2" }));
    const [first, second] = await twice(one, SESSION, "session_notice");
    const dated = ([words, failed]: Answer): Answer => [words.replace(/\d{4}-\S+Z/, all[0].match(/\d{4}-\S+Z/)?.[0] ?? ""), failed];
    expect([dated(first), dated(second)]).toEqual([all, all]);
  }, LIMIT);
  test("it gives what the turn was in fact held with, word for word while nothing has changed", async () => {
    const one = underWay(LATE);
    await using claude = inWorld(one);
    const held = await claude.happened("Stop", null, { stop_hook_active: false, last_assistant_message: "Done.", background_tasks: [] });
    expect([held.decision, held.context]).toEqual(["refused", [LATE_WAITS[1]]]);
    const [words, failed] = await answer(claude, "session_notice");
    expect([failed, words.split("\n\n").slice(1)]).toEqual([false, [...LATE_WAITS]]);
  }, LIMIT);
  test("where no turn was held it says so, and where the run cannot be read it says that", async () => {
    const one = underWay(LATE);
    await using claude = inWorld(one);
    expect(await answer(claude, "session_notice")).toEqual(done(message("no-turn-was-held", { run: RUN })));
    unlinkSync(planAt(one));
    expect(await answer(claude, "session_notice")).toEqual(not(ruled("run-can-be-read", { run: RUN, record: "read", plan: "absent" })));
  }, LIMIT);
  test("a session that directs no run was held for nothing", async () => {
    await using claude = inSession(twoRuns().where, ALONE);
    expect(await answer(claude, "session_notice")).toEqual(done(message("session-without-run", {})));
  });
});

// ---- the activation by hand

describe("session activate", () => {
  const activations = (one: World): readonly unknown[] => valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }))) })).entries
    .flatMap(({ entry, call }) => (entry.kind === "session-activated" ? [[entry.page, call !== null]] : []));
  const activated = (one: World): string => message("session-was-activated", { session: SESSION, project: one.project });
  const active = (one: World): string => message("session-is-active", { session: SESSION, project: one.project });
  /** A write that no agent of a role that only reads may make: it is refused once the rules apply, and not before. */
  const isGuarded = async (claude: ClaudeCode, { project }: World): Promise<boolean> =>
    (await claude.happened("PreToolUse", "Write", { tool_input: { file_path: `${project}/a.ts`, content: "" }, tool_use_id: "toolu_write", agent_id: "a1", agent_type: "bionic:auditor" })).decision === "refused";

  test("it makes the rules apply in this session, records that once by its call, and says so again after the core was started again", async () => {
    const one = repositoryWorld();
    {
      await using claude = inWorld(one);
      expect(await isGuarded(claude, one)).toBe(false);
      expect(await answer(claude, "session_activate")).toEqual(done(activated(one)));
      expect(await isGuarded(claude, one)).toBe(true);
    }
    expect(await twice(one, SESSION, "session_activate")).toEqual([done(active(one)), done(active(one))]);
    expect(activations(one)).toEqual([["session_activate", true]]);
  }, LIMIT);
  test("the open runs of the project are told with it, as where a page activates the session", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, ALONE);
    const [words, failed] = await answer(claude, "session_activate");
    expect([failed, words.startsWith(message("session-was-activated", { session: ALONE, project: where.project })), words.includes(PAYMENTS), words.includes(REFUNDS)]).toEqual([false, true, true, true]);
  });
  test("the project's folder may be named, by one in it or by a worktree of it", async () => {
    for (const rootOf of [({ project }: World) => project, ({ project }: World) => `${project}/src`, (one: World) => keepWorktree(one, "w1", null, at(0))]) {
      const one = repositoryWorld();
      put(`${one.project}/src/a.ts`, "");
      await using claude = inWorld(one);
      expect(await answer(claude, "session_activate", { root: rootOf(one) })).toEqual(done(activated(one)));
    }
  }, LIMIT);
  test("a folder that is not there, a file, and a folder of another project are refused, and nothing is recorded", async () => {
    const [one, other] = [repositoryWorld(), repositoryWorld()];
    keepLines(one, []);
    await using claude = inWorld(one);
    for (const folder of [`${one.project}/gone`, `${one.project}/.gitignore`]) expect(await answer(claude, "session_activate", { root: folder })).toEqual(not(ruled("no-activation-without-folder", { folder })));
    // One that stands inside this project's folder and has a repository of its own is another project all the same.
    git(one.project, "init", "-q", "inner");
    for (const folder of [other.project, `${one.project}/inner`, one.claudeHome]) expect(await answer(claude, "session_activate", { root: folder })).toEqual(not(ruled("activation-is-for-this-project", { folder, project: one.project })));
    expect(await isGuarded(claude, one)).toBe(false);
  }, LIMIT);
  test("where it cannot be recorded the rules do not apply, and that is said", async () => {
    const one = repositoryWorld();
    keep(one, MINUTE, { kind: "turn-started", turn: 1 });
    const record = keptAt(one, sessionRecord.place, { session: SESSION });
    chmodSync(record, 0o400);
    await using claude = inWorld(one);
    const [words, failed] = await answer(claude, "session_activate");
    expect([failed, words.includes("EACCES")]).toEqual([true, true]);
    chmodSync(record, 0o600);
    expect(activations(one)).toEqual([]);
    keepLines(one, ["{}"]);
    const [damaged, isFailed] = await answer(claude, "session_activate");
    expect([isFailed, damaged.startsWith("bionic: its rules do not apply"), damaged.includes("damaged at line")]).toEqual([true, true, true]);
  }, LIMIT);
});

// ---- what dead sessions left

describe("session cleanup", () => {
  const [LIVING, DEAD, GIVER, DAMAGED, UNKNOWN, CONTINUED, LATER] = ["a-living", "b-dead", "c-giver", "d-damaged", "e-unknown", "f-continued", "g-later"] as const;
  type Cleaned = FactsByMessage["sessions-cleaned-up"];
  const cleaned = (facts: Partial<Cleaned>): string => message("sessions-cleaned-up", { isDryRun: false, removed: [], living: [SESSION], unknown: [], bound: [], ...facts });
  const TURN: Told = { kind: "turn-started", turn: 1 };
  /** Where what a session left stands: in the protected store, in the project's state folder, and in the folder all projects share. */
  const placesOf = ({ project, git: folder, claudeHome }: World, of: string): readonly string[] =>
    [`${folder}/bionic-3/sessions/${of}`, `${project}/.bionic/state/sessions/${of}`, `${claudeHome}/bionic-3/sessions/${of}`];
  const stands = (one: World, of: string): readonly boolean[] => placesOf(one, of).map((place) => existsSync(place));
  /** The sessions a cleanup meets, each with something in all three places: this one, a dead one, and those asked for. */
  async function worldOf(...more: readonly (typeof LIVING | typeof GIVER | typeof DAMAGED | typeof CONTINUED | typeof LATER)[]): Promise<World> {
    const one = repositoryWorld();
    const own = valueOf(await ownIdentity(deadlineIn(5000)));
    for (const of of [SESSION, DEAD, ...more]) {
      keepLines(one, [lineOf(at(1), TURN, of)], of);
      for (const place of placesOf(one, of).slice(1)) put(`${place}/left.json`, "{}");
      keepProcesses(one, of);
    }
    // The process of this test lives, so a session whose last entry is of it does too.
    const byLiving = (entry: Told): string => write(sessionRecord, { at: at(2), core: own, session: idOf("session", LIVING), call: null, override: null, entry });
    if (more.includes(LIVING)) keepLines(one, [byLiving(TURN), ...(more.includes(GIVER) ? [byLiving({ kind: "agent-adopted", agentCall: idOf("tool-call", "call-1"), from: idOf("session", GIVER), reason: null })] : [])], LIVING);
    if (more.includes(DAMAGED)) keepLines(one, ["{}"], DAMAGED);
    return one;
  }

  test("it removes what a dead session left in every place, and leaves this one, a living one, one not known, and one a living one took an agent from", async () => {
    const one = await worldOf(LIVING, GIVER);
    // Of a session with no entry nothing says which process it was.
    for (const place of placesOf(one, UNKNOWN)) put(`${place}/left.json`, "{}");
    await using claude = inWorld(one);
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed: [DEAD], living: [SESSION, LIVING], unknown: [UNKNOWN], bound: [GIVER] })));
    const stays = [SESSION, LIVING, GIVER, UNKNOWN].map((of) => [of, true, true, true]);
    expect([SESSION, LIVING, GIVER, UNKNOWN, DEAD].map((of) => [of, ...stands(one, of)])).toEqual([...stays, [DEAD, false, false, false]]);
  }, LIMIT);
  test("one that was continued in another process stays, though that process has recorded nothing of it but its start", async () => {
    const one = await worldOf(CONTINUED);
    keepProcesses(one, CONTINUED, { core: valueOf(await ownIdentity(deadlineIn(5000))) });
    await using claude = inWorld(one);
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed: [DEAD], living: [SESSION, CONTINUED] })));
    expect(stands(one, CONTINUED)).toEqual([true, true, true]);
  }, LIMIT);
  test("a session that the plugin made active and that is continued stays, by what each of the two starts recorded", async () => {
    const one = await worldOf();
    for (const _ of ["first", "continued"]) {
      const before = processesOf(one, CONTINUED) ?? [];
      await using other = inSession(one, CONTINUED);
      expect((await answer(other, "session_activate"))[1]).toBe(false);
      await other.happened("Stop", null, { stop_hook_active: false, last_assistant_message: "Done.", background_tasks: [] });
      expect(await startsOf(one, CONTINUED, before.length + 1)).toHaveLength(before.length + 1);
    }
    await using claude = inWorld(one);
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed: [DEAD], living: [SESSION, CONTINUED] })));
  }, LIMIT);
  test("one that is continued and has done nothing yet stays, for Claude Code says that it is open, and goes once its process has ended", async () => {
    const one = await worldOf(CONTINUED);
    const harness = valueOf(await ownIdentity(deadlineIn(5000)));
    keepHarness(one, harness, CONTINUED);
    await using claude = inWorld(one);
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed: [DEAD], living: [SESSION, CONTINUED] })));
    expect(stands(one, CONTINUED)).toEqual([true, true, true]);
    // Another process has its id now.
    keepHarness(one, { ...harness, startedAt: at(0) }, CONTINUED);
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed: [CONTINUED] })));
    expect(stands(one, CONTINUED)).toEqual([false, false, false]);
  }, LIMIT);
  test.each<readonly [string, (one: World) => void]>([
    ["of one of its processes that runs cannot be read", (one) => writeFileSync(harnessFile(one, process.pid), "{")],
    ["of any process is there", (one) => renameSync(dirname(harnessFile(one, 1)), join(one.claudeHome, "elsewhere"))],
  ])("where what Claude Code says %s, no session is taken for dead and nothing goes", async (_, made) => {
    const one = await worldOf();
    made(one);
    await using claude = inWorld(one);
    expect(await answer(claude, "session_cleanup")).toEqual(not(ruled("no-cleanup-with-nothing-dead", { sessions: 2 })));
    expect(stands(one, DEAD)).toEqual([true, true, true]);
  }, LIMIT);
  test("one of which no start was recorded is not taken for dead by its last entry, for it may have been continued since", async () => {
    const one = await worldOf(LATER);
    unlinkSync(processesAt(one, LATER));
    await using claude = inWorld(one);
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed: [DEAD], unknown: [LATER] })));
    expect(stands(one, LATER)).toEqual([true, true, true]);
  }, LIMIT);
  test.each<readonly [string, Partial<Cleaned>, (one: World, living: ProcessIdentity) => void]>([
    ["that came to life", { living: [SESSION, LATER] }, (one, core) => keepProcesses(one, LATER, { core })],
    ["whose record was damaged", { unknown: [LATER] }, (one) => keepLines(one, ["{}"], LATER)],
  ])("each is asked after again just before it goes: one %s while another was removed stays", async (_, left, meanwhile) => {
    const one = await worldOf(LATER);
    const [store, living] = [await storeOf(one), valueOf(await ownIdentity(deadlineIn(5000)))];
    const over = new AbortController().signal;
    let isChanged = false;
    const called: Called = {
      clock, store, folder: one.project, call: idOf("tool-call", "call-1"), caller: { session: idOf("session", SESSION), agent: null, run: null }, asked: null, direction: null, ask: noAsker, opened: [],
      // The signal is asked for as the first change is made, when every session has been looked at.
      get over() {
        if (!isChanged) meanwhile(one, living);
        isChanged = true;
        return over;
      },
    };
    const { did, says } = await cleanUp(false, called);
    expect([did, says]).toEqual([true, [{ message: "sessions-cleaned-up", facts: { isDryRun: false, removed: [DEAD], living: [SESSION], unknown: [], bound: [], ...left } }]]);
    expect([stands(one, DEAD), stands(one, LATER)]).toEqual([[false, false, false], [true, true, true]]);
  }, LIMIT);
  test("a link in the place of what a dead session left is not followed: where it leads all stays, and that is said", async () => {
    const one = await worldOf();
    const [, state = ""] = placesOf(one, DEAD);
    const elsewhere = join(one.project, "elsewhere");
    renameSync(state, elsewhere);
    symlinkSync(elsewhere, state);
    await using claude = inWorld(one);
    expect(await answer(claude, "session_cleanup")).toEqual(not(cleaned({}), message("session-not-removed", { session: DEAD, fault: `link, at ${state}` })));
    expect([existsSync(join(elsewhere, "left.json")), ...stands(one, DEAD)]).toEqual([true, true, true, true]);
  }, LIMIT);
  test("a link in the place of the processes of a session says nothing of it, so it is not known whether it lives and all of it stays", async () => {
    const one = await worldOf(LATER);
    const [, , home = ""] = placesOf(one, LATER);
    const elsewhere = join(one.project, "elsewhere");
    renameSync(home, elsewhere);
    symlinkSync(elsewhere, home);
    await using claude = inWorld(one);
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed: [DEAD], unknown: [LATER] })));
    expect([existsSync(join(elsewhere, "left.json")), ...stands(one, LATER)]).toEqual([true, true, true, true]);
  }, LIMIT);
  test("no name that leads out of a session's own folder is cleared, and nothing it leads to goes", async () => {
    const one = await worldOf();
    const KINDS = [turnRequest, liveSession, sessionRecord] as const;
    const working = { clock, store: await storeOf(one), over: new AbortController().signal };
    const cleared = (name: string) => Promise.all(KINDS.map((format) => apply(clearFolder(format, { session: JSON.parse(JSON.stringify(name)) as SessionId }), working)));
    mkdirSync(join(one.git, "bionic-3/runs"));
    for (const name of ["", ".", "..", "../runs", `../sessions/${DEAD}`, `${DEAD}/..`, "/"]) {
      expect({ name, gave: (await cleared(name)).map((one) => (one.gave === "failed" ? one.why.split(",")[0] : one.gave)) }).toEqual({ name, gave: KINDS.map(() => "name") });
      expect([existsSync(join(one.git, "bionic-3/runs")), ...stands(one, SESSION), ...stands(one, DEAD)]).toEqual([true, true, true, true, true, true, true]);
    }
    expect(await cleared(DEAD)).toEqual(KINDS.map(() => ({ gave: "done" })));
    expect([...stands(one, SESSION), ...stands(one, DEAD)]).toEqual([true, true, true, false, false, false]);
  }, LIMIT);
  test("a dry run says the same and removes nothing", async () => {
    const one = await worldOf(LIVING);
    const words = done(cleaned({ isDryRun: true, removed: [DEAD], living: [SESSION, LIVING] }));
    expect(await twice(one, SESSION, "session_cleanup", { dryRun: true })).toEqual([words, words]);
    expect(stands(one, DEAD)).toEqual([true, true, true]);
  }, LIMIT);
  test("where every session stays it is refused, and so is the same cleanup by a core that was started again", async () => {
    const one = await worldOf(LIVING);
    const [first, ...others] = [...await twice(one, SESSION, "session_cleanup"), ...await twice(one, SESSION, "session_cleanup")];
    const refused = not(ruled("no-cleanup-with-nothing-dead", { sessions: 2 }));
    expect([first, ...others]).toEqual([done(cleaned({ removed: [DEAD], living: [SESSION, LIVING] })), refused, refused, refused]);
  }, LIMIT);
  test("one whose record is damaged is not taken for dead, nothing goes that it may have taken an agent from, and it is named as what stands in the way", async () => {
    const one = await worldOf(DAMAGED);
    await using claude = inWorld(one);
    const [words, failed] = await answer(claude, "session_cleanup");
    expect([failed, words.startsWith(`${ruled("no-cleanup-with-nothing-dead", { sessions: 3 })}\n\n`)]).toEqual([true, true]);
    const record = keptAt(one, sessionRecord.place, { session: DAMAGED });
    for (const part of [`what ${DAMAGED} did cannot be read whole: sessions/${DAMAGED}/record.jsonl is damaged at line `, `mend ${record}`, `take the folder ${dirname(record)} out`]) expect(words).toContain(part);
    expect([DEAD, DAMAGED].map((of) => stands(one, of))).toEqual([[true, true, true], [true, true, true]]);
  }, LIMIT);
  test.each<readonly [string, readonly string[], (record: string) => void]>([
    ["its record is mended", [DEAD, DAMAGED], (record) => { writeFileSync(record, readFileSync(record, "utf8").replace("\n{}", "")); }],
    ["its folder is taken out of the store", [DEAD], (record) => { renameSync(dirname(record), join(dirname(dirname(dirname(record))), "taken-out")); }],
  ])("a cleanup that a damaged record held up goes on once %s", async (_, removed, way) => {
    const one = await worldOf(DAMAGED);
    await using claude = inWorld(one);
    expect((await answer(claude, "session_cleanup"))[1]).toBe(true);
    way(keptAt(one, sessionRecord.place, { session: DAMAGED }));
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed })));
  }, LIMIT);
  test.each([0, 1])("what cannot be removed is said, and the session is found again by the next cleanup: place %i", async (place) => {
    const one = await worldOf();
    const above = dirname(placesOf(one, DEAD)[place] ?? "");
    chmodSync(above, 0o500);
    await using claude = inWorld(one);
    const [words, failed] = await answer(claude, "session_cleanup");
    expect([failed, words.includes(DEAD), words.includes("EACCES")]).toEqual([true, true, true]);
    chmodSync(above, 0o700);
    expect(await answer(claude, "session_cleanup")).toEqual(done(cleaned({ removed: [DEAD] })));
    expect(stands(one, DEAD)).toEqual([false, false, false]);
  }, LIMIT);
});

// ---- the project a call is for

test("no operation says in words of its own that the project is not known", async () => {
  const operations = join(import.meta.dir, "../../payload/ts/operations");
  const names = await Array.fromAsync(new Bun.Glob("**/*.ts").scan(operations));
  expect(names.filter((name) => readFileSync(join(operations, name), "utf8").includes("projectOf("))).toEqual(["checkout.ts"]);
});
