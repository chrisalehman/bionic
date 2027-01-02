// What may stand in nothing that is published: a line of the private list, which is kept outside every checkout, and a path of this
// machine. Both are looked for by the release check's own search, which reads all that a push would send and not the files of the head
// alone. It names a find by numbers and ids, and no entry is ever shown.
import { accessSync, constants, cpSync, existsSync, mkdtempSync, readFileSync, realpathSync, statSync } from "node:fs";
import { tmpdir, userInfo } from "node:os";
import { join, resolve } from "node:path";
import { entriesIn, rangeOf, readPrivateList, search } from "../../tools/ts/name-scan.ts";
import { configurationOf } from "../formats/documents/reading.ts";
import { git } from "../support/host.ts";
import { PROGRAM } from "./program.ts";
import { mainCheckout } from "./repository.ts";

/** The list a tree that is in no repository brings with it. */
const BROUGHT = "private.list";
/** What the planting of a tree adds to it, which names this repository's own folder. */
const ADDED = `${PROGRAM}tsconfig.json`;
/** How a project's release check is run, with its list behind it: the program's, by a Bun on the path or anywhere else, or the shell's. */
const GIVEN = /^(?:(?:\S*\/)?bun tools\/ts\/release-check\.ts|bash tests\/lib\/release-check\.sh) (\S+)$/;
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
  if (named === undefined) return fault(`names no private list in the form \`bun tools/ts/release-check.ts <list>\``);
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

/** Where a path of this machine and each line of the private list stand in all that is published since the last release. */
export function faults(root: string, home = userInfo().homedir): Promise<readonly string[]> {
  const repository = published(root);
  const list = privateList(root);
  const named = "at" in list ? readPrivateList(list.at) : [];
  // A search for nothing at all has found out nothing.
  if ("at" in list && named.length === 0) throw new Error("the private list holds nothing to look for");
  const homes = entriesIn(home).map((entry) => ({ ...entry, line: 0 }));
  const { hits } = search([...homes, ...named], rangeOf(repository, {}));
  const ofHome = hits.filter(({ entry }) => entry === 0).map(({ where }) => `a path of this machine: at ${where}`);
  const ofList = hits.filter(({ entry }) => entry !== 0).map(({ entry, where }) => `a line of the private list: entry=${entry} at ${where}`);
  return Promise.resolve([...ofHome, ...ofList, ...("fault" in list ? [list.fault] : [])]);
}
