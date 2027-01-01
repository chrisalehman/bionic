// The rules on the plan as a person wrote it: its header, its tasks, and whether it is a valid document.
import { chooses } from "../../core/rule.ts";
import { SCALE_PROFILES, USUAL_FULL_TEST_RUNS } from "./scales.ts";
import type { FullTestRuns, Scale } from "./types.ts";

export const rules = [
  chooses({
    name: "scale-sets-the-work",
    decides: "The scale of a plan sets whether its run is monitored, its usual rigor, how many agents may write at once, when the full tests run, how the working branch is named, and whether the whole work is reviewed after its pieces.",
    appliesTo: "tool",
    decide: (scale: Scale) => SCALE_PROFILES[scale],
  }),
  chooses({
    name: "full-test-runs-by-default",
    decides: "Where a plan does not say when the full tests run, they are due after every ten landings.",
    appliesTo: "tool",
    decide: (stated: FullTestRuns | null) => stated ?? USUAL_FULL_TEST_RUNS,
  }),
] as const;
