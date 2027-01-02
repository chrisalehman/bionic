// Where a criterion stands, worked out from everything that was said of it, and which test shows it.
import type { Id } from "../../core/ids.ts";
import { STEPS } from "../../formats/documents/head.ts";
import type { NamedTest } from "../plan/types.ts";
import type { RunState } from "../run/types.ts";
import type { Criterion, CriterionState, Evidence, EvidenceName, Review, Walk } from "./types.ts";

const NAMES: Readonly<Record<EvidenceName, true>> = {
  task: true, "landing-check": true, "full-test-run": true, criterion: true, "release-check": true, "timed-test-run": true, "earlier-failure": true, cleanup: true, "temporary-files-removed": true, "tasks-done": true,
  delivered: true, archived: true, deployed: true, verified: true, monitored: true,
};
const isName = (words: string): words is EvidenceName => Object.hasOwn(NAMES, words);
/** What an entry of the record is evidence of. Null where its name or its step is none a run has, and it then shows nothing. */
export function evidenceIn({ step: number, name, ...says }: RunState["evidence"][number]): Evidence | null {
  const step = STEPS.find((one) => one === number);
  return step === undefined || !isName(name) ? null : { ...says, step, name };
}

type Waiver = Extract<CriterionState, { readonly is: "waived" }>["by"];

/** One thing said of a criterion. */
export type SaidOfCriterion =
  | { readonly kind: "evidence"; readonly by: Evidence }
  | { readonly kind: "walk"; readonly by: Walk }
  /** A full test run. The command is the one the harness reported on, as it was typed. */
  | { readonly kind: "test-run"; readonly by: Evidence; readonly command: string; readonly passed: boolean }
  | { readonly kind: "waiver"; readonly by: Waiver }
  /** A review that refuted it, and that no later review after a fix has answered. */
  | { readonly kind: "refutation"; readonly by: Review };

export interface CriterionHistory {
  readonly criterion: Criterion["id"];
  /** The commits whose test runs stand for the code as it is now. A run at any other shows nothing of it. */
  readonly tested: ReadonlySet<Id<"commit">>;
  /**
   * The command that runs the criterion's test, exactly as a tool names it: the full test run's. Null where no test shows the criterion,
   * or the commits tested do not hold its test.
   */
  readonly command: string | null;
  /** In the order of the record. */
  readonly said: readonly SaidOfCriterion[];
}

const shownByARun = (state: CriterionState): boolean => state.is === "shown" && "name" in state.by && state.by.name === "full-test-run";

/** What one more thing said makes of the state. */
function after(state: CriterionState, one: SaidOfCriterion, { criterion, tested, command }: CriterionHistory): CriterionState {
  switch (one.kind) {
    case "evidence":
      return state.is !== "refuted" && one.by.name === "criterion" && one.by.value === criterion ? { is: "shown", by: one.by } : state;
    case "walk":
      if (state.is === "refuted" || !one.by.criteria.includes(criterion)) return state;
      if (one.by.passed) return { is: "shown", by: one.by };
      return state.is === "waived" ? state : { is: "failed", by: one.by };
    case "test-run":
      if (one.by.commit === null || !tested.has(one.by.commit) || one.command !== command) return state;
      if (one.passed) return state.is === "not-shown" || state.is === "failed" ? { is: "shown", by: one.by } : state;
      // The run may have failed in any test, so it does not say that this one did.
      return shownByARun(state) ? { is: "not-shown" } : state;
    case "waiver":
      return one.by.of === criterion ? { is: "waived", by: one.by } : state;
    case "refutation":
      return state.is === "waived" ? state : { is: "refuted", by: one.by };
  }
}

/**
 * The newest word counts. What was recorded for the criterion by its name goes on showing it when the code changes. There are three
 * exceptions. A refutation stands against all evidence, for evidence is the word of the run that was refuted. The principal's waiver
 * ends it, whether it was given after the refutation or stood already when that came: the principal has ruled, and evidence recorded from
 * then on shows the criterion again. A waiver stands against what failed. And a run of tests, which nobody recorded for this criterion,
 * shows it only where nothing else does, and takes back only what another run showed.
 */
export const criterionState = (history: CriterionHistory): CriterionState =>
  history.said.reduce<CriterionState>((state, one) => after(state, one, history), { is: "not-shown" });

/** What a walk or a review says of a criterion. */
export const CRITERION_RESULTS = ["confirmed", "refuted", "unverifiable", "waived"] as const;
export type CriterionResult = (typeof CRITERION_RESULTS)[number];
/** The first word says it, and what stands after it is the writer's to add. Null where that word is no result. */
export function criterionResultIn(words: string): CriterionResult | null {
  const first = /[a-z]+/i.exec(words)?.[0].toLowerCase();
  return CRITERION_RESULTS.find((result) => result === first) ?? null;
}

export type { NamedTest };
export const isSameTest = (one: NamedTest, other: NamedTest): boolean => one.file === other.file && one.title === other.title;

/** A criterion and what was recorded about the test it names. */
export interface TestOfCriterion {
  /** As the design gives it now. */
  readonly criterion: Criterion;
  /** Whether the design, as it stands, is the one the principal approved. */
  readonly approved: boolean;
  /** The latest correction: the test the design gave then, and the one to take for it. */
  readonly correction: { readonly from: NamedTest; readonly to: NamedTest } | null;
  /** Whether the evidence review found the criterion met by the corrected test, which it named. */
  readonly confirmed: boolean;
}

export type TestInForce =
  | { readonly from: "design"; readonly test: NamedTest | null }
  | { readonly from: "correction"; readonly test: NamedTest }
  /** The correction waits to be confirmed. Until then no test shows the criterion, neither the old one nor the new. */
  | { readonly from: "nowhere"; readonly waits: NamedTest };

/** A design that was approved with another test after the correction was made has the last word. */
export function testInForce({ criterion, approved, correction, confirmed }: TestOfCriterion): TestInForce {
  const designed: TestInForce = { from: "design", test: criterion.test };
  if (correction === null || isSameTest(correction.from, correction.to)) return designed;
  const changed = criterion.test === null || !isSameTest(criterion.test, correction.from);
  if (approved && changed) return designed;
  return confirmed ? { from: "correction", test: correction.to } : { from: "nowhere", waits: correction.to };
}

/** The open questions that a waiver answers: those that ask for it, and those about the criterion it is of. */
export const answeredByAWaiver = (of: string, questions: RunState["questions"]): RunState["questions"] =>
  questions.filter(({ about }) => (about?.is === "waiver" && about.of === of) || (about?.is === "criterion" && about.criterion === of));
