// What the tools on evidence say, beside what a rule says. The tools on criteria say the first too.
import { short } from "../../core/text/commit.ts";
import { counted } from "../../core/text/count.ts";
import { evidenceInWords } from "../evidence-names.ts";
import type { Wordings } from "../wording.ts";

export type Facts = {
  readonly "evidence-not-judged": { readonly fault: string };
  /** `of` is the file, or the test where one is said to have failed before. */
  readonly "evidence-not-recorded": { readonly what: "full-test-run" | "walk" | "task" | "earlier-failure"; readonly of: string; readonly fault: string };
  /** `failed` are the test files that failed in it. */
  readonly "full-test-run-was-recorded": { readonly commit: string; readonly passed: boolean; readonly failed: readonly string[]; readonly files: readonly string[] };
  readonly "full-test-run-names-no-failures": { readonly files: readonly string[] };
  /** `left` are those it neither confirms nor refutes, and `held` those it confirms while a review holds them refuted. */
  readonly "walk-was-recorded": {
    readonly file: string; readonly commit: string; readonly whole: string;
    readonly confirmed: readonly string[]; readonly refuted: readonly string[]; readonly left: readonly string[]; readonly held: readonly string[];
  };
  /** `command` is empty where a review shows it. */
  readonly "task-was-shown": { readonly tasks: readonly string[]; readonly file: string; readonly commit: string; readonly command: string };
  readonly "task-has-no-run-at-the-head": { readonly task: string; /** That of its own tests, and that of a full test run. */ readonly commands: readonly string[]; readonly head: string };
  /** `left` are the other tests that failed in the same full test run and are not known to have failed before. */
  readonly "earlier-failure-was-recorded": { readonly test: string; readonly base: string; readonly commit: string; readonly left: readonly string[] };
  readonly "earlier-failure-is-to-be-run": { readonly base: string; readonly command: string };
  readonly "earlier-failure-has-no-command": { readonly file: string };
  /** `elsewhere` are the other commits that the run has evidence of, where it has none of this one. */
  readonly "evidence-of-run": { readonly run: string; readonly commit: string; readonly count: number; readonly elsewhere: readonly string[] };
  /** `says` is what it came to, and `names` the criteria, or the tests that failed. Each is empty where there is none. */
  readonly "evidence-in-the-list": { readonly what: string; readonly says: string; readonly names: readonly string[]; readonly file: string };
  readonly "evidence-of-an-unknown-commit": { readonly commit: string };
  /** `count` is of the criteria of a walk, the tests of a record of cut tests or the causes of a review. */
  readonly "evidence-has-its-form": { readonly file: string; readonly as: "walk" | "cut-tests" | "evidence" | "adversarial" | "structure"; readonly count: number };
};

const NOT_RECORDED = { "full-test-run": "the full test run in", "walk": "the walk in", "task": "the evidence in", "earlier-failure": "the earlier failure of" } as const satisfies Readonly<Record<Facts["evidence-not-recorded"]["what"], string>>;
const listed = (names: readonly string[]): string => (names.length === 0 ? "none" : names.join(", "));
const FORMS: { readonly [As in Facts["evidence-has-its-form"]["as"]]: (count: number) => string } = {
  "walk": (count) => `the record of a walk over ${counted(count, "criterion", "criteria")}. That each criterion is one of the plan's is asked as the walk is recorded`,
  "cut-tests": (count) => `the record of ${counted(count, "cut or rewritten test")}`,
  "evidence": (count) => `a review of the evidence with ${counted(count, "cause")}. Who wrote it and what it read is asked as it is recorded`,
  "adversarial": (count) => `a review of what breaks the work with ${counted(count, "cause")}. Who wrote it and what it read is asked as it is recorded`,
  "structure": (count) => `a review of the structure with ${counted(count, "cause")}. Who wrote it, what it read and the calls it was asked about are asked as it is recorded`,
};

export const wordings: Wordings<Facts> = {
  "evidence-not-judged": ({ fault }) => `bionic: nothing was done, because what this rests on could not be read: ${fault}. Mend that, then ask again.`,
  "evidence-not-recorded": ({ what, of, fault }) => `bionic: it could not be made sure that ${NOT_RECORDED[what]} ${of} was recorded: ${fault}. Look at what the run holds before you try again.`,
  "full-test-run-was-recorded": ({ commit, passed, failed, files }) => `bionic: the full test run at ${short(commit)} is recorded: ${passed
    ? "it passed"
    : `it failed in ${failed.join(", ")}. Mend each, or where one failed already before the run began, call evidence add-inherited with its name`} (${files.join(", ")}).`,
  "full-test-run-names-no-failures": ({ files }) => `The failed run can be recorded once its log says which test files failed: a line “Gating: <n> passed, <m> failed” and under “Failed:” one line for each of the m files. ${files.join(", ")} ${files.length === 1 ? "does" : "do"} not say that.`,
  "walk-was-recorded": ({ file, commit, whole, confirmed, refuted, left, held }) => [
    `bionic: the walk at ${short(commit)} is recorded (${file}): ${whole}. Met: ${listed(confirmed)}. Not met: ${listed(refuted)}. Left as they stood: ${listed(left)}.`,
    ...(held.length === 0 ? [] : [`A review holds ${held.join(", ")} refuted all the same, and ${held.length === 1 ? "it counts" : "they count"} as not met until a later review answers that.`]),
  ].join("\n"),
  "task-was-shown": ({ tasks, file, commit, command }) => `bionic: recorded as evidence of ${tasks.join(", ")} at ${short(commit)}: ${file}, ${command === "" ? "a review of the work" : `and that “${command}” passed there`}.`,
  "task-has-no-run-at-the-head": ({ task, commands, head }) =>
    `bionic: nothing was recorded. ${task} is shown by a run of its own tests or of them all that passed at the head of the working branch, ${short(head)}, or by a review that read up to it. No such run was made there since the configuration was changed last. ${commands.length === 0
      ? "bionic can name no command for one: .bionic/config.yaml gives no regression-command, and none of the task's files is a test that runs by itself. Add the command, type it there"
      : `Type there ${commands.map((one) => `“${one}”`).join(" or ")}`} through the shell tool in the foreground, and ask again.`,
  "earlier-failure-was-recorded": ({ test, base, commit, left }) =>
    `bionic: ${test} is recorded as failing already at ${short(base)}, where the run began, so its failure in the full test run at ${short(commit)} is not the run's.${left.length === 0 ? " No other test of that run is open." : ` Still open of that run: ${left.join(", ")}.`}`,
  "earlier-failure-is-to-be-run": ({ base, command }) => `Make a worktree at ${short(base)}, type there through the shell tool in the foreground “${command}”, and ask again.`,
  "earlier-failure-has-no-command": ({ file }) => `bionic cannot name a command that runs ${file} alone: it is no test of the shell, and .bionic/config.yaml gives no test-command with a pattern under test-files that names it. Add them, and ask again.`,
  "evidence-of-run": ({ run, commit, count, elsewhere }) => (count > 0
    ? `Evidence of ${run} at ${short(commit)}:`
    : `${run} has no such evidence at ${short(commit)}.${elsewhere.length === 0 ? "" : ` It has some at ${elsewhere.map(short).join(", ")}.`}`),
  "evidence-in-the-list": ({ what, says, names, file }) => `- ${evidenceInWords({ kind: what })}: ${says}${names.length === 0 ? "" : ` (${names.join(", ")})`}${file === "" ? "" : `, ${file}`}`,
  "evidence-of-an-unknown-commit": ({ commit }) => `bionic: git knows no commit by the name ${commit}. Name one by its id, or leave it out for the newest of the working branch.`,
  "evidence-has-its-form": ({ file, as, count }) => `${file} has the form that is asked of it, as ${FORMS[as](count)}. Nothing was recorded.`,
};
