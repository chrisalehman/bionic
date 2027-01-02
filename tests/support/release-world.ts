// A run that comes to its release, for the tests of the tools on one: a plan with a version and the tasks that write and make the
// release, a list of changes with an entry for it, and the readings of its reviews.
import { appendFileSync, mkdirSync, readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { maskCommand } from "../../payload/ts/core/mask.ts";
import { type Digest, digestOf } from "../../payload/ts/core/text/digest.ts";
import type { ReviewQuestion } from "../../payload/ts/domain/plan/types.ts";
import { write } from "../../payload/ts/formats/format.ts";
import { type TestRunEntry, testRuns } from "../../payload/ts/formats/records/test-runs.ts";
import { idOf } from "../formats/samples.ts";
import { WITH_BUN, type World } from "../start/planted.ts";
import type { ClaudeCode } from "../stub/claude-code.ts";
import type { Answer, StandIn } from "./gh-stand-in.ts";
import { type Entry, headOf, open, PROMPT, type Setting, TESTS, worldOf } from "./guarded-command.ts";
import { codeHost, git } from "./host.ts";
import { CORE, keptAt, SESSION } from "./recorded-session.ts";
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

// ---- its tests and its host

/** What a failure of an earlier command left in the session: a run that passes after it counts. */
export const FAILURE = { kind: "failure-shown", shellCall: idOf("tool-call", "toolu_0"), exitLine: "Exit code 1" } as const;
/** A full test run of the commit the working branch is at, typed in the main checkout. The session has to have shown that it reports a failure. */
export function keepFullTestRun(one: World, as: "passed" | "failed" = "passed", seconds = 5, command = TESTS): void {
  const path = keptAt(one, testRuns.place, { worktree: "main-checkout" });
  const state = { commit: headOf(one.project), clean: true };
  const call = idOf("tool-call", `toolu_all_${seconds}`);
  const line = (after: number, entry: TestRunEntry["entry"]): string => write(testRuns, { at: at(seconds + after), core: CORE, session: idOf("session", SESSION), call, override: null, entry });
  mkdirSync(dirname(path), { recursive: true, mode: 0o700 });
  appendFileSync(path, [
    line(0, { kind: "test-run-intended", command: maskCommand({ raw: command }), typed: digestOf(command), configuration: digestOf(new Uint8Array(readFileSync(join(one.project, ".bionic/config.yaml")))), state }),
    line(1, { kind: "test-run-reported", report: as === "passed" ? { as } : { as, exitLine: "Exit code 1" }, ran: maskCommand({ raw: command }), state }),
  ].map((text) => `\n${text}`).join(""));
}

/** The address of the project's repository on its host, which is on no network. */
export const HOSTED = "https://code.invalid/shop/app";
/** Gives the project its remote, by that address and with its pushes going to a bare repository on the disk. */
function hosted({ project }: World): void {
  const { bare } = codeHost();
  git(project, "config", "remote.origin.url", "https://code.invalid/shop/app.git");
  git(project, "config", "remote.origin.pushurl", bare);
}
/** The address the host gives the release's pull request. */
export const PULL = `${HOSTED}/pull/7`;
/** A host at which no pull request is open and one can be opened. */
export const NONE_OPEN: readonly Answer[] = [{ to: ["pr", "list"], out: "[]" }, { to: ["pr", "create"], out: `${PULL}\n` }];
/** The session, with that stand-in for the gh it finds. */
export const withGh = (one: World, gh: StandIn): ClaudeCode => open(one, { env: { PATH: `${dirname(gh.program)}:${WITH_BUN}` } });
/** The page of a release's pull request. */
export const PAGE = "# A pond to swim in\n\n## Summary\n\nIt holds water.\n\n## What changed\n\nA pond was dug.\n\n## Upgrade notes\n\nNone.\n";
export const page = (one: World, text = PAGE): void => { put(join(one.project, ".bionic/docs/record/pr-summary.md"), text); };
/** The questions a plan with two reviewers has answered before its release. */
export const QUESTIONS = ["evidence", "adversarial", "structure"] as const satisfies readonly ReviewQuestion[];
export interface Ready extends Setting {
  /** What is done before any test or review of it. */
  readonly first?: (one: World) => void;
  /** The command of its full test run. */
  readonly command?: string;
}
/** A project whose own runner has a timed test, for a release that owes those tests as well. */
export const TIMED = {
  configuration: "watch-interval: 600\n", command: "tests/run.sh",
  first: ({ project }) => { committed(project, { "tests/run.sh": "#!/bin/sh\n", "tests/speed.test.sh": "#!/bin/sh\n# timed\n" }); },
} as const satisfies Ready;
/** A release at which nothing is missing but what is named: its tests passed, each question was read without a cause and the principal approved it. */
export const readyWorld = ({ then, first, command, entries = [], ...setting }: Ready = {}, without?: "tests" | "approval" | (typeof QUESTIONS)[number]): World => releaseWorld({
  ...setting, entries: [FAILURE, ...entries],
  then: (one) => {
    first?.(one);
    if (without !== "tests") keepFullTestRun(one, "passed", 5, command);
    QUESTIONS.forEach((question, i) => { if (question !== without) keepReading(one, question, { seconds: 10 + i }); });
    if (without !== "approval") keepApproval(one);
    hosted(one);
    then?.(one);
  },
});
