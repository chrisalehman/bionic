// A guardrail that has not decided by its deadline refuses, wherever its work stands, and never says "no objection". An event that is no
// guardrail then says nothing. The clock is the test's own, so that no test waits.
import "../preload.ts";
import { beforeAll, describe, expect, test } from "bun:test";
import type { Answer } from "../../payload/ts/claude-code/protocol.ts";
import type { FullAnswer } from "../../payload/ts/events/handler.ts";
import { HANDLERS } from "../../payload/ts/events/handlers.ts";
import { deadlineOf, EVENT_NAMES, type EventName, TABLE } from "../../payload/ts/events/table.ts";
import { wordingOfMessage } from "../../payload/ts/messages/message.ts";
import { clock as machine, type Clock } from "../../payload/ts/system/clock.ts";
import type { Store } from "../../payload/ts/system/store.ts";
import { storeOf, world } from "../start/planted.ts";
import { handedOver, SAMPLES } from "../support/listed-event.ts";
import { context, plantedProgram, refusals, SILENT } from "../support/planted-rules.ts";

let program: Awaited<ReturnType<typeof plantedProgram>>;
let store: Store;
beforeAll(async () => {
  program = await plantedProgram();
  store = await storeOf(world());
});

/** A clock that moves only when the test moves it. `compute` moves it the way a long computation does, in which no timer can fire. */
interface TestClock extends Clock {
  readonly move: (seconds: number) => void;
  readonly compute: (seconds: number) => void;
}
function testClock(): TestClock {
  let at = 1000;
  let timers: { readonly due: number; readonly work: () => void }[] = [];
  return {
    now: machine.now,
    passed: () => at,
    after: (seconds, work) => {
      const timer = { due: at + seconds, work };
      timers.push(timer);
      return () => { timers = timers.filter((one) => one !== timer); };
    },
    compute: (seconds) => { at += seconds; },
    move: (seconds) => {
      at += seconds;
      const due = timers.filter((one) => one.due <= at);
      timers = timers.filter((one) => one.due > at);
      for (const { work } of due) work();
    },
  };
}
/** Until all that can go on without the clock has gone on. */
const settled = (): Promise<void> => Bun.sleep(0);

const SHELL = "before-shell-command";
const LIMIT = deadlineOf(SHELL);
type ShellHandler = (typeof HANDLERS)[typeof SHELL];

/** Answers the event before a shell command, by a handler of the test's. */
function begin(handler: ShellHandler, clock: Clock, unwanted = new AbortController().signal): Promise<Answer | null> {
  return program.answerEntrance({ tool: SHELL, arguments: handedOver(SHELL, SAMPLES[SHELL]), id: null }, { ...HANDLERS, [SHELL]: handler }, { clock, store }, unwanted);
}
interface Said {
  readonly hookSpecificOutput?: { readonly permissionDecision?: string; readonly permissionDecisionReason?: string; readonly additionalContext?: string };
}
const decision = (answer: Answer | null): readonly unknown[] => {
  const own = (JSON.parse(answer?.text ?? "{}") as Said).hookSpecificOutput;
  return [own?.permissionDecision ?? "none", own?.permissionDecisionReason ?? own?.additionalContext ?? ""];
};
/** The test runner's own, which has no type for what it gives back. */
const containing: (text: string) => unknown = expect.stringContaining;
const LATE = ["deny", containing(`could not decide within ${LIMIT} seconds`)];
const refusing = (words: string): FullAnswer => ({ ...SILENT, refusals: refusals(words) });

describe("LATE", () => {
  test("held at any of its waits past the deadline, a guardrail refuses, and its handler is told to stop", async () => {
    const WAITS = 3;
    for (let held = 0; held < WAITS; held += 1) {
      const clock = testClock();
      const steps: string[] = [];
      const answer = begin(async (_, { over }) => {
        for (let at = 0; at < WAITS; at += 1) {
          // Each of its waits ends when it is told to stop, as one of the system's does.
          if (at === held) await new Promise<void>((end) => over.addEventListener("abort", () => end()));
          else await settled();
          steps.push(over.aborted ? "stopped" : "went on");
          if (over.aborted) return SILENT;
        }
        return SILENT;
      }, clock);
      await Bun.sleep(5);
      clock.move(LIMIT - 1);
      await settled();
      expect(steps).toEqual(Array.from({ length: held }, () => "went on"));
      clock.move(1);
      expect(decision(await answer)).toEqual(LATE);
      expect(steps).toEqual([...Array.from({ length: held }, () => "went on"), "stopped"]);
    }
  });

  test("a handler that never ends, and pays no heed to being stopped, is answered for all the same", async () => {
    const clock = testClock();
    const answer = begin(() => new Promise(() => {}), clock);
    await settled();
    clock.move(LIMIT);
    expect(decision(await answer)).toEqual(LATE);
  });

  test("a handler that ends the moment it is stopped is late, though the timer fired a hair before the clock had it so", async () => {
    const clock = testClock();
    const answer = begin((_, { over }) => new Promise((end) => over.addEventListener("abort", () => end(SILENT))), { ...clock, passed: () => Math.min(clock.passed(), 1000 + LIMIT - 0.0005) });
    await settled();
    clock.move(LIMIT);
    expect(decision(await answer)).toEqual(LATE);
  });

  test("a long computation past the deadline, in which no timer fires, ends in a refusal too", async () => {
    for (const before of [false, true]) {
      const clock = testClock();
      const answer = begin(async () => {
        if (before) await settled();
        clock.compute(LIMIT);
        return { ...SILENT, context: context("no objection, and know this") };
      }, clock);
      expect(decision(await answer)).toEqual(LATE);
    }
  });

  test("a refusal that was decided before the deadline stands, whatever becomes of the rest of the work", async () => {
    const hangs = testClock();
    const held = begin((_, { refused }) => {
      refused(refusing("the rule's own words"));
      return new Promise(() => {});
    }, hangs);
    await settled();
    hangs.move(LIMIT);
    expect(decision(await held)).toEqual(["deny", "the rule's own words"]);

    const clock = testClock();
    expect(decision(await begin(async () => {
      clock.compute(LIMIT + 1);
      return refusing("decided as it ran out");
    }, clock))).toEqual(["deny", "decided as it ran out"]);

    expect(decision(await begin((_, { refused }) => {
      refused(refusing("decided, and then it broke"));
      return Promise.reject(new Error("a file could not be written"));
    }, testClock()))).toEqual(["deny", "decided, and then it broke"]);
  });

  test("only a refusal is kept so: an answer that refuses nothing, told of early, does not open the guardrail", async () => {
    const clock = testClock();
    const answer = begin((_, { refused }) => {
      refused(SILENT);
      return new Promise(() => {});
    }, clock);
    await settled();
    clock.move(LIMIT);
    expect(decision(await answer)).toEqual(LATE);
  });

  test("a handler that breaks gives no answer at all, on which a closed event blocks", async () => {
    await expect(begin(() => Promise.reject(new Error("broken")), testClock())).rejects.toThrow("broken");
    await expect(begin(() => { throw new Error("broken at once"); }, testClock())).rejects.toThrow("broken at once");
  });

  test("an answer inside the time is the handler's own, and leaves no timer behind", async () => {
    const clock = testClock();
    const off: string[] = [];
    const counted: Clock = { ...clock, after: (seconds, work) => { const callOff = clock.after(seconds, work); return () => { off.push("off"); callOff(); }; } };
    const answer = begin(async () => {
      clock.compute(LIMIT - 0.5);
      return { ...SILENT, context: context("know this") };
    }, counted);
    expect(decision(await answer)).toEqual(["none", "know this"]);
    expect(off).toEqual(["off"]);
  });

  test("an answer that is no longer wanted stops its handler, before it began as well", async () => {
    for (const early of [true, false]) {
      const gone = new AbortController();
      if (early) gone.abort();
      const seen: boolean[] = [];
      const answer = begin(async (_, { over }) => {
        seen.push(over.aborted);
        await settled();
        gone.abort();
        seen.push(over.aborted);
        return SILENT;
      }, testClock(), gone.signal);
      await answer;
      expect(seen).toEqual([early, true]);
    }
  });

  test("of the seventeen events, late, each closed one refuses in Claude Code's form for it and each open one says nothing", async () => {
    const endless = (): Promise<never> => new Promise(() => {});
    const handlers: Readonly<Record<string, unknown>> = Object.fromEntries(EVENT_NAMES.map((name) => [name, endless]));
    const areHandlers = (found: Readonly<Record<string, unknown>>): found is typeof HANDLERS => EVENT_NAMES.every((name) => found[name] === endless);
    if (!areHandlers(handlers)) throw new Error("a handler is missing");
    const late: string[] = [];
    const silent: string[] = [];
    for (const name of EVENT_NAMES) {
      const clock = testClock();
      const answer = program.answerEntrance({ tool: name, arguments: handedOver(name, SAMPLES[name]), id: null }, handlers, { clock, store }, new AbortController().signal);
      await settled();
      clock.move(deadlineOf(name));
      const text = (await answer)?.text ?? "";
      if (text === "{}") silent.push(name);
      else if (/"(deny|block)"/.test(text) && text.includes(`within ${deadlineOf(name)} seconds`)) late.push(name);
    }
    const closed = (name: EventName): boolean => TABLE[name].closed;
    expect(late).toEqual(EVENT_NAMES.filter(closed));
    expect(silent).toEqual(EVENT_NAMES.filter((name) => !closed(name)));
    expect(late).toEqual(["before-shell-command", "before-file-write", "before-agent-start", "before-task-stop", "before-skill", "before-bionic-tool", "command-page-expanded"]);
  });

  test("until its handler is written, a closed event refuses and says so, and an open one says nothing", async () => {
    // Of a closed event whose handler is written, the sample breaks no rule.
    const written: readonly EventName[] = ["before-shell-command", "before-file-write", "before-agent-start", "before-task-stop", "before-skill", "before-bionic-tool", "command-page-expanded"];
    // A session hears the one line on decisions as it opens, also in a project with no run.
    const opens: readonly EventName[] = ["prompt-submitted", "session-start-again"];
    const opening = wordingOfMessage({ message: "decisions-go-through-the-skill", facts: {} });
    const said: string[] = [];
    const folders = ["CLAUDE_PROJECT_DIR", "CLAUDE_CONFIG_DIR"] as const;
    const before = folders.map((name) => [name, process.env[name]] as const);
    try {
      for (const name of EVENT_NAMES) {
        // One event may leave something in the store that another would then speak on.
        const own = world();
        // A handler that looks where a file stands asks for the project itself.
        Object.assign(process.env, { CLAUDE_PROJECT_DIR: own.project, CLAUDE_CONFIG_DIR: own.claudeHome });
        const answer = await program.answerEntrance({ tool: name, arguments: handedOver(name, SAMPLES[name]), id: null }, HANDLERS, { clock: testClock(), store: await storeOf(own) }, new AbortController().signal);
        const text = answer?.text ?? "";
        said.push(text === "{}" ? "nothing" : text.includes(`"additionalContext":"${opening}"`) ? "opening" : text.includes(`\\"${name}\\" is not built yet`) ? "refused" : text);
      }
    } finally {
      for (const [name, value] of before) {
        if (value === undefined) delete process.env[name];
        else process.env[name] = value;
      }
    }
    expect(said).toEqual(EVENT_NAMES.map((name) => (opens.includes(name) ? "opening" : TABLE[name].closed && !written.includes(name) ? "refused" : "nothing")));
  });
});
