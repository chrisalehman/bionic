# tests/time-target.prelude.sh — what tests/time-target.test.sh and tests/time-target-2.test.sh share: the speed tool's
# copies, the targets read against the ceilings table, and each key timed on the long copy and judged. The table's keys
# are split between the two by command (tt_part), so every key is timed by exactly one of them, with all its runs.
# A suite sources it after tests/lib/assert.sh.

. "$(dirname "$0")/lib/run-log.sh" || exit 1
SPT="$BIONIC_SCRIPTS_DIR/tools/speed.sh"; TARGETS="$BIONIC_SCRIPTS_DIR/tests/lib/time.target"
CEILINGS="$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh"
SPD="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/time-target.XXXXXX")" && pwd -P)"; SANDBOX="$SPD/sandbox"; mkdir -p "$SANDBOX"
trap 'rm -rf "$SPD"' EXIT
TT_RUNS="${TT_RUNS:-5}"
BT_PLAN=.bionic/docs/plans/epic-01-fx/wave-01-fx.plan.md

tt_build() { SPEED_DIR="$SPD/l$1" bash "$SPT" build 100 "$1" > "$SPD/build-$1.log" 2>&1; }  # <lines> -> the copies of a 100-row run
fl_copy() {  # <lines> -> the folder of the speed tool's copies of about <lines> lines, built once
  [ -d "$SPD/l$1/plain/snap" ] || tt_build "$1" || return 1
  printf '%s' "$SPD/l$1"
}
fl_why() { tail -1 "$SPD/build-$1.log"; }  # <lines> -> why that copy was not built
fl_keys() { ( . "$1" && printf '%s\n' $SC_CEILING ) 2>/dev/null | sed -n 's/^\([^=][^=]*\)=.*/\1/p'; }  # <ceilings file> -> its SC_CEILING's keys

# tt_bounds <ceilings file> <target file> -> `<key> <target>` per key of the ceilings' SC_CEILING, or `<key>: no target` for a key
# the targets leave out or give no number; 1 when one is left out, 2 when the first line names a unit other than seconds, 3 when
# a key's line holds a third field, as an interim ceiling over its target would.
tt_bounds() {
  awk -F'\t' -v keys="$(fl_keys "$1" | paste -sd' ' -)" '
    function num(s) { return s ~ /^[0-9]+(\.[0-9]+)?$/ }
    NR == 1 { if ($1 != "unit" || $2 != "s" || NF != 2) bad = 2; next }
    /^#/ { next }
    NF > 2 { print $1 ": a third field"; if (!bad) bad = 3; next }
    num($2) { t[$1] = $2 }
    END {
      n = split(keys, K, " ")
      for (j = 1; j <= n; j++) {
        k = K[j]
        if (k in t) print k, t[k]
        else { print k ": no target"; if (!bad) bad = 1 }
      }
      if (bad == 2) print "unit: the first line is not `unit<TAB>s`"
      exit bad
    }' "$2"
}
tt_kv() { printf '%s\n' "$2" | awk -v f="$1=" '{ for (i = 1; i <= NF; i++) if (index($i, f) == 1) { print substr($i, length(f) + 1); exit } }'; }  # <field> <line>
# tt_time <copies> <key> <bound> <as> -> the key timed on its copy, at most TT_RUNS valid runs and none past the first within
# <bound>; the tool's median line kept as $SPD/time/<as>.line and printed.
tt_time() {
  mkdir -p "$SPD/time"
  SPEED_DIR="$1" SPEED_WITHIN="$3" SPEED_LOAD_WAIT="${TT_LOAD_WAIT:-60}" bash "$SPT" time "$2" "$TT_RUNS" 2>/dev/null < /dev/null \
    | sed -n '/^median /{p;q;}' | tee "$SPD/time/$4.line"
}
tt_within() { awk -v l="$1" -v b="$2" -v p="${3:-}" 'BEGIN { exit !(l ~ /^[0-9]+(\.[0-9]+)?$/ && b ~ /^[0-9]+(\.[0-9]+)?$/ && (l + 0 > b + 0) == (p != "")) }'; }  # <least> <bound> [past]
tt_past() { tt_within "$1" "$2" past; }
# tt_part <key> <copies> -> 2 for a command the speed tool starts on the plain copy with no hook's payload (the poker's verbs
# and the close), else 1. The rule reads the tool, not a list, so a key added to the table is timed by one suite.
tt_part() {
  ( . "$SPT" && sp_cmd "$1" "$2" && [ "$SP_COPY" = plain ] && [ -z "$SP_IN" ] ) < /dev/null > /dev/null 2>&1 && echo 2 || echo 1
}

# tt_time_part <part> -> the long copy and the targets proved read, then each key of that part timed and judged (T-<key>)
# and all of them at once (t1). Sets TT_B, TT_BR, TT_KEYS, TT_KN and TT_PN, the part's count. FL is the long copy.
tt_time_part() {
  local k t l w n=0 over="" lines
  lines="$(awk 'END { print NR }' "$(run_log "$FL/plain/proj/$BT_PLAN")" 2>/dev/null)"
  expect_true "T fixture: the timed copy's log holds 11,701 lines (${lines:-none: $(fl_why 11700)})" test "${lines:-0}" -ge 11701
  TT_B="$(tt_bounds "$CEILINGS" "$TARGETS")"; TT_BR=$?
  TT_KEYS="$(fl_keys "$CEILINGS")"; TT_KN="$(printf '%s\n' $TT_KEYS | grep -c .)"
  expect_eq "T meta: every key of the table has a number for its target, read from a file in seconds" "0 $TT_KN" \
    "$TT_BR $(printf '%s\n' "$TT_B" | awk 'NF == 2 { n++ } END { print n + 0 }')"
  expect_true "T meta: the table's keys are read, $TT_KN of them" test "$TT_KN" -ge 19
  while read -r k t; do
    case "$k" in *:) continue ;; esac
    [ "$(tt_part "$k" "$FL")" = "$1" ] || continue
    n=$((n + 1))
    l="$(tt_time "$FL" "$k" "$t" "$k")"; w="$(tt_kv least "$l")"
    tt_within "$w" "$t" || over="$over $k"
    expect_true "T-$k least ${w:-none} s of $(tt_kv runs "$l") run(s) within its target ${t} s" tt_within "$w" "$t"
  done <<< "$TT_B"
  TT_PN="$n"
  expect_true "T meta: this suite times $n of the table's keys" test "$n" -ge 1
  expect_true "(t1) every command this suite times is within its target" test -z "$over" -a "$TT_BR" = 0
}
