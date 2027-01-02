// What the tools on tasks say, beside what a rule says.
import type { FactsByRule } from "../../domain/declared.ts";
import type { Wordings } from "../wording.ts";

type WaitsFor = Omit<FactsByRule["no-start-before-its-waits-are-met"], "task">;
export type Facts = {
  /** The worktrees of the task that stand still, by their paths. */
  readonly "task-recorded-as-dropped": { readonly task: string; readonly worktrees: readonly string[] };
  readonly "task-not-recorded": { readonly task: string; readonly as: "dropped" | "started"; readonly why: string };
  readonly "tasks-of-run": { readonly run: string; readonly count: number; readonly which: "all" | "landed" };
  readonly "no-task-landed": { readonly run: string };
  readonly "task-rows-not-understood": { readonly rows: readonly string[] };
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

export const wordings: Wordings<Facts> = {
  "task-recorded-as-dropped": ({ task, worktrees }) => `bionic: ${task} is dropped, and the plan stays as it is. Mark its entry in your task list as deleted. Where its work is owed again, write a new task into the plan and register it with \`task add\`.${
    worktrees.length === 0 ? "" : ` Its worktree stands still: ${worktrees.join(", ")}. \`worktree remove\` takes it away and keeps its branch.`}`,
  "task-not-recorded": ({ task, as, why }) => `bionic: ${task} could not be recorded as ${as}: ${why}. Mend the cause and make this call again.`,
  "tasks-of-run": ({ run, count, which }) => (which === "landed" ? `bionic: of the run ${run} ${count === 1 ? "one task has" : `${count} tasks have`} landed.` : `bionic: the run ${run} has ${count === 1 ? "one task" : `${count} tasks`}.`),
  "no-task-landed": ({ run }) => `bionic: no task of the run ${run} has landed.`,
  "task-rows-not-understood": ({ rows }) => `bionic: these rows of the plan are not understood, so nothing is told of them: ${rows.map((row) => (row === "" ? "one without an id" : row)).join(", ")}. Mend them in the plan.`,
  "task-listed": ({ task, title, kind, step, minutes, ...is }) =>
    `${task} · ${kind === "" ? "no longer in the plan" : `${title} · ${kind}, step ${step}${minutes === 0 ? "" : `, ${minutes} min`}`} · ${standsAt({ task, title, kind, step, minutes, ...is })}`,
};
