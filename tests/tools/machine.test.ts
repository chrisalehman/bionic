// The tools on the machine, each from end to end through the stub to the plugin as it ships: the share said and set with the settings
// read back, each call its rule refuses, a call by one who may not make it, what is free at this moment, and the same answer from a core
// that was started again.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { timestampAt } from "../../payload/ts/core/time.ts";
import { coresForWork, counted, type MachineNow } from "../../payload/ts/domain/admission/capacity.ts";
import { roomOfTheMachine } from "../../payload/ts/domain/admission/load-rules.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type MachineSettings, machineSettings } from "../../payload/ts/formats/home-store/machine-settings.ts";
import { coresInUse } from "../../payload/ts/formats/home-store/cores-in-use.ts";
import { measuredCosts } from "../../payload/ts/formats/home-store/measured-costs.ts";
import type { FactsByMessage } from "../../payload/ts/messages/message.ts";
import { asRead, freeForWork } from "../../payload/ts/operations/tools/machine.ts";
import { coresOfTheMachine } from "../../payload/ts/system/load.ts";
import { ownIdentity } from "../../payload/ts/system/processes.ts";
import { deadlineIn } from "../../payload/ts/system/signals.ts";
import type { World } from "../start/planted.ts";
import { asItShips, measurings, openWith } from "../support/held-command.ts";
import { admissionAt, keepInAdmission, lineIn, slotOf } from "../support/admission-record.ts";
import { type Answer, answer, expectOnlyTheOrchestrator, message, not, ruled } from "../support/tool-answers.ts";
import { ALONE, inSession, OF_PAYMENTS, twoRuns } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

const CORES = await coresOfTheMachine();
const settingsAt = ({ claudeHome }: World): string => join(claudeHome, "bionic-3/settings.json");
const settingsOf = (one: World): MachineSettings | null => {
  const file = valueOf(read(machineSettings, { ok: true, value: existsSync(settingsAt(one)) ? new Uint8Array(readFileSync(settingsAt(one))) : null }));
  return file.found ? file.value : null;
};
function keepSettings(one: World, settings: MachineSettings): void {
  mkdirSync(dirname(settingsAt(one)), { recursive: true, mode: 0o700 });
  writeFileSync(settingsAt(one), write(machineSettings, settings), { mode: 0o600 });
}
/** What is said of a share and of what is kept back, on the machine this runs on. */
function share(isSet: boolean, percent: number, keptBack: number): Answer {
  const forWork = counted(coresForWork({ cores: CORES, settings: { sharePercent: percent, coresKeptBack: keptBack } }));
  return [message("machine-share", { isSet, share: percent, keptBack, cores: CORES, forWork }), false];
}

describe("machine share", () => {
  test("with no argument it says the share as it is by itself, and writes nothing", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "machine_share")).toEqual(share(false, 92, 1));
    expect(settingsOf(where)).toBeNull();
  });
  test("it sets one of the two and leaves the other, both are kept whole, and a core that was started again says the same", async () => {
    const { where } = twoRuns();
    {
      await using claude = inSession(where, OF_PAYMENTS);
      expect(await answer(claude, "machine_share", { share: 50 })).toEqual(share(true, 50, 1));
      expect(settingsOf(where)).toEqual({ sharePercent: 50, coresKeptBack: 1, notifications: null });
      expect(await answer(claude, "machine_share", { reserve: 0 })).toEqual(share(true, 50, 0));
      expect(await answer(claude, "machine_share", { share: 80, reserve: CORES })).toEqual(share(true, 80, CORES));
      expect(settingsOf(where)).toEqual({ sharePercent: 80, coresKeptBack: CORES, notifications: null });
      expect(await answer(claude, "machine_share")).toEqual(share(false, 80, CORES));
    }
    await using again = inSession(where, OF_PAYMENTS);
    expect(await answer(again, "machine_share")).toEqual(share(false, 80, CORES));
    expect(await answer(again, "machine_share", { share: 80, reserve: CORES })).toEqual(share(true, 80, CORES));
  });
  test("where the principal is notified stays as setup left it", async () => {
    const { where } = twoRuns();
    const notifications: MachineSettings["notifications"] = { topicFile: "/home/a/topics", topicName: "a", titlePrefix: "b", reader: { is: "confirmed", topic: digestOf("a topic") } };
    keepSettings(where, { sharePercent: 70, coresKeptBack: 1, notifications });
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "machine_share", { share: 60 })).toEqual(share(true, 60, 1));
    expect(settingsOf(where)).toEqual({ sharePercent: 60, coresKeptBack: 1, notifications });
  });
  test("more cores kept back than there are is refused, and the share that came with it is not set either", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    expect(await answer(claude, "machine_share", { share: 50, reserve: CORES + 1 })).toEqual(not(ruled("cores-kept-back-are-there", { keptBack: CORES + 1, cores: CORES })));
    expect(settingsOf(where)).toBeNull();
  });
  test("a share outside 1 to 100 or that is no whole number is none of the arguments it takes", async () => {
    const { where } = twoRuns();
    await using claude = inSession(where, OF_PAYMENTS);
    for (const given of [{ share: 0 }, { share: 101 }, { share: 12.5 }, { share: "50" }, { reserve: -1 }, { reserve: 0.5 }]) {
      const [words, failed] = await answer(claude, "machine_share", given);
      expect([given, failed, words.startsWith("bionic: machine_share did nothing")]).toEqual([given, true, true]);
    }
    expect(settingsOf(where)).toBeNull();
  });
  test("settings that cannot be read are not written over, and what could not be written is said", async () => {
    const { where } = twoRuns();
    keepSettings(where, { sharePercent: 70, coresKeptBack: 1, notifications: null });
    writeFileSync(settingsAt(where), "{ damaged");
    await using claude = inSession(where, OF_PAYMENTS);
    const [words, failed] = await answer(claude, "machine_share", { share: 60 });
    expect([failed, words.startsWith(message("machine-share-not-set", { fault: "" }).slice(0, 40)), words.includes("settings.json")]).toEqual([true, true, true]);
    expect(readFileSync(settingsAt(where), "utf8")).toBe("{ damaged");
    keepSettings(where, { sharePercent: 70, coresKeptBack: 1, notifications: null });
    chmodSync(dirname(settingsAt(where)), 0o500);
    const [unwritten, isFailed] = await answer(claude, "machine_share", { share: 60 });
    expect([isFailed, unwritten.includes("EACCES")]).toEqual([true, true]);
    chmodSync(dirname(settingsAt(where)), 0o700);
    expect(settingsOf(where)?.sharePercent).toBe(70);
  });
  test("another session and an agent may not, even to ask", async () => {
    await expectOnlyTheOrchestrator(twoRuns(), "machine_share", {});
  });
});

describe("machine probe", () => {
  test("it says what is in use and free of the cores, the memory and the disk as they are now, to anyone, and leaves nothing behind", async () => {
    const { where } = twoRuns();
    for (const _ of ["once", "after the core was started again"]) {
      await using claude = inSession(where, ALONE);
      const [words, failed] = await answer(claude, "machine_probe");
      expect(failed).toBe(false);
      expect(words).toMatch(new RegExp(`^bionic: at this moment\\. [0-9.]+ of ${CORES} cores? in use\\..* [0-9]+ % of [0-9]+ GB of memory in use.*\\. [0-9]+ GB free on the project's disk\\.$`));
    }
    expect(settingsOf(where)).toBeNull();
  });
  test.each<readonly [string, number, number, number]>([
    ["a fresh figure of the cores in use is told as it was kept", 5, 0.1, 0],
    ["one that is no longer fresh is taken anew", 31, 0.1, 1],
    ["one that leaves no core free is taken anew, as before a start is refused", 5, CORES, 1],
  ])("%s", async (_, age, cores, taken) => {
    const { where } = twoRuns();
    mkdirSync(dirname(admissionAt(where)), { recursive: true, mode: 0o700 });
    writeFileSync(join(dirname(admissionAt(where)), "cores-in-use.json"), write(coresInUse, { at: valueOf(timestampAt(Date.now() / 1000 - age)), cores, overSeconds: 2 }), { mode: 0o600 });
    await using claude = openWith(asItShips(), where);
    const [words] = await answer(claude, "machine_probe");
    expect([measurings(where), taken === 1 || words.includes(`${cores} of `)]).toEqual([taken, true]);
  });
  test("a figure the machine did not give is handed on as not read, and a nought it gave as that", () => {
    expect([null, undefined, 0, 3.5].map(asRead)).toEqual(["not-read", "not-read", 0, 3.5]);
  });
  const NOW = valueOf(timestampAt(Date.now() / 1000));
  /** A machine of 10 cores with 3.5 in use and 61 % of its memory, of which 92 % is bionic's. */
  const machine = (other: Partial<MachineNow>, cores: number | null = 3.5, memoryUsedPercent: number | null = 61): MachineNow =>
    ({ cores: 10, settings: null, load: { cores: cores === null ? null : { at: NOW, overSeconds: 2, cores }, memoryUsedPercent }, memoryWithoutBionic: null, promised: 0, ...other });
  test.each<readonly [string, MachineNow, ReturnType<typeof freeForWork>]>([
    ["the cores that are free where the machine lets work in", machine({ promised: 2 }), 2.7],
    ["none of them while the memory in use is over the share", machine({}, 3.5, 93), "memory-over"],
    ["none where others alone had more than the share before bionic let in what is at work", machine({ memoryWithoutBionic: 95, promised: 1 }), "memory-over"],
    ["the cores again once nothing of bionic's is at work", machine({ memoryWithoutBionic: 95 }), 4.7],
    ["no number where the memory could not be read, for no number is let in on it", machine({ promised: 1 }, 3.5, null), "not-read"],
    ["no number where the cores could not be read", machine({}, null), "not-read"],
    ["none free where every core is in use, whether the memory could be read or not", machine({}, 9.9, null), 0],
  ])("what is free for work is what admission decides on: %s", (_, now, free) => {
    expect(freeForWork(now)).toBe(free);
    const room = roomOfTheMachine.decide(now);
    expect(room === null ? "not-read" : room.capacity === 0 ? "memory-over" : Math.max(0, counted(room.capacity - room.inUse - now.promised))).toBe(free);
  });
  test("it calls no core free while what others held before bionic's work is over the share, as an agent's start would be refused then", async () => {
    const { where } = twoRuns();
    const harness = valueOf(await ownIdentity(deadlineIn(5000)));
    keepInAdmission(where, slotOf("a1", "message").map((entry) => lineIn(NOW, entry.kind === "slot-requested" ? { ...entry, harness } : entry)));
    appendFileSync(join(dirname(admissionAt(where)), "costs.jsonl"), `\n${write(measuredCosts, { at: NOW, entry: { kind: "memory-without-bionic", percent: 100 } })}`);
    await using claude = inSession(where, ALONE);
    const [words, failed] = await answer(claude, "machine_probe");
    expect([failed, words.includes("1 more promised to work bionic let in"), words.includes("No more work is let in"), words.includes("free for more work")]).toEqual([false, true, true, false]);
  });
  const facts: FactsByMessage["machine-free"] = { cores: 10, coresInUse: 3.5, coresPromised: 0, freeForWork: 4.7, memoryKb: 32 * 1024 * 1024, memoryUsedPercent: 61, share: 92, freeDiskKb: 1_572_864 };
  test.each<readonly [string, Partial<typeof facts>, string]>([
    ["what is promised is said beside what is in use", { coresPromised: 2 }, "3.5 of 10 cores in use, and 2 more promised to work bionic let in. 4.7 free for more work within bionic's share."],
    ["a figure that could not be read is not shown as none", { coresInUse: "not-read", freeForWork: "not-read" }, "How many of the 10 cores are in use could not be read, and that is not taken for none. 61 % of 32 GB"],
    ["with a figure missing it says what is let in all the same", { freeForWork: "not-read" }, "While a figure is missing, work is let in only where nothing else of bionic's is at work or waits."],
    ["memory over the share lets no work in, whatever cores are free", { freeForWork: "memory-over" }, "3.5 of 10 cores in use. 61 % of 32 GB of memory in use. No more work is let in: the memory counts as over bionic's share of 92 %"],
    ["the words rest on what was decided and compare no figures", { memoryUsedPercent: 95 }, "4.7 free for more work within bionic's share. 95 % of 32 GB of memory in use. "],
    ["the disk is given in the same unit, to the nearest whole one", {}, " 2 GB free on the project's disk."],
    ["less than half of one is none", { freeDiskKb: 524_287 }, " 0 GB free on the project's disk."],
    ["a disk nobody could read is said to be that", { freeDiskKb: "not-read" }, "How much room the disk has could not be read"],
  ])("%s", (_, more, words) => expect(message("machine-free", { ...facts, ...more })).toContain(words));
});
