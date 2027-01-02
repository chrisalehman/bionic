// A submitted prompt from end to end: the turn it starts, what it takes away, which prompts take a run up, what is said of one that
// answers a question, and what of the run is told beside it. Each case is put to the plugin as it ships, through the stub, with real git
// under it. What is recorded under the principal's name has its own test, in tests/direction.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, readdirSync, readFileSync, unlinkSync } from "node:fs";
import { dirname, join } from "node:path";
import { PAGES_THAT_TAKE_A_RUN_UP } from "../payload/ts/operations/tools/run-course.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { idOf } from "./formats/samples.ts";
import type { ClaudeCode } from "./stub/claude-code.ts";
import { keptAt, SESSION } from "./support/recorded-session.ts";
import { approvalOfPlan, beginRun, committed, keepInRun, planAt, put, repositoryWorld, RUN, runEntriesOf } from "./support/run-on-disk.ts";
import { ACTIVE, ago, between, DECISIONS, entriesOf, inWorld, keep, LATE, LATE_IS_TOLD, message, MINUTE, NOTHING, onThePlan, OPENING, prompted, requestAt, saidIn, saying, stands, toldOf, turnsOf, worded } from "./support/submitted-prompt.ts";
import type { World } from "./start/planted.ts";

/** Milliseconds for one test: a case starts the core, and git some dozens of times. */
const LIMIT = 60_000;
type Told = SessionEntry["entry"];
type ToldOfRun = ReturnType<typeof runEntriesOf>[number];

/** What a core is told at its first prompt is told once. */
const opened = async (claude: ClaudeCode): Promise<void> => { await prompted(claude); };

describe("the turn a prompt starts", () => {
  test("is noted with the number after the last one, and the first prompt of the process is told what a session hears as it opens", async () => {
    const one = between();
    await inWorld(one, async (claude) => {
      expect(saidIn(await prompted(claude))).toEqual(saying(...OPENING));
      expect(turnsOf(one)).toEqual([3, 4]);
      expect(saidIn(await prompted(claude))).toEqual(NOTHING);
      expect(turnsOf(one)).toEqual([3, 4, 5]);
      // Another process of the same session, as each turn inside T3 Code is.
      await claude.endCore();
      expect(saidIn(await prompted(claude))).toEqual(saying(...OPENING));
    });
    expect(toldOf(one)).toEqual([]);
  }, LIMIT);
  test("is noted in a session in which bionic was never active too, and there nothing else is written and nothing but the opening told", async () => {
    const one = repositoryWorld();
    await inWorld(one, async (claude) => {
      expect(saidIn(await prompted(claude, "approve plan"))).toEqual(saying(DECISIONS));
      expect(saidIn(await prompted(claude))).toEqual(NOTHING);
    });
    expect(entriesOf(one)).toEqual([{ kind: "turn-started", turn: 1 }, { kind: "turn-started", turn: 2 }]);
    const kept = readdirSync(join(one.git, "bionic-3"), { recursive: true, withFileTypes: true }).filter((entry) => entry.isFile()).map(({ parentPath, name }) => join(parentPath, name));
    expect(kept).toEqual([keptAt(one, sessionRecord.place, { session: SESSION })]);
  }, LIMIT);
  test("opens no session again after a clear, which gives the session another id in the same process and told it all as it started again", async () => {
    await inWorld(between(), async (claude) => {
      await opened(claude);
      expect(saidIn(await prompted(claude, "go on", { session_id: "0aaaaaaa-1111-4222-8333-444455556666" }))).toEqual(NOTHING);
    });
  }, LIMIT);
  test("is none of an agent's prompt, which is told nothing and takes nothing away", async () => {
    const one = between(LATE);
    const request = await requestAt(one, 5);
    await inWorld(one, async (claude) => expect(saidIn(await prompted(claude, "approve plan", { agent_id: "a-1" }))).toEqual(NOTHING));
    expect([turnsOf(one), toldOf(one), existsSync(request)]).toEqual([[3], [], true]);
  }, LIMIT);
});

describe("the turn request", () => {
  test("is taken away by any prompt, in a session that is not active too, and the next monitor pass may leave another", async () => {
    for (const one of [between(), repositoryWorld()]) {
      const file = await requestAt(one, 5);
      expect(existsSync(file)).toBe(true);
      await inWorld(one, async (claude) => {
        await prompted(claude);
        expect(existsSync(file)).toBe(false);
        // With none there the prompt is answered all the same.
        expect(saidIn(await prompted(claude))).toEqual(NOTHING);
      });
    }
  }, LIMIT);
});

describe("a typed command", () => {
  const PLAN = ".bionic/docs/plans/a.plan.md";
  const [PAGE = ""] = PAGES_THAT_TAKE_A_RUN_UP;
  const COMMAND = `${PAGE} ${PLAN}`;
  /** A session that has no run yet, and a plan nobody began. */
  const withAPlan = (isActive = true): World => {
    const one = repositoryWorld();
    put(planAt(one), "# A plan\n");
    if (isActive) keep(one, 5 * MINUTE, ACTIVE);
    return one;
  };
  const planOf = (one: World): unknown => entriesOf(one).find(({ kind }) => kind === "session-plan-set");
  test("begins the run it names, in a session in which bionic was not active too, and what stands in that run is told after it", async () => {
    const one = withAPlan(false);
    keep(one, 5 * MINUTE, LATE);
    await inWorld(one, async (claude) => {
      const { says } = saidIn(await prompted(claude, COMMAND));
      const [begun = ""] = message({ message: "run-taken-up", facts: { run: "a", plan: planAt(one), step: 0, isFinished: false, halt: "", instructions: [], waiting: [], page: "" } }).split("\n");
      expect(says).toContain(begun);
      expect(says).toEndWith([stands({ actions: 1 }), LATE_IS_TOLD].join("\n\n"));
      expect(entriesOf(one).map(({ kind }) => kind)).toContain("session-activated");
      expect(planOf(one)).toMatchObject({ plan: planAt(one) });
    });
  }, LIMIT);
  test("is none where nobody sits at the process, nor while a turn request stands, and with that taken away it is one", async () => {
    const print = withAPlan();
    await inWorld(print, async (claude) => {
      await prompted(claude, COMMAND);
      await prompted(claude, COMMAND);
    }, { CLAUDE_CODE_ENTRYPOINT: "sdk-cli", CLAUDE_CODE_SESSION_ATTENDED: "0" });
    expect([turnsOf(print), planOf(print)]).toEqual([[1, 2], undefined]);
    const asked = withAPlan();
    const request = await requestAt(asked, 5);
    await inWorld(asked, async (claude) => {
      await prompted(claude, COMMAND);
      expect([existsSync(request), planOf(asked)]).toEqual([false, undefined]);
      await prompted(claude, COMMAND);
      expect(planOf(asked)).toMatchObject({ plan: planAt(asked) });
    });
  }, LIMIT);
  test("a request that is older than two minutes was lost, and one that cannot be read counts as made just now", async () => {
    for (const [seconds, damage, takes] of [[119, false, false], [125, false, true], [125, true, false]] as const) {
      const one = withAPlan();
      const request = await requestAt(one, seconds);
      if (damage) put(request, "{");
      await inWorld(one, async (claude) => { await prompted(claude, COMMAND); });
      expect([seconds, damage, existsSync(request), planOf(one) !== undefined]).toEqual([seconds, damage, false, takes]);
    }
  }, LIMIT);
});

describe("a reply to a question that never stood on the screen", () => {
  const REPLY = idOf("reply", "r1");
  const DIGEST = idOf("digest", "a".repeat(64));
  const waits: ToldOfRun = { kind: "reply-awaited", reply: REPLY, turn: 3, digest: DIGEST, replies: ["D7: 1", "D7: 2"], sentence: "Which pond?", replyLine: "D7: 1 or D7: 2" };
  const notShown = (answer: string): string => wordingOfRule({ rule: "reply-to-a-question-not-shown", facts: { answer } });
  test("is told of in the one wording, before what stands in the run, and another prompt is not", async () => {
    const one = between();
    keepInRun(one, ago(5 * MINUTE), [waits]);
    await inWorld(one, async (claude) => {
      await opened(claude);
      keep(one, 5, LATE);
      expect(saidIn(await prompted(claude, "D7: 2"))).toEqual(saying(notShown("D7: 2"), stands({ actions: 1 }), LATE_IS_TOLD));
      expect(saidIn(await prompted(claude, "D7: 3"))).toEqual(NOTHING);
    });
  }, LIMIT);
});

describe("what stands in the run", () => {
  test("an action no turn was told of is told at once, before an idle session would be started for it, and the record says so", async () => {
    const one = between();
    await inWorld(one, async (claude) => {
      await opened(claude);
      keep(one, 5, LATE);
      expect(saidIn(await prompted(claude))).toEqual(saying(stands({ actions: 1 }), LATE_IS_TOLD));
      expect(toldOf(one)).toEqual(["late-answer-is-told before-shell-command"]);
      // Told a moment ago, it has to wait for its next moment.
      expect(saidIn(await prompted(claude))).toEqual(NOTHING);
    });
    expect(toldOf(one)).toHaveLength(1);
  }, LIMIT);
  test("one that a turn was told of is told again once its next moment has come", async () => {
    const one = between();
    keep(one, 30 * MINUTE, LATE);
    keepInRun(one, ago(20 * MINUTE), [{ kind: "pending-action-told", action: "late-answer-is-told", about: "before-shell-command" }]);
    await inWorld(one, async (claude) => expect(saidIn(await prompted(claude))).toEqual(saying(...OPENING, stands({ actions: 1 }), LATE_IS_TOLD)));
    expect(toldOf(one)).toHaveLength(2);
  }, LIMIT);
  test("what is news is told once, after what is to be done, and the session's record says so", async () => {
    const task = idOf("task", "T-9");
    const commit = idOf("commit", "a".repeat(40));
    const one = between(LATE);
    keepInRun(one, ago(MINUTE), [{ kind: "task-started", task, worktree: null }, { kind: "landed", task, commit, how: "queue" } satisfies ToldOfRun]);
    await inWorld(one, async (claude) => {
      expect(saidIn(await prompted(claude))).toEqual(saying(...OPENING, stands({ actions: 1, news: 1 }), LATE_IS_TOLD, worded("landed-task-is-told", { task, commit })));
      expect(toldOf(one)).toEqual(["late-answer-is-told before-shell-command", "landed-task-is-told T-9"]);
      expect(saidIn(await prompted(claude))).toEqual(NOTHING);
    });
  }, LIMIT);
  test("nothing is told of a run that is closed, nor in a session that directs none or in which bionic is not active", async () => {
    const closed = between(LATE);
    keepInRun(closed, ago(MINUTE), [{ kind: "run-closed", how: "finished", reason: null }]);
    const none = repositoryWorld();
    keep(none, 5 * MINUTE, ACTIVE, LATE);
    const inactive = repositoryWorld();
    keep(inactive, 5 * MINUTE, LATE);
    for (const one of [closed, none, inactive]) {
      await inWorld(one, async (claude) => {
        await opened(claude);
        expect(saidIn(await prompted(claude))).toEqual(NOTHING);
      });
      expect(toldOf(one)).toEqual([]);
    }
  }, LIMIT);
  test("a full test run that is due is told with the commit and the exact command, as they are at that prompt", async () => {
    const COMMAND = "bun run check";
    const one = repositoryWorld();
    const base = readFileSync(join(one.git, "refs/heads/main"), "utf8").trim();
    beginRun(one, ago(60 * MINUTE), [
      "---", "scale: wave", "rigor: single", "working-branch: main", `base-sha: ${base}`, "regression: 1", "---", "## Tasks", "",
      "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |", "| T1 | 4 | build | dig the pond | — | 1 | AC-1 | src/pond.ts | — |", "",
    ].join("\n"));
    put(join(one.project, ".bionic/config.yaml"), `regression-command: ${COMMAND}\n`);
    keepInRun(one, ago(50 * MINUTE), [...approvalOfPlan(one), { kind: "step-taken", step: 4 }]);
    keep(one, 60 * MINUTE, ACTIVE, onThePlan(one));
    const due = (commit: string): readonly string[] => [stands({ actions: 1 }), worded("full-test-run-is-told", { run: "full", commit, command: COMMAND })];
    await inWorld(one, async (claude) => {
      await opened(claude);
      const head = committed(one.project, { "src/pond.ts": "1\n" });
      expect(saidIn(await prompted(claude))).toEqual(saying(...due(head)));
      const next = committed(one.project, { "src/pond.ts": "2\n" });
      expect(saidIn(await prompted(claude))).toEqual(saying(...due(next)));
      expect(toldOf(one).filter((told) => told.startsWith("full"))).toEqual([head, next].map((commit) => `full-test-run-is-told ${commit}`));
    });
  }, LIMIT);
  test("of more than the harness hands on whole, as much is told as fits, the rest is counted, and only what was told is noted", async () => {
    const one = between();
    const events = Array.from({ length: 60 }, (_, at) => `before-shell-command-${at + 10}`);
    await inWorld(one, async (claude) => {
      await opened(claude);
      keep(one, 5, ...events.map((event): Told => ({ kind: "answer-was-late", event })));
      const { says } = saidIn(await prompted(claude));
      const told = toldOf(one).length;
      expect(told).toBeGreaterThan(5);
      expect(told).toBeLessThan(events.length);
      expect(says.length).toBeLessThanOrEqual(10_000);
      expect(says).toBe([stands({ actions: told, left: events.length - told }), ...events.slice(0, told).map((event) => worded("late-answer-is-told", { event, times: 1 }))].join("\n\n"));
      // The rest was never told, so the next prompt brings it.
      expect(saidIn(await prompted(claude)).says).toContain(worded("late-answer-is-told", { event: events[told] ?? "", times: 1 }));
    });
  }, LIMIT);
});

describe("a run that cannot be read", () => {
  type Facts = { readonly record: "read" | "absent" | "not-read"; readonly plan: "read" | "absent" | "not-read" };
  const cannotBeRead = (facts: Facts): readonly string[] => [stands({ actions: 1 }), worded("run-can-be-read", { run: RUN, ...facts })];
  const notLookedUp = (fault: string): string => message({ message: "prompt-not-read", facts: { fault } });
  const recordOf = (one: World): string => keptAt(one, runRecord.place, { run: RUN });
  test("is told of as any action is, where its plan is gone or may not be read", async () => {
    for (const [harm, plan] of [[(one: World) => unlinkSync(planAt(one)), "absent"], [(one: World) => chmodSync(planAt(one), 0), "not-read"]] as const) {
      const one = between();
      await inWorld(one, async (claude) => {
        await opened(claude);
        harm(one);
        expect(saidIn(await prompted(claude))).toEqual(saying(...cannotBeRead({ record: "read", plan })));
        expect(saidIn(await prompted(claude))).toEqual(NOTHING);
      });
      expect(toldOf(one)).toEqual([`run-can-be-read ${RUN}`]);
    }
  }, LIMIT);
  test("is told of where its record has a damaged line, and so is that the prompt was held against no question", async () => {
    const one = between();
    await inWorld(one, async (claude) => {
      await opened(claude);
      put(recordOf(one), `${readFileSync(recordOf(one), "utf8")}\n{}\n`);
      expect(saidIn(await prompted(claude, "D7: 2"))).toEqual(saying(notLookedUp(`whether the session directs a run is not known: runs/${RUN}/record.jsonl is damaged at line 4`), ...cannotBeRead({ record: "not-read", plan: "read" })));
    });
  }, LIMIT);
  test("is told of at every prompt where its beginning may not be read, for there is no run to note it in", async () => {
    const one = between();
    await inWorld(one, async (claude) => {
      await opened(claude);
      const begun = keptAt(one, runBegun.place, { run: RUN });
      unlinkSync(begun);
      expect(saidIn(await prompted(claude))).toEqual(saying(...cannotBeRead({ record: "absent", plan: "read" })));
      put(begun, "{");
      for (let time = 0; time < 2; time++) {
        const { says } = saidIn(await prompted(claude));
        expect(says).toEndWith(cannotBeRead({ record: "not-read", plan: "read" }).join("\n\n"));
      }
    });
  }, LIMIT);
});

describe("a store that cannot be read or written", () => {
  const notDone = (faults: { readonly request?: string; readonly turn?: string; readonly stands?: string }): string => message({ message: "prompt-not-whole", facts: { request: "", turn: "", stands: "", ...faults } });
  const recordOf = (one: World): string => keptAt(one, sessionRecord.place, { session: SESSION });
  test("with a damaged line in the session's record nothing is read as a reply or told of the run, and each is said", async () => {
    const one = between(LATE);
    put(recordOf(one), `${readFileSync(recordOf(one), "utf8")}\n{}\n`);
    const fault = `sessions/${SESSION}/record.jsonl is damaged at line 12`;
    await inWorld(one, async (claude) => {
      const { says } = saidIn(await prompted(claude, "D7: 2"));
      expect(says).toContain([message({ message: "prompt-not-read", facts: { fault } }), notDone({ stands: fault })].join("\n\n"));
      expect(says).toContain(DECISIONS);
    });
  }, LIMIT);
  test("a turn that cannot be noted is said, and what stands in the run is told all the same", async () => {
    const one = between(LATE);
    await inWorld(one, async (claude) => {
      chmodSync(recordOf(one), 0o400);
      const { says } = saidIn(await prompted(claude));
      expect(says).toContain("The start of this turn was not recorded: EACCES");
      expect(says).toContain([stands({ actions: 1 }), LATE_IS_TOLD].join("\n\n"));
    });
    expect(turnsOf(one)).toEqual([3]);
  }, LIMIT);
  test("a turn request that cannot be taken away is said, and the rest goes on", async () => {
    const one = between();
    const request = await requestAt(one, 5);
    await inWorld(one, async (claude) => {
      await opened(claude);
      await requestAt(one, 5);
      chmodSync(dirname(request), 0o500);
      try {
        expect(saidIn(await prompted(claude)).says).toContain("The request for this turn was not taken away: EACCES");
        expect(turnsOf(one)).toEqual([3, 4, 5]);
      } finally {
        chmodSync(dirname(request), 0o700);
      }
    });
  }, LIMIT);
});
