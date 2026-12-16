# tests/lib/carry.sh — the wait for the line's carry, which every driver of `ready` reads a landing through. The wait
# ends on the check's own end, never on a clock: a landing on a busy machine waits for the gate's room as long as it
# must, and a wait that gave up first would read a landing still running as none.

declare -F own_pid >/dev/null 2>&1 || . "${BASH_SOURCE[0]%/*}/own-pid.sh" || return 1
carry_log() { printf '%s/line' "${1%/*}"; }   # <run log> -> the line's directory beside it
carry_at() { local f; for f in "$1"/*.check.log; do [ ! -f "$f" ] || echo "${f##*/} $(wc -c < "$f")"; done; }   # <dir> -> `<log> <bytes>` each

# carry_answer <dir> <row> <carry_at's lines> <call's words> <call's rc> -> CARRY_OUT, CARRY_RC: the call's, or once it
# said QUEUED, its carry in the row's check log, read once the check has said `carried` or has ended. The check is the
# process its log's `.pid` names, known by that pid and its start: a pid another process took again is an ended check.
# A check that ended with no carry answers rc 1, CARRY_RC `uncarried` and an UNCARRIED line naming its log.
carry_answer() {
  local row="$2" from=0 l log pid since
  CARRY_OUT="$4"; CARRY_RC="$5"
  [ -n "$row" ] && printf '%s\n' "$4" | grep -q "^QUEUED $row " || return 0
  while read -r l; do [ "${l%% *}" != "$row.check.log" ] || from="${l##* }"; done <<< "$3"
  log="$1/$row.check.log"
  { read -r pid < "$log.pid"; } 2>/dev/null
  # The start is read before the log, so a check that ends in between has already written what the log read finds.
  case "$pid" in ''|*[!0-9]*) since="" ;; *) since="$(_slots_since "$pid")" ;; esac
  while :; do
    _carry_read "$row" "$log" "$from" && return 0
    [ -n "$since" ] && _slots_live "$pid" "$since" || break
    sleep 0.1
  done
  _carry_read "$row" "$log" "$from" && return 0
  CARRY_OUT="UNCARRIED $row — its check ended with no carry; its words are in $log"; CARRY_RC=uncarried; return 1
}
_carry_read() {  # <row> <check log> <bytes before> -> CARRY_OUT CARRY_RC from the first carry ended past them; 1 none
  local t
  t="$(tail -c +$(($3 + 1)) "$2" 2>/dev/null)"
  case "$t" in "carried $1 rc="*|*$'\n'"carried $1 rc="*) ;; *) return 1 ;; esac
  CARRY_OUT="$(printf '%s\n' "$t" | awk -v r="$1" '$1 == "carry" && $2 == r { o = ""; on = 1; next }
    on && $1 == "carried" && $2 == r { printf "%s", o; exit } on { o = o (o == "" ? "" : "\n") $0 }')"
  CARRY_RC="$(printf '%s\n' "$t" | sed -n "s/^carried $1 rc=//p" | head -1)"
}

# carry_call <dir> <command…> -> the command's words and code, then its carry's; a check that ended with no carry
# prints its UNCARRIED line and exits 1.
carry_call() {
  local dir="$1" from out rc row
  shift
  from="$(carry_at "$dir")"
  out="$("$@" 2>&1)"; rc=$?
  row="$(printf '%s\n' "$out" | sed -n 's/^QUEUED \([^ ]*\) .*/\1/p' | head -1)"
  printf '%s\n' "$out"
  carry_answer "$dir" "$row" "$from" "$out" "$rc" || { printf '%s\n' "$CARRY_OUT"; return 1; }
  [ "$CARRY_OUT" = "$out" ] || printf '%s\n' "$CARRY_OUT"
  return "$CARRY_RC"
}
