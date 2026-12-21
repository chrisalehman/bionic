# payload/scripts/lib/slots.sh — the liveness rule: is a recorded holder still the process that claimed what it
# holds. A holder is its pid and start (`ps -o lstart=`), so a reused pid holds nothing. A claim is a mkdir (no flock
# on macOS): of two racers one creates it; a removal is a `mv` first, so a reader sees all of it or none. Bash 3.2.
#
# [WALL: tests/slots.test.sh]
# [WALL: tests/gate.test.sh]

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need time.sh _time_epoch || :

SLOTS_ORPHAN_MIN=1   # minutes until a claim with a pid is stale
SLOTS_TAKING_SEC=5   # seconds until a claim with no pid is a killed claimer's
_SLOTS_SINCE=""; _SLOTS_SINCE_PID=""; _SLOTS_PID=""

# _slots_pid_read <dir> -> _SLOTS_PID, its recorded pid or empty, read by the builtin alone: a waiter reads it each try.
_slots_pid_read() {
  _SLOTS_PID=''
  # Braced: a file removed after the test would print the redirect's error.
  { read -r _SLOTS_PID < "$1/pid"; } 2>/dev/null
  case "$_SLOTS_PID" in ''|*[!0-9]*) _SLOTS_PID='' ;; esac
}

_slots_pid_of() {  # <dir> -> its recorded pid, or nothing
  _slots_pid_read "$1"
  printf '%s' "$_SLOTS_PID"
}

_slots_alive() {  # <pid> -> rc 0 while it exists
  [ -n "${1:-}" ] && kill -0 "$1" 2>/dev/null
}

# _slots_since <pid> -> its start, fields one space apart, or nothing. Its own IFS: a caller's tab IFS would keep ps's
# padding and read every live holder dead.
_slots_since() {
  local s IFS=$' \t\n'
  s="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$1" 2>/dev/null)"
  # shellcheck disable=SC2086
  set -- $s
  printf '%s' "$*"
}

# _slots_live <pid> <start> -> rc 0 while <pid> lives and started at <start>; no <start> is `kill -0` alone, and a ps
# that cannot answer leaves it live.
_slots_live() {
  local now
  _slots_alive "$1" || return 1
  [ -n "${2:-}" ] || return 0
  now="$(_slots_since "$1")"
  [ -z "$now" ] || [ "$now" = "$2" ]
}

# _slots_holds <dir> <pid> -> rc 0 while <pid> is the live process that claimed <dir>.
_slots_holds() {
  local s=''
  { read -r s < "$1/since"; } 2>/dev/null
  _slots_live "$2" "$s"
}

# _slots_old <dir> -> rc 0 when stale: no pid past SLOTS_TAKING_SEC, a pid past SLOTS_ORPHAN_MIN; unreadable is not.
_slots_old() {
  local m
  if [ -n "$(_slots_pid_of "$1")" ]; then
    [ -n "$(find "$1" -maxdepth 0 -mmin +"$SLOTS_ORPHAN_MIN" 2>/dev/null)" ]
    return
  fi
  m="$(file_mtime "$1")"
  case "$m" in ''|*[!0-9]*) return 1 ;; esac
  [ $(( $(date +%s) - m )) -gt "$SLOTS_TAKING_SEC" ]
}

_slots_state() {  # <dir> -> free | live | taking | dead | orphan
  local p
  [ -d "$1" ] || { printf 'free'; return 0; }
  p="$(_slots_pid_of "$1")"
  if [ -n "$p" ]; then
    if _slots_holds "$1" "$p"; then printf 'live'; else printf 'dead'; fi
  elif _slots_old "$1"; then
    printf 'orphan'
  else
    printf 'taking'
  fi
}

_slots_claim() {  # <dir> <pid> [<what>] -> rc 0 when this call created <dir>
  local place="$1"
  # The start read before the mkdir keeps the claim short.
  if [ "$_SLOTS_SINCE_PID" != "$2" ]; then
    _SLOTS_SINCE="$(_slots_since "$2")"; _SLOTS_SINCE_PID="$2"
  fi
  mkdir "$place" 2>/dev/null || return 1
  # The start before the pid: whoever reads the pid finds it.
  [ -z "$_SLOTS_SINCE" ] || printf '%s\n' "$_SLOTS_SINCE" > "$place/since"
  printf '%s\n' "$2" > "$place/pid"
  [ -z "${3:-}" ] || printf '%s\n' "$3" > "$place/what"
  return 0
}

_slots_drop() {  # <store> <dir> -> <dir> renamed into a fresh directory, then removed: a mv onto one that exists
  # would move into it.
  bionic_need root.sh bionic_new && bionic_new "$1/.gone" dir || return 0
  if mv "$2" "$BIONIC_NEW/d" 2>/dev/null; then
    rm -rf "$BIONIC_NEW"
  else
    rmdir "$BIONIC_NEW" 2>/dev/null
  fi
  return 0
}

# Reclaiming a dead holder's place is serialised under the store's `.reap/`, so two reclaimers never both remove it.
_slots_lock_stale() {  # <lock> <its pid, or nothing> -> rc 0 when its holder is dead or it is old
  { [ -n "$2" ] && ! _slots_alive "$2"; } || _slots_old "$1"
}
# _slots_steal <store> <stale pid> -> rc 0 when this call dropped the stale reap lock, under `.reap.steal.<pid>`
# (one mkdir wins) and only while it is still that lock; an old token is a killed stealer's, cleared.
_slots_steal() {
  local tok="$1/.reap.steal.${2:-none}" rc=1
  if ! mkdir "$tok" 2>/dev/null; then
    _slots_old "$tok" && _slots_drop "$1" "$tok"
    return 1
  fi
  if [ "$(_slots_pid_of "$1/.reap")" = "${2:-}" ] && _slots_lock_stale "$1/.reap" "${2:-}"; then
    _slots_drop "$1" "$1/.reap"; rc=0
  fi
  rmdir "$tok" 2>/dev/null
  return "$rc"
}
_slots_lock() {  # <store> -> the reap lock; rc 1 after about two seconds
  local lk="$1/.reap" i=0 p
  while ! mkdir "$lk" 2>/dev/null; do
    i=$((i + 1))
    [ "$i" -lt 100 ] || return 1
    p="$(_slots_pid_of "$lk")"
    if _slots_lock_stale "$lk" "$p" && _slots_steal "$1" "$p"; then
      continue
    fi
    sleep 0.02
  done
  printf '%s\n' "$$" > "$lk/pid"
  return 0
}
_slots_reap() {  # <store> <place> -> rc 0 when a dead or orphaned place was removed
  local rc=1
  case "$(_slots_state "$2")" in dead|orphan) : ;; *) return 1 ;; esac
  _slots_lock "$1" || return 1
  case "$(_slots_state "$2")" in
    dead|orphan) _slots_drop "$1" "$2"; rc=0 ;;
  esac
  rm -rf "$1/.reap"
  return "$rc"
}
_slots_take_one() {  # <store> <place> <pid> [<what>] -> claim, reclaiming a dead holder once
  _slots_claim "$2" "$3" "${4:-}" && return 0
  _slots_reap "$1" "$2" && _slots_claim "$2" "$3" "${4:-}"
}
