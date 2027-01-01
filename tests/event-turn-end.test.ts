// The two ends of a turn from end to end, the agent's and the orchestrator's: each rule on a turn it holds and one it lets end, which of
// two is told, what is noted of a hold, the slot an agent gives back, and what becomes of a turn where the store cannot be read. Each
// case is put to the plugin as it ships, through the stub, with real git under it.
import "./preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { chmodSync, readFileSync, unlinkSync, utimesSync } from "node:fs";
import { join } from "node:path";
import { type Timestamp, timestampAt } from "../payload/ts/core/time.ts";
import type { FactsByRule, Refusal } from "../payload/ts/domain/declared.ts";
import type { FoundMessage } from "../payload/ts/domain/monitor/news-and-actions.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { read } from "../payload/ts/formats/format.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { idOf } from "./formats/samples.ts";
import { session, SHIPPED, type World } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { admissionAt, admissionOf, keepInAdmission, lineIn, slotOf } from "./support/admission-record.ts";
import { reported, SAMPLES } from "./support/listed-event.ts";
import { keepJoin, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { approvalOfPlan, beginRun, committed, keepBrief, keepInRun, keepWorktree, planAt, put, repositoryWorld, RUN, runEntriesOf } from "./support/run-on-disk.ts";
import { valueOf } from "./support/value-of.ts";

/** Milliseconds for one test: a case starts git some dozens of times. */
const LIMIT = 60_000;
const MINUTE = 60;
const ago = (seconds: number): Timestamp => valueOf(timestampAt(Date.now() / 1000 - seconds));
type Told = SessionEntry["entry"];
const keep = (one: World, seconds: number, ...entries: readonly Told[]): void => keepLines(one, entries.map((entry) => lineOf(ago(seconds), entry)));
const ACTIVE: Told = { kind: "session-activated", page: "canonical-sdlc" };
const onThePlan = (one: World): Told => ({ kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) });
const entriesOf = (one: World): readonly Told[] =>
  valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }))) })).entries.map(({ entry }) => entry);

// ---- the end of an agent's turn

interface Case {
  /** The lines of its brief beside the file it is to leave. None where it has no brief. */
  readonly brief?: readonly string[] | null;
  /** What stands where it is to leave its file. */
  readonly left?: "nothing" | "empty" | "written" | "older";
  /** The files its branch holds past the commit it began at. None where it has no worktree. */
  readonly changed?: readonly string[];
  readonly given?: readonly string[];
  readonly is?: "closed" | "on no list";
  /** The rules it was held by before, in another turn. */
  readonly heldBy?: readonly Refusal["rule"][];
  /** Whether this very turn was held once. */
  readonly heldBefore?: boolean;
  /** The rules that hold it, in their order, with their facts. Left out, its turn ends. */
  readonly held?: readonly Refusal[];
}
/** `k` tells the agent of one case from that of another: one world has them all. */
const artifactOf = (k: string): string => `out/${k}.md`;
const owes = (k: string, because: "missing" | "empty" | "older-than-the-start" | "not-said"): Refusal => ({ rule: "no-turn-end-before-delivery", says: "refuse", facts: { artifact: artifactOf(k), because } });
const undeclared = (...files: readonly string[]): Refusal => ({ rule: "no-turn-end-with-undeclared-files", says: "refuse", facts: { files } });
/** Words in the command of the core itself, which runs as long as it is asked. */
const WAITED = "payload/ts/main.ts";

const CASES: Readonly<Record<string, (k: string) => Case>> = {
  // what it was to leave
  "left nothing": (k) => ({ left: "nothing", held: [owes(k, "missing")] }),
  "left an empty file": (k) => ({ left: "empty", held: [owes(k, "empty")] }),
  "left what was there before it started": (k) => ({ left: "older", held: [owes(k, "older-than-the-start")] }),
  "left its file": () => ({ left: "written" }),
  "left its file and not the mark that says it is done": (k) => ({ brief: [`Done marker: out/${k}.done`], left: "written", held: [owes(k, "not-said")] }),
  "owes its file and wrote of its progress a moment ago": (k) => ({ brief: [`Progress artifact: ${artifactOf(`${k}-progress`)}`, "Cadence: 15 min"], left: "nothing", held: [owes(k, "missing")] }),
  "owes its file and waits for a process that runs": () => ({ brief: [`Subprocess claim: ${WAITED}`], left: "nothing" }),
  "has a brief that asks for no file": () => ({ brief: ["Deliverable-waiver: it answers by message"], left: "nothing" }),
  "has no brief": () => ({ brief: null, left: "nothing" }),
  "is on no list": () => ({ is: "on no list" }),
  "has an entry that is closed": () => ({ is: "closed", left: "nothing" }),
  // the files its branch changes
  "changed a file it was not given": () => ({ brief: ["Files: src/own.ts"], left: "written", changed: ["src/own.ts", "src/other.ts"], held: [undeclared("src/other.ts")] }),
  "changed only what it was given": () => ({ brief: ["Files: src/own.ts"], left: "written", changed: ["src/own.ts"] }),
  "changed a file that was given to it since": () => ({ brief: ["Files: src/own.ts"], given: ["src/other.ts"], left: "written", changed: ["src/own.ts", "src/other.ts"] }),
  "changed a file, and its brief names none": () => ({ left: "written", changed: ["src/other.ts"] }),
  "was given files and has no worktree": () => ({ brief: ["Files: src/own.ts"], left: "written" }),
  // both, and what it was held for before
  "owes its file and changed one it was not given": (k) => ({ brief: ["Files: src/own.ts"], left: "nothing", changed: ["src/other.ts"], held: [undeclared("src/other.ts"), owes(k, "missing")] }),
  "owes its file, and this turn was held once": () => ({ left: "nothing", heldBefore: true }),
  "owes its file, and was held for it in an earlier turn": () => ({ left: "nothing", heldBy: ["no-turn-end-before-delivery"] }),
  "was held for its file before, and now changed one it was not given": () =>
    ({ brief: ["Files: src/own.ts"], left: "nothing", changed: ["src/other.ts"], heldBy: ["no-turn-end-before-delivery"], held: [undeclared("src/other.ts")] }),
};
const cases = Object.entries(CASES).map(([what, make], at) => ({ what, k: `w${at + 100}`, ...make(`w${at + 100}`) }));

/** Lays the agent of a case out, half an hour into its work and in a slot, and gives its id. */
function agentAt(one: World, k: string, { brief = [], left = "written", changed, given, is, heldBy = [] }: Case, by: "start" | "message" = "start"): string {
  const agent = `a-${k}`;
  const agentCall = idOf("tool-call", `call-${k}`);
  const asksForNone = brief?.some((line) => line.startsWith("Deliverable-waiver")) === true;
  if (brief !== null) keepBrief(one, `brief-${k}`, "Expected duration: 60 min", ...(asksForNone ? [] : [`Expected artifact: ${artifactOf(k)}`]), ...brief);
  const artifact = join(one.project, artifactOf(k));
  if (left === "empty") put(artifact, "");
  if (left === "written" || left === "older") put(artifact, "done\n");
  if (left === "older") utimesSync(artifact, new Date(Date.now() - 40 * MINUTE * 1000), new Date(Date.now() - 40 * MINUTE * 1000));
  if (brief?.some((line) => line.startsWith("Progress")) === true) put(join(one.project, artifactOf(`${k}-progress`)), "at work\n");
  if (changed !== undefined) committed(keepWorktree(one, k, k, ago(30 * MINUTE)), Object.fromEntries(changed.map((path) => [path, "1\n"])));
  if (is !== "on no list") {
    keep(one, 30 * MINUTE, {
      kind: "agent-started", agentCall, name: k, role: "bionic:implementor", run: idOf("run", RUN), task: null, worktree: changed === undefined ? null : idOf("worktree", k), brief: brief === null ? null : idOf("document", `brief-${k}`),
    });
    keepJoin(one, agentCall, agent, ago(29 * MINUTE));
  }
  if (given !== undefined) keep(one, 20 * MINUTE, { kind: "agent-files-added", agentCall, files: given, reason: "asked" });
  if (is === "closed") keep(one, 10 * MINUTE, { kind: "agent-entry-closed", agentCall, how: "closed" });
  keep(one, 10 * MINUTE, ...heldBy.map((what): Told => ({ kind: "told", what, about: agent })));
  keepInAdmission(one, slotOf(agent, by).map((entry) => lineIn(ago(30 * MINUTE), entry)));
  return agent;
}
const agentEnds = (claude: ClaudeCode, agent: string, heldBefore = false): Promise<Heard> =>
  claude.happened("SubagentStop", "bionic:implementor", { session_id: SESSION, agent_id: agent, agent_type: "bionic:implementor", stop_hook_active: heldBefore, last_assistant_message: "Done." });
const told = ({ entries, decision, reasons, context, notices }: Heard): readonly unknown[] => [entries, decision, reasons, context, notices];
const AGENT = [{ tool: "agent-turn-end", came: "answer" }];
const ENDS = [AGENT, "none", [], [], []];
/** The harness shows the reasons of one answer as one text. */
const isHeldBy = (refusals: readonly Refusal[]): readonly unknown[] => [AGENT, "refused", [refusals.map((one) => wordingOfRule(one)).join("\n\n")], [], []];
/** The world of the agents: a run whose plan says nothing yet, for no end of an agent's turn rests on it. */
function worldOfAgents(): World {
  const one = repositoryWorld();
  beginRun(one, ago(60 * MINUTE), "# A plan\n");
  keep(one, 60 * MINUTE, ACTIVE, onThePlan(one));
  return one;
}

describe("the end of an agent's turn", () => {
  let one: World;
  let claude: ClaudeCode;
  beforeAll(() => {
    one = worldOfAgents();
    claude = session(SHIPPED, {}, one);
  });
  afterAll(() => claude.close());
  const slotStands = (agent: string): boolean => admissionOf(one).standing.includes(`slot-${agent}`);
  const endsOf = (agent: string): number => admissionOf(one).entries.filter((entry) => entry.kind === "slot-given-back" && entry.request === `slot-${agent}`).length;
  const notesOf = (agent: string): readonly string[] => entriesOf(one).flatMap((entry) => (entry.kind === "told" && entry.about === agent ? [entry.what] : []));

  for (const { what, k, held = [], heldBefore = false, ...made } of cases) {
    test(`an agent that ${what} ${held.length === 0 ? "is let end, and its slot is free" : `is held by ${held.map(({ rule }) => rule).join(" and ")}, and keeps its slot`}`, async () => {
      const agent = agentAt(one, k, made);
      const before = notesOf(agent);
      expect(slotStands(agent)).toBe(true);
      expect(told(await agentEnds(claude, agent, heldBefore))).toEqual(held.length === 0 ? ENDS : isHeldBy(held));
      expect([slotStands(agent), endsOf(agent)]).toEqual(held.length === 0 ? [false, 1] : [true, 0]);
      expect(notesOf(agent)).toEqual([...before, ...held.map(({ rule }) => rule)]);
    }, LIMIT);
  }

  test("a held agent is let end at the next end of its turn, which gives its slot back, and is not held for the same thing once more", async () => {
    const agent = agentAt(one, "w200", { left: "nothing" });
    expect(told(await agentEnds(claude, agent))).toEqual(isHeldBy([owes("w200", "missing")]));
    expect(told(await agentEnds(claude, agent, true))).toEqual(ENDS);
    expect([slotStands(agent), endsOf(agent)]).toEqual([false, 1]);
    expect(told(await agentEnds(claude, agent))).toEqual(ENDS);
    expect(endsOf(agent)).toBe(1);
  }, LIMIT);
  test("the slot a message to an agent was let in by is given back at its end, by one entry, and the slots of other agents stand", async () => {
    const agent = agentAt(one, "w201", { left: "written" }, "message");
    const other = agentAt(one, "w202", { left: "written" }, "message");
    expect(told(await agentEnds(claude, agent))).toEqual(ENDS);
    expect([slotStands(agent), endsOf(agent), slotStands(other), endsOf(other)]).toEqual([false, 1, true, 0]);
  }, LIMIT);
  test("no entry of the agent list is closed by an end", async () => {
    const agent = agentAt(one, "w203", { left: "written" });
    const before = entriesOf(one);
    await agentEnds(claude, agent);
    expect(slotStands(agent)).toBe(false);
    expect(entriesOf(one)).toEqual(before);
  }, LIMIT);
  test("a worktree that is another agent's by now says nothing of what the first one changed", async () => {
    const made: Case = { brief: ["Files: src/own.ts"], left: "written", changed: ["src/other.ts"] };
    expect(told(await agentEnds(claude, agentAt(one, "w204", made)))).toEqual(isHeldBy([undeclared("src/other.ts")]));
    const later = agentAt(one, "w205", made);
    const owner = keptAt(one, worktreeOwner.place, { worktree: "w205" });
    const line = readFileSync(owner, "utf8");
    put(owner, `${line}\n${line.replace("\"agentName\":\"w205\"", "\"agentName\":\"somebody\"")}`);
    expect(told(await agentEnds(claude, later))).toEqual(ENDS);
  }, LIMIT);
});

describe("the end of an agent's turn where the store cannot be read or written", () => {
  const FAILED = [[{ tool: "agent-turn-end", came: "failure" }], "none"];
  const came = ({ entries, decision }: Heard): readonly unknown[] => [entries, decision];
  /** An agent that owes its file, alone in its world. */
  async function alone(harm: (one: World) => void, then: (one: World, claude: ClaudeCode, agent: string) => Promise<void>): Promise<void> {
    const one = worldOfAgents();
    await using claude = session(SHIPPED, {}, one);
    const agent = agentAt(one, "w300", { left: "nothing" });
    harm(one);
    await then(one, claude, agent);
  }
  const recordOf = (one: World): string => keptAt(one, sessionRecord.place, { session: SESSION });

  test("with the session's record damaged no rule is asked, the fault is told, the agent ends, and its slot is free", () =>
    alone((one) => keepLines(one, ["{}\n"]), async (one, claude, agent) => {
      expect(came(await agentEnds(claude, agent))).toEqual(FAILED);
      expect(admissionOf(one).standing).toEqual([]);
      const next = agentAt(one, "w301", { left: "written" });
      expect(came(await agentEnds(claude, next))).toEqual(FAILED);
    }), LIMIT);
  test("with admission control's record not to be read the fault is told, and a hold stands without it", () =>
    alone((one) => chmodSync(admissionAt(one), 0), async (one, claude, agent) => {
      expect(told(await agentEnds(claude, agent))).toEqual(isHeldBy([owes("w300", "missing")]));
      expect(came(await agentEnds(claude, agent, true))).toEqual(FAILED);
      chmodSync(admissionAt(one), 0o600);
      expect(admissionOf(one).standing).toEqual([`slot-${agent}`]);
      expect(told(await agentEnds(claude, agent, true))).toEqual(ENDS);
      expect(admissionOf(one).standing).toEqual([]);
    }), LIMIT);
  test("a hold that cannot be noted stands, and the next turn is held for the same thing", () =>
    alone((one) => chmodSync(recordOf(one), 0o400), async (one, claude, agent) => {
      for (const _ of [1, 2]) expect(told(await agentEnds(claude, agent))).toEqual(isHeldBy([owes("w300", "missing")]));
      chmodSync(recordOf(one), 0o600);
      expect(entriesOf(one).filter(({ kind }) => kind === "told")).toEqual([]);
    }), LIMIT);
  test("in a session in which bionic is not active no rule is asked, and the slot is free", async () => {
    const one = repositoryWorld();
    beginRun(one, ago(60 * MINUTE), "# A plan\n");
    await using claude = session(SHIPPED, {}, one);
    const agent = agentAt(one, "w302", { left: "nothing" });
    expect(told(await agentEnds(claude, agent))).toEqual(ENDS);
    expect(admissionOf(one).standing).toEqual([]);
  }, LIMIT);
});

// ---- the end of the orchestrator's turn

const turnEnds = (claude: ClaudeCode, more: Readonly<Record<string, unknown>> = {}): Promise<Heard> =>
  claude.happened("Stop", null, { session_id: SESSION, stop_hook_active: false, last_assistant_message: "Done.", background_tasks: [], ...more });
const TURN = [{ tool: "turn-end", came: "answer" }];
const ENDED = [TURN, "none", [], [], []];
const LATE: Told = { kind: "answer-was-late", event: "before-shell-command" };
const worded = <Name extends FoundMessage["message"]>(rule: Name, facts: FactsByRule[Name]): string => wordingOfRule({ rule, facts });
/** What a turn is held with: the rule's reason, and beside it each action in its own words. */
const isHeldFor = (...actions: readonly (readonly [entry: string, words: string])[]): readonly unknown[] =>
  [TURN, "refused", [wordingOfRule({ rule: "turn-ends-with-nothing-due", facts: { actions: actions.map(([entry]) => entry) } })], [actions.map(([, words]) => words).join("\n\n")], []];
const LATE_IS_TOLD = ["late-answer-is-told before-shell-command", worded("late-answer-is-told", { event: "before-shell-command", times: 1 })] as const;
const cannotBeRead = (facts: { readonly record: "read" | "absent" | "not-read"; readonly plan: "read" | "absent" | "not-read" }): readonly unknown[] =>
  [TURN, "refused", [wordingOfRule({ rule: "run-can-be-read", facts: { run: RUN, ...facts } })], [], []];
const NOT_A_PLAN_YET = "# A plan\n";

/** A session an hour into its run, in its third turn. */
function underWay(plan: string, ...entries: readonly Told[]): World {
  const one = repositoryWorld();
  beginRun(one, ago(60 * MINUTE), plan);
  keep(one, 60 * MINUTE, ACTIVE, onThePlan(one));
  keep(one, 5 * MINUTE, { kind: "turn-started", turn: 3 }, ...entries);
  return one;
}
const turnsEnded = (one: World): readonly number[] => entriesOf(one).flatMap((entry) => (entry.kind === "turn-ended" ? [entry.turn] : []));
const toldOf = (one: World): readonly string[] => runEntriesOf(one).flatMap((entry) => (entry.kind === "pending-action-told" ? [`${entry.action} ${entry.about}`] : []));
async function inWorld(one: World, then: (claude: ClaudeCode) => Promise<void>): Promise<void> {
  await using claude = session(SHIPPED, {}, one);
  await then(claude);
}

describe("the end of the orchestrator's turn", () => {
  test("it is held while an action is due, told of it in its own words, and the record says that a turn was told", async () => {
    const one = underWay(NOT_A_PLAN_YET, LATE);
    await inWorld(one, async (claude) => {
      expect(told(await turnEnds(claude))).toEqual(isHeldFor(LATE_IS_TOLD));
      expect([toldOf(one), turnsEnded(one)]).toEqual([[LATE_IS_TOLD[0]], []]);
      // The same turn, once it was held.
      expect(told(await turnEnds(claude, { stop_hook_active: true }))).toEqual(ENDED);
      expect([toldOf(one), turnsEnded(one)]).toEqual([[LATE_IS_TOLD[0]], [3]]);
      // A later turn, before the action has its next moment.
      keep(one, 0, { kind: "turn-started", turn: 4 });
      expect(told(await turnEnds(claude))).toEqual(ENDED);
      expect(turnsEnded(one)).toEqual([3, 4]);
    });
  }, LIMIT);
  test("it ends where the action came about less than a minute ago, and nothing was told", async () => {
    const one = underWay(NOT_A_PLAN_YET);
    keep(one, 20, LATE);
    await inWorld(one, async (claude) => expect(told(await turnEnds(claude))).toEqual(ENDED));
    expect([toldOf(one), turnsEnded(one)]).toEqual([[], [3]]);
  }, LIMIT);
  test("it ends where nothing is to be done, and a turn whose beginning was not seen leaves no end", async () => {
    const one = underWay(NOT_A_PLAN_YET);
    await inWorld(one, async (claude) => {
      for (const _ of [1, 2]) expect(told(await turnEnds(claude))).toEqual(ENDED);
    });
    expect(turnsEnded(one)).toEqual([3]);
  }, LIMIT);
  test("an agent that is done and could be stopped holds no turn", async () => {
    const one = underWay(NOT_A_PLAN_YET);
    agentAt(one, "w400", { brief: ["Files: src/own.ts"], left: "written" });
    await inWorld(one, async (claude) => expect(told(await turnEnds(claude))).toEqual(ENDED));
    expect(turnsEnded(one)).toEqual([3]);
  }, LIMIT);
  test("an agent that ended and owes its work holds it, and one the harness still runs does not", async () => {
    const one = underWay(NOT_A_PLAN_YET);
    const agent = agentAt(one, "w401", { left: "nothing" });
    const running = (...ids: readonly string[]) => ({ background_tasks: ids.map((id) => ({ id, type: "subagent", status: "running" })) });
    await inWorld(one, async (claude) => {
      expect(told(await turnEnds(claude, running(agent)))).toEqual(ENDED);
      expect(await turnEnds(claude, running("another"))).toMatchObject({ decision: "refused", context: [expect.stringContaining("w401")] });
    });
  }, LIMIT);
  test("it ends in a session that directs no run, and in one in which bionic is not active, whatever is due", async () => {
    for (const entries of [[ACTIVE], []] as const) {
      const one = repositoryWorld();
      keep(one, 5 * MINUTE, ...entries, { kind: "turn-started", turn: 1 }, LATE);
      await inWorld(one, async (claude) => expect(told(await turnEnds(claude))).toEqual(ENDED));
      expect(turnsEnded(one)).toEqual(entries.length === 0 ? [] : [1]);
    }
  }, LIMIT);
  test("it ends where the run is closed, though its plan is gone", async () => {
    const one = underWay(NOT_A_PLAN_YET, LATE);
    keepInRun(one, ago(MINUTE), [{ kind: "run-closed", how: "finished", reason: null }]);
    unlinkSync(planAt(one));
    await inWorld(one, async (claude) => expect(told(await turnEnds(claude))).toEqual(ENDED));
    expect(turnsEnded(one)).toEqual([3]);
  }, LIMIT);
});

describe("a run that cannot be read", () => {
  const WAYS: readonly (readonly [string, (one: World) => void, Parameters<typeof cannotBeRead>[0]])[] = [
    ["its plan is gone", (one) => unlinkSync(planAt(one)), { record: "read", plan: "absent" }],
    ["its plan may not be read", (one) => chmodSync(planAt(one), 0), { record: "read", plan: "not-read" }],
    ["its record has a damaged line", (one) => put(keptAt(one, runRecord.place, { run: RUN }), `${readFileSync(keptAt(one, runRecord.place, { run: RUN }), "utf8")}\n{}\n`), { record: "not-read", plan: "read" }],
    ["its beginning is gone", (one) => unlinkSync(keptAt(one, runBegun.place, { run: RUN })), { record: "absent", plan: "read" }],
  ];
  for (const [what, harm, facts] of WAYS) {
    test(`it holds the turn once where ${what}, and is told first and alone though an action is due`, async () => {
      const one = underWay(NOT_A_PLAN_YET, LATE);
      harm(one);
      await inWorld(one, async (claude) => {
        expect(told(await turnEnds(claude))).toEqual(cannotBeRead(facts));
        expect(told(await turnEnds(claude, { stop_hook_active: true }))).toEqual(ENDED);
      });
      expect(turnsEnded(one)).toEqual([3]);
    }, LIMIT);
  }
});

describe("a full test run that is due", () => {
  const COMMAND = "bun run check";
  const plan = (base: string): string => [
    "---", "scale: wave", "rigor: single", "working-branch: main", `base-sha: ${base}`, "regression: 1", "---", "## Tasks", "",
    "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
    "| T1 | 4 | build | dig the pond | — | 1 | AC-1 | src/pond.ts | — |", "",
  ].join("\n");
  /** The run at the step of the work, with its plan approved, and one commit on the branch past the one it began at. */
  function afterALanding(): { readonly one: World; readonly head: string } {
    const one = repositoryWorld();
    const base = readFileSync(join(one.git, "refs/heads/main"), "utf8").trim();
    beginRun(one, ago(60 * MINUTE), plan(base));
    put(join(one.project, ".bionic/config.yaml"), `regression-command: ${COMMAND}\n`);
    keepInRun(one, ago(50 * MINUTE), [...approvalOfPlan(one), { kind: "step-taken", step: 4 }]);
    keep(one, 60 * MINUTE, ACTIVE, onThePlan(one));
    return { one, head: committed(one.project, { "src/pond.ts": "1\n" }) };
  }

  test("it holds the turn, which is told the commit and the exact command, as they are at that moment", async () => {
    const { one, head } = afterALanding();
    await inWorld(one, async (claude) => {
      expect(told(await turnEnds(claude))).toEqual(isHeldFor([`full-test-run-is-told ${head}`, worded("full-test-run-is-told", { run: "full", commit: head, command: COMMAND })]));
      // Another landing makes it due on another commit, and that is read anew.
      const next = committed(one.project, { "src/pond.ts": "2\n" });
      expect(told(await turnEnds(claude))).toEqual(isHeldFor([`full-test-run-is-told ${next}`, worded("full-test-run-is-told", { run: "full", commit: next, command: COMMAND })]));
    });
  }, LIMIT);
});

describe("the end of a turn where the store cannot be read or written", () => {
  const FAILED = [[{ tool: "turn-end", came: "failure" }], "none"];
  const came = ({ entries, decision }: Heard): readonly unknown[] => [entries, decision];
  test("with the session's record damaged the fault is told and the turn ends", async () => {
    const one = underWay(NOT_A_PLAN_YET, LATE);
    keepLines(one, ["{}\n"]);
    await inWorld(one, async (claude) => {
      for (const _ of [1, 2]) expect(came(await turnEnds(claude))).toEqual(FAILED);
    });
  }, LIMIT);
  test("where the rules cannot be asked the fault is told, and the turn is noted as over, as it is", async () => {
    const one = underWay(NOT_A_PLAN_YET, LATE);
    const sessions = join(one.git, "bionic-3/sessions");
    chmodSync(sessions, 0o300);
    await inWorld(one, async (claude) => expect(came(await turnEnds(claude))).toEqual(FAILED));
    chmodSync(sessions, 0o700);
    expect(turnsEnded(one)).toEqual([3]);
  }, LIMIT);
  test("a hold that cannot be noted in the run's record stands", async () => {
    const one = underWay(NOT_A_PLAN_YET, LATE);
    chmodSync(keptAt(one, runRecord.place, { run: RUN }), 0o400);
    await inWorld(one, async (claude) => {
      for (const _ of [1, 2]) expect(told(await turnEnds(claude))).toEqual(isHeldFor(LATE_IS_TOLD));
    });
    expect(toldOf(one)).toEqual([]);
  }, LIMIT);
});

// ---- what the harness hands over

describe("the events that carry no tool call id", () => {
  test("each of the four is read and answered", async () => {
    await using claude = session(SHIPPED, {}, repositoryWorld());
    for (const name of ["agent-turn-end", "permission-request", "command-page-expanded", "session-start-again"] as const) {
      expect(Object.keys(SAMPLES[name])).not.toContain("tool_use_id");
      expect((await reported(claude, name)).entries).toContainEqual({ tool: name, came: "answer" });
    }
  }, LIMIT);
  test("the session is the one the event names, where the environment names another", async () => {
    const one = worldOfAgents();
    await using claude = session(SHIPPED, { env: { CLAUDE_CODE_SESSION_ID: "another-session" } }, one);
    const agent = agentAt(one, "w500", { left: "nothing" });
    expect(told(await agentEnds(claude, agent))).toEqual(isHeldBy([owes("w500", "missing")]));
    expect(entriesOf(one).at(-1)).toEqual({ kind: "told", what: "no-turn-end-before-delivery", about: agent });
  }, LIMIT);
});
