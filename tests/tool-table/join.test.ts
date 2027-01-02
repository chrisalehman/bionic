// An agent and the entry made before its start: who is joined to which, what becomes of an agent whose join was lost, and what becomes of
// the slot that was kept for it, and which slot a message to an agent takes. Each start goes through the plugin as it ships and the stub, whose events are the only ones there are.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawn } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { createInterface } from "node:readline";
import { type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import { RESERVATION_SECONDS } from "../../payload/ts/domain/admission/slot-rules.ts";
import { slotsOf } from "../../payload/ts/domain/admission/slots.ts";
import { statusReport } from "../../payload/ts/domain/report/status.ts";
import type { StatusReport } from "../../payload/ts/domain/report/types.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { settledEntries } from "../../payload/ts/operations/admission.ts";
import { runUnderWay } from "../../payload/ts/operations/run-read.ts";
import { runOf } from "../../payload/ts/operations/runs.ts";
import { sessionOf } from "../../payload/ts/operations/sessions.ts";
import { planUnderWay } from "../../payload/ts/operations/step-facts.ts";
import { TOOL_NAMES } from "../../payload/ts/tool-calls/table.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World } from "../start/planted.ts";
import type { ClaudeCode, Heard } from "../stub/claude-code.ts";
import { admissionAt, admissionOf, keepInAdmission, lineIn, quiet } from "../support/admission-record.ts";
import { open, worldOf } from "../support/guarded-command.ts";
import { keepLines, lineOf, SESSION } from "../support/recorded-session.ts";
import { planAt, RUN } from "../support/run-on-disk.ts";
import { before, plainCall, turnedAway } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";
import { toolsThat } from "./offered.ts";

const LIMIT = 60_000;
const WRITER = "bionic:implementor";
const BRIEF = ["Expected duration: 30 min", "Expected artifact: .bionic/docs/record/a.md", "Files: a.ts"].join("\n");

/** An approved run with two worktrees, on a machine that has room. */
function atWork(): World {
  const one = worldOf({ worktrees: { w1: { agent: "digger", task: "T1" }, w2: { agent: "walker", task: "T2" } } });
  quiet(one);
  return one;
}
const start = (name: string, role = WRITER) => ({ description: "dig", prompt: BRIEF, subagent_type: role, name, run_in_background: true });
/** An agent that is at work until the test ends. */
const working = () => new Promise<string | null>(() => {});

// ---- what the record says

async function reportOf(one: World): Promise<Pick<StatusReport, "agents" | "unjoined">> {
  const store = await storeOf(one);
  const [run, session] = [await runOf(idOf("run", RUN), store), await sessionOf(idOf("session", SESSION), store)];
  if (run === null) throw new Error("no run");
  const { plan } = await planUnderWay(await runUnderWay(run, session.session, store));
  return statusReport({ run, entries: [], plan, conditions: [], next: [], sessions: [session], criteria: new Map(), causes: [], fullTestRuns: [], fullTestRunDue: { due: false, why: "never" }, now: now() });
}
/** Who is at work, each by its name and its id, and who is joined to no entry, by how it is stopped and the name its start gave. */
async function listed(one: World): Promise<readonly (readonly string[])[]> {
  const { agents, unjoined } = await reportOf(one);
  return [...agents.map(({ name, joined }) => [String(name), String(joined.agent)]), ...unjoined.map((who) => [who.stop, String(who.stop === "listed" ? who.entry.name : who.agent)])];
}
const now = (later = 0): Timestamp => valueOf(timestampAt(Date.now() / 1000 + later));
/** The calls whose slots stand so many seconds from now, each with the agent that holds it. */
async function slotsIn(one: World, later = 0): Promise<readonly (readonly [string, string | null])[]> {
  return slotsOf(await settledEntries(now(later), await storeOf(one))).map((slot) => [String(slot.request.work.call), slot.is === "held" && slot.joined !== null ? String(slot.joined.agent) : null]);
}

// ---- an agent whose join was lost

const LOST = "a0000000000000001";
/** The start of an agent is admitted, the agent starts, and the event after the call never comes. */
async function lost(claude: ClaudeCode, role: string): Promise<void> {
  const { decision, reasons } = await claude.happened("PreToolUse", "Agent", { tool_use_id: "toolu_lost", tool_input: start("digger", role) });
  expect([decision, reasons]).toEqual(["none", []]);
  await claude.happened("SubagentStart", role, { agent_id: LOST });
}
const writes = (claude: ClaudeCode, role: string, path: string): Promise<Heard> =>
  claude.happened("PreToolUse", "Write", { tool_use_id: "toolu_write", tool_input: { file_path: path, content: "one\n" }, agent_id: LOST, agent_type: role });

describe("JOIN", () => {
  test("an agent whose join was lost is turned away from every tool that is not for anyone, and is served one that is", async () => {
    const one = atWork();
    await using claude = open(one);
    await lost(claude, WRITER);
    const agent = { agent_id: LOST, agent_type: WRITER };
    const needs = toolsThat(({ mayCall }) => mayCall === "orchestrator" || mayCall === "orchestrator-or-own-agent" || mayCall === "main-thread");
    for (const name of TOOL_NAMES) {
      const { heard } = await before(claude, name, plainCall(name), agent);
      expect([name, heard.reasons]).toEqual([name, needs.includes(name) ? [turnedAway(name, "agent-not-recorded")] : []]);
    }
    const version = await before(claude, "setup_version", {}, agent);
    expect((await claude.send("setup_version", {}, version.id)).failed).toBe(false);
  }, LIMIT);

  test("it writes in no worktree and commits nothing, by the sentence that its start is not recorded", async () => {
    const one = atWork();
    await using claude = open(one);
    await lost(claude, WRITER);
    for (const worktree of ["w1", "w2"]) {
      expect((await writes(claude, WRITER, join(one.project, ".worktrees", worktree, "a.ts"))).reasons).toEqual([wordingOfRule({ rule: "no-write-without-recorded-start", facts: { agent: LOST } })]);
    }
    const commit = await claude.happened("PreToolUse", "Bash", { tool_use_id: "toolu_commit", tool_input: { command: "git commit -m x" }, agent_id: LOST, agent_type: WRITER });
    expect(commit.reasons).toEqual([wordingOfRule({ rule: "no-command-without-recorded-start", facts: { agent: LOST } })]);
  }, LIMIT);

  test("one of a role that only reads is refused a file write by its role, which needs no entry", async () => {
    const one = atWork();
    await using claude = open(one);
    await lost(claude, "bionic:researcher");
    for (const path of ["a.ts", ".worktrees/w1/a.ts"]) {
      expect((await writes(claude, "bionic:researcher", join(one.project, path))).reasons).toEqual([wordingOfRule({ rule: "no-write-by-read-only-agent", facts: { role: "bionic:researcher" } })]);
    }
  }, LIMIT);

  test("one of no role of bionic's writes a file of the project, and is kept from a protected place as any agent is", async () => {
    const one = atWork();
    await using claude = open(one);
    await lost(claude, "general-purpose");
    expect((await writes(claude, "general-purpose", join(one.project, "notes.md"))).decision).toBe("none");
    const path = join(one.git, "bionic-3/record.jsonl");
    const kept = await writes(claude, "general-purpose", path);
    expect([kept.decision, kept.reasons.length]).toEqual(["refused", 1]);
    const { id } = await claude.startAgent(start("helper", "general-purpose"), working);
    const joined = await claude.happened("PreToolUse", "Write", { tool_use_id: "toolu_other", tool_input: { file_path: path, content: "one\n" }, agent_id: id, agent_type: "general-purpose" });
    expect(joined.reasons).toEqual(kept.reasons);
  }, LIMIT);

  test("it is listed by the status report as an agent with no joined entry, beside one that is joined", async () => {
    const one = atWork();
    await using claude = open(one);
    await lost(claude, WRITER);
    const { id } = await claude.startAgent(start("walker"), working);
    expect(await listed(one)).toEqual([["walker", String(id)], ["listed", "digger"]]);
  }, LIMIT);

  test("its reservation lapses, and it holds no slot then, where one that was joined holds its own on", async () => {
    const one = atWork();
    await using claude = open(one);
    await lost(claude, WRITER);
    const { id, call } = await claude.startAgent(start("walker"), working);
    expect(await slotsIn(one)).toEqual([["toolu_lost", null], [call.id, id]]);
    expect(await slotsIn(one, RESERVATION_SECONDS + 1)).toEqual([[call.id, id]]);
  }, LIMIT);

  // ---- who is joined to which

  test("two agents started together in the background are each joined to their own call's entry, and each holds its own slot", async () => {
    const one = atWork();
    await using claude = open(one);
    const [digger, walker] = await Promise.all([claude.startAgent(start("digger"), working), claude.startAgent(start("walker"), working)]);
    expect([digger.call.ran, walker.call.ran]).toEqual([true, true]);
    expect([...await listed(one)].toSorted()).toEqual([["digger", String(digger.id)], ["walker", String(walker.id)]]);
    const slots = new Map(await slotsIn(one));
    expect([slots.size, slots.get(digger.call.id), slots.get(walker.call.id)]).toEqual([2, digger.id, walker.id]);
  }, LIMIT);

  test("a role of bionic's is not started where its caller would wait for it, and leaves no entry open", async () => {
    const one = atWork();
    await using claude = open(one);
    const { call, id } = await claude.startAgent({ ...start("digger"), run_in_background: false }, () => Promise.resolve("done"));
    expect([id, call.before.reasons]).toEqual([null, [wordingOfRule({ rule: "no-foreground-start-of-role-agent", facts: { type: WRITER } })]]);
    expect(await listed(one)).toEqual([]);
  }, LIMIT);

  // ---- the slot

  for (const [what, begun] of [
    ["Claude Code then refuses", async (claude: ClaudeCode) => (await claude.startAgent(start("digger"), working, { needsPermission: true, answers: "person-no" })).call],
    ["then fails", (claude: ClaudeCode) => claude.call("Agent", start("digger"), { runs: () => ({ ends: "failed", error: "no agent could be started", interrupted: false }) })],
  ] as const) test(`a start that was admitted and that ${what} holds no slot once its reservation's life is over`, async () => {
    const one = atWork();
    await using claude = open(one);
    const call = await begun(claude);
    expect([call.before.reasons, call.result.failed]).toEqual([[], true]);
    expect(await slotsIn(one)).toEqual([[call.id, null]]);
    expect(await slotsIn(one, RESERVATION_SECONDS + 1)).toEqual([]);
  }, LIMIT);

  test("admission control's record holds the join, and from it on the reservation is the agent's slot", async () => {
    const one = atWork();
    await using claude = open(one);
    const { id, call } = await claude.startAgent(start("digger"), working);
    expect(admissionOf(one).entries.map(({ kind }) => kind)).toEqual(["slot-requested", "reservation-joined"]);
    expect(admissionOf(one).entries[1]).toEqual({ kind: "reservation-joined", request: idOf("slot-request", call.id), agent: idOf("agent", id ?? "") });
    expect(await slotsIn(one, 3600)).toEqual([[call.id, id]]);
  }, LIMIT);

  test("the slot of a joined agent is free once the process that hosts it is dead", async () => {
    const one = atWork();
    const host = spawn(process.execPath, ["--no-env-file", "--config=/dev/null", join(import.meta.dir, "../support/session-process.ts"), JSON.stringify({ ...one, session: SESSION, prompt: BRIEF, name: "digger", role: WRITER })], { stdio: ["pipe", "pipe", "inherit"] });
    const over = new Promise((end) => host.on("close", end));
    try {
      const agent = await new Promise<string>((said) => createInterface({ input: host.stdout }).once("line", said));
      expect((await slotsIn(one, 3600)).map(([, holder]) => holder)).toEqual([agent]);
      expect(readFileSync(admissionAt(one), "utf8")).toContain(`"pid":${host.pid}`);
    } finally {
      host.stdin.end("end\n");
      await over;
    }
    expect(await slotsIn(one)).toEqual([]);
    // Whoever asks next writes that down.
    await using claude = open(one);
    const { call, id } = await claude.startAgent(start("walker"), working);
    expect(admissionOf(one).entries.map(({ kind }) => kind)).toEqual(["slot-requested", "reservation-joined", "holder-dead", "slot-requested", "reservation-joined"]);
    expect(await slotsIn(one)).toEqual([[call.id, id]]);
  }, LIMIT);
});

// ---- a message to an agent

describe("MESSAGE", () => {
  /** The start of an agent whose reservation lapsed before it joined, as the next request notes it. It is joined to its entry and holds no slot. */
  async function joinedLate(claude: ClaudeCode, one: World, name: string): Promise<string> {
    const { id, call } = await claude.startAgent(start(name), () => {
      const [own = ""] = admissionOf(one).standing.slice(-1);
      keepInAdmission(one, [lineIn(now(), { kind: "reservation-lapsed", request: idOf("slot-request", own) })]);
      return working();
    });
    if (id === null) throw new Error(call.before.reasons.join());
    expect(admissionOf(one).standing).not.toContain(call.id);
    return id;
  }
  const sent = (claude: ClaudeCode, to: string, call: string): Promise<Heard> => claude.happened("PreToolUse", "SendMessage", { tool_use_id: call, tool_input: { to, message: "Dig on." } });
  const passed = ({ decision, reasons }: Heard): void => { expect([decision, reasons]).toEqual(["none", []]); };
  /** The agent of each slot that a message took, by the call of the message. Those that were given back are none. */
  function takenIn(one: World): readonly (readonly [string, string])[] {
    const { entries, standing } = admissionOf(one);
    return entries.flatMap((entry) => (entry.kind === "slot-requested" && entry.work.kind === "agent-message" && standing.includes(entry.request) ? [[String(entry.work.call), String(entry.work.agent)] as const] : []));
  }

  for (const by of ["its id", "the name its start gave"] as const) test(`one to an agent that holds no slot, by ${by}, takes one under the agent's id at once`, async () => {
    const one = atWork();
    await using claude = open(one);
    const id = await joinedLate(claude, one, "digger");
    expect(takenIn(one)).toEqual([]);
    passed(await sent(claude, by === "its id" ? id : "digger", "toolu_m1"));
    expect(takenIn(one)).toEqual([["toolu_m1", id]]);
    // Now it holds one, so the next message takes none.
    passed(await sent(claude, "digger", "toolu_m2"));
    expect(takenIn(one)).toEqual([["toolu_m1", id]]);
  }, LIMIT);
  test("one to an agent whose start's slot it still holds takes nothing", async () => {
    const one = atWork();
    await using claude = open(one);
    const { id, call } = await claude.startAgent(start("digger"), working);
    const before = admissionOf(one);
    for (const [at, to] of [String(id), "digger"].entries()) passed(await sent(claude, to, `toolu_m${at}`));
    // Not even a request that is given back at once.
    expect([admissionOf(one), before.standing]).toEqual([before, [call.id]]);
  }, LIMIT);
  test("where the machine has no room one is refused with the sentence a start gets, and the agent holds nothing after", async () => {
    const one = atWork();
    await using claude = open(one);
    await joinedLate(claude, one, "digger");
    const walker = await claude.startAgent(start("walker"), working);
    quiet(one, { kind: "agent-measured", agent: idOf("agent", "a0"), plan: planAt(one), cores: 500, seconds: 60 });
    const [refused, alike] = [await sent(claude, "digger", "toolu_m1"), await claude.happened("PreToolUse", "Agent", { tool_use_id: "toolu_s1", tool_input: start("third") })];
    /** Without the figures, which are measured at each call, and without who is at work beside the agent, which is never the agent itself. */
    const sentence = ({ decision, reasons }: Heard): readonly unknown[] => [decision, reasons.map((reason) => reason.replace(/\d+(\.\d+)?/g, "N").replace(/At work: [^.]*\./, "At work."))];
    expect(refused.reasons.join()).toContain("no room for one more: it needs 500 cores");
    expect(sentence(refused)).toEqual(sentence(alike));
    expect([takenIn(one), admissionOf(one).standing]).toEqual([[], [walker.call.id]]);
  }, LIMIT);
  test("by a name two joined agents have had it reaches the one that joined last", async () => {
    const one = atWork();
    await using claude = open(one);
    const first = await joinedLate(claude, one, "digger");
    // A name is free once the entry that had it is closed.
    const [entry] = (await sessionOf(idOf("session", SESSION), await storeOf(one))).agents.entries.values();
    if (entry === undefined) throw new Error("the first agent has no entry");
    keepLines(one, [lineOf(now(), { kind: "agent-entry-closed", agentCall: entry.agentCall, how: "ended" })]);
    const last = await joinedLate(claude, one, "digger");
    passed(await sent(claude, "digger", "toolu_m1"));
    expect([takenIn(one), first === last]).toEqual([[["toolu_m1", last]], false]);
  }, LIMIT);
  test("one to a name or an id of no joined agent takes nothing and is not refused", async () => {
    const one = atWork();
    await using claude = open(one);
    await lost(claude, WRITER);
    for (const [at, to] of ["digger", LOST, "nobody", "a0000000000000009"].entries()) passed(await sent(claude, to, `toolu_m${at}`));
    expect([takenIn(one), admissionOf(one).standing]).toEqual([[], ["toolu_lost"]]);
  }, LIMIT);
});
