// The run's record, held to what the principal's direction rests on: a question counts as put only with all that was shown of it, and a
// run's orchestrator is named only with the direction that named it. What holds for every format is in formats.test.ts and unread.test.ts.
import "../../preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import { succeeded } from "../../../payload/ts/core/result.ts";
import { type DamagedLine, read, type RecordRead, write } from "../../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../../payload/ts/formats/records/run-record.ts";
import { bytesOf, idOf, joined, jsonOf, objectOf, samplesOf, writeAny } from "../samples.ts";

const [sample] = samplesOf(runRecord);
if (sample === undefined) throw new Error("the run's record has no sample");

/** What a record holds. One that gives an error is a fault of the case. */
function held(bytes: Uint8Array): RecordRead<RunEntry> {
  const record = read(runRecord, succeeded(bytes));
  if (!record.ok) throw new Error(`no record: ${JSON.stringify(record.error)}`);
  return record.value;
}
const { entries } = held(sample.bytes);
const lines = jsonOf(runRecord, sample);

type Kind = RunEntry["entry"]["kind"];
type Of<K extends Kind> = Extract<RunEntry["entry"], { readonly kind: K }>;
const isOf = <K extends Kind>(kind: K) => (entry: RunEntry["entry"]): entry is Of<K> => entry.kind === kind;
const allOf = <K extends Kind>(kind: K, of: readonly RunEntry[]): readonly Of<K>[] => of.map(({ entry }) => entry).filter(isOf(kind));
/** The waiting replies that are marked shown. */
const shown = (of: readonly RunEntry[]): ReadonlySet<string> => new Set(allOf("reply-shown", of).map(({ reply }) => reply));

/** What a change of the sample did: the entries that are no longer read, and the lines named as damaged. */
interface Changed {
  readonly lost: readonly RunEntry[];
  readonly damaged: readonly DamagedLine[];
}
/** Reads the sample with one entry changed. */
function without(index: number, change: (line: Readonly<Record<string, unknown>>) => unknown): Changed {
  const line = lines[index];
  if (line === undefined) throw new Error(`the sample has no entry ${index}`);
  const record = held(line.put(JSON.stringify(change(objectOf(JSON.parse(line.json) as unknown)))));
  const kept = new Set(record.entries.map((entry) => JSON.stringify(entry)));
  return { lost: entries.filter((entry) => !kept.has(JSON.stringify(entry))), damaged: record.damaged };
}
/** Each entry of the sample has an empty line before it. */
const lineOf = (index: number): number => 2 * index + 2;
const lostAt = (index: number, whole: RunEntry, member: string): Changed => ({ lost: [whole], damaged: [{ line: lineOf(index), how: "wrong-shape", member }] });
/** The entry of a line with one member set, or left out where it is undefined. */
const withMember = (name: string, value: unknown) => (line: Readonly<Record<string, unknown>>): unknown => ({ ...line, entry: { ...objectOf(line["entry"]), [name]: value } });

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
    expect(shown(held(writeAny(runRecord, [...entries, ...entries])).entries)).toEqual(shown(entries));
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
      const at = (member: string): Changed => lostAt(index, whole, member);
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
    const record = held(joined([before, cut, after]));
    expect(record).toEqual({ found: true, entries, damaged: [{ line: lineOf(at), how: "not-json" }] });
    expect(shown(record.entries)).toEqual(shown(entries));
  });
});

describe("ORCHESTRATOR-NAMED", () => {
  test("a run's orchestrator is named with the principal's direction that named it, and without one the line is damaged", () => {
    const index = entries.findIndex(({ entry }) => entry.kind === "orchestrator-named");
    const whole = entries[index];
    if (whole === undefined) throw new Error("the sample names no orchestrator");
    expect(whole.entry).toEqual({ kind: "orchestrator-named", session: idOf("session", "0b5f8f0e-7d1c-4a57-9a53-1f0f5d0c6a11"), direction: { how: "typed-command", said: "/bionic:canonical-sdlc payments" } });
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
    expectTypeOf<HowOf<"cause-resolved">>().toEqualTypeOf<"permission-prompt">();
    expectTypeOf<HowOf<"orchestrator-named">>().toEqualTypeOf<"typed-command" | "permission-prompt">();
    expectTypeOf<HowOf<"halt-given">>().toEqualTypeOf<"waiting-reply" | "permission-prompt">();
  });
});
