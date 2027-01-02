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
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { type Answer as Compared, shellAnswers } from "./compare/tool.ts";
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
  "has an entry that is closed, and changed a file it was not given": () => ({ is: "closed", brief: ["Files: src/own.ts"], left: "nothing", changed: ["src/other.ts"] }),
};
/** Where the released shell holds an agent otherwise, and why. */
const DIFFERENT: Readonly<Record<string, string>> = {
  "was held for its file before, and now changed one it was not given": "an agent is held once for each of the two things, and not once for both",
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
  test("a report that names no agent is answered, and touches nobody's slot", async () => {
    const agent = agentAt(one, "w206", { left: "nothing" });
    expect(told(await claude.happened("SubagentStop", "bionic:implementor", { session_id: SESSION, agent_type: "bionic:implementor", stop_hook_active: false, last_assistant_message: "Done." }))).toEqual(ENDS);
    expect([slotStands(agent), endsOf(agent)]).toEqual([true, 0]);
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
  test("an agent the harness runs no more, whose entry is open, holds it, and one it still runs does not", async () => {
    const one = underWay(NOT_A_PLAN_YET);
    const agent = agentAt(one, "w401", { left: "nothing" });
    const running = (...ids: readonly string[]) => ({ background_tasks: ids.map((id) => ({ id, type: "subagent", status: "running" })) });
    await inWorld(one, async (claude) => {
      expect(told(await turnEnds(claude, running(agent)))).toEqual(ENDED);
      expect(told(await turnEnds(claude, running()))).toEqual(isHeldFor(["gone-agent-is-recorded w401", worded("gone-agent-is-recorded", { agent: "w401", process: "" })]));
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

describe("a question that stood on the screen as the turn ended", () => {
  const asked = (reply: string, sentence: string) => ({ kind: "reply-awaited", reply: idOf("reply", reply), turn: 3, digest: idOf("digest", "d".repeat(64)), replies: ["yes"], sentence, replyLine: `Reply: yes, ${reply}` }) as const;
  const [DEEP, WIDE] = [asked("r1", "Is it deep?"), asked("r2", "Is it wide?")];
  const shows = (...all: readonly Pick<typeof DEEP, "sentence" | "replyLine">[]) => ({ last_assistant_message: all.map(({ sentence, replyLine }) => `${sentence}\n${replyLine}`).join("\n") });
  const shownIn = (one: World): readonly unknown[] => runEntriesOf(one).filter(({ kind }) => kind === "reply-shown");
  const mark = ({ reply }: Pick<typeof DEEP, "reply">) => ({ kind: "reply-shown", reply });
  function withQuestions(...entries: readonly Told[]): World {
    const one = underWay(NOT_A_PLAN_YET, ...entries);
    keepInRun(one, ago(4 * MINUTE), [DEEP, WIDE]);
    return one;
  }

  test("is marked in the run's record, each by itself, and a second end of a turn adds no mark", async () => {
    const one = withQuestions();
    await inWorld(one, async (claude) => {
      expect(told(await turnEnds(claude, shows(WIDE)))).toEqual(ENDED);
      expect(shownIn(one)).toEqual([mark(WIDE)]);
      for (const _ of [1, 2]) expect(told(await turnEnds(claude, shows(DEEP, WIDE)))).toEqual(ENDED);
    });
    expect(shownIn(one)).toEqual([mark(WIDE), mark(DEEP)]);
  }, LIMIT);
  test("is marked where the beginning of the turn was not seen, and where the rules cannot be asked", async () => {
    const one = withQuestions();
    keep(one, 3 * MINUTE, { kind: "turn-ended", turn: 3 });
    const sessions = join(one.git, "bionic-3/sessions");
    await inWorld(one, async (claude) => {
      expect(told(await turnEnds(claude, shows(WIDE)))).toEqual(ENDED);
      chmodSync(sessions, 0o300);
      expect((await turnEnds(claude, shows(DEEP))).entries).toEqual([{ tool: "turn-end", came: "failure" }]);
    });
    chmodSync(sessions, 0o700);
    expect(shownIn(one)).toEqual([mark(WIDE), mark(DEEP)]);
  }, LIMIT);
  test("is not marked while the turn is held, for it goes on, and is by the message the turn then ends on", async () => {
    const one = withQuestions(LATE);
    await inWorld(one, async (claude) => {
      expect(told(await turnEnds(claude, shows(DEEP)))).toEqual(isHeldFor(LATE_IS_TOLD));
      expect(shownIn(one)).toEqual([]);
      expect(told(await turnEnds(claude, { stop_hook_active: true, ...shows(WIDE) }))).toEqual(ENDED);
    });
    expect(shownIn(one)).toEqual([mark(WIDE)]);
  }, LIMIT);
  test("is not marked in a run that is closed or that another session directs", async () => {
    for (const entry of [{ kind: "run-closed", how: "finished", reason: null }, { kind: "orchestrator-named", session: idOf("session", "another-session"), direction: { how: "typed-command", said: "go on" } }] as const) {
      const one = withQuestions();
      keepInRun(one, ago(MINUTE), [entry]);
      await inWorld(one, async (claude) => expect(told(await turnEnds(claude, shows(DEEP)))).toEqual(ENDED));
      expect([shownIn(one), turnsEnded(one)]).toEqual([[], [3]]);
    }
  }, LIMIT);
  test("where the mark cannot be written the fault is told and the turn is noted as over, as it is, and a later end marks it", async () => {
    const one = withQuestions();
    const record = keptAt(one, runRecord.place, { run: RUN });
    chmodSync(record, 0o400);
    await inWorld(one, async (claude) => {
      const { entries, decision } = await turnEnds(claude, shows(DEEP));
      expect<readonly unknown[]>([entries, decision, shownIn(one), turnsEnded(one)]).toEqual([[{ tool: "turn-end", came: "failure" }], "none", [], [3]]);
      chmodSync(record, 0o600);
      expect(told(await turnEnds(claude, shows(DEEP)))).toEqual(ENDED);
    });
    expect(shownIn(one)).toEqual([mark(DEEP)]);
  }, LIMIT);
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

describe("the end of an agent's turn beside the shell", () => {
  type Made = (typeof cases)[number];
  const RULES = [["LANDING DIFF OUTSIDE Files: — ", "no-turn-end-with-undeclared-files"], ["LANDING CONTRACT UNMET — ", "no-turn-end-before-delivery"]] as const;
  /** What a line of a brief is called in a row of the shell's list. */
  const MEMBERS: Readonly<Record<string, string>> = { "Done marker": "done", "Progress artifact": "progress", Cadence: "cadence", "Subprocess claim": "claims", "Deliverable-waiver": "waiver", Files: "files" };

  /** A case as the shell's own files have it: the row of the agent, its marks, and what it left. */
  function filesOf({ k, brief = [], left, changed = [], given = [], is, heldBy = [] }: Made): Readonly<Record<string, string>> {
    const said = (brief ?? []).map((line) => { const [word = "", value = ""] = line.split(": "); return [MEMBERS[word] ?? word, value] as const; });
    const row = [
      "status=identified", `session=${SESSION}`, `name=${k}`, `agent_id=a-${k}`, `launched_at=${ago(30 * MINUTE)}`, "subagent_type=implementor", `teammate_id=${k}@team`, `tool_use_id=call-${k}`, "plan=none",
      `deliverable=${brief === null || said.some(([member]) => member === "waiver") ? "" : artifactOf(k)}`, ...said.map(([member, value]) => `${member}=${member === "files" ? [value, ...given].join(",") : member === "claims" ? "sleep 9797" : value}`),
    ];
    const marks = heldBy.map(() => `landing-swept/v1|at=${ago(10 * MINUTE)}|session=${SESSION}|name=${k}|agent_id=a-${k}|state=UNMET\n`);
    return {
      "row": is === "on no list" ? "" : `${row.join("\t")}\n`, "marks": marks.join(""), [`.bionic/tmp/engaged-${SESSION}.state`]: "", "conversation.jsonl": "",
      ...(left === "nothing" || left === undefined ? {} : { [artifactOf(k)]: left === "empty" ? "" : "done\n" }), ...(left === "older" ? { older: artifactOf(k) } : {}),
      ...(is === "closed" ? { [`.bionic/tmp/sweeper-${SESSION}.state`]: `sweeper-ledger/v1|event=ack|name=${k}|at=${ago(10 * MINUTE)}|by=human|reason=abandoned\n` } : {}),
      ...(said.some(([member]) => member === "progress") ? { [artifactOf(`${k}-progress`)]: "at work\n" } : {}), ...(said.some(([member]) => member === "claims") ? { waited: "" } : {}),
      ...(changed.length === 0 ? {} : { changed: changed.map((path) => `${path}\n`).join("") }),
    };
  }
  let asked: Promise<readonly Compared<Made, readonly string[]>[]> | undefined;
  const shell = (): Promise<readonly Compared<Made, readonly string[]>[]> => (asked ??= shellAnswers<Made, readonly string[]>({
    commit: FINAL_BUILD, load: ["payload/scripts/lib/roster.sh"], inputs: cases, parts: 4,
    ask: `
      export GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.invalid GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.invalid
      git init -q -b main . && git commit -q --allow-empty -m first
      list=.bionic/tmp/roster-${SESSION}.state; roster_header > "$list"
      while IFS=$'\\t' read -r -a words; do roster_row "\${words[@]}" >> "$list"; done < row
      cat marks >> "$list"
      [ ! -f older ] || touch -t 202001010000 "$(cat older)"
      if [ -f changed ]; then
        git worktree add -q -b task ".worktrees/$1" main
        while read -r path; do mkdir -p ".worktrees/$1/$(dirname "$path")"; echo 1 > ".worktrees/$1/$path"; done < changed
        git -C ".worktrees/$1" add -A; git -C ".worktrees/$1" commit -q -m work
      fi
      sent="$(jq -c --arg folder "$PWD" '.cwd = $folder | .transcript_path = $folder + "/conversation.jsonl"')"
      [ ! -f waited ] || { sleep 9797 > /dev/null 2>&1 & waited=$!; }
      printf '%s' "$sent" | env -u CLAUDE_PROJECT_DIR -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CONFIG_DIR bash "$SHELL_TREE/hooks/stop.sh"; code=$?
      [ -z "\${waited:-}" ] || kill "$waited"
      return $code`,
    given: (made) => ({
      args: [made.k], files: filesOf(made),
      input: JSON.stringify({ hook_event_name: "SubagentStop", session_id: SESSION, agent_id: `a-${made.k}`, agent_type: "bionic:implementor", stop_hook_active: made.heldBefore === true, last_assistant_message: "Done." }),
    }),
    read: ({ out, err, rc }) => {
      if (rc === 0) return out === "" && err === "" ? [] : [`${out}${err}`];
      const held = err.split("\n").flatMap((line) => RULES.flatMap(([words, rule]) => (line.includes(words) ? [rule] : [])));
      return rc === 2 && held.length > 0 ? held : [`${rc}: ${err}`];
    },
  }));

  for (const { what, k, held = [] } of cases) {
    const why = DIFFERENT[what];
    test(`an agent that ${what}: ${why === undefined ? "both answer alike" : `the shell lets it end, and we hold it, since ${why}`}`, async () => {
      const says = (await shell()).find(({ input }) => input.k === k)?.value;
      expect(says).toEqual(why === undefined ? held.map(({ rule }) => rule) : []);
    }, 400_000);
  }
});

describe("the end of the orchestrator's turn beside the shell", () => {
  interface Made {
    readonly what: string;
    readonly plan: "read" | "not-read" | "absent";
    readonly heldBefore: boolean;
    /** Whether the shell holds it. We hold it where the plan is not to be read, and where it is gone. */
    readonly shell: boolean;
    readonly ours: boolean;
  }
  const MADE: readonly Made[] = [
    { what: "its plan can be read and nothing is due", plan: "read", heldBefore: false, shell: false, ours: false },
    { what: "its plan may not be read", plan: "not-read", heldBefore: false, shell: true, ours: true },
    { what: "its plan may not be read, and the turn was held once", plan: "not-read", heldBefore: true, shell: false, ours: false },
    // The shell takes a run whose plan is gone for a closed one.
    { what: "its plan is gone", plan: "absent", heldBefore: false, shell: false, ours: true },
  ];
  let asked: Promise<readonly Compared<Made, boolean>[]> | undefined;
  const shell = (): Promise<readonly Compared<Made, boolean>[]> => (asked ??= shellAnswers<Made, boolean>({
    commit: FINAL_BUILD, load: [], inputs: MADE,
    ask: `
      git init -q .
      printf 'plan=%s/.bionic/docs/plans/pond.plan.md\\n' "$PWD" > .bionic/tmp/engaged-${SESSION}.state
      [ "$1" != not-read ] || chmod 000 .bionic/docs/plans/pond.plan.md
      sent="$(jq -c --arg folder "$PWD" '.cwd = $folder | .transcript_path = $folder + "/conversation.jsonl"')"
      printf '%s' "$sent" | env -u CLAUDE_PROJECT_DIR -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CONFIG_DIR bash "$SHELL_TREE/hooks/stop.sh"`,
    given: ({ plan, heldBefore }) => ({
      args: [plan],
      files: { ".bionic/tmp/kept": "", ".bionic/docs/plans/kept": "", "conversation.jsonl": "", ...(plan === "absent" ? {} : { ".bionic/docs/plans/pond.plan.md": "---\ncanonical_sdlc_version: 15\nscale: wave\nsdlc-step: 4\n---\n# The pond\n" }) },
      input: JSON.stringify({ hook_event_name: "Stop", session_id: SESSION, stop_hook_active: heldBefore, last_assistant_message: "Done.", background_tasks: [] }),
    }),
    read: ({ out, err, rc }) => {
      const said = `${out}${err}`;
      if (rc === 0 && said === "") return false;
      if (said.includes("the bound plan cannot be read")) return true;
      throw new Error(`the shell gave ${rc}: ${said}`);
    },
  }));
  for (const made of MADE) {
    test(`where ${made.what} ${made.shell === made.ours ? `both ${made.ours ? "hold it" : "let it end"}` : "the shell lets it end, and we hold it"}`, async () => {
      expect((await shell()).find(({ input }) => input.what === made.what)?.value).toBe(made.shell);
      const one = underWay(NOT_A_PLAN_YET);
      if (made.plan === "not-read") chmodSync(planAt(one), 0);
      if (made.plan === "absent") unlinkSync(planAt(one));
      await inWorld(one, async (claude) => expect((await turnEnds(claude, { stop_hook_active: made.heldBefore })).decision).toBe(made.ours ? "refused" : "none"));
    }, 400_000);
  }
});
