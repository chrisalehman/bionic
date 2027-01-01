// What a commit changes, by its paths: prose, which no test and no review reads, the documents a release writes, or code. Every rule that
// asks whether a later commit takes a result away rests on this one answer.
import type { Id } from "../../core/ids.ts";
import { isRooted } from "../../core/text/paths.ts";
import type { CommitsSince } from "../evidence/test-runs.ts";
import { matching } from "../plan/files.ts";
import type { Task } from "../plan/types.ts";

/** What of a project is prose, beside what always is. */
export interface ProseOfProject {
  /** The folder of its documents, from the project's own. Null where the configuration names none, and it is then `docs`. */
  readonly documents: string | null;
  /** The paths its configuration calls prose: a folder ends in `/`, and a mark stands for any letters, a `/` among them. */
  readonly stated: readonly string[];
}
const ALWAYS = ["CHANGELOG.md", "README.md", "CLAUDE.md", ".bionic/*", ".claude/rules/*", "tests/timing.tsv"];
const MARK = /[*?]/;

/** Each path is from the top of the repository. */
export function isProse(path: string, { documents, stated }: ProseOfProject): boolean {
  const folder = documents ?? "docs";
  // A folder of documents outside the project holds none of its paths.
  const entries = [...ALWAYS, ...(isRooted(folder) ? [] : [`${folder.replace(/^\.\//, "").replace(/\/+$/, "")}/`]), ...stated];
  return entries.some((entry) => (entry.endsWith("/") ? path.startsWith(entry) : path === entry || (MARK.test(entry) && matching(entry).test(path))));
}

/** The documents a release writes: the list of changes, the plugin's version and sums, a command's page and a decision record. */
const OF_A_RELEASE = /^(?:CHANGELOG\.md|payload\/\.claude-plugin\/plugin\.json|payload\/integrity\/rendered\.sha256|(?:payload\/commands|docs\/adrs)\/[^/]+\.md)$/;
export const isOfTheRelease = (path: string): boolean => OF_A_RELEASE.test(path);

/** A commit that changes nothing is prose: it takes no result away. */
export const commitsSinceOf = (commits: readonly { readonly commit: Id<"commit">; readonly paths: readonly string[] }[], prose: ProseOfProject): Exclude<CommitsSince, string> =>
  commits.map(({ commit, paths }) => ({
    commit,
    changes: paths.every((path) => isProse(path, prose)) ? "prose" : paths.every((path) => isOfTheRelease(path) || isProse(path, prose)) ? "release-documents" : "code",
  }));

/** Whether a task writes prose and nothing else, as its plan names the files. */
export const writesProseAlone = ({ files }: Pick<Task, "files">, prose: ProseOfProject): boolean => files.length > 0 && files.every(({ path }) => isProse(path, prose));
