// The guardrail on a file write from end to end: each of its rules on a write it refuses or asks about and on one it lets through, which
// of two reasons is told, the session plan it records, and what it does where the store cannot be read or the time is over. Each case is
// put to the plugin as it ships, through the stub, and to the released shell, whose answer stands beside ours.
import "./preload.ts";
import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, symlinkSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { answerEntrance } from "../payload/ts/claude-code/events-in.ts";
import { type Timestamp, timestampAt } from "../payload/ts/core/time.ts";
import type { Question, Refusal } from "../payload/ts/domain/declared.ts";
import { HANDLERS } from "../payload/ts/events/handlers.ts";
import { deadlineOf } from "../payload/ts/events/table.ts";
import { runBegun } from "../payload/ts/formats/claims/run-begun.ts";
import { TASK_COLUMNS } from "../payload/ts/formats/documents/tasks-table.ts";
import { read, write } from "../payload/ts/formats/format.ts";
import { admissionRecord } from "../payload/ts/formats/home-store/admission-record.ts";
import { type RunEntry, runRecord } from "../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../payload/ts/formats/records/session-record.ts";
import { worktreeOwner } from "../payload/ts/formats/records/worktree-owner.ts";
import { wordingOfMessage } from "../payload/ts/messages/message.ts";
import { wordingOfRule } from "../payload/ts/messages/rule.ts";
import { type Clock, clock } from "../payload/ts/system/clock.ts";
import { makeStore } from "../payload/ts/system/store.ts";
import { FINAL_BUILD } from "../tools/ts/recorded.ts";
import { row } from "./compare/plans.ts";
import { type Answer as Compared, shellAnswers } from "./compare/tool.ts";
import { idOf } from "./formats/samples.ts";
import { session, SHIPPED, storeOf, type World, world } from "./start/planted.ts";
import type { ClaudeCode, Heard } from "./stub/claude-code.ts";
import { git } from "./support/host.ts";
import { handedOver, SAMPLES } from "./support/listed-event.ts";
import { keepRun } from "./support/recorded-run.ts";
import { CORE, keepJoin, keepLines, keptAt, lineOf } from "./support/recorded-session.ts";
import { valueOf } from "./support/value-of.ts";

const ago = (seconds: number): Timestamp => valueOf(timestampAt(Date.now() / 1000 - seconds));
const MINUTE = 60;

// ---- a case, in the words of neither side

/** Somebody who writes and is not the main thread. */
interface Agent {
  readonly type: string | null;
  /** What its start was for. None where no entry was made for it. */
  readonly joined?: { readonly worktree: string | null };
  /** The main thread of a session that was started as an agent of this type. It gives the type, and no id. */
  readonly isMain?: true;
}
interface Case {
  /** Where the write goes, as the call gives it. */
  readonly path: string;
  /** The whole text, an edit, or a cell of a notebook. */
  readonly change?: string | { readonly from: string; readonly to: string; readonly every?: boolean } | "cell";
  /** What stands before the write. */
  readonly files?: Readonly<Record<string, string>>;
  /** Each link by where it stands, and where it leads. */
  readonly links?: Readonly<Record<string, string>>;
  /** Of the files, those that git tracks. */
  readonly tracked?: readonly string[];
  readonly by?: Agent;
  /** The agent that the record of the worktree `w1` names last. */
  readonly ownerOfW1?: string;
  /** The folder the call is made from. The project's own where it is not said. */
  readonly from?: string;
  readonly entries?: readonly SessionEntry["entry"][];
  readonly inactive?: true;
  /** What the rule says that refuses or asks, and none where the write goes on. */
  readonly refused?: Refusal;
  readonly asked?: Question;
  /** The rule whose refusal or question the shell gives, and none where it says nothing. */
  readonly shell: string | null;
}
// In a path and in a fact: <top> is the folder that holds the project and Claude Code's own, and <k> three digits no other case has.
const PROJECT = "<top>/project";
const DOCS = `${PROJECT}/.bionic/docs`;
const CONFIG = `${PROJECT}/.bionic/config.yaml`;
const W1 = `${PROJECT}/.worktrees/w1`;
const W2 = `${PROJECT}/.worktrees/w2`;
const MEMORY = "<top>/claude/projects/-work/memory";
/** Ours and the shell's protected folder have each its own name. */
const STORE = `${PROJECT}/.git/<store>`;
const PLAN = `${DOCS}/plans/w<k>.plan.md`;
const SPEC = `${DOCS}/specs/w<k>.spec.md`;
const REQUIREMENTS = `${DOCS}/specs/w<k>.requirements.md`;

const WRITER = "bionic:implementor";
const IMPLEMENTOR: Agent = { type: WRITER };
const ownsW1: Agent = { type: WRITER, joined: { worktree: "w1" } };

/** The head of a document. An empty text takes a line out, and any other stands in its place or is added. */
function head(settings: Readonly<Record<string, string>> = {}): string {
  const all = {
    "governing-skill": "superpowers:writing-plans", "sdlc-step": "2", canonical_sdlc_version: "15", intent: "build", rigor: "double", scale: "wave", surface_type: "cli", language: "none", has_ui: "false",
    multi_agent: "true", deploy_target: "none", model_plan: "none", ...settings,
  };
  return ["---", ...Object.entries(all).flatMap(([key, value]) => (value === "" ? [] : [`${key}: ${value}`])), "---", "", "# A pond", ""].join("\n");
}
const GOAL = "## Goal\n\nA pond that holds water.\n\n";
type Cells = Partial<Record<(typeof TASK_COLUMNS)[number], string>>;
const BUILD: Cells = { id: "T1", step: "4", kind: "build", task: "Dig", deps: "", size: "30", serves: "AC-1.1", files: "src/a.ts", artifact: "none" };
const REVIEW: Cells = { ...BUILD, id: "T2", step: "6", kind: "review", task: "Read", files: "record/w/T2.md", artifact: "record/w/T2.md" };
function table(rows: readonly Cells[], columns: readonly (typeof TASK_COLUMNS)[number][] = TASK_COLUMNS, more = ""): string {
  return ["## Tasks", "", row(columns), row(columns.map(() => "---")), ...rows.map((cells) => `${row(columns.map((column) => cells[column] ?? ""))}${more}`), "", ""].join("\n");
}
const plan = (settings: Readonly<Record<string, string>> = {}, body = table([BUILD])): string => `${head(settings)}${GOAL}${body}`;
/** A plan whose one build has other cells. */
const planOf = (...rows: readonly Cells[]): string => plan({}, table(rows.map((cells) => ({ ...BUILD, ...cells }))));
const TESTS = (task: string): string => ["## Test design", "", row(["Criterion", "Test type", "Test", "Fails when", "Task"]), row(["---", "---", "---", "---", "---"]), row(["AC-1.1", "unit", "a.test.ts new § DEPTH", "flat", task]), "", ""].join("\n");
const spec = (settings: Readonly<Record<string, string>> = {}, body = "## Design\n\nIt is round.\n"): string => `${head(settings)}${GOAL}${body}`;
const theme = (at: number): string => `## Part ${at}\n\nIt is for the ducks.\n\n### REQ-${at} — It holds\n\nprovenance: asked\n\n`;
const requirements = (...themes: readonly string[]): string => `${head()}${GOAL}${themes.join("")}`;

const NOT_WAIVED: Refusal = { rule: "setting-choice-is-recorded", says: "refuse", facts: { settings: ["design-waived"], chosen: [""], by: [""], on: [""] } };
/** A decision record that stands beside the folder of documents. */
const BESIDE = { path: `${PROJECT}/notes/adr-<k>.md`, change: head(), files: { [`${PROJECT}/notes/adr-<k>.md`]: head() } } as const;
const inFolder = (file: string, stands: "elsewhere" | "in-another-copy"): Refusal => ({ rule: "document-stands-in-its-folder", says: "refuse", facts: { file, folder: DOCS, stands } });
const missing = (file: string, ...settings: readonly string[]): Refusal => ({ rule: "head-has-its-settings", says: "refuse", facts: { file, missing: settings } });
const inStore = (path: string, isKnown = true): Refusal => ({ rule: "no-write-into-protected-store", says: "refuse", facts: { path, access: "write", store: STORE, isKnown } });
const ofTasks = (rule: "task-row-fits-its-columns" | "correction-follows-the-merge", ...tasks: readonly string[]): Refusal => ({ rule, says: "refuse", facts: { tasks } });
const found = (rule: "task-has-a-step" | "task-has-a-kind" | "task-waits-for-what-is-there" | "file-pattern-has-no-bracket", task: string, words: string): Refusal => ({ rule, says: "refuse", facts: { tasks: [task], found: [words] } });
const asks = (isOn: boolean, commands: readonly string[], isOffUnconfirmed = false): Question => ({ rule: "settings-change-asked", says: "ask", facts: { asks: isOn, commands, isOffUnconfirmed } });
const notRecorded = (agent = "a<k>"): Refusal => ({ rule: "no-write-without-recorded-start", says: "refuse", facts: { agent } });
const anothers = (worktree: string, of: string): Refusal => ({ rule: "no-write-in-anothers-worktree", says: "refuse", facts: { agent: "a<k>", worktree, of } });
const readsOnly = (role: string): Refusal => ({ rule: "no-write-by-read-only-agent", says: "refuse", facts: { role } });
const inMemory = (path: string): Refusal => ({ rule: "no-write-into-memory-store", says: "refuse", facts: { path } });
const noHead = (file: string): Refusal => ({ rule: "document-has-a-head", says: "refuse", facts: { file } });

const CASES: Readonly<Record<string, Case>> = {
  // who writes
  "the main thread writes a file of the project": { path: `${PROJECT}/a<k>.ts`, shell: null },
  "an agent's start was reported without its id": {
    path: `${PROJECT}/a<k>.ts`, entries: [{ kind: "agent-started-without-id" }], shell: null,
    refused: { rule: "no-write-with-agents-not-told-apart", says: "refuse", facts: { since: "<since>" } },
  },
  "an agent of a read-only role, whose start is not recorded, writes a file of the project": { path: `${PROJECT}/a<k>.ts`, by: { type: "bionic:researcher" }, refused: readsOnly("bionic:researcher"), shell: null },
  "an agent of a read-only role, whose start is recorded, edits one": { path: `${PROJECT}/a<k>.ts`, change: { from: "a", to: "b" }, files: { [`${PROJECT}/a<k>.ts`]: "a" }, by: { type: "bionic:critic", joined: { worktree: null } }, refused: readsOnly("bionic:critic"), shell: null },
  "an agent of a read-only role writes a cell of a notebook": { path: `${PROJECT}/a<k>.ipynb`, change: "cell", by: { type: "bionic:auditor" }, refused: readsOnly("bionic:auditor"), shell: null },
  "an agent of a writing role, whose start is not recorded, writes in a worktree": { path: `${W1}/a<k>.ts`, by: IMPLEMENTOR, refused: notRecorded(), shell: null },
  "the same writes a cell of a notebook there": { path: `${W1}/a<k>.ipynb`, change: "cell", by: IMPLEMENTOR, refused: notRecorded(), shell: null },
  "the same writes there by a path from the folder it stands in": { path: "a<k>.ts", from: W1, by: IMPLEMENTOR, refused: notRecorded(), shell: null },
  "the same writes there through a link": { path: `${PROJECT}/to-w1-<k>/a.ts`, links: { [`${PROJECT}/to-w1-<k>`]: W1 }, by: IMPLEMENTOR, refused: notRecorded(), shell: null },
  "the same writes a file of the main checkout": { path: `${PROJECT}/a<k>.ts`, by: IMPLEMENTOR, shell: null },
  "an agent of no role of bionic's, whose start is not recorded, writes a file of the project": { path: `${PROJECT}/a<k>.ts`, by: { type: "general-purpose" }, shell: null },
  "the same writes in a worktree": { path: `${W1}/a<k>.ts`, by: { type: "general-purpose" }, shell: null },
  "the same writes in the protected store": { path: `${STORE}/a<k>`, by: { type: "general-purpose" }, refused: inStore(`${STORE}/a<k>`), shell: "no-write-into-protected-store" },
  "an agent writes in its own worktree": { path: `${W1}/a<k>.ts`, by: ownsW1, ownerOfW1: "n<k>", shell: null },
  "an agent writes in its own worktree, whose record names no agent": { path: `${W1}/a<k>.ts`, by: ownsW1, shell: null },
  "an agent writes in the worktree of another": { path: `${W1}/a<k>.ts`, by: { type: WRITER, joined: { worktree: "w2" } }, ownerOfW1: "other<k>", refused: anothers(W1, "other<k>"), shell: null },
  "an agent writes in its worktree, which was given to another since": { path: `${W1}/a<k>.ts`, by: ownsW1, ownerOfW1: "other<k>", refused: anothers(W1, "other<k>"), shell: null },
  "an agent writes in a repository inside another's worktree": { path: `${W2}/inner/a<k>.ts`, files: { [`${W2}/inner/.git/HEAD`]: "ref: x\n" }, by: ownsW1, refused: anothers(W2, ""), shell: null },
  "an agent writes in another's worktree through a link named as its own": {
    path: `${PROJECT}/to<k>/w1/a.ts`, files: { [`${PROJECT}/to<k>/there`]: "" }, links: { [`${PROJECT}/to<k>/w1`]: W2 }, by: ownsW1, refused: anothers(W2, ""), shell: null,
  },
  "an agent whose start is not recorded writes by a path that goes up from a link into a worktree": {
    path: `${PROJECT}/up<k>/../a<k>.ts`, files: { [`${W1}/sub/there`]: "" }, links: { [`${PROJECT}/up<k>`]: `${W1}/sub` }, by: IMPLEMENTOR, refused: notRecorded(), shell: null,
  },
  "the same writes in a repository of another project": {
    path: `${PROJECT}/sub<k>/a.ts`, by: IMPLEMENTOR, shell: null,
    files: { [`${PROJECT}/sub<k>/.git`]: "gitdir: ../kept<k>\n", [`${PROJECT}/kept<k>/HEAD`]: "ref: refs/heads/main\n", [`${PROJECT}/kept<k>/objects/there`]: "", [`${PROJECT}/kept<k>/refs/there`]: "" },
  },
  "the same writes beside a file for git that leads nowhere": { path: `${PROJECT}/odd<k>/a.ts`, files: { [`${PROJECT}/odd<k>/.git`]: "gitdir: gone\n" }, by: IMPLEMENTOR, shell: null },
  "an agent whose start is not recorded writes in a worktree, in a session that is not active": { path: `${W1}/a<k>.ts`, by: IMPLEMENTOR, inactive: true, shell: null },

  // the memory folders
  "a memory file": { path: `${MEMORY}/a<k>.md`, refused: { rule: "no-write-into-memory-store", says: "refuse", facts: { path: `${MEMORY}/a<k>.md` } }, shell: "no-write-into-memory-store" },
  "a memory file by a path that goes up": { path: `<top>/claude/skills/../projects/-work/memory/a<k>.md`, refused: { rule: "no-write-into-memory-store", says: "refuse", facts: { path: `${MEMORY}/a<k>.md` } }, shell: "no-write-into-memory-store" },
  "a file beside the memory folder": { path: `<top>/claude/projects/-work/a<k>.md`, shell: null },
  "a memory file in a session that is not active": { path: `${MEMORY}/a<k>.md`, inactive: true, shell: null },
  "a memory file through a link in the project": { path: `${PROJECT}/m<k>/a.md`, links: { [`${PROJECT}/m<k>`]: MEMORY }, files: { [`${MEMORY}/there`]: "" }, refused: inMemory(`${MEMORY}/a.md`), shell: null },
  "a memory file in another case": { path: `<top>/claude/Projects/-Work/Memory/a<k>.md`, files: { [`${MEMORY}/there`]: "" }, refused: inMemory(`${MEMORY}/a<k>.md`), shell: null },
  "a memory folder that is not there yet, in another case": { path: `<top>/claude/projects/-new<k>/MEMORY/a.md`, refused: inMemory(`<top>/claude/projects/-new<k>/memory/a.md`), shell: null },
  "a memory file by a path that goes up from a link": {
    path: `${PROJECT}/n<k>/../memory/a<k>.md`, links: { [`${PROJECT}/n<k>`]: "<top>/claude/projects/-work/sub" }, files: { "<top>/claude/projects/-work/sub/there": "" }, refused: inMemory(`${MEMORY}/a<k>.md`), shell: null,
  },
  "a memory folder that is a link out of Claude Code's folder": {
    path: `<top>/claude/projects/-out<k>/memory/a.md`, links: { [`<top>/claude/projects/-out<k>/memory`]: "<top>/claude/notes" }, files: { [`<top>/claude/projects/-out<k>/there`]: "", "<top>/claude/notes/there": "" },
    refused: inMemory(`<top>/claude/projects/-out<k>/memory/a.md`), shell: "no-write-into-memory-store",
  },
  "a link in the project that leads beside the memory folder": { path: `${PROJECT}/m<k>/a.md`, links: { [`${PROJECT}/m<k>`]: "<top>/claude/projects/-work" }, files: { [`${MEMORY}/there`]: "" }, shell: null },

  // what the principal is asked about
  "the configuration, which turns the prompt off": { path: CONFIG, change: "permission-screen: off\n", files: { [CONFIG]: "pr-draft: true\n" }, asked: asks(false, []), shell: "settings-change-asked" },
  "a configuration that was not there": { path: CONFIG, change: "screen-commands: fly deploy | paid | Deploy it?\n", files: { [CONFIG]: "" }, asked: asks(true, ["fly deploy | paid | Deploy it?"]), shell: "settings-change-asked" },
  "an edit of the list of commands": {
    path: CONFIG, change: { from: "paid", to: "public" }, files: { [CONFIG]: "screen-commands: fly deploy | paid | Deploy it?\n" }, asked: asks(true, ["fly deploy | public | Deploy it?"]), shell: "settings-change-asked",
  },
  "a configuration that says off, which nobody confirmed, written again": { path: CONFIG, change: "permission-screen: off\n", files: { [CONFIG]: "permission-screen: off\n" }, asked: asks(false, [], true), shell: "settings-change-asked" },
  "the configuration, with another setting changed": { path: CONFIG, change: "pr-draft: false\n", files: { [CONFIG]: "pr-draft: true\n" }, shell: null },
  "an edit that does not fit the configuration": { path: CONFIG, change: { from: "paid", to: "public" }, files: { [CONFIG]: "screen-commands: fly deploy | public | Deploy it?\n" }, shell: null },
  "another file of bionic's folder, which says what turns the prompt off": { path: `${PROJECT}/.bionic/other<k>.yaml`, change: "permission-screen: off\n", files: { [CONFIG]: "pr-draft: true\n" }, shell: null },
  "a fault in another setting beside a command that stood there without a class": {
    path: CONFIG, change: "rigor-minimum: none\nscreen-commands: fly deploy\n", files: { [CONFIG]: "rigor-minimum: single\nscreen-commands: fly deploy\n" }, shell: null,
  },
  "the configuration through a link": { path: `${PROJECT}/settings<k>.yaml`, links: { [`${PROJECT}/settings<k>.yaml`]: CONFIG }, change: "permission-screen: off\n", files: { [CONFIG]: "pr-draft: true\n" }, asked: asks(false, []), shell: "settings-change-asked" },
  "the configuration in another case": { path: `${PROJECT}/.Bionic/Config.yaml`, change: "permission-screen: off\n", files: { [CONFIG]: "pr-draft: true\n" }, asked: asks(false, []), shell: "settings-change-asked" },
  "the configuration by a path that goes up from a link": {
    path: `${PROJECT}/c<k>/../config.yaml`, links: { [`${PROJECT}/c<k>`]: `${PROJECT}/.bionic/docs` }, change: "permission-screen: off\n", files: { [CONFIG]: "pr-draft: true\n", [`${DOCS}/there`]: "" }, asked: asks(false, []), shell: "settings-change-asked",
  },
  "an agent turns the prompt off": { path: CONFIG, change: "permission-screen: off\n", files: { [CONFIG]: "pr-draft: true\n" }, by: { type: "general-purpose" }, refused: { rule: "settings-change-is-no-agents", says: "refuse", facts: {} }, shell: "settings-change-is-no-agents" },
  "an agent turns the prompt on": { path: CONFIG, change: "permission-screen: on\n", files: { [CONFIG]: "permission-screen: off\n" }, by: { type: "general-purpose" }, refused: { rule: "settings-change-is-no-agents", says: "refuse", facts: {} }, shell: "settings-change-is-no-agents" },
  "an agent changes another setting": { path: CONFIG, change: "pr-draft: false\n", files: { [CONFIG]: "pr-draft: true\n" }, by: { type: "general-purpose" }, shell: null },
  "a command in the list without a class": { path: CONFIG, change: "screen-commands: fly deploy\n", files: { [CONFIG]: "pr-draft: true\n" }, refused: { rule: "no-misstated-asked-command-written", says: "refuse", facts: { command: "fly deploy" } }, shell: "no-misstated-asked-command-written" },
  "another setting beside a command that stood there without a class": { path: CONFIG, change: "# a remark\npr-draft: false\nscreen-commands: fly deploy\n", files: { [CONFIG]: "pr-draft: true\nscreen-commands: fly deploy\n" }, shell: null },
  "a command that stood there without a class, which has one that is none": {
    path: CONFIG, change: "screen-commands: fly deploy | paid\n", files: { [CONFIG]: "screen-commands: fly deploy\n" }, shell: "no-misstated-asked-command-written",
    refused: { rule: "no-misstated-asked-command-written", says: "refuse", facts: { command: "fly deploy" } },
  },
  "a command that stood there without a question, whose class is another": {
    path: CONFIG, change: { from: "paid", to: "public" }, files: { [CONFIG]: "screen-commands: a b | public | Ship?; fly deploy | paid\n" }, shell: "no-misstated-asked-command-written",
    refused: { rule: "no-misstated-asked-command-written", says: "refuse", facts: { command: "fly deploy" } },
  },
  "a command that stood there without a class, with a second blank before it": { path: CONFIG, change: "screen-commands:  fly deploy\n", files: { [CONFIG]: "screen-commands: fly deploy\n" }, shell: null },
  "a command that stood there without a class, in quotation marks": { path: CONFIG, change: "screen-commands: \"fly deploy\"\n", files: { [CONFIG]: "screen-commands: fly deploy\n" }, shell: null },
  "a command that stood there without a class, on a line put further down": { path: CONFIG, change: "\n  screen-commands: fly deploy\n", files: { [CONFIG]: "screen-commands: fly deploy\n" }, shell: null },
  "the configuration in a session that is not active": { path: CONFIG, change: "permission-screen: off\n", files: { [CONFIG]: "pr-draft: true\n" }, inactive: true, shell: null },

  // the protected store, in every session
  "a file of the protected store": { path: `${STORE}/a<k>`, refused: inStore(`${STORE}/a<k>`), shell: "no-write-into-protected-store" },
  "the same in a session that is not active": { path: `${STORE}/a<k>`, inactive: true, refused: inStore(`${STORE}/a<k>`), shell: "no-write-into-protected-store" },
  "the same by an edit": { path: `${STORE}/a<k>`, change: { from: "a", to: "b" }, files: { [`${STORE}/a<k>`]: "a" }, refused: inStore(`${STORE}/a<k>`), shell: "no-write-into-protected-store" },
  "the same by a cell of a notebook": { path: `${STORE}/a<k>.ipynb`, change: "cell", refused: inStore(`${STORE}/a<k>.ipynb`), shell: null },
  "the protected store by a path that goes up": { path: `${PROJECT}/src/../.git/<store>/a<k>`, refused: inStore(`${PROJECT}/src/../.git/<store>/a<k>`), shell: "no-write-into-protected-store" },
  "the protected store through a link to the git folder": { path: `${PROJECT}/g<k>/<store>/a`, links: { [`${PROJECT}/g<k>`]: `${PROJECT}/.git` }, refused: inStore(`${PROJECT}/g<k>/<store>/a`), shell: "no-write-into-protected-store" },
  "the protected store through a link to itself": { path: `${PROJECT}/s<k>/a`, links: { [`${PROJECT}/s<k>`]: STORE }, files: { [`${STORE}/there`]: "" }, refused: inStore(`${PROJECT}/s<k>/a`), shell: null },
  "the protected store in another case": { path: `${PROJECT}/.GIT/<STORE>/a<k>`, files: { [`${STORE}/there`]: "" }, refused: inStore(`${PROJECT}/.GIT/<STORE>/a<k>`), shell: null },
  "a file of the git folder beside it": { path: `${PROJECT}/.git/info/a<k>`, shell: null },

  // where a document stands
  "a plan in its folder": { path: PLAN, change: plan(), shell: null },
  "a page with a run's head beside the folder of documents": { path: `${PROJECT}/docs/w<k>.md`, change: plan(), refused: inFolder(`${PROJECT}/docs/w<k>.md`, "elsewhere"), shell: "document-stands-in-its-folder" },
  "a page with another head there": { path: `${PROJECT}/docs/w<k>.md`, change: "---\ntitle: A pond\n---\n", shell: null },
  "an edit of a page with a run's head there": { path: `${PROJECT}/docs/w<k>.md`, change: { from: "round", to: "deep" }, files: { [`${PROJECT}/docs/w<k>.md`]: spec() }, refused: inFolder(`${PROJECT}/docs/w<k>.md`, "elsewhere"), shell: "document-stands-in-its-folder" },
  "an edit that gives a page there a run's head": { path: `${PROJECT}/docs/w<k>.md`, change: { from: "title:", to: "governing-skill: canonical-sdlc\ntitle:" }, files: { [`${PROJECT}/docs/w<k>.md`]: "---\ntitle: A pond\n---\n" }, shell: null },
  "an edit that gives a plan's file there a run's head": {
    path: `${PROJECT}/docs/w<k>.plan.md`, change: { from: "title:", to: "governing-skill: canonical-sdlc\ntitle:" }, files: { [`${PROJECT}/docs/w<k>.plan.md`]: "---\ntitle: A pond\n---\n" },
    refused: inFolder(`${PROJECT}/docs/w<k>.plan.md`, "elsewhere"), shell: "document-stands-in-its-folder",
  },
  "a page of a worktree's copy": { path: `${W1}/.bionic/docs/record/w<k>.md`, change: "It is dug.\n", refused: inFolder(`${W1}/.bionic/docs/record/w<k>.md`, "in-another-copy"), shell: "document-stands-in-its-folder" },
  "a page that stands in a worktree's copy": {
    path: `${W1}/.bionic/docs/record/w<k>.md`, change: "It is dug.\n", files: { [`${W1}/.bionic/docs/record/w<k>.md`]: "It is not.\n" }, refused: inFolder(`${W1}/.bionic/docs/record/w<k>.md`, "in-another-copy"), shell: "document-stands-in-its-folder",
  },
  "a decision record that git tracks beside the folder of documents": { ...BESIDE, tracked: [BESIDE.path], shell: null },
  "the same with an intent there is not": {
    ...BESIDE, change: head({ intent: "dig" }), tracked: [BESIDE.path], refused: { rule: "head-is-understood", says: "refuse", facts: { file: BESIDE.path, settings: ["intent"], found: ["dig"] } }, shell: "head-is-understood",
  },
  "a decision record there that git does not track": { ...BESIDE, refused: inFolder(BESIDE.path, "elsewhere"), shell: "document-stands-in-its-folder" },
  "a plan there that git tracks": {
    path: `${PROJECT}/notes/w<k>.plan.md`, change: plan(), files: { [`${PROJECT}/notes/w<k>.plan.md`]: plan() }, tracked: [`${PROJECT}/notes/w<k>.plan.md`], refused: inFolder(`${PROJECT}/notes/w<k>.plan.md`, "elsewhere"), shell: "document-stands-in-its-folder",
  },
  "a plan in a worktree's copy": { path: `${W1}/.bionic/docs/plans/w<k>.plan.md`, change: plan(), refused: inFolder(`${W1}/.bionic/docs/plans/w<k>.plan.md`, "elsewhere"), shell: "document-stands-in-its-folder" },
  "a plan of a project inside this one": { path: `${PROJECT}/inner<k>/.bionic/docs/plans/w.plan.md`, change: "no head\n", files: { [`${PROJECT}/inner<k>/.bionic/config.yaml`]: "" }, shell: null },
  "a page with a run's head outside the project": { path: `<top>/w<k>.md`, change: plan(), shell: null },
  "a record in the folder of documents": { path: `${DOCS}/record/w<k>.md`, change: "", shell: null },
  "a page of another name beside the plans": { path: `${DOCS}/plans/w<k>.md`, change: "", shell: null },
  "a plan among the records": { path: `${DOCS}/record/w<k>.plan.md`, change: "", shell: null },
  "a plan with no head in a session that is not active": { path: PLAN, change: "no head\n", inactive: true, shell: null },
  "a page of a worktree's copy that is not there yet, in another case": { path: `${W2}/.Bionic/docs/record/w<k>.md`, change: "It is dug.\n", refused: inFolder(`${W2}/.Bionic/docs/record/w<k>.md`, "in-another-copy"), shell: null },
  "a page of a worktree's copy through a link of another name": {
    path: `${PROJECT}/page<k>.md`, links: { [`${PROJECT}/page<k>.md`]: `${W1}/.bionic/docs/record/w<k>.md` }, change: "It is dug.\n", files: { [`${W1}/.bionic/docs/record/w<k>.md`]: "It is not.\n" }, refused: inFolder(`${PROJECT}/page<k>.md`, "in-another-copy"), shell: null,
  },
  "a plan through a link of another name": { path: `${PROJECT}/notes<k>.md`, links: { [`${PROJECT}/notes<k>.md`]: PLAN }, change: "no head\n", files: { [PLAN]: plan() }, refused: noHead(`${PROJECT}/notes<k>.md`), shell: null },
  "a plan that stands, by its name in another case": { path: `${DOCS}/Plans/W<k>.PLAN.md`, change: "no head\n", files: { [PLAN]: plan() }, refused: noHead(`${DOCS}/Plans/W<k>.PLAN.md`), shell: null },
  "a plan whose file is a link to a page that is none": { path: PLAN, links: { [PLAN]: `${PROJECT}/notes<k>.md` }, change: "no head\n", files: { [`${DOCS}/plans/there`]: "", [`${PROJECT}/notes<k>.md`]: "x\n" }, refused: noHead(PLAN), shell: "document-has-a-head" },

  // its content and its head
  "a plan with nothing in it": { path: PLAN, change: "", refused: { rule: "document-has-content", says: "refuse", facts: { file: PLAN } }, shell: "document-has-content" },
  "an edit of a plan that is not there": { path: PLAN, change: { from: "a", to: "b" }, refused: { rule: "document-has-content", says: "refuse", facts: { file: PLAN } }, shell: "document-has-content" },
  "an edit that makes a plan where none is": { path: PLAN, change: { from: "", to: plan() }, refused: { rule: "document-has-content", says: "refuse", facts: { file: PLAN } }, shell: "document-has-content" },
  "an edit that fits": { path: PLAN, change: { from: "Dig", to: "Dig deep" }, files: { [PLAN]: plan() }, shell: null },
  "an edit that fits at two places": { path: PLAN, change: { from: "pond", to: "pool" }, files: { [PLAN]: plan() }, shell: null },
  "an edit of one place that fits at two": { path: PLAN, change: { from: "---\n", to: "" }, files: { [PLAN]: plan() }, shell: null },
  "an edit that puts a text where nothing was, in a plan that says something": { path: PLAN, change: { from: "", to: "no head\n" }, files: { [PLAN]: plan() }, shell: null },
  "a cell of a notebook that has a plan's name": { path: PLAN, change: "cell", files: { [PLAN]: plan() }, shell: null },
  "an edit of every place, which takes the head apart": { path: PLAN, change: { from: "---", to: "***", every: true }, files: { [PLAN]: plan() }, refused: { rule: "document-has-a-head", says: "refuse", facts: { file: PLAN } }, shell: "document-has-a-head" },
  "an edit that does not fit a plan that holds a fault": { path: PLAN, change: { from: "nowhere", to: "x" }, files: { [PLAN]: planOf({ step: "2" }) }, shell: null },
  "an edit that does not fit a plan with no head": { path: PLAN, change: { from: "nowhere", to: "x" }, files: { [PLAN]: "no head\n" }, refused: { rule: "document-has-a-head", says: "refuse", facts: { file: PLAN } }, shell: "document-has-a-head" },
  "a decision record with no head": { path: `${DOCS}/adrs/adr-<k>.md`, change: "# A pond\n", refused: { rule: "document-has-a-head", says: "refuse", facts: { file: `${DOCS}/adrs/adr-<k>.md` } }, shell: "document-has-a-head" },
  "a continuation with no head": { path: `${DOCS}/plans/continuation<k>.md`, change: "no head\n", refused: { rule: "document-has-a-head", says: "refuse", facts: { file: `${DOCS}/plans/continuation<k>.md` } }, shell: "document-has-a-head" },
  "a plan whose head names no skill": { path: PLAN, change: plan({ "governing-skill": "" }), refused: missing(PLAN, "governing-skill"), shell: "head-has-its-settings" },
  "a plan whose head says neither intent nor scale": { path: PLAN, change: plan({ intent: "", scale: "" }), refused: missing(PLAN, "intent", "scale"), shell: "head-has-its-settings" },
  "a plan whose head says an intent there is not": { path: PLAN, change: plan({ intent: "dig" }), refused: { rule: "head-is-understood", says: "refuse", facts: { file: PLAN, settings: ["intent"], found: ["dig"] } }, shell: "head-is-understood" },
  "a plan whose head leaves out the language": { path: PLAN, change: plan({ language: "" }), refused: missing(PLAN, "language"), shell: "head-has-its-settings" },
  "a design whose head leaves out the language": { path: SPEC, change: spec({ language: "" }), refused: missing(SPEC, "language"), shell: "head-has-its-settings" },
  "requirements whose head leaves out the plan of models": { path: REQUIREMENTS, change: head({ model_plan: "" }), refused: missing(REQUIREMENTS, "model_plan"), shell: "head-has-its-settings" },
  "a decision record whose head leaves out whether it has an interface": { path: `${DOCS}/adrs/adr-<k>.md`, change: head({ has_ui: "" }), refused: missing(`${DOCS}/adrs/adr-<k>.md`, "has_ui"), shell: "head-has-its-settings" },
  "a decision record whose head says nothing of whether it has an interface": { path: `${DOCS}/adrs/adr-<k>.md`, change: head({ has_ui: " " }), shell: null },
  "an edit that takes the language out of a design": { path: SPEC, change: { from: "language: none\n", to: "" }, files: { [SPEC]: spec() }, refused: missing(SPEC, "language"), shell: "head-has-its-settings" },
  "a plan of an earlier version that stands": { path: PLAN, change: plan({ canonical_sdlc_version: "14" }, "## Handoff\n\nx\n"), files: { [PLAN]: plan({ canonical_sdlc_version: "14" }) }, refused: { rule: "plan-holds-no-state", says: "refuse", facts: { file: PLAN, sections: ["Handoff"], columns: [], settings: [] } }, shell: null },

  // from where a plan is written
  "a plan written from a worktree": { path: PLAN, change: plan(), from: W1, refused: { rule: "plan-is-written-in-the-main-checkout", says: "refuse", facts: { file: PLAN, worktree: W1, main: PROJECT } }, shell: "plan-is-written-in-the-main-checkout" },
  "a plan an agent writes from a worktree": { path: PLAN, change: plan(), from: W1, by: { type: "general-purpose" }, shell: null },
  "a plan the main thread of an agent's session writes from a worktree": { path: PLAN, change: plan(), from: W1, by: { type: "general-purpose", isMain: true }, shell: null },
  "a design written from a worktree": { path: SPEC, change: spec(), from: W1, shell: null },

  // what a plan holds
  "a plan that holds a handoff": { path: PLAN, change: plan({}, `${table([BUILD])}## Handoff\n\nx\n`), refused: { rule: "plan-holds-no-state", says: "refuse", facts: { file: PLAN, sections: ["Handoff"], columns: [], settings: [] } }, shell: "plan-holds-no-state" },
  "a criterion that names a task of the plan": { path: PLAN, change: plan({}, `${table([BUILD])}${TESTS("T1")}`), shell: null },
  "a criterion that names a task there is not": { path: PLAN, change: plan({}, `${table([BUILD])}${TESTS("T9")}`), refused: { rule: "criterion-names-a-task-of-the-plan", says: "refuse", facts: { criteria: ["AC-1.1"], found: ["T9"] } }, shell: "criterion-names-a-task-of-the-plan" },
  "a table of tasks without a column": { path: PLAN, change: plan({}, table([BUILD], TASK_COLUMNS.filter((one) => one !== "deps"))), refused: { rule: "tasks-table-has-its-columns", says: "refuse", facts: { columns: ["deps"] } }, shell: "tasks-table-has-its-columns" },
  "a task with a cell too many": { path: PLAN, change: plan({}, table([BUILD], TASK_COLUMNS, " more |")), refused: ofTasks("task-row-fits-its-columns", "T1"), shell: "task-row-fits-its-columns" },
  "a task whose id is no id": { path: PLAN, change: planOf({ id: "one" }), refused: { rule: "task-has-an-id-of-its-own", says: "refuse", facts: { tasks: ["one"], wrong: ["form"] } }, shell: "task-has-an-id-of-its-own" },
  "a task of a step there is not": { path: PLAN, change: planOf({ step: "2" }), refused: found("task-has-a-step", "T1", "2"), shell: "task-has-a-step" },
  "a task of a kind there is not": { path: PLAN, change: planOf({ kind: "dig" }), refused: found("task-has-a-kind", "T1", "dig"), shell: "task-has-a-kind" },
  "a correction before the merge": { path: PLAN, change: planOf({ kind: "correction" }), refused: ofTasks("correction-follows-the-merge", "T1"), shell: "correction-follows-the-merge" },
  "a build with questions": { path: PLAN, change: planOf({ task: "Dig · questions: evidence" }), refused: { rule: "questions-are-a-reviews", says: "refuse", facts: { tasks: ["T1"], found: ["evidence"], wrong: ["no-review"] } }, shell: "questions-are-a-reviews" },
  "a task that waits for one there is not": { path: PLAN, change: planOf({ deps: "T9" }), refused: found("task-waits-for-what-is-there", "T1", "T9"), shell: "task-waits-for-what-is-there" },
  "a file with a bracket": { path: PLAN, change: planOf({ files: "src/[ab].ts" }), refused: found("file-pattern-has-no-bracket", "T1", "src/[ab].ts"), shell: "file-pattern-has-no-bracket" },
  "a test after the review": {
    path: PLAN, change: planOf({}, REVIEW, { id: "T3", step: "7", kind: "test", files: "record/w/T3.md" }),
    refused: { rule: "tasks-keep-their-order", says: "refuse", facts: { tasks: ["T3"], are: ["test"], of: ["T2"], is: ["review"] } }, shell: "tasks-keep-their-order",
  },
  "a test before the review": { path: PLAN, change: planOf({}, { id: "T3", step: "5", kind: "test", files: "record/w/T3.md" }, REVIEW), shell: null },
  "two tasks that wait for each other": { path: PLAN, change: planOf({ deps: "T2" }, { id: "T2", deps: "T1", files: "src/b.ts" }), refused: { rule: "no-circle-of-waits", says: "refuse", facts: { circles: ["T1, T2"] } }, shell: "no-circle-of-waits" },
  "a faulty task of a run of the smallest scale": { path: PLAN, change: plan({ scale: "task", rigor: "single" }, table([{ ...BUILD, step: "2" }])), shell: null },
  "the same with double rigor and several agents": { path: PLAN, change: plan({ scale: "task" }, table([{ ...BUILD, step: "2" }])), refused: found("task-has-a-step", "T1", "2"), shell: "task-has-a-step" },
  "the same with double rigor and one agent": { path: PLAN, change: plan({ scale: "task", multi_agent: "false" }, table([{ ...BUILD, step: "2" }])), shell: null },
  "a plan that says the principal chose its rigor, which no record says": {
    path: PLAN, change: plan({ "rigor-override": "by Ada on 2026-12-31" }), refused: { rule: "setting-choice-is-recorded", says: "refuse", facts: { settings: ["rigor"], chosen: [""], by: [""], on: [""] } }, shell: "setting-choice-is-recorded",
  },
  "a plan that stands, whose design says it was waived, which no record says": {
    path: `${DOCS}/plans/a<k>/w.plan.md`, change: plan({ spec: "specs/a<k>/w.spec.md" }), files: { [`${DOCS}/plans/a<k>/w.plan.md`]: plan({ spec: "specs/a<k>/w.spec.md" }), [`${DOCS}/specs/a<k>/w.spec.md`]: spec({ "design-waived": "by Ada on 2026-12-31" }) },
    refused: NOT_WAIVED, shell: "setting-choice-is-recorded",
  },
  "the same where the plan names no design, and one stands by its name": {
    path: `${DOCS}/plans/a<k>/w.plan.md`, change: plan(), files: { [`${DOCS}/plans/a<k>/w.plan.md`]: plan(), [`${DOCS}/specs/a<k>/w.spec.md`]: spec({ "design-waived": "by Ada on 2026-12-31" }) }, refused: NOT_WAIVED, shell: "setting-choice-is-recorded",
  },
  "the same where the plan names a design of another name": {
    path: `${DOCS}/plans/a<k>/w.plan.md`, change: plan({ spec: "specs/o<k>.spec.md" }), files: { [`${DOCS}/plans/a<k>/w.plan.md`]: plan({ spec: "specs/o<k>.spec.md" }), [`${DOCS}/specs/o<k>.spec.md`]: spec({ "design-waived": "by Ada on 2026-12-31" }) }, refused: NOT_WAIVED, shell: null,
  },
  "a new plan whose design says it was waived": { path: `${DOCS}/plans/a<k>/w.plan.md`, change: plan(), files: { [`${DOCS}/specs/a<k>/w.spec.md`]: spec({ "design-waived": "by Ada on 2026-12-31" }) }, shell: null },

  // what a page says of the design, the goal and the requirements
  "a design page with its design": { path: SPEC, change: spec(), shell: null },
  "a design page without one": { path: SPEC, change: spec({}, ""), refused: { rule: "design-is-stated", says: "refuse", facts: { file: SPEC, wrong: "nowhere", pointer: "", leadsTo: "" } }, shell: "design-is-stated" },
  "an edit that takes its design away": { path: SPEC, change: { from: "## Design", to: "## Shape" }, files: { [SPEC]: spec() }, shell: null },
  "a design page that names a file of the documents with the design": { path: SPEC, change: spec({ design: "specs/d<k>.md" }, ""), files: { [`${DOCS}/specs/d<k>.md`]: "## Design\n\nRound.\n" }, shell: null },
  "a design page that names a file of the project with the design": { path: SPEC, change: spec({ design: "docs/d<k>.md" }, ""), files: { [`${PROJECT}/docs/d<k>.md`]: "## Design\n\nRound.\n" }, shell: null },
  "a design page that names a file with no design": {
    path: SPEC, change: spec({ design: "docs/d<k>.md" }, ""), files: { [`${PROJECT}/docs/d<k>.md`]: "Round.\n" }, shell: "design-is-stated",
    refused: { rule: "design-is-stated", says: "refuse", facts: { file: SPEC, wrong: "without", pointer: "docs/d<k>.md", leadsTo: `${PROJECT}/docs/d<k>.md` } },
  },
  "a design page that names a file that is not there": {
    path: SPEC, change: spec({ design: "record/d<k>.md" }, ""), refused: { rule: "design-is-stated", says: "refuse", facts: { file: SPEC, wrong: "absent", pointer: "record/d<k>.md", leadsTo: `${DOCS}/record/d<k>.md` } }, shell: "design-is-stated",
  },
  "a design page that names a file by a path that goes up": { path: SPEC, change: spec({ design: "../d<k>.md" }, ""), refused: { rule: "design-is-stated", says: "refuse", facts: { file: SPEC, wrong: "climbs", pointer: "../d<k>.md", leadsTo: "" } }, shell: "design-is-stated" },
  "a design page of the plan's step whose decision record is there": { path: SPEC, change: spec({ "sdlc-step": "3", adrs: "adrs/adr-<k>.md" }), files: { [`${DOCS}/adrs/adr-<k>.md`]: "x" }, shell: null },
  "a design page of the plan's step whose decision record is not there": {
    path: SPEC, change: spec({ "sdlc-step": "3", adrs: "adrs/adr-<k>.md" }), shell: "decision-records-are-there",
    refused: { rule: "decision-records-are-there", says: "refuse", facts: { file: SPEC, records: ["adrs/adr-<k>.md"], wrong: ["absent"], leadTo: [`${DOCS}/adrs/adr-<k>.md`] } },
  },
  "a design page that does not open on its goal": { path: SPEC, change: `${head()}## Design\n\nRound.\n\n${GOAL}`, refused: { rule: "document-opens-on-its-goal", says: "refuse", facts: { file: SPEC, wrong: "not-first" } }, shell: "document-opens-on-its-goal" },
  "a plan that does not open on its goal": { path: PLAN, change: `${head()}${table([BUILD])}${GOAL}`, refused: { rule: "document-opens-on-its-goal", says: "refuse", facts: { file: PLAN, wrong: "not-first" } }, shell: "document-opens-on-its-goal" },
  "an edit that takes a plan's goal away": { path: PLAN, change: { from: "## Goal", to: "## Aim" }, files: { [PLAN]: plan() }, shell: null },
  "a continuation with no goal": { path: `${DOCS}/plans/continuation<k>.md`, change: `${head()}It goes on.\n`, shell: null },
  "a decision record with no goal": { path: `${DOCS}/adrs/adr-<k>.md`, change: head(), shell: null },
  "requirements under three themes": { path: REQUIREMENTS, change: requirements(theme(1), theme(2), theme(3)), shell: null },
  "requirements under two themes": { path: REQUIREMENTS, change: requirements(theme(1), theme(2)), refused: { rule: "requirements-stand-under-themes", says: "refuse", facts: { file: REQUIREMENTS, wrong: "count", of: "2" } }, shell: "requirements-stand-under-themes" },
  "an edit that takes a theme away": { path: REQUIREMENTS, change: { from: theme(3), to: "" }, files: { [REQUIREMENTS]: requirements(theme(1), theme(2), theme(3)) }, shell: null },

  // which of two reasons is told
  "an agent of a read-only role writes in the protected store": { path: `${STORE}/a<k>`, by: { type: "bionic:critic" }, refused: readsOnly("bionic:critic"), shell: "no-write-into-protected-store" },
  "a plan in another copy, written from that worktree": { path: `${W1}/.bionic/docs/plans/w<k>.plan.md`, change: plan(), from: W1, refused: inFolder(`${W1}/.bionic/docs/plans/w<k>.plan.md`, "elsewhere"), shell: "document-stands-in-its-folder" },
  "a plan with no intent and no language": { path: PLAN, change: plan({ intent: "", language: "" }), refused: missing(PLAN, "intent"), shell: "head-has-its-settings" },
  "a plan with a rigor there is not, from a worktree": { path: PLAN, change: plan({ rigor: "triple" }), from: W1, refused: { rule: "head-is-understood", says: "refuse", facts: { file: PLAN, settings: ["rigor"], found: ["triple"] } }, shell: "head-is-understood" },
  "a plan with no language, from a worktree": { path: PLAN, change: plan({ language: "" }), from: W1, refused: { rule: "plan-is-written-in-the-main-checkout", says: "refuse", facts: { file: PLAN, worktree: W1, main: PROJECT } }, shell: "plan-is-written-in-the-main-checkout" },
  "a plan that holds a handoff and no goal": { path: PLAN, change: `${head()}${table([BUILD])}## Handoff\n\nx\n`, refused: { rule: "plan-holds-no-state", says: "refuse", facts: { file: PLAN, sections: ["Handoff"], columns: [], settings: [] } }, shell: "plan-holds-no-state" },
  "a criterion of no task beside a faulty task": { path: PLAN, change: plan({}, `${table([{ ...BUILD, step: "2" }])}${TESTS("T9")}`), refused: { rule: "criterion-names-a-task-of-the-plan", says: "refuse", facts: { criteria: ["AC-1.1"], found: ["T9"] } }, shell: "criterion-names-a-task-of-the-plan" },
  "a design page without its design and without its goal": { path: SPEC, change: head(), refused: { rule: "design-is-stated", says: "refuse", facts: { file: SPEC, wrong: "nowhere", pointer: "", leadsTo: "" } }, shell: "design-is-stated" },
};

const NEW = "the rules on who writes are new: the shell held no agent to its role or its worktree";
const NOTEBOOK = "the shell was not asked about a notebook";
const SAME_PLACE = "a path is told by where it leads on the disk, and not by its text";
/** Where we and the shell part, and why that is so. */
const DIFFERENT: Readonly<Record<string, string>> = {
  "an agent's start was reported without its id": NEW,
  "an agent of a read-only role, whose start is not recorded, writes a file of the project": NEW,
  "an agent of a read-only role, whose start is recorded, edits one": NEW,
  "an agent of a read-only role writes a cell of a notebook": NEW,
  "an agent of a writing role, whose start is not recorded, writes in a worktree": NEW,
  "the same writes a cell of a notebook there": NEW,
  "the same writes there by a path from the folder it stands in": NEW,
  "the same writes there through a link": NEW,
  "an agent writes in the worktree of another": NEW,
  "an agent writes in its worktree, which was given to another since": NEW,
  "an agent writes in a repository inside another's worktree": NEW,
  "an agent of a read-only role writes in the protected store": NEW,
  "an agent writes in another's worktree through a link named as its own": NEW,
  "an agent whose start is not recorded writes by a path that goes up from a link into a worktree": NEW,
  "the same by a cell of a notebook": NOTEBOOK,
  "the protected store through a link to itself": SAME_PLACE,
  "the protected store in another case": SAME_PLACE,
  "a memory file through a link in the project": SAME_PLACE,
  "a memory file in another case": SAME_PLACE,
  "a memory folder that is not there yet, in another case": SAME_PLACE,
  "a memory file by a path that goes up from a link": SAME_PLACE,
  "a plan through a link of another name": SAME_PLACE,
  "a page of a worktree's copy through a link of another name": SAME_PLACE,
  "a page of a worktree's copy that is not there yet, in another case": SAME_PLACE,
  "a plan that stands, by its name in another case": SAME_PLACE,
  "the same where the plan names a design of another name": "the design is the page the plan names, and the shell looked for one by the plan's own name",
  "a plan of an earlier version that stands": "no rule asks for a plan's version, so an older one is judged as any is",
};

type Made = Case & { readonly what: string; readonly key: string };
const cases: readonly Made[] = Object.entries(CASES).map(([what, one], at) => ({ what, key: String(at + 100), ...one }));
/** A case of this test's own, under a key no case of the table has. */
const more = (key: string, one: Omit<Case, "shell">): Made => ({ what: key, key, shell: null, ...one });

const sessionOf = ({ key }: Pick<Made, "key">): string => `own-${key}-11112222`;
/** The same value with each place in it filled in. */
function placed<T>(value: T, { key }: Pick<Made, "key">, top: string, store: string): T {
  const text = JSON.stringify(value).replaceAll("<top>", top).replaceAll("<store>", store).replaceAll("<STORE>", store.toUpperCase()).replaceAll("<k>", key);
  return JSON.parse(text) as T;
}
const TOOLS = { whole: "Write", edit: "Edit", cell: "NotebookEdit" } as const;
/** The call, as Claude Code reports it. */
function sentOf({ path, change = "It is dug.\n", by, from = PROJECT, key }: Made): Readonly<Record<string, unknown>> & { readonly tool_name: string } {
  const how = change === "cell" ? "cell" : typeof change === "string" ? "whole" : "edit";
  const input = change === "cell" ? { notebook_path: path, new_source: "1", cell_id: "c1" }
    : typeof change === "string" ? { file_path: path, content: change } : { file_path: path, old_string: change.from, new_string: change.to, ...(change.every === undefined ? {} : { replace_all: change.every }) };
  return {
    session_id: sessionOf({ key }), cwd: from, tool_name: TOOLS[how], tool_input: input, tool_use_id: `toolu_${key}`,
    ...(by === undefined ? {} : { ...(by.isMain === undefined ? { agent_id: `a${key}` } : {}), ...(by.type === null ? {} : { agent_type: by.type }) }),
  };
}

// ---- a case as our store has it

/** A world whose project is a repository with two worktrees. */
function repository(): World {
  const one = world();
  for (const words of [["init", "-q", "-b", "main"], ["config", "user.name", "A Test"], ["config", "user.email", "test@example.invalid"], ["commit", "-q", "--allow-empty", "-m", "the first commit"]]) git(one.project, ...words);
  for (const name of ["w1", "w2"]) git(one.project, "worktree", "add", "-q", "-b", name, join(".worktrees", name));
  return one;
}
const SINCE = ago(20 * MINUTE);
const OURS = "bionic-3";
const placedIn = <T>(one: World, value: T, made: Pick<Made, "key">): T => placed(value, made, dirname(one.project), OURS);

function put(path: string, text: string): void {
  mkdirSync(dirname(path), { recursive: true });
  writeFileSync(path, text);
}
/** Lays a case out in a world. */
function layOut(one: World, made: Made): void {
  const { files = {}, links = {}, tracked = [], by, ownerOfW1, entries = [], inactive, key } = placedIn(one, made, made);
  for (const [path, text] of Object.entries(files)) put(path, text);
  for (const [path, to] of Object.entries(links)) symlinkSync(to, path);
  for (const path of tracked) git(one.project, "add", "-f", path);
  const lines = [...(inactive === undefined ? [lineOf(ago(40 * MINUTE), { kind: "session-activated", page: "canonical-sdlc" }, sessionOf(made))] : []), ...entries.map((entry) => lineOf(SINCE, entry, sessionOf(made)))];
  if (by?.joined !== undefined) {
    const agentCall = idOf("tool-call", `call-${key}`);
    const worktree = by.joined.worktree === null ? null : idOf("worktree", by.joined.worktree);
    lines.push(lineOf(ago(30 * MINUTE), { kind: "agent-started", agentCall, name: `n${key}`, role: by.type, run: null, task: null, worktree, brief: null }, sessionOf(made)));
    keepJoin(one, agentCall, `a${key}`, ago(29 * MINUTE));
  }
  if (lines.length > 0) keepLines(one, lines, sessionOf(made));
  const record = keptAt(one, worktreeOwner.place, { worktree: "w1" });
  const owner = { at: ago(MINUTE), core: CORE, session: idOf("session", sessionOf(made)), call: null, override: null, run: idOf("run", "ponds"), task: null, agentName: ownerOfW1 ?? null, path: join(one.project, ".worktrees", "w1"), branch: "w1", base: idOf("commit", "a".repeat(40)) };
  put(record, `\n${write(worktreeOwner, { ...owner, agentName: "an-earlier-one" })}\n${write(worktreeOwner, owner)}`);
}

const LISTED = [{ tool: "before-file-write", came: "answer" }];
let one: World;
let claude: ClaudeCode;
beforeAll(() => {
  one = repository();
  // The git of this test is the one the program is to ask.
  claude = session(SHIPPED, { env: { PATH: `${dirname(process.execPath)}:${process.env["PATH"] ?? ""}` } }, one);
});
afterAll(() => claude.close());
/** The write of a case, as Claude Code reports it. */
function wrote(made: Made, to: ClaudeCode = claude, where: World = one, more: Readonly<Record<string, unknown>> = {}): Promise<Heard> {
  const sent = placedIn(where, sentOf(made), made);
  return to.happened("PreToolUse", sent.tool_name, { ...sent, ...more });
}
const told = ({ entries, decision, reasons, context, notices, input }: Heard): readonly unknown[] => [entries, decision, reasons, context, notices, input];
const PASSED = [LISTED, "none", [], [], [], null];
/** How the answer came and what was decided, for a case that another one beside it tells apart. */
const came = ({ entries, decision }: Heard): readonly unknown[] => [entries, decision];
const REFUSED = [LISTED, "refused"];
const BLOCKED = [[{ tool: "before-file-write", came: "failure" }], "refused"];
const saidOf = (said: Refusal | Question, made: Made, where: World = one): string => wordingOfRule(JSON.parse(JSON.stringify(placedIn(where, said, made)).replace("<since>", SINCE)) as Refusal | Question);
const refusedBy = (refused: Refusal, made: Made, where: World = one): readonly unknown[] => [LISTED, "refused", [saidOf(refused, made, where)], [], [], null];
function expected(made: Made): readonly unknown[] {
  if (made.refused !== undefined) return refusedBy(made.refused, made);
  return made.asked === undefined ? PASSED : [LISTED, "asked", [saidOf(made.asked, made)], [], [], null];
}

describe("each rule", () => {
  for (const made of cases) {
    const { refused, asked } = made;
    test(`${refused !== undefined ? `${refused.rule} refuses` : asked !== undefined ? `${asked.rule} asks about` : "lets go on"}: ${made.what}`, async () => {
      layOut(one, made);
      expect(told(await wrote(made))).toEqual(expected(made));
    });
  }
  test("what is refused is not written, and what goes on is", async () => {
    await using open = session(SHIPPED, { session: sessionOf({ key: "900" }) }, one);
    layOut(one, more("900", { path: PLAN }));
    for (const [change, ran] of [["no head\n", false], [plan(), true]] as const) {
      const input = placedIn(one, { file_path: PLAN, content: change }, { key: "900" });
      expect((await open.call("Write", input)).ran).toBe(ran);
    }
  });
});

describe("a project with no git folder", () => {
  /** Its protected store stands in Claude Code's own folder, beside what belongs to the machine. */
  async function without(): Promise<{ readonly where: World; readonly store: string; readonly home: string }> {
    const top = realpathSync(mkdtempSync(join(tmpdir(), "no-git-")));
    const where = { project: join(top, "project"), git: "", claudeHome: join(top, "claude") };
    for (const folder of [where.project, where.claudeHome]) mkdirSync(folder);
    writeFileSync(join(where.claudeHome, "history.jsonl"), "");
    const store = valueOf(await makeStore({ folder: where.project, gitFolder: { ok: true, value: null }, claudeHome: where.claudeHome }));
    return { where, store: join(store.protected.path), home: store.home.path };
  }
  test("its protected store is refused, and the record of admission control beside it is not", async () => {
    const { where, store, home } = await without();
    await using open = session(SHIPPED, {}, where);
    const ask = (path: string): Promise<Heard> => wrote(more("905", { path }), open, where);
    const refused: Refusal = { rule: "no-write-into-protected-store", says: "refuse", facts: { path: join(store, "a"), access: "write", store, isKnown: true } };
    expect(told(await ask(join(store, "a")))).toEqual([LISTED, "refused", [wordingOfRule(refused)], [], [], null]);
    expect(came(await ask(join(where.project, ".git", OURS, "a")))).toEqual(REFUSED);
    expect(told(await ask(join(home, ...admissionRecord.place.names.map(String))))).toEqual(PASSED);
  });
});

describe("where the project's files stand", () => {
  const OFF = "permission-screen: off\n";
  test("the configuration is one before it is there, by any way of writing its name", async () => {
    const where = repository();
    await using open = session(SHIPPED, {}, where);
    for (const [key, path] of [["970", CONFIG], ["971", `${PROJECT}/.bionic/Config.yaml`]] as const) {
      const made = more(key, { path, change: OFF });
      layOut(where, made);
      expect([path, told(await wrote(made, open, where))]).toEqual([path, [LISTED, "asked", [saidOf(asks(false, []), made, where)], [], [], null]]);
    }
  });
  test("the folder of documents is one before it is there, by any way of writing its name", async () => {
    const where = repository();
    await using open = session(SHIPPED, {}, where);
    const made = more("976", { path: `${PROJECT}/.Bionic/Docs/Plans/w<k>.plan.md`, change: "no head\n" });
    layOut(where, made);
    expect(told(await wrote(made, open, where))).toEqual(refusedBy(noHead(made.path), made, where));
  });
  // macOS has every file of the person under a second path that no link leads to.
  test.skipIf(!existsSync("/System/Volumes/Data/private/tmp"))("a file under the second path macOS has for it is the same file", async () => {
    const second = "/System/Volumes/Data<top>";
    for (const [key, path, refused] of [
      ["977", PLAN, noHead(`${second}${PLAN.slice("<top>".length)}`)], ["978", `${MEMORY}/a<k>.md`, inMemory(`${MEMORY}/a<k>.md`)], ["979", `${PROJECT}/docs/w<k>.plan.md`, null],
    ] as const) {
      const made = more(key, { path: `${second}${path.slice("<top>".length)}`, change: "no head\n" });
      layOut(one, made);
      expect([path, told(await wrote(made))]).toEqual([path, refused === null ? PASSED : refusedBy(refused, made)]);
    }
  });
  test("a path may begin with the home folder", async () => {
    await using open = session(SHIPPED, { env: { HOME: one.project } }, one);
    const made = more("972", { path: "~/.git/<store>/a" });
    expect(told(await wrote(made, open))).toEqual(refusedBy(inStore(`${STORE}/a`), made));
  });
  test("a project whose git folder stands elsewhere is no worktree of itself", async () => {
    const top = world();
    const apart = { ...top, project: join(dirname(top.project), "apart"), git: join(dirname(top.project), "kept") };
    git(top.project, "init", "-q", "--separate-git-dir", apart.git, apart.project);
    await using open = session(SHIPPED, {}, apart);
    const made = more("973", { path: "<top>/apart/a.ts", by: IMPLEMENTOR });
    layOut(apart, made);
    expect(told(await wrote(made, open, apart))).toEqual(PASSED);
  });
  test("in a session begun in a worktree the documents stand in the main checkout", async () => {
    const where = repository();
    await using open = session(SHIPPED, {}, { ...where, project: join(where.project, ".worktrees", "w1") });
    const [there, copy] = [more("974", { path: PLAN, change: plan() }), more("975", { path: `${W1}/.bionic/docs/plans/w<k>.plan.md`, change: plan() })];
    for (const each of [there, copy]) layOut(where, each);
    expect(told(await wrote(there, open, where))).toEqual(PASSED);
    expect(told(await wrote(copy, open, where))).toEqual(refusedBy(inFolder(copy.path, "elsewhere"), copy, where));
  });
});

describe("the run of a plan", () => {
  const [RUN, OTHER] = ["ponds", "a-hedge"];
  type Ran = RunEntry["entry"];
  const file = join(".bionic", "docs", "plans", "ponds.plan.md");
  const chosen = (value: string): Ran => ({ kind: "setting-chosen", setting: "rigor", value, direction: { how: "permission-prompt", call: idOf("tool-call", "toolu_choice") } });
  /** A world with one run, begun for the plan, whose record holds these entries. */
  function running(entries: readonly Ran[], begunAs = file): { readonly where: World; readonly made: (change: string) => Made } {
    const where = repository();
    const at = join(where.project, file);
    const begun = { at: ago(900), session: "another-session" };
    keepRun(where, RUN, { ...begun, plan: begunAs, entries });
    put(at, plan());
    // Another run of the project, which comes first by its name.
    keepRun(where, OTHER, begun);
    const made = (change: string): Made => more("910", { path: at, change });
    layOut(where, made(""));
    return { where, made };
  }
  const answers = async (entries: readonly Ran[], change: string, begunAs = file): Promise<Heard> => {
    const { where, made } = running(entries, begunAs);
    await using open = session(SHIPPED, {}, where);
    return await wrote(made(change), open, where);
  };
  const ON = ago(900).slice(0, 10);
  const landed = (task: string): Ran => ({ kind: "landed", task: idOf("task", task), commit: idOf("commit", "b".repeat(40)), how: "queue" });

  test("a line that says the principal chose the rigor stands where the run's record holds that choice, whichever session writes the plan", async () => {
    const line = { "rigor-override": `by the principal on ${ON}` };
    expect(told(await answers([chosen("double")], plan(line)))).toEqual(PASSED);
    expect(came(await answers([chosen("double"), chosen("single")], plan(line)))).toEqual(REFUSED);
    expect(came(await answers([], plan(line)))).toEqual(REFUSED);
    // The run was begun for the same file under another name.
    expect(told(await answers([chosen("double")], plan(line), file.replace("plans", "Plans")))).toEqual(PASSED);
  });
  test("a run whose beginning is damaged stops no write to the plan of another", async () => {
    const { where, made } = running([chosen("double")]);
    put(keptAt(where, runBegun.place, { run: OTHER }), "torn");
    await using open = session(SHIPPED, {}, where);
    const ruledBy = (rigor: string): Made => made(plan({ rigor, "rigor-override": `by the principal on ${ON}` }));
    expect(told(await wrote(ruledBy("double"), open, where))).toEqual(PASSED);
    // The run of this plan was read: what its record does not hold is refused as ever.
    expect(came(await wrote(ruledBy("single"), open, where))).toEqual(REFUSED);
  });
  test("while the run of this plan cannot be read its order is not judged, and no line stands that only its record could bear out", async () => {
    const late = planOf({}, REVIEW, { id: "T3", step: "7", kind: "test", files: "record/w/T3.md" });
    const circle = planOf({ deps: "T2" }, { id: "T2", deps: "T1", files: "src/b.ts" });
    const byThePrincipal = plan({ "rigor-override": `by the principal on ${ON}` });
    const { where, made } = running([chosen("double")]);
    await using open = session(SHIPPED, {}, where);
    const decided = async (change: string): Promise<string> => (await wrote(made(change), open, where)).decision;
    const each = async (): Promise<readonly string[]> => [await decided(plan()), await decided(late), await decided(byThePrincipal), await decided(circle)];
    expect(await each()).toEqual(["none", "refused", "none", "refused"]);
    put(keptAt(where, runRecord.place, { run: RUN }), "\n{ torn\n");
    expect(await each()).toEqual(["none", "none", "refused", "refused"]);
  });
  test("a plan that no run is found for is judged as one of which nothing is begun, also beside a beginning that cannot be read", async () => {
    const late = planOf({}, REVIEW, { id: "T3", step: "7", kind: "test", files: "record/w/T3.md" });
    const { where, made } = running([], join(".bionic", "docs", "plans", "another.plan.md"));
    put(keptAt(where, runBegun.place, { run: OTHER }), "torn");
    await using open = session(SHIPPED, {}, where);
    expect(told(await wrote(made(plan()), open, where))).toEqual(PASSED);
    expect((await wrote(made(late), open, where)).decision).toBe("refused");
  });
  test("a test after the review may stand once both are landed, and one after a review that is open may not", async () => {
    const late = planOf({}, REVIEW, { id: "T3", step: "7", kind: "test", files: "record/w/T3.md" });
    expect(told(await answers([landed("T2"), landed("T3")], late))).toEqual(PASSED);
    expect(came(await answers([landed("T3")], late))).toEqual(REFUSED);
  });
  test("tasks that are begun make no circle", async () => {
    const circle = planOf({ deps: "T2" }, { id: "T2", deps: "T1", files: "src/b.ts" });
    expect(came(await answers([], circle))).toEqual(REFUSED);
    expect(told(await answers([landed("T2")], circle))).toEqual(PASSED);
  });
});

describe("the session plan", () => {
  function plansOf(where: World, key: string): readonly unknown[] {
    const record = keptAt(where, sessionRecord.place, { session: sessionOf({ key }) });
    const { entries } = valueOf(read(sessionRecord, { ok: true, value: readFileSync(record) }));
    return entries.flatMap(({ entry, call }) => (entry.kind === "session-plan-set" ? [{ plan: entry.plan, run: entry.run, call }] : []));
  }
  const ask = async (key: string, made: Omit<Case, "shell">): Promise<readonly unknown[]> => {
    const own = more(key, made);
    layOut(one, own);
    expect(told(await wrote(own))).toEqual(PASSED);
    return plansOf(one, key);
  };
  const setTo = (path: string, key: string): readonly unknown[] => [{ plan: placedIn(one, path, { key }), run: null, call: `toolu_${key}` }];

  test("a new plan the main thread writes is recorded before the write goes on", async () => {
    expect(await ask("920", { path: PLAN, change: plan() })).toEqual(setTo(PLAN, "920"));
    expect(await ask("921", { path: `${DOCS}/plans/pond<k>/wave.plan.md`, change: plan() })).toEqual(setTo(`${DOCS}/plans/pond<k>/wave.plan.md`, "921"));
    expect(await ask("922", { path: `${DOCS}/incidents/w<k>.plan.md`, change: plan() })).toEqual(setTo(`${DOCS}/incidents/w<k>.plan.md`, "922"));
  });
  test("a second new plan takes the place of the first", async () => {
    const [first, second] = [more("923", { path: PLAN, change: plan() }), more("923", { path: `${DOCS}/plans/second<k>.plan.md`, change: plan() })];
    layOut(one, first);
    for (const made of [first, second]) expect(told(await wrote(made))).toEqual(PASSED);
    expect(plansOf(one, "923")).toEqual([...setTo(PLAN, "923"), ...setTo(second.path, "923")]);
  });
  test("its path is the one the disk has, whatever way the call took", async () => {
    expect(await ask("924", { path: `plans-<k>/w<k>.plan.md`, links: { [`${PROJECT}/plans-<k>`]: `${DOCS}/plans` }, change: plan() })).toEqual(setTo(PLAN, "924"));
  });
  test("no other write makes one", async () => {
    const made: readonly Omit<Case, "shell">[] = [
      { path: PLAN, change: plan(), by: { type: "general-purpose" } },
      { path: PLAN, change: plan(), files: { [PLAN]: plan() } },
      { path: PLAN, change: { from: "Dig", to: "Dig deep" }, files: { [PLAN]: plan() } },
      { path: SPEC, change: spec() },
      { path: `${DOCS}/plans/continuation<k>.md`, change: head() },
      { path: `${DOCS}/plans/a<k>/b/w.plan.md`, change: plan() },
      { path: `${DOCS}/specs/w<k>.plan.md`, change: plan() },
      { path: `${DOCS}/record/w<k>.plan.md`, change: plan() },
      { path: `${PROJECT}/w<k>.plan.md`, change: "# A pond\n" },
    ];
    for (const [at, each] of made.entries()) expect([at, await ask(String(930 + at), each)]).toEqual([at, []]);
  });
  test("a plan that is refused makes none", async () => {
    const made = more("940", { path: PLAN, change: "no head\n" });
    layOut(one, made);
    expect(came(await wrote(made))).toEqual(REFUSED);
    expect(plansOf(one, "940")).toEqual([]);
  });
  test("where it cannot be recorded the plan is not written", async () => {
    const made = more("941", { path: PLAN, change: plan() });
    layOut(one, made);
    const record = keptAt(one, sessionRecord.place, { session: sessionOf(made) });
    chmodSync(record, 0o400);
    expect(came(await wrote(made))).toEqual(BLOCKED);
    chmodSync(record, 0o600);
    expect(told(await wrote(made))).toEqual(PASSED);
  });
});

describe("what cannot be read", () => {
  test("nothing is written where the session's record cannot be read or has a damaged line, and the next session's write is answered", async () => {
    const made = more("950", { path: `${PROJECT}/a<k>.ts` });
    layOut(one, made);
    const record = keptAt(one, sessionRecord.place, { session: sessionOf(made) });
    expect(told(await wrote(made))).toEqual(PASSED);
    chmodSync(record, 0);
    expect(came(await wrote(made))).toEqual(BLOCKED);
    chmodSync(record, 0o600);
    keepLines(one, ["{}\n"], sessionOf(made));
    expect(came(await wrote(made))).toEqual(BLOCKED);
    const next = more("951", { path: `${PROJECT}/a<k>.ts` });
    layOut(one, next);
    expect(told(await wrote(next))).toEqual(PASSED);
  });
  test("an agent with a worktree writes nothing in one whose record cannot be read", async () => {
    const made = more("952", { path: `${W1}/a<k>.ts`, by: ownsW1 });
    layOut(one, made);
    const main = more("954", { path: `${W1}/a<k>.ts` });
    layOut(one, main);
    const record = keptAt(one, worktreeOwner.place, { worktree: "w1" });
    chmodSync(record, 0);
    expect(came(await wrote(made))).toEqual(BLOCKED);
    expect(told(await wrote(main))).toEqual(PASSED);
    chmodSync(record, 0o600);
    expect(told(await wrote(made))).toEqual(PASSED);
  });
  test("a worktree whose name is no id of bionic's is open to everybody but an agent of bionic's own", async () => {
    git(one.project, "worktree", "add", "-q", "-b", "w3", join(".worktrees", "w.3"));
    const path = `${PROJECT}/.worktrees/w.3/a<k>.ts`;
    const made = [more("955", { path }), more("956", { path, by: { type: "general-purpose", joined: { worktree: null } } }), more("957", { path, by: ownsW1 })];
    for (const each of made) layOut(one, each);
    expect(await Promise.all(made.map(async (each) => came(await wrote(each))))).toEqual([[LISTED, "none"], [LISTED, "none"], BLOCKED]);
  });
  test("a write goes nowhere that cannot be told", async () => {
    const path = `${PROJECT}/shut/in/a.ts`;
    const [made, inactive] = [more("953", { path }), more("958", { path, inactive: true })];
    for (const each of [made, inactive]) layOut(one, each);
    const shut = placedIn(one, `${PROJECT}/shut`, made);
    mkdirSync(join(shut, "in"), { recursive: true });
    chmodSync(shut, 0);
    expect(came(await wrote(made))).toEqual(BLOCKED);
    expect(told(await wrote(inactive))).toEqual(refusedBy(inStore(path, false), inactive));
    chmodSync(shut, 0o700);
    for (const each of [made, inactive]) expect(told(await wrote(each))).toEqual(PASSED);
  });
});

describe("a late answer", () => {
  test("once the time is over the write is refused, and no session plan is recorded for it", async () => {
    const apart = repository();
    const store = await storeOf(apart);
    const made = more("960", { path: PLAN, change: plan() });
    layOut(apart, made);
    const record = keptAt(apart, sessionRecord.place, { session: sessionOf(made) });
    const isSet = (): boolean => readFileSync(record, "utf8").includes("session-plan-set");
    const sent = { ...SAMPLES["before-file-write"], ...placedIn(apart, sentOf(made), made) };
    const before = { project: process.env["CLAUDE_PROJECT_DIR"], home: process.env["CLAUDE_CONFIG_DIR"] };
    Object.assign(process.env, { CLAUDE_PROJECT_DIR: apart.project, CLAUDE_CONFIG_DIR: apart.claudeHome });
    /** The time is over at once, while the handler still reads, or never. */
    const answer = async (isLate: boolean): Promise<string> => {
      const timed: Clock = { ...clock, passed: () => 0, after: (_, work) => { if (isLate) queueMicrotask(work); return () => {}; } };
      return (await answerEntrance({ tool: "before-file-write", arguments: handedOver("before-file-write", sent), id: null }, HANDLERS, { clock: timed, store }, new AbortController().signal))?.text ?? "";
    };
    try {
      const { hookSpecificOutput: refused } = JSON.parse(await answer(true)) as { readonly hookSpecificOutput: unknown };
      expect(refused).toMatchObject({ permissionDecision: "deny", permissionDecisionReason: wordingOfMessage({ message: "event-late", facts: { seconds: deadlineOf("before-file-write") } }) });
      // The handler goes on reading after it was given up. What it would still change, it has changed by then.
      await Bun.sleep(500);
      expect(isSet()).toBe(false);
      expect([await answer(false), isSet()]).toEqual(["{}", true]);
    } finally {
      for (const [name, value] of [["CLAUDE_PROJECT_DIR", before.project], ["CLAUDE_CONFIG_DIR", before.home]] as const) {
        if (value === undefined) delete process.env[name];
        else process.env[name] = value;
      }
    }
  });
});

describe("beside the shell", () => {
  /** The rule each of the shell's refusals is, by its words. The first that fits counts. */
  const SAYS: readonly (readonly [RegExp, string])[] = [
    [/this writes the memory store/, "no-write-into-memory-store"], [/this changes the seal's home/, "no-write-into-protected-store"],
    [/an agent's change never goes to the person/, "settings-change-is-no-agents"], [/a faulty row in screen-commands/, "no-misstated-asked-command-written"],
    [/this artifact is outside the docs root|targets an unpinned \.bionic root/, "document-stands-in-its-folder"], [/this artifact has no content/, "document-has-content"], [/this artifact has no frontmatter block/, "document-has-a-head"],
    [/this artifact declares no (?:governing skill|intent:|rigor:|scale:)|this plan is missing frontmatter flags/, "head-has-its-settings"], [/that (?:intent|rigor|scale) is not/, "head-is-understood"],
    [/this plan is written from a worktree/, "plan-is-written-in-the-main-checkout"], [/this plan holds what version 15 does not/, "plan-holds-no-state"], [/a criterion names a task the Tasks table lacks/, "criterion-names-a-task-of-the-plan"],
    [/missing column/, "tasks-table-has-its-columns"], [/cells for \d+ columns/, "task-row-fits-its-columns"], [/id does not match/, "task-has-an-id-of-its-own"], [/is outside 3-9/, "task-has-a-step"], [/kind \S+ is not one of/, "task-has-a-kind"],
    [/a correction row comes after the merge/, "correction-follows-the-merge"], [/task declares questions/, "questions-are-a-reviews"], [/dep \S+ names no row/, "task-waits-for-what-is-there"], [/has a bracket/, "file-pattern-has-no-bracket"],
    [/the order is build, regression, review, release/, "tasks-keep-their-order"], [/cycle through/, "no-circle-of-waits"], [/no override event/, "setting-choice-is-recorded"],
    [/this spec names no '## Design' anywhere/, "design-is-stated"], [/the adrs: path/, "decision-records-are-there"], [/Goal section is empty|the first section is not '## Goal'/, "document-opens-on-its-goal"], [/theme sections, not 3 to 6/, "requirements-stand-under-themes"],
  ];
  /** A case as the shell's own files have it, each under `laid` by its path from the top. */
  function filesOf(made: Made): Readonly<Record<string, string>> {
    const { files = {}, links = {}, tracked = [] } = placed(made, made, ".", "bionic-seal");
    return {
      ...Object.fromEntries(Object.entries(files).map(([path, text]) => [join("laid", path), text])),
      ...(made.inactive === undefined ? { [`laid/project/.bionic/tmp/engaged-${sessionOf(made)}.state`]: "plan=none\n" } : {}),
      "laid/project/.bionic/tmp/kept": "", "laid/claude/projects/kept": "", "laid/claude/skills/kept": "", tracked: tracked.map((path) => `${path}\n`).join(""), links: Object.entries(links).map(([path, to]) => `${path}\t${to}\n`).join(""),
    };
  }
  let asked: Promise<readonly Compared<Made, string | null>[]> | undefined;
  const shell = (): Promise<readonly Compared<Made, string | null>[]> => (asked ??= shellAnswers<Made, string | null>({
    commit: FINAL_BUILD, load: [], inputs: cases, parts: 4, limit: 900,
    ask: `
      mkdir project && cd project && git init -q -b main && git -c user.name=T -c user.email=t@example.invalid commit -q --allow-empty -m first
      for name in w1 w2; do git worktree add -q -b $name .worktrees/$name; done
      cd .. && cp -R laid/. .
      while IFS=$'\\t' read -r path to; do ln -s "$PWD/$to" "$path"; done < links
      while read -r path; do git -C project add -f "$PWD/$path"; done < tracked
      cat | sed "s#<top>#$PWD#g" > sent.json
      cd "$(jq -r .cwd sent.json)" && env -u CLAUDE_PROJECT_DIR -u CLAUDE_CODE_SESSION_ID CLAUDE_CONFIG_DIR="$OLDPWD/claude" bash "$SHELL_TREE/hooks/canonical-sdlc-governing-skill.sh" < "$OLDPWD/sent.json"`,
    given: (made) => ({ files: filesOf(made), input: JSON.stringify({ hook_event_name: "PreToolUse", ...placed(sentOf(made), made, "<top>", "bionic-seal") }) }),
    read: ({ out, err, rc }) => {
      if (rc === 0) return out.includes('"permissionDecision":"ask"') || /"permissionDecision": *"ask"/.test(out) ? "settings-change-asked" : out.trim() === "" ? null : out;
      return SAYS.find(([words]) => words.test(err))?.[1] ?? `${rc}: ${err}`;
    },
  }));

  for (const { what, key, refused, asked: question, shell: says } of cases) {
    const ours = refused?.rule ?? question?.rule ?? null;
    const why = DIFFERENT[what];
    const by = (rule: string | null): string => (rule === null ? "let it go on" : `answer by ${rule}`);
    test(`${what}: ${ours === says ? `both ${by(ours)}` : `the shell would ${by(says)}, and we ${by(ours)}, for ${why}`}`, async () => {
      expect((await shell()).find(({ input }) => input.key === key)?.value).toBe(says);
      expect(ours === says).toBe(why === undefined);
    }, 1_000_000);
  }
  test("every difference that is named is one of a case", () => {
    expect(Object.keys(DIFFERENT).filter((what) => !Object.hasOwn(CASES, what))).toEqual([]);
    expect(existsSync(one.project)).toBe(true);
  });
});
