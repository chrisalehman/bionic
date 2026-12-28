#!/bin/bash
# hooks/watch-witness.sh <lib> <root> <sid> <watcher pid> — started detached by watch.sh at its claim.
# Once its watcher is gone it phones once when that watcher ended with no rest. It starts nothing.
# BIONIC_WATCH_WITNESS_POLL replaces its poll, in seconds; BIONIC_COUNT counts looks. [WALL: tests/watch-wake.test.sh §WITNESS]

set -u

BIONIC_LIB="${1:-}"; W_ROOT="${2:-}"; W_SID="${3:-}"; W_PID="${4:-}"
case "$W_PID" in ''|*[!0-9]*) exit 0 ;; esac
# shellcheck source=/dev/null
. "$BIONIC_LIB/patrol.sh" && . "$BIONIC_LIB/owed.sh" || exit 0

cd "$W_ROOT" 2>/dev/null || exit 0
W_START="$(alive_since "$W_PID")"
[ -n "$W_START" ] || exit 0
W_POLL="${BIONIC_WATCH_WITNESS_POLL:-10}"; case "$W_POLL" in ''|*[!0-9]*) W_POLL=10 ;; esac

while alive_run "$W_PID" "$W_START"; do
  [ -d "$W_ROOT/.bionic/tmp" ] || exit 0
  sleep "$W_POLL"
done

W_RUN="$(reader_slug "$(session_plan "$W_ROOT" "$W_SID" 2>/dev/null)" 2>/dev/null)" || W_RUN="session $W_SID"
[ -z "${BIONIC_COUNT:-}" ] || echo "check watch_witness $W_PID" >>"$BIONIC_COUNT"
[ "$(watch_witness "$W_ROOT" "$W_SID" "$W_PID")" != gone ] || watch_phone "$W_ROOT" "$W_SID" "watch: $W_RUN loop gone" \
  "bionic watch: $W_RUN: the watcher ended with no rest, so the loop is gone: look at the session"
exit 0
