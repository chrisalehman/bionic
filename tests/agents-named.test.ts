// Which agent a name or an id means, and which agents a session holds or a run has, read from the records of every session.
import "./preload.ts";
import { expect, test } from "bun:test";
import type { AgentEntry } from "../payload/ts/domain/agents/types.ts";
import type { SessionEntry } from "../payload/ts/formats/records/session-record.ts";
import { agentNamed, agentsHeldBy, agentsOfRun, allSessions, notReadTold } from "../payload/ts/operations/agents-named.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World, world } from "./start/planted.ts";
import { keepJoin, keepLines, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";

const OTHER = "1a2b3c4d-1111-4222-8333-444455556666";
const DAMAGED = "2b3c4d5e-1111-4222-8333-444455556666";
const [OWN_ID, OTHER_ID, RUN] = [idOf("session", SESSION), idOf("session", OTHER), idOf("run", "wave-1")];
type Entry = SessionEntry["entry"];
const keep = (one: World, of: string, ...entries: readonly Entry[]): void => keepLines(one, entries.map((entry, i) => lineOf(at(i), entry, of)), of);
const call = (name: string) => idOf("tool-call", `toolu_${name}`);
const started = (of: string, name: string | null, run: string | null = RUN): Entry =>
  ({ kind: "agent-started", agentCall: call(of), name, role: null, run: run === null ? null : idOf("run", run), task: null, worktree: null, brief: null });
const ended = (of: string): Entry => ({ kind: "agent-entry-closed", agentCall: call(of), how: "ended" });
const callsOf = (agents: readonly AgentEntry[]): readonly string[] => agents.map(({ agentCall }) => agentCall);

test("an agent is meant by its id before any name, by the name of one at work before a closed one's, and of several by the later", async () => {
  const one = world();
  keep(one, SESSION, started("a", "digger"), started("b", "digger"), started("c", "digger"), started("d", "a-1"), started("e", null), ended("b"), ended("c"));
  keepJoin(one, call("a"), "a-1", at(1));
  const { agents } = await agentsHeldBy(OWN_ID, await storeOf(one));
  const meant = (given: string, among = agents): string | undefined => agentNamed(given, among)?.agentCall;
  expect(callsOf(agents)).toEqual(["a", "b", "c", "d", "e"].map(call));
  expect(["a-1", "digger", "toolu_e"].map((given) => meant(given))).toEqual([call("a"), call("a"), call("e")]);
  expect(meant("digger", agents.slice(1))).toBe(call("c"));
  expect([agentNamed("nobody", agents), agentNamed("digger", [])]).toEqual([null, null]);
});

test("a session holds those it started and took over, and a run has those started for it, each once, whichever session holds it", async () => {
  const one = world();
  keep(one, SESSION, started("a", "digger"), started("b", "filler"), started("c", "stranger", "refunds"), started("d", "helper", null));
  keep(one, OTHER, started("e", "mender"), started("f", "mason"), { kind: "agent-adopted", agentCall: call("b"), from: OWN_ID, reason: null });
  keep(one, SESSION, { kind: "agent-adopted", agentCall: call("e"), from: OTHER_ID, reason: null });
  const store = await storeOf(one);
  expect(callsOf((await agentsHeldBy(OWN_ID, store)).agents)).toEqual(["a", "c", "d", "e"].map(call));
  expect(callsOf((await agentsHeldBy(OTHER_ID, store)).agents)).toEqual(["f", "b"].map(call));
  for (const asking of [OWN_ID, OTHER_ID]) {
    const { agents, notRead } = await agentsOfRun(RUN, asking, store);
    expect([callsOf(agents).toSorted(), notRead.size]).toEqual([["a", "b", "e", "f"].map(call), 0]);
  }
});

test("another session's damaged record is named and what it holds is given, and the record of the session that asks must be whole", async () => {
  const one = world();
  keep(one, SESSION, started("a", "digger"));
  keep(one, DAMAGED, started("b", "filler"));
  keepLines(one, ["{}"], DAMAGED);
  const store = await storeOf(one);
  const { agents, notRead } = await agentsOfRun(RUN, OWN_ID, store);
  expect([callsOf(agents), [...notRead]]).toEqual([["a", "b"].map(call), [idOf("session", DAMAGED)]]);
  expect([...(await agentsHeldBy(OWN_ID, store)).notRead]).toEqual([idOf("session", DAMAGED)]);
  expect((await allSessions(OWN_ID, store)).others.map(({ session }) => session)).toEqual([idOf("session", DAMAGED)]);
  await expect(allSessions(idOf("session", DAMAGED), store)).rejects.toThrow();
  expect<unknown>([notReadTold(notRead), notReadTold(new Set())]).toEqual([[{ message: "agents-not-read", facts: { sessions: [DAMAGED] } }], []]);
  // What a session holds of an agent it took from the damaged one is as little known.
  keep(one, OTHER, { kind: "agent-adopted", agentCall: call("b"), from: idOf("session", DAMAGED), reason: null });
  expect([...(await allSessions(OWN_ID, store)).notRead].toSorted()).toEqual([OTHER_ID, idOf("session", DAMAGED)]);
});
