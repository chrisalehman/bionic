# payload/scripts/lib/alive.sh — whether a session or a run is alive. One rule.
#
# A session or run is alive while the process its record names runs and started at the recorded
# time (lib/slots.sh `_slots_live`), so a reused pid is not it; never by a file's age. `/clear` keeps the
# process under a new conversation id, so alive_note records the process an id runs in, and a
# predecessor is alive as long as that process. The caller's own session is alive to itself.
#
#   alive_run <pid> <start>                 rc 0 alive (an empty start: kill -0)
#   alive_read <pid>...; alive_seen <pid> <start>   the same for many pids, by one ps
#   alive_since <pid>                       -> the start a record of <pid> carries
#   alive_session <sid>                     rc 0 alive
#   alive_sessions                          -> session=<sid>|pid=<pid>|cwd=<path>, one per live session
#   alive_note <sid>                        rc 0 when <sid>'s process is recorded; dead records go
#   alive_holder <sid>                      -> the pid of the CLI process whose file names <sid> now
#   alive_current <pid>                     -> the conversation the CLI process <pid> holds now
#   alive_shim <pid> <log>                  rc 0 while <pid> is still <log>'s detached booked.sh shim
#
# BASH 3.2; jq reads the CLI's session files, and without it only the caller's session is alive.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need slots.sh _slots_live || :
bionic_need roots.sh claude_home || :

alive_run() { _slots_live "${1:-}" "${2:-}"; }

# alive_read <pid>... -> ALIVE_READ, a "<pid>|<start>" line for each that lives, by one ps; alive_seen <pid> <start>
# then answers as alive_run would, a live pid ps left out alive.
alive_read() {
  local p l o q=, IFS=$' \t\n'
  ALIVE_READ=$'\n'
  for p in "$@"; do
    case "$p" in ''|*[!0-9]*) continue ;; esac
    case "$q" in *",$p,"*) continue ;; esac
    ! _slots_alive "$p" || q="$q$p,"
  done
  [ "$q" != , ] || return 0
  o="$(LC_ALL=C TZ=UTC0 ps -o pid=,lstart= -p "${q:1:${#q}-2}" 2>/dev/null)"
  while read -r p l; do
    case "$q" in *",$p,"*) ;; *) continue ;; esac
    # shellcheck disable=SC2086
    set -- $l
    ALIVE_READ="$ALIVE_READ$p|$*"$'\n'
    q="${q/,$p,/,}"
  done <<< "$o"
  for p in ${q//,/ }; do ALIVE_READ="$ALIVE_READ$p|"$'\n'; done
}
alive_seen() {
  case "$ALIVE_READ" in *$'\n'"$1|"$'\n'*) return 0 ;; *$'\n'"$1|"*) ;; *) return 1 ;; esac
  [ -z "${2:-}" ] || case "$ALIVE_READ" in *$'\n'"$1|$2"$'\n'*) ;; *) return 1 ;; esac
}

alive_since() { _slots_since "${1:-}"; }

alive_shim() {
  local c
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
  kill -0 "$1" 2>/dev/null || return 1
  c="$(ps -ww -o command= -p "$1" 2>/dev/null)" || return 1
  case "$c" in *booked.sh*"--run-log $2"*) return 0 ;; esac
  return 1
}

_alive_records() { printf '%s/bionic/alive' "$(claude_home)"; }

# _alive_cli <file> — sets _A_PID, _A_SID, _A_START, _A_CWD from a CLI session file; rc 1 without a
# pid or id. The start's spacing is folded as `_slots_since` folds it.
_alive_cli() {
  local IFS=$' \t\n' st
  _A_PID=''; _A_SID=''; _A_START=''; _A_CWD=''
  { read -r _A_PID; read -r _A_SID; read -r st; read -r _A_CWD; } < <(jq -r \
    '(.pid // "" | tostring), (.sessionId // ""), (.procStart // ""), (.cwd // "")' "$1" 2>/dev/null)
  # shellcheck disable=SC2086
  set -- $st
  _A_START="$*"
  case "$_A_PID" in ''|*[!0-9]*) return 1 ;; esac
  [ -n "$_A_SID" ]
}

_alive_record() {  # <file> — sets _A_PID, _A_START, _A_CWD from a record alive_note wrote
  local l
  _A_PID=''; _A_START=''; _A_CWD=''
  while IFS= read -r l; do
    case "$l" in pid=*) _A_PID="${l#pid=}" ;; start=*) _A_START="${l#start=}" ;; cwd=*) _A_CWD="${l#cwd=}" ;; esac
  done < "$1"
  case "$_A_PID" in ''|*[!0-9]*) return 1 ;; esac
}

# _alive_find <sid> — rc 0 with _A_PID/_A_START/_A_CWD from the CLI file naming <sid>; rc 1 when none.
_alive_find() {
  local f
  command -v jq >/dev/null 2>&1 || return 1
  for f in "$(claude_home)/sessions"/*.json; do
    [ -f "$f" ] || continue
    _alive_cli "$f" || continue
    [ "$_A_SID" = "$1" ] && return 0
  done
  return 1
}

alive_holder() {  # <sid>
  [ -n "${1:-}" ] && _alive_find "$1" || return 1
  printf '%s\n' "$_A_PID"
}
alive_current() {  # <pid>
  local f
  case "${1:-}" in ''|*[!0-9]*) return 1 ;; esac
  f="$(claude_home)/sessions/$1.json"
  command -v jq >/dev/null 2>&1 && [ -f "$f" ] && _alive_cli "$f" || return 1
  printf '%s\n' "$_A_SID"
}

alive_session() {  # <sid>
  local sid="${1:-}" rec
  [ -n "$sid" ] || return 1
  [ "$sid" = "${CLAUDE_CODE_SESSION_ID:-}" ] && return 0
  if _alive_find "$sid"; then alive_run "$_A_PID" "$_A_START"; return; fi
  rec="$(_alive_records)/$sid"
  [ -f "$rec" ] && [ ! -L "$rec" ] && _alive_record "$rec" || return 1
  [ -n "$_A_START" ] && alive_run "$_A_PID" "$_A_START"
}

# Each live process's conversation, then each recorded predecessor whose process lives.
alive_sessions() {
  local f seen='|' rec sid
  if command -v jq >/dev/null 2>&1; then
    for f in "$(claude_home)/sessions"/*.json; do
      [ -f "$f" ] || continue
      _alive_cli "$f" && alive_run "$_A_PID" "$_A_START" || continue
      seen="$seen$_A_SID|"; _alive_line "$_A_SID"
    done
  fi
  for rec in "$(_alive_records)"/*; do
    [ -f "$rec" ] && [ ! -L "$rec" ] || continue
    sid="${rec##*/}"
    case "$seen" in *"|$sid|"*) continue ;; esac
    _alive_record "$rec" && [ -n "$_A_START" ] && alive_run "$_A_PID" "$_A_START" || continue
    _alive_line "$sid"
  done
}

_alive_line() {  # <sid> — one live-set line for the process in _A_PID/_A_CWD
  if declare -F _patrol_clean >/dev/null 2>&1; then
    printf 'session=%s|pid=%s|cwd=%s\n' "$(_patrol_clean "$1" 80)" "$_A_PID" "$(_patrol_clean "$_A_CWD" 300)"
  else
    printf 'session=%s|pid=%s|cwd=%s\n' "$1" "$_A_PID" "$_A_CWD"
  fi
}

# Written to a sibling and moved into place; a dead process's record is removed as the walk passes.
alive_note() {
  local sid="${1:-}" d rec tmp
  case "$sid" in ''|*/*|.|..) return 1 ;; esac
  _alive_find "$sid" && [ -n "$_A_START" ] || return 1
  d="$(_alive_records)"
  mkdir -p "$d" 2>/dev/null || return 1
  bionic_need root.sh bionic_new && bionic_new "$d/.$sid" || return 1
  tmp="$BIONIC_NEW"
  printf 'pid=%s\nstart=%s\ncwd=%s\n' "$_A_PID" "$_A_START" "${_A_CWD//$'\n'/ }" >| "$tmp" 2>/dev/null \
    && mv -f "$tmp" "$d/$sid" 2>/dev/null || { rm -f "$tmp"; return 1; }
  for rec in "$d"/*; do
    [ -f "$rec" ] && [ ! -L "$rec" ] || continue
    _alive_record "$rec" && alive_run "$_A_PID" "$_A_START" || rm -f "$rec"
  done
  return 0
}
