// What may stand in nothing that is published: a line of the private list, which is kept outside every checkout, and a path of this
// machine. The release check's own search reads all that a push would send since the last release: the files and their names, what was
// taken out again, each commit's message and people, and the tags. It names a find by numbers and ids, and no entry is ever shown.
import { spawnSync } from "node:child_process";
import { existsSync, mkdtempSync, readdirSync, readFileSync, realpathSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { dirname, join, resolve } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { PROGRAM, write } from "./program.ts";

const SCAN = join(ROOT, "tests/lib/name-scan.sh");

interface Ran {
  readonly code: number | null;
  readonly out: string;
}
function run(cwd: string, program: string, ...args: readonly string[]): Ran {
  // The range is the scan's own to choose: one that is handed down is that of some other check.
  const { BIONIC_CHECK_BASE: _base, BIONIC_CHECK_HEAD: _head, ...env } = process.env;
  const ran = spawnSync(program, args, { cwd, encoding: "utf8", env, maxBuffer: 1 << 26 });
  return { code: ran.status, out: ran.stdout };
}
function git(cwd: string, ...args: readonly string[]): string {
  const { code, out } = run(cwd, "git", ...args);
  if (code !== 0) throw new Error(`git ${args[0] ?? ""} ended with ${code} in ${cwd}`);
  return out.trim();
}

/** The list a tree that is in no repository brings with it. */
const BROUGHT = "private.list";
/** What the planting of a tree adds to it, which names this repository's own folder. */
const ADDED = `${PROGRAM}tsconfig.json`;
/** The private list a project's release check is given, or why there is none to read. */
export function privateList(root: string): { readonly at: string } | { readonly none: string } {
  const common = run(root, "git", "rev-parse", "--path-format=absolute", "--git-common-dir");
  if (common.code !== 0) return existsSync(join(root, BROUGHT)) ? { at: join(root, BROUGHT) } : { none: "the tree brings no private list" };
  // The main checkout has the project's settings, for every worktree.
  const project = dirname(common.out.trim());
  const settings = join(project, ".bionic/config.yaml");
  if (!existsSync(settings)) return { none: "the project has no settings that name a private list" };
  const named = /^release-check: bash tests\/lib\/release-check\.sh (\S+)$/m.exec(readFileSync(settings, "utf8"))?.[1];
  if (named === undefined) return { none: "the project's release check is given no private list" };
  const at = resolve(project, named);
  return existsSync(at) ? { at } : { none: "the private list is not on this machine" };
}

/** A tree that is in no repository, in one of its own with one commit, and its list in none. */
function published(root: string): string {
  if (run(root, "git", "rev-parse", "--git-dir").code === 0) return root;
  const made = realpathSync(mkdtempSync(join(tmpdir(), "published-")));
  const files = readdirSync(root, { recursive: true, withFileTypes: true }).filter((one) => one.isFile()).map((one) => join(one.parentPath, one.name).slice(root.length + 1));
  write(made, Object.fromEntries(files.filter((path) => path !== BROUGHT && path !== ADDED).map((path) => [path, readFileSync(join(root, path), "utf8")])));
  git(made, "init", "-q");
  git(made, "add", "--all");
  git(made, "-c", "user.name=planted", "-c", "user.email=planted@example.invalid", "commit", "-q", "--no-verify", "-m", "planted");
  return made;
}

/** The home of this machine's person, in a file of the head or in a commit's message. */
function homesIn(repository: string, home: string): readonly string[] {
  const inFiles = run(repository, "git", "grep", "--name-only", "--fixed-strings", "-e", home, "HEAD");
  if (inFiles.code !== 0 && inFiles.code !== 1) throw new Error(`git grep ended with ${inFiles.code} in ${repository}`);
  const inMessages = git(repository, "log", "--format=commit %h", "--fixed-strings", `--grep=${home}`, "HEAD");
  return `${inFiles.out}\n${inMessages}`.split("\n").filter((line) => line !== "").map((line) => `${line.replace(/^HEAD:/, "")}: a path of this machine`);
}
function listedIn(repository: string, list: string): readonly string[] {
  const { code, out } = run(repository, "bash", SCAN, list);
  // One that could not look everywhere, or for nothing at all, has found out nothing.
  const [, entries, hits] = /^entries=([1-9]\d*) hits=(\d+) /m.exec(out) ?? [];
  const found = out.split("\n").filter((line) => line.startsWith("HIT ")).map((line) => `a line of the private list: ${line.slice("HIT ".length)}`);
  if (entries === undefined || (code === 0) !== (found.length === 0) || Number(hits) !== found.length) throw new Error(`the scan for private names ended with ${code} and gave no answer`);
  return found;
}

export function faults(root: string, home = userInfo().homedir): Promise<readonly string[]> {
  const repository = published(root);
  const list = privateList(root);
  return Promise.resolve([...homesIn(repository, home), ...("at" in list ? listedIn(repository, list.at) : [])]);
}
