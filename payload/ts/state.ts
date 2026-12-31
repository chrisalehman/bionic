// Written by tools/ts/declare.ts from the shell, never by hand. What a running script holds: the shell's own state, and every
// variable that functions of the shell share, or that one of them keeps from call to call, under its own name. Each stands with
// the script or library that owns it: the one that sets it, or the one the others set it for.
import type { Answer, Said, Shell, StandIns, StatusOnly, Voice } from "./shapes.ts";
import type { bionic_finding_root } from "./hooks/canonical-sdlc-governing-skill.ts";
import type { poker_owed_close } from "./hooks/session-poker.ts";
import type { _log_put } from "./scripts/lib/log.ts";
import type { owed_list } from "./scripts/lib/owed.ts";
import type { plan_read_criteria } from "./scripts/lib/plan-read.ts";
import type { reader_events, reader_facts } from "./scripts/lib/reader.ts";
import type { refuse } from "./scripts/lib/refuse.ts";
import type { _units_held_cmd, _units_live } from "./scripts/lib/units.ts";
import { load as load_poker_judge } from "./hooks/poker/judge.ts";
import { load as load_poker_line } from "./hooks/poker/line.ts";
import { load as load_poker_plan } from "./hooks/poker/plan.ts";
import { load as load_poker_proof } from "./hooks/poker/proof.ts";
import { load as load_poker_roster } from "./hooks/poker/roster.ts";
import { load as load_poker_sitrep } from "./hooks/poker/sitrep.ts";
import { load as load_poker_tick } from "./hooks/poker/tick.ts";
import { load as load_lib_acts } from "./scripts/lib/acts.ts";
import { load as load_lib_agents } from "./scripts/lib/agents.ts";
import { load as load_lib_alias } from "./scripts/lib/alias.ts";
import { load as load_lib_alive } from "./scripts/lib/alive.ts";
import { load as load_lib_anchors } from "./scripts/lib/anchors.ts";
import { load as load_lib_archive } from "./scripts/lib/archive.ts";
import { load as load_lib_binding } from "./scripts/lib/binding.ts";
import { load as load_lib_brief } from "./scripts/lib/brief.ts";
import { load as load_lib_ceilings } from "./scripts/lib/ceilings.ts";
import { load as load_lib_checks } from "./scripts/lib/checks.ts";
import { load as load_lib_cmd_class } from "./scripts/lib/cmd-class.ts";
import { load as load_lib_context } from "./scripts/lib/context.ts";
import { load as load_lib_deps } from "./scripts/lib/deps.ts";
import { load as load_lib_detach } from "./scripts/lib/detach.ts";
import { load as load_lib_detect } from "./scripts/lib/detect.ts";
import { load as load_lib_dispatch } from "./scripts/lib/dispatch.ts";
import { load as load_lib_english } from "./scripts/lib/english.ts";
import { load as load_lib_env } from "./scripts/lib/env.ts";
import { load as load_lib_fields } from "./scripts/lib/fields.ts";
import { load as load_lib_fill } from "./scripts/lib/fill.ts";
import { load as load_lib_fold } from "./scripts/lib/fold.ts";
import { load as load_lib_follow } from "./scripts/lib/follow.ts";
import { load as load_lib_gate } from "./scripts/lib/gate.ts";
import { load as load_lib_git_argv } from "./scripts/lib/git-argv.ts";
import { load as load_lib_grant } from "./scripts/lib/grant.ts";
import { load as load_lib_handoff } from "./scripts/lib/handoff.ts";
import { load as load_lib_host } from "./scripts/lib/host.ts";
import { load as load_lib_jit } from "./scripts/lib/jit.ts";
import { load as load_lib_keys } from "./scripts/lib/keys.ts";
import { load as load_lib_line } from "./scripts/lib/line.ts";
import { load as load_lib_loader } from "./scripts/lib/loader.ts";
import { load as load_lib_log } from "./scripts/lib/log.ts";
import { load as load_lib_markers } from "./scripts/lib/markers.ts";
import { load as load_lib_notify } from "./scripts/lib/notify.ts";
import { load as load_lib_observe } from "./scripts/lib/observe.ts";
import { load as load_lib_opinion } from "./scripts/lib/opinion.ts";
import { load as load_lib_owed } from "./scripts/lib/owed.ts";
import { load as load_lib_patrol } from "./scripts/lib/patrol.ts";
import { load as load_lib_placement } from "./scripts/lib/placement.ts";
import { load as load_lib_plan_read } from "./scripts/lib/plan-read.ts";
import { load as load_lib_plan } from "./scripts/lib/plan.ts";
import { load as load_lib_proof } from "./scripts/lib/proof.ts";
import { load as load_lib_prose } from "./scripts/lib/prose.ts";
import { load as load_lib_reader } from "./scripts/lib/reader.ts";
import { load as load_lib_refuse } from "./scripts/lib/refuse.ts";
import { load as load_lib_release_early } from "./scripts/lib/release-early.ts";
import { load as load_lib_resources } from "./scripts/lib/resources.ts";
import { load as load_lib_root } from "./scripts/lib/root.ts";
import { load as load_lib_roots } from "./scripts/lib/roots.ts";
import { load as load_lib_roster } from "./scripts/lib/roster.ts";
import { load as load_lib_run } from "./scripts/lib/run.ts";
import { load as load_lib_scale } from "./scripts/lib/scale.ts";
import { load as load_lib_seal } from "./scripts/lib/seal.ts";
import { load as load_lib_session } from "./scripts/lib/session.ts";
import { load as load_lib_shell } from "./scripts/lib/shell.ts";
import { load as load_lib_slots } from "./scripts/lib/slots.ts";
import { load as load_lib_stop } from "./scripts/lib/stop.ts";
import { load as load_lib_suite } from "./scripts/lib/suite.ts";
import { load as load_lib_time } from "./scripts/lib/time.ts";
import { load as load_lib_units } from "./scripts/lib/units.ts";
import { load as load_lib_walls } from "./scripts/lib/walls.ts";
import { load as load_lib_width } from "./scripts/lib/width.ts";
import { load as load_lib_worktree } from "./scripts/lib/worktree.ts";
import { load as load_lib_write_gate } from "./scripts/lib/write-gate.ts";

/** A question of the reader, or another function whose text and status are both passed on by what runs it. */
export type Question<Rc extends number = number> = (st: State, ...args: string[]) => Answer<Rc>;
/** A function handed to one that runs it and lets it write, or catches its end. */
export type Handed = (st: State & Voice, ...args: string[]) => Said | Promise<Said>;
/** One that may run in a process of its own: `name` is its name in the entry's table of parts. */
export interface Part {
  readonly name: string;
  readonly run: Handed;
}
/** A judge of a hook, handed the event's name: what it writes is caught, and the status is its verdict. */
export type Duty = (st: State & Voice, event: string) => Said;
/** Says yes, by 0, or no of one value. */
export type Detector = (st: State, v: string) => StatusOnly;
/** What was an awk program handed over: it reads the whole text and gives what it printed and its exit. */
export type Filter = (text: string) => Answer;

/** The functions that some script puts another in the place of. */
export interface Replaced {
  _log_put: typeof _log_put;
  _units_held_cmd: typeof _units_held_cmd;
  _units_live: typeof _units_live;
  bionic_finding_root: typeof bionic_finding_root;
  owed_list: typeof owed_list;
  plan_read_criteria: typeof plan_read_criteria;
  poker_owed_close: typeof poker_owed_close;
  reader_events: typeof reader_events;
  reader_facts: typeof reader_facts;
  refuse: typeof refuse;
}

/**
 * A text that is not set is empty, a list without elements. A number that is not set is an empty text where nothing sets it
 * when its library is loaded. A name given for the length of one call, which functions further down read, is put here by the
 * function it is given to, and put back.
 */
export interface State extends Shell {
  standIns: StandIns<Replaced>;
  // agents-src/render.sh
  BLOCK_DIR: string; FILLED: string; FP_TOKEN: string; HOW_PLACEHOLDER: string; MANIFEST: string; MANIFEST_REL: string; MODE: string; OPINION_LIB: string;
  OPINION_LIB_REL: string; OUT_ROOT: string; PLAN_LIB: string; PLAN_LIB_REL: string; PLUGIN_JSON: string; PLUGIN_JSON_REL: string; ROLES: string;
  SRC_DIR: string; SRC_ROOT: string; VERSION_PLACEHOLDER: string;
  // hooks/bash-walls.sh
  BIONIC_BOUND_PLAN: string; BIONIC_DEADLINE_SOFT: string; BIONIC_SEAL_HIT: string; BIONIC_SEAL_HOME: string; BIONIC_STASH_RUN: string;
  BIONIC_UNJUDGED: string; BW_NOTHING: string;
  // hooks/canonical-sdlc-governing-skill.sh
  BASENAME: string; FILE_PATH: string; GS_FINDING_ROOT: string; GS_HEADER: string; GS_PAGE: string; RIGOR_OVERRIDE: string; TOOL: string;
  // hooks/dispatch-preflight.sh
  ABSENT: string; ACK_LEDGER_FILE: string; DP_ADMITTED: string; DP_AGENT_ID: string; DP_BOUND_REC: string; DP_BOUND_ROW: string; DP_BOUND_TREE: string;
  DP_CONTRACT: string; DP_LIVE_SID: string; DP_LIVE_WRITER: string; DP_MINE_AWK: string; DP_MSG_BODY: string; DP_MSG_TO: string;
  DP_NAME_AMBIG_SAY: number | ""; DP_NAME_ROW: string; DP_NAME_ROWS: string; DP_PROTOTYPE: string; DP_RECORDED: string; DP_ROW: string; DP_ROW_NAME: string;
  DP_TWINS_SAID: string; PREFLIGHT_CMD: string; _rolefile: string;
  // hooks/execution-recorder.sh
  BIONIC_START_PUSH_MAX: number; START_CLOCK_KEEP_S: number; START_CLOCK_SHARE_S: number; START_CONTEXT_DIR: string; START_ID: string; START_IN: string;
  START_IN_Q: string; START_JOIN_WINDOW_S: number; START_NOW: string; START_TYPE: string; TERMS_DELIVERED: string; TERMS_NAME: string;
  _ROSTER_SH_LOADED: number | "";
  // hooks/permission-answer.sh
  PA_ANSWERED: number; PA_ASKER: string; PA_FACTS: readonly string[]; PA_HEAD: string; PA_NL: string; PA_STAGE: string; PA_TOOL: string;
  // hooks/poker/judge.sh
  PV_AWAIT8: string; PV_HEAD8: string; PV_HOW: string; PV_INTEG: string; PV_ORDER: string; _WG_HELD: string;
  // hooks/poker/line.sh
  KL_UNSTATED: string; PR_KL_NONE: string; PR_TITLE_MAX: number; PR_WRITTEN: string; PT_BRANCH: string; PT_HEAD: string; PT_SAID: string; PT_TREE: string;
  PUBLISH_EXIT_OUTWARD: number; RL_ARTIFACT: string; RL_AT: string; RL_COMMIT: string; RL_WALK: string; ROW_WRITER: string; c: string; docs: string;
  facts: string; log: string;
  // hooks/poker/plan.sh
  BFB_UNITS: string; BRF_CELLS: string; OR_WAS: string; PBF_FROM: string; PBF_LINES: string; POKER_LOOP_SAID: string; RR_ACT: readonly string[];
  RR_ACW: readonly string[]; RR_AGAIN: string; RR_ANS: string; RR_ASIDE: string; RR_AT: string; RR_BEFORE: string; RR_CALLF: string; RR_CARRY: string;
  RR_CHG: string; RR_CP: string; RR_D: string; RR_DDO: readonly string[]; RR_DIR: string; RR_DLAB: readonly string[]; RR_DO: readonly string[];
  RR_DROPPED: string; RR_EARLY: string; RR_ELSE: readonly string[]; RR_EVS: string; RR_FAILED: string; RR_FLINES: string; RR_GOALS: string; RR_GROWTH: string;
  RR_H8: string; RR_HAP: string; RR_HEAD: string; RR_HFACTS: string; RR_HH: string; RR_INTO: string; RR_KEY: readonly string[]; RR_KIND: readonly string[];
  RR_LANDED: string; RR_MEASURES: string; RR_MISS: string; RR_N: string; RR_ODO: readonly string[]; RR_OLAB: readonly string[]; RR_OWED: string;
  RR_PICK: readonly string[]; RR_PROJ: string; RR_PROOF: string; RR_PROWS: string; RR_RB: string; RR_REFS: string; RR_REL: string; RR_REVIEWS: string;
  RR_SETTLE: string; RR_SOFAR: string; RR_STANDS: string; RR_STATED: readonly string[]; RR_SUBJ: readonly string[]; RR_TACC: string; RR_TOTAL: string;
  RR_TR: string; RR_TREG: string; RR_UNP: string; RR_WHYS: readonly string[]; ST_ANS: string; ST_ROW: string; TA_CUR: string; TA_PLAN: string; TA_POL: string;
  TA_RC: string; TA_ROW: string; cut: string; got: string; owes: string;
  // hooks/poker/proof.sh
  AM_FIELDS: readonly string[]; AM_KEPT: string; AP_N: string; AP_RK: string; AP_STF: readonly string[]; AP_WHO: string; FM_AC: string; FM_OLD: string;
  FM_W: string; PF_BR: string; PF_CALLS: string; PF_EV: readonly string[]; PF_FROMH: string; PF_PARENT: string; PF_RUNAT: string; PF_RUNRC: string;
  PF_SW: string; PF_WT: string; POKER_HOLD: string; PROOF_RECORD_SHAPE: string; WALK_DONE: string; WALK_EV: readonly string[]; WALK_HEAD: string;
  WALK_LEFT: string; WALK_N: string; WALK_PLAN: string; WALK_REFUTED: string; WALK_REL: string; WALK_WAVE: string; WALK_WHY: string;
  _PROOF_VERDICTS_AWK: string;
  // hooks/poker/roster.sh
  ADOPT_WROTE: string; AGENT_RUNS: string; SR_RC: string;
  // hooks/poker/sitrep.sh
  DF_WAY: string; DG_SAID: string; DP_OPTS: string; HO_AGENTS: string; HO_CLOSED: string; HO_E: string; HO_HEADS: string; HO_LEDGER: string; HO_MODE: string;
  HO_NOROWS: string; HO_NOW: string; HO_N_AG: string; HO_N_RUN: string; HO_PATROL: string; HO_PLAN_REL: string; HO_ROWS: string; HO_RUNS: string;
  HO_SLUG: string; HO_TREE: string; HO_VER: string; RS_RECAP: string; RS_RECAP_REL: string; SCL_HEAD: string; SCL_LOG: string; SG_ASKS: string;
  SG_BASIS: string; SG_CORRECT: string; SG_C_APPR: string; SG_C_EL: string; SG_C_FC: string; SG_C_FCW: string; SG_C_NOW: string; SG_C_SHARE: string;
  SG_FALSE: string; SG_GOAL: string; SG_GOAL_LINES: string; SG_K_CHAIN: string; SG_K_UNSCALED: string; SG_K_WAITS: string; SG_LAST: string;
  SG_LINE_CLOSE: string; SG_NAME: string; SG_NOWW: string; SG_PACE: string; SG_PREDICTED: string; SG_PROJECT: string; SG_P_TIME: string; SG_P_WORK: string;
  SG_QUEUE: string; SG_RELEASE: string; SG_REVIEWS: string; SG_SO_FAR: string; SG_STARTED: string; SG_STEP: string; SG_STEPS: string; SG_STOPS: string;
  SG_TASKCOUNT: string; SG_TASKS: string; SG_TICK_PLAN: string; SG_T_CAP: string; SG_T_FINDINGS: string; SG_T_NAME: string; SG_T_REVIEWS: string;
  SG_T_REVIEWS_UNIT: string; SG_T_REVIEWS_WHAT: string; SG_T_RUN: string; SG_T_SCHEDULE: string; SG_T_STANDING: string; SG_T_TOTAL: string;
  SG_T_VERSIONS: string; SG_T_WHOLE: string; SG_UNCHECKED: string; SG_UNREAD: string; SG_WASTE: string; SG_WAVE: string; SG_W_ADDED: string;
  SG_W_CAUSES: string; SG_W_DROPPED: string; SG_W_LANDED: string; SG_W_LEFT: string; SG_W_PLANNED: string; SG_W_TT: string; SG_W_WIDTH: string;
  SG_X_FAILED: string; SG_X_IDLE: string; SG_X_NARROW: string; SG_X_RUNS: string; SG_X_WAIT: string; SITREP_LINE_FACTS: string; SITREP_RED_TABLE: string;
  SITREP_SHEET_HEAD: string; SITREP_STEP_NAMES: string; SR_FC: string; SR_FCLASS: string; SR_FI: string; SR_FLAST: string; SR_FSEG: string; SR_FT: string;
  SR_FX: string; _SITREP_EPOCH_AWK: string; _SITREP_FACTS: string; _SITREP_FACTS_FILE: string; _SITREP_FACTS_PLAN: string; _SITREP_LANDED_AWK: string;
  _SITREP_NUM_AWK: string; _SITREP_QUEUE_AWK: string; led: string; nl: string; opt: string; reply: string; tab: string; who: string;
  // hooks/poker/tick.sh
  BIONIC_WATCH_OWED: string; BS_OUT: string; BS_WHY: string; LEASE_TREES: string; LT_EV: string; LT_REC: string; LT_TOLD: string; NOTIFY_ROWS: string;
  OPEN: string; OPEN_NAMES: string; OPEN_ROSTER: string; ORDERS: string; ROW_WORK: string; RUN_STATE_RAW: string; SCHED_BEHIND: string; SCHED_CHAIN: string;
  SCHED_FILL: string; SCHED_GAP: string; SCHED_GATE_ROOM: string; SCHED_IDLE_AT: string; SCHED_OFFERED: string; SCHED_OVER: string; SCHED_OWED: string;
  SCHED_READY: string; SCHED_READY_ALL: string; SCHED_READY_W: string; SCHED_STEP: string; SCHED_WAITING: string; SD_LRC: string; SD_ORDER_NAMES: string;
  SD_STOPS: string; TICK_ACKED_NAMES: string; TICK_ACT: string; TICK_ACTS: string; TICK_ANSWERED: string; TICK_BUF: string; TICK_CHANGE: string;
  TICK_CHANGE_STORE: string; TICK_DECIDED: string; TICK_DECISION: string; TICK_DIGEST: string; TICK_DIGEST_FILE: string; TICK_DUTY: string;
  TICK_ENTRIES: string; TICK_FAULT: string; TICK_GATE_FIELD: string; TICK_GATE_KEYS: string; TICK_GATE_NEW: string; TICK_HELD: string; TICK_HELD_KINDS: string;
  TICK_HOLDERS: string; TICK_HOLDS: string; TICK_LANDINGS: string; TICK_MARKS: string; TICK_NOTIFY_ARMS: string; TICK_OCCUPIED: string; TICK_OCC_NAMES: string;
  TICK_ONYOU: string; TICK_ONYOU_KEY: string; TICK_ORPHANS: string; TICK_PANEL_AT: string; TICK_PLAN_CUR: string; TICK_PLAN_IDS: string;
  TICK_PLAN_ROWS: string; TICK_RECONCILE: string; TICK_RESTART: string; TICK_RESTART_FILES: string; TICK_RESTART_KEY: string; TICK_RESTART_ROOT: string;
  TICK_REST_WHY: string; TICK_RETURNS: string; TICK_ROOM_OWN: string; TICK_ROOM_WAITS: number | ""; TICK_ROOT: string; TICK_RUNS_KEY: string;
  TICK_RUNS_LINES: string; TICK_RUN_ROOT: string; TICK_RUN_STATE: string; TICK_SINCE: string; TICK_STANDING_NAMED: string; TICK_STEP: string; TICK_TR: string;
  TICK_UNACKED_NAMES: string; TICK_UNCHANGED: string; TICK_WAIT: string; TICK_WAITED: string; TICK_WHOLE: string; TOTAL: string; US_NOTIFY_IDS: string;
  VERDICT_OUT: string; WL_MERGE: string; WL_PLAN: string; WL_PR: string; WL_REPO: string; WL_REST: string; WL_TOKEN: string; WP_KEPT: number | "";
  WP_ROOT: string; _TICK_PUB_AWK: string; _UNITS_MEMO_FLOOR: string; _WL_STAT: string;
  // hooks/preflight-probe.sh
  ATTESTATION_VERSIONS_SUPPORTED: string; BLOCKING_FAILED: number; LEGACY_STATE_FILE: string; LOCK_DIR: string; LOCK_HELD: number;
  STATE_BASENAME_PREFIX: string; STATE_BASENAME_SUFFIX: string; _probe_line: string; tmp: string;
  // hooks/session-poker.sh
  ADOPT_READS_SCHEMA: string; ADOPT_REPORT_ONLY: string; ADOPT_SCHEMA: string; ADOPT_TAIL_CAP: number; ADOPT_TAIL_MIN: number; ADOPT_WHY: string;
  AK_KEY: string; AK_WHY: string; AMEND_BY: string; AMEND_FILES: string; AMEND_NAME: string; AMEND_REASON: string; AM_WHY: string; AN_KIND: string;
  AN_SUBJ: string; AN_WHY: string; AP_ADDS: string; AP_NAME: string; AP_NUM: string; AP_OPT: string; AP_RAISE: string; AP_REPLY: string; AP_UNDO: string;
  AP_WHY: string; BFB_OF: string; BFB_OWED: string; BFB_ROWS: string; BIND_ARG: string; BIONIC_LIB_WANT: string; BRF_ID: string; BRF_NAME: string;
  BY_ACT: string; BY_WHY: string; CF_AT: string; DC_ALL: string; DC_FORM: string; DC_GRANT: string; DC_HOLDS: string; DC_OWN: string;
  DC_PARTS: readonly string[]; DC_PUT: string; DC_REC: string; DC_REPLY: string; DC_RULE: string; DC_TITLE: string; DC_YN: string; DC_YN_FORM: string;
  DG_MISSED: string; DG_Q: string; DG_TEXT: string; DIE_SAID: string; EXTEND_NAME: string; EXTEND_REASON: string; EXTEND_TO: string; FM_ID: string;
  FM_ROW: string; FM_SENT_RAW: string; FM_TO: string; FM_WHY_RAW: string; FR_O: string; FR_P: string; FR_R: string; FR_S: string; FR_T: string; FR_W: string;
  FR_WHY: string; HOLD_REASON_SLOT: string; HOOK_DIR: string; HO_ARG_PATH: string; IN_ACT: string; IN_BY: string; IN_ID: string; IN_REF: string;
  IN_SAID: string; IN_TO: string; IN_WORDS: string; LR_ARG: string; LR_HH: string; LR_ROWS: string; LR_SC: string; LR_SINCE: string; LR_UNTIL: string;
  OR_LIFT: string; OR_WORDS: string; OV_SET: string; OV_UNDO: string; OV_VAL: string; PATROL_DIGEST_SCHEMA: string; PFC_ART: string; PFC_OUT: string;
  PF_ENVS: string; PF_EVID: string; PF_EVIDS: string; PF_KIND: string; PF_QUESTION: string; PF_READER: string; PK_FIELDS: readonly string[]; PK_UNDO: string;
  POKER_BRIEF_WORDS: string; POKER_DECISION_SCHEMA: string; POKER_HELD_RUN: string; POKER_HOLD_PRIMED: string; POKER_ID: string;
  POKER_ID_ARGS: readonly string[]; POKER_INTERVAL_DEFAULT: string; POKER_RUN_OPEN: string; POKER_RUN_PLAN: string; POKER_RUN_RESOLVED: string;
  POKER_WORD: string; PR_ARG: string; PR_KIND: string; PUT_KEPT: string; PUT_NAME: string; PV_CHECK: string; PV_CUR: string; PV_CUR_UNREAD: string;
  PV_ID: string; PV_ID_ALNUM: string; PV_KEY: string; PV_MARK: string; PV_NEW: string; PV_PLAN: string; PV_REPO: string; PV_SID: string; QA_ROW: string;
  RA_USAGE: string; RK_Q: string; RK_REC: string; RL_SAID: string; RL_URL: string; RL_VER: string; ROW_COPY_ARGS: readonly string[]; RR_AGAINST: string;
  RR_ARG: string; RR_OLD_VERB: string; RR_PREVIEW: string; RS_ARG: string; RULE_PARTS: readonly string[]; RULE_PERSON: string; RULE_REST: readonly string[];
  RULE_TEXT: string; RULE_WRITER: string; RUN_DEFAULT: string; RUN_ELAPSED: string; RUN_ID: string; RUN_LAST_WRITTEN: string; RUN_NAME: string;
  RUN_OUT: string; RUN_PID: string; RUN_PROGRESS: string; RUN_RC: string; RUN_ROSTER: string; RUN_ROW_RC: string; RUN_SAID: string; RUN_STARTED: string;
  RUN_STATE: string; SCHED_FACTS_PLAN: string; SCHED_HOLDS: string; SCHED_LIVE_PLAN: string; SCHED_PLAN: string; SESSION_ID: string; SG_ACT: string;
  SG_ARG: string; SG_OPS: readonly string[]; SITREP_MARK_NONE: string; SITREP_MARK_OVER: string; SITREP_MARK_WITHIN: string; SR_ARG: string; SR_LINE: string;
  SR_MACHINE: string; SR_REPORT_ONLY: string; SR_WHY: string; ST_ID: string; ST_NAME: string; ST_ROLE: string; SWEEP_REPORT_ONLY: string; SWEEP_SCHEMA: string;
  SWEEP_WINDOWED: string; TA_BID: string; TA_BORN: string; TA_BORN_IDS: string; TA_BORN_SUITE: string; TA_CALL: string; TA_CALL_FACTS: readonly string[];
  TA_DROP: string; TA_FINDINGS: string; TA_ID: string; TA_JUDGED: string; TA_WHY: string; TICK_CARRIERS: string; TICK_CARRIERS_READ: string;
  TICK_ENDED: string; TICK_ENDED_READ: string; UNITS_FACTS_STATE: string; UNITS_LIVE_HEAD: string; UNITS_READINGS_STATE: string; VERB: string; WV_Q: string;
  WV_WHY_RAW: string; _HANDOFF_ISO_RE: string; _ROW_SHORT_AWK: string; _SITREP_DAYS: string; _SITREP_LOCAL: string; _SITREP_ZONE: string; _bl_l: string;
  droot: string; p: string;
  // hooks/session-start.sh
  DOCS: string; HOOK_ROOT: string; QUIET: string; RUN_LIST_CAP: number; SS_ANSWER: string; SS_FACTS: string; SS_FACTS_PLAN: string;
  SS_POLL_TICKS_PER_SEC: number; SS_UNREAD: string;
  // hooks/session-sweeper.sh
  ACKED_COUNT: string; ACKED_NAMES: string; ACKED_OPEN: string; ACKED_READ: number; ACK_COMMAND: string; CONJUNCT: string; EVENTS_OWN: string;
  EVENTS_OWN_FOUND: number; EVENTS_OWN_READ: number; FOLLOWUP_OPEN: string; FOLLOWUP_READ: number; LANDING_DIR_MAXDEPTH: number; LANDING_DIR_SCAN_CAP: number;
  LEDGER_FILE: string; LEDGER_SCHEMA: string; LIVE_REASON: string; SAID: string; TURN_ENDS: string; TURN_ENDS_READ: string; VERDICT_CAUSE: string;
  VERDICT_COMMAND: string; VERDICT_DETAIL: string; VERDICT_STATE: string;
  // hooks/stop-check.sh
  OWN_SESSION_ID: string; PROJECTS: string; SLUGS: string;
  // hooks/stop-orders.sh
  ORDER_AT: string; ORDER_SCHEMA: string; ROSTER_NAMES: readonly string[]; ROSTER_ROWS: readonly string[]; _SR_ID: string; _SR_PLAN: string; _at: string;
  _detail: string; _landed: string; _line: string; _live_ok: number; _state: string; _tbr: string; _tree: string;
  // hooks/watch-witness.sh
  W_PID: string;
  // hooks/watch.sh
  W_CLI: string; W_FLOOR: string; W_GOT: string; W_LIM: string; W_PE: string; W_RC: string;
  // payload/scripts/booked.sh
  BOOKED_ASK_DIR: string; BOOKED_CLAIM: string; BOOKED_ID: string; BOOKED_KEY: string; BOOKED_KILLED_RC: number; BOOKED_LIVE_PID: string; BOOKED_NOTE: string;
  BOOKED_OUTER_NOTE: string; BOOKED_OWN: number; BOOKED_PROG: string; BOOKED_PROG_AT: string; BOOKED_ROSTER: string; BOOKED_SAMPLE_TICKS: string;
  BOOKED_SELF_DIR: string; BOOKED_T0: string; BOOKED_WAITED_RC: number; BOOKED_WITHIN: string; CHILD: string; agent: string; cls: string; cmd: string;
  expect: string; kill_after: string; no_wait: number; run_log: string; run_shell: string; runner: number; stamp_dir: string; stamp_dirty: string;
  stamp_file: string; stamp_head: string; suites: string; unplaced: number;
  // payload/scripts/close-out.sh
  ARCHIVED_LINE: string; ARCHIVED_OUT: string; CONT: string; CONT_LINE: string; CONT_REL: string; CO_ASKS: string; CO_AT: string; CO_CARRIED: string;
  CO_CENSUS: string; CO_DEFER: string; CO_DELIVERED: string; CO_DELIVERED_AT: string; CO_DEPLOYED: string; CO_DEPLOY_FIELDS: readonly string[];
  CO_DEPLOY_GIVEN: string; CO_DEPLOY_NAMED: string; CO_DEPLOY_SAYS: string; CO_DEPLOY_WHY: string; CO_DROPPED: string; CO_GOV_LINES: string;
  CO_HA_LINES: string; CO_HA_READ: string; CO_HH_CONT: string; CO_HH_LINE: string; CO_HOLD: string; CO_HOLD_SAYS: string; CO_HOLD_SID: string;
  CO_HO_CLOCK: string; CO_HO_FILE: string; CO_HO_REL: string; CO_HO_WRITTEN: string; CO_INHERITED: string; CO_INSTRUCT_WHY: string; CO_INTEGRATE: string;
  CO_ISS_DONE: string; CO_ISS_LEFT: string; CO_ISS_PART: string; CO_ISS_WHY: string; CO_LANDS: string; CO_LANDS_OPEN: string; CO_LIB: string; CO_LOCK: string;
  CO_LOCKED: string; CO_MERGE_COMMIT: string; CO_MERGE_RC: string; CO_MERGE_REF: string; CO_MERGE_WHY: string; CO_MERGE_WS: string; CO_MONITORED: string;
  CO_MX_LINES: string; CO_ORDINARY: string; CO_OWED_WHY: string; CO_REQ: string; CO_RV_BASE: string; CO_RV_COMMIT: string; CO_RV_LINE: string;
  CO_SCRATCH_GONE: string; CO_SCRATCH_KEPT: string; CO_SCRIPTS: string; CO_SC_LINES: string; CO_SEC_MSG: string; CO_SETTLED: string; CO_SID: string;
  CO_STATE: string; CO_STEP: string; CO_STEP8_KEPT: string; CO_TARGET: string; CO_TREES: string; CO_UNREAD: string; CO_VERIFIED: string; CO_WT_ALL: string;
  CO_WT_KEPT: string; CO_WT_MERGED: string; DROOT: string; EPIC_PLAN: string; EPIC_SHIPPED_HEADER: string; FACTS_HEAD: string; FACTS_LINES: string;
  FACTS_RC: string; FACTS_SAYS: string; FACTS_WHY: string; GATE_ERR: string; GATE_LINE: string; GATE_RC: string; HOST_LINE: string; INTEGRATION: string;
  LANDS_LINE: string; MERGE_LINE: string; NOW: string; PARKED: string; PARKED_WHY: string; PLANS_DIR: string; PREFLIGHT_ERR: string; PREFLIGHT_LINE: string;
  PREFLIGHT_RC: string; PRUNE_LINE: string; RELEASE: string; ROOT: string; STEP_REFUSAL: string; TAG_LINE: string; TAG_RC: string; TASKS_LINE: string;
  TMP_DIR: string; TMP_LINE: string; TODAY: string; VERSION: string; WAVE_NUM: string; WAVE_SLUG: string; WORKING: string; WT_LINE: string; WT_UNDO: string;
  // payload/scripts/doctor.sh
  BIONIC_PLUGIN_ID: string; DEP_VERSIONS: string; DOCTOR_INSTALL_PATH: string; DOCTOR_NIL: string; DOCTOR_OK: string; DOCTOR_ONLY: string; DOCTOR_ROOT: string;
  DOCTOR_SETUP_ROUTE: string; FIX_LINES_OTHER: string; FIX_NAMES_SETUP: string; HAVE_JQ: string; N_FIX: string; PATROL_ROWS: string; RESOURCES_ROWS: string;
  RUN_ROWS: string; _DOCTOR_HERE_MEMO: string; _DOCTOR_PNPM_CAUSE: string; _doctor_probe_line: string; _g_st: string; _p_blind: string; _p_here: string;
  _p_open: string; _p_present: string; _p_sid: string; dep_name: string;
  // payload/scripts/lib/acts.sh
  ACTS_ARGS: string; ACTS_ASKED_SAYS: string; ACTS_ASKS: string; ACTS_BAD: string; ACTS_BRANCH: string; ACTS_BY: string; ACTS_DATA: string; ACTS_FILES: string;
  ACTS_GIT_DATA: string; ACTS_GIT_RE: string; ACTS_HEAD: string; ACTS_HOST_RE: string; ACTS_KEY: string; ACTS_KIND: string; ACTS_LAUNCH: string;
  ACTS_LEAD: string; ACTS_NUM: string; ACTS_OFF: string; ACTS_PART_RE: string; ACTS_PERMIT: string; ACTS_PERMIT_ROW: string; ACTS_P_ACT: string;
  ACTS_P_SAID: string; ACTS_P_SAYS: string; ACTS_P_SCOPE: string; ACTS_P_WHY: string; ACTS_QUESTION: string; ACTS_RAISE_ROW: string; ACTS_REFUSED: string;
  ACTS_SAID: string; ACTS_SAY: string; ACTS_SCRIPT: string; ACTS_SEEN: string; ACTS_SET_DIR: string; ACTS_SET_FILE: string; ACTS_SET_RE: string;
  ACTS_STILL_RE: string; ACTS_TAB: string; ACTS_TABLE: string; ACTS_TAG_SAYS: string; ACTS_UNDO: string; ACTS_UNKNOWN: string; ACTS_UNNAMED: string;
  ACTS_UNREAD: string; ACTS_USE: string; ACTS_VERB: string; ACTS_WORDS: string; ACTS_WORD_SAID: string; OWED_PLAN: string; _ACTS_AF: string; _ACTS_CMD: string;
  _ACTS_COMMIT: string; _ACTS_FED: string; _ACTS_FEDS: readonly string[]; _ACTS_LATER: string; _ACTS_LN: string; _ACTS_MERGE: string; _ACTS_MOVED: string;
  _ACTS_NAME: string; _ACTS_OBJECT: string; _ACTS_OWN: string; _ACTS_OWN_OF: string; _ACTS_PR: string; _ACTS_SET: string; _ACTS_T: string; _ACTS_TF: string;
  _ACTS_V: string; _ACTS_VARS: string; _ACTS_WORD: string; have: string; say: string; segs: string;
  // payload/scripts/lib/agents.sh
  _LA_CACHE_ANS_TS: string; _LA_CACHE_ERR: string; _LA_CACHE_KEY: string; _LA_CACHE_OUT: string; _LA_CACHE_RC: number; _LA_JQ_TOOL_USES: string;
  _LA_MSGS_OUT: string; _LA_NTS_AWK: string; _LA_ROW_CLOSED_STATUS: string; _LA_STATUS_WORD: string; _LA_STOPS_KEY: string; _LA_STOPS_OUT: string;
  // payload/scripts/lib/alias.sh
  ALIAS_GONE: string; ALIAS_GONE_SAID: string; ALIAS_MAP: string; ALIAS_TOKEN: string;
  // payload/scripts/lib/alive.sh
  ALIVE_READ: string; _A_CWD: string; _A_PID: string; _A_SID: string; _A_START: string;
  // payload/scripts/lib/anchors.sh
  ANCHORS_CALL_ERE: string; _ANC_AWK: string; _ANC_FNHEAD: string;
  // payload/scripts/lib/archive.sh
  _ARCHIVE_BASE: string; _ARCHIVE_CANDS: readonly string[]; _ARCHIVE_DROOT: string; _ARCHIVE_NAMED: string; _ARCHIVE_OUT: readonly string[];
  _ARCHIVE_PLAN: string; _ARCHIVE_ROOT: string; _ARCHIVE_STATE: string; _ARCHIVE_TRACKED: string;
  // payload/scripts/lib/binding.sh
  BIND_DELIVERED: string; BIND_HOLDERS: string; BIND_REFUSAL: string; BIND_SESSION: string; BIND_SESSION_ACTS: string; _RUN_LINEAGE: string;
  _RUN_LINEAGE_KEY: string;
  // payload/scripts/lib/brief.sh
  BRIEF_FILE_NAME: string; BRIEF_FILE_REL: string; BRIEF_FILE_ROW: string; BRIEF_FILE_STATE: string; BRIEF_FILE_SUM: string; BRIEF_FILE_TEXT: string;
  // payload/scripts/lib/ceilings.sh
  SC_LIMIT: string; SC_MARGIN_S: number; SC_S: string;
  // payload/scripts/lib/checks.sh
  BIONIC_NOTIFY_TOPIC_FROM: string; BIONIC_WALL_HOOKS: string; _BIONIC_CHECKS_DUPS: string; _BIONIC_CHECKS_DUPS_READ: string;
  _BIONIC_CHECKS_LOADER_PROBE: string; _BIONIC_CHECKS_TABLE: string;
  // payload/scripts/lib/cmd-class.sh
  CMD_CLASS_PICKED: string; CMD_HEAVY_CLASSES: string; CMD_HEAVY_TABLE: string; CMD_RUN_NORM_AWK: string; CMD_WORD_FOLD_AWK: string; _CMD_CB_DIR: string;
  _CMD_CB_RC: number; _CMD_DOOR: string; _CMD_DOOR_AT: string; _CMD_EFFECTS_AWK: string; _CMD_EFFECTS_STUBS: string; _CMD_NAMED: string;
  _CMD_PLACE_AWK: string; _CMD_PLACE_STUB: string; _CMD_WRITES_AWK: string;
  // payload/scripts/lib/context.sh
  BIONIC_CONTEXT_WANT_RUN: number; BIONIC_CWD: string; BIONIC_DEADLINE_LIVE: number; BIONIC_DEADLINE_PID: string; BIONIC_DEADLINE_SECS: string;
  BIONIC_ENGAGED: number | ""; BIONIC_INPUT: string; BIONIC_ROOT: string; BIONIC_RUN_PLAN: string; BIONIC_RUN_WORD: string; BIONIC_SID: string;
  BIONIC_WORKTREE: string; _BIONIC_DEADLINE_ANS: string; _BIONIC_DEADLINE_AT: string; _BIONIC_DEADLINE_BODY: string; _BIONIC_DEADLINE_ERR: string;
  _BIONIC_DEADLINE_OUT: string; _BIONIC_DEADLINE_PARENT: string; _BIONIC_DEADLINE_RC: string; _BIONIC_DEADLINE_REC: string;
  _BIONIC_DEADLINE_RUN: readonly string[]; _BIONIC_JQ_AGENTID: string; _BIONIC_JQ_AGENTTYPE: string; _BIONIC_JQ_BG: string; _BIONIC_JQ_BTIDS: string;
  _BIONIC_JQ_CWD: string; _BIONIC_JQ_END: string; _BIONIC_JQ_EVENT: string; _BIONIC_JQ_HASBT: string; _BIONIC_JQ_SID: string; _BIONIC_JQ_STATE: string;
  _BIONIC_JQ_STOPACT: string; _BIONIC_JQ_TIMEOUT: string; _BIONIC_JQ_TOOL: string; _BIONIC_JQ_TRANSCR: string; _BIONIC_LATE_F: string; _BIONIC_LATE_N: string;
  _BIONIC_WALK_ANSWER: string; _BIONIC_WALK_DIR: string; _BIONIC_WALK_GIT: string; _BIONIC_WALK_REPORT: string; _BIONIC_WALK_WT: string;
  // payload/scripts/lib/deps.sh
  BIONIC_DEFAULT_PERMISSION_MODE: string; BIONIC_DEP_TABLE: string; BIONIC_PERMISSION_MODE_RC_NOTE: string; SETUP_PLUGIN_CHANGED: string;
  // payload/scripts/lib/detach.sh
  DETACH_PID: string; DETACH_SCRUB: string;
  // payload/scripts/lib/detect.sh
  BIONIC_ALIAS_START: string; BIONIC_ENV_END: string; BIONIC_ENV_START: string; BIONIC_PLUGIN_ROOT: string; BIONIC_RC_BARE: string;
  BIONIC_TODO_EXPORT_PATTERN: string; DETECT_AUTO_MEMORY_KEY: string; DETECT_MARKETPLACE_NAME_JQ: string; DETECT_MARKETPLACE_SOURCE_JQ: string;
  DETECT_PLUGIN_DUPLICATES_JQ: string; DETECT_PLUGIN_INSTALL_PATH_JQ: string; DETECT_PLUGIN_SHA_JQ: string;
  // payload/scripts/lib/dispatch.sh
  DISPATCH_DETAIL: string; DISPATCH_FACT: string; DISPATCH_FIX: string; DISPATCH_HOLDERS: string; _DISPATCH_FIRST_DETAIL: string; _DISPATCH_FIRST_FACT: string;
  _DISPATCH_FIRST_FIX: string; _DISPATCH_HOLDERS: string; _DISPATCH_LINES: string; _DISPATCH_N: string;
  // payload/scripts/lib/english.sh
  _ENGLISH_AWK: string;
  // payload/scripts/lib/env.sh
  ENV_KEYS: string; ENV_SET_JQ: string; ENV_UNSET_JQ: string; PRINCIPLES_END: string; PRINCIPLES_START: string; RC_END: string; RC_ITEMS: string;
  RC_START: string;
  // payload/scripts/lib/fields.sh
  _LINE_FIELDS_AWK: string;
  // payload/scripts/lib/fill.sh
  FILL_SAID: string; FILL_WHY: string; ROSTER_ROW_WHY: string; _FILL_APPROVED: string; _FILL_BUILD: string; _FILL_CURRENT_PLAN: string;
  _FILL_CURRENT_VALUE: string; _FILL_HOLD: number | ""; _FILL_HOLDS: string; _FILL_HOLDS_PLAN: string; _FILL_HOLD_PLAN: string; _FILL_MH: string;
  _FILL_MH_PLAN: string; _FILL_MH_RC: number | ""; _FILL_ORDER: string; _FILL_ORDER_PLAN: string; _FILL_PLACES_PLAN: string; _FILL_REVIEW_AT: string;
  _FILL_UNREAD: string; _FILL_WHOLE: string; _RRO_DIR: string; _RRO_KEPT: string; _RRO_LIVE: string; _RRO_LIVE_READ: string; _RRO_NOW: string;
  _RRO_PLAN: string; _RRO_PLAN_RC: string; _RRO_ROOT: string; _RRO_SWEPT: string; _RRO_WINDOW: string; _RRO_XACKS: string;
  // payload/scripts/lib/fold.sh
  BIONIC_DUTY: string; BIONIC_FOLD_ASKED: number | ""; BIONIC_FOLD_BLOCKS: string; _BF_PEND_ASK: string; _BF_PEND_CONTEXT: string; _BF_PEND_DETAIL: string;
  _BF_PEND_FACT: string; _BF_PEND_FIX: string; _BF_PEND_MODE: string; _BF_PEND_UPDATED_INPUT: string; _BF_PEND_VERB: string;
  // payload/scripts/lib/follow.sh
  FOLLOW_AT: string; FOLLOW_BASE: number | ""; FOLLOW_BATCH: string; FOLLOW_BUSY: string; FOLLOW_CMD: string; FOLLOW_DUE: string; FOLLOW_ENDED: string;
  FOLLOW_FLOOR: string; FOLLOW_FREE: string; FOLLOW_GOT: string; FOLLOW_HEAD: string; FOLLOW_HOLD: string; FOLLOW_KIND: string; FOLLOW_LOG: string;
  FOLLOW_OPEN: string; FOLLOW_OWN: string; FOLLOW_RC: string; FOLLOW_RED: string; FOLLOW_ROWS: string; FOLLOW_STOOD: string; FOLLOW_TAKEN: string;
  FOLLOW_TIMED_AT: string; FOLLOW_WAITS: string; FOLLOW_WORK: string; _FOLLOW_GATE: string; _FOLLOW_HELD: string; _FOLLOW_LIB_DIR: string; _FOLLOW_LT: string;
  _FOLLOW_RUN: string; _FOLLOW_WHOLE: string; _FOLLOW_WHOLE_AWK: string; ps: string;
  // payload/scripts/lib/gate.sh
  BIONIC_GATE_LANDING: string; BIONIC_GATE_RECORD: string; GATE_ASK_FILE: string; GATE_ASK_ID: string; GATE_BUSY: string; GATE_NAME: string;
  _GATE_AGENT: string; _GATE_COMMON: string; _GATE_FITS_AWK: string; _GATE_GITDIR: string; _GATE_ID: string; _GATE_KEEP_DEFAULT: number;
  _GATE_KEEP_SAID: number | ""; _GATE_LINEAGE: number | ""; _GATE_MARK_KEEP: number; _GATE_ME: string; _GATE_PICK_AWK: string; _GATE_PLACED: number;
  _GATE_REFUSED_FOR: string; _GATE_REFUSED_LINE: string; _GATE_TERMED: number; _GATE_TERM_ARMED: number; _GATE_TERM_WAS: string; _GATE_TREE: string;
  _GATE_WINDOW_DEFAULT: number; _GATE_WRITER_AWK: string; _GD: string; _G_ADMIT_T0: string; _G_AHEAD: string; _G_ANC: string; _G_BUSY: string;
  _G_CARRIER: string; _G_CPU: string; _G_DONE: string; _G_DONE_FOR: string; _G_EBB: string; _G_FILE: string; _G_FIRST: string; _G_FULL: string; _G_GAP: string;
  _G_HD: string; _G_HN: string; _G_HP: string; _G_HPID: string; _G_IDLE: string; _G_IDLE_LOAD: string; _G_LAND: string; _G_LASTIN: string; _G_LEG: string;
  _G_LOOK: string; _G_LOOKS: string; _G_LWAIT: string; _G_MARK: string; _G_MK: string; _G_NOW: string; _G_NUM: string; _G_P: string; _G_PASS: string;
  _G_PATHS: readonly string[]; _G_PLAN: string; _G_PROM: string; _G_QUEUE: string; _G_RAN: string; _G_READING: string; _G_ROOT: string; _G_ROWS: string;
  _G_SEEN: string; _G_SINCE: string; _G_T0: string; _G_UNF: string; _G_UNIT: string; _G_WAIT: string; _G_WAITED: string; _G_WALK: string;
  _G_WHOLE: number | ""; _L_carrier: string; _L_first: string; _L_landing: string; _L_seq: string; _L_span: string; _L_state: string; _R_admitted: string;
  _R_asked: string; _R_class: string; _R_cpu0: string; _R_ended: string; _R_holder: string; _R_key: string; _R_kind: string; _R_landing: string;
  _R_left: string; _R_load: string; _R_promise: string; _R_rc: string; _R_record: string; _R_state: string; _R_tree: string; _R_who: string; _R_within: string;
  new: string; reading: string;
  // payload/scripts/lib/git-argv.sh
  CMD_WORD_FOLDED: string; GIT_ARGS: string; GIT_ARGV_AWK: string; GIT_ARGV_ENV_CHDIR: string; GIT_ARGV_ENV_SPLIT: string; GIT_ARGV_FED_TEXT: string;
  GIT_ARGV_FEEDERS: string; GIT_ARGV_FEEDS_RE: string; GIT_ARGV_FRONT: string; GIT_ARGV_HOSTS: string; GIT_ARGV_INNER: string; GIT_ARGV_INTERPS: string;
  GIT_ARGV_LANG: string; GIT_ARGV_LAUNCH: string; GIT_ARGV_LIB_LOADED: number; GIT_ARGV_PRINT_RE: string; GIT_ARGV_RAN: string; GIT_ARGV_REDIR_AWK: string;
  GIT_ARGV_REST: string; GIT_ARGV_RS: string; GIT_ARGV_RUNS_RE: string; GIT_ARGV_SHELLS: string; GIT_ARGV_SSH: string; GIT_ARGV_US: string;
  GIT_ARGV_WORD: string; GIT_ARGV_WORDS: readonly string[]; GIT_ARGV_XI: string; GIT_DELETE: number | ""; GIT_DRY: number | ""; GIT_FILLED: number | "";
  GIT_FORCE: number | ""; GIT_OPTS: string; GIT_PUSH_LONG: string; GIT_PUSH_SUBS: string; GIT_PUSH_UNNAMED: string; GIT_REFSPECS: string; GIT_REMOTE: string;
  GIT_SUB: string; GIT_TAGS: number | ""; _GIT_ARGV_SAVED_F: number; _GIT_ARGV_SAVED_IFS: string; _GIT_ARGV_TOOL: readonly string[]; _fed: string;
  // payload/scripts/lib/grant.sh
  GRANT_BEFORE: string; GRANT_CREDENTIAL_STORES: string; GRANT_DELETE_ROOTS: string; GRANT_DENY_CATEGORY: string; GRANT_DENY_MESSAGE: string;
  GRANT_DENY_REASON: string; GRANT_FAIL_MESSAGE: string; GRANT_FAIL_REASON: string; GRANT_GH_ARGS: string; GRANT_GH_SUB: string; GRANT_GH_VERB: string;
  GRANT_LIB_LOADED: number; GRANT_MAIN_ROOT: string; GRANT_NL: string; GRANT_PASS_GEM: string; GRANT_PASS_NPM: string; GRANT_PLACE: string;
  GRANT_READ_SUBS: string; GRANT_ROWS: string; GRANT_SIGNS: string; GRANT_STATE_CLASSES: string; GRANT_TAB: string; GRANT_WRITES_CARGO: string;
  GRANT_WRITES_NPM: string; GRANT_WRITE_ROOTS: string; _GRANT_CAT: string; _GRANT_CRED_RE: string; _GRANT_CRED_SCREEN: string; _GRANT_P: string;
  _GRANT_RC_DIR: string; _GRANT_RC_REAL: string; _GRANT_READS: string; _GRANT_RESOLVED: string; _GRANT_SCREEN_RE: string;
  // payload/scripts/lib/handoff.sh
  HANDOFF_HOME: string; HANDOFF_SECTIONS: string;
  // payload/scripts/lib/host.sh
  HOST_ACCOUNT: string; HOST_TOKEN: string; HOST_WHY: string;
  // payload/scripts/lib/keys.sh
  KEYS_STATE: string; KEYS_STEP: string; _KEYS_FILE: string; _KEYS_HOME: string; _KEYS_SEEN: string;
  // payload/scripts/lib/line.sh
  LANDING_KEY_ALPHABET: string; LINE_ACKED: string; LINE_ACTUAL: string; LINE_ASKED: string; LINE_AT: string; LINE_BASE: string; LINE_BY: string;
  LINE_CAND: string; LINE_CAUSE: string; LINE_CAUSE_AT: string; LINE_CHECKOUT: string; LINE_CLEAN: string; LINE_COMMAND_FAIL: string; LINE_COMMAND_LOG: string;
  LINE_COMMAND_RC: string; LINE_DEBT_ID: string; LINE_DEBT_SUITE: string; LINE_DEBT_TOKEN: string; LINE_ENTRY_EVENTS: string; LINE_FLOOR: string;
  LINE_FOUND: string; LINE_HALVED: string; LINE_KIND: string; LINE_LANDING_BAR: number; LINE_LAUNCH: string; LINE_LOG: string; LINE_MARKED: string;
  LINE_ME: string; LINE_NOTE: readonly string[]; LINE_NOW: string; LINE_NUMBERS: string; LINE_NUMBERS_SAID: string; LINE_PAST: string; LINE_POLL: string;
  LINE_PROBE: string; LINE_PROMISED: string; LINE_PUBLISHED: string; LINE_PUBLISHED_SUITES: string; LINE_RC: string; LINE_RES: string; LINE_RESULT: string;
  LINE_RETURN_LOG: string; LINE_RP: string; LINE_RUN_BY: string; LINE_RUN_ONTO: string; LINE_RUN_PLAN: string; LINE_RUN_WHY: string; LINE_RV_COMMIT: string;
  LINE_RV_N: string; LINE_RV_SAID: string; LINE_RV_STATE: string; LINE_RV_VER: string; LINE_SETTLED_F: string; LINE_SHARED: string; LINE_SID: string;
  LINE_STARTS: string; LINE_SUITE_BAR: string; LINE_UNWRITTEN: string; LINE_WHY: string; LINE_WIDTH: string; LINE_WRITER: string; LM_ASK: string;
  LM_BASE: string; LM_BRANCH: string; LM_COMMIT: string; LM_URL: string; LOG_AT: string; U: string; V: readonly string[]; WORKTREE_CONTRACT_PROG: string;
  _LINE_ADDS_AWK: string; _LINE_ASKED_AT: string; _LINE_CHECKED: string; _LINE_CHECK_COM: string; _LINE_CHECK_HELD: string; _LINE_CHECK_PLAN: string;
  _LINE_CHECK_ROW: string; _LINE_CHECK_WHY: string; _LINE_CITES_AWK: string; _LINE_CODE_AT: string; _LINE_CODE_REF: string; _LINE_FIRST: string;
  _LINE_GRANT: string; _LINE_GREEN_AWK: string; _LINE_HELD: string; _LINE_JUDGED: string; _LINE_KEY: string; _LINE_LEASED: string; _LINE_LEX_AWK: string;
  _LINE_LIB_DIR: string; _LINE_LT: string; _LINE_LWAIT: string; _LINE_OVER: string; _LINE_SELF: string; _LINE_SHAPES_AWK: string; _LINE_WAITED: string;
  _LINE_WHY: string;
  // payload/scripts/lib/loader.sh
  BIONIC_LIB: string; BIONIC_LIB_CANDS: string; BIONIC_LIB_MISSING: string; PERSON_NAME: string; PERSON_SAID: string; _bionic_loader_dir: string;
  _bl_dir: string; _bl_want: string;
  // payload/scripts/lib/log.sh
  LOG_COPY_LOG: string; LOG_COPY_REC: string; LOG_COPY_WHY: string; LOG_STALE: string; LOG_TYPES: string; LOG_USE: string; _LB: string; _LC_ASKED: string;
  _LC_COPY: string; _LC_HOME: string; _LC_LOG: string; _LOG_CTL: string; _LOG_FILE: string; _LOG_PLAN: string;
  // payload/scripts/lib/notify.sh
  NOTIFY_KEY: string; NOTIFY_RC: number;
  // payload/scripts/lib/observe.sh
  OBSERVE_CADENCE_DEFAULT_S: number; OBSERVE_MACHINE_SCHEMA: string; OBSERVE_ROSTER: string; OBSERVE_ROSTER_VERSION: string; OBS_ADOPTED_FROM: string;
  OBS_CADENCE: string; OBS_CADENCE_S: string; OBS_CADENCE_SOURCE: string; OBS_CLAIMS: string; OBS_CLAIMS_NAMED: number | ""; OBS_CLAIMS_SOURCE: string;
  OBS_CLASS: string; OBS_CLASSIFICATION: string; OBS_DELIVERABLES: string; OBS_DELIV_MISMATCH: string; OBS_DELIV_PATHS: string; OBS_DELIV_SOURCE: string;
  OBS_DELIV_STATE: string; OBS_DESC: string; OBS_ID: string; OBS_LOG: string; OBS_LOG_AGE: string; OBS_LOG_MTIME: string; OBS_LOG_SIZE: string;
  OBS_MODEL: string; OBS_NAME: string; OBS_NOW: string; OBS_OK: number | ""; OBS_OURS_BECAUSE: string; OBS_PROGRESS: string; OBS_PROGRESS_ABS: string;
  OBS_PROGRESS_AGE: string; OBS_PROGRESS_MISMATCH: string; OBS_PROGRESS_MTIME: string; OBS_PROGRESS_NAMED: number | ""; OBS_PROGRESS_SOURCE: string;
  OBS_PROGRESS_STATE: string; OBS_ROW: string; OBS_ROW_BY_ID: string; OBS_ROW_BY_NAME: string; OBS_ROW_WITH_ID: string; OBS_SESSION: string; OBS_TYPE: string;
  OBS_TYPED: string;
  // payload/scripts/lib/opinion.sh
  FIRST_PRINCIPLES: string; OPINION_MODEL: string; OPINION_RETURNS: string; OPINION_RULE_ANSWER: string; OPINION_RULE_SEARCHED: string; OPINION_WAIT: number;
  OPINION_WAIT_DESIGN: number; _OPINION_READ: string;
  // payload/scripts/lib/owed.sh
  OWED_ANSWERS: string; OWED_CLOSERS: string; OWED_CLOSER_ANY: string; OWED_DECISIONS: string; OWED_DECISIONS_OF: string; OWED_HIGH_AFTER: number;
  OWED_PROMPT: string; OWED_REPEAT_FIRST: number; OWED_REPEAT_MAX: number; OWED_ROUNDS_AWK: string; OWED_SENDS_MAX: number; OWED_UNHEARD: string;
  OWED_URGENT_AFTER: number; _OWED_EP_AWK: string; _OWED_F: string; _OWED_FIRST: string; _OWED_MAX: string; _OWED_NEW: string; _OWED_OPENED: string;
  _OWED_OPEN_AWK: string; _OWED_P: string; _OWED_R: string; _OWED_REFUSED: string; _OWED_REPLY_AWK: string; _OWED_ROUND_AWK: string; _OWED_SENT_AWK: string;
  // payload/scripts/lib/patrol.sh
  OWED_ROOT: string; OWED_SID: string; PATROL_INTERVAL_DEFAULT: number; PATROL_LOAD_CLASS: string; PATROL_ROSTER_SCHEMA: string; PATROL_SCHEMA: string;
  PATROL_STATE_ARMED_SUFFIX: string; PATROL_STATE_CLASSES: string; PATROL_VERDICT_SCAN_LINES: number; PATROL_WALL_SCHEMA: string; RESTART_AGENTS: string;
  RESTART_AT: string; RESTART_FILES: string; RESTART_RESUME: string; RESTART_SKILL_PAGE: string; RESTART_STATE: string; RESTART_TOLD: string;
  WATCH_ANSWERS: string; WATCH_FACT_MAX: number; WATCH_FAILS_WAKE: number; WATCH_GAP_MAX: number; WATCH_INTERVAL_DEFAULT: number; WATCH_INTERVAL_MAX: number;
  WATCH_JOIN: number; WATCH_LEFT: string; WATCH_LIFE_MARGIN: number; WATCH_LIFE_MAX: number; WATCH_LINE_MAX: number; WATCH_NEWS: string;
  WATCH_PASS_MIN: number; WATCH_POKE_WAIT: number; WATCH_RC_QUIET: number; WATCH_RC_REFUSED: number; WATCH_RC_REST: number; WATCH_RC_WAKE: number;
  WATCH_RELAY_POLL: number; WATCH_RELAY_WAIT: number; WATCH_RESTART_ACT: string; WATCH_TOLD: string; WATCH_WHY: string; WATCH_WITNESS_LIMIT: number;
  _PATROL_ISO_AWK: string; _TR_PID: string; _TR_START: string; _WATCH_ANSWERS_OF: string; _WATCH_KEY_AWK: string; _WC: readonly string[]; _WP: string;
  _WR_AT: string; _WR_FAILS: string; _WR_LOST: string; _WR_OWED: string; _WR_PASS_AT: string; _WR_PASS_IV: string; _WR_PASS_S: string; _WR_PID: string;
  _WR_SAID: string; _WR_START: string; _WR_STATE: string; _WR_WAIT: string; _WR_WHY: string; _WR_WOKE: string; _patrol_join_awk: string;
  _patrol_scan_jq: string;
  // payload/scripts/lib/plan-read.sh
  ALLOWANCE_BY: string; ALLOWANCE_N: string; BUDGET_SOURCE: string; BUDGET_TEXT: string; BUDGET_WAY_BACK: string; DESIGN_ASK: readonly string[];
  DESIGN_SUM: string; PLAN_ARCHITECTURE_PARTS: string; PLAN_ASK_ANSWERS: string; PLAN_ASK_PROMPT: string; PLAN_BUDGETS: string;
  PLAN_DOC_ADR: readonly string[]; PLAN_DOC_DESIGN: string; PLAN_DOC_DROW: readonly string[]; PLAN_DOC_EROW: readonly string[]; PLAN_DOC_ERR: string;
  PLAN_DOC_MROWS: string; PLAN_DOC_ND: readonly string[]; PLAN_DOC_RIGOR: string; PLAN_DOC_RISS: readonly string[]; PLAN_DOC_RROW: readonly string[];
  PLAN_DOC_SAY: readonly string[]; PLAN_DOC_WALK: string; PLAN_DOC_WRITERS: string; PLAN_EDIT_HOW: string; PLAN_GROWTH_CODE: string;
  PLAN_GROWTH_FASTER: string; PLAN_GROWTH_TESTS: string; PLAN_GROWTH_WHY: string; PLAN_READ_CRITERIA: string; PLAN_READ_GONE_KEYS: string;
  PLAN_READ_GONE_SECTIONS: string; PLAN_READ_NINE: string; PLAN_READ_NO_SUCH: string; _PLAN_CELL_AWK: string; _PLAN_MINUTES_AWK: string;
  _PLAN_RAISE_AWK: string; _PLAN_READ_CRITERIA_AWK: string; _PLAN_READ_DEC_AWK: string; _PLAN_READ_DOC_AWK: string; _PLAN_READ_EOL: string;
  _PLAN_READ_FENCE: string; _PLAN_READ_HELD: string; _PLAN_READ_HELD_HEAD: string; _PLAN_READ_HELD_LINES: string; _PLAN_READ_NAMED: string;
  _PLAN_READ_RELEASE_AWK: string; _PLAN_READ_SECTION: string; _PLAN_READ_TABLE: string; _PLAN_READ_TEST_AWK: string; _PLAN_READ_WALK_AWK: string;
  // payload/scripts/lib/plan.sh
  PLAN_CUT_HEAD: string; PLAN_CUT_REST: string; PLAN_GOAL_RECORD: string; _PLAN_AC_REQ_AWK: string; _PLAN_GOAL_MEASURE_AWK: string;
  _PLAN_GOAL_NUMBER_AWK: string;
  // payload/scripts/lib/proof.sh
  PROOF_ANSWERED: string; PROOF_CALLS: string; PROOF_CHECK_ANSWERS: string; PROOF_CODE_QUESTIONS: string; PROOF_CUT_FORMS: string; PROOF_DEALING: string;
  PROOF_DERIVED: string; PROOF_KINDS: string; PROOF_PRIORITY: string; PROOF_QUESTIONS: string; PROOF_REACHES: string; PROOF_READER_ROLES: string;
  PROOF_RESULTS: string; PROOF_ROOM_WORDS: string; PROOF_SCOPES: string; PROOF_SEVERITIES: string; PROOF_STOOD: string; _FACTS_OWN: string; _FS_HELD: string;
  _FS_HELD_KEY: string; _FS_KEY: string; _PROOF_AT: string; _PROOF_DERIVE_FILE: string; _PROOF_DERIVE_GOT: string; _PROOF_DERIVE_KEY: string;
  _PROOF_DERIVE_LIBS: string; _PROOF_DERIVE_LIBSUM: string; _PROOF_DRY: string; _PROOF_DRY_BAD: string; _PROOF_DRY_SID: string; _PROOF_FACTS: string;
  _PROOF_FACTS_FILE: string; _PROOF_FACTS_IN: string; _PROOF_FACTS_KEY: string; _PROOF_FACTS_LIBS: string; _PROOF_FACTS_LIBSUM: string;
  _PROOF_FACTS_LOG: string; _PROOF_FACTS_TEXT: string; _PROOF_FINDINGS: string; _PROOF_FINDINGS_AT: string; _PROOF_FIXED_IDS: string;
  _PROOF_FRESH: number | ""; _PROOF_GOT: string; _PROOF_HELD_DIR: string; _PROOF_HELD_FACTS: string; _PROOF_HELD_FACTS_FILE: string;
  _PROOF_HELD_FINDINGS: string; _PROOF_HELD_FOLD: string; _PROOF_HELD_ID: string; _PROOF_HELD_PLAN: string; _PROOF_HELD_REVIEWS: string;
  _PROOF_HELD_SEEN: string; _PROOF_HIT: string; _PROOF_IDENT: string; _PROOF_INDEX: string; _PROOF_ITEM: string; _PROOF_IX: string; _PROOF_LOG: string;
  _PROOF_NEWER: string; _PROOF_NOSPAN: string; _PROOF_OUT_FILE: string; _PROOF_OUT_KEY: string; _PROOF_P: string; _PROOF_PENDING: string; _PROOF_PLACE: string;
  _PROOF_PLACE_MEMO: string; _PROOF_PLACE_MEMO_KEY: string; _PROOF_PLACE_ORDER: string; _PROOF_PLACE_SESSIONS: string; _PROOF_RATING: string;
  _PROOF_RECS: readonly string[]; _PROOF_RESTATED: string; _PROOF_RESTATED_OF: string; _PROOF_RESULT: string; _PROOF_REVIEWS: string;
  _PROOF_REVIEWS_AT: string; _PROOF_RF_IX: string; _PROOF_TAKE_AWK: string; _PROOF_TEST_ID_AWK: string; _PROOF_TEXT_IX: string; _PROOF_TREE_KEY: string;
  _PROOF_WALK: string; _PROOF_WALK_HEADS: string; _READER_FILE: string; a: string; cq: string; g: string; k: string; n: string; s: string;
  // payload/scripts/lib/reader.sh
  READER_FOLD: string; READER_FOLD_HOT: string; READER_FOLD_SRC: string; READER_HELD_FILE: string; READER_HELD_KEY: string; READER_HOLD_IDS: string;
  READER_IDENTITY: string; READER_LATE: string; READER_QUESTIONS: string; READER_SLUG: string; READER_STEP: string; READER_STEP_FIELDS: string;
  _READER_ASK_AWK: string; _READER_AT_FILE: string; _READER_AWK: string; _READER_BRANCHES: string; _READER_CONFIG: string; _READER_DROP_AWK: string;
  _READER_FACTS_AWK: string; _READER_FILL_AWK: string; _READER_HOT_GONE: string; _READER_HOT_IX: string; _READER_HOT_KEYS: string; _READER_HOT_STEP: string;
  _READER_KEY_AWK: string; _READER_KIND_AWK: string; _READER_LIB_DIR: string; _READER_MF_AWK: string; _READER_ROW_AWK: string; _READER_STATE_AWK: string;
  _READER_STATUS_AWK: string; _READER_VERDICT_AWK: string; _READER_WHOLE_AWK: string; _READER_WHOLE_EV: string; _READER_WHOLE_PROOF: string; _rc_facts: string;
  _rc_heads: string; _rc_suite: string; _rc_test: string;
  // payload/scripts/lib/refuse.sh
  BIONIC_ORDINARY_TABLE: string; BIONIC_REFUSE_DETAIL_LINES: number; BIONIC_REFUSE_DUTY_LINE: string; BIONIC_REFUSE_FIX_COLS: number;
  BIONIC_REFUSE_FIX_WORDS: number; BIONIC_REFUSE_TABLE: string;
  // payload/scripts/lib/release-early.sh
  CF_ERR: string; CF_HEAD: string; CF_HEAD8: string; CF_PLAN: string; CF_POKER: string; CF_ROOT: string; CF_SETTLE: string; CF_SID: string; CF_WORK: string;
  RELEASE_EARLY_LINE: string; RE_WHY: string;
  // payload/scripts/lib/resources.sh
  BAND_FREE_CRITICAL_PCT: number; BAND_FREE_EMERGENCY_PCT: number; BAND_FREE_WARNING_PCT: number; BAND_SWAP_CRITICAL_PCT: number;
  BAND_SWAP_WARNING_PCT: number; CORES_PER_SUITE: string; DISK_PER_TREE_GB: string; HOLD_LOAD_FACTOR: string; MEM_PER_SUITE_GB: string; MEM_RESERVE_GB: number;
  PRESSURE_RING_MAX_LINES: number; PRESSURE_WINDOW_S: number; TEST_JOBS_MAX: number; TEST_JOBS_MIN: number; WORKTREES_MAX: number; WORKTREES_MIN: number;
  WRITERS_EXTRA: number; WRITERS_MAX: number; WRITERS_MIN: number; _RES_CPU_MIN_S: number;
  // payload/scripts/lib/root.sh
  BIONIC_GIT_ALSO: string; BIONIC_GIT_COMMON: string; BIONIC_ID: string; BIONIC_LEASE_MAIN: string; BIONIC_LEASE_TOP: string; BIONIC_NEW: string;
  PATH_NORMAL: string; _BIONIC_GIT_HELD: string; _BIONIC_ID_N: string; _BIONIC_ROOT_ANSWER: string; _BIONIC_ROOT_GIT: string; _BIONIC_ROOT_REPORT: string;
  _BIONIC_ROOT_START: string;
  // payload/scripts/lib/roots.sh
  CONFIG_VALUE: string; SCRATCH_HOME: string; SCRATCH_SESSION: string; _ROOTS_PAYLOAD_DIR: string;
  // payload/scripts/lib/roster.sh
  HELD_ANSWER: string; HELD_BUILT: string; HELD_COST: string; HELD_ID: string; HELD_KEPT: string; HELD_REASON: string; HELD_SEARCHED: string;
  HELD_SECS: string; ROLE_READONLY_SET: string; ROSTER_LIST_FIELDS: string; ROSTER_SCHEMA_VERSION: string; RULING_TEXT_MAX: number; RULING_US: string;
  RUN_LOG: string; STATE_DIR: string; _ROSTER_CALL_AWK: string; _ROSTER_OPEN_AWK: string; _ROSTER_RUN_KEYS: string; _RULING_LIB_DIR: string;
  _RULING_PLAN: string; _RULING_ROW: string;
  // payload/scripts/lib/run.sh
  FIX_POLICY_DEFAULT: string; FIX_POLICY_VOCAB: string; PLAN_REGRESSION_BATCH: number; PLAN_REGRESSION_WORDS: string; REVIEW_CADENCE_DEFAULT: string;
  // payload/scripts/lib/scale.sh
  SCALE_COLUMNS: string; SCALE_ROWS: string; SCALE_TABLE: string; SCALE_TEST_TIERS: string;
  // payload/scripts/lib/seal.sh
  SEAL_HOME_NAME: string; _SB_COMMON: string; _SB_FILE: string; _SB_ROOT: string; _SB_STATE: string; _SB_SUM: string; _SEAL_FILE: string; _SEAL_HOME: string;
  // payload/scripts/lib/slots.sh
  SLOTS_ORPHAN_MIN: number; SLOTS_TAKING_SEC: number; _SLOTS_PID: string; _SLOTS_SINCE: string; _SLOTS_SINCE_PID: string;
  // payload/scripts/lib/stop.sh
  AGENT_ID: string; AGENT_NAME: string; AID: string; BASE: string; LINE: string; OBSERVE_CLAIMS_ARG: string; OBSERVE_DOCS_ROOT: string;
  OBSERVE_PROGRESS_ARG: string; OBSERVE_ROOT: string; OBSERVE_SESSION: string; OBSERVE_TRANSCRIPT: string; ORDERS_FILE: string; ORDER_BY: string;
  ORDER_LINE: string; RAW: string; ROSTER_FILE: string; ROSTER_UNREADABLE: string; ROSTER_VERSION: string; ROW_BY_ID: string; ROW_BY_NAME: string;
  ROW_WITH_ID: string; SCAN_WINDOW_LINES: number; SG_DETAIL: string; SG_FACT: string; SG_FIX: string; SG_HOOK_DIR: string; SG_ORDER_HONOURED: string;
  SG_ORDER_SCHEMA: string; SG_ORDER_TTL_S: number; SG_UNROSTERED_SCHEMA: string; STOP_AGENT_ID: string; SWEEPER: string; SWEPT_SCHEMA: string;
  TRANSCRIPT: string; TURN_END_SCHEMA: string; UNROSTERED_WHY: string; VERDICT_RC: string; V_ACKED: string; V_DETAIL: string; V_STATE: string;
  V_TAKEN: number | ""; _LG_ROW_BASE: string; _LG_ROW_ID: string; _STOP_FACTS_DONE: number | ""; _STOP_HOOK_DIR_ABS: string; _STOP_HOOK_DIR_RAW: string;
  _ST_ACKS: string; _ST_CEILING: string; _ST_CURRENT: string; _ST_DONE: number | ""; _ST_FREE: string; _ST_GAP: string; _ST_LAUNCHED: string;
  _ST_LIVE: number | ""; _ST_MISSED: string; _ST_NAMED: string; _ST_OPEN: string; _ST_ORDERS: string; _ST_PLAN: string; _ST_PREV_END: string;
  _ST_RC: number | ""; _ST_READY: string; _ST_ROSTER: string; _ST_STATE: string; _ST_STOPS: string; _ST_STREAM: string; _ST_TURN: string; _ST_WIDTH: string;
  // payload/scripts/lib/suite.sh
  BIONIC_JOB_PID: string; BIONIC_SUITE_NAME_AWK: string; BIONIC_SUITE_PID: string; BIONIC_SUITE_SCRUB: string; _BIONIC_SUITE_ADMIT: string;
  _BIONIC_SUITE_SHIFT: number | "";
  // payload/scripts/lib/time.sh
  _TIME_ISO_AWK: string;
  // payload/scripts/lib/units.sh
  REGISTRY_FILES: string; UNITS_DIAG: string; UNITS_DIAG_AT: string; UNITS_DIAG_BEFORE: string; UNITS_DIAG_Q: string; UNITS_DIAG_REC: string;
  UNITS_FULL: string; UNITS_FULL_CAP: string; UNITS_FULL_NEW: string; UNITS_FULL_Q: string; UNITS_FULL_READS: number; UNITS_KEPT: string; UNITS_KINDS: string;
  UNITS_LOOP: string; UNITS_LOOP_CAP: string; UNITS_LOOP_FULL: string; UNITS_LOOP_N: string; UNITS_LOOP_PASSES: number; UNITS_LOOP_WAIVED: string;
  UNITS_PROVEN_ST: string; UNITS_READER: string; UNITS_READER_SAID: string; UNITS_REUSE_FORMS: string; _UNITS_DIR: string; _UNITS_EVIDENCE: string;
  _UNITS_FACTS: string; _UNITS_FACTS_FILE: string; _UNITS_FACTS_KEY: string; _UNITS_FACTS_PLAN: string; _UNITS_HELD_OUT: string; _UNITS_HELD_RC: string;
  _UNITS_HELD_SUM: string; _UNITS_HOLD_FILE: string; _UNITS_HOLD_KEY: string; _UNITS_MEMO_LIVE: string; _UNITS_MEMO_LIVE_RC: string; _UNITS_MEMO_OUT: string;
  _UNITS_MEMO_PLAN: string; _UNITS_MEMO_PROOFS: string; _UNITS_MEMO_PROOFS_RC: string; _UNITS_MEMO_RC: string; _UNITS_MEMO_ROWS: string; _UNITS_ONCE: string;
  _UNITS_PLACE: string; _UNITS_PROSE: string; _UNITS_QUESTION: string; _UNITS_READS_NORM: string; _UNITS_REVIEW_AWK: string; _UNITS_ROWKEY: string;
  // payload/scripts/lib/walls.sh
  ACTOR: string; ACTS_CWD: string; BIONIC_DEBTS_OPEN: string; BIONIC_DEBTS_ORIGIN: string; BIONIC_DEBTS_PLAN: string; BIONIC_FINDING_CHANNEL: string;
  BIONIC_FINDING_SUBJECT: string; BIONIC_MEM_PROJECTS: string; BIONIC_READINGS: string; BIONIC_RULINGS_UNREAD: string; BIONIC_RULINGS_WRITER: string;
  BIONIC_WALL_ASKS: string; BIONIC_WALL_OWED: string; BIONIC_WRITE_TARGETS: string; CLASS: string; CMD: string; COMMAND: string; CURRENT: string;
  DEPLOY_TARGET: string; DOCS_ROOT: string; EG_VERDICT: string; EVENT: string; FLAT: string; INTEGRATE_STEP: number | ""; INTENT: string; MATRIX_CELLS: string;
  MATRIX_OWING: string; MATRIX_OWING_OF: string; MATRIX_TASKS: string; MATRIX_TASKS_OF: string; MATRIX_UROWS: string; MATRIX_UROWS_OF: string;
  MATRIX_UROWS_RC: number | ""; MULTI_AGENT: string; PLAN: string; RIGOR: string; ROLE: string; SCALE: string; SDLC_VERSION: string; USE_WORKTREE: string;
  WALL_BOOKED_ARGV: readonly string[]; WALL_SHORT_KILL_AFTER: string; _BSG_AGENT: string; _BSG_AM_OWN: string; _BSG_AM_TARGET: string; _BSG_AM_UPD: string;
  _BSG_CLASS_ARGS: readonly string[]; _BSG_COMMIT_VERBS: string; _BSG_CWD: string; _BSG_DL_OWN: string; _BSG_DL_TARGET: string; _BSG_JUR_WHY: string;
  _BSG_MARK: string; _BSG_NAME_MAX: number; _BSG_ROW: string; _BSG_ROW_NAME: string; _BSG_RP_KIND: string; _BSG_RUNNER: number; _BSG_RUNS: number | "";
  _BSG_SCRIPT: string; _BSG_STAMP_DIR: string; _BSG_SUITES: string; _BSG_TARGETS: string; _BSG_UNPLACED: number; _BSG_WRAP_TEXT: string; _BSG_WRAP_WHY: string;
  _DOOR_HERE: string; _EG_COMMITS: string; _EG_COMMIT_NC: string; _EG_CWD: string; _EG_CWD_SRC: string; _EG_DECLARED_CURRENT: string; _EG_FOLD: string;
  _EG_GC: string; _EG_GITWT: string; _EG_GITWT_FOREIGN: string; _EG_GO_WHY: string; _EG_HEADER: string; _EG_JUR_HELD: string; _EG_JUR_TOP: string;
  _EG_JUR_UNPLACED: string; _EG_MARKED: number | ""; _EG_MATRIX_RC: string; _EG_MOVING: string; _EG_NC: string; _EG_OWED: string; _EG_PLACED_WHY: string;
  _EG_REPO: string; _EG_RID: string; _EG_ROW: string; _EG_ROW_DUP: string; _EG_RSTATUS: string; _EG_V15: number | ""; _FO_SHORT_CAN: number | "";
  _FO_SHORT_FLOOR_MS: number | ""; _FO_SHORT_MS: string; _FO_SHORT_WHY: string; _MATRIX_UROWS: string; _MO_OPEN: string; _MO_STEP: string;
  _WALL_CHAIN_CLASS: string; _WALL_CHAIN_COUNT: string; _WALL_CLASS: string; _WALL_CLASS_LINES: string; _WALL_CLASS_READ: number; _WALL_CLASS_TEXT: string;
  _WALL_EXPANDED: string; _WALL_EXPAND_KEY: string; _WALL_EXPAND_SET: number; _WALL_FLAT: string; _WALL_HEAD: string; _WALL_HSHELL: string;
  _WALL_OUT_COMMIT: string; _WALL_POKER_ARGS: string; _WALL_POKER_CALL: string; _WALL_POKER_SHOWN: string; _WALL_POKER_VERB: string; _WALL_SAFE_FLAT: string;
  _WALL_SCREEN_KEY: string; _WALL_SCREEN_SET: number; _WALL_SCREEN_T2: string; _WALL_STRIPPED: string; _WALL_WORD: string; _WG_COLLECT: string;
  _WG_OUTSIDE: string; _bionic_wall_sourced: string; _bsg_roster: string; _eg_detail: string; _eg_dotgit_re: string; _eg_f: string; f: string;
  // payload/scripts/lib/width.sh
  BIONIC_CH: string; BIONIC_COLS: string; BIONIC_HEAD: string; BIONIC_LINE_WIDTH: number; BIONIC_REST: string; BIONIC_TAIL: string;
  // payload/scripts/lib/worktree.sh
  RB_BASE: string; RB_BS: string; RB_FROM: string; RB_IB: string; RB_RELEASE: string; RB_WORD: string; TREE_RECORD_SCHEMA: string; WORKSPACE_SCHEMA: string;
  WT_CHECK_BEFORE: string; WT_CHECK_CMD: string; WT_CHECK_DIR: string; WT_CHECK_FROM: string; WT_CHECK_JUDGE: string; WT_CHECK_LEFT: string;
  WT_CHECK_OUT: string; WT_CHECK_RC: string; _WT_ABS: string; _WT_BRANCH: string; _WT_PROOFS_SAW: string; _WT_ROOT: string;
  // payload/scripts/lib/write-gate.sh
  CONTENT: string; EDIT_APPLIED: number; WG_DETAIL: string; WG_FACT: string; WG_FAULT: readonly string[]; WG_FIX: string; WRITE_GATE_INTENTS: string;
  WRITE_GATE_RIGORS: string; WRITE_GATE_SCALES: string;
  // payload/scripts/one-reader-check.sh
  READER_FILES: string; loaded_files: readonly string[]; suite_files: readonly string[];
  // payload/scripts/readings.sh
  rev: string;
  // payload/scripts/setup.sh
  BIONIC_DEP_INDENT: string; RM_ALL: number; SETUP_ACTIONS: string; SETUP_ALL: number; SETUP_ASK: string; SETUP_BAD: string; SETUP_DEP_MARKETPLACE: string;
  SETUP_NIL: string; SETUP_OK: string; SETUP_ONLY: string; SETUP_PLUGIN_ID: string; SETUP_SELF_CMD: string; SETUP_TMP: string; SETUP_UPDATED: string;
  SETUP_YES_PIPE: string; _setup_consent_rc: string;
  // payload/scripts/spawn-worktree.sh
  LIB_WORKTREE: string; PROG: string; branch: string; created: number; main_root: string; wt: string;
  // tools/line-drill.sh
  P: string;
  // tools/speed.sh
  SP_BASH: string; SP_CMD: readonly string[]; SP_COPY: string; SP_IN: string; SP_PLAN_REL: string; SP_REC_REL: string; SP_ROOT: string; SP_SHELL: string;
  SP_SID: string;
  // tools/strip.sh
  STRIP_KEPT: string;
  // wsl-setup.sh
  RC_FILE: string;
  // several scripts, each for itself
  CWD: string; DP_ASKED: string; FEED_KIND: string; INPUT: string; LIVE: string; MISSING: readonly string[]; MP_SOURCE_PATH: string; MP_SOURCE_STATE: string;
  N: string; NAME: string; OSID: string; PLUGIN_FACT: string; PLUGIN_VERSION: string; PROJECT_DIR: string; REG_SHA_FACT: string; REG_SHA_REG: string;
  REG_SHA_REPO: string; REG_SHA_STATE: string; REPO: string; REPO_REAL: string; RNAME: string; ROSTER_PREFIX: string; ROSTER_SUFFIX: string; ROW: string;
  RUNS: string; STATE_FILE: string; TMP: string; TOOL_NAME: string; TOOL_USE_ID: string; W_BORN: string; W_ROOT: string; W_SID: string; _a: string;
  _acked: string; _d: string; _h: string; _l: string; _live: string; _n: string; _name: string; _row: string; _v: string; said: string; v: string;
}

/** The state a script starts with. A variable the environment holds under the same name has that value until the script sets it, as in the shell. */
export function startState<S extends Shell>(shell: S): S & State {
  const { env } = shell;
  return {
    ...shell,
    standIns: {},
    // agents-src/render.sh
    BLOCK_DIR: env["BLOCK_DIR"] ?? "", FILLED: env["FILLED"] ?? "", FP_TOKEN: env["FP_TOKEN"] ?? "", HOW_PLACEHOLDER: env["HOW_PLACEHOLDER"] ?? "",
    MANIFEST: env["MANIFEST"] ?? "", MANIFEST_REL: env["MANIFEST_REL"] ?? "", MODE: env["MODE"] ?? "", OPINION_LIB: env["OPINION_LIB"] ?? "",
    OPINION_LIB_REL: env["OPINION_LIB_REL"] ?? "", OUT_ROOT: env["OUT_ROOT"] ?? "", PLAN_LIB: env["PLAN_LIB"] ?? "", PLAN_LIB_REL: env["PLAN_LIB_REL"] ?? "",
    PLUGIN_JSON: env["PLUGIN_JSON"] ?? "", PLUGIN_JSON_REL: env["PLUGIN_JSON_REL"] ?? "", ROLES: env["ROLES"] ?? "", SRC_DIR: env["SRC_DIR"] ?? "",
    SRC_ROOT: env["SRC_ROOT"] ?? "", VERSION_PLACEHOLDER: env["VERSION_PLACEHOLDER"] ?? "",
    // hooks/bash-walls.sh
    BIONIC_BOUND_PLAN: env["BIONIC_BOUND_PLAN"] ?? "", BIONIC_DEADLINE_SOFT: env["BIONIC_DEADLINE_SOFT"] ?? "", BIONIC_SEAL_HIT: env["BIONIC_SEAL_HIT"] ?? "",
    BIONIC_SEAL_HOME: env["BIONIC_SEAL_HOME"] ?? "", BIONIC_STASH_RUN: env["BIONIC_STASH_RUN"] ?? "", BIONIC_UNJUDGED: env["BIONIC_UNJUDGED"] ?? "",
    BW_NOTHING: env["BW_NOTHING"] ?? "",
    // hooks/canonical-sdlc-governing-skill.sh
    BASENAME: env["BASENAME"] ?? "", FILE_PATH: env["FILE_PATH"] ?? "", GS_FINDING_ROOT: env["GS_FINDING_ROOT"] ?? "", GS_HEADER: env["GS_HEADER"] ?? "",
    GS_PAGE: env["GS_PAGE"] ?? "", RIGOR_OVERRIDE: env["RIGOR_OVERRIDE"] ?? "", TOOL: env["TOOL"] ?? "",
    // hooks/dispatch-preflight.sh
    ABSENT: env["ABSENT"] ?? "", ACK_LEDGER_FILE: env["ACK_LEDGER_FILE"] ?? "", DP_ADMITTED: env["DP_ADMITTED"] ?? "", DP_AGENT_ID: env["DP_AGENT_ID"] ?? "",
    DP_BOUND_REC: env["DP_BOUND_REC"] ?? "", DP_BOUND_ROW: env["DP_BOUND_ROW"] ?? "", DP_BOUND_TREE: env["DP_BOUND_TREE"] ?? "",
    DP_CONTRACT: env["DP_CONTRACT"] ?? "", DP_LIVE_SID: env["DP_LIVE_SID"] ?? "", DP_LIVE_WRITER: env["DP_LIVE_WRITER"] ?? "",
    DP_MINE_AWK: env["DP_MINE_AWK"] ?? "", DP_MSG_BODY: env["DP_MSG_BODY"] ?? "", DP_MSG_TO: env["DP_MSG_TO"] ?? "", DP_NAME_AMBIG_SAY: "",
    DP_NAME_ROW: env["DP_NAME_ROW"] ?? "", DP_NAME_ROWS: env["DP_NAME_ROWS"] ?? "", DP_PROTOTYPE: env["DP_PROTOTYPE"] ?? "",
    DP_RECORDED: env["DP_RECORDED"] ?? "", DP_ROW: env["DP_ROW"] ?? "", DP_ROW_NAME: env["DP_ROW_NAME"] ?? "", DP_TWINS_SAID: env["DP_TWINS_SAID"] ?? "",
    PREFLIGHT_CMD: env["PREFLIGHT_CMD"] ?? "", _rolefile: env["_rolefile"] ?? "",
    // hooks/execution-recorder.sh
    BIONIC_START_PUSH_MAX: 0, START_CLOCK_KEEP_S: 0, START_CLOCK_SHARE_S: 0, START_CONTEXT_DIR: env["START_CONTEXT_DIR"] ?? "", START_ID: env["START_ID"] ?? "",
    START_IN: env["START_IN"] ?? "", START_IN_Q: env["START_IN_Q"] ?? "", START_JOIN_WINDOW_S: 0, START_NOW: env["START_NOW"] ?? "",
    START_TYPE: env["START_TYPE"] ?? "", TERMS_DELIVERED: env["TERMS_DELIVERED"] ?? "", TERMS_NAME: env["TERMS_NAME"] ?? "", _ROSTER_SH_LOADED: "",
    // hooks/permission-answer.sh
    PA_ANSWERED: 0, PA_ASKER: env["PA_ASKER"] ?? "", PA_FACTS: [], PA_HEAD: env["PA_HEAD"] ?? "", PA_NL: env["PA_NL"] ?? "", PA_STAGE: env["PA_STAGE"] ?? "",
    PA_TOOL: env["PA_TOOL"] ?? "",
    // hooks/poker/judge.sh
    PV_AWAIT8: env["PV_AWAIT8"] ?? "", PV_HEAD8: env["PV_HEAD8"] ?? "", PV_HOW: env["PV_HOW"] ?? "", PV_INTEG: env["PV_INTEG"] ?? "",
    PV_ORDER: env["PV_ORDER"] ?? "", _WG_HELD: env["_WG_HELD"] ?? "",
    // hooks/poker/line.sh
    KL_UNSTATED: env["KL_UNSTATED"] ?? "", PR_KL_NONE: env["PR_KL_NONE"] ?? "", PR_TITLE_MAX: 0, PR_WRITTEN: env["PR_WRITTEN"] ?? "",
    PT_BRANCH: env["PT_BRANCH"] ?? "", PT_HEAD: env["PT_HEAD"] ?? "", PT_SAID: env["PT_SAID"] ?? "", PT_TREE: env["PT_TREE"] ?? "", PUBLISH_EXIT_OUTWARD: 0,
    RL_ARTIFACT: env["RL_ARTIFACT"] ?? "", RL_AT: env["RL_AT"] ?? "", RL_COMMIT: env["RL_COMMIT"] ?? "", RL_WALK: env["RL_WALK"] ?? "",
    ROW_WRITER: env["ROW_WRITER"] ?? "", c: env["c"] ?? "", docs: env["docs"] ?? "", facts: env["facts"] ?? "", log: env["log"] ?? "",
    // hooks/poker/plan.sh
    BFB_UNITS: env["BFB_UNITS"] ?? "", BRF_CELLS: env["BRF_CELLS"] ?? "", OR_WAS: env["OR_WAS"] ?? "", PBF_FROM: env["PBF_FROM"] ?? "",
    PBF_LINES: env["PBF_LINES"] ?? "", POKER_LOOP_SAID: env["POKER_LOOP_SAID"] ?? "", RR_ACT: [], RR_ACW: [], RR_AGAIN: env["RR_AGAIN"] ?? "",
    RR_ANS: env["RR_ANS"] ?? "", RR_ASIDE: env["RR_ASIDE"] ?? "", RR_AT: env["RR_AT"] ?? "", RR_BEFORE: env["RR_BEFORE"] ?? "", RR_CALLF: env["RR_CALLF"] ?? "",
    RR_CARRY: env["RR_CARRY"] ?? "", RR_CHG: env["RR_CHG"] ?? "", RR_CP: env["RR_CP"] ?? "", RR_D: env["RR_D"] ?? "", RR_DDO: [], RR_DIR: env["RR_DIR"] ?? "",
    RR_DLAB: [], RR_DO: [], RR_DROPPED: env["RR_DROPPED"] ?? "", RR_EARLY: env["RR_EARLY"] ?? "", RR_ELSE: [], RR_EVS: env["RR_EVS"] ?? "",
    RR_FAILED: env["RR_FAILED"] ?? "", RR_FLINES: env["RR_FLINES"] ?? "", RR_GOALS: env["RR_GOALS"] ?? "", RR_GROWTH: env["RR_GROWTH"] ?? "",
    RR_H8: env["RR_H8"] ?? "", RR_HAP: env["RR_HAP"] ?? "", RR_HEAD: env["RR_HEAD"] ?? "", RR_HFACTS: env["RR_HFACTS"] ?? "", RR_HH: env["RR_HH"] ?? "",
    RR_INTO: env["RR_INTO"] ?? "", RR_KEY: [], RR_KIND: [], RR_LANDED: env["RR_LANDED"] ?? "", RR_MEASURES: env["RR_MEASURES"] ?? "",
    RR_MISS: env["RR_MISS"] ?? "", RR_N: env["RR_N"] ?? "", RR_ODO: [], RR_OLAB: [], RR_OWED: env["RR_OWED"] ?? "", RR_PICK: [], RR_PROJ: env["RR_PROJ"] ?? "",
    RR_PROOF: env["RR_PROOF"] ?? "", RR_PROWS: env["RR_PROWS"] ?? "", RR_RB: env["RR_RB"] ?? "", RR_REFS: env["RR_REFS"] ?? "", RR_REL: env["RR_REL"] ?? "",
    RR_REVIEWS: env["RR_REVIEWS"] ?? "", RR_SETTLE: env["RR_SETTLE"] ?? "", RR_SOFAR: env["RR_SOFAR"] ?? "", RR_STANDS: env["RR_STANDS"] ?? "", RR_STATED: [],
    RR_SUBJ: [], RR_TACC: env["RR_TACC"] ?? "", RR_TOTAL: env["RR_TOTAL"] ?? "", RR_TR: env["RR_TR"] ?? "", RR_TREG: env["RR_TREG"] ?? "",
    RR_UNP: env["RR_UNP"] ?? "", RR_WHYS: [], ST_ANS: env["ST_ANS"] ?? "", ST_ROW: env["ST_ROW"] ?? "", TA_CUR: env["TA_CUR"] ?? "",
    TA_PLAN: env["TA_PLAN"] ?? "", TA_POL: env["TA_POL"] ?? "", TA_RC: env["TA_RC"] ?? "", TA_ROW: env["TA_ROW"] ?? "", cut: env["cut"] ?? "",
    got: env["got"] ?? "", owes: env["owes"] ?? "",
    // hooks/poker/proof.sh
    AM_FIELDS: [], AM_KEPT: env["AM_KEPT"] ?? "", AP_N: env["AP_N"] ?? "", AP_RK: env["AP_RK"] ?? "", AP_STF: [], AP_WHO: env["AP_WHO"] ?? "",
    FM_AC: env["FM_AC"] ?? "", FM_OLD: env["FM_OLD"] ?? "", FM_W: env["FM_W"] ?? "", PF_BR: env["PF_BR"] ?? "", PF_CALLS: env["PF_CALLS"] ?? "", PF_EV: [],
    PF_FROMH: env["PF_FROMH"] ?? "", PF_PARENT: env["PF_PARENT"] ?? "", PF_RUNAT: env["PF_RUNAT"] ?? "", PF_RUNRC: env["PF_RUNRC"] ?? "",
    PF_SW: env["PF_SW"] ?? "", PF_WT: env["PF_WT"] ?? "", POKER_HOLD: env["POKER_HOLD"] ?? "", PROOF_RECORD_SHAPE: env["PROOF_RECORD_SHAPE"] ?? "",
    WALK_DONE: env["WALK_DONE"] ?? "", WALK_EV: [], WALK_HEAD: env["WALK_HEAD"] ?? "", WALK_LEFT: env["WALK_LEFT"] ?? "", WALK_N: env["WALK_N"] ?? "",
    WALK_PLAN: env["WALK_PLAN"] ?? "", WALK_REFUTED: env["WALK_REFUTED"] ?? "", WALK_REL: env["WALK_REL"] ?? "", WALK_WAVE: env["WALK_WAVE"] ?? "",
    WALK_WHY: env["WALK_WHY"] ?? "", _PROOF_VERDICTS_AWK: env["_PROOF_VERDICTS_AWK"] ?? "",
    // hooks/poker/roster.sh
    ADOPT_WROTE: env["ADOPT_WROTE"] ?? "", AGENT_RUNS: env["AGENT_RUNS"] ?? "", SR_RC: env["SR_RC"] ?? "",
    // hooks/poker/sitrep.sh
    DF_WAY: env["DF_WAY"] ?? "", DG_SAID: env["DG_SAID"] ?? "", DP_OPTS: env["DP_OPTS"] ?? "", HO_AGENTS: env["HO_AGENTS"] ?? "",
    HO_CLOSED: env["HO_CLOSED"] ?? "", HO_E: env["HO_E"] ?? "", HO_HEADS: env["HO_HEADS"] ?? "", HO_LEDGER: env["HO_LEDGER"] ?? "",
    HO_MODE: env["HO_MODE"] ?? "", HO_NOROWS: env["HO_NOROWS"] ?? "", HO_NOW: env["HO_NOW"] ?? "", HO_N_AG: env["HO_N_AG"] ?? "",
    HO_N_RUN: env["HO_N_RUN"] ?? "", HO_PATROL: env["HO_PATROL"] ?? "", HO_PLAN_REL: env["HO_PLAN_REL"] ?? "", HO_ROWS: env["HO_ROWS"] ?? "",
    HO_RUNS: env["HO_RUNS"] ?? "", HO_SLUG: env["HO_SLUG"] ?? "", HO_TREE: env["HO_TREE"] ?? "", HO_VER: env["HO_VER"] ?? "", RS_RECAP: env["RS_RECAP"] ?? "",
    RS_RECAP_REL: env["RS_RECAP_REL"] ?? "", SCL_HEAD: env["SCL_HEAD"] ?? "", SCL_LOG: env["SCL_LOG"] ?? "", SG_ASKS: env["SG_ASKS"] ?? "",
    SG_BASIS: env["SG_BASIS"] ?? "", SG_CORRECT: env["SG_CORRECT"] ?? "", SG_C_APPR: env["SG_C_APPR"] ?? "", SG_C_EL: env["SG_C_EL"] ?? "",
    SG_C_FC: env["SG_C_FC"] ?? "", SG_C_FCW: env["SG_C_FCW"] ?? "", SG_C_NOW: env["SG_C_NOW"] ?? "", SG_C_SHARE: env["SG_C_SHARE"] ?? "",
    SG_FALSE: env["SG_FALSE"] ?? "", SG_GOAL: env["SG_GOAL"] ?? "", SG_GOAL_LINES: env["SG_GOAL_LINES"] ?? "", SG_K_CHAIN: env["SG_K_CHAIN"] ?? "",
    SG_K_UNSCALED: env["SG_K_UNSCALED"] ?? "", SG_K_WAITS: env["SG_K_WAITS"] ?? "", SG_LAST: env["SG_LAST"] ?? "", SG_LINE_CLOSE: env["SG_LINE_CLOSE"] ?? "",
    SG_NAME: env["SG_NAME"] ?? "", SG_NOWW: env["SG_NOWW"] ?? "", SG_PACE: env["SG_PACE"] ?? "", SG_PREDICTED: env["SG_PREDICTED"] ?? "",
    SG_PROJECT: env["SG_PROJECT"] ?? "", SG_P_TIME: env["SG_P_TIME"] ?? "", SG_P_WORK: env["SG_P_WORK"] ?? "", SG_QUEUE: env["SG_QUEUE"] ?? "",
    SG_RELEASE: env["SG_RELEASE"] ?? "", SG_REVIEWS: env["SG_REVIEWS"] ?? "", SG_SO_FAR: env["SG_SO_FAR"] ?? "", SG_STARTED: env["SG_STARTED"] ?? "",
    SG_STEP: env["SG_STEP"] ?? "", SG_STEPS: env["SG_STEPS"] ?? "", SG_STOPS: env["SG_STOPS"] ?? "", SG_TASKCOUNT: env["SG_TASKCOUNT"] ?? "",
    SG_TASKS: env["SG_TASKS"] ?? "", SG_TICK_PLAN: env["SG_TICK_PLAN"] ?? "", SG_T_CAP: env["SG_T_CAP"] ?? "", SG_T_FINDINGS: env["SG_T_FINDINGS"] ?? "",
    SG_T_NAME: env["SG_T_NAME"] ?? "", SG_T_REVIEWS: env["SG_T_REVIEWS"] ?? "", SG_T_REVIEWS_UNIT: env["SG_T_REVIEWS_UNIT"] ?? "",
    SG_T_REVIEWS_WHAT: env["SG_T_REVIEWS_WHAT"] ?? "", SG_T_RUN: env["SG_T_RUN"] ?? "", SG_T_SCHEDULE: env["SG_T_SCHEDULE"] ?? "",
    SG_T_STANDING: env["SG_T_STANDING"] ?? "", SG_T_TOTAL: env["SG_T_TOTAL"] ?? "", SG_T_VERSIONS: env["SG_T_VERSIONS"] ?? "",
    SG_T_WHOLE: env["SG_T_WHOLE"] ?? "", SG_UNCHECKED: env["SG_UNCHECKED"] ?? "", SG_UNREAD: env["SG_UNREAD"] ?? "", SG_WASTE: env["SG_WASTE"] ?? "",
    SG_WAVE: env["SG_WAVE"] ?? "", SG_W_ADDED: env["SG_W_ADDED"] ?? "", SG_W_CAUSES: env["SG_W_CAUSES"] ?? "", SG_W_DROPPED: env["SG_W_DROPPED"] ?? "",
    SG_W_LANDED: env["SG_W_LANDED"] ?? "", SG_W_LEFT: env["SG_W_LEFT"] ?? "", SG_W_PLANNED: env["SG_W_PLANNED"] ?? "", SG_W_TT: env["SG_W_TT"] ?? "",
    SG_W_WIDTH: env["SG_W_WIDTH"] ?? "", SG_X_FAILED: env["SG_X_FAILED"] ?? "", SG_X_IDLE: env["SG_X_IDLE"] ?? "", SG_X_NARROW: env["SG_X_NARROW"] ?? "",
    SG_X_RUNS: env["SG_X_RUNS"] ?? "", SG_X_WAIT: env["SG_X_WAIT"] ?? "", SITREP_LINE_FACTS: env["SITREP_LINE_FACTS"] ?? "",
    SITREP_RED_TABLE: env["SITREP_RED_TABLE"] ?? "", SITREP_SHEET_HEAD: env["SITREP_SHEET_HEAD"] ?? "", SITREP_STEP_NAMES: env["SITREP_STEP_NAMES"] ?? "",
    SR_FC: env["SR_FC"] ?? "", SR_FCLASS: env["SR_FCLASS"] ?? "", SR_FI: env["SR_FI"] ?? "", SR_FLAST: env["SR_FLAST"] ?? "", SR_FSEG: env["SR_FSEG"] ?? "",
    SR_FT: env["SR_FT"] ?? "", SR_FX: env["SR_FX"] ?? "", _SITREP_EPOCH_AWK: env["_SITREP_EPOCH_AWK"] ?? "", _SITREP_FACTS: env["_SITREP_FACTS"] ?? "",
    _SITREP_FACTS_FILE: env["_SITREP_FACTS_FILE"] ?? "", _SITREP_FACTS_PLAN: env["_SITREP_FACTS_PLAN"] ?? "",
    _SITREP_LANDED_AWK: env["_SITREP_LANDED_AWK"] ?? "", _SITREP_NUM_AWK: env["_SITREP_NUM_AWK"] ?? "", _SITREP_QUEUE_AWK: env["_SITREP_QUEUE_AWK"] ?? "",
    led: env["led"] ?? "", nl: env["nl"] ?? "", opt: env["opt"] ?? "", reply: env["reply"] ?? "", tab: env["tab"] ?? "", who: env["who"] ?? "",
    // hooks/poker/tick.sh
    BIONIC_WATCH_OWED: env["BIONIC_WATCH_OWED"] ?? "", BS_OUT: env["BS_OUT"] ?? "", BS_WHY: env["BS_WHY"] ?? "", LEASE_TREES: env["LEASE_TREES"] ?? "",
    LT_EV: env["LT_EV"] ?? "", LT_REC: env["LT_REC"] ?? "", LT_TOLD: env["LT_TOLD"] ?? "", NOTIFY_ROWS: env["NOTIFY_ROWS"] ?? "", OPEN: env["OPEN"] ?? "",
    OPEN_NAMES: env["OPEN_NAMES"] ?? "", OPEN_ROSTER: env["OPEN_ROSTER"] ?? "", ORDERS: env["ORDERS"] ?? "", ROW_WORK: env["ROW_WORK"] ?? "",
    RUN_STATE_RAW: env["RUN_STATE_RAW"] ?? "", SCHED_BEHIND: env["SCHED_BEHIND"] ?? "", SCHED_CHAIN: env["SCHED_CHAIN"] ?? "",
    SCHED_FILL: env["SCHED_FILL"] ?? "", SCHED_GAP: env["SCHED_GAP"] ?? "", SCHED_GATE_ROOM: env["SCHED_GATE_ROOM"] ?? "",
    SCHED_IDLE_AT: env["SCHED_IDLE_AT"] ?? "", SCHED_OFFERED: env["SCHED_OFFERED"] ?? "", SCHED_OVER: env["SCHED_OVER"] ?? "",
    SCHED_OWED: env["SCHED_OWED"] ?? "", SCHED_READY: env["SCHED_READY"] ?? "", SCHED_READY_ALL: env["SCHED_READY_ALL"] ?? "",
    SCHED_READY_W: env["SCHED_READY_W"] ?? "", SCHED_STEP: env["SCHED_STEP"] ?? "", SCHED_WAITING: env["SCHED_WAITING"] ?? "", SD_LRC: env["SD_LRC"] ?? "",
    SD_ORDER_NAMES: env["SD_ORDER_NAMES"] ?? "", SD_STOPS: env["SD_STOPS"] ?? "", TICK_ACKED_NAMES: env["TICK_ACKED_NAMES"] ?? "",
    TICK_ACT: env["TICK_ACT"] ?? "", TICK_ACTS: env["TICK_ACTS"] ?? "", TICK_ANSWERED: env["TICK_ANSWERED"] ?? "", TICK_BUF: env["TICK_BUF"] ?? "",
    TICK_CHANGE: env["TICK_CHANGE"] ?? "", TICK_CHANGE_STORE: env["TICK_CHANGE_STORE"] ?? "", TICK_DECIDED: env["TICK_DECIDED"] ?? "",
    TICK_DECISION: env["TICK_DECISION"] ?? "", TICK_DIGEST: env["TICK_DIGEST"] ?? "", TICK_DIGEST_FILE: env["TICK_DIGEST_FILE"] ?? "",
    TICK_DUTY: env["TICK_DUTY"] ?? "", TICK_ENTRIES: env["TICK_ENTRIES"] ?? "", TICK_FAULT: env["TICK_FAULT"] ?? "",
    TICK_GATE_FIELD: env["TICK_GATE_FIELD"] ?? "", TICK_GATE_KEYS: env["TICK_GATE_KEYS"] ?? "", TICK_GATE_NEW: env["TICK_GATE_NEW"] ?? "",
    TICK_HELD: env["TICK_HELD"] ?? "", TICK_HELD_KINDS: env["TICK_HELD_KINDS"] ?? "", TICK_HOLDERS: env["TICK_HOLDERS"] ?? "",
    TICK_HOLDS: env["TICK_HOLDS"] ?? "", TICK_LANDINGS: env["TICK_LANDINGS"] ?? "", TICK_MARKS: env["TICK_MARKS"] ?? "",
    TICK_NOTIFY_ARMS: env["TICK_NOTIFY_ARMS"] ?? "", TICK_OCCUPIED: env["TICK_OCCUPIED"] ?? "", TICK_OCC_NAMES: env["TICK_OCC_NAMES"] ?? "",
    TICK_ONYOU: env["TICK_ONYOU"] ?? "", TICK_ONYOU_KEY: env["TICK_ONYOU_KEY"] ?? "", TICK_ORPHANS: env["TICK_ORPHANS"] ?? "",
    TICK_PANEL_AT: env["TICK_PANEL_AT"] ?? "", TICK_PLAN_CUR: env["TICK_PLAN_CUR"] ?? "", TICK_PLAN_IDS: env["TICK_PLAN_IDS"] ?? "",
    TICK_PLAN_ROWS: env["TICK_PLAN_ROWS"] ?? "", TICK_RECONCILE: env["TICK_RECONCILE"] ?? "", TICK_RESTART: env["TICK_RESTART"] ?? "",
    TICK_RESTART_FILES: env["TICK_RESTART_FILES"] ?? "", TICK_RESTART_KEY: env["TICK_RESTART_KEY"] ?? "", TICK_RESTART_ROOT: env["TICK_RESTART_ROOT"] ?? "",
    TICK_REST_WHY: env["TICK_REST_WHY"] ?? "", TICK_RETURNS: env["TICK_RETURNS"] ?? "", TICK_ROOM_OWN: env["TICK_ROOM_OWN"] ?? "", TICK_ROOM_WAITS: "",
    TICK_ROOT: env["TICK_ROOT"] ?? "", TICK_RUNS_KEY: env["TICK_RUNS_KEY"] ?? "", TICK_RUNS_LINES: env["TICK_RUNS_LINES"] ?? "",
    TICK_RUN_ROOT: env["TICK_RUN_ROOT"] ?? "", TICK_RUN_STATE: env["TICK_RUN_STATE"] ?? "", TICK_SINCE: env["TICK_SINCE"] ?? "",
    TICK_STANDING_NAMED: env["TICK_STANDING_NAMED"] ?? "", TICK_STEP: env["TICK_STEP"] ?? "", TICK_TR: env["TICK_TR"] ?? "",
    TICK_UNACKED_NAMES: env["TICK_UNACKED_NAMES"] ?? "", TICK_UNCHANGED: env["TICK_UNCHANGED"] ?? "", TICK_WAIT: env["TICK_WAIT"] ?? "",
    TICK_WAITED: env["TICK_WAITED"] ?? "", TICK_WHOLE: env["TICK_WHOLE"] ?? "", TOTAL: env["TOTAL"] ?? "", US_NOTIFY_IDS: env["US_NOTIFY_IDS"] ?? "",
    VERDICT_OUT: env["VERDICT_OUT"] ?? "", WL_MERGE: env["WL_MERGE"] ?? "", WL_PLAN: env["WL_PLAN"] ?? "", WL_PR: env["WL_PR"] ?? "",
    WL_REPO: env["WL_REPO"] ?? "", WL_REST: env["WL_REST"] ?? "", WL_TOKEN: env["WL_TOKEN"] ?? "", WP_KEPT: "", WP_ROOT: env["WP_ROOT"] ?? "",
    _TICK_PUB_AWK: env["_TICK_PUB_AWK"] ?? "", _UNITS_MEMO_FLOOR: env["_UNITS_MEMO_FLOOR"] ?? "", _WL_STAT: env["_WL_STAT"] ?? "",
    // hooks/preflight-probe.sh
    ATTESTATION_VERSIONS_SUPPORTED: env["ATTESTATION_VERSIONS_SUPPORTED"] ?? "", BLOCKING_FAILED: 0, LEGACY_STATE_FILE: env["LEGACY_STATE_FILE"] ?? "",
    LOCK_DIR: env["LOCK_DIR"] ?? "", LOCK_HELD: 0, STATE_BASENAME_PREFIX: env["STATE_BASENAME_PREFIX"] ?? "",
    STATE_BASENAME_SUFFIX: env["STATE_BASENAME_SUFFIX"] ?? "", _probe_line: env["_probe_line"] ?? "", tmp: env["tmp"] ?? "",
    // hooks/session-poker.sh
    ADOPT_READS_SCHEMA: env["ADOPT_READS_SCHEMA"] ?? "", ADOPT_REPORT_ONLY: env["ADOPT_REPORT_ONLY"] ?? "", ADOPT_SCHEMA: env["ADOPT_SCHEMA"] ?? "",
    ADOPT_TAIL_CAP: 0, ADOPT_TAIL_MIN: 0, ADOPT_WHY: env["ADOPT_WHY"] ?? "", AK_KEY: env["AK_KEY"] ?? "", AK_WHY: env["AK_WHY"] ?? "",
    AMEND_BY: env["AMEND_BY"] ?? "", AMEND_FILES: env["AMEND_FILES"] ?? "", AMEND_NAME: env["AMEND_NAME"] ?? "", AMEND_REASON: env["AMEND_REASON"] ?? "",
    AM_WHY: env["AM_WHY"] ?? "", AN_KIND: env["AN_KIND"] ?? "", AN_SUBJ: env["AN_SUBJ"] ?? "", AN_WHY: env["AN_WHY"] ?? "", AP_ADDS: env["AP_ADDS"] ?? "",
    AP_NAME: env["AP_NAME"] ?? "", AP_NUM: env["AP_NUM"] ?? "", AP_OPT: env["AP_OPT"] ?? "", AP_RAISE: env["AP_RAISE"] ?? "", AP_REPLY: env["AP_REPLY"] ?? "",
    AP_UNDO: env["AP_UNDO"] ?? "", AP_WHY: env["AP_WHY"] ?? "", BFB_OF: env["BFB_OF"] ?? "", BFB_OWED: env["BFB_OWED"] ?? "", BFB_ROWS: env["BFB_ROWS"] ?? "",
    BIND_ARG: env["BIND_ARG"] ?? "", BIONIC_LIB_WANT: env["BIONIC_LIB_WANT"] ?? "", BRF_ID: env["BRF_ID"] ?? "", BRF_NAME: env["BRF_NAME"] ?? "",
    BY_ACT: env["BY_ACT"] ?? "", BY_WHY: env["BY_WHY"] ?? "", CF_AT: env["CF_AT"] ?? "", DC_ALL: env["DC_ALL"] ?? "", DC_FORM: env["DC_FORM"] ?? "",
    DC_GRANT: env["DC_GRANT"] ?? "", DC_HOLDS: env["DC_HOLDS"] ?? "", DC_OWN: env["DC_OWN"] ?? "", DC_PARTS: [], DC_PUT: env["DC_PUT"] ?? "",
    DC_REC: env["DC_REC"] ?? "", DC_REPLY: env["DC_REPLY"] ?? "", DC_RULE: env["DC_RULE"] ?? "", DC_TITLE: env["DC_TITLE"] ?? "", DC_YN: env["DC_YN"] ?? "",
    DC_YN_FORM: env["DC_YN_FORM"] ?? "", DG_MISSED: env["DG_MISSED"] ?? "", DG_Q: env["DG_Q"] ?? "", DG_TEXT: env["DG_TEXT"] ?? "",
    DIE_SAID: env["DIE_SAID"] ?? "", EXTEND_NAME: env["EXTEND_NAME"] ?? "", EXTEND_REASON: env["EXTEND_REASON"] ?? "", EXTEND_TO: env["EXTEND_TO"] ?? "",
    FM_ID: env["FM_ID"] ?? "", FM_ROW: env["FM_ROW"] ?? "", FM_SENT_RAW: env["FM_SENT_RAW"] ?? "", FM_TO: env["FM_TO"] ?? "",
    FM_WHY_RAW: env["FM_WHY_RAW"] ?? "", FR_O: env["FR_O"] ?? "", FR_P: env["FR_P"] ?? "", FR_R: env["FR_R"] ?? "", FR_S: env["FR_S"] ?? "",
    FR_T: env["FR_T"] ?? "", FR_W: env["FR_W"] ?? "", FR_WHY: env["FR_WHY"] ?? "", HOLD_REASON_SLOT: env["HOLD_REASON_SLOT"] ?? "",
    HOOK_DIR: env["HOOK_DIR"] ?? "", HO_ARG_PATH: env["HO_ARG_PATH"] ?? "", IN_ACT: env["IN_ACT"] ?? "", IN_BY: env["IN_BY"] ?? "", IN_ID: env["IN_ID"] ?? "",
    IN_REF: env["IN_REF"] ?? "", IN_SAID: env["IN_SAID"] ?? "", IN_TO: env["IN_TO"] ?? "", IN_WORDS: env["IN_WORDS"] ?? "", LR_ARG: env["LR_ARG"] ?? "",
    LR_HH: env["LR_HH"] ?? "", LR_ROWS: env["LR_ROWS"] ?? "", LR_SC: env["LR_SC"] ?? "", LR_SINCE: env["LR_SINCE"] ?? "", LR_UNTIL: env["LR_UNTIL"] ?? "",
    OR_LIFT: env["OR_LIFT"] ?? "", OR_WORDS: env["OR_WORDS"] ?? "", OV_SET: env["OV_SET"] ?? "", OV_UNDO: env["OV_UNDO"] ?? "", OV_VAL: env["OV_VAL"] ?? "",
    PATROL_DIGEST_SCHEMA: env["PATROL_DIGEST_SCHEMA"] ?? "", PFC_ART: env["PFC_ART"] ?? "", PFC_OUT: env["PFC_OUT"] ?? "", PF_ENVS: env["PF_ENVS"] ?? "",
    PF_EVID: env["PF_EVID"] ?? "", PF_EVIDS: env["PF_EVIDS"] ?? "", PF_KIND: env["PF_KIND"] ?? "", PF_QUESTION: env["PF_QUESTION"] ?? "",
    PF_READER: env["PF_READER"] ?? "", PK_FIELDS: [], PK_UNDO: env["PK_UNDO"] ?? "", POKER_BRIEF_WORDS: env["POKER_BRIEF_WORDS"] ?? "",
    POKER_DECISION_SCHEMA: env["POKER_DECISION_SCHEMA"] ?? "", POKER_HELD_RUN: env["POKER_HELD_RUN"] ?? "", POKER_HOLD_PRIMED: env["POKER_HOLD_PRIMED"] ?? "",
    POKER_ID: env["POKER_ID"] ?? "", POKER_ID_ARGS: [], POKER_INTERVAL_DEFAULT: env["POKER_INTERVAL_DEFAULT"] ?? "", POKER_RUN_OPEN: env["POKER_RUN_OPEN"] ?? "",
    POKER_RUN_PLAN: env["POKER_RUN_PLAN"] ?? "", POKER_RUN_RESOLVED: env["POKER_RUN_RESOLVED"] ?? "", POKER_WORD: env["POKER_WORD"] ?? "",
    PR_ARG: env["PR_ARG"] ?? "", PR_KIND: env["PR_KIND"] ?? "", PUT_KEPT: env["PUT_KEPT"] ?? "", PUT_NAME: env["PUT_NAME"] ?? "",
    PV_CHECK: env["PV_CHECK"] ?? "", PV_CUR: env["PV_CUR"] ?? "", PV_CUR_UNREAD: env["PV_CUR_UNREAD"] ?? "", PV_ID: env["PV_ID"] ?? "",
    PV_ID_ALNUM: env["PV_ID_ALNUM"] ?? "", PV_KEY: env["PV_KEY"] ?? "", PV_MARK: env["PV_MARK"] ?? "", PV_NEW: env["PV_NEW"] ?? "",
    PV_PLAN: env["PV_PLAN"] ?? "", PV_REPO: env["PV_REPO"] ?? "", PV_SID: env["PV_SID"] ?? "", QA_ROW: env["QA_ROW"] ?? "", RA_USAGE: env["RA_USAGE"] ?? "",
    RK_Q: env["RK_Q"] ?? "", RK_REC: env["RK_REC"] ?? "", RL_SAID: env["RL_SAID"] ?? "", RL_URL: env["RL_URL"] ?? "", RL_VER: env["RL_VER"] ?? "",
    ROW_COPY_ARGS: [], RR_AGAINST: env["RR_AGAINST"] ?? "", RR_ARG: env["RR_ARG"] ?? "", RR_OLD_VERB: env["RR_OLD_VERB"] ?? "",
    RR_PREVIEW: env["RR_PREVIEW"] ?? "", RS_ARG: env["RS_ARG"] ?? "", RULE_PARTS: [], RULE_PERSON: env["RULE_PERSON"] ?? "", RULE_REST: [],
    RULE_TEXT: env["RULE_TEXT"] ?? "", RULE_WRITER: env["RULE_WRITER"] ?? "", RUN_DEFAULT: env["RUN_DEFAULT"] ?? "", RUN_ELAPSED: env["RUN_ELAPSED"] ?? "",
    RUN_ID: env["RUN_ID"] ?? "", RUN_LAST_WRITTEN: env["RUN_LAST_WRITTEN"] ?? "", RUN_NAME: env["RUN_NAME"] ?? "", RUN_OUT: env["RUN_OUT"] ?? "",
    RUN_PID: env["RUN_PID"] ?? "", RUN_PROGRESS: env["RUN_PROGRESS"] ?? "", RUN_RC: env["RUN_RC"] ?? "", RUN_ROSTER: env["RUN_ROSTER"] ?? "",
    RUN_ROW_RC: env["RUN_ROW_RC"] ?? "", RUN_SAID: env["RUN_SAID"] ?? "", RUN_STARTED: env["RUN_STARTED"] ?? "", RUN_STATE: env["RUN_STATE"] ?? "",
    SCHED_FACTS_PLAN: env["SCHED_FACTS_PLAN"] ?? "", SCHED_HOLDS: env["SCHED_HOLDS"] ?? "", SCHED_LIVE_PLAN: env["SCHED_LIVE_PLAN"] ?? "",
    SCHED_PLAN: env["SCHED_PLAN"] ?? "", SESSION_ID: env["SESSION_ID"] ?? "", SG_ACT: env["SG_ACT"] ?? "", SG_ARG: env["SG_ARG"] ?? "", SG_OPS: [],
    SITREP_MARK_NONE: env["SITREP_MARK_NONE"] ?? "", SITREP_MARK_OVER: env["SITREP_MARK_OVER"] ?? "", SITREP_MARK_WITHIN: env["SITREP_MARK_WITHIN"] ?? "",
    SR_ARG: env["SR_ARG"] ?? "", SR_LINE: env["SR_LINE"] ?? "", SR_MACHINE: env["SR_MACHINE"] ?? "", SR_REPORT_ONLY: env["SR_REPORT_ONLY"] ?? "",
    SR_WHY: env["SR_WHY"] ?? "", ST_ID: env["ST_ID"] ?? "", ST_NAME: env["ST_NAME"] ?? "", ST_ROLE: env["ST_ROLE"] ?? "",
    SWEEP_REPORT_ONLY: env["SWEEP_REPORT_ONLY"] ?? "", SWEEP_SCHEMA: env["SWEEP_SCHEMA"] ?? "", SWEEP_WINDOWED: env["SWEEP_WINDOWED"] ?? "",
    TA_BID: env["TA_BID"] ?? "", TA_BORN: env["TA_BORN"] ?? "", TA_BORN_IDS: env["TA_BORN_IDS"] ?? "", TA_BORN_SUITE: env["TA_BORN_SUITE"] ?? "",
    TA_CALL: env["TA_CALL"] ?? "", TA_CALL_FACTS: [], TA_DROP: env["TA_DROP"] ?? "", TA_FINDINGS: env["TA_FINDINGS"] ?? "", TA_ID: env["TA_ID"] ?? "",
    TA_JUDGED: env["TA_JUDGED"] ?? "", TA_WHY: env["TA_WHY"] ?? "", TICK_CARRIERS: env["TICK_CARRIERS"] ?? "",
    TICK_CARRIERS_READ: env["TICK_CARRIERS_READ"] ?? "", TICK_ENDED: env["TICK_ENDED"] ?? "", TICK_ENDED_READ: env["TICK_ENDED_READ"] ?? "",
    UNITS_FACTS_STATE: env["UNITS_FACTS_STATE"] ?? "", UNITS_LIVE_HEAD: env["UNITS_LIVE_HEAD"] ?? "", UNITS_READINGS_STATE: env["UNITS_READINGS_STATE"] ?? "",
    VERB: env["VERB"] ?? "", WV_Q: env["WV_Q"] ?? "", WV_WHY_RAW: env["WV_WHY_RAW"] ?? "", _HANDOFF_ISO_RE: env["_HANDOFF_ISO_RE"] ?? "",
    _ROW_SHORT_AWK: env["_ROW_SHORT_AWK"] ?? "", _SITREP_DAYS: env["_SITREP_DAYS"] ?? "", _SITREP_LOCAL: env["_SITREP_LOCAL"] ?? "",
    _SITREP_ZONE: env["_SITREP_ZONE"] ?? "", _bl_l: env["_bl_l"] ?? "", droot: env["droot"] ?? "", p: env["p"] ?? "",
    // hooks/session-start.sh
    DOCS: env["DOCS"] ?? "", HOOK_ROOT: env["HOOK_ROOT"] ?? "", QUIET: env["QUIET"] ?? "", RUN_LIST_CAP: 0, SS_ANSWER: env["SS_ANSWER"] ?? "",
    SS_FACTS: env["SS_FACTS"] ?? "", SS_FACTS_PLAN: env["SS_FACTS_PLAN"] ?? "", SS_POLL_TICKS_PER_SEC: 0, SS_UNREAD: env["SS_UNREAD"] ?? "",
    // hooks/session-sweeper.sh
    ACKED_COUNT: env["ACKED_COUNT"] ?? "", ACKED_NAMES: env["ACKED_NAMES"] ?? "", ACKED_OPEN: env["ACKED_OPEN"] ?? "", ACKED_READ: 0,
    ACK_COMMAND: env["ACK_COMMAND"] ?? "", CONJUNCT: env["CONJUNCT"] ?? "", EVENTS_OWN: env["EVENTS_OWN"] ?? "", EVENTS_OWN_FOUND: 0, EVENTS_OWN_READ: 0,
    FOLLOWUP_OPEN: env["FOLLOWUP_OPEN"] ?? "", FOLLOWUP_READ: 0, LANDING_DIR_MAXDEPTH: 0, LANDING_DIR_SCAN_CAP: 0, LEDGER_FILE: env["LEDGER_FILE"] ?? "",
    LEDGER_SCHEMA: env["LEDGER_SCHEMA"] ?? "", LIVE_REASON: env["LIVE_REASON"] ?? "", SAID: env["SAID"] ?? "", TURN_ENDS: env["TURN_ENDS"] ?? "",
    TURN_ENDS_READ: env["TURN_ENDS_READ"] ?? "", VERDICT_CAUSE: env["VERDICT_CAUSE"] ?? "", VERDICT_COMMAND: env["VERDICT_COMMAND"] ?? "",
    VERDICT_DETAIL: env["VERDICT_DETAIL"] ?? "", VERDICT_STATE: env["VERDICT_STATE"] ?? "",
    // hooks/stop-check.sh
    OWN_SESSION_ID: env["OWN_SESSION_ID"] ?? "", PROJECTS: env["PROJECTS"] ?? "", SLUGS: env["SLUGS"] ?? "",
    // hooks/stop-orders.sh
    ORDER_AT: env["ORDER_AT"] ?? "", ORDER_SCHEMA: env["ORDER_SCHEMA"] ?? "", ROSTER_NAMES: [], ROSTER_ROWS: [], _SR_ID: env["_SR_ID"] ?? "",
    _SR_PLAN: env["_SR_PLAN"] ?? "", _at: env["_at"] ?? "", _detail: env["_detail"] ?? "", _landed: env["_landed"] ?? "", _line: env["_line"] ?? "", _live_ok: 0,
    _state: env["_state"] ?? "", _tbr: env["_tbr"] ?? "", _tree: env["_tree"] ?? "",
    // hooks/watch-witness.sh
    W_PID: env["W_PID"] ?? "",
    // hooks/watch.sh
    W_CLI: env["W_CLI"] ?? "", W_FLOOR: env["W_FLOOR"] ?? "", W_GOT: env["W_GOT"] ?? "", W_LIM: env["W_LIM"] ?? "", W_PE: env["W_PE"] ?? "",
    W_RC: env["W_RC"] ?? "",
    // payload/scripts/booked.sh
    BOOKED_ASK_DIR: env["BOOKED_ASK_DIR"] ?? "", BOOKED_CLAIM: env["BOOKED_CLAIM"] ?? "", BOOKED_ID: env["BOOKED_ID"] ?? "", BOOKED_KEY: env["BOOKED_KEY"] ?? "",
    BOOKED_KILLED_RC: 0, BOOKED_LIVE_PID: env["BOOKED_LIVE_PID"] ?? "", BOOKED_NOTE: env["BOOKED_NOTE"] ?? "", BOOKED_OUTER_NOTE: env["BOOKED_OUTER_NOTE"] ?? "",
    BOOKED_OWN: 0, BOOKED_PROG: env["BOOKED_PROG"] ?? "", BOOKED_PROG_AT: env["BOOKED_PROG_AT"] ?? "", BOOKED_ROSTER: env["BOOKED_ROSTER"] ?? "",
    BOOKED_SAMPLE_TICKS: env["BOOKED_SAMPLE_TICKS"] ?? "", BOOKED_SELF_DIR: env["BOOKED_SELF_DIR"] ?? "", BOOKED_T0: env["BOOKED_T0"] ?? "", BOOKED_WAITED_RC: 0,
    BOOKED_WITHIN: env["BOOKED_WITHIN"] ?? "", CHILD: env["CHILD"] ?? "", agent: env["agent"] ?? "", cls: env["cls"] ?? "", cmd: env["cmd"] ?? "",
    expect: env["expect"] ?? "", kill_after: env["kill_after"] ?? "", no_wait: 0, run_log: env["run_log"] ?? "", run_shell: env["run_shell"] ?? "", runner: 0,
    stamp_dir: env["stamp_dir"] ?? "", stamp_dirty: env["stamp_dirty"] ?? "", stamp_file: env["stamp_file"] ?? "", stamp_head: env["stamp_head"] ?? "",
    suites: env["suites"] ?? "", unplaced: 0,
    // payload/scripts/close-out.sh
    ARCHIVED_LINE: env["ARCHIVED_LINE"] ?? "", ARCHIVED_OUT: env["ARCHIVED_OUT"] ?? "", CONT: env["CONT"] ?? "", CONT_LINE: env["CONT_LINE"] ?? "",
    CONT_REL: env["CONT_REL"] ?? "", CO_ASKS: env["CO_ASKS"] ?? "", CO_AT: env["CO_AT"] ?? "", CO_CARRIED: env["CO_CARRIED"] ?? "",
    CO_CENSUS: env["CO_CENSUS"] ?? "", CO_DEFER: env["CO_DEFER"] ?? "", CO_DELIVERED: env["CO_DELIVERED"] ?? "", CO_DELIVERED_AT: env["CO_DELIVERED_AT"] ?? "",
    CO_DEPLOYED: env["CO_DEPLOYED"] ?? "", CO_DEPLOY_FIELDS: [], CO_DEPLOY_GIVEN: env["CO_DEPLOY_GIVEN"] ?? "", CO_DEPLOY_NAMED: env["CO_DEPLOY_NAMED"] ?? "",
    CO_DEPLOY_SAYS: env["CO_DEPLOY_SAYS"] ?? "", CO_DEPLOY_WHY: env["CO_DEPLOY_WHY"] ?? "", CO_DROPPED: env["CO_DROPPED"] ?? "",
    CO_GOV_LINES: env["CO_GOV_LINES"] ?? "", CO_HA_LINES: env["CO_HA_LINES"] ?? "", CO_HA_READ: env["CO_HA_READ"] ?? "", CO_HH_CONT: env["CO_HH_CONT"] ?? "",
    CO_HH_LINE: env["CO_HH_LINE"] ?? "", CO_HOLD: env["CO_HOLD"] ?? "", CO_HOLD_SAYS: env["CO_HOLD_SAYS"] ?? "", CO_HOLD_SID: env["CO_HOLD_SID"] ?? "",
    CO_HO_CLOCK: env["CO_HO_CLOCK"] ?? "", CO_HO_FILE: env["CO_HO_FILE"] ?? "", CO_HO_REL: env["CO_HO_REL"] ?? "", CO_HO_WRITTEN: env["CO_HO_WRITTEN"] ?? "",
    CO_INHERITED: env["CO_INHERITED"] ?? "", CO_INSTRUCT_WHY: env["CO_INSTRUCT_WHY"] ?? "", CO_INTEGRATE: env["CO_INTEGRATE"] ?? "",
    CO_ISS_DONE: env["CO_ISS_DONE"] ?? "", CO_ISS_LEFT: env["CO_ISS_LEFT"] ?? "", CO_ISS_PART: env["CO_ISS_PART"] ?? "", CO_ISS_WHY: env["CO_ISS_WHY"] ?? "",
    CO_LANDS: env["CO_LANDS"] ?? "", CO_LANDS_OPEN: env["CO_LANDS_OPEN"] ?? "", CO_LIB: env["CO_LIB"] ?? "", CO_LOCK: env["CO_LOCK"] ?? "",
    CO_LOCKED: env["CO_LOCKED"] ?? "", CO_MERGE_COMMIT: env["CO_MERGE_COMMIT"] ?? "", CO_MERGE_RC: env["CO_MERGE_RC"] ?? "",
    CO_MERGE_REF: env["CO_MERGE_REF"] ?? "", CO_MERGE_WHY: env["CO_MERGE_WHY"] ?? "", CO_MERGE_WS: env["CO_MERGE_WS"] ?? "",
    CO_MONITORED: env["CO_MONITORED"] ?? "", CO_MX_LINES: env["CO_MX_LINES"] ?? "", CO_ORDINARY: env["CO_ORDINARY"] ?? "", CO_OWED_WHY: env["CO_OWED_WHY"] ?? "",
    CO_REQ: env["CO_REQ"] ?? "", CO_RV_BASE: env["CO_RV_BASE"] ?? "", CO_RV_COMMIT: env["CO_RV_COMMIT"] ?? "", CO_RV_LINE: env["CO_RV_LINE"] ?? "",
    CO_SCRATCH_GONE: env["CO_SCRATCH_GONE"] ?? "", CO_SCRATCH_KEPT: env["CO_SCRATCH_KEPT"] ?? "", CO_SCRIPTS: env["CO_SCRIPTS"] ?? "",
    CO_SC_LINES: env["CO_SC_LINES"] ?? "", CO_SEC_MSG: env["CO_SEC_MSG"] ?? "", CO_SETTLED: env["CO_SETTLED"] ?? "", CO_SID: env["CO_SID"] ?? "",
    CO_STATE: env["CO_STATE"] ?? "", CO_STEP: env["CO_STEP"] ?? "", CO_STEP8_KEPT: env["CO_STEP8_KEPT"] ?? "", CO_TARGET: env["CO_TARGET"] ?? "",
    CO_TREES: env["CO_TREES"] ?? "", CO_UNREAD: env["CO_UNREAD"] ?? "", CO_VERIFIED: env["CO_VERIFIED"] ?? "", CO_WT_ALL: env["CO_WT_ALL"] ?? "",
    CO_WT_KEPT: env["CO_WT_KEPT"] ?? "", CO_WT_MERGED: env["CO_WT_MERGED"] ?? "", DROOT: env["DROOT"] ?? "", EPIC_PLAN: env["EPIC_PLAN"] ?? "",
    EPIC_SHIPPED_HEADER: env["EPIC_SHIPPED_HEADER"] ?? "", FACTS_HEAD: env["FACTS_HEAD"] ?? "", FACTS_LINES: env["FACTS_LINES"] ?? "",
    FACTS_RC: env["FACTS_RC"] ?? "", FACTS_SAYS: env["FACTS_SAYS"] ?? "", FACTS_WHY: env["FACTS_WHY"] ?? "", GATE_ERR: env["GATE_ERR"] ?? "",
    GATE_LINE: env["GATE_LINE"] ?? "", GATE_RC: env["GATE_RC"] ?? "", HOST_LINE: env["HOST_LINE"] ?? "", INTEGRATION: env["INTEGRATION"] ?? "",
    LANDS_LINE: env["LANDS_LINE"] ?? "", MERGE_LINE: env["MERGE_LINE"] ?? "", NOW: env["NOW"] ?? "", PARKED: env["PARKED"] ?? "",
    PARKED_WHY: env["PARKED_WHY"] ?? "", PLANS_DIR: env["PLANS_DIR"] ?? "", PREFLIGHT_ERR: env["PREFLIGHT_ERR"] ?? "",
    PREFLIGHT_LINE: env["PREFLIGHT_LINE"] ?? "", PREFLIGHT_RC: env["PREFLIGHT_RC"] ?? "", PRUNE_LINE: env["PRUNE_LINE"] ?? "", RELEASE: env["RELEASE"] ?? "",
    ROOT: env["ROOT"] ?? "", STEP_REFUSAL: env["STEP_REFUSAL"] ?? "", TAG_LINE: env["TAG_LINE"] ?? "", TAG_RC: env["TAG_RC"] ?? "",
    TASKS_LINE: env["TASKS_LINE"] ?? "", TMP_DIR: env["TMP_DIR"] ?? "", TMP_LINE: env["TMP_LINE"] ?? "", TODAY: env["TODAY"] ?? "",
    VERSION: env["VERSION"] ?? "", WAVE_NUM: env["WAVE_NUM"] ?? "", WAVE_SLUG: env["WAVE_SLUG"] ?? "", WORKING: env["WORKING"] ?? "",
    WT_LINE: env["WT_LINE"] ?? "", WT_UNDO: env["WT_UNDO"] ?? "",
    // payload/scripts/doctor.sh
    BIONIC_PLUGIN_ID: env["BIONIC_PLUGIN_ID"] ?? "", DEP_VERSIONS: env["DEP_VERSIONS"] ?? "", DOCTOR_INSTALL_PATH: env["DOCTOR_INSTALL_PATH"] ?? "",
    DOCTOR_NIL: env["DOCTOR_NIL"] ?? "", DOCTOR_OK: env["DOCTOR_OK"] ?? "", DOCTOR_ONLY: env["DOCTOR_ONLY"] ?? "", DOCTOR_ROOT: env["DOCTOR_ROOT"] ?? "",
    DOCTOR_SETUP_ROUTE: env["DOCTOR_SETUP_ROUTE"] ?? "", FIX_LINES_OTHER: env["FIX_LINES_OTHER"] ?? "", FIX_NAMES_SETUP: env["FIX_NAMES_SETUP"] ?? "",
    HAVE_JQ: env["HAVE_JQ"] ?? "", N_FIX: env["N_FIX"] ?? "", PATROL_ROWS: env["PATROL_ROWS"] ?? "", RESOURCES_ROWS: env["RESOURCES_ROWS"] ?? "",
    RUN_ROWS: env["RUN_ROWS"] ?? "", _DOCTOR_HERE_MEMO: env["_DOCTOR_HERE_MEMO"] ?? "", _DOCTOR_PNPM_CAUSE: env["_DOCTOR_PNPM_CAUSE"] ?? "",
    _doctor_probe_line: env["_doctor_probe_line"] ?? "", _g_st: env["_g_st"] ?? "", _p_blind: env["_p_blind"] ?? "", _p_here: env["_p_here"] ?? "",
    _p_open: env["_p_open"] ?? "", _p_present: env["_p_present"] ?? "", _p_sid: env["_p_sid"] ?? "", dep_name: env["dep_name"] ?? "",
    // payload/scripts/lib/acts.sh
    ACTS_ARGS: env["ACTS_ARGS"] ?? "", ACTS_ASKED_SAYS: env["ACTS_ASKED_SAYS"] ?? "", ACTS_ASKS: env["ACTS_ASKS"] ?? "", ACTS_BAD: env["ACTS_BAD"] ?? "",
    ACTS_BRANCH: env["ACTS_BRANCH"] ?? "", ACTS_BY: env["ACTS_BY"] ?? "", ACTS_DATA: env["ACTS_DATA"] ?? "", ACTS_FILES: env["ACTS_FILES"] ?? "",
    ACTS_GIT_DATA: env["ACTS_GIT_DATA"] ?? "", ACTS_GIT_RE: env["ACTS_GIT_RE"] ?? "", ACTS_HEAD: env["ACTS_HEAD"] ?? "", ACTS_HOST_RE: env["ACTS_HOST_RE"] ?? "",
    ACTS_KEY: env["ACTS_KEY"] ?? "", ACTS_KIND: env["ACTS_KIND"] ?? "", ACTS_LAUNCH: env["ACTS_LAUNCH"] ?? "", ACTS_LEAD: env["ACTS_LEAD"] ?? "",
    ACTS_NUM: env["ACTS_NUM"] ?? "", ACTS_OFF: env["ACTS_OFF"] ?? "", ACTS_PART_RE: env["ACTS_PART_RE"] ?? "", ACTS_PERMIT: env["ACTS_PERMIT"] ?? "",
    ACTS_PERMIT_ROW: env["ACTS_PERMIT_ROW"] ?? "", ACTS_P_ACT: env["ACTS_P_ACT"] ?? "", ACTS_P_SAID: env["ACTS_P_SAID"] ?? "",
    ACTS_P_SAYS: env["ACTS_P_SAYS"] ?? "", ACTS_P_SCOPE: env["ACTS_P_SCOPE"] ?? "", ACTS_P_WHY: env["ACTS_P_WHY"] ?? "",
    ACTS_QUESTION: env["ACTS_QUESTION"] ?? "", ACTS_RAISE_ROW: env["ACTS_RAISE_ROW"] ?? "", ACTS_REFUSED: env["ACTS_REFUSED"] ?? "",
    ACTS_SAID: env["ACTS_SAID"] ?? "", ACTS_SAY: env["ACTS_SAY"] ?? "", ACTS_SCRIPT: env["ACTS_SCRIPT"] ?? "", ACTS_SEEN: env["ACTS_SEEN"] ?? "",
    ACTS_SET_DIR: env["ACTS_SET_DIR"] ?? "", ACTS_SET_FILE: env["ACTS_SET_FILE"] ?? "", ACTS_SET_RE: env["ACTS_SET_RE"] ?? "",
    ACTS_STILL_RE: env["ACTS_STILL_RE"] ?? "", ACTS_TAB: env["ACTS_TAB"] ?? "", ACTS_TABLE: env["ACTS_TABLE"] ?? "", ACTS_TAG_SAYS: env["ACTS_TAG_SAYS"] ?? "",
    ACTS_UNDO: env["ACTS_UNDO"] ?? "", ACTS_UNKNOWN: env["ACTS_UNKNOWN"] ?? "", ACTS_UNNAMED: env["ACTS_UNNAMED"] ?? "", ACTS_UNREAD: env["ACTS_UNREAD"] ?? "",
    ACTS_USE: env["ACTS_USE"] ?? "", ACTS_VERB: env["ACTS_VERB"] ?? "", ACTS_WORDS: env["ACTS_WORDS"] ?? "", ACTS_WORD_SAID: env["ACTS_WORD_SAID"] ?? "",
    OWED_PLAN: env["OWED_PLAN"] ?? "", _ACTS_AF: env["_ACTS_AF"] ?? "", _ACTS_CMD: env["_ACTS_CMD"] ?? "", _ACTS_COMMIT: env["_ACTS_COMMIT"] ?? "",
    _ACTS_FED: env["_ACTS_FED"] ?? "", _ACTS_FEDS: [], _ACTS_LATER: env["_ACTS_LATER"] ?? "", _ACTS_LN: env["_ACTS_LN"] ?? "",
    _ACTS_MERGE: env["_ACTS_MERGE"] ?? "", _ACTS_MOVED: env["_ACTS_MOVED"] ?? "", _ACTS_NAME: env["_ACTS_NAME"] ?? "", _ACTS_OBJECT: env["_ACTS_OBJECT"] ?? "",
    _ACTS_OWN: env["_ACTS_OWN"] ?? "", _ACTS_OWN_OF: env["_ACTS_OWN_OF"] ?? "", _ACTS_PR: env["_ACTS_PR"] ?? "", _ACTS_SET: env["_ACTS_SET"] ?? "",
    _ACTS_T: env["_ACTS_T"] ?? "", _ACTS_TF: env["_ACTS_TF"] ?? "", _ACTS_V: env["_ACTS_V"] ?? "", _ACTS_VARS: env["_ACTS_VARS"] ?? "",
    _ACTS_WORD: env["_ACTS_WORD"] ?? "", have: env["have"] ?? "", say: env["say"] ?? "", segs: env["segs"] ?? "",
    // payload/scripts/lib/agents.sh
    _LA_CACHE_ANS_TS: env["_LA_CACHE_ANS_TS"] ?? "", _LA_CACHE_ERR: env["_LA_CACHE_ERR"] ?? "", _LA_CACHE_KEY: env["_LA_CACHE_KEY"] ?? "",
    _LA_CACHE_OUT: env["_LA_CACHE_OUT"] ?? "", _LA_CACHE_RC: 0, _LA_JQ_TOOL_USES: env["_LA_JQ_TOOL_USES"] ?? "", _LA_MSGS_OUT: env["_LA_MSGS_OUT"] ?? "",
    _LA_NTS_AWK: env["_LA_NTS_AWK"] ?? "", _LA_ROW_CLOSED_STATUS: env["_LA_ROW_CLOSED_STATUS"] ?? "", _LA_STATUS_WORD: env["_LA_STATUS_WORD"] ?? "",
    _LA_STOPS_KEY: env["_LA_STOPS_KEY"] ?? "", _LA_STOPS_OUT: env["_LA_STOPS_OUT"] ?? "",
    // payload/scripts/lib/alias.sh
    ALIAS_GONE: env["ALIAS_GONE"] ?? "", ALIAS_GONE_SAID: env["ALIAS_GONE_SAID"] ?? "", ALIAS_MAP: env["ALIAS_MAP"] ?? "", ALIAS_TOKEN: env["ALIAS_TOKEN"] ?? "",
    // payload/scripts/lib/alive.sh
    ALIVE_READ: env["ALIVE_READ"] ?? "", _A_CWD: env["_A_CWD"] ?? "", _A_PID: env["_A_PID"] ?? "", _A_SID: env["_A_SID"] ?? "", _A_START: env["_A_START"] ?? "",
    // payload/scripts/lib/anchors.sh
    ANCHORS_CALL_ERE: env["ANCHORS_CALL_ERE"] ?? "", _ANC_AWK: env["_ANC_AWK"] ?? "", _ANC_FNHEAD: env["_ANC_FNHEAD"] ?? "",
    // payload/scripts/lib/archive.sh
    _ARCHIVE_BASE: env["_ARCHIVE_BASE"] ?? "", _ARCHIVE_CANDS: [], _ARCHIVE_DROOT: env["_ARCHIVE_DROOT"] ?? "", _ARCHIVE_NAMED: env["_ARCHIVE_NAMED"] ?? "",
    _ARCHIVE_OUT: [], _ARCHIVE_PLAN: env["_ARCHIVE_PLAN"] ?? "", _ARCHIVE_ROOT: env["_ARCHIVE_ROOT"] ?? "", _ARCHIVE_STATE: env["_ARCHIVE_STATE"] ?? "",
    _ARCHIVE_TRACKED: env["_ARCHIVE_TRACKED"] ?? "",
    // payload/scripts/lib/binding.sh
    BIND_DELIVERED: env["BIND_DELIVERED"] ?? "", BIND_HOLDERS: env["BIND_HOLDERS"] ?? "", BIND_REFUSAL: env["BIND_REFUSAL"] ?? "",
    BIND_SESSION: env["BIND_SESSION"] ?? "", BIND_SESSION_ACTS: env["BIND_SESSION_ACTS"] ?? "", _RUN_LINEAGE: env["_RUN_LINEAGE"] ?? "",
    _RUN_LINEAGE_KEY: env["_RUN_LINEAGE_KEY"] ?? "",
    // payload/scripts/lib/brief.sh
    BRIEF_FILE_NAME: env["BRIEF_FILE_NAME"] ?? "", BRIEF_FILE_REL: env["BRIEF_FILE_REL"] ?? "", BRIEF_FILE_ROW: env["BRIEF_FILE_ROW"] ?? "",
    BRIEF_FILE_STATE: env["BRIEF_FILE_STATE"] ?? "", BRIEF_FILE_SUM: env["BRIEF_FILE_SUM"] ?? "", BRIEF_FILE_TEXT: env["BRIEF_FILE_TEXT"] ?? "",
    // payload/scripts/lib/ceilings.sh
    SC_LIMIT: env["SC_LIMIT"] ?? "", SC_MARGIN_S: 0, SC_S: env["SC_S"] ?? "",
    // payload/scripts/lib/checks.sh
    BIONIC_NOTIFY_TOPIC_FROM: env["BIONIC_NOTIFY_TOPIC_FROM"] ?? "", BIONIC_WALL_HOOKS: env["BIONIC_WALL_HOOKS"] ?? "",
    _BIONIC_CHECKS_DUPS: env["_BIONIC_CHECKS_DUPS"] ?? "", _BIONIC_CHECKS_DUPS_READ: env["_BIONIC_CHECKS_DUPS_READ"] ?? "",
    _BIONIC_CHECKS_LOADER_PROBE: env["_BIONIC_CHECKS_LOADER_PROBE"] ?? "", _BIONIC_CHECKS_TABLE: env["_BIONIC_CHECKS_TABLE"] ?? "",
    // payload/scripts/lib/cmd-class.sh
    CMD_CLASS_PICKED: env["CMD_CLASS_PICKED"] ?? "", CMD_HEAVY_CLASSES: env["CMD_HEAVY_CLASSES"] ?? "", CMD_HEAVY_TABLE: env["CMD_HEAVY_TABLE"] ?? "",
    CMD_RUN_NORM_AWK: env["CMD_RUN_NORM_AWK"] ?? "", CMD_WORD_FOLD_AWK: env["CMD_WORD_FOLD_AWK"] ?? "", _CMD_CB_DIR: env["_CMD_CB_DIR"] ?? "", _CMD_CB_RC: 0,
    _CMD_DOOR: env["_CMD_DOOR"] ?? "", _CMD_DOOR_AT: env["_CMD_DOOR_AT"] ?? "", _CMD_EFFECTS_AWK: env["_CMD_EFFECTS_AWK"] ?? "",
    _CMD_EFFECTS_STUBS: env["_CMD_EFFECTS_STUBS"] ?? "", _CMD_NAMED: env["_CMD_NAMED"] ?? "", _CMD_PLACE_AWK: env["_CMD_PLACE_AWK"] ?? "",
    _CMD_PLACE_STUB: env["_CMD_PLACE_STUB"] ?? "", _CMD_WRITES_AWK: env["_CMD_WRITES_AWK"] ?? "",
    // payload/scripts/lib/context.sh
    BIONIC_CONTEXT_WANT_RUN: 0, BIONIC_CWD: env["BIONIC_CWD"] ?? "", BIONIC_DEADLINE_LIVE: 0, BIONIC_DEADLINE_PID: env["BIONIC_DEADLINE_PID"] ?? "",
    BIONIC_DEADLINE_SECS: env["BIONIC_DEADLINE_SECS"] ?? "", BIONIC_ENGAGED: "", BIONIC_INPUT: env["BIONIC_INPUT"] ?? "", BIONIC_ROOT: env["BIONIC_ROOT"] ?? "",
    BIONIC_RUN_PLAN: env["BIONIC_RUN_PLAN"] ?? "", BIONIC_RUN_WORD: env["BIONIC_RUN_WORD"] ?? "", BIONIC_SID: env["BIONIC_SID"] ?? "",
    BIONIC_WORKTREE: env["BIONIC_WORKTREE"] ?? "", _BIONIC_DEADLINE_ANS: env["_BIONIC_DEADLINE_ANS"] ?? "",
    _BIONIC_DEADLINE_AT: env["_BIONIC_DEADLINE_AT"] ?? "", _BIONIC_DEADLINE_BODY: env["_BIONIC_DEADLINE_BODY"] ?? "",
    _BIONIC_DEADLINE_ERR: env["_BIONIC_DEADLINE_ERR"] ?? "", _BIONIC_DEADLINE_OUT: env["_BIONIC_DEADLINE_OUT"] ?? "",
    _BIONIC_DEADLINE_PARENT: env["_BIONIC_DEADLINE_PARENT"] ?? "", _BIONIC_DEADLINE_RC: env["_BIONIC_DEADLINE_RC"] ?? "",
    _BIONIC_DEADLINE_REC: env["_BIONIC_DEADLINE_REC"] ?? "", _BIONIC_DEADLINE_RUN: [], _BIONIC_JQ_AGENTID: env["_BIONIC_JQ_AGENTID"] ?? "",
    _BIONIC_JQ_AGENTTYPE: env["_BIONIC_JQ_AGENTTYPE"] ?? "", _BIONIC_JQ_BG: env["_BIONIC_JQ_BG"] ?? "", _BIONIC_JQ_BTIDS: env["_BIONIC_JQ_BTIDS"] ?? "",
    _BIONIC_JQ_CWD: env["_BIONIC_JQ_CWD"] ?? "", _BIONIC_JQ_END: env["_BIONIC_JQ_END"] ?? "", _BIONIC_JQ_EVENT: env["_BIONIC_JQ_EVENT"] ?? "",
    _BIONIC_JQ_HASBT: env["_BIONIC_JQ_HASBT"] ?? "", _BIONIC_JQ_SID: env["_BIONIC_JQ_SID"] ?? "", _BIONIC_JQ_STATE: env["_BIONIC_JQ_STATE"] ?? "",
    _BIONIC_JQ_STOPACT: env["_BIONIC_JQ_STOPACT"] ?? "", _BIONIC_JQ_TIMEOUT: env["_BIONIC_JQ_TIMEOUT"] ?? "", _BIONIC_JQ_TOOL: env["_BIONIC_JQ_TOOL"] ?? "",
    _BIONIC_JQ_TRANSCR: env["_BIONIC_JQ_TRANSCR"] ?? "", _BIONIC_LATE_F: env["_BIONIC_LATE_F"] ?? "", _BIONIC_LATE_N: env["_BIONIC_LATE_N"] ?? "",
    _BIONIC_WALK_ANSWER: env["_BIONIC_WALK_ANSWER"] ?? "", _BIONIC_WALK_DIR: env["_BIONIC_WALK_DIR"] ?? "", _BIONIC_WALK_GIT: env["_BIONIC_WALK_GIT"] ?? "",
    _BIONIC_WALK_REPORT: env["_BIONIC_WALK_REPORT"] ?? "", _BIONIC_WALK_WT: env["_BIONIC_WALK_WT"] ?? "",
    // payload/scripts/lib/deps.sh
    BIONIC_DEFAULT_PERMISSION_MODE: env["BIONIC_DEFAULT_PERMISSION_MODE"] ?? "", BIONIC_DEP_TABLE: env["BIONIC_DEP_TABLE"] ?? "",
    BIONIC_PERMISSION_MODE_RC_NOTE: env["BIONIC_PERMISSION_MODE_RC_NOTE"] ?? "", SETUP_PLUGIN_CHANGED: env["SETUP_PLUGIN_CHANGED"] ?? "",
    // payload/scripts/lib/detach.sh
    DETACH_PID: env["DETACH_PID"] ?? "", DETACH_SCRUB: env["DETACH_SCRUB"] ?? "",
    // payload/scripts/lib/detect.sh
    BIONIC_ALIAS_START: env["BIONIC_ALIAS_START"] ?? "", BIONIC_ENV_END: env["BIONIC_ENV_END"] ?? "", BIONIC_ENV_START: env["BIONIC_ENV_START"] ?? "",
    BIONIC_PLUGIN_ROOT: env["BIONIC_PLUGIN_ROOT"] ?? "", BIONIC_RC_BARE: env["BIONIC_RC_BARE"] ?? "",
    BIONIC_TODO_EXPORT_PATTERN: env["BIONIC_TODO_EXPORT_PATTERN"] ?? "", DETECT_AUTO_MEMORY_KEY: env["DETECT_AUTO_MEMORY_KEY"] ?? "",
    DETECT_MARKETPLACE_NAME_JQ: env["DETECT_MARKETPLACE_NAME_JQ"] ?? "", DETECT_MARKETPLACE_SOURCE_JQ: env["DETECT_MARKETPLACE_SOURCE_JQ"] ?? "",
    DETECT_PLUGIN_DUPLICATES_JQ: env["DETECT_PLUGIN_DUPLICATES_JQ"] ?? "", DETECT_PLUGIN_INSTALL_PATH_JQ: env["DETECT_PLUGIN_INSTALL_PATH_JQ"] ?? "",
    DETECT_PLUGIN_SHA_JQ: env["DETECT_PLUGIN_SHA_JQ"] ?? "",
    // payload/scripts/lib/dispatch.sh
    DISPATCH_DETAIL: env["DISPATCH_DETAIL"] ?? "", DISPATCH_FACT: env["DISPATCH_FACT"] ?? "", DISPATCH_FIX: env["DISPATCH_FIX"] ?? "",
    DISPATCH_HOLDERS: env["DISPATCH_HOLDERS"] ?? "", _DISPATCH_FIRST_DETAIL: env["_DISPATCH_FIRST_DETAIL"] ?? "",
    _DISPATCH_FIRST_FACT: env["_DISPATCH_FIRST_FACT"] ?? "", _DISPATCH_FIRST_FIX: env["_DISPATCH_FIRST_FIX"] ?? "",
    _DISPATCH_HOLDERS: env["_DISPATCH_HOLDERS"] ?? "", _DISPATCH_LINES: env["_DISPATCH_LINES"] ?? "", _DISPATCH_N: env["_DISPATCH_N"] ?? "",
    // payload/scripts/lib/english.sh
    _ENGLISH_AWK: env["_ENGLISH_AWK"] ?? "",
    // payload/scripts/lib/env.sh
    ENV_KEYS: env["ENV_KEYS"] ?? "", ENV_SET_JQ: env["ENV_SET_JQ"] ?? "", ENV_UNSET_JQ: env["ENV_UNSET_JQ"] ?? "", PRINCIPLES_END: env["PRINCIPLES_END"] ?? "",
    PRINCIPLES_START: env["PRINCIPLES_START"] ?? "", RC_END: env["RC_END"] ?? "", RC_ITEMS: env["RC_ITEMS"] ?? "", RC_START: env["RC_START"] ?? "",
    // payload/scripts/lib/fields.sh
    _LINE_FIELDS_AWK: env["_LINE_FIELDS_AWK"] ?? "",
    // payload/scripts/lib/fill.sh
    FILL_SAID: env["FILL_SAID"] ?? "", FILL_WHY: env["FILL_WHY"] ?? "", ROSTER_ROW_WHY: env["ROSTER_ROW_WHY"] ?? "", _FILL_APPROVED: env["_FILL_APPROVED"] ?? "",
    _FILL_BUILD: env["_FILL_BUILD"] ?? "", _FILL_CURRENT_PLAN: env["_FILL_CURRENT_PLAN"] ?? "", _FILL_CURRENT_VALUE: env["_FILL_CURRENT_VALUE"] ?? "",
    _FILL_HOLD: "", _FILL_HOLDS: env["_FILL_HOLDS"] ?? "", _FILL_HOLDS_PLAN: env["_FILL_HOLDS_PLAN"] ?? "", _FILL_HOLD_PLAN: env["_FILL_HOLD_PLAN"] ?? "",
    _FILL_MH: env["_FILL_MH"] ?? "", _FILL_MH_PLAN: env["_FILL_MH_PLAN"] ?? "", _FILL_MH_RC: "", _FILL_ORDER: env["_FILL_ORDER"] ?? "",
    _FILL_ORDER_PLAN: env["_FILL_ORDER_PLAN"] ?? "", _FILL_PLACES_PLAN: env["_FILL_PLACES_PLAN"] ?? "", _FILL_REVIEW_AT: env["_FILL_REVIEW_AT"] ?? "",
    _FILL_UNREAD: env["_FILL_UNREAD"] ?? "", _FILL_WHOLE: env["_FILL_WHOLE"] ?? "", _RRO_DIR: env["_RRO_DIR"] ?? "", _RRO_KEPT: env["_RRO_KEPT"] ?? "",
    _RRO_LIVE: env["_RRO_LIVE"] ?? "", _RRO_LIVE_READ: env["_RRO_LIVE_READ"] ?? "", _RRO_NOW: env["_RRO_NOW"] ?? "", _RRO_PLAN: env["_RRO_PLAN"] ?? "",
    _RRO_PLAN_RC: env["_RRO_PLAN_RC"] ?? "", _RRO_ROOT: env["_RRO_ROOT"] ?? "", _RRO_SWEPT: env["_RRO_SWEPT"] ?? "", _RRO_WINDOW: env["_RRO_WINDOW"] ?? "",
    _RRO_XACKS: env["_RRO_XACKS"] ?? "",
    // payload/scripts/lib/fold.sh
    BIONIC_DUTY: env["BIONIC_DUTY"] ?? "", BIONIC_FOLD_ASKED: "", BIONIC_FOLD_BLOCKS: env["BIONIC_FOLD_BLOCKS"] ?? "", _BF_PEND_ASK: env["_BF_PEND_ASK"] ?? "",
    _BF_PEND_CONTEXT: env["_BF_PEND_CONTEXT"] ?? "", _BF_PEND_DETAIL: env["_BF_PEND_DETAIL"] ?? "", _BF_PEND_FACT: env["_BF_PEND_FACT"] ?? "",
    _BF_PEND_FIX: env["_BF_PEND_FIX"] ?? "", _BF_PEND_MODE: env["_BF_PEND_MODE"] ?? "", _BF_PEND_UPDATED_INPUT: env["_BF_PEND_UPDATED_INPUT"] ?? "",
    _BF_PEND_VERB: env["_BF_PEND_VERB"] ?? "",
    // payload/scripts/lib/follow.sh
    FOLLOW_AT: env["FOLLOW_AT"] ?? "", FOLLOW_BASE: "", FOLLOW_BATCH: env["FOLLOW_BATCH"] ?? "", FOLLOW_BUSY: env["FOLLOW_BUSY"] ?? "",
    FOLLOW_CMD: env["FOLLOW_CMD"] ?? "", FOLLOW_DUE: env["FOLLOW_DUE"] ?? "", FOLLOW_ENDED: env["FOLLOW_ENDED"] ?? "", FOLLOW_FLOOR: env["FOLLOW_FLOOR"] ?? "",
    FOLLOW_FREE: env["FOLLOW_FREE"] ?? "", FOLLOW_GOT: env["FOLLOW_GOT"] ?? "", FOLLOW_HEAD: env["FOLLOW_HEAD"] ?? "", FOLLOW_HOLD: env["FOLLOW_HOLD"] ?? "",
    FOLLOW_KIND: env["FOLLOW_KIND"] ?? "", FOLLOW_LOG: env["FOLLOW_LOG"] ?? "", FOLLOW_OPEN: env["FOLLOW_OPEN"] ?? "", FOLLOW_OWN: env["FOLLOW_OWN"] ?? "",
    FOLLOW_RC: env["FOLLOW_RC"] ?? "", FOLLOW_RED: env["FOLLOW_RED"] ?? "", FOLLOW_ROWS: env["FOLLOW_ROWS"] ?? "", FOLLOW_STOOD: env["FOLLOW_STOOD"] ?? "",
    FOLLOW_TAKEN: env["FOLLOW_TAKEN"] ?? "", FOLLOW_TIMED_AT: env["FOLLOW_TIMED_AT"] ?? "", FOLLOW_WAITS: env["FOLLOW_WAITS"] ?? "",
    FOLLOW_WORK: env["FOLLOW_WORK"] ?? "", _FOLLOW_GATE: env["_FOLLOW_GATE"] ?? "", _FOLLOW_HELD: env["_FOLLOW_HELD"] ?? "",
    _FOLLOW_LIB_DIR: env["_FOLLOW_LIB_DIR"] ?? "", _FOLLOW_LT: env["_FOLLOW_LT"] ?? "", _FOLLOW_RUN: env["_FOLLOW_RUN"] ?? "",
    _FOLLOW_WHOLE: env["_FOLLOW_WHOLE"] ?? "", _FOLLOW_WHOLE_AWK: env["_FOLLOW_WHOLE_AWK"] ?? "", ps: env["ps"] ?? "",
    // payload/scripts/lib/gate.sh
    BIONIC_GATE_LANDING: env["BIONIC_GATE_LANDING"] ?? "", BIONIC_GATE_RECORD: env["BIONIC_GATE_RECORD"] ?? "", GATE_ASK_FILE: env["GATE_ASK_FILE"] ?? "",
    GATE_ASK_ID: env["GATE_ASK_ID"] ?? "", GATE_BUSY: env["GATE_BUSY"] ?? "", GATE_NAME: env["GATE_NAME"] ?? "", _GATE_AGENT: env["_GATE_AGENT"] ?? "",
    _GATE_COMMON: env["_GATE_COMMON"] ?? "", _GATE_FITS_AWK: env["_GATE_FITS_AWK"] ?? "", _GATE_GITDIR: env["_GATE_GITDIR"] ?? "",
    _GATE_ID: env["_GATE_ID"] ?? "", _GATE_KEEP_DEFAULT: 0, _GATE_KEEP_SAID: "", _GATE_LINEAGE: "", _GATE_MARK_KEEP: 0, _GATE_ME: env["_GATE_ME"] ?? "",
    _GATE_PICK_AWK: env["_GATE_PICK_AWK"] ?? "", _GATE_PLACED: 0, _GATE_REFUSED_FOR: env["_GATE_REFUSED_FOR"] ?? "",
    _GATE_REFUSED_LINE: env["_GATE_REFUSED_LINE"] ?? "", _GATE_TERMED: 0, _GATE_TERM_ARMED: 0, _GATE_TERM_WAS: env["_GATE_TERM_WAS"] ?? "",
    _GATE_TREE: env["_GATE_TREE"] ?? "", _GATE_WINDOW_DEFAULT: 0, _GATE_WRITER_AWK: env["_GATE_WRITER_AWK"] ?? "", _GD: env["_GD"] ?? "",
    _G_ADMIT_T0: env["_G_ADMIT_T0"] ?? "", _G_AHEAD: env["_G_AHEAD"] ?? "", _G_ANC: env["_G_ANC"] ?? "", _G_BUSY: env["_G_BUSY"] ?? "",
    _G_CARRIER: env["_G_CARRIER"] ?? "", _G_CPU: env["_G_CPU"] ?? "", _G_DONE: env["_G_DONE"] ?? "", _G_DONE_FOR: env["_G_DONE_FOR"] ?? "",
    _G_EBB: env["_G_EBB"] ?? "", _G_FILE: env["_G_FILE"] ?? "", _G_FIRST: env["_G_FIRST"] ?? "", _G_FULL: env["_G_FULL"] ?? "", _G_GAP: env["_G_GAP"] ?? "",
    _G_HD: env["_G_HD"] ?? "", _G_HN: env["_G_HN"] ?? "", _G_HP: env["_G_HP"] ?? "", _G_HPID: env["_G_HPID"] ?? "", _G_IDLE: env["_G_IDLE"] ?? "",
    _G_IDLE_LOAD: env["_G_IDLE_LOAD"] ?? "", _G_LAND: env["_G_LAND"] ?? "", _G_LASTIN: env["_G_LASTIN"] ?? "", _G_LEG: env["_G_LEG"] ?? "",
    _G_LOOK: env["_G_LOOK"] ?? "", _G_LOOKS: env["_G_LOOKS"] ?? "", _G_LWAIT: env["_G_LWAIT"] ?? "", _G_MARK: env["_G_MARK"] ?? "", _G_MK: env["_G_MK"] ?? "",
    _G_NOW: env["_G_NOW"] ?? "", _G_NUM: env["_G_NUM"] ?? "", _G_P: env["_G_P"] ?? "", _G_PASS: env["_G_PASS"] ?? "", _G_PATHS: [],
    _G_PLAN: env["_G_PLAN"] ?? "", _G_PROM: env["_G_PROM"] ?? "", _G_QUEUE: env["_G_QUEUE"] ?? "", _G_RAN: env["_G_RAN"] ?? "",
    _G_READING: env["_G_READING"] ?? "", _G_ROOT: env["_G_ROOT"] ?? "", _G_ROWS: env["_G_ROWS"] ?? "", _G_SEEN: env["_G_SEEN"] ?? "",
    _G_SINCE: env["_G_SINCE"] ?? "", _G_T0: env["_G_T0"] ?? "", _G_UNF: env["_G_UNF"] ?? "", _G_UNIT: env["_G_UNIT"] ?? "", _G_WAIT: env["_G_WAIT"] ?? "",
    _G_WAITED: env["_G_WAITED"] ?? "", _G_WALK: env["_G_WALK"] ?? "", _G_WHOLE: "", _L_carrier: env["_L_carrier"] ?? "", _L_first: env["_L_first"] ?? "",
    _L_landing: env["_L_landing"] ?? "", _L_seq: env["_L_seq"] ?? "", _L_span: env["_L_span"] ?? "", _L_state: env["_L_state"] ?? "",
    _R_admitted: env["_R_admitted"] ?? "", _R_asked: env["_R_asked"] ?? "", _R_class: env["_R_class"] ?? "", _R_cpu0: env["_R_cpu0"] ?? "",
    _R_ended: env["_R_ended"] ?? "", _R_holder: env["_R_holder"] ?? "", _R_key: env["_R_key"] ?? "", _R_kind: env["_R_kind"] ?? "",
    _R_landing: env["_R_landing"] ?? "", _R_left: env["_R_left"] ?? "", _R_load: env["_R_load"] ?? "", _R_promise: env["_R_promise"] ?? "",
    _R_rc: env["_R_rc"] ?? "", _R_record: env["_R_record"] ?? "", _R_state: env["_R_state"] ?? "", _R_tree: env["_R_tree"] ?? "", _R_who: env["_R_who"] ?? "",
    _R_within: env["_R_within"] ?? "", new: env["new"] ?? "", reading: env["reading"] ?? "",
    // payload/scripts/lib/git-argv.sh
    CMD_WORD_FOLDED: env["CMD_WORD_FOLDED"] ?? "", GIT_ARGS: env["GIT_ARGS"] ?? "", GIT_ARGV_AWK: env["GIT_ARGV_AWK"] ?? "",
    GIT_ARGV_ENV_CHDIR: env["GIT_ARGV_ENV_CHDIR"] ?? "", GIT_ARGV_ENV_SPLIT: env["GIT_ARGV_ENV_SPLIT"] ?? "", GIT_ARGV_FED_TEXT: env["GIT_ARGV_FED_TEXT"] ?? "",
    GIT_ARGV_FEEDERS: env["GIT_ARGV_FEEDERS"] ?? "", GIT_ARGV_FEEDS_RE: env["GIT_ARGV_FEEDS_RE"] ?? "", GIT_ARGV_FRONT: env["GIT_ARGV_FRONT"] ?? "",
    GIT_ARGV_HOSTS: env["GIT_ARGV_HOSTS"] ?? "", GIT_ARGV_INNER: env["GIT_ARGV_INNER"] ?? "", GIT_ARGV_INTERPS: env["GIT_ARGV_INTERPS"] ?? "",
    GIT_ARGV_LANG: env["GIT_ARGV_LANG"] ?? "", GIT_ARGV_LAUNCH: env["GIT_ARGV_LAUNCH"] ?? "", GIT_ARGV_LIB_LOADED: 0,
    GIT_ARGV_PRINT_RE: env["GIT_ARGV_PRINT_RE"] ?? "", GIT_ARGV_RAN: env["GIT_ARGV_RAN"] ?? "", GIT_ARGV_REDIR_AWK: env["GIT_ARGV_REDIR_AWK"] ?? "",
    GIT_ARGV_REST: env["GIT_ARGV_REST"] ?? "", GIT_ARGV_RS: env["GIT_ARGV_RS"] ?? "", GIT_ARGV_RUNS_RE: env["GIT_ARGV_RUNS_RE"] ?? "",
    GIT_ARGV_SHELLS: env["GIT_ARGV_SHELLS"] ?? "", GIT_ARGV_SSH: env["GIT_ARGV_SSH"] ?? "", GIT_ARGV_US: env["GIT_ARGV_US"] ?? "",
    GIT_ARGV_WORD: env["GIT_ARGV_WORD"] ?? "", GIT_ARGV_WORDS: [], GIT_ARGV_XI: env["GIT_ARGV_XI"] ?? "", GIT_DELETE: "", GIT_DRY: "", GIT_FILLED: "",
    GIT_FORCE: "", GIT_OPTS: env["GIT_OPTS"] ?? "", GIT_PUSH_LONG: env["GIT_PUSH_LONG"] ?? "", GIT_PUSH_SUBS: env["GIT_PUSH_SUBS"] ?? "",
    GIT_PUSH_UNNAMED: env["GIT_PUSH_UNNAMED"] ?? "", GIT_REFSPECS: env["GIT_REFSPECS"] ?? "", GIT_REMOTE: env["GIT_REMOTE"] ?? "", GIT_SUB: env["GIT_SUB"] ?? "",
    GIT_TAGS: "", _GIT_ARGV_SAVED_F: 0, _GIT_ARGV_SAVED_IFS: env["_GIT_ARGV_SAVED_IFS"] ?? "", _GIT_ARGV_TOOL: [], _fed: env["_fed"] ?? "",
    // payload/scripts/lib/grant.sh
    GRANT_BEFORE: env["GRANT_BEFORE"] ?? "", GRANT_CREDENTIAL_STORES: env["GRANT_CREDENTIAL_STORES"] ?? "", GRANT_DELETE_ROOTS: env["GRANT_DELETE_ROOTS"] ?? "",
    GRANT_DENY_CATEGORY: env["GRANT_DENY_CATEGORY"] ?? "", GRANT_DENY_MESSAGE: env["GRANT_DENY_MESSAGE"] ?? "",
    GRANT_DENY_REASON: env["GRANT_DENY_REASON"] ?? "", GRANT_FAIL_MESSAGE: env["GRANT_FAIL_MESSAGE"] ?? "", GRANT_FAIL_REASON: env["GRANT_FAIL_REASON"] ?? "",
    GRANT_GH_ARGS: env["GRANT_GH_ARGS"] ?? "", GRANT_GH_SUB: env["GRANT_GH_SUB"] ?? "", GRANT_GH_VERB: env["GRANT_GH_VERB"] ?? "", GRANT_LIB_LOADED: 0,
    GRANT_MAIN_ROOT: env["GRANT_MAIN_ROOT"] ?? "", GRANT_NL: env["GRANT_NL"] ?? "", GRANT_PASS_GEM: env["GRANT_PASS_GEM"] ?? "",
    GRANT_PASS_NPM: env["GRANT_PASS_NPM"] ?? "", GRANT_PLACE: env["GRANT_PLACE"] ?? "", GRANT_READ_SUBS: env["GRANT_READ_SUBS"] ?? "",
    GRANT_ROWS: env["GRANT_ROWS"] ?? "", GRANT_SIGNS: env["GRANT_SIGNS"] ?? "", GRANT_STATE_CLASSES: env["GRANT_STATE_CLASSES"] ?? "",
    GRANT_TAB: env["GRANT_TAB"] ?? "", GRANT_WRITES_CARGO: env["GRANT_WRITES_CARGO"] ?? "", GRANT_WRITES_NPM: env["GRANT_WRITES_NPM"] ?? "",
    GRANT_WRITE_ROOTS: env["GRANT_WRITE_ROOTS"] ?? "", _GRANT_CAT: env["_GRANT_CAT"] ?? "", _GRANT_CRED_RE: env["_GRANT_CRED_RE"] ?? "",
    _GRANT_CRED_SCREEN: env["_GRANT_CRED_SCREEN"] ?? "", _GRANT_P: env["_GRANT_P"] ?? "", _GRANT_RC_DIR: env["_GRANT_RC_DIR"] ?? "",
    _GRANT_RC_REAL: env["_GRANT_RC_REAL"] ?? "", _GRANT_READS: env["_GRANT_READS"] ?? "", _GRANT_RESOLVED: env["_GRANT_RESOLVED"] ?? "",
    _GRANT_SCREEN_RE: env["_GRANT_SCREEN_RE"] ?? "",
    // payload/scripts/lib/handoff.sh
    HANDOFF_HOME: env["HANDOFF_HOME"] ?? "", HANDOFF_SECTIONS: env["HANDOFF_SECTIONS"] ?? "",
    // payload/scripts/lib/host.sh
    HOST_ACCOUNT: env["HOST_ACCOUNT"] ?? "", HOST_TOKEN: env["HOST_TOKEN"] ?? "", HOST_WHY: env["HOST_WHY"] ?? "",
    // payload/scripts/lib/keys.sh
    KEYS_STATE: env["KEYS_STATE"] ?? "", KEYS_STEP: env["KEYS_STEP"] ?? "", _KEYS_FILE: env["_KEYS_FILE"] ?? "", _KEYS_HOME: env["_KEYS_HOME"] ?? "",
    _KEYS_SEEN: env["_KEYS_SEEN"] ?? "",
    // payload/scripts/lib/line.sh
    LANDING_KEY_ALPHABET: env["LANDING_KEY_ALPHABET"] ?? "", LINE_ACKED: env["LINE_ACKED"] ?? "", LINE_ACTUAL: env["LINE_ACTUAL"] ?? "",
    LINE_ASKED: env["LINE_ASKED"] ?? "", LINE_AT: env["LINE_AT"] ?? "", LINE_BASE: env["LINE_BASE"] ?? "", LINE_BY: env["LINE_BY"] ?? "",
    LINE_CAND: env["LINE_CAND"] ?? "", LINE_CAUSE: env["LINE_CAUSE"] ?? "", LINE_CAUSE_AT: env["LINE_CAUSE_AT"] ?? "", LINE_CHECKOUT: env["LINE_CHECKOUT"] ?? "",
    LINE_CLEAN: env["LINE_CLEAN"] ?? "", LINE_COMMAND_FAIL: env["LINE_COMMAND_FAIL"] ?? "", LINE_COMMAND_LOG: env["LINE_COMMAND_LOG"] ?? "",
    LINE_COMMAND_RC: env["LINE_COMMAND_RC"] ?? "", LINE_DEBT_ID: env["LINE_DEBT_ID"] ?? "", LINE_DEBT_SUITE: env["LINE_DEBT_SUITE"] ?? "",
    LINE_DEBT_TOKEN: env["LINE_DEBT_TOKEN"] ?? "", LINE_ENTRY_EVENTS: env["LINE_ENTRY_EVENTS"] ?? "", LINE_FLOOR: env["LINE_FLOOR"] ?? "",
    LINE_FOUND: env["LINE_FOUND"] ?? "", LINE_HALVED: env["LINE_HALVED"] ?? "", LINE_KIND: env["LINE_KIND"] ?? "", LINE_LANDING_BAR: 0,
    LINE_LAUNCH: env["LINE_LAUNCH"] ?? "", LINE_LOG: env["LINE_LOG"] ?? "", LINE_MARKED: env["LINE_MARKED"] ?? "", LINE_ME: env["LINE_ME"] ?? "", LINE_NOTE: [],
    LINE_NOW: env["LINE_NOW"] ?? "", LINE_NUMBERS: env["LINE_NUMBERS"] ?? "", LINE_NUMBERS_SAID: env["LINE_NUMBERS_SAID"] ?? "",
    LINE_PAST: env["LINE_PAST"] ?? "", LINE_POLL: env["LINE_POLL"] ?? "", LINE_PROBE: env["LINE_PROBE"] ?? "", LINE_PROMISED: env["LINE_PROMISED"] ?? "",
    LINE_PUBLISHED: env["LINE_PUBLISHED"] ?? "", LINE_PUBLISHED_SUITES: env["LINE_PUBLISHED_SUITES"] ?? "", LINE_RC: env["LINE_RC"] ?? "",
    LINE_RES: env["LINE_RES"] ?? "", LINE_RESULT: env["LINE_RESULT"] ?? "", LINE_RETURN_LOG: env["LINE_RETURN_LOG"] ?? "", LINE_RP: env["LINE_RP"] ?? "",
    LINE_RUN_BY: env["LINE_RUN_BY"] ?? "", LINE_RUN_ONTO: env["LINE_RUN_ONTO"] ?? "", LINE_RUN_PLAN: env["LINE_RUN_PLAN"] ?? "",
    LINE_RUN_WHY: env["LINE_RUN_WHY"] ?? "", LINE_RV_COMMIT: env["LINE_RV_COMMIT"] ?? "", LINE_RV_N: env["LINE_RV_N"] ?? "",
    LINE_RV_SAID: env["LINE_RV_SAID"] ?? "", LINE_RV_STATE: env["LINE_RV_STATE"] ?? "", LINE_RV_VER: env["LINE_RV_VER"] ?? "",
    LINE_SETTLED_F: env["LINE_SETTLED_F"] ?? "", LINE_SHARED: env["LINE_SHARED"] ?? "", LINE_SID: env["LINE_SID"] ?? "", LINE_STARTS: env["LINE_STARTS"] ?? "",
    LINE_SUITE_BAR: env["LINE_SUITE_BAR"] ?? "", LINE_UNWRITTEN: env["LINE_UNWRITTEN"] ?? "", LINE_WHY: env["LINE_WHY"] ?? "",
    LINE_WIDTH: env["LINE_WIDTH"] ?? "", LINE_WRITER: env["LINE_WRITER"] ?? "", LM_ASK: env["LM_ASK"] ?? "", LM_BASE: env["LM_BASE"] ?? "",
    LM_BRANCH: env["LM_BRANCH"] ?? "", LM_COMMIT: env["LM_COMMIT"] ?? "", LM_URL: env["LM_URL"] ?? "", LOG_AT: env["LOG_AT"] ?? "", U: env["U"] ?? "", V: [],
    WORKTREE_CONTRACT_PROG: env["WORKTREE_CONTRACT_PROG"] ?? "", _LINE_ADDS_AWK: env["_LINE_ADDS_AWK"] ?? "", _LINE_ASKED_AT: env["_LINE_ASKED_AT"] ?? "",
    _LINE_CHECKED: env["_LINE_CHECKED"] ?? "", _LINE_CHECK_COM: env["_LINE_CHECK_COM"] ?? "", _LINE_CHECK_HELD: env["_LINE_CHECK_HELD"] ?? "",
    _LINE_CHECK_PLAN: env["_LINE_CHECK_PLAN"] ?? "", _LINE_CHECK_ROW: env["_LINE_CHECK_ROW"] ?? "", _LINE_CHECK_WHY: env["_LINE_CHECK_WHY"] ?? "",
    _LINE_CITES_AWK: env["_LINE_CITES_AWK"] ?? "", _LINE_CODE_AT: env["_LINE_CODE_AT"] ?? "", _LINE_CODE_REF: env["_LINE_CODE_REF"] ?? "",
    _LINE_FIRST: env["_LINE_FIRST"] ?? "", _LINE_GRANT: env["_LINE_GRANT"] ?? "", _LINE_GREEN_AWK: env["_LINE_GREEN_AWK"] ?? "",
    _LINE_HELD: env["_LINE_HELD"] ?? "", _LINE_JUDGED: env["_LINE_JUDGED"] ?? "", _LINE_KEY: env["_LINE_KEY"] ?? "", _LINE_LEASED: env["_LINE_LEASED"] ?? "",
    _LINE_LEX_AWK: env["_LINE_LEX_AWK"] ?? "", _LINE_LIB_DIR: env["_LINE_LIB_DIR"] ?? "", _LINE_LT: env["_LINE_LT"] ?? "", _LINE_LWAIT: env["_LINE_LWAIT"] ?? "",
    _LINE_OVER: env["_LINE_OVER"] ?? "", _LINE_SELF: env["_LINE_SELF"] ?? "", _LINE_SHAPES_AWK: env["_LINE_SHAPES_AWK"] ?? "",
    _LINE_WAITED: env["_LINE_WAITED"] ?? "", _LINE_WHY: env["_LINE_WHY"] ?? "",
    // payload/scripts/lib/loader.sh
    BIONIC_LIB: env["BIONIC_LIB"] ?? "", BIONIC_LIB_CANDS: env["BIONIC_LIB_CANDS"] ?? "", BIONIC_LIB_MISSING: env["BIONIC_LIB_MISSING"] ?? "",
    PERSON_NAME: env["PERSON_NAME"] ?? "", PERSON_SAID: env["PERSON_SAID"] ?? "", _bionic_loader_dir: env["_bionic_loader_dir"] ?? "",
    _bl_dir: env["_bl_dir"] ?? "", _bl_want: env["_bl_want"] ?? "",
    // payload/scripts/lib/log.sh
    LOG_COPY_LOG: env["LOG_COPY_LOG"] ?? "", LOG_COPY_REC: env["LOG_COPY_REC"] ?? "", LOG_COPY_WHY: env["LOG_COPY_WHY"] ?? "", LOG_STALE: env["LOG_STALE"] ?? "",
    LOG_TYPES: env["LOG_TYPES"] ?? "", LOG_USE: env["LOG_USE"] ?? "", _LB: env["_LB"] ?? "", _LC_ASKED: env["_LC_ASKED"] ?? "", _LC_COPY: env["_LC_COPY"] ?? "",
    _LC_HOME: env["_LC_HOME"] ?? "", _LC_LOG: env["_LC_LOG"] ?? "", _LOG_CTL: env["_LOG_CTL"] ?? "", _LOG_FILE: env["_LOG_FILE"] ?? "",
    _LOG_PLAN: env["_LOG_PLAN"] ?? "",
    // payload/scripts/lib/notify.sh
    NOTIFY_KEY: env["NOTIFY_KEY"] ?? "", NOTIFY_RC: 0,
    // payload/scripts/lib/observe.sh
    OBSERVE_CADENCE_DEFAULT_S: 0, OBSERVE_MACHINE_SCHEMA: env["OBSERVE_MACHINE_SCHEMA"] ?? "", OBSERVE_ROSTER: env["OBSERVE_ROSTER"] ?? "",
    OBSERVE_ROSTER_VERSION: env["OBSERVE_ROSTER_VERSION"] ?? "", OBS_ADOPTED_FROM: env["OBS_ADOPTED_FROM"] ?? "", OBS_CADENCE: env["OBS_CADENCE"] ?? "",
    OBS_CADENCE_S: env["OBS_CADENCE_S"] ?? "", OBS_CADENCE_SOURCE: env["OBS_CADENCE_SOURCE"] ?? "", OBS_CLAIMS: env["OBS_CLAIMS"] ?? "", OBS_CLAIMS_NAMED: "",
    OBS_CLAIMS_SOURCE: env["OBS_CLAIMS_SOURCE"] ?? "", OBS_CLASS: env["OBS_CLASS"] ?? "", OBS_CLASSIFICATION: env["OBS_CLASSIFICATION"] ?? "",
    OBS_DELIVERABLES: env["OBS_DELIVERABLES"] ?? "", OBS_DELIV_MISMATCH: env["OBS_DELIV_MISMATCH"] ?? "", OBS_DELIV_PATHS: env["OBS_DELIV_PATHS"] ?? "",
    OBS_DELIV_SOURCE: env["OBS_DELIV_SOURCE"] ?? "", OBS_DELIV_STATE: env["OBS_DELIV_STATE"] ?? "", OBS_DESC: env["OBS_DESC"] ?? "", OBS_ID: env["OBS_ID"] ?? "",
    OBS_LOG: env["OBS_LOG"] ?? "", OBS_LOG_AGE: env["OBS_LOG_AGE"] ?? "", OBS_LOG_MTIME: env["OBS_LOG_MTIME"] ?? "", OBS_LOG_SIZE: env["OBS_LOG_SIZE"] ?? "",
    OBS_MODEL: env["OBS_MODEL"] ?? "", OBS_NAME: env["OBS_NAME"] ?? "", OBS_NOW: env["OBS_NOW"] ?? "", OBS_OK: "",
    OBS_OURS_BECAUSE: env["OBS_OURS_BECAUSE"] ?? "", OBS_PROGRESS: env["OBS_PROGRESS"] ?? "", OBS_PROGRESS_ABS: env["OBS_PROGRESS_ABS"] ?? "",
    OBS_PROGRESS_AGE: env["OBS_PROGRESS_AGE"] ?? "", OBS_PROGRESS_MISMATCH: env["OBS_PROGRESS_MISMATCH"] ?? "",
    OBS_PROGRESS_MTIME: env["OBS_PROGRESS_MTIME"] ?? "", OBS_PROGRESS_NAMED: "", OBS_PROGRESS_SOURCE: env["OBS_PROGRESS_SOURCE"] ?? "",
    OBS_PROGRESS_STATE: env["OBS_PROGRESS_STATE"] ?? "", OBS_ROW: env["OBS_ROW"] ?? "", OBS_ROW_BY_ID: env["OBS_ROW_BY_ID"] ?? "",
    OBS_ROW_BY_NAME: env["OBS_ROW_BY_NAME"] ?? "", OBS_ROW_WITH_ID: env["OBS_ROW_WITH_ID"] ?? "", OBS_SESSION: env["OBS_SESSION"] ?? "",
    OBS_TYPE: env["OBS_TYPE"] ?? "", OBS_TYPED: env["OBS_TYPED"] ?? "",
    // payload/scripts/lib/opinion.sh
    FIRST_PRINCIPLES: env["FIRST_PRINCIPLES"] ?? "", OPINION_MODEL: env["OPINION_MODEL"] ?? "", OPINION_RETURNS: env["OPINION_RETURNS"] ?? "",
    OPINION_RULE_ANSWER: env["OPINION_RULE_ANSWER"] ?? "", OPINION_RULE_SEARCHED: env["OPINION_RULE_SEARCHED"] ?? "", OPINION_WAIT: 0, OPINION_WAIT_DESIGN: 0,
    _OPINION_READ: env["_OPINION_READ"] ?? "",
    // payload/scripts/lib/owed.sh
    OWED_ANSWERS: env["OWED_ANSWERS"] ?? "", OWED_CLOSERS: env["OWED_CLOSERS"] ?? "", OWED_CLOSER_ANY: env["OWED_CLOSER_ANY"] ?? "",
    OWED_DECISIONS: env["OWED_DECISIONS"] ?? "", OWED_DECISIONS_OF: env["OWED_DECISIONS_OF"] ?? "", OWED_HIGH_AFTER: 0, OWED_PROMPT: env["OWED_PROMPT"] ?? "",
    OWED_REPEAT_FIRST: 0, OWED_REPEAT_MAX: 0, OWED_ROUNDS_AWK: env["OWED_ROUNDS_AWK"] ?? "", OWED_SENDS_MAX: 0, OWED_UNHEARD: env["OWED_UNHEARD"] ?? "",
    OWED_URGENT_AFTER: 0, _OWED_EP_AWK: env["_OWED_EP_AWK"] ?? "", _OWED_F: env["_OWED_F"] ?? "", _OWED_FIRST: env["_OWED_FIRST"] ?? "",
    _OWED_MAX: env["_OWED_MAX"] ?? "", _OWED_NEW: env["_OWED_NEW"] ?? "", _OWED_OPENED: env["_OWED_OPENED"] ?? "", _OWED_OPEN_AWK: env["_OWED_OPEN_AWK"] ?? "",
    _OWED_P: env["_OWED_P"] ?? "", _OWED_R: env["_OWED_R"] ?? "", _OWED_REFUSED: env["_OWED_REFUSED"] ?? "", _OWED_REPLY_AWK: env["_OWED_REPLY_AWK"] ?? "",
    _OWED_ROUND_AWK: env["_OWED_ROUND_AWK"] ?? "", _OWED_SENT_AWK: env["_OWED_SENT_AWK"] ?? "",
    // payload/scripts/lib/patrol.sh
    OWED_ROOT: env["OWED_ROOT"] ?? "", OWED_SID: env["OWED_SID"] ?? "", PATROL_INTERVAL_DEFAULT: 0, PATROL_LOAD_CLASS: env["PATROL_LOAD_CLASS"] ?? "",
    PATROL_ROSTER_SCHEMA: env["PATROL_ROSTER_SCHEMA"] ?? "", PATROL_SCHEMA: env["PATROL_SCHEMA"] ?? "",
    PATROL_STATE_ARMED_SUFFIX: env["PATROL_STATE_ARMED_SUFFIX"] ?? "", PATROL_STATE_CLASSES: env["PATROL_STATE_CLASSES"] ?? "", PATROL_VERDICT_SCAN_LINES: 0,
    PATROL_WALL_SCHEMA: env["PATROL_WALL_SCHEMA"] ?? "", RESTART_AGENTS: env["RESTART_AGENTS"] ?? "", RESTART_AT: env["RESTART_AT"] ?? "",
    RESTART_FILES: env["RESTART_FILES"] ?? "", RESTART_RESUME: env["RESTART_RESUME"] ?? "", RESTART_SKILL_PAGE: env["RESTART_SKILL_PAGE"] ?? "",
    RESTART_STATE: env["RESTART_STATE"] ?? "", RESTART_TOLD: env["RESTART_TOLD"] ?? "", WATCH_ANSWERS: env["WATCH_ANSWERS"] ?? "", WATCH_FACT_MAX: 0,
    WATCH_FAILS_WAKE: 0, WATCH_GAP_MAX: 0, WATCH_INTERVAL_DEFAULT: 0, WATCH_INTERVAL_MAX: 0, WATCH_JOIN: 0, WATCH_LEFT: env["WATCH_LEFT"] ?? "",
    WATCH_LIFE_MARGIN: 0, WATCH_LIFE_MAX: 0, WATCH_LINE_MAX: 0, WATCH_NEWS: env["WATCH_NEWS"] ?? "", WATCH_PASS_MIN: 0, WATCH_POKE_WAIT: 0, WATCH_RC_QUIET: 0,
    WATCH_RC_REFUSED: 0, WATCH_RC_REST: 0, WATCH_RC_WAKE: 0, WATCH_RELAY_POLL: 0, WATCH_RELAY_WAIT: 0, WATCH_RESTART_ACT: env["WATCH_RESTART_ACT"] ?? "",
    WATCH_TOLD: env["WATCH_TOLD"] ?? "", WATCH_WHY: env["WATCH_WHY"] ?? "", WATCH_WITNESS_LIMIT: 0, _PATROL_ISO_AWK: env["_PATROL_ISO_AWK"] ?? "",
    _TR_PID: env["_TR_PID"] ?? "", _TR_START: env["_TR_START"] ?? "", _WATCH_ANSWERS_OF: env["_WATCH_ANSWERS_OF"] ?? "",
    _WATCH_KEY_AWK: env["_WATCH_KEY_AWK"] ?? "", _WC: [], _WP: env["_WP"] ?? "", _WR_AT: env["_WR_AT"] ?? "", _WR_FAILS: env["_WR_FAILS"] ?? "",
    _WR_LOST: env["_WR_LOST"] ?? "", _WR_OWED: env["_WR_OWED"] ?? "", _WR_PASS_AT: env["_WR_PASS_AT"] ?? "", _WR_PASS_IV: env["_WR_PASS_IV"] ?? "",
    _WR_PASS_S: env["_WR_PASS_S"] ?? "", _WR_PID: env["_WR_PID"] ?? "", _WR_SAID: env["_WR_SAID"] ?? "", _WR_START: env["_WR_START"] ?? "",
    _WR_STATE: env["_WR_STATE"] ?? "", _WR_WAIT: env["_WR_WAIT"] ?? "", _WR_WHY: env["_WR_WHY"] ?? "", _WR_WOKE: env["_WR_WOKE"] ?? "",
    _patrol_join_awk: env["_patrol_join_awk"] ?? "", _patrol_scan_jq: env["_patrol_scan_jq"] ?? "",
    // payload/scripts/lib/plan-read.sh
    ALLOWANCE_BY: env["ALLOWANCE_BY"] ?? "", ALLOWANCE_N: env["ALLOWANCE_N"] ?? "", BUDGET_SOURCE: env["BUDGET_SOURCE"] ?? "",
    BUDGET_TEXT: env["BUDGET_TEXT"] ?? "", BUDGET_WAY_BACK: env["BUDGET_WAY_BACK"] ?? "", DESIGN_ASK: [], DESIGN_SUM: env["DESIGN_SUM"] ?? "",
    PLAN_ARCHITECTURE_PARTS: env["PLAN_ARCHITECTURE_PARTS"] ?? "", PLAN_ASK_ANSWERS: env["PLAN_ASK_ANSWERS"] ?? "",
    PLAN_ASK_PROMPT: env["PLAN_ASK_PROMPT"] ?? "", PLAN_BUDGETS: env["PLAN_BUDGETS"] ?? "", PLAN_DOC_ADR: [], PLAN_DOC_DESIGN: env["PLAN_DOC_DESIGN"] ?? "",
    PLAN_DOC_DROW: [], PLAN_DOC_EROW: [], PLAN_DOC_ERR: env["PLAN_DOC_ERR"] ?? "", PLAN_DOC_MROWS: env["PLAN_DOC_MROWS"] ?? "", PLAN_DOC_ND: [],
    PLAN_DOC_RIGOR: env["PLAN_DOC_RIGOR"] ?? "", PLAN_DOC_RISS: [], PLAN_DOC_RROW: [], PLAN_DOC_SAY: [], PLAN_DOC_WALK: env["PLAN_DOC_WALK"] ?? "",
    PLAN_DOC_WRITERS: env["PLAN_DOC_WRITERS"] ?? "", PLAN_EDIT_HOW: env["PLAN_EDIT_HOW"] ?? "", PLAN_GROWTH_CODE: env["PLAN_GROWTH_CODE"] ?? "",
    PLAN_GROWTH_FASTER: env["PLAN_GROWTH_FASTER"] ?? "", PLAN_GROWTH_TESTS: env["PLAN_GROWTH_TESTS"] ?? "", PLAN_GROWTH_WHY: env["PLAN_GROWTH_WHY"] ?? "",
    PLAN_READ_CRITERIA: env["PLAN_READ_CRITERIA"] ?? "", PLAN_READ_GONE_KEYS: env["PLAN_READ_GONE_KEYS"] ?? "",
    PLAN_READ_GONE_SECTIONS: env["PLAN_READ_GONE_SECTIONS"] ?? "", PLAN_READ_NINE: env["PLAN_READ_NINE"] ?? "",
    PLAN_READ_NO_SUCH: env["PLAN_READ_NO_SUCH"] ?? "", _PLAN_CELL_AWK: env["_PLAN_CELL_AWK"] ?? "", _PLAN_MINUTES_AWK: env["_PLAN_MINUTES_AWK"] ?? "",
    _PLAN_RAISE_AWK: env["_PLAN_RAISE_AWK"] ?? "", _PLAN_READ_CRITERIA_AWK: env["_PLAN_READ_CRITERIA_AWK"] ?? "",
    _PLAN_READ_DEC_AWK: env["_PLAN_READ_DEC_AWK"] ?? "", _PLAN_READ_DOC_AWK: env["_PLAN_READ_DOC_AWK"] ?? "", _PLAN_READ_EOL: env["_PLAN_READ_EOL"] ?? "",
    _PLAN_READ_FENCE: env["_PLAN_READ_FENCE"] ?? "", _PLAN_READ_HELD: env["_PLAN_READ_HELD"] ?? "", _PLAN_READ_HELD_HEAD: env["_PLAN_READ_HELD_HEAD"] ?? "",
    _PLAN_READ_HELD_LINES: env["_PLAN_READ_HELD_LINES"] ?? "", _PLAN_READ_NAMED: env["_PLAN_READ_NAMED"] ?? "",
    _PLAN_READ_RELEASE_AWK: env["_PLAN_READ_RELEASE_AWK"] ?? "", _PLAN_READ_SECTION: env["_PLAN_READ_SECTION"] ?? "",
    _PLAN_READ_TABLE: env["_PLAN_READ_TABLE"] ?? "", _PLAN_READ_TEST_AWK: env["_PLAN_READ_TEST_AWK"] ?? "",
    _PLAN_READ_WALK_AWK: env["_PLAN_READ_WALK_AWK"] ?? "",
    // payload/scripts/lib/plan.sh
    PLAN_CUT_HEAD: env["PLAN_CUT_HEAD"] ?? "", PLAN_CUT_REST: env["PLAN_CUT_REST"] ?? "", PLAN_GOAL_RECORD: env["PLAN_GOAL_RECORD"] ?? "",
    _PLAN_AC_REQ_AWK: env["_PLAN_AC_REQ_AWK"] ?? "", _PLAN_GOAL_MEASURE_AWK: env["_PLAN_GOAL_MEASURE_AWK"] ?? "",
    _PLAN_GOAL_NUMBER_AWK: env["_PLAN_GOAL_NUMBER_AWK"] ?? "",
    // payload/scripts/lib/proof.sh
    PROOF_ANSWERED: env["PROOF_ANSWERED"] ?? "", PROOF_CALLS: env["PROOF_CALLS"] ?? "", PROOF_CHECK_ANSWERS: env["PROOF_CHECK_ANSWERS"] ?? "",
    PROOF_CODE_QUESTIONS: env["PROOF_CODE_QUESTIONS"] ?? "", PROOF_CUT_FORMS: env["PROOF_CUT_FORMS"] ?? "", PROOF_DEALING: env["PROOF_DEALING"] ?? "",
    PROOF_DERIVED: env["PROOF_DERIVED"] ?? "", PROOF_KINDS: env["PROOF_KINDS"] ?? "", PROOF_PRIORITY: env["PROOF_PRIORITY"] ?? "",
    PROOF_QUESTIONS: env["PROOF_QUESTIONS"] ?? "", PROOF_REACHES: env["PROOF_REACHES"] ?? "", PROOF_READER_ROLES: env["PROOF_READER_ROLES"] ?? "",
    PROOF_RESULTS: env["PROOF_RESULTS"] ?? "", PROOF_ROOM_WORDS: env["PROOF_ROOM_WORDS"] ?? "", PROOF_SCOPES: env["PROOF_SCOPES"] ?? "",
    PROOF_SEVERITIES: env["PROOF_SEVERITIES"] ?? "", PROOF_STOOD: env["PROOF_STOOD"] ?? "", _FACTS_OWN: env["_FACTS_OWN"] ?? "", _FS_HELD: env["_FS_HELD"] ?? "",
    _FS_HELD_KEY: env["_FS_HELD_KEY"] ?? "", _FS_KEY: env["_FS_KEY"] ?? "", _PROOF_AT: env["_PROOF_AT"] ?? "",
    _PROOF_DERIVE_FILE: env["_PROOF_DERIVE_FILE"] ?? "", _PROOF_DERIVE_GOT: env["_PROOF_DERIVE_GOT"] ?? "", _PROOF_DERIVE_KEY: env["_PROOF_DERIVE_KEY"] ?? "",
    _PROOF_DERIVE_LIBS: env["_PROOF_DERIVE_LIBS"] ?? "", _PROOF_DERIVE_LIBSUM: env["_PROOF_DERIVE_LIBSUM"] ?? "", _PROOF_DRY: env["_PROOF_DRY"] ?? "",
    _PROOF_DRY_BAD: env["_PROOF_DRY_BAD"] ?? "", _PROOF_DRY_SID: env["_PROOF_DRY_SID"] ?? "", _PROOF_FACTS: env["_PROOF_FACTS"] ?? "",
    _PROOF_FACTS_FILE: env["_PROOF_FACTS_FILE"] ?? "", _PROOF_FACTS_IN: env["_PROOF_FACTS_IN"] ?? "", _PROOF_FACTS_KEY: env["_PROOF_FACTS_KEY"] ?? "",
    _PROOF_FACTS_LIBS: env["_PROOF_FACTS_LIBS"] ?? "", _PROOF_FACTS_LIBSUM: env["_PROOF_FACTS_LIBSUM"] ?? "", _PROOF_FACTS_LOG: env["_PROOF_FACTS_LOG"] ?? "",
    _PROOF_FACTS_TEXT: env["_PROOF_FACTS_TEXT"] ?? "", _PROOF_FINDINGS: env["_PROOF_FINDINGS"] ?? "", _PROOF_FINDINGS_AT: env["_PROOF_FINDINGS_AT"] ?? "",
    _PROOF_FIXED_IDS: env["_PROOF_FIXED_IDS"] ?? "", _PROOF_FRESH: "", _PROOF_GOT: env["_PROOF_GOT"] ?? "", _PROOF_HELD_DIR: env["_PROOF_HELD_DIR"] ?? "",
    _PROOF_HELD_FACTS: env["_PROOF_HELD_FACTS"] ?? "", _PROOF_HELD_FACTS_FILE: env["_PROOF_HELD_FACTS_FILE"] ?? "",
    _PROOF_HELD_FINDINGS: env["_PROOF_HELD_FINDINGS"] ?? "", _PROOF_HELD_FOLD: env["_PROOF_HELD_FOLD"] ?? "", _PROOF_HELD_ID: env["_PROOF_HELD_ID"] ?? "",
    _PROOF_HELD_PLAN: env["_PROOF_HELD_PLAN"] ?? "", _PROOF_HELD_REVIEWS: env["_PROOF_HELD_REVIEWS"] ?? "", _PROOF_HELD_SEEN: env["_PROOF_HELD_SEEN"] ?? "",
    _PROOF_HIT: env["_PROOF_HIT"] ?? "", _PROOF_IDENT: env["_PROOF_IDENT"] ?? "", _PROOF_INDEX: env["_PROOF_INDEX"] ?? "", _PROOF_ITEM: env["_PROOF_ITEM"] ?? "",
    _PROOF_IX: env["_PROOF_IX"] ?? "", _PROOF_LOG: env["_PROOF_LOG"] ?? "", _PROOF_NEWER: env["_PROOF_NEWER"] ?? "", _PROOF_NOSPAN: env["_PROOF_NOSPAN"] ?? "",
    _PROOF_OUT_FILE: env["_PROOF_OUT_FILE"] ?? "", _PROOF_OUT_KEY: env["_PROOF_OUT_KEY"] ?? "", _PROOF_P: env["_PROOF_P"] ?? "",
    _PROOF_PENDING: env["_PROOF_PENDING"] ?? "", _PROOF_PLACE: env["_PROOF_PLACE"] ?? "", _PROOF_PLACE_MEMO: env["_PROOF_PLACE_MEMO"] ?? "",
    _PROOF_PLACE_MEMO_KEY: env["_PROOF_PLACE_MEMO_KEY"] ?? "", _PROOF_PLACE_ORDER: env["_PROOF_PLACE_ORDER"] ?? "",
    _PROOF_PLACE_SESSIONS: env["_PROOF_PLACE_SESSIONS"] ?? "", _PROOF_RATING: env["_PROOF_RATING"] ?? "", _PROOF_RECS: [],
    _PROOF_RESTATED: env["_PROOF_RESTATED"] ?? "", _PROOF_RESTATED_OF: env["_PROOF_RESTATED_OF"] ?? "", _PROOF_RESULT: env["_PROOF_RESULT"] ?? "",
    _PROOF_REVIEWS: env["_PROOF_REVIEWS"] ?? "", _PROOF_REVIEWS_AT: env["_PROOF_REVIEWS_AT"] ?? "", _PROOF_RF_IX: env["_PROOF_RF_IX"] ?? "",
    _PROOF_TAKE_AWK: env["_PROOF_TAKE_AWK"] ?? "", _PROOF_TEST_ID_AWK: env["_PROOF_TEST_ID_AWK"] ?? "", _PROOF_TEXT_IX: env["_PROOF_TEXT_IX"] ?? "",
    _PROOF_TREE_KEY: env["_PROOF_TREE_KEY"] ?? "", _PROOF_WALK: env["_PROOF_WALK"] ?? "", _PROOF_WALK_HEADS: env["_PROOF_WALK_HEADS"] ?? "",
    _READER_FILE: env["_READER_FILE"] ?? "", a: env["a"] ?? "", cq: env["cq"] ?? "", g: env["g"] ?? "", k: env["k"] ?? "", n: env["n"] ?? "", s: env["s"] ?? "",
    // payload/scripts/lib/reader.sh
    READER_FOLD: env["READER_FOLD"] ?? "", READER_FOLD_HOT: env["READER_FOLD_HOT"] ?? "", READER_FOLD_SRC: env["READER_FOLD_SRC"] ?? "",
    READER_HELD_FILE: env["READER_HELD_FILE"] ?? "", READER_HELD_KEY: env["READER_HELD_KEY"] ?? "", READER_HOLD_IDS: env["READER_HOLD_IDS"] ?? "",
    READER_IDENTITY: env["READER_IDENTITY"] ?? "", READER_LATE: env["READER_LATE"] ?? "", READER_QUESTIONS: env["READER_QUESTIONS"] ?? "",
    READER_SLUG: env["READER_SLUG"] ?? "", READER_STEP: env["READER_STEP"] ?? "", READER_STEP_FIELDS: env["READER_STEP_FIELDS"] ?? "",
    _READER_ASK_AWK: env["_READER_ASK_AWK"] ?? "", _READER_AT_FILE: env["_READER_AT_FILE"] ?? "", _READER_AWK: env["_READER_AWK"] ?? "",
    _READER_BRANCHES: env["_READER_BRANCHES"] ?? "", _READER_CONFIG: env["_READER_CONFIG"] ?? "", _READER_DROP_AWK: env["_READER_DROP_AWK"] ?? "",
    _READER_FACTS_AWK: env["_READER_FACTS_AWK"] ?? "", _READER_FILL_AWK: env["_READER_FILL_AWK"] ?? "", _READER_HOT_GONE: env["_READER_HOT_GONE"] ?? "",
    _READER_HOT_IX: env["_READER_HOT_IX"] ?? "", _READER_HOT_KEYS: env["_READER_HOT_KEYS"] ?? "", _READER_HOT_STEP: env["_READER_HOT_STEP"] ?? "",
    _READER_KEY_AWK: env["_READER_KEY_AWK"] ?? "", _READER_KIND_AWK: env["_READER_KIND_AWK"] ?? "", _READER_LIB_DIR: env["_READER_LIB_DIR"] ?? "",
    _READER_MF_AWK: env["_READER_MF_AWK"] ?? "", _READER_ROW_AWK: env["_READER_ROW_AWK"] ?? "", _READER_STATE_AWK: env["_READER_STATE_AWK"] ?? "",
    _READER_STATUS_AWK: env["_READER_STATUS_AWK"] ?? "", _READER_VERDICT_AWK: env["_READER_VERDICT_AWK"] ?? "",
    _READER_WHOLE_AWK: env["_READER_WHOLE_AWK"] ?? "", _READER_WHOLE_EV: env["_READER_WHOLE_EV"] ?? "", _READER_WHOLE_PROOF: env["_READER_WHOLE_PROOF"] ?? "",
    _rc_facts: env["_rc_facts"] ?? "", _rc_heads: env["_rc_heads"] ?? "", _rc_suite: env["_rc_suite"] ?? "", _rc_test: env["_rc_test"] ?? "",
    // payload/scripts/lib/refuse.sh
    BIONIC_ORDINARY_TABLE: env["BIONIC_ORDINARY_TABLE"] ?? "", BIONIC_REFUSE_DETAIL_LINES: 0, BIONIC_REFUSE_DUTY_LINE: env["BIONIC_REFUSE_DUTY_LINE"] ?? "",
    BIONIC_REFUSE_FIX_COLS: 0, BIONIC_REFUSE_FIX_WORDS: 0, BIONIC_REFUSE_TABLE: env["BIONIC_REFUSE_TABLE"] ?? "",
    // payload/scripts/lib/release-early.sh
    CF_ERR: env["CF_ERR"] ?? "", CF_HEAD: env["CF_HEAD"] ?? "", CF_HEAD8: env["CF_HEAD8"] ?? "", CF_PLAN: env["CF_PLAN"] ?? "", CF_POKER: env["CF_POKER"] ?? "",
    CF_ROOT: env["CF_ROOT"] ?? "", CF_SETTLE: env["CF_SETTLE"] ?? "", CF_SID: env["CF_SID"] ?? "", CF_WORK: env["CF_WORK"] ?? "",
    RELEASE_EARLY_LINE: env["RELEASE_EARLY_LINE"] ?? "", RE_WHY: env["RE_WHY"] ?? "",
    // payload/scripts/lib/resources.sh
    BAND_FREE_CRITICAL_PCT: 0, BAND_FREE_EMERGENCY_PCT: 0, BAND_FREE_WARNING_PCT: 0, BAND_SWAP_CRITICAL_PCT: 0, BAND_SWAP_WARNING_PCT: 0,
    CORES_PER_SUITE: env["CORES_PER_SUITE"] ?? "", DISK_PER_TREE_GB: env["DISK_PER_TREE_GB"] ?? "", HOLD_LOAD_FACTOR: env["HOLD_LOAD_FACTOR"] ?? "",
    MEM_PER_SUITE_GB: env["MEM_PER_SUITE_GB"] ?? "", MEM_RESERVE_GB: 0, PRESSURE_RING_MAX_LINES: 0, PRESSURE_WINDOW_S: 0, TEST_JOBS_MAX: 0, TEST_JOBS_MIN: 0,
    WORKTREES_MAX: 0, WORKTREES_MIN: 0, WRITERS_EXTRA: 0, WRITERS_MAX: 0, WRITERS_MIN: 0, _RES_CPU_MIN_S: 0,
    // payload/scripts/lib/root.sh
    BIONIC_GIT_ALSO: env["BIONIC_GIT_ALSO"] ?? "", BIONIC_GIT_COMMON: env["BIONIC_GIT_COMMON"] ?? "", BIONIC_ID: env["BIONIC_ID"] ?? "",
    BIONIC_LEASE_MAIN: env["BIONIC_LEASE_MAIN"] ?? "", BIONIC_LEASE_TOP: env["BIONIC_LEASE_TOP"] ?? "", BIONIC_NEW: env["BIONIC_NEW"] ?? "",
    PATH_NORMAL: env["PATH_NORMAL"] ?? "", _BIONIC_GIT_HELD: env["_BIONIC_GIT_HELD"] ?? "", _BIONIC_ID_N: env["_BIONIC_ID_N"] ?? "",
    _BIONIC_ROOT_ANSWER: env["_BIONIC_ROOT_ANSWER"] ?? "", _BIONIC_ROOT_GIT: env["_BIONIC_ROOT_GIT"] ?? "",
    _BIONIC_ROOT_REPORT: env["_BIONIC_ROOT_REPORT"] ?? "", _BIONIC_ROOT_START: env["_BIONIC_ROOT_START"] ?? "",
    // payload/scripts/lib/roots.sh
    CONFIG_VALUE: env["CONFIG_VALUE"] ?? "", SCRATCH_HOME: env["SCRATCH_HOME"] ?? "", SCRATCH_SESSION: env["SCRATCH_SESSION"] ?? "",
    _ROOTS_PAYLOAD_DIR: env["_ROOTS_PAYLOAD_DIR"] ?? "",
    // payload/scripts/lib/roster.sh
    HELD_ANSWER: env["HELD_ANSWER"] ?? "", HELD_BUILT: env["HELD_BUILT"] ?? "", HELD_COST: env["HELD_COST"] ?? "", HELD_ID: env["HELD_ID"] ?? "",
    HELD_KEPT: env["HELD_KEPT"] ?? "", HELD_REASON: env["HELD_REASON"] ?? "", HELD_SEARCHED: env["HELD_SEARCHED"] ?? "", HELD_SECS: env["HELD_SECS"] ?? "",
    ROLE_READONLY_SET: env["ROLE_READONLY_SET"] ?? "", ROSTER_LIST_FIELDS: env["ROSTER_LIST_FIELDS"] ?? "",
    ROSTER_SCHEMA_VERSION: env["ROSTER_SCHEMA_VERSION"] ?? "", RULING_TEXT_MAX: 0, RULING_US: env["RULING_US"] ?? "", RUN_LOG: env["RUN_LOG"] ?? "",
    STATE_DIR: env["STATE_DIR"] ?? "", _ROSTER_CALL_AWK: env["_ROSTER_CALL_AWK"] ?? "", _ROSTER_OPEN_AWK: env["_ROSTER_OPEN_AWK"] ?? "",
    _ROSTER_RUN_KEYS: env["_ROSTER_RUN_KEYS"] ?? "", _RULING_LIB_DIR: env["_RULING_LIB_DIR"] ?? "", _RULING_PLAN: env["_RULING_PLAN"] ?? "",
    _RULING_ROW: env["_RULING_ROW"] ?? "",
    // payload/scripts/lib/run.sh
    FIX_POLICY_DEFAULT: env["FIX_POLICY_DEFAULT"] ?? "", FIX_POLICY_VOCAB: env["FIX_POLICY_VOCAB"] ?? "", PLAN_REGRESSION_BATCH: 0,
    PLAN_REGRESSION_WORDS: env["PLAN_REGRESSION_WORDS"] ?? "", REVIEW_CADENCE_DEFAULT: env["REVIEW_CADENCE_DEFAULT"] ?? "",
    // payload/scripts/lib/scale.sh
    SCALE_COLUMNS: env["SCALE_COLUMNS"] ?? "", SCALE_ROWS: env["SCALE_ROWS"] ?? "", SCALE_TABLE: env["SCALE_TABLE"] ?? "",
    SCALE_TEST_TIERS: env["SCALE_TEST_TIERS"] ?? "",
    // payload/scripts/lib/seal.sh
    SEAL_HOME_NAME: env["SEAL_HOME_NAME"] ?? "", _SB_COMMON: env["_SB_COMMON"] ?? "", _SB_FILE: env["_SB_FILE"] ?? "", _SB_ROOT: env["_SB_ROOT"] ?? "",
    _SB_STATE: env["_SB_STATE"] ?? "", _SB_SUM: env["_SB_SUM"] ?? "", _SEAL_FILE: env["_SEAL_FILE"] ?? "", _SEAL_HOME: env["_SEAL_HOME"] ?? "",
    // payload/scripts/lib/slots.sh
    SLOTS_ORPHAN_MIN: 0, SLOTS_TAKING_SEC: 0, _SLOTS_PID: env["_SLOTS_PID"] ?? "", _SLOTS_SINCE: env["_SLOTS_SINCE"] ?? "",
    _SLOTS_SINCE_PID: env["_SLOTS_SINCE_PID"] ?? "",
    // payload/scripts/lib/stop.sh
    AGENT_ID: env["AGENT_ID"] ?? "", AGENT_NAME: env["AGENT_NAME"] ?? "", AID: env["AID"] ?? "", BASE: env["BASE"] ?? "", LINE: env["LINE"] ?? "",
    OBSERVE_CLAIMS_ARG: env["OBSERVE_CLAIMS_ARG"] ?? "", OBSERVE_DOCS_ROOT: env["OBSERVE_DOCS_ROOT"] ?? "",
    OBSERVE_PROGRESS_ARG: env["OBSERVE_PROGRESS_ARG"] ?? "", OBSERVE_ROOT: env["OBSERVE_ROOT"] ?? "", OBSERVE_SESSION: env["OBSERVE_SESSION"] ?? "",
    OBSERVE_TRANSCRIPT: env["OBSERVE_TRANSCRIPT"] ?? "", ORDERS_FILE: env["ORDERS_FILE"] ?? "", ORDER_BY: env["ORDER_BY"] ?? "",
    ORDER_LINE: env["ORDER_LINE"] ?? "", RAW: env["RAW"] ?? "", ROSTER_FILE: env["ROSTER_FILE"] ?? "", ROSTER_UNREADABLE: env["ROSTER_UNREADABLE"] ?? "",
    ROSTER_VERSION: env["ROSTER_VERSION"] ?? "", ROW_BY_ID: env["ROW_BY_ID"] ?? "", ROW_BY_NAME: env["ROW_BY_NAME"] ?? "", ROW_WITH_ID: env["ROW_WITH_ID"] ?? "",
    SCAN_WINDOW_LINES: 0, SG_DETAIL: env["SG_DETAIL"] ?? "", SG_FACT: env["SG_FACT"] ?? "", SG_FIX: env["SG_FIX"] ?? "", SG_HOOK_DIR: env["SG_HOOK_DIR"] ?? "",
    SG_ORDER_HONOURED: env["SG_ORDER_HONOURED"] ?? "", SG_ORDER_SCHEMA: env["SG_ORDER_SCHEMA"] ?? "", SG_ORDER_TTL_S: 0,
    SG_UNROSTERED_SCHEMA: env["SG_UNROSTERED_SCHEMA"] ?? "", STOP_AGENT_ID: env["STOP_AGENT_ID"] ?? "", SWEEPER: env["SWEEPER"] ?? "",
    SWEPT_SCHEMA: env["SWEPT_SCHEMA"] ?? "", TRANSCRIPT: env["TRANSCRIPT"] ?? "", TURN_END_SCHEMA: env["TURN_END_SCHEMA"] ?? "",
    UNROSTERED_WHY: env["UNROSTERED_WHY"] ?? "", VERDICT_RC: env["VERDICT_RC"] ?? "", V_ACKED: env["V_ACKED"] ?? "", V_DETAIL: env["V_DETAIL"] ?? "",
    V_STATE: env["V_STATE"] ?? "", V_TAKEN: "", _LG_ROW_BASE: env["_LG_ROW_BASE"] ?? "", _LG_ROW_ID: env["_LG_ROW_ID"] ?? "", _STOP_FACTS_DONE: "",
    _STOP_HOOK_DIR_ABS: env["_STOP_HOOK_DIR_ABS"] ?? "", _STOP_HOOK_DIR_RAW: env["_STOP_HOOK_DIR_RAW"] ?? "", _ST_ACKS: env["_ST_ACKS"] ?? "",
    _ST_CEILING: env["_ST_CEILING"] ?? "", _ST_CURRENT: env["_ST_CURRENT"] ?? "", _ST_DONE: "", _ST_FREE: env["_ST_FREE"] ?? "", _ST_GAP: env["_ST_GAP"] ?? "",
    _ST_LAUNCHED: env["_ST_LAUNCHED"] ?? "", _ST_LIVE: "", _ST_MISSED: env["_ST_MISSED"] ?? "", _ST_NAMED: env["_ST_NAMED"] ?? "",
    _ST_OPEN: env["_ST_OPEN"] ?? "", _ST_ORDERS: env["_ST_ORDERS"] ?? "", _ST_PLAN: env["_ST_PLAN"] ?? "", _ST_PREV_END: env["_ST_PREV_END"] ?? "", _ST_RC: "",
    _ST_READY: env["_ST_READY"] ?? "", _ST_ROSTER: env["_ST_ROSTER"] ?? "", _ST_STATE: env["_ST_STATE"] ?? "", _ST_STOPS: env["_ST_STOPS"] ?? "",
    _ST_STREAM: env["_ST_STREAM"] ?? "", _ST_TURN: env["_ST_TURN"] ?? "", _ST_WIDTH: env["_ST_WIDTH"] ?? "",
    // payload/scripts/lib/suite.sh
    BIONIC_JOB_PID: env["BIONIC_JOB_PID"] ?? "", BIONIC_SUITE_NAME_AWK: env["BIONIC_SUITE_NAME_AWK"] ?? "", BIONIC_SUITE_PID: env["BIONIC_SUITE_PID"] ?? "",
    BIONIC_SUITE_SCRUB: env["BIONIC_SUITE_SCRUB"] ?? "", _BIONIC_SUITE_ADMIT: env["_BIONIC_SUITE_ADMIT"] ?? "", _BIONIC_SUITE_SHIFT: "",
    // payload/scripts/lib/time.sh
    _TIME_ISO_AWK: env["_TIME_ISO_AWK"] ?? "",
    // payload/scripts/lib/units.sh
    REGISTRY_FILES: env["REGISTRY_FILES"] ?? "", UNITS_DIAG: env["UNITS_DIAG"] ?? "", UNITS_DIAG_AT: env["UNITS_DIAG_AT"] ?? "",
    UNITS_DIAG_BEFORE: env["UNITS_DIAG_BEFORE"] ?? "", UNITS_DIAG_Q: env["UNITS_DIAG_Q"] ?? "", UNITS_DIAG_REC: env["UNITS_DIAG_REC"] ?? "",
    UNITS_FULL: env["UNITS_FULL"] ?? "", UNITS_FULL_CAP: env["UNITS_FULL_CAP"] ?? "", UNITS_FULL_NEW: env["UNITS_FULL_NEW"] ?? "",
    UNITS_FULL_Q: env["UNITS_FULL_Q"] ?? "", UNITS_FULL_READS: 0, UNITS_KEPT: env["UNITS_KEPT"] ?? "", UNITS_KINDS: env["UNITS_KINDS"] ?? "",
    UNITS_LOOP: env["UNITS_LOOP"] ?? "", UNITS_LOOP_CAP: env["UNITS_LOOP_CAP"] ?? "", UNITS_LOOP_FULL: env["UNITS_LOOP_FULL"] ?? "",
    UNITS_LOOP_N: env["UNITS_LOOP_N"] ?? "", UNITS_LOOP_PASSES: 0, UNITS_LOOP_WAIVED: env["UNITS_LOOP_WAIVED"] ?? "",
    UNITS_PROVEN_ST: env["UNITS_PROVEN_ST"] ?? "", UNITS_READER: env["UNITS_READER"] ?? "", UNITS_READER_SAID: env["UNITS_READER_SAID"] ?? "",
    UNITS_REUSE_FORMS: env["UNITS_REUSE_FORMS"] ?? "", _UNITS_DIR: env["_UNITS_DIR"] ?? "", _UNITS_EVIDENCE: env["_UNITS_EVIDENCE"] ?? "",
    _UNITS_FACTS: env["_UNITS_FACTS"] ?? "", _UNITS_FACTS_FILE: env["_UNITS_FACTS_FILE"] ?? "", _UNITS_FACTS_KEY: env["_UNITS_FACTS_KEY"] ?? "",
    _UNITS_FACTS_PLAN: env["_UNITS_FACTS_PLAN"] ?? "", _UNITS_HELD_OUT: env["_UNITS_HELD_OUT"] ?? "", _UNITS_HELD_RC: env["_UNITS_HELD_RC"] ?? "",
    _UNITS_HELD_SUM: env["_UNITS_HELD_SUM"] ?? "", _UNITS_HOLD_FILE: env["_UNITS_HOLD_FILE"] ?? "", _UNITS_HOLD_KEY: env["_UNITS_HOLD_KEY"] ?? "",
    _UNITS_MEMO_LIVE: env["_UNITS_MEMO_LIVE"] ?? "", _UNITS_MEMO_LIVE_RC: env["_UNITS_MEMO_LIVE_RC"] ?? "", _UNITS_MEMO_OUT: env["_UNITS_MEMO_OUT"] ?? "",
    _UNITS_MEMO_PLAN: env["_UNITS_MEMO_PLAN"] ?? "", _UNITS_MEMO_PROOFS: env["_UNITS_MEMO_PROOFS"] ?? "",
    _UNITS_MEMO_PROOFS_RC: env["_UNITS_MEMO_PROOFS_RC"] ?? "", _UNITS_MEMO_RC: env["_UNITS_MEMO_RC"] ?? "", _UNITS_MEMO_ROWS: env["_UNITS_MEMO_ROWS"] ?? "",
    _UNITS_ONCE: env["_UNITS_ONCE"] ?? "", _UNITS_PLACE: env["_UNITS_PLACE"] ?? "", _UNITS_PROSE: env["_UNITS_PROSE"] ?? "",
    _UNITS_QUESTION: env["_UNITS_QUESTION"] ?? "", _UNITS_READS_NORM: env["_UNITS_READS_NORM"] ?? "", _UNITS_REVIEW_AWK: env["_UNITS_REVIEW_AWK"] ?? "",
    _UNITS_ROWKEY: env["_UNITS_ROWKEY"] ?? "",
    // payload/scripts/lib/walls.sh
    ACTOR: env["ACTOR"] ?? "", ACTS_CWD: env["ACTS_CWD"] ?? "", BIONIC_DEBTS_OPEN: env["BIONIC_DEBTS_OPEN"] ?? "",
    BIONIC_DEBTS_ORIGIN: env["BIONIC_DEBTS_ORIGIN"] ?? "", BIONIC_DEBTS_PLAN: env["BIONIC_DEBTS_PLAN"] ?? "",
    BIONIC_FINDING_CHANNEL: env["BIONIC_FINDING_CHANNEL"] ?? "", BIONIC_FINDING_SUBJECT: env["BIONIC_FINDING_SUBJECT"] ?? "",
    BIONIC_MEM_PROJECTS: env["BIONIC_MEM_PROJECTS"] ?? "", BIONIC_READINGS: env["BIONIC_READINGS"] ?? "",
    BIONIC_RULINGS_UNREAD: env["BIONIC_RULINGS_UNREAD"] ?? "", BIONIC_RULINGS_WRITER: env["BIONIC_RULINGS_WRITER"] ?? "",
    BIONIC_WALL_ASKS: env["BIONIC_WALL_ASKS"] ?? "", BIONIC_WALL_OWED: env["BIONIC_WALL_OWED"] ?? "", BIONIC_WRITE_TARGETS: env["BIONIC_WRITE_TARGETS"] ?? "",
    CLASS: env["CLASS"] ?? "", CMD: env["CMD"] ?? "", COMMAND: env["COMMAND"] ?? "", CURRENT: env["CURRENT"] ?? "", DEPLOY_TARGET: env["DEPLOY_TARGET"] ?? "",
    DOCS_ROOT: env["DOCS_ROOT"] ?? "", EG_VERDICT: env["EG_VERDICT"] ?? "", EVENT: env["EVENT"] ?? "", FLAT: env["FLAT"] ?? "", INTEGRATE_STEP: "",
    INTENT: env["INTENT"] ?? "", MATRIX_CELLS: env["MATRIX_CELLS"] ?? "", MATRIX_OWING: env["MATRIX_OWING"] ?? "", MATRIX_OWING_OF: env["MATRIX_OWING_OF"] ?? "",
    MATRIX_TASKS: env["MATRIX_TASKS"] ?? "", MATRIX_TASKS_OF: env["MATRIX_TASKS_OF"] ?? "", MATRIX_UROWS: env["MATRIX_UROWS"] ?? "",
    MATRIX_UROWS_OF: env["MATRIX_UROWS_OF"] ?? "", MATRIX_UROWS_RC: "", MULTI_AGENT: env["MULTI_AGENT"] ?? "", PLAN: env["PLAN"] ?? "",
    RIGOR: env["RIGOR"] ?? "", ROLE: env["ROLE"] ?? "", SCALE: env["SCALE"] ?? "", SDLC_VERSION: env["SDLC_VERSION"] ?? "",
    USE_WORKTREE: env["USE_WORKTREE"] ?? "", WALL_BOOKED_ARGV: [], WALL_SHORT_KILL_AFTER: env["WALL_SHORT_KILL_AFTER"] ?? "",
    _BSG_AGENT: env["_BSG_AGENT"] ?? "", _BSG_AM_OWN: env["_BSG_AM_OWN"] ?? "", _BSG_AM_TARGET: env["_BSG_AM_TARGET"] ?? "",
    _BSG_AM_UPD: env["_BSG_AM_UPD"] ?? "", _BSG_CLASS_ARGS: [], _BSG_COMMIT_VERBS: env["_BSG_COMMIT_VERBS"] ?? "", _BSG_CWD: env["_BSG_CWD"] ?? "",
    _BSG_DL_OWN: env["_BSG_DL_OWN"] ?? "", _BSG_DL_TARGET: env["_BSG_DL_TARGET"] ?? "", _BSG_JUR_WHY: env["_BSG_JUR_WHY"] ?? "",
    _BSG_MARK: env["_BSG_MARK"] ?? "", _BSG_NAME_MAX: 0, _BSG_ROW: env["_BSG_ROW"] ?? "", _BSG_ROW_NAME: env["_BSG_ROW_NAME"] ?? "",
    _BSG_RP_KIND: env["_BSG_RP_KIND"] ?? "", _BSG_RUNNER: 0, _BSG_RUNS: "", _BSG_SCRIPT: env["_BSG_SCRIPT"] ?? "", _BSG_STAMP_DIR: env["_BSG_STAMP_DIR"] ?? "",
    _BSG_SUITES: env["_BSG_SUITES"] ?? "", _BSG_TARGETS: env["_BSG_TARGETS"] ?? "", _BSG_UNPLACED: 0, _BSG_WRAP_TEXT: env["_BSG_WRAP_TEXT"] ?? "",
    _BSG_WRAP_WHY: env["_BSG_WRAP_WHY"] ?? "", _DOOR_HERE: env["_DOOR_HERE"] ?? "", _EG_COMMITS: env["_EG_COMMITS"] ?? "",
    _EG_COMMIT_NC: env["_EG_COMMIT_NC"] ?? "", _EG_CWD: env["_EG_CWD"] ?? "", _EG_CWD_SRC: env["_EG_CWD_SRC"] ?? "",
    _EG_DECLARED_CURRENT: env["_EG_DECLARED_CURRENT"] ?? "", _EG_FOLD: env["_EG_FOLD"] ?? "", _EG_GC: env["_EG_GC"] ?? "", _EG_GITWT: env["_EG_GITWT"] ?? "",
    _EG_GITWT_FOREIGN: env["_EG_GITWT_FOREIGN"] ?? "", _EG_GO_WHY: env["_EG_GO_WHY"] ?? "", _EG_HEADER: env["_EG_HEADER"] ?? "",
    _EG_JUR_HELD: env["_EG_JUR_HELD"] ?? "", _EG_JUR_TOP: env["_EG_JUR_TOP"] ?? "", _EG_JUR_UNPLACED: env["_EG_JUR_UNPLACED"] ?? "", _EG_MARKED: "",
    _EG_MATRIX_RC: env["_EG_MATRIX_RC"] ?? "", _EG_MOVING: env["_EG_MOVING"] ?? "", _EG_NC: env["_EG_NC"] ?? "", _EG_OWED: env["_EG_OWED"] ?? "",
    _EG_PLACED_WHY: env["_EG_PLACED_WHY"] ?? "", _EG_REPO: env["_EG_REPO"] ?? "", _EG_RID: env["_EG_RID"] ?? "", _EG_ROW: env["_EG_ROW"] ?? "",
    _EG_ROW_DUP: env["_EG_ROW_DUP"] ?? "", _EG_RSTATUS: env["_EG_RSTATUS"] ?? "", _EG_V15: "", _FO_SHORT_CAN: "", _FO_SHORT_FLOOR_MS: "",
    _FO_SHORT_MS: env["_FO_SHORT_MS"] ?? "", _FO_SHORT_WHY: env["_FO_SHORT_WHY"] ?? "", _MATRIX_UROWS: env["_MATRIX_UROWS"] ?? "",
    _MO_OPEN: env["_MO_OPEN"] ?? "", _MO_STEP: env["_MO_STEP"] ?? "", _WALL_CHAIN_CLASS: env["_WALL_CHAIN_CLASS"] ?? "",
    _WALL_CHAIN_COUNT: env["_WALL_CHAIN_COUNT"] ?? "", _WALL_CLASS: env["_WALL_CLASS"] ?? "", _WALL_CLASS_LINES: env["_WALL_CLASS_LINES"] ?? "",
    _WALL_CLASS_READ: 0, _WALL_CLASS_TEXT: env["_WALL_CLASS_TEXT"] ?? "", _WALL_EXPANDED: env["_WALL_EXPANDED"] ?? "",
    _WALL_EXPAND_KEY: env["_WALL_EXPAND_KEY"] ?? "", _WALL_EXPAND_SET: 0, _WALL_FLAT: env["_WALL_FLAT"] ?? "", _WALL_HEAD: env["_WALL_HEAD"] ?? "",
    _WALL_HSHELL: env["_WALL_HSHELL"] ?? "", _WALL_OUT_COMMIT: env["_WALL_OUT_COMMIT"] ?? "", _WALL_POKER_ARGS: env["_WALL_POKER_ARGS"] ?? "",
    _WALL_POKER_CALL: env["_WALL_POKER_CALL"] ?? "", _WALL_POKER_SHOWN: env["_WALL_POKER_SHOWN"] ?? "", _WALL_POKER_VERB: env["_WALL_POKER_VERB"] ?? "",
    _WALL_SAFE_FLAT: env["_WALL_SAFE_FLAT"] ?? "", _WALL_SCREEN_KEY: env["_WALL_SCREEN_KEY"] ?? "", _WALL_SCREEN_SET: 0,
    _WALL_SCREEN_T2: env["_WALL_SCREEN_T2"] ?? "", _WALL_STRIPPED: env["_WALL_STRIPPED"] ?? "", _WALL_WORD: env["_WALL_WORD"] ?? "",
    _WG_COLLECT: env["_WG_COLLECT"] ?? "", _WG_OUTSIDE: env["_WG_OUTSIDE"] ?? "", _bionic_wall_sourced: env["_bionic_wall_sourced"] ?? "",
    _bsg_roster: env["_bsg_roster"] ?? "", _eg_detail: env["_eg_detail"] ?? "", _eg_dotgit_re: env["_eg_dotgit_re"] ?? "", _eg_f: env["_eg_f"] ?? "",
    f: env["f"] ?? "",
    // payload/scripts/lib/width.sh
    BIONIC_CH: env["BIONIC_CH"] ?? "", BIONIC_COLS: env["BIONIC_COLS"] ?? "", BIONIC_HEAD: env["BIONIC_HEAD"] ?? "", BIONIC_LINE_WIDTH: 0,
    BIONIC_REST: env["BIONIC_REST"] ?? "", BIONIC_TAIL: env["BIONIC_TAIL"] ?? "",
    // payload/scripts/lib/worktree.sh
    RB_BASE: env["RB_BASE"] ?? "", RB_BS: env["RB_BS"] ?? "", RB_FROM: env["RB_FROM"] ?? "", RB_IB: env["RB_IB"] ?? "", RB_RELEASE: env["RB_RELEASE"] ?? "",
    RB_WORD: env["RB_WORD"] ?? "", TREE_RECORD_SCHEMA: env["TREE_RECORD_SCHEMA"] ?? "", WORKSPACE_SCHEMA: env["WORKSPACE_SCHEMA"] ?? "",
    WT_CHECK_BEFORE: env["WT_CHECK_BEFORE"] ?? "", WT_CHECK_CMD: env["WT_CHECK_CMD"] ?? "", WT_CHECK_DIR: env["WT_CHECK_DIR"] ?? "",
    WT_CHECK_FROM: env["WT_CHECK_FROM"] ?? "", WT_CHECK_JUDGE: env["WT_CHECK_JUDGE"] ?? "", WT_CHECK_LEFT: env["WT_CHECK_LEFT"] ?? "",
    WT_CHECK_OUT: env["WT_CHECK_OUT"] ?? "", WT_CHECK_RC: env["WT_CHECK_RC"] ?? "", _WT_ABS: env["_WT_ABS"] ?? "", _WT_BRANCH: env["_WT_BRANCH"] ?? "",
    _WT_PROOFS_SAW: env["_WT_PROOFS_SAW"] ?? "", _WT_ROOT: env["_WT_ROOT"] ?? "",
    // payload/scripts/lib/write-gate.sh
    CONTENT: env["CONTENT"] ?? "", EDIT_APPLIED: 0, WG_DETAIL: env["WG_DETAIL"] ?? "", WG_FACT: env["WG_FACT"] ?? "", WG_FAULT: [], WG_FIX: env["WG_FIX"] ?? "",
    WRITE_GATE_INTENTS: env["WRITE_GATE_INTENTS"] ?? "", WRITE_GATE_RIGORS: env["WRITE_GATE_RIGORS"] ?? "", WRITE_GATE_SCALES: env["WRITE_GATE_SCALES"] ?? "",
    // payload/scripts/one-reader-check.sh
    READER_FILES: env["READER_FILES"] ?? "", loaded_files: [], suite_files: [],
    // payload/scripts/readings.sh
    rev: env["rev"] ?? "",
    // payload/scripts/setup.sh
    BIONIC_DEP_INDENT: env["BIONIC_DEP_INDENT"] ?? "", RM_ALL: 0, SETUP_ACTIONS: env["SETUP_ACTIONS"] ?? "", SETUP_ALL: 0, SETUP_ASK: env["SETUP_ASK"] ?? "",
    SETUP_BAD: env["SETUP_BAD"] ?? "", SETUP_DEP_MARKETPLACE: env["SETUP_DEP_MARKETPLACE"] ?? "", SETUP_NIL: env["SETUP_NIL"] ?? "",
    SETUP_OK: env["SETUP_OK"] ?? "", SETUP_ONLY: env["SETUP_ONLY"] ?? "", SETUP_PLUGIN_ID: env["SETUP_PLUGIN_ID"] ?? "",
    SETUP_SELF_CMD: env["SETUP_SELF_CMD"] ?? "", SETUP_TMP: env["SETUP_TMP"] ?? "", SETUP_UPDATED: env["SETUP_UPDATED"] ?? "",
    SETUP_YES_PIPE: env["SETUP_YES_PIPE"] ?? "", _setup_consent_rc: env["_setup_consent_rc"] ?? "",
    // payload/scripts/spawn-worktree.sh
    LIB_WORKTREE: env["LIB_WORKTREE"] ?? "", PROG: env["PROG"] ?? "", branch: env["branch"] ?? "", created: 0, main_root: env["main_root"] ?? "",
    wt: env["wt"] ?? "",
    // tools/line-drill.sh
    P: env["P"] ?? "",
    // tools/speed.sh
    SP_BASH: env["SP_BASH"] ?? "", SP_CMD: [], SP_COPY: env["SP_COPY"] ?? "", SP_IN: env["SP_IN"] ?? "", SP_PLAN_REL: env["SP_PLAN_REL"] ?? "",
    SP_REC_REL: env["SP_REC_REL"] ?? "", SP_ROOT: env["SP_ROOT"] ?? "", SP_SHELL: env["SP_SHELL"] ?? "", SP_SID: env["SP_SID"] ?? "",
    // tools/strip.sh
    STRIP_KEPT: env["STRIP_KEPT"] ?? "",
    // wsl-setup.sh
    RC_FILE: env["RC_FILE"] ?? "",
    // several scripts, each for itself
    CWD: env["CWD"] ?? "", DP_ASKED: env["DP_ASKED"] ?? "", FEED_KIND: env["FEED_KIND"] ?? "", INPUT: env["INPUT"] ?? "", LIVE: env["LIVE"] ?? "", MISSING: [],
    MP_SOURCE_PATH: env["MP_SOURCE_PATH"] ?? "", MP_SOURCE_STATE: env["MP_SOURCE_STATE"] ?? "", N: env["N"] ?? "", NAME: env["NAME"] ?? "",
    OSID: env["OSID"] ?? "", PLUGIN_FACT: env["PLUGIN_FACT"] ?? "", PLUGIN_VERSION: env["PLUGIN_VERSION"] ?? "", PROJECT_DIR: env["PROJECT_DIR"] ?? "",
    REG_SHA_FACT: env["REG_SHA_FACT"] ?? "", REG_SHA_REG: env["REG_SHA_REG"] ?? "", REG_SHA_REPO: env["REG_SHA_REPO"] ?? "",
    REG_SHA_STATE: env["REG_SHA_STATE"] ?? "", REPO: env["REPO"] ?? "", REPO_REAL: env["REPO_REAL"] ?? "", RNAME: env["RNAME"] ?? "",
    ROSTER_PREFIX: env["ROSTER_PREFIX"] ?? "", ROSTER_SUFFIX: env["ROSTER_SUFFIX"] ?? "", ROW: env["ROW"] ?? "", RUNS: env["RUNS"] ?? "",
    STATE_FILE: env["STATE_FILE"] ?? "", TMP: env["TMP"] ?? "", TOOL_NAME: env["TOOL_NAME"] ?? "", TOOL_USE_ID: env["TOOL_USE_ID"] ?? "",
    W_BORN: env["W_BORN"] ?? "", W_ROOT: env["W_ROOT"] ?? "", W_SID: env["W_SID"] ?? "", _a: env["_a"] ?? "", _acked: env["_acked"] ?? "", _d: env["_d"] ?? "",
    _h: env["_h"] ?? "", _l: env["_l"] ?? "", _live: env["_live"] ?? "", _n: env["_n"] ?? "", _name: env["_name"] ?? "", _row: env["_row"] ?? "",
    _v: env["_v"] ?? "", said: env["said"] ?? "", v: env["v"] ?? "",
  };
}

/** The own lines of every library, by its path in the repository: what `.` of that file runs. */
export const LIBRARIES: ReadonlyMap<string, (st: State) => void> = new Map([
  ["hooks/poker/judge.sh", load_poker_judge],
  ["hooks/poker/line.sh", load_poker_line],
  ["hooks/poker/plan.sh", load_poker_plan],
  ["hooks/poker/proof.sh", load_poker_proof],
  ["hooks/poker/roster.sh", load_poker_roster],
  ["hooks/poker/sitrep.sh", load_poker_sitrep],
  ["hooks/poker/tick.sh", load_poker_tick],
  ["payload/scripts/lib/acts.sh", load_lib_acts],
  ["payload/scripts/lib/agents.sh", load_lib_agents],
  ["payload/scripts/lib/alias.sh", load_lib_alias],
  ["payload/scripts/lib/alive.sh", load_lib_alive],
  ["payload/scripts/lib/anchors.sh", load_lib_anchors],
  ["payload/scripts/lib/archive.sh", load_lib_archive],
  ["payload/scripts/lib/binding.sh", load_lib_binding],
  ["payload/scripts/lib/brief.sh", load_lib_brief],
  ["payload/scripts/lib/ceilings.sh", load_lib_ceilings],
  ["payload/scripts/lib/checks.sh", load_lib_checks],
  ["payload/scripts/lib/cmd-class.sh", load_lib_cmd_class],
  ["payload/scripts/lib/context.sh", load_lib_context],
  ["payload/scripts/lib/deps.sh", load_lib_deps],
  ["payload/scripts/lib/detach.sh", load_lib_detach],
  ["payload/scripts/lib/detect.sh", load_lib_detect],
  ["payload/scripts/lib/dispatch.sh", load_lib_dispatch],
  ["payload/scripts/lib/english.sh", load_lib_english],
  ["payload/scripts/lib/env.sh", load_lib_env],
  ["payload/scripts/lib/fields.sh", load_lib_fields],
  ["payload/scripts/lib/fill.sh", load_lib_fill],
  ["payload/scripts/lib/fold.sh", load_lib_fold],
  ["payload/scripts/lib/follow.sh", load_lib_follow],
  ["payload/scripts/lib/gate.sh", load_lib_gate],
  ["payload/scripts/lib/git-argv.sh", load_lib_git_argv],
  ["payload/scripts/lib/grant.sh", load_lib_grant],
  ["payload/scripts/lib/handoff.sh", load_lib_handoff],
  ["payload/scripts/lib/host.sh", load_lib_host],
  ["payload/scripts/lib/jit.sh", load_lib_jit],
  ["payload/scripts/lib/keys.sh", load_lib_keys],
  ["payload/scripts/lib/line.sh", load_lib_line],
  ["payload/scripts/lib/loader.sh", load_lib_loader],
  ["payload/scripts/lib/log.sh", load_lib_log],
  ["payload/scripts/lib/markers.sh", load_lib_markers],
  ["payload/scripts/lib/notify.sh", load_lib_notify],
  ["payload/scripts/lib/observe.sh", load_lib_observe],
  ["payload/scripts/lib/opinion.sh", load_lib_opinion],
  ["payload/scripts/lib/owed.sh", load_lib_owed],
  ["payload/scripts/lib/patrol.sh", load_lib_patrol],
  ["payload/scripts/lib/placement.sh", load_lib_placement],
  ["payload/scripts/lib/plan-read.sh", load_lib_plan_read],
  ["payload/scripts/lib/plan.sh", load_lib_plan],
  ["payload/scripts/lib/proof.sh", load_lib_proof],
  ["payload/scripts/lib/prose.sh", load_lib_prose],
  ["payload/scripts/lib/reader.sh", load_lib_reader],
  ["payload/scripts/lib/refuse.sh", load_lib_refuse],
  ["payload/scripts/lib/release-early.sh", load_lib_release_early],
  ["payload/scripts/lib/resources.sh", load_lib_resources],
  ["payload/scripts/lib/root.sh", load_lib_root],
  ["payload/scripts/lib/roots.sh", load_lib_roots],
  ["payload/scripts/lib/roster.sh", load_lib_roster],
  ["payload/scripts/lib/run.sh", load_lib_run],
  ["payload/scripts/lib/scale.sh", load_lib_scale],
  ["payload/scripts/lib/seal.sh", load_lib_seal],
  ["payload/scripts/lib/session.sh", load_lib_session],
  ["payload/scripts/lib/shell.sh", load_lib_shell],
  ["payload/scripts/lib/slots.sh", load_lib_slots],
  ["payload/scripts/lib/stop.sh", load_lib_stop],
  ["payload/scripts/lib/suite.sh", load_lib_suite],
  ["payload/scripts/lib/time.sh", load_lib_time],
  ["payload/scripts/lib/units.sh", load_lib_units],
  ["payload/scripts/lib/walls.sh", load_lib_walls],
  ["payload/scripts/lib/width.sh", load_lib_width],
  ["payload/scripts/lib/worktree.sh", load_lib_worktree],
  ["payload/scripts/lib/write-gate.sh", load_lib_write_gate],
]);
