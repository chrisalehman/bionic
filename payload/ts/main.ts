// The entry: `bionic <script it stands in for> <the path that was run, its $0> <its bash, major.minor> <its parent, $PPID> [argument …]`.
import { CRASH, rcOf, settle } from "./kit/codes.ts";
import { endProcess, programWords, thisShell } from "./kit/out.ts";
import { PART, partOf } from "./kit/proc.ts";
import type { Door, Shell, Voice } from "./shapes.ts";

// The modules of the doors and the parts. tools/ts/declare.ts writes them, with the two lists.
import { door as door_hooks_bash_walls, bw_body, bw_late_record } from "./hooks/bash-walls.ts";
import { door as door_hooks_canonical_sdlc_governing_skill } from "./hooks/canonical-sdlc-governing-skill.ts";
import { door as door_hooks_dispatch_preflight } from "./hooks/dispatch-preflight.ts";
import { door as door_hooks_engage } from "./hooks/engage.ts";
import { door as door_hooks_execution_recorder } from "./hooks/execution-recorder.ts";
import { door as door_hooks_opening_line } from "./hooks/opening-line.ts";
import { door as door_hooks_permission_answer } from "./hooks/permission-answer.ts";
import { door as door_hooks_preflight_probe } from "./hooks/preflight-probe.ts";
import { door as door_hooks_ruling_push } from "./hooks/ruling-push.ts";
import { door as door_hooks_session_poker } from "./hooks/session-poker.ts";
import { door as door_hooks_session_start } from "./hooks/session-start.ts";
import { door as door_hooks_session_sweeper } from "./hooks/session-sweeper.ts";
import { door as door_hooks_stop_check } from "./hooks/stop-check.ts";
import { door as door_hooks_stop_orders } from "./hooks/stop-orders.ts";
import { door as door_hooks_stop } from "./hooks/stop.ts";
import { door as door_hooks_watch_witness } from "./hooks/watch-witness.ts";
import { door as door_hooks_watch } from "./hooks/watch.ts";
import { door as door_booked } from "./scripts/booked.ts";
import { door as door_close_out } from "./scripts/close-out.ts";
import { door as door_doctor } from "./scripts/doctor.ts";
import { _bionic_deadline_child, _bionic_deadline_recorder } from "./scripts/lib/context.ts";
import { _detect_plugin_duplicates_probe, detect_bounded, detect_plugin_load_state } from "./scripts/lib/detect.ts";
import { _follow_files, follow_run } from "./scripts/lib/follow.ts";
import { _line_command_run, _line_runner } from "./scripts/lib/line.ts";
import { _bionic_suite_run } from "./scripts/lib/suite.ts";
import { door as door_one_reader_check } from "./scripts/one-reader-check.ts";
import { door as door_reader } from "./scripts/reader.ts";
import { door as door_readings } from "./scripts/readings.ts";
import { door as door_setup } from "./scripts/setup.ts";
import { door as door_spawn_worktree } from "./scripts/spawn-worktree.ts";
import { door as door_version } from "./scripts/version.ts";
import { door as door_wsl_setup } from "./scripts/wsl-setup.ts";
import { type State, startState } from "./state.ts";

/** Every script this program stands in for, by its path in the repository. */
const DOORS: ReadonlyMap<string, Door<State>> = new Map([
  ["hooks/bash-walls.sh", door_hooks_bash_walls],
  ["hooks/canonical-sdlc-governing-skill.sh", door_hooks_canonical_sdlc_governing_skill],
  ["hooks/dispatch-preflight.sh", door_hooks_dispatch_preflight],
  ["hooks/engage.sh", door_hooks_engage],
  ["hooks/execution-recorder.sh", door_hooks_execution_recorder],
  ["hooks/opening-line.sh", door_hooks_opening_line],
  ["hooks/permission-answer.sh", door_hooks_permission_answer],
  ["hooks/preflight-probe.sh", door_hooks_preflight_probe],
  ["hooks/ruling-push.sh", door_hooks_ruling_push],
  ["hooks/session-poker.sh", door_hooks_session_poker],
  ["hooks/session-start.sh", door_hooks_session_start],
  ["hooks/session-sweeper.sh", door_hooks_session_sweeper],
  ["hooks/stop-check.sh", door_hooks_stop_check],
  ["hooks/stop-orders.sh", door_hooks_stop_orders],
  ["hooks/stop.sh", door_hooks_stop],
  ["hooks/watch-witness.sh", door_hooks_watch_witness],
  ["hooks/watch.sh", door_hooks_watch],
  ["payload/scripts/booked.sh", door_booked],
  ["payload/scripts/close-out.sh", door_close_out],
  ["payload/scripts/doctor.sh", door_doctor],
  ["payload/scripts/one-reader-check.sh", door_one_reader_check],
  ["payload/scripts/reader.sh", door_reader],
  ["payload/scripts/readings.sh", door_readings],
  ["payload/scripts/setup.sh", door_setup],
  ["payload/scripts/spawn-worktree.sh", door_spawn_worktree],
  ["payload/scripts/version.sh", door_version],
  ["wsl-setup.sh", door_wsl_setup],
]);

/** The functions the shell ran in the background, `f … &`: the program starts itself again for one, by its name here. */
const PARTS: ReadonlyMap<string, Door<State>> = new Map<string, Door<State>>([
  ["_bionic_deadline_child", (st, self, [body = "", ...args]) => _bionic_deadline_child(st, (st, ...words) => partNamed(body)(st, self, words), ...args)],
  ["_bionic_deadline_recorder", (st, self) => _bionic_deadline_recorder(st, (st) => partNamed(st._BIONIC_DEADLINE_REC)(st, self, []))],
  ["_bionic_suite_run", (st, _, [admission = "", tree = "", suite = "", ...args]) => _bionic_suite_run(st, admission, tree, suite, ...args)],
  ["_detect_plugin_duplicates_probe", (st) => _detect_plugin_duplicates_probe(st)],
  ["_follow_files", (st, _, [root = "", head = ""]) => _follow_files(st, root, head)],
  ["_line_command_run", (st, _, [id = "", t = "", cbase = "", cand = "", log = "", cmd = ""]) => _line_command_run(st, id, t, cbase, cand, log, cmd)],
  ["_line_runner", (st, _, [suite = "", landing_tree = "", log = "", result_file = "", carrier_pid = "", landing_key = "", record = ""]) => _line_runner(st, suite, landing_tree, log, result_file, carrier_pid, landing_key, record)],
  ["bw_body", (st) => bw_body(st)],
  ["bw_late_record", (st) => bw_late_record(st)],
  ["detect_bounded", (st, _, [limit = "", ...args]) => detect_bounded(st, limit, ...args)],
  ["detect_plugin_load_state", (st, _, [id = ""]) => detect_plugin_load_state(st, id)],
  ["follow_run", (st, _, [plan = ""]) => follow_run(st, plan)],
]);
function partNamed(name: string): Door<State> {
  const part = PARTS.get(name);
  if (part === undefined) throw new Error(`no part is named '${name}'`);
  return part;
}
// What follows is written by hand.

/** Runs the script the first word names and gives its exit code. */
export async function enter<S extends Shell>(doors: ReadonlyMap<string, Door<S>>, words: readonly string[], st: S & Voice): Promise<number> {
  const [name = "", self = "", version = "", parent = "", ...args] = words;
  const door = doors.get(name);
  if (door === undefined) {
    st.err(`bionic: no script is named '${name}'\n`);
    return CRASH;
  }
  const [, major, minor] = /^(\d+)\.(\d+)$/.exec(version) ?? [];
  if (major === undefined || minor === undefined) {
    st.err(`bionic: '${name}' was started with no version of bash but '${version}'\n`);
    return CRASH;
  }
  if (!/^\d+$/.test(parent)) {
    st.err(`bionic: '${name}' was started with no parent's number but '${parent}'\n`);
    return CRASH;
  }
  st.bash = { major: Number(major), minor: Number(minor) };
  st.ppid = Number(parent);
  try {
    return (await settle(st, async () => {
      const said = await door(st, self, args);
      if (typeof said === "string") st.out(said);
      else if (typeof said === "object") st.out(said.out);
      return rcOf(said);
    })) & 255;
  } catch (error) {
    st.err(`bionic: ${error instanceof Error ? `${error.message}\n${error.stack ?? ""}` : String(error)}\n`);
    return CRASH;
  }
}

if (import.meta.main) {
  const words = programWords();
  const st = startState(thisShell());
  void (words[0] === PART ? enter(PARTS, words.slice(1), partOf(st)) : enter(DOORS, words, st)).then(endProcess);
}
