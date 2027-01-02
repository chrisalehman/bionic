// The run's record, held to what the principal's direction rests on: a question counts as put only with all that was shown of it, and a
// run's orchestrator is named only with the direction that named it. What holds for every format is in formats.test.ts and unread.test.ts.
import "../../preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import type { Id } from "../../../payload/ts/core/ids.ts";
import { write } from "../../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../../payload/ts/formats/records/run-record.ts";
import { bytesOf, idOf, joined, objectOf, textOf, writeAny } from "../samples.ts";
import { type Changed, held, lineOf, lostAt, sampleOf, withMember } from "./changed.ts";

const { bytes, entries, without } = sampleOf(runRecord);

type Kind = RunEntry["entry"]["kind"];
type Of<K extends Kind> = Extract<RunEntry["entry"], { readonly kind: K }>;
const isOf = <K extends Kind>(kind: K) => (entry: RunEntry["entry"]): entry is Of<K> => entry.kind === kind;
const allOf = <K extends Kind>(kind: K, of: readonly RunEntry[]): readonly Of<K>[] => of.map(({ entry }) => entry).filter(isOf(kind));
/** The lines of one kind, each with its place in the sample. */
const withKind = (kind: Kind): readonly { readonly index: number; readonly whole: RunEntry }[] => entries.flatMap((whole, index) => (whole.entry.kind === kind ? [{ index, whole }] : []));
/** The first of them, which a sample must hold. */
const only = (kind: Kind): { readonly index: number; readonly whole: RunEntry } => {
  const [first] = withKind(kind);
  if (first === undefined) throw new Error(`no sample of the entry ${kind}`);
  return first;
};
/** The waiting replies that are marked shown. */
const shown = (of: readonly RunEntry[]): ReadonlySet<string> => new Set(allOf("reply-shown", of).map(({ reply }) => reply));

describe("WAITING-REPLY", () => {
  const waits = entries.flatMap((whole, index) => (whole.entry.kind === "reply-awaited" ? [{ index, whole, entry: whole.entry }] : []));

  test("it holds the session and the turn it was put in, the digest, the replies it waits for and the two texts that were printed", () => {
    expect(waits.length).toBe(3);
    for (const { whole, entry } of waits) {
      expect(Object.keys(entry)).toEqual(["kind", "reply", "turn", "digest", "replies", "sentence", "replyLine"]);
      expect(whole.session).toBe(idOf("session", "0b5f8f0e-7d1c-4a57-9a53-1f0f5d0c6a11"));
    }
    expect(waits.find(({ entry }) => entry.reply === "r-0009")?.entry).toMatchObject({
      turn: 5, replies: ["approve release", "change release"], sentence: "Is the release 2.4.0 approved?\nIt holds 3 commits.", replyLine: "Reply: approve release · change release",
    });
  });

  test("its mark stands beside it, and one added a second time says nothing the first did not", () => {
    const marks = allOf("reply-shown", entries);
    expect(waits.map(({ entry }) => [String(entry.reply), marks.filter(({ reply }) => reply === entry.reply).length])).toEqual([["r-0007", 2], ["r-0008", 0], ["r-0009", 1]]);
    const twice = marks.filter(({ reply }) => reply === "r-0007").map((mark) => JSON.stringify(mark));
    expect([twice.length, new Set(twice).size]).toEqual([2, 1]);
    // A mark names its waiting reply and nothing else, so what is marked is the same however often it was.
    expect(shown(entries)).toEqual(new Set(["r-0007", "r-0009"]));
    expect(shown(held(runRecord, writeAny(runRecord, [...entries, ...entries])).entries)).toEqual(shown(entries));
  });

  test("without its reply line it is a damaged line, and no question that waits for a reply", () => {
    for (const { index, whole, entry } of waits) {
      for (const none of [undefined, null, "", " \t\r\n"]) {
        expect(without(index, withMember("replyLine", none))).toEqual(lostAt(index, whole, "entry.replyLine"));
      }
      // The same change with text in it reads, so it is the empty text that is refused and not the change.
      expect(without(index, withMember("replyLine", "Reply: yes")).damaged).toEqual([]);
      expect(entry.replyLine).not.toBe("Reply: yes");
    }
  });

  test("nor is it one with another text that would be found in any message, or whose session is not said", () => {
    for (const { index, whole, entry } of waits) {
      const at = (member: string): Changed<RunEntry> => lostAt(index, whole, member);
      for (const none of ["", "\n"]) {
        expect(without(index, withMember("sentence", none))).toEqual(at("entry.sentence"));
        expect(without(index, withMember("replies", [...entry.replies, none]))).toEqual(at(`entry.replies[${entry.replies.length}]`));
      }
      expect(without(index, ({ session: _, ...line }) => line)).toEqual(at("session"));
    }
  });

  test("it is not written without its texts either", () => {
    const [wait] = waits;
    if (wait === undefined) throw new Error("the sample holds no waiting reply");
    expect(write(runRecord, wait.whole)).toContain(JSON.stringify(wait.entry.replyLine));
    expect(() => write(runRecord, { ...wait.whole, entry: { ...wait.entry, replyLine: "" } })).toThrow("no run-record: its member entry.replyLine is not as the format says");
  });

  test("a line cut short between it and its mark spoils neither, and is named", () => {
    const at = entries.findIndex(({ entry }) => entry.kind === "reply-shown");
    const [before, after] = [writeAny(runRecord, entries.slice(0, at)), writeAny(runRecord, entries.slice(at))];
    const cut = bytesOf("\n{\"format\":\"run-record\",\"version\":1,\"at\":\"2027-");
    const record = held(runRecord, joined([before, cut, after]));
    expect(record).toEqual({ found: true, entries, damaged: [{ line: lineOf(at), how: "not-json" }] });
    expect(shown(record.entries)).toEqual(shown(entries));
  });
});

describe("ORCHESTRATOR-NAMED", () => {
  test("a run's orchestrator is named with the principal's direction that named it, and without one the line is damaged", () => {
    const index = entries.findIndex(({ entry }) => entry.kind === "orchestrator-named");
    const whole = entries[index];
    if (whole === undefined) throw new Error("the sample names no orchestrator");
    expect(whole.entry).toEqual({ kind: "orchestrator-named", session: idOf("session", "0b5f8f0e-7d1c-4a57-9a53-1f0f5d0c6a11"), from: null, direction: { how: "typed-command", said: "/bionic:canonical-sdlc payments" } });
    for (const none of [undefined, null]) {
      expect(without(index, withMember("direction", none))).toEqual(lostAt(index, whole, "entry.direction"));
    }
  });
});

describe("DIRECTION", () => {
  const ways = {
    "waiting-reply": { how: "waiting-reply", reply: "r-0007", said: "yes" },
    "typed-command": { how: "typed-command", said: "/bionic:canonical-sdlc payments" },
    "permission-prompt": { how: "permission-prompt", call: "toolu_01Sample0012" },
  };
  type Way = keyof typeof ways;
  /** What the principal is asked at the permission prompt and nowhere else, and the one thing a typed command directs. */
  const narrower = new Map<Kind, readonly Way[]>([
    ["override-given", ["permission-prompt"]],
    ["standing-permission-given", ["permission-prompt"]],
    ["action-permitted", ["permission-prompt"]],
    ["cause-resolved", ["permission-prompt"]],
    ["orchestrator-named", ["typed-command", "permission-prompt"]],
  ]);

  test("each entry takes the principal's direction only in the ways it may be given for that entry, and given otherwise its line is damaged", () => {
    const directed = entries.flatMap((whole, index) => ("direction" in whole.entry && whole.entry.direction !== null ? [{ index, whole, kind: whole.entry.kind }] : []));
    expect([...narrower.keys()].filter((kind) => !directed.some((one) => one.kind === kind))).toEqual([]);
    const taken = directed.map(({ index, whole, kind }) => [kind, Object.entries(ways).flatMap(([way, direction]) => {
      const { lost, damaged } = without(index, withMember("direction", direction));
      if (damaged.length > 0) expect({ lost, damaged }).toEqual(lostAt(index, whole, "entry.direction.how"));
      return damaged.length > 0 ? [] : [way];
    })]);
    expect(taken).toEqual(directed.map(({ kind }) => [kind, [...(narrower.get(kind) ?? ["waiting-reply", "permission-prompt"])]]));
  });

  test("one given in another way is refused by the compiler too", () => {
    type HowOf<K extends Kind> = Of<K> extends { readonly direction: infer D } ? Exclude<D, null> extends { readonly how: infer How } ? How : never : never;
    expectTypeOf<HowOf<"override-given">>().toEqualTypeOf<"permission-prompt">();
    expectTypeOf<HowOf<"standing-permission-given">>().toEqualTypeOf<"permission-prompt">();
    expectTypeOf<HowOf<"action-permitted">>().toEqualTypeOf<"permission-prompt">();
    expectTypeOf<HowOf<"cause-resolved">>().toEqualTypeOf<"permission-prompt">();
    expectTypeOf<HowOf<"orchestrator-named">>().toEqualTypeOf<"typed-command" | "permission-prompt">();
    expectTypeOf<HowOf<"halt-given">>().toEqualTypeOf<"waiting-reply" | "permission-prompt">();
  });
});

describe("WAY-TO-LAND", () => {
  test("a landing says which of the two ways it goes from when it is prepared, and one that does not say it is a damaged line", () => {
    expectTypeOf<Of<"landed">["how"]>().toEqualTypeOf<"queue" | "by-hand">();
    expectTypeOf<Of<"landing-prepared">["how"]>().toEqualTypeOf<"queue" | "by-hand">();
    for (const kind of ["landing-prepared", "landed"] as const) {
      const { index, whole } = only(kind);
      expect(whole.entry).toMatchObject({ kind, how: "queue" });
      for (const none of [undefined, null, "", "git", "no-files"]) expect(without(index, withMember("how", none))).toEqual(lostAt(index, whole, "entry.how"));
      expect(without(index, withMember("how", "by-hand")).damaged).toEqual([]);
    }
  });
});

describe("COMMIT", () => {
  test("a commit is kept by its whole name alone: one named by a branch or shortened is a damaged line", () => {
    const named = entries.flatMap((whole, index) => ("commit" in whole.entry && whole.entry.commit !== null ? [{ index, whole, commit: whole.entry.commit }] : []));
    expect(named.length).toBeGreaterThan(5);
    for (const { index, whole, commit } of named) {
      for (const moves of ["main", "HEAD", commit.slice(0, 12)]) expect(without(index, withMember("commit", moves))).toEqual(lostAt(index, whole, "entry.commit"));
      expect(without(index, withMember("commit", "1".repeat(40))).damaged).toEqual([]);
    }
  });
});

describe("TAKEN-BACK", () => {
  const at = (kind: Kind): readonly number[] => entries.flatMap(({ entry }, index) => (entry.kind === kind ? [index] : []));
  const first = <K extends Kind>(kind: K): Of<K> => {
    const [found] = allOf(kind, entries);
    if (found === undefined) throw new Error(`no sample of the entry ${kind}`);
    return found;
  };

  test("what is taken back is an entry of its own after the one that gave it, and names what was given", () => {
    expect(first("setting-withdrawn").setting).toBe(first("setting-chosen").setting);
    expect(first("standing-permission-withdrawn").permission).toBe(first("standing-permission-given").permission);
    expect(first("standing-ruling-withdrawn").ruling).toBe(first("standing-ruling-given").ruling);
    // An early approval and the approval itself are two, so the one taken back says which it is.
    const { of, early } = first("approval-withdrawn");
    expect(allOf("approval-given", entries).filter((given) => given.of === of && given.early === early).length).toBe(1);
    for (const [given, back] of [["setting-chosen", "setting-withdrawn"], ["standing-permission-given", "standing-permission-withdrawn"], ["standing-ruling-given", "standing-ruling-withdrawn"]] as const) {
      expect(Math.min(...at(back))).toBeGreaterThan(Math.min(...at(given)));
    }
  });

  test("a standing ruling is held in the principal's words, and one without them or without their direction is a damaged line", () => {
    const [index] = at("standing-ruling-given");
    const whole = index === undefined ? undefined : entries[index];
    if (index === undefined || whole === undefined) throw new Error("the sample holds no standing ruling");
    expect(first("standing-ruling-given").words).toBe("a failed charge is tried again once and then given up");
    for (const member of ["ruling", "words", "direction"]) expect(without(index, withMember(member, undefined))).toEqual(lostAt(index, whole, `entry.${member}`));
  });

  test("a run that was ended and opened again keeps both entries, and is closed a second time by another", () => {
    const [ended, closed] = at("run-closed");
    const [again] = at("run-opened-again");
    if (ended === undefined || closed === undefined || again === undefined) throw new Error("the sample ends no run and opens it again");
    expect([ended < again, again < closed]).toEqual([true, true]);
    // It says nothing but that, so a word beside it is none the format knows.
    expect(without(again, withMember("reason", "the bank came back"))).toMatchObject({ damaged: [{ line: lineOf(again), how: "wrong-shape", member: "entry.?" }] });
  });
});

describe("WHOSE", () => {
  test("a ruling on a decision and an instruction are the principal's with their direction, and the orchestrator's own where there is none", () => {
    expect(allOf("decision-ruled", entries).map(({ decision, direction }) => [String(decision), direction?.how ?? null])).toEqual([["D3", "waiting-reply"], ["D4", null], ["D5", "permission-prompt"], ["D5", "permission-prompt"], ["D6", null], ["D6", null]]);
    expect(allOf("instruction-given", entries).map(({ instruction, direction }) => [String(instruction), direction?.how ?? null])).toEqual([["I1", "permission-prompt"], ["I2", "permission-prompt"], ["I3", null], ["I4", null], ["I5", null]]);
  });

  test("neither is taken for the orchestrator's own where the direction is not said at all, or is said and is none", () => {
    for (const kind of ["decision-ruled", "instruction-given"] as const) {
      const all = withKind(kind);
      expect(all.length).toBeGreaterThan(1);
      for (const { index, whole } of all) {
        expect(without(index, withMember("direction", undefined))).toEqual(lostAt(index, whole, "entry.direction"));
        expect(without(index, withMember("direction", {}))).toEqual(lostAt(index, whole, "entry.direction.how"));
        // A typed command begins a run and resumes it, and rules on nothing.
        expect(without(index, withMember("direction", { how: "typed-command", said: "/bionic:canonical-sdlc payments" }))).toEqual(lostAt(index, whole, "entry.direction.how"));
        expect(without(index, withMember("direction", null)).damaged).toEqual([]);
      }
    }
  });

  test("what the principal alone may say is not written without their direction", () => {
    const theirs = entries.flatMap(({ entry }, index) => ("direction" in entry && !["decision-ruled", "instruction-given", "instruction-ended", "open-question-closed", "task-dropped", "landing-returned", "manual-action", "cause-resolved"].includes(entry.kind) ? [{ index, kind: entry.kind }] : []));
    expect(theirs.length).toBeGreaterThan(10);
    expect(theirs.filter(({ index }) => without(index, withMember("direction", null)).damaged.length === 0)).toEqual([]);
  });
});

describe("TOLD", () => {
  test("an instruction is shown to one agent, which its entry names by its id, and without one it is shown to nobody", () => {
    const { index, whole } = only("instruction-shown");
    const given = allOf("instruction-given", entries).map(({ instruction }) => String(instruction));
    expect(whole.entry).toEqual({ kind: "instruction-shown", instruction: idOf("instruction", "I3"), agent: idOf("agent", "a7f3c21") });
    expect(given).toContain("I3");
    for (const member of ["instruction", "agent"]) {
      for (const none of [undefined, null, ""]) expect(without(index, withMember(member, none))).toEqual(lostAt(index, whole, `entry.${member}`));
      expect(without(index, withMember(member, "x1")).damaged).toEqual([]);
    }
  });

  test("a pending action is acknowledged at the facts it had, so the same action at other facts is not", () => {
    const { index, whole } = only("pending-action-acknowledged");
    const [told] = allOf("pending-action-told", entries);
    expect(whole.entry).toMatchObject({ action: told?.action, about: told?.about, facts: "c3".repeat(32) });
    for (const none of [undefined, null, ""]) expect(without(index, withMember("facts", none))).toEqual(lostAt(index, whole, "entry.facts"));
    for (const member of ["action", "about", "reason"]) expect(without(index, withMember(member, undefined))).toEqual(lostAt(index, whole, `entry.${member}`));
    const { lost, damaged } = without(index, withMember("facts", "d4".repeat(32)));
    expect([lost, damaged]).toEqual([[whole], []]);
  });
});

// ---- the members entries gained after the record had some, and the entries that came with them

const COMMIT_OF = "1".repeat(40);
const WHOLE = { form: "yes-or-no", holds: [], undoing: "easy", undoingWhy: "a", principle: null, facts: ["none"], why: "b", changed: null, yes: "c", no: "d", recommends: "no", grants: [] } as const;

/** Each member an entry of this record may lack, with what it then reads as, a value it takes, and what is no value of it. */
const ADDED: readonly {
  readonly kind: Kind;
  readonly member: string;
  readonly absent: null | readonly never[];
  readonly takes: unknown;
  readonly refuses: readonly (readonly [unknown, string])[];
}[] = [
  {
    kind: "approval-given", member: "commit", absent: null, takes: COMMIT_OF,
    refuses: ["main", "HEAD", COMMIT_OF.slice(0, 12), "", 7, [COMMIT_OF], {}].map((wrong) => [wrong, ""] as const),
  },
  { kind: "approval-given", member: "number", absent: null, takes: "standing-4", refuses: ["", "standing.4", 4, [], {}].map((wrong) => [wrong, ""] as const) },
  { kind: "standing-permission-given", member: "words", absent: null, takes: "that one, yes", refuses: [7, [], {}].map((wrong) => [wrong, ""] as const) },
  {
    kind: "decision-put", member: "whole", absent: null, takes: WHOLE,
    refuses: [
      ...["as it was", 7, []].map((wrong) => [wrong, ""] as const), [{}, ".form"], [{ ...WHOLE, form: "a question" }, ".form"], [{ ...WHOLE, recommends: 1 }, ".recommends"], [{ ...WHOLE, measures: [] }, ".?"],
      [{ ...WHOLE, grants: [{ what: "approval", answer: 1, approval: "a", words: "b" }] }, ".grants[0].answer"], [{ ...WHOLE, grants: [{ what: "money", answer: "yes" }] }, ".grants[0].what"],
      [{ ...WHOLE, grants: [{ what: "allowance", answer: "yes", allowance: "patience", to: 2 }] }, ".grants[0].allowance"],
    ],
  },
  {
    kind: "decision-ruled", member: "settled", absent: null, takes: { how: "yes-or-no", answer: "no" },
    refuses: [...["yes", 7, []].map((wrong) => [wrong, ""] as const), [{ how: "option", option: "2" }, ".option"], [{ how: "yes-or-no", answer: "maybe" }, ".answer"], [{ how: "rejected" }, ".words"], [{ how: "own", rule: "a", cause: "b", belongs: "c", kept: null }, ".adds"]],
  },
  {
    kind: "opinion-given", member: "reason", absent: null, takes: "It builds what is there.",
    refuses: [7, [], {}].map((wrong) => [wrong, ""] as const),
  },
  {
    kind: "walk-recorded", member: "environments", absent: [], takes: ["staging"],
    refuses: [...["staging", null, 7, {}].map((wrong) => [wrong, ""] as const), [[7], "[0]"], [["staging", null], "[1]"]],
  },
  {
    kind: "evidence-recorded", member: "failed", absent: [], takes: ["tests/a.test.ts"],
    refuses: [...["tests/a.test.ts", null, 7, {}].map((wrong) => [wrong, ""] as const), [[7], "[0]"], [["tests/a.test.ts", null], "[1]"]],
  },
  {
    kind: "instruction-given", member: "own", absent: null, takes: { cause: "it is rounded twice", belongs: "the ledger", adds: 5, kept: null },
    refuses: [
      ["it is rounded twice", ""], [7, ""], [[], ""], [{ cause: "c", belongs: "b", adds: 5 }, ".kept"], [{ cause: "c", belongs: "b", adds: -5, kept: null }, ".adds"],
      [{ cause: "c", belongs: null, adds: 5, kept: null }, ".belongs"], [{ belongs: "b", adds: 5, kept: null }, ".cause"], [{ cause: "c", belongs: "b", adds: 5, kept: null, missed: "m" }, ".?"],
    ],
  },
  { kind: "instruction-given", member: "agent", absent: null, takes: "a7f3c21", refuses: ["", 7, [], {}].map((wrong) => [wrong, ""] as const) },
  {
    kind: "instruction-ended", member: "home", absent: null, takes: { is: "task", task: "T1" },
    refuses: [
      ["task", ""], [7, ""], [[], ""], [{}, ".is"], [{ is: "elsewhere" }, ".is"], [{ is: "task" }, ".task"], [{ is: "task", task: "" }, ".task"],
      [{ is: "requirement", requirement: " " }, ".requirement"], [{ is: "carried", path: "" }, ".path"], [{ is: "file", path: "a" }, ".?"],
    ],
  },
  {
    kind: "open-question-asked", member: "about", absent: null, takes: { is: "decision", decision: "D1" },
    refuses: [
      ["decision", ""], [7, ""], [[], ""], [{}, ".is"], [{ is: "elsewhere" }, ".is"], [{ is: "decision" }, ".decision"], [{ is: "approval", approval: "design" }, ".changes"],
      [{ is: "approval", approval: "design", changes: "brief" }, ".changes"], [{ is: "approval", approval: " ", changes: null }, ".approval"], [{ is: "limit", task: null }, ".task"],
      [{ is: "cause", review: "c3".repeat(32), cause: -1 }, ".cause"], [{ is: "waiver", of: "" }, ".of"], [{ is: "criterion", criterion: "" }, ".criterion"], [{ is: "held-merge", task: "T1" }, ".?"],
    ],
  },
  { kind: "criterion-test-changed", member: "why", absent: null, takes: "the test was split", refuses: ["", " ", 7, [], {}].map((wrong) => [wrong, ""] as const) },
  { kind: "opinion-given", member: "stands", absent: null, takes: "src/queue.ts:12", refuses: [7, [], {}].map((wrong) => [wrong, ""] as const) },
  { kind: "open-question-closed", member: "reason", absent: null, takes: "it is gone", refuses: ["", " ", 7, [], {}].map((wrong) => [wrong, ""] as const) },
  ...(["instruction-ended", "open-question-closed", "landing-returned", "manual-action"] as const).map((kind) => ({
    kind, member: "direction", absent: null, takes: { how: "waiting-reply", reply: "r-0009", said: "yes" },
    refuses: [["yes", ""], [7, ""], [[], ""], [{}, ".how"], [{ how: "typed-command", said: "yes" }, ".how"], [{ how: "permission-prompt", call: 7 }, ".call"]] as const,
  })),
];

describe("ADDED-LATER", () => {
  const absentOf = (kind: string, name: string): unknown => ADDED.find((one) => one.kind === kind && one.member === name)?.absent;

  /** The sample as a build that had none of these members wrote it, and how many values that were not the default went with them. */
  function older(): { readonly bytes: Uint8Array; readonly read: readonly unknown[]; readonly lost: number } {
    let lost = 0;
    const lines = textOf(bytes).split("\n").map((line) => {
      if (line === "") return line;
      const kept = objectOf(JSON.parse(line) as unknown);
      const entry = objectOf(kept["entry"]);
      const gone = ADDED.filter(({ kind }) => entry["kind"] === kind);
      lost += gone.filter(({ member, absent }) => JSON.stringify(entry[member]) !== JSON.stringify(absent)).length;
      return JSON.stringify({ ...kept, entry: Object.fromEntries(Object.entries(entry).filter(([name]) => !gone.some(({ member }) => member === name))) });
    });
    const read = entries.map((whole) => {
      const filled = Object.keys(whole.entry).map((name) => [name, absentOf(whole.entry.kind, name)] as const).filter(([, absent]) => absent !== undefined);
      return { ...whole, entry: { ...whole.entry, ...Object.fromEntries(filled) } };
    });
    return { bytes: bytesOf(lines.join("\n")), read, lost };
  }

  test("an entry written before them reads, each member as its default, and nothing else of the record is lost", () => {
    const { bytes: old, read, lost } = older();
    // The sample holds a value of each, so what is read below is the default and not what was there.
    expect(lost).toBeGreaterThanOrEqual(ADDED.length);
    const record = held(runRecord, old);
    expect<unknown>(record).toEqual({ found: true, entries: read, damaged: [] });
    for (const { kind, member, absent } of ADDED) {
      const of = record.entries.filter(({ entry }) => entry.kind === kind);
      expect(of.length).toBeGreaterThan(0);
      for (const { entry } of of) expect(objectOf(entry)[member]).toEqual(absent);
    }
  });

  for (const { kind, member, takes, refuses } of ADDED) {
    test(`${kind}.${member}: a value of another kind is a damaged line that names the member`, () => {
      const all = withKind(kind);
      expect(all.length).toBeGreaterThan(0);
      for (const { index, whole } of all) {
        for (const [wrong, at] of refuses) expect(without(index, withMember(member, wrong))).toEqual(lostAt(index, whole, `entry.${member}${at}`));
        expect(without(index, withMember(member, takes)).damaged).toEqual([]);
      }
    });

    test(`${kind}.${member}: one under another name is not taken for absent, and no entry is written without it`, () => {
      const { index, whole } = only(kind);
      expect(without(index, (line) => {
        const { [member]: value, ...rest } = objectOf(line["entry"]);
        return { ...line, entry: { ...rest, [`${member}s`]: value } };
      })).toEqual(lostAt(index, whole, "entry.?"));

      const { [member]: _, ...entry } = objectOf(whole.entry);
      expect(write(runRecord, whole)).toContain(`"${member}":`);
      expect(() => writeAny(runRecord, [{ ...whole, entry }])).toThrow(`no run-record: its member entry.${member} is not as the format says`);
    });
  }

  test("the compiler holds each to its type, and none may be left out of an entry that is written", () => {
    expectTypeOf<Of<"approval-given">["commit"]>().toEqualTypeOf<Id<"commit"> | null>();
    expectTypeOf<Of<"walk-recorded">["environments"]>().toEqualTypeOf<readonly string[]>();
    expectTypeOf<Of<"evidence-recorded">["failed"]>().toEqualTypeOf<readonly string[]>();
    expectTypeOf<Omit<Of<"approval-given">, "commit">>().not.toExtend<RunEntry["entry"]>();
    expectTypeOf<Omit<Of<"walk-recorded">, "environments">>().not.toExtend<RunEntry["entry"]>();
    expectTypeOf<Omit<Of<"evidence-recorded">, "failed">>().not.toExtend<RunEntry["entry"]>();
  });
});

describe("DIAGNOSIS-AND-CAUSE", () => {
  /** That each member, set to each of these, loses the line and is named. */
  function refuses(kind: Kind, wrong: Readonly<Record<string, readonly unknown[]>>): void {
    const { index, whole } = only(kind);
    expect(Object.keys(wrong)).toEqual(Object.keys(whole.entry).filter((name) => name !== "kind"));
    for (const [member, all] of Object.entries(wrong)) {
      for (const one of [undefined, ...all]) expect(without(index, withMember(member, one))).toEqual(lostAt(index, whole, `entry.${member}`));
    }
  }

  test("a diagnosis is the question, why the last fix missed, the cause, where it belongs, the minutes it adds, what was decided, and why that was kept over an objection", () => {
    const all = allOf("diagnosis-recorded", entries);
    expect(all.map(({ question, adds, kept, decided }) => [question, adds, kept, decided])).toEqual([
      ["adversarial", 45, null, "send a charge from one function"],
      ["structure", 0, "the design it names would lose the currency", "round where the amount is made"],
    ]);
    expect(all[0]).toMatchObject({ missed: "the fix bounded one path to the bank", cause: "two paths send a charge", belongs: "the module that sends" });
  });

  test("a diagnosis without one of its members, or with one of another kind, is a damaged line", () => {
    refuses("diagnosis-recorded", {
      question: [null, 7], missed: [null, 7], cause: [null, 7], belongs: [null, 7],
      adds: [null, "45", -1, 1.5], kept: [7, false], decided: [null, 7, "", " \n"],
    });
  });

  test("a cause is linked to one task and given a sentence by the review and its number", () => {
    const [link] = allOf("cause-linked", entries);
    const [given] = allOf("cause-sentence-given", entries);
    expect(link).toEqual({ kind: "cause-linked", review: idOf("digest", "18".repeat(32)), cause: 2, task: idOf("task", "T9") });
    expect(given).toEqual({ kind: "cause-sentence-given", review: idOf("digest", "18".repeat(32)), cause: 2, sentence: "A refund can be a cent short in one currency." });
    const review = [null, "", "18".repeat(16), "review-1.md"];
    const cause = [null, "2", -1, 1.5];
    refuses("cause-linked", { review, cause, task: [null, "", "../T9", 9] });
    refuses("cause-sentence-given", { review, cause, sentence: [null, "", " \t\n", 7] });
  });

  test("none of the three carries the principal's direction, so none is taken for their word", () => {
    for (const kind of ["diagnosis-recorded", "cause-linked", "cause-sentence-given"] as const) {
      const { index, whole } = only(kind);
      expect(without(index, withMember("direction", { how: "permission-prompt", call: "toolu_01Sample0012" }))).toEqual(lostAt(index, whole, "entry.?"));
    }
  });
});
