#!/bin/bash
# hooks/watch.sh — the watcher: the tick's pass looped with no model, waking it only by exit code.
# Started async (asyncRewake) on Stop and SessionStart, with WATCH_LIFE_MAX as its timeout. Exit 2
# wakes the model with stderr as its message; nothing else it prints is shown, so the tick's warnings
# are dropped. One a session: the record is the lock (watch_claim).
#
# Each loop: the record still mine and the conversation still this process's, then one
# `session-poker.sh tick --watch` pass, then by its code:
#   wake    -> its line to stderr, record resting woke, exit 2 (the turn's end starts the next watcher);
#              the same lead as the last wake waits out its gap (watch_owed) and is a quiet pass till then
#   wait    -> waits only on the person: record wait=person, sleep the interval, pass again
#   quiet   -> sleep the interval, pass again
#   refused -> record resting refused, exit 0, silent
# A pass that wakes nothing asks doctor for a restart this session needs and wakes on it once
# (told=). No wake leaves before two seconds from the claim: the platform counts a quicker one
# toward its limit of wakes in a row. BIONIC_WATCH_LOOK keeps a pass's look at a run waiting on
# its request alone.
# Before the platform's timeout it ends itself: an agent out, the request open (BIONIC_WATCH_PR) or
# the person waited on wakes once; else it rests. BIONIC_WATCH_DEADLINE (seconds) replaces the span.
#
# By hand: printf '{"session_id":"<sid>","cwd":"<project>","hook_event_name":"SessionStart"}' \
#   | bash <plugin-root>/hooks/watch.sh
# [WALL: tests/watch.test.sh §HOOK, tests/doctor-restart.test.sh §WATCH]

set -u

command -v jq >/dev/null 2>&1 || exit 0
if [ -t 0 ]; then BIONIC_INPUT=""; else BIONIC_INPUT="$(cat)"; fi

BIONIC_LIB_WANT="patrol.sh alive.sh root.sh roots.sh run.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
# A watcher with no library watches nothing and must never wake: it steps aside, as every advisory hook does.
[ -z "$BIONIC_LIB_MISSING" ] || loader_fail_open watch

# shellcheck source=/dev/null
. "$BIONIC_LIB/root.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/run.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/patrol.sh"

W_POKER="$(cd "$_bl_dir" 2>/dev/null && pwd -P)/session-poker.sh"
W_DOCTOR="$BIONIC_LIB/../doctor.sh"

W_SID="$(printf '%s' "$BIONIC_INPUT" | jq -r '.session_id // empty' 2>/dev/null)"
case "$W_SID" in ''|*[!A-Za-z0-9_-]*) exit 0 ;; esac
W_CWD="$(printf '%s' "$BIONIC_INPUT" | jq -r '.cwd // empty' 2>/dev/null)"
[ -n "$W_CWD" ] || W_CWD="${CLAUDE_PROJECT_DIR:-$PWD}"
cd "$W_CWD" 2>/dev/null || exit 0
export CLAUDE_CODE_SESSION_ID="$W_SID"

# A session bionic never engaged gets no watcher and no record: nothing applies until bionic is triggered.
W_ROOT="$(project_root "$PWD")"
W_ROOT="$(cd "$W_ROOT" 2>/dev/null && pwd -P)" || exit 0
engaged_session "$W_ROOT" "$W_SID" || exit 0
[ -d "$W_ROOT/.bionic/tmp" ] && [ ! -L "$W_ROOT/.bionic/tmp" ] || exit 0

watch_claim "$W_ROOT" "$W_SID" "$$" >/dev/null || exit 0

W_BORN="$(date +%s)"
sleep 2 </dev/null >/dev/null 2>&1 &
W_FLOOR=$!
W_SPAN="${BIONIC_WATCH_DEADLINE:-$(( WATCH_LIFE_MAX - WATCH_LIFE_MARGIN ))}"
case "$W_SPAN" in ''|*[!0-9]*) W_SPAN=$(( WATCH_LIFE_MAX - WATCH_LIFE_MARGIN )) ;; esac
# After `/clear` this CLI process holds another conversation, which its own watcher serves.
W_CLI="$(alive_holder "$W_SID" 2>/dev/null)" || W_CLI=""
W_SLEEP=""; W_WAIT=""
W_PR="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-pr.XXXXXX" 2>/dev/null)" || W_PR=""
W_LOOK="$(mktemp "${TMPDIR:-/tmp}/bionic-watch-look.XXXXXX" 2>/dev/null)" || W_LOOK=""
trap 'kill "$W_FLOOR" 2>/dev/null; rm -f ${W_PR:+"$W_PR"} ${W_LOOK:+"$W_LOOK"}' EXIT
trap '[ -z "$W_SLEEP" ] || kill "$W_SLEEP" 2>/dev/null; exit 143' TERM INT HUP

w_rest() { watch_rest "$W_ROOT" "$W_SID" "$$" "$1" >/dev/null 2>&1; exit 0; }
w_wake() {  # <line> [why]
  wait "$W_FLOOR" 2>/dev/null
  watch_rest "$W_ROOT" "$W_SID" "$$" "${2:-woke}" >/dev/null 2>&1
  printf '%s\n' "$1" >&2
  exit "$WATCH_RC_WAKE"
}

# w_restart -> `<classes>|<reloaded-since>` of the restart this session needs, or nothing.
w_restart() {
  bash "$W_DOCTOR" --restart-lines < /dev/null 2>/dev/null \
    | awk -F'\t' -v s="$W_SID" 'NF >= 5 && $2 == s { print $4 "|" $5; exit }'
}
# w_restart_once -> wakes on a restart not yet told; returns when there is none, or it was told.
w_restart_once() {
  local key f line
  key="$(w_restart)"
  [ -n "$key" ] && [ "$key" != "$(watch_told_key "$W_ROOT" "$W_SID")" ] || return 0
  f="$(mktemp "${TMPDIR:-/tmp}/bionic-watch.XXXXXX" 2>/dev/null)" || return 0
  printf 'poker: restart needed — %s\n' "$key" > "$f"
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

  W_LINE="$(BIONIC_WATCH_PR="$W_PR" BIONIC_WATCH_LOOK="$W_LOOK" bash "$W_POKER" tick --watch 2>/dev/null)"
  W_RC=$?
  W_IV="$(bash "$W_POKER" interval --watch 2>/dev/null)" || W_IV="$WATCH_INTERVAL_DEFAULT"
  case "$W_IV" in ''|*[!0-9]*) W_IV="$WATCH_INTERVAL_DEFAULT" ;; esac
  case "$W_RC" in
    "$WATCH_RC_WAKE")
      W_LINE="${W_LINE%%$'\n'*}"
      if watch_owed "$W_ROOT" "$W_SID" "$$" "$W_LINE" "$W_IV" 2>/dev/null; then
        # A full print already names the restart, so it counts as told.
        case "$W_LINE" in
          "bionic watch: restart "*|*"; also restart"|*"; also restart,"*|*", restart"|*", restart,"*)
            W_KEY="$(w_restart)"
            [ -z "$W_KEY" ] || watch_told "$W_ROOT" "$W_SID" "$$" "$W_KEY" >/dev/null 2>&1 ;;
        esac
        w_wake "$W_LINE"
      fi
      # Inside the gap the pass is a quiet one: a restart it held back is still said at once.
      w_restart_once; W_WAIT="" ;;
    "$WATCH_RC_REST") w_restart_once; W_WAIT=person ;;
    "$WATCH_RC_QUIET") w_restart_once; W_WAIT="" ;;
    *) w_rest refused ;;
  esac
  watch_wait "$W_ROOT" "$W_SID" "$$" "$W_WAIT" >/dev/null 2>&1

  if [ $(( $(date +%s) - W_BORN + W_IV )) -ge "$W_SPAN" ]; then
    W_OPEN="$(roster_open_names "$(roster_path "$W_ROOT" "$W_SID")" "$W_ROOT/.bionic/tmp/sweeper-$W_SID.state" "$W_SID")"
    [ -n "$W_OPEN" ] && w_wake "bionic watch: RENEW - the watch has run its day with an agent still out: end this turn; its end starts a new watch"
    [ -z "$W_WAIT" ] || w_wake "bionic watch: RENEW - the watch has run its day waiting on you: end this turn; its end starts a new watch"
    [ -n "$W_PR" ] && [ -s "$W_PR" ] || w_rest limit
    w_wake "bionic watch: RENEW - the watch has run its day with the pull request open: end this turn; its end starts a new watch"
  fi
  sleep "$W_IV" &
  W_SLEEP=$!
  wait "$W_SLEEP" 2>/dev/null
  W_SLEEP=""
done
