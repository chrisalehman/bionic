// What the tools on releases say, beside what a rule says.
import { short } from "../../core/text/commit.ts";
import { counted } from "../../core/text/count.ts";
import { shellWord } from "../../core/text/shell-word.ts";
import type { EntryPart } from "../../domain/close-out/list-of-changes.ts";
import { faultInWords, type FaultOfGit } from "../fault-of-git.ts";
import { type FaultOfHost, hostFaultInWords } from "../fault-of-host.ts";
import { NOT_PUBLISHED, PART } from "../rules/close-out.ts";
import type { Wordings } from "../wording.ts";

/** The kinds of entry these tools add. */
type RecordedByARelease = "evidence-recorded" | "release-part-written" | "release-corrected" | "pull-request-recorded";
const RECORDED: { readonly [Kind in RecordedByARelease]: string } = {
  "evidence-recorded": "what the release check came to",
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
/** A pull request with what it carries and where to. */
type Carried = { readonly address: string; readonly branch: string; readonly commit: string; readonly into: string };
/** What the host was asked before anything was pushed. */
const ASKED = { "state": "how the recorded pull request stands", "open-request": "whether a pull request is open for the branch", "token": "for what a push as the project's account needs" } as const;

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
  "release-correction-stands": ({ version, approved, corrected }) =>
    `bionic: the entry for ${version} was corrected up to ${short(corrected)}, and the approval given at ${short(approved)} stands over that. \`release publish\` takes it out with no new approval. Any later change of the entry needs the release approved again.`,
  "release-part-in-entry": ({ part, version, branch, commit, items }) =>
    `bionic: ${items === 0 ? `the entry for ${version} says nothing of ${PART[part]} any more, for there are none` : `the entry for ${version} holds ${PART[part]}, ${counted(items, "line", "lines")}`}. That is ${short(commit)} on ${branch}.`,
  "release-reviews-unread": ({ questions }) =>
    `bionic: nothing was written into the release's entry, because what the newest review of ${questions.join(", ")} found is not known: its page is gone, or was changed after it was recorded. Put the page back as it was, or record the review again.`,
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
  "release-folder-left": ({ folder }) => `bionic: ${folder}, in which that commit was made, could not be taken away. Nobody needs what is in it.`,
};
