#!/bin/bash
# Tests for the watcher's pass: `session-poker.sh tick --watch`, one pass of the tick with no model. It runs the tick once,
# then says one thing by its exit code: quiet (nothing in the tick's print asks for an act) or wake (an act is owed), in
# which case stdout is exactly one line of at most 120 characters. The codes, the ceiling and the interval's bounds are
# named once in payload/scripts/lib/patrol.sh, and this suite reads them from there.
# Fixture fidelity: every world is built with the session-poker suite's builders (tests/session-poker.prelude.sh); the
# pass is the shipped hooks/session-poker.sh, never a copy. §ONLY-PERSON's turn end alone runs from a payload copy, whose
# table differs from the shipped one in the turn end's limit only.
# Anti-vacuity: every quiet pass's empty stdout sits beside a wake on the same extractor in the same world, and every
# "tick ran" claim reads the tick's own count line (BIONIC_COUNT).
# Usage: bash tests/watch.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

. "$(dirname "$0")/watch.prelude.sh"

expect_eq "precondition: the library names the wake code" "2" "$WP_WAKE"
expect_regex "precondition: …and the line's ceiling, the default interval and the ceiling on it" \
  '^[0-9]+ [0-9]+ [0-9]+ [0-9]+ [0-9]+$' "$WP_QUIET $WP_REST $WP_MAX $WP_IV_DEF $WP_IV_MAX"

section "§QUIET: three passes over an unchanged run exit quiet, each runs its tick, and none writes the session's marks (AC-9.1, the hermetic half)"
plant_answer "$WP_TR" fresh "busy:running"
RQ="$(wp_quiet_world wp-quiet)"; WQ_M="$(digest_of "$RQ") $RQ/.bionic/tmp/line-told-$SID.state"
for f in $WQ_M; do echo planted > "$f"; done
for n in 1 2 3; do
  wp_pass "$RQ"
  expect_eq "Q$n pass $n exits quiet, prints nothing, and ran its tick" "$WP_QUIET||1" "$WP_RC|$WP_OUT|$(wp_ran)"
done
expect_eq "Q4 the session's digest and told file are byte for byte as planted" "planted planted" "$(cat $WQ_M | xargs)"
gate_line lead leaves-the-machine "git push origin wave/99-q" >> "$(gate_of "$RQ")"
wp_pass "$RQ"
expect_eq "Q5 the same world with a request denied: the pass wakes" "$WP_WAKE" "$WP_RC"
expect_nonempty "Q5.a …and stdout carries its line" "$WP_OUT"

section "§GATE: a denied reserved request wakes the pass with the gate act, and its ask is open on the register (AC-12.3)"
plant_answer "$WP_TR" fresh "busy:running"
RG="$(wp_quiet_world wp-gate)"
wp_pass "$RG"; wp_pass "$RG"
expect_eq "G0 precondition: the world is quiet before the request" "$WP_QUIET" "$WP_RC"
gate_line busy leaves-the-machine "git push origin wave/99-fx" >> "$(gate_of "$RG")"
wp_pass "$RG"
WK_GATE="$WP_OUT"
expect_eq "G1 a denied reserved request: the pass exits with the wake code" "$WP_WAKE" "$WP_RC"
expect_regex "G1.a …its line is the gate act, naming the category" '^bionic watch: GATE leaves-the-machine' "$WK_GATE"
expect_contains "G1.b …and that it goes to the person" "person" "$WK_GATE"
expect_eq "G1.c …one line" "1" "$(wp_lines "$WK_GATE")"
expect_true "G1.d …of at most $WP_MAX characters ($(wp_len "$WK_GATE"))" test "$(wp_len "$WK_GATE")" -le "$WP_MAX"
expect_contains "G2 …and the request's ask is open on the person's register" "gate:" "$(wp_owed "$RG" owed_list | cut -f1)"
wp_pass "$RG"
expect_eq "G3 the next pass, the ask unsent (no channel), wakes again for the same request" "$WP_WAKE|$WK_GATE" "$WP_RC|$WP_OUT"
expect_contains "G3.b …while the ask stays open" "gate:" "$(wp_owed "$RG" owed_list | cut -f1)"
( cd "$RG" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_HOOKS_DIR/session-sweeper.sh" ack busy --by human --reason abandoned ) >/dev/null 2>&1
wp_pass "$RG"
expect_eq "G4 its asker acked: the request no longer stands, no wake, and its ask is closed" "no|" \
  "$([ "$WP_RC" = "$WP_WAKE" ] && echo yes || echo no)|$(wp_owed "$RG" owed_list | cut -f1 | grep gate:)"

# wp_why <repo> -> the fact the tick says keeps the run off the rest, or `rest`: one plain tick, its watch facts read
wp_why() {
  rm -f "$TMPROOT/wp.facts"
  ( cd "$1" && exec env CLAUDE_CODE_SESSION_ID="$SID" BIONIC_WATCH_FACTS="$TMPROOT/wp.facts" bash "$POKER" tick ) \
    >/dev/null 2>&1
  sed -n 's/^watch-facts\/v[0-9]*|.*rest=\([a-z]*\).*$/\1/p' "$TMPROOT/wp.facts" 2>/dev/null | head -1 | grep -q '^yes$' \
    && { printf 'rest'; return; }
  sed -n 's/^.*|why=\([^|]*\).*$/\1/p' "$TMPROOT/wp.facts" 2>/dev/null | head -1
}
WP_SH="$(printf 'b%.0s' $(seq 40))"
wp_pr_line() { printf 'run/v1|ev=published|part=pr|url=https://host.invalid/o/r/pull/7|branch=wave/01-fixture|commit=%s|base=main|at=2026-11-18T00:00:00Z\n' "$WP_SH"; }

section "§ONLY-PERSON: with no row, nothing ready, no run, no pull request and every open ask the person's, the pass returns the rest code (AC-10.1, the hermetic half)"
wp_person_world wp-person
RP="$WP_R"; PP="$WP_PLAN"
wp_pass "$RP"
expect_eq "OP0 the person's world with no ask open is quiet, not a rest: nothing has put anything to the person" \
  "$WP_QUIET|" "$WP_RC|$WP_OUT"
expect_eq "OP0.a …and the tick's facts name that" "no-ask" "$(wp_why "$RP")"
wp_ask "$RP" "$PP" owed_open approve:step3 "approval: step3" "the plan is put to you"
wp_pass "$RP"
expect_eq "OP1 the plan's approval put to the person and nothing else open: the pass exits with the rest code" "$WP_REST" "$WP_RC"
expect_eq "OP1.a …and prints nothing on stdout" "" "$WP_OUT"
expect_eq "OP1.b …the tick ran behind it" "1" "$(wp_ran)"
wp_pass "$RP"
expect_eq "OP2 the next pass over the same resting state, its print unchanged, rests again" "$WP_REST|" "$WP_RC|$WP_OUT"
expect_eq "OP2.a …and the tick's facts say rest" "rest" "$(wp_why "$RP")"
wp_ask "$RP" "$PP" owed_open waive:Q1 "waiver: Q1" "review Q1 is waived"
wp_ask "$RP" "$PP" owed_answer waive:Q1 no
wp_pass "$RP"
expect_ne "OP3 one ask more, answered so it waits on its review's run: the pass does not rest" "$WP_REST" "$WP_RC"
expect_eq "OP3.a …the tick's facts name the ask on an event" "ask-on-event" "$(wp_why "$RP")"
wp_ask "$RP" "$PP" owed_close waive:Q1 "the review passed"
wp_pass "$RP"
expect_eq "OP3.b …and with that ask closed the same world rests again" "$WP_REST" "$WP_RC"
wp_pr_line >> "$(plan_fixture_log "$PP")"
seal_fixture "$PP" "$(plan_fixture_log "$PP")"
wp_pass "$RP"
expect_ne "OP4 the same world with its pull request published: the pass does not rest" "$WP_REST" "$WP_RC"
expect_eq "OP4.a …the tick's facts name the pull request" "pull-request" "$(wp_why "$RP")"

wp_person_world wp-unread
RU="$WP_R"; PU="$WP_PLAN"
wp_ask "$RU" "$PU" owed_open approve:step3 "approval: step3" "the plan is put to you"
wp_pass "$RU"
expect_eq "OP5 precondition: the readable world with the approval put rests" "$WP_REST" "$WP_RC"
chmod 000 "$PU"
wp_pass "$RU"
WK_PU="$WP_OUT"
expect_eq "OP6 the bound plan made unreadable: the pass wakes" "$WP_WAKE" "$WP_RC"
expect_regex "OP6.a …its line names the plan and the person" '^bionic watch: PLAN unreadable - .*person' "$WK_PU"
expect_eq "OP6.b …one line" "1" "$(wp_lines "$WK_PU")"
expect_true "OP6.c …of at most $WP_MAX characters ($(wp_len "$WK_PU"))" test "$(wp_len "$WK_PU")" -le "$WP_MAX"
wp_pass "$RU"
expect_eq "OP7 the next pass over the same unreadable plan wakes again: the fact holds" "$WP_WAKE|$WK_PU" "$WP_RC|$WP_OUT"
expect_eq "OP7.a …the tick's facts name the plan" "plan-unreadable" "$(wp_why "$RU")"
chmod 644 "$PU"; wp_pass "$RU"
expect_eq "OP8 …readable again: the pass rests" "$WP_REST|" "$WP_RC|$WP_OUT"

section "§ON-YOU: with no row open, the run not delivered and an ask open on the person, the tick says ON-YOU with the ask and its age (AC-20.1)"
wp_tick() { ( cd "$1" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" tick ) 2>/dev/null; }
wp_decision() { printf '%s\n' "$1" | sed -n 's/^poker-tick\/v[0-9]*|.*|decision=\([^|]*\)|.*$/\1/p' | tail -1; }
wp_person_world wp-on-you
RY="$WP_R"; PY="$WP_PLAN"
WY0="$(wp_tick "$RY")"
expect_eq "OY0 precondition: the person's world with no ask open decides QUIET (the extractor reads the tick's own line)" \
  "QUIET" "$(wp_decision "$WY0")"
BIONIC_NOW_EPOCH="$(( $(date -u +%s) - 720 ))" wp_ask "$RY" "$PY" owed_open approve:step3 "approval: step3" "the plan is put to you"
WY1="$(wp_tick "$RY")"
expect_eq "OY1 the plan's approval open on the person: the decision line reads ON-YOU" "ON-YOU" "$(wp_decision "$WY1")"
expect_regex "OY1.a …above it one ON-YOU line naming the ask and how long it has been open" \
  '^poker: ON-YOU — .*approve:step3 open 12m [0-9]+s' "$(printf '%s\n' "$WY1" | grep '^poker: ON-YOU ')"
expect_absent "OY1.b …and no QUIET line beside it" "poker: QUIET" "$WY1"
expect_eq "OY1.c …the tick's last line is its decision line" "yes" \
  "$(printf '%s\n' "$WY1" | tail -1 | grep -q '^poker-tick/v1|' && echo yes)"
expect_eq "OY2 the watch facts read the same answer: rest" "rest" "$(wp_why "$RY")"
WY3="$(wp_tick "$RY")"
expect_regex "OY3 the next tick over the same facts is the unchanged line, its band ON-YOU" \
  '^poker: unchanged since .* — decision=ON-YOU$' "$(printf '%s\n' "$WY3" | tail -1)"
wp_ask "$RY" "$PY" owed_close approve:step3 "approved"
WY4="$(wp_tick "$RY")"
expect_eq "OY4 the ask closed: the band falls back to QUIET" "QUIET" "$(wp_decision "$WY4")"

section "§UNCHANGED-KEPT: of two passes over an unchanged run with no pull request open, the second runs no tick (AC-1.9)"
# fails-when: a pass keeps its look only while a pull request is open, so every pass over a run that nothing out holds
# runs the whole tick; a kept pass loses the rest code; a kept look outlives a change the tick reads (a denied request,
# an ask put); or a look is kept while a row is out, whose cadence and duration the tick's clock reads.
wk_pass() {  # <repo> <stem> <n> -> one pass with the look file <stem>.look; counts in <stem>.count.<n>
  : > "$TMPROOT/$2.count.$3"
  BIONIC_WATCH_LOOK="$TMPROOT/$2.look" BIONIC_COUNT="$TMPROOT/$2.count.$3" wp_pass "$1"
  WK_TABLE="$(awk '$1 == "table" { n++ } END { print n + 0 }' "$TMPROOT/$2.count.$3")"
  WK_TICK="$([ "$(wp_ran "$TMPROOT/$2.count.$3")" = 0 ] && echo none || echo ran)"
}
wp_person_world wk-none; RK="$WP_R"; PK="$WP_PLAN"; : > "$TMPROOT/wk.look"
wk_pass "$RK" wk 1
expect_eq "UK1 the first pass over the person's world with no ask runs the tick and is quiet (the table read: $WK_TABLE)" \
  "$WP_QUIET|ran|yes" "$WP_RC|$WK_TICK|$([ "$WK_TABLE" -gt 0 ] && echo yes)"
wk_pass "$RK" wk 2
expect_eq "UK2 the second pass over the unchanged run runs no tick: the table unread" \
  "$WP_QUIET||none|0" "$WP_RC|$WP_OUT|$WK_TICK|$WK_TABLE"
gate_line lead leaves-the-machine "git push origin wave/99-q" >> "$(gate_of "$RK")"
wk_pass "$RK" wk 3
expect_eq "UK3 a request denied since: the next pass runs the tick and wakes" "$WP_WAKE|ran" "$WP_RC|$WK_TICK"
wp_person_world wk-rest; RK="$WP_R"; PK="$WP_PLAN"; : > "$TMPROOT/wkr.look"
wk_pass "$RK" wkr 1
wp_ask "$RK" "$PK" owed_open approve:step3 "approval: step3" "the plan is put to you"
wk_pass "$RK" wkr 2
expect_eq "UK4 the plan's approval put since the kept look: the pass runs the tick and rests" "$WP_REST|ran" "$WP_RC|$WK_TICK"
wk_pass "$RK" wkr 3
expect_eq "UK5 the next pass over the resting run, no channel declared, runs no tick and rests" "$WP_REST||none" \
  "$WP_RC|$WP_OUT|$WK_TICK"
plant_answer "$WP_TR" fresh "busy:running"
RK="$(wp_quiet_world wk-row)"; : > "$TMPROOT/wkw.look"
wk_pass "$RK" wkw 1; WK_R1="$WP_RC|$WK_TICK"
wk_pass "$RK" wkw 2
expect_eq "UK6 with a row out, two passes over the unchanged run each run the tick: the clock reads the row" \
  "$WP_QUIET|ran $WP_QUIET|ran" "$WK_R1 $WP_RC|$WK_TICK"

section "§STAYS: an active row with nothing changing, and no row but a detached run, never rest (AC-10.4, the pass's half)"
wp_person_world wp-stays-row
RA="$WP_R"
wp_ask "$RA" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
wp_pass "$RA"
expect_eq "ST0 precondition: the world with no row rests" "$WP_REST" "$WP_RC"
add_row "$RA" name=busy deliverable="$RA/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
plant_answer "$WP_TR" fresh "busy:running"
WP_ST=""
for n in 1 2 3 4 5 6 7 8 9 10; do wp_pass "$RA"; WP_ST="$WP_ST$WP_RC "; done
expect_eq "ST1 one active row and nothing changing: ten passes, none rests and none wakes after the first" \
  "$(printf '%s ' $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET $WP_QUIET)" \
  "${WP_ST#* }"
expect_ne "ST1.a …nor the first" "$WP_REST" "${WP_ST%% *}"
expect_eq "ST1.b …the tick's facts name the open row" "open-row" "$(wp_why "$RA")"

wp_person_world wp-stays-run
RD="$WP_R"
wp_ask "$RD" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
mkdir -p "$TMPROOT/shim" "$RD/.bionic/tmp/runs"
WP_RUNLOG="$RD/.bionic/tmp/runs/regression@bbbbbbbb.log"; : > "$WP_RUNLOG"
wp_run_shim
bash "$TMPROOT/shim/booked.sh" --run-log "$WP_RUNLOG" >/dev/null 2>&1 &
WP_RUNPID=$!
roster_row_fixture status=run session="$SID" name=regression@bbbbbbbb agent_id= launched_at="$(iso_ago 60)" \
  subagent_type=bionic:test-runner model= waiver="a whole run the tick started, not an agent: its log and its proof are its record" \
  suites_allowed=run.sh suites_source=DECLARED tool_use_id= plan="$WP_PLAN" \
  run_log="$WP_RUNLOG" run_pid="$WP_RUNPID" run_started_at="$(iso_ago 60)" >> "$(roster_of "$RD")"
WP_ST=""
for n in 1 2 3 4 5 6 7 8 9 10; do wp_pass "$RD"; WP_ST="$WP_ST$WP_RC "; done
expect_eq "ST2 no row but a live detached run: ten passes, none rests" "" \
  "$(printf '%s\n' $WP_ST | grep -x "$WP_REST")"
expect_eq "ST2.a …each pass ran: ten codes read" "10" "$(printf '%s\n' $WP_ST | grep -c .)"
expect_eq "ST2.b …the tick's facts name the detached run" "detached-run" "$(wp_why "$RD")"
kill "$WP_RUNPID" 2>/dev/null; wait "$WP_RUNPID" 2>/dev/null
printf '0\n' > "$WP_RUNLOG.rc"
wp_pass "$RD"
expect_eq "ST3 …and once the run has ended the same world rests" "$WP_REST" "$WP_RC"

# wp_tabled_world <label> [<plan row>...] -> WP_R, WP_PLAN: a bound run at step 4 on a plan holding those rows, or on a
# plan with no `## Tasks` section when given none
wp_tabled_world() {
  WP_R="$(make_repo "$1")"; new_roster "$WP_R"; bound_ago "$WP_R"; shift
  WP_PLAN="$(sp_plan_at_step "$WP_R" 4 "$@")"
  [ "$#" -gt 0 ] || { awk '/^## / { s = ($0 ~ /^## Tasks/) } !s' "$WP_PLAN" > "$WP_PLAN.nt" && mv "$WP_PLAN.nt" "$WP_PLAN"; }
  bind_marker "$WP_R" "$WP_PLAN"
}
WT_ROW='| T1 | 4 | build | a row | busy | — | 60 | REQ-x | a.sh | active |'
# wp_still <label> <repo>: one pass that ran its tick, did not wake and printed nothing
wp_still() {
  wp_pass "$2"
  expect_eq "$1" "1|1|" "$(wp_ran)|$([ "$WP_RC" != "$WP_WAKE" ] && echo 1)|$WP_OUT"
}
# wp_names_gone <label> <repo>: a pass afresh that wakes naming the one row GONE
wp_names_gone() {
  forget_digest "$2"; wp_pass "$2"
  expect_eq "$1" "$WP_WAKE|1" "$WP_RC|$(printf '%s\n' "$WP_OUT" | grep -c '^bionic watch: GONE T1 - ')"
}
# wp_orphaned <label> <repo> <row>: the plan holds the one row, active, with no roster row to hold it: the pass names it
wp_orphaned() {
  sp_plan_at_step "$2" 4 "$3" >/dev/null; new_roster "$2"; wp_names_gone "$1" "$2"
}
wp_tabled_world wp-stays-notable
wp_still "ST4 a bound run whose plan has no task table and nothing dispatched: the pass stays quiet" "$WP_R"
wp_orphaned "ST4.a …and the same world with one active row on no roster wakes, so the quiet was the table's absence" "$WP_R" "$WT_ROW"
wp_tabled_world wp-stays-at-work "$WT_ROW"
add_row "$WP_R" name=busy row=T1 plan="$WP_PLAN" deliverable="$WP_R/never-written.md" duration="4 hours" \
  launched_at="$(iso_ago 60)" progress="$WP_R/busy.progress.md" cadence=15m
: > "$WP_R/busy.progress.md"; plant_answer "$WP_TR" fresh "busy:running"
wp_still "ST5 the one active row's agent at work inside its time, its notes inside their interval: the pass stays quiet" "$WP_R"
wp_orphaned "ST5.a …and with that agent on no roster the same row wakes" "$WP_R" "$WT_ROW"
wp_tabled_world wp-stays-run-for "$WT_ROW"
WP_RUNLOG="$WP_R/.bionic/tmp/runs/regression-T1.log"; mkdir -p "${WP_RUNLOG%/*}"; : > "$WP_RUNLOG"
bash "$TMPROOT/shim/booked.sh" --run-log "$WP_RUNLOG" >/dev/null 2>&1 &
WP_RUNPID=$!
roster_row_fixture status=run session="$SID" name=regression-T1 agent_id= launched_at="$(iso_ago 60)" waiver="a whole run, not an agent" \
  plan="$WP_PLAN" for=T1 run_log="$WP_RUNLOG" run_pid="$WP_RUNPID" run_started_at="$(iso_ago 60)" >> "$(roster_of "$WP_R")"
wp_still "ST6 the one active row on no agent's roster, a live whole run started for it: the pass stays quiet" "$WP_R"
kill "$WP_RUNPID" 2>/dev/null; wait "$WP_RUNPID" 2>/dev/null; printf '0\n' > "$WP_RUNLOG.rc"
wp_names_gone "ST6.a …and once that run has ended the same row wakes" "$WP_R"


section "§HUNG: a pass past its limit is ended and counted, and the watcher goes on; a signal rests it killed"
RHG="$(make_repo wh-hung)"; WH_HUNG="$TMPROOT/hung.log"
WH_HOOK="$OW_H/watch.sh" wh_start "$RHG" Stop BIONIC_WATCH_PASS_LIMIT=1 OW_LOG="$WH_HUNG"
hg_n() { cat "$WH_HUNG" 2>/dev/null | wc -l | tr -d ' '; }
hg_until() { local i=0; until [ "$(hg_n)" -ge "$1" ] || [ "$i" -ge "$2" ]; do sleep 0.1; i=$((i + 1)); done; }
hg_until 1 600; hg_until 2 35
expect_eq "HG1 a pass hung, the limit and interval 1 s: a second pass inside 3.5 s, one failure" \
  "2|1" "$(hg_n)|$(wh_field "$RHG" fails)"
wh_kill
expect_eq "HG2 …a signal ends the watcher: the record rests, killed" "resting|killed" "$(wh_field "$RHG" state)|$(wh_field "$RHG" why)"

section "§BACKOFF: a pass longer than the interval is followed by an equal rest; a pass ended at its limit rests the interval"
# The shipped watcher runs over its own stub pass: it logs its start and end in ms, sleeps BO_SLEEP, and exits quiet.
BO_H="$TMPROOT/bo/hooks"; mkdir -p "$BO_H"; ln -s "$WP_LIB/.." "$BO_H/../scripts"; ln -s "$WH_HOOK" "$BO_H/watch.sh"
cat > "$BO_H/session-poker.sh" <<'BOEOF'
#!/bin/bash
[ "$1" = tick ] || { echo 1; exit 0; }
ms() { perl -MTime::HiRes=time -e 'printf "%d", time * 1000'; }
echo "s $(ms)" >> "$BO_LOG"; sleep "$BO_SLEEP"; echo "e $(ms)" >> "$BO_LOG"; exit 0
BOEOF
bo_n() { grep -c "^$1 " "$BO_LOG" 2>/dev/null; }
# bo_t <s|e> <n> -> the <n>th stamp of that kind, in ms
bo_t() { awk -v k="$1" -v n="$2" '$1 == k && ++c == n { print $2 }' "$BO_LOG"; }
# bo_run <name> <pass seconds> <s|e> <count> [env...] -> BO_LOG: the watcher run until <count> stamps of that kind, then ended
bo_run() {
  local r i=0; r="$(make_repo "bo-$1")"; wh_fast "$r"; BO_LOG="$TMPROOT/bo-$1.log"; : > "$BO_LOG"
  WH_HOOK="$BO_H/watch.sh" wh_start "$r" Stop BO_LOG="$BO_LOG" BO_SLEEP="$2" "${@:5}"
  until [ "$(bo_n "$3")" -ge "$4" ] || [ "$i" -ge 600 ]; do sleep 0.1; i=$((i + 1)); done
  wh_kill
}
bo_run slow 2 e 3
BO_G1=$(( $(bo_t s 2) - $(bo_t e 1) )); BO_G2=$(( $(bo_t s 3) - $(bo_t e 2) ))
expect_eq "BO1 precondition: three passes of two seconds ran" "3" "$(bo_n e)"
expect_true "BO1.a a pass of 2 s is followed by a rest of 2 s: pass 1 to pass 2 ($BO_G1 ms)" test "$BO_G1" -ge 2000
expect_true "BO1.b …and pass 2 to pass 3 ($BO_G2 ms)" test "$BO_G2" -ge 2000
bo_run quick 0.2 e 3
BO_G1=$(( $(bo_t s 2) - $(bo_t e 1) )); BO_G2=$(( $(bo_t s 3) - $(bo_t e 2) ))
expect_eq "BO2 precondition: three passes of 0.2 s ran" "3" "$(bo_n e)"
expect_true "BO2.a a pass shorter than the interval rests the interval, no less ($BO_G1 ms)" test "$BO_G1" -ge 1000
expect_true "BO2.b …and no more ($BO_G2 ms)" test "$BO_G2" -lt 2000
bo_run limit 30 s 2 BIONIC_WATCH_PASS_LIMIT=2
BO_D=$(( $(bo_t s 2) - $(bo_t s 1) ))
expect_true "BO3 a pass ended at its limit of 2 s rests the interval of 1 s, not its own length: start to start $BO_D ms" \
  test "$BO_D" -ge 2900 -a "$BO_D" -lt 4000

section "§NO-REST: on a wait on the person whose ask was never sent, the watcher stays up, its record says it waits on the person, and the ask is sent (AC-19.4)"
wp_person_world wh-person
RHP="$WP_R"; wh_fast "$RHP"
wp_ntfy_stub
wp_ask "$RHP" "$WP_PLAN" owed_open approve:step3 "approval: step3" "the plan is put to you"
expect_eq "HP0 precondition: the plan's approval is the one open ask, never sent" "approve:step3" "$(wp_owed "$RHP" owed_unsent)"
wh_start "$RHP" Stop PATH="$TMPROOT/nr-bin:$PATH"; wh_up "$RHP" 2
expect_eq "HP1 two passes over the wait, and the watcher is still up, silent" "2|up||" "$WH_SEEN|$WH_UP|$WH_OUT|$WH_ERR"
expect_eq "HP1.a …its record says it watches, waiting on the person" "watching|$WH_PID|person" \
  "$(wh_field "$RHP" state)|$(wh_field "$RHP" pid)|$(wh_field "$RHP" wait)"
expect_contains "HP1.b …and the pass sent the ask, with no turn" "the plan is put to you" "$(cat "$TMPROOT/nr.calls" 2>/dev/null)"
expect_eq "HP1.c …so nothing is unsent" "" "$(wp_owed "$RHP" owed_unsent)"
gate_line lead leaves-the-machine "git push origin wave/99-p" >> "$(gate_of "$RHP")"
wh_wait
expect_eq "HP2 a request denied while it waits: the watcher wakes" "$WP_WAKE" "$WH_RC"
expect_regex "HP2.a …its line on stderr" '^bionic watch: GATE ' "$WH_ERR"
PATH="$TMPROOT/nr-bin:$PATH" wp_pass "$RHP"
expect_eq "HP3 …and once its ask is sent, the next pass owes no GATE: it rests" "$WP_REST|" "$WP_RC|$WP_OUT"

section "§ONLY-PERSON (the stop line): the turn-end hook says once, in one line, that the watch waits on the person and sends until they reply (AC-10.2)"
# These rows judge the line, not the deadline: the turn end runs from a copy of the payload whose table
# (scripts/lib/ceilings.sh) gives it a limit no row here reaches, so a loaded machine cannot refuse it at the shipped
# deadline while a row waits on the watcher's first pass. hook-timeout.test.sh §TURN-END drives the shipped deadline.
WS_PLUG="$TMPROOT/ws-plug"
mkdir -p "$WS_PLUG" && cp -RL "$BIONIC_SCRIPTS_DIR/payload/." "$WS_PLUG/" 2>/dev/null
sed -i.bak '/^SC_LIMIT=/s/stop=[0-9]*/stop=900/' "$WS_PLUG/scripts/lib/ceilings.sh"
WS_HOOK="$WS_PLUG/hooks/stop.sh"
expect_eq "OPL0 precondition: the turn end's copy holds it 897 s past its start (the copy's table proved)" "897" \
  "$(/bin/bash -c '. "$1" && sc_deadline stop && printf "%s" "$SC_S"' _ "$WS_PLUG/scripts/lib/ceilings.sh")"
WS_LINE_WANT="bionic watch: waiting on you - it sends again until you reply"
printf 'topic-from=cron.env:BIONIC_NTFY_TOPIC\n' > "$WP_CFG/bionic/notify"
# ws_tx <repo> <prompt time> -> a transcript of one person's prompt, kept outside the repo as the platform keeps it
ws_tx() {
  jq -nc --arg t "$2" '{type:"user",uuid:"u-ws",isSidechain:false,userType:"external",timestamp:$t,
    message:{role:"user",content:"over to you"}}' > "$TMPROOT/ws-tx-${1##*/}.jsonl"
  printf '%s' "$TMPROOT/ws-tx-${1##*/}.jsonl"
}
# ws_stop <repo> <transcript> [env...] -> WS_OUT WS_ERR WS_RC: the turn-end hook; WS_BG the running agents (JSON),
# WS_ACTIVE the platform's stop_hook_active
ws_stop() {
  local repo="$1" tx="$2"; shift 2
  jq -nc --arg s "$SID" --arg c "$repo" --arg t "$tx" --argjson bg "${WS_BG:-[]}" --argjson a "${WS_ACTIVE:-false}" \
    '{session_id:$s,transcript_path:$t,cwd:$c,hook_event_name:"Stop",stop_hook_active:$a,background_tasks:$bg}' > "$TMPROOT/ws.in"
  ( cd "$repo" && exec env CLAUDE_PROJECT_DIR= CLAUDE_CODE_SESSION_ID="$SID" BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 \
      BIONIC_PROBE_FREE_PCT=80 BIONIC_PROBE_SWAP_PCT=0 "$@" bash "$WS_HOOK" < "$TMPROOT/ws.in" ) > "$TMPROOT/ws.out" 2> "$TMPROOT/ws.err"
  WS_RC=$?; WS_OUT="$(cat "$TMPROOT/ws.out")"; WS_ERR="$(cat "$TMPROOT/ws.err")"
}
ws_line() { printf '%s' "$WS_OUT" | jq -r '.systemMessage // ""' 2>/dev/null; }
# ws_rest <repo> <why> <at> [digest] -> the watch record resting, and the digest the resting pass left
ws_rest() {
  printf 'state=resting\nwhy=%s\nat=%s\n' "$2" "$3" > "$(wh_rec "$1")"
  [ -z "${4:-}" ] || printf 'tick-digest/v1\ndigest=%s\nat=%s\n' "$4" "$3" > "$1/.bionic/tmp/tick-digest-$SID.state"
}
# ws_wait <repo> <pid> <at> [digest] -> the watch record naming <pid> watching, waiting on the person since <at>
ws_wait() {
  printf 'state=watching\npid=%s\nwait=person\nat=%s\n' "$2" "$3" > "$(wh_rec "$1")"
  [ -z "${4:-}" ] || printf 'tick-digest/v1\ndigest=%s\nat=%s\n' "$4" "$3" > "$1/.bionic/tmp/tick-digest-$SID.state"
}
ws_iso() { date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "-$1 seconds" +%Y-%m-%dT%H:%M:%SZ; }
# ws_claimed <repo>: wait for wh_start's watcher to claim, as an earlier turn end's has in a live session
ws_claimed() { local i=0; while [ ! -f "$(wh_rec "$1")" ] && [ "$i" -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; }
ws_watching() {  # <repo> <pid> <claimed seconds ago> -> the record naming a live watcher
  printf 'state=watching\npid=%s\nstart=%s\nat=%s\n' "$2" "$(_slots_since "$2")" \
    "$(ws_iso "$3")" > "$(wh_rec "$1")"
}
# ws_late_wait <repo> <digest> <seconds>: a watcher claims now and waits on the person <seconds> later, in the background
ws_late_wait() {
  sleep 3600 & WS_LATE=$!; ws_watching "$1" "$WS_LATE" 0
  ( sleep "$3"; ws_wait "$1" "$WS_LATE" "$(ws_iso 0)" "$2" ) & WS_LATE_REST=$!  # clock-wait: the case is a write after the hook started
}
ws_late_done() { wait "$WS_LATE_REST" 2>/dev/null; kill "$WS_LATE" 2>/dev/null; wait "$WS_LATE" 2>/dev/null; }
require_helpers ws_tx ws_stop ws_line ws_rest ws_wait ws_iso ws_claimed ws_watching ws_late_wait ws_late_done

wp_person_world ws-race
RWS="$WP_R"; wh_fast "$RWS"
wp_ask "$RWS" "$WP_PLAN" owed_open approve:release "approval: release" "the release card is put to you"
WS_TX="$(ws_tx "$RWS" "$(ws_iso 120)")"
wh_start "$RWS" Stop; ws_claimed "$RWS"; ws_stop "$RWS" "$WS_TX" BIONIC_STOP_WATCH_WAIT=60; wh_up "$RWS" 1
expect_eq "OPL1 precondition: the watcher this turn end started stays up, waiting on the person" "up|watching|person" \
  "$WH_UP|$(wh_field "$RWS" state)|$(wh_field "$RWS" wait)"
expect_eq "OPL1.a the turn end that leaves the run waiting on the person says the line, once, on the quiet channel" \
  "$WS_LINE_WANT|0|" "$(ws_line)|$WS_RC|$WS_ERR"
expect_eq "OPL1.b …one systemMessage and nothing else: no turn, no error look" "systemMessage" \
  "$(printf '%s' "$WS_OUT" | jq -r 'keys | join(",")' 2>/dev/null)"
expect_true "OPL1.c …the line keeps to 66 columns, so the window's line under the platform's label keeps to 80" \
  test "$(printf '%s' "$(ws_line)" | LC_ALL=en_US.UTF-8 wc -m | tr -d ' ')" -le 66
expect_contains "OPL1.d …and it names what ends the wait" "until you reply" "$(ws_line)"
WS_FIRST="$WH_PID"; wh_start "$RWS" Stop; ws_stop "$RWS" "$WS_TX" BIONIC_STOP_WATCH_WAIT=60; wh_wait
expect_eq "OPL2 the next turn end over the same wait: its watcher ends, the first still waiting" "0|$WS_FIRST|person" \
  "$WH_RC|$(wh_field "$RWS" pid)|$(wh_field "$RWS" wait)"
expect_eq "OPL2.a …and the line is not said a second time" "" "$(ws_line)$WS_ERR"
WH_PID="$WS_FIRST"; wh_kill
wp_person_world ws-nowait
RWN="$WP_R"
WN_TX="$(ws_tx "$RWN" "$(ws_iso 120)")"
sleep 3600 & WS_LATE=$!; ws_watching "$RWN" "$WS_LATE" 0
ws_stop "$RWN" "$WN_TX" BIONIC_STOP_WATCH_WAIT=0; ws_wait "$RWN" "$WS_LATE" "$(ws_iso 0)" n1
kill "$WS_LATE" 2>/dev/null; wait "$WS_LATE" 2>/dev/null
expect_eq "OPL3 with no wait the watcher still waits on the person" "watching|person" \
  "$(wh_field "$RWN" state)|$(wh_field "$RWN" wait)"
expect_eq "OPL3.a …but the hook read the record before the wait, and said nothing" "" "$(ws_line)"
ws_late_wait "$RWN" n2 4; ws_stop "$RWN" "$WN_TX" BIONIC_STOP_WATCH_WAIT=12; ws_late_done
expect_eq "OPL3.b with a wait the hook reads the wait the watcher writes after it started, and says the line" \
  "$WS_LINE_WANT|0|" "$(ws_line)|$WS_RC|$WS_ERR"

wp_person_world ws-rule
RWR="$WP_R"
WR_TX="$(ws_tx "$RWR" "$(ws_iso 120)")"
sleep 3600 & WS_LIVE=$!
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 5)" d1; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL4 a wait on the person since this turn's prompt: the line" "$WS_LINE_WANT" "$(ws_line)"
ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL4.a …the same digest at the next turn end: nothing" "" "$(ws_line)"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 4)" d2; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL4.b a wait over a changed run: said again" "$WS_LINE_WANT" "$(ws_line)"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 4)" d2b; WS_ACTIVE=true ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL4.c the end of a turn a duty continued leaves the run on the person: said there too" \
  "$WS_LINE_WANT|0|" "$(ws_line)|$WS_RC|$WS_ERR"
ws_rest "$RWR" woke "$(ws_iso 3)" d3; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL5 a rest for a wake is not the person's: nothing" "" "$(ws_line)"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 600)" d4; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL6 a wait older than this turn's prompt is the person's return: nothing" "" "$(ws_line)"
( exit 0 ) & WS_DEAD=$!; wait "$WS_DEAD"
ws_wait "$RWR" "$WS_DEAD" "$(ws_iso 2)" d4b; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL6.a a wait whose watcher is gone sends nothing more: nothing" "" "$(ws_line)"
ws_watching "$RWR" "$WS_LIVE" 2
ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL7 a watcher still watching: nothing" "" "$(ws_line)"
ws_watching "$RWR" "$WS_LIVE" 60
WS_T0=$(date +%s); ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=12; WS_T1=$(date +%s)
expect_eq "OPL7.a a watcher an earlier turn end started, still watching: nothing" "" "$(ws_line)"
expect_true "OPL7.b …and the hook does not wait out its bound for it" test $((WS_T1 - WS_T0)) -lt 8
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 2)" d6; rm -f "$WP_CFG/bionic/notify"; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_regex "OPL9 no channel is declared: the line promises no send, and says so" \
  '^bionic watch: waiting on you - none — no channel is declared' "$(ws_line)"
expect_true "OPL9.b …and it keeps to the watch's own line maximum" \
  test "$(printf '%s' "$(ws_line)" | LC_ALL=en_US.UTF-8 wc -m | tr -d ' ')" -le "$WP_MAX"
printf 'topic-from=cron.env:BIONIC_NTFY_TOPIC\n' > "$WP_CFG/bionic/notify"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 2)" d7; ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0 BIONIC_NOTIFY=off
expect_regex "OPL9.a a channel with sends off: the line says sends are silenced" \
  '^bionic watch: waiting on you - off — sends are silenced' "$(ws_line)"
rm -f "$WP_CFG/bionic/notify"
ws_wait "$RWR" "$WS_LIVE" "$(ws_iso 2)" d5
add_row "$RWR" name=busy agent_id=abusy-1111111111111111 deliverable="$RWR/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
WS_BG='[{"id":"abusy-1111111111111111","status":"running"}]' ws_stop "$RWR" "$WR_TX" BIONIC_STOP_WATCH_WAIT=0
expect_eq "OPL8 a roster row open: nothing rests, and nothing is said" "" "$(ws_line)"
expect_eq "OPL8.a …because the row is open, not because a wall refused the turn" "0||" \
  "$WS_RC|$WS_OUT|$(head -1 "$RWR/.bionic/tmp/duty-$SID.state" 2>/dev/null)"
kill "$WS_LIVE" 2>/dev/null; wait "$WS_LIVE" 2>/dev/null

section "§LATE: a fill owed at a late turn end is named by the next pass's wake (AC-7.3)"
# fails-when: the pass skips its duties after an unjudged turn end.
RL="$(make_repo wp-late)"; new_roster "$RL"; bound_ago "$RL"
LT_P="$(sp_plan_at_step "$RL" 4 "| T1 | 4 | build | landed | implementor | — | 15m | REQ-x | a.sh | landed |" \
  "| T3 | 4 | build | ordinary, ready | implementor | T1 | 15m | REQ-x | c.sh | pending |")"
LT_SLOW="$TMPROOT/lt-slow"; mkdir -p "$LT_SLOW"; poke_bind "$RL"
printf '#!/bin/bash\nsleep 0.25\nexec %s "$@"\n' "$(command -v awk)" > "$LT_SLOW/awk"; chmod +x "$LT_SLOW/awk"
WS_HOOK="$BIONIC_HOOKS_DIR/stop.sh" ws_stop "$RL" "$(ws_tx "$RL" "$(ws_iso 120)")" PATH="$LT_SLOW:$PATH" BIONIC_DEADLINE_S=1
expect_eq "LT1 precondition: the turn end, slowed past 1 s, ended silent with its hand line" "0|||1" \
  "$WS_RC|$WS_OUT|$WS_ERR|$(grep -c 'what=turn-end-unjudged' "$(plan_fixture_log "$LT_P")")"
wp_pass "$RL"
expect_regex "LT2 the next pass wakes, naming the fill" "^$WP_WAKE\|bionic watch: FILL T3 " "$WP_RC|$WP_OUT"

section "§ONCE: a wake is said once a gap for its cause, however often the print moves; a panel older than a dispatch judges nothing of it"
RO="$(make_repo wh-once)"; new_roster "$RO"; bound_ago "$RO"; wh_fast "$RO"
wave_plan_at "$RO" 'epic-99-fixture/wave-01-fixture.plan.md' "-" \
  "| T1 | 4 | build | the writer's row | implementor | — | 60 | REQ-x | a.sh | active |" > /dev/null
printf 'working\n' > "$RO/progress-w1.md"; backdate "$RO/progress-w1.md" 3000
add_row "$RO" name=w1 agent_id=aonce-one-bbbbbbbbbbbbbbbb deliverable="$RO/absent-w1.md" \
  duration="1 minute" launched_at="$(iso_ago 3600)" progress="$RO/progress-w1.md" cadence="5 minutes"
plant_answer "$WP_TR" fresh "w1:running"
poke_bind "$RO"
wh_start "$RO" Stop; wh_wait
wo_said() { printf '%s|%s' "$WH_RC" "$(printf '%s' "$WH_ERR" | grep -o "$1")"; }
expect_eq "ON1 an agent quiet past its cadence and past its time wakes the watcher for its time alone, naming it" \
  "$WP_WAKE|NOTIFY w1 - past its duration|" "$(wo_said 'NOTIFY w1 - past its duration')|$(wo_said cadence | cut -d'|' -f2)"
add_row "$RO" name=w2 deliverable="$RO/never-written.md" duration="4 hours" launched_at="$(iso_ago 60)"
plant_answer "$WP_TR" fresh "w1:running" "w2:running"
printf 'watch-interval: 1m\n' > "$RO/.bionic/config.yaml"
wh_start "$RO" Stop; wh_up "$RO" 1 60
expect_eq "ON2 the next turn end's watcher, its pass run over a print another row moved, does not say the same cause inside its gap" \
  "1|up|" "$WH_SEEN|$WH_UP|$WH_ERR"
wh_kill
RG2="$(make_repo wh-once-gone)"; new_roster "$RG2"; bound_ago "$RG2"
plant_answer "$TMPROOT/once.panel" fresh "busy:running"
sed -e "s/2026-09-05T00:50:00.000Z/$(iso_ago 620)/; s/2026-09-05T00:51:00.000Z/$(iso_ago 610)/; s/2026-09-05T00:52:23.349Z/$(iso_ago 600)/" \
  "$TMPROOT/once.panel" > "$WP_TR"
jq -nc --arg ts "$(iso_ago 60)" '{type:"assistant",timestamp:$ts,message:{role:"assistant",content:[{type:"tool_use",id:"toolu_once",name:"Agent",input:{}}]}}' >> "$WP_TR"
add_row "$RG2" name=old agent_id=aonce-old-cccccccccccccccc deliverable="$RG2/never-old.md" duration="4 hours" launched_at="$(iso_ago 3600)"
add_row "$RG2" name=new agent_id=aonce-new-dddddddddddddddd deliverable="$RG2/never-new.md" duration="4 hours" launched_at="$(iso_ago 60)"
poke "$RG2" tick
expect_eq "ON5 a row dispatched before the panel and absent from it is GONE" "old" \
  "$(printf '%s\n' "$OUT" | sed -n 's/^poker: GONE \([^ ]*\) .*/\1/p' | tr '\n' ' ' | sed 's/ $//')"
expect_regex "ON5.a …and the one dispatched after it is counted open, not absent" '[|]open=1([|]|$)' "$(printf '%s\n' "$OUT" | grep '^poker-tick/v')"
RU="$(make_repo wp-due)"; ( cd "$RU" && git commit -q --allow-empty -m init )
PU="$(s42_plan "$RU" 4 "  branch: wave/01-fixture")"; git -C "$RU" branch -q wave/01-fixture HEAD
awk '{ print } /^\| T5 \| 5 \| verify/ { print "| T11 | 4 | test | the whole run after T1 and T2 · point | T1, T2 | 30 | REQ-1 | — | — | — | — |" }' \
  "$PU" > "$PU.tmp" && mv "$PU.tmp" "$PU"
s42_builds_landed "$PU"; new_roster "$RU"; bound_ago "$RU"
wp_pass "$RU"
expect_eq "ON6 AC-1.2 a point due wakes the pass, its line leading with the row" "$WP_WAKE|yes" \
  "$WP_RC|$(printf '%s\n' "$WP_OUT" | /usr/bin/grep -q '^bionic watch: DUE T11 - start it: ' && echo yes)"
# P-DUE: a whole run already started and in flight is a writer at work, not an act owed: the pass names no DUE while it runs.
mkdir -p "$TMPROOT/shim" "$RU/.bionic/tmp/runs"
PD_H8="$(git -C "$RU" rev-parse --short=8 wave/01-fixture)"; PD_LOG="$RU/.bionic/tmp/runs/regression@$PD_H8.log"; : > "$PD_LOG"
wp_run_shim
bash "$TMPROOT/shim/booked.sh" --run-log "$PD_LOG" >/dev/null 2>&1 &
PD_PID=$!
roster_row_fixture status=run session="$SID" name="regression@$PD_H8" agent_id= launched_at="$(iso_ago 60)" \
  subagent_type=bionic:test-runner model= waiver="a whole run the tick started, not an agent: its log and its proof are its record" \
  suites_allowed=run.sh suites_source=DECLARED tool_use_id= plan="$PU" \
  run_log="$PD_LOG" run_pid="$PD_PID" run_started_at="$(iso_ago 60)" >> "$(roster_of "$RU")"
wp_pass "$RU"
expect_eq "P-DUE the run in flight: the pass names no DUE, and the tick names the run RUNNING" "no|yes" \
  "$(printf '%s\n' "$WP_OUT" | /usr/bin/grep -q 'DUE T11' && echo yes || echo no)|$(cd "$RU" && CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" tick 2>/dev/null | /usr/bin/grep -q '^poker: RUNNING regression@' && echo yes || echo no)"
kill "$PD_PID" 2>/dev/null; wait "$PD_PID" 2>/dev/null; printf '0\n' > "$PD_LOG.rc"
wp_pass "$RU"
expect_eq "P-DUE.a …the run ended with no proof written, the same world names DUE again" "$WP_WAKE|yes" \
  "$WP_RC|$(printf '%s\n' "$WP_OUT" | /usr/bin/grep -q '^bionic watch: DUE T11 - start it: ' && echo yes)"
# fails-when: the STUCK key carries the pass's time, so the same facts wake the next watcher inside its gap.
RSO="$(wp_stuck_world wh-once-stuck)"; wh_fast "$RSO"; SO_H="$(git -C "$RSO" rev-parse HEAD)"
wh_start "$RSO" Stop; wh_wait
expect_eq "ON-STUCK0 precondition: the stuck run wakes the watcher, its owed key the head and the list" \
  "$WP_WAKE|STUCK:regression,structure@${SO_H:0:12}" "$WH_RC|$(wh_field "$RSO" owed)"
printf 'watch-interval: 1m\n' > "$RSO/.bionic/config.yaml"
wh_start "$RSO" Stop; wh_up "$RSO" 1 60
expect_eq "ON-STUCK a second pass over the same facts inside the gap is quiet: the watcher up and silent" "1|up|" \
  "$WH_SEEN|$WH_UP|$WH_ERR"
wh_kill
s57_commit "$RSO" lib/a.sh C3 >/dev/null; SO_H="$(git -C "$RSO" rev-parse HEAD)"
wh_start "$RSO" Stop; wh_wait
expect_regex "ON-STUCK.a the head moved: the next pass wakes at once, keyed on the new head" \
  "^$WP_WAKE[|]bionic watch: STUCK regression .*[|]STUCK:regression,[a-z,]*structure@${SO_H:0:12}\$" \
  "$WH_RC|$WH_ERR|$(wh_field "$RSO" owed)"

section "§END: an agent's stop runs the live watcher's pass at once; its unmet end wakes once, and its next end again"
RE="$(make_repo wh-end)"; new_roster "$RE"; bound_ago "$RE"; printf 'watch-interval: 1m\n' > "$RE/.bionic/config.yaml"
EN_AID=aend-one-eeeeeeeeeeeeeeee
add_row "$RE" name=w1 agent_id="$EN_AID" deliverable="$RE/absent-w1.md" duration="4 hours" launched_at="$(iso_ago 60)"
swept_marker_write "$(roster_of "$RE")" "$(iso_ago 30)" "$SID" w1 "$EN_AID" UNMET
plant_answer "$WP_TR" fresh "w1:running"
eval "$(sed -n -e '/^TURN_END_SCHEMA=/p' -e '/^turn_end_write()/,/^}/p' "$BIONIC_SWEPT_SOURCE")"
require_helpers turn_end_write
# en_end: w1's turn ends unmet, and its stop reaches the hook as the platform hands it; EN_S, the seconds to the wake
en_end() {
  turn_end_write "$(roster_of "$RE")" "$(iso_ago 0)" "$SID" w1 "$EN_AID" UNMET; EN_T0=$SECONDS
  jq -nc --arg s "$SID" --arg c "$RE" --arg a "$EN_AID" \
    '{session_id:$s,cwd:$c,hook_event_name:"SubagentStop",agent_id:$a,agent_type:"w1",stop_hook_active:false}' \
    | ( cd "$RE" && exec env -u CLAUDE_CODE_SESSION_ID bash "$WH_HOOK" ) >/dev/null 2>&1
  wh_wait 10; EN_S=$((SECONDS - EN_T0))
}
wh_start "$RE" Stop; wh_up "$RE" 1 60
expect_eq "END-0 precondition: the watcher passed once, silent, and rests its minute" "1|up|" "$WH_SEEN|$WH_UP|$WH_ERR"
en_end
expect_eq "END-1 the agent's stop: the resting watcher wakes within 10 s, once" "$WP_WAKE|1|yes" \
  "$WH_RC|$(wp_lines "$WH_ERR")|$([ "$EN_S" -le 10 ] && echo yes)"
expect_regex "END-1.a …naming the agent and its act" \
  '^bionic watch: UNMET w1 - stopped without its deliverable: SendMessage it the gap, or stop it$' "$WH_ERR"
EN_KEY="$(wh_field "$RE" owed)"
wh_start "$RE" Stop; wh_up "$RE" 1 60
expect_eq "END-2 the session's turn end: the next pass over the same end is silent, the end still owed under its key" \
  "1|up||$EN_KEY" "$WH_SEEN|$WH_UP|$WH_ERR|$(wh_field "$RE" owed)"
expect_regex "END-2.a …the key names the agent and its end" '^UNMET:w1@[0-9]+-[0-9]+$' "$EN_KEY"
en_end
expect_regex "END-3 its second end: the watcher wakes again, under a new key" \
  "^$WP_WAKE[|]bionic watch: UNMET w1 - [^|]*[|]UNMET:w1@[0-9]+-[0-9]+[|]yes\$" \
  "$WH_RC|$WH_ERR|$(wh_field "$RE" owed)|$([ "$(wh_field "$RE" owed)" != "$EN_KEY" ] && echo yes)"
wh_kill

section "§WIDTH: room, rows waiting and none ready wake from the second pass; width --why quiets it until a row lands"
RWD="$(make_repo wp-width)"; new_roster "$RWD"
wd_plan() { s47_plan "$RWD" 8 "| T1 | 4 | build | a | implementor | — | 10 | REQ-x | payload/a.sh | active | |" \
  "| T2 | 4 | build | b | implementor | T1 | 10 | REQ-x | payload/a2.sh | pending | |" \
  "| T3 | 4 | test | a run · point | implementor | T1 | 5 | REQ-x | t.md | pending | |" \
  "| T4 | 4 | build | c | implementor | T3 | 5 | REQ-x | payload/b.sh | pending | |" \
  "| T5 | 4 | build | d | implementor | T2 | 5 | REQ-x | payload/c.sh | pending | |" \
  "| T6 | 4 | build | e | implementor | — | 5 | REQ-x | payload/e.sh | active | |"; }
wd() { BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 wp_pass "$RWD"; printf '%s' "$WP_OUT" | /usr/bin/grep WIDTH; }
WD_L="bionic watch: WIDTH T2 T3 T4 T5 - split, reorder or width --why: chain T1>T2>T5 (25 min); on a run: T4; split: T2"
# A row the log holds active has, in life, an entry on the landing line holding it present (carrier `-`): the tick owes no GONE for it.
wd_carry() {  # <plan> <log> <row>... -> each row queued on the landing line, present
  local plan="$1" log="$2" r; shift 2
  for r in "$@"; do
    printf 'run/v1|ev=ready|row=%s|name=%s|commit=%s|branch=wt/01-%s|tree=/x/%s|suites=none|debt=-|carrier=-|at=2026-10-04T09:00:00Z\n' \
      "$r" "$r" "$(printf 'c%.0s' $(seq 40))" "$r" "$r" >> "$log"
  done
  seal_fixture "$plan" "$log"
}
WD_P="$(wd_plan)"; WD_G="$RWD/.bionic/docs/record/wave-01-fixture/run.log"; wd_carry "$WD_P" "$WD_G" T1 T6
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RWD")"
expect_eq "WD1 the first pass with room composes no WIDTH, and counts it" "|1" "$(wd)|$(wh_field "$RWD" room_n)"
expect_eq "WD2 the second composes it" "$WD_L" "$(wd)"
poke "$RWD" width --why 'T1 holds them'
expect_eq "WD3 width --why writes its key" "0|1" "$RC|$(/usr/bin/grep -c '|ev=width|key=.*|why=T1 holds them|' "$WD_G")"
expect_eq "WD4 answered: no WIDTH" "" "$(wd)"
printf 'run/v1|ev=published|row=T6|at=%s\n' "$(date -u +%FT%TZ)" >> "$WD_G"; seal_fixture "$WD_P" "$WD_G"
expect_eq "WD5 a landing: the next two passes ask again" "|$WD_L" "$(wd)|$(wd)"
# A `live:head` review's wait names the head only a pass holds; record-only builds leave it that wait.
RW2="$(make_repo wp-width2)"; new_roster "$RW2"; ( cd "$RW2" && git commit -q --allow-empty -m init && git branch -q wave/01-fixture )
WD2_H="$(git -C "$RW2" rev-parse HEAD)"; WD2_R=".bionic/docs/record/wave-01-fixture"
wd2_plan() { s47_plan "$RW2" 8 "| T1 | 4 | build | a | implementor | — | 10 | REQ-x | $WD2_R/a.md | active | |" \
  "| T2 | 4 | build | b | implementor | T1 | 10 | REQ-x | $WD2_R/b.md | pending | |" \
  "| T3 | 4 | test | a run · point | implementor | T1 | 5 | REQ-x | $WD2_R/t.md | pending | |" \
  "| T4 | 4 | build | c | implementor | T3 | 5 | REQ-x | $WD2_R/c.md | pending | |" \
  "| T5 | 4 | build | d | implementor | T2 | 5 | REQ-x | $WD2_R/d.md | pending | |" \
  "| T6 | 4 | build | e | implementor | — | 5 | REQ-x | $WD2_R/e.md | active | |" \
  "| T7 | 4 | review | the read | auditor | — | 5 | REQ-x | $WD2_R/ev.md | pending | live:head |" \
  "| T8 | 4 | build | code | implementor | — | 5 | REQ-x | payload/z.sh | landed | |"; }
WD2_P="$(wd2_plan)"
sed -i.bak 's/^governing-skill: .*$/&\nworking-branch: wave\/01-fixture/' "$WD2_P" && rm -f "$WD2_P.bak"
WD2_G="$RW2/$WD2_R/run.log"
sp_fact "$WD2_P" "proved: kind=review head=$WD2_H at=2026-10-04T10:01:00Z evidence=record/wave-01-fixture/ev.md reader=w-aud result=pass scope=piece"
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW2")"
wd2() { BIONIC_PROBE_FREE_MB=${WD_MB:-8192} BIONIC_PROBE_LOAD_1M=${WD_LD:-1.0} wp_pass "$RW2"; printf '%s' "$WP_OUT" | /usr/bin/grep WIDTH; }
wd2_waits() { bash -c '. "$1/units.sh" && units_waiting "$2" 4' _ "$WP_LIB" "$WD2_P" | /usr/bin/grep '^T7'; }
wd2_wkey() { sed -n 's/^run\/v1|ev=width|key=\([^|]*\)|.*/\1/p' "$WD2_G" | tail -1; }
wd2_rkey() { sed -n 's/^run\/v1|ev=room|.*|key=\([^|]*\)|at=.*/\1/p' "$WD2_G" | tail -1; }
expect_eq "WD6 precondition: the review row's wait names the head the pass holds, and the verb's own read does not" "differ" \
  "$(a="$(wd2_waits)"; b="$(UNITS_LIVE_HEAD="$WD2_H" wd2_waits)"; [ -n "$a" ] && [ -n "$b" ] && [ "$a" != "$b" ] && echo differ || echo "same: $a / $b")"
WD2_L="bionic watch: WIDTH T2 T3 T4 T5 - split, reorder or width --why: chain T1>T2>T5 (25 min); on a run: T4; split: none"
wd_carry "$WD2_P" "$WD2_G" T1 T6
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW2")"
expect_eq "WD6.a the second pass over the fixture names WIDTH, and the room event carries its key" "|$WD2_L" "$(wd2)|$(wd2)"
expect_regex "WD6.b …the key is a cksum pair" '^[0-9]+-[0-9]+$' "$(wd2_rkey)"
poke "$RW2" width --why 'T1 holds them'
expect_eq "WD6.c width --why answers at the key the pass wrote, not one it computed apart" "0|$(wd2_rkey)" "$RC|$(wd2_wkey)"
expect_eq "WD6.d the next two passes over the same facts name no WIDTH" "|" "$(wd2)|$(wd2)"
wd2_answer() { poke "$RW2" width --why "$1"; expect_eq "$2 …answered at the key the pass wrote" "0|$(wd2_rkey)" "$RC|$(wd2_wkey)"; }
printf 'run/v1|ev=published|row=T6|at=%s\n' "$(date -u +%FT%TZ)" >> "$WD2_G"; seal_fixture "$WD2_P" "$WD2_G"
expect_eq "WD7 a landing: WIDTH is named again from the second pass" "|$WD2_L" "$(wd2)|$(wd2)"
wd2_answer "after the landing" "WD7.a"
expect_eq "WD7.b …and quiet again" "|" "$(wd2)|$(wd2)"
awk '{ print } /^\| T5 \|/ { print "| T9 | 4 | build | f | implementor | T5 | 5 | REQ-x | '"$WD2_R"'/f.md | pending | |" }' "$WD2_P" > "$WD2_P.tmp" && mv "$WD2_P.tmp" "$WD2_P"
seal_fixture "$WD2_P" "$WD2_G"
expect_regex "WD7.c a row waiting that was not: WIDTH is named again" '^bionic watch: WIDTH T2 T3 T4 T5 T9 ' "$(wd2; wd2)"
wd2_answer "after the new row" "WD7.d"
expect_eq "WD7.e …and quiet again" "|" "$(wd2)|$(wd2)"
wd8() { expect_eq "$1 alone moved: no WIDTH, the answer stands" "|$(wd2_wkey)" "$(wd2)$(wd2)|$(wd2_rkey)"; }
WD_MB=4096; wd8 "WD8 the room"; WD_LD=2.0; wd8 "WD8.a the load"
sed -i.bak '/^| T5 /s/T2/T4/' "$WD2_P" && rm "$WD2_P.bak"; seal_fixture "$WD2_P" "$WD2_G"
expect_regex "WD9 a waiting row's wait moved, no row added or landed: WIDTH is named again" '^bionic watch: WIDTH T2 T3 T4 T5 T9 ' "$(wd2; wd2)"

RW3="$(make_repo wp-width3)"; new_roster "$RW3"
wd3_plan() { s47_plan "$RW3" 8 "| T1 | 4 | build | a | implementor | — | 10 | REQ-x | payload/a.sh | active | |" \
  "| T2 | 4 | build | b | implementor | approval:D3 | 10 | REQ-x | payload/b.sh | pending | |" \
  "| T3 | 4 | build | c | implementor | approval:D4 | 5 | REQ-x | payload/c.sh | pending | |" "$@"; }
wd3() { BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_LOAD_1M=1.0 wp_pass "$RW3"; printf '%s' "$WP_OUT" | /usr/bin/grep WIDTH; }
wd3_waits() { bash -c '. "$1/units.sh" && units_waiting "$2" 4' _ "$WP_LIB" "$WD3_P" | cut -f1,2 | tr '\t\n' ' |'; }
wd3_room() { sed -n 's/^run\/v1|ev=room|.*|waiting=\([0-9]*\)|.*/\1/p' "$WD3_G" | tail -1; }
WD3_P="$(wd3_plan)"; WD3_G="$RW3/.bionic/docs/record/wave-01-fixture/run.log"; wd_carry "$WD3_P" "$WD3_G" T1
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW3")"
expect_eq "WD-PERSON precondition: the rows wait on their approvals, and nothing else" "T2 approval:D3|T3 approval:D4|" "$(wd3_waits)"
expect_eq "WD-PERSON room, none ready, every waiting row on the person: no WIDTH in two passes" "|" "$(wd3)|$(wd3)"
expect_eq "WD-PERSON.a …and the room event keeps both waiting rows" "2" "$(wd3_room)"
printf '%s\n' "| T4 | 4 | build | d | implementor | T1 | 5 | REQ-x | payload/d.sh | pending | |" >> "$WD3_P"; seal_fixture "$WD3_P" "$WD3_G"
printf 'state=resting\nwhy=woke\n' > "$(wh_rec "$RW3")"
expect_regex "WD-MIXED one row waits on another row: WIDTH is asked and names it alone" 'WIDTH T4 - split, reorder' "$(wd3; wd3)"

section "§CLEAN: a watcher a row left running ends before its world is removed, and the temp folder holds no project directory"
RZ="$(wp_quiet_world wh-clean)"; wh_fast "$RZ"; plant_answer "$WP_TR" fresh "busy:running"
wh_start "$RZ" Stop; wh_passes "$RZ" 2
expect_eq "CL1 the watcher left running passes in its own world: two ran there" "2" "$WH_SEEN"
expect_contains "CL1.a …it is running, read by the liveness reader CL2 reads" " $WH_PID:" "$(wh_live)"
expect_true "CL1.b …and its world holds the project directory CL3 looks for" test -d "$RZ/.bionic/tmp"
wh_reap; rm -rf "$RZ"
expect_eq "CL2 …and once the worlds go, no watcher this suite started is still running" "" "$(wh_live)"
expect_false "CL3 …the folder that held its world holds no project directory" test -e "$TMPROOT/.bionic"
# The `rm` shim removes the world when the tick drops its print buffer, the step before the digest write, so the removal
# lands there every time with no sleep to win a race.
mkdir -p "$TMPROOT/clshim" "$TMPROOT/cl-hold"
printf '#!/bin/bash\nfor a; do case "$a" in *bionic-poker-tick.*.floor) [ -z "${CL_GONE:-}" ] || /bin/rm -rf "$CL_GONE" ;; esac; done\nexec /bin/rm "$@"\n' \
  > "$TMPROOT/clshim/rm"; chmod +x "$TMPROOT/clshim/rm"
RT="$(make_repo cl-hold/world)"
expect_true "CL5 the world the tick runs in holds its project directory" test -d "$RT/.bionic"
CL_GONE="$RT" PATH="$TMPROOT/clshim:$PATH" poke "$RT" tick
expect_regex "CL5.a …the tick decided there" '^poker-tick/v1[|]' "$(printf '%s\n' "$OUT" | grep '^poker-tick/v')"
expect_false "CL5.b …and the world was removed during its pass" test -e "$RT"
expect_false "CL6 …and the tick made no project directory in the folder that held it" test -e "$TMPROOT/cl-hold/.bionic"
expect_false "CL4 …nor does the temp folder the suite ran under (${TMPROOT%/*})" test -e "${TMPROOT%/*}/.bionic"

finish
