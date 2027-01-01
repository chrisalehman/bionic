// The versions of what bionic runs with and builds on: which are old enough to fail it, and how each version is read.
import { isAtLeast, OLDEST_BUN, OLDEST_CLAUDE_CODE, OLDEST_GIT } from "../../core/version.ts";
import { type InstalledPlugin, triedVersions, type TriedVersions } from "./dependencies.ts";
import type { NeededVersion } from "./types.ts";

/** What each program says of its own version. */
export interface VersionsSaid {
  /** The Bun that runs the core. */
  readonly bun: string;
  /**
   * What Claude Code said in the protocol's first message, as the core read it there. Its environment has a name that carries a version
   * too, and that one is not asked: a program in between can have set it.
   */
  readonly claudeCode: string | null;
  /** What `git --version` prints. Null where it gave no answer. */
  readonly git: string | null;
}

/** A plugin or a catalog may say anything as its version. One in this form is read, by its numbers alone. */
const VERSION = /^(\d{1,9})\.(\d{1,9})(?:\.(\d{1,9}))?(?:[-+][\w.+-]{1,40})?$/;
const numbersOf = (version: string | null): string | null => {
  const [, first, second, third = "0"] = VERSION.exec(version ?? "") ?? [];
  return first === undefined || second === undefined ? null : `${first}.${second}.${third}`;
};
/** git prints its name before its version, and some builds their own name after it. */
const gitVersionIn = (printed: string | null): string | null => /\d{1,9}\.\d{1,9}(?:\.\d{1,9})?/.exec(printed ?? "")?.[0] ?? null;

/** What bionic needs of the three programs it cannot do without, and what is there. */
export function neededVersions({ bun, claudeCode, git }: VersionsSaid): readonly NeededVersion[] {
  const needs = (program: NeededVersion["program"], needed: string, found: string | null, read = found): NeededVersion =>
    ({ program, needed, found, enough: read === null ? "not-known" : isAtLeast(read, needed) });
  const gits = gitVersionIn(git);
  return [needs("Bun", OLDEST_BUN, bun), needs("Claude Code", OLDEST_CLAUDE_CODE, claudeCode), needs("git", OLDEST_GIT, gits, numbersOf(gits))];
}

/** Whether a version is older than another. */
export function isOlder(version: string | null, than: string | null): boolean | "not-known" {
  const [one, other] = [numbersOf(version), numbersOf(than)];
  return one === null || other === null ? "not-known" : !isAtLeast(one, other);
}

/** A plugin on Claude Code's list, with the version and the folder that list names for it. */
export interface ListedPlugin extends InstalledPlugin {
  readonly version: string | null;
  readonly folder: string | null;
}
/** Whether a plugin is of a version bionic was tried with. Null where bionic asks nothing of its version. */
export function isTried({ id, version }: Pick<ListedPlugin, "id" | "version">): { readonly tried: TriedVersions; readonly is: boolean | "not-known" } | null {
  const tried = triedVersions(id);
  if (tried === null) return null;
  const [tooOld, newEnough] = [isOlder(version, tried.from), isOlder(version, tried.before)];
  return { tried, is: tooOld === "not-known" ? "not-known" : !tooOld && newEnough === true };
}
