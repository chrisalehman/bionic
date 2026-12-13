#!/bin/bash
# tests/slow-suite.test.sh — time refuses no landing, and a slow suite is shown: a row whose suite ran past the limit lands
# through `ready`, and the scheduler's tick and the release card name the suite and its seconds from one reader,
# payload/scripts/lib/line.sh `line_slow_open`, until the suite's next landing run comes in under the limit.
# Usage: bash tests/slow-suite.test.sh
#
# FIXTURE FIDELITY (rule "Fixture fidelity", .claude/rules/test-harness.md): the landing's model world (tests/lib/world.sh,
# tests/lib/landing-world.sh) with the real `ready`, the real check and the real gate; its clock is planted, and the gate
# measures a run's seconds on that clock, so the world's a.test.sh moves the planted clock by the seconds in
# $LL_SIG/a.tick instead of sleeping them. The limit is set to one second through BIONIC_LINE_SUITE_BAR, which every
# process of the world inherits: the check, the tick and the card. The suite's one prior timing, a writer's door run of
# 700 s on the gate's cost record, is what the deleted time rule refused on. The tick is `session-poker.sh tick` and the
# card `session-poker.sh release-approval --preview`, each run whole over the world's own plan and log; the card counts its
# slow suites on one line and its record lists each with its seconds.
#
# ANTI-VACUITY (rule "Anti-vacuity"): each surface's extractor is first shown to read real output (s2-pre, s3-pre, s4-pre);
# the absence in s3 stands beside s3-pre's positives on the same two surfaces of the same world, and s3's second landing is
# shown to have recorded its time under the limit; the absence of c in s4 stands beside b named on the same surfaces.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"

ll_carrier_env
export BIONIC_LINE_SUITE_BAR=1

SS="$(ll_world)"
SS_PLAN="$(ll_plan "$SS")"
ss_suite() {  # <tree> -> its a.test.sh moves the planted clock by the seconds in $LL_SIG/a.tick, then passes
  cat > "$1/tests/a.test.sh" <<'SUITE'
#!/bin/bash
n="$(cat "$LL_SIG/a.tick" 2>/dev/null)"; t="$(awk 'NR == 1 { print $1; exit }' "$BIONIC_NOW_FILE")"
printf '%s\n' "$((t + ${n:-0}))" > "$BIONIC_NOW_FILE.$$" && mv -f "$BIONIC_NOW_FILE.$$" "$BIONIC_NOW_FILE"
echo "PASS: a ran"; echo; echo "a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"
SUITE
}
ss_actual() { ll_ev "$SS" verdict | awk -F'|' -v r="row=$1" '$3 == r' | tail -1 | tr '|' '\n' | sed -n 's/^actual=//p'; }  # <row>
ss_tick() { ( cd "$SS" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick 2>&1 ); }
ss_tests() {  # -> the release card's Tests block, one line; SS_SLOW, the slow suites its record lists, one line
  local out rec
  out="$( ( cd "$SS" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" release-approval --preview "$SS_PLAN" 2>/dev/null ) )"
  rec="$(printf '%s\n' "$out" | sed -n 's/^[0-9][0-9]* suites\{0,1\} over ten minutes — \(record\/.*\)$/\1/p' | head -1)"
  SS_SLOW=""; [ -z "$rec" ] || SS_SLOW="$(awk '/^## / { f = ($2 == "slow-suite"); next } f && /^- / { printf "%s ", substr($0, 3) }' "$SS/.bionic/docs/$rec" 2>/dev/null)"
  printf '%s\n' "$out" | awk 'f && $0 == "" { exit } f { print } $0 == "Tests" { f = 1 }' | tr '\n' ' '
}
ss_has() { case "$1" in *"$2"*) echo yes ;; esac; }  # <haystack> <needle> -> yes when it holds it
SS_WORDS="slow a.test.sh 2s at its last landing: over ten minutes, split it"
SS_COUNT="1 suite over ten minutes — record/"  # the card's one line for its slow suites, their list in its record

section "§SLOW: a suite past the limit lands, and the tick and the card name it until it next runs under the limit (AC-38.1, AC-38.2)"
# fails-when: line_ready still asks a time rule (the 700 s timing refuses the row); the tick or the card's Tests block prints
# nothing of the slow suite; or either still names it after a landing run of it under the limit.
ll_launch "$SS" T1 ''
ss_suite "$SS/.worktrees/T1"; git -C "$SS/.worktrees/T1" commit -qam "T1: a moves the clock"
( cd "$SS" && world_cost a.test.sh 700 )
echo 2 > "$LL_SIG/a.tick"
ll_verb "$SS" T1
expect_eq "(s1) a row whose suite ran past the limit lands, with no refusal for its time (rc, published, too-long lines, its seconds)" \
  "0|1|0|2" \
  "$LL_RC|$(ll_ev "$SS" published | grep -c '|row=T1|' || :)|$(printf '%s\n' "$LL_READY$LL_OUT" | grep -c 'too-long' || :)|$(ss_actual T1)"
SS_TICK="$(ss_tick)"; ss_tests > "$LL_SIG/ss.card"; SS_CARD="$(cat "$LL_SIG/ss.card")"
expect_eq "(s2-pre) the tick prints its sitrep line and the card its Tests block (the extractors read real output)" "yes|yes" \
  "$(ss_has "$SS_TICK" 'poker: sitrep ')|$(ss_has "$SS_CARD" 'whole suite: ')"
expect_eq "(s2) the tick names the suite and its seconds; the release card counts it on one line, its record naming the suite and its seconds" "yes|yes|yes" \
  "$(ss_has "$SS_TICK" "$SS_WORDS")|$(ss_has "$SS_CARD" "$SS_COUNT")|$(ss_has "$SS_SLOW" "a.test.sh 2s at its last landing")"

SS_TICK_LINE="$(printf '%s\n' "$SS_TICK" | /usr/bin/grep -F 'slow a.test.sh' | sed 's/^poker: //')"; SS_CARD_LINE="${SS_SLOW% }"

# T2 takes the accepted head, then changes a.test.sh by one comment line, so its landing runs a again: in no time.
ll_launch "$SS" T2 ''
git -C "$SS/.worktrees/T2" merge -q --no-edit wave/x >/dev/null 2>&1
printf '# T2\n' >> "$SS/.worktrees/T2/tests/a.test.sh"; git -C "$SS/.worktrees/T2" commit -qam "T2: a, one line"
echo 0 > "$LL_SIG/a.tick"
ll_verb "$SS" T2
SS_TICK="$(ss_tick)"; ss_tests > "$LL_SIG/ss.card"; SS_CARD="$(cat "$LL_SIG/ss.card")"
expect_eq "(s3-pre) a's second landing ran under the limit and published; the tick and the card still print (rc, published, its seconds, sitrep, Tests)" \
  "0|1|0|yes|yes" \
  "$LL_RC|$(ll_ev "$SS" published | grep -c '|row=T2|' || :)|$(ss_actual T2)|$(ss_has "$SS_TICK" 'poker: sitrep ')|$(ss_has "$SS_CARD" 'whole suite: ')"
expect_eq "(s3) after a run under the limit neither names it: the card counts no slow suite and its record lists none" "||" \
  "$(ss_has "$SS_TICK" 'slow a.test.sh')|$(ss_has "$SS_CARD" 'over ten minutes')|$(ss_has "$SS_SLOW" 'a.test.sh')"

section "§DISCARD: a discarded verdict moves no time, so a killed run neither names a suite nor drops one (AC-38.2)"
# fails-when: line_slow_open takes a discarded verdict's `actual=` as the suite's newest time: b, standing over the limit, is
# dropped by a later discarded verdict under it, or c, standing under the limit, is named by a later discarded one over it.
ss_put() {  # <suite file> <result> <seconds> -> one verdict line of a landing run at the planted clock, the log sealed again
  ( RUN_LOG="$(ll_log "$SS")"; . "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/log.sh" && . "$(dirname "$0")/lib/seal-fixture.sh" \
    && log_append verdict row=T8 commit=0123456789abcdef0123456789abcdef01234567 "suite=tests/$1" "result=$2" log=- admitted=- width=- \
      promised=- "actual=$3" && seal_fixture "$SS_PLAN" )
}
ss_put b.test.sh green 5; ss_put c.test.sh green 0
SS_TICK="$(ss_tick)"; ss_tests >/dev/null
expect_eq "(s4-pre) with only standing verdicts, the tick and the card's record name b at its 5 s and not c (the extractors read real output)" "yes|yes||" \
  "$(ss_has "$SS_TICK" 'slow b.test.sh 5s')|$(ss_has "$SS_SLOW" 'b.test.sh 5s')|$(ss_has "$SS_TICK" 'slow c.test.sh')|$(ss_has "$SS_SLOW" 'c.test.sh')"
ss_put b.test.sh discarded 0; ss_put c.test.sh discarded 9
SS_TICK="$(ss_tick)"; ss_tests >/dev/null
expect_eq "(s4) a later discarded verdict leaves b named at 5 s and c unnamed, on the tick and the card's record" "yes|yes||" \
  "$(ss_has "$SS_TICK" 'slow b.test.sh 5s')|$(ss_has "$SS_SLOW" 'b.test.sh 5s')|$(ss_has "$SS_TICK" 'slow c.test.sh')|$(ss_has "$SS_SLOW" 'c.test.sh')"

section "§ONE-WORDING: the tick's line and the card's record line for one slow suite are one sentence (AC-27.1)"
# fails-when: the tick or the card spells the slow-suite sentence itself, and the two drift apart.
expect_eq "(w1-pre) both surfaces gave a line for a in §SLOW (the extractors read real output)" "yes|yes" \
  "$(ss_has "$SS_TICK_LINE" 'a.test.sh 2s')|$(ss_has "$SS_CARD_LINE" 'a.test.sh 2s')"
expect_eq "(w1) the card's record line is the tick's line" "$SS_TICK_LINE" "$SS_CARD_LINE"

finish
