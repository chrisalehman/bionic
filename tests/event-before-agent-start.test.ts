// The guardrail on an agent's start from end to end: each of its rules on a start it refuses and on one it lets go on, in which order
// several are told, what it asks of the machine, what it records of the start, and what becomes of many starts at one moment. Each case is
// put to the plugin as it ships, through the stub.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, readFileSync, statSync, unlinkSync } from "node:fs";
import { cpus } from "node:os";
import { dirname, join } from "node:path";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import { timestampAt } from "../payload/ts/core/time.ts";
import type { AddedContext, FactsByRule, Refusal } from "../payload/ts/domain/declared.ts";
import { renderedDocument } from "../payload/ts/formats/documents/rendered-document.ts";
import { read, write } from "../payload/ts/formats/format.ts";
import { coresInUse } from "../payload/ts/formats/home-store/cores-in-use.ts";
import { machineSettings } from "../payload/ts/formats/home-store/machine-settings.ts";
import { measuredCosts } from "../payload/ts/formats/home-store/measured-costs.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { type WorktreeOwner, worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { idOf } from "./formats/samples.ts";
import type { World } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { admissionAt, admissionOf, keepInAdmission, lineIn } from "./support/admission-record.ts";
import { type Entry, headOf, kept, open, PROMPT, type Setting, worldOf } from "./support/guarded-command.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { committed, keepBrief, keepInRun, planAt, put, RUN } from "./support/run-on-disk.ts";
import { valueOf } from "./support/value-of.ts";

const LIMIT = 60_000;
const now = () => valueOf(timestampAt(Date.now() / 1000));

// ---- a start

const WRITER = "bionic:implementor";
const REUSE = "Reuse: searched 'pond' in src · none fits: there is no pond yet";
const OWES = ["Expected duration: 30 min", "Expected artifact: .bionic/docs/record/T1.md", "Files: a.ts"];
const OF_T1 = [...OWES, "Row: T1", REUSE];

interface Start {
  /** What the brief of the run says that the call names. None where the call says all itself. */
  readonly brief?: readonly string[];
  /** What the call says. The path of the brief, where nothing is said. */
  readonly says?: string;
  readonly type?: string | null;
  /** The agent's name, which is the brief's too. */
  readonly name?: string | null;
  readonly foreground?: true;
  /** In the project's folder. */
  readonly from?: string;
  readonly call?: string;
  /** The type of the agent that makes the call. */
  readonly by?: string;
}
const pathOf = (document: string): string => `.bionic/state/runs/${RUN}/${document}/document.md`;
/** Puts a brief where bionic renders it, with the run's entry of it. */
function render(one: World, document: string, lines: readonly string[]): void {
  keepBrief(one, document, ...lines);
  keepInRun(one, at(3), [{ kind: "document-rendered", document: idOf("document", document), digest: digestOf(readFileSync(join(one.project, pathOf(document)))) }]);
}
/** What the guardrail says of a start, which nothing then carries out. */
function heardOf(claude: ClaudeCode, one: World, start: Start = {}): Promise<Heard> {
  const { says, type = WRITER, name = "digger-T1", foreground, from = "", call = "toolu_1", by } = start;
  return claude.happened("PreToolUse", "Agent", {
    cwd: join(one.project, from), tool_use_id: call,
    tool_input: {
      description: "dig", prompt: says ?? `brief: ${pathOf(name ?? "digger-T1")}`, ...(type === null ? {} : { subagent_type: type }), ...(name === null ? {} : { name }), run_in_background: foreground === undefined,
    },
    ...(by === undefined ? {} : { agent_id: "a1", agent_type: by }),
  });
}
/** A machine with nearly nothing in use, whose agents each take this many cores. They take next to nothing where nothing is said, so that what this one is busy with changes no case. */
function idle(one: World, each = 0.01): void {
  const home = dirname(admissionAt(one));
  put(join(home, "cores-in-use.json"), write(coresInUse, { at: now(), cores: 0.1, overSeconds: 1 }));
  put(join(dirname(home), "settings.json"), write(machineSettings, { sharePercent: 100, coresKeptBack: 0, notifications: null }));
  put(join(home, "costs.jsonl"), `\n${write(measuredCosts, { at: at(0), entry: { kind: "agent-measured", agent: idOf("agent", "a0"), plan: planAt(one), cores: each, seconds: 60 } })}`);
}
function ready({ start = {}, ...setting }: Setting & { readonly start?: Start }): World {
  const one = worldOf(setting);
  idle(one);
  if (setting.noRun !== true && start.says === undefined) render(one, start.name ?? "digger-T1", start.brief ?? OF_T1);
  return one;
}

// ---- each rule

type Said<Spoken extends { readonly rule: string }> = { readonly [Name in Spoken["rule"] & keyof FactsByRule]: readonly [Name, FactsByRule[Name]] }[Spoken["rule"] & keyof FactsByRule];
interface Case extends Setting, Pick<Start, "brief"> {
  readonly start?: Start;
  /** All of them, in the order they are told. */
  readonly refused?: readonly Said<Refusal>[];
  readonly told?: readonly Said<AddedContext>[];
}
const task = (id: string) => idOf("task", id);
const agent = (name: string, more: Partial<Extract<SessionEntry["entry"], { readonly kind: "agent-started" }>> = {}): SessionEntry["entry"] =>
  ({ kind: "agent-started", agentCall: idOf("tool-call", `call-${name}`), name, role: WRITER, run: idOf("run", RUN), task: null, worktree: null, brief: null, ...more });
const closed = (name: string): SessionEntry["entry"] => ({ kind: "agent-entry-closed", agentCall: idOf("tool-call", `call-${name}`), how: "ended" });
const begun = (id: string, worktree: string | null = null): Entry => ({ kind: "task-started", task: task(id), worktree: worktree === null ? null : idOf("worktree", worktree) });
const row = (id: string, needs = "-", kind = "build"): string => `| ${id} | 4 | ${kind} | Dig ${id} | ${needs} | 30 | - | ${id}.ts | - |`;
const landed = (...files: readonly string[]) => ({ project }: World): void => { for (const file of files) committed(project, { [file]: file }); };
const without = (label: string): readonly string[] => OF_T1.filter((line) => !line.startsWith(label));
const LOOKS: Start = { says: [...OWES, "Look at the pond."].join("\n"), type: "Explore", name: "looker" };
const PROTOTYPE = ["Kind: prototype", "Expected duration: 30 min", "Expected artifact: .bionic/docs/record/try.md"];
const tries = (...lines: readonly string[]): Start => ({ says: [...PROTOTYPE, ...lines].join("\n"), name: "trier" });
const OTHER = "0a1b2c3d-1111-4222-8333-444455556666";
/** What another session of the project has in its record. */
const ofAnother = (...entries: readonly SessionEntry["entry"][]) => (one: World): void => keepLines(one, [{ kind: "session-activated", page: "canonical-sdlc" } as const, ...entries].map((entry) => lineOf(at(1), entry, OTHER)), OTHER);

const CASES: Readonly<Record<string, Case>> = {
  "a writing agent with its brief, on an approved plan": {},
  "a session in which bionic is not active": { inactive: true, start: { says: "dig", foreground: true } },

  // the run
  "a plan that cannot be read": { then: (one) => { chmodSync(planAt(one), 0); }, start: LOOKS, refused: [["run-can-be-read", { run: RUN, record: "read", plan: "not-read" }]] },
  "a plan that is gone": { then: (one) => { unlinkSync(planAt(one)); }, start: LOOKS, refused: [["run-can-be-read", { run: RUN, record: "read", plan: "absent" }]] },
  "a halt": { run: [{ kind: "halt-given", words: "wait for rain", direction: PROMPT }], start: LOOKS, refused: [["no-start-under-a-halt", { words: "wait for rain", at: at(1) }]] },
  "a halt that has ended": { run: [{ kind: "halt-given", words: "wait for rain", direction: PROMPT }, { kind: "halt-ended", direction: PROMPT }], start: LOOKS },
  "a writing agent before the plan is approved": { unapproved: true, refused: [["writing-agent-starts-on-an-approved-plan", { agentType: WRITER }]] },
  "an agent of no type before the plan is approved": { unapproved: true, start: { type: null }, refused: [["writing-agent-starts-on-an-approved-plan", { agentType: "" }]] },
  "a read-only agent before the plan is approved": { unapproved: true, start: LOOKS },
  "a prototype before the plan is approved": { unapproved: true, start: tries() },
  "a writing agent of a session that directs no run, beside one that is open": {
    then: (one) => { keepInRun(one, at(3), [{ kind: "orchestrator-named", session: idOf("session", OTHER), direction: PROMPT }]); }, start: { says: OWES.join("\n"), name: "digger" },
    refused: [["call-has-an-open-run", { why: "none", runs: [] }]],
  },
  "a read-only agent of such a session": { then: (one) => { keepInRun(one, at(3), [{ kind: "orchestrator-named", session: idOf("session", OTHER), direction: PROMPT }]); }, start: LOOKS },
  "a writing agent of a session whose run is closed": { run: [{ kind: "run-closed", how: "finished", reason: null }], start: { says: OWES.join("\n"), name: "digger" } },
  "a writing agent in a project without a run": { noRun: true, start: { says: OWES.join("\n"), name: "digger" } },

  // what its task waits for
  "a task that waits for an approval nobody gave": { tasks: [row("T1", "approval:schema")], refused: [["task-has-the-approvals-it-waits-for", { task: "T1", missing: ["schema"], declined: [] }]] },
  "a task that waits for the plan's approval alone": { tasks: [row("T1", "approval:plan")] },

  // who starts it, and where
  "an agent starts one that writes": { start: { by: WRITER }, refused: [["no-writing-agent-started-by-agent", { agent: "a1", type: WRITER, mayStart: ["bionic:researcher", "bionic:test-runner", "bionic:auditor", "bionic:critic", "Explore", "Plan"] }]] },
  "an agent starts one that only reads": { start: { ...LOOKS, by: WRITER } },
  "a start from inside a worktree": { worktrees: { w1: { agent: "digger-T1" } }, start: { from: ".worktrees/w1" }, refused: [["no-agent-started-from-worktree", { worktree: "<project>/.worktrees/w1", checkout: "<project>" }]] },
  "an agent starts one that only reads from inside a worktree": { worktrees: { w1: { agent: "digger-T1" } }, start: { ...LOOKS, by: WRITER, from: ".worktrees/w1" } },
  "a role of bionic's in the foreground": { start: { foreground: true }, refused: [["no-foreground-start-of-role-agent", { type: WRITER }]] },
  "another agent in the foreground": { start: { ...LOOKS, foreground: true } },

  // the places there are
  "a full test run that is due": { head: ["regression: 1"], then: landed("c.ts"), start: LOOKS, refused: [["no-start-while-a-full-test-run-is-due", { run: "full", commit: "<head>", landed: 1 }]] },
  "a task that would land past the next full test run": {
    head: ["regression: 2"], tasks: [row("T1"), row("T2")], run: [begun("T2")], then: landed("c.ts"), refused: [["no-start-past-the-next-full-test-run", { task: "T1", count: 2, landed: 1, open: ["T2"] }]],
  },
  "a read-only agent at that moment": { head: ["regression: 2"], tasks: [row("T1"), row("T2")], run: [begun("T2")], then: landed("c.ts"), start: LOOKS },
  "one more agent that writes than the principal allows": {
    head: ["parallel-budget: source=user writers=1"], tasks: [row("T1"), row("T2")], entries: [agent("digger-T2", { task: task("T2") })], refused: [["no-more-writing-agents-than-allowed", { atMost: 1, by: "principal", atWork: ["digger-T2"] }]],
  },
  "one more than that, where a task was begun and has no agent yet": {
    head: ["parallel-budget: source=user writers=1"], tasks: [row("T1"), row("T2")], run: [begun("T2")], refused: [["no-more-writing-agents-than-allowed", { atMost: 1, by: "principal", atWork: ["T2"] }]],
  },
  "as many as the principal allows, with its own task begun": { head: ["parallel-budget: source=user writers=1"], run: [begun("T1")] },
  "a read-only agent beside as many as are allowed": { head: ["parallel-budget: source=user writers=1"], entries: [agent("digger-T2")], start: LOOKS },

  // its name and its task
  "a name in use": { entries: [agent("digger-T1")], refused: [["no-name-in-use", { name: "digger-T1", state: "starting" }]] },
  "the name of an agent whose entry is closed": { entries: [agent("digger-T1"), closed("digger-T1")] },
  "a task another agent writes on": { entries: [agent("other", { task: task("T1") })], refused: [["one-writing-agent-for-task", { task: "T1", writer: "other", session: SESSION, ofThisSession: true }]] },
  "a task an agent of another session writes on": { then: ofAnother(agent("other", { task: task("T1") })), refused: [["one-writing-agent-for-task", { task: "T1", writer: "other", session: OTHER, ofThisSession: false }]] },
  "a task the plan does not have": { start: { brief: [...OWES, "Row: T9", REUSE], name: "digger" }, refused: [["no-start-for-unknown-task", { task: "T9", tasks: ["T1", "T2"] }]] },
  "a name of another task than the brief's": {
    start: { name: "digger-T2" }, refused: [["no-start-under-name-of-another-task", { name: "digger-T2", task: "T1", ofName: ["T2"] }]],
  },

  // what the brief says
  "an artifact outside the project": { start: { brief: ["Expected duration: 30 min", "Expected artifact: ../T1.md", "Row: T1", REUSE] }, refused: [["no-start-with-artifact-outside", { artifact: "../T1.md", leadsTo: "<top>/T1.md", project: "<project>" }]] },
  "no artifact": { start: { brief: without("Expected artifact") }, refused: [["no-start-without-artifact", { task: "T1" }]] },
  "a reason for no artifact": { start: { brief: [...without("Expected artifact"), "Deliverable-waiver: it reports by message"] } },
  "no duration": { start: { brief: without("Expected duration") }, refused: [["no-start-without-duration", { stated: "" }]] },
  "a duration nobody understands": { start: { brief: [...without("Expected duration"), "Expected duration: a while"] }, refused: [["no-start-without-duration", { stated: "a while" }]] },
  "a list of files that are no paths": { start: { brief: [...without("Files"), "Files: whatever it needs"] }, refused: [["no-start-with-files-not-understood", { notPaths: ["whatever it needs"] }]] },
  "nothing said of what was searched for": { start: { brief: without("Reuse") }, refused: [["no-start-without-search-for-reuse", { task: "T1", stated: "" }]] },
  "the same for a task that builds nothing": { start: { name: "walker-T2", brief: [...OWES, "Row: T2"] } },

  // which brief it is
  "a task without the brief made for it": { start: { says: OF_T1.join("\n") }, refused: [["no-start-without-its-brief", { task: "T1", named: "", why: "names-none" }]] },
  "a brief that bionic did not make": {
    then: (one) => put(join(one.project, "briefs/T1.md"), OF_T1.join("\n")), start: { says: "brief: briefs/T1.md" }, refused: [["no-start-without-its-brief", { task: "T1", named: "briefs/T1.md", why: "not-made-by-bionic" }]],
  },
  "a brief that was changed": { start: { says: `brief: ${pathOf("digger-T1")}` }, then: (one) => { render(one, "digger-T1", ["Row: T1"]); keepBrief(one, "digger-T1", ...OF_T1); }, refused: [["no-start-with-changed-brief", { named: pathOf("digger-T1") }]] },
  "the brief of another": {
    start: { says: `brief: ${pathOf("other-T1")}` }, then: (one) => { render(one, "other-T1", OF_T1); },
    refused: [["no-start-with-brief-of-another", { named: pathOf("other-T1"), madeFor: "other-T1", ofTask: "T1", name: "digger-T1", task: "T1" }]],
  },

  // a prototype
  "a prototype of a task": { start: tries("Row: T1"), refused: [["no-prototype-for-task", { task: "T1" }]] },
  "a prototype in a worktree of its own": { worktrees: { w1: { agent: "trier" } }, start: tries("Throwaway tree: .worktrees/w1", "Files: .worktrees/w1/a.ts, .bionic/docs/record/a.md") },
  "a prototype in the worktree of another": {
    worktrees: { w1: { agent: "other" } }, start: tries("Throwaway tree: .worktrees/w1"), refused: [["no-prototype-without-its-worktree", { given: ".worktrees/w1", name: "trier", madeFor: "other", isWorktree: true }]],
  },
  "a prototype in a folder that is no worktree": { start: tries("Throwaway tree: .worktrees/w1"), refused: [["no-prototype-without-its-worktree", { given: ".worktrees/w1", name: "trier", madeFor: "", isWorktree: false }]] },
  "a prototype that writes where it ships": { start: tries("Files: .gitignore, src/a.ts"), refused: [["no-prototype-write-where-it-ships", { tracked: [".gitignore"], outside: ["src/a.ts"] }]] },

  // of several that speak each is told, in their order
  "a start with much that is wrong": {
    unapproved: true, entries: [agent("digger-T1")], start: { foreground: true, brief: ["Row: T1"] },
    refused: [
      ["writing-agent-starts-on-an-approved-plan", { agentType: WRITER }], ["no-foreground-start-of-role-agent", { type: WRITER }], ["no-name-in-use", { name: "digger-T1", state: "starting" }],
      ["no-start-without-artifact", { task: "T1" }], ["no-start-without-duration", { stated: "" }], ["no-start-without-search-for-reuse", { task: "T1", stated: "" }],
    ],
  },
  "a full test run that is due, where one more is not allowed either": {
    head: ["regression: 1", "parallel-budget: source=user writers=1"], then: landed("c.ts"), entries: [agent("digger-T2")], refused: [["no-start-while-a-full-test-run-is-due", { run: "full", commit: "<head>", landed: 1 }]],
  },

  // what nobody can read of another session
  "another session's record cannot be read": {
    then: (one) => { ofAnother()(one); chmodSync(keptAt(one, sessionRecord.place, { session: OTHER }), 0); }, told: [["agent-list-not-read", { sessions: [OTHER] }]],
  },
};
const inWords = (said: readonly Said<Refusal | AddedContext>[], { project }: World): readonly string[] =>
  said.length === 0 ? [] : [said.map(([rule, facts]) => wordingOfRule({
    rule, facts: JSON.parse(JSON.stringify(facts).replaceAll("<project>", project).replaceAll("<top>", dirname(project)).replaceAll("<head>", headOf(project))) as never,
  })).join("\n\n")];

describe("RULES", () => {
  for (const [what, one] of Object.entries(CASES)) {
    test(what, async () => {
      const there = ready(one);
      const { refused = [], told = [] } = one;
      const before = kept(there, "agent-started").length;
      await using claude = open(there, one);
      const heard = await heardOf(claude, there, one.start);
      expect(heard.reasons).toEqual(inWords(refused, there));
      expect(heard.context).toEqual(inWords(told, there));
      expect([heard.decision, heard.entries]).toEqual([refused.length > 0 ? "refused" : "none", [{ tool: "before-agent-start", came: "answer" }]]);
      // A start that goes on has its entry, and one that is refused leaves none.
      expect(kept(there, "agent-started").length - before).toBe(refused.length > 0 || one.inactive === true ? 0 : 1);
    }, LIMIT);
  }
});

// ---- what is recorded of a start that goes on

const ownersOf = (one: World, worktree: string): readonly WorktreeOwner[] =>
  valueOf(read(worktreeOwner, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, worktreeOwner.place, { worktree }))) })).entries;
const requestsIn = (one: World) => admissionOf(one).entries.flatMap((entry) => (entry.kind === "slot-requested" ? [entry] : []));

describe("THE ENTRY", () => {
  test("it has the name the call gave, the role, the run, the task, its worktree and the brief, under the id of the call", async () => {
    const one = ready({ worktrees: { w1: { agent: "digger-T1", task: "T1" } }, run: [begun("T1", "w1")] });
    await using claude = open(one);
    expect((await heardOf(claude, one)).decision).toBe("none");
    expect(kept(one, "agent-started")).toEqual([{ kind: "agent-started", agentCall: idOf("tool-call", "toolu_1"), name: "digger-T1", role: WRITER, run: idOf("run", RUN), task: task("T1"), worktree: idOf("worktree", "w1"), brief: idOf("document", "digger-T1") }]);
    expect(ownersOf(one, "w1")).toHaveLength(1);
  }, LIMIT);
  test("one that was given no name and is for no run has neither", async () => {
    const start: Start = { says: OWES.join("\n"), name: null, type: null };
    const one = ready({ noRun: true, start });
    await using claude = open(one);
    expect((await heardOf(claude, one, start)).decision).toBe("none");
    expect(kept(one, "agent-started")).toEqual([{ kind: "agent-started", agentCall: idOf("tool-call", "toolu_1"), name: null, role: null, run: null, task: null, worktree: null, brief: null }]);
  }, LIMIT);
  test("a brief written by hand is kept under the call's id with each secret in it covered, and the agent is held to it at the end of its turn", async () => {
    const start: Start = { says: [...OWES, "Clone https://digger:pond-water@code.invalid/a.git"].join("\n"), name: "digger" };
    const one = ready({ start });
    await using claude = open(one);
    expect((await heardOf(claude, one, start)).decision).toBe("none");
    expect(kept(one, "agent-started")).toMatchObject([{ name: "digger", brief: "toolu_1" }]);
    const document = valueOf(read(renderedDocument, { ok: true, value: new Uint8Array(readFileSync(join(one.project, pathOf("toolu_1")))) }));
    const body = document.found ? document.value.body : "";
    expect(body).toContain("Expected artifact: .bionic/docs/record/T1.md\n");
    expect(body).not.toContain("pond-water");

    keepJoin(one, "toolu_1", "a9", now());
    const ends = (): Promise<Heard> => claude.happened("SubagentStop", WRITER, { agent_id: "a9", agent_type: WRITER, stop_hook_active: false, last_assistant_message: "Done." });
    const held = await ends();
    expect(held.decision).toBe("refused");
    expect(held.reasons.join()).toContain(".bionic/docs/record/T1.md");
  }, LIMIT);
  test("the worktree of its task is handed to an agent that is started again under another name", async () => {
    const start: Start = { name: "digger-T1-r2" };
    const one = ready({ worktrees: { w1: { agent: "digger-T1", task: "T1" } }, run: [begun("T1", "w1")], entries: [agent("digger-T1", { task: task("T1") }), closed("digger-T1")], start });
    await using claude = open(one);
    expect((await heardOf(claude, one, start)).decision).toBe("none");
    const [first, last, ...others] = ownersOf(one, "w1");
    expect([first?.agentName, last?.agentName, last?.call, last?.task, last?.path, others.length]).toEqual(["digger-T1", "digger-T1-r2", idOf("tool-call", "toolu_1"), task("T1"), join(one.project, ".worktrees/w1"), 0]);
  }, LIMIT);
  test("one that only reads is handed no worktree", async () => {
    const start: Start = { name: "reader-T1", type: "bionic:critic" };
    const one = ready({ worktrees: { w1: { agent: "digger-T1", task: "T1" } }, run: [begun("T1", "w1")], start });
    await using claude = open(one);
    expect((await heardOf(claude, one, start)).decision).toBe("none");
    expect(ownersOf(one, "w1").map(({ agentName }) => agentName)).toEqual(["digger-T1"]);
  }, LIMIT);
});

// ---- the machine

describe("THE MACHINE", () => {
  test("a start asks for its room by a reservation, which names its call and the process of Claude Code that the agent runs in, and no core", async () => {
    const one = ready({});
    await using claude = open(one);
    expect((await heardOf(claude, one)).decision).toBe("none");
    const [asked, ...others] = requestsIn(one);
    expect(others).toEqual([]);
    expect(asked?.work).toEqual({ kind: "agent-start", session: idOf("session", SESSION), call: idOf("tool-call", "toolu_1") });
    // The stub stands for Claude Code, and it runs in this process.
    expect(asked?.harness.pid).toBe(process.pid);
    const own = valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }))) })).entries.at(-1)?.core.pid;
    expect(own).not.toBe(process.pid);
    expect(asked?.cores).toBe(0.01);
    expect(admissionOf(one).entries.filter(({ kind }) => kind !== "slot-requested")).toEqual([]);
  }, LIMIT);
  test("one that takes no place among those that write asks for none", async () => {
    const one = ready({ start: LOOKS });
    await using claude = open(one);
    expect((await heardOf(claude, one, LOOKS)).decision).toBe("none");
    expect(() => requestsIn(one)).toThrow("ENOENT");
    expect((await heardOf(claude, one, { ...LOOKS, name: "w", call: "toolu_2", type: WRITER })).decision).toBe("none");
    expect(requestsIn(one)).toHaveLength(1);
  }, LIMIT);
  test("a reservation no agent joined has lapsed after 35 seconds, and the slot of a process that is dead is given back, and the next start notes both", async () => {
    const one = ready({});
    const [session, call] = [idOf("session", OTHER), idOf("tool-call", "toolu_old")];
    const ago = (seconds: number) => valueOf(timestampAt(Date.now() / 1000 - seconds));
    await using claude = open(one);
    expect((await heardOf(claude, one, { ...LOOKS, type: WRITER })).decision).toBe("none");
    const own = requestsIn(one)[0]?.harness ?? CORE;
    const asked = (request: string, harness: typeof CORE, work: "agent-start" | "agent-message") => ({
      kind: "slot-requested", request: idOf("slot-request", request), harness, cores: 1, room: { inUse: 0, capacity: 8 }, work: work === "agent-start" ? { kind: work, session, call } : { kind: work, session, call, agent: idOf("agent", "a5") },
    }) as const;
    keepInAdmission(one, [lineIn(ago(40), asked("old", own, "agent-start")), lineIn(ago(20), asked("fresh", own, "agent-start")), lineIn(ago(40), asked("dead", CORE, "agent-message"))]);
    expect((await heardOf(claude, one, { call: "toolu_2" })).decision).toBe("none");
    const ends = admissionOf(one).entries.filter(({ kind }) => kind !== "slot-requested");
    expect(ends).toEqual([{ kind: "reservation-lapsed", request: idOf("slot-request", "old") }, { kind: "holder-dead", request: idOf("slot-request", "dead") }]);
  }, LIMIT);
  test("where the machine has no room one more agent that writes is refused, and the only one is not", async () => {
    const tasks = [row("T1"), row("T2")];
    const [beside, alone] = [ready({ tasks, entries: [agent("digger-T2", { task: task("T2") })] }), ready({ tasks })];
    for (const one of [beside, alone]) idle(one, 500);
    await using claude = open(beside);
    const heard = await heardOf(claude, beside);
    expect([heard.decision, heard.reasons.length]).toEqual(["refused", 1]);
    expect(heard.reasons[0]).toContain("bionic: no agent was started, because the machine has no room for one more: it needs 500 cores");
    expect(heard.reasons[0]).toContain("At work: digger-T2.");
    expect(() => requestsIn(beside)).toThrow("ENOENT");
    await using other = open(alone);
    expect((await heardOf(other, alone)).decision).toBe("none");
  }, LIMIT);
  test("a start whose entry cannot be kept is refused, says why, and leaves no slot", async () => {
    const one = ready({ entries: [{ kind: "readiness-probed", canWrite: { project: true, stateFolder: true }, branch: "work", commit: null, uncommitted: 0, otherSessions: 0, cores: 8, memoryKb: 1, freeDiskKb: 1 }] });
    await using claude = open(one);
    chmodSync(keptAt(one, sessionRecord.place, { session: SESSION }), 0o400);
    const heard = await heardOf(claude, one);
    expect([heard.decision, heard.reasons.length]).toEqual(["refused", 1]);
    expect(heard.reasons[0]).toContain("bionic: no agent was set to work, because its entry on the agent list could not be kept: EACCES");
    expect(requestsIn(one)).toHaveLength(1);
    expect(admissionOf(one).standing).toEqual([]);
  }, LIMIT);
});

// ---- the readiness probe

describe("THE PROBE", () => {
  test("it is made before the first start and holds for the session, and where no file can be written its refusal stands alone and it is made again", async () => {
    const one = ready({});
    await using claude = open(one);
    chmodSync(one.project, 0o500);
    const refused = await heardOf(claude, one, { foreground: true });
    chmodSync(one.project, 0o700);
    expect(refused.reasons).toEqual([wordingOfRule({ rule: "no-start-where-nothing-can-be-written", facts: { probed: true, cannotWrite: ["project"] } })]);
    expect((await heardOf(claude, one)).decision).toBe("none");
    expect((await heardOf(claude, one, { ...LOOKS, call: "toolu_2" })).decision).toBe("none");
    expect(kept(one, "readiness-probed").map(({ canWrite: { project, stateFolder } }) => [project, stateFolder])).toEqual([[false, true], [true, true]]);
  }, LIMIT);
});

// ---- many at one moment

describe("SEVERAL STARTS AT ONE MOMENT", () => {
  /** Puts each start at the same time to one of three cores of the session, and gives the calls that were let in. */
  async function together(one: World, starts: readonly Start[], each?: number): Promise<{ readonly letIn: readonly string[]; readonly reasons: readonly string[] }> {
    const claudes = [open(one), open(one), open(one)];
    // Each core has answered once, so that none of them comes late because it has yet to start.
    for (const [at, claude] of claudes.entries()) expect((await heardOf(claude, one, { ...LOOKS, name: `first-${at}`, call: `toolu_first_${at}` })).decision).toBe("none");
    idle(one, each);
    const heard = await Promise.all(starts.map(async (start, at) => ({ call: start.call ?? "", ...(await heardOf(claudes[at % claudes.length] ?? open(one), one, start)) })));
    for (const claude of claudes) await claude.close();
    expect(heard.map(({ entries }) => entries)).toEqual(heard.map(() => [{ tool: "before-agent-start", came: "answer" }]));
    return { letIn: heard.flatMap(({ call, decision }) => (decision === "none" ? [call] : [])), reasons: heard.flatMap(({ reasons }) => reasons) };
  }
  const MANY = Array.from({ length: 9 }, (_, at) => at + 1);
  /** Those of the starts here that stand on the agent list as its readers have it. */
  const standing = (one: World): readonly string[] => {
    const over = new Set(kept(one, "agent-entry-closed").flatMap(({ agentCall, how }) => (how === "not-started" ? [agentCall] : [])));
    return kept(one, "agent-started").flatMap(({ agentCall, role }) => (role !== WRITER || over.has(agentCall) || !agentCall.startsWith("toolu_") ? [] : [agentCall]));
  };
  /** One alone stands, on the list and among the slots, and it is the one that was let in. */
  function oneAlone(one: World, letIn: readonly string[]): void {
    expect(letIn).toHaveLength(1);
    expect<readonly string[]>(standing(one)).toEqual(letIn);
    expect(admissionOf(one).standing).toHaveLength(1);
    expect<readonly unknown[]>(requestsIn(one).filter(({ request }) => admissionOf(one).standing.includes(request)).map(({ work }) => work.call)).toEqual(letIn);
  }

  test("of those under one name one stands", async () => {
    const one = ready({});
    const { letIn, reasons } = await together(one, MANY.map((at) => ({ says: OWES.join("\n"), name: "digger", call: `toolu_${at}` })));
    oneAlone(one, letIn);
    expect(reasons.every((reason) => reason.includes("digger"))).toBe(true);
  }, LIMIT);
  test("of those for one task one stands, and it has the task's worktree", async () => {
    const one = ready({ worktrees: { w1: { agent: "digger-T1", task: "T1" } }, run: [begun("T1", "w1")] });
    for (const at of MANY) render(one, `d${at}-T1`, OF_T1);
    const { letIn } = await together(one, MANY.map((at) => ({ name: `d${at}-T1`, call: `toolu_${at}` })));
    oneAlone(one, letIn);
    expect(ownersOf(one, "w1").slice(1).map(({ agentName, call }) => [agentName, call])).toEqual(letIn.map((call) => [`d${call.slice("toolu_".length)}-T1`, idOf("tool-call", call)]));
  }, LIMIT);
  const tasks = MANY.map((at) => row(`T${at}`));
  const ofTasks = (one: World): readonly Start[] => MANY.map((at) => {
    render(one, `d-T${at}`, [...OWES, `Row: T${at}`, REUSE]);
    return { name: `d-T${at}`, call: `toolu_${at}` };
  });
  test("of those for which the principal allows one, one stands", async () => {
    const one = ready({ tasks, head: ["parallel-budget: source=user writers=1"] });
    oneAlone(one, (await together(one, ofTasks(one))).letIn);
  }, LIMIT);
  test("of those for which the machine has room for one beside the one at work, one stands", async () => {
    const one = ready({ tasks: [...tasks, row("T20")], entries: [agent("d-T20", { task: task("T20") })] });
    // Each takes more than half of the cores there are.
    oneAlone(one, (await together(one, ofTasks(one), 0.6 * cpus().length)).letIn);
  }, LIMIT);
});

// ---- what cannot be read, and what is not built

describe("WHAT CANNOT BE READ", () => {
  const BLOCKED = [[{ tool: "before-agent-start", came: "failure" }], "refused"];
  const came = ({ entries, decision }: Heard): readonly unknown[] => [entries, decision];
  const PLACES: Readonly<Record<string, (one: World) => string>> = {
    "the session's record": (one) => keptAt(one, sessionRecord.place, { session: SESSION }),
    "the run's record": (one) => keptAt(one, runRecord.place, { run: RUN }),
    "the sessions of the project": (one) => dirname(dirname(keptAt(one, sessionRecord.place, { session: SESSION }))),
    "the record of the machine's slots": admissionAt,
  };
  for (const [what, place] of Object.entries(PLACES)) {
    test(`no agent starts where ${what} cannot be read, and one starts once it can be again`, async () => {
      const one = ready({ start: LOOKS });
      const start: Start = { ...LOOKS, type: WRITER };
      await using claude = open(one);
      expect((await heardOf(claude, one, start)).decision).toBe("none");
      const mode = statSync(place(one)).mode & 0o777;
      chmodSync(place(one), 0);
      expect(came(await heardOf(claude, one, { ...start, name: "b", call: "toolu_2" }))).toEqual(BLOCKED);
      chmodSync(place(one), mode);
      expect((await heardOf(claude, one, { ...start, name: "b", call: "toolu_3" })).decision).toBe("none");
      expect(kept(one, "agent-started").map(({ agentCall }) => String(agentCall))).toEqual(["toolu_1", "toolu_3"]);
    }, LIMIT);
  }
  test("a message to an agent is refused, for its answer is not built", async () => {
    const one = ready({});
    await using claude = open(one);
    const heard = await claude.happened("PreToolUse", "SendMessage", { tool_use_id: "toolu_1", tool_input: { to: "digger", message: "dig" } });
    expect([heard.decision, heard.reasons]).toEqual(["refused", [wordingOfMessage({ message: "event-not-built", facts: { event: "before-agent-start" } })]]);
  }, LIMIT);
});
