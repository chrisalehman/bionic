// What a person writes by hand in the lines of a plan or a brief, where no table and no head gives it a form: a line that begins with a
// label, a place of a form that nobody filled in, and whether words are one path.
import { trimmed } from "../../core/text/blanks.ts";

/** What begins an item of a list. */
export const LIST_MARK = /^(?:[-*+]|[0-9]+[.)])[ \t]+/;
/** What a line says, without the blanks about it and without the mark of an item. */
export const withoutMark = (text: string): string => trimmed(text).replace(LIST_MARK, "");

export interface LabelledLine {
  /** In small letters. */
  readonly label: string;
  readonly words: string;
}
const LABEL = /^([A-Za-z][A-Za-z -]*):(.*)$/s;
/** A label counts only where it begins a line of its own: in the middle of a sentence it is a word. Null where the line begins with none. */
export function labelledLine(text: string): LabelledLine | null {
  const [, label, words = ""] = LABEL.exec(withoutMark(text)) ?? [];
  return label === undefined ? null : { label: trimmed(label).toLowerCase(), words: trimmed(words) };
}

/** Whether words hold a place of a form that nobody filled in. */
export const isPlaceholder = (words: string): boolean => /<[^>]*>/.test(words);
/** Whether words may be one path: no blank is among them and no such place. */
export const isPath = (words: string): boolean => !/[ \t]/.test(words) && !isPlaceholder(words);
