// One term for one thing. No word the glossary replaced stands in the program, its names, its tables or its pages. A word that was replaced
// in one sense alone is an ordinary word in every other: where it makes a name it must be on the list of those with the sense it has there,
// and in a sentence the sense is for a reader to judge, whose reading is dated against the files it was made of.
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";
import type { Node } from "typescript/ast";
import * as is from "typescript/ast/is";
import { GLOSSARY, lineAt, pagesIn, releasedPages } from "../../tools/ts/renames.ts";
import { readingFaults } from "./glossary-reading.ts";
import { isPlainText, nodesOf, PROGRAM, reading, type Source, standsIn } from "./program.ts";

// ---- a text in its words

interface Word {
  readonly text: string;
  readonly from: number;
  readonly to: number;
}
/** The words of a text and of the names in it: `agentList`, `agent-list` and "the agent list" have the same two at their end. */
const wordsIn = (text: string): readonly Word[] => [...text.matchAll(/[A-Z]+(?![a-z])|[A-Z]?[a-z]+|\d+/g)].map((one) => ({ text: one[0].toLowerCase(), from: one.index, to: one.index + one[0].length }));
/** What may stand between two words of one name, or of one phrase that goes on in the next line, be that a comment's or a list's. */
const ONE_THING = /^(?:[-_./]|'|\s+(?:(?:\/\/|\*|>|#|-)\s+)?)?$/;
/** What may stand between two words that have a hyphen between them: with a space there they are two words of a sentence. */
const ONE_NAME = /^[-_.]?$/;

interface Replaced {
  readonly form: string;
  /** The terms in its place. */
  readonly by: readonly string[];
  /** Whether it was replaced in one sense alone on each of its lines. Else it may stand nowhere. */
  readonly isOrdinary: boolean;
}
interface Phrase {
  readonly words: readonly string[];
  readonly gap: RegExp;
  /** Null for a term, which may stand anywhere. */
  readonly replaced: Replaced | null;
}
const plural = (word: string): readonly string[] => [word, `${word}s`, `${word}es`, word.replace(/y$/, "ies")];
const PHRASES: ReadonlyMap<string, readonly Phrase[]> = (() => {
  const terms = GLOSSARY.map(({ term }): Phrase => ({ words: wordsIn(term).map(({ text }) => text), gap: ONE_THING, replaced: null }));
  const replaced = [...new Set(GLOSSARY.flatMap((line) => line.replaced))].map((form): Phrase => {
    const lines = GLOSSARY.filter((line) => line.replaced.includes(form));
    const isOrdinary = lines.every(({ senses }) => Object.hasOwn(senses, form));
    return { words: wordsIn(form).map(({ text }) => text), gap: form.includes("-") ? ONE_NAME : ONE_THING, replaced: { form, by: lines.map(({ term }) => term), isOrdinary } };
  });
  const all = new Map<string, Phrase[]>();
  for (const one of [...terms, ...replaced]) {
    const [first = ""] = one.words;
    for (const start of plural(first)) all.set(start, [...(all.get(start) ?? []), one]);
  }
  // The longest first. Of two that are as long the term is the first, as it was put in.
  for (const some of all.values()) some.sort((a, b) => b.words.length - a.words.length);
  return all;
})();
const OUTSIDE = GLOSSARY.flatMap(({ outside }) => outside);

interface Found extends Replaced {
  readonly at: number;
  /** The whole name it stands in. */
  readonly name: string;
}
/** Whether a phrase stands in a text from a word of it on. */
const standsAt = (text: string, words: readonly Word[], from: number, { words: phrase, gap, replaced }: Phrase): boolean => phrase.every((word, at) => {
  const here = words[from + at];
  const before = words[from + at - 1];
  if (here === undefined || (at > 0 && (before === undefined || !gap.test(text.slice(before.to, here.from))))) return false;
  return here.text === word || (replaced === null && plural(word).includes(here.text));
});
/** Every replaced word of a text that is no part of a term, nor of a name of those that are held outside this repository. */
function replacedIn(text: string, outside: readonly string[] = OUTSIDE): readonly Found[] {
  const kept = outside.flatMap((name) => [...text.matchAll(new RegExp(`(?<![\\w-])${RegExp.escape(name)}${/\w$/.test(name) ? "(?![\\w-])" : ""}`, "g"))].map(({ index }) => [index, index + name.length] as const));
  const words = wordsIn(text);
  const found: Found[] = [];
  for (let i = 0; i < words.length; i += 1) {
    const first = words[i];
    if (first === undefined || kept.some(([from, to]) => from <= first.from && first.to <= to)) continue;
    const phrasesAt = (at: number): readonly Phrase[] => (PHRASES.get(words[at]?.text ?? "") ?? []).filter((phrase) => standsAt(text, words, at, phrase));
    // "The close-out" has the term in it and not "the close". Of several that begin at one word the longest is taken.
    const isCut = ({ words: phrase }: Phrase): boolean => phrase.some((_, at) => phrasesAt(i + at).some((one) => at + one.words.length > phrase.length));
    const stands = phrasesAt(i).find((phrase) => !isCut(phrase));
    if (stands === undefined) continue;
    const last = words[i + stands.words.length - 1] ?? first;
    i += stands.words.length - 1;
    if (stands.replaced === null) continue;
    const name = `${/[\w-]*$/.exec(text.slice(0, first.from))?.[0] ?? ""}${text.slice(first.from, last.to)}${/^[\w-]*/.exec(text.slice(last.to))?.[0] ?? ""}`;
    found.push({ at: first.from, name: name.replaceAll(/\s+(?:(?:\/\/|\*|>|#|-)\s+)?/g, " "), ...stands.replaced });
  }
  return found;
}
const saying = ({ form, by, name }: Found): string => `"${form}" is ${by.map((term) => `"${term}"`).join(" or ")} here: ${name}`;

// ---- the names

/** The words that were replaced in one sense alone and make names in another, each with what it says there. No other list says it. */
const ORDINARY: Readonly<Record<string, string>> = {
  answer: "what a program, a person or a test line says back",
  answers: "what a program, a person or a test line says back",
  ask: "to put a question",
  asks: "puts a question",
  base: "the commit a comparison is made from",
  call: "the use of a tool",
  calls: "uses of a tool",
  check: "to look whether a thing is so, and a test run asked for",
  checks: "what a review holds a change to",
  close: "to end a thing",
  command: "a command of the shell",
  commands: "commands of the shell",
  fields: "the cells of a line, and the members of an entry",
  hold: "to keep a thing where it is",
  holds: "keeps, or has in it",
  host: "a computer, by its name on the network",
  judge: "to decide by a rule",
  line: "a line of a text",
  log: "the kept output of a program",
  order: "what comes before what",
  owed: "what a task or a run has still to give",
  owner: "the one a thing belongs to, be it a process, a file or a session",
  person: "the one who uses this computer",
  place: "where a thing stands",
  places: "where things stand",
  proof: "what shows that a statement is true",
  publish: "to bring a release out",
  question: "what is asked",
  questions: "what is asked",
  read: "to take in what a file or a program has",
  reads: "takes in what a file or a program has",
  reader: "a function or a person that reads",
  readers: "functions or persons that read",
  reply: "what one process says back to another",
  room: "the space on a disk",
  row: "a line of a table",
  stage: "a part of the close-out",
  words: "what a text or a command is made of",
};
/** A word of these that is the whole name of a type has the sense that was replaced: the type of what a function gives back. */
const NEVER_ALONE = ["read", "reads", "outcome", "outcomes"];

interface Name {
  readonly name: string;
  readonly line: number;
  readonly isType: boolean;
}
/** The names a file of the program gives: its types, and where it stands for that, the tools with their arguments, the events, the messages and the rules. */
function namesOf(source: Source): readonly Name[] {
  const isTable = standsIn(source, ["tool-calls/", "events/table.ts", "messages/"]);
  return nodesOf(source).flatMap((node): readonly Name[] => {
    const named = nameIn(node, isTable);
    return named === null ? [] : [{ name: named.text, line: lineAt(source.file.text, named.node.getStart(source.file)), isType: named.isType }];
  });
}
function nameIn(node: Node, isTable: boolean): { readonly node: Node; readonly text: string; readonly isType: boolean } | null {
  if (is.isInterfaceDeclaration(node) || is.isTypeAliasDeclaration(node) || is.isClassDeclaration(node)) return node.name === undefined ? null : { node: node.name, text: node.name.text, isType: true };
  if (!is.isPropertyAssignment(node)) return null;
  // A rule is a value with its name in it.
  if (is.isIdentifier(node.name) && node.name.text === "name" && isPlainText(node.initializer)) return { node: node.initializer, text: node.initializer.text, isType: false };
  return isTable && (is.isIdentifier(node.name) || isPlainText(node.name)) ? { node: node.name, text: node.name.text, isType: false } : null;
}
/** Whether a word may make no name: it may stand nowhere, or is not known to have another sense in names. */
const isNoName = ({ form }: Found): boolean => !Object.hasOwn(ORDINARY, form);
/** The words of a tool's or an argument's name that may make none, each with the term in its place. */
export const notInNames = (name: string): readonly string[] => replacedIn(name).filter(isNoName).map(saying);
/** Where a word that may stand nowhere stands for good, in the code that reads what a project's own people write. */
const WRITTEN_OUTSIDE: readonly (readonly [place: string, name: string, why: string])[] = [
  ["domain/landing/task-record.ts", "verdict", "the line a task's record gives its result on, which a person may begin with this word"],
  ["formats/documents/review-page.ts", "verdict", "the heading of a column in the table a reviewer writes"],
  ["formats/documents/walk-page.ts", "verdict", "the line a walk's record gives the result of the whole walk on"],
  ["domain/permissions/host-changes.ts", "attestation", "a command of the code host's own program"],
  ["domain/plan/header.ts", "spec", "the key of a plan's heading that names its design"],
  ["domain/plan/files.ts", "specs", "the folder a project's designs are kept in"],
];
/** What a name has that only a name may not have. A word that may stand nowhere is found in the text the name stands in. A type is always bionic's own, so no name held outside is let pass in one. */
const nameFaults = (name: string, isType: boolean, found: readonly Found[]): readonly Found[] => found.filter((one) => one.isOrdinary && (isNoName(one) || (isType && NEVER_ALONE.includes(name.toLowerCase()))));
/** The name a page goes by: of a skill its folder's, and of any other page its file's. */
const slashName = (path: string): string => (path.startsWith("skills/") ? path.split("/")[1] ?? "" : path.slice(path.lastIndexOf("/") + 1).replace(/\.md(?:\.tmpl)?$/, ""));

// ---- the tables and the pages

const JOBS = /^rules\/jobs\.tsv$/;
/** The cells of a tracked table that hold the shell's own words, or the words a term replaced, by the table's path and the cell's place in its row. Every other cell is held. */
const NOT_HELD: readonly (readonly [path: RegExp, cells: readonly number[], why: string])[] = [
  [/^rules\/glossary\.tsv$/, [2, 3], "the replaced words, and the names held outside that have one in them"],
  [JOBS, [1, 5], "how the shell is asked, and its arguments beside the tool's"],
  [/^rules\/renames\.tsv$/, [0], "what stands in the release's page"],
  [/^rules\/shell-places\/[\w-]+\.tsv$/, [0, 2], "a file of the shell and a function in it"],
  [/^rules\/differences\.md$/, [2], "what 2.16.0 does"],
];
/** A cell after which a line of the table names the tool's argument for one of the shell's. */
const GIVES = /(?<= > )[\w[\]]+/g;

/** The text of a table that is held, in as many lines: its heading words, and each cell that is no word of the shell's. */
function heldIn(path: string, text: string): string {
  const [, cells = []] = NOT_HELD.find(([table]) => table.test(path)) ?? [];
  const parts = path.endsWith(".md") ? /(?<!\\)\|/ : /\t/;
  return text.split("\n").map((line) => {
    const row = line.split(parts);
    return row.length > 1 ? row.filter((_, at) => !cells.includes(at)).join("\t") : line;
  }).join("\n");
}
/** The files of a folder of the tree, each by its path from the tree's root. */
function filesIn(root: string, folder: string): readonly string[] {
  if (!existsSync(join(root, folder))) return [];
  return readdirSync(join(root, folder), { recursive: true, encoding: "utf8" }).map((name) => `${folder}/${name}`).filter((path) => statSync(join(root, path)).isFile()).sort();
}
const PAGES = ["agents-src", "skills"];
const TABLES = "rules";
/** Every folder that is held. */
export const FOLDERS = [PROGRAM, TABLES, ...PAGES] as const;
/** Where the release's pages are to have been written anew: from this version on no line of theirs is let pass. */
const ANEW = 3;
const isWrittenAnew = (root: string): boolean => {
  const declared = join(root, "payload/.claude-plugin/plugin.json");
  return Number(/"version": "(\d+)\./.exec(existsSync(declared) ? readFileSync(declared, "utf8") : "")?.[1] ?? ANEW) >= ANEW;
};
/** A page's line that is the release's own, to the letter, is not written anew yet. */
const RELEASED: () => ReadonlySet<string> = () => new Set([...releasedPages()].flatMap(([path, page]) => [path, ...page.split("\n")]));

export interface Reading {
  readonly faults: readonly string[];
  /** The lines of pages with a replaced word in them that are let pass, since they are still the release's. */
  readonly waiting: number;
  /** The words on the list of other senses that no name has. */
  readonly spare: readonly string[];
  /** Why the files are held to no reading of the named reader's, or null where they are. */
  readonly unread: string | null;
}
export const read = (root: string): Promise<Reading> => reading(root, ({ program }) => {
  const found: string[] = [];
  const say = (path: string, line: number, one: Found): void => void found.push(`${path}:${line}: ${saying(one)}`);
  const met = new Set<(typeof WRITTEN_OUTSIDE)[number]>();
  const named = new Set<string>();
  /** What of a name was replaced, be it in this sense or in another. */
  const inName = (name: string, outside?: readonly string[]): readonly Found[] => {
    const all = replacedIn(name, outside);
    for (const { form } of all) named.add(form);
    return all;
  };
  for (const source of program) {
    const { text } = source.file;
    for (const one of replacedIn(text)) {
      if (one.isOrdinary) continue;
      const may = WRITTEN_OUTSIDE.find(([place, name]) => source.path === `${PROGRAM}${place}` && one.name === name);
      if (may === undefined) say(source.path, lineAt(text, one.at), one);
      else met.add(may);
    }
    for (const { name, line, isType } of namesOf(source)) for (const one of nameFaults(name, isType, inName(name, isType ? [] : OUTSIDE))) say(source.path, line, one);
  }

  for (const one of WRITTEN_OUTSIDE) if (!met.has(one) && program.some(({ path }) => path === `${PROGRAM}${one[0]}`)) found.push(`${PROGRAM}${one[0]}: may have a replaced word, and has not: ${one[1]}`);

  // A file or a folder is named once, however many files stand in it.
  const places = new Set(program.flatMap(({ path }) => path.slice(PROGRAM.length).split("/").map((_, i, all) => `${PROGRAM}${all.slice(0, i + 1).join("/")}`)));
  for (const place of places) for (const one of inName(place.slice(place.lastIndexOf("/") + 1).replace(/\.ts$/, ""))) if (isNoName(one)) found.push(`${place}: ${saying(one)}`);

  const tables = [...filesIn(root, TABLES), ...filesIn(root, PROGRAM.slice(0, -1)).filter((path) => path.endsWith(".tsv"))];
  for (const path of tables) {
    const text = readFileSync(join(root, path), "utf8");
    const held = heldIn(path, text);
    for (const one of replacedIn(held)) if (!one.isOrdinary) say(path, lineAt(held, one.at), one);
    if (JOBS.test(path)) for (const [i, line] of text.split("\n").entries()) for (const [name] of line.split("\t")[5]?.matchAll(GIVES) ?? []) for (const one of inName(name)) if (isNoName(one)) say(path, i + 1, one);
  }

  const pages = pagesIn(PAGES.flatMap((folder) => filesIn(root, folder)));
  const isAnew = isWrittenAnew(root);
  const released = isAnew ? new Set<string>() : RELEASED();
  let waiting = 0;
  for (const path of pages) {
    const text = readFileSync(join(root, path), "utf8");
    const lines = text.split("\n");
    for (const one of replacedIn(text)) {
      if (one.isOrdinary) continue;
      const line = lineAt(text, one.at);
      if (released.has(lines[line - 1] ?? "")) waiting += 1;
      else say(path, line, one);
    }
    // A page is called by the name of its folder or of its file.
    for (const one of inName(slashName(path))) if (isNoName(one) && !released.has(path)) found.push(`${path}: ${saying(one)}`);
  }

  const kept = readingFaults(root, [...program.map(({ path }) => path), ...tables, ...pages]);
  return { faults: "none" in kept ? found : [...found, ...kept.faults], waiting, spare: Object.keys(ORDINARY).filter((word) => !named.has(word)), unread: "none" in kept ? kept.none : null };
});
export const faults = async (root: string): Promise<readonly string[]> => (await read(root)).faults;
