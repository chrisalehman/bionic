#!/bin/bash
# Tests for hooks/session-poker.sh — shard 4: §TICK-LANDS to the end.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/live-answer.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/fixed-reading.sh"

# W2_POKER_UNDER_TEST=/tmp/mutant.sh runs the suite against a mutated copy.
POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"

S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
. "$(dirname "$0")/session-poker.prelude.sh"
# row_states <plan> <id>... -> each row's state, a space between, from one units_rows: one read serves every row a check names.
row_states() {
  ( . "$(dirname "$S46_LIB")/units.sh" >/dev/null 2>&1; units_rows "$1" ) | awk -F'\t' -v ids="${*:2}" \
    'BEGIN { n = split(ids, w, " ") } { s[$1] = $10 } END { for (i = 1; i <= n; i++) printf "%s%s", (i > 1 ? " " : ""), s[w[i]] }'
}

TL_RD="record/wave-01-fixture"; TL_D=".bionic/docs/$TL_RD"
st_until() {
  local n=$(( $1 * 10 )); shift
  while [ "$n" -gt 0 ]; do "$@" && return 0; n=$((n - 1)); sleep 0.1; done
  return 1
}
tl_pass() { printf 'question: evidence\nresult: pass\nscope: piece\nverdict: CONFIRMED\n' > "$1"; }
st_world() {  # <label> -> RST, PST, ST_WT
  RST="$(make_repo "$1")"; ( cd "$RST" && git commit -q --allow-empty -m init )
  ST_CTL="$TMPROOT/starter-ctl"; mkdir -p "$ST_CTL" "$RST/tests"
  cat > "$RST/tests/run.sh" <<RUNNER
#!/bin/bash
: > "$ST_CTL/ran"; i=0; while [ -e "$ST_CTL/hold" ] && [ "\$i" -lt 600 ]; do i=\$((i + 1)); sleep 0.1; done
[ ! -e "$ST_CTL/red" ] || { printf 'Gating: 0 passed, 1 failed\nFailed:\n    - r.test.sh\n'; exit 1; }
printf 'Gating: 1 passed, 0 failed\n'
RUNNER
  ( cd "$RST" && git add tests/run.sh && git commit -qm runner ) >/dev/null 2>&1
  ST_B="$(git -C "$RST" rev-parse HEAD)"
  PST="$(s42_plan "$RST" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${ST_B:0:8}
  branch: wave/01-fixture")"
  git -C "$RST" worktree add -q -b wave/01-fixture "$RST/.worktrees/01-fixture" "$ST_B" >/dev/null 2>&1
  ST_WT="$RST/.worktrees/01-fixture"; ST_DIR="$RST/.bionic/docs/record/wave-01-fixture"; mkdir -p "$ST_DIR"
  ST_H0="$(s57_commit "$ST_WT" lib/a.sh H0)"
  printf 'Gating: 1 passed, 0 failed\n' | regression_fixture "$PST" "$ST_DIR/whole-h0.log" "$ST_H0" 0 0
  poke "$RST" proof-add regression record/wave-01-fixture/whole-h0.log
  ST_H1="$(s57_commit "$ST_WT" lib/a.sh H1)"
  new_roster "$RST"
  awk '{ print } /^walk: / { print "unplanned-runs: 2" }' "$PST" > "$PST.t" && mv "$PST.t" "$PST"
  s42_builds_landed "$PST"; printf 'run/v1|ev=published|row=T5|at=2026-10-04T00:31:00Z\n' >> "$(plan_fixture_log "$PST")"
  seal_fixture "$PST" "$(plan_fixture_log "$PST")"
}
wk_world() {  # <label> -> RWK, PWK
  RWK="$(make_repo "$1")"; ( cd "$RWK" && git commit -q --allow-empty -m init )
  WK_B="$(git -C "$RWK" rev-parse HEAD)"
  PWK="$(s42_plan "$RWK" 5 "  worktree: .worktrees/01-fixture
  base-sha: ${WK_B:0:8}
  branch: wave/01-fixture")"
  s42_builds_landed "$PWK"
}

section "§TICK-LANDS: the tick lands a record row on the registration its kind owes, one published event, no cell"
# fails-when: a row lands on its file alone, a landing writes a cell or a step line, a reason is told at every tick,
# a refusal names no fix, or a row that waits on a landed row stays unready. The reviews sit at the regression's step,
# after it, so they wait on no planned run and the tick tells their registration at once.
# The tick prints only from its exit trap, so a tick the watchdog kills at the bound prints nothing: the sections that
# tick a run use the wide bound.
TL_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
TL="$(make_repo tick-lands)"; ( cd "$TL" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
TL_P="$(vc_plan "$TL" \
  "| T20 | 4 | build | the build the record rows read | implementor | — | 30 | REQ-1 | lib/y.sh | landed | — | — |" \
  "| T22 | 5 | test | the regression | — | — | 30 | REQ-1 | $TL_D/t22.md | pending | approval:plan | $TL_D/t22.md |" \
  "| T21 | 5 | review | the evidence review · questions: evidence | — | — | 30 | REQ-1 | $TL_D/r21.md | pending | approval:plan | $TL_D/r21.md |" \
  "| T23 | 5 | walk | the walk | — | — | 30 | REQ-1 | $TL_D/walk.md | pending | approval:plan | $TL_D/walk.md |" \
  "| T24 | 5 | verify | a walk naming two records | — | — | 30 | REQ-1 | $TL_D/r24a.md, $TL_D/r24b.md | pending | approval:plan | — |" \
  "| T25 | 4 | build | the work after the regression | implementor | T22 | 30 | REQ-1 | $TL_D/z.md | pending | approval:plan | — |" \
  "| T26 | 5 | review | the review (a\\|b) · questions: structure | — | — | 30 | REQ-1 | $TL_D/none.md | pending | approval:plan | $TL_D/r26.md |" \
  "| T27 | 5 | verify | a check whose record is named walk.md | — | — | 30 | REQ-1 | .bionic/docs/record/wave-02-other/walk.md | pending | approval:plan | .bionic/docs/record/wave-02-other/walk.md |")"
vc_15 "$TL" "$TL_P"; sed "s/^base-sha: abc1234$/base-sha: $(git -C "$TL" rev-parse main)/" "$TL_P" > "$TL_P.t" && mv "$TL_P.t" "$TL_P"
( cd "$TL" && git add -f "$TL_P" && git commit -qm base ) >/dev/null 2>&1; TL_H="$(s57_commit "$TL" lib/y.sh 'the build the record rows read')"; new_roster "$TL"
tl_state() { row_states "$TL_P" "$@"; }
tl_pub() { cat "$(run_log "$TL_P")" 2>/dev/null | /usr/bin/grep -c "^run/v1|ev=published|row=$1|commit=$TL_H|kind=record|by=orchestrator|"; }
tl_plant() { sp_fact "$TL_P" "$1"; }
tl_said() { printf '%s\n' "$OUT" | /usr/bin/grep "NOT-LANDED $1 "; }
for f in r21 t22 walk r24a r24b r26; do tl_pass "$TL/$TL_D/$f.md"; done
mkdir -p "$TL/.bionic/docs/record/wave-02-other"; printf 'what the check read\n' > "$TL/.bionic/docs/record/wave-02-other/walk.md"
TL_ROWS0="$(/usr/bin/grep -E '^(\| T2[1-5] |- T2[1-5]:)' "$TL_P")"
poke "$TL" tick; TL_O0="$OUT"
expect_eq "TL-1 every record stands and nothing is registered: no row lands" "pending pending pending pending|0" \
  "$(tl_state T21 T22 T23 T24)|$(cat "$(run_log "$TL_P")" 2>/dev/null | /usr/bin/grep -c '|ev=published|row=T2[1-6]|')"
expect_eq "TL-2 the evidence review T21 waits on the walk T23 while it is out: the tick tells no registration of it, and tells the structure review T26's at once (TL-3 and TL-4 read the same lines)" \
  "|1" "$(tl_said T21)|$(tl_said T26 | /usr/bin/grep -c 'proof-add review')"
expect_contains "TL-3 the regression row waits on the whole run's proof at the head" "proof-add regression" "$(tl_said T22)"
expect_contains "TL-4 the walk row waits on the walk's proof naming its record" "proof-add walk $TL_RD/walk.md" "$(tl_said T23)"
expect_contains "TL-5 a record row naming two records and no artifact cell names the edit" "edit the artifact cell of T24 in the plan" "$(tl_said T24)"
expect_eq "TL-WK1 a verify row whose record is named walk.md is no walk: it owes no walk proof and lands on its record, one published event" \
  "landed 1|" "$(tl_state T27) $(tl_pub T27)|$(tl_said T27)"
expect_eq "TL-6 T25 waits on T22's landing: not ready" "" "$(cd "$TL" && bash -c '. "$1/fill.sh" >/dev/null 2>&1; fill_ready_set "$2" 99999 0' _ "$(dirname "$S46_LIB")" "$TL_P" 2>/dev/null | /usr/bin/grep -x T25)"
poke "$TL" tick
expect_eq "TL-7 a second tick tells no reason again" "0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'NOT-LANDED T2')"
poke "$TL" tick --watch; TL_W="$OUT"; poke "$TL" tick --watch
expect_eq "TL-7b …while each pass after the session's ticks still names the act" "yes|$TL_W" "$(grep -q 'NOT-LANDED T2' <<< "$TL_W" && echo yes)|$OUT"
tl_plant "$(bash -c '. "$1" && proof_line review "$2" 2026-10-22T12:00:00Z "$3" evidence w-crit pass piece' _ "$S46_LIB" "$TL_H" "$TL_RD/r21.md")"
tl_plant "$(bash -c '. "$1" && proof_line regression "$2" 2026-10-22T12:00:00Z "$3"' _ "$S46_LIB" "$TL_H" "$TL_RD/t22.md")"
roster_row_fixture session="$SID" name=w-tl agent_id=a-w-tl subagent_type=bionic:auditor files="$TL_D/rw.md" \
  | sed 's/$/|questions=evidence/' >> "$(roster_of "$TL")"
printf '# reading\n\nreviewed: %s..%s\nquestion: evidence\nresult: pass\nscope: piece\n\nwhat the reader found\n' \
  "$(git -C "$TL" rev-parse "$TL_H~1")" "$TL_H" > "$TL/$TL_D/rw.md"
tl_rw() { cat "$(run_log "$TL_P")" 2>/dev/null | /usr/bin/grep -c "|ev=proof|kind=review|.*|evidence=$TL_RD/rw.md|"; }
poke "$TL" proof-add review "$TL_RD/rw.md" --question evidence --reader w-tl
expect_eq "TL-WK2 with the walk T23 unproved, proof-add review is refused (exit 1) and no review proof is written" "1|0" "$RC|$(tl_rw)"
expect_contains "TL-WK2b …naming the walk row and the registration it owes" "no proof stands for T23, its walk" "$OUT"
expect_contains "TL-WK2c …and the verb that registers the walk" "proof-add walk $TL_RD/walk.md" "$OUT"
tl_plant "$(bash -c '. "$1" && proof_line walk "$2" 2026-10-22T12:00:00Z "$3"' _ "$S46_LIB" "$TL_H" "$TL_RD/walk.md")"
poke "$TL" proof-add review "$TL_RD/rw.md" --question evidence --reader w-tl
expect_eq "TL-WK3 once a walk proof names the walk's record, the same registration goes through (exit 0), one review proof" "0|1" "$RC|$(tl_rw)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
TL_ROWS1="$(/usr/bin/grep -E '^(\| T2[1-5] |- T2[1-5]:)' "$TL_P")"
poke "$TL" tick
TL_S="$(tl_state T22 T23)"
expect_eq "TL-8 registered, the regression row lands at the next tick: one published event of the record kind at the working head" "landed 1" "${TL_S%% *} $(tl_pub T22)"
expect_eq "TL-PENDING the walk row's proof discharged none of the plan's criteria: no published event, one line naming the row" "pending 0|1" \
  "${TL_S#* } $(tl_pub T23)|$(tl_said T23 | /usr/bin/grep -c 'T23 registers .*, and every criterion of the plan still reads pending')"
printf 'run/v1|ev=proof|ac=AC-1.1|evidence=%s|at=2026-10-22T12:00:01Z\n' "$TL_RD/walk.md" >> "$(plan_fixture_log "$TL_P")"; seal_fixture "$TL_P" "$(plan_fixture_log "$TL_P")"
poke "$TL" tick; TL_O1="$OUT"
expect_eq "TL-PENDING-b the same row after one criterion is discharged lands: one published event" "landed 1" "$(tl_state T23) $(tl_pub T23)"
expect_eq "TL-9 …and no row or step line of theirs is written" "$TL_ROWS1" "$(/usr/bin/grep -E '^(\| T2[1-5] |- T2[1-5]:)' "$TL_P")"
expect_eq "TL-9b …the rows read as they did before any tick" "$TL_ROWS0" "$TL_ROWS1"
expect_eq "TL-10 T22 landed, T25 is ready" "T25" "$(cd "$TL" && bash -c '. "$1/fill.sh" >/dev/null 2>&1; fill_ready_set "$2" 99999 0' _ "$(dirname "$S46_LIB")" "$TL_P" 2>/dev/null | /usr/bin/grep -x T25)"
poke "$TL" tick
expect_contains "TL-5b the structure review row is told its registration; its task cell's escaped bar leaves the artifact cell its own" \
  "proof-add review" "$(OUT="$TL_O0"$'\n'"$TL_O1"$'\n'"$OUT"; tl_said T26)"
expect_eq "TL-11 a landed row is not landed twice" "1 1" "$(tl_pub T22) $(tl_pub T23)"
poke "$TL" tick --watch
expect_eq "TL-11b …and a pass names a landed row no more, the refused still" "yes|" "$(grep -q 'NOT-LANDED T2' <<< "$OUT" && echo yes)|$(grep -o 'NOT-LANDED [^-]*' <<< "$OUT" | grep -o T22)"

POKE_BOUND="$TL_BOUND_WAS"

section "§TEST-ROW-MOVED: the regression row lands on the head its fix rows reached, by the one judge of a proved head"
TL_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
# The regression row lands when `proof_stands` at the working head reads its floor at that head or `covered`: a version
# is proven by a whole run that passed on it, or by prose and the release's documents landed past one. A landing's own
# green counts for nothing. Fixture: a regression proof red at H owing a.test.sh, then a fix row's landing at H' with
# a.test.sh red (tm2), then a whole run passing at H' and a prose commit H'' past it (tm1, tm1m).
# fails-when: the row is refused on a head a whole run proved through prose commits (tm1, tm1m), or lands while the
# floor's red is still open (tm2).
TM="$(make_repo test-row-moved)"; ( cd "$TM" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
TM_RD="record/wave-01-fixture"; TM_D=".bionic/docs/$TM_RD"
TM_P="$(vc_plan "$TM" \
  "| T20 | 4 | build | the build the regression reads | implementor | — | 30 | REQ-1 | lib/y.sh | landed | — | — |" \
  "| T22 | 5 | test | the regression | — | — | 30 | REQ-1 | $TM_D/t22.md | pending | approval:plan | $TM_D/t22.md |")"
vc_15 "$TM" "$TM_P"; sed "s/^base-sha: abc1234$/base-sha: $(git -C "$TM" rev-parse main)/" "$TM_P" > "$TM_P.t" && mv "$TM_P.t" "$TM_P"
( cd "$TM" && git add -f "$TM_P" && git commit -qm base ) >/dev/null 2>&1; new_roster "$TM"
tl_pass "$TM/$TM_D/t22.md"
TM_H="$(s57_commit "$TM" lib/y.sh 'the build the regression reads')"
sp_fact "$TM_P" "$(bash -c '. "$1" && proof_floor_line "$2" 2026-10-22T12:00:00Z "$3" a.test.sh' _ "$S46_LIB" "$TM_H" "$TM_RD/t22.md")"
TM_H2="$(s57_commit "$TM" lib/a.sh 'the fix of a.test.sh')"
tm_add() { cat >> "$(plan_fixture_log "$TM_P")"; seal_fixture "$TM_P" "$(plan_fixture_log "$TM_P")"; }
tm_land() {  # <result> -> a fix row's landing at H' with a.test.sh at <result>
  printf 'run/v1|ev=verdict|row=T30|commit=%s|suite=a.test.sh|result=%s|log=/f|at=2026-10-22T13:0%s:00Z\n' "$TM_H2" "$1" "$2" | tm_add
}
tm_state() { row_states "$TM_P" "$@"; }
tm_pub() { /usr/bin/grep -c "^run/v1|ev=published|row=$1|commit=${TM_H3:-$TM_H2}|kind=record|" "$(run_log "$TM_P")" 2>/dev/null || :; }
tm_hand() { /usr/bin/grep -c '|ev=hand|' "$(run_log "$TM_P")" 2>/dev/null || :; }
tm_land red 1
printf 'run/v1|ev=published|row=T30|commit=%s|kind=land|by=w|at=2026-10-22T13:05:00Z\n' "$TM_H2" | tm_add
poke "$TM" tick
expect_nonempty "TM-0 the tick printed its decision line (the extractor reads real output)" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker-tick/v1|')"
expect_eq "tm2 a.test.sh red at the fix row's landing: the row is refused naming the state red, and nothing is published" \
  "pending|0|1" "$(tm_state T22)|$(tm_pub T22)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "NOT-LANDED T22 .*no whole run's proof stands at the working head ${TM_H2:0:12} (state red)")"
[ "$(tm_pub T22)" = 0 ] || printf '      the tick said: %s\n' "$OUT"
# The fix is proven by a whole run that passed at H', and the working head moves on by a prose commit: no proof stands
# at that head itself.
printf 'Gating: 1 passed, 0 failed\n' | regression_fixture "$TM_P" "$TM/$TM_D/whole-green.log" "$TM_H2" 0 0
poke "$TM" proof-add regression "$TM_RD/whole-green.log"
expect_eq "TM-1 a whole run passing at the fix's head is recorded (exit 0)" "0" "$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
TM_H3="$(s57_commit "$TM" CHANGELOG.md 'the notes of the fix')"
# A copy of the poker and its library whose proven check (units.sh `units_proven`) is the exact-head test alone: a
# regression proof whose head is the working head, as the check read before one judge answered it.
TM_MUT="$TMPROOT/tm-mutant"; mkdir -p "$TM_MUT/hooks" "$TM_MUT/scripts"
TM_LIB="$(cd "$(dirname "$POKER")/../payload/scripts/lib" && pwd -P)"; cp -R "$TM_LIB" "$TM_MUT/scripts/lib"
for tm_sib in "$(dirname "$POKER")"/*; do
  case "$(basename "$tm_sib")" in session-poker.sh|poker) continue ;; esac
  ln -s "$tm_sib" "$TM_MUT/hooks/$(basename "$tm_sib")"
done
cp "$POKER" "$TM_MUT/hooks/session-poker.sh"; cp -R "$(dirname "$POKER")/poker" "$TM_MUT/hooks/poker"
TM_UNITS="$TM_LIB/units.sh"
TM_EXACT='  UNITS_PROVEN_ST="$(proof_lines "$1" | awk -v h="$h" "$(proof_awk)"'"'"'proof_fields($0) && PROOF_KIND == "regression" && PROOF_HEAD == h { print "covered"; exit }'"'"')"; n=0; [ "$UNITS_PROVEN_ST" = covered ]; c=$?' \
  awk 'index($0, "proof_covered \"$1\" \"$2\" \"$h\"; c=$?") { print ENVIRON["TM_EXACT"]; n++; next }
    { print } END { print n + 0 > "/dev/stderr" }' "$TM_UNITS" > "$TM_MUT/scripts/lib/units.sh" 2> "$TMPROOT/tm-mutant.n"
expect_eq "tm1m-0 the mutant replaces the one judge's call with the exact-head test, parses, and differs from units.sh" "1 0 differs" \
  "$(cat "$TMPROOT/tm-mutant.n") $(bash -n "$TM_MUT/scripts/lib/units.sh" >/dev/null 2>&1; echo "$?") $(cmp -s "$TM_MUT/scripts/lib/units.sh" "$TM_UNITS" && echo same || echo differs)"
TM_REAL_POKER="$POKER"; POKER="$TM_MUT/hooks/session-poker.sh"; forget_digest "$TM"; poke "$TM" tick; POKER="$TM_REAL_POKER"
expect_nonempty "tm1m-run the mutant ticks: its decision line printed" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker-tick/v1|')"
expect_eq "tm1m the exact-head test alone refuses the row on a head only prose past the whole run reached: still pending, nothing published" \
  "pending|0" "$(tm_state T22)|$(tm_pub T22)"
forget_digest "$TM"; poke "$TM" tick
expect_eq "tm1 the regression row lands on the head a whole run proved through prose: one published, no ev=hand" "landed|1|0" \
  "$(tm_state T22)|$(tm_pub T22)|$(tm_hand)"
[ "$(tm_pub T22)" = 1 ] || printf '      the tick said: %s\n' "$OUT"
# fails-when: either names a state section, which the write hook refuses.
TW="$(make_repo tick-wb)"; ( cd "$TW" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
TW_P="$(vc_plan "$TW" "| T20 | 4 | build | the build | implementor | — | 30 | REQ-1 | lib/y.sh | landed | — | — |" \
  "| T27 | 4 | doc | the notes | — | — | 30 | REQ-1 | $TL_D/r27.md | pending | approval:plan | $TL_D/r27.md |")"
vc_15 "$TW" "$TW_P"; new_roster "$TW"; printf 'notes\n' > "$TW/$TL_D/r27.md"
sed 's#^working-branch: main$#working-branch: wave/none#' "$TW_P" > "$TW_P.t" && mv "$TW_P.t" "$TW_P"
poke "$TW" tick; TW_SAID="$(printf '%s\n' "$OUT" | /usr/bin/grep 'NOT-LANDED T27 ')"
expect_contains "TL-12 a working branch naming no commit: T27 waits, the line naming working-branch: in the plan's header" "in the plan's header (working-branch: <branch>)" "$TW_SAID"
expect_absent "TL-12b …and no state section" "SDLC State" "$TW_SAID"
/usr/bin/grep -v '^working-branch:' "$TW_P" > "$TW_P.t" && mv "$TW_P.t" "$TW_P"; poke "$TW" current 8 --check
expect_contains "TL-13 the judge at 8 with no working-branch: refused, naming the header as its place" "working-branch: <branch>' to the plan's header" "$RC|$OUT"
expect_absent "TL-13b …and no state section" "SDLC State" "$RC|$OUT"
LV="$(make_repo tick-live)"; ( cd "$LV" && git commit -q --allow-empty -m base && git branch -M main ) >/dev/null 2>&1
LV_BASE="$(git -C "$LV" rev-parse main)"; LV_RD="record/wave-01-fixture"; LV_D="$LV/.bionic/docs/$LV_RD"
LV_P="$(vc_plan "$LV" \
  "| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | lib/a.sh | landed | — | — |" \
  "| T11 | 6 | review | the adversarial review · questions: adversarial | w-T11 | — | 30 | REQ-1 | .bionic/docs/$LV_RD/live-adversarial.md | active | — | .bionic/docs/$LV_RD/live-adversarial.md |" \
  "| T12 | 6 | review | the structure review · questions: structure | w-T12 | — | 30 | REQ-1 | .bionic/docs/$LV_RD/live-structure.md | active | — | .bionic/docs/$LV_RD/live-structure.md |")"
vc_15 "$LV" "$LV_P"; sed "s/^base-sha: abc1234$/base-sha: $LV_BASE/" "$LV_P" > "$LV_P.t" && mv "$LV_P.t" "$LV_P"
( cd "$LV" && git add -f "$LV_P" && git commit -qm base-sha ) >/dev/null 2>&1
LV_H="$(git -C "$LV" rev-parse main)"
for lv_q in evidence adversarial structure; do
  printf 'question: %s\nresult: pass\nscope: piece\nreviewed: %s..%s\nfindings: 0\n' "$lv_q" "${LV_BASE:0:10}" "${LV_H:0:10}" > "$LV_D/live-$lv_q.md"
  LV_PL="$(bash -c '. "$1" && proof_line review "$2" 2026-10-22T12:00:00Z "$3" "$4" w-crit pass piece' _ "$S46_LIB" "$LV_H" "$LV_RD/live-$lv_q.md" "$lv_q")"
  sp_fact "$LV_P" "$LV_PL"
done
new_roster "$LV"
add_row "$LV" name=w-T11 deliverable="$LV_D/live-adversarial.md" duration="1 minute" launched_at="$(iso_ago 600)"
add_row "$LV" name=w-T12 agent_id=a12 deliverable="$LV_D/T12-done.md" duration="1 minute" launched_at="$(iso_ago 600)"
lv_state() { row_states "$LV_P" "$@"; }
lv_pub() { cat "$(run_log "$LV_P")" 2>/dev/null | /usr/bin/grep -c "^run/v1|ev=published|row=$1|.*|kind=record|"; }
poke "$LV" tick
expect_eq "TL-12 a launched live review row whose question the judge reads covered lands at the tick, one published event"   "landed 1" "$(lv_state T11) $(lv_pub T11)"
LV_X="$(s57_commit "$LV" lib/x.sh 'a code change past every reading')"; printf 'done
' > "$LV_D/T12-done.md"
poke "$LV" tick
expect_contains "TL-13 past a code commit its sibling's question is not covered: not landed, the tick says why, naming it"   "structure uncovered" "$(printf '%s
' "$OUT" | /usr/bin/grep '^poker: NOT-LANDED T12 ')"
poke "$LV" tick
expect_eq "TL-14 …said once, and the row stays active and unpublished" "0 active 0"   "$(printf '%s
' "$OUT" | /usr/bin/grep -c 'NOT-LANDED T12') $(lv_state T12) $(lv_pub T12)"
# A ruling its ended writer never read holds the row and opens `ruling:<id>`; one the writer read as a message opens neither.
# fails-when: a ruling read by its message (the writer's turn had ended) holds the row or opens a question, or an unread one
# holds nothing, so the positive rows LV-R1 and LV-R2 and the negative rows LV-R4 to LV-R5 read the same lines.
lv_owed() { ( cd "$LV" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && owed_list' _ "${S46_LIB%/*}" ) 2>/dev/null | cut -f1; }
lv_ruling() { bash -c '. "$1/roster.sh" && ruling_message "$2" "$3" "$4"' _ "${S46_LIB%/*}" "$(roster_of "$LV")" "$1" "$2"; }
LV_R1="$(lv_ruling w-T12 'rename the flag')"
poke "$LV" tick
expect_contains "LV-R1 a ruling its MET writer never read holds the row: NOT-LANDED naming the ruling" \
  "NOT-LANDED T12 — w-T12 ended (MET) with an orchestrator ruling unread ($LV_R1)" "$OUT"
expect_contains "LV-R2 …and opens ruling:<id> for the person" "ruling:$LV_R1" "$(lv_owed)"
bash -c '. "$1/roster.sh" && ruling_stamp "$2" "$3" w-T12 shown=1 shown-by=push' _ "${S46_LIB%/*}" "$(roster_of "$LV")" "$LV_R1"
printf 'turn-end/v1|at=%s|session=%s|name=w-T12|agent_id=ag-w-T12|state=MET\n' "$(iso_ago 0)" "$SID" >> "$(roster_of "$LV")"
LV_R2="$(lv_ruling w-T12 'use the other name')"
poke "$LV" tick
expect_regex "LV-R3 a message to the ended writer is its ruling, read by the message" "^$LV_R2\|w-T12\|[0-9]+\|message" \
  "$(bash -c '. "$1/roster.sh" && ruling_fold "$2" w-T12 | tr "\037" "|" | cut -d"|" -f1,2,6,7' _ "${S46_LIB%/*}" "$(roster_of "$LV")")"
expect_eq "LV-R4 …and holds no row: the tick names no ruling unread" "0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'orchestrator ruling unread')"
expect_eq "LV-R5 …and opens no ruling:<id>, the first one's closed with its reading" "0" "$(lv_owed | /usr/bin/grep -c '^ruling:')"

# fails-when: the tick never offers the integrate row, so it neither lands nor names it.
TI="$(make_repo tick-integrate15)"
( cd "$TI" && git commit -q --allow-empty -m base && git branch -M main && git branch wave/01-fixture ) >/dev/null 2>&1
TI_H="$(git -C "$TI" rev-parse wave/01-fixture)"; TI_RD="record/wave-01-fixture"
TI_P="$(plan_fixture --current 8 "$TI/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" task \
  "| T1 | 4 | build | the build | implementor | — | — | 30 | REQ-1 | lib/a.sh | — | — | landed |" \
  "| T5 | 8 | integrate | merge into main | — | — | — | 10 | REQ-1 | .bionic/docs/$TI_RD/T5-pr.md | — | — | pending |")"
sed -i '' "s/^base-sha: abc1234$/base-sha: $TI_H/" "$TI_P"
printf '# T5: the pull request\n' > "$TI/.bionic/docs/$TI_RD/T5-pr.md"
bash -c '. "$1" || exit 1; p="$2" h="$3" d="$4"
  LOG_AT=2026-10-04T12:00:00Z proof_event "$p" kind=regression "head=$h" "evidence=$d/floor.log" || exit 1
  for q in evidence adversarial structure; do
    LOG_AT=2026-10-04T12:00:00Z proof_event "$p" kind=review "head=$h" "evidence=$d/$q-piece.md" "question=$q" reader=w-read result=pass scope=piece || exit 1
  done' _ "$S46_LIB" "$TI_P" "$TI_H" "$TI_RD"
new_roster "$TI"
TI_PUB() { /usr/bin/grep -c "^run/v1|ev=published|row=T5|commit=$TI_H|kind=record|by=orchestrator|" "$(plan_fixture_log "$TI_P")"; }
expect_eq "TL-15 precondition: the page is at 15, its integrate row pending and unlanded, its four proofs at the head" "15|pending|0|4" \
  "$(sed -n 's/^canonical_sdlc_version: //p' "$TI_P")|$(bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$TI_P" status T5 | sed -n 's/^state=//p')|$(TI_PUB)|$(/usr/bin/grep -c "|ev=proof|kind=[a-z]*|head=$TI_H|" "$(plan_fixture_log "$TI_P")")"
poke "$TI" tick
expect_eq "TL-16 on a page at 15 the tick lands the orchestrator's integrate row whose reviews stand: its LANDED line with its commit, its words, one published event of the record kind" \
  "1|1|1" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c "^poker: LANDED T5 $TI_H$")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "^poker: landed T5 — the orchestrator's integrate row")|$(TI_PUB)"
POKE_BOUND="$TL_BOUND_WAS"

# A writer with a tree lands through `ready`, and the tick names one that has met its record and committed but not
# landed. T31 holds a commit past the head, T32 none, T33 a commit and no record, T34 a commit and a tracked edit left
# uncommitted.
# fails-when: the committed writer is on no line, or its line names no landing command, or it is told at every tick,
# or a writer with no commit, no record or an unfinished edit is named.
UL="$(make_repo tick-unlanded)"; ( cd "$UL" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
UL_RD="record/wave-01-fixture"; UL_D=".bionic/docs/$UL_RD"
UL_P="$(vc_plan "$UL" \
  "| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | lib/a.sh | landed | — | — |" \
  "| T31 | 4 | build | the committed writer | w-T31 | — | 30 | REQ-1 | lib/z31.sh, $UL_D/T31.md | active | — | $UL_D/T31.md |" \
  "| T32 | 4 | build | the writer with no commit | w-T32 | — | 30 | REQ-1 | lib/z32.sh, $UL_D/T32.md | active | — | $UL_D/T32.md |" \
  "| T33 | 4 | build | the writer with no record | w-T33 | — | 30 | REQ-1 | lib/z33.sh, $UL_D/T33.md | active | — | $UL_D/T33.md |" \
  "| T34 | 4 | build | the writer with an edit under way | w-T34 | — | 30 | REQ-1 | lib/z34.sh, $UL_D/T34.md | active | — | $UL_D/T34.md |")"
vc_15 "$UL" "$UL_P"; sed "s/^base-sha: abc1234$/base-sha: $(git -C "$UL" rev-parse main)/" "$UL_P" > "$UL_P.t" && mv "$UL_P.t" "$UL_P"
( cd "$UL" && git add -f "$UL_P" && git commit -qm base ) >/dev/null 2>&1; new_roster "$UL"
UL_LOG="$(run_log "$UL_P")"; UL_RC_DIR="$UL/.bionic/tmp/ul-done"; mkdir -p "$UL_RC_DIR"
for ul_t in T31 T32 T33 T34; do
  git -C "$UL" worktree add -q -b "wt/$ul_t" "$UL/.worktrees/01-$ul_t" main >/dev/null 2>&1
  printf 'run/v1|ev=tree|row=%s|path=.worktrees/01-%s|at=2026-10-04T01:%02d:00Z\n' "$ul_t" "$ul_t" "${ul_t#T}" >> "$UL_LOG"
  mkdir -p "$UL/.worktrees/01-$ul_t/$UL_D"
  [ "$ul_t" = T33 ] || printf 'record of %s\n' "$ul_t" > "$UL/.worktrees/01-$ul_t/$UL_D/$ul_t.md"
  add_row "$UL" name="w-$ul_t" deliverable="$UL/.worktrees/01-$ul_t/$UL_D/$ul_t.md" duration="4 hours" launched_at="$(iso_ago 600)" "$(said "$UL_RC_DIR" "w-$ul_t")"
done
seal_fixture "$UL_P" "$UL_LOG"
ul_said() { printf '%s\n' "$OUT" | /usr/bin/grep "NOT-LANDED $1 "; }
poke "$UL" tick
expect_eq "UL-0 precondition: no tree holds a commit past the head yet, so no writer is named" "0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'NOT-LANDED T3[1-4] ')"
for ul_t in T31 T33 T34; do ( cd "$UL/.worktrees/01-$ul_t" && printf 'code\n' > "lib-$ul_t.sh" && git add . && git commit -qm "code of $ul_t" ) >/dev/null 2>&1; done
( cd "$UL/.worktrees/01-T34" && printf 'more\n' >> "lib-T34.sh" ) >/dev/null 2>&1
poke "$UL" tick
expect_contains "UL-1 a MET writer whose tree holds its record and a commit past the head is named once, the line naming its row and its writer" "NOT-LANDED T31 — w-T31" "$(ul_said T31)"
expect_contains "UL-2 …and giving the landing command: ready, from its tree" "spawn-worktree.sh ready --within" "$(ul_said T31)"
expect_contains "UL-2b …naming the commit that is past the head" "$(git -C "$UL/.worktrees/01-T31" rev-parse --short=12 HEAD)" "$(ul_said T31)"
expect_eq "UL-3 a MET writer whose tree holds no commit past the head is on no line" "0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'NOT-LANDED T32 ')"
expect_eq "UL-4 a committed writer whose tree holds no record is on no line" "0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'NOT-LANDED T33 ')"
expect_eq "UL-5 a committed writer with a tracked edit uncommitted is on no line" "0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'NOT-LANDED T34 ')"
poke "$UL" tick
expect_eq "UL-6 a second tick over the same tree head names it again nowhere" "0" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'NOT-LANDED T31 ')"
( cd "$UL/.worktrees/01-T31" && printf 'again\n' >> "lib-T31.sh" && git add . && git commit -qm "a second commit" ) >/dev/null 2>&1
poke "$UL" tick
expect_contains "UL-7 a new commit is a new tree head: the writer is told again" "NOT-LANDED T31 — w-T31" "$(ul_said T31)"

section "§STACK: the regression's health is the judge's answer, and no verb writes it into the plan"
VT_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RVT="$(make_repo verdicts)"; ( cd "$RVT" && git commit -q --allow-empty -m init )
VT_B="$(git -C "$RVT" rev-parse HEAD)"
PVT="$(s42_plan "$RVT" 5 "  worktree: .worktrees/01-fixture
  base-sha: ${VT_B:0:8}
  branch: wave/01-fixture")"
s42_builds_landed "$PVT"
vt_rigor() { sed "s/^rigor: .*/rigor: $1/" "$PVT" > "$PVT.tmp" && mv "$PVT.tmp" "$PVT"; }
git -C "$RVT" worktree add -q -b wave/01-fixture "$RVT/.worktrees/01-fixture" "$VT_B" >/dev/null 2>&1
VT_WT="$RVT/.worktrees/01-fixture"; VT_DIR="$RVT/.bionic/docs/record/wave-01-fixture"; mkdir -p "$VT_DIR"
VT_A="$(s57_commit "$VT_WT" lib/a.sh A)"
new_roster "$RVT"
vt_rigor single

vt_state() {
  bash -c '. "$1/roots.sh" >/dev/null 2>&1; . "$1/proof.sh" >/dev/null 2>&1 && proof_state "$2" "$3"' \
    _ "${S46_LIB%/*}" "$PVT" "$RVT" | tr '\t' ' '
}
VT_SH0="$(cksum < "$PVT")"
VT_C="$(s57_commit "$VT_WT" lib/b.sh C)"
printf 'Gating: 2 passed, 1 failed\nFailed:\n    - c.test.sh\n' | regression_fixture "$PVT" "$VT_DIR/whole-red.log" "$VT_C" 0 1
poke "$RVT" proof-add regression record/wave-01-fixture/whole-red.log
expect_eq "VT-12 §STACK AC-7.1 a red regression proof (exit 0) is owed, its pass having left c.test.sh red; the plan's bytes are unchanged" \
  "0|owed c.test.sh|$VT_SH0" "$RC|$(vt_state)|$(cksum < "$PVT")"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
VT_E="$(s57_commit "$VT_WT" lib/d.sh E)"
printf 'Gating: 3 passed, 0 failed\n' | regression_fixture "$PVT" "$VT_DIR/whole-na.log" "$VT_E" 0 0
poke "$RVT" proof-add regression record/wave-01-fixture/whole-na.log
expect_eq "VT-15 AC-5.2 the judge covers the head of a pass that left nothing owed" "covered $VT_E" "$(vt_state)"
# A red pass at G owing c.test.sh: the suite is owed.
VT_G="$(s57_commit "$VT_WT" lib/e.sh G)"
printf 'Gating: 2 passed, 1 failed\nFailed:\n    - c.test.sh\n' | regression_fixture "$PVT" "$VT_DIR/whole-red2.log" "$VT_G" 0 1
poke "$RVT" proof-add regression record/wave-01-fixture/whole-red2.log
expect_eq "VT-16 a red proof at G (exit 0): before any landing c.test.sh is owed" "0|owed c.test.sh" "$RC|$(vt_state)"
POKE_BOUND="$VT_BOUND_WAS"

section "§FOLLOWER-ONLY: the tick starts the follower once and names no planned run; regression-run prints the follower's state and starts nothing"
# fails-when: the tick starts no follower at a head past the proof, or a second tick starts a second (DUE-1, DUE-1b);
# the tick names a run due for a row (RR-0); regression-run runs the suite, writes a run line or opens a whole request
# (RR-1), or takes one of the modes a whole run was once started by (RR-2); a task is offered while a whole run is due
# or runs, or none once it has a result (WR-1 to WR-3, WR-8); a busy machine is alerted at the first look, never, or at
# every look, or with no program named (WR-4 to WR-6).
ST_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
st_world starter
expect_eq "DUE-0 precondition: the plan holds a regression proof at H0 (proof-add exit 0)" "0|$ST_H0" "$RC|$(s46_last "$PST" regression)"
st_started() { printf '%s\n' "$OUT" | /usr/bin/grep '^poker: regression-run started ' ; }
st_due() { printf '%s\n' "$OUT" | /usr/bin/grep '^poker: DUE ' ; }
st_objects() { /usr/bin/grep -F "|name=$1|" "$(roster_of "$RST")" 2>/dev/null; }
st_wholes() { local d; d="$(bash -c '. "$1/payload/scripts/lib/gate.sh" && gate_dir' _ "$BIONIC_SCRIPTS_DIR")"; cat "$d"/requests/[0-9]* 2>/dev/null | /usr/bin/grep -cx kind=whole || :; }   # -> the whole requests ever asked
st_rec() { run_log "$PST"; }
st_runs() { /usr/bin/grep -c '|ev=run|' "$(st_rec)" 2>/dev/null || :; }

ST_RUNS0="$(st_runs)"
# The follower (lib/follow.sh) runs the whole suite behind the merges; it is held at its start here, then stopped,
# and its lock is held for the rest of the section, which drives regression-run's own starts.
st_follower() { cat "$ST_DIR/line/follow.log.pid" 2>/dev/null; }
st_following() { bash -c '. "$1/payload/scripts/lib/line.sh" && _line_held_live "$2"' _ "$BIONIC_SCRIPTS_DIR" "$ST_DIR/follow.lock"; }
rm -f "$ST_CTL/ran"; : > "$ST_CTL/hold"
forget_digest "$RST"; poke "$RST" tick
expect_nonempty "DUE-1-pre the tick printed its decision line (the extractor reads real output)" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker-tick/v1|')"
expect_true "DUE-1 AC-2.1 a head past the proof, nothing ready, no writer: the tick starts the follower, which runs the head's whole suite" \
  st_until 30 test -e "$ST_CTL/ran"
ST_FW="$(st_follower)"
forget_digest "$RST"; poke "$RST" tick
expect_eq "DUE-1b AC-2.1 …and a second tick starts none: the one follower lives under its one whole request, and no start line, no object, no run line" \
  "$ST_FW|yes|||1|$ST_RUNS0" \
  "$(st_follower)|$(st_following && echo yes)|$(st_started)|$(st_objects "regression@${ST_H1:0:8}")|$(st_wholes)|$(st_runs)"
st_nofill() { printf '%s\n' "$OUT" | sed -n 's/^poker: no FILL — //p'; }
st_fill() { printf '%s\n' "$OUT" | sed -n 's/^poker: FILL \(T.*\)/\1/p'; }
st_busy() { printf '%s\n' "$OUT" | /usr/bin/grep '^poker: BUSY '; }
st_tick() { forget_digest "$RST"; poke "$RST" tick; }
ST_NOW="$(( $(stat -c %Y "$ST_DIR/follow.lock/head" 2>/dev/null || stat -f %m "$ST_DIR/follow.lock/head") + 10800 ))"
export BIONIC_NOW_EPOCH="$ST_NOW"; st_tick
expect_eq "WR-1 AC-33.8 while the run runs the tick offers no task and says the machine is its, and its age on a pinned clock" \
  "a whole run has the machine: the follower runs at ${ST_H1:0:8} (for 3h 0m); no new task starts until it has a result|" "$(st_nofill)|$(st_fill)"
expect_contains "WR-1a …the decision is not the person's: the run is work in motion" "decision=QUIET" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker-tick/v1|')"
printf 'timed\n' > "$ST_DIR/follow.lock/kind"; poke "$RST" regression-run
expect_contains "WR-1b AC-33.8 regression-run says the same of a timed run" "a whole run has the machine: the follower runs at ${ST_H1:0:8} (for 3h 0m)" "$OUT"
unset BIONIC_NOW_EPOCH; rm -f "$ST_CTL/hold"; st_until 30 eval '! st_following'
expect_eq "WR-2-pre the run's result is written" "1" "$(/usr/bin/grep -c "|ev=follow|head=$ST_H1|result=green|" "$(st_rec)")"
awk 'NR == 2 { print "regression: 2" } { print } /^\| T5 \| 5 \| verify/ { print "| T9 | 4 | build | the work past the batch | — | 30 | REQ-1 | lib/z.sh, record/wave-01-fixture/T9.md | — |" }' "$PST" > "$PST.tmp" && mv "$PST.tmp" "$PST"
plan_fixture_reuse "$PST" T9; watch_rested "$RST" "$SID"
seal_fixture "$PST" "$(st_rec)"
s57_commit "$ST_WT" lib/a.sh N1 >/dev/null; st_tick
expect_eq "WR-2 AC-33.6 one version past the result, the batch two: the task is offered" "T9" "$(st_fill)"
ST_N2="$(s57_commit "$ST_WT" lib/a.sh N2)"; add_row "$RST" name=res-1 agent_id=ares1 subagent_type=researcher; rm -f "$ST_CTL/ran"; st_tick
# Counted by the task's own whole names: a path may hold "T9" by chance, as the brief planted for another task does.
mkdir -p "$ST_DIR/briefs"; : > "$ST_DIR/briefs/T90.md"
st_start() {  # -> rc, refusal, what it made
  poke "$RST" start T9 --role bionic:implementor
  echo "$RC $(printf '%s\n' "$OUT" | sed -n 's/.*REFUSED — \([^:]*\).*/\1/p') $( { git -C "$RST" worktree list --porcelain | /usr/bin/grep '^worktree .*/99-01-T9$'; ls "$ST_DIR/briefs/T9.md"; /usr/bin/grep '|ev=born|row=T9|' "$(st_rec)"; } 2>/dev/null | /usr/bin/grep -c .)"
}
expect_eq "WR-3 AC-33.6 AC-33.8 two: no task is offered, the tick says a run is due and names the agent open, and starts none; start refuses" \
  "a whole run is due: 2 merges stand unproven; it starts once these agents have ended: res-1; no new task starts until it has a result||no|1 a whole run is due 0" \
  "$(st_nofill)|$(st_fill)|$(st_following && echo yes || echo no)|$(st_start)"
new_roster "$RST"; ST_BIN="$TMPROOT/st-bin"; mkdir -p "$ST_BIN"
printf '#!/bin/bash\ncase "$*" in *pcpu=*comm=*) printf " 410.0 /Applications/Big Render.app/bigrender\\n 90.5 /usr/bin/indexer\\n 0.0 idle\\n" ;; *) exec /bin/ps "$@" ;; esac\n' > "$ST_BIN/ps"; chmod +x "$ST_BIN/ps"
ST_PATH="$PATH"; PATH="$ST_BIN:$PATH"; export BIONIC_PROBE_BUSY_CORES=5.0; st_tick
expect_eq "WR-4 AC-33.8 no agent open, one look finds the machine busy: no run starts and no alert is raised" "|no" "$(st_busy)|$(st_following && echo yes || echo no)"
st_tick
expect_eq "WR-5 AC-33.8 a second look in a row: one alert, naming the version, what is used and left, and the programs using the most" \
  "poker: BUSY ${ST_N2:0:8} — the whole run waits for a quiet machine: 5.0 cores are in use where 2.6 are left beside it; the most: bigrender 4.1, indexer 0.9" "$(st_busy)"
poke "$RST" tick
expect_eq "WR-6 …the next look over the same busy machine raises none" "|yes" "$(st_busy)|$(printf '%s\n' "$OUT" | /usr/bin/grep -q 'unchanged since' && echo yes)"
PATH="$ST_PATH"; export BIONIC_PROBE_BUSY_CORES=1.0; : > "$ST_CTL/hold"; st_tick
expect_true "WR-7 AC-33.7 the machine quiet, the next tick starts the run" st_until 30 test -e "$ST_CTL/ran"
rm -f "$ST_CTL/hold"; st_until 30 eval '! st_following'; st_tick
expect_eq "WR-8 AC-33.6 its result written, the task is offered again, and starts" "T9 0  3" "$(st_fill) $(st_start)"
ST_FW="$(st_follower)"
[ -z "$ST_FW" ] || kill -TERM -"$ST_FW" 2>/dev/null
st_until 20 eval '! st_following'; rm -f "$ST_CTL/hold" "$ST_CTL/ran"
bash -c '. "$1/payload/scripts/lib/line.sh" && _line_me && _line_take "$2" follow && exec sleep 900' _ "$BIONIC_SCRIPTS_DIR" "$ST_DIR/follow.lock" >/dev/null 2>&1 &
ST_FW_HOLD=$!
expect_true "DUE-1c-pre the follower's lock is held for the cases that drive regression-run" st_until 20 st_following

rr_ran() { [ -e "$ST_CTL/ran" ] && echo yes || echo no; }
awk '{ print } /^\| T5 \| 5 \| verify/ { print "| T11 | 4 | test | the whole run after T1 and T2 · point | T1, T2 | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/T11.md | — |" }' \
  "$PST" > "$PST.tmp" && mv "$PST.tmp" "$PST"
forget_digest "$RST"; poke "$RST" tick
expect_nonempty "RR-0-pre the tick printed its decision line over a plan holding a ' · point' row" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker-tick/v1|')"
expect_eq "RR-0 AC-4.4 …and names no planned run due" "" "$(st_due)"
rm -f "$ST_CTL/ran"; ST_RUNS1="$(st_runs)"; ST_WH1="$(st_wholes)"
poke "$RST" regression-run
ST_SAID="$(bash -c '. "$1/payload/scripts/lib/follow.sh" && follow_said "$2" "$3"' _ "$BIONIC_SCRIPTS_DIR" "$PST" "$RST" 2>/dev/null)"
expect_nonempty "RR-1-pre the follower's line reads at this plan" "$ST_SAID"
expect_eq "RR-1 AC-4.4 regression-run prints the follower's state (exit 0) and starts nothing: no run of the runner, no run line, no whole request" \
  "0|poker: regression-run — $ST_SAID|no|$ST_RUNS1|$ST_WH1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: regression-run — ')|$(rr_ran)|$(st_runs)|$(st_wholes)"
for m in "--for T11" "--unplanned why" "--repeat --why w" "--starter person" "--detach"; do
  poke "$RST" regression-run $m
  expect_eq "RR-2 AC-4.4 regression-run $m is a usage error (exit 2) and runs nothing" "2|no|$ST_RUNS1" "$RC|$(rr_ran)|$(st_runs)"
done
kill "$ST_FW_HOLD" 2>/dev/null; wait "$ST_FW_HOLD" 2>/dev/null
POKE_BOUND="$ST_BOUND_WAS"

section "§QUEUED-RUNNING: the follower's line says queued, then running (AC-28.3)"
# fails-when: one sentence serves both, or another's admitted run reads as the follower's.
qr() { unset BIONIC_GATE_ADMIT; exec bash -c '. "$1/payload/scripts/lib/$2.sh" && eval "$3"' _ "$BIONIC_SCRIPTS_DIR" "$@" 2>/dev/null; }  # piped or &
qs() { qr follow "follow_said '$PST' '$RST'" | sed 's/.* · //; s/ at .*//'; }
QQ='a whole run waits in the queue: the follower is queued' QG='a whole run has the machine: the follower runs'
s57_commit "$ST_WT" lib/a.sh Q >/dev/null; rm -f "$ST_CTL/ran"; : > "$ST_CTL/hold"; QW="$(st_wholes)"
qr gate "gate_ask whole x > '$ST_CTL/x' && exec sleep 900" & QO=$!; st_until 30 test -s "$ST_CTL/x"
BIONIC_GATE_POLL=0.2 qr follow "follow_run '$PST'" >/dev/null & QF=$!
expect_true "QR-0 it waits behind another's run" st_until 30 eval '[ "$(st_wholes)" = $((QW + 2)) ]'
touch "$SP_GATE_DIR/requests/$(cat "$ST_CTL/x")"  # as new as the follower's lock
expect_eq "QR-1 held in the queue" "no|$QQ" "$(rr_ran)|$(qs)"
kill "$QO"; st_until 30 test -e "$ST_CTL/ran"
expect_eq "QR-2 let in" "yes|$QG" "$(rr_ran)|$(qs)"
rm -f "$ST_CTL/hold"; wait "$QF"
qr line "_line_me && _line_take '$ST_DIR/follow.lock' follow && exec sleep 900" & QH=$!; st_until 20 st_following
expect_eq "QR-3 no version named: queued" "$QQ" "$(qs)"
echo Q > "$ST_DIR/follow.lock/head"; echo timed > "$ST_DIR/follow.lock/kind"
expect_eq "QR-4 a timed run asks no queue" "$QG" "$(qs)"
kill "$QH"; rm -rf "$ST_DIR/follow.lock"

section "§WALK: a walk's record discharges each criterion it confirms by one proof naming it, the plan unwritten"
WK_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
wk_world walk
printf '| REQ-1 | fixture | AC-1.%s | hermetic | `tests/%s.test.sh` | %s is wrong |\n' 2 b b 3 c c >> "$PWK"
printf '| REQ-1 | fixture | %s | hermetic | `tests/%s.test.sh` | %s is wrong |\n' 'card prints whole' d d 'scorecard reads judge' e e >> "$PWK"
sed -e 's/^rigor: .*/rigor: single/' -e 's/^walk: .*/walk: required/' "$PWK" > "$PWK.tmp" && mv "$PWK.tmp" "$PWK"
( cd "$RWK" && git add -f "$PWK" && git commit -qm wb \
  && git worktree add -q -b wave/01-fixture "$RWK/.worktrees/01-fixture" "$WK_B" ) >/dev/null 2>&1
WK_WT="$RWK/.worktrees/01-fixture"; WK_DIR="$RWK/.bionic/docs/record/wave-01-fixture"; WK_LOG="$(run_log "$PWK")"; mkdir -p "$WK_DIR"
WK_A="$(s57_commit "$WK_WT" lib/a.sh A)"
WK_C="$(s57_commit "$WK_WT" lib/c.sh C)"
wk_cell() {  # <criterion>... -> each one's cells, a bar between, from one read of the plan
  local ids; ids="$(printf '%s\037' "$@")"
  bash -c '. "$1/reader.sh" && reader_cells "$2"' _ "${S46_LIB%/*}" "$PWK" 2>/dev/null | awk -F'\037' -v ids="${ids%?}" \
    'BEGIN { n = split(ids, w, "\037") } { s[$1] = $2 " " $3 " " $5 } END { for (i = 1; i <= n; i++) printf "%s%s", (i > 1 ? "|" : ""), s[w[i]] }'
}
wk_recfile() { run_log "$PWK"; }
wk_ev() { cat "$(wk_recfile)" 2>/dev/null | /usr/bin/grep -F "|ev=$1|" | log_untag; }   # <ev> -> its lines in the record, the run's log
wk_rec() {
  local f="$WK_DIR/$1.md" v="$2" h="$3" r; shift 3
  { printf '# walk\n\nwalker: wk-walker\n'; [ "$h" = - ] || printf '%s\n' "$h"
    printf '\n## 1. The cards\n\nIt printed whole with rc 0.\n\n## Verdicts\n\n'
    if [ "$#" -gt 0 ]; then printf '| AC | verdict | why |\n|---|---|---|\n'; for r in "$@"; do printf '%s\n' "$r"; done; fi
    [ "$v" = - ] || printf '\n%s\n' "$v"
    printf '\nwhat the walk found\n'; } > "$f"
}
wk_add() { poke "$RWK" proof-add walk "record/wave-01-fixture/$1.md"; }
WK_ROWS=('| AC-1.1 | CONFIRMED | the card printed whole |' '| AC-1.2 | CONFIRMED | the continuation read the judge |'
  '| AC-1.3 | REFUTED | the scorecard read the ledger |')

( cd "$RWK" && git add -f "$PWK" && git commit -qm settled ) >/dev/null 2>&1
expect_eq "WK-0 precondition: the three criteria read pending" "pending  |pending  |pending  " "$(wk_cell AC-1.1 AC-1.2 AC-1.3)"
# The window opens at a planted instant and every line the walk's verbs write is stamped (LOG_AT) ten seconds past it, so
# the walk's lines fall inside the window with no second to wait out and the setup's, stamped by the clock, fall before it.
wk_iso() { date -u -r "$1" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$1" +%Y-%m-%dT%H:%M:%SZ; }
WK_SINCE="$(wk_iso "$(( $(date +%s) + 3600 ))")"; WK_AT="$(wk_iso "$(( $(date +%s) + 3610 ))")"
export LOG_AT="$WK_AT"

wk_rec walk-notable 'verdict: CONFIRMED — the cards read the judge' -
s42_snap "$RWK" "$PWK"; wk_add walk-notable
s42_unchanged "WK-1 §WALK AC-8.1 a walk record with no AC | verdict table (prose sections only, wave 45's shape)" 1 "$PWK"
expect_contains "WK-1b …refused naming the shape it needs" "the columns AC and verdict" "$OUT"
wk_rec walk-noverdict - - "${WK_ROWS[@]}"
wk_add walk-noverdict
s42_unchanged "WK-2 AC-8.1 a walk record with the table and no verdict: line" 1 "$PWK"
expect_contains "WK-2b …refused naming the verdict: line" "verdict:" "$OUT"

wk_rec walk 'verdict: REFUTED — AC-1.3 is refuted' - "${WK_ROWS[@]}"
WK_SUM="$(cksum < "$PWK")"; wk_add walk
expect_eq "WK-3 §WALK AC-8.1 AC-8.2 the record with the table and one verdict: line registers (exit 0), the plan byte for byte as it was" "0|$WK_SUM" "$RC|$(cksum < "$PWK")"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_eq "WK-4 AC-8.2 each CONFIRMED criterion reads discharged by a proof naming the walk record; the REFUTED one stays pending" \
  "discharged proof record/wave-01-fixture/walk.md|discharged proof record/wave-01-fixture/walk.md|pending  " \
  "$(wk_cell AC-1.1 AC-1.2 AC-1.3)"
expect_eq "WK-8 AC-8.2 one walk proof at the working head, naming the record" "1" \
  "$(s46_proved "$PWK" | /usr/bin/grep -c "^proved: kind=walk head=$WK_C at=[0-9TZ:-]* evidence=record/wave-01-fixture/walk.md$")"
expect_eq "WK-9 AC-8.2 the run's log gains one ev=walk line, naming the record and the two criteria it discharged" "1" \
  "$(wk_ev walk | /usr/bin/grep -c '|record=record/wave-01-fixture/walk.md|discharged=2|at=')"
expect_eq "WK-9a the planted stamp reaches the walk's line: it carries the instant LOG_AT names" "1" \
  "$(wk_ev walk | /usr/bin/grep -c "|at=$WK_AT\$")"
poke "$RWK" landing-report --hand-holds --since "$WK_SINCE"
expect_contains "WK-10 AC-8.2 the hand-holds fold over the walk's window reads no hand-hold: registering the walk is the machine's act" "hand-holds: total=0 " "$OUT"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"

wk_rec walk-again 'verdict: CONFIRMED — every card read the judge' "head: $WK_A" \
  '| AC-1.2 | CONFIRMED | again |' '| AC-1.3 | CONFIRMED | refixed |'
WK_LOG0="$(wc -l < "$WK_LOG" | tr -d ' ')"; wk_add walk-again
expect_eq "WK-11 a record that leaves out AC-1.1, which the standing walk confirms, is refused (exit 1), nothing appended" \
  "1|$WK_LOG0|discharged proof record/wave-01-fixture/walk.md" "$RC|$(wc -l < "$WK_LOG" | tr -d ' ')|$(wk_cell AC-1.1)"
expect_contains "WK-11b …naming the row left out and the fix" "leaves out AC-1.1, which the standing walk confirms" "$OUT"
wk_rec walk-again 'verdict: CONFIRMED — every card read the judge' "head: $WK_A" \
  '| AC-1.1 | CONFIRMED | again |' '| AC-1.2 | CONFIRMED | again |' '| AC-1.3 | CONFIRMED | refixed |'
wk_add walk-again
expect_eq "WK-11c the whole record registers at its head: line's head (exit 0), and every criterion's proof names it" \
  "0|1|discharged proof record/wave-01-fixture/walk-again.md|discharged proof record/wave-01-fixture/walk-again.md|discharged proof record/wave-01-fixture/walk-again.md" \
  "$RC|$(s46_proved "$PWK" | /usr/bin/grep -c "^proved: kind=walk head=$WK_A .* evidence=record/wave-01-fixture/walk-again.md$")|$(wk_cell AC-1.1 AC-1.2 AC-1.3)"
wk_rec walk-nohead 'verdict: CONFIRMED — fine' "head: 0123456789012345678901234567890123456789" '| AC-1.2 | CONFIRMED | — |'
s42_snap "$RWK" "$PWK"; wk_add walk-nohead
s42_unchanged "WK-12 a head: line naming no commit of the working branch" 1 "$PWK"
expect_contains "WK-12b …named in the refusal" "head: 0123456789012345678901234567890123456789" "$OUT"

wk_rec walk-words 'verdict: CONFIRMED — shown' - '| AC-1.1 | shown | the card printed whole |'
WK_SUM2="$(cksum < "$PWK")"; wk_add walk-words
expect_eq "WK-WORDS the verdict shown is refused (exit 1), the plan as it was" "1|$WK_SUM2" "$RC|$(cksum < "$PWK")"
expect_contains "WK-WORDS-a …naming the row and the word" "AC-1.1 the verdict shown, which is no verdict word" "$OUT"
expect_contains "WK-WORDS-a2 …and the four words" "CONFIRMED, REFUTED, UNVERIFIABLE or WAIVED" "$OUT"
wk_rec walk-case 'verdict: confirmed — all three' - '| AC-1.1 | confirmed | again |' '| AC-1.2 | Confirmed | again |' '| AC-1.3 | waived | set aside |'
wk_add walk-case
expect_eq "WK-WORDS-b lower case registers (exit 0) as CONFIRMED: two criteria read discharged by it" \
  "0|discharged proof record/wave-01-fixture/walk-case.md|discharged proof record/wave-01-fixture/walk-case.md" "$RC|$(wk_cell AC-1.1 AC-1.2)"
WK_PROVED="$(s46_proved "$PWK")"
expect_eq "WK-WORDS-c the refused record left no proof, the registered one left one" "0|1" \
  "$(printf '%s\n' "$WK_PROVED" | /usr/bin/grep -c 'evidence=record/wave-01-fixture/walk-words.md$')|$(printf '%s\n' "$WK_PROVED" | /usr/bin/grep -c 'kind=walk .* evidence=record/wave-01-fixture/walk-case.md$')"
unset LOG_AT

# fails-when: a confirmed criterion whose name holds spaces reads pending after its walk, a proof names one word of it
# (WS-1, WS-2), the ev=walk line counts its words (WS-3), the verb's line names them apart (WS-4), or a standing proof
# of an id the plan names no criterion of refuses the whole record (WS-6b).
ws_proofs() { /usr/bin/grep -c "^run/v1|ev=proof|ac=$1|" "$WK_LOG" 2>/dev/null | tr -d ' '; }   # <id> -> proofs naming exactly it
wk_rec walk-spaces 'verdict: REFUTED — the scorecard is refuted' "head: $WK_A" \
  '| AC-1.1 | CONFIRMED | whole |' '| AC-1.2 | CONFIRMED | whole |' '| AC-1.3 | CONFIRMED | whole |' \
  '| card prints whole | CONFIRMED | whole |' '| scorecard reads judge | REFUTED | the ledger |'
wk_add walk-spaces
expect_eq "WS-1 a record naming a criterion whose id holds a space registers (exit 0): it reads discharged by the record, the refuted one pending" \
  "0|discharged proof record/wave-01-fixture/walk-spaces.md|pending  " "$RC|$(wk_cell 'card prints whole' 'scorecard reads judge')"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_eq "WS-2 one proof names the criterion whole, and none names a word of it" "1|0|0|0" \
  "$(ws_proofs 'card prints whole')|$(ws_proofs card)|$(ws_proofs prints)|$(ws_proofs whole)"
expect_eq "WS-3 the ev=walk line counts four criteria discharged, not their words" "1" \
  "$(wk_ev walk | /usr/bin/grep -c '|record=record/wave-01-fixture/walk-spaces.md|discharged=4|at=')"
expect_contains "WS-4 the verb's line names each criterion whole" \
  "the walk discharged AC-1.1; AC-1.2; AC-1.3; card prints whole (4); refuted: scorecard reads judge; left as they stood: none;" "$OUT"
bash -c '. "$1" && proof_event "$2" ac=card evidence=record/wave-01-fixture/walk-spaces.md' _ "$S46_LIB" "$PWK"
wk_rec walk-spaces2 'verdict: CONFIRMED — every card read the judge' "head: $WK_A" \
  '| AC-1.1 | CONFIRMED | again |' '| AC-1.2 | CONFIRMED | again |' '| AC-1.3 | CONFIRMED | again |' \
  '| card prints whole | CONFIRMED | again |' '| scorecard reads judge | CONFIRMED | refixed |'
wk_add walk-spaces2
expect_eq "WS-6b a standing proof naming card, which the plan names no criterion of, refuses nothing: the whole record registers (exit 0), every criterion's proof names it" \
  "0|discharged proof record/wave-01-fixture/walk-spaces2.md|discharged proof record/wave-01-fixture/walk-spaces2.md|discharged proof record/wave-01-fixture/walk-spaces2.md" \
  "$RC|$(wk_cell AC-1.1 'card prints whole' 'scorecard reads judge')"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"

section "§WALK-REFUTED: a walk registered again with a criterion marked REFUTED takes that criterion's discharge back"
# fails-when: a refuted row stays among those left as they stood, so its criterion stays discharged by the walk's first proof
# (WR-1, WR-2); an UNVERIFIABLE row takes a discharge back too; or a row the record confirms again stays refuted (WR-3).
wr_walk() {  # <second row's verdict> <third's> -> walk-turn.md registered with them, its exit and the three cells
  wk_rec walk-turn 'verdict: CONFIRMED — read again' "head: $WK_A" '| AC-1.1 | CONFIRMED | whole |' "| AC-1.2 | $1 | read |" \
    "| AC-1.3 | $2 | read |" '| card prints whole | CONFIRMED | whole |' '| scorecard reads judge | CONFIRMED | whole |'
  wk_add walk-turn; WR_GOT="$RC|$(wk_cell AC-1.1 AC-1.2 AC-1.3)"
}
WR_BY="discharged proof record/wave-01-fixture/walk-turn.md"
wr_walk CONFIRMED CONFIRMED
expect_eq "WR-0 precondition: every row confirmed, the record registers (exit 0) and discharges each criterion" "0|$WR_BY|$WR_BY|$WR_BY" "$WR_GOT"
wr_walk REFUTED UNVERIFIABLE
expect_eq "WR-1 AC-6.2 the record again, one row REFUTED and one UNVERIFIABLE: the refuted criterion reads not discharged, the others as they were" \
  "0|$WR_BY|pending  |$WR_BY" "$WR_GOT"
expect_contains "WR-2 …and the verb's line names it apart from the one left as it stood" "; refuted: AC-1.2; left as they stood: AC-1.3;" "$OUT"
wr_walk CONFIRMED CONFIRMED
expect_eq "WR-3 …and confirmed again by the record, it is discharged again" "0|$WR_BY|$WR_BY|$WR_BY" "$WR_GOT"

section "§TWO-TABLES: a record with two verdict tables is read by the newest (AC-2.2)"
# fails-when: the parser stops at the first table, so a record read again keeps its first verdicts and its first head.
tt_rows() { printf '| %s | %s | read |\n' AC-1.1 "$1" AC-1.2 "$2" AC-1.3 "$3" 'card prints whole' CONFIRMED 'scorecard reads judge' CONFIRMED; }
wk_rec walk-two 'verdict: REFUTED — AC-1.2' "head: $WK_A" "$(tt_rows CONFIRMED REFUTED CONFIRMED)"
printf '\n# read again\n\nhead: %s\n\n| AC | verdict | why |\n|---|---|---|\n%s\n\nverdict: CONFIRMED — all\n' "$WK_C" "$(tt_rows CONFIRMED confirmed CONFIRMED)" >> "$WK_DIR/walk-two.md"
wk_add walk-two
expect_eq "TT-1 AC-2.2 a walk's record read twice registers (exit 0) at its second head, the criterion its first table refutes discharged by it" \
  "0|1|discharged proof record/wave-01-fixture/walk-two.md" \
  "$RC|$(s46_proved "$PWK" | /usr/bin/grep -c "^proved: kind=walk head=$WK_C .* evidence=record/wave-01-fixture/walk-two.md$")|$(wk_cell AC-1.2)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
{ printf 'reviewed: %s..%s\nquestion: evidence\nresult: pass\nscope: piece\n\n| AC | verdict | why |\n|---|---|---|\n%s\n' "${WK_B:0:10}" "${WK_C:0:10}" "$(tt_rows REFUTED CONFIRMED CONFIRMED)"
  printf '\n| AC | verdict | why |\n|---|---|---|\n%s\n\nwhat the reader found\n' "$(tt_rows CONFIRMED UNVERIFIABLE CONFIRMED)"; } > "$WK_DIR/ev-two.md"
printf '%s|questions=evidence\n' "$(roster_row_fixture session="$SID" name=w-two agent_id=a-w-two subagent_type=bionic:auditor files=.bionic/docs/record/wave-01-fixture/ev-two.md)" >> "$(roster_of "$RWK")"
poke "$RWK" proof-add review record/wave-01-fixture/ev-two.md --question evidence --reader w-two
expect_eq "TT-2 AC-2.2 …and a review's registers its second table's verdicts, none of the first" "0|AC-1.1=CONFIRMED AC-1.2=UNVERIFIABLE AC-1.3=CONFIRMED" \
  "$RC|$(wk_ev proof | sed -n 's/.*|kind=verdict|ac=\(AC-[^|]*\)|verdict=\([^|]*\)|.*ev-two.md.*/\1=\2/p' | paste -sd' ' -)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
wk_rec walk-twice 'verdict: CONFIRMED — all' - "$(tt_rows CONFIRMED CONFIRMED CONFIRMED)"; echo 'verdict: REFUTED — or not' >> "$WK_DIR/walk-twice.md"
wk_add walk-twice; expect_eq "TT-3 one table with two verdict: lines is refused still" "1|1" "$RC|$(/usr/bin/grep -c 'gives 2 verdict: lines' <<< "$OUT")"

section "§CAUSE-REFUTES: a criterion a cause of any review says is not met stays refuted until the cause's fix is read, or the person rules it"
# fails-when: only the evidence review's rows refute; a landed fix nobody read ends it; a review of another question does; the
# lead's waive does; or the person's call on the cause does not.
CU_REL=record/wave-01-fixture/st-cu.md; CU_BY="discharged proof record/wave-01-fixture/walk-two.md"
printf '%s|questions=adversarial\n' "$(roster_row_fixture session="$SID" name=w-cu agent_id=a-w-cu subagent_type=bionic:critic files=.bionic/docs/$CU_REL,.bionic/docs/record/wave-01-fixture/st-cu2.md)" >> "$(roster_of "$RWK")"
cu_read() { poke "$RWK" proof-add review "record/wave-01-fixture/$1.md" --question adversarial --reader w-cu; [ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"; }
{ fr_causes "$WK_B" "$WK_C" adversarial fail whole 'S2 on no lib/c.sh:1'; echo 'refutes: 1 AC-1.1'; } > "$WK_DIR/st-cu.md"
expect_eq "CU-0 precondition: the criterion reads met" "$CU_BY" "$(wk_cell AC-1.1)"
cu_read st-cu
expect_eq "CU-1 an adversarial review whose cause refutes it registers (exit 0), its proof naming the criterion, which reads refuted; the others stand" \
  "0|1|refuted  record/wave-01-fixture/walk-two.md|$CU_BY" "$RC|$(wk_ev proof | /usr/bin/grep -c '|kind=review|.*st-cu.md|.*|refutes=AC-1.1|')|$(wk_cell AC-1.1 AC-1.3)"
poke "$RWK" waive AC-1.1 --why 'close enough'
expect_eq "CU-2 the lead's waive is refused, naming the review and the person's call" "1|1" \
  "$RC|$(/usr/bin/grep -c "AC-1.1 stands refuted by $CU_REL\. .*finding-move $CU_REL#<n> defer --why '<why>' --starter person" <<< "$OUT")"
cp "$WK_LOG" "$TMPROOT/cu.log"
poke "$RWK" finding-move "$CU_REL#1" defer --why 'it ships as a known limit' --starter person
expect_eq "CU-3 the person's call to ship the cause rules it: waived" "0|discharged waiver " "$RC|$(wk_cell AC-1.1)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
cp "$TMPROOT/cu.log" "$WK_LOG"
awk -v r="$(fr_row T9 lib/c.sh)" '/^\| T1 \|/ && !d { print; print r; d = 1; next } { print }' "$PWK" > "$PWK.t" && mv "$PWK.t" "$PWK"
CU_F="$(s57_commit "$WK_WT" lib/c.sh 'the fix')"
{ fr_born T9 "$CU_REL#1" 2026-11-02T00:01:00Z; fr_landed T9 "$CU_F" 20; } >> "$WK_LOG"; seal_fixture "$PWK" "$WK_LOG"
expect_eq "CU-4 its fix landed and no review has read it: refuted still" "fixed|refuted  record/wave-01-fixture/walk-two.md" \
  "$(bash -c '. "$1/proof.sh" && proof_findings_standing "$2"' _ "${S46_LIB%/*}" "$PWK" | awk -v i="$CU_REL#1" '$1 == i { print $4 }')|$(wk_cell AC-1.1)"
fr_record "$WK_C" "$CU_F" adversarial pass piece > "$WK_DIR/st-cu2.md"; cu_read st-cu2
expect_eq "CU-5 a later review of the same question over the fix ends it" "0|$CU_BY" "$RC|$(wk_cell AC-1.1)"

POKE_BOUND="$WK_BOUND_WAS"

section "§HAND-HOLDS: the report of a run with no delivery says the run's log holds none yet (AC-27.1)"
WK_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
wk_world hand-holds
poke "$RWK" landing-report --hand-holds
expect_contains "HH-1 AC-27.1 the run has no delivery: the report's window line says the run's log holds none yet" \
  "until now: the run's log holds no delivery yet" "$OUT"
expect_eq "HH-2 …on the window line, after the start it read, and nowhere says the plan names a delivered time" "1|0" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^hand-holds window: since .* · until now: the run.s log holds no delivery yet$')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'the plan names no delivered')"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
# fails-when: the window starts at the newest build landing again, so a landing after the acts drops them (HH-3)
hh_total() { printf '%s\n' "$OUT" | sed -n 's/^hand-holds: total=\([0-9]*\) .*/\1/p'; }
HH_N0="$(hh_total)"
HH_LOG="$(run_log "$PWK")"
printf 'run/v1|ev=hand|what=stop-run|row=T2|at=2026-10-05T10:10:00Z\nrun/v1|ev=hand|what=stop-run|row=T2|at=2026-10-05T10:20:00Z\n' >> "$HH_LOG"
seal_fixture "$PWK" "$HH_LOG"; poke "$RWK" landing-report --hand-holds; HH_N1="$(hh_total)"
printf 'run/v1|ev=published|row=T2|kind=queue|commit=abc1234|at=2026-10-05T10:30:00Z\n' >> "$HH_LOG"
seal_fixture "$PWK" "$HH_LOG"; poke "$RWK" landing-report --hand-holds; HH_N2="$(hh_total)"
expect_eq "HH-3 AC-23.3 two acts after the approval count, and a build row landing after them leaves the total and the window's start as they were"   "2|$HH_N1|1" "$((HH_N1 - HH_N0))|$HH_N2|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "^hand-holds window: since 2026-10-04T00:06:00Z (the plan's approval) · ")"

POKE_BOUND="$WK_BOUND_WAS"

section "§BORN-RED: a fix is born of the red the follower recorded, by the break it named, and of no verdict line beside it"
# fails-when: a red the follower ran backs no fix (BR-1); a red verdict line, which no whole run writes, backs one (BR-2); a name rewritten to its last part, a bar left raw in the event, or an empty or control-character name admitted (BR-7 to BR-10); a red traced to a merge leaving the merge or its row out of the cause (BR-6).
BR_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RBR="$(make_repo born-red)"; ( cd "$RBR" && git commit -q --allow-empty -m init ); BR_C1="$(git -C "$RBR" rev-parse HEAD)"
git -C "$RBR" update-ref refs/heads/wave/01-fixture "$BR_C1"
PBR="$(s42_plan "$RBR" 4 $'  worktree: .worktrees/01-fixture\n  base-sha: abc1234\n  branch: wave/01-fixture\n  working-branch: wave/01-fixture')"
awk '{ print } /^rigor: / { print "fix-cap: 8" }' "$PBR" > "$PBR.n" && mv "$PBR.n" "$PBR"
( cd "$RBR" && git add -f "$PBR" && git commit -qm plan ) >/dev/null 2>&1; BR_DIR="$RBR/.bionic/docs/record/wave-01-fixture"; BR_LOG="$(run_log "$PBR")"; mkdir -p "$BR_DIR"
br_add() { ta_add "$RBR" "$1" 4 build 'fix the red. The red suite turns green.' bionic:implementor '—' 30 REQ-5 "lib/$1.sh" --born "regression:$2"; }
br_break() { bash -c '. "$1/follow.sh" && line_break_event "$2" "merge=$3" "rows=$4" "test=$5" "head=$6" log=-' _ "${S46_LIB%/*}" "$PBR" "${2:--}" "${3:--}" "$1" "$BR_C1" >/dev/null; seal_fixture "$PBR" "$BR_LOG"; }  # <unit> [<merge> <rows>]
printf 'run/v1|ev=follow|head=%s|result=red|log=record/wave-01-fixture/follow-%s.log|red=a.test.sh|at=2026-11-04T10:00:00Z\n' "$BR_C1" "$BR_C1" >> "$BR_LOG"
bash -c '. "$1/follow.sh" && follow_breaks "$2" "$3" "$4" a.test.sh -' _ "${S46_LIB%/*}" "$PBR" "$RBR" "$BR_C1" >/dev/null 2>&1; seal_fixture "$PBR" "$BR_LOG"
BR_UNIT="$(/usr/bin/grep '|ev=break|' "$BR_LOG" | sed -n 's/.*|test=\([^|]*\)|.*/\1/p')"; br_add T6 "$BR_UNIT"
expect_eq "BR-1 the follower's red, with the break its own code writes: task-add --born of the unit it names exits 0, the born event reading the red version" "1|0|1" \
  "$([ -n "$BR_UNIT" ] && echo 1)|$RC|$(/usr/bin/grep -c "|ev=born|row=T6|reason=regression $BR_UNIT|finding=break@${BR_C1:0:12}|" "$BR_LOG")"
printf 'run/v1|ev=verdict|row=regression|commit=%s|suite=d.test.sh|result=red|log=-|admitted=-|width=-|kind=regression|at=2026-11-04T10:00:00Z\n' "$BR_C1" >> "$BR_LOG"; seal_fixture "$PBR" "$BR_LOG"
br_add T7 d.test.sh
expect_eq "BR-2 a red verdict line and no break backs nothing (exit 1), unborn, and the refusal names what does: a break the follower named, or a red proof" "1|0|1" \
  "$RC|$(/usr/bin/grep -c '|ev=born|row=T7|' "$BR_LOG")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "admitted when a break the follower named holds d.test.sh, or when .* (it owes nothing; .*session-poker.sh proof-add regression <log>")"
br_break e.test.sh "$BR_C1" T2; br_add T8 e.test.sh
expect_eq "BR-6 AC-19.2 a red traced to T2's merge backs a born row whose cause names the merge and T2" "0|1" \
  "$RC|$(/usr/bin/grep -c "|ev=born|row=T8|reason=regression e.test.sh|finding=break@${BR_C1:0:12}|rows=T2|" "$BR_LOG")"
br_break test/a.test.ts; br_add T10 test/a.test.ts
expect_eq "BR-7 a test named as written, test/a.test.ts, over a red recorded for it: born, the event reading the whole name" "0|1" \
  "$RC|$(/usr/bin/grep -c "|ev=born|row=T10|reason=regression test/a.test.ts|" "$BR_LOG")"
printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=record/wave-01-fixture/hand.log|run=2026-11-04T11:00:00Z|rc=1|owed=p.test.ts|at=2026-11-04T11:00:00Z\n' "$BR_C1" >> "$BR_LOG"; seal_fixture "$PBR" "$BR_LOG"
br_add T11 'dir|x/p.test.ts'
expect_eq "BR-8 a red proof made by hand that owes the test backs a born row; a name holding a bar falls back to its last part for it and is written with the bar escaped, one field" "0|1" \
  "$RC|$(/usr/bin/grep -c '|ev=born|row=T11|reason=regression dir%7Cx/p.test.ts|finding=regression|' "$BR_LOG")"
br_add T13 t/p.test.ts
expect_eq "BR-10 …and no fix of another folder's file of that name" "1|0" "$RC|$(/usr/bin/grep -c '|ev=born|row=T13|' "$BR_LOG")"
br_add T12 ''; BR_E1=$RC; br_add T12 $'q\tp.test.ts'; BR_E2=$RC
expect_eq "BR-9 an empty name and one with a control character are refused, and neither is born (BR-7 read the same extractor)" "1|1|0" \
  "$([ "$BR_E1" -ne 0 ] && echo 1)|$([ "$BR_E2" -ne 0 ] && echo 1)|$(/usr/bin/grep -c '|ev=born|row=T12|' "$BR_LOG")"
POKE_BOUND="$BR_BOUND_WAS"

section "§JUDGED: task-add --judged admits a finding outside fix-policy on the orchestrator's call, never promoted; each refusal of the add names a verb that dispatches"
# fails-when: the policy guard ignores --judged (JG-2), the born event drops the why or marks it promoted (JG-2), or a refusal of the add names a verb the poker does not know (JG-4).
JG_WAS="$POKE_BOUND"; POKE_BOUND=180
RJG="$(make_repo judged)"; ( cd "$RJG" && git commit -q --allow-empty -m init )
PJG="$(s34_plan "$RJG" 4)"; JG_H="$(git -C "$RJG" rev-parse HEAD)"; JG_REC="record/wave-01-fixture/rev.md"
mkdir -p "$RJG/.bionic/docs/record/wave-01-fixture"
printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 2\nfinding: 1 S3 on lib/j1.sh:1 a plain defect\nfinding: 2 S3 on lib/j2.sh:1 another plain defect\nshown: 1 cat lib/j1.sh\nshown: 2 cat lib/j2.sh\nsentence: 1 a defect you meet\nsentence: 2 another defect you meet\n' \
  "$JG_H" "$JG_H" > "$RJG/.bionic/docs/$JG_REC"
sp_fact "$PJG" "proved: kind=review head=$JG_H at=2026-10-20T00:00:00Z evidence=$JG_REC question=structure reader=w-rev result=fail scope=piece"
jg_add() { ta_add "$RJG" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "lib/j$2.sh" --born "$JG_REC#$2"; }
jg_born() { /usr/bin/grep -c "$1" "$(plan_fixture_log "$PJG")" || :; }
jg_add T6 1
expect_eq "JG-1 a finding rated S3 on, outside the default policy, with no move to fix: refused (exit 1), unborn" "1|0" "$RC|$(jg_born '|ev=born|row=T6|')"
poke "$RJG" task-add T6 --born "$JG_REC#1" --judged 'a plain defect'
expect_eq "JG-2 the same row with --judged '<why>' is born (exit 0): by the orchestrator, the why on the event, and not promoted" "0|1|0" \
  "$RC|$(jg_born "|ev=born|row=T6|reason=review S3 on|finding=$JG_REC#1|by=orchestrator|judged=a plain defect|sum=")|$(jg_born '|ev=born|row=T6|.*promoted=')"
# Every verb a refusal of the add names, found after `anyway: `, `then ` or `; or ` and before its operand, or after the poker's own path.
JG_VERBS="$(awk '/poker_verb_task_add\(\)/ { on = 1 } on && index($0, "die \"task-add refused") { s = $0
  while (match(s, /(anyway: |then |; or )[a-z][a-z-]* (\$|<|again)|session-poker\.sh [a-z][a-z-]*/)) { w = substr(s, RSTART, RLENGTH); sub(/^(anyway: |then |; or |session-poker\.sh )/, "", w); sub(/ .*$/, "", w); print w; s = substr(s, RSTART + RLENGTH) } }' \
  "${BIONIC_HOOKS_DIR}/poker/plan.sh" | sort -u | paste -sd, -)"
expect_eq "JG-4a the refusals' verbs are read (finding-move, task-add and proof-add among them)" " finding-move proof-add task-add" \
  "$(for v in finding-move proof-add task-add; do case ",$JG_VERBS," in (*",$v,"*) printf ' %s' "$v" ;; esac; done)"
JG_UNKNOWN=""
for JG_V in $(printf '%s' "$JG_VERBS" | tr ',' ' '); do poke "$RJG" "$JG_V"; case "$OUT" in *"unknown verb"*) JG_UNKNOWN="$JG_UNKNOWN $JG_V" ;; esac; done
expect_eq "JG-4 …and each dispatches: none answers unknown verb" "" "${JG_UNKNOWN# }"
# From a question's second full read on, an S3 finding opens no fix on the orchestrator's judgment.
sed -i '' 's/^fix-cap: 1$/fix-cap: 9/' "$PJG"; JG_H2="$(s57_commit "$RJG" lib/j1.sh H2)"
for JG_X in "$JG_H" "$JG_H2"; do sp_fact "$PJG" "proved: kind=review head=$JG_X at=2026-10-20T00:01:00Z evidence=record/wave-01-fixture/full-$JG_X.md question=structure reader=w-rev result=pass scope=whole"; done
jg_add T8 2; poke "$RJG" task-add T8 --born "$JG_REC#2" --judged 'another'
expect_eq "JG-5 structure read in full twice: a judged fix of its S3 finding is refused (exit 1), unborn, naming the reads" "1|0|1" \
  "$RC|$(jg_born '|ev=born|row=T8|')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'read in full 2 times')"
sed -i '' '/full-.*question=structure/s/question=structure/question=adversarial/' "$(plan_fixture_log "$PJG")"; seal_fixture "$PJG" "$(plan_fixture_log "$PJG")"
poke "$RJG" task-add T8 --born "$JG_REC#2" --judged 'another'
expect_eq "JG-5b …with those reads another question's, the same judged fix is born (exit 0)" "0|1" "$RC|$(jg_born '|ev=born|row=T8|')"
POKE_BOUND="$JG_WAS"

section "§CAUSE-GROWTH: the forecast refuses no row; a task-add after the approval states a cause, and start holds to one only a row the approved text lacks (AC-20.2, AC-20.3)"
# fails-when: task-add compares the rows with fix-forecast: (CG-1); a plain task-add after the approval with no cause:
# is born (CG-2); start holds a row the approved text has to a cause (CG-3), or births a row that text lacks with none (CG-4);
# an own row's birth prints its line for the person, or the sheet leaves out its title, cause or minutes (CG-1b).
CG_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=120
RCG="$(make_repo cause-growth)"
( cd "$RCG" && printf '.bionic\n' > .gitignore && git add .gitignore && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
PCG="$(plan_fixture "$RCG/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | The first build. It lands. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |" \
  "| T2 | 4 | build | The second build. It lands. · complexity: complex | — | — | — | 30 | REQ-1 | lib/b.sh, record/wave-01-fixture/T2.md | — | — | pending |")"
awk '/^fix-forecast: / { print "fix-forecast: 0"; next } { print }' "$PCG" > "$PCG.n" && mv "$PCG.n" "$PCG"
CG_LOG="$(run_log "$PCG")"; seal_fixture "$PCG" "$CG_LOG"; bind_marker "$RCG" "$PCG"; watch_rested "$RCG" "$SID"
bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" "$PCG"
cg_born() { /usr/bin/grep -c "|ev=born|row=$1|" "$CG_LOG"; }
cg_cause() { printf '\n## %s — %s\n\ncause: the defect · belongs: lib · removes · removed by: the fix\nchanges: none\n' "$1" "$2" | plan_fixture_add "$PCG"; }
expect_eq "CG-0 precondition: the plan forecasts no fix row, and the approved text is kept" "fix-forecast: 0|1" \
  "$(/usr/bin/grep '^fix-forecast:' "$PCG")|$(bash -c '. "$1/owed.sh" && owed_approved "$2" >/dev/null && echo 1' _ "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" "$PCG")"
ta_put "$PCG" '| T9 | 4 | build | Fix it. The defect is gone. · born: own | — | 30 | REQ-1 | lib/a.sh | — |'; cg_cause T9 'Fix it'
poke "$RCG" task-add T9 --born own
expect_eq "CG-1 AC-20.3 a row past the forecast of 0, with its cause: task-add --born own exits 0 and the row is born" \
  "0|1" "$RC|$(cg_born T9)"
CG_OUT="$OUT"; poke "$RCG" sitrep
expect_eq "CG-1b AC-7.1 …the verb prints no line for the person, and the sheet names the task, its cause and the minutes it adds" "0|1" \
  "$(printf '%s\n' "$CG_OUT" | /usr/bin/grep -c 'for the person')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^own: id=T9 title=Fix it cause=the defect adds=30$')"
ta_put "$PCG" '| T7 | 4 | build | Add the row. It is added after the approval. | — | 30 | REQ-1 | lib/c.sh | — |'
poke "$RCG" task-add T7
expect_eq "CG-2 AC-20.2 a plain task-add after the approval, its section stating no cause, is refused naming cause: and nothing is born" \
  "1|1|0" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'T7 is added to the plan after its approval, and its section states no cause')|$(cg_born T7)"
cg_cause T7 'Add the row'; poke "$RCG" task-add T7
expect_eq "CG-2b …and once its section states the cause, the same task-add is born (exit 0)" "0|1" "$RC|$(cg_born T7)"
poke "$RCG" start T2
expect_eq "CG-3 start of T2, which the approved text holds, with no cause line: the birth is no addition and is made (exit 0)" \
  "0|1" "$RC|$(cg_born T2)"
ta_put "$PCG" '| T8 | 4 | build | Start the new row. It came after. · complexity: complex | — | 30 | REQ-1 | lib/d.sh | — |'
poke "$RCG" start T8
expect_eq "CG-4 start of T8, which the approved text lacks, with no cause line: refused at its birth naming cause:, nothing born" \
  "1|0" "$([ "$RC" -ne 0 ] && echo 1)|$(cg_born T8)"
expect_contains "CG-4b …in the task-add guard's words" "T8 is added to the plan after its approval, and its section states no cause" "$OUT"
POKE_BOUND="$CG_BOUND_WAS"

section "§REPAIRED: a red result counts against a fix task until a newer green, the task's own or a full run's at a head that holds its landing (AC-6.1)"
# fails-when: a red marks the task for good, so a repair landed green leaves its finding unfixed (RP-1, RP-2), or a green
# that is no newer than the red, or one at a head that holds neither the landing nor the red, clears it (RP-2), or a
# full run that is red, or of an older version, clears it (RP-1b).
RP_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RRP="$(make_repo repaired)"; ( cd "$RRP" && git commit -q --allow-empty -m init ); RP_C1="$(git -C "$RRP" rev-parse HEAD)"
RP_TREE="$(git -C "$RRP" rev-parse "${RP_C1}^{tree}")"; RP_C2="$(git -C "$RRP" commit-tree "$RP_TREE" -p "$RP_C1" -m c2)"
RP_C3="$(git -C "$RRP" commit-tree "$RP_TREE" -p "$RP_C2" -m c3)"; RP_C4="$(git -C "$RRP" commit-tree "$RP_TREE" -p "$RP_C3" -m c4)"
RP_C5="$(git -C "$RRP" commit-tree "$RP_TREE" -p "$RP_C4" -m c5)"; git -C "$RRP" update-ref refs/heads/wave/01-fixture "$RP_C5"
PRP="$(s34_plan "$RRP" 4)"; RP_REC="record/wave-01-fixture/rev.md"; RP_LOG="$(run_log "$PRP")"
mkdir -p "$RRP/.bionic/docs/record/wave-01-fixture"
{ printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 6\n' "$RP_C1" "$RP_C1"
  for n in 1 2 3 4 5 6; do printf 'finding: %s S1 on lib/r%s.sh:1 a defect you meet\nshown: %s cat lib/r%s.sh\nsentence: %s a defect you meet\n' "$n" "$n" "$n" "$n" "$n"; done; } > "$RRP/.bionic/docs/$RP_REC"
sp_fact "$PRP" "proved: kind=review head=$RP_C1 at=2026-10-20T00:00:00Z evidence=$RP_REC question=structure reader=w-rev result=fail scope=piece"
for n in 1 2 3 4 5 6; do ta_add "$RRP" "T$((n + 5))" 4 build "Fix $n. The defect is gone." bionic:implementor '—' 30 REQ-1 "lib/r$n.sh" --born "$RP_REC#$n"; done
rp_ev() { printf 'run/v1|ev=%s|at=2026-10-20T00:00:00Z\n' "$1" >> "$RP_LOG"; }
rp_green() { rp_ev "verdict|row=$1|commit=$2|suite=a.test.sh|result=green|log=-"; }                # <row> <commit>
rp_red() { rp_ev "verdict|row=$1|commit=$2|suite=e.test.sh|result=red|log=-|probe=e.test.sh"; }    # <row> <commit>, as the search for a break writes it
rp_land() { rp_ev "published|row=$1|commit=$2|kind=land|by=-|why=-"; }
rp_full() { rp_ev "proof|kind=regression|head=$1|evidence=record/wave-01-fixture/follow-$1.log|run=2026-10-20T00:00:00Z|rc=${2:-0}"; }   # as the follower writes it
rp_fixed() { bash -c '. "$1" && proof_fixed "$2" "$3"' _ "$S46_LIB" "$PRP" "$RRP" | awk -F'\t' '{ printf "%s%s=%s", s, $2, $3; s = " " }'; }
rp_green T11 "$RP_C1"; rp_land T11 "$RP_C1"; seal_fixture "$PRP" "$RP_LOG"
expect_eq "RP-0 precondition: six rows are born of the review, and T11, with a green and no red, reads fixed at its green" "6|T11=$RP_C1" \
  "$(/usr/bin/grep -c '|ev=born|row=T[0-9]*|reason=review' "$RP_LOG")|$(rp_fixed)"
# T6 is repaired by its own later green; T7 never is; T8 is repaired by a landing with no result of its own, then a full run; T9's red is newer than the full run's head; T10 landed past the full run's head.
rp_green T6 "$RP_C1"; rp_land T6 "$RP_C1"; rp_red T6 "$RP_C2"
rp_green T7 "$RP_C1"; rp_land T7 "$RP_C1"; rp_red T7 "$RP_C2"
rp_green T8 "$RP_C1"; rp_land T8 "$RP_C1"; rp_red T8 "$RP_C2"; rp_land T8 "$RP_C3"
rp_green T9 "$RP_C1"; rp_land T9 "$RP_C1"; rp_red T9 "$RP_C5"
rp_green T10 "$RP_C1"; rp_red T10 "$RP_C2"; rp_land T10 "$RP_C5"
rp_green T6 "$RP_C3"; rp_land T6 "$RP_C3"
seal_fixture "$PRP" "$RP_LOG"
expect_eq "RP-1 every row has a red, T6 a newer green of its own, and no full run is green: only T6 reads fixed, at its repair (T11 as before)" "T6=$RP_C3 T11=$RP_C1" "$(rp_fixed)"
rp_full "$RP_C1"; rp_full "$RP_C4" '1|owed=e.test.sh'; seal_fixture "$PRP" "$RP_LOG"
expect_eq "RP-1b a full run green at a version older than the repairs, then one red at a head holding them, fix nothing more" "T6=$RP_C3 T11=$RP_C1" "$(rp_fixed)"
rp_full "$RP_C4"; seal_fixture "$PRP" "$RP_LOG"
expect_eq "RP-2 a full run green at a head holding T8's landing and the red it answers reads T7 and T8 fixed, T6 as before; T9 (a red past that head) and T10 (a landing past it) stay" \
  "T6=$RP_C3 T7=$RP_C1 T8=$RP_C3 T11=$RP_C1" "$(rp_fixed)"
POKE_BOUND="$RP_BOUND_WAS"

section "§ASKED: the asks are read once"
# fails-when: another key's words are said, or a closed ask's.
AS_ONE='Asked the person (approve:one): First? Reply "a" or "b".'
expect_eq "AS-1 the ask just opened is said unread, a closed one not; held questions are one fold" \
  "$AS_ONE|0 $AS_ONE|1 |1 $AS_ONE|1 |0 1 2" "$(OWED_ROOT="$RRP" OWED_PLAN="$PRP" OWED_SID="$SID" BIONIC_COUNT="$TMPROOT/asked" bash -c '. "$1/owed.sh"; . "$1/proof.sh"
    n() { grep -c "^$1" "$BIONIC_COUNT"; }; said() { : > "$BIONIC_COUNT"; echo "$(owed_said "$1")|$(n "log reader_events")"; }
    owed_open --answers "a;b" approve:one t "First?"; said approve:one; owed_open approve:two t x; said approve:one
    owed_close approve:two x; said approve:two; said approve:one; said "a row"
    proof_hold_begin; owed_lines >&2; owed_list >&2; n "derive rounds"; owed_open approve:three t x
    case "$(owed_lines)" in *approve:three*) n "derive rounds" ;; esac; proof_hold_end' _ "${S46_LIB%/*}" 2>/dev/null | paste -sd' ' -)"

finish
