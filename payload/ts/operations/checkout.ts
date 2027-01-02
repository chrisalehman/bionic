// Where a project's files stand: the project itself as its store is found by, its main checkout, and the worktree a path lies in. It is
// told by what stands on the disk, so no git is started for it.
import { type Result, succeeded } from "../core/result.ts";
import { folderOf, nameIn, pathIn } from "../core/text/paths.ts";
import { type Environment, type NoFolder, readEnvironment } from "../system/environment.ts";
import { gitFolderAt, gitFolderOver, repositoryOver, resolved, standing, type Unread } from "../system/paths.ts";
import type { Project } from "../system/store.ts";

/** The project Claude Code was started in. */
export function projectOf({ project, claudeHome }: Pick<Environment, "project" | "claudeHome">): Result<Project, NoFolder> {
  if (!project.ok) return project;
  return claudeHome.ok ? succeeded({ folder: project.value, gitFolder: gitFolderOver(project.value), claudeHome: claudeHome.value }) : claudeHome;
}

/** The same, for who can do nothing without it. */
export function projectHere(environment: Parameters<typeof projectOf>[0] = readEnvironment()): Project {
  const project = projectOf(environment);
  if (!project.ok) throw new Error(`the project's folder is not known: ${project.error.name} is ${project.error.why}`);
  return project.value;
}

export interface Checkout {
  /** The folder of the main checkout. Where no folder holds one, as beside a bare repository, it is the project's own. */
  readonly main: string;
  /** The git folder its worktrees share. Null where it has none. */
  readonly gitFolder: string | null;
}
/** Fails where the disk does not say, since a rule that took a worktree for none would let a write into it through. */
export function checkoutOf(project: Project): Checkout {
  const [folder, gitFolder] = [known(resolved(project.folder)), known(project.gitFolder)];
  const isLinked = worktreeOf(folder, { main: "", gitFolder }) !== null;
  return { main: isLinked && gitFolder !== null && nameIn(gitFolder) === GIT ? folderOf(gitFolder) : folder, gitFolder };
}

/** That of the project Claude Code was started in. */
export function checkoutHere(environment: Pick<Environment, "project" | "claudeHome">): Checkout {
  const project = projectOf(environment);
  if (!project.ok) throw new Error(`the project is not known: ${project.error.name}`);
  return checkoutOf(project.value);
}

/** The worktree beside the main checkout in which a path lies, by its top, or null. The path is a resolved one. */
export function worktreeOf(path: string, { main, gitFolder }: Checkout): string | null {
  const isFile = known(standing(path))?.isDirectory() === false;
  for (let at = isFile ? folderOf(path) : path; ; at = folderOf(at)) {
    const top = known(repositoryOver(at));
    if (top === null) return null;
    // A repository may stand inside a worktree, and a file of it lies in both.
    if (top !== main && gitFolder !== null && isLinkedTo(gitFolder, top)) return top;
    if (top === folderOf(top)) return null;
    at = top;
  }
}

const GIT = ".git";
/** As the reading of a git folder says it of a `.git` that leads to none. */
const LEADS_NOWHERE = "not-git";
/** In a worktree `.git` is a file that says where its git folder is, and in a main checkout it is that folder. */
function isLinkedTo(gitFolder: string, top: string): boolean {
  if (known(standing(pathIn(top, GIT)))?.isFile() !== true) return false;
  const shared = gitFolderAt(top);
  return !shared.ok && shared.error.code === LEADS_NOWHERE ? false : known(shared) === gitFolder;
}

/** What the disk says, for who can do nothing without it. */
export function known<T>(found: Result<T, Unread>): T {
  if (!found.ok) throw new Error(`it cannot be told what stands at ${found.error.path}: ${found.error.code}`);
  return found.value;
}
