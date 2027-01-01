// Where the shell refuses, asks the person or tells Claude something, found in every shell file git holds at the commit that
// rules/shell-places/COMMIT names. The places stand in rules/shell-places, one file a module of the domain, a line a place:
//
//   file TAB line TAB function, or - TAB digest of the sentence TAB refuses, asks or tells TAB what carries it
//
// What carries it is the name of a rule, `no-rule` and its reason, or `difference` and its number, and is empty until a
// person writes it. A person also gives each place its module, by moving its line to that module's file.
//
//   bun tools/ts/shell-places.ts find <commit>   writes the files anew at a commit: a place keeps its module and what
//                                                carries it while its file, function and sentence stand, and a new one
//                                                goes to unplaced.tsv
//   bun tools/ts/shell-places.ts show <list>     prints the lines of one file, each with its sentence under it
//
// The finding errs to too many: a text that only may go into a refusal is a place. It does not see a refusal without words.
import { createHash } from "node:crypto";
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileAt, filesAt } from "./recorded.ts";
import { ROOT } from "./sandbox.ts";

// ---- the shell's commands

/** One simple command of a shell file: where it starts, the function it stands in, and its words as they are written. */
export interface Command {
  readonly file: string;
  readonly line: number;
  /** The innermost function it stands in, or "" outside any. */
  readonly fn: string;
  /** What it says: its words, then what a here-document or a here-string hands it. */
  readonly words: readonly string[];
  /** The command as it is written, from its first word to its last. */
  readonly text: string;
  /** The place in the list of the command whose substitution it stands in, or -1. */
  readonly within: number;
  /** The place in the list of the command it runs straight after, with nothing between them that decides, or -1. */
  readonly after: number;
}

const RESERVED = /^(?:if|then|else|elif|fi|while|until|do|done|time|!)(?=[\s;&|()]|$)/;
const DEFINITION = /^(?:function[ \t]+)?([\w-]+)[ \t]*\([ \t]*\)\s*(?=[{(])/;

/**
 * Every simple command of a shell file, in the order it is written, those inside substitutions among them. What a program in
 * another language is handed between quotes is one word, so awk's and jq's own calls are not read as the shell's.
 */
export function commandsOf(file: string, text: string): readonly Command[] {
  const found: (Command & { text: string })[] = [];
  const functions: string[] = [];
  const heredocs: { readonly end: string; readonly tabs: boolean; readonly plain: boolean; readonly to: string[] }[] = [];
  /** The commands being read, the innermost last. */
  const open: number[] = [];
  /** The first command of each loop being read, the innermost last. */
  const loops: number[] = [];
  let at = 0;
  let line = 1;
  let counted = 0;
  let ticks = false;
  const lineAt = (place: number): number => {
    if (place < counted) return text.slice(0, place).split("\n").length;
    for (; counted < place; counted++) if (text[counted] === "\n") line++;
    return line;
  };
  const fail = (why: string): never => { throw new Error(`${file}:${text.slice(0, at).split("\n").length}: ${why}`); };
  const here = (word: string): boolean => text.startsWith(word, at);

  function newline(): void {
    at++;
    for (const { end, tabs, plain, to: words } of heredocs.splice(0)) {
      const from = at;
      for (;;) {
        if (at >= text.length) fail(`no end to the here-document ${end}`);
        const stop = text.indexOf("\n", at) < 0 ? text.length : text.indexOf("\n", at);
        const one = text.slice(at, stop);
        const to = at;
        at = Math.min(stop + 1, text.length);
        if ((tabs ? one.replace(/^\t+/, "") : one) !== end) continue;
        const after = at;
        words.push(text.slice(from, to));
        if (!plain) for (at = from; at < to;) expansion(false);
        at = after;
        break;
      }
    }
  }

  /** One character of a text whose expansions are read, or the whole expansion that starts here. */
  function expansion(quoted: boolean): void {
    if (here("\\")) at += 2;
    else if (here("`")) { at++; ticks = true; commands(() => here("`")); ticks = false; at++; }
    else if (here("$((")) { at += 3; arithmetic(); }
    else if (here("$(")) { at++; group(); }
    else if (here("${")) { at += 2; parameter(quoted); }
    else at++;
  }
  function arithmetic(): void {
    for (let depth = 0; ;) {
      if (at >= text.length) fail("no end to the arithmetic");
      if (depth === 0 && here("))")) { at += 2; return; }
      if (here("(")) { depth++; at++; }
      else if (here(")")) { depth--; at++; }
      else expansion(false);
    }
  }
  function parameter(quoted: boolean): void {
    while (!here("}")) {
      if (at >= text.length) fail("no end to the parameter");
      if (here('"')) double();
      else if (here("'") && !quoted) single();
      else if (here("$'") && !quoted) dollarSingle();
      else expansion(quoted);
    }
    at++;
  }
  function double(): void {
    for (at++; !here('"');) {
      if (at >= text.length) fail("no end to the quoted text");
      expansion(true);
    }
    at++;
  }
  function single(): void {
    const end = text.indexOf("'", at + 1);
    if (end < 0) fail("no end to the quoted text");
    at = end + 1;
  }
  function dollarSingle(): void {
    for (at += 2; !here("'"); at += here("\\") ? 2 : 1) if (at >= text.length) fail("no end to the quoted text");
    at++;
  }

  function word(): string {
    const from = at;
    if (/^[<>]\(/.test(text.slice(at, at + 2))) { at++; group(); return text.slice(from, at); }
    while (at < text.length && !/[\s;&|<>()]/.test(text[at] ?? "") && !(ticks && here("`"))) {
      if (here("$'")) dollarSingle();
      else if (here("'")) single();
      else if (here('"')) double();
      else expansion(false);
      // An array's value, or a pattern list of extended globs, stands in parentheses that belong to the word.
      if (here("(") && /(?:^[A-Za-z_]\w*\+?=|[@?!*+])$/.test(text.slice(from, at))) {
        at++;
        for (skip(); !here(")"); skip()) {
          if (at >= text.length) fail("no end to the list");
          if (here("|")) at++;
          else word();
        }
        at++;
      }
    }
    if (at === from) fail(`no word here: ${text.slice(at, at + 30)}`);
    return text.slice(from, at);
  }

  /** Blanks, joined lines, line ends and comments. */
  function skip(lines = true): void {
    for (;;) {
      if (here("\\\n")) at += 2;
      else if (here(" ") || here("\t")) at++;
      else if (here("#")) while (at < text.length && text[at] !== "\n") at++;
      else if (lines && here("\n")) newline();
      else return;
    }
  }

  const redirected = (): boolean => /^(?:\d*[<>](?!\()|&>)/.test(text.slice(at, at + 4));
  function redirection(words: string[]): void {
    const [whole = "", mark = ""] = /^\d*(&>>|&>|<<<|<<-?|<&|>&|>>|>\||<>|[<>])/.exec(text.slice(at, at + 5)) ?? [];
    at += whole.length;
    skip(false);
    const target = word();
    if (mark === "<<" || mark === "<<-") heredocs.push({ end: target.replace(/['"\\]/g, ""), tabs: mark === "<<-", plain: /['"\\]/.test(target), to: words });
    if (mark === "<<<" || target.startsWith("<(")) words.push(target);
  }

  /** Commands until the end their caller names, which is looked for only where a command could start. */
  function commands(ended: () => boolean): void {
    for (let after = -1; ;) {
      skip();
      if (ended()) return;
      if (at >= text.length) fail("no end to the commands");
      const definition = DEFINITION.exec(text.slice(at, at + 200));
      if (definition !== null) {
        at += definition[0].length;
        functions.push(definition[1] ?? "");
        group();
        functions.pop();
      } else if (here("((")) { at += 2; arithmetic(); }
      else if (here("(") || /^\{\s/.test(text.slice(at, at + 2))) group();
      else if (/^[;&|]/.test(text[at] ?? "")) { if (!here(";")) after = -1; at++; }
      else if (here("[[")) test();
      else if (/^case\s/.test(text.slice(at, at + 5))) choice();
      else if (/^for\s*\(\(/.test(text.slice(at, at + 9))) { loops.push(-1); at = text.indexOf("((", at) + 2; arithmetic(); }
      else if (/^for\s/.test(text.slice(at, at + 4))) { loops.push(-1); at += 3; while (!/^[;\n]/.test(text[at] ?? "\n")) { skip(false); word(); skip(false); } }
      else {
        const reserved = RESERVED.exec(text.slice(at, at + 9));
        if (reserved === null) { after = simple(after); continue; }
        at += reserved[0].length;
        if (/^(?:while|until)/.test(reserved[0])) loops.push(found.length);
        else if (reserved[0] === "done") loop();
      }
      if (text[at - 1] !== ";") after = -1;
    }
  }
  /** What is handed to a loop is read by its first command, so it stands among that command's words. */
  function loop(): void {
    const first = loops.pop() ?? -1;
    const words = found[first]?.words as string[] | undefined;
    if (words === undefined) return;
    open.push(first);
    for (skip(false); redirected(); skip(false)) redirection(words);
    open.pop();
  }
  function group(): void {
    const close = here("{") ? "}" : ")";
    at++;
    commands(() => here(close));
    at++;
  }
  function test(): void {
    while (!/^\s\]\]/.test(text.slice(at, at + 3))) {
      if (at >= text.length) fail("no end to the test");
      if (here('"')) double();
      else if (here("$'")) dollarSingle();
      else if (here("'")) single();
      else expansion(false);
    }
    at += 3;
  }
  function choice(): void {
    at += 4;
    skip();
    word();
    skip();
    at += "in".length;
    const over = (): boolean => /^esac(?=[\s;&|)]|$)/.test(text.slice(at, at + 5));
    for (skip(); !over(); skip()) {
      if (here("(")) at++;
      for (skip(); !here(")"); skip()) { if (here("|")) at++; else word(); }
      at++;
      commands(() => here(";;") || over());
      if (here(";;")) at += 2;
    }
    at += "esac".length;
  }

  /** Reads one command and gives its place in the list. */
  function simple(after: number): number {
    const from = at;
    const words: string[] = [];
    const self = found.length;
    const command = { file, line: lineAt(from), fn: functions.at(-1) ?? "", words, text: "", within: open.at(-1) ?? -1, after };
    found.push(command);
    open.push(self);
    let to = from;
    for (skip(false); at < text.length; skip(false)) {
      if (redirected()) redirection(words);
      else if (/^[\n;&|)]/.test(text[at] ?? "") || ticks && here("`")) break;
      else { words.push(word()); to = at; }
    }
    open.pop();
    command.text = text.slice(from, to);
    return self;
  }

  commands(() => at >= text.length);
  return found;
}

// ---- the places

/** What a place of the shell does: it refuses, it asks the person, or it tells Claude something no one asked for. */
export type Kind = "refuses" | "asks" | "tells";
export interface Place {
  readonly file: string;
  readonly line: number;
  /** The shell's function, or "" outside any. */
  readonly fn: string;
  readonly kind: Kind;
  /** The sentence as it is written, with what its command takes beside it. */
  readonly said: string;
}

/** The functions that are handed a sentence and say it. A function that hands them its own argument is found by following it. */
const SAYS: ReadonlyMap<string, Kind> = new Map([
  ...["refuse", "fold_block", "die", "usage", "booked_usage", "gate_usage", "_wt_refuse", "_co_refuse", "_refuse_selfrefuse", "_rm_leftover", "_pa_finish"].map((name) => [name, "refuses"] as const),
  ["fold_ask", "asks"] as const,
  ...["fold_context", "tick_owe", "watch_owe"].map((name) => [name, "tells"] as const),
]);
/** The hook whose printed words Claude Code hands to Claude. */
const TELLING_HOOK = "hooks/session-start.sh";
/** What writes its words out. */
const PRINTS: ReadonlySet<string> = new Set(["printf", "echo", "say", "cat", "contract", "_wt_say"]);
const PROGRAMS: ReadonlySet<string> = new Set(["awk", "jq", "sed"]);
/** The fields of a hook's answer that Claude Code shows to Claude or to the person. */
const CONTEXT = /additionalContext|systemMessage/;
/** The shell's own words for a refusal, in a sentence no function above is handed. */
const REFUSAL = /\b(?:refused|denied|REFUSED|WOULD REFUSE|would refuse|refusing)\b/;
const DECLARES: ReadonlySet<string> = new Set(["local", "export", "declare", "readonly", "typeset"]);

const ASSIGNS = /^([A-Za-z_]\w*)(?:\[[^\]]*\])?\+?=/;

/** A text without what the shell or `printf` puts in it. */
const ownText = (text: string): string =>
  text.replace(/\$\{[^{}]*\}|\$\w+|\\[a-z]|\\\d+|%[-.\d]*[a-z]/g, " … ");
/** What a list of names holds none of, and a sentence given to a variable does. */
const JOINS = /(?<![-\w])(?:a|an|the|is|are|was|has|have|had|holds?|no|not|none|nothing|of|to|in|on|at|by|as|it|its|and|or|but|so|if|for|from|with|that|this|than|then|each|only|cannot|could|until|first|refused)(?![-\w])/i;
/** Three words that are no path, no option and no value make a sentence. */
const isSentence = (text: string): boolean => (ownText(text).match(/(?<![\w$./=-])[A-Za-z][a-z']*(?![\w=(/]|\.\w)/g) ?? []).length >= 3 && (!ASSIGNS.test(text) || JOINS.test(ownText(text)));
/** Whether a word holds a program in awk or jq, whose own texts may be sentences; the program is none. */
const isProgram = (word: string): boolean => /^(?:\w+\+?=)?[^ ]*'/.test(word) && /[{(|]/.test(word) && /\b(?:print|printf|function|def|return|getline|index|split|select|line_kv|test)\b/.test(word);
/** Whether a word holds a table, a row a line and a tab between its cells. */
const isTable = (word: string): boolean => (word.match(/\t.*\n/g) ?? []).length > 3;
/** A text with each of its substitutions left out. */
function withoutSubstitutions(text: string): string {
  let own = "";
  for (let at = 0, depth = 0; at < text.length; at++) {
    if (depth > 0) depth += text[at] === "(" ? 1 : text[at] === ")" ? -1 : 0;
    else if (text.startsWith("$(", at)) { own += "…"; depth = 1; at++; }
    else own += text[at];
  }
  return own;
}
/** Where the sentences of a word start, and each as it is written: the whole word, or a line of a program or a table. */
function sentencesIn(word: string): readonly { readonly from: number; readonly said: string }[] {
  if (!isProgram(word) && !isTable(word)) return isSentence(word) ? [{ from: 0, said: word }] : [];
  let from = 0;
  return word.split("\n").map((line) => { const one = { from, said: line.trim() }; from += line.length + 1; return one; })
    .filter(({ said }) => {
      if (isTable(word)) return said.split("\t").some((cell) => /[a-z][?.]$/.test(cell) && isSentence(cell));
      const texts = said.startsWith("#") ? [] : [...said.matchAll(/"((?:[^"\\]|\\.)*)"/g)].map((one) => one[1] ?? "");
      return texts.some((one) => /[a-z]{2} [a-z]{2}/.test(one)) && isSentence(texts.join(" … "));
    });
}

const listIn = <K, V>(map: Map<K, V[]>, key: K): V[] => {
  const list = map.get(key) ?? [];
  map.set(key, list);
  return list;
};

/** Every place in these files, given as the commands of each, in the order they are written. */
export function placesIn(files: readonly (readonly Command[])[]): readonly Place[] {
  const all: (Command & { readonly name: string; readonly args: readonly string[] })[] = [];
  const under = new Map<number, number[]>();
  const bodies = new Map<string, number[]>();
  const calls = new Map<string, number[]>();
  const values = new Map<string, { readonly at: number; readonly word: string }[]>();
  for (const commands of files) {
    const first = all.length;
    for (const one of commands) {
      const at = all.length;
      const [within, after] = [one.within, one.after].map((place) => (place < 0 ? -1 : first + place)) as [number, number];
      const named = one.words.findIndex((word) => !ASSIGNS.test(word));
      const name = named < 0 ? "" : one.words[named] ?? "";
      const args = named < 0 ? [] : one.words.slice(named + 1);
      all.push({ ...one, within, after, name, args });
      listIn(under, within).push(at);
      listIn(bodies, one.fn).push(at);
      listIn(calls, name).push(at);
      for (const word of [...one.words.slice(0, named < 0 ? undefined : named), ...(DECLARES.has(name) ? args : [])]) {
        const set = ASSIGNS.exec(word)?.[1];
        if (set !== undefined) listIn(values, set).push({ at, word });
      }
      if (name === "printf" && args[0] === "-v") listIn(values, args[1] ?? "").push({ at, word: args.slice(2).join(" ") });
      if (name === "read") for (const word of args) if (/^\w+$/.test(word)) listIn(values, word).push({ at, word: args.at(-1) ?? "" });
    }
  }
  /** A function that shifts its arguments may hand on any of them under any number. */
  const shifts = new Set((calls.get("shift") ?? []).map((at) => all[at]?.fn));
  const found = new Map<string, Place & { readonly at: number }>();
  const seen = new Set<string>();
  const again = (key: string): boolean => seen.size === seen.add(key).size;

  function place(at: number, kind: Kind, from = 0, said = all[at]?.text ?? ""): void {
    const one = all[at];
    if (one === undefined || one.name === "read" || SAYS.has(one.fn)) return;
    const line = one.line + one.text.slice(0, from).split("\n").length - 1;
    const key = `${at} ${from}`;
    if (!found.has(key)) found.set(key, { at, file: one.file, line, fn: one.fn, kind, said });
  }

  /**
   * A word that is said, or that goes into what is said. `entered` says that the function it stands in was reached by one
   * call, whose own words are followed from there: its arguments are then not looked for in its other calls.
   */
  function word(at: number, text: string, kind: Kind, entered: boolean): void {
    const one = all[at];
    if (one === undefined || SAYS.has(one.fn) || again(`word ${at} ${entered} ${text}`)) return;
    const inside = (under.get(at) ?? []).filter((inner) => text.includes(all[inner]?.text ?? ""));
    const rest = inside.reduce((left, inner) => left.replace(all[inner]?.text ?? "", () => "…"), text);
    const own = isProgram(rest) ? rest : withoutSubstitutions(rest);
    for (const { from, said } of sentencesIn(own)) {
      if (isProgram(own) || isTable(own)) place(at, kind, one.text.indexOf(text) + from, said);
      else place(at, kind);
    }
    for (const inner of inside) output(inner, kind, entered);
    for (const [, name = ""] of text.matchAll(/\$\{?[!#]?([A-Za-z_]\w*)/g)) value(name, one, kind, entered);
    if (kind !== "refuses" || entered || one.fn === "") return;
    for (const [, number = ""] of text.matchAll(/\$\{?([1-9@*])/g)) argument(one.fn, number, kind);
  }
  /**
   * What a variable may hold where it is used. One in small letters is its function's own, or, where that function gives it
   * nothing, another's in the same file.
   */
  function value(name: string, user: Command, kind: Kind, entered: boolean): void {
    const everywhere = values.get(name) ?? [];
    const near = everywhere.filter(({ at }) => all[at]?.file === user.file);
    const own = near.filter(({ at }) => all[at]?.fn === user.fn);
    const given = kind === "tells" ? own : /^_*[A-Z]/.test(name) ? (kind === "refuses" ? everywhere : near) : own.some(({ word: text }) => !/=(?:""|'')?$/.test(text)) ? own : near;
    for (const { at, word: text } of given) word(at, text, kind, entered);
  }
  function argument(fn: string, number: string, kind: Kind): void {
    if (again(`argument ${fn} ${number}`)) return;
    for (const at of calls.get(fn) ?? []) {
      const args = all[at]?.args ?? [];
      const given = /\d/.test(number) && !shifts.has(fn) ? args.slice(Number(number) - 1, Number(number)) : args;
      for (const text of given) word(at, text, kind, false);
    }
  }
  /** What a command writes out. A refusal alone is followed into other functions. */
  function output(at: number, kind: Kind, entered: boolean): void {
    const one = all[at];
    if (one === undefined || kind !== "refuses" || again(`output ${at} ${entered}`)) return;
    const body = bodies.get(one.name) ?? [];
    if (one.name === "" || !(PRINTS.has(one.name) || PROGRAMS.has(one.name) || body.length > 0)) return;
    for (const text of one.args) if (!PROGRAMS.has(one.name) || isProgram(text) || /^"?(?:\$\{?[A-Z_]+\}?)+"?$/.test(text)) word(at, text, kind, entered);
    if (!PRINTS.has(one.name)) for (const inner of body) if ((all[inner]?.within ?? -1) < 0) output(inner, kind, true);
  }
  const say = (at: number, kind: Kind): void => {
    if (!(all[at]?.words ?? []).some(isProgram) || SAYS.has(all[at]?.name ?? "")) place(at, kind);
    for (const text of all[at]?.args ?? []) word(at, text, kind, false);
  };

  // A sentence that serves two kinds is of the first: the questions are the fewest, and what is told is the least followed.
  all.forEach(({ name }, at) => { if (SAYS.get(name) === "asks") say(at, "asks"); });
  all.forEach(({ name, args }, at) => { if (SAYS.get(name) === "refuses" && args[0] !== "allow") say(at, "refuses"); });
  const last = new Set(all.filter(({ text }) => /^(?:exit|return) [1-9]/.test(text)).map(({ after }) => after));
  all.forEach(({ name, words, args }, at) => {
    const said = PRINTS.has(name) ? args.filter((text) => isSentence(text) || /\bREFUSED\b/.test(ownText(text))) : name === "" ? words.filter(isSentence) : [];
    if (said.some((text) => REFUSAL.test(ownText(text))) || PRINTS.has(name) && said.length > 0 && last.has(at)) say(at, "refuses");
  });
  all.forEach(({ name, text, args, file, fn }, at) => {
    const told = name === "jq" && CONTEXT.test(text) || file === TELLING_HOOK && !fn.startsWith("loader_") && PRINTS.has(name) && args.some(isSentence);
    if (SAYS.get(name) === "tells" || told) say(at, "tells");
  });

  // Values given one after another are one sentence's parts.
  const places: (Place & { readonly at: number })[] = [];
  for (const one of [...found.values()].sort((a, b) => a.at - b.at || a.line - b.line)) {
    const before = places.at(-1);
    if (before !== undefined && all[one.at]?.name === "" && all[before.at]?.name === "" && all[one.at]?.after === before.at) {
      places[places.length - 1] = { ...before, at: one.at, said: `${before.said}\n${one.said}` };
    } else places.push(one);
  }
  // Two calls with the same words on one line are one place.
  const keys = new Set<string>();
  return places.map(({ at: _, ...one }) => one).filter((one) => keys.size !== keys.add(JSON.stringify(one)).size);
}

// ---- the files

/** The modules of the domain that hold rules, in the order they are built. */
export const MODULES = ["shell-command", "plan", "run", "agents", "evidence", "admission", "steps", "landing", "permissions", "install", "report", "monitor", "close-out"] as const;
/** The files of places: one a module, and one for the places that have none yet. */
export const LISTS = [...MODULES, "unplaced"] as const;
export type Lists = Readonly<Record<(typeof LISTS)[number], readonly string[]>>;

const FOLDER = join(ROOT, "rules/shell-places");

/** The commit whose places the files hold. */
export function placedCommit(): string {
  const commit = readFileSync(join(FOLDER, "COMMIT"), "utf8").trim();
  if (!/^[0-9a-f]{40}$/.test(commit)) throw new Error(`rules/shell-places/COMMIT names no commit: ${commit}`);
  return commit;
}
/** Every place of the shell at a commit: its hooks, its scripts and its setup, and not its tests or what only builds it. */
export function placesAt(commit: string): readonly Place[] {
  const files = filesAt(commit).filter((path) => path.endsWith(".sh") && !/^(?:tests|tools|agents-src)\//.test(path));
  return placesIn(files.map((path) => commandsOf(path, fileAt(commit, path))));
}
/** A place as a line of its file, before what carries it. */
export const lineOf = ({ file, line, fn, kind, said }: Place): string =>
  [file, line, fn === "" ? "-" : fn, createHash("sha256").update(said).digest("hex").slice(0, 12), kind].join("\t");

const pathOf = (list: string): string => join(FOLDER, `${list}.tsv`);
export const readLists = (): Lists =>
  Object.fromEntries(LISTS.map((list) => [list, readFileSync(pathOf(list), "utf8").split("\n").filter((line) => line !== "")])) as unknown as Lists;

/** The files as they must stand for what was found, each place in the file and with the last column it has in `lists`. */
export function deal(found: readonly Place[], lists: Lists): Lists {
  const was = new Map<string, { readonly list: (typeof LISTS)[number]; readonly line: string; readonly carried: string }[]>();
  const sentence = ([file, , ...rest]: readonly string[]): string => [file, ...rest.slice(0, 3)].join("\t");
  for (const list of LISTS) {
    for (const one of lists[list]) {
      const cells = one.split("\t");
      listIn(was, sentence(cells)).push({ list, line: cells[1] ?? "", carried: cells[5] ?? "" });
    }
  }
  const now = Object.fromEntries(LISTS.map((list) => [list, [] as string[]])) as Record<(typeof LISTS)[number], string[]>;
  for (const place of found) {
    const line = lineOf(place);
    const same = was.get(sentence(line.split("\t"))) ?? [];
    // The same sentence may stand twice in one function: the line tells the two apart while it stands.
    const [old] = same.splice(Math.max(0, same.findIndex((one) => one.line === `${place.line}`)), 1);
    now[old?.list ?? "unplaced"].push(`${line}\t${old?.carried ?? ""}`);
  }
  return now;
}

if (import.meta.main) {
  const [act = "", of = ""] = process.argv.slice(2);
  if (act === "find" && /^[0-9a-f]{40}$/.test(of)) {
    const lists = deal(placesAt(of), readLists());
    for (const list of LISTS) writeFileSync(pathOf(list), lists[list].map((line) => `${line}\n`).join(""));
    writeFileSync(join(FOLDER, "COMMIT"), `${of}\n`);
    for (const list of LISTS) console.log(`${list}\t${lists[list].length}`);
  } else if (act === "show" && LISTS.some((list) => list === of)) {
    const said = new Map(placesAt(placedCommit()).map((place) => [lineOf(place), place.said]));
    for (const line of readLists()[of as (typeof LISTS)[number]]) {
      console.log(`${line}\n${(said.get(line.split("\t").slice(0, 5).join("\t")) ?? "no such place").replace(/^/gm, "    ")}`);
    }
  } else {
    console.error(`usage: bun tools/ts/shell-places.ts find <commit, whole> | show <${LISTS.join("|")}>`);
    process.exitCode = 1;
  }
}
