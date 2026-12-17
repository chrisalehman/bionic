#!/bin/bash
# Tests for hooks/session-poker.sh — shard 6: §SEV, §FLAG-FINDING, §NO-DEBT, §LINE-TELL, §COPIED-LOG, §REPLY-SEQ, §BRIEF-PINS,
# §AMEND-NARROW, §REVIEW-FILES, §RED-ROUTE. Shard 6; the suite's design is in tests/session-poker.test.sh's header.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
for l in bound-marker roster-row swept-marker live-answer regression-fixture plan-fixture run-log; do . "$(dirname "$0")/lib/$l.sh"; done

# W2_POKER_UNDER_TEST=/tmp/mutant.sh runs the suite against a mutated copy.
POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"

S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
. "$(dirname "$0")/session-poker.prelude.sh"
verb_said() { [ "$RC" = 0 ] || printf '      the verb said: %s\n' "${1-$OUT}" | head -4; }

section "§SEV §FACT-rate §FACT-table §FACT-derive §FACT-shown §FACT-old §CUR8-sev: a reading pushed the severity scale carries each finding's severity and reach, and the tool derives the priority and the verdict (wave-28 T15; REQ-8 AC-8.1, AC-8.3, AC-8.4, AC-8.5, AC-8.6, AC-8.8; D19)"
# With `severity` in the reader row's `pushed=`, `proof-add review` requires `findings: <n>`, that many `finding:` lines,
# and a `shown:` line for each finding the table sends to fix. A reader's rating is final (an `unsure:` line is read by
# nothing), the result is derived, and a differing `result:` or a `priority:` the table does not give is refused. A
# reader with no `severity` push registers as before.
SEV_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
SEV_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
RSEV="$(make_repo sev-fact)"; ( cd "$RSEV" && git commit -q --allow-empty -m init )
SEV_B="$(git -C "$RSEV" rev-parse HEAD)"
PSEV="$(s42_plan "$RSEV" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${SEV_B:0:8}
  branch: wave/01-fixture")"
s42_builds_landed "$PSEV"
git -C "$RSEV" worktree add -q -b wave/01-fixture "$RSEV/.worktrees/01-fixture" "$SEV_B" >/dev/null 2>&1
SEV_WT="$RSEV/.worktrees/01-fixture"
SEV_C1="$(s57_commit "$SEV_WT" lib/a.sh C1)"
SEV_DIR="$RSEV/.bionic/docs/record/wave-01-fixture"
SEV_RECS="r-ok r-nosev r-noreach r-s5 r-maybe r-count r-none r-twice r-where r-pri-bad r-pri-ok
t-S1-on t-S1-off t-S2-on t-S2-off t-S3-on t-S3-off t-S4-on t-S4-off
d-fix-flag d-defer-fail d-none-flag d-none-pass sh-dash sh-noshown sh-unsure sh-defer-unsure f-said c-fix c-later
r-said-none r-said-twice s-nosaid s-nofix s-said"
sev_files() { local o="" n; for n in $1; do o="${o:+$o,}.bionic/docs/record/wave-01-fixture/$n.md"; done; printf '%s' "$o"; }
SEV_RS="$(roster_of "$RSEV")"; new_roster "$RSEV"
roster_row_fixture session="$SID" name=implementor agent_id=a-implementor subagent_type=implementor >> "$SEV_RS"
printf '%s|questions=adversarial|pushed=checks-adversarial,severity\n' \
  "$(roster_row_fixture session="$SID" name=sev-crit agent_id=a-sev-crit subagent_type=bionic:critic files="$(sev_files "$SEV_RECS")")" >> "$SEV_RS"
printf '%s|questions=adversarial\n' \
  "$(roster_row_fixture session="$SID" name=old-crit agent_id=a-old-crit subagent_type=bionic:critic files="$(sev_files "o-fail o-findings")")" >> "$SEV_RS"
printf '%s|questions=adversarial|pushed=checks-adversarial\n' \
  "$(roster_row_fixture session="$SID" name=nosev-crit agent_id=a-nosev-crit subagent_type=bionic:critic files="$(sev_files "o-nopush")")" >> "$SEV_RS"
sev_rec() {
  local f="$SEV_DIR/$1.md" r="$2" l; shift 2
  { printf '# reading\n\nreviewed: %s..%s\nquestion: %s\nresult: %s\nscope: piece\n' "${SEV_B:0:10}" "$SEV_C1" "${SEV_Q:-adversarial}" "$r"
    for l in "$@"; do printf '%s\n' "$l"; done
    printf '\nwhat the reader found\n'; } > "$f"
}
sev_add() {
  poke "$RSEV" proof-add review "record/wave-01-fixture/$1.md" --question "${SEV_Q:-adversarial}" --reader "${2:-sev-crit}"
}
sev_last() { s46_proved "$PSEV" | tail -1; }
sev_lines() { bash -c '. "$1"; proof_findings_standing "$2"' _ "$SEV_LIB" "$PSEV" 2>/dev/null | awk '$4 == "defer"'; }  # the standing deferrals, rated
sev_defs() { /usr/bin/grep -c '|ev=finding|.*|to=deferred|' "$(plan_fixture_log "$PSEV")"; }  # the deferral events in the run's log
expect_regex "SEV-0 precondition: the working branch's head is C1, a 40-hex commit" '^[0-9a-f]{40}$' "$SEV_C1"
expect_eq "SEV-0b precondition: the reader's row carries the pushed key, read by key" "checks-adversarial,severity" \
  "$(/usr/bin/grep -F '|name=sev-crit|' "$SEV_RS" | tr '|' '\n' | sed -n 's/^pushed=//p')"
s34_gate "$RSEV"
expect_eq "SEV-0c precondition: the fixture's run at 15 is admitted by the real commit gate" "0" "$GATE_RC"
[ "$GATE_RC" = 0 ] || printf '      the gate said: %s\n' "$GATE_ERR" | head -6

sev_pushed() {
  bash -c '. "$1"; proof_pushed_severity "$2"; echo "$?"' _ "$SEV_LIB" "$1" 2>/dev/null
}
expect_eq "SEV-push1 a list naming severity: pushed" "0" "$(sev_pushed checks-adversarial,severity)"
expect_eq "SEV-push1b …the three-entry list the recorder writes for a reader of both code questions: pushed" "0" \
  "$(sev_pushed checks-adversarial,checks-structure,severity)"
expect_eq "SEV-push2 …a list without severity (an evidence reader's): not pushed" "1" "$(sev_pushed checks-evidence)"
expect_eq "SEV-push3 …no key on the row (1.12.0's): not pushed" "1" "$(sev_pushed '')"
expect_eq "SEV-push5 …a name that only contains the word is not it" "1" "$(sev_pushed severity-old)"

RSEVA="$(make_repo sev-amend)"; new_roster "$RSEVA"
s30_row "$RSEVA" subagent_type=bionic:critic suites_allowed=none questions=adversarial
awk -v k='|pushed=checks-adversarial,severity' '{ l[NR] = $0 } END { for (i = 1; i <= NR; i++) print l[i] (i == NR ? k : "") }' \
  "$(roster_of "$RSEVA")" > "$TMPROOT/sev-amend-roster" && cat "$TMPROOT/sev-amend-roster" > "$(roster_of "$RSEVA")"
expect_eq "SEV-copy0 precondition: the reader's row carries pushed=, read by key" "checks-adversarial,severity" \
  "$(s30_field "$(s30_last "$RSEVA")" pushed)"
poke "$RSEVA" amend w1 --files+ lib/z.sh --reason 'one more file'
expect_eq "SEV-copy the amended reader row carries pushed= from the row it copied (exit 0)" "0|checks-adversarial,severity" \
  "$RC|$(s30_field "$(s30_last "$RSEVA")" pushed)"
expect_eq "SEV-copy2 …beside its questions= (the copy the AMEND-Q rows pin)" "adversarial" "$(s30_field "$(s30_last "$RSEVA")" questions)"
poke "$RSEVA" extend w1 'more to read'
expect_eq "SEV-copy3 extend's row carries pushed= too (exit 0)" "0|checks-adversarial,severity" \
  "$RC|$(s30_field "$(s30_last "$RSEVA")" pushed)"

sev_pri() { bash -c '. "$1"; proof_priority "$2" "$3"; echo " rc=$?"' _ "$SEV_LIB" "$1" "$2" 2>/dev/null; }
SEV_CELLS="S1:on:fix S1:off:fix S2:on:fix S2:off:defer S3:on:defer S3:off:note S4:on:note S4:off:note"
for c in $SEV_CELLS; do
  IFS=: read -r s r p <<EOF
$c
EOF
  expect_eq "SEV-pri $s $r gives $p" "$p rc=0" "$(sev_pri "$s" "$r")"
done
expect_eq "SEV-pri-x a severity outside the set has no cell (exit 1)" " rc=1" "$(sev_pri S5 on)"
expect_eq "SEV-pri-y …nor a reach outside the set" " rc=1" "$(sev_pri S2 maybe)"

sev_rec r-ok flag "findings: 1" "finding: 1 S3 off lib/a.sh:3 a message misnames the flag"
s42_snap "$RSEV" "$PSEV"; sev_add r-ok
expect_eq "SEV-rate0 §FACT-rate a pushed reader's record with one rated finding registers (exit 0)" "0" "$RC"
expect_regex "SEV-rate0b …its proof line carries the result the finding derives" "evidence=record/wave-01-fixture/r-ok.md question=adversarial reader=sev-crit result=flag scope=piece$" "$(sev_last)"
sev_rec r-nosev flag "findings: 1" "finding: 1 off lib/a.sh:3 no severity"
sev_rec r-noreach flag "findings: 1" "finding: 1 S3 lib/a.sh:3 no reach"
sev_rec r-s5 flag "findings: 1" "finding: 1 S5 off lib/a.sh:3 a fifth severity"
sev_rec r-maybe flag "findings: 1" "finding: 1 S3 maybe lib/a.sh:3 a third reach"
sev_rec r-count flag "findings: 2" "finding: 1 S3 off lib/a.sh:3 one of two"
sev_rec r-none fail
sev_rec r-twice flag "findings: 2" "finding: 1 S3 off lib/a.sh:3 one" "finding: 1 S4 off - again"
sev_rec r-where flag "findings: 1" "finding: 1 S3 off lib/a.sh a path with no line"
sev_rec r-said-none flag "findings: 1" "finding: 1 S3 off lib/a.sh:3 one" "sentence: 2 a sentence for no finding"
sev_rec r-said-twice flag "findings: 1" "finding: 1 S3 off lib/a.sh:3 one" "sentence: 1 the first way to say it" "sentence: 1 the second"
# Each case is <file>@<what it lacks>@<what the refusal says>.
for c in "r-nosev@no severity@rates finding 1 'off'" "r-noreach@no reach@the reach 'lib/a.sh:3'" \
         "r-s5@a severity outside S1 to S4@rates finding 1 'S5'" "r-maybe@a reach outside on and off@the reach 'maybe'" \
         "r-count@a count that differs from its lines@says findings: 2 but holds 1 finding: lines" \
         "r-none@no findings: line at all@carries no findings: <n> line" "r-twice@a finding numbered twice@gives finding 1 twice" \
         "r-where@a location that is neither path:line nor -@names 'lib/a.sh' where finding 1 takes" \
         "r-said-none@a sentence: line naming no finding@has a sentence: line for finding 2, which it does not hold" \
         "r-said-twice@two sentence: lines for one finding@gives finding 1 two sentence: lines"; do
  f="${c%%@*}"; rest="${c#*@}"; why="${rest%%@*}"; want="${rest#*@}"
  s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "SEV-rate §FACT-rate AC-8.1 a pushed reader's record with $why ($f)" 1 "$PSEV"
  expect_contains "SEV-rate …$f says why" "$want" "$OUT"
done

for c in $SEV_CELLS; do
  IFS=: read -r s r p <<EOF
$c
EOF
  case "$p" in
    fix)   sev_rec "t-$s-$r" fail "findings: 1" "finding: 1 $s $r lib/a.sh:7 the $s $r cell" "shown: 1 bash lib/a.sh --cell" "sentence: 1 the $s $r cell fails you" ; want=fail ;;
    defer) sev_rec "t-$s-$r" flag "findings: 1" "finding: 1 $s $r - the $s $r cell" "sentence: 1 the $s $r cell fails you" ; want=flag ;;
    *)     sev_rec "t-$s-$r" flag "findings: 1" "finding: 1 $s $r - the $s $r cell" ; want=flag ;;
  esac
  sev_add "t-$s-$r"
  expect_eq "SEV-table §FACT-table AC-8.3 $s $r registers (exit 0)" "0" "$RC"
  expect_regex "SEV-table …$s $r: the proof line says result=$want" "evidence=record/wave-01-fixture/t-$s-$r.md .* result=$want scope=piece$" "$(sev_last)"
  sevd="$(sev_lines | /usr/bin/grep "^record/wave-01-fixture/t-$s-$r.md#1 ")"
  case "$p" in
    defer) expect_eq "SEV-table …$s $r: one deferral, read back whole" \
             "record/wave-01-fixture/t-$s-$r.md#1 $s $r defer \"the $s $r cell\"" "$sevd" ;;
    *)     expect_eq "SEV-table …$s $r ($p): no deferral (beside the S2 off and S3 on rows that append one)" "" "$sevd" ;;
  esac
done
sev_rec r-pri-bad flag "findings: 1" "finding: 1 S2 off - written as fix" "priority: 1 fix" "sentence: 1 a side path fails"
s42_snap "$RSEV" "$PSEV"; sev_add r-pri-bad
s42_unchanged "SEV-table3 §FACT-table AC-8.3 a record that writes a priority the table does not give (S2 off as fix)" 1 "$PSEV"
sev_rec r-pri-ok flag "findings: 1" "finding: 1 S2 off - written as the table writes it" "priority: 1 defer" "sentence: 1 a side path fails"
sev_add r-pri-ok
expect_eq "SEV-table4 …and one that writes the table's own priority registers (exit 0)" "0" "$RC"

sev_rec s-nosaid flag "findings: 2" "finding: 1 S3 on - a side path breaks" "finding: 2 S4 off - a typo"
sev_rec s-nofix fail "findings: 1" "finding: 1 S1 on lib/a.sh:2 data lost" "shown: 1 bash lib/a.sh --lose"
for f in s-nosaid s-nofix; do
  cp "$(plan_fixture_log "$PSEV")" "$TMPROOT/sev-said-log"; s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "SEV-sentence a finding the table sends to fix or defer with no sentence: line ($f)" 1 "$PSEV"
  expect_true "SEV-sentence …$f leaves the run's log as it was" cmp -s "$TMPROOT/sev-said-log" "$(plan_fixture_log "$PSEV")"
  expect_contains "SEV-sentence …$f names the finding and the line it lacks" "finding 1 of record/wave-01-fixture/$f.md carries no sentence: line" "$OUT"
  [ "$f" != s-nosaid ] || SEV_NOSAID_OUT="$OUT"
done
expect_absent "SEV-sentence2 …and never names the note beside the deferral" "finding 2 of" "$SEV_NOSAID_OUT"
sev_rec s-said flag "findings: 2" "finding: 1 S3 on - a side path breaks" "finding: 2 S4 off - a typo" "sentence: 1 A side path stops working for you."
sev_add s-said
expect_eq "SEV-sentence3 the same record with its deferral's sentence registers (exit 0), the note beside it carrying none" "0" "$RC"
expect_eq "SEV-sentence4 proof_findings gives each sentence as the eighth field, none for the note" "1	A side path stops working for you.|2	" \
  "$(bash -c '. "$1"; proof_findings "$2"' _ "$SEV_LIB" "$SEV_DIR/s-said.md" | awk -F'\t' '{ print $1 "\t" $8 }' | paste -sd'|' -)"

sev_rec d-fix-flag flag "findings: 1" "finding: 1 S1 on lib/a.sh:2 data lost" "shown: 1 bash lib/a.sh --lose" "sentence: 1 your data is lost"
sev_rec d-defer-fail fail "findings: 1" "finding: 1 S2 off - a side path broken" "sentence: 1 a side path fails"
sev_rec d-none-flag flag "findings: 0"
for c in "d-fix-flag@a finding to fix beside result: flag@its findings give fail" \
         "d-defer-fail@no finding to fix beside result: fail@its findings give flag" \
         "d-none-flag@no finding at all beside result: flag@its findings give pass"; do
  f="${c%%@*}"; rest="${c#*@}"; why="${rest%%@*}"; want="${rest#*@}"
  s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "SEV-derive §FACT-derive AC-8.4 $why ($f)" 1 "$PSEV"
  expect_contains "SEV-derive …$f names the derived result" "$want" "$OUT"
done
sev_rec d-none-pass pass "findings: 0"
sev_add d-none-pass
expect_eq "SEV-derive2 …findings: 0 beside result: pass registers (exit 0)" "0" "$RC"
expect_regex "SEV-derive3 …and the derived result is the one on the proof line" "evidence=record/wave-01-fixture/d-none-pass.md .* result=pass scope=piece$" "$(sev_last)"

sev_read() {
  bash -c '. "$1"; proof_reading "$2" adversarial "" 1; echo " rc=$?"' _ "$1" "$2" 2>/dev/null
}
SEV_MUT="$(mktemp -d "$TMPROOT/sev-mut.XXXXXX")"
sed 's/S2:off=defer/S2:off=fix/' "$SEV_LIB" > "$SEV_MUT/cell.sh"
sed 's/\[ "\$rr" = "\$worst" \]/true/' "$SEV_LIB" > "$SEV_MUT/result.sh"
expect_eq "SEV-mut0 the cell mutant differs from the library in one line" "1" "$(diff "$SEV_LIB" "$SEV_MUT/cell.sh" | /usr/bin/grep -c '^>')"
expect_eq "SEV-mut0b the result mutant differs in one line" "1" "$(diff "$SEV_LIB" "$SEV_MUT/result.sh" | /usr/bin/grep -c '^>')"
expect_regex "SEV-mut1 the library reads the S2 off record as flag" "^flag piece [0-9a-f]+ rc=0$" "$(sev_read "$SEV_LIB" "$SEV_DIR/t-S2-off.md")"
expect_regex "SEV-mut1b the cell mutant runs: it reads the S3 on record as flag too" "^flag piece [0-9a-f]+ rc=0$" "$(sev_read "$SEV_MUT/cell.sh" "$SEV_DIR/t-S3-on.md")"
expect_contains "SEV-mut1c …and with S2 off flipped to fix, the S2 off record is refused as a fix shown nowhere, so §FACT-table goes red on the flip" \
  "sends finding 1 (S2 off) to fix" "$(sev_read "$SEV_MUT/cell.sh" "$SEV_DIR/t-S2-off.md")"
expect_contains "SEV-mut2 the library refuses a finding to fix beside result: flag" "its findings give fail" "$(sev_read "$SEV_LIB" "$SEV_DIR/d-fix-flag.md")"
expect_regex "SEV-mut2b the result mutant runs, and admits that record as flag: §FACT-derive goes red without the refusal" \
  "^flag piece [0-9a-f]+ rc=0$" "$(sev_read "$SEV_MUT/result.sh" "$SEV_DIR/d-fix-flag.md")"

SEV_CK="${BIONIC_HOOKS_DIR}/../payload/context/checks-structure.md"
SEV_IDS="$(awk '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s); print s }' "$SEV_CK" 2>/dev/null)"
sev_st() {
  local f="$SEV_DIR/$1.md" r="$2" a="$3" i n=0 l; shift 3
  { printf '# reading\n\nreviewed: %s..%s\nquestion: structure\nresult: %s\nscope: piece\n' "${SEV_B:0:10}" "$SEV_C1" "$r"
    for i in $SEV_IDS; do n=$((n + 1)); if [ "$n" = 1 ]; then printf 'check: %s %s the reason\n' "$i" "$a"; else printf 'check: %s PASS nothing\n' "$i"; fi; done
    for l in "$@"; do printf '%s\n' "$l"; done; } > "$f"
}
sev_stread() { bash -c '. "$1"; proof_reading "$2" structure "$3" 1; echo " rc=$?"' _ "$SEV_LIB" "$SEV_DIR/$1.md" "$SEV_CK" 2>/dev/null; }
sev_st st-agree fail FAIL "findings: 1" "finding: 1 S2 on lib/a.sh:5 the core path is wrong" "shown: 1 bash lib/a.sh" "sentence: 1 the main path gives a wrong answer"
expect_regex "SEV-st1 a FAIL check beside a finding to fix agrees: the reading reads as fail" "^fail piece [0-9a-f]+ rc=0$" "$(sev_stread st-agree)"
sev_st st-failcheck fail FAIL "findings: 1" "finding: 1 S3 on - only a side path" "sentence: 1 a side path fails"
SEV_OUT="$(sev_stread st-failcheck)"
expect_eq "SEV-st2b …in one line" "1" "$(printf '%s\n' "$SEV_OUT" | wc -l | tr -d ' ')"
sev_st st-fixflag fail FLAG "findings: 1" "finding: 1 S1 off lib/a.sh:6 data lost" "shown: 1 bash lib/a.sh --lose" "sentence: 1 your data is lost"
sev_st st-flagagree flag FLAG "findings: 1" "finding: 1 S3 on - only a side path" "sentence: 1 a side path fails"
expect_regex "SEV-st4 control: a FLAG check beside a deferral reads as flag" "^flag piece [0-9a-f]+ rc=0$" "$(sev_stread st-flagagree)"

sev_rec sh-dash fail "findings: 1" "finding: 1 S2 on - no place named" "shown: 1 bash lib/a.sh" "sentence: 1 the main path fails"
sev_rec sh-noshown fail "findings: 1" "finding: 1 S2 on lib/a.sh:4 no command" "sentence: 1 the main path fails"
for f in sh-dash sh-noshown; do
  s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "SEV-shown §FACT-shown AC-8.6 a finding to fix with no file, line and command ($f)" 1 "$PSEV"
done
sev_rec sh-unsure fail "findings: 1" "finding: 1 S1 off - cannot run it here" "unsure: 1 the race needs two machines" "sentence: 1 two runs at once lose data"
s42_snap "$RSEV" "$PSEV"; sev_add sh-unsure
s42_unchanged "SEV-shown2 §FINAL-RATING a finding to fix carrying only an unsure: line (sh-unsure)" 1 "$PSEV"
expect_contains "SEV-shown3 …is refused as a fix shown nowhere, naming the line to write" "write its <path>:<line> and shown: 1 <command>" "$OUT"
expect_absent "SEV-shown3b …and the refusal offers no unsure: line" "unsure:" "$OUT"
sev_rec sh-defer-unsure flag "findings: 2" 'finding: 1 S3 on - a "quoted" word wrong' "unsure: 1 which platforms" "sentence: 1 a word you read is wrong" "finding: 2 S4 on - a typo"
sev_add sh-defer-unsure
SEV_DEFER_OUT="$OUT"; SEV_DEFER_RC="$RC"
expect_eq "SEV-shown4 a finding the table defers, beside an unsure: line, appends its deferral alone; a note appends none" \
  "record/wave-01-fixture/sh-defer-unsure.md#1 S3 on defer \"a 'quoted' word wrong\"" \
  "$(sev_lines | /usr/bin/grep -F 'record/wave-01-fixture/sh-defer-unsure.md#' | paste -sd'|' -)"
expect_eq "SEV-shown6 …and no check: line names it" "0" "$(/usr/bin/grep -c '^check: record/wave-01-fixture/sh-defer-unsure.md#' "$PSEV")"
# A deferral asks for its sentence at its birth: the registration names each finding it defers with no Known-limits
# sentence, and the command that states one, and exits 0; a finding whose sentence the run already holds is not named.
sev_said() {
  printf '%s\n' "$1" | /usr/bin/grep -F "proof-add — $2 is deferred with no Known-limits sentence: bash /" \
    | /usr/bin/grep -cF "/session-poker.sh finding-move $2 stated '<its sentence>'"
}
expect_eq "SEV-said §FACT a review deferring a finding with no sentence registers (exit 0) and names it with the command to state it" \
  "0|1" "$SEV_DEFER_RC|$(sev_said "$SEV_DEFER_OUT" record/wave-01-fixture/sh-defer-unsure.md#1)"
expect_eq "SEV-said2 …the finding the table notes is not named" "1|0" \
  "$(sev_said "$SEV_DEFER_OUT" record/wave-01-fixture/sh-defer-unsure.md#1)|$(printf '%s\n' "$SEV_DEFER_OUT" | /usr/bin/grep -c 'sh-defer-unsure.md#2 is deferred')"
printf 'run/v1|ev=finding|ref=record/wave-01-fixture/f-said.md#1|stated=A limit already said.|by='"$GIT_AUTHOR_NAME"'|at=2026-10-04T00:20:00Z\n' >> "$(plan_fixture_log "$PSEV")"; seal_fixture "$PSEV" "$(plan_fixture_log "$PSEV")"
sev_rec f-said flag "findings: 2" "finding: 1 S3 on - the first deferral" "finding: 2 S2 off - the second deferral" "sentence: 1 the first limit" "sentence: 2 the second limit"
sev_add f-said
expect_eq "SEV-said3 …a deferral whose sentence the run already holds is not named, and its unstated sibling is" "0|0|1" \
  "$RC|$(sev_said "$OUT" record/wave-01-fixture/f-said.md#1)|$(sev_said "$OUT" record/wave-01-fixture/f-said.md#2)"

# An evidence reader the recorder places is pushed the severity scale, so its record is rated like any review's.
printf '%s|questions=evidence\n' "$(roster_row_fixture session="$SID" name=sev-aud agent_id=a-sev-aud subagent_type=bionic:auditor \
  files="$(sev_files "e-ok e-nosaid")")" >> "$SEV_RS"
jq -n --arg s "$SID" --arg c "$RSEV" '{session_id:$s, transcript_path:"/x.jsonl", cwd:$c, agent_id:"a-sev-aud", agent_type:"bionic:auditor", hook_event_name:"SubagentStart"}' \
  | ( cd "$RSEV" && env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "${BIONIC_HOOKS_DIR}/execution-recorder.sh" >/dev/null 2>&1 )
SEV_Q=evidence
sev_rec e-nosaid flag "findings: 1" "finding: 1 S3 on - a side path breaks"
s42_snap "$RSEV" "$PSEV"; sev_add e-nosaid sev-aud
s42_unchanged "(sev9b) an evidence deferral with no sentence: line is refused" 1 "$PSEV"
expect_contains "(sev9b) …naming the finding" "finding 1 of record/wave-01-fixture/e-nosaid.md carries no sentence: line" "$OUT"
sev_rec e-ok flag "findings: 1" "finding: 1 S3 on - a side path breaks" "sentence: 1 A side path stops working for you."
sev_add e-ok sev-aud; SEV_RC9="$RC"; SEV_E9="record/wave-01-fixture/e-ok.md#1"; SEV_Q=""
poke "$RSEV" finding-move "$SEV_E9" stated "A side path stops working for you."
expect_eq "(sev9) to=deferred with its sentence, the one known-limits-part prints" "0|1|A side path stops working for you.|1" \
  "$SEV_RC9|$(/usr/bin/grep -c "|ev=finding|ref=$SEV_E9|.*|to=deferred|" "$(plan_fixture_log "$PSEV")")|$(bash -c '. "$1"; proof_finding_stated "$2" "$3"' _ "$SEV_LIB" "$PSEV" "$SEV_E9")|$(sev_lines | /usr/bin/grep -c "^$SEV_E9 ")"

SEV_OWED="$(sev_lines)"
expect_contains "SEV-owed the standing findings print the newest pass's deferral with the table's priority" \
  'record/wave-01-fixture/f-said.md#2 S2 off defer "the second deferral"' "$SEV_OWED"
expect_contains "SEV-owed2 …and a deferral of a pass a newer one replaced, unrestated and unsettled, still stands" \
  "record/wave-01-fixture/sh-defer-unsure.md#1 S3 on defer" "$SEV_OWED"
expect_eq "SEV-owed3 …each finding once" "1" \
  "$(printf '%s\n' "$SEV_OWED" | /usr/bin/grep -c 'f-said.md#1 ')"

sev_rec o-fail fail
sev_add o-fail old-crit
expect_eq "SEV-old §FACT-old AC-8.8 a record with a result and no findings, from a reader with no pushed= key, registers (exit 0)" "0" "$RC"
expect_regex "SEV-old2 …with its result as written" "evidence=record/wave-01-fixture/o-fail.md question=adversarial reader=old-crit result=fail scope=piece$" "$(sev_last)"
SEV_N="$(sev_defs)"
sev_rec o-findings fail "findings: 1" "finding: 1 S4 off - finding lines the old reading ignores"
sev_add o-findings old-crit
expect_eq "SEV-old3 …finding lines in such a record are ignored: it registers (exit 0)" "0" "$RC"
expect_regex "SEV-old4 …with result: fail as written, though S4 off alone would derive flag" "o-findings.md .* result=fail scope=piece$" "$(sev_last)"
expect_eq "SEV-old5 …and appends no deferral (the count of deferral events stands at $SEV_N, beside the ones SEV-table appended)" \
  "$SEV_N|yes" "$(sev_defs)|$([ "${SEV_N:-0}" -gt 0 ] && echo yes)"
sev_rec o-nopush fail
sev_add o-nopush nosev-crit
expect_eq "SEV-old6 a reader whose pushed= names other files, not severity, registers the old form too (exit 0)" "0" "$RC"

printf '#!/bin/bash\necho "scan: entries=0 hits=0"\nexit 0\n' > "$TMPROOT/sev-check.sh"
cp "$RSEV/.bionic/config.yaml" "$TMPROOT/sev-config" 2>/dev/null || : > "$TMPROOT/sev-config"
printf 'release-check: bash %s\n' "$TMPROOT/sev-check.sh" >> "$RSEV/.bionic/config.yaml"
poke "$RSEV" release-check
expect_eq "SEV-rc release-check over a plan with rated findings exits 0" "0" "$RC"
cp "$TMPROOT/sev-config" "$RSEV/.bionic/config.yaml"

RSEVT="$(make_repo sev-tick)"; new_roster "$RSEVT"
PSEVT="$(s47_plan "$RSEVT" 2 \
  "| T1 | 4 | build | ready | implementor | — | 30 | REQ-x | payload/x.sh | pending | |")"
printf 'run/v1|ev=finding|ref=record/w/rev.md#2|severity=S2|reach=off|to=deferred|title=a side path|at=2026-10-04T00:30:00Z\n' >> "$(plan_fixture_log "$PSEVT")"
poke_pressure "$RSEVT" 8192 1.0 tick
expect_contains "SEV-tick the tick fills the ready row (the path it prints FINDING on)" "poker: FILL T1" "$OUT"

# The plan moves to current: 7 and every other fact is planted at C1; the adversarial piece fact is a reading registered
# through the verb, so the judge reads the result the findings derived.
sev_put() { sp_fact "$PSEV" "$1"; }
sev_fact() {
  sev_put "$(bash -c '. "$1" && proof_line "$2" "$3" 2026-10-06T12:00:00Z "$4" "$5" w-read pass "$6"' \
    _ "$SEV_LIB" "$1" "$SEV_C1" "record/wave-01-fixture/planted-$2-$3.md" "$2" "$3")"
}
sev_cur() { bash -c '. "$1" && proof_step_event "$2" "$3"' _ "$SEV_LIB" "$PSEV" "$1"; }
sp4_rule_rows() {
  if /usr/bin/grep -q '^canonical_sdlc_version: 15$' "$1"; then
    bash -c '. "$1" && proof_event "$2" kind=review "head=$3" evidence=record/wave-01-fixture/audit.md question=evidence reader=w-aud result=pass scope=piece' \
      _ "$S46_LIB" "$1" "$2"; return
  fi
  sed -E '/^\| AC-/ s/[|][^|]*[|]$/| CONFIRMED |/' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}
sev_put "$(bash -c '. "$1" && proof_line regression "$2" 2026-10-06T12:00:00Z record/wave-01-fixture/floor.log' _ "$SEV_LIB" "$SEV_C1")"
sev_fact review evidence piece; sev_fact review structure piece; sev_fact review structure whole; sev_fact review adversarial whole
sev_rec c-fix fail "findings: 2" "finding: 1 S2 on lib/a.sh:9 the core path gives a wrong answer" "shown: 1 bash lib/a.sh --core" "sentence: 1 the main path gives a wrong answer" \
  "finding: 2 S4 off - a comment misstates it"
sev_add c-fix
expect_eq "SEV-cur0 a reading with a finding to fix registers, result=fail derived (exit 0)" "0|fail" \
  "$RC|$(sev_last | sed -n 's/.* result=\([a-z]*\) .*/\1/p')"
sev_cur 7; s42_snap "$RSEV" "$PSEV"
poke "$RSEV" current 8
s42_unchanged "SEV-cur §CUR8-sev AC-8.5 the newest adversarial fact holds a finding to fix: current 8" 1 "$PSEV"
expect_contains "SEV-cur2 …naming that reading failing" \
  "$(printf 'review\tadversarial\tbionic:critic\tpiece\tfailing\trecord/wave-01-fixture/c-fix.md')" "$OUT"
# A failing reading's registration opens `waive:<question>`, the key the waive verb closes; a refusal keeps its one open
# round, the waive verb closes it, a refusal after the waiver is taken back opens none, and once the question holds,
# current 8 closes an item still open.
sev_owed() { ( cd "$RSEV" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && owed_list' _ "${SEV_LIB%/*}" ) 2>/dev/null; }
sev_store() { ( cd "$RSEV" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && owed_lines' _ "${SEV_LIB%/*}" ) 2>/dev/null; }
SEV_WKEYS="$(sev_owed | cut -f1)"
expect_contains "AW-1 T35 AC-2.2 the refusal on a failing question opens waive:<question>, the waive verb's key" \
  "waive:adversarial" "$SEV_WKEYS"
expect_absent "AW-1a …and none for the questions that hold (same reader)" "waive:evidence" "$SEV_WKEYS"
expect_contains "AW-1b …the item the first failing reading's registration opened, which the refusal keeps" \
  "proof-add: the adversarial review record/wave-01-fixture/" "$(sev_owed | awk -F'\t' '$1 == "waive:adversarial" { print $4 }')"
SEV_AW="$(sev_store | /usr/bin/grep "|key=waive:adversarial|")"; poke "$RSEV" current 8
expect_eq "AW-2 a second refusal on the same failing question opens nothing new: one open round, the key's rounds unchanged" "1|1|same" \
  "$RC|$(sev_store | /usr/bin/grep -c '|key=waive:adversarial|state=open|')|$([ "$(sev_store | /usr/bin/grep '|key=waive:adversarial|')" = "$SEV_AW" ] && echo same)"
SAID_AT=2099-01-01T00:00:00.000Z said_as typed "$RSEV" waive; CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RSEV" waive adversarial
expect_eq "AW-3 the waive verb records the person's answer to the ask the refusal opened (exit 0)" "0" "$RC"
verb_said
expect_contains "AW-3a …and closes the item it answers" "|key=waive:adversarial|state=closed|by=waive|" "$(sev_store)"
# The waiver taken back where it stands: no verb takes one back, so its event comes out of the run's log by hand.
AW_LOG="$(run_log "$PSEV")"
/usr/bin/grep -v '^run/v1|ev=waiver|question=adversarial|' "$AW_LOG" > "$TMPROOT/aw-log"; cat "$TMPROOT/aw-log" > "$AW_LOG"; seal_fixture "$PSEV" "$AW_LOG"
poke "$RSEV" current 8
expect_eq "AW-4 the waiver taken back out of the run's log, the refused advance opens no item (AW-1's reader)" "1|" \
  "$RC|$(sev_owed | cut -f1 | /usr/bin/grep '^waive:')"
sev_cur 4
sev_rec c-later flag "findings: 2" "finding: 1 S2 off - a side path still wrong" "sentence: 1 a side path fails" "finding: 2 S4 off - a comment misstates it"
sev_add c-later
expect_eq "SEV-cur3 a later pass over the fix, holding only a deferral and a note, registers as flag (exit 0)" "0|flag" \
  "$RC|$(sev_last | sed -n 's/.* result=\([a-z]*\) .*/\1/p')"
sev_cur 7
sp4_rule_rows "$PSEV" "$SEV_C1"
( cd "$RSEV" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && owed_open waive:adversarial "waiver: adversarial" planted' _ "${SEV_LIB%/*}" ) >/dev/null 2>&1
poke "$RSEV" current 8
expect_eq "SEV-cur4 §CUR8-sev …and current 8 is admitted on it: deferrals and notes do not hold the step" "0|n=8" \
  "$RC|$(bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$PSEV" step | head -1)"
expect_contains "AW-5 T35 once the question holds again, current 8 closes its waiver item" \
  "|key=waive:adversarial|state=closed|by=no longer failing|" "$(sev_store)"
expect_eq "AW-5a …and no waiver item is left open" "" "$(sev_owed | cut -f1 | /usr/bin/grep '^waive:')"
# The tick's backstop opens `ruling:<id>` for a ruling a writer ended unread; showing it closes it at once, in the run's
# register when the session is bound to a plan.
SEV_ROSTER="$(roster_of "$RSEV" "$SID")"
SEV_RL="${S46_LIB%/*}"
SEV_RID="$( ( . "$SEV_RL/roster.sh" && { [ -f "$SEV_ROSTER" ] || roster_header > "$SEV_ROSTER"; } && ruling_record "$SEV_ROSTER" w-ruled 'hold the line' 'cause=a writer asked' 'belongs=in the writer row' adds=0 ) )"
( cd "$RSEV" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && owed_open "ruling:$2" "ruling unread: $2" "poker: ruling unread"' _ "$SEV_RL" "$SEV_RID" ) >/dev/null 2>&1
expect_contains "RPC-1 the unread ruling's item is open on the session's ledger, in the run's register" "ruling:$SEV_RID" "$(sev_owed | cut -f1)"
( . "$SEV_RL/roster.sh" && ruling_stamp "$SEV_ROSTER" "$SEV_RID" w-ruled shown=1 by=ack ) >/dev/null 2>&1
expect_eq "RPC-2 …showing the ruling closes it at once: nothing left open for it" "" "$(sev_owed | cut -f1 | /usr/bin/grep "^ruling:$SEV_RID")"
expect_contains "RPC-3 …and the register keeps the item, closed" "|key=ruling:$SEV_RID|state=closed|by=ruling read|" "$(sev_store)"
SEV_REPO="$(cd "${BIONIC_HOOKS_DIR}/.." && pwd -P)"
SEV_PAGE="payload/context/checks-evidence.md"
sev_render() {
  local t="$TMPROOT/sev-render-$1" p
  for p in agents-src agents skills payload/commands payload/context payload/integrity payload/.claude-plugin payload/scripts/lib/plan-read.sh payload/scripts/lib/opinion.sh; do
    mkdir -p "$t/$(dirname "$p")" && cp -R "$SEV_REPO/$p" "$t/$(dirname "$p")/"
  done
  if [ "$1" = cut ]; then
    sed 's/ A criterion the person waived[^.]*\.//' "$t/agents-src/blocks/checks-evidence.md" > "$t/cut.md" \
      && cat "$t/cut.md" > "$t/agents-src/blocks/checks-evidence.md"
  fi
  ( cd "$t" && bash agents-src/render.sh >/dev/null 2>&1 ); echo "$?|$t/$SEV_PAGE"
}
sev_waive() { /usr/bin/grep -o 'A criterion the person waived[^.]*\.' "$1" 2>/dev/null; }
expect_contains "SEV-waive1 the auditor's page holds one sentence naming a waived criterion and result" "result" "$(sev_waive "$SEV_REPO/$SEV_PAGE")"
expect_eq "SEV-waive1b …and it is one sentence" "1" "$(sev_waive "$SEV_REPO/$SEV_PAGE" | wc -l | tr -d ' ')"
expect_contains "SEV-waive2 the page reads the row verdicts as the table walk reads, in its four words" \
  "| AC | verdict |" "$(cat "$SEV_REPO/$SEV_PAGE")"
expect_contains "SEV-waive2b …a table proof-add walk reads, WAIVED among its words" "WAIVED" \
  "$(/usr/bin/grep -F '| AC | verdict |' "$SEV_REPO/$SEV_PAGE")"
SEV_PLAIN="$(sev_render plain)"
expect_eq "SEV-waive3 the render leaves the page as committed (render exit 0, page identical)" "0|0" \
  "${SEV_PLAIN%%|*}|$(cmp -s "$SEV_REPO/$SEV_PAGE" "${SEV_PLAIN#*|}"; echo $?)"
SEV_CUT="$(sev_render cut)"
expect_eq "SEV-waive4 with the sentence cut from the block, the render runs and the page differs from the committed one" "0|1" \
  "${SEV_CUT%%|*}|$(cmp -s "$SEV_REPO/$SEV_PAGE" "${SEV_CUT#*|}"; echo $?)"
expect_eq "SEV-waive4b …and the sentence's extractor finds nothing in it" "" "$(sev_waive "${SEV_CUT#*|}")"
POKE_BOUND="$SEV_BOUND_WAS"

section "§FLAG-FINDING: a structure flag is a numbered finding rated on the harm table, and a debt: line is no line of a review's grammar"
# A duplication is rated S2 on, which the table sends to fix, so the reuse check that raises it answers FAIL beside it.
ff_rows() { bash -c '. "$1"; proof_findings "$2" | cut -f1-5 | tr "\t" " " | paste -sd"|" -' _ "$SEV_LIB" "$SEV_DIR/$1.md" 2>/dev/null; }
sev_st ff-dup fail FAIL "findings: 1" "finding: 1 S2 on lib/b.sh:2 tree_count is counted again beside lib/c.sh:5" \
  "shown: 1 grep -n tree_count lib/b.sh lib/c.sh" "sentence: 1 Two copies of the tree count can drift apart."
expect_regex "FF-1 a duplication rated S2 on beside a FAIL reuse check reads as fail" "^fail piece [0-9a-f]+ rc=0$" "$(sev_stread ff-dup)"
expect_eq "FF-1b …and its one row is finding 1, S2 on at its site, sent to fix" "1 S2 on lib/b.sh:2 fix" "$(ff_rows ff-dup)"
sev_st ff-mix flag FLAG "findings: 1" "finding: 1 S3 on lib/d.sh:1 a registry holds one scheme and has one caller" \
  "sentence: 1 A naming step you never vary costs a file to read." "debt: duplicate tree_count lib/b.sh:2, lib/c.sh:5"
expect_eq "FF-2 a record holding a finding and a debt: line rows the finding alone" "1 S3 on lib/d.sh:1 defer" "$(ff_rows ff-mix)"
sev_st ff-debt flag FLAG "findings: 0" "debt: duplicate tree_count lib/b.sh:2, lib/c.sh:5"
expect_contains "FF-3 a FLAG check whose flag is written only as a debt: line is refused: no finding gives the flag" \
  "its findings give pass" "$(sev_stread ff-debt)"

section "§NO-DEBT: the debt verb is gone: each of its subcommands is refused as an unknown verb and writes nothing"
ND_LOG="$(run_log "$PSEV")"; mkdir -p "${ND_LOG%/*}"
printf 'run/v1|ev=%s\n' 'debt|concept=tree_count|kind=duplicate|sites=lib/b.sh:2|raised-by=record/x.md|touches=1|at=2026-10-01T00:00:01Z' > "$ND_LOG"
cp "$ND_LOG" "$TMPROOT/nd-before"
for nd in 'add record/wave-01-fixture/r-ok.md' 'touched tree_count' 'burn tree_count T9' \
          'sites tree_count duplicate lib/b.sh:2' "adopt $TMPROOT/nd-before" 'list'; do
  # shellcheck disable=SC2086
  poke "$RSEV" debt $nd "$PSEV"
  expect_eq "ND-1 debt ${nd%% *}: refused as an unknown verb (exit 2), the usage naming no debt verb, the log byte-identical" \
    "2|1|0|same" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'unknown verb: debt')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'session-poker.sh debt ')|$(cmp -s "$TMPROOT/nd-before" "$ND_LOG" && echo same)"
done
expect_contains "ND-1b …and the usage it prints still names the other verbs" "session-poker.sh tick" "$OUT"
rm -f "$ND_LOG"; bash -c '. "$1/log.sh" && log_copy_drop "$2"' _ "${SEV_LIB%/*}" "$PSEV"

section "§LINE-TELL: the tick tells each standing red and each stalled entry once, with its logs (wave-28 T5; REQ-9 AC-9.2, AC-9.3; D8)"
# `ready` appends `standing` when a red also fails at the accepted head and `stalled` when an entry's runs twice gave no
# verdict; the tick prints each as a note, once, and a new event is told by the next tick.
LT_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
s60_world lt-tell @A whole
LT_H1="$(printf 'a%.0s' $(seq 40))"; LT_H2="$(printf 'b%.0s' $(seq 40))"
printf 'run/v1|ev=standing|head=%s|suite=a.test.sh|lines=3|log=/rec/line/T1-a-%s.log|at=2026-10-06T10:00:00Z\n' "$LT_H1" "${LT_H1:0:12}" >> "$S60_REC"
printf 'run/v1|ev=stalled|row=T7|logs=/rec/line/T7-b-1.log,/rec/line/T7-b-1-2.log|at=2026-10-06T10:01:00Z\n' >> "$S60_REC"
lt_lines() { printf '%s\n' "$OUT" | /usr/bin/grep -E '^poker: note: (standing|stalled) ' | tr '\n' '|' | sed 's/|$//'; }
s60_tick
s60_tick
expect_nonempty "LT3-pre the second tick printed (the extractor reads real output)" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: ')"
expect_eq "LT3 a second tick over the same record tells neither again" "" "$(lt_lines)"
printf 'run/v1|ev=standing|head=%s|suite=a.test.sh|lines=1|log=/rec/line/T2-a-%s.log|at=2026-10-06T10:02:00Z\n' "$LT_H2" "${LT_H2:0:12}" >> "$S60_REC"
s60_tick
POKE_BOUND="$LT_BOUND_WAS"

section "§COPIED-LOG §REVIEW-RANGE §CUR7-COVERED: what a run's close wrote by hand, a verb writes or reads"
VG_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RVG="$(make_repo verb-gaps)"; ( cd "$RVG" && git commit -q --allow-empty -m init )
VG_B="$(git -C "$RVG" rev-parse HEAD)"
PVG="$(s42_plan "$RVG" 5 "  worktree: .worktrees/01-fixture
  base-sha: ${VG_B:0:8}
  branch: wave/01-fixture")"
s42_builds_landed "$PVG"
git -C "$RVG" worktree add -q -b wave/01-fixture "$RVG/.worktrees/01-fixture" "$VG_B" >/dev/null 2>&1
VG_WT="$RVG/.worktrees/01-fixture"; VG_DIR="$RVG/.bionic/docs/record/wave-01-fixture"; VG_LOG="$(run_log "$PVG")"
VG_A="$(s57_commit "$VG_WT" lib/a.sh A)"
new_roster "$RVG"
printf '%s|questions=adversarial\n' "$(roster_row_fixture session="$SID" name=vg-crit agent_id=a-vg-crit \
  subagent_type=bionic:critic files=.bionic/docs/record/wave-01-fixture/past-waiver.md)" >> "$(roster_of "$RVG")"


# A recorded run's log copied under record/ is that run: it matches the run line (naming the log's real path) by sha256,
# and an edited copy matches no run.
VG_RUN="$RVG/.bionic/tmp/runs/w-whole.log"
printf 'Gating: 3 passed, 0 failed\n' | regression_fixture --pre 'whole run' "$PVG" "$VG_RUN" "$VG_A" 0 0
cp "$VG_RUN" "$VG_DIR/whole-copy.log"; sed 's/^whole run$/whole run, edited/' "$VG_RUN" > "$VG_DIR/whole-edited.log"
s42_snap "$RVG" "$PVG"
poke "$RVG" proof-add regression record/wave-01-fixture/whole-edited.log
s42_unchanged "VG-3 control: an edited copy matches no recorded run" 1 "$PVG"
poke "$RVG" proof-add regression record/wave-01-fixture/whole-copy.log
expect_eq "VG-3c AC-20.3 a byte copy of the recorded run's log registers (exit 0), naming the run it is" "0|1" \
  "$RC|$(s46_proved "$PVG" | /usr/bin/grep -c "^proved: kind=regression head=$VG_A .* evidence=record/wave-01-fixture/whole-copy.log run=[^ ]* head=$VG_A rc=0$")"

vg_waivers() { /usr/bin/grep -c "^run/v1|ev=waiver|question=[a-z]*|head=$1|" "$(run_log "$PVG")"; }
said_as typed "$RVG" 'I waive the readings at A'; CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RVG" waive all
expect_eq "VG-2a a waiver with no ask open asks it (exit 0), and words typed before it waive nothing" "0|0" "$RC|$(vg_waivers "$VG_A")"
said_as typed "$RVG" approved approved; SAID_AT=2099-01-01T00:00:00.000Z said_as typed "$RVG" waive
CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RVG" waive all
expect_eq "VG-2 the person's waiver of every question at A, their answer to its ask (exit 0)" "0|3" "$RC|$(vg_waivers "$VG_A")"
VG_C="$(s57_commit "$VG_WT" lib/a.sh C)"
printf '# reading\n\nreviewed: %s..%s\nquestion: adversarial\nresult: pass\nscope: piece\n' "$VG_A" "$VG_C" > "$VG_DIR/past-waiver.md"
poke "$RVG" proof-add review record/wave-01-fixture/past-waiver.md --question adversarial --reader vg-crit
expect_eq "VG-2b AC-20.2 a reading of A..C registers on the waiver at A, with no reading before it (exit 0)" "0|1" \
  "$RC|$(s46_proved "$PVG" | /usr/bin/grep -c "^proved: kind=review head=$VG_C .* evidence=record/wave-01-fixture/past-waiver.md question=adversarial ")"

# The brief of a review row whose last proof is past the run's base prints a range with scope: piece; a record carrying
# them as printed is taken, and scope: whole over the same range is refused (the control).
VG_R9_ROW='| R9 | 6 | review | the critic reads it again · questions: adversarial | critic | — | 30 | REQ-1 | record/wave-01-fixture/second-pass.md | — | — | pending |'
awk -v row="$VG_R9_ROW" '{ print } /^\| T5 \| 5 \| verify / { print row }' "$PVG" > "$PVG.tmp" && mv "$PVG.tmp" "$PVG"
printf '%s|questions=adversarial\n' "$(roster_row_fixture session="$SID" name=vg-crit2 agent_id=a-vg-crit2 \
  subagent_type=bionic:critic files=.bionic/docs/record/wave-01-fixture/second-pass.md,.bionic/docs/record/wave-01-fixture/second-whole.md)" >> "$(roster_of "$RVG")"
poke "$RVG" brief R9 vg-R9
expect_eq "VG-2c the second pass's brief is rendered (exit 0)" "0" "$RC"
VG_RANGE="$(sed -n 's/^Reviewed range: \([0-9a-f]*\)\.\.\([0-9a-f]*\) (scope: \([a-z]*\))$/\1 \2 \3/p' "$VG_DIR/briefs/vg-R9.md")"
expect_eq "VG-2d …its range starts at the last reading's head, past the base, and says scope: piece" "$VG_C piece" "$(printf '%s\n' "$VG_RANGE" | awk '{ print $1, $3 }')"
VG_D="$(s57_commit "$VG_WT" lib/a.sh D)"
VG_PRINTED="$(printf '%s\n' "$VG_RANGE" | awk '{ print $1, $3 }')"
printf '# reading\n\nreviewed: %s..%s\nquestion: adversarial\nresult: pass\nscope: whole\n' "$VG_C" "$VG_D" > "$VG_DIR/second-whole.md"
printf '# reading\n\nreviewed: %s..%s\nquestion: adversarial\nresult: pass\nscope: %s\n' "${VG_PRINTED% *}" "$VG_D" "${VG_PRINTED#* }" > "$VG_DIR/second-pass.md"
poke "$RVG" proof-add review record/wave-01-fixture/second-whole.md --question adversarial --reader vg-crit2
expect_eq "VG-2e control: the same range under scope: whole is refused for its range (exit 1)" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'says scope: whole, but its range starts at')"
poke "$RVG" proof-add review record/wave-01-fixture/second-pass.md --question adversarial --reader vg-crit2
expect_eq "VG-2f a record carrying the scope the brief printed registers on its first try (exit 0)" "0|1" \
  "$RC|$(s46_proved "$PVG" | /usr/bin/grep -c "^proved: kind=review head=$VG_D .* evidence=record/wave-01-fixture/second-pass.md question=adversarial ")"

/usr/bin/grep -v '^| R9 |' "$PVG" > "$PVG.tmp" && mv "$PVG.tmp" "$PVG"

# §CUR7-COVERED: prose landed past the whole run is green, code landed past it is unproved
VG_C2="$(s57_commit "$VG_WT" lib/b.sh C2)"
printf 'Gating: 3 passed, 0 failed\n' | regression_fixture "$PVG" "$VG_DIR/whole-c2.log" "$VG_C2" 0 0
poke "$RVG" proof-add regression record/wave-01-fixture/whole-c2.log
CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RVG" waive all; SAID_AT=2099-01-01T00:00:01.000Z said_as typed "$RVG" waive
CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RVG" waive all
awk '{ print } /^\| T5 \| 5 \| verify / {
  print "| T6 | 5 | test | the whole run | — | 30 | REQ-1 | — | — |"
  print "| T7 | 7 | doc | the release | — | 30 | REQ-1 | CHANGELOG.md | — |"
  print "| T8 | 8 | integrate | the merge | — | 30 | REQ-1 | — | — |" }' "$PVG" > "$PVG.tmp" && mv "$PVG.tmp" "$PVG"
printf 'run/v1|ev=%s|at=2026-10-04T00:4%s:00Z\n' 'dispatch|row=T6|name=test-runner' 0 'published|row=T6' 1 'dispatch|row=T7|name=implementor' 2 \
  'published|row=T7' 3 >> "$VG_LOG"
# vg_relask: the release card's ask, at 10:00, before the typed 10:05, then the approve verb.
vg_relask() { bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" OWED_SID="$4" BIONIC_NOW_EPOCH=1767261600 owed_open --answers approved approve:release "approve: release" r' _ "${S46_LIB%/*}" "$RVG" "$PVG" "$SID"; CLAUDE_CONFIG_DIR="$SAID_CFG" poke "$RVG" approve release; }
vg_relask
expect_eq "VG-5 the plan is in the order, and the user approves the release at C2 (exit 0)" "0|T6|$VG_C2" \
  "$RC|$(bash -c '. "$1/units.sh" && units_order "$2"' _ "${S46_LIB%/*}" "$PVG")|$(bash -c '. "$1" && proof_approved_head "$2" release' _ "$S46_LIB" "$PVG")"
s57_commit "$VG_WT" .bionic/docs/record/wave-01-fixture/notes.md P1 >/dev/null
s57_commit "$VG_WT" README.md P2 >/dev/null
bash -c '. "$1" && proof_step_event "$2" 7' _ "$S46_LIB" "$PVG"
sp4_rule_rows "$PVG" "$(git -C "$VG_WT" rev-parse HEAD)"
poke "$RVG" current 8 --check
expect_eq "VG-5b AC-20.5 the approval and the waivers at C2, two prose commits after: green by content, admitted with no word (exit 0, no settlement)" "0|yes|0" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -q 'would advance' && echo yes)|$(/usr/bin/grep -c '|ev=approval|key=settlement|' "$VG_LOG")"
expect_absent "VG-5b2 …and the judge reads no regression unproved there" "unproved" "$OUT"
vg_mu() {
  /usr/bin/grep -v '|ev=approval|key=settlement|' "$VG_LOG" > "$VG_LOG.n"; mv "$VG_LOG.n" "$VG_LOG"
  [ -z "$1" ] || printf 'run/v1|ev=approval|key=settlement|by=chris|head=%s|said=merge|at=2026-10-26T00:00:00Z\n' "$1" >> "$VG_LOG"
  seal_fixture "$PVG" "$VG_LOG"
}
ck_said() {
  printf '%s:%s' "$1" "$(printf '%s\n' "$2" | awk 'index($0, "--check: would advance") { print "advance"; exit }
    index($0, "--check: would refuse") { print "refuse"; exit }')"
}
vg_unproved() { printf '%s\n' "$OUT" | /usr/bin/grep -c 'regression.*unproved'; }
VG_C3="$(s57_commit "$VG_WT" lib/b.sh C3)"
{ printf 'run/v1|ev=ready|row=T10|suites=a.test.sh|at=2026-10-04T14:00:00Z\n'; printf 'run/v1|ev=verdict|row=T10|commit=%s|suite=a.test.sh|result=green|log=/fixture/T10.log|at=2026-10-04T14:05:00Z\n' "$VG_C3"
  printf 'run/v1|ev=published|row=T10|commit=%s|kind=land|by=w-T10|why=landed|at=2026-10-04T14:10:00Z\n' "$VG_C3"; } >> "$VG_LOG"
seal_fixture "$PVG" "$VG_LOG"
vg_relask
expect_eq "VG-5c precondition: the user approves the release at the code head C3 (exit 0), settling that head" "0|$VG_C3|$VG_C3" \
  "$RC|$(bash -c '. "$1" && proof_approved_head "$2" release && proof_approved_head "$2" settlement' _ "$S46_LIB" "$PVG" | paste -sd'|' -)"
vg_mu ""  # The settlement taken out, the rows below read the head without it.
# fails-when: the judge turns a head proved by the whole run and a landing green on its own suite into unproved before
# Step 7, so the advance to 7 waits on a word; or it holds such a head with no word from Step 7 on.
# The fixture's plan names no Step-7 document, so the case asks the judge current 7 runs rather than the advance.
vg_reg() { bash -c '. "$1" && proof_step_event "$2" "$4" && facts_state "$2" "$3"' _ "$S46_LIB" "$PVG" "$VG_C3" "$1" 2>/dev/null | awk -F'\t' '$1 == "regression" { print $2 }'; }
expect_eq "VG-7 AC-4.2 the run at Step 6, C3 landed green on its own suite past the whole run at C2: the regression holds with no word" "covered" "$(vg_reg 6)"
expect_eq "VG-7b …and at Step 7 the same head is unproved until the person's word" "unproved" "$(vg_reg 7)"
poke "$RVG" current 8 --check
expect_eq "VG-5c a code commit C3 past them, landed green on its own suite: covered, not green, refused as regression unproved, naming the reply" "0:refuse|1|1" "$(ck_said "$RC" "$OUT")|$(vg_unproved)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'reply .* on the release card')"
vg_mu "$VG_C2"; poke "$RVG" current 8 --check
expect_eq "VG-5d …the person's word at C2's head, not the working head, leaves the regression unproved" "0:refuse|1" "$(ck_said "$RC" "$OUT")|$(vg_unproved)"
vg_mu "$(git -C "$VG_WT" rev-parse HEAD)"; poke "$RVG" current 8 --check
expect_eq "VG-5e …and the word at the working head holds it: no regression line unproved (VG-5d read the same extractor)" "0" "$(vg_unproved)"
vg_mu ""; /usr/bin/grep -v '|row=T10|' "$VG_LOG" > "$VG_LOG.n" && mv "$VG_LOG.n" "$VG_LOG"
poke "$RVG" current 8 --check

POKE_BOUND="$VG_BOUND_WAS"


section "§REPLY-SEQ: the reply reads the person's messages to the release approval card in the order typed, each decision applied in order and recorded"
RS_H="$(git -C "$RVG" rev-parse wave/01-fixture)"; RS_F="record/wave-01-fixture/past-waiver.md#1"; RS_P="$VG_DIR/release-approval-${RS_H:0:8}.md"
printf 'findings: 1\nfinding: 1 S3 off lib/a.sh:1 a side path\n' >> "$VG_DIR/past-waiver.md"
# A page is drawn at the next instant of the suite's clock and opens its decisions' asks and the card's then, as
# release-approval does; a message is typed at the instant named, else the next second past the page's.
RS_CLOCK=1792454400; RS_N=0; RS_PN=0
rs_iso() { date -u -r "$1" +%Y-%m-%dT%H:%M:%S 2>/dev/null || date -u -d "@$1" +%Y-%m-%dT%H:%M:%S; }
rs_page() {
  local n=0 l k c a=""; RS_CLOCK=$((RS_CLOCK + 100)); RS_PN="$RS_N"; RS_AT="$(rs_iso "$RS_CLOCK")Z"
  printf 'Release approval\n\n## Replay\n\nrelease-approval/v1|plan=%s|head=%s|at=%s|decisions=%s\n' "$PVG" "$RS_H" "$RS_AT" "$#" > "$RS_P"
  for l in "$@"; do n=$((n + 1)); printf 'release-approval/v1|dec=%s|%s\n' "$n" "$l" >> "$RS_P"
    k="${l#key=}"; k="${k%%|*}"; c="${l#*|choices=}"; c="${c%%|*}"
    case "$k" in approve:*|waive:*|row:*) a="$a$k"$'\t'"$n ${c%%/*};$n ${c#*/};$n default;$n recommended"$'\n' ;; esac
  done
  RS_ASKS="$a" bash -c '. "$1/owed.sh" && export OWED_ROOT="$2" OWED_PLAN="$3" OWED_SID="$4" BIONIC_NOW_EPOCH="$5"
    while IFS="	" read -r k w; do [ -z "$k" ] || owed_open --answers "$w" "$k" "$k" "the decision" "$5"; done <<< "$RS_ASKS"
    owed_open --answers "approved;all recommended;all default" reply:release "release approval card" "the card" "$5"' \
    _ "${S46_LIB%/*}" "$RVG" "$PVG" "$SID" "$RS_CLOCK" >/dev/null
}
rs_typed() {  # [<ISO-UTC>] <text> -> one typed message of its own id
  local at; RS_N=$((RS_N + 1))
  if [ $# -ge 2 ]; then at="$1"; shift; else at="$(rs_iso $((RS_CLOCK + RS_N - RS_PN))).000Z"; fi
  RS_ID="$(printf '70000000-0000-4000-8000-%012d' "$RS_N")"
  jq -c --arg t "$1" --arg at "$at" --arg u "$RS_ID" '.message.content = $t | .timestamp = $at | .uuid = $u' "$RS_FX/typed.jsonl" >> "$RS_TX"
}
rs_done() { /usr/bin/grep -E '^(applied|withheld): ' "$RS_P" | paste -sd'|' -; }  # what the reply recorded, in order
rs_approval() { /usr/bin/grep -F "|ev=approval|key=$1|" "$VG_LOG"; }  # <key> -> the run's approval lines of it
rs_closed() { /usr/bin/grep -cE "\|ev=ask\|key=$1\|(.*\|)?reply=[^|]*\|message=$2(\||$)" "$VG_LOG"; }  # <key> <id> -> its closes naming the message
RS_TX="$TMPROOT/rs-cfg/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "${S46_LIB%/*}" "$RVG")/$SID.jsonl"
mkdir -p "${RS_TX%/*}"; export CLAUDE_CONFIG_DIR="$TMPROOT/rs-cfg"; RS_FX="${BIONIC_SCRIPTS_DIR}/tests/fixtures/transcript-move"
printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_HOOKS_DIR%/*}" "$RVG" > "$RVG/.bionic/tmp/loaded-$SID.state"
cat "$RS_FX/frame.jsonl" > "$RS_TX"
RS_ROW='other=-|pick=default|choices=waive/run|why=not run on this release'
RS_FIND="key=finding:$RS_F|default=-|other=finding-move $RS_F fix|pick=other|choices=carry/fix|why=fixed instead of carried"
rs_page "key=row:AC-9.1|default=waive AC-9.1|$RS_ROW" "key=row:AC-1.1|default=waive AC-1.1|$RS_ROW" "$RS_FIND"
s42_snap "$RVG" "$PVG"
rs_typed '1 run, 4 fix, rest default'; rs_typed '1 fix, rest default'; rs_typed '2 waive, 2 run'
poke "$RVG" reply
s42_unchanged "RS-1 messages naming a decision the page lacks, a choice its decision does not offer, or one decision twice answer nothing: refused" 1 "$PVG"
expect_eq "RS-1b …nothing recorded on the page, and the refusal prints none of the person's words" "|0" \
  "$(rs_done)|$(printf '%s' "$OUT" | /usr/bin/grep -cF -e '4 fix' -e '1 fix' -e 'waive, 2')"
poke "$RVG" reply 'all default'
expect_eq "RS-2 reply takes no words: the usage error (exit 2)" "2" "$RC"
rs_typed '1 run, 3 fix, rest default'; RS_M3="$RS_ID"
poke "$RVG" reply
expect_eq "RS-3 AC-13.3 '1 run, 3 fix, rest default': 1 run, 2 its default, 3 fixed, recorded in that order (exit 0)" \
  "0|withheld: row:AC-9.1|applied: row:AC-1.1 waive rc=0|applied: finding:$RS_F finding-move rc=0" "$RC|$(rs_done)"
expect_eq "RS-3b …AC-1.1 waived and the finding moved to fix, each on that message, named" "waiver|to=fix|by=$GIT_AUTHOR_NAME|words=1 run, 3 fix, rest default|message=$RS_M3|" \
  "$(bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh" "$PVG" cell AC-1.1 | sed -n 's/^by=//p')|$(bash -c '. "$1"; proof_move_line "$2" "$3"' _ "$S46_LIB" "$PVG" "$RS_F" | /usr/bin/grep -oE '\|to=fix\|by=[^|]*\|words=[^|]*\|message=[^|]*\|' | cut -c2-)"
expect_eq "RS-3c …the card's ask closed naming it, and the page says it is answered, without the person's words" "1|1|0" \
  "$(rs_closed reply:release "$RS_M3")|$(/usr/bin/grep -c "^replied: .* reply=by-number message=$RS_M3$" "$RS_P")|$(/usr/bin/grep -c 'words=' "$RS_P")"
rs_page "key=row:AC-9.1|default=waive AC-9.1|${RS_ROW/pick=default/pick=other}" "${RS_FIND/pick=other/pick=default}"
rs_typed 'all recommended'
poke "$RVG" reply
expect_eq "RS-4 AC-13.3 'all recommended' takes the orchestrator's choice on each, in order (exit 0)" \
  "0|withheld: row:AC-9.1|applied: finding:$RS_F carried" "$RC|$(rs_done)"

# A reply is the person's when it is a whole message they typed after the card's ask opened; the same message typed
# only before is not, nor a quote lifted from a longer one. A message typed with its line breaks is folded.
RS_CARRY="${RS_FIND/pick=other/pick=default}"
rs_page "$RS_CARRY"
rs_typed "$(rs_iso $((RS_CLOCK - 60))).000Z" 'all default'
poke "$RVG" reply
expect_eq "RS-5 control: 'all default' typed only before the card's ask opened is refused, nothing recorded" \
  "1|1|" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c 'no reply to .* yet')|$(rs_done)"
rs_typed 'Re: release card: all default'
poke "$RVG" reply
expect_eq "RS-5b 'all default' typed after the card was drawn inside a longer message is no reply, nothing recorded" \
  "1|" "$RC|$(rs_done)"
rs_typed 'all default'
poke "$RVG" reply
expect_eq "RS-5c AC-18.1 'all default', the whole message typed after the card was drawn, is applied (exit 0)" \
  "0|applied: finding:$RS_F carried" "$RC|$(rs_done)"
rs_page "$RS_CARRY"
rs_typed $'all default\n'; RS_M7="$RS_ID"
poke "$RVG" reply
expect_eq "RS-7 AC-18.3 a reply typed with its line break is folded and applied, its message named on one line (exit 0)" \
  "0|applied: finding:$RS_F carried|1" "$RC|$(rs_done)|$(/usr/bin/grep -c "^replied: .* reply=all-default message=$RS_M7$" "$RS_P")"
bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" OWED_SID="$4" BIONIC_NOW_EPOCH=1792540800 && owed_open --answers approved approve:step0 "Step 0" "approve step0" && owed_open --answers approved approve:step1 "Step 1" "approve step1"' \
  _ "${S46_LIB%/*}" "$RVG" "$PVG" "$SID"
expect_eq "RS-8a precondition: the ask approve:step0 stands open in the run's log at its instant" "1" \
  "$(/usr/bin/grep -c '|ev=ask|key=approve:step0|.*|at=2026-10-21T00:00:00Z$' "$VG_LOG")"
rs_typed 2026-10-20T23:00:00.000Z 'approved'
poke "$RVG" approve step0
expect_eq "RS-8 control: 'approved' typed only before its ask was opened is refused for its time, no approval written" \
  "1|1|" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c 'no answer to approve:step0 yet')|$(rs_approval step0)"
RS_LONG='approved — and the second requirement can wait for the next wave'
rs_typed 2026-10-21T00:00:30.000Z "$RS_LONG"
poke "$RVG" approve step0
expect_eq "RS-8b 'approved' opening a longer message typed after its ask was opened is no approval" "1|" "$RC|$(rs_approval step0)"
rs_typed 2026-10-21T00:00:40.000Z 'approved'
BIONIC_NOW_EPOCH=1792541000 poke "$RVG" approve step0
expect_eq "RS-8c AC-18.2 the answer typed after its ask is the approval, recorded as typed (exit 0)" \
  "0|1" "$RC|$(rs_approval step0 | /usr/bin/grep -cF "|said=approved|")"
RS_TWO=$'step1:\napproved'
rs_typed 2026-10-21T00:01:00.000Z "$RS_TWO"
BIONIC_NOW_EPOCH=1792541000 poke "$RVG" approve step1
expect_eq "RS-9 AC-18.3 the person's answer, typed with a line break, is read and recorded folded to one line (exit 0)" \
  "0|1" "$RC|$(rs_approval step1 | /usr/bin/grep -c '|said=step1: approved|')"
poke "$RVG" waive structure; rs_typed 2099-01-01T00:00:00.000Z $'waive\n'
poke "$RVG" waive structure
expect_eq "RS-9b AC-18.3 a question's waiver, its ask's answer typed with a line break, is written folded (exit 0)" "0|1" \
  "$RC|$(/usr/bin/grep -c "|ev=waiver|question=structure|.*|said=waive|message=$RS_ID|" "$VG_LOG")"
RS_TWOJ=$'judge from this head on.\nIts copy of the check is the one.'
rs_typed 2026-10-21T00:03:00.000Z "$RS_TWOJ"
RS_JN="$(rs_approval judge | /usr/bin/grep -c .)"; poke "$RVG" check-from
expect_eq "RS-9c0 a message that states no move of the judge moves nothing (exit 1)" "1|$RS_JN" "$RC|$(rs_approval judge | /usr/bin/grep -c .)"
rs_typed 2026-10-21T00:04:00.000Z $'check from\nhere'
poke "$RVG" check-from
expect_eq "RS-9c AC-18.3 the judge moved on the person's latest message, its line break recorded folded (exit 0)" "0|1" \
  "$RC|$(rs_approval judge | /usr/bin/grep -c '|said=check from here|')"

section "§REPLY-PART: a message that answers some of the card's decisions settles those, each in the order typed, and the card's ask closes on the one that settles its last"
RS_CLOCK=1792541400; RS_PA='approve release'; RS_PB="key=row:AC-1.1|default=waive AC-1.1|$RS_ROW"
rs_page "key=approve:release|default=$RS_PA|other=-|pick=default|choices=approve/withhold|why=-" "$RS_PB"
rs_typed 'yes'
poke "$RVG" reply
expect_eq "RP-0 yes answers nothing (exit 1): the refusal says to type approved to publish" "1|1|" \
  "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c 'type approved to publish')|$(rs_done)"
rs_typed '1 withhold'; RS_MA="$RS_ID"
poke "$RVG" reply
expect_eq "RP-1 '1 withhold' settles decision 1 alone (exit 0); decision 2 stays open, not defaulted" "0|withheld: release|0" \
  "$RC|$(rs_done | sed 's/approve://')|$(/usr/bin/grep -c '^replied: ' "$RS_P")"
expect_eq "RP-1b …its ask closed naming that message, the card's still open" "1|0" "$(rs_closed approve:release "$RS_MA")|$(rs_closed reply:release "$RS_MA")"
poke "$RVG" reply
expect_eq "RP-1c a second reply takes nothing again: the message is used, and none answers what is left (exit 1)" "1|withheld: approve:release" "$RC|$(rs_done)"
rs_typed 'Release: 2 waive'; RS_MB="$RS_ID"
poke "$RVG" reply
expect_eq "RP-2 '1 withhold' then 'Release: 2 waive', addressed to the card, two messages, settle both (exit 0): the page answered, the card's ask closed on the second" \
  "0|withheld: approve:release|applied: row:AC-1.1 waive rc=0|1|1" \
  "$RC|$(rs_done)|$(rs_closed reply:release "$RS_MB")|$(/usr/bin/grep -c "^replied: .*message=$RS_MB$" "$RS_P")"
expect_eq "RP-2b …and the waiver names the second message" "1" "$(/usr/bin/grep -c "|ev=waiver|ac=AC-1.1|.*|said=Release: 2 waive|message=$RS_MB|" "$VG_LOG")"

section "§REPLY: one reply is one write, and 'approved' is the release card's approval"
# The reply reads every item and makes every decision's checks before it writes, composes each decision's lines in its
# own process, and appends them to the run's log in one write, so once under one seal; a refusal anywhere writes
# nothing. The word approved takes every recommendation, as all recommended does.
RP_KEPT="$RS_H|$RS_P"; RP_H="$(s57_commit "$VG_WT" lib/c.sh C4)"; RS_H="$RP_H"; RS_P="$VG_DIR/release-approval-${RS_H:0:8}.md"
rs_page 'key=approve:release|default=approve release|other=-|pick=default|choices=approve/withhold|why=-'
rs_typed 'approved'; RS_M1="$RS_ID"
poke "$RVG" reply
expect_eq "RP1 AC-10.4 'approved' in reply to the release card is recorded as its approval, at the working head, naming the message (exit 0)" \
  "0|applied: approve:release approve rc=0|1" \
  "$RC|$(rs_done)|$(rs_approval release | /usr/bin/grep -c "|head=$RP_H|said=approved|message=$RS_M1|")"
expect_absent "RP1b …and prints none of the person's words" "approved\"" "$OUT"
rp_waivers() { cat "${@:-$VG_LOG}" | /usr/bin/grep -c '|ev=waiver|ac=AC-1.1|'; }  # the run's waivers of the fixture's one waivable item
rp_page() {  # <n> -> a page of <n> decisions, each waiving the fixture's one item on its default
  local i; local -a d=()
  for ((i = 1; i <= $1; i++)); do d+=("key=row:AC-1.1-$i|default=waive AC-1.1|$RS_ROW"); done
  rs_page "${d[@]}"
}
rp_one_write() {  # <n> -> RP_W: exit | appends | seals | waivers its log, its copy got | page lines; run in this shell, so the page's clock and the message ids go on
  local was c=("$RVG"/.git/bionic-seal/wave-01-fixture.*.log); was="$(rp_waivers "${c[@]}")|$(rp_waivers)"
  rp_page "$1"; rs_typed 'all default'; : > "$TMPROOT/rp.count"
  BASH_ENV="$TMPROOT/rp.env" BIONIC_COUNT="$TMPROOT/rp.count" poke "$RVG" reply
  RP_W="$(printf '%s|%s|%s|%s|%s' "$RC" "$(/usr/bin/grep -c '^append ' "$TMPROOT/rp.count")" "$(/usr/bin/grep -c '^seal' "$TMPROOT/rp.count")" \
    "$(( $(rp_waivers) - ${was#*|} ))|$(( $(rp_waivers "${c[@]}") - ${was%|*} ))" "$(/usr/bin/grep -c '^applied: row:AC-1.1-' "$RS_P")")"
}
cat > "$TMPROOT/rp.env" <<'E'
set -T; trap 'case ${FUNCNAME-}:$BASH_COMMAND in "_log_copy_put:_log_copy_put "*) echo seal >> "$BIONIC_COUNT" ;; esac' DEBUG
E
rp_one_write 2
expect_eq "RP2 REQ-15 a reply answering 2 decisions makes one append and one seal, holding both waivers (exit 0)" \
  "0|1|1|2|2|2" "$RP_W"
rp_one_write 20
expect_eq "RP2b REQ-15 a reply answering 20 decisions makes one append and one seal, holding all 20 waivers (exit 0)" \
  "0|1|1|20|20|20" "$RP_W"
# A decision refused after others passed their checks refuses the whole reply: nothing in the log, nothing on the page.
RP_WAS="$(rp_waivers)"
rs_page "key=row:AC-1.1-a|default=waive AC-1.1|$RS_ROW" "key=row:AC-77.7|default=waive AC-77.7|$RS_ROW"
rs_typed 'all default'
poke "$RVG" reply
expect_eq "RP3 REQ-15 a reply whose second decision is refused writes neither, and records nothing on the page (exit 1)" \
  "1|0|0|1" "$RC|$(( $(rp_waivers) - RP_WAS ))|$(/usr/bin/grep -c '^applied: ' "$RS_P")|$(printf '%s' "$OUT" | /usr/bin/grep -c 'AC-77.7')"
# Inside a held command (lib/proof.sh `proof_hold_begin`) a fold is carried over a line its own process appends; a
# finding is not, it is folded again. The reply's one write puts a waiver line first and a finding move after it.
rs_page "key=row:AC-1.1-h|default=waive AC-1.1|$RS_ROW" \
  "key=finding:$RS_F|default=finding-move $RS_F defer|other=-|pick=default|choices=carry/hold|why=carried this release|stated=It reads a side path."
rs_typed 'all default'
RP_HELDOUT="$(cd "$RVG" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1" && proof_hold_begin || exit 3
  proof_move_line "$2" "$3" >/dev/null
  bash "$4" reply >/dev/null 2>&1; echo "rc=$?"
  proof_move_line "$2" "$3"; proof_hold_end' _ "$S46_LIB" "$PVG" "$RS_F" "$POKER" 2>&1)"
expect_eq "RP4 REQ-15 inside a held command the reply's one write of a waiver and a deferral is read at once: the newest move defers (exit 0)" \
  "rc=0|1|applied: row:AC-1.1-h waive rc=0|applied: finding:$RS_F finding-move rc=0" \
  "$(printf '%s\n' "$RP_HELDOUT" | head -1)|$(printf '%s\n' "$RP_HELDOUT" | /usr/bin/grep -c "|to=defer|.*|words=all default|")|$(rs_done)"
export CLAUDE_CONFIG_DIR="$SP_CONFIG_DIR"; RS_H="${RP_KEPT%%|*}"; RS_P="${RP_KEPT#*|}"

section "§CHECK-MOVED: after check-from, a check passed over the moved judge is drawn passed"
# fails-when: the card pairs the check's log by the release base, not its judge.
CM_M="$(s57_commit "$VG_WT" lib/b.sh M)"; CM_L="release check over ${RS_H:0:8}..${CM_M:0:8}"
cp "$RVG/.bionic/config.yaml" "$TMPROOT/cm-cfg" 2>/dev/null; printf 'release-check: true\n' >> "$RVG/.bionic/config.yaml"
poke "$RVG" release-check; CM_RC="$RC"
poke "$RVG" release-approval --preview "$PVG"
expect_eq "CM-1 the check passes (exit 0) and is drawn passed" "0|✅ $CM_L — ran rc=0 at ${CM_M:0:8}" \
  "$CM_RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -F 'release check over' | sed 's/^ *//')"
mv "$TMPROOT/cm-cfg" "$RVG/.bionic/config.yaml" 2>/dev/null || rm -f "$RVG/.bionic/config.yaml"

section "§BRIEF-PINS: a suite declares the files it pins with one header line, and the brief names them on Files, each marked"
# Each suite's `# pins: <path> […]` header line names the files whose changes it holds, so a brief carries them on Files;
# the reader is the suite's own header, never a search of its text.
BP="$(make_repo brief-pins)"; ( cd "$BP" && git commit -q --allow-empty -m init ) >/dev/null 2>&1
mkdir -p "$BP/tests"
printf '#!/bin/bash\n# a scratch suite that pins two files\n# pins: tests/fixtures/x tests/fixtures/y\nset -u\n# pins: tests/fixtures/body-only\n' > "$BP/tests/pinned.test.sh"
printf '#!/bin/bash\n# a scratch suite that declares no pins\nset -u\n' > "$BP/tests/plain.test.sh"
printf '#!/bin/bash\n# pins: tests/fixtures/x\nset -u\n' > "$BP/tests/shared.test.sh"
BP_PLAN="$(s47_plan "$BP" 4 \
  '| T1 | 4 | build | the pinned build | implementor | — | 30 | REQ-12 | lib/a.sh, tests/pinned.test.sh | pending |' \
  '| T2 | 4 | build | the control build | implementor | — | 30 | REQ-12 | lib/b.sh, tests/plain.test.sh | pending |' \
  '| T3 | 4 | build | a pin the Files already hold | implementor | — | 30 | REQ-12 | lib/c.sh, tests/fixtures/x, tests/pinned.test.sh | pending |' \
  '| T4 | 4 | build | one pin, two suites | implementor | — | 30 | REQ-12 | lib/d.sh, tests/pinned.test.sh, tests/shared.test.sh | pending |')"
bind_marker "$BP" "$BP_PLAN"
BP_REC="$BP/.bionic/docs/record/wave-01-fixture/briefs"
bp_files() {
  awk '/^Files:/ { f = 1; print; next } f && (/^$/ || /^[A-Za-z][A-Za-z -]*: /) { exit } f { print }' "$BP_REC/$1.md"
}
bp_brief() { poke "$BP" brief "$1"; }
bp_brief T1
expect_eq "BP-0 setup: the brief verb wrote T1's brief (exit 0)" "0" "$RC"
expect_eq "BP-1 AC-12.1 a suite in the row's Suites declaring # pins: tests/fixtures/x puts that path on the brief's Files, marked" \
  "Files: lib/a.sh, tests/pinned.test.sh
tests/fixtures/x  # (pinned by pinned.test.sh)
tests/fixtures/y  # (pinned by pinned.test.sh)" "$(bp_files T1)"
expect_absent "BP-1b …and a pins line below the header block is not a declaration" "body-only" "$(bp_files T1)"
bp_brief T2
expect_eq "BP-2 control: a suite with no header adds nothing, the Files line is the row's cell (exit 0)" \
  "0|Files: lib/b.sh, tests/plain.test.sh" "$RC|$(bp_files T2)"
bp_brief T3
expect_eq "BP-3 a pin the row's Files already name is not written twice" \
  "Files: lib/c.sh, tests/fixtures/x, tests/pinned.test.sh
tests/fixtures/y  # (pinned by pinned.test.sh)" "$(bp_files T3)"
bp_brief T4
expect_eq "BP-4 a path two suites pin is one entry, marked by both" \
  "Files: lib/d.sh, tests/pinned.test.sh, tests/shared.test.sh
tests/fixtures/x  # (pinned by pinned.test.sh, shared.test.sh)
tests/fixtures/y  # (pinned by pinned.test.sh)" "$(bp_files T4)"
BP_LIFT="$(bash -c '. "$1" && brief_contract "$2"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/brief.sh" "$(cat "$BP_REC/T1.md")" 2>&1)"
expect_contains "BP-5 the dispatch wall's reader lifts the pins as paths of the brief, no marker read as one" \
  "files=lib/a.sh,tests/pinned.test.sh,tests/fixtures/x,tests/fixtures/y" "$(printf '%s\n' "$BP_LIFT" | /usr/bin/grep '^files=')"
expect_absent "BP-5b …and refuses no entry of the Files span" "files_bad" "$BP_LIFT"
( cd "$BP" && git checkout -q -b wave/01-fixture && git add -f tests && git commit -qm suites && git checkout -q - ) >/dev/null 2>&1
rm -rf "$BP/tests"
awk 'NR == 1 { print; print "working-branch: wave/01-fixture"; next } { print }' "$BP_PLAN" > "$BP_PLAN.tmp" && mv "$BP_PLAN.tmp" "$BP_PLAN"
bp_brief T1
expect_eq "BP-6 with a working branch, the pins come from the suite at its tip, not the checkout (exit 0)" \
  "0|Files: lib/a.sh, tests/pinned.test.sh
tests/fixtures/x  # (pinned by pinned.test.sh)
tests/fixtures/y  # (pinned by pinned.test.sh)" "$RC|$(bp_files T1)"
# The real suites' headers are read as shipped: each reaches the brief of a row that runs it, and every declared path is
# a file of this repository.
sed '/^working-branch: /d' "$BP_PLAN" > "$BP_PLAN.tmp" && mv "$BP_PLAN.tmp" "$BP_PLAN"
printf '%s\n' '| T5 | 4 | build | the declaring suites | — | 30 | REQ-12 | lib/e.sh, tests/door-landing.test.sh | — |' >> "$BP_PLAN"
mkdir -p "$BP/tests"
for BP_S in door-landing; do cp "$(dirname "$0")/$BP_S.test.sh" "$BP/tests/$BP_S.test.sh"; done
bp_brief T5
BP_F5="$(bp_files T5)"
expect_contains "BP-8c door-landing.test.sh declares the fixture it sources" "tests/lib/door.sh  # (pinned by door-landing.test.sh)" "$BP_F5"
BP_PATHS="$(printf '%s\n' "$BP_F5" | sed -n 's/^\([^ ]*\)  # (pinned by .*/\1/p')"
expect_nonempty "BP-9 setup: the declared paths are read off the brief" "$BP_PATHS"
BP_MISSING=""
while IFS= read -r BP_P; do
  [ -n "$BP_P" ] || continue
  [ -n "$(cd "${BIONIC_SCRIPTS_DIR}" && ls -d $BP_P 2>/dev/null)" ] || BP_MISSING="$BP_MISSING $BP_P"
done <<BP_EOF
$BP_PATHS
BP_EOF
expect_eq "BP-9b every path a suite declares it pins is a file of this repository" "" "$BP_MISSING"
expect_nonempty "BP-7 setup: the search finds the pins reader in hooks/" "$(/usr/bin/grep -rn "poker_brief_pins" "$BIONIC_HOOKS_DIR")"
expect_eq "BP-7b AC-12.2 /usr/bin/grep -rn 'reads_suites\\|poker_brief_index_suites' hooks/ prints nothing" "" \
  "$(/usr/bin/grep -rn "reads_suites\|poker_brief_index_suites" "$BIONIC_HOOKS_DIR")"

section "§AMEND-NARROW: amend --suites= narrows a live contract's suites"
# `--suites=<a,b>` sets the row's suite set to exactly those, each already held (a name not held widens, and `--suites+`
# is the verb for that), and `--suites=` with `--suites+` is two instructions on one set. `--lands+` is no flag of amend.
AN="$(make_repo amend-narrow)"; new_roster "$AN"
s30_row "$AN" suites_allowed="a.test.sh b.test.sh c.test.sh"
poke "$AN" amend w1 --suites=a.test.sh,b.test.sh --reason 'c is not run by this row'
expect_eq "AN-1 narrowing to a subset exits 0" "0" "$RC"
verb_said
expect_eq "AN-1b …the successor row holds exactly the narrower set" "a.test.sh b.test.sh" "$(s30_field "$(s30_last "$AN")" suites_allowed)"
poke "$AN" amend w1 --suites=a.test.sh --reason 'b is not run either'
expect_eq "AN-2 narrowing again exits 0, the set cut to a" "0|a.test.sh" \
  "$RC|$(s30_field "$(s30_last "$AN")" suites_allowed)"
AN_ROWS="$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN")")"
poke "$AN" amend w1 --suites=d.test.sh --reason 'a name the row never held'
expect_eq "AN-3 a --suites= naming a suite the row does not hold is refused (exit 1) and writes nothing" "1|$AN_ROWS" \
  "$RC|$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN")")"
expect_contains "AN-3b …naming it and the verb that widens" "d.test.sh" "$OUT"
expect_contains "AN-3c …and --suites+" "--suites+" "$OUT"
poke "$AN" amend w1 --suites=a.test.sh --suites+ b.test.sh --reason 'both at once'
expect_eq "AN-4 --suites= beside --suites+ is a usage error (exit 2) and writes nothing" "2|$AN_ROWS" \
  "$RC|$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN")")"
poke "$AN" amend w1 --suites+ b.test.sh --reason 'b again'
expect_eq "AN-5 a widening still works (exit 0), the set old members first" "0|a.test.sh b.test.sh" \
  "$RC|$(s30_field "$(s30_last "$AN")" suites_allowed)"
AN2="$(make_repo amend-narrow-lands)"; new_roster "$AN2"
s30_row "$AN2" suites_allowed="a.test.sh b.test.sh"
AN2_ROWS="$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN2")")"
poke "$AN2" amend w1 --suites=a.test.sh,b.test.sh --reason 'the same set'
expect_eq "AN-7 a --suites= that names the set the row already holds changes nothing, and is refused (exit 1)" "1|$AN2_ROWS" \
  "$RC|$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN2")")"
poke "$AN2" amend w1 --suites=a.test.sh --reason 'drop b from the writer'
expect_eq "AN-6 a narrowing to one of the two suites the row holds is admitted" "0|a.test.sh" \
  "$RC|$(s30_field "$(s30_last "$AN2")" suites_allowed)"
AN3="$(make_repo amend-exists)"; new_roster "$AN3"
mkdir -p "$AN3/tests"; printf '#!/bin/bash\nexit 0\n' > "$AN3/tests/real.test.sh"
s30_row "$AN3" suites_allowed="a.test.sh"
poke "$AN3" amend w1 --suites+ real.test.sh --reason 'a suite that exists'
expect_eq "AN-8 --suites+ naming a file under tests/ is admitted (exit 0)" "0|a.test.sh real.test.sh" \
  "$RC|$(s30_field "$(s30_last "$AN3")" suites_allowed)"
AN3_ROWS="$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN3")")"
poke "$AN3" amend w1 --suites+ nosuch.test.sh --reason 'a suite with no file'
expect_eq "AN-8b --suites+ naming no file under tests/ is refused (exit 1) and writes nothing" "1|$AN3_ROWS" \
  "$RC|$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN3")")"
expect_contains "AN-8c …naming the entry" "nosuch.test.sh" "$OUT"
poke "$AN" amend w1 --lands+ c.test.sh --reason 'no such flag'
expect_eq "AN-9 --lands+ is no flag of amend (exit 2), and --suites+ b.test.sh beside it still works (exit 0)" "2|0" \
  "$RC|$(poke "$AN" amend w1 --suites+ c.test.sh --reason 'c again'; echo "$RC")"
expect_contains "AN-9b …the refusal calls it unknown" "unknown argument for amend: --lands+" "$OUT"
AN4="$(make_repo amend-plan-row)"; new_roster "$AN4"
AN4_P="$(vc_plan "$AN4" '| T5 | 4 | build | the fifth build | implementor | — | 30 | REQ-1 | lib/e.sh | pending | — | — |')"; vc_15 "$AN4" "$AN4_P"
poke "$AN4" amend T5 --files+ lib/f.sh --reason 'before dispatch'
expect_eq "AN-10 a plan row not yet dispatched is refused (exit 1), naming the plan's Files cell" "1|1" \
  "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c "is not dispatched yet: its Files cell in the plan")"

section "§REVIEW-FILES §FILES-UNHELD: each verb a close meets writes its cell, or names the edit that does"
vc_cell() { s48_row "$VC_P" "$1" | cut -d'|' -f"$2"; }  # <row> <4 task | 8 Files | 9 artifact>
VC="$(make_repo verb-cells)"; ( cd "$VC" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
VC_REC=".bionic/docs/record/wave-01-fixture"
VC_P="$(vc_plan "$VC" \
  '| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | lib/a.sh | landed | — | — |' \
  '| T2 | 4 | build | the second build | implementor | — | 30 | REQ-1 | lib/b.sh | active | — | — |' \
  '| T3 | 4 | build | the third build | implementor | — | 30 | REQ-1 | lib/c.sh | landed | — | — |')"
vc_15 "$VC" "$VC_P"; new_roster "$VC"
printf '%s\n' "$(roster_row_fixture session="$SID" name=w-T2 agent_id=a-w-T2 launched_at=2026-10-22T10:00:00Z row=T2 plan="$VC_P" files=lib/b.sh suites_allowed=b.test.sh suites_source=declared)" >> "$(roster_of "$VC")"
printf '%s\n' "$(roster_row_fixture session="$SID" name=w-T3 agent_id=a-w-T3 launched_at=2026-10-22T10:00:00Z row=T3 plan="$VC_P" files=lib/c.sh suites_allowed=c.test.sh suites_source=declared)" >> "$(roster_of "$VC")"
s20_ack "$VC" w-T3 2026-10-22T11:00:00Z

VC_THREE="$VC_REC/critic-evidence.md, $VC_REC/critic-adversarial.md, $VC_REC/critic-structure.md"
TA_PASTE=1 ta_add "$VC" T6 6 review "the critic's review. The critic reads the run once." critic — 30 REQ-1 — head
expect_eq "RF-0 setup: task-add of a review row on the single-rigor plan exits 0" "0" "$RC"
expect_eq "RF-1 AC-9.1 the row's Files hold one record per question the rigor deals, evidence, adversarial, structure" \
  "$VC_THREE" "$(vc_cell T6 8)"
expect_eq "RF-1b …and its artifact cell names the first, the record its landing takes" "$VC_REC/critic-evidence.md" "$(vc_cell T6 9)"
ta_add "$VC" T7 6 review "a review on one record. The critic writes one record." critic — 30 REQ-1 "$VC_REC/critic.md" head
s42_unchanged "RF-2 a review row written with one record for three questions" 1 "$VC_P"
expect_contains "RF-2b …and the refusal names the questions it owes a record each" "T7: its Files name 1 record(s), and a review row names one per question it owes (evidence adversarial structure)" "$OUT"
TA_PASTE=1 ta_add "$VC" T7 6 review "a review on its three records. The critic writes three records." critic — 30 REQ-1 "$VC_THREE" head
expect_eq "RF-3 control: a review row whose Files name its three records goes in as written, its artifact the first" \
  "0|$VC_THREE|$VC_REC/critic-evidence.md" "$RC|$(vc_cell T7 8)|$(vc_cell T7 9)"
VC_OWN="$VC_REC/T10-evidence.md, $VC_REC/T10-adversarial.md, $VC_REC/T10-structure.md"
TA_PASTE=1 ta_add "$VC" T10 6 review "A review on its own records. The critic writes its own three records." critic — 30 REQ-1 "$VC_OWN" head
expect_eq "RF-3b a review row whose Files already name one record of its own per question keeps those names verbatim, its artifact the first" \
  "0|$VC_OWN|$VC_REC/T10-evidence.md" "$RC|$(vc_cell T10 8)|$(vc_cell T10 9)"
expect_absent "RF-3c …and no rendered critic-<q>.md name is added beside them" "critic-" "$(vc_cell T10 8)"
TA_PASTE=1 ta_add "$VC" T8 5 verify "the floor. The regression runs once." test-runner — 30 REQ-1 —
expect_eq "RF-4 control: a verify row keeps the reader-row rule, one record named for the row, and no artifact cell written" \
  "0|$VC_REC/T8.md|—" "$RC|$(vc_cell T8 8)|$(vc_cell T8 9)"

# A re-read of fewer questions than the rigor deals declares them in the row's task cell, so the records owed are the
# declared ones; the plan is at `rigor: double`, with single (VC) as the control. Every refusal leaves the plan
# byte-identical.
VD="$(make_repo verb-double)"; ( cd "$VD" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
VD_P="$(vc_plan "$VD" '| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | lib/a.sh | landed | — | — |')"; vc_15 "$VD" "$VD_P"
sed -e 's/^rigor: .*/rigor: double/' "$VD_P" > "$VD_P.tmp" && mv "$VD_P.tmp" "$VD_P"
( cd "$VD" && git add -f "$VD_P" && git commit -qm "rigor double" ) >/dev/null 2>&1
new_roster "$VD"
VD_REC=".bionic/docs/record/wave-01-fixture"
vd_cell() { s48_row "$VD_P" "$1" | cut -d'|' -f"$2"; }  # <row> <4 task | 8 Files | 9 artifact>
expect_eq "RF-5 setup: the double plan reads rigor: double" "rigor: double" "$(/usr/bin/grep -m1 '^rigor:' "$VD_P")"
TA_PASTE=1 ta_add "$VD" T9 6 review "the auditor's re-read. The auditor reads the evidence once." w01-audit — 30 REQ-1 "$VD_REC/auditor-evidence.md" --questions evidence
expect_eq "RF-5 AC-5.1 task-add --questions evidence at double with one record is admitted (exit 0)" "0" "$RC"
verb_said
expect_contains "RF-5b …and the task cell carries questions: evidence" " · questions: evidence" "$(vd_cell T9 4)"
expect_eq "RF-5c …its Files keep the one record, and its artifact cell names it" "$VD_REC/auditor-evidence.md|$VD_REC/auditor-evidence.md" \
  "$(vd_cell T9 8)|$(vd_cell T9 9)"
VD_UNITS="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/units.sh"
expect_eq "RF-5d the units reader lifts the declaration off the row's record" "evidence" \
  "$(bash -c '. "$1" && units_questions "$(units_rows "$2" | awk -F"\t" "\$1 == \"T9\"")"' _ "$VD_UNITS" "$VD_P")"
TA_PASTE=1 ta_add "$VD" T11 6 review "the auditor's re-read. The auditor reads the evidence once." w01-audit — 30 REQ-1 — --questions evidence
expect_eq "RF-5e a declared row whose Files name no record is given the one record it owes" "0|$VD_REC/critic-evidence.md" "$RC|$(vd_cell T11 8)"
expect_eq "RF-5f …and the units reader reads no declaration off a row that declares none (T1), beside the positive above" "evidence|" \
  "$(bash -c '. "$1" && units_questions "$(units_rows "$2" | awk -F"\t" "\$1 == \"T9\"")"; printf "|"; units_questions "$(units_rows "$2" | awk -F"\t" "\$1 == \"T1\"")"' _ "$VD_UNITS" "$VD_P")"

VD_TWO="$VD_REC/critic-adversarial.md, $VD_REC/critic-structure.md"
TA_PASTE=1 ta_add "$VD" T12 6 review "the critic's code read. The critic reads the code once." critic — 30 REQ-1 "$VD_TWO" --questions adversarial,structure
expect_eq "RF-6 AC-5.2 --questions adversarial,structure with two records is admitted, the cell carrying both" "0|1" \
  "$RC|$(printf '%s' "$(vd_cell T12 4)" | /usr/bin/grep -c ' · questions: adversarial,structure')"
ta_add "$VD" T13 6 review "the critic's code read. The critic reads the code once." critic — 30 REQ-1 "$VD_REC/critic.md" --questions adversarial,structure
s42_unchanged "RF-6b …with one record it is refused" 1 "$VD_P"
expect_contains "RF-6c …the refusal naming both questions" "T13: its Files name 1 record(s), and a review row names one per question it owes (adversarial structure)" "$OUT"
TA_PASTE=1 ta_add "$VD" T13 6 review "the critic's code read. The critic reads the code once." critic — 30 REQ-1 — --questions adversarial,structure
expect_eq "RF-6d control: the same row with no Files is given one record per declared question, no more" "0|$VD_TWO" "$RC|$(vd_cell T13 8)"
# With no operand the rigor's full deal is owed; at double it is two roles', so no one reader can start the row.
TA_PASTE=1 ta_add "$VD" T14 6 review "the critic's whole read. The critic reads the run once." critic — 30 REQ-1 —
s42_unchanged "RF-7 a review row declaring no questions at double, whose full deal two roles hold, is refused" 1 "$VD_P"
expect_contains "RF-7b …naming each role's questions" "T14: evidence and adversarial and structure are dealt to different roles" "$OUT"

ta_add "$VD" T15 6 review "a mixed read. A reader reads it." critic — 30 REQ-1 "$VD_REC/critic-evidence.md, $VD_REC/critic-adversarial.md" --questions evidence,adversarial
s42_unchanged "RF-8 AC-5.2 --questions evidence,adversarial at double (the auditor's and the critic's) is refused as not dealt to one role" 1 "$VD_P"
expect_contains "RF-8b …naming the auditor's question" "evidence the auditor's" "$OUT"
expect_contains "RF-8c …and the critic's" "adversarial and structure the critic's" "$OUT"
ta_add "$VD" T15 6 review "the audit. The auditor reads it." w01-audit — 30 REQ-1 "$VD_REC/auditor-evidence.md, $VD_REC/auditor-adversarial.md" --questions evidence,adversarial
expect_eq "RF-8d …whichever agent the row names" "1" "$RC"

TA_PASTE=1 ta_add "$VC" T20 6 review "a single-rigor re-read. The critic reads one question." critic — 30 REQ-1 "$VC_REC/critic-adversarial.md" --questions adversarial
expect_eq "RF-9 at single the critic holds all three, so one declared question is admitted" "0|1" \
  "$RC|$(printf '%s' "$(vc_cell T20 4)" | /usr/bin/grep -c ' · questions: adversarial$')"
TA_PASTE=1 ta_add "$VC" T21 6 review "a single-rigor re-read. The critic reads two questions." critic — 30 REQ-1 — --questions structure,evidence
expect_eq "RF-9b …and a subset is declared in the dealing's order, evidence first" "0|$VC_REC/critic-evidence.md, $VC_REC/critic-structure.md" "$RC|$(vc_cell T21 8)"

ta_add "$VD" T16 5 verify "the floor. The regression runs once." test-runner — 30 REQ-1 — --questions evidence
s42_unchanged "RF-10 questions declared on a row that is not a review row are refused" 1 "$VD_P"
expect_contains "RF-10a …in the verb's own words, naming the row's kind" "T16 is a verify row" "$OUT"
ta_add "$VD" T16 6 review "the audit. The auditor reads it." w01-audit — 30 REQ-1 — --questions style
s42_unchanged "RF-10b a question outside the three is refused" 1 "$VD_P"
expect_contains "RF-10b2 …naming the words" "questions: style, which is no list of questions" "$OUT"
ta_add "$VD" T16 6 review "the audit. The auditor reads it." w01-audit — 30 REQ-1 — --questions evidence,evidence
s42_unchanged "RF-10c a question named twice is refused" 1 "$VD_P"
expect_contains "RF-10c2 …naming them" "questions: evidence,evidence, which is no list of questions" "$OUT"
ta_add "$VD" T16 6 review "the audit. The auditor reads it." w01-audit — 30 REQ-1 — --questions evidence --born 'review S3 off'
s42_unchanged "RF-10e a declared question and a born rating outside the plan's fix-policy: refused by the policy" 1 "$VD_P"
expect_contains "RF-10e2 …by the policy" "fix-policy" "$OUT"

s42_snap "$VC" "$VC_P"
poke "$VC" amend w-T3 --files+ lib/c3.sh --reason 'the closed contract'
VC_AREF="$OUT"
expect_eq "FU-4 amend on a closed contract is refused (exit 1)" "1" "$RC"
expect_contains "FU-4b …and names the edit of the Files cell of the row its contract held" "edit the Files cell of T3 in the plan" "$VC_AREF"
expect_absent "FU-4c …not a new dispatch" "dispatch the work again" "$VC_AREF"

section "§REREAD-PASS: a second pass of a question, <stem>-<n>.md beside the row's <stem>.md, registers with no amend"
# A review row T6 whose Files and whose reviewer's roster row name critic-adversarial.md alone. The reviewer reads
# twice: the second record is critic-adversarial-2.md in the same folder, and `proof-add review` takes it as the
# question's newest reading with no amend first. units_pass_of is the one rule: n a number from 2, the same folder,
# the same stem, .md and nothing after it; every other name stays refused.
RP_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RP_ADV="$S59_REL/critic-adversarial.md"
s59_world rp-reread "" "| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | a.sh | — | — | landed |  |" \
  "| T6 | 6 | review | the critic's read | — | — | 30 | REQ-1 | $RP_ADV | — | — | pending | approval:plan, live:head:adversarial |"
RP="$R59W"; RP_P="$P59W"; RP_DIR="$RP/$S59_REL"; RP_LOG="$(plan_fixture_log "$RP_P")"
rp_roster() {  # <name> <files> -> a confirmed critic dealt adversarial, its deliverable and Files the given record
  printf '%s|questions=adversarial\n' "$(roster_row_fixture session="$SID" name="$1" agent_id="a-$1" subagent_type=bionic:critic \
    status=confirmed deliverable="$2" files="$2")" >> "$(roster_of "$RP")"
}
rp_roster w-crit "$RP_ADV"; rp_roster w-other "$S59_REL/other-adversarial.md"
rp_launch() { bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append dispatch row=T6 name=w-crit brief=b sum=s' _ "$BIONIC_HOOKS_DIR/../payload/scripts/lib" "$RP_LOG"; }
rp_launch
rp_rec() {  # <file name> <from> <to> -> a passing adversarial reading of <from>..<to> in the record folder
  printf '# reading\n\nreviewed: %s..%s\nquestion: adversarial\nresult: pass\nscope: piece\n\nthe pass\n' "$2" "$3" > "$RP_DIR/$1"
}
rp_add() { poke "$RP" proof-add review "record/wave-01-fixture/$1" --question adversarial --reader "${2:-w-crit}"; }
rp_regs() { /usr/bin/grep -c "^run/v1|ev=proof|kind=review|.*|evidence=record/wave-01-fixture/$1|" "$RP_LOG"; }
rp_amends() { /usr/bin/grep -c '|what=amend|' "$RP_LOG"; }
RP_BASE="$(git -C "$RP" rev-parse "$S59W_A^")"
rp_rec critic-adversarial.md "$RP_BASE" "$S59W_C"; rp_add critic-adversarial.md
expect_eq "rf9-0 control: the first pass, the record the row's Files name, registers (exit 0), its proof in the log once" "0|1" \
  "$RC|$(rp_regs critic-adversarial.md)"
verb_said
# A fix lands (D) and the reviewer reads again, to the new head.
( printf 'D\n' >> "$RP/.worktrees/01-fixture/a.sh" && git -C "$RP/.worktrees/01-fixture" commit -qam "landing D" ) >/dev/null 2>&1
RP_D="$(git -C "$RP/.worktrees/01-fixture" rev-parse HEAD)"; rp_launch
rp_rec critic-adversarial-2.md "$RP_BASE" "$RP_D"; rp_add critic-adversarial-2.md
RP_OUT="$OUT"
expect_eq "rf9 a second pass registers as the question's newest reading, rc 0, no amend line" "0|1|0" \
  "$RC|$(rp_regs critic-adversarial-2.md)|$(rp_amends)"
verb_said "$RP_OUT"
expect_contains "rf9-back …and returns the relaunched review row it read for" "T6 back to pending" "$RP_OUT"
expect_contains "rf9a …the newest reading of adversarial is the second pass, at the head" \
  "evidence=record/wave-01-fixture/critic-adversarial-2.md question=adversarial reader=w-crit" "$(s46_proved "$RP_P" | tail -1)"
for rp_c in "critic-adversarial-x.md@rf9b a suffix that is not a number" "critic-adversarial-1.md@rf9c a first pass numbered 1" \
            "critic-adversarial-02.md@rf9d a number written with a leading nought" "critic-adversarial-2.md.sh@rf9e a pass name with a suffix after .md" \
            "other-adversarial-2.md@rf9f the pass of another stem"; do
  rp_f="${rp_c%%@*}"; rp_rec "$rp_f" "$RP_BASE" "$RP_D"; rp_add "$rp_f"
  expect_eq "${rp_c#*@} is no pass of the reviewer's record: refused (exit 1), nothing registered" "1|0" "$RC|$(rp_regs "$rp_f")"
  expect_contains "${rp_c#*@}: …the refusal says the record is not the reviewer's" "was not written by the reviewer w-crit" "$OUT"
  expect_contains "${rp_c#*@}: …and names the first reading's spelling" "$RP_ADV" "$OUT"
  expect_contains "${rp_c#*@}: …and the numbered form of a later reading" "${RP_ADV%.md}-<n>.md" "$OUT"
done
mkdir -p "$RP/.bionic/docs/record/wave-02-other"
rp_rec ../wave-02-other/critic-adversarial-2.md "$RP_BASE" "$RP_D"
poke "$RP" proof-add review record/wave-02-other/critic-adversarial-2.md --question adversarial --reader w-crit
expect_eq "rf9g a pass named for the stem in another folder is refused (exit 1)" "1" "$RC"
expect_contains "rf9g2 …as not the reviewer's" "was not written by the reviewer w-crit" "$OUT"
rp_rec critic-adversarial-3.md "$RP_BASE" "$RP_D"; rp_add critic-adversarial-3.md w-other
expect_eq "rf9h a pass of a record the reader's row does not name (w-other holds other-adversarial.md) is refused (exit 1)" "1|0" \
  "$RC|$(rp_regs critic-adversarial-3.md)"
rp_add critic-adversarial-3.md
expect_eq "rf9h2 …and the same third pass by the reader holding the stem registers (exit 0), with still no amend line" "0|1|0" \
  "$RC|$(rp_regs critic-adversarial-3.md)|$(rp_amends)"

# The rule itself, asked of the one owner: rc 0 a pass of an entry of the cell, 1 not.
RP_UNITS="$BIONIC_HOOKS_DIR/../payload/scripts/lib/units.sh"
rp_pass() { bash -c '. "$1" && units_pass_of "$2" "$3"; echo "$?"' _ "$RP_UNITS" "$1" "$2" 2>/dev/null; }
RP_CELL="a.sh, $RP_ADV"
expect_eq "rf9i units_pass_of: <stem>-2.md and <stem>-12.md beside <stem>.md are passes (rc 0)" "0|0" \
  "$(rp_pass "$RP_CELL" "$S59_REL/critic-adversarial-2.md")|$(rp_pass "$RP_CELL" "$S59_REL/critic-adversarial-12.md")"
expect_eq "rf9j …and -1, -x, -02, a suffix after .md, another stem, another folder, the record itself and a code path are not (rc 1)" \
  "1|1|1|1|1|1|1|1" \
  "$(for p in critic-adversarial-1.md critic-adversarial-x.md critic-adversarial-02.md critic-adversarial-2.md.sh other-adversarial-2.md; do
       printf '%s|' "$(rp_pass "$RP_CELL" "$S59_REL/$p")"; done
     printf '%s|' "$(rp_pass "$RP_CELL" .bionic/docs/record/wave-02-other/critic-adversarial-2.md)" "$(rp_pass "$RP_CELL" "$RP_ADV")"
     rp_pass "$RP_CELL" a-2.sh)"
POKE_BOUND="$RP_BOUND_WAS"

section "§LATER-RECORD: a review row of a question already read is given that reading's own record, the next free numbered name"
# On the single-rigor plan of §REVIEW-FILES the rendered Files name one record per question. A question with a
# registered reading is named `critic-<q>-<n>.md`, n the next number from 2 past its newest reading's; a question
# with none keeps `critic-<q>.md`, so the three questions of one row are numbered each on its own.
LR_REC="$VC_REC"
lr_cell() { s48_row "$VC_P" "$1" | cut -d'|' -f"$2"; }  # <row> <8 Files | 9 artifact>
lr_read() {  # <record name> <question> -> a registered passing reading of <question> in the record folder
  sp_fact "$VC_P" "proved: kind=review head=abcdef1234 at=2026-10-22T12:00:00Z evidence=record/wave-01-fixture/$1 question=$2 reader=critic result=pass scope=whole"
}
lr_read critic-evidence.md evidence
TA_PASTE=1 ta_add "$VC" T14 6 review "the critic's second read. The critic reads the run again." critic — 30 REQ-1 — head
expect_eq "LR-1 AC-7.1 a review row of a question with one registered reading names the second reading's record, the other questions' first"   "0|$LR_REC/critic-evidence-2.md, $LR_REC/critic-adversarial.md, $LR_REC/critic-structure.md" "$RC|$(lr_cell T14 8)"
verb_said
expect_eq "LR-1b …its artifact cell, the record its landing takes, is that second record" "$LR_REC/critic-evidence-2.md" "$(lr_cell T14 9)"
lr_read critic-evidence-2.md evidence; lr_read critic-adversarial.md adversarial
TA_PASTE=1 ta_add "$VC" T15 6 review "the critic's third read. The critic reads the run again." critic — 30 REQ-1 — head
expect_eq "LR-2 …a question read twice is named for its third reading, one read once for its second, one unread for its first"   "0|$LR_REC/critic-evidence-3.md, $LR_REC/critic-adversarial-2.md, $LR_REC/critic-structure.md|$LR_REC/critic-evidence-3.md" \
  "$RC|$(lr_cell T15 8)|$(lr_cell T15 9)"
poke "$VC" brief T15 lr-T15
LR_BRIEF="$(cat "$VC/$VC_REC/briefs/lr-T15.md" 2>/dev/null)"
expect_contains "LR-3 the brief of that row names the third reading as its expected artifact" "Expected artifact: $LR_REC/critic-evidence-3.md" "$LR_BRIEF"
TA_PASTE=1 ta_add "$VC" T16 6 review "the critic's read of the code. The critic reads the code once." critic — 30 REQ-1 — --questions structure
expect_eq "LR-4 a row declaring only structure, read none, is named for the first reading, though the others were read" \
  "0|$LR_REC/critic-structure.md" "$RC|$(lr_cell T16 8)"

section "§ADV-LISTED: the adversarial reviewer's checks say a finding of a kind that can be listed names every case and how the list was made, and a guardrail's fix is written as what may pass"
ADV_PAGE="payload/context/checks-adversarial.md"
adv_kind() { /usr/bin/grep -o 'A finding about a kind that can be listed[^.]*\.' "$1" 2>/dev/null; }
adv_guard() { /usr/bin/grep -o 'A guardrail'"'"'s fix is written[^.]*\.' "$1" 2>/dev/null; }
expect_contains "ADV-1 the rendered page names every case of a listable kind in one sentence" "names every case" "$(adv_kind "$SEV_REPO/$ADV_PAGE")"
expect_contains "ADV-1b …that sentence says how the list was made" "says how the list was made" "$(adv_kind "$SEV_REPO/$ADV_PAGE")"
expect_eq "ADV-1c …and it is one sentence" "1" "$(adv_kind "$SEV_REPO/$ADV_PAGE" | wc -l | tr -d ' ')"
expect_contains "ADV-2 the page writes a guardrail's fix as what may pass, in one sentence" "what may pass" "$(adv_guard "$SEV_REPO/$ADV_PAGE")"
expect_eq "ADV-2b …and it is one sentence" "1" "$(adv_guard "$SEV_REPO/$ADV_PAGE" | wc -l | tr -d ' ')"
expect_contains "ADV-3 the block holds the sentences, so the page is rendered from it" "names every case" "$(adv_kind "$SEV_REPO/agents-src/blocks/checks-adversarial.md")"
expect_eq "ADV-3b …both of them, as the page does" "$(adv_kind "$SEV_REPO/$ADV_PAGE")|$(adv_guard "$SEV_REPO/$ADV_PAGE")" \
  "$(adv_kind "$SEV_REPO/agents-src/blocks/checks-adversarial.md")|$(adv_guard "$SEV_REPO/agents-src/blocks/checks-adversarial.md")"
ADV_PLAIN="$(sev_render plain)"; ADV_TREE="${ADV_PLAIN#*|}"; ADV_TREE="${ADV_TREE%/$SEV_PAGE}"
expect_eq "ADV-4 the render leaves the page as committed (render exit 0, page identical)" "0|0" \
  "${ADV_PLAIN%%|*}|$(cmp -s "$SEV_REPO/$ADV_PAGE" "$ADV_TREE/$ADV_PAGE"; echo $?)"

section "§RED-ROUTE: the refusal of an outside own-call fix prints the route of a fix born of a failed run"
RR="$(make_repo red-route)"; ( cd "$RR" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
RR_P="$(vc_plan "$RR" '| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | lib/a.sh | landed | — | — |')"; vc_15 "$RR" "$RR_P"
printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=record/x.log|owed=b.test.sh|at=2026-10-22T10:00:00Z\n' "$(git -C "$RR" rev-parse HEAD)" >> "$(plan_fixture_log "$RR_P")"
seal_fixture "$RR_P" "$(plan_fixture_log "$RR_P")"
printf '\n## T9 — Fix the red\n\ncause: the defect · belongs: lib · removes · removed by: the fix\nchanges: none\n' >> "$RR_P"
rr_row() { ta_put "$RR_P" "| T9 | 4 | build | Fix the red. It is green.$1 | — | 30 | REQ-1 | lib/zz.sh | — |"; }
rr_row ' · born: own'; poke "$RR" task-add T9 --born own
RR_CMD="${OUT##*run: }"; RR_CMD="${RR_CMD%%$'\n'*}"
expect_eq "RR-1 an own-call fix outside the plan is refused (exit 1), printing the command for the suite the red owes" \
  "1|bash ${BIONIC_HOOKS_DIR}/session-poker.sh task-add T9 --born regression:b.test.sh" "$RC|$RR_CMD"
rr_row ' · born: regression'; RR_RC=0; ( cd "$RR" && env CLAUDE_CODE_SESSION_ID="$SID" bash -c "$RR_CMD" ) >/dev/null 2>&1 || RR_RC=$?
expect_eq "RR-2 AC-14.1 the command as printed registers the fix (exit 0): one born event" "0|1" \
  "$RR_RC|$(/usr/bin/grep -c '|ev=born|row=T9|reason=regression b.test.sh|' "$(plan_fixture_log "$RR_P")" || :)"

section "§PROOF-USAGE: proof-add's usage says where its path is read from"
poke "$AN" proof-add
expect_contains "PU-1 proof-add with no operand names the docs root" "read from the docs root" "$OUT"

section "§APPROVED-ROW: a row that reads as the approved plan has it is noted for its faults and started; a row new or changed since answers for its own"
# A wait on a point with no reason is a fault of the row that waits. The approved plan holds five such rows; the verb
# refuses a fault only in a row the plan's approved text does not hold as it stands.
AR="$(make_repo approved-row)"; ( cd "$AR" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
ar_row() { printf '| %s | 4 | build | %s. It builds. | implementor | T2 | %s | REQ-1 | lib/%s.sh | pending | — | — |\n' "$1" "the row $1" "${2:-30}" "$1"; }
AR_P="$(vc_plan "$AR" \
  '| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | lib/a.sh | landed | — | — |' \
  '| T2 | 4 | test | The run. It proves. · point | test-runner | T1 | 30 | REQ-1 | record/T2.md | pending | — | — |' \
  "$(ar_row T3)" "$(ar_row T5)" "$(ar_row T7)" "$(ar_row T8)" "$(ar_row T9)")"
for ar_id in T3 T5 T7 T8 T9; do printf '\n## %s — the row %s\n\ncause: the defect it answers · belongs: lib · removed by: the fix\nchanges: none\n' "$ar_id" "$ar_id" >> "$AR_P"; done
vc_15 "$AR" "$AR_P"; new_roster "$AR"
AR_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
poke "$AR" task-add T3
expect_eq "AR-1 with no approved text kept, the row's own fault refuses it (exit 1), nothing born" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'T3 cannot run as written')"
bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "$AR_LIB" "$AR_P"
poke "$AR" task-add T3
expect_eq "AR-2 the same row as the approved plan holds it is born (exit 0) with a note, where it was refused" "0|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "note — judged at the plan's approval")"
verb_said
expect_eq "AR-3 five faults known: the first is printed whole, and one line counts the other four (2 note lines)" "2|1" \
  "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: note —')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'note — 4 more')"
poke "$AR" start T3 --role bionic:implementor
expect_eq "AR-3b a held row's start is refused (exit 1), naming its wait" "1|1" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'row T3 waits on T2')"
sed -i '' 's/^| T5 \(.*\)| 30 | REQ-1/| T5 \1| 45 | REQ-1/' "$AR_P"
poke "$AR" task-add T5
expect_eq "AR-4 the row edited after the approval is refused (exit 1) for its own fault" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'T5 cannot run as written')"
awk -v row="$(/usr/bin/grep '^| T9 ' "$AR_P" | sed 's/T9/T6/g')" '{ print } /^\| T9 / { print row }' "$AR_P" > "$AR_P.new" && mv "$AR_P.new" "$AR_P"
printf '\n## T6 — the row T6\n\ncause: the defect it answers · belongs: lib · removed by: the fix\nchanges: none\n' >> "$AR_P"
poke "$AR" task-add T6
verb_said
expect_eq "AR-5 a row new since the approval is refused (exit 1) for its own fault" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'T6 cannot run as written')"

section "§START-WAITS: start gives a review row the wait the tick gives, and names brief for one held for its failed reading"
s59_world sw "proved: kind=review head=@A at=2026-10-04T10:01:00Z evidence=$S59_REL/w.md question=adversarial reader=w-crit result=fail scope=whole" \
  "$S60_T1" "$(s59w_q T3 adversarial)" "$S59W_T5"
poke "$R59W" start T3; SW_S="$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'session-poker.sh brief T3')|$(printf '%s\n' "$OUT" | sed -n 's/.*waits on \(.*\); brief draws.*/\1/p')"
s60_tick; SW_T="$(printf '%s\n' "$OUT" | sed -n 's/.*WAIT T3 — //p')"
expect_nonempty "SW-0 the tick's wait line is read" "$SW_T"
expect_eq "SW-1 start (exit 1) says the tick's wait and names brief" "1|1|$SW_T" "$SW_S"

section "§GRANT-WORDS: an act no option may grant is refused in the list's own words"
GW="$(make_repo grant-words)"; git -C "$GW" commit -q --allow-empty -m i; s34_plan "$GW" 4 >/dev/null
gw() { bash -c '. "$1/owed.sh" && OWED_GRANTABLE="$OWED_GRANTABLE$2" && owed_grantable act:sweep-1; printf "%s|" $?; owed_grantable_words' _ "${S46_LIB%/*}" "$1"; }
GW_W="$(gw '')"; poke "$GW" decisions put D1 'a grant' --holds none --options 2 --grants 1=act:land-T5
expect_eq "GW-1 the refusal (exit 1) says the list" "1|an end of the run, a lift of the order|1|1" \
  "${GW_W%%, a drop*}|$RC|$(printf '%s' "$OUT" | /usr/bin/grep -cF "only ${GW_W#*|}.")"
GW_A="$(gw $'\na sweep|act:sweep-*')"
expect_eq "GW-2 an act added is granted and said" "0|, a sweep" "${GW_A%%|*}|${GW_A: -9}"

finish
