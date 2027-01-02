// The record of cut tests, which whoever cuts a test writes: a line for each test taken out or written anew, with what is known to fail in
// its place, and the log that shows it failing. Both are read as they stand and never written. Whether a line is whole is for the rules to say.
import { trimmed } from "../../core/text/blanks.ts";
import { bodyOf } from "./written-document.ts";

/** A test as a line names it. */
interface TestOfALine {
  readonly file: string;
  readonly title: string;
}
/** What a line that names a test file says. A member is null where the line does not have that part. */
export interface CutWords {
  readonly line: number;
  /** `other`: it begins as neither of the two. */
  readonly is: "cut" | "rewrite" | "other";
  readonly test: TestOfALine | null;
  /** What was planted to see a test fail. */
  readonly planted: string | null;
  /** The test that fails on it now. */
  readonly caughtBy: TestOfALine | null;
  /** The code the test went with. */
  readonly goneWith: string | null;
  /** The log in which a test failed on what was planted. */
  readonly log: string | null;
}

const BEFORE_THE_TITLE = " § ";
/** A title may be written with the mark before it once more. */
const titleIn = (words: string): string => trimmed(words.replace(/^§/, ""));
function testIn(words: string): TestOfALine | null {
  const at = words.indexOf(BEFORE_THE_TITLE);
  return at < 0 ? null : { file: words.slice(0, at), title: titleIn(words.slice(at + BEFORE_THE_TITLE.length)) };
}

const [GONE_WITH, PLANTED, CAUGHT_BY, LOG] = [" · gone-with: ", " · fault: ", " · caught-by: ", " · red: "] as const;
/** A text before a part and after it, or the whole and null where it does not have that part. */
function partedAt(text: string, part: string): readonly [before: string, after: string | null] {
  const at = text.indexOf(part);
  return at < 0 ? [text, null] : [text.slice(0, at), text.slice(at + part.length)];
}

const NONE = { test: null, planted: null, caughtBy: null, goneWith: null, log: null } as const;
function cutIn(line: number, is: "cut" | "rewrite", words: string): CutWords {
  const [test, said] = partedAt(words, PLANTED);
  const [gone, code] = is === "cut" ? partedAt(words, GONE_WITH) : [words, null];
  // The part that stands first says which of the two the line is, and the other is then words of that part.
  if (code !== null && (said === null || gone.length < test.length)) return { ...NONE, line, is, test: testIn(gone), goneWith: code };
  const [told, log] = partedAt(said ?? "", LOG);
  const [planted, by] = is === "cut" ? partedAt(told, CAUGHT_BY) : [told, null];
  return { line, is, test: testIn(test), planted: said === null ? null : planted, caughtBy: by === null ? null : testIn(by), goneWith: null, log };
}

const OPENS = /^(cut|rewrite):(.*)$/s;
const NAMES_A_TEST_FILE = /\.test\.\w/;
/** Every line of it that is for a test, or names a test file and says nothing of it. Any other is prose. */
export const cutTestsIn = (text: string): readonly CutWords[] => bodyOf(text).lines.flatMap(({ line, text: one }) => {
  const [, is, words = ""] = OPENS.exec(one) ?? [];
  if (is === "cut" || is === "rewrite") return [cutIn(line, is, trimmed(words.replaceAll("\t", " ")))];
  return NAMES_A_TEST_FILE.test(one) ? [{ ...NONE, line, is: "other" }] : [];
});

const UNDER = "── ";
/** What a log adds to the title of a part that only makes the tests ready. */
const MADE_READY = / \(setup\)$/;
/** Whether a log of the test runner's holds a failure under this title. Each title stands on a line of its own above what ran under it. */
export function failsUnder(title: string, log: string): boolean {
  let isThis = false;
  for (const { text } of bodyOf(log).lines) {
    if (text.startsWith(UNDER)) isThis = titleIn(text.slice(UNDER.length).replace(MADE_READY, "")) === titleIn(title);
    else if (isThis && text.startsWith("FAIL: ")) return true;
  }
  return false;
}
