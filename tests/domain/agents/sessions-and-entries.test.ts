// Who is at work in a session: what its entries add up to, which agent a message reaches, and each rule on a session, its activation and
// its agents, with a case it speaks on and a case it lets pass.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { AgentStartCall } from "../../../payload/ts/core/calls.ts";
import type { AgentId, RunName, SessionId, TaskId, ToolCallId } from "../../../payload/ts/core/ids.ts";
import { agentOfMessage, agentsHeld, beforeTheStart, entryOfAgent, filesAdded, filesHeld, isOpen } from "../../../payload/ts/domain/agents/entries.ts";
import { isReadOnly, roleOf } from "../../../payload/ts/domain/agents/roles.ts";
import * as declared from "../../../payload/ts/domain/agents/rules.ts";
import { isActive, type KeptOfSessions, recordsToRead, sessionState } from "../../../payload/ts/domain/agents/session-state.ts";
import { noUnlistedStopOfListedAgent } from "../../../payload/ts/domain/agents/stops.ts";
import type { AgentEntry, JoinedAgentEntry, SessionState } from "../../../payload/ts/domain/agents/types.ts";
import type { AgentJoin } from "../../../payload/ts/formats/claims/agent-join.ts";
import type { ChangeResult } from "../../../payload/ts/formats/change.ts";
import type { SessionEntry } from "../../../payload/ts/formats/records/session-record.ts";
import { wordings } from "../../../payload/ts/messages/rules/agents.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, type Place, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";
import { some } from "../../support/seeded.ts";

// ---- made values

const session = (name: string): SessionId => idOf("session", name);
const call = (name: string): ToolCallId => idOf("tool-call", name);
const agent = (name: string): AgentId => idOf("agent", name);
const task = (name: string): TaskId => idOf("task", name);
const RUN: RunName = idOf("run", "run-1");
const OTHER_RUN: RunName = idOf("run", "run-2");
const OWN = session("own");
const FIRST = session("first");
const MIDDLE = session("middle");
const LAST = session("last");

type Told = SessionEntry["entry"];
type Of<Kind extends Told["kind"]> = Extract<Told, { readonly kind: Kind }>;
const core = (pid: number): SessionEntry["core"] => ({ pid, startedAt: at(-10) });
const added = (by: SessionId, seconds: number, entry: Told): SessionEntry => ({ at: at(seconds), core: core(7), session: by, call: null, override: null, entry });
const started = (name: string, more: Partial<Of<"agent-started">> = {}): Of<"agent-started"> => ({
  kind: "agent-started", agentCall: call(`call-${name}`), name, role: "bionic:implementor", run: RUN, task: null, worktree: null, brief: null, ...more,
});
const closed = (name: string, how: Of<"agent-entry-closed">["how"] = "closed"): Told => ({ kind: "agent-entry-closed", agentCall: call(`call-${name}`), how });
const openedAgain = (name: string): Told => ({ kind: "agent-entry-opened-again", agentCall: call(`call-${name}`) });
const takenOver = (name: string, from: SessionId): Told => ({ kind: "agent-adopted", agentCall: call(`call-${name}`), from, reason: null });
const moreTime = (name: string, minutes: number | null): Told => ({ kind: "agent-time-extended", agentCall: call(`call-${name}`), minutes, reason: "slow" });
const moreFiles = (name: string, files: readonly string[]): Told => ({ kind: "agent-files-added", agentCall: call(`call-${name}`), files: [...files], reason: "found" });

type Entries = readonly (readonly [number, Told])[];
/** What stands in the records, and who was joined. */
interface Made {
  readonly own?: Entries;
  readonly first?: Entries;
  readonly middle?: Entries;
  readonly last?: Entries;
  /** The agents that were joined: the start's name, the agent's id and the second. */
  readonly joined?: readonly (readonly [string, string, number])[];
}
const recordOf = (by: SessionId, record: Entries): readonly SessionEntry[] => record.map(([seconds, entry]) => added(by, seconds, entry));
function kept({ own = [], first, middle, last, joined = [] }: Made): KeptOfSessions {
  const others = [[FIRST, first], [MIDDLE, middle], [LAST, last]] as const;
  return {
    records: new Map([[OWN, recordOf(OWN, own)], ...others.flatMap(([id, record]) => (record === undefined ? [] : [[id, recordOf(id, record)] as const]))]),
    joins: new Map(joined.map(([name, id, seconds]): [ToolCallId, AgentJoin] => [call(`call-${name}`), { at: at(seconds), core: core(7), session: OWN, agent: agent(id) }])),
    used: new Map(),
  };
}
const stateOf = (made: Made, of: SessionId = OWN): SessionState => sessionState(of, kept(made));
function entryOf(state: SessionState, name: string): AgentEntry {
  const found = state.agents.entries.get(call(`call-${name}`));
  if (found === undefined) throw new Error(`no entry of ${name}`);
  return found;
}
const entriesOf = (made: Made): readonly AgentEntry[] => [...stateOf(made).agents.entries.values()];
/**
 * A session that comes back after another took its agent. Its record leads to no other, so its own state says what it last knew: the
 * agent is its own and open. Only the other's state says more.
 */
function afterTaking(start: Of<"agent-started">, ...since: Entries): { readonly session: SessionState; readonly others: readonly SessionState[] } {
  const own: Entries = [[1, start]];
  const joined = [["one", "a1", 2]] as const;
  return { session: stateOf({ own, joined }), others: [stateOf({ own, first: [[3, takenOver("one", OWN)], ...since], joined }, FIRST)] };
}

// ---- what a session's entries add up to

describe("STATE", () => {
  test("a session with no entry is no active one and has nothing in it", () => {
    const none = sessionState(OWN, { records: new Map(), joins: new Map(), used: new Map() });
    expect(none).toEqual({
      session: OWN, activated: null, plan: null, turn: null, endedTurn: null, agents: { entries: new Map(), notToldApart: [], startedWithoutId: null },
      stopRequests: [], questions: [], failureShown: null, failingCommandReported: null, failingCommandsUnreported: [],
    });
    expect(isActive(none)).toBe(false);
  });

  test("the first activation stands, the last plan, the turn until it ends, and each question until it is closed", () => {
    const question = (name: string) => idOf("open-question", name);
    const own: Entries = [
      [1, { kind: "session-activated", page: "canonical-sdlc" }], [2, { kind: "session-activated", page: "bionic:canonical-sdlc" }],
      [3, { kind: "session-plan-set", plan: "/a/plan.md", run: null }], [4, { kind: "session-plan-set", plan: "/b/plan.md", run: RUN }],
      [5, { kind: "turn-started", turn: 1 }], [6, { kind: "turn-ended", turn: 1 }], [7, { kind: "turn-started", turn: 2 }],
      [8, { kind: "open-question-asked", question: question("q1"), words: "one" }], [9, { kind: "open-question-asked", question: question("q2"), words: "two" }],
      [10, { kind: "open-question-closed", question: question("q1"), how: "answered" }],
    ];
    const state = stateOf({ own });
    expect(isActive(state)).toBe(true);
    expect(state.activated).toEqual({ at: at(1), page: "canonical-sdlc" });
    expect(state.plan).toEqual({ at: at(4), plan: "/b/plan.md", run: RUN });
    expect(state.turn).toBe(2);
    expect(state.questions).toEqual([{ at: at(9), question: question("q2"), words: "two" }]);
    expect(stateOf({ own: [...own, [11, { kind: "turn-ended", turn: 2 }]] }).turn).toBeNull();
    // The end of an earlier turn that is written late ends no later one.
    expect(stateOf({ own: [...own, [11, { kind: "turn-ended", turn: 1 }]] }).turn).toBe(2);
  });

  test("the turn that started last is the one that ended, and while it goes on or where it was broken off there is none", () => {
    const own: Entries = [[1, { kind: "turn-started", turn: 1 }], [2, { kind: "turn-ended", turn: 1 }]];
    const ended = (...more: Entries): readonly (number | null)[] => { const { turn, endedTurn } = stateOf({ own: [...own, ...more] }); return [turn, endedTurn]; };
    expect(ended()).toEqual([null, 1]);
    expect(ended([3, { kind: "turn-started", turn: 2 }])).toEqual([2, null]);
    expect(ended([3, { kind: "turn-started", turn: 2 }], [4, { kind: "turn-ended", turn: 2 }])).toEqual([null, 2]);
    expect(ended([3, { kind: "turn-started", turn: 2 }], [4, { kind: "turn-started", turn: 3 }], [5, { kind: "turn-ended", turn: 3 }])).toEqual([null, 3]);
  });

  test("the latest failure and the latest report of the command that must fail are kept, and a stop request with its use", () => {
    const request = idOf("stop-request", "s1");
    const own: Entries = [
      [1, { kind: "failure-shown", shellCall: call("c1"), exitLine: "Exit code 1" }], [2, { kind: "failure-shown", shellCall: call("c2"), exitLine: "Exit code 2" }],
      [3, { kind: "failing-command-reported", shellCall: call("c3"), as: "passed" }], [4, { kind: "failing-command-reported", shellCall: call("c4"), as: "failed" }],
      ...["c3", "c6", "c7"].map((one) => [4, { kind: "failing-command-intended", shellCall: call(one) }] as const),
      [5, { kind: "stop-requested", request, agent: agent("a1"), listed: false, reason: "done" }],
    ];
    const state = stateOf({ own });
    expect(state.failureShown).toEqual({ at: at(2), shellCall: call("c2"), exitLine: "Exit code 2" });
    expect(state.failingCommandReported).toEqual({ at: at(4), shellCall: call("c4"), as: "failed" });
    expect(state.failingCommandsUnreported).toEqual([call("c6"), call("c7")]);
    expect(state.stopRequests).toEqual([{ at: at(5), request, agent: agent("a1"), listed: false, reason: "done", used: null }]);
    const use = { at: at(6), core: core(7), session: OWN, call: call("c5"), agent: agent("a1") };
    expect(sessionState(OWN, { ...kept({ own }), used: new Map([[request, use]]) }).stopRequests.map(({ used }) => used)).toEqual([use]);
  });
});

describe("ENTRIES", () => {
  const two: Entries = [[1, started("one")], [2, started("two", { name: null, role: null })]];

  test("an entry is made under the id of its call and keeps the name that call gave, where it gave one", () => {
    const state = stateOf({ own: two });
    expect([...state.agents.entries.keys()]).toEqual([call("call-one"), call("call-two")]);
    expect(entryOf(state, "one")).toEqual({
      at: at(1), agentCall: call("call-one"), name: "one", role: "bionic:implementor", run: RUN, task: null, worktree: null, brief: null,
      joined: null, state: { is: "starting" }, moreTime: [], moreFiles: [], takenOver: [],
    });
    expect(entryOf(state, "two").name).toBeNull();
  });
  test("a start that is recorded twice under one call is the start it was first", () => {
    const again = stateOf({ own: [...two, [6, started("one", { name: "other" })]] });
    expect([...again.agents.entries.keys()]).toEqual([call("call-one"), call("call-two")]);
    expect(entryOf(again, "one")).toMatchObject({ at: at(1), name: "one" });
  });

  test("the agent's id joins the entry of its own call and no other", () => {
    const state = stateOf({ own: two, joined: [["two", "a2", 3]] });
    expect(entryOf(state, "two").joined).toEqual({ agent: agent("a2"), at: at(3) });
    expect(entryOf(state, "two").state).toEqual({ is: "working" });
    expect(entryOf(state, "one")).toMatchObject({ joined: null, state: { is: "starting" } });
    expect(entryOfAgent(agent("a2"), state.agents.entries.values())?.agentCall).toBe(call("call-two"));
    expect(entryOfAgent(agent("a1"), state.agents.entries.values())).toBeNull();
  });

  test("an entry is open until it is closed, in whichever way", () => {
    for (const how of ["ended", "closed", "confirmed-stopped"] as const) {
      const state = stateOf({ own: [...two, [5, closed("one", how)]], joined: [["one", "a1", 2]] });
      expect(entryOf(state, "one").state).toEqual({ is: how, at: at(5) });
      expect([isOpen(entryOf(state, "one")), isOpen(entryOf(state, "two"))]).toEqual([false, true]);
    }
  });

  test("an entry whose start was refused after it was made is no agent's, in this session and for every other", () => {
    const own: Entries = [...two, [3, closed("two", "not-started")]];
    expect(entriesOf({ own: two }).map(({ agentCall }) => agentCall)).toEqual([call("call-one"), call("call-two")]);
    expect(entriesOf({ own }).map(({ agentCall }) => agentCall)).toEqual([call("call-one")]);
    expect(agentsHeld([stateOf({ own: [] }), stateOf({ first: own }, FIRST)]).map(({ entry }) => entry.agentCall)).toEqual([call("call-one")]);
  });

  test("before a start stand the entries the record held until then, by its order and whatever their seconds", () => {
    const state = stateOf({ own: [[9, started("one")], [1, started("two")], [1, started("three")]] });
    const before = (name: string) => [...beforeTheStart(call(`call-${name}`), state).agents.entries.keys()];
    expect([before("one"), before("two"), before("three")]).toEqual([[], [call("call-one")], [call("call-one"), call("call-two")]]);
    expect(() => before("four")).toThrow("the record of the session holds no start under call-four");
  });

  test("more time and more files are each kept in their order, and the files they add up to are named once", () => {
    const state = stateOf({ own: [...two, [3, moreTime("one", 90)], [4, moreFiles("one", ["a", "b"])], [5, moreTime("one", null)], [6, moreFiles("one", ["b", "c"])]] });
    expect(entryOf(state, "one").moreTime).toEqual([{ at: at(3), agentCall: call("call-one"), minutes: 90, reason: "slow" }, { at: at(5), agentCall: call("call-one"), minutes: null, reason: "slow" }]);
    expect(filesAdded(entryOf(state, "one"))).toEqual(["a", "b", "c"]);
    expect(filesAdded(entryOf(state, "two"))).toEqual([]);
    expect(filesHeld(entryOf(state, "one"), ["z", "b", "z"])).toEqual(["z", "b", "a", "c"]);
    expect(filesHeld(entryOf(state, "two"), ["z"])).toEqual(["z"]);
  });

  const AFTER_THE_CLOSE: readonly (readonly [string, Told])[] = [
    ["more time", moreTime("one", 90)], ["more files", moreFiles("one", ["a"])], ["a session that takes the agent over", takenOver("one", FIRST)],
    ["a second start under the same call", started("one")], ["another agent under the same name", started("three", { name: "one" })], ["another core", { kind: "core-started", bionic: "3.0.0", harness: "2.1.0", startedBy: { process: core(8), program: "claude" } }],
    ["a new turn", { kind: "turn-started", turn: 9 }], ["a message to another agent", openedAgain("two")], ["a request that it stop", { kind: "stop-requested", request: idOf("stop-request", "s1"), agent: agent("a1"), listed: true, reason: "done" }],
  ];
  test("a closed entry is opened again by an admitted message to its agent", () => {
    const own: Entries = [...two, [5, closed("one")], [6, openedAgain("one")]];
    expect(entryOf(stateOf({ own, joined: [["one", "a1", 2]] }), "one").state).toEqual({ is: "working" });
    expect(entryOf(stateOf({ own: [...own, [7, closed("one", "ended")]], joined: [["one", "a1", 2]] }), "one").state).toEqual({ is: "ended", at: at(7) });
  });
  for (const [what, entry] of AFTER_THE_CLOSE) {
    test(`a closed entry stays closed after ${what}`, () => {
      const state = stateOf({ own: [...two, [5, closed("one")], [6, entry]], first: [], joined: [["one", "a1", 2], ["two", "a2", 2]] });
      expect(entryOf(state, "one").state).toEqual({ is: "closed", at: at(5) });
    });
  }

  test("agents whose starts could not be told apart are kept as they were reported", () => {
    const entry: Of<"agents-not-told-apart"> = { kind: "agents-not-told-apart", agentCalls: [call("call-one"), call("call-two")], agent: agent("a3") };
    const state = stateOf({ own: [...two, [3, entry]] });
    expect(state.agents.notToldApart).toEqual([{ at: at(3), agentCalls: entry.agentCalls, agent: agent("a3") }]);
    expect(entryOfAgent(agent("a3"), state.agents.entries.values())).toBeNull();
  });

  test("a start that was reported without an id stands until another core starts in the session", () => {
    const own: Entries = [[1, { kind: "agent-started-without-id" }]];
    const another: Told = { kind: "core-started", bionic: "3.0.0", harness: "2.1.0", startedBy: { process: core(8), program: "claude" } };
    expect(stateOf({ own }).agents.startedWithoutId).toEqual({ at: at(1) });
    expect(stateOf({ own: [...own, [2, another]] }).agents.startedWithoutId).toBeNull();
    expect(stateOf({ own: [[0, another], ...own] }).agents.startedWithoutId).toEqual({ at: at(1) });
  });
});

describe("TAKEN OVER", () => {
  test("an agent of another session stands in the list with its start, its join and all that was said of it in both records", () => {
    const made: Made = {
      first: [[1, started("one")], [2, moreFiles("one", ["a"])], [3, started("other")]],
      own: [[4, started("mine")], [5, takenOver("one", FIRST)], [6, moreFiles("one", ["b"])]], joined: [["one", "a1", 2]],
    };
    const state = stateOf(made);
    expect([...state.agents.entries.keys()].toSorted()).toEqual([call("call-mine"), call("call-one")]);
    expect(entryOf(state, "one")).toMatchObject({ at: at(1), name: "one", joined: { agent: agent("a1") }, takenOver: [{ at: at(5), from: FIRST }] });
    expect(filesAdded(entryOf(state, "one"))).toEqual(["a", "b"]);
    // What the later session closes is closed in the first session's list too, for it is one entry.
    expect(entryOf(stateOf({ ...made, own: [...(made.own ?? []), [7, closed("one")]] }, FIRST), "one").state).toEqual({ is: "closed", at: at(7) });
  });

  test("without the record its start stands in, the agent has no entry, and that record is named as one to read", () => {
    const made: Made = { own: [[5, takenOver("one", FIRST)]], joined: [["one", "a1", 2]] };
    expect(stateOf(made).agents.entries.size).toBe(0);
    expect(recordsToRead(OWN, kept(made).records)).toEqual([FIRST]);
    expect(recordsToRead(OWN, kept({ ...made, first: [[1, started("one")]] }).records)).toEqual([]);
    expect(recordsToRead(OWN, new Map())).toEqual([OWN]);
  });

  test("an agent taken over twice is followed to the session that started it, and one taken back does not lead round for ever", () => {
    const own: Entries = [[9, takenOver("one", MIDDLE)]];
    const middle: Entries = [[5, takenOver("one", FIRST)], [6, moreFiles("one", ["m"])]];
    expect(recordsToRead(OWN, kept({ own, middle }).records)).toEqual([FIRST]);
    const state = stateOf({ own, middle, first: [[1, started("one")]] });
    expect(filesAdded(entryOf(state, "one"))).toEqual(["m"]);
    expect(entryOf(state, "one").takenOver.map(({ from }) => from)).toEqual([FIRST, MIDDLE]);
    const round = kept({ own: [[1, started("one")], [9, takenOver("one", MIDDLE)]], middle: [[5, takenOver("one", OWN)]] });
    expect(recordsToRead(OWN, round.records)).toEqual([]);
    expect([...sessionState(OWN, round).agents.entries.keys()]).toEqual([call("call-one")]);
  });

  test("a record's own order holds where its clock went back, and the earlier session's entry comes first in one second", () => {
    expect(entryOf(stateOf({ own: [[1, started("one")], [9, closed("one")], [4, openedAgain("one")]], joined: [["one", "a1", 2]] }), "one").state).toEqual({ is: "working" });
    expect(entryOf(stateOf({ first: [[1, started("one")], [5, closed("one")]], own: [[5, takenOver("one", FIRST)], [5, openedAgain("one")]], joined: [["one", "a1", 2]] }), "one").state).toEqual({ is: "working" });
  });
});

describe("MESSAGE", () => {
  const joined = [["one", "a1", 10], ["two", "a2", 12], ["three", "a3", 11]] as const;
  const own: Entries = [[1, started("one", { name: "writer" })], [2, started("two", { name: "writer" })], [3, started("three", { name: "reader" })], [4, started("four", { name: "waiting" })]];
  const reached = (made: Made, recipient: string, run: RunName | null = RUN): string | null => agentOfMessage(recipient, run, entriesOf(made))?.joined.agent ?? null;

  test("an id maps to the entry joined to it, closed or open", () => {
    expect(reached({ own, joined }, "a1")).toBe("a1");
    expect(reached({ own: [...own, [20, closed("one")]], joined }, "a1")).toBe("a1");
  });
  test("a name one joined entry holds maps to it, closed or open", () => {
    expect(reached({ own, joined }, "reader")).toBe("a3");
    expect(reached({ own: [...own, [20, closed("three")]], joined }, "reader")).toBe("a3");
  });
  test("a name two joined entries hold maps to the one joined last, whichever was started last and whichever is closed", () => {
    expect(reached({ own, joined }, "writer")).toBe("a2");
    expect(reached({ own, joined: [["one", "a1", 13], ["two", "a2", 12]] }, "writer")).toBe("a1");
    expect(reached({ own: [...own, [20, closed("two")]], joined }, "writer")).toBe("a2");
    // In one second the later entry is the later one.
    expect(reached({ own, joined: [["one", "a1", 12], ["two", "a2", 12]] }, "writer")).toBe("a2");
  });
  test("a name or an id no joined entry holds maps to nothing", () => {
    for (const unknown of ["nobody", "a9", "", "Writer", "call-one"]) expect(reached({ own, joined }, unknown)).toBeNull();
    // Its start is on the list, and no agent has joined it yet.
    expect(reached({ own, joined }, "waiting")).toBeNull();
  });
  test("an agent of another run is none of this one's, by its id and by its name", () => {
    const others: Entries = [...own, [5, started("five", { name: "writer", run: OTHER_RUN })]];
    const all = [...joined, ["five", "a5", 30]] as const;
    expect(reached({ own: others, joined: all }, "writer")).toBe("a2");
    expect([reached({ own: others, joined: all }, "a5"), reached({ own: others, joined: all }, "a5", OTHER_RUN)]).toEqual([null, "a5"]);
  });
  test("the harness's reference after a name or an id takes nothing from it, and a name that is written with one is that name", () => {
    expect([reached({ own, joined }, "writer [3fa9c1]"), reached({ own, joined }, "a1 [3fa9c1]"), reached({ own, joined }, "nobody [3fa9c1]")]).toEqual(["a2", "a1", null]);
    expect(reached({ own: [...own, [5, started("five", { name: "writer [3fa9c1]" })]], joined: [...joined, ["five", "a5", 1]] }, "writer [3fa9c1]")).toBe("a5");
  });
  test("an id goes before a name that is written like it", () => {
    expect(reached({ own: [...own, [5, started("five", { name: "a1" })]], joined: [...joined, ["five", "a5", 30]] }, "a1")).toBe("a1");
  });
  test("of any number of starts under one name the message reaches the one joined last", () => {
    for (const seconds of some(37, 200, (pick, below) => Array.from({ length: 1 + below(6) }, () => pick([1, 2, 3, 4, 5, 6, 7])))) {
      const record: Entries = seconds.map((_, index) => [index, started(`n${index}`, { name: "same" })]);
      const latest = Math.max(...seconds);
      expect(reached({ own: record, joined: seconds.map((second, index) => [`n${index}`, `a${index}`, second] as const) }, "same")).toBe(`a${seconds.lastIndexOf(latest)}`);
    }
  });
});

describe("ROLES", () => {
  test("a role of bionic's is known by its whole name, and any other agent is of none", () => {
    expect(roleOf("bionic:senior-implementor")).toBe("senior-implementor");
    for (const none of [null, "", "implementor", "bionic:", "bionic:reviewer", "bionic:toString", "other:critic", "general-purpose"]) expect(roleOf(none)).toBeNull();
  });
  test("an agent that changes no file is one on the list, so an unknown one may write", () => {
    for (const type of ["bionic:researcher", "bionic:test-runner", "bionic:auditor", "bionic:critic", "Explore", "Plan"]) expect([type, isReadOnly(type)]).toEqual([type, true]);
    for (const type of [null, "", "bionic:implementor", "bionic:senior-implementor", "researcher", "explore", "general-purpose", "bionic:critic "]) expect([type, isReadOnly(type)]).toEqual([type, false]);
  });
});

// ---- the rules

const { rule, tried } = ruleCases();
const brief = { raw: "do it" };
const start = (more: Partial<Extract<AgentStartCall, { readonly how: "new" }>> = {}): AgentStartCall => ({
  kind: "agent-start", how: "new", agentType: "bionic:implementor", name: "writer", model: null, brief, background: true, ...more,
});
const message: AgentStartCall = { kind: "agent-start", how: "message", recipient: "writer", message: brief, isText: true };
const failed: ChangeResult = { gave: "failed", why: "no space left" };
const done: ChangeResult = { gave: "done" };
const A1 = agent("a1");
function joinedTo(own: Entries): JoinedAgentEntry {
  const found = entryOfAgent(A1, entriesOf({ own, joined: [["one", "a1", 2]] }));
  if (found === null) throw new Error("no entry is joined");
  return found;
}
const joinedEntry = joinedTo([[1, started("one")]]);
const closedEntry = joinedTo([[1, started("one")], [5, closed("one")]]);

describe("activation", () => {
  const activates = declared.mainSkillActivates;
  tried.add(activates.name);
  const inactive = stateOf({});
  test("main-skill-activates: bionic's main skill activates a session that is not active, by either name and with a slash or none", () => {
    expect(activates.says).toBe("nothing");
    for (const page of ["canonical-sdlc", "bionic:canonical-sdlc", "/canonical-sdlc", "/bionic:canonical-sdlc"]) expect([page, activates.decide({ page, session: inactive })]).toEqual([page, true]);
  });
  test("main-skill-activates: no other page does, another of bionic's among them, and an active session is left as it is", () => {
    for (const page of ["bionic:status", "bionic:setup", "", "other:canonical-sdlc", "canonical-sdlc-2", "//canonical-sdlc", "Canonical-sdlc"]) expect([page, activates.decide({ page, session: inactive })]).toEqual([page, false]);
    expect(activates.decide({ page: "canonical-sdlc", session: stateOf({ own: [[1, { kind: "session-activated", page: "canonical-sdlc" }]] }) })).toBe(false);
  });
  rule(declared.noSkillWithoutActivation, wordings["no-skill-without-activation"],
    [["a skill whose activation was not kept", { page: "bionic:canonical-sdlc", kept: failed }, { page: "bionic:canonical-sdlc", why: "no space left" }, ["bionic:canonical-sdlc", "no space left"]]],
    [["a skill whose activation was kept", { page: "bionic:canonical-sdlc", kept: done }]]);
  rule(declared.noPageWithoutActivation, wordings["no-page-without-activation"],
    [["a page whose activation was not kept", { page: "canonical-sdlc", kept: failed }, { page: "canonical-sdlc", why: "no space left" }, ["canonical-sdlc", "no space left"]]],
    [["a page whose activation was kept", { page: "canonical-sdlc", kept: done }]]);
  rule(declared.noActivationWithoutFolder, wordings["no-activation-without-folder"],
    [["an activation for what is no folder", { folder: "/gone", found: false }, { folder: "/gone" }, ["/gone"]]], [["one for a folder", { folder: "/here", found: true }]]);
  rule(declared.activationIsForThisProject, wordings["activation-is-for-this-project"],
    [["an activation for a folder of another project", { folder: "/other", project: "/own", isOfProject: false }, { folder: "/other", project: "/own" }, ["/other", "/own", "Open a session there"]]],
    [["one for a folder of the session's own", { folder: "/own/src", project: "/own", isOfProject: true }]]);
  rule(declared.noWorkInInactiveSession, wordings["no-work-in-inactive-session"],
    [["a tool that works for a session in which bionic is not active", { session: stateOf({}) }, { session: "own" }, ["/bionic:canonical-sdlc"]]],
    [["one in an active session", { session: stateOf({ own: [[1, { kind: "session-activated", page: "canonical-sdlc" }]] }) }]]);
});

describe("whose call it is", () => {
  const broken = stateOf({ own: [[1, { kind: "agent-started-without-id" }]] }).agents;
  const whole = stateOf({}).agents;
  const since = { since: at(1) };
  const words = ["cannot be told apart", "start", at(1)];
  rule(declared.noToolWithAgentsNotToldApart, wordings["no-tool-with-agents-not-told-apart"],
    [["a tool for the orchestrator alone once a start named no agent", { agents: broken, guarded: true }, since, words]],
    [["a tool that is for anyone", { agents: broken, guarded: false }], ["a tool for the orchestrator alone where every start named its agent", { agents: whole, guarded: true }]]);
  rule(declared.noWriteWithAgentsNotToldApart, wordings["no-write-with-agents-not-told-apart"],
    [["a file write once a start named no agent", { agents: broken, guarded: true }, since, words]], [["a file write where every start named its agent", { agents: whole, guarded: true }]]);
  rule(declared.noCommandWithAgentsNotToldApart, wordings["no-command-with-agents-not-told-apart"],
    [["a command that writes once a start named no agent", { agents: broken, guarded: true }, since, words]],
    [["a command that writes nothing", { agents: broken, guarded: false }], ["a command that writes where every start named its agent", { agents: whole, guarded: true }]]);

  const from = { agent: A1, agentType: "bionic:implementor", entry: null, needsEntry: true };
  const unrecorded = ["a1", "its start is not recorded"];
  rule(declared.noToolWithoutRecordedStart, wordings["no-tool-without-recorded-start"],
    [["a call that needs an identity from an agent with no joined entry, of any kind", { ...from, agentType: null }, { agent: "a1" }, unrecorded]],
    [["one from an agent with a joined entry", { ...from, entry: joinedEntry }], ["one from the main thread", { ...from, agent: null, agentType: null }], ["a call that needs no identity", { ...from, needsEntry: false }]]);
  for (const [one, word, what] of [
    [declared.noWriteWithoutRecordedStart, wordings["no-write-without-recorded-start"], "a write in a worktree"],
    [declared.noCommandWithoutRecordedStart, wordings["no-command-without-recorded-start"], "a commit or a write in a worktree by a command"],
  ] as const) {
    rule(one, word, [[`${what} by an agent of a writing role with no joined entry`, from, { agent: "a1" }, unrecorded]], [
      ["one by such an agent with a joined entry, closed or not", { ...from, entry: closedEntry }], ["one by an agent of no role of bionic's", { ...from, agentType: "general-purpose" }],
      ["what needs no entry", { ...from, needsEntry: false }], ["the main thread, whatever its type", { ...from, agent: null }],
    ]);
  }

  rule(declared.noWriteByReadOnlyAgent, wordings["no-write-by-read-only-agent"],
    [["a file write by an agent of a read-only role, with a joined entry or none", { agent: A1, agentType: "bionic:critic" }, { role: "bionic:critic" }, ["bionic:critic"]]],
    [["one by a writing agent", { agent: A1, agentType: "bionic:implementor" }], ["one by an agent of no role of bionic's", { agent: A1, agentType: null }], ["one by the main thread, whatever its type", { agent: null, agentType: "bionic:critic" }]]);
  rule(declared.noCommitByReadOnlyAgent, wordings["no-commit-by-read-only-agent"],
    [["a commit in the project by an agent of a read-only role", { agent: A1, agentType: "bionic:auditor", commits: true }, { role: "bionic:auditor" }, ["bionic:auditor", "report"]]],
    [["a command of such an agent that commits nothing there", { agent: A1, agentType: "bionic:auditor", commits: false }], ["a commit by a writing agent", { agent: A1, agentType: "bionic:implementor", commits: true }], ["a commit by the main thread", { agent: null, agentType: "bionic:auditor", commits: true }]]);
});

describe("the start of an agent", () => {
  const mayStart = ["bionic:researcher", "bionic:test-runner", "bionic:auditor", "bionic:critic", "Explore", "Plan"];
  rule(declared.noWritingAgentStartedByAgent, wordings["no-writing-agent-started-by-agent"],
    [
      ["the start of a writing agent by an agent", { agent: A1, start: start() }, { agent: "a1", type: "bionic:implementor", mayStart }, ["bionic:implementor", "bionic:researcher", "orchestrator"]],
      ["the start of an agent of no named type by an agent", { agent: A1, start: start({ agentType: null }) }, { agent: "a1", type: "", mayStart }, ["no type"]],
    ],
    [["the start of a read-only agent by an agent", { agent: A1, start: start({ agentType: "Explore" }) }], ["the start of a writing agent by the main thread", { agent: null, start: start() }], ["a message of an agent", { agent: A1, start: message }]]);

  const place = { worktree: "/w/t1", checkout: "/w" };
  rule(declared.noAgentStartedFromWorktree, wordings["no-agent-started-from-worktree"],
    [["a start by the main thread from inside a worktree", { agent: null, start: start(), place }, place, ["/w/t1", "/w"]]],
    [["one from the main checkout", { agent: null, start: start(), place: null }], ["one by an agent in its worktree", { agent: A1, start: start({ agentType: "Explore" }), place }], ["a message from a worktree", { agent: null, start: message, place }]]);

  const one: Entries = [[1, started("one", { name: "writer" })]];
  rule(declared.noNameInUse, wordings["no-name-in-use"],
    [
      ["a name an entry that waits for its agent holds", { start: start(), session: stateOf({ own: one }), others: [] }, { name: "writer", state: "starting" }, ["writer"]],
      ["a name a working agent holds, though an earlier one of that name is closed", { start: start(), session: stateOf({ own: [[0, started("zero", { name: "writer" })], [0, closed("zero")], ...one], joined: [["one", "a1", 2]] }), others: [] }, { name: "writer", state: "working" }, ["writer"]],
    ],
    [["the name of an agent another session took from this one", { start: start(), ...afterTaking(started("one", { name: "writer" })) }],
      ["the name of one the other session closed", { start: start(), ...afterTaking(started("one", { name: "writer" }), [4, closed("one")]) }],
      ["a name whose entries are all closed", { start: start(), session: stateOf({ own: [...one, [5, closed("one")]] }), others: [] }], ["another name", { start: start({ name: "writer-2" }), session: stateOf({ own: one }), others: [] }],
      ["a start with no name", { start: start({ name: null }), session: stateOf({ own: [[1, started("one", { name: null })]] }), others: [] }], ["a message to that name", { start: message, session: stateOf({ own: one }), others: [] }]]);

  const T1 = task("T1");
  const ofTask = (name: string, more: Partial<Of<"agent-started">> = {}): Of<"agent-started"> => started(name, { task: T1, ...more });
  const asked = { start: start({ name: "T1-r2" }), run: RUN, task: T1, session: stateOf({}), others: [] };
  const passed: Made = { first: [[1, ofTask("T1")]], own: [[2, takenOver("T1", FIRST)]], joined: [["T1", "a1", 1]] };
  const inTurn: Made = {
    first: [[1, ofTask("T1")]], middle: [[2, takenOver("T1", FIRST)], [4, takenOver("T1", LAST)], [5, closed("T1")]], last: [[3, takenOver("T1", MIDDLE)]], joined: [["T1", "a1", 1]],
  };
  rule(declared.oneWritingAgentForTask, wordings["one-writing-agent-for-task"],
    [
      ["a second writing agent on a task, in this session", { ...asked, session: stateOf({ own: [[1, ofTask("T1")]] }) }, { task: "T1", writer: "T1", session: "own", ofThisSession: true }, ["T1", "close"]],
      ["one on a task a writer of another session holds", { ...asked, others: [stateOf({}), stateOf({ first: [[1, ofTask("T1")]] }, FIRST)] }, { task: "T1", writer: "T1", session: "first", ofThisSession: false }, ["T1", "first", "take"]],
      ["one on a task whose writer has no role and no name on its entry", { ...asked, session: stateOf({ own: [[1, ofTask("T1", { role: null, name: null })]] }) }, { task: "T1", writer: "", session: "own", ofThisSession: true }, ["no name"]],
      ["the name of a writer of another session", { ...asked, start: start({ name: "T1" }), others: [stateOf({ first: [[1, ofTask("T1")]] }, FIRST)] }, { task: "T1", writer: "T1", session: "first", ofThisSession: false }, ["first"]],
      ["one on a task whose writer another session took from this one, which is the other's to close", { ...asked, ...afterTaking(ofTask("one")) }, { task: "T1", writer: "one", session: "first", ofThisSession: false }, ["first", "take"]],
      ["the name of a writer another session took from this one", { ...asked, start: start({ name: "one" }), ...afterTaking(ofTask("one")) }, { task: "T1", writer: "one", session: "first", ofThisSession: false }, ["first"]],
      ["one on a task with a writer of this session and one of another, which names this session's", {
        ...asked, session: stateOf({ own: [[1, ofTask("mine")]] }), others: [stateOf({ first: [[1, ofTask("far")]] }, FIRST)],
      }, { task: "T1", writer: "mine", session: "own", ofThisSession: true }, ["mine"]],
      ["one on a task whose writer this session took over, which is this session's to close", { ...asked, session: stateOf(passed), others: [stateOf(passed, FIRST)] }, { task: "T1", writer: "T1", session: "own", ofThisSession: true }, ["close"]],
    ],
    [
      ["one on a task whose writer two sessions took from each other in turn and the later closed, where the first one's state was made without their records", {
        ...asked, others: [stateOf({ first: inTurn.first ?? [] }, FIRST), stateOf(inTurn, MIDDLE), stateOf(inTurn, LAST)],
      }],
      ["one on a task whose writer another session took from this one and closed", { ...asked, ...afterTaking(ofTask("one"), [4, closed("one")]) }],
      ["its own name where this session took that writer over", { ...asked, start: start({ name: "T1" }), session: stateOf(passed), others: [stateOf(passed, FIRST)] }],
      ["one on a task whose writer's entry is closed", { ...asked, session: stateOf({ own: [[1, ofTask("T1")], [2, closed("T1")]] }) }],
      ["one on a task only read-only agents are on", { ...asked, session: stateOf({ own: [[1, ofTask("T1", { role: "bionic:critic" })]] }) }],
      ["a read-only agent on a task with a writer", { ...asked, start: start({ agentType: "bionic:critic" }), session: stateOf({ own: [[1, ofTask("T1")]] }) }],
      ["one on another task", { ...asked, task: task("T2"), session: stateOf({ own: [[1, ofTask("T1")]] }) }],
      ["one on the task of that name of another run", { ...asked, run: OTHER_RUN, session: stateOf({ own: [[1, ofTask("T1")]] }) }],
      ["one on no task", { ...asked, task: null, session: stateOf({ own: [[1, started("x")]] }) }],
      ["its own name in this session, which the rule on names answers", { ...asked, start: start({ name: "T1" }), session: stateOf({ own: [[1, ofTask("T1")]] }) }],
      ["a message", { ...asked, start: message, session: stateOf({ own: [[1, ofTask("T1")]] }) }],
    ]);

  rule(declared.noForegroundStartOfRoleAgent, wordings["no-foreground-start-of-role-agent"],
    [["a foreground start of an agent of a role of bionic's", { start: start({ background: false, agentType: "bionic:critic" }) }, { type: "bionic:critic" }, ["bionic:critic", "background"]]],
    [["a background start of one", { start: start() }], ["a foreground start of any other agent", { start: start({ background: false, agentType: "Explore" }) }], ["a message", { start: message }]]);
  rule(declared.noAgentWorkWithoutEntry, wordings["no-agent-work-without-entry"],
    [["a start whose entry was not kept", { kept: failed }, { why: "no space left" }, ["no space left"]], ["one whose entry's name was taken", { kept: { gave: "name-taken" } }, { why: "name-taken" }, ["name-taken"]]], [["a start whose entry was kept", { kept: done }]]);
  rule(declared.agentListNotRead, wordings["agent-list-not-read"],
    [["the sessions whose agents could not be counted", { unread: [FIRST, MIDDLE] }, { sessions: ["first", "middle"] }, ["first", "middle"]]], [["a start where every agent list was read", { unread: [] }]]);
});

describe("the work of an agent", () => {
  rule(declared.noChangeToUnlistedAgent, wordings["no-change-to-unlisted-agent"],
    [["a change to an agent that is not on the list", { given: "a9", entry: null }, { agent: "a9" }, ["a9", "take"]]], [["a change to one that is", { given: "a1", entry: joinedEntry }], ["a change to a closed one", { given: "a1", entry: closedEntry }]]);
  const [waiting, waitingForTask] = [entryOf(stateOf({ own: [[1, started("one")]] }), "one"), entryOf(stateOf({ own: [[1, started("one", { task: task("T1") })]] }), "one")];
  rule(declared.noRulingForAgentNotReached, wordings["no-ruling-for-agent-not-reached"],
    [["a ruling for an agent of no task whose id is not known", { entry: waiting }, { agent: "one" }, ["one", "every agent"]]],
    [["one for an agent whose id is known", { entry: joinedEntry }], ["one for an agent of a task, which is kept for the task", { entry: waitingForTask }], ["one for an agent not on the list", { entry: null }]]);
  rule(declared.noFilesForTaskNotStarted, wordings["no-files-for-task-not-started"],
    [["files for a task no agent was started for", { entry: null, task: task("T1") }, { task: "T1" }, ["T1", "plan"]]], [["files for an agent", { entry: joinedEntry, task: task("T1") }], ["what is no task of the plan", { entry: null, task: null }]]);
  rule(declared.noFilesForClosedEntry, wordings["no-files-for-closed-entry"],
    [["files for an agent whose entry is closed", { given: "a1", entry: closedEntry }, { agent: "a1", how: "closed", at: at(5) }, ["a1", "message"]]], [["files for one at work", { given: "a1", entry: joinedEntry }], ["files for an agent not on the list", { given: "a9", entry: null }]]);
  const withFiles = entryOf(stateOf({ own: [[1, started("one")], [2, moreFiles("one", ["b"])]] }), "one");
  rule(declared.noFilesAlreadyHeld, wordings["no-files-already-held"],
    [["files the agent may write already, by its brief or by an earlier addition", { entry: withFiles, briefed: ["a"], files: ["a", "b"] }, { files: ["a", "b"] }, ["a, b"]], ["an addition of no file", { entry: withFiles, briefed: ["a"], files: [] }, { files: [] }, ["no file"]]],
    [["an addition with one file it may not write yet", { entry: withFiles, briefed: ["a"], files: ["a", "c"] }], ["files for an agent not on the list", { entry: null, briefed: [], files: ["a"] }]]);
});

describe("open-agents-taken-over", () => {
  tried.add(declared.openAgentsTakenOver.name);
  const decide = (own: SessionState, others: readonly SessionState[], more: Partial<Parameters<typeof declared.openAgentsTakenOver.decide>[0]> = {}) => {
    const { take, leave } = declared.openAgentsTakenOver.decide({ session: own, others, run: RUN, unregistered: new Set(), notRead: new Set(), ...more });
    return { take: take.map(({ entry, holder }) => [entry.agentCall, holder]), leave: leave.map(({ entry, holder, because }) => [entry.agentCall, holder, because]) };
  };
  const first: Entries = [[1, started("one")], [2, started("two", { run: OTHER_RUN })], [3, started("three", { run: null })], [4, started("four")], [5, started("five")], [6, closed("five")]];
  const joined = [["one", "a1", 7], ["two", "a2", 7], ["three", "a3", 7], ["five", "a5", 7]] as const;

  test("takes the open agents of the session's run, and names the others with why each is left", () => {
    expect(decide(stateOf({}), [stateOf({ first, joined }, FIRST)])).toEqual({
      take: [[call("call-one"), FIRST]], leave: [[call("call-two"), FIRST, "another-run"], [call("call-three"), FIRST, "no-run"], [call("call-four"), FIRST, "no-agent-id"]],
    });
  });
  test("a session with no run takes every open agent that has an id", () => {
    expect(decide(stateOf({}), [stateOf({ first, joined }, FIRST)], { run: null }).take).toEqual([[call("call-one"), FIRST], [call("call-two"), FIRST], [call("call-three"), FIRST]]);
  });
  test("no agent is taken from a session whose record could not be read whole, and each is named, as one of another run is", () => {
    const readers: Made = { first: [[1, started("one")], [2, started("two", { run: OTHER_RUN })], [3, started("six", { role: "bionic:critic" })], [4, closed("six")]], middle: [[5, started("seven")]], joined: [["one", "a1", 7], ["two", "a2", 7], ["six", "a6", 7], ["seven", "a7", 7]] };
    const others = [stateOf({ first: readers.first ?? [], joined: readers.joined ?? [] }, FIRST), stateOf({ middle: readers.middle ?? [], joined: readers.joined ?? [] }, MIDDLE)];
    expect(decide(stateOf({}), others, { notRead: new Set([FIRST]), unregistered: new Set([call("call-six")]) })).toEqual({
      take: [[call("call-seven"), MIDDLE]], leave: [[call("call-one"), FIRST, "record-not-read"], [call("call-two"), FIRST, "another-run"], [call("call-six"), FIRST, "record-not-read"]],
    });
    expect(decide(stateOf({}), others, { run: null, notRead: new Set([FIRST, MIDDLE]) }).take).toEqual([]);
  });
  test("a closed reader whose reading the run has not registered is taken too", () => {
    const record: Entries = [[1, started("one", { role: "bionic:critic" })], [2, closed("one")], [3, started("two")], [4, closed("two")]];
    const others = [stateOf({ first: record, joined: [["one", "a1", 7], ["two", "a2", 7]] }, FIRST)];
    expect(decide(stateOf({}), others, { unregistered: new Set([call("call-one"), call("call-two")]) }).take).toEqual([[call("call-one"), FIRST]]);
    expect(decide(stateOf({}), others)).toEqual({ take: [], leave: [] });
  });
  test("an agent the session has already is left out, and one that two sessions had is taken once, from the later", () => {
    const made: Made = { first: [[1, started("one")]], middle: [[2, takenOver("one", FIRST)]], joined: [["one", "a1", 1]] };
    const others = [stateOf(made, FIRST), stateOf(made, MIDDLE)];
    expect(decide(stateOf(made), others)).toEqual({ take: [[call("call-one"), MIDDLE]], leave: [] });
    expect(decide(stateOf({ ...made, own: [[3, takenOver("one", MIDDLE)]] }), others)).toEqual({ take: [], leave: [] });
    const round: Made = { ...made, first: [[1, started("one")], [3, takenOver("one", MIDDLE)]] };
    expect(decide(stateOf({}), [stateOf(round, FIRST), stateOf(round, MIDDLE)])).toEqual({ take: [[call("call-one"), FIRST]], leave: [] });
  });
  test("a session may take back an agent another took from it, and not one the other closed", () => {
    const taken = afterTaking(started("one"));
    expect(entryOf(taken.session, "one")).toMatchObject({ state: { is: "working" }, takenOver: [] });
    expect(decide(taken.session, taken.others)).toEqual({ take: [[call("call-one"), FIRST]], leave: [] });
    const ended = afterTaking(started("one"), [4, closed("one")]);
    expect(entryOf(ended.session, "one").state).toEqual({ is: "working" });
    expect(decide(ended.session, ended.others)).toEqual({ take: [], leave: [] });
    // Once it has taken the agent back, no session has it to give.
    const back: Made = { own: [[1, started("one")], [5, takenOver("one", FIRST)]], first: [[3, takenOver("one", OWN)]], joined: [["one", "a1", 2]] };
    expect(decide(stateOf(back), [stateOf(back, FIRST)])).toEqual({ take: [], leave: [] });
  });
  test("an agent is taken from the session that took it over last, whoever had it before and in whichever order the sessions are read", () => {
    const made: Made = {
      first: [[1, started("one")]], middle: [[2, takenOver("one", FIRST)], [4, takenOver("one", LAST)]], last: [[3, takenOver("one", MIDDLE)]], joined: [["one", "a1", 1]],
    };
    // The first session's state is made from its own record alone, as its record leads to no other.
    const states = [stateOf({ first: made.first ?? [] }, FIRST), stateOf(made, MIDDLE), stateOf(made, LAST)] as const;
    for (const order of [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]] as const) {
      expect([order, decide(stateOf({}), order.map((one) => states[one]))]).toEqual([order, { take: [[call("call-one"), MIDDLE]], leave: [] }]);
    }
    // Two takeovers in one second: the later's own record leads to the earlier, and not the other way about.
    const once: Made = { first: made.first ?? [], middle: [[2, takenOver("one", FIRST)]], last: [[2, takenOver("one", MIDDLE)]], joined: [["one", "a1", 1]] };
    const { last: _, ...withoutLast } = once;
    expect(decide(stateOf({}), [stateOf(once, LAST), stateOf(withoutLast, MIDDLE)]).take).toEqual([[call("call-one"), LAST]]);
  });
});

describe("an agent two sessions took from a third before either read the other's record", () => {
  /** The states of the three sessions, each made from the records its own leads to. The seconds are those of the two takeovers. */
  const taken = (middle: number, last: number, ...since: Entries) => {
    const made: Made = { first: [[1, started("one", { task: task("T1") })]], joined: [["one", "a1", 1]] };
    return [
      stateOf(made, FIRST), stateOf({ ...made, middle: [[middle, takenOver("one", FIRST)]] }, MIDDLE), stateOf({ ...made, last: [[last, takenOver("one", FIRST)], ...since] }, LAST),
    ] as const;
  };
  /** Who holds it by each session's own asking, which lists itself first. */
  const holders = (states: readonly SessionState[]) => states.map((session) => agentsHeld([session, ...states.filter((one) => one !== session)]).map(({ holder }) => holder));

  test("is held by the one that took it later, and in one second by one of the two, whoever asks", () => {
    expect(holders(taken(2, 3))).toEqual([[LAST], [LAST], [LAST]]);
    expect(holders(taken(3, 2))).toEqual([[MIDDLE], [MIDDLE], [MIDDLE]]);
    expect(holders(taken(2, 2))).toEqual([[MIDDLE], [MIDDLE], [MIDDLE]]);
  });
  test("is held by the one that took it from the other since, also in one second", () => {
    const made: Made = { first: [[1, started("one")]], middle: [[3, takenOver("one", FIRST)]], last: [[2, takenOver("one", FIRST)], [3, takenOver("one", MIDDLE)]], joined: [["one", "a1", 1]] };
    const [first, middle] = taken(3, 2);
    expect(holders([first, middle, stateOf(made, LAST)])).toEqual([[LAST], [LAST], [LAST]]);
  });
  test("has one answer in each session to every rule that asks who holds it", () => {
    const [first, middle, last] = taken(2, 3);
    const asks = (session: SessionState, ...others: readonly SessionState[]) => [
      declared.oneWritingAgentForTask.decide({ start: start({ name: "another" }), run: RUN, task: task("T1"), session, others })?.session,
      declared.noNameInUse.decide({ start: start({ name: "one" }), session, others })?.name,
      noUnlistedStopOfListedAgent.decide({ given: "a1", session, others }),
    ];
    expect(asks(middle, first, last)).toEqual([LAST, undefined, { agent: "a1", sessions: [LAST], ofThisSession: false }]);
    expect(asks(last, first, middle)).toEqual([LAST, "one", { agent: "a1", sessions: [LAST], ofThisSession: true }]);
    expect(asks(first, middle, last)).toEqual([LAST, undefined, { agent: "a1", sessions: [LAST], ofThisSession: false }]);
  });
  test("has what became of it from the record of the one that holds it", () => {
    const states = taken(2, 3, [4, closed("one")]);
    for (const session of states) expect(agentsHeld([session, ...states.filter((one) => one !== session)]).map(({ entry }) => entry.state.is)).toEqual(["closed"]);
  });
});

describe("what ended sessions left", () => {
  tried.add(declared.deadSessionsCleanedUp.name);
  const DEAD = session("dead");
  const found = [
    { session: OWN, core: "dead", tookFrom: [] }, { session: DEAD, core: "dead", tookFrom: [] }, { session: FIRST, core: "alive", tookFrom: [] }, { session: MIDDLE, core: "unknown", tookFrom: [] },
  ] as const;
  const decide = (more: Parameters<typeof declared.deadSessionsCleanedUp.decide>[0]["found"]) => declared.deadSessionsCleanedUp.decide({ session: OWN, found: more });
  test("dead-sessions-cleaned-up: a dead session's files go, and not those of this session, of one that lives or of one nobody could ask after", () => {
    expect(decide(found)).toEqual([DEAD]);
    expect(decide([])).toEqual([]);
  });
  test("dead-sessions-cleaned-up: a dead session stays while a session that stays took an agent from it, directly or by another", () => {
    const [own, dead, first] = found;
    expect(decide([own, dead, { ...first, tookFrom: [DEAD] }])).toEqual([]);
    expect(decide([{ ...own, tookFrom: [MIDDLE] }, { session: MIDDLE, core: "dead", tookFrom: [DEAD] }, dead])).toEqual([]);
  });
  test("dead-sessions-cleaned-up: a dead session that took an agent from one that stays is kept, for its record alone says that the agent is no longer the other's", () => {
    const [own, dead] = found;
    const taker = { session: session("taker"), core: "dead", tookFrom: [OWN] } as const;
    expect(decide([own, dead, taker])).toEqual([DEAD]);
    expect(decide([{ session: session("later"), core: "dead", tookFrom: [taker.session] }, taker, own, dead])).toEqual([DEAD]);
  });
  rule(declared.noCleanupWithNothingDead, wordings["no-cleanup-with-nothing-dead"],
    [["a cleanup where every session stays", { session: OWN, found: [found[0], found[2]] }, { sessions: 2 }, ["2"]]], [["one with a dead session", { session: OWN, found }], ["one where no session left anything", { session: OWN, found: [] }]]);
  const first: Entries = [[1, started("one")], [2, started("two")], [3, started("three")], [4, closed("three")]];
  const passed: Made = { first: [[1, started("one")]], middle: [[2, takenOver("one", FIRST)]], joined: [["one", "a1", 1]] };
  const resumed: Made = { ...passed, own: [[3, takenOver("one", MIDDLE)]] };
  rule(declared.agentsOfEarlierSessions, wordings["agents-of-earlier-sessions"],
    [["an agent one session started and another took over, once and of the later", { session: stateOf({}), others: [stateOf(passed, FIRST), stateOf(passed, MIDDLE)] }, { sessions: ["middle"], agents: 1 }, ["1 agent", "middle"]],
      ["the open agents other sessions left", { session: stateOf({}), others: [stateOf({ first }, FIRST), stateOf({ middle: [] }, MIDDLE)] }, { sessions: ["first"], agents: 2 }, ["first", "2"]],
      ["an agent another session took from this one", afterTaking(started("one")), { sessions: ["first"], agents: 1 }, ["1 agent", "first"]]],
    [["where no other session left an open agent", { session: stateOf({}), others: [stateOf({ first: [[1, started("one")], [2, closed("one")]] }, FIRST)] }], ["this session's own", { session: stateOf({ own: [[1, started("one")]] }), others: [stateOf({ own: [[1, started("one")]] })] }],
      ["an agent another session took from this one and closed", afterTaking(started("one"), [4, closed("one")])],
      ["a session that holds already each agent the others left", { session: stateOf(resumed), others: [stateOf(resumed, FIRST), stateOf(resumed, MIDDLE)] }],
      ["an agent the later session closed, where the earlier one's state was made without that record", { session: stateOf({}), others: [stateOf({ first: passed.first ?? [] }, FIRST), stateOf({ ...passed, middle: [[2, takenOver("one", FIRST)], [3, closed("one")]] }, MIDDLE)] }]]);
});

test("every rule of this file's part has its cases here, and stands in the module's list", () => {
  const names = Object.values(declared).flatMap((one) => ("name" in one ? [one.name] : []));
  expect([...tried].toSorted()).toEqual(names.toSorted());
  const ofModule: readonly string[] = declared.rules.map(({ name }) => name);
  for (const name of names) expect(ofModule).toContain(name);
});

// ---- the places of the shell

/** The places of this part: whole files, or the functions or the lines of one. Every other place of the module is on briefs, stop requests or a task's worktree. */
const OF_THIS_PART: Readonly<{ [file: string]: "all" | { readonly functions?: readonly string[]; readonly lines?: readonly number[] } }> = {
  "hooks/dispatch-preflight.sh": "all",
  "hooks/engage.sh": "all",
  "hooks/poker/plan.sh": { functions: ["amend_unplaced", "poker_verb_amend"] },
  "hooks/poker/roster.sh": "all",
  "hooks/session-poker.sh": { lines: [267, 268, 269, 272, 277, 282, 286, 289, 308, 312, 427, 434, 435, 441, 445, 448, 449, 1570, 1571, 1575] },
  "hooks/session-start.sh": "all",
  "hooks/session-sweeper.sh": "all",
  "payload/scripts/lib/dispatch.sh": { functions: ["dispatch_refuse", "dispatch_refuse_findings"], lines: [114, 235, 245, 290, 433, 434, 435, 478, 487, 497] },
  "payload/scripts/lib/fill.sh": "all",
  "payload/scripts/lib/roster.sh": "all",
  "payload/scripts/lib/session.sh": "all",
  "payload/scripts/lib/walls.sh": "all",
};
/** A place this part has read and that the other part of the module answers for. */
const OF_THE_OTHER_PART = new Set(["hooks/poker/plan.sh 623", "hooks/session-sweeper.sh 276"]);
const isOfThisPart = ({ file, line, fn }: Place): boolean => {
  const part = OF_THIS_PART[file];
  if (part === undefined || OF_THE_OTHER_PART.has(`${file} ${line}`)) return false;
  return part === "all" || (part.functions ?? []).includes(fn) || (part.lines ?? []).includes(line);
};
describe("PLACES", () => {
  const all = placesOf("agents");
  const ofThisPart = all.filter(isOfThisPart);

  test("each place of this part has the rule that carries it, a reason for none, or the number of a difference", () => {
    expect(faultsIn(ofThisPart, declared.rules)).toEqual([]);
    // Each of its files and lines is met, so that no part of the list is a wrong name.
    for (const [file, part] of Object.entries(OF_THIS_PART)) {
      const ofFile = all.filter((place) => place.file === file);
      expect(ofFile.length).toBeGreaterThan(0);
      for (const line of part === "all" ? [] : (part.lines ?? [])) expect(ofFile.map((place) => place.line)).toContain(line);
      for (const fn of part === "all" ? [] : (part.functions ?? [])) expect(ofFile.map((place) => place.fn)).toContain(fn);
    }
  });

  test("it finds an empty column, a rule the module does not have, a reason that is none and a number no difference has", () => {
    const at = ofThisPart.findIndex(({ file, line }) => file === "hooks/session-poker.sh" && line === 1575);
    for (const wrong of [...WRONG_CARRIERS, "no-work-in-inactive-session twice"]) {
      const places = ofThisPart.map((place, index) => (index === at ? { ...place, carriedBy: wrong } : place));
      expect(faultsIn(places, declared.rules)).toEqual([`hooks/session-poker.sh 1575: ${wrong === "" ? "nothing carries it" : wrong}`]);
    }
  });
});
