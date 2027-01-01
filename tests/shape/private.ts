// What may stand in nothing that is published: a line of the private list, which is kept outside every checkout, and a path of this
// machine. The release check's own search reads all that a push would send since the last release: the files and their names, what was
// taken out again, each commit's message and people, and the tags. It names a find by numbers and ids, and no entry is ever shown.
import { spawnSync } from "node:child_process";
import { accessSync, constants, existsSync, mkdtempSync, readdirSync, readFileSync, realpathSync, statSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { join, resolve } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { configurationOf } from "../formats/documents/reading.ts";
import { git } from "../support/host.ts";
import { PROGRAM, write } from "./program.ts";
import { mainCheckout } from "./repository.ts";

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

/** The list a tree that is in no repository brings with it. */
const BROUGHT = "private.list";
/** What the planting of a tree adds to it, which names this repository's own folder. */
const ADDED = `${PROGRAM}tsconfig.json`;
/** The form in which a project's release check is given its list. */
const GIVEN = /^bash tests\/lib\/release-check\.sh (\S+)$/;
const SETTINGS = ".bionic/config.yaml";
function isReadable(path: string): boolean {
  try {
    accessSync(path, constants.R_OK);
    return statSync(path).isFile();
  } catch {
    return false;
  }
}
/**
 * The private list a project's release check is given. There may be none only where the project has no such check: a list that is named
 * and cannot be read would leave every name unsought, which is a fault here as it is in the release check.
 */
export function privateList(root: string): { readonly at: string } | { readonly none: string } | { readonly fault: string } {
  const project = mainCheckout(root);
  if (project === null) return existsSync(join(root, BROUGHT)) ? { at: join(root, BROUGHT) } : { none: "the tree brings no private list" };
  if (!existsSync(join(project, SETTINGS))) return { none: "the project has no settings that name a private list" };
  const { values, faults: wrong } = configurationOf(readFileSync(join(project, SETTINGS), "utf8"));
  const check = values["release-check"];
  const fault = (why: string): { readonly fault: string } => ({ fault: `${SETTINGS}: release-check: ${why}` });
  if (wrong.some((one) => "key" in one && one.key === "release-check" && one.how !== "no-value")) return fault("is stated twice, or wrong");
  if (check === null || check === "") return { none: "the project has no release check, which would name a private list" };
  const named = GIVEN.exec(check)?.[1];
  if (named === undefined) return fault("names no private list in the form `bash tests/lib/release-check.sh <list>`");
  const at = resolve(project, named);
  return isReadable(at) ? { at } : fault("the private list it names is missing or cannot be read");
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
  return Promise.resolve([...homesIn(repository, home), ...("at" in list ? listedIn(repository, list.at) : "fault" in list ? [list.fault] : [])]);
}
