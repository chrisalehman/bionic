// What the rules of `domain/landing/` say.
import { short } from "../../core/text/commit.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/landing/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const AGAIN = "then ask for the landing again";
const tasksOfPlan = (tasks: readonly string[]): string => (tasks.length === 0 ? "The plan has no task." : `Its tasks are: ${tasks.join(", ")}.`);

const NOT_AT_WORK: { readonly [Is in Facts["no-landing-of-task-not-at-work"]["is"]]: (task: string) => string } = {
  "pending": (task) => `no agent was started for ${task}, so there is no work of it to land. Start one for it first`,
  "dropped": (task) => `${task} was dropped. Start it again if its work is wanted after all`,
  "landed": (task) => `${task} landed already, and a landed task is over. Have what is still owed done as a task of its own`,
};

const LINES_OF_FIX: { readonly [Name in Facts["fix-names-its-class"]["missing"][number]]: string } = {
  "class": "“class: ” and gives the kind of fault it mends, with how its cases were found",
  "planted": "“planted: ” and gives a case of it the finding did not name, with the test that caught that case",
};

const CUT_TEST: { readonly [Fault in Facts["cut-test-holds-in-the-change"]["fault"]]: (names: string) => string } = {
  "code-stands": (names) => `says it went with ${names}, which is still there after this change. Take that code out too, or name the test that catches the fault now`,
  "code-was-not-there": (names) => `says it went with ${names}, which this change does not take out of the working branch. Name the code that went with it, or the test that catches the fault now`,
  "catching-test-is-missing": (names) => `says that ${names} catches the fault now, and the merged tree has no such test. Name a test that is there`,
};

const FOUND: { readonly [Found in Facts["landing-check-passed"]["found"]]: (commit: string) => string } = {
  "no-run": (commit) => `no run of its landing check on the merged commit ${commit} was seen`,
  "failed": (commit) => `its landing check failed on the merged commit ${commit}. Have what it names mended in the task's own worktree and committed there, and the task said ready again. If the failure is none of the change's, have the check run once more`,
  "another-commit": (commit) => `its landing check was run on another commit, and only a run on the merged commit ${commit} says what the working branch would hold`,
  "another-configuration": (commit) => `its landing check on the merged commit ${commit} ran under another configuration than the one that is approved now`,
  "no-evidence": (commit) => `the run of its landing check on the merged commit ${commit} is evidence of nothing so far. What is missing is said with the run`,
};

const HELD: { readonly [Run in Facts["no-start-while-a-full-test-run-is-due"]["run"]]: (commit: string, landed: number) => string } = {
  "under-way": () => "a test run of the working branch is under way, and it has the machine to itself. Start the agent once it has its result",
  "full": (commit, landed) => `a full test run is due on ${commit}: ${landed} ${landed === 1 ? "commit" : "commits"} landed since the last one. Have it made, and start the agent once it has its result`,
  "first": (commit) => `the timed tests are due on ${commit}. Have them run, and start the agent once they have their result`,
  "again": (commit) => `a time limit was missed on ${commit} and is to be measured once more. Have that done, and start the agent once it has its result`,
};
const DUE: { readonly [Run in Facts["full-test-run-is-told"]["run"]]: string } = {
  "full": "a full test run is due", "first": "the timed tests are due", "again": "the time limits that were missed are to be measured once more",
};

/** What is known of the timed tests of a version, for whoever is told why it waits. */
export const NOT_TIMED: { readonly [Is in Facts["missed-limits-are-there-to-measure"]["is"]]: (facts: Facts["missed-limits-are-there-to-measure"]) => string } = {
  "never": () => "the plan has no full test run made, and so no timed tests either",
  "none": () => "the version on the working branch owes no timed tests",
  "passed": () => "its timed tests passed",
  "first": () => "its timed tests have not run there. They are run alone, once no task is at work",
  "under-way": () => "its timed tests are running. Ask again once they have their result",
  "again": ({ missed, release }) => `it missed these time limits: ${missed.join(", ")}. They are to be measured once more, beside the last release ${short(release)}, once no task is at work`,
  "not-read": () => "what its last run of the timed tests printed has not been read yet. Call test_measure-again, which reads it",
  "not-known": () => "git did not say whether its tests are timed, or which release was the last. Ask again",
  "no-release": ({ missed }) => `it missed these time limits: ${missed.join(", ")}. There is no last release to measure them beside once more, and the principal's direction goes over a failure alone. Have what is too slow mended`,
  "failed": ({ why }) => `its timed tests failed there, and ${why === "" ? "why is not known" : NOT_AGAIN[why]}. Have what they name mended, or the principal releases over the failure`,
};
const NO_RESULT: { readonly [Why in Facts["timed-tests-have-a-result"]["why"]]: (file: string, said: string) => string } = {
  "absent": (file) => `it wrote no file at ${file}`,
  "not-read": (file) => `${file} cannot be read. See that it can`,
  "other-time": (file) => `${file} was not last written while that run went on, so what it holds is not that run's own`,
  "nothing-run": (_file, said) => `nothing was run. The runner said:\n${said}\nSee that this no longer holds`,
  "not-counted": (file, said) => `it ended before it counted its files, so what it did not come to is not known; ${file} holds what it printed${said === "" ? "" : `. The runner said:\n${said}\nSee that this no longer holds`}`,
  "judged-nothing": (file) => `it judged no file, or not every one, as on a busy machine; ${file} says which`,
};
const NOT_AGAIN: { readonly [Why in Exclude<Facts["missed-limits-are-there-to-measure"]["why"], "">]: string } = {
  "measured-again": "a missed time limit is measured again only once, which was done",
  "not-a-limit": "they are not measured again, because what failed is no time limit or a limit was not read",
};

const seconds = (time: number): string => `${time} s`;
function limitStands({ runFailed, isRead, least, bound, isUnder, isPast, releaseLeast, releaseMissed, isSlower }: Facts["missed-time-limit-is-cleared"]): string {
  const took = `it took ${seconds(least)} at its least`;
  return [
    ...(runFailed ? ["the run that measured it failed itself"] : []),
    ...(isRead ? [] : ["it was not read in five whole pairs"]),
    ...(isPast ? [`${took}, ${isUnder ? "not under" : "past"} its limit of ${seconds(bound)}${releaseMissed ? `, and the last release missed it too, at ${seconds(releaseLeast)}` : ""}`] : []),
    ...(isSlower ? [`${took}, more than a tenth over the last release's ${seconds(releaseLeast)}`] : []),
  ].join("; ");
}

function notOnTheBranch(branch: string, named: string, head: string, isKnown: boolean): string {
  if (branch === "") return "the plan names no working branch. Name one in its line “working-branch:”, then ask again";
  if (head === "") return `the working branch ${branch} has no commit in this project. Name a branch that is there in the plan's line “working-branch:”, then ask again`;
  if (!isKnown) return `git could not say whether ${branch} holds ${named}. See that the branch can be read, then ask again`;
  return `${named} is no commit that the working branch ${branch} holds. Name one of its commits, or none for its head, ${short(head)}`;
}

export const wordings: Wordings<Facts> = {
  "landing-waits-its-turn": ({ task, behind }) => `bionic: ${task} waits to land behind ${behind.join(", ")}. It is merged and checked once they have landed or left the landing queue.`,
  "no-withdrawal-of-landed-task": ({ task }) => `bionic: ${task} was not taken out of the landing queue, because it landed already. Its work leaves the working branch only by a new task that takes it back.`,
  "no-withdrawal-of-task-not-queued": ({ task, queue }) => `bionic: ${task} does not wait to land, so nothing was taken out of the landing queue. ${queue.length === 0 ? "No task of this run waits." : `These wait: ${queue.join(", ")}.`}`,

  "landing-names-a-task-of-the-plan": ({ named, tasks }) =>
    `bionic: nothing was put into the landing queue, because ${named === "" ? "the call names no task and was made in no task's worktree" : `the plan has no task ${named}`}. ${tasksOfPlan(tasks)} Name one of them, or make the call in the worktree of the task.`,
  "no-landing-of-task-not-at-work": ({ task, is }) => `bionic: nothing was landed: ${NOT_AT_WORK[is](task)}.`,
  "no-landing-into-another-run": ({ worktree, madeFor, run }) => `bionic: ${worktree} was not landed, because it was made for the run ${madeFor} and this call belongs to the run ${run}. Land it from the session that directs ${madeFor}.`,
  "no-landing-of-integration-task": ({ task }) => `bionic: ${task} was not landed from its worktree, because it brings the work of others together and the run was reviewed: it lands by its record. Remove the worktree and ask for the landing of ${task} by name.`,
  "no-landing-past-the-reviewed-head": ({ task, step }) =>
    `bionic: ${task} was not landed, because the run stands at step ${step}: the working branch was reviewed as it is, and another landing would move it past that. Set the run back to step 7 if this work belongs in the release, ${AGAIN}.`,
  "no-landing-under-unread-instructions": ({ task, instructions }) =>
    `bionic: ${task} was not landed yet, because instructions were given for it that its agent has not seen:\n${instructions.map((one) => `- ${one}`).join("\n")}\nDo what they ask, ${AGAIN}.`,
  "no-landing-with-open-places": ({ task, record, open, unknown }) =>
    `bionic: ${task} was not landed, because its record ${record} lists places that are still open:\n${open.map((one) => `- ${one}`).join("\n")}\n${unknown.length === 0 ? "" : `The run has no instruction ${unknown.join(", ")}. `}Begin each item under “## Open” with “fixed:” once it is fixed, or with “ruled”, the id of the instruction that answers it and a colon, ${AGAIN}.`,
  "fix-names-its-class": ({ task, record, missing }) =>
    `bionic: ${task} was not landed, because it mends what a review found and its record ${record} does not say that the whole class of fault was mended. Add a line that begins with ${missing.map((one) => LINES_OF_FIX[one]).join(", and one that begins with ")}, ${AGAIN}.`,
  "goal-has-its-result": ({ task, goal, record }) => `bionic: ${task} was not landed, because the goal “${goal}” is read from its record ${record}, which gives no result. Write a line “verdict: reached” or “verdict: missed” there, ${AGAIN}.`,
  "no-landing-on-invalid-plan": ({ task, plan, broken }) => `bionic: ${task} was not landed, because the plan ${plan} breaks what a plan is held to: ${broken.join(", ")}. Mend each part that is named, ${AGAIN}.`,

  "branch-to-land-onto-is-there": ({ task, branch }) =>
    `bionic: ${task} was not landed, because ${branch === "" ? "the plan names no working branch" : `the working branch the plan names, ${branch}, has no commit in this project`}. Name a branch that is there in the plan's line “working-branch:”, ${AGAIN}.`,
  "working-branch-has-one-checkout": ({ branch, checkouts }) => (checkouts.length === 0
    ? `bionic: nothing was landed, because git could not tell where the working branch ${branch} is checked out. Mend the project's list of worktrees, ${AGAIN}.`
    : `bionic: nothing was landed, because the working branch ${branch} is checked out in more than one folder: ${checkouts.join(", ")}. Leave it in one, ${AGAIN}.`),
  "no-landing-onto-protected-branch": ({ branch, isKnown }) =>
    `bionic: nothing was landed on ${branch}, because ${isKnown ? "it is a protected branch" : "it is not known whether it is a protected branch"}. Work lands on a working branch of its own, and reaches a protected one by the release.`,
  "no-landing-from-no-branch": ({ worktree }) => `bionic: ${worktree} was not landed, because it has a commit checked out and no branch. Check its branch out again with what was committed since, ${AGAIN}.`,
  "no-landing-of-uncommitted-work": ({ worktree, changed }) => `bionic: ${worktree} was not landed, because it holds changes that are in no commit: ${changed.join(", ")}. Commit what belongs to the task and take out the rest, ${AGAIN}.`,
  "no-landing-of-nothing": ({ branch, onto, isKnown }) => (isKnown
    ? `bionic: nothing was landed, because ${branch} has no commit that ${onto} has not. Commit the work, ${AGAIN}.`
    : `bionic: nothing was landed, because git could not say what ${branch} has that ${onto} has not. See that the branch can be read, ${AGAIN}.`),
  "no-landing-of-unadmitted-commit": ({ task, commits }) =>
    `bionic: ${task} was not landed, because it brings commits that none of bionic's rules was asked about: ${commits.join(", ")}. Take the branch back to before the first of them, keep the files, and commit them again through the shell tool; or the principal lets these commits through.`,
  "no-commit-over-an-unadmitted-one": ({ commits }) =>
    `No commit was made, because the branch holds commits that none of bionic's rules was asked about: ${commits.join(", ")}. Take the branch back to before the first of them, keep the files, and commit them again through the shell tool; or record each by its whole id, with the reason it may stand, as an action done by hand.`,
  "change-is-not-of-what-stands-already": ({ task, stands, reason }) =>
    `bionic: ${task} was not landed, because a second opinion says that what it builds stands in the code already, at ${stands}: ${reason} Use what is there, commit that, ${AGAIN}; or the principal lets the change through.`,
  "objection-is-told-once-it-landed": ({ task, reason }) =>
    `bionic: ${task} landed while a second opinion objects to its change: ${reason} Read it against the code. Where it holds, have it mended as a task of its own.`,
  "cut-test-has-its-line": ({ file, title, record }) =>
    `bionic: this change takes out the test “${title}” of ${file}, and ${record} does not say why. Write a line there, “cut: ${file} § ${title} · fault: what was planted · caught-by: file § title · red: log” or “cut: ${file} § ${title} · gone-with: the code that went”, ${AGAIN}.`,
  "cut-test-holds-in-the-change": ({ file, title, fault, names }) => `bionic: this change takes out the test “${title}” of ${file}, and the line that says why does not hold: it ${CUT_TEST[fault](names)}, ${AGAIN}.`,
  "criterion-keeps-its-test": ({ task, criterion, file, title }) =>
    `bionic: ${task} was not landed, because it takes out the test “${title}” of ${file}, by which the design shows ${criterion}. Put the test back, or have the design name another for ${criterion} or the principal waive it, ${AGAIN}.`,

  "no-landing-check-under-a-halt": ({ task, words, at }) => `bionic: ${task} was not landed, because it needs its landing check and the principal halted the run: “${words}” (${at}). Nothing was run. Only the principal ends the halt; ask them.`,
  "landing-check-passed": ({ task, commit, folder, command, found }) =>
    `bionic: ${task} was not landed, because ${FOUND[found](short(commit))}. The landing check is typed through the shell tool in the foreground, in ${folder}, exactly as it stands here:\n${command}`,
  "release-check-is-taken-from-the-working-branch": ({ branch, named, head, isKnown }) => `bionic: the checks are taken from where they were, because ${notOnTheBranch(branch, named, head, isKnown)}.`,

  "record-task-has-no-worktree": ({ task, worktree }) =>
    `bionic: ${task} was not landed by its record, because ${worktree === "" ? "its files are code" : `it has the worktree ${worktree}`}: it lands by its commits. Ask for the landing in ${worktree === "" ? "a worktree made for it" : "that worktree"}.`,
  "task-names-its-one-record": ({ task, records }) =>
    `bionic: ${task} was not landed, because the plan names ${records.length === 0 ? "no record it leaves" : `more than one record among its files: ${records.join(", ")}`}. Name the one that shows its work as the task's artifact in the plan, ${AGAIN}.`,
  "review-task-covers-the-head": ({ task, head, questions }) =>
    `bionic: ${task} was not landed, because it reviews the working branch as it stands, and at its head ${short(head)} these questions are not answered: ${questions.join(", ")}. Have them read there and record the review, ${AGAIN}.`,
  "review-task-has-its-review": ({ task, record }) => `bionic: ${task} was not landed, because its record ${record} is not recorded as a review. Record the review with that file, ${AGAIN}.`,
  "walk-task-has-its-walk": ({ task, record, isRecorded }) =>
    `bionic: ${task} was not landed, because the walk in ${record} ${isRecorded ? "leaves every criterion of the run as it was: no criterion is shown" : "is not recorded"}. Record a walk that shows one, ${AGAIN}.`,
  "test-task-waits-for-a-full-test-run": ({ task, head }) => `bionic: ${task} was not landed, because no full test run has a result for the head of the working branch, ${short(head)}. Have the full test run made there, ${AGAIN}.`,
  "integration-task-waits-for-the-reviews": ({ task, release, branch, missing }) =>
    `bionic: ${task} was not landed, because the entry of the release ${release} on ${branch} leaves out ${missing} of the run's reviews and waivers, and what is put to merge would go without them. Write them into the entry first, ${AGAIN}.`,

  "landing-merge-is-made": ({ task, branch, head, files, printed }) =>
    `bionic: ${task} was not landed, because its work does not merge with the head of ${branch}, ${short(head)}${files.length === 0 ? `. Git said: ${printed}` : `: both changed ${files.join(", ")}`}. Nothing was changed. Merge ${branch} into the branch of ${task} in its own worktree, settle it there and commit, ${AGAIN}.`,
  "no-move-under-a-test-run": ({ task, branch, folder, running }) =>
    `bionic: ${task} was not landed yet, because ${branch} is checked out in ${folder}, where tests are running: ${running.join(", ")}. Their files would change under them. Once they have ended, ask for the landing again.`,
  "lost-landing-is-decided-again": ({ task, branch, from }) => `bionic: ${task} has not landed, and nothing was changed: ${branch} had moved on from ${short(from)}, the head its landing was checked on. It is merged and checked again on the head as it is now.`,
  "landing-is-recorded-once-the-branch-moved": ({ task, branch, commit, isKnown, printed }) => (isKnown
    ? `bionic: ${task} was not landed: git did not move ${branch} to ${short(commit)}, and ${branch} did not move at all. Git said: ${printed}\nMend what it names, ${AGAIN}.`
    : `bionic: it is not known whether ${task} landed, because git did not say whether ${branch} holds ${short(commit)}. Git said: ${printed}\nNothing was recorded. Once git answers again, the landing is recorded if the branch holds that commit; if not, ask for it again.`),
  "landing-past-the-release-has-its-numbers": ({ task, release, commit, why }) =>
    `bionic: ${task} was not landed, because the entry of the release ${release} gives the landing numbers and they could not be made again for ${short(commit)}: ${why}. Mend that, ${AGAIN}.`,

  "generated-files-are-to-be-made-again": ({ task, branch, folder, files, commands }) =>
    `bionic: ${task} has not landed yet. Its merge with ${branch} stopped only on files that a command makes from others, and is left unfinished in ${folder}. Each file stands here with its command. Type the commands through the shell tool in that folder, each exactly as it stands and once, change nothing else there, ${AGAIN}:\n${files.map((file, index) => `- ${file}: ${commands[index] ?? ""}\n`).join("")}`,
  "merge-changes-only-generated-files": ({ task, folder, others, isKnown }) => (isKnown
    ? `bionic: ${task} was not landed, because its merge in ${folder} stopped on generated files alone and other files were changed there since: ${others.join(", ")}. Take those changes back. If a command that makes a file changes them, merge the working branch into the branch of ${task} in its own worktree, have the files made and commit them there, ${AGAIN}.`
    : `bionic: ${task} was not landed, because git could not say what was changed in ${folder} since its merge stopped there. See that the folder can be read, ${AGAIN}.`),
  "generated-file-is-made-again": ({ task, folder, missing, marked, commands }) => {
    const faults = [...(missing.length === 0 ? [] : [`these files are not there: ${missing.join(", ")}`]), ...(marked.length === 0 ? [] : [`these still hold the marks of a conflict: ${marked.join(", ")}`])];
    return `bionic: ${task} was not landed, because of the generated files its merge stopped on, ${faults.join("; and ")}. Type through the shell tool in ${folder}, exactly as it stands here, ${AGAIN}:\n${commands.join("\n")}`;
  },

  "tests-named-by-hand-passed-in-the-work": ({ task, branch, passedAt, isThere }) =>
    `bionic: ${task} was not landed, because the tests it names as passed are said to have passed at ${passedAt}, which ${isThere ? `the branch ${branch} does not hold, so they say nothing of this work` : "names no commit"}. Name a commit of ${branch}, or leave the tests out, ${AGAIN}.`,

  "copy-at-the-code-host-is-told": ({ branch, here, there, command }) =>
    `bionic: ${branch} stands here at ${short(here)}, and the code host ${there === "" ? "has no such branch" : `has it at ${short(there)}`}. bionic pushes nothing. Bring the copy there level through the shell tool, exactly as it stands here:\n${command}`,
  "no-landing-while-the-code-host-is-behind": ({ task, branch, here, there, isRead }) => `bionic: ${task} was not landed, because ${isRead
    ? `the code host has ${branch} at ${short(there)} and it stands here at ${short(here)}. Bring the copy there level`
    : `the copy of ${branch} at the code host could not be read. See that the code host answers`}, ${AGAIN}; or the principal lets this landing go before the copy.`,

  "full-test-run-is-told": ({ run, commit, command }) => `bionic: ${DUE[run]} on ${short(commit)}. It is typed through the shell tool in the foreground, in a worktree that stands at that commit and holds no change, exactly as it stands here:\n${command}`,
  "no-start-while-a-full-test-run-is-due": ({ run, commit, landed }) => `bionic: no agent was started, because ${HELD[run](short(commit), landed)}.`,
  "full-test-run-waits-for-work-under-way": ({ commit, atWork, ended, isRead }) => {
    const waits = [
      ...(isRead ? [] : ["which agents are at work could not be read"]),
      ...(atWork.length === 0 ? [] : [`these agents are at work: ${atWork.join(", ")}`]),
      ...(ended.length === 0 ? [] : [`the work of these agents, which have ended, has neither landed nor been given up: ${ended.join(", ")}`]),
    ];
    return `bionic: the test run that is due on ${short(commit)} waits, because ${waits.join("; and ")}. Once that is over, ask again.`;
  },
  "no-start-past-the-next-full-test-run": ({ task, count, landed, open }) =>
    `bionic: no agent was started for ${task}, because the plan has a full test run after every ${count} landings, and those places are taken: ${landed} landed since the last one, and these tasks are at work: ${open.length === 0 ? "none" : open.join(", ")}. Start it once a full test run has its result.`,

  "release-waits-for-the-timed-tests": (facts) => `bionic: ${short(facts.commit)} is not released, because ${NOT_TIMED[facts.is](facts)}.`,
  "missed-limits-are-there-to-measure": (facts) => `bionic: no time limit is measured again, because ${facts.commit === "" ? "" : `of ${short(facts.commit)} this is known: `}${NOT_TIMED[facts.is](facts)}.`,
  "timed-tests-have-a-result": ({ commit, command, file, why, said }) =>
    `bionic: what the last run of the timed tests on ${short(commit)} showed is not known, and that is not taken for a pass: ${NO_RESULT[why](file, said)}. Have the same command typed again, once nothing else is at work:\n${command}`,
  "missed-time-limit-is-cleared": (facts) => `bionic: the missed time limit ${facts.limit} stands: ${limitStands(facts)}.`,
};
