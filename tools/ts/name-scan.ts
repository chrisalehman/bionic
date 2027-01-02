// The one search for private text. It looks in everything a push of a range of commits would publish, and never in the working files: the
// files of the head and their names, every object the range brings, the message and the people of each commit, and every tag of one of them.
// What it looks for is a private list, a file kept outside every checkout with one entry on a line. Empty lines and those that begin with
// `#` are passed over and counted all the same, for an entry is only ever named by the number of its line: no entry is printed, none is a
// word of a command, and none is written anywhere. What is found is told by numbers and by git's own ids, and a name of a file or of a
// branch is told only where no entry stands in it.
import { existsSync, readFileSync, realpathSync, statSync } from "node:fs";
import { dirname } from "node:path";
import { short } from "../../payload/ts/core/text/commit.ts";
import { linesOf, run } from "./recorded.ts";

/** The search could not be made whole, so it has found out nothing. */
export class NotSearched extends Error {}

// ---- a text, and an entry in it

/** White space within a line, and what ends one. */
const LEVEL = "\\t\\x20\\xa0\\u1680\\u2000-\\u200a\\u202f\\u205f\\u3000";
const ENDS = "\\n\\v\\f\\r\\x85\\u2028\\u2029";
const SPACES = new RegExp(`[${LEVEL}${ENDS}]+`, "u");
const AROUND = new RegExp(`^[${LEVEL}${ENDS}]+|[${LEVEL}${ENDS}]+$`, "gu");

/** Two letters that differ only in their case become one: `ß` and `SS` too, and a sigma wherever it stands in its word. */
const folded = (text: string): string => text.replace(/[^\0-\x7f]/gu, (one) => one.toLowerCase().toUpperCase().toLowerCase()).toLowerCase();

export interface Entry {
  /** The number of its line in the list. */
  readonly line: number;
  readonly text: string;
  /** Its words, folded. */
  readonly words: readonly [string, ...string[]];
}
function entryOf(text: string, line: number): Entry {
  const [first = "", ...more] = folded(text).split(SPACES);
  return { line, text, words: [first, ...more] };
}
export const entriesIn = (list: string): readonly Entry[] => list.split("\n").flatMap((line, at) => {
  const text = line.replace(/^\ufeff/, "").replace(AROUND, "");
  return text === "" || text.startsWith("#") ? [] : [entryOf(text, at + 1)];
});

// Between two words of an entry stands white space within a line; or a side, one end of a line, and a side. A side is white space, at most
// 24 symbols and at most three tags, read in any way that fits: a `<` opens a tag or is a symbol. So a name is found that goes over the end
// of a line in a comment, a quotation, a list or marked text.
const SYMBOLS = 24;
const TAGS = 3;
const SYMBOL = `[^\\p{L}\\p{Nd}${LEVEL}${ENDS}]`;
const TAG = `<[^<>${ENDS}]{0,200}>`;
const PART = new RegExp(`[${LEVEL}]+|(${TAG})|(${SYMBOL})`, "uy");
/** As far as a side can go, whatever it holds. */
const SIDE = new RegExp(`(?:[${LEVEL}]|${TAG}|${SYMBOL})*`, "uy");
const SPACE = new RegExp(`[${LEVEL}]+`, "uy");
const END = new RegExp(`\\r\\n|[${ENDS}]`, "uy");

/** Where a pattern ends that stands at a place of the text, or null. */
function endOf(pattern: RegExp, text: string, at: number): number | null {
  pattern.lastIndex = at;
  return pattern.test(text) ? pattern.lastIndex : null;
}
function isSide(text: string): boolean {
  const within: number[] = [];
  let [symbols, tags] = [0, 0];
  PART.lastIndex = 0;
  while (PART.lastIndex < text.length) {
    const part = PART.exec(text);
    if (part === null) return false;
    const [, tag, symbol] = part;
    // One with a letter or a digit in it can only be a tag. The others are tags while there is room, those with the most symbols first.
    if (tag !== undefined && /[\p{L}\p{Nd}]/u.test(tag)) tags++;
    else if (tag !== undefined) within.push([...tag].filter((one) => !SPACES.test(one)).length);
    else if (symbol !== undefined) symbols++;
  }
  if (tags > TAGS) return false;
  return within.sort((a, b) => b - a).slice(TAGS - tags).reduce((all, one) => all + one, symbols) <= SYMBOLS;
}
/** Each place at which the next word stands, a gap after where the last one ended. */
function* afterGap(text: string, from: number, word: string): Generator<number> {
  const level = endOf(SPACE, text, from);
  if (level !== null && text.startsWith(word, level)) yield level;
  const left = endOf(SIDE, text, from) ?? from;
  const right = endOf(END, text, left);
  if (right === null || !isSide(text.slice(from, left))) return;
  const reach = text.slice(right, (endOf(SIDE, text, right) ?? right) + word.length);
  for (let at = reach.indexOf(word); at !== -1; at = reach.indexOf(word, at + 1)) if (isSide(reach.slice(0, at))) yield right + at;
}
/** Where the words that are left end, when they stand after a place of the text. */
function wordsEnd(text: string, from: number, [next, ...more]: readonly string[]): number | null {
  if (next === undefined) return from;
  for (const at of afterGap(text, from, next)) {
    const end = wordsEnd(text, at + next.length, more);
    if (end !== null) return end;
  }
  return null;
}
/** Each place of a folded text where an entry stands. */
function* placesOf(text: string, { words: [first, ...more] }: Entry): Generator<number> {
  for (let at = text.indexOf(first); at !== -1;) {
    const end = wordsEnd(text, at + first.length, more);
    if (end !== null) yield at;
    at = text.indexOf(first, end ?? at + 1);
  }
}
const isIn = (text: string, entry: Entry): boolean => placesOf(folded(text), entry).next().done !== true;

/** An entry that the search would not find is one nobody looks for, so each is first looked for where it is known to stand. */
function proveEach(entries: readonly Entry[]): void {
  const tag = `<${"-".repeat(SYMBOLS)}>`;
  const over = (between: string, after = "") => (text: string): string => `a line\n${text.split(SPACES).join(between)}${after}\nanother\n`;
  const written: readonly (readonly [where: string, write: (text: string) => string])[] = [
    ["in capitals", (text) => text.toUpperCase()], ["in small letters", (text) => text.toLowerCase()], ["in what is no text", (text) => `a\0${text}\0b`], ["in a path", (text) => `../${text}`],
    ["over a line's end", over("\t\r\n  ")], ["over a line's end among symbols", over(' " \\\n +# "')], ["over a line's end among tags", over('</t>\n<t x="1">')],
    ["over a line's end before a tag that is none", over("\n<", " z>")], ["over a line's end after tags of symbols", over(`<->${tag.repeat(TAGS)}\n`)],
  ];
  for (const entry of entries) {
    for (const [where, write] of written) if (!isIn(write(entry.text), entry)) throw new NotSearched(`the entry on line ${entry.line} of the list is not found where it stands ${where}, so the search would find nothing`);
  }
}

// ---- what is published

/** What starts git may name another repository, a file to trace into, or put one object in another's place, which no push does. */
const ENV = { ...Object.fromEntries(Object.entries(process.env).filter(([name]) => !/^GIT_(?!CONFIG_|TERMINAL_PROMPT$|ALLOW_PROTOCOL$)/.test(name))), GIT_NO_REPLACE_OBJECTS: "1", LC_ALL: "C" };
/** Where git refuses, its words are not passed on, for they may name what is private. */
function gitBytes(folder: string, words: readonly string[], input?: string): Buffer {
  try {
    return run("git", words, input === undefined ? undefined : Buffer.from(input), { cwd: folder, env: ENV });
  } catch {
    throw new NotSearched(`git ${words.find((one) => /^[a-z]/.test(one) && !one.includes("=")) ?? ""} gave no answer, so not all could be read`);
  }
}
/** What git prints in a folder. */
export const gitText = (folder: string, ...words: readonly string[]): string => gitBytes(folder, words).toString();
/** The same, or null where git refuses. */
export function gitAnswer(folder: string, ...words: readonly string[]): string | null {
  try {
    return gitText(folder, ...words);
  } catch {
    return null;
  }
}
/** A commit by its name, or null where the repository has none of it. */
export const commitNamed = (folder: string, name: string): string | null => gitAnswer(folder, "rev-parse", "--verify", "-q", "--end-of-options", `${name}^{commit}`)?.trim() ?? null;

export interface GitObject {
  readonly id: string;
  readonly type: "blob" | "commit" | "tag";
  readonly bytes: Buffer;
}
/** How many objects git is asked for at a time, so that no more than those are held. */
const AT_A_TIME = 400;
/** Each object whole. One that git does not give ends the reading, for what was not read was not searched. */
export function* objectsOf(repository: string, ids: readonly string[]): Generator<GitObject> {
  for (let from = 0; from < ids.length; from += AT_A_TIME) {
    const some = ids.slice(from, from + AT_A_TIME);
    const printed = gitBytes(repository, ["cat-file", "--batch"], some.map((id) => `${id}\n`).join(""));
    let at = 0;
    for (const id of some) {
      const head = printed.subarray(at, printed.indexOf("\n", at)).toString();
      const [, type, size] = /^[0-9a-f]+ (blob|commit|tag) (\d+)$/.exec(head) ?? [];
      const begin = at + head.length + 1;
      const end = begin + Number(size);
      if ((type !== "blob" && type !== "commit" && type !== "tag") || printed[end] !== 10) throw new NotSearched(`the object ${short(id)} cannot be read whole`);
      yield { id, type, bytes: printed.subarray(begin, end) };
      at = end + 1;
    }
  }
}

export interface Range {
  /** The checkout's own folder. */
  readonly repository: string;
  /** What was published before. Null where nothing was. */
  readonly base: string | null;
  readonly head: string;
  /** The branch that would be written again to take a find out of it. */
  readonly branch: string | null;
}
export type Environment = Readonly<Record<string, string | undefined>>;
/** The commits the environment names for a check, and where it names none, those since the newest tag before the head. */
export function rangeOf(folder: string, { BIONIC_CHECK_BASE: since, BIONIC_CHECK_HEAD: named, BIONIC_CHECK_BRANCH: over }: Environment): Range {
  const repository = gitAnswer(folder, "rev-parse", "--show-toplevel")?.trim();
  if (repository === undefined) throw new NotSearched("this is no checkout of git");
  const name = isGiven(named) ? named : "HEAD";
  const head = commitNamed(repository, name);
  if (head === null) throw new NotSearched("the head names no commit");
  const branch = isGiven(over) ? over : /^refs\/heads\/(.+)$/.exec(gitAnswer(repository, "rev-parse", "--symbolic-full-name", name)?.trim() ?? "")?.[1] ?? null;
  if (isGiven(since)) {
    const base = commitNamed(repository, since);
    if (base === null) throw new NotSearched("the base names no commit");
    return { repository, base, head, branch };
  }
  const here = linesOf(gitText(repository, "tag", "--points-at", head)).map((tag) => `--exclude=${tag}`);
  const tag = gitAnswer(repository, "describe", "--tags", "--abbrev=0", ...here, head)?.trim();
  return { repository, base: tag === undefined ? null : commitNamed(repository, `refs/tags/${tag}`), head, branch };
}
/** A name that is set to nothing is not given. */
export const isGiven = (value: string | undefined): value is string => value !== undefined && value !== "";

const ID = /^(?:[0-9a-f]{40}|[0-9a-f]{64})$/;

interface Named {
  readonly path: string;
  /** Null where it is no file's content, as with a repository inside this one. */
  readonly blob: string | null;
}
/** The files a commit holds, in the order of their paths. */
export const filesOf = (repository: string, commit: string): readonly Named[] => gitText(repository, "ls-tree", "-r", "-z", "--full-tree", commit).split("\0").filter((one) => one !== "").map((one) => {
  const tab = one.indexOf("\t");
  const [, type, id = ""] = one.slice(0, tab).split(" ");
  return { path: one.slice(tab + 1), blob: type === "blob" ? id : null };
});

interface Published {
  /** Those of the head. */
  readonly files: readonly Named[];
  /** Each file a commit of the range changes, in the order of the commits, with the content it has after it. */
  readonly changed: readonly (Named & { readonly commit: string })[];
  readonly tags: readonly { readonly name: string; readonly id: string }[];
  readonly objects: readonly string[];
  /** The commits with none before them. */
  readonly roots: ReadonlySet<string>;
}
/** The files each commit changes against each commit before it, from what git's log prints between its noughts. */
function changesIn(log: string): Published["changed"] {
  const changed: Published["changed"][number][] = [];
  const told = log.split("\0");
  let commit = "";
  for (let at = 0; at < told.length; at++) {
    const one = (told[at] ?? "").replace(/^\n/, "");
    if (one === "") continue;
    if (ID.test(one)) {
      commit = one;
      continue;
    }
    const blob = /^:[0-7]+ [0-7]+ [0-9a-f]+ ([0-9a-f]+) [ADMTUX]$/.exec(one)?.[1];
    const path = told[++at];
    if (commit === "" || blob === undefined || path === undefined) throw new NotSearched("the list of what the commits change cannot be read");
    changed.push({ commit, path, blob: /[1-9a-f]/.test(blob) ? blob : null });
  }
  return changed;
}
function publishedBy({ repository, base, head }: Range): Published {
  const since = base === null ? [head] : [head, `^${base}`];
  const git = (...words: readonly string[]): string => gitText(repository, ...words);
  const files = filesOf(repository, head);
  const changed = changesIn(git("-c", "log.showSignature=false", "log", "-z", "--raw", "--no-abbrev", "--no-color", "--format=%H", "--diff-merges=separate", "--root", "--no-renames", "--reverse", ...since, "--"));
  const range = linesOf(git("rev-list", ...since));
  const commits = new Set([...range, head]);
  const tags = linesOf(git("for-each-ref", "--format=%(objecttype) %(objectname) %(refname:lstrip=2) %(*objectname)", "refs/tags")).flatMap((line) => {
    const [, type, id = "", name = "", of = ""] = /^(\S+) (\S+) (.*) (\S*)$/.exec(line) ?? [];
    return commits.has(type === "tag" ? of : id) ? [{ name, id, isObject: type === "tag" }] : [];
  });
  const own = tags.filter(({ isObject }) => isObject).map(({ id }) => id);
  const ofTags = own.length === 0 ? "" : gitBytes(repository, ["rev-list", "--objects", "--no-object-names", "--stdin"], [...own, "--not", head, ""].join("\n")).toString();
  const objects = new Set([...files.flatMap(({ blob }) => blob ?? []), ...linesOf(git("rev-list", "--objects", "--no-object-names", "--filter=object:type=blob", ...since)), ...range, ...linesOf(ofTags)]);
  return { files, changed, tags, objects: [...objects].sort(), roots: new Set(linesOf(git("rev-list", "--max-parents=0", head))) };
}

// ---- the search

export interface Hit {
  /** The number of the entry's line in the list. */
  readonly entry: number;
  readonly where: string;
}
export interface Searched {
  readonly hits: readonly Hit[];
  /** What is printed of them: each, and under those of one file which commit brought it and how it is taken out. */
  readonly told: readonly string[];
  readonly objects: number;
}

/** The people in an object's head: a name and an address, or the whole where it is in another form. */
function people(text: string): readonly string[] {
  const [, name, address] = /^(.*) <([^<>]*)> \d+ [-+]\d{4}$/.exec(text) ?? [];
  return name === undefined || address === undefined ? [text] : [name, address];
}
interface Words {
  readonly where: string;
  readonly text: string;
  /** Each line that holds an entry is a place of its own. */
  readonly byLine: boolean;
}
/** The places of an object that hold words, each with what it is called. */
function wordsOf({ id, type, bytes }: GitObject): readonly Words[] {
  const text = bytes.toString();
  if (type === "blob") return [{ where: `blob ${short(id)}`, text, byLine: true }];
  const end = text.indexOf("\n\n");
  const [head, message] = end === -1 ? [text, ""] : [text.slice(0, end), text.slice(end + 2)];
  const own = `${type} ${short(id)}`;
  const told = head.split("\n").flatMap((line): readonly Words[] => {
    const [, name, value = ""] = /^(author|committer|tagger|tag) (.*)$/.exec(line) ?? [];
    if (name === undefined) return [];
    return (name === "tag" ? [value] : people(value)).map((one) => ({ where: type === "tag" ? own : `${own} ${name}`, text: one, byLine: false }));
  });
  return [{ where: type === "tag" ? own : `${own} message`, text: message, byLine: false }, ...told];
}

/** Looks for each entry in everything the range would publish. */
export function search(entries: readonly Entry[], range: Range): Searched {
  proveEach(entries);
  const published = publishedBy(range);
  const { files, changed, tags, objects } = published;
  const hits = new Map<string, Hit>();
  const told: string[] = [];
  const look = ({ where, text, byLine }: Words): void => {
    const plain = folded(text);
    for (const entry of entries) {
      let [line, from] = [1, 0];
      for (const at of placesOf(plain, entry)) {
        for (let end = plain.indexOf("\n", from); end !== -1 && end < at; end = plain.indexOf("\n", end + 1)) line++;
        from = at;
        const hit = { entry: entry.line, where: byLine ? `${where} line ${line}` : where };
        const printed = `HIT entry=${hit.entry} at ${hit.where}`;
        if (!hits.has(printed)) told.push(printed);
        hits.set(printed, hit);
        if (!byLine) break;
      }
    }
  };
  const lookAt = (text: string, where: string): void => { look({ where, text, byLine: false }); };

  const names = new Set(files.map(({ path }) => path));
  for (const [at, { path }] of files.entries()) lookAt(path, `path #${at + 1}`);
  for (const { commit, path } of changed) {
    if (!names.has(path)) lookAt(path, `path in commit ${short(commit)}`);
    names.add(path);
  }
  for (const { name, id } of tags) lookAt(name, `tag ${short(id)}`);

  const from = comingFrom(published, range, (text) => entries.some((entry) => isIn(text, entry)));
  for (const object of objectsOf(range.repository, objects)) {
    const before = hits.size;
    wordsOf(object).forEach(look);
    if (object.type === "blob" && hits.size > before) told.push(...from(object.id));
  }
  return { hits: [...hits.values()], told, objects: objects.length };
}

/** A path as it is printed, with what a terminal would take for something else told by its bytes, as git does. */
const printable = (path: string): string => (/^[\w./+@,=~-]+$/.test(path) ? path
  : `"${path.replace(/["\\]/g, "\\$&").replace(/[^\x20-\x7e]/gu, (one) => [...Buffer.from(one)].map((byte) => `\\${byte.toString(8).padStart(3, "0")}`).join(""))}"`);

/** Says where a file's content came from, and how it is taken out: of the file where the head holds it, and else of the history. */
function comingFrom({ files, changed, roots }: Published, { head, branch }: Range, holdsEntry: (text: string) => boolean): (blob: string) => readonly string[] {
  const shown = (path: string, instead: string): string => (holdsEntry(path) ? instead : printable(path));
  return (blob) => {
    const at = files.findIndex((one) => one.blob === blob);
    const held = files[at]?.path;
    const brought = changed.find((one) => one.blob === blob) ?? (held === undefined ? undefined : { commit: head, path: held });
    if (brought === undefined) return [`  in no commit of the range (git log --all --find-object=${short(blob)})`];
    const { commit, path } = brought;
    const where = `  in commit ${short(commit)} path ${shown(path, path === held ? `#${at + 1}` : "withheld (it holds an entry)")}`;
    if (held !== undefined) return [where, `  fix: take it out of ${shown(held, `the path at #${at + 1}`)}, commit, and search again`];
    const over = branch === null || holdsEntry(branch) ? "<branch>" : branch;
    return [where, `  fix: write the history again: git filter-branch --tree-filter '<take it out of ${shown(path, "the withheld path")}>' -- ${roots.has(commit) ? over : `${short(commit)}^..${over}`}`
      + " && git for-each-ref --format='delete %(refname)' refs/original | git update-ref --stdin && git reflog expire --expire=now --all && git gc --prune=now;"
      + ` the same for every other branch that holds ${short(commit)} (git branch -a --contains ${short(commit)}), then search again`];
  };
}

// ---- a private list

/** The entries of a private list. One that stands in a checkout could be published itself. */
export function readPrivateList(path: string): readonly Entry[] {
  if (!existsSync(path) || !statSync(path).isFile()) throw new NotSearched("the list is missing or is no file");
  const folder = dirname(realpathSync(path));
  if (gitAnswer(folder, "rev-parse", "--git-dir") !== null) throw new NotSearched("the list is inside a checkout of git: keep it outside every one");
  try {
    return entriesIn(readFileSync(path, "utf8"));
  } catch {
    throw new NotSearched("the list cannot be read");
  }
}
/** What a search is told by, last of all. */
export const summed = (entries: readonly Entry[], { hits, objects }: Searched, { head, base }: Range): string =>
  `entries=${entries.length} hits=${hits.length} objects=${objects} head=${short(head)} base=${base ?? "none"}`;
