#!/bin/bash
# tests/lib/own-pid.sh — a recorded process is killed only while its pid is still that process: pids wrap in minutes
# when suites run side by side, so a bare pid killed at exit can name another suite's process. A record is
# `<pid>:<start>`, the start lib/slots.sh `_slots_since` reads, blanks as `_`.
#   own_pid <pid>        -> its record (an empty start when it is gone)
#   own_end [-<SIG>] <record>...  -> the signal (KILL when none is named) to each record whose pid has that start now; 0
_own_lib="${BIONIC_SCRIPTS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." 2>/dev/null && pwd -P)}/payload/scripts/lib"
declare -F _slots_since >/dev/null 2>&1 || . "$_own_lib/slots.sh" || { echo "own-pid.sh: cannot load $_own_lib/slots.sh" >&2; return 1; }
own_pid() { local s; s="$(_slots_since "$1")"; printf '%s:%s' "$1" "${s// /_}"; }
own_end() {
  local r s sig=KILL
  case "${1:-}" in -?*) sig="${1#-}"; shift ;; esac
  for r in "$@"; do
    case "$r" in *:?*) ;; *) continue ;; esac
    s="$(_slots_since "${r%%:*}")"; [ -n "$s" ] && [ "${s// /_}" = "${r#*:}" ] && kill -"$sig" "${r%%:*}" 2>/dev/null
  done
  return 0
}
