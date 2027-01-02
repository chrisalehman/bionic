// The code host of a test: a bare repository under the run's folder, and a clone whose one remote it is. A test that pushes, lands,
// releases or opens a pull request takes its host from here, so that nothing it does can reach a host on the network.
import { spawnSync } from "node:child_process";
import { mkdtempSync, realpathSync, unlinkSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

export interface Host {
  /** The repository that stands for the host. */
  readonly bare: string;
  /** A clone of it, on the branch `main` with one commit, which the host has too. */
  readonly clone: string;
}

/** What git prints in a folder. A command that fails ends the test, with git's own words. */
export function git(folder: string, ...words: readonly string[]): string {
  const ran = spawnSync("git", words, { cwd: folder, encoding: "utf8" });
  if (ran.status !== 0) throw new Error(`git ${words.join(" ")}: ${ran.error?.message ?? ran.stderr}`);
  return ran.stdout.trim();
}

/** git then knows the commit and refuses whoever asks which files it holds. */
export function losesTheFilesOf(project: string, commit: string): void {
  const tree = git(project, "rev-parse", `${commit}^{tree}`);
  unlinkSync(join(project, ".git/objects", tree.slice(0, 2), tree.slice(2)));
}

export function codeHost(): Host {
  const place = realpathSync(mkdtempSync(join(tmpdir(), "host-")));
  const [bare, clone] = [join(place, "host.git"), join(place, "clone")];
  git(place, "init", "-q", "--bare", "--initial-branch=main", bare);
  git(place, "clone", "-q", bare, clone);
  git(clone, "config", "user.name", "A Test");
  git(clone, "config", "user.email", "test@example.invalid");
  git(clone, "commit", "-q", "--allow-empty", "-m", "the first commit");
  git(clone, "push", "-q", "origin", "main");
  return { bare, clone };
}
