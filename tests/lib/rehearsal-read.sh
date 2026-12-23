# Readers shared by the rehearsal suites: each plays one run state through tests/lib/rehearsal.sh `rehearse`, then reads the
# sandbox's own sheet through the sandbox's own poker. Sourced after assert.sh, resolve-roots.sh, rehearsal.sh and world.sh;
# it defines functions and runs nothing.

# The calendar reading (`_TIME_ISO_AWK`, `time_local`) is the shipped clock's, never a second copy.
# shellcheck source=/dev/null
. "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/time.sh"

# rt_state <state> -> RT_RC, RT_DIR, RT_PLAN, RT_ROOT, RT_LOG of this suite's copy of the rehearsed <state>
rt_state() {
  local w=""
  RT_RC=0; RT_PLAN=""; RT_ROOT=""
  if [ "$RH_LOADED" = 1 ]; then
    w="$(world_get "rh-$1" rh_world "$1" 2> "$WORLD_ROOT/$1.err")" && RT_PLAN="$(cat "$w/$1/plan")" || RT_RC=1
  else
    RT_RC=127
  fi
  RT_DIR="${w:+$w/$1}"; RT_LOG="$RT_DIR/rehearsal.log"
  RT_ROOT="${RT_PLAN%/.bionic/docs/plans/*}"
  [ "$RT_RC" = 0 ] || { printf '    rehearse %s said:\n' "$1"; sed 's/^/    | /' "$WORLD_ROOT/$1.err" 2>/dev/null | tail -25; }
}
# rt_poker <args…> [stdin] -> RT_OUT, RT_ERR, RT_PRC of the sandbox's own poker, run from its root as the bound session
rt_poker() {
  RT_PRC=0
  ( cd "$RT_ROOT" && exec env CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$RT_ROOT/hooks/session-poker.sh" "$@" ) \
    > "$WORLD_ROOT/rt.out" 2> "$WORLD_ROOT/rt.err" || RT_PRC=$?
  RT_OUT="$(cat "$WORLD_ROOT/rt.out")"; RT_ERR="$(cat "$WORLD_ROOT/rt.err")"
}
# rt_approved_head <name> -> the head the run's standing approval of <name> records, asked of the proof library
rt_approved_head() { bash -c '. "$1/proof.sh" && proof_approved_head "$2" "$3"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$RT_PLAN" "$1" 2>/dev/null; }
rt_asks() { printf '%s\n' "$1" | sed -n 's/^ask: key=\([^ ]*\) .*/\1/p' | LC_ALL=C sort | paste -sd' ' -; }
rt_holds() { printf '%s\n' "$1" | sed -n 's/^ask: key=\([^ ]*\) holds=\(.*\) title=.*/\1>\2/p' | LC_ALL=C sort | paste -sd' ' -; }
rt_ran() { /usr/bin/grep -c -F -- "$1" "$RT_LOG" 2>/dev/null; }
# rt_m <sheet> <key> -> a measured line's value alone, the part before its ` — `
rt_m() { printf '%s\n' "$1" | awk -v k="$2: " 'index($0, k) == 1 { v = substr($0, length(k) + 1); i = index(v, " — "); print (i ? substr(v, 1, i - 1) : v); exit }'; }
# rt_sheet <label> <want asks> <want holds> -> the checks that the sandbox's poker prints the state's sheet with its asks
rt_sheet() {
  local lb="$1" want="$2" holds="$3" asks
  rt_poker sitrep "$RT_PLAN"
  expect_eq "$lb-2 the sandbox's poker prints the sheet (exit 0)" "0|yes" \
    "$RT_PRC|$(printf '%s\n' "$RT_OUT" | head -1 | /usr/bin/grep -q '^sheet/v1' && echo yes)"
  asks="$(rt_asks "$RT_OUT")"
  expect_eq "$lb-3 the sheet's ask: lines are exactly the state's asks" "$want" "$asks"
  [ -z "$want" ] || expect_eq "$lb-3a …each holding the row that reads it" "$holds" "$(rt_holds "$RT_OUT")"
  [ -n "$want" ] || expect_eq "$lb-3b …the same sheet read line by line: its tasks are there, and no ask: line" "yes|0" \
    "$([ "$(printf '%s\n' "$RT_OUT" | /usr/bin/grep -c '^task: ')" -ge 1 ] && echo yes)|$(printf '%s\n' "$RT_OUT" | /usr/bin/grep -c '^ask: ')"
}

rt_elapsed_min() {
  rt_m "$1" clock.elapsed | /usr/bin/grep -E '^[0-9]' \
    | awk '{ m = 0; for (i = 2; i <= NF; i++) { if ($i == "h") m += $(i - 1) * 60; if ($i == "min") m += $(i - 1) } print m }'
}

# rt_measured_keys <sitrep.sh> -> the keys of its sitrep_m calls, in order
rt_measured_keys() { sed -n 's/^[[:space:]]*sitrep_m \([a-z][a-z.-]*\) .*/\1/p' "$1" | paste -sd' ' -; }
RT_MEASURED="$(rt_measured_keys "$BIONIC_HOOKS_DIR/poker/sitrep.sh")"
rt_unlabelled() {
  local k l
  [ -n "$RT_MEASURED" ] || { printf 'no-measured-keys '; return 0; }
  for k in $RT_MEASURED; do
    l="$(printf '%s\n' "$1" | /usr/bin/grep -F "$k: " | head -1)"
    case "$l" in "$k: "?*' — '?*' · unit: '*' · source: '?*|"$k: "?*' — '?*' · unit: '*' · basis: '?*) ;; *) printf '%s ' "$k" ;; esac
  done
}
rt_goal_lines() { printf '%s\n' "$1" | sed -n 's/^goal: name=\([^ ]*\) status=\(.*\) measure=.*/\1=\2/p' | paste -sd'|' -; }

# rt_days_near <sheet> -> `clock.forecast=<v> close.predicted=<v>`, <v> near when every day the line names is within one of the
# local date now, far when one is not, missing when the sheet has no such line.
rt_days_near() {
  printf '%s\n' "$1" | TR_TODAY="$(time_local -1 '%Y-%m-%d')" awk "$_TIME_ISO_AWK"'
    BEGIN { t = iso2epoch(ENVIRON["TR_TODAY"] "T00:00:00Z") }
    /^(clock\.forecast|close\.predicted): / && !(($0 ~ /^clock/ ? "clock.forecast" : "close.predicted") in v) {
      k = ($0 ~ /^clock/) ? "clock.forecast" : "close.predicted"; v[k] = (t < 0) ? "far" : "near"; s = $0
      while (match(s, /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) {
        e = iso2epoch(substr(s, RSTART, RLENGTH) "T00:00:00Z"); if (e < 0 || e - t > 86400 || t - e > 86400) v[k] = "far"
        s = substr(s, RSTART + RLENGTH)
      }
    }
    END { printf "clock.forecast=%s close.predicted=%s\n", ("clock.forecast" in v) ? v["clock.forecast"] : "missing", ("close.predicted" in v) ? v["close.predicted"] : "missing" }'
}

# rt_true_state <state> -> the checks that the sheet of a rehearsed state reads true to the person accepting the release
rt_true_state() {
  local TR_ST="$1" TR_SHEET TR_MIN
  RT_ROOT="$RT_DIR/project"; RT_PLAN="$RT_ROOT/$DOOR_PLAN_REL"
  if [ ! -f "$RT_PLAN" ]; then
    expect_eq "TR-0 $TR_ST: the sandbox of its section is there to be read again" "yes" "no"
    return 0
  fi
  rt_poker sitrep "$RT_PLAN"
  TR_SHEET="$RT_OUT"
  TR_MIN="$(rt_elapsed_min "$TR_SHEET")"
  expect_eq "TR-1 $TR_ST: the sheet's clock names the time since the approval, and it is under an hour (it says $TR_MIN min)" "yes" \
    "$([ -n "$TR_MIN" ] && [ "$TR_MIN" -lt 60 ] && echo yes)"
  expect_eq "TR-2 $TR_ST: the predicted close and the forecast name no day but one within a day of today, so neither is weeks out" \
    "clock.forecast=near close.predicted=near" "$(rt_days_near "$TR_SHEET")"
  expect_eq "TR-3 $TR_ST: no task held on you says it is building or gives no note" "" \
    "$(printf '%s\n' "$TR_SHEET" | /usr/bin/grep '^task: .* state=held ' | /usr/bin/grep -vE 'note=waits on ')"
  expect_eq "TR-4 $TR_ST: the plan has no wave number, and the sheet says so" "run.wave: -" \
    "$(printf '%s\n' "$TR_SHEET" | /usr/bin/grep '^run\.wave: ')"
}

# rt_facts_state <state> -> the checks that the sheet of a rehearsed state states its facts true
rt_facts_state() {
  local TR_ST="$1" TR_SHEET TR_N
  RT_ROOT="$RT_DIR/project"; RT_PLAN="$RT_ROOT/$DOOR_PLAN_REL"
  if [ ! -f "$RT_PLAN" ]; then
    expect_eq "FA-0 $TR_ST: the sandbox of its section is there to be read again" "yes" "no"
    return 0
  fi
  rt_poker sitrep "$RT_PLAN"
  TR_SHEET="$RT_OUT"
  expect_eq "FA-0b $TR_ST: every measured line is there and names what it measures, its unit and its source; no metric. line" "|0|yes" \
    "$(rt_unlabelled "$TR_SHEET")|$(printf '%s\n' "$TR_SHEET" | /usr/bin/grep -c '^metric\.')|$(printf '%s\n' "$TR_SHEET" | /usr/bin/grep -q '^clock\.now: ' && echo yes)"
  expect_eq "FA-1 $TR_ST: the sheet's goal: lines, one per declared goal, met, not met and not measured" \
    "shown=met|asks=not met|walked=not measured" "$(rt_goal_lines "$TR_SHEET")"
  TR_N="$(rt_m "$TR_SHEET" work.task-time | sed -n 's/^\([0-9][0-9]*\) tasks*[,:].*/\1/p')"
  expect_eq "FA-2 $TR_ST: $TR_N landed task(s) with a launch, under 3: the close is unscaled, build tasks at 1×, and the basis says so" "yes|yes|yes" \
    "$([ -n "$TR_N" ] && [ "$TR_N" -lt 3 ] && echo yes)|$([ "$(rt_m "$TR_SHEET" close.predicted)" = "$(rt_m "$TR_SHEET" close.unscaled)" ] && echo yes)|$(printf '%s\n' "$TR_SHEET" | /usr/bin/grep '^close\.predicted: ' | /usr/bin/grep -q 'basis: .*at 1×.*under 3' && echo yes)"
  expect_eq "FA-2b $TR_ST: pace states two shares of one unit, the work landed and the forecast time used" "yes|yes" \
    "$(rt_m "$TR_SHEET" pace.work-landed | /usr/bin/grep -qE '^[0-9]+%$' && echo yes)|$(rt_m "$TR_SHEET" pace.time-used | /usr/bin/grep -qE '^[0-9]+%$' && echo yes)"
  expect_eq "FA-3 $TR_ST: correctness names the suites run by their last run and the whole run" "yes|yes" \
    "$(rt_m "$TR_SHEET" tests.suites-run | /usr/bin/grep -qE '^[0-9]+: [0-9]+ green, [0-9]+ red$' && echo yes)|$(rt_m "$TR_SHEET" tests.whole-run | /usr/bin/grep -qE "^(not run yet|(green|red) at [0-9a-f]{8}, ([0-9]+/[0-9]+|\\?/\\?)|no whole run at [0-9a-f]{8}: in its place ([0-9]+/[0-9]+|\\?/\\?) at [0-9a-f]{8}, (1 landing|([02-9]|[1-9][0-9]+) landings) since(; red there: [^ ;]+ (green since at [0-9a-f]{8} \\([^)]+\\)|not since)(; [^ ;]+ (green since at [0-9a-f]{8} \\([^)]+\\)|not since))*)?|red at [0-9a-f]{8}, not in this head's history|[0-9]+ of (1 landing|([02-9]|[1-9][0-9]+) landings) not covered since green at [0-9a-f]{8}: [0-9a-f]{8}( and [0-9]+ more)?|no whole run in this head's history; the newest, at [0-9a-f]{8}, passed)\$" && echo yes)"
  expect_eq "FA-4 $TR_ST: no task's note counts what it leaves out (FA-1 read the same sheet)" "0" \
    "$(printf '%s\n' "$TR_SHEET" | /usr/bin/grep '^task: ' | /usr/bin/grep -cE ' note=.* \+[0-9]+$')"
}
