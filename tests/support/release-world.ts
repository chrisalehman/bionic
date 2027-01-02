// A run that comes to its release, for the tests of the tools on one: a plan with a version and the tasks that write and make the
// release, a list of changes with an entry for it, and the readings of its reviews.
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { type Digest, digestOf } from "../../payload/ts/core/text/digest.ts";
import type { ReviewQuestion } from "../../payload/ts/domain/plan/types.ts";
import { idOf } from "../formats/samples.ts";
import type { World } from "../start/planted.ts";
import { type Entry, headOf, PROMPT, type Setting, worldOf } from "./guarded-command.ts";
import { git } from "./host.ts";
import { at } from "./rule-cases.ts";
import { committed, keepInRun, put } from "./run-on-disk.ts";

export const VERSION = "1.2.0";
/** The tasks of a plan that tests the whole before it is reviewed, writes the entry after the reviews and then makes the release. */
export const RELEASE_TASKS = [
  "| T1 | 4 | build | Dig the pond | - | 30 | - | a.ts | - |", "| T5 | 5 | test | Try the whole | T1 | 30 | - | record/T5.md | - |", "| T6 | 6 | review | Read it | T5 | 30 | - | record/T6.md | - |",
  "| T7 | 7 | doc | Say what changed | T6 | 30 | - | CHANGELOG.md | - |", "| T8 | 8 | integrate | Bring it together | T7 | 30 | - | record/T8.md | - |",
];
const LATER = "## 1.1.0 — a ditch\n\nIt drains.\n";
/** The list of changes with more at the end of the version's entry. */
export const changes = (more = ""): string => `# Changes\n\n## ${VERSION} — a pond\n\nIt holds water.\n\n${more}${LATER}`;

export const baseOf = ({ project }: World): string => git(project, "rev-list", "--max-parents=0", "HEAD");
/** A world whose working branch holds one commit of code and then the entry. */
export function releaseWorld({ head = [], tasks = RELEASE_TASKS, then, ...setting }: Setting = {}): World {
  return worldOf({
    ...setting, head: [`release: ${VERSION}`, ...head], tasks,
    then: (one) => {
      git(one.project, "branch", "-f", "trunk", baseOf(one));
      committed(one.project, { "a.ts": "1\n" });
      committed(one.project, { "CHANGELOG.md": changes() });
      then?.(one);
    },
  });
}

// ---- its reviews

export interface FoundCause {
  readonly title: string;
  readonly sentence?: string;
  readonly becomes?: "fix" | "defer";
}
interface Read {
  readonly result?: "pass" | "flag" | "fail";
  readonly causes?: readonly FoundCause[];
  /** The seconds after the run began at which it was recorded. */
  readonly seconds?: number;
}
export const pageOf = ({ project }: World, question: ReviewQuestion): string => join(project, ".bionic/docs/record", `${question}.md`);
/** Keeps a reading of the whole for one question, up to the commit the working branch is at, with what was decided of its causes, and gives what the page is known by. */
export function keepReading(one: World, question: ReviewQuestion, { result = "pass", causes = [], seconds = 10 }: Read = {}): Digest {
  const [file, head] = [pageOf(one, question), headOf(one.project)];
  put(file, [
    `reviewed: ${baseOf(one).slice(0, 9)}..${head}`, `question: ${question}`, `result: ${result}`, "scope: whole", `causes: ${causes.length}`,
    ...causes.flatMap(({ title, sentence = `${title}.` }, i) => [
      `cause: ${i + 1} S2 on ${title}`, `met-by: ${i + 1} whoever swims`, `by-mistake: ${i + 1} no`, `sentence: ${i + 1} ${sentence}`, `shown: ${i + 1} sh try.sh`, `refutes: ${i + 1} none`, `finding: ${i + 1} a.ts:1 the bank`,
    ]), "",
  ].join("\n"));
  const digest = digestOf(new Uint8Array(readFileSync(file)));
  keepInRun(one, at(seconds), [
    { kind: "review-recorded", question, commit: head, reviewer: null, file, digest, result },
    ...causes.flatMap(({ becomes }, i): readonly Entry[] => (becomes === undefined ? [] : [{ kind: "cause-resolved", review: digest, cause: i + 1, resolution: becomes, reason: "so it is", task: null, direction: null }])),
  ]);
  return digest;
}
/** The principal's yes to the release at the commit the working branch is at. */
export const keepApproval = (one: World, seconds = 20, commit = headOf(one.project)): void =>
  keepInRun(one, at(seconds), [{ kind: "approval-given", of: "release", documents: [], commit: idOf("commit", commit), early: false, direction: PROMPT }]);
