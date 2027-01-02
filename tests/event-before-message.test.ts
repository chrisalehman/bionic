// The guardrail on a message to an agent from end to end: which agent a message reaches, when it takes a slot and when none, where it is
// refused, what it does with the agent's entry, which message is recorded as the agent's instruction, and what becomes of several at one
// moment. Each case is put to the plugin as it ships, through the stub.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, statSync, unlinkSync } from "node:fs";
import { cpus } from "node:os";
import { dirname } from "node:path";
import type { AgentState } from "../payload/ts/domain/agents/types.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { sessionOf } from "../payload/ts/operations/sessions.ts";
import { readProcesses } from "../payload/ts/system/processes.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { type Admission, admissionAt, admissionOf, keepInAdmission, lineIn, quiet, slotOf } from "./support/admission-record.ts";
import { kept, open, PROMPT, type Setting, worldOf } from "./support/guarded-command.ts";
import { git } from "./support/host.ts";
import { keepJoin, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { committed, planAt, RUN } from "./support/run-on-disk.ts";
import { entriesIn } from "./support/tool-answers.ts";
import { valueOf } from "./support/value-of.ts";

const LIMIT = 60_000;
const WRITER = "bionic:implementor";
const OTHER = "0a1b2c3d-1111-4222-8333-444455556666";

// ---- a world with agents

/** An agent of the session, which has joined its entry unless that is said. It is of the run, for no task, and holds no slot. */
interface Agent {
  readonly name: string;
  readonly id?: string;
  /** In minutes after the run began. */
  readonly joined?: number;
  readonly role?: string;
  readonly task?: string;
  readonly run?: string | null;
  readonly closed?: true;
}
const callOf = (name: string) => idOf("tool-call", `call-${name}`);
function started({ name, role = WRITER, task, run = RUN, closed }: Agent): readonly SessionEntry["entry"][] {
  return [
    { kind: "agent-started", agentCall: callOf(name), name: name.replace(/-again$/, ""), role, run: run === null ? null : idOf("run", run), task: task === undefined ? null : idOf("task", task), worktree: null, brief: null },
    ...(closed === undefined ? [] : [{ kind: "agent-entry-closed", agentCall: callOf(name), how: "ended" } as const]),
  ];
}
interface Given extends Setting {
  readonly agents?: readonly Agent[];
  /** The cores an agent of the plan takes. Next to nothing where it is not said. */
  readonly each?: number;
}
const row = (id: string): string => `| ${id} | 4 | build | Dig ${id} | - | 30 | - | ${id}.ts | - |`;
/** One that is at work: no request was ever made for it, so nothing says that it ended. */
const AT_WORK: Agent = { name: "walker", id: "a2", task: "T2" };
const DIGGER: Agent = { name: "digger", id: "a1", task: "T1" };
function ready({ agents = [DIGGER], each = 0.01, entries = [], ...setting }: Given = {}): World {
  const one = worldOf({ tasks: [row("T1"), row("T2"), "| T3 | 4 | verify | Look at it | - | 30 | - | - | - |"], ...setting, entries: [...agents.flatMap(started), ...entries] });
  for (const { name, id, joined = 2 } of agents) if (id !== undefined) keepJoin(one, callOf(name), id, at(joined));
  quiet(one, { kind: "agent-measured", agent: idOf("agent", "a0"), plan: planAt(one), cores: each, seconds: 60 });
  return one;
}
/** Every agent of these has ended: its slot was given back, and its entry stands as it is. */
function haveEnded(one: World, ...ids: readonly string[]): void {
  keepInAdmission(one, ids.flatMap((id) => slotOf(id, "message")).map((entry) => lineIn(at(3), entry)));
  givesBack(one, ...ids);
}
/** The turn of each ends, and its slot is given back. */
function givesBack(one: World, ...ids: readonly string[]): void {
  keepInAdmission(one, ids.map((id) => lineIn(at(3), { kind: "slot-given-back", request: idOf("slot-request", `slot-${id}`) })));
}
/** The agent holds a slot, which a message took for it. The process that holds it lives: it is this one. */
async function holdsASlot(one: World, id: string): Promise<void> {
  const own = valueOf(await readProcesses([process.pid], deadlineIn(3000))).get(process.pid);
  if (own === undefined) throw new Error("this process is not among those that run");
  keepInAdmission(one, slotOf(id, "message").map((entry) => lineIn(at(3), entry.kind === "slot-requested" ? { ...entry, harness: own.who } : entry)));
}

// ---- a message, and what it leaves

interface Sent {
  readonly call?: string;
  readonly message?: unknown;
  /** The agent that sends it. */
  readonly by?: string;
}
const sent = (claude: ClaudeCode, to: string | undefined, { call = "toolu_1", message = "Dig on.", by }: Sent = {}): Promise<Heard> => claude.happened("PreToolUse", "SendMessage", {
  tool_use_id: call, tool_input: { ...(to === undefined ? {} : { to }), message }, ...(by === undefined ? {} : { agent_id: by, agent_type: WRITER }),
});
const NOTHING: Admission = { entries: [], standing: [] };
const slotsIn = (one: World): Admission => (existsSync(admissionAt(one)) ? admissionOf(one) : NOTHING);
/** The agent each message took a slot for, by the call of the message. */
const taken = (one: World): readonly (readonly [string, string])[] => slotsIn(one).entries.flatMap((entry) =>
  (entry.kind === "slot-requested" && entry.work.kind === "agent-message" && !String(entry.request).startsWith("slot-") ? [[String(entry.work.call), String(entry.work.agent)] as const] : []));
const openedAgain = (one: World): readonly string[] => kept(one, "agent-entry-opened-again").map(({ agentCall }) => String(agentCall));
async function stateOf(one: World, name: string): Promise<AgentState["is"] | undefined> {
  return (await sessionOf(idOf("session", SESSION), await storeOf(one))).agents.entries.get(callOf(name))?.state.is;
}
const PASSED = ["none", [], []];
const came = ({ decision, reasons, context }: Heard): readonly unknown[] => [decision, reasons, context];
/** The message goes on and leaves nothing: neither a request for a slot nor an entry. */
async function takesNothing(one: World, to: string | undefined, how: Sent = {}): Promise<void> {
  await using claude = open(one);
  const before = [slotsIn(one), openedAgain(one)];
  expect(came(await sent(claude, to, how))).toEqual(PASSED);
  expect([slotsIn(one), openedAgain(one)]).toEqual(before);
}

describe("WHOM IT REACHES", () => {
  for (const [what, to] of [["its id", "a1"], ["its name", "digger"], ["its name with Claude Code's own reference after it", "digger [3fa9c1]"]] as const) {
    test(`a message by ${what} to an agent that holds no slot takes one under the agent's id, at once`, async () => {
      const one = ready();
      haveEnded(one, "a1");
      await using claude = open(one);
      expect(came(await sent(claude, to))).toEqual(PASSED);
      expect(taken(one)).toEqual([["toolu_1", "a1"]]);
      expect(slotsIn(one).standing).toEqual(["toolu_1"]);
      const asked = slotsIn(one).entries.at(-1);
      // The stub stands for Claude Code, and it runs in this process.
      expect(asked).toMatchObject({ kind: "slot-requested", cores: 0.01, harness: { pid: process.pid }, work: { session: SESSION } });
    }, LIMIT);
  }
  test("of two agents that had one name it reaches the one that joined last, and by its id the other", async () => {
    const one = ready({ agents: [{ ...DIGGER, joined: 9 }, { ...DIGGER, name: "digger-again", id: "a3", joined: 5 }] });
    haveEnded(one, "a1", "a3");
    await using claude = open(one);
    await sent(claude, "digger");
    await sent(claude, "a3", { call: "toolu_2" });
    expect(taken(one)).toEqual([["toolu_1", "a1"], ["toolu_2", "a3"]]);
  }, LIMIT);
  for (const [what, to, agents] of [
    ["a name no agent has", "nobody", [DIGGER]], ["the id of no agent", "a9", [DIGGER]], ["no recipient", undefined, [DIGGER]],
    ["an agent that has not joined its entry", "digger", [{ name: "digger", task: "T1" }]],
    ["an agent of another run", "digger", [{ ...DIGGER, run: "a-hedge" }]], ["an agent of no run", "a1", [{ name: "digger", id: "a1", run: null }]],
  ] as const) {
    test(`one to ${what} takes nothing and is not refused, also where the machine has no room`, async () => {
      const one = ready({ agents: [...agents, AT_WORK], each: 500 });
      await takesNothing(one, to);
    }, LIMIT);
  }
  test("one an agent sends takes a slot as the orchestrator's does", async () => {
    const one = ready({ agents: [DIGGER, AT_WORK] });
    haveEnded(one, "a1");
    await using claude = open(one);
    expect(came(await sent(claude, "digger", { by: "a2" }))).toEqual(PASSED);
    expect(taken(one)).toEqual([["toolu_1", "a1"]]);
  }, LIMIT);
  test("one that is of Claude Code's own protocol, and no text, takes a slot too, for the agent wakes up to it", async () => {
    const one = ready();
    haveEnded(one, "a1");
    await using claude = open(one);
    expect(came(await sent(claude, "digger", { message: { type: "shutdown_request", reason: "done" } }))).toEqual(PASSED);
    expect(taken(one)).toEqual([["toolu_1", "a1"]]);
  }, LIMIT);
  for (const [what, setting] of [
    ["a session in which bionic is not active", { inactive: true }], ["a session whose run is closed", { run: [{ kind: "run-closed", how: "finished", reason: null }] }], ["a project without a run", { noRun: true }],
  ] as const) test(`in ${what} a message takes nothing`, () => takesNothing(ready(setting), "digger"), LIMIT);
});

describe("THE SLOT", () => {
  test("a message to an agent whose slot is still held takes nothing, however full the machine is", async () => {
    const one = ready({ agents: [DIGGER, AT_WORK], each: 500 });
    await holdsASlot(one, "a1");
    await takesNothing(one, "digger");
    await takesNothing(one, "a1", { call: "toolu_2" });
  }, LIMIT);
  test("nor does one to an agent whose start takes no place among those that write", async () => {
    for (const agent of [{ name: "looker", id: "a4", role: "bionic:researcher" }, { name: "looker", id: "a4", task: "T3" }]) await takesNothing(ready({ agents: [agent, AT_WORK], each: 500 }), "looker");
  }, LIMIT);
  test("for an agent whose task the plan no longer holds its role decides, as for one without a task", async () => {
    const [writes, reads] = [{ name: "digger", id: "a1", task: "T9" }, { name: "looker", id: "a4", task: "T9", role: "bionic:critic" }];
    const one = ready({ agents: [writes, reads] });
    haveEnded(one, "a1", "a4");
    await using claude = open(one);
    for (const [at, to] of ["looker", "digger"].entries()) expect(came(await sent(claude, to, { call: `toolu_${at}` }))).toEqual(PASSED);
    expect(taken(one)).toEqual([["toolu_1", "a1"]]);
  }, LIMIT);
  test("a slot whose holder is dead is none, and the message notes it", async () => {
    const one = ready();
    keepInAdmission(one, slotOf("a1", "message").map((entry) => lineIn(at(3), entry)));
    await using claude = open(one);
    expect(came(await sent(claude, "digger"))).toEqual(PASSED);
    expect(slotsIn(one).entries.map(({ kind }) => kind)).toEqual(["slot-requested", "holder-dead", "slot-requested"]);
    expect(slotsIn(one).standing).toEqual(["toolu_1"]);
  }, LIMIT);
  test("where the machine has no room the message is refused as a start is, and holds nothing, and to the only agent that writes it goes on", async () => {
    const one = ready({ agents: [DIGGER, AT_WORK], each: 500 });
    haveEnded(one, "a1");
    await using claude = open(one);
    const heard = await sent(claude, "digger");
    expect([heard.decision, heard.reasons.length]).toEqual(["refused", 1]);
    expect(heard.reasons[0]).toContain("bionic: no agent was started, because the machine has no room for one more: it needs 500 cores");
    expect(heard.reasons[0]).toContain("At work: walker.");
    expect([taken(one), slotsIn(one).standing]).toEqual([[], []]);

    const alone = ready({ each: 500 });
    haveEnded(alone, "a1");
    await using other = open(alone);
    expect(came(await sent(other, "digger"))).toEqual(PASSED);
    expect(slotsIn(alone).standing).toEqual(["toolu_1"]);
  }, LIMIT);
  test("the agent itself and its own begun task are not counted as at work beside it", async () => {
    // Its start's reservation lapsed before it joined, so it is at work and holds no slot.
    const one = ready({ each: 500, run: [{ kind: "task-started", task: idOf("task", "T1"), worktree: null }] });
    const [asked] = slotOf("a1", "start");
    if (asked?.kind !== "slot-requested") throw new Error("a slot begins with its request");
    const work = { kind: "agent-start", session: idOf("session", SESSION), call: callOf("digger") } as const;
    keepInAdmission(one, [{ ...asked, work }, { kind: "reservation-lapsed", request: asked.request } as const].map((entry) => lineIn(at(3), entry)));
    await using claude = open(one);
    expect(came(await sent(claude, "digger"))).toEqual(PASSED);
    expect(slotsIn(one).standing).toEqual(["toolu_1"]);
  }, LIMIT);
  test("a task that was begun and has no agent yet counts as one at work", async () => {
    const one = ready({ each: 500, run: [{ kind: "task-started", task: idOf("task", "T2"), worktree: null }] });
    haveEnded(one, "a1");
    await using claude = open(one);
    const { decision, reasons } = await sent(claude, "digger");
    expect([decision, reasons.join().includes("At work: T2.")]).toEqual(["refused", true]);
  }, LIMIT);
  test("a halt, a full test run that is due and the number of agents the principal allows hold back no message", async () => {
    const one = ready({
      agents: [DIGGER, AT_WORK], head: ["regression: 1", "parallel-budget: source=user writers=1"], run: [{ kind: "halt-given", words: "wait for rain", direction: PROMPT }],
      then: ({ project }) => { committed(project, { "c.ts": "c" }); },
    });
    haveEnded(one, "a1");
    await using claude = open(one);
    expect(came(await sent(claude, "digger"))).toEqual(PASSED);
    expect(slotsIn(one).standing).toEqual(["toolu_1"]);
  }, LIMIT);
  test("where git cannot be asked whether a full test run goes on a message goes on, since no such run holds one back", async () => {
    const one = ready({ head: ["regression: 1"] });
    haveEnded(one, "a1");
    git(one.project, "config", "filter.one.clean", "cat");
    await using claude = open(one);
    expect(came(await sent(claude, "digger"))).toEqual(PASSED);
    expect(slotsIn(one).standing).toEqual(["toolu_1"]);
  }, LIMIT);
  test("where the agents of another session cannot be read the message goes on and says so, as a start does", async () => {
    const one = ready();
    haveEnded(one, "a1");
    keepLines(one, [lineOf(at(1), { kind: "session-activated", page: "canonical-sdlc" }, OTHER)], OTHER);
    chmodSync(keptAt(one, sessionRecord.place, { session: OTHER }), 0);
    await using claude = open(one);
    expect(came(await sent(claude, "digger"))).toEqual(["none", [], [wordingOfRule({ rule: "agent-list-not-read", facts: { sessions: [OTHER] } })]]);
    expect(slotsIn(one).standing).toEqual(["toolu_1"]);
  }, LIMIT);
});

describe("THE ENTRY", () => {
  test("a message that is let in opens the agent's closed entry again, and one that is refused leaves it closed", async () => {
    const closed: Agent = { ...DIGGER, closed: true };
    const one = ready({ agents: [closed] });
    haveEnded(one, "a1");
    expect(await stateOf(one, "digger")).toBe("ended");
    await using claude = open(one);
    expect(came(await sent(claude, "digger"))).toEqual(PASSED);
    expect([await stateOf(one, "digger"), openedAgain(one)]).toEqual(["working", ["call-digger"]]);
    // It is open now, so the next message has nothing to open.
    expect(came(await sent(claude, "digger", { call: "toolu_2" }))).toEqual(PASSED);
    expect([openedAgain(one), slotsIn(one).standing]).toEqual([["call-digger"], ["toolu_1"]]);

    const full = ready({ agents: [closed, AT_WORK], each: 500 });
    haveEnded(full, "a1");
    await using other = open(full);
    expect((await sent(other, "digger")).decision).toBe("refused");
    expect([await stateOf(full, "digger"), openedAgain(full)]).toEqual(["ended", []]);
  }, LIMIT);
  test("so does one that takes no slot, to an agent that only reads and to one whose slot is still held", async () => {
    const [reads, holds] = [ready({ agents: [{ name: "digger", id: "a1", role: "bionic:critic", closed: true }] }), ready({ agents: [{ ...DIGGER, closed: true }] })];
    await holdsASlot(holds, "a1");
    for (const one of [reads, holds]) {
      await using claude = open(one);
      expect(came(await sent(claude, "digger"))).toEqual(PASSED);
      expect([await stateOf(one, "digger"), taken(one)]).toEqual(["working", []]);
    }
  }, LIMIT);
  test("where it cannot be opened the message is refused, says why, and holds no slot", async () => {
    const one = ready({ agents: [{ ...DIGGER, closed: true }] });
    haveEnded(one, "a1");
    await using claude = open(one);
    chmodSync(keptAt(one, sessionRecord.place, { session: SESSION }), 0o400);
    const { decision, reasons } = await sent(claude, "digger");
    expect([decision, reasons.length]).toEqual(["refused", 1]);
    expect(reasons[0]).toContain("bionic: no agent was set to work, because its entry on the agent list could not be kept: EACCES");
    expect([taken(one), slotsIn(one).standing]).toEqual([[["toolu_1", "a1"]], []]);
  }, LIMIT);
});

describe("THE INSTRUCTION", () => {
  type Given = Extract<RunEntry["entry"], { readonly kind: "instruction-given" }>;
  const DIG = "Merge the working branch before you ask for your landing.";
  const given = (number: number, words = DIG, { id, task }: Pick<Agent, "id" | "task"> = DIGGER): Given => ({
    kind: "instruction-given", instruction: idOf("instruction", `I${number}`), words, task: task === undefined ? null : idOf("task", task), agent: idOf("agent", id ?? ""), direction: null, own: null,
  });
  const shown = (number: number, agent = "a1"): RunEntry["entry"] => ({ kind: "instruction-shown", instruction: idOf("instruction", `I${number}`), agent: idOf("agent", agent) });
  const recorded = (one: World): readonly RunEntry["entry"][] => entriesIn(one, RUN, "instruction-given", "instruction-shown");

  test("a message to an agent at work is recorded as its instruction, which it alone is told with its next tool call", async () => {
    const one = ready({ agents: [DIGGER, AT_WORK] });
    await using claude = open(one);
    expect(came(await sent(claude, "digger", { message: DIG }))).toEqual(PASSED);
    expect(recorded(one)).toEqual([given(1)]);
    const ended = (by: string, call: string): Promise<Heard> => claude.happened("PostToolUse", "Bash", { tool_use_id: call, tool_input: { command: "ls" }, tool_response: {}, duration_ms: 5, agent_id: by, agent_type: WRITER });
    expect((await ended("a2", "toolu_2")).context).toEqual([]);
    expect((await ended("a1", "toolu_3")).context).toEqual([wordingOfRule({ rule: "instruction-is-told-to-its-agent", facts: { instructions: [`I1: ${DIG}`] } })]);
    expect((await ended("a1", "toolu_4")).context).toEqual([]);
    expect(recorded(one)).toEqual([given(1), shown(1)]);
  }, LIMIT);
  test("one to an agent whose turn has ended is its next turn, so it is recorded as shown at once, and one it was sent before that stays unread", async () => {
    const one = ready();
    await holdsASlot(one, "a1");
    await using claude = open(one);
    await sent(claude, "digger", { message: "Dig deeper." });
    givesBack(one, "a1");
    expect(came(await sent(claude, "digger", { call: "toolu_2", message: DIG }))).toEqual(PASSED);
    expect(recorded(one)).toEqual([given(1, "Dig deeper."), given(2), shown(2)]);
    expect(slotsIn(one).standing).toEqual(["toolu_2"]);
  }, LIMIT);
  test("by its id, with Claude Code's reference, and with no task or of a type no role names, an agent that may write is instructed", async () => {
    const other: Agent = { name: "other", id: "a5", role: "general-purpose" };
    const one = ready({ agents: [DIGGER, other] });
    await using claude = open(one);
    for (const [at, to] of ["a1", "digger [3fa9c1]", "other"].entries()) await sent(claude, to, { call: `toolu_${at}`, message: DIG });
    expect(recorded(one)).toEqual([given(1), given(2), given(3, DIG, other)]);
  }, LIMIT);
  test("its words are recorded whole, in their lines, with each known secret covered", async () => {
    const one = ready();
    await using claude = open(one);
    await sent(claude, "digger", { message: "Two things:\n- dig | deeper\n- export API_KEY=Zx81SpectrumPlus" });
    expect(recorded(one)).toEqual([given(1, "Two things:\n- dig | deeper\n- export API_KEY=[masked]")]);
  }, LIMIT);
  test("nothing is recorded of one to an agent that only reads, to one whose entry is closed or whose task has landed, to nobody, from an agent, of no words, and of Claude Code's own protocol", async () => {
    const head = { commit: idOf("commit", "0123456789abcdef0123456789abcdef01234567") };
    const one = ready({
      agents: [DIGGER, { name: "reader", id: "a5", role: "Explore" }, { name: "gone", id: "a6", closed: true }, { name: "landed", id: "a7", task: "T2" }],
      run: [{ kind: "task-started", task: idOf("task", "T2"), worktree: null }, { kind: "landed", task: idOf("task", "T2"), ...head, how: "by-hand" }],
    });
    await using claude = open(one);
    const others: readonly (readonly [string, Sent])[] = [
      ["reader", {}], ["gone", {}], ["landed", {}], ["nobody", {}], ["digger", { by: "a7" }], ["digger", { message: " \n" }], ["digger", { message: { type: "shutdown_request", reason: "done" } }],
    ];
    for (const [at, [to, how]] of others.entries()) expect(came(await sent(claude, to, { message: DIG, ...how, call: `toolu_${at}` }))).toEqual(PASSED);
    expect(recorded(one)).toEqual([]);
    // A text that is written like an object of that protocol is words all the same.
    await sent(claude, "digger", { call: "toolu_9", message: '{"type":"shutdown_request"}' });
    expect(recorded(one)).toEqual([given(1, '{"type":"shutdown_request"}')]);
  }, LIMIT);
  test("before the plan is approved a message is no instruction, and an approval once given counts, whatever became of the plan since", async () => {
    const before = ready({ unapproved: true });
    await using claude = open(before);
    expect(came(await sent(claude, "digger", { message: DIG }))).toEqual(PASSED);
    expect(recorded(before)).toEqual([]);
    const after = ready({ then: (one) => { unlinkSync(planAt(one)); } });
    await holdsASlot(after, "a1");
    await using other = open(after);
    expect(came(await sent(other, "digger", { message: DIG }))).toEqual(PASSED);
    expect(recorded(after)).toEqual([given(1)]);
  }, LIMIT);
  test("one that is refused for want of room is recorded only once it is let in", async () => {
    const one = ready({ agents: [DIGGER, AT_WORK], each: 500 });
    haveEnded(one, "a1");
    await using claude = open(one);
    expect((await sent(claude, "digger", { message: DIG })).decision).toBe("refused");
    expect(recorded(one)).toEqual([]);
    haveEnded(one, "a2");
    expect(came(await sent(claude, "digger", { call: "toolu_2", message: DIG }))).toEqual(PASSED);
    expect(recorded(one)).toEqual([given(1), shown(1)]);
  }, LIMIT);
  test("where it cannot be recorded the message goes on all the same, and the orchestrator is told so", async () => {
    const one = ready();
    haveEnded(one, "a1");
    await using claude = open(one);
    chmodSync(keptAt(one, runRecord.place, { run: RUN }), 0o400);
    const { decision, reasons, context } = await sent(claude, "digger", { message: DIG });
    expect([decision, reasons, context.length]).toEqual(["none", [], 1]);
    expect(context[0]).toStartWith(wordingOfMessage({ message: "message-not-recorded", facts: { agent: "digger", fault: "EACCES" } }).split("EACCES")[0] ?? "-");
    expect(context[0]).toContain("EACCES");
    expect([recorded(one), slotsIn(one).standing]).toEqual([[], ["toolu_1"]]);
  }, LIMIT);
  test("several at one moment are each recorded, under a number of its own", async () => {
    const one = ready();
    await using claude = open(one);
    const all = [1, 2, 3, 4, 5, 6];
    await Promise.all(all.map((at) => sent(claude, "digger", { call: `toolu_${at}`, message: `Dig hole ${at}.` })));
    // A number that two gave at once is the earlier one's, and the later one gives its own again under another.
    const standing = [...new Map(entriesIn(one, RUN, "instruction-given").toReversed().map((entry) => [entry.instruction, entry.words])).entries()];
    expect(standing.map(([, words]) => words).toSorted()).toEqual(all.map((at) => `Dig hole ${at}.`));
    expect(standing.map(([number]) => String(number)).toSorted()).toEqual(all.map((at) => `I${at}`));
  }, LIMIT);
});

describe("SEVERAL AT ONE MOMENT", () => {
  const MANY = [1, 2, 3, 4, 5, 6];
  test("of messages to one agent one takes the slot, and none is refused", async () => {
    const one = ready();
    haveEnded(one, "a1");
    await using claude = open(one);
    const heard = await Promise.all(MANY.map((at) => sent(claude, "digger", { call: `toolu_${at}` })));
    expect(heard.map(came)).toEqual(MANY.map(() => PASSED));
    expect(slotsIn(one).standing).toHaveLength(1);
  }, LIMIT);
  test("of messages to several agents, where the machine has room for one more, one is let in, and the others are refused by their place and hold nothing", async () => {
    const agents = MANY.map((at): Agent => ({ name: `d${at}`, id: `a${at}0` }));
    // Each takes more than half of the cores there are.
    const one = ready({ agents: [...agents, AT_WORK], each: 0.6 * cpus().length });
    haveEnded(one, ...agents.map(({ id = "" }) => id));
    await using claude = open(one);
    const heard = await Promise.all(MANY.map((at) => sent(claude, `d${at}`, { call: `toolu_${at}` })));
    expect(heard.filter(({ decision }) => decision === "none")).toHaveLength(1);
    expect(slotsIn(one).standing).toHaveLength(1);
    for (const { reasons } of heard.filter(({ decision }) => decision === "refused")) expect(reasons.join()).toMatch(/^bionic: no agent was (set to work, because there is no room|started, because the machine has no room)/);
  }, LIMIT);
});

describe("WHAT CANNOT BE READ", () => {
  test("a message that needs a slot is refused where the plan is gone or cannot be read, by that alone, and one that needs none goes on", async () => {
    for (const [plan, take] of [["absent", unlinkSync], ["not-read", (path: string) => { chmodSync(path, 0); }]] as const) {
      const one = ready({ agents: [DIGGER, AT_WORK], each: 500, then: (there) => { take(planAt(there)); } });
      haveEnded(one, "a1");
      await using claude = open(one);
      expect(came(await sent(claude, "digger"))).toEqual(["refused", [wordingOfRule({ rule: "run-can-be-read", facts: { run: RUN, record: "read", plan } })], []]);
      expect(slotsIn(one).standing).toEqual([]);
      await holdsASlot(one, "a2");
      expect(came(await sent(claude, "walker", { call: "toolu_2" }))).toEqual(PASSED);
    }
  }, LIMIT);
  const PLACES: Readonly<Record<string, (one: World) => string>> = {
    "the session's record": (one) => keptAt(one, sessionRecord.place, { session: SESSION }),
    "the run's record": (one) => keptAt(one, runRecord.place, { run: RUN }),
    "the sessions of the project": (one) => dirname(dirname(keptAt(one, sessionRecord.place, { session: SESSION }))),
    "the record of the machine's slots": admissionAt,
  };
  for (const [what, place] of Object.entries(PLACES)) {
    test(`a message is refused where ${what} cannot be read, and goes on once it can be again`, async () => {
      const one = ready({ agents: [{ ...DIGGER, closed: true }] });
      haveEnded(one, "a1");
      const mode = statSync(place(one)).mode & 0o777;
      await using claude = open(one);
      chmodSync(place(one), 0);
      const { entries, decision } = await sent(claude, "digger");
      chmodSync(place(one), mode);
      expect([entries, decision]).toEqual([[{ tool: "before-agent-start", came: "failure" }], "refused"]);
      expect([taken(one), openedAgain(one)]).toEqual([[], []]);
      expect(came(await sent(claude, "digger", { call: "toolu_2" }))).toEqual(PASSED);
      expect(slotsIn(one).standing).toEqual(["toolu_2"]);
    }, LIMIT);
  }
});
