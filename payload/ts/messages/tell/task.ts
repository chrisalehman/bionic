// What the tools on tasks say, beside what a rule says, and the brief of a task, which is made of messages too: one for each of its parts.
import type { Message } from "../../core/rule.ts";
import { typedIn } from "../../core/text/typed-command.ts";
import type { FactsByRule } from "../../domain/declared.ts";
import { type FaultOfGit, faultInWords } from "../fault-of-git.ts";
import type { Table, Wordings } from "../wording.ts";

/** The parts of a brief. */
type PartsOfABrief = {
  /** The labels are the ones a brief is read by. What is empty, or no minutes, gets no line. Each path of `pinned` is read by the tests of the same place. */
  readonly "brief-labels": {
    readonly task: string; readonly minutes: number; readonly artifact: string; readonly progress: string; readonly reportMinutes: number; readonly files: readonly string[]; readonly pinned: readonly string[]; readonly pinnedBy: readonly string[];
    readonly questions: readonly string[];
  };
  /** The branch is empty where the plan names none, and the head where the branch has none. */
  readonly "brief-task": {
    readonly task: string; readonly does: string; readonly kind: string; readonly step: number; readonly serves: readonly string[]; readonly needs: readonly string[]; readonly project: string; readonly plan: string;
    readonly branch: string; readonly head: string;
  };
  readonly "brief-returned": { readonly reason: string };
  /** `from` is empty where it is not known at which commit the run began. */
  readonly "brief-range": { readonly question: string; readonly from: string; readonly to: string; readonly scope: "whole" | "piece" };
  readonly "brief-failed-reading": { readonly question: string; readonly file: string; readonly commit: string };
  /** What was found is empty where the page of the review can no longer be read. Each task of `fixedBy` landed at the commit of the same place. */
  readonly "brief-finding": {
    readonly finding: string; readonly severity: string; readonly reach: string; readonly says: string; readonly files: readonly string[]; readonly fixedBy: readonly string[]; readonly landedAt: readonly string[];
  };
  readonly "brief-diagnosis": { readonly question: string; readonly cause: string; readonly belongs: string; readonly missed: string; readonly decided: string };
  readonly "brief-own-calls": { readonly ids: readonly string[]; readonly says: readonly string[] };
  readonly "brief-fix-answers-its-class": {};
  readonly "brief-work-is-read": {};
  readonly "brief-section": { readonly section: string };
  /** Once the plan is approved a section that is written now is refused. */
  readonly "brief-has-no-section": { readonly task: string; readonly name: string; readonly isApproved: boolean };
};
export type PartOfABrief = { readonly [Name in keyof PartsOfABrief]: Message<Name, PartsOfABrief[Name]> }[keyof PartsOfABrief];

type WaitsFor = Omit<FactsByRule["no-start-before-its-waits-are-met"], "task">;
/** The call that starts the agent of a task. The worktree is empty where the task has none, and then so are its branch and the commit it was made from. */
export type StartCall = {
  readonly task: string; readonly step: number; readonly title: string; readonly name: string; readonly agentType: string; readonly brief: string; readonly project: string; readonly worktree: string; readonly branch: string; readonly base: string;
};
export type Facts = PartsOfABrief & {
  readonly "configuration-of-tasks-not-read": { readonly file: string };
  readonly "task-started": StartCall;
  /** What is told below it stopped the start. */
  readonly "task-not-started": { readonly task: string; readonly brief: string };
  readonly "task-start-not-judged": { readonly task: string; readonly why: string };
  readonly "task-has-no-base": { readonly task: string; readonly branch: string };
  /** Git did not say at which commit the working branch stands. */
  readonly "working-head-not-told": FaultOfGit & { readonly task: string };
  /** What the plan does not say of the task, without which its agent would be refused. */
  readonly "task-brief-made": { readonly task: string; readonly name: string; readonly path: string; readonly lacks: readonly ("minutes" | "artifact")[]; readonly hasSection: boolean };
  readonly "task-brief-not-made": { readonly task: string; readonly path: string; readonly why: string };
  readonly "task-brief-has-no-name": { readonly task: string; readonly name: string };
  /** The worktrees of the task that stand still, by their paths. */
  readonly "task-recorded-as-dropped": { readonly task: string; readonly worktrees: readonly string[] };
  readonly "task-not-recorded": { readonly task: string; readonly as: "dropped" | "started"; readonly why: string };
  readonly "tasks-of-run": { readonly run: string; readonly count: number; readonly which: "all" | "landed" };
  readonly "no-task-landed": { readonly run: string };
  readonly "tasks-not-understood": { readonly rows: readonly string[] };
  readonly "task-in-plan": { readonly task: string; readonly does: string; readonly serves: readonly string[]; readonly files: readonly string[]; readonly artifact: string };
  /** The agent is empty where it was given to none. */
  readonly "worktree-of-task": { readonly path: string; readonly branch: string; readonly base: string; readonly agent: string };
  readonly "task-test-run": { readonly task: string; readonly command: string; readonly folder: string };
  /** The test files it names, of which one at least is run by nothing the project says. */
  readonly "task-has-no-test-run": { readonly task: string; readonly tests: readonly string[] };
  /** The command is empty where the project has no check for a landing. */
  readonly "landing-check-of-task": { readonly task: string; readonly command: string; readonly folder: string };
  readonly "landing-check-not-known": FaultOfGit & { readonly task: string };
  /** The title and the kind are empty and the numbers 0 where the plan no longer has the task. `because` is the commit it landed at, or why it was dropped or came back. */
  readonly "task-listed": WaitsFor & {
    readonly task: string; readonly title: string; readonly kind: string; readonly step: number; readonly minutes: number; readonly state: keyof typeof STATE; readonly because: string; readonly agents: readonly string[];
    readonly mayStart: boolean;
  };
};

const STATE = {
  "pending": () => "not started",
  "working": () => "at work",
  "ready": () => "waits to land",
  "returned": (because) => `came back from its landing: ${because}`,
  "landed": (because) => `landed at ${because}`,
  "dropped": (because) => `dropped: ${because}`,
  "read": () => "read, and read again once there is code that was not",
} satisfies Readonly<Record<string, (because: string) => string>>;
const ALSO: { readonly [What in WaitsFor["also"][number]]: string } = {
  "approved-plan": "the approval of the plan", "code": "code to read", "merge": "the merge of the release", "full-test-run": "a full test run that passed", "reviews": "the reviews", "earlier-steps": "an earlier step",
};
const waitsIn = ({ tasks, outside, decisions, files, also }: WaitsFor): readonly string[] =>
  [...tasks, ...also.map((one) => ALSO[one]), ...decisions.map((one) => `the ruling on ${one}`), ...files.map((one) => `the file ${one}`), ...outside.map((one) => `${one}, outside the run`)];

function standsAt({ state, because, agents, mayStart, ...waits }: Facts["task-listed"]): string {
  const waitsFor = waitsIn(waits);
  if (mayStart) return "may start";
  const withAgents = state === "working" || agents.length > 0 ? `, with ${agents.length === 0 ? "no agent" : agents.join(", ")}` : "";
  // An agent may be started for a task by hand, and then no entry says that the task was.
  const is = state === "pending" && agents.length > 0 ? "no start is recorded" : STATE[state](because);
  return `${is}${withAgents}${waitsFor.length === 0 ? "" : `, waits for ${waitsFor.join("; ")}`}`;
}

const LACKS = { minutes: "its minutes, in the column `size`", artifact: "the file that will show its work, in the column `artifact`" } as const;
const label = (name: string, says: string): readonly string[] => (says === "" ? [] : [`${name}: ${says}`]);
const at = (list: readonly string[], place: number): string => list[place] ?? "";

const ofABrief: Table<PartsOfABrief> = {
  "brief-labels": ({ task, minutes, artifact, progress, reportMinutes, files, pinned, pinnedBy, questions }) => [
    ...label("Expected duration", minutes === 0 ? "" : `${minutes} minutes`), ...label("Expected artifact", artifact), ...label("Progress artifact", progress), ...label("Cadence", progress === "" ? "" : `${reportMinutes} min`),
    `Files: ${files.length === 0 ? "none" : files.join(", ")}`, ...pinned.map((path, place) => `${path}  # (pinned by ${at(pinnedBy, place)})`),
    ...label("Questions", questions.join(", ")), `Row: ${task}`, "Lands-by: call the tool landing submit once the work is committed in your worktree and its tests pass",
  ].join("\n"),
  "brief-task": ({ task, does, kind, step, serves, needs, project, plan, branch, head }) => [
    "", "## The task", "", does, "",
    `Task ${task}: ${kind}, step ${step}, serves ${serves.length === 0 ? "nothing the plan names" : serves.join(", ")}, waits for ${needs.length === 0 ? "nothing the plan names" : needs.join(", ")}.`,
    `Project: ${project}. What is under \`.bionic/\` is there alone, and no worktree has it.`, `Plan: ${plan}`,
    `Working head: ${branch === "" ? "the plan names no working branch" : head === "" ? `the branch ${branch} has no commit` : `${head} (${branch})`}`,
  ].join("\n"),
  "brief-returned": ({ reason }) => `It came back from its landing: ${reason}`,
  "brief-range": ({ question, from, to, scope }) => `Reviewed range (${question}): ${from === "" ? "from the commit the run began at, which is not known," : from}..${to} (scope: ${scope})`,
  "brief-failed-reading": ({ question, file, commit }) => `The reading of ${question} that failed is ${file}, at ${commit}. Every fix of it has landed. Say of each of its findings whether the fix holds.`,
  "brief-finding": ({ finding, severity, reach, says, files, fixedBy, landedAt }) => [
    `Finding ${finding}: ${says === "" ? "its page can no longer be read" : `${severity} ${reach}, ${files.length === 0 ? "" : `in ${files.join(", ")}: `}${says}`}`,
    ...fixedBy.map((task, place) => `Fix ${task} of ${finding} landed at ${at(landedAt, place)}`),
  ].join("\n"),
  "brief-diagnosis": ({ question, cause, belongs, missed, decided }) =>
    `Why the fixes of ${question} did not hold: the cause is ${cause}; its mend belongs in ${belongs}; the last attempt missed it because ${missed}; what the fixes change is ${decided}. Say in your record whether the working head still has this cause.`,
  "brief-own-calls": ({ ids, says }) => `The orchestrator decided these alone. Answer each in your record by its id, on a line \`call <id>: PASS\`, FAIL or n/a, with your reason:\n${ids.map((id, place) => `call ${id}: ${at(says, place)}`).join("\n")}`,
  "brief-fix-answers-its-class": () =>
    "A fix answers its finding's class: name the class, fix every case of it, and plant in a test a case the finding did not name. Your record holds flush-left lines `class: <the class>` and `planted: <that case> — <the test that caught it>`; a fix lacking either is refused at its landing.",
  "brief-work-is-read": () => "Your work is read against the checks you are given at your start. Hold it to each of them before you say that it is ready.",
  "brief-section": ({ section }) => `\n## What the plan says of it\n\n${section}`,
  "brief-has-no-section": ({ task, name, isApproved }) => `\n## What the plan says of it\n\nThe plan says nothing of ${task} under a heading of its own, so no research and no ruling is handed on here. ${isApproved
    ? `It said nothing when it was approved either, so a section that is written now is refused: what ${name} has to know reaches it as a ruling, with agent rule, once it works.`
    : `Write it into the plan under a heading that begins with ${task}, and have the brief made again.`}`,
};
/** The line by which a call names the brief of the agent it starts. */
export const lineOfTheBrief = ({ brief }: Pick<StartCall, "brief">): string => `brief: ${brief}`;
/** What the agent is told, in three lines. */
const promptOf = ({ project, worktree, branch, base, ...of }: StartCall): readonly string[] => [
  lineOfTheBrief(of), "Read the brief first, whole: it is your contract.",
  `Project root ${project}. ${worktree === ""
    ? "This task writes no file of the project and has no worktree: work from the project root."
    : `Your worktree is ${worktree}, on the branch ${branch}, made from ${base}. Write code only there, and open every command with \`${typedIn([["cd", worktree]])} || exit 1\`.`}`,
];

/** The text of a brief as it is kept, for the agent reads it as a file and not as an answer. */
export const briefToKeep = (parts: readonly PartOfABrief[]): string => `${parts.map(wordsOf).join("\n")}\n`;
const wordsOf = <Name extends keyof PartsOfABrief>({ message, facts }: Message<Name, PartsOfABrief[Name]>): string => ofABrief[message](facts);

export const wordings: Wordings<Facts> = {
  "configuration-of-tasks-not-read": ({ file }) => `bionic: nothing was done. The project's configuration, ${file}, cannot be read, so which test run is due and which files are prose is not known. See that it can be read, then make this call again.`,
  ...ofABrief,
  "task-started": (call) => [
    `bionic: ${call.task} is started. Add this entry at the end of your task list, unless it is there: ${call.step}/${call.task}: ${call.title}`,
    "Then start its agent, in the background, with these arguments and no others:", `name: ${call.name}`, `type of the agent: ${call.agentType}`, `description: ${call.task}: ${call.title}`,
    "prompt, these three lines as they stand:", ...promptOf(call),
  ].join("\n"),
  "task-not-started": ({ task, brief }) => `bionic: ${task} was not started, for what is said below. Its brief stands at ${brief}. Once that is mended, make this call again.`,
  "task-start-not-judged": ({ task, why }) => `bionic: whether the agent of ${task} may start could not be told: ${why}.`,
  "working-head-not-told": ({ task, ...git }) => `bionic: nothing was done for ${task}, because its work begins at the head of the working branch, and git did not say where that stands: ${faultInWords(git)}.`,
  "task-has-no-base": ({ task, branch }) => `bionic: ${task} was not started, because its worktree begins at the head of the working branch, and ${branch === "" ? "the plan names no such branch" : `the branch ${branch} has no commit`}. Name the branch in the plan's line \`working-branch:\` and make this call again.`,
  "task-brief-made": ({ task, name, path, lacks, hasSection }) => [
    `bionic: the brief of ${task} for the agent ${name} is made. The first line of the call that starts the agent is:\n${lineOfTheBrief({ brief: path })}`,
    ...(lacks.length === 0 ? [] : [`The plan does not say ${lacks.map((one) => LACKS[one]).join(", nor ")}, and no agent starts without that. Write it into the row of ${task} and make the brief again.`]),
    ...(hasSection ? [] : [`The plan says nothing of ${task} under a heading of its own, and the brief says so.`]),
  ].join("\n"),
  "task-brief-not-made": ({ task, path, why }) => `bionic: the brief of ${task} could not be written to ${path}: ${why}. Mend the cause and make this call again.`,
  "task-brief-has-no-name": ({ task, name }) => `bionic: no brief was made, because "${name}" is no name for an agent: a name is of letters, digits, "-" and "_". Use ${task}, or a name that ends with -${task}.`,
  "task-recorded-as-dropped": ({ task, worktrees }) => `bionic: ${task} is dropped, and the plan stays as it is. Mark its entry in your task list as deleted. Where its work is owed again, write a new task into the plan and register it with task add.${
    worktrees.length === 0 ? "" : ` Its worktree stands still: ${worktrees.join(", ")}. Call worktree remove to take it away: its branch stays.`}`,
  "task-not-recorded": ({ task, as, why }) => `bionic: ${task} could not be recorded as ${as}: ${why}. Mend the cause and make this call again.`,
  "task-in-plan": ({ task, does, serves, files, artifact }) => [
    `In the plan ${task} says: ${does}`, ...(serves.length === 0 ? [] : [`It serves ${serves.join(", ")}.`]), files.length === 0 ? "It names no file." : `Its files: ${files.join(", ")}.`, ...(artifact === "" ? [] : [`It leaves ${artifact}.`]),
  ].join("\n"),
  "worktree-of-task": ({ path, branch, base, agent }) => `Its worktree is ${path}, on the branch ${branch} from ${base}. It is ${agent === "" ? "no agent's yet" : `${agent}'s`}.`,
  "task-test-run": ({ task, command, folder }) => `The test run of ${task} is this command. Type it whole, in one call in the foreground, at the top of ${folder}:\n${command}`,
  "task-has-no-test-run": ({ task, tests }) => (tests.length === 0
    ? `${task} names no test file, so it has no test run of its own.`
    : `${task} has no test run of its own, because nothing in the project's configuration runs all of its test files: ${tests.join(", ")}. \`test-command:\` is to name the command for one file.`),
  "landing-check-of-task": ({ task, command, folder }) => (command === ""
    ? `The landing of ${task} is prepared in ${folder}, and the project's configuration names no check for it.`
    : `The landing of ${task} is prepared, and its check is this command. Type it whole, in one call in the foreground, at the top of ${folder}:\n${command}`),
  "landing-check-not-known": ({ task, ...git }) => `bionic: the check of the landing of ${task} could not be worked out, because ${faultInWords(git)}.`,
  "tasks-of-run": ({ run, count, which }) => (which === "landed" ? `bionic: of the run ${run} ${count === 1 ? "one task has" : `${count} tasks have`} landed.` : `bionic: the run ${run} has ${count === 1 ? "one task" : `${count} tasks`}.`),
  "no-task-landed": ({ run }) => `bionic: no task of the run ${run} has landed.`,
  "tasks-not-understood": ({ rows }) => `bionic: these rows of the plan are not understood, so nothing is told of them: ${rows.map((row) => (row === "" ? "one without an id" : row)).join(", ")}. Mend them in the plan.`,
  "task-listed": ({ task, title, kind, step, minutes, ...is }) =>
    `${task} · ${kind === "" ? "no longer in the plan" : `${title} · ${kind}, step ${step}${minutes === 0 ? "" : `, ${minutes} min`}`} · ${standsAt({ task, title, kind, step, minutes, ...is })}`,
};
