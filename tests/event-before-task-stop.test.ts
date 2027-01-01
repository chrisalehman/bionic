// The guardrail on stopping a background task from end to end: each of its rules on a stop it refuses and one it lets go on, which of
// two reasons is told, and what it does where the store cannot be read or the time is over. Each case is put to the plugin as it ships,
// through the stub, and to the released shell, whose answer stands beside ours.
import "./preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, readFileSync, symlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { answerEntrance } from "../payload/ts/claude-code/events-in.ts";
import { type Timestamp, timestampAt } from "../payload/ts/core/time.ts";
import type { Refusal } from "../payload/ts/domain/declared.ts";
import { HANDLERS } from "../payload/ts/events/handlers.ts";
import { deadlineOf } from "../payload/ts/events/table.ts";
import { type StopRequestUse, stopRequestUse } from "../payload/ts/formats/claims/stop-request-use.ts";
import { read } from "../payload/ts/formats/format.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { type Clock, clock } from "../payload/ts/system/clock.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { type Answer as Compared, shellAnswers } from "./compare/tool.ts";
import { idOf } from "./formats/samples.ts";
import { session, SHIPPED, storeOf, type World, world } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { handedOver, SAMPLES } from "./support/listed-event.ts";
import { keepJoin, keepLines, keptAt, lineOf } from "./support/recorded-session.ts";
import { valueOf } from "./support/value-of.ts";

const ago = (seconds: number): Timestamp => valueOf(timestampAt(Date.now() / 1000 - seconds));
const MINUTE = 60;

// ---- a case, in the words of neither side

type Whose = "own" | "other";
interface Agent {
  readonly name: string;
  /** None where its start was never joined to an id. */
  readonly id?: string;
  /** The session that started it, the one that took it over, and the one that closed it. */
  readonly of?: Whose;
  readonly taken?: Whose;
  readonly closed?: Whose;
}
interface Request {
  readonly for: string;
  readonly listed: boolean;
  /** In seconds. A minute unless it is said. */
  readonly ago?: number;
  readonly of?: Whose;
}
interface Case {
  /** What the call gives: none where it gives no target. */
  readonly target?: string;
  readonly agents?: readonly Agent[];
  readonly requests?: readonly Request[];
  /** The ids of shell commands the session's conversation tells of. */
  readonly background?: readonly string[];
  readonly inactive?: true;
  /** What the rule says that refuses, and none where the stop goes on. */
  readonly refused?: Refusal;
  /** The rule whose refusal the shell gives, or the first words of what it says as it lets the stop go on. */
  readonly shell: string;
}
/** The first letters of a session's id, as an address has them. Every case has two sessions of its own in the one project. */
const own = (key: string): string => `own-${key}-`;
const other = (key: string): string => `oth-${key}-`;
const sessionOf = (key: string, whose: Whose): string => `${whose === "own" ? own(key) : other(key)}11112222`;

const without = (target: string): Refusal => ({ rule: "no-stop-of-agent-without-id", says: "refuse", facts: { target } });
const unknown = (target: string): Refusal => ({ rule: "no-stop-of-unknown-target", says: "refuse", facts: { target } });
const wrong = (target: string, name: string, ...addresses: readonly string[]): Refusal => ({ rule: "no-stop-at-wrong-address", says: "refuse", facts: { target, name, addresses } });
const several = (name: string, ...agents: readonly string[]): Refusal => ({ rule: "no-stop-of-several-agents", says: "refuse", facts: { name, agents } });
const NOTHING_GIVEN: Refusal = { rule: "no-stop-without-target", says: "refuse", facts: { target: "" } };

/** Each case by what it is about. `k` is three digits of its own, so that no case meets the agents of another. */
const CASES: Readonly<Record<string, (k: string) => Case>> = {
  // a stop names what is to be stopped
  "a call that names nothing": () => ({ refused: NOTHING_GIVEN, shell: "no-stop-without-target" }),
  "a call that names it with no letter": () => ({ target: "", refused: NOTHING_GIVEN, shell: "no-stop-without-target" }),
  // an agent of this session
  "an agent at work, by its name": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}`, id: `a1${k}` }], shell: "STOP PERMITTED" }),
  "an agent at work, by its id": (k) => ({ target: `a1${k}`, agents: [{ name: `w${k}`, id: `a1${k}` }], shell: "STOP PERMITTED" }),
  "an agent at work, at this session's address": (k) => ({ target: `w${k}@session-${own(k)}`, agents: [{ name: `w${k}`, id: `a1${k}` }], shell: "STOP PERMITTED" }),
  // what nobody knows
  "a name on no list": (k) => ({ target: `ghost-${k}`, agents: [{ name: `w${k}`, id: `a1${k}` }], refused: unknown(`ghost-${k}`), shell: "no-stop-of-unknown-target" }),
  "the name of another session's agent": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}`, id: `a1${k}`, of: "other" }], refused: unknown(`w${k}`), shell: "no-stop-of-unknown-target" }),
  // a shell command in the background
  "the id of a shell command, by its form": (k) => ({ target: `b66vjp${k}`, shell: "PASSTHROUGH" }),
  "a word one letter longer than that form": (k) => ({ target: `b66vjpx${k}`, refused: unknown(`b66vjpx${k}`), shell: "no-stop-of-unknown-target" }),
  "a shell command the conversation tells of": (k) => ({ target: `xq7mkd${k}`, background: [`xq7mkd${k}`], shell: "PASSTHROUGH" }),
  "a shell command the conversation does not tell of": (k) => ({ target: `xq7mkd${k}`, background: [`other${k}`], refused: unknown(`xq7mkd${k}`), shell: "no-stop-of-unknown-target" }),
  "the beginning of an id the conversation tells of": (k) => ({ target: `xq7mkd${k}`, background: [`xq7mkd${k}2w`], refused: unknown(`xq7mkd${k}`), shell: "no-stop-of-unknown-target" }),
  "an agent without an id whose name has the form of a shell command's, which the conversation tells of too": (k) =>
    ({ target: `b66vjp${k}`, agents: [{ name: `b66vjp${k}` }], background: [`b66vjp${k}`], refused: without(`b66vjp${k}`), shell: "no-stop-of-agent-without-id" }),
  // a name that two have
  "a name that two agents at work have": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}`, id: `a1${k}` }, { name: `w${k}`, id: `a2${k}` }], refused: several(`w${k}`, `a1${k}`, `a2${k}`), shell: "no-stop-of-several-agents" }),
  "one of the two, by its id": (k) => ({ target: `a2${k}`, agents: [{ name: `w${k}`, id: `a1${k}` }, { name: `w${k}`, id: `a2${k}` }], shell: "STOP PERMITTED" }),
  // an address
  "an agent at the address of a session that has none of the name": (k) =>
    ({ target: `w${k}@session-zzzzzzzz`, agents: [{ name: `w${k}`, id: `a1${k}` }], refused: wrong(`w${k}@session-zzzzzzzz`, `w${k}`, `w${k}@session-${own(k)}`), shell: "no-stop-at-wrong-address" }),
  "an agent at an address that names no session": (k) => ({ target: `w${k}@work`, agents: [{ name: `w${k}`, id: `a1${k}` }], refused: wrong(`w${k}@work`, `w${k}`, `w${k}@session-${own(k)}`), shell: "no-stop-at-wrong-address" }),
  // which of two reasons is told
  "a name that two have, at a wrong address": (k) =>
    ({ target: `w${k}@session-zzzzzzzz`, agents: [{ name: `w${k}`, id: `a1${k}` }, { name: `w${k}`, id: `a2${k}` }], refused: several(`w${k}`, `a1${k}`, `a2${k}`), shell: "no-stop-of-several-agents" }),
  "an agent without an id, at a wrong address": (k) =>
    ({ target: `w${k}@session-zzzzzzzz`, agents: [{ name: `w${k}` }], refused: wrong(`w${k}@session-zzzzzzzz`, `w${k}`, `w${k}@session-${own(k)}`), shell: "no-stop-at-wrong-address" }),
  // an agent whose id is not known
  "an agent without an id": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}` }], refused: without(`w${k}`), shell: "no-stop-of-agent-without-id" }),
  "an agent without an id whose entry is closed": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}`, closed: "own" }], shell: "" }),
  "an id on no list": (k) => ({ target: `a9${k}`, refused: without(`a9${k}`), shell: "no-stop-of-agent-without-id" }),
  "another session's agent at that session's address": (k) =>
    ({ target: `w${k}@session-${other(k)}`, agents: [{ name: `w${k}`, id: `a1${k}`, of: "other" }], refused: without(`w${k}@session-${other(k)}`), shell: "no-stop-of-agent-without-id" }),
  // an agent that went from one session to another
  "an agent this session took over, at the address of the session that started it": (k) =>
    ({ target: `w${k}@session-${other(k)}`, agents: [{ name: `w${k}`, id: `a1${k}`, of: "other", taken: "own" }], shell: "STOP PERMITTED" }),
  "an agent another session took from this one": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}`, id: `a1${k}`, taken: "other" }], shell: "STOP PERMITTED" }),
  "an agent without an id that another session took, whose name has the form of a shell command's": (k) =>
    ({ target: `b66vjp${k}`, agents: [{ name: `b66vjp${k}`, taken: "other" }], refused: without(`b66vjp${k}`), shell: "no-stop-of-agent-without-id" }),
  "an agent without an id that another session took and closed": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}`, taken: "other", closed: "other" }], shell: "no-stop-of-agent-without-id" }),
  "a name this session gave again once another session had taken its first agent and closed it": (k) =>
    ({ target: `w${k}`, agents: [{ name: `w${k}`, id: `a1${k}`, taken: "other", closed: "other" }, { name: `w${k}`, id: `a2${k}` }], shell: "no-stop-of-several-agents" }),
  // a request of the orchestrator's
  "an agent without an id whose stop was asked for": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}` }], requests: [{ for: `w${k}`, listed: true }], shell: "STOP ORDERED" }),
  "a name that two have, whose stop was asked for": (k) => ({ target: `w${k}`, agents: [{ name: `w${k}`, id: `a1${k}` }, { name: `w${k}`, id: `a2${k}` }], requests: [{ for: `w${k}`, listed: true }], shell: "STOP ORDERED" }),
  "an agent whose stop was asked for more than half an hour ago": (k) =>
    ({ target: `w${k}`, agents: [{ name: `w${k}` }], requests: [{ for: `w${k}`, listed: true, ago: 31 * MINUTE }], refused: without(`w${k}`), shell: "no-stop-of-agent-without-id" }),
  "an agent whose stop another session asked for": (k) =>
    ({ target: `w${k}`, agents: [{ name: `w${k}` }], requests: [{ for: `w${k}`, listed: true, of: "other" }], refused: without(`w${k}`), shell: "no-stop-of-agent-without-id" }),
  "an agent on no list whose stop was asked for": (k) => ({ target: `ghost-${k}`, requests: [{ for: `ghost-${k}`, listed: false }], shell: "STOP RECORDED" }),
  "an agent on another session's list whose stop was asked for as that of one on none": (k) =>
    ({ target: `w${k}`, agents: [{ name: `w${k}`, id: `a1${k}`, of: "other" }], requests: [{ for: `w${k}`, listed: false }], refused: unknown(`w${k}`), shell: "no-stop-of-unknown-target" }),
  "an agent of this list whose stop was asked for as that of one on none": (k) =>
    ({ target: `w${k}`, agents: [{ name: `w${k}` }], requests: [{ for: `w${k}`, listed: false }], refused: without(`w${k}`), shell: "no-stop-of-agent-without-id" }),
  // where bionic is not active
  "a session in which bionic is not active": (k) => ({ target: `ghost-${k}`, inactive: true, shell: "" }),
};
/** Where we and the shell part, and why that is so. */
const DIFFERENT: Readonly<Record<string, string>> = {
  "an agent without an id that another session took and closed": "an agent is held by the session that took it last, so that it was closed there counts",
  "a name this session gave again once another session had taken its first agent and closed it": "an agent is held by the session that took it last, so its name is free once it is closed there",
};
const cases = Object.entries(CASES).map(([what, make], at) => {
  const key = String(at + 100);
  return { what, key, ...make(key) };
});
type Made = Case & { readonly what: string; readonly key: string };

// ---- a case as our store has it

/** Lays a case out in a world: the two sessions' records, the joined agents, and the conversation. */
function layOut(one: World, { key, agents = [], requests = [], background = [], inactive }: Made): { readonly transcript: string } {
  const lines: Record<Whose, string[]> = { own: [], other: [] };
  const say = (whose: Whose, seconds: number, entry: SessionEntry["entry"]): void => { lines[whose].push(lineOf(ago(seconds), entry, sessionOf(key, whose))); };
  for (const whose of ["own", "other"] as const) if (inactive === undefined) say(whose, 40 * MINUTE, { kind: "session-activated", page: "canonical-sdlc" });
  agents.forEach(({ name, id, of = "own", taken, closed }, at) => {
    const agentCall = idOf("tool-call", `call-${key}-${at}`);
    say(of, 30 * MINUTE, { kind: "agent-started", agentCall, name, role: "bionic:implementor", run: null, task: null, worktree: null, brief: null });
    if (id !== undefined) keepJoin(one, agentCall, id, ago(29 * MINUTE));
    if (taken !== undefined) say(taken, 20 * MINUTE, { kind: "agent-adopted", agentCall, from: idOf("session", sessionOf(key, of)), reason: null });
    if (closed !== undefined) say(closed, 10 * MINUTE, { kind: "agent-entry-closed", agentCall, how: "closed" });
  });
  requests.forEach(({ for: asked, listed, ago: since = MINUTE, of = "own" }, at) => {
    say(of, since, { kind: "stop-requested", request: idOf("stop-request", `r-${key}-${at}`), agent: idOf("agent", asked), listed, reason: "asked" });
  });
  for (const whose of ["own", "other"] as const) if (lines[whose].length > 0) keepLines(one, lines[whose], sessionOf(key, whose));
  const transcript = join(one.project, `${key}.jsonl`);
  writeFileSync(transcript, conversation(background));
  return { transcript };
}
const conversation = (background: readonly string[]): string =>
  ["", ...background].map((id) => `${JSON.stringify({ type: "user", toolUseResult: { stdout: "", ...(id === "" ? {} : { backgroundTaskId: id }) } })}\n`).join("");

const LISTED = [{ tool: "before-task-stop", came: "answer" }];
const given = (target: string | undefined) => (target === undefined ? {} : { task_id: target });
let one: World;
let claude: ClaudeCode;
beforeAll(() => {
  one = world();
  claude = session(SHIPPED, {}, one);
});
afterAll(() => claude.close());
/** The stop of a case, as Claude Code reports it. */
const stop = (made: Made, more: Readonly<Record<string, unknown>> = {}): Promise<Heard> =>
  claude.happened("PreToolUse", "TaskStop", { session_id: sessionOf(made.key, "own"), tool_input: given(made.target), tool_use_id: `toolu_${made.key}`, ...more });
const told = ({ entries, decision, reasons, context, notices, input }: Heard): readonly unknown[] => [entries, decision, reasons, context, notices, input];
const PASSED = [LISTED, "none", [], [], [], null];
const refusedBy = (refusal: Refusal): readonly unknown[] => [LISTED, "refused", [wordingOfRule(refusal)], [], [], null];
/** A case of this test's own, under a key no case of the table has. */
const more = (key: string, made: Omit<Case, "shell">): Made => ({ what: key, key, shell: "", ...made });

describe("each rule", () => {
  for (const made of cases) {
    test(`${made.refused === undefined ? "lets go on" : `${made.refused.rule} refuses`}: ${made.what}`, async () => {
      const { transcript } = layOut(one, made);
      expect(told(await stop(made, { transcript_path: transcript }))).toEqual(made.refused === undefined ? PASSED : refusedBy(made.refused));
    });
  }
  test("an agent's stop of another is judged as the main thread's is", async () => {
    const made = more("900", { target: "w900", agents: [{ name: "w900" }] });
    layOut(one, made);
    expect(told(await stop(made, { agent_id: "a7f3c21", agent_type: "bionic:implementor" }))).toEqual(refusedBy(without("w900")));
  });
  test("a call that is refused does not stop the task, and one that is let go on does", async () => {
    await using open = session(SHIPPED, { session: sessionOf("901", "own") }, one);
    layOut(one, more("901", { agents: [{ name: "w901", id: "a1901" }] }));
    for (const [target, ran] of [["ghost-901", false], ["w901", true]] as const) expect((await open.call("TaskStop", { task_id: target })).ran).toBe(ran);
  });
});

describe("the request for an agent on no list", () => {
  const useAt = (key: string): string => keptAt(one, stopRequestUse.place, { session: sessionOf(key, "own"), "stop-request": `r-${key}-0` });
  function useOf(key: string): StopRequestUse | null {
    const file = valueOf(read(stopRequestUse, { ok: true, value: existsSync(useAt(key)) ? readFileSync(useAt(key)) : null }));
    return file.found ? file.value : null;
  }

  test("it lets one stop go on, which is kept as its use, and the next is refused", async () => {
    const made = more("910", { target: "ghost-910", requests: [{ for: "ghost-910", listed: false }] });
    layOut(one, made);
    expect(useOf("910")).toBeNull();
    expect(told(await stop(made))).toEqual(PASSED);
    expect<unknown>(useOf("910")).toMatchObject({ session: sessionOf("910", "own"), call: "toolu_910", agent: "ghost-910" });
    expect(told(await stop(made, { tool_use_id: "toolu_again" }))).toEqual(refusedBy(unknown("ghost-910")));
    expect<unknown>(useOf("910")).toMatchObject({ call: "toolu_910" });
  });
  test("of two stops at once it lets one go on", async () => {
    const made = more("911", { target: "ghost-911", requests: [{ for: "ghost-911", listed: false }] });
    layOut(one, made);
    const both = await Promise.all([stop(made), stop(made, { tool_use_id: "toolu_at_once" })]);
    expect(both.map(({ decision }) => decision).toSorted()).toEqual(["none", "refused"]);
  });
  test("a request for an agent of the list is not used up", async () => {
    const made = more("912", { target: "w912", agents: [{ name: "w912" }], requests: [{ for: "w912", listed: true }] });
    layOut(one, made);
    for (const call of ["toolu_first", "toolu_second"]) expect(told(await stop(made, { tool_use_id: call }))).toEqual(PASSED);
    expect(useOf("912")).toBeNull();
  });
  test("where its use cannot be kept the stop is refused, and the reason says where", async () => {
    const made = more("913", { target: "ghost-913", requests: [{ for: "ghost-913", listed: false }] });
    layOut(one, made);
    const folder = dirname(dirname(useAt("913")));
    mkdirSync(folder);
    chmodSync(folder, 0o500);
    expect(told(await stop(made))).toEqual(refusedBy({ rule: "no-stop-without-use-of-its-request", says: "refuse", facts: { target: "ghost-913", why: `EACCES, at ${dirname(useAt("913"))}` } }));
    chmodSync(folder, 0o700);
    expect(told(await stop(made))).toEqual(PASSED);
  });
});

describe("what cannot be read", () => {
  const BLOCKED = [[{ tool: "before-task-stop", came: "failure" }], "refused"];
  const came = ({ entries, decision }: Heard): readonly unknown[] => [entries, decision];
  const recordAt = (key: string, whose: Whose): string => keptAt(one, sessionRecord.place, { session: sessionOf(key, whose) });

  test("no stop goes on where the session's record cannot be read or has a damaged line, and the next session's stop is answered", async () => {
    const made = more("920", { target: "w920", agents: [{ name: "w920", id: "a1920" }] });
    layOut(one, made);
    expect(told(await stop(made))).toEqual(PASSED);
    chmodSync(recordAt("920", "own"), 0);
    expect(came(await stop(made))).toEqual(BLOCKED);
    chmodSync(recordAt("920", "own"), 0o600);
    keepLines(one, ["{}\n"], sessionOf("920", "own"));
    expect(came(await stop(made))).toEqual(BLOCKED);
    const next = more("921", { target: "w921", agents: [{ name: "w921", id: "a1921" }] });
    layOut(one, next);
    expect(told(await stop(next))).toEqual(PASSED);
  });
  test("another session's record that cannot be read holds up no stop of this one", async () => {
    const made = more("922", { target: "w922", agents: [{ name: "w922", id: "a1922" }] });
    layOut(one, made);
    chmodSync(recordAt("922", "other"), 0);
    expect(told(await stop(made))).toEqual(PASSED);
    expect(told(await stop({ ...made, target: "ghost-922" }))).toEqual(refusedBy(unknown("ghost-922")));
  });
  test("where the sessions of the project cannot be listed no stop goes on", async () => {
    const apart = world();
    await using open = session(SHIPPED, {}, apart);
    layOut(apart, more("923", { agents: [{ name: "w923", id: "a1923" }] }));
    const sessions = dirname(dirname(keptAt(apart, sessionRecord.place, { session: "any" })));
    const ask = (): Promise<Heard> => open.happened("PreToolUse", "TaskStop", { session_id: sessionOf("923", "own"), tool_input: given("w923"), tool_use_id: "toolu_923" });
    expect(told(await ask())).toEqual(PASSED);
    chmodSync(sessions, 0o300);
    expect(came(await ask())).toEqual(BLOCKED);
    chmodSync(sessions, 0o700);
  });
  test("a conversation that ends in the middle of a letter tells of the shell commands before it", async () => {
    const made = more("925", { target: "xq7mkd925" });
    const { transcript } = layOut(one, made);
    writeFileSync(transcript, Buffer.concat([Buffer.from(conversation(["xq7mkd925"])), Buffer.from("é").subarray(0, 1)]));
    expect(told(await stop(made, { transcript_path: transcript }))).toEqual(PASSED);
  });
  test("a conversation that is not there, may not be read, is no file or is a link tells of no shell command", async () => {
    const made = more("924", { target: "xq7mkd924", background: ["xq7mkd924"] });
    const { transcript } = layOut(one, made);
    expect(told(await stop(made, { transcript_path: transcript }))).toEqual(PASSED);
    symlinkSync(transcript, `${transcript}.link`);
    const refused = refusedBy(unknown("xq7mkd924"));
    for (const path of [`${transcript}.link`, `${transcript}.gone`, one.project, ""]) expect(told(await stop(made, { transcript_path: path }))).toEqual(refused);
    chmodSync(transcript, 0);
    expect(told(await stop(made, { transcript_path: transcript }))).toEqual(refused);
  });
});

describe("a late answer", () => {
  test("once the time is over the stop is refused, and no request is used up for it", async () => {
    const apart = world();
    const store = await storeOf(apart);
    layOut(apart, more("930", { requests: [{ for: "ghost-930", listed: false }] }));
    const used = keptAt(apart, stopRequestUse.place, { session: sessionOf("930", "own"), "stop-request": "r-930-0" });
    const sent = { ...SAMPLES["before-task-stop"], session_id: sessionOf("930", "own"), tool_input: given("ghost-930") };
    /** The time is over at once, while the handler still reads, or never. */
    const answer = async (isLate: boolean): Promise<string> => {
      const timed: Clock = { ...clock, passed: () => 0, after: (_, work) => { if (isLate) queueMicrotask(work); return () => {}; } };
      return (await answerEntrance({ tool: "before-task-stop", arguments: handedOver("before-task-stop", sent), id: null }, HANDLERS, { clock: timed, store }, new AbortController().signal))?.text ?? "";
    };
    const { hookSpecificOutput: refused } = JSON.parse(await answer(true)) as { readonly hookSpecificOutput: unknown };
    expect(refused).toMatchObject({ permissionDecision: "deny", permissionDecisionReason: wordingOfMessage({ message: "event-late", facts: { seconds: deadlineOf("before-task-stop") } }) });
    // The handler goes on reading after it was given up. What it would still change, it has changed by then.
    await Bun.sleep(500);
    expect(existsSync(used)).toBe(false);
    expect([await answer(false), existsSync(used)]).toEqual(["{}", true]);
  });
});

describe("beside the shell", () => {
  /** The shell's words for each rule, as its first line has them. */
  const SAYS: readonly (readonly [string, string])[] = [
    ["this stop names no target", "no-stop-without-target"], ["this target is on no roster row of this session", "no-stop-of-unknown-target"],
    ["that name has more than one live row", "no-stop-of-several-agents"], ["that alias is not accepted for this agent", "no-stop-at-wrong-address"],
    ["the session roster carries no id for it", "no-stop-of-agent-without-id"],
  ];
  const GOES_ON = ["STOP PERMITTED", "STOP ALLOWED", "STOP ORDERED", "STOP RECORDED", "PASSTHROUGH"];

  /** A case as the shell's own files have it. Each line of `rows` is a session and the members of one row of its list. */
  function filesOf({ key, agents = [], requests = [], background = [], inactive }: Made): Readonly<Record<string, string>> {
    const rows: string[] = [];
    const state: Record<string, string> = {};
    const add = (name: string, line: string): void => { state[`.bionic/tmp/${name}.state`] = `${state[`.bionic/tmp/${name}.state`] ?? ""}${line}\n`; };
    agents.forEach(({ name, id = "", of = "own", taken, closed }, at) => {
      const row = (whose: Whose, from: readonly string[]): string => [
        sessionOf(key, whose), `status=${id === "" ? "intended" : "identified"}`, `session=${sessionOf(key, whose)}`, `name=${name}`, `agent_id=${id}`, `launched_at=${ago(30 * MINUTE)}`,
        "subagent_type=implementor", "deliverable=work.md", `tool_use_id=call-${at}`, "plan=none", ...from,
      ].join("\t");
      rows.push(row(of, []));
      if (taken !== undefined) rows.push(row(taken, [`adopted_from=${sessionOf(key, of)}`]));
      if (closed !== undefined) add(`sweeper-${sessionOf(key, closed)}`, `sweeper-ledger/v1|event=ack|name=${name}|at=${ago(10 * MINUTE)}|by=human|reason=abandoned`);
    });
    for (const { for: asked, listed, ago: since = MINUTE, of = "own" } of requests) {
      const at = `at=${ago(since)}|epoch=${Math.floor(Date.now() / 1000) - since}|session=${sessionOf(key, of)}`;
      add(`stop-orders-${sessionOf(key, of)}`, listed ? `stop-order/v1|${at}|by=human|target=${asked}` : `stop-unrostered/v1|${at}|by=orchestrator|why=asked|target=${asked}`);
    }
    if (inactive === undefined) add(`engaged-${sessionOf(key, "own")}`, "");
    return { ...state, ".bionic/tmp/kept": "", rows: rows.map((row) => `${row}\n`).join(""), "conversation.jsonl": conversation(background) };
  }
  let asked: Promise<readonly Compared<Made, string>[]> | undefined;
  const shell = (): Promise<readonly Compared<Made, string>[]> => (asked ??= shellAnswers<Made, string>({
    commit: FINAL_BUILD, load: ["payload/scripts/lib/roster.sh"], inputs: cases,
    ask: `
      git init -q .
      while IFS=$'\\t' read -r -a words; do
        list=.bionic/tmp/roster-\${words[0]}.state; [ -f "$list" ] || roster_header > "$list"
        roster_row "\${words[@]:1}" >> "$list"
      done < rows
      sent="$(jq -c --arg folder "$PWD" '.cwd = $folder | .transcript_path = $folder + "/conversation.jsonl"')"
      printf '%s' "$sent" | env -u CLAUDE_PROJECT_DIR -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CONFIG_DIR bash "$SHELL_TREE/hooks/stop.sh"`,
    given: (made) => ({ files: filesOf(made), input: JSON.stringify({ hook_event_name: "PreToolUse", tool_name: "TaskStop", session_id: sessionOf(made.key, "own"), tool_input: given(made.target), tool_use_id: "toolu_1" }) }),
    read: ({ err, rc }) => {
      const [line = ""] = err.split("\n");
      if (rc === 0) return err === "" ? "" : GOES_ON.find((words) => line.startsWith(words)) ?? line;
      return SAYS.find(([words]) => line.startsWith(`bionic: stop refused — ${words}`))?.[1] ?? `${rc}: ${line}`;
    },
  }));

  for (const { what, key, refused, shell: says } of cases) {
    const ours = refused?.rule ?? null;
    const isSame = ours === (GOES_ON.includes(says) || says === "" ? null : says);
    const why = DIFFERENT[what];
    const we = ours === null ? "let it go on" : `refuse by ${ours}`;
    test(`${what}: ${isSame ? `both ${we}` : `the shell refuses by ${says}, and we ${we}, for ${why}`}`, async () => {
      expect((await shell()).find(({ input }) => input.key === key)?.value).toBe(says);
      expect(isSame).toBe(why === undefined);
    }, 400_000);
  }
});
