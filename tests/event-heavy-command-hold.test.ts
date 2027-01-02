// The holding of a heavy command as the last part of the answer to a shell command: its rule on a command it refuses and on one it lets
// go on, where it stands among the other rules, what is asked for and recorded, and what becomes of it where the store fails. Each case is
// put to the plugin through the stub, on a machine whose load is given.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { overrideUse } from "../payload/ts/formats/claims/override-use.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { ownIdentity } from "../payload/ts/system/processes.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import { idOf } from "./formats/samples.ts";
import type { World } from "./start/planted.ts";
import { admissionAt, admissionOf } from "./support/admission-record.ts";
import { type Command, headOf, kept, PROMPT, type Setting, testEntries, type Typed, worldOf } from "./support/guarded-command.ts";
import { type Answered, answered, full, givenBack, heldFor, openWith, toldOfRoom, tryAgainAt } from "./support/held-command.ts";
import { keptAt, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { keepInRun, RUN } from "./support/run-on-disk.ts";
import { valueOf } from "./support/value-of.ts";

const LIMIT = 60_000;
/** So short that a case is over soon, and longer than one measuring. */
const SHORT = heldFor(3);
/** It may stay on the main thread, and is held. */
const HEAVY = "npm test";
const MINUTE = { timeout: 60_000 };

interface Put extends Setting {
  readonly command?: Command;
  readonly typed?: Typed;
  /** There is room. */
  readonly room?: true;
}
async function put({ command = HEAVY, typed = MINUTE, room, ...setting }: Put): Promise<{ readonly one: World; readonly of: Answered }> {
  const one = worldOf(setting);
  if (room !== true) await full(one);
  await using claude = openWith(SHORT, one);
  return { one, of: await answered(claude, one, typeof command === "string" ? command : command(one), typed, setting) };
}
const requests = (one: World) => (existsSync(admissionAt(one)) ? admissionOf(one).entries : []).flatMap((entry) => (entry.kind === "slot-requested" && entry.work.kind === "heavy-command" ? [entry] : []));
const told = (one: World): readonly string[] => kept(one, "told").map(({ what }) => what);

describe("RULES", () => {
  test("no-heavy-command-without-room refuses a heavy command where no room came, and lets it go on where there is room", async () => {
    const { one, of } = await put({});
    expect(kept(one, "told")).toEqual([{ kind: "told", what: "no-heavy-command-without-room", about: tryAgainAt(of) }]);
    // Its request is out of the way of those behind it.
    expect([requests(one).length, admissionOf(one).standing.includes("toolu_1")]).toEqual([1, false]);
    const { one: other, of: gone } = await put({ room: true });
    expect(gone.heard).toMatchObject({ decision: "none", reasons: [], context: [], input: null, entries: [{ came: "answer" }] });
    expect([admissionOf(other).standing, told(other)]).toEqual([["toolu_1"], []]);
  }, LIMIT);
  test.each<readonly [string, string, Typed]>([["that only reads", "ls -la", {}], ["that is light", "npm install", MINUTE]])("a command %s asks for no room on a full machine", async (_, command, typed) => {
    const { one, of } = await put({ command, typed });
    expect([of.heard.decision, requests(one)]).toEqual(["none", []]);
  }, LIMIT);
  test("what stands in the way for another reason is told alone, and no room is asked for it", async () => {
    const { one, of } = await put({ command: `git push origin work:main; ${HEAVY}` });
    expect(of.heard).toMatchObject({ decision: "refused", reasons: [wordingOfRule({ rule: "no-push-to-protected-branch", facts: { branch: "main" } })] });
    expect([requests(one), told(one)]).toEqual([[], []]);
  }, LIMIT);
  test("the principal is asked nothing about a command that has no room, and is asked where it has", async () => {
    const command = `git push origin trunk; ${HEAVY}`;
    const { one, of } = await put({ command });
    tryAgainAt(of);
    expect(kept(one, "action-let-through")).toEqual([]);
    const { one: other, of: asked } = await put({ command, room: true });
    expect([asked.heard.decision, kept(other, "action-let-through").length]).toEqual(["asked", 1]);
  }, LIMIT);
  test("a test run that has no room is not recorded as one, and one that has is", async () => {
    const named = { configuration: `regression-command: ${HEAVY}\n`, typed: {} };
    const { one, of } = await put({ ...named });
    tryAgainAt(of);
    expect(testEntries(one, "main-checkout")).toEqual([]);
    const { one: other, of: gone } = await put({ ...named, room: true });
    expect(gone.heard).toMatchObject({ decision: "none", reasons: [], context: [] });
    expect(testEntries(other, "main-checkout")).toHaveLength(1);
  }, LIMIT);
  test("an override that opens the command is not used up where it has no room, and opens it once there is", async () => {
    const one = worldOf({});
    await using claude = openWith(SHORT, one);
    const typed = (call: string) => answered(claude, one, HEAVY, { call });
    expect((await typed("toolu_1")).heard.decision).toBe("refused");
    const key = kept(one, "refused")[0]?.key;
    if (key == null) throw new Error("the refusal has no key");
    expect(key.rules).toEqual(["heavy-command-goes-to-an-agent"]);
    keepInRun(one, at(3), [{ kind: "override-given", key, commit: headOf(one.project), direction: PROMPT }]);
    const work = await full(one);
    const use = keptAt(one, overrideUse.place, { "tool-call": "toolu_yes" });
    tryAgainAt(await typed("toolu_2"));
    expect([existsSync(use), kept(one, "action-let-through")]).toEqual([false, []]);
    givenBack(one, work);
    // Else the refusal would hold until the time it named.
    toldOfRoom(one, "a wait ended in room");
    expect((await typed("toolu_3")).heard.decision).toBe("none");
    expect(existsSync(use)).toBe(true);
  }, LIMIT);
});

describe("REQUEST", () => {
  test("it names the call and the Claude Code that hosts the core, and nothing of the core", async () => {
    const { one } = await put({ room: true });
    const [request, ...more] = requests(one);
    // The stub starts the core, as Claude Code does, and runs in this process.
    const host = valueOf(await ownIdentity(deadlineIn(5000)));
    expect([request?.work, request?.harness, more]).toEqual([{ kind: "heavy-command", session: idOf("session", SESSION), call: idOf("tool-call", "toolu_1") }, host, []]);
    expect(Object.keys(request ?? {}).sort()).toEqual(["cores", "harness", "kind", "request", "room", "work"]);
  }, LIMIT);
  test("several heavy commands of one text run one after another, and ask once for the most costly of them", async () => {
    const { one } = await put({ command: "npm test; next build", room: true });
    const { one: other } = await put({ command: "npm test", room: true });
    // Nobody measured a compile, which takes what it finds.
    expect([requests(one).length, requests(other).length]).toEqual([1, 1]);
    expect(requests(one)[0]?.cores ?? 0).toBeGreaterThan(requests(other)[0]?.cores ?? 0);
  }, LIMIT);
  test("one of a cost nobody measured asks at each look for what it finds then, and not for what there was at first", async () => {
    const one = worldOf({});
    await full(one);
    // A look takes two seconds, and more on a busy machine.
    await using claude = openWith(heldFor(10), one);
    await answered(claude, one, "next build", MINUTE);
    const looks = admissionOf(one).entries.flatMap((entry) => (entry.kind === "room-seen" ? [entry.cores] : []));
    expect(looks.length).toBeGreaterThan(0);
    expect(looks.map((cores) => typeof cores)).toEqual(looks.map(() => "number"));
  }, LIMIT);
});

describe("STORE", () => {
  const shut = (path: (one: World) => string, mode = 0) => (one: World): (() => void) => { const at = path(one); chmodSync(at, mode); return () => chmodSync(at, 0o700); };
  const cut = (path: (one: World) => string) => (one: World): (() => void) => { appendFileSync(path(one), "\n{\"cut"); return () => {}; };
  const ofSession = (one: World): string => keptAt(one, sessionRecord.place, { session: SESSION });
  const home = (one: World): string => dirname(admissionAt(one));
  test.each<readonly [string, (one: World) => () => void, "none" | "refused"]>([
    ["the record of admission control cannot be read", shut(admissionAt), "none"],
    ["the record of admission control takes no more entries", shut(admissionAt, 0o400), "none"],
    ["the folder of admission control cannot be opened", shut(home), "none"], ["the session's record cannot be read, on which every command rests", shut(ofSession), "refused"],
  ])("where %s, a heavy command does not run", async (_, fault, light) => {
    const one = worldOf({});
    await full(one, 0.1);
    await using claude = openWith(SHORT, one);
    const mended = fault(one);
    const { heard } = await answered(claude, one, HEAVY, MINUTE);
    const other = (await answered(claude, one, "ls")).heard.decision;
    mended();
    expect([heard.decision, heard.entries.map(({ came }) => came)]).toEqual(["refused", ["failure"]]);
    expect(other).toBe(light);
  }, LIMIT);
  test.each([["admission control", "record.jsonl"], ["what was measured", "costs.jsonl"]])("a line of the record of %s that another session left cut off holds up nothing", async (_, file) => {
    const one = worldOf({});
    await full(one, 0.1);
    cut((of) => join(home(of), file))(one);
    await using claude = openWith(SHORT, one);
    expect((await answered(claude, one, HEAVY, MINUTE)).heard.decision).toBe("none");
  }, LIMIT);
  test("where no wait can be recorded the refusal is told all the same, and the next command is held anew", async () => {
    const one = worldOf({});
    await full(one);
    await using claude = openWith(SHORT, one);
    chmodSync(ofSession(one), 0o400);
    for (const call of ["toolu_1", "toolu_2"]) {
      const of = await answered(claude, one, HEAVY, { ...MINUTE, call });
      tryAgainAt(of);
      expect(of.seconds).toBeGreaterThanOrEqual(3);
    }
  }, LIMIT);
  test("the run's record is not asked for, so one that is cut off holds up no heavy command", async () => {
    const { of } = await put({ room: true, then: cut((one) => keptAt(one, runRecord.place, { run: RUN })) });
    expect(of.heard.decision).toBe("none");
  }, LIMIT);
});
