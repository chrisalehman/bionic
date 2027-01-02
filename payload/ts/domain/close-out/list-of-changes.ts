// The release's entry in the project's list of changes, and the two parts of it that bionic writes: the reviews and the known limits.
import type { Id } from "../../core/ids.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import type { ReviewLink } from "../evidence/reviews.ts";
import { resultNow } from "../evidence/reviews.ts";
import type { ReviewScope } from "../evidence/review-page.ts";
import type { ReviewResult } from "../evidence/types.ts";
import type { ReviewQuestion, TaskKind } from "../plan/types.ts";
import type { EntryOf, TaskState } from "../run/types.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { Timestamp } from "../../core/time.ts";

type Commit = Id<"commit">;

/** The project's list of changes, by its path in the repository. */
export const CHANGELOG = "CHANGELOG.md";

// ---- the parts

/** The heading of each part, and the headings of the parts that come after it. */
const PARTS = {
  "reviews": { heading: "### The reviews", before: ["### Known limits", "### The landing numbers"] },
  "known-limits": { heading: "### Known limits", before: ["### The landing numbers"] },
} as const satisfies Readonly<Record<string, { readonly heading: string; readonly before: readonly string[] }>>;
export type EntryPart = keyof typeof PARTS;

export interface PartToWrite {
  /** The list of changes as the branch holds it. Null where it has none. */
  readonly changelog: string | null;
  /** Null where the plan names none. */
  readonly version: string | null;
  readonly part: EntryPart;
  /** The sentence above the list, and the list. With nothing to list the part leaves the entry. */
  readonly opening: string;
  readonly items: readonly string[];
}
export type WrittenPart =
  | { readonly is: "to-write"; readonly changelog: string }
  /** `as-it-is`: the entry holds this very part. */
  | { readonly is: "nothing-to-write"; readonly why: "no-version" | "no-entry" | "nothing-to-list" | "as-it-is" }
  | { readonly is: "no-entry" };

/** The lines with the part in the place of the entry's own, else before the first later part, else at the entry's end. Nothing else moves. */
function withPart(lines: readonly string[], version: string, part: EntryPart, written: readonly string[]): readonly string[] {
  const { heading, before } = PARTS[part];
  const out: string[] = [];
  let [inEntry, inPart, isDone, last] = [false, false, false, ""];
  const put = (): void => {
    if (last !== "") out.push("");
    out.push(...written);
    [isDone, last] = [true, ""];
  };
  for (const line of lines) {
    if (line.startsWith("## ")) {
      if (inEntry && !isDone) put();
      [inEntry, inPart] = [line.startsWith(`## ${version} `), false];
    } else if (line.startsWith("### ")) {
      const own = line.replace(/[ \t\v\f\r]+$/, "");
      inPart = inEntry && own === heading;
      if (inEntry && !isDone && (inPart || before.some((one) => one === own))) put();
    }
    if (inPart) continue;
    out.push(line);
    last = line;
  }
  if (inEntry && !isDone) put();
  return out;
}
const hasEntry = (lines: readonly string[], version: string): boolean => lines.some((line) => line.startsWith(`## ${version} `));
/** How many items a part of a release's entry lists. Null where there is no such entry. */
export function listedIn({ changelog, version, part }: Pick<PartToWrite, "changelog" | "version" | "part">): number | null {
  const lines = changelog?.split("\n") ?? [];
  if (version === null || !hasEntry(lines, version)) return null;
  const items = (some: readonly string[]): number => some.filter((line) => line.startsWith("- ")).length;
  return items(lines) - items(withPart(lines, version, part, []));
}
/** The reviews may be written before there is an entry or after it, so without one they wait. A known limit that is owed does not. A list of limits that is empty takes the old one away. */
function partOf({ changelog, version, part, opening, items }: PartToWrite): WrittenPart {
  if (version === null) return { is: "nothing-to-write", why: "no-version" };
  const lines = changelog?.split("\n") ?? [];
  if (lines.at(-1) === "") lines.pop();
  if (!hasEntry(lines, version)) {
    if (part === "reviews") return { is: "nothing-to-write", why: "no-entry" };
    return items.length === 0 ? { is: "nothing-to-write", why: "nothing-to-list" } : { is: "no-entry" };
  }
  if (items.length === 0 && part === "reviews") return { is: "nothing-to-write", why: "nothing-to-list" };
  const written = items.length === 0 ? [] : [PARTS[part].heading, "", opening, "", ...items.map((item) => `- ${item}`), ""];
  const now = withPart(lines, version, part, written).map((line) => `${line}\n`).join("");
  return now === changelog ? { is: "nothing-to-write", why: "as-it-is" } : { is: "to-write", changelog: now };
}
export const partOfAnEntry = chooses({
  name: "part-of-an-entry",
  decides: "A part that bionic writes takes the place of the same part in the release's entry, whatever was written there by hand, else it stands before the parts that come after it, and nothing else of the list of changes moves.",
  appliesTo: "tool",
  decide: partOf,
});
export const partHasItsEntry = refuses({
  name: "part-has-its-entry",
  decides: "A known limit that is owed is written only into an entry that is there, with the version and something after it in its heading. The release would be told of without it otherwise.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (one: PartToWrite): { readonly part: EntryPart; readonly version: string; readonly items: number } | null =>
    (partOf(one).is === "no-entry" ? { part: one.part, version: one.version ?? "", items: one.items.length } : null),
});
export const partNeedsNoWriting = tells({
  name: "part-needs-no-writing",
  decides: "Where there is nothing to list, no version or no entry to list the reviews under, or the entry holds the part already, nothing is committed and the agent is told.",
  appliesTo: "tool",
  decide: (one: PartToWrite): { readonly part: EntryPart; readonly version: string; readonly why: Extract<WrittenPart, { readonly why: string }>["why"] } | null => {
    const written = partOf(one);
    return written.is === "nothing-to-write" ? { part: one.part, version: one.version ?? "", why: written.why } : null;
  },
});

// ---- who writes one, and where

const WRITTEN_BY: Readonly<Record<EntryPart, readonly TaskKind[]>> = { "reviews": ["integrate"], "known-limits": ["document", "integrate"] };
export const partIsWrittenForItsTask = refuses({
  name: "part-is-written-for-its-task",
  decides: "The reviews are written into the entry for the task that brings the release together, the known limits for that one or for the task that writes the entry, and both before that task is over.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ part, task, kind, is }: {
    readonly part: EntryPart; readonly task: string;
    /** Null where the plan has no task of that name. */
    readonly kind: TaskKind | null;
    readonly is: TaskState["is"];
  }): { readonly part: EntryPart; readonly task: string; readonly kind: string; readonly why: "no-task" | "other-kind" | "over" } | null => {
    const why = kind === null ? "no-task" : !WRITTEN_BY[part].includes(kind) ? "other-kind" : is === "landed" || is === "dropped" ? "over" : null;
    return why === null ? null : { part, task, kind: kind ?? "", why };
  },
});

export const reviewsPartFollowsTheApproval = refuses({
  name: "reviews-part-follows-the-approval",
  decides: "Where the plan tests before the reviews and writes the release after them, the reviews are written into the entry only once the release is approved, for the principal's answer to it may waive one of them.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ part, task, releaseComesLast, approvedAt }: {
    readonly part: EntryPart; readonly task: string; readonly releaseComesLast: boolean;
    /** The commit the release was approved at. Null where it was not, or where the approval names none. */
    readonly approvedAt: Commit | null;
  }): { readonly task: string } | null => (part === "reviews" && releaseComesLast && approvedAt === null ? { task } : null),
});

/** A branch and the folder that has it checked out. */
export interface PlacedBranch {
  readonly branch: string;
  /** Null where it has none. */
  readonly commit: Commit | null;
  readonly folder: string;
}
interface PlacesOfAPart {
  /** The branch of the task's own worktree, where it is at work in one and the branch is protected from nothing. */
  readonly ofTheTask: PlacedBranch | null;
  /** The branch of the folder the call comes from. Null where it is on none, or where it is a protected one or may be. */
  readonly ofTheCall: PlacedBranch | null;
  readonly working: PlacedBranch | null;
}
export const branchOfAPart = chooses({
  name: "branch-of-a-part",
  decides: "A part is committed where its entry lands from: on the branch of the task's own worktree, else on the branch of the folder the call comes from, else on the working branch. A protected branch takes none.",
  appliesTo: "tool",
  decide: ({ ofTheTask, ofTheCall, working }: PlacesOfAPart): PlacedBranch | null => (ofTheTask === null || ofTheTask.commit === null ? ofTheCall ?? working : ofTheTask),
});
export const branchCanTakeAPart = refuses({
  name: "branch-can-take-a-part",
  decides: "A part is committed only on a branch that has a commit, is checked out in no more than one folder, and has no change of the list of changes waiting there.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ place, checkouts, isChanged }: {
    readonly place: PlacedBranch | null;
    readonly checkouts: readonly string[];
    /** Whether the folder holds a change of the list of changes that is not committed. */
    readonly isChanged: boolean;
  }): { readonly branch: string; readonly folders: readonly string[]; readonly why: "no-commit" | "several-folders" | "uncommitted" } | null => {
    const branch = place?.branch ?? "";
    if (place === null || place.commit === null) return { branch, folders: [], why: "no-commit" };
    if (checkouts.length > 1) return { branch, folders: checkouts, why: "several-folders" };
    return isChanged ? { branch, folders: [place.folder], why: "uncommitted" } : null;
  },
});

// ---- the reviews a release tells of

export type ToldReview =
  | {
    readonly is: "reading"; readonly question: ReviewQuestion; readonly scope: ReviewScope; readonly result: ReviewResult; readonly commit: Commit;
    /** Null where the record names no agent for it. */
    readonly reviewer: string | null;
    readonly at: Timestamp; readonly file: string;
  }
  /** `over`: the newest review it answers had failed, or it is of a test run, so it releases over what was found. */
  | { readonly is: "waiver"; readonly of: string; readonly over: boolean; readonly commit: Commit; readonly at: Timestamp; readonly reason: string };
type Waiver = EntryOf<RunEntry, "waiver-given">;

export const reviewsToldWithARelease = chooses({
  name: "reviews-told-with-a-release",
  decides: "A release tells of each review and each waiver of one in the order of the record, and after them of each test run the principal releases over. A waiver says too where it goes over a review that had failed.",
  appliesTo: "tool",
  decide: ({ links, testRuns }: {
    /** Of every question, in the order of the record. */
    readonly links: readonly ReviewLink[];
    /** The waivers of test runs that still count. */
    readonly testRuns: readonly Waiver[];
  }): readonly ToldReview[] => {
    const waiver = ({ of, commit, at, reason }: Waiver, over: boolean): ToldReview => ({ is: "waiver", of, over, commit, at, reason });
    return [
      ...links.map((link, index): ToldReview => {
        if (link.is === "reading") {
          const { question, scope, result, commit, reviewer, at, file } = link.reading;
          return { is: "reading", question, scope, result, commit, reviewer, at, file };
        }
        const answered = links.slice(0, index).findLast((one) => one.is === "reading" && one.reading.question === link.by.of);
        return waiver(link.by, answered?.is === "reading" && resultNow(answered.reading) === "fail");
      }),
      ...testRuns.map((one) => waiver(one, true)),
    ];
  },
});

export const listOfChangesRules = [
  partOfAnEntry, partHasItsEntry, partNeedsNoWriting, partIsWrittenForItsTask, reviewsPartFollowsTheApproval, branchOfAPart, branchCanTakeAPart, reviewsToldWithARelease,
] as const;
