// The files a reviewer was told to write, and the pages among them that hold a review nobody recorded.
import { digestOf } from "../core/text/digest.ts";
import type { UnrecordedReview } from "../domain/admission/start-rules.ts";
import { agentName, filesAdded } from "../domain/agents/entries.ts";
import type { AgentEntry, Brief } from "../domain/agents/types.ts";
import { waitsToBeRecorded } from "../domain/evidence/reading-asked.ts";
import { questionsOf } from "../domain/plan/readers.ts";
import type { Plan, ReviewQuestion, Task } from "../domain/plan/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import type { RunState } from "../domain/run/types.ts";
import { readReviewPage } from "../formats/documents/review-page.ts";
import { REVIEW_QUESTIONS } from "../formats/documents/tasks-table.ts";
import { readBytes } from "../system/files.ts";
import { resolved } from "../system/paths.ts";
import type { Store } from "../system/store.ts";
import { known } from "./checkout.ts";
import { pointedFrom } from "./plan-written.ts";
import { briefOf } from "./seen.ts";

interface PlanOfProject {
  readonly plan: Plan;
  /** The folder of the main checkout. */
  readonly main: string;
}
const filesOfTask = ({ artifact, files }: Pick<Task, "artifact" | "files">): readonly string[] => [...(artifact === null ? [] : [artifact]), ...files.map(({ path }) => path)];
/** Each path once, whole and with its links followed, so one file has one path. */
const whole = (paths: readonly string[], main: string): readonly string[] => [...new Set(paths.map((path) => known(resolved(pointedFrom(path, { main })))))];

/** The files that the task of an agent, its brief and the additions to it name. */
export function filesOfAReviewer(entry: AgentEntry, brief: Brief | null, { plan, main }: PlanOfProject): readonly string[] {
  const task = entry.task === null ? undefined : plan.tasks.get(entry.task);
  const artifact = brief?.artifact !== null && brief?.artifact !== undefined && "path" in brief.artifact ? [brief.artifact.path] : [];
  return whole([...artifact, ...brief?.files ?? [], ...filesAdded(entry), ...(task === undefined ? [] : filesOfTask(task))], main);
}
/** Null for an agent that was given none. It throws for a brief that cannot be read: what its agent was asked is then not known. */
export async function briefOfReviewer(entry: AgentEntry, store: Store): Promise<Brief | null> {
  const brief = await briefOf(entry, store);
  if (brief === null && entry.brief !== null) throw new Error(`the brief of ${agentName(entry)} cannot be read`);
  return brief;
}

/** A page that holds its result and is not in the record as it now is. */
export interface UnrecordedReading extends UnrecordedReview {
  /** The agent that was asked for it. Empty where none is known. */
  readonly reviewer: string;
}
/**
 * For each question of the reviews the page that waits to be recorded, where one does. Asked are the pages it was recorded from and those
 * the agents of its tasks under way were told to write. It throws where one of them stands there and cannot be read.
 */
export async function unrecordedReadings({ run, plan, main }: PlanOfProject & { readonly run: RunState }, agents: readonly AgentEntry[], store: Store): Promise<readonly UnrecordedReading[]> {
  const found = await Promise.all(REVIEW_QUESTIONS.map(async (question): Promise<readonly UnrecordedReading[]> => {
    const tasks = [...plan.tasks.values()].filter((task) => task.kind === "review" && questionsOf(task).includes(question) && "started" in stateOfTask(run, task.id));
    const readers = agents.filter((entry) => tasks.some(({ id }) => id === entry.task));
    const told = await Promise.all(readers.map(async (entry) => filesOfAReviewer(entry, await briefOfReviewer(entry, store), { plan, main })));
    const files = new Set([...run.reviews.filter((one) => one.question === question).map(({ file }) => file), ...whole(tasks.flatMap(filesOfTask), main), ...told.flat()]);
    for (const file of files) {
      if (!await isToRecord(file, question, run)) continue;
      const last = readers.at(-1);
      return [{ question, file, reviewer: last === undefined ? "" : agentName(last) }];
    }
    return [];
  }));
  return found.flat();
}
async function isToRecord(file: string, question: ReviewQuestion, { reviews }: RunState): Promise<boolean> {
  const contents = await readBytes(file);
  if (!contents.ok) throw new Error(`${file} was not read: ${contents.error.code}`);
  if (contents.value === null) return false;
  const digest = digestOf(contents.value);
  const page = readReviewPage(contents, digest);
  const last = page.ok && page.value.found ? page.value.value.at(-1) : undefined;
  return last !== undefined && waitsToBeRecorded({ ...last, digest }, question, reviews.filter((one) => one.file === file));
}
