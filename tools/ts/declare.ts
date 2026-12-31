// Writes the declarations of the translation from the table of functions: one module for each shell file, with every
// function declared in its shape and an empty body; the state's type, with every variable that outlives a call, and the functions
// each file defines; and the entry's lists of doors and parts.
//
//   bun tools/ts/declare.ts [--settled <answers.tsv>] [<commit>]
//
// It is run again when the shell changes. A module that is there keeps every body: what the shell has gained is added in its
// place, and a declaration that is another now is named and left as it stands, because callers are written against it.
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, relative } from "node:path";
import type { Shell, Voice } from "../../payload/ts/shapes.ts";
import { ROOT } from "./fenced.ts";
import { recordedCommit } from "./recorded.ts";
import { type Fn, type GlobalRow, type Row, shellAt, type Table, tableOf } from "./table.ts";

// ---- what a person settled, because the text of the shell does not say it

/** The script that takes bionic away outlives what it takes away, so it stays shell, with its own copies of what it uses. */
const STAYS = "payload/scripts/remove.sh";

const LIB = (name: string): string => `payload/scripts/lib/${name}.sh`;
const POKER = (name: string): string => `hooks/poker/${name}.sh`;
const CLOSE = "payload/scripts/close-out.sh";
const BOOKED = "payload/scripts/booked.sh";
const SPEED = "tools/speed.sh";
const named = (by: Readonly<Record<string, string>>): ReadonlySet<string> => new Set(Object.entries(by).flatMap(([file, names]) => names.split(" ").map((name) => `${file} ${name}`)));

/** They wait where a trap may run, or watch a program they started. Each is a promise, and so is all that calls it. */
const WAITS = named({
  [POKER("roster")]: "stop_run_gate stop_run_detached", "hooks/session-start.sh": "ss_bounded_sweep", "hooks/watch.sh": "w_wait", [BOOKED]: "booked_kill_tree booked_run booked_on_signal booked_follow",
  [LIB("context")]: "bionic_deadline_group", [LIB("detect")]: "detect_bounded", [LIB("follow")]: "_follow_exec", [LIB("gate")]: "gate_ask", [LIB("opinion")]: "opinion_ask", [LIB("patrol")]: "watch_relay",
  [LIB("line")]: "_line_lock_take _line_pause _line_hand _line_command _line_command_watch line_group_end _line_check_carry _line_prove _line_room_one _line_runner", [SPEED]: "sp_timeit",
});
/** They sleep a moment for a lock or a file that another program is about to let go: nothing else is due meanwhile. */
const RESTS = named({
  [LIB("detach")]: "detach_start", [LIB("gate")]: "_gate_lock", [LIB("slots")]: "_slots_lock", [LIB("worktree")]: "_wt_proofs_cut landing_tree_take", [LIB("patrol")]: "watch_relay_hand", [CLOSE]: "co_pause_after_wipe", [SPEED]: "sp_settle",
});
/** They ask the person and wait for the reply, let another program write straight to the output, or write to the output their caller had put aside. */
const WRITES = named({
  [LIB("deps")]: "_dep_consent _dep_install_statusline _dep_remove_act", "payload/scripts/setup.sh": "_setup_notify_word", [SPEED]: "sp_env", [LIB("context")]: "_bionic_deadline_late", [POKER("sitrep")]: "rs_said",
});
/** They run words they are given as another program, or a function they look up by its name: the words stay text. */
const RUNS_WORDS = named({
  [POKER("sitrep")]: "poker_verb_decisions poker_verb_resume rs_sub", [BOOKED]: "booked_run", [LIB("checks")]: "bionic_check_start_cost_us bionic_check_item_pending bionic_check_fires",
  [LIB("deps")]: "_dep_version_from_probe install_dep", [LIB("detect")]: "detect_bounded detect_plugin_load_state", [LIB("plan-read")]: "plan_step_faults", [LIB("reader")]: "reader_main reader_q_facts",
  [LIB("suite")]: "bionic_job", [LIB("roster")]: "ruling_call", [SPEED]: "sp_env sp_traced",
});

interface Head {
  readonly types: string;
  /** What stands after `st`. */
  readonly params: string;
  readonly shape: string;
  readonly voice: boolean;
  readonly later: boolean;
}
const RC = "<Rc extends number>";
const hand = (params: string, shape: string, more: { readonly voice?: true; readonly later?: true; readonly types?: string } = {}): Head => ({ params, shape, voice: more.voice ?? false, later: more.later ?? false, types: more.types ?? "" });
/**
 * The functions whose arguments the shell passed by name: a function to run, a program for awk, a variable to set; and one that
 * sets a name the state has for its own use. Here they take the function itself, and give back what they set. `Rc` is the status of the function they are handed.
 */
const HEADS: ReadonlyMap<string, Head> = new Map(Object.entries({
  [`${POKER("proof")} poker_held`]: hand("lines: Handed, ...args: string[]", "PrintsStatus<number>", { later: true }),
  [`${POKER("proof")} poker_verb_held`]: hand("lines: Handed, verb: string", "Ends", { voice: true, later: true }),
  [`${POKER("sitrep")} _sitrep_ask`]: hand("plan: string, question: Question<Rc>, ...args: string[]", "PrintsStatus<Rc | 1 | 2>", { types: RC }),
  [`${POKER("tick")} tick_ask`]: hand("question: Question<Rc>, ...args: string[]", "PrintsStatus<Rc | 0 | 1 | 2>", { types: RC }),
  [`${POKER("tick")} tick_words`]: hand("words: (st: State, ...args: string[]) => Prints, ...args: string[]", "Prints"),
  [`${POKER("tick")} tick_plan_memoised`]: hand("made: Question<Rc>, ...args: string[]", "PrintsStatus<Rc>", { types: RC }),
  [`${POKER("plan")} poker_fold_ask`]: hand("run: string, plan: string, question: Question, ...args: string[]", "Prints"),
  "hooks/session-start.sh ss_ask": hand("plan: string, question: Question", 'SetsStatus<"SS_ANSWER", number>'),
  [`${CLOSE} co_ask`]: hand("question: Question<Rc>, ...args: string[]", "PrintsStatus<Rc | 0 | 1 | 2>", { types: RC }),
  [`${CLOSE} co_walls_ask`]: hand("wall: (st: State, ...args: string[]) => StatusOnly, ...args: string[]", "StatusOnly<0 | 1 | 9>"),
  [`${LIB("context")} _bionic_deadline_hit`]: hand("handler: Handed, ...args: string[]", "Acts", { voice: true, later: true }),
  [`${LIB("context")} _bionic_deadline_child`]: hand("body: Handed, ...args: string[]", "StatusOnly<number>", { voice: true, later: true }),
  [`${LIB("context")} _bionic_deadline_recorder`]: hand("recorder: Handed", "StatusOnly<number>", { voice: true, later: true }),
  [`${LIB("context")} bionic_deadline_group`]: hand("key: string, body: Part, recorder: Part, verb: string, thing: string, fix: string", "StatusOnly<number>", { voice: true, later: true }),
  [`${LIB("context")} bionic_deadline_arm`]: hand("key: string, handler: Handed, ...args: string[]", "StatusOnly", { voice: true }),
  [`${LIB("fold")} bionic_fold`]: hand("event: string, ...duties: (readonly [name: string, duty: Duty])[]", 'PrintsSets<"BIONIC_FOLD_ASKED", 0 | 2 | 3>'),
  [`${LIB("markers")} bionic_rc_candidates`]: hand('file: string, predicate: Detector, ere: string, start = "", end = ""', "Prints"),
  [`${LIB("patrol")} _patrol_claim`]: hand("ask: (st: State, root: string, sid: string) => PrintsStatus<number>, root: string, sid: string, pid: string, f: string, head: string, ...lines: string[]", "PrintsStatus<0 | 1 | 2>"),
  [`${LIB("proof")} _proof_derive`]: hand("name: string, key: string, made: Question<Rc>, ...args: string[]", "PrintsStatus<Rc | 0>", { types: RC }),
  [`${LIB("proof")} _proof_ask`]: hand("plan: string, question: Question<Rc>, ...args: string[]", "PrintsStatus<Rc | 0 | 1 | 2>", { types: RC }),
  [`${LIB("units")} _units_once`]: hand("name: string, plan: string, key: string, made: Question<Rc>, ...args: string[]", "PrintsStatus<Rc | 0>", { types: RC }),
  [`${LIB("units")} units_memoised`]: hand("plan: string, made: Question<Rc>, ...args: string[]", "PrintsStatus<Rc>", { types: RC }),
  [`${LIB("reader")} _reader_answer`]: hand("question: Question<Rc>, plan: string, ...args: string[]", "PrintsStatus<Rc | 0 | 1>", { types: RC }),
  [`${LIB("release-early")} _re_judge_line`]: hand("line: Question", "PrintsStatus<number>"),
  [`${LIB("release-early")} _re_walls`]: hand("question: Question, ...args: string[]", "PrintsStatus<number>"),
  [`${LIB("roster")} opinion_held`]: hand("plan: string, sum: string, kept: string, ask: Handed, ...args: string[]", 'SetsStatus<"HELD_ANSWER" | "HELD_BUILT" | "HELD_ID" | "HELD_REASON", 0 | 1 | 2 | 3>', { later: true }),
  [`${LIB("fields")} line_field_v`]: hand("line: string, key: string", "PrintsStatus"),
  [`${LIB("units")} units_field_v`]: hand("record: string, column: string", "PrintsStatus"),
  [`${LIB("proof")} _proof_restated_chain`]: hand("", "Prints"),
  [`${LIB("proof")} proof_finding_key`]: hand("round: string, id: string", "Prints"),
  [`${LIB("line")} landing_key`]: hand("text: string", "Prints"),
  [`${LIB("reader")} reader_kinds`]: hand("file: string, events: string, program: Filter", "PrintsStatus<number>"),
  [`${LIB("reader")} reader_kept_read`]: hand("input: string | undefined, src: string, part: string, program: Filter", "PrintsStatus<number>"),
  [`${LIB("reader")} reader_filter`]: hand("src: string, events: string, part: string, program: Filter", "PrintsStatus<number>"),
  [`${LIB("roster")} _ruling_ones`]: hand("plan: string, program: Filter", "PrintsStatus<number>"),
  [`${LIB("proof")} _proof_read`]: hand("record: string, program: Filter", "PrintsStatus<number>"),
  [`${LIB("proof")} _proof_log_awk`]: hand("program: Filter, ...files: string[]", "Prints"),
  [`${LIB("proof")} proof_facts_read`]: hand("file: string, text: string, program?: Filter", "PrintsStatus<number>"),
  [`${LIB("plan-read")} _plan_read_walk`]: hand("file: string, section: string, key: string, want: string, program: Filter", "PrintsStatus<number>"),
  [`${LIB("line")} _line_seen`]: hand("rec: string, row: string, candidate: string, suite: string, program: Filter", "PrintsStatus<number>"),
}));
/** What these are handed must give a text and a status, for they pass on both. */
const ASKERS = named({ [POKER("sitrep")]: "_sitrep_ask", [POKER("tick")]: "tick_plan_memoised", "hooks/session-start.sh": "ss_ask", [LIB("proof")]: "_proof_derive _proof_ask", [LIB("units")]: "_units_once units_memoised", [LIB("reader")]: "_reader_answer reader_main", [LIB("release-early")]: "_re_judge_line _re_walls" });
/** Parts whose name reaches the one that starts them through several hands. */
const ALSO_PARTS = named({ "hooks/bash-walls.sh": "bw_body" });
/** Run one after another by the same words, so each gives a status though its own is always 0. */
const ANSWERS = named({ [LIB("checks")]: "bionic_check_duplicate" });
/** Variables of the answer that a function further down sets. */
const ALSO_SETS: ReadonlyMap<string, readonly string[]> = new Map([[`${POKER("sitrep")} sitrep_tick_gather`, ["SG_UNREAD"]]]);
/** Set by several scripts for a function that calls it by name and is defined nowhere: it stands in from the start. */
const NEVER_ITSELF = "bionic_finding_root";

/** Who owns a variable that more than one library sets, or that only its reader holds together. */
const OWNERS: ReadonlyMap<string, string> = new Map(Object.entries({
  context: "BIONIC_INPUT BIONIC_WORKTREE BIONIC_CONTEXT_WANT_RUN", root: "BIONIC_NEW _BIONIC_ROOT_ANSWER _BIONIC_ROOT_GIT _BIONIC_ROOT_REPORT", roots: "CONFIG_VALUE", "git-argv": "GIT_ARGV_REST", roster: "HELD_ANSWER HELD_ID HELD_KEPT HELD_REASON STATE_DIR",
  observe: "OBSERVE_ROSTER", fill: "_FILL_BUILD _FILL_HOLD _FILL_HOLD_PLAN", gate: "_G_ROWS", proof: "_PROOF_FRESH",
}).flatMap(([lib, names]) => names.split(" ").map((name) => [name, LIB(lib)] as const)));
const EACH_ITS_OWN = "several scripts, each for itself";
/** What the state has under a name of its own, which a variable of that name would take the place of. */
const STATES_OWN: Readonly<Record<keyof (Shell & Voice), true>> = {
  env: true, ownLocale: true, options: true, bash: true, IFS: true, PWD: true, pid: true, ppid: true, subshell: true, loaded: true, traps: true, standIns: true, err: true, out: true,
};

// ---- where each function goes

const isScript = (file: string): boolean => !file.startsWith("payload/scripts/lib/") && !file.startsWith("hooks/poker/");
const isShippedModule = (module: string): boolean => module.startsWith("payload/ts/");

/** The module a shell file becomes, by its path in the repository. What makes the plugin and is no part of it goes to the tools. */
export function moduleOf(file: string): string {
  if (file === STAYS) return file;
  const at = file.replace(/\.sh$/, ".ts");
  if (at.startsWith("hooks/")) return `payload/ts/${at}`;
  if (at.startsWith("payload/scripts/")) return at.replace("payload/", "payload/ts/");
  if (at === "wsl-setup.ts") return `payload/ts/scripts/${at}`;
  return at.replace(/^(agents-src|tools)\//, "tools/ts/");
}

/** Where the entry of one shell function is: the file, and the name it has there. */
export interface Place { readonly file: string; readonly name: string; readonly module: string; readonly as: string }

const keyOf = (fn: Fn): string => `${fn.file} ${fn.name}`;
const inside = (fn: Fn): string => fn.outer?.name ?? "";
/**
 * The name of each function's entry. It is the shell's, but for one that takes another's place inside a function: that one has
 * the function's name before its own, since a module has each name once. Two forms of one function, of which bash takes the one
 * for its version, are one entry.
 */
function entryNames(fns: readonly Fn[]): ReadonlyMap<Fn, string> {
  const out = new Map<Fn, string>();
  const taken = new Set<string>();
  for (const fn of fns) {
    const same = fns.filter((one) => one.file === fn.file && one.name === fn.name);
    const apart = inside(fn) !== "" && (fn.brief !== undefined || fn.name === NEVER_ITSELF || same.some((one) => one.outer !== fn.outer));
    if (!apart) { out.set(fn, fn.name); continue; }
    let as = `${inside(fn)}__${fn.name}`;
    for (let i = 2; taken.has(`${fn.file} ${as}`); i++) as = `${inside(fn)}__${fn.name}_${i}`;
    taken.add(`${fn.file} ${as}`);
    out.set(fn, as);
  }
  return out;
}
const functionsOf = (table: Table): readonly Fn[] => table.program.fns.filter((fn) => fn.name !== "");
/** The place of the entry of every function of the shell. */
export function places(table: Table): readonly Place[] {
  return [...entryNames(functionsOf(table))].map(([fn, as]) => ({ file: fn.file, name: fn.name, module: moduleOf(fn.file), as }));
}

// ---- how each function is declared

const RESERVED = new Set("st arguments await break case catch class const continue debugger default delete do else enum eval export extends false finally for function if implements import in instanceof interface let new null package private protected public return static super switch this throw true try typeof var void while with yield".split(" "));
const listed = (names: string): readonly string[] => (names === "-" ? [] : names.split(" "));
const union = (names: readonly string[]): string => (names.length === 0 ? "never" : names.map((name) => `"${name}"`).join(" | "));

/** The names the shell's own comment gives the arguments: `# <plan> <row|-> [<sid>] -> what it gives`, on the function's line or above it. */
export function namesSaid(lines: readonly string[], first: number, name: string): readonly string[] {
  const above: string[] = [];
  for (let i = first - 2; i >= 0 && /^\s*#/.test(lines[i] ?? ""); i--) above.unshift((lines[i] ?? "").replace(/^\s*#+\s*/, ""));
  const said = [/\)\s*\{\s*#\s*(.*)$/.exec(lines[first - 1] ?? "")?.[1] ?? "", ...above].map((one) => (one.startsWith(`${name} `) ? one.slice(name.length + 1) : one)).find((one) => /^\[?</.test(one)) ?? "";
  const out: string[] = [];
  for (let rest = said; ;) {
    const [whole, angle, square] = /^\[?(?:<([^<>]*)>|(\w+))\]?\s*/.exec(rest) ?? [];
    if (whole === undefined || whole === "") return out;
    // A name is a word or two. A longer saying describes the argument and names it nowhere.
    const words = (angle ?? square ?? "").replace(/[|,:(].*$/, "").trim().replace(/^(the|an?) /, "").split(/[ -]/).filter((one) => one !== "");
    const word = words.length > 2 ? "" : words.join("_");
    if (angle === undefined && !rest.startsWith("[")) return out;
    out.push(/^[A-Za-z_]\w*$/.test(word) ? word : "");
    rest = rest.slice(whole.length);
  }
}

interface Declared { readonly fn: Fn; readonly as: string; readonly head: Head; readonly said: string }

class Declarations {
  /** Every declaration, in the order of the shell, by the file it comes from. */
  readonly byFile = new Map<string, Declared[]>();
  readonly byFn = new Map<Fn, Declared>();
  /** The functions some other one puts in the place of a function of all, by the name they take. */
  readonly standIns = new Map<string, Declared>();
  private readonly table: Table;
  private readonly lines: ReadonlyMap<string, readonly string[]>;
  private readonly rows = new Map<Fn, Row>();
  private readonly fns: readonly Fn[];
  private readonly later = new Set<Fn>();
  private readonly voice = new Set<Fn>();
  private readonly whole = new Set<Fn>();
  /** What a caller feeds: a text, or a text only where no file is named. */
  private readonly fed = new Map<Fn, "always" | "or a file">();

  constructor(table: Table, texts: ReadonlyMap<string, string>) {
    this.table = table;
    this.lines = new Map([...texts].map(([file, text]) => [file, text.split("\n")]));
    const every = functionsOf(table);
    every.forEach((fn, i) => { const row = table.rows[i]; if (row !== undefined) this.rows.set(fn, row); });
    this.fns = every.filter((fn) => fn.file !== STAYS);
    this.refuseUnread();
    this.spread();
    const names = entryNames(every);
    const seen = new Set<string>();
    // One that stands in for another is declared as that one is, so the others come first.
    const heads = new Map<Fn, Head>();
    const stands = (fn: Fn): boolean => fn.brief !== undefined && inside(fn) !== "";
    for (const fn of this.fns) if (!stands(fn)) heads.set(fn, HEADS.get(keyOf(fn)) ?? this.headOf(fn));
    for (const fn of this.fns) if (stands(fn)) heads.set(fn, heads.get(this.replacedBy(fn)) ?? this.headOf(fn));
    for (const fn of this.fns) {
      const as = names.get(fn) ?? fn.name;
      const head = heads.get(fn);
      if (head === undefined || seen.has(`${fn.file} ${as}`)) continue;
      seen.add(`${fn.file} ${as}`);
      const one: Declared = { fn, as, head, said: this.said(fn, stands(fn)) };
      this.byFn.set(fn, one);
      this.byFile.set(fn.file, [...(this.byFile.get(fn.file) ?? []), one]);
      const original = stands(fn) ? this.byFn.get(this.replacedBy(fn)) ?? { fn: this.replacedBy(fn), as: fn.name, head, said: "" } : fn.name === NEVER_ITSELF && !this.standIns.has(fn.name) ? one : undefined;
      if (original !== undefined) this.standIns.set(fn.name, original);
    }
  }

  private row(fn: Fn): Row {
    const row = this.rows.get(fn);
    if (row === undefined) throw new Error(`no row for ${keyOf(fn)}`);
    return row;
  }
  private replacedBy(fn: Fn): Fn {
    const others = this.fns.filter((one) => one.name === fn.name && one.brief === undefined && inside(one) === "");
    const one = others.find(({ file }) => file === fn.file) ?? (others.length === 1 ? others[0] : undefined);
    if (one === undefined) throw new Error(`${keyOf(fn)} stands in the place of a function that is nowhere, or in several files`);
    return one;
  }

  /** What only a reading settles is settled for each function by name. A new one is refused, not guessed at, and so is a name its file has lost. */
  private refuseUnread(): void {
    const known = new Set(this.fns.map(keyOf));
    const files = new Set(this.fns.map(({ file }) => file));
    const faults: string[] = [];
    for (const set of [WAITS, RESTS, WRITES, RUNS_WORDS, ASKERS, ALSO_PARTS, ANSWERS, new Set(HEADS.keys()), new Set(ALSO_SETS.keys())]) for (const one of set) if (!known.has(one) && files.has(one.split(" ")[0] ?? "")) faults.push(`${one}: settled here, and the shell has no such function`);
    for (const fn of this.fns) {
      const key = keyOf(fn);
      if ((fn.waits.has("wait") || fn.waits.has("sleep")) && !WAITS.has(key) && !RESTS.has(key)) faults.push(`${key}: waits, and nothing here says how`);
      const handed = fn.sites.some((site) => typeof site.target !== "string") || /runs an awk program it is handed|sets the variable named/.test(this.row(fn).notes);
      if (handed && !HEADS.has(key) && !RUNS_WORDS.has(key)) faults.push(`${key}: runs or sets what it is handed by name, and nothing here says how it is declared`);
    }
    if (faults.length > 0) throw new Error(`the tool must be told of these by hand:\n${faults.join("\n")}`);
  }

  /** Who waits, who writes as it goes, and whose text and status are both passed on: each from the functions that start it to all that call them. */
  private spread(): void {
    const start = (into: Set<Fn>, is: (fn: Fn) => boolean): void => { for (const fn of this.fns) if (is(fn)) into.add(fn); };
    const up = (into: Set<Fn>, through: (site: Fn["sites"][number]) => boolean): void => {
      for (const fn of into) for (const { site, way } of this.table.program.calls.get(fn) ?? []) {
        if (way.length === 0 && typeof site.target === "string" && site.by.name !== "" && site.by.file !== STAYS && through(site)) into.add(site.by);
      }
    };
    start(this.later, (fn) => WAITS.has(keyOf(fn)) || (HEADS.get(keyOf(fn))?.later ?? false));
    up(this.later, (site) => site.how !== "&" && site.how !== "trap" && site.how !== "bash -c");
    // What a function prints is lost when it ends the program before it could return it; and one that waits is watched meanwhile.
    start(this.voice, (fn) => {
      const answers = this.row(fn).answers.split(",");
      return WRITES.has(keyOf(fn)) || fn.waits.has("&") || (answers.includes("prints") && (answers.some((one) => one.startsWith("exit")) || WAITS.has(keyOf(fn)))) || (HEADS.get(keyOf(fn))?.voice ?? false);
    });
    up(this.voice, (site) => site.out === "out" && site.how !== "trap" && site.how !== "bash -c" && !HEADS.has(keyOf(site.by)));
    // One fed through a pipe or from a file takes what it is fed. One that only ever has its caller's input reads the program's own.
    for (let more = true; more;) {
      more = false;
      for (const fn of this.fns) {
        if (this.fed.has(fn) || this.row(fn).reads_stdin !== "yes") continue;
        const calls = (this.table.program.calls.get(fn) ?? []).filter(({ site, way }) => way.length === 0 && site.by.file !== STAYS);
        if (!(HEADS.get(keyOf(fn))?.params.startsWith("input: ") ?? calls.some(({ site }) => site.input !== "in" || this.fed.has(site.by)))) continue;
        this.fed.set(fn, fn.asks.length > 0 || calls.some(({ site }) => site.input === "in" && this.fed.get(site.by) !== "always") ? "or a file" : "always");
        more = true;
      }
    }
    for (const fn of this.fns) if (ASKERS.has(keyOf(fn))) for (const site of fn.sites) if (typeof site.target !== "string") for (const to of site.to) if (to.brief === undefined) this.whole.add(to);
  }

  private headOf(fn: Fn): Head {
    const voice = this.voice.has(fn);
    if (voice && this.whole.has(fn)) throw new Error(`${keyOf(fn)} writes as it goes, and what runs it passes on its text`);
    return { types: "", params: this.paramsOf(fn), shape: this.shapeOf(fn, voice), voice, later: this.later.has(fn) };
  }

  private shapeOf(fn: Fn, voice: boolean): string {
    const row = this.row(fn);
    if (row.case === "ends") return "Ends";
    const whole = this.whole.has(fn);
    const parts = row.case.split("+");
    const prints = !voice && (whole || parts.includes("prints"));
    const answers = whole || parts.includes("status") || ANSWERS.has(keyOf(fn));
    const codes = listed(row.status_values);
    const rc = !answers ? "" : codes.some((one) => !/^\d+$/.test(one)) ? "number" : codes.length === 0 ? "0" : codes.join(" | ");
    const one = rc === "" || rc === "0 | 1" ? "" : `<${rc}>`;
    if (parts.includes("globals")) {
      const read = listed(row.assigned_and_read_by_a_direct_caller);
      const names = union([...(read.length > 0 ? read : listed(row.globals_assigned)), ...(ALSO_SETS.get(keyOf(fn)) ?? [])]);
      if (prints) return `PrintsSets<${names}${rc === "" ? "" : `, ${rc}`}>`;
      return rc === "" ? `Sets<${names}>` : `SetsStatus<${names}${one === "" ? "" : `, ${rc}`}>`;
    }
    if (prints) return answers ? `PrintsStatus${one}` : "Prints";
    return answers ? `StatusOnly${one}` : "Acts";
  }

  /** The arguments, each under the name the function gives it. One that some call leaves out is empty then, as in the shell, or absent where the function can tell. */
  private paramsOf(fn: Fn): string {
    const taken = new Set<string>();
    const free = (want: string): string => {
      let name = RESERVED.has(want) ? `${want}_` : want;
      while (taken.has(name)) name = `${name}_`;
      taken.add(name);
      return name;
    };
    const out: string[] = [];
    const fed = this.fed.get(fn);
    if (fed !== undefined) out.push(`${free("input")}: string${fed === "always" ? "" : " | undefined"}`);
    const mine = [...fn.values].filter(([name]) => fn.mine.has(name));
    const calls = (this.table.program.calls.get(fn) ?? []).filter(({ site, way }) => way.length === 0 && typeof site.target === "string" && site.by.file !== STAYS);
    const passes = (i: number): boolean => calls.length > 0 && calls.every(({ site }) => site.args.length >= i || site.args.some((arg) => arg.k === "rest"));
    const rest = fn.allFrom > 0;
    const count = rest ? fn.allFrom - 1 : fn.highest;
    const said = namesSaid(this.lines.get(fn.file) ?? [], fn.first, fn.name);
    let always = true;
    for (let i = 1; i <= count; i++) {
      const own = mine.find(([, [first]]) => first?.k === "param" && first.i === i);
      const name = free(own?.[0] ?? (said[i - 1] || `arg${i}`));
      always = always && passes(i);
      const told = fn.tellsAbsent.has(i) || (!rest && fn.tellsAbsent.has(0));
      out.push(always ? `${name}: string` : told ? `${name}?: string` : `${name} = ""`);
    }
    const given = listed(this.row(fn).names_given_for_one_call);
    if (given.length > 0) out.push(`${free("given")}: { ${given.map((name) => `readonly ${name}?: string`).join("; ")} } = {}`);
    if (rest) out.push(`...${free("args")}: string[]`);
    return out.join(", ");
  }

  /** What the declaration cannot show. */
  private said(fn: Fn, stands: boolean): string {
    const out: string[] = [];
    if (stands || (fn.name === NEVER_ITSELF && inside(fn) !== "")) out.push(`Takes the place of ${fn.name} while ${inside(fn)} runs.`);
    const ends = /can end with ([^;]*)/.exec(this.row(fn).notes)?.[1];
    if (ends !== undefined) out.push(`Can end the program with ${ends.replace(/\bext\b/, "another program's code")}.`);
    if (this.row(fn).reads_stdin === "yes" && !this.fed.has(fn) && !HEADS.has(keyOf(fn))) out.push("Reads standard input.");
    return out.join(" ");
  }
}

const headText = ({ as, head }: Pick<Declared, "as" | "head">): string =>
  `export ${head.later ? "async " : ""}function ${as}${head.types}(st: State${head.voice ? " & Voice" : ""}${head.params === "" ? "" : `, ${head.params}`}): ${head.later ? `Later<${head.shape}>` : head.shape} {`;

// ---- the modules

const HEAD = /^export (?:async )?function (\w+)[<(].* \{$/;
const SHAPES = ["Acts", "Answer", "Ends", "Later", "Prints", "PrintsSets", "PrintsStatus", "Said", "Sets", "SetsStatus", "Status", "StatusOnly", "Voice"];
const HANDED = ["Detector", "Duty", "Filter", "Handed", "Part", "Question", "State"];
const uses = (text: string, names: readonly string[]): readonly string[] => names.filter((name) => new RegExp(`(?<![\\w"])${name}(?![\\w"])`).test(text));
const from = (module: string, to: string): string => { const at = relative(dirname(module), to); return at.startsWith(".") ? at : `./${at}`; };

/** One entry a module must hold: its name, the line that declares it, and what stands before that line. */
interface Entry { readonly as: string; readonly head: string; readonly said: string }
function entriesOf(file: string, found: readonly Declared[]): readonly Entry[] {
  const own: Entry = isScript(file)
    ? { as: "door", head: "export async function door(st: State & Voice, self: string, args: readonly string[]): Later<Status<number>> {", said: "The script's own lines." }
    : { as: "load", head: "export function load(st: State): Acts {", said: "The library's own lines, which run when a script loads it." };
  if (found.some(({ as }) => as === own.as)) throw new Error(`${file} has a function named ${own.as}, the name of its own lines' entry`);
  return [...found.map((one) => ({ as: one.as, head: headText(one), said: one.said })), own];
}
const entryText = ({ as, head, said }: Entry): string => `${said === "" ? "" : `/** ${said} */\n`}${head}\n  return unwritten("${as}");\n}\n`;

/** The text with every name in its import of that file, which is made when there is none. */
function withImport(text: string, path: string, names: readonly string[], type: boolean): string {
  if (names.length === 0) return text;
  const line = new RegExp(`^import ${type ? "type " : ""}\\{ ([^}]*) \\} from "${path.replaceAll(".", "\\.")}";$`, "m");
  const now = line.exec(text)?.[1]?.split(", ") ?? [];
  const next = `import ${type ? "type " : ""}{ ${[...new Set([...now, ...names])].sort().join(", ")} } from "${path}";`;
  if (now.length > 0) return text.replace(line, () => next);
  const at = /^(?:\/\/.*\n)*(?:import .*\n)*/.exec(text)?.[0].length ?? 0;
  return `${text.slice(0, at)}${next}\n${text.slice(at)}`;
}

/** A module with every entry in it. One that is there keeps all it holds; `differs` names each declaration that is another now, or has no function any more. */
export function moduleText(module: string, file: string, entries: readonly Entry[], was: string | undefined): { readonly text: string; readonly differs: readonly string[] } {
  const lines = (was ?? `// ${file} as a module.\n\n`).split("\n");
  const there = new Map(lines.flatMap((line, i) => { const [, name] = HEAD.exec(line) ?? []; return name === undefined ? [] : [[name, i] as const]; }));
  const differs = entries.flatMap(({ as, head }) => { const at = there.get(as); return at === undefined || lines[at] === head ? [] : [`${module} ${as}: is\n  ${lines[at]}\nand would be\n  ${head}`]; });
  const missing = entries.filter(({ as }) => !there.has(as));
  if (missing.length === 0) return { text: lines.join("\n"), differs };
  // Each goes behind the entry that stands before it in the shell.
  const after = new Map<string, string[]>();
  let last = "";
  for (const one of entries) {
    if (there.has(one.as)) last = one.as;
    else after.set(last, [...(after.get(last) ?? []), entryText(one)]);
  }
  const out: string[] = [];
  let open = "";
  const firstHead = Math.min(lines.length, ...there.values());
  lines.forEach((line, i) => {
    if (i === firstHead && after.has("")) {
      const before = /^(?:\/\*\*| \*)/.test(out.at(-1) ?? "") ? out.splice(out.findLastIndex((one) => one.startsWith("/**"))) : [];
      out.push(...(after.get("") ?? []), ...before);
    }
    out.push(line);
    for (const [name, at] of there) if (at === i) open = name;
    if (line === "}" && open !== "") { for (const one of after.get(open) ?? []) out.push("", one.trimEnd()); open = ""; }
  });
  if (there.size === 0) out.push((after.get("") ?? []).join("\n").trimEnd(), "");
  let text = out.join("\n").replace(/\n{3,}/g, "\n\n");
  const heads = missing.map(({ head }) => head).join("\n");
  const kit = "payload/ts/kit/unwritten.ts";
  text = withImport(text, from(module, kit), ["unwritten"], false);
  text = withImport(text, from(module, "payload/ts/shapes.ts"), uses(heads, SHAPES), true);
  return { text: withImport(text, from(module, "payload/ts/state.ts"), uses(heads, HANDED), true), differs };
}

// ---- the state

interface Field { readonly name: string; readonly type: string; readonly start: string; readonly owner: string }

/** Who owns a variable: the one that sets it; the library among several, first the one that sets it when it is loaded; the poker for what it sets for its parts. */
function ownerOf(row: GlobalRow, setters: readonly string[], holders: readonly string[]): string {
  const settled = OWNERS.get(row.name);
  if (settled !== undefined) return settled;
  const [only, other] = setters;
  if (only === undefined) return holders[0] ?? listed(row.files_reading).find((file) => file !== STAYS) ?? EACH_ITS_OWN;
  if (other === undefined) return only;
  const libraries = setters.filter((file) => file.startsWith("payload/scripts/lib/"));
  const atLoad = libraries.filter((file) => listed(row.functions_assigning).includes(`${file}:load`));
  const one = atLoad.length === 1 ? atLoad : libraries;
  if (one.length > 1) throw new Error(`${row.name} is set by ${one.join(", ")}, and nothing here says whose it is`);
  return one[0] ?? setters.find((file) => file === "hooks/session-poker.sh") ?? EACH_ITS_OWN;
}

/** The fields of the state: each variable of the table, but for the environment's and those given for one call and read in it alone. */
export function fieldsOf(table: Table): readonly Field[] {
  const rows = new Map(functionsOf(table).map((fn, i) => [fn, table.rows[i]] as const));
  const given = (fn: Fn): readonly string[] => listed(rows.get(fn)?.names_given_for_one_call ?? "-");
  const readers = new Map<string, Fn[]>();
  const givenTo = new Map<string, Fn[]>();
  const holders = new Map<string, string[]>();
  const put = <V>(into: Map<string, V[]>, name: string, one: V): void => { into.set(name, [...(into.get(name) ?? []), one]); };
  for (const fn of table.program.fns) {
    if (fn.file === STAYS) continue;
    for (const name of new Set(fn.reads.map((one) => one.name))) put(readers, name, fn);
    for (const name of given(fn)) put(givenTo, name, fn);
    for (const name of fn.mine) put(holders, name, fn.file);
  }
  return table.globals.flatMap((row): readonly Field[] => {
    const setters = listed(row.files_assigning).filter((file) => file !== STAYS);
    const read = readers.get(row.name) ?? [];
    if (row.kind === "environment" || row.exported === "yes" || (setters.length === 0 && read.length === 0)) return [];
    // One that is only ever given for one call is an argument, and no more, where the functions it is given to are all that read it.
    const to = givenTo.get(row.name) ?? [];
    if (row.kind === "given for one call" && read.every((fn) => to.includes(fn)) && to.every((fn) => read.includes(fn))) return [];
    if (Object.hasOwn(STATES_OWN, row.name)) {
      const users = table.program.fns.filter((fn) => fn.file !== STAYS && [...fn.sets, ...fn.reads].some((one) => one.name === row.name)).map(keyOf);
      if (users.every((one) => HEADS.has(one))) return [];
      throw new Error(`${row.name} is the state's own, so it can hold no variable of that name: say by hand how these give it back:\n${users.join("\n")}`);
    }
    const owner = ownerOf(row, setters, [...(holders.get(row.name) ?? []), ...to.map((fn) => fn.file)]);
    const loaded = listed(row.functions_assigning).some((one) => one.endsWith(":load") && !one.startsWith(STAYS));
    const [type, start] = row.holds === "list" ? ["readonly string[]", "[]"] : row.holds === "number" ? (loaded ? ["number", "0"] : ['number | ""', '""']) : ["string", `env["${row.name}"] ?? ""`];
    return [{ name: row.name, type, start, owner }];
  });
}

/** Short pieces put on lines of at most 160 characters. */
function wrapped(pieces: readonly string[]): string {
  const lines: string[] = [];
  for (const one of pieces) {
    const last = lines.at(-1);
    if (last === undefined || last.length + one.length > 156) lines.push(one);
    else lines[lines.length - 1] = `${last} ${one}`;
  }
  return lines.map((line) => `  ${line}\n`).join("");
}

function stateText(fields: readonly Field[], standIns: ReadonlyMap<string, Declared>, libraries: readonly string[], defines: ReadonlyMap<string, readonly string[]>): string {
  const owners = [...[...new Set(fields.map(({ owner }) => owner))].filter((one) => one !== EACH_ITS_OWN).sort(), EACH_ITS_OWN];
  const by = (piece: (one: Field) => string): string => owners.map((owner) => `  // ${owner}\n${wrapped(fields.filter((one) => one.owner === owner).map(piece))}`).join("");
  const stands = [...standIns].sort(([a], [b]) => (a < b ? -1 : 1));
  const originals = new Map<string, string[]>();
  for (const [, { fn, as }] of stands) { const at = `./${relative("payload/ts", moduleOf(fn.file))}`; originals.set(at, [...(originals.get(at) ?? []), as]); }
  const local = (file: string): string => `load_${file.replace(/^payload\/scripts\/|^hooks\/|\.sh$/g, "").replaceAll(/\W/g, "_")}`;
  return `// Written by tools/ts/declare.ts from the shell, never by hand. What a running script holds: the shell's own state, and every
// variable that functions of the shell share, or that one of them keeps from call to call, under its own name. Each stands with
// the script or library that owns it: the one that sets it, or the one the others set it for.
import type { Answer, Said, Shell, StandIns, StatusOnly, Voice } from "./shapes.ts";
${[...originals].sort(([a], [b]) => (a < b ? -1 : 1)).map(([path, names]) => `import type { ${names.sort().join(", ")} } from "${path}";\n`).join("")}${libraries.map((file) => `import { load as ${local(file)} } from "./${relative("payload/ts", moduleOf(file))}";\n`).join("")}
/** A question of the reader, or another function whose text and status are both passed on by what runs it. */
export type Question<Rc extends number = number> = (st: State, ...args: string[]) => Answer<Rc>;
/** A function handed to one that runs it and lets it write, or catches its end. */
export type Handed = (st: State & Voice, ...args: string[]) => Said | Promise<Said>;
/** One that may run in a process of its own: \`name\` is its name in the entry's table of parts. */
export interface Part {
  readonly name: string;
  readonly run: Handed;
}
/** A judge of a hook, handed the event's name: what it writes is caught, and the status is its verdict. */
export type Duty = (st: State & Voice, event: string) => Said;
/** Says yes, by 0, or no of one value. */
export type Detector = (st: State, v: string) => StatusOnly;
/** What was an awk program handed over: it reads the whole text and gives what it printed and its exit. */
export type Filter = (text: string) => Answer;

/** The functions that some script puts another in the place of. */
export interface Replaced {
${stands.map(([name, { as }]) => `  ${name}: typeof ${as};\n`).join("")}}

/**
 * A text that is not set is empty, a list without elements. A number that is not set is an empty text where nothing sets it
 * when its library is loaded. A name given for the length of one call, which functions further down read, is put here by the
 * function it is given to, and put back.
 */
export interface State extends Shell {
  standIns: StandIns<Replaced>;
${by(({ name, type }) => `${name}: ${type};`)}}

/** The state a script starts with. A variable the environment holds under the same name has that value until the script sets it, as in the shell. */
export function startState<S extends Shell>(shell: S): S & State {
  const { env } = shell;
  return {
    ...shell,
    standIns: {},
${by(({ name, start }) => `${name}: ${start},`).replaceAll(/^/gm, "  ").replace(/ +$/, "")}  };
}

/** The own lines of every library, by its path in the repository: what \`.\` of that file runs. */
export const LIBRARIES: ReadonlyMap<string, (st: State) => void> = new Map([
${libraries.map((file) => `  ["${file}", ${local(file)}],\n`).join("")}]);

/** The functions a script has once it has loaded each file, or runs it. One that another function makes as it runs is not here. */
const DEFINES: ReadonlyMap<string, ReadonlySet<string>> = new Map([
${[...defines].map(([file, names]) => `  ["${file}", new Set([\n${wrapped(names.map((name) => `"${name}",`)).replaceAll(/^/gm, "  ").replace(/ +$/, "")}  ])],\n`).join("")}]);
/**
 * \`declare -F <name>\`, \`type -t <name>\`: whether the script has that function now, by its name in the shell. It has those of
 * each file in \`st.loaded\`, whichever file that is, and each that it put in the place of another.
 */
export function isDefined(st: Shell, name: string): boolean {
  return Object.hasOwn(st.standIns, name) || [...st.loaded].some((file) => DEFINES.get(file)?.has(name) === true);
}
`;
}
/** The functions that each file of the program defines by itself: not one made in a function, nor one that a subshell alone has. */
function definesOf(table: Table): ReadonlyMap<string, readonly string[]> {
  const found = new Map<string, readonly string[]>();
  for (const fn of functionsOf(table)) {
    if (fn.brief !== undefined || inside(fn) !== "" || !isShippedModule(moduleOf(fn.file))) continue;
    found.set(fn.file, [...new Set([...(found.get(fn.file) ?? []), fn.name])]);
  }
  return new Map([...found].sort(([a], [b]) => (a < b ? -1 : 1)));
}

// ---- the entry

/** The functions the shell runs in a process of its own: with \`&\`, through one that does it for them, or as a new bash's words. */
function partsOf(table: Table, all: Declarations): readonly Declared[] {
  const found = new Set<Fn>();
  for (const fn of table.program.fns) if (ALSO_PARTS.has(keyOf(fn))) found.add(fn);
  for (const fn of table.program.fns) if (fn.file !== STAYS) for (const site of fn.sites) if (site.how === "&" || site.how === "bash -c") for (const to of site.to) if (to.name !== "bionic_need") found.add(to);
  // What a part runs by name is found by its name there too.
  for (const fn of found) for (const site of fn.sites) if (typeof site.target !== "string") for (const to of site.to) found.add(to);
  return [...found].flatMap((fn) => all.byFn.get(fn) ?? []).filter(({ fn }) => isShippedModule(moduleOf(fn.file))).sort((a, b) => (a.as < b.as ? -1 : 1));
}
/** A part that runs another is handed that one's name, since no function goes from one process to the next. */
const BY_NAME: ReadonlyMap<string, string> = new Map([
  ["_bionic_deadline_child", '(st, self, [body = "", ...args]) => _bionic_deadline_child(st, (st, ...words) => partNamed(body)(st, self, words), ...args)'],
  ["_bionic_deadline_recorder", "(st, self) => _bionic_deadline_recorder(st, (st) => partNamed(st._BIONIC_DEADLINE_REC)(st, self, []))"],
]);
function partText({ as, head }: Declared): string {
  const hands = BY_NAME.get(as);
  if (hands !== undefined) return hands;
  if (head.params === "") return `(st) => ${as}(st)`;
  const names = head.params.split(", ").map((one) => /^(\.\.\.)?\w+/.exec(one)?.[0] ?? "");
  if (/[{(]/.test(head.params)) throw new Error(`${as} is a part, and takes what no process can be handed: ${head.params}`);
  return `(st, _, [${names.map((name) => (name.startsWith("...") ? name : `${name} = ""`)).join(", ")}]) => ${as}(st, ${names.join(", ")})`;
}

const BLOCKS = { modules: "// The modules of the doors and the parts.", end: "// What follows is written by hand." };
/** The entry with the lists in it. What stands between the two marks is written here, and all else in the file by hand. */
function mainText(was: string, scripts: readonly string[], parts: readonly Declared[]): string {
  const local = (file: string): string => `door_${file.replace(/^payload\/scripts\/|\.sh$/g, "").replaceAll(/\W/g, "_")}`;
  const byModule = new Map<string, string[]>();
  for (const { fn, as } of parts) { const at = moduleOf(fn.file); byModule.set(at, [...(byModule.get(at) ?? []), as]); }
  for (const file of scripts) { const at = moduleOf(file); byModule.set(at, [`door as ${local(file)}`, ...(byModule.get(at) ?? [])]); }
  const block = `${BLOCKS.modules} tools/ts/declare.ts writes them, with the two lists.
${[...byModule].sort(([a], [b]) => (a < b ? -1 : 1)).map(([module, names]) => `import { ${names.join(", ")} } from "./${relative("payload/ts", module)}";\n`).join("")}import { type State, startState } from "./state.ts";

/** Every script this program stands in for, by its path in the repository. */
const DOORS: ReadonlyMap<string, Door<State>> = new Map([
${scripts.map((file) => `  ["${file}", ${local(file)}],\n`).join("")}]);

/** The functions the shell ran in the background, \`f … &\`: the program starts itself again for one, by its name here. */
const PARTS: ReadonlyMap<string, Door<State>> = new Map<string, Door<State>>([
${parts.map((one) => `  ["${one.as}", ${partText(one)}],\n`).join("")}]);
function partNamed(name: string): Door<State> {
  const part = PARTS.get(name);
  if (part === undefined) throw new Error(\`no part is named '\${name}'\`);
  return part;
}
${BLOCKS.end}
`;
  const [start, end] = [was.indexOf(BLOCKS.modules), was.indexOf(BLOCKS.end)];
  if (start < 0 || end < start) throw new Error("the entry has lost the two marks its lists stand between");
  return `${was.slice(0, start)}${block}${was.slice(end + BLOCKS.end.length + 1)}`;
}

// ---- all of it

export interface Written { readonly files: ReadonlyMap<string, string>; readonly differs: readonly string[]; readonly functions: number; readonly fields: number }
/** Every file of the declarations, by its path, over those that are there. */
export function declare(texts: ReadonlyMap<string, string>, settled: string, there: (path: string) => string | undefined): Written {
  const table = tableOf(texts, settled);
  // Who translates a file says nothing of its functions.
  const open = [...table.refused, ...table.open.filter((line) => !line.endsWith(" unit: ?"))];
  if (open.length > 0) throw new Error(`the table is not whole, so nothing is declared from it:\n${open.join("\n")}`);
  const all = new Declarations(table, texts);
  const files = new Map<string, string>();
  const differs: string[] = [];
  const shell = [...texts.keys()].filter((file) => file !== STAYS).sort();
  for (const file of shell) {
    const module = moduleOf(file);
    const { text, differs: other } = moduleText(module, file, entriesOf(file, all.byFile.get(file) ?? []), there(module));
    files.set(module, text);
    differs.push(...other);
  }
  const fields = fieldsOf(table);
  files.set("payload/ts/state.ts", stateText(fields, all.standIns, shell.filter((file) => !isScript(file)), definesOf(table)));
  const main = "payload/ts/main.ts";
  files.set(main, mainText(there(main) ?? "", shell.filter((file) => isScript(file) && isShippedModule(moduleOf(file))), partsOf(table, all)));
  return { files, differs, functions: all.byFn.size, fields: fields.length };
}

if (import.meta.main) {
  const words = process.argv.slice(2);
  const at = words.indexOf("--settled");
  const settled = at < 0 ? undefined : words.splice(at, 2)[1];
  const { files, differs, functions, fields } = declare(shellAt(words[0] ?? recordedCommit()), settled === undefined ? "" : readFileSync(settled, "utf8"), (path) => (existsSync(join(ROOT, path)) ? readFileSync(join(ROOT, path), "utf8") : undefined));
  for (const [path, text] of files) {
    mkdirSync(dirname(join(ROOT, path)), { recursive: true });
    writeFileSync(join(ROOT, path), text);
  }
  process.stdout.write(`${functions} functions and ${fields} fields in ${files.size} files\n`);
  if (differs.length > 0) {
    process.stderr.write(`${differs.length} declarations are other than the shell's now, and were left:\n${differs.join("\n")}\n`);
    process.exitCode = 1;
  }
}
