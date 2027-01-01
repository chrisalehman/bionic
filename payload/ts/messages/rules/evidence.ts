// What the rules of `domain/evidence/` say.
import { isBlank } from "../../core/text/blanks.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/evidence/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const NOTHING = "Nothing was recorded.";
const short = (commit: string): string => commit.slice(0, 12);

const ENDED = {
  "failed": "says that it failed. Mend what it names, commit, run it again and give that run",
  "not-told": "does not say how it ended. Give a run that was let finish",
} as const satisfies Readonly<Record<Facts["evidence-says-that-it-passed"]["ended"], string>>;

const AT_THE_START = {
  "not-run": "was not run at",
  "passed": "passes at",
} as const satisfies Readonly<Record<Facts["earlier-failure-failed-at-the-start"]["found"], string>>;

type Worded<Name extends keyof Facts> = (facts: Facts[Name]) => string;

const MEASUREMENT: { readonly [Fault in Facts["measurement-shows-its-criterion"]["fault"]]: Worded<"measurement-shows-its-criterion"> } = {
  "line-twice": ({ says }) => `it has the line “${says}:” twice. Leave the one that is true`,
  "line-missing": ({ says }) => `it has no line “${says}:” that says anything. It has five lines: criterion, head, target, measured and result`,
  "other-criterion": ({ says }) => `it names the criterion ${says}. Give the record of this one`,
  "target-unclear": ({ says }) => `its target “${says}” cannot be compared with a figure. Write “at most”, “at least”, “under” or “over” and one number`,
  "no-approved-target": ({ says }) => `the design, where it says what must be seen (“${says}”), does not state one target. Nothing can be held against it: have the design say one and the principal approve it`,
  "other-target": ({ says, against }) => `its target is “${says}”, and the approved one is “${against}”. Measure against the approved target`,
  "measured-unclear": ({ says, against }) => `what it measured, “${says}”, cannot be compared with its target “${against}”. Write one number in the unit of the target`,
  "other-result": ({ says, against }) => `its result is “${says}”, and its own figures say otherwise (${against}). Write the result the figures give`,
  "target-missed": ({ says, against }) => `it measured ${says}, which misses its target “${against}”. Mend what is measured and measure it again, or put the miss to the principal`,
};

const WALK: { readonly [Fault in Facts["walk-record-has-its-form"]["fault"]]: Worded<"walk-record-has-its-form"> } = {
  "not-read": () => "cannot be read",
  "no-table": () => "has no table of criteria and their results",
  "empty-cell": ({ of }) => (isBlank(of) ? "has a row with no criterion" : `gives ${of} no result`),
  "criterion-twice": ({ of }) => `gives ${of} twice in one table`,
  "no-result": ({ of }) => `says “${of}”, which is none of the four results`,
  "no-row": () => "has a table with no row",
  "no-whole-result": () => "does not give the result of the whole walk",
  "more-results-than-tables": ({ of }) => `gives ${of} results of the whole walk, and it has fewer tables`,
};

const CUT: { readonly [Fault in Facts["cut-test-names-what-takes-its-place"]["fault"]]: string } = {
  "neither-cut-nor-rewrite": "names a test file and does not say whether its test was cut or rewritten",
  "no-fault": "names neither the fault that was planted nor the code the test went with",
  "no-test": "does not name its test by a test file and a title",
  "no-catching-test": "does not name the test that catches the planted fault now, by its file and title",
  "no-log": "names no log in which a test failed on the planted fault",
  "nothing-planted": "does not say what was planted",
  "log-is-no-path": "names its log by something other than one path with no blank in it",
  "code-is-no-path": "names the code the test went with by something other than a path, or a path, a colon and a function",
};

const RUN_OVER = {
  "state-not-read": "git could not say what the worktree held",
  "uncommitted-change": "the worktree held a change that was not committed",
  "other-commit": "the worktree moved to another commit while it ran",
} as const satisfies Readonly<Record<Facts["test-run-is-of-committed-code"]["found"], string>>;

const NAME_THE_COMMAND = "Have the tool for the full test run name the exact command, type it through the shell tool in the foreground";
const HEAD: { readonly [Why in Facts["head-passes-its-full-test-run"]["why"]]: Worded<"head-passes-its-full-test-run"> } = {
  "never-run": ({ head }) => `no full test run has shown anything of this branch. ${NAME_THE_COMMAND} at ${short(head)}, and ask again`,
  "run-elsewhere": ({ head, ran }) => `the last full test run was made at ${short(ran)}, which is no commit of this branch. ${NAME_THE_COMMAND} at ${short(head)}, and ask again`,
  "failed": ({ ran }) => `the full test run at ${short(ran)} failed. Mend what it names, and have the full test run made at a later commit. Or put it to the principal, who may release over it`,
  "changed-since": ({ head, ran, changed }) =>
    `the full test run passed at ${short(ran)}, and ${short(changed)} changed code after it. ${NAME_THE_COMMAND} at ${short(head)}, and ask again`,
  "not-known": ({ head, ran }) => `the full test run passed at ${short(ran)}, and git could not list what was committed from there to ${short(head)}. Ask again, or make the full test run at ${short(head)}`,
};

const testRun = (commit: string): string => (commit === "" ? "This test run" : `This test run at ${short(commit)}`);

export const wordings: Wordings<Facts> = {
  "evidence-file-is-there": ({ file }) => `${NOTHING} There is no file ${file} that can be read, and evidence names one that is there. Write the record first, then give its path.`,
  "evidence-file-is-no-link": ({ file }) =>
    `${NOTHING} ${file} is a link, and what it points at can change after the evidence was recorded. Copy the file itself to that place and give it again.`,
  "evidence-file-stands-in-a-record-folder": ({ file, recordFolders }) =>
    `${NOTHING} ${file} does not stand in the record folder of a run (under ${recordFolders}), where what was shown is kept. Put the file there and give its path.`,
  "release-check-evidence-comes-from-its-run": ({ file }) =>
    `${NOTHING} Whether the release check passed is read from its own run and not from ${file}. Have the release check's tool name the exact command, and run that.`,

  "working-branch-has-a-commit": ({ branch }) =>
    branch === ""
      ? `${NOTHING} The plan names no working branch, so there is no commit that the evidence could be of. Name the branch in the plan's header.`
      : `${NOTHING} The working branch ${branch} has no commit in this repository, so there is none that the evidence could be of. Name a branch that exists in the plan's header.`,
  "evidence-is-of-the-working-branch": ({ file, commit, head }) =>
    `${NOTHING} ${file} was made at ${short(commit)}, which is no commit of the working branch (now at ${short(head)}). Do it again on the working branch and give that record.`,
  "evidence-is-of-the-commit-it-is-given-for": ({ file, commit, head }) =>
    commit === ""
      ? `${NOTHING} ${file} does not say at which commit it was made, so it proves nothing of ${short(head)}, where the working branch is. Run it again there and give that run.`
      : `${NOTHING} ${file} was made at ${short(commit)}, and the working branch is at ${short(head)}: it proves nothing of the code as it is now. Run it again there and give that run.`,
  "evidence-is-of-committed-work": ({ file }) =>
    `${NOTHING} ${file} was made over changes that were not committed, so it is evidence of no commit. Commit them, run it again and give that run.`,
  "evidence-says-that-it-passed": ({ file, ended }) => `${NOTHING} ${file} ${ENDED[ended]}.`,

  "earlier-failure-follows-a-full-test-run": ({ test }) =>
    `${NOTHING} This run has had no full test run, so nothing says that ${test} fails now. Have the full test run done first, then ask again.`,
  "earlier-failure-failed-in-the-full-test-run": ({ test, commit, failed }) =>
    `${NOTHING} ${test} did not fail in the latest full test run, at ${short(commit)} (${failed.length === 0 ? "nothing failed in it" : `what failed in it: ${failed.join(", ")}`}). Only a test that failed there can have failed since before the run began.`,
  "commit-the-run-began-from-is-known": ({ test, written }) =>
    `${NOTHING} The plan ${written === "" ? "does not name the commit the run began from" : `says the run began from “${written}”, which is no commit here`}, so there is nowhere to try whether ${test} failed already. Name that commit in the plan's header.`,
  "earlier-failure-was-there-at-the-start": ({ test, base }) =>
    `${NOTHING} ${test} was not there at ${short(base)}, where the run began, so it fails by this run's own work. Mend it with a task of its own.`,
  "earlier-failure-failed-at-the-start": ({ test, base, found }) =>
    `${NOTHING} ${test} ${AT_THE_START[found]} ${short(base)}, where the run began. ${found === "passed" ? "So this run broke it: mend it with a task of its own." : "Only a run there can show that it failed already: run it there and ask again."}`,

  "criterion-is-of-the-requirements": ({ unknown, criteria }) =>
    `${NOTHING} The run's documents hold no criterion ${unknown.join(", ")}. ${criteria.length === 0 ? "They name none at all: write them in the requirements first." : `Name one as they spell it: ${criteria.join(", ")}.`}`,
  "criterion-stands-refuted-until-answered": ({ criterion, review, commit }) =>
    `${NOTHING} ${criterion} stands refuted by the review ${review}, which read ${short(commit)}, and no evidence answers a review. Mend what it found and have it reviewed again, or put the criterion to the principal.`,
  "reason-is-given": ({ what, criterion }) =>
    `${NOTHING} ${what === "waiver" ? `${criterion} is waived only with the reason, which the release tells its readers` : `The test that ${criterion} names is corrected only with the reason, which the evidence review reads`}. Say why.`,
  "measurement-shows-its-criterion": (facts) => `${NOTHING} The record ${facts.file} does not show ${facts.criterion}: ${MEASUREMENT[facts.fault](facts)}.`,
  "corrected-criterion-names-a-test": ({ criterion, tier }) =>
    `${NOTHING} The design names no test for ${criterion} that could be corrected. ${tier === "human" ? "A person looks at it" : tier === "measured" ? "It is measured" : "It is to be shown as the design says"}: name a criterion that the design gives a test.`,
  "correction-names-a-test": ({ criterion, missing }) =>
    `${NOTHING} The correction of ${criterion} does not say the ${missing} of the test. Name both the file and the title of the test that shows it.`,
  "correction-names-another-test": ({ criterion, file, title }) =>
    `${NOTHING} The design names “${title}” in ${file} for ${criterion} already. Name the test that shows it in its place, if there is one.`,
  "corrected-test-is-at-the-working-head": ({ criterion, file, title, head }) =>
    head === ""
      ? `${NOTHING} The working branch has no commit, so it cannot be seen whether ${file} holds the test “${title}” for ${criterion}. Mend the plan's line for the working branch, then ask again.`
      : `${NOTHING} ${file} holds no test “${title}” at ${short(head)}, where the working branch is, so it cannot show ${criterion}. Name a test that is there.`,

  "walk-record-has-its-form": (facts) =>
    `${NOTHING} The record of the walk ${facts.file} ${WALK[facts.fault](facts)}. It holds a table with one row for each criterion and its result, which is confirmed, refuted, unverifiable or waived, and below it one line with the result of the whole walk.`,
  "walk-keeps-what-it-showed": ({ file, missing }) =>
    `${NOTHING} ${file} leaves out ${missing.join(", ")}, which the walk recorded before showed. A run has one record of its walk, and it only grows: put the rows of those criteria back and give the whole record again.`,

  "cut-test-names-what-takes-its-place": ({ file, line, fault }) =>
    `${NOTHING} Line ${line} of ${file} ${CUT[fault]}. A test that is taken out names the planted fault, the test that catches it now and the log in which that test failed, or the code it went with; one written anew names the planted fault and the log in which it failed.`,
  "test-that-takes-its-place-was-seen-to-fail": ({ file, line, log, title, shows }) =>
    `${NOTHING} Line ${line} of ${file} names the log ${log}, which ${shows === "no-such-file" ? "is not there" : `shows no failure of “${title}”`}. Plant the fault, run “${title}”, keep the log of its failure and name that.`,

  "test-run-ran-to-its-end": ({ commit }) =>
    `${testRun(commit)} is evidence of nothing: the shell tool has not reported that it ended by itself in the foreground. It is still running, or it went on in the background, was cut off or was stopped. Type the same command again in the foreground and let it run to its end.`,
  "test-run-is-of-committed-code": ({ commit, found }) =>
    `${testRun(commit)} is evidence of no commit, because ${RUN_OVER[found]}, and a run counts only where the worktree held no uncommitted change before it and after it, not even an untracked file, and stood at one commit throughout.`,
  "passing-test-run-needs-a-shown-failure": ({ commit, type, shell }) =>
    shell === "not-shown"
      ? `${testRun(commit)} passed and does not count yet, because the shell of this session has not shown that it reports a failure: type \`${type}\` through the shell tool in the foreground, and the run counts with no second one.`
      : `${testRun(commit)} passed and does not count: the shell of this session does not report failures, so no passing run counts in it; type \`${type}\` again once the hook that loses the failure is mended.`,
  "head-passes-its-full-test-run": (facts) => `The version at ${short(facts.head)} is not shown to pass its tests: ${HEAD[facts.why](facts)}.`,
};
