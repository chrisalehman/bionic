// Who may call each tool, and for which run a call is. The event before the call decides it from what the records say of the session and
// the agent, and the tool finds it in the file that event leaves. Every tool is called by every kind of caller, in a project with two
// runs open.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { toolCallClaim } from "../../payload/ts/formats/claims/tool-call-claim.ts";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { canDirect } from "../../payload/ts/tool-calls/line.ts";
import { TOOL_NAMES, type ToolName } from "../../payload/ts/tool-calls/table.ts";
import { directedBy, keepRun } from "../support/recorded-run.ts";
import { keepLines, keptAt, lineOf as sessionLine } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { type Agent, ALONE, before, FORGED, inSession, keepAgent, left, OF_PAYMENTS, OF_REFUNDS, PAYMENTS, plainCall, REFUNDS, ROLES, turnedAway, twoRuns } from "../support/two-runs.ts";
import { lineOf, toolsThat } from "./offered.ts";

const { where, agents, ofRefunds } = twoRuns();
const [BUILDER = FORGED] = agents;
const HELPER = keepAgent(where, OF_PAYMENTS, { name: "helper", type: "general-purpose", run: PAYMENTS, task: null });
const taken = (id: string): boolean => existsSync(keptAt(where, toolCallClaim.place, { "tool-call": id }));

/** The tools each caller is turned away from, by who may call them. The own agent is asked about another's entry and task. */
const AGENTS_NOT = toolsThat(({ mayCall }) => mayCall === "orchestrator" || mayCall === "orchestrator-or-own-agent" || mayCall === "main-thread");
const SESSIONS_NOT = toolsThat(({ mayCall }) => mayCall !== "anyone" && mayCall !== "main-thread");
/** The eleven that 2.16.0 let any agent call. */
const ELEVEN: readonly ToolName[] = ["run_bind", "run_resume", "run_close-out", "task_start", "worktree_create", "worktree_assign", "worktree_remove", "agent_close", "agent_request-stop", "agent_confirm-stopped", "agent_stop-unlisted"];

const CALLERS: readonly (readonly [string, string, Agent | null, readonly ToolName[], Parameters<typeof turnedAway>[1], string | null])[] = [
  ["the orchestrator of a run", OF_PAYMENTS, null, [], "agent", PAYMENTS],
  ["the orchestrator of the other run", OF_REFUNDS, null, [], "agent", REFUNDS],
  ["the main thread of another session", ALONE, null, SESSIONS_NOT, "another-session", null],
  ...agents.map((agent, i) => [`an agent of the role ${ROLES[i]}`, OF_PAYMENTS, agent, AGENTS_NOT, "agent", PAYMENTS] as const),
  ["an agent of no role of bionic's", OF_PAYMENTS, HELPER, AGENTS_NOT, "agent", PAYMENTS],
  ["an agent of the other run", OF_REFUNDS, ofRefunds, AGENTS_NOT, "agent", REFUNDS],
  ["an agent with a forged id", OF_PAYMENTS, FORGED, AGENTS_NOT, "agent-not-recorded", PAYMENTS],
  ["an agent with a forged id, in a session that directs no run", ALONE, FORGED, AGENTS_NOT, "agent-not-recorded", null],
];

describe("CALLER", () => {
  test("the eleven tools that are no longer an agent's are the orchestrator's, but for the two that begin a run or take one up", () => {
    expect(ELEVEN.map((name) => lineOf(name).mayCall)).toEqual(["main-thread", "main-thread", ...Array.from({ length: 9 }, () => "orchestrator" as const)]);
    expect(ELEVEN.filter((name) => !AGENTS_NOT.includes(name))).toEqual([]);
    for (const name of ELEVEN.slice(2)) expect(turnedAway(name, "agent")).toContain("only the orchestrator of the run may call it, and this call is an agent's");
    expect([AGENTS_NOT.length, SESSIONS_NOT.length]).toEqual([55 + 2 + 2, 55 + 2 + 4]);
  });

  for (const [who, session, agent, not, by, run] of CALLERS) {
    test(`${who} calls each tool: it is let through or turned away by the tool's line, and its call is placed in ${run ?? "no run"}`, async () => {
      await using claude = inSession(where, session);
      for (const name of TOOL_NAMES) {
        const { id, heard } = await before(claude, name, plainCall(name), agent);
        const isTurnedAway = not.includes(name);
        const file = left(where, id);
        const rules = file?.answer.is === "refusal" ? file.answer.rules : [];
        // A tool that directs may say for itself that it would do nothing, and then its call is refused for that and not for who makes it.
        const byTheLine = rules.filter((rule) => rule === "tool-is-for-its-caller");
        expect([name, heard.decision === "refused", byTheLine]).toEqual([name, rules.length > 0, isTurnedAway ? ["tool-is-for-its-caller"] : []]);
        if (isTurnedAway) expect([name, heard.reasons]).toEqual([name, [turnedAway(name, by)]]);
        if (rules.length > byTheLine.length) expect([name, canDirect(lineOf(name))]).toEqual([name, true]);
        expect<unknown>([name, file?.session, file?.agent, file?.tool]).toEqual([name, session, agent === null ? null : { id: agent.agent_id, type: agent.agent_type }, name]);
        // A tool that only reads is about the project's one open run where the caller has none, and here two are open.
        expect<unknown>([name, file?.run ?? null]).toEqual([name, run]);
      }
    }, 60_000);
  }

  test("an agent may call the two tools that are about it alone for its own entry and task, and not for another's", async () => {
    await using claude = inSession(where, OF_PAYMENTS);
    const files = (agent: string) => ({ ...plainCall("agent_add-files"), agent });
    const part = (task: string) => ({ ...plainCall("release_write-part"), task });
    const answers: unknown[] = [];
    for (const [tool, given] of [["agent_add-files", files("implementor")], ["agent_add-files", files("mender")], ["release_write-part", part("T1")], ["release_write-part", part("T2")]] as const) {
      answers.push((await before(claude, tool, given, BUILDER)).heard.reasons);
    }
    expect(answers).toEqual([[], [turnedAway("agent_add-files", "agent")], [], [turnedAway("release_write-part", "agent")]]);
    // The same words from the other run's agent are about what is its own there.
    await using other = inSession(where, OF_REFUNDS);
    expect((await before(other, "agent_add-files", files("mender"), ofRefunds)).heard.decision).toBe("none");
    expect((await before(other, "agent_add-files", files("implementor"), ofRefunds)).heard.reasons).toEqual([turnedAway("agent_add-files", "agent")]);
  });

  test("an agent's call is its entry's, whatever its session directs since", async () => {
    const own = twoRuns();
    const lent = keepAgent(own.where, OF_PAYMENTS, { name: "lent", type: "bionic:researcher", run: REFUNDS, task: null });
    const free = keepAgent(own.where, OF_PAYMENTS, { name: "free", type: "bionic:researcher", run: null, task: null });
    await using claude = inSession(own.where, OF_PAYMENTS);
    const runs: unknown[] = [];
    for (const agent of [lent, free, FORGED]) runs.push(left(own.where, (await before(claude, "task_brief", plainCall("task_brief"), agent)).id)?.run);
    expect(runs).toEqual([REFUNDS, null, PAYMENTS]);
  });

  test("a tool that only reads is about the run it is given, and one that is none of the project's is refused", async () => {
    await using claude = inSession(where, OF_PAYMENTS);
    expect(left(where, (await before(claude, "run_show", { run: REFUNDS })).id)?.run ?? null).toBe<unknown>(REFUNDS);
    for (const named of ["no-such-run", "../payments", "two words"]) {
      const { id, heard } = await before(claude, "run_show", { run: named });
      expect([named, heard.reasons]).toEqual([named, [wordingOfRule({ rule: "named-run-is-of-the-project", facts: { named, open: [PAYMENTS, REFUNDS] } })]]);
      expect(left(where, id)).toMatchObject({ run: PAYMENTS, answer: { is: "refusal", rules: ["named-run-is-of-the-project"] } });
    }
    // A tool that writes takes no run, so what is given as one is for the tool to refuse.
    expect((await before(claude, "task_start", { task: "T1", run: "no-such-run" })).heard.decision).toBe("none");
  });

  test("where the caller has no run a reading is about the one that is open, and of several about none", async () => {
    await using two = inSession(where, ALONE);
    expect(left(where, (await before(two, "run_show", {})).id)?.run).toBeNull();
    const single = twoRuns();
    keepRun(single.where, REFUNDS, { at: at(0), session: OF_REFUNDS, entries: [directedBy(OF_REFUNDS), { kind: "run-closed", how: "finished", reason: null }] });
    await using one = inSession(single.where, ALONE);
    expect(left(single.where, (await before(one, "run_show", {})).id)?.run ?? null).toBe<unknown>(PAYMENTS);
    // What writes is never taken to that run.
    expect(left(single.where, (await before(one, "session_cleanup", {})).id)?.run).toBeNull();
  });

  test("once an agent's start was reported without its id, no tool that is the orchestrator's alone is let through to a call that names no agent", async () => {
    const own = twoRuns();
    keepLines(own.where, [sessionLine(at(3), { kind: "agent-started-without-id" })]);
    await using claude = inSession(own.where, OF_PAYMENTS);
    const refused = wordingOfRule({ rule: "no-tool-with-agents-not-told-apart", facts: { since: at(3) } });
    for (const name of ["task_start", "run_bind", "agent_add-files"] as const) expect([name, (await before(claude, name, plainCall(name))).heard.reasons]).toEqual([name, [refused]]);
    for (const name of ["setup_doctor", "session_cleanup", "task_brief"] as const) expect([name, (await before(claude, name, plainCall(name))).heard.decision]).toEqual([name, "none"]);
    expect((await before(claude, "agent_add-files", { ...plainCall("agent_add-files"), agent: "implementor" }, own.agents[0])).heard.decision).toBe("none");
  });

  test("where a session's record is damaged nobody is taken for its orchestrator, and what is for anyone is served", async () => {
    const own = twoRuns();
    appendFileSync(keptAt(own.where, sessionRecord.place, { session: OF_PAYMENTS }), "\n{}\n");
    await using claude = inSession(own.where, OF_PAYMENTS);
    for (const agent of [null, BUILDER]) {
      const { id, heard } = await before(claude, "task_start", plainCall("task_start"), agent);
      expect(heard.reasons).toEqual([turnedAway("task_start", "not-known")]);
      expect(heard.context).toHaveLength(1);
      expect(heard.context[0]).toContain(`sessions/${OF_PAYMENTS}/record.jsonl is damaged at line `);
      expect(left(own.where, id)).toMatchObject({ run: null, answer: { is: "refusal", rules: ["tool-is-for-its-caller"] } });
    }
    const { id, heard } = await before(claude, "setup_doctor", {});
    expect([heard.decision, heard.context, left(own.where, id)?.answer.is]).toEqual(["none", [], "no-objection"]);
  });

  test("where a run cannot be read, whoever is turned away for directing none is told of it, and the other run goes on", async () => {
    const own = twoRuns();
    writeFileSync(keptAt(own.where, runRecord.place, { run: PAYMENTS }), "{}\n");
    await using claude = inSession(own.where, OF_PAYMENTS);
    const { heard } = await before(claude, "task_start", plainCall("task_start"));
    expect(heard.reasons).toEqual([turnedAway("task_start", "another-session")]);
    expect(heard.context).toEqual([wordingOfMessage({ message: "runs-not-read", facts: { runs: [`runs/${PAYMENTS}/record.jsonl is damaged at line 1`] } })]);
    await using other = inSession(own.where, OF_REFUNDS);
    expect((await before(other, "task_start", plainCall("task_start"))).heard).toMatchObject({ decision: "none", context: [] });
    // Given by its name it is one of the project's all the same, and the tool says what is wrong with it.
    expect((await before(other, "run_show", { run: PAYMENTS })).heard.decision).toBe("none");
  });

  test("where it cannot be listed which runs there are, a run that is named goes on to its tool, which says what is wrong", async () => {
    const own = twoRuns();
    const runs = dirname(dirname(keptAt(own.where, runRecord.place, { run: PAYMENTS })));
    chmodSync(runs, 0);
    try {
      await using claude = inSession(own.where, OF_PAYMENTS);
      const { id, heard } = await before(claude, "run_show", { run: PAYMENTS });
      expect<unknown>([heard.decision, left(own.where, id)?.run]).toEqual(["none", PAYMENTS]);
      expect((await before(claude, "run_show", { run: "two words" })).heard.decision).toBe("refused");
    } finally {
      chmodSync(runs, 0o700);
    }
  });

  test("a name the table does not show is refused at the event, and leaves no file", async () => {
    await using claude = inSession(where, OF_PAYMENTS);
    for (const name of ["no_such-tool", "toString"]) {
      const { id, heard } = await before(claude, name, {});
      expect([name, heard.decision, heard.reasons[0]?.includes("bionicTool"), left(where, id)]).toEqual([name, "refused", true, null]);
    }
  });

  test("no tool runs on a file the event did not write for it, or that holds its refusal, and the file is not taken up", async () => {
    await using claude = inSession(where, OF_PAYMENTS);
    const why = (tool: string, because: "not-told-of" | "of-another-tool" | "refused-before") => ({ text: wordingOfRule({ rule: "no-tool-without-caller", facts: { tool, because, fault: "" } }), failed: true });
    const refused = await before(claude, "task_start", plainCall("task_start"), BUILDER);
    const other = await before(claude, "setup_version", {});
    for (const name of TOOL_NAMES) {
      expect([name, await claude.send(name, plainCall(name), `toolu_nobody_${name}`)]).toEqual([name, why(name, "not-told-of")]);
      if (name !== "setup_version") expect([name, await claude.send(name, plainCall(name), other.id)]).toEqual([name, why(name, "of-another-tool")]);
    }
    expect(await claude.send("task_start", plainCall("task_start"), refused.id)).toEqual(why("task_start", "refused-before"));
    expect([taken(refused.id), taken(other.id)]).toEqual([false, false]);
    // The file it was written for is taken up by the one tool.
    expect((await claude.send("setup_version", {}, other.id)).failed).toBe(false);
    expect(taken(other.id)).toBe(true);
    expect((await claude.call(`${OWN_TOOL}task_start`, plainCall("task_start"))).result.text).toBe(wordingOfRule({ rule: "named-task-is-of-the-plan", facts: { task: "T7", tasks: [] } }));
  }, 60_000);
});
