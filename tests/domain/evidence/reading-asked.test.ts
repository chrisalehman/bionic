// What the next reading of a question covers, which page waits to be recorded, and what a review of the structure is asked of the
// orchestrator's own decisions.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import { ownCallsSince, type PageNow, rangeToRead, waitsToBeRecorded } from "../../../payload/ts/domain/evidence/reading-asked.ts";
import type { RunState } from "../../../payload/ts/domain/run/types.ts";
import { bytesOf, idOf } from "../../formats/samples.ts";
import { at } from "../../support/rule-cases.ts";

test("where nobody knows at which commit the run began, the range has no beginning and is not taken for the whole", () => {
  expect(rangeToRead({ question: "evidence", links: [], wholeToo: false, branch: [], isUnread: false })).toEqual({ question: "evidence", from: null, scope: "piece", confirms: null });
});

describe("RECORDED", () => {
  const COMMIT = idOf("commit", "ab".repeat(20));
  const [NOW, BEFORE] = [digestOf(bytesOf("now")), digestOf(bytesOf("before"))] as const;
  const page = ({ question = "evidence", result = "pass", to = COMMIT }: { readonly question?: string; readonly result?: string; readonly to?: string }): PageNow => ({ digest: NOW, range: { from: "0000000", to }, head: [{ name: "question", says: question }, { name: "result", says: result }] });
  const CASES: Readonly<Record<string, readonly [PageNow, Parameters<typeof waitsToBeRecorded>[2], boolean]>> = {
    "a page nobody recorded": [page({}), [], true],
    "a page that is recorded as it stands": [page({ to: "1111111" }), [{ digest: NOW, commit: COMMIT }], false],
    "a page that was put right since it was recorded": [page({ to: "ABABABA" }), [{ digest: BEFORE, commit: COMMIT }], false],
    "a page with one more reading than was recorded": [page({ to: "1111111" }), [{ digest: BEFORE, commit: COMMIT }], true],
    "a page whose range ends in two letters a recorded commit begins with": [page({ to: "ab" }), [{ digest: BEFORE, commit: COMMIT }], true],
    "a page whose range ends in one letter fewer than name a commit": [page({ to: "ababab" }), [{ digest: BEFORE, commit: COMMIT }], true],
    "a page of a reading whose range is not understood": [{ ...page({}), range: null }, [{ digest: BEFORE, commit: COMMIT }], true],
    "a page that is still written": [page({ result: "" }), [], false],
    "a page on another question": [page({ question: "structure" }), [], false],
  };
  for (const [what, [now, recorded, waits]] of Object.entries(CASES)) test(`${what} ${waits ? "waits to be recorded" : "does not wait"}`, () => { expect(waitsToBeRecorded(now, "evidence", recorded)).toBe(waits); });
});

describe("CALLS", () => {
  const PROMPT = { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } as const;
  const decision = (id: string, second: number, direction: typeof PROMPT | null): readonly [ReturnType<typeof idOf<"decision">>, RunState["decisions"] extends ReadonlyMap<infer _, infer One> ? One : never] => {
    const name = idOf("decision", id);
    return [name, { at: at(1), decision: name, question: `How deep is ${id}?`, options: [], recommended: null, whole: null, isAsked: true, earlier: [], ruled: { at: at(second), decision: name, ruling: "deep", settled: null, direction } }];
  };
  const instruction = (id: string, second: number, direction: typeof PROMPT | null): RunState["instructions"][number] =>
    ({ at: at(second), instruction: idOf("instruction", id), words: `say ${id}`, task: null, direction, agent: null, own: null, shownTo: new Set(), settled: null });
  const run = {
    decisions: new Map([decision("D1", 9, null), decision("D2", 11, null), decision("D3", 12, PROMPT)]), instructions: [instruction("i1", 9, null), instruction("i2", 10, null), instruction("i3", 11, PROMPT)],
  };
  test("what the orchestrator decided with nobody's word since the approval is told, and nothing where the plan was not approved", () => {
    expect(ownCallsSince(run, at(10))).toEqual([{ id: "D2", says: "How deep is D2? deep" }, { id: "i2", says: "say i2" }]);
    expect(ownCallsSince(run, null)).toEqual([]);
  });
});
