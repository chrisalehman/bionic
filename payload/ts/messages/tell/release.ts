// What the tools on releases say, beside what a rule says.
import { short } from "../../core/text/commit.ts";
import { faultInWords, type FaultOfGit } from "../fault-of-git.ts";
import type { Wordings } from "../wording.ts";

/** The kinds of entry these tools add. */
type RecordedByARelease = "evidence-recorded";
const RECORDED: { readonly [Kind in RecordedByARelease]: string } = {
  "evidence-recorded": "what the release check came to",
};
export type Facts = {
  readonly "release-git-not-answered": FaultOfGit;
  readonly "release-not-recorded": { readonly kind: RecordedByARelease; readonly why: string };
  readonly "release-has-no-check": {};
  /** The folder it is typed in, and the one it is read from. */
  readonly "release-check-to-run": { readonly folder: string; readonly copy: string };
  /** The tag is empty where the range begins at none. */
  readonly "release-check-counts": { readonly commit: string; readonly base: string; readonly from: "tag" | "run-start" | "named-commit"; readonly tag: string };
};

const BEGINS: { readonly [From in Facts["release-check-counts"]["from"]]: (tag: string) => string } = {
  "tag": (tag) => `the last release, ${tag}`,
  "run-start": () => "the commit this run began from, for no release is tagged before it",
  "named-commit": () => "the commit the principal named for the checks",
};

export const wordings: Wordings<Facts> = {
  "release-git-not-answered": (git) => `bionic: nothing was done for the release, because ${faultInWords(git)}.`,
  "release-not-recorded": ({ kind, why }) => `bionic: ${RECORDED[kind]} could not be written into the run's record: ${why}. Mend the cause and make this call again.`,
  "release-has-no-check": () => "bionic: the project has no release check, so none is owed. Name one in the project's configuration as “release-check:” to have every release judged by it.",
  "release-check-to-run": ({ folder, copy }) =>
    `bionic: type it in ${folder} and in the foreground, and leave it time to end. It is read from ${copy}, which stands ready. Then make this call again: that records what it came to.`,
  "release-check-counts": ({ commit, base, from, tag }) => `bionic: the release check passed for ${short(commit)}, and the run's record says so. It is over every commit since ${short(base)}, ${BEGINS[from](tag)}.`,
};
