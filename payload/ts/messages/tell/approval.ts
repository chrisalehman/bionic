// What the tools on approvals say, beside what a rule says, and how every tool prints a question for the principal.
import { short } from "../../core/text/commit.ts";
import { counted } from "../../core/text/count.ts";
import type { Question } from "../../domain/declared.ts";
import { wordingOfRule } from "../rule.ts";
import { amount, CALLED } from "../rules/steps.ts";
import type { Wordings } from "../wording.ts";

/** Lists of one length say of one thing what stands at the same place in each. */
type List = readonly string[];
export type Facts = {
  /** The configuration of the project is there and nobody can read it. */
  readonly "configuration-not-read": { readonly file: string };
  // The two texts of a question stand in the answer to the letter, each by itself, for they are looked for so in what the principal is shown.
  readonly "question-to-show": {};
  readonly "question-sentence": { readonly sentence: string };
  readonly "question-reply-line": { readonly replyLine: string };

  readonly "facts-of-configuration": { readonly files: List; readonly goal: List; readonly settings: List; readonly values: List; readonly chosen: List; readonly as: List };
  readonly "facts-of-requirements": { readonly file: string; readonly goal: List; readonly requirements: List; readonly from: List; readonly notDoing: List };
  readonly "facts-of-design": {
    readonly file: string; readonly goal: List; readonly decisions: List; readonly records: List; readonly criteria: List; readonly types: List; readonly tests: List;
    readonly opinion: "none" | "agrees" | "objects" | "no-answer" | "kept-over"; readonly reason: string; readonly kept: string;
  };
  readonly "facts-of-plan": {
    readonly file: string; readonly goal: List; readonly tasks: List; readonly does: List; readonly kinds: List; readonly steps: List; readonly minutes: List; readonly serves: List;
    /** The rows that say no task, so that nobody approves one they were not shown. */
    readonly unread: List; readonly inAll: number;
    readonly grows: List; readonly by: List; readonly criteria: number; readonly walk: string; readonly rigor: string; readonly regression: string; readonly fixes: string;
  };
  readonly "change-since-approval": { readonly of: string; readonly lines: string };
  readonly "no-approved-text-to-compare": { readonly of: string };
  readonly "tasks-of-change": { readonly added: List; readonly changed: List; readonly dropped: List };
  readonly "reason-of-change": { readonly why: string };
  readonly "design-not-kept": { readonly fault: string };

  /** The run is past the step that waited for it. */
  readonly "approval-not-asked": { readonly of: string; readonly step: number };
  readonly "approval-not-put": { readonly of: string; readonly fault: string };
  /** The plan names a page that is not there. */
  readonly "page-not-there": { readonly of: string; readonly files: List };
  /** The commit is empty where the working branch has none. */
  readonly "approval-was-given": { readonly of: string; readonly commit: string; readonly amends: boolean };
  readonly "approval-was-taken-back": { readonly of: string };
  readonly "approval-not-recorded": { readonly of: string; readonly what: "given" | "taken-back" | "raised"; readonly fault: string };
  readonly "answer-used-already": { readonly of: string };
  readonly "answer-not-read": { readonly answer: string };
  readonly "question-not-closed": { readonly question: string; readonly fault: string };
  /** The minutes are 0 where the call named none. */
  readonly "limit-was-raised": { readonly allowance: string; readonly to: number; readonly adds: number };

  /** `at`, in the machine's own zone, and `commit`: when and at which commit it was given. Both are empty for one that was not. `early`: it is one given in advance, or there is such a one that does not count now. */
  readonly "approval-state": { readonly of: string; readonly is: "absent" | "standing" | "out-of-date"; readonly at: string; readonly commit: string; readonly early: boolean; readonly waits: boolean };
};

const called = (of: string): string => CALLED[of] ?? `“${of}”`;

/** A question as the principal is asked it, where a tool prints it and keeps it with the reply it waits for. */
export const inWords = (one: Question): string => wordingOfRule(one);
interface Asked {
  readonly of: string;
  /** Whether it is for a change of what they approved. */
  readonly amends: boolean;
}
/** The line by which a list names the question for an approval. */
export const approvalInAList = ({ of, amends }: Asked): string => `The principal's approval of ${amends ? `a change to ${called(of)}` : called(of)}`;
/** A question that a typed yes answers. */
interface AnsweredByAYes {
  /** The whole of it. */
  readonly reply: string;
}
/** The last line of such a question. */
export const replyLineOf = ({ reply }: AnsweredByAYes): string => `Reply **${reply}**, or say what to change.`;

const lines = (...all: readonly (string | false)[]): string => all.filter((one) => one !== false && one !== "").join("\n");
const under = (head: string, items: List): string => (items.length === 0 ? "" : [`${head}:`, ...items.map((one) => `- ${one}`)].join("\n"));
const stated = (name: string, value: string): string => `${name}: ${value === "" ? "not stated" : value}.`;
const goalIs = (goal: List): string => `Goal: ${goal.length === 0 ? "none stated" : goal.join(" ")}`;
const OPINION: { readonly [Is in Facts["facts-of-design"]["opinion"]]: (facts: Facts["facts-of-design"]) => string } = {
  "none": () => "No second opinion was asked on the design as it stands.", "agrees": () => "The second opinion on it agrees.", "objects": ({ reason }) => `The second opinion on it objects: ${reason}`,
  "no-answer": ({ reason }) => `A second opinion was asked for and none was given: ${reason}`, "kept-over": ({ reason, kept }) => `It is kept over an objection of the second opinion. The objection: ${reason} The reason to keep it: ${kept}`,
};
const WHAT: { readonly [What in Facts["approval-not-recorded"]["what"]]: string } = { "given": "was recorded", "taken-back": "was taken back", "raised": "was raised" };
const STATE: { readonly [Is in Facts["approval-state"]["is"]]: (facts: Facts["approval-state"]) => string } = {
  "absent": ({ of, early }) => `The principal did not approve ${called(of)}.${early ? " They gave a yes to it in advance, which counts only while each task that waits for it is one it was given for, in the same words; a task was added or changed since, or none waits for it any more." : ""}`,
  "standing": ({ of, at, commit, early }) => early ? `The principal gave a yes to ${called(of)} in advance on ${at}, and it stands for each task that waits for it, as long as none of them is added or changed.` : `The principal approved ${called(of)} on ${at}${commit === "" ? "" : `, with the working branch at ${short(commit)}`}, and it stands.`,
  "out-of-date": ({ of, at }) => `The principal approved ${called(of)} on ${at}, and it was changed since, so that approval no longer counts.`,
};

export const wordings: Wordings<Facts> = {
  "configuration-not-read": ({ file }) => `bionic: nothing was done and nothing was recorded. ${file} is there and cannot be read, so what the project asks is not known. Make the file readable and make this call again.`,
  "question-to-show": () =>
    "bionic: this is now asked, and nothing is settled by it yet. End your turn with a message that tells the principal what they need to know to answer, in plain words, and then holds the two texts below to the letter, each whole and on lines of its own, the reply line last. A reply counts only where both were shown so.",
  "question-sentence": ({ sentence }) => sentence,
  "question-reply-line": ({ replyLine }) => replyLine,

  "facts-of-configuration": ({ files, goal, settings, values, chosen, as }) => lines(
    `What the run is set up with, from ${files.join(" and ")}.`, goalIs(goal), under("Settings of the plan", settings.map((name, at) => `${name}: ${values[at] ?? ""}`)),
    under("Chosen by the principal", chosen.map((name, at) => `${name}: ${as[at] ?? ""}`))),
  "facts-of-requirements": ({ file, goal, requirements, from, notDoing }) => lines(
    `The requirements, from ${file}.`, goalIs(goal), under("Requirements", requirements.map((title, at) => `${title} (${from[at] === "" ? "where it comes from is not stated" : from[at] ?? ""})`)), under("Not done in this run", notDoing)),
  "facts-of-design": (facts) => lines(
    `The design, from ${facts.file}.`, goalIs(facts.goal), OPINION[facts.opinion](facts), under("Decisions", facts.decisions), under("Decision records", facts.records),
    under("Criteria, each with its kind of test and the test", facts.criteria.map((id, at) => `${id}: ${facts.types[at] === "" ? "no kind stated" : facts.types[at] ?? ""}; ${facts.tests[at] === "" ? "no test stated" : facts.tests[at] ?? ""}`))),
  "facts-of-plan": ({ file, goal, tasks, does, kinds, steps, minutes, serves, unread, inAll, grows, by, criteria, walk, rigor, regression, fixes }) => lines(
    `The plan, from ${file}.`, goalIs(goal), under("Tasks", tasks.map((id, at) => `${id} (step ${steps[at] ?? ""}, ${kinds[at] ?? ""}, ${minutes[at] === "" ? "no minutes stated" : `${minutes[at] ?? ""} min`}${serves[at] === "" ? "" : `, for ${serves[at] ?? ""}`}): ${does[at] ?? ""}`)), under("Rows of the table that are no task as they are written, and count for none", unread),
    `${counted(tasks.length, "task")}, ${inAll} minutes of work in all, ${counted(criteria, "criterion", "criteria")}.`, `Lines added less lines removed, as the tasks state them: ${grows.map((name, at) => `${name} ${by[at] ?? ""}`).join(", ")}.`,
    stated("Rigor of the reviews", rigor), stated("Full test run", regression), stated("Walk", walk), stated("Forecast of the fixes", fixes)),
  "change-since-approval": ({ of, lines: changed }) => `What changed in ${called(of)} since the principal approved it:\n\n${changed}`,
  "no-approved-text-to-compare": ({ of }) => `${called(of).replace(/^t/, "T")} changed since the principal approved it, and no copy of the approved text was kept to compare it with, so the whole is shown.`,
  "tasks-of-change": ({ added, changed, dropped }) => lines(under("Tasks added", added), under("Tasks changed", changed), under("Tasks dropped", dropped), added.length + changed.length + dropped.length === 0 && "No task is added, changed or dropped."),

  "reason-of-change": ({ why }) => `The reason for the change: ${why}`,
  "design-not-kept": ({ fault }) => `bionic: no copy of the design as it was read could be kept, so the next second opinion on it reads all of it again: ${fault}.`,

  "approval-not-asked": ({ of, step }) => `bionic: nothing was asked. The run stands at step ${step} and is past the step that waited for the approval of ${called(of)}, and nothing changed in it since.`,
  "approval-not-put": ({ of, fault }) => `bionic: the question for the approval of ${called(of)} could not be recorded, so do not show it: ${fault}. Put it again once that is mended.`,
  "page-not-there": ({ of, files }) => `bionic: nothing was asked about ${called(of)}: what the principal would approve is not there at ${files.join(" and ")}. Write the page, or correct where the head of the plan says it is.`,
  "approval-was-given": ({ of, commit, amends }) => `bionic: the principal's approval of ${amends ? `the change to ${called(of)}` : called(of)} is recorded${commit === "" ? "" : `, with the working branch at ${short(commit)}`}. Go on with what waited for it.`,
  "approval-was-taken-back": ({ of }) => `bionic: the approval of ${called(of)} is taken back. What waits for it waits again, until the principal approves it anew.`,
  "approval-not-recorded": ({ of, what, fault }) => `bionic: it could not be made sure that ${what === "raised" ? `the limit “${of}”` : `the approval of ${called(of)}`} ${WHAT[what]}: ${fault}. Look at how it stands before you try again.`,
  "answer-used-already": ({ of }) => `bionic: this reply about ${called(of)} was recorded once already, and it counts once.`,
  "answer-not-read": ({ answer }) => `bionic: nothing was recorded. “${answer}” answers a question no tool of this version records by a typed reply. Make the call of the tool that records it: it asks the principal at the approval prompt.`,
  "question-not-closed": ({ question, fault }) => `bionic: the answer is recorded, but the question “${question}” still stands open in the run's record: ${fault}. Close it with question_close.`,
  "limit-was-raised": ({ allowance, to, adds }) => `bionic: the limit “${allowance}” is raised to ${amount({ allowance, of: to })}${adds === 0 ? "" : `, which adds ${counted(adds, "minute")} to the run`}. Go on with what it held.`,

  "approval-state": (facts) => lines(STATE[facts.is](facts), facts.waits && "A question for it is put to the principal and waits for their answer."),
};
