// The tools on the machine, each from end to end through the stub to the plugin as it ships: the share said and set with the settings
// read back, each call its rule refuses, a call by one who may not make it, what is free at this moment, and the same answer from a core
// that was started again.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { digestOf } from "../../payload/ts/core/text/digest.ts";
import { coresForWork, counted } from "../../payload/ts/domain/admission/capacity.ts";
import { read, write } from "../../payload/ts/formats/format.ts";
import { type MachineSettings, machineSettings } from "../../payload/ts/formats/home-store/machine-settings.ts";
import { type FactsByMessage, wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { wordingOfRule } from "../../payload/ts/messages/rule.ts";
import { asRead } from "../../payload/ts/operations/tools/machine.ts";
import { coresOfTheMachine } from "../../payload/ts/system/load.ts";
import type { World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import type { Arguments } from "../support/sample-calls.ts";
import { ALONE, before, inSession, OF_PAYMENTS, turnedAway, twoRuns } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

const CORES = await coresOfTheMachine();
const message = <Name extends keyof FactsByMessage>(name: Name, facts: FactsByMessage[Name]): string => wordingOfMessage<Name>({ message: name, facts });

type Answer = readonly [words: string, failed: boolean];
async function answer(claude: ClaudeCode, tool: string, given: Arguments = {}): Promise<Answer> {
  const { result: { text, failed } } = await claude.call(`${OWN_TOOL}${tool}`, given);
  return [text, failed];
}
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
    const refused = wordingOfRule({ rule: "cores-kept-back-are-there", facts: { keptBack: CORES + 1, cores: CORES } });
    expect(await answer(claude, "machine_share", { share: 50, reserve: CORES + 1 })).toEqual([refused, true]);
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
    const { where, agents: [agent] } = twoRuns();
    await using alone = inSession(where, ALONE);
    await using own = inSession(where, OF_PAYMENTS);
    for (const [claude, by, who] of [[alone, "another-session", null], [own, "agent", agent ?? null]] as const) {
      expect((await before(claude, "machine_share", { share: 50 }, who)).heard).toMatchObject({ decision: "refused", reasons: [turnedAway("machine_share", by)] });
    }
  });
});

describe("machine probe", () => {
  test("it says what is in use and free of the cores, the memory and the disk as they are now, to anyone, and leaves nothing behind", async () => {
    const { where } = twoRuns();
    for (const _ of ["once", "after the core was started again"]) {
      await using claude = inSession(where, ALONE);
      const [words, failed] = await answer(claude, "machine_probe");
      expect(failed).toBe(false);
      expect(words).toMatch(new RegExp(`^bionic: at this moment\\. [0-9.]+ of ${CORES} cores? in use\\..* [0-9]+ % of [0-9.]+ GB of memory in use.*\\. [0-9.]+ GB free on the project's disk\\.$`));
    }
    expect(settingsOf(where)).toBeNull();
  });
  test("a figure the machine did not give is handed on as not read, and a nought it gave as that", () => {
    expect([null, undefined, 0, 3.5].map(asRead)).toEqual(["not-read", "not-read", 0, 3.5]);
  });
  const facts: FactsByMessage["machine-free"] = { cores: 10, coresInUse: 3.5, coresPromised: 0, freeForWork: 4.7, memoryKb: 32 * 1024 * 1024, memoryUsedPercent: 61, share: 92, freeDiskKb: 1_572_864 };
  test.each<readonly [string, Partial<typeof facts>, string]>([
    ["what is promised is said beside what is in use", { coresPromised: 2 }, "3.5 of 10 cores in use, and 2 more promised to work bionic let in. 4.7 free for more work within bionic's share."],
    ["a figure that could not be read is not shown as none", { coresInUse: "not-read", freeForWork: "not-read" }, "How many of the 10 cores are in use could not be read, and that is not taken for none. 61 % of 32 GB"],
    ["memory in use over the share lets no work in, whatever cores are free", { memoryUsedPercent: 95 }, "3.5 of 10 cores in use. 95 % of 32 GB of memory in use, which is over bionic's share of 92 %, so no more work is let in."],
    ["the disk is given in the same unit", {}, "1.5 GB free on the project's disk."],
    ["a disk nobody could read is said to be that", { freeDiskKb: "not-read" }, "How much room the disk has could not be read"],
  ])("%s", (_, more, words) => expect(message("machine-free", { ...facts, ...more })).toContain(words));
});
