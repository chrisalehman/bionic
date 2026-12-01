#!/bin/bash
# tests/speed-ceiling.test.sh — the timing fixture built in a fresh clone, and the programs each command starts on it.
# Usage: bash tests/speed-ceiling.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

TMPROOT="$(mktemp -d)" && TMPROOT="$(cd "$TMPROOT" && pwd -P)" || exit 1
trap 'chmod -R u+rwX "$TMPROOT" 2>/dev/null; rm -rf "$TMPROOT"' EXIT

section "§FRESH-CLONE: the timing protocol builds its fixture in a fresh clone and reads nothing outside it"
# fails-when: the generator or the protocol reads a file of the source checkout, the main checkout or ~/.claude, which
# the sandbox the clone's build runs under refuses. The clone comes from a bundle, so it shares no object store.
FC_DIR="$TMPROOT/fresh"; mkdir -p "$FC_DIR"
FC_SRC="$(cd "$BIONIC_SCRIPTS_DIR" && pwd -P)"
FC_MAIN="$(cd "$(git -C "$FC_SRC" rev-parse --git-common-dir)/.." && pwd -P)"
fc_profile() {
  printf '(version 1)(allow default)(deny file-read* (subpath "%s") (subpath "%s") (subpath "%s"))' \
    "$FC_SRC" "$FC_MAIN" "$(cd "$HOME" && pwd -P)/.claude"
}
fc_refused() { /usr/bin/grep -h -i -e 'operation not permitted' -e 'permission denied' "$@" 2>/dev/null | head -3; }
case "$FC_DIR/" in "$FC_SRC"/*|"$FC_MAIN"/*) echo "§FRESH-CLONE: the scratch folder $FC_DIR lies inside the checkout" ;; esac
git -C "$FC_SRC" bundle create -q "$FC_DIR/head.bundle" HEAD 2>/dev/null \
  && git clone -q "$FC_DIR/head.bundle" "$FC_DIR/clone" 2>/dev/null || echo "§FRESH-CLONE: the head was not cloned"
sandbox-exec -p "$(fc_profile)" cat "$FC_SRC/tests/speed-ceiling.test.sh" > /dev/null 2> "$FC_DIR/probe-src.err"; FC_PS=$?
sandbox-exec -p "$(fc_profile)" cat "$FC_DIR/clone/tests/speed-ceiling.test.sh" > /dev/null 2> "$FC_DIR/probe-clone.err"; FC_PC=$?
expect_eq "FC-0 the sandbox refuses a read of the source and admits one of the clone (the wall proved)" "1 0" "$FC_PS $FC_PC"
expect_nonempty "FC-0 …and the refused read is told as refused (the extractor proved)" "$(fc_refused "$FC_DIR/probe-src.err")"
( cd "$FC_DIR/clone" && exec env -u BIONIC_SCRIPTS_DIR -u BIONIC_HOOKS_DIR SPEED_DIR="$FC_DIR/speed" \
    sandbox-exec -p "$(fc_profile)" bash tests/lib/speed.sh build ) > "$FC_DIR/build.out" 2> "$FC_DIR/build.err"
FC_RC=$?
expect_eq "FC-1 speed.sh build exits 0 in the clone under the sandbox" 0 "$FC_RC"
[ "$FC_RC" -eq 0 ] || { echo "--- build.err (last lines)"; tail -n 20 "$FC_DIR/build.err"; }
FC_LOG="$(find "$FC_DIR/speed" -path '*/.bionic/docs/record/*/run.log' 2>/dev/null | head -1)"
expect_nonempty "FC-2 the build left a run's log in its copy" "$FC_LOG"
expect_eq "FC-3 the log the build wrote holds no line its reader faults" "0" \
  "$(LC_ALL=C awk '!/^run\/v1\|ev=[a-z]+(\|[a-z][a-z0-9_-]*=[^|]*)*\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$/ { n++ } END { print n + 0 }' "${FC_LOG:-/dev/null}")"
expect_eq "FC-4 no read the build made was refused" "" "$(fc_refused "$FC_DIR/build.out" "$FC_DIR/build.err")"

section "§CEILING: each command and each hook with a limit starts no more programs on the fixture than its line"
# fails-when: a start is added to the path of a command or a hook; a line is its count (payload/scripts/lib/ceilings.sh).
. "$FC_DIR/clone/payload/scripts/lib/ceilings.sh"
expect_nonempty "CEIL-0 the table was read from the clone (the table proved)" "${SC_CEILING:-}"
sc_n() { sed -n '1s/^starts=\([0-9]*\) .*/\1/p'; }
expect_eq "CEIL-0 a \$(cat …) and both sides of a pipeline are counted (the counter proved)" 3 \
  "$(cd "$FC_DIR/clone" && . tests/lib/speed.sh && sp_traced "$FC_DIR/speed/plain" probe /dev/null bash -c 'x=$(cat /dev/null); cat /dev/null | cat' | sc_n)"
SC_COUNTS="$TMPROOT/counts"; : > "$SC_COUNTS"
sc_within() { [ "${1:-x}" -le "${2:-0}" ] 2>/dev/null && echo 1 || echo 0; }
sc_word() { local w; for w in $2; do [ "${w%=*}" != "$1" ] || { echo "${w#*=}"; return; }; done; }
sc_counted() { awk -v k="$1" '$1 == k { print $2; exit }' "$SC_COUNTS"; }
for SC_C in $SC_CEILING; do
  SC_L="$(cd "$FC_DIR/clone" && SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count "${SC_C%=*}" 2>&1 | sc_n)"
  printf '%s %s\n' "${SC_C%=*}" "${SC_L:-}" >> "$SC_COUNTS"
  expect_eq "CEIL-1 ${SC_C%=*} starts at most ${SC_C#*=} programs (${SC_L:-none counted})" 1 "$(sc_within "${SC_L:-x}" "${SC_C#*=}")"
done

expect_nonempty "CEIL-2 the design's numbers were read from the clone (the table proved)" "${SC_DESIGN:-}"
for SC_D in $SC_DESIGN; do
  SC_K="${SC_D%=*}"; SC_N="$(sc_counted "$SC_K")"
  expect_regex "CEIL-2 $SC_K has a design number and a count (the extractor proved)" '^[0-9]+ [0-9]+$' "${SC_D#*=} ${SC_N:-}"
  [ "$(sc_within "${SC_N:-x}" "${SC_D#*=}")" = 1 ] || echo "§CEILING NAMED MISS: $SC_K starts ${SC_N:-?} programs, over its design number of ${SC_D#*=} by $(( ${SC_N:-0} - ${SC_D#*=} ))"
done

SC_TICK_SH="$FC_DIR/speed/plain/proj/hooks/poker/tick.sh"; SC_TICK_LINE="$(sc_word tick "$SC_CEILING")"; SC_TICK_N="$(sc_counted tick)"
cp "$SC_TICK_SH" "$TMPROOT/tick.sh.kept"
# The plant puts the tick one start over its line, however far under it the clean count stands.
SC_PLANT_K=$(( ${SC_TICK_LINE:-0} - ${SC_TICK_N:-0} + 1 )); [ "$SC_PLANT_K" -ge 1 ] || SC_PLANT_K=1
awk -v k="$SC_PLANT_K" '{ print } !d && /^  poker_verb_tick\(\) \{$/ { print "    for ((sc_i = 0; sc_i < " k "; sc_i++)); do sc_planted=\"$(cat /dev/null)\"; done"; d = 1 }' "$TMPROOT/tick.sh.kept" > "$SC_TICK_SH"
expect_eq "CEIL-3 the plant is in the copy's tick (the plant proved)" 1 "$(/usr/bin/grep -c 'sc_planted=' "$SC_TICK_SH")"
SC_PLANT_N="$(cd "$FC_DIR/clone" && SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count tick 2>&1 | sc_n)"
cp "$TMPROOT/tick.sh.kept" "$SC_TICK_SH"
expect_eq "CEIL-3 …it adds $SC_PLANT_K starts to the tick (${SC_TICK_N:-none} clean, ${SC_PLANT_N:-none} planted)" "$(( ${SC_TICK_N:-0} + SC_PLANT_K ))" "${SC_PLANT_N:-}"
expect_eq "CEIL-3 …and the tick's row reads the planted count as over its line of ${SC_TICK_LINE:-none}" 0 "$(sc_within "${SC_PLANT_N:-x}" "${SC_TICK_LINE:-0}")"

section "§WALLS: each hook finishes inside its registered limit at 60 ms a start"
# fails-when: a hook starts more programs than sc_budget admits inside its limit less the margin, so it
# would overrun the limit the harness cancels it at (WALL-1); hooks/hooks.json registers a limit SC_LIMIT does not hold (WALL-0).
# sc_budget <key> -> the starts that fit in lib/ceilings.sh sc_deadline at 60 ms a start: the suite's yardstick, not the tool's.
sc_budget() { sc_deadline "$1" && echo $(( SC_S * 1000 / 60 )); }
SW_JSON="$FC_DIR/clone/hooks/hooks.json"
sw_timeouts() {  # <hook file> -> each distinct timeout hooks.json registers for it, on one line
  awk -v want="$1" 'index($0, "/hooks/" want "\"") || index($0, "/hooks/" want " ") { seen = 1; next }
    seen && index($0, "\"timeout\"") { n = $0; gsub(/[^0-9]/, "", n); print n; seen = 0 }' "$SW_JSON" | sort -u | paste -sd' ' -
}
expect_eq "WALL-0 the dispatch wall's registered limit is read from hooks.json (the extractor proved)" "25" "$(sw_timeouts dispatch-preflight.sh)"
expect_eq "WALL-0 …and its start budget is that limit less 3 s at 60 ms a start (the formula proved)" "366" "$(sc_budget dispatch 2>/dev/null)"
for SW_H in $SC_HOOK_FILE; do
  SW_KEY="${SW_H%%=*}"; SW_SCRIPT="${SW_H#*=}.sh"
  expect_eq "WALL-0 hooks.json registers ${SW_SCRIPT} at the limit SC_LIMIT holds" "$(sc_word "$SW_KEY" "${SC_LIMIT:-}")" "$(sw_timeouts "$SW_SCRIPT")"
  SW_B="$(sc_budget "$SW_KEY" 2>/dev/null)"; SW_N="$(sc_counted "$SW_KEY")"
  expect_eq "WALL-1 ${SW_KEY} (${SW_SCRIPT}) starts at most ${SW_B:-?} programs, inside its limit (${SW_N:-none counted})" 1 \
    "$([ "${SW_N:-x}" -le "${SW_B:-0}" ] 2>/dev/null && echo 1 || echo 0)"
done

section "§WALLS-HOME: the doctor and the check read the limit, the margin and the budget from lib/ceilings.sh alone"
# fails-when: lib/checks.sh bionic_check_slow_walls keeps a margin, a limit or a budget of its own, so a margin changed in
# ceilings.sh moves the budget and leaves the doctor's verdict where it was (WH-2).
WH="$TMPROOT/wh"; mkdir -p "$WH/scripts/lib"
wh_copy() {  # <margin> -> the clone's ceilings.sh with that margin and 360 dispatch starts
  sed -e "s/^SC_MARGIN_S=.*/SC_MARGIN_S=$1/" -e '/^SC_CEILING=/s/ dispatch=[0-9]*/ dispatch=360/' \
    "$FC_DIR/clone/payload/scripts/lib/ceilings.sh" > "$WH/scripts/lib/ceilings.sh"
}
wh_doctor() { BIONIC_PLUGIN_ROOT="$WH" bash -c '. "$1/payload/scripts/lib/checks.sh" && bionic_check_slow_walls 60000' _ "$FC_DIR/clone" 2>/dev/null; }
wh_budget() { ( . "$WH/scripts/lib/ceilings.sh" && sc_budget dispatch ) 2>/dev/null; }
wh_copy 3
expect_eq "WH-0 the copy holds the planted 360 dispatch starts (the plant proved)" 1 "$(/usr/bin/grep -c ' dispatch=360' "$WH/scripts/lib/ceilings.sh")"
expect_eq "WH-1 at a 3 s margin the check's budget for dispatch is 366" "366" "$(wh_budget)"
expect_eq "WH-1 …and the doctor names no slow wall at 360 starts" "" "$(wh_doctor)"
wh_copy 4
expect_eq "WH-2 at a 4 s margin in the one file the check's budget moves to 350" "350" "$(wh_budget)"
expect_regex "WH-2 …and the doctor names dispatch, 360 starts over it, with 21 s left of its 25 s limit" '^dispatch\|360\|25\|21\.6\|21$' "$(wh_doctor | /usr/bin/grep '^dispatch|')"

section "§UNENGAGED: in a session that never invoked the skill, each registered hook exits after at most 10 program starts"
# fails-when: a hook's unengaged exit sits below its library load, so the session pays the whole load (UN-1); a hooks.json
# command with no payload here (UN-0); the engaged stop not over 10, so the counter proves nothing (UN-2).
# In the project that holds a run, session-start is the one named miss: it announces the run, printed every run.
UN_SID=0a1b2c3d-0000-4000-8000-00000000beef; UN_MAX=10; UN_MISS=session-start.sh
UN_BARE="$TMPROOT/bare"; mkdir -p "$UN_BARE/out" "$UN_BARE/bin" "$UN_BARE/tmpdir" "$UN_BARE/config" "$UN_BARE/gate"
git clone -q --shared "$FC_DIR/clone" "$UN_BARE/proj" 2>/dev/null || echo "§UNENGAGED: no bare project was cloned"
UN_ROWS="$(jq -r '.hooks | to_entries[] | .key as $e | .value[] | (.matcher // "-") as $m | .hooks[]
  | [$e, $m, (.command | sub("^\\$\\{CLAUDE_PLUGIN_ROOT\\}/"; ""))] | join("\u001f")' "$FC_DIR/clone/hooks/hooks.json")"
expect_eq "UN-0 the registered commands are read from the clone's hooks.json (the extractor proved)" 1 \
  "$(printf '%s\n' "$UN_ROWS" | awk -F'\037' '$1 == "Stop" && $2 == "-" && $3 == "hooks/stop.sh" { n++ } END { print (n > 0) }')"
UN_RUN_TMP="$FC_DIR/speed/plain/proj/.bionic/tmp"
expect_eq "UN-0 the session is engaged in neither project, beside the fixture's own session that is" "no no yes" \
  "$([ -e "$UN_RUN_TMP/engaged-$UN_SID.state" ] && printf yes || printf no) $([ -e "$UN_BARE/proj/.bionic" ] && printf yes || printf no) $([ -f "$UN_RUN_TMP/engaged-f1x7c0de-0000-4000-8000-00000000a001.state" ] && printf yes || printf no)"
un_payload() {
  case "$1|$2" in
    PreToolUse\|Bash|PermissionRequest\|*) echo '{tool_name:"Bash", tool_input:{command:"git status"}, permission_mode:"default"}' ;;
    PreToolUse\|TaskStop) echo '{tool_name:"TaskStop", tool_input:{task_id:"b1"}}' ;;
    *\|Agent) echo '{tool_name:"Agent", tool_input:{subagent_type:"general-purpose", description:"d", prompt:"p"}}' ;;
    *\|Write\|Edit) echo '{tool_name:"Write", tool_input:{file_path:($cwd + "/README.md"), content:"x"}}' ;;
    PreToolUse\|Skill) echo '{tool_name:"Skill", tool_input:{skill:"simplify"}}' ;;
    PostToolUse\|*) echo '{agent_id:"a1", tool_name:"Bash", tool_input:{command:"ls"}, tool_response:{stdout:"", stderr:""}}' ;;
    SubagentStart\|*|SubagentStop\|*) echo '{agent_id:"a1", agent_type:"general-purpose", stop_hook_active:false}' ;;
    Stop\|*) echo '{stop_hook_active:false}' ;;
    UserPromptExpansion\|*) echo '{command_name:"simplify", prompt:"/simplify"}' ;;
    SessionStart\|*) echo '{source:"startup"}' ;;
  esac
}
UN_N=0; UN_MISS_N=""
for UN_C in "$FC_DIR/speed/plain" "$UN_BARE"; do
  UN_P="$UN_C/proj"; UN_W=run; [ "$UN_C" = "$UN_BARE" ] && UN_W=bare
  while IFS=$'\037' read -r UN_E UN_M UN_CMD; do
    [ -n "$UN_E" ] || continue
    UN_N=$((UN_N + 1)); UN_IN="$UN_C/out/un-$UN_N.json"; UN_J="$(un_payload "$UN_E" "$UN_M")"
    expect_nonempty "UN-0 $UN_E $UN_M has a payload" "$UN_J"
    jq -n --arg s "$UN_SID" --arg cwd "$UN_P" --arg e "$UN_E" "{session_id:\$s, cwd:\$cwd, hook_event_name:\$e, tool_use_id:\"tu$UN_N\"} + ${UN_J:-null}" > "$UN_IN"
    # shellcheck disable=SC2086  # the command's argument words, as hooks.json spells them
    UN_S="$(cd "$FC_DIR/clone" && . tests/lib/speed.sh && { [ "$UN_W" = bare ] || sp_restore "$UN_C" >/dev/null 2>&1; } \
      && sp_traced "$UN_C" "un-$UN_N" "$UN_IN" \
      env CLAUDE_CODE_SESSION_ID="$UN_SID" CLAUDE_PROJECT_DIR="$UN_P" "$SP_BASH" $UN_CMD | sc_n)"
    if [ "$UN_W" = run ] && [ "${UN_CMD%% *}" = "hooks/$UN_MISS" ]; then
      UN_MISS_N="$UN_S"; echo "§UNENGAGED NAMED MISS: in a project that holds a run, $UN_CMD starts ${UN_S:-?} programs unengaged, over $UN_MAX"
    else
      expect_eq "UN-1 $UN_W: $UN_CMD on $UN_E $UN_M starts at most $UN_MAX programs unengaged (${UN_S:-none counted})" 1 "$(sc_within "${UN_S:-x}" "$UN_MAX")"
    fi
  done <<< "$UN_ROWS"
done
(cd "$FC_DIR/clone" && . tests/lib/speed.sh && sp_restore "$FC_DIR/speed/plain")
expect_regex "UN-1 the named miss was counted (the extractor proved)" '^[0-9]+$' "$UN_MISS_N"
UN_STOP_N="$(sc_counted stop)"
expect_eq "UN-2 the engaged stop of §CEILING starts more than $UN_MAX (${UN_STOP_N:-none}; the counter proved)" 0 "$(sc_within "${UN_STOP_N:-0}" "$UN_MAX")"

section "§WATCHER: the tick starts as many programs under a run the watcher's pass started as by hand"
# fails-when: BIONIC_WATCH_FACTS left out of lib/detach.sh DETACH_SCRUB, which lib/suite.sh BIONIC_SUITE_SCRUB carries, so
# the clone's tick inherits the pass's facts file and answers it (WX-1); the plant inert, so WX-1 proves nothing (WX-2).
SX_F="$TMPROOT/watcher.facts"; : > "$SX_F"
SX_IN="$(cd "$FC_DIR/clone" && BIONIC_WATCH_FACTS="$SX_F" bash -c '. payload/scripts/lib/suite.sh && _bionic_suite_env "" "$PWD" && printf %s "${BIONIC_WATCH_FACTS-}"')"
SX_N="$(cd "$FC_DIR/clone" && BIONIC_WATCH_FACTS="$SX_IN" SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count tick 2>&1 | sc_n)"
SX_PLANT_N="$(cd "$FC_DIR/clone" && BIONIC_WATCH_FACTS="$SX_F" SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count tick 2>&1 | sc_n)"
expect_eq "WX-1 under what the suite's scrub passes of a watcher's facts file the tick starts ${SC_TICK_N:-none}, as clean" \
  "${SC_TICK_N:-none}" "${SX_N:-}"
expect_eq "WX-2 beside it, handed the file itself, the tick starts more (${SX_PLANT_N:-none}; the plant proved)" 1 \
  "$([ "${SX_PLANT_N:-0}" -gt "${SC_TICK_N:-0}" ] && echo 1 || echo 0)"

section "§VOID: the timing tool leaves a void run out of its median and prints how many were void"
# fails-when: sp_median reads a run marked void=yes (VOID-1), drops the void count from its line (VOID-1), or sp_voidness calls a ready run that printed neither waiting: nor QUEUED valid (VOID-2, VOID-3); sp_time does not run again for a void until <runs> are valid, or marks no line void (VOID-4, VOID-5).
VD_LINES="label=probe-1 rc=0 wall=2.10 quiet=yes void=no
label=probe-2 rc=0 wall=99.00 quiet=yes void=yes
label=probe-3 rc=0 wall=2.20 quiet=yes void=no"
vd_src() { ( . "$(dirname "$0")/lib/speed.sh" && "$@" ); }
VD_MED="$(printf '%s\n' "$VD_LINES" | vd_src sp_median probe)"
expect_regex "VOID-0 the median line is read (the extractor proved)" '^median name=probe ' "$VD_MED"
expect_regex "VOID-1 two valid runs of three, one void: its 99.00 is no median and the void count is printed" \
  '^median name=probe runs=2 void=1 walls=\[2\.10 2\.20\] median=2\.10 ' "$VD_MED"
VD_O="$TMPROOT/vd.out"; VD_E="$TMPROOT/vd.err"; : > "$VD_E"
printf 'waiting: the suites\n' > "$VD_O"
expect_eq "VOID-2 a ready run that printed waiting: is valid" no "$(vd_src sp_voidness ready-1 "$VD_O" "$VD_E")"
printf 'nothing\n' > "$VD_O"; printf 'QUEUED\n' > "$VD_E"
expect_eq "VOID-2 …or QUEUED on the other stream" no "$(vd_src sp_voidness ready-1 "$VD_O" "$VD_E")"
printf 'nothing\n' > "$VD_O"; : > "$VD_E"
expect_eq "VOID-3 a ready run that printed neither is void" yes "$(vd_src sp_voidness ready-1 "$VD_O" "$VD_E")"
expect_eq "VOID-3 …and a run of another command, whatever it printed, is not" no "$(vd_src sp_voidness tick-1 "$VD_O" "$VD_E")"
VD_BASH=/opt/homebrew/bin/bash; [ -x "$VD_BASH" ] || VD_BASH="$(command -v bash)"
VD_SP="$(cd "$(dirname "$0")" && pwd -P)/lib/speed.sh"
VD_RUN="$(SPEED_LOAD_WAIT=0 SPEED_DIR="$FC_DIR/speed" "$VD_BASH" -c '
  . "$1"
  vd_f="$2"; sp_voidness() { [ -e "$vd_f" ] && echo no || { : > "$vd_f"; echo yes; }; }
  sp_time tick 2' _ "$VD_SP" "$TMPROOT/vd.first" 2>&1)"
expect_regex "VOID-4 the first of the runs made void is run again: three runs made, two valid" \
  '^median name=tick runs=2 void=1 walls=\[[0-9.]+ [0-9.]+\] ' "$VD_RUN"
expect_eq "VOID-5 …three timing lines written, the void one marked" "1 3" \
  "$(printf '%s\n' "$VD_RUN" | awk '/^label=tick-/ { n++; if (/ void=yes$/) v++ } END { print v + 0, n + 0 }')"

finish
