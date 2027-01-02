// A reading of the machine's load takes two seconds, so none is taken while a fresh figure is kept: not by an event, not by a call of a
// tool. One is taken while the caller waits, and only before a refusal for want of room.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { dirname, join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { timestampAt } from "../../payload/ts/core/time.ts";
import { EVENT_NAMES } from "../../payload/ts/events/table.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { coresInUse } from "../../payload/ts/formats/home-store/cores-in-use.ts";
import { TOOL_NAMES } from "../../payload/ts/tool-calls/table.ts";
import { admissionAt, admissionOf, quiet } from "../support/admission-record.ts";
import { worldOf } from "../support/guarded-command.ts";
import { answered, asItShips, full, heldFor, measurings, openWith, tryAgainAt } from "../support/held-command.ts";
import { reported } from "../support/listed-event.ts";
import { SESSION } from "../support/recorded-session.ts";
import { put } from "../support/run-on-disk.ts";
import { plainCall } from "../support/two-runs.ts";
import { valueOf } from "../support/value-of.ts";

const LIMIT = 120_000;
const HEAVY = "npm test";
const MINUTE = { timeout: 60_000 };
const SHIPS = asItShips();

describe("SAMPLE", () => {
  test("with a fresh figure no event takes a reading, a heavy command that has room among them", async () => {
    const one = worldOf({});
    await using claude = openWith(SHIPS, one);
    for (const name of EVENT_NAMES) {
      quiet(one);
      expect((await reported(claude, name, { session_id: SESSION, cwd: one.project })).entries.map(({ tool }) => tool)).toContain(name);
      expect([name, measurings(one)]).toEqual([name, 0]);
    }
    // These two are let in on the figure.
    const agent = await reported(claude, "before-agent-start", { session_id: SESSION, cwd: one.project, tool_use_id: "toolu_agent", tool_input: { prompt: "Expected duration: 5 min\nExpected artifact: a.md\nFiles: a.md\nReuse: searched 'pond' in src · none fits: there is none\nDig.", description: "Dig", run_in_background: true } });
    expect([agent.reasons, agent.decision, (await answered(claude, one, HEAVY, MINUTE)).heard.decision]).toEqual([[], "none", "none"]);
    expect(admissionOf(one).standing).toEqual(["toolu_agent", "toolu_1"]);
    expect(measurings(one)).toBe(0);
  }, LIMIT);
  test("with a fresh figure no call of a tool takes one", async () => {
    const one = worldOf({});
    await using claude = openWith(SHIPS, one);
    for (const name of TOOL_NAMES) {
      quiet(one);
      await claude.call(`${OWN_TOOL}${name}`, plainCall(name), { answers: "person-yes" });
      expect([name, measurings(one)]).toEqual([name, 0]);
    }
  }, LIMIT);
  test("one is taken before a refusal for want of room, while the caller waits", async () => {
    const one = worldOf({});
    await full(one);
    // It asks once and is held for no longer.
    await using claude = openWith(heldFor(0), one);
    const of = await answered(claude, one, HEAVY, MINUTE);
    tryAgainAt(of);
    expect(measurings(one)).toBe(1);
    expect(of.seconds).toBeGreaterThanOrEqual(2);
    // Where the time of a refusal is not over, its sentence needs no second one.
    tryAgainAt(await answered(claude, one, HEAVY, { ...MINUTE, call: "toolu_2" }));
    expect(measurings(one)).toBe(1);
  }, LIMIT);
  test("a figure that is no longer fresh is taken anew, also where there is room", async () => {
    const one = worldOf({});
    put(join(dirname(admissionAt(one)), "cores-in-use.json"), write(coresInUse, { at: valueOf(timestampAt(Date.now() / 1000 - 31)), cores: 0.1, overSeconds: 2 }));
    await using claude = openWith(SHIPS, one);
    expect((await answered(claude, one, HEAVY, MINUTE)).heard.decision).toBe("none");
    expect(measurings(one)).toBe(1);
  }, LIMIT);
});
