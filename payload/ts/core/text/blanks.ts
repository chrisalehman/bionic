const AT_THE_ENDS = /^[ \t\v\f\r]+|[ \t\v\f\r]+$/g;

/** A line, or a part of one, without the blanks about it: those a person types, and the return at the end of a line. A wider blank, such as one that does not break, is a part of the words. */
export const trimmed = (words: string): string => words.replace(AT_THE_ENDS, "");
