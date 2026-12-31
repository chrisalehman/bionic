// payload/scripts/lib/plan-read.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { Filter, State } from "../../state.ts";

export function plan_reads_run(st: State, questions: string): StatusOnly<number> {
  return unwritten("plan_reads_run");
}

export function plan_walk_rows(st: State, plan: string): PrintsStatus<number> {
  return unwritten("plan_walk_rows");
}

export function plan_read_header(st: State, plan: string, key = "", all = ""): PrintsStatus<number> {
  return unwritten("plan_read_header");
}

export function plan_read_headed(st: State, plan: string): StatusOnly<number> {
  return unwritten("plan_read_headed");
}

export function _plan_read_lines(st: State, file: string): PrintsStatus<number> {
  return unwritten("_plan_read_lines");
}

export function plan_read_hold(st: State, arg1: string): SetsStatus<"_PLAN_READ_HELD" | "_PLAN_READ_HELD_HEAD" | "_PLAN_READ_HELD_LINES"> {
  return unwritten("plan_read_hold");
}

export function plan_read_spec(st: State, plan: string): PrintsStatus {
  return unwritten("plan_read_spec");
}

export function _plan_read_walk(st: State, file: string, section: string, key: string, want: string, program: Filter): PrintsStatus<number> {
  return unwritten("_plan_read_walk");
}

export function plan_read_row(st: State, plan: string, heading: string, column: string, value: string): PrintsStatus<number> {
  return unwritten("plan_read_row");
}

export function plan_read_rows(st: State, plan: string, heading: string, key = ""): PrintsStatus<number> {
  return unwritten("plan_read_rows");
}

export function plan_row_minutes(st: State, plan: string, id = ""): PrintsStatus<number> {
  return unwritten("plan_row_minutes");
}

export function plan_read_table(st: State, plan: string, heading: string, key: string): PrintsStatus<number> {
  return unwritten("plan_read_table");
}

export function plan_read_criteria(st: State, plan: string): PrintsStatus<number> {
  return unwritten("plan_read_criteria");
}

export function plan_read_criterion(st: State, plan: string, criterion: string): PrintsStatus<number> {
  return unwritten("plan_read_criterion");
}

export function plan_read_criterion_sums(st: State, plan: string, test = ""): PrintsStatus<number> {
  return unwritten("plan_read_criterion_sums");
}

export function plan_read_criterion_task(st: State, plan: string, criterion = ""): PrintsStatus<number> {
  return unwritten("plan_read_criterion_task");
}

export function plan_read_criterion_faults(st: State, plan: string): PrintsStatus<number> {
  return unwritten("plan_read_criterion_faults");
}

export function plan_read_waits(st: State, plan: string, id = ""): PrintsStatus<number> {
  return unwritten("plan_read_waits");
}

export function plan_before_card(st: State, plan: string): PrintsStatus<number> {
  return unwritten("plan_before_card");
}

export function plan_read_mark(st: State, cell: string, mark: string): PrintsStatus {
  return unwritten("plan_read_mark");
}

export function plan_read_section(st: State, arg1: string, arg2: string, arg3 = ""): PrintsStatus<number> {
  return unwritten("plan_read_section");
}

export function plan_read_heading(st: State, plan: string, name: string): PrintsStatus<number> {
  return unwritten("plan_read_heading");
}

export function _plan_read_tasks_shape(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_plan_read_tasks_shape");
}

export function plan_read_faults(st: State, plan: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("plan_read_faults");
}

export function plan_shape_faults(st: State, plan: string, origin = ""): PrintsStatus {
  return unwritten("plan_shape_faults");
}

export function plan_override_faults(st: State, plan: string, o = ""): PrintsStatus<number> {
  return unwritten("plan_override_faults");
}

export function plan_override_lines(st: State, arg1: string, arg2: string, arg3: string, arg4: string): Prints {
  return unwritten("plan_override_lines");
}

export function _plan_shape_put(st: State, arg1: string, arg2: string): Prints {
  return unwritten("_plan_shape_put");
}

export function _plan_shape_gone(st: State, arg1: string): PrintsStatus {
  return unwritten("_plan_shape_gone");
}

export function plan_size_sum(st: State, input: string, kind: string): Prints {
  return unwritten("plan_size_sum");
}

export function plan_size_room(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("plan_size_room");
}

export function allowance_raised(st: State, name?: string): PrintsStatus {
  return unwritten("allowance_raised");
}

export function allowance_value(st: State, plan: string, name: string): PrintsSets<"ALLOWANCE_BY" | "ALLOWANCE_N", 0 | 1 | 2> {
  return unwritten("allowance_value");
}

export function allowance_amended(st: State, plan: string, kept: string): PrintsStatus<number> {
  return unwritten("allowance_amended");
}

export function allowance_over(st: State, plan: string, name: string, to: string): SetsStatus<"ALLOWANCE_N", 0 | 1 | 2 | 3> {
  return unwritten("allowance_over");
}

export function allowance_raise(st: State, plan: string, allowance: string, from: string, to: string, adds: string, by: string, said: string, row = "", why = "", use = "", via = ""): StatusOnly<0 | 2> {
  return unwritten("allowance_raise");
}

export function _plan_task_cells(st: State, arg1: string): PrintsStatus<number> {
  return unwritten("_plan_task_cells");
}

export function plan_budgets(st: State, plan: string, t = ""): PrintsStatus<number> {
  return unwritten("plan_budgets");
}

export function budget_text(st: State, plan: string): SetsStatus<"BUDGET_SOURCE" | "BUDGET_TEXT", 0 | 1 | 2> {
  return unwritten("budget_text");
}

export function budget_unkept(st: State, arg1: string, arg2: string, arg3: string): Prints {
  return unwritten("budget_unkept");
}

export function budget_rule(st: State, plan = "", budget = ""): PrintsStatus<0 | 1 | 2> {
  return unwritten("budget_rule");
}

export function plan_size_net(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("plan_size_net");
}

export function plan_read_root(st: State, path: string): PrintsStatus {
  return unwritten("plan_read_root");
}

export function plan_read_doc(st: State, verb: string, artifact: string): SetsStatus<"PLAN_DOC_ERR" | "PLAN_DOC_RISS"> {
  return unwritten("plan_read_doc");
}

export function _plan_read_sections_held(st: State, spec: string, arg2: string): SetsStatus<"PLAN_DOC_ERR"> {
  return unwritten("_plan_read_sections_held");
}

export function _plan_read_predecessor(st: State, docs_root: string, arg2: string): Prints {
  return unwritten("_plan_read_predecessor");
}

export function _plan_read_disposals(st: State, requirements_file: string): Prints {
  return unwritten("_plan_read_disposals");
}

export function plan_read_inherit_from(st: State, requirements_file: string): Prints {
  return unwritten("plan_read_inherit_from");
}

export function plan_read_inherited(st: State, arg1: string): Prints {
  return unwritten("plan_read_inherited");
}

export function plan_read_issues(st: State, requirements_file: string): PrintsStatus<0 | 2> {
  return unwritten("plan_read_issues");
}

export function plan_read_carried(st: State, requirements_file: string): PrintsStatus<number> {
  return unwritten("plan_read_carried");
}

export function _plan_faults(st: State, ...args: string[]): PrintsStatus {
  return unwritten("_plan_faults");
}

export function _plan_doc_fault(st: State, step0_3: string, document: string, plan = ""): PrintsStatus<number> {
  return unwritten("_plan_doc_fault");
}

export function plan_inherit_faults(st: State, requirements: string, inh?: string): PrintsStatus {
  return unwritten("plan_inherit_faults");
}

export function plan_budget_faults(st: State, plan: string): PrintsStatus<0 | 1 | 2> {
  return unwritten("plan_budget_faults");
}

export function plan_growth(st: State, plan: string): Sets<"PLAN_GROWTH_CODE" | "PLAN_GROWTH_FASTER" | "PLAN_GROWTH_TESTS" | "PLAN_GROWTH_WHY"> {
  return unwritten("plan_growth");
}

export function plan_growth_faults(st: State, arg1: string): PrintsStatus {
  return unwritten("plan_growth_faults");
}

export function _plan_signed(st: State, arg1: string): Prints {
  return unwritten("_plan_signed");
}

export function plan_forecast_faults(st: State, arg1: string): PrintsStatus {
  return unwritten("plan_forecast_faults");
}

export function resolve_design_path(st: State, arg1: string, docs_root: string, project_root: string): Prints {
  return unwritten("resolve_design_path");
}

export function plan_design_pointed(st: State, spec: string): PrintsStatus<0 | 2> {
  return unwritten("plan_design_pointed");
}

export function plan_owed_word(st: State, arg1: string): StatusOnly {
  return unwritten("plan_owed_word");
}

export function plan_call_faults(st: State, plan: string): PrintsStatus {
  return unwritten("plan_call_faults");
}

export function plan_architecture_faults(st: State, plan: string): PrintsStatus<number> {
  return unwritten("plan_architecture_faults");
}

export function plan_design_check(st: State, plan: string, spec: string): SetsStatus<"DESIGN_ASK" | "DESIGN_SUM" | "HELD_ANSWER" | "HELD_KEPT", 0 | 1 | 2> {
  return unwritten("plan_design_check");
}

export function plan_design_faults(st: State, plan: string, spec: string, unasked: string): PrintsStatus {
  return unwritten("plan_design_faults");
}

export function plan_step0_faults(st: State, arg1 = ""): PrintsStatus {
  return unwritten("plan_step0_faults");
}

export function plan_step1_faults(st: State, arg1 = ""): PrintsStatus {
  return unwritten("plan_step1_faults");
}

export function plan_step2_faults(st: State, spec = "", plan = "", unasked = ""): PrintsStatus {
  return unwritten("plan_step2_faults");
}

export function plan_step3_faults(st: State, arg1 = ""): PrintsStatus {
  return unwritten("plan_step3_faults");
}

export function plan_step_faults(st: State, arg1: string, plan: string, unasked = ""): PrintsStatus {
  return unwritten("plan_step_faults");
}

export function plan_step_question(st: State, arg1: string): Prints {
  return unwritten("plan_step_question");
}

export function _plan_writer(st: State): StatusOnly<0 | 1 | 2> {
  return unwritten("_plan_writer");
}

export function plan_step_settled(st: State, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("plan_step_settled");
}

export function plan_step_past(st: State, step: string, plan: string): StatusOnly<0 | 1 | 2> {
  return unwritten("plan_step_past");
}

/** Takes the place of reader_facts while plan_step_past runs. */
export function plan_step_past__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("plan_step_past__reader_facts");
}

export function plan_step_ask(st: State, n: string, arg2: string, arg3: string, arg4: string): SetsStatus<"PLAN_ASK_PROMPT", 0 | 1 | 2> {
  return unwritten("plan_step_ask");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
