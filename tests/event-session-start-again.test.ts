// What a session hears as it starts again after a clear or a compaction, from end to end: the line on decisions, its own run or the
// project's open ones, the page its run was handed on with, the agents other sessions left open, and what is said of what could not be
// read. Each case is put to the plugin as it ships, through the stub, and the kinds of it to the released shell, whose answer stands beside.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, readFileSync, symlinkSync, unlinkSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { type Timestamp, timestampAt } from "../payload/ts/core/time.ts";
import type { Step } from "../payload/ts/domain/plan/types.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { type Answer as Compared, shellAnswers } from "./compare/tool.ts";
import { idOf } from "./formats/samples.ts";
import { session, SHIPPED, type World, world } from "./start/planted.ts";
import { leftByShell } from "./support/earlier-run.ts";
import { directedBy, keepRun as keepRunAs, type KeptRun } from "./support/recorded-run.ts";
import { keepLines, keptAt, lineOf } from "./support/recorded-session.ts";
import { keepPage } from "./support/two-runs.ts";
import { valueOf } from "./support/value-of.ts";

// ---- what stands in the world of a case

const WAYS = ["clear", "compact"] as const;
type Way = (typeof WAYS)[number];
const ME = "5f6c0d9e-1111-4222-8333-444455556666";
const OTHER = "0aaaaaaa-1111-4222-8333-444455556666";
const DAY = 86_400;
const ago = (seconds: number): Timestamp => valueOf(timestampAt(Math.floor(Date.now() / 1000) - seconds));

const ACTIVE: SessionEntry["entry"] = { kind: "session-activated", page: "canonical-sdlc" };
const started = (name: string): SessionEntry["entry"] =>
  ({ kind: "agent-started", agentCall: idOf("tool-call", `toolu_${name}`), name, role: "bionic:implementor", run: null, task: null, worktree: null, brief: null });
const ended = (name: string): SessionEntry["entry"] => ({ kind: "agent-entry-closed", agentCall: idOf("tool-call", `toolu_${name}`), how: "ended" });
const keepSession = (where: World, of: string, ...entries: readonly SessionEntry["entry"][]): void => keepLines(where, entries.map((entry) => lineOf(ago(600), entry, of)), of);

interface Run {
  readonly by?: string;
  readonly step?: Step;
  /** When something was last recorded in it, in seconds before now. */
  readonly last?: number;
  /** The pages it was handed on with, the last one last. */
  readonly pages?: readonly string[];
  readonly withoutPlan?: true;
  readonly more?: KeptRun["entries"];
}
function keepRun(where: World, name: string, { by, step, last = 300, pages = [], withoutPlan, more = [] }: Run = {}): void {
  keepRunAs(where, name, {
    at: ago(last), entries: [
      ...(by === undefined ? [] : [directedBy(by)]), ...(step === undefined ? [] : [{ kind: "step-taken", step } as const]),
      ...pages.map((page) => ({ kind: "handoff-written", page: join(where.project, page) } as const)), ...more,
    ],
  });
  for (const page of pages) keepPage(where, name, page);
  if (withoutPlan === undefined) writeFileSync(join(where.project, `${name}.plan.md`), "# Plan\n");
}

// ---- what is told

const DECISIONS = wordingOfMessage({ message: "decisions-go-through-the-skill", facts: {} });
const own = (run: string, step: Step): string => wordingOfRule({ rule: "session-is-told-its-run", facts: { directs: "one", run, step } });
const openRuns = (active: boolean, named: readonly string[], open = named.length): string => wordingOfRule({ rule: "open-runs-are-told", facts: { active, open, named, held: [] } });
const agentsLeft = (agents: number, ...sessions: readonly string[]): string => wordingOfRule({ rule: "agents-of-earlier-sessions", facts: { sessions, agents } });
const handedOn = (where: World, run: string, page: string, active = true): string => wordingOfMessage({ message: "run-was-handed-on", facts: { run, page: join(where.project, page), active } });
const notRead = (...why: readonly string[]): string => wordingOfMessage({ message: "opening-not-whole", facts: { why } });

/** What the session hears: its parts in their order. Nothing else may come of this event. */
async function heardIn(where: World, way: Way = "compact", of = ME): Promise<readonly string[]> {
  await using claude = session(SHIPPED, { session: of }, where);
  const { entries, context, ...rest } = await claude.happened("SessionStart", way, {});
  expect(entries).toEqual([{ tool: "session-start-again", came: "answer" }]);
  expect(rest).toEqual({ decision: "none", reasons: [], notices: [], input: null });
  expect(context.length).toBeLessThanOrEqual(1);
  return context.flatMap((text) => text.split("\n\n"));
}

describe("the line on decisions", () => {
  for (const way of WAYS) {
    test(`it is told in every session, and where there is nothing else it is all that is told: after a ${way}`, async () => {
      expect(await heardIn(world(), way)).toEqual([DECISIONS]);
      expect(DECISIONS).toContain("bionic:decision");
    });
  }
  test("it comes after what the rules say, and once", async () => {
    const where = world();
    keepRun(where, "wave-1");
    expect(await heardIn(where)).toEqual([openRuns(false, ["wave-1"]), DECISIONS]);
  });
});

describe("the runs", () => {
  for (const way of WAYS) {
    test(`session-is-told-its-run: a session that directs one is told of it and of its step, and of no other: after a ${way}`, async () => {
      const where = world();
      keepSession(where, ME, ACTIVE);
      keepRun(where, "mine", { by: ME, step: 4 });
      keepRun(where, "beside", { last: 10 });
      expect(await heardIn(where, way)).toEqual([own("mine", 4), DECISIONS]);
    });
    test(`open-runs-are-told: a session that directs none is told of the open ones, and whether bionic is active in it: after a ${way}`, async () => {
      const where = world();
      keepRun(where, "early", { by: OTHER, last: 2 * DAY });
      keepRun(where, "late", { last: DAY });
      keepRun(where, "quiet", { last: 9 * DAY });
      expect(await heardIn(where, way)).toEqual([openRuns(false, ["late", "early"], 3), DECISIONS]);
      keepSession(where, ME, ACTIVE);
      expect(await heardIn(where, way)).toEqual([openRuns(true, ["late", "early"], 3), DECISIONS]);
    });
  }
  test("one that is closed is told of to nobody, and to the session that directed it neither", async () => {
    const where = world();
    keepSession(where, ME, ACTIVE);
    keepRun(where, "done", { by: ME, pages: ["page.md"], more: [{ kind: "run-closed", how: "finished", reason: null }] });
    expect(await heardIn(where)).toEqual([DECISIONS]);
  });
  test("of several that name the session none is taken, and none is offered to go on with", async () => {
    const where = world();
    keepSession(where, ME, ACTIVE);
    for (const name of ["b", "a"]) keepRun(where, name, { by: ME, pages: [`${name}.md`] });
    expect(await heardIn(where)).toEqual([wordingOfRule({ rule: "session-is-told-its-run", facts: { directs: "several", runs: ["a", "b"] } }), DECISIONS]);
  });
});

describe("the runs bionic 2.x left open", () => {
  const left = (where: World, plan: string, state: "open" | "delivered" = "open"): string => {
    const folder = join(where.project, ".bionic/docs/record", plan);
    mkdirSync(folder, { recursive: true });
    return leftByShell(where.project, join(folder, "run.log"), state);
  };
  const earlier = (...plans: readonly string[]): string => wordingOfRule({ rule: "earlier-runs-are-told", facts: { plans } });
  for (const way of WAYS) {
    test(`those that none here has taken the place of are told after the project's own, and one that ended is not: after a ${way}`, async () => {
      const where = world();
      for (const plan of ["v2 fix", "wave-1", "older"]) left(where, plan);
      left(where, "ended", "delivered");
      expect(await heardIn(where, way)).toEqual([earlier("older", "v2 fix", "wave-1"), DECISIONS]);
      keepRun(where, "wave-1");
      keepRun(where, "v2-fix", { more: [{ kind: "run-closed", how: "finished", reason: null }] });
      expect(await heardIn(where, way)).toEqual([openRuns(false, ["wave-1"]), earlier("older"), DECISIONS]);
    });
  }
  test("a session that directs an open run hears of none of them", async () => {
    const where = world();
    left(where, "older");
    keepRun(where, "mine", { by: ME, step: 4 });
    expect(await heardIn(where)).toEqual([own("mine", 4), DECISIONS]);
  });
  test("a run here that cannot be read has taken the place of its own all the same", async () => {
    const where = world();
    left(where, "wave-1");
    keepRun(where, "wave-1");
    writeFileSync(keptAt(where, runRecord.place, { run: "wave-1" }), "{}\n");
    expect(await heardIn(where)).toEqual([DECISIONS, wordingOfMessage({ message: "runs-not-read", facts: { runs: ["runs/wave-1/record.jsonl is damaged at line 1"] } })]);
  });
  test("where they cannot be read that is told, and the rest with it", async () => {
    const where = world();
    const keys = left(where, "older").replace(/\.log$/, ".keys");
    keepRun(where, "wave-1");
    chmodSync(keys, 0);
    expect(await heardIn(where)).toEqual([openRuns(false, ["wave-1"]), DECISIONS, notRead(`it cannot be told what stands at ${keys}: EACCES`)]);
    chmodSync(keys, 0o600);
  });
});

describe("the page a run was handed on with", () => {
  test("the last one of the run the session directs is told, with the tool that goes on from it", async () => {
    const where = world();
    keepSession(where, ME, ACTIVE);
    keepRun(where, "mine", { by: ME, step: 4, last: DAY, pages: ["first.md", "last.md"] });
    keepRun(where, "beside", { last: 10, pages: ["beside.md"] });
    expect(await heardIn(where)).toEqual([own("mine", 4), DECISIONS, handedOn(where, "mine", "last.md")]);
    for (const said of ["run_resume", join(where.project, "last.md"), "mine"]) expect(handedOn(where, "mine", "last.md")).toContain(said);
  });
  test("where the session directs none it is that of the run in which something was recorded last, and the main skill comes first in a session that is not active", async () => {
    const where = world();
    keepRun(where, "early", { last: 2 * DAY, pages: ["early.md"] });
    keepRun(where, "late", { last: DAY, pages: ["late.md"] });
    expect(await heardIn(where, "clear")).toEqual([openRuns(false, ["late", "early"]), DECISIONS, handedOn(where, "late", "late.md", false)]);
    keepSession(where, ME, ACTIVE);
    expect(await heardIn(where, "clear")).toEqual([openRuns(true, ["late", "early"]), DECISIONS, handedOn(where, "late", "late.md")]);
    expect(handedOn(where, "late", "late.md", false)).toContain("main skill");
    expect(handedOn(where, "late", "late.md")).not.toContain("main skill");
  });
  const NOT_OFFERED: Readonly<Record<string, (where: World) => void>> = {
    "the run was never handed on": (where) => keepRun(where, "wave-1"),
    "the page is gone": (where) => { keepRun(where, "wave-1", { pages: ["page.md"] }); unlinkSync(join(where.project, "page.md")); },
    "another text stands there": (where) => { keepRun(where, "wave-1", { pages: ["page.md"] }); writeFileSync(join(where.project, "page.md"), "bionic-handoff/v1\n# Handoff\n"); },
    "a link stands there": (where) => {
      keepRun(where, "wave-1", { pages: ["page.md"] });
      keepPage(where, "wave-1", "real.md");
      unlinkSync(join(where.project, "page.md"));
      symlinkSync("real.md", join(where.project, "page.md"));
    },
    "the page is of no run": (where) => { keepRun(where, "wave-1", { pages: ["page.md"] }); keepPage(where, null, "page.md"); },
    "the page is of another run": (where) => { keepRun(where, "wave-1", { pages: ["page.md"] }); keepRun(where, "wave-0", { last: 20 * DAY }); keepPage(where, "wave-0", "page.md"); },
    "the run's plan is gone": (where) => keepRun(where, "wave-1", { pages: ["page.md"], withoutPlan: true }),
  };
  for (const [why, made] of Object.entries(NOT_OFFERED)) {
    test(`it is not told where nothing can be gone on from: ${why}`, async () => {
      const where = world();
      made(where);
      const [runs, ...rest] = await heardIn(where);
      expect(runs).toContain("wave-1");
      expect(rest).toEqual([DECISIONS]);
    });
  }
  test("where the run's plan cannot be read, it is told that nobody can say whether it can be gone on with", async () => {
    const where = world();
    keepRun(where, "wave-1", { pages: ["page.md"] });
    chmodSync(join(where.project, "wave-1.plan.md"), 0);
    expect(await heardIn(where)).toEqual([openRuns(false, ["wave-1"]), DECISIONS, wordingOfMessage({ message: "handoff-not-known", facts: { run: "wave-1", page: join(where.project, "page.md") } })]);
    chmodSync(join(where.project, "wave-1.plan.md"), 0o600);
    expect(await heardIn(where)).toEqual([openRuns(false, ["wave-1"]), DECISIONS, handedOn(where, "wave-1", "page.md", false)]);
  });
});

describe("a page that cannot be read", () => {
  test("that is told, and the rest with it", async () => {
    const where = world();
    keepRun(where, "wave-1", { pages: ["page.md"] });
    chmodSync(join(where.project, "page.md"), 0);
    expect(await heardIn(where)).toEqual([openRuns(false, ["wave-1"]), DECISIONS, notRead(`it cannot be told what stands at ${join(where.project, "page.md")}: EACCES`)]);
  });
});

describe("agents-of-earlier-sessions", () => {
  test("those other sessions left open are told of, and neither a closed one nor one of the session's own is", async () => {
    const where = world();
    keepSession(where, ME, ACTIVE, started("own"));
    keepSession(where, OTHER, ACTIVE, started("closed"), ended("closed"));
    expect(await heardIn(where)).toEqual([DECISIONS]);
    keepSession(where, OTHER, started("left"), started("left-too"));
    expect(await heardIn(where)).toEqual([agentsLeft(2, OTHER), DECISIONS]);
  });
  test("they are told of after the run", async () => {
    const where = world();
    keepSession(where, ME, ACTIVE);
    keepRun(where, "mine", { by: ME, step: 4, pages: ["page.md"] });
    keepSession(where, OTHER, ACTIVE, started("left"));
    expect(await heardIn(where)).toEqual([own("mine", 4), agentsLeft(1, OTHER), DECISIONS, handedOn(where, "mine", "page.md")]);
  });
  test("a session that a clear began hears of those the one before it left", async () => {
    const where = world();
    keepSession(where, OTHER, ACTIVE, started("left"));
    keepRun(where, "wave-1", { by: OTHER });
    expect(await heardIn(where, "clear")).toEqual([openRuns(false, ["wave-1"]), agentsLeft(1, OTHER), DECISIONS]);
  });
});

describe("what could not be read", () => {
  test("a damaged line in the session's own record is told, and the session is as active as the sound ones say", async () => {
    for (const isActive of [true, false]) {
      const where = world();
      keepRun(where, "wave-1");
      keepSession(where, OTHER, ACTIVE, started("left"));
      keepLines(where, [...(isActive ? [lineOf(ago(600), ACTIVE, ME)] : []), "{}"], ME);
      expect(await heardIn(where)).toEqual([openRuns(isActive, ["wave-1"]), DECISIONS, notRead(`sessions/${ME}/record.jsonl is damaged at line ${isActive ? 4 : 2}`)]);
    }
  });
  test("its own run is told of all the same", async () => {
    const where = world();
    keepRun(where, "mine", { by: ME, step: 4 });
    keepLines(where, [lineOf(ago(600), ACTIVE, ME), "{}"], ME);
    expect(await heardIn(where)).toEqual([own("mine", 4), DECISIONS, notRead(`sessions/${ME}/record.jsonl is damaged at line 4`)]);
  });
  test("a run that cannot be read is named, and the others are told of", async () => {
    const where = world();
    for (const run of ["a-damaged", "b-whole"]) keepRun(where, run);
    writeFileSync(keptAt(where, runRecord.place, { run: "a-damaged" }), "{}\n");
    expect(await heardIn(where)).toEqual([openRuns(false, ["b-whole"]), DECISIONS, wordingOfMessage({ message: "runs-not-read", facts: { runs: ["runs/a-damaged/record.jsonl is damaged at line 1"] } })]);
  });
  test("with a store that cannot be read at all the line on decisions is told, and every part that is missing", async () => {
    const where = world();
    keepSession(where, ME, ACTIVE);
    keepRun(where, "mine", { by: ME });
    const kept = dirname(dirname(dirname(keptAt(where, sessionRecord.place, { session: ME }))));
    const folders = [join(kept, "sessions"), join(kept, "runs")];
    for (const folder of folders) chmodSync(folder, 0);
    const heard = await heardIn(where);
    for (const folder of folders) chmodSync(folder, 0o700);
    expect(heard).toEqual([DECISIONS, wordingOfMessage({ message: "runs-not-read", facts: { runs: ["the runs of the project could not be listed: EACCES"] } }), notRead(`sessions/${ME}/record.jsonl was not read: unread`, "the sessions of the project could not be listed: EACCES")]);
    expect(await heardIn(where)).toHaveLength(2);
  });
});

describe("whose session it is", () => {
  test("the event names it, and an environment that names the one before the clear is not asked", async () => {
    const where = world();
    keepSession(where, OTHER, ACTIVE);
    keepRun(where, "wave-1", { by: OTHER });
    await using claude = session(SHIPPED, { session: ME, coreSession: OTHER }, where);
    expect((await claude.happened("SessionStart", "clear", {})).context).toEqual([`${openRuns(false, ["wave-1"])}\n\n${DECISIONS}`]);
  });
  test("nothing is recorded: what the session and the run held, they hold", async () => {
    const where = world();
    keepSession(where, ME, ACTIVE);
    keepRun(where, "mine", { by: ME, pages: ["page.md"] });
    const files = [keptAt(where, sessionRecord.place, { session: ME }), keptAt(where, runRecord.place, { run: "mine" })];
    const texts = (): readonly string[] => files.map((file) => readFileSync(file, "utf8"));
    const before = texts();
    expect(await heardIn(where)).toHaveLength(3);
    expect(texts()).toEqual(before);
    expect(await heardIn(world(), "clear", OTHER)).toEqual([DECISIONS]);
    expect(existsSync(keptAt(where, sessionRecord.place, { session: OTHER }))).toBe(false);
  });
});

// ---- beside the shell

/** Which parts a session hears. */
interface Told {
  readonly decisions: boolean;
  /** The run it is bound to, or that runs are open. */
  readonly run: "own" | "open" | "nothing";
  readonly handoff: boolean;
  readonly agents: boolean;
}
interface Case {
  readonly way: Way;
  readonly is: "inactive" | "active" | "directing";
  readonly open: 0 | 1 | 2;
  readonly page: "none" | "there" | "gone" | "of no form";
  /** Whether another session left an agent open. */
  readonly left: boolean;
}
const CASES: readonly Case[] = WAYS.flatMap((way) => (["inactive", "active", "directing"] as const).flatMap((is) => ([0, 1, 2] as const).flatMap((open) => (["none", "there", "gone", "of no form"] as const).flatMap((page) =>
  [false, true].filter((left) => (open > 0 || (page === "none" && is !== "directing")) && (way === "clear" || (open < 2 && left))).map((left) => ({ way, is, open, page, left }))))));
/** What ours says beside the shell. Every one of these says more than the shell, and never less. */
function instead({ is, open, page, left }: Case, shell: Told): Told {
  // The shell puts the line on the handoff in place of the one on the open runs. Here both are told.
  const run = open === 1 && page === "there" && is === "inactive" ? "open" : shell.run;
  // The shell ends before it looks at other sessions, where runs are open and the session is not active.
  return { ...shell, run, agents: shell.agents || (is === "inactive" && open > 0 && left) };
}
const PAGE = "page.md";

describe("beside the shell", () => {
  let asked: Promise<readonly Compared<Case, Told>[]> | undefined;
  const shell = (): Promise<readonly Compared<Case, Told>[]> => (asked ??= shellAnswers<Case, Told>({
    commit: FINAL_BUILD, load: [], inputs: CASES, parts: 2,
    ask: `
      git init -q .
      mkdir -p .bionic/tmp
      page() {
        local plan="$PWD/.bionic/docs/plans/$1.plan.md" log
        mkdir -p "\${plan%/*}"
        printf -- '---\\ncanonical_sdlc_version: 15\\n---\\n' > "$plan"
        log="$(. "$SHELL_TREE/tests/lib/run-log.sh"; run_log "$plan")" && [ -n "$log" ] || { echo "no log"; return; }
        mkdir -p "\${log%/*}"
        printf 'run/v1|ev=step|n=4|at=2026-10-04T00:00:00Z\\n' > "$log"
        [ "$2" = none ] || printf 'run/v1|ev=handoff|path=${PAGE}|at=2026-10-04T00:01:00Z\\n' >> "$log"
      }
      [ "$2" -lt 2 ] || page wave-2 none
      [ "$2" -lt 1 ] || { touch -t 202001010000 .bionic/docs/plans/wave-2.plan.md 2>/dev/null; page wave-1 "$3"; }
      case "$3" in there) printf 'bionic-handoff/v1\\n# Handoff\\n' > ${PAGE} ;; "of no form") printf '# Notes\\n' > ${PAGE} ;; esac
      case "$1" in
        active) printf 'plan=none\\n' > .bionic/tmp/engaged-${ME}.state ;;
        directing) printf 'plan=%s\\n' "$PWD/.bionic/docs/plans/wave-1.plan.md" > .bionic/tmp/engaged-${ME}.state ;;
      esac
      [ "$4" = no ] || printf 'roster-state/v1|status=identified|name=w|agent_id=aw-1|tool_use_id=tu1\\n' > .bionic/tmp/roster-${OTHER}.state
      jq -c --arg folder "$PWD" '.cwd = $folder' | env -u CLAUDE_PROJECT_DIR -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CONFIG_DIR bash "$SHELL_TREE/hooks/session-start.sh"`,
    given: ({ way, is, open, page, left }) => ({ args: [is, String(open), page, left ? "yes" : "no"], input: JSON.stringify({ session_id: ME, hook_event_name: "SessionStart", source: way }) }),
    read: ({ out, err }) => {
      if (out.includes("no log")) throw new Error(`the shell did not get that far: ${out}${err}`);
      const lines = out.split("\n");
      const some = (form: RegExp): boolean => lines.some((line) => form.test(line));
      return {
        decisions: lines[0] === "bionic: any decision or choice between approaches you put to the user goes through the bionic:decision skill — invoke it.",
        run: some(/^bionic: bound to plans\/wave-1\.plan\.md — current: 4$/) ? "own" : some(/open runs? exists? here|^ {2}plans\/wave-/) ? "open" : "nothing",
        handoff: some(/^bionic: resume with: bash .*session-poker\.sh resume .*page\.md$/), agents: some(/^predecessor rosters:$/) && some(/ — 1 open row\(s\) — /),
      };
    },
  }));
  /** The same world on this side. */
  function prepared({ is, open, page, left }: Case): World {
    const where = world();
    if (is !== "inactive") keepSession(where, ME, ACTIVE);
    if (open > 1) keepRun(where, "wave-2", { last: 2 * DAY });
    if (open > 0) keepRun(where, "wave-1", { step: 4, pages: page === "none" ? [] : [PAGE], ...(is === "directing" ? { by: ME } : {}) });
    if (page === "gone" && open > 0) unlinkSync(join(where.project, PAGE));
    if (page === "of no form") writeFileSync(join(where.project, PAGE), "# Notes\n");
    if (left) keepSession(where, OTHER, ACTIVE, started("left"));
    return where;
  }
  test("the shell speaks of each part in some case, and is silent of it in another", async () => {
    const told = (await shell()).map(({ value }) => value);
    expect(new Set(told.map(({ run }) => run))).toEqual(new Set(["own", "open", "nothing"]));
    for (const part of ["handoff", "agents"] as const) expect(new Set(told.map((one) => one[part]))).toEqual(new Set([true, false]));
  }, 400_000);
  CASES.forEach((made, at) => {
    const { way, is, open, page, left } = made;
    test(`after a ${way}, ${is}, ${open} open, page ${page}${left ? ", an agent left open" : ""}: the session hears of the same`, async () => {
      const answer = (await shell())[at];
      if (answer === undefined) throw new Error("the shell did not answer");
      expect(answer.input).toEqual(made);
      const where = prepared(made);
      const heard = await heardIn(where, way);
      const ours: Told = {
        decisions: heard.includes(DECISIONS), run: heard.includes(own("wave-1", 4)) ? "own" : heard.some((line) => /runs? (is|are) open in this project/.test(line)) ? "open" : "nothing",
        handoff: heard.includes(handedOn(where, "wave-1", PAGE, is !== "inactive")), agents: heard.includes(agentsLeft(1, OTHER)),
      };
      expect(ours).toEqual(instead(made, answer.value));
      expect(answer.value.decisions).toBe(true);
    }, 400_000);
  });
});
