# The fixtures tests/watch.test.sh and tests/watch-hook.test.sh share: the poke world, the pass runner, the person's
# world and the hook helpers. A suite sources it after `set -uo pipefail`.

. "$(dirname "$0")/lib/regression-fixture.sh" || exit 1
. "$(dirname "$0")/lib/bound-marker.sh" || exit 1
. "$(dirname "$0")/lib/roster-row.sh" || exit 1
. "$(dirname "$0")/lib/swept-marker.sh" || exit 1
. "$(dirname "$0")/lib/live-answer.sh" || exit 1
. "$(dirname "$0")/lib/own-pid.sh" || exit 1
. "$(dirname "$0")/lib/plan-fixture.sh" || exit 1
. "$(dirname "$0")/lib/wait.sh" || exit 1
. "$(dirname "$0")/lib/notify-channel.sh" || exit 1

eval "$(sed -n -e '/^TURN_END_SCHEMA=/p' -e '/^turn_end_write()/,/^}/p' "$BIONIC_SWEPT_SOURCE")"
require_helpers turn_end_write

POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
. "$(dirname "$0")/session-poker.prelude.sh" || exit 1

WP_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
# The names are read from their one home: a suite that typed 2 would pass against a library that had moved them.
wp_const() { bash -c '. "$1/patrol.sh" >/dev/null 2>&1 && eval "printf %s \"\${$2:-}\""' _ "$WP_LIB" "$1"; }
WP_QUIET="$(wp_const WATCH_RC_QUIET)"; WP_OWED="$(wp_const WATCH_RC_OWED)"; WP_REST="$(wp_const WATCH_RC_REST)"
WP_IV_DEF="$(wp_const WATCH_INTERVAL_DEFAULT)"; WP_IV_MAX="$(wp_const WATCH_INTERVAL_MAX)"

wp_break() {  # <plan> <row> <head> -> the follower's break event for b.test.sh, by its own writer
  bash -c '. "$1/follow.sh" && line_break_event "$2" "merge=$4" "rows=$3" test=b.test.sh "head=$4" log=-' _ "$WP_LIB" "$@" >/dev/null
  seal_fixture "$1" "$(plan_fixture_log "$1")"
}
wp_gone() { ! kill -0 "$1" 2>/dev/null; }  # <pid>
# wp_pass <repo> -> WP_OUT (stdout, a line an act owed), its two halves WP_KEYS and WP_ACTS, WP_ERR (stderr), WP_RC, and
# WP_LIST, `<kind> <subjects>` a line of the list it leaves, news and all: one pass, under the poke watchdog's bound.
wp_pass() {
  local repo="$1" p
  [ "${POKE_UNBOUND:-0}" = 1 ] || poke_bind "$repo"
  : > "$TMPROOT/wp.count"
  ( cd "$repo" && exec env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_COUNT="${BIONIC_COUNT:-$TMPROOT/wp.count}" bash "$POKER" tick --watch ) \
    > "$TMPROOT/wp.out" 2> "$TMPROOT/wp.err" &
  p=$!
  wait_for "$POKE_BOUND" wp_gone "$p" || kill -9 "$p" 2>/dev/null
  wait "$p" 2>/dev/null; WP_RC=$?
  WP_OUT="$(cat "$TMPROOT/wp.out")"; WP_ERR="$(cat "$TMPROOT/wp.err")"
  WP_KEYS="$(cut -f1 <<< "$WP_OUT")"; WP_ACTS="$(cut -f2 <<< "$WP_OUT")"; WP_LIST="$(cut -f1,2 "$repo/.bionic/tmp/watch-$SID.owed" 2>/dev/null | tr '\t' ' ')"
}
wp_ran() { grep -c '^tick ' "${1:-$TMPROOT/wp.count}" 2>/dev/null; }  # [<count file>] -> the ticks a pass ran
wp_lines() { [ -n "$1" ] || { printf '0'; return; }; printf '%s\n' "$1" | awk 'END { print NR }'; }
wp_bare() { printf '%s\n' "$1" | grep -c '^[0-9][0-9]*$' | tr -d ' '; }
wp_owed() {  # <repo> <fn> [args] -> the person's ledger, read through lib/owed.sh
  local repo="$1"; shift
  ( cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && shift && "$@"' _ "$WP_LIB" "$@" ) 2>/dev/null
}
gate_of() { printf '%s/.bionic/tmp/gate-%s.state' "$1" "$SID"; }
gate_line() {  # <asker> <category> <head>
  printf 'gate/v1|at=2026-10-11T00:00:00Z|session=%s|asker=%s|category=%s|head=%s\n' "$SID" "$1" "$2" "$3"
}

WP_CFG="$(fake_config_dir wp-config)"
mkdir -p "$WP_CFG/bionic"; printf '80\n' > "$WP_CFG/bionic/share"
export CLAUDE_CONFIG_DIR="$WP_CFG"
WP_TR="$WP_CFG/projects/-fixture-project/$SID.jsonl"

wp_quiet_world() {  # <label> -> repo
  local r; r="$(make_repo "$1")"; new_roster "$r"; bound_ago "$r"
  add_row "$r" name=busy deliverable="$r/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
  printf '%s' "$r"
}
# wp_stuck_world <label> -> repo: an open run at step 4, every row landed, no roster row, no ask; the head has no
# whole run, and structure was read one code commit back while the other reviews were read at the head.
wp_stuck_world() {
  local r b c1 c2 p q
  r="$(make_repo "$1")"; ( cd "$r" && git commit -q --allow-empty -m init ); b="$(git -C "$r" rev-parse HEAD)"
  p="$(s42_plan "$r" 4 "  base-sha: ${b:0:8}
  branch: wave/01-fixture")"; git -C "$r" checkout -q -b wave/01-fixture
  s42_builds_landed "$p"; printf 'run/v1|ev=published|row=T5|at=2026-10-04T00:40:00Z\n' >> "$(plan_fixture_log "$p")"
  seal_fixture "$p" "$(plan_fixture_log "$p")"
  c1="$(s57_commit "$r" lib/a.sh C1)"; c2="$(s57_commit "$r" lib/a.sh C2)"
  for q in "evidence $c2 piece" "adversarial $c2 piece" "adversarial $c2 whole" "structure $c1 piece" "structure $c1 whole"; do
    set -- $q
    sp_fact "$p" "$(bash -c '. "$1/proof.sh" && proof_line review "$3" 2026-10-04T12:00:00Z "record/wave-01-fixture/$2.md" "$2" w-read pass "$4"' \
      _ "$WP_LIB" "$1" "$2" "$3")"
  done
  new_roster "$r"; bound_ago "$r"; printf '%s' "$r"
}

# Its log holds step 3's approval, and a tick closes an ask the log settles, so a suite puts approve:step4 to the person.
wp_person_world() {  # <label>
  WP_R="$(make_repo "$1")"; new_roster "$WP_R"; bound_ago "$WP_R"
  WP_PLAN="$(sp_plan_at_step "$WP_R" 3 "| T1 | 4 | build | a row | implementor | — | 15m | REQ-x | a.sh | pending |")"
  bind_marker "$WP_R" "$WP_PLAN"
}
wp_ask() {  # <repo> <plan> <owed.sh fn> [args] -> an act on the run's own register, as the card and the verbs write it
  local repo="$1" plan="$2"; shift 2
  ( cd "$repo" && CLAUDE_CODE_SESSION_ID="$SID" OWED_ROOT="$repo" OWED_PLAN="$plan" \
      bash -c '. "$1/owed.sh" && shift && "$@"' _ "$WP_LIB" "$@" ) >/dev/null 2>&1
}

# The hook is the shipped hooks/watch.sh run as the platform runs it: the event's JSON on stdin, the session's id in that
# JSON alone, the project as its cwd. Each world sets `watch-interval: 1s`; a pass is seen by its tick's count line.
WH_HOOK="${BIONIC_HOOKS_DIR}/watch.sh"
WH_BOUND=60
wh_rec() { printf '%s/.bionic/tmp/watch-%s.state' "$1" "$SID"; }
wh_field() { sed -n "s/^$2=//p" "$(wh_rec "$1")" 2>/dev/null | head -1; }
wh_fast() { printf 'watch-interval: 1s\n' > "$1/.bionic/config.yaml"; }
# wh_start <repo> [event] [env assignment...] -> WH_PID: the hook, started as the platform starts it
wh_start() {
  local repo="$1" ev="${2:-Stop}"; shift 2 2>/dev/null || shift $#
  jq -nc --arg s "$SID" --arg c "$repo" --arg e "$ev" \
    '{session_id:$s,cwd:$c,hook_event_name:$e} + if $e == "SessionStart" then {source:"startup"}
      elif $e == "StopFailure" then {error:"server_error"} else {stop_hook_active:false} end' \
    > "$TMPROOT/wh.in"
  ( cd "$repo" && exec env -u CLAUDE_CODE_SESSION_ID BIONIC_COUNT="$TMPROOT/wh.count" "$@" bash "$WH_HOOK" < "$TMPROOT/wh.in" ) \
    > "$TMPROOT/wh.out" 2> "$TMPROOT/wh.err" &
  WH_PID=$!; WH_T0=$SECONDS; WH_ALL+="$(own_pid $WH_PID) "
}
# A watcher left running writes its record in the nearest folder still there once its world goes, so worlds go after
# wh_reap. A number freed as its watcher ends can go to any process: wh_live counts a record while its pid is still the
# watcher's process.
wh_live() { local r; for r in ${WH_ALL:-}; do [ "$(own_pid "${r%%:*}")" = "$r" ] && printf ' %s' "$r"; done; }
wh_reap() {
  local r; for r in $(wh_live); do own_end -TERM "$r"; wait "${r%%:*}" 2>/dev/null; done
  pkill -f "watch-witness.sh .* $(cd "$TMPROOT" && pwd -P)/" 2>/dev/null
}
trap 'wh_reap; cleanup' EXIT
# wh_wait [seconds] -> WH_RC (the hook is ended if it outruns the bound), WH_OUT, WH_ERR
wh_wait() {
  wait_for "${1:-$WH_BOUND}" wp_gone "$WH_PID" || kill "$WH_PID" 2>/dev/null
  wait "$WH_PID" 2>/dev/null; WH_RC=$?
  WH_OUT="$(cat "$TMPROOT/wh.out")"; WH_ERR="$(cat "$TMPROOT/wh.err")"
}
wh_kill() { kill "$WH_PID" 2>/dev/null; wait "$WH_PID" 2>/dev/null; }
# wp_hand <repo> [json fields] [event] -> the hand-over's exit code, its context's act lines, and what else it said: by the
# prompt's own registration, or, for PostToolUse, by the hook every tool call runs
wp_hand() {
  local r="$1" ev="${3:-UserPromptSubmit}"; set -- "${2:-}" "$WH_HOOK" --hand; [ "$ev" = UserPromptSubmit ] || set -- "$1" "$BIONIC_HOOKS_DIR/ruling-push.sh"
  jq -nc --arg s "$SID" --arg c "$r" --arg e "$ev" "{session_id:\$s,cwd:\$c,hook_event_name:\$e$1}" > "$TMPROOT/ha.in"; shift
  ( cd "$r" && exec env -u CLAUDE_CODE_SESSION_ID BIONIC_COUNT="$TMPROOT/ha.count" bash "$@" ) < "$TMPROOT/ha.in" > "$TMPROOT/ha.out" 2> "$TMPROOT/ha.err"
  printf '%s|%s|%s' "$?" "$(jq -r --arg e "$ev" 'select(.hookSpecificOutput.hookEventName == $e) | .hookSpecificOutput.additionalContext' "$TMPROOT/ha.out" | sed -n 's/^- //p' | LC_ALL=C sort)" \
    "$(cat "$TMPROOT/ha.err"; jq -c 'del(.hookSpecificOutput) | select(. != {})' "$TMPROOT/ha.out" 2>&1)"
}
# wh_passes <repo> <n> -> WH_SEEN: how many of <n> passes ran their tick while the hook stayed up.
wh_passes() {
  local n="$2" k i c
  WH_SEEN=0
  for k in $(seq 1 "$n"); do
    c="$(wp_ran "$TMPROOT/wh.count")"; i=0
    while [ "$(wp_ran "$TMPROOT/wh.count")" = "$c" ] && [ "$i" -lt $(( WH_BOUND * 10 )) ]; do sleep 0.1; i=$((i + 1)); done
    [ "$(wp_ran "$TMPROOT/wh.count")" != "$c" ] && kill -0 "$WH_PID" 2>/dev/null || return 0
    WH_SEEN=$((WH_SEEN + 1))
  done
}
wh_rests() { wp_gone "$WH_PID" || { [ $((SECONDS - WH_T0)) -ge 3 ] && pgrep -P "$WH_PID" -fl "^sleep [0-9]+$" | awk -v m="$1" '$3 + 0 >= m { f = 1 } END { exit !f }'; }; }
# wh_up <repo> <n> [interval s, 1] -> WH_SEEN, WH_UP, WH_OUT, WH_ERR: <n> passes, then the watcher up in its interval's sleep.
# Its clock restarts at the last pass, so the sleep it finds is the interval's.
wh_up() {
  wh_passes "$1" "$2"; WH_UP=""; WH_T0=$SECONDS
  wait_for "$WH_BOUND" wh_rests "${3:-1}" && kill -0 "$WH_PID" 2>/dev/null && WH_UP=up
  WH_OUT="$(cat "$TMPROOT/wh.out")"; WH_ERR="$(cat "$TMPROOT/wh.err")"
}
wp_run_shim() { mkdir -p "$TMPROOT/shim"; printf 'sleep 600\n' > "$TMPROOT/shim/booked.sh"; }  # a detached run's stand-in
OW_H="$TMPROOT/ow/hooks"; mkdir -p "$OW_H"; ln -s "$WP_LIB/.." "$OW_H/../scripts"; ln -s "$WH_HOOK" "$OW_H/watch.sh"
# The stub pass: OW_LOG hangs it; OW_REC hands the record to another pid.
cat > "$OW_H/session-poker.sh" <<'EOF'
#!/bin/bash
[ "$1" = tick ] || { echo 1; exit 0; }
[ -z "${BIONIC_COUNT:-}" ] || echo 'tick stub' >> "$BIONIC_COUNT"
[ -z "${OW_LOG:-}" ] || { echo x >> "$OW_LOG"; sleep 30; exit 0; }
[ -z "${OW_REC:-}" ] || printf 'state=watching\npid=1\n' > "$OW_REC"
[ -z "${OW_Q:-}" ] || exit 0
printf 'FILL:T3\tFILL T3 - x\n'; exit 2
EOF
# The watcher's curl is a stub that keeps its arguments, and the notify topic it posts to.
wp_ntfy_stub() {
  mkdir -p "$TMPROOT/nr-bin"; printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s"\n' "$TMPROOT/nr.calls" > "$TMPROOT/nr-bin/curl"
  chmod +x "$TMPROOT/nr-bin/curl"
  channel_on "$WP_CFG" nr-topic
}
