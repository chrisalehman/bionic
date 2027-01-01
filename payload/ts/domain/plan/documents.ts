// What the three documents of a run hold beside their heads and tables: the lines under a heading, the entries of a list, and each
// requirement with what its page says of it. Every form here is one people have always written, so what is taken for an entry or for a
// sentence is what the earlier version took for one.
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import type { Section, WrittenDocument } from "../../formats/documents/written-document.ts";
import { LIST_MARK } from "../../formats/documents/written-words.ts";

const SECTION = 2;
const PART = 3;

/** The first section whose whole title is one of the names. */
export const sectionTitled = (document: WrittenDocument, ...oneOf: readonly string[]): Section | null => document.sections.find(({ level, title }) => level === SECTION && oneOf.includes(title)) ?? null;
export const partsNamed = (document: WrittenDocument, name: RegExp): readonly Section[] => document.sections.filter(({ level, title }) => level === PART && name.test(title));
/** The sections in which a section is divided: those after it with a deeper heading, up to the next that has none. */
export function dividedInto(document: WrittenDocument, section: Section): readonly Section[] {
  const after = document.sections.slice(document.sections.indexOf(section) + 1);
  const end = after.findIndex(({ level }) => level <= section.level);
  return end === -1 ? after : after.slice(0, end);
}
/** The lines of a section and of those it is divided into, without the blocks of code and the headings. */
const proseUnder = (document: WrittenDocument, section: Section): readonly string[] =>
  [section, ...dividedInto(document, section)].flatMap(({ lines }) => lines.flatMap(({ is, text }) => (is === "prose" ? [text] : [])));

/** The items of a list, each with the indented lines that follow it, as one line. */
export function bulletsUnder(document: WrittenDocument, section: Section): readonly string[] {
  const bullets: string[] = [];
  let isOpen = false;
  for (const text of proseUnder(document, section)) {
    if (text.startsWith("- ")) {
      bullets.push(text.slice(2));
      isOpen = true;
    } else if (isBlank(text)) isOpen = false;
    else if (isOpen && /^[ \t]/.test(text)) bullets.push(`${bullets.pop() ?? ""} ${trimmed(text)}`);
  }
  return bullets;
}

/** The paragraphs and the items of a list, each with the lines that follow it, as one line without the marks of its form. */
export function entriesUnder(document: WrittenDocument, section: Section): readonly string[] {
  const entries: string[] = [];
  let afterGap = true;
  for (const text of proseUnder(document, section)) {
    if (isBlank(text)) {
      afterGap = true;
      continue;
    }
    const begins = LIST_MARK.test(text) || (afterGap && !/^[ \t]/.test(text));
    const words = trimmed(text.replace(/^[-*+][ \t]+/, ""));
    entries.push(begins ? words : trimmed(`${entries.pop() ?? ""} ${words}`));
    afterGap = false;
  }
  return entries.map(unmarked);
}
/** Words without the marks that set them in bold or as code. */
export const unmarked = (words: string): string => trimmed(words.replaceAll("**", "").replaceAll("`", ""));

// ---- the requirements

export interface Requirement {
  readonly id: string;
  /** What it was asked by. Null where the page does not say. */
  readonly provenance: string | null;
  /** Each line that names issues, and whether it follows the one that says where the requirement comes from. */
  readonly issues: readonly { readonly words: string; readonly inPlace: boolean }[];
}
const IS_REQUIREMENT = /^REQ-/;
const firstWord = (words: string): string => words.replace(/[ \t].*$/s, "");
const after = (key: string, text: string): string | null => (text.startsWith(key) ? trimmed(text.slice(key.length)) : null);

export const requirementsIn = (document: WrittenDocument): readonly Requirement[] => partsNamed(document, IS_REQUIREMENT).map((section) => {
  const lines = proseUnder(document, section);
  const provenance = lines.flatMap((text) => after("provenance:", text) ?? []).map(unmarked).at(-1) ?? "";
  const issues = lines.flatMap((text, at) => {
    const words = after("issues:", text);
    return words === null ? [] : [{ words, inPlace: lines[at - 1]?.startsWith("provenance:") === true }];
  });
  return { id: firstWord(section.title), provenance: provenance === "" ? null : provenance, issues };
});

/** A section of the page with the requirements under it. */
export interface Theme {
  /** Null for the requirements above every section. */
  readonly title: string | null;
  readonly requirements: readonly string[];
  /** Whether the first thing under its heading is a sentence: a plain line that ends as one does. */
  readonly opensOnSentence: boolean;
}
const IS_SENTENCE = /^(?![0-9]+[.)][ \t]|[A-Za-z_-]+:)[^#>|*+ \t-].*[.!?][ \t]*$/;
/** The sections that hold a requirement, in their order. */
export function themesIn(document: WrittenDocument): readonly Theme[] {
  const idsIn = (sections: readonly Section[]): readonly string[] => sections.filter(({ level, title }) => level === PART && IS_REQUIREMENT.test(title)).map(({ title }) => firstWord(title));
  const first = document.sections.findIndex(({ level }) => level === SECTION);
  const themes = document.sections.filter(({ level }) => level === SECTION).map((section, at, all) => {
    const end = all[at + 1];
    const under = document.sections.slice(document.sections.indexOf(section) + 1, end === undefined ? undefined : document.sections.indexOf(end));
    const opening = section.lines.find(({ text }) => !isBlank(text));
    return { title: section.title, requirements: idsIn(under), opensOnSentence: opening?.is === "prose" && IS_SENTENCE.test(opening.text) };
  });
  const above = { title: null, requirements: idsIn(document.sections.slice(0, first === -1 ? undefined : first)), opensOnSentence: false };
  return [above, ...themes].filter(({ requirements }) => requirements.length > 0);
}
