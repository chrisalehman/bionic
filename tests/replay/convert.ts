// A recorded call of 2.x in the new program's terms: the event with what Claude Code would send, and the state its folder stands for
// as changes to an empty store. A command line that only starts a script of 2.x is the call of the tool rules/jobs.tsv gives its job to.
// It carries over what 2.x wrote and decides nothing: where a fact has no place in the new program, or lacks what its entry needs, it
// says so by a row of cannot-carry.tsv and never puts something likely in its place.
import { basename, dirname, join } from "node:path";
import { OWN_TOOL, readEvent } from "../../payload/ts/claude-code/events-in.ts";
import { pluginList } from "../../payload/ts/claude-code/list-source.ts";
import { type AgentId, type Id, type IdRefusal, parseId, type SessionId, type ToolCallId, type WorktreeId } from "../../payload/ts/core/ids.ts";
import type { Result } from "../../payload/ts/core/result.ts";
import { type Digest, digestOf } from "../../payload/ts/core/text/digest.ts";
import { byBytes } from "../../payload/ts/core/text/order.ts";
import { parseTimestamp, secondsOf, type Timestamp, timestampAt } from "../../payload/ts/core/time.ts";
import type { ListedName } from "../../payload/ts/domain/permissions/actions.ts";
import { readCommand } from "../../payload/ts/domain/shell-command/command-text.ts";
import { SHELLS } from "../../payload/ts/domain/shell-command/programs.ts";
import type { ParsedCommand, ShellCommand } from "../../payload/ts/domain/shell-command/types.ts";
import { type EventName, isEventName } from "../../payload/ts/events/table.ts";
import { addEntry, type Change, claimName, keepCopy, replaceValue } from "../../payload/ts/formats/change.ts";
import { agentJoin } from "../../payload/ts/formats/claims/agent-join.ts";
import { consents } from "../../payload/ts/formats/claims/consents.ts";
import { documentCopy } from "../../payload/ts/formats/claims/document-copy.ts";
import { runBegun } from "../../payload/ts/formats/claims/run-begun.ts";
import { ALLOWANCES, headSettings } from "../../payload/ts/formats/documents/head.ts";
import { machineSettings } from "../../payload/ts/formats/home-store/machine-settings.ts";
import { type RunEntry, runRecord } from "../../payload/ts/formats/records/run-record.ts";
import { type SessionEntry, sessionRecord } from "../../payload/ts/formats/records/session-record.ts";
import { worktreeOwner } from "../../payload/ts/formats/records/worktree-owner.ts";
import { EARLIER_PLACES } from "../../payload/ts/system/earlier-version.ts";
import { isToolName, readCall } from "../../payload/ts/tool-calls/table.ts";
import { JOB_LIST } from "../../tools/ts/job-list.ts";
import { rowsOf } from "../../tools/ts/record.ts";
import { FINAL_BUILD, fileAt } from "../../tools/ts/recorded.ts";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { EVENTS, isEventKind, matches } from "../stub/events.ts";
import { isList, isObject, isText, type Members, parsed } from "../stub/json.ts";
import { handedOver } from "../support/listed-event.ts";

/** A line of a recording's `calls/`, as far as it is read here. */
export interface RecordedCall {
  readonly test: string;
  readonly n: number;
  readonly door: string;
  readonly args: readonly string[];
  readonly cwd: string;
  readonly env: Readonly<Record<string, string>>;
  readonly clock: number;
  readonly stdin: { readonly id?: string };
  readonly before: string;
}
/** Gives a content of the recording by its id. */
export type ReadContent = (id: string) => Uint8Array;

/** What is asked of the new program. The paths are the recording's own, for whoever puts the folder somewhere to change. */
export interface Converted {
  readonly carried: true;
  /** What Claude Code sends, whole, and the entrances of the new program that hear it. */
  readonly sent: Members;
  readonly events: readonly EventName[];
  readonly project: string;
  readonly claudeHome: string;
  /** In the order they are made in, on an empty store. */
  readonly changes: readonly Change[];
}
export interface NotConverted {
  readonly carried: false;
  /** Every reason there is, by its row of the list and in the list's order, so that a count takes each call once, by the first. */
  readonly why: readonly string[];
}
export type Conversion = (Converted | NotConverted) & {
  /** The rows of the list that cost nothing, and those with a stand-in, that this call met. */
  readonly noted: readonly string[];
  /** The files in the folders 2.x keeps its own in that are of no kind it has: what a test put there. */
  readonly strange: readonly string[];
};

// ---- the list

interface Row {
  readonly what: string;
  readonly costs: string;
  readonly reason: string;
}
const LIST = join(ROOT, "tests/replay/cannot-carry.tsv");
export function listed(): readonly Row[] {
  return rowsOf(LIST).map(([what = "", costs = "", reason = ""]) => ({ what, costs, reason }));
}

/** Thrown where a fact cannot be carried, and caught where the next fact begins. */
class Lost extends Error {
  readonly what: string;
  constructor(what: string) {
    super(what);
    this.what = what;
  }
}
const lost = (what: string): never => { throw new Lost(what); };
const idOf = <Kind extends string>(read: Result<Id<Kind>, IdRefusal>, what: string): Id<Kind> => (read.ok ? read.value : lost(what));
const NO_ID = "line with a name that is no id";

// ---- the folder before the call

export interface Entry {
  readonly kind: string;
  readonly mode: number;
  /** When it was last written, in whole seconds. */
  readonly at: number;
  /** The same with its fraction, which keeps only the order of what was written in one second. */
  readonly time: number;
  readonly id: string;
  readonly name: string;
}
/** The world's folder under which the recorder put everything, as each recorded path begins. */
const WORLD = /^(?:\/private)?\/var\/folders\/00\/0+\/T\/bionic-fence\.0+\/r\d+\//;
const inWorld = (path: string): string => path.replace(WORLD, "");

/** The entries of a listed folder. A line of another form ends the reading, for what it names would be missed by nobody. */
export const entriesIn = (listing: Uint8Array): readonly Entry[] => Buffer.from(listing).toString().split("\n").filter((line) => line !== "").map((line) => {
  const [, kind = "", mode = "", time = "", id = "", name = ""] = /^([dflux]) ([0-7]+) (\d+(?:\.\d+)?) (\S+) (.+)$/.exec(line) ?? [];
  if (kind === "") throw new Error("a line of a recorded folder is not in its form");
  return { kind, mode: Number.parseInt(mode, 8), at: Math.floor(Number(time)), time: Number(time), id, name };
});

interface Folder {
  readonly find: (path: string) => Entry | null;
  readonly list: (path: string) => readonly Entry[];
  /** Every file below a folder, by its path from there. */
  readonly files: (path: string) => readonly (Entry & { readonly path: string })[];
  readonly bytes: (entry: Entry) => Uint8Array;
  readonly text: (entry: Entry) => string;
}
function folders(read: ReadContent): (root: string) => Folder {
  const known = new Map<string, readonly Entry[]>();
  const entriesOf = (id: string): readonly Entry[] => {
    const found = known.get(id) ?? entriesIn(read(id));
    known.set(id, found);
    return found;
  };
  return (root) => {
    const find = (path: string): Entry | null =>
      inWorld(path).split("/").filter((name) => name !== "").reduce<Entry | null>((within, name) => (within?.kind === "d" ? entriesOf(within.id).find((one) => one.name === name) ?? null : null), { kind: "d", mode: 0o755, at: 0, time: 0, id: root, name: "" });
    const list = (path: string): readonly Entry[] => {
      const found = find(path);
      return found?.kind === "d" ? entriesOf(found.id) : [];
    };
    const bytes = (entry: Entry): Uint8Array => (entry.id === "-" ? new Uint8Array() : read(entry.id));
    const files = (path: string): readonly (Entry & { readonly path: string })[] =>
      list(path).flatMap((one) => (one.kind === "d" ? files(join(path, one.name)).map((below) => ({ ...below, path: join(one.name, below.path) })) : [{ ...one, path: one.name }]));
    return { find, list, files, bytes, text: (entry) => Buffer.from(bytes(entry)).toString() };
  };
}

interface Place {
  readonly project: string;
  /** Null for a project with no git directory. */
  readonly git: string | null;
}
/** The project a folder is in: that of its git directory, a worktree's being the main one's, or the nearest folder that has a `.bionic`. */
function placeOf(folder: Folder, from: string): Place | null {
  for (let at = from; WORLD.test(at); at = dirname(at)) {
    const git = folder.find(join(at, ".git"));
    if (git?.kind === "d") return { project: at, git: join(at, ".git") };
    const main = git?.kind === "f" ? /^gitdir: (.*)\/\.git\/worktrees\//.exec(folder.text(git))?.[1] : undefined;
    if (main !== undefined) return { project: main, git: join(main, ".git") };
  }
  for (let at = from; WORLD.test(at); at = dirname(at)) if (folder.find(join(at, ".bionic")) !== null) return { project: at, git: null };
  return null;
}

// ---- the event

interface Registered {
  readonly event: string;
  readonly matcher: string | null;
}
type Hooks = Readonly<Record<string, readonly { readonly matcher?: string; readonly hooks: readonly { readonly command?: string; readonly tool?: string }[] }[]>>;
const entriesOfList = (list: { readonly hooks: Hooks }): readonly (Registered & { readonly starts: string })[] => Object.entries(list.hooks).flatMap(([event, groups]) =>
  groups.flatMap(({ matcher = null, hooks }) => hooks.map(({ command = "", tool = "" }) => ({ event, matcher, starts: `${command}${tool}` }))));

/** What is asked of an event, from both lists of registrations: that of 2.x and the new program's. */
function registrations(): { readonly script: (words: readonly string[]) => readonly Registered[]; readonly hears: (event: string, value: string | null) => readonly EventName[] } {
  const old = entriesOfList(JSON.parse(fileAt(FINAL_BUILD, "hooks/hooks.json")) as { readonly hooks: Hooks });
  const now = entriesOfList(JSON.parse(JSON.stringify(pluginList())) as { readonly hooks: Hooks });
  return {
    script: (words) => old.filter(({ starts }) => starts.endsWith(`/${words.join(" ")}`)),
    hears: (event, value) => now.filter((one) => one.event === event && (value === null || matches(one.matcher, value))).map(({ starts }) => starts).filter(isEventName),
  };
}

/** Every command of a text, those a command is handed as text and those whose output stands in it among them. */
const everyCommand = ({ commands }: ParsedCommand): readonly ShellCommand[] => commands.flatMap((one) => (one.is === "command" ? [one, ...[one.runs, ...one.substituted].flatMap((more) => (more === null ? [] : everyCommand(more)))] : []));
/** The program a command starts. For a shell that is the file it reads its commands from. */
function programOf({ program, arguments: given }: ShellCommand): string {
  const name = basename(program?.word.read.text ?? "");
  const file = SHELLS.has(name) || name === "." || name === "source" ? given.find(({ word }) => !word.read.text.startsWith("-")) : undefined;
  return file === undefined ? name : basename(file.word.read.text);
}

// ---- a command line of 2.x as the call of a tool

/** One word of a form in the job list: one that stands for itself, or one with values to fill in. */
interface Piece {
  readonly said: string;
  readonly takes: RegExp;
  /** Whether several words may stand in its place. */
  readonly repeats: boolean;
  /** How much of it stands for itself. Of two forms that take a command line, the one with more of this is meant. */
  readonly fixed: number;
}
interface Form {
  readonly script: string;
  readonly pieces: readonly Piece[];
  readonly tool: string;
  /** By the words of the form, as pieces, the arguments of the tool that take them. */
  readonly arguments: readonly { readonly from: readonly string[]; readonly to: readonly string[] }[];
}
interface Jobs {
  /** The scripts a person, an agent or another script starts. */
  readonly scripts: ReadonlySet<string>;
  readonly forms: readonly Form[];
}

const isOption = ({ said }: Piece): boolean => said.startsWith("--");
/** What a word of a form takes: `<fix|defer>` one of its words, `<n>` a number or a name, `<why>` any text, and all else itself. */
const taking = (said: string): string => said.replace(/\[,.*$/, "").split(/(<(?:[^<>]|<[^<>]*>)*>)/).map((part, at) => {
  if (at % 2 === 0) return RegExp.escape(part);
  const inner = part.slice(1, -1);
  return inner.includes("|") ? `(?:${inner.split(/\|(?![^<]*>)/).map(taking).join("|")})` : inner === "n" ? "[\\w.-]+" : "[^]*";
}).join("");
/** The words of a form. What is optional and what is one of several is no longer told apart: a recorded command line has the one it has. */
function piecesOf(form: string): readonly Piece[] {
  const words = form.replace(/ < .*$/, "").replace(/(^| )\[+/g, "$1").match(/(?:'[^']*'|<(?:[^<>]|<[^<>]*>)*>|[^\s<'])+/g) ?? [];
  return words.flatMap((word) => word.replaceAll("'", "").replace(/\]*(…?)$/, "$1").split(/\|(?![^<]*>)/)).map((one) => ({ said: one.replace(/…$/, ""), repeats: one.endsWith("…") && !one.includes("[,") })).filter(({ said }) => said !== "").map(({ said, repeats }) => ({
    said, repeats, takes: new RegExp(`^${taking(said)}$`), fixed: said.replace(/<[^|]*>/g, "").length,
  }));
}
/** The job list, as far as a command line can be rewritten through it: the forms that a tool has taken the place of. */
function jobList(): Jobs {
  const forms = JOB_LIST.filter(({ kind, by }) => kind === "tool" && by.length === 1).flatMap((job) => job.forms.map((form): Form => ({
    script: basename(form.split(" ")[0] ?? ""), pieces: piecesOf(form.split(" ").slice(1).join(" ")), tool: (job.by[0] ?? "").replace(" ", "_"),
    arguments: job.arguments.filter(({ to }) => to.length > 0).map(({ from, to }) => ({ from: piecesOf(from).map(({ said }) => said), to })),
  })));
  return { scripts: new Set(JOB_LIST.flatMap((job) => job.forms.flatMap((form) => form.match(/[\w-]+\.sh/g) ?? []))), forms };
}

type Hits = readonly { readonly piece: Piece; readonly word: string }[];
/** Each word with the piece of the form that takes it, and null where the form does not take them all. An option may stand anywhere. */
function hitsOf(pieces: readonly Piece[], words: readonly string[]): Hits | null {
  const first = pieces.findIndex((piece) => isOption(piece) || piece.said.includes("<"));
  const begins = first === -1 ? pieces : pieces.slice(0, first);
  if (begins.some(({ said }, at) => words[at] !== said)) return null;
  const values = new Set(pieces.filter((piece, at) => !isOption(piece) && at > 0 && isOption(pieces[at - 1] ?? piece)));
  const places = pieces.filter((piece) => !isOption(piece) && (piece.repeats || !values.has(piece))).slice(begins.length);
  const best = (at: number, place: number): Hits | null => {
    const word = words[at];
    if (word === undefined) return [];
    const option = pieces.findIndex((piece) => isOption(piece) && piece.said === word);
    const value = pieces[option + 1];
    const found = option === -1
      ? places.slice(place).flatMap((piece, more) => (piece.takes.test(word) && !word.startsWith("--") ? [[[{ piece, word }], best(at + 1, place + more + (piece.repeats ? 0 : 1))] as const] : []))
      : value !== undefined && values.has(value)
        ? (value.takes.test(words[at + 1] ?? "") && at + 1 < words.length ? [[[{ piece: pieces[option] ?? value, word }, { piece: value, word: words[at + 1] ?? "" }], best(at + 2, place)] as const] : [])
        : [[pieces.filter((_, one) => one === option).map((piece) => ({ piece, word })), best(at + 1, place)] as const];
    return found.flatMap(([now, later]) => (later === null ? [] : [[...now, ...later]])).toSorted((a, b) => fixedIn(b) - fixedIn(a))[0] ?? null;
  };
  const rest = best(begins.length, 0);
  return rest === null ? null : [...begins.map((piece) => ({ piece, word: piece.said })), ...rest];
}
const fixedIn = (hits: Hits): number => hits.reduce((sum, { piece }) => sum + piece.fixed, 0);

/** The call of the tool that does what a command of 2.x did. Null where no tool takes these words. */
function toolCall({ forms }: Jobs, script: string, words: readonly string[]): { readonly tool: string; readonly given: Members } | null {
  const [best] = forms.filter((form) => form.script === script).flatMap((form) => {
    const hits = hitsOf(form.pieces, words);
    return hits === null ? [] : [{ form, hits }];
  }).toSorted((a, b) => fixedIn(b.hits) - fixedIn(a.hits));
  if (best === undefined) return null;
  const given: Record<string, unknown> = {};
  for (const { from, to } of best.form.arguments) {
    for (const at of from[0] === "always" ? [-1] : best.hits.keys()) {
      if (at >= 0 && from.some((said, more) => best.hits[at + more]?.piece.said !== said)) continue;
      const last = best.hits[at + from.length - 1];
      // The value of an option is the word after it, where the list names the option alone.
      const value = last !== undefined && isOption(last.piece) ? best.hits[at + from.length]?.word ?? last.word : last?.word ?? "";
      for (const one of to) {
        const [, name = "", list, fixed] = /^(\w+)(\[\])?(?:=(.*))?$/.exec(one) ?? [];
        const plain = value.replace(/^approval:/, "");
        const says = fixed === undefined ? (name === "run" ? nameOfPlan(plain) : plain) : fixed === "true" ? true : fixed;
        const before = given[name];
        if (list === undefined) given[name] = says;
        else given[name] = [...(isList(before) ? before : []), ...(/,/.test(last?.piece.said ?? "") ? plain.split(",") : [says])];
      }
    }
  }
  const [allowance, action] = [given["allowance"], given["action"]];
  const called = { ...given, ...(typeof allowance === "string" ? { allowance: allowanceNamed(allowance) } : {}), ...(typeof action === "string" ? { action: actionNamed(action) } : {}), ...(isList(given["each"]) ? { each: given["each"].map(rulingIn) } : {}) };
  return { tool: best.form.tool, given: withNumbers(best.form.tool, called) };
}
/** One of several rulings that 2.x took in one word, such as `D2.3=1`. */
function rulingIn(word: unknown): unknown {
  const [, decision, round, answer = ""] = /^(D\d+)\.(\d+)=(\w+)$/.exec(String(word)) ?? [];
  return decision === undefined ? word : { decision, round: Number(round), answer: /^\d+$/.test(answer) ? Number(answer) : answer };
}
/** A command line holds text alone. What its tool does not take as a text and takes as a number is the number. */
function withNumbers(tool: string, given: Members): Members {
  const read = isToolName(tool) ? readCall(tool, given) : null;
  if (read === null || read.ok) return given;
  const number = (value: unknown): unknown => (isList(value) ? value.map(number) : isText(value) && /^\d+$/.test(value) ? Number(value) : value);
  return { ...given, ...Object.fromEntries(read.error.arguments.map((name) => [name, number(given[name])])) };
}
/** The words a script is started with, where the whole command line starts this script and does nothing else. */
function onlyScript({ commands }: ParsedCommand): { readonly script: string; readonly words: readonly string[] } | null {
  const [only, ...more] = commands;
  if (only?.is !== "command" || more.length > 0 || only.assignments.length + only.redirections.length + only.prefixes.length + only.substituted.length > 0) return null;
  const script = programOf(only);
  const started = [...(only.program === null ? [] : [only.program]), ...only.arguments];
  const words = started.slice(started.findIndex(({ word }) => basename(word.read.text) === script) + 1);
  return words.every((one) => one.is === "given") ? { script, words: words.map(({ word }) => word.read.text) } : null;
}

// ---- a line of 2.x

interface Line {
  /** The form and what comes right after it, such as `run/v1`. */
  readonly form: string;
  /** The first value of a key, as 2.x reads it. Null where there is none, where it is empty and where it is `-`, which all say nothing. */
  readonly get: (key: string) => string | null;
  readonly need: (key: string) => string;
}
function lineOf(text: string): Line {
  const [form = "", ...parts] = text.split("|");
  const get = (key: string): string | null => {
    const found = parts.find((part) => part.startsWith(`${key}=`))?.slice(key.length + 1);
    return found === undefined || found === "" || found === "-" ? null : found;
  };
  return { form, get, need: (key) => get(key) ?? lost("line that lacks a member") };
}
const linesOf = (text: string): readonly string[] => text.split("\n").filter((line) => line !== "" && !line.startsWith("#"));
const timeOf = (line: Line, key = "at"): Timestamp => {
  const time = parseTimestamp(line.get(key) ?? "");
  return time.ok ? time.value : lost("line with no time");
};
const secondOf = (seconds: number): Timestamp => {
  const time = timestampAt(seconds);
  return time.ok ? time.value : lost("line with no time");
};
const commitOf = (text: string | null): Id<"commit"> => idOf(parseId("commit", text ?? ""), text === null ? "line that lacks a member" : "line with a commit that is not whole");
/** The name of no commit, where an entry has to name one and 2.x kept none. */
function noCommit({ note }: Pick<Run, "note">, what: string): Id<"commit"> {
  note(what);
  return commitOf("0".repeat(40));
}

/** Which way a line says a landing went. A merge made with git alone is one by hand, and a record is none. */
function wayOf(line: Pick<Line, "get">, { note }: Pick<Run, "note">): "queue" | "by-hand" {
  const kind = line.get("kind");
  if (kind === "hand" || kind === "git") return "by-hand";
  if (kind !== "queue" && kind !== "record") note("member way of a landing");
  return "queue";
}

/** The checksum `cksum` prints, by which 2.x knows a text, and the text's length. */
export function checksum(bytes: Uint8Array): string {
  const length = [];
  for (let left = bytes.length; left > 0; left = Math.floor(left / 256)) length.push(left % 256);
  let sum = 0;
  for (const part of [bytes, length]) {
    for (const byte of part) {
      sum ^= byte << 24;
      for (let bit = 0; bit < 8; bit++) sum = sum < 0 ? (sum << 1) ^ 0x04c11db7 : sum << 1;
    }
  }
  return `${String(~sum >>> 0)} ${String(bytes.length)}`;
}

// ---- what a run's log says

type RunSays = RunEntry["entry"];
type SessionSays = SessionEntry["entry"];
type AtPrompt = Extract<RunSays, { readonly kind: "override-given" }>["direction"];

interface Agent {
  readonly call: ToolCallId;
  readonly name: string;
  readonly agent: AgentId | null;
}
/** What the lines of one log are carried with. */
interface Run {
  readonly note: (what: string) => void;
  readonly agent: (name: string | null) => Agent | null;
  /** A page by its path as the line has it, which still names it where the page is gone. */
  readonly file: (path: string) => { readonly path: string; readonly digest: Digest };
  readonly approved: ReadonlyMap<string, Digest>;
  readonly say: (entry: RunSays) => void;
  /** Leaves out the last start of a task that was said. */
  readonly takeBack: (task: Id<"task">) => void;
  /** Says it in the record of the session whose agent it is about, or of the one the call is of. */
  readonly saySession: (entry: SessionSays) => void;
  /** Says whose worktree the line is about. */
  readonly owns: (task: Id<"task">) => void;
  /** Says for which task the agent of a name was last started. */
  readonly startsFor: (agentName: string, task: Id<"task">) => void;
  /** What the run has come to where a later line is carried by it alone: its step, its standing permissions by number, its worktrees by task. */
  readonly so: { step: number; readonly standing: Map<string, RunSays["kind"]>; readonly trees: Map<string, WorktreeId> };
}

const UNSAID = "2.x kept no words for this";
/** What no line of 2.x names, where an entry has to name something. It is in an id, so that the entry shows it. */
const NOT_KEPT = "not-kept-by-2x";
/** The allowances that have another name in 2.x. Those of the growth limits are theirs with `overrun-` in front. */
const LIMITS: Readonly<Record<string, string>> = { passes: "review-passes", "size-room": "landing-size" };
const allowanceNamed = (allowance: string): string => LIMITS[allowance] ?? allowance.replace(/^overrun-/, "");
/** What the list of actions calls each action that 2.x let the principal permit. */
const ACTIONS: Readonly<Record<string, ListedName>> = {
  "gh pr merge": "merge", "pushes to the integration branch": "push-to-integration-branch", "rewrites or deletes": "rewrite-or-delete", "leaves the machine": "change-code-host",
  "pushes a tag": "push-tag", "publishes": "publish", "changes protection": "change-protection", "changes the screen": "change-permission-settings",
};
/** What is not in that list, as a command of the project's own, keeps its name. */
const actionNamed = (act: string): string => ACTIONS[act] ?? act;
/** The words by which 2.x closes a question whose cause is gone, and not because somebody answered. */
const CAUSE_GONE = /^(?:withdrawn|drawn again|passing reading|witness|no longer failing|control|asks close|close-out refused|put |finding-move fixed)/;
const STAGES: Readonly<Record<string, string>> = { regression: "full-test-run", check: "release-check", inherited: "earlier-failure", timed: "timed-test-run", task: "task" };

const byOrchestrator = (line: Line): boolean => ["orchestrator", "lead"].includes(line.get("by") ?? "");
/** Who said it is in the line; how, only as far as the call that wrote it down. */
function saidBy(line: Line, run: Pick<Run, "note">): AtPrompt {
  run.note("member how it was said");
  return { how: "permission-prompt", call: idOf(parseId("tool-call", line.get("use") ?? NOT_KEPT), NO_ID) };
}
function words(run: Pick<Run, "note">, ...found: readonly (string | null)[]): string {
  const said = found.filter((one) => one !== null).join(" · ");
  if (said !== "") return said;
  run.note("member words");
  return UNSAID;
}
const taskOf = (line: Line): Id<"task"> => idOf(parseId("task", line.need("row")), NO_ID);

/** A question 2.x has open, or its end. Its key holds characters no id has, so the id is the digest of the key and the round. */
function asking(line: Line, run: Pick<Run, "note">): Extract<SessionSays, { readonly kind: "open-question-asked" | "open-question-closed" }> | null {
  const question = idOf(parseId("open-question", digestOf(`${line.need("key")}\n${line.get("round") ?? "1"}`)), NO_ID);
  const reply = line.get("reply");
  if (reply !== null) return { kind: "open-question-closed", question, how: CAUSE_GONE.test(reply) ? "cause-gone" : "answered" };
  return line.get("sent") === null ? { kind: "open-question-asked", question, words: words(run, line.get("title"), line.get("prompt")) } : null;
}
/** The same of a run, whose record says why a question whose cause is gone was closed. */
function askingOfRun(line: Line, run: Pick<Run, "note">): RunSays | null {
  const said = asking(line, run);
  if (said === null) return null;
  return said.kind === "open-question-asked" ? { ...said, about: null } : { ...said, reason: said.how === "cause-gone" ? line.get("reply") : null, direction: null };
}
/** Where 2.x says that an instruction lives on. Null where it was taken back, or the line names no home. */
function homeOf(line: Line): Extract<RunSays, { readonly kind: "instruction-ended" }>["home"] {
  const ref = line.get("ref");
  switch (line.get("to")) {
    case "mechanism": return { is: "task", task: idOf(parseId("task", ref ?? ""), NO_ID) };
    case "requirement": return { is: "requirement", requirement: ref ?? lost("line that names no requirement") };
    case "carried": return { is: "carried", path: ref ?? lost("line that names no path") };
    case "file": return { is: "file" };
    default: return null;
  }
}
const letThrough = (line: Line): SessionSays => ({ kind: "action-let-through", action: actionNamed(line.need("act")), object: line.get("object") ?? "" });
const callIn = (line: Line): ToolCallId | null => {
  const use = line.get("use");
  return use === null ? null : idOf(parseId("tool-call", use), NO_ID);
};

function approval(line: Line, run: Run): void {
  const key = line.need("key");
  const direction = saidBy(line, run);
  const number = /^standing\.(\d+)$/.exec(key)?.[1];
  if (number !== undefined) return standing(line, run, number, direction);
  if (/^D\d+$/.test(key)) return run.say({ kind: "decision-ruled", decision: idOf(parseId("decision", key), NO_ID), ruling: words(run, line.get("said")), settled: null, direction });
  if (/^AC-/.test(key)) return lost("line approval of a criterion");
  if (key === "size-room") return run.say({ kind: "allowance-raised", allowance: "landing-size", to: numberIn(line, "n"), adds: null, direction });
  if (line.get("head") !== null) return lost("line approval at a commit");
  const sum = line.get("doc") ?? line.get("sum");
  const documents = sum === null ? [] : [run.approved.get(sum) ?? lost("line approval of a text that is gone")];
  run.say({ kind: "approval-given", of: key === "step3" ? "plan" : key, documents, commit: null, early: false, number: null, direction });
}
function standing(line: Line, run: Run, number: string, direction: AtPrompt): void {
  const permission = idOf(parseId("permission", `standing-${number}`), NO_ID);
  const ruling = idOf(parseId("ruling", `standing-${number}`), NO_ID);
  if (line.get("lifted") !== null) return endStanding(run, number, direction);
  const scope = line.need("scope");
  const act = /^act (.+?) on (.+)$/.exec(scope);
  const early = /^approval:([^,*]+)$/.exec(scope)?.[1];
  const kind = act !== null ? "standing-permission-given" : scope === "ruling" ? "standing-ruling-given" : "approval-given";
  run.so.standing.set(number, kind);
  if (act !== null) return run.say({ kind: "standing-permission-given", permission, action: actionNamed(act[1] ?? ""), object: act[2] ?? "", words: line.get("said"), direction });
  if (scope === "ruling") return run.say({ kind: "standing-ruling-given", ruling, words: words(run, line.get("said")), direction });
  run.say({ kind: "approval-given", of: early ?? lost("line that lacks a member"), documents: [], commit: null, early: true, number: idOf(parseId("early-approval", `standing-${number}`), NO_ID), direction });
}
function endStanding(run: Run, number: string, direction: AtPrompt): void {
  const given = run.so.standing.get(number);
  if (given === "standing-permission-given") run.say({ kind: "standing-permission-withdrawn", permission: idOf(parseId("permission", `standing-${number}`), NO_ID), direction });
  else if (given === "standing-ruling-given") run.say({ kind: "standing-ruling-withdrawn", ruling: idOf(parseId("ruling", `standing-${number}`), NO_ID), direction });
  else run.note("line approval lifted from nothing");
}
const numberIn = (line: Line, key: string): number => {
  const found = line.need(key).replaceAll(",", "");
  return /^\d+$/.test(found) ? Number(found) : lost("line that lacks a member");
};

function finding(line: Line, run: Run): void {
  const [, path = "", number = ""] = /^(.+)#(\d+)$/.exec(line.need("ref")) ?? lost("line that lacks a member");
  const review = run.file(path).digest;
  const cause = Number(number);
  run.note("member cause of a finding");
  const severity = line.get("severity");
  if (severity !== null) run.say({ kind: "finding-recorded", review, finding: cause, cause, severity, reach: line.need("reach"), title: words(run, line.get("title")) });
  const to = line.get("to");
  const resolution = to === null ? null : /^(?:fix|fixed|carried)$/.test(to) ? "fix" : /^defer/.test(to) ? "defer" : /^refute/.test(to) ? "refute" : null;
  if (resolution === null) return;
  const byPerson = line.get("by") === null || byOrchestrator(line) || line.get("by") === "landing" ? null : saidBy(line, run);
  run.say({ kind: "cause-resolved", review, cause, resolution, reason: words(run, line.get("why") ?? line.get("words")), task: line.get("row") === null ? null : taskOf(line), direction: byPerson });
}

function proof(line: Line, run: Run): void {
  const kind = line.get("kind");
  const at = line.get("evidence");
  const file = at === null ? null : run.file(at);
  const evidence = (name: string, value: string): void => {
    run.note("member step of evidence");
    run.say({ kind: "evidence-recorded", step: run.so.step, name, value, failed: [], commit: line.get("head") === null ? null : commitOf(line.get("head")), file: file?.path ?? null });
  };
  if (kind === "review") {
    const page = file ?? lost("line that lacks a member");
    return run.say({
      kind: "review-recorded", question: line.need("question"), commit: commitOf(line.get("head")), reviewer: run.agent(line.get("reader"))?.agent ?? null, file: page.path, digest: page.digest, result: line.need("result"),
    });
  }
  if (kind === "walk") {
    run.note("member criteria of a walk");
    return run.say({ kind: "walk-recorded", criteria: [], environments: [], commit: commitOf(line.get("head")), passed: true, file: file?.path ?? lost("line that lacks a member") });
  }
  if (kind === "verdict" || (line.get("auditor") ?? "CONFIRMED") !== "CONFIRMED") return lost("line proof by an auditor");
  if (kind === null || kind === "criterion") return evidence("criterion", line.need("ac"));
  evidence(STAGES[kind] ?? lost("line proof of another kind"), kind === "inherited" ? line.need("suite") : (line.get("rc") ?? "0") === "0" ? "passed" : "failed");
}

function ruling(line: Line, run: Run): void {
  if (line.get("writer") === null) return lost("line ruling on a cause");
  const instruction = idOf(parseId("instruction", line.need("id")), NO_ID);
  const text = line.get("text");
  if (text !== null) return run.say({ kind: "instruction-given", instruction, words: text, task: line.get("row") === null ? null : taskOf(line), agent: null, own: null, direction: null });
  if (line.get("shown") === null) return run.note("line ruling pushed");
  run.say({ kind: "instruction-shown", instruction, agent: run.agent(line.get("writer"))?.agent ?? lost("line that names an agent of no list") });
}

function cancel(line: Line, run: Run): void {
  const of = line.get("of");
  const key = line.get("key") ?? "";
  const number = /^standing\.(\d+)$/.exec(key)?.[1];
  if (of === "abandon") return run.say({ kind: "run-opened-again" });
  if (of === "dispatch") {
    run.note("line cancel of a start");
    return run.takeBack(taskOf(line));
  }
  if (of === "override") return run.say({ kind: "setting-withdrawn", setting: line.need("setting"), direction: saidBy(line, run) });
  if (of !== "approval" || /^(?:D\d+|AC-.*|size-room)$/.test(key)) return lost("line cancel of another record");
  if (number !== undefined) return endStanding(run, number, saidBy(line, run));
  run.say({ kind: "approval-withdrawn", of: key === "step3" ? "plan" : key, early: false, direction: saidBy(line, run) });
}

/** The fields of each step's own, by what each shows of it. Another step's are nothing there, and so is an empty one. */
const SHOWN_AT: Readonly<Record<number, Readonly<Record<string, string>>>> = {
  8: { cleanup: "cleanup", "tmp-wiped": "temporary-files-removed", "tasks-completed": "tasks-done" },
  9: { delivered: "delivered", archived: "archived", deployed: "deployed", verified: "verified", monitored: "monitored" },
};

/** What a line of each kind is in the new record. A kind that stands neither here nor in the list is unknown. */
const SAYS: Readonly<Record<string, (line: Line, run: Run) => void>> = {
  step: (line, run) => {
    const n = line.need("n");
    if (!/^\d$/.test(n)) return lost("line step with no number");
    run.so.step = Number(n);
    run.say({ kind: "step-taken", step: run.so.step });
    const delivered = line.get("delivered");
    for (const [field, name] of Object.entries(SHOWN_AT[run.so.step] ?? {})) {
      const value = line.get(field);
      if (value !== null && !(name === "delivered" && value === "no")) run.say({ kind: "evidence-recorded", step: run.so.step, name, value, failed: [], commit: null, file: null });
    }
    // 2.x takes its last step for the delivery unless the line says that there was none, and a run that is not delivered is open.
    if (run.so.step === 9 && delivered !== "no") run.say({ kind: "run-closed", how: "finished", reason: delivered });
  },
  abandon: (line, run) => run.say({ kind: "run-closed", how: "abandoned", reason: line.get("why") }),
  bind: (line, run) => run.say({ kind: "orchestrator-named", session: idOf(parseId("session", line.need("session")), NO_ID), direction: { how: "typed-command", said: words(run, line.get("by")) } }),
  ask: (line, run) => {
    run.say(askingOfRun(line, run) ?? { kind: "notification-sent", about: line.need("key"), failure: null });
  },
  asked: (line, run) => run.saySession(letThrough(line)),
  approval,
  cancel,
  finding,
  proof,
  ruling,
  decision: (line, run) => {
    const decision = idOf(parseId("decision", line.need("d")), NO_ID);
    if (line.get("verb") === "ruled") return run.say({ kind: "decision-ruled", decision, ruling: words(run, line.get("said")), settled: null, direction: byOrchestrator(line) ? null : saidBy(line, run) });
    const options = [1, 2, 3, 4, 5, 6, 7, 8, 9].map((n) => line.get(`opt${String(n)}`)).filter((one) => one !== null);
    run.say({ kind: "decision-put", decision, question: words(run, line.get("title")), options, recommended: line.get("rec"), whole: null });
  },
  waiver: (line, run) => run.say({ kind: "waiver-given", of: line.get("ac") ?? line.get("question") ?? line.need("ground"), commit: commitOf(line.get("head")), reason: words(run, line.get("why") ?? line.get("said")), direction: saidBy(line, run) }),
  order: (line, run) => run.say(line.get("act") === "lifted" ? { kind: "halt-ended", direction: saidBy(line, run) } : { kind: "halt-given", words: words(run, line.get("said")), direction: saidBy(line, run) }),
  instruct: (line, run) => {
    const instruction = idOf(parseId("instruction", line.need("id")), NO_ID);
    const home = homeOf(line);
    // 2.x says who ended it only where the principal can have: it was lifted, or filed in their own file.
    const byPerson = (line.get("act") === "lifted" || home?.is === "file") && !byOrchestrator(line);
    if (line.get("act") !== "given") return run.say({ kind: "instruction-ended", instruction, how: line.get("act") === "lifted" ? "withdrawn" : "settled", home, direction: byPerson ? saidBy(line, run) : null });
    run.say({ kind: "instruction-given", instruction, words: words(run, line.get("said")), task: null, agent: null, own: null, direction: byOrchestrator(line) ? null : saidBy(line, run) });
  },
  override: (line, run) => {
    if (!Object.hasOwn(headSettings, line.need("setting"))) return lost("line override of a setting that is gone");
    run.say({ kind: "setting-chosen", setting: line.need("setting"), value: words(run, line.get("value")), direction: saidBy(line, run) });
  },
  raise: (line, run) => {
    const allowance = line.need("allowance");
    const named = allowanceNamed(allowance);
    if (!ALLOWANCES.some((one) => one === named)) return run.note("line raise of a limit that is gone");
    run.say({ kind: "allowance-raised", allowance: named, to: numberIn(line, "to"), adds: line.get("adds") === null ? null : numberIn(line, "adds"), direction: saidBy(line, run) });
  },
  hand: (line, run) => {
    const what = line.get("what") ?? "";
    if (what === "bypass") return run.say({ kind: "manual-action", action: words(run, line.get("act")), reason: words(run, line.get("why")), direction: null });
    if (what === "commit-unjudged") return run.say({ kind: "commit-not-admitted", commit: commitOf(line.get("commit")) });
    if (what === "extend") {
      const { call } = run.agent(line.get("name")) ?? lost("line that names an agent of no list");
      return run.saySession({ kind: "agent-time-extended", agentCall: call, minutes: null, reason: words(run, line.get("why")) });
    }
    run.note(["lift", "amend", "hold", "stop-run", "turn-end-unjudged", "copy"].includes(what) ? `line hand ${what}` : "line hand of another kind");
  },
  tree: (line, run) => {
    if (line.get("path") === null) return run.note("line tree removed");
    run.owns(taskOf(line));
  },
  dispatch: (line, run) => {
    const task = taskOf(line);
    const agentName = line.get("name");
    if (agentName !== null) run.startsFor(agentName, task);
    run.say({ kind: "task-started", task, worktree: run.so.trees.get(task) ?? null });
  },
  drop: (line, run) => run.say({ kind: "task-dropped", task: taskOf(line), reason: words(run, line.get("why")), direction: line.get("by") === null || byOrchestrator(line) ? null : saidBy(line, run) }),
  ready: (line, run) => run.say({ kind: "task-ready", task: taskOf(line), commit: commitOf(line.get("commit")) }),
  candidate: (line, run) => run.say({ kind: "landing-prepared", task: taskOf(line), commit: commitOf(line.get("commit")), base: commitOf(line.get("base")), how: wayOf(line, run) }),
  published: (line, run) => {
    if (line.get("part") !== null) return run.note("line published part");
    run.say({ kind: "landed", task: taskOf(line), commit: line.get("commit") === null ? noCommit(run, "member commit of a landing") : commitOf(line.get("commit")), how: wayOf(line, run) });
  },
  returned: (line, run) => run.say({ kind: "landing-returned", task: taskOf(line), reason: words(run, line.get("why"), line.get("detail")), direction: null }),
  opinion: (line, run) => {
    const opinion = idOf(parseId("opinion", line.need("id")), NO_ID);
    const answer = line.get("answer");
    run.say({ kind: "opinion-asked", opinion, question: words(run, line.get("form")), documents: [] });
    run.say({ kind: "opinion-given", opinion, result: answer === "pass" ? "agrees" : answer === "object" ? "objects" : "no-answer", reason: null, file: null });
  },
};

// ---- the converter

/** Makes the converter of one recording. It keeps what it has read of the folders, which the calls of a test file share. */
export function converter(read: ReadContent): (call: RecordedCall) => Conversion {
  const rows = listed();
  const costs = new Map(rows.map((row) => [row.what, row.costs]));
  const order = new Map(rows.map(({ what }, at) => [what, at]));
  const patterns = rows.filter(({ what }) => what.startsWith("file ")).map(({ what }) => ({ what, name: what.slice("file ".length) })).toSorted((a, b) => b.name.length - a.name.length);
  const fileRow = (name: string): string | null => patterns.find(({ name: pattern }) => new RegExp(`^${pattern.split("*").map((part) => part.replace(/[.]/g, "\\.")).join(".*")}$`).test(name))?.what ?? null;
  const foldersOf = folders(read);
  const registered = registrations();
  const jobs = jobList();

  return (call) => {
    const met = new Set<string>();
    const strange: string[] = [];
    const note = (what: string): void => {
      if (!costs.has(what) && !what.startsWith("line ")) throw new Error(`${what} is no row of ${LIST}`);
      met.add(costs.has(what) ? what : "line of an unknown kind");
    };
    const leave = (name: string): void => {
      const row = fileRow(name);
      if (row === null) strange.push(name);
      else note(row);
    };
    /** Carries one fact, and notes why where it cannot be. */
    const each = (carry: () => void): void => {
      try {
        carry();
      } catch (error) {
        if (!(error instanceof Lost)) throw error;
        note(error.what);
      }
    };
    const inOrder = (cost: (one: string) => boolean): readonly string[] => [...met].filter((what) => cost(costs.get(what) ?? "")).toSorted((a, b) => (order.get(a) ?? 0) - (order.get(b) ?? 0));
    const answer = (): { readonly why: readonly string[]; readonly noted: readonly string[]; readonly strange: readonly string[] } => ({ why: inOrder((cost) => cost === "call"), noted: inOrder((cost) => cost !== "call"), strange });
    const refuse = (what: string): Conversion => {
      note(what);
      return { carried: false, ...answer() };
    };

    // The event.
    if (registered.script([call.door]).length === 0) return refuse("call of a command or a script");
    const places = registered.script([call.door, ...call.args]);
    if (places.length === 0) return refuse("call that asks the script itself");
    const given = call.stdin.id === undefined ? undefined : parsed(Buffer.from(read(call.stdin.id)).toString());
    if (!isObject(given)) return refuse("call with an input that is no event");
    const folder = foldersOf(call.before);
    const reported = completed(given, { call, places, folder, note });
    const parsedCommand = readCommand({ raw: String(isObject(reported["tool_input"]) ? reported["tool_input"]["command"] ?? "" : "") });
    const commands = everyCommand(parsedCommand);
    const starts = commands.some((one) => jobs.scripts.has(programOf(one)));
    const rewritten = starts ? asTool(reported, onlyScript(parsedCommand), jobs, note) : reported;
    if (rewritten === null) return refuse("call that starts a command of 2.x");
    const sent = rewritten;
    const kind = String(sent["hook_event_name"]);
    const matched = isEventKind(kind) ? EVENTS[kind].matched : null;
    const events = isEventKind(kind) ? registered.hears(kind, matched === null ? null : String(sent[matched] ?? "")) : [];
    if (events.length === 0) return refuse("call that no listed event hears");
    const session = parseId("session", String(sent["session_id"] ?? ""));
    if (!session.ok) return refuse("call with no session");
    if (events.some((name) => !readEvent(name, handedOver(name, sent)).ok)) return refuse("call with a field that is damaged");
    const input = isObject(sent["tool_input"]) ? sent["tool_input"] : {};
    if ((call.env["BIONIC_DEADLINE_S"] ?? "") !== "") note("call with a time limit of its own");
    if (commands.some(({ assignments }) => assignments.some(({ name }) => name === "BIONIC_RULING"))) note("call that cites a permission by its number");
    if (/^<!-- brief: rendered/.test(String(input["prompt"] ?? ""))) note("call that starts an agent with a page of 2.x");

    // The state.
    const claudeHome = call.env["BIONIC_CLAUDE_HOME"] ?? call.env["CLAUDE_CONFIG_DIR"] ?? join(call.env["HOME"] ?? "/", ".claude");
    const place = placeOf(folder, String(sent["cwd"]));
    const changes = [
      ...(place === null ? [] : projectState({ folder, place, session: session.value, note, each, leave })),
      ...homeState(claudeHome, { folder, note, each, leave }),
    ];
    const found = answer();
    if (found.why.length > 0) return { carried: false, ...found };
    return { carried: true, sent, events, project: place?.project ?? String(sent["cwd"]), claudeHome, changes, noted: found.noted, strange };
  };
}

/** The event of the tool that does the job now, where a shell command was asked about that only started a script of 2.x. Null where there is none. */
function asTool(reported: Members, started: ReturnType<typeof onlyScript>, jobs: Jobs, note: (what: string) => void): Members | null {
  // After the call the event holds what the script printed, which is no answer of a tool.
  if (started === null || !["PreToolUse", "PermissionRequest"].includes(String(reported["hook_event_name"]))) return null;
  const call = toolCall(jobs, started.script, started.words);
  if (call === null) return null;
  note("member tool that does the job");
  return { ...reported, tool_name: `${OWN_TOOL}${call.tool}`, tool_input: call.given };
}

/** The event as Claude Code sends it, where the shell's test left out a field that the script does without. */
function completed(given: Members, { call, places, folder, note }: { readonly call: RecordedCall; readonly places: readonly Registered[]; readonly folder: Folder; readonly note: (what: string) => void }): Members {
  const stand = (field: string, value: unknown, what: string): Members => {
    if (given[field] !== undefined) return {};
    note(what);
    return { [field]: value };
  };
  // The shell took the project of a written file from its path, whatever folder it was started in.
  const input = given["tool_input"];
  const written = isObject(input) && isText(input["file_path"]) ? placeOf(folder, dirname(input["file_path"]))?.project : undefined;
  const [first] = places;
  const event = given["hook_event_name"] ?? first?.event;
  const matcher = places.find((one) => one.event === event)?.matcher ?? null;
  const ofTool = typeof event === "string" && isEventKind(event) && EVENTS[event].matched === "tool_name";
  return {
    ...given,
    ...stand("hook_event_name", first?.event, "member event name"),
    ...(ofTool && matcher !== null && /^\w+$/.test(matcher) ? stand("tool_name", matcher, "member tool name") : {}),
    ...stand("cwd", written ?? call.cwd, "member working folder"),
    ...(ofTool && event !== "PermissionRequest" ? stand("tool_use_id", `recorded-${call.test.replace(/[^\w-]/g, "-")}-${String(call.n)}`, "member tool call") : {}),
    ...(typeof event === "string" && isEventKind(event) && EVENTS[event].tellsMode ? stand("permission_mode", "default", "member permission mode") : {}),
    ...(event === "Stop" || event === "SubagentStop" ? stand("stop_hook_active", false, "member turn held before") : {}),
  };
}

// ---- what is kept in the project and in Claude's home

/** What every part of the state is carried with. */
interface Carry {
  readonly folder: Folder;
  readonly note: (what: string) => void;
  readonly each: (carry: () => void) => void;
  /** Notes the list's row for a kept file that is not carried. One of no kind 2.x has is the test's own. */
  readonly leave: (name: string) => void;
}
interface Project extends Carry {
  readonly place: Place;
  /** The session the recorded call is of. */
  readonly session: SessionId;
  readonly changes: Change[];
  readonly sayIn: (session: SessionId, at: Timestamp, call: ToolCallId | null, entry: SessionSays) => void;
}

/** No process of 2.x is known, so an entry names the one number no process has. */
const claimed = (at: Timestamp, session: SessionId): Pick<RunEntry, "at" | "core" | "session"> => ({ at, core: { pid: 0, startedAt: at }, session });
const headOf = (at: Timestamp, session: SessionId, call: ToolCallId | null): Pick<RunEntry, "at" | "core" | "session" | "call" | "override"> => ({ ...claimed(at, session), call, override: null });

/** What stands in one folder 2.x keeps its own in: each file with what its name holds where the name fits, and each other one left. */
function kept(carry: Carry, path: string, label: string, kinds: readonly (readonly [RegExp, (entry: Entry, named: string) => void])[]): void {
  for (const entry of carry.folder.list(path)) {
    const name = entry.kind === "d" ? `${entry.name}/` : entry.name;
    const [form, take] = kinds.find(([one]) => one.test(name)) ?? [];
    if (form === undefined || take === undefined) carry.leave(`${label}${name}`);
    else if (entry.kind !== "f") carry.note("file state that is no plain file");
    else carry.each(() => { take(entry, form.exec(name)?.[1] ?? ""); });
  }
}

interface RosterRow {
  readonly session: SessionId;
  readonly line: Line;
  readonly name: string;
}
/** An agent of the project's lists: by its name in one session, with every row of it there that stands for an agent that runs or ran. */
interface ListedAgent extends Agent {
  readonly session: SessionId;
  readonly rows: readonly Line[];
  /** The session that started it, where this one took it over from there. */
  readonly from: SessionId | null;
}
/** The states of a row in which 2.x counts an agent as started. */
const STARTED = ["intended", "confirmed", "identified"];
function agentsOf(rows: readonly RosterRow[], note: (what: string) => void): readonly ListedAgent[] {
  const groups = [...Map.groupBy(rows.filter(({ line }) => STARTED.includes(line.get("status") ?? "")), ({ session, name }) => `${session} ${name}`).values()];
  if (groups.flat().length < rows.length) note("file state of an agent that was not started");
  const taken = new Set<string>();
  return groups.flatMap((group): readonly ListedAgent[] => {
    const [first] = group;
    if (first === undefined) return [];
    const { session, name } = first;
    const rows = group.map(({ line }) => line);
    const kept = parseId("tool-call", rows.find((line) => line.get("tool_use_id") !== null)?.get("tool_use_id") ?? "");
    // The tests of 2.x give several agents one call. An entry of the new program is known by it, so each further agent needs one of its own.
    const own = kept.ok && !taken.has(kept.value) ? kept.value : null;
    const call = own ?? idOf(parseId("tool-call", `${NOT_KEPT}-${digestOf(`${session} ${name}`)}`), NO_ID);
    taken.add(call);
    const agent = parseId("agent", rows.findLast((line) => line.get("agent_id") !== null)?.get("agent_id") ?? "");
    return [{ call, name, agent: agent.ok ? agent.value : null, session, rows, from: null }];
  }).map((one, _, all) => {
    // An agent taken over has its entry where it was started.
    const left = one.rows.at(-1)?.get("adopted_from") ?? null;
    const started = left === null ? undefined : all.find(({ session, name }) => session === left && name === one.name);
    return started === undefined ? one : { ...one, call: started.call, from: started.session };
  });
}

/** A run of 2.x in the project: its plan, its record folder, and its log where there is one. */
interface KeptRun {
  readonly plan: string;
  readonly record: string;
  readonly log: Entry | null;
  readonly at: number;
}
/** A session the rules hold in, and the plan it is bound to. */
interface Bound {
  readonly session: SessionId;
  readonly at: Timestamp;
  readonly plan: string | null;
}
const nameOfPlan = (plan: string): string => (basename(plan) === "epic.plan.md" ? basename(dirname(plan)) : basename(plan).replace(/\.plan\.md$/, ""));

function projectState(given: Omit<Project, "changes" | "sayIn">): readonly Change[] {
  const { folder, place, session: caller, note, each } = given;
  const changes: Change[] = [];
  const said: { readonly at: Timestamp; readonly change: Change }[] = [];
  const project: Project = {
    ...given, changes,
    sayIn: (session, at, call, entry) => { said.push({ at, change: addEntry(sessionRecord, { session }, { ...headOf(at, session, call), entry }) }); },
  };
  const { sayIn } = project;
  const documents = join(place.project, ".bionic/docs");
  const runs = new Map<string, KeptRun>();
  const addRun = (run: KeptRun): void => { if (!runs.has(basename(run.record))) runs.set(basename(run.record), run); };

  // The git directory: the logs, the sessions' plans, and the texts as they were approved.
  const approved = new Map<string, Digest>();
  const bindings = new Map<SessionId, { readonly plan: string; readonly at: Timestamp }>();
  if (place.git !== null) {
    const seal = join(place.git, EARLIER_PLACES.gitFolder[0]);
    kept(project, seal, EARLIER_PLACES.gitFolder[0], [
      [/^(.+)\.log$/, (log, name) => {
        const copy = folder.find(join(seal, `${name}.copy`));
        const says = new Map(linesOf(copy === null ? "" : folder.text(copy)).map((line) => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)]));
        const plan = says.get("plan");
        if (plan === undefined) return lost("file log of a plan that is not named");
        addRun({ plan, record: dirname(says.get("log") ?? join(documents, "record", nameOfPlan(plan), "run.log")), log, at: log.at });
      }],
      [/\.approved(?:\.\d+-\d+)?$/, (entry) => {
        const bytes = folder.bytes(entry);
        approved.set(checksum(bytes), digestOf(bytes));
        changes.push(keepCopy(documentCopy, bytes));
      }],
      [/\.binding$/, (entry) => {
        const text = folder.text(entry);
        const session = /^session=(.*)$/m.exec(text)?.[1];
        const plan = /^plan=(.*)$/m.exec(text)?.[1];
        if (session === undefined || plan === undefined) return lost("file state in another form");
        bindings.set(idOf(parseId("session", session), NO_ID), { plan, at: secondOf(entry.at) });
      }],
      [/\.screen$/, (entry) => {
        const at = secondOf(entry.at);
        changes.push(addEntry(consents, {}, {
          ...headOf(at, caller, null), consent: idOf(parseId("consent", digestOf(folder.bytes(entry))), NO_ID), action: "permission-screen off", object: place.project, direction: saidBy(lineOf(""), { note }),
        }));
      }],
    ]);
    for (const tree of folder.list(join(place.git, "worktrees"))) {
      for (const { name } of folder.list(join(place.git, "worktrees", tree.name))) if (EARLIER_PLACES.worktreeGitFolder.some((one) => name.startsWith(one))) given.leave(name);
    }
  }
  if (folder.find(join(place.project, EARLIER_PLACES.project[1])) !== null) given.leave(EARLIER_PLACES.project[1]);
  const plans = folder.files(join(documents, "plans")).filter(({ name }) => name.endsWith(".plan.md")).map(({ path }) => join(documents, "plans", path));
  for (const { name } of folder.list(join(documents, "record"))) {
    const record = join(documents, "record", name);
    const log = folder.find(join(record, "run.log"));
    const plan = plans.find((one) => nameOfPlan(one) === name);
    if (log?.kind === "f" && plan !== undefined) addRun({ plan, record, log, at: log.at });
  }

  // The project's state folder.
  const bound: Bound[] = [];
  const rows: RosterRow[] = [];
  const later: (() => void)[] = [];
  const ofSession = (take: (session: SessionId, entry: Entry, lines: readonly string[]) => void) => (entry: Entry, name: string): void => {
    take(idOf(parseId("session", name), NO_ID), entry, linesOf(folder.text(entry)));
  };
  const eachLine = (take: (session: SessionId, line: Line) => void) => ofSession((session, _entry, lines) => {
    for (const line of lines) later.push(() => { take(session, lineOf(line)); });
  });
  const agents = (): readonly ListedAgent[] => listedAgents;
  const trees: OfRuns["trees"] = new Map();
  kept(project, join(place.project, EARLIER_PLACES.project[0]), "tmp/", [
    [/^engaged-([\w-]+)\.state$/, ofSession((session, entry, lines) => {
      const text = lines.join("\n");
      const began = parseTimestamp(/^engaged_at=(.*)$/m.exec(text)?.[1] ?? "");
      const plan = (bindings.get(session)?.plan ?? /^plan=(.*)$/m.exec(text)?.[1] ?? "").trim();
      bound.push({ session, at: began.ok ? began.value : secondOf(entry.at), plan: plan.startsWith("/") ? plan : null });
    })],
    [/^roster-([\w-]+)\.state$/, ofSession((session, _entry, lines) => {
      for (const line of lines.map(lineOf)) {
        if (line.form === "roster-state/v1") rows.push({ session, line, name: line.get("name") ?? "" });
        else if (line.form === "start-claim/v1") later.push(() => { joins(line, agents(), project); });
        else note(["landing-swept/v1", "turn-end/v1"].includes(line.form) ? "file state of an agent's ended turn" : "file state in another form");
      }
    })],
    [/^sweeper-([\w-]+)\.state$/, eachLine((session, line) => { closes(session, line, agents(), project); })],
    [/^stop-orders-([\w-]+)\.state$/, eachLine((session, line) => { stops(session, line, agents(), project); })],
    [/^workspaces-([\w-]+)\.state$/, eachLine((session, line) => {
      const path = line.need("path");
      const worktree = idOf(parseId("worktree", basename(path)), NO_ID);
      const name = line.get("name");
      const plan = [line.get("plan"), bound.find((one) => one.session === session)?.plan ?? null].find((one) => one !== null && one !== "none");
      if (plan === undefined || plan === null) return lost("file state of a worktree of no run");
      if (plan !== line.get("plan")) note("member run of a worktree");
      const [task] = [...trees.values()].filter((one) => one.worktree === worktree);
      if (name !== null) trees.set(name, { worktree, task: task?.task ?? null });
      if (task !== undefined) return;
      changes.push(addEntry(worktreeOwner, { worktree }, {
        ...headOf(timeOf(line), session, null), run: idOf(parseId("run", nameOfPlan(plan)), NO_ID), task: null, agentName: name, path, ...madeFrom(line, note),
      }));
    })],
    [/^preflight-([\w-]+)\.state$/, ofSession((session, _entry, lines) => { sayIn(session, ...probed(lines, note)); })],
    [/^admit-([\w-]+)\.state$/, ofSession((session, entry, lines) => {
      for (const one of lines) sayIn(session, secondOf(entry.at), idOf(parseId("tool-call", one), NO_ID), { kind: "action-let-through", action: "commit", object: "" });
    })],
    [/^wall-late-([\w-]+)\.state$/, ofSession((session, entry, lines) => {
      const times = Number(/^n=(\d+)$/.exec(lines[0] ?? "")?.[1] ?? lost("file state in another form"));
      note("member event that was answered late");
      for (let time = 0; time < times; time++) sayIn(session, secondOf(entry.at), null, { kind: "answer-was-late", event: "before-shell-command" });
    })],
    [/^owed-([\w-]+)\.state$/, eachLine((session, line) => {
      const question = line.get("ev") === "ask" ? asking(line, { note }) : null;
      if (question !== null) return sayIn(session, timeOf(line), null, question);
      if (line.get("ev") !== "asked") return lost("file state in another form");
      sayIn(session, timeOf(line), callIn(line), letThrough(line));
    })],
  ]);
  // A session 2.x held to a run stayed judged by it with no file that says it is active.
  for (const [session, { plan, at }] of bindings) if (plan.startsWith("/") && !bound.some((one) => one.session === session)) bound.push({ session, at, plan });
  const listedAgents = agentsOf(rows, note);

  // The runs, each from its log, and then the sessions that direct them. The caller's comes last, so that it directs the run it is bound to.
  for (const { plan, at } of bound) if (plan !== null) addRun({ plan, record: join(documents, "record", nameOfPlan(plan)), log: null, at: folder.find(plan)?.at ?? secondsOf(at) });
  const directs = new Map<string, SessionId>();
  for (const [name, run] of runs) each(() => { carryRun(name, run, { project, agents: listedAgents, approved, trees, directs }); });
  for (const { session, at, plan } of bound.toSorted((a, b) => Number(a.session === caller) - Number(b.session === caller))) {
    each(() => {
      sayIn(session, at, null, { kind: "session-activated", page: "canonical-sdlc" });
      if (plan === null) return;
      const name = nameOfPlan(plan);
      const run = idOf(parseId("run", name), NO_ID);
      sayIn(session, at, null, { kind: "session-plan-set", plan, run });
      if (directs.get(name) === session) return;
      if (directs.has(name)) note("member the one orchestrator");
      directs.set(name, session);
      changes.push(addEntry(runRecord, { run }, { ...headOf(at, session, null), entry: { kind: "orchestrator-named", session, direction: { how: "typed-command", said: words({ note }) } } }));
    });
  }
  for (const carry of later) each(carry);
  for (const agent of listedAgents) each(() => { carryAgent(agent, trees, project); });
  const order = said.toSorted((one, other) => byBytes(one.at, other.at)).map(({ change }) => change);
  if (changes.length + order.length > 0) note("member who wrote it");
  return [...changes, ...order];
}

/** The branch and the commit a worktree was made from, which decide nothing about the worktree that stands. */
function madeFrom(line: Line, note: (what: string) => void): { readonly branch: string; readonly base: Id<"commit"> } {
  const branch = line.get("branch");
  const base = parseId("commit", line.get("base") ?? "");
  if (branch === null) note("member branch of a worktree");
  return { branch: branch ?? NOT_KEPT, base: base.ok ? base.value : noCommit({ note }, "member commit a worktree was made from") };
}

interface OfRuns {
  readonly project: Project;
  readonly agents: readonly ListedAgent[];
  readonly approved: ReadonlyMap<string, Digest>;
  /** The worktree and the task an agent's name stands for. */
  readonly trees: Map<string, { readonly worktree: WorktreeId | null; readonly task: Id<"task"> | null }>;
  /** The session each run was last directed from. */
  readonly directs: Map<string, SessionId>;
}
function carryRun(name: string, { plan, record, log, at }: KeptRun, { project, agents, approved, trees, directs }: OfRuns): void {
  const { folder, place, session: caller, note, each, changes, sayIn } = project;
  const run = idOf(parseId("run", name), NO_ID);
  const lines = log === null ? [] : linesOf(folder.text(log)).map(lineOf);
  const first = parseTimestamp(lines[0]?.get("at") ?? "");
  note("member version of bionic");
  changes.push(claimName(runBegun, { run }, { ...claimed(first.ok ? first.value : secondOf(at), caller), bionic: "2.x", plan, project: place.project, recordFolder: record, beginsAgain: false }));
  const so: Run["so"] = { step: 0, standing: new Map(), trees: new Map() };
  const starts: { readonly task: string; readonly change: Change }[] = [];
  const taskOfAgent = new Map<string, Id<"task">>();
  for (const line of lines) {
    each(() => {
      const kind = line.get("ev") ?? "";
      if (line.form !== "run/v1" || kind === "") return lost("line that is not in the form of the log");
      const says = Object.hasOwn(SAYS, kind) ? SAYS[kind] : undefined;
      if (says === undefined) return lost(`line ${kind}`);
      // 2.x reads its log in the order of the lines, and asks few of them for their time.
      const time = parseTimestamp(line.get("at") ?? "");
      if (!time.ok) note("member time of a line");
      const when = time.ok ? time.value : secondOf(at);
      const by = parseId("session", line.get("session") ?? "");
      const head = headOf(when, by.ok ? by.value : caller, callIn(line));
      says(line, {
        note, so, approved,
        agent: (one) => agents.findLast((agent) => agent.name === one) ?? null,
        file: (path) => {
          const whole = path.startsWith("/") ? path : join(place.project, path.startsWith(".bionic/") ? path : join(".bionic/docs", path));
          const file = folder.find(whole);
          if (file?.kind === "f") return { path: whole, digest: digestOf(folder.bytes(file)) };
          note("member digest of a page that is gone");
          return { path: whole, digest: digestOf(whole) };
        },
        say: (entry) => {
          if (entry.kind === "orchestrator-named") directs.set(name, entry.session);
          const change = addEntry(runRecord, { run }, { ...head, entry });
          if (entry.kind === "task-started") starts.push({ task: entry.task, change });
          changes.push(change);
        },
        takeBack: (task) => {
          const last = starts.findLastIndex((one) => one.task === task);
          const [taken] = last === -1 ? [] : starts.splice(last, 1);
          if (taken !== undefined) changes.splice(changes.indexOf(taken.change), 1);
        },
        saySession: (entry) => { sayIn(("agentCall" in entry ? agents.find(({ call }) => call === entry.agentCall)?.session : null) ?? caller, when, callIn(line), entry); },
        owns: (task) => {
          const path = line.need("path");
          const whole = path.startsWith("/") ? path : join(place.project, path);
          const worktree = idOf(parseId("worktree", basename(whole)), NO_ID);
          const agentName = line.get("by");
          so.trees.set(task, worktree);
          if (agentName !== null) taskOfAgent.set(agentName, task);
          changes.push(addEntry(worktreeOwner, { worktree }, { ...head, run, task, agentName, path: whole, ...madeFrom(line, note) }));
        },
        startsFor: (agentName, task) => { taskOfAgent.set(agentName, task); },
      });
    });
  }
  // A task's worktree may be written down after the start of its agent.
  for (const [agentName, task] of taskOfAgent) trees.set(agentName, { worktree: so.trees.get(task) ?? null, task });
}

function carryAgent(agent: ListedAgent, trees: OfRuns["trees"], { changes, sayIn, note }: Project): void {
  const { call, name, session, rows } = agent;
  const [first] = rows;
  const last = rows.at(-1);
  if (first === undefined || last === undefined) return;
  const at = timeOf(first, "launched_at");
  const plan = last.get("plan");
  if (agent.from !== null) return sayIn(session, at, null, { kind: "agent-adopted", agentCall: call, from: agent.from, reason: null });
  if (call.startsWith(NOT_KEPT)) note("member call that started an agent");
  note("member brief of an agent");
  sayIn(session, at, call, {
    kind: "agent-started", agentCall: call, name: name === "" ? null : name, role: last.get("subagent_type"), run: plan === null || plan === "none" ? null : idOf(parseId("run", nameOfPlan(plan)), NO_ID),
    task: trees.get(name)?.task ?? null, worktree: trees.get(name)?.worktree ?? null, brief: null,
  });
  if (agent.agent !== null) changes.push(claimName(agentJoin, { "tool-call": call }, { ...claimed(at, session), agent: agent.agent }));
  for (const again of new Set(rows.flatMap((line) => line.get("restarted_at") ?? []))) {
    const time = parseTimestamp(again);
    if (time.ok) sayIn(session, time.value, null, { kind: "agent-entry-opened-again", agentCall: call });
  }
  const files = (last.get("files") ?? "").split(",").filter((one) => one !== "");
  if (files.length > 0) sayIn(session, at, call, { kind: "agent-files-added", agentCall: call, files, reason: words({ note }, last.get("amended")) });
}

/** Two starts at once could join one entry, so 2.x has the first line that claims it hold. */
function joins(line: Line, agents: readonly ListedAgent[], { changes }: Project): void {
  const [agent] = agents.filter(({ call }) => call === line.get("launch"));
  // One whose row names the agent is joined from there.
  if (agent?.agent !== null || changes.some((one) => one.change === "claim-name" && one.ids["tool-call"] === agent.call)) return;
  changes.push(claimName(agentJoin, { "tool-call": agent.call }, { ...claimed(timeOf(line), agent.session), agent: idOf(parseId("agent", line.need("claimed_by")), NO_ID) }));
}

/** 2.x takes an entry for closed by a line that is later than the start, and by no other. */
function closes(session: SessionId, line: Line, agents: readonly ListedAgent[], { sayIn, note }: Project): void {
  if (line.form !== "sweeper-ledger/v1" || line.get("event") !== "ack") return lost("file state in another form");
  const at = timeOf(line);
  const agent = agents.findLast((one) => one.name === line.get("name") && one.session === session);
  if (agent === undefined || at <= (agent.rows[0]?.get("launched_at") ?? "")) return note("file state that closes no agent");
  sayIn(session, at, null, { kind: "agent-entry-closed", agentCall: agent.call, how: "closed" });
}

function stops(session: SessionId, line: Line, agents: readonly ListedAgent[], { sayIn, note }: Project): void {
  if (!["stop-order/v1", "stop-unrostered/v1"].includes(line.form)) return lost("file state in another form");
  const target = line.need("target");
  const listed = agents.findLast((one) => one.name === target || one.agent === target)?.agent ?? null;
  sayIn(session, timeOf(line), null, {
    kind: "stop-requested", request: idOf(parseId("stop-request", digestOf(`${target}\n${line.need("at")}`)), NO_ID), agent: listed ?? idOf(parseId("agent", target), NO_ID), listed: listed !== null,
    reason: words({ note }, line.get("why")),
  });
}

/** What was seen before an agent started, as the one file of 2.x has it: a line for each figure. */
function probed(lines: readonly string[], note: (what: string) => void): readonly [Timestamp, null, SessionSays] {
  const says = new Map(lines.map((line) => [line.slice(0, line.indexOf("=")), line.slice(line.indexOf("=") + 1)]));
  if (says.get("kind") !== "preflight-attestation") return lost("file state in another form");
  const figure = (name: string, times = 1): number | null => (/^\d+$/.test(says.get(name) ?? "") ? Number(says.get(name)) * times : null);
  const inGb = 1_048_576;
  const branch = says.get("git_branch") ?? "-";
  note("member commit before an agent started");
  note("member load before an agent started");
  return [secondOf(figure("written_at") ?? Number.NaN), null, {
    kind: "readiness-probed", canWrite: { project: true, stateFolder: true }, branch: branch === "-" ? null : branch, commit: null, uncommitted: figure("git_dirty"), otherSessions: figure("other_sessions"),
    cores: figure("cores"), memoryKb: figure("mem_gb", inGb), freeDiskKb: figure("disk_free_gb", inGb),
  }];
}

/** The settings of the machine. What 2.x takes where it finds no figure stands for the one that is missing beside the other. */
function homeState(claudeHome: string, carry: Carry): readonly Change[] {
  const found = new Map<string, number>();
  const take = (entry: Entry): void => {
    const figure = Number(/^\d+(?:\.\d+)?(?=\s|$)/.exec(carry.folder.text(entry))?.[0] ?? lost("file state in another form"));
    found.set(entry.name, figure);
  };
  const [own, logs] = EARLIER_PLACES.claudeHome;
  kept(carry, join(claudeHome, own), "home/", [[/^(?:share|reserve)$/, take]]);
  kept(carry, join(claudeHome, logs), logs, []);
  return found.size === 0 ? [] : [replaceValue(machineSettings, {}, { sharePercent: found.get("share") ?? 92, coresKeptBack: found.get("reserve") ?? 1, notifications: null })];
}
