# payload/scripts/lib/slots.sh — the liveness rule: is a recorded holder still the process that claimed what it
# holds. The gate, the busy check and the landing line call it; nothing here waits for room or is sized to a machine.
#
# A holder is recorded as its pid and its start time (`ps -o lstart=`, C locale, UTC), so a pid the OS has since
# handed on does not hold (`_slots_live`). The primitive is mkdir (no flock on macOS): of two claimers racing for one directory exactly one creates it. A
# removal is a `mv` to a scratch name first, so a reader sees the whole directory or none of it. Bash 3.2.
#
# [WALL: tests/slots.test.sh]
# [WALL: tests/gate.test.sh]

# The loader, for `_slots_drop`'s load of lib/root.sh at call time. It defines functions and runs nothing.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# time.sh is a soft source: a copy of this file read away from its directory finds none and still loads.
bionic_need time.sh _time_epoch || :

SLOTS_ORPHAN_MIN=1   # a claim WITH a pid this many minutes old is stale (_slots_old)
SLOTS_TAKING_SEC=5   # a claim with NO pid this many seconds old was left by a killed claimer
_SLOTS_SINCE=""; _SLOTS_SINCE_PID=""

_slots_pid_of() {  # <dir> -> the pid recorded in <dir>/pid, or nothing
  local p=''
  # Braced: a file removed between a test and the read would print the redirect's error.
  { read -r p < "$1/pid"; } 2>/dev/null
  case "$p" in ''|*[!0-9]*) p='' ;; esac
  printf '%s' "$p"
}

_slots_alive() {  # <pid> — rc 0 while that process exists
  [ -n "${1:-}" ] && kill -0 "$1" 2>/dev/null
}

# _slots_since <pid> -> when that process started, one space between fields; nothing when it is gone. The IFS is
# this function's own: a caller's `IFS=<tab> read … <<< "$(…)"` reaches here with no space in IFS, and the split
# would keep ps's padding, match no record and read every live holder as dead.
_slots_since() {
  local s IFS=$' \t\n'
  s="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$1" 2>/dev/null)"
  # shellcheck disable=SC2086
  set -- $s
  printf '%s' "$*"
}

# _slots_live <pid> <start> — the rule: rc 0 while <pid> lives and started at <start>. An empty <start> is `kill -0`
# alone; a ps that cannot answer leaves it live. A gate request's `<pid>:<start>` is read through this.
_slots_live() {
  local now
  _slots_alive "$1" || return 1
  [ -n "${2:-}" ] || return 0
  now="$(_slots_since "$1")"
  [ -z "$now" ] || [ "$now" = "$2" ]
}

# _slots_holds <dir> <pid> — rc 0 while <pid> is the live process that claimed <dir>, its start read from <dir>/since.
_slots_holds() {
  local s=''
  { read -r s < "$1/since"; } 2>/dev/null
  _slots_live "$2" "$s"
}

# _slots_old <dir> — rc 0 when <dir> is stale by age: with no pid (a claim in progress, or a stealer's token) past
# SLOTS_TAKING_SEC seconds; with one, past SLOTS_ORPHAN_MIN minutes. A directory that cannot be read is not old.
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

_slots_claim() {  # <dir> <pid> [<what>] — rc 0 when this call created <dir>
  local place="$1"
  # The holder's start is read once per pid, before the mkdir, to keep the claim short.
  if [ "$_SLOTS_SINCE_PID" != "$2" ]; then
    _SLOTS_SINCE="$(_slots_since "$2")"; _SLOTS_SINCE_PID="$2"
  fi
  mkdir "$place" 2>/dev/null || return 1
  # The start before the pid: whoever reads the pid finds the start beside it.
  [ -z "$_SLOTS_SINCE" ] || printf '%s\n' "$_SLOTS_SINCE" > "$place/since"
  printf '%s\n' "$2" > "$place/pid"
  [ -z "${3:-}" ] || printf '%s\n' "$3" > "$place/what"
  return 0
}

_slots_drop() {  # <store> <dir> — remove <dir> whole: rename first, then delete
  # The rename's target is inside a directory this call made (lib/root.sh `bionic_new`), never a name a sibling
  # could have drawn too: a mv onto a directory that exists moves into it.
  bionic_need root.sh bionic_new && bionic_new "$1/.gone" dir || return 0
  if mv "$2" "$BIONIC_NEW/d" 2>/dev/null; then
    rm -rf "$BIONIC_NEW"
  else
    rmdir "$BIONIC_NEW" 2>/dev/null
  fi
  return 0
}

# The take-over of a dead holder's claim (lib/line.sh's publish lock). Reclaiming is serialised, claiming is not:
# two reclaimers that saw one dead holder must not both remove the directory, so the check-and-remove runs under the
# store's `.reap/`, and a lock left by a dead reclaimer is stolen one stealer at a time (_slots_steal).
_slots_lock_stale() {  # <lock> <its pid, or nothing> — rc 0 when its holder is dead or it is old
  { [ -n "$2" ] && ! _slots_alive "$2"; } || _slots_old "$1"
}
# _slots_steal <store> <the stale lock's pid, or nothing> — drop a stale reap lock; rc 0 when this call dropped it.
# Reading the dead pid and dropping the lock is check-then-act, so a stealer first takes `.reap.steal.<pid>` (mkdir:
# one wins) and under it drops the lock only while it is still that stale lock. A token older than the orphan line
# was left by a killed stealer, and is cleared.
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
_slots_lock() {  # <store> — the reap lock; rc 1 if it cannot be had in about two seconds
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
_slots_reap() {  # <store> <place> — rc 0 when a dead or orphaned place was removed
  local rc=1
  case "$(_slots_state "$2")" in dead|orphan) : ;; *) return 1 ;; esac
  _slots_lock "$1" || return 1
  case "$(_slots_state "$2")" in
    dead|orphan) _slots_drop "$1" "$2"; rc=0 ;;
  esac
  rm -rf "$1/.reap"
  return "$rc"
}
_slots_take_one() {  # <store> <place> <pid> [<what>] — claim, reclaiming a dead holder once
  _slots_claim "$2" "$3" "${4:-}" && return 0
  _slots_reap "$1" "$2" && _slots_claim "$2" "$3" "${4:-}"
}
