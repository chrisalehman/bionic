// hooks/poker/line.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function row_writer(st: State, ...args: string[]): SetsStatus<"ROW_WRITER"> {
  return unwritten("row_writer");
}

/** Can end the program with 0, 1, 2, 3. */
export function deliver_check(st: State & Voice): Sets<"RL_ARTIFACT" | "RL_AT" | "RL_COMMIT"> {
  return unwritten("deliver_check");
}

export function _lr_reader(st: State): StatusOnly {
  return unwritten("_lr_reader");
}

export function _lr_plan(st: State, arg1: string): PrintsStatus {
  return unwritten("_lr_plan");
}

export function landing_unmeasured(st: State, arg1: string): StatusOnly {
  return unwritten("landing_unmeasured");
}

export function landing_report(st: State, arg1: string, project_root: string, rows_yes: string, instant = ""): PrintsStatus<0 | 2> {
  return unwritten("landing_report");
}

export function _lr_made(st: State, src: string, root: string, instant: string): PrintsSets<"_G_ROWS" | "_R_state", 0 | 2> {
  return unwritten("_lr_made");
}

export function hand_holds_report(st: State, landing_record: string, project_root: string, plan: string, ...args: string[]): PrintsStatus<0 | 2> {
  return unwritten("hand_holds_report");
}

export function hand_holds_window(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("hand_holds_window");
}

export function hand_holds_verb(st: State, rec: string, root: string, plan: string, since: string, until: string): PrintsStatus<0 | 2> {
  return unwritten("hand_holds_verb");
}

/** Can end the program with 0, 1, 2, 3. */
export function record_row_land(st: State & Voice, row: string, given: { readonly PV_PLAN?: string; readonly PV_REPO?: string } = {}): Ends {
  return unwritten("record_row_land");
}

export function part_target_row(st: State, rec: string, root: string): SetsStatus<"PT_HEAD"> {
  return unwritten("part_target_row");
}

export function part_target(st: State, plan: string, root: string, rec = ""): Sets<"PT_BRANCH" | "PT_HEAD" | "PT_SAID" | "PT_TREE"> {
  return unwritten("part_target");
}

/** Can end the program with 1, 2. */
export function part_land(st: State, kind: string, part: string, message: string, reflog_words: string, arg5: string): Acts {
  return unwritten("part_land");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_reviews_part(st: State & Voice): Ends {
  return unwritten("poker_verb_reviews_part");
}

/** Can end the program with 4. */
export function publish_failed(st: State, working_branch: string, head: string, what_failed: string, cause: string): Ends {
  return unwritten("publish_failed");
}

export function publish_push(st: State, arg1: string, arg2: string): PrintsStatus<number> {
  return unwritten("publish_push");
}

/** Can end the program with 2. */
export function publish_account(st: State): Acts {
  return unwritten("publish_account");
}

/** Can end the program with 1, 2. */
export function release_approve(st: State, head: string, version: string): Acts {
  return unwritten("release_approve");
}

/** Can end the program with 1, 2. */
export function release_record(st: State, url: string, working_branch: string, head: string, base: string, publish: string): Acts {
  return unwritten("release_record");
}

export function release_merge_say(st: State, arg1: string, arg2: string): Prints {
  return unwritten("release_merge_say");
}

/** Can end the program with 0, 1, 2, 3, 4. */
export function poker_verb_release(st: State & Voice): Ends {
  return unwritten("poker_verb_release");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_correction(st: State & Voice): Ends {
  return unwritten("poker_verb_correction");
}

export function correction_outside(st: State, from: string, to: string, release: string): PrintsStatus<number> {
  return unwritten("correction_outside");
}

export function correction_span(st: State, input: string, release: string): Prints {
  return unwritten("correction_span");
}

export function pr_facts(st: State, plan: string, docs_root: string, tree: string): PrintsStatus<0 | 2> {
  return unwritten("pr_facts");
}

export function pr_template_shape(st: State, template: string): PrintsStatus<number> {
  return unwritten("pr_template_shape");
}

export function pr_proof(st: State, input: string, table_header: string, separator: string): Prints {
  return unwritten("pr_proof");
}

export function pr_body(st: State, plan: string, docs_root: string, tree: string): PrintsStatus {
  return unwritten("pr_body");
}

export function pr_summary_file(st: State, plan: string): PrintsStatus {
  return unwritten("pr_summary_file");
}

export function pr_title(st: State, plan: string): PrintsStatus {
  return unwritten("pr_title");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_pr_facts(st: State & Voice): Ends {
  return unwritten("poker_verb_pr_facts");
}

export function known_limits_part(st: State, plan: string): PrintsSets<"KL_UNSTATED", 0 | 1 | 2> {
  return unwritten("known_limits_part");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_known_limits_part(st: State & Voice): Ends {
  return unwritten("poker_verb_known_limits_part");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_release_note(st: State & Voice, ...args: string[]): Ends {
  return unwritten("poker_verb_release_note");
}

/** Can end the program with 0, 1, 2, 3. */
export async function poker_verb_queue(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_queue");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
