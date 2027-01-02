// The tool that writes the page another session goes on from, called as Claude calls it: the page it writes and what of the work stands on
// it, the run's entry that leads to the page, the page taken up again by the one reader of it, each call that is refused, and the same
// call after the core was ended.
import "../preload.ts";
import { describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, readdirSync, readFileSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { worktreeOwner } from "../../payload/ts/formats/records/worktree-owner.ts";
import { RULINGS_LISTED, stateOfAHandoff } from "../../payload/ts/messages/tell/handoff.ts";
import { handedPage } from "../../payload/ts/operations/handoffs.ts";
import { localMoment } from "../../payload/ts/system/clock.ts";
import { idOf } from "../formats/samples.ts";
import { session, SHIPPED, storeOf, type World } from "../start/planted.ts";
import type { Called, ClaudeCode } from "../stub/claude-code.ts";
import { codeHost, git } from "../support/host.ts";
import { keepJoin, keepLines, keptAt, lineOf, SESSION } from "../support/recorded-session.ts";
import { at } from "../support/rule-cases.ts";
import { approvalOfPlan, beginRun, committed, keepBrief, keepInRun, keepWorktree, planAt, put, repositoryWorld, RUN, runEntriesOf } from "../support/run-on-disk.ts";

const LIMIT = 60_000;
/** A session that directs no run. */
const OTHER = "7b8e2f1a-1111-4222-8333-444455556666";
const PAGES = ".bionic/docs/record/handoffs";
const PLAN = (base: string): string => [
  "---", "canonical_sdlc_version: 15", "scale: wave", "rigor: double", "working-branch: main", "integration-branch: trunk", `base-sha: ${base}`, "---", "## Tasks", "",
  "| id | step | kind | task | deps | size | serves | files | artifact |", "| --- | --- | --- | --- | --- | --- | --- | --- | --- |",
  "| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T2 | 4 | build | Plant the reeds | - | 30 | - | b.ts | - |", "| T3 | 4 | build | Build the jetty | - | 30 | - | c.ts | - |", "",
].join("\n");
const T = (id: string) => idOf("task", id);
/** A project whose run is at step 4: one task landed, one at work in a worktree with its agent, one not begun. */
function atWork(): World {
  const one = repositoryWorld();
  const head = git(one.project, "rev-parse", "HEAD");
  beginRun(one, at(0), PLAN(head));
  keepInRun(one, at(1), [
    ...approvalOfPlan(one), { kind: "step-taken", step: 4 }, { kind: "task-started", task: T("T1"), worktree: null }, { kind: "landed", task: T("T1"), commit: idOf("commit", head), how: "queue" },
    { kind: "task-started", task: T("T2"), worktree: idOf("worktree", "w2") }, { kind: "open-question-asked", question: idOf("open-question", "q1"), words: "How deep is the pond to be?", about: null },
  ]);
  keepWorktree(one, "w2", "reeds", at(1));
  keepBrief(one, "b2", "Expected artifact: .bionic/docs/record/T2.md", "Progress artifact: .bionic/docs/record/T2.progress.md", "Cadence: 15 min");
  keepLines(one, [
    lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" }), lineOf(at(0), { kind: "session-plan-set", plan: planAt(one), run: idOf("run", RUN) }),
    lineOf(at(1), { kind: "agent-started", agentCall: idOf("tool-call", "toolu_reeds"), name: "reeds", role: "bionic:implementor", run: idOf("run", RUN), task: T("T2"), worktree: idOf("worktree", "w2"), brief: idOf("document", "b2") }),
  ]);
  keepJoin(one, "toolu_reeds", "a0000000000000002", at(2));
  return one;
}
/** The tests have the zone UTC, which is that of the moments they name, and so has the program they start. */
const claudeIn = (one: World, id = SESSION): ClaudeCode => session(SHIPPED, { session: id, env: { TZ: "UTC" } }, one);
const SAID = [
  { heading: "summary", text: "- doing: the pond\n- learned: reeds need shade\n- open: the depth\n- first: ask for the depth" },
  { heading: "findings", text: "- the water is hard, by docs/water.md:12\n- frogs came" },
  { heading: "next", text: "- Ask how deep it is to be.\n- Dig on." },
];
const handedOn = (claude: ClaudeCode, given: Readonly<Record<string, unknown>> = {}): Promise<Called> => claude.call(`${OWN_TOOL}handoff_write`, { sections: SAID, ...given });
const pagesOf = ({ project }: World): readonly string[] => (existsSync(join(project, PAGES)) ? readdirSync(join(project, PAGES)).filter((name) => name.endsWith(".md")) : []);
/** The one page that was written, by its whole path and its text. */
function pageOf(one: World): { readonly path: string; readonly text: string } {
  const [name, ...others] = pagesOf(one);
  if (name === undefined || others.length > 0) throw new Error(`there is not one page: ${pagesOf(one).join(", ")}`);
  const path = join(one.project, PAGES, name);
  return { path, text: readFileSync(path, "utf8") };
}
/** The lines under a heading of the page. */
function under(text: string, heading: string): readonly string[] {
  const lines = text.split("\n");
  const from = lines.indexOf(heading);
  if (from < 0) throw new Error(`the page has no ${heading}`);
  return lines.slice(from + 1, lines.indexOf("", from));
}

describe("a page of a run", () => {
  test("it holds what the session wrote and what bionic read, the run's record leads to it, and the reader of pages takes it up", async () => {
    const one = atWork();
    writeFileSync(join(one.project, "loose.txt"), "x");
    await using claude = claudeIn(one);
    const made = await handedOn(claude, { purpose: "finish the pond" });
    const { path, text } = pageOf(one);
    expect(made.result).toEqual({ text: `/bionic:canonical-sdlc ${path}`, failed: false });
    expect(path).toMatch(/\/\d{4}-\d\d-\d\d-wave-1\.md$/);
    expect(text.trimEnd().split("\n").at(-1)).toBe(`/bionic:canonical-sdlc ${path}`);
    expect(text).toMatch(/^Handoff · project · [A-Z][a-z]+day \d{1,2}:\d\d [AP]M · wave-1 · for finish the pond$/m);
    expect(under(text, "Summary")).toEqual(["- Doing: the pond", "- Learned: reeds need shade", "- Open: the depth", "- First: ask for the depth", "- Step: 4"]);
    expect(under(text, "Findings")).toEqual(["- the water is hard, by docs/water.md:12", "- frogs came — unverified"]);
    expect(under(text, "Next")).toEqual(["1. Ask how deep it is to be.", "2. Dig on."]);
    expect(under(text, "Goal")).toEqual(["- none."]);

    const head = git(one.project, "rev-parse", "HEAD").slice(0, 12);
    const [status, ...state] = under(text, "State");
    expect(status).toMatch(/^- Status: wave-1: 1 of 3 tasks landed · 1 question on the principal · 0 on the run's own record · /);
    const [monitor, ...stands] = state.toReversed();
    expect(monitor).toMatch(/^- Monitor: /);
    expect(stands.toReversed()).toEqual([
      "- Questions open to the principal (1):", `  - “How deep is the pond to be?” (q1, put ${localMoment(at(1))}). It waits for the principal. It holds nothing back.`,
      "- Branch: main", `- Head: ${head}`, "- Uncommitted (1):", "  - loose.txt · untracked",
      "- Agents (1), open on this session's list:",
      `  - reeds · bionic:implementor · at work · brief: .bionic/state/runs/wave-1/b2/document.md · progress: .bionic/docs/record/T2.progress.md`,
      "- Running: none", "- Plan: .bionic/docs/plans/a.plan.md", "- Step: 4", `- Working branch: main at ${head}`, "- Integration branch: trunk, of which git knows no commit here",
      "- Open tasks (2):", "  - T2 · at work · agent: reeds · worktree: .worktrees/w2", "  - T3 · not begun · agent: none · worktree: none",
    ]);

    expect(runEntriesOf(one).at(-1)).toEqual({ kind: "handoff-written", page: path });
    expect(await handedPage(path, await storeOf(one))).toMatchObject({ page: { page: { run: RUN, closed: null, isPlanThere: true } }, run: { orchestrator: SESSION } });
  }, LIMIT);
});

const DECISION: ReturnType<typeof runEntriesOf>[number] = { kind: "decision-put", decision: idOf("decision", "D1"), question: "Which form has the pond?", options: ["round", "square"], recommended: "round", whole: null };

describe("the forms a page has", () => {
  test("a session that directs no run writes a page of none, named for its purpose, and no run is told of it", async () => {
    const one = repositoryWorld();
    await using claude = claudeIn(one);
    const made = await handedOn(claude, { purpose: "Look at the frogs!" });
    const { path, text } = pageOf(one);
    expect(made.result).toEqual({ text: `Read ${path} whole, then do Next 1.`, failed: false });
    expect(path).toMatch(/\/\d{4}-\d\d-\d\d-look-at-the-frogs\.md$/);
    expect(under(text, "Summary")).not.toContain("- Step: 4");
    expect(under(text, "State").filter((line) => /^- (?:Branch|Agents|Plan|Step|Open tasks)/.test(line))).toEqual(["- Branch: main", "- Agents: none"]);
    expect(await handedPage(path, await storeOf(one))).toMatchObject({ page: { page: { run: null } }, run: null });
  }, LIMIT);

  test("a page of a run that was delivered says so, with where it went and the page on its end, and one of a run that was put off says what to read", async () => {
    const one = atWork();
    put(join(one.project, ".bionic/docs/record/continuation.md"), "# The end\n");
    git(one.project, "branch", "trunk");
    keepInRun(one, at(3), [{ kind: "run-closed", how: "finished", reason: null }]);
    await using claude = claudeIn(one);
    expect((await handedOn(claude)).result.failed).toBe(false);
    const head = git(one.project, "rev-parse", "HEAD").slice(0, 12);
    const { path, text } = pageOf(one);
    const [ended, ...more] = under(text, "State").filter((line) => /^- (?:Nothing|Working|On its end|Step)/.test(line));
    expect(ended).toMatch(new RegExp(`^- Nothing to go on with: the run was delivered .*, into trunk at ${head}\\.$`));
    expect(more).toEqual([`- Working branch: main at ${head}, merged into trunk`, "- On its end: .bionic/docs/record/continuation.md"]);
    expect(under(text, "Summary").filter((line) => line.startsWith("- Step"))).toEqual([]);
    expect(await handedPage(path, await storeOf(one))).toMatchObject({ page: { page: { run: RUN, closed: "finished" } } });

    put(planAt(one), `${readFileSync(planAt(one), "utf8")}\n## Wake Note\n\nThe ice is not gone.\n`);
    await handedOn(claude);
    expect(under(pageOf(one).text, "State").find((line) => line.startsWith("- Put off"))).toMatch(/^- Put off: .*, on main at .*“## Wake Note”/);
  }, LIMIT);

  test("whether a finished run is merged goes by the branch of origin as it was last fetched, and by no merge that was never pushed", async () => {
    const one = atWork();
    const before = git(one.project, "rev-parse", "HEAD");
    const head = committed(one.project, { "a.ts": "1" });
    git(one.project, "branch", "trunk");
    git(one.project, "remote", "add", "origin", codeHost().bare);
    keepInRun(one, at(3), [{ kind: "run-closed", how: "finished", reason: null }]);
    await using claude = claudeIn(one);
    const said = async (): Promise<readonly string[]> => {
      await handedOn(claude);
      return under(pageOf(one).text, "State").filter((line) => /^- (?:Nothing|Working)/.test(line)).map((line) => line.replace(/delivered .*, into/, "delivered, into"));
    };
    const page = (at: string, merged: string): readonly string[] => [`- Nothing to go on with: the run was delivered, into trunk${at}.`, `- Working branch: main at ${head.slice(0, 12)}${merged}`];
    expect(await said()).toEqual(page(", of which git knows no commit here", ". Git did not say whether trunk holds it"));
    git(one.project, "update-ref", "refs/remotes/origin/trunk", before);
    expect(await said()).toEqual(page(` at ${before.slice(0, 12)}`, ", not merged into trunk"));
    git(one.project, "update-ref", "refs/remotes/origin/trunk", head);
    git(one.project, "branch", "-f", "trunk", before);
    expect(await said()).toEqual(page(` at ${head.slice(0, 12)}`, ", merged into trunk"));
  }, LIMIT);

  test("the integration branch of an open run is told as origin has it, and a plan that names none has no place the run went to", async () => {
    const one = atWork();
    const before = git(one.project, "rev-parse", "HEAD");
    git(one.project, "branch", "trunk", committed(one.project, { "a.ts": "1" }));
    git(one.project, "remote", "add", "origin", codeHost().bare);
    git(one.project, "update-ref", "refs/remotes/origin/trunk", before);
    await using claude = claudeIn(one);
    await handedOn(claude);
    expect(under(pageOf(one).text, "State")).toContain(`- Integration branch: trunk at ${before.slice(0, 12)}`);
    writeFileSync(planAt(one), readFileSync(planAt(one), "utf8").replace("integration-branch: trunk\n", ""));
    keepInRun(one, at(3), [{ kind: "run-closed", how: "finished", reason: null }]);
    await handedOn(claude);
    const state = under(pageOf(one).text, "State");
    expect(state.find((line) => line.startsWith("- Nothing"))).toEndWith(". Its plan names no branch that it went to.");
    expect(state.find((line) => line.startsWith("- Working"))).toMatch(/^- Working branch: main at [0-9a-f]{12}$/);
  }, LIMIT);

  test("a question the close of the run settles is told in the words the list of questions has for it", async () => {
    const one = atWork();
    keepInRun(one, at(3), [{ kind: "open-question-asked", question: idOf("open-question", "q2"), words: "Is it pushed?", about: { is: "delivery" } }]);
    await using claude = claudeIn(one);
    await handedOn(claude);
    const told = under(pageOf(one).text, "State").find((line) => line.includes("Is it pushed?"));
    const [, listed] = (await claude.call(`${OWN_TOOL}question_list`, {})).result.text.split("q2, asked ")[1]?.split("\n") ?? [];
    expect(listed).toStartWith("It waits for the close of the run, and for no word of the principal's until then.");
    expect(told).toBe(`  - “Is it pushed?” (q2, put ${localMoment(at(3))}). ${listed}`);
  }, LIMIT);

  test("a run that was given up is handed to nobody, so the page is of no run", async () => {
    const one = atWork();
    keepInRun(one, at(3), [{ kind: "run-closed", how: "abandoned", reason: "the pond dried up" }]);
    await using claude = claudeIn(one);
    await handedOn(claude, { purpose: "ponds" });
    expect(await handedPage(pageOf(one).path, await storeOf(one))).toMatchObject({ page: { page: { run: null } } });
  }, LIMIT);

  test("a session whose run another directs by now hands on no run of its own", async () => {
    const one = atWork();
    keepInRun(one, at(3), [{ kind: "orchestrator-named", session: idOf("session", OTHER), direction: { how: "typed-command", said: "resume" } }]);
    await using claude = claudeIn(one);
    await handedOn(claude, { purpose: "ponds" });
    expect(await handedPage(pageOf(one).path, await storeOf(one))).toMatchObject({ page: { page: { run: null } } });
    expect(runEntriesOf(one).some(({ kind }) => kind === "handoff-written")).toBe(false);
  }, LIMIT);

  test("where rulings were given, the page says where they are, beside what the session wrote of them", async () => {
    const one = atWork();
    await using claude = claudeIn(one);
    await handedOn(claude, { sections: [{ heading: "decisions", text: "the pond is round" }] });
    expect(under(pageOf(one).text, "Decisions")).toEqual(["- the pond is round"]);
    keepInRun(one, at(3), [DECISION, { kind: "decision-ruled", decision: idOf("decision", "D1"), ruling: "round", settled: null, direction: null }]);
    await handedOn(claude, { sections: [{ heading: "decisions", text: "the pond is round" }] });
    expect(under(pageOf(one).text, "Decisions")).toEqual(["- the pond is round", RULINGS_LISTED]);
  }, LIMIT);

  test("where not all that was recorded of the run can be read, the page is written and says that its status is not known, and why", async () => {
    const one = atWork();
    put(keptAt(one, testRuns.place, { worktree: "w2" }), "\n{ damaged\n\n{ more\n");
    await using claude = claudeIn(one);
    expect((await handedOn(claude)).result.failed).toBe(false);
    const state = under(pageOf(one).text, "State");
    expect(state[0]).toMatch(/^- Status: not known, for not all of the run can be read: .*w2/);
    expect(state[2]).toBe("  - How deep is the pond to be?");
    expect(state.find((line) => line.startsWith("- Full test run"))).toMatch(/^- Full test run: whether one goes on is not known: .*w2/);
  }, LIMIT);

  test("where the project's settings cannot be read the page is written, and neither its status nor whether a full test run goes on is told by the usual ones", async () => {
    const one = atWork();
    const settings = join(one.project, ".bionic/config.yaml");
    put(settings, "regression-command: make test\n");
    chmodSync(settings, 0o000);
    await using claude = claudeIn(one);
    expect(await handedOn(claude)).toMatchObject({ result: { failed: false } });
    const state = under(pageOf(one).text, "State").filter((line) => /^- (?:Status|Full test run)/.test(line));
    const why = "the configuration of the project cannot be read, so what it asks is not known";
    expect(state).toEqual([`- Status: not known, for not all of the run can be read: ${why}`, `- Full test run: whether one goes on is not known: ${why}`]);
  }, LIMIT);

  test("where git cannot be asked the page is written, and no full test run, commit or branch is told of as one that is not there", async () => {
    const one = atWork();
    git(one.project, "config", "filter.one.clean", "cat");
    await using claude = claudeIn(one);
    expect(await handedOn(claude)).toMatchObject({ result: { failed: false } });
    const state = under(pageOf(one).text, "State").filter((line) => /^- (?:Status|Branch|Full test run|Working|Integration)/.test(line));
    const why = `the project's own settings of git name a program that git would run: filter.one.clean in ${join(one.project, ".git/config")}. bionic starts no such program. Take the setting out of the project, or the principal puts it into their own settings of git`;
    expect(state).toEqual([
      `- Status: not known, for not all of the run can be read: ${why}`, "- Branch, head and uncommitted files: git did not say", `- Full test run: whether one goes on is not known: ${why}`,
      "- Working branch: main, and git did not say where it stands", "- Integration branch: trunk, and git did not say where it stands",
    ]);
  }, LIMIT);

  test("a worktree whose record is damaged is named by its id beside the task that is at work there, as one that cannot be read", async () => {
    const one = atWork();
    put(keptAt(one, worktreeOwner.place, { worktree: "w2" }), "\n{ damaged\n\n{ more\n");
    await using claude = claudeIn(one);
    expect(await handedOn(claude)).toMatchObject({ result: { failed: false } });
    expect(under(pageOf(one).text, "State").filter((line) => line.startsWith("  - T"))).toEqual(["  - T2 · at work · agent: reeds · worktree: w2, whose record cannot be read", "  - T3 · not begun · agent: none · worktree: none"]);
  }, LIMIT);

  test("what could not be read stands on the page as that, and never as what is not there", async () => {
    const one = atWork();
    put(join(one.project, ".bionic/state/sessions", SESSION, "monitor.json"), "{ damaged");
    await using claude = claudeIn(one);
    await handedOn(claude);
    expect(under(pageOf(one).text, "State").at(-1)).toBe("- Monitor: when its last pass was cannot be read");
    const unread = { name: "main", head: null, isRead: false };
    const page = stateOfAHandoff({ status: null, lacks: [], questions: [], folder: { is: "not-read" }, agents: [], monitored: { is: "never" }, run: { is: "open", plan: "a.plan.md", step: 4, working: unread, integration: { name: "main", head: null, isRead: true }, isTested: false, landings: [], tasks: [] } });
    expect(page).toContain("- Working branch: main, and git did not say where it stands\n- Integration branch: main, of which git knows no commit here");
    expect(page).toContain("- Branch, head and uncommitted files: git did not say");
  }, LIMIT);

  test("an agent whose brief cannot be read is not said to owe nothing, and a session whose record is damaged is named beside the tasks it may hold", async () => {
    const one = atWork();
    put(join(one.project, ".bionic/state/runs", RUN, "b2/document.md"), "no head\n");
    put(keptAt(one, sessionRecord.place, { session: OTHER }), "\n{ damaged\n\n{ more\n");
    await using claude = claudeIn(one);
    await handedOn(claude);
    const state = under(pageOf(one).text, "State");
    expect(state[0]).toMatch(/ · not all of it could be read$/);
    expect(state.slice(1, 4)).toEqual([
      "- Could not be read, so what rests on it may be missing here (2):", "  - the brief of the agent reeds cannot be read, so what it is to do and when it reports is not known",
      `  - the record of the session ${OTHER} is damaged, so an agent it holds may be missing`,
    ]);
    expect(state.find((line) => line.startsWith("  - reeds"))).toBe("  - reeds · bionic:implementor · what it owes is not known, for its brief cannot be read · brief: .bionic/state/runs/wave-1/b2/document.md · progress: not known");
  }, LIMIT);

  test("a page of no run names a session whose record is damaged too, for an agent on the list may be that one's by now", async () => {
    const one = repositoryWorld();
    put(keptAt(one, sessionRecord.place, { session: OTHER }), "\n{ damaged\n\n{ more\n");
    await using claude = claudeIn(one);
    await handedOn(claude);
    expect(under(pageOf(one).text, "State").slice(0, 2)).toEqual([
      "- Could not be read, so what rests on it may be missing here (1):", `  - the record of the session ${OTHER} is damaged, so an agent it holds may be missing`,
    ]);
  }, LIMIT);

  test("a closed run whose plan is gone is not said to have named no branches, nor to have been delivered", async () => {
    const one = atWork();
    keepInRun(one, at(3), [{ kind: "run-closed", how: "finished", reason: null }]);
    renameSync(planAt(one), `${planAt(one)}.away`);
    await using claude = claudeIn(one);
    await handedOn(claude);
    expect(under(pageOf(one).text, "State").filter((line) => /^- (?:Plan|Closed|Nothing|Working|On its end)/.test(line))).toEqual([
      "- Plan: .bionic/docs/plans/a.plan.md, which is gone or cannot be read. Its branches and whether it was put off are not known.", `- Closed: ${localMoment(at(3))}`, "- On its end: no page is there",
    ]);
  }, LIMIT);

  test("a page on the end of the run that cannot be looked at is not said to be none", async () => {
    const one = atWork();
    const [beginning, folder] = [keptAt(one, runBegun.place, { run: RUN }), join(one.project, ".bionic/docs/record")];
    writeFileSync(beginning, readFileSync(beginning, "utf8").replace(JSON.stringify(folder), JSON.stringify(join(folder, "wave-1"))));
    put(join(folder, "wave-1/continuation.md"), "# The end\n");
    keepInRun(one, at(3), [{ kind: "run-closed", how: "finished", reason: null }]);
    await using claude = claudeIn(one);
    const end = async (): Promise<string | undefined> => { await handedOn(claude); return under(pageOf(one).text, "State").find((line) => line.startsWith("- On its end")); };
    expect(await end()).toBe("- On its end: .bionic/docs/record/wave-1/continuation.md");
    chmodSync(join(folder, "wave-1"), 0);
    expect(await end()).toBe("- On its end: whether a page is there cannot be told");
    chmodSync(join(folder, "wave-1"), 0o700);
  }, LIMIT);

  test("a closed run whose branch was taken away after it was merged is said to have that branch no more", async () => {
    const one = atWork();
    writeFileSync(planAt(one), readFileSync(planAt(one), "utf8").replace("working-branch: main", "working-branch: wave/pond").replace("integration-branch: trunk", "integration-branch: main"));
    keepInRun(one, at(3), [{ kind: "run-closed", how: "finished", reason: null }]);
    await using claude = claudeIn(one);
    await handedOn(claude);
    expect(under(pageOf(one).text, "State")).toContain("- Working branch: wave/pond, which is not there");
  }, LIMIT);

  test("git takes up no page, and no secret a session wrote stands on one", async () => {
    const one = repositoryWorld();
    committed(one.project, { ".gitignore": ".worktrees/\n" });
    // A project that keeps its documents lets git see them, and sees all but the pages.
    put(join(one.project, ".bionic/.gitignore"), "state/\n");
    put(join(one.project, ".bionic/docs/record/kept.md"), "a record\n");
    await using claude = claudeIn(one);
    await handedOn(claude, { sections: [{ heading: "open", text: "the key is sk-ant-api03-AAAABBBBCCCCDDDDEEEEFFFFGGGGHHHHIIIIJJJJKKKKLLLL" }, { heading: "state", text: "all is well" }] });
    const { text } = pageOf(one);
    expect(under(text, "Open")).toHaveLength(1);
    expect(text).not.toContain("AAAABBBB");
    expect(text).not.toContain("all is well");
    const seen = git(one.project, "status", "--porcelain", "--untracked-files=all");
    expect(seen).toContain(".bionic/docs/record/kept.md");
    expect(seen).not.toContain("handoffs");
  }, LIMIT);
});

describe("a call that is refused", () => {
  const refusedIn = async (one: World, given: Readonly<Record<string, unknown>> = {}, id = SESSION): Promise<string> => {
    await using claude = claudeIn(one, id);
    const { result } = await handedOn(claude, given);
    expect(result.failed).toBe(true);
    return result.text;
  };
  test("one whose summary names another step than the run's, and nothing is written", async () => {
    const one = atWork();
    expect(await refusedIn(one, { sections: [{ heading: "summary", text: "doing: step 5" }] })).toContain("The summary says step 5, and the run is at step 4");
    expect(pagesOf(one)).toEqual([]);
    expect(runEntriesOf(one).some(({ kind }) => kind === "handoff-written")).toBe(false);
  }, LIMIT);

  test("one at whose place stands a link or a folder, and one whose folder is a link", async () => {
    const linked = atWork();
    await using claude = claudeIn(linked);
    await handedOn(claude);
    const { path } = pageOf(linked);
    const name = path.slice(path.lastIndexOf("/") + 1);

    const folder = atWork();
    mkdirSync(join(folder.project, PAGES, name), { recursive: true });
    expect(await refusedIn(folder)).toContain("stands a folder");
    const link = atWork();
    mkdirSync(join(link.project, PAGES), { recursive: true });
    put(join(link.project, "mine.md"), "mine");
    symlinkSync(join(link.project, "mine.md"), join(link.project, PAGES, name));
    expect(await refusedIn(link)).toContain("stands a link");
    expect(readFileSync(join(link.project, "mine.md"), "utf8")).toBe("mine");
    const elsewhere = atWork();
    mkdirSync(join(elsewhere.project, "others"));
    mkdirSync(join(elsewhere.project, ".bionic/docs/record"), { recursive: true });
    symlinkSync(join(elsewhere.project, "others"), join(elsewhere.project, PAGES));
    expect(await refusedIn(elsewhere)).toContain("is a link");
    expect(readdirSync(join(elsewhere.project, "others"))).toEqual([]);
  }, LIMIT);

  test("one of a run whose record cannot be read, and one whose plan is gone: no page says that there is no run", async () => {
    const damaged = atWork();
    writeFileSync(keptAt(damaged, runRecord.place, { run: RUN }), "\n{ damaged\n");
    expect(await refusedIn(damaged)).toContain(RUN);
    expect(pagesOf(damaged)).toEqual([]);
    const planless = atWork();
    renameSync(planAt(planless), `${planAt(planless)}.away`);
    expect(await refusedIn(planless)).toContain(RUN);
    expect(pagesOf(planless)).toEqual([]);
  }, LIMIT);

  test("an agent's, and neither the orchestrator's nor that of a session with no run", async () => {
    const one = atWork();
    await using claude = claudeIn(one);
    const { result: _, ...heard } = await claude.call(`${OWN_TOOL}handoff_write`, { sections: SAID });
    expect(heard.before.decision).toBe("none");
    const before = await claude.happened("PreToolUse", `${OWN_TOOL}handoff_write`, { tool_input: { sections: SAID }, tool_use_id: "toolu_by_agent", agent_id: "a0000000000000002", agent_type: "bionic:implementor" });
    expect(before.decision).toBe("refused");
    expect(before.reasons.join("\n")).toContain("handoff_write did nothing, because only");
    await using alone = claudeIn(one, OTHER);
    const { text, failed } = (await handedOn(alone, { purpose: "alone" })).result;
    expect(failed).toBe(false);
    expect(text).toMatch(/^Read .*-alone\.md whole/);
  }, LIMIT);
});

test("after the core was ended the same call writes the same page again, and the tool remembers nothing of the first", async () => {
  const one = atWork();
  await using claude = claudeIn(one);
  const first = await handedOn(claude, { purpose: "finish the pond" });
  const was = pageOf(one);
  await claude.endCore();
  const again = await handedOn(claude, { purpose: "finish the pond" });
  const timeless = (text: string): string => text.replace(/^(?:Handoff|Written|- Monitor).*$/gm, "");
  expect(again.result).toEqual(first.result);
  expect(pageOf(one).path).toBe(was.path);
  expect(timeless(pageOf(one).text)).toBe(timeless(was.text));
  expect(runEntriesOf(one).filter(({ kind }) => kind === "handoff-written")).toHaveLength(2);
}, LIMIT);
