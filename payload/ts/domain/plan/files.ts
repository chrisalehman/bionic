// The files two tasks write: whether an entry of one's list may name a file that an entry of the other's names.
import { isWithin } from "../../core/text/paths.ts";
import type { Task, TaskFile } from "./types.ts";

/** Whether a path holds a mark that stands for any letters. It is then a pattern and the path of no one file. */
export const isPattern = (path: string): boolean => /[*?]/.test(path);
const AS_IT_STANDS = /[\\^$.+()[\]{}|]/g;
/** What a path with marks in it may name. A mark goes over a `/` too. */
export const matching = (pattern: string): RegExp => new RegExp(`^${pattern.replace(AS_IT_STANDS, "\\$&").replaceAll("*", ".*").replaceAll("?", ".")}$`, "s");
/** Whether a path fits one of some patterns, such as those the project has for its test files. */
export function fittingOneOf(patterns: readonly string[]): (path: string) => boolean {
  const all = patterns.map(matching);
  return (path) => all.some((one) => one.test(path));
}
const beforeMarks = (pattern: string): string => pattern.replace(/[*?].*$/s, "");

/** A test that the shell runs, by its name. */
export const isShellTest = (path: string): boolean => path.endsWith(".test.sh");

/** Whether an entry covers a path. A folder covers what is under it, and a path the same path written from further up or further down. */
function covers(entry: string, path: string): boolean {
  if (isPattern(entry)) return entry === path || matching(entry).test(path);
  return isWithin(entry, path) || entry.endsWith(`/${path}`) || path.endsWith(`/${entry}`);
}
/** Two patterns may name one file where either covers the other, or where both hold marks and begin alike. */
function mayMeet(one: string, other: string): boolean {
  if (covers(one, other) || covers(other, one)) return true;
  const [a, b] = [beforeMarks(one), beforeMarks(other)];
  return isPattern(one) && isPattern(other) && (a.startsWith(b) || b.startsWith(a));
}

/** The files a task names, as its row has them: the one that shows it was done, and each it may write. */
export const filesNamedBy = ({ artifact, files }: Pick<Task, "artifact" | "files">): readonly string[] => [...(artifact === null ? [] : [artifact]), ...files.map(({ path }) => path)];

/** The pairs of entries of two lists that may name one file. */
export const sharedBy = (one: readonly TaskFile[], other: readonly TaskFile[]): readonly (readonly [TaskFile, TaskFile])[] =>
  one.flatMap((a) => other.flatMap((b): readonly (readonly [TaskFile, TaskFile])[] => (mayMeet(a.path, b.path) ? [[a, b]] : [])));

/** The first such pair whose file git cannot merge, as one of the two lists marks it. One task then waits for the other whatever the plan says. */
export const unmergeableOf = (one: Pick<Task, "files">, other: Pick<Task, "files">): readonly [TaskFile, TaskFile] | null =>
  sharedBy(one.files, other.files).find((pair) => pair.some(({ mergeable }) => !mergeable)) ?? null;

/** A file in the project's folder of documents, whether it is named from the project or from that folder, is no code. */
export const isCode = ({ path }: TaskFile): boolean => !/^(?:\.bionic|adrs|plans|record|specs)\//.test(path);
export const writesCode = ({ files }: Pick<Task, "files">): boolean => files.some(isCode);
