// What the rules of `domain/evidence/` say.
import { short } from "../../core/text/commit.ts";
import { isBlank } from "../../core/text/blanks.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/evidence/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const NOTHING = "Nothing was recorded.";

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

// ---- reviews

const RANGE_LINE = "“reviewed: <first>..<last>”";
const REVIEW_HEAD: { readonly [Fault in Facts["review-record-says-what-it-read"]["fault"]]: Worded<"review-record-says-what-it-read"> } = {
  "no-range": () => `does not say which commits were read. Write the line ${RANGE_LINE}`,
  "starts-elsewhere": ({ says, against }) => `has a reading that starts at ${short(says)}, and the one before it ended at ${short(against)}. A later reading starts where the last one ended`,
  "line-twice": ({ of }) => `says “${of}” twice in one reading. Leave the line that is meant`,
  "line-missing": ({ of, against }) => `does not say its ${of}. Write the line “${of}:” with one of ${against}`,
  "unknown-word": ({ of, says, against }) => `says “${of}: ${says}”, which is none of ${against}`,
  "other-question": ({ says, against }) => `answers the question ${says}, and it is given for ${against}. Record it for the question it answers`,
};

const CAUSE_LINE = "“cause: <number> <S1, S2, S3 or S4> <on or off> <the cause>”";
const PART_LINES: Readonly<Record<string, string>> = {
  "finding": "finding: <number> <path:line, or -> <what is seen there>",
  "met-by": "met-by: <number> <who meets it, doing what, and how badly>",
  "by-mistake": "by-mistake: <number> <yes or no>",
  "sentence": "sentence: <number> <what goes wrong for a person>",
  "shown": "shown: <number> <the command that shows it>",
};
const lineOf = (part: string): string => PART_LINES[part] ?? `${part}: <number> <words>`;
const REVIEW_CAUSE: { readonly [Fault in Facts["review-cause-is-told-whole"]["fault"]]: Worded<"review-cause-is-told-whole"> } = {
  "no-count": () => `does not say how many causes it found. Write the line “causes: <how many>”, 0 where it found none, and for each ${CAUSE_LINE}`,
  "count-twice": () => "counts its causes twice. Leave the count that is true",
  "count-is-no-number": ({ says }) => `counts its causes as “${says}”. Write how many there are as a number`,
  "older-line": ({ says }) => `has the line “${says}”, which a review no longer holds. Take it out: a review counts its causes, and what becomes of each is decided afterwards`,
  "no-number": ({ of, says }) => `has a cause “${isBlank(says) ? of : says}” without a number of its own. Write ${CAUSE_LINE}, numbered from 1`,
  "cause-twice": ({ of }) => `has two causes ${of}. Give each a number of its own`,
  "no-severity": ({ of, says, against }) => `rates cause ${of} “${says}”, which is none of ${against}`,
  "no-reach": ({ of, says, against }) => `gives cause ${of} the reach “${says}”, which is none of ${against}: say whether a person who follows what is shipped meets it`,
  "no-title": ({ of }) => `gives cause ${of} no words of its own. Write ${CAUSE_LINE}`,
  "place-of-no-cause": ({ of }) => `says where finding ${isBlank(of) ? "without a number" : of} is seen, and holds no cause of that number. Write ${CAUSE_LINE}`,
  "place-is-rated": ({ of }) => `rates finding ${of} where its place belongs. The rating stands on the line of the cause, ${CAUSE_LINE}`,
  "no-place": ({ of, says }) => `says cause ${of} is seen at “${says}”. Write a path, a colon and a line, or a dash where it is in no file`,
  "nothing-seen": ({ of, says }) => `names the place ${says} for cause ${of} and does not say what is seen there`,
  "part-says-nothing": ({ of, says }) => `has a line “${says}:”${isBlank(of) ? "" : ` for cause ${of}`} that says nothing. Write “${lineOf(says)}”`,
  "neither-yes-nor-no": ({ of, says }) => `answers “${says}” where it is asked whether an agent could do cause ${of} by mistake. Write yes or no`,
  "part-twice": ({ of, says }) => `has the line “${says}:” for cause ${of} twice. Leave the one that is true`,
  "other-count": ({ says, against }) => `says it found ${says} causes and holds ${against}. Write one line for each, and the count they make`,
  "part-of-no-cause": ({ of, says }) => `has a line “${says}:” for cause ${isBlank(of) ? "without a number" : of}, and holds no cause of that number`,
  "part-missing": ({ of, says }) => `does not tell cause ${of} whole. Write “${lineOf(says)}”`,
};

const REVIEW_RESULT: { readonly [Fault in Facts["review-result-follows-from-what-it-found"]["fault"]]: Worded<"review-result-follows-from-what-it-found"> } = {
  "other-result": ({ says, against }) => `says its result is ${says}, and ${against === "flag" ? "it holds a cause" : "it holds no cause"}. Write “result: ${against}”: what becomes of each cause is decided afterwards`,
  "check-says-worse": ({ of, says, against }) => `says its result is ${against}, and its check ${of} says ${says}. Write the result its checks give`,
  "check-fails": ({ of, against }) => `says FAIL for its check ${of}. A review that rates causes flags a check where it found one and passes it where it found none: write ${against}`,
  "no-check-flagged": () => "holds a cause, and none of its checks is flagged. Answer the check that found it with FLAG and the reason",
  "check-flagged-for-nothing": ({ of }) => `flags its check ${of} and holds no cause. Rate the cause it found, or let the check pass`,
};

const REVIEWER: { readonly [Fault in Facts["review-is-of-the-agent-dealt-it"]["fault"]]: Worded<"review-is-of-the-agent-dealt-it"> } = {
  "unknown": ({ reviewer }) => `no agent ${reviewer} was started for this run, as far as its record and the list of agents say. Name the agent the way it was started`,
  "no-reviewer": ({ reviewer, role }) => `${reviewer} was started ${role === "" ? "with no role of bionic's" : `as ${role}`}, which is no reviewer. An auditor or a critic reviews`,
  "other-question": ({ reviewer, question }) => `${reviewer} was not given the question ${question}. Name the reviewer that was`,
  "never-started": ({ reviewer }) => `${reviewer} was asked for and never started, so it has read nothing. Record the review once its agent has run`,
};

const READ_RANGE: { readonly [Fault in Facts["review-reads-the-working-branch"]["fault"]]: Worded<"review-reads-the-working-branch"> } = {
  "end-unknown": ({ commit }) => `read up to ${commit}, which is no commit here. Name the commit it read up to`,
  "end-elsewhere": ({ commit, head }) => `read up to ${short(commit)}, which the working branch (now at ${short(head)}) does not hold. Have that branch reviewed`,
  "start-unknown": ({ commit }) => `starts at ${commit}, which is no commit here. Name the commit it read from`,
  "start-elsewhere": ({ commit }) => `starts at ${short(commit)}, which is not in the history of its last commit. Name the range that was read`,
};

const SINCE = { review: "the last review of it ended at", waiver: "the principal waived it at", start: "the run began from" } as const satisfies Readonly<
  Record<Facts["review-leaves-nothing-unread"]["since"], string>
>;

const NAMED_CAUSE: { readonly [Fault in Facts["cause-is-of-a-recorded-review"]["fault"]]: Worded<"cause-is-of-a-recorded-review"> } = {
  "not-recorded": ({ file }) => `${file} is no review the run has recorded, as it now stands. Record it first`,
  "no-such-cause": ({ file, named, held }) => `${file} holds no cause ${named} (${held.length === 0 ? "it holds none" : `it holds ${held.join(", ")}`})`,
  "later-reading": ({ file, named }) => `${file} holds no cause ${named} in the reading that is recorded, and it has a later one that is not. Record that first`,
  "not-refuted": ({ file, named }) => `${file} does not refute ${named}, or that was answered already, so there is nothing to decide of it`,
  "has-a-cause": ({ file, named, held }) => `${file} refutes ${named} by its cause ${held.join(", ")}. Decide that cause`,
};

const KEPT: { readonly [Fault in Facts["cause-is-the-orchestrators-to-decide"]["fault"]]: Worded<"cause-is-the-orchestrators-to-decide"> } = {
  "asked": ({ of }) => `waits on the decision ${of.join(", ")}, which the principal was asked. Record their ruling, or take the question back first`,
  "decided": ({ of }) => `was decided by the principal (${of.join(", ")}), and their word stands until they give another`,
  "gravest": () => "is of severity S1, and only the principal leaves one of those as it is. Have it fixed, or put it to them",
  "by-mistake": () => "is a harm an agent could do by plain mistake, and only the principal leaves one of those as it is. Have it fixed, or put it to them",
  "refutes": ({ of }) => `says that ${of.join(", ")} is not met, and only the principal releases that. Have it fixed, or put it to them`,
};

const WORDS: { readonly [What in Facts["review-answer-has-its-words"]["what"]]: (of: string) => string } = {
  waiver: (of) => `The review of ${of} is waived only with the reason, which the release tells its readers. Say why`,
  decision: (of) => `What becomes of ${of} is decided only with the reason, which whoever reads the record looks for. Say why`,
  sentence: (of) => `The known limit that ${of} leaves is told in one sentence, which the release prints. Say what goes wrong for a person`,
  diagnosis: (of) => `The diagnosis of ${of} says why the last fixes missed the cause, which the next reviewer is told. Say it`,
};

const NO_LIMIT = {
  "has-its-task": "has its task, which fixes it",
  "the-principal-has-it-fixed": "is to be fixed by the principal's direction",
  "fixed": "is fixed",
} as const satisfies Readonly<Record<Facts["known-limit-is-of-a-cause-left-unfixed"]["fault"], string>>;

const PARTS = { "landing-check": "the check of its landing", "full-test-run": "a full test run", "review": "a later review" } as const satisfies Readonly<
  Record<Facts["principals-decision-on-a-cause-is-asked"]["notMeasured"][number], string>
>;
const DECIDE = { fix: "It is fixed before the release", defer: "It ships as it is, as a known limit", refute: "It is held to be no fault" } as const satisfies Readonly<
  Record<Facts["principals-decision-on-a-cause-is-asked"]["to"], string>
>;
const partsIn = (parts: readonly (keyof typeof PARTS)[]): string => parts.map((part) => PARTS[part]).join(" and ");

const DIAGNOSIS: { readonly [Fault in Facts["diagnosis-answers-a-repeated-failure"]["fault"]]: Worded<"diagnosis-answers-a-repeated-failure"> } = {
  "no-repeated-failure": ({ question }) => `The newest review of ${question} did not fail after an earlier one had. What a first review finds is fixed directly: make the fix tasks of its causes`,
  "waived": ({ question, file }) => `The principal waived ${question} after ${file} failed, so neither a fix nor a diagnosis of it is owed. Go on with the run`,
  "passes-spent": ({ question, file, made, atMost }) =>
    `The passes of ${question} are spent: ${file} failed after ${made} diagnoses, and it has ${atMost}. Put it to the principal, who grants more passes or releases over the failed review`,
  "passes-full": ({ question, file, made }) => `${question} has all its diagnoses already, which are ${made}. Make the fix tasks of ${file}: if the next review fails too, the principal is asked`,
};

const list = (names: readonly string[]): string => names.join(", ");
const NEXT: { readonly [Next in Facts["review-waits-on"]["next"]]: Worded<"review-waits-on"> } = {
  "ask-the-principal": () => "on the principal, for no task and no reading is left that could pass it. Put it to them: they grant more passes, or release over it by a decision",
  "record-the-reading": ({ of }) => `to be recorded: ${list(of)} is written and is not in the record. Record it with the tool for reviews`,
  "decide-the-causes": ({ of }) => `on a decision for ${list(of)}. Say of each whether it is fixed or left as a known limit, and why`,
  "diagnose": () => "on a diagnosis, for it failed again after its fixes. Say why they missed the cause and what the next ones change",
  "make-fix-tasks": ({ of }) => `on the fix tasks of ${list(of)}. Make them from its causes`,
  "wait-for-the-tasks": ({ of }) => `on ${list(of)}, which fixes what it found. Nothing else is to be done for it until that has landed`,
  "wait-for-a-full-test-run": ({ of }) => `on a full test run over ${list(of)}, which has landed. Have the full test run made`,
  "wait-for-a-ruling": ({ of }) => `on the principal's ruling of ${list(of)}. Nothing else is to be done for it until they have given it`,
  "have-it-read-again": ({ of }) => `on a later reading, for everything ${list(of)} found is answered. Start its review task`,
  "have-it-read": () => "on its first reading. Start its review task",
};

const WAITS: { readonly [On in Facts["release-follows-no-failed-review"]["waits"]]: Worded<"release-follows-no-failed-review"> } = {
  "fix": ({ found }) => (found.length === 0 ? "and names no cause that could be fixed. Have it read again, or put it to the principal" : `with this to be fixed: ${found.join("; ")}. Have it fixed and read again, or put it to the principal, who may release over it`),
  "decision": ({ found }) => `and ${list(found)} is not decided. Say of each whether it is fixed or left as a known limit`,
  "ruling": ({ found }) => `and the principal has not ruled on ${list(found)}. Wait for their word`,
  "confirming-reading": () => "and no reading has passed since each of its causes was answered. Have it read again",
};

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
      : `${NOTHING} The working branch ${branch} has no commit in this repository, so there is none that the evidence could be of. Make its first commit, or name a branch that exists in the plan's header.`,
  "evidence-is-of-the-working-branch": ({ file, commit, head }) =>
    `${NOTHING} ${file} was made at ${short(commit)}, which is no commit of the working branch (now at ${short(head)}). Do it again on the working branch and give that record.`,
  "evidence-of-a-task-is-a-file-it-names": ({ file }) =>
    `${NOTHING} No task of the plan names ${file}, as its artifact or among its files, so it shows none of them. Give the file that the task's row names, or have that row name this one.`,
  "evidence-is-of-the-commit-it-is-given-for": ({ file, commit, head }) =>
    commit === ""
      ? `${NOTHING} ${file} does not say at which commit it was made, so it proves nothing of ${short(head)}, where the working branch is. Run it again there and give that run.`
      : `${NOTHING} ${file} was made at ${short(commit)}, and the working branch is at ${short(head)}: it proves nothing of the code as it is now. Run it again there and give that run.`,
  "evidence-is-of-committed-work": ({ file }) =>
    `${NOTHING} ${file} was made over changes that were not committed, so it is evidence of no commit. Commit them, run it again and give that run.`,
  "log-is-of-the-full-test-run": ({ file, commit, ran }) =>
    commit === ""
      ? `${NOTHING} ${file} does not say at which commit it was made, so nothing shows that it is the log of the full test run at ${short(ran)}. Give the log that run wrote, with its line “head=<commit> dirty=<n>”.`
      : `${NOTHING} ${file} is the log of a run at ${short(commit)}, and the full test run was made at ${short(ran)}: what failed in this one it cannot say. Give the log of the run at ${short(ran)}.`,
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

  "review-record-says-what-it-read": (facts) => `${NOTHING} The review ${facts.file} ${REVIEW_HEAD[facts.fault](facts)}.`,
  "structure-review-answers-every-check": ({ file, checks, calls }) =>
    `${NOTHING} The review ${file} leaves ${[checks.length === 0 ? "" : `its checks ${list(checks)}`, calls.length === 0 ? "" : `the calls ${list(calls)}`].filter((one) => one !== "").join(" and ")} without an answer and its reason. A check is answered PASS, FLAG, FAIL or n/a, and a call PASS, FAIL or n/a.`,
  "review-cause-is-told-whole": (facts) => `${NOTHING} The review ${facts.file} ${REVIEW_CAUSE[facts.fault](facts)}.`,
  "review-result-follows-from-what-it-found": (facts) => `${NOTHING} The review ${facts.file} ${REVIEW_RESULT[facts.fault](facts)}.`,
  "refuted-criterion-has-its-cause": ({ file, criteria }) =>
    `${NOTHING} The review ${file} says that ${list(criteria)} is refuted, and none of its causes shows it. Write “refutes: <number> <criterion>” for the cause that does, and rate one where there is none.`,
  "evidence-review-follows-the-walk": ({ walks }) =>
    `${NOTHING} The evidence is reviewed after the walks, and ${list(walks)} has no walk in the record. Record it first, then this review.`,
  "review-is-of-the-agent-dealt-it": (facts) => `${NOTHING} A review is recorded for the reviewer that made it: ${REVIEWER[facts.fault](facts)}.`,
  "review-record-is-its-reviewers-own": ({ file, reviewer, named }) =>
    `${NOTHING} ${reviewer} was not told to write ${file} (${named.length === 0 ? "no file was named to it" : `it was told to write ${list(named)}, and a later reading goes beside that with “-2” or a higher number before “.md”`}). Record it for the reviewer that was.`,
  "review-record-is-one-reviewers": ({ file, other }) => `${NOTHING} ${other}, which is at work, was told to write ${file} too, and a record is one reviewer's. Have each write its own.`,
  "review-reads-the-working-branch": (facts) => `${NOTHING} The review ${facts.file} ${READ_RANGE[facts.fault](facts)}.`,
  "reviews-start-from-a-known-commit": ({ file, question, scope, written }) =>
    `${NOTHING} The plan ${written === "" ? "does not name the commit the run began from" : `says the run began from “${written}”, which is no commit here`}, so nobody can say whether ${file}, ${scope === "whole" ? "which says it read the whole" : `the first review of ${question}`}, starts early enough. Name that commit in the plan's header.`,
  "review-leaves-nothing-unread": ({ file, question, from, to, since, commit }) =>
    `${NOTHING} The review ${file} starts at ${short(from)}, and ${SINCE[since]} ${short(commit)}, so ${question} was not asked of what lies between. Have ${short(commit)}..${short(to)} read.`,
  "whole-review-reads-from-the-start": ({ file, from, base }) =>
    `${NOTHING} The review ${file} says it read the whole and starts at ${short(from)}, after ${short(base)}, where the run began. Have it read from there, or have it say that it read a piece.`,
  "review-goes-on-where-it-ended": ({ file, fault, recorded, from, to }) =>
    fault === "starts-elsewhere"
      ? `${NOTHING} ${file} is recorded up to ${short(recorded)}, and its newest reading starts at ${short(from)}. A later reading goes on from there: ${short(recorded)}..${short(to)}.`
      : `${NOTHING} ${file} is recorded for ${short(to)}, and something was decided of one of its causes since. Have the new reading written to a file of its own.`,
  "question-is-read-in-full-twice": ({ question, file, made, atMost }) =>
    `${NOTHING} With ${file} the question ${question} would have been read in full ${made} times, and it is given ${atMost}. Have only what came since an earlier reading read, from the commit where that one ended, or ask the principal for another pass.`,

  "cause-is-of-a-recorded-review": (facts) => `${NOTHING} A decision names a cause of a recorded review: ${NAMED_CAUSE[facts.fault](facts)}.`,
  "cause-is-the-orchestrators-to-decide": (facts) => `${NOTHING} This is the principal's to decide: ${facts.cause} ${KEPT[facts.fault](facts)}.`,
  "refuted-criterion-is-the-principals-to-give-up": ({ file, criterion }) =>
    `${NOTHING} ${file} refutes ${criterion} and names no cause that could be fixed. Only the principal may say that it ships not met: put that to them, or have the criterion met and reviewed again.`,
  "review-answer-has-its-words": ({ what, of }) => `${NOTHING} ${WORDS[what](of)}.`,
  "linked-task-is-of-the-plan": ({ cause, task }) => `${NOTHING} The plan has no task ${task}, and ${cause} is fixed only by one that it has. Name a task of the plan, or add one.`,
  "landed-fix-is-taken-back-with-a-reason": ({ cause, task, commit }) =>
    `${NOTHING} ${cause} was settled when ${task} landed at ${short(commit)}. If that landing did not fix it, decide the cause again and say why.`,
  "known-limit-is-of-a-cause-left-unfixed": ({ cause, fault }) =>
    `${NOTHING} ${cause} ${NO_LIMIT[fault]}, so no release tells of it as a known limit. Give the sentence with the decision to leave it, if that is made.`,
  "principals-decision-on-a-cause-is-asked": ({ cause, severity, sentence, to, refutes, seconds, notMeasured, owedAlready }) =>
    `Record this as your decision on ${cause}, of severity ${severity} (“${sentence}”)? ${DECIDE[to]}${to !== "fix" && refutes.length > 0 ? `, and ${list(refutes)} is released not met` : ""}. ${seconds === 0 ? "What a fix costs was not measured yet" : `A fix costs ${seconds} seconds of checks at the least${notMeasured.length === 0 ? "" : `, without ${partsIn(notMeasured)}, which was not measured yet`}`}${owedAlready.length === 0 ? "" : `, of which another task owes ${partsIn(owedAlready)} already`}.`,

  "failed-review-is-released-over-by-a-decision": ({ question, file, causes }) =>
    `${NOTHING} The review of ${question} (${file}) failed${causes.length === 0 ? "" : ` and ${list(causes)} is to be fixed`}, and no waiver goes over that. Put it to the principal as a decision that shows what was found: their yes to it releases over the review.`,
  "waiver-says-what-it-lets-go": ({ question, causes }) =>
    `${NOTHING} ${list(causes)} is not decided yet, so nobody can say what a waiver of ${question} would let go. Decide each first: fixed, or left as a known limit.`,
  "diagnosis-answers-a-repeated-failure": (facts) => `${NOTHING} ${DIAGNOSIS[facts.fault](facts)}.`,
  "review-waits-on": (facts) => `The review of ${facts.question} has not passed. It waits ${NEXT[facts.next](facts)}.`,

  "release-holds-nothing-unread": ({ question, after, head }) =>
    after === ""
      ? `The version at ${short(head)} is not ready: no review has asked ${question} of it in full. Have it read, or put it to the principal, who may waive the question.`
      : `The version at ${short(head)} is not ready: no review of ${question} has read ${short(after)}..${short(head)}. Have its reviewer read that range alone and add it to its record.`,
  "release-follows-no-failed-review": (facts) => `The version is not ready: the review of ${facts.question} (${facts.file}) stands failed, ${WAITS[facts.waits](facts)}.`,
  "release-leaves-no-cause-open": ({ question, undecided, asked, toFix }) =>
    `The version is not ready: what the reviews of ${question} found is still open. ${[
      undecided.length === 0 ? "" : `Not decided: ${list(undecided)}; say of each whether it is fixed or left as a known limit.`,
      asked.length === 0 ? "" : `Waiting on the principal's ruling: ${list(asked)}.`,
      toFix.length === 0 ? "" : `To be fixed, with no landed fix: ${list(toFix)}.`,
    ].filter((one) => one !== "").join(" ")}`,
};
