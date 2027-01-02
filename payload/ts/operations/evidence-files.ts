// What is known of the files that are given as evidence: each by the one path everything of bionic's keeps it under, with what it says,
// the commit it names, and the walks of a plan that no such file was recorded for. What every tool refuses of such a file stands here too.
import { consult } from "../core/consult.ts";
import type { TaskId } from "../core/ids.ts";
import { failed, type Result, succeeded } from "../core/result.ts";
import { pathIn } from "../core/text/paths.ts";
import { type EvidenceFile, evidenceFileIsNoLink, evidenceFileIsThere, evidenceFileStandsInARecordFolder, type GivenEvidence, type WorkingBranch, workingBranchHasACommit } from "../domain/evidence/rules.ts";
import { walksStillOwed } from "../domain/evidence/walks.ts";
import { commitsSinceOf, type ProseOfProject } from "../domain/landing/changed-paths.ts";
import type { Plan } from "../domain/plan/types.ts";
import { stateOfTask } from "../domain/report/work.ts";
import type { RunState } from "../domain/run/types.ts";
import { isOver } from "../domain/steps/questions.ts";
import { readAnyText } from "../system/files.ts";
import { type Commit, COMMANDS } from "../system/git.ts";
import { holds, resolved, standing } from "../system/paths.ts";
import { type Called, not, openedIn, type Said, type ToolAnswer } from "./caller.ts";
import { type Checkout, known } from "./checkout.ts";
import { toldByGit } from "./git-answers.ts";
import { tried } from "./kept.ts";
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

const OF_A_FILE = [evidenceFileIsNoLink, evidenceFileIsThere, evidenceFileStandsInARecordFolder] as const;
/** A file a call gives, where it may be evidence. Otherwise what the tool says. */
export async function evidenceGiven(path: string, project: Pick<Checkout, "main">, called: Pick<Called, "opened">): Promise<Result<FoundEvidence, readonly Said[]>> {
  const file = await evidenceFileAt(path, project);
  const refused = consult(OF_A_FILE, file, openedIn(OF_A_FILE, called), "never");
  return refused.length > 0 ? failed(refused) : succeeded(file);
}

const ON_A_BRANCH = [workingBranchHasACommit] as const;
/** The working branch and its head, which evidence is given for. Where the plan names none that has a commit, what the tool answers. */
export function workingHead({ branch, commit }: WorkingBranch): Result<{ readonly branch: string; readonly head: Commit }, ToolAnswer> {
  return branch === null || commit === null ? failed(not(...consult(ON_A_BRANCH, { branch, commit }, [], "never"))) : succeeded({ branch, head: commit });
}

/** What a tool is to do, or what it answers in its place. */
export type Judging<Ready> = Promise<Result<Ready, ToolAnswer>>;
/** What was judged of a call. Where something that it rests on could not be read, what the tool answers then, for nothing is recorded on a guess. */
export async function judged<Ready>(judging: Judging<Ready>): Judging<Ready> {
  const made = await tried(judging);
  return made.ok ? made.value : failed(not({ message: "evidence-not-judged", facts: { fault: made.error } }));
}

/** Where a file that a task names stands, as the place of a recorded file is kept. It is named as anything a plan points to. */
export const placeNamed = (named: string, project: Pick<Checkout, "main">): string => known(resolved(pointedFrom(named, project)));
/** The walks the plan asks for that no walk of the run was recorded for. */
export const walksOwed = (plan: Pick<Plan, "tasks">, run: Pick<RunState, "walks" | "tasks">, project: Pick<Checkout, "main">): readonly TaskId[] =>
  walksStillOwed(plan, { walks: run.walks, isOver: (task) => isOver(stateOfTask(run, task).is), placeOf: (named) => placeNamed(named, project) });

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
/** The commit that a word names. Null where git knows none by it. It throws where git cannot be asked. */
export const commitCalled = async (written: string, { main }: Pick<HeadOfBranch, "main">): Promise<Commit | null> => (IS_AN_ID.test(written) ? toldByGit(COMMANDS.commitAt(main, { name: written })) : null);
/** Whether a commit is one of those a head stands on. */
export const isInHistory = (commit: Commit, { main, head }: Pick<HeadOfBranch, "main" | "head">): Promise<boolean> => toldByGit(COMMANDS.isHeldBy(main, { commit, by: head }));
/** What a file of the project holds at a commit. Null where there is none at that path. It throws where git cannot be asked. */
export async function textAt(main: string, { commit, path }: { readonly commit: Commit; readonly path: string }): Promise<string | null> {
  const files = await toldByGit(COMMANDS.filesAt(main, { commit }));
  return files.includes(path) ? (await toldByGit(COMMANDS.fileAt(main, { commit, path }))).raw : null;
}
/** What lies between a commit that a file names and the head of the branch. */
export async function commitNamed(written: string, { main, branch, head, prose }: HeadOfBranch): Promise<NamedCommit> {
  const found = await commitCalled(written, { main });
  if (found === null || !await isInHistory(found, { main, head })) return { commit: found ?? written, between: "another-branch", found };
  const since = found === head ? [] : commitsSinceOf(await toldByGit(COMMANDS.changesSince(main, { branch, since: found })), prose);
  return { commit: found, between: since.every(({ changes }) => changes === "prose") ? "no-code" : "code", found };
}
