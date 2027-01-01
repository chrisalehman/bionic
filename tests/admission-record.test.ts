// Admission control's record on the disk, as an operation reads it and ends slots in it.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync } from "node:fs";
import { slotsGivenBackAtTheEnd } from "../payload/ts/domain/admission/slot-rules.ts";
import { admissionEntries, endSlots } from "../payload/ts/operations/admission.ts";
import { clock } from "../payload/ts/system/clock.ts";
import { idOf } from "./formats/samples.ts";
import { storeOf, world } from "./start/planted.ts";
import { admissionAt, admissionOf, keepInAdmission, lineIn, slotOf } from "./support/admission-record.ts";
import { at } from "./support/rule-cases.ts";

const AGENT = idOf("agent", "a1");
const line = (entry: Parameters<typeof lineIn>[1]): string => lineIn(at(1), entry);
const working = async (one: ReturnType<typeof world>, over = new AbortController().signal) => ({ store: await storeOf(one), clock, over });

describe("its entries", () => {
  test("there is none where no record stands, and they are read from the store in the home folder in their order", async () => {
    const one = world();
    const { store } = await working(one);
    expect(await admissionEntries(store)).toEqual([]);
    keepInAdmission(one, slotOf("a1", "start").map(line));
    expect((await admissionEntries(store)).map(({ entry }) => entry)).toEqual([...slotOf("a1", "start")]);
  });
  test("a damaged line is passed over, and the entries before and after it count", async () => {
    const one = world();
    const [asked, joined] = slotOf("a1", "start").map(line);
    keepInAdmission(one, [asked ?? "", "{\"format\":\"admission-rec", joined ?? ""]);
    expect((await admissionEntries((await working(one)).store)).map(({ entry }) => entry)).toEqual([...slotOf("a1", "start")]);
  });
  test("a record that may not be read gives none, and says why", async () => {
    const one = world();
    keepInAdmission(one, slotOf("a1", "start").map(line));
    chmodSync(admissionAt(one), 0);
    await expect(admissionEntries((await working(one)).store)).rejects.toThrow("admission/record.jsonl was not read: EACCES");
  });
});

describe("the end of slots", () => {
  const endsOf = async (one: ReturnType<typeof world>) => slotsGivenBackAtTheEnd.decide({ entries: await admissionEntries((await working(one)).store), ended: { agent: AGENT } });

  test("each that a rule chose is added at the end of the record, and those slots are free", async () => {
    const one = world();
    keepInAdmission(one, [...slotOf("a1", "start"), ...slotOf("a2", "start"), ...slotOf("a1", "message", "slot-again")].map(line));
    expect(admissionOf(one).standing).toEqual(["slot-a1", "slot-a2", "slot-again"]);
    await endSlots(await endsOf(one), await working(one));
    expect(admissionOf(one).standing).toEqual(["slot-a2"]);
    expect<unknown>(admissionOf(one).entries.slice(-2)).toEqual([{ kind: "slot-given-back", request: "slot-a1" }, { kind: "slot-given-back", request: "slot-again" }]);
  });
  test("none is added where none is chosen, and one that cannot be added is an error that names the slot", async () => {
    const one = world();
    keepInAdmission(one, slotOf("a1", "start").map(line));
    await endSlots([], await working(one));
    expect(admissionOf(one).entries).toHaveLength(2);
    const ends = await endsOf(one);
    chmodSync(admissionAt(one), 0o400);
    await expect(endSlots(ends, await working(one))).rejects.toThrow("the slot slot-a1 was not given back: EACCES");
    expect(admissionOf(one).standing).toEqual(["slot-a1"]);
  });
});
