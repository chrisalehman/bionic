// What is moved out of the project once a run is closed: its own documents, its record and the page it began from. What git tracks,
// what other work still reads and what no run owns stays where it is.
import type { RunName } from "../../core/ids.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { climbs, isUnder, nameIn } from "../../core/text/paths.ts";

/** A file that belongs to the run, and what was read of it. */
export interface FileOfARun {
  /** In the folder of the project's documents. */
  readonly path: string;
  /** `run`: its plan or a document the plan names. `charter`: the page of an idea that the run began from. */
  readonly of: "run" | "record" | "charter";
  readonly isTracked: boolean;
  /** Another run that is not known to have ended and names the file. */
  readonly namedBy: RunName | null;
  /** What stands at its place in the archive: nothing, the same bytes or other ones. */
  readonly there: "nothing" | "same" | "other";
}
export interface RunToArchive {
  /** By its path in the same folder. */
  readonly plan: string;
  readonly record: string;
  /** Whether the project's configuration has ended runs archived. */
  readonly isWanted: boolean;
  /** The epic the run is a wave of. */
  readonly epic: { readonly name: string; readonly isOpen: boolean; /** A wave that is still to come. */ readonly waitsFor: string | null } | null;
  readonly files: readonly FileOfARun[];
}
type Why = "tracked" | "outside" | "not-wanted" | "epics-own" | "epic-open" | "wave-to-come" | "read-later" | "named";
export interface ArchivedFile {
  readonly path: string;
  /** Null for a file that goes. What keeps it is named where it has a name. */
  readonly stays: { readonly why: Why; readonly by: string } | null;
  /** Whether the archive holds it already, byte for byte, so that the one here is only dropped. */
  readonly isThere: boolean;
}

const FOLDERS = ["plans/", "specs/", "adrs/"] as const;
const IDEAS = "ideas/";
/** What is read of a run after it has ended: by the next run, and by whoever asks what was decided. */
const READ_LATER: ReadonlySet<string> = new Set(["record.jsonl", "continuation.md", "design-ledger.md", "assumptions.md"]);
/** Whether a document is its epic's own, not one of a wave. */
export const isEpics = (path: string): boolean => nameIn(path).startsWith("epic.");

function keptBy({ path, of, isTracked, namedBy }: FileOfARun, { plan, record, isWanted, epic }: RunToArchive): ArchivedFile["stays"] {
  const because = (why: Why, by = ""): ArchivedFile["stays"] => ({ why, by });
  if (isTracked) return because("tracked");
  if (of === "run" && isEpics(path) && !isEpics(plan)) return because("epics-own");
  const folders = of === "run" ? FOLDERS : of === "charter" ? [IDEAS] : [`${record}/`];
  if (climbs(path) || !folders.some((folder) => isUnder(folder, path))) return because("outside");
  if (!isWanted) return because("not-wanted");
  if (of === "run" && epic !== null && epic.isOpen) return because("epic-open", epic.name);
  if (of === "run" && epic !== null && epic.waitsFor !== null) return because("wave-to-come", epic.waitsFor);
  if (of === "record" && READ_LATER.has(path.slice(record.length + 1))) return because("read-later");
  return namedBy === null ? null : because("named", namedBy);
}
export const filesTheArchiveTakes = chooses({
  name: "files-the-archive-takes",
  decides: "A closed run's own files go to the archive. A file stays that git tracks, that lies outside the folders of a run's documents, that later work reads, that another open run names, or that the epic needs while it is open or waits for a wave. Where the project wants no archive all stay.",
  appliesTo: "tool",
  decide: (run: RunToArchive): readonly ArchivedFile[] => run.files.map((file) => ({ path: file.path, stays: keptBy(file, run), isThere: file.there === "same" })),
});

// ---- what holds the epic's files

interface EpicToEnd {
  /** The plan of the run that is closed. */
  readonly plan: string;
  /** The rows of the epic's tables of waves. */
  readonly waves: readonly {
    readonly wave: string;
    readonly status: string;
    /** The plans the row names, and whether the run of each is closed. Null where the plan is not there. */
    readonly plans: readonly { readonly plan: string; readonly isClosed: boolean | null }[];
  }[];
}
const IS_DONE = /^(?:shipped|abandoned|folded)/i;
export const waveAnEpicWaitsFor = chooses({
  name: "wave-an-epic-waits-for",
  decides: "An epic waits for its first wave that is not shipped, given up or folded into another, and of which no run is closed. It does not wait for the one that is being closed.",
  appliesTo: "tool",
  decide: ({ plan: closing, waves }: EpicToEnd): string | null =>
    waves.find(({ status, plans }) => !IS_DONE.test(status) && !plans.some(({ plan, isClosed }) => plan === closing || isClosed === true))?.wave ?? null,
});

// ---- where it goes

export const archiveGoesWhereItWasApproved = refuses({
  name: "archive-goes-where-it-was-approved",
  decides: "A run's files go to the archive its plan was approved with. Where the project's configuration now names another, nothing is done.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  /** `approved` is null where the plan names none. Both are whole paths. */
  decide: ({ approved, now }: { readonly approved: string | null; readonly now: string }): { readonly approved: string; readonly now: string } | null => (approved === null || approved === now ? null : { approved, now }),
});
export const archiveOverwritesNothing = refuses({
  name: "archive-overwrites-nothing",
  decides: "No file is moved where the archive holds other bytes at the place of one of them, so that none is lost and none is moved alone.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (run: RunToArchive): { readonly files: readonly string[] } | null => {
    const files = run.files.filter((file) => file.there === "other" && keptBy(file, run) === null).map(({ path }) => path);
    return files.length === 0 ? null : { files };
  },
});
interface ArchiveOfAProject extends RunToArchive {
  readonly archive: string;
  readonly project: string;
  /** The project whose files the folder holds. Null where it holds none. */
  readonly began: string | null;
}
export const archiveIsOfThisProject = refuses({
  name: "archive-is-of-this-project",
  decides: "Two projects of one name do not share a folder of the archive. Nothing is moved into one that another project began.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ archive, project, began, ...run }: ArchiveOfAProject): { readonly archive: string; readonly project: string; readonly began: string } | null =>
    (began === null || began === project || run.files.every((file) => keptBy(file, run) !== null) ? null : { archive, project, began }),
});

export const archiveRules = [filesTheArchiveTakes, waveAnEpicWaitsFor, archiveGoesWhereItWasApproved, archiveOverwritesNothing, archiveIsOfThisProject] as const;
