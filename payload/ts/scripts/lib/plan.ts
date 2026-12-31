// payload/scripts/lib/plan.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Prints, PrintsStatus, SetsStatus, StatusOnly } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function plan_integration_branch(st: State, plan: string): Prints {
  return unwritten("plan_integration_branch");
}

export function plan_scale(st: State, plan: string): Prints {
  return unwritten("plan_scale");
}

export function plan_step_document(st: State, plan: string, step: string): Prints {
  return unwritten("plan_step_document");
}

export function plan_requirements_file(st: State, arg1: string): Prints {
  return unwritten("plan_requirements_file");
}

export function plan_step_changed(st: State, plan: string, step: string): StatusOnly {
  return unwritten("plan_step_changed");
}

export function plan_goal_paragraph(st: State, f: string): Prints {
  return unwritten("plan_goal_paragraph");
}

export function _plan_first_sentence(st: State, text: string): Prints {
  return unwritten("_plan_first_sentence");
}

export function _plan_matrix_acs(st: State, plan: string): PrintsStatus<number> {
  return unwritten("_plan_matrix_acs");
}

/** Takes the place of reader_facts while _plan_matrix_acs runs. */
export function _plan_matrix_acs__reader_facts(st: State, plan: string, index = "", key = ""): PrintsStatus<number> {
  return unwritten("_plan_matrix_acs__reader_facts");
}

export function _plan_task_theme(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("_plan_task_theme");
}

export function plan_themes(st: State, plan: string): Prints {
  return unwritten("plan_themes");
}

export function _plan_theme_reads(st: State, plan: string): Prints {
  return unwritten("_plan_theme_reads");
}

export function plan_goals(st: State, plan: string): Prints {
  return unwritten("plan_goals");
}

export function plan_goal_slug(st: State, theme: string): Prints {
  return unwritten("plan_goal_slug");
}

export function plan_one_file_median(st: State, plan: string, rep: string): PrintsStatus<number> {
  return unwritten("plan_one_file_median");
}

export function plan_goal_status(st: State, state: string): Prints {
  return unwritten("plan_goal_status");
}

export function plan_goal_measure(st: State, measure: string, reading: string): Prints {
  return unwritten("plan_goal_measure");
}

export function plan_cut(st: State, t: string): SetsStatus<"PLAN_CUT_HEAD" | "PLAN_CUT_REST"> {
  return unwritten("plan_cut");
}

export function plan_task_title(st: State, t: string): Prints {
  return unwritten("plan_task_title");
}

export function plan_goals_read(st: State, plan: string, rec: string, rep: string): Prints {
  return unwritten("plan_goals_read");
}

export function _plan_goal_record(st: State, reader: string): SetsStatus<"PLAN_GOAL_RECORD"> {
  return unwritten("_plan_goal_record");
}

export function plan_goal_verdict(st: State, record: string): PrintsStatus<number> {
  return unwritten("plan_goal_verdict");
}

export function plan_goal_records(st: State, plan: string): Prints {
  return unwritten("plan_goal_records");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
