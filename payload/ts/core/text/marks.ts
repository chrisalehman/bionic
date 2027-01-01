import { trimmed } from "./blanks.ts";

/** What begins an item of a list. */
export const LIST_MARK = /^(?:[-*+]|[0-9]+[.)])[ \t]+/;
/** What a line says, without the blanks about it and without the mark of an item. */
export const withoutMark = (text: string): string => trimmed(text).replace(LIST_MARK, "");
/** Words without the marks that set them in bold or as code. */
export const unmarked = (words: string): string => trimmed(words.replaceAll("**", "").replaceAll("`", ""));
