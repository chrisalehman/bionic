#!/bin/bash
# hooks/watch.sh — the watcher: the tick's pass looped with no model, waking it only through the session's relay.
# Started async (asyncRewake) on Stop, StopFailure, SessionStart and SubagentStop, with WATCH_LIFE_MAX
# as its timeout. A wake goes to the relay (`--relay`, the plugin's monitor, lib/patrol.sh watch_relay); with none
# that prints it, exit 2 wakes the model with stderr as its message. Nothing else it prints is shown.
# One a session: the record is the lock (watch_claim). A Stop stamps its end before the claim. Once stop.sh beside
# it writes the turn end, an agent's stop pokes a live holder (USR1): it passes now, or at once after the pass under way.
#
# Each loop: the record mine and the conversation this process's, then one
# `session-poker.sh tick --watch` pass; by its code:
#   wake    -> its line to stderr, record resting woke, exit 2; in its gap (watch_owed), quiet; inside WATCH_JOIN of
#              the last wake, the next pass after it wakes
#   wait    -> waits only on the person: record wait=person, sleep the interval, pass again
#   quiet   -> sleep the interval, pass again
#   other   -> `fails=` one more, sleep, pass again; the third in a row wakes FAILED, in its gap
# A pass is a child ended past its limit (WATCH_PASS_MIN; BIONIC_WATCH_PASS_LIMIT seconds), which fails it. A signal
# rests the record `killed`; a watcher the record no longer names never wakes.
# A pass that wakes nothing wakes once on a restart doctor says this session needs
# (told=). No wake is under 2 s: the platform caps quick wakes.
# BIONIC_WATCH_LOOK keeps a pass's look at a run waiting on its request alone.
# Before the platform's timeout it ends itself: an agent out or the request open (BIONIC_WATCH_PR) wakes once; else it
# rests. BIONIC_WATCH_DEADLINE (seconds) replaces the span.
#
# By hand: printf '{"session_id":"<sid>","cwd":"<project>","hook_event_name":"SessionStart"}' \
#   | bash <plugin-root>/hooks/watch.sh
# [WALL: tests/watch.test.sh §HOOK, tests/doctor-restart.test.sh §WATCH]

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
# The relay never ends while its session lives: a monitor's end costs the session a turn.
if [ "${1:-}" = --relay ]; then
  [ -n "$BIONIC_LIB_MISSING" ] || ! watch_relay "${CLAUDE_PID:-}" || exit 0
  while :; do sleep 3600; done
fi

command -v jq >/dev/null 2>&1 || exit 0
if [ -t 0 ]; then BIONIC_INPUT=""; else BIONIC_INPUT="$(cat)"; fi
# With no library the watcher steps aside and never wakes, as every advisory hook does.
[ -z "$BIONIC_LIB_MISSING" ] || loader_fail_open watch

W_POKER="$(cd "$_bl_dir" 2>/dev/null && pwd -P)/session-poker.sh"
W_DOCTOR="$BIONIC_LIB/../doctor.sh"

W_SID="$(printf '%s' "$BIONIC_INPUT" | jq -r '[.hook_event_name // "", .session_id // ""] | @tsv' 2>/dev/null)"
W_EV="${W_SID%%$'\t'*}"; W_SID="${W_SID#*$'\t'}"
case "$W_SID" in ''|*[!A-Za-z0-9_-]*) exit 0 ;; esac
W_CWD="$(printf '%s' "$BIONIC_INPUT" | jq -r '.cwd // empty' 2>/dev/null)"
[ -n "$W_CWD" ] || W_CWD="${CLAUDE_PROJECT_DIR:-$PWD}"
cd "$W_CWD" 2>/dev/null || exit 0
export CLAUDE_CODE_SESSION_ID="$W_SID"

# A session bionic never engaged gets no watcher and no record.
W_ROOT="$(project_root "$PWD")"
W_ROOT="$(cd "$W_ROOT" 2>/dev/null && pwd -P)" || exit 0
engaged_session "$W_ROOT" "$W_SID" || [ -f "$W_ROOT/$(close_account "$W_SID")" ] || exit 0
[ -d "$W_ROOT/.bionic/tmp" ] && [ ! -L "$W_ROOT/.bionic/tmp" ] || exit 0

W_BORN="$(date +%s)"
[ "$W_EV" != Stop ] || watch_turn_end "$W_ROOT" "$W_SID" "$W_BORN"
W_SLEEP=""; W_POKED=""
trap 'W_POKED=1; W_HIT=1; [ -z "$W_SLEEP" ] || [ -n "${W_JOIN:-}" ] || kill "$W_SLEEP" 2>/dev/null' USR1
if [ "$W_EV" = SubagentStop ]; then
  W_AID="$(printf '%s' "$BIONIC_INPUT" | jq -r '.agent_id // empty' 2>/dev/null)"; W_P="$(epoch_iso $(( W_BORN - WATCH_POKE_WAIT )))"
  until [ -z "$W_AID" ] || [ $(( $(date +%s) - W_BORN )) -ge "$WATCH_POKE_WAIT" ] || roster_turn_ends "$(roster_path "$W_ROOT" "$W_SID")" \
    | awk -F'\t' -v a="$W_AID" -v s="$W_P" '$2 == a && $3 >= s { f = 1 } END { exit !f }'; do sleep 1; done
fi
watch_claim "$W_ROOT" "$W_SID" "$$" >/dev/null
case "$?$W_EV" in 0*) ;; 1SubagentStop) watch_poke "$W_ROOT" "$W_SID"; exit 0 ;; *) exit 0 ;; esac

if [ -f "$_bl_dir/watch-witness.sh" ]; then
  nohup bash "$_bl_dir/watch-witness.sh" "$BIONIC_LIB" "$W_ROOT" "$W_SID" "$$" "$W_BORN" </dev/null >/dev/null 2>&1 &
fi
sleep 2 </dev/null >/dev/null 2>&1 &
W_FLOOR=$!
W_SPAN="${BIONIC_WATCH_DEADLINE:-$(( WATCH_LIFE_MAX - WATCH_LIFE_MARGIN ))}"
case "$W_SPAN" in ''|*[!0-9]*) W_SPAN=$(( WATCH_LIFE_MAX - WATCH_LIFE_MARGIN )) ;; esac
W_CLI="$(alive_holder "$W_SID" 2>/dev/null)" || W_CLI=""
W_WAIT=""; W_PASS=""; W_JOINED=""
W_PR="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-pr.XXXXXX" 2>/dev/null)" || W_PR=""
W_LOOK="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-look.XXXXXX" 2>/dev/null)" || W_LOOK=""
W_PO="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-out.XXXXXX" 2>/dev/null)" || W_PO=/dev/null
W_PE="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-err.XXXXXX" 2>/dev/null)" || W_PE=/dev/null
trap 'kill "$W_FLOOR" 2>/dev/null; rm -f ${W_PR:+"$W_PR"} ${W_LOOK:+"$W_LOOK"}; [ "$W_PO" = /dev/null ] || rm -f "$W_PO"; [ "$W_PE" = /dev/null ] || rm -f "$W_PE"' EXIT
# The pass runs in its own group: the ending signal is passed on here.
trap '[ -z "$W_SLEEP" ] || kill "$W_SLEEP" 2>/dev/null
  [ -z "$W_PASS" ] || for W_P in $(pgrep -P "$W_PASS" 2>/dev/null); do _detect_bound_kill "$W_P"; done
  watch_rest "$W_ROOT" "$W_SID" "$$" killed >/dev/null 2>&1; exit 143' TERM INT HUP

w_rest() { watch_rest "$W_ROOT" "$W_SID" "$$" "$1" >/dev/null 2>&1; exit 0; }
w_wait() {
  W_GOT=""
  while [ -z "$W_GOT" ]; do W_HIT=""; wait "$1" 2>/dev/null; W_GOT=$?; [ -z "$W_HIT" ] || [ "$W_GOT" -le 128 ] || W_GOT=""; done
}
w_wake() {  # <line> [why]
  w_wait "$W_FLOOR"
  watch_holds "$W_ROOT" "$W_SID" "$$" || exit 0
  watch_rest "$W_ROOT" "$W_SID" "$$" "${2:-woke}" >/dev/null 2>&1
  [ -z "$W_CLI" ] || ! watch_relay_hand "$W_CLI" "$1" || exit 0
  printf '%s\n' "$1" >&2
  exit "$WATCH_RC_WAKE"
}

# w_failed <n> -> the FAILED line, with the pass's first error line.
w_failed() {
  local e
  if [ "$W_RC" = 124 ]; then e="ran past its limit of ${W_LIM}s"; else e="$(head -n 1 "$W_PE" 2>/dev/null)"; fi
  e="bionic watch: FAILED - the pass failed $1 times: $(printf '%s' "${e:-exit $W_RC}" | LC_ALL=C tr -c ' -~' '?')"
  [ "${#e}" -le "$WATCH_LINE_MAX" ] || { e="${e:0:$(( WATCH_LINE_MAX - 2 ))}"; e="${e% *}..."; }
  printf '%s\n' "$e"
}

# w_restart -> `<classes>|<reloaded-since>` of the restart this session needs, or nothing.
w_restart() {
  bash "$W_DOCTOR" --restart-lines < /dev/null 2>/dev/null \
    | awk -F'\t' -v s="$W_SID" 'NF >= 5 && $2 == s { print $4 "|" $5; exit }'
}
# w_restart_once -> wakes on a restart not yet told; else returns.
w_restart_once() {
  local key f line
  key="$(w_restart)"
  [ -n "$key" ] && [ "$key" != "$(watch_told_key "$W_ROOT" "$W_SID")" ] || return 0
  f="$(mktemp "${TMPDIR:-/tmp}/bionic-watch.XXXXXX" 2>/dev/null)" || return 0
  watch_owe "$f" restart "" "$WATCH_RESTART_ACT"
  line="$(watch_wake_line "$f")"; rm -f "$f"
  [ -n "$line" ] || return 0
  watch_told "$W_ROOT" "$W_SID" "$$" "$key" >/dev/null 2>&1
  w_wake "$line"
}

while :; do
  watch_holds "$W_ROOT" "$W_SID" "$$" || exit 0
  if [ -n "$W_CLI" ]; then
    W_NOW="$(alive_current "$W_CLI" 2>/dev/null)" || W_NOW=""
    [ -z "$W_NOW" ] || [ "$W_NOW" = "$W_SID" ] || w_rest cleared
  fi

  W_IV="$(bash "$W_POKER" interval --watch 2>/dev/null)" || W_IV="$WATCH_INTERVAL_DEFAULT"
  case "$W_IV" in ''|*[!0-9]*) W_IV="$WATCH_INTERVAL_DEFAULT" ;; esac
  W_LIM=$(( W_IV * 3 )); [ "$W_LIM" -ge "$WATCH_PASS_MIN" ] || W_LIM="$WATCH_PASS_MIN"
  case "${BIONIC_WATCH_PASS_LIMIT:-}" in ''|*[!0-9]*) ;; *) W_LIM="$BIONIC_WATCH_PASS_LIMIT" ;; esac
  W_T0=$SECONDS; W_POKED=""
  detect_bounded "$W_LIM" env BIONIC_WATCH_KEYS=1 BIONIC_WATCH_PR="$W_PR" BIONIC_WATCH_LOOK="$W_LOOK" bash "$W_POKER" tick --watch \
    >| "$W_PO" 2>| "$W_PE" &
  W_PASS=$!; w_wait "$W_PASS"; W_RC=$W_GOT; W_PASS=""
  W_TOOK=$(( SECONDS - W_T0 ))
  watch_pass "$W_ROOT" "$W_SID" "$$" "$(date +%s)" "$W_TOOK" "$W_IV" >/dev/null 2>&1
  W_LINE="$(cat "$W_PO")"
  case "$W_RC" in "$WATCH_RC_WAKE"|"$WATCH_RC_REST"|"$WATCH_RC_QUIET") watch_fails "$W_ROOT" "$W_SID" "$$" >/dev/null 2>&1 ;; esac
  W_JOIN=""
  case "$W_RC" in
    "$WATCH_RC_WAKE")
      W_KEYS="$(sed -n 2p "$W_PO")"; W_LINE="${W_LINE%%$'\n'*}"
      if watch_owed "$W_ROOT" "$W_SID" "$$" "$W_KEYS" "$W_IV" "$W_LINE" 2>/dev/null || [ -n "$W_JOINED" ]; then
        if [ -z "$W_JOINED" ] && W_JOIN="$(watch_join_left "$W_ROOT" "$W_SID")"; then W_JOINED=1
        else
          case " $W_KEYS " in
            *" restart: "*)
              W_KEY="$(w_restart)"
              [ -z "$W_KEY" ] || watch_told "$W_ROOT" "$W_SID" "$$" "$W_KEY" >/dev/null 2>&1 ;;
          esac
          w_wake "$W_LINE"
        fi
      fi
      [ -n "$W_JOIN" ] || w_restart_once; W_WAIT="" ;;
    "$WATCH_RC_REST"|"$WATCH_RC_QUIET")
      watch_owed "$W_ROOT" "$W_SID" "$$" "" "$W_IV" 2>/dev/null
      engaged_session "$W_ROOT" "$W_SID" || w_rest delivered
      w_restart_once; W_WAIT=""; [ "$W_RC" != "$WATCH_RC_REST" ] || W_WAIT=person ;;
    *)
      W_N="$(watch_fails "$W_ROOT" "$W_SID" "$$" +)" || W_N=0
      if [ "$W_N" -ge "$WATCH_FAILS_WAKE" ]; then
        W_LINE="$(w_failed "$W_N")"
        ! watch_owed "$W_ROOT" "$W_SID" "$$" FAILED: "$W_IV" 2>/dev/null || w_wake "$W_LINE"
      fi
      W_WAIT="" ;;
  esac
  [ -n "$W_JOIN" ] || W_JOINED=""
  watch_wait "$W_ROOT" "$W_SID" "$$" "$W_WAIT" >/dev/null 2>&1

  if [ $(( $(date +%s) - W_BORN + W_IV )) -ge "$W_SPAN" ]; then
    W_OPEN="$(roster_open_names "$(roster_path "$W_ROOT" "$W_SID")" "$W_ROOT/.bionic/tmp/sweeper-$W_SID.state" "$W_SID")"
    [ -n "$W_OPEN" ] && w_wake "bionic watch: RENEW - the watch has run its day with an agent still out: end this turn; its end starts a new watch"
    [ -n "$W_PR" ] && [ -s "$W_PR" ] || w_rest limit
    w_wake "bionic watch: RENEW - the watch has run its day with the pull request open: end this turn; its end starts a new watch"
  fi
  W_REST="$W_IV"; [ "$W_RC" = 124 ] || [ "$W_TOOK" -le "$W_REST" ] || W_REST="$W_TOOK"
  [ -z "$W_JOIN" ] || W_REST="$W_JOIN"
  sleep "$W_REST" &
  W_SLEEP=$!
  [ -z "$W_POKED" ] || [ -n "$W_JOIN" ] || kill "$W_SLEEP" 2>/dev/null
  w_wait "$W_SLEEP"
  W_SLEEP=""
done
