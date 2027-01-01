// The version of the program that runs, and the oldest versions of what it runs with. They stand in the program and not in a file read
// at run time, because a file may be replaced under a core that goes on running the code it loaded. Both the core's start, which may
// not load the rest of the program, and the health report read them here.

/** What the core tells Claude Code of itself, and what it tells Claude. */
export const BIONIC_VERSION = "3.0.0";

/** The program is tried on this version of Bun and on none before it. */
export const OLDEST_BUN = "1.5.0";
/** The first version that blocks a call where a listed event that fails closed gets no answer of a tool server's. */
export const OLDEST_CLAUDE_CODE = "2.1.328";
/** The first version that lists the worktrees with each name whole, whatever bytes it holds (`git worktree list --porcelain -z`). */
export const OLDEST_GIT = "2.36.0";

/** The numbers a version begins with. What follows them, such as the name of a trial version, does not count. */
const numbersOf = (version: string): readonly number[] => (/^\d+(?:\.\d+)*/.exec(version)?.[0] ?? "").split(".").map(Number);
/**
 * Whether a version is this one or a later one, number by number. One that is not written counts as nought. Bun's own comparison is
 * not asked, which a Bun old enough to be refused may not have.
 */
export function isAtLeast(found: string, oldest: string): boolean {
  const [has, needs] = [numbersOf(found), numbersOf(oldest)];
  const apart = needs.findIndex((number, place) => number !== (has[place] ?? 0));
  return apart === -1 || (has[apart] ?? 0) > (needs[apart] ?? 0);
}
