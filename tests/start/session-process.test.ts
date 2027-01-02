// The process a session runs in is recorded once by each core, at the first event that names the session while bionic is active in it,
// whichever event that is. Another session tells by it that this one is at work. No answer waits for it or changes with it.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, mkdirSync } from "node:fs";
import { dirname } from "node:path";
import { EVENT_NAMES, type EventName } from "../../payload/ts/events/table.ts";
import type { SessionEntry } from "../../payload/ts/formats/records/session-record.ts";
import { ownIdentity } from "../../payload/ts/system/processes.ts";
import { deadlineIn } from "../../payload/ts/system/signals.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import { reported, SAMPLES } from "../support/listed-event.ts";
import { keepProcesses, processesAt, processesOf, startsOf } from "../support/live-session.ts";
import { CORE, keepLines, lineOf } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { valueOf } from "../support/value-of.ts";
import { planted, session, SHIPPED, type World, world } from "./planted.ts";

const ME = SAMPLES["turn-end"].session_id;
const BESIDE = "beside";
const ACTIVE: SessionEntry["entry"] = { kind: "session-activated", page: "canonical-sdlc" };
/** Milliseconds for a test that starts a core for each event. */
const LIMIT = 60_000;

/** A world in which these sessions are active. */
function activeIn(...sessions: readonly string[]): World {
  const one = world();
  for (const of of sessions) keepLines(one, [lineOf(at(0), ACTIVE, of)], of);
  return one;
}
/** An event of another session, whose process is recorded after all that was under way before. */
async function settled(claude: ClaudeCode, one: World): Promise<void> {
  await claude.happened("Stop", null, { ...SAMPLES["turn-end"], session_id: BESIDE });
  expect(await startsOf(one, BESIDE, 1)).toHaveLength(1);
}

describe("the process a session runs in", () => {
  test("whichever event comes first records it, beside those of the session's earlier starts", async () => {
    const harness = valueOf(await ownIdentity(deadlineIn(5000)));
    for (const name of EVENT_NAMES) {
      const one = activeIn(ME);
      keepProcesses(one, ME);
      await using claude = session(SHIPPED, {}, one);
      await reported(claude, name);
      const [earlier, now, ...more] = await startsOf(one, ME, 2);
      expect({ name, earlier: earlier?.core, harness: now?.harness, project: now?.project, more }).toEqual({ name, earlier: CORE, harness, project: one.project, more: [] });
      expect([CORE.pid, process.pid]).not.toContain(now?.core.pid);
    }
  }, LIMIT);
  test("each core records it once, however many events it hears and however many at once, and the next core once more", async () => {
    const one = activeIn(ME, BESIDE);
    const cores = new Set<number>();
    for (const starts of [1, 2]) {
      await using claude = session(SHIPPED, {}, one);
      await Promise.all((["turn-end", "prompt-submitted", "before-shell-command", "agent-start"] as const).map((name) => reported(claude, name)));
      expect(await startsOf(one, ME, starts)).toHaveLength(starts);
      for (const name of ["turn-end", "session-start-again"] as const) await reported(claude, name);
      if (starts === 1) await settled(claude, one);
      for (const { core } of processesOf(one, ME) ?? []) cores.add(core.pid);
      expect([processesOf(one, ME)?.length, cores.size]).toEqual([starts, starts]);
    }
  }, LIMIT);
  test("a session bionic is not active in leaves nothing, and once it is its next event records it", async () => {
    const one = activeIn(BESIDE);
    await using claude = session(SHIPPED, {}, one);
    await reported(claude, "turn-end");
    await settled(claude, one);
    expect(processesOf(one, ME)).toBeNull();
    await reported(claude, "before-skill");
    await reported(claude, "turn-end");
    expect(await startsOf(one, ME, 1)).toHaveLength(1);
  }, LIMIT);
  test("a session whose record is damaged and that is active all the same has it recorded too", async () => {
    const one = activeIn(ME);
    keepLines(one, ["{}"], ME);
    await using claude = session(SHIPPED, {}, one);
    await reported(claude, "turn-end");
    expect(await startsOf(one, ME, 1)).toHaveLength(1);
  });
  test("where it cannot be recorded every answer is as it is where it can, and the first event after that records it", async () => {
    const [one, shut] = [activeIn(ME, BESIDE), activeIn(ME, BESIDE)];
    const folder = dirname(processesAt(shut, ME));
    mkdirSync(folder, { recursive: true, mode: 0o700 });
    chmodSync(folder, 0o500);
    await using whole = session(SHIPPED, {}, one);
    await using claude = session(SHIPPED, {}, shut);
    for (const name of ["before-task-stop", "session-start-again", "turn-end"] as const) expect(await reported(claude, name)).toEqual(await reported(whole, name));
    await settled(claude, shut);
    expect([processesOf(shut, ME), claude.printed()]).toEqual([null, ""]);
    chmodSync(folder, 0o700);
    await reported(claude, "turn-end");
    expect(await startsOf(shut, ME, 1)).toHaveLength(1);
  }, LIMIT);
  test("it waits for no handler: one that fails and one that does not end leave it recorded", async () => {
    const instead = (name: EventName, handler: string) => planted({ "ts/events/handlers.ts": (list) => `${list}\nObject.assign(HANDLERS, { ${JSON.stringify(name)}: ${handler} });\n` });
    for (const handler of ['() => { throw new Error("planted"); }', "() => new Promise((end) => setTimeout(end, 30_000, \"not-built\"))"]) {
      const one = activeIn(ME);
      await using claude = session(instead("turn-end", handler), {}, one);
      const answer = reported(claude, "turn-end");
      expect(await startsOf(one, ME, 1)).toHaveLength(1);
      if (handler.includes("throw")) await answer;
    }
  }, LIMIT);
});
