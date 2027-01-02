// What the rules of `domain/close-out/` say, and the words in which a release tells of what its run shows.
import type { MaskedText } from "../../core/mask.ts";
import { short } from "../../core/text/commit.ts";
import { counted } from "../../core/text/count.ts";
import { isUnder, nameIn } from "../../core/text/paths.ts";
import type { ArchivedFile } from "../../domain/close-out/archive.ts";
import type { Deferral, SectionToHold, WaveRow } from "../../domain/close-out/continuation.ts";
import type { HandoffItem } from "../../domain/close-out/handoff.ts";
import type { HostIssue } from "../../domain/close-out/issues.ts";
import type { ToldReview } from "../../domain/close-out/list-of-changes.ts";
import type { OwnCall, PullRequestFacts, ToldSection } from "../../domain/close-out/pull-request.ts";
import type { rules } from "../../domain/close-out/rules.ts";
import type { Handoff, HandoffHeading } from "../../domain/close-out/types.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;
type Worded<Name extends keyof Facts> = (facts: Facts[Name]) => string;

const listed = (names: readonly string[]): string => names.join(", ");
/** So many of so many, which is how every count of a release is written. */
const among = (count: number, of: number): string => `${count} of ${of}`;

export const NOT_PUBLISHED = "bionic: nothing was pushed and no pull request was opened.";
const NOT_PUT = "bionic: the release was not put to the principal.";
const NOT_WRITTEN = "bionic: nothing was written into the release's entry.";
const NOT_CORRECTED = "bionic: no correction was recorded.";
const NOT_CLOSED_OUT = "bionic: the run was not closed out, and nothing was done.";
const NOT_ARCHIVED = "bionic: the run's files were not archived. Nothing was moved.";
const NOT_COPIED = "bionic: nothing was copied.";
const NOT_RESUMED = "bionic: nothing was bound to this session.";
const AGAIN = "Then close the run out again.";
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

/** What each part of the entry is called in a sentence. */
export const PART: { readonly [Part in Facts["part-has-its-entry"]["part"]]: string } = { "reviews": "the reviews", "known-limits": "the known limits" };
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

/** Each name with what it stands for after it. */
const withWords = (names: readonly string[], words: readonly string[], [before, after]: readonly [string, string]): readonly string[] => names.map((name, at) => `${name}${before}${words[at] ?? ""}${after}`);
const ofTheDeployment: Readonly<Record<string, string>> = { deployed: "what was deployed, and where", verified: "how it was seen to work there", monitored: "how it is watched from now on" };

const NO_MERGE: { readonly [Why in Facts["close-out-follows-the-merge"]["why"]]: Worded<"close-out-follows-the-merge"> } = {
  "no-branch": ({ branch }) => `The branch ${branch} that the plan names as its working branch has no commit. Name the right one in the line “working-branch:”`,
  "not-merged": ({ into, branch, head, request, cause }) => `${into} does not hold ${branch} at ${short(head)}: ${cause}. Close the run out once ${request === "" ? "it" : request} is merged`,
  "closed": ({ request }) => `The pull request ${request} was closed without a merge. Open it again and have it merged, or put the run off with a section “## Wake Note” in the plan that says why`,
  "not-read": ({ branch, into, cause }) => `It could not be seen whether ${branch} is merged into ${into}: ${cause}. Put that right first`,
  "correction-open": ({ tasks }) => `The release is merged, and its correction is still open: ${listed(tasks)}. Have each land and its pull request merged, or drop it`,
};
const NO_TAG: { readonly [Why in Facts["close-out-waits-for-its-tag"]["why"]]: Worded<"close-out-waits-for-its-tag"> } = {
  "not-merged": ({ cause }) => `The release's newest pull request is not merged: ${cause}. Have it merged`,
  "merge-not-read": ({ cause }) => `Whether the release's newest pull request is merged could not be read: ${cause}. Put that right`,
  "not-approved": ({ tag }) => `The tag ${tag} was not set, because the principal has not approved the release. Ask them for it`,
  "other-version-approved": ({ tag, cause }) => `The tag ${tag} was not set, because the principal approved ${cause}. Put the version of the plan to them`,
  "tags-not-read": ({ tag }) => `The tags of the remote could not be read, so it is not known whether ${tag} is there. Put that right`,
  "not-permitted": ({ tag }) => `The tag ${tag} waits for the principal: to push it needs their yes, and no yes of theirs covers it. Run the push of the tag in a call of its own, which asks them`,
  "not-set": ({ tag, cause }) => `git did not set the tag ${tag}: ${cause}. Put that right`,
  "not-pushed": ({ tag, cause }) => `The push of the tag ${tag} failed: ${cause}. It was taken back, so no tag was left. Put that right`,
};
const NO_ROW: { readonly [Why in Facts["wave-can-be-listed"]["why"]]: Worded<"wave-can-be-listed"> } = {
  "version": ({ of }) => `The version ${of} has a “|”, which would part its cell of the epic's table. Write it without one in the line “release:” of the plan`,
  "decision-records": ({ wave, epic }) => `The row of wave ${wave} in ${epic} is to name the decisions the wave recorded, and neither the design nor the plan says which. Name them on the plan's line “adrs:”, or write “none” and why there where none was recorded`,
  "commit": ({ wave, epic, of }) => `The row of wave ${wave} in ${epic} is to name a commit, and the branch ${of} has no commit. Name a branch that is there`,
};
const NO_RESUME: { readonly [Why in Exclude<Facts["handoff-leads-to-a-run"]["why"], "not-read">]: Worded<"handoff-leads-to-a-run"> } = {
  "no-file": ({ file }) => `There is no handoff page ${file}. Have bionic write one in the session that has the run, and name the path it gives`,
  "other-form": ({ file }) => `${file} is no handoff page that bionic 3.0 writes. Have bionic write one. A page of an earlier version is not gone on from`,
  "no-plan": ({ file }) => `${file} is of a run whose plan is not there. Check out the branch that holds the plan, then ask again`,
};
const RESUMES_NOTHING: { readonly [Why in Facts["handoff-resumes-nothing"]["why"]]: Worded<"handoff-resumes-nothing"> } = {
  "no-run": ({ file }) => `${file} is of no run, so nothing was bound. Read it whole, then do what its section Next says`,
  "finished": ({ file, run }) => `${file} is of ${run}, which is delivered. There is nothing to go on with, and nothing was bound`,
  "parked": ({ file, run }) => `${file} is of ${run}, which was put off. Its work is kept on its branch and is not merged, and the section “## Wake Note” of its plan says what it waits for. Nothing was bound`,
};
const NOT_REOPENED: { readonly [Why in Facts["ended-run-is-opened-again"]["why"]]: Worded<"ended-run-is-opened-again"> } = {
  "no-run": () => "This session has no run, so there is nothing to open again. Bind the ended run first",
  "not-closed": ({ run }) => `${run} is open. There is nothing to undo`,
  "released": ({ run }) => `${run} was closed out, and a run that was closed out stays so. What is still to be done is the work of a new run`,
  "another-run-open": ({ run, other }) => `This session directs ${other}, and it directs one run at a time. End or finish that one before you open ${run} again`,
};
const KINDS: Readonly<Record<string, readonly [kind: string, name: string]>> = {
  adr: ["a record of a decision", "adr-<number>-<title>.md"], design: ["a design", "<name>.md, and neither like a record of a decision nor like requirements"], requirement: ["requirements", "<name>.requirements.md"],
};
const NOT_LASTING: { readonly [Why in Facts["document-is-a-lasting-one"]["why"]]: Worded<"document-is-a-lasting-one"> } = {
  "no-file": ({ path }) => `There is no file ${path}. Name the document by its path in the folder of the run's documents`,
  "plan": ({ path }) => `${path} is a plan. A plan is of its run and is not kept beyond it`,
  "not-markdown": ({ path }) => `${path} is no document: its name does not end in “.md”`,
  "of-a-run": ({ path }) => `${path} belongs to one run and is not kept beyond it. Keep the decision, the design or the requirements it rests on`,
  "other-name": ({ path, as }) => `${path} is not named as ${KINDS[as]?.[0] ?? as} is: ${KINDS[as]?.[1] ?? ""}. Name its right kind, or give it the name of its kind`,
  "own-folder": ({ into }) => `The project's configuration keeps lasting documents in ${into}, which is bionic's own folder and is not tracked. Set the line “docs-tracked:” to a folder the project tracks`,
};

export const wordings: Wordings<Facts> = {
  "version-is-the-plans": ({ asked, planned, byHand, approved }) => asked === planned && approved !== "" ? `${NOT_PUBLISHED} The principal approved ${approved}, and the plan ${planned === "" ? "names no version" : `names ${planned}`} now. Put the release to them again.` :
    `${NOT_PUBLISHED} ${asked === "" ? "The call names no version" : `The call names ${asked}`}, and the plan ${planned === "" ? "names none" : `names ${planned}`}. ${planned === "" ? "Write the version in the plan's line “release:” first" : `Ask for ${planned}`}${byHand && planned === "" && asked !== "" ? ", or leave the version out to record a pull request that was opened by hand" : ""}.`,
  "release-names-its-branches": ({ missing, empty }) => ["bionic: nothing was done.",
    ...(missing.length === 0 ? [] : [`The head of the plan does not name ${missing.map((one) => BRANCH_LINES[one]).join(", nor ")}. Add what is missing, then ask again.`]),
    ...(empty === "" ? [] : [`The working branch ${empty} has no commit. Commit the work on it, or name the right branch in the line “working-branch:”.`]),
  ].join(" "),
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

  "one-close-out-at-a-time": ({ count, since, session, isKnownToLive }) =>
    `${NOT_CLOSED_OUT} A close-out of this run is under way: call ${count}, since ${since}, by the session ${session}${isKnownToLive ? "" : ". Whether its process still lives could not be seen, and it is not taken for dead"}. Let it end, then ask again.`,
  "close-out-is-over": ({ how, isParked }) => `bionic: this run ${
    isParked ? "was put off and is closed. Its branch and its worktrees are kept" : how === "finished" ? "is closed out already, and its files are archived" : "was ended before it was finished, and its files are archived. `run reopen` opens it again in the session that ended it"}. Nothing was done.`,
  "close-out-begins-at-the-release-step": ({ step, asked }) => `${NOT_CLOSED_OUT} The run is at step ${step}, and it is closed out at step ${asked}. ${step < asked ? `Take it there first.` : "A run that got so far is delivered already."}`,
  "close-out-waits-for-agents-at-work": ({ tasks, agents, isRead }) => `${NOT_CLOSED_OUT} ${
    isRead ? `Agents still have tasks of the run: ${listed(agents)}, on ${listed(tasks)}. Let each end its work, or stop it.` : "The agents of a session of this run could not be read, so it is not known whether one is still at work. Put that right."} ${AGAIN}`,
  "deployment-is-told-where-one-is-owed": ({ target, why, of }) => `${NOT_CLOSED_OUT} ${
    why === "missing"
      ? `The plan has the release deployed to ${target}. Say with the call ${withWords(of.map((name) => `\`${name}\``), of.map((name) => ofTheDeployment[name] ?? ""), [": ", ""]).join("; ")}.`
      : `The plan names no place the release is deployed to, so nothing is to be said in ${listed(of.map((name) => `\`${name}\``))}. Leave that out, or name the place in the plan's line “deploy_target:”.`}`,
  "close-out-leaves-no-criterion-owed": ({ criteria }) => `${NOT_CLOSED_OUT} These criteria of the last step are not shown: ${listed(criteria)}. Record what shows each, or have the principal waive it. ${AGAIN}`,
  "standing-instruction-has-a-home": ({ instructions, words, isRead }) => `${NOT_CLOSED_OUT} ${
    isRead ? `These instructions would end with the run, and nobody said where they live on: ${listed(withWords(instructions, words, [" (“", "”)"]))}. Give each a place, or withdraw it.` : "The run's instructions could not be read, so it is not known whether one still needs a place. Put that right."} ${AGAIN}`,
  "close-out-follows-the-merge": (facts) => `${NOT_CLOSED_OUT} ${NO_MERGE[facts.why](facts)}.`,
  "close-out-waits-for-its-tag": (facts) => `bionic: the close-out stopped at the tag of the release. ${NO_TAG[facts.why](facts)}. ${AGAIN}`,

  "issue-is-left-to-a-person": ({ issue, owed, cause }) => `bionic: Issue ${issue} ${owed === "close" ? "is still open" : "has no comment"}: ${cause === "" ? "the code host gave no reason" : cause}. ${owed === "close" ? "Close it" : "Comment on it"} by hand once the code host answers.`,

  "continuation-is-written-by-its-task": ({ task, file }) => `bionic: ${task} has ${file} among its files, so that task writes the page on the end of the run and the close-out wrote none of it.`,
  "continuation-names-a-commit": ({ into }) => `bionic: the page on the end of the run was not written. ${into === "" ? "The plan names no branch the release goes into. Name it in the line “integration-branch:”" : `The branch ${into} has no commit to name in it. Name a branch that is there in the line “integration-branch:”`}. ${AGAIN}`,
  "marks-left-in-a-continuation": ({ marks }) => `bionic: the page on the end of the run has ${counted(marks.length, "place", "places")} only a person can fill in: ${marks.join("; ")}.`,
  "wave-can-be-listed": (facts) => `${NOT_CLOSED_OUT} ${NO_ROW[facts.why](facts)}. ${AGAIN}`,

  "archive-goes-where-it-was-approved": ({ approved, now }) => `${NOT_CLOSED_OUT} The plan was approved with the archive ${approved}, and the project's configuration now names ${now}. Set “archive-root:” back, or have the plan approved with the new one.`,
  "archive-overwrites-nothing": ({ files }) => `${NOT_ARCHIVED} The archive has other files at the places of these: ${listed(files)}. Look at both and give one another name. ${AGAIN}`,
  "archive-is-of-this-project": ({ archive, project, began }) => `${NOT_ARCHIVED} ${archive} holds the files of the project ${began}, and this project is ${project}. Name another folder in the line “archive-root:” of the project's configuration. ${AGAIN}`,

  "handoff-names-the-runs-step": ({ named, step }) => `bionic: nothing was written. The summary says step ${named}, and the run is at step ${step}. Leave the step out of the summary: the page names it itself.`,
  "handoff-has-a-place-of-its-own": ({ path, stands }) => `bionic: nothing was written. ${stands === "linked-folder" ? `The folder of ${path} is a link` : `At ${path} stands ${stands === "link" ? "a link" : "a folder"}`}, and a handoff is not written through or over it. Put that right, then ask again.`,
  "handoff-leads-to-a-run": (facts) => `${NOT_RESUMED} ${facts.why === "not-read" ? `Whether the file is a handoff page is not known: ${facts.cause}. Put that right, then ask again` : NO_RESUME[facts.why](facts)}.`,
  "handoff-resumes-nothing": (facts) => `bionic: ${RESUMES_NOTHING[facts.why](facts)}.`,

  "ended-run-is-opened-again": (facts) => `bionic: no run was opened again. ${NOT_REOPENED[facts.why](facts)}.`,
  "document-is-a-lasting-one": (facts) => `${NOT_COPIED} ${NOT_LASTING[facts.why](facts)}.`,
};

// ---- what a release tells of its run

const RESULTS = { pass: "passed", flag: "passed with remarks", fail: "failed" } as const satisfies Readonly<Record<Extract<ToldReview, { readonly is: "reading" }>["result"], string>>;
const SUBJECTS: Readonly<Record<string, string>> = { "full-test-run": "the full test run", "timed-test-run": "the timed test run" };
const subject = (of: string): string => SUBJECTS[of] ?? `the review of ${of}`;
const overSaid = ({ of, reason }: Extract<ToldReview, { readonly is: "waiver" }>): string => `Released over ${subject(of)}: ${reason}`;

/** The sentence above each list that bionic writes into the entry of a release. */
export const OPENINGS = {
  "reviews": "Written by bionic from the reviews and the waivers of the run, in the order they were recorded.",
  "known-limits": "Written by bionic from what the reviews found and the release leaves as it is, in the order it was recorded.",
} as const satisfies { readonly [Part in Facts["part-has-its-entry"]["part"]]: string };
/** The lines of the reviews in the entry of a release. */
export const reviewItems = (told: readonly ToldReview[]): readonly string[] => told.map((one) => {
  if (one.is === "reading") return `The review of ${one.question} (${one.scope}) ${RESULTS[one.result]} at ${short(one.commit)}, ${one.at}${one.reviewer === null ? "" : `, by ${one.reviewer}`} (\`${nameIn(one.file)}\`)`;
  return one.over ? `${overSaid(one)} (at ${short(one.commit)}, ${one.at})` : `The principal waived ${subject(one.of)} at ${short(one.commit)}, ${one.at}: ${one.reason}`;
});

const fact = (text: string): ToldSection["lines"][number] => ({ is: "fact", text });
const orNone = (lines: readonly string[], none: string): ToldSection["lines"] => (lines.length === 0 ? [{ is: "none", text: none }] : lines.map(fact));
const landedSince = (landed: number | null): string => (landed === 0 ? "" : landed === null ? ", and what landed since could not be read" : `, with ${counted(landed, "landing", "landings")} since`);
const OWN_CALL: { readonly [Kind in OwnCall]: readonly [one: string, more: string] } = {
  "decision": ["decision", "decisions"], "ruling": ["ruling for an agent", "rulings for agents"], "diagnosis": ["reason why a review failed again", "reasons why a review failed again"],
};
/** What the run shows, as the pull request of its release tells it. */
export function sectionsOfThePullRequest(facts: PullRequestFacts): readonly ToldSection[] {
  const { fullTestRun, landed, tasks, ownTasks, fullTestRuns, criteria, ofThePrincipal, calls } = facts;
  const criteriaSaid = (of: string, { met, of: all, waived }: PullRequestFacts["criteria"]): readonly string[] => (all === 0 ? [] : [`${of}: ${among(met, all)} met, ${waived} waived.`]);
  return [
    {
      heading: "Testing", lines: [
        fullTestRun === null
          ? "No full test run of this version has a result."
          : `The full test run at ${short(fullTestRun.run.commit)}${landedSince(fullTestRun.landedSince)}: it ${fullTestRun.run.passed ? "passed" : "failed"}.`,
        `Tasks: ${among(landed, tasks)} landed.`,
        ...(ownTasks?.length === 0 ? [] : [`Added by the orchestrator itself: ${ownTasks === null ? "not known, for a plan that was approved is not there any more" : listed(ownTasks)}.`]),
        `Full test runs in all: ${fullTestRuns}.`,
        ...criteriaSaid("Criteria", criteria), ...criteriaSaid("Criteria for a person to see", ofThePrincipal),
        `Decided by the orchestrator itself: ${calls.length === 0 ? "nothing" : calls.map(({ kind, count }) => counted(count, ...OWN_CALL[kind])).join(", ")}.`,
      ].map(fact),
    },
    {
      heading: "Review", lines: [
        ...orNone(facts.reviews.map((one) => (one.is === "reading" ? `${one.question}: ${RESULTS[one.result]}${one.reviewer === null ? "" : `, by ${one.reviewer}`}, ${nameIn(one.file)}` : `${one.of}: waived by the principal`)), "No review is recorded."),
        ...facts.releasedOver.flatMap((one) => (one.is === "waiver" ? [{ is: "released-over", text: overSaid(one) } as const] : [])),
      ],
    },
    { heading: "Known limits", lines: orNone(facts.knownLimits, "None is left.") },
    { heading: "Decision records", lines: orNone(facts.decisionRecords, "None was written.") },
  ];
}

// ---- what a close-out says of the run to others

/** The release and its run, as an issue is told of them. */
const shipped = ({ version, run }: { readonly version: string | null; readonly run: string }): string => (version === null ? run : `${version} (${run})`);
export const commentOnAnIssue = ({ inPart }: HostIssue, release: { readonly version: string | null; readonly run: string }): string => (inPart === null
  ? `Delivered in ${shipped(release)}, closed by its close-out.`
  : `${shipped(release)} answers this issue in part: ${withWords(inPart.requirements, inPart.titles, [" — ", ""]).join("; ")}. The rest stays open.`);

const KEPT: { readonly [Why in NonNullable<ArchivedFile["stays"]>["why"]]: (by: string) => string } = {
  "tracked": () => "git tracks it",
  "outside": () => "it stands outside the folders of a run's documents",
  "not-wanted": () => "the project's configuration has “archive-on-close: false”",
  "epics-own": () => "it is the epic's own",
  "epic-open": (by) => `the epic ${by} is open`,
  "wave-to-come": (by) => `the epic still waits for its wave ${by}`,
  "read-later": () => "later work reads it",
  "named": (by) => `${by} names it, and that run is not known to have ended`,
};
/** What became of each file of a run. Those of its record that went are told in one line, and so are those of an archive nobody wants. */
export function archiveLines(files: readonly ArchivedFile[], { record, archive }: { readonly record: string; readonly archive: string }): readonly string[] {
  const isOfTheRecord = ({ path }: ArchivedFile): boolean => isUnder(record, path);
  const moved = files.filter((file) => isOfTheRecord(file) && file.stays === null);
  const unwanted = files.find((file) => isOfTheRecord(file) && file.stays?.why === "not-wanted");
  return [
    ...files.filter((file) => !isOfTheRecord(file) || (file.stays !== null && file.stays.why !== "not-wanted")).map(({ path, stays, isThere }) =>
      stays !== null ? `kept ${path}: ${KEPT[stays.why](stays.by)}` : `archived ${path} in ${archive}${isThere ? ", which held it already" : ""}`),
    ...(unwanted === undefined ? [] : [`kept the run's own record, ${record}: ${KEPT["not-wanted"]("")}`]),
    ...(moved.length === 0 ? [] : [`archived the run's own record, ${counted(moved.length, "file", "files")} of ${record}, in ${archive}`]),
  ];
}

const NONE = "—";
/** The lines that begin a table of an epic's ended waves. */
export const EPIC_TABLE = ["| wave | version | plan | spec / requirements | ADRs | shipped |", "|---|---|---|---|---|---|"] as const;
export const epicRow = ({ wave, version, plan, design, records, isParked, day, branch, commit }: WaveRow): string =>
  `| ${wave} | ${version ?? NONE} | \`${plan}\` | \`${design}\`, \`.requirements.md\` | ${records.length === 0 ? NONE : listed(records)} | ${isParked ? "parked " : ""}${day}, ${branch} @ ${short(commit)} |`;

// ---- the page on the end of a run

const onOneLine = (words: string): string => words.replace(/\s+/g, " ").trim();
const quoted = (words: string): string => `"${onOneLine(words).replaceAll("\"", "'")}"`;
/** A deferral in the form the next run finds it by: the word, then the name of its cause. */
export const deferralLine = (one: Deferral): string => {
  if (one.is === "inherited") return one.text;
  if (one.is === "instruction") return `instruction ${one.instruction} — ${onOneLine(one.words)} → ${one.home}`;
  return `deferred: ${one.cause} ${one.severity} ${one.reach} ${quoted(one.title)} stated=${quoted(one.sentence.trim() === "" ? "-" : one.sentence)} from=${one.from}`;
};

/** What the page on the end of a run is written from, where there is none yet. */
export interface EndOfARun {
  readonly run: string;
  readonly version: string | null;
  /** When it ended, as the machine's own zone has it. */
  readonly when: string;
  readonly branch: string;
  /** Null where the branch is not there. */
  readonly head: string | null;
  readonly into: string;
  readonly commit: string;
  /** Why the principal put the run off. Null for one that was delivered. */
  readonly parked: string | null;
  /** What the run shows, as its pull request tells it. */
  readonly told: readonly ToldSection[];
  readonly sections: readonly SectionToHold[];
}
const fill = (what: string): string => `<fill: ${what}>`;
const bulleted = (lines: readonly string[]): readonly string[] => (lines.length === 0 ? ["- none."] : lines.map((line) => `- ${line}`));
const section = (heading: string, lines: readonly string[]): readonly string[] => ["", `## ${heading}`, "", ...lines];
/** The three first sections are a person's, and each of their places is a mark until somebody fills it. */
export const continuationPage = ({ run, version, when, branch, head, into, commit, parked, told, sections }: EndOfARun): string => [
  `# The end of ${shipped({ version, run })}`, "",
  parked === null
    ? `Closed ${when}. ${into} is at ${short(commit)} and holds ${branch}.`
    : `Put off ${when}, on ${branch}${head === null ? "" : ` at ${short(head)}`}. It was not merged into ${into}, which is at ${short(commit)}: ${onOneLine(parked)}`,
  ...section("To be decided, one at a time", [`1. ${fill("the first decision, or “none”")}`]),
  ...section("Decided at the close", [`- ${fill("what was ruled, or “none”")}`]),
  ...section("The next run", [fill("what it takes up, and the page of its idea")]),
  ...told.filter(({ heading }) => heading !== "Known limits").flatMap(({ heading, lines }) => section(heading, bulleted(lines.map(({ text }) => text)))),
  ...sections.flatMap(({ heading, lines }) => section(heading, lines.length === 0 ? ["None."] : lines)),
  ...section("How to go on", [parked === null ? "There is nothing to go on with: the run is delivered." : `Go on from ${branch}. The branch and the worktrees of the run are kept, and the section “## Wake Note” of its plan says what it waits for.`]),
  "",
].join("\n");

// ---- the handoff

const HEADINGS: { readonly [Heading in HandoffHeading]: string } = {
  "summary": "Summary", "goal": "Goal", "state": "State", "findings": "Findings", "decisions": "Decisions", "ruled-out": "Ruled out", "open": "Open",
  "suggested-skills": "Suggested skills", "next": "Next", "resume": "Resume",
};
/** In the order they stand on the page. How to go on comes last, and its line is the page's last. */
const TOLD = ["summary", "goal", "state", "findings", "decisions", "ruled-out", "open", "suggested-skills", "next"] as const satisfies readonly HandoffHeading[];
const itemSaid = (item: HandoffItem): string => (item.is === "said" ? item.text : `(a copied block of ${counted(item.lines, "line", "lines")} was left out: name its file by its path)`);
/** What a session wrote under a heading, as it stands on the page. What comes next is numbered, for the next session is told to begin with the first. */
export const handoffItems = (heading: HandoffHeading, items: readonly { readonly item: HandoffItem; /** Whether a finding names what it was read in. */ readonly isSourced: boolean }[]): string =>
  items.map(({ item, isSourced }, at) => `${heading === "next" ? `${at + 1}.` : "-"} ${itemSaid(item)}${heading === "findings" && !isSourced ? " — unverified" : ""}`).join("\n");
const SUMMARY = [["doing", "Doing"], ["learned", "Learned"], ["open", "Open"], ["first", "First"]] as const;
export const handoffSummary = (said: { readonly [Line in (typeof SUMMARY)[number][0]]: string | null }, step: number | null): string => [
  ...SUMMARY.map(([line, name]) => `- ${name}: ${said[line] ?? "(not given)"}`),
  ...(step === null ? [] : [`- Step: ${step}`]),
].join("\n");

/** `path` is the page's own. `written` is when it was written, as the machine's own zone has it: a person reads that, and the moment beside it is the record's. */
export function handoffPage({ at, run, purpose, sections }: Handoff, { project, path, written }: { readonly project: string; readonly path: string; readonly written: string }): string {
  const own = new Map<HandoffHeading, MaskedText>(sections.map(({ heading, text }) => [heading, text]));
  return [
    `Handoff · ${project} · ${written} · ${run ?? "no run"}${purpose === "" ? "" : ` · for ${purpose}`}`, `Written at ${at}.`, "",
    ...TOLD.flatMap((heading) => [HEADINGS[heading], own.get(heading) ?? "- none.", ""]),
    HEADINGS.resume, run === null ? `Read ${path} whole, then do Next 1.` : `/bionic:canonical-sdlc ${path}`, "",
  ].join("\n");
}
