// What a release does to the issues its requirements name: one that is delivered is closed, one that is answered in part is told so,
// and one of which something was not shown is left.
import { maskPage, type MaskedText } from "../../core/mask.ts";
import { chooses, tells } from "../../core/rule.ts";
import type { CriterionState } from "../evidence/types.ts";

/** A requirement that names issues, with every criterion that is its own or is tested for it. */
export interface RequirementOfIssues {
  readonly id: string;
  readonly title: string;
  /** The issues it names, and those of which it says that it answers a part. */
  readonly closes: readonly number[];
  readonly inPart: readonly number[];
  readonly criteria: readonly { readonly criterion: string; readonly state: CriterionState["is"] }[];
}
export interface IssuesOfARelease {
  readonly delivered: readonly number[];
  /** With the requirements that were met. Their titles go to the code host in a comment, so they are covered as a page is. */
  readonly inPart: readonly { readonly issue: number; readonly requirements: readonly string[]; readonly titles: readonly MaskedText[] }[];
  /** With each criterion that is not shown, those of them that were waived, and the requirements that have no criterion. */
  readonly left: readonly { readonly issue: number; readonly criteria: readonly string[]; readonly waived: readonly string[]; readonly without: readonly string[] }[];
}
const isMet = ({ criteria }: RequirementOfIssues): boolean => criteria.length > 0 && criteria.every(({ state }) => state === "shown");
export const issuesOfARelease = chooses({
  name: "issues-of-a-release",
  decides: "An issue is delivered once each criterion of every requirement that names it is shown, and a waiver shows nothing. One that a requirement answers in part stays open, and is told of each requirement that was met.",
  appliesTo: "tool",
  decide: (requirements: readonly RequirementOfIssues[]): IssuesOfARelease => {
    const named = [...new Set(requirements.flatMap(({ closes, inPart }) => [...closes, ...inPart]))].map((issue) => {
      const own = requirements.filter(({ closes, inPart }) => closes.includes(issue) || inPart.includes(issue));
      return { issue, isInPart: own.some(({ inPart }) => inPart.includes(issue)), met: own.filter(isMet), unmet: own.filter((one) => !isMet(one)) };
    });
    const isTold = ({ isInPart, met }: (typeof named)[number]): boolean => isInPart && met.length > 0;
    return {
      delivered: named.filter(({ isInPart, unmet }) => !isInPart && unmet.length === 0).map(({ issue }) => issue),
      inPart: named.filter(isTold).map(({ issue, met }) => ({ issue, requirements: met.map(({ id }) => id), titles: met.map(({ title }) => maskPage(title)) })),
      left: named.filter((one) => !isTold(one) && one.unmet.length > 0).map(({ issue, unmet }) => {
        const owed = unmet.flatMap(({ criteria }) => criteria.filter(({ state }) => state !== "shown"));
        return {
          issue, criteria: owed.map(({ criterion }) => criterion), waived: owed.filter(({ state }) => state === "waived").map(({ criterion }) => criterion),
          without: unmet.filter(({ criteria }) => criteria.length === 0).map(({ id }) => id),
        };
      }),
    };
  },
});

/** An issue the release answers, as the code host shows it. */
export interface HostIssue {
  readonly issue: number;
  /** The requirements that answer a part of it. Null for one that is delivered. */
  readonly inPart: { readonly requirements: readonly string[]; readonly titles: readonly MaskedText[] } | null;
  readonly stands: "open" | "closed" | "not-read";
}
export const whatIsDoneOnAnIssue = chooses({
  name: "what-is-done-on-an-issue",
  decides: "A delivered issue that is open is closed with a comment, and one answered in part gets a comment alone. Nothing is done on a closed one, nor on one whose state could not be read.",
  appliesTo: "tool",
  decide: ({ inPart, stands }: HostIssue): "close" | "comment" | "nothing" => (stands !== "open" ? "nothing" : inPart === null ? "close" : "comment"),
});
export const issueIsLeftToAPerson = tells({
  name: "issue-is-left-to-a-person",
  decides: "An issue the code host did not let bionic close or comment on is named with the cause, for a person to do it. It does not hold the close-out.",
  appliesTo: "tool",
  decide: ({ issue, inPart, stands, failed }: HostIssue & { /** What the host said as it refused. Null where it did not. */ readonly failed: string | null }): { readonly issue: number; readonly owed: "close" | "comment"; readonly cause: string } | null =>
    (stands === "closed" || failed === null ? null : { issue, owed: inPart === null ? "close" : "comment", cause: failed }),
});

export const issueRules = [issuesOfARelease, whatIsDoneOnAnIssue, issueIsLeftToAPerson] as const;
