# tests/lib/carry.sh — the wait for the line's carry, which every driver of `ready` reads a landing through. The

declare -F own_pid >/dev/null 2>&1 || . "${BASH_SOURCE[0]%/*}/own-pid.sh" || return 1
carry_log() { printf '%s/line' "${1%/*}"; }   # <run log> -> the line's directory beside it
carry_at() { local f; for f in "$1"/*.check.log; do [ ! -f "$f" ] || printf '%s %s\n' "$f" "$(wc -c < "$f" | tr -d ' ')"; done; }   # <dir> -> `<log> <bytes>` a check log
carry_row() { printf '%s\n' "$1" | sed -n 's/^QUEUED \([^ ]*\) .*/\1/p' | head -1; }

# carry_answer <dir> <row | empty> <carry_at's lines> <call's words> <call's rc> [tenths] -> CARRY_OUT, CARRY_RC: the
# call's, or once it said QUEUED, the next carry in its row's check log past its length then; rc 1, `timeout`, in none.
carry_answer() {
  local row="$2" from=0 i=0 t log l
  CARRY_OUT="$4"; CARRY_RC="$5"
  [ -n "$row" ] || row="$(carry_row "$4")"
  [ -n "$row" ] && printf '%s\n' "$4" | grep -q "^QUEUED $row " || return 0
  log="$1/$row.check.log"
  while IFS= read -r l; do [ "${l% *}" != "$log" ] || from="${l##* }"; done <<< "$3"
  while [ "$i" -lt "${6:-1200}" ]; do
    t="$(tail -c +$((from + 1)) "$log" 2>/dev/null)"
    case "$t" in "carried $row rc="*|*$'\n'"carried $row rc="*)
      CARRY_OUT="$(printf '%s\n' "$t" | awk -v r="$row" '$1 == "carry" && $2 == r { o = ""; on = 1; next }
        on && $1 == "carried" && $2 == r { printf "%s", o; exit } on { o = o (o == "" ? "" : "\n") $0 }')"
      CARRY_RC="$(printf '%s\n' "$t" | sed -n "s/^carried $row rc=//p" | head -1)"
      return 0 ;;
    esac
    i=$((i + 1)); sleep 0.1
  done
  CARRY_OUT=""; CARRY_RC=timeout; return 1
}

# carry_call <dir> <tenths> <command…> -> the command's words and code, then its carry's; a carry that did not end in
# time prints UNCARRIED, stops the row's check and exits 75.
carry_call() {
  local dir="$1" n="$2" from out rc row checker=""
  shift 2
  from="$(carry_at "$dir")"
  out="$("$@" 2>&1)"; rc=$?
  row="$(carry_row "$out")"
  [ -z "$row" ] || [ ! -f "$dir/$row.check.log.pid" ] || checker="$(own_pid "$(cat "$dir/$row.check.log.pid")")"
  printf '%s\n' "$out"
  if carry_answer "$dir" "$row" "$from" "$out" "$rc" "$n"; then
    [ "$CARRY_OUT" = "$out" ] || printf '%s\n' "$CARRY_OUT"
    return "$CARRY_RC"
  fi
  printf 'UNCARRIED %s — no carry of it ended in %ss; the line'"'"'s words are in %s\n' "$row" "$((n / 10))" "$dir/$row.check.log"
  own_end -TERM "$checker"
  return 75
}
