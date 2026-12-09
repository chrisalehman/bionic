#!/bin/bash
# tests/close-out-3.test.sh — payload/scripts/close-out.sh, part 3: §HAND-HOLDS to DEBT-LINES. Helpers: tests/close-out.prelude.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/roster-row.sh"   # the one roster-row builder
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/close-out.prelude.sh"

section "§HAND-HOLDS — wave-35 T12 (REQ-8 AC-8.1, D17): the hand-hold count is folded from the lines the escape-hatch verbs wrote"
# Each kind counts only the line its verb wrote: prose saying `by-hand`, or a roster key with no event beside it, counts nothing.
HH_C="$(printf 'd%.0s' $(seq 40))"
# The window opens at the plan's approval (2026-09-14), before every line, so the default window counts what a window
# opening before every line counts. acts= is the eight lines the hands question answers: the hand landing, the
# stop-run, two amends, the adopt, the hold, the extend and the plumb-line.
HH_ALL="hand-holds: total=11 · acts=8 · by-hand=1 · stop-runs=1 · declines=1 · lifts=1 · amends=2 · holds=1 · extensions=1 · waivers=1 · second-regressions=1 · adoptions=1 · fixed=0 · needs-you=0 · unplaced=0"
HH_WANT="$HH_ALL"
# hh_plant <project> -> one use of every verb, and prose that counts nothing
hh_plant() {
  local p="$1" plan="$1/$PLAN_REL" l h w; l="$(run_log "$plan")"
  case "$p" in "$SANDBOX"/*) : ;; *) echo "hh_plant: refusing outside the sandbox: '$p'" >&2; return 1 ;; esac
  mkdir -p "${l%/*}"
  {
    printf 'run/v1|ev=ready|row=T1|name=w-T1|commit=%s|branch=wt/01-T1|tree=%s/.worktrees/01-T1|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-06T10:00:00Z\n' "$HH_C" "$p"
    printf 'run/v1|ev=published|row=T1|commit=%s|kind=queue|by=-|why=-|at=2026-10-06T10:30:00Z\n' "$HH_C"
    printf 'run/v1|ev=published|row=T2|commit=%s|kind=hand|by=Chris|why=the line was down|at=2026-10-06T10:40:00Z\n' "$HH_C"
    printf 'run/v1|ev=hand|what=stop-run|request=2156|who=fixture:w-T3|kind=whole|key=tests/run.sh|by=fixture|why=parked behind a dead holder|at=2026-10-06T10:50:00Z\n'
  } >> "$l"
  {
    printf 'run/v1|ev=stop|session=fixture|turn=|current=4|state=decline|ceiling=6|width=|open=|free=|ready=T1|launched=|declined=no room|missed=0|idle=|room=|at=2026-10-06T09:00:00Z\n'
    printf 'run/v1|ev=stop|session=fixture|turn=|current=4|state=lift|ceiling=6|width=|open=|free=|ready=|launched=|declined=|missed=0|idle=|room=|at=2026-10-06T09:10:00Z\n'
    printf 'run/v1|ev=stop|session=fixture|turn=t1|current=4|state=hold|ceiling=|width=6|open=6|free=0|ready=T1|launched=|declined=|missed=0|idle=|room=0|at=2026-10-06T09:20:00Z\n'
    printf 'run/v1|ev=stop|session=fixture|turn=t2|current=4|state=ok|ceiling=|width=6|open=5|free=1|ready=|launched=T1|declined=|missed=0|idle=|room=1|at=2026-10-06T09:30:00Z\n'
  } >> "$l"
  {
    printf 'run/v1|ev=hand|by=fixture|name=w-a|what=amend|why=widen the files|at=2026-10-06T10:00:00Z\n'
    printf 'run/v1|ev=hand|by=fixture|name=w-b|what=amend|why=add a suite|at=2026-10-06T11:00:00Z\n'
    printf 'run/v1|ev=hand|agent=ad|by=fixture|from=old-sid|name=w-d|what=adopt|why=the session was cleared|at=2026-10-06T11:30:00Z\n'
    printf 'run/v1|ev=hand|by=fixture|name=w-a|what=hold|why=waiting on the reader|at=2026-10-06T12:00:00Z\n'
    printf 'run/v1|ev=hand|by=fixture|name=w-c|what=extend|why=more work|at=2026-10-06T12:30:00Z\n'
  } >> "$l"
  seal_fixture "$plan" "$l"
  {
    roster_row_fixture status=identified name=w-x agent_id=ax plan="$plan" amended="2026-10-06T12:40:00Z widen the files"
    roster_row_fixture status=identified name=w-x agent_id=ax plan="$plan" held="2026-10-06T12:40:00Z waiting fp=1-2-3"
    roster_row_fixture status=identified name=w-x agent_id=ax plan="$plan" extended="2026-10-06T12:40:00Z more work"
    roster_row_fixture status=identified name=w-y agent_id=ay source=adopted adopted_from=old-sid plan="$plan"
  } >> "$p/.bionic/tmp/roster-fixture.state"
  h="$(bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 1; proof_last "$2" floor' _ "$REPO_ROOT/payload/scripts/lib" "$plan")"
  expect_nonempty "HH-0a precondition: the fixture run already holds one floor proof, whose head the second reuses" "$h"
  bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 1
    LOG_AT=2026-10-06T12:00:00Z proof_approval_event "$2" regression-2 "by=Chris Lehman" said=yes \
      && LOG_AT=2026-10-06T13:00:00Z proof_event "$2" kind=regression "head=$3" evidence=record/wave-01-fixture/floor-2.log \
      && LOG_AT=2026-10-06T13:10:00Z proof_waiver_event "$2" question=evidence "head=$3" "by=Chris Lehman" "said=waive it"' \
    _ "$REPO_ROOT/payload/scripts/lib" "$plan" "$h" || echo "hh_plant: a writer refused an event in '$p'" >&2
  printf 'run/v1|ev=hand|ac=AC-1|what=plumb-line|by=Chris Lehman|said=plumb the line|at=2026-10-06\n' >> "$l"
  w="$(mktemp "$SANDBOX/hh-plan.XXXXXX")"
  awk '
    /^## Tasks/ { print "- T1: landed by-hand (kind=hand) after waived: evidence; approved: regression-2 was discussed"
                  print "  waiver: someone said we might waive this later"; print ""
                  print "```"; print "proved: kind=regression head=0123456789abcdef at=2026-10-06T14:00:00Z evidence=x"
                  print "approved: regression-2 by Someone 2026-10-06T14:00:00Z \"quoted in a fence\""
                  print "waived: question=adversarial head=0123456789abcdef by Someone 2026-10-06T14:00:00Z \"fenced\""; print "\140\140\140"; print ""; print; next }
    { print }' "$plan" > "$w" && mv "$w" "$plan"
  # planted after co_fixture sealed the world, so it is sealed again
  seal_fixture "$plan" "$l"
}
PH="$(co_fixture handholds)"; advance_to "$PH" 8
hh_plant "$PH"
HH_OUT="$(hh_report "$PH" --hand-holds)"
expect_eq "HH-1 landing-report --hand-holds prints the hand-holds line, every kind counted from its own line" "$HH_WANT" \
  "$(printf '%s\n' "$HH_OUT" | grep '^hand-holds: ')"
expect_eq "HH-1b …and a window opening before every line counts every kind from its own line" "$HH_ALL" \
  "$(hh_report "$PH" --hand-holds --since 2026-10-01T00:00:00Z | grep '^hand-holds: ')"
expect_eq "HH-2 …after the landings line, which is the one the default prints" "1/2" \
  "$(printf '%s\n' "$HH_OUT" | grep -c '^landings: ')/$(printf '%s\n' "$HH_OUT" | grep -n '^hand-holds: ' | cut -d: -f1)"
expect_eq "HH-3 the default landing-report prints no hand-holds line (its output stays what it was)" "0" \
  "$(hh_report "$PH" | grep -c '^hand-holds')"
PHP="$(co_fixture handholds-prose)"; advance_to "$PHP" 8
awk '/^## Tasks/ { print "- T1: landed by-hand (kind=hand) after waived: evidence; approved: regression-2 was discussed; a second floor"; print ""; print; next } { print }' \
  "$PHP/$PLAN_REL" > "$PHP/plan.b" && mv "$PHP/plan.b" "$PHP/$PLAN_REL"
seal_fixture "$PHP/$PLAN_REL" "$PHP/$LOG_REL"
HH_PROSE="$(hh_report "$PHP" --hand-holds)"
expect_eq "HH-4 a run whose only by-hand, stop-run, decline, lift, waiver and approval are prose counts zero in every kind" \
  "hand-holds: total=0 · acts=0 · by-hand=0 · stop-runs=0 · declines=0 · lifts=0 · amends=0 · holds=0 · extensions=0 · waivers=0 · second-regressions=0 · adoptions=0 · fixed=0 · needs-you=0 · unplaced=0" \
  "$(printf '%s\n' "$HH_PROSE" | grep '^hand-holds: ')"
run_close "$PH" check
expect_eq "HH-5 check prints the hand-holds line on the card" "$HH_WANT" "$(printf '%s\n' "$CO_OUT" | grep '^hand-holds: ')"
run_close "$PH" run
expect_eq "HH-6 run exits 0, prints the same line on the card, and the wipe took the roster it read" "0/$HH_WANT/0" \
  "$CO_RC/$(printf '%s\n' "$CO_OUT" | grep '^hand-holds: ')/$(tmp_entries "$PH")"
expect_eq "HH-7b …and the section sits after ## Landings and before the Resume instruction" "yes" \
  "$(awk '/^## Landings$/ { a = NR } /^## Hand-holds$/ { b = NR } /^## Resume instruction/ { c = NR } END { print (a && b > a && c > b) ? "yes" : "no" }' "$PH/$CONT_REL")"
PHS="$(co_fixture handholds-stoprun)"; advance_to "$PHS" 8
{
  printf 'run/v1|ev=ready|row=T1|name=w-T1|commit=%s|branch=wt/01-T1|tree=%s/.worktrees/01-T1|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-06T10:00:00Z\n' "$HH_C" "$PHS"
  printf 'run/v1|ev=published|row=T1|commit=%s|kind=queue|by=-|why=-|at=2026-10-06T10:30:00Z\n' "$HH_C"
  printf 'run/v1|ev=hand|what=stop-run|request=2156|who=fixture:w-T1|kind=whole|key=tests/run.sh|by=fixture|why=parked behind a dead holder|at=2026-10-06T10:50:00Z\n'
} >> "$PHS/$LOG_REL"
seal_fixture "$PHS/$PLAN_REL" "$PHS/$LOG_REL"
expect_eq "HH-13a precondition: the run's log holds one stop-run and one published line of kind queue" "1/1" \
  "$(/usr/bin/grep -c '^run/v1|ev=hand|what=stop-run|' "$PHS/$LOG_REL" | tr -d ' ')/$(/usr/bin/grep -c '^run/v1|ev=published|.*|kind=queue|' "$PHS/$LOG_REL" | tr -d ' ')"
run_close "$PHS" check
expect_contains "HH-13 AC-2.3 one ev=stop-run reads stop-runs=1 · by-hand=0 on the card, counted in the total" \
  "hand-holds: total=1 · acts=1 · by-hand=0 · stop-runs=1 · declines=0 " "$(printf '%s\n' "$CO_OUT" | grep '^hand-holds: ')"
PHE="$(co_fixture handholds-existing)"; advance_to "$PHE" 8; hh_plant "$PHE"
mkdir -p "$PHE/${CONT_REL%/*}"
printf '# continuation — hand written\n\nmy own note on the close\n\n## Deferrals\n\nnone, said the person\n\n## Resume instruction\n\nedited by a person\n' > "$PHE/$CONT_REL"
HHE_CK0="$(cksum < "$PHE/$CONT_REL")"
run_close "$PHE" check
expect_eq "HH-8a …and writes nothing" "$HHE_CK0" "$(cksum < "$PHE/$CONT_REL")"
run_close "$PHE" run
expect_eq "HH-9c …and the person's Resume instruction is still the last section" "## Resume instruction" \
  "$(/usr/bin/grep '^## ' "$PHE/$CONT_REL" | tail -n 1)"
expect_contains "HH-9d …and run says what it added" "added the ## Hand-holds section" "$CO_OUT"
# a fresh fixture: a closed plan refuses a second run
PHE2="$(co_fixture handholds-existing2)"; advance_to "$PHE2" 8; hh_plant "$PHE2"
mkdir -p "$PHE2/${CONT_REL%/*}"; cp "$PHE/$CONT_REL" "$PHE2/$CONT_REL"
HHE_CK1="$(cksum < "$PHE2/$CONT_REL")"
run_close "$PHE2" run
expect_eq "HH-10b …run exits 0, its card prints the line and reports no add" "0|yes|no" \
  "$CO_RC|$(contains "$CO_OUT" "hand-holds: total=")|$(contains "$CO_OUT" "added the ## Hand-holds")"
PHE3="$(co_fixture handholds-existing3)"; advance_to "$PHE3" 8; hh_plant "$PHE3"
mkdir -p "$PHE3/${CONT_REL%/*}"
printf '# continuation — hand written\n\n## Deferrals\n\n## Hand-holds\n\nthe person counted two by hand\n\n## Resume instruction\n\nedited by a person\n' > "$PHE3/$CONT_REL"
run_close "$PHE3" run
expect_eq "HH-11a …run exits 0, and the Resume instruction after it is as it was" "0|## Resume instruction|edited by a person" \
  "$CO_RC|$(awk '/^## Resume instruction$/ { s = 1 } s && NF' "$PHE3/$CONT_REL" | paste -sd'|' -)"
PHE4="$(co_fixture handholds-existing4)"; advance_to "$PHE4" 8; hh_plant "$PHE4"
mkdir -p "$PHE4/${CONT_REL%/*}"
printf '# continuation — hand written\n\n## Deferrals\n\n## Hand-holds\n\n%s\n\n## Governed by\n\ngoverned-by: installed 0.0.0, typed by a person\n\n## Resume instruction\n\nedited by a person\n' "$HH_WANT" > "$PHE4/$CONT_REL"
HHE_CK4="$(cksum < "$PHE4/$CONT_REL")"
run_close "$PHE4" run

HH_MUT="$(mktemp -d "${TMPDIR:-/tmp}/close-out-hh-mut.XXXXXX")"
mkdir -p "$HH_MUT/scripts"; ln -s "$REPO_ROOT/payload/scripts/lib" "$HH_MUT/scripts/lib"
ln -s "$REPO_ROOT/payload/scripts/card.sh" "$HH_MUT/scripts/card.sh"
sed 's/^\$(co_hand_holds_section)$//' "$SCRIPT" > "$HH_MUT/scripts/close-out.sh"
expect_eq "HH-mut0 the doctored copy differs from the script in exactly one line (the doctor took)" "1" \
  "$(diff "$SCRIPT" "$HH_MUT/scripts/close-out.sh" | /usr/bin/grep -c '^>')"
rm -rf "$HH_MUT"

# SC: the poker the close starts is a stub that logs its arguments and runs the real one, so the children a verb starts show.
SC_DIR="$(mktemp -d "${TMPDIR:-/tmp}/close-out-sc.XXXXXX")"
mkdir -p "$SC_DIR/scripts"; ln -s "$REPO_ROOT/payload/scripts/lib" "$SC_DIR/scripts/lib"
ln -s "$REPO_ROOT/payload/scripts/card.sh" "$SC_DIR/scripts/card.sh"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/calls"\nexec bash "%s/payload/hooks/session-poker.sh" "$@"\n' "$SC_DIR" "$REPO_ROOT" > "$SC_DIR/poker.sh"
sed "s|^co_poker() .*|co_poker() { printf '%s' \"$SC_DIR/poker.sh\"; }|" "$SCRIPT" > "$SC_DIR/scripts/close-out.sh"
expect_eq "SC-0 precondition: the doctored copy differs from the script in exactly the poker's line" "1" \
  "$(diff "$SCRIPT" "$SC_DIR/scripts/close-out.sh" | /usr/bin/grep -c '^>')"
sc_calls() {  # <verb> -> the stub's log from one run of the doctored close over a fresh fixture holding a continuation
  local f; f="$(co_fixture "sc-$1")"; advance_to "$f" 8; rm -f "$SC_DIR/calls"
  mkdir -p "$f/${CONT_REL%/*}"
  printf '# continuation — hand written\n\n## Deferrals\n\nnone, said the person\n\n## Resume instruction\n\nedited by a person\n' > "$f/$CONT_REL"
  SCRIPT="$SC_DIR/scripts/close-out.sh" run_close "$f" "$1"
  cat "$SC_DIR/calls" 2>/dev/null
}
SC_CK="$(sc_calls check)"; SC_RUN="$(sc_calls run)"
expect_nonempty "SC-1 precondition: the check's children are logged by the stub" "$SC_CK"
expect_eq "SC-2 a run starts the scorecard's child once" "1" "$(printf '%s\n' "$SC_RUN" | /usr/bin/grep -c -e '^landing-report --scorecard ')"
expect_eq "SC-3 a check writes no scorecard child" "0" "$(printf '%s\n' "$SC_CK" | /usr/bin/grep -c -e '^landing-report --scorecard ')"
rm -rf "$SC_DIR"


section "§FLOOR-DECLARED (wave-28 T75; REQ-17 AC-17.1, D36): close-out proceeds on a declared floor's log"
# The fixture's working head holds no tests/ directory, so only the declared floor can pass.
PFL="$(co_fixture floor-declared)"
FL_SID="closeout-floor-1"
sed '/|ev=proof|kind=regression|/d' "$PFL/$LOG_REL" > "$PFL/$LOG_REL.n" && mv "$PFL/$LOG_REL.n" "$PFL/$LOG_REL"
# The plan names its whole run, T3, which regression-run --for answers; the run's log lands it.
awk '{ print } /^\| T2 \| 4 \| build/ { print "| T3 | 5 | test | the whole run | — | 10 | AC-1 | — | — |" }' "$PFL/$PLAN_REL" > "$PFL/$PLAN_REL.t" && mv "$PFL/$PLAN_REL.t" "$PFL/$PLAN_REL"
printf 'run/v1|ev=published|row=T3|at=2026-10-04T00:59:00Z\n' >> "$PFL/$LOG_REL"
seal_fixture "$PFL/$PLAN_REL" "$PFL/$LOG_REL"
printf 'regression-command: true\n' >> "$PFL/.bionic/config.yaml"
( in_fixture "$PFL" || exit 1; . "$REPO_ROOT/tests/lib/bound-marker.sh"; bound_marker "$PFL" "$FL_SID" "$PFL/$PLAN_REL" )
fl_poke() {  # <verb> [<arg>...] -> FL_RC, FL_OUT: the real poker verb, in the fixture, as this session
  ( in_fixture "$PFL" || exit 9
    HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_SWAP_PCT=0 \
      CLAUDE_CODE_SESSION_ID="$FL_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" ) > "$SANDBOX/fl-poker" 2>&1
  FL_RC=$?; FL_OUT="$(cat "$SANDBOX/fl-poker")"
}
FL_H="$(fixture_git "$PFL" rev-parse wave/01-fixture)"
fl_poke regression-run --for T3
expect_eq "FL1 regression-run runs the declared floor at the working head (exit 0), its log opening head= dirty=0 and closing rc=0 (wave-36 T35)" \
  "0|head=$FL_H dirty=0|rc=0" \
  "$FL_RC|$(head -n 1 "$PFL/.bionic/docs/record/wave-01-fixture/regression-run-$FL_H.log" 2>/dev/null)|$(tail -n 1 "$PFL/.bionic/docs/record/wave-01-fixture/regression-run-$FL_H.log" 2>/dev/null)"
# proof-add is not driven: its dry commit runs the real gate at current: 4, which this Step-7 plan cannot meet.
FL_AT="$(bash -c '. "$1/roots.sh" && . "$1/proof.sh" || exit 9
  h="$(proof_attested regression "$2/record/wave-01-fixture/regression-run-$3.log" "$4" "$6" "" "$5")" || { printf "%s" "$h"; exit 1; }
  LOG_AT=2026-10-04T13:00:00Z proof_event "$6" kind=regression "head=$h" "evidence=record/wave-01-fixture/regression-run-$3.log" && printf "%s" "$h"' \
  _ "$REPO_ROOT/payload/scripts/lib" "$PFL/.bionic/docs" "$FL_H" "$PFL-wave" "$PFL" "$PFL/$PLAN_REL" 2>&1)"
fl_poke current 8
expect_eq "FL3 current 8 is admitted on the facts (exit 0)" "0|n=8" "$FL_RC|$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$PFL/$PLAN_REL" step | head -1)"
run_close "$PFL" run
expect_eq "FL4 AC-17.1 close-out.sh run delivers on a declared floor's proof (rc 0), the plan closed" "0|1" \
  "$CO_RC|$(run_open_rc "$PFL/$PLAN_REL")"
[ "$CO_RC" = 0 ] || printf '      close-out said: %s\n' "$(printf '%s' "$CO_OUT" | tail -n 5)"

PFN="$(co_fixture floor-any)"
FN_SID="closeout-floor-2"
sed '/|ev=proof|kind=regression|/d' "$PFN/$LOG_REL" > "$PFN/$LOG_REL.n" && mv "$PFN/$LOG_REL.n" "$PFN/$LOG_REL"
seal_fixture "$PFN/$PLAN_REL" "$PFN/$LOG_REL"
( in_fixture "$PFN" || exit 1; . "$REPO_ROOT/tests/lib/bound-marker.sh"; bound_marker "$PFN" "$FN_SID" "$PFN/$PLAN_REL" )
FN_H="$(fixture_git "$PFN" rev-parse wave/01-fixture)"
mkdir -p "$PFN/.bionic/docs/record/wave-01-fixture"
printf '$ pnpm ci:local\n412 passed\n' | regression_fixture "$PFN/$PLAN_REL" "$PFN/.bionic/docs/record/wave-01-fixture/ci.log" "$FN_H" 0 0
FN_AT="$(bash -c '. "$1/roots.sh" && . "$1/proof.sh" || exit 9
  h="$(proof_attested regression "$2/record/wave-01-fixture/ci.log" "$3" "$5" "" "$4")" || { printf "%s" "$h"; exit 1; }
  LOG_AT=2026-10-04T13:00:00Z proof_event "$5" kind=regression "head=$h" evidence=record/wave-01-fixture/ci.log && printf "%s" "$h"' \
  _ "$REPO_ROOT/payload/scripts/lib" "$PFN/.bionic/docs" "$PFN-wave" "$PFN" "$PFN/$PLAN_REL" 2>&1)"
FN_RC="$( ( in_fixture "$PFN" || exit 9
  HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" \
    CLAUDE_CODE_SESSION_ID="$FN_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" current 8 ) > "$SANDBOX/fn-poker" 2>&1; echo $?)"
expect_eq "FL7 AC-7.10 current 8 is admitted on that floor (exit 0)" "0|n=8" "$FN_RC|$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$PFN/$PLAN_REL" step | head -1)"
run_close "$PFN" run
expect_eq "FL8 AC-7.10 close-out.sh run delivers on the project's own runner's log (rc 0), the plan closed" "0|1" \
  "$CO_RC|$(run_open_rc "$PFN/$PLAN_REL")"

section "DEBT-CARD — wave-30 T22 (AC-11.4, AC-11.2; D2, P2): the release card says the run's touches and burns; the continuation carries each unburned item"
# fails-when: the card omits the line or prints a count of items; the continuation omits an unburned item.
# FIXTURE FIDELITY: the debts are planted as the events `session-poker.sh debt` writes.
PDB="$(co_fixture debtcard1)"; advance_to "$PDB" 8
debt_plant "$PDB"
run_close "$PDB" check
expect_eq "DEBT-CARD-1 check exits 0 over a run that keeps a debt ledger" "0" "$CO_RC"
expect_eq "DEBT-CARD-2 …and its card prints the run's touches and burns: 4+1+0 touched, one burned" \
  "debt: touched 5 · burned 1" "$(printf '%s\n' "$CO_OUT" | /usr/bin/grep '^debt: ')"
run_close "$PDB" run
expect_eq "DEBT-CARD-3 run exits 0" "0" "$CO_RC"
expect_eq "DEBT-CARD-4 …and prints the same line once (AC-11.4), not the ledger's three items" \
  "debt: touched 5 · burned 1" "$(printf '%s\n' "$CO_OUT" | /usr/bin/grep '^debt: ')"
expect_nonempty "DEBT-CARD-5 precondition: the extractor finds lines under ## Deferrals" "$(carry_section "$PDB/$CONT_REL")"
expect_eq "DEBT-CARD-6 the continuation carries each unburned item, in ledger order, and not the burned one (AC-11.2)" \
"debt: tree_count duplicate \"lib/a.sh:1, lib/b.sh:2\" touches=4 raised-by=record/wave-01-fixture/critic-structure.md from=$CARRY_W
debt: pair_x unpinned-pair \"lib/d.sh:9\" touches=0 raised-by=record/wave-01-fixture/critic-adversarial.md from=$CARRY_W" \
  "$(carry_section "$PDB/$CONT_REL" | /usr/bin/grep '^debt: ')"
expect_absent "DEBT-CARD-7 …the burned item is not carried" "log_shim" "$(carry_section "$PDB/$CONT_REL")"

PDN="$(co_fixture debtcard2)"; advance_to "$PDN" 8
run_close "$PDN" run
expect_eq "DEBT-CARD-8 a run with no ledger exits 0 and its card prints touched 0 · burned 0" \
  "0|debt: touched 0 · burned 0" "$CO_RC|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep '^debt: ')"
expect_nonempty "DEBT-CARD-9 precondition: its continuation has a Deferrals heading to read" "$(/usr/bin/grep '^## Deferrals$' "$PDN/$CONT_REL")"
expect_absent "DEBT-CARD-9b …and carries no debt line" "debt: " "$(carry_section "$PDN/$CONT_REL")"

PDE="$(co_fixture debtcard3)"; advance_to "$PDE" 8
debt_plant "$PDE"
mkdir -p "$PDE/${CONT_REL%/*}"
printf '# continuation — hand written\n\n## Deferrals\n\nnone, said the person\n' > "$PDE/$CONT_REL"
run_close "$PDE" run
expect_eq "DEBT-CARD-10 run over a written continuation exits 0" "0" "$CO_RC"

section "DEBT-RECARRY — wave-30 T23 (A-orch-44; AC-11.2): an inherited debt line the run's ledger does not hold is carried again"
# fails-when: an unadopted item is dropped, or an adopted one is carried twice.
RC_FROM="from=$CARRY_PREV"
RC_HELD="debt: tree_count duplicate \"lib/a.sh:1, lib/b.sh:2\" touches=2 raised-by=record/$CARRY_PREV/critic-structure.md $RC_FROM"
RC_PAID="debt: log_shim one-case-abstraction \"lib/c.sh:3\" touches=1 raised-by=record/$CARRY_PREV/critic-structure.md $RC_FROM"
RC_LOOSE="debt: orphan_x duplicate \"lib/z.sh:7\" touches=3 raised-by=record/$CARRY_PREV/critic-structure.md $RC_FROM"
PRC="$(co_fixture debtrecarry1)"; advance_to "$PRC" 8
debt_plant "$PRC"
mkdir -p "$PRC/.bionic/docs/record/$CARRY_PREV"
printf '%s\n' "# continuation — $CARRY_PREV" "" "## Deferrals" "" "$RC_HELD" "$RC_PAID" "$RC_LOOSE" \
  "" "## Resume instruction" "" "nothing" > "$PRC/.bionic/docs/record/$CARRY_PREV/continuation.md"
expect_eq "DEBT-RECARRY-0 precondition: card.sh inherited-debt reads the predecessor's three debt lines, as written" \
"$RC_HELD
$RC_PAID
$RC_LOOSE" "$(bash "$REPO_ROOT/payload/scripts/card.sh" inherited-debt "$PRC/.bionic/docs/plans/epic-fx/wave-01-fixture.requirements.md" 2>/dev/null)"
run_close "$PRC" run
expect_eq "DEBT-RECARRY-1 run exits 0 over a run that inherited three debt lines and keeps a ledger" "0" "$CO_RC"
expect_eq "DEBT-RECARRY-2 the ledger's unburned items, then the inherited line no ledger holds, as written with its from=" \
"debt: tree_count duplicate \"lib/a.sh:1, lib/b.sh:2\" touches=4 raised-by=record/wave-01-fixture/critic-structure.md from=$CARRY_W
debt: pair_x unpinned-pair \"lib/d.sh:9\" touches=0 raised-by=record/wave-01-fixture/critic-adversarial.md from=$CARRY_W
$RC_LOOSE" "$(carry_section "$PRC/$CONT_REL" | /usr/bin/grep '^debt: ')"
expect_absent "DEBT-RECARRY-3 …the inherited line whose concept and kind the ledger holds is not carried twice" \
  "touches=2 raised-by=record/$CARRY_PREV/critic-structure.md" "$(carry_section "$PRC/$CONT_REL")"
expect_absent "DEBT-RECARRY-4 …nor the one the ledger burned" "log_shim" "$(carry_section "$PRC/$CONT_REL")"
expect_absent "REG-1b …and never calls it the floor's result" "floor result" "$(cat "$PRC/$CONT_REL" 2>/dev/null)"
PRN="$(co_fixture debtrecarry2)"; advance_to "$PRN" 8
mkdir -p "$PRN/.bionic/docs/record/$CARRY_PREV"
printf '%s\n' "# continuation — $CARRY_PREV" "" "## Deferrals" "" "$RC_HELD" "$RC_LOOSE" \
  "" "## Resume instruction" "" "nothing" > "$PRN/.bionic/docs/record/$CARRY_PREV/continuation.md"
run_close "$PRN" run
expect_eq "DEBT-RECARRY-5 a run with no ledger exits 0 and carries both inherited debt lines, as written" \
  "0|$RC_HELD
$RC_LOOSE" "$CO_RC|$(carry_section "$PRN/$CONT_REL" | /usr/bin/grep '^debt: ')"

section "DEBT-LINES — wave-36 T13 (D13; REQ-7 AC-7.8; A-orch-1): close-out carries only debt lines that parse, refusing a debt whose line does not, naming it"
# fails-when: the continuation carries the unparseable line, or the next run's Step-1 card is refused on it.
DL_BAD='run/v1|ev=debt|concept=hole_x|kind=hole|sites=lib/e.sh:5|raised-by=record/wave-01-fixture/assumptions.md A-orch-46|touches=0|at=2026-10-04T12:00:00Z'
DL_GOOD='run/v1|ev=debt|concept=hole_x|kind=hole|sites=lib/e.sh:5|raised-by=record/wave-01-fixture/assumptions.md#A-orch-46|touches=0|at=2026-10-04T12:00:00Z'
PDL="$(co_fixture debtlines1)"; advance_to "$PDL" 8
debt_plant "$PDL"
DL_LED="$(run_log "$PDL/$PLAN_REL")"
printf '%s\n' "$DL_BAD" >> "$DL_LED"
seal_fixture "$PDL/$PLAN_REL" "$DL_LED"
run_close "$PDL" check
expect_eq "DEBT-LINES-1 check exits 0 over a debt with an unparseable line" "0" "$CO_RC"
cp "$PDL/$PLAN_REL" "$SANDBOX/dl-plan-before"
run_close "$PDL" run
expect_eq "DEBT-LINES-2 AC-7.8 run refuses a debt with a space in its source field (exit 2)" "2" "$CO_RC"
expect_false "DEBT-LINES-2c …and no continuation was written" test -e "$PDL/$CONT_REL"
expect_true "DEBT-LINES-2d …the plan byte-identical, nothing done" cmp -s "$SANDBOX/dl-plan-before" "$PDL/$PLAN_REL"
awk -v bad="$DL_BAD" -v good="$DL_GOOD" '$0 == bad { $0 = good } { print }' "$DL_LED" > "$DL_LED.new" && mv "$DL_LED.new" "$DL_LED"
seal_fixture "$PDL/$PLAN_REL" "$DL_LED"
run_close "$PDL" run
expect_eq "DEBT-LINES-3b the corrected debt closes (exit 0)" "0" "$CO_RC"
DL_CARRY="debt: hole_x hole \"lib/e.sh:5\" touches=0 raised-by=record/wave-01-fixture/assumptions.md#A-orch-46 from=$CARRY_W"
expect_eq "DEBT-LINES-3c …and the continuation carries the unburned items, the corrected one last" \
"debt: tree_count duplicate \"lib/a.sh:1, lib/b.sh:2\" touches=4 raised-by=record/wave-01-fixture/critic-structure.md from=$CARRY_W
debt: pair_x unpinned-pair \"lib/d.sh:9\" touches=0 raised-by=record/wave-01-fixture/critic-adversarial.md from=$CARRY_W
$DL_CARRY" "$(carry_section "$PDL/$CONT_REL" | /usr/bin/grep '^debt: ')"
DL_REQ="$PDL/.bionic/docs/specs/epic-fx/wave-02-next.requirements.md"; mkdir -p "${DL_REQ%/*}"
printf '%s\n' '---' 'sdlc-step: 1' 'working-branch: wave/02-next' 'integration-branch: main' 'base-sha: abc1234' '---' '' \
  '# next wave · requirements' '' '## Goal' '' 'Read the debt the predecessor carried.' '' \
  '## Not Doing' '' '- Nothing excluded.' '' '## Requirements and acceptance criteria' '' \
  '### REQ-1 — the one requirement' '' 'The next run reads the debt its predecessor carried.' '' \
  'provenance: user 2026-10-13 "carry it"' \
  '- AC-1.1 the criterion. Fails when: it does not hold.' > "$DL_REQ"
DL_CARD="$(bash "$REPO_ROOT/payload/scripts/card.sh" step1 "$DL_REQ" 2>"$SANDBOX/dl-card.err" 0<&-)"; DL_CRC=$?
expect_eq "DEBT-LINES-4 AC-7.8 the next run's card.sh step1 over the continuation renders (exit 0, nothing refused)" "0|" \
  "$DL_CRC|$(cat "$SANDBOX/dl-card.err")"
# DEBT-LINES-4's exit 0 is the proof the corrected line parses.
DL_N="$(carry_section "$PDL/$CONT_REL" | /usr/bin/grep -c -e '^deferred: ' -e '^debt: ' | tr -d ' ')"
expect_absent "DEBT-LINES-4c …printing none of them, the corrected debt line included" "hole_x hole" "$DL_CARD"

section "SHAPELESS — a disposal line of no shape makes the close refuse, naming the line"
# fails-when: the close's read of the inherited deferrals throws away the words of the card's refusal.
PSL="$(co_fixture shapeless1)"; advance_to "$PSL" 8
printf '\n## Inherited deferrals\n\nadopted: x#1 as req-3\n' >> "$PSL/.bionic/docs/plans/epic-fx/wave-01-fixture.requirements.md"
run_close "$PSL" run
expect_eq "SHAPELESS-1 run exits 2, its words naming the disposal line" "2|yes" \
  "$CO_RC|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -qF 'adopted: x#1 as req-3' && echo yes)"

finish
