// The activation of a session by bionic's main skill, used as a skill or typed as a command page, from end to end: which pages activate,
// what the principal is shown, what a newly active session is told of the project's open runs, and that the page does not open where the
// activation could not be recorded. Each case is put to the plugin
// as it ships, through the stub, and to the released shell, whose answer stands beside ours.
import "./preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { answerEntrance, readEvent } from "../payload/ts/claude-code/events-in.ts";
import { fixedName } from "../payload/ts/core/ids.ts";
import { type Timestamp, timestampAt } from "../payload/ts/core/time.ts";
import { BIONIC_VERSION } from "../payload/ts/core/version.ts";
import { HANDLERS } from "../payload/ts/events/handlers.ts";
import { deadlineOf } from "../payload/ts/events/table.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { type Place, read, write } from "../payload/ts/formats/format.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { idsKept, tried } from "../payload/ts/operations/kept.ts";
import { runsOf } from "../payload/ts/operations/runs.ts";
import { type Clock, clock } from "../payload/ts/system/clock.ts";
import { ownIdentity } from "../payload/ts/system/processes.ts";
import { deadlineIn } from "../payload/ts/system/signals.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { type Answer as Compared, shellAnswers } from "./compare/tool.ts";
import { idOf } from "./formats/samples.ts";
import { session, SHIPPED, storeOf, type World, world } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { handedOver, SAMPLES } from "./support/listed-event.ts";
import { processesAt, processesOf, shutProcesses } from "./support/live-session.ts";
import { directedBy, keepRun as keepRunAs } from "./support/recorded-run.ts";
import { keepLines, keptAt, lineOf } from "./support/recorded-session.ts";
import { valueOf } from "./support/value-of.ts";

type Way = "skill" | "page";
const WAYS = ["skill", "page"] as const;
const ENTRANCE = { skill: "before-skill", page: "command-page-expanded" } as const;
const REFUSES = { skill: "no-skill-without-activation", page: "no-page-without-activation" } as const;

const MAIN = "bionic:canonical-sdlc";
const VERSION_LINE = wordingOfMessage({ message: "setup-version", facts: { version: BIONIC_VERSION, folder: SHIPPED } });
const answered = (way: Way) => [{ tool: ENTRANCE[way], came: "answer" }];
const told = ({ entries, decision, reasons, context, notices, input }: Heard): readonly unknown[] => [entries, decision, reasons, context, notices, input];
/** The page opens, and nothing is said but what is shown to the principal. */
const opens = (way: Way, ...notices: readonly string[]): readonly unknown[] => [answered(way), "none", [], [], notices, null];
/** The reason of a refused skill goes to Claude, so the principal is shown a line of their own. That of a page that does not expand is shown to them. */
const refused = (way: Way, page: string, why: string): readonly unknown[] =>
  [answered(way), "refused", [wordingOfRule({ rule: REFUSES[way], facts: { page, why } })], [], way === "skill" ? [wordingOfMessage({ message: "skill-not-loaded", facts: { page, why } })] : [], null];

let one: World;
let claude: ClaudeCode;
beforeAll(() => {
  one = world();
  claude = session(SHIPPED, {}, one);
});
afterAll(() => claude.close());

/** A page is opened in a session, as Claude Code reports it. */
const open = (way: Way, of: string, page: string, by: ClaudeCode = claude): Promise<Heard> =>
  way === "skill"
    ? by.happened("PreToolUse", "Skill", { session_id: of, tool_input: { skill: page }, tool_use_id: `toolu_${of}` })
    : by.happened("UserPromptExpansion", page, { session_id: of, command_args: "" });
const recordAt = (of: string, where: World = one): string => keptAt(where, sessionRecord.place, { session: of });
/** What the record of a session holds, and null where there is none. */
function kept(of: string, where: World = one): readonly SessionEntry[] | null {
  if (!existsSync(recordAt(of, where))) return null;
  const { entries, damaged } = valueOf(read(sessionRecord, { ok: true, value: readFileSync(recordAt(of, where)) }));
  expect(damaged).toEqual([]);
  return entries;
}
const activated = (page: string): SessionEntry["entry"] => ({ kind: "session-activated", page });
const AGO = valueOf(timestampAt(Date.now() / 1000 - 600));

/** Every name the main skill may be called by. A command page is reported by two of them alone, and Claude Code asks no entry for the others. */
const NAMES: readonly (readonly [Way, string])[] = [
  ["skill", MAIN], ["skill", "canonical-sdlc"], ["skill", `/${MAIN}`], ["skill", "/canonical-sdlc"], ["page", MAIN], ["page", "canonical-sdlc"],
];
const OTHERS: readonly (readonly [Way, string])[] = [
  ["skill", "bionic:status"], ["skill", "superpowers:brainstorming"], ["skill", "other:canonical-sdlc"], ["skill", "canonical-sdlc-2"], ["skill", "//canonical-sdlc"],
  ["page", "bionic:setup"], ["page", "bionic:canonical-sdlc-2"],
];
const idOfCase = (at: number, [way, page]: readonly [Way, string]): string => `${way}-${at}-${page.replaceAll(/[^a-z0-9]/g, "-")}`;

describe("a page that is opened", () => {
  NAMES.forEach(([way, page], at) => {
    test(`${REFUSES[way]} lets it open, and the session is recorded as active before: the ${way} ${page}`, async () => {
      const of = idOfCase(at, [way, page]);
      expect(kept(of)).toBeNull();
      expect(told(await open(way, of, page))).toEqual(opens(way, VERSION_LINE));
      expect<unknown>(kept(of)).toMatchObject([{ session: of, call: way === "skill" ? `toolu_${of}` : null, override: null, entry: activated(page) }]);
    });
  });
  OTHERS.forEach(([way, page], at) => {
    test(`no other page activates: the ${way} ${page}`, async () => {
      const of = idOfCase(at, [way, page]);
      expect(told(await open(way, of, page))).toEqual(opens(way));
      expect(kept(of)).toBeNull();
      expect(told(await open(way, of, MAIN))).toEqual(opens(way, VERSION_LINE));
      expect(kept(of)).toHaveLength(1);
    });
  });
  for (const way of WAYS) {
    test(`an active session is left as it is, and the version is shown again: the ${way}`, async () => {
      const of = `again-${way}`;
      keepLines(one, [lineOf(AGO, activated("canonical-sdlc"), of)], of);
      for (let times = 0; times < 2; times += 1) expect(told(await open(way, of, MAIN))).toEqual(opens(way, VERSION_LINE));
      expect(kept(of)).toMatchObject([{ at: AGO, entry: activated("canonical-sdlc") }]);
    });
    test(`from then on the guardrails hold in the session, and not in another: the ${way}`, async () => {
      const stop = async (of: string): Promise<string> => (await claude.happened("PreToolUse", "TaskStop", { session_id: of, tool_input: { task_id: "ghost" }, tool_use_id: "toolu_stop" })).decision;
      const [of, next] = [`holds-${way}`, `beside-${way}`];
      expect([await stop(of), await stop(next)]).toEqual(["none", "none"]);
      await open(way, of, MAIN);
      expect([await stop(of), await stop(next)]).toEqual(["refused", "none"]);
    });
  }
  for (const way of WAYS) {
    test(`each use of the page records the process the session runs in, the first and one in a session that is active already: the ${way}`, async () => {
      const apart = world();
      const starts: (readonly unknown[] | null)[] = [];
      for (let times = 0; times < 2; times += 1) {
        await using again = session(SHIPPED, { session: "continued" }, apart);
        await open(way, again.session, "bionic:setup", again);
        starts.push(processesOf(apart, again.session)?.map(({ core }) => core.pid) ?? null);
        await open(way, again.session, MAIN, again);
      }
      const [first, second, ...more] = processesOf(apart, "continued") ?? [];
      expect([starts, more]).toEqual([[null, [first?.core.pid]], []]);
      const harness = valueOf(await ownIdentity(deadlineIn(5000)));
      for (const start of [first, second]) expect(start).toMatchObject({ harness, project: apart.project });
      expect([first?.core.pid === second?.core.pid, first?.core.pid === process.pid]).toEqual([false, false]);
      expect(kept("continued", apart)).toHaveLength(1);
    });
    test(`where the process cannot be recorded the session is active all the same, and that is said: the ${way}`, async () => {
      const apart = world();
      await using claude = session(SHIPPED, { session: "unkept" }, apart);
      const opened = shutProcesses(apart, "unkept");
      const said = wordingOfMessage({ message: "session-process-not-kept", facts: { session: "unkept", fault: `EACCES, at ${processesAt(apart, "unkept")}` } });
      for (const _ of ["first", "again"]) expect(told(await open(way, "unkept", MAIN, claude))).toEqual([answered(way), "none", [], [said], [VERSION_LINE], null]);
      opened();
      expect(kept("unkept", apart)).toHaveLength(1);
    });
  }
  test("an agent that uses the skill activates the session it works in, as the main thread does", async () => {
    expect((await claude.happened("PreToolUse", "Skill", { session_id: "by-agent", tool_input: { skill: MAIN }, tool_use_id: "toolu_a", agent_id: "a7f3c21", agent_type: "bionic:implementor" })).decision).toBe("none");
    expect(kept("by-agent")).toMatchObject([{ session: "by-agent", entry: activated(MAIN) }]);
  });
});

describe("whose session it is", () => {
  for (const way of WAYS) {
    test(`the event names it, and an environment that names another is not asked: the ${way}`, async () => {
      const apart = world();
      await using cleared = session(SHIPPED, { session: "after-the-clear", coreSession: "before-the-clear" }, apart);
      expect(told(await open(way, cleared.session, MAIN, cleared))).toEqual(opens(way, VERSION_LINE));
      expect(kept("after-the-clear", apart)).toHaveLength(1);
      expect(kept("before-the-clear", apart)).toBeNull();
    });
  }
  test("an event that carries no tool call id is read and answered, and a permission request names its question by the tool and its input", async () => {
    const page = { ...SAMPLES["command-page-expanded"], command_name: MAIN };
    for (const sent of [page, SAMPLES["permission-request"]]) expect(sent).not.toHaveProperty("tool_use_id");
    const store = await storeOf(world());
    const answer = await answerEntrance({ tool: "command-page-expanded", arguments: handedOver("command-page-expanded", page), id: null }, HANDLERS, { clock, store }, new AbortController().signal);
    expect(answer).toMatchObject({ failed: false });
    expect(answer?.text).not.toContain("refuses");
    const asked = valueOf(readEvent("permission-request", handedOver("permission-request", SAMPLES["permission-request"])));
    expect(asked.requested).toEqual({ of: "bionic-tool", call: { tool: "report_status", arguments: { run: "wave-1" } } });
  });
});

describe("where the activation cannot be recorded", () => {
  for (const way of WAYS) {
    test(`${REFUSES[way]}: the page does not open, and opens once the cause is mended: nothing can be written`, async () => {
      const of = `closed-${way}`;
      const folder = dirname(recordAt(of));
      mkdirSync(folder, { recursive: true, mode: 0o700 });
      chmodSync(folder, 0o500);
      expect(told(await open(way, of, MAIN))).toEqual(refused(way, MAIN, `EACCES, at ${recordAt(of)}`));
      expect(told(await open(way, of, "bionic:setup"))).toEqual(opens(way));
      chmodSync(folder, 0o700);
      expect(kept(of)).toBeNull();
      expect(told(await open(way, of, MAIN))).toEqual(opens(way, VERSION_LINE));
      expect(kept(of)).toHaveLength(1);
    });
    test(`${REFUSES[way]}: the page does not open: the session's record cannot be read or has a damaged line`, async () => {
      const of = `unread-${way}`;
      const at = `sessions/${of}/record.jsonl`;
      keepLines(one, [lineOf(AGO, activated("canonical-sdlc"), of)], of);
      chmodSync(recordAt(of), 0);
      expect(told(await open(way, of, MAIN))).toEqual(refused(way, MAIN, `${at} was not read: EACCES`));
      // What is no page of the main skill's is not held up by it.
      expect(told(await open(way, of, "bionic:setup"))).toEqual(opens(way));
      chmodSync(recordAt(of), 0o600);
      expect(told(await open(way, of, MAIN))).toEqual(opens(way, VERSION_LINE));
      keepLines(one, ["{}\n"], of);
      expect(told(await open(way, of, MAIN))).toEqual(refused(way, MAIN, `${at} is damaged at line 4`));
      expect(told(await open(way, of, "bionic:setup"))).toEqual(opens(way));
    });
  }
  test("the line for the principal names the skill and the cause", () => {
    const line = wordingOfMessage({ message: "skill-not-loaded", facts: { page: MAIN, why: "EACCES, at /p/record.jsonl" } });
    for (const said of [MAIN, "EACCES, at /p/record.jsonl", "do not hold in this session"]) expect(line).toContain(said);
    expect(line).not.toContain("\n");
  });
  test("a skill that is refused is not loaded", async () => {
    const apart = world();
    await using shut = session(SHIPPED, { session: "shut" }, apart);
    const folder = dirname(recordAt("shut", apart));
    mkdirSync(folder, { recursive: true, mode: 0o700 });
    chmodSync(folder, 0o500);
    expect((await shut.call("Skill", { skill: MAIN })).ran).toBe(false);
    chmodSync(folder, 0o700);
    expect((await shut.call("Skill", { skill: MAIN })).ran).toBe(true);
  });
  for (const way of WAYS) {
    test(`once the time is over the page does not open, and nothing is recorded any more: the ${way}`, async () => {
      const apart = world();
      const store = await storeOf(apart);
      const name = ENTRANCE[way];
      const sent = way === "skill" ? { ...SAMPLES["before-skill"], session_id: "late" } : { ...SAMPLES["command-page-expanded"], command_name: MAIN, session_id: "late" };
      /** The time is over at once, while the handler still reads, or never. */
      const answer = async (isLate: boolean): Promise<string> => {
        const timed: Clock = { ...clock, passed: () => 0, after: (_, work) => { if (isLate) queueMicrotask(work); return () => {}; } };
        return (await answerEntrance({ tool: name, arguments: handedOver(name, sent), id: null }, HANDLERS, { clock: timed, store }, new AbortController().signal))?.text ?? "";
      };
      const late = JSON.stringify(wordingOfMessage({ message: "event-late", facts: { seconds: deadlineOf(name) } }));
      expect(await answer(true)).toContain(late);
      // The handler goes on reading after it was given up. What it would still change, it has changed by then.
      await Bun.sleep(500);
      expect(kept("late", apart)).toBeNull();
      expect(await answer(false)).not.toContain(late);
      expect(kept("late", apart)).toHaveLength(1);
    });
  }
});

const DAY = 86_400;
const ago = (seconds: number): Timestamp => valueOf(timestampAt(Math.floor(Date.now() / 1000) - seconds));
interface Run {
  /** The session that directs it. Left out, none does. */
  readonly by?: string;
  /** How long ago it began, in seconds. */
  readonly began?: number;
  /** How long ago a step was taken in it. Left out, its record holds nothing of a later time than its beginning. */
  readonly last?: number;
  readonly closed?: boolean;
}
function keepRun(where: World, name: string, { by, began = 900, last, closed = false }: Run = {}): void {
  keepRunAs(where, name, {
    at: ago(began), session: by ?? "who-began-it",
    entries: [
      ...(by === undefined ? [] : [directedBy(by)]),
      ...(last === undefined ? [] : [[ago(last), { kind: "step-taken", step: 1 }] as const]),
      ...(closed ? [[ago(last ?? began), { kind: "run-closed", how: "finished", reason: null }] as const] : []),
    ],
  });
}
const damage = (where: World, run: string): void => writeFileSync(keptAt(where, runRecord.place, { run }), "{}\n");
/** A session whose last entry was made by a core that runs: the test's own process. Its first was made by one that is gone. */
async function keepLiving(where: World, of: string): Promise<void> {
  const core = valueOf(await ownIdentity(deadlineIn(5000)));
  keepLines(where, [lineOf(ago(900), activated(MAIN), of), write(sessionRecord, { at: ago(5), core, session: idOf("session", of), call: null, override: null, entry: { kind: "turn-started", turn: 1 } })], of);
}
const openRuns = (named: readonly string[], held: readonly string[] = [], open = named.length): string =>
  wordingOfRule({ rule: "open-runs-are-told", facts: { active: true, open, named, held } });
const notRead = (...runs: readonly string[]): string => wordingOfMessage({ message: "runs-not-read", facts: { runs } });

describe("the open runs of the project", () => {
  /** What a session that is not active yet hears in this world as it uses the main skill, and hears as it uses it again. */
  async function heardIn(where: World, way: Way = "skill"): Promise<{ readonly first: readonly unknown[]; readonly then: readonly unknown[]; readonly context: readonly string[] }> {
    await using newly = session(SHIPPED, { session: "newly" }, where);
    const first = await open(way, newly.session, MAIN, newly);
    return { first: told(first), then: told(await open(way, newly.session, MAIN, newly)), context: first.context };
  }
  /** The page opens, the version is shown, and the session is told this. */
  const opensWith = (way: Way, ...context: readonly string[]): readonly unknown[] => [answered(way), "none", [], context, [VERSION_LINE], null];

  for (const way of WAYS) {
    test(`a newly active session is told of them, and is told once: the ${way}`, async () => {
      const where = world();
      keepRun(where, "wave-1");
      const { first, then } = await heardIn(where, way);
      expect(first).toEqual(opensWith(way, openRuns(["wave-1"])));
      expect(then).toEqual(opens(way, VERSION_LINE));
      expect(kept("newly", where)?.map(({ entry }) => entry.kind)).toEqual(["session-activated"]);
    });
    test(`a page that does not open tells of none: the ${way}`, async () => {
      const where = world();
      keepRun(where, "wave-1");
      keepLines(where, ["{}\n"], "newly");
      expect((await heardIn(where, way)).first).toEqual(refused(way, MAIN, "sessions/newly/record.jsonl is damaged at line 2"));
    });
  }
  test("one that a living session directs is told of as held, also where that cannot be told, and one whose session's core is gone is not", async () => {
    async function held(...damaged: readonly string[]): Promise<readonly string[]> {
      const where = world();
      await keepLiving(where, "lives");
      keepLines(where, [lineOf(ago(900), activated(MAIN), "gone")], "gone");
      keepRun(where, "of-the-living", { by: "lives", last: 30 });
      keepRun(where, "of-the-gone", { by: "gone", last: 20 });
      keepRun(where, "of-the-unknown", { by: "left-no-record", last: 10 });
      for (const session of damaged) keepLines(where, ["{}"], session);
      return (await heardIn(where)).context;
    }
    const all = ["of-the-unknown", "of-the-gone", "of-the-living"];
    expect(await held()).toEqual([openRuns(all, ["of-the-living"])]);
    expect(await held("gone")).toEqual([openRuns(all, ["of-the-gone", "of-the-living"])]);
  });
  test("those of the last seven days are named, latest first by the last entry, the others counted, and a closed one is not told of", async () => {
    const where = world();
    keepRun(where, "b-early", { began: 20 * DAY, last: 2 * DAY });
    keepRun(where, "a-late", { began: 10 * DAY, last: DAY });
    keepRun(where, "c-begun", { began: 60 });
    keepRun(where, "d-quiet", { began: 20 * DAY, last: 8 * DAY });
    keepRun(where, "e-closed", { closed: true });
    expect((await heardIn(where)).context).toEqual([openRuns(["c-begun", "a-late", "b-early"], [], 4)]);
  });
  test("where only closed ones are, nothing is told", async () => {
    const where = world();
    keepRun(where, "closed", { closed: true });
    expect((await heardIn(where)).first).toEqual(opens("skill", VERSION_LINE));
  });
  test("one that cannot be read is named after those that could, and the session is active", async () => {
    const where = world();
    for (const run of ["a-damaged", "b-whole", "c-damaged"]) keepRun(where, run);
    for (const run of ["a-damaged", "c-damaged"]) damage(where, run);
    const said = notRead("runs/a-damaged/record.jsonl is damaged at line 1", "runs/c-damaged/record.jsonl is damaged at line 1");
    expect((await heardIn(where)).first).toEqual(opensWith("skill", `${openRuns(["b-whole"])}\n\n${said}`));
    expect(kept("newly", where)).toHaveLength(1);
  });
  test("where the runs cannot be listed, that is told, and the session is active", async () => {
    const where = world();
    keepRun(where, "wave-1");
    const runs = dirname(dirname(keptAt(where, runRecord.place, { run: "wave-1" })));
    chmodSync(runs, 0);
    expect((await heardIn(where)).first).toEqual(opensWith("skill", notRead("the runs of the project could not be listed: EACCES")));
    chmodSync(runs, 0o700);
    expect(kept("newly", where)).toHaveLength(1);
  });
  test("the line on those not read names each up to eight, counts the rest and says what to do", () => {
    const many = Array.from({ length: 11 }, (_, at) => `run ${at}`);
    expect(notRead(...many.slice(0, 8))).toContain(": run 0; run 1; run 2; run 3; run 4; run 5; run 6; run 7. Tell the principal");
    expect(notRead(...many)).toContain("run 7; and 3 more. Tell the principal before you begin a run or resume one.");
    expect(notRead(...many)).not.toContain("run 8");
  });
});

describe("the runs of a project, as they are gathered", () => {
  test("each is given with its state and the moment of its last entry, or of its beginning", async () => {
    const where = world();
    keepRun(where, "b-closed", { by: "s1", began: 500, last: 100, closed: true });
    keepRun(where, "a-begun", { began: 400 });
    const { runs, unread } = await runsOf(await storeOf(where));
    expect(unread).toEqual([]);
    expect<unknown>(runs.map(({ run, orchestrator, closed }) => [run, orchestrator, closed !== null])).toEqual([["a-begun", null, false], ["b-closed", "s1", true]]);
    const [begun, closed] = runs.map(({ lastEntryAt }) => Date.parse(lastEntryAt));
    expect((closed ?? 0) - (begun ?? 0)).toBeWithin(298_000, 303_000);
  });
  test("a folder in which no run was begun, and one whose name is no run's, are none", async () => {
    const where = world();
    expect(await runsOf(await storeOf(where))).toEqual({ runs: [], unread: [] });
    keepRun(where, "begun");
    for (const name of ["not-begun", "no run"]) mkdirSync(dirname(keptAt(where, runRecord.place, { run: name })), { recursive: true });
    const store = await storeOf(where);
    expect<readonly string[]>(await idsKept(runBegun.place, store)).toEqual(["begun", "not-begun"]);
    const { runs, unread } = await runsOf(store);
    expect<unknown>([runs.map(({ run }) => run), unread]).toEqual([["begun"], []]);
  });
  test("a place in which no id stands has none to list", async () => {
    const none: Place<never> = { ...runBegun.place, names: [fixedName("runs")] };
    const store = await storeOf(world());
    expect<unknown>(await tried(idsKept(none, store))).toEqual({ ok: false, error: "no id stands in this place" });
  });
  test("a reading that fails gives its reason in words, and one that does not gives its value", async () => {
    expect<unknown>(await tried(Promise.resolve(7))).toEqual({ ok: true, value: 7 });
    expect<unknown>(await tried(Promise.reject(new Error("unread")))).toEqual({ ok: false, error: "unread" });
    expect<unknown>(await tried(Promise.reject("thrown as text"))).toEqual({ ok: false, error: "thrown as text" });
  });
});

describe("beside the shell", () => {
  interface Case {
    readonly way: Way;
    readonly page: string;
    readonly active: boolean;
  }
  /** Whether the session is active afterwards, and whether the principal is shown a version. */
  type Did = { readonly active: boolean; readonly version: boolean; readonly stops: boolean };
  const cases: readonly Case[] = [...NAMES, ...OTHERS].flatMap(([way, page]) => [false, true].map((active) => ({ way, page, active })));
  const SESSION = "5f6c0d9e-1111-4222-8333-444455556666";
  let asked: Promise<readonly Compared<Case, Did>[]> | undefined;
  /** Both scripts of the shell's that stand on the event, each asked with the same input, as Claude Code asks them. */
  const shell = (): Promise<readonly Compared<Case, Did>[]> => (asked ??= shellAnswers<Case, Did>({
    commit: FINAL_BUILD, load: [], inputs: cases,
    ask: `
      git init -q .
      sent="$(jq -c --arg folder "$PWD" '.cwd = $folder')"
      for script in engage opening-line; do
        printf '%s' "$sent" | env -u CLAUDE_PROJECT_DIR -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CONFIG_DIR bash "$SHELL_TREE/hooks/$script.sh" || echo "stops"
      done
      [ -f .bionic/tmp/engaged-${SESSION}.state ] && echo active`,
    given: ({ way, page, active }) => ({
      ...(active ? { files: { [`.bionic/tmp/engaged-${SESSION}.state`]: "plan=none\n" } } : {}),
      input: JSON.stringify({ session_id: SESSION, ...(way === "skill" ? { hook_event_name: "PreToolUse", tool_name: "Skill", tool_input: { skill: page }, tool_use_id: "toolu_1" } : { hook_event_name: "UserPromptExpansion", command_name: page, command_args: "" }) }),
    }),
    read: ({ out }) => {
      const lines = out.split("\n");
      return { active: lines.includes("active"), version: lines.some((line) => line.startsWith('{"systemMessage":"bionic ')), stops: lines.includes("stops") };
    },
  }));
  cases.forEach((made, at) => {
    const { way, page, active } = made;
    test(`the ${way} ${page} in a session that is ${active ? "active" : "not active"}: both do the same`, async () => {
      const of = `shell-${at}`;
      if (active) keepLines(one, [lineOf(AGO, activated("canonical-sdlc"), of)], of);
      const heard = await open(way, of, page);
      const ours: Did = { active: kept(of) !== null, version: heard.notices.includes(VERSION_LINE), stops: heard.decision !== "none" };
      expect((await shell())[at]).toMatchObject({ input: made, value: ours });
    }, 400_000);
  });
  /** How many open runs the project has, and who directs the first. */
  interface Runs {
    readonly open: 0 | 1 | 2;
    readonly heldBy: "nobody" | "a session that is gone" | "a living session";
  }
  /** What a session that is newly active hears of a held run, and whether it directs one afterwards. */
  type Left = { readonly toldOfHeld: boolean; readonly takesUp: boolean };
  const HOLDER = "0aaaaaaa-1111-4222-8333-444455556666";
  /** Here no run is chosen for a session: where the shell binds the one that no living session holds, the session is told of it. */
  const RUNS: readonly (Runs & { readonly shell: Left })[] = [
    { open: 0, heldBy: "nobody", shell: { toldOfHeld: false, takesUp: false } },
    { open: 1, heldBy: "nobody", shell: { toldOfHeld: false, takesUp: true } },
    { open: 1, heldBy: "a session that is gone", shell: { toldOfHeld: false, takesUp: true } },
    { open: 1, heldBy: "a living session", shell: { toldOfHeld: true, takesUp: false } },
    { open: 2, heldBy: "nobody", shell: { toldOfHeld: false, takesUp: false } },
  ];
  let left: Promise<readonly Compared<Runs, Left>[]> | undefined;
  const shellOnRuns = (): Promise<readonly Compared<Runs, Left>[]> => (left ??= shellAnswers<Runs, Left>({
    commit: FINAL_BUILD, load: [], inputs: RUNS,
    ask: `
      git init -q .
      page() {
        local plan="$PWD/.bionic/docs/plans/$1.plan.md" log
        mkdir -p "\${plan%/*}"
        printf -- '---\\ncanonical_sdlc_version: 15\\n---\\n' > "$plan"
        log="$(. "$SHELL_TREE/tests/lib/run-log.sh"; run_log "$plan")" && [ -n "$log" ] || { echo "no log"; return; }
        mkdir -p "\${log%/*}"
        printf 'run/v1|ev=step|n=4|at=2026-10-04T00:00:00Z\\n' > "$log"
      }
      engage() {
        jq -nc --arg s "$1" --arg folder "$PWD" '{session_id: $s, cwd: $folder, hook_event_name: "PreToolUse", tool_name: "Skill", tool_input: {skill: "bionic:canonical-sdlc"}, tool_use_id: "toolu_1"}' |
          env -u CLAUDE_PROJECT_DIR -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CONFIG_DIR bash "$SHELL_TREE/hooks/engage.sh"
      }
      plan_of() { sed -n 's/^plan=//p' ".bionic/tmp/engaged-$1.state"; }
      [ "$1" -lt 1 ] || page wave-1
      if [ "$2" != nobody ]; then engage ${HOLDER}; echo "holder=$(plan_of ${HOLDER})"; fi
      if [ "$2" = "a living session" ]; then
        mkdir -p "$HOME/.claude/sessions"
        printf '{"pid":%s,"sessionId":"%s","cwd":"%s"}' "$$" ${HOLDER} "$PWD" > "$HOME/.claude/sessions/$$.json"
      fi
      [ "$1" -lt 2 ] || page wave-2
      echo "said=$(engage ${SESSION} | tr '\\n' ' ')"
      echo "plan=$(plan_of ${SESSION})"`,
    given: ({ open: runs, heldBy }) => ({ args: [String(runs), heldBy] }),
    read: ({ out, err }) => {
      const after = (name: string): string | undefined => out.split("\n").find((line) => line.startsWith(`${name}=`))?.slice(name.length + 1);
      const [holder, said, plan] = [after("holder"), after("said"), after("plan")];
      // A holder that did not take the run up, and a session that was never active, would each make a case of nothing.
      if (said === undefined || plan === undefined || plan === "" || holder === "none" || holder === "" || out.includes("no log")) throw new Error(`the shell did not get that far: ${out}${err}`);
      return { toldOfHeld: said.includes("is bound to live session"), takesUp: plan !== "none" };
    },
  }));
  RUNS.forEach(({ shell: expected, ...runs }, at) => {
    test(`${runs.open} open, held by ${runs.heldBy}: a held run is told of as in the shell, and none is taken up`, async () => {
      expect((await shellOnRuns())[at]?.value).toEqual(expected);
      const where = world();
      if (runs.heldBy === "a living session") await keepLiving(where, HOLDER);
      for (let of = 1; of <= runs.open; of += 1) keepRun(where, `wave-${of}`, of === 1 && runs.heldBy !== "nobody" ? { by: HOLDER } : {});
      await using newly = session(SHIPPED, { session: "newly" }, where);
      const { context } = await open("skill", newly.session, MAIN, newly);
      const names = ["wave-1", "wave-2"].slice(0, runs.open);
      expect(context).toEqual(runs.open === 0 ? [] : [openRuns(names, expected.toldOfHeld ? ["wave-1"] : [])]);
      expect(kept("newly", where)?.map(({ entry }) => entry.kind)).toEqual(["session-activated"]);
    }, 400_000);
  });
});
