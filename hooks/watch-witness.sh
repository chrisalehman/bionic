#!/bin/bash
# hooks/watch-witness.sh <root> <sid> <watcher pid> <claim epoch> — started detached by hooks/watch.sh at its claim.
# Once its watcher is gone it phones once, through lib/owed.sh, when that watcher woke and no watcher claimed the
# record within WATCH_WITNESS_LIMIT, or when it ended with no rest. It never wakes and starts nothing.
# BIONIC_WATCH_WITNESS_LIMIT (seconds) replaces the limit. [WALL: tests/watch.test.sh §WITNESS]

set -u

BIONIC_LIB_WANT="patrol.sh alive.sh owed.sh"
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
[ -z "$BIONIC_LIB_MISSING" ] || loader_fail_open watch-witness

# shellcheck source=/dev/null
. "$BIONIC_LIB/patrol.sh"
# shellcheck source=/dev/null
. "$BIONIC_LIB/owed.sh"

W_ROOT="${1:-}"; W_SID="${2:-}"; W_PID="${3:-}"; W_BORN="${4:-}"
case "$W_PID$W_BORN" in ''|*[!0-9]*) exit 0 ;; esac
cd "$W_ROOT" 2>/dev/null || exit 0
W_START="$(alive_since "$W_PID")"
[ -n "$W_START" ] || exit 0
W_LIMIT="${BIONIC_WATCH_WITNESS_LIMIT:-$WATCH_WITNESS_LIMIT}"
case "$W_LIMIT" in ''|*[!0-9]*) W_LIMIT="$WATCH_WITNESS_LIMIT" ;; esac
W_POLL=$(( W_LIMIT / 60 )); [ "$W_POLL" -ge 1 ] || W_POLL=1; [ "$W_POLL" -le 10 ] || W_POLL=10

while alive_run "$W_PID" "$W_START"; do
  [ -d "$W_ROOT/.bionic/tmp" ] || exit 0
  sleep "$W_POLL"
done

w_phone() {  # <title> <body> -> one ask opened, sent and closed, as a notice on the run's ledger
  local key="watch:$W_SID"
  notify_declared || return 0
  export OWED_ROOT="$W_ROOT" OWED_SID="$W_SID"
  owed_open "$key" "$1" "$2" || return 0
  owed_send watch:
  owed_close "$key" witness
}
W_RUN="$(reader_slug "$(session_plan "$W_ROOT" "$W_SID" 2>/dev/null)" 2>/dev/null)" || W_RUN="session $W_SID"

W_SAW="$(watch_witness "$W_ROOT" "$W_SID" "$W_PID")"
case "$W_SAW" in
  woke\ *)
    W_END=$(( $(date +%s) + W_LIMIT ))
    while [ "$(date +%s)" -lt "$W_END" ]; do
      sleep "$W_POLL"
      [ "$(watch_witness "$W_ROOT" "$W_SID" "$W_PID")" = "$W_SAW" ] || exit 0
    done
    set -- $W_SAW
    W_ACT="a wake"
    [ "$3" = - ] || [ "$3" -lt "$W_BORN" ] || { W_ACT="${4//[:,]/ }"; W_ACT="${W_ACT% }"; }
    w_phone "watch: $W_RUN woke, no watcher after" \
      "bionic watch: $W_RUN woke the session for $W_ACT and no watcher has claimed the run in $(( W_LIMIT / 60 )) min: look at the session" ;;
  gone)
    w_phone "watch: $W_RUN loop gone" \
      "bionic watch: $W_RUN: the watcher ended with no rest, so the loop is gone: look at the session" ;;
esac
exit 0
