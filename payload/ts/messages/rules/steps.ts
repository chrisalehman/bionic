// What the rules of `domain/steps/` say.
import { isBlank } from "../../core/text/blanks.ts";
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/steps/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const NOTHING = "Nothing was recorded.";
const listed = (names: readonly string[]): string => names.join(", ");
const short = (commit: string): string => commit.slice(0, 12);
/** A step is taken, or a commit is made in it: the same conditions are asked of both. */
const atStep = (step: number): string => `Step ${step} is not taken and no commit is made in it`;
const faultsOf = (count: number): string => (count === 1 ? "one fault" : `${count} faults`);
/** The sentences that say something, as one text. */
const said = (...sentences: readonly string[]): string => sentences.filter((one) => one !== "").join(" ");
const ifAny = (names: readonly string[], sentence: (names: string) => string): string => (names.length === 0 ? "" : sentence(listed(names)));

/** What a person calls what an approval is of. Any other has the name the plan gives it. */
const CALLED: Readonly<Record<string, string>> = { step0: "the configuration", step1: "the requirements", step2: "the design", plan: "the plan", release: "the release" };
const called = (of: string): string => CALLED[of] ?? of;
const ASKED: Readonly<Record<string, string>> = { ...CALLED, step0: "this configuration", step1: "these requirements", step2: "this design", plan: "this plan", release: "this release" };
const approvalsHeld = (standing: readonly string[]): string => (standing.length === 0 ? "The run holds none." : `It holds these: ${listed(standing)}.`);

type Worded<Name extends keyof Facts> = (facts: Facts[Name]) => string;

const TEST_RUN: { readonly [Why in Facts["step-has-its-full-test-run"]["why"]]: Worded<"step-has-its-full-test-run"> } = {
  "never-run": () => "No full test run was made in this run. Run the project's whole test command on the working branch and record it",
  "run-elsewhere": ({ ran }) => `The newest full test run was made at ${short(ran)}, which is not in the working branch. Run the whole test command on that branch`,
  "failed": ({ ran }) => `The full test run at ${short(ran)} failed. Mend what it names and run it again, or put it to the principal, who may release over it`,
  "changed-since": ({ ran }) => `The last full test run was at ${short(ran)}, and code was changed since. Run it again on the working branch`,
  "not-known": ({ ran }) => `The last full test run was at ${short(ran)}, and git could not say what was changed since. Run it again on the working branch`,
};

const ENVIRONMENTS: { readonly [Why in Facts["environments-were-tried"]["why"]]: (names: string) => string } = {
  "no-way": (names) => `The plan says that ${names} was not tried and does not say how it will be. Write it after “cure:” in its brackets`,
  "none-named": (names) => `The newest walk does not say in which environment it was made. The plan names ${names}. Walk there and record the walk with its environments`,
  "left-out": (names) => `The newest walk leaves out ${names}, which the plan names. Walk there too, or say in the plan that it was not tried and how it will be`,
  "stated-as-untried": (names) => `The newest walk says it was made in ${names}, and the plan says that this was not tried. Take it out of one of the two`,
  "not-stated": (names) => `The newest walk says it was made in ${names}, which the plan does not name. Name it in the plan, or take it out of the walk`,
};

const WALK: { readonly [Why in Facts["shown-criteria-rest-on-a-walk"]["why"]]: (file: string) => string } = {
  "no-walk": () => "Criteria were shown and no walk is recorded. Walk through the real program and record the walk. Only a plan that says “walk: exempt” owes none",
  "empty": (file) => `The record of the newest walk, ${file}, is empty. Write into it what was done and seen`,
  "absent": (file) => `The record of the newest walk, ${file}, is no longer there. Put it back, or walk again and record that`,
};

const RELEASED: { readonly [Why in Facts["version-is-approved-for-release"]["why"]]: Worded<"version-is-approved-for-release"> } = {
  "absent": ({ head }) => `The principal did not approve the release of ${short(head)}. Put it to them, and take the step once they approve it`,
  "no-commit": ({ head }) => `The approval of the release names no commit, so it is not known to be of ${short(head)}. Put the release to the principal again`,
  "changed-since": ({ head, approved }) => `The principal approved ${short(approved)}, and the working branch is now at ${short(head)}, with a change to code or to a document of the release between them. Put the release to them again`,
  "elsewhere": ({ head, approved }) => `The principal approved ${short(approved)}, which is not in the working branch, now at ${short(head)}. Put the release to them again`,
  "not-read": ({ head, approved }) => `The principal approved ${short(approved)}, and git could not say what came between it and ${short(head)}. Nothing is taken for a small change: try again`,
};

const HELD: { readonly [Why in Facts["release-is-put-once-only-the-principal-holds-it"]["why"]]: (of: string) => string } = {
  "reviewer-at-work": (of) => `${of} is still reviewing. Wait for the review and record it`,
  "review-not-recorded": (of) => `The review of what landed since is not recorded: ${of}. Have it made and record it`,
  "question-not-read": (of) => `These questions of the reviews were not read up to this version, or that could not be told: ${of}. Have each read and record the review`,
  "work-can-pass-a-review": (of) => `The review of ${of} failed, and work that is under way or owed can still pass it. Finish that first`,
  "step-asks-for-more": (of) => `A step before the close asks for what the principal's yes does not give: ${of}. Settle each of these first`,
};

const GROWTH: { readonly [Lack in Facts["loaded-text-grows-by-approval"]["lacks"][number]]: (task: string) => string } = {
  "task": () => "the commit is made in no task's worktree",
  "open-task": (task) => `its task ${task} is over`,
  "wait": (task) => `its task ${task} does not wait for that approval`,
  "approval": () => "the principal did not give that approval",
};

const CHECKED = { "failed": "failed for this version", "behind": "passed for an earlier version and not for this one", "not-run": "was not run" } as const;
const MERGED = {
  "not-landed": "the task that merges the release has not landed. Merge the release first",
  "not-seen": "the branch it goes to does not show the merge as it was last fetched. Fetch that branch, and merge the release if it is not there",
  "not-known": "whether the branch it goes to holds the merge could not be read. Try again",
} as const;
const RECORDS = {
  "not-said": () => "The plan does not say where the records of its decisions are. Name them on its line “adrs:”, or write “none” there and why",
  "no-reason": () => "The plan says on its line “adrs:” that no decision was recorded, and gives no reason. Write why after “none”",
  "absent": (records: string) => `The plan names records of decisions that are not there: ${records}. Write them, or take them off the line “adrs:”`,
} as const;

export const wordings: Wordings<Facts> = {
  "approval-is-asked": ({ of, amends, documents }) =>
    said(`Do you approve ${amends ? `this change to ${called(of)}` : ASKED[of] ?? of}?`, ifAny(documents, (names) => `Your answer is for what stands now in ${names}.`)),
  "document-is-sound-before-it-is-approved": ({ of, faults }) =>
    `Nothing was put to the principal and nothing recorded: the checks of ${called(of)} find ${faultsOf(faults)}, told with this. Correct each, then ask again.`,
  "approval-answers-a-request": ({ of }) => `${NOTHING} No question about ${called(of)} was put to the principal, so nothing waits for it. Put it to them first and record what they answer.`,
  "approval-is-of-what-was-put": ({ of }) => `${NOTHING} What the principal was asked about ${called(of)} changed since, or can no longer be read, so their yes is not to what stands now. Put it to the principal again.`,
  "changed-plan-is-approved-as-an-amendment": () =>
    `${NOTHING} The plan changed after the principal approved it. Put the change to them as an amendment, which shows what changed and why, and record their answer to that.`,
  "approval-stands-already": ({ of }) => `The principal approved ${called(of)} as it stands now, so nothing was recorded. Go on.`,
  "approval-is-given-once-at-a-commit": ({ of, head }) =>
    `${NOTHING} The principal approved ${called(of)} already, ${head === "" ? "and the plan names no working branch with a commit at which it could be given again" : `at ${short(head)}, where the working branch still is`}. Go on with what waited for it.`,
  "approval-is-waited-for": ({ of, waitedFor }) =>
    `${NOTHING} No task waits for an approval named “${of}”, so it would let nothing go on. ${waitedFor.length === 0 ? "No task of the plan waits for any." : `The tasks wait for these: ${listed(waitedFor)}. Use one of these names.`}`,
  "principal-confirms-what-a-person-sees": ({ criterion, tier }) =>
    `${NOTHING} The criterion ${criterion} is of the kind “${tier}”, which is not for a person to see. Record the evidence for it, or ask the principal to waive it.`,
  "approval-stands-to-be-taken-back": ({ of, standing }) => `${NOTHING} The run holds no approval of ${called(of)}, so there is none to take back. ${approvalsHeld(standing)}`,
  "setting-choice-stands-to-be-taken-back": ({ setting, standing }) =>
    `${NOTHING} The principal made no choice of the setting “${setting}”, so there is none to take back. ${standing.length === 0 ? "They chose no setting of this run." : `They chose these: ${listed(standing)}.`}`,
  "limit-has-a-value-to-raise": ({ allowance }) => `${NOTHING} The approved plan states no limit “${allowance}”, so there is nothing to raise. Put the limit into the plan and the change to the principal.`,
  "raise-goes-above-the-limit": ({ allowance, now, to }) => `${NOTHING} The limit “${allowance}” stands at ${now}, and ${to} is not above it. Ask the principal for a number above ${now}.`,
  "release-is-put-once-only-the-principal-holds-it": ({ why, of }) => `The release was not put to the principal. ${HELD[why](listed(of))}.`,

  "task-of-a-commit-is-not-ahead": ({ task, itsStep, step }) =>
    `No commit was made: this worktree is of the task ${task}, which is of step ${itsStep}, and the run stands at step ${step}. Take the run to step ${itsStep} first, or correct the step of ${task} in the plan.`,
  "commit-lands-where-it-can-be-told": ({ why }) =>
    `No commit was made: ${why === "move-not-followed" ? "the command changes its folder in a way that cannot be followed" : "the command leaves the project, and where its commit would be made cannot be told"}. Open the command with cd and a whole path, or make the commit in a call of its own.`,
  "commit-is-judged-by-a-sound-plan": ({ step, faults }) => `${atStep(step)}: the plan it is judged by has ${faultsOf(faults)}, told with this. Correct each in the plan, then try again.`,

  "step-follows-an-approval": ({ step, of, why }) =>
    `${atStep(step)}: ${why === "absent" ? `the principal did not approve ${called(of)}` : `${called(of)} changed since the principal approved it`}. Put it to them as it stands now, and go on once they approve it.`,
  "work-begins-on-an-approved-plan": ({ step }) => `${atStep(step)}: nobody approved the plan. Put it to the principal, and begin the work once they approve it. Silence or a question is no approval.`,
  "writer-starts-on-an-approved-plan": ({ agentType }) =>
    `No agent was started: an agent of the type ${agentType} may change files, and the principal did not approve the plan. Put the plan to them first. Until then start only agents that read.`,
  "task-has-the-approvals-it-waits-for": ({ task, missing, declined }) =>
    said(`No agent was started: ${task} waits for the principal's approval of ${listed(missing)}.`, ifAny(declined, (names) => `The principal was asked and said no to ${names}: change what it is about, or drop the task.`), "Put to them what was not asked, and start the agent once they approve it."),
  "work-has-a-branch-and-a-base": ({ step, missing }) => `${atStep(step)}: the header of the plan does not state ${listed(missing)}. Write the branch the work is made on and the commit it began from.`,
  "prototype-shows-no-criterion": ({ step, criteria, tasks }) =>
    `${atStep(step)}: the plan has ${listed(criteria)} shown by ${listed(tasks)}, which only tries something out, and nothing of that is released. Name the task that builds it.`,
  "loaded-text-grows-by-approval": ({ bytes, files, task, lacks }) =>
    `The commit makes the text every session is given ${bytes} bytes longer (${listed(files)}), and ${lacks.map((lack) => GROWTH[lack](task)).join(", and ")}. Take out as much as you add, or commit it in a task that waits for the approval “doctrine-growth”, once the principal gave it.`,
  "requirements-are-there": ({ step, file }) => `${atStep(step)}: ${isBlank(file) ? "the plan names no requirements" : `the requirements the plan names are not there: ${file}`}. Write them, or put them back where the plan says they are.`,

  "step-has-its-full-test-run": (facts) => `${atStep(facts.step)}. ${TEST_RUN[facts.why](facts)}.`,
  "shown-criteria-rest-on-a-walk": ({ step, why, file }) => `${atStep(step)}. ${WALK[why](file)}.`,
  "environments-were-tried": ({ step, why, environments }) => `${atStep(step)}. ${ENVIRONMENTS[why](listed(environments))}.`,
  "step-has-its-reviews": ({ step, notRead, failing, notCovered, notChecked }) => said(
    `${atStep(step)}.`, ifAny(notRead, (names) => `No review answers ${names}: have it read and record the review.`),
    ifAny(failing, (names) => `The newest review of ${names} failed: fix what it found and have it read again, or put it to the principal.`),
    ifAny(notCovered, (names) => `Code landed that no review of ${names} has read: have it read up to the head of the working branch.`),
    ifAny(notChecked, (names) => `Only documents of the release were committed since the review of ${names}: run the project's release check, which answers for them.`),
  ),
  "release-check-has-passed": ({ step, why }) => `${atStep(step)}: the project's release check ${CHECKED[why]}. Run it on the head of the working branch.`,
  "red-landing-has-passed-since": ({ step, suites, until }) =>
    `${atStep(step)}: these tests landed failing, by leave of the plan, and have not passed since: ${suites.map((suite, index) => `${suite} (until ${until[index] ?? ""})`).join(", ")}. Once what each waited for has come, run it and record that it passes.`,

  "release-names-its-decision-records": ({ step, why, records }) => `${atStep(step)}. ${RECORDS[why](listed(records))}.`,
  "release-is-merged": ({ why }) => `No commit was made: ${MERGED[why]}.`,
  "no-worktree-is-left": ({ worktrees }) => `No commit was made: worktrees of tasks are still there: ${listed(worktrees)}. Save what is in them and have the close-out remove them.`,
  "step-has-its-evidence": ({ step, missing }) => `No commit was made: step ${step} has no record of ${listed(missing)}. The close-out records each as it does it: run it.`,

  "criterion-has-its-evidence": ({ step, notShown, failed, fileGone }) => said(
    `${atStep(step)}.`, ifAny(notShown, (names) => `Nothing shows ${names}: record what does, or ask the principal to waive it.`),
    ifAny(failed, (names) => `What was recorded for ${names} failed: mend it and show it again.`), ifAny(fileGone, (names) => `The file that shows ${names} is no longer there: put it back, or show it again.`),
  ),
  "criterion-has-the-word-it-owes": ({ step, word, ruling }) => said(
    `${atStep(step)}.`, ifAny(word, (names) => `No review of the evidence says anything of ${names}: have one read it.`),
    ifAny(ruling, (names) => `No review of the evidence confirms ${names}: have it confirm them, or put them to the principal, who may rule on them or waive them.`),
  ),
  "criterion-is-seen-by-the-principal": ({ step, criteria }) => `${atStep(step)}: ${listed(criteria)} is for a person to see and the principal did not say that they saw it. Show it to them and record their word.`,
  "version-is-approved-for-release": (facts) => `The release was not taken. ${RELEASED[facts.why](facts)}.`,

  "last-step-is-the-close-outs": ({ step }) => `Step ${step} was not taken: the close-out takes it when the release is delivered. Run the close-out.`,
  "run-stands-at-the-step": ({ step }) => `The run stands at step ${step} already, so nothing was recorded.`,
  "release-goes-where-its-epic-does": ({ own, ofTheEpic }) => `This plan merges its release into ${own}, and the plan of its epic names ${ofTheEpic}. Check that this is meant.`,
};
