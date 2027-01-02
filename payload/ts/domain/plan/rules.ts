// The rules on the plan as a person wrote it: its header, its tasks, and whether it is a valid document.
import { chooses } from "../../core/rule.ts";
import {
  allowanceIsANumber, architectureIsCalled, architectureStatesItsParts, criterionNamesItsTest, decisionNamesWhatItServes, decisionRecordsAreThere,
  designHasItsTableOfTests, designIsStated, documentHasAGoal, documentHasAHead, documentHasContent, documentOpensOnItsGoal, documentStandsInItsFolder,
  headHasItsSettings, headIsUnderstood, namedTestStands, planHoldsNoState, planIsWrittenInTheMainCheckout, recordNamesItsDecision,
  requirementNamesItsIssues, requirementSaysWhereItComesFrom, requirementsStandUnderThemes, rowNamesItsCriterion, settingChoiceIsRecorded,
} from "./document-rules.ts";
import { dropRules } from "./drop-rules.ts";
import { SCALE_PROFILES, USUAL_FULL_TEST_RUNS } from "./scales.ts";
import {
  correctionFollowsTheMerge, criterionNamesATaskOfThePlan, criterionSaysHowItIsTested, filePatternHasNoBracket, filesArePaths, fixesAreForecast,
  growthLimitIsStated, noCircleOfWaits, planHasCriteria, planHasItsTasks, questionsAreAReviews, questionsEndTheTask, reviewIsOneRoles,
  reviewLeavesItsFirstRecord, taskHasAKind, taskHasAnIdOfItsOwn, taskHasAStep, taskNamesItsRecords, taskRowFitsItsColumns,
  taskSaysWhatItReuses, tasksKeepTheirOrder, tasksTableHasItsColumns, taskWaitsFor, taskWaitsForWhatIsThere, testsGrowWithAReason,
  waitOnASharedFileSaysWhy, walkIsPlanned,
} from "./task-rules.ts";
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

  documentStandsInItsFolder, planIsWrittenInTheMainCheckout, documentHasContent, documentHasAHead, headHasItsSettings, headIsUnderstood,
  allowanceIsANumber, settingChoiceIsRecorded, documentHasAGoal, documentOpensOnItsGoal, requirementSaysWhereItComesFrom, requirementNamesItsIssues,
  requirementsStandUnderThemes, decisionNamesWhatItServes, recordNamesItsDecision, designHasItsTableOfTests, rowNamesItsCriterion,
  criterionNamesItsTest, namedTestStands, designIsStated, decisionRecordsAreThere, architectureIsCalled, architectureStatesItsParts, planHoldsNoState,

  planHasItsTasks, tasksTableHasItsColumns, taskRowFitsItsColumns, taskHasAnIdOfItsOwn, taskHasAStep, taskHasAKind, questionsAreAReviews,
  taskWaitsForWhatIsThere, correctionFollowsTheMerge, filePatternHasNoBracket, criterionNamesATaskOfThePlan, tasksKeepTheirOrder, noCircleOfWaits,
  taskWaitsFor, planHasCriteria, criterionSaysHowItIsTested, walkIsPlanned, waitOnASharedFileSaysWhy, filesArePaths, taskSaysWhatItReuses,
  taskNamesItsRecords, reviewLeavesItsFirstRecord, reviewIsOneRoles, questionsEndTheTask, growthLimitIsStated,
  testsGrowWithAReason, fixesAreForecast,

  ...dropRules,
] as const;
