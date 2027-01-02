// What the tools on the full test run say, beside what a rule says.
import { short } from "../../core/text/commit.ts";
import { counted } from "../../core/text/count.ts";
import type { HeadState, ShowsNothing } from "../../domain/evidence/test-runs.ts";
import type { TimedResult } from "../../domain/landing/timed-tests.ts";
import type { FullTestRunDue } from "../../domain/landing/types.ts";
import { NOT_TIMED } from "../rules/landing.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "regression-of-closed-run": { readonly run: string };
  /** Why git did not say. Empty where it is the project's configuration that cannot be read. */
  readonly "test-commands-not-known": { readonly run: string; readonly why: string };
  /** A commit that is not known, or that there is none of, is empty. */
  readonly "regression-status": {
    readonly branch: string;
    readonly head: string;
    readonly state: HeadState["is"];
    /** The commit the newest full test run that showed something was made on, or that the principal releases over. */
    readonly at: string;
    /** What failed there, where the run's record names it. */
    readonly failed: readonly string[];
    /** The first commit after it that changes code. */
    readonly changed: string;
    readonly due: "due" | Extract<FullTestRunDue, { readonly due: false }>["why"] | "not-known";
    /** How many landings the plan has between two runs, and how many there were. 0 where it counts none. */
    readonly count: number;
    readonly landed: number;
  };
  /** Why the newest run of those tests is evidence of nothing. */
  readonly "test-run-shows-nothing": { readonly of: "full" | "timed"; readonly why: ShowsNothing };
  readonly "timed-tests-stand": Parameters<(typeof NOT_TIMED)[keyof typeof NOT_TIMED]>[0];
  /** What was read of the timed tests and recorded. `limits`: those that were missed, or that stand. */
  readonly "timed-tests-read": { readonly commit: string; readonly result: TimedResult; readonly limits: readonly string[]; readonly file: string };
  readonly "timed-tests-not-recorded": { readonly commit: string; readonly fault: string };
};

const STATE: { readonly [Is in HeadState["is"]]: (facts: Facts["regression-status"]) => string } = {
  "passed": ({ at }) => `the full test run passed on ${short(at)}, and no code changed since`,
  "released-over": ({ at }) => `the full test run failed on ${short(at)}, and the principal releases over that`,
  "failed": ({ at, failed }) => `the last full test run failed on ${short(at)}${failed.length === 0 ? ". Which tests failed is not recorded" : `: ${failed.join(", ")}`}`,
  "changed-since": ({ at, changed }) => `the last full test run passed on ${short(at)}, and ${short(changed)} changed code since`,
  "not-known": ({ at }) => `the last full test run was made on ${short(at)}, and git did not say what changed since`,
  "run-elsewhere": ({ at }) => `the last full test run was made on ${short(at)}, which this branch does not hold`,
  "never-run": () => "no full test run of it has shown anything yet",
};
const DUE: { readonly [Is in Facts["regression-status"]["due"]]: (facts: Facts["regression-status"]) => string } = {
  "due": () => "A full test run is due",
  "never": () => "None is due, because the plan has none made",
  "under-way": () => "None is due, because one is under way",
  "no-command": () => "None can be made, because the project names no command for it in .bionic/config.yaml",
  "ran-here": () => "None is due, because this commit has its result",
  "no-landing-since": () => "None is due",
  "later": ({ count, landed }) => `None is due yet${count === 0 ? "" : `: the plan has one after every ${counted(count, "landing")}, and ${landed} landed since the last`}`,
  "not-known": () => "Whether one is due is not known, because git did not say what is on the branch",
};
const NOTHING: { readonly [Why in ShowsNothing]: string } = {
  "not-reported": "what it came to was not reported, as of a run in the background. Type it again, in the foreground",
  "state-not-read": "git could not say what the folder held while it ran. Type it again",
  "uncommitted-change": "the folder held a change that was not committed. Type it again in a worktree that holds none",
  "other-commit": "the folder stood at another commit when it ended. Type it again in a worktree that stays where it is",
  "other-configuration": "it ran under another .bionic/config.yaml than the one that is there now. Type it again",
  "no-shown-failure": "the shell of the session it ran in has not shown yet that it reports a failure. Type the command “false” there through the shell tool, and its pass counts",
  "failing-command-passed": "the shell of the session it ran in reported a command that must fail as passed. Have it typed in another session",
};
const READ: { readonly [Result in TimedResult]: (limits: string, count: number) => string } = {
  "passed": () => "they passed",
  "limits-missed": (limits) => `they missed these time limits, and nothing else failed: ${limits}`,
  "other-failure": () => "they failed, and not by time limits alone, or an earlier run there failed and what it missed was not read",
  "cleared": () => "measured again, every limit that was missed is met",
  "not-cleared": (limits, count) => `measured again, ${count === 1 ? "this limit stands" : "these limits stand"}: ${limits}`,
};

export const wordings: Wordings<Facts> = {
  "regression-of-closed-run": ({ run }) => `bionic: the run ${run} is closed, so no full test run of it is due.`,
  "test-commands-not-known": ({ run, why }) => `bionic: which command tests the run ${run} is not known, so none is named: ${why === "" ? "the configuration of the project, .bionic/config.yaml, cannot be read" : why}. See to that, then ask again.`,
  "regression-status": (facts) =>
    `bionic: ${facts.head === "" ? `${facts.branch === "" ? "the plan names no working branch" : `the working branch ${facts.branch} has no commit that could be read`}, and ` : `${facts.branch} is at ${short(facts.head)}. Of it this is known: `}${STATE[facts.state](facts)}. ${DUE[facts.due](facts)}.`,
  "test-run-shows-nothing": ({ of, why }) => `bionic: the newest ${of === "full" ? "full test run" : "run of the timed tests"} counts for nothing, because ${NOTHING[why]}.`,
  "timed-tests-stand": (facts) => `bionic: of the timed tests${facts.commit === "" ? "" : ` on ${short(facts.commit)}`} this is known: ${NOT_TIMED[facts.is](facts)}.`,
  "timed-tests-read": ({ commit, result, limits, file }) => `bionic: the timed tests on ${short(commit)} were read from ${file} and recorded: ${READ[result](limits.join(", "), limits.length)}.`,
  "timed-tests-not-recorded": ({ commit, fault }) => `bionic: what the timed tests on ${short(commit)} showed was read and not recorded: ${fault}. Ask again once that is put right.`,
};
