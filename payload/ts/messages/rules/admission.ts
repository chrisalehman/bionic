// What the rules of `domain/admission/` say.
import type { FactsIn } from "../../domain/declared.ts";
import type { rules } from "../../domain/admission/rules.ts";
import type { Wordings } from "../wording.ts";

type Facts = FactsIn<typeof rules>;

const listed = (names: readonly string[]): string => names.join(", ");
const ifAny = (names: readonly string[], sentence: (names: string) => string): readonly string[] => (names.length === 0 ? [] : [sentence(listed(names))]);
const has = (names: readonly string[]): string => (names.length === 1 ? "has" : "have");

const ALSO: { readonly [What in Facts["no-start-before-its-waits-are-met"]["also"][number]]: string } = {
  "approved-plan": "the plan is approved and the run stands at the step of the work",
  "code": "code has landed for it to read, for there is no code that was not read",
  "merge": "the merge of the release is done",
  "full-test-run": "a full test run has passed on the working branch as it is now",
  "reviews": "the reviews stand on the working branch as it is now",
  "earlier-steps": "the run has come to the step of this task",
};

const MERGE: { readonly [Merge in Facts["no-correction-before-the-merge"]["merge"]]: string } = {
  "not-seen": "the branch the release goes to has not got the merge yet. Start this task once it has",
  "not-known": "the merge could not be read from the branch the release goes to. Fetch that branch and start this task again",
  "no-branch": "the plan names no branch the release goes to. Name it in the plan's line “integration-branch:” and start this task again",
};

const ROLE: { readonly [Kind in "review" | "other"]: (kind: string, roles: readonly string[]) => string } = {
  "review": (_, roles) => (roles.length === 0
    ? "the plan states no rigor, and that says which role reads for a review. State the rigor in its header"
    : `its questions are read by more than one role (${listed(roles)}). Give it only the questions of one role, or name the role that is to read them all`),
  "other": (kind, roles) => `the plan does not say how complex it is, and a task of the kind ${kind} is done by one of these roles: ${listed(roles)}. Add “complexity: standard” or “complexity: complex” to what the task says, or name the role`,
};

export const wordings: Wordings<Facts> = {
  "no-start-before-its-waits-are-met": ({ task, tasks, outside, decisions, files, also }) => `bionic: ${task} was not started, because it waits. It may start once all of this is so:\n${[
    ...ifAny(tasks, (names) => `${names} ${has(tasks)} landed, or ${tasks.length === 1 ? "was" : "were"} dropped or, for a review, recorded`),
    ...also.map((one) => ALSO[one]),
    ...ifAny(decisions, (names) => `the principal has ruled on ${names}`),
    ...ifAny(files, (names) => `no other task may write a file of its own that git cannot merge: ${names}`),
    ...ifAny(outside, (names) => `what the plan waits for outside the run is there: ${names}. bionic cannot see that: take it out of the task's waits in the plan once it is so`),
  ].map((one) => `- ${one}`).join("\n")}`,
  "no-start-under-a-halt": ({ words, at }) => `bionic: no agent was started, because the principal halted the run: “${words}” (${at}). Start it once the principal ends the halt.`,
  "no-start-during-a-full-test-run": ({ is, atWork }) => `bionic: no agent was started, because a full test run ${is === "running" ? "is running" : "is due"}, and it shares the machine with nobody. ${is === "running"
    ? "Start this one once it has its result."
    : `${atWork.length === 0 ? "No agent that writes is at work, so the run can be made now." : `It can be made once these agents are done: ${listed(atWork)}.`} Start this one once the run has its result.`}`,
  "no-start-past-the-batch": ({ task, count, unproven, open }) =>
    `bionic: ${task} was not started, because the plan has the full tests run after ${count} landings, and that many stand or are on their way: ${unproven === 1 ? "1 landing has" : `${unproven} landings have`} had no full test run. ${open.length === 0 ? "No task is open." : `These tasks are open: ${listed(open)}.`} Start it once the full tests have run again.`,
  "no-more-writers-than-allowed": ({ atMost, by, atWork }) =>
    `bionic: no agent was started, because ${by === "principal" ? "the principal" : "the plan's scale"} allows ${atMost} writing agent${atMost === 1 ? "" : "s"} at once, and these are at work: ${listed(atWork)}. Start it once one of them is done. Only the principal raises that number.`,
  "no-second-reader-of-an-unrecorded-review": ({ task, questions, files }) =>
    `bionic: no agent was started for ${task}, because a review of ${listed(questions)} is written and not recorded: ${listed(files)}. Record it first. It may leave nothing more to read.`,
  "task-tells-its-role": ({ task, kind, roles }) => `bionic: no agent was started for ${task}, because no role was named and ${ROLE[kind === "review" ? "review" : "other"](kind, roles)}.`,
  "no-correction-before-the-merge": ({ task, merge }) => `bionic: ${task} was not started. Its worktree begins at the merge of the release, and ${MERGE[merge]}.`,
};
