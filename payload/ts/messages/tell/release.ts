// What the tools on releases say, beside what a rule says.
import { short } from "../../core/text/commit.ts";
import { counted } from "../../core/text/count.ts";
import { shellWord } from "../../core/text/shell-word.ts";
import type { EntryPart } from "../../domain/close-out/list-of-changes.ts";
import type { AskedWithARelease } from "../../domain/close-out/release.ts";
import { faultInWords, type FaultOfGit } from "../fault-of-git.ts";
import { type FaultOfHost, hostFaultInWords } from "../fault-of-host.ts";
import { NOT_PUBLISHED, PART } from "../rules/close-out.ts";
import type { Wordings } from "../wording.ts";

/** The kinds of entry these tools add. */
type RecordedByARelease = "evidence-recorded" | "release-proposed" | "open-question-closed" | "release-part-written" | "release-corrected" | "pull-request-recorded";
const RECORDED: { readonly [Kind in RecordedByARelease]: string } = {
  "evidence-recorded": "what the release check came to",
  "release-proposed": "the release that is put to the principal",
  "open-question-closed": "that an earlier question about the release is taken back",
  "release-part-written": "the part of the release's entry",
  "release-corrected": "the correction",
  "pull-request-recorded": "the pull request",
};
export type Facts = {
  readonly "release-git-not-answered": FaultOfGit;
  readonly "release-not-recorded": { readonly kind: RecordedByARelease; readonly why: string };
  readonly "release-has-no-check": {};
  /** The folder it is typed in, and the one it is read from. */
  readonly "release-check-to-run": { readonly folder: string; readonly copy: string };
  /** The tag is empty where the range begins at none. */
  readonly "release-check-counts": { readonly commit: string; readonly base: string; readonly from: "tag" | "run-start" | "named-commit"; readonly tag: string };
  /** What was seen of a check that passed. */
  readonly "release-check-seen": Facts["release-check-counts"] & { readonly isRecorded: boolean };
  readonly "release-check-needs-its-folder": { readonly copy: string };
  readonly "release-facts": { readonly run: string };
  /** One section of them. */
  readonly "release-section": { readonly heading: string; readonly lines: readonly string[] };
  readonly "release-correction-stands": { readonly version: string; readonly approved: string; readonly corrected: string };
  /** `items`: how many lines its list has. With none the part left the entry. */
  readonly "release-part-in-entry": { readonly part: EntryPart; readonly version: string; readonly branch: string; readonly commit: string; readonly items: number };
  /** The questions of the reviews whose newest page is not there, or is not the one that was recorded. */
  readonly "release-reviews-unread": { readonly questions: readonly string[] };
  readonly "release-folder-left": { readonly folder: string };
  readonly "release-known-limits-are-old": {};
  readonly "release-to-be-approved-anew": {};

  /** `isShownAlone`: nothing is put to the principal by the call, whatever stands. The version is empty where the plan names none. */
  readonly "release-page": Put & { readonly is: "asked" | "approved" | "not-asked"; readonly isShownAlone: boolean };
  /** What the principal is asked with it, each by the key that names it. */
  readonly "release-asks-an-approval": Omit<AskedOf<"approval">, "asks">;
  readonly "release-asks-of-a-known-limit": Omit<AskedOf<"known-limit">, "asks">;
  /** The cause and its sentence are empty where no cause of the review stands. */
  readonly "release-asks-over-a-review": Omit<AskedOf<"review">, "asks" | "cause"> & { readonly cause: string };
  /** The cause is empty where no review's finding stands against it. */
  readonly "release-asks-of-a-criterion": Omit<AskedOf<"criterion">, "asks" | "cause"> & { readonly cause: string };
  readonly "release-recommended-against": { readonly keys: readonly string[] };
  readonly "release-question-taken-back": {};
  readonly "release-not-put": { readonly why: string };

  /** A configuration that is there and that nobody can read. */
  readonly "release-configuration-not-read": { readonly file: string };
  /** The page written for the pull request, which is there. */
  readonly "release-page-not-read": { readonly file: string };
  /** A line of the project's configuration that gives a setting no value it can have. */
  readonly "release-setting-not-read": { readonly setting: string; readonly line: number };
  /** The address is empty where there is no such remote. */
  readonly "release-has-no-host": { readonly remote: string; readonly address: string };
  readonly "release-host-not-answered": FaultOfHost & { readonly asked: keyof typeof ASKED };
  readonly "release-not-pushed": FaultOfGit & { readonly branch: string; readonly commit: string };
  readonly "release-not-opened": FaultOfHost & { readonly branch: string; readonly commit: string };
  readonly "release-published": Carried & { readonly version: string; readonly how: "opened" | "opened-as-a-draft" | "carried" };
  readonly "release-request-recorded": Carried;
  readonly "release-entry-lacks-its-reviews": { readonly version: string; readonly branch: string };
};
/** What the principal is asked about: a version, by the commit it is made of. */
type Put = { readonly version: string; readonly commit: string; readonly branch: string; readonly into: string };
type AskedOf<What extends AskedWithARelease["asks"]> = Extract<AskedWithARelease, { readonly asks: What }>;
/** A pull request with what it carries and where to. */
type Carried = { readonly address: string; readonly branch: string; readonly commit: string; readonly into: string };
/** What the host was asked before anything was pushed. */
const ASKED = { "state": "how the recorded pull request stands", "open-request": "whether a pull request is open for the branch", "token": "for what a push as the project's account needs" } as const;

// ---- putting it to the principal

const nameOf = ({ version }: Pick<Put, "version">): string => (version === "" ? "the release, which the plan gives no version," : `the release of ${version}`);
/** The question itself. `isAgain`: they approved it at an earlier commit, and that no longer holds. */
export const releaseQuestion = ({ version, commit, branch, into, isAgain }: Put & { readonly isAgain: boolean }): string =>
  `Do you approve the release${version === "" ? "" : ` of ${version}`}: ${branch} at ${short(commit)}, to be merged into ${into}?${isAgain ? " You approved it at an earlier commit, and what was committed since ended that." : ""}`;
/** The line by which a list names that question. */
export const releaseInAList = ({ version }: Pick<Put, "version">): string => `The principal's approval of the release${version === "" ? "" : ` of ${version}`}`;
export const RELEASE_REPLY_LINE = "Reply **approve release**, or say what to change.";

const PAGE: { readonly [Is in Facts["release-page"]["is"]]: string } = {
  "asked": "It can be approved now.",
  "approved": "The principal approved it, and that holds for this commit: `release publish` takes it out.",
  "not-asked": "Its approval is not asked for yet: what stands against that is told with this.",
};
const WHY_ASKED: { readonly [Why in Facts["release-asks-of-a-criterion"]["why"]]: string } = {
  "to-be-confirmed": "is for the principal to see, and they have not said that they saw it. If they did: `approval record` by its name",
  "refuted": "was refuted by a review",
  "test-not-confirmed": "has a corrected test that no review of the evidence confirmed yet",
  "not-shown": "was not shown for this version",
  "word-owed": "was shown, and no review of the evidence confirmed it",
};
/** What a person would see go wrong, where anything is said of it. */
const goesWrong = (sentence: string): string => (sentence === "" ? "" : ` ${sentence}`);

const BEGINS: { readonly [From in Facts["release-check-counts"]["from"]]: (tag: string) => string } = {
  "tag": (tag) => `the last release, ${tag}`,
  "run-start": () => "the commit this run began from, for no release is tagged before it",
  "named-commit": () => "the commit the principal named for the checks",
};

/** The host refuses the merge where the branch has moved on since. */
const toMerge = ({ address, commit }: Pick<Carried, "address" | "commit">): string => `To merge it, which asks the principal: gh pr merge ${shellWord(address)} --merge --match-head-commit ${commit}`;
const PUBLISHED: { readonly [How in Facts["release-published"]["how"]]: (one: Carried) => string } = {
  "opened": ({ address, into }) => `The pull request ${address} is open against ${into}`,
  "opened-as-a-draft": ({ address, into }) => `The pull request ${address} is open against ${into} as a draft. The host merges none before somebody marks it as ready: gh pr ready ${shellWord(address)}`,
  "carried": ({ address, into }) => `The pull request ${address}, which was open already, carries it against ${into}`,
};

const whatItIsOver = ({ base, from, tag }: Facts["release-check-counts"]): string => `It is over every commit since ${short(base)}, ${BEGINS[from](tag)}.`;

export const wordings: Wordings<Facts> = {
  "release-git-not-answered": (git) => `bionic: nothing was done for the release, because ${faultInWords(git)}.`,
  "release-not-recorded": ({ kind, why }) => `bionic: ${RECORDED[kind]} could not be written into the run's record: ${why}. Mend the cause and make this call again.`,
  "release-has-no-check": () => "bionic: the project has no release check, so none is owed. Name one in the project's configuration as “release-check:” to have every release judged by it.",
  "release-check-to-run": ({ folder, copy }) =>
    `bionic: type it in ${folder} and in the foreground, and leave it time to end. It is read from ${copy}, which stands ready. Then make this call again: that records what it came to.`,
  "release-check-counts": (one) => `bionic: the release check passed for ${short(one.commit)}, and the run's record says so. ${whatItIsOver(one)}`,
  "release-check-seen": ({ isRecorded, ...one }) => `bionic: the release check was seen to pass for ${short(one.commit)}, and the run's record ${isRecorded ? "says so" : "does not say so yet: `release check` writes it there"}. ${whatItIsOver(one)}`,
  "release-check-needs-its-folder": ({ copy }) => `bionic: the folder it is read from, ${copy}, is not there. Call \`release check\` first, which makes it.`,
  "release-facts": ({ run }) => `bionic: this is what ${run} shows, as the pull request of its release tells it.`,
  "release-section": ({ heading, lines }) => [`## ${heading}`, "", ...lines.map((line) => `- ${line}`)].join("\n"),
  "release-page": ({ is, isShownAlone, commit, branch, into, ...one }) =>
    `bionic: this is ${nameOf(one)} as it stands: ${branch} at ${short(commit)}, to be merged into ${into}. ${PAGE[is]}${isShownAlone ? " Nothing was put to the principal and nothing was recorded, for only the page was asked for." : is === "asked" ? " Tell the principal what it brings and what follows here in plain words, with the question at the end." : ""}`,
  "release-asks-an-approval": ({ key, of, again }) => `${key}: the principal's approval of “${of}” is asked too${again ? ", again, for they gave it at an earlier commit" : ""}. On their yes: \`approval record\` by that name.`,
  "release-asks-of-a-known-limit": ({ key, cause, sentence }) =>
    `${key}: you recommend to fix this before the release, and it is left as a known limit:${goesWrong(sentence)} If they want it fixed: \`finding resolve\` for ${cause} as “fix”, by the principal. If they approve the release as it is, it stands and is not asked about again.`,
  "release-asks-over-a-review": ({ key, question, by, sentence }) => `${key}: the review of ${question} did not pass for this version.${goesWrong(sentence)} ${
    by === "decision" ? "Only a decision that shows them what it found releases over it: `decision put`." : "If they let it go: `review waive`."}`,
  "release-asks-of-a-criterion": ({ key, criterion, why, cause, sentence }) =>
    `${key}: ${criterion} ${WHY_ASKED[why]}.${goesWrong(sentence)} If they let it go: ${cause === "" ? "`criterion waive`" : `\`finding resolve\` for ${cause} as “defer”, by the principal`}.`,
  "release-recommended-against": ({ keys }) => `bionic: you recommend against ${keys.join(", ")}. Tell the principal so, and why, beside the question.`,
  "release-question-taken-back": () => "bionic: the question for the approval of the release, which still stood open, is taken back, for the release it was about does not stand so any more. Tell the principal that they need not answer it.",
  "release-not-put": ({ why }) => `bionic: the question for the approval of the release could not be recorded, so do not show it: ${why}. Mend the cause and make this call again.`,
  "release-correction-stands": ({ version, approved, corrected }) =>
    `bionic: the entry for ${version} was corrected up to ${short(corrected)}, and the approval given at ${short(approved)} stands over that. \`release publish\` takes it out with no new approval. Any later change of the entry needs the release approved again.`,
  "release-part-in-entry": ({ part, version, branch, commit, items }) =>
    `bionic: ${items === 0 ? `the entry for ${version} says nothing of ${PART[part]} any more, for there are none` : `the entry for ${version} holds ${PART[part]}, ${counted(items, "line", "lines")}`}. That is ${short(commit)} on ${branch}.`,
  "release-reviews-unread": ({ questions }) =>
    `bionic: nothing was written into the release's entry, because what the newest review of ${questions.join(", ")} found is not known: its page is gone, or was changed after it was recorded. Put the page back as it was, or record the review again.`,
  "release-configuration-not-read": ({ file }) =>
    `bionic: nothing was done and nothing was recorded. ${file} is there and cannot be read, so what the project asks of its release is not known: its checks, the files that are prose, and how it is published. Make the file readable and make this call again.`,
  "release-page-not-read": ({ file }) => `${NOT_PUBLISHED} ${file}, which the pull request is to be opened with, is there and cannot be read. Make it readable and make this call again.`,
  "release-setting-not-read": ({ setting, line }) => `${NOT_PUBLISHED} Line ${line} of the project's configuration gives “${setting}:” a value it cannot have, so what is meant is not known. Write true or false, or take the line out.`,
  "release-has-no-host": ({ remote, address }) =>
    `${NOT_PUBLISHED} ${address === "" ? `The project has no remote ${remote}. Add the one the release is pushed to` : `The address of the remote ${remote}, ${address}, names no repository of a code host, so no pull request could be opened there. Give it that repository's address`}.`,
  "release-host-not-answered": ({ asked, ...host }) => `${NOT_PUBLISHED} The code host was asked ${ASKED[asked]}, and ${hostFaultInWords(host)}. Put that right and make this call again.`,
  "release-not-pushed": ({ branch, commit, ...git }) => `bionic: ${branch} at ${short(commit)} was not pushed and no pull request was recorded, because ${faultInWords(git)}. Put that right and make this call again.`,
  "release-not-opened": ({ branch, commit, ...host }) =>
    `bionic: ${branch} was pushed at ${short(commit)}, and no pull request was opened or recorded, because ${hostFaultInWords(host)}. Put that right and make this call again, or open it by hand and give its address to this call as “pullRequest”.`,
  "release-published": ({ version, how, ...one }) => `bionic: ${version} was pushed: ${one.branch} at ${short(one.commit)}. ${PUBLISHED[how](one)}. ${toMerge(one)}`,
  "release-request-recorded": (one) => `bionic: the run's record names ${one.address} as the pull request that carries ${one.branch} at ${short(one.commit)} against ${one.into}. Nothing was pushed or opened. ${toMerge(one)}`,
  "release-entry-lacks-its-reviews": ({ version, branch }) => `bionic: the entry for ${version} does not name the reviews of this run. If that pull request is not merged yet, write them with \`release write-part\`, push ${branch} and make this call again.`,
  "release-known-limits-are-old": () => "bionic: what was recorded stands, and the entry of the release does not list its known limits anew, for the reason told with this. Once that is put right, write them with `release write-part`.",
  "release-to-be-approved-anew": () => "bionic: the principal approved the release with the known limits as they were, so that approval does not hold any more. Put the release to them again with `release propose`.",
  "release-folder-left": ({ folder }) => `bionic: ${folder}, in which that commit was made, could not be taken away. Nobody needs what is in it.`,
};
