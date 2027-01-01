// The rules on an agent's brief: what it holds before the agent starts, how it is made from a task of the plan, and what the agent owes by
// it at its end. An agent that was started before is set to work again by a message, which has no brief, so no rule here is asked of one.
import type { TaskId } from "../../core/ids.ts";
import { refuses } from "../../core/rule.ts";
import { trimmed } from "../../core/text/blanks.ts";
import type { Digest } from "../../core/text/digest.ts";
import type { Plan, TaskKind } from "../plan/types.ts";
import { labelsTyped } from "./brief-reader.ts";
import { filesAdded, isOpen } from "./entries.ts";
import type { AgentEntry, Brief, Delivery, NotDelivered, ReadinessProbe, TaskWorktree } from "./types.ts";

// ---- before any agent starts

type NoPlace = { readonly probed: boolean; readonly cannotWrite: readonly ("project" | "state-folder")[] };
export const noStartWhereNothingCanBeWritten = refuses({
  name: "no-start-where-nothing-can-be-written",
  decides: "No agent starts until it was seen that files can be written in the project's folder and in bionic's folder of the project. Any other figure of the readiness probe refuses nothing.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ probe }: { readonly probe: Pick<ReadinessProbe, "canWrite"> | null }): NoPlace | null => {
    if (probe === null) return { probed: false, cannotWrite: [] };
    const { project, stateFolder } = probe.canWrite;
    return project && stateFolder ? null : { probed: true, cannotWrite: [...(project ? [] : ["project"] as const), ...(stateFolder ? [] : ["state-folder"] as const)] };
  },
});

// ---- what the brief itself says

interface OfBrief {
  readonly brief: Brief;
}
type OfTask = { readonly task: string };
const taskOf = ({ task, notUnderstood }: Brief): string | null => task ?? notUnderstood.task;

export const noStartWithoutArtifact = refuses({
  name: "no-start-without-artifact",
  decides: "An agent starts with a brief that names the file that will show its work, or says why there is none.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief }: OfBrief): OfTask | null => (brief.artifact === null ? { task: taskOf(brief) ?? "" } : null),
});

/** Whether a path lies under a folder. Both are whole, with no `..` and no link in them. */
const isUnder = (path: string, folder: string): boolean => path.startsWith(folder.endsWith("/") ? folder : `${folder}/`);

interface ArtifactPlace extends OfBrief {
  /** Where the artifact's path leads from the project's folder. Null where the brief names none. */
  readonly leadsTo: string | null;
  readonly project: string;
}
type Outside = { readonly artifact: string; readonly leadsTo: string; readonly project: string };
export const noStartWithArtifactOutside = refuses({
  name: "no-start-with-artifact-outside",
  decides: "The artifact a brief names lies in the project's folder, where bionic can see whether it was written.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief, leadsTo, project }: ArtifactPlace): Outside | null => {
    if (brief.artifact === null || "none" in brief.artifact || leadsTo === null || isUnder(leadsTo, project)) return null;
    return { artifact: brief.artifact.path, leadsTo, project };
  },
});

type Stated = { readonly stated: string };
export const noStartWithoutDuration = refuses({
  name: "no-start-without-duration",
  decides: "An agent starts with a brief that says how long the work may take, in words that give one span of time.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief }: OfBrief): Stated | null => (brief.minutes === null ? { stated: brief.notUnderstood.minutes ?? "" } : null),
});

type NotPaths = { readonly notPaths: readonly string[] };
export const noStartWithFilesNotUnderstood = refuses({
  name: "no-start-with-files-not-understood",
  decides: "Each entry of a brief's list of files is a path, and a list for no file says so: an agent could not be held to what is no path.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief }: OfBrief): NotPaths | null => (brief.notUnderstood.files === null ? null : { notPaths: brief.notUnderstood.files }),
});
export const noAddedFilesNotUnderstood = refuses({
  name: "no-added-files-not-understood",
  decides: "An agent is given more files only where each that is named is a path.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ notPaths }: { readonly notPaths: readonly string[] }): NotPaths | null => (notPaths.length === 0 ? null : { notPaths }),
});

// ---- whose task it is

/** What is asked of a plan here. */
interface PlanTasks {
  readonly tasks: Pick<Plan["tasks"], "has" | "keys">;
}
/**
 * The tasks a name is of: the task whose id it is, and each whose id it ends with after a `-`. The name of an agent that is started again
 * for a task has `-r` and a number after that.
 */
export function tasksOfName(name: string, { tasks }: PlanTasks): readonly TaskId[] {
  const first = name.replace(/-r[0-9]+$/, "");
  return [...tasks.keys()].filter((task) => first === task || first.endsWith(`-${task}`));
}

interface StartUnderName extends OfBrief {
  /** The name the call gives the agent. */
  readonly name: string | null;
  /** The plan of the session's run. Null where it works on none. */
  readonly plan: PlanTasks | null;
}
/** The task an agent is started for: the one its brief names, else the one its name is of. A prototype is for none. */
export function taskOfStart({ brief, name, plan }: StartUnderName): TaskId | null {
  if (brief.isPrototype || plan === null) return null;
  if (taskOf(brief) !== null) return brief.task !== null && plan.tasks.has(brief.task) ? brief.task : null;
  const [only, ...others] = name === null ? [] : tasksOfName(name, plan);
  return only === undefined || others.length > 0 ? null : only;
}

type NoTask = { readonly task: string; readonly tasks: readonly string[] };
function noTask(task: string, plan: PlanTasks): NoTask | null {
  const tasks: readonly string[] = [...plan.tasks.keys()];
  return tasks.includes(task) ? null : { task, tasks };
}
export const noStartForUnknownTask = refuses({
  name: "no-start-for-unknown-task",
  decides: "The task a brief names is one of the plan's.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief, plan }: Omit<StartUnderName, "name">): NoTask | null => {
    const task = taskOf(brief);
    return task === null || plan === null || brief.isPrototype ? null : noTask(task, plan);
  },
});
export const noBriefForUnknownTask = refuses({
  name: "no-brief-for-unknown-task",
  decides: "A brief is made for a task of the plan and for nothing else.",
  appliesTo: "tool", override: "never", measuredAfresh: [],
  decide: ({ task, plan }: { readonly task: string; readonly plan: PlanTasks }): NoTask | null => noTask(task, plan),
});

type OfSeveral = { readonly name: string; readonly tasks: readonly string[] };
export const noStartUnderNameOfSeveralTasks = refuses({
  name: "no-start-under-name-of-several-tasks",
  decides: "Where an agent's name fits more than one task of the plan, its brief says which of them it is for.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief, name, plan }: StartUnderName): OfSeveral | null => {
    if (name === null || plan === null || brief.isPrototype || taskOf(brief) !== null) return null;
    const tasks = tasksOfName(name, plan);
    return tasks.length > 1 ? { name, tasks } : null;
  },
});

type OfAnother = { readonly name: string; readonly task: string; readonly ofName: readonly string[] };
export const noStartUnderNameOfAnotherTask = refuses({
  name: "no-start-under-name-of-another-task",
  decides: "An agent's name and its brief are of one task. A name that is of no task goes with any.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief, name, plan }: StartUnderName): OfAnother | null => {
    const { task } = brief;
    if (name === null || plan === null || task === null || brief.isPrototype || !plan.tasks.has(task)) return null;
    const ofName = tasksOfName(name, plan);
    return ofName.length === 0 || ofName.includes(task) ? null : { name, task, ofName };
  },
});
export const noBriefUnderNameNotOfItsTask = refuses({
  name: "no-brief-under-name-not-of-its-task",
  decides: "A brief is made under a name of its own task, so that the agent that gets it is known for that task's.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ name, task, plan }: { readonly name: string; readonly task: TaskId; readonly plan: PlanTasks }): OfAnother | null => {
    const ofName = tasksOfName(name, plan);
    return ofName.includes(task) ? null : { name, task, ofName };
  },
});

// ---- the brief bionic made for the task

interface BriefOfStart {
  /** What `taskOfStart` gives. */
  readonly task: TaskId | null;
  readonly name: string | null;
  readonly isPrototype: boolean;
  /** The brief the first line of the call's text names, as it stands there. Null where it names none. */
  readonly named: string | null;
  /** That brief as the run's record has it. Null where bionic made none there. */
  readonly made: { readonly task: TaskId; readonly name: string; readonly digest: Digest } | null;
  /** The digest of the file as it stands now. Null where there is none that can be read. */
  readonly found: Digest | null;
}
type NoBrief = { readonly task: string; readonly named: string; readonly why: "names-none" | "not-made-by-bionic" | "gone" };
export const noStartWithoutItsBrief = refuses({
  name: "no-start-without-its-brief",
  decides: "An agent starts for a task with a brief bionic made, named on the first line of the call, and no start names a brief that bionic did not make.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ task, isPrototype, named, made, found }: BriefOfStart): NoBrief | null => {
    if (isPrototype || (task === null && named === null)) return null;
    const why = named === null ? "names-none" : made === null ? "not-made-by-bionic" : found === null ? "gone" : null;
    return why === null ? null : { task: task ?? "", named: named ?? "", why };
  },
});
type Named = { readonly named: string };
export const noStartWithChangedBrief = refuses({
  name: "no-start-with-changed-brief",
  decides: "An agent starts with a brief that stands as bionic made it.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ isPrototype, named, made, found }: BriefOfStart): Named | null =>
    (isPrototype || named === null || made === null || found === null || found === made.digest ? null : { named }),
});
type MadeFor = { readonly named: string; readonly madeFor: string; readonly ofTask: string; readonly name: string; readonly task: string };
export const noStartWithBriefOfAnother = refuses({
  name: "no-start-with-brief-of-another",
  decides: "An agent starts with the brief made under its own name and for its own task.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ task, name, isPrototype, named, made, found }: BriefOfStart): MadeFor | null => {
    if (isPrototype || named === null || made === null || found !== made.digest) return null;
    return made.name === name && (task === null || made.task === task) ? null : { named, madeFor: made.name, ofTask: made.task, name: name ?? "", task: task ?? "" };
  },
});

// ---- what was searched for before something new is built

/** The kinds of task that build something which may stand already. */
const BUILDS: readonly TaskKind[] = ["build", "test", "correction"];
/** Whether words say what was searched for, where, and what came of it. The form's own placeholders say nothing. */
export function saysWhatWasReused(words: string): boolean {
  const [, pattern = "", places = "", outcome = ""] = /^searched '(.*)' in (.*) · (?:reused|none fits:) (.*)$/.exec(words) ?? [];
  return [pattern, places, outcome].every((part) => /[A-Za-z0-9]/.test(part)) && !/<(?:pattern|paths|site|why)>/.test(words) && !/^none\.?$/.test(outcome);
}
type Searched = { readonly task: string; readonly stated: string };
export const noStartWithoutSearchForReuse = refuses({
  name: "no-start-without-search-for-reuse",
  decides: "A task that builds something starts with a brief that says what was searched for, where, and what is reused or why nothing fits.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ task, kind, brief }: OfBrief & { readonly task: TaskId | null; readonly kind: TaskKind | null }): Searched | null =>
    (task === null || kind === null || !BUILDS.includes(kind) || saysWhatWasReused(brief.reuse ?? "") ? null : { task, stated: brief.reuse ?? "" }),
});

// ---- a prototype, which answers a question of the design and is thrown away

export const noPrototypeForTask = refuses({
  name: "no-prototype-for-task",
  decides: "A prototype is for no task of the plan: nothing it writes is released, so no task is done by it.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief }: OfBrief): OfTask | null => {
    const task = taskOf(brief);
    return brief.isPrototype && task !== null ? { task } : null;
  },
});

interface PrototypePlace extends OfBrief {
  readonly name: string | null;
  /** The worktree at the path the brief gives. Null where there is none there. */
  readonly worktree: Pick<TaskWorktree, "agentName"> | null;
}
type NotItsOwn = { readonly given: string; readonly name: string; readonly madeFor: string; readonly isWorktree: boolean };
export const noPrototypeWithoutItsWorktree = refuses({
  name: "no-prototype-without-its-worktree",
  decides: "The worktree a prototype's brief names was made for that agent, so that nothing it writes there reaches a branch that lands.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief, name, worktree }: PrototypePlace): NotItsOwn | null => {
    if (!brief.isPrototype || brief.worktree === null || (name !== null && worktree?.agentName === name)) return null;
    return { given: brief.worktree, name: name ?? "", madeFor: worktree?.agentName ?? "", isWorktree: worktree !== null };
  },
});

interface PrototypeFiles extends OfBrief {
  /** Each of the brief's files: where its path leads, and whether git tracks it or anything under it. */
  readonly files: readonly { readonly path: string; readonly leadsTo: string; readonly isTracked: boolean }[];
  readonly recordFolder: string;
  /** Where the path of the brief's worktree leads. Null where it names none. */
  readonly worktreeFolder: string | null;
}
type WhereItShips = { readonly tracked: readonly string[]; readonly outside: readonly string[] };
export const noPrototypeWriteWhereItShips = refuses({
  name: "no-prototype-write-where-it-ships",
  decides: "A prototype writes only records and files of its own worktree, and never a file git tracks.",
  appliesTo: "agent-start", override: "never", measuredAfresh: [],
  decide: ({ brief, files, recordFolder, worktreeFolder }: PrototypeFiles): WhereItShips | null => {
    if (!brief.isPrototype) return null;
    const isIn = (path: string): boolean => isUnder(path, recordFolder) || (worktreeFolder !== null && isUnder(path, worktreeFolder));
    const tracked = files.filter(({ isTracked }) => isTracked).map(({ path }) => path);
    const outside = files.filter(({ leadsTo, isTracked }) => !isTracked && !isIn(leadsTo)).map(({ path }) => path);
    return tracked.length + outside.length === 0 ? null : { tracked, outside };
  },
});

// ---- making a brief from a task of the plan

type AtPath = { readonly path: string };
export const noBriefOverAnotherDocument = refuses({
  name: "no-brief-over-another-document",
  decides: "A file that stands where a brief is to be and was not made as that brief is kept as it is.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ path, standing }: AtPath & { readonly standing: "nothing" | "this-brief" | "another" }): AtPath | null => (standing === "another" ? { path } : null),
});

interface TaskSection {
  readonly task: TaskId;
  /** What the plan says of the task under its own heading. Null where there is no such heading. */
  readonly section: string | null;
}
interface SectionAsApproved extends TaskSection {
  /** The same at the plan's approval, or as the task was added after it. Null where neither was. */
  readonly approved: Pick<TaskSection, "section"> | null;
}
export const noBriefFromChangedSection = refuses({
  name: "no-brief-from-changed-section",
  decides: "A brief is made from what the plan said of the task when it was approved, or when the task was added after that.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ task, section, approved }: SectionAsApproved): OfTask | null => (approved === null || approved.section === section ? null : { task }),
});
type Typed = { readonly task: string; readonly labels: readonly string[] };
export const noLabelInTaskSection = refuses({
  name: "no-label-in-task-section",
  decides: "What a plan says of a task has none of the labels bionic writes into a brief itself, which would answer one question twice.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ task, section }: TaskSection): Typed | null => {
    const labels = labelsTyped(section ?? "");
    return labels.length === 0 ? null : { task, labels };
  },
});
type Tools = { readonly task: string; readonly tools: readonly string[] };
export const noBriefNamingUnknownTool = refuses({
  name: "no-brief-naming-unknown-tool",
  decides: "A brief names no tool of bionic's that bionic does not have.",
  appliesTo: "tool", override: "allowed", measuredAfresh: [],
  decide: ({ task, named, tools }: { readonly task: TaskId; readonly named: readonly string[]; readonly tools: ReadonlySet<string> }): Tools | null => {
    const unknown = [...new Set(named)].filter((tool) => !tools.has(tool));
    return unknown.length === 0 ? null : { task, tools: unknown };
  },
});

// ---- what the agent owes at its end

interface TurnEnd {
  readonly entry: AgentEntry;
  /** Whether the agent was sent back once for what it owes. Each of these rules holds an agent once, and then lets it end. */
  readonly heldBefore: boolean;
}
type Owes = { readonly artifact: string; readonly because: NotDelivered };
export const noTurnEndBeforeDelivery = refuses({
  name: "no-turn-end-before-delivery",
  decides: "An agent's turn does not end while its artifact is owed. The agent is held once for it and no more.",
  appliesTo: "agent-turn-end", override: "never", measuredAfresh: [],
  decide: ({ entry, heldBefore, delivery }: TurnEnd & { readonly delivery: Delivery }): Owes | null =>
    (heldBefore || !isOpen(entry) || delivery.is !== "owed" ? null : { artifact: delivery.artifact ?? "", because: delivery.because }),
});

const plain = (path: string): string => trimmed(path).replace(/^\.\//, "").replace(/\/$/, "");
/** A folder that is named stands for all that is in it. */
const isAmong = (file: string, named: readonly string[]): boolean => named.map(plain).some((one) => one !== "" && (file === one || isUnder(file, one)));
interface Changed extends TurnEnd {
  readonly brief: Brief;
  /** The files the worktree's branch changed since the commit it began at, from the project's folder. Null where git could not be asked. */
  readonly changed: readonly string[] | null;
}
type Undeclared = { readonly files: readonly string[] };
export const noTurnEndWithUndeclaredFiles = refuses({
  name: "no-turn-end-with-undeclared-files",
  decides: "An agent's turn does not end while its branch changes a file it was not given. The agent is held once for it, and never where its brief names no file.",
  appliesTo: "agent-turn-end", override: "never", measuredAfresh: [],
  decide: ({ entry, heldBefore, brief, changed }: Changed): Undeclared | null => {
    const given = [...brief.files, ...filesAdded(entry)];
    if (heldBefore || changed === null || given.length === 0) return null;
    const files = changed.filter((file) => !isAmong(file, given));
    return files.length === 0 ? null : { files };
  },
});

export const briefRules = [
  noStartWhereNothingCanBeWritten, noStartWithoutArtifact, noStartWithArtifactOutside, noStartWithoutDuration, noStartWithFilesNotUnderstood, noAddedFilesNotUnderstood,
  noStartForUnknownTask, noBriefForUnknownTask, noStartUnderNameOfSeveralTasks, noStartUnderNameOfAnotherTask, noBriefUnderNameNotOfItsTask,
  noStartWithoutItsBrief, noStartWithChangedBrief, noStartWithBriefOfAnother, noStartWithoutSearchForReuse,
  noPrototypeForTask, noPrototypeWithoutItsWorktree, noPrototypeWriteWhereItShips,
  noBriefOverAnotherDocument, noBriefFromChangedSection, noLabelInTaskSection, noBriefNamingUnknownTool,
  noTurnEndBeforeDelivery, noTurnEndWithUndeclaredFiles,
] as const;
