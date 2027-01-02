// The page another session goes on from: what of it the session that writes it may say, what bionic says itself, where the page lies,
// and what a session that is handed one finds.
import type { RunName } from "../../core/ids.ts";
import { type MaskedText, maskPage } from "../../core/mask.ts";
import { chooses, refuses, tells } from "../../core/rule.ts";
import { trimmed } from "../../core/text/blanks.ts";
import { LIST_MARK, withoutMark } from "../../core/text/marks.ts";
import { bodyOf } from "../../formats/documents/written-document.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import type { Step } from "../plan/types.ts";
import type { EntryOf } from "../run/types.ts";
import type { Handoff, HandoffHeading } from "./types.ts";

/** In the order they stand on the page. */
export const HANDOFF_HEADINGS = ["summary", "goal", "state", "findings", "decisions", "ruled-out", "open", "suggested-skills", "next", "resume"] as const satisfies readonly HandoffHeading[];
/** What bionic says itself: nobody writes where a run stands from memory, nor how to go on with it. */
const OF_BIONIC: ReadonlySet<HandoffHeading> = new Set<HandoffHeading>(["state", "resume"]);

export interface WrittenPart {
  readonly heading: HandoffHeading;
  readonly text: string;
}

// ---- what is written

export type HandoffItem =
  | { readonly is: "said"; readonly text: MaskedText }
  /** A block that was copied in. The page names the file it is from and does not hold it. */
  | { readonly is: "block"; readonly lines: number };
/** A line alone is one of a block of code only where it is the edge of one. */
const isEdge = (line: string): boolean => bodyOf(line).lines[0]?.is === "code";
function itemsIn(text: string): readonly HandoffItem[] {
  const items: (string | number)[] = [];
  // Whether the next line may go on with the last item.
  let isOpen = false;
  let block: number | null = null;
  // The whole is covered before it is taken apart: a key of several lines is known by its first and its last.
  for (const { is, text: line } of bodyOf(maskPage(text)).lines) {
    const said = trimmed(line);
    if (is === "code") {
      if (!isEdge(line)) block = (block ?? 0) + 1;
      else if (block === null) [block, isOpen] = [0, false];
      else { items.push(block); block = null; }
    } else if (said === "") isOpen = false;
    else if (isOpen && !LIST_MARK.test(said)) items.push(`${items.pop() ?? ""} ${said}`);
    else {
      items.push(withoutMark(said));
      isOpen = true;
    }
  }
  if (block !== null) items.push(block);
  // And each item once more, for a name and its value may have stood on two lines.
  return items.map((one) => (typeof one === "number" ? { is: "block", lines: one } : { is: "said", text: maskPage(one) }));
}
export const itemsOfAHandoff = chooses({
  name: "items-of-a-handoff",
  decides: "What a session writes for a handoff is taken as items, each on one line, with every known secret and mail address covered. A block that was copied in is left out, and the page says of how many lines it was.",
  appliesTo: "tool",
  decide: ({ text }: Pick<WrittenPart, "text">): readonly HandoffItem[] => itemsIn(text),
});

/** What a summary says, each after its name and a colon. */
export const SUMMARY_LINES = ["doing", "learned", "open", "first"] as const;
export const linesOfASummary = chooses({
  name: "lines-of-a-summary",
  decides: "A summary says what the session is doing, what it learned, what is open and what comes first. Nothing else of it is on the page, and what was not said is named as missing.",
  appliesTo: "tool",
  decide: (items: readonly HandoffItem[]): { readonly [Line in (typeof SUMMARY_LINES)[number]]: string | null } => {
    const said = (name: string): string | null => {
      const begins = new RegExp(`^${name}[ \\t]*:[ \\t]*`, "i");
      const own = items.flatMap((one) => (one.is === "said" && begins.test(one.text) ? [one.text.replace(begins, "")] : []))[0] ?? "";
      return own === "" ? null : own;
    };
    return { doing: said("doing"), learned: said("learned"), open: said("open"), first: said("first") };
  },
});

const ABOUT_A_WORD = /^[("'`<[]+|[)"'`>\].,;:]+$/g;
const IS_A_SOURCE: readonly RegExp[] = [
  /^https?:\/\//, /[\w.~-]\/[\w.-]/, /^[\w.-]+\.(?:sh|md|log|json|jsonl|yaml|yml|txt|tsv|csv|py|js|ts|go|rs|toml|state)(?::\d+(?:-\d+)?)?$/,
  // A commit: a word of these letters alone may be a word, and one of digits alone a count.
  /^(?=.*[0-9])(?=.*[a-f])[0-9a-f]{7,40}$/,
];
export const findingNamesItsSource = chooses({
  name: "finding-names-its-source",
  decides: "A finding counts as verified where it names what it was read in: a path, an address or a commit. The page marks any other as unverified, so that the next session does not build on it.",
  appliesTo: "tool",
  decide: (item: HandoffItem): boolean =>
    item.is === "block" || item.text.includes("unverified") || item.text.split(/[ \t]+/).some((word) => IS_A_SOURCE.some((one) => one.test(word.replace(ABOUT_A_WORD, "")))),
});

interface StepOfASummary {
  /** Where the run stands. Null outside a run. */
  readonly step: Step | null;
  readonly written: readonly WrittenPart[];
}
const STEP_NAMED = /(?<![a-z0-9_])step[ \t]*:?[ \t]*([0-9]+)/gi;
export const handoffNamesTheRunsStep = refuses({
  name: "handoff-names-the-runs-step",
  decides: "A summary names no other step than the one the run's record holds.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ step, written }: StepOfASummary): { readonly named: number; readonly step: number } | null => {
    const said = written.filter(({ heading }) => heading === "summary").flatMap(({ text }) => itemsIn(text)).flatMap((one) => (one.is === "said" ? [one.text] : []));
    const named = said.flatMap((text) => Array.from(text.matchAll(STEP_NAMED), ([, number]) => Number(number))).find((number) => number !== step);
    return step === null || named === undefined ? null : { named, step };
  },
});

// ---- the page

interface PageToWrite extends Omit<Handoff, "purpose" | "sections"> {
  readonly purpose: string;
  /** What bionic read of the run and of this session, in words. */
  readonly state: string;
  /** What the session wrote, as it is to stand on the page. */
  readonly written: readonly WrittenPart[];
}
export const pageOfAHandoff = chooses({
  name: "page-of-a-handoff",
  decides: "A handoff has its sections in one order. Where the run stands and how to go on with it are said by bionic alone, whatever was written for them, and all of the page is covered as a command's text is, its mail addresses too.",
  appliesTo: "tool",
  decide: ({ from, at, run, purpose, state, written }: PageToWrite): Handoff => ({
    from, at, run, purpose: maskPage(purpose.replace(/\s+/g, " ").trim()),
    sections: HANDOFF_HEADINGS.flatMap((heading) => {
      const own = heading === "state" ? [state] : written.filter((one) => one.heading === heading && !OF_BIONIC.has(heading)).map(({ text }) => text);
      return own.length === 0 ? [] : [{ heading, text: maskPage(own.join("\n")) }];
    }),
  }),
});

// ---- its place

/** As long as a name stays one that a person reads at a glance. */
const LONGEST = 48;
const slugOf = (text: string): string => text.replace(/[^A-Za-z0-9]+/g, "-").replace(/^-/, "").slice(0, LONGEST).replace(/-$/, "").toLowerCase();
interface NameOfAPage {
  /** On the machine's calendar. */
  readonly day: string;
  readonly run: RunName | null;
  readonly purpose: string;
  /** The branch the folder is on. Null where it is on none. */
  readonly branch: string | null;
}
export const nameOfAHandoff = chooses({
  name: "name-of-a-handoff",
  decides: "A handoff is named for the day and for its run. Outside a run it is named for its purpose, covered as the page is, or else for the branch.",
  appliesTo: "tool",
  decide: ({ day, run, purpose, branch }: NameOfAPage): string => `${day}-${run ?? [slugOf(maskPage(purpose)), slugOf(branch ?? "")].find((slug) => slug !== "") ?? "session"}.md`,
});
interface PlaceOfAPage {
  readonly path: string;
  readonly stands: "nothing" | "file" | "link" | "folder";
  readonly isFolderALink: boolean;
}
export const handoffHasAPlaceOfItsOwn = refuses({
  name: "handoff-has-a-place-of-its-own",
  decides: "A handoff is written over an earlier one of its name and over nothing else: not through a link, whose other end is somebody's file, and not where a folder stands.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ path, stands, isFolderALink }: PlaceOfAPage): { readonly path: string; readonly stands: "link" | "folder" | "linked-folder" } | null =>
    (stands === "link" || stands === "folder" ? { path, stands } : isFolderALink ? { path, stands: "linked-folder" } : null),
});

// ---- a page that is handed in

export interface HandedPage {
  readonly file: string;
  /** What the page's head names. `other-form`: it has none that this version writes. */
  readonly page: "no-file" | "other-form" | {
    /** What the disk said, where the page cannot be read: nobody can say then whether it is one. */
    readonly cause: string;
  } | {
    readonly run: RunName | null;
    /** How the run was closed, by its record. Null while it is open. */
    readonly closed: EntryOf<RunEntry, "run-closed">["how"] | null;
    readonly isParked: boolean;
    readonly isPlanThere: boolean;
  };
}
export const handoffLeadsToARun = refuses({
  name: "handoff-leads-to-a-run",
  decides: "A run is gone on with from a page that is there and can be read, that this version of bionic wrote, and whose run has its plan. Otherwise nothing is bound.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ file, page }: HandedPage): { readonly file: string; readonly why: "no-file" | "other-form" | "no-plan" } | { readonly file: string; readonly why: "not-read"; readonly cause: string } | null => {
    if (typeof page === "string") return { file, why: page };
    if ("cause" in page) return { file, why: "not-read", cause: page.cause };
    return page.run === null || page.closed !== null || page.isPlanThere ? null : { file, why: "no-plan" };
  },
});
export const handoffResumesNothing = tells({
  name: "handoff-resumes-nothing",
  decides: "A page of no run, and one of a run that was delivered or put off, binds nothing, and the session is told what it is.",
  appliesTo: "tool",
  decide: ({ file, page }: HandedPage): { readonly file: string; readonly why: "no-run" | "finished" | "parked"; readonly run: string } | null => {
    if (typeof page === "string" || "cause" in page) return null;
    if (page.run === null) return { file, why: "no-run", run: "" };
    return page.closed === "finished" ? { file, why: page.isParked ? "parked" : "finished", run: page.run } : null;
  },
});

export const handoffRules = [
  itemsOfAHandoff, linesOfASummary, findingNamesItsSource, handoffNamesTheRunsStep, pageOfAHandoff, nameOfAHandoff, handoffHasAPlaceOfItsOwn, handoffLeadsToARun, handoffResumesNothing,
] as const;
