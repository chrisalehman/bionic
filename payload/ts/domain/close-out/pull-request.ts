// The text of a release's pull request. People write its title and most of its sections, and bionic adds what the run shows. The words of
// what it shows are given in: here it is decided which facts they are of, where they stand, and what the written part may say.
import { type MaskedText, maskPage } from "../../core/mask.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { byBytes } from "../../core/text/order.ts";
import { REVIEW_QUESTIONS } from "../../formats/documents/tasks-table.ts";
import type { StandingCause } from "../evidence/reviews.ts";
import { headState, type SaidOfHead } from "../evidence/test-runs.ts";
import type { FullTestRun } from "../evidence/types.ts";
import type { RunState, TaskState } from "../run/types.ts";
import type { ToldReview } from "./list-of-changes.ts";
import { knownLimitsOfARelease, type ReleasedCriterion } from "./release.ts";
import type { PullRequestText } from "./types.ts";

// ---- what the run shows

/** What the orchestrator decides itself: a decision nobody else ruled on, what an agent at work is to do, and why a review failed again. */
export type OwnCall = "decision" | "ruling" | "diagnosis";
interface RunOfARelease {
  readonly run: Pick<RunState, "begunAt" | "decisions" | "instructions" | "instructionsTakenBack" | "diagnoses">;
  /** Each full test run that had a result, and each word of the principal's that goes over one, in the order of the record. */
  readonly said: readonly SaidOfHead[];
  /** Of each task of the plan. */
  readonly tasks: readonly TaskState[];
  /** The tasks the orchestrator added itself. Null where a plan that was approved is not there to compare with. */
  readonly ownTasks: readonly string[] | null;
  readonly criteria: readonly ReleasedCriterion[];
  readonly reviews: readonly ToldReview[];
  readonly causes: readonly StandingCause[];
  /** The records of the decisions this run made, each by its name. */
  readonly decisionRecords: readonly string[];
}
interface Count {
  readonly met: number;
  readonly of: number;
  readonly waived: number;
}
export interface PullRequestFacts extends Pick<RunOfARelease, "ownTasks" | "decisionRecords"> {
  /** The one that stands for the version, and how many tasks landed since, which is null where nobody can read that. Null where none has a result that still counts. */
  readonly fullTestRun: { readonly run: FullTestRun; readonly landedSince: number | null } | null;
  /** How many of the run's full test runs had a result. */
  readonly fullTestRuns: number;
  readonly calls: readonly { readonly kind: OwnCall; readonly count: number }[];
  readonly landed: number;
  readonly tasks: number;
  readonly criteria: Count;
  /** Those that are for a person to see, counted apart. */
  readonly ofThePrincipal: Count;
  /** The newest of each question, in the order the questions were first answered. */
  readonly reviews: readonly ToldReview[];
  /** What the release goes over. It is told whatever the reviews say. */
  readonly releasedOver: readonly ToldReview[];
  readonly knownLimits: readonly string[];
}
const countOf = (criteria: readonly ReleasedCriterion[]): Count => ({
  met: criteria.filter(({ state, owes }) => state === "shown" && owes === "nothing").length, of: criteria.length, waived: criteria.filter(({ state }) => state === "waived").length,
});
/** The run that decides what the head comes to. One that is out of date stands for nothing, and one the principal released over is told as it ended. */
function runOfTheVersion(said: readonly SaidOfHead[], tasks: readonly TaskState[]): PullRequestFacts["fullTestRun"] {
  const state = headState(said);
  const isIt = ({ run }: Extract<SaidOfHead, { readonly kind: "full-test-run" }>): boolean => (state.is === "released-over" ? run.commit === state.commit : (state.is === "passed" || state.is === "failed") && run === state.run);
  const standing = said.findLast((one) => one.kind === "full-test-run" && isIt(one));
  if (standing?.kind !== "full-test-run") return null;
  const { run, since } = standing;
  const after = typeof since === "string" ? null : new Set(since.map(({ commit }) => commit));
  return { run, landedSince: after === null ? null : tasks.filter((one) => one.is === "landed" && after.has(one.landed.commit)).length };
}
function callsOf({ decisions, instructions, instructionsTakenBack, diagnoses }: RunOfARelease["run"]): PullRequestFacts["calls"] {
  const calls = [
    { kind: "decision", count: [...decisions.values()].filter(({ ruled }) => ruled?.direction === null).length },
    { kind: "diagnosis", count: diagnoses.length },
    // One that was taken back was decided all the same.
    { kind: "ruling", count: [...instructions, ...instructionsTakenBack].filter(({ own }) => own != null).length },
  ] as const;
  return calls.filter(({ count }) => count > 0);
}
const subjectOf = (one: ToldReview): string => (one.is === "reading" ? one.question : one.of);
export const factsOfThePullRequest = chooses({
  name: "facts-of-the-pull-request",
  decides: "A pull request tells of its release what the run shows: the full test run that stands for it, the tasks that landed, the criteria that were met and those for a person apart, what the orchestrator decided itself, the newest review of each question, what is released over, the known limits and the records of decisions. A waived criterion is not met.",
  appliesTo: "tool",
  decide: ({ run, said, tasks, ownTasks, criteria, reviews, causes, decisionRecords }: RunOfARelease): PullRequestFacts => {
    const newest = new Map(reviews.map((one) => [subjectOf(one), one]));
    return {
      fullTestRun: runOfTheVersion(said, tasks), ownTasks, decisionRecords, calls: callsOf(run),
      fullTestRuns: said.filter((one) => one.kind === "full-test-run" && one.run.at >= run.begunAt).length,
      landed: tasks.filter(({ is }) => is === "landed").length, tasks: tasks.length,
      criteria: countOf(criteria.filter(({ tier }) => tier !== "human")), ofThePrincipal: countOf(criteria.filter(({ tier }) => tier === "human")),
      reviews: [...newest].filter(([subject]) => REVIEW_QUESTIONS.some((question) => question === subject)).map(([, one]) => one),
      // A reading made after a waiver has a result of its own, and nothing is gone over any more.
      releasedOver: [...newest.values()].filter((one) => one.is === "waiver" && one.over),
      knownLimits: knownLimitsOfARelease.decide(causes),
    };
  },
});

// ---- the page people write

/** The text of a section as it stands, without the empty lines about it. */
interface WrittenSection {
  readonly heading: string;
  readonly text: string;
}
export interface RequestPage {
  /** What its first line says after one `#`. Null where it says nothing so. */
  readonly title: string | null;
  /** What stands above the first section. */
  readonly before: string;
  /** In their order. One whose heading stands twice is one section. */
  readonly sections: readonly WrittenSection[];
}
const unframed = (text: string): string => text.replace(/^\n+|\n+$/g, "");
const linesOf = (text: string): readonly string[] => (text.endsWith("\n") ? text.slice(0, -1) : text).split("\n");

/** A line in a block of code that begins as a heading does is one here: it would be one to whoever reads the page line by line. */
export function requestPageIn(text: string): RequestPage {
  const [first = "", ...rest] = linesOf(text);
  const title = first.startsWith("# ") ? first.slice(2).trim() : "";
  const sections = new Map<string, string[]>();
  const before: string[] = [];
  let into = before;
  for (const line of first.startsWith("# ") ? rest : [first, ...rest]) {
    if (!line.startsWith("## ")) into.push(line);
    else {
      const heading = line.slice(3);
      into = sections.get(heading) ?? [];
      sections.set(heading, into);
    }
  }
  return { title: title === "" ? null : title, before: unframed(before.join("\n")), sections: [...sections].map(([heading, lines]) => ({ heading, text: unframed(lines.join("\n")) })) };
}

// ---- the project's template

/** The section of a template that bionic fills. */
const PROOF = "Proof";
export interface RequestTemplate {
  readonly headings: readonly string[];
  /** Whether it has text above its first heading, so that a page may have some too. */
  readonly opens: boolean;
  /** The two first lines of the table its proof is given in. Null where it is given as a list. */
  readonly table: readonly [names: string, rule: string] | null;
}
const FENCE = /^[ \t]*(?:```|~~~)/;
/**
 * A guide may stand about its template and keep it in a block of code. Its headings are then those of the first block that has one, and
 * the guide's own are none.
 */
export function requestTemplateIn(text: string): RequestTemplate | null {
  const blocks: string[][] = [];
  const outside: string[] = [];
  let into = outside;
  for (const line of linesOf(text).map((one) => one.replace(/\r$/, ""))) {
    if (!FENCE.test(line)) into.push(line);
    else if (into !== outside) into = outside;
    else blocks.push(into = []);
  }
  const lines = blocks.find((block) => block.some((line) => line.startsWith("## "))) ?? outside;

  const headings: string[] = [];
  let [opens, names, table]: [boolean, string | null, RequestTemplate["table"]] = [false, null, null];
  for (const line of lines) {
    if (line.startsWith("## ")) {
      headings.push(line.slice(3).replace(/[ \t]+$/, ""));
      names = null;
    } else if (headings.length === 0) opens ||= !isBlank(line);
    else if (headings.at(-1) === PROOF && table === null && /^[ \t]*[|]/.test(line)) {
      if (names === null) names = line;
      else if (/^[ \t|:-]+$/.test(line)) table = [names, line];
    }
  }
  return headings.length === 0 ? null : { headings, opens, table };
}

export const templateHasItsSections = refuses({
  name: "template-has-its-sections",
  decides: "Where the project names a template for its pull requests, it can be read and has a section, or none is opened.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ template, text }: { readonly template: string; /** Null where it cannot be read. */ readonly text: string | null }): { readonly template: string; readonly isRead: boolean } | null =>
    (text !== null && requestTemplateIn(text) !== null ? null : { template, isRead: text !== null }),
});

// ---- what the page has to hold

/** What people write where the project has no template. */
const WRITTEN = ["Summary", "What changed", "Upgrade notes"] as const;
interface PageAndTemplate {
  /** The page's path. */
  readonly file: string;
  /** Null where it is not there. */
  readonly page: RequestPage | null;
  readonly template: RequestTemplate | null;
}
const writtenBy = (template: RequestTemplate | null): readonly string[] => template?.headings.filter((one) => one !== PROOF) ?? WRITTEN;
const isWritten = (page: RequestPage, heading: string): boolean => page.sections.some((one) => one.heading === heading && !isBlank(one.text));

type PageFault = "no-page" | "other-section" | "filled-section" | "section-missing" | "nothing-written";
export const pullRequestPageIsWhole = refuses({
  name: "pull-request-page-is-whole",
  decides: "A pull request is opened with a page that people wrote: each of its sections, or at least one of the project's template, none that bionic fills and none of another name.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ file, page, template }: PageAndTemplate): { readonly file: string; readonly fault: PageFault; readonly of: readonly string[]; readonly sections: readonly string[] } | null => {
    const sections = writtenBy(template);
    const fault = (one: PageFault, of: readonly string[] = []) => ({ file, fault: one, of, sections });
    if (page === null) return fault("no-page");
    const others = page.sections.map(({ heading }) => heading).filter((heading) => !sections.includes(heading));
    const filled = template?.headings.includes(PROOF) === true && others[0] === PROOF;
    if (others.length > 0) return filled ? fault("filled-section", [PROOF]) : fault("other-section", others);
    const missing = sections.filter((heading) => !isWritten(page, heading));
    if (template === null) return missing.length === 0 ? null : fault("section-missing", missing);
    return sections.length > 0 && missing.length === sections.length ? fault("nothing-written") : null;
  },
});

const LONGEST_TITLE = 72;
export const pullRequestHasATitle = refuses({
  name: "pull-request-has-a-title",
  decides: "The first line of the page is the title of the pull request, one idea in 72 characters at most.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ file, page }: PageAndTemplate): { readonly file: string; readonly length: number; readonly atMost: number } | null => {
    const length = [...page?.title ?? ""].length;
    return length > 0 && length <= LONGEST_TITLE ? null : { file, length, atMost: LONGEST_TITLE };
  },
});

// ---- the text

/** A section of what the run shows, in the words the messages give it. */
export interface ToldSection {
  readonly heading: "Testing" | "Review" | "Known limits" | "Decision records";
  /** `none`: that there is nothing of its kind to tell. */
  readonly lines: readonly { readonly is: "fact" | "released-over" | "none"; readonly text: string }[];
}
export interface ToldRequest extends Omit<PageAndTemplate, "page"> {
  readonly page: RequestPage;
  readonly told: readonly ToldSection[];
}

/** The proof of a template: each line about the tests, the reviews and the known limits, as the facts give it, in a list or in rows of the template's own table. */
function proofOf(told: readonly ToldSection[], table: RequestTemplate["table"]): string {
  const rows = told.filter(({ heading }) => heading !== "Decision records").flatMap(({ heading, lines }) => lines.map(({ text }) => {
    const isLimit = heading === "Known limits";
    if (table === null) return isLimit ? `- ${heading}: ${text}` : `- ${text}`;
    const cell = text.replaceAll("|", "/");
    if (isLimit) return `| ${heading} | ${cell} |`;
    const [subject = "", ...rest] = cell.replace(/\.$/, "").split(": ");
    return rest.length === 0 ? `| ${heading} | ${subject} |` : `| ${heading}: ${subject} | ${rest.join(": ")} |`;
  }));
  return rows.length === 0 ? "" : [...table ?? [], ...rows].join("\n");
}
const listOf = (lines: ToldSection["lines"]): string => lines.map(({ text }) => `- ${text}`).join("\n");

function sectionsOf({ page, template, told }: ToldRequest): readonly WrittenSection[] {
  const shown = told.map(({ heading, lines }) => ({ heading, text: listOf(lines) }));
  const written = (heading: string): readonly WrittenSection[] => (isWritten(page, heading) ? page.sections.filter((one) => one.heading === heading) : []);
  if (template === null) return [...WRITTEN.flatMap(written), ...shown];
  const { headings, opens, table } = template;
  const own = [
    ...(opens && !isBlank(page.before) ? [{ heading: "", text: page.before }] : []),
    ...headings.flatMap((heading) => (heading === PROOF ? [{ heading, text: proofOf(told, table) }] : written(heading))),
  ];
  if (headings.includes(PROOF)) return own;
  // A template with no place for a proof takes no facts. What is released over and what is known to be wrong are told all the same.
  const owed = told.map(({ heading, lines }) => ({ heading, lines: lines.filter(({ is }) => (heading === "Review" ? is === "released-over" : heading === "Known limits" && is !== "none")) }));
  return [...own, ...owed.filter(({ lines }) => lines.length > 0).map(({ heading, lines }) => ({ heading, text: listOf(lines) }))];
}

const COUNT = /[0-9]+ of [0-9]+/g;
const countsIn = (text: string): readonly string[] => text.match(COUNT) ?? [];
export const pullRequestCountsWhatTheRunShows = refuses({
  name: "pull-request-counts-what-the-run-shows",
  decides: "A count of so many of so many in the written part is one that the facts of the run state too, or the pull request is not opened.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: (request: ToldRequest): { readonly file: string; readonly counts: readonly string[] } | null => {
    const shown = new Set(request.told.flatMap(({ lines }) => lines.flatMap(({ text }) => countsIn(text))));
    const counts = [...new Set(sectionsOf(request).flatMap(({ text }) => countsIn(text)))].filter((one) => !shown.has(one)).toSorted(byBytes);
    return counts.length === 0 ? null : { file: request.file, counts };
  },
});

export const textOfThePullRequest = chooses({
  name: "text-of-the-pull-request",
  decides: "A pull request has the written sections and then what the run shows. By a template of the project it has that template's sections in their order, with the proof filled from the same facts, and a template with no place for a proof still tells what is released over and the known limits. Each known secret and each mail address is covered.",
  appliesTo: "tool",
  decide: (request: ToldRequest): PullRequestText => ({ title: maskPage(request.page.title ?? ""), sections: sectionsOf(request).map(({ heading, text }) => ({ heading: maskPage(heading), text: maskPage(text) })) }),
});

/** The text as the code host takes it. */
export const bodyOf = ({ sections }: PullRequestText): MaskedText => maskPage(sections.map(({ heading, text }) => (heading === "" ? text : `## ${heading}\n\n${text}`)).join("\n\n"));

export const pullRequestRules = [
  factsOfThePullRequest, templateHasItsSections, pullRequestPageIsWhole, pullRequestHasATitle, pullRequestCountsWhatTheRunShows, textOfThePullRequest,
] as const;
