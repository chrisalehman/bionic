// The header of a plan: what each setting of the document's head means to a run.
import { GROWTH_LIMITS, type HeadValues } from "../../formats/documents/head.ts";
import type { WrittenDocument } from "../../formats/documents/written-document.ts";
import { USUAL_FULL_TEST_RUNS } from "./scales.ts";
import type { FullTestRuns, Goal, PlanFault, PlanHeader } from "./types.ts";

/** The settings that state an allowance. */
export const OF_ALLOWANCES: ReadonlySet<string> = new Set<keyof HeadValues>([...GROWTH_LIMITS.map((limit) => `overrun-${limit}` as const), "passes", "live-spend"]);
/** The other settings a plan is read by that do not take every word. */
const OF_CERTAIN_WORDS: ReadonlySet<string> = new Set<keyof HeadValues>(["intent", "rigor", "scale", "review-cadence", "walk", "architecture", "regression"]);
/** The settings that are a fault with nothing after them, since a limit that was meant would otherwise be passed over. Any other says nothing then. */
const OWES_A_VALUE: ReadonlySet<string> = new Set([...OF_ALLOWANCES, "review-cadence"]);

export function readHeader({ head: { values }, faults }: WrittenDocument): { readonly header: PlanHeader; readonly faults: readonly PlanFault[] } {
  const header: PlanHeader = {
    intent: values.intent,
    rigor: values.rigor,
    scale: values.scale,
    epic: values.epic,
    wave: values.wave,
    base: values["base-sha"],
    workingBranch: values["working-branch"],
    integrationBranch: values["integration-branch"],
    requirements: values.requirements,
    design: values.spec,
    release: values.release,
    walk: values.walk,
    architecture: values.architecture,
    fullTestRuns: fullTestRunsIn(values.regression),
    deployTarget: values.deploy_target,
    allowances: {
      code: values["overrun-code"], comment: values["overrun-comment"], tests: values["overrun-tests"], tools: values["overrun-tools"],
      "review-passes": values.passes, "live-spend": values["live-spend"],
    },
    goals: values.goals.flat().map(goalIn),
  };
  const ofHeader = faults.flatMap((fault): readonly PlanFault[] => {
    const missing = fault.how === "no-value" && OWES_A_VALUE.has(fault.key);
    const notUnderstood = fault.how === "not-a-value" && (OF_ALLOWANCES.has(fault.key) || OF_CERTAIN_WORDS.has(fault.key));
    return missing ? [{ line: fault.line, in: { part: "header", setting: fault.key }, why: "missing", found: null }]
      : notUnderstood ? [{ line: fault.line, in: { part: "header", setting: fault.key }, why: "not-understood", found: fault.part }] : [];
  });
  return { header, faults: ofHeader };
}

function fullTestRunsIn(said: HeadValues["regression"]): FullTestRuns | null {
  switch (said) {
    case null: return null;
    case "no": return { when: "never" };
    case "end": return { when: "end" };
    case "yes": return USUAL_FULL_TEST_RUNS;
    default: return { when: "after-landings", count: said };
  }
}

const BEFORE_THE_MEASURE = " · ";
/** The last words of a measure, in round brackets, say where its figure is read. */
const WHERE_IT_IS_READ = /^(.*?)[ \t]*\(([^()]*)\)$/s;
function goalIn(words: string): Goal {
  const end = words.indexOf(BEFORE_THE_MEASURE);
  if (end === -1) return { theme: words, measure: null, readFrom: null };
  const said = words.slice(end + BEFORE_THE_MEASURE.length);
  const [, measure = said, readFrom = null] = WHERE_IT_IS_READ.exec(said) ?? [];
  return { theme: words.slice(0, end), measure, readFrom };
}

/** What a head says of the records of the run's decisions. */
export type StatedRecords =
  | { readonly is: "not-said" }
  | { readonly is: "none"; /** Whether anything stands after the word. */ readonly hasReason: boolean }
  | { readonly is: "named"; readonly records: readonly string[] };
/** The line begins with `none` where no decision was recorded, and the reason after it may hold the mark between two records. */
export function recordsStated(adrs: HeadValues["adrs"]): StatedRecords {
  const [first] = adrs ?? [];
  if (adrs === null || first === undefined) return { is: "not-said" };
  return first.startsWith("none") ? { is: "none", hasReason: first !== "none" } : { is: "named", records: adrs };
}
