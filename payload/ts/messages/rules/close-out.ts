// What the rules of `domain/close-out/` say, and the words in which a release tells of what its run shows.
import type { ToldReview } from "../../domain/close-out/list-of-changes.ts";
import type { PullRequestFacts, ToldSection } from "../../domain/close-out/pull-request.ts";
import type { rules } from "../../domain/close-out/rules.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;
type Worded<Name extends keyof Facts> = (facts: Facts[Name]) => string;

const short = (commit: string): string => commit.slice(0, 12);
const listed = (names: readonly string[]): string => names.join(", ");
const counted = (count: number, one: string, many: string): string => `${count} ${count === 1 ? one : many}`;
/** So many of so many, which is how every count of a release is written. */
const among = (count: number, of: number): string => `${count} of ${of}`;

const NOT_PUBLISHED = "bionic: nothing was pushed and no pull request was opened.";
const NOT_PUT = "bionic: the release was not put to the principal.";
const NOT_WRITTEN = "bionic: nothing was written into the release's entry.";
const NOT_CORRECTED = "bionic: no correction was recorded.";
const NEW_RELEASE = "Put the release to the principal again at the commit the working branch is at now";

const BRANCH_LINES: { readonly [Name in Facts["release-names-its-branches"]["missing"][number]]: string } = {
  "working-branch": "the branch the release is made on, in the line “working-branch:”",
  "integration-branch": "the branch it is merged into, in the line “integration-branch:”",
};

const FOUND: { readonly [Found in Facts["release-check-passed"]["found"]]: string } = {
  "not-run": "no run of it on this commit was seen",
  "failed": "it failed. Mend what it names, commit that, and have the check of the new commit run",
  "not-reported": "what it came to was not reported, as of a run in the background",
  "state-not-read": "git could not say what the folder held while it ran",
  "uncommitted-change": "the folder held a change that was not committed while it ran, or the check left one. Put that right first; a release check changes nothing",
  "other-commit": "the folder stood at another commit when it ended. Put that right first; a release check moves nothing",
  "other-configuration": "it ran under another configuration than the one that is approved now",
  "no-shown-failure": "this session's shell has not yet shown that it reports a failure, so its pass says nothing",
  "failing-command-passed": "this session's shell reported a command that must fail as passed, so its pass says nothing",
};

const PART: { readonly [Part in Facts["part-has-its-entry"]["part"]]: string } = { "reviews": "the reviews", "known-limits": "the known limits" };
const WRITTEN_FOR: { readonly [Part in Facts["part-is-written-for-its-task"]["part"]]: string } = {
  "reviews": "the task that brings the release together", "known-limits": "the task that writes the release's entry or the one that brings the release together",
};
const FOR_TASK: { readonly [Why in Facts["part-is-written-for-its-task"]["why"]]: Worded<"part-is-written-for-its-task"> } = {
  "no-task": ({ task, part }) => `The plan has no task ${task}. Name ${WRITTEN_FOR[part]}`,
  "other-kind": ({ task, kind, part }) => `${task} is of the kind “${kind}”, and ${PART[part]} are written for ${WRITTEN_FOR[part]}. Name that one`,
  "over": ({ task, part }) => `${task} is over, and ${PART[part]} are written before that. What is still owed to the entry is the work of another task`,
};
const NO_WRITING: { readonly [Why in Facts["part-needs-no-writing"]["why"]]: Worded<"part-needs-no-writing"> } = {
  "no-version": () => "the plan names no version, so there is no entry to write it into",
  "no-entry": ({ version }) => `the list of changes has no entry for ${version} on that branch yet. Ask again once it is written`,
  "nothing-to-list": () => "the run has nothing to list there",
  "as-it-is": ({ version }) => `the entry for ${version} holds it as it would be written`,
};
const NO_PLACE: { readonly [Why in Facts["branch-can-take-a-part"]["why"]]: Worded<"branch-can-take-a-part"> } = {
  "no-commit": ({ branch }) => (branch === "" ? "The plan names no working branch, so there is none to commit it on. Name one that is there in the line “working-branch:”" : `The branch ${branch} has no commit. Name a branch that is there, or commit on it first`),
  "several-folders": ({ branch, folders }) => `The branch ${branch} is checked out in more than one folder: ${listed(folders)}. Leave it in one`,
  "uncommitted": ({ branch, folders }) => `The list of changes has a change in ${listed(folders)}, where ${branch} is checked out, that is not committed. Commit it or take it back`,
};

const sectionsSaid = (sections: readonly string[]): string => sections.map((one) => `“## ${one}”`).join(", ");
const PAGE: { readonly [Fault in Facts["pull-request-page-is-whole"]["fault"]]: Worded<"pull-request-page-is-whole"> } = {
  "no-page": ({ file, sections }) => `There is no page ${file} to open the pull request with. Write one: its title after “# ” in the first line, then ${sectionsSaid(sections)}`,
  "other-section": ({ file, of, sections }) => `${file} has sections that the pull request has not: ${sectionsSaid(of)}. What is in them belongs under ${sectionsSaid(sections)}`,
  "filled-section": ({ file, of }) => `${file} has the section ${sectionsSaid(of)}, which is filled from what the run shows. Leave it out`,
  "section-missing": ({ file, of }) => `${file} says nothing under ${sectionsSaid(of)}. Write each`,
  "nothing-written": ({ file, sections }) => `${file} says nothing under any section of the project's template. Write at least one of these: ${sectionsSaid(sections)}`,
};

export const wordings: Wordings<Facts> = {
  "version-is-the-plans": ({ asked, planned, byHand }) =>
    `${NOT_PUBLISHED} ${asked === "" ? "The call names no version" : `The call names ${asked}`}, and the plan ${planned === "" ? "names none" : `names ${planned}`}. ${planned === "" ? "Write the version in the plan's line “release:” first" : `Ask for ${planned}`}${byHand && planned === "" && asked !== "" ? ", or leave the version out to record a pull request that was opened by hand" : ""}.`,
  "release-names-its-branches": ({ missing }) => `${NOT_PUBLISHED} The head of the plan does not name ${missing.map((one) => BRANCH_LINES[one]).join(", nor ")}. Add what is missing, then publish again.`,
  "push-can-be-made-as-the-account": ({ account, address }) =>
    `${NOT_PUBLISHED} The project is to push as the account ${account}, and its remote is pushed to ${address}, where no account can be chosen. Give the remote the code host's https address, or take “host-account:” out of the project's configuration.`,

  "release-says-what-goes-wrong": ({ limits, asked }) => `bionic: nobody was told of this release. ${[
    limits.length === 0 ? "" : `These are left as known limits and no sentence says what a person would see go wrong: ${listed(limits)}.`,
    asked.length === 0 ? "" : `The principal would be asked about these and no sentence says what goes wrong: ${listed(asked)}.`,
  ].filter((one) => one !== "").join(" ")} Give each its sentence, then ask again.`,
  "recommendation-is-of-the-release": ({ unknown, asked }) => `${NOT_PUT} Neither the release nor the run has anything of this name to recommend against: ${listed(unknown)}. ${asked.length === 0 ? "The release asks for nothing." : `The release asks for: ${listed(asked)}.`}`,
  "criterion-names-its-requirement": ({ criteria }) => `${NOT_PUT} These criteria are of no requirement, so nobody could say which goal they show: ${listed(criteria)}. Write the requirement of each into its row of the design's table of tests.`,

  "release-range-holds-commits": ({ into, base, head }) => (base === ""
    ? `bionic: there is no release check to run, because nothing says where this release begins: ${into === "" ? "the plan names no branch the release goes into" : `${into} has no tag before ${short(head)}`}, and the commit the run began from is not known. Tag the last release, or name that commit in the plan's line “base-sha:”.`
    : `bionic: there is no release check to run, because nothing was committed between ${short(base)} and ${short(head)}. Tag the last release, or name its commit in the plan's line “base-sha:”.`),
  "release-check-reads-one-commit": ({ branch, folder, uncommitted }) => (folder === ""
    ? `bionic: the release check was not read, because ${branch === "" ? "the plan names no working branch" : `no folder has the working branch ${branch} checked out`}. Check it out, then ask again.`
    : `bionic: the release check was not read, because ${folder} holds changes that are not committed: ${listed(uncommitted)}. The check would read those too and not the version alone. Commit them or take them back, then have the check run.`),
  "release-changes-its-own-check": ({ base, files }) => `bionic: this version changes files of its own release check since ${short(base)}: ${listed(files)}. Read those changes: a check that was made weaker passes more.`,
  "release-check-passed": ({ commit, command, found }) =>
    `bionic: the release check of ${short(commit)} does not count as passed: ${FOUND[found]}. Run this in a call of its own, exactly as it stands here:\n${command}`,
  "release-check-leaves-its-copy": ({ folder, moved, changed }) =>
    `bionic: the release check does not count, because it ${[moved ? "moved the folder it was read from to another commit" : "", changed.length === 0 ? "" : `changed files there: ${listed(changed)}`].filter((one) => one !== "").join(" and ")} (${folder}). Make the check change nothing, and have it run again.`,

  "part-has-its-entry": ({ part, version, items }) => `${NOT_WRITTEN} ${counted(items, "sentence is", "sentences are")} owed under ${PART[part]}, and the list of changes has no heading “## ${version} …” on that branch. Write the entry first.`,
  "part-needs-no-writing": (facts) => `bionic: ${PART[facts.part]} needed no writing: ${NO_WRITING[facts.why](facts)}.`,
  "part-is-written-for-its-task": (facts) => `${NOT_WRITTEN} ${FOR_TASK[facts.why](facts)}.`,
  "reviews-part-follows-the-approval": ({ task }) => `${NOT_WRITTEN} The release is not approved yet, and the principal may still waive a review as they answer, which the entry would then leave out. Ask for ${task} again once they approved it.`,
  "branch-can-take-a-part": (facts) => `${NOT_WRITTEN} ${NO_PLACE[facts.why](facts)}.`,

  "template-has-its-sections": ({ template, isRead }) => `${NOT_PUBLISHED} The project's template for pull requests, ${template}, ${isRead ? "has no heading “## …”" : "cannot be read"}. Put it right, or take “pr-template:” out of the project's configuration.`,
  "pull-request-page-is-whole": (facts) => `${NOT_PUBLISHED} ${PAGE[facts.fault](facts)}.`,
  "pull-request-has-a-title": ({ file, length, atMost }) => `${NOT_PUBLISHED} ${length === 0 ? `${file} has no title. Write one after “# ” in its first line` : `The title in the first line of ${file} has ${length} characters. Shorten it`}: one idea, in ${atMost} characters at most.`,
  "pull-request-counts-what-the-run-shows": ({ file, counts }) => `${NOT_PUBLISHED} ${file} says ${listed(counts.map((one) => `“${one}”`))}, and nothing the run shows comes to that. Take each count from the facts of the pull request, or leave it out.`,

  "correction-follows-an-approved-release": ({ version, approved, head }) => `${NOT_CORRECTED} ${
    version === "" ? "The plan names no version, so there is none to correct"
    : approved === "" ? `The release of ${version} was not approved at any commit, so there is nothing to correct yet`
    : head === "" ? "The working branch has no commit"
    : `The working branch is at ${short(head)}, which does not come after the approved ${short(approved)}`}. A correction is a change after the commit the principal approved.`,
  "correction-changes-documents-alone": ({ approved, files }) => `${NOT_CORRECTED} These changed since the approved ${short(approved)} and are more than words of the entry: ${listed(files)}. ${NEW_RELEASE}.`,
  "correction-changes-the-entry": ({ version, approved }) => `${NOT_CORRECTED} The list of changes is as it was at the approved ${short(approved)}, so there is nothing to correct and the approval of ${version} stands. Publish it.`,
  "correction-stays-in-its-entry": ({ version, approved, line, side }) =>
    `${NOT_CORRECTED} Line ${line} of the list of changes, as it ${side === "approved" ? `was at the approved ${short(approved)}` : "is now"}, was changed and is not in the entry for ${version}. Take that change back, or go on so: ${NEW_RELEASE.slice(0, 1).toLowerCase()}${NEW_RELEASE.slice(1)}.`,
};

// ---- what a release tells of its run

const RESULTS = { pass: "passed", flag: "passed with remarks", fail: "failed" } as const satisfies Readonly<Record<Extract<ToldReview, { readonly is: "reading" }>["result"], string>>;
const SUBJECTS: Readonly<Record<string, string>> = { "full-test-run": "the full test run", "timed-test-run": "the timed test run" };
const subject = (of: string): string => SUBJECTS[of] ?? `the review of ${of}`;
const nameOfFile = (path: string): string => path.slice(path.lastIndexOf("/") + 1);
const overSaid = ({ of, reason }: Extract<ToldReview, { readonly is: "waiver" }>): string => `Released over ${subject(of)}: ${reason}`;

/** The sentence above each list that bionic writes into the entry of a release. */
export const OPENINGS = {
  "reviews": "Written by bionic from the reviews and the waivers of the run, in the order they were recorded.",
  "known-limits": "Written by bionic from what the reviews found and the release leaves as it is, in the order it was recorded.",
} as const satisfies { readonly [Part in Facts["part-has-its-entry"]["part"]]: string };
/** The lines of the reviews in the entry of a release. */
export const reviewItems = (told: readonly ToldReview[]): readonly string[] => told.map((one) => {
  if (one.is === "reading") return `The review of ${one.question} (${one.scope}) ${RESULTS[one.result]} at ${short(one.commit)}, ${one.at}${one.reviewer === null ? "" : `, by ${one.reviewer}`} (\`${nameOfFile(one.file)}\`)`;
  return one.over ? `${overSaid(one)} (at ${short(one.commit)}, ${one.at})` : `The principal waived ${subject(one.of)} at ${short(one.commit)}, ${one.at}: ${one.reason}`;
});

const fact = (text: string): ToldSection["lines"][number] => ({ is: "fact", text });
const orNone = (lines: readonly string[], none: string): ToldSection["lines"] => (lines.length === 0 ? [{ is: "none", text: none }] : lines.map(fact));
/** What the run shows, as the pull request of its release tells it. */
export function sectionsOfThePullRequest(facts: PullRequestFacts): readonly ToldSection[] {
  const { fullTestRun, landed, tasks, ownTasks, fullTestRuns, criteria, ofThePrincipal, calls } = facts;
  const criteriaSaid = (of: string, { met, of: all, waived }: PullRequestFacts["criteria"]): readonly string[] => (all === 0 ? [] : [`${of}: ${among(met, all)} met, ${waived} waived.`]);
  return [
    {
      heading: "Testing", lines: [
        fullTestRun === null
          ? "No full test run of this version has a result."
          : `The full test run at ${short(fullTestRun.run.commit)}${fullTestRun.landedSince === 0 ? "" : `, with ${counted(fullTestRun.landedSince, "landing", "landings")} since`}: it ${fullTestRun.run.passed ? "passed" : "failed"}.`,
        `Tasks: ${among(landed, tasks)} landed.`,
        ...(ownTasks.length === 0 ? [] : [`Added by the orchestrator itself: ${listed(ownTasks)}.`]),
        `Full test runs in all: ${fullTestRuns}.`,
        ...criteriaSaid("Criteria", criteria), ...criteriaSaid("Criteria for a person to see", ofThePrincipal),
        `Decided by the orchestrator itself: ${calls.length === 0 ? "nothing" : calls.map(({ kind, count }) => `${count} ${kind}`).join(", ")}.`,
      ].map(fact),
    },
    {
      heading: "Review", lines: [
        ...orNone(facts.reviews.map((one) => (one.is === "reading" ? `${one.question}: ${RESULTS[one.result]}${one.reviewer === null ? "" : `, by ${one.reviewer}`}, ${nameOfFile(one.file)}` : `${one.of}: waived by the principal`)), "No review is recorded."),
        ...facts.releasedOver.flatMap((one) => (one.is === "waiver" ? [{ is: "released-over", text: overSaid(one) } as const] : [])),
      ],
    },
    { heading: "Known limits", lines: orNone(facts.knownLimits, "None is left.") },
    { heading: "Decision records", lines: orNone(facts.decisionRecords, "None was written.") },
  ];
}
