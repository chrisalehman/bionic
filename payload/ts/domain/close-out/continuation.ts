// What a run hands on as it ends: the deferrals the next one begins with, the page that holds them, and the wave's row in its epic.
// The page is for people, and somebody may have written in it before, so it is added to and never written over.
import type { Id, RunName, TaskId } from "../../core/ids.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import { isBlank, trimmed } from "../../core/text/blanks.ts";
import { bodyOf, type BodyLine } from "../../formats/documents/written-document.ts";
import { causeName, type RecordedCause, type StandingCause } from "../evidence/reviews.ts";
import type { TaskKind } from "../plan/types.ts";
import type { TaskState } from "../run/types.ts";

// ---- the deferrals

/** A deferral an earlier run left, as this run's requirements answer it. */
export interface InheritedDeferral {
  /** The cause, by the name it was handed on under. */
  readonly cause: string;
  /** The line it was handed on in. */
  readonly text: string;
  /** `again`: this run put it off too. `adopted`: a requirement of this run took it up. */
  readonly now: "open" | "again" | "adopted" | "closed";
}
export interface CarriedInstruction {
  readonly instruction: string;
  readonly words: string;
  /** Where it lives on. */
  readonly home: string;
}
export type Deferral =
  | { readonly is: "cause"; readonly cause: string; readonly from: RunName } & Pick<RecordedCause, "severity" | "reach" | "title" | "sentence">
  | { readonly is: "inherited" } & Pick<InheritedDeferral, "cause" | "text">
  | { readonly is: "instruction" } & CarriedInstruction;
interface LeftByARun {
  readonly run: RunName;
  readonly causes: readonly StandingCause[];
  readonly inherited: readonly InheritedDeferral[];
  /** Those that were settled by being carried to a later run. */
  readonly carried: readonly CarriedInstruction[];
}
export const deferralsOfARun = chooses({
  name: "deferrals-of-a-run",
  decides: "A run hands on the causes it deferred, those it was handed and did not settle, and the instructions that were carried to a later run. Nothing that was fixed, closed or taken up is handed on.",
  appliesTo: "tool",
  decide: ({ run, causes, inherited, carried }: LeftByARun): readonly Deferral[] => {
    const named = causes.map(({ reading, cause, state }) => ({ name: causeName(reading, cause), cause, state }));
    const settled = new Set([...named.filter(({ state }) => state === "fixed").map(({ name }) => name), ...inherited.filter(({ now }) => now === "closed" || now === "adopted").map(({ cause }) => cause)]);
    return [
      ...named.filter(({ name, state }) => state === "deferred" && !settled.has(name))
        .map(({ name, cause: { severity, reach, title, sentence } }) => ({ is: "cause", cause: name, severity, reach, title, sentence, from: run }) as const),
      ...inherited.filter(({ cause, now }) => (now === "open" || now === "again") && !settled.has(cause)).map(({ cause, text }) => ({ is: "inherited", cause, text }) as const),
      ...carried.map((one) => ({ is: "instruction", ...one }) as const),
    ];
  },
});

// ---- the page

/** The section the next run reads. It reads none of it in a block of code. */
const DEFERRALS = "Deferrals";
const DEFERRED = /^deferred:[ \t]+([^ \t]+)/;

/** A section the page is to hold. */
export interface SectionToHold {
  readonly heading: string;
  readonly lines: readonly string[];
  /** What a line of it begins with where the page holds one such reading and no second. Null where each line counts for itself. */
  readonly oneBegins: string | null;
}
interface PageToHold {
  /** Null where there is none. */
  readonly page: string | null;
  readonly sections: readonly SectionToHold[];
  /** The deferrals that this run settled, by the names of their causes. */
  readonly settled: readonly string[];
}
interface SectionToAdd {
  readonly heading: string;
  readonly lines: readonly string[];
  /** So that its heading is added too. */
  readonly isNew: boolean;
}
export type ChangesOfAPage =
  | { readonly is: "write" }
  | {
    readonly is: "add";
    /** The lines that go, counted from 1. */
    readonly drop: readonly number[];
    /** What is added at the end of each section, in the order it was asked for. */
    readonly add: readonly SectionToAdd[];
  };

interface PagePart {
  readonly heading: string | null;
  readonly lines: readonly BodyLine[];
}
/** The page by its headings of the second level. One in a block of code is a line of the block. */
function partsOf(page: string): readonly PagePart[] {
  const parts: { heading: string | null; lines: BodyLine[] }[] = [{ heading: null, lines: [] }];
  for (const one of bodyOf(page).lines) {
    if (one.is === "prose" && one.text.startsWith("## ")) parts.push({ heading: one.text.slice(3), lines: [] });
    else parts.at(-1)?.lines.push(one);
  }
  return parts;
}
export const changesOfAContinuation = chooses({
  name: "changes-of-a-continuation",
  decides: "A page on the end of a run that is there already is kept as it is. The deferrals this run settled are taken out of it, and each line and each section it lacks is added once. A deferral in a block of code is lacking, for the next run reads none there.",
  appliesTo: "tool",
  decide: ({ page, sections, settled }: PageToHold): ChangesOfAPage => {
    if (page === null) return { is: "write" };
    const parts = partsOf(page);
    const goes = ({ is, text }: BodyLine): boolean => is === "prose" && settled.includes(DEFERRED.exec(text)?.[1] ?? "");
    return {
      is: "add",
      drop: parts.filter(({ heading }) => heading === DEFERRALS).flatMap(({ lines }) => lines.filter(goes)).map(({ line }) => line),
      add: sections.flatMap(({ heading, lines, oneBegins }): readonly SectionToAdd[] => {
        const own = parts.find((part) => part.heading === heading);
        const wanted = [...new Set(lines.filter((line) => !isBlank(line)))];
        if (own === undefined) return [{ heading, lines: wanted, isNew: true }];
        const held = own.lines.filter(({ is }) => is === "prose" || heading !== DEFERRALS).map(({ text }) => text);
        const isHeld = oneBegins !== null && held.some((text) => text.startsWith(oneBegins));
        const missing = isHeld ? [] : wanted.filter((line) => !held.includes(line));
        return missing.length === 0 ? [] : [{ heading, lines: missing, isNew: false }];
      }),
    };
  },
});

interface WriterOfAPage {
  /** The page, by each path a plan may name it with. */
  readonly paths: readonly string[];
  readonly tasks: readonly { readonly task: TaskId; readonly kind: TaskKind; readonly is: TaskState["is"]; readonly files: readonly string[] }[];
}
export const continuationIsWrittenByItsTask = tells({
  name: "continuation-is-written-by-its-task",
  decides: "Where a task of the close-out that was started has the page on the end of the run among its files, that task writes it and the close-out writes none of it.",
  appliesTo: "tool",
  decide: ({ paths, tasks }: WriterOfAPage): { readonly task: string; readonly file: string } | null =>
    tasks.filter(({ kind, is }) => kind === "close-out" && is !== "pending" && is !== "dropped")
      .flatMap(({ task, files }) => files.filter((file) => paths.includes(file)).slice(0, 1).map((file) => ({ task, file })))[0] ?? null,
});
export const continuationNamesACommit = refuses({
  name: "continuation-names-a-commit",
  decides: "The page on the end of a run is written with the commit its branch went into, so it is not written where there is none.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ into, commit, isWritten }: { readonly into: string | null; readonly commit: Id<"commit"> | null; readonly isWritten: boolean }): { readonly into: string } | null =>
    (isWritten || (into !== null && commit !== null) ? null : { into: into ?? "" }),
});
const MARK = /<fill: ([^>\n]*)>/g;
export const marksLeftInAContinuation = tells({
  name: "marks-left-in-a-continuation",
  decides: "Each place of the page that only a person can fill in, and nobody did, is named as the run ends.",
  appliesTo: "tool",
  decide: (page: string): { readonly marks: readonly string[] } | null => {
    const marks = Array.from(page.matchAll(MARK), ([, mark = ""]) => mark);
    return marks.length === 0 ? null : { marks };
  },
});
export const reviewsTheEntryLeavesOut = chooses({
  name: "reviews-the-entry-leaves-out",
  decides: "A review or a waiver that was recorded after the release's entry was written is in no list of changes, so the page on the end of the run holds it.",
  appliesTo: "tool",
  /** `lines` are those the run's reviews make now, and `merged` is the list of changes as it was merged, null where no merge was read. */
  decide: ({ lines, merged }: { readonly lines: readonly string[]; readonly merged: string | null }): readonly string[] => {
    const held = new Set(merged?.split("\n"));
    return merged === null ? [] : lines.filter((line) => !held.has(line));
  },
});

// ---- the row of the epic

export interface WaveToList {
  readonly wave: string;
  /** The epic's plan. Null for a run of no epic. */
  readonly epic: string | null;
  readonly version: string | null;
  readonly plan: string;
  readonly design: string;
  /** What the design, or else the plan, says of the decisions it recorded: the paths, or a word for none. Null where neither says. */
  readonly records: readonly string[] | null;
  /** The branch the release went into, or the working branch of a run that was put off. */
  readonly branch: string;
  /** The commit of the merge, or else the head of that branch. */
  readonly commit: Id<"commit"> | null;
  readonly isParked: boolean;
  /** The day it ended, on the machine's calendar. */
  readonly day: string;
}
const saysNothing = (records: WaveToList["records"]): boolean => records === null || records.every(isBlank);
/** A row parts its cells by a bar. */
const BAR = /\|/g;
type NoRow = { readonly why: "version" | "decision-records" | "commit"; readonly wave: string; readonly epic: string; readonly of: string };
function rowMissing({ wave, epic, version, records, branch, commit }: WaveToList): NoRow | null {
  const found = { wave, epic: epic ?? "" };
  if (version?.includes("|") === true) return { ...found, why: "version", of: version };
  if (epic === null) return null;
  if (saysNothing(records)) return { ...found, why: "decision-records", of: "" };
  return commit === null ? { ...found, why: "commit", of: branch } : null;
}
export const waveCanBeListed = refuses({
  name: "wave-can-be-listed",
  decides: "Before the run is closed out its epic's row can be written whole: with the decisions it recorded, or the word that it recorded none, and with a commit. That it recorded none and that nobody said are not told alike.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: rowMissing,
});

const SAYS_NONE = /^(?:none|—|-|n\/a|na|n\/a:.*)$/i;
function recordsListed(records: readonly string[]): readonly string[] {
  const numbers = records.flatMap((path) => /adr-([0-9]+)/.exec(path.slice(path.lastIndexOf("/") + 1))?.[1] ?? []);
  if (numbers.length > 0) return numbers;
  const written = records.map(trimmed).filter((one) => one !== "");
  return written.length === 1 && SAYS_NONE.test(written[0] ?? "") ? [] : written.map((one) => one.replace(BAR, ""));
}
export interface WaveRow extends Pick<WaveToList, "wave" | "version" | "isParked" | "day" | "branch"> {
  /** The names of the two files. */
  readonly plan: string;
  readonly design: string;
  /** The numbers of the records of decisions, or what was written where none has a number. Empty where the wave recorded none. */
  readonly records: readonly string[];
  readonly commit: Id<"commit">;
}
const nameOf = (path: string): string => path.slice(path.lastIndexOf("/") + 1);
export const rowOfAWave = chooses({
  name: "row-of-a-wave",
  decides: "A wave is listed in its epic with its version, its documents, the numbers of the decisions it recorded, and the commit it was merged as. The orchestrator adds the row, for bionic writes in no plan.",
  appliesTo: "tool",
  decide: (wave: WaveToList): WaveRow | null => {
    const { commit, records, isParked, day, branch, version } = wave;
    if (wave.epic === null || commit === null || records === null || rowMissing(wave) !== null) return null;
    return { wave: wave.wave, version, plan: nameOf(wave.plan), design: nameOf(wave.design), records: recordsListed(records), isParked, day, branch, commit };
  },
});

export const continuationRules = [
  deferralsOfARun, changesOfAContinuation, continuationIsWrittenByItsTask, continuationNamesACommit, marksLeftInAContinuation, reviewsTheEntryLeavesOut, waveCanBeListed, rowOfAWave,
] as const;
