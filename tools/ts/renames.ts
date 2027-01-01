// Where a page of the released plugin tells somebody to run something of bionic's: a script, a command of one, a named question, a
// function of a library, an option of one, or a word to bionic inside a shell command. And the table of renames, rules/renames.tsv,
// which gives for each such place what stands there in 3.0.0.
//
//   bun tools/ts/renames.ts places [<page>]   prints each place still to be changed in the pages as they stand, page by page
//   bun tools/ts/renames.ts page <page>       prints the page of the release with the table applied to it
import { existsSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { diff } from "node:util";
import { OWN_TOOL } from "../../payload/ts/claude-code/events-in.ts";
import { isEventName } from "../../payload/ts/events/table.ts";
import { isToolName, spoken, TOOL_NAMES } from "../../payload/ts/tool-calls/table.ts";
import { rowsOf } from "./record.ts";
import { fileAt, filesAt, FINAL_BUILD, run } from "./recorded.ts";
import { ROOT } from "./sandbox.ts";

// ---- the pages

/** The text of each page, by its path in the repository. */
export type Pages = ReadonlyMap<string, string>;
const TEMPLATES = "agents-src/templates/";
const WRITTEN = /^(?:agents-src\/blocks\/.*\.md|agents-src\/templates\/.*\.md\.tmpl|skills\/.*\.md)$/;
/** The pages somebody writes, among the paths of a tree. One the renderer makes from them is held to them by the renderer's own test. */
export function pagesIn(paths: readonly string[]): readonly string[] {
  const rendered = new Set(paths.filter((path) => path.startsWith(TEMPLATES)).map((path) => path.slice(TEMPLATES.length).replace(/\.tmpl$/, "")));
  return paths.filter((path) => WRITTEN.test(path) && !rendered.has(path)).sort();
}
/** The pages of the release. */
export const releasedPages = (): Pages => new Map(pagesIn(filesAt(FINAL_BUILD)).map((path) => [path, fileAt(FINAL_BUILD, path)]));
/** The pages as they stand in the folder, one that git does not know yet among them. */
export function standingPages(): Pages {
  const paths = run("git", ["ls-files", "--cached", "--others", "--exclude-standard"]).toString().split("\n").filter((path) => existsSync(join(ROOT, path)));
  return new Map(pagesIn(paths).map((path) => [path, readFileSync(join(ROOT, path), "utf8")]));
}

// ---- what the shell is asked by

const JOBS = rowsOf(join(ROOT, "rules/jobs.tsv")).map(([id = "", shell = "", , kind = "", by = ""]) => ({ id, forms: shell.split(" · "), kind, by: by.split(", ") }));
/** The words of the job list, which is the one list of every form the shell is asked in. */
const WORDS = (() => {
  const [commands, options, functions] = [new Set<string>(), new Set<string>(), new Set<string>()];
  for (const form of JOBS.flatMap(({ forms }) => forms)) {
    const [script = "", first = ""] = form.replace(/ <plan> /, " ").split(" ");
    if (script.includes("/lib/")) functions.add(first);
    else if (/^[a-z][a-z-]*$/.test(first)) commands.add(first);
    for (const option of form.match(/(?<![\w-])--[a-z][a-z-]*\+?/g) ?? []) options.add(option);
  }
  return { commands, options, functions } as const;
})();

/** What cannot stand anywhere in a page but to have something of bionic's run, or to speak of that. */
const SIGNS: readonly RegExp[] = [
  // A script. The name of a test file alone is a name, and a shell started on one is a command.
  /\S*(?<!\.test)\.sh\b/,
  /(?<![\w-])(?:ba|z)?sh (?:-\S+ )*\S*\.sh\b/,
  // The plugin's folder by itself, said to explain a command. A path in that folder is a page to read.
  /<plugin-root>(?!\/)/,
  // A word to bionic in a command's environment. The names left out are those a project's own command reads.
  /\b(?!BIONIC_CHECK_|BIONIC_LANDING_|BIONIC_TEST_TIMING\b)BIONIC_[A-Z_]+|\bFARM_OUT_ALLOW\b/,
  /\bdispatch-preflight\b/,
  // The one slash name that is gone.
  /\/bionic:sitrep\b/,
];
/** A command of two words or more is no word of the language, so it is one wherever it stands. With a colon behind it, it is a setting,
 * and in quotes the value of an argument. */
const JOINED = [...WORDS.commands].filter((command) => command.includes("-")).sort((a, b) => b.length - a.length);
const ANY_SIGN = new RegExp([...SIGNS.map(({ source }) => source), `(?<![\\w="-])(?:${JOINED.join("|")})(?![\\w:-])`].join("|"));
const OPTION = /(?<![\w-])--[a-z][a-z-]*\+?/g;
const optionsIn = (text: string): readonly RegExpExecArray[] => [...text.matchAll(OPTION)].filter(([option]) => WORDS.options.has(option));
/** Whether the source of a wording of the program's, where a code span stands between escaped backticks, has somebody run bionic by a shell. */
export const runsBionic = (source: string): boolean =>
  ANY_SIGN.test(source) || optionsIn(source).length > 0 || [...source.matchAll(/\\`([\w-]+)(?=[ \\])/g)].some(([, first = ""]) => WORDS.commands.has(first) || WORDS.functions.has(first));

/**
 * What reads like a command of bionic's in a page of the release and is none, each passage with its reason. A passage is as long as it
 * takes to stand for that one meaning.
 */
export const NO_COMMAND: Readonly<Record<string, string>> = {
  "Invoked as `help`": "the argument of a skill, which the principal types",
  "(`help` prints the axis tables)": "the argument of a skill, which the principal types",
  "`--open` lists the open ones, `--all` every one": "the arguments of a slash name, which the principal types",
  "whose --open and --all list": "the arguments of a slash name, which the principal types",
  "`/bionic:decision --all`": "a slash name with its argument, which the principal types",
  "`--open` as formatted text, `--all` in": "the arguments of a slash name, which the principal types",
  "At `pr`, close-out": "a value of the setting `scale`",
  "**`step`** — the step this row runs at": "a column of the table of tasks",
  "`watch`/`duty`/`stop-said`": "a kind of file under `.bionic/tmp/`",
  "`landed <row> <commit> — owed: stop <name>`": "a line the program writes",
};

// ---- the pieces of a page

interface Piece {
  /** Where it begins in the text of its page. The backticks of a code span are not in it. */
  readonly from: number;
  readonly text: string;
  readonly as: "prose" | "span" | "block";
}
/** A page cut into what stands as code, each span and each line of a fenced block by itself, and what stands between. */
function piecesOf(page: string): readonly Piece[] {
  const pieces: Piece[] = [];
  const add = (from: number, to: number, as: Piece["as"]): void => { if (to > from) pieces.push({ from, text: page.slice(from, to), as }); };
  const addProse = (from: number, to: number): void => {
    let after = from;
    // A span may go on over the end of a line, and not over the end of a paragraph.
    for (const span of page.slice(from, to).matchAll(/`((?:[^`\n]|\n(?!\s*\n))+)`/g)) {
      add(after, from + span.index, "prose");
      add(from + span.index + 1, from + span.index + span[0].length - 1, "span");
      after = from + span.index + span[0].length;
    }
    add(after, to, "prose");
  };
  let [at, prose, fence] = [0, 0, ""];
  for (const line of page.split("\n")) {
    const mark = /^\s*(`{3,})/.exec(line)?.[1] ?? "";
    if (fence === "" && mark !== "") {
      addProse(prose, at);
      fence = mark;
    } else if (fence !== "") {
      if (mark === fence) fence = "";
      else add(at, at + line.length, "block");
      prose = at + line.length + 1;
    }
    at += line.length + 1;
  }
  if (fence !== "") throw new Error("a fenced block of a page does not end");
  addProse(Math.min(prose, page.length), page.length);
  return pieces;
}
const lineAt = (page: string, from: number): number => page.slice(0, from).split("\n").length;

// ---- the places

export interface Place {
  /** Where it begins and ends in the text of its page. */
  readonly from: number;
  readonly to: number;
  readonly line: number;
  readonly text: string;
}
/** Where a text stands in another, each time. */
function timesIn(page: string, text: string): readonly { readonly from: number; readonly to: number }[] {
  const found = [];
  for (let from = page.indexOf(text); from !== -1; from = page.indexOf(text, from + 1)) found.push({ from, to: from + text.length });
  return found;
}
/** Every place of a page that tells somebody to run something of bionic's. */
export function placesIn(page: string): readonly Place[] {
  const kept = Object.keys(NO_COMMAND).flatMap((passage) => timesIn(page, passage));
  const found = piecesOf(page).flatMap(({ from, text, as }) => {
    const signs = [
      ...text.matchAll(new RegExp(ANY_SIGN.source, "g")),
      ...optionsIn(text),
      // The first word of what stands as code is what it runs.
      ...(as === "prose" ? [] : [...text.matchAll(/^\s*(\S+)/g)].filter(([, first = ""]) => WORDS.commands.has(first) || WORDS.functions.has(first))),
    ];
    // A span is one place, whatever it holds. A line of a block may say more than what is run.
    if (as === "span") return signs.length > 0 ? [{ from, to: from + text.length }] : [];
    return signs.map((sign) => ({ from: from + sign.index, to: from + sign.index + sign[0].length }));
  });
  return found
    .filter((place) => !kept.some((passage) => passage.from <= place.from && place.to <= passage.to))
    .sort((a, b) => a.from - b.from)
    .map(({ from, to }) => ({ from, to, line: lineAt(page, from), text: page.slice(from, to) }));
}

// ---- the table of renames

export interface Rename {
  /** What stands in a page of the release, to the letter. */
  readonly was: string;
  /** What stands there in 3.0.0. */
  readonly now: string;
  /** What the change follows from: jobs of the job list, listed events, or entries of the record of differences. */
  readonly by: readonly string[];
}
/** The end of a line inside a cell of the table. */
const LINE_END = "⏎";
const withLines = (cell: string): string => cell.replaceAll(LINE_END, "\n");
export const readRenames = (rows: readonly (readonly string[])[]): readonly Rename[] =>
  rows.map((row) => {
    const [was = "", now = "", by = ""] = row;
    if (row.length !== 3 || was === "" || by === "") throw new Error(`a line of the table of renames has not its three columns: ${row.join(" | ")}`);
    return { was: withLines(was), now: withLines(now), by: by.split(", ") };
  });
export const RENAMES: readonly Rename[] = readRenames(rowsOf(join(ROOT, "rules/renames.tsv")));

const DIFFERENCE = "difference ";
/** What is wrong with what a line says its change follows from, and with the tools it puts in the page, where the record of differences has so many entries, numbered from 1. */
export function sourceFaults({ now, by }: Rename, differences: number): readonly string[] {
  const isEntry = (source: string): boolean => source.startsWith(DIFFERENCE) && /^[1-9]\d*$/.test(source.slice(DIFFERENCE.length)) && Number(source.slice(DIFFERENCE.length)) <= differences;
  const named = new Set(mentionsIn(now).map(({ name }) => name));
  const found: string[] = [];
  const allowed = new Set<string>();
  for (const source of by) {
    const job = JOBS.find(({ id }) => id === source);
    if (job?.kind === "tool") {
      const tools = TOOL_NAMES.filter((name) => job.by.includes(spoken(name)));
      if (!tools.some((name) => named.has(name))) found.push(`names no tool of ${source}`);
      for (const name of tools) allowed.add(name);
    } else if (job?.kind !== "event" && !isEventName(source) && !isEntry(source)) {
      found.push(`follows from "${source}", which is no job of a tool or an event, no listed event and no entry of the record of differences`);
    }
  }
  return [...found, ...[...named].filter((name) => !allowed.has(name)).map((name) => `names the tool ${name}, which none of ${by.join(", ")} gives`)];
}

/**
 * Each place of a page that not exactly one line of the table covers, and each time a line stands in the page and covers no place. Only
 * an entry of the record of differences may change a sentence that runs nothing.
 */
export function coverFaults(page: string, renames: readonly Rename[]): readonly string[] {
  const places = placesIn(page);
  const times = renames.flatMap(({ was, by }) => timesIn(page, was).map((time) => ({ ...time, was, by })));
  return [
    ...places.flatMap((place) => {
      const covers = times.filter(({ from, to }) => from <= place.from && place.to <= to);
      return covers.length === 1 ? [] : [`${place.line}: ${covers.length} lines of the table for ${place.text}`];
    }),
    ...times.filter(({ from, to, by }) => !by.some((source) => source.startsWith(DIFFERENCE)) && !places.some((place) => from <= place.from && place.to <= to)).map(({ from, was }) => `${lineAt(page, from)}: no place at ${was}`),
  ];
}
/** A page with every line of the table applied to it. */
export function renamed(page: string, renames: readonly Rename[]): string {
  const times = renames.flatMap(({ was, now }) => timesIn(page, was).map((time) => ({ ...time, now }))).sort((a, b) => a.from - b.from);
  let [out, after] = ["", 0];
  for (const { from, to, now } of times) {
    if (from < after) throw new Error(`two lines of the table meet at line ${lineAt(page, from)}`);
    out += page.slice(after, from) + now;
    after = to;
  }
  return out + page.slice(after);
}
/** Where a page of the release stands in 3.0.0: a skill's folder has the skill's slash name. */
export function pathNow(path: string, renames: readonly Rename[]): string {
  const moved = renames.find(({ was }) => was.startsWith("/bionic:") && path.startsWith(`skills/${was.slice("/bionic:".length)}/`));
  return moved === undefined ? path : path.replace(moved.was.slice("/bionic:".length), moved.now.slice("/bionic:".length));
}

// ---- the calls of a page

/**
 * A tool of bionic's named in a page: the name after the part every whole name begins with, and the arguments as they are written. In a
 * table of a page a `|` stands with a backslash before it, which is not the argument's.
 */
export interface Mention {
  readonly line: number;
  readonly name: string;
  readonly given: string | null;
}
const OWN_NAME = new RegExp(`${OWN_TOOL}([\\w-]*)`, "g");
/** A call, alone in its span or its line. A line of a brief has its label before it. */
const CALL = new RegExp(`^\\s*(?:[A-Z][\\w-]*: )?${OWN_TOOL}([\\w-]+)(?: (\\{.*\\}))?$`, "s");
/** What a line of a fenced block says of itself, behind what it holds. */
const REMARK = / {2,}# .*$/s;
interface Named {
  /** Where it begins in its piece. */
  readonly at: number;
  readonly name: string;
  readonly given: string | null;
}
/** The tools a piece of a page names. */
function namedIn({ text, as }: Piece): readonly Named[] {
  const remark = as === "block" ? REMARK.exec(text)?.[0] ?? "" : "";
  const call = as !== "prose" ? CALL.exec(text.slice(0, text.length - remark.length)) : null;
  const first = call === null ? [] : [{ at: 0, name: call[1] ?? "", given: call[2]?.replaceAll("\\|", "|") ?? null }];
  return [...first, ...[...(call === null ? text : remark).matchAll(OWN_NAME)].map((one) => ({ at: one.index, name: one[1] ?? "", given: null }))];
}
/** Every tool of bionic's that a page names. */
export const mentionsIn = (page: string): readonly Mention[] =>
  piecesOf(page).flatMap((piece) => namedIn(piece).map(({ at, name, given }) => ({ line: lineAt(page, piece.from + at), name, given })));
/** Arguments that stand alone in a code span, and the tool they belong to: the one the page named last. */
export interface Fragment {
  readonly line: number;
  readonly of: string | null;
  readonly written: string;
}
export function fragmentsIn(page: string): readonly Fragment[] {
  const found: Fragment[] = [];
  let of: string | null = null;
  for (const piece of piecesOf(page)) {
    if (piece.as === "span" && /^"[\w-]+": /.test(piece.text)) found.push({ line: lineAt(page, piece.from), of, written: piece.text });
    of = namedIn(piece).at(-1)?.name ?? of;
  }
  return found;
}
/** The front matter of a page names tools in a list, with nothing else beside a name. */
const LISTED = /^(?:allowed-)?tools: .*$/;
/** What is wrong with the way a page writes the tools it names. */
export function writingFaults(page: string): readonly string[] {
  const front = /^---\n.*?\n---\n/s.exec(page)?.[0].length ?? 0;
  return piecesOf(page).flatMap(({ from, text, as }) => {
    const line = lineAt(page, from);
    if (as === "prose") {
      return [...text.matchAll(OWN_NAME)].flatMap((one) => {
        const at = from + one.index;
        const whole = page.split("\n")[lineAt(page, at) - 1] ?? "";
        return at < front && LISTED.test(whole) ? [] : [`${lineAt(page, at)}: ${one[0]} stands outside a code span`];
      });
    }
    const said = as === "block" ? text.replace(REMARK, "") : text;
    const first = /^\s*([\w-]*)/.exec(said)?.[1] ?? "";
    if (isToolName(first) || TOOL_NAMES.some((name) => spoken(name) === text)) return [`${line}: ${text} names a tool by less than its whole name`];
    return said.includes(OWN_TOOL) && !CALL.test(said) ? [`${line}: ${text} is not a whole name alone, or with its arguments as JSON`] : [];
  });
}

// ---- the comparison of two pages

/** A term of the glossary, and every form of each word it replaced. */
export interface Term {
  readonly term: string;
  readonly replaced: readonly string[];
}
/** The glossary's rows. Brackets behind a replaced word say in which sense it was replaced, and a `-` that none was. */
export const readGlossary = (rows: readonly (readonly string[])[]): readonly Term[] =>
  rows.map(([term = "", , replaced = "-"]) => ({ term, replaced: replaced === "-" ? [] : replaced.split("; ").flatMap((entry) => entry.replace(/ \(.*\)$/, "").split(", ")) }));
export const GLOSSARY: readonly Term[] = readGlossary(rowsOf(join(ROOT, "rules/glossary.tsv")));

/** One entry of the glossary that replaced a word: each form of the word, and the term, cut as `cut` does. */
interface Replaced {
  readonly forms: readonly (readonly string[])[];
  readonly term: readonly string[];
}
const cut = (text: string): readonly string[] => text.match(/[\p{L}\p{N}_]+|[^\s\p{L}\p{N}_]/gu) ?? [];
const lower = (text: string): string => text.toLowerCase();
const REPLACED: readonly Replaced[] = GLOSSARY.filter(({ replaced }) => replaced.length > 0).map(({ term, replaced }) => ({ term: cut(lower(term)), forms: replaced.map((form) => cut(lower(form))) }));
const ARTICLES = new Set(["a", "an", "the"]);
/** The length of a word that only joins the others of a term, such as "of", and stands for no term by itself. */
const SMALL = 3;
/** Whether a word is a form of a term's word: its plural, or what was or is done. */
function isFormOf(word: string, of: string): boolean {
  const stems = [of, of.replace(/e$/, ""), of.replace(/y$/, "i"), of + of.slice(-1)];
  return word === of || stems.some((stem) => ["s", "es", "ed", "d", "ing"].some((end) => word === stem + end));
}
/**
 * Whether one text says what another says, when each word the glossary replaced may have become its term. How far the two agree is given,
 * in the words of the second, where they do not.
 */
function agree(was: readonly string[], is: readonly string[]): { readonly ok: boolean; readonly upTo: number } {
  const [before, after] = [was.map(lower), is.map(lower)];
  const seen = new Set<string>();
  const open: (readonly [number, number])[] = [[0, 0]];
  let upTo = 0;
  for (let next = open.pop(); next !== undefined; next = open.pop()) {
    const [i, j] = next;
    if (seen.has(`${i} ${j}`)) continue;
    seen.add(`${i} ${j}`);
    upTo = Math.max(upTo, j);
    if (i === was.length && j === is.length) return { ok: true, upTo };
    for (const { forms, term } of REPLACED) {
      for (const form of forms) {
        if (!form.every((word, at) => before[i + at] === word)) continue;
        // A term of two words may lose one of them where the sentence has it already, and a word that says what is done takes an article.
        for (let to = j; to < after.length && to - j < term.length + 2; to += 1) {
          const word = after[to] ?? "";
          if (!ARTICLES.has(word) && !term.some((one) => isFormOf(word, one))) break;
          if (word.length > SMALL) open.push([i + form.length, to + 1]);
        }
      }
    }
    const [a, b] = [before[i], after[j]];
    if (a !== undefined && b !== undefined && ARTICLES.has(a) && ARTICLES.has(b)) open.push([i + 1, j + 1]);
    if (was[i] !== undefined && was[i] === is[j]) open.push([i + 1, j + 1]);
  }
  return { ok: false, upTo };
}

interface Paragraph {
  readonly line: number;
  /** Its words with one blank between, so that where a line ends says nothing. */
  readonly text: string;
}
function paragraphsOf(page: string): readonly Paragraph[] {
  const found: { line: number; text: string }[] = [];
  let inside = false;
  for (const [at, line] of page.split("\n").entries()) {
    const words = line.trim().replace(/\s+/g, " ");
    const last = found.at(-1);
    if (words !== "" && inside && last !== undefined) last.text += ` ${words}`;
    else if (words !== "") found.push({ line: at + 1, text: words });
    inside = words !== "";
  }
  return found;
}
/** The list of tools a role's page has in its front matter, which the release's has not. The test of the role pages holds it to the table of tools. */
const ROLE_TOOLS = new RegExp(`^(---\\n(?:(?!---\\n).*\\n)*?)tools: .*${OWN_TOOL}.*\\n`);
/**
 * Where a page says something other than the page of the release does, when the table is applied to both and each replaced word of the
 * glossary may have become its term. A place not yet changed is no difference: the table is applied there too.
 */
export function differencesOf(released: string, standing: string, renames: readonly Rename[]): readonly string[] {
  const [was, is] = [paragraphsOf(renamed(released, renames)), paragraphsOf(renamed(standing.replace(ROLE_TOOLS, "$1"), renames))];
  const found: string[] = [];
  let at = 0;
  let [gone, come]: [string[], string[]] = [[], []];
  const compare = (): void => {
    const [before, after] = [cut(gone.join("\n")), cut(come.join("\n"))];
    const { ok, upTo } = agree(before, after);
    const line = is[Math.max(0, at - Math.max(1, come.length))]?.line ?? 1;
    if (!ok) found.push(`${line}: differs at "${after.slice(Math.max(0, upTo - 4), upTo + 6).join(" ")}"`);
    [gone, come] = [[], []];
  };
  for (const [side, text] of diff(was.map((one) => one.text), is.map((one) => one.text))) {
    if (side === 0) {
      if (gone.length + come.length > 0) compare();
      at += 1;
    } else if (side === WAS) gone.push(text);
    else {
      come.push(text);
      at += 1;
    }
  }
  if (gone.length + come.length > 0) compare();
  return found;
}
/** The side `diff` gives a line of its first list. */
const WAS = diff(["first"], [""]).find(([, text]) => text === "first")?.[0];

// ---- the two commands

function main(words: readonly string[]): number {
  const [act = "", page = ""] = words;
  if (act === "places" && words.length <= 2) {
    for (const [path, text] of standingPages()) {
      if (page !== "" && page !== path) continue;
      for (const place of placesIn(text)) console.log(`${path}:${place.line}\t${place.text.replaceAll("\n", LINE_END)}`);
    }
    return 0;
  }
  const released = act === "page" && words.length === 2 ? releasedPages().get(page) : undefined;
  if (released === undefined) {
    console.error("usage: bun tools/ts/renames.ts places [<page>] | page <page of the release>");
    return 2;
  }
  process.stdout.write(renamed(released, RENAMES));
  return 0;
}
if (import.meta.main) process.exit(main(process.argv.slice(2)));
