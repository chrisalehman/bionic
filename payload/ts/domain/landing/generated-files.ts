// A landing's merge that stops only on files a command makes from others. Nobody settles such a file by hand: it is made again from what
// was merged, and the merge is then finished. bionic starts no such command; it says which are to be typed, and looks at what they left.
import type { RawText } from "../../core/calls.ts";
import type { Id, TaskId } from "../../core/ids.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import type { ConflictedFile, MergeStatus } from "./types.ts";

type Commit = Id<"commit">;
interface MadeFile {
  readonly path: string;
  readonly madeBy: string;
}
interface InFolder {
  readonly task: TaskId;
  /** Where the merge was left unfinished. */
  readonly folder: string;
}

/** The files in conflict where a command makes each of them. Null where there is none, or somebody has to settle one. */
export function madeFilesInConflict(left: MergeStatus): readonly MadeFile[] | null {
  const conflicts = left.underWay ? left.conflicts : [];
  const made = conflicts.flatMap(({ path, madeBy }) => (madeBy === null ? [] : [{ path, madeBy }]));
  return made.length > 0 && made.length === conflicts.length ? made : null;
}

type ToMake = { readonly task: string; readonly branch: string; readonly folder: string; readonly files: readonly string[]; /** Of each file, in the same order. */ readonly commands: readonly string[] };
export const generatedFilesAreToBeMadeAgain = tells({
  name: "generated-files-are-to-be-made-again",
  decides: "Where a landing's merge stops only on files a command makes from others, it is left unfinished, and the orchestrator is told each file with its command, to the letter.",
  appliesTo: "tool",
  decide: ({ task, branch, folder, left }: InFolder & { readonly branch: string; readonly left: MergeStatus }): ToMake | null => {
    const made = madeFilesInConflict(left);
    return made === null ? null : { task, branch, folder, files: made.map(({ path }) => path), commands: made.map(({ madeBy }) => madeBy) };
  },
});

interface Unfinished {
  readonly left: MergeStatus;
  /** What the merge under way is of: the head of the working branch and the task's commit. Null where git does not say. */
  readonly of: { readonly base: Commit; readonly joins: Commit } | null;
  /** Where the working branch stands now. */
  readonly head: Commit;
  /** The task's commit as it was last said ready. */
  readonly ready: Commit;
}
export const unfinishedMergeOfALanding = chooses({
  name: "unfinished-merge-of-a-landing",
  decides: "A merge that was left for its generated files is finished when the landing is asked for again. Once the task or the working branch has another commit, it is given up and begun again.",
  appliesTo: "tool",
  decide: ({ left, of, head, ready }: Unfinished): "none" | "begin-again" | "to-finish" => {
    if (!left.underWay) return "none";
    return madeFilesInConflict(left) !== null && of?.base === head && of.joins === ready ? "to-finish" : "begin-again";
  },
});

interface ChangedSince extends InFolder {
  /** Those the merge stopped on. */
  readonly conflicts: readonly ConflictedFile[];
  /** Every file that differs from what the merge left there, new ones too. Null where git could not compare them. */
  readonly changed: readonly string[] | null;
}
type Others = { readonly task: string; readonly folder: string; readonly others: readonly string[]; readonly isKnown: boolean };
/** What else the folder gains lands with the task and is no work of its branch, so nobody who read that branch has seen it. */
export const mergeChangesOnlyGeneratedFiles = refuses({
  name: "merge-changes-only-generated-files",
  decides: "A merge that stopped on generated files is finished only where those files alone were changed since. A command that changes another file, generated or not, has that done in the task's own worktree.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, folder, conflicts, changed }: ChangedSince): Others | null => {
    const others = (changed ?? []).filter((file) => !conflicts.some(({ path }) => path === file));
    return changed !== null && others.length === 0 ? null : { task, folder, others, isKnown: changed !== null };
  },
});

/** The first or the last line git puts around two versions of a part. The line between them may be any heading's, so it says nothing. */
const MARK_OF_A_CONFLICT = /^(?:<{7,}|>{7,})(?:[ \r]|$)/m;
type NotMade = { readonly task: string; readonly folder: string; readonly missing: readonly string[]; readonly marked: readonly string[]; readonly commands: readonly string[] };
export const generatedFileIsMadeAgain = refuses({
  name: "generated-file-is-made-again",
  decides: "A merge that stopped on generated files is finished only once each of them is there and holds no mark of a conflict.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, folder, files }: InFolder & { readonly files: readonly (MadeFile & { /** Null where the file is not there. */ readonly text: RawText | null })[] }): NotMade | null => {
    const missing = files.filter(({ text }) => text === null);
    const marked = files.filter(({ text }) => text !== null && MARK_OF_A_CONFLICT.test(text.raw));
    const faulty = files.filter((file) => missing.includes(file) || marked.includes(file));
    const paths = (some: readonly MadeFile[]): readonly string[] => some.map(({ path }) => path);
    return faulty.length === 0 ? null : { task, folder, missing: paths(missing), marked: paths(marked), commands: [...new Set(faulty.map(({ madeBy }) => madeBy))] };
  },
});

export const generatedFileRules = [generatedFilesAreToBeMadeAgain, unfinishedMergeOfALanding, mergeChangesOnlyGeneratedFiles, generatedFileIsMadeAgain] as const;
