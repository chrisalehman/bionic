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
expect_contains "TL-WK2b …naming the walk row and the registration it owes" "T23" "$OUT"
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
# The regression row lands when `proof_stands` at the working head reads its floor at that head or `covered`: a red
# floor reads red only while a suite it owes has not run green at a later landing. Fixture: a regression proof red at
# H owing a.test.sh, then a fix row's landing at H' with a.test.sh red (tm2), then green (tm1).
# fails-when: the row is refused once a fix row moved the head (tm1, tm1m), or lands while the floor's red is still
# open (tm2).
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
tm_pub() { /usr/bin/grep -c "^run/v1|ev=published|row=$1|commit=$TM_H2|kind=record|" "$(run_log "$TM_P")" 2>/dev/null || :; }
tm_hand() { /usr/bin/grep -c '|ev=hand|' "$(run_log "$TM_P")" 2>/dev/null || :; }
tm_land red 1
printf 'run/v1|ev=published|row=T30|commit=%s|kind=land|by=w|at=2026-10-22T13:05:00Z\n' "$TM_H2" | tm_add
poke "$TM" tick
expect_nonempty "TM-0 the tick printed its decision line (the extractor reads real output)" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker-tick/v1|')"
expect_eq "tm2 a.test.sh red at the fix row's landing: the row is refused naming the state red, and nothing is published" \
  "pending|0|1" "$(tm_state T22)|$(tm_pub T22)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "NOT-LANDED T22 .*no whole run's proof stands at the working head ${TM_H2:0:12} (state red)")"
[ "$(tm_pub T22)" = 0 ] || printf '      the tick said: %s\n' "$OUT"
tm_land green 9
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
TM_EXACT='  UNITS_PROVEN_ST="$(proof_lines "$1" | awk -v h="$h" "$(proof_awk)"'"'"'proof_fields($0) && PROOF_KIND == "regression" && PROOF_HEAD == h { print "covered"; exit }'"'"')"; n=0' \
  awk 'index($0, "read -r UNITS_PROVEN_ST _ n _ <<< \"$(proof_stands ") { print ENVIRON["TM_EXACT"]; n++; next }
    { print } END { print n + 0 > "/dev/stderr" }' "$TM_UNITS" > "$TM_MUT/scripts/lib/units.sh" 2> "$TMPROOT/tm-mutant.n"
expect_eq "tm1m-0 the mutant replaces the one judge's call with the exact-head test, parses, and differs from units.sh" "1 0 differs" \
  "$(cat "$TMPROOT/tm-mutant.n") $(bash -n "$TM_MUT/scripts/lib/units.sh" >/dev/null 2>&1; echo "$?") $(cmp -s "$TM_MUT/scripts/lib/units.sh" "$TM_UNITS" && echo same || echo differs)"
TM_REAL_POKER="$POKER"; POKER="$TM_MUT/hooks/session-poker.sh"; forget_digest "$TM"; poke "$TM" tick; POKER="$TM_REAL_POKER"
expect_nonempty "tm1m-run the mutant ticks: its decision line printed" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker-tick/v1|')"
expect_eq "tm1m the exact-head test alone refuses the row on the head its fix reached: still pending, nothing published" \
  "pending|0" "$(tm_state T22)|$(tm_pub T22)"
forget_digest "$TM"; poke "$TM" tick
expect_eq "tm1 the regression row lands on the head its fix reached: one published, no ev=hand" "landed|1|0" \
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
add_row "$LV" name=w-T12 deliverable="$LV_D/T12-done.md" duration="1 minute" launched_at="$(iso_ago 600)"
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
# A red pass at G owing c.test.sh, then a landing H whose run greens c.test.sh: the judge covers H.
VT_G="$(s57_commit "$VT_WT" lib/e.sh G)"
printf 'Gating: 2 passed, 1 failed\nFailed:\n    - c.test.sh\n' | regression_fixture "$PVT" "$VT_DIR/whole-red2.log" "$VT_G" 0 1
poke "$RVT" proof-add regression record/wave-01-fixture/whole-red2.log
expect_eq "VT-16 a red proof at G (exit 0): before any landing c.test.sh is owed" "0|owed c.test.sh" "$RC|$(vt_state)"
VT_H="$(s57_commit "$VT_WT" lib/f.sh H)"
bash -c '. "$1/line.sh" >/dev/null 2>&1 && line_event "$2" verdict row=T2 "commit=$3" suite=c.test.sh result=green log=-' \
  _ "${S46_LIB%/*}" "$PVT" "$VT_H"
expect_eq "VT-17 the judge covers H, the landing's green having closed the suite G owed" "covered $VT_H" "$(vt_state)"
POKE_BOUND="$VT_BOUND_WAS"

section "§PLANNED-RUN: the tick starts the follower once and no planned run; it names a planned run due, and the verb starts it detached; a planned whole run is owed until it ran or the person dropped it"
# fails-when: the tick starts no follower at a head past the proof, or a second tick starts a second (DUE-1, DUE-1b);
# the tick calls a planned run's start (a run line, an object or a whole request appears); the DUE line dropped or
# printed for a point already proved; --starter tick taken; --detach waiting on the run, writing no object, or starting a
# second beside a live one; the detached side without proof-add point; the point left unlanded on its proof; a run
# held by its name alone; answers= read by no point.
ST_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
st_world starter
expect_eq "DUE-0 precondition: the plan holds a regression proof at H0 (proof-add exit 0)" "0|$ST_H0" "$RC|$(s46_last "$PST" regression)"
st_started() { printf '%s\n' "$OUT" | /usr/bin/grep '^poker: regression-run started ' ; }
st_due() { printf '%s\n' "$OUT" | /usr/bin/grep '^poker: DUE ' ; }
st_objects() { /usr/bin/grep -F "|name=$1|" "$(roster_of "$RST")" 2>/dev/null; }
st_open() { bash -c '. "$1/payload/scripts/lib/gate.sh" && gate_whole_open "$2"' _ "$BIONIC_SCRIPTS_DIR" "$ST_WT"; }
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
expect_eq "DUE-1b AC-2.1 …and a second tick starts none: the one follower lives, and no start line, no object, no whole request, no run line" \
  "$ST_FW|yes|||no|$ST_RUNS0" \
  "$(st_follower)|$(st_following && echo yes)|$(st_started)|$(st_objects "regression@${ST_H1:0:8}")|$(st_open && echo yes || echo no)|$(st_runs)"
[ -z "$ST_FW" ] || kill -TERM -"$ST_FW" 2>/dev/null
st_until 20 eval '! st_following'; rm -f "$ST_CTL/hold" "$ST_CTL/ran"
bash -c '. "$1/payload/scripts/lib/line.sh" && _line_me && _line_take "$2" follow && exec sleep 900' _ "$BIONIC_SCRIPTS_DIR" "$ST_DIR/follow.lock" >/dev/null 2>&1 &
ST_FW_HOLD=$!
expect_true "DUE-1c-pre the follower's lock is held for the cases that drive regression-run" st_until 20 st_following

awk '{ print } /^\| T5 \| 5 \| verify/ { print "| T11 | 4 | test | the whole run after T1 and T2 · point | T1, T2 | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/T11.md | — |" }' \
  "$PST" > "$PST.tmp" && mv "$PST.tmp" "$PST"
forget_digest "$RST"; poke "$RST" tick
expect_eq "DUE-2 AC-1.2 the ready point is named once, with its head and the verb that starts it, and nothing starts" \
  "poker: DUE T11 at ${ST_H1:0:8} — a planned whole run is due: start it: bash $(cd "${POKER%/*}" && pwd)/session-poker.sh regression-run --detach --for T11||" \
  "$(st_due)|$(st_started)|$(st_objects "point-T11@${ST_H1:0:8}")"

poke "$RST" regression-run --starter tick --for T11
expect_eq "DUE-3 the tick is no starter: --starter tick is a usage error (exit 2) naming the two" "2|yes" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -q 'orchestrator or person' && echo yes)"

: > "$ST_CTL/hold"
poke "$RST" regression-run --detach --for T11
ST_LOG="$(printf '%s\n' "$OUT" | sed -n 's/^poker: regression-run started point-T11@[0-9a-f]* (log \(.*\))$/\1/p')"
expect_eq "DUE-4 regression-run --detach starts the point's run as point-T11@<h8> and exits 0" "0|yes" "$RC|${ST_LOG:+yes}"
[ -n "$ST_LOG" ] || printf '      the verb said: %s\n' "$OUT"
expect_contains "DUE-4b …the object is a run row" \
  "|status=run|" "$(st_objects "point-T11@${ST_H1:0:8}" | /usr/bin/grep '|status=run|' | head -n 1)"
expect_true "DUE-4c …booked.sh marks the run on it (run_pid=)" st_until 20 eval 'st_objects "point-T11@${ST_H1:0:8}" | /usr/bin/grep -q "|run_pid="'
expect_true "DUE-4d …and the verb did not wait on it: the run is still held" test ! -e "$ST_LOG.rc"
poke "$RST" regression-run --detach --for T11
expect_eq "DUE-5 a second --detach beside the live run is refused (exit 1), and the roster still names one run" "1|yes|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -q '^poker: REFUSED — .* running' && echo yes)|$(st_objects "point-T11@${ST_H1:0:8}" | tr '|' '\n' | /usr/bin/grep '^run_log=' | sort -u | awk 'END { print NR + 0 }')"
rm -f "$ST_CTL/hold"
expect_true "DUE-6-pre the detached run ends once the runner is let go" st_until 60 test -s "$ST_LOG.rc"
DUE_PROVED="$(s46_proved "$PST")"
expect_eq "DUE-6 its proof is the point's own kind at the head it ran, recorded by the detached side's proof-add" "1" \
  "$(printf '%s\n' "$DUE_PROVED" | /usr/bin/grep -c "^proved: kind=point head=$ST_H1 .*point=T11" || :)"
[ "$(printf '%s\n' "$DUE_PROVED" | /usr/bin/grep -c "^proved: kind=point head=$ST_H1 " || :)" = 1 ] || sed -n '1,40p' "$ST_LOG"
expect_contains "DUE-6b AC-2.4 …from a run whose run line names the orchestrator as its starter and the point it answers" "|starter=orchestrator|answers=T11|" \
  "$(/usr/bin/grep -F "|ev=run|log=record/wave-01-fixture/point-run-T11-$ST_H1.log|" "$(st_rec)" | tail -n 1)"
forget_digest "$RST"; poke "$RST" tick
expect_eq "DUE-7 the next tick lands the point on its proof, once, and names it due no more" "1||" \
  "$(/usr/bin/grep -c '|ev=published|row=T11|' "$(st_rec)" 2>/dev/null || :)|$(st_due)|$(st_started)"
expect_regex "DUE-7b …its landing line said, with its commit" '^poker: LANDED T11 [0-9a-f]{40}$' "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: LANDED T11 ' || :)"

st_beside() {
  rm -f "$ST_CTL/ran"; : > "$ST_CTL/hold"
  ( cd "$RST" && exec env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_CONFIG_DIR="$SAID_CFG" bash "$POKER" regression-run --starter person ) > "$TMPROOT/st-rr.out" 2>&1 &
  ST_RR=$!
  expect_true "$1-pre the verb's command is running, held" st_until 30 test -e "$ST_CTL/ran"
  expect_true "$1 AC-19.1 the gate holds an open whole request for the checkout while it runs" st_open
  CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RST" regression-run --starter person
  expect_eq "$1b AC-19.1 …and a second regression-run beside it is refused (exit 1), naming the open whole request" "1|yes" \
    "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -q 'open whole request' && echo yes)"
  rm -f "$ST_CTL/hold"; wait "$ST_RR"
  expect_false "$1c …and the verb ended its request when its command ended" st_open
}
said_as typed "$RST" 'the person asked'; ST_H2="$(s57_commit "$ST_WT" lib/b.sh H2)"; rm -f "$ST_CTL/ran"
st_beside DUE-8
ST_H3="$(s57_commit "$ST_WT" lib/c.sh H3)"; printf 'regression-command: bash tests/run.sh\n' > "$RST/.bionic/config.yaml"
said_as typed "$RST" 'Run the full suite.'; st_beside DUE-9; rm -f "$RST/.bionic/config.yaml"
cp "$PST" "$PST.du"; awk '{ print } /^\| T11 \| 4 \| test/ { print "| T13 | 4 | test | the whole run | T5 | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/T13.md | — |" }' "$PST.du" > "$PST"
du_n() { forget_digest "$RST"; poke "$RST" tick; printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: DUE T13 at '; }
du_add() { cat >> "$(plan_fixture_log "$PST")"; seal_fixture "$PST" "$(plan_fixture_log "$PST")"; }
expect_eq "DUE-10 AC-9.2 head past pass: due" "1" "$(du_n)"
DU_F="$(s57_commit "$ST_WT" lib/d.sh F)"; echo "run/v1|ev=proof|kind=regression|head=$DU_F|evidence=x|owed=x.test.sh|at=2026-10-12T11:00:00Z" | du_add
DU_C="$(s57_commit "$ST_WT" lib/e.sh C)"
expect_eq "DUE-11 AC-9.1 fix owed: none" "0" "$(du_n)"
printf 'run/v1|ev=verdict|row=T9|commit=%s|suite=x.test.sh|result=green|log=/f|at=2026-10-12T13:55:00Z\nrun/v1|ev=published|row=T9|commit=%s|kind=land|by=w|at=2026-10-12T14:00:00Z\n' "$DU_C" "$DU_C" | du_add
expect_eq "DUE-12 AC-9.1 landing greens it: none" "0" "$(du_n)"
CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RST" regression-run --starter person
expect_eq "DUE-13 AC-9.1 verb refuses it" "1|yes" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -q 'already proves' && echo yes)"
du_rows() { DU_ROWS="$(for i in "$@"; do printf '| %s | 4 | test | a run%s | T5 | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/%s.md | — |\n' "${i%:*}" "${i#*:}" "${i%:*}"; done)" \
  awk '{ print } /^\| T11 \| 4 \| test/ { print ENVIRON["DU_ROWS"] }' "$PST.du" > "$PST"; }
du_due() { forget_digest "$RST"; poke "$RST" tick; st_due | sed -n 's/^poker: DUE \(T[0-9]*\) at .*/\1/p' | paste -sd' ' -; }
du_rows 'T14: · point' 'T15: · point'
expect_eq "DUE-14-pre two points, no run: both due" "T14 T15" "$(du_due)"
: > "$ST_CTL/hold"; poke "$RST" regression-run --detach --for T14,T15 --why w
expect_true "DUE-14-run …one run for both is up" st_until 20 eval 'st_objects "point-T14@${DU_C:0:8}" | /usr/bin/grep "|run_pid=" | /usr/bin/grep -q "|for=T14,T15|"'
expect_eq "DUE-14 AC-21.1 while it runs, neither is due" "" "$(du_due)"
rm -f "$ST_CTL/hold"
expect_true "DUE-15 …ended green, each has its point proof at the head" st_until 60 eval '[ "$(s46_proved "$PST" | grep -c "^proved: kind=point head=$DU_C .*point=T1[45]$")" = 2 ]'
du_rows 'T13:' 'T16: · point'; : > "$ST_CTL/red"; DU_R="$(s57_commit "$ST_WT" lib/f.sh R)"
du_whole() { poke "$RST" regression-run --for T16,T13 --why w; poke "$RST" proof-add regression "record/wave-01-fixture/regression-run-$1.log"; }
du_whole "$DU_R"
expect_eq "DUE-16 AC-21.3 a red whole run for a point and the regression row: the point stays due" "0|T16" "$RC|$(du_due)"
rm -f "$ST_CTL/red"; DU_G="$(s57_commit "$ST_WT" lib/f.sh G)"; du_whole "$DU_G"
expect_eq "DUE-17 AC-21.3 …green, by proof-add regression alone: its point proved, not due" "0|1|" \
  "$RC|$(s46_proved "$PST" | /usr/bin/grep -c "^proved: kind=point head=$DU_G .*point=T16$")|$(du_due)"
cp "$PST.du" "$PST"
kill "$ST_FW_HOLD" 2>/dev/null; wait "$ST_FW_HOLD" 2>/dev/null
POKE_BOUND="$ST_BOUND_WAS"

# fails-when: facts_owed stops dealing the planned rows, so the advance passes with T12 neither run nor dropped; or a
# planned run's drop does not hold the fact.
awk '{ print } /^\| T11 \| 4 \| test/ { print "| T12 | 4 | test | the whole run after T5 · point | T5 | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/T12.md | — |" }' \
  "$PST" > "$PST.tmp" && mv "$PST.tmp" "$PST"
pl_facts() { bash -c '. "$1" && facts_state "$2" "$3"' _ "$S46_LIB" "$PST" "$(git -C "$ST_WT" rev-parse HEAD)" 2>/dev/null | awk -F'\t' '$1 == "planned" { printf "%s %s;", $2, $3 }'; }
expect_eq "PL-1 AC-3.3 the facts owe each planned run: T11 ran, T12 neither ran nor was dropped" "T11 covered;T12 absent;" "$(pl_facts)"
said_as typed "$RST" 'the run after T5 is not needed'; CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RST" task-add T12 --drop
expect_eq "PL-3 AC-3.3 …and its drop is done (exit 0) with the person's latest message, the fact held" "0|T11 covered;T12 covered;|1" \
  "$RC|$(pl_facts)|$(/usr/bin/grep -c '|ev=drop|row=T12|why=the run after T5 is not needed|.*|message=.*|session=' "$(plan_fixture_log "$PST")")"

section "§VOID: a row born beside a running whole run it moves names the run void and the verb that stops it; no whole run starts over an open row"
# fails-when: task-add prints no VOID line beside the open whole request (VD-1), prints one with none open (VD-2), or
# regression-run starts the whole run, filing a request, while a row it waits on is open (VD-3).
ST_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
st_world void
ta_put "$PST" '| T13 | 4 | test | the whole run after the build | T1, T2 | 30 | REQ-1 | — | — |'
vd_void() { printf '%s\n' "$OUT" | /usr/bin/grep '^poker: VOID ' ; }
vd_reqs() { find "$SP_GATE_DIR/requests" -type f -name '[0-9]*' | awk 'END { print NR + 0 }'; }
VD_H="$(s57_commit "$ST_WT" lib/v.sh V1)"; rm -f "$ST_CTL/ran"; : > "$ST_CTL/hold"
( cd "$RST" && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" regression-run --for T13 ) > "$TMPROOT/vd-rr.out" 2>&1 &
VD_RR=$!
expect_true "VD-0 the whole run for T13 is running, held" st_until 30 test -e "$ST_CTL/ran"
VD_ID="$(bash -c '. "$1/payload/scripts/lib/gate.sh" && gate_list' _ "$BIONIC_SCRIPTS_DIR" | awk '$3 == "kind=whole" && $2 != "ended" { print $1 }')"
ta_add "$RST" T10 4 build "Fix it. The defect is gone." bionic:implementor '—' 30 REQ-1 lib/v.sh
expect_eq "VD-1 AC-11.1 the row born beside it names the run void and the stop-run of its request (exit 0)" \
  "0|poker: VOID T13 at ${VD_H:0:8} — T10 writes what the run reads; stop it: bash $(cd "${POKER%/*}" && pwd)/session-poker.sh stop-run $VD_ID" "$RC|$(vd_void)"
rm -f "$ST_CTL/hold"; wait "$VD_RR"
ta_add "$RST" T14 4 build "Fix more. The defect is gone." bionic:implementor '—' 30 REQ-1 lib/w.sh
expect_eq "VD-2 AC-11.1 …with no whole request open, a birth names no run void (exit 0)" "0|" "$RC|$(vd_void)"
s57_commit "$ST_WT" lib/v.sh V2 >/dev/null; VD_N="$(vd_reqs)"
poke "$RST" regression-run --for T13
expect_eq "VD-3 AC-11.2 with T10 open, regression-run is refused (exit 1) naming the rows it waits on, and files no gate request" \
  "1|1|$VD_N" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: REFUSED — rows the regression waits on still write tracked files: .*T10 (step 4, pending)')|$(vd_reqs)"
POKE_BOUND="$ST_BOUND_WAS"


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
  "the walk discharged AC-1.1; AC-1.2; AC-1.3; card prints whole (4); left as they stood: scorecard reads judge;" "$OUT"
bash -c '. "$1" && proof_event "$2" ac=card evidence=record/wave-01-fixture/walk-spaces.md' _ "$S46_LIB" "$PWK"
wk_rec walk-spaces2 'verdict: CONFIRMED — every card read the judge' "head: $WK_A" \
  '| AC-1.1 | CONFIRMED | again |' '| AC-1.2 | CONFIRMED | again |' '| AC-1.3 | CONFIRMED | again |' \
  '| card prints whole | CONFIRMED | again |' '| scorecard reads judge | CONFIRMED | refixed |'
wk_add walk-spaces2
expect_eq "WS-6b a standing proof naming card, which the plan names no criterion of, refuses nothing: the whole record registers (exit 0), every criterion's proof names it" \
  "0|discharged proof record/wave-01-fixture/walk-spaces2.md|discharged proof record/wave-01-fixture/walk-spaces2.md|discharged proof record/wave-01-fixture/walk-spaces2.md" \
  "$RC|$(wk_cell AC-1.1 'card prints whole' 'scorecard reads judge')"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"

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

section "§BORN-RED: a floor-born marker is admitted on the red verdict a whole run recorded, and the refusal names the log to record"
# fails-when: the verdict backing is dropped (BR-1), a green or off-branch verdict backs it (BR-2), or the refusal misnames the log (BR-3 to BR-5); a bisected red's cause lacks its landing (BR-6); a name rewritten to its last part, a bar left raw in the event, or an empty or control-character name admitted (BR-7 to BR-9).
BR_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RBR="$(make_repo born-red)"; ( cd "$RBR" && git commit -q --allow-empty -m init ); BR_C1="$(git -C "$RBR" rev-parse HEAD)"
BR_TREE="$(git -C "$RBR" rev-parse "${BR_C1}^{tree}")"; BR_C2="$(git -C "$RBR" commit-tree "$BR_TREE" -p "$BR_C1" -m second)"
BR_OFF="$(git -C "$RBR" commit-tree "$BR_TREE" -m off-branch)"; git -C "$RBR" update-ref refs/heads/wave/01-fixture "$BR_C2"
PBR="$(s42_plan "$RBR" 4 $'  worktree: .worktrees/01-fixture\n  base-sha: abc1234\n  branch: wave/01-fixture\n  working-branch: wave/01-fixture')"
awk '{ print } /^rigor: / { print "fix-cap: 8" }' "$PBR" > "$PBR.n" && mv "$PBR.n" "$PBR"
( cd "$RBR" && git add -f "$PBR" && git commit -qm plan ) >/dev/null 2>&1; BR_DIR="$RBR/.bionic/docs/record/wave-01-fixture"; BR_LOG="$(run_log "$PBR")"; mkdir -p "$BR_DIR"
br_verdict() { printf 'run/v1|ev=verdict|row=regression|commit=%s|suite=%s|result=%s|log=-|admitted=-|width=-|kind=regression|at=2026-11-04T10:00:00Z\n' "$1" "$2" "$3" >> "$BR_LOG"; seal_fixture "$PBR" "$BR_LOG"; }
br_log() { printf 'head=%s dirty=%s\nGating: 1 passed, 1 failed\nrc=%s\n' "$1" "$2" "$3" > "$BR_DIR/regression-run-$1.log"; touch -t "$4" "$BR_DIR/regression-run-$1.log"; }  # <sha> <dirty> <rc> <mtime>
br_add() { ta_add "$RBR" "$1" 4 build 'fix the red. The red suite turns green.' bionic:implementor '—' 30 REQ-5 "lib/$1.sh" --born "regression:$2"; }
br_verdict "$BR_C1" a.test.sh red; br_add T6 a.test.sh
expect_eq "BR-1 a red verdict at a branch commit and no proof line: task-add --born regression:a.test.sh exits 0, the born event reading the run" "0|1" \
  "$RC|$(/usr/bin/grep -c "|ev=born|row=T6|reason=regression a.test.sh|finding=run@${BR_C1:0:12}|" "$BR_LOG")"
br_verdict "$BR_C1" b.test.sh green; br_add T7 b.test.sh; BR_RC=$RC
br_verdict "$BR_OFF" c.test.sh red; br_add T7 c.test.sh
expect_eq "BR-2 a green verdict, and a red one at a commit off the branch, back nothing (exit 1 each)" "1|1" "$BR_RC|$RC"
br_log "$BR_C1" 0 0 202611040900; br_log "$BR_C2" 1 1 202611040910; br_log "$BR_OFF" 0 1 202611040920; br_add T7 d.test.sh
expect_eq "BR-3 no verdict and only a green, a dirty and an off-branch log: refused in today's words, naming no log" "1|1|0" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'it owes nothing')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'proof-add regression record/')"
br_log "$BR_C1" 0 1 202611040930; br_add T7 d.test.sh
expect_contains "BR-4 a red log on the branch: the refusal names the proof-add line with it" \
  "proof-add the red run's log first: bash ${BIONIC_HOOKS_DIR}/session-poker.sh proof-add regression record/wave-01-fixture/regression-run-${BR_C1}.log" "$OUT"
br_log "$BR_C2" 0 2 202611041000; br_add T7 d.test.sh
expect_eq "BR-5 two red logs on the branch: the newer is named, the older not" "1|0" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -c "regression-run-${BR_C2}.log")|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "regression-run-${BR_C1}.log")"
printf 'run/v1|ev=verdict|row=T2|commit=%s|suite=e.test.sh|result=red|log=-|whole=%s|at=2026-11-04T11:00:00Z\nrun/v1|ev=standing|head=%s|suite=f.test.sh|cause=code|against=-|at=2026-11-04T11:00:00Z\n' \
  "$BR_C1" "$BR_C2" "$BR_C2" >> "$BR_LOG"; seal_fixture "$PBR" "$BR_LOG"
br_add T8 e.test.sh; BR_RC=$RC; br_add T9 f.test.sh
expect_eq "BR-6 AC-19.2 a whole run's red bisected to T2 backs a born row whose cause names T2 and its landing; AC-19.3 a standing red names no landing" "0|1|0|1" \
  "$BR_RC|$(/usr/bin/grep -c "|ev=born|row=T8|reason=regression e.test.sh|finding=landing@${BR_C1:0:12}|rows=T2|" "$BR_LOG")|$RC|$(/usr/bin/grep -c "|ev=born|row=T9|reason=regression f.test.sh|finding=standing@${BR_C2:0:12}|" "$BR_LOG")"
br_verdict "$BR_C1" test/a.test.ts red; br_add T10 test/a.test.ts
expect_eq "BR-7 a test named as written, test/a.test.ts, over a red recorded for it: born, the event reading the whole name" "0|1" \
  "$RC|$(/usr/bin/grep -c "|ev=born|row=T10|reason=regression test/a.test.ts|" "$BR_LOG")"
br_verdict "$BR_C1" p.test.ts red; br_add T11 'dir|x/p.test.ts'
expect_eq "BR-8 a name holding a bar falls back to its last part for the red and is written with the bar escaped, one field" "0|1" \
  "$RC|$(/usr/bin/grep -c '|ev=born|row=T11|reason=regression dir%7Cx/p.test.ts|finding=run@' "$BR_LOG")"
br_add T12 ''; BR_E1=$RC; br_add T12 $'q\tp.test.ts'; BR_E2=$RC
expect_eq "BR-9 an empty name and one with a control character are refused, and neither is born (BR-7 read the same extractor)" "1|1|0" \
  "$([ "$BR_E1" -ne 0 ] && echo 1)|$([ "$BR_E2" -ne 0 ] && echo 1)|$(/usr/bin/grep -c '|ev=born|row=T12|' "$BR_LOG")"
POKE_BOUND="$BR_BOUND_WAS"

section "§JUDGED: task-add --judged admits a finding outside fix-policy on the orchestrator's call, counted and never promoted; each refusal of the add names a verb that dispatches"
# fails-when: the policy guard ignores --judged (JG-2), the judged row is not counted (JG-3), the born event drops the why or marks it promoted (JG-2), or a refusal of the add names a verb the poker does not know (JG-4).
JG_WAS="$POKE_BOUND"; POKE_BOUND=180
RJG="$(make_repo judged)"; ( cd "$RJG" && git commit -q --allow-empty -m init )
PJG="$(s34_plan "$RJG" 4)"; JG_H="$(git -C "$RJG" rev-parse HEAD)"; JG_REC="record/wave-01-fixture/rev.md"
mkdir -p "$RJG/.bionic/docs/record/wave-01-fixture"
printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 2\nfinding: 1 S3 on lib/j1.sh:1 a plain defect\nfinding: 2 S3 on lib/j2.sh:1 another plain defect\nshown: 1 cat lib/j1.sh\nshown: 2 cat lib/j2.sh\nsentence: 1 a defect you meet\nsentence: 2 another defect you meet\n' \
  "$JG_H" "$JG_H" > "$RJG/.bionic/docs/$JG_REC"
awk '{ print } /^rigor: / && !fm { fm = 1; print "fix-cap: 1"; print "fix-cap-raiser: person" }' "$PJG" > "$PJG.n" && mv "$PJG.n" "$PJG"
sp_fact "$PJG" "proved: kind=review head=$JG_H at=2026-10-20T00:00:00Z evidence=$JG_REC question=structure reader=w-rev result=fail scope=piece"
jg_add() { ta_add "$RJG" "$1" 4 build "Fix $1. The defect is gone." bionic:implementor '—' 30 REQ-1 "lib/j$2.sh" --born "$JG_REC#$2"; }
jg_born() { /usr/bin/grep -c "$1" "$(plan_fixture_log "$PJG")" || :; }
jg_add T6 1
expect_eq "JG-1 a finding rated S3 on, outside the default policy, with no move to fix: refused (exit 1), unborn" "1|0" "$RC|$(jg_born '|ev=born|row=T6|')"
poke "$RJG" task-add T6 --born "$JG_REC#1" --judged 'a plain defect'
expect_eq "JG-2 the same row with --judged '<why>' is born (exit 0): by the orchestrator, the why on the event, and not promoted" "0|1|0" \
  "$RC|$(jg_born "|ev=born|row=T6|reason=review S3 on|finding=$JG_REC#1|by=orchestrator|judged=a plain defect|sum=")|$(jg_born '|ev=born|row=T6|.*promoted=')"
jg_add T7 2; poke "$RJG" task-add T7 --born "$JG_REC#2" --judged 'another'
expect_eq "JG-3 at fix-cap: 1 the judged row T6 counts, so a second judged row is refused (exit 1) at 1 of cap 1" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'are counted (0 exempt under fix-policy: S1,S2-on)')"
# Every verb a refusal of the add names, found after `anyway: `, `then ` or `; or ` and before its operand, or after the poker's own path.
JG_VERBS="$(awk '/poker_verb_task_add\(\)/ { on = 1 } on && index($0, "die \"task-add refused") { s = $0
  while (match(s, /(anyway: |then |; or )[a-z][a-z-]* (\$|<|again)|session-poker\.sh [a-z][a-z-]*/)) { w = substr(s, RSTART, RLENGTH); sub(/^(anyway: |then |; or |session-poker\.sh )/, "", w); sub(/ .*$/, "", w); print w; s = substr(s, RSTART + RLENGTH) } }' \
  "${BIONIC_HOOKS_DIR}/poker/plan.sh" | sort -u | paste -sd, -)"
expect_contains "JG-4a the refusals' verbs are read (finding-move, task-add and proof-add among them)" "finding-move,proof-add,task-add" "$JG_VERBS"
JG_UNKNOWN=""
for JG_V in $(printf '%s' "$JG_VERBS" | tr ',' ' '); do poke "$RJG" "$JG_V"; case "$OUT" in *"unknown verb"*) JG_UNKNOWN="$JG_UNKNOWN $JG_V" ;; esac; done
expect_eq "JG-4 …and each dispatches: none answers unknown verb" "" "${JG_UNKNOWN# }"
POKE_BOUND="$JG_WAS"

section "§CAUSE-GROWTH: the forecast refuses no row; a task-add after the approval states a cause, and start holds to one only a row the approved text lacks (AC-20.2, AC-20.3)"
# fails-when: task-add compares the rows with fix-forecast: (CG-1); a plain task-add after the approval with no cause:
# is born (CG-2); start holds a row the approved text has to a cause (CG-3), or births a row that text lacks with none (CG-4).
CG_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=120
RCG="$(make_repo cause-growth)"
( cd "$RCG" && printf '.bionic\n' > .gitignore && git add .gitignore && git commit -qm base && git checkout -q -b wave/01-fixture ) >/dev/null 2>&1
PCG="$(plan_fixture "$RCG/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
  "| T1 | 4 | build | The first build. It lands. | — | — | — | 30 | REQ-1 | lib/a.sh | — | — | pending |" \
  "| T2 | 4 | build | The second build. It lands. · complexity: complex | — | — | — | 30 | REQ-1 | lib/b.sh | — | — | pending |")"
awk '/^fix-forecast: / { print "fix-forecast: 0"; print "fix-cap: 5"; next } { print }' "$PCG" > "$PCG.n" && mv "$PCG.n" "$PCG"
CG_LOG="$(run_log "$PCG")"; seal_fixture "$PCG" "$CG_LOG"; bind_marker "$RCG" "$PCG"
bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" "$PCG"
cg_born() { /usr/bin/grep -c "|ev=born|row=$1|" "$CG_LOG"; }
cg_cause() { printf '\n## %s — %s\n\ncause: the defect · belongs: lib · removes · removed by: the fix\nchanges: none\n' "$1" "$2" >> "$PCG"; }
expect_eq "CG-0 precondition: the plan forecasts no fix row under a cap of 5, and the approved text is kept" "fix-forecast: 0|fix-cap: 5|1" \
  "$(/usr/bin/grep '^fix-forecast:' "$PCG")|$(/usr/bin/grep '^fix-cap:' "$PCG")|$(bash -c '. "$1/owed.sh" && owed_approved "$2" >/dev/null && echo 1' _ "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" "$PCG")"
ta_put "$PCG" '| T9 | 4 | build | Fix it. The defect is gone. · born: own | — | 30 | REQ-1 | lib/a.sh | — |'; cg_cause T9 'Fix it'
poke "$RCG" task-add T9 --born own
expect_eq "CG-1 AC-20.3 a row past the forecast of 0, under the cap, with its cause: task-add --born own exits 0 and the row is born" \
  "0|1" "$RC|$(cg_born T9)"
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
# that is no newer than the red, or one at a head that holds neither the landing nor the red, clears it (RP-2).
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
rp_whole_red() { rp_ev "verdict|row=$1|commit=$2|suite=e.test.sh|result=red|log=-|whole=$3"; }    # <row> <commit> <whole head>
rp_land() { rp_ev "published|row=$1|commit=$2|kind=land|by=-|why=-"; }
rp_full_green() { rp_ev "verdict|row=regression|commit=$1|suite=a.test.sh|result=green|log=-|admitted=-|width=-|kind=regression"; }
rp_fixed() { bash -c '. "$1" && proof_fixed "$2" "$3"' _ "$S46_LIB" "$PRP" "$RRP" | awk -F'\t' '{ printf "%s%s=%s", s, $2, $3; s = " " }'; }
rp_green T11 "$RP_C1"; rp_land T11 "$RP_C1"; seal_fixture "$PRP" "$RP_LOG"
expect_eq "RP-0 precondition: six rows are born of the review, and T11, with a green and no red, reads fixed at its green" "6|T11=$RP_C1" \
  "$(/usr/bin/grep -c '|ev=born|row=T[0-9]*|reason=review' "$RP_LOG")|$(rp_fixed)"
# T6 is repaired by its own later green; T7 never is; T8 is repaired by a landing with no result of its own, then a full run; T9's red is newer than the full run's head; T10 landed past the full run's head.
rp_green T6 "$RP_C1"; rp_land T6 "$RP_C1"; rp_whole_red T6 "$RP_C1" "$RP_C2"
rp_green T7 "$RP_C1"; rp_land T7 "$RP_C1"; rp_whole_red T7 "$RP_C1" "$RP_C2"
rp_green T8 "$RP_C1"; rp_land T8 "$RP_C1"; rp_whole_red T8 "$RP_C1" "$RP_C2"; rp_land T8 "$RP_C3"
rp_green T9 "$RP_C1"; rp_land T9 "$RP_C1"; rp_whole_red T9 "$RP_C1" "$RP_C5"
rp_green T10 "$RP_C1"; rp_whole_red T10 "$RP_C1" "$RP_C2"; rp_land T10 "$RP_C5"
rp_green T6 "$RP_C3"; rp_land T6 "$RP_C3"
seal_fixture "$PRP" "$RP_LOG"
expect_eq "RP-1 every row has a red, T6 a newer green of its own, and no full run is green: only T6 reads fixed, at its repair (T11 as before)" "T6=$RP_C3 T11=$RP_C1" "$(rp_fixed)"
rp_full_green "$RP_C4"; seal_fixture "$PRP" "$RP_LOG"
expect_eq "RP-2 a full run green at a head holding T8's landing and the red it answers reads T7 and T8 fixed, T6 as before; T9 (a red past that head) and T10 (a landing past it) stay" \
  "T6=$RP_C3 T7=$RP_C1 T8=$RP_C3 T11=$RP_C1" "$(rp_fixed)"
POKE_BOUND="$RP_BOUND_WAS"

finish
