// payload/scripts/lib/walls.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Prints, PrintsSets, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function wall_libs(st: State, who: string, ...args: string[]): SetsStatus<"_bionic_wall_sourced"> {
  return unwritten("wall_libs");
}

export function _wall_flatten(st: State, _ws: string): Sets<"_WALL_FLAT"> {
  return unwritten("_wall_flatten");
}

export function _wall_screen(st: State, command_text: string): Sets<"_WALL_STRIPPED"> {
  return unwritten("_wall_screen");
}

export function _wall_mentions_git(st: State, command_text: string): StatusOnly {
  return unwritten("_wall_mentions_git");
}

export function _wall_class_read(st: State, arg1: string): Sets<"_WALL_CLASS" | "_WALL_CLASS_LINES" | "_WALL_CLASS_READ" | "_WALL_CLASS_TEXT"> {
  return unwritten("_wall_class_read");
}

export function _wall_tier2_any_case(st: State): StatusOnly {
  return unwritten("_wall_tier2_any_case");
}

export function _wall_cmd_fill(st: State, arg1: string): Sets<"_WALL_CHAIN_CLASS" | "_WALL_CHAIN_COUNT" | "_WALL_HEAD" | "_WALL_SAFE_FLAT"> {
  return unwritten("_wall_cmd_fill");
}

export function wall_seal_home(st: State): StatusOnly<0 | 2> {
  return unwritten("wall_seal_home");
}

export function wall_protect_main(st: State): StatusOnly<0 | 2> {
  return unwritten("wall_protect_main");
}

export function wall_protect_database(st: State): StatusOnly<0 | 2> {
  return unwritten("wall_protect_database");
}

export function _eg_path_fold(st: State, _in: string): Sets<"_EG_FOLD"> {
  return unwritten("_eg_path_fold");
}

export function _eg_git_cwd(st: State, _sub: string): Sets<"_EG_CWD" | "_EG_CWD_SRC" | "_EG_MOVING"> {
  return unwritten("_eg_git_cwd");
}

export function _eg_outside_root(st: State, _d: string): SetsStatus<"_EG_JUR_HELD" | "_EG_JUR_TOP"> {
  return unwritten("_eg_outside_root");
}

export function _eg_commit_count(st: State): Sets<"_EG_COMMITS"> {
  return unwritten("_eg_commit_count");
}

export function _eg_git_globals(st: State, segment: string): SetsStatus<"_EG_GC" | "_EG_NC"> {
  return unwritten("_eg_git_globals");
}

export function _eg_git_only(st: State, arg1: string, _cd = ""): SetsStatus<"_EG_GO_WHY"> {
  return unwritten("_eg_git_only");
}

export function _eg_placed(st: State): SetsStatus<"_EG_PLACED_WHY"> {
  return unwritten("_eg_placed");
}

export function eg_commit_outside_root(st: State): SetsStatus<"_EG_JUR_UNPLACED"> {
  return unwritten("eg_commit_outside_root");
}

export function eg_step_reads_readings(st: State, arg1: string): StatusOnly {
  return unwritten("eg_step_reads_readings");
}

export function eg_plan_reads_readings(st: State, plan: string): StatusOnly {
  return unwritten("eg_plan_reads_readings");
}

export function plan_write_note(st: State): Prints {
  return unwritten("plan_write_note");
}

export function _eg_owe(st: State, arg1: string, arg2: string, arg3: string): Sets<"_EG_OWED"> {
  return unwritten("_eg_owe");
}

export function wall_evidence_gate(st: State): PrintsSets<"BIONIC_WALL_OWED", 0 | 2> {
  return unwritten("wall_evidence_gate");
}

/** Takes the place of refuse while wall_evidence_gate runs. Can end the program with 2, 3. */
export function wall_evidence_gate__refuse(st: State & Voice, mode: string, verb: string, fact: string, fix: string, detail: string): Ends {
  return unwritten("wall_evidence_gate__refuse");
}

export function wall_gate_judge(st: State, repo: string, session: string, step: string, command: string): StatusOnly<0 | 2 | 3> {
  return unwritten("wall_gate_judge");
}

export function _wg_judge(st: State): PrintsSets<"BIONIC_RULINGS_UNREAD" | "BIONIC_RULINGS_WRITER", 0 | 2 | 3> {
  return unwritten("_wg_judge");
}

export function _wg_own(st: State, name: string): StatusOnly {
  return unwritten("_wg_own");
}

export function _eg_outside(st: State): StatusOnly {
  return unwritten("_eg_outside");
}

export function _wg_env(st: State, repo: string, session: string, step: string, command: string): SetsStatus<"BIONIC_DEBTS_PLAN" | "EVENT", 0 | 1 | 2> {
  return unwritten("_wg_env");
}

export function _wg_readings(st: State): Sets<"BIONIC_READINGS"> {
  return unwritten("_wg_readings");
}

export function _wg_debts(st: State): SetsStatus<"BIONIC_DEBTS_OPEN", number> {
  return unwritten("_wg_debts");
}

export function wall_gate_judge_steps(st: State, repo: string, sid: string, cmd: string, ...args: string[]): PrintsStatus<0 | 1 | 2 | 3> {
  return unwritten("wall_gate_judge_steps");
}

/** Takes the place of refuse while wall_gate_judge_steps runs. Can end the program with 3. */
export function wall_gate_judge_steps__refuse(st: State & Voice, mode: string, verb: string, fact: string, fix: string, detail: string): Ends {
  return unwritten("wall_gate_judge_steps__refuse");
}

export function keys_for_tier(st: State, tier: string): Prints {
  return unwritten("keys_for_tier");
}

export function placeholder_cell(st: State, arg1: string): Prints {
  return unwritten("placeholder_cell");
}

export function matrix_auditor_required(st: State): StatusOnly {
  return unwritten("matrix_auditor_required");
}

export function matrix_load(st: State, plan: string): SetsStatus<"MATRIX_CELLS", 0 | 2> {
  return unwritten("matrix_load");
}

export function _matrix_urows(st: State, arg1: string): SetsStatus<"_MATRIX_UROWS", number> {
  return unwritten("_matrix_urows");
}

export function user_confirmed_attributed(st: State, value: string): StatusOnly<number> {
  return unwritten("user_confirmed_attributed");
}

export function matrix_criterion_task(st: State, plan: string, AC: string): PrintsStatus<number> {
  return unwritten("matrix_criterion_task");
}

export function matrix_owing_step(st: State, plan: string, AC: string): Prints {
  return unwritten("matrix_owing_step");
}

export function matrix_owing_open(st: State, plan: string, AC: string): Prints {
  return unwritten("matrix_owing_open");
}

export function matrix_owing_load(st: State, plan: string): SetsStatus<"MATRIX_OWING"> {
  return unwritten("matrix_owing_load");
}

export function _matrix_owing(st: State, arg1: string, arg2: string): Sets<"_MO_OPEN" | "_MO_STEP"> {
  return unwritten("_matrix_owing");
}

export function matrix_row_deferred(st: State, plan: string, owing_step: string, current: string, status: string, open: string): StatusOnly<0 | 1 | 3> {
  return unwritten("matrix_row_deferred");
}

export function matrix_live_row_exit(st: State, AC: string): PrintsStatus<0> {
  return unwritten("matrix_live_row_exit");
}

export function matrix_table_rows(st: State): Prints {
  return unwritten("matrix_table_rows");
}

export function matrix_close_test(st: State, test: string): StatusOnly<number> {
  return unwritten("matrix_close_test");
}

export function matrix_close_rows(st: State, PLAN: string, all = ""): PrintsStatus<0 | 2> {
  return unwritten("matrix_close_rows");
}

export function is_placeholder_value(st: State, v: string): StatusOnly {
  return unwritten("is_placeholder_value");
}

export function deploy_target_named(st: State): StatusOnly {
  return unwritten("deploy_target_named");
}

export function matrix_measure_read(st: State, evidence: string): PrintsStatus {
  return unwritten("matrix_measure_read");
}

export function matrix_measure_facts(st: State): Prints {
  return unwritten("matrix_measure_facts");
}

export function matrix_row_has_verdict(st: State, tier: string, status: string, auditor: string, confirmed: string, waiver: string, evidence: string): StatusOnly {
  return unwritten("matrix_row_has_verdict");
}

export function matrix_row_ruled(st: State, tier: string, status: string, auditor: string, confirmed: string, waiver: string, evidence = ""): StatusOnly<number> {
  return unwritten("matrix_row_ruled");
}

export function matrix_row_owes(st: State, step: string, tier: string, status: string, auditor: string, confirmed: string, waiver: string, deferred: string, evidence: string): PrintsStatus {
  return unwritten("matrix_row_owes");
}

export function matrix_unruled(st: State, PLAN: string, step: string, awaiting: string): PrintsStatus<0 | 2> {
  return unwritten("matrix_unruled");
}

export function matrix_unruled_held(st: State, PLAN: string, step: string, awaiting = ""): PrintsStatus<0 | 2> {
  return unwritten("matrix_unruled_held");
}

export function matrix_row_awaits(st: State, arg1: string, arg2: string, aud: string, arg4: string, arg5: string): StatusOnly<number> {
  return unwritten("matrix_row_awaits");
}

export function matrix_row_person_owes(st: State, tier: string, status: string, auditor: string, confirmed: string, waiver: string): PrintsStatus {
  return unwritten("matrix_row_person_owes");
}

export function matrix_person_owes(st: State, plan: string): PrintsStatus<0 | 2> {
  return unwritten("matrix_person_owes");
}

/** Takes the place of plan_read_criteria while matrix_person_owes runs. */
export function matrix_person_owes__plan_read_criteria(st: State, plan: string): PrintsStatus<number> {
  return unwritten("matrix_person_owes__plan_read_criteria");
}

export function loaded_set(st: State): Prints {
  return unwritten("loaded_set");
}

export function loaded_set_sizes(st: State, dir: string, side: string): Prints {
  return unwritten("loaded_set_sizes");
}

export function eg_review_unanswered_fact(st: State): PrintsStatus<0> {
  return unwritten("eg_review_unanswered_fact");
}

export function eg_review_failing_line(st: State): PrintsStatus<0> {
  return unwritten("eg_review_failing_line");
}

/** Can end the program with 0, 2, 3. */
export function _eg_prelude(st: State & Voice): Sets<"BIONIC_FINDING_CHANNEL" | "BIONIC_FINDING_SUBJECT" | "DEPLOY_TARGET" | "DOCS_ROOT" | "EG_RUN" | "EG_VERDICT" | "EG_VPATH" | "INTENT" | "IS_COMMIT" | "MISPLACED_PLAN" | "MULTI_AGENT" | "PLAN" | "RIGOR" | "SCALE" | "SDLC_VERSION" | "USE_WORKTREE" | "_EG_HEADER" | "_EG_MARKED" | "_EG_OWED" | "_EG_V15" | "_PROOF_FRESH" | "_eg_bound" | "_eg_detail" | "_eg_f" | "_eg_origin" | "f"> {
  return unwritten("_eg_prelude");
}

/** Can end the program with 0, 2, 3. */
export function _eg_refuse_unreadable(st: State & Voice): Ends {
  return unwritten("_eg_refuse_unreadable");
}

/** Can end the program with 0, 2, 3. */
export function _eg_refuse_shape(st: State & Voice): Ends {
  return unwritten("_eg_refuse_shape");
}

export function frontmatter_get(st: State, arg1: string): Prints {
  return unwritten("frontmatter_get");
}

export function _eg_plan_named(st: State): Prints {
  return unwritten("_eg_plan_named");
}

/** Can end the program with 0, 2, 3. */
export function _eg_refuse_misnamed15(st: State & Voice): Ends {
  return unwritten("_eg_refuse_misnamed15");
}

/** Can end the program with 0, 2, 3. */
export function _eg_v15_unreadable(st: State & Voice): Ends {
  return unwritten("_eg_v15_unreadable");
}

/** Can end the program with 0, 2, 3. */
export function _eg_refuse_lowered(st: State & Voice): Acts {
  return unwritten("_eg_refuse_lowered");
}

export function _eg_v15_ask(st: State, arg1: string): Sets<"_EG_OWED"> {
  return unwritten("_eg_v15_ask");
}

/** Can end the program with 0, 2, 3. */
export function _eg_v15_refuse(st: State & Voice): Acts {
  return unwritten("_eg_v15_refuse");
}

export function audit_root(st: State): Prints {
  return unwritten("audit_root");
}

/** Takes the place of bionic_finding_root while _eg_prelude runs. */
export function _eg_prelude__bionic_finding_root(st: State): Prints {
  return unwritten("_eg_prelude__bionic_finding_root");
}

export function _eg_reading_gaps(st: State, rigor: string): Prints {
  return unwritten("_eg_reading_gaps");
}

/** Can end the program with 0, 2, 3. */
export function _eg_refuse_readings(st: State & Voice, subject: string, rigor: string): Sets<"_eg_detail"> {
  return unwritten("_eg_refuse_readings");
}

/** Can end the program with 0, 2, 3. */
export function _eg_refuse_floor_absent(st: State & Voice, arg1: string): Sets<"_eg_detail"> {
  return unwritten("_eg_refuse_floor_absent");
}

export function _eg_roster_path(st: State): Prints {
  return unwritten("_eg_roster_path");
}

/** Can end the program with 0, 2, 3. */
export function refuse_unlaunched_rows(st: State & Voice, arg1: string): Sets<"_eg_detail"> {
  return unwritten("refuse_unlaunched_rows");
}

export function k2_step_num(st: State): Prints {
  return unwritten("k2_step_num");
}

/** Can end the program with 0, 2, 3. */
export function validate_approved_by(st: State & Voice): Acts {
  return unwritten("validate_approved_by");
}

/** Can end the program with 0, 2, 3. */
export function validate_prototype_no_matrix_row(st: State & Voice): Sets<"_eg_detail"> {
  return unwritten("validate_prototype_no_matrix_row");
}

export function _eg_commit_repo(st: State): Sets<"_EG_REPO"> {
  return unwritten("_eg_commit_repo");
}

/** Can end the program with 0, 2, 3. */
export function validate_net_zero(st: State & Voice): Sets<"GIT_INDEX_FILE" | "_eg_detail"> {
  return unwritten("validate_net_zero");
}

/** Can end the program with 0, 2, 3. */
export function _eg_arms(st: State & Voice): Ends {
  return unwritten("_eg_arms");
}

export function _eg_wt_name(st: State, _d: string): Prints {
  return unwritten("_eg_wt_name");
}

export function _eg_git_wt_name(st: State, _d: string): SetsStatus<"_EG_GITWT" | "_EG_GITWT_FOREIGN", 0 | 4> {
  return unwritten("_eg_git_wt_name");
}

/** Can end the program with 0, 2, 3. */
export function _eg_row_for_worktree(st: State & Voice, _want: string): SetsStatus<"_EG_ROW" | "_EG_ROW_DUP", number> {
  return unwritten("_eg_row_for_worktree");
}

export function _eg_v15_tree_rows(st: State, plan = "", tree_name = ""): PrintsStatus<number> {
  return unwritten("_eg_v15_tree_rows");
}

/** Can end the program with 0, 2, 3. */
export function _eg_v15_row_for_tree(st: State & Voice, tree_name: string): SetsStatus<"_EG_ROW" | "_EG_ROW_DUP", number> {
  return unwritten("_eg_v15_row_for_tree");
}

/** Can end the program with 0, 2, 3. */
export function _eg_v15_approved(st: State & Voice, key: string): StatusOnly {
  return unwritten("_eg_v15_approved");
}

/** Can end the program with 0, 2, 3. */
export function _eg_v15_step_asks(st: State & Voice): Acts {
  return unwritten("_eg_v15_step_asks");
}

export function _eg_v15_trees(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("_eg_v15_trees");
}

export function _eg_v15_kind_rows(st: State, plan: string, kind: string): PrintsStatus<number> {
  return unwritten("_eg_v15_kind_rows");
}

export function validate_requirements_pointer(st: State): Acts {
  return unwritten("validate_requirements_pointer");
}

/** Can end the program with 0, 2, 3. */
export function block_matrix(st: State & Voice, fact: string, fix: string, observation: string, repair_prose: string): Ends {
  return unwritten("block_matrix");
}

export function matrix_is_placeholder(st: State, arg1: string): StatusOnly {
  return unwritten("matrix_is_placeholder");
}

export function _eg_matrix_once(st: State): SetsStatus<"_EG_MATRIX_RC", 0 | 2> {
  return unwritten("_eg_matrix_once");
}

/** Can end the program with 0, 2, 3. */
export function validate_matrix(st: State & Voice): Sets<"_eg_f"> {
  return unwritten("validate_matrix");
}

export function walk_mode(st: State): Prints {
  return unwritten("walk_mode");
}

export function resolve_walk_path(st: State, arg1: string): Prints {
  return unwritten("resolve_walk_path");
}

/** Can end the program with 0, 2, 3. */
export function validate_walk_artifact(st: State & Voice): Acts {
  return unwritten("validate_walk_artifact");
}

export function env_split_entries(st: State, arg1: string): Prints {
  return unwritten("env_split_entries");
}

export function log_finding_quiet(st: State, arg1: string, arg2: string): Acts {
  return unwritten("log_finding_quiet");
}

export function _eg_v15_walk_envs(st: State, plan = ""): PrintsStatus<number> {
  return unwritten("_eg_v15_walk_envs");
}

/** Can end the program with 0, 2, 3. */
export function validate_environments(st: State & Voice): Acts {
  return unwritten("validate_environments");
}

/** Can end the program with 0, 2, 3. */
export function validate_dispatch_ledger(st: State & Voice): Sets<"_eg_detail"> {
  return unwritten("validate_dispatch_ledger");
}

export function validate_merge_target(st: State): Acts {
  return unwritten("validate_merge_target");
}

/** Can end the program with 0, 2, 3. */
export function dispatch(st: State & Voice): Acts {
  return unwritten("dispatch");
}

/** Can end the program with 0, 2, 3. */
export function _eg_body(st: State & Voice): Ends {
  return unwritten("_eg_body");
}

export function wall_farm_out_reminder(st: State): SetsStatus<"_FO_SHORT_CAN" | "_FO_SHORT_FLOOR_MS" | "_FO_SHORT_WHY", 0 | 1 | 2> {
  return unwritten("wall_farm_out_reminder");
}

export function log_event(st: State, arg1: string, arg2: string): Acts {
  return unwritten("log_event");
}

export function emit_deny(st: State, arg1: string, arg2: string): StatusOnly<2> {
  return unwritten("emit_deny");
}

export function emit_nudge(st: State, arg1: string, arg2: string): StatusOnly<1> {
  return unwritten("emit_nudge");
}

export function scrub_secrets(st: State, input: string): Prints {
  return unwritten("scrub_secrets");
}

export function deny_reason(st: State, arg1: string, arg2: string): Prints {
  return unwritten("deny_reason");
}

export function _fo_short_limit(st: State): Sets<"_FO_SHORT_MS"> {
  return unwritten("_fo_short_limit");
}

export function _fo_short_pass(st: State, _t?: string): SetsStatus<"WALL_SHORT_KILL_AFTER" | "_FO_SHORT_WHY"> {
  return unwritten("_fo_short_pass");
}

export function _fo_short_can(st: State): Sets<"_FO_SHORT_CAN" | "_FO_SHORT_WHY"> {
  return unwritten("_fo_short_can");
}

export function role_for_class(st: State, arg1: string): Prints {
  return unwritten("role_for_class");
}

export function classify_tier1(st: State, c?: string): SetsStatus<"CLASS" | "ROLE"> {
  return unwritten("classify_tier1");
}

export function emit_tier1(st: State, arg1: string, arg2: string): StatusOnly<1 | 2> {
  return unwritten("emit_tier1");
}

export function classify_tier2(st: State, c: string): SetsStatus<"CLASS" | "ROLE"> {
  return unwritten("classify_tier2");
}

export function nudge_once(st: State, arg1: string, arg2: string): StatusOnly {
  return unwritten("nudge_once");
}

export function _wall_poker_contract_verb(st: State, arg1: string): SetsStatus<"_WALL_POKER_SHOWN" | "_WALL_POKER_VERB"> {
  return unwritten("_wall_poker_contract_verb");
}

export function _wall_expand(st: State, arg1: string): Sets<"_WALL_EXPANDED"> {
  return unwritten("_wall_expand");
}

export function _wall_unread(st: State, arg1: string, arg2: string): Acts {
  return unwritten("_wall_unread");
}

export function wall_ask(st: State): SetsStatus<"BIONIC_WALL_ASKS", 0 | 2 | 3> {
  return unwritten("wall_ask");
}

export function _wall_sh_word(st: State, text: string): Sets<"_WALL_WORD"> {
  return unwritten("_wall_sh_word");
}

export function _wall_harness_shell(st: State): SetsStatus<"_WALL_HSHELL"> {
  return unwritten("_wall_harness_shell");
}

export function _bsg_cd_walk(st: State): Sets<"_BSG_STAMP_DIR" | "_BSG_UNPLACED"> {
  return unwritten("_bsg_cd_walk");
}

export function _door_in_tree(st: State): Sets<"_DOOR_HERE"> {
  return unwritten("_door_in_tree");
}

export function _bsg_suites(st: State): Sets<"_BSG_RUNNER" | "_BSG_SUITES"> {
  return unwritten("_bsg_suites");
}

export function wall_booked_argv(st: State, _cmd: string, ...args: string[]): SetsStatus<"WALL_BOOKED_ARGV"> {
  return unwritten("wall_booked_argv");
}

export function _bsg_booked_class(st: State, class_: string): StatusOnly {
  return unwritten("_bsg_booked_class");
}

export function _bsg_agent(st: State): Sets<"_BSG_AGENT"> {
  return unwritten("_bsg_agent");
}

export function _bsg_wrap_text(st: State, arg1: string): SetsStatus<"_BSG_WRAP_TEXT" | "_BSG_WRAP_WHY"> {
  return unwritten("_bsg_wrap_text");
}

export function _bsg_stage_input(st: State, arg1: string, _t = ""): SetsStatus<"_BSG_WRAP_TEXT"> {
  return unwritten("_bsg_stage_input");
}

export function _bsg_review_mark(st: State): Sets<"_BSG_MARK"> {
  return unwritten("_bsg_review_mark");
}

export function _bsg_wrap_only(st: State): StatusOnly {
  return unwritten("_bsg_wrap_only");
}

export function _bsg_own_row(st: State): SetsStatus<"_BSG_DL_OWN" | "_BSG_DL_TARGET"> {
  return unwritten("_bsg_own_row");
}

export function _bsg_own_reviews_part(st: State): SetsStatus<"_BSG_RP_KIND"> {
  return unwritten("_bsg_own_reviews_part");
}

export function _bsg_rp_kind(st: State): SetsStatus<"_BSG_RP_KIND", number> {
  return unwritten("_bsg_rp_kind");
}

export function place_moving_line(st: State, _s: string): Prints {
  return unwritten("place_moving_line");
}

export function _bsg_under(st: State, path: string, dir: string): StatusOnly {
  return unwritten("_bsg_under");
}

export function _bsg_git_relocates(st: State): SetsStatus<"_BSG_JUR_WHY"> {
  return unwritten("_bsg_git_relocates");
}

export function _bsg_commit_outside(st: State): SetsStatus<"_BSG_JUR_WHY"> {
  return unwritten("_bsg_commit_outside");
}

export function _bsg_own_amend(st: State): SetsStatus<"_BSG_AM_OWN" | "_BSG_AM_TARGET" | "_BSG_AM_UPD"> {
  return unwritten("_bsg_own_amend");
}

export function _bsg_budget_read(st: State): SetsStatus<"BUDGET_STATED" | "RE_EXECUTES" | "SUITES_ALLOWED" | "_BUDGET_ROW" | "_BUDGET_ROW_NAME"> {
  return unwritten("_bsg_budget_read");
}

export function _bsg_row_read(st: State): Sets<"_BSG_ROW" | "_BSG_ROW_NAME"> {
  return unwritten("_bsg_row_read");
}

export function wall_background_suite_guard(st: State): SetsStatus<"BIONIC_FINDING_CHANNEL" | "BIONIC_FINDING_SUBJECT" | "_BSG_AM_OWN" | "_BSG_AM_TARGET" | "_BSG_CLAIM_CWD" | "_BSG_MARK" | "_BSG_RUNS" | "_bg_fix" | "_bg_k" | "_bg_run" | "_bg_t", 0 | 1 | 2> {
  return unwritten("wall_background_suite_guard");
}

/** Takes the place of bionic_finding_root while wall_background_suite_guard runs. */
export function wall_background_suite_guard__bionic_finding_root(st: State): Prints {
  return unwritten("wall_background_suite_guard__bionic_finding_root");
}

export function _wall_stash_run(st: State, command: string): PrintsStatus {
  return unwritten("_wall_stash_run");
}

export function wall_stash(st: State): StatusOnly<0 | 2> {
  return unwritten("wall_stash");
}

export function wall_memory_store(st: State): StatusOnly<0 | 2> {
  return unwritten("wall_memory_store");
}

export function wall_commit_unjudged(st: State): StatusOnly<0 | 2> {
  return unwritten("wall_commit_unjudged");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
