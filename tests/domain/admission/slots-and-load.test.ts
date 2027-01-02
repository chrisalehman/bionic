// Who holds a slot on the machine, worked out from the entries of admission control's record alone: a request and its place, a
// reservation that is joined or lapses, a slot given back, a holder that is dead. For each rule what it speaks on or chooses, and the
// places of the shell they carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { AgentId, ProcessIdentity, SessionId, ToolCallId } from "../../../payload/ts/core/ids.ts";
import type { MachineNow } from "../../../payload/ts/domain/admission/capacity.ts";
import { rules } from "../../../payload/ts/domain/admission/rules.ts";
import * as declared from "../../../payload/ts/domain/admission/slot-rules.ts";
import { atItsPlace, coresHeld, isShortFor, promisedBeside, slotsOf, timesOfCommands, writersAtWork } from "../../../payload/ts/domain/admission/slots.ts";
import { placesTaken } from "../../../payload/ts/domain/admission/who-starts.ts";
import type { Slot, SlotRequest } from "../../../payload/ts/domain/admission/types.ts";
import { sessionState } from "../../../payload/ts/domain/agents/session-state.ts";
import type { AgentEntry, JoinedAgentEntry } from "../../../payload/ts/domain/agents/types.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { succeeded } from "../../../payload/ts/core/result.ts";
import { read } from "../../../payload/ts/formats/format.ts";
import { type AdmissionEntry, admissionRecord } from "../../../payload/ts/formats/home-store/admission-record.ts";
import type { SessionEntry } from "../../../payload/ts/formats/records/session-record.ts";
import { wordings } from "../../../payload/ts/messages/rules/admission.ts";
import { idOf, samplesOf } from "../../formats/samples.ts";
import { at, faultsIn, type Place, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";
import { valueOf } from "../../support/value-of.ts";

const {
  agentWorkGivesItsRequestBack, deadHoldersNoted, holdersAskedAfter, messageTakesASlot, noAgentWorkWithoutRoom, requestAtItsPlace, RESERVATION_SECONDS, reservationsLapse,
  slotRules, slotsGivenBackAtTheEnd, slotsOfClosedAgentsGivenBack,
} = declared;
const { rule, tried } = ruleCases();

// ---- what the records are made of

type Told = AdmissionEntry["entry"];
type Id = SlotRequest["request"];
type Work = SlotRequest["work"];
type Room = SlotRequest["room"];

const id = (name: string): Id => idOf("slot-request", name);
const call = (name: string): ToolCallId => idOf("tool-call", name);
const agent = (name: string): AgentId => idOf("agent", name);
const SESSION: SessionId = idOf("session", "s1");
const HOST: ProcessIdentity = { pid: 100, startedAt: at(-50) };
/** Another process that was given the same id later. */
const LATER_HOST: ProcessIdentity = { pid: 100, startedAt: at(-5) };
const OTHER_HOST: ProcessIdentity = { pid: 200, startedAt: at(-50) };
/** Room for three pieces of work of one core. */
const THREE: Room = { inUse: 5, capacity: 8 };

interface Asked {
  readonly seconds?: number;
  readonly harness?: ProcessIdentity;
  readonly cores?: number;
  readonly room?: Room;
}
const added = (seconds: number, entry: Told): AdmissionEntry => ({ at: at(seconds), entry });
const asks = (name: string, work: Work, { seconds = 0, harness = HOST, cores = 1, room = THREE }: Asked = {}): AdmissionEntry =>
  added(seconds, { kind: "slot-requested", request: id(name), work, harness, cores, room });
/** The start of an agent asks under its call, a message under the agent's own id. */
const start = (name: string, more?: Asked): AdmissionEntry => asks(name, { kind: "agent-start", session: SESSION, call: call(`call-${name}`) }, more);
const message = (name: string, to: string, more?: Asked): AdmissionEntry => asks(name, { kind: "agent-message", session: SESSION, call: call(`call-${name}`), agent: agent(to) }, more);
const command = (name: string, more?: Asked): AdmissionEntry => asks(name, { kind: "heavy-command", session: SESSION, call: call(`call-${name}`) }, more);
const joined = (name: string, by: string, seconds = 2): AdmissionEntry => added(seconds, { kind: "reservation-joined", request: id(name), agent: agent(by) });
const lapsed = (name: string, seconds = 60): AdmissionEntry => added(seconds, { kind: "reservation-lapsed", request: id(name) });
const givenBack = (name: string, seconds = 60): AdmissionEntry => added(seconds, { kind: "slot-given-back", request: id(name) });
const seen = (name: string, seconds: number, room: Room, cores: number | null = null): AdmissionEntry => added(seconds, { kind: "room-seen", request: id(name), cores, room });
const dead = (name: string, seconds = 60): AdmissionEntry => added(seconds, { kind: "holder-dead", request: id(name) });
/** Each slot by its request, and what it is. */
const isIn = (entries: readonly AdmissionEntry[]): readonly string[] => slotsOf(entries).map((slot) => `${slot.request.request} ${slot.is}`);

// ---- what the entries add up to

describe("the slots of a record", () => {
  const told = (slot: Slot | undefined): unknown => slot;
  test("a request for an agent's start is a reservation until the agent is joined, and then its slot", () => {
    const asked: SlotRequest = { at: at(0), request: id("a"), work: { kind: "agent-start", session: SESSION, call: call("call-a") }, harness: HOST, cores: 1, room: THREE };
    expect(told(slotsOf([start("a")])[0])).toEqual({ is: "reserved", request: asked, seenAt: at(0) });
    expect(told(slotsOf([start("a"), joined("a", "a1")])[0])).toEqual({ is: "held", request: asked, joined: { at: at(2), request: id("a"), agent: agent("a1") } });
  });
  test("a heavy command is a reservation that no agent joins, and a message a slot at once", () => {
    expect(isIn([command("c"), joined("c", "a1"), message("m", "a1")])).toEqual(["c reserved", "m held"]);
    expect(slotsOf([message("m", "a1")])[0]).toMatchObject({ is: "held", joined: null });
  });
  for (const [what, entries, left] of [
    ["a join before a lapse", [start("a"), joined("a", "a1"), lapsed("a")], ["a held"]],
    ["a lapse before a join", [start("a"), lapsed("a"), joined("a", "a1")], []],
    ["a second join, which changes nothing", [start("a"), joined("a", "a1"), joined("a", "a2")], ["a held"]],
    ["a lapse of a heavy command", [command("c"), lapsed("c")], []],
    ["a lapse of a message, which reserves nothing", [message("m", "a1"), lapsed("m")], ["m held"]],
    ["a slot given back", [start("a"), joined("a", "a1"), givenBack("a")], []],
    ["a reservation given back before its agent joined", [start("a"), givenBack("a"), joined("a", "a1")], []],
    ["a second end of one slot", [start("a"), start("b"), givenBack("a"), givenBack("a")], ["b reserved"]],
    ["a dead holder, of a reservation and of a slot", [start("a"), start("b"), joined("b", "b1"), dead("a"), dead("b"), command("c")], ["c reserved"]],
    ["an end of a request nobody made", [givenBack("x"), dead("x"), lapsed("x"), joined("x", "a1"), start("a")], ["a reserved"]],
    ["a request made again under one id after its end", [start("a"), givenBack("a"), start("a")], []],
    ["no entry", [], []],
  ] as const) test(what, () => expect(isIn(entries)).toEqual([...left]));
  test("the agent that joined first is the one it is of", () => {
    expect(slotsOf([start("a"), joined("a", "a1"), joined("a", "a2")])[0]).toMatchObject({ joined: { agent: "a1" } });
  });
  test("they stand in the order of the requests, whatever came after", () => {
    expect(isIn([start("a"), start("b"), command("c"), joined("b", "b1"), joined("a", "a1")])).toEqual(["a held", "b held", "c reserved"]);
  });
  test("each holds the cores it was promised", () => {
    expect(coresHeld(slotsOf([start("a", { cores: 1.5 }), command("b", { cores: 2 }), command("c", { cores: 4 }), lapsed("b")]))).toBe(5.5);
    expect(coresHeld([])).toBe(0);
  });
  const TEN = { inUse: 0, capacity: 10 };
  const coresOf = (entries: readonly AdmissionEntry[]): readonly string[] => slotsOf(entries).map(({ request: { request, cores } }) => `${request} ${cores}`);
  test("one that waits is promised what each look found for it, and as before where a look does not say or comes after its end or its join", () => {
    const after = (...more: readonly AdmissionEntry[]): readonly string[] => coresOf([start("a", { cores: 2 }), ...more]);
    expect([after(seen("a", 1, TEN, 5)), after(seen("a", 1, TEN, 5), seen("a", 2, null, 3)), after(seen("a", 1, null))]).toEqual([["a 5"], ["a 3"], ["a 2"]]);
    expect([after(joined("a", "a1"), seen("a", 3, TEN, 5)), after(givenBack("a"), seen("a", 61, TEN, 5)), after(seen("b", 1, TEN, 5))]).toEqual([["a 2"], [], ["a 2"]]);
  });
  const answers = (entries: readonly AdmissionEntry[], ...names: readonly string[]): readonly string[] => names.map((name) => atItsPlace(entries, id(name)).answer);
  const FULL = { inUse: 10, capacity: 10 };
  /** One that waits, and behind it one that came in on the promise it had before the look was kept. */
  const WAITS = [command("r", { cores: 1, room: FULL }), command("in", { cores: 3, room: TEN })] as const;
  test.each<readonly [what: string, entries: readonly AdmissionEntry[], cores: readonly string[], answers: readonly string[]]>([
    ["what is left beside what came in behind it while its look was made", [...WAITS, seen("r", 1, TEN, 10)], ["r 7", "in 3"], ["let-in", "let-in"]],
    ["all its look found, where the other asks only after the look", [command("r", { cores: 1, room: FULL }), seen("r", 1, TEN, 10), command("in", { cores: 3, room: TEN })], ["r 10", "in 3"], ["let-in", "no-room"]],
    ["what is left beside the work before it too", [start("a", { cores: 2, room: TEN }), ...WAITS, seen("r", 1, TEN, 10)], ["a 2", "r 5", "in 3"], ["let-in", "let-in"]],
    ["what is left beside an agent behind it that was the only one of its run, and so works without room", [
      command("r", { cores: 1, room: { inUse: 9.5, capacity: 10 } }), start("in", { cores: 3, room: { inUse: 9.5, capacity: 10 } }), joined("in", "a1", 1), command("c", { cores: 9, room: TEN }), seen("r", 2, TEN, 10),
    ], ["r 7", "in 3", "c 9"], ["let-in", "no-room"]],
    ["nothing less for one behind it that waits too", [...WAITS, command("waits", { cores: 9.5, room: TEN }), seen("r", 1, TEN, 10)], ["r 7", "in 3", "waits 9.5"], ["let-in", "let-in"]],
    ["no more than the one behind it can spare in the room it came in on", [command("r", { cores: 1, room: FULL }), command("in", { cores: 3, room: { inUse: 5, capacity: 10 } }), seen("r", 1, TEN, 10)], ["r 2", "in 3"], ["let-in", "let-in"]],
    ["what it had, where nothing more is left", [...WAITS, seen("r", 1, { inUse: 7, capacity: 10 }, 10)], ["r 1", "in 3"], ["let-in", "let-in"]],
    ["what it had, where nobody could measure the room", [...WAITS, seen("r", 1, null, 10)], ["r 1", "in 3"], ["let-in", "let-in"]],
    ["less, where a look finds less, whatever came in behind it", [command("r", { cores: 4, room: FULL }), command("in", { cores: 3, room: TEN }), seen("r", 1, TEN, 2)], ["r 2", "in 3"], ["let-in", "let-in"]],
    ["the same again at a second look, and more once the other has ended", [...WAITS, seen("r", 1, FULL, 10), seen("r", 2, FULL, 10), givenBack("in", 3), seen("r", 4, TEN, 10)], ["r 10"], ["let-in", "over"]],
  ])("one that waits is promised %s", (_, entries, cores, stand) => {
    expect([coresOf(entries), answers(entries, "r", "in")]).toEqual([cores, stand]);
  });
  test("what is promised beside one that waits is the work before it and what was let in behind it, and not what waits behind it", () => {
    const entries = [start("a", { cores: 1.5, room: TEN }), command("r", { cores: 1, room: null }), command("in", { cores: 3, room: TEN }), command("waits", { cores: 9.5, room: TEN })];
    expect(promisedBeside(entries, id("r"))).toBe(4.5);
    expect(promisedBeside([...entries, givenBack("a"), givenBack("in")], id("r"))).toBe(0);
  });
  test("a record as it lies on the disk is read for what it says", () => {
    const [sample] = samplesOf(admissionRecord);
    if (sample === undefined) throw new Error("no sample");
    const { entries } = valueOf(read(admissionRecord, succeeded(sample.bytes)));
    expect(isIn(entries.slice(0, 1))).toEqual(["slot-0001 reserved"]);
    expect(isIn(entries.slice(0, 3))).toEqual(["slot-0001 held", "slot-0002 reserved"]);
    expect(isIn(entries.slice(0, 7))).toEqual(["slot-0003 held", "slot-0004 reserved"]);
    expect(isIn(entries)).toEqual([]);
  });
});

// ---- a request at its place

describe("request-let-in-at-its-place", () => {
  tried.add(requestAtItsPlace.name);
  const answer = (entries: readonly AdmissionEntry[], name: string): string => requestAtItsPlace.decide({ entries, request: id(name) }).answer;
  const BEFORE = [start("a"), start("b")] as const;
  const IDLE = { inUse: 0, capacity: 8 };
  for (const [what, entries, is] of [
    ["the last that fits", [...BEFORE, start("r")], "let-in"],
    ["one core more than fits", [...BEFORE, start("x"), start("r")], "no-room"],
    ["more cores than are left", [...BEFORE, start("r", { cores: 1.000002 })], "no-room"],
    ["less than the whole of the room left", [...BEFORE, start("r", { cores: 0.5 })], "let-in"],
    ["cores that come to the room left only as they are written", [start("a", { cores: 0.1 }), start("r", { cores: 0.2, room: { inUse: 0.4, capacity: 0.7 } })], "let-in"],
    ["one after a slot given back", [...BEFORE, start("x"), start("r"), givenBack("x")], "let-in"],
    ["one after a dead holder", [...BEFORE, start("x"), start("r"), dead("a")], "let-in"],
    ["one after a reservation that lapsed", [...BEFORE, start("x"), start("r"), lapsed("b")], "let-in"],
    ["one whose room is taken by those after it", [start("r"), start("x"), start("y"), start("z")], "let-in"],
    ["the first, with more cores than are free", [command("r", { cores: 9, room: { inUse: 7.5, capacity: 8 } })], "let-in"],
    ["the first, with no core free", [command("r", { room: { inUse: 8, capacity: 8 } })], "no-room"],
    ["the first, with the machine fuller than it may be", [command("r", { room: { inUse: 9, capacity: 8 } })], "no-room"],
    ["the first, with memory that leaves no room", [command("r", { room: { inUse: 1, capacity: 0 } })], "no-room"],
    ["the first, with the cores in use not read", [command("r", { room: null })], "let-in"],
    ["the second, with the cores in use not read", [command("a"), command("r", { room: null })], "not-measured"],
    ["the first left, with the cores in use not read", [command("a"), givenBack("a"), command("r", { room: null })], "let-in"],
    ["a command that asks for all there is beside another", [command("a", { room: IDLE }), command("r", { cores: 8, room: IDLE })], "no-room"],
    ["one beside a command that was given all there is", [command("a", { cores: 8, room: IDLE }), command("r", { room: IDLE })], "no-room"],
    ["one that waits behind one that was not let in", [command("a", { cores: 2 }), command("x", { cores: 2 }), command("r", { cores: 1 })], "no-room"],
    ["one that lapsed before it was asked about", [start("r"), lapsed("r")], "over"],
    ["one that is not in the record", [...BEFORE], "over"],
    ["one that saw more room while it waited", [...BEFORE, start("x"), start("r"), seen("r", 2, { inUse: 2, capacity: 8 })], "let-in"],
    ["one that saw room and then less", [start("r"), seen("r", 2, THREE), seen("r", 4, { inUse: 8, capacity: 8 })], "no-room"],
    ["one that could no longer read the cores in use", [...BEFORE, start("r"), seen("r", 2, null)], "not-measured"],
    ["one whose neighbour saw more room", [...BEFORE, start("x"), start("r"), seen("x", 2, { inUse: 2, capacity: 8 })], "no-room"],
    ["one that saw room once it was over", [start("r"), lapsed("r"), seen("r", 61, THREE)], "over"],
  ] as const) test(`${what}: ${is}`, () => expect(answer(entries, "r")).toBe(is));

  test("one that looks again keeps its place before those that came after it", () => {
    const record = [...BEFORE, start("r", { cores: 3 }), start("z"), seen("r", 2, { inUse: 2, capacity: 8 })];
    expect([answer(record, "r"), answer(record, "z")]).toEqual(["let-in", "no-room"]);
  });
  test("whether so many cores are short of the room there is is what the place of a request says", () => {
    const now = (inUse: number, promised: number): MachineNow => ({ cores: 8, settings: { sharePercent: 100, coresKeptBack: 0 }, load: { cores: { at: at(0), cores: inUse, overSeconds: 2 }, memoryUsedPercent: 10 }, memoryWithoutBionic: null, promised });
    for (const [inUse, promised, cores] of [[0, 0, 9], [8, 0, 1], [7.5, 0, 9], [5, 2, 1], [5, 2, 1.5], [5, 0, 1], [0, 8, 1], [9, 1, 1]] as const) {
      const record = [...(promised === 0 ? [] : [start("a", { cores: promised })]), command("r", { cores, room: { inUse, capacity: 8 } })];
      expect([inUse, promised, cores, isShortFor(cores, now(inUse, promised))]).toEqual([inUse, promised, cores, answer(record, "r") === "no-room"]);
    }
  });
  test("once let in, no later entry of the record puts it out but its own end", () => {
    const record = [...BEFORE, start("r")];
    for (const later of [start("z", { cores: 50 }), joined("a", "a1"), givenBack("b"), dead("a"), joined("r", "r1")]) {
      record.push(later);
      expect(answer(record, "r")).toBe("let-in");
    }
    expect(answer([...record, givenBack("r")], "r")).toBe("over");
  });
  test("a second message to an agent whose first holds its slot takes nothing", () => {
    expect(answer([message("m", "a1"), message("r", "a1")], "r")).toBe("held-already");
    expect(answer([start("s"), joined("s", "a1"), message("r", "a1")], "r")).toBe("held-already");
    expect(answer([message("m", "a2"), message("r", "a1")], "r")).toBe("let-in");
    expect(answer([message("r", "a1"), message("m", "a1")], "r")).toBe("let-in");
    expect(answer([message("m", "a1"), givenBack("m"), message("r", "a1")], "r")).toBe("let-in");
  });
  test("of many that ask at once those that are let in never promise more than the room there is", () => {
    for (const cores of [0.5, 1, 1.5, 2, 3]) {
      const record = Array.from({ length: 12 }, (_, one) => start(`n${one}`, { cores }));
      const inside = record.filter((_, one) => answer(record, `n${one}`) === "let-in").length;
      expect(inside).toBe(Math.floor(3 / cores));
    }
  });
});

// ---- agents: their refusal, and the request they give back

const FULL = [start("a"), start("b"), start("x")] as const;
const NO_ROOM = { why: "no-room", cores: 1, free: 0, inUse: 5, capacity: 8, promised: 3 } as const;
const ofRequest = (entries: readonly AdmissionEntry[], lone = false) => ({ entries, request: id("r"), lone });
rule(noAgentWorkWithoutRoom, wordings["no-agent-work-without-room"], [
  ["the start of an agent with no room", ofRequest([...FULL, start("r")]), NO_ROOM, ["1 core", "0 free", "5 in use", "3 promised", "8"]],
  ["a message to an agent that ended, with no room", ofRequest([...FULL, message("r", "a1")]), NO_ROOM, ["1 core"]],
  ["a start that needs more than is left", ofRequest([start("a", { cores: 1.25 }), start("r", { cores: 2 })]), { why: "no-room", cores: 2, free: 1.75, inUse: 5, capacity: 8, promised: 1.25 }, ["2 cores", "1.75 free"]],
  ["a start beside other work with the cores in use not read", ofRequest([start("a"), start("r", { room: null })]), { why: "not-measured", cores: 1, free: 0, inUse: 0, capacity: 0, promised: 1 }, ["could not be read"]],
  ["a start on a machine fuller than it may be", ofRequest([start("a"), start("r", { room: { inUse: 9, capacity: 8 } })]), { why: "no-room", cores: 1, free: 0, inUse: 9, capacity: 8, promised: 1 }, ["0 free", "9 in use"]],
  ["a start whose reservation was over before it was answered", ofRequest([start("r"), lapsed("r")]), { why: "over", cores: 0, free: 0, inUse: 0, capacity: 0, promised: 0 }, ["again"]],
], [
  ["a start with room", ofRequest([start("a"), start("r")])],
  ["the one writing agent of a run on a full machine", ofRequest([...FULL, start("r")], true)],
  ["the one writing agent of a run with the cores in use not read", ofRequest([start("a"), start("r", { room: null })], true)],
  ["a message to an agent that ended, with room", ofRequest([start("a"), message("r", "a1")])],
  ["a second message to an agent, for the first holds its slot", ofRequest([message("m", "a1"), ...FULL, message("r", "a1")])],
]);
test("a start and a message are refused in the same words", () => {
  const words = [start("r"), message("r", "a1")].map((asked) => wordings["no-agent-work-without-room"](noAgentWorkWithoutRoom.decide(ofRequest([...FULL, asked])) ?? { ...NO_ROOM, why: "over" }));
  expect(words[0]).toBe(words[1] ?? "");
});
test("no reason given makes room, and no figure that changes with the machine tells one refusal from the next", () => {
  const { override, measuredAfresh } = noAgentWorkWithoutRoom;
  expect(override).toBe("never");
  expect(new Set<string>(measuredAfresh)).toEqual(new Set(Object.keys(NO_ROOM)));
});

describe("agent-work-gives-its-request-back", () => {
  tried.add(agentWorkGivesItsRequestBack.name);
  const decide = (entries: readonly AdmissionEntry[], lone = false) => agentWorkGivesItsRequestBack.decide(ofRequest(entries, lone));
  const BACK = [{ kind: "slot-given-back", request: id("r") }] as const;
  test("a message with no room is refused, and after its entry the record holds its request given back", () => {
    const record = [...FULL, message("r", "a1")];
    expect(noAgentWorkWithoutRoom.consult(ofRequest(record))?.says).toBe("refuse");
    const ends = decide(record);
    expect(ends).toEqual([...BACK]);
    expect(isIn([...record, ...ends.map((entry) => added(1, entry))])).toEqual(["a reserved", "b reserved", "x reserved"]);
  });
  test("so does a start with no room, and a second message to an agent whose slot is held", () => {
    expect(decide([...FULL, start("r")])).toEqual([...BACK]);
    expect(decide([message("m", "a1"), message("r", "a1")])).toEqual([...BACK]);
  });
  test("what was let in gives nothing back, and what is over already has its end", () => {
    expect(decide([start("a"), start("r")])).toEqual([]);
    expect(decide([...FULL, start("r")], true)).toEqual([]);
    expect(decide([start("r"), lapsed("r")])).toEqual([]);
  });
});

// ---- the agent list

const inSession = (seconds: number, entry: SessionEntry["entry"]): SessionEntry => ({ at: at(seconds), core: { pid: 7, startedAt: at(-10) }, session: SESSION, call: null, override: null, entry });
type Later = readonly (readonly [number, "closed" | "opened"])[];
/** The agent list with one agent that the call of the request `a` started, joined as a1 where it was. */
function agentStarted(isJoined: boolean, later: Later = [], role = "bionic:implementor"): AgentEntry {
  const agentCall = call("call-a");
  const record = [
    inSession(0, { kind: "agent-started", agentCall, name: "A", role, run: null, task: null, worktree: null, brief: null }),
    ...later.map(([seconds, what]) => inSession(seconds, what === "closed" ? { kind: "agent-entry-closed", agentCall, how: "closed" } : { kind: "agent-entry-opened-again", agentCall })),
  ];
  const joins = new Map(isJoined ? [[agentCall, { at: at(2), core: { pid: 7, startedAt: at(-10) }, session: SESSION, agent: agent("a1") }]] : []);
  const entry = sessionState(SESSION, { records: new Map([[SESSION, record]]), joins, used: new Map() }).agents.entries.get(agentCall);
  if (entry === undefined) throw new Error("no entry");
  return entry;
}
function agentA(...later: Later): JoinedAgentEntry {
  const entry = agentStarted(true, later);
  if (entry.joined === null) throw new Error("no joined entry");
  return { ...entry, joined: entry.joined };
}

// ---- what is at work

describe("the writing agents of a run that are at work", () => {
  const isAtWork = (entry: AgentEntry, ...entries: readonly AdmissionEntry[]): boolean => writersAtWork(null, [entry], entries).length === 1;
  for (const [what, entry, entries, is] of [
    ["one started a moment ago, whose reservation stands", agentStarted(false), [start("a")], true],
    ["one that holds its slot", agentA(), [start("a"), joined("a", "a1")], true],
    ["one that has ended and gave its slot back, its entry still open", agentA(), [start("a"), joined("a", "a1"), givenBack("a")], false],
    ["one that has ended and works again after a message", agentA(), [start("a"), joined("a", "a1"), givenBack("a"), message("m", "a1")], true],
    ["one that has ended after the message too", agentA(), [start("a"), joined("a", "a1"), givenBack("a"), message("m", "a1"), givenBack("m")], false],
    ["one that joined after its reservation lapsed", agentA(), [start("a"), lapsed("a"), joined("a", "a1")], true],
    ["one whose reservation lapsed and that never joined", agentStarted(false), [start("a"), lapsed("a")], false],
    ["one no request was ever made for", agentA(), [start("b"), joined("b", "b1"), givenBack("b"), message("m", "b1"), command("c")], true],
    ["one whose entry is closed, its slot not yet given back", agentA([10, "closed"]), [start("a"), joined("a", "a1")], false],
    ["one that changes no file", agentStarted(true, [], "bionic:auditor"), [start("a"), joined("a", "a1")], false],
  ] as const) test(`${what}: ${is ? "at work" : "not"}`, () => expect(isAtWork(entry, ...entries)).toBe(is));
  test("one of another run is not of this one", () => {
    expect(writersAtWork(null, [agentA()], [])).toHaveLength(1);
    expect(writersAtWork(idOf("run", "r1"), [agentA()], [])).toEqual([]);
  });
});

test("a place is taken by each agent at work, by its name, and by each begun task no agent was started for", () => {
  const [one, two] = [idOf("task", "T1"), idOf("task", "T2")];
  const taken = (...agents: readonly AgentEntry[]) => placesTaken({ run: null, agents, begun: [one, two], entries: [] });
  const ended = agentA([10, "closed"]);
  expect(taken()).toEqual([one, two]);
  expect(taken({ ...agentA(), name: "digger", task: one }, { ...ended, task: two })).toEqual(["digger"]);
  expect(taken(ended)).toEqual([one, two]);
});

describe("the times of heavy commands", () => {
  const times = (...entries: readonly AdmissionEntry[]) => timesOfCommands(entries, at(100));
  test("those let in have run since they asked, and those that wait have waited since then", () => {
    expect(times(command("c", { seconds: 10, cores: 2 }), command("d", { seconds: 20, cores: 2 }), command("e", { seconds: 70, cores: 2 }))).toEqual({ testsRan: 90, testsWaited: 80 + 30 });
  });
  test("one that is over, and the work of an agent, count for nothing", () => {
    expect(times(command("c", { seconds: 10 }), givenBack("c"), command("d", { seconds: 20 }), start("a"), message("m", "a1"))).toEqual({ testsRan: 80, testsWaited: 0 });
  });
});

describe("message-takes-a-slot", () => {
  tried.add(messageTakesASlot.name);
  const takes = (entries: readonly AdmissionEntry[], recipient: JoinedAgentEntry | null = agentA()) => messageTakesASlot.decide({ entries, recipient });
  const A1 = agent("a1");
  test("one to a joined agent whose slot was given back, or whose start's reservation lapsed", () => {
    expect(takes([start("a"), joined("a", "a1"), givenBack("a")])).toBe(A1);
    expect(takes([start("a"), lapsed("a")])).toBe(A1);
    expect(takes([start("a"), lapsed("a"), joined("a", "a1")])).toBe(A1);
    expect(takes([start("a"), joined("a", "a1"), dead("a")])).toBe(A1);
    expect(takes([])).toBe(A1);
  });
  test("and it is then a slot under that agent's id at once", () => {
    const record = [start("a"), lapsed("a"), message("r", "a1")];
    expect(requestAtItsPlace.decide({ entries: record, request: id("r") }).answer).toBe("let-in");
    expect(slotsOf(record)[0]).toMatchObject({ is: "held", request: { work: { agent: "a1" } } });
  });
  test("one to an agent that holds its slot takes nothing, whether by its start, by a message or by a reservation that still stands", () => {
    expect(takes([start("a"), joined("a", "a1")])).toBeNull();
    expect(takes([start("a"), lapsed("a"), message("m", "a1")])).toBeNull();
    expect(takes([start("a")])).toBeNull();
  });
  test("what another agent holds is not its own, nor is the reservation of another start", () => {
    expect(takes([start("b"), joined("b", "b1"), message("m", "b1"), command("c")])).toBe(A1);
    expect(takes([start("b")])).toBe(A1);
  });
  test("one to nobody the run has joined takes nothing", () => expect(takes([], null)).toBeNull());
});

describe("start-joins-its-reservation", () => {
  tried.add(declared.startJoinsItsReservation.name);
  const joins = (entries: readonly AdmissionEntry[], inBackground = true) => declared.startJoinsItsReservation.decide({ entries, call: call("call-a"), agent: agent("a1"), inBackground });
  test("the reservation of an agent's start becomes its slot, whatever else stands", () => {
    expect(joins([start("b"), start("a"), command("c")])).toEqual({ kind: "reservation-joined", request: id("a"), agent: agent("a1") });
  });
  for (const [what, entries, inBackground] of [
    ["an agent that was waited for, which has ended by then", [start("a")], false],
    ["one whose reservation has lapsed", [start("a"), lapsed("a")], true],
    ["one whose reservation was given back", [start("a"), givenBack("a")], true],
    ["one that is joined already", [start("a"), joined("a", "a1")], true],
    ["one that asked for no slot", [start("b"), message("m", "a1")], true],
    ["a heavy command of the same call", [asks("a", { kind: "heavy-command", session: SESSION, call: call("call-a") })], true],
  ] as const) test(`${what}: nothing is added`, () => expect(joins(entries, inBackground)).toBeNull());
});

describe("slots-of-closed-agents-given-back", () => {
  tried.add(slotsOfClosedAgentsGivenBack.name);
  const back = (entries: readonly AdmissionEntry[], ...agents: readonly AgentEntry[]) => slotsOfClosedAgentsGivenBack.decide({ entries, agents });
  const HELD = [start("a"), joined("a", "a1")] as const;
  test("a joined slot whose agent's entry is closed", () => expect(back(HELD, agentA([10, "closed"]))).toEqual([{ kind: "slot-given-back", request: id("a") }]));
  test("and so where the clock was put back before the close", () => expect(back(HELD, agentA([-3, "closed"]))).toEqual([{ kind: "slot-given-back", request: id("a") }]));
  test("none whose agent's entry is open, or opened again", () => {
    expect(back(HELD, agentA())).toEqual([]);
    expect(back(HELD, agentA([10, "closed"], [11, "opened"]))).toEqual([]);
  });
  test("none of an agent the list does not hold, of a heavy command, or given back already", () => {
    expect(back([start("b"), joined("b", "b1"), command("c")], agentA([10, "closed"]))).toEqual([]);
    expect(back(HELD)).toEqual([]);
    expect(back([...HELD, givenBack("a")], agentA([10, "closed"]))).toEqual([]);
  });
  test("the slot of a message is given back by a close after it, and not by the one it came after", () => {
    const record = [...HELD, givenBack("a", 20), message("m", "a1", { seconds: 30 })];
    expect(back(record, agentA([10, "closed"]))).toEqual([]);
    expect(back(record, agentA([10, "closed"], [31, "opened"]))).toEqual([]);
    expect(back(record, agentA([10, "closed"], [31, "opened"], [40, "closed"]))).toEqual([{ kind: "slot-given-back", request: id("m") }]);
  });
});

describe("slots-given-back-at-the-end-of-their-work", () => {
  tried.add(slotsGivenBackAtTheEnd.name);
  const back = (entries: readonly AdmissionEntry[], ended: Parameters<typeof slotsGivenBackAtTheEnd.decide>[0]["ended"]): readonly string[] =>
    slotsGivenBackAtTheEnd.decide({ entries, ended }).map(({ kind, request }) => `${kind} ${request}`);
  const RECORD = [start("a"), joined("a", "a1"), command("c"), start("b"), joined("b", "b1")] as const;
  test("the slot of an agent that ended, by its start or by a message", () => {
    expect(back(RECORD, { agent: agent("a1") })).toEqual(["slot-given-back a"]);
    expect(back([message("m", "a1")], { agent: agent("a1") })).toEqual(["slot-given-back m"]);
  });
  test("the reservation of a heavy command that ended", () => expect(back(RECORD, { command: call("call-c") })).toEqual(["slot-given-back c"]));
  test("nothing where nothing is held, and no agent's start by the end of its call", () => {
    expect(back([...RECORD, givenBack("a")], { agent: agent("a1") })).toEqual([]);
    expect(back([...RECORD, lapsed("c")], { command: call("call-c") })).toEqual([]);
    expect(back(RECORD, { command: call("call-b") })).toEqual([]);
  });
});

// ---- time, and the processes that hold

describe("reservations-lapse", () => {
  tried.add(reservationsLapse.name);
  const over = (entries: readonly AdmissionEntry[], seconds: number): readonly string[] => reservationsLapse.decide({ entries, now: at(seconds) }).map(({ request }) => request);
  test("one not joined within its life lapses by one entry, and counts no more", () => {
    const record = [start("a"), command("c")];
    const ends = reservationsLapse.decide({ entries: record, now: at(RESERVATION_SECONDS + 1) });
    expect(ends).toEqual([{ kind: "reservation-lapsed", request: id("a") }, { kind: "reservation-lapsed", request: id("c") }]);
    const after = [...record, ...ends.map((entry) => added(40, entry))];
    expect(isIn(after)).toEqual([]);
    expect(over(after, 1000)).toEqual([]);
  });
  test("one stands to the last second of its life, and where the clock was put back", () => {
    expect(over([start("a")], RESERVATION_SECONDS)).toEqual([]);
    expect(over([start("a")], -500)).toEqual([]);
  });
  test("the life of one that waited for room begins when it last saw the room, which is when it may have been let in", () => {
    const record = [command("c"), seen("c", 2, THREE), seen("c", 20, THREE)];
    expect(over(record, 20 + RESERVATION_SECONDS)).toEqual([]);
    expect(over(record, 21 + RESERVATION_SECONDS)).toEqual(["c"]);
  });
  test("one joined within its life is a slot, and no time ends it; nor the slot of a message", () => expect(over([start("a"), joined("a", "a1"), message("m", "b1")], 100_000)).toEqual([]));
  test("its life is longer than the age of any figure a yes may rest on, its measuring, and the time a program takes to show", () => expect(RESERVATION_SECONDS).toBe(35));
});

describe("the processes that hold slots", () => {
  tried.add(holdersAskedAfter.name).add(deadHoldersNoted.name);
  const RECORD = [start("a"), joined("a", "a1"), command("c"), start("b", { harness: OTHER_HOST }), start("d", { harness: LATER_HOST })] as const;
  const holders = (...are: readonly (readonly [ProcessIdentity, "alive" | "dead" | "unknown"])[]) => are.map(([harness, alive]) => ({ harness, alive }));
  test("each is asked after once, and a later process of the same id is another", () => expect(holdersAskedAfter.decide({ entries: RECORD })).toEqual([HOST, OTHER_HOST, LATER_HOST]));
  test("a dead one is noted once for each of its slots, and the next reader does not ask the system about it", () => {
    const noted = deadHoldersNoted.decide({ entries: RECORD, holders: holders([HOST, "dead"], [OTHER_HOST, "alive"], [LATER_HOST, "alive"]) });
    expect(noted).toEqual([{ kind: "holder-dead", request: id("a") }, { kind: "holder-dead", request: id("c") }]);
    const after = [...RECORD, ...noted.map((entry) => added(70, entry))];
    expect(holdersAskedAfter.decide({ entries: after })).toEqual([OTHER_HOST, LATER_HOST]);
    expect(deadHoldersNoted.decide({ entries: after, holders: holders([HOST, "dead"]) })).toEqual([]);
    expect(isIn(after)).toEqual(["b reserved", "d reserved"]);
  });
  test("where the list of processes could not be read, each counts as alive and its slot is not given away", () => {
    expect(deadHoldersNoted.decide({ entries: RECORD, holders: holders([HOST, "unknown"], [OTHER_HOST, "unknown"]) })).toEqual([]);
    expect(deadHoldersNoted.decide({ entries: RECORD, holders: [] })).toEqual([]);
    expect(requestAtItsPlace.decide({ entries: [...FULL, start("r")], request: id("r") }).answer).toBe("no-room");
  });
  test("what became of the process that wrote a request changes nothing, for the request names the one that hosts the work", () => {
    expect(slotsOf([start("a")])[0]?.request.harness).toEqual(HOST);
    expect(holdersAskedAfter.decide({ entries: [start("a")] })).toEqual([HOST]);
  });
  test("with no slot nobody is asked after", () => expect(holdersAskedAfter.decide({ entries: [start("a"), givenBack("a")] })).toEqual([]));
});

// ---- the module, and the places of the shell

describe("the rules of this part", () => {
  test("each has its cases here, and the module gives it out", () => {
    expect([...tried].toSorted()).toEqual(slotRules.map(({ name }) => name).toSorted());
    expect(slotRules.filter((one) => !rules.includes(one))).toEqual([]);
  });
});

describe("the places of the shell", () => {
  /** What is decided of the machine's room and of the hold of a heavy command has rules of its own, some of them in the same files. */
  const ROOM = new Set([1121, 1160, 1164, 1252, 1338, 1375, 1377, 1537, 1551]);
  const isOfSlots = ({ file, line }: Place): boolean => file === "hooks/poker/roster.sh" || (file === "hooks/session-poker.sh" && line > 800 && line < 820) || (file === "payload/scripts/lib/gate.sh" && !ROOM.has(line));
  const ofSlots = placesOf("admission").filter(isOfSlots);
  test("each place on slots, reservations and their holders is carried", () => {
    expect(ofSlots).toHaveLength(46);
    expect(faultsIn(ofSlots, allRules)).toEqual([]);
  });
  test("a carrier that says nothing is told of", () => {
    const [place] = ofSlots;
    if (place === undefined) throw new Error("no place");
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn([{ ...place, carriedBy }], allRules)).toHaveLength(1);
  });
});
