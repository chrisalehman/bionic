// bionic's own lines in a text file of the principal's: how they are found between two marks, put there and taken out again. Each mark
// is a whole line, and every other line of the file is the principal's and comes out as it went in.
import type { MarkedText, TextWithOurs } from "./types.ts";

export interface Marks {
  readonly start: string;
  readonly end: string;
}

/**
 * The file's text as the marks divide it. Where there is one pair, `before`, the first mark's line, `ours`, the last mark and `after`
 * make the text again. A mark counts wherever its line stands, inside a code block too. The line of a text that is not clear is the
 * first mark that is out of place.
 */
export function markedText(text: string, { start, end }: Marks): MarkedText {
  const lines = text.split("\n");
  const marks = lines.flatMap((line, at) => (line === start || line === end ? [{ line, at }] : []));
  const [first, last] = marks;
  if (first === undefined) return { found: "none", text };
  const wrong = first.line !== start || last === undefined ? first : last.line !== end ? last : marks[2];
  if (last === undefined || wrong !== undefined) return { found: "not-clear", line: (wrong ?? first).at + 1 };
  const whole = (some: readonly string[]): string => some.map((line) => `${line}\n`).join("");
  return { found: "one", before: whole(lines.slice(0, first.at)), ours: whole(lines.slice(first.at + 1, last.at)), after: ["", ...lines.slice(last.at + 1)].join("\n") };
}

export type ClearText = Exclude<MarkedText, { readonly found: "not-clear" }>;

/** The file's text with these whole lines between the marks: in the place of those that stand there, or at the end of a file that has none. */
export function withOurs(found: ClearText, { start, end }: Marks, ours: string): string {
  const block = `${start}\n${ours}${end}`;
  if (found.found === "one") return `${found.before}${block}${found.after}`;
  const { text } = found;
  return `${text}${text === "" || text.endsWith("\n") ? "" : "\n"}${block}\n`;
}

/** The file's text without the marks and what stands between them. With them goes the one empty line above, where whoever wrote them put it there. */
export function withoutOurs({ before, after }: TextWithOurs, lineAbove: "ours" | "theirs"): string {
  const kept = lineAbove === "ours" ? before.replace(/(^|\n)\n$/, "$1") : before;
  return `${kept}${after.startsWith("\n") ? after.slice(1) : after}`;
}

/** The first and the last line of what the marks enclose, the marks' own lines among them, counted from 1. */
export function linesOf({ before, ours }: TextWithOurs): { readonly from: number; readonly to: number } {
  const count = (text: string): number => text.split("\n").length - 1;
  const from = count(before) + 1;
  return { from, to: from + count(ours) + 1 };
}
