// The guardrail on an agent's start from end to end: each of its rules on a start it refuses and on one it lets go on, in which order
// several are told, what it asks of the machine, what it records of the start, and what becomes of many starts at one moment. Each case is
// put to the plugin as it ships, through the stub.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, readdirSync, readFileSync, statSync, unlinkSync, writeFileSync } from "node:fs";
import { cpus } from "node:os";
import { dirname, join } from "node:path";
import { digestOf } from "../payload/ts/core/text/digest.ts";
import { timestampAt } from "../payload/ts/core/time.ts";
import type { AddedContext, FactsByRule, Refusal } from "../payload/ts/domain/declared.ts";
import { readPlan, soundOf } from "../payload/ts/domain/plan/reader.ts";
import { tasksWaitingFor, textOfTask } from "../payload/ts/domain/steps/approvals.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { renderedDocument } from "../payload/ts/formats/documents/rendered-document.ts";
import { readWrittenDocument } from "../payload/ts/formats/documents/written-document.ts";
import { read, write } from "../payload/ts/formats/format.ts";
import { coresInUse } from "../payload/ts/formats/home-store/cores-in-use.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { type WorktreeOwner, worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { slotsOf } from "../payload/ts/domain/admission/slots.ts";
import { admissionEntries, settledEntries } from "../payload/ts/operations/admission.ts";
import { judgeStart } from "../payload/ts/operations/events/before-agent-start.ts";
import { recordTypedAnswer } from "../payload/ts/operations/principals-answers.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { type Answer, shellAnswers } from "./compare/tool.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, type World } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { git } from "./support/host.ts";
import { admissionAt, admissionOf, keepInAdmission, lineIn, quiet } from "./support/admission-record.ts";
import { type Entry, headOf, kept, open, PROMPT, type Setting, worldOf } from "./support/guarded-command.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { committed, keepBrief, keepInRun, planAt, put, RUN } from "./support/run-on-disk.ts";
import { answer, answerOf, call } from "./support/tool-answers.ts";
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
/** A quiet machine, whose agents each take this many cores. They take next to nothing where nothing is said. */
const idle = (one: World, each = 0.01): void => quiet(one, { kind: "agent-measured", agent: idOf("agent", "a0"), plan: planAt(one), cores: each, seconds: 60 });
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
  "a writing agent of such a session, beside another run that is open": {
    run: [{ kind: "run-closed", how: "finished", reason: null }], start: { says: OWES.join("\n"), name: "digger" },
    then: (one) => put(keptAt(one, runBegun.place, { run: "a-hedge" }), write(runBegun, {
      at: at(1), core: CORE, session: idOf("session", OTHER), bionic: "3.0.0", plan: join(one.project, "hedge.plan.md"), project: one.project, recordFolder: join(one.project, ".bionic/docs/record"), beginsAgain: false,
    })),
  },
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
  "one where a task that takes no place was begun": { head: ["parallel-budget: source=user writers=1"], tasks: [row("T1"), row("T2", "-", "review").replace("T2.ts", "-")], run: [begun("T2")] },
  "a begun task and its agent of another session are one at work": {
    head: ["parallel-budget: source=user writers=2"], tasks: [row("T1"), row("T2")], run: [begun("T2")], then: ofAnother(agent("theirs", { task: task("T2") })),
  },
  "a read-only agent beside as many as are allowed": { head: ["parallel-budget: source=user writers=1"], entries: [agent("digger-T2")], start: LOOKS },

  "an agent starts one that only reads for a task of one that writes, beside as many as are allowed": {
    head: ["parallel-budget: source=user writers=1"], tasks: [row("T1"), row("T2")], entries: [agent("digger-T2", { task: task("T2") })], start: { type: "Explore", name: "looker-T1", by: WRITER },
  },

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
  "the project itself as the artifact": { start: { brief: [...without("Expected artifact"), "Expected artifact: ./"] }, refused: [["no-start-with-artifact-outside", { artifact: "./", leadsTo: "<project>", project: "<project>" }]] },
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
  "a brief that was changed, which says nothing of what was searched for": {
    start: { says: `brief: ${pathOf("digger-T1")}` }, then: (one) => { render(one, "digger-T1", ["Row: T1"]); keepBrief(one, "digger-T1", ...without("Reuse")); },
    refused: [["no-start-with-changed-brief", { named: pathOf("digger-T1") }]],
  },
  "a brief that was made a second time": { then: (one) => { render(one, "digger-T1", ["Row: T1"]); } },
  "a brief of the same name, made in another run": {
    then: (one) => { render(one, "digger-T1", OF_T1); put(join(one.project, pathOf("digger-T1").replace(RUN, "a-hedge")), readFileSync(join(one.project, pathOf("digger-T1")), "utf8")); },
    start: { says: `brief: ${pathOf("digger-T1").replace(RUN, "a-hedge")}` }, refused: [["no-start-without-its-brief", { task: "T1", named: pathOf("digger-T1").replace(RUN, "a-hedge"), why: "not-made-by-bionic" }]],
  },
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
  "a prototype that writes the folder of the records, a plan, and a folder git has files of": {
    then: ({ project }) => { committed(project, { "src/a.ts": "a" }); }, start: tries("Files: .bionic/docs/record, .bionic/docs/plans/a.md, src, .bionic/docs/record/a.md"),
    refused: [["no-prototype-write-where-it-ships", { tracked: ["src"], outside: [".bionic/docs/record", ".bionic/docs/plans/a.md"] }]],
  },
  "a prototype in a folder inside its worktree": {
    worktrees: { w1: { agent: "trier" } }, start: tries("Throwaway tree: .worktrees/w1/src"), refused: [["no-prototype-without-its-worktree", { given: ".worktrees/w1/src", name: "trier", madeFor: "", isWorktree: false }]],
  },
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
  test("a task that waits for an approval given in advance starts, and not where another that waits for it was added since", async () => {
    for (const [rows, missing] of [[[row("T1", "approval:schema")], false], [[row("T1", "approval:schema"), row("T2", "approval:schema")], true]] as const) {
      const one = ready({ tasks: rows });
      const document = valueOf(readWrittenDocument({ ok: true, value: new Uint8Array(readFileSync(planAt(one))) }));
      if (!document.found) throw new Error("no plan");
      const ofT1 = tasksWaitingFor("schema", soundOf(readPlan(document.value))).filter(({ id }) => id === "T1").map(textOfTask);
      expect(ofT1).toHaveLength(1);
      keepInRun(one, at(4), [{ kind: "approval-given", of: "schema", documents: ofT1, commit: null, early: true, number: idOf("early-approval", "standing-1"), direction: PROMPT }]);
      await using claude = open(one);
      expect((await heardOf(claude, one)).reasons).toEqual(missing ? inWords([["task-has-the-approvals-it-waits-for", { task: "T1", missing: ["schema"], declined: [] }]], one) : []);
    }
  }, LIMIT);
});

describe("IN ADVANCE", () => {
  test("once the principal said yes in advance the task that waits starts, as the list says, and is held again once its text is another", async () => {
    const one = ready({ tasks: [row("T1", "approval:schema")] });
    const held = inWords([["task-has-the-approvals-it-waits-for", { task: "T1", missing: ["schema"], declined: [] }]], one);
    await using claude = open(one);
    expect((await heardOf(claude, one)).reasons).toEqual(held);

    const put = await call(claude, "standing_approve-early", { names: ["schema"] });
    expect(answerOf(put)[1]).toBe(false);
    const reply = idOf("reply", put.id);
    keepInRun(one, at(9), [{ kind: "reply-shown", reply }]);
    const store = await storeOf(one);
    const run = await runOf(idOf("run", RUN), store);
    if (run === null) throw new Error("no run");
    const said = "approve early schema";
    expect(await recordTypedAnswer(run, { fits: "waiting-reply", reply, said, answer: said }, { clock, store, over: new AbortController().signal, session: idOf("session", SESSION) })).toMatchObject({ is: "recorded" });
    const covers = async (): Promise<string> => (await answer(claude, "standing_list"))[0];
    expect(await covers()).toContain("It covers T1.");
    expect((await heardOf(claude, one, { call: "toolu_2" })).reasons).toEqual([]);
    keepLines(one, [lineOf(at(9), { kind: "agent-entry-closed", agentCall: idOf("tool-call", "toolu_2"), how: "not-started" })]);

    const file = planAt(one);
    writeFileSync(file, readFileSync(file, "utf8").replace("| Dig T1 |", "| Dig T1 deeper |"));
    expect(await covers()).not.toContain("It covers T1.");
    expect((await heardOf(claude, one, { call: "toolu_3" })).reasons).toEqual(held);
  }, LIMIT);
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
  test("where the brief cannot be kept, or the worktree not be handed over, the start is refused and leaves neither an open entry nor a slot", async () => {
    const written: Start = { says: OWES.join("\n"), name: "digger", type: WRITER };
    const again: Start = { name: "digger-T1-r2" };
    const [brief, worktree] = [ready({ start: written }), ready({ worktrees: { w1: { agent: "digger-T1", task: "T1" } }, run: [begun("T1", "w1")], start: again })];
    for (const [one, start, shut, mode] of [
      [brief, written, join(brief.project, ".bionic/state/runs"), 0o500], [worktree, again, keptAt(worktree, worktreeOwner.place, { worktree: "w1" }), 0o400],
    ] as const) {
      await using claude = open(one);
      if (one === brief) put(join(shut, "kept"), "");
      chmodSync(shut, mode);
      const { decision, reasons } = await heardOf(claude, one, start);
      chmodSync(shut, 0o700);
      expect([decision, reasons.length]).toEqual(["refused", 1]);
      expect(reasons[0]).toContain("could not be kept: EACCES");
      expect(admissionOf(one)).toMatchObject({ entries: [{ kind: "slot-requested" }, { kind: "slot-given-back" }], standing: [] });
      expect(kept(one, "agent-entry-closed").map(({ how }) => how)).toEqual(["not-started"]);
    }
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
  test("a slot is no longer counted once its holder is dead or its reservation has lapsed, and where it cannot be told what runs only the lapsed one is not", async () => {
    const one = ready({});
    const slot = (request: string) => ({ kind: "slot-requested", request: idOf("slot-request", request), harness: CORE, cores: 1, room: { inUse: 0, capacity: 8 } }) as const;
    const [session, call] = [idOf("session", OTHER), idOf("tool-call", "toolu_old")];
    keepInAdmission(one, [lineIn(at(1), { ...slot("lapsed"), work: { kind: "agent-start", session, call } }), lineIn(at(1), { ...slot("dead"), work: { kind: "agent-message", session, call, agent: idOf("agent", "a5") } })]);
    const store = await storeOf(one);
    const stands = async (deadline?: ReturnType<typeof deadlineIn>) => slotsOf(await settledEntries(at(60), store, deadline)).map(({ request: { request } }) => String(request));
    expect(slotsOf(await admissionEntries(store))).toHaveLength(2);
    expect(await stands()).toEqual([]);
    expect(await stands(deadlineIn(0))).toEqual(["dead"]);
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
    // Nor is it held back by what other sessions have at work.
    const crowded = ready({ tasks });
    idle(crowded, 500);
    const [session, call] = [idOf("session", OTHER), idOf("tool-call", "toolu_old")];
    keepInAdmission(crowded, [lineIn(now(), { kind: "slot-requested", request: idOf("slot-request", "theirs"), harness: requestsIn(alone)[0]?.harness ?? CORE, cores: 500, room: { inUse: 0, capacity: 8 }, work: { kind: "agent-message", session, call, agent: idOf("agent", "a5") } })]);
    await using third = open(crowded);
    expect((await heardOf(third, crowded)).decision).toBe("none");
    expect(admissionOf(crowded).standing).toEqual(["theirs", "toolu_1"]);
  }, LIMIT);
  test("cores that are promised count, and those of a reservation that has lapsed do not", async () => {
    const tasks = [row("T1"), row("T2"), row("T3")];
    const one = ready({ tasks, entries: [agent("digger-T2", { task: task("T2") })] });
    idle(one, 0.5 * cpus().length);
    render(one, "digger-T3", [...OWES, "Row: T3", REUSE]);
    await using claude = open(one);
    keepInAdmission(one, [lineIn(valueOf(timestampAt(Date.now() / 1000 - 40)), {
      kind: "slot-requested", request: idOf("slot-request", "lapsed"), harness: CORE, cores: 0.8 * cpus().length, room: { inUse: 0, capacity: 8 }, work: { kind: "agent-start", session: idOf("session", OTHER), call: idOf("tool-call", "toolu_old") },
    })]);
    expect((await heardOf(claude, one)).decision).toBe("none");
    const next = await heardOf(claude, one, { name: "digger-T3", call: "toolu_2" });
    expect([next.decision, next.reasons.length]).toEqual(["refused", 1]);
    expect(next.reasons[0]).toContain("bionic: no agent was started, because the machine has no room for one more: it needs");
    expect(next.reasons[0]).toContain(", 9 promised to work that was let in".replace("9", String(0.5 * cpus().length)));
  }, LIMIT);
  test("a figure of the cores in use that would be a no is measured again", async () => {
    const inUseIn = (said: string): number => Number(/: ([\d.]+) of \d+ cores? are in use/.exec(said)?.[1] ?? 0);
    const said = (inUse: number): string => wordingOfRule({ rule: "no-writing-agent-without-room", facts: { why: "cores", needs: 1, free: 0, inUse, cores: 8, keptBack: 0, promised: 0, memory: 0, share: 100, waited: 0, ran: 0, atWork: ["digger-T2"] } });
    expect(inUseIn(said(9999))).toBe(9999);
    const one = ready({ tasks: [row("T1"), row("T2")], entries: [agent("digger-T2", { task: task("T2") })] });
    put(join(dirname(admissionAt(one)), "cores-in-use.json"), write(coresInUse, { at: now(), cores: 9999, overSeconds: 1 }));
    await using claude = open(one);
    // What else this machine runs may leave no room, but then the refusal tells of cores there are.
    const { reasons } = await heardOf(claude, one);
    expect(inUseIn(reasons.join("\n"))).toBeLessThanOrEqual(cpus().length);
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
  test("one that cannot be kept lets no agent start, and nothing else is judged", async () => {
    const one = ready({});
    await using claude = open(one);
    chmodSync(keptAt(one, sessionRecord.place, { session: SESSION }), 0o400);
    const { decision, reasons } = await heardOf(claude, one, { foreground: true });
    expect([decision, reasons.length]).toEqual(["refused", 1]);
    expect(reasons[0]).toContain("could not be kept: EACCES");
    expect(reasons[0]).not.toContain("foreground");
  }, LIMIT);
});

// ---- whether a start would be refused, which a task's start asks before its agent is there

describe("ASKED BEFORE THE START", () => {
  /** What stands in the project, in its store and in the home folder, by path and text. */
  const standsIn = ({ project, git, claudeHome }: World): readonly (readonly [string, string])[] => [join(project, ".bionic"), join(git, "bionic-3"), claudeHome].flatMap((top) =>
    readdirSync(top, { recursive: true, withFileTypes: true }).filter((one) => one.isFile()).map(({ parentPath, name }) => join(parentPath, name)).sort().map((path) => [path, readFileSync(path, "latin1")] as const));
  async function asked(one: World, start: Start): Promise<readonly Refusal[]> {
    const before = { project: process.env["CLAUDE_PROJECT_DIR"], home: process.env["CLAUDE_CONFIG_DIR"] };
    Object.assign(process.env, { CLAUDE_PROJECT_DIR: one.project, CLAUDE_CONFIG_DIR: one.claudeHome });
    try {
      return (await judgeStart({
        session: idOf("session", SESSION), agent: null, folder: one.project,
        start: { kind: "agent-start", how: "new", agentType: start.type ?? WRITER, name: start.name ?? "digger-T1", model: null, brief: { raw: start.says ?? `brief: ${pathOf(start.name ?? "digger-T1")}` }, background: start.foreground === undefined },
      }, { clock, store: await storeOf(one), over: new AbortController().signal })).refusals;
    } finally {
      for (const [name, value] of [["CLAUDE_PROJECT_DIR", before.project], ["CLAUDE_CONFIG_DIR", before.home]] as const) {
        if (value === undefined) delete process.env[name];
        else process.env[name] = value;
      }
    }
  }
  const STARTS: Readonly<Record<string, Omit<Case, "refused"> & { readonly rules: readonly Refusal["rule"][]; readonly each?: number }>> = {
    "one that may start": { rules: [] },
    "one of a run under a halt, in the foreground": { run: [{ kind: "halt-given", words: "wait for rain", direction: PROMPT }], start: { foreground: true }, rules: ["no-start-under-a-halt", "no-foreground-start-of-role-agent"] },
    "one for which the machine has no room": { tasks: [row("T1"), row("T2")], entries: [agent("digger-T2", { task: task("T2") })], each: 500, rules: ["no-writing-agent-without-room"] },
    "one where no file can be written": { then: ({ project }) => { chmodSync(project, 0o500); }, rules: ["no-start-where-nothing-can-be-written"] },
    "one in a session in which bionic is not active": { inactive: true, start: { says: "dig", foreground: true }, rules: [] },
  };
  for (const [what, { rules, each, ...one }] of Object.entries(STARTS)) {
    test(`${what}: the answer is the one its event gives, and it leaves nothing behind`, async () => {
      const there = ready(one);
      if (each !== undefined) idle(there, each);
      // A slot that has lapsed is for the start itself to note.
      keepInAdmission(there, [lineIn(at(1), { kind: "slot-requested", request: idOf("slot-request", "lapsed"), harness: CORE, cores: 1, room: { inUse: 0, capacity: 8 }, work: { kind: "agent-start", session: idOf("session", OTHER), call: idOf("tool-call", "toolu_old") } })]);
      const before = standsIn(there);
      const answer = await asked(there, one.start ?? {});
      expect(standsIn(there)).toEqual(before);
      await using claude = open(there, one);
      const { reasons } = await heardOf(claude, there, one.start);
      chmodSync(there.project, 0o700);
      expect(answer.map(({ rule }) => rule)).toEqual([...rules]);
      // The cores in use are measured anew each time.
      const figures = (said: string): string => said.replace(/\d+(\.\d+)?/g, "n");
      expect(reasons.map(figures)).toEqual(answer.length === 0 ? [] : [figures(answer.map(wordingOfRule).join("\n\n"))]);
      if (one.inactive !== true) expect(standsIn(there)).not.toEqual(before);
    }, LIMIT);
  }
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
  test("of those for which the principal allows two, beside one of another session, one stands", async () => {
    const one = ready({ tasks: [...tasks, row("T20")], head: ["parallel-budget: source=user writers=2"], then: ofAnother(agent("theirs", { task: task("T20") })) });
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
  test("an agent starts where git cannot be asked, though nobody knows then whether a full test run is under way", async () => {
    const one = ready({ head: ["regression: 1"], then: landed("c.ts"), start: LOOKS });
    await using claude = open(one);
    expect((await heardOf(claude, one, LOOKS)).decision).toBe("refused");
    git(one.project, "config", "filter.one.clean", "cat");
    const { decision, entries } = await heardOf(claude, one, { ...LOOKS, call: "toolu_2" });
    expect([decision, entries]).toEqual(["none", [{ tool: "before-agent-start", came: "answer" }]]);
  }, LIMIT);
});

// ---- beside the released shell

describe("THE SHELL", () => {
  /** A case of the rules above as the shell's own files have it: what differs from a writing agent with its brief on an approved plan. */
  interface AsShell {
    /** Shell text that changes the world: $repo is the project, $plan and $log the plan and its run's record. */
    readonly world?: string;
    readonly rows?: readonly string[];
    /** The brief its own writer makes for the task. */
    readonly brief?: readonly string[];
    /** What the call says in the place of the brief's path. */
    readonly call?: readonly string[];
    readonly name?: string;
    readonly type?: string;
    /** What else the event holds, as jq puts it there. */
    readonly event?: string;
  }
  const line = (id: string, needs = "—", kind = "build"): string => `| ${id} | 4 | ${kind} | Dig ${id} | — | ${needs} | x | 30 | REQ-1 | ${id}.ts | — | x | pending |`;
  const BOTH = [line("T1"), line("T2")];
  const held = (name: string, more: string, session = "$SID_A"): string => `
    mkdir -p "$repo/.bionic/tmp"; file="$(roster_path "$repo" "${session}")"; [ -f "$file" ] || roster_header > "$file"
    roster_row_fixture status=identified "session=${session}" "name=${name}" agent_id=a77 "subagent_type=bionic:implementor" deliverable=x.md tool_use_id=t-77 "plan=$plan" ${more} >> "$file"`;
  const event = (words: string): string => `printf 'run/v1|${words}\\n' >> "$log"; seal_fixture "$plan" "$log"`;
  const header = (words: string): string => `awk -v words='${words}' '/^parallel-budget:/ { next } NR == 1 { print; print words; next } { print }' "$plan" > "$plan.n" && cp "$plan.n" "$plan" && rm "$plan.n"; seal_fixture "$plan" "$log"`;
  const LOOK = { call: LOOKS.says?.split("\n") ?? [], name: "looker", type: "Explore" };
  const UNAPPROVED = `grep -v 'key=step3' "$log" > "$log.n"; cp "$log.n" "$log"; seal_fixture "$plan" "$log"`;

  const BRANCH = `git -C "$repo" checkout -q -b wave/01-fixture; sed "s/^base-sha: .*/base-sha: $(git -C "$repo" rev-parse HEAD)/" "$plan" > "$plan.b"; cp "$plan.b" "$plan"; rm "$plan.b"`;
  const LANDED = `echo 'regression-command: sh all-tests.sh' > "$repo/.bionic/config.yaml"; echo c > "$repo/c.ts"; git -C "$repo" add c.ts; git -C "$repo" commit -q -m c`;

  const AS_SHELL: Readonly<Record<string, AsShell>> = {
    "a writing agent with its brief, on an approved plan": {},
    "a writing agent before the plan is approved": { world: UNAPPROVED },
    "a read-only agent before the plan is approved": { world: UNAPPROVED, ...LOOK },
    "a task that waits for an approval nobody gave": { rows: [line("T1", "approval:schema")] },
    "a task that waits for the plan's approval alone": { rows: [line("T1", "approval:plan")] },
    "one more agent that writes than the principal allows": { world: `${header("parallel-budget: source=user writers=1")}; ${held("digger-T2", "row=T2")}` },
    "a read-only agent beside as many as are allowed": { world: `${header("parallel-budget: source=user writers=1")}; ${held("digger-T2", "row=T2")}`, ...LOOK },
    "a name in use": { world: held("digger-T1", "row=T1") },
    "a task another agent writes on": { world: held("other", "row=T1") },
    "a task an agent of another session writes on": { world: held("other", "row=T1", "$SID_B") },
    "a task the plan does not have": { brief: [...OWES, "Row: T9", REUSE], name: "digger" },
    "a name of another task than the brief's": { name: "digger-T2" },
    "an artifact outside the project": { brief: ["Expected duration: 30 min", "Expected artifact: ../T1.md", "Row: T1", REUSE] },
    "no artifact": { brief: ["Expected duration: 30 min", "Row: T1", REUSE] },
    "a reason for no artifact": { brief: [...without("Expected artifact"), "Deliverable-waiver: it reports by message"] },
    "no duration": { brief: without("Expected duration") },
    "a duration nobody understands": { brief: [...without("Expected duration"), "Expected duration: a while"] },
    "a list of files that are no paths": { brief: [...without("Files"), "Files: whatever it needs"] },
    "nothing said of what was searched for": { brief: without("Reuse") },
    "a task without the brief made for it": { call: OF_T1 },
    "a brief that bionic did not make": { world: `mkdir -p "$repo/briefs"; cp "$CASE/brief" "$repo/briefs/T1.md"`, call: ["brief: briefs/T1.md"] },
    "a brief that was changed": { world: `echo more >> "$repo/$brief"` },
    "a brief that was changed, which says nothing of what was searched for": { world: `echo more >> "$repo/$brief"`, brief: without("Reuse") },
    "a prototype of a task": { call: [...PROTOTYPE, "Row: T1"], name: "trier" },
    "a prototype in a folder that is no worktree": { call: [...PROTOTYPE, "Throwaway tree: .worktrees/w1"], name: "trier" },
    "the project itself as the artifact": { brief: [...without("Expected artifact"), "Expected artifact: ./"] },
    "a prototype that writes the folder of the records, a plan, and a folder git has files of": {
      world: `mkdir "$repo/src"; echo a > "$repo/src/a.ts"; git -C "$repo" add src; git -C "$repo" commit -q -m a`,
      call: [...PROTOTYPE, "Files: .bionic/docs/record, .bionic/docs/plans/a.md, src, .bionic/docs/record/a.md"], name: "trier",
    },
    "a prototype that writes where it ships": { call: [...PROTOTYPE, "Files: README.md, src/a.ts"], name: "trier" },
    "the brief of another": { world: `brief="$(as_brief "$repo" - other-T1 "$(cat "$CASE/brief")")"` },
    "the same for a task that builds nothing": { rows: [line("T1"), line("T2", "—", "verify")], brief: [...OWES, "Row: T2"], name: "walker-T2" },
    "a role of bionic's in the foreground": { event: ".tool_input.run_in_background = false" },
    "an agent starts one that writes": { event: `.agent_id = "a1" | .agent_type = "${WRITER}"` },
    "an agent starts one that only reads": { ...LOOK, event: `.agent_id = "a1" | .agent_type = "${WRITER}"` },
    "an agent starts one that only reads for a task of one that writes, beside as many as are allowed": {
      world: `${header("parallel-budget: source=user writers=1")}; ${held("digger-T2", "row=T2")}`, type: "Explore", name: "looker-T1", event: `.agent_id = "a1" | .agent_type = "${WRITER}"`,
    },
    "a start from inside a worktree": { world: `git -C "$repo" worktree add -q "$repo/.worktrees/w1"`, event: `.cwd += "/.worktrees/w1"` },
    "a full test run that is due": { world: `${BRANCH}; ${header("regression: 1")}; ${LANDED}`, ...LOOK },
    "a task that would land past the next full test run": { world: `${BRANCH}; ${header("regression: 2")}; ${event("ev=dispatch|at=2026-10-04T01:00:00Z|row=T2|name=digger-T2")}; ${held("digger-T2", "row=T2")}; ${LANDED}` },
    "a plan that cannot be read": { world: `chmod 000 "$plan"`, ...LOOK },
    "a writing agent of a session that directs no run, beside one that is open": { world: `unbound_marker "$repo" "$SID_A" none`, call: OWES, name: "digger" },
    "a read-only agent of such a session": { world: `unbound_marker "$repo" "$SID_A" none`, ...LOOK },
    "a start with much that is wrong": { world: `${UNAPPROVED}; ${held("digger-T1", "row=T1")}`, brief: ["Row: T1"] },
  };
  const script = (one: AsShell): string => `
    . "$SHELL_TREE/tests/lib/resolve-roots.sh"; . "$SHELL_TREE/tests/lib/assert.sh"; . "$SHELL_TREE/tests/dispatch-preflight.prelude.sh"
    repo="$(make_repo one yes)"; write_attestation "$repo" "$SID_A"
    plan="$repo/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"; log="$(run_log "$plan")"
    rows=(); while IFS= read -r row; do rows+=("$row"); done < "$CASE/rows"
    plan_fixture "$plan" wave "\${rows[@]}" > /dev/null; bound_marker "$repo" "$SID_A" "$plan"; bound_marker "$repo" "$SID_B" "$plan"
    brief="$(as_brief "$repo" - "$1" "$(cat "$CASE/brief")")"
    ${one.world ?? ":"}
    prompt="brief: $brief"; [ ! -s "$CASE/call" ] || prompt="$(cat "$CASE/call")"
    run_gate "$(mk_agent_payload "$SID_A" "$repo" "$prompt" "$1" - "$S5_LIVE_TRANSCRIPT" "$2" | jq -c "\${3:-.}")"
    printf '%s|%s' "$GATE_VERDICT" "$GATE_REASON"`;

  type Rule = Refusal["rule"];
  /** The words that open the shell's refusal, each by our rule that says the same. */
  const SAYS: readonly (readonly [words: string, rule: Rule])[] = [
    ["the bound plan cannot be read", "run-can-be-read"], ["the plan this writer builds is unapproved", "writing-agent-starts-on-an-approved-plan"],
    ["this session is bound to no run", "call-has-an-open-run"], ["row T1 waits for approval:", "task-has-the-approvals-it-waits-for"],
    ["a subagent may launch only read-only roles", "no-writing-agent-started-by-agent"], ["this dispatch came from a worktree", "no-agent-started-from-worktree"],
    ["a whole run is due", "no-start-while-a-full-test-run-is-due"], ["the batch", "no-start-past-the-next-full-test-run"],
    ["this passes the run's writer budget", "no-more-writing-agents-than-allowed"], ["that name is in flight", "no-name-in-use"],
    ["the deliverable is outside this repository", "no-start-with-artifact-outside"], ["this brief names no deliverable", "no-start-without-artifact"],
    ["this brief states no time the tool can read", "no-start-without-duration"], ["duration cannot be read", "no-start-without-duration"], ["Files: no path in", "no-start-with-files-not-understood"],
    ["Row: T9 names no plan row", "no-start-for-unknown-task"], ["Row: T1 is not the name's row T2", "no-start-under-name-of-another-task"],
    ["row T1 has a live writer", "one-writing-agent-for-task"], ["the prompt names no brief file", "no-start-without-its-brief"], ["the brief file carries no render mark", "no-start-without-its-brief"],
    ["the brief file was edited after its render", "no-start-with-changed-brief"], ["the brief file is for", "no-start-with-brief-of-another"],
    ["row T1's brief names no search for reuse", "no-start-without-search-for-reuse"], ["a prototype owns no plan row", "no-prototype-for-task"],
    ["throwaway tree not made for", "no-prototype-without-its-worktree"], ["prototype path", "no-prototype-write-where-it-ships"],
  ];
  const OPENS = "bionic: dispatch refused — ";
  /** Where the shell says something else, what it says and why. */
  const DIFFERENT: Readonly<Record<string, { readonly shell: readonly Rule[]; readonly why: string }>> = {
    "a role of bionic's in the foreground": { shell: [], why: "it lets such a start go on, and an agent in the foreground holds the one who started it until it ends" },
    "a start with much that is wrong": {
      shell: ["writing-agent-starts-on-an-approved-plan", "no-name-in-use", "no-start-without-artifact", "no-start-without-duration", "no-start-without-search-for-reuse"], why: "it has no rule for the foreground",
    },
  };

  const all = Object.entries(AS_SHELL).map(([what, one]) => ({ what, one }));
  let asked: Promise<readonly Answer<(typeof all)[number], readonly string[]>[]> | undefined;
  const shell = (): Promise<readonly Answer<(typeof all)[number], readonly string[]>[]> => (asked ??= shellAnswers<(typeof all)[number], readonly string[]>({
    commit: FINAL_BUILD, load: [], inputs: all, parts: 4, ask: `CASE="$PWD" bash case.sh "$@"`,
    given: ({ one }) => ({
      args: [one.name ?? "digger-T1", one.type ?? WRITER, one.event ?? "."],
      files: { "case.sh": script(one), rows: (one.rows ?? BOTH).map((row) => `${row}\n`).join(""), brief: (one.brief ?? OF_T1).join("\n"), call: (one.call ?? []).join("\n") },
    }),
    // Of several faults it says the first in full and each other in a line of its own.
    read: ({ out, err }) => {
      const [verdict, reason = ""] = [out.slice(0, out.indexOf("|")), out.slice(out.indexOf("|") + 1)];
      if (verdict === "allow") return [];
      const said = reason.split("\n").flatMap((words) => SAYS.find(([opening]) => words.replace(OPENS, "").startsWith(opening))?.[1] ?? []);
      return said.length > 0 ? said : [`${verdict}: ${reason}${err}`];
    },
  }));

  for (const { what } of all) {
    const ours = (CASES[what]?.refused ?? []).map(([rule]) => rule);
    const other = DIFFERENT[what];
    test(`${what}: ${other === undefined ? `the shell says ${ours.length === 0 ? "nothing" : ours.join(", ")} too` : `we differ, for ${other.why}`}`, async () => {
      expect((await shell()).find(({ input }) => input.what === what)?.value).toEqual(other?.shell ?? ours);
      expect(CASES[what]).toBeDefined();
      expect(other?.shell).not.toEqual(ours);
    }, 400_000);
  }
});
