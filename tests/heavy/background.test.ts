// A heavy command that goes to the background is not held, and no answer that waits keeps one back. One the tool sends there needs room at
// once, and one its own text sends there runs and is counted.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { admissionOf } from "../support/admission-record.ts";
import { type Typed, worldOf } from "../support/guarded-command.ts";
import { type Answered, answered, full, heldFor, openWith, secondsToWait, tryAgainAt } from "../support/held-command.ts";

const LIMIT = 60_000;
const HOLD = 6;
const PLUGIN = heldFor(HOLD);
/** On the main thread, in a project that wants nothing said of its heavy work. A test run is refused the background before room is asked for. */
const SETTING = { configuration: "farm-out-mode: off\n" };
const COMPILE = "tsc -p .";
const BY_TOOL: Typed = { background: true };

async function put(command: string, typed: Typed, isFull: boolean) {
  const one = worldOf(SETTING);
  if (isFull) await full(one);
  await using claude = openWith(PLUGIN, one);
  const of: Answered = await answered(claude, one, command, typed);
  return { of, own: admissionOf(one).standing.filter((request) => request === "toolu_1") };
}

describe("BACKGROUND", () => {
  test.each([`${COMPILE} &`, `nohup ${COMPILE}`])("one sent there by its own text runs at once on a full machine, and is counted: %s", async (command) => {
    const { of, own } = await put(command, {}, true);
    expect(of.heard).toMatchObject({ decision: "none", reasons: [], context: [], input: null });
    expect(of.seconds).toBeLessThan(2);
    expect(own).toEqual(["toolu_1"]);
  }, LIMIT);
  test("one sent there by the tool is refused at once where there is no room, with the time to type it again, and goes on where there is", async () => {
    const { of, own } = await put(COMPILE, BY_TOOL, true);
    expect(Math.abs(secondsToWait(of) - 60)).toBeLessThanOrEqual(2);
    // The load is measured before a no, and that is all it waits for.
    expect(of.seconds).toBeLessThan(HOLD - 1);
    expect(own).toEqual([]);
    const { of: gone, own: counted } = await put(COMPILE, BY_TOOL, false);
    expect(gone.heard).toMatchObject({ decision: "none", reasons: [], input: null });
    expect(counted).toEqual(["toolu_1"]);
  }, LIMIT);
  test("the same command in the foreground is held", async () => {
    const { of } = await put(COMPILE, {}, true);
    tryAgainAt(of);
    expect(of.seconds).toBeGreaterThanOrEqual(HOLD);
  }, LIMIT);
  test("while one is held, one in the background is answered", async () => {
    const one = worldOf(SETTING);
    await full(one);
    await using claude = openWith(PLUGIN, one);
    const ended: string[] = [];
    const typed = (call: string, command: string, how: Typed = {}) => answered(claude, one, command, { ...how, call }).finally(() => ended.push(call));
    const held = typed("toolu_held", COMPILE);
    await Bun.sleep(500);
    const [byText, light] = await Promise.all([typed("toolu_text", `${COMPILE} &`), typed("toolu_light", "sleep 9", BY_TOOL)]);
    expect([byText.heard.decision, light.heard.decision, ended.includes("toolu_held")]).toEqual(["none", "none", false]);
    tryAgainAt(await held);
  }, LIMIT);
});
