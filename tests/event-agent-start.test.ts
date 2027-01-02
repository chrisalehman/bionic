// An agent's start from end to end: which entry it is taken to be of, what each of the three texts tells the agent, how long a text may
// be, and what is recorded. The last part puts the same starts to the shell and holds what it told an agent against what is told here.
import "./preload.ts";
import { describe, expect, test } from "bun:test";
import { cpSync, existsSync, mkdirSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { userInfo } from "node:os";
import { dirname, join, relative } from "node:path";
import { type Timestamp, timestampAt } from "../payload/ts/core/time.ts";
import { entriesOfStart, instructionsAtStart, pagesAtStart, type PagesAtStart, type StartedFor, startNotToldApart, startRules } from "../payload/ts/domain/agents/at-start.ts";
import { rules } from "../payload/ts/domain/agents/rules.ts";
import type { AgentEntry } from "../payload/ts/domain/agents/types.ts";
import { REVIEW_QUESTIONS } from "../payload/ts/formats/documents/tasks-table.ts";
import { type ReplyUse, replyUse } from "../payload/ts/formats/claims/reply-use.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { renderedDocument } from "../payload/ts/formats/documents/rendered-document.ts";
import { type Place, read, write } from "../payload/ts/formats/format.ts";
import { admissionRecord } from "../payload/ts/formats/home-store/admission-record.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { lengthOfMessages } from "../payload/ts/messages/length.ts";
import { runOf } from "../payload/ts/operations/runs.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { differences, shellAnswers } from "./compare/tool.ts";
import { idOf, samplesOf } from "./formats/samples.ts";
import { planted, session as sessionOf, SHIPPED, storeOf, type World, world } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { modeOf } from "./support/mode-of.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { keepRun as keepRunAs } from "./support/recorded-run.ts";
import { at } from "./support/rule-cases.ts";
import { some } from "./support/seeded.ts";
import { valueOf } from "./support/value-of.ts";

// ---- made worlds

const NOW = Math.floor(Date.now() / 1000);
const ago = (seconds: number): Timestamp => valueOf(timestampAt(NOW - seconds));
const RUN = idOf("run", "run-1");
const WRITERS = ["bionic:implementor", "bionic:senior-implementor"] as const;
const READERS = ["bionic:researcher", "bionic:test-runner", "bionic:auditor", "bionic:critic"] as const;
type Told = SessionEntry["entry"];
type Ran = RunEntry["entry"];

/** One call that started an agent, and what came of it. */
interface Started {
  readonly name: string | null;
  readonly role: string | null;
  /** What the brief asks. Left out, the entry has no brief. */
  readonly questions?: string;
  /** In seconds. */
  readonly ago?: number;
  readonly run?: string | null;
  readonly task?: string;
  /** The agent it is joined to. */
  readonly agent?: string;
  readonly closed?: boolean;
}
interface Given {
  /** By the name of the call. */
  readonly starts?: Readonly<Record<string, Started>>;
  readonly active?: boolean;
  /** The entries of the run's record. Left out, no run was begun. */
  readonly run?: readonly Ran[];
  readonly plugin?: string;
}
interface Made {
  readonly one: World;
  /** The system's temp folder, as the core is given it. */
  readonly temp: string;
  readonly claude: ClaudeCode;
}
function put(path: string, text: string): void {
  mkdirSync(dirname(path), { recursive: true, mode: 0o700 });
  writeFileSync(path, text);
}
/** Where a file of the state folder of this world lies. */
const inState = <Kind extends string>({ project }: World, place: Place<Kind>, ids: Readonly<Record<NoInfer<Kind>, string>>): string =>
  join(project, ".bionic/state", ...place.names.map((name) => (typeof name === "string" ? name : ids[name.id])));
const briefOf = (call: string): string => `brief-${call}`;

const keepRun = (one: World, entries: readonly Ran[]): void => keepRunAs(one, RUN, { at: ago(900), plan: "a.plan.md", entries: entries.map((entry) => [ago(800), entry]) });
function made({ starts = {}, active = true, run, plugin = SHIPPED }: Given = {}): Made {
  const one = world();
  const lines = active ? [lineOf(ago(1000), { kind: "session-activated", page: "canonical-sdlc" }), lineOf(ago(990), { kind: "session-plan-set", plan: join(one.project, "a.plan.md"), run: RUN })] : [];
  for (const [call, { name, role, questions, ago: seconds = 2, run: of = RUN, task, agent, closed = false }] of Object.entries(starts)) {
    const started: Told = {
      kind: "agent-started", agentCall: idOf("tool-call", call), name, role, run: of === null ? null : idOf("run", of), task: task === undefined ? null : idOf("task", task),
      worktree: null, brief: questions === undefined ? null : idOf("document", briefOf(call)),
    };
    lines.push(lineOf(ago(seconds), started));
    if (closed) lines.push(lineOf(ago(1), { kind: "agent-entry-closed", agentCall: started.agentCall, how: "closed" }));
    if (agent !== undefined) keepJoin(one, call, agent, ago(1));
    if (questions !== undefined) put(inState(one, renderedDocument.place, { run: of ?? RUN, document: briefOf(call) }), write(renderedDocument, { head: { document: "brief" }, body: `# A brief\n\nQuestions: ${questions}\n` }));
  }
  keepLines(one, lines);
  if (run !== undefined) keepRun(one, run);
  const temp = join(dirname(one.project), "temp");
  mkdirSync(temp);
  return { one, temp, claude: sessionOf(plugin, { session: SESSION, env: { TMPDIR: temp } }, one) };
}
const start = (claude: ClaudeCode, type: string, agent = "a1b2c3"): Promise<Heard> => claude.happened("SubagentStart", type, { agent_id: agent, agent_type: type });
/** What one start tells the agent, in the order of the three events. */
async function toldAt(given: Given, type: string, agent?: string): Promise<readonly string[]> {
  await using claude = made(given).claude;
  const heard = await start(claude, type, agent);
  expect(heard.entries.map(({ came }) => came)).toEqual(["answer", "answer", "answer"]);
  return heard.context;
}
const recordOf = (one: World): readonly Told[] => {
  const record = valueOf(read(sessionRecord, { ok: true, value: new Uint8Array(readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }))) }));
  expect(record.damaged).toEqual([]);
  return record.entries.map(({ entry }) => entry);
};

// ---- what is looked for in what was told

const SCRATCH = /^Your scratch directory is (.*)\/ — nothing outside it is yours to write as scratch\.$/m;
const pageText = (name: string, plugin = SHIPPED): string => readFileSync(join(plugin, "context", `${name}.md`), "utf8").trimEnd();
const TITLED = ["checks-build", "checks-evidence", "severity", "checks-adversarial", "checks-structure"] as const;
type Titled = (typeof TITLED)[number];
const TITLES: { readonly [One in Titled]: string } = {
  "checks-build": "bionic checks: build", "checks-evidence": "bionic checks: evidence", "severity": "bionic severity scale", "checks-adversarial": "bionic checks: adversarial", "checks-structure": "bionic checks: structure",
};
/** A page as it is told: the line that names it, and then all of it. */
const page = (name: Titled): string => `${TITLES[name]}\n${pageText(name)}`;
const text = (...parts: readonly string[]): string => parts.join("\n\n");
/** What was told, with the whole of each page that stands in it replaced by the page's name, and the scratch folder by its last two names. */
const short = (told: readonly string[], plugin = SHIPPED): readonly string[] => told.map((one) => {
  const named = TITLED.reduce((rest, name) => rest.replace(`${TITLES[name]}\n${pageText(name, plugin)}`, () => `[${name}]`), one.replace(pageText("survival", plugin), () => "[survival]"));
  return named.replace(SCRATCH, (_, folder: string) => `[scratch ${folder.split("/").slice(-2).join("/")}]`);
});
const common = (leaf: string, ...more: readonly string[]): string => text("[survival]", `[scratch ${SESSION}/${leaf}]`, ...more);

const given = (number: string, words: string, more: Partial<Extract<Ran, { readonly kind: "instruction-given" }>> = {}): Ran => ({ kind: "instruction-given", instruction: idOf("instruction", number), words, task: null, agent: null, own: null, direction: null, ...more });
const ended = (number: string, how: "withdrawn" | "settled"): Ran => ({ kind: "instruction-ended", instruction: idOf("instruction", number), how, home: null, direction: null });
const HEADING = "Standing instructions of this run; each binds you until it is withdrawn:";
const TO_READ = "Standing instructions of this run bind you, and they are not written here: read them before anything else, with bionic's tool instruction_list.";

describe("TOLD", () => {
  test("a page goes out whole, after the line that names it, and the common one after nothing", async () => {
    const [first, second, ...rest] = await toldAt({ starts: { c1: { name: "T1", role: WRITERS[0] } } }, WRITERS[0]);
    expect(first?.startsWith(`${pageText("survival")}\n\nYour scratch directory is /`)).toBe(true);
    expect([second, rest]).toEqual([page("checks-build"), []]);
  });

  const review = (role: string, questions: string): Given => ({ starts: { c1: { name: "R1", role, questions } } });
  const cases: readonly (readonly [string, Given, string, readonly string[]])[] = [
    ["an agent that builds: the checks of a build", { starts: { c1: { name: "T1", role: WRITERS[0], questions: "-" } } }, WRITERS[0], [common("T1"), "[checks-build]"]],
    ["a senior one the same, whatever its brief asks", review(WRITERS[1], "evidence, structure"), WRITERS[1], [common("R1"), "[checks-build]"]],
    ["an agent that reads and is asked nothing: the common page alone", { starts: { c1: { name: "R1", role: READERS[0] } } }, READERS[0], [common("R1")]],
    ["a review of the evidence: its checks and the scale", review(READERS[2], "evidence"), READERS[2], [common("R1"), text("[checks-evidence]", "[severity]")]],
    ["a review of one other question: the scale, and its checks in the third text", review(READERS[3], "structure"), READERS[3], [common("R1"), "[severity]", "[checks-structure]"]],
    ["a review of all three, each page once", review(READERS[3], "structure, evidence, adversarial"), READERS[3], [common("R1"), text("[checks-evidence]", "[severity]"), text("[checks-adversarial]", "[checks-structure]")]],
    ["an agent of bionic's whose start waits nowhere: the common page", {}, READERS[3], [common("a1b2c3")]],
    ["an agent known by the name it was given, as a teammate is", { starts: { c1: { name: "mate", role: READERS[2], questions: "evidence" } } }, "mate", [common("mate"), text("[checks-evidence]", "[severity]")]],
    ["an agent whose name can be no folder's: a folder by its id", { starts: { c1: { name: "a name/b", role: WRITERS[0] } } }, WRITERS[0], [common("a1b2c3"), "[checks-build]"]],
    ["an agent of no role of bionic's: nothing", { starts: { c1: { name: "x", role: "general-purpose", questions: "evidence" } } }, "general-purpose", []],
    ["an agent of a type that only looks like one: nothing", {}, "bionic:other", []],
    ["any agent of a session in which bionic is not active: nothing", { active: false, starts: { c1: { name: "T1", role: WRITERS[0] } } }, WRITERS[0], []],
  ];
  for (const [what, world, type, told] of cases) test(what, async () => expect(short(await toldAt(world, type))).toEqual(told));

  test("the folder an agent is named is there, its owner's alone, under the temp folder and this account's number", async () => {
    const { temp, claude } = made({ starts: { c1: { name: "T1", role: WRITERS[0] } } });
    await using open = claude;
    const [told = ""] = (await start(open, WRITERS[0])).context;
    const folder = SCRATCH.exec(told)?.[1] ?? "none";
    expect(folder).toBe(join(realpathSync(temp), `bionic-3-scratch-${userInfo().uid}`, SESSION, "T1"));
    expect([folder, dirname(folder), dirname(dirname(folder))].map(modeOf)).toEqual(["700", "700", "700"]);
  });
  test("where the folder cannot be made its line alone is left out", async () => {
    const { temp, claude } = made({ starts: { c1: { name: "T1", role: WRITERS[0] } } });
    await using open = claude;
    const own = join(temp, `bionic-3-scratch-${userInfo().uid}`, SESSION);
    mkdirSync(own, { recursive: true, mode: 0o700 });
    symlinkSync(temp, join(own, "T1"));
    expect(short((await start(open, WRITERS[0])).context)).toEqual(["[survival]", "[checks-build]"]);
  });
});

describe("WHICH", () => {
  const evidence = { name: "E", role: READERS[3], questions: "evidence" };
  const structure = { name: "S", role: READERS[3], questions: "structure" };
  const EVIDENCE = text("[checks-evidence]", "[severity]");
  const cases: readonly (readonly [string, Readonly<Record<string, Started>>, readonly string[]])[] = [
    ["the entry its agent is joined to, before any that waits", { c1: { ...evidence, agent: "a1b2c3" }, c2: structure }, [common("E"), EVIDENCE]],
    ["an entry it is joined to, also where that was closed", { c1: { ...evidence, agent: "a1b2c3", closed: true } }, [common("E"), EVIDENCE]],
    ["the one that waits, where the others have their agents", { c1: evidence, c2: { ...structure, agent: "a-other" } }, [common("E"), EVIDENCE]],
    ["the one that waits on this run, and not one of another run or of none", { c1: evidence, c2: { ...structure, run: "run-2" }, c3: { ...structure, run: null, name: "N" } }, [common("E"), EVIDENCE]],
    ["the one that is not closed", { c1: evidence, c2: { ...structure, closed: true } }, [common("E"), EVIDENCE]],
    ["the one of its own type", { c1: evidence, c2: { ...structure, role: READERS[2] } }, [common("E"), EVIDENCE]],
    ["the one of the last minutes, before an older one", { c1: { ...structure, ago: 600 }, c2: evidence }, [common("E"), EVIDENCE]],
    ["an older one, where none is of the last minutes", { c1: { ...evidence, ago: 600 } }, [common("E"), EVIDENCE]],
  ];
  for (const [what, starts, told] of cases) test(`a start is of ${what}`, async () => expect(short(await toldAt({ starts }, READERS[3]))).toEqual(told));

  test("of two that wait and ask the same, either gives the same pages, and nothing is recorded", async () => {
    const { one, claude } = made({ starts: { c1: evidence, c2: { ...evidence, name: "E2" } } });
    await using open = claude;
    const before = recordOf(one);
    expect(short((await start(open, READERS[3])).context)).toEqual([common("a1b2c3"), EVIDENCE]);
    expect(recordOf(one)).toEqual(before);
  });
  test("of two that wait and ask for different reviews no page is given, and the record says that the agent was not told apart", async () => {
    const { one, claude } = made({ starts: { c1: evidence, c2: structure } });
    await using open = claude;
    const before = recordOf(one);
    expect(short((await start(open, READERS[3])).context)).toEqual([common("a1b2c3")]);
    expect<unknown>(recordOf(one)).toEqual([...before, { kind: "agents-not-told-apart", agentCalls: ["c1", "c2"], agent: "a1b2c3" }]);
  });
  test("two that wait and build get their page, for both build", async () => {
    expect(short(await toldAt({ starts: { c1: { name: "T1", role: WRITERS[0] }, c2: { name: "T2", role: WRITERS[0] } } }, WRITERS[0]))).toEqual([common("a1b2c3"), "[checks-build]"]);
  });
  test("where the brief cannot be read its review's pages are not guessed: the two events fail, and the common page is given", async () => {
    for (const spoil of [(path: string) => writeFileSync(path, "no brief\n"), (path: string) => writeFileSync(path, write(renderedDocument, { head: { document: "continuation" }, body: "Questions: evidence\n" }))]) {
      const { one, claude } = made({ starts: { c1: evidence } });
      await using open = claude;
      spoil(inState(one, renderedDocument.place, { run: RUN, document: briefOf("c1") }));
      const heard = await start(open, READERS[3]);
      expect([short(heard.context), heard.entries.map(({ came }) => came)]).toEqual([[common("E")], ["answer", "failure", "failure"]]);
    }
  });
});

describe("INSTRUCTIONS", () => {
  const builder: Started = { name: "T1", role: WRITERS[0], task: "T1" };
  const lines = (...all: readonly string[]): string => [HEADING, ...all].join("\n");
  test("they stand after the page and the folder, in their order: those that were not withdrawn, and a settled one still", async () => {
    const run = [given("I1", "one"), given("I2", "two"), given("I3", "three"), ended("I2", "withdrawn"), ended("I3", "settled")];
    expect(short(await toldAt({ starts: { c1: builder }, run }, WRITERS[0]))).toEqual([common("T1", lines("instruction: I1 — one", "instruction: I3 — three")), "[checks-build]"]);
  });
  test("an agent of any other type is told them too, and them alone", async () => {
    expect(await toldAt({ run: [given("I1", "one")] }, "general-purpose")).toEqual([lines("instruction: I1 — one")]);
  });
  const ONE = "instruction: I1 — only if your task is T1: one";
  const TWO = "instruction: I2 — only if your task is T2: two";
  const ALL = "instruction: I3 — all";
  const forTasks = [given("I1", "one", { task: idOf("task", "T1") }), given("I2", "two", { task: idOf("task", "T2") }), given("I3", "all")];
  const waits = (...tasks: readonly (string | undefined)[]): Given => ({
    starts: Object.fromEntries(tasks.map((task, i): readonly [string, Started] => [`c${i}`, { name: `N${i}`, role: WRITERS[0], ...(task === undefined ? {} : { task }) }])), run: forTasks,
  });
  test("one for a task is told to that task's agent, with the task, and not to the agent of another or one started for none", async () => {
    for (const [task, told] of [["T1", [ONE, ALL]], ["T2", [TWO, ALL]], ["T3", [ALL]], [undefined, [ALL]]] as const) {
      expect(short(await toldAt(waits(task), WRITERS[0]))).toEqual([common("N0", lines(...told)), "[checks-build]"]);
    }
  });
  test("one for one agent is told to that agent and to no other, beside those for its task and for everybody, also where its entry is not found", async () => {
    const run = [given("I1", "one", { task: idOf("task", "T1") }), given("I2", "mine", { agent: idOf("agent", "a1b2c3") }), given("I3", "another's", { agent: idOf("agent", "a-other") }), given("I4", "all")];
    const MINE = "instruction: I2 — mine";
    expect(short(await toldAt({ ...waits("T1"), run }, WRITERS[0]))).toEqual([common("N0", lines(ONE, MINE, "instruction: I4 — all")), "[checks-build]"]);
    expect(await toldAt({ run }, "general-purpose")).toEqual([lines(ONE, MINE, "instruction: I4 — all")]);
  });
  test("where the start may be of several, each that binds one of them is told with its task, and one for a task of none of them is not", async () => {
    for (const [tasks, told] of [[["T1", "T2"], [ONE, TWO, ALL]], [["T1", "T1"], [ONE, ALL]], [["T3", "T2"], [TWO, ALL]], [[undefined, "T1"], [ONE, ALL]], [["T3", undefined], [ALL]]] as const) {
      const { one, claude } = made(waits(...tasks));
      await using open = claude;
      const before = recordOf(one);
      expect(short((await start(open, WRITERS[0])).context)).toEqual([common("a1b2c3", lines(...told)), "[checks-build]"]);
      // Nothing was kept from the agent, so there is nothing to record.
      expect(recordOf(one)).toEqual(before);
    }
  });
  test("one of more than five minutes ago counts beside one of the last minutes, for its agent may have waited for a permission", async () => {
    const starts = { c1: { name: "N1", role: WRITERS[0], task: "T1", ago: 900 }, c2: { name: "N2", role: WRITERS[0], task: "T2" } };
    expect(short(await toldAt({ starts, run: forTasks }, WRITERS[0]))).toEqual([common("N2", lines(ONE, TWO, ALL)), "[checks-build]"]);
    // A call that has its agent, one that is closed and one of another type wait for nobody.
    const settled = { c1: { ...starts.c1, agent: "a-other" }, c2: starts.c2, c3: { ...starts.c1, closed: true }, c4: { ...starts.c1, role: WRITERS[1] } };
    expect(short(await toldAt({ starts: settled, run: forTasks }, WRITERS[0]))).toEqual([common("N2", lines(TWO, ALL)), "[checks-build]"]);
    // One that is joined, or known by its name, is of its own call and of no other.
    expect(short(await toldAt({ starts: { ...starts, c2: { ...starts.c2, agent: "a1b2c3" } }, run: forTasks }, WRITERS[0]))[0]).toBe(common("N2", lines(TWO, ALL)));
    expect(short(await toldAt({ starts, run: forTasks }, "N2"))[0]).toBe(common("N2", lines(TWO, ALL)));
  });
  test("several that are asked for different reviews are told them too", async () => {
    const review = (name: string, questions: string, task: string): Started => ({ name, role: READERS[3], questions, task });
    expect(short(await toldAt({ starts: { c1: review("E", "evidence", "T1"), c2: review("S", "structure", "T2") }, run: forTasks }, READERS[3]))).toEqual([common("a1b2c3", lines(ONE, TWO, ALL))]);
  });
  test("an agent whose call is not found is told every one, for nothing says which task it was started for", async () => {
    expect(await toldAt({ run: forTasks }, "general-purpose")).toEqual([lines(ONE, TWO, ALL)]);
    // Its own call waits, and is not looked for by a type that is none of bionic's.
    expect(await toldAt({ starts: { c1: { name: "x", role: "general-purpose", task: "T1" } }, run: forTasks }, "general-purpose")).toEqual([lines(ONE, TWO, ALL)]);
    expect(short(await toldAt({ run: forTasks }, WRITERS[0]))).toEqual([common("a1b2c3", lines(ONE, TWO, ALL)), "[checks-build]"]);
  });
  test("a closed run has none to tell", async () => {
    const run: readonly Ran[] = [given("I1", "one"), { kind: "run-closed", how: "finished", reason: null }];
    expect(short(await toldAt({ starts: { c1: builder }, run }, WRITERS[0]))[0]).toBe(common("T1"));
  });
  test("where the run's record cannot be read the page is given all the same, and the agent is sent to read them", async () => {
    const { one, claude } = made({ starts: { c1: builder }, run: [given("I1", "one")] });
    await using open = claude;
    writeFileSync(keptAt(one, runRecord.place, { run: RUN }), "{}\n");
    expect(short((await start(open, WRITERS[0])).context)).toEqual([common("T1", TO_READ), "[checks-build]"]);
  });
});

describe("LENGTH", () => {
  /** What the program lets a text come to, and the harness's own limit. */
  const [LONGEST, CUT] = [9500, 10_000];
  /** A plugin whose pages are the shipped ones, but for those given here. */
  function withPages(pages: Readonly<Record<string, string>>): string {
    const plugin = planted({});
    cpSync(join(SHIPPED, "context"), join(plugin, "context"), { recursive: true });
    for (const [name, words] of Object.entries(pages)) writeFileSync(join(plugin, "context", `${name}.md`), words);
    return plugin;
  }
  const subsets = REVIEW_QUESTIONS.reduce<readonly (readonly string[])[]>((all, question) => [...all, ...all.map((one) => [...one, question])], [[]]);
  const dealt = [...WRITERS, ...READERS].flatMap((role) => subsets.map((questions) => ({ role, questions: questions.join(", ") })));
  /** Every start that can be dealt, each of an agent of its own. */
  const everyStart = Object.fromEntries(dealt.map(({ role, questions }, i): readonly [string, Started] => [`c${i}`, { name: `a-name-as-long-as-they-come-${i}`, role, questions: questions === "" ? "-" : questions, agent: `a${i}` }]));
  async function everyText(plugin: string, run: readonly Ran[]): Promise<readonly string[]> {
    await using claude = made({ starts: everyStart, run, plugin }).claude;
    const all: string[] = [];
    for (const [i, { role }] of dealt.entries()) all.push(...(await start(claude, role, `a${i}`)).context);
    return all;
  }
  const shortened = (told: readonly string[]): readonly string[] => told.filter((one) => one.includes("Read this file before anything else: "));

  test("with the pages as they ship, every text that can be dealt is given whole and within the limit, however long the instructions are", async () => {
    expect(dealt).toHaveLength(48);
    for (const words of ["one", "w".repeat(20_000)]) {
      const all = await everyText(SHIPPED, [given("I1", words)]);
      // The common text for each, a second for each writer and each review, and a third for each review of two questions.
      expect(all).toHaveLength(48 + 16 + 28 + 24);
      expect(shortened(all)).toEqual([]);
      expect(Math.max(...all.map(({ length }) => length))).toBeLessThanOrEqual(LONGEST);
      expect(all.filter((one) => one.includes(pageText("survival")))).toHaveLength(48);
      expect(all.filter((one) => one.includes(words === "one" ? "instruction: I1 — one" : TO_READ))).toHaveLength(48);
    }
  }, 60_000);

  const builder: Given = { starts: { c1: { name: "T1", role: WRITERS[0] } } };
  const filled = (length: number): string => "x".repeat(length);
  test("a page of exactly the limit goes out whole, and with one character more a line that names its file stands in its place", async () => {
    const room = LONGEST - `${TITLES["checks-build"]}\n`.length;
    const [fits, over] = [withPages({ "checks-build": filled(room) }), withPages({ "checks-build": filled(room + 1) })];
    const [, whole = ""] = await toldAt({ ...builder, plugin: fits }, WRITERS[0]);
    expect([whole.length, shortened([whole])]).toEqual([LONGEST, []]);
    expect((await toldAt({ ...builder, plugin: over }, WRITERS[0]))[1]).toBe(`Read this file before anything else: ${join(over, "context/checks-build.md")}`);
  });
  test("a character that takes two units counts as two", async () => {
    const room = LONGEST - `${TITLES["checks-build"]}\n`.length;
    const pages = ["x", "xx"].map((rest) => withPages({ "checks-build": `${"\u{1f600}".repeat(Math.floor(room / 2) - 1)}${rest}` }));
    const told = await Promise.all(pages.map(async (plugin) => shortened([(await toldAt({ ...builder, plugin }, WRITERS[0]))[1] ?? ""]).length));
    expect(room % 2).toBe(1);
    expect(told).toEqual([0, 0]);
    expect(shortened([(await toldAt({ ...builder, plugin: withPages({ "checks-build": "\u{1f600}".repeat(Math.ceil(room / 2)) }) }, WRITERS[0]))[1] ?? ""])).toHaveLength(1);
  });
  test("where two pages share a text and it is one character too long, both are named and neither is cut", async () => {
    const critic: Given = { starts: { c1: { name: "R1", role: READERS[3], questions: "adversarial, structure" } } };
    const room = LONGEST - text(`${TITLES["checks-adversarial"]}\n`, page("checks-structure")).length;
    const [fits, over] = [withPages({ "checks-adversarial": filled(room) }), withPages({ "checks-adversarial": filled(room + 1) })];
    expect((await toldAt({ ...critic, plugin: fits }, READERS[3]))[2]).toHaveLength(LONGEST);
    expect((await toldAt({ ...critic, plugin: over }, READERS[3]))[2]).toBe(text(...["adversarial", "structure"].map((one) => `Read this file before anything else: ${join(over, `context/checks-${one}.md`)}`)));
  });
  test("of the common text the instructions give way first, at one character too many, and then the page; the folder is always named", async () => {
    const lines = async (words: string, plugin = SHIPPED): Promise<string> => (await toldAt({ ...builder, run: [given("I1", words)], plugin }, WRITERS[0]))[0] ?? "";
    const room = LONGEST - (await lines("")).length;
    const [whole, over] = [await lines(filled(room)), await lines(filled(room + 1))];
    expect([whole.length, whole.includes(filled(room))]).toEqual([LONGEST, true]);
    expect(short([over])).toEqual([common("T1", TO_READ)]);
    const long = withPages({ survival: filled(LONGEST) });
    expect(short([await lines("one", long)], long)).toEqual([text(`Read this file before anything else: ${join(long, "context/survival.md")}`, `[scratch ${SESSION}/T1]`, TO_READ)]);
  }, 20_000);
  test("the limit leaves the harness's own unreached", () => expect(LONGEST).toBeLessThan(CUT));
  test("what several messages come to is the length of the one text they go out in, what stands between them too", () => {
    const [folder, path] = ["/a/\u{1f600}", "/b"];
    const parts = [{ message: "agent-start-scratch", facts: { folder } }, { message: "agent-start-page-to-read", facts: { path } }] as const;
    const words = [`Your scratch directory is ${folder}/ — nothing outside it is yours to write as scratch.`, `Read this file before anything else: ${path}`];
    expect([lengthOfMessages(parts), lengthOfMessages(parts.slice(0, 1)), lengthOfMessages([])]).toEqual([text(...words).length, text(...words.slice(0, 1)).length, 0]);
  });
});

describe("RECORD", () => {
  test("a start that names no agent is recorded, tells nothing, and no command runs in that session from then on", async () => {
    const { one, claude } = made({ starts: { c1: { name: "T1", role: WRITERS[0] } }, run: [given("I1", "one")] });
    await using open = claude;
    expect((await open.call("Bash", { command: "echo one" })).ran).toBe(true);
    const before = recordOf(one);
    const heard = await start(open, WRITERS[0], "");
    expect([heard.context, heard.entries.map(({ came }) => came)]).toEqual([[], ["answer", "answer", "answer"]]);
    expect(recordOf(one)).toEqual([...before, { kind: "agent-started-without-id" }]);
    expect((await open.call("Bash", { command: "echo one" })).ran).toBe(false);
  });
  test("it is recorded in a session that is not active too, which may become active while the agent works", async () => {
    const { one, claude } = made({ active: false });
    await using open = claude;
    expect((await start(open, WRITERS[0], "")).context).toEqual([]);
    expect(recordOf(one)).toEqual([{ kind: "agent-started-without-id" }]);
  });
  test("with the session's record unreadable nothing is told, the agent starts all the same, and the next event is answered", async () => {
    for (const spoil of ["a folder", "a damaged line"] as const) {
      const { one, claude } = made({ active: false });
      await using open = claude;
      const record = keptAt(one, sessionRecord.place, { session: SESSION });
      if (spoil === "a folder") mkdirSync(record, { recursive: true });
      else keepLines(one, [lineOf(ago(9), { kind: "session-activated", page: "canonical-sdlc" }), lineOf(ago(5), { kind: "turn-started", turn: 1 }).slice(0, 40)]);
      const heard = await start(open, WRITERS[0]);
      expect({ spoil, heard: { ...heard, entries: heard.entries.map(({ came }) => came) } })
        .toEqual({ spoil, heard: { entries: ["failure", "failure", "failure"], decision: "none", reasons: [], context: [], notices: [], input: null } });
      expect((await open.call("Read", { file_path: "/work/a" })).before.decision).toBe("none");
      expect(open.printed()).toBe("");
    }
  });
  test("what admission control keeps is byte for byte as it was, after a start that is recorded and one that is not", async () => {
    const evidence = { name: "E", role: READERS[3], questions: "evidence" };
    const { one, claude } = made({ starts: { c1: evidence, c2: { ...evidence, name: "S", questions: "structure" } } });
    await using open = claude;
    const kept = join(one.claudeHome, "bionic-3", ...admissionRecord.place.names.map((name) => (typeof name === "string" ? name : "")));
    const [sample] = samplesOf(admissionRecord);
    put(kept, new TextDecoder().decode(sample?.bytes));
    const [bytes, lines] = [readFileSync(kept, "utf8"), recordOf(one).length];
    await start(open, READERS[3]);
    await start(open, WRITERS[0], "a-other");
    expect(recordOf(one)).toHaveLength(lines + 1);
    expect(bytes).toContain("slot-requested");
    expect(readFileSync(kept, "utf8")).toBe(bytes);
  });
  test("where nothing was kept by it, nothing is made for it", async () => {
    const { one, claude } = made({ starts: { c1: { name: "T1", role: WRITERS[0] } } });
    await using open = claude;
    expect((await start(open, WRITERS[0])).context).toHaveLength(2);
    expect(existsSync(join(one.claudeHome, "bionic-3"))).toBe(true);
    expect(existsSync(join(one.claudeHome, "bionic-3", ...admissionRecord.place.names.map((name) => (typeof name === "string" ? name : ""))))).toBe(false);
  });
});

// ---- the rules alone

const entry = (name: string | null, seconds: number, more: Partial<AgentEntry> = {}): AgentEntry => ({
  at: at(seconds), agentCall: idOf("tool-call", `call-${(name ?? "none").replace(":", "-")}-${seconds < 0 ? "before" : seconds}`), name, role: READERS[3], run: RUN, task: null, worktree: null, brief: null,
  joined: null, state: { is: "starting" }, moreTime: [], moreFiles: [], takenOver: [], ...more,
});
const joinedTo = (agent: string): Partial<AgentEntry> => ({ joined: { agent: idOf("agent", agent), at: at(0) }, state: { is: "working" } });

describe("RULES", () => {
  const names = (entries: readonly AgentEntry[], seconds: number, more: Partial<Parameters<typeof entriesOfStart.decide>[0]> = {}): readonly (string | null)[] =>
    entriesOfStart.decide({ agent: idOf("agent", "a1"), agentType: READERS[3], at: at(seconds), run: RUN, entries, ...more }).map(({ name }) => name);
  test("entries-of-start: five minutes after its call an entry is still one of the last minutes, and a second later it is not", () => {
    const both = [entry("old", 0), entry("new", 100)];
    expect([names(both, 300), names(both, 301), names(both, 401)]).toEqual([["old", "new"], ["new"], ["old", "new"]]);
  });
  test("entries-of-start: a clock that went back leaves an entry one of the last minutes", () => expect(names([entry("later", 50), entry("old", -400)], 0)).toEqual(["later"]));
  test("entries-of-start: the later of two with one name, a closed or a joined one too, before any that waits for its type", () => {
    const all = [entry(READERS[3], 1), entry(READERS[3], 2, joinedTo("a2")), entry("waits", 3)];
    expect(entriesOfStart.decide({ agent: idOf("agent", "a1"), agentType: READERS[3], at: at(4), run: RUN, entries: all })).toEqual(all.slice(1, 2));
  });
  test("entries-of-start: an entry with no name is no agent's by its name, and an agent with no type has no entry but its own", () => {
    expect(names([entry(null, 1)], 2, { agentType: null })).toEqual([]);
    expect(names([entry("own", 1, joinedTo("a1"))], 2, { agentType: null })).toEqual(["own"]);
  });
  test("entries-of-start: an agent that is none of bionic's has no entry by its type, also where one waits for just that type", () => {
    for (const type of ["Explore", "bionic:other", null]) expect(names([entry("waits", 1, { role: type })], 2, { agentType: type })).toEqual([]);
    expect(names([entry("waits", 1)], 2)).toEqual(["waits"]);
  });
  test("entries-of-start: whatever waits, what it gives are entries of this list, and one alone where the agent is joined", () => {
    for (const one of some(77, 200, (pick, below) => Array.from({ length: below(6) }, (_, i) => entry(pick(["x", "y", null, READERS[3]]), below(700), {
      agentCall: idOf("tool-call", `c${i}`), role: pick([READERS[2], READERS[3], "Explore", null]), run: pick([RUN, null]), ...pick([{}, {}, joinedTo("a2"), joinedTo("a1"), { state: { is: "closed" as const, at: at(0) } }]),
    })))) {
      const found = entriesOfStart.decide({ agent: idOf("agent", "a1"), agentType: READERS[3], at: at(700), run: RUN, entries: one });
      for (const each of found) expect(one).toContain(each);
      const own = one.find(({ joined }) => joined?.agent === "a1");
      if (own !== undefined) expect(found).toEqual([own]);
      else if (!one.some(({ name }) => name === READERS[3])) expect(found.every((each) => each.joined === null && each.state.is === "starting" && each.role === READERS[3] && each.run === RUN)).toBe(true);
    }
  });

  const asks = (questions: StartedFor["questions"], more: Partial<AgentEntry> = {}): StartedFor => ({ entry: entry("one", 1, more), questions });
  test("start-not-told-apart: several that ask for different reviews, also where one of the briefs was not read, and never one alone", () => {
    const calls = ["call-one-1", "call-one-1"];
    for (const of of [[asks(["evidence"]), asks([])], [asks(["evidence"]), asks(null)], [asks(null), asks(null)]]) expect<unknown>(startNotToldApart.decide(of)).toEqual(calls);
    for (const of of [[], [asks(null)], [asks(["evidence"])], [asks(["evidence"]), asks(["evidence"])], [asks([]), asks([])]]) expect(startNotToldApart.decide(of)).toBeNull();
  });
  test("pages-at-start: for every role and every set of questions, in which text each page stands", () => {
    const pagesFor = (agentType: string | null, ...of: readonly StartedFor[]): PagesAtStart => pagesAtStart.decide({ agentType, of });
    expect(pagesFor(READERS[3], asks(["evidence", "adversarial", "structure"]))).toEqual({ common: ["survival"], task: ["checks-evidence", "severity"], review: ["checks-adversarial", "checks-structure"] });
    expect(pagesFor(READERS[3], asks(["adversarial"]))).toEqual({ common: ["survival"], task: ["severity"], review: ["checks-adversarial"] });
    expect(pagesFor(READERS[3], asks([]))).toEqual({ common: ["survival"], task: [], review: [] });
    expect(pagesFor(READERS[3], asks(null))).toEqual({ common: ["survival"], task: null, review: null });
    expect(pagesFor(READERS[3], asks(["evidence"]), asks([]))).toEqual({ common: ["survival"], task: [], review: [] });
    for (const role of WRITERS) expect(pagesFor(role, asks(null, { role }))).toEqual({ common: ["survival"], task: ["checks-build"], review: [] });
    for (const type of ["general-purpose", "bionic:other", "implementor", null]) expect(pagesFor(type)).toEqual({ common: [], task: [], review: [] });
    expect(pagesFor("mate", asks(null, { role: WRITERS[1] })).task).toEqual(["checks-build"]);
    expect(pagesFor("mate", asks(null, { role: null })).common).toEqual([]);
  });
  test("instructions-at-start: none where the session works on no run", () => expect(instructionsAtStart.decide({ run: null, start: { agent: idOf("agent", "a1"), agentType: READERS[3], at: at(0), run: null, entries: [] } })).toEqual([]));
  test("each of these rules stands in the module's list", () => {
    const ofModule: readonly string[] = rules.map(({ name }) => name);
    expect(startRules).toHaveLength(4);
    for (const { name } of startRules) expect(ofModule).toContain(name);
  });
});

describe("RUN", () => {
  const reply = idOf("reply", "r1");
  const awaited: Ran = { kind: "reply-awaited", reply, turn: 1, digest: idOf("digest", "a".repeat(64)), replies: ["approve"], sentence: "Is it right?", replyLine: "Reply: approve" };
  const used: ReplyUse = { at: ago(5), core: CORE, session: idOf("session", SESSION), call: null, said: "approve" };
  test("one that was not begun here is none, also where a record of that name lies there", async () => {
    const one = world();
    expect(await runOf(RUN, await storeOf(one))).toBeNull();
    put(keptAt(one, runRecord.place, { run: RUN }), "");
    expect(await runOf(RUN, await storeOf(one))).toBeNull();
  });
  test("one that was begun has the state its record gives, and one with no record yet the state of a run at its start", async () => {
    const one = world();
    keepRun(one, [given("I1", "one"), { kind: "step-taken", step: 4 }]);
    const state = await runOf(RUN, await storeOf(one));
    expect([state?.step, state?.instructions.map(({ words }) => words), state?.closed]).toEqual([4, ["one"], null]);
    const bare = world();
    keepRunAs(bare, RUN, { at: ago(900) });
    expect((await runOf(RUN, await storeOf(bare)))?.step).toBe(0);
  });
  test("a waiting reply that was used is so once, also where the record names it twice, and another of the run is not", async () => {
    const one = world();
    keepRun(one, [awaited, { ...awaited, reply: idOf("reply", "r2") }, awaited]);
    put(keptAt(one, replyUse.place, { run: RUN, reply }), write(replyUse, used));
    const replies = (await runOf(RUN, await storeOf(one)))?.replies;
    expect(replies?.size).toBe(2);
    expect(replies?.get(reply)?.used).toEqual(used);
    expect(replies?.get(idOf("reply", "r2"))?.used).toBeNull();
  });
  const damaged: readonly (readonly [string, (one: World) => string, string])[] = [
    ["its beginning", (one) => keptAt(one, runBegun.place, { run: RUN }), " was not read: damaged"],
    ["a line of its record", (one) => keptAt(one, runRecord.place, { run: RUN }), " is damaged at line 1"],
    ["the use of a reply", (one) => keptAt(one, replyUse.place, { run: RUN, reply }), " was not read: damaged"],
  ];
  for (const [what, path, says] of damaged) {
    test(`with ${what} damaged there is no state`, async () => {
      const one = world();
      keepRun(one, [awaited]);
      const store = await storeOf(one);
      expect((await runOf(RUN, store))?.replies.size).toBe(1);
      put(path(one), path(one).endsWith("record.jsonl") ? "{}\n" : "{}");
      await expect(runOf(RUN, store)).rejects.toThrow(`${relative(store.protected.path, path(one))}${says}`);
    });
  }
});

// ---- beside the shell

/** What an agent was told, by what it is and not by the text it stood in, since the shell has six texts where this has three. */
interface Heeded {
  readonly pages: readonly string[];
  readonly scratch: string | null;
  readonly instructions: readonly string[];
  readonly sentToRead: boolean;
  readonly notToldApart: boolean;
}
interface Case {
  readonly what: string;
  readonly starts: Readonly<Record<string, Started>>;
  readonly type: string;
  readonly agent: string;
  readonly instructions?: readonly string[];
  /** The task each of these instructions is given for here, in their order. The shell gives none for a task, and says every one to every agent. */
  readonly tasks?: readonly string[];
}
/** A word of this program's own beside what the shell says: which task's agent an instruction is for. */
const FOR_TASK = / — only if your task is [^:]+: /;
function heededIn(told: string, notToldApart: boolean): Heeded {
  const titles = TITLED.filter((name) => told.split("\n").includes(TITLES[name]));
  return {
    pages: [...(told.includes("SURVIVAL-BEGIN") ? ["survival"] : []), ...titles], scratch: SCRATCH.exec(told)?.[1]?.split("/").at(-1) ?? null,
    instructions: [...told.matchAll(/^instruction: .*$/gm)].map(([line]) => line.replace(FOR_TASK, " — ")), sentToRead: told.includes("Standing instructions of this run bind you, and they are"), notToldApart,
  };
}
const AGENT = "a1b2c3";
const reviewer = (name: string, questions: string, more: Partial<Started> = {}): Started => ({ name, role: READERS[3], questions, ...more });
const builds = (task: string): Started => ({ name: task, role: WRITERS[0], task });
const EACH = ["for the first", "for the second", "for all or the third"];
const CASES: readonly Case[] = [
  ...WRITERS.map((type): Case => ({ what: `${type} that waits`, starts: { c1: { name: "T1", role: type } }, type, agent: AGENT })),
  ...READERS.map((type): Case => ({ what: `${type} that is asked nothing`, starts: { c1: { name: "R1", role: type } }, type, agent: AGENT })),
  ...["evidence", "adversarial", "structure", "evidence,adversarial,structure"].map((questions): Case => ({ what: `a review of ${questions}`, starts: { c1: reviewer("R1", questions) }, type: READERS[3], agent: AGENT })),
  { what: "an agent of bionic's with no call", starts: {}, type: READERS[2], agent: AGENT },
  { what: "an agent of the harness's own", starts: {}, type: "general-purpose", agent: AGENT },
  { what: "a start that names no agent", starts: { c1: reviewer("R1", "evidence") }, type: READERS[3], agent: "" },
  { what: "a teammate, by its name", starts: { c1: reviewer("mate", "evidence") }, type: "mate", agent: AGENT },
  { what: "an agent that is joined, beside one that waits", starts: { c1: reviewer("R1", "evidence", { agent: AGENT }), c2: reviewer("R2", "structure") }, type: READERS[3], agent: AGENT },
  { what: "one that waits beside one that has its agent", starts: { c1: reviewer("R1", "evidence"), c2: reviewer("R2", "structure", { agent: "a-other" }) }, type: READERS[3], agent: AGENT },
  { what: "two that wait and ask the same", starts: { c1: reviewer("R1", "evidence"), c2: reviewer("R2", "evidence") }, type: READERS[3], agent: AGENT },
  { what: "two that wait and ask for different reviews", starts: { c1: reviewer("R1", "evidence"), c2: reviewer("R2", "structure") }, type: READERS[3], agent: AGENT },
  { what: "one of the last minutes beside an older one", starts: { c1: reviewer("R1", "evidence", { ago: 900 }), c2: reviewer("R2", "structure") }, type: READERS[3], agent: AGENT },
  { what: "an older one alone", starts: { c1: reviewer("R1", "evidence", { ago: 900 }) }, type: READERS[3], agent: AGENT },
  { what: "one of this plan beside one of another", starts: { c1: reviewer("R1", "evidence"), c2: reviewer("R2", "structure", { run: "run-2" }) }, type: READERS[3], agent: AGENT },
  { what: "an agent with standing instructions", starts: { c1: { name: "T1", role: WRITERS[0] } }, type: WRITERS[0], agent: AGENT, instructions: ["push as the named account only", "keep each reply short"] },
  { what: "an agent of the harness's own with a standing instruction", starts: {}, type: "general-purpose", agent: AGENT, instructions: ["keep each reply short"] },
  { what: "two that build, for two tasks, with an instruction for each and one for all", starts: { c1: builds("T1"), c2: builds("T2") }, type: WRITERS[0], agent: AGENT, instructions: EACH, tasks: ["T1", "T2"] },
  { what: "two that build for one task, with an instruction for it and one for all", starts: { c1: builds("T1"), c2: { ...builds("T1"), name: "T1-again" } }, type: WRITERS[0], agent: AGENT, instructions: ["for the first", "for all"], tasks: ["T1"] },
  { what: "three that wait and ask the same, for three tasks", starts: Object.fromEntries(["T1", "T2", "T3"].map((task): readonly [string, Started] => [task, reviewer(`R-${task}`, "evidence", { task })])), type: READERS[3], agent: AGENT, instructions: EACH, tasks: ["T1", "T2", "T3"] },
  { what: "two that wait and ask for different reviews, for two tasks", starts: { c1: reviewer("R1", "evidence", { task: "T1" }), c2: reviewer("R2", "structure", { task: "T2" }) }, type: READERS[3], agent: AGENT, instructions: EACH, tasks: ["T1", "T2"] },
  { what: "one of the last minutes beside an older one, for two tasks", starts: { c1: { ...builds("T1"), ago: 900 }, c2: builds("T2") }, type: WRITERS[0], agent: AGENT, instructions: EACH, tasks: ["T1", "T2"] },
  { what: "two that wait, both of more than five minutes ago, for two tasks", starts: { c1: { ...builds("T1"), ago: 900 }, c2: { ...builds("T2"), ago: 800 } }, type: WRITERS[0], agent: AGENT, instructions: EACH, tasks: ["T1", "T2"] },
  // Another call stands, since without any the shell keeps no list and gives one that builds no page for it.
  { what: "one that builds with no call of its own, and an instruction for each of two tasks", starts: { c1: reviewer("R1", "evidence", { agent: "a-other" }) }, type: WRITERS[0], agent: AGENT, instructions: EACH, tasks: ["T1", "T2"] },
  { what: "instructions that are too long", starts: { c1: { name: "T1", role: WRITERS[0] } }, type: WRITERS[0], agent: AGENT, instructions: ["word ".repeat(1900).trim()] },
];

describe("SHELL", () => {
  /** Lays the session and its agent list out as the shell keeps them, gives the instructions by the shell's own verb, and reports the start to its six entries at once, as the harness does. */
  const ask = `
    set +u
    sid=${SESSION}; here="$PWD"; mkdir -p .bionic/tmp "$HOME/.claude"; export CLAUDE_CONFIG_DIR="$HOME/.claude" CLAUDE_CODE_SESSION_ID="$sid" CLAUDE_PROJECT_DIR=
    git init -q . && git -c user.name=a -c user.email=a@example.invalid commit -q --allow-empty -m seed
    : > ".bionic/tmp/engaged-$sid.state"
    plan=none
    if [ -s instructions ]; then
      for lib in resolve-roots assert plan-fixture bound-marker; do . "$SHELL_TREE/tests/lib/$lib.sh"; done
      plan="$here/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
      plan_fixture "$plan" wave > /dev/null && bound_marker "$here" "$sid" "$plan" > /dev/null 2>&1
      while IFS= read -r words; do bash "$SHELL_TREE/hooks/session-poker.sh" instruct "$words" > /dev/null 2>&1 || echo "not given"; done < instructions
    fi
    [ ! -s roster ] || { echo '# roster-state/v1'; while IFS= read -r row; do printf '%s\\n' "\${row/PLAN/$plan}"; done < roster; } > ".bionic/tmp/roster-$sid.state"
    for entry in "" evidence adversarial structure severity build; do
      bash "$SHELL_TREE/hooks/execution-recorder.sh" $entry < event > "told-$entry" &
    done
    wait
    cat told-* | jq -r '.hookSpecificOutput.additionalContext // empty'
    ! grep -q '^start-unchecked/v1' ".bionic/tmp/roster-$sid.state" 2> /dev/null || echo NOT-TOLD-APART`;
  const iso = (seconds: number): string => ago(seconds);
  const row = (call: string, { name, role, questions, ago: seconds = 2, run = RUN, agent = "" }: Started): string =>
    `roster-state/v1|status=${agent === "" ? "intended" : "confirmed"}|session=${SESSION}|name=${name ?? ""}|agent_id=${agent}|launched_at=${iso(seconds)}|subagent_type=${role ?? ""}|model=|deliverable=|source=declared|duration=|progress=|claims=|cadence=|absent=|waiver=|tool_use_id=${call}|plan=${run === RUN ? "PLAN" : "/other.plan.md"}${questions === undefined ? "" : `|questions=${questions}`}`;

  async function ours({ starts, type, agent, instructions, tasks = [] }: Case): Promise<Heeded> {
    const { one, claude } = made({ starts, run: (instructions ?? []).map((words, i) => given(`I${i + 1}`, words, { task: tasks[i] === undefined ? null : idOf("task", tasks[i]) })) });
    await using open = claude;
    const { context } = await start(open, type, agent);
    return heededIn(context.join("\n"), recordOf(one).some(({ kind }) => kind === "agents-not-told-apart"));
  }

  test("each of these starts tells the agent what the shell told it, and is recorded as not told apart where the shell's was", async () => {
    const shell = await shellAnswers({
      commit: FINAL_BUILD, load: [], ask, inputs: CASES, limit: 240,
      given: ({ starts, type, agent, instructions = [] }) => ({ files: {
        event: JSON.stringify({ session_id: SESSION, transcript_path: "/irrelevant.jsonl", agent_id: agent, agent_type: type, hook_event_name: "SubagentStart" }),
        roster: Object.entries(starts).map(([call, one]) => `${row(call, one)}\n`).join(""), instructions: instructions.map((words) => `${words}\n`).join(""),
      } }),
      read: ({ out }) => {
        if (out.includes("not given")) throw new Error("the shell took no instruction");
        return heededIn(out, out.split("\n").includes("NOT-TOLD-APART"));
      },
    });
    const own = new Map(await Promise.all(CASES.map(async (one) => [one.what, await ours(one)] as const)));
    const at = ({ what }: Case): Heeded | undefined => own.get(what);
    expect(differences(shell, at)).toEqual([]);
    // It is told of where one page of one start is missing.
    expect(differences(shell, (one) => (one.type === WRITERS[1] ? { ...own.get(one.what), pages: ["survival"] } : own.get(one.what)))).toHaveLength(1);
    expect([shell.filter(({ value }) => value.pages.length > 0).length, shell.filter(({ value }) => value.notToldApart).length, shell.filter(({ value }) => value.instructions.length > 0).length, shell.filter(({ value }) => value.sentToRead).length]).toEqual([28, 2, 9, 1]);
  }, 300_000);
});
