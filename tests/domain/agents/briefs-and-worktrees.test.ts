// What an agent is told to do, how it is stopped and where it works: how a brief is read, whether its work is done, what a stop would
// stop, and each rule on briefs, stop requests and worktrees, with a case it speaks on and a case it lets pass.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import type { AgentId, SessionId, TaskId } from "../../../payload/ts/core/ids.ts";
import { succeeded } from "../../../payload/ts/core/result.ts";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import type { Timestamp } from "../../../payload/ts/core/time.ts";
import { briefNamedIn, filesIn, labelsTyped, readBrief } from "../../../payload/ts/domain/agents/brief-reader.ts";
import * as briefs from "../../../payload/ts/domain/agents/briefs.ts";
import { deliveryOf, type ToJudge } from "../../../payload/ts/domain/agents/delivery.ts";
import { rules } from "../../../payload/ts/domain/agents/rules.ts";
import { sessionState } from "../../../payload/ts/domain/agents/session-state.ts";
import { type Stop, type StopTarget, targetOfStop } from "../../../payload/ts/domain/agents/stop-target.ts";
import * as stops from "../../../payload/ts/domain/agents/stops.ts";
import type { AgentEntry, Brief, Delivery, JoinedAgentEntry, NotDelivered, SessionState, StopRequest } from "../../../payload/ts/domain/agents/types.ts";
import * as worktrees from "../../../payload/ts/domain/agents/worktrees.ts";
import { bodyOf, readWrittenDocument } from "../../../payload/ts/formats/documents/written-document.ts";
import { wordings } from "../../../payload/ts/messages/rules/agents.ts";
import type { List } from "../../../tools/ts/place-lists.ts";
import { bytesOf, idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

// ---- made values

const NOW = at(0);
const ago = (seconds: number): Timestamp => at(-seconds);
const T1 = idOf("task", "T1");
const T2 = idOf("task", "T2");
const AT1 = idOf("task", "a-T1");
const plan = { tasks: new Map<TaskId, never>() };
const planOf = (...tasks: readonly TaskId[]) => ({ tasks: new Map(tasks.map((task) => [task, null] as const)) });
const PLAN = planOf(T1, T2);

const BRIEF = "Expected artifact: record/T1.md\nExpected duration: 90 min\nRow: T1\nFiles: lib/pay.ts\n";
const brief = readBrief(BRIEF);
const proto = readBrief("Kind: prototype\nExpected artifact: record/p.md\nExpected duration: 30 min\nThrowaway tree: .worktrees/p1\n");

interface Made {
  readonly agent?: string | null;
  readonly name?: string | null;
  readonly role?: string;
  readonly closed?: boolean;
  readonly second?: number;
  readonly files?: readonly string[];
  readonly worktree?: string;
}
let calls = 0;
function entry({ agent = "a1", name = "b-T1", role = "bionic:implementor", closed = false, second = 0, files = [], worktree }: Made = {}): AgentEntry {
  const agentCall = idOf("tool-call", `call-${calls++}`);
  return {
    at: ago(600), agentCall, name, role, run: idOf("run", "run-1"), task: T1, worktree: worktree === undefined ? null : idOf("worktree", worktree), brief: null,
    joined: agent === null ? null : { agent: idOf("agent", agent), at: ago(500 - second) },
    state: closed ? { is: "closed", at: ago(10) } : { is: agent === null ? "starting" : "working" },
    moreTime: [], moreFiles: files.length === 0 ? [] : [{ at: ago(50), agentCall, files: [...files], reason: "found" }], takenOver: [],
  };
}
function joinedEntry(made: Made = {}): JoinedAgentEntry {
  const one = entry(made);
  if (one.joined === null) throw new Error("the entry has no agent");
  return { ...one, joined: one.joined };
}
const OWN = idOf("session", "11111111-own");
const OTHER = idOf("session", "22222222-other");
const THIRD = idOf("session", "33333333-third");
function sessionWith(session: SessionId, entries: readonly AgentEntry[], stopRequests: readonly StopRequest[] = []): SessionState {
  const none = sessionState(session, { records: new Map(), joins: new Map(), used: new Map() });
  return { ...none, stopRequests, agents: { ...none.agents, entries: new Map(entries.map((one) => [one.agentCall, one])) } };
}

/** An agent this session still has for its own, as the session that took it from this one has it. */
const takenBy = (by: SessionId, one: JoinedAgentEntry, state: AgentEntry["state"] = one.state): JoinedAgentEntry =>
  ({ ...one, state, takenOver: [{ at: ago(300), by, agentCall: one.agentCall, from: OWN, reason: null }] });

// ---- what a brief says

describe("BRIEF", () => {
  const none: Brief = {
    task: null, minutes: null, minutesBetweenReports: null, artifact: null, progress: null, doneMarker: null, process: null, files: [], questions: [], failingTests: null, reuse: null,
    isPrototype: false, worktree: null, notUnderstood: { task: null, minutes: null, files: null },
  };
  test("a text with no label says nothing", () => {
    expect(readBrief("")).toEqual(none);
    expect(readBrief("Write the payment page. The Expected artifact: record/T1.md is named in no line of its own.")).toEqual(none);
  });
  test("each label gives its own member", () => {
    expect(readBrief([
      "Expected duration: 1h 30m", "Expected artifact: record/T1.md", "Progress artifact: record/T1.progress.md", "Cadence: 15 min", "Done marker: record/T1.done",
      "Subprocess claim: `bun run check` in the worktree", "Files: lib/pay.ts, lib/refund.ts", "Questions: adversarial, evidence", "Row: T1", "Lands-red: pays, refunds", "Red-evidence: record/T1-red.log",
      "Throwaway tree: .worktrees/p1", "Reuse: searched 'pay' in lib · reused lib/pay.ts",
    ].join("\n"))).toEqual({
      task: T1, minutes: 90, minutesBetweenReports: 15, artifact: { path: "record/T1.md" }, progress: "record/T1.progress.md", doneMarker: "record/T1.done", process: "bun run check",
      files: ["lib/pay.ts", "lib/refund.ts"], questions: ["evidence", "adversarial"], failingTests: { names: ["pays", "refunds"], shownIn: "record/T1-red.log" },
      reuse: "searched 'pay' in lib · reused lib/pay.ts", isPrototype: false, worktree: ".worktrees/p1", notUnderstood: { task: null, minutes: null, files: null },
    });
  });
  test("a label is read in a list, in any case, and only where a line begins with it; the first of two counts", () => {
    expect(readBrief("- expected ARTIFACT: a/b.md\n2. Row: T1\n* Kind: Prototype\n  Row: T2")).toEqual({ ...none, artifact: { path: "a/b.md" }, task: T1, isPrototype: true });
  });
  test("a line in a block of code is none of the brief's", () => {
    expect(readBrief("```\nRow: T1\n```\nRow: T2").task).toBe(T2);
  });
  test("a brief's lines and its blocks of code are those a plan with the same text has", () => {
    for (const [text, task] of [
      ["  ```ts\nRow: T1\n```\nRow: T2", T2], ["Row: T2\n```\nRow: T1", T2], ["```\nRow: T1", null], ["``\nRow: T1", T1], ["Kind: build\rRow: T1", T1], ["```\rRow: T1\r```\r\nRow: T2\r\n", T2],
    ] as const) {
      const written = readWrittenDocument(succeeded(bytesOf(text)));
      if (!written.ok || !written.value.found) throw new Error("the text is no document");
      const first = written.value.value.before.find(({ is, text: line }) => is === "prose" && line.startsWith("Row: "));
      expect([text, readBrief(text).task, first?.text]).toEqual([text, task, task === null ? undefined : `Row: ${task}`]);
    }
    expect(labelsTyped(bodyOf("Pays.\rFiles: lib/pay.ts").lines)).toEqual(["Files"]);
  });
  test("a placeholder, a note and marks about a word are no part of what it says", () => {
    expect(readBrief("Expected artifact: <path>\nRow: `T1`.  # the plan's").artifact).toBeNull();
    expect(readBrief("Row: `T1`,  # the plan's").task).toBe(T1);
    expect(readBrief("Row: <id>\nExpected artifact: record/<id>.md\nDone marker: record/<id>.done")).toEqual(none);
    expect(readBrief("Expected artifact: (`record/T1.md`),").artifact).toEqual({ path: "record/T1.md" });
  });
  test("an artifact is a path, or the reason why there is none", () => {
    expect(readBrief("Expected artifact: the report").artifact).toBeNull();
    expect(readBrief("Expected artifact: T1.md").artifact).toEqual({ path: "T1.md" });
    expect(readBrief("Deliverable-waiver: it answers by message").artifact).toEqual({ none: "it answers by message" });
    for (const empty of ["", "none", "-", "<why>"]) expect([empty, readBrief(`Deliverable-waiver: ${empty}`).artifact]).toEqual([empty, null]);
  });
  test("a time is read up to the first stop, comma or bracket, and one that cannot be read is kept as it stands", () => {
    expect(readBrief("Expected duration: 90 min (with the whole check)").minutes).toBe(90);
    expect(readBrief("Expected duration: soon").notUnderstood.minutes).toBe("soon");
    expect(readBrief("Expected duration: soon").minutes).toBeNull();
  });
  test("files are named once, a list for none says so, and an empty one or words with a blank are not understood", () => {
    expect(filesIn([" `a.ts` ", "b.ts,", "a.ts", "none", "the page", "<paths>"])).toEqual({ paths: ["a.ts", "b.ts"], notPaths: ["the page", "<paths>"] });
    expect([readBrief("Files: none").files, readBrief("Files: none").notUnderstood.files]).toEqual([[], null]);
    expect(readBrief("Files:").notUnderstood.files).toEqual([]);
    expect(readBrief("Files: lib/pay.ts, the page").notUnderstood.files).toEqual(["the page"]);
  });
  test("a file on a line under the files that a test reads is one of them, and the same line elsewhere is not", () => {
    const pinned = "- lib/own.ts  # (pinned by tests/own.test.ts)";
    expect(readBrief(`Files: lib/pay.ts\n${pinned}\n\n${pinned.replace("own.ts", "late.ts")}`).files).toEqual(["lib/pay.ts", "lib/own.ts"]);
  });
  test("a labelled line that ends the files is no file, though a note on it says a test reads one", () => {
    const pinned = "lib/own.ts  # (pinned by tests/own.test.ts)";
    expect(readBrief(`Files: lib/pay.ts\n- ${pinned}\nReuse: ${pinned}\n- ${pinned.replace("own.ts", "late.ts")}`)).toMatchObject({ files: ["lib/pay.ts", "lib/own.ts"], reuse: pinned });
    expect(readBrief(`Files: lib/pay.ts\n- Note: ${pinned}`).files).toEqual(["lib/pay.ts"]);
  });
  test("an empty part between two commas is no test and no file", () => {
    expect(readBrief("Lands-red: pays, , refunds,\nRed-evidence: record/red.log").failingTests?.names).toEqual(["pays", "refunds"]);
    expect(readBrief("Files: lib/pay.ts, , lib/refund.ts,")).toMatchObject({ files: ["lib/pay.ts", "lib/refund.ts"], notUnderstood: { files: null } });
  });
  test("a task's id that is none is kept as it stands", () => {
    expect([readBrief("Row: T.1!").task, readBrief("Row: T.1!").notUnderstood.task]).toEqual([null, "T.1!"]);
  });
  test("the labels bionic writes itself are found where a section types them, and a label it does not write is not", () => {
    expect(labelsTyped(bodyOf("  Files: lib/pay.ts\nlands-red: pays\nReuse: none\nKind: prototype\nWhat it does: pays\nSee Files: above").lines)).toEqual(["Files", "lands-red"]);
  });
  test("of a name the tasks are those whose id it is or ends with, whichever time it is started", () => {
    const both = planOf(T1, AT1);
    expect(["T1", "b-T1", "b-T1-r2", "bT1", "T1-b", "b-a-T1"].map((name) => briefs.tasksOfName(name, both))).toEqual([[T1], [T1], [T1], [], [], [T1, AT1]]);
  });
  test("an agent is started for the task its brief names, else for the one its name is of, and a prototype for none", () => {
    const silent = readBrief("");
    const started = (more: Partial<Parameters<typeof briefs.taskOfStart>[0]>) => briefs.taskOfStart({ brief: silent, name: "b-T1", plan: PLAN, ...more });
    expect([started({}), started({ brief }), started({ brief, name: "x" }), started({ brief: readBrief("Row: T2"), name: "x" })]).toEqual([T1, T1, T1, T2]);
    for (const more of [{ name: null }, { name: "x" }, { name: "b-a-T1", plan: planOf(T1, AT1) }, { brief: readBrief("Row: T9") }, { brief: readBrief("Row: T.1!") }, { plan: null }, { brief: proto }]) expect([more, started(more)]).toEqual([more, null]);
  });
});

describe("NAMED", () => {
  const PATH = ".bionic/state/runs/wave-1/b-T1/document.md";
  test("the first line that holds anything names the brief, under its label or without, in one pair of marks or none", () => {
    for (const line of [PATH, `Brief: ${PATH}`, `brief file:  \`${PATH}\`  `, `\`${PATH}\``, `/shop/${PATH}`, "Brief: briefs/T1.md"]) {
      expect([line, briefNamedIn({ raw: `\n  \n${line}\nRead it whole.` })]).toEqual([line, line.includes("/shop") ? `/shop/${PATH}` : line.includes("briefs/") ? "briefs/T1.md" : PATH]);
    }
  });
  test("any other first line names none, and a path further down is none", () => {
    for (const text of ["", "Dig the pond.", `Read ${PATH} whole.`, `Dig the pond.\n${PATH}`, `${PATH}\` and`, "record/T1.md", "document.md", "notes/wave-1/b-T1/document.md", `Task: ${PATH}`]) expect([text, briefNamedIn({ raw: text })]).toEqual([text, null]);
  });
});

describe("REUSE", () => {
  test("a search says what was sought, where, and what came of it", () => {
    for (const words of ["searched 'pay' in lib · reused lib/pay.ts", "searched 'a' in b, c · none fits: each is of one page"]) expect([words, briefs.saysWhatWasReused(words)]).toEqual([words, true]);
  });
  test("a form nobody filled in, an empty part or a bare none says nothing", () => {
    for (const words of [
      "", "none", "searched '<pattern>' in <paths> · reused <site>", "searched '' in lib · reused lib/pay.ts", "searched 'pay' in - · reused lib/pay.ts", "searched 'pay' in lib · none fits: none.", "searched 'pay' in lib · none fits: ", "searched 'pay' in lib · none fits", "searched 'pay' in lib - reused lib/pay.ts",
    ]) expect([words, briefs.saysWhatWasReused(words)]).toEqual([words, false]);
  });
});

// ---- whether the work is done

describe("DELIVERY", () => {
  const judged: ToJudge = { brief, startedAt: ago(600), found: { is: "written", at: ago(60) }, saidDone: null, atWork: false, messageWaits: false };
  const of = (more: Partial<ToJudge>): Delivery => deliveryOf({ ...judged, ...more });
  const artifact = "record/T1.md";
  test("an artifact written since the agent started is delivered, and one nobody can date is taken for such", () => {
    expect(of({})).toEqual({ is: "delivered", artifact });
    expect(of({ found: { is: "written", at: null } })).toEqual({ is: "delivered", artifact });
    expect(of({ saidDone: true })).toEqual({ is: "delivered", artifact });
  });
  test("without one the work is owed, with what is wrong, and while the agent works it is not yet owed", () => {
    for (const [more, because] of [
      [{ found: null }, "missing"], [{ found: { is: "missing" } }, "missing"], [{ found: { is: "empty" } }, "empty"], [{ found: { is: "a-link" } }, "a-link"],
      [{ found: { is: "written", at: ago(600) } }, "older-than-the-start"], [{ found: { is: "written", at: ago(601) } }, "older-than-the-start"], [{ saidDone: false }, "not-said"],
    ] as const) {
      expect(of(more)).toEqual({ is: "owed", artifact, because });
      expect(of({ ...more, atWork: true })).toEqual({ is: "at-work", artifact, because });
    }
  });
  test("a path that goes up is no artifact, though a file stands there", () => {
    expect(of({ brief: readBrief("Expected artifact: a/../record/T1.md") })).toEqual({ is: "owed", artifact: "a/../record/T1.md", because: "climbs-out" });
    expect(of({ brief: readBrief("Expected artifact: record/T1..md") }).is).toBe("delivered");
  });
  test("a message that waits for its answer keeps the agent, and a brief that asks for no artifact owes none", () => {
    expect(of({ messageWaits: true })).toEqual({ is: "waits-for-answer" });
    expect(of({ messageWaits: true, found: null }).is).toBe("owed");
    expect(of({ brief: readBrief("Deliverable-waiver: it answers by message"), found: null })).toEqual({ is: "waived", why: "it answers by message" });
  });
  test("of a brief that names neither, the agent's own word decides", () => {
    expect(of({ brief: readBrief(""), found: null })).toEqual({ is: "delivered", artifact: null });
    expect(of({ brief: readBrief(""), found: null, saidDone: false })).toEqual({ is: "owed", artifact: null, because: "not-said" });
  });
});

// ---- what a stop would stop

describe("TARGET", () => {
  const one = joinedEntry();
  const waiting = entry({ agent: null, name: "b-T2" });
  const asked = (agent: string, more: Partial<StopRequest> = {}): StopRequest => ({ at: ago(60), request: idOf("stop-request", "s1"), agent: idOf("agent", agent), listed: true, reason: "done", used: null, ...more });
  const session = sessionWith(OWN, [one, waiting]);
  const of = (target: string | null, more: Partial<Stop> = {}): StopTarget => targetOfStop({ target, session, others: [], shellCommands: new Set(), now: NOW, ...more });

  test("nothing, an id, a name and a name at its session", () => {
    expect([of(null), of("")]).toEqual([{ is: "not-given" }, { is: "not-given" }]);
    for (const target of ["a1", "b-T1", "b-T1@session-11111111", "a1@session-11111111"]) expect([target, of(target)]).toEqual([target, { is: "agent", entry: one }]);
  });
  test("a name whose agent has no id yet, and an address of an agent on no list", () => {
    expect(of("b-T2")).toEqual({ is: "agent-without-id", entry: waiting });
    for (const target of ["a0123abc", "ab-T1-0123456789abcdef"]) expect([target, of(target)]).toEqual([target, { is: "agent-without-id", entry: null }]);
  });
  test("of several agents of one name the joined ones at work count, and an id or a close settles which is meant", () => {
    const two = joinedEntry({ agent: "a2", second: 1 });
    expect(of("b-T1", { session: sessionWith(OWN, [one, two]) })).toEqual({ is: "several-agents", name: "b-T1", agents: [idOf("agent", "a1"), idOf("agent", "a2")] });
    expect(of("a1", { session: sessionWith(OWN, [one, two]) })).toEqual({ is: "agent", entry: one });
    expect(of("b-T1", { session: sessionWith(OWN, [joinedEntry({ closed: true }), two]) })).toEqual({ is: "agent", entry: two });
    expect(of("b-T1", { session: sessionWith(OWN, [one, entry({ agent: null })]) })).toEqual({ is: "agent", entry: one });
  });
  test("an agent another session took from this one is an agent still, and what the other did with it counts", () => {
    const two = joinedEntry({ agent: "a2", second: 1 });
    const ended = takenBy(OTHER, one, { is: "closed", at: ago(20) });
    const others = [sessionWith(OTHER, [ended])];
    expect(of("a1", { others })).toEqual({ is: "agent", entry: ended });
    expect(of("b-T1", { session: sessionWith(OWN, [one, two]), others })).toEqual({ is: "agent", entry: two });
    expect(of("b-T1", { session: sessionWith(OWN, [one, two]), others: [sessionWith(OTHER, [takenBy(OTHER, one)])] }).is).toBe("several-agents");
  });
  test("an address that names no session with such an agent is a wrong one, with those that do", () => {
    const wrong = { is: "wrong-address", name: "b-T1", addresses: ["b-T1@session-11111111"] } as const;
    for (const target of ["b-T1@session-22222222", "b-T1@elsewhere", "b-T1@"]) expect([target, of(target)]).toEqual([target, wrong]);
    expect(of("x@session-22222222", { others: [sessionWith(OTHER, [entry({ name: "b-T1" })])] })).toEqual({ is: "wrong-address", name: "x", addresses: [] });
    expect(of("b-T1@session-22222222", { others: [sessionWith(OTHER, [entry()])] })).toEqual({ is: "agent", entry: one });
  });
  test("a shell command in the background, by the ids reported and by the form of one, and what is neither", () => {
    expect(of("task-7", { shellCommands: new Set(["task-7"]) })).toEqual({ is: "shell-command" });
    expect(of("b1234567x")).toEqual({ is: "shell-command" });
    expect([of("b123"), of("nobody")]).toEqual([{ is: "unknown" }, { is: "unknown" }]);
    // A name of that form that is on the list is an agent's.
    const named = joinedEntry({ name: "b12345678" });
    expect(of("b12345678", { session: sessionWith(OWN, [named]) })).toEqual({ is: "agent", entry: named });
  });
  test("a stop that was asked for goes before all else, for an agent on the list as often as it is made", () => {
    const request = asked("a1");
    const use = { at: ago(30), core: { pid: 7, startedAt: ago(900) }, session: OWN, call: idOf("tool-call", "c9"), agent: idOf("agent", "a1") };
    for (const target of ["a1", "b-T1", "b-T1@session-99999999"]) expect([target, of(target, { session: sessionWith(OWN, [one], [request]) })]).toEqual([target, { is: "asked-for", request }]);
    expect(of("a1", { session: sessionWith(OWN, [one], [{ ...request, used: use }]) }).is).toBe("asked-for");
  });
  test("for an agent on no list a request lets one stop go on, and none where the name is on a list after all", () => {
    const request = asked("lost", { listed: false });
    const use = { at: ago(30), core: { pid: 7, startedAt: ago(900) }, session: OWN, call: idOf("tool-call", "c9"), agent: idOf("agent", "lost") };
    const own = sessionWith(OWN, [], [request]);
    expect(of("lost", { session: own })).toEqual({ is: "asked-for", request });
    expect(of("lost", { session: sessionWith(OWN, [], [{ ...request, used: use }]) })).toEqual({ is: "unknown" });
    expect(of("lost", { session: own, others: [sessionWith(OTHER, [entry({ name: "lost" })])] })).toEqual({ is: "unknown" });
    expect(of("lost", { session: sessionWith(OWN, [joinedEntry({ name: "lost" })], [request]) }).is).toBe("agent");
  });
  test("a request stands for half an hour, and one written a minute ahead of this clock counts", () => {
    for (const [seconds, is] of [[1800, "asked-for"], [1801, "agent"], [-60, "asked-for"], [-61, "agent"]] as const) {
      expect([seconds, of("a1", { session: sessionWith(OWN, [one], [asked("a1", { at: ago(seconds) })]) }).is]).toEqual([seconds, is]);
    }
  });
});

// ---- the rules on a brief

describe("before an agent starts", () => {
  rule(briefs.noStartWhereNothingCanBeWritten, wordings["no-start-where-nothing-can-be-written"],
    [
      ["a start before the project was looked at", { probe: null }, { probed: false, cannotWrite: [] }, ["readiness"]],
      ["one where bionic's folder cannot be written", { probe: { canWrite: { project: true, stateFolder: false } } }, { probed: true, cannotWrite: ["state-folder"] }, ["bionic's folder of the project"]],
      ["one where neither can", { probe: { canWrite: { project: false, stateFolder: false } } }, { probed: true, cannotWrite: ["project", "state-folder"] }, ["the project's folder and bionic's folder of the project"]],
    ], [["one where both can", { probe: { canWrite: { project: true, stateFolder: true } } }]]);
  rule(briefs.noStartWithoutArtifact, wordings["no-start-without-artifact"],
    [["a brief that names no artifact", { brief: readBrief("Row: T1") }, { task: "T1" }, ["T1", "Expected artifact:", "Deliverable-waiver:"]], ["one of no task either", { brief: readBrief("") }, { task: "" }, ["Expected artifact:"]]],
    [["one that names it", { brief }], ["one that says why there is none", { brief: readBrief("Deliverable-waiver: it answers by message") }]]);
  const place = { brief, leadsTo: "/shop/record/T1.md", project: "/shop", isInProject: true };
  rule(briefs.noStartWithArtifactOutside, wordings["no-start-with-artifact-outside"],
    [
      ["an artifact elsewhere", { ...place, leadsTo: "/tmp/T1.md", isInProject: false }, { artifact: "record/T1.md", leadsTo: "/tmp/T1.md", project: "/shop" }, ["record/T1.md", "/tmp/T1.md", "/shop"]],
    ], [["one in the project", place], ["one in it that was reached under another name", { ...place, leadsTo: "/SHOP/record/T1.md" }], ["a brief with none", { ...place, brief: readBrief("Deliverable-waiver: by message"), leadsTo: null, isInProject: false }]]);
  rule(briefs.noStartWithoutDuration, wordings["no-start-without-duration"],
    [["a brief with no time", { brief: readBrief("Row: T1") }, { stated: "" }, ["Expected duration:"]], ["one whose time cannot be read", { brief: readBrief("Expected duration: soon") }, { stated: "soon" }, ["soon", "1h 30m"]]],
    [["one with a time", { brief }]]);
  rule(briefs.noStartWithFilesNotUnderstood, wordings["no-start-with-files-not-understood"],
    [["words among the files", { brief: readBrief("Files: lib/pay.ts, the page") }, { notPaths: ["the page"] }, ["the page", "Files:"]], ["an empty list", { brief: readBrief("Files:") }, { notPaths: [] }, ["none"]]],
    [["paths", { brief }], ["a list for none", { brief: readBrief("Files: none") }], ["a brief without the label", { brief: readBrief("") }]]);
  rule(briefs.noAddedFilesNotUnderstood, wordings["no-added-files-not-understood"],
    [["words among the files an agent is to be given", { notPaths: ["the page"] }, { notPaths: ["the page"] }, ["the page"]]], [["paths", { notPaths: [] }]]);

  const named = { brief, name: "b-T1", plan: PLAN };
  const silent = readBrief("");
  rule(briefs.noStartForUnknownTask, wordings["no-start-for-unknown-task"],
    [["a brief for no task of the plan", { brief, plan: planOf(T2) }, { task: "T1", tasks: ["T2"] }, ["T1", "T2"]], ["one whose task is no id, in a plan with no task", { brief: readBrief("Row: T.1!"), plan }, { task: "T.1!", tasks: [] }, ["T.1!", "no task"]]],
    [["one for a task of it", { brief, plan: PLAN }], ["one that names none", { brief: silent, plan: PLAN }], ["a session that works on no plan", { brief, plan: null }], ["a prototype", { brief: { ...proto, task: T1 }, plan }]]);
  rule(briefs.noBriefForUnknownTask, wordings["no-brief-for-unknown-task"],
    [["a brief for no task of the plan", { task: "T3", plan: PLAN }, { task: "T3", tasks: ["T1", "T2"] }, ["T3", "T1, T2"]], ["one from a plan with no task", { task: "T1", plan }, { task: "T1", tasks: [] }, ["no task"]]], [["one for a task of it", { task: "T1", plan: PLAN }]]);
  const several = planOf(T1, AT1);
  rule(briefs.noStartUnderNameOfSeveralTasks, wordings["no-start-under-name-of-several-tasks"],
    [["a name that fits two tasks, where the brief names neither", { brief: silent, name: "b-a-T1", plan: several }, { name: "b-a-T1", tasks: ["T1", "a-T1"] }, ["b-a-T1", "T1, a-T1", "Row:"]]],
    [["one where the brief names one of them", { brief, name: "b-a-T1", plan: several }], ["a name that fits one", { brief: silent, name: "b-T1", plan: several }], ["an agent with no name", { brief: silent, name: null, plan: several }], ["a session on no plan", { brief: silent, name: "b-a-T1", plan: null }], ["a prototype", { brief: proto, name: "b-a-T1", plan: several }]]);
  rule(briefs.noStartUnderNameOfAnotherTask, wordings["no-start-under-name-of-another-task"],
    [["a name of one task and a brief of another", { ...named, name: "b-T2" }, { name: "b-T2", task: "T1", ofName: ["T2"] }, ["b-T2", "T1", "T2"]]],
    [["both of one task", named], ["a name of no task", { ...named, name: "reader" }], ["an agent with no name", { ...named, name: null }], ["a brief that names none", { ...named, brief: silent }], ["a task the plan does not have", { ...named, name: "b-T2", plan: planOf(T2) }], ["a session on no plan", { ...named, plan: null }], ["a prototype", { ...named, name: "b-T2", brief: { ...proto, task: T1 } }]]);
  rule(briefs.noBriefUnderNameNotOfItsTask, wordings["no-brief-under-name-not-of-its-task"],
    [["a brief under a name of another task", { name: "b-T2", task: T1, plan: PLAN }, { name: "b-T2", task: "T1", ofName: ["T2"] }, ["b-T2", "-T1"]], ["one under a name of none", { name: "reader", task: T1, plan: PLAN }, { name: "reader", task: "T1", ofName: [] }, ["reader"]]],
    [["one under a name of its own", { name: "b-T1", task: T1, plan: PLAN }], ["one for an agent that is started again", { name: "b-T1-r2", task: T1, plan: PLAN }]]);

  const digest = digestOf("a brief");
  const start = { task: T1, name: "b-T1", isPrototype: false, named: "briefs/T1.md", made: { task: T1, name: "b-T1", digest }, found: digest };
  const noTaskOf = { ...start, task: null, name: "reader", named: null, made: null, found: null };
  rule(briefs.noStartWithoutItsBrief, wordings["no-start-without-its-brief"],
    [
      ["a start for a task that names no brief", { ...start, named: null, made: null, found: null }, { task: "T1", named: "", why: "names-none" }, ["T1", "first line"]],
      ["one with a file bionic did not make", { ...start, made: null }, { task: "T1", named: "briefs/T1.md", why: "not-made-by-bionic" }, ["briefs/T1.md", "bionic did not make"]],
      ["one with a brief that is gone", { ...start, found: null }, { task: "T1", named: "briefs/T1.md", why: "gone" }, ["briefs/T1.md", "gone"]],
      ["one for no task that names such a file", { ...start, task: null, made: null }, { task: "", named: "briefs/T1.md", why: "not-made-by-bionic" }, ["briefs/T1.md"]],
    ], [["one with its brief", start], ["one for no task that names none", noTaskOf], ["a prototype", { ...start, isPrototype: true, named: null, made: null, found: null }]]);
  const other = digestOf("another");
  rule(briefs.noStartWithChangedBrief, wordings["no-start-with-changed-brief"],
    [["a brief that was changed since", { ...start, found: other }, { named: "briefs/T1.md" }, ["briefs/T1.md"]]],
    [["one as it was made", start], ["one that is gone, which another rule answers", { ...start, found: null }], ["a start that names none", noTaskOf], ["a prototype", { ...start, isPrototype: true, found: other }]]);
  const anothers = { named: "briefs/T1.md", madeFor: "b-T1", ofTask: "T1" };
  rule(briefs.noStartWithBriefOfAnother, wordings["no-start-with-brief-of-another"],
    [
      ["a brief made under another name", { ...start, name: "c-T1" }, { ...anothers, name: "c-T1", task: "T1" }, ["briefs/T1.md", "b-T1", "c-T1"]],
      ["one made for another task", { ...start, task: T2 }, { ...anothers, name: "b-T1", task: "T2" }, ["T1", "T2"]],
      ["one for an agent with no name", { ...start, name: null }, { ...anothers, name: "", task: "T1" }, ["no name"]],
      ["one that names no task", { ...start, made: { ...start.made, task: null } }, { ...anothers, ofTask: "", name: "b-T1", task: "T1" }, ["no task", "T1"]],
    ], [["its own", start], ["its own, under a name that is of no one task", { ...start, task: null }], ["a changed one, which another rule answers", { ...start, name: "c-T1", found: other }], ["a start that names none", noTaskOf], ["a prototype", { ...start, isPrototype: true, name: "p1" }]]);

  const reuse = "searched 'pay' in lib · reused lib/pay.ts";
  const building = { task: T1, kind: "build", brief } as const;
  rule(briefs.noStartWithoutSearchForReuse, wordings["no-start-without-search-for-reuse"],
    [["a task that builds and names no search", building, { task: "T1", stated: "" }, ["T1", "searched '"]], ["one whose search says nothing", { ...building, kind: "correction", brief: { ...brief, reuse: "none" } }, { task: "T1", stated: "none" }, ["none"]], ["a test's", { ...building, kind: "test" }, { task: "T1", stated: "" }, ["T1"]]],
    [["one that says what was sought", { ...building, brief: { ...brief, reuse } }], ["a task that builds nothing", { ...building, kind: "review" }], ["a start for no task", { ...building, task: null, kind: null }]]);

  rule(briefs.noPrototypeForTask, wordings["no-prototype-for-task"],
    [["a prototype for a task", { brief: { ...proto, task: T1 } }, { task: "T1" }, ["T1", "Row:"]]], [["one for none", { brief: proto }], ["other work for a task", { brief }]]);
  const tree = { brief: proto, name: "p1", worktree: { agentName: "p1" } };
  const notItsOwn = { given: ".worktrees/p1", name: "p1", madeFor: "", isWorktree: true };
  rule(briefs.noPrototypeWithoutItsWorktree, wordings["no-prototype-without-its-worktree"],
    [
      ["a prototype in another's worktree", { ...tree, worktree: { agentName: "b-T1" } }, { ...notItsOwn, madeFor: "b-T1" }, [".worktrees/p1", "b-T1"]],
      ["one in a worktree made for no agent", { ...tree, worktree: { agentName: null } }, notItsOwn, ["no agent"]],
      ["one in what is no worktree", { ...tree, worktree: null }, { ...notItsOwn, isWorktree: false }, ["no worktree"]],
      ["one with no name", { ...tree, name: null, worktree: { agentName: null } }, { ...notItsOwn, name: "" }, [".worktrees/p1"]],
    ], [["one in its own", tree], ["one that names no worktree", { ...tree, brief: { ...proto, worktree: null }, worktree: null }], ["other work", { ...tree, brief, worktree: null }]]);
  const inRecord = { path: "record/p.md", isInItsPlaces: true, isTracked: false };
  const inTree = { path: ".worktrees/p1/a.ts", isInItsPlaces: true, isTracked: false };
  const ships = { brief: proto, files: [inRecord, inTree] };
  rule(briefs.noPrototypeWriteWhereItShips, wordings["no-prototype-write-where-it-ships"],
    [
      ["a prototype that writes a tracked file, wherever it stands", { ...ships, files: [{ ...inRecord, isTracked: true }] }, { tracked: ["record/p.md"], outside: [] }, ["record/p.md", "git tracks"]],
      ["one that writes elsewhere", { ...ships, files: [inTree, { path: "lib/pay.ts", isInItsPlaces: false, isTracked: false }] }, { tracked: [], outside: ["lib/pay.ts"] }, ["lib/pay.ts"]],
      ["one that does both, each file named once", { ...ships, files: [{ path: "lib/pay.ts", isInItsPlaces: false, isTracked: true }, { path: "new.ts", isInItsPlaces: false, isTracked: false }] }, { tracked: ["lib/pay.ts"], outside: ["new.ts"] }, ["lib/pay.ts", "new.ts"]],
    ], [["one that writes records and files of its worktree", ships], ["other work", { ...ships, brief, files: [{ ...inRecord, isTracked: true }] }]]);
});

describe("making a brief", () => {
  rule(briefs.noBriefOverAnotherDocument, wordings["no-brief-over-another-document"],
    [["a brief over what was not made as it", { path: "briefs/T1.md", standing: "another" }, { path: "briefs/T1.md" }, ["briefs/T1.md"]]],
    [["one where nothing stands", { path: "briefs/T1.md", standing: "nothing" }], ["the same brief made again", { path: "briefs/T1.md", standing: "this-brief" }]]);
  const section = { task: T1, section: "Pays.", approved: { section: "Pays." } };
  rule(briefs.noBriefFromChangedSection, wordings["no-brief-from-changed-section"],
    [["a section that was changed since it was approved", { ...section, section: "Refunds." }, { task: "T1" }, ["T1"]], ["one that was written since", { ...section, approved: { section: null } }, { task: "T1" }, ["T1"]], ["one that was taken out since", { ...section, section: null }, { task: "T1" }, ["T1"]]],
    [["one as it was approved", section], ["a plan that was never approved", { ...section, approved: null }], ["a task that had none and has none", { ...section, section: null, approved: { section: null } }]]);
  rule(briefs.noLabelInTaskSection, wordings["no-label-in-task-section"],
    [["a section that types a label of the brief", { task: T1, section: "Pays.\nFiles: lib/pay.ts\nCadence: 5 min" }, { task: "T1", labels: ["Files", "Cadence"] }, ["T1", "Files, Cadence"]]],
    [["one that types none", { task: T1, section: "Pays.\nReuse: none" }], ["a task with no section", { task: T1, section: null }]]);
  const tools = new Set(["task_land", "task_start"]);
  rule(briefs.noBriefNamingUnknownTool, wordings["no-brief-naming-unknown-tool"],
    [["a brief that names tools bionic does not have, each once", { task: T1, named: ["task_land", "task_fly", "task_fly"], tools }, { task: "T1", tools: ["task_fly"] }, ["T1", "task_fly"]]], [["one that names those it has", { task: T1, named: ["task_land"], tools }], ["one that names none", { task: T1, named: [], tools }]]);
});

describe("the end of an agent's turn", () => {
  const owed: Delivery = { is: "owed", artifact: "record/T1.md", because: "missing" };
  const end = { entry: entry(), heldBefore: false };
  const ended = (because: NotDelivered, words: readonly string[]) =>
    [`an agent whose artifact is ${because}`, { ...end, delivery: { ...owed, because } }, { artifact: "record/T1.md", because }, words] as const;
  rule(briefs.noTurnEndBeforeDelivery, wordings["no-turn-end-before-delivery"],
    [
      ended("missing", ["record/T1.md is not there"]), ended("empty", ["record/T1.md is empty"]), ended("a-link", ["record/T1.md is a link"]), ended("older-than-the-start", ["record/T1.md is from before this agent started"]), ended("climbs-out", ["record/T1.md, goes up"]), ended("not-said", ["report"]),
      ["an agent with no artifact that did not say it is done", { ...end, delivery: { is: "owed", artifact: null, because: "not-said" } }, { artifact: "", because: "not-said" }, ["report"]],
    ],
    [["one that was held for it once", { ...end, heldBefore: true, delivery: owed }], ["one whose entry is closed", { ...end, entry: entry({ closed: true }), delivery: owed }], ["one at work", { ...end, delivery: { ...owed, is: "at-work" } }], ["one that has delivered", { ...end, delivery: { is: "delivered", artifact: "record/T1.md" } }]]);
  const changes = { ...end, brief, changed: ["lib/pay.ts"] };
  rule(briefs.noTurnEndWithUndeclaredFiles, wordings["no-turn-end-with-undeclared-files"],
    [
      ["a branch that changes a file the agent was not given", { ...changes, changed: ["lib/pay.ts", "lib/refund.ts"] }, { files: ["lib/refund.ts"] }, ["lib/refund.ts"]],
      ["one whose name only begins like a folder that was given", { ...changes, brief: readBrief("Files: lib/"), changed: ["lib-2/a.ts", "lib"] }, { files: ["lib-2/a.ts"] }, ["lib-2/a.ts"]],
    ],
    [["its own files", changes], ["a file that was added for it", { ...changes, entry: entry({ files: ["lib/refund.ts"] }), changed: ["lib/refund.ts"] }], ["what is in a folder it was given", { ...changes, brief: readBrief("Files: ./lib/"), changed: ["lib/a/b.ts"] }],
      ["an agent that was held once", { ...changes, heldBefore: true, changed: ["x"] }], ["a brief that names no file", { ...changes, brief: readBrief(""), changed: ["x"] }], ["a branch git could not be asked about", { ...changes, changed: null }]]);
});

// ---- the rules on a stop

describe("a stop", () => {
  const one = joinedEntry();
  const agent: StopTarget = { is: "agent", entry: one };
  const unknown: StopTarget = { is: "unknown" };
  rule(stops.noStopWithoutTarget, wordings["no-stop-without-target"],
    [["a stop of nothing", { target: null, found: { is: "not-given" } }, { target: "" }, ["names nothing"]]], [["a stop of an agent", { target: "a1", found: agent }], ["of what is unknown, which another rule answers", { target: "x", found: unknown }]]);
  rule(stops.noStopOfUnknownTarget, wordings["no-stop-of-unknown-target"],
    [["a stop of what nobody knows", { target: "x", found: unknown }, { target: "x" }, ["x"]]], [["of an agent", { target: "a1", found: agent }], ["of a shell command", { target: "b1234567x", found: { is: "shell-command" } }], ["one that was asked for", { target: "x", found: { is: "asked-for", request: { at: NOW, request: idOf("stop-request", "s1"), agent: idOf("agent", "x"), listed: false, reason: "done", used: null } } }]]);
  rule(stops.noStopOfSeveralAgents, wordings["no-stop-of-several-agents"],
    [["a name two agents at work have", { target: "b-T1", found: { is: "several-agents", name: "b-T1", agents: [idOf("agent", "a1"), idOf("agent", "a2")] } }, { name: "b-T1", agents: ["a1", "a2"] }, ["b-T1", "a1, a2"]]], [["one agent", { target: "b-T1", found: agent }]]);
  const wrong = { is: "wrong-address", name: "b-T1", addresses: ["b-T1@session-11111111"] } as const;
  rule(stops.noStopAtWrongAddress, wordings["no-stop-at-wrong-address"],
    [["an address of another session", { target: "b-T1@x", found: wrong }, { target: "b-T1@x", name: "b-T1", addresses: wrong.addresses }, ["b-T1@x", "b-T1@session-11111111"]], ["one where no session has the name", { target: "x@y", found: { ...wrong, name: "x", addresses: [] } }, { target: "x@y", name: "x", addresses: [] }, ["No session"]]],
    [["the right one", { target: "b-T1@session-11111111", found: agent }]]);
  const noId = { target: "b-T1", found: { is: "agent-without-id", entry: entry({ agent: null }) }, delivery: null } as const;
  rule(stops.noStopOfAgentWithoutId, wordings["no-stop-of-agent-without-id"],
    [["an agent whose id is not known", noId, { target: "b-T1" }, ["b-T1"]], ["one that is on no list", { ...noId, found: { is: "agent-without-id", entry: null } }, { target: "b-T1" }, ["b-T1"]], ["one that says it is done and has nothing to show", { ...noId, delivery: { is: "delivered", artifact: null } }, { target: "b-T1" }, ["b-T1"]], ["one that owes its artifact", { ...noId, delivery: { is: "owed", artifact: "a", because: "missing" } }, { target: "b-T1" }, ["b-T1"]]],
    [["one whose entry is closed", { ...noId, found: { is: "agent-without-id", entry: entry({ agent: null, closed: true }) } }], ["one that has delivered", { ...noId, delivery: { is: "delivered", artifact: "record/T1.md" } }], ["one that owes no artifact", { ...noId, delivery: { is: "waived", why: "by message" } }], ["one whose id is known", { ...noId, found: agent }]]);
  rule(stops.noStopWithoutUseOfItsRequest, wordings["no-stop-without-use-of-its-request"],
    [["a stop whose request could not be used up", { target: "lost", kept: { gave: "failed", why: "no space left" } }, { target: "lost", why: "no space left" }, ["lost", "no space left"]], ["one whose request another stop used", { target: "lost", kept: { gave: "name-taken" } }, { target: "lost", why: "name-taken" }, ["lost"]]],
    [["one whose request was used for it", { target: "lost", kept: { gave: "done" } }]]);

  rule(stops.noObservationWithoutId, wordings["no-observation-without-id"],
    [["an agent whose id is not known", { given: "b-T1", entry: entry({ agent: null }) }, { agent: "b-T1" }, ["b-T1"]], ["one that is on no list", { given: "x", entry: null }, { agent: "x" }, ["x"]]], [["one that is joined, closed or not", { given: "a1", entry: entry({ closed: true }) }]]);
  const unlisted = { given: "lost", session: sessionWith(OWN, [one]), others: [sessionWith(OTHER, [entry({ name: "far", agent: "a7" })])] };
  rule(stops.noUnlistedStopOfListedAgent, wordings["no-unlisted-stop-of-listed-agent"],
    [
      ["an agent of this session's list", { ...unlisted, given: "b-T1" }, { agent: "b-T1", sessions: [OWN], ofThisSession: true }, ["b-T1", "this session"]], ["one by its id", { ...unlisted, given: "a1" }, { agent: "a1", sessions: [OWN], ofThisSession: true }, ["a1"]],
      ["one of another session's", { ...unlisted, given: "far" }, { agent: "far", sessions: [OTHER], ofThisSession: false }, ["far", OTHER, "take it over"]],
      ["one another session took from this one, which is that session's to stop", { ...unlisted, given: "a1", others: [sessionWith(OTHER, [takenBy(OTHER, one)])] }, { agent: "a1", sessions: [OTHER], ofThisSession: false }, ["a1", OTHER, "take it over"]],
      ["one this session took from another, by its name", { ...unlisted, given: "b-T1", session: sessionWith(OWN, [takenBy(OWN, one)]), others: [sessionWith(OTHER, [one])] }, { agent: "b-T1", sessions: [OWN], ofThisSession: true }, ["this session"]],
      ["a name two agents of one session and one of another have", { ...unlisted, given: "far", others: [sessionWith(OTHER, [entry({ name: "far", agent: "a6" }), entry({ name: "far", agent: "a7" })]), sessionWith(THIRD, [entry({ name: "far", agent: "a8" })])] }, { agent: "far", sessions: [OTHER, THIRD], ofThisSession: false }, [OTHER, THIRD]],
    ], [["one on no list", unlisted]]);
  rule(stops.noUnlistedStopUnseen, wordings["no-unlisted-stop-unseen"],
    [["a stop of an agent nobody can see", { given: "lost", running: "unknown" }, { agent: "lost" }, ["lost", "list"]]], [["of one that runs", { given: "lost", running: "alive" }], ["of one that does not, which another rule answers", { given: "lost", running: "dead" }]]);
  rule(stops.noUnlistedStopOfAbsentAgent, wordings["no-unlisted-stop-of-absent-agent"],
    [["a stop of what does not run", { given: "lost", running: "dead" }, { agent: "lost" }, ["lost"]]], [["of one that runs", { given: "lost", running: "alive" }], ["of one nobody can see, which another rule answers", { given: "lost", running: "unknown" }]]);

  const gone = { given: "a1", hasLanded: false, wasStopped: false, running: "dead" } as const;
  rule(stops.noStopConfirmedUnseen, wordings["no-stop-confirmed-unseen"],
    [["that an agent is gone where nobody can see it", { ...gone, running: "unknown" }, { agent: "a1" }, ["a1"]]],
    [["one that runs no more", gone], ["one whose stop was reported", { ...gone, running: "unknown", wasStopped: true }], ["one whose work has landed", { ...gone, running: "unknown", hasLanded: true }], ["one that runs, which another rule answers", { ...gone, running: "alive" }]]);
  rule(stops.noStopConfirmedWhileRunning, wordings["no-stop-confirmed-while-running"],
    [["that an agent is gone that runs", { ...gone, running: "alive" }, { agent: "a1" }, ["a1", "Stop it"]]],
    [["one that runs no more", gone], ["one whose stop was reported", { ...gone, running: "alive", wasStopped: true }], ["one whose work has landed", { ...gone, running: "alive", hasLanded: true }]]);
  const process = { given: "a1", hasLanded: false, delivery: { is: "at-work", artifact: "record/T1.md", because: "missing" }, process: { words: "bun run check", is: "alive" } } as const;
  rule(stops.noStopConfirmedWithItsProcess, wordings["no-stop-confirmed-with-its-process"],
    [["that an agent is gone whose process lives", process, { agent: "a1", process: "bun run check" }, ["a1", "bun run check"]]],
    [["one whose process is gone", { ...process, process: { ...process.process, is: "dead" } }], ["one that named none", { ...process, process: null }], ["one that has delivered", { ...process, delivery: { is: "delivered", artifact: "record/T1.md" } }], ["one whose work has landed", { ...process, hasLanded: true }]]);
});

describe("done-agents-stand-down", () => {
  const { name, says, decide } = stops.doneAgentsStandDown;
  tried.add(name);
  const delivered: Delivery = { is: "delivered", artifact: "record/T1.md" };
  const done = { entry: entry(), delivery: delivered, hasLanded: false };
  const reader = entry({ role: "bionic:critic" });
  test("an agent may be stopped once nothing of its work can be lost", () => {
    expect(says).toBe("nothing");
    for (const [input, because] of [
      [{ ...done, entry: entry({ closed: true }), delivery: { is: "owed", artifact: null, because: "not-said" } }, "closed"], [{ ...done, hasLanded: true }, "landed"], [{ ...done, delivery: { is: "waived", why: "by message" } }, "waived"], [{ ...done, entry: reader }, "read"],
    ] as const) expect(decide(input)).toEqual({ may: "stop", because });
  });
  test("it stays while a message waits for its answer, before all else, and while its work is owed, under way or only on its branch", () => {
    for (const [input, because] of [
      [{ entry: entry({ closed: true }), delivery: { is: "waits-for-answer" }, hasLanded: true }, "waits-for-answer"], [{ ...done, delivery: { is: "at-work", artifact: null, because: "missing" } }, "at-work"], [{ ...done, entry: reader, delivery: { is: "owed", artifact: null, because: "missing" } }, "owed"],
      [done, "not-landed"], [{ ...done, entry: reader, delivery: { is: "delivered", artifact: null } }, "no-artifact"],
    ] as const) expect(decide(input)).toEqual({ may: "stay", because });
  });
});

// ---- the rules on a worktree

describe("making a worktree", () => {
  const A = idOf("commit", "a".repeat(40));
  rule(worktrees.noWorktreeBeforeBrief, wordings["no-worktree-before-brief"],
    [["a worktree for a task whose brief is not made", { task: T1, name: "b-T1", hasBrief: false }, { task: "T1", name: "b-T1" }, ["T1", "b-T1"]]], [["one whose brief is", { task: T1, name: "b-T1", hasBrief: true }], ["one for no task", { task: null, name: "p1", hasBrief: false }]]);
  rule(worktrees.noWorktreeForIntegration, wordings["no-worktree-for-integration"],
    [["a worktree for a task that integrates", { task: T1, kind: "integrate" }, { task: "T1" }, ["T1"]]], [["one for a task that builds", { task: T1, kind: "build" }], ["one for no task", { task: null, kind: null }]]);
  rule(worktrees.noWorktreeFromUnknownCommit, wordings["no-worktree-from-unknown-commit"],
    [["a beginning that is no commit", { base: "main-2", commit: null }, { base: "main-2" }, ["main-2"]]], [["one that is", { base: "main", commit: A }]]);
  rule(worktrees.noWorktreeOnUnfitBranchName, wordings["no-worktree-on-unfit-branch-name"],
    [["a name git does not take", { branch: "a..b", isTaken: false }, { branch: "a..b" }, ["a..b"]]], [["one it takes", { branch: "wt/T1", isTaken: true }]]);
  rule(worktrees.noWorktreeOnExistingBranch, wordings["no-worktree-on-existing-branch"],
    [["a branch that stands", { branch: "wt/T1", standing: { head: A, subject: "Refunds are paid" } }, { branch: "wt/T1", head: A, subject: "Refunds are paid" }, ["wt/T1", A, "Refunds are paid"]]], [["a new one", { branch: "wt/T1", standing: null }]]);
  rule(worktrees.noWorktreeWithoutRoom, wordings["no-worktree-without-room"],
    [["a disk with less room than the largest takes", { freeKb: 2047, largestKb: 2048 }, { freeKb: 2047, neededKb: 2048 }, ["2047", "2048"]]], [["one with as much", { freeKb: 2048, largestKb: 2048 }], ["one nobody could read", { freeKb: null, largestKb: 2048 }], ["one where no other could be measured", { freeKb: 1, largestKb: null }]]);
  rule(worktrees.noWorktreeOverWhatStands, wordings["no-worktree-over-what-stands"],
    [["a path where something stands", { path: "/shop/.worktrees/T1", isTaken: true }, { path: "/shop/.worktrees/T1" }, ["/shop/.worktrees/T1"]]], [["one where nothing does", { path: "/shop/.worktrees/T1", isTaken: false }]]);
});

describe("whose a worktree is", () => {
  const own = idOf("worktree", "T1");
  const theirs = { id: idOf("worktree", "T2"), path: "/shop/.worktrees/T2", agentName: "b-T2" };
  const mine = { id: own, path: "/shop/.worktrees/T1", agentName: "b-T1" };
  const A1: AgentId = idOf("agent", "a1");
  const written = { agent: A1, agentType: "bionic:implementor", entry: joinedEntry({ worktree: "T1" }), worktree: mine };
  const facts = { agent: "a1", worktree: theirs.path, of: "b-T2" };
  for (const [one, word, what] of [
    [worktrees.noWriteInAnothersWorktree, wordings["no-write-in-anothers-worktree"], "a write"],
    [worktrees.noCommandInAnothersWorktree, wordings["no-command-in-anothers-worktree"], "a commit, or a write by a command,"],
  ] as const) {
    rule(one, word, [
      [`${what} in the worktree of another`, { ...written, worktree: theirs }, facts, [theirs.path, "b-T2"]],
      [`${what} in one that is given to no agent`, { ...written, worktree: { ...theirs, agentName: null } }, { ...facts, of: "" }, [theirs.path, "no agent"]],
      [`${what} in its own once that was given to another`, { ...written, worktree: { ...mine, agentName: "b-T1-r2" } }, { ...facts, worktree: mine.path, of: "b-T1-r2" }, ["b-T1-r2"]],
      [`${what} by an agent that has none`, { ...written, entry: joinedEntry(), worktree: theirs }, facts, ["b-T2"]],
    ], [
      ["one in its own", written], ["one in its own whose record names no agent", { ...written, worktree: { ...mine, agentName: null } }], ["one outside every worktree", { ...written, worktree: null }],
      ["the main thread's", { ...written, agent: null, worktree: theirs }], ["one by an agent of no role of bionic's", { ...written, agentType: "general-purpose", worktree: theirs }], ["one by a reader, which another rule answers", { ...written, agentType: "bionic:critic", worktree: theirs }],
      ["one by an agent with no entry, which another rule answers", { ...written, entry: null, worktree: theirs }],
    ]);
  }
  rule(worktrees.noChangeToWhatIsNoWorktree, wordings["no-change-to-what-is-no-worktree"],
    [["a change to what is not there", { given: "x", found: "nothing" }, { given: "x", found: "nothing" }, ["x", "nothing stands"]], ["one to another folder, the main checkout among them", { given: "/shop", found: "no-worktree" }, { given: "/shop", found: "no-worktree" }, ["/shop", "no worktree"]]], [["one to a worktree", { given: "T1", found: "worktree" }]]);
  const [RUN, OTHER] = [idOf("run", "pay"), idOf("run", "refunds")];
  rule(worktrees.noChangeToWorktreeOfAnotherRun, wordings["no-change-to-worktree-of-another-run"],
    [
      ["a change to one that was made for another run", { worktree: "/shop/.worktrees/T1", madeFor: OTHER, run: RUN }, { worktree: "/shop/.worktrees/T1", madeFor: "refunds", run: "pay" }, ["/shop/.worktrees/T1", "was made for the run refunds", "belongs to the run pay", "the session that directs refunds"]],
      ["one to a worktree that was made by hand", { worktree: "/my shop/T1", madeFor: null, run: RUN }, { worktree: "/my shop/T1", madeFor: "", run: "pay" }, ["bionic did not make", "whose work", "git worktree remove '/my shop/T1'"]],
    ],
    [["one to a worktree of the run", { worktree: "/shop/.worktrees/T1", madeFor: RUN, run: RUN }]]);
});

describe("removing and landing a worktree", () => {
  const A = idOf("commit", "a".repeat(40));
  const B = idOf("commit", "b".repeat(40));
  rule(worktrees.noRemovalWithUncommittedWork, wordings["no-removal-with-uncommitted-work"],
    [["a worktree with changes in no commit", { worktree: "T1", changed: ["lib/pay.ts"] }, { worktree: "T1", changed: ["lib/pay.ts"] }, ["T1", "lib/pay.ts"]]], [["one with none", { worktree: "T1", changed: [] }]]);
  rule(worktrees.noRemovalBeforeLanding, wordings["no-removal-before-landing"],
    [["a worktree with commits that did not land", { worktree: "T1", head: A, landed: B, isInLanded: false }, { worktree: "T1", head: A, landed: B }, ["T1", A, B]]], [["one whose head landed", { worktree: "T1", head: A, landed: B, isInLanded: true }]]);
  const landing = { branch: "wt/T1", onto: "wave/01", brought: [{ path: "lib/pay.ts", how: "added", commit: A }] } as const;
  const state = { branch: "wt/T1", onto: "wave/01", path: ".bionic/tmp/x", commit: A };
  rule(worktrees.noLandingWithStateFolder, wordings["no-landing-with-state-folder"],
    [
      ["a file the branch adds in bionic's folder", { ...landing, brought: [...landing.brought, { path: ".bionic/tmp/x", how: "added", commit: A }] }, state, [".bionic/tmp/x", A, "wt/T1", "wave/01"]],
      ["one in the folder written in other letters", { ...landing, brought: [{ path: ".Bionic/x", how: "added", commit: null }] }, { ...state, path: ".Bionic/x", commit: "" }, [".Bionic/x"]],
      ["the folder itself made another kind of thing, before any file in it", { ...landing, brought: [{ path: ".bionic/tmp/x", how: "added", commit: A }, { path: ".bionic", how: "another-kind", commit: B }] }, { ...state, path: ".bionic", commit: B }, [B]],
    ],
    [["a branch that adds its own files", landing], ["a folder of that name further down", { ...landing, brought: [{ path: "docs/.bionic/x", how: "added", commit: A }] }], ["a name that only begins like it", { ...landing, brought: [{ path: ".bionic-notes/x", how: "added", commit: A }] }],
      ["another entry at the top made another kind of thing", { ...landing, brought: [{ path: "lib", how: "another-kind", commit: A }] }], ["a branch that brings nothing", { ...landing, brought: [] }]]);
});

// ---- the whole

/** Which refusals the principal's yes opens. Every other one of this part stays. */
const OPENED = [
  "no-brief-under-name-not-of-its-task", "no-brief-over-another-document", "no-brief-from-changed-section", "no-label-in-task-section", "no-brief-naming-unknown-tool",
  "no-worktree-before-brief", "no-worktree-for-integration", "no-worktree-without-room",
];
const ofThisPart = [...briefs.briefRules, ...stops.stopRules, ...worktrees.worktreeRules];

test("every rule of this part has its cases here, and stands in the module's list", () => {
  const names: readonly string[] = ofThisPart.map(({ name }) => name);
  expect([...tried].toSorted()).toEqual(names.toSorted());
  const ofModule: readonly string[] = rules.map(({ name }) => name);
  for (const name of names) expect(ofModule).toContain(name);
});
test("the principal's yes opens the refusals that are named here and no other", () => {
  const opened: readonly string[] = ofThisPart.flatMap((one) => ("override" in one && one.override === "allowed" ? [one.name] : []));
  expect(opened.toSorted()).toEqual(OPENED.toSorted());
  // The room on a disk differs at the next try, and the yes was given for the same action.
  expect(worktrees.noWorktreeWithoutRoom.measuredAfresh).toEqual(["freeKb", "neededKb"]);
});
test("a sentence on every rule says what is so, and every wording begins with bionic's name", () => {
  for (const { name, decides } of ofThisPart) expect([name, /^[A-Z].{20,}\.$/s.test(decides)]).toEqual([name, true]);
});

describe("PLACES", () => {
  const places = placesOf("agents");
  test("each place of the module has the rule that carries it, a reason for none, or the number of a difference", () => {
    expect(places.length).toBeGreaterThan(186);
    expect(faultsIn(places, rules)).toEqual([]);
  });
  test("it finds a place of this part that nothing carries, or that names what is not there", () => {
    const at = places.findIndex(({ file, line }) => file === "payload/scripts/lib/worktree.sh" && line === 386);
    for (const wrong of WRONG_CARRIERS) {
      expect(faultsIn(places.map((place, index) => (index === at ? { ...place, carriedBy: wrong } : place)), rules)).toEqual([`payload/scripts/lib/worktree.sh 386: ${wrong === "" ? "nothing carries it" : wrong}`]);
    }
  });

  /** Rules 2.16.0 has no place for, each with the criterion that asks for it. */
  const WITHOUT_A_PLACE: Readonly<Record<string, string>> = { "no-write-in-anothers-worktree": "AC-22.3", "no-command-in-anothers-worktree": "AC-22.3", "no-change-to-worktree-of-another-run": "AC-22.3" };
  /** A rule whose places stand in the list of another module, which decides with it. */
  const IN_ANOTHER_LIST: Readonly<Record<string, { readonly module: List; readonly places: readonly string[] }>> = {
    "no-start-where-nothing-can-be-written": { module: "admission", places: ["hooks/preflight-probe.sh 333", "payload/scripts/lib/dispatch.sh 68", "payload/scripts/lib/dispatch.sh 78"] },
  };
  test("each rule of this part carries a place, or has the criterion that asks for it or the list its places stand in", () => {
    const carriers: ReadonlySet<string> = new Set(places.map(({ carriedBy }) => carriedBy));
    const without: readonly string[] = ofThisPart.map(({ name }) => name).filter((name) => !carriers.has(name));
    expect(without.toSorted()).toEqual([...Object.keys(WITHOUT_A_PLACE), ...Object.keys(IN_ANOTHER_LIST)].toSorted());
    for (const { module, places: theirs } of Object.values(IN_ANOTHER_LIST)) {
      const there = placesOf(module).map(({ file, line }) => `${file} ${line}`);
      for (const place of theirs) expect(there).toContain(place);
    }
    for (const criterion of Object.values(WITHOUT_A_PLACE)) expect(criterion).toMatch(/^AC-\d+\.\d+$/);
  });
});
