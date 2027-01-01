// What the rules of `domain/landing/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/landing/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const AGAIN = "then ask for the landing again";
const short = (commit: string): string => commit.slice(0, 12);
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
  "change-is-not-of-what-stands-already": ({ task, stands, reason }) =>
    `bionic: ${task} was not landed, because a second opinion says that what it builds stands in the code already, at ${stands}: ${reason} Use what is there, commit that, ${AGAIN}; or the principal lets the change through.`,
  "cut-test-has-its-line": ({ file, title, record }) =>
    `bionic: this change takes out the test “${title}” of ${file}, and ${record} does not say why. Write a line there, “cut: ${file} § ${title} · fault: what was planted · caught-by: file § title · red: log” or “cut: ${file} § ${title} · gone-with: the code that went”, ${AGAIN}.`,
  "cut-test-holds-in-the-change": ({ file, title, fault, names }) => `bionic: this change takes out the test “${title}” of ${file}, and the line that says why does not hold: it ${CUT_TEST[fault](names)}, ${AGAIN}.`,
  "criterion-keeps-its-test": ({ task, criterion, file, title }) =>
    `bionic: ${task} was not landed, because it takes out the test “${title}” of ${file}, by which the design shows ${criterion}. Put the test back, or have the design name another for ${criterion} or the principal waive it, ${AGAIN}.`,

  "no-landing-check-under-a-halt": ({ task, words, at }) => `bionic: ${task} was not landed, because it needs its landing check and the principal halted the run: “${words}” (${at}). Nothing was run. Only the principal ends the halt; ask them.`,
  "landing-check-passed": ({ task, commit, folder, command, found }) =>
    `bionic: ${task} was not landed, because ${FOUND[found](short(commit))}. The landing check is typed through the shell tool in the foreground, in ${folder}, exactly as it stands here:\n${command}`,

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
};
