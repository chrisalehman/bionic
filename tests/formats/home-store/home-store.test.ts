// What the home store's formats must hold beyond what every format must: who holds a slot, and that the folder gh is started in
// stays empty.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { fixedName } from "../../../payload/ts/core/ids.ts";
import { succeeded } from "../../../payload/ts/core/result.ts";
import { idPart, type Place, read } from "../../../payload/ts/formats/format.ts";
import { admissionRecord } from "../../../payload/ts/formats/home-store/admission-record.ts";
import { ghFolder } from "../../../payload/ts/formats/home-store/gh-folder.ts";
import { formats } from "../../../payload/ts/formats/table.ts";
import { bytesOf } from "../samples.ts";

describe("ADMISSION-RECORD", () => {
  const harness = { pid: 4183, startedAt: "2027-01-04T08:59:58Z" };
  const start = { kind: "slot-requested", request: "slot-1", work: { kind: "agent-start", session: "s1", call: "toolu_1" }, harness, cores: 1.61, room: { inUse: 3.25, capacity: 8.5 } };
  const heavy = { ...start, request: "slot-2", work: { kind: "heavy-command", session: "s1", call: "toolu_2" } };
  const joined = { kind: "reservation-joined", request: "slot-1", agent: "a1" };
  const at = "2027-01-04T09:00:00Z";
  const line = (entry: object): string => JSON.stringify({ format: "admission-record", version: 1, at, entry });

  const { work: _, ...noWork } = start;
  const { harness: __, ...noHost } = heavy;
  const { cores: ___, ...noCores } = start;
  const faulty: readonly (readonly [string, object, string])[] = [
    ["a request with no work", noWork, "entry.work"],
    ["a request whose work is nothing", { ...start, work: null }, "entry.work"],
    ["an agent's start with no call", { ...start, work: { kind: "agent-start", session: "s1" } }, "entry.work.call"],
    ["a heavy command with no call", { ...heavy, work: { kind: "heavy-command", session: "s1" } }, "entry.work.call"],
    ["a request with no host", noHost, "entry.harness"],
    ["a request whose host is nobody", { ...heavy, harness: null }, "entry.harness"],
    ["a host with no start time, which a later process of that number would be taken for", { ...start, harness: { pid: 4183 } }, "entry.harness.startedAt"],
    ["a request that names the core that asked", { ...start, core: harness }, "entry.?"],
    ["a request that was promised no cores", noCores, "entry.cores"],
    ["a request that says how many slots there were", { ...start, room: 4 }, "entry.room"],
    ["a join that names no agent", { kind: "reservation-joined", request: "slot-1" }, "entry.agent"],
    ["a room that was seen for no request", { kind: "room-seen", room: start.room }, "entry.request"],
    ["a look that does not say what it saw", { kind: "room-seen", request: "slot-2" }, "entry.room"],
    ["a lapse that names no request", { kind: "reservation-lapsed" }, "entry.request"],
  ];
  for (const [what, entry, member] of faulty) {
    test(`${what} is a damaged line beside the whole entries, and no entry`, () => {
      const bytes = bytesOf([start, entry, heavy, joined].map((one) => `\n${line(one)}\n`).join(""));
      const entries = [start, heavy, joined].map((one) => ({ at, entry: one }));
      const held: unknown = read(admissionRecord, succeeded(bytes));
      expect(held).toEqual({ ok: true, value: { found: true, entries, damaged: [{ line: 4, how: "wrong-shape", member }] } });
    });
  }
});

describe("GH-FOLDER", () => {
  /** Whether one of two places is the other or lies under it. An id may be any name. */
  const meet = (a: Place, b: Place): boolean => a.in === b.in && a.names.every((name, index) => {
    const other = b.names[index];
    return other === undefined || typeof name !== "string" || typeof other !== "string" || name === other;
  });

  test("gh is started in a folder of the home store, and no file the store keeps lies in it, above it or under its name", () => {
    const place: unknown = ghFolder;
    expect(place).toEqual({ in: "home-store", names: ["gh"] });
    expect(formats.filter(({ place }) => place.in === "home-store").map(({ name }) => name)).toContain("machine-settings");
    expect(formats.filter(({ place }) => meet(place, ghFolder)).map(({ name }) => name)).toEqual([]);
  });

  test("a file in it, one of its name and one whose folder may have any name are each found", () => {
    const names = [[...ghFolder.names, fixedName("answers.json")], ghFolder.names, [idPart("session"), fixedName("record.jsonl")]];
    expect(names.map((each) => meet({ in: "home-store", names: each }, ghFolder))).toEqual([true, true, true]);
    expect(meet({ in: "state-folder", names: ghFolder.names }, ghFolder)).toBe(false);
  });
});
