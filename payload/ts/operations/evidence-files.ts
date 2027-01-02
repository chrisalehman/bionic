// What is known of the files that are given as evidence: each by the one path everything of bionic's keeps it under, with what it says,
// the commit it names, and the walks of a plan that no such file was recorded for.
import type { TaskId } from "../core/ids.ts";
import { pathIn } from "../core/text/paths.ts";
import type { EvidenceFile, GivenEvidence } from "../domain/evidence/rules.ts";
import { walksStillOwed } from "../domain/evidence/walks.ts";
import { commitsSinceOf, type ProseOfProject } from "../domain/landing/changed-paths.ts";
import type { Plan } from "../domain/plan/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import type { RunState } from "../domain/run/types.ts";
import { isOver } from "../domain/steps/questions.ts";
import { readAnyText } from "../system/files.ts";
import { type Commit, COMMANDS, type GitCommand } from "../system/git.ts";
import { holds, resolved, standing } from "../system/paths.ts";
import { type Checkout, known } from "./checkout.ts";
import { askInTime } from "./git-answers.ts";
import { documentsOf, pointedFrom } from "./plan-written.ts";

/** What the rules on a file of evidence ask, and the file's own path, with every link followed: an entry names it by this one. */
export interface FoundEvidence extends EvidenceFile {
  readonly at: string;
  /** What is judged of it, which was read once. Null where it is absent, or a link that leads to no file. */
  readonly text: string | null;
}
/** Where a path of evidence leads, which is named from the folder of documents or by the whole of it. */
const placeOf = (path: string, project: Pick<Checkout, "main">): string => pathIn(documentsOf(project), path);

/** A file as a call gives it. It throws where the disk does not say where it is. */
export async function evidenceFileAt(path: string, project: Pick<Checkout, "main">): Promise<FoundEvidence> {
  const place = placeOf(path, project);
  const at = known(resolved(place));
  const records = known(resolved(pathIn(documentsOf(project), "record")));
  const read = await readAnyText(at);
  const text = read.ok ? read.value : null;
  return {
    path, at, text, is: known(standing(place))?.isSymbolicLink() === true ? "link" : text === null ? "absent" : "file",
    inARecordFolder: at !== records && holds(records, at), recordFolders: records,
  };
}

/** The walks the plan asks for that no walk of the run was recorded for. The files of a task are named as anything a plan points to. */
export const walksOwed = (plan: Pick<Plan, "tasks">, run: Pick<RunState, "walks" | "tasks">, project: Pick<Checkout, "main">): readonly TaskId[] =>
  walksStillOwed(plan, { walks: run.walks, isOver: (task) => isOver(stateOfTask(run, task).is), placeOf: (named) => known(resolved(pointedFrom(named, project))) });

// ---- the commit a file of evidence names

/** A branch, and the commit it is at. */
export interface HeadOfBranch {
  readonly main: string;
  readonly branch: string;
  readonly head: Commit;
  readonly prose: ProseOfProject;
}
/** The commit as the rules take it, and the one git knows by that name. Null where git knows none. */
export interface NamedCommit extends Pick<GivenEvidence, "commit" | "between"> {
  readonly found: Commit | null;
}
/** A commit is named by its id or the beginning of it. Any other word git takes for a name could mean another commit tomorrow. */
const IS_AN_ID = /^[0-9a-f]{5,}$/i;
/** What lies between a commit that a file names and the head of the branch. It throws where git cannot be asked. */
export async function commitNamed(written: string, { main, branch, head, prose }: HeadOfBranch): Promise<NamedCommit> {
  const found = IS_AN_ID.test(written) ? await told(COMMANDS.commitAt(main, { name: written })) : null;
  if (found === null || !await told(COMMANDS.isHeldBy(main, { commit: found, by: head }))) return { commit: found ?? written, between: "another-branch", found };
  const since = found === head ? [] : commitsSinceOf(await told(COMMANDS.changesSince(main, { branch, since: found })), prose);
  return { commit: found, between: since.every(({ changes }) => changes === "prose") ? "no-code" : "code", found };
}
async function told<Gives>(command: GitCommand<Gives>): Promise<Gives> {
  const answer = await askInTime(command);
  if (!answer.ok) throw new Error(`git did not say what the evidence is of: ${answer.error.why}`);
  return answer.value;
}
