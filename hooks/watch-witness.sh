#!/bin/bash
# hooks/watch-witness.sh <lib> <root> <sid> <watcher pid> <claim epoch> — started detached by watch.sh at its claim,
# with the library it loaded. Once its watcher is gone it phones once when that watcher woke and no watcher claimed the
# record within WATCH_WITNESS_LIMIT, or when it ended with no rest. It never wakes and starts nothing.
# BIONIC_WATCH_WITNESS_LIMIT replaces the limit; BIONIC_COUNT counts looks. [WALL: tests/watch.test.sh §WITNESS]

set -u

BIONIC_LIB="${1:-}"; W_ROOT="${2:-}"; W_SID="${3:-}"; W_PID="${4:-}"; W_BORN="${5:-}"
case "$W_PID$W_BORN" in ''|*[!0-9]*) exit 0 ;; esac
# shellcheck source=/dev/null
. "$BIONIC_LIB/patrol.sh" && . "$BIONIC_LIB/owed.sh" || exit 0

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

w_phone() {  # <title> <body> -> an ask opened, sent and closed
  local key="watch:$W_SID"
  notify_declared || return 0
  export OWED_ROOT="$W_ROOT" OWED_SID="$W_SID"
  owed_open "$key" "$1" "$2" || return 0
  owed_send watch:
  owed_close "$key" witness
}
W_RUN="$(reader_slug "$(session_plan "$W_ROOT" "$W_SID" 2>/dev/null)" 2>/dev/null)" || W_RUN="session $W_SID"

w_saw() { watch_witness "$W_ROOT" "$W_SID" "$W_PID"; [ -z "${BIONIC_COUNT:-}" ] || echo "check watch_witness $W_PID" >>"$BIONIC_COUNT"; }
W_SAW="$(w_saw)"
case "$W_SAW" in
  woke\ *)
    W_END=$(( $(date +%s) + W_LIMIT ))
    while [ "$(date +%s)" -lt "$W_END" ]; do
      sleep "$W_POLL"
      [ "$(w_saw)" = "$W_SAW" ] || exit 0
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
