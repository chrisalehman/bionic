// The types of the domain: each subject has its own in the module of that subject, a module's types take nothing from a module below
// it, and a file of types holds nothing that runs.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import type { RawText } from "../../payload/ts/core/calls.ts";
import type { AgentId, TaskId } from "../../payload/ts/core/ids.ts";
import type { MaskedText } from "../../payload/ts/core/mask.ts";
import type { Message } from "../../payload/ts/core/rule.ts";
import type { Capacity, Reservation, Slot, SlotRequest } from "../../payload/ts/domain/admission/types.ts";
import type { AgentEntry, AgentState, Recipient } from "../../payload/ts/domain/agents/types.ts";
import type { HostIssue } from "../../payload/ts/domain/close-out/issues.ts";
import type { Handoff, PullRequestText } from "../../payload/ts/domain/close-out/types.ts";
import type { Evidence, Finding, Review } from "../../payload/ts/domain/evidence/types.ts";
import type { MergeEnding } from "../../payload/ts/domain/landing/types.ts";
import type { PendingAction } from "../../payload/ts/domain/monitor/types.ts";
import type { OverrideKey } from "../../payload/ts/domain/permissions/types.ts";
import type { EntryOf, TaskState } from "../../payload/ts/domain/run/types.ts";
import type { PrincipalsDirection } from "../../payload/ts/domain/steps/types.ts";
import type { AdmissionEntry } from "../../payload/ts/formats/home-store/admission-record.ts";
import type { RunEntry } from "../../payload/ts/formats/records/run-record.ts";
import type { SessionEntry } from "../../payload/ts/formats/records/session-record.ts";
import { sources } from "../shape/sources.ts";

/** The modules in their order, and the types of the subjects each decides about. Each takes only from those before it. */
const MODULES = {
  "shell-command": ["ParsedCommand", "ShellCommand", "PrefixCommand", "Redirection", "FileAccess", "FilesTouched", "GitCommand", "Push"],
  "plan": [
    "Plan", "PlanHeader", "PlanFault", "PlanReading", "RunDocument", "Step", "Intent", "Rigor", "Scale",
    "Task", "TaskKind", "Dependency", "AllowanceName", "ReviewQuestion",
  ],
  "run": [
    "RunState", "TaskState", "SettingChoice", "Halt", "Instruction", "Allowance", "GivenApproval", "EarlyApproval", "OpenQuestion",
    "WaitingReply", "RunOfCall",
  ],
  "agents": [
    "SessionState", "ActiveSession", "AgentList", "AgentEntry", "AgentState", "Role", "WritingRole", "ReadOnlyRole", "Recipient", "Brief",
    "StopRequest", "TaskWorktree", "ReadinessProbe", "MonitorOfSession", "Liveness",
  ],
  "evidence": [
    "Evidence", "Criterion", "CriterionState", "TestTier", "Walk", "Review", "ReviewResult", "Finding", "Severity", "Reach", "Cause",
    "Resolution", "TestRun", "TestRunEvidence", "ShownFailure", "FullTestRun",
  ],
  "admission": [
    "TaskStart", "SlotRequest", "Slot", "SlotHolder", "Reservation", "Capacity", "MachineLoad", "Pause", "HeavyCommand", "HeavyCommandAnswer",
  ],
  "steps": [
    "StepCondition", "Approval", "PrincipalsDirection", "TypedReply", "Decision", "DecisionOption", "SecondOpinion", "QuestionWait",
    "PlanAmendment",
  ],
  "landing": ["LandingQueue", "QueuedTask", "LandingCheck", "MergeEnding", "MergeStatus", "BranchMove", "FullTestRunDue", "CodeHostCopy"],
  "permissions": [
    "Action", "ListedAction", "ActionClass", "ActionTable", "ProtectedPlace", "Grant", "StandingPermission", "PermissionAnswer", "Override",
    "OverrideKey", "Caller", "MayCall",
  ],
  "install": ["SetupOffer", "MarkedText", "NeededVersion", "DoctorLine", "DoctorReport"],
  "report": ["StatusReport", "RunSheet", "LandingReport", "TimeAccount"],
  "monitor": ["News", "PendingAction", "PassDecision", "Notification"],
  "close-out": ["Release", "ReleaseCheck", "PullRequestText", "Correction", "CloseOut", "CloseOutStage", "Archive", "Handoff", "Reopening"],
} as const satisfies Readonly<Record<string, readonly string[]>>;

const DOMAIN = "payload/ts/domain";
const order = Object.keys(MODULES);
const fileOf = (module: string): string => `${DOMAIN}/${module}/types.ts`;

/** What a file exports as a type, by its name. */
const exportedTypes = (source: string): readonly string[] => [...source.matchAll(/^export (?:interface|type) (\w+)/gm)].map(([, name]) => name ?? "");
/** What a file takes from elsewhere, as it is written there. */
const taken = (source: string): readonly string[] => [...source.matchAll(/(?:\bfrom|\bimport\()\s*["']([^"']+)["']/g)].map(([, from]) => from ?? "");
/** What is left of a file once its types are taken out, which is what would run. */
const running = (source: string): string => new Bun.Transpiler({ loader: "ts" }).transformSync(source).trim();

/** What is wrong with a module's types, one line for each fault. */
function faults(module: string, named: readonly string[], source: string | undefined): readonly string[] {
  if (source === undefined) return [`${module}: it has no types`];
  const has = exportedTypes(source);
  const found = named.filter((name) => !has.includes(name)).map((name) => `${module}: ${name} is not there`);
  for (const from of taken(source)) {
    const before = /^\.\.\/([\w-]+)\/types\.ts$/.exec(from)?.[1];
    const above = /^\.\.\/\.\.\/(?:core|formats)\/(?:(?!\.\.)[\w.-]+\/)*[\w-]+\.ts$/.test(from);
    const allowed = before === undefined ? above : order.includes(before) && order.indexOf(before) < order.indexOf(module);
    if (!allowed) found.push(`${module}: it takes from ${from}`);
  }
  const runs = running(source);
  if (runs !== "") found.push(`${module}: it holds what runs: ${runs.split("\n")[0]}`);
  return found;
}

describe("the types of the domain", () => {
  const files = sources("payload/ts");

  test("each module has the types of its subjects, takes none from a module below it, and holds nothing that runs", () => {
    expect(Object.entries(MODULES).flatMap(([module, named]) => faults(module, named, files.get(fileOf(module))))).toEqual([]);
  });

  test("no name is the type of two modules", () => {
    const all = order.flatMap((module) => exportedTypes(files.get(fileOf(module)) ?? ""));
    expect(all.length).toBeGreaterThan(Object.values(MODULES).flat().length - 1);
    expect(all.filter((name, index) => all.indexOf(name) !== index)).toEqual([]);
  });

  test("each fault is found where it is planted", () => {
    const good = "import type { Id } from \"../../core/ids.ts\";\nimport type { Step } from \"../plan/types.ts\";\nexport interface Halt { readonly of: Id<\"run\">; readonly at: Step }\n";
    expect(faults("run", ["Halt"], good)).toEqual([]);
    const planted: readonly (readonly [string, string])[] = [
      [good.replace("export interface Halt", "interface Halt"), "run: Halt is not there"],
      [`// export interface Halt\n${good.replace("Halt {", "Stop {")}`, "run: Halt is not there"],
      [good.replace("../plan/types.ts", "../agents/types.ts"), "run: it takes from ../agents/types.ts"],
      [good.replace("../plan/types.ts", "../run/types.ts"), "run: it takes from ../run/types.ts"],
      [good.replace("../plan/types.ts", "../declared.ts"), "run: it takes from ../declared.ts"],
      [good.replace("../plan/types.ts", "../plan/rules.ts"), "run: it takes from ../plan/rules.ts"],
      [good.replace("../plan/types.ts", "../../messages/messages.ts"), "run: it takes from ../../messages/messages.ts"],
      [good.replace("../plan/types.ts", "../../core/../system/clock.ts"), "run: it takes from ../../core/../system/clock.ts"],
      [`${good}export type Later = import("../steps/types.ts").Approval;\n`, "run: it takes from ../steps/types.ts"],
      [`${good}export const ended = (halt: Halt): boolean => halt.at === 9;\n`, "run: it holds what runs: export const ended = (halt) => halt.at === 9;"],
      [`${good}function ended(): boolean { return true; }\n`, "run: it holds what runs: function ended() {"],
      [`${good}export const STEPS = [0, 1];\n`, "run: it holds what runs: export const STEPS = [0, 1];"],
      [`${good}export enum Way { On }\n`, "run: it holds what runs: export var Way;"],
    ];
    for (const [source, said] of planted) expect(faults("run", ["Halt"], source)).toEqual([said]);
    expect(faults("run", ["Halt"], undefined)).toEqual(["run: it has no types"]);
  });
});

// ---- what each type lets through. The compiler settles it: a line here whose answer is no longer the type's own does not compile.

/** Whether two types let through the same values. One that lost its members through a wrong name is the same as none that is named here. */
type Same<A, B> = (<T>() => T extends A ? 1 : 2) extends (<T>() => T extends B ? 1 : 2) ? true : false;
/** Whether each value of the first is one of the second. */
type Fits<A, B> = [A] extends [B] ? true : false;

describe("what a type lets through", () => {
  test("an agent's entry may have no name, and a message's recipient is an id or a name", () => {
    const name: Same<AgentEntry["name"], string | null> = true;
    const byId: Same<Extract<Recipient, { readonly by: "id" }>["agent"], AgentId> = true;
    const byName: Same<Extract<Recipient, { readonly by: "name" }>["name"], string> = true;
    const noThird: Same<Recipient["by"], "id" | "name"> = true;
    expect([name, byId, byName, noThird]).toEqual([true, true, true, true]);
  });

  test("a request for a slot and the machine's room are counted in cores, and no slots are", () => {
    const promised: Same<SlotRequest["cores"], number> = true;
    const room: Same<Capacity, { readonly inUse: number; readonly capacity: number }> = true;
    const bySlots: Fits<"capacity", keyof SlotRequest> = false;
    expect([promised, room, bySlots]).toEqual([true, true, false]);
  });

  test("a slot holds what the record's entries say and nothing beside them, so any session works out the same", () => {
    const request: Same<keyof SlotRequest, "at" | keyof Omit<Extract<AdmissionEntry["entry"], { readonly kind: "slot-requested" }>, "kind">> = true;
    const reserved: Same<keyof Reservation, "is" | "request"> = true;
    const held: Same<keyof Extract<Slot, { readonly is: "held" }>, "is" | "request" | "joined"> = true;
    expect([request, reserved, held]).toEqual([true, true, true]);
  });

  test("an agent's entry closes in a way the session's record has, and in no other", () => {
    type Closed = Extract<SessionEntry["entry"], { readonly kind: "agent-entry-closed" }>["how"];
    const ways: Same<AgentState["is"], "starting" | "working" | Closed> = true;
    expect(ways).toBe(true);
  });

  test("what others read of a release and of a handoff has been through the masking", () => {
    const pullRequest: Same<PullRequestText["title"] | PullRequestText["sections"][number]["heading" | "text"], MaskedText> = true;
    const handoff: Same<Handoff["purpose"] | Handoff["sections"][number]["text"], MaskedText> = true;
    const onAnIssue: Same<NonNullable<HostIssue["inPart"]>["titles"][number], MaskedText> = true;
    expect([pullRequest, handoff, onAnIssue]).toEqual([true, true, true]);
    // One string beside covered texts would make the whole a string, so each is asked alone too.
    const heading: Fits<string, PullRequestText["sections"][number]["heading"]> = false;
    const purpose: Fits<string, Handoff["purpose"]> = false;
    const title: Fits<string, NonNullable<HostIssue["inPart"]>["titles"][number]> = false;
    expect([heading, purpose, title]).toEqual([false, false, false]);
  });

  test("a merge is made or refused, and what git printed is no string", () => {
    const endings: Same<MergeEnding["ending"], "made" | "refused"> = true;
    const printed: Same<Extract<MergeEnding, { readonly ending: "refused" }>["printed"], RawText> = true;
    const wordable: Fits<RawText, string> = false;
    expect([endings, printed, wordable]).toEqual([true, true, false]);
  });

  test("the words of evidence and of a review are the narrow ones, where the record holds any text", () => {
    const severity: Same<Finding["severity"], "S1" | "S2" | "S3" | "S4"> = true;
    const reach: Same<Finding["reach"], "on" | "off"> = true;
    const result: Same<Review["result"], "pass" | "flag" | "fail"> = true;
    const question: Same<Review["question"], "evidence" | "adversarial" | "structure"> = true;
    const anyName: Fits<string, Evidence["name"]> = false;
    expect([severity, reach, result, question, anyName]).toEqual([true, true, true, true, false]);
  });

  test("an entry of a record is known by its kind and keeps its members", () => {
    const halt: Same<keyof EntryOf<RunEntry, "halt-given">, "at" | "words" | "direction"> = true;
    const words: Same<EntryOf<RunEntry, "halt-given">["words"], string> = true;
    const state: Same<Extract<TaskState, { readonly is: "ready" }>["ready"]["task"], TaskId> = true;
    expect([halt, words, state]).toEqual([true, true, true]);
  });

  test("a direction of the principal's is more than its words, so none can be written down", () => {
    type Written = Extract<RunEntry["entry"], { readonly direction: object }>["direction"];
    const isOne: Fits<PrincipalsDirection, Written> = true;
    const makesOne: Fits<Written, PrincipalsDirection> = false;
    expect([isOne, makesOne]).toEqual([true, false]);
  });

  test("the rules of an override's key and the messages of the monitor are names a later module gives", () => {
    type Landed = Message<"task-landed", { readonly task: string }>;
    const rules: Same<OverrideKey<"no-force-push">["rules"], readonly "no-force-push"[]> = true;
    const pending: Same<PendingAction<Landed>["message"], Landed> = true;
    const kept: Fits<OverrideKey<"no-force-push">, EntryOf<RunEntry, "override-given">["key"]> = true;
    expect([rules, pending, kept]).toEqual([true, true, true]);
  });
});
