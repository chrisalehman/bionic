// A heavy command typed on a full machine is held inside the answer to the event before it. Where room comes it goes on as it was typed,
// and where none comes within the one setting of how long it is held, it is refused with the time to type it again.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { cpus } from "node:os";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { later } from "../../payload/ts/core/time.ts";
import { HOLD_SECONDS } from "../../payload/ts/domain/admission/load-rules.ts";
import { coresHeld, slotsOf } from "../../payload/ts/domain/admission/slots.ts";
import { settledEntries } from "../../payload/ts/operations/admission.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { idOf } from "../formats/samples.ts";
import { storeOf, type World } from "../start/planted.ts";
import { type Ending, shell } from "../stub/claude-code.ts";
import { admissionOf, quiet } from "../support/admission-record.ts";
import { kept, type Setting, type Typed, worldOf } from "../support/guarded-command.ts";
import { type Answered, answered, asItShips, full, givenBack, heldFor, LOOK, openWith, secondsToWait, toldOfRoom, tryAgainAt } from "../support/held-command.ts";

const LIMIT = 60_000;
const [SHIPS, SHORT] = [asItShips(), heldFor(3)];
/** An answer may come so much later than it is due. */
const LATE = 2.5;
const HEAVY = "npm test";
const MINUTE: Typed = { timeout: 60_000 };
const LONGEST = 600_000;
const AGAIN = 60;

/** A heavy command on a full machine, with room made once it was held for a while. */
async function heldUntilRoom(plugin: string, command: string, typed: Typed, setting: Setting = {}): Promise<{ readonly one: World; readonly of: Answered }> {
  const one = worldOf(setting);
  const work = await full(one);
  await using claude = openWith(plugin, one);
  let isAnswered = false;
  const answer = answered(claude, one, command, typed).finally(() => { isAnswered = true; });
  await Bun.sleep(5000);
  expect(isAnswered).toBe(false);
  givenBack(one, work);
  return { one, of: await answer };
}

describe("HELD", () => {
  test("it gives no answer while the machine is full, and once there is room nothing against the command as it was typed", async () => {
    const { one, of } = await heldUntilRoom(SHIPS, HEAVY, MINUTE);
    expect(of.heard).toEqual({ entries: [{ tool: "before-shell-command", came: "answer" }], decision: "none", reasons: [], context: [], notices: [], input: null });
    expect(of.seconds).toBeGreaterThanOrEqual(5);
    expect(of.seconds).toBeLessThan(5 + 2 * LOOK + LATE);
    const { entries, standing } = admissionOf(one);
    expect(standing).toEqual(["toolu_1"]);
    // It stood in line from its one request on, and what it saw of the machine since is kept beside it.
    expect(entries.filter(({ kind }) => kind === "slot-requested").slice(1)).toMatchObject([{ request: "toolu_1" }]);
    const looks = entries.filter(({ kind }) => kind === "room-seen").length;
    expect(looks).toBeGreaterThanOrEqual(2);
    // Each look measures the cores anew, so they follow one another no faster than that.
    expect(looks).toBeLessThanOrEqual(of.seconds / LOOK);
  }, LIMIT);
  test("one of which nobody knows the cost is promised what is free as it is let in, and not what was free when it came", async () => {
    const { one } = await heldUntilRoom(SHIPS, "next build", MINUTE);
    const [asked] = admissionOf(one).entries.filter((entry) => entry.kind === "slot-requested" && entry.request === "toolu_1");
    expect(asked).toMatchObject({ cores: 1 });
    expect(admissionOf(one).promised).toEqual([cpus().length - 1]);
  }, LIMIT);
  test("of a held test run that a tool named, the time limit alone is changed, and only where it is missing or shorter than the longest", async () => {
    const inputs = await Promise.all([{}, { timeout: 120_000 }, { timeout: LONGEST + 1 }].map(async (typed) => {
      const { of: { heard } } = await heldUntilRoom(SHIPS, HEAVY, typed, { configuration: `regression-command: ${HEAVY}\n` });
      expect(heard).toMatchObject({ decision: "none", reasons: [], context: [] });
      return heard.input;
    }));
    expect(inputs).toEqual([{ command: HEAVY, timeout: LONGEST }, { command: HEAVY, timeout: LONGEST }, null]);
  }, LIMIT);
  test("one that was let in is counted until its end is told, and a second one is held meanwhile", async () => {
    const one = worldOf({});
    quiet(one, { kind: "command-measured", project: idOf("project", "ponds"), key: maskCommand({ raw: HEAVY }), fileVersion: null, seconds: 60, passed: true, inUse: 0, cores: cpus().length - 1 });
    await using claude = openWith(SHORT, one);
    const typed = (call: string) => answered(claude, one, HEAVY, { ...MINUTE, call });
    expect((await typed("toolu_1")).heard.decision).toBe("none");
    const second = typed("toolu_2");
    const held = await Promise.race([second, Bun.sleep(2500).then(() => "held" as const)]);
    expect(held).toBe("held");
    givenBack(one, "toolu_1");
    expect((await second).heard.decision).toBe("none");
    const third = await typed("toolu_3");
    tryAgainAt(third);
    expect(admissionOf(one).standing).toEqual(["toolu_2"]);
  }, LIMIT);

  test("as the plugin ships, a machine that stays full gives the refusal when 20 seconds are over, with the time to type it again", async () => {
    expect(HOLD_SECONDS).toBe(20);
    const one = worldOf({});
    const work = await full(one);
    await using claude = openWith(SHIPS, one);
    const of = await answered(claude, one, HEAVY, MINUTE);
    expect(Math.abs(secondsToWait(of) - AGAIN)).toBeLessThanOrEqual(2);
    expect(of.seconds).toBeGreaterThanOrEqual(20);
    expect(of.seconds).toBeLessThan(20 + LATE);
    expect(admissionOf(one).standing).toEqual([work]);
  }, LIMIT);
  test.each([1, 6])("with the setting at %d seconds the hold ends there", async (seconds) => {
    const one = worldOf({});
    await full(one);
    await using claude = openWith(heldFor(seconds), one);
    const of = await answered(claude, one, HEAVY, MINUTE);
    tryAgainAt(of);
    // The measuring before the first no is waited for in any case.
    expect(of.seconds).toBeGreaterThanOrEqual(seconds);
    expect(of.seconds).toBeLessThan(Math.max(LOOK, seconds) + LATE);
  }, LIMIT);

  test("a measuring that is under way when the hold ends is not waited for", async () => {
    const one = worldOf({});
    await full(one);
    await using claude = openWith(heldFor(5, 4), one);
    const of = await answered(claude, one, HEAVY, MINUTE);
    tryAgainAt(of);
    expect(of.seconds).toBeGreaterThanOrEqual(5);
    expect(of.seconds).toBeLessThan(5 + LATE);
  }, LIMIT);

  test("after that refusal a heavy command of the same session is refused at once until the time it named, in the same sentence, and then held anew", async () => {
    const one = worldOf({});
    const work = await full(one);
    await using claude = openWith(SHORT, one);
    const typed = (call: string, command = HEAVY) => answered(claude, one, command, { ...MINUTE, call });
    const first = await typed("toolu_1");
    expect(first.seconds).toBeGreaterThanOrEqual(3);
    // Nor does room that came since change it: whoever was told to wait waits.
    givenBack(one, work);
    for (const [call, command] of [["toolu_2", HEAVY], ["toolu_3", "tsc -p ."]] as const) {
      const next = await typed(call, command);
      expect(next.heard.reasons).toEqual(first.heard.reasons);
      expect(next.seconds).toBeLessThan(LOOK);
    }
    expect((await typed("toolu_4", "ls")).heard.decision).toBe("none");
    expect(admissionOf(one).entries.some(({ request }) => request === "toolu_2" || request === "toolu_3")).toBe(false);

    await full(one);
    toldOfRoom(one, later(clock.now(), -1));
    const anew = await typed("toolu_5");
    expect(anew.seconds).toBeGreaterThanOrEqual(3);
    expect(tryAgainAt(anew) > tryAgainAt(first)).toBe(true);
  }, LIMIT);
  test("the next one after a hold that ended in room is held anew", async () => {
    const { one } = await heldUntilRoom(SHIPS, HEAVY, MINUTE);
    expect(kept(one, "told")).toEqual([{ kind: "told", what: "heavy-command-is-held", about: "toolu_1" }]);
    givenBack(one, "toolu_1");
    await full(one);
    await using claude = openWith(SHORT, one);
    const again = await answered(claude, one, HEAVY, { ...MINUTE, call: "toolu_2" });
    tryAgainAt(again);
    expect(again.seconds).toBeGreaterThanOrEqual(3);
  }, LIMIT);

  test.each<readonly [string, Ending]>([["with an event after it", shell.passed("ok")], ["with the event of a failure", shell.failed(1)], ["with neither", shell.unreported("no")]])("a call that ends %s was let in, and what is not given back lapses", async (_, ending) => {
    const one = worldOf({});
    await using claude = openWith(SHORT, one);
    let ran: unknown = null;
    const call = await claude.call("Bash", { command: HEAVY, ...MINUTE }, { runs: (input) => { ran = input; return ending; } });
    // None of bionic's code stands in the shell call.
    expect([call.ran, ran]).toEqual([true, { command: HEAVY, ...MINUTE }]);
    if (call.after !== null) return;
    const store = await storeOf(one);
    const held = async (seconds: number): Promise<number> => coresHeld(slotsOf(await settledEntries(later(clock.now(), seconds), store)));
    expect(await held(30)).toBeGreaterThan(0);
    expect(await held(36)).toBe(0);
  }, LIMIT);
});
