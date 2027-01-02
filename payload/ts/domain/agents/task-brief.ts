// What the brief of a task says that no cell of the plan does: which file shows its work and where its progress is written, which files
// its tests read beside those it names, and under which name its agent goes where the call gives none.
import type { RawText } from "../../core/calls.ts";
import type { RunName } from "../../core/ids.ts";
import { nameIn } from "../../core/text/paths.ts";
import type { ReviewQuestion, Task, TaskKind } from "../plan/types.ts";

// ---- the files of a task

const isRecord = (path: string): boolean => /(?:^|\/)record\/(?:.*\/)?[^/]+\.md$/.test(path);
const isProgress = (path: string): boolean => path.endsWith(".progress.md");
/** What an agent of these leaves is a record and no part of the program. */
const READERS: ReadonlySet<TaskKind> = new Set<TaskKind>(["verify", "walk", "test", "review"]);

/** A record the task's own words name. */
const recordIn = (words: string): string | null => words.split(/[ \t,;()"'`]+/).find(isRecord) ?? null;

/**
 * The page a later reading of a question is added to. A page `<words>-<question>-<n>.md` is the n-th of its question, and the plan goes on
 * naming the first, so the one that was recorded last stands for it.
 */
function readAgainAt(path: string, pages: PagesRead): string {
  const [, before, question, end] = /^(.+-)(evidence|adversarial|structure)((?:-[0-9]+)?\.md)$/.exec(nameIn(path)) ?? [];
  const read = [...pages].find(([one]) => one === question)?.[1] ?? [];
  const last = Math.max(1, ...read.map((page) => Number(new RegExp(`-${question}-([2-9]|[1-9][0-9]+)\\.md$`).exec(page)?.[1] ?? 1)));
  return before === undefined || end === undefined || last === 1 || !isRecord(path) ? path : `${path.slice(0, -nameIn(path).length)}${before}${question}-${last}.md`;
}
/** The pages that were recorded for each question, by their paths. */
export type PagesRead = ReadonlyMap<ReviewQuestion, readonly string[]>;

export interface PathsOfATask {
  readonly files: readonly string[];
  /** Null where neither the plan nor its kind says what shows that the task is done. */
  readonly artifact: string | null;
  readonly progress: string;
}
/** `folder` is the one the run keeps its records in, and `pages` are asked for a review alone. */
export function pathsOfATask(task: Task, { folder, pages }: { readonly folder: string; readonly pages: PagesRead }): PathsOfATask {
  const { id, kind, does, artifact } = task;
  const again = (path: string): string => (kind === "review" ? readAgainAt(path, pages) : path);
  const files = task.files.map(({ path }) => again(path));
  const records = files.filter((path) => isRecord(path) && !/[*?]/.test(path));
  const shows = records.filter((path) => !isProgress(path) && nameIn(path) !== "assumptions.md");
  const isNamedForIt = (path: string): boolean => nameIn(path) === `${id}.md` || nameIn(path).startsWith(`${id}-`);
  const said = (artifact !== null && !/[ \t,]/.test(artifact) ? again(artifact) : null) ?? shows.find(isNamedForIt) ?? shows[0] ?? recordIn(does);
  const own = said === null && READERS.has(kind) ? `${folder}/${id}.md` : null;
  return { files: own === null ? files : [...files, own], artifact: said ?? own, progress: records.find(isProgress) ?? `${folder}/${id}.progress.md` };
}

// ---- the files its tests read

/** The shell tests among the files of a task, by their names. */
export const shellTestsOf = ({ files }: Pick<PathsOfATask, "files">): readonly string[] =>
  [...new Set(files.filter((path) => path.endsWith(".test.sh") && nameIn(path) !== ".test.sh" && !/[ \t*?[]/.test(path)).map(nameIn))];
/** What a shell test says it reads, in the comment it begins with. A line further down that looks the same says nothing. */
export function pinsIn({ raw }: RawText): readonly string[] {
  const lines = raw.split("\n").filter((line) => !/^[ \t]*$/.test(line));
  const end = lines.findIndex((line) => !line.startsWith("#"));
  return lines.slice(0, end < 0 ? lines.length : end).flatMap((line) => /^# pins:[ \t]+(.*)$/.exec(line)?.[1]?.split(/[ \t]+/).filter((path) => path !== "") ?? []);
}

// ---- the name of its agent

/** The id of the task, and for an agent that is started again for it the first `<id>-r<n>` that no agent of the run has had. */
export function nameForTheTask({ id }: Pick<Task, "id">, taken: readonly string[]): string {
  const nameAt = (count: number): string => (count === 1 ? id : `${id}-r${count}`);
  let count = 1;
  while (taken.includes(nameAt(count))) count += 1;
  return nameAt(count);
}

// ---- the branch of its worktree

/** The number a run or an epic has in its name, and the name itself where it has none. */
const numberIn = (name: string): string => /^(?:wave|epic)-([0-9][^-]*)/.exec(name)?.[1] ?? name;
/** The waves are numbered anew in each epic, so the branch names the epic too: one that an older wave of the same number left is not met. */
export const branchForTheTask = ({ id }: Pick<Task, "id">, { run, epic }: { readonly run: RunName; readonly epic: string | null }): string =>
  `wt/${epic === null ? "" : `${numberIn(nameIn(epic))}-`}${numberIn(run)}-${id}`;

// ---- the tools its text names

/** Each tool of bionic's that a text names as Claude calls it. */
export const toolsNamedIn = ({ raw }: RawText): readonly string[] => [...raw.matchAll(/bionic[A-Za-z0-9_-]*?__([a-z]+_[A-Za-z0-9_]+(?:-[A-Za-z0-9_]+)*)/g)].flatMap(([, tool]) => tool ?? []);
