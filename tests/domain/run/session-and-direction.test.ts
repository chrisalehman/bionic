// Which run a call belongs to and which session directs a run, what a session is told of the project's runs, and what stands on a run by
// the principal's direction.
import "../../preload.ts";
import { describe, expect, test } from "bun:test";
import { DAY, secondsOf, type Timestamp, timestampAt } from "../../../payload/ts/core/time.ts";
import {
  abandonedRunIsNotResumed, type BesideAnEarlierRun, callHasAnOpenRun, directionHasWords, earlierRunsAreTold, haltStandsToBeEnded, instructionStands, isPlanOfARun, movingARunAsks, namedRunIsOfTheProject, nameOfARun,
  noRunBesideAnOpenEarlierOne, openRunsAreTold,
  runCanBeRead, runNameIsFree, runOfACall, runOfAReading, runOfATypedCommand, sessionDirectsOneOpenRun, sessionHearsItsOpening, sessionIsToldItsRun, severalStepsAreOnlyTried, whoTakesItBack, yesCoversTheMove,
} from "../../../payload/ts/domain/run/rules.ts";
import { openAmong } from "../../../payload/ts/domain/run/session.ts";
import type { DirectedRun, Instruction, RunsSeen, SeenRun } from "../../../payload/ts/domain/run/types.ts";
import { wordings } from "../../../payload/ts/messages/rules/run.ts";
import { idOf } from "../../formats/samples.ts";
import { some } from "../../support/seeded.ts";
import { valueOf } from "../../support/value-of.ts";

const ago = (seconds: number, from: Timestamp): Timestamp => valueOf(timestampAt(secondsOf(from) - seconds));
const NOW = valueOf(timestampAt(1_798_800_000));

const A = idOf("run", "payments");
const B = idOf("run", "refunds");
const C = idOf("run", "invoices");
const mine = idOf("session", "s-1");
const other = idOf("session", "s-2");
const closed = (how: "finished" | "abandoned"): DirectedRun["closed"] => ({ at: NOW, how, reason: null });
const run = (name: typeof A, orchestrator: DirectedRun["orchestrator"] = mine, end: DirectedRun["closed"] = null): DirectedRun => ({ run: name, orchestrator, closed: end });
const one = (name: typeof A) => ({ found: "one", run: name }) as const;
const none = { found: "none" } as const;

describe("run-of-a-call", () => {
  const byMainThread = (runs: readonly DirectedRun[], last: typeof A | null = null) => runOfACall.decide({ by: "session", session: mine, last, runs });

  test("a call of the main thread belongs to the open run its session directs, and with two sessions each has its own", () => {
    const runs = [run(B, other), run(A)];
    expect(byMainThread(runs)).toEqual(one(A));
    expect(runOfACall.decide({ by: "session", session: other, last: null, runs })).toEqual(one(B));
  });

  test("a session no run names has none, though the project has one open run and the session worked on it last", () => {
    expect(byMainThread([run(A, other)], A)).toEqual(none);
    expect(byMainThread([run(A, null)], A)).toEqual(none);
    expect(byMainThread([], A)).toEqual(none);
  });

  test("a session keeps the run it worked on last once that is closed, and never an older one or another session's", () => {
    const over = [run(A, mine, closed("finished")), run(B, mine, closed("abandoned")), run(C, other)];
    expect(byMainThread(over, B)).toEqual(one(B));
    expect(byMainThread(over, A)).toEqual(one(A));
    expect(byMainThread(over)).toEqual(none);
    expect(byMainThread([...over, run(C)], B)).toEqual(one(C));
  });

  test("where the records name one session for two open runs, neither is taken, whichever was worked on last", () => {
    expect(byMainThread([run(B), run(A), run(C, other)], A)).toEqual({ found: "several", runs: [A, B] });
  });

  test("an agent's call belongs to the run of the entry it is joined to, and without one to none", () => {
    expect(runOfACall.decide({ by: "agent", entryRun: B })).toEqual(one(B));
    expect(runOfACall.decide({ by: "agent", entryRun: null })).toEqual(none);
  });

  test("the open runs of a project are those of every session and of none, and no closed one", () => {
    expect(openAmong([run(A), run(B, other), run(C, null), run(C, mine, closed("finished")), run(B, null, closed("abandoned"))])).toEqual([A, B, C]);
    expect(openAmong([run(A, mine, closed("finished"))])).toEqual([]);
  });
  test("the order in which the runs are found decides nothing", () => {
    const answers = some(36, 200, (pick, below) => {
      const runs = [run(A, pick([mine, other])), run(B, pick([mine, other])), run(C, pick([mine, other, null]))];
      const from = below(3);
      return [byMainThread(runs), byMainThread([...runs.slice(from), ...runs.slice(0, from)].toReversed())] as const;
    });
    for (const [found, again] of answers) expect(again).toEqual(found);
    expect(new Set(answers.map(([{ found }]) => found))).toEqual(new Set(["none", "one", "several"]));
  });
});

describe("run-of-a-reading", () => {
  test("a run that is named is the one, also for a session that has its own", () => {
    expect(runOfAReading.decide({ named: B, own: one(A), open: [A, C] })).toEqual(one(B));
  });
  test("with none named it is the caller's own, also where that is closed and another is open", () => {
    expect(runOfAReading.decide({ named: null, own: one(A), open: [B] })).toEqual(one(A));
    expect(runOfAReading.decide({ named: null, own: { found: "several", runs: [A, B] }, open: [A, B, C] })).toEqual({ found: "several", runs: [A, B] });
  });
  test("with none named and none of its own it is the project's one open run, and of several their list", () => {
    expect(runOfAReading.decide({ named: null, own: none, open: [C] })).toEqual(one(C));
    expect(runOfAReading.decide({ named: null, own: none, open: [C, A] })).toEqual({ found: "several", runs: [C, A].toSorted() });
    expect(runOfAReading.decide({ named: null, own: none, open: [] })).toEqual(none);
  });
});

describe("who directs a run", () => {
  test("session-directs-one-open-run refuses a second run and names the open one", () => {
    const runs = [run(A), run(B, other), run(C, mine, closed("finished"))];
    expect(sessionDirectsOneOpenRun.consult({ session: mine, asked: B, runs })).toEqual({ rule: "session-directs-one-open-run", says: "refuse", facts: { asked: "refunds", open: ["payments"] } });
    expect(sessionDirectsOneOpenRun.decide({ session: mine, asked: idOf("run", "new"), runs })).toEqual({ asked: "new", open: ["payments"] });
    expect(wordings["session-directs-one-open-run"]({ asked: "refunds", open: ["payments"] })).toContain("directs payments");
  });
  test("session-directs-one-open-run lets pass the run it holds, one after its own is closed, and one in another session", () => {
    const runs = [run(A), run(B, other)];
    expect(sessionDirectsOneOpenRun.decide({ session: mine, asked: A, runs })).toBeNull();
    expect(sessionDirectsOneOpenRun.decide({ session: mine, asked: B, runs: [run(A, mine, closed("finished")), run(B, other)] })).toBeNull();
    expect(sessionDirectsOneOpenRun.decide({ session: idOf("session", "s-3"), asked: C, runs })).toBeNull();
  });

  test("moving-a-run-asks asks where another session directs the run, and lets pass where none or this one does", () => {
    expect(movingARunAsks.consult({ session: mine, run: run(A, other) })).toEqual({ rule: "moving-a-run-asks", says: "ask", facts: { run: "payments", from: "s-2" } });
    expect(wordings["moving-a-run-asks"]({ run: "payments", from: "s-2" })).toBe("The run payments is directed by the session s-2. Move it to this session? From then on this session alone directs it.");
    expect(movingARunAsks.decide({ session: mine, run: run(A, null) })).toBeNull();
    expect(movingARunAsks.decide({ session: mine, run: run(A) })).toBeNull();
  });

  test("yes-covers-the-move refuses to take a run from a session the principal was not asked about, and another run than they were asked about", () => {
    const words = wordings["yes-covers-the-move"];
    const refused = (from: typeof mine | null, put: { readonly run: typeof A; readonly from: typeof mine } | null, why: "not-asked" | "another-run" | "another-session", asked: string, says: string): void => {
      const facts = { run: "payments", why, from: from ?? "", asked };
      expect(yesCoversTheMove.consult({ run: A, from, put })).toEqual({ rule: "yes-covers-the-move", says: "refuse", facts });
      expect(words(facts)).toContain(says);
      expect(words(facts)).toEndWith("Call the tool again: it asks them first.");
    };
    refused(other, null, "not-asked", "", "The session s-2 directs it, and the principal was not asked");
    refused(other, { run: A, from: idOf("session", "s-3") }, "another-session", "s-3", "The session s-2 directs it by now, and the principal was asked to take it from s-3");
    refused(other, { run: B, from: other }, "another-run", "refunds", "asked about the run refunds");
    refused(null, { run: B, from: other }, "another-run", "refunds", "asked about the run refunds");
  });
  test("yes-covers-the-move lets pass a move as it was put, and a run that is taken from no session", () => {
    expect(yesCoversTheMove.decide({ run: A, from: other, put: { run: A, from: other } })).toBeNull();
    expect(yesCoversTheMove.decide({ run: A, from: null, put: null })).toBeNull();
    expect(yesCoversTheMove.decide({ run: A, from: null, put: { run: A, from: other } })).toBeNull();
  });

  test("name-of-a-run: the name of the plan's file, an epic's of its folder, with a hyphen for what no name has", () => {
    for (const [plan, name, folder] of [
      ["/p/.bionic/docs/plans/payments.plan.md", "payments", "payments"],
      ["/p/.bionic/docs/plans/epic-24/wave-03.plan.md", "wave-03", "wave-03"],
      ["/p/.bionic/docs/plans/epic-24/epic.plan.md", "epic-24", "epic-24"],
      // Only in a folder of the plans is it an epic's.
      ["/p/.bionic/docs/incidents/2026/epic.plan.md", "epic", "epic"],
      ["/p/.bionic/docs/plans/epic.plan.md", "epic", "epic"],
      ["/p/.bionic/docs/plans/v3.0 überall.plan.md", "v3-0--berall", "v3.0 überall"],
      [`/p/${"a".repeat(129)}.plan.md`, null, "a".repeat(129)],
      ["/p/.plan.md", null, ""],
    ] as const) expect([plan, nameOfARun.decide(plan)]).toEqual([plan, { run: name === null ? null : idOf("run", name), folder }]);
  });

  test("run-of-a-typed-command: the plan or the page that alone follows the command, and with other words none", () => {
    for (const [said, named] of [
      ["/bionic:canonical-sdlc plans/a/one.plan.md", { plan: "plans/a/one.plan.md" }], ["/canonical-sdlc   /p/one.plan.md \n", { plan: "/p/one.plan.md" }],
      ["/bionic:canonical-sdlc record/handoffs/one.md", { handoff: "record/handoffs/one.md" }],
      ["/bionic:canonical-sdlc", null], ["/bionic:canonical-sdlc  ", null], ["/bionic:canonical-sdlc go", null],
      ["/bionic:canonical-sdlc go on with one.plan.md", null], ["/bionic:canonical-sdlc one.plan.md now", null], ["/bionic:canonical-sdlc one.plan.md\ntwo.plan.md", null],
    ] as const) expect([said, runOfATypedCommand.decide(said)]).toEqual([said, named]);
  });

  test("run-name-is-free refuses a name that another run has and a file that gives none, and lets pass any other", () => {
    const words = wordings["run-name-is-free"];
    expect(runNameIsFree.consult({ plan: "/p/a/one.plan.md", run: idOf("run", "one"), taken: "/p/b/one.plan.md" })).toEqual({ rule: "run-name-is-free", says: "refuse", facts: { plan: "/p/a/one.plan.md", run: "one", taken: "/p/b/one.plan.md" } });
    expect(words({ plan: "/p/a/one.plan.md", run: "one", taken: "/p/b/one.plan.md" })).toContain("Its name would be one, which is that of the run of /p/b/one.plan.md");
    expect(runNameIsFree.decide({ plan: "/p/.plan.md", run: null, taken: null })).toEqual({ plan: "/p/.plan.md", run: "", taken: "" });
    expect(words({ plan: "/p/.plan.md", run: "", taken: "" })).toContain("gives none that a run may have");
    expect(runNameIsFree.decide({ plan: "/p/a/one.plan.md", run: idOf("run", "one"), taken: null })).toBeNull();
  });

  test("no-run-beside-an-open-earlier-one refuses a plan whose run 2.x left open and one where nobody can say so, and lets pass any other", () => {
    const words = wordings["no-run-beside-an-open-earlier-one"];
    const plan = "/p/plans/v2 fix.plan.md";
    const beside: BesideAnEarlierRun = { plan, isOfProject: true, here: [], earlier: { ok: true, value: ["another", "v2 fix"] }, beginAgain: false };
    const unread = { ok: false, error: { path: "/p/.git/x.keys", code: "EACCES" } } as const;
    expect(noRunBesideAnOpenEarlierOne.consult(beside)).toEqual({ rule: "no-run-beside-an-open-earlier-one", says: "refuse", facts: { plan, why: "open" } });
    expect(noRunBesideAnOpenEarlierOne.decide({ ...beside, here: [A] })).toEqual({ plan, why: "open" });
    expect(noRunBesideAnOpenEarlierOne.decide({ ...beside, earlier: unread })).toEqual({ plan, why: "not-read", path: "/p/.git/x.keys", cause: "EACCES" });
    for (const earlier of [beside.earlier, unread]) {
      for (const passes of [{ beginAgain: true }, { isOfProject: false }, { here: [A, idOf("run", "v2-fix")] }]) expect(noRunBesideAnOpenEarlierOne.decide({ ...beside, earlier, ...passes })).toBeNull();
    }
    expect(noRunBesideAnOpenEarlierOne.decide({ ...beside, earlier: { ok: true, value: ["v2-fix", "fix"] } })).toBeNull();
    for (const said of [words({ plan, why: "open" }), words({ plan, why: "not-read", path: "/p/.git/x.keys", cause: "EACCES" })]) for (const part of [plan, "bionic 2.x", "run_bind", "beginAgain"]) expect(said).toContain(part);
    expect(words({ plan, why: "not-read", path: "/p/.git/x.keys", cause: "EACCES" })).toContain("/p/.git/x.keys cannot be read (EACCES)");
  });

  test("named-run-is-of-the-project refuses what is none of the project's and lists the open ones", () => {
    expect(namedRunIsOfTheProject.consult({ named: "/else/plan.md", isOfProject: false, open: [B, A] })).toEqual({ rule: "named-run-is-of-the-project", says: "refuse", facts: { named: "/else/plan.md", open: ["payments", "refunds"] } });
    expect(namedRunIsOfTheProject.decide({ named: "payments", isOfProject: true, open: [] })).toBeNull();
    const words = wordings["named-run-is-of-the-project"];
    expect(words({ named: "x", open: ["payments", "refunds"] })).toContain("payments, refunds");
    expect(words({ named: "x", open: [] })).toContain("No run is open here");
  });

  test("abandoned-run-is-not-resumed refuses a run that was given up, and lets pass an open and a finished one", () => {
    expect(abandonedRunIsNotResumed.consult(run(A, other, closed("abandoned")))).toEqual({ rule: "abandoned-run-is-not-resumed", says: "refuse", facts: { run: "payments" } });
    expect(abandonedRunIsNotResumed.decide(run(A, other, closed("finished")))).toBeNull();
    expect(abandonedRunIsNotResumed.decide(run(A, other))).toBeNull();
    expect(wordings["abandoned-run-is-not-resumed"]({ run: "payments" })).toContain("payments");
  });
});

test("earlier-runs-are-told names the runs 2.x left open that none here has taken the place of, to a session that directs no open run", () => {
  const left = { session: mine, runs: [run(A, other), run(C, mine, closed("finished"))], here: [A, C], earlier: ["payments", "v2 fix", "wave.1"] };
  expect(earlierRunsAreTold.consult(left)).toEqual({ rule: "earlier-runs-are-told", says: "tell", facts: { plans: ["v2 fix", "wave.1"] } });
  expect(earlierRunsAreTold.decide({ ...left, here: [A, C, idOf("run", "v2-fix")] })).toEqual({ plans: ["wave.1"] });
  const tooLong = "w".repeat(129);
  expect(earlierRunsAreTold.decide({ ...left, earlier: ["payments", tooLong] })).toEqual({ plans: [tooLong] });
  for (const silent of [{ earlier: [] }, { earlier: ["payments"] }, { runs: [run(A, mine)] }]) expect(earlierRunsAreTold.decide({ ...left, ...silent })).toBeNull();
  const words = wordings["earlier-runs-are-told"];
  expect(words({ plans: ["v2 fix"] })).toStartWith("The run of the plan v2 fix was begun on bionic 2.x and left open: finish it on 2.x, or");
  expect(words({ plans: ["v2 fix", "wave.1"] })).toStartWith("The runs of these plans were begun on bionic 2.x and left open (v2 fix, wave.1): finish each on 2.x, or");
});

test("a run is begun for a plan in one of two folders of the documents, or in a folder of theirs, and for no other file", () => {
  const begins = (path: string): boolean => isPlanOfARun(path.split("/"));
  expect(["plans/a.plan.md", "plans/epic-1/a.plan.md", "incidents/a.plan.md"].map(begins)).toEqual([true, true, true]);
  expect(["a.plan.md", "plans", "plans/a.md", "plans/e/f/a.plan.md", "specs/a.plan.md", "record/plans/a.plan.md", ""].filter(begins)).toEqual([]);
});

describe("call-has-an-open-run", () => {
  const runs = [run(A), run(B, mine, closed("finished")), run(C, other)];
  test("it refuses a call of no run, of a closed one, of several and of one that is not found, each for its reason", () => {
    expect(callHasAnOpenRun.consult({ of: none, runs })).toEqual({ rule: "call-has-an-open-run", says: "refuse", facts: { why: "none", runs: [] } });
    expect(callHasAnOpenRun.decide({ of: one(B), runs })).toEqual({ why: "closed", runs: ["refunds"] });
    expect(callHasAnOpenRun.decide({ of: { found: "several", runs: [A, C] }, runs })).toEqual({ why: "several", runs: ["payments", "invoices"] });
    expect(callHasAnOpenRun.decide({ of: one(A), runs: [] })).toEqual({ why: "none", runs: ["payments"] });
  });
  test("it lets pass a call of an open run", () => {
    expect(callHasAnOpenRun.decide({ of: one(A), runs })).toBeNull();
  });
  test("each reason has its own words", () => {
    const words = wordings["call-has-an-open-run"];
    expect(words({ why: "none", runs: [] })).toContain("has no run");
    expect(words({ why: "closed", runs: ["refunds"] })).toContain("refunds is closed");
    expect(words({ why: "several", runs: ["payments", "invoices"] })).toContain("payments, invoices");
  });
});

describe("several-steps-are-only-tried", () => {
  test("it refuses several steps that are to be taken", () => {
    expect(severalStepsAreOnlyTried.consult({ steps: [5, 6], isOnlyTried: false })).toEqual({ rule: "several-steps-are-only-tried", says: "refuse", facts: { steps: ["5", "6"] } });
    expect(wordings["several-steps-are-only-tried"]({ steps: ["5", "6"] })).toContain("5, 6 are 2");
  });
  test("it lets pass one step, and several that are only tried", () => {
    expect(severalStepsAreOnlyTried.decide({ steps: [5], isOnlyTried: false })).toBeNull();
    expect(severalStepsAreOnlyTried.decide({ steps: [5], isOnlyTried: true })).toBeNull();
    expect(severalStepsAreOnlyTried.decide({ steps: [5, 6], isOnlyTried: true })).toBeNull();
  });
});

describe("session-hears-its-opening", () => {
  const core = (pid: number, secondsAgo = 9) => ({ pid, startedAt: ago(secondsAgo, NOW) });
  test("at the first turn of a core, whatever was started in others, one that had the same number before among them", () => {
    for (const before of [[], [core(1), core(2)], [core(7, 99)]]) expect(sessionHearsItsOpening.decide({ core: core(7), before })).toBe(true);
  });
  test("and not once a turn was started in it", () => {
    for (const before of [[core(7)], [core(1), core(7), core(2)]]) expect(sessionHearsItsOpening.decide({ core: core(7), before })).toBe(false);
  });
});

describe("what a session is told of the project's runs", () => {
  test("session-is-told-its-run names the open run and its step, says where the step is not known, and is silent with none", () => {
    const runs = [run(B, other), run(A), run(C, mine, closed("finished"))];
    expect(sessionIsToldItsRun.consult({ session: mine, runs, step: 4 })).toEqual({ rule: "session-is-told-its-run", says: "tell", facts: { directs: "one", run: "payments", step: 4 } });
    expect(sessionIsToldItsRun.decide({ session: mine, runs, step: 0 })).toEqual({ directs: "one", run: "payments", step: 0 });
    expect(sessionIsToldItsRun.decide({ session: mine, runs, step: null })).toEqual({ directs: "one", run: "payments", step: "not-known" });
    expect(sessionIsToldItsRun.decide({ session: idOf("session", "s-3"), runs, step: 4 })).toBeNull();
    const words = wordings["session-is-told-its-run"];
    expect(words({ directs: "one", run: "payments", step: 4 })).toContain("step 4");
    expect(words({ directs: "one", run: "payments", step: "not-known" })).toContain("could not be read");
  });
  test("session-is-told-its-run lists the open runs where the records name the session for several", () => {
    expect(sessionIsToldItsRun.decide({ session: mine, runs: [run(B), run(A), run(C, other)], step: 4 })).toEqual({ directs: "several", runs: ["payments", "refunds"] });
    expect(wordings["session-is-told-its-run"]({ directs: "several", runs: ["payments", "refunds"] })).toContain("several open runs (payments, refunds)");
  });

  const open = (name: typeof A, secondsAgo: number, orchestrator: SeenRun["orchestrator"] = other): SeenRun => ({ ...run(name, orchestrator), lastEntryAt: ago(secondsAgo, NOW) });
  const seen = (runs: readonly SeenRun[], change: Partial<RunsSeen> = {}): RunsSeen => ({ session: mine, active: true, runs, living: new Set(), now: NOW, ...change });
  const WEEK = 7 * DAY;

  test("open-runs-are-told is silent where none is open, and where the session directs one", () => {
    expect(openRunsAreTold.decide(seen([]))).toBeNull();
    expect(openRunsAreTold.decide(seen([open(A, 1), open(B, 1, mine)]))).toBeNull();
  });
  test("open-runs-are-told names the one open run however long it was quiet, and says whether the session is active", () => {
    expect(openRunsAreTold.consult(seen([open(A, 9 * WEEK)]))).toEqual({ rule: "open-runs-are-told", says: "tell", facts: { active: true, open: 1, named: ["payments"], held: [] } });
    expect(openRunsAreTold.decide(seen([open(A, 1)], { active: false }))).toEqual({ active: false, open: 1, named: ["payments"], held: [] });
  });
  test("open-runs-are-told names of several those of the last seven days, the latest first, and counts them all", () => {
    expect(openRunsAreTold.decide(seen([open(A, WEEK), open(B, WEEK + 1), open(C, 5)]))).toEqual({ active: true, open: 3, named: ["invoices", "payments"], held: [] });
    expect(openRunsAreTold.decide(seen([open(A, WEEK + 1), open(B, WEEK + 1)]))).toEqual({ active: true, open: 2, named: [], held: [] });
  });
  test("open-runs-are-told names eight at most, and two of one moment by their names", () => {
    const many = Array.from({ length: 10 }, (_, i) => open(idOf("run", `r${i}`), i < 9 ? 10 - i : 2));
    for (const runs of [many, many.toReversed()]) {
      expect(openRunsAreTold.decide(seen(runs))).toEqual({ active: true, open: 10, named: ["r8", "r9", "r7", "r6", "r5", "r4", "r3", "r2"], held: [] });
    }
  });
  test("open-runs-are-told says which of them a living session directs, and no dead one's", () => {
    const runs = [open(A, 1), open(B, 2, idOf("session", "s-3")), open(C, 3, null)];
    expect(openRunsAreTold.decide(seen(runs, { living: new Set([other, mine]) }))).toMatchObject({ named: ["payments", "refunds", "invoices"], held: ["payments"] });
  });
  /** What a session is told as it starts: of its own run, and of the project's. */
  const atStart = (runs: readonly DirectedRun[]) => [
    sessionIsToldItsRun.decide({ session: mine, runs, step: 4 }),
    openRunsAreTold.decide(seen(runs.map((one) => ({ ...one, lastEntryAt: NOW })))),
  ] as const;
  test("a session whose run is closed is not told that it directs it, but of the runs that are open", () => {
    const [own, others] = atStart([run(A, mine, closed("finished")), run(B, other)]);
    expect(own).toBeNull();
    expect(others).toMatchObject({ open: 1, named: ["refunds"] });
    expect(atStart([run(A, mine, closed("abandoned"))])).toEqual([null, null]);
  });
  test("while a run is open a session is told one of the two and never both, and with none open neither", () => {
    const ends = [null, closed("finished"), closed("abandoned")];
    const answers = some(37, 300, (pick) => {
      const runs = [A, B, C].map((name) => run(name, pick([mine, other, null]), pick(ends)));
      return { open: runs.filter((one) => one.closed === null), told: atStart(runs).filter((one) => one !== null) };
    });
    for (const { open: are, told } of answers) expect({ are, told: told.length }).toEqual({ are, told: are.length === 0 ? 0 : 1 });
    for (const count of [0, 1, 2]) expect(answers.some(({ open: are }) => are.filter(({ orchestrator }) => orchestrator === mine).length === count)).toBe(true);
  });
  test("the words name each run, those that are only counted, and whose they are", () => {
    const words = wordings["open-runs-are-told"];
    expect(words({ active: true, open: 1, named: ["payments"], held: ["payments"] })).toMatch(/One run is open.*payments.*living session directs/s);
    expect(words({ active: true, open: 1, named: ["payments"], held: [] })).not.toContain("living session directs");
    expect(words({ active: false, open: 3, named: ["payments", "refunds"], held: [] })).toMatch(/3 runs are open.*payments, refunds.*1 more.*not active/s);
    expect(words({ active: true, open: 2, named: [], held: [] })).toContain("2 runs are open");
  });
});

describe("what stands by the principal's direction", () => {
  const yes = { how: "permission-prompt", call: idOf("tool-call", "toolu_1") } as const;
  const instruction = (name: string, isSettled: boolean): Instruction => {
    const id = idOf("instruction", name);
    return { at: NOW, instruction: id, words: "do it", task: null, agent: null, own: null, direction: yes, shownTo: new Set(), settled: isSettled ? { at: NOW, instruction: id, how: "settled", home: null, direction: null } : null };
  };
  const I1 = idOf("instruction", "I1");
  const I2 = idOf("instruction", "I2");
  const standing = [instruction("I1", true), instruction("I2", false)];

  test("halt-stands-to-be-ended refuses where no halt stands, and lets pass where one does", () => {
    expect(haltStandsToBeEnded.consult({ run: A, halt: null })).toEqual({ rule: "halt-stands-to-be-ended", says: "refuse", facts: { run: "payments" } });
    expect(haltStandsToBeEnded.decide({ run: A, halt: { at: NOW, words: "stop", direction: yes } })).toBeNull();
    expect(wordings["halt-stands-to-be-ended"]({ run: "payments" })).toContain("no halt stands on the run payments");
  });

  test("instruction-stands refuses one that does not stand, and to settle one that is settled", () => {
    expect(instructionStands.consult({ instruction: idOf("instruction", "I3"), how: "withdrawn", standing })).toEqual({ rule: "instruction-stands", says: "refuse", facts: { instruction: "I3", how: "withdrawn", standing: ["I1", "I2"] } });
    expect(instructionStands.decide({ instruction: I1, how: "settled", standing })).toEqual({ instruction: "I1", how: "settled", standing: ["I2"] });
    expect(wordings["instruction-stands"]({ instruction: "I1", how: "settled", standing: ["I2"] })).toContain("I2");
    expect(wordings["instruction-stands"]({ instruction: "I1", how: "withdrawn", standing: [] })).toContain("On this run none does");
  });
  test("instruction-stands lets one that stands be taken back, a settled one too, and one not settled be settled", () => {
    expect(instructionStands.decide({ instruction: I1, how: "withdrawn", standing })).toBeNull();
    expect(instructionStands.decide({ instruction: I2, how: "withdrawn", standing })).toBeNull();
    expect(instructionStands.decide({ instruction: I2, how: "settled", standing })).toBeNull();
  });

  test("direction-has-words refuses a halt and an instruction that say nothing, and lets pass one that says something", () => {
    expect(directionHasWords.consult({ given: "halt", words: " \t\n" })).toEqual({ rule: "direction-has-words", says: "refuse", facts: { given: "halt" } });
    expect(directionHasWords.decide({ given: "instruction", words: "" })).toEqual({ given: "instruction" });
    expect(directionHasWords.decide({ given: "halt", words: "-" })).toBeNull();
    expect(wordings["direction-has-words"]({ given: "halt" })).toContain("halt");
  });

  test("who-takes-it-back: the principal a halt, the orchestrator an instruction, and nobody an action done by hand", () => {
    expect((["halt-given", "instruction-given", "manual-action"] as const).map((kind) => whoTakesItBack.decide(kind))).toEqual(["principal", "orchestrator", "nobody"]);
  });

  test("run-can-be-read refuses what rests on a run whose plan is gone", () => {
    expect(runCanBeRead.decide({ run: A, record: "read", plan: "absent" })).toEqual({ run: "payments", record: "read", plan: "absent" });
    expect(wordings["run-can-be-read"]({ run: "payments", record: "read", plan: "absent" })).toContain("on its plan, which is not there");
  });
});
