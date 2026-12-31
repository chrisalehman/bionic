// hooks/poker/roster.sh as a module.
import { unwritten } from "../../kit/unwritten.ts";
import type { Acts, Ends, Later, Prints, PrintsStatus, Sets, SetsStatus, StatusOnly, Voice } from "../../shapes.ts";
import type { State } from "../../state.ts";

export function agent_sids(st: State, arg1: string): Prints {
  return unwritten("agent_sids");
}

export function agent_row(st: State, arg1: string): Prints {
  return unwritten("agent_row");
}

export function agent_runs(st: State, names: string): Sets<"AGENT_RUNS"> {
  return unwritten("agent_runs");
}

export function run_find(st: State, repo: string, arg: string): SetsStatus<"RUN_NAME"> {
  return unwritten("run_find");
}

export function run_groups(st: State, pid: string): Prints {
  return unwritten("run_groups");
}

export function kill_groups(st: State, run_groups_lines: string): StatusOnly {
  return unwritten("kill_groups");
}

export function poker_hand(st: State, ...args: string[]): StatusOnly<0 | 1 | 2> {
  return unwritten("poker_hand");
}

export async function stop_run_gate(st: State & Voice, id: string): Later<SetsStatus<"_R_state", 0 | 2>> {
  return unwritten("stop_run_gate");
}

export function agent_report_tail(st: State, transcript: string): PrintsStatus<number> {
  return unwritten("agent_report_tail");
}

export function adopt_fold(st: State, roster_file: string, ack_ledger: string): Prints {
  return unwritten("adopt_fold");
}

export function adopt_read_baseline(st: State, reads: string, id: string, arg3: string): Prints {
  return unwritten("adopt_read_baseline");
}

export function adopt_reads_write(st: State, f: string, new_lines: string, now_epoch: string): StatusOnly {
  return unwritten("adopt_reads_write");
}

export function handoff_instant_pick(st: State, input: string): Prints {
  return unwritten("handoff_instant_pick");
}

export function handoff_written_at(st: State, plan_file: string): Prints {
  return unwritten("handoff_written_at");
}

export function adopt_handoff_note(st: State, bound_plan: string, repo_root: string, state_dir: string): Prints {
  return unwritten("adopt_handoff_note");
}

export function adopt_write_row(st: State, f: string, sid: string, name: string, id: string, typ: string, deliv: string, prog: string, cad: string, launch: string, osid: string, addr: string, plan: string, waiver: string, src: string, dmark: string, lred: string, revid: string, lrow: string): SetsStatus<"ADOPT_WROTE"> {
  return unwritten("adopt_write_row");
}

export function adopt_copy_marker(st: State, src: string, own: string, name: string): StatusOnly {
  return unwritten("adopt_copy_marker");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_adopt(st: State & Voice): Ends {
  return unwritten("poker_verb_adopt");
}

/** Can end the program with 0, 1, 2. */
export function poker_verb_sweep(st: State & Voice): Ends {
  return unwritten("poker_verb_sweep");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_bind(st: State & Voice): Ends {
  return unwritten("poker_verb_bind");
}

/** Can end the program with 0, 1, 2, 3. */
export function poker_verb_extend(st: State & Voice): Ends {
  return unwritten("poker_verb_extend");
}

/** Can end the program with 1, 2. */
export function poker_hold_row(st: State, name: string, reason: string, fingerprint: string): StatusOnly<0 | 1 | 2> {
  return unwritten("poker_hold_row");
}

/** Can end the program with 0, 1, 2, 3. */
export async function poker_verb_rule(st: State & Voice): Later<Sets<"REPO_REAL" | "ROSTER_FILE" | "RS_ANY" | "RS_B" | "RS_C" | "RS_ID" | "RS_P" | "RS_REC" | "RS_S" | "RS_STATE" | "RS_T" | "RS_W" | "RULE_F" | "RULE_ID" | "RULE_Q" | "RULE_RC" | "RULE_SAID" | "RULE_TEXT" | "RULE_V" | "RUN_DEFAULT" | "SESSION_ID">> {
  return unwritten("poker_verb_rule");
}

/** Can end the program with 1, 2. */
export function rule_unwritten(st: State, arg1 = ""): Ends {
  return unwritten("rule_unwritten");
}

/** Can end the program with 0, 2. */
export async function poker_verb_stop_run(st: State & Voice): Later<Ends> {
  return unwritten("poker_verb_stop_run");
}

export async function stop_run_detached(st: State & Voice): Later<Sets<"SR_RC">> {
  return unwritten("stop_run_detached");
}

/** The library's own lines, which run when a script loads it. */
export function load(st: State): Acts {
  return unwritten("load");
}
