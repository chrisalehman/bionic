// Writes the table every declaration of the translation is made from: one row for each function of the shipped shell, and
// one for each variable that outlives a call: its functions share it, or one of them finds it again.
//   bun tools/ts/table.ts <folder> [--commit <sha>] [--settled <file>]
// It reads the shell as git holds it at the commit tools/record/COMMIT names, or the one given, so the tree may hold
// anything. Nothing of the shell is run: a parser reads it, a walk follows each function in the order the shell runs it, and a
// join carries what a function does to the functions that call it until nothing changes.
// A cell the text does not settle holds "?". A person reads the function and writes the answer in the settled file, one cell
// a line: file, function, the sum of its text, column, what the tool read, the answer, who settled it, why. A line whose
// function has another text by now, or of which the tool now reads another thing, is refused by name and not applied: it is
// read again. Where a function does another thing for one word of its first argument, the answer to `answers` says so after its
// own: `prints,exit; with exit2: exit`. The row keeps the first part, and a caller that gives that word is judged by the second.
import { createHash } from "node:crypto";
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileAt, filesAt, recordedCommit } from "./recorded.ts";

// ---- the shell's text as a tree

type Part =
  | { readonly k: "text" | "single"; readonly v: string }
  | { readonly k: "double"; readonly parts: readonly Part[] }
  | { readonly k: "param"; readonly name: string; readonly length: boolean; readonly indirect: boolean; readonly index: Sum | undefined; readonly offset: string; readonly op: string; readonly words: readonly Word[]; readonly sums: readonly Sum[] }
  | { readonly k: "subst" | "proc"; readonly body: readonly Stmt[] }
  | { readonly k: "sum"; readonly x: Sum };
interface Word { readonly parts: readonly Part[]; readonly line: number }
/** Arithmetic. */
type Sum =
  | { readonly k: "word"; readonly w: Word }
  | { readonly k: "two"; readonly op: number; readonly x: Sum; readonly y: Sum }
  | { readonly k: "one"; readonly op: number; readonly x: Sum };
interface Assign { readonly name: string; readonly add: boolean; readonly naked: boolean; readonly index: Sum | undefined; readonly value: Word | undefined; readonly list: readonly Word[] | undefined }
interface Redir { readonly op: string; readonly n: number | undefined; readonly word: Word; readonly here: Word | undefined }
type Command =
  | { readonly k: "simple"; readonly assigns: readonly Assign[]; readonly args: readonly Word[] }
  | { readonly k: "declare"; readonly how: string; readonly args: readonly Assign[] }
  | { readonly k: "if"; readonly cond: readonly Stmt[]; readonly then: readonly Stmt[]; readonly other: Command | undefined }
  | { readonly k: "while"; readonly until: boolean; readonly cond: readonly Stmt[]; readonly body: readonly Stmt[] }
  | { readonly k: "for"; readonly name: string; readonly items: readonly Word[] | undefined; readonly sums: readonly Sum[]; readonly body: readonly Stmt[] }
  | { readonly k: "case"; readonly word: Word; readonly arms: readonly { readonly patterns: readonly Word[]; readonly body: readonly Stmt[] }[] }
  | { readonly k: "block" | "subshell"; readonly body: readonly Stmt[] }
  | { readonly k: "function"; readonly name: string; readonly body: Stmt }
  | { readonly k: "two"; readonly op: "&&" | "||" | "|"; readonly x: Stmt; readonly y: Stmt }
  | { readonly k: "test"; readonly words: readonly Word[]; readonly names: readonly Word[] }
  | { readonly k: "sums"; readonly sums: readonly Sum[] };
interface Stmt { readonly cmd: Command | undefined; readonly not: boolean; readonly background: boolean; readonly redirs: readonly Redir[]; readonly line: number; readonly last: number }

// The parser is a Go program made into JavaScript and carries no types, so each field is looked at before it is used. Its
// operators are numbers.
const REDIRS = new Map([[54, ">"], [55, ">>"], [56, "<"], [57, "<>"], [58, "<&"], [59, ">&"], [60, ">|"], [61, "<<"], [62, "<<"], [63, "<<<"], [64, "&>"], [65, "&>"]]);
const SHELL_OPS = new Map<number, "&&" | "||" | "|">([[10, "&&"], [11, "||"], [12, "|"], [13, "|"]]);
const EXPANSIONS = new Map([[68, "+"], [69, ":+"], [70, "-"], [71, ":-"], [72, "?"], [73, ":?"], [74, "="], [75, ":="]]);
const SUM_SETS = (op: number): boolean => op === 74 || (op >= 44 && op <= 53);
const SUM_STEPS = (op: number): boolean => op === 36 || op === 37;
const TEST_NAMED = 110;

type Bag = Readonly<Record<string, unknown>>;
type Call = (...given: unknown[]) => unknown;
const isBag = (v: unknown): v is Bag => (typeof v === "object" || typeof v === "function") && v !== null;
const isCall = (v: unknown): v is Call => typeof v === "function";
function bag(v: unknown): Bag {
  if (!isBag(v)) throw new Error(`the parser gave ${String(v)} where a node was expected`);
  return v;
}
function call(owner: Bag, name: string, ...given: unknown[]): unknown {
  const f = owner[name];
  if (!isCall(f)) throw new Error(`the parser has no ${name}`);
  return f.apply(owner, given);
}
const list = (v: unknown): readonly unknown[] => (Array.isArray(v) ? v : []);
const text = (v: unknown): string => (typeof v === "string" ? v : "");
const number = (v: unknown): number => (typeof v === "number" ? v : -1);

const PARSER: string = "mvdan-sh";
const loaded: unknown = await import(PARSER);
const SYNTAX = bag(bag(bag(loaded)["default"])["syntax"]);
const kindOf = (v: unknown): string => text(call(SYNTAX, "NodeType", v));
const lineOf = (v: Bag, end: "Pos" | "End"): number => number(call(bag(call(v, end)), "Line"));

/** The one export whose variable's name is built is read as a plain command: the parser refuses the form. */
const EXPORT_BUILT = "eXport";

export function parse(source: string, file: string): readonly Stmt[] {
  let whole = source;
  for (;;) {
    try {
      return list(bag(call(bag(call(SYNTAX, "NewParser")), "Parse", whole, file))["Stmts"]).map(toStmt);
    } catch (error) {
      const said = isBag(error) && isCall(error["Error"]) ? text(call(error, "Error")) : String(error);
      const at = /:(\d+):\d+: invalid var name$/.exec(said)?.[1];
      const upTo = at === undefined ? -1 : whole.split("\n").slice(0, Number(at)).join("\n").lastIndexOf("export ");
      if (upTo < 0) throw new Error(`${file} cannot be read: ${said}`);
      whole = `${whole.slice(0, upTo)}${EXPORT_BUILT}${whole.slice(upTo + EXPORT_BUILT.length)}`;
    }
  }
}

function toStmt(v: unknown): Stmt {
  const n = bag(v);
  return {
    cmd: isBag(n["Cmd"]) ? toCommand(n["Cmd"]) : undefined, not: n["Negated"] === true, background: n["Background"] === true,
    redirs: list(n["Redirs"]).map(toRedir), line: lineOf(n, "Pos"), last: lineOf(n, "End"),
  };
}
const toStmts = (v: unknown): readonly Stmt[] => list(v).map(toStmt);
const maybe = <T>(v: unknown, to: (v: Bag) => T): T | undefined => (isBag(v) ? to(v) : undefined);
const named = (v: unknown): string => (isBag(v) ? text(v["Value"]) : "");

function toRedir(v: unknown): Redir {
  const n = bag(v);
  const digits = named(n["N"]);
  return { op: REDIRS.get(number(n["Op"])) ?? "?", n: digits === "" ? undefined : Number(digits), word: toWord(n["Word"]), here: maybe(n["Hdoc"], toWord) };
}
function toAssign(v: unknown): Assign {
  const n = bag(v);
  return {
    name: named(n["Name"]), add: n["Append"] === true, naked: n["Naked"] === true, index: maybe(n["Index"], toSum), value: maybe(n["Value"], toWord),
    list: maybe(n["Array"], (a) => list(a["Elems"]).map((one) => toWord(bag(one)["Value"]))),
  };
}
function toCommand(n: Bag): Command {
  const kind = kindOf(n);
  switch (kind) {
    case "CallExpr": return { k: "simple", assigns: list(n["Assigns"]).map(toAssign), args: list(n["Args"]).map(toWord) };
    case "DeclClause": return { k: "declare", how: named(n["Variant"]), args: list(n["Args"]).map(toAssign) };
    case "IfClause": return { k: "if", cond: toStmts(n["Cond"]), then: toStmts(n["Then"]), other: maybe(n["Else"], (e) => (list(e["Cond"]).length === 0 ? { k: "block", body: toStmts(e["Then"]) } : toCommand(e))) };
    case "WhileClause": return { k: "while", until: n["Until"] === true, cond: toStmts(n["Cond"]), body: toStmts(n["Do"]) };
    case "ForClause": {
      const loop = bag(n["Loop"]);
      const body = toStmts(n["Do"]);
      if (kindOf(loop) !== "WordIter") return { k: "for", name: "", items: undefined, sums: ["Init", "Cond", "Post"].flatMap((one) => maybe(loop[one], toSum) ?? []), body };
      return { k: "for", name: named(loop["Name"]), items: list(loop["Items"]).map(toWord), sums: [], body };
    }
    case "CaseClause": return { k: "case", word: toWord(n["Word"]), arms: list(n["Items"]).map((one) => ({ patterns: list(bag(one)["Patterns"]).map(toWord), body: toStmts(bag(one)["Stmts"]) })) };
    case "Block": return { k: "block", body: toStmts(n["Stmts"]) };
    case "Subshell": return { k: "subshell", body: toStmts(n["Stmts"]) };
    case "FuncDecl": return { k: "function", name: named(n["Name"]), body: toStmt(n["Body"]) };
    case "BinaryCmd": return { k: "two", op: SHELL_OPS.get(number(n["Op"])) ?? "|", x: toStmt(n["X"]), y: toStmt(n["Y"]) };
    case "TimeClause": return { k: "block", body: n["Stmt"] === null ? [] : [toStmt(n["Stmt"])] };
    case "TestClause": {
      const words: Word[] = [];
      const names: Word[] = [];
      const visit = (one: unknown, name: boolean): void => {
        if (!isBag(one)) return;
        if (kindOf(one) === "Word") (name ? names : words).push(toWord(one));
        else for (const side of ["X", "Y"]) visit(one[side], number(one["Op"]) === TEST_NAMED);
      };
      visit(n["X"], false);
      return { k: "test", words, names };
    }
    case "ArithmCmd": return { k: "sums", sums: [toSum(n["X"])] };
    case "LetClause": return { k: "sums", sums: list(n["Exprs"]).map(toSum) };
    default: throw new Error(`a form the table does not know: ${kind}`);
  }
}
function toSum(v: unknown): Sum {
  const n = bag(v);
  switch (kindOf(n)) {
    case "BinaryArithm": return { k: "two", op: number(n["Op"]), x: toSum(n["X"]), y: toSum(n["Y"]) };
    case "UnaryArithm": return { k: "one", op: number(n["Op"]), x: toSum(n["X"]) };
    case "ParenArithm": return toSum(n["X"]);
    default: return { k: "word", w: toWord(n) };
  }
}
function toWord(v: unknown): Word {
  const n = bag(v);
  return { parts: list(n["Parts"]).map(toPart), line: list(n["Parts"]).length === 0 ? 0 : lineOf(n, "Pos") };
}
function toPart(v: unknown): Part {
  const n = bag(v);
  const kind = kindOf(n);
  switch (kind) {
    case "Lit": return { k: "text", v: text(n["Value"]).replace(/\\\n/g, "") };
    case "SglQuoted": return { k: "single", v: n["Dollar"] === true ? text(n["Value"]).replace(/\\n/g, "\n").replace(/\\t/g, "\t") : text(n["Value"]) };
    case "DblQuoted": return { k: "double", parts: list(n["Parts"]).map(toPart) };
    case "CmdSubst": return { k: "subst", body: toStmts(n["Stmts"]) };
    case "ProcSubst": return { k: "proc", body: toStmts(n["Stmts"]) };
    case "ArithmExp": return { k: "sum", x: toSum(n["X"]) };
    case "ExtGlob": return { k: "text", v: named(n["Pattern"]) };
    case "ParamExp": {
      const cut = maybe(n["Slice"], (s) => ["Offset", "Length"].flatMap((one) => maybe(s[one], toSum) ?? []));
      const change = maybe(n["Repl"], (r) => ["Orig", "With"].flatMap((one) => maybe(r[one], toWord) ?? []));
      const more = isBag(n["Exp"]) ? n["Exp"] : undefined;
      const first = cut?.[0];
      return {
        k: "param", name: named(n["Param"]), length: n["Length"] === true, indirect: n["Excl"] === true, index: maybe(n["Index"], toSum),
        offset: first?.k === "word" ? plain(first.w) ?? "?" : first === undefined ? "" : "?",
        op: more === undefined ? "" : EXPANSIONS.get(number(more["Op"])) ?? "cut",
        words: [...(change ?? []), ...(more === undefined ? [] : maybe(more["Word"], (w) => [toWord(w)]) ?? [])], sums: cut ?? [],
      };
    }
    default: throw new Error(`a form the table does not know: ${kind}`);
  }
}

/** A word's text where nothing in it is worked out when it runs. */
function plain(w: Word): string | undefined {
  let out = "";
  const add = (parts: readonly Part[]): boolean => parts.every((one) => {
    if (one.k === "double") return add(one.parts);
    if (one.k !== "text" && one.k !== "single") return false;
    out += one.k === "text" ? one.v.replace(/\\(.)/gs, "$1") : one.v;
    return true;
  });
  return add(w.parts) ? out : undefined;
}
/** The one part of a word that is nothing but that part, quoted or not. */
function lone(w: Word): Part | undefined {
  const [first, ...rest] = w.parts;
  if (first === undefined || rest.length > 0) return undefined;
  if (first.k !== "double") return first;
  return first.parts.length === 1 ? first.parts[0] : undefined;
}

// ---- what one function does, by its own text

/** Where a stream of the function goes: its own output, errors or input, or a place its caller does not see. */
type Where = "out" | "err" | "in" | "gone";
/** How its caller runs a call: by what stands nearest around it, but a `$( )` or a `<( )` around that is what is named. */
type How = "direct" | "$()" | "pipe" | "<()" | "()" | "&" | "trap" | "bash -c";
type Sure = "yes" | "no" | "?";
const either = (a: Sure, b: Sure): Sure => (a === "yes" || b === "yes" ? "yes" : a === "?" || b === "?" ? "?" : "no");

/** One value a status can have: a number, an outside program's own, a call's, what ended a call, or a variable's. */
type Item =
  | { readonly k: "number"; readonly n: number }
  | { readonly k: "outside" }
  | { readonly k: "unknown" }
  | { readonly k: "call" | "end"; readonly site: Site; readonly not0: boolean }
  | { readonly k: "value"; readonly v: Value };
/** What a variable or a word can hold, as far as a status or the name of a function goes. */
type Value =
  | { readonly k: "text"; readonly v: string }
  | { readonly k: "param" | "params"; readonly i: number }
  | { readonly k: "status"; readonly items: readonly Item[] }
  | { readonly k: "name"; readonly name: string }
  /** A text a `$( )` gave with a status written at its end, and a text cut out of a variable's. */
  | { readonly k: "said"; readonly items: readonly Item[] }
  | { readonly k: "cut"; readonly name: string }
  | { readonly k: "built"; readonly before: string; readonly middle: readonly Value[]; readonly after: string; readonly pieces: readonly Piece[] }
  | { readonly k: "unknown"; readonly pieces?: readonly Piece[] };

type Piece = { readonly k: "text"; readonly v: string } | { readonly k: "name"; readonly name: string } | { readonly k: "param"; readonly i: number } | { readonly k: "made" | "unknown" };
/** An awk program, judged once the variables pasted into it are known. */
interface Awk { readonly pieces: readonly Piece[]; readonly out: Where; readonly input: Where; readonly files: boolean; readonly asks: readonly Ask[]; readonly line: number }
/** A file its caller names, by one argument or by all from one on: named `-`, or none named of all, it is the function's own input. */
interface Ask { readonly i: number; readonly rest: boolean }

type Arg = ({ readonly k: "text"; readonly v: string } | { readonly k: "param" | "rest"; readonly i: number } | { readonly k: "other" }) & { readonly pieces: readonly Piece[]; readonly values: readonly Value[] };
interface Site {
  readonly by: Fn;
  readonly line: number;
  readonly order: number;
  /** The function named, or what the variable in its place can hold. */
  readonly target: string | readonly Value[];
  readonly args: readonly Arg[];
  readonly how: How;
  /** A `$( )` stands around it. */
  readonly captured: boolean;
  /** What it sets is lost. */
  readonly lost: boolean;
  readonly loop: boolean;
  readonly out: Where;
  readonly err: Where;
  readonly input: Where;
  readonly given: readonly string[];
  readonly locals: ReadonlyMap<string, boolean>;
  /** Its caller reads its status. */
  tested: boolean;
  to: readonly Fn[];
}
/** What a brief function stands among: the calls of its subshell, those after the first `from` made once it is there. */
interface Brief { readonly calls: readonly Site[]; readonly from: number }
/** What a walk must know of a function it meets a call of: whether the call comes back, and which arguments name a variable it sets. */
interface Called { readonly back: boolean; readonly outs: ReadonlySet<number> }
interface Use { readonly name: string; readonly line: number; readonly order: number }
interface Set1 extends Use { readonly values: readonly Value[]; readonly list: boolean; readonly sum: boolean; readonly maybeLocal: boolean; readonly exported: boolean; readonly unset: boolean }

export interface Fn {
  readonly file: string;
  /** Empty for the file's own lines, which are no function and have no row. */
  readonly name: string;
  readonly first: number;
  readonly last: number;
  readonly outer: Fn | undefined;
  /** It stands in a `( )` or `$( )`: it takes another's place there and nowhere else. */
  readonly brief: Brief | undefined;
  highest: number;
  allFrom: number;
  ownPrints: Sure;
  ownErrs: Sure;
  ownReads: Sure;
  ownEnds: boolean;
  /** No way through it comes back. */
  always: boolean;
  readonly awks: Awk[];
  /** The arguments that name a variable it sets for its caller. */
  readonly outs: Set<number>;
  readonly asks: Ask[];
  readonly sites: Site[];
  readonly status: Item[];
  readonly ended: Item[];
  readonly sets: Set1[];
  readonly reads: Use[];
  readonly readFirst: Set<string>;
  readonly everRead: Map<string, number>;
  readonly values: Map<string, Value[]>;
  readonly given: Set<string>;
  /** The names it declares its own. */
  readonly mine: Set<string>;
  /** The libraries it loads, each with the first line that loads it. */
  readonly loads: Map<string, number>;
  /** What it does with time: `sleep`, `wait` for a program it started, and `&` where it starts one. What a part it started waits for is that part's. */
  readonly waits: Set<string>;
  /** The arguments whose absence it tells from an empty text, by `${2+x}`, `${2-word}` or `$#`; for `$#` that is 0. */
  readonly tellsAbsent: Set<number>;
  readonly notes: Set<string>;
}

// What bash itself provides. HOME, PATH and TMPDIR are the environment's and stay.
const BASH_OWN = /^(BASH\w*|PWD|OLDPWD|IFS|RANDOM|SECONDS|LINENO|PPID|UID|EUID|HOSTNAME|OSTYPE|MACHTYPE|HOSTTYPE|REPLY|FUNCNAME|OPTARG|OPTIND|OPTERR|PIPESTATUS|SHLVL|DIRSTACK|GROUPS|COLUMNS|LINES|SHELLOPTS|TIMEFORMAT|_)$/;
const SPECIAL = /^([0-9]+|[@*#?$!_-])$/;

/** How each outside program is taken: whether it writes to its output, and which of its options take a value. */
const QUIET = new Set("mkdir mv rm cp touch chmod ln sleep rmdir wait true false kill tee disown cmp /usr/bin/true".split(" "));
const TELLS = new Set(["cat", "head", "tail", "cut", "sort", "tr", "wc", "paste", "uniq", "comm", "fold", "sed", "date", "basename", "dirname", "ls", "find", "stat", "ps", "pgrep", "uname", "readlink", "diff", "shasum", "sha256sum", "cksum", "od", "df", "du", "seq", "lsof", "memory_pressure", "sysctl", "nproc", "mktemp", "pwd", "times", "compgen", "jq", "perl", "npm", "claude", "gh", "uv", "brew", "pnpm", "notebooklm", "bash", "/bin/bash", "sh", "/bin/sh", "curl", "dd", "tar", "xargs", "/usr/bin/strings", "/home/linuxbrew/.linuxbrew/bin/brew", "apt-get", "awk", "echo", "printf", "type", "umask", "jobs"]);
/** Readers of standard input when no file is named: the options that take a value, and the operands before the files. */
const FILTERS = new Map<string, readonly [string, number]>([
  ["cat", ["", 0]], ["head", ["nc", 0]], ["tail", ["nc", 0]], ["cut", ["dfcb", 0]], ["sort", ["tkoT", 0]], ["tr", ["", 9]], ["wc", ["", 0]], ["paste", ["d", 0]], ["uniq", ["", 0]],
  ["fold", ["w", 0]], ["sed", ["ef", 1]], ["grep", ["efmABC", 1]], ["cksum", ["", 0]], ["shasum", ["a", 0]], ["sha256sum", ["", 0]], ["od", ["ANtj", 0]], ["tee", ["", 9]], ["xargs", ["PnI", 9]],
]);
const GIT_QUIET = /^(add|branch -\S*D|check-ref-format|check-ignore .*-q|checkout .*-q|clean .*-\w*q|clone .*-q|commit .*-\w*q|cat-file -e|diff .*--quiet|diff-index .*--quiet|fetch .*-(q|-quiet)|grep .*-\w*q|init .*-q|merge-base --is-ancestor|push .*-(q|-quiet)|read-tree|reset .*-q|show-ref .*--quiet|update-index|update-ref|worktree (add|remove|prune)|symbolic-ref (-\S+ )*\S+ \S+$|config (-\S+ )*\S+ \S+$|remote (set-url|add))/;
/** Words that name a function to ask whether it is loaded, or to load it. They do not run it. */
const MARKERS = new Set(["bionic_need", "poker_need", "wall_libs"]);

/** What is known on one way through a program: the names surely local and surely set, and the arguments gone. */
interface Known { readonly locals: ReadonlyMap<string, boolean>; readonly written: ReadonlySet<string>; readonly shift: number; readonly replaced: boolean }
interface Frame { readonly returns: Item[]; readonly ended: Item[]; readonly sites: Site[] }
const ZERO: readonly Item[] = [{ k: "number", n: 0 }];
const YES_NO: readonly Item[] = [{ k: "number", n: 0 }, { k: "number", n: 1 }];
const OUTSIDE: readonly Item[] = [{ k: "outside" }];
/** The status a function starts with is that of what ran before it was called: a trap's function reads its program's. */
const BEFORE: readonly Item[] = [{ k: "unknown" }];
const not0 = (items: readonly Item[]): readonly Item[] => items.flatMap((one): Item[] => (one.k === "number" ? (one.n === 0 ? [] : [one]) : one.k === "call" ? [{ ...one, not0: true }] : [one]));

/** Follows the text of one file in the order the shell runs it. */
class Walk {
  readonly found: Fn[] = [];
  private fn: Fn;
  private order = 0;
  private fds: ReadonlyMap<number, Where> = new Map<number, Where>([[0, "in"], [1, "out"], [2, "err"]]);
  /** The text the command is fed by a here-document, where nothing in it is worked out. */
  private here: string | undefined;
  private how: How = "direct";
  private captured = false;
  private lost = false;
  /** Inside something started with `&`: it goes on beside the function. */
  private beside = false;
  private loop = 0;
  private shift = 0;
  /** `set --` put other words in the place of the arguments. */
  private replaced = false;
  private alive = true;
  private last: readonly Item[] = ZERO;
  private frame: Frame = { returns: [], ended: [], sites: [] };
  /** Whether each name is surely local by now, or only on some ways here. */
  private locals: ReadonlyMap<string, boolean> = new Map();
  private written: ReadonlySet<string> = new Set();
  private breaks = false;
  /** What is known where the statement just followed succeeded, when that is more than is known after it. */
  private onTrue: Known | undefined;
  /** The status the last printf wrote. */
  private told: readonly Item[] | undefined;

  private readonly file: string;
  private readonly names: ReadonlySet<string>;
  private readonly about: (name: string, from: Fn) => Called;

  constructor(file: string, body: readonly Stmt[], names: ReadonlySet<string>, about: (name: string, from: Fn) => Called) {
    this.file = file;
    this.names = names;
    this.about = about;
    this.fn = this.start("", 1, body.at(-1)?.last ?? 1, undefined, undefined);
    this.stmts(body);
    this.close();
  }

  private start(name: string, first: number, last: number, outer: Fn | undefined, brief: Brief | undefined): Fn {
    const fn: Fn = {
      file: this.file, name, first, last, outer, brief, highest: 0, allFrom: 0, ownPrints: "no", ownErrs: "no", ownReads: "no", ownEnds: false, always: false, awks: [], outs: new Set(), asks: [], sites: [], status: [],
      ended: [], sets: [], reads: [], readFirst: new Set(), everRead: new Map(), values: new Map(), given: new Set(), mine: new Set(), loads: new Map(), waits: new Set(), tellsAbsent: new Set(), notes: new Set(),
    };
    this.found.push(fn);
    return fn;
  }
  private close(): void {
    this.fn.status.push(...this.frame.returns, ...(this.alive ? this.last : []));
    this.fn.ended.push(...this.frame.ended, ...this.frame.sites.map((site): Item => ({ k: "end", site, not0: false })));
    this.fn.always = !this.alive && this.frame.returns.length === 0;
  }

  private define(name: string, body: Stmt, first: number): void {
    const kept = { fn: this.fn, fds: this.fds, how: this.how, captured: this.captured, lost: this.lost, beside: this.beside, loop: this.loop, shift: this.shift, replaced: this.replaced, alive: this.alive, frame: this.frame, locals: this.locals, written: this.written, breaks: this.breaks };
    this.fn = this.start(name, first, body.last, kept.fn, kept.lost ? { calls: kept.frame.sites, from: kept.frame.sites.length } : undefined);
    this.fds = new Map<number, Where>([[0, "in"], [1, "out"], [2, "err"]]);
    this.how = "direct";
    this.captured = false;
    this.lost = false;
    this.beside = false;
    this.loop = 0;
    this.shift = 0;
    this.replaced = false;
    this.alive = true;
    this.last = BEFORE;
    this.frame = { returns: [], ended: [], sites: [] };
    this.locals = new Map();
    this.written = new Set();
    this.stmt(body);
    this.close();
    Object.assign(this, kept);
    this.last = ZERO;
  }

  // -- the parts of a program

  private stmts(body: readonly Stmt[]): void {
    // Nothing after an end is run, but a function written there is still one of the file's.
    for (const one of body) if (this.alive || one.cmd?.k === "function") this.stmt(one);
  }
  private stmt(one: Stmt): void {
    const { cmd } = one;
    this.onTrue = undefined;
    if (cmd?.k === "function") { this.define(cmd.name, cmd.body, one.line); return; }
    const kept = this.fds;
    const bare = cmd?.k === "simple" && cmd.args.length === 1 && cmd.args[0] !== undefined && plain(cmd.args[0]) === "exec";
    this.here = undefined;
    this.redirect(one.redirs);
    if (one.background) {
      this.fn.waits.add("&");
      this.apart("&", () => { if (cmd !== undefined) this.command(cmd, one); });
      this.last = ZERO;
    } else if (cmd !== undefined) this.command(cmd, one);
    else this.last = ZERO;
    if (!bare) this.fds = kept;
    if ((cmd?.k !== "two" && cmd?.k !== "block") || one.background || one.not) this.onTrue = undefined;
    if (one.not) {
      this.test(this.last);
      this.last = YES_NO;
    }
  }
  /** A part of the program in a process of its own: what it sets, and its end, stay in it. Gives its status. */
  private apart(how: How, run: () => void): readonly Item[] {
    const kept = { how: this.how, captured: this.captured, lost: this.lost, beside: this.beside, frame: this.frame, locals: this.locals, written: this.written, fds: this.fds, alive: this.alive, shift: this.shift, replaced: this.replaced };
    const frame: Frame = { returns: [], ended: [], sites: [] };
    if (this.how !== "$()" && this.how !== "<()") this.how = how;
    this.captured = this.captured || how === "$()";
    this.lost = true;
    this.beside = this.beside || how === "&";
    this.frame = frame;
    this.alive = true;
    run();
    const own = [...(this.alive ? this.last : []), ...frame.returns, ...frame.ended, ...frame.sites.map((site): Item => ({ k: "end", site, not0: false }))];
    Object.assign(this, kept);
    return own;
  }
  private test(items: readonly Item[]): void {
    for (const one of items) {
      if (one.k === "call") one.site.tested = true;
      if (one.k === "value" && one.v.k === "status") this.test(one.v.items);
    }
  }
  private knownNow(): Known { return { locals: this.locals, written: this.written, shift: this.shift, replaced: this.replaced }; }
  /** Runs each way through a branch from the same start, and joins those that go on. */
  private ways(runs: readonly (() => void)[], also: readonly Item[] | undefined, alsoKnown?: Known): void {
    const before = { ...this.knownNow(), last: this.last };
    const ends: Known[] = also === undefined ? [] : [alsoKnown ?? before];
    const said: Item[] = [...(also ?? [])];
    for (const run of runs) {
      Object.assign(this, before);
      this.alive = true;
      run();
      if (!this.alive) continue;
      ends.push(this.knownNow());
      said.push(...this.last);
    }
    this.alive = ends.length > 0;
    this.last = said;
    const [first, ...rest] = ends;
    if (first === undefined) { Object.assign(this, before); return; }
    this.locals = first.locals;
    this.written = first.written;
    this.shift = Math.max(...ends.map((one) => one.shift));
    this.replaced = ends.every((one) => one.replaced);
    for (const one of rest) {
      if (one.locals !== this.locals) {
        const mine = this.locals;
        this.locals = new Map([...mine.keys(), ...one.locals.keys()].map((name) => [name, mine.get(name) === true && one.locals.get(name) === true]));
      }
      if (one.written !== this.written) this.written = new Set([...this.written].filter((name) => one.written.has(name)));
    }
  }

  private command(cmd: Exclude<Command, { k: "function" }> | Command, at: Stmt): void {
    switch (cmd.k) {
      case "simple": this.simple(cmd.assigns, cmd.args, at); return;
      case "declare": this.declare(cmd.how, cmd.args); return;
      case "block": this.stmts(cmd.body); if (cmd.body.length === 0) this.last = ZERO; return;
      case "subshell": this.last = this.apart("()", () => this.stmts(cmd.body)); return;
      case "if": {
        this.stmts(cmd.cond);
        if (!this.alive) return;
        this.test(this.last);
        const asked = this.last;
        const yes = this.onTrue;
        this.ways([
          () => { Object.assign(this, yes); this.last = ZERO; this.stmts(cmd.then); },
          ...(cmd.other === undefined ? [] : [() => { this.last = not0(asked); if (cmd.other !== undefined) this.command(cmd.other, at); }]),
        ], cmd.other === undefined ? ZERO : undefined);
        return;
      }
      case "while": {
        this.loop += 1;
        const outerBreaks = this.breaks;
        this.breaks = false;
        this.stmts(cmd.cond);
        this.test(this.last);
        const forever = !cmd.until && cmd.cond.length === 1 && isAlways(cmd.cond[0]);
        const returned = this.alive;
        const yes = this.onTrue;
        if (returned) this.ways([() => { Object.assign(this, yes); this.last = ZERO; this.stmts(cmd.body); }], ZERO);
        if (forever && !this.breaks) this.alive = false;
        else this.alive = returned;
        this.breaks = outerBreaks;
        this.loop -= 1;
        return;
      }
      case "for": {
        this.loop += 1;
        const outerBreaks = this.breaks;
        for (const one of cmd.items ?? []) this.word(one);
        if (cmd.name !== "" && cmd.items?.length === 0) this.all(1);
        for (const one of cmd.sums) this.sum(one);
        const before = this.knownNow();
        if (cmd.name !== "") this.set(cmd.name, (cmd.items ?? []).flatMap((one) => this.valuesOf(one)).map((v): Value => (v.k === "param" ? { k: "params", i: v.i } : v)), {});
        // A list with a fixed word in it is not empty. Any other may be, and then the name keeps what it held.
        this.ways([() => { this.last = ZERO; this.stmts(cmd.body); }], ZERO, cmd.items?.some((one) => plain(one) !== undefined) === true ? undefined : before);
        this.breaks = outerBreaks;
        this.loop -= 1;
        return;
      }
      case "case": {
        this.word(cmd.word);
        for (const arm of cmd.arms) for (const one of arm.patterns) this.word(one);
        const asked = this.last;
        const whole = cmd.arms.some((arm) => arm.patterns.some((one) => plain(one) === "*"));
        this.ways(cmd.arms.map((arm) => () => { this.last = arm.body.length === 0 ? ZERO : asked; this.stmts(arm.body); }), whole ? undefined : ZERO);
        return;
      }
      case "two": {
        if (cmd.op === "|") {
          const left = this.apart("pipe", () => { this.fds = new Map([...this.fds, [1, "gone"]]); this.stmt(cmd.x); });
          const right = this.apart("pipe", () => { this.fds = new Map([...this.fds, [0, "gone"]]); this.stmt(cmd.y); });
          // Under pipefail the first part's failure is the pipe's, and the same function runs with and without it.
          this.last = [...right, ...not0(left)];
          return;
        }
        this.stmt(cmd.x);
        if (!this.alive) return;
        this.test(this.last);
        const asked = this.last;
        const and = cmd.op === "&&";
        const yes = this.onTrue;
        let both: Known | undefined;
        this.ways([() => {
          if (and) Object.assign(this, yes);
          this.last = and ? ZERO : not0(asked);
          this.stmt(cmd.y);
          both = this.onTrue ?? this.knownNow();
        }], and ? not0(asked) : ZERO, and ? undefined : yes);
        this.onTrue = and && this.alive ? both : undefined;
        return;
      }
      case "test":
        for (const one of cmd.words) this.word(one);
        for (const one of cmd.names) { const name = plain(one); if (name !== undefined) this.read(name.replace(/\[.*/, "")); }
        this.last = YES_NO;
        return;
      case "sums":
        for (const one of cmd.sums) this.sum(one);
        this.last = YES_NO;
        return;
      case "function": this.define(cmd.name, cmd.body, at.line);
    }
  }

  // -- streams

  private redirect(redirs: readonly Redir[]): void {
    for (const { op, n, word, here } of redirs) {
      this.word(word);
      if (here !== undefined) this.word(here);
      // A quoted end word keeps the text as it stands, backslashes too.
      this.here = here === undefined ? undefined : word.parts.some((one) => one.k !== "text") ? here.parts.map((one) => (one.k === "text" ? one.v : "")).join("") : plain(here);
      const to = plain(word) ?? "?";
      const put = (fd: number, where: Where): void => { this.fds = new Map([...this.fds, [fd, where]]); };
      const of = (name: string): Where => (/^\d+$/.test(name) ? this.fds.get(Number(name)) ?? "gone" : "gone");
      if (op === "&>") { put(1, "gone"); put(2, "gone"); }
      else if (op === ">&") {
        if (n === undefined && !/^(\d+|-)$/.test(to) && to !== "?") { put(1, "gone"); put(2, "gone"); }
        else put(n ?? 1, of(to));
        if (/^[3-9]|^\d\d/.test(to) && this.fds.get(Number(to)) === undefined && (n ?? 1) === 1) this.fn.notes.add(`writes to stream ${to}`);
      } else if (op === ">" || op === ">>" || op === ">|") put(n ?? 1, to === "/dev/stderr" ? this.fds.get(2) ?? "err" : to === "/dev/stdout" ? this.fds.get(1) ?? "out" : "gone");
      else if (op === "<&") put(n ?? 0, of(to));
      else {
        if (op === "<" && (n ?? 0) === 0 && this.where(0) === "in") this.fn.asks.push(...this.asksOf([word]));
        put(n ?? 0, "gone");
      }
    }
  }
  private where(fd: number): Where { return this.fds.get(fd) ?? "gone"; }
  private prints(sure: Sure, sayWhy = ""): void {
    if (this.where(1) === "out") {
      this.fn.ownPrints = either(this.fn.ownPrints, sure);
      if (sure === "?" && sayWhy !== "") this.fn.notes.add(sayWhy);
    }
    if (this.where(1) === "err") this.fn.ownErrs = either(this.fn.ownErrs, sure);
  }
  private grumbles(): void {
    if (this.where(2) === "out") this.fn.ownPrints = "yes";
  }
  private takesInput(sure: Sure = "yes"): void {
    if (this.where(0) === "in") this.fn.ownReads = either(this.fn.ownReads, sure);
  }

  // -- names

  private read(name: string): void {
    if (name === "" || SPECIAL.test(name)) return;
    this.order += 1;
    this.fn.everRead.set(name, this.order);
    if (this.locals.get(name) === true) return;
    if (BASH_OWN.test(name)) return;
    if (!this.written.has(name)) this.fn.readFirst.add(name);
    if (this.lost && this.written.has(name) && !this.fn.sets.some((one) => one.name === name)) return;
    this.fn.reads.push({ name, line: 0, order: this.order });
  }
  private set(name: string, values: readonly Value[], more: { readonly list?: boolean; readonly sum?: boolean; readonly exported?: boolean; readonly unset?: boolean; readonly add?: boolean; readonly part?: boolean }): void {
    if (name === "" || SPECIAL.test(name)) return;
    this.order += 1;
    if (more.add === true) this.read(name);
    const known = this.fn.values.get(name) ?? [];
    this.fn.values.set(name, [...known, ...values]);
    // An element set leaves the list's others as they were.
    if (more.part !== true) this.written = new Set([...this.written, name]);
    const local = this.locals.get(name);
    if (local === true || this.lost || BASH_OWN.test(name)) return;
    this.fn.sets.push({ name, line: 0, order: this.order, values, list: more.list ?? false, sum: more.sum ?? false, maybeLocal: local === false, exported: more.exported ?? false, unset: more.unset ?? false });
  }
  private makeLocal(name: string): void {
    this.fn.mine.add(name);
    this.locals = new Map([...this.locals, [name, true]]);
  }
  private all(from: number): void {
    if (this.replaced) return;
    const at = from + this.shift;
    this.fn.allFrom = this.fn.allFrom === 0 ? at : Math.min(this.fn.allFrom, at);
  }
  private param(name: string, offset: string): void {
    if (this.replaced) return;
    if (name === "@" || name === "*") this.all(/^[1-9]$/.test(offset) ? Number(offset) : 1);
    else if (/^[1-9]\d*$/.test(name)) this.fn.highest = Math.max(this.fn.highest, Number(name) + this.shift);
  }

  private absent(p: Extract<Part, { readonly k: "param" }>): void {
    if (this.replaced) return;
    if (p.name === "#") this.fn.tellsAbsent.add(0);
    else if (/^[1-9]\d*$/.test(p.name) && (p.op === "+" || (/^[-?=]$/.test(p.op) && p.words.some((one) => plain(one) !== "")))) this.fn.tellsAbsent.add(Number(p.name) + this.shift);
  }

  // -- words

  private word(w: Word): void { for (const one of w.parts) this.part(one); }
  private part(p: Part): void {
    switch (p.k) {
      case "text": case "single": return;
      case "double": for (const one of p.parts) this.part(one); return;
      case "subst": this.last = this.apart("$()", () => { this.fds = new Map([...this.fds, [1, "gone"]]); this.stmts(p.body); }); return;
      case "proc": { const kept = this.last; this.apart("<()", () => { this.fds = new Map([...this.fds, [1, "gone"]]); this.stmts(p.body); }); this.last = kept; return; }
      case "sum": this.sum(p.x); return;
      case "param":
        if (p.name === "?") this.test(this.last);
        this.param(p.name, p.offset);
        this.absent(p);
        this.read(p.name);
        if (p.indirect) this.fn.notes.add(`reads a variable named by ${p.name}`);
        if (p.index !== undefined) this.sum(p.index);
        for (const one of p.sums) this.sum(one);
        for (const one of p.words) this.word(one);
        if (p.op === "=" || p.op === ":=") this.set(p.name, p.words.flatMap((one) => this.valuesOf(one)), {});
    }
  }
  private sum(x: Sum): void {
    if (x.k === "word") {
      const name = plain(x.w);
      if (name === undefined) this.word(x.w);
      else if (/^[A-Za-z_]\w*$/.test(name)) this.read(name);
      return;
    }
    if (x.k === "two") {
      const name = x.x.k === "word" ? plain(x.x.w) : undefined;
      if (SUM_SETS(x.op) && name !== undefined) {
        this.sum(x.y);
        this.set(name, [{ k: "unknown" }], { sum: true, add: x.op !== 74 });
        return;
      }
      this.sum(x.x);
      this.sum(x.y);
      return;
    }
    const name = x.x.k === "word" ? plain(x.x.w) : undefined;
    if (SUM_STEPS(x.op) && name !== undefined) this.set(name, [{ k: "unknown" }], { sum: true, add: true });
    else this.sum(x.x);
  }
  private valuesOf(w: Word): readonly Value[] {
    const said = plain(w);
    if (said !== undefined) return [{ k: "text", v: said }];
    const one = lone(w);
    if (one?.k === "param" && !one.length && !one.indirect && one.op !== "cut" && one.op !== "+" && one.op !== ":+" && (one.words.length === 0 || one.op !== "")) {
      const other = one.words.flatMap((v) => this.valuesOf(v));
      if (one.name === "?") return [{ k: "status", items: this.last }];
      if (one.name === "@" || one.name === "*") return this.replaced ? [{ k: "unknown" }] : [{ k: "param", i: this.shift + (/^[1-9]$/.test(one.offset) ? Number(one.offset) : 1) }];
      if (one.offset !== "") return [{ k: "unknown" }];
      if (/^[1-9]\d*$/.test(one.name)) return this.replaced ? [{ k: "unknown" }] : [{ k: "param", i: Number(one.name) + this.shift }, ...other];
      return [{ k: "name", name: one.name }, ...other];
    }
    if (one?.k === "param" && one.op === "cut") return [{ k: "cut", name: one.name }];
    const whole = w.parts.flatMap((p) => (p.k === "double" ? p.parts : [p]));
    const [first, last] = [whole[0], whole.at(-1)];
    if (whole.filter((p) => p.k !== "text" && p.k !== "single").length === 1 && (first?.k === "text" || last?.k === "text")) {
      const middle = whole.filter((p) => p.k !== "text" && p.k !== "single").flatMap((p) => this.valuesOf({ parts: [p], line: 0 }));
      return [{ k: "built", before: first?.k === "text" ? first.v : "", middle, after: whole.length > 1 && last?.k === "text" ? last.v : "", pieces: this.piecesOf(w) }];
    }
    return [one?.k === "param" ? { k: "unknown" } : { k: "unknown", pieces: this.piecesOf(w) }];
  }
  private argOf(w: Word): Arg {
    const values = this.valuesOf(w);
    const more = { pieces: this.piecesOf(w), values };
    const said = plain(w);
    if (said !== undefined) return { k: "text", v: said, ...more };
    const [only] = values;
    const one = lone(w);
    if (only?.k === "param") return { k: one?.k === "param" && (one.name === "@" || one.name === "*") ? "rest" : "param", i: only.i, ...more };
    if (only?.k === "name") {
      const held = (this.fn.values.get(only.name) ?? []).filter((v) => !(v.k === "text" && v.v === ""));
      const [value] = held;
      if (held.length === 1 && value?.k === "param") return { k: "param", i: value.i, ...more };
      if (held.length === 1 && value?.k === "text") return { ...value, ...more };
    }
    return { k: "other", ...more };
  }
  /** A word as the texts and the variables it is glued from. */
  private piecesOf(w: Word): readonly Piece[] {
    const pieces: Piece[] = [];
    const add = (parts: readonly Part[]): void => {
      for (const one of parts) {
        if (one.k === "double") add(one.parts);
        else if (one.k === "text" || one.k === "single") pieces.push({ k: "text", v: one.v });
        else if (one.k === "param" && one.op !== "+" && one.op !== ":+" && !one.length) {
          const [value] = this.valuesOf({ parts: [one], line: 0 });
          pieces.push(value?.k === "param" ? { k: "param", i: value.i } : value?.k === "name" ? { k: "name", name: value.name } : { k: "unknown" });
        } else pieces.push({ k: one.k === "subst" ? "made" : "unknown" });
      }
    };
    add(w.parts);
    return pieces;
  }

  // -- one command

  private declare(how: string, args: readonly Assign[]): void {
    const options = args.flatMap((one) => (one.name === "" && one.value !== undefined ? plain(one.value) ?? "" : ""));
    const has = (letter: string): boolean => options.some((one) => one.startsWith("-") && one.includes(letter));
    // The values are read before the declaration runs: `$?` in one is the status of the command before.
    const before = this.last;
    this.last = ZERO;
    if (how !== "export" && how !== "readonly" && (has("f") || has("F") || has("p"))) {
      for (const one of args) if (one.value !== undefined) this.word(one.value);
      this.prints("yes");
      this.last = YES_NO;
      return;
    }
    if (how === "export" && has("f")) return;
    if (how === "export" && has("p")) { this.prints("yes"); return; }
    this.last = before;
    for (const one of args) {
      if (one.name === "") continue;
      const values = this.assignValue(one);
      const mine = this.fn.name !== "" && how !== "export" && how !== "readonly";
      if (mine) this.makeLocal(one.name);
      if (one.naked) { if (how === "export") this.fn.sets.push({ name: one.name, line: 0, order: this.order, values: [], list: false, sum: false, maybeLocal: false, exported: true, unset: false }); else if (mine) this.fn.values.set(one.name, [...(this.fn.values.get(one.name) ?? [])]); continue; }
      this.set(one.name, values, { list: one.list !== undefined || has("a"), exported: how === "export", add: one.add });
    }
    this.last = ZERO;
  }
  private assignValue(one: Assign): readonly Value[] {
    if (one.index !== undefined) this.sum(one.index);
    if (one.list !== undefined) {
      const values = one.list.slice(0, 1).flatMap((w) => this.valuesOf(w));
      for (const w of one.list) this.word(w);
      return values;
    }
    if (one.value === undefined) return [{ k: "text", v: "" }];
    const values = this.valuesOf(one.value);
    this.told = undefined;
    this.word(one.value);
    return this.told !== undefined && lone(one.value)?.k === "subst" ? [{ k: "said", items: this.told }] : values;
  }

  private simple(assigns: readonly Assign[], args: readonly Word[], at: Stmt): void {
    const [head, ...rest] = args;
    if (head === undefined) {
      const before = this.last;
      this.last = ZERO;
      for (const one of assigns) {
        // `$?` in the value is the status of the command before.
        const kept = this.last;
        this.last = before;
        const values = this.assignValue(one);
        if (!holdsSubst(one)) this.last = kept;
        this.set(one.name, values, { list: one.list !== undefined || one.index !== undefined, add: one.add, part: one.index !== undefined });
      }
      return;
    }
    for (const one of assigns) this.assignValue(one);
    const name = plain(head);
    if (name === undefined) this.word(head);
    // The status the words themselves read is the one before this command.
    const before = this.last;
    if (name !== "trap") for (const one of rest) this.word(one);
    if (name === undefined) { this.dynamic(this.valuesOf(head), rest, assigns, at.line); return; }
    this.last = before;
    // The text of a new shell runs whether the shell is the command, or a word handed to one that starts it.
    const words = args.map((one) => plain(one) ?? "");
    const shell = words.findIndex((one, i) => /(^|\/)(ba)?sh$/.test(one) && words[i + 1] === "-c");
    if (shell >= 0) this.aside(words[shell + 2] ?? "", "bash -c");
    this.known(name, rest, assigns, at.line);
  }

  private site(target: string | readonly Value[], args: readonly Word[], assigns: readonly Assign[], line: number): Site {
    const { how } = this;
    this.order += 1;
    const site: Site = {
      by: this.fn, line, order: this.order, target, args: args.map((one) => this.argOf(one)), how, captured: this.captured, lost: this.lost, loop: this.loop > 0, out: this.where(1), err: this.where(2),
      input: this.where(0), given: assigns.map((one) => one.name), locals: this.locals, tested: false, to: [],
    };
    this.fn.sites.push(site);
    if (how !== "trap" && how !== "bash -c") this.frame.sites.push(site);
    return site;
  }
  private dynamic(values: readonly Value[], args: readonly Word[], assigns: readonly Assign[], line: number): void {
    const site = this.site(values, args, assigns, line);
    this.last = [{ k: "call", site, not0: false }];
  }
  private leave(items: readonly Item[]): void {
    this.frame.ended.push(...items);
    if (!this.lost) this.fn.ownEnds = true;
    this.alive = false;
  }

  private known(name: string, args: readonly Word[], assigns: readonly Assign[], line: number): void {
    const words = args.map((one) => plain(one));
    const first = words[0];
    const said = words.map((one) => one ?? "\u0000");
    switch (name) {
      case "return": case "exit": {
        const items: readonly Item[] = args[0] === undefined ? this.last : this.valuesOf(args[0]).map((v): Item => (v.k === "text" && /^\d+$/.test(v.v) ? { k: "number", n: Number(v.v) } : { k: "value", v }));
        if (args[0] === undefined) this.test(this.last);
        if (name === "exit") this.leave(items);
        else { this.frame.returns.push(...items); this.alive = false; }
        return;
      }
      case "break": case "continue": if (name === "break") this.breaks = true; this.last = ZERO; this.alive = false; return;
      case "shift":
        if (this.loop > 0) this.all(1);
        else if (!this.replaced) this.shift += first === undefined ? 1 : /^\d+$/.test(first) ? Number(first) : 0;
        this.last = YES_NO;
        return;
      case "set": if (first === "--" || (first !== undefined && !/^[-+]/.test(first))) this.replaced = true; this.last = ZERO; return;
      case ":": case "true": case "hash": case "builtin": this.last = ZERO; return;
      case "false": this.last = [{ k: "number", n: 1 }]; return;
      case "[": case "test": this.last = YES_NO; return;
      case "echo": this.prints("yes"); this.last = ZERO; return;
      case "printf":
        if (args.some((one) => { const it = lone(one); return it?.k === "param" && it.name === "?"; })) this.told = this.last;
        this.last = ZERO;
        if (first === "-v") {
          const to = words[1]?.replace(/\[.*/, "");
          if (to !== undefined) this.set(to, [{ k: "unknown" }], {});
          else {
            const values = args[1] === undefined ? [] : this.valuesOf(args[1]);
            for (const v of values.flatMap((one) => (one.k === "name" ? this.fn.values.get(one.name) ?? [] : [one]))) if (v.k === "param") this.fn.outs.add(v.i);
            this.fn.notes.add(`sets the variable named by ${values.map((v) => (v.k === "param" ? `$${v.i}` : v.k === "name" ? v.name : "a built name")).join("")}`);
          }
        } else this.prints("yes");
        return;
      case "read": {
        let list = false;
        // With no end of line to stop at, the one name takes the whole text.
        const whole = words.at(-2) === "" ? this.here : undefined;
        for (let i = 0; i < words.length; i++) {
          const one = words[i] ?? "";
          if (/^-\w*[dntpu]$/.test(one)) { if (one.endsWith("u")) list = list || false; i += 1; }
          else if (/^-\w*a$/.test(one)) list = true;
          else if (!one.startsWith("-")) this.set(one, [whole === undefined ? { k: "unknown" } : { k: "text", v: whole }], { list });
        }
        this.takesInput();
        this.last = YES_NO;
        return;
      }
      case "unset":
        if (first !== "-f") for (const one of words) if (one !== undefined && !one.startsWith("-")) this.set(one, [{ k: "text", v: "" }], { unset: true });
        this.last = ZERO;
        return;
      case "cd": case "kill": case "umask": case "ulimit": this.last = YES_NO; if (name === "umask" && first === undefined) this.prints("yes"); this.grumbles(); return;
      case "pwd": case "times": case "jobs": this.prints("yes"); this.last = ZERO; return;
      case "type": case "compgen": this.prints("yes"); this.last = YES_NO; return;
      case "shopt": if (first === undefined || !/q|s|u/.test(first)) this.prints("yes"); this.last = YES_NO; return;
      case "wait": case "disown": if (name === "wait" && !this.beside) this.fn.waits.add(name); this.last = OUTSIDE; return;
      case "trap": this.trap(words, args); return;
      case ".": case "source": {
        const file = /[^/\u0000]*$/.exec(tailText(args[0]))?.[0] ?? "";
        if (file !== "") this.load(file, line);
        this.last = OUTSIDE;
        return;
      }
      case "eval":
        this.fn.notes.add("runs a text by eval");
        this.prints("?");
        this.last = [{ k: "unknown" }];
        return;
      case EXPORT_BUILT: this.last = ZERO; return;
      case "command": {
        if (first !== undefined && /^-[vV]$/.test(first)) { this.prints("yes"); this.last = YES_NO; return; }
        const [head, ...rest] = args;
        if (head !== undefined) this.program(plain(head) ?? "\u0000", rest, line);
        return;
      }
      case "exec": {
        if (args.length === 0) { this.last = ZERO; return; }
        this.program(first ?? "\u0000", args.slice(1), line);
        this.leave(OUTSIDE);
        return;
      }
      case "time": this.last = OUTSIDE; return;
      default:
    }
    if (MARKERS.has(name) || said.some((one) => one.endsWith(".sh"))) for (const one of said) if (/^[\w-]+\.sh$/.test(one)) this.load(one, line);
    if (this.names.has(name)) { this.afterCall(name, this.site(name, args, assigns, line)); return; }
    this.program(name, args, line);
  }
  private load(file: string, line: number): void { if (!this.fn.loads.has(file)) this.fn.loads.set(file, line); }
  private afterCall(name: string, site: Site): void {
    this.last = [{ k: "call", site, not0: false }];
    const { back, outs } = this.about(name, this.fn);
    for (const i of outs) {
      const arg = site.args[i - 1];
      if (arg?.k === "text" && /^[A-Za-z_]\w*$/.test(arg.v)) this.set(arg.v, [{ k: "unknown" }], {});
      else if (arg?.k === "param") this.fn.outs.add(arg.i);
    }
    if (!back) this.alive = false;
  }

  /** The text of a trap runs later and in the open: its calls are noted, and what it does is not this function's answer. */
  private trap(words: readonly (string | undefined)[], args: readonly Word[]): void {
    const [body] = words;
    this.last = ZERO;
    if (body === "-p") { this.prints("yes"); return; }
    if (body === undefined) { if (args[0] !== undefined) this.word(args[0]); return; }
    if (body === "-" || body === "" || words.length < 2) return;
    this.fn.notes.add(`sets a trap on ${words.slice(1).join(" ")}`);
    const aside = this.aside(body, "trap");
    for (const one of aside.reads) this.read(one.name);
    if (aside.ownEnds) this.fn.notes.add("a trap of it ends the program");
  }
  /** Follows a text that runs apart from this function, for the functions it calls. */
  private aside(body: string, how: How): Fn {
    const kept = { fn: this.fn, frame: this.frame, alive: this.alive, last: this.last, fds: this.fds, how: this.how, lost: this.lost, locals: this.locals, written: this.written, shift: this.shift, replaced: this.replaced };
    const aside = this.start("", 0, 0, kept.fn, undefined);
    this.found.pop();
    this.fn = aside;
    this.frame = { returns: [], ended: [], sites: [] };
    this.how = how;
    this.last = BEFORE;
    this.stmts(parse(body, this.file));
    Object.assign(this, kept);
    for (const one of aside.sites) this.fn.sites.push({ ...one, by: this.fn, how, lost: true, tested: false, out: "gone", err: "gone", input: "gone" });
    return aside;
  }

  /** An outside program. */
  private program(whole: string, args: readonly Word[], line: number): void {
    const words = args.map(asRead);
    const name = whole.replace(/^\/usr\/bin\/(?=grep$|awk$)/, "");
    this.last = OUTSIDE;
    if (name === "env" || name === "nohup" || name === "sudo") {
      let i = 0;
      while (i < words.length && /^-|=/.test(words[i] ?? "")) i += words[i] === "-u" ? 2 : 1;
      this.program(words[i] ?? "\u0000", args.slice(i + 1), line);
      return;
    }
    if (name === "sleep" && !this.beside) this.fn.waits.add(name);
    this.grumbles();
    if (name === "awk") { this.awk(words, args, line); return; }
    const options = words.filter((one) => one.startsWith("-"));
    if (name === "git") {
      let i = 0;
      while (i < words.length && /^-/.test(words[i] ?? "")) i += /^-[Cc]$/.test(words[i] ?? "") ? 2 : 1;
      if (/^\u0000/.test(words[i] ?? "")) this.prints("?", "runs a git command it is handed");
      else this.prints(GIT_QUIET.test(words.slice(i).join(" ")) ? "no" : "yes");
      if (options.includes("--stdin") || options.some((one) => one.startsWith("--batch")) || (options.includes("-F") && words.includes("-"))) this.takesInput();
      return;
    }
    if (name === "grep") this.prints(options.some((one) => /^-\w*q/.test(one) || one === "--quiet") ? "no" : "yes");
    else if (name === "tee") this.prints("yes");
    else if (name === "curl" && options.includes("-o")) this.prints("no");
    else if (name === "tar" || (name === "find" && options.includes("-exec") && options.every((one) => one !== "-print"))) this.prints(name === "tar" && options.some((one) => /^-x/.test(one)) ? "no" : "yes");
    else if (name === "xargs") this.prints(words.some((one) => QUIET.has(one)) ? "no" : "yes");
    else if (QUIET.has(name)) this.prints("no");
    else if (TELLS.has(name) || name.startsWith("\u0000")) this.prints("yes");
    else { this.prints("?", `runs ${name}, which is no function and no program the table knows`); if (!/^\w[\w.-]*$/.test(name)) this.fn.notes.add("runs a program built when it runs"); }

    if (name === "jq") this.takesInput(readsJq(words) ? "yes" : "no");
    else if ((name === "cmp" || name === "comm" || name === "diff") && words.includes("-")) this.takesInput();
    else if (name === "dd" && !args.some((one) => one.parts[0]?.k === "text" && one.parts[0].v.startsWith("if="))) this.takesInput();
    else if (name === "tar" && !options.some((one) => /f/.test(one))) this.takesInput();
    else if (/(^|\/)(ba)?sh$/.test(name) && (words.length === 0 || words.includes("-s"))) this.takesInput();
    const filter = FILTERS.get(name);
    if (filter !== undefined && !(name === "grep" && options.some((one) => /^-\w*r/.test(one)))) {
      const files = filesIn(words, args, ...filter);
      if (files.length === 0) this.takesInput();
      else if (this.where(0) === "in") this.fn.asks.push(...this.asksOf(files));
    }
  }
  private asksOf(files: readonly Word[]): readonly Ask[] {
    return files.flatMap((one): Ask[] => {
      const arg = this.argOf(one);
      return arg.k === "param" || arg.k === "rest" ? [{ i: arg.i, rest: arg.k === "rest" }] : [];
    });
  }

  private awk(words: readonly string[], args: readonly Word[], line: number): void {
    let i = 0;
    while (i < words.length && /^-./.test(words[i] ?? "")) i += /^-[Fvf]$/.test(words[i] ?? "") ? 2 : 1;
    const program = args[i];
    if (words.slice(0, i).includes("-f") || program === undefined) { this.prints("?", "runs an awk program from a file"); return; }
    const pieces = this.piecesOf(program);
    const files = args.slice(i + 1).filter((one) => isFile(one, words[args.indexOf(one)] ?? ""));
    this.fn.awks.push({ pieces, out: this.where(1), input: this.where(0), files: files.length > 0, asks: this.asksOf(files), line });
  }
}

const isAlways = (one: Stmt | undefined): boolean => one?.cmd?.k === "simple" && one.cmd.args.length === 1 && one.cmd.args[0] !== undefined && /^(:|true)$/.test(plain(one.cmd.args[0]) ?? "");
function holdsSubst(one: Assign): boolean {
  const has = (parts: readonly Part[]): boolean => parts.some((p) => p.k === "subst" || (p.k === "double" && has(p.parts)));
  return [...(one.value === undefined ? [] : [one.value]), ...(one.list ?? [])].some((w) => has(w.parts));
}
/** The fixed text at the end of a word. */
function tailText(w: Word | undefined): string {
  let out = "";
  for (const one of (w?.parts ?? []).flatMap((p) => (p.k === "double" ? p.parts : [p]))) out = one.k === "text" || one.k === "single" ? out + one.v : "";
  return out;
}
/** A word as a program reads it, with a NUL where a part is worked out when it runs. An option stays one: `-F"$sep"`. */
function asRead(w: Word): string {
  const [first] = w.parts;
  return plain(w) ?? (first?.k === "text" && first.v.startsWith("-") ? `${first.v}\u0000` : `\u0000${tailText(w)}`);
}
/** A word that surely names a file: not `-`, not `name=value`, and not one that can be left out. */
function isFile(w: Word, said: string): boolean {
  if (said === "-" || /^[A-Za-z_]\w*=/.test(said)) return false;
  const one = lone(w);
  return !(one?.k === "param" && (one.op === ":+" || one.op === "+") && w.parts[0]?.k !== "double");
}
function filesIn(words: readonly string[], args: readonly Word[], valued: string, before: number): readonly Word[] {
  const files: Word[] = [];
  let skip = before;
  let ended = false;
  for (let i = 0; i < words.length; i++) {
    const one = words[i] ?? "";
    if (!ended && one === "--") { ended = true; continue; }
    if (!ended && /^-./.test(one)) {
      const last = one.at(-1) ?? "";
      if (/^-[ef]/.test(one) && before === 1) skip = 0;
      if (!one.startsWith("--") && valued.includes(last) && (one.length === 2 || !/^-\w*\d/.test(one))) i += 1;
      continue;
    }
    if (skip > 0) { skip -= 1; continue; }
    const w = args[i];
    if (w !== undefined && isFile(w, one)) files.push(w);
  }
  return files;
}
function readsJq(words: readonly string[]): boolean {
  let operands = 0;
  for (let i = 0; i < words.length; i++) {
    const one = words[i] ?? "";
    if (/^--(arg|argjson|slurpfile|rawfile)$/.test(one)) i += 2;
    else if (one === "--args" || one === "--jsonargs") break;
    else if (/^-\w*n/.test(one) || one === "--null-input") return false;
    else if (/^-./.test(one)) { if (/^-\w*f$/.test(one)) { i += 1; operands += 1; } }
    else operands += 1;
  }
  return operands < 2;
}

// ---- awk

export interface AwkSaid { readonly prints: boolean; readonly reads: boolean }
/** Whether an awk program writes to its output, and whether it reads its input: one of BEGIN rules alone does not. */
export function readAwk(program: string): AwkSaid {
  const code = blankAwk(program);
  let prints = false;
  for (const one of code.matchAll(/\b(?:print|printf)\b/g)) {
    let depth = 0;
    let away = false;
    let quoted = "";
    for (let i = one.index; i < code.length; i++) {
      const c = code[i] ?? "";
      if (c === "(") depth += 1;
      else if (c === ")") depth -= 1;
      else if (depth <= 0 && (c === ";" || c === "}" || c === "\n")) break;
      else if (depth === 0 && (c === ">" || (c === "|" && code[i + 1] !== "|" && code[i - 1] !== "|"))) { away = true; quoted = program.slice(i, i + 40); break; }
    }
    if (!away || /^>+\s*"\/dev\/stdout"/.test(quoted)) prints = true;
  }
  // The rules, each a pattern and an action: what stands outside every brace.
  let depth = 0;
  let pattern = "";
  let reads = /\bgetline\b(?!\s*\w*\s*<)/.test(code) && !/\|\s*getline/.test(code);
  const rule = (action: boolean): void => {
    const said = pattern.trim();
    pattern = "";
    if (!action && said === "") return;
    if (/^(function|func)\b/.test(said) || said === "BEGIN") return;
    reads = true;
    if (!action) prints = true;
  };
  for (let i = 0; i < code.length; i++) {
    const c = code[i] ?? "";
    if (c === "{") { if (depth === 0) rule(true); depth += 1; }
    else if (c === "}") depth -= 1;
    else if (depth === 0 && (c === ";" || c === "\n")) { if (!/(&&|\|\||,|\bfunction\b.*\))\s*$/.test(pattern) && !(c === "\n" && /^\s*(function|func|BEGIN|END)\b[^{]*$/.test(pattern))) rule(false); }
    else if (depth === 0) pattern += c;
  }
  rule(false);
  return { prints, reads };
}
/** The program with its comments, texts and expressions blanked, each place kept. */
function blankAwk(program: string): string {
  let out = "";
  let i = 0;
  let before = "";
  while (i < program.length) {
    const c = program[i] ?? "";
    if (c === "#") { while (i < program.length && program[i] !== "\n") { out += " "; i += 1; } continue; }
    if (c === "\"" || (c === "/" && !/[\w)\]$"]/.test(before))) {
      out += c === "\"" ? "\"" : "/";
      i += 1;
      let set = false;
      while (i < program.length && (program[i] !== c || set) && program[i] !== "\n") {
        if (program[i] === "\\") { out += "."; i += 1; }
        else if (c === "/" && program[i] === "[") set = true;
        else if (c === "/" && program[i] === "]") set = false;
        out += ".";
        i += 1;
      }
      out += c;
      i += 1;
      before = "\"";
      continue;
    }
    if (c === "\\" && program[i + 1] === "\n") { out += "  "; i += 2; continue; }
    if (/\S/.test(c)) before = c;
    if (/\w/.test(c) && /(^|\W)(return|in|print|printf|case|else|do)$/.test(out + c)) before = "(";
    out += c;
    i += 1;
  }
  return out;
}

// ---- what a function does with all it calls

/** A function named to one that runs it: the calls it goes down through, from the one that names it. */
interface Handed { readonly fn: Fn; readonly way: readonly Site[]; /** Read out of a table or a built name, so the same whoever calls. */ readonly listed: boolean }
/** What a function does to its caller's streams and to the program. */
interface Effect { prints: Sure; errs: Sure; reads: Sure; ends: boolean }

/** What a person settled of one function, for the functions that call it. */
export interface Answer {
  readonly prints?: Sure;
  readonly reads?: Sure;
  readonly ends?: boolean;
  readonly status?: ReadonlySet<string>;
  /** What it does instead for a caller that gives this word as its first argument. */
  readonly given?: ReadonlyMap<string, { readonly prints: Sure; readonly ends: boolean }>;
}
/** One function of all: two can start on one line, so its file and line do not tell it from another. */
const placeOf = (fn: { readonly file: string; readonly name: string; readonly first: number | string; readonly last: number | string }): string => `${fn.file}:${fn.first}-${fn.last} ${fn.name}`;

export class Program {
  readonly fns: readonly Fn[];
  private readonly settled: ReadonlyMap<string, Answer>;
  private readonly byName = new Map<string, Fn[]>();
  /** The calls that reach each function, by its name in the text or by being handed over. */
  readonly calls = new Map<Fn, { readonly site: Site; readonly way: readonly Site[] }[]>();
  /** The arguments a function runs, or keeps where another runs them, and the one from which on it runs them all. */
  private readonly runs = new Map<Fn, Set<number>>();
  private readonly runsFrom = new Map<Fn, number>();
  private readonly handed = new Map<Fn, Map<number, Handed[]>>();
  readonly prints = new Map<Fn, Sure>();
  readonly reads = new Map<Fn, Sure>();
  readonly ends = new Set<Fn>();
  readonly status = new Map<Fn, ReadonlySet<string>>();
  readonly endCodes = new Map<Fn, ReadonlySet<string>>();
  readonly answers = new Set<Fn>();
  private readonly shared = new Map<string, { readonly fn: Fn; readonly set: Set1 }[]>();

  constructor(files: ReadonlyMap<string, readonly Stmt[]>, settled: ReadonlyMap<string, Answer> = new Map()) {
    this.settled = settled;
    const names = new Set([...files.values()].flatMap((body) => definedIn(body)));
    // Whether a call comes back, and what it sets, decide what is known after it, so the walk is made again until neither changes.
    let known = new Map<string, Called>();
    let fns: readonly Fn[] = [];
    for (;;) {
      fns = [...files].flatMap(([file, body]) => new Walk(file, body, names, (name, from) => known.get(`${placeOf(from)} ${name}`) ?? { back: true, outs: new Set() }).found);
      this.byName.clear();
      for (const fn of fns) if (fn.name !== "") this.byName.set(fn.name, [...(this.byName.get(fn.name) ?? []), fn]);
      this.loadsOf(fns);
      const now = new Map<string, Called>();
      for (const fn of fns) {
        for (const site of fn.sites) {
          if (typeof site.target !== "string") continue;
          // One that stands in another's place for a subshell of this function may be the one called.
          const to = [...this.resolve(site.target, fn), ...(this.byName.get(site.target) ?? []).filter((some) => some.brief !== undefined && some.outer === fn)];
          const one: Called = { back: to.length === 0 || to.some((some) => !some.always), outs: new Set(to.flatMap((some) => [...some.outs])) };
          if (!one.back || one.outs.size > 0) now.set(`${placeOf(fn)} ${site.target}`, one);
        }
      }
      const same = now.size === known.size && [...now].every(([call, one]) => known.get(call)?.back === one.back && known.get(call)?.outs.size === one.outs.size);
      known = now;
      if (same) break;
    }
    this.fns = fns;
    for (const fn of fns) for (const set of fn.sets) this.shared.set(set.name, [...(this.shared.get(set.name) ?? []), { fn, set }]);
    this.connect();
    this.carry();
  }

  // -- which function a name means

  private readonly loadedBy = new Map<string, ReadonlySet<string>>();
  /** What the own lines of a file load as it starts, by line. */
  private readonly opened = new Map<string, { readonly to: string; readonly line: number }[]>();
  private programs: readonly string[] = [];
  private loadsOf(fns: readonly Fn[]): void {
    this.opened.clear();
    const files = new Map<string, Set<string>>();
    const at = new Map<string, string[]>();
    for (const { file } of fns) {
      if (files.has(file)) continue;
      files.set(file, new Set());
      const base = file.slice(file.lastIndexOf("/") + 1);
      at.set(base, [...(at.get(base) ?? []), file]);
    }
    for (const fn of fns) {
      for (const [name, line] of fn.loads) {
        // A library and a script can share a name: what is loaded is the library.
        const all = at.get(name) ?? [];
        const libraries = all.filter((one) => /\/(lib|poker)\//.test(one) && one !== fn.file);
        for (const one of libraries.length > 0 ? libraries.filter((lib, _, some) => some.length === 1 || lib.includes("/lib/") || !fn.file.includes("/lib/")) : all) {
          if (one === fn.file) continue;
          files.get(fn.file)?.add(one);
          if (fn.name === "") this.opened.set(fn.file, [...(this.opened.get(fn.file) ?? []), { to: one, line }]);
        }
      }
    }
    const loaded = new Set([...files.values()].flatMap((some) => [...some]));
    this.programs = [...files.keys()].filter((one) => !loaded.has(one));
    for (const one of this.programs) {
      const reached = new Set([one]);
      for (const file of reached) for (const next of files.get(file) ?? []) reached.add(next);
      this.loadedBy.set(one, reached);
    }
  }
  /** Whether a program has loaded a library, by itself or through another, before one of its own lines. */
  private loadedBefore(program: string, library: string, line: number): boolean {
    const reached = new Set((this.opened.get(program) ?? []).filter((one) => one.line < line).map((one) => one.to));
    for (const file of reached) for (const next of this.opened.get(file) ?? []) reached.add(next.to);
    return reached.has(library);
  }
  /** The functions a name reaches from a place: one within reach of the text, else the file's own, else what its programs hold. */
  resolve(name: string, from: Fn): readonly Fn[] {
    const all = this.byName.get(name) ?? [];
    for (let at: Fn | undefined = from; at !== undefined; at = at.outer) {
      const inner = all.filter((one) => one.outer === at && one.outer.name !== "" && one.brief === undefined);
      if (inner.length > 0) return inner;
    }
    const top = all.filter((one) => one.outer?.name === "");
    const own = top.filter((one) => one.file === from.file);
    if (own.length > 0) return own;
    if (top.length < 2) return top.length === 1 ? top : all.filter((one) => one.brief === undefined || one.outer === from);
    const found = new Set<Fn>();
    for (const program of this.programs) {
      const held = this.loadedBy.get(program);
      if (held?.has(from.file) !== true) continue;
      // Of a program's function and a library's, the one that came last stands.
      const libraries = top.filter((one) => one.file !== program && held.has(one.file));
      const mine = top.filter((one) => one.file === program && libraries.every((other) => this.loadedBefore(program, other.file, one.first)));
      for (const one of mine.length > 0 ? mine : libraries) found.add(one);
    }
    return found.size > 0 ? [...found] : top;
  }

  // -- who calls whom

  private connect(): void {
    for (const fn of this.fns) for (const site of fn.sites) if (typeof site.target === "string") site.to = this.resolve(site.target, fn);
    this.handOver();
    this.replace();
    for (const fn of this.fns) {
      for (const site of fn.sites) {
        for (const to of site.to) {
          const ways = typeof site.target === "string" ? [[]] : this.waysTo(site, to);
          this.calls.set(to, [...(this.calls.get(to) ?? []), ...ways.map((way) => ({ site, way }))]);
        }
      }
    }
  }
  /** Ties a call of what a variable holds to the functions named to its caller, however far up. */
  private handOver(): void {
    const { runs, runsFrom: from } = this;
    const add = (fn: Fn, i: number): boolean => {
      const mine = runs.get(fn) ?? new Set();
      if (mine.has(i) || i >= (from.get(fn) ?? Infinity)) return false;
      runs.set(fn, mine.add(i));
      return true;
    };
    const addFrom = (fn: Fn, i: number): boolean => {
      if ((from.get(fn) ?? Infinity) <= i) return false;
      from.set(fn, i);
      return true;
    };
    for (const fn of this.fns) {
      for (const site of fn.sites) {
        if (typeof site.target === "string") continue;
        for (const value of this.held(fn, site.target)) {
          if (value.v.k === "param") add(value.fn, value.v.i);
          if (value.v.k === "params") addFrom(value.fn, value.v.i);
        }
      }
    }
    const statics = this.fns.flatMap((fn) => fn.sites.filter((site) => typeof site.target === "string"));
    for (let more = true; more;) {
      more = false;
      for (const site of statics) {
        for (const to of site.to) {
          site.args.forEach((arg, j) => {
            if (arg.k !== "param" && arg.k !== "rest") return;
            for (const i of runs.get(to) ?? []) {
              if (arg.k === "param" ? i === j + 1 : i >= j + 1) more = add(site.by, arg.i + (i - j - 1)) || more;
            }
            const all = from.get(to);
            if (all !== undefined && arg.k === "rest") more = addFrom(site.by, arg.i + Math.max(0, all - j - 1)) || more;
          });
        }
      }
    }
    const give = (to: Fn, i: number, one: Handed): boolean => {
      const slots = this.handed.get(to) ?? new Map<number, Handed[]>();
      this.handed.set(to, slots);
      const mine = slots.get(i) ?? [];
      if (mine.some((other) => other.fn === one.fn && other.way[0] === one.way[0]) || one.way.length > 6) return false;
      slots.set(i, [...mine, one]);
      return true;
    };
    for (let more = true; more;) {
      more = false;
      for (const site of statics) {
        for (const to of site.to) {
          const runsIt = (i: number): boolean => runs.get(to)?.has(i) === true || i >= (from.get(to) ?? Infinity);
          site.args.forEach((arg, j) => {
            if (arg.k === "text" && runsIt(j + 1)) for (const fn of this.resolve(arg.v, site.by)) more = give(to, j + 1, { fn, way: [site], listed: false }) || more;
            if (arg.k !== "param" && arg.k !== "rest") return;
            for (const [i, some] of this.handed.get(site.by) ?? []) {
              if (arg.k === "param" ? i !== arg.i : i < arg.i) continue;
              const at = j + 1 + i - arg.i;
              if (runsIt(at)) for (const one of some) more = give(to, at, { fn: one.fn, way: [...one.way, site], listed: false }) || more;
            }
          });
        }
      }
    }
    for (const fn of this.fns) for (const site of fn.sites) if (typeof site.target !== "string") site.to = [...new Set(this.targets(site).map((one) => one.fn))];
  }
  /** What a variable or an argument can hold, followed through the variables it came from. */
  private held(fn: Fn, values: readonly Value[], seen: ReadonlySet<string> = new Set()): readonly { readonly fn: Fn; readonly v: Value }[] {
    return values.flatMap((v) => {
      if (v.k === "cut" || v.k === "said") return [{ fn, v: { k: "unknown" } satisfies Value }];
      if (v.k !== "name") return [{ fn, v }];
      if (seen.has(v.name)) return [];
      const next = new Set([...seen, v.name]);
      const own = fn.values.get(v.name);
      if (own !== undefined) return this.held(fn, own, next);
      const others = this.shared.get(v.name) ?? [];
      return others.length === 0 ? [{ fn, v: { k: "unknown" } satisfies Value }] : others.flatMap((one) => this.held(one.fn, one.set.values, next));
    });
  }
  private targets(site: Site): readonly Handed[] {
    if (typeof site.target === "string") return [];
    const found: Handed[] = [];
    let open = false;
    for (const { fn, v } of this.held(site.by, site.target)) {
      const slots = this.handed.get(fn);
      if (v.k === "text" && v.v !== "") found.push(...this.resolve(v.v, fn).map((one) => ({ fn: one, way: [], listed: true })));
      else if (v.k === "param") found.push(...(slots?.get(v.i) ?? []));
      else if (v.k === "params") for (const [i, some] of slots ?? []) if (i >= v.i) found.push(...some);
      if (v.k === "built") {
        const middles = this.held(fn, v.middle).map((one) => (one.v.k === "text" ? one.v.v : undefined));
        const known = middles.filter((one) => one !== undefined && one !== "");
        for (const name of this.byName.keys()) {
          const middle = name.startsWith(v.before) && name.endsWith(v.after) ? name.slice(v.before.length, name.length - v.after.length) : "";
          if (known.includes(middle) || (/^\d$/.test(middle) && known.length === 0)) found.push(...this.resolve(name, fn).map((one) => ({ fn: one, way: [], listed: true })));
        }
      }
      if (v.k === "unknown") open = true;
    }
    // A name read back out of a text the file built: its functions are those handed to the ones that only write them down.
    if (open && found.length === 0) {
      for (const by of this.fns) {
        for (const other of by.sites) {
          if (typeof other.target !== "string" || MARKERS.has(other.target) || !other.to.some((to) => to.file === site.by.file && to.sites.length === 0)) continue;
          // A word that is a function's name in another file only is a label.
          for (const arg of other.args) if (arg.k === "text") found.push(...this.resolve(arg.v, by).filter((fn) => fn.file === by.file).map((fn) => ({ fn, way: [other], listed: true })));
        }
      }
    }
    return found;
  }
  private waysTo(site: Site, to: Fn): readonly (readonly Site[])[] {
    const ways = this.targets(site).filter((one) => one.fn === to).map((one) => one.way);
    return ways.length > 0 ? ways : [[]];
  }
  /** A function put in the place of another for the length of a subshell is what the calls made from there reach, at any depth. */
  private replace(): void {
    for (const brief of this.fns) {
      if (brief.brief === undefined) continue;
      const reached = new Set<Fn>();
      const open = brief.brief.calls.slice(brief.brief.from);
      for (let site = open.pop(); site !== undefined; site = open.pop()) {
        if (site.target === brief.name && !site.to.includes(brief)) site.to = [...site.to, brief];
        for (const to of site.to) if (!reached.has(to)) { reached.add(to); open.push(...to.sites); }
      }
    }
  }

  // -- what is carried from a called function to its caller

  private readonly own = new Map<Fn, Effect>();
  private readonly effects = new Map<Fn, Effect>();
  private runner(fn: Fn): boolean { return this.runs.has(fn) || this.runsFrom.has(fn); }
  /**
   * What a function does when it is reached by these calls. One that runs what it is handed does what that does, so it is
   * worked out for each caller apart; with no call named it is the sum over all of today's callers.
   */
  private effectOf(fn: Fn, way: readonly Site[]): Effect {
    const sum: Effect = { ...(this.own.get(fn) ?? { prints: "no", errs: "no", reads: "no", ends: false }) };
    for (const site of fn.sites) {
      if (site.how === "trap" || site.how === "bash -c") continue;
      const next = [...way, site];
      for (const to of typeof site.target === "string" ? site.to : this.reachedBy(site, way)) {
        const always = typeof site.target === "string" && this.runner(to) && next.length < 7 ? this.effectOf(to, next) : this.effects.get(to);
        if (always === undefined) continue;
        const one: Effect = { ...always, ...this.givenTo(to, site) };
        if (site.out === "out") sum.prints = either(sum.prints, one.prints);
        if (site.err === "out") sum.prints = either(sum.prints, one.errs);
        if (site.out === "err") sum.errs = either(sum.errs, one.prints);
        if (site.err === "err") sum.errs = either(sum.errs, one.errs);
        if (site.input === "in") sum.reads = either(sum.reads, this.namesInput(site, to) ? "yes" : one.reads);
        if (!site.lost && one.ends) sum.ends = true;
      }
      if (typeof site.target !== "string" && site.to.length === 0) {
        // A command it is handed, whatever it is, may write and may read.
        if (site.out === "out") sum.prints = "yes";
        if (site.input === "in") sum.reads = either(sum.reads, "?");
      }
    }
    return this.known(fn, sum);
  }
  /** What a person settled of a function for the first argument this call gives it. */
  private givenTo(to: Fn, site: Site): Partial<Effect> {
    const [first] = site.args;
    return (typeof site.target === "string" && first?.k === "text" ? this.settled.get(placeOf(to))?.given?.get(first.v) : undefined) ?? {};
  }
  /** What a call of a variable's value runs when its function was reached by these calls. */
  private reachedBy(site: Site, way: readonly Site[]): readonly Fn[] {
    const fits = (one: Handed): boolean => one.listed || way.every((step, i) => one.way[one.way.length - way.length + i] === step);
    return [...new Set(this.targets(site).filter(fits).map((one) => one.fn))];
  }

  /** Whether a call names its own input as the file the function reads, or names no file of all it could. */
  private namesInput(site: Site, to: Fn): boolean {
    if (this.settled.get(placeOf(to))?.reads !== undefined) return false;
    const input = (arg: Arg | undefined): boolean => arg?.values.some((v) => v.k === "text" && (v.v === "-" || v.v === "/dev/stdin")) ?? false;
    return to.asks.some(({ i, rest }) => (rest ? site.args.slice(i - 1).some(input) || (site.args.length < i && site.args.every((arg) => arg.k !== "rest")) : input(site.args[i - 1])));
  }
  /** A function that hands on the name its own caller gave asks what it hands it to asks. */
  private handAsks(): void {
    for (let more = true; more;) {
      more = false;
      for (const fn of this.fns) for (const site of fn.sites) {
        if (site.input !== "in") continue;
        for (const ask of site.to.flatMap((to) => to.asks)) {
          const arg = site.args[ask.i - 1];
          if ((arg?.k !== "param" && arg?.k !== "rest") || fn.asks.some((one) => one.i === arg.i)) continue;
          fn.asks.push({ i: arg.i, rest: ask.rest && arg.k === "rest" });
          more = true;
        }
      }
    }
  }

  /** What a person settled stands over what the tool works out. */
  private known(fn: Fn, one: Effect): Effect {
    const said = this.settled.get(placeOf(fn));
    return { ...one, prints: said?.prints ?? one.prints, reads: said?.reads ?? one.reads, ends: said?.ends ?? one.ends };
  }

  private carry(): void {
    for (const fn of this.fns) {
      const own: Effect = { prints: fn.ownPrints, errs: fn.ownErrs, reads: fn.ownReads, ends: fn.ownEnds };
      for (const awk of fn.awks) this.awk(fn, awk, own);
      this.own.set(fn, own);
      this.effects.set(fn, this.known(fn, own));
    }
    this.handAsks();
    const until = (step: (fn: Fn) => boolean): void => { for (let more = true; more;) { more = false; for (const fn of this.fns) more = step(fn) || more; } };
    until((fn) => {
      const was = this.effects.get(fn);
      const now = this.effectOf(fn, []);
      this.effects.set(fn, now);
      return was?.prints !== now.prints || was.errs !== now.errs || was.reads !== now.reads || was.ends !== now.ends;
    });
    for (const [fn, one] of this.effects) {
      this.prints.set(fn, one.prints);
      this.reads.set(fn, (this.calls.get(fn) ?? []).some(({ site }) => this.namesInput(site, fn)) ? "yes" : one.reads);
      if (one.ends) this.ends.add(fn);
    }
    until((fn) => {
      const [codes, said] = [this.endCodes.get(fn), this.status.get(fn)];
      const ended = this.codes(fn, fn.ended, []);
      const status = this.settled.get(placeOf(fn))?.status ?? this.codes(fn, fn.status, []);
      this.endCodes.set(fn, ended);
      this.status.set(fn, status);
      return ended.size !== codes?.size || status.size !== said?.size;
    });
    // A status is an answer where the function gives one of its own, or passes on an outside program's and somebody reads it.
    for (const fn of this.fns) if ([...(this.status.get(fn) ?? [])].some((one) => one !== "0" && one !== "ext")) this.answers.add(fn);
    until((fn) => {
      if (this.answers.has(fn) || ![...(this.status.get(fn) ?? [])].some((one) => one !== "0")) return false;
      if (!(this.calls.get(fn) ?? []).some(({ site, way }) => [site, ...way].some((one) => one.tested) || this.passedOn(site))) return false;
      this.answers.add(fn);
      return true;
    });
  }
  private passedOn(site: Site): boolean {
    const holds = (items: readonly Item[]): boolean => items.some((one) => (one.k === "call" && one.site === site) || (one.k === "value" && one.v.k === "status" && holds(one.v.items)));
    return this.answers.has(site.by) && holds(site.by.status);
  }
  private codes(fn: Fn, items: readonly Item[], way: readonly Site[], seen: ReadonlySet<string> = new Set()): ReadonlySet<string> {
    const out = new Set<string>();
    for (const one of items) {
      if (one.k === "number") out.add(String(one.n % 256));
      else if (one.k === "outside") out.add("ext");
      else if (one.k === "unknown") out.add("?");
      else if (one.k === "value") for (const code of this.valueCodes(fn, one.v, way, seen)) out.add(code);
      else if (one.site.to.length === 0) { if (one.k === "call") out.add("ext"); }
      else {
        const { site } = one;
        const fixed = typeof site.target === "string";
        for (const to of fixed ? site.to : this.reachedBy(site, way)) {
          const next = [...way, site];
          const settled = one.k === "call" ? this.settled.get(placeOf(to))?.status : undefined;
          const apart = fixed && this.runner(to) && next.length < 7;
          const reached = apart ? this.codes(to, one.k === "call" ? to.status : to.ended, next) : (one.k === "call" ? this.status : this.endCodes).get(to);
          const codes = settled ?? reached ?? [];
          for (const code of codes) if (!(one.not0 && code === "0")) out.add(code);
        }
      }
    }
    return out;
  }
  private valueCodes(fn: Fn, v: Value, way: readonly Site[], seen: ReadonlySet<string>): ReadonlySet<string> {
    const mark = `${placeOf(fn)} ${v.k === "param" ? v.i : v.k === "name" ? v.name : ""}`;
    if ((v.k === "param" || v.k === "name") && seen.has(mark)) return new Set();
    const next = new Set([...seen, mark]);
    if (v.k === "text") return new Set(/^\d+$/.test(v.v) ? [v.v] : v.v === "" ? [] : ["?"]);
    if (v.k === "status" || v.k === "said") return this.codes(fn, v.items, way, next);
    if (v.k === "cut") {
      const said = (fn.values.get(v.name) ?? []).filter((one) => one.k === "said");
      return said.length === 0 ? new Set(["?"]) : new Set(said.flatMap((one) => [...this.valueCodes(fn, one, way, next)]));
    }
    if (v.k === "name") {
      const own = fn.values.get(v.name);
      const all = own !== undefined ? own.map((one) => ({ fn, v: one })) : (this.shared.get(v.name) ?? []).flatMap((one) => one.set.values.map((value) => ({ fn: one.fn, v: value })));
      // Set nowhere for all, it is a local of a function above this one.
      if (own === undefined && all.length === 0) for (const above of this.fns) for (const value of above.values.get(v.name) ?? []) all.push({ fn: above, v: value });
      return all.length === 0 ? new Set(["?"]) : new Set(all.flatMap((one) => [...this.valueCodes(one.fn, one.v, one.fn === fn ? way : [], next)]));
    }
    if (v.k === "param") {
      const calls = (this.calls.get(fn) ?? []).filter(({ site }) => typeof site.target === "string");
      if (calls.length === 0) return new Set(["?"]);
      return new Set(calls.flatMap(({ site }) => {
        const arg = site.args[v.i - 1];
        return (arg?.values ?? []).flatMap((value) => [...this.valueCodes(site.by, value, [], next)]);
      }));
    }
    return new Set(["?"]);
  }

  private awk(fn: Fn, one: Awk, own: Effect): void {
    const texts = this.awkText(fn, one.pieces, new Set());
    const said = readAwk(texts.text);
    // Of a program its callers hand over, the pieces are among what they hand: it prints when one of theirs does.
    const handed = texts.whole ? [] : this.handedTexts(fn, new Set());
    const prints: Sure = said.prints || handed.some((some) => readAwk(some).prints) ? "yes" : texts.whole ? "no" : "?";
    if (one.out === "out") {
      own.prints = either(own.prints, prints);
      if (!texts.whole) fn.notes.add("runs an awk program it is handed");
    }
    if (one.out === "err") own.errs = either(own.errs, prints);
    if (one.input !== "in" || (texts.whole && !said.reads)) return;
    if (one.files) fn.asks.push(...one.asks);
    else own.reads = "yes";
  }
  private handedTexts(fn: Fn, seen: Set<Fn>): readonly string[] {
    if (seen.has(fn)) return [];
    seen.add(fn);
    return (this.calls.get(fn) ?? []).flatMap(({ site }) => [
      ...site.args.flatMap((arg) => { const { text: some } = this.awkText(site.by, arg.pieces, new Set()); return /\bprintf?\b|\{/.test(some) ? [some] : []; }),
      ...(site.args.some((arg) => arg.k === "param" || arg.k === "rest" || arg.pieces.some((piece) => piece.k === "param")) ? this.handedTexts(site.by, seen) : []),
    ]);
  }
  /** The program with the variables pasted into it put in, and whether every one was known. */
  private awkText(fn: Fn, pieces: readonly Piece[], seen: ReadonlySet<string>): { readonly text: string; readonly whole: boolean } {
    let whole = true;
    let out = "";
    for (const one of pieces) {
      if (one.k === "text") { out += one.v; continue; }
      // What a `$( )` pastes into a program is a library of awk functions: it neither prints nor reads by itself.
      if (one.k === "made") { out += "\n"; continue; }
      // A name glued onto itself adds nothing its other values have not given.
      if (one.k === "name" && seen.has(one.name)) continue;
      const values = one.k === "name" ?(fn.values.get(one.name) ?? (this.shared.get(one.name) ?? []).flatMap(({ set }) => set.values)) : [];
      const deeper = one.k === "name" ? new Set([...seen, one.name]) : seen;
      const texts = values.map((v) => {
        if (v.k === "text") return { text: v.v, whole: true };
        const parts = v.k === "name" ? [v] : v.k === "built" || v.k === "unknown" ? v.pieces : undefined;
        return parts === undefined ? { text: "", whole: false } : this.awkText(fn, parts, deeper);
      });
      out += ` ${texts.map((some) => some.text).join("\n")} `;
      if (texts.length === 0 || texts.some((some) => !some.whole)) whole = false;
    }
    return { text: out, whole };
  }

  // -- the variables

  /** Whether a name a function uses is a variable of all, or was made `local` by a function above it. */
  scope(fn: Fn, name: string): { readonly local: boolean; readonly global: boolean } {
    let local = false;
    let global = false;
    const seen = new Set<Fn>([fn]);
    for (const at of seen) {
      const calls = this.calls.get(at) ?? [];
      if (calls.length === 0) global = true;
      for (const { site, way } of calls) {
        const places = [site, ...[...way].reverse()];
        const held = places.map((one) => one.locals.get(name)).find((one) => one !== undefined);
        if (held !== undefined) local = true;
        if (held === true) continue;
        const top = places.at(-1)?.by;
        if (top === undefined) continue;
        if (top.name === "") global = true;
        else seen.add(top);
      }
    }
    return { local, global };
  }
  /** The names a function sets that a function which calls it, or hands it over, reads afterwards. */
  answeredIn(fn: Fn): readonly string[] {
    const names = new Set(fn.sets.map((one) => one.name));
    const found = new Set<string>();
    for (const { site, way } of this.calls.get(fn) ?? []) {
      if ([site, ...way].some((one) => one.captured)) continue;
      for (const at of [site, ...way.slice(0, 1)]) {
        for (const name of names) {
          const read = at.by.everRead.get(name);
          if (read !== undefined && at.by !== fn && (read > at.order || at.loop)) found.add(name);
        }
      }
    }
    return [...found].sort();
  }
  /**
   * Whether what a function sets in a name is met again after the call: by the function's next call, where some way reads the
   * name before it is set, or by a caller that holds the name as its own. A program's own lines run once and have no next call; a
   * library's run each time it is loaded.
   */
  outlives(fn: Fn, name: string): boolean {
    return (fn.readFirst.has(name) && (fn.name !== "" || !this.programs.includes(fn.file))) || this.answeredIn(fn).includes(name);
  }
}

/** Every function written in a text, those inside another among them. */
function definedIn(body: readonly Stmt[]): readonly string[] {
  const found: string[] = [];
  const inPart = (p: Part): void => {
    if (p.k === "double") p.parts.forEach(inPart);
    else if (p.k === "subst" || p.k === "proc") p.body.forEach(visit);
    else if (p.k === "param") p.words.forEach(inWord);
  };
  const inWord = (w: Word): void => { w.parts.forEach(inPart); };
  const visit = (one: Stmt): void => {
    for (const r of one.redirs) { inWord(r.word); if (r.here !== undefined) inWord(r.here); }
    if (one.cmd !== undefined) inCommand(one.cmd);
  };
  const inCommand = (cmd: Command): void => {
    if (cmd.k === "simple") { cmd.args.forEach(inWord); for (const one of cmd.assigns) { if (one.value !== undefined) inWord(one.value); one.list?.forEach(inWord); } }
    else if (cmd.k === "declare") for (const one of cmd.args) { if (one.value !== undefined) inWord(one.value); one.list?.forEach(inWord); }
    else if (cmd.k === "if") { cmd.cond.forEach(visit); cmd.then.forEach(visit); if (cmd.other !== undefined) inCommand(cmd.other); }
    else if (cmd.k === "while") { cmd.cond.forEach(visit); cmd.body.forEach(visit); }
    else if (cmd.k === "for") { cmd.items?.forEach(inWord); cmd.body.forEach(visit); }
    else if (cmd.k === "case") for (const arm of cmd.arms) arm.body.forEach(visit);
    else if (cmd.k === "block" || cmd.k === "subshell") cmd.body.forEach(visit);
    else if (cmd.k === "two") { visit(cmd.x); visit(cmd.y); }
    else if (cmd.k === "function") { found.push(cmd.name); visit(cmd.body); }
  };
  body.forEach(visit);
  return found;
}

// ---- the rows

export const COLUMNS = [
  "file", "function", "first_line", "last_line", "unit", "highest_param", "reads_stdin", "answers", "globals_assigned", "globals_read_only", "files_calling", "called_in_subst", "case", "status_values",
  "globals_read_then_assigned", "of_these_always_a_callers_local", "of_these_sometimes_a_callers_local", "names_given_for_one_call", "how_called", "assigned_and_read_by_a_direct_caller", "notes",
  "sum", "settled_by", "why",
] as const;
type Column = (typeof COLUMNS)[number];
export type Row = Record<Column, string>;
const isColumn = (name: string): name is Column => COLUMNS.some((one) => one === name);

/** The files each writer of the translation takes. A file of two units is cut at the line the second begins. */
const LIB = (names: string): readonly string[] => names.split(" ").map((one) => `payload/scripts/lib/${one}.sh`);
const UNITS: readonly (readonly [string, readonly string[]])[] = [
  ["A1", LIB("loader alias time detach fields session english shell ceilings width anchors opinion root roots seal slots host prose notify suite")],
  ["A2", LIB("cmd-class placement")], ["A3", LIB("git-argv grant")], ["A4", LIB("deps env markers jit agents brief resources")],
  ["B1", LIB("plan-read run plan scale")], ["B2", LIB("reader log keys binding handoff")], ["B3", LIB("units")], ["B4", LIB("proof")], ["B6", LIB("line")], ["B7", LIB("gate alive follow")],
  ["B8", LIB("worktree roster observe")], ["B9", LIB("owed patrol fill")], ["B10", LIB("detect checks archive release-early")], ["B11", LIB("acts context refuse fold write-gate")],
  ["B12", LIB("walls")], ["B13", LIB("dispatch")], ["B14", LIB("stop")],
  ["C1", ["hooks/poker/sitrep.sh"]], ["C2", ["hooks/poker/plan.sh"]], ["C3", ["hooks/poker/tick.sh"]], ["C4", ["hooks/session-poker.sh", "hooks/poker/judge.sh"]], ["C5", ["hooks/poker/proof.sh"]],
  ["C6", ["hooks/poker/roster.sh", "hooks/poker/line.sh"]], ["C7", ["payload/scripts/close-out.sh"]],
  ["C8", ["payload/scripts/doctor.sh", "payload/scripts/version.sh", "payload/scripts/readings.sh", "payload/scripts/one-reader-check.sh", "payload/scripts/reader.sh"]],
  ["C9", ["payload/scripts/remove.sh", "payload/scripts/setup.sh"]],
  ["C10", ["hooks/dispatch-preflight.sh", "hooks/canonical-sdlc-governing-skill.sh", "hooks/bash-walls.sh", "hooks/stop.sh"]],
  ["C11", ["hooks/execution-recorder.sh", "hooks/session-start.sh", "hooks/permission-answer.sh", "hooks/engage.sh", "hooks/ruling-push.sh", "hooks/opening-line.sh"]],
  ["C12", ["hooks/session-sweeper.sh", "hooks/stop-orders.sh", "hooks/preflight-probe.sh", "hooks/stop-check.sh", "hooks/watch.sh", "hooks/watch-witness.sh"]],
  ["C13", ["payload/scripts/booked.sh", "payload/scripts/spawn-worktree.sh", "agents-src/render.sh", "tools/speed.sh", "wsl-setup.sh", "tools/strip.sh", "tools/line-drill.sh"]],
];
const CUT: ReadonlyMap<string, readonly [string, string]> = new Map([["payload/scripts/lib/proof.sh", ["proof_checkout", "B5"]], ["payload/scripts/lib/walls.sh", ["wall_farm_out_reminder", "B13"]]]);

const words = (names: Iterable<string>): string => { const some = [...new Set(names)].sort(); return some.length === 0 ? "-" : some.join(" "); };
const HOWS: readonly How[] = ["$()", "direct", "pipe", "<()", "()", "&", "trap", "bash -c"];

export function rowsOf(program: Program, texts: ReadonlyMap<string, string>): Row[] {
  const cuts = new Map<string, number>();
  for (const fn of program.fns) if (CUT.get(fn.file)?.[0] === fn.name) cuts.set(fn.file, fn.first);
  const lines = new Map([...texts].map(([file, whole]) => [file, whole.split("\n")]));
  return program.fns.filter((fn) => fn.name !== "").map((fn) => {
    const calls = program.calls.get(fn) ?? [];
    const sets = words(fn.sets.map((one) => one.name));
    const setNames = new Set(fn.sets.map((one) => one.name));
    const reads = [...new Set(fn.reads.map((one) => one.name))].filter((name) => !setNames.has(name));
    const rank = (code: string): number => (code === "ext" ? 998 : code === "?" ? 999 : Number(code));
    const status = [...(program.status.get(fn) ?? [])].sort((a, b) => rank(a) - rank(b));
    const prints = program.prints.get(fn) ?? "no";
    const known = (list: readonly string[]): string => list.filter((one) => one !== "").join(",") || "-";
    const shape = [prints === "yes" ? "prints" : prints === "?" ? "?prints" : "", fn.sets.length > 0 ? "globals" : "", program.answers.has(fn) ? "status" : ""].filter((one) => one !== "").join("+") || "effect";
    const scopes = [...setNames, ...reads].map((name) => [name, program.scope(fn, name)] as const);
    const notes = [...fn.notes];
    if (fn.outer !== undefined && fn.outer.name !== "") notes.push(`inside ${fn.outer.name}`);
    if (fn.brief !== undefined) notes.push("in the place of another for one subshell");
    if (calls.length === 0) notes.push("no caller found");
    if (fn.allFrom > 0) notes.push(`all from $${fn.allFrom} on`);
    const dynamic = fn.sites.filter((site) => typeof site.target !== "string");
    if (dynamic.length > 0) notes.push(`runs what it is handed or holds, line ${[...new Set(dynamic.map((one) => one.line))].join(" ")}`);
    const codes = [...(program.endCodes.get(fn) ?? [])].sort();
    if (program.ends.has(fn)) notes.push(`can end with ${codes.map((one) => (one === "?" ? "a code worked out as it runs" : one)).join(", ") || "another program in its place"}`);
    const counts = new Map<string, number>();
    const handedAt = new Set<Site>();
    for (const { site, way } of calls) {
      // However many calls it goes down through, a function handed over once is one call.
      const [at] = way;
      if (at !== undefined && handedAt.has(at)) continue;
      if (at !== undefined) handedAt.add(at);
      const how = way.length > 0 ? "by-name" : typeof site.target === "string" ? site.how : "by-table";
      counts.set(how, (counts.get(how) ?? 0) + 1);
    }
    // A function handed over is called from the file that hands it, once for each place it is handed at.
    const from = new Set(calls.flatMap(({ site, way }) => [way[0]?.by.file ?? site.by.file]));
    from.delete(fn.file);
    return {
      file: fn.file, function: fn.name, first_line: String(fn.first), last_line: String(fn.last),
      unit: fn.first >= (cuts.get(fn.file) ?? Infinity) ? CUT.get(fn.file)?.[1] ?? "?" : UNITS.find(([, files]) => files.includes(fn.file))?.[0] ?? "?",
      highest_param: fn.allFrom > 0 ? "all" : String(fn.highest), reads_stdin: program.reads.get(fn) ?? "no",
      answers: known([prints === "yes" ? "prints" : prints === "?" ? "prints?" : "", program.answers.has(fn) && status.some((one) => Number(one) > 1) ? "status" : "", fn.sets.length > 0 ? "globals" : "", fn.ownEnds ? "exit" : program.ends.has(fn) ? "exit-via" : ""]),
      globals_assigned: sets, globals_read_only: words(reads), files_calling: String(from.size),
      called_in_subst: calls.some(({ site, way }) => [site, ...way].some((one) => one.captured)) ? "yes" : "no",
      case: fn.always ? "ends" : shape, status_values: fn.always ? "-" : status.join(" ") || "0",
      globals_read_then_assigned: words([...setNames].filter((name) => fn.readFirst.has(name))),
      of_these_always_a_callers_local: words(scopes.filter(([, one]) => one.local && !one.global).map(([name]) => name)),
      of_these_sometimes_a_callers_local: words([...scopes.filter(([, one]) => one.local && one.global).map(([name]) => name), ...fn.sets.filter((one) => one.maybeLocal).map((one) => one.name)]),
      names_given_for_one_call: words(calls.flatMap(({ site }) => site.given)),
      how_called: [...HOWS, "by-name", "by-table"].flatMap((how) => (counts.has(how) ? [`${how}=${counts.get(how)}`] : [])).join(" ") || "-",
      assigned_and_read_by_a_direct_caller: words(program.answeredIn(fn)), notes: notes.join("; ") || "-",
      sum: createHash("sha256").update((lines.get(fn.file) ?? []).slice(fn.first - 1, fn.last).join("\n")).digest("hex").slice(0, 12), settled_by: "-", why: "-",
    };
  });
}

// ---- the variables that outlive a call

export const GLOBAL_COLUMNS = ["name", "kind", "crosses", "holds", "files_assigning", "files_reading", "functions_assigning", "functions_reading", "exported", "unset", "given_for_one_call"] as const;
export type GlobalRow = Record<(typeof GLOBAL_COLUMNS)[number], string>;
const FLAG = /^(|[01]|yes|no|on|off|true|false)$/;

export function globalsOf(program: Program): GlobalRow[] {
  const sets = new Map<string, { readonly fn: Fn; readonly set: Set1 }[]>();
  const reads = new Map<string, Set<Fn>>();
  const given = new Map<string, number>();
  const local = new Map<string, boolean>();
  const held = new Set(program.fns.flatMap((fn) => [...fn.mine]));
  for (const fn of program.fns) {
    for (const one of fn.sets) sets.set(one.name, [...(sets.get(one.name) ?? []), { fn, set: one }]);
    for (const one of fn.reads) reads.set(one.name, (reads.get(one.name) ?? new Set()).add(fn));
    for (const site of fn.sites) for (const one of site.given) given.set(one, (given.get(one) ?? 0) + 1);
    for (const name of new Set([...fn.sets.map((one) => one.name), ...fn.reads.map((one) => one.name)])) {
      const scope = fn.name === "" ? { local: false, global: true } : program.scope(fn, name);
      local.set(name, (local.get(name) ?? true) && scope.local && !scope.global);
    }
  }
  return [...new Set([...sets.keys(), ...reads.keys()])].sort().flatMap((name): GlobalRow[] => {
    const setters = sets.get(name) ?? [];
    const readers = [...(reads.get(name) ?? [])];
    const [setting, reading] = [new Set(setters.map(({ fn }) => fn.file)), new Set(readers.map((fn) => fn.file))];
    const functions = new Set([...setters.map(({ fn }) => fn), ...readers]);
    // One function's own name, or a file's own line's, is a variable of the program only where its value is met again after the call.
    if (functions.size < 2 && setters.length > 0 && !setters.some(({ fn }) => program.outlives(fn, name))) return [];
    const values = setters.flatMap(({ set }) => set.values);
    const atLoad = setters.filter(({ fn }) => fn.name === "");
    const mine = setters.filter(({ set }) => !set.exported || set.values.length > 0);
    // Set for all nowhere, a name that some function holds for itself is that function's, read by what it calls.
    const kind = local.get(name) === true || (mine.length === 0 && !given.has(name) && held.has(name)) ? "a caller's local"
      : mine.length === 0 ? (given.has(name) ? "given for one call" : "environment")
      : values.length > 1 && values.every((v) => v.k === "text" && FLAG.test(v.v)) ? "flag"
      : atLoad.length < mine.length ? "result"
      : atLoad.length === 1 ? "constant" : "set at load";
    const others = [...reading].filter((file) => !setting.has(file));
    const crosses = kind === "a caller's local" ? "local" : others.length > 0 && (setting.size > 0 || reading.size > 1) ? "yes" : setting.size > 1 && reading.size > 0 ? "?" : "no";
    const holds = setters.some(({ set }) => set.list) ? "list" : mine.length > 0 && mine.every(({ set }) => set.sum || (set.values.length > 0 && set.values.every((v) => v.k === "text" && /^\d+$/.test(v.v)))) ? "number" : "text";
    const say = (some: Iterable<Fn>): string => words([...some].map((fn) => (fn.name === "" ? `${fn.file}:load` : fn.name)));
    return [{
      name, kind, crosses, holds, files_assigning: words(setting), files_reading: words(reading), functions_assigning: say(setters.map(({ fn }) => fn)), functions_reading: say(readers),
      exported: setters.some(({ set }) => set.exported) ? "yes" : "no", unset: setters.some(({ set }) => set.unset) ? "yes" : "no", given_for_one_call: String(given.get(name) ?? 0),
    }];
  });
}

// ---- what a person settled

export const SETTLED_COLUMNS = ["file", "function", "sum", "column", "read", "answer", "by", "why"] as const;
interface Settled { readonly place: string; readonly column: Column; readonly read: string; readonly answer: string; readonly by: string; readonly why: string }
/** The settled answers that fit the rows the tool reads alone, and, by name, each line that no longer fits the shell. */
export function settle(rows: readonly Row[], settled: string): { readonly fits: readonly Settled[]; readonly refused: readonly string[] } {
  const refused: string[] = [];
  const fits: Settled[] = [];
  const done = new Set<string>();
  settled.split("\n").forEach((line, i) => {
    if (line === "" || line === SETTLED_COLUMNS.join("\t")) return;
    const cells = line.split("\t");
    const [file = "", name = "", sum = "", column = "", read = "", answer = "", by = "", why = ""] = cells;
    const refuse = (what: string): void => { refused.push(`line ${i + 1}: ${file} ${name} ${column}: ${what}`); };
    if (cells.length !== SETTLED_COLUMNS.length || !isColumn(column) || partsOf(column, answer) === undefined || by === "" || why === "") { refuse("not a whole line"); return; }
    const mine = rows.filter((row) => row.file === file && row.function === name && row.sum === sum);
    if (mine.length === 0) { refuse("the function's text is another now, or it is gone"); return; }
    if (done.has(`${file} ${name} ${sum} ${column}`)) { refuse("settled twice"); return; }
    done.add(`${file} ${name} ${sum} ${column}`);
    // A line that names more than one function of the same text fits them all or is not used.
    const other = mine.find((row) => row[column] !== read);
    if (other !== undefined) { refuse(`the tool reads '${other[column]}' now, not '${read}'`); return; }
    for (const place of new Set(mine.map(rowPlace))) fits.push({ place, column, read, answer, by, why });
  });
  return { fits, refused };
}
const rowPlace = (row: Row): string => placeOf({ file: row.file, name: row.function, first: row.first_line, last: row.last_line });
/** An answer's own part and, by the first argument, what `; with <word>: <answer>` says after it. */
function partsOf(column: Column, answer: string): { readonly own: string; readonly given: ReadonlyMap<string, string> } | undefined {
  const [own = "", ...rest] = answer.split(";");
  const given = new Map<string, string>();
  for (const one of rest) {
    const [, word, said] = /^ with (\S+): (\S+)$/.exec(one) ?? [];
    if (column !== "answers" || word === undefined || said === undefined || given.has(word)) return undefined;
    given.set(word, said);
  }
  return own === "" ? undefined : { own, given };
}
const doneBy = (answers: string): { readonly prints: Sure; readonly ends: boolean } => ({ prints: answers.split(",").includes("prints") ? "yes" : "no", ends: /\bexit\b/.test(answers) });
/** The answers that also decide what a caller does. */
function carried(fits: readonly Settled[]): ReadonlyMap<string, Answer> {
  const found = new Map<string, Answer>();
  for (const { place, column, answer } of fits) {
    const { own = answer, given = new Map<string, string>() } = partsOf(column, answer) ?? {};
    const one: Answer = column === "status_values" ? { status: new Set(own.split(" ")) }
      : column === "reads_stdin" ? { reads: own === FOR_ITSELF ? "no" : sureOf(own) }
      : column === "answers" ? { ...doneBy(own), given: new Map([...given].map(([word, said]) => [word, doneBy(said)])) } : {};
    found.set(place, { ...found.get(place), ...one });
  }
  return found;
}
/** A function that reads its input only when an argument or a variable asks for it: it is `yes` itself, and its callers are not. */
const FOR_ITSELF = "yes, callers no";
const sureOf = (said: string): Sure => (said === "yes" || said === "no" ? said : "?");

// ---- the program

/** The shell that is shipped or that makes what is shipped: every shell file but the tests and what the port adds. */
export const isShipped = (path: string): boolean => path.endsWith(".sh") && !/^(tests|\.claude|tools\/launchers|tools\/record)\//.test(path);

/** The shell as git holds it at a commit, by path. */
export function shellAt(commit: string): ReadonlyMap<string, string> {
  return new Map(filesAt(commit).filter(isShipped).map((path) => [path, fileAt(commit, path)]));
}

export interface Table { readonly rows: Row[]; readonly globals: GlobalRow[]; readonly refused: readonly string[]; readonly open: readonly string[]; /** What the rows were read from; a row stands at the place of its function among those with a name. */ readonly program: Program }
export function tableOf(texts: ReadonlyMap<string, string>, settled = ""): Table {
  const files = new Map([...texts].map(([file, whole]) => [file, parse(whole, file)]));
  // The answers are held against what the tool reads by itself, and then the join is made once more with them in it.
  let program = new Program(files);
  let rows = rowsOf(program, texts);
  const { fits, refused } = settle(rows, settled);
  if (fits.length > 0) {
    program = new Program(files, carried(fits));
    rows = rowsOf(program, texts);
    for (const row of rows) {
      for (const { column, read, answer, by, why } of fits.filter((one) => one.place === rowPlace(row))) {
        const { own = answer } = partsOf(column, answer) ?? {};
        row[column] = own === FOR_ITSELF ? "yes" : own;
        row.settled_by = row.settled_by === "-" ? by : words([...row.settled_by.split(" "), by]);
        row.why = `${row.why === "-" ? "" : `${row.why}; `}${column} was ${read}${own === answer ? "" : `, is ${answer}`}: ${why}`;
      }
    }
  }
  const open = rows.flatMap((row) => COLUMNS.filter((one) => one !== "why" && one !== "notes" && row[one].includes("?")).map((one) => `${row.file}:${row.first_line} ${row.function} ${one}: ${row[one]}`));
  return { rows, globals: globalsOf(program), refused, open, program };
}
const tsv = (columns: readonly string[], rows: readonly Readonly<Record<string, string>>[]): string => `${[columns, ...rows.map((row) => columns.map((one) => row[one] ?? ""))].map((cells) => cells.join("\t")).join("\n")}\n`;

if (import.meta.main) {
  const given = process.argv.slice(2);
  const option = (name: string): string | undefined => { const i = given.indexOf(name); return i < 0 ? undefined : given.splice(i, 2)[1]; };
  const [asked, settledAt] = [option("--commit"), option("--settled")];
  const [folder] = given;
  if (folder === undefined || given.length !== 1) {
    process.stderr.write("usage: bun tools/ts/table.ts <folder> [--commit <sha>] [--settled <file>]\n");
    process.exit(2);
  }
  const commit = asked ?? recordedCommit();
  const texts = shellAt(commit);
  const { rows, globals, refused, open } = tableOf(texts, settledAt === undefined ? "" : readFileSync(settledAt, "utf8"));
  writeFileSync(join(folder, "signatures-final.tsv"), tsv(COLUMNS, rows));
  writeFileSync(join(folder, "globals.tsv"), tsv(GLOBAL_COLUMNS, globals));
  process.stdout.write(`${rows.length} functions of ${texts.size} files at ${commit}, ${globals.length} variables\n`);
  for (const one of refused) process.stdout.write(`refused: ${one}\n`);
  for (const one of open) process.stdout.write(`to be read: ${one}\n`);
  process.exit(refused.length + open.length === 0 ? 0 : 1);
}
