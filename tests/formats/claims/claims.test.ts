// What the claimed names and the copies of documents must hold beyond what every format does: that all who try for one thing try one
// name, that two things never share a name, and that a claim says who holds it. That each reads and writes its file as every format
// does stands in ../../formats.test.ts and ../../unread.test.ts.
import "../../preload.ts";
import { describe, expect, expectTypeOf, test } from "bun:test";
import type { Id, OwningFolder, ProcessIdentity } from "../../../payload/ts/core/ids.ts";
import { succeeded } from "../../../payload/ts/core/result.ts";
import { digestOf } from "../../../payload/ts/core/text/digest.ts";
import { agentJoin } from "../../../payload/ts/formats/claims/agent-join.ts";
import { type CloseOutCall, closeOutCall } from "../../../payload/ts/formats/claims/close-out-call.ts";
import { consentUse } from "../../../payload/ts/formats/claims/consent-use.ts";
import { consents } from "../../../payload/ts/formats/claims/consents.ts";
import { documentCopy } from "../../../payload/ts/formats/claims/document-copy.ts";
import { overrideUse } from "../../../payload/ts/formats/claims/override-use.ts";
import { replyUse } from "../../../payload/ts/formats/claims/reply-use.ts";
import { runBegun } from "../../../payload/ts/formats/claims/run-begun.ts";
import { stopRequestUse } from "../../../payload/ts/formats/claims/stop-request-use.ts";
import { toolCallClaim } from "../../../payload/ts/formats/claims/tool-call-claim.ts";
import { type IdsOf, type OneUseFormat, pathOf, type Place, read, type RecordFormat } from "../../../payload/ts/formats/format.ts";
import { type RunEntry, runRecord } from "../../../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../../payload/ts/formats/records/session-record.ts";
import { toolCall } from "../../../payload/ts/formats/records/tool-call.ts";
import { isObject } from "../../../payload/ts/formats/shape.ts";
import { bytesOf, idOf, jsonOf, objectOf, samplesOf, textOf } from "../samples.ts";

/** `system/` alone proves a folder is bionic's. Here none is there, and a value with its members stands for one. */
const store = ((): OwningFolder => {
  const isFolder = (one: unknown): one is OwningFolder => isObject(one);
  const folder = { kind: "protected-store", path: "/home/sample" };
  if (!isFolder(folder)) throw new Error("no folder");
  return folder;
})();
const pathIn = <Kind extends string>(place: Place<Kind>, ids: IdsOf<NoInfer<Kind>>): string => pathOf(store, place, ids).names.join("/");

/** The entries of a record's sample. */
function entriesOf<T>(format: RecordFormat<T>): readonly T[] {
  return samplesOf(format).flatMap(({ bytes }) => {
    const record = read(format, succeeded(bytes));
    if (!record.ok || record.value.damaged.length > 0) throw new Error(`the sample of ${format.name} does not read whole`);
    return record.value.entries;
  });
}
type InRun<Kind extends string> = Extract<RunEntry["entry"], { readonly kind: Kind }>;
type InSession<Kind extends string> = Extract<SessionEntry["entry"], { readonly kind: Kind }>;
function first<T extends { readonly kind: string }, Kind extends T["kind"]>(entries: readonly T[], kind: Kind): Extract<T, { readonly kind: Kind }> {
  const isIt = (one: T): one is Extract<T, { readonly kind: Kind }> => one.kind === kind;
  const found = entries.find(isIt);
  if (found === undefined) throw new Error(`no sample of the entry ${kind}`);
  return found;
}

const [run, otherRun, session, otherSession] = [idOf("run", "wave-02"), idOf("run", "wave-03"), idOf("session", "s1"), idOf("session", "s2")];
const inRun = entriesOf(runRecord).map(({ entry }) => entry);
const inSession = entriesOf(sessionRecord).map(({ entry }) => entry);

describe("CLAIMS", () => {
  test("what is used up is named by what its record says of it, so all who read that record try one name", () => {
    const reply: InRun<"reply-awaited"> = first(inRun, "reply-awaited");
    const request: InSession<"stop-requested"> = first(inSession, "stop-requested");
    const agent: InSession<"agent-started"> = first(inSession, "agent-started");
    const ended: InRun<"close-out-call-ended"> = first(inRun, "close-out-call-ended");
    const [consent] = entriesOf(consents);
    const { direction }: InRun<"override-given"> = first(inRun, "override-given");
    if (consent === undefined) throw new Error("the samples hold no consent");

    expect([
      pathIn(overrideUse.place, { "tool-call": direction.call }),
      pathIn(replyUse.place, { run, reply: reply.reply }),
      pathIn(stopRequestUse.place, { session, "stop-request": request.request }),
      pathIn(agentJoin.place, { "tool-call": agent.agentCall }),
      pathIn(consentUse.place, { consent: consent.consent }),
      pathIn(closeOutCall.place, { run, "close-out": ended.closeOut }),
      pathIn(runBegun.place, { run }),
    ]).toEqual([
      "overrides/toolu_01Sample0012/used.json",
      "runs/wave-02/replies/r-0007/used.json",
      "sessions/s1/stop-requests/s-0002/used.json",
      "agents/toolu_01Sample0031/joined.json",
      "consents/c-0001/used.json",
      "runs/wave-02/close-out/1/call.json",
      "runs/wave-02/begun.json",
    ]);
  });

  test("a reply of one run and a stop request of one session leave those of the same id in another unused", () => {
    const [reply, request] = [idOf("reply", "r-1"), idOf("stop-request", "s-1")];
    expect(pathIn(replyUse.place, { run, reply })).not.toBe(pathIn(replyUse.place, { run: otherRun, reply }));
    expect(pathIn(stopRequestUse.place, { session, "stop-request": request })).not.toBe(pathIn(stopRequestUse.place, { session: otherSession, "stop-request": request }));
  });

  test("the same action overridden again is another override, because another call gave it", () => {
    const given = first(inRun, "override-given");
    const used = samplesOf(overrideUse).map(({ bytes }) => read(overrideUse, succeeded(bytes)));
    // The use carries the key it was given for, which is the same both times, so the key alone could be used only once.
    expect(used).toMatchObject([{ ok: true, value: { found: true, value: { key: given.key } } }]);
    const [once, again] = ["toolu_1", "toolu_2"].map((call) => pathIn(overrideUse.place, { "tool-call": idOf("tool-call", call) }));
    expect(once).not.toBe(again);
  });

  test("a use says which tool call went on by it, and a reply that was typed says that none did", () => {
    const callsOf = (format: OneUseFormat<{ readonly call: Id<"tool-call"> | null }>): readonly unknown[] => samplesOf(format).map(({ bytes }) => {
      const use = read(format, succeeded(bytes));
      return use.ok && use.value.found ? use.value.value.call : use;
    });
    // `.call` stands before `.json` in the order of the samples.
    expect([overrideUse, consentUse, stopRequestUse, replyUse].map(callsOf)).toEqual([["toolu_01Sample0061"], ["toolu_01Sample0062"], ["toolu_01Sample0064"], ["toolu_01Sample0065", null]]);
  });

  test("a tool call's file is taken under its call's id, and taking it leaves the file as it is", () => {
    const ids = { "tool-call": idOf("tool-call", "toolu_1") };
    expect([pathIn(toolCall.place, ids), pathIn(toolCallClaim.place, ids)]).toEqual(["calls/toolu_1/call.json", "calls/toolu_1/taken.json"]);
  });

  test("a call of the close-out is named by its run and its count: two at once try one name, and the next count is a new one", () => {
    const at = (of: Id<"run">, count: number): string => pathIn(closeOutCall.place, { run: of, "close-out": idOf("close-out", String(count)) });
    expect([at(run, 1), at(run, 2), at(otherRun, 1)]).toEqual(["runs/wave-02/close-out/1/call.json", "runs/wave-02/close-out/2/call.json", "runs/wave-03/close-out/1/call.json"]);
  });

  test("the claim of the close-out holds its tool call and the core that runs it, and one that lacks any of them is damaged and no claim of nobody's", () => {
    expectTypeOf<CloseOutCall["call"]>().toEqualTypeOf<Id<"tool-call">>();
    expectTypeOf<CloseOutCall["core"]>().toEqualTypeOf<ProcessIdentity>();
    const [sample] = samplesOf(closeOutCall);
    if (sample === undefined) throw new Error("no sample");
    expect(read(closeOutCall, succeeded(sample.bytes))).toMatchObject({ ok: true, value: { found: true, value: { call: "toolu_01Sample0060", core: { pid: 4211, startedAt: "2027-01-04T09:00:02Z" } } } });

    const whole = objectOf(JSON.parse(textOf(sample.bytes)) as unknown);
    const core = objectOf(whole["core"]);
    const lacking = [["call", { ...whole, call: null }], ["core", { ...whole, core: null }], ["core.pid", { ...whole, core: { startedAt: core["startedAt"] } }], ["core.startedAt", { ...whole, core: { pid: core["pid"] } }]] as const;
    for (const [member, value] of lacking) {
      expect(read(closeOutCall, succeeded(bytesOf(JSON.stringify(value))))).toEqual({ ok: false, error: { why: "damaged", format: "close-out-call", how: "wrong-shape", member } });
    }
  });
});

describe("CONSENTS", () => {
  test("a yes is the one given at the permission prompt: a line that says it was typed is damaged", () => {
    const [sample] = samplesOf(consents);
    const [line] = sample === undefined ? [] : jsonOf(consents, sample);
    if (line === undefined) throw new Error("no sample");
    const said = objectOf(JSON.parse(line.json) as unknown);
    const readWith = (direction: unknown) => read(consents, succeeded(line.put(JSON.stringify({ ...said, direction }))));
    expect(readWith({ how: "permission-prompt", call: "toolu_1" })).toMatchObject({ ok: true, value: { damaged: [] } });
    for (const typed of [{ how: "waiting-reply", reply: "r-0007", said: "remove" }, { how: "typed-command", said: "/bionic:remove" }]) {
      expect(readWith(typed)).toMatchObject({ ok: true, value: { damaged: [{ line: 2, how: "wrong-shape", member: "direction.how" }] } });
    }
  });

  test("a yes whose line is damaged is no yes: it is listed by its line beside the others, and nothing of it comes out", () => {
    const [sample] = samplesOf(consents);
    if (sample === undefined) throw new Error("no sample");
    const all = entriesOf(consents).map(({ consent }) => consent);
    expect(all).toEqual(["c-0001", "c-0002", "c-0003"].map((one) => idOf("consent", one)));
    const second = jsonOf(consents, sample)[1];
    if (second === undefined) throw new Error("no second line");
    for (const [broken, damage] of [
      [second.json.slice(0, -20), { how: "not-json" }],
      // One that does not say how the principal gave it.
      [second.json.replace("\"how\":\"permission-prompt\"", "\"how\":\"said-so\""), { how: "wrong-shape", member: "direction.how" }],
    ] as const) {
      expect(broken).not.toBe(second.json);
      const record = read(consents, succeeded(second.put(broken)));
      if (!record.ok) throw new Error("the record does not read");
      expect(record.value.entries.map(({ consent }) => consent)).toEqual(all.filter((one) => one !== "c-0002"));
      expect(record.value.damaged).toEqual([{ line: 4, ...damage }]);
    }
  });
});

describe("COPIES", () => {
  const copyOf = (kept: Uint8Array, approved: Uint8Array) => read(documentCopy, succeeded(kept), digestOf(approved));

  test("a copy is asked for by the digest of what was approved, and lies under it", () => {
    const approved = bytesOf("# Payments\n");
    expect(pathIn(documentCopy.place, { digest: digestOf(approved) })).toBe(`copies/${digestOf("# Payments\n")}`);
    expect(copyOf(approved, approved)).toEqual({ ok: true, value: { found: true, value: approved } });
    for (const other of ["# Payments", "# Payments\r\n", "\ufeff# Payments\n", "# payments\n", ""]) {
      expect(copyOf(bytesOf(other), approved)).toEqual({ ok: false, error: { why: "damaged", format: "document-copy", how: "not-its-name" } });
    }
  });

  test("any bytes are a document: an empty one, one that is no text, and one that looks like a file of bionic's of a later version", () => {
    for (const document of [bytesOf(""), Uint8Array.of(0xff, 0x00, 0x0a), bytesOf("{\"format\":\"document-copy\",\"version\":2}\n")]) {
      expect(copyOf(document, document)).toEqual({ ok: true, value: { found: true, value: document } });
    }
  });
});
