# tests/lib/carry.sh — THE WAIT FOR THE LINE'S CARRY: the one home every driver of `ready` reads a landing through.
#
#     . "$(dirname "$0")/lib/carry.sh"
#
# `ready` enters the row and exits; the line's drainer carries it, detached, and writes the row's words to the line's
# drain log (lib/line.sh `_line_drain_log`) between `carry <row> <commit>` and `carried <row> rc=<n>`. A driver takes
# the log's length before its call. Once the call says `QUEUED <row>`, its answer is the row's next carry past that
# length; a call that refused is its own answer.

carry_log() { printf '%s/line/drain.log' "${1%/*}"; }   # <run log> -> the line's drain log beside it
carry_at() { if [ -f "$1" ]; then wc -c < "$1" | tr -d ' '; else echo 0; fi; }   # <drain log> -> its length now

# carry_answer <drain log> <row | empty> <from byte> <call's words> <call's rc> [tenths, 1200] -> CARRY_OUT, CARRY_RC:
# the call's own, or once it said QUEUED, the carry's words and code. An empty row is the one the call queued.
# rc 1 when no carry of it ended in time: CARRY_OUT empty, CARRY_RC `timeout`.
carry_answer() {
  local log="$1" row="$2" from="$3" i=0 t
  CARRY_OUT="$4"; CARRY_RC="$5"
  [ -n "$row" ] || row="$(printf '%s\n' "$4" | sed -n 's/^QUEUED \([^ ]*\) .*/\1/p' | head -1)"
  [ -n "$row" ] && printf '%s\n' "$4" | grep -q "^QUEUED $row " || return 0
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

# carry_call <drain log> <tenths> <command…> -> the command's words, then the carry's once it queued; exits with the
# carry's code, else the command's. A carry that did not end in time prints `UNCARRIED <row>` and exits 75, and its
# drainer is stopped, so a driver that gives up leaves nothing running.
carry_call() {
  local log="$1" n="$2" from out rc
  shift 2
  from="$(carry_at "$log")"
  out="$("$@" 2>&1)"; rc=$?
  printf '%s\n' "$out"
  if carry_answer "$log" "" "$from" "$out" "$rc" "$n"; then
    [ "$CARRY_OUT" = "$out" ] || printf '%s\n' "$CARRY_OUT"
    return "$CARRY_RC"
  fi
  printf 'UNCARRIED %s — no carry of it ended in %ss; the line'"'"'s words are in %s\n' \
    "$(printf '%s\n' "$out" | sed -n 's/^QUEUED \([^ ]*\) .*/\1/p' | head -1)" "$((n / 10))" "$log"
  [ ! -f "$log.pid" ] || kill "$(cat "$log.pid")" 2>/dev/null
  return 75
}
