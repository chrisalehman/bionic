// A run's state is worked out from its record each time. So it may turn on nothing but the record: not on where two entries that have
// nothing to do with each other stand, not on a line that was cut short, and not on a state that was worked out before.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { timestampAt } from "../payload/ts/core/time.ts";
import { type RunFacts, stateOf } from "../payload/ts/domain/run/state.ts";
import type { RunState } from "../payload/ts/domain/run/types.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import { held, sampleOf } from "./formats/records/changed.ts";
import { bytesOf, idOf, joined, writeAny } from "./formats/samples.ts";
import { type Draws, some } from "./support/seeded.ts";

type Entry = RunEntry["entry"];
type Kind = Entry["kind"];

const sample = sampleOf(runRecord);
const [first] = sample.entries;
if (first === undefined) throw new Error("the sample of the record holds nothing");
const begun: RunFacts["begun"] = { at: first.at, core: first.core, session: first.session, bionic: "3.0.0", plan: "/shop/plan.md", project: "/shop", recordFolder: "/shop/record", beginsAgain: false };
const stateFrom = (entries: readonly RunEntry[]): RunState => stateOf({ run: idOf("run", "payments"), begun, entries, replyUses: new Map() });

// ---- which entries the record's order binds

/**
 * What an entry is about: two entries about the same thing keep their order, and two about nothing in common may stand either way. The
 * tasks that are ready wait in the order of their entries, so those keep theirs across all tasks. What the principal gives in advance has
 * its numbers from one row, so the kinds of it share a subject. A kind with no subject here does not compile.
 */
const SUBJECT: { readonly [One in Kind]: readonly string[] } = {
  "orchestrator-named": ["orchestrator"], "step-taken": ["step"],
  "setting-chosen": ["settings"], "setting-withdrawn": ["settings"],
  "reply-awaited": ["replies"], "reply-shown": ["replies"],
  "approval-given": ["approvals", "in-advance"], "approval-withdrawn": ["approvals"],
  "decision-put": ["decisions", "approvals"], "decision-ruled": ["decisions"],
  "standing-ruling-given": ["rulings", "in-advance"], "standing-ruling-withdrawn": ["rulings"],
  "waiver-given": ["waivers"], "halt-given": ["halt"], "halt-ended": ["halt"],
  "instruction-given": ["instructions"], "instruction-shown": ["instructions"], "instruction-ended": ["instructions"],
  "override-given": ["overrides"], "action-permitted": ["permitted"], "allowance-raised": ["allowances"], "criterion-test-changed": ["criteria"],
  "standing-permission-given": ["permissions", "in-advance"], "standing-permission-withdrawn": ["permissions"],
  "open-question-asked": ["questions"], "open-question-closed": ["questions"],
  "plan-changed": ["plan"],
  "task-started": [], "task-dropped": [], "task-ready": ["ready"], "landing-prepared": [], "landed": [], "landing-returned": [],
  "evidence-recorded": ["evidence"], "walk-recorded": ["walks"], "review-recorded": ["reviews"], "finding-recorded": ["findings"], "cause-resolved": ["resolutions"],
  "cause-linked": ["links"], "cause-sentence-given": ["sentences"], "diagnosis-recorded": ["diagnoses"],
  "opinion-asked": ["opinions"], "opinion-given": ["opinions"], "opinion-kept": ["opinions"], "landing-objected-to": ["opinions"], "objection-given-to-task": ["opinions"],
  "manual-action": ["told", "unadmitted"], "commit-not-admitted": ["unadmitted"], "entry-corrected": ["told"], "context-used": ["told"], "document-rendered": ["told"],
  "pending-action-told": ["pending"], "pending-action-acknowledged": ["acknowledged"], "notification-sent": ["notifications"], "handoff-written": ["handoffs"],
  "close-out-part-done": ["parts"], "close-out-call-ended": ["calls"], "run-closed": ["closed"], "run-opened-again": ["closed"],
};
function subjectsOf({ entry }: RunEntry): readonly string[] {
  return [
    ...SUBJECT[entry.kind],
    ...("task" in entry ? [`task ${entry.task}`] : []),
    // A direction by a reply rests on what the record holds of that reply before it.
    ...("direction" in entry && entry.direction?.how === "waiting-reply" ? ["replies"] : []),
  ];
}

/** The same entries in another order the record may have had: each time one is taken that no entry still to come has to stand before. */
function reordered(entries: readonly RunEntry[], below: Draws["below"]): readonly RunEntry[] {
  let left = entries.map((entry) => ({ entry, subjects: subjectsOf(entry) }));
  const order: RunEntry[] = [];
  while (left.length > 0) {
    const free = left.filter(({ subjects }, i) => !left.slice(0, i).some((before) => before.subjects.some((one) => subjects.includes(one))));
    const next = free[below(free.length)];
    if (next === undefined) throw new Error("no entry may stand next");
    order.push(next.entry);
    left = left.filter((one) => one !== next);
  }
  return order;
}

/** Each entry that did not count is listed in the record's order, which is the one thing another order of the record changes. */
const unordered = (state: RunState): RunState => ({ ...state, notCounted: state.notCounted.toSorted((a, b) => (JSON.stringify(a) < JSON.stringify(b) ? -1 : 1)) });

// ---- made records

const yes = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
/** An entry of a run as it goes on: a few tasks, replies, decisions and halts, so that entries meet again and again on the same thing. */
function madeEntry(pick: Draws["pick"], below: Draws["below"]): Entry {
  const task = idOf("task", pick(["T1", "T2", "T3"]));
  const reply = idOf("reply", pick(["r-1", "r-2"]));
  const decision = idOf("decision", pick(["D1", "D2"]));
  const instruction = idOf("instruction", pick(["I1", "I2"]));
  const commit = idOf("commit", pick(["a", "b", "c"]).repeat(40));
  const direction = pick([yes, { how: "waiting-reply", reply, said: "yes" } as const]);
  return pick<Entry>([
    { kind: "task-started", task, worktree: null }, { kind: "task-ready", task, commit }, { kind: "landing-prepared", task, commit, base: commit, how: "by-hand" },
    { kind: "landed", task, commit, how: "queue" }, { kind: "landing-returned", task, reason: "red", direction: pick([null, direction]) }, { kind: "task-dropped", task, reason: "not wanted", direction: pick([null, direction]) },
    { kind: "reply-awaited", reply, turn: below(9), digest: idOf("digest", "d".repeat(64)), replies: ["yes"], sentence: "Is it?", replyLine: "Reply: yes" }, { kind: "reply-shown", reply },
    { kind: "decision-put", decision, question: pick(["a?", "b?"]), options: [], recommended: null, whole: null }, { kind: "decision-ruled", decision, ruling: pick(["a", "b"]), settled: null, direction: pick([null, direction]) },
    { kind: "approval-given", of: pick(["plan", "release"]), documents: [], commit: null, early: below(2) === 0, number: pick([null, idOf("early-approval", "standing-1")]), direction }, { kind: "approval-withdrawn", of: "plan", early: below(2) === 0, direction },
    { kind: "standing-ruling-given", ruling: idOf("ruling", "standing-1"), words: pick(["a", "b"]), direction }, { kind: "standing-ruling-withdrawn", ruling: idOf("ruling", "standing-1"), direction },
    { kind: "halt-given", words: pick(["stop", "stop all"]), direction }, { kind: "halt-ended", direction }, { kind: "step-taken", step: below(12) },
    { kind: "allowance-raised", allowance: pick(["code", "live-spend"]), to: below(9), adds: null, direction },
    { kind: "instruction-given", instruction, words: "do it", task: null, agent: null, own: null, direction: pick([null, yes]) }, { kind: "instruction-shown", instruction, agent: idOf("agent", "a1") }, { kind: "instruction-ended", instruction, how: pick(["withdrawn", "settled"]), home: null, direction: pick([null, yes]) },
    { kind: "run-closed", how: "abandoned", reason: null }, { kind: "run-opened-again" },
  ]);
}
const { core, session } = first;
function at(second: number): RunEntry["at"] {
  const moment = timestampAt(1_798_800_000 + second);
  if (!moment.ok) throw new Error("no moment");
  return moment.value;
}
const made = some(35, 160, (pick, below): readonly RunEntry[] => Array.from({ length: 40 }, (_, i) => ({ at: at(i), core, session, call: null, override: null, entry: madeEntry(pick, below) })));
/** A task whose landing was given back, and nothing after it. By chance alone a made record may end none so. */
const returned = ((task, commit): readonly RunEntry[] => [
  ...(made[0] ?? []),
  ...([{ kind: "task-started", task, worktree: null }, { kind: "task-ready", task, commit }, { kind: "landing-returned", task, reason: "red", direction: null }] as const).map((entry, i) => ({ at: at(40 + i), core, session, call: null, override: null, entry })),
])(idOf("task", "T4"), idOf("commit", "a".repeat(40)));
/** The sample, which holds every kind the record has, and the made ones. */
const RECORDS = [sample.entries, ...made, returned];

describe("STATE", () => {
  test("the records the cases below rest on hold every kind, entries that count and entries that do not", () => {
    expect(new Set(sample.entries.map(({ entry }) => entry.kind)).size).toBe(Object.keys(SUBJECT).length);
    const why = new Set(RECORDS.flatMap((entries) => stateFrom(entries).notCounted.map((one) => one.why)));
    expect([...why].sort()).toEqual(["names-nothing", "not-at-the-prompt", "not-known", "reply-not-shown", "stands-already"]);
    const states = new Set(RECORDS.flatMap((entries) => [...stateFrom(entries).tasks.values()].map(({ is }) => is)));
    expect([...states].sort()).toEqual(["dropped", "landed", "ready", "returned", "working"]);
  });

  test("the same entries in any order the record's order allows add up to the same state", () => {
    let moved = 0;
    for (const [i, entries] of RECORDS.entries()) {
      const state = unordered(stateFrom(entries));
      for (const other of some(i, 8, (_, below) => reordered(entries, below))) {
        if (other.some((entry, place) => entry !== entries[place])) moved += 1;
        expect(unordered(stateFrom(other))).toEqual(state);
      }
    }
    expect(moved).toBe(RECORDS.length * 8);
  });

  test("an order the record's order does not allow adds up to another state", () => {
    const moment = first.at;
    const entry = (one: Entry): RunEntry => ({ at: moment, core, session, call: null, override: null, entry: one });
    const halted = entry({ kind: "halt-given", words: "stop", direction: yes });
    const ended = entry({ kind: "halt-ended", direction: yes });
    expect(stateFrom([halted, ended]).halt).toBeNull();
    expect(stateFrom([ended, halted]).halt).not.toBeNull();
  });

  test("a damaged line is listed, and the state is the one of the other lines", () => {
    for (const entries of RECORDS) {
      const lines = entries.map((entry) => writeAny(runRecord, [entry]));
      const state = stateFrom(entries);
      for (const [place, damaged] of some(entries.length, 4, (pick, below) => [below(lines.length), pick(["\n{\"format\":\"run-rec", "\nnot json\n", "\n{\"format\":\"another\",\"version\":1}\n"])] as const)) {
        const record = held(runRecord, joined([...lines.slice(0, place), bytesOf(damaged), ...lines.slice(place)]));
        expect(record.damaged).toHaveLength(1);
        expect(record.entries).toEqual(entries);
        expect(stateFrom(record.entries)).toEqual(state);
      }
    }
  });

  test("working it out changes no entry and remembers nothing", () => {
    for (const entries of RECORDS) {
      const before = JSON.stringify(entries);
      const state = stateFrom(entries);
      // Half the record in between: what it adds up to must not stay.
      stateFrom(entries.slice(0, entries.length >> 1));
      expect(stateFrom(entries)).toEqual(state);
      expect(JSON.stringify(entries)).toBe(before);
    }
  });
});
