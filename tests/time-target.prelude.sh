# tests/time-target.prelude.sh — what both time-target suites share; sourced after tests/lib/assert.sh.

. "$(dirname "$0")/lib/run-log.sh" || exit 1
SPT="$BIONIC_SCRIPTS_DIR/tools/speed.sh"; TARGETS="$BIONIC_SCRIPTS_DIR/tests/lib/time.target"
CEILINGS="$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh"
SPD="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/time-target.XXXXXX")" && pwd -P)"; SANDBOX="$SPD/sandbox"; mkdir -p "$SANDBOX"
trap 'rm -rf "$SPD"' EXIT
BT_PLAN=.bionic/docs/plans/epic-01-fx/wave-01-fx.plan.md

tt_build() { SPEED_DIR="$SPD/l$1${2:+-$2}" bash "$SPT" build "${3:-100}" "$1" ${2:+"$2"} > "$SPD/build-$1.log" 2>&1; }  # <lines> [<commit>] [<rows>] -> the copies of a run of 100 rows, at HEAD
fl_copy() {  # <lines> [<commit>] [<rows>] -> its copies' folder, built once
  [ -d "$SPD/l$1${2:+-$2}/plain/snap" ] || tt_build "$@" || return 1
  printf '%s' "$SPD/l$1${2:+-$2}"
}
fl_why() { tail -1 "$SPD/build-$1.log"; }
fl_keys() { ( . "$1" && printf '%s\n' $SC_CEILING ) 2>/dev/null | sed -n 's/^\([^=][^=]*\)=.*/\1/p'; }

# tt_bounds <ceilings> <targets> -> `<key> <target>` per key, else `<key>: no target` and 1; 2 for a unit not seconds, 3 for
# a third field, as an interim ceiling would hold.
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
# tt_quiet <the speed tool's answer> -> 0 for a measurement. On `not measured: <why>` the file ends with those words and exit 75, no
# result; where a check was red it ends red, for a red is never left for another run to pass, with the same words, for what was left unread.
tt_quiet() {
  case "$1" in *"not measured: "*) ;; *) return 0 ;; esac
  echo "not measured: ${1##*not measured: }"
  [ "$FAIL" -eq 0 ] || finish
  exit 75
}
# tt_said <key> <seconds> <limit> [<last|this> <pair>] -> the line of one reading, the only form a reader of a timed run's log knows. A limit
# the time must stay under is written `<` and the number; one it may reach, the number alone.
tt_said() { echo "timed: $1 ${2:-none} ${3:-none}${4:+ $4 $5}"; }
tt_clean() { [ -z "$(git -C "$1" status --porcelain)" ] && echo clean; }  # <tree> -> clean when nothing differs
