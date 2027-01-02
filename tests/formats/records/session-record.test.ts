// The session's record, held to what a rule takes from it: that the shell was seen to report a failure, what was seen before an agent
// started, and who may be stopped. What holds for every format is in formats.test.ts and unread.test.ts.
import "../../preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import type { ReadinessProbe } from "../../../payload/ts/domain/agents/types.ts";
import type { ShownFailure } from "../../../payload/ts/domain/evidence/types.ts";
import { type SessionEntry, sessionRecord } from "../../../payload/ts/formats/records/session-record.ts";
import { bytesOf, idOf, objectOf, textOf } from "../samples.ts";
import { held, lostAt, sampleOf, withHead, withMember } from "./changed.ts";

const { bytes, entries, without } = sampleOf(sessionRecord);
type Kind = SessionEntry["entry"]["kind"];
type Of<K extends Kind> = Extract<SessionEntry["entry"], { readonly kind: K }>;
interface Found<K extends Kind> {
  readonly index: number;
  readonly whole: SessionEntry;
  readonly entry: Of<K>;
}
/** The entries of one kind. A kind the sample has none of is a fault of the case. */
function allOf<K extends Kind>(kind: K): readonly Found<K>[] {
  const isIt = (entry: SessionEntry["entry"]): entry is Of<K> => entry.kind === kind;
  const found = entries.flatMap((whole, index) => (isIt(whole.entry) ? [{ index, whole, entry: whole.entry }] : []));
  if (found.length === 0) throw new Error(`the sample has no ${kind}`);
  return found;
}
/** Each value is refused at the member's place, and the last one reads, so it is the value that is refused and not the change. */
function refused<K extends Kind>({ index, whole }: Found<K>, member: string, wrong: readonly unknown[], right: unknown): void {
  for (const value of wrong) expect(without(index, withMember(member, value))).toEqual(lostAt(index, whole, `entry.${member}`));
  expect(without(index, withMember(member, right)).damaged).toEqual([]);
}

describe("SHOWN-FAILURE", () => {
  test("a shown failure names the shell call that was reported as failed, and without one it is a damaged line", () => {
    for (const one of allOf("failure-shown")) {
      expect(one.entry).toEqual({ kind: "failure-shown", shellCall: idOf("tool-call", "toolu_01Sample0042"), exitLine: "Exit code 1" });
      expect(one.whole.call).toBe(one.entry.shellCall);
      refused(one, "shellCall", [undefined, null, ""], "toolu_2");
      refused(one, "exitLine", [undefined, null], "Exit code 2");
    }
  });

  test("the command that must fail was reported once as passed and once as failed, each after the intent of the same call", () => {
    const intended = allOf("failing-command-intended");
    const reported = allOf("failing-command-reported");
    expect(reported.map(({ entry }) => entry.as)).toEqual(["passed", "failed"]);
    for (const one of reported) {
      const before = intended.filter(({ entry }) => entry.shellCall === one.entry.shellCall);
      expect(before.map(({ index }) => index < one.index)).toEqual([true]);
      // That nothing was reported is no third word: then there is no entry.
      refused(one, "as", [undefined, null, "", "not-reported"], "passed");
      refused(one, "shellCall", [undefined, null, ""], "toolu_2");
    }
    for (const one of intended) refused(one, "shellCall", [undefined, null, ""], "toolu_2");
    // The shell's two ways of showing a failure are two kinds of entry, and a rule that says which it was has the call of either.
    expectTypeOf<Of<"failure-shown">["shellCall"]>().toEqualTypeOf<Extract<ShownFailure, { readonly shown: true }>["call"]>();
    expectTypeOf<Of<"failing-command-reported">["shellCall"]>().toEqualTypeOf<Extract<ShownFailure, { readonly shown: true }>["call"]>();
  });
});

describe("REFUSED", () => {
  test("one from before the action and the words were kept reads with neither, and one that holds a value of another sort is damaged", () => {
    const [first, second] = allOf("refused");
    if (first === undefined || second === undefined) throw new Error("the sample has no two refusals");
    expect([first.entry.action?.toString(), first.entry.said.length, second.entry.action, second.entry.said]).toEqual(["git push --force origin main", first.entry.rules.length, null, []]);
    const older = held(sessionRecord, bytesOf(textOf(bytes).replace(/,"action":(?:"[^"]*"|null),"said":\[[^\]]*\]/g, "")));
    expect(older.damaged).toEqual([]);
    const isRefused = ({ entry }: SessionEntry): boolean => entry.kind === "refused";
    expect(older.entries.filter(isRefused)).toEqual([first, second].map(({ whole, entry }) => ({ ...whole, entry: { ...entry, action: null, said: [] } })));
    for (const wrong of [7, ["git push"]]) expect(without(first.index, withMember("action", wrong))).toEqual(lostAt(first.index, first.whole, "entry.action"));
    expect(without(first.index, withMember("said", "no"))).toEqual(lostAt(first.index, first.whole, "entry.said"));
    expect(without(first.index, withMember("said", [7]))).toEqual(lostAt(first.index, first.whole, "entry.said[0]"));
  });
});

describe("AGENT-LIST", () => {
  test("an agent's entry keeps the name its call gave it, or says that it gave none, and one that says neither is damaged", () => {
    const started = allOf("agent-started");
    expect(started.map(({ entry }) => entry.name)).toEqual(["T4-writer", null]);
    for (const one of started) refused(one, "name", [undefined, 4], one.entry.name === null ? "T5-writer" : null);
  });

  test("more time, more files and a taking over are entries of their own, each of an agent's call", () => {
    expect(allOf("agent-time-extended").map(({ entry }) => entry.minutes)).toEqual([45, null]);
    expect(allOf("agent-files-added").map(({ entry }) => entry.files)).toEqual([["src/refunds.ts", "tests/refunds/"]]);
    for (const kind of ["agent-time-extended", "agent-files-added", "agent-adopted"] as const) {
      for (const one of allOf(kind)) refused<typeof kind>(one, "agentCall", [undefined, null, ""], "toolu_2");
    }
    for (const one of allOf("agent-files-added")) refused(one, "files", [undefined, null, "src/refunds.ts"], ["src/refunds.ts"]);
  });

  test("an agent taken over names the session whose record holds its entry, which is not the one it is taken into", () => {
    for (const one of allOf("agent-adopted")) {
      expect(one.entry.from).not.toBe(one.whole.session);
      // The entry stands in that record alone, so nothing of it is said again.
      expect(Object.keys(one.entry)).toEqual(["kind", "agentCall", "from", "reason"]);
      refused(one, "from", [undefined, null, ""], "s2");
    }
  });

  test("an agent's start with no id marks the session and names no agent, and is not the same as agents that cannot be told apart", () => {
    const [mark] = allOf("agent-started-without-id");
    const [apart] = allOf("agents-not-told-apart");
    if (mark === undefined || apart === undefined) throw new Error("the sample lacks one of the two");
    expect(mark.entry).toEqual({ kind: "agent-started-without-id" });
    // It holds until the core is started again, so which core wrote it is always said.
    expect(without(mark.index, withHead("core", null))).toEqual(lostAt(mark.index, mark.whole, "core"));
    expect(without(mark.index, withMember("agent", ""))).toEqual(lostAt(mark.index, mark.whole, "entry.?"));
    refused(apart, "agent", [undefined, null, ""], "a7");
  });

  test("a request that an agent stop says whether the agent was on the agent list, and without that it is no request", () => {
    const requests = allOf("stop-requested");
    expect(requests.map(({ entry }) => entry.listed)).toEqual([true, false]);
    for (const one of requests) refused(one, "listed", [undefined, null, "", 0], !one.entry.listed);
  });
});

describe("READINESS", () => {
  test("what was seen before an agent starts is kept as it was seen, and the type of it is the domain's", () => {
    expectTypeOf<Omit<Of<"readiness-probed">, "kind">>().toEqualTypeOf<Omit<ReadinessProbe, "at">>();
    expect(allOf("readiness-probed").map(({ entry }) => entry.canWrite)).toEqual([{ project: true, stateFolder: false }, { project: true, stateFolder: true }]);
  });

  test("what could not be read is null, which is no figure and no permission", () => {
    const [unread, whole] = allOf("readiness-probed");
    if (unread === undefined || whole === undefined) throw new Error("the sample lacks one of the two");
    const { kind: _, canWrite: __, ...rest } = unread.entry;
    expect(new Set(Object.values(rest))).toEqual(new Set([null]));
    for (const member of Object.keys(rest)) {
      expect(without(whole.index, withMember(member, undefined))).toEqual(lostAt(whole.index, whole.whole, `entry.${member}`));
      expect(without(whole.index, withMember(member, null)).damaged).toEqual([]);
    }
    // Whether the two places can be written is always known: a try that failed is a no.
    refused(whole, "canWrite", [undefined, null], { project: false, stateFolder: false });
    for (const wrong of [null, undefined]) {
      expect(without(whole.index, withMember("canWrite", { project: true, stateFolder: wrong }))).toEqual(lostAt(whole.index, whole.whole, "entry.canWrite.stateFolder"));
    }
  });
});

test("the entry of a core that starts names the process that started it and that process's program", () => {
  for (const one of allOf("core-started")) {
    expect(one.entry.startedBy.program).toBe("claude");
    expect(one.entry.startedBy.process).not.toEqual(one.whole.core);
    for (const member of ["process", "program"]) {
      const { [member]: _, ...lacking } = objectOf(one.entry.startedBy);
      expect(without(one.index, withMember("startedBy", lacking))).toEqual(lostAt(one.index, one.whole, `entry.startedBy.${member}`));
    }
  }
});
