// The record of a run: what each kind of entry does to the run's state, the rules on reading the record, and the places of the shell
// those rules carry.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { spawnSync } from "node:child_process";
import { cpSync, mkdtempSync, readFileSync, realpathSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import { type Timestamp, timestampAt } from "../../../payload/ts/core/time.ts";
import { rules } from "../../../payload/ts/domain/run/rules.ts";
import { type RunFacts, stateOf } from "../../../payload/ts/domain/run/state.ts";
import type { EntryOf, NotCounted, RunState } from "../../../payload/ts/domain/run/types.ts";
import { headSettings } from "../../../payload/ts/formats/documents/head.ts";
import type { RunEntry } from "../../../payload/ts/formats/records/run-record.ts";
import { wordings } from "../../../payload/ts/messages/rules/run.ts";
import { ROOT } from "../../../tools/ts/sandbox.ts";
import { idOf } from "../../formats/samples.ts";

type Entry = RunEntry["entry"];
type Kind = Entry["kind"];

function moment(second: number): Timestamp {
  const at = timestampAt(1_798_800_000 + second);
  if (!at.ok) throw new Error("no moment");
  return at.value;
}
const run = idOf("run", "payments");
const session = idOf("session", "s-1");
const core = { pid: 7, startedAt: moment(0) };
/** A record, with each entry a second after the one before it. */
const recordOf = (entries: readonly Entry[]): readonly RunEntry[] => entries.map((entry, i) => ({ at: moment(i + 1), core, session, call: null, override: null, entry }));
/** What the state holds of an entry: what it says, and when it was added. */
type Held = EntryOf<RunEntry, Kind>;
function heldOf({ at, entry }: RunEntry): Held {
  const { kind: _, ...members } = entry;
  return { at, ...members };
}

const begun: RunFacts["begun"] = { at: moment(0), core, session, bionic: "3.0.0", plan: "/shop/plan.md", project: "/shop", recordFolder: "/shop/record", beginsAgain: false };
const stateFrom = (entries: readonly RunEntry[], replyUses: RunFacts["replyUses"] = new Map(), hasLostLines = false): RunState => stateOf({ run, begun, entries, replyUses, hasLostLines });
/** A run that has begun and of which nothing was recorded. */
const EMPTY: RunState = {
  run, begunAt: moment(0), orchestrator: null, takenUp: [], step: 0, settings: [],
  halt: null, instructions: [], instructionsTakenBack: [], standingRulings: [], allowances: [], approvals: [], permissions: [], permittedActions: [], overrides: [], waivers: [],
  replies: new Map(), decisions: new Map(), questions: [], tasks: new Map(),
  planChanges: [], evidence: [], walks: [], criterionTests: [], reviews: [], findings: [], resolutions: [], causeLinks: [], causeSentences: [], diagnoses: [], opinions: [], landingObjections: [],
  pendingActionsTold: [], pendingActionsAcknowledged: [], notifications: [], handoffs: [], unadmittedCommits: [], closeOutParts: [], closeOutCallsEnded: [], closed: null, notCounted: [],
};

// ---- what an entry is made of

const yes = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
const R1 = idOf("reply", "r-1");
const byReply = { how: "waiting-reply", reply: R1, said: "yes" } as const;
type Directed = typeof yes | typeof byReply;
const PLAN = digestOf("the plan");
const DESIGN = digestOf("the design");
const C1 = idOf("commit", "1".repeat(40));
const C2 = idOf("commit", "2".repeat(40));
const T4 = idOf("task", "T4");
const T5 = idOf("task", "T5");
const D1 = idOf("decision", "D1");

const takesUp = (one: string, from: string | null): Entry => ({ kind: "orchestrator-named", session: idOf("session", one), from: from === null ? null : idOf("session", from), direction: { how: "typed-command", said: "/bionic:run" } });
const waits: Entry = { kind: "reply-awaited", reply: R1, turn: 3, digest: PLAN, replies: ["yes", "no"], sentence: "Is it?", replyLine: "Reply: yes · no" };
const shown: Entry = { kind: "reply-shown", reply: R1 };
const setting = (value: string): Entry => ({ kind: "setting-chosen", setting: "rigor", value, direction: yes });
const settingBack = (name: string, direction: Directed = yes): Entry => ({ kind: "setting-withdrawn", setting: name, direction });
const approval = (early: boolean, direction: Directed = yes, of = "plan"): Entry => ({ kind: "approval-given", of, documents: [PLAN], commit: null, early, number: null, direction });
const approvalBack = (early: boolean, direction: Directed = yes): Entry => ({ kind: "approval-withdrawn", of: "plan", early, direction });
const put = (question: string): Entry => ({ kind: "decision-put", decision: D1, question, options: ["a", "b"], recommended: null, whole: null });
const ruled = (ruling: string, direction: Directed | null): Entry => ({ kind: "decision-ruled", decision: D1, ruling, settled: null, direction });
const ownRuling: Entry = { kind: "decision-ruled", decision: D1, ruling: "the smallest one", settled: { how: "own", rule: "the smallest one", cause: "two would do", belongs: "the ledger", adds: 0, kept: null }, direction: null };
const halt = (words: string, direction: Directed = yes): Entry => ({ kind: "halt-given", words, direction });
const haltEnds = (direction: Directed = yes): Entry => ({ kind: "halt-ended", direction });
const order = (id: string, direction: typeof yes | null = yes): Entry => ({ kind: "instruction-given", instruction: idOf("instruction", id), words: `do ${id}`, task: null, agent: null, own: null, direction });
const orderShown = (id: string, agent: string): Entry => ({ kind: "instruction-shown", instruction: idOf("instruction", id), agent: idOf("agent", agent) });
const orderEnds = (id: string, how: "withdrawn" | "settled"): Entry => ({ kind: "instruction-ended", instruction: idOf("instruction", id), how, home: null, direction: null });
const ruling: Entry = { kind: "standing-ruling-given", ruling: idOf("ruling", "S1"), words: "once, then never", direction: yes };
const forbids: Entry = { kind: "standing-ruling-given", ruling: idOf("ruling", "S1"), words: "never touch the ledger", direction: yes };
const rulingBack = (id: string, direction: Directed = yes): Entry => ({ kind: "standing-ruling-withdrawn", ruling: idOf("ruling", id), direction });
const permission = (object: string, id = "P1"): Entry => ({ kind: "standing-permission-given", permission: idOf("permission", id), action: "push", object, words: "that one, yes", direction: yes });
const early = (number: string | null, of = "deploy-db"): Entry => ({ kind: "approval-given", of, documents: [PLAN], commit: null, early: true, number: number === null ? null : idOf("early-approval", number), direction: yes });
const permissionBack = (direction: Directed): Entry => ({ kind: "standing-permission-withdrawn", permission: idOf("permission", "P1"), direction });
const overridden = (commit: typeof C1): Entry => ({ kind: "override-given", key: { rules: ["no-force-push"], action: { kind: "shell-command", digest: PLAN }, facts: PLAN }, commit, direction: yes });
const waived = (commit: typeof C1): Entry => ({ kind: "waiver-given", of: "AC-1", commit, reason: "none at hand", direction: yes });
const raise = (allowance: string, to: number, direction: Directed = yes): Entry => ({ kind: "allowance-raised", allowance, to, adds: null, direction });
const asks = (id: string): Entry => ({ kind: "open-question-asked", question: idOf("open-question", id), words: `${id}?`, about: null });
const answered = (id: string): Entry => ({ kind: "open-question-closed", question: idOf("open-question", id), how: "answered", reason: null, direction: null });
const starts = (task = T4): Entry => ({ kind: "task-started", task, worktree: null });
const ready = (commit = C1, task = T4): Entry => ({ kind: "task-ready", task, commit });
const prepared = (commit = C2): Entry => ({ kind: "landing-prepared", task: T4, commit, base: C1, how: "queue" });
const lands: Entry = { kind: "landed", task: T4, commit: C2, how: "queue" };
const returned: Entry = { kind: "landing-returned", task: T4, reason: "2 tests fail", direction: null };
const dropped = (direction: Directed | null): Entry => ({ kind: "task-dropped", task: T4, reason: "not wanted", direction });
const evidence = (value: string): Entry => ({ kind: "evidence-recorded", step: 5, name: "tests", value, failed: [], commit: C1, file: null });
const opinion = (question: string): Entry => ({ kind: "opinion-asked", opinion: idOf("opinion", "O1"), question, documents: [] });
const opinionGiven: Entry = { kind: "opinion-given", opinion: idOf("opinion", "O1"), result: "objects", reason: "it builds what is there", stands: "src/pond.ts:12", file: null };
const opinionKept = (reason: string): Entry => ({ kind: "opinion-kept", opinion: idOf("opinion", "O1"), reason });
const objectedTo = (commit = C2, id = "O1"): Entry => ({ kind: "landing-objected-to", task: T4, commit, opinion: idOf("opinion", id) });
const givenTo = (task: typeof T5): Entry => ({ kind: "objection-given-to-task", opinion: idOf("opinion", "O1"), task, reason: "it mends it there" });
const acknowledged = (about: string, facts: typeof PLAN): Entry => ({ kind: "pending-action-acknowledged", action: "land", about, facts, reason: "it waits" });
const closes: Entry = { kind: "run-closed", how: "finished", reason: null };
const opensAgain: Entry = { kind: "run-opened-again" };
const unasked = (commit: typeof C1): Entry => ({ kind: "commit-not-admitted", commit });
const byHand = (named: string): Entry => ({ kind: "manual-action", action: `commit ${named}`, reason: "it was read", direction: null });

// ---- the cases

type Gives = { readonly [Member in keyof RunState]?: unknown };
interface Case {
  readonly does: string;
  readonly entries: readonly Entry[];
  /** Where the state is another than the empty one, by what it holds of each entry. */
  readonly gives: (...held: readonly Held[]) => Gives;
  /** The entries that do not count, by their place. */
  readonly not?: Readonly<Record<number, NotCounted["why"]>>;
}
const replies = (reply: Held | undefined, isShown: boolean): Gives => ({ replies: new Map([[R1, { ...reply, session, shown: isShown, used: null }]]) });
/** A decision as it was put last, with each time before. */
const decided = (decision: Held | undefined, by: Held | null | undefined, ...earlier: readonly (readonly [Held | undefined, Held | null | undefined])[]): Gives =>
  ({ decisions: new Map([[D1, { ...decision, isAsked: true, ruled: by, earlier: earlier.map(([one, ruling]) => ({ ...one, ruled: ruling })) }]]) });
const task = (is: string, members: object): Gives => ({ tasks: new Map([[T4, { is, ...members }]]) });
const bound = (one: Held | undefined, agents: readonly string[] = [], settled: Held | null = null): object => ({ ...one, shownTo: new Set(agents), settled });
const nothing = (): Gives => ({});
/** An opinion that objects, and the objections to landings that stand on it. */
const objected = (asked: Held | undefined, given: Held | undefined, ...landingObjections: readonly object[]): Gives => ({ opinions: [{ asked, given, kept: null }], landingObjections });

/** For each kind the record has. A kind with no case here does not compile. */
const CASES: { readonly [One in Kind]: readonly Case[] } = {
  "orchestrator-named": [
    { does: "the session named last directs the run", entries: [takesUp("s-1", null), takesUp("s-2", "s-1")], gives: (...all) => ({ orchestrator: "s-2", takenUp: all }) },
    { does: "of two that take it up at once from nobody the first directs it", entries: [takesUp("s-1", null), takesUp("s-2", null)], gives: (one) => ({ orchestrator: "s-1", takenUp: [one] }), not: { 1: "stands-already" } },
    { does: "of two that take it up at once from a third the first directs it, and goes on to be asked for it", entries: [takesUp("s-1", null), takesUp("s-2", "s-1"), takesUp("s-3", "s-1"), takesUp("s-3", "s-2")], gives: (one, two, _, again) => ({ orchestrator: "s-3", takenUp: [one, two, again] }), not: { 2: "stands-already" } },
  ],
  "setting-chosen": [
    { does: "the last choice of a setting stands", entries: [setting("single"), setting("double")], gives: (_, last) => ({ settings: [last] }) },
  ],
  "setting-withdrawn": [
    { does: "a choice that was taken back is gone", entries: [setting("single"), settingBack("rigor")], gives: nothing },
    { does: "a stricter choice stays where the reply that took it back was not shown", entries: [waits, setting("double"), settingBack("rigor", byReply)], gives: (one, stricter) => ({ ...replies(one, false), settings: [stricter] }), not: { 2: "reply-not-shown" } },
    { does: "by a reply that waited and was shown, the choice is gone", entries: [waits, shown, setting("double"), settingBack("rigor", byReply)], gives: (one) => replies(one, true) },
    { does: "another setting's choice stays", entries: [setting("single"), settingBack("walk")], gives: (one) => ({ settings: [one] }), not: { 1: "names-nothing" } },
  ],
  "step-taken": [
    { does: "the run stands at the step taken last", entries: [{ kind: "step-taken", step: 4 }, { kind: "step-taken", step: 3 }], gives: () => ({ step: 3 }) },
    { does: "a number that is no step leaves it where it stands", entries: [{ kind: "step-taken", step: 9 }, { kind: "step-taken", step: 10 }], gives: () => ({ step: 9 }), not: { 1: "not-known" } },
  ],
  "reply-awaited": [
    { does: "it waits and was not shown yet", entries: [waits], gives: (one) => replies(one, false) },
    { does: "put again, it was not shown yet", entries: [waits, shown, waits], gives: (_, __, again) => replies(again, false) },
  ],
  "reply-shown": [
    { does: "the reply that waits was in front of the principal, said once or twice", entries: [waits, shown, shown], gives: (one) => replies(one, true) },
    { does: "a reply that never waited is none", entries: [shown], gives: nothing, not: { 0: "names-nothing" } },
  ],
  "approval-given": [
    { does: "the early approval and the approval itself both stand", entries: [approval(true), approval(false)], gives: (early, itself) => ({ approvals: [itself, early] }) },
    { does: "given again, the last stands", entries: [approval(false), approval(false)], gives: (_, last) => ({ approvals: [last] }) },
    { does: "an early one given again under a number of its own, the last stands", entries: [early("S1"), early("S2")], gives: (_, last) => ({ approvals: [last] }) },
    { does: "an early one whose number a ruling or a permission has does not count", entries: [ruling, early("S1"), permission("branch a", "S2"), early("S2"), early("S3")], gives: (one, _, two, __, three) => ({ standingRulings: [one], permissions: [two], approvals: [three] }), not: { 1: "stands-already", 3: "stands-already" } },
    { does: "by a reply that waited and was shown, it stands", entries: [waits, shown, approval(false, byReply)], gives: (one, _, given) => ({ ...replies(one, true), approvals: [given] }) },
    { does: "by a reply that was not shown, it does not", entries: [waits, approval(false, byReply)], gives: (one) => replies(one, false), not: { 1: "reply-not-shown" } },
    { does: "by a reply shown only later, it does not", entries: [waits, approval(false, byReply), shown], gives: (one) => replies(one, true), not: { 1: "reply-not-shown" } },
    { does: "by a reply that waits nowhere, it does not", entries: [approval(false, byReply)], gives: nothing, not: { 0: "reply-not-shown" } },
  ],
  "approval-withdrawn": [
    { does: "the early one is taken back and the approval itself stays", entries: [approval(true), approval(false), approvalBack(true)], gives: (_, itself) => ({ approvals: [itself] }) },
    { does: "the approval itself is taken back and the early one stays", entries: [approval(true), approval(false), approvalBack(false)], gives: (early) => ({ approvals: [early] }) },
    { does: "it counts also where its reply was not shown", entries: [approval(false), approvalBack(false, byReply)], gives: nothing },
  ],
  "decision-put": [
    { does: "it waits for a ruling", entries: [put("a?")], gives: (one) => decided(one, null) },
    { does: "put again, its ruling is gone", entries: [put("a?"), ruled("a", yes), put("b?")], gives: (one, by, again) => decided(again, null, [one, by]) },
    { does: "each time it was put is kept, in their order", entries: [put("a?"), put("b?"), ruled("b", yes), put("c?")], gives: (one, two, by, again) => decided(again, null, [one, null], [two, by]) },
    { does: "put again, what its last answer approved is approved no more", entries: [put("a?"), approval(false, yes, "D1"), put("b?"), approval(false)], gives: (one, _, again, other) => ({ ...decided(again, null, [one, null]), approvals: [other] }) },
  ],
  "decision-ruled": [
    { does: "the principal's ruling has their direction", entries: [put("a?"), ruled("a", yes)], gives: (one, by) => decided(one, by) },
    { does: "the orchestrator's own has none", entries: [put("a?"), ruled("a", null)], gives: (one, by) => decided(one, Object.assign({}, by, { direction: null })) },
    { does: "the principal's stands over the orchestrator's own", entries: [put("a?"), ruled("a", null), ruled("b", yes)], gives: (one, _, by) => decided(one, by) },
    { does: "the orchestrator's own never stands over the principal's", entries: [put("a?"), ruled("a", yes), ruled("b", null)], gives: (one, by) => decided(one, by), not: { 2: "stands-already" } },
    { does: "a second ruling of the same hand does not count", entries: [put("a?"), ruled("a", null), ruled("b", null)], gives: (one, by) => decided(one, by), not: { 2: "stands-already" } },
    { does: "a ruling on a decision that was not put is none", entries: [ruled("a", yes)], gives: nothing, not: { 0: "names-nothing" } },
    {
      does: "what the orchestrator took by itself stands without a question, and is no time it was put", entries: [ownRuling],
      gives: (by) => ({ decisions: new Map([[D1, { at: by?.["at"], decision: D1, question: "two would do", options: [], recommended: null, whole: null, isAsked: false, ruled: by, earlier: [] }]]) }),
    },
    { does: "once that is put, it waits for the principal as for the first time", entries: [ownRuling, put("a?")], gives: (_, one) => decided(one, null) },
    { does: "by a reply that was not shown, it is none of the principal's", entries: [put("a?"), ruled("a", byReply)], gives: (one) => decided(one, null), not: { 1: "reply-not-shown" } },
  ],
  "standing-ruling-given": [
    { does: "it stands, also once the run was closed and opened again", entries: [ruling, closes, opensAgain], gives: (one) => ({ standingRulings: [one] }) },
    { does: "of two given one number the first has it, whatever it is", entries: [ruling, forbids, permission("branch a", "S1")], gives: (one) => ({ standingRulings: [one] }), not: { 1: "stands-already", 2: "stands-already" } },
  ],
  "standing-ruling-withdrawn": [
    { does: "the ruling is gone", entries: [ruling, rulingBack("S1")], gives: nothing },
    { does: "one that forbids stays where the reply that took it back was not shown", entries: [waits, forbids, rulingBack("S1", byReply)], gives: (one, stands) => ({ ...replies(one, false), standingRulings: [stands] }), not: { 2: "reply-not-shown" } },
    { does: "by a reply that waited and was shown, the ruling is gone", entries: [waits, shown, forbids, rulingBack("S1", byReply)], gives: (one) => replies(one, true) },
    { does: "another one stays", entries: [ruling, rulingBack("S2")], gives: (one) => ({ standingRulings: [one] }), not: { 1: "names-nothing" } },
  ],
  "waiver-given": [{ does: "each one is held with its commit", entries: [waived(C1), waived(C2)], gives: (...all) => ({ waivers: all }) }],
  "halt-given": [
    { does: "the last one stands", entries: [halt("stop"), halt("stop all")], gives: (_, last) => ({ halt: last }) },
    { does: "it counts also where its reply was not shown", entries: [halt("stop", byReply)], gives: (one) => ({ halt: one }) },
  ],
  "halt-ended": [
    { does: "the halt is gone", entries: [halt("stop"), haltEnds()], gives: nothing },
    { does: "by a reply that was not shown, the halt stays", entries: [halt("stop"), haltEnds(byReply)], gives: (one) => ({ halt: one }), not: { 1: "reply-not-shown" } },
    { does: "with no halt there is nothing to end", entries: [haltEnds()], gives: nothing, not: { 0: "names-nothing" } },
  ],
  "instruction-given": [
    { does: "it binds, and the orchestrator's own has no direction", entries: [order("I1"), order("I2", null)], gives: (one, own) => ({ instructions: [bound(one), { ...bound(own), direction: null }] }) },
    { does: "of two given one number the first stands, and who has it keeps it", entries: [order("I1"), orderShown("I1", "a1"), order("I1", null)], gives: (one) => ({ instructions: [bound(one, ["a1"])] }), not: { 2: "stands-already" } },
    { does: "the number of one taken back stays its own", entries: [order("I1"), orderEnds("I1", "withdrawn"), order("I1")], gives: (one, withdrawn) => ({ instructionsTakenBack: [{ ...bound(one), withdrawn }] }), not: { 2: "stands-already" } },
  ],
  "instruction-shown": [
    { does: "each agent it was shown to has it, once", entries: [order("I1"), orderShown("I1", "a1"), orderShown("I1", "a2"), orderShown("I1", "a1")], gives: (one) => ({ instructions: [bound(one, ["a1", "a2"])] }) },
    { does: "one that is gone is shown to nobody", entries: [orderShown("I1", "a1")], gives: nothing, not: { 0: "names-nothing" } },
  ],
  "instruction-ended": [
    { does: "one taken back binds no more, and is held as it was", entries: [order("I1"), orderEnds("I1", "settled"), orderEnds("I1", "withdrawn")], gives: (one, settled, withdrawn) => ({ instructionsTakenBack: [{ ...bound(one, [], settled), withdrawn }] }) },
    { does: "taken back a second time there is nothing to end", entries: [order("I1"), orderEnds("I1", "withdrawn"), orderEnds("I1", "withdrawn")], gives: (one, withdrawn) => ({ instructionsTakenBack: [{ ...bound(one), withdrawn }] }), not: { 2: "names-nothing" } },
    { does: "a settled one still binds", entries: [order("I1"), orderEnds("I1", "settled")], gives: (one, settled) => ({ instructions: [bound(one, [], settled)] }) },
    { does: "of two homes the first stands", entries: [order("I1"), orderEnds("I1", "settled"), orderEnds("I1", "settled")], gives: (one, settled) => ({ instructions: [bound(one, [], settled)] }), not: { 2: "stands-already" } },
    { does: "with no instruction there is nothing to end", entries: [orderEnds("I1", "settled")], gives: nothing, not: { 0: "names-nothing" } },
  ],
  "override-given": [{ does: "each one is held with its commit", entries: [overridden(C1), overridden(C2)], gives: (...all) => ({ overrides: all }) }],
  "standing-permission-given": [
    { does: "of two given one number the first has it", entries: [permission("branch a"), permission("branch b")], gives: (one) => ({ permissions: [one] }), not: { 1: "stands-already" } },
    { does: "a number is no other one's, also once it was taken back", entries: [permission("branch a"), permissionBack(yes), permission("branch b"), permission("branch c", "P2")], gives: (...all) => ({ permissions: [all[3]] }), not: { 2: "stands-already" } },
  ],
  "standing-permission-withdrawn": [
    { does: "the permission is gone", entries: [permission("branch a"), permissionBack(yes)], gives: nothing },
    { does: "it counts also where its reply was not shown", entries: [permission("branch a"), permissionBack(byReply)], gives: nothing },
  ],
  "allowance-raised": [
    { does: "the last raise of each limit stands", entries: [raise("code", 10), raise("landing-size", 400), raise("code", 20)], gives: (_, size, last) => ({ allowances: [last, size] }) },
    { does: "a limit no plan has is not raised", entries: [raise("tasks", 14), raise("constructor", 1)], gives: nothing, not: { 0: "not-known", 1: "not-known" } },
    { does: "a reply raises a limit of the code", entries: [waits, shown, raise("code", 10, byReply)], gives: (one, _, raised) => ({ ...replies(one, true), allowances: [raised] }) },
    { does: "a reply raises nothing of what the live runs may spend", entries: [waits, shown, raise("live-spend", 10), raise("live-spend", 900, byReply)], gives: (one, _, raised) => ({ ...replies(one, true), allowances: [raised] }), not: { 3: "not-at-the-prompt" } },
  ],
  "action-permitted": [{ does: "each one is held", entries: [{ kind: "action-permitted", action: "push", object: "branch a", question: "Push?", decision: null, command: null, direction: yes }], gives: (...all) => ({ permittedActions: all }) }],
  "criterion-test-changed": [{ does: "each one is held", entries: [{ kind: "criterion-test-changed", criterion: "AC-1", from: "a", to: "b", why: null, direction: yes }], gives: (...all) => ({ criterionTests: all }) }],
  "open-question-asked": [{ does: "it waits", entries: [asks("Q1"), asks("Q2")], gives: (...all) => ({ questions: all }) }],
  "open-question-closed": [
    { does: "the question is gone and another stays", entries: [asks("Q1"), asks("Q2"), answered("Q1")], gives: (_, other) => ({ questions: [other] }) },
    { does: "with no question there is nothing to close", entries: [answered("Q1")], gives: nothing, not: { 0: "names-nothing" } },
  ],
  "plan-changed": [{ does: "the change is held beside the approval and its digests", entries: [approval(false), { kind: "plan-changed", digest: DESIGN, reason: "a task was cut" }], gives: (given, change) => ({ approvals: [given], planChanges: [change] }) }],
  "task-started": [
    { does: "the task is worked on", entries: [starts()], gives: (started) => task("working", { started }) },
    { does: "a dropped task may be begun again", entries: [dropped(null), starts()], gives: (_, started) => task("working", { started }) },
    { does: "a landed one is done for good", entries: [lands, starts(), ready(), dropped(yes), lands], gives: (landed) => task("landed", { landed }), not: { 1: "stands-already", 2: "stands-already", 3: "stands-already", 4: "stands-already" } },
  ],
  "task-dropped": [
    { does: "the task is dropped wherever it stood", entries: [starts(), ready(), dropped(null)], gives: (_, __, gone) => task("dropped", { dropped: gone }) },
    { does: "by a reply that was not shown, it is not", entries: [starts(), dropped(byReply)], gives: (started) => task("working", { started }), not: { 1: "reply-not-shown" } },
  ],
  "task-ready": [
    {
      does: "the tasks wait in the order they were ready", entries: [starts(T5), starts(), ready(), ready(C2, T5)],
      gives: (second, first, one, two) => ({ tasks: new Map([[T4, { is: "ready", started: first, ready: one, place: 1, prepared: null }], [T5, { is: "ready", started: second, ready: two, place: 2, prepared: null }]]) }),
    },
    { does: "said again, it keeps its place and the landing that was prepared", entries: [starts(), ready(), prepared(), ready(C2)], gives: (started, _, landing, again) => task("ready", { started, ready: again, place: 1, prepared: landing }) },
    { does: "after a return it waits at the end", entries: [starts(), ready(), returned, ready(C2)], gives: (started, _, __, again) => task("ready", { started, ready: again, place: 2, prepared: null }) },
    { does: "a task nobody began is not ready", entries: [ready()], gives: nothing, not: { 0: "names-nothing" } },
  ],
  "landing-prepared": [
    { does: "the last one prepared is the one whose end is not told", entries: [starts(), ready(), prepared(C1), prepared(C2)], gives: (started, one, _, last) => task("ready", { started, ready: one, place: 1, prepared: last }) },
    { does: "no landing is prepared for a task that is not ready", entries: [starts(), prepared()], gives: (started) => task("working", { started }), not: { 1: "names-nothing" } },
  ],
  "landed": [{ does: "the branch holds its commit", entries: [starts(), ready(), prepared(), lands], gives: (_, __, ___, landed) => task("landed", { landed }) }],
  "landing-returned": [
    { does: "the task went back to its agent", entries: [starts(), ready(), returned], gives: (started, _, back) => task("returned", { started, returned: back }) },
    { does: "a task that did not wait does not go back", entries: [starts(), returned], gives: (started) => task("working", { started }), not: { 1: "names-nothing" } },
  ],
  "evidence-recorded": [{ does: "each piece is held", entries: [evidence("1"), evidence("2")], gives: (...all) => ({ evidence: all }) }],
  "walk-recorded": [{ does: "each walk is held", entries: [{ kind: "walk-recorded", criteria: ["AC-1"], environments: [], commit: C1, passed: false, file: "/shop/walk.md" }], gives: (...all) => ({ walks: all }) }],
  "review-recorded": [{ does: "each review is held", entries: [{ kind: "review-recorded", question: "structure", commit: C1, reviewer: null, file: "/shop/review.md", digest: PLAN, result: "holds" }], gives: (...all) => ({ reviews: all }) }],
  "finding-recorded": [{ does: "each finding is held", entries: [{ kind: "finding-recorded", review: PLAN, finding: 1, cause: 1, severity: "S2", reach: "every charge", title: "no limit" }], gives: (...all) => ({ findings: all }) }],
  "cause-resolved": [{ does: "each resolution is held", entries: [{ kind: "cause-resolved", review: PLAN, cause: 1, resolution: "fix", reason: "it matters", task: T5, direction: null }], gives: (...all) => ({ resolutions: all }) }],
  "cause-linked": [{ does: "each link is held", entries: [{ kind: "cause-linked", review: PLAN, cause: 1, task: T5 }], gives: (...all) => ({ causeLinks: all }) }],
  "cause-sentence-given": [{ does: "each sentence is held", entries: [{ kind: "cause-sentence-given", review: PLAN, cause: 1, sentence: "A charge may be taken twice." }], gives: (...all) => ({ causeSentences: all }) }],
  "diagnosis-recorded": [
    {
      does: "each diagnosis is held",
      entries: [{ kind: "diagnosis-recorded", question: "structure", missed: "one path was left", cause: "two paths", belongs: "the sender", adds: 30, kept: null, decided: "one path" }],
      gives: (...all) => ({ diagnoses: all }),
    },
  ],
  "opinion-asked": [
    { does: "it waits for its answer", entries: [opinion("one?")], gives: (one) => ({ opinions: [{ asked: one, given: null, kept: null }] }) },
    { does: "asked again, it waits again", entries: [opinion("one?"), opinionGiven, opinion("two?")], gives: (_, __, again) => ({ opinions: [{ asked: again, given: null, kept: null }] }) },
  ],
  "opinion-given": [
    { does: "the answer stands beside its question", entries: [opinion("one?"), opinionGiven], gives: (asked, given) => ({ opinions: [{ asked, given, kept: null }] }) },
    { does: "an answer nobody asked for is none", entries: [opinionGiven], gives: nothing, not: { 0: "names-nothing" } },
  ],
  "opinion-kept": [
    { does: "the last reason why the text was kept stands beside the answer", entries: [opinion("one?"), opinionGiven, opinionKept("a"), opinionKept("b")], gives: (asked, given, _, kept) => ({ opinions: [{ asked, given, kept }] }) },
    { does: "nothing is kept over an answer that did not come", entries: [opinion("one?"), opinionKept("a")], gives: (asked) => ({ opinions: [{ asked, given: null, kept: null }] }), not: { 1: "names-nothing" } },
    { does: "nor over a question nobody asked", entries: [opinionKept("a")], gives: nothing, not: { 0: "names-nothing" } },
  ],
  "landing-objected-to": [
    { does: "the objection to what landed is held", entries: [lands, opinion("T4?"), opinionGiven, objectedTo()], gives: (landed, asked, given, one) => ({ ...task("landed", { landed }), ...objected(asked, given, { ...one, givenTo: null }) }) },
    { does: "a landing has one", entries: [lands, opinion("T4?"), opinionGiven, objectedTo(), objectedTo()], gives: (landed, asked, given, one) => ({ ...task("landed", { landed }), ...objected(asked, given, { ...one, givenTo: null }) }), not: { 4: "stands-already" } },
    { does: "there is none to a landing the record does not hold", entries: [opinion("T4?"), opinionGiven, objectedTo()], gives: (asked, given) => objected(asked, given), not: { 2: "names-nothing" } },
    { does: "nor to another commit than the one that landed", entries: [lands, opinion("T4?"), opinionGiven, objectedTo(C1)], gives: (landed, asked, given) => ({ ...task("landed", { landed }), ...objected(asked, given) }), not: { 3: "names-nothing" } },
    { does: "nor by an opinion that gave no answer", entries: [lands, opinion("T4?"), objectedTo()], gives: (landed, asked) => ({ ...task("landed", { landed }), opinions: [{ asked, given: null, kept: null }] }), not: { 2: "names-nothing" } },
  ],
  "objection-given-to-task": [
    { does: "the last task it was given to answers it", entries: [lands, opinion("T4?"), opinionGiven, objectedTo(), givenTo(T4), givenTo(T5)], gives: (landed, asked, given, one, _, to) => ({ ...task("landed", { landed }), ...objected(asked, given, { ...one, givenTo: to }) }) },
    { does: "an opinion that objects to no landing is given to none", entries: [opinion("one?"), opinionGiven, givenTo(T5)], gives: (asked, given) => objected(asked, given), not: { 2: "names-nothing" } },
  ],
  "manual-action": [
    { does: "it changes nothing of what stands", entries: [halt("stop"), { kind: "manual-action", action: "merged by hand", reason: "no tool", direction: null }], gives: (one) => ({ halt: one }) },
    { does: "a commit no rule was asked about stands no longer once one names it whole", entries: [unasked(C1), unasked(C2), byHand(C1.slice(0, 12)), byHand(C2)], gives: () => ({ unadmittedCommits: [C1] }) },
  ],
  "commit-not-admitted": [
    { does: "each commit is held once", entries: [unasked(C1), unasked(C2), unasked(C1)], gives: () => ({ unadmittedCommits: [C1, C2] }) },
    { does: "one that is found again after it was named stands again", entries: [unasked(C1), byHand(C1), unasked(C1)], gives: () => ({ unadmittedCommits: [C1] }) },
  ],
  "entry-corrected": [{ does: "it changes nothing of what stands", entries: [halt("stop"), { kind: "entry-corrected", of: "an entry", reads: "another", reason: "wrong" }], gives: (one) => ({ halt: one }) }],
  "context-used": [{ does: "it changes nothing of what stands", entries: [halt("stop"), { kind: "context-used", step: 4, tokens: 1000 }], gives: (one) => ({ halt: one }) }],
  "document-rendered": [{ does: "it changes nothing of what stands", entries: [halt("stop"), { kind: "document-rendered", document: idOf("document", "brief-T4"), digest: PLAN }], gives: (one) => ({ halt: one }) }],
  "pending-action-told": [{ does: "each telling is held", entries: [{ kind: "pending-action-told", action: "land", about: "T4" }], gives: (...all) => ({ pendingActionsTold: all }) }],
  "pending-action-acknowledged": [
    { does: "the last for an action and what it is about stands, with its facts", entries: [acknowledged("T4", PLAN), acknowledged("T5", PLAN), acknowledged("T4", DESIGN)], gives: (_, other, last) => ({ pendingActionsAcknowledged: [last, other] }) },
  ],
  "notification-sent": [{ does: "each one is held", entries: [{ kind: "notification-sent", about: "the run", failure: "no answer" }], gives: (...all) => ({ notifications: all }) }],
  "handoff-written": [{ does: "each page is held, the last one last", entries: ["/w/a.md", "/w/b.md"].map((page) => ({ kind: "handoff-written", page }) as const), gives: (...all) => ({ handoffs: all }) }],
  "close-out-part-done": [{ does: "each part is held", entries: [{ kind: "close-out-part-done", part: "worktrees" }], gives: (...all) => ({ closeOutParts: all }) }],
  "close-out-call-ended": [{ does: "each ending is held", entries: [{ kind: "close-out-call-ended", closeOut: idOf("close-out", "1") }], gives: (...all) => ({ closeOutCallsEnded: all }) }],
  "run-closed": [{ does: "the run is closed, and what stood on it stays", entries: [halt("stop"), starts(), closes], gives: (stands, started, closed) => ({ ...task("working", { started }), halt: stands, closed }) }],
  "run-opened-again": [
    { does: "the run is open, as it was before", entries: [halt("stop"), starts(), closes, opensAgain], gives: (stands, started) => ({ ...task("working", { started }), halt: stands }) },
    { does: "it may be closed again", entries: [closes, opensAgain, closes], gives: (_, __, closed) => ({ closed }) },
    { does: "an open run is not opened", entries: [opensAgain], gives: nothing, not: { 0: "names-nothing" } },
  ],
};

describe("each kind of entry", () => {
  test("a run of which nothing was recorded stands at its beginning, and nobody directs it", () => {
    expect(stateFrom([])).toEqual(EMPTY);
  });

  for (const [kind, cases] of Object.entries(CASES)) {
    test.each(cases)(`${kind}: $does`, ({ entries, gives, not = {} }) => {
      expect(entries.some((entry) => entry.kind === kind)).toBe(true);
      const record = recordOf(entries);
      const notCounted = Object.entries(not).map(([at, why]) => ({ entry: record[Number(at)], why }));
      expect<unknown>(stateFrom(record)).toEqual({ ...EMPTY, ...gives(...record.map(heldOf)), notCounted });
      // What is gone at the end stood until the last entry.
      if (gives === nothing && notCounted.length === 0) expect(stateFrom(record.slice(0, -1))).not.toEqual(EMPTY);
    });
  }

  test("where lines were lost a session may have taken the run up from one that no line before names, and from no other", () => {
    const directs = (hasLostLines: boolean, ...entries: readonly Entry[]): string | null => stateFrom(recordOf(entries), new Map(), hasLostLines).orchestrator;
    const [afterALine, late, back] = [[takesUp("s-1", null), takesUp("s-3", "s-2")], [takesUp("s-1", null), takesUp("s-2", "s-1"), takesUp("s-3", "s-1")], [takesUp("s-3", "s-2"), takesUp("s-2", "s-3")]] as const;
    expect([directs(true, ...afterALine), directs(true, ...late), directs(true, ...back), directs(true, takesUp("s-1", null), takesUp("s-2", null)), directs(true, takesUp("s-1", null), takesUp("s-2", null), takesUp("s-3", "s-2"))]).toEqual(["s-3", "s-2", "s-2", "s-1", "s-1"]);
    expect([directs(false, ...afterALine), directs(false, ...late), directs(false, ...back)]).toEqual(["s-1", "s-2", null]);
  });
  test("the use of a reply that waited is found with it, and another reply's is not", () => {
    const use = { at: moment(9), core, session, call: null, said: "yes" };
    expect(stateFrom(recordOf([waits, shown]), new Map([[R1, use]])).replies.get(R1)?.used).toEqual(use);
    expect(stateFrom(recordOf([waits, shown]), new Map([[idOf("reply", "r-2"), use]])).replies.get(R1)?.used).toBeNull();
  });

  test("every limit a plan has can be raised", () => {
    const limits = [...Object.keys(headSettings).flatMap((name) => (name.startsWith("overrun-") ? [name.slice("overrun-".length)] : [])), "landing-size", "review-passes", "live-spend"];
    expect(limits).toContain("code");
    const { allowances, notCounted } = stateFrom(recordOf(limits.map((name) => raise(name, 1))));
    expect(allowances.map(({ allowance }): string => allowance)).toEqual(limits);
    expect(notCounted).toEqual([]);
  });

  test("a kind the record gains and nobody counts does not compile", () => {
    const planted = realpathSync(mkdtempSync(join(tmpdir(), "run-record-")));
    for (const path of ["core", "formats", "domain/plan/types.ts", "domain/run/types.ts", "domain/run/state.ts"]) cpSync(join(ROOT, "payload/ts", path), join(planted, path), { recursive: true });
    writeFileSync(join(planted, "package.json"), '{ "type": "module" }');
    writeFileSync(join(planted, "tsconfig.json"), JSON.stringify({ extends: join(ROOT, "payload/ts/tsconfig.json"), compilerOptions: { typeRoots: [join(ROOT, "node_modules/@types")] }, include: ["**/*.ts"] }));
    const faults = (): readonly string[] => {
      const ran = spawnSync(process.execPath, [join(ROOT, "node_modules/typescript/bin/tsc"), "-p", planted, "--pretty", "false"], { cwd: planted, encoding: "utf8" });
      const lines = ran.stdout.split("\n").filter((line) => /^\S/.test(line));
      // A compiler that did not run has found no fault either.
      if (ran.stderr !== "" || (ran.status === 0) !== (lines.length === 0)) throw new Error(`the compiler did not run: ${ran.stderr}${ran.stdout}`);
      return lines;
    };
    expect(faults()).toEqual([]);
    const format = join(planted, "formats/records/run-record.ts");
    const text = readFileSync(format, "utf8");
    writeFileSync(format, text.replace('    "run-opened-again": {},\n', '    "run-opened-again": {},\n    "run-lent": { to: text },\n'));
    expect(readFileSync(format, "utf8")).not.toBe(text);
    expect(faults().map((fault) => fault.replace(/\(\d+,\d+\): error (TS\d+): .*$/, " $1"))).toEqual(["domain/run/state.ts TS2366"]);
  }, 60_000);
});

describe("the rules", () => {
  const [runCanBeRead, manualActionSaysWhy, approvedTextIsKept] = rules;

  test("run-can-be-read refuses what rests on a run whose record or plan was not read, and lets pass what rests on both", () => {
    expect(runCanBeRead.consult({ run, record: "absent", plan: "read" })).toEqual({ rule: "run-can-be-read", says: "refuse", facts: { run: "payments", record: "absent", plan: "read" } });
    expect(runCanBeRead.decide({ run, record: "not-read", plan: "read" })).toEqual({ run: "payments", record: "not-read", plan: "read" });
    expect(runCanBeRead.decide({ run, record: "read", plan: "not-read" })).toEqual({ run: "payments", record: "read", plan: "not-read" });
    expect(runCanBeRead.decide({ run, record: "read", plan: "read" })).toBeNull();
  });

  test("manual-action-says-why refuses an action by hand without what was done or why, and lets one with both pass", () => {
    expect(manualActionSaysWhy.consult({ action: "merged by hand", reason: " \n" })).toEqual({ rule: "manual-action-says-why", says: "refuse", facts: { missing: "reason", action: "merged by hand" } });
    expect(manualActionSaysWhy.decide({ action: "merged by hand", reason: "-" })).toEqual({ missing: "reason", action: "merged by hand" });
    expect(manualActionSaysWhy.decide({ action: "\t", reason: "no tool" })).toEqual({ missing: "action", action: "\t" });
    expect(manualActionSaysWhy.decide({ action: "merged by hand", reason: "the tool was not loaded" })).toBeNull();
  });

  test("approved-text-is-kept refuses where no copy of an approved text is kept, and lets pass where each is", () => {
    const given = { at: moment(1), of: "plan", documents: [PLAN, DESIGN], commit: null, early: false, number: null, direction: yes };
    expect(approvedTextIsKept.consult({ run, approval: given, kept: new Set([PLAN]) })).toEqual({ rule: "approved-text-is-kept", says: "refuse", facts: { run: "payments", approved: "plan", missing: [DESIGN] } });
    expect(approvedTextIsKept.decide({ run, approval: given, kept: new Set(given.documents) })).toBeNull();
  });

  test("a rule is overridden only where it declares so, and none of the module does", () => {
    const declared = rules.filter((rule) => "override" in rule);
    expect(declared.length).toBeGreaterThan(2);
    expect(declared.filter(({ override }) => override !== "never").map(({ name }) => name)).toEqual([]);
  });

  test("each of the three says what it found", () => {
    expect(wordings["run-can-be-read"]({ run: "payments", record: "not-read", plan: "read" })).toStartWith("The run payments rests on its record, which is there and cannot be read, and on its plan, which can be read.");
    expect(wordings["manual-action-says-why"]({ missing: "reason", action: "merged by hand" })).toContain("“merged by hand” has no reason");
    expect(wordings["manual-action-says-why"]({ missing: "action", action: "" })).toContain("that is empty");
    expect(wordings["approved-text-is-kept"]({ run: "payments", approved: "plan", missing: [PLAN] })).toContain(PLAN);
  });
});

describe("the places of the shell", () => {
  const lines = readFileSync(join(ROOT, "rules/shell-places/run.tsv"), "utf8").split("\n").filter((line) => line !== "");
  const names: readonly string[] = rules.map(({ name }) => name);
  const carriedBy = (line: string): string => line.split("\t")[5] ?? "";
  /** The places that no rule of the module carries, and that say neither why none does nor which difference it is. */
  const faultsIn = (of: readonly string[]): readonly string[] =>
    of.filter((line) => !names.includes(carriedBy(line)) && !/^(no-rule|difference) \S/.test(carriedBy(line))).map((line) => `${line.split("\t").slice(0, 2).join(" ")}: ${carriedBy(line)}`);

  test("every place of the module is carried by a rule of it, or gives its reason or its difference", () => {
    expect(lines.length).toBeGreaterThan(130);
    expect(faultsIn(lines)).toEqual([]);
  });
  test("a place that nothing carries, one of a rule the module has not and one without its reason are found", () => {
    const [first = "", ...rest] = lines;
    const withCarried = (carried: string): readonly string[] => [[...first.split("\t").slice(0, 5), carried].join("\t"), ...rest];
    for (const wrong of ["", "no-such-rule", "no-rule", "difference "]) expect(faultsIn(withCarried(wrong))).toEqual([`hooks/engage.sh 196: ${wrong}`]);
  });

  /** The rules the shell has nothing of, each with the criterion of the requirements it comes from. */
  const FROM_A_CRITERION: Readonly<Record<string, string>> = {
    "run-of-a-call": "AC-2.4",
    "run-of-a-reading": "AC-2.4",
    "session-directs-one-open-run": "AC-2.4",
    "moving-a-run-asks": "AC-22.3",
    "yes-covers-the-move": "AC-22.3",
    "run-of-a-typed-command": "AC-22.3",
    "name-of-a-run": "AC-2.1",
    "run-name-is-free": "AC-2.4",
    "no-run-beside-an-open-earlier-one": "AC-5.1",
    "several-steps-are-only-tried": "AC-2.1",
    "session-hears-its-opening": "AC-2.1",
    "earlier-runs-are-told": "AC-5.1",
  };
  test("each rule carries a place or comes from a criterion", () => {
    const carrying = new Set(lines.map(carriedBy));
    expect(names.filter((name) => !carrying.has(name))).toEqual(Object.keys(FROM_A_CRITERION));
    for (const criterion of Object.values(FROM_A_CRITERION)) expect(criterion).toMatch(/^AC-\d+\.\d+$/);
  });
});
