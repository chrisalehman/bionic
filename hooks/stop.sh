#!/bin/bash
# hooks/stop.sh — the turn's end, one process for Stop, SubagentStop and PreToolUse of TaskStop.
# Stop runs lib/stop.sh's four verdicts, composed by lib/fold.sh's one rule.
# An agent's own stop is judged the same only in a session `stop_agent_armed` calls armed;
# TaskStop by `stop_guard`. Any other tool passes before anything loads.
#
# [WALL: tests/stop.test.sh]

set -uo pipefail

# The payload is read first, since the event decides what loads. A terminal on stdin is a hand run.
if [ -t 0 ]; then BIONIC_INPUT=""; else BIONIC_INPUT="$(cat)"; fi
_st_jq() { printf '%s' "$BIONIC_INPUT" | jq -r "$1 // empty" 2>/dev/null; }
ST_NOTHING=""; [ -n "$BIONIC_INPUT" ] || ST_NOTHING=1
EVENT=$(_st_jq .hook_event_name) || ST_NOTHING=1
case "$EVENT" in
  PreToolUse)   [ "$(_st_jq .tool_name)" = "TaskStop" ] || exit 0 ;;
  SubagentStop) [ -n "$(_st_jq .agent_id)" ] || exit 0 ;;
esac

BIONIC_LIB_WANT="context.sh fill.sh fold.sh observe.sh patrol.sh refuse.sh root.sh roots.sh roster.sh run.sh session.sh stop.sh worktree.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
# A missing library refuses only a first stop, so the turn can still end; an agent's stop it cannot
# check is refused outright.
if [ -n "$BIONIC_LIB_MISSING" ]; then
  [ "$EVENT" = "PreToolUse" ] || [ "$(printf '%s' "$BIONIC_INPUT" | jq -r '.stop_hook_active' 2>/dev/null)" = "false" ] || exit 0
  loader_fail_closed "stop"
fi
# shellcheck source=/dev/null
. "$BIONIC_LIB/context.sh"
bionic_engaged_raw || exit 0
# shellcheck source=/dev/null
. "$BIONIC_LIB/refuse.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/roster.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/run.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/session.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/worktree.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/fold.sh"
# fill.sh and patrol.sh are wanted, not only sourced, so a partial library refuses the stop.
# shellcheck source=/dev/null
. "$BIONIC_LIB/fill.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/patrol.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/roots.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/observe.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/stop.sh"

# Nothing to read refuses a first stop only, so a turn without jq can still end.
if [ -n "$ST_NOTHING" ]; then
  _st_re='"stop_hook_active"[[:space:]]*:[[:space:]]*true'
  [[ $BIONIC_INPUT =~ $_st_re ]] && exit 0
  bionic_nothing_to_read stop; exit $?
fi

# The run verdict's plan scan is costly, so only a turn's end asks for it.
[ "$EVENT" = "PreToolUse" ] || BIONIC_CONTEXT_WANT_RUN=1

bionic_context 2>/dev/null || exit 0

# A start without its checks (`start-unchecked/v1|event=start`) has no roster row: its agent's stop is recorded beside it,
# keyed by the id, as the end the tick reads. Any other stop reads the roster once and writes nothing.
stop_start_end() {
  local id roster
  id="$(_st_jq .agent_id)"
  case "$id" in ''|*[!A-Za-z0-9_.@-]*) return 0 ;; esac
  [ -d "${BIONIC_ROOT:-}" ] && [ ! -L "$BIONIC_ROOT/.bionic" ] && [ ! -L "$BIONIC_ROOT/.bionic/tmp" ] || return 0
  roster="$(roster_path "$BIONIC_ROOT" "$BIONIC_SID")" && [ -f "$roster" ] && [ ! -L "$roster" ] || return 0
  case $'\n'"$(/usr/bin/grep -F "|agent_id=$id|" "$roster" 2>/dev/null)" in *$'\n''start-unchecked/v1|event=start|'*) ;; *) return 0 ;; esac
  printf 'start-unchecked/v1|event=end|at=%s|session=%s|agent_id=%s\n' "$(iso_now)" "$BIONIC_SID" "$id" >> "$roster" 2>/dev/null
  return 0
}

case "$EVENT" in
  PreToolUse)   stop_guard "${_STOP_HOOK_DIR_ABS:-$_STOP_HOOK_DIR_RAW}"; exit $? ;;
  SubagentStop) stop_start_end; stop_agent_armed || exit 0 ;;
esac

stop_late_arm "$EVENT"
# Before any check, so an end that is killed in its first one is counted.
stop_begin "$EVENT" 2>/dev/null
# One fold for the whole turn end; its directory holds the file the checks are timed through.
if bionic_need proof.sh proof_hold_begin && proof_hold_begin; then
  trap 'proof_hold_end; bionic_deadline_stop' EXIT
  { : > "$BIONIC_HELD/steps"; } 2>/dev/null && BIONIC_STEP_FILE="$BIONIC_HELD/steps"
fi

# Before the guard, the re-entry included: it is the one that sees the launches made in answer to a refusal.
bionic_step stop_fill_ledger "$EVENT" 2>/dev/null

# A re-entry passes; an agent's is recorded by the landing arm.
if [ "$(bionic_jq .stop_hook_active)" = "true" ]; then
  _st_rc=0
  [ "$EVENT" != SubagentStop ] || { bionic_fold "$EVENT" stop_landing_gate; _st_rc=$?; }
else
  bionic_fold "$EVENT" \
    stop_context_spend \
    stop_landing_gate \
    stop_patrol_duties \
    stop_patrol_revive
  _st_rc=$?
fi
bionic_deadline_disarm
# Nothing is asked after this, so the hold ends first and the line has no held answer to drop.
! declare -F proof_hold_end >/dev/null 2>&1 || proof_hold_end
stop_end "$EVENT"
exit $_st_rc
