#!/bin/bash
# tests/slow-suite.test.sh — time refuses no landing, and a slow suite is shown: a row whose suite once ran past the limit
# lands through `ready`; the scheduler's tick names a suite whose newest run went past the limit, with its seconds, and the
# release card counts it, from one reader, payload/scripts/lib/line.sh `line_slow_open`, until the suite's next run comes in
# under the limit. The card's record, which only a draw past early writes, is read in the release card suite's §SLOW-RECORD.
# Usage: bash tests/slow-suite.test.sh
#
# FIXTURE FIDELITY (rule "Fixture fidelity", .claude/rules/test-harness.md): the landing's model world (tests/lib/world.sh,
# tests/lib/landing-world.sh) with the real `ready`, the real check and the real gate. A landing runs no test file, so a
# suite's seconds come from the verdict lines a break search's run writes, planted through lib/log.sh in their shape. The
# limit is set to one second through BIONIC_LINE_SUITE_BAR, which every process of the world inherits: the check, the tick
# and the card. The suite's one prior timing, a writer's door run of 700 s on the gate's cost record, is what the deleted
# time rule refused on. The tick is `session-poker.sh tick` and the card `session-poker.sh release-approval --preview`, each
# run whole over the world's own plan and log, a run at Step 4.
#
# ANTI-VACUITY (rule "Anti-vacuity"): each surface's extractor is first shown to read real output (s2-pre, s3-pre, s4-pre);
# the absence of T1's seconds in s1 stands beside s2-pre's read of a planted verdict's; the absence in s3 stands beside
# s3-pre's positives on the same two surfaces of the same world; the absence of c in s4 stands beside b named on the tick.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"

ll_carrier_env
export BIONIC_LINE_SUITE_BAR=1

SS="$(ll_world)"
SS_PLAN="$(ll_plan "$SS")"
ss_actual() { ll_ev "$SS" verdict | awk -F'|' -v r="row=$1" '$3 == r' | tail -1 | tr '|' '\n' | sed -n 's/^actual=//p'; }  # <row>
ss_put() {  # <suite file> <result> <seconds> -> one verdict line of a run at the planted clock, the log sealed again
  ( RUN_LOG="$(ll_log "$SS")"; . "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/log.sh" && . "$(dirname "$0")/lib/seal-fixture.sh" \
    && log_append verdict row=T8 commit=0123456789abcdef0123456789abcdef01234567 "suite=tests/$1" "result=$2" log=- admitted=- width=- \
      promised=- "actual=$3" && seal_fixture "$SS_PLAN" )
}
ss_tick() { ( cd "$SS" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick 2>&1 ); }
ss_tests() {  # -> the release card's Tests block, one line
  ( cd "$SS" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" release-approval --preview "$SS_PLAN" 2>/dev/null ) \
    | awk 'f && $0 == "" { exit } f { print } $0 == "Tests" { f = 1 }' | tr '\n' ' '
}
ss_has() { case "$1" in *"$2"*) echo yes ;; esac; }  # <haystack> <needle> -> yes when it holds it
SS_WORDS="slow a.test.sh 2s at its last landing: over ten minutes, split it"
SS_COUNT="1 suite over ten minutes — "  # the card's one line for its slow suites

section "§SLOW: a suite past the limit lands, and the tick and the card name it until it next runs under the limit (AC-38.1, AC-38.2)"
# fails-when: line_ready still asks a time rule (the 700 s timing refuses the row); the landing runs the row's test file;
# the tick or the card's Tests block prints nothing of the slow suite; or either still names it after a run of it under the
# limit.
ll_launch "$SS" T1 ''
printf '# T1\n' >> "$SS/.worktrees/T1/tests/a.test.sh"; git -C "$SS/.worktrees/T1" commit -qam "T1: a, one line"
( cd "$SS" && world_cost a.test.sh 700 )
ll_verb "$SS" T1
expect_eq "(s1) a row changing a suite once timed past the limit lands, with no refusal for its time and no run of it (rc, published, too-long lines, its seconds)" \
  "0|1|0|" \
  "$LL_RC|$(ll_ev "$SS" published | grep -c '|row=T1|' || :)|$(printf '%s\n' "$LL_READY$LL_OUT" | grep -c 'too-long' || :)|$(ss_actual T1)"
ss_put a.test.sh green 2
SS_TICK="$(ss_tick)"; ss_tests > "$LL_SIG/ss.card"; SS_CARD="$(cat "$LL_SIG/ss.card")"
expect_eq "(s2-pre) a run of a at 2 s is read, the tick prints its sitrep line and the card its Tests block (the extractors read real output)" "2|yes|yes" \
  "$(ss_actual T8)|$(ss_has "$SS_TICK" 'poker: sitrep ')|$(ss_has "$SS_CARD" 'whole suite: ')"
expect_eq "(s2) the tick names the suite and its seconds; the release card counts it on one line" "yes|yes" \
  "$(ss_has "$SS_TICK" "$SS_WORDS")|$(ss_has "$SS_CARD" "$SS_COUNT")"

ss_put a.test.sh green 0
SS_TICK="$(ss_tick)"; ss_tests > "$LL_SIG/ss.card"; SS_CARD="$(cat "$LL_SIG/ss.card")"
expect_eq "(s3-pre) a's next run came in under the limit; the tick and the card still print (its seconds, sitrep, Tests)" \
  "0|yes|yes" \
  "$(ss_actual T8)|$(ss_has "$SS_TICK" 'poker: sitrep ')|$(ss_has "$SS_CARD" 'whole suite: ')"
expect_eq "(s3) after a run under the limit neither names it: the tick names no slow a, and the card counts no slow suite" "|" \
  "$(ss_has "$SS_TICK" 'slow a.test.sh')|$(ss_has "$SS_CARD" 'over ten minutes')"

section "§DISCARD: a discarded verdict moves no time, so a killed run neither names a suite nor drops one (AC-38.2)"
# fails-when: line_slow_open takes a discarded verdict's `actual=` as the suite's newest time: b, standing over the limit, is
# dropped by a later discarded verdict under it, or c, standing under the limit, is named by a later discarded one over it.
ss_put b.test.sh green 5; ss_put c.test.sh green 0
SS_TICK="$(ss_tick)"
expect_eq "(s4-pre) with only standing verdicts, the tick names b at its 5 s and not c (the extractor reads real output)" "yes|" \
  "$(ss_has "$SS_TICK" 'slow b.test.sh 5s')|$(ss_has "$SS_TICK" 'slow c.test.sh')"
ss_put b.test.sh discarded 0; ss_put c.test.sh discarded 9
SS_TICK="$(ss_tick)"
expect_eq "(s4) a later discarded verdict leaves b named at 5 s and c unnamed on the tick" "yes|" \
  "$(ss_has "$SS_TICK" 'slow b.test.sh 5s')|$(ss_has "$SS_TICK" 'slow c.test.sh')"

finish
