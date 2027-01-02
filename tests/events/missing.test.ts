// An answer that never comes, and an event that never comes, over every listed event. With no answer from the core Claude Code goes by the
// plugin's list alone: a closed event is refused, and any other lets the session go on. What an event would have recorded is missing when
// it is lost, and then each rule that reads it says what it says of a thing nobody reported. Everything goes through the stub.
import "../preload.ts";
import { describe, expect } from "bun:test";
import { spawn } from "node:child_process";
import { join } from "node:path";
import { createInterface } from "node:readline";
import { later } from "../../payload/ts/core/time.ts";
import { RESERVATION_SECONDS } from "../../payload/ts/domain/admission/slot-rules.ts";
import { slotsOf } from "../../payload/ts/domain/admission/slots.ts";
import { EVENT_NAMES, type EventName, TABLE } from "../../payload/ts/events/table.ts";
import type { AdmissionEntry } from "../../payload/ts/formats/home-store/admission-record.ts";
import { settledEntries } from "../../payload/ts/operations/admission.ts";
import { pass } from "../../payload/ts/operations/monitor.ts";
import { sessionOf } from "../../payload/ts/operations/sessions.ts";
import { clock } from "../../payload/ts/system/clock.ts";
import { idOf } from "../formats/samples.ts";
import { planted, session, SHIPPED, storeOf, type World } from "../start/planted.ts";
import { type Called, type ClaudeCode, type Ending, type Heard, shell, type Started, type Work } from "../stub/claude-code.ts";
import { admissionOf, MEASURES_NOTHING_ITSELF, quiet } from "../support/admission-record.ts";
import { BRIEF, decided, PASSED, startOf } from "../support/deciding-state.ts";
import { besideOthers } from "../support/few-at-once.ts";
import { type Setting, worldOf } from "../support/guarded-command.ts";
import { git } from "../support/host.ts";
import { reported } from "../support/listed-event.ts";
import { sender } from "../support/monitored-run.ts";
import { owedCases } from "../support/owed-cases.ts";
import { keepLines, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { digestAt, keepBrief, keepInRun, planAt, put, RUN } from "../support/run-on-disk.ts";
import { inRun, runToApprove } from "../support/run-to-approve.ts";
import { document, headOf, keepShownFailure, past, withPlan } from "../support/run-with-criteria.ts";
import { ATTENDED, between, entriesOf, keep, LATE_IS_TOLD, OPENING, prompted, toldOf } from "../support/submitted-prompt.ts";
import { answer, call, done, message, not, offered, ruled } from "../support/tool-answers.ts";
import { OF_PAYMENTS } from "../support/two-runs.ts";

const LIMIT = 60_000;
/** The test runner's own, which has no type for what it gives back. */
const containing: (text: string) => unknown = expect.stringContaining;

// ---- no answer from the core

interface Hook {
  readonly tool: string;
  readonly timeout: number;
}
interface Listed {
  readonly hooks: Readonly<Record<string, readonly { readonly hooks: readonly Hook[] }[]>>;
}
/** The plugin's list with what this makes of each entry in the entry's place. */
const listWith = (change: (entry: Hook) => readonly Hook[]) => (text: string): string => {
  const list = JSON.parse(text) as Listed;
  return JSON.stringify({ ...list, hooks: Object.fromEntries(Object.entries(list.hooks).map(([kind, groups]) => [kind, groups.map((group) => ({ ...group, hooks: group.hooks.flatMap(change) }))])) });
};
/** The seconds Claude Code waits for the event here, and for how many the core can do nothing at all. */
const [WAITED, BUSY] = [1, 3];
/** The plugin with this in place of the handler of one event, and with Claude Code's wait for that event cut short. */
const withHandler = (name: EventName, handler: string): string => planted({
  "ts/events/handlers.ts": (list) => `${list}\nObject.assign(HANDLERS, { ${JSON.stringify(name)}: ${handler} });\n`,
  "hooks/hooks.json": listWith((entry) => [entry.tool === name ? { ...entry, timeout: WAITED } : entry]),
});
const NEVER = [
  ["the core is kept busy past the time limit", "late", "timed out", `() => { const from = performance.now(); while (performance.now() - from < ${BUSY * 1000}); return new Promise(() => {}); }`],
  ["the core ends in the middle of it", "failure", "failed", "() => process.exit(3)"],
] as const;
/** What came of the one entry, and what was made of the event. */
const madeOf = ({ entries, decision, reasons, context, notices, input }: Heard, name: EventName): readonly unknown[] => [entries.find(({ tool }) => tool === name)?.came, decision, reasons, context, notices, input];

describe("MISSING", () => {
  const event = owedCases("MISSING", besideOthers);

  describe("an answer that never comes", () => {
    for (const [what, came, words, handler] of NEVER) {
      for (const name of EVENT_NAMES) event(`${name}: where ${what} ${TABLE[name].closed ? "it is refused" : "the session goes on"}, and the next event is answered`, async () => {
        await using claude = session(withHandler(name, handler));
        // The core is up, so that the wait is for its answer alone.
        await claude.tools();
        const refusal = containing(`/${name}]: ${words}; blocking because onFailure is "block"`);
        expect(madeOf(await reported(claude, name), name)).toEqual([came, ...(TABLE[name].closed ? ["refused", [refusal]] : ["none", []]), [], [], null]);
        const next = name === "before-skill" ? "before-task-stop" : "before-skill";
        expect(madeOf(await reported(claude, next), next).slice(0, 2)).toEqual(["answer", "none"]);
      }, LIMIT);
    }
  });

  // ---- an event that never comes

  const every = planted(MEASURES_NOTHING_ITSELF);
  /** The plugin whose list lacks these events, so that none of them reaches the core and each other one does. */
  const losing = (...names: readonly EventName[]): string =>
    planted({ ...MEASURES_NOTHING_ITSELF, "hooks/hooks.json": listWith((entry) => (names.some((name) => name === entry.tool) ? [] : [entry])) });
  /** A session of this world, and its core, for as long as something is done in it. */
  async function during<T>(plugin: string, one: World, act: (claude: ClaudeCode) => Promise<T>, { of = SESSION, cwd = one.project }: { readonly of?: string; readonly cwd?: string } = {}): Promise<T> {
    await using claude = session(plugin, { session: of, env: ATTENDED, members: { cwd } }, one);
    return await act(claude);
  }
  /** The call was made, and the event after it reached nobody. */
  const isLost = ({ ran, after }: Called): void => { expect([ran, after?.entries]).toEqual([true, []]); };

  const [AFTER, FAILED] = ["after-tool-call", "after-failed-shell-command"] as const;
  const WRITER = "bionic:implementor";
  /** An approved run with two worktrees, on a machine that has room. */
  const atWork = (setting: Setting = {}): World => worldOf({ worktrees: { w1: { agent: "digger", task: "T1" }, w2: { agent: "walker", task: "T2" } }, ...setting });
  /** An agent that is at work until the test ends. */
  const working = (): Promise<string | null> => new Promise(() => {});
  /** Starts an agent whose work begins once its start was reported, which is what joins it to its entry. */
  async function startAtWork(claude: ClaudeCode, input: ReturnType<typeof startOf>, work: Work): Promise<Started> {
    let begin = (): void => {};
    const wasReported = new Promise<void>((resolve) => { begin = resolve; });
    const started = await claude.startAgent(input, async (agent, held) => { await wasReported; return work(agent, held); });
    begin();
    return started;
  }

  describe("what was recorded before a call stands where the event after it is lost", () => {
    event("after-tool-call: a plan that a file write makes is the session's", async () => {
      const one = worldOf({ noRun: true });
      const plan = ["---", "governing-skill: superpowers:writing-plans", "sdlc-step: 2", "canonical_sdlc_version: 15", "intent: build", "rigor: double", "scale: wave", "surface_type: cli", "language: none", "has_ui: false", "multi_agent: true", "deploy_target: none", "model_plan: none", "---", "", "# A pond", "", "## Goal", "", "A pond that holds water.", ""].join("\n");
      const planOf = async () => (await sessionOf(idOf("session", SESSION), await storeOf(one))).plan?.plan ?? null;
      await during(losing(AFTER), one, async (claude) => {
        expect(await planOf()).toBeNull();
        const written = await claude.call("Write", { file_path: planAt(one), content: plan }, { runs: () => { put(planAt(one), plan); return shell.passed(""); } });
        expect(decided(written.before)).toEqual(PASSED);
        isLost(written);
        expect(await planOf()).toBe(planAt(one));
      });
    }, LIMIT);

    const COMMIT = "git commit --allow-empty -qm x";
    event("after-tool-call: a commit that was let through counts as made, and the next one over it is let through", async () => {
      const one = atWork();
      const cwd = join(one.project, ".worktrees/w1");
      const commits = { runs: () => { git(cwd, "commit", "--allow-empty", "-qm", "x"); return shell.passed(""); } };
      const first = await during(losing(AFTER), one, (claude) => claude.call("Bash", { command: COMMIT }, commits), { cwd });
      expect(decided(first.before)).toEqual(PASSED);
      isLost(first);
      await during(every, one, async (claude) => {
        expect(decided((await claude.call("Bash", { command: COMMIT }, commits)).before)).toEqual(PASSED);
        // One that no rule was asked about does not.
        await claude.call("Bash", { command: "ls" }, { ...commits, rewritten: { command: COMMIT } });
        const unasked = git(cwd, "rev-parse", "HEAD");
        const over = await claude.call("Bash", { command: COMMIT }, commits);
        expect(decided(over.before)).toEqual(["refused", [ruled("no-commit-over-an-unadmitted-one", { commits: [unasked] })]]);
      }, { cwd });
    }, LIMIT);

    event("after-tool-call: the entry of an agent that was started stands, so its name is taken", async () => {
      const one = atWork();
      await during(losing(AFTER), one, async (claude) => {
        const { call: begun, id } = await claude.startAgent(startOf("digger"), working);
        expect([decided(begun.before), id === null]).toEqual([PASSED, false]);
        isLost(begun);
        expect(decided((await claude.call("Agent", startOf("digger"))).before)).toEqual(["refused", [ruled("no-name-in-use", { name: "digger", state: "starting" })]]);
      });
    }, LIMIT);
  });

  describe("a test run nobody reported is evidence of nothing", () => {
    const ALL = "sh all.sh";
    const LOG = "record/w/all.log";
    const logged = (one: World): string => document(one, LOG, `head=${headOf(one)} dirty=0`, "Gating: 9 passed, 0 failed");
    /** A run whose full test command is typed, with the log of one that passed. */
    function toTest(): World {
      const { where } = withPlan({ configuration: `regression-command: ${ALL}\n` });
      quiet(where);
      logged(where);
      return where;
    }
    const OWN = { of: OF_PAYMENTS };
    const types = (claude: ClaudeCode, command: string, ending: () => Ending): Promise<Called> => claude.call("Bash", { command }, { runs: ending });
    const passes = (): Ending => shell.passed("9 passed");
    const failsShown = (): Ending => shell.failed(2, "no such file");
    /** What the orchestrator hears as it records the full test run as evidence. */
    const asEvidence = async (claude: ClaudeCode) => offered(await answer(claude, "evidence_add", { kind: "full-test-run", evidence: [LOG] })).answer;
    const counts = (one: World) => done(message("full-test-run-was-recorded", { commit: headOf(one), passed: true, failed: [], files: [logged(one)] }));
    const notToItsEnd = (one: World) => not(ruled("test-run-ran-to-its-end", { commit: headOf(one) }));

    for (const [name, ending] of [[AFTER, passes], [FAILED, () => shell.failed(1, "1 failed")]] as const) event(`${name}: a run whose end was lost is no evidence, and it is once it was run again and reported`, async () => {
      const one = toTest();
      keepShownFailure(one, past(1));
      await during(losing(AFTER, FAILED), one, async (claude) => {
        isLost(await types(claude, ALL, ending));
        expect(await asEvidence(claude)).toEqual(notToItsEnd(one));
      }, OWN);
      await during(every, one, async (claude) => {
        isReported(await types(claude, ALL, passes));
        expect(await asEvidence(claude)).toEqual(counts(one));
      }, OWN);
    }, LIMIT);
    const isReported = ({ after }: Called): void => { expect(after?.entries.map(({ came }) => came)).toEqual(["answer"]); };

    const REPORTS: readonly (readonly [EventName, string, () => Ending])[] = [
      [AFTER, "went on in the background", shell.wentOn], [AFTER, "was cut off", shell.cutOff], [AFTER, "is reported in a form nobody knows", () => ({ ends: "passed", response: { output: "9 passed" }, text: "9 passed" })],
      [FAILED, "was interrupted", shell.interrupted], [FAILED, "failed with no exit code in its report", () => ({ ends: "failed", error: "9 passed", interrupted: false })],
    ];
    for (const [name, what, report] of REPORTS) event(`${name}: a run that ${what} counts as one whose end was lost`, async () => {
      const one = toTest();
      keepShownFailure(one, past(1));
      await during(every, one, async (claude) => {
        isReported(await types(claude, ALL, report));
        expect(await asEvidence(claude)).toEqual(notToItsEnd(one));
        isReported(await types(claude, ALL, passes));
        expect(await asEvidence(claude)).toEqual(counts(one));
      }, OWN);
    }, LIMIT);

    event("after-failed-shell-command: a failure that was lost shows nothing of the shell, and a run that passed counts only once another is reported", async () => {
      const one = toTest();
      const needsAFailure = not(ruled("passing-test-run-needs-a-shown-failure", { commit: headOf(one), type: "false", shell: "not-shown" }));
      await during(losing(FAILED), one, async (claude) => {
        isLost(await types(claude, "ls nowhere", failsShown));
        isReported(await types(claude, ALL, passes));
        expect(await asEvidence(claude)).toEqual(needsAFailure);
      }, OWN);
      await during(every, one, async (claude) => {
        expect(await asEvidence(claude)).toEqual(needsAFailure);
        isReported(await types(claude, "ls nowhere", failsShown));
        expect(await asEvidence(claude)).toEqual(counts(one));
      }, OWN);
    }, LIMIT);
  });

  // ---- the slots

  /** What the next request would find in admission control's record so many seconds from now: its entries, and the requests whose slots stand. */
  async function foundIn(one: World, seconds: number): Promise<{ readonly entries: readonly AdmissionEntry["entry"][]; readonly standing: readonly string[] }> {
    const entries = await settledEntries(later(clock.now(), seconds), await storeOf(one));
    return { entries: entries.map(({ entry }) => entry), standing: slotsOf(entries).map(({ request: { request } }) => request) };
  }
  const LAPSED = RESERVATION_SECONDS + 1;
  const lapseOf = (request: string): AdmissionEntry["entry"] => ({ kind: "reservation-lapsed", request: idOf("slot-request", request) });
  /** One pass of the session's monitor, as it is now. */
  const monitorPasses = async (one: World): Promise<unknown> => pass(
    { session: idOf("session", SESSION), transcript: null, heardAt: null },
    { clock, store: await storeOf(one), over: new AbortController().signal, send: sender().send, longestCall: null, until: clock.passed() + 30 },
  );
  const closes = (one: World, agentCall: string): void => keepLines(one, [lineOf(clock.now(), { kind: "agent-entry-closed", agentCall: idOf("tool-call", agentCall), how: "closed" })]);

  describe("a slot whose end nobody reported", () => {
    for (const [name, ending] of [[AFTER, () => shell.passed("9 passed")], [FAILED, () => shell.failed(1)]] as const) event(`${name}: the reservation of a heavy command stands until it lapses by time`, async () => {
      const one = worldOf({});
      const typed = await during(losing(AFTER, FAILED), one, (claude) => claude.call("Bash", { command: "npm test", timeout: 60_000 }, { runs: ending }));
      expect(decided(typed.before)).toEqual(PASSED);
      isLost(typed);
      expect((await foundIn(one, 0)).standing).toEqual([typed.id]);
      const after = await foundIn(one, LAPSED);
      expect([after.standing, after.entries.at(-1)]).toEqual([[], lapseOf(typed.id)]);
    }, LIMIT);

    const UNJOINED = [
      [WRITER, ".worktrees/w1/a.ts", (agent: string) => ruled("no-write-without-recorded-start", { agent })],
      ["bionic:researcher", "a.ts", () => ruled("no-write-by-read-only-agent", { role: "bionic:researcher" })],
      ["general-purpose", "a.ts", null],
    ] as const;
    for (const [role, file, refusal] of UNJOINED) {
      event(`after-tool-call: an agent of the type ${role} that nobody joined to its entry ${refusal === null ? "writes as one with no task" : "is refused its write"}, holds no slot once its reservation lapsed, and a message to it takes none`, async () => {
        const one = atWork();
        await during(losing(AFTER), one, async (claude) => {
          let wrote = (_: Called): void => {};
          const written = new Promise<Called>((resolve) => { wrote = resolve; });
          const { call: begun, id } = await claude.startAgent(startOf("digger", role), async (agent) => {
            wrote(await agent.call("Write", { file_path: join(one.project, file), content: "one\n" }));
            return working();
          });
          expect(decided(begun.before)).toEqual(PASSED);
          isLost(begun);
          const agent = String(id);
          expect(decided((await written).before)).toEqual(refusal === null ? PASSED : ["refused", [refusal(agent)]]);

          // An agent that only reads asks for no slot.
          const reserved = role === "bionic:researcher" ? [] : [begun.id];
          const found = await foundIn(one, 0);
          expect(found.standing).toEqual(reserved);
          const after = await foundIn(one, LAPSED);
          expect([after.standing, after.entries.slice(found.entries.length)]).toEqual([[], reserved.map(lapseOf)]);
          for (const to of [agent, "digger"]) expect(decided((await claude.call("SendMessage", { to, message: "Dig on." })).before)).toEqual(PASSED);
          expect(await foundIn(one, 0)).toEqual(found);
        });
      }, LIMIT);
    }

    event("agent-turn-end: the slot of an agent whose end was lost stands until its entry is closed and the monitor passes", async () => {
      const one = atWork();
      await during(losing("agent-turn-end"), one, async (claude) => {
        const { call: begun, ends } = await startAtWork(claude, startOf("digger"), () => Promise.resolve("Done."));
        expect((await ends).map(({ entries, held }) => [entries, held])).toEqual([[[], false]]);
        await monitorPasses(one);
        expect((await foundIn(one, 3600)).standing).toEqual([begun.id]);
        closes(one, begun.id);
        expect((await foundIn(one, 3600)).standing).toEqual([begun.id]);
        await monitorPasses(one);
        expect([admissionOf(one).standing, admissionOf(one).entries.at(-1)]).toEqual([[], { kind: "slot-given-back", request: idOf("slot-request", begun.id) }]);
      });
    }, LIMIT);

    event("agent-turn-end: a slot whose Claude Code is dead is free, and the monitor finds nothing to give back once the agent's entry is closed", async () => {
      const one = atWork();
      const host = spawn(process.execPath, ["--no-env-file", "--config=/dev/null", join(import.meta.dir, "../support/session-process.ts"), JSON.stringify({ ...one, session: SESSION, prompt: BRIEF, name: "digger", role: WRITER })], { stdio: ["pipe", "pipe", "inherit"] });
      const over = new Promise((end) => host.on("close", end));
      await new Promise<string>((agent) => createInterface({ input: host.stdout }).once("line", agent));
      const [own = "", ...others] = (await foundIn(one, 3600)).standing;
      expect([own.startsWith("toolu_"), others]).toEqual([true, []]);
      host.stdin.end("end\n");
      await over;
      expect((await foundIn(one, 0)).standing).toEqual([]);
      // Whoever asks for a slot next writes that down.
      await during(every, one, (claude) => claude.startAgent(startOf("walker"), working));
      closes(one, own);
      await monitorPasses(one);
      expect(admissionOf(one).entries.flatMap((entry) => (entry.request === own ? [entry.kind] : []))).toEqual(["slot-requested", "reservation-joined", "holder-dead"]);
    }, LIMIT);
  });

  // ---- what a session is told, and what it says

  /** The agent of the first task, by the brief that was made for it. */
  const briefed = { ...startOf("digger-T1"), prompt: `brief: .bionic/state/runs/${RUN}/digger-T1/document.md` };
  function withABrief(): World {
    const one = atWork({ worktrees: { w1: { agent: "digger-T1", task: "T1" }, w2: { agent: "walker", task: "T2" } }, run: [{ kind: "task-started", task: idOf("task", "T1"), worktree: idOf("worktree", "w1") }] });
    keepBrief(one, "digger-T1", BRIEF, "Row: T1", "Reuse: searched 'pond' in src · none fits: there is no pond yet");
    keepInRun(one, at(3), [{ kind: "document-rendered", document: idOf("document", "digger-T1"), digest: digestAt(join(one.project, briefed.prompt.slice("brief: ".length))) }]);
    return one;
  }

  describe("what a lost event would have said or read", () => {
    const TEXTS = ["agent-start", "agent-start-task-pages", "agent-start-review-pages"] as const;
    event(`${TEXTS.join(", ")}: an agent that was told nothing as it started writes where its entry lets it, and nowhere else`, async () => {
      /** An agent of the first task writes in the worktree of each of the two. */
      async function writes(plugin: string): Promise<{ readonly told: number; readonly decided: readonly string[] }> {
        const one = withABrief();
        return during(plugin, one, async (claude) => {
          let wrote = (_: readonly string[]): void => {};
          const written = new Promise<readonly string[]>((resolve) => { wrote = resolve; });
          const { start: told } = await startAtWork(claude, briefed, async (agent) => {
            const decided: string[] = [];
            for (const worktree of ["w1", "w2"]) decided.push((await agent.call("Write", { file_path: join(one.project, ".worktrees", worktree, "a.ts"), content: "one\n" })).before.decision);
            wrote(decided);
            return working();
          });
          return { told: told?.context.length ?? 0, decided: await written };
        });
      }
      expect(await writes(losing(...TEXTS))).toEqual({ told: 0, decided: ["none", "refused"] });
      // What an agent is told is read from the plugin's own pages, which no planted copy has.
      expect(await writes(SHIPPED)).toEqual({ told: 2, decided: ["none", "refused"] });
    }, LIMIT);

    event("turn-end: a turn whose end was lost ends, nothing says that a rule held it, and what was due is told at the next prompt", async () => {
      const one = between();
      keep(one, 120, { kind: "turn-started", turn: 4 }, { kind: "answer-was-late", event: "before-shell-command" });
      const before = entriesOf(one);
      await during(losing("turn-end"), one, async (claude) => {
        expect(await claude.turnEnds({ said: "Done." })).toMatchObject({ entries: [], decision: "none", held: false });
        expect([entriesOf(one), toldOf(one)]).toEqual([before, []]);
        const { context } = await prompted(claude);
        expect<readonly unknown[]>(context).toEqual([containing(LATE_IS_TOLD)]);
      });
      // The same turn is held where its end is reported.
      const other = between();
      keep(other, 120, { kind: "turn-started", turn: 4 }, { kind: "answer-was-late", event: "before-shell-command" });
      await during(every, other, async (claude) => expect(await claude.turnEnds({ said: "Done." })).toMatchObject({ decision: "refused", held: true }));
    }, LIMIT);
    event("agent-turn-end: an agent that owes its file ends where its end was lost, and nothing says that a rule held it", async () => {
      const ends = (plugin: string) => {
        const one = withABrief();
        return during(plugin, one, async (claude) => {
          const { call: begun, ends: all } = await startAtWork(claude, briefed, () => Promise.resolve("Done."));
          expect(decided(begun.before)).toEqual(PASSED);
          return { held: (await all).map(({ held }) => held), told: entriesOf(one).flatMap((entry) => (entry.kind === "told" ? [entry.what] : [])) };
        });
      };
      expect(await ends(losing("agent-turn-end"))).toEqual({ held: [false], told: [] });
      expect(await ends(every)).toEqual({ held: [true, false], told: ["no-turn-end-before-delivery"] });
    }, LIMIT);

    // ---- a prompt

    /** A question that waits for its reply and stood on the screen, in a turn that has ended. */
    async function withAQuestion(): Promise<World> {
      const one = runToApprove();
      keep(one, 300, { kind: "turn-started", turn: 1 });
      await during(every, one, async (claude) => {
        const [, failed] = await answer(claude, "approval_request", { name: "step1" });
        expect(failed).toBe(false);
        const [{ sentence, replyLine } = { sentence: "", replyLine: "" }] = inRun(one, "reply-awaited");
        await claude.turnEnds({ said: `${sentence}\n${replyLine}` });
      });
      return one;
    }
    const given = (one: World) => inRun(one, "approval-given").map(({ of, direction }) => [of, direction?.how]);
    const REPLY = "approve step1";
    event("prompt-submitted: a reply that was lost stands nowhere, and counts as it is given again", async () => {
      const one = await withAQuestion();
      await during(losing("prompt-submitted"), one, async (claude) => expect(await prompted(claude, REPLY)).toMatchObject({ entries: [], context: [] }));
      expect(given(one)).toEqual([]);
      await during(every, one, (claude) => prompted(claude, REPLY));
      expect(given(one)).toEqual([["step1", "waiting-reply"]]);
    }, LIMIT);
    event("prompt-submitted: a reply that was lost is asked for at the permission prompt", async () => {
      const one = await withAQuestion();
      await during(losing("prompt-submitted"), one, async (claude) => {
        await prompted(claude, REPLY);
        const asked = await call(claude, "approval_record", { name: "step1" });
        expect([asked.before.decision, asked.ran]).toEqual(["asked", true]);
      });
      expect(given(one)).toEqual([["step1", "permission-prompt"]]);
    }, LIMIT);
    event("prompt-submitted: what was due at a prompt that was lost stays due, and the next prompt brings it", async () => {
      const one = between({ kind: "answer-was-late", event: "before-shell-command" });
      await during(losing("prompt-submitted"), one, prompted);
      expect(toldOf(one)).toEqual([]);
      const { context } = await during(every, one, prompted);
      expect<readonly unknown[]>(context).toEqual([containing(LATE_IS_TOLD)]);
      expect(toldOf(one)).toEqual(["late-answer-is-told before-shell-command"]);
    }, LIMIT);

    // ---- a permission request, and a session that starts again

    event("permission-request: where it was lost the question is the principal's, and their answer counts", async () => {
      const one = atWork();
      const write = { file_path: join(one.project, "a.md"), content: "one\n" };
      /** Bionic answers by the grant where the principal set the session to run unasked. */
      const asks = (claude: ClaudeCode) => claude.happened("PermissionRequest", "Write", { permission_mode: "auto", tool_input: write });
      await during(losing("permission-request"), one, async (claude) => {
        expect(await asks(claude)).toMatchObject({ entries: [], decision: "none" });
        for (const [answers, ran] of [["person-yes", true], ["person-no", false]] as const) expect(await claude.call("Write", write, { needsPermission: true, answers })).toMatchObject({ asked: { entries: [], decision: "none" }, ran });
      });
      await during(every, one, async (claude) => expect(await asks(claude)).toMatchObject({ entries: [{ came: "answer" }], decision: "allowed" }));
    }, LIMIT);

    /** A clear gives the session another id, and a compaction leaves it the one it has. */
    const AGAIN = { clear: "0aaaaaaa-1111-4222-8333-444455556666", compact: SESSION } as const;
    for (const how of ["clear", "compact"] as const) event(`session-start-again: a session that lost the text after a ${how} hears it at its next prompt`, async () => {
      const own = { session_id: AGAIN[how] };
      const { context: text } = await during(every, between(), (claude) => claude.happened("SessionStart", how, own));
      expect(text).toHaveLength(1);
      await during(losing("session-start-again"), between(), async (claude) => {
        // The first prompt of the process brings the text, and no later one does.
        for (const told of [[OPENING.join("\n\n")], []]) expect((await prompted(claude)).context).toEqual(told);
        expect((await claude.happened("SessionStart", how, own)).entries).toEqual([]);
        const heard = (await prompted(claude, "go on", own)).context;
        expect({ heard }).toEqual({ heard: text });
      });
    }, LIMIT);
    event("session-start-again: a session whose core ended beside hears the lost text at its next prompt", async () => {
      const one = between();
      await during(losing("session-start-again"), one, async (claude) => {
        await prompted(claude);
        await claude.happened("SessionStart", "compact", {});
        await claude.endCore();
        expect((await prompted(claude)).context).toEqual([OPENING.join("\n\n")]);
      });
    }, LIMIT);
  });
});
