// What the tools on decisions say, and the one frame in which every decision stands before the principal.
import { short } from "../../core/text/commit.ts";
import { isNone } from "../../core/text/lists.ts";
import type { BadResult } from "../../domain/evidence/version-results.ts";
import type { Putting } from "../../domain/run/types.ts";
import { amount } from "../rules/steps.ts";
import type { Wordings } from "../wording.ts";

/** Lists of one length say of one thing what stands at the same place in each. */
type List = readonly string[];
export type Facts = {
  /** `round` is how often it was put, with this time counted. */
  readonly "decision-is-put": { readonly decision: string; readonly round: number; readonly title: string };
  /** A criterion stands in the place of the number of a cause. */
  readonly "grant-names-no-cause": { readonly finding: string };
  readonly "decision-not-put": { readonly decision: string; readonly fault: string };
  /** An answer to it counts only at the prompt of the call that records it. */
  readonly "decision-to-show-for-a-call": { readonly decision: string };
  readonly "decision-cannot-be-put-again": { readonly decision: string };
};

// ---- the frame

type Whole = NonNullable<Putting["whole"]>;
type Recorded = Whole["grants"][number];
/** What the words of a grant rest on beside the grant. */
export interface KnownOfGrants {
  /** What a person meets where a cause stands, by the cause's name. One that is not known is called by its name. */
  readonly causes: ReadonlyMap<string, string>;
  /** What each limit stands at. One that stands at nothing known is not in it. */
  readonly limits: ReadonlyMap<string, number>;
}
export interface FramedDecision extends KnownOfGrants {
  readonly decision: string;
  /** How often it was put, with this time counted. */
  readonly round: number;
  readonly title: string;
  readonly whole: Whole;
}
interface Words {
  readonly words: string;
}
const ended = ({ words }: Words): string => (/[.?!]$/.test(words) ? words : `${words}.`);
const unended = ({ words }: Words): string => words.replace(/\.$/, "");
const ENDS_A_CAUSE = { fix: "is fixed before the release", defer: "ships as it is, as a known limit" } as const;
/** What an answer grants, in one line, written from the grant alone. */
export function grantInWords(grant: Recorded, { causes, limits }: KnownOfGrants): string {
  switch (grant.what) {
    case "approval": return `the approval “${grant.approval}”`;
    case "plan": return "the change to the plan";
    case "release-over": return `the release of ${short(grant.commit)} over: ${grant.bad.map(({ says }) => says).join("; ")}`;
    case "cause": return `“${unended({ words: causes.get(grant.cause) ?? grant.cause })}” ${ENDS_A_CAUSE[grant.resolution]}`;
    case "allowance": {
      const from = limits.get(grant.allowance);
      return `the limit “${grant.allowance}”${from === undefined ? "" : ` from ${amount({ ...grant, of: from })}`} to ${amount({ ...grant, of: grant.to })}`;
    }
  }
}
export const resultInWords = (bad: BadResult): string => (bad.of === "full-test-run"
  ? `the full test run failed at ${short(bad.ran)}`
  : `the review of ${bad.of} ${bad.found.length === 0 ? "failed and names no cause to fix" : `found: ${bad.found.map((words) => unended({ words })).join("; ")}`}`);

const UNDOING: { readonly [How in Whole["undoing"]]: string } = { easy: "Easy to undo", costly: "Costly to undo", never: "Cannot be undone" };
/** The line of a frame that says what a yes gives beside the answer. */
const GRANTS = "A yes also grants";
/**
 * The decision as the principal reads it. The choices come first and the recommendation follows them. A blank line stands between two
 * groups and never inside one. A program may run the lines of a group on, so each sentence ends on its mark.
 */
export function decisionFrame({ decision, round, title, whole, ...known }: FramedDecision): string {
  const grantedBy = (answer: Recorded["answer"]): string => whole.grants.filter((one) => one.answer === answer).map((one) => grantInWords(one, known)).join("; ");
  const choices = whole.form === "yes-or-no"
    ? [[
      `- **Yes:** ${ended({ words: whole.yes })}`, `- **No:** ${ended({ words: whole.no })}`, ...(whole.grants.length === 0 ? [] : [`- ${GRANTS}: ${ended({ words: grantedBy("yes") })}`]),
    ]]
    : whole.options.map(({ text, patch, values }, at) => [
      `**${at + 1}. ${text}**${patch ? " (a patch)" : ""}`, ...whole.measures.map((measure, i) => `- ${measure}: ${values[i] ?? ""}`),
      ...(whole.grants.length === 0 ? [] : [`- ${GRANTS}: ${grantedBy(at + 1) || "nothing"}`]),
    ]);
  const facts = isNone(whole.facts) ? [] : whole.facts;
  const [fact] = facts;
  const turnsOn = fact === undefined ? [] : facts.length === 1 ? [`The answer changes if ${ended({ words: fact })}`] : ["The answer changes if:", ...facts.map((words) => `- ${unended({ words })}`)];
  const groups: readonly (readonly string[])[] = [
    [`### ${decision} · ${title}`],
    ...choices,
    [`**Recommended: ${whole.form === "options" ? "option " : ""}${whole.recommends}.** ${ended({ words: whole.why })}`],
    [`${UNDOING[whole.undoing]}: ${ended({ words: whole.undoingWhy })}`, ...(whole.undoing === "easy" || whole.principle === null ? [] : [ended({ words: whole.principle })]), ...turnsOn],
    round > 1 && whole.changed !== null ? [`Round ${round}: ${ended({ words: whole.changed })}`] : [],
  ];
  return groups.filter((lines) => lines.length > 0).map((lines) => lines.join("\n")).join("\n\n");
}
interface ToReply {
  readonly decision: string;
  readonly answers: List;
  /** Whether no other decision is open. With another one each answer names its own. */
  readonly isAlone: boolean;
}
export function decisionReplyLine({ decision, answers, isAlone }: ToReply): string {
  const each = answers.map((answer) => `**${isAlone ? "" : `${decision}: `}${answer}**`);
  return `Reply ${each.slice(0, -1).join(", ")} or ${each.at(-1) ?? ""}`;
}
/** The line by which a list names its question. */
export const decisionInAList = ({ decision, title }: Pick<FramedDecision, "decision" | "title">): string => `${decision} · ${title}`;
/** What is said to have changed where a decision is put again as it was. */
export const CHANGED: { readonly [Is in "nothing" | "ruling-undone"]: string } = { "nothing": "nothing: it is put again as it was", "ruling-undone": "its ruling is undone" };

// ---- the messages

export const wordings: Wordings<Facts> = {
  "decision-is-put": ({ decision, round, title }) => `bionic: ${decision} is put, round ${round}: ${title}.`,
  "grant-names-no-cause": ({ finding }) => `bionic: nothing was put. An answer to a decision decides a cause by its number, and “${finding}” names none. Put a criterion that a review refutes to the principal by itself, as what becomes of that finding.`,
  "decision-not-put": ({ decision, fault }) => `bionic: it could not be made sure that ${decision} was put, so do not show it: ${fault}. Look at the list of decisions before you put it again.`,
  "decision-to-show-for-a-call": ({ decision }) =>
    `bionic: ${decision} is now asked, and nothing is settled by it yet. End your turn with a message that tells the principal what they need to know to answer, in plain words, and then holds the text below to the letter, whole and on lines of its own. An answer to it does what only the approval prompt can show them whole, so nothing they type records it: once they have answered, make the call that rules ${decision}, which asks them there.`,
  "decision-cannot-be-put-again": ({ decision }) => `bionic: nothing was put. The record holds no more of ${decision} than its title and its options, so it cannot be put again as it was. Put it with all its words.`,

};
