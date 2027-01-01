// What the scale of a plan sets, and how often the full tests run where nothing else is said.
import type { FullTestRuns, Rigor, Scale } from "./types.ts";

interface ScaleProfile {
  /** Whether a monitor watches the run. */
  readonly monitored: boolean;
  /** The rigor a plan of this scale is given unless something raises it. */
  readonly rigor: Rigor;
  /** How many agents that write may work at once where no person said how many. Null where the scale sets no limit. */
  readonly writersAtMost: number | null;
  /** What the header of a new plan is given. */
  readonly fullTestRuns: FullTestRuns;
  /** The form of the working branch's name. Null where it may have any. */
  readonly workingBranch: string | null;
  /** Whether the whole work is reviewed once more after its pieces. */
  readonly wholeReviewed: boolean;
}

/** Often enough that a fault is looked for among few landings, and seldom enough that the landings do not wait on the tests. */
export const USUAL_FULL_TEST_RUNS: FullTestRuns = { when: "after-landings", count: 10 };

export const SCALE_PROFILES: Readonly<Record<Scale, ScaleProfile>> = {
  task: { monitored: false, rigor: "single", writersAtMost: 3, fullTestRuns: { when: "never" }, workingBranch: null, wholeReviewed: false },
  wave: { monitored: true, rigor: "double", writersAtMost: null, fullTestRuns: USUAL_FULL_TEST_RUNS, workingBranch: "wave/<NN>-<slug>", wholeReviewed: true },
  epic: { monitored: true, rigor: "double", writersAtMost: null, fullTestRuns: { when: "never" }, workingBranch: "epic/<NN>-<slug>", wholeReviewed: false },
};
