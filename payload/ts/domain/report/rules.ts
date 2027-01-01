// The rules on what a person is shown of a run.
import { landingRules } from "./landings.ts";
import { figuresAreNotRecorded } from "./not-recorded.ts";
import { runOfAReportRules } from "./run-of-a-report.ts";
import { scorecardRules } from "./scorecard.ts";
import { timeRules } from "./time.ts";

export const rules = [...runOfAReportRules, ...landingRules, ...timeRules, ...scorecardRules, figuresAreNotRecorded] as const;
