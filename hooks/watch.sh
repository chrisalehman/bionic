#!/bin/bash
# hooks/watch.sh — the watcher: the tick's pass looped with no model. It says nothing: what is owed goes on the
# session's list, and `--hand` gives that list to the orchestrator's own turn, where the person does not see it.
# Started async on Stop, StopFailure, SessionStart and SubagentStop, so no exit code or output of it reaches the chat.
# One a session: the record is the lock (watch_claim). A turn's end is stamped before the claim. Once stop.sh beside
# it writes the turn end, an agent's stop pokes a live holder (USR1): it passes now, or at once after the pass under way.
#
# Each loop: the record mine, the CLI alive and the conversation this process's, then one
# `session-poker.sh tick --watch` pass; by its code:
#   owed    -> the acts on the record (watch_owed); a minute on, a turn asked for if none is under way (watch_ask);
#              sleep the rest of the interval, pass again
#   wait    -> waits only on the person: record wait=person, sleep the interval, pass again
#   quiet   -> sleep the interval, pass again
#   other   -> `fails=` one more, sleep, pass again; the third in a row puts FAILED on the list
# It ends when the conversation is cleared, the session's run is delivered or the CLI is gone.
# A pass is a child ended past its limit (WATCH_PASS_MIN; BIONIC_WATCH_PASS_LIMIT seconds), which fails it. A signal
# rests the record `killed`. BIONIC_WATCH_LOOK keeps a pass's look at a run waiting on its request alone.
#
# `--hand` answers UserPromptSubmit, and ruling-push.sh runs it after a tool call of the orchestrator's: a turn that an
# agent's end starts carries no prompt. It runs no pass; an act handed is not handed again inside its gap (watch_hand).
#
# By hand: printf '{"session_id":"<sid>","cwd":"<project>","hook_event_name":"SessionStart"}' \
#   | bash <plugin-root>/hooks/watch.sh
# [WALL: tests/watch-hook.test.sh §HOOK §HAND, tests/doctor-restart.test.sh §WATCH]

set -u

BIONIC_LIB_WANT="patrol.sh alive.sh root.sh roots.sh run.sh detect.sh owed.sh notify.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
if [ -z "$BIONIC_LIB_MISSING" ]; then
  # shellcheck source=/dev/null
  . "$BIONIC_LIB/root.sh"
  # shellcheck source=/dev/null
  . "$BIONIC_LIB/run.sh"
  # shellcheck source=/dev/null
  . "$BIONIC_LIB/patrol.sh"
  # shellcheck source=/dev/null
  . "$BIONIC_LIB/detect.sh"
fi

command -v jq >/dev/null 2>&1 || exit 0
if [ -t 0 ]; then BIONIC_INPUT=""; else BIONIC_INPUT="$(cat)"; fi
# With no library the watcher steps aside, as every advisory hook does.
[ -z "$BIONIC_LIB_MISSING" ] || loader_fail_open watch

W_POKER="$(cd "$_bl_dir" 2>/dev/null && pwd -P)/session-poker.sh"

IFS='|' read -r W_EV W_SID W_AID W_CWD <<< "$(printf '%s' "$BIONIC_INPUT" \
  | jq -r '[.hook_event_name, .session_id, .agent_id, .cwd] | map(. // "") | join("|")' 2>/dev/null)"
# An agent's own call is owed nothing.
[ "${1:-}" != --hand ] || [ -z "$W_AID" ] || exit 0
case "$W_SID" in ''|*[!A-Za-z0-9_-]*) exit 0 ;; esac
[ -n "$W_CWD" ] || W_CWD="${CLAUDE_PROJECT_DIR:-$PWD}"
cd "$W_CWD" 2>/dev/null || exit 0
export CLAUDE_CODE_SESSION_ID="$W_SID"

# A session bionic never engaged gets no watcher and no record.
W_ROOT="$(project_root "$PWD")"
W_ROOT="$(cd "$W_ROOT" 2>/dev/null && pwd -P)" || exit 0
engaged_session "$W_ROOT" "$W_SID" || exit 0
[ -d "$W_ROOT/.bionic/tmp" ] && [ ! -L "$W_ROOT/.bionic/tmp" ] || exit 0

if [ "${1:-}" = --hand ]; then
  # Two calls of one turn end together: the second finds the first at it, and leaves it the list.
  tick_run_claim "$W_ROOT" "hand-$W_SID" "$$" >/dev/null
  [ "$?" != 1 ] || exit 0
  trap 'tick_run_release "$W_ROOT" "hand-$W_SID" "$$"' EXIT
  W_ACTS="$(watch_hand "$W_ROOT" "$W_SID")" || exit 0
  jq -nc --arg e "$W_EV" --arg c "bionic: owed on this run. The person does not see this. Do each act; session-poker.sh is $W_POKER
$W_ACTS" '{hookSpecificOutput: {hookEventName: $e, additionalContext: $c}}'
  exit 0
fi

W_BORN="$(date +%s)"
case "$W_EV" in Stop|StopFailure) watch_turn_end "$W_ROOT" "$W_SID" "$W_BORN" ;; esac
W_SLEEP=""; W_POKED=""
trap 'W_POKED=1; W_HIT=1; [ -z "$W_SLEEP" ] || kill "$W_SLEEP" 2>/dev/null' USR1
if [ "$W_EV" = SubagentStop ]; then
  W_P="$(epoch_iso $(( W_BORN - WATCH_POKE_WAIT )))"
  until [ -z "$W_AID" ] || [ $(( $(date +%s) - W_BORN )) -ge "$WATCH_POKE_WAIT" ] || roster_turn_ends "$(roster_path "$W_ROOT" "$W_SID")" \
    | awk -F'\t' -v a="$W_AID" -v s="$W_P" '$2 == a && $3 >= s { f = 1 } END { exit !f }'; do sleep 1; done
fi
watch_claim "$W_ROOT" "$W_SID" "$$" >/dev/null
case "$?$W_EV" in 0*) ;; 1SubagentStop) watch_poke "$W_ROOT" "$W_SID"; exit 0 ;; *) exit 0 ;; esac

if [ -f "$_bl_dir/watch-witness.sh" ]; then
  nohup bash "$_bl_dir/watch-witness.sh" "$BIONIC_LIB" "$W_ROOT" "$W_SID" "$$" </dev/null >/dev/null 2>&1 &
fi
W_CLI="$(alive_holder "$W_SID" 2>/dev/null)" || W_CLI=""
W_PASS=""
W_LOOK="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-look.XXXXXX" 2>/dev/null)" || W_LOOK=""
W_PO="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-out.XXXXXX" 2>/dev/null)" || W_PO=/dev/null
W_PE="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-err.XXXXXX" 2>/dev/null)" || W_PE=/dev/null
trap 'rm -f ${W_LOOK:+"$W_LOOK"}; [ "$W_PO" = /dev/null ] || rm -f "$W_PO"; [ "$W_PE" = /dev/null ] || rm -f "$W_PE"' EXIT
# The pass runs in its own group: the ending signal is passed on here.
trap '[ -z "$W_SLEEP" ] || kill "$W_SLEEP" 2>/dev/null
  [ -z "$W_PASS" ] || for W_P in $(pgrep -P "$W_PASS" 2>/dev/null); do _detect_bound_kill "$W_P"; done
  watch_rest "$W_ROOT" "$W_SID" "$$" killed >/dev/null 2>&1; exit 143' TERM INT HUP

w_rest() { watch_rest "$W_ROOT" "$W_SID" "$$" "$1" >/dev/null 2>&1; exit 0; }
w_wait() {
  W_GOT=""
  while [ -z "$W_GOT" ]; do W_HIT=""; wait "$1" 2>/dev/null; W_GOT=$?; [ -z "$W_HIT" ] || [ "$W_GOT" -le 128 ] || W_GOT=""; done
}

# w_sleep <seconds> -> slept, or poked. A poke already here starts no sleep: a child still forking can lose its kill.
w_sleep() {
  [ -z "$W_POKED" ] || return 0
  sleep "$1" &
  W_SLEEP=$!
  [ -z "$W_POKED" ] || kill "$W_SLEEP" 2>/dev/null
  w_wait "$W_SLEEP"
  W_SLEEP=""
}

# w_failed <n> -> FAILED on the owed list, once, with the pass's first error line.
w_failed() {
  local e l
  l="$(watch_owed_list "$W_ROOT" "$W_SID")"
  if ! /usr/bin/grep -qs '^FAILED' "$l"; then
    if [ "$W_RC" = 124 ]; then e="ran past its limit of ${W_LIM}s"; else e="$(head -n 1 "$W_PE" 2>/dev/null)"; fi
    e="$(printf '%s' "${e:-exit $W_RC}" | LC_ALL=C tr -c ' -~' '?')"
    watch_owe "$l" FAILED pass "run session-poker.sh tick: the watcher's pass failed $1 times: ${e:0:300}"
  fi
  watch_owed "$W_ROOT" "$W_SID" "$$" "$(watch_owed_acts "$l")"
}

while :; do
  watch_holds "$W_ROOT" "$W_SID" "$$" || exit 0
  kill -0 "${W_CLI:-$PPID}" 2>/dev/null || w_rest gone
  if [ -n "$W_CLI" ]; then
    W_NOW="$(alive_current "$W_CLI" 2>/dev/null)" || W_NOW=""
    [ -z "$W_NOW" ] || [ "$W_NOW" = "$W_SID" ] || w_rest cleared
  fi

  W_IV="$(bash "$W_POKER" interval --watch 2>/dev/null)" || W_IV="$WATCH_INTERVAL_DEFAULT"
  case "$W_IV" in ''|*[!0-9]*) W_IV="$WATCH_INTERVAL_DEFAULT" ;; esac
  W_LIM=$(( W_IV * 3 )); [ "$W_LIM" -ge "$WATCH_PASS_MIN" ] || W_LIM="$WATCH_PASS_MIN"
  case "${BIONIC_WATCH_PASS_LIMIT:-}" in ''|*[!0-9]*) ;; *) W_LIM="$BIONIC_WATCH_PASS_LIMIT" ;; esac
  W_T0=$SECONDS; W_POKED=""
  detect_bounded "$W_LIM" env BIONIC_WATCH_LOOK="$W_LOOK" bash "$W_POKER" tick --watch \
    >| "$W_PO" 2>| "$W_PE" &
  W_PASS=$!; w_wait "$W_PASS"; W_RC=$W_GOT; W_PASS=""
  W_TOOK=$(( SECONDS - W_T0 ))
  engaged_session "$W_ROOT" "$W_SID" || w_rest delivered
  W_WAIT=""
  case "$W_RC" in
    "$WATCH_RC_OWED"|"$WATCH_RC_REST"|"$WATCH_RC_QUIET")
      watch_fails "$W_ROOT" "$W_SID" "$$" >/dev/null 2>&1
      W_ACTS=""; [ "$W_RC" != "$WATCH_RC_OWED" ] || W_ACTS="$(cat "$W_PO")"
      watch_owed "$W_ROOT" "$W_SID" "$$" "$W_ACTS" 2>/dev/null
      [ "$W_RC" != "$WATCH_RC_REST" ] || W_WAIT=person ;;
    *)
      W_N="$(watch_fails "$W_ROOT" "$W_SID" "$$" +)" || W_N=0
      [ "$W_N" -lt "$WATCH_FAILS_OWED" ] || w_failed "$W_N" 2>/dev/null ;;
  esac
  watch_pass "$W_ROOT" "$W_SID" "$$" "$(date +%s)" "$W_TOOK" "$W_IV" >/dev/null 2>&1
  watch_wait "$W_ROOT" "$W_SID" "$$" "$W_WAIT" >/dev/null 2>&1

  W_REST="$W_IV"; [ "$W_RC" = 124 ] || [ "$W_TOOK" -le "$W_REST" ] || W_REST="$W_TOOK"
  # What this pass named is asked for once the join is over, not a pass later; an agent's end meanwhile is passed over first.
  if [ "$W_RC" = "$WATCH_RC_OWED" ] && [ "$W_REST" -gt "$WATCH_JOIN" ]; then
    w_sleep "$WATCH_JOIN"; W_REST=$(( W_REST - WATCH_JOIN ))
  fi
  [ -n "$W_POKED" ] || watch_ask "$W_ROOT" "$W_SID" "$$" >/dev/null 2>&1
  w_sleep "$W_REST"
done
