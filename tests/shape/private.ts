// What may stand in nothing that is published: a line of the private list, which is kept outside every checkout, and a path of this
// machine. Both are looked for by the release check's own search, which reads all that a push would send and not the files of the head
// alone. It names a find by numbers and ids, and no entry is ever shown.
import { spawnSync } from "node:child_process";
import { randomUUID } from "node:crypto";
import { accessSync, constants, cpSync, existsSync, mkdtempSync, readFileSync, realpathSync, statSync, unlinkSync, writeFileSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { join, resolve } from "node:path";
import { ROOT } from "../../tools/ts/sandbox.ts";
import { configurationOf } from "../formats/documents/reading.ts";
import { git } from "../support/host.ts";
import { PROGRAM } from "./program.ts";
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
/** How a project's release check is run, with its list behind it. */
const CHECK = "bash tests/lib/release-check.sh";
const GIVEN = new RegExp(`^${RegExp.escape(CHECK)} (\\S+)$`);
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
  if (named === undefined) return fault(`names no private list in the form \`${CHECK} <list>\``);
  const at = resolve(project, named);
  return isReadable(at) ? { at } : fault("the private list it names is missing or cannot be read");
}

/** A tree that is in no repository, in one of its own with one commit, and its list in none. */
function published(root: string): string {
  // By its mark alone: where git refuses to read a repository, the files of it alone would hide what was taken out again.
  if (existsSync(join(root, ".git"))) return root;
  const made = realpathSync(mkdtempSync(join(tmpdir(), "published-")));
  const left = [BROUGHT, ADDED].map((path) => join(root, path));
  cpSync(root, made, { recursive: true, verbatimSymlinks: true, filter: (from) => !left.includes(from) });
  git(made, "init", "-q");
  git(made, "add", "--all");
  git(made, "-c", "user.name=planted", "-c", "user.email=planted@example.invalid", "commit", "-q", "--no-verify", "-m", "planted");
  return made;
}

/** Where the lines of a list stand in what is published, each place as `say` words it from the number of the line and the place. */
function placesOf(list: string, repository: string, say: (entry: string, place: string) => string): readonly string[] {
  const { code, out } = run(repository, "bash", SCAN, list);
  // One that could not look everywhere, or for nothing at all, has found out nothing.
  const [, entries, hits] = /^entries=([1-9]\d*) hits=(\d+) /m.exec(out) ?? [];
  const found = [...out.matchAll(/^HIT entry=(\d+) at (.+)$/gm)].map(([, entry = "", place = ""]) => say(entry, place));
  if (entries === undefined || (code === 0) !== (found.length === 0) || Number(hits) !== found.length) throw new Error(`the scan for private text ended with ${code} and gave no answer`);
  return found;
}
/**
 * The same of the home of this machine's person. The search takes what it looks for from a file alone, and from none in a checkout, so the
 * home stands in one of its own for that long. It is never put beside the lines of the private list, which are written nowhere.
 */
function placesOfHome(home: string, repository: string): readonly string[] {
  const list = join(tmpdir(), `home-${randomUUID()}.list`);
  try {
    writeFileSync(list, `${home}\n`, { flag: "wx", mode: 0o600 });
    return placesOf(list, repository, (_entry, place) => `a path of this machine: at ${place}`);
  } finally {
    if (existsSync(list)) unlinkSync(list);
  }
}

export function faults(root: string, home = userInfo().homedir): Promise<readonly string[]> {
  const repository = published(root);
  const list = privateList(root);
  const listed = "at" in list ? placesOf(list.at, repository, (entry, place) => `a line of the private list: entry=${entry} at ${place}`) : "fault" in list ? [list.fault] : [];
  return Promise.resolve([...placesOfHome(home, repository), ...listed]);
}
