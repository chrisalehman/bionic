// What a report has no figure for. A figure the record holds nothing of is named as such, so that nobody reads its absence as nought.
import { tells } from "../../core/rule.ts";
import type { actionsByHandAreTold, landingChecksAreTold, landingsAreTold, landingTimesAreTold } from "./landings.ts";
import type { ScorecardFigure } from "./scorecard.ts";
import type { accountOfTheTime, timeRules } from "./time.ts";

/** A line of a report, by the rule that tells it, or a figure of the scorecard by its own name. */
export type ReportedFigure =
  | (typeof landingsAreTold | typeof landingTimesAreTold | typeof landingChecksAreTold | typeof actionsByHandAreTold)["name"]
  | Exclude<(typeof timeRules)[number]["name"], (typeof accountOfTheTime)["name"]>
  | ScorecardFigure["figure"];

interface Reported {
  /** What the report is asked for, in its order. */
  readonly asked: readonly ReportedFigure[];
  readonly told: readonly ReportedFigure[];
}
export const figuresAreNotRecorded = tells({
  name: "figures-are-not-recorded",
  decides: "A report names each figure that the run's record holds nothing of.",
  appliesTo: "tool",
  decide: ({ asked, told }: Reported): { readonly figures: readonly ReportedFigure[] } | null => {
    const figures = asked.filter((one) => !told.includes(one));
    return figures.length === 0 ? null : { figures };
  },
});
