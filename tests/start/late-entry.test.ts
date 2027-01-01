// A guardrail that refused because its time was over leaves one entry in its session's record, so that whoever asks why a call was
// blocked finds it there. Nothing else leaves one, and the refusal does not wait for it.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { mkdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { succeeded } from "../../payload/ts/core/result.ts";
import { HANDLERS } from "../../payload/ts/events/handlers.ts";
import { EVENT_NAMES, type EventName, TABLE } from "../../payload/ts/events/table.ts";
import { read } from "../../payload/ts/formats/format.ts";
import { sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { clock as machine, type Clock } from "../../payload/ts/system/clock.ts";
import { handedOver, reported, SAMPLES } from "../support/listed-event.ts";
import { plantedProgram, refusals, SILENT } from "../support/planted-rules.ts";
import { valueOf } from "../support/value-of.ts";
import { instead, planted, session, storeOf, type World, world } from "./planted.ts";

/** The test runner's own, which has no type for what it gives back. */
const containing: (text: string) => unknown = expect.stringContaining;

/** In place of the handlers of these events, whatever they do, one that does not end. */
const hang = (...names: readonly EventName[]) => (list: string): string =>
  `${list}\nfor (const name of ${JSON.stringify(names)}) Object.assign(HANDLERS, { [name]: () => new Promise((end) => setTimeout(end, 30_000, "not-built")) });\n`;
/** The plugin with two guardrails and one open event that do not end, and whose time is over after a second. */
const hanging = (): string => planted({
  "ts/events/handlers.ts": hang("before-task-stop", "command-page-expanded", "turn-end"),
  "ts/events/table.ts": instead("MARGIN_SECONDS = 3", "MARGIN_SECONDS = 9"),
});
const LATE = { decision: "refused", reasons: [containing("could not decide within 1 second")], entries: [{ came: "answer" }] };
const STOP = SAMPLES["before-task-stop"];
const recordOf = ({ git }: World): string => join(git, "bionic-3/sessions", STOP.session_id, "record.jsonl");

describe("LATE-ENTRY", () => {
  test("each guardrail that hangs leaves one entry with its event, its call, its session and the core; no other event leaves any", async () => {
    const one = world();
    await using claude = session(hanging(), {}, one);
    const from = machine.now();
    for (const name of ["before-task-stop", "command-page-expanded"] as const) expect(await reported(claude, name)).toMatchObject(LATE);
    for (const name of ["turn-end", "before-skill", "prompt-submitted"] as const) await reported(claude, name);
    await claude.endCore();
    const { entries: all, damaged } = valueOf(read(sessionRecord, succeeded(readFileSync(recordOf(one)))));
    // What a handler that answers in time records is its own affair.
    const entries = all.filter(({ entry }) => entry.kind === "answer-was-late");
    const left: unknown = entries.map(({ entry, call, session: of, override }) => ({ entry, call, of, override }));
    expect([damaged, left]).toEqual([[], [
      { entry: { kind: "answer-was-late", event: "before-task-stop" }, call: STOP.tool_use_id, of: STOP.session_id, override: null },
      { entry: { kind: "answer-was-late", event: "command-page-expanded" }, call: null, of: STOP.session_id, override: null },
    ]]);
    expect(new Set(entries.map(({ core }) => `${core.pid} ${core.startedAt}`)).size).toBe(1);
    expect(entries.map(({ core }) => core.pid)).not.toContain(process.pid);
    for (const { at } of entries) expect([at >= from, at <= machine.now()]).toEqual([true, true]);
  });

  test("where the entry cannot be written the refusal is the same, and the core goes on", async () => {
    const one = world();
    mkdirSync(recordOf(one), { recursive: true });
    await using claude = session(hanging(), {}, one);
    for (let i = 0; i < 2; i += 1) expect(await reported(claude, "before-task-stop")).toMatchObject(LATE);
    expect(claude.printed()).toBe("");
  });

  // ---- what is late, on a clock whose every time limit is over at once

  const hurried: Clock = { ...machine, after: (_, work) => machine.after(0.01, work) };
  async function lateFor(name: EventName, handlers: typeof HANDLERS): Promise<readonly EventName[]> {
    const program = await plantedProgram();
    const late: EventName[] = [];
    await program.answerEntrance({ tool: name, arguments: handedOver(name, SAMPLES[name]), id: null }, handlers, { clock: hurried, store: await storeOf(world()) }, new AbortController().signal, (event) => { late.push(event); });
    return late;
  }
  test("of the seventeen events each closed one is told of when it is late, and no open one", async () => {
    const endless = (): Promise<never> => new Promise(() => {});
    const late: EventName[] = [];
    for (const name of EVENT_NAMES) late.push(...await lateFor(name, { ...HANDLERS, [name]: endless }));
    expect(late).toEqual(EVENT_NAMES.filter((name) => TABLE[name].closed));
  });

  test("a refusal that was told of in time is no late one, and neither is an answer in time", async () => {
    const SHELL = "before-shell-command";
    const told: (typeof HANDLERS)[typeof SHELL] = (_, { refused }) => {
      refused({ ...SILENT, refusals: refusals("the rule's own words") });
      return new Promise(() => {});
    };
    expect(await lateFor(SHELL, { ...HANDLERS, [SHELL]: told })).toEqual([]);
    expect(await lateFor(SHELL, { ...HANDLERS, [SHELL]: async () => SILENT })).toEqual([]);
    expect(await lateFor(SHELL, { ...HANDLERS, [SHELL]: () => new Promise(() => {}) })).toEqual([SHELL]);
  });
});
