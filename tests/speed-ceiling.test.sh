#!/bin/bash
# tests/speed-ceiling.test.sh — THE TIMING FIXTURE, BUILT IN A FRESH CLONE, AND THE PROGRAMS EACH COMMAND STARTS ON IT
#
# FIXTURE FIDELITY: SYNTHESIZED by the timing protocol itself (tests/lib/speed.sh build), one build for all sections.
# ANTI-VACUITY: FC-0 proves the sandbox's refusal and CEIL-0 the counter before any row reads them; §WALLS reuses the
# counts §CEILING measured (one measurement a key), WALL-0 proves the limit extractor and the budget formula on a
# known hook, and WALL-2/WALL-3 prove the named miss fires and the pass side is not empty before the table is read.
#
# Usage: bash tests/speed-ceiling.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

TMPROOT="$(mktemp -d)" && TMPROOT="$(cd "$TMPROOT" && pwd -P)" || exit 1
trap 'chmod -R u+rwX "$TMPROOT" 2>/dev/null; rm -rf "$TMPROOT"' EXIT

section "§FRESH-CLONE: the timing protocol builds its fixture in a fresh clone and reads nothing outside it"
# fails-when: the generator or the protocol reads a file of the source checkout, the main checkout or ~/.claude, which
# the sandbox the clone's build runs under refuses. The clone comes from a bundle, so it shares no object store.
FC_DIR="$TMPROOT/fresh"; mkdir -p "$FC_DIR"
FC_SRC="$(cd "$BIONIC_SCRIPTS_DIR" && pwd -P)"
FC_MAIN="$(cd "$(git -C "$FC_SRC" rev-parse --git-common-dir)/.." && pwd -P)"
fc_profile() {  # -> the sandbox profile: every read of the source, the main checkout and ~/.claude refused
  printf '(version 1)(allow default)(deny file-read* (subpath "%s") (subpath "%s") (subpath "%s"))' \
    "$FC_SRC" "$FC_MAIN" "$(cd "$HOME" && pwd -P)/.claude"
}
fc_refused() { /usr/bin/grep -h -i -e 'operation not permitted' -e 'permission denied' "$@" 2>/dev/null | head -3; }   # <file>… -> refused reads
case "$FC_DIR/" in "$FC_SRC"/*|"$FC_MAIN"/*) echo "§FRESH-CLONE: the scratch folder $FC_DIR lies inside the checkout" ;; esac
git -C "$FC_SRC" bundle create -q "$FC_DIR/head.bundle" HEAD 2>/dev/null \
  && git clone -q "$FC_DIR/head.bundle" "$FC_DIR/clone" 2>/dev/null || echo "§FRESH-CLONE: the head was not cloned"
sandbox-exec -p "$(fc_profile)" cat "$FC_SRC/tests/speed-ceiling.test.sh" > /dev/null 2> "$FC_DIR/probe-src.err"; FC_PS=$?
sandbox-exec -p "$(fc_profile)" cat "$FC_DIR/clone/tests/speed-ceiling.test.sh" > /dev/null 2> "$FC_DIR/probe-clone.err"; FC_PC=$?
expect_eq "FC-0 the sandbox refuses a read of the source and admits one of the clone (the wall proved)" "1 0" "$FC_PS $FC_PC"
expect_nonempty "FC-0 …and the refused read is told as refused (the extractor proved)" "$(fc_refused "$FC_DIR/probe-src.err")"
( cd "$FC_DIR/clone" && exec env -u BIONIC_SCRIPTS_DIR -u BIONIC_HOOKS_DIR SPEED_DIR="$FC_DIR/speed" \
    sandbox-exec -p "$(fc_profile)" bash tests/lib/speed.sh build ) > "$FC_DIR/build.out" 2> "$FC_DIR/build.err"
FC_RC=$?
expect_eq "FC-1 speed.sh build exits 0 in the clone under the sandbox" 0 "$FC_RC"
[ "$FC_RC" -eq 0 ] || { echo "--- build.err (last lines)"; tail -n 20 "$FC_DIR/build.err"; }
FC_LOG="$(find "$FC_DIR/speed" -path '*/.bionic/docs/record/*/run.log' 2>/dev/null | head -1)"
expect_nonempty "FC-2 the build left a run's log in its copy" "$FC_LOG"
expect_eq "FC-3 the log the build wrote holds no line its reader faults" "0" \
  "$(LC_ALL=C awk '!/^run\/v1\|ev=[a-z]+(\|[a-z][a-z0-9_-]*=[^|]*)*\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$/ { n++ } END { print n + 0 }' "${FC_LOG:-/dev/null}")"
expect_eq "FC-4 no read the build made was refused" "" "$(fc_refused "$FC_DIR/build.out" "$FC_DIR/build.err")"

section "§CEILING: each command and each hook with a limit starts no more programs on the fixture than its line"
# fails-when: a start is added to the path of a command or a hook. A line is its count here (payload/scripts/lib/ceilings.sh),
# lowered by the row that removes starts; the design's: 300, 500 for resume, 40 for the kept pass, a hook's limit less 3 s at 60 ms a start.
. "$FC_DIR/clone/payload/scripts/lib/ceilings.sh"   # SC_CEILING: the table the doctor reads too, as the committed head holds it
expect_nonempty "CEIL-0 the table was read from the clone (the table proved)" "${SC_CEILING:-}"
sc_n() { sed -n '1s/^starts=\([0-9]*\) .*/\1/p'; }   # a count's print -> its starts
expect_eq "CEIL-0 a \$(cat …) and both sides of a pipeline are counted (the counter proved)" 3 \
  "$(cd "$FC_DIR/clone" && . tests/lib/speed.sh && sp_traced "$FC_DIR/speed/plain" probe /dev/null bash -c 'x=$(cat /dev/null); cat /dev/null | cat' | sc_n)"
SC_COUNTS="$TMPROOT/counts"; : > "$SC_COUNTS"   # each key measured once, so §WALLS reads the count §CEILING took
sc_within() { [ "${1:-x}" -le "${2:-0}" ] 2>/dev/null && echo 1 || echo 0; }   # <count> <line> -> 1 when the count is inside the line
sc_word() { local w; for w in $2; do [ "${w%=*}" != "$1" ] || { echo "${w#*=}"; return; }; done; }   # <name> <name=count words> -> that name's number
sc_counted() { awk -v k="$1" '$1 == k { print $2; exit }' "$SC_COUNTS"; }   # <key> -> the count §CEILING measured for it
for SC_C in $SC_CEILING; do
  SC_L="$(cd "$FC_DIR/clone" && SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count "${SC_C%=*}" 2>&1 | sc_n)"
  printf '%s %s\n' "${SC_C%=*}" "${SC_L:-}" >> "$SC_COUNTS"
  expect_eq "CEIL-1 ${SC_C%=*} starts at most ${SC_C#*=} programs (${SC_L:-none counted})" 1 "$(sc_within "${SC_L:-x}" "${SC_C#*=}")"
done

# THE DESIGN'S NUMBERS. A command over its design number is named here with both numbers, so a miss is stated and no
# raised line hides it; the line it keeps is its count, so a start added to it turns CEIL-1 red.
expect_nonempty "CEIL-2 the design's numbers were read from the clone (the table proved)" "${SC_DESIGN:-}"
for SC_D in $SC_DESIGN; do
  SC_K="${SC_D%=*}"; SC_N="$(sc_counted "$SC_K")"
  expect_regex "CEIL-2 $SC_K has a design number and a count (the extractor proved)" '^[0-9]+ [0-9]+$' "${SC_D#*=} ${SC_N:-}"
  [ "$(sc_within "${SC_N:-x}" "${SC_D#*=}")" = 1 ] || echo "§CEILING NAMED MISS: $SC_K starts ${SC_N:-?} programs, over its design number of ${SC_D#*=} by $(( ${SC_N:-0} - ${SC_D#*=} ))"
done

# THE PLANT. A `$(cat …)` put in the tick's path adds one start, and the same predicate that holds the tick to its line
# reads it as over. The clone's own tick.sh is put back after the count.
SC_TICK_SH="$FC_DIR/speed/plain/proj/hooks/poker/tick.sh"; SC_TICK_LINE="$(sc_word tick "$SC_CEILING")"; SC_TICK_N="$(sc_counted tick)"
cp "$SC_TICK_SH" "$TMPROOT/tick.sh.kept"
awk '{ print } !d && /^  poker_verb_tick\(\) \{$/ { print "    sc_planted=\"$(cat /dev/null)\""; d = 1 }' "$TMPROOT/tick.sh.kept" > "$SC_TICK_SH"
expect_eq "CEIL-3 the plant is in the copy's tick (the plant proved)" 1 "$(/usr/bin/grep -c 'sc_planted=' "$SC_TICK_SH")"
SC_PLANT_N="$(cd "$FC_DIR/clone" && SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count tick 2>&1 | sc_n)"
cp "$TMPROOT/tick.sh.kept" "$SC_TICK_SH"
expect_eq "CEIL-3 …it adds one start to the tick (${SC_TICK_N:-none} clean, ${SC_PLANT_N:-none} planted)" "$(( ${SC_TICK_N:-0} + 1 ))" "${SC_PLANT_N:-}"
expect_eq "CEIL-3 …and the tick's row reads the planted count as over its line of ${SC_TICK_LINE:-none}" 0 "$(sc_within "${SC_PLANT_N:-x}" "${SC_TICK_LINE:-0}")"

section "§WALLS: each hook finishes inside its registered limit at 60 ms a start, bar the one named miss"
# fails-when: a hook starts more programs than (its hooks.json limit − 3 s quiet) ÷ 60 ms admits, so it would overrun
# the limit the harness cancels it at. The budget is DERIVED from the hook's own `timeout` in hooks/hooks.json, not
# retyped here, so a limit raised there raises the budget with it. The commit wall (hooks/bash-walls.sh) is the one
# named miss: it is printed with its count and its budget every run and never fails this suite, so
# the miss stays visible until the wall is brought under its limit.
SW_QUIET_MS=3000; SW_MS_PER_START=60   # the quiet margin every hook keeps (3 s, the dispatch wall's own deadline gap), and a start's cost
SW_JSON="$FC_DIR/clone/hooks/hooks.json"
sw_timeout() {  # <script basename> -> its registered timeout in seconds, the first hooks.json command that names it
  awk -v want="$1" '
    index($0, "/hooks/" want "\"") { seen = 1; next }
    seen && index($0, "\"timeout\"") { n = $0; gsub(/[^0-9]/, "", n); print n; exit }
  ' "$SW_JSON"
}
sw_budget() {  # <script basename> -> the programs it may start inside its limit, or nothing if it registers none
  local t; t="$(sw_timeout "$1")"; case "$t" in ''|*[!0-9]*) return 1 ;; esac
  printf '%s' "$(( (t * 1000 - SW_QUIET_MS) / SW_MS_PER_START ))"
}
expect_eq "WALL-0 the dispatch wall's registered limit is read from hooks.json (the extractor proved)" "25" "$(sw_timeout dispatch-preflight.sh)"
expect_eq "WALL-0 …and its start budget is that limit less 3 s quiet at 60 ms a start (the formula proved)" "366" "$(sw_budget dispatch-preflight.sh)"
# THE TABLE: every hook with a registered limit, each count key paired to the hooks.json script it fires. watch.sh is
# left out — its 24-hour limit is no start ceiling. The commit wall leads it as the one named miss.
SW_MISS=wall
SW_HOOKS="wall:bash-walls.sh stop:stop.sh dispatch:dispatch-preflight.sh recorder:execution-recorder.sh ruling:ruling-push.sh guard:canonical-sdlc-governing-skill.sh engage:engage.sh opening:opening-line.sh permission:permission-answer.sh session-start:session-start.sh"
SW_MISS_SEEN=0; SW_PASS_SEEN=0
for SW_H in $SW_HOOKS; do
  SW_KEY="${SW_H%%:*}"; SW_SCRIPT="${SW_H#*:}"
  SW_B="$(sw_budget "$SW_SCRIPT")"; SW_N="$(sc_counted "$SW_KEY")"
  if [ "$SW_KEY" = "$SW_MISS" ]; then
    echo "§WALLS NAMED MISS: the commit wall (${SW_SCRIPT}) starts ${SW_N:-?} programs, over its budget of ${SW_B:-?} by $(( ${SW_N:-0} - ${SW_B:-0} ))"
    [ "${SW_N:-0}" -gt "${SW_B:-0}" ] 2>/dev/null && SW_MISS_SEEN=1
  else
    expect_eq "WALL-1 ${SW_KEY} (${SW_SCRIPT}) starts at most ${SW_B:-?} programs, inside its limit (${SW_N:-none counted})" 1 \
      "$([ "${SW_N:-x}" -le "${SW_B:-0}" ] 2>/dev/null && echo 1 || echo 0)"
    [ "${SW_N:-x}" -le "${SW_B:-0}" ] 2>/dev/null && SW_PASS_SEEN=1
  fi
done
expect_eq "WALL-2 the commit wall is a real miss, so its named-miss line is not vacuous" 1 "$SW_MISS_SEEN"
expect_eq "WALL-3 at least one hook is held under its budget, so the pass side is not empty" 1 "$SW_PASS_SEEN"

section "§WATCHER: the tick starts as many programs under a run the watcher's pass started as by hand"
# fails-when: BIONIC_WATCH_FACTS left out of lib/detach.sh DETACH_SCRUB, which lib/suite.sh BIONIC_SUITE_SCRUB carries, so
# the clone's tick inherits the pass's facts file and answers it (WX-1); the plant inert, so WX-1 proves nothing (WX-2).
SX_F="$TMPROOT/watcher.facts"; : > "$SX_F"
SX_IN="$(cd "$FC_DIR/clone" && BIONIC_WATCH_FACTS="$SX_F" bash -c '. payload/scripts/lib/suite.sh && _bionic_suite_env "" "$PWD" && printf %s "${BIONIC_WATCH_FACTS-}"')"
SX_N="$(cd "$FC_DIR/clone" && BIONIC_WATCH_FACTS="$SX_IN" SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count tick 2>&1 | sc_n)"
SX_PLANT_N="$(cd "$FC_DIR/clone" && BIONIC_WATCH_FACTS="$SX_F" SPEED_DIR="$FC_DIR/speed" bash tests/lib/speed.sh count tick 2>&1 | sc_n)"
expect_eq "WX-1 under what the suite's scrub passes of a watcher's facts file the tick starts ${SC_TICK_N:-none}, as clean" \
  "${SC_TICK_N:-none}" "${SX_N:-}"
expect_eq "WX-2 beside it, handed the file itself, the tick starts more (${SX_PLANT_N:-none}; the plant proved)" 1 \
  "$([ "${SX_PLANT_N:-0}" -gt "${SC_TICK_N:-0}" ] && echo 1 || echo 0)"

finish
