// The answer to a permission request from end to end: who answers it, each rule on a request it denies and one it lets pass, which of two
// reasons is told, whose grant is asked about, and what is said where the store cannot be read. Each case is put to the plugin as it
// ships, through the stub, and to the released shell, whose answer stands beside ours.
import "./preload.ts";
import { afterAll, describe, expect, test } from "bun:test";
import { appendFileSync, chmodSync, existsSync, mkdirSync, readdirSync, readFileSync, renameSync, symlinkSync, writeFileSync } from "node:fs";
import { userInfo } from "node:os";
import { dirname, join } from "node:path";
import { readEvent } from "../payload/ts/claude-code/events-in.ts";
import { succeeded } from "../payload/ts/core/result.ts";
import type { Refusal } from "../payload/ts/domain/declared.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { write } from "../payload/ts/formats/format.ts";
import { runRecord } from "../payload/ts/formats/records/run-record.ts";
import { sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { makeStore } from "../payload/ts/system/store.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { type Answer as Compared, shellAnswers } from "./compare/tool.ts";
import { idOf } from "./formats/samples.ts";
import { session as sessionWith, SHIPPED, type World } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { type Entry, type Setting, worldOf } from "./support/guarded-command.ts";
import { git } from "./support/host.ts";
import { handedOver, SAMPLES } from "./support/listed-event.ts";
import { CORE, keepJoin, keptAt, lineOf, SESSION } from "./support/recorded-session.ts";
import { at } from "./support/rule-cases.ts";
import { keepBrief, planAt, put, RUN } from "./support/run-on-disk.ts";
import { valueOf } from "./support/value-of.ts";

// ---- the world of a case

/** What stands in the project, by the one thing each world is for. In all but one the run's branch is checked out in the project's folder. */
const WORLDS = {
  "a run": {},
  "a run whose branch is checked out in another folder": { branch: "trunk", then: (one) => git(one.project, "worktree", "add", "-q", join(one.project, ".worktrees/run"), "work") },
  "no run": { noRun: true },
  "a session in which bionic is not active": { inactive: true },
  "a project that leaves it to the principal": { configuration: "permission-answers: false\n" },
  "a plan that is gone": { then: (one) => renameSync(planAt(one), `${planAt(one)}.gone`) },
} as const satisfies Readonly<Record<string, Setting>>;
type Where = keyof typeof WORLDS;

const [TREE, REPORT, OTHER] = ["24-T1", ".bionic/docs/record/R1.md", "24-T2"];
/** An agent with a worktree, one that writes a report, one whose brief names a folder, and one whose worktree is gone. None has the id of the last. */
const AGENTS = { writer: "a1", reader: "a2", vague: "a3", "without its worktree": "a4", stranger: "a9" } as const;
type By = keyof typeof AGENTS;
const PERMITTED: Entry = { kind: "standing-permission-given", permission: idOf("permission", "P1"), action: "tag", object: "git tag v9", words: null, direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_yes") } };
const HEAD = ["requirements: specs/a.requirements.md", "spec: specs/a.spec.md"];

const topOf = ({ project }: World): string => dirname(project);
function prepared(where: Where): World {
  const setting: Setting = WORLDS[where];
  const run = setting.noRun === true ? null : idOf("run", RUN);
  const started = (by: By, name: string, worktree: string | null, brief: string | null) =>
    ({ kind: "agent-started", agentCall: idOf("tool-call", `toolu_${AGENTS[by]}`), name, role: worktree === null ? "bionic:critic" : "bionic:implementor", run, task: null, worktree: worktree === null ? null : idOf("worktree", worktree), brief: brief === null ? null : idOf("document", brief) }) as const;
  const one = worldOf({
    ...setting, head: HEAD, run: [PERMITTED], worktrees: { [TREE]: { agent: "digger" } },
    entries: [started("writer", "digger", TREE, null), started("reader", "walker", null, "b-reader"), started("vague", "looker", null, "b-vague"), started("without its worktree", "last", "24-T9", null)],
  });
  for (const by of ["writer", "reader", "vague", "without its worktree"] as const) keepJoin(one, `toolu_${AGENTS[by]}`, AGENTS[by], at(3));
  keepBrief(one, "b-reader", `Expected artifact: ${REPORT}`);
  keepBrief(one, "b-vague", "Expected artifact: .bionic/docs/record/walks");
  const { project } = one;
  git(project, "worktree", "add", "-q", "-b", `wt/${OTHER}`, join(project, ".worktrees", OTHER));
  const top = topOf(one);
  for (const folder of ["scratch/old", "temp", "far", "home/.ssh", "project/.bionic/docs/record/walks"]) mkdirSync(join(top, folder), { recursive: true });
  for (const file of ["src/a.ts", ".bionic/docs/specs/a.spec.md", ".bionic/docs/specs/a.requirements.md", ".bionic/docs/specs/b.spec.md", REPORT]) put(join(project, file), "x\n");
  symlinkSync(join(project, ".worktrees", TREE), join(top, "far/into"));
  mkdirSync(join(project, ".worktrees", TREE, "sub"));
  symlinkSync(join(project, ".worktrees", TREE, "sub"), join(top, "far/sub"));
  symlinkSync(join(top, "far"), join(project, ".worktrees", TREE, "out"));
  symlinkSync("loop", join(project, ".worktrees", TREE, "loop"));
  return one;
}

const opened: { readonly claude: ClaudeCode }[] = [];
const worlds = new Map<Where, { readonly one: World; readonly claude: ClaudeCode }>();
function at_(where: Where): { readonly one: World; readonly claude: ClaudeCode } {
  const there = worlds.get(where);
  if (there !== undefined) return there;
  const one = prepared(where);
  const made = { one, claude: openIn(one) };
  worlds.set(where, made);
  return made;
}
function openIn(one: World, more: Readonly<Record<string, string>> = {}): ClaudeCode {
  const claude = sessionWith(SHIPPED, { session: SESSION, env: { HOME: join(topOf(one), "home"), TMPDIR: join(topOf(one), "temp") }, ...more }, one);
  opened.push({ claude });
  return claude;
}
afterAll(async () => {
  for (const { claude } of opened) await claude.close();
});

// ---- a request, in the words of neither side

/** The places in a text, which each side puts its own folder in for. */
const inProject = (project: string) => ({
  project, tree: `${project}/.worktrees/${TREE}`, run: `${project}/.worktrees/run`, other: `${project}/.worktrees/${OTHER}`, record: `${project}/.bionic/docs/record`, docs: `${project}/.bionic/docs`,
});
type PlaceName = keyof ReturnType<typeof inProject> | "scratch" | "far" | "home" | "own";
function placesOf(one: World): Readonly<Record<PlaceName, string>> {
  const top = topOf(one);
  return { ...inProject(one.project), scratch: join(top, "scratch"), far: join(top, "far"), home: join(top, "home"), own: join(top, "temp", `bionic-3-scratch-${userInfo().uid}`, SESSION) };
}
type Places = ReturnType<typeof placesOf>;
const isPlace = (name: string, places: Places): name is PlaceName => Object.hasOwn(places, name);
const filled = (text: string, places: Places): string => text.replace(/\{(\w+)\}/g, (whole, name: string) => (isPlace(name, places) ? places[name] : whole));

interface Case {
  readonly in?: Where;
  /** None for the session's main thread. */
  readonly by?: By;
  readonly mode?: string;
  /** From where the call is made. The project's folder where it is not said. */
  readonly from?: string;
  /** A command, or a tool with its input. */
  readonly does: string | readonly [tool: string, input: Readonly<Record<string, unknown>>];
  readonly says: "allowed" | "left" | ((places: Places) => Refusal);
  /** What is told beside that. */
  readonly beside?: (places: Places) => Refusal;
  /** What the shell says, where it is not the same kind of answer, and why. */
  readonly shell?: readonly ["allowed" | "left" | "denied", why: string];
}
const writes = (path: string): Case["does"] => ["Write", { file_path: path, content: "one\n" }];
const reads = (path: string): Case["does"] => ["Read", { file_path: path }];

/** What each of them is granted. */
type Granted = Pick<Extract<Refusal, { readonly rule: "each-file-lies-in-the-grant" }>["facts"], "by" | "write" | "delete" | "more">;
const LEAD = ({ scratch, own, project, tree, docs, record }: Places): Granted => {
  const all = [scratch, own, project, tree, `${docs}/plans/a.plan.md`, `${docs}/specs/a.requirements.md`, `${docs}/specs/a.spec.md`, record];
  return { by: "orchestrator", write: all, delete: all, more: 0 };
};
const ELSEWHERE = ({ scratch, own, run, tree, docs, record }: Places): Granted => {
  const all = [scratch, own, run, tree, `${docs}/plans/a.plan.md`, `${docs}/specs/a.requirements.md`, `${docs}/specs/a.spec.md`, record];
  return { by: "orchestrator", write: all, delete: all, more: 0 };
};
const UNBOUND = ({ scratch, own }: Places): Granted => ({ by: "session", write: [scratch, own], delete: [scratch, own], more: 0 });
const WRITER = ({ scratch, own, tree, record }: Places): Granted => ({ by: "writing-agent", write: [scratch, own, tree, record], delete: [scratch, own, tree], more: 0 });
const READER = ({ scratch, own, project }: Places): Granted => ({ by: "read-only-agent", write: [scratch, own, `${project}/${REPORT}`], delete: [scratch, own], more: 0 });
const NO_REPORT = ({ scratch, own }: Places): Granted => ({ by: "read-only-agent", write: [scratch, own], delete: [scratch, own], more: 0 });

type Because<Rule extends Refusal["rule"]> = Extract<Refusal, { readonly rule: Rule }>["facts"] extends { readonly because: infer Why } ? Why : never;
const outside = (path: string, access: "write" | "delete", of: (places: Places) => Granted, because: Because<"each-file-lies-in-the-grant"> = "outside", more = 0) => (places: Places): Refusal =>
  ({ rule: "each-file-lies-in-the-grant", says: "refuse", facts: { path: filled(path, places), access, because, ...of(places), more } });
const shared = (path: string, access: "write" | "delete", of: (places: Places) => Granted, because: Because<"no-grant-for-shared-folders">, more = 0) => (places: Places): Refusal =>
  ({ rule: "no-grant-for-shared-folders", says: "refuse", facts: { path: filled(path, places), access, because, ...of(places), more } });
const own = (path: string, access: "write" | "delete", of: (places: Places) => Granted, more = 0) => (places: Places): Refusal =>
  ({ rule: "no-grant-for-bionics-own-files", says: "refuse", facts: { path: filled(path, places), access, ...of(places), more } });
const lost = (path: string, access: "write" | "delete", of: (places: Places) => Granted, more = 0) => (places: Places): Refusal =>
  ({ rule: "no-grant-for-a-place-not-found", says: "refuse", facts: { path: filled(path, places), access, ...of(places), more } });
type Why = Extract<Refusal, { readonly rule: "no-grant-for-what-is-not-known" }>["facts"]["why"];
const unknown = (why: Why, part: string, of: (places: Places) => Granted, more = 0) => (places: Places): Refusal =>
  ({ rule: "no-grant-for-what-is-not-known", says: "refuse", facts: { why, part: filled(part, places), ...of(places), more } });
type Category = Extract<Refusal, { readonly rule: "reserved-action-is-not-granted" }>["facts"]["category"];
const reserved = (category: Category, by: Granted["by"]) => (): Refusal => ({ rule: "reserved-action-is-not-granted", says: "refuse", facts: { category, by } });

const ASKS = "git tag v9";
const LINK = "a removal through a link takes the link itself, which stands outside of the grant";

/** Each case by what it is about. */
const CASES: Readonly<Record<string, Case>> = {
  // who answers
  "a question to the principal": { does: ["AskUserQuestion", { questions: [] }], says: "left" },
  "a question an agent puts to the principal": { by: "writer", does: ["ExitPlanMode", {}], says: "left" },
  "a tool of bionic's own, which asks by the event before it where it has something to ask": {
    does: ["mcp__plugin_bionic_core__override_request", { key: "0123" }], says: "left", shell: ["denied", "a yes to a tool of bionic's own is the principal's alone"],
  },
  "a tool of bionic's own that only reads, asked for by an agent": {
    by: "writer", does: ["mcp__plugin_bionic_core__report_status", {}], says: "left", shell: ["denied", "a yes to a tool of bionic's own is the principal's alone"],
  },
  "a session whose principal chose to be asked": { mode: "default", does: writes("{tree}/a.ts"), says: "left" },
  "a session whose principal chose to be asked of all but edits": { mode: "acceptEdits", does: writes("{tree}/a.ts"), says: "left" },
  "a session that Claude Code judges for": { mode: "auto", does: writes("{tree}/a.ts"), says: "allowed" },
  "a session in which bionic is not active": { in: "a session in which bionic is not active", does: writes("{tree}/a.ts"), says: "left" },
  "a project that leaves it to the principal": { in: "a project that leaves it to the principal", does: writes("{tree}/a.ts"), says: "left" },
  "a command that asks the principal": { does: "git tag v10", says: "left" },
  "a command of which a part may hide such an action": { does: "$RUN gh pr merge 7", says: "left" },
  "a command the principal permitted beforehand": { does: ASKS, says: "allowed", shell: ["left", "a permission is found by what the command does and not by a number in its text"] },
  "a command the principal permitted beforehand, typed by an agent": { by: "writer", does: ASKS, says: "left" },
  "a write that changes when the principal is asked": { does: ["Write", { file_path: "{project}/.bionic/config.yaml", content: "permission-screen: off\n" }], says: "left" },
  "a command that writes the file which says when the principal is asked": { does: "echo a > {project}/.bionic/config.yaml", says: "left" },
  // the grant of the one who asks
  "the main thread writes in the run's checkout": { does: writes("{project}/src/b.ts"), says: "allowed" },
  "the main thread writes in a worktree of the run": { in: "a run whose branch is checked out in another folder", does: writes("{tree}/a.ts"), says: "allowed" },
  "the main thread writes in the folder the run's branch is checked out in": { in: "a run whose branch is checked out in another folder", does: writes("{run}/a.ts"), says: "allowed" },
  "the main thread writes in a folder that is none of the run's": {
    in: "a run whose branch is checked out in another folder", does: writes("{project}/src/a.ts"), says: outside("{project}/src/a.ts", "write", ELSEWHERE),
  },
  "the main thread writes in a worktree that is none of the run's": {
    in: "a run whose branch is checked out in another folder", does: writes("{other}/a.ts"), says: outside("{other}/a.ts", "write", ELSEWHERE),
  },
  "the main thread writes the run's plan": { in: "a run whose branch is checked out in another folder", does: writes("{docs}/plans/a.plan.md"), says: "allowed" },
  "the main thread writes the run's design": { in: "a run whose branch is checked out in another folder", does: writes("{docs}/specs/a.spec.md"), says: "allowed" },
  "the main thread writes the run's requirements": { in: "a run whose branch is checked out in another folder", does: writes("{docs}/specs/a.requirements.md"), says: "allowed" },
  "the main thread removes a file of the run's record": { does: "rm {record}/R1.md", says: "allowed" },
  "a session that directs no run writes in its folder for passing files": { in: "no run", does: writes("{scratch}/a.txt"), says: "allowed" },
  "a session that directs no run writes in bionic's folder for passing files": { in: "no run", does: writes("{own}/a.txt"), says: "allowed", shell: ["denied", "the shell's folder for passing files has another name"] },
  "a session that directs no run writes in the project": { in: "no run", does: writes("{project}/src/a.ts"), says: outside("{project}/src/a.ts", "write", UNBOUND) },
  "an agent writes in its worktree": { by: "writer", does: writes("{tree}/a.ts"), says: "allowed" },
  "an agent writes in its worktree by a command": { by: "writer", from: "{tree}", does: "touch a.ts && rm -f a.ts", says: "allowed" },
  "an agent writes in the project": { by: "writer", does: writes("{project}/src/a.ts"), says: outside("{project}/src/a.ts", "write", WRITER) },
  "an agent writes in the record of its run": { by: "writer", does: writes("{record}/T1.md"), says: "allowed" },
  "an agent removes a file of the record of its run": { by: "writer", does: "rm {record}/R1.md", says: outside("{record}/R1.md", "delete", WRITER, "may-only-add") },
  "an agent without a worktree writes its report": { by: "reader", does: writes("{record}/R1.md"), says: "allowed" },
  "an agent without a worktree writes another file of the record": { by: "reader", does: writes("{record}/R2.md"), says: outside("{record}/R2.md", "write", READER) },
  "an agent whose brief names a folder for its report": { by: "vague", does: writes("{record}/walks/R1.md"), says: outside("{record}/walks/R1.md", "write", NO_REPORT) },
  "an agent whose worktree is gone": { by: "without its worktree", does: writes("{project}/.worktrees/24-T9/a.ts"), says: outside("{project}/.worktrees/24-T9/a.ts", "write", NO_REPORT) },
  "an agent on no list": { by: "stranger", does: writes("{scratch}/a.txt"), says: () => ({ rule: "permission-request-can-be-judged", says: "refuse", facts: { because: "agent-not-recorded", fault: "a9" } }) },
  "the plan of the run is gone, and the main thread writes in its folder for passing files": { in: "a plan that is gone", does: writes("{scratch}/a.txt"), says: "allowed" },
  "the plan of the run is gone, and the main thread writes in the run's checkout": {
    in: "a plan that is gone", does: writes("{project}/src/a.ts"), says: outside("{project}/src/a.ts", "write", UNBOUND),
    beside: ({ docs }) => ({ rule: "permission-request-can-be-judged", says: "refuse", facts: { because: "run-not-read", fault: `${docs}/plans/a.plan.md` } }),
  },
  // what is never granted
  "a file is read": { by: "reader", does: reads("{project}/src/a.ts"), says: "allowed" },
  "a command that only reads": { by: "reader", does: "cat {far}/a | wc -l", says: "allowed" },
  "credentials are read": { does: reads("{home}/.ssh/id_rsa"), says: reserved("credentials", "orchestrator") },
  "a command reads credentials": { by: "writer", does: "cat ~/.ssh/id_rsa", says: reserved("credentials", "writing-agent") },
  "a file of bionic's own is written": { does: writes("{project}/.bionic/state/a.json"), says: own("{project}/.bionic/state/a.json", "write", LEAD) },
  "a program nobody knows": { by: "writer", from: "{tree}", does: "make all", says: unknown("program-not-known", "make all", WRITER) },
  "a tool nobody knows": { does: ["WebFetch", { url: "http://h.invalid", prompt: "a" }], says: unknown("tool-not-known", "WebFetch", LEAD) },
  "a path that leads round in a circle": { by: "writer", does: writes("{tree}/loop"), says: lost("{tree}/loop", "write", WRITER) },
  "git's own folder": { does: writes("{project}/.git/config"), says: shared("{project}/.git/config", "write", LEAD, "git") },
  "a document that is not the run's": { does: writes("{docs}/specs/b.spec.md"), says: shared("{docs}/specs/b.spec.md", "write", LEAD, "shared") },
  "the whole project is removed": { does: "rm --recursive {project}", says: "left", shell: ["denied", "the file that says when the principal is asked goes with it, and that is theirs to permit"] },
  "a folder of the grant is removed": { does: "rm --recursive {scratch}", says: outside("{scratch}", "delete", LEAD, "the-folder-itself") },
  "what is in a folder of the grant is removed": { does: "rm --recursive {scratch}/old", says: "allowed" },
  // where a link leads
  "a write through a link that leads out of the grant": { by: "writer", does: writes("{tree}/out/a.ts"), says: outside("{far}/a.ts", "write", WRITER) },
  "a write through a folder that is a link into the grant": { by: "writer", does: writes("{far}/into/a.ts"), says: "allowed" },
  "a removal of a link that stands outside and leads into the grant": { by: "writer", does: "rm {far}/sub", says: outside("{far}/sub", "delete", WRITER), shell: ["allowed", LINK] },
  "a removal of a link that stands in the grant and leads to a folder of it": { by: "writer", does: "rm {tree}/out/sub", says: outside("{far}/sub", "delete", WRITER), shell: ["allowed", LINK] },
  // which of two reasons is told
  "credentials, and a file outside": { by: "writer", does: "cat ~/.ssh/id_rsa > {far}/a", says: reserved("credentials", "writing-agent") },
  "credentials, and a file of bionic's own": { does: "cat ~/.ssh/id_rsa > {project}/.bionic/state/a", says: reserved("credentials", "orchestrator") },
  "a file of bionic's own, and a program nobody knows": { does: "make; echo a > {project}/.bionic/state/a", says: own("{project}/.bionic/state/a", "write", LEAD, 1) },
  "a program nobody knows, and a path that leads round in a circle": { by: "writer", does: "make; echo a > {tree}/loop", says: unknown("program-not-known", "make", WRITER, 1) },
  "a path that leads round in a circle, and git's own folder": { by: "writer", does: "echo a > {project}/.git/config; echo a > {tree}/loop", says: lost("{tree}/loop", "write", WRITER, 1) },
  "git's own folder, and a file outside": { by: "writer", does: "echo a > {far}/a; echo a > {project}/.git/config", says: shared("{project}/.git/config", "write", WRITER, "git", 1) },
};

const inputOf = ({ does }: Case, places: Places): { readonly tool: string; readonly input: Readonly<Record<string, unknown>> } => {
  const [tool, input] = typeof does === "string" ? ["Bash", { command: does, description: "Do it" }] as const : does;
  return { tool, input: Object.fromEntries(Object.entries(input).map(([name, value]) => [name, typeof value === "string" ? filled(value, places) : value])) };
};
const typeOf = (by: By): string => (by === "writer" || by === "without its worktree" ? "bionic:implementor" : "bionic:critic");
async function answered(one: World, claude: ClaudeCode, asked: Case, came: "answer" | "failure" = "answer"): Promise<{ readonly decision: Heard["decision"]; readonly reasons: readonly string[] }> {
  const places = placesOf(one);
  const { tool, input } = inputOf(asked, places);
  const { decision, reasons, entries, context, notices } = await claude.happened("PermissionRequest", tool, {
    permission_mode: asked.mode ?? "bypassPermissions", cwd: filled(asked.from ?? "{project}", places), scratchpad_dir: places.scratch, tool_input: input,
    ...(asked.by === undefined ? {} : { agent_id: AGENTS[asked.by], agent_type: typeOf(asked.by) }),
  });
  expect({ entries, context, notices }).toEqual({ entries: [{ tool: "permission-request", came }], context: [], notices: [] });
  return { decision, reasons };
}
const ALLOWED = { decision: "allowed", reasons: [] } as const;
const LEFT = { decision: "none", reasons: [] } as const;
/** A denial whose one reason holds these words. */
function expectDenied({ decision, reasons: [reason, ...others] }: Awaited<ReturnType<typeof answered>>, words: string): void {
  expect([decision, others]).toEqual(["refused", []]);
  expect(reason).toContain(words);
}
const denied = (...refusals: readonly Refusal[]) => ({ decision: "refused", reasons: [refusals.map((one) => wordingOfRule(one)).join("\n\n")] }) as const;
const said = ({ says, beside }: Case, places: Places) => (says === "allowed" ? ALLOWED : says === "left" ? LEFT : denied(says(places), ...(beside === undefined ? [] : [beside(places)])));
const kindOf = (says: Case["says"]): "allowed" | "left" | "denied" => (typeof says === "function" ? "denied" : says);

/** Every file of the store, so that one more is seen. */
const filesIn = (folder: string): readonly string[] => readdirSync(folder, { recursive: true, encoding: "utf8" }).toSorted();

describe("a permission request", () => {
  for (const [what, asked] of Object.entries(CASES)) {
    test(`${what}: ${kindOf(asked.says)}`, async () => {
      const { one, claude } = at_(asked.in ?? "a run");
      expect(await answered(one, claude, asked)).toEqual(said(asked, placesOf(one)));
    });
  }
  test("nothing is recorded of it", async () => {
    const { one, claude } = at_("a run");
    const stands = (): readonly unknown[] => [filesIn(one.git), filesIn(join(one.project, ".bionic")), readFileSync(keptAt(one, sessionRecord.place, { session: SESSION }), "utf8"), readFileSync(keptAt(one, runRecord.place, { run: RUN }), "utf8")];
    const before = stands();
    expect(await answered(one, claude, { does: writes("{scratch}/b.txt"), says: "allowed" })).toEqual(ALLOWED);
    expect((await answered(one, claude, { does: writes("{far}/b.txt"), says: "allowed" })).decision).toBe("refused");
    expect(stands()).toEqual(before);
  });
});

describe("whose worktree it is", () => {
  const MINE: Case = { by: "writer", does: writes("{tree}/a.ts"), says: "allowed" };
  const owned = (one: World, agentName: string | null, path = join(one.project, ".worktrees", TREE)): void =>
    appendFileSync(keptAt(one, worktreeOwner.place, { worktree: TREE }), `\n${write(worktreeOwner, { at: at(5), core: CORE, session: idOf("session", SESSION), call: null, override: null, run: idOf("run", RUN), task: null, agentName, path, branch: `wt/${TREE}`, base: idOf("commit", "0".repeat(40)) })}`);
  const refused = (one: World) => denied(outside("{tree}/a.ts", "write", NO_REPORT)(placesOf(one)));
  test("one that was given to another agent since is no longer this one's", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    expect(await answered(one, claude, MINE)).toEqual(ALLOWED);
    owned(one, "another");
    expect(await answered(one, claude, MINE)).toEqual(refused(one));
    owned(one, "digger");
    expect(await answered(one, claude, MINE)).toEqual(ALLOWED);
  });
  test("one whose record names a folder that is no worktree gives nothing", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    owned(one, "digger", join(one.project, "src"));
    const src: Case = { by: "writer", does: writes("{project}/src/a.ts"), says: "allowed" };
    expect(await answered(one, claude, src)).toEqual(denied(outside("{project}/src/a.ts", "write", NO_REPORT)(placesOf(one))));
    owned(one, "digger", join(topOf(one), "far/into"));
    expect(await answered(one, claude, MINE)).toEqual(refused(one));
  });
});

describe("where the store cannot be read", () => {
  const SCRATCH: Case = { does: writes("{scratch}/a.txt"), says: "allowed" };
  const notJudged = (because: "record-not-read" | "run-not-read", fault: string): Refusal => ({ rule: "permission-request-can-be-judged", says: "refuse", facts: { because, fault } });
  const OUTSIDE: Case = { by: "writer", does: writes("{far}/a.txt"), says: "allowed" };

  test("a session known to be active whose record is damaged is denied, and one that cannot be read at all leaves it to the principal", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    const record = keptAt(one, sessionRecord.place, { session: SESSION });
    expect(await answered(one, claude, SCRATCH)).toEqual(ALLOWED);
    appendFileSync(record, "\nnot a line of it");
    const line = readFileSync(record, "utf8").split("\n").length;
    expect(await answered(one, claude, SCRATCH)).toEqual(denied(notJudged("record-not-read", `sessions/${SESSION}/record.jsonl is damaged at line ${line}`)));
    expect(await answered(one, claude, { ...SCRATCH, mode: "default" })).toEqual(LEFT);
    expect(await answered(one, claude, { does: "git tag v10", says: "left" })).toEqual(LEFT);
    chmodSync(record, 0o000);
    try {
      expect(await answered(one, claude, SCRATCH)).toEqual(LEFT);
    } finally {
      chmodSync(record, 0o600);
    }
  });
  test("a run whose record is damaged denies the main thread, and takes the run's places out of an agent's grant, which is told where that denies it", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    const record = keptAt(one, runRecord.place, { run: RUN });
    appendFileSync(record, "\nnot a line of it");
    const fault = `runs/${RUN}/record.jsonl is damaged at line ${readFileSync(record, "utf8").split("\n").length}`;
    const main = await answered(one, claude, SCRATCH);
    expect(main).toEqual(denied(notJudged("run-not-read", `whether the session directs a run is not known: ${fault}`)));
    expect(await answered(one, claude, { ...SCRATCH, by: "writer" })).toEqual(ALLOWED);
    const withoutRecord = (places: Places): Granted => ({ ...WRITER(places), write: [places.scratch, places.own, places.tree] });
    expect(await answered(one, claude, OUTSIDE)).toEqual(denied(outside("{far}/a.txt", "write", withoutRecord)(placesOf(one)), notJudged("run-not-read", fault)));
  });
  test("settings that cannot be read leave every request to the principal, for they may say that it is theirs", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    expect(await answered(one, claude, SCRATCH)).toEqual(ALLOWED);
    chmodSync(join(one.project, ".bionic/config.yaml"), 0o000);
    for (const asked of [SCRATCH, OUTSIDE, { does: "touch {scratch}/a", says: "left" } as const]) expect(await answered(one, claude, asked, "failure")).toEqual(LEFT);
  });
  test("where git does not say where the run's branch is checked out, its checkout is not granted, and a denial says why", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    writeFileSync(join(one.project, ".git/config"), "[");
    expect(await answered(one, claude, SCRATCH)).toEqual(ALLOWED);
    const without = (places: Places): Granted => { const all = LEAD(places).write.filter((place) => place !== places.project); return { ...LEAD(places), write: all, delete: all }; };
    const inside: Case = { does: writes("{project}/src/a.ts"), says: "left" };
    expect(await answered(one, claude, inside)).toEqual(denied(outside("{project}/src/a.ts", "write", without)(placesOf(one)), notJudged("run-not-read", "refused")));
  });
  test("a worktree of the run that cannot be looked at is not passed over as one that is gone: the main thread is denied, and told which", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    expect(await answered(one, claude, SCRATCH)).toEqual(ALLOWED);
    chmodSync(join(one.project, ".worktrees"), 0);
    try {
      expect(await answered(one, claude, SCRATCH)).toEqual(denied(notJudged("record-not-read", `it cannot be told what stands at ${join(one.project, ".worktrees/24-T1")}: EACCES`)));
    } finally {
      chmodSync(join(one.project, ".worktrees"), 0o700);
    }
  });
  test("a plan that cannot be read denies the main thread", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    chmodSync(planAt(one), 0o000);
    expectDenied(await answered(one, claude, SCRATCH), `the run of this session cannot be read (it cannot be told what stands at ${planAt(one)}: EACCES)`);
  });
  test("a project of which it cannot be told where it lies is denied, and a command in it that would ask the principal is denied too", async () => {
    const one = prepared("no run");
    const { project, git: inProject, claudeHome } = one;
    // Without a git folder the store stands in Claude Code's own, so it is still read when the project is not.
    renameSync(inProject, `${topOf(one)}/git.gone`);
    const store = valueOf(await makeStore({ folder: project, gitFolder: succeeded(null), claudeHome }));
    put(join(store.protected.path, "sessions", SESSION, "record.jsonl"), `\n${lineOf(at(0), { kind: "session-activated", page: "canonical-sdlc" })}`);
    const claude = openIn(one);
    expect(await answered(one, claude, SCRATCH)).toEqual(ALLOWED);
    renameSync(project, `${project}.gone`);
    symlinkSync(project, project);
    const lost_ = denied({ rule: "permission-request-can-be-judged", says: "refuse", facts: { because: "project-not-found", fault: project } });
    expect(await answered(one, claude, SCRATCH)).toEqual(lost_);
    expect(await answered(one, claude, { does: "git tag v10", says: "left" })).toEqual(lost_);
  });
  test("the record of a worktree that is damaged denies the agent it is of", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    appendFileSync(keptAt(one, worktreeOwner.place, { worktree: TREE }), "\nnot a line of it");
    expectDenied(await answered(one, claude, { ...SCRATCH, by: "writer" }), "what bionic keeps of this session cannot be read");
    expectDenied(await answered(one, claude, SCRATCH), "what bionic keeps of this session cannot be read");
    expect(await answered(one, claude, { ...SCRATCH, by: "reader" })).toEqual(ALLOWED);
  });
  test("a run that was begun and cannot be read denies the main thread of a session", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    writeFileSync(keptAt(one, runBegun.place, { run: RUN }), "{");
    expectDenied(await answered(one, claude, SCRATCH), "the run of this session cannot be read");
  });
  test("a store that is not there leaves it to the principal", async () => {
    const one = prepared("a run");
    const claude = openIn(one);
    chmodSync(join(one.git, "bionic-3"), 0o000);
    try {
      expect(await answered(one, claude, SCRATCH)).toEqual(LEFT);
    } finally {
      chmodSync(join(one.git, "bionic-3"), 0o700);
    }
    expect(await answered(one, claude, SCRATCH)).toEqual(ALLOWED);
  });
});

describe("what the event itself says", () => {
  test("it carries no tool call id, and is matched to its question by the tool and its input", async () => {
    const { one, claude } = at_("a run");
    const sample = { ...SAMPLES["permission-request"], session_id: SESSION, cwd: one.project, permission_mode: "bypassPermissions" };
    expect(sample).not.toHaveProperty("tool_use_id");
    const { tool_name: tool, ...sent } = sample;
    expect(readEvent("permission-request", handedOver("permission-request", sample))).toMatchObject({ ok: true, value: { requested: { of: "bionic-tool", call: { tool: "report_status", arguments: { run: "wave-1" } } } } });
    // The question the event before a tool raised is about the same tool and the same input, and it stays the principal's.
    expect(await claude.happened("PermissionRequest", tool, sent)).toMatchObject({ entries: [{ came: "answer" }], ...LEFT });
    expect(await claude.happened("PermissionRequest", "WebFetch", { ...sent, tool_input: { url: "http://h.invalid" } })).toMatchObject({ entries: [{ came: "answer" }], decision: "refused" });
  });
  test("the session is the event's, where the environment names another", async () => {
    const one = prepared("a run");
    const claude = openIn(one, { coreSession: "before-the-clear" });
    expect(await answered(one, claude, { does: writes("{project}/src/b.ts"), says: "allowed" })).toEqual(ALLOWED);
    expect(existsSync(dirname(keptAt(one, sessionRecord.place, { session: "before-the-clear" })))).toBe(false);
  });
});

// ---- beside the shell

describe("the shell's answer to the same request", () => {
  interface Made extends Case {
    readonly what: string;
  }
  const cases: readonly Made[] = Object.entries(CASES).map(([what, one]) => ({ what, ...one }));
  const HELD: readonly (readonly [by: By, name: string, deliverable: string])[] = [["writer", "digger", ""], ["reader", "walker", ".bionic/docs/record/a/R1.md"], ["vague", "looker", ".bionic/docs/record/a"], ["without its worktree", "last", ""]];
  const PLAN = ["---", "canonical_sdlc_version: 15", "intent: build", "rigor: double", "scale: wave", "working-branch: work", "integration-branch: trunk", ...HEAD, "---", "", "# A plan", ""].join("\n");
  /** The places as the shell's side names them, which puts its own folder in for each. */
  const NAMED: Places = { ...inProject("@TOP@/project"), record: "@TOP@/project/.bionic/docs/record/a", scratch: "@TOP@/scratch", far: "@TOP@/far", home: "@TOP@/home", own: "@TOP@/temp/none-of-the-shells" };
  let asked: Promise<readonly Compared<Made, string>[]> | undefined;
  const shell = (): Promise<readonly Compared<Made, string>[]> => (asked ??= shellAnswers<Made, string>({
    commit: FINAL_BUILD, load: ["payload/scripts/lib/loader.sh", "payload/scripts/lib/run.sh", "payload/scripts/lib/roster.sh", "tests/lib/run-log.sh"], inputs: cases, parts: 2,
    ask: `
      mkdir -p project/src project/.bionic/tmp project/.bionic/docs/plans project/.bionic/docs/specs project/.bionic/docs/record/a project/.worktrees scratch/old temp far home/.ssh
      top="$PWD"; cd project || return 1
      { git init -q . && git checkout -q -b work && git -c user.name=a -c user.email=a@example.invalid commit -q --allow-empty -m one; } >/dev/null 2>&1
      git worktree add -q -b wt/${TREE} .worktrees/${TREE} >/dev/null 2>&1; git worktree add -q -b wt/${OTHER} .worktrees/${OTHER} >/dev/null 2>&1
      cp ../plan .bionic/docs/plans/a.plan.md; : > .bionic/docs/specs/a.spec.md; : > .bionic/docs/specs/a.requirements.md; : > .bionic/docs/record/a/R1.md; : > src/a.ts
      printf 'run/v1|ev=step|n=4|at=2026-10-03T00:00:00Z\\n' > "$(run_log "$PWD/.bionic/docs/plans/a.plan.md")"
      ln -s "$top/project/.worktrees/${TREE}" "$top/far/into"; mkdir .worktrees/${TREE}/sub; ln -s "$top/project/.worktrees/${TREE}/sub" "$top/far/sub"; ln -s "$top/far" .worktrees/${TREE}/out; ln -s loop .worktrees/${TREE}/loop
      bound="$PWD/.bionic/docs/plans/a.plan.md"
      case "$1" in
        "a run whose branch is checked out in another folder") git checkout -q -b trunk; git worktree add -q .worktrees/run work >/dev/null 2>&1 ;;
        "no run") bound=none ;;
        "a project that leaves it to the principal") printf 'permission-answers: false\\n' > .bionic/config.yaml ;;
        "a plan that is gone") rm -f .bionic/docs/plans/a.plan.md ;;
      esac
      [ "$1" = "a session in which bionic is not active" ] || printf 'plan=%s\\n' "$bound" > .bionic/tmp/engaged-${SESSION}.state
      roster_header > .bionic/tmp/roster-${SESSION}.state
      while IFS=$'\\t' read -r name id report; do
        roster_row status=confirmed session=${SESSION} name="$name" agent_id="$id" subagent_type=implementor deliverable="$report" launched_at=2026-10-03T00:00:00Z tool_use_id="call-$id" plan=none >> .bionic/tmp/roster-${SESSION}.state
      done < ../agents
      printf 'workspace/v1|session=${SESSION}|name=digger|path=%s|branch=wt/${TREE}|base=abc1234|plan=none|at=2026-10-03T23:00:00Z\\n' "$PWD/.worktrees/${TREE}" >> .bionic/tmp/workspaces-${SESSION}.state
      sent="$(cat)"; sent="\${sent//@TOP@/$top}"
      printf '%s' "$sent" | env -u CLAUDE_CONFIG_DIR HOME="$top/home" TMPDIR="$top/temp" CLAUDE_PROJECT_DIR="$PWD" CLAUDE_CODE_SESSION_ID=${SESSION} bash "$SHELL_TREE/hooks/permission-answer.sh"`,
    given: (made) => {
      const { tool, input } = inputOf(made, NAMED);
      return {
        args: [made.in ?? "a run"],
        files: { plan: PLAN, agents: HELD.map(([by, name, deliverable]) => `${name}\t${AGENTS[by]}\t${deliverable}\n`).join("") },
        input: JSON.stringify({
          session_id: SESSION, transcript_path: "@TOP@/none.jsonl", hook_event_name: "PermissionRequest", tool_name: tool, tool_input: input, scratchpad_dir: NAMED.scratch,
          cwd: filled(made.from ?? "{project}", NAMED), permission_mode: made.mode ?? "bypassPermissions", ...(made.by === undefined ? {} : { agent_id: AGENTS[made.by], agent_type: typeOf(made.by) }),
        }),
      };
    },
    read: ({ out, rc }) => {
      if (rc !== 0) return `ended with ${rc}`;
      if (out === "") return "left";
      const { behavior, message = "" } = (JSON.parse(out) as { readonly hookSpecificOutput: { readonly decision: { readonly behavior: string; readonly message?: string } } }).hookSpecificOutput.decision;
      return behavior === "allow" ? "allowed" : `denied: ${message}`;
    },
  }));

  for (const { what, says, shell: differs } of cases) {
    const ours = kindOf(says);
    const theirs = differs?.[0] ?? ours;
    test(`${what}: ${differs === undefined ? `both say ${ours}` : `the shell says ${theirs} and we say ${ours}, for ${differs[1]}`}`, async () => {
      const value = (await shell()).find(({ input }) => input.what === what)?.value ?? "";
      // The words of a denial are shown where the two do not say the same.
      expect(value.startsWith(theirs) ? theirs : value).toBe(theirs);
      expect(theirs === ours).toBe(differs === undefined);
    }, 400_000);
  }
});
