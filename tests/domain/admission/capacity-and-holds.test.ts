// What the machine has room for, what work is promised of it, and what becomes of a heavy command: for each rule what it speaks on and what
// it lets pass, and the places of the shell these rules carry. No case reads a file or a clock.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { maskCommand } from "../../../payload/ts/core/mask.ts";
import { coresForWork, FIGURE_SECONDS, type MachineNow } from "../../../payload/ts/domain/admission/capacity.ts";
import { heavyCommandsIn, isInTheBackground, sentToTheBackgroundBy, type TypedCommand } from "../../../payload/ts/domain/admission/heavy-commands.ts";
import {
  coresForACommand, coresForAWritingAgent, coresKeptBackAreThere, heavyCommandGoesToAnAgent, heavyCommandIsHeld, heavyCommandIsMoreForAnAgent, heavyCommandRunsInTheForeground,
  HOLD_SECONDS, loadRules, loadIsMeasuredAgain, noFullTestRunByAnAgent, noHeavyCommandWithoutRoom, noWritingAgentWithoutRoom, roomOfTheMachine, roomRefusedUntil, testFileRunsThroughTheRunner, TRY_AGAIN_SECONDS, writingAgentsThatFit,
} from "../../../payload/ts/domain/admission/load-rules.ts";
import { raisedBy } from "../../../payload/ts/domain/admission/promised-cores.ts";
import { atItsPlace } from "../../../payload/ts/domain/admission/slots.ts";
import { allRules } from "../../../payload/ts/domain/declared.ts";
import { readCommand } from "../../../payload/ts/domain/shell-command/command-text.ts";
import { commandsRun } from "../../../payload/ts/domain/shell-command/where.ts";
import type { AdmissionEntry } from "../../../payload/ts/formats/home-store/admission-record.ts";
import type { SessionEntry } from "../../../payload/ts/formats/records/session-record.ts";
import type { MeasuredCost } from "../../../payload/ts/formats/home-store/measured-costs.ts";
import { wordings } from "../../../payload/ts/messages/rules/admission.ts";
import { idOf } from "../../formats/samples.ts";
import { at, faultsIn, placesOf, ruleCases, WRONG_CARRIERS } from "../../support/rule-cases.ts";

const { rule, tried } = ruleCases();

// ---- the machine: 16 cores, of which the settings nobody made leave 13.72 for work

const settings = (sharePercent: number, coresKeptBack: number) => ({ sharePercent, coresKeptBack });
const used = (cores: number, end = 0) => ({ at: at(end), cores, overSeconds: 2 });
const machine = (other: Partial<MachineNow> = {}): MachineNow =>
  ({ cores: 16, settings: null, load: { cores: used(5), memoryUsedPercent: 40 }, memoryWithoutBionic: null, promised: 0, ...other });
const load = (cores: number | null, memoryUsedPercent: number | null) => ({ load: { cores: cores === null ? null : used(cores), memoryUsedPercent } });

describe("the cores there are for work", () => {
  for (const [what, cores, set, expected] of [
    ["92 percent less one core where nothing was set", 16, null, 13.72],
    ["the share and the cores kept back that were set", 16, settings(50, 2.5), 5.5],
    ["never less than one core, with every core kept back too", 8, settings(92, 8), 1],
    ["one core kept back where more is set than the machine has", 8, settings(100, 9), 7],
    ["92 percent where the share is none from 1 to 100", 10, settings(0, 1), 8.2],
    ["92 percent where the share is over 100", 10, settings(150, 1), 8.2],
  ] as const) test(what, () => expect(coresForWork({ cores, settings: set })).toBeCloseTo(expected, 9));
});

describe("room-of-the-machine", () => {
  tried.add(roomOfTheMachine.name);
  const cases: readonly (readonly [string, Partial<MachineNow>, readonly [inUse: number, capacity: number] | null])[] = [
    ["the cores in use and those there are for work", {}, [5, 13.72]],
    ["no room where the memory in use is over the share", load(5, 93), [5, 0]],
    ["room where it is the share itself", load(5, 92), [5, 13.72]],
    ["no room where what bionic found without its own work is over the share, while some is at work", { memoryWithoutBionic: 95, promised: 1 }, [5, 0]],
    ["what bionic found then counts for nothing once none is at work", { memoryWithoutBionic: 95 }, [5, 13.72]],
    ["no room where the memory is over the share and the cores could not be read", load(null, 93), [0, 0]],
    ["not known where the cores could not be read", load(null, 40), null],
    ["not known where the memory could not be read", load(5, null), null],
    ["none where the memory could not be read and every core is in use", load(15, null), [15, 13.72]],
  ];
  for (const [what, other, room] of cases) {
    test(what, () => {
      const found = roomOfTheMachine.decide(machine(other));
      expect(found === null ? null : [found.inUse, Number(found.capacity.toFixed(6))] as const).toEqual(room);
    });
  }
});

describe("load-is-measured-again", () => {
  tried.add(loadIsMeasuredAgain.name);
  const asked = { askedAt: at(100), now: at(100) };
  for (const [what, cores, other, expected] of [
    ["not for another answer on a figure of 30 seconds", used(5, 70), { isShortOfCores: false }, false],
    ["for another answer on an older one", used(5, 69), { isShortOfCores: false }, true],
    ["for a want of cores on a figure from before the question", used(5, 100), { isShortOfCores: true }, true],
    ["for a want of cores on one whose measuring began before the question", used(5, 101), { isShortOfCores: true, now: at(101) }, true],
    ["not for a want of cores on one that was taken while the caller waited", used(5, 102), { isShortOfCores: true, now: at(102) }, false],
    ["for a figure from the future, as after the clock was set back", used(5, 101), { isShortOfCores: false }, true],
    ["where there is no figure", null, { isShortOfCores: false }, true],
  ] as const) test(what, () => expect(loadIsMeasuredAgain.decide({ ...asked, cores, ...other })).toBe(expected));
  test("the age a yes may rest on is 30 seconds", () => expect(FIGURE_SECONDS).toBe(30));
});

// ---- what work is promised

const A = idOf("project", "aaaaaaaa-1");
const B = idOf("project", "bbbbbbbb-2");
const cost = (key: string, cores: number | null, project = A): MeasuredCost =>
  ({ at: at(0), entry: { kind: "command-measured", project, key: maskCommand({ raw: key }), fileVersion: null, seconds: 9, passed: true, inUse: 3, cores } });
const ofAgent = (plan: string, cores: number): MeasuredCost => ({ at: at(0), entry: { kind: "agent-measured", agent: idOf("agent", "a1"), plan, cores, seconds: 60 } });
const shown = (inUse: number, factor = 1): MeasuredCost => ({ at: at(0), entry: { kind: "promises-measured", promised: 2, inUse, withoutBionic: 1, factor } });

describe("what the promises are raised by", () => {
  for (const [what, costs, expected] of [
    ["nothing where none was measured", [], 1],
    ["what they showed as, by the one in the middle", [shown(3), shown(4), shown(5)], 1.5],
    ["the middle between two", [shown(4), shown(5)], 1.75],
    ["with what they had been raised by already", [shown(3, 2)], 2],
    ["never less than they are", [shown(1)], 1],
    ["three times at most", [shown(9)], 3],
    ["the last sixty alone", [...Array.from({ length: 61 }, () => shown(9)), ...Array.from({ length: 60 }, () => shown(4))], 1.5],
  ] as const) test(what, () => expect(raisedBy(costs)).toBe(expected));
});

describe("cores-for-a-command", () => {
  tried.add(coresForACommand.name);
  const asks = (key: string, kind: "test-run" | "check" | "browser" = "test-run", whole = false) => ({ key: maskCommand({ raw: key }), kind, whole });
  const cases: readonly (readonly [string, readonly MeasuredCost[], ReturnType<typeof asks>, number, Partial<MachineNow>?])[] = [
    ["what it took the last time", [cost("a", 2)], asks("a"), 2],
    ["the most of two", [cost("a", 2), cost("a", 7)], asks("a"), 7],
    ["of three no more than twice the one in the middle", [cost("a", 2), cost("a", 3), cost("a", 7)], asks("a"), 3],
    ["of three the most where it is twice the middle one", [cost("a", 2), cost("a", 3), cost("a", 6)], asks("a"), 6],
    ["the last three alone", [cost("a", 4), cost("a", 2), cost("a", 2), cost("a", 2)], asks("a"), 2],
    ["raised as all promises are", [cost("a", 2), shown(4)], asks("a"), 3],
    ["what this project measured before what another did", [cost("a", 2), cost("a", 5, B)], asks("a"), 2],
    ["what another project measured where this one did not", [cost("a", 5, B)], asks("a"), 5],
    ["the cost of one test run where nobody measured it", [cost("b", 9)], asks("a"), 1.61],
    ["the cost of one test run where its run could not be measured", [cost("a", null)], asks("a"), 1.61],
    ["the cost of one test run for a check nobody measured", [], asks("a", "check"), 1.61],
    ["the whole cores that are free for other heavy work nobody measured", [], asks("a", "browser"), 8],
    ["less what is promised to others", [], asks("a", "browser"), 5, { promised: 3 }],
    ["one core where none is free", [], asks("a", "browser"), 1, load(14, 40)],
    ["one core where nobody knows what is free", [], asks("a", "browser"), 1, load(null, 40)],
    ["what it took where other heavy work was measured", [cost("a", 4)], asks("a", "browser"), 4],
    ["all the cores there are for work, for a run of every test", [cost("a", 2)], asks("a", "test-run", true), 13.72],
  ];
  for (const [what, costs, command, expected, other] of cases) test(what, () => expect(coresForACommand.decide({ costs, project: A, command, machine: machine(other) })).toBeCloseTo(expected, 9));

  describe("a run of every test", () => {
    const now = machine({ load: { cores: used(0), memoryUsedPercent: 40 } });
    const room = roomOfTheMachine.decide(now);
    const whole = coresForACommand.decide({ costs: [], project: A, command: asks("a", "test-run", true), machine: now });
    const asked = (...cores: readonly number[]): readonly string[] => {
      const entries = cores.map((one, place): AdmissionEntry => ({ at: at(place), entry: {
        kind: "slot-requested", request: idOf("slot-request", String(place)), work: { kind: "heavy-command", session: idOf("session", "s"), call: idOf("tool-call", `c${place}`) },
        harness: { pid: 1, startedAt: at(0) }, cores: one, room,
      } }));
      return cores.map((_, place) => atItsPlace(entries, idOf("slot-request", String(place))).answer);
    };
    test("goes in where nothing else is, and nothing goes in beside it", () => expect(asked(whole, 0.01)).toEqual(["let-in", "no-room"]));
    test("waits for the least that is at work", () => expect(asked(0.01, whole)).toEqual(["let-in", "no-room"]));
  });
});

describe("cores-for-a-writing-agent", () => {
  tried.add(coresForAWritingAgent.name);
  const PLAN = "/p/docs/plans/e/w.plan.md";
  for (const [what, costs, expected] of [
    ["the middle of what this plan's agents took", [ofAgent(PLAN, 1), ofAgent(PLAN, 4), ofAgent(PLAN, 2), ofAgent("/p/docs/plans/e/v.plan.md", 9)], 2],
    ["the middle between two of them", [ofAgent(PLAN, 1), ofAgent(PLAN, 2)], 1.5],
    ["the middle of the other plans of these documents where it has none", [ofAgent("/p/docs/plans/v.plan.md", 3), ofAgent("/q/docs/plans/v.plan.md", 9)], 3],
    ["the middle of what each command takes where no agent was measured", [cost("a", 2), cost("b", 4), cost("c", 9), ofAgent(PLAN, 0)], 4],
    ["the cost of one test run where nothing was", [ofAgent("/q/docs/plans/v.plan.md", 9)], 1.61],
    ["that cost raised as all promises are", [shown(4)], 2.42],
  ] as const) test(what, () => expect(coresForAWritingAgent.decide({ costs, plan: PLAN })).toBe(expected));
});

// ---- one more writing agent

const oneMore = (other: Partial<Parameters<typeof writingAgentsThatFit.decide>[0]> = {}) => ({ machine: machine(), needs: 2, testsWaited: 0, testsRan: 0, atWork: ["w-T1"], ...other });
describe("writing-agents-that-fit", () => {
  tried.add(writingAgentsThatFit.name);
  const cases: readonly (readonly [string, ReturnType<typeof oneMore>, number])[] = [
    ["as many as the free cores hold", oneMore(), 4],
    ["less what is promised to work that may not show yet", oneMore({ machine: machine({ promised: 3 }) }), 2],
    ["one where the free cores are just what it needs", oneMore({ needs: 8.72 }), 1],
    ["three where three tenths of a core are free and each needs one", oneMore({ machine: machine(load(13.42, 40)), needs: 0.1 }), 3],
    ["none where the memory in use is over the share", oneMore({ machine: machine(load(5, 93)) }), 0],
    ["none while the tests in line have waited longer than those at work have run", oneMore({ testsWaited: 10, testsRan: 9 }), 0],
    ["as many as fit where both are as long", oneMore({ testsWaited: 9, testsRan: 9 }), 4],
    ["one where the cores could not be read and nothing is let in", oneMore({ machine: machine(load(null, 40)) }), 1],
    ["none where they could not be read and something is", oneMore({ machine: machine({ ...load(null, 40), promised: 1 }) }), 0],
    ["one where the memory could not be read and nothing is let in", oneMore({ machine: machine(load(5, null)) }), 1],
    ["none where it could not be read and the cores are in use", oneMore({ machine: machine(load(13, null)) }), 0],
    ["none where it could not be read and something is let in", oneMore({ machine: machine({ ...load(5, null), promised: 1 }) }), 0],
    ["one where the machine is full and no writing agent is at work", oneMore({ machine: machine(load(16, 40)), atWork: [] }), 1],
  ];
  for (const [what, asked, expected] of cases) test(what, () => expect(writingAgentsThatFit.decide(asked)).toBe(expected));
});

const full = { needs: 2, free: 0.72, inUse: 13, cores: 16, keptBack: 2.28, promised: 0, memory: 40, share: 92, waited: 0, ran: 0, atWork: ["w-T1"] };
rule(noWritingAgentWithoutRoom, wordings["no-writing-agent-without-room"],
  [
    ["an agent for which there are too few cores", oneMore({ machine: machine(load(13, 40)) }), { why: "cores", ...full }, ["13 of 16 cores", "0.72", "2.28 kept back", "w-T1"]],
    ["one while the memory is over the share", oneMore({ machine: machine(load(5, 95)) }), { why: "memory", ...full, free: 8.72, inUse: 5, memory: 95 }, ["95%", "92%"]],
    ["one while the tests wait longer than they run", oneMore({ testsWaited: 40, testsRan: 7 }), { why: "tests-wait", ...full, free: 8.72, inUse: 5, waited: 40, ran: 7 }, ["40 seconds", "7"]],
    ["one where the machine could not be measured", oneMore({ machine: machine({ ...load(null, null), promised: 1 }) }), { why: "not-measured", ...full, free: 0, inUse: 0, memory: 0, promised: 1 }, ["could not be measured"]],
  ],
  [
    ["an agent that fits", oneMore()],
    ["the one writing agent of a run on a full machine", oneMore({ machine: machine(load(16, 95)), atWork: [] })],
  ]);

// ---- a heavy command held for room

const held = { sentBy: null, letIn: false, refusedUntil: null, heldSeconds: 0, holdSeconds: HOLD_SECONDS, now: at(0) } as const;
describe("heavy-command-is-held", () => {
  tried.add(heavyCommandIsHeld.name);
  test("the hold is 20 seconds", () => expect(HOLD_SECONDS).toBe(20));
  test("one that is let in goes on", () => expect(heavyCommandIsHeld.decide({ ...held, letIn: true })).toEqual({ answer: "goes-on" }));
  test("one that is let in as its hold ends goes on", () => expect(heavyCommandIsHeld.decide({ ...held, letIn: true, heldSeconds: 20 })).toEqual({ answer: "goes-on" }));
  test("one without room waits while its hold lasts", () => expect(heavyCommandIsHeld.decide({ ...held, heldSeconds: 19 })).toEqual({ answer: "wait" }));
  test("one without room is refused when its hold ends, with the time to try again", () =>
    expect(heavyCommandIsHeld.decide({ ...held, heldSeconds: 20, now: at(20) })).toEqual({ answer: "no-room", tryAgainAt: at(20 + TRY_AGAIN_SECONDS) }));
  test("the hold is as long as the setting says", () => expect(heavyCommandIsHeld.decide({ ...held, heldSeconds: 3, holdSeconds: 3 })).toMatchObject({ answer: "no-room" }));
  test("one before the time an earlier refusal named is refused at once, with that time", () =>
    expect(heavyCommandIsHeld.decide({ ...held, letIn: true, refusedUntil: at(50), now: at(49) })).toEqual({ answer: "no-room", tryAgainAt: at(50) }));
  test("before it has asked for room one waits, and one before the time that was named is refused without asking", () => {
    expect(heavyCommandIsHeld.decide({ ...held, letIn: null })).toEqual({ answer: "wait" });
    expect(heavyCommandIsHeld.decide({ ...held, letIn: null, refusedUntil: at(50) })).toEqual({ answer: "no-room", tryAgainAt: at(50) });
  });
  test("one the tool sends to the background asks once, and goes on only with room", () => {
    const sent = { ...held, sentBy: "the-tool" } as const;
    expect(heavyCommandIsHeld.decide({ ...sent, letIn: null })).toEqual({ answer: "wait" });
    expect(heavyCommandIsHeld.decide({ ...sent, letIn: true })).toEqual({ answer: "goes-on" });
    expect(heavyCommandIsHeld.decide(sent)).toEqual({ answer: "no-room", tryAgainAt: at(TRY_AGAIN_SECONDS) });
    expect(heavyCommandIsHeld.decide({ ...sent, letIn: null, refusedUntil: at(50) })).toEqual({ answer: "no-room", tryAgainAt: at(50) });
  });
  test("one its own text sends there goes on at once, with room or without and whatever was refused before", () => {
    for (const letIn of [null, false, true]) expect(heavyCommandIsHeld.decide({ ...held, sentBy: "its-text", letIn, heldSeconds: 99, refusedUntil: at(50) })).toEqual({ answer: "goes-on" });
  });
  test("one at that time is held anew", () => expect(heavyCommandIsHeld.decide({ ...held, refusedUntil: at(50), now: at(50) })).toEqual({ answer: "wait" }));
});
describe("until when the last refusal for want of room holds", () => {
  const told = (what: string, about: string): SessionEntry => ({ at: at(1), core: { pid: 7, startedAt: at(-10) }, session: idOf("session", "s1"), call: null, override: null, entry: { kind: "told", what, about } });
  const refusal = (seconds: number) => told(noHeavyCommandWithoutRoom.name, at(seconds));
  const usedWait = told(heavyCommandIsHeld.name, "toolu_2");
  for (const [what, entries, until] of [
    ["none was refused", [], null],
    ["something else was told", [told("heavy-command-is-more-for-an-agent", "docker run")], null],
    ["the last of two", [refusal(50), refusal(90)], at(90)],
    ["something else was told since", [refusal(50), told("heavy-command-is-more-for-an-agent", "docker run")], at(50)],
    ["a hold ended in room since", [refusal(50), usedWait], null],
    ["one that was refused after such a hold", [usedWait, refusal(50)], at(50)],
  ] as const) test(what, () => expect(roomRefusedUntil(entries)).toBe(until));
  test("an entry that names no time is not taken for none", () => expect(() => roomRefusedUntil([told(noHeavyCommandWithoutRoom.name, "soon")])).toThrow("soon"));
});
rule(noHeavyCommandWithoutRoom, wordings["no-heavy-command-without-room"],
  [
    ["a command whose hold ended", { ...held, heldSeconds: 20 }, { tryAgainAt: at(TRY_AGAIN_SECONDS) }, ["no room", at(TRY_AGAIN_SECONDS)]],
    ["one before the time that was named", { ...held, refusedUntil: at(50) }, { tryAgainAt: at(50) }, ["no room", at(50)]],
    ["one the tool sends to the background, which nobody waits for", { ...held, sentBy: "the-tool" }, { tryAgainAt: at(TRY_AGAIN_SECONDS) }, ["no room"]],
  ],
  [["one that is let in", { ...held, letIn: true }], ["one that waits", held], ["one its own text sends to the background", { ...held, sentBy: "its-text" }]]);

// ---- what a typed command is

const NONE = { "test-command": null, "heavy-commands": null };
const typed = (raw: string, other: Partial<Omit<TypedCommand, "run">> = {}): TypedCommand =>
  ({ run: commandsRun(readCommand({ raw }), { folder: "/w", variables: {} }), declared: NONE, background: false, timeLimitMs: null, ...other });

describe("the heavy commands of a text", () => {
  for (const [raw, expected, declared = NONE] of [
    ["bash tests/a.test.sh && ls", [{ key: "a.test.sh", kind: "test-run", whole: false }]],
    ["bash tests/run.sh --only a.test.sh", [{ key: "bash tests/run.sh --only a.test.sh", kind: "test-run", whole: false }]],
    ["tests/run.sh --jobs 4", [{ key: "tests/run.sh --jobs 4", kind: "test-run", whole: true }]],
    ["npm test", [{ key: "npm test", kind: "test-run", whole: false }]],
    ["bash -x tests/a.test.sh b.test.sh", [{ key: "a.test.sh", kind: "test-run", whole: false }]],
    ["cd tests && ./run.sh", [{ key: "./run.sh", kind: "test-run", whole: true }]],
    ["cd tests && bash run.sh --only a.test.sh", [{ key: "bash run.sh --only a.test.sh", kind: "test-run", whole: false }]],
    ["scripts/run.sh", [{ key: "scripts/run.sh", kind: "check", whole: false }], { ...NONE, "heavy-commands": ["scripts/run.sh"] }],
    ["shellcheck tests/a.test.sh", [{ key: "shellcheck tests/a.test.sh", kind: "check", whole: false }], { ...NONE, "heavy-commands": ["shellcheck"] }],
    ["CI=1 npm test", [{ key: "npm test", kind: "test-run", whole: false }], { ...NONE, "test-command": "npm  test" }],
    ["npm test -- a", [{ key: "npm test -- a", kind: "test-run", whole: false }], { ...NONE, "test-command": "npm test" }],
    ["scripts/run.sh one-file", [{ key: "scripts/run.sh one-file", kind: "test-run", whole: false }], { ...NONE, "test-command": "scripts/run.sh" }],
    ["scripts/run.sh", [{ key: "scripts/run.sh", kind: "test-run", whole: false }], { ...NONE, "test-command": "scripts/run.sh" }],
    ["tests/run.sh", [{ key: "tests/run.sh", kind: "test-run", whole: true }], { ...NONE, "test-command": "tests/run.sh" }],
    ["tests/run.sh --only a.test.sh", [{ key: "tests/run.sh --only a.test.sh", kind: "test-run", whole: false }], { ...NONE, "test-command": "tests/run.sh" }],
    ["tests/run.sh --list", [{ key: "tests/run.sh --list", kind: "test-run", whole: false }], { ...NONE, "test-command": "tests/run.sh" }],
    ["cd x; npx playwright test", [{ key: "playwright test", kind: "browser", whole: false }]],
    ["for f in *; do bash \"$f\"; done", [{ key: "bash ?", kind: "test-run", whole: false }]],
    ["bash tests/$X.test.sh && bash $X.sh", [{ key: "bash ?", kind: "test-run", whole: false }, { key: "bash ?", kind: "perhaps-test-run", whole: false }]],
    ["bash $D/tests/run.sh", [{ key: "bash ?", kind: "test-run", whole: true }]],
    [`eslint ${"src/a ".repeat(20)}`, [{ key: `eslint ${"src/a ".repeat(20)}`.slice(0, 60), kind: "check", whole: false }]],
    ["npm install && git status && make build", []],
  ] as const) test(raw.slice(0, 60), () => expect(heavyCommandsIn(typed(raw, { declared })).map(({ key, ...rest }) => ({ key: String(key), ...rest }))).toEqual([...expected]));
});

describe("whether a command works on in the background", () => {
  for (const [raw, expected] of [
    ["npm test", false], ["npm test &", true], ["npm test & wait", false], ["npm test & wait $!", true], ["npm test & false && wait", true], ["(npm test) & ls", true], ["(npm test &); wait", true], ["(npm test & wait)", false],
    ["nohup npm test", true], ["setsid npm test", true], ["sleep 9 & npm test", true], ["sleep 9 & npm test; wait", false], ["npm test & wait &", true], ["npm test & wait | cat", true], ["bash -c 'npm test &'", true],
  ] as const) test(raw, () => expect(isInTheBackground(typed(raw))).toBe(expected));
  test("a secret in a command is no part of what it is known by", () =>
    expect(heavyCommandsIn(typed("npm test -- --token hunter2 --api-key=abcdefgh")).map(({ key }) => String(key))).toEqual(["npm test -- --token [masked] --api-key=[masked]"]));
  test("a secret that is cut with the words is covered before", () => {
    const [known] = heavyCommandsIn(typed(`eslint ${"src/a ".repeat(8)}${"a".repeat(80)}`));
    expect(known?.key).toStartWith("eslint src/a");
    expect(known?.key).not.toContain("aaa");
  });
  test("where the call says so", () => expect(isInTheBackground(typed("npm test", { background: true }))).toBe(true));
  test("what sends it there is its own text, also where the call says it too", () =>
    expect([["npm test", false], ["npm test", true], ["npm test &", false], ["nohup npm test", true]].map(([raw, background]) => sentToTheBackgroundBy(typed(String(raw), { background: background === true })))).toEqual([null, "the-tool", "its-text", "its-text"]));
});

// ---- heavy work goes to an agent

const SETTINGS = { "farm-out-mode": null, "farm-out-short-ms": null } as const;
const NEVER_TOLD: readonly string[] = [];
const onTheMainThread = (raw: string, other: Partial<Omit<TypedCommand, "run">> = {}, more: object = {}) =>
  ({ typed: typed(raw, other), byAgent: false, settings: SETTINGS, namedByATool: false, toldBefore: NEVER_TOLD, ...more });
rule(heavyCommandGoesToAnAgent, wordings["heavy-command-goes-to-an-agent"],
  [
    ["a test run on the orchestrator's thread", onTheMainThread("npm test"), { kinds: ["test-run"], role: "test-runner", shortMs: 120_000, inTheBackground: false }, ["a test run", "test-runner", "120000"]],
    ["an install", onTheMainThread("npm install"), { kinds: ["install"], role: "implementor", shortMs: 120_000, inTheBackground: false }, ["an install", "implementor"]],
    ["two of them in one line", onTheMainThread("npm install && npm test"), { kinds: ["install", "test-run"], role: "test-runner", shortMs: 120_000, inTheBackground: false }, ["an install and a test run"]],
    ["three of them", onTheMainThread("npm install && npm test && tsc -p ."), { kinds: ["install", "test-run", "check"], role: "test-runner", shortMs: 120_000, inTheBackground: false }, ["an install, a test run and a check"]],
    ["one with a longer limit than a short one has", onTheMainThread("npm test", { timeLimitMs: 120_001 }), { kinds: ["test-run"], role: "test-runner", shortMs: 120_000, inTheBackground: false }, []],
    ["one whose limit is no whole number, which is no limit", onTheMainThread("npm test", { timeLimitMs: 60_000.5 }), { kinds: ["test-run"], role: "test-runner", shortMs: 120_000, inTheBackground: false }, []],
    ["a short one the shell sends to the background, where its limit ends nothing", onTheMainThread("npm install &", { timeLimitMs: 60_000 }), { kinds: ["install"], role: "implementor", shortMs: 120_000, inTheBackground: true }, ["foreground"]],
    ["each of them where no call is short", onTheMainThread("npm test", { timeLimitMs: 1 }, { settings: { ...SETTINGS, "farm-out-short-ms": 0 } }), { kinds: ["test-run"], role: "test-runner", shortMs: 0, inTheBackground: false }, ["test-runner"]],
  ],
  [
    ["a command of no such kind", onTheMainThread("git status")],
    ["an agent's", onTheMainThread("npm test", {}, { byAgent: true })],
    ["a short one", onTheMainThread("npm test", { timeLimitMs: 120_000 })],
    ["the command a tool named", onTheMainThread("npm test", {}, { namedByATool: true })],
    ["one where the project only wants it said", onTheMainThread("npm test", {}, { settings: { ...SETTINGS, "farm-out-mode": "advisory" } })],
    ["one where the project wants nothing of it", onTheMainThread("npm test", {}, { settings: { ...SETTINGS, "farm-out-mode": "off" } })],
  ]);
test("a wording says one core where there is one", () => {
  expect(wordings["no-writing-agent-without-room"]({ why: "cores", needs: 1, free: 0, inUse: 1, cores: 1, keptBack: 0, promised: 0, memory: 5, share: 92, waited: 0, ran: 0, atWork: ["T1"] })).toContain("it needs 1 core and 0 are free: 1 of 1 core are in use");
  expect(wordings["cores-kept-back-are-there"]({ keptBack: 2, cores: 1 })).toContain("the machine has 1 core, so 2");
});
test("a wording for a project where no call is short names no limit", () =>
  expect(wordings["heavy-command-goes-to-an-agent"]({ kinds: ["build"], role: "implementor", shortMs: 0, inTheBackground: false })).not.toContain("milliseconds"));

const ADVISORY = { settings: { ...SETTINGS, "farm-out-mode": "advisory" } } as const;
rule(heavyCommandIsMoreForAnAgent, wordings["heavy-command-is-more-for-an-agent"],
  [
    ["a test run where the project only wants it said", onTheMainThread("npm test", {}, ADVISORY), { what: ["test-run"], role: "test-runner", once: false }, ["a test run", "test-runner"]],
    ["a clone", onTheMainThread("git clone bare"), { what: ["git clone"], role: "implementor", once: true }, ["git clone", "once"]],
    ["a clone into another folder", onTheMainThread("git -C x clone bare"), { what: ["git clone"], role: "implementor", once: true }, []],
    ["a container", onTheMainThread("docker pull x"), { what: ["docker run"], role: "implementor", once: true }, ["docker run"]],
  ],
  [
    ["a clone in a session that was told of one", onTheMainThread("git clone bare", {}, { toldBefore: ["git clone"] })],
    ["a test run that is refused", onTheMainThread("npm test")],
    ["an agent's", onTheMainThread("git clone bare", {}, { byAgent: true })],
    ["one where the project wants nothing of it", onTheMainThread("git clone bare", {}, { settings: { ...SETTINGS, "farm-out-mode": "off" } })],
    ["a short one", onTheMainThread("npm test", { timeLimitMs: 5 }, ADVISORY)],
    ["another command of the same programs", onTheMainThread("git status; docker ps")],
  ]);

rule(heavyCommandRunsInTheForeground, wordings["heavy-command-runs-in-the-foreground"],
  [
    ["an agent's test run", { typed: typed("npm test", { background: true }), byAgent: true }, { kinds: ["test-run"] }, ["foreground", "a test run"]],
    ["the orchestrator's", { typed: typed("npm test &"), byAgent: false }, { kinds: ["test-run"] }, ["foreground"]],
    ["other heavy work of an agent's", { typed: typed("tsc -p . &"), byAgent: true }, { kinds: ["check"] }, ["a check"]],
  ],
  [
    ["a test run in the foreground", { typed: typed("npm test"), byAgent: true }],
    ["a server the orchestrator starts", { typed: typed("next dev", { background: true }), byAgent: false }],
    ["light work", { typed: typed("npm install", { background: true }), byAgent: true }],
  ]);

const ofAnAgent = (raw: string, other: object = {}) => ({ typed: typed(raw), byAgent: true, hasRunner: true, project: "/p", ...other });
const whereTestsAre = (command: string, raw: string): object => ({ typed: typed(raw, { declared: { ...NONE, "test-command": command } }) });
rule(noFullTestRunByAnAgent, wordings["no-full-test-run-by-an-agent"],
  [
    ["the runner with no file named", ofAnAgent("bash tests/run.sh"), { instead: "tests/run.sh --only <file> <file>" }, ["tests/run.sh --only <file> <file>"]],
    ["the runner from its own folder", ofAnAgent("cd tests && ./run.sh"), { instead: "tests/run.sh --only <file> <file>" }, []],
    ["the runner where the configuration names it", ofAnAgent("", whereTestsAre("tests/run.sh", "tests/run.sh")), { instead: "tests/run.sh --only <file> <file>" }, []],
    ["a runner that takes no single files", ofAnAgent("bash tests/run.sh", { hasRunner: false }), { instead: "tests/run.sh --only <file> <file>" }, []],
    ["that one with a file, which it does not read", ofAnAgent("cd /x && tests/run.sh --only a.test.sh", { hasRunner: false }), { instead: "tests/run.sh --only <file> <file>" }, []],
    ["the runner by its whole path", ofAnAgent("bash /p/tests/run.sh"), { instead: "tests/run.sh --only <file> <file>" }, []],
    ["the runner in a folder only the shell knows", ofAnAgent("$D/tests/run.sh"), { instead: "tests/run.sh --only <file> <file>" }, []],
  ],
  [
    ["the runner with a file", ofAnAgent("tests/run.sh --only a.test.sh")],
    ["the runner with a file, from its own folder", ofAnAgent("cd tests && bash run.sh --only a.test.sh")],
    ["the orchestrator's", ofAnAgent("tests/run.sh", { byAgent: false })],
    ["the runner of another project by its path", ofAnAgent("bash /x/tests/run.sh; /p/.worktrees/w/tests/run.sh; cd / && sub/tests/run.sh")],
    ["the list of a runner that takes no single files", ofAnAgent("tests/run.sh --list", { hasRunner: false })],
    ["the whole test command of a project without a runner", ofAnAgent("", { ...whereTestsAre("npm test", "npm test"), hasRunner: false })],
    ["a file by the project's own command, a script of the runner's name in another folder", ofAnAgent("", whereTestsAre("scripts/run.sh", "scripts/run.sh one-file"))],
    ["that command and no file", ofAnAgent("", whereTestsAre("scripts/run.sh", "scripts/run.sh"))],
    ["the list of the runner's files where the configuration names the runner", ofAnAgent("", whereTestsAre("tests/run.sh", "tests/run.sh --list"))],
  ]);
rule(testFileRunsThroughTheRunner, wordings["test-file-runs-through-the-runner"],
  [
    ["test files run by themselves", ofAnAgent("bash tests/a.test.sh; tests/b.test.sh"), { instead: "tests/run.sh --only a.test.sh b.test.sh" }, ["tests/run.sh --only a.test.sh b.test.sh"]],
    ["one by its whole path", ofAnAgent("bash /p/tests/a.test.sh"), { instead: "tests/run.sh --only a.test.sh" }, []],
    ["one from its own folder", ofAnAgent("cd tests && bash a.test.sh && ./b.test.sh"), { instead: "tests/run.sh --only a.test.sh b.test.sh" }, []],
    ["those a pattern finds, or a variable names", ofAnAgent("bash tests/*.test.sh; bash $f; bash /x/$f.test.sh"), { instead: "tests/run.sh --only <file> <file> <file>" }, []],
  ],
  [
    ["one where the project has no such runner", ofAnAgent("bash tests/a.test.sh", { hasRunner: false })],
    ["the orchestrator's", ofAnAgent("bash tests/a.test.sh", { byAgent: false })],
    ["one outside the project", ofAnAgent("bash /tmp/x/probe.test.sh; bash /x/tests/a.test.sh; bash /x/*.test.sh; bash ../tests/a.test.sh")],
    ["one in another folder of the project, which the runner does not know", ofAnAgent("bash hooks/a.test.sh; bash tests/sub/a.test.sh; bash /p/hooks/a.test.sh")],
    ["one through the runner", ofAnAgent("tests/run.sh --only a.test.sh")],
    ["one through the runner from its own folder", ofAnAgent("cd tests && bash run.sh --only a.test.sh")],
    ["a check of one", ofAnAgent("shellcheck tests/a.test.sh", { typed: typed("shellcheck tests/a.test.sh", { declared: { ...NONE, "heavy-commands": ["shellcheck"] } }) })],
  ]);

rule(coresKeptBackAreThere, wordings["cores-kept-back-are-there"],
  [["more cores than the machine has", { keptBack: 9, cores: 8 }, { keptBack: 9, cores: 8 }, ["8 cores", "9"]]],
  [["all of them", { keptBack: 8, cores: 8 }], ["a part of one", { keptBack: 0.5, cores: 8 }], ["where none is said", { keptBack: null, cores: 8 }]]);

// ---- all of them

test("the principal opens the refusal of heavy work on the orchestrator's thread, and no other: what the others miss is no one's leave", () =>
  expect(loadRules.flatMap((one) => (one.says === "refuse" && one.override === "allowed" ? [one.name] : []))).toEqual(["heavy-command-goes-to-an-agent"]));
test("every rule of this part has its cases", () => expect(loadRules.map(({ name }) => String(name)).filter((name) => !tried.has(name))).toEqual([]));

describe("the places of the shell", () => {
  /** What falls to capacity, the load and heavy commands, by file and line. The others of the list are those of the tasks' starts and of the slots. */
  const OWN: Readonly<Record<string, readonly number[]>> = {
    "hooks/session-poker.sh": [714, 718, 720, 1736, 1750, 1755, 1758, 1768],
    "payload/scripts/lib/fill.sh": [318],
    "payload/scripts/lib/resources.sh": [372, 379, 392],
    "payload/scripts/lib/suite.sh": [61, 65, 66],
    "payload/scripts/lib/walls.sh": [2438, 2441, 2442, 2444, 2451, 2464, 2465, 2467, 2469, 2470, 3190, 3323, 3357, 3370],
    "payload/scripts/lib/gate.sh": [1121, 1160, 1164, 1252, 1338, 1375, 1377, 1537, 1551],
  };
  const all = placesOf("admission");
  const own = all.filter(({ file, line }) => file === "payload/scripts/booked.sh" || OWN[file]?.includes(line) === true);
  test("each of this part has what carries it", () => {
    expect(own.length).toBe(Object.values(OWN).flat().length + 24);
    expect(faultsIn(own, allRules)).toEqual([]);
  });
  test("one that is carried by nothing, or by what is no rule, would be told", () => {
    const [place] = own;
    if (place === undefined) throw new Error("the list has no place");
    for (const carriedBy of WRONG_CARRIERS) expect(faultsIn([{ ...place, carriedBy }], allRules)).toHaveLength(1);
  });
});
