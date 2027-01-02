// What the tools on criteria say, beside what a rule says.
import { short } from "../../core/text/commit.ts";
import type { Wordings } from "../wording.ts";

/** A test is named by its file and its title, as the plan writes it. `isRefuted`: a review refuted the criterion and nothing has answered that. */
export type Facts = {
  readonly "criterion-was-proved": { readonly criterion: string; readonly measured: string; readonly target: string; readonly commit: string; readonly file: string; readonly isRefuted: boolean };
  /** `isTheDesigns`: the test is the one the design names, and an earlier correction is taken back. */
  readonly "criterion-test-was-set": { readonly criterion: string; readonly from: string; readonly to: string; readonly isTheDesigns: boolean; readonly isRefuted: boolean };
  /** `questions` are those that were closed with it. */
  readonly "criterion-was-waived": { readonly criterion: string; readonly why: string; readonly commit: string; readonly questions: readonly string[] };
  /** `criterion` is the question's name where a question was to be closed. */
  readonly "criterion-not-recorded": { readonly what: "proof" | "test" | "waiver" | "question"; readonly criterion: string; readonly fault: string };
  /**
   * `by` what it is shown or refuted, and `why` it was waived. `from`: who names the test, and `nowhere` where a correction waits to be
   * confirmed. `review` is what the evidence review says of it. Each is empty where there is none.
   */
  readonly "criterion-of-run": {
    readonly criterion: string; readonly tier: string; readonly shows: string;
    readonly is: "not-shown" | "shown" | "failed" | "waived" | "refuted"; readonly by: string; readonly file: string; readonly commit: string; readonly why: string;
    readonly test: string; readonly from: "design" | "correction" | "nowhere"; readonly review: string;
  };
};
type Stands = Facts["criterion-of-run"];

const STILL_REFUTED = " A review holds it refuted all the same, and it counts as not met until a later review answers that.";
const WHAT = { "proof": "the proof of", "test": "the test of", "waiver": "the waiver of", "question": "the end of the question" } as const satisfies Readonly<Record<Facts["criterion-not-recorded"]["what"], string>>;
const SOURCES: Readonly<Record<string, string>> = { "walk": "a walk", "review": "a review", "criterion": "a measurement", "full-test-run": "a full test run" };
/** Evidence of an older record may lack its commit or its file. */
const seen = ({ by, file, commit }: Stands): string => `${SOURCES[by] ?? by}${commit === "" ? "" : ` at ${short(commit)}`}${file === "" ? "" : ` (${file})`}`;
const STANDS: { readonly [Is in Stands["is"]]: (one: Stands) => string } = {
  "not-shown": () => "Nothing shows yet that it is met.",
  "shown": (one) => `It is met, shown by ${seen(one)}.`,
  "failed": (one) => `It is not met: ${seen(one)} found that it fails.`,
  "waived": ({ commit, why }) => `The principal lets it go unmet, as of ${short(commit)}: ${why}`,
  "refuted": (one) => `It is not met: ${seen(one)} refuted it. A later review after the fix answers that, and no evidence does.`,
};
function shownBy({ test, from, tier }: Stands): string {
  if (test === "") return tier === "human" ? "A person looks at it, and no test shows it." : tier === "measured" ? "It is measured, and no test shows it." : "The design names no test for it.";
  if (from === "nowhere") return `Its test was corrected to ${test}. Until the evidence review confirms that, or a design naming it is approved, no test shows it.`;
  return `Its test is ${test}${from === "correction" ? ", corrected from the design's and confirmed" : ""}.`;
}

export const wordings: Wordings<Facts> = {
  "criterion-was-proved": ({ criterion, measured, target, commit, file, isRefuted }) =>
    `bionic: ${criterion} is recorded as met: measured ${measured}, target ${target}, at ${short(commit)} (${file}).${isRefuted ? STILL_REFUTED : ""}`,
  "criterion-test-was-set": ({ criterion, from, to, isTheDesigns, isRefuted }) =>
    (isTheDesigns
      ? `bionic: ${criterion} is shown by the test the design names again, ${to}. The correction before is taken back.`
      : `bionic: the test of ${criterion} is corrected from ${from} to ${to}, and the design is left as it is. The correction waits, and no test shows ${criterion}, until the evidence review confirms it beside the name of that test, or the principal approves a design that names it.`) + (isRefuted ? STILL_REFUTED : ""),
  "criterion-was-waived": ({ criterion, why, commit, questions }) =>
    `bionic: the principal lets ${criterion} go unmet, as of ${short(commit)}: ${why}\nThe release tells its readers so.${questions.length === 0 ? "" : ` Closed with it: the open question ${questions.join(", ")}.`}`,
  "criterion-not-recorded": ({ what, criterion, fault }) => `bionic: it could not be made sure that ${WHAT[what]} ${criterion} was recorded: ${fault}. Look at what the run holds before you try again.`,
  "criterion-of-run": (one) => [
    `${one.criterion} (${one.tier}): ${one.shows === "" ? "the design does not say what must be seen." : one.shows}`, STANDS[one.is](one), shownBy(one), ...(one.review === "" ? [] : [`The evidence review says of it: ${one.review}.`]),
  ].join("\n"),
};
