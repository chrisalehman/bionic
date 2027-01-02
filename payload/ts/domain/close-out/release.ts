// What is released: the version the plan names, made of one commit, with the causes that were left unfixed. What is put to the principal
// with it, and what becomes of its pull request.
import type { Id } from "../../core/ids.ts";
import { maskCommand } from "../../core/mask.ts";
import { chooses, refuses } from "../../core/rule.ts";
import { isBlank } from "../../core/text/blanks.ts";
import { byBytes } from "../../core/text/order.ts";
import type { RunEntry } from "../../formats/records/run-record.ts";
import { causeName, type StandingCause, type wordOwed } from "../evidence/reviews.ts";
import type { ReleasedQuestion } from "../evidence/rules.ts";
import type { CriterionState, TestTier } from "../evidence/types.ts";
import { RELEASE } from "../steps/approvals.ts";
import type { RunState } from "../run/types.ts";
import type { Approval } from "../steps/types.ts";
import type { Release } from "./types.ts";

type Commit = Id<"commit">;

// ---- what it is made of

interface RunToRelease {
  /** As the plan names them. Null where it does not. */
  readonly version: string | null;
  readonly branch: string | null;
  readonly into: string | null;
  /** The commit the working branch stands at. Null where it has none. */
  readonly head: Commit | null;
  /** The causes that stand, of every question of the reviews, in the order of the record. */
  readonly causes: readonly StandingCause[];
  readonly approval: Approval;
}
const leftUnfixed = (causes: readonly StandingCause[]): readonly StandingCause[] => causes.filter(({ state }) => state === "deferred");

export const releaseOfARun = chooses({
  name: "release-of-a-run",
  decides: "A release is the version the plan names, made of the commit the working branch stands at, merged into the branch the plan names, and its known limits are the causes that were left unfixed. Where the plan names no version or no branch, or the branch has no commit, there is none yet.",
  appliesTo: "tool",
  decide: ({ version, head, branch, into, causes, approval }: RunToRelease): Release | null =>
    version === null || head === null || branch === null || into === null ? null : { version, commit: head, branch, into, knownLimits: leftUnfixed(causes).map(({ cause }) => cause), approval },
});

export const knownLimitsOfARelease = chooses({
  name: "known-limits-of-a-release",
  decides: "The known limits of a release are told as the sentences of the causes that were left unfixed, in the order they were recorded and each sentence once. One with no sentence is not among them: it is asked for first.",
  appliesTo: "tool",
  decide: (causes: readonly StandingCause[]): readonly string[] => [...new Set(leftUnfixed(causes).map(({ cause }) => cause.sentence).filter((sentence) => !isBlank(sentence)))],
});

// ---- what is asked for

/** What a call to publish names, beside what the plan does. */
interface AskedRelease {
  readonly asked: string | null;
  readonly planned: string | null;
  /** The address of a pull request that was opened by hand. Null where bionic is to open it. */
  readonly byHand: string | null;
  /** The version the principal approved last. Null where they approved none, or one that was put to them without a version. */
  readonly approved: string | null;
}
export const versionIsThePlans = refuses({
  name: "version-is-the-plans",
  decides: "A release is published under the version its plan names and no other, and where the principal approved a version, that is the one. A pull request that was opened by hand is recorded for a plan with no version too.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ asked, planned, byHand, approved }: AskedRelease): { readonly asked: string; readonly planned: string; readonly byHand: boolean; readonly approved: string } | null =>
    (asked === planned && (planned !== null || byHand !== null) && (approved === null || approved === planned) ? null : { asked: asked ?? "", planned: planned ?? "", byHand: byHand !== null, approved: approved ?? "" }),
});

export const releaseNamesItsBranches = refuses({
  name: "release-names-its-branches",
  decides: "A release is published only where the plan names the branch it is made on, which has a commit, and the branch it is merged into.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ branch, into, head }: Pick<RunToRelease, "branch" | "into" | "head">): { readonly missing: readonly ("working-branch" | "integration-branch")[]; readonly empty: string } | null => {
    const missing = [...(branch === null ? ["working-branch"] as const : []), ...(into === null ? ["integration-branch"] as const : [])];
    const empty = head === null ? branch ?? "" : "";
    return missing.length === 0 && empty === "" ? null : { missing, empty };
  },
});

interface PushAddress {
  /** The account of the code host the project names for its pushes. Null where it names none. */
  readonly account: string | null;
  /** Where the project's remote is pushed to, as git has it. */
  readonly address: string;
  /** Whether that is the code host's address on the web, the one form under which a push can be made as a named account. */
  readonly takesAnAccount: boolean;
}
export const pushCanBeMadeAsTheAccount = refuses({
  name: "push-can-be-made-as-the-account",
  decides: "Where the project names the account its pushes are made as, a release is pushed only to an address that lets it be that account.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  // An address may hold a password.
  decide: ({ account, address, takesAnAccount }: PushAddress): { readonly account: string; readonly address: string } | null =>
    (account === null || takesAnAccount ? null : { account, address: maskCommand({ raw: address }) }),
});

// ---- its pull request

/** A pull request as the run's record holds it. */
export interface RecordedRequest {
  readonly address: string;
  readonly commit: Commit;
  readonly branch: string;
  readonly into: string;
}
interface RequestedRelease extends Pick<Release, "commit" | "branch" | "into"> {
  readonly byHand: string | null;
  readonly recorded: RecordedRequest | null;
  /** Whether the code host says that the recorded one is merged. */
  readonly isMerged: boolean;
  /** One that is open on the code host for the same two branches. Null where there is none. */
  readonly open: string | null;
}
export type CourseOfARelease =
  /** Nothing is pushed or opened. `isNew`: the record does not say yet that this request carries this commit. */
  | { readonly is: "record"; readonly address: string; readonly isNew: boolean }
  | { readonly is: "push"; readonly address: string }
  | { readonly is: "push-and-open" };
export const courseOfARelease = chooses({
  name: "course-of-a-release",
  decides: "A release has one pull request for its two branches. One opened by hand, or recorded with this very commit, is only recorded. One that stands open takes the new commits. A merged one takes no more, so another is opened.",
  appliesTo: "tool",
  decide: ({ commit, branch, into, byHand, recorded, isMerged, open }: RequestedRelease): CourseOfARelease => {
    const own = recorded !== null && recorded.branch === branch && recorded.into === into ? recorded : null;
    if (byHand !== null) return { is: "record", address: byHand, isNew: own?.address !== byHand || own.commit !== commit };
    if (own?.commit === commit) return { is: "record", address: own.address, isNew: false };
    const standing = own !== null && !isMerged ? own.address : open;
    return standing === null ? { is: "push-and-open" } : { is: "push", address: standing };
  },
});

// ---- what is put to the principal with it

export interface ReleasedCriterion {
  readonly criterion: string;
  readonly tier: TestTier;
  readonly state: CriterionState["is"];
  /** Whether it is owed by now. */
  readonly isDue: boolean;
  /** What it owes beside its evidence, by the rule on that. */
  readonly owes: ReturnType<typeof wordOwed>;
  /** Whether its test was corrected and the review of the evidence has still to confirm that test. */
  readonly testWaits: boolean;
}
/** An approval that an open task of the plan waits for. */
export interface ReleasedApproval {
  readonly approval: Approval;
  /** Whether it was given for the version as it now is. */
  readonly holds: boolean;
}
export interface ReleasePage {
  readonly questions: readonly ReleasedQuestion[];
  readonly criteria: readonly ReleasedCriterion[];
  readonly approvals: readonly ReleasedApproval[];
  /** Whether the version passes its tests and holds nothing that was not read or not decided. */
  readonly isProven: boolean;
  /** What the orchestrator recommends against, each by its key. */
  readonly against: readonly string[];
  /** The known limits the principal let stand in answer to an earlier page, each by its key. */
  readonly kept: readonly string[];
}

export type AskedWithARelease =
  | { readonly asks: "approval"; readonly key: string; readonly of: string; readonly again: boolean }
  /** A known limit the orchestrator would rather have fixed first. */
  | { readonly asks: "known-limit"; readonly key: string; readonly cause: string; readonly sentence: string }
  /** `decision`: the review failed, and only a decision that shows what it found releases over it. */
  | { readonly asks: "review"; readonly key: string; readonly question: string; readonly by: "decision" | "waiver"; readonly cause: string | null; readonly sentence: string }
  | {
    readonly asks: "criterion"; readonly key: string; readonly criterion: string; readonly cause: string | null; readonly sentence: string;
    readonly why: "to-be-confirmed" | "refuted" | "test-not-confirmed" | "not-shown" | "word-owed";
  };

const nameOf = ({ reading, cause }: StandingCause): string => causeName(reading, cause);
const isOpen = ({ state, waived }: StandingCause): boolean => !waived && ["to-fix", "undecided", "asked"].includes(state);
/** The gravest, and of two as grave the first. */
const gravest = (causes: readonly StandingCause[]): StandingCause | null => causes.toSorted((a, b) => byBytes(a.cause.severity, b.cause.severity))[0] ?? null;
const toldBy = (one: StandingCause | null): { readonly cause: string | null; readonly sentence: string } => ({ cause: one === null ? null : nameOf(one), sentence: one?.cause.sentence ?? "" });

/** What a question waits on is asked only where no agent's work and no decision that is still to be made answers it. */
function reviewAsked({ question, state, causes }: ReleasedQuestion): readonly AskedWithARelease[] {
  const asked = { asks: "review", key: `review:${question}`, question } as const;
  if (state.is === "covered" || (state.is === "not-covered" && state.owes === "release-check")) return [];
  if (state.is !== "failing") return [{ ...asked, by: "waiver", ...toldBy(null) }];
  if (state.waits === "decision" || state.waits === "ruling") return [];
  return [{ ...asked, by: state.waits === "fix" ? "decision" : "waiver", ...toldBy(gravest(causes.filter(isOpen))) }];
}
function criterionAsked({ criterion, tier, state, isDue, owes, testWaits }: ReleasedCriterion, causes: readonly StandingCause[]): readonly AskedWithARelease[] {
  if (!isDue || state === "waived" || (state === "shown" && owes === "nothing")) return [];
  const asked = { asks: "criterion", key: `criterion:${criterion}`, criterion } as const;
  const behind = gravest(causes.filter((one) => isOpen(one) && one.cause.refutes.includes(criterion)));
  if (state === "refuted" || behind !== null) return [{ ...asked, why: "refuted", ...toldBy(behind) }];
  const why = state === "shown" ? (tier === "human" ? "to-be-confirmed" : "word-owed") : testWaits ? "test-not-confirmed" : "not-shown";
  return [{ ...asked, why, ...toldBy(null) }];
}
function approvalsAsked({ approvals, isProven }: ReleasePage): readonly AskedWithARelease[] {
  const isAsked = ({ approval, holds }: ReleasedApproval): boolean => approval.is !== "standing" || !holds;
  const releaseAgain = isProven && approvals.some((one) => one.approval.of === RELEASE && one.approval.is !== "absent" && isAsked(one));
  const inOrder = [RELEASE, "merge"].flatMap((name) => approvals.filter(({ approval }) => approval.of === name)).concat(approvals.filter(({ approval }) => approval.of !== RELEASE && approval.of !== "merge"));
  return inOrder.filter((one) => {
    const { of, is } = one.approval;
    if (of === RELEASE) return isProven && isAsked(one);
    // A merge that was approved is put again only beside a release that is, and another approval is given once.
    return is === "absent" || (of === "merge" && releaseAgain && isAsked(one));
  }).map(({ approval: { of, is } }) => ({ asks: "approval", key: `approval:${of}`, of, again: is !== "absent" }));
}

export const askedWithARelease = chooses({
  name: "asked-with-a-release",
  decides: "With a release the principal is asked for each thing that nothing else can settle: the approvals, the known limits the orchestrator would rather have fixed and the principal did not let stand before, the reviews that did not pass, and the criteria that were not shown, were refuted or are for them to see. The release itself is asked for only where its version is proven. The weightiest stands first.",
  appliesTo: "tool",
  decide: (page: ReleasePage): readonly AskedWithARelease[] => {
    const causes = page.questions.flatMap((one) => one.causes);
    return [
      ...approvalsAsked(page),
      ...leftUnfixed(causes).filter((one) => page.against.includes(`finding:${nameOf(one)}`) && !page.kept.includes(`finding:${nameOf(one)}`)).map((one) => ({ asks: "known-limit", key: `finding:${nameOf(one)}`, cause: nameOf(one), sentence: one.cause.sentence } as const)),
      ...page.questions.flatMap(reviewAsked),
      ...page.criteria.flatMap((one) => criterionAsked(one, causes)),
    ];
  },
});

// ---- what was put before

/** What the run's record says of its releases, in the order it was recorded. */
type SaidOfReleases = RunEntry["entry"];
/**
 * The known limits the principal let stand, each by its key: what was recommended against in a release that they approved all the same. A
 * later page does not ask about them again.
 */
export function limitsLetStand(entries: readonly SaidOfReleases[]): readonly string[] {
  const kept = new Set<string>();
  let put: readonly string[] = [];
  for (const entry of entries) {
    if (entry.kind === "release-proposed") put = entry.against;
    if (entry.kind === "approval-given" && entry.of === RELEASE && !entry.early) put.forEach((one) => kept.add(one));
  }
  return [...kept];
}
/** The version that was put to the principal when they approved the release last. An approval of a release that bionic did not put to them is of none. */
export const versionApproved = ({ releasesProposed }: Pick<RunState, "releasesProposed">, release: Approval): string | null =>
  release.is === "absent" ? null : releasesProposed.findLast(({ at }) => at <= release.given.at)?.version ?? null;

/** What is wrong with a thing that has no sentence: the principal would be asked about what nobody told them. */
export const releaseSaysWhatGoesWrong = refuses({
  name: "release-says-what-goes-wrong",
  decides: "A release is told of, to the principal or in its entry, only where every known limit, and the cause of every failed review and refuted criterion it asks about, has a sentence that says what a person would see go wrong.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ causes, asked }: { readonly causes: readonly StandingCause[]; readonly asked: readonly AskedWithARelease[] }): { readonly limits: readonly string[]; readonly asked: readonly string[] } | null => {
    const limits = leftUnfixed(causes).filter(({ cause }) => isBlank(cause.sentence)).map(nameOf);
    const others = [...new Set(asked.flatMap((one) => ((one.asks === "review" || one.asks === "criterion") && one.cause !== null && isBlank(one.sentence) ? [one.cause] : [])))];
    return limits.length + others.length === 0 ? null : { limits, asked: others };
  },
});

export const recommendationIsOfTheRelease = refuses({
  name: "recommendation-is-of-the-release",
  decides: "What the orchestrator recommends against is something the release asks about, or a cause, a criterion or a task the run holds.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ against, asked, held }: Pick<ReleasePage, "against"> & { readonly asked: readonly AskedWithARelease[]; /** The keys of what the run holds. */ readonly held: readonly string[] }): { readonly unknown: readonly string[]; readonly asked: readonly string[] } | null => {
    const keys = asked.map(({ key }) => key);
    const unknown = against.filter((one) => !keys.includes(one) && !held.includes(one));
    return unknown.length === 0 ? null : { unknown, asked: keys };
  },
});

export const criterionNamesItsRequirement = refuses({
  name: "criterion-names-its-requirement",
  decides: "A release is put to the principal only where each criterion is of a requirement, by the design's table or by the number in its own name, for what was reached is told them goal by goal.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: (criteria: readonly { readonly criterion: string; readonly requirement: string | null }[]): { readonly criteria: readonly string[] } | null => {
    const unmapped = criteria.filter(({ requirement }) => requirement === null).map(({ criterion }) => criterion);
    return unmapped.length === 0 ? null : { criteria: unmapped };
  },
});

export const releaseRules = [
  releaseOfARun, knownLimitsOfARelease, versionIsThePlans, releaseNamesItsBranches, pushCanBeMadeAsTheAccount, courseOfARelease,
  askedWithARelease, releaseSaysWhatGoesWrong, recommendationIsOfTheRelease, criterionNamesItsRequirement,
] as const;
