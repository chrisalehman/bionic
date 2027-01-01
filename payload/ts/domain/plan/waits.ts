// What each task of a plan waits for, and what follows from that: the tasks that would wait for each other in a circle. A task waits for
// what its cell names, and by its kind for more. Each is a function over the plan alone.
import type { TaskId } from "../../core/ids.ts";
import { isCode, sharedBy, writesCode } from "./files.ts";
import { PLAN, RELEASE, STEP_OF_THE_DOCUMENTS, STEP_OF_THE_REVIEWS } from "./steps.ts";
import type { Dependency, Plan, Task, TaskKind } from "./types.ts";

/** What a task waits for before it may start. By its kind it may wait too for the code, each other task that writes some, and for the merge. */
export type WaitsFor = Dependency | { readonly on: "code" | "merge" };
export interface Wait {
  readonly on: WaitsFor;
  /** Whether its own cell names it. What is left follows from its kind. */
  readonly isStated: boolean;
  /** The tasks of the plan it is for. The wait for the earlier steps names none, since it goes by the steps and not by a list. */
  readonly tasks: readonly TaskId[];
}

const APPROVED_PLAN: WaitsFor = { on: "approval", name: PLAN };
const APPROVED_RELEASE: WaitsFor = { on: "approval", name: RELEASE };
/** The document the release is made with. */
export const isRelease = ({ kind, step }: Task): boolean => kind === "document" && step >= STEP_OF_THE_DOCUMENTS;

const isSame = (one: WaitsFor, other: WaitsFor): boolean =>
  one.on === other.on && ("task" in one ? "task" in other && one.task === other.task : !("name" in one) || ("name" in other && one.name === other.name));
/** A review that answers whether the evidence holds reads what the walks and the tests left. One that is dealt no question by name answers them all. */
const readsEvidence = (task: Task): boolean => task.kind === "review" && (task.questions === null || task.questions.includes("evidence"));

/** What the kind of a task makes it wait for, in the order it is told. */
function byKind(task: Task, { header, tasks }: Plan): readonly WaitsFor[] {
  const all = [...tasks.values()];
  const each = (which: (other: Task) => boolean): readonly WaitsFor[] => all.filter(which).map(({ id }) => ({ on: "task", task: id }));
  switch (task.kind) {
    case "build": case "prototype": return [APPROVED_PLAN];
    // A test after the reviews is the last look at what they left.
    case "test": return task.step >= STEP_OF_THE_REVIEWS ? [APPROVED_PLAN, { on: "reviews" }, { on: "code" }] : [APPROVED_PLAN, { on: "code" }];
    case "verify": case "walk": case "document": return [APPROVED_PLAN, { on: "code" }];
    case "review": {
      const evidence = !readsEvidence(task) ? [] : [
        ...(writesCode(task) ? [] : each(({ kind, step }) => kind === "test" && step < task.step)),
        ...each(({ kind }) => kind === "walk"),
      ];
      return [APPROVED_PLAN, { on: "code" }, ...evidence];
    }
    case "integrate": return [
      ...(header.fullTestRuns?.when === "never" ? [] : [{ on: "full-test-run" } as const]), { on: "reviews" }, { on: "code" },
      ...(all.some(isRelease) ? [APPROVED_RELEASE] : []), { on: "earlier-steps" },
    ];
    case "close-out": return [{ on: "merge" }, { on: "earlier-steps" }];
    case "correction": return [{ on: "merge" }];
  }
}

/** The kinds that wait for the code themselves. Of two of them at one step neither waits for the other. */
const WAIT_FOR_CODE: ReadonlySet<TaskKind> = new Set<TaskKind>(["test", "verify", "walk", "document", "integrate"]);
/** The other tasks a wait is for. */
function tasksOf(wait: WaitsFor, task: Task, { tasks }: Plan): readonly TaskId[] {
  if (wait.on === "task") return [wait.task];
  const isFor = (other: Task): boolean => {
    switch (wait.on) {
      case "reviews": return other.kind === "review";
      case "merge": return other.kind === "integrate";
      case "full-test-run": return other.kind === "verify" || other.kind === "test";
      // A correction stands after the merge, so only another and a later step wait for it unasked.
      case "code": return writesCode(other) && (other.step < task.step || !WAIT_FOR_CODE.has(other.kind)) && (other.kind !== "correction" || task.kind === "correction" || other.step < task.step);
      case "approval": case "outside": case "earlier-steps": return false;
    }
  };
  return [...tasks.values()].filter((other) => other.id !== task.id && isFor(other)).map(({ id }) => id);
}

/** What every task waits for: first what its cell names, in that order, then what its kind adds. */
export function waitsOf(plan: Plan): ReadonlyMap<TaskId, readonly Wait[]> {
  return new Map([...plan.tasks.values()].map((task) => {
    const implied = byKind(task, plan).filter((one) => !task.needs.some((stated) => isSame(stated, one)));
    const all = [...task.needs.map((on) => ({ on, isStated: true })), ...implied.map((on) => ({ on, isStated: false }))];
    return [task.id, all.map((wait) => ({ ...wait, tasks: tasksOf(wait.on, task, plan) }))];
  }));
}

/** Whether two tasks write a file git cannot merge, so that one has to wait for the other whatever the plan says. */
const cannotMerge = (one: Task, other: Task): boolean => sharedBy(one.files, other.files).some((pair) => pair.some(({ mergeable }) => !mergeable));

/** How far the tasks of a run are. Those not named are not begun. */
export interface Progress {
  readonly begun: readonly TaskId[];
  /** In the order they landed. */
  readonly landed: readonly TaskId[];
  readonly dropped: readonly TaskId[];
}

/** Each list of tasks that wait for each other in a circle, so that none can ever start, by the first of them. A task that waits for itself is one. */
export function circlesIn(plan: Plan, { begun, landed, dropped }: Progress): readonly (readonly TaskId[])[] {
  const past = new Set([...begun, ...landed, ...dropped]);
  const waiting = [...plan.tasks.values()].filter(({ id }) => !past.has(id));
  const waits = waitsOf(plan);
  const before = new Map(waiting.map((task, at) => {
    // A review reads the code as it is when it starts, so it waits for no one task of those that write it.
    const named = (waits.get(task.id) ?? []).flatMap(({ on, tasks }) => (on.on === "code" && task.kind === "review" ? [] : tasks));
    // Of two tasks with a file git cannot merge, the later in the table waits for the earlier.
    const held = waiting.slice(0, at).filter((other) => cannotMerge(task, other));
    return [task.id, new Set([...named, ...held.map(({ id }) => id)])];
  }));
  const reached = new Map(waiting.map(({ id }) => [id, reachedFrom(id, before)]));
  const order = waiting.map(({ id }) => id);
  return order.flatMap((id) => {
    const circle = order.filter((other) => reached.get(id)?.has(other) === true && reached.get(other)?.has(id) === true);
    return circle[0] === id ? [circle] : [];
  });
}
/** Every task a task waits for, at once or through others. */
export function reachedFrom(id: TaskId, before: ReadonlyMap<TaskId, ReadonlySet<TaskId>>): ReadonlySet<TaskId> {
  const reached = new Set<TaskId>();
  const next = [...(before.get(id) ?? [])];
  for (let one = next.pop(); one !== undefined; one = next.pop()) {
    if (reached.has(one) || !before.has(one)) continue;
    reached.add(one);
    next.push(...(before.get(one) ?? []));
  }
  return reached;
}

/** The lists every test writes a line of. Two tasks that share one of them alone have no reason of their own to wait. */
const LISTS_OF_TESTS: ReadonlySet<string> = new Set(["tests/CENSUS.md", "tests/timing.tsv"]);
/** The waits for a task by its id where both write one file of the program, and git could merge the file, so that they might have worked at once. */
export function waitsOnSharedFiles(plan: Plan): readonly { readonly task: Task; readonly waitsFor: TaskId }[] {
  const ofProgram = ({ files }: Task) => files.filter((file) => isCode(file) && !LISTS_OF_TESTS.has(file.path));
  const waits = waitsOf(plan);
  return [...plan.tasks.values()].flatMap((task) => (waits.get(task.id) ?? []).flatMap(({ on }) => {
    const other = on.on === "task" ? plan.tasks.get(on.task) : undefined;
    if (other === undefined || cannotMerge(task, other)) return [];
    return sharedBy(ofProgram(task), ofProgram(other)).length > 0 ? [{ task, waitsFor: other.id }] : [];
  }));
}
