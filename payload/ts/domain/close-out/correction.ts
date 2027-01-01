// A correction: the principal lets words of an approved release's entry change, and the approval stands over that change.
import type { Id } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import type { CommitsSince } from "../evidence/test-runs.ts";
import { CHANGELOG } from "./list-of-changes.ts";
import type { Correction } from "./types.ts";

type Commit = Id<"commit">;

interface CorrectedRelease {
  readonly version: string | null;
  /** The commit the release was approved at. Null where it was not, or where the approval names none. */
  readonly approved: Commit | null;
  /** The commit the working branch stands at. Null where it has none. */
  readonly head: Commit | null;
  /** Whether the head holds the approved commit. */
  readonly isPast: boolean;
}
export const correctionFollowsAnApprovedRelease = refuses({
  name: "correction-follows-an-approved-release",
  decides: "A correction is a change after the commit the principal approved for release, in a run whose plan names the version.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ version, approved, head, isPast }: CorrectedRelease): { readonly version: string; readonly approved: string; readonly head: string } | null =>
    (version !== null && approved !== null && head !== null && approved !== head && isPast ? null : { version: version ?? "", approved: approved ?? "", head: head ?? "" }),
});

export interface ChangedFile {
  readonly path: string;
  /** Whether it is prose by the project's own list. */
  readonly isProse: boolean;
  /** Whether a release writes it, as its entry or the plugin's version. */
  readonly isOfTheRelease: boolean;
}
export const correctionChangesDocumentsAlone = refuses({
  name: "correction-changes-documents-alone",
  decides: "A correction holds changes of the list of changes and of prose that no release writes. Code, a test, a setting or another document of the release needs the release to be approved again.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ approved, files }: { readonly approved: Commit; /** Each that a commit since changed, one that was changed back among them. */ readonly files: readonly ChangedFile[] }): { readonly approved: string; readonly files: readonly string[] } | null => {
    const others = files.filter(({ path, isProse, isOfTheRelease }) => path !== CHANGELOG && !(isProse && !isOfTheRelease)).map(({ path }) => path);
    return others.length === 0 ? null : { approved, files: others };
  },
});

/** Lines that one side of a change has and the other has not, by their numbers on that side. */
export interface ChangedLines {
  readonly side: "approved" | "corrected";
  readonly from: number;
  readonly count: number;
}
interface CorrectedEntry {
  readonly version: string;
  readonly approved: Commit;
  /** The list of changes at each of the two commits. Null where there is none. */
  readonly before: string | null;
  readonly after: string | null;
  /** In the order of the lines. */
  readonly changed: readonly ChangedLines[];
}
export const correctionChangesTheEntry = refuses({
  name: "correction-changes-the-entry",
  decides: "Where the list of changes is as it was approved there is nothing to correct, and a change of other prose needs no correction.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ version, approved, before, after }: CorrectedEntry): { readonly version: string; readonly approved: string } | null => (before === after ? { version, approved } : null),
});

/** The lines of the version's entry, from its heading to the last before the next. */
function entryLines(changelog: string | null, version: string): readonly [first: number, last: number] | null {
  const lines = (changelog ?? "").replace(/\n$/, "").split("\n");
  const first = lines.findIndex((line) => `${line} `.startsWith(`## ${version} `));
  if (first === -1) return null;
  const next = lines.findIndex((line, at) => at > first && line.startsWith("## "));
  return [first + 1, next === -1 ? lines.length : next];
}
export const correctionStaysInItsEntry = refuses({
  name: "correction-stays-in-its-entry",
  decides: "Each line that a correction changes lies in the entry of the version it is for, as it was approved and as it is now. A line of another entry is no correction.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ version, approved, before, after, changed }: CorrectedEntry): { readonly version: string; readonly approved: string; readonly line: number; readonly side: ChangedLines["side"] } | null => {
    const entry = { approved: entryLines(before, version), corrected: entryLines(after, version) };
    const outside = changed.find(({ side, from, count }) => {
      const own = entry[side];
      return count > 0 && (own === null || from < own[0] || from + count - 1 > own[1]);
    });
    return outside === undefined ? null : { version, approved, line: outside.from, side: outside.side };
  },
});

// ---- what it leaves of the approval

/** A commit since the approval, with the files it changed and whether it is the reviews of the release that bionic wrote into the entry. */
export type CommitSinceApproval = Exclude<CommitsSince, string>[number] & { readonly files: readonly ChangedFile[]; readonly isReviewsPart: boolean };
interface SinceTheApproval {
  readonly approved: Commit;
  readonly since: Extract<CommitsSince, string> | readonly CommitSinceApproval[];
  /** The newest of the run. Null where it has none. */
  readonly correction: Correction | null;
}
/**
 * The rule on the approval of a release lets prose pass and nothing else. Two changes of the entry count as prose there: what the
 * principal said of it as a correction, and the reviews that bionic wrote last, which are of the version and no change to it.
 */
export const changesSinceAnApproval = chooses({
  name: "changes-since-an-approval",
  decides: "After a release is approved, a change of its entry up to the commit of a correction ends the approval no more than prose does, and neither do the reviews that bionic writes into the entry last. A later change of the entry does.",
  appliesTo: "tool",
  decide: ({ approved, since, correction }: SinceTheApproval): CommitsSince => {
    if (typeof since === "string") return since;
    const written = since.slice(0, since.findLastIndex(({ isReviewsPart, files }) => !isReviewsPart || files.some(({ path }) => path !== CHANGELOG)) + 1);
    const corrected = correction?.approved === approved ? written.findIndex(({ commit }) => commit === correction.corrected) : -1;
    return since.map(({ commit, changes, files }, at) => {
      const isSaid = at <= corrected && files.every(({ path, isOfTheRelease }) => path === CHANGELOG || !isOfTheRelease);
      return { commit, changes: changes === "release-documents" && (at >= written.length || isSaid) ? "prose" : changes };
    });
  },
});

export const correctionRules = [correctionFollowsAnApprovedRelease, correctionChangesDocumentsAlone, correctionChangesTheEntry, correctionStaysInItsEntry, changesSinceAnApproval] as const;
