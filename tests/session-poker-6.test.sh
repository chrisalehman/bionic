#!/bin/bash
# Tests for hooks/session-poker.sh — shard 6: §SEV, §FLAG-FINDING, §CAUSES, §NO-DEBT, §LINE-TELL, §COPIED-LOG, §TYPED-ANSWER, §BRIEF-PINS,
# §AMEND-NARROW, §REVIEW-FILES, §RED-ROUTE, §RULED, §REFRAME. Shard 6; the suite's design is in tests/session-poker.test.sh's header.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
for l in bound-marker roster-row swept-marker live-answer regression-fixture plan-fixture run-log fixed-reading; do . "$(dirname "$0")/lib/$l.sh"; done

# W2_POKER_UNDER_TEST=/tmp/mutant.sh runs the suite against a mutated copy.
POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"

S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
. "$(dirname "$0")/session-poker.prelude.sh"
verb_said() { [ "$RC" = 0 ] || printf '      the verb said: %s\n' "${1-$OUT}" | head -4; }

section "§SEV §FACT-rate §FACT-table §FACT-derive §FACT-shown §FACT-old §CUR8-sev: a reading pushed the severity scale carries each cause's severity and reach, and registers with no outcome whatever they are: its result says only whether it rates a cause (AC-8.1, AC-8.3, AC-8.4, AC-8.5, AC-8.6, AC-8.8, AC-5.2)"
# With `severity` in the reader row's `pushed=`, `proof-add review` requires the cause form: `causes: <n>`, that many
# `cause:` lines with their places and answers, and a `shown:` line for each cause with a place in a file. A reader's
# rating is final (an `unsure:` line is read by nothing) and settles nothing: the result is `flag` with a cause and
# `pass` with none, and `result: fail`, a word that differs or a `priority:` line is refused. A reader with no `severity` push registers as before.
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
SEV_RECS="r-ok r-nosev r-noreach r-s5 r-maybe r-count r-none r-twice r-where r-pri-bad
t-S1-on t-S1-off t-S2-on t-S2-off t-S3-on t-S3-off t-S4-on t-S4-off
d-rated-fail d-rated-pass d-none-flag d-none-fail d-none-pass sh-dash sh-noshown sh-unsure sh-defer-unsure f-said c-fix c-later
r-said-none r-said-twice s-nosaid s-nofix s-said h-1 h-2 h-3 cz-one cz-uncaused cz-tworated cz-nomet
cz-older cz-older-none cz-older-lines cz-rated-place"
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
sev_c() {  # <n> <S> <reach> <title> [<place>...] -> the lines of one cause, its sentence its title
  fr_cause "$1" "$2" "$3" yes "$4" "${@:5}"; printf 'sentence: %s %s\n' "$1" "$4"
}
sev_add() {
  poke "$RSEV" proof-add review "record/wave-01-fixture/$1.md" --question "${SEV_Q:-adversarial}" --reader "${2:-sev-crit}"
}
sev_last() { s46_proved "$PSEV" | tail -1; }
sev_lines() { bash -c '. "$1"; proof_findings_standing "$2"' _ "$SEV_LIB" "$PSEV" 2>/dev/null; }  # the standing causes, each at its state
sev_evs() { /usr/bin/grep -c "|ev=finding|ref=record/wave-01-fixture/$1" "$(plan_fixture_log "$PSEV")"; }  # <record>[#<n>] -> its finding events in the run's log
sev_call() {  # <name>.md#<n> <fix|defer> -> the orchestrator's call on that cause, in the run's log
  local log; log="$(plan_fixture_log "$PSEV")"
  fr_call "record/wave-01-fixture/$1" "$2" orchestrator 2026-10-06T12:30:00Z >> "$log"; seal_fixture "$PSEV" "$log"
}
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
RSEVA_P="$(vc_plan "$RSEVA" '| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | hooks/a.sh | active | — | — |')"; vc_15 "$RSEVA" "$RSEVA_P"
s30_row "$RSEVA" subagent_type=bionic:critic questions=adversarial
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

sev_rec r-ok flag "causes: 1" "$(sev_c 1 S3 off 'a message misnames the flag' lib/a.sh:3)" "shown: 1 bash lib/a.sh"
s42_snap "$RSEV" "$PSEV"; sev_add r-ok
expect_eq "SEV-rate0 §FACT-rate a pushed reader's record with one rated cause registers (exit 0)" "0" "$RC"
expect_regex "SEV-rate0b …its proof line carries the reviewer's flag" "evidence=record/wave-01-fixture/r-ok.md question=adversarial reader=sev-crit result=flag scope=piece$" "$(sev_last)"
sev_rec r-nosev flag "causes: 1" "cause: 1 off no severity at all"
sev_rec r-noreach flag "causes: 1" "cause: 1 S3 lib/a.sh:3 no reach"
sev_rec r-s5 flag "causes: 1" "cause: 1 S5 off a fifth severity"
sev_rec r-maybe flag "causes: 1" "cause: 1 S3 maybe a third reach"
sev_rec r-count flag "causes: 2" "$(sev_c 1 S3 off 'one of two')"
sev_rec r-none fail
sev_rec r-twice flag "causes: 2" "$(sev_c 1 S3 off 'one')" "cause: 1 S4 off again"
sev_rec r-where flag "causes: 1" "$(sev_c 1 S3 off 'a path with no line' lib/a.sh)"
sev_rec r-said-none flag "causes: 1" "$(sev_c 1 S3 off 'one')" "sentence: 2 a sentence for no cause"
sev_rec r-said-twice flag "causes: 1" "$(sev_c 1 S3 off 'one')" "sentence: 1 a second way to say it"
# Each case is <file>@<what it lacks>@<what the refusal says>.
for c in "r-nosev@no severity@rates cause 1 'off'" "r-noreach@no reach@the reach 'lib/a.sh:3'" \
         "r-s5@a severity outside S1 to S4@rates cause 1 'S5'" "r-maybe@a reach outside on and off@the reach 'maybe'" \
         "r-count@a count that differs from its lines@says causes: 2 but holds 1 cause: lines" \
         "r-none@no count at all@carries no causes: <n> line" "r-twice@a cause numbered twice@gives cause 1 twice" \
         "r-where@a location that is neither path:line nor -@names 'lib/a.sh' where finding 1 takes" \
         "r-said-none@a sentence: line naming no cause@has a sentence: line for cause 2, which it does not hold" \
         "r-said-twice@two sentence: lines for one cause@gives cause 1 two sentence: lines"; do
  f="${c%%@*}"; rest="${c#*@}"; why="${rest%%@*}"; want="${rest#*@}"
  s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "SEV-rate §FACT-rate AC-8.1 a pushed reader's record with $why ($f)" 1 "$PSEV"
  expect_contains "SEV-rate …$f says why" "$want" "$OUT"
done

for c in S1:on S1:off S2:on S2:off S3:on S3:off S4:on S4:off; do
  s="${c%:*}"; r="${c#*:}"
  sev_rec "t-$s-$r" flag "causes: 1" "$(sev_c 1 $s $r "the $s $r cell" lib/a.sh:7)" "shown: 1 bash lib/a.sh --cell"
  sev_add "t-$s-$r"
  expect_eq "SEV-table §FACT-table AC-8.3 $s $r registers flag (exit 0), its cause standing with no call and the command that gives one named" \
    "0|flag|record/wave-01-fixture/t-$s-$r.md#1 $s $r unweighed \"the $s $r cell\"|1" \
    "$RC|$(sev_last | sed -n "s/.*t-$s-$r.md .* result=\([a-z]*\) .*/\1/p")|$(sev_lines | /usr/bin/grep "^record/wave-01-fixture/t-$s-$r.md#1 ")|$(printf '%s\n' "$OUT" | /usr/bin/grep -F 'rates causes with no call yet (1)' | /usr/bin/grep -cF "finding-move record/wave-01-fixture/t-$s-$r.md#<n> <fix|defer> --why '<why>'")"
done
sev_call t-S4-off.md#1 defer
expect_eq "SEV-table2 no registration writes an outcome to the run's log (a call given after it is read by the same count)" "0|1" \
  "$(sev_evs t-S2-off.md)|$(sev_evs t-S4-off.md)"
sev_rec r-pri-bad flag "causes: 1" "$(sev_c 1 S2 off 'a priority beside the rating')" "priority: 1 defer"
s42_snap "$RSEV" "$PSEV"; sev_add r-pri-bad
s42_unchanged "SEV-table3 §FACT-table AC-8.3 a record that writes a priority" 1 "$PSEV"
expect_contains "SEV-table3b …told to remove the line" "writes a priority (priority: 1 defer); a call says what becomes of a cause, so remove the line" "$OUT"

sev_rec s-nosaid flag "causes: 2" "$(sev_c 1 S3 on 'a side path breaks')" "$(fr_cause 2 S4 off no 'a typo')"
sev_rec s-nofix flag "causes: 1" "$(fr_cause 1 S1 on yes 'data lost' lib/a.sh:2)" "shown: 1 bash lib/a.sh --lose"
for c in "s-nosaid 2" "s-nofix 1"; do
  f="${c% *}"; n="${c#* }"
  cp "$(plan_fixture_log "$PSEV")" "$TMPROOT/sev-said-log"; s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "SEV-sentence a cause with no sentence: line, whatever its rating ($f)" 1 "$PSEV"
  expect_true "SEV-sentence …$f leaves the run's log as it was" cmp -s "$TMPROOT/sev-said-log" "$(plan_fixture_log "$PSEV")"
  expect_contains "SEV-sentence …$f names the cause and the line to write" "gives cause $n no sentence: line; write sentence: $n <what goes wrong for the person>" "$OUT"
done
sev_rec s-said flag "causes: 2" "$(sev_c 1 S3 on 'A side path stops working for you.')" "$(sev_c 2 S4 off 'A typo is shown to you.')"
sev_add s-said
expect_eq "SEV-sentence3 the same record with each cause's sentence registers (exit 0)" "0" "$RC"
expect_eq "SEV-sentence4 proof_findings gives each sentence as the seventh field" "1	A side path stops working for you.|2	A typo is shown to you." \
  "$(bash -c '. "$1"; proof_findings "$2"' _ "$SEV_LIB" "$SEV_DIR/s-said.md" | awk -F'\t' '{ print $1 "\t" $7 }' | paste -sd'|' -)"

sev_rec d-rated-fail fail "causes: 1" "$(sev_c 1 S1 on 'data lost' lib/a.sh:2)" "shown: 1 bash lib/a.sh --lose"
sev_rec d-rated-pass pass "causes: 1" "$(sev_c 1 S4 off 'a typo')"
sev_rec d-none-flag flag "causes: 0"
sev_rec d-none-fail fail "causes: 0"
for c in "d-rated-fail@a cause of the gravest rating beside result: fail@says result: fail beside a cause@flag" \
         "d-rated-pass@a cause of the least rating beside result: pass@says result: pass beside a cause@flag" \
         "d-none-flag@no cause beside result: flag@says result: flag beside no cause@pass" \
         "d-none-fail@no cause beside result: fail@says result: fail beside no cause@pass"; do
  f="${c%%@*}"; rest="${c#*@}"; why="${rest%%@*}"; want="${rest#*@}"
  s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "SEV-derive §FACT-derive AC-8.4 $why ($f)" 1 "$PSEV"
  expect_contains "SEV-derive …$f says what it wrote" "${want%@*}" "$OUT"
  expect_contains "SEV-derive …$f names the word to write" "write result: ${want#*@}." "$OUT"
done
sev_rec d-none-pass pass "causes: 0"
sev_add d-none-pass
expect_eq "SEV-derive2 …causes: 0 beside result: pass registers (exit 0)" "0" "$RC"
expect_regex "SEV-derive3 …and the derived result is the one on the proof line" "evidence=record/wave-01-fixture/d-none-pass.md .* result=pass scope=piece$" "$(sev_last)"

sev_read() {
  bash -c '. "$1"; proof_reading "$2" adversarial "" 1; echo " rc=$?"' _ "$1" "$2" 2>/dev/null
}
SEV_MUT="$(mktemp -d "$TMPROOT/sev-mut.XXXXXX")"
sed 's/\[ "\$rr" = "\$ans" \]/true/' "$SEV_LIB" > "$SEV_MUT/result.sh"
expect_eq "SEV-mut0b the result mutant differs in one line" "1" "$(diff "$SEV_LIB" "$SEV_MUT/result.sh" | /usr/bin/grep -c '^>')"
expect_contains "SEV-mut2 the library refuses a rated cause beside result: fail" "says result: fail beside a cause" "$(sev_read "$SEV_LIB" "$SEV_DIR/d-rated-fail.md")"
expect_regex "SEV-mut2b the result mutant runs, and admits that record as fail: §FACT-derive goes red without the refusal" \
  "^fail piece [0-9a-f]+ rc=0$" "$(sev_read "$SEV_MUT/result.sh" "$SEV_DIR/d-rated-fail.md")"

SEV_CK="${BIONIC_HOOKS_DIR}/../payload/context/checks-structure.md"
SEV_IDS="$(awk '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s); print s }' "$SEV_CK" 2>/dev/null)"
sev_st() {
  local f="$SEV_DIR/$1.md" r="$2" a="$3" i n=0 l; shift 3
  { printf '# reading\n\nreviewed: %s..%s\nquestion: structure\nresult: %s\nscope: piece\n' "${SEV_B:0:10}" "$SEV_C1" "$r"
    for i in $SEV_IDS; do n=$((n + 1)); if [ "$n" = 1 ]; then printf 'check: %s %s the reason\n' "$i" "$a"; else printf 'check: %s PASS nothing\n' "$i"; fi; done
    for l in "$@"; do printf '%s\n' "$l"; done; } > "$f"
}
sev_stread() { bash -c '. "$1"; proof_reading "$2" structure "$3" 1; echo " rc=$?"' _ "$SEV_LIB" "$SEV_DIR/$1.md" "$SEV_CK" 2>/dev/null; }
sev_st st-agree flag FLAG "causes: 1" "$(sev_c 1 S1 on 'the core path is wrong' lib/a.sh:5)" "shown: 1 bash lib/a.sh"
expect_regex "SEV-st1 a FLAG check beside a cause, whatever its rating: the reading reads as flag" "^flag piece [0-9a-f]+ rc=0$" "$(sev_stread st-agree)"
sev_st st-none pass PASS "causes: 0"
expect_regex "SEV-st1b …and every check PASS beside none reads as pass" "^pass piece [0-9a-f]+ rc=0$" "$(sev_stread st-none)"
SEV_ID1="$(printf '%s\n' "$SEV_IDS" | head -1)"
sev_st st-failcheck flag FAIL "causes: 1" "$(sev_c 1 S2 on 'the core path is wrong')"
sev_st st-passcheck flag PASS "causes: 1" "$(sev_c 1 S3 on 'only a side path')"
sev_st st-flagnone pass FLAG "causes: 0"
sev_st st-failnone pass FAIL "causes: 0"
for c in "st-failcheck@gives check: $SEV_ID1 FAIL; a check answers FLAG beside a cause and PASS beside none, so write $SEV_ID1 FLAG" \
         "st-passcheck@rates a cause and gives no FLAG check" \
         "st-flagnone@gives check: $SEV_ID1 FLAG beside no cause; rate the cause it found, or write $SEV_ID1 PASS" \
         "st-failnone@gives check: $SEV_ID1 FAIL; a check answers FLAG beside a cause and PASS beside none, so write $SEV_ID1 PASS"; do
  SEV_OUT="$(sev_stread "${c%%@*}")"
  expect_contains "SEV-st2 ${c%%@*} is refused, told what to write" "${c#*@}" "$SEV_OUT"
  expect_eq "SEV-st2b …in one line" "1" "$(printf '%s\n' "$SEV_OUT" | wc -l | tr -d ' ')"
done

sev_rec sh-noshown flag "causes: 1" "$(sev_c 1 S2 on 'no command' lib/a.sh:4)"
sev_rec sh-unsure flag "causes: 1" "$(sev_c 1 S1 off 'two runs at once lose data' lib/a.sh:4)" "unsure: 1 the race needs two machines"
for f in sh-noshown sh-unsure; do
  s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "SEV-shown §FACT-shown AC-8.6 a cause in a file with no command, beside an unsure: line or not ($f)" 1 "$PSEV"
  expect_contains "SEV-shown3 …$f names the line to write" "gives cause 1 no shown: line; write shown: 1 <command>" "$OUT"
  expect_absent "SEV-shown3b …$f and the refusal offers no unsure: line" "unsure:" "$OUT"
done
sev_rec sh-dash flag "causes: 1" "$(sev_c 1 S1 on 'no place to name')"
sev_add sh-dash
expect_eq "SEV-shown2 a cause of the gravest rating that is in no file registers with no command (exit 0)" "0" "$RC"
sev_rec sh-defer-unsure flag "causes: 2" "$(sev_c 1 S3 on 'a "quoted" word wrong')" "unsure: 1 which platforms" "$(sev_c 2 S4 on 'a typo')"
sev_add sh-defer-unsure
expect_eq "SEV-shown4 an unsure: line is read by nothing: both causes stand with no call, a quote in a title said single" \
  "0|record/wave-01-fixture/sh-defer-unsure.md#1 S3 on unweighed \"a 'quoted' word wrong\"|record/wave-01-fixture/sh-defer-unsure.md#2 S4 on unweighed \"a typo\"" \
  "$RC|$(sev_lines | /usr/bin/grep -F 'record/wave-01-fixture/sh-defer-unsure.md#' | paste -sd'|' -)"
expect_contains "SEV-said the registration names each of them, in one line" "sh-defer-unsure.md rates causes with no call yet (1, 2)" "$OUT"
sev_call sh-defer-unsure.md#1 defer
sev_rec f-said flag "causes: 2" "$(sev_c 1 S3 on 'the first limit')" "$(sev_c 2 S2 off 'the second limit')"
sev_add f-said; sev_call f-said.md#2 defer

# An evidence reader the recorder places is pushed the severity scale, so its record is rated like any review's.
printf '%s|questions=evidence\n' "$(roster_row_fixture session="$SID" name=sev-aud agent_id=a-sev-aud subagent_type=bionic:auditor \
  files="$(sev_files "e-ok e-nosaid")")" >> "$SEV_RS"
jq -n --arg s "$SID" --arg c "$RSEV" '{session_id:$s, transcript_path:"/x.jsonl", cwd:$c, agent_id:"a-sev-aud", agent_type:"bionic:auditor", hook_event_name:"SubagentStart"}' \
  | ( cd "$RSEV" && env CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= bash "${BIONIC_HOOKS_DIR}/execution-recorder.sh" >/dev/null 2>&1 )
SEV_Q=evidence
sev_rec e-nosaid flag "causes: 1" "$(fr_cause 1 S3 on yes 'a side path breaks')"
s42_snap "$RSEV" "$PSEV"; sev_add e-nosaid sev-aud
s42_unchanged "(sev9b) an evidence cause with no sentence: line is refused" 1 "$PSEV"
expect_contains "(sev9b) …naming the cause" "record/wave-01-fixture/e-nosaid.md gives cause 1 no sentence: line" "$OUT"
sev_rec e-ok flag "causes: 1" "$(fr_cause 1 S3 on yes 'a side path breaks')" "sentence: 1 A side path stops working for you."
sev_add e-ok sev-aud; SEV_RC9="$RC"; SEV_E9="record/wave-01-fixture/e-ok.md#1"; SEV_Q=""
sev_call e-ok.md#1 defer; poke "$RSEV" finding-move "$SEV_E9" stated "A side path stops working for you."
expect_eq "(sev9) an evidence cause called to ship keeps the sentence stated for it, the one known-limits-part prints" "0|A side path stops working for you.|1" \
  "$SEV_RC9|$(bash -c '. "$1"; proof_finding_stated "$2" "$3"' _ "$SEV_LIB" "$PSEV" "$SEV_E9")|$(sev_lines | /usr/bin/grep -c "^$SEV_E9 S3 on defer ")"

SEV_OWED="$(sev_lines)"
expect_contains "SEV-owed the standing findings print the newest pass's cause at its call" \
  'record/wave-01-fixture/f-said.md#2 S2 off defer "the second limit"' "$SEV_OWED"
expect_contains "SEV-owed2 …and one called to ship of a pass a newer one replaced, unrestated and unsettled, still stands" \
  "record/wave-01-fixture/sh-defer-unsure.md#1 S3 on defer" "$SEV_OWED"
expect_eq "SEV-owed3 …each finding once" "1" \
  "$(printf '%s\n' "$SEV_OWED" | /usr/bin/grep -c 'f-said.md#1 ')"

sev_rec o-fail fail
sev_add o-fail old-crit
expect_eq "SEV-old §FACT-old AC-8.8 a record with a result and no findings, from a reader with no pushed= key, registers (exit 0)" "0" "$RC"
expect_regex "SEV-old2 …with its result as written" "evidence=record/wave-01-fixture/o-fail.md question=adversarial reader=old-crit result=fail scope=piece$" "$(sev_last)"
sev_rec o-findings fail "findings: 1" "finding: 1 S4 off - finding lines the old reading ignores"
sev_add o-findings old-crit
expect_eq "SEV-old3 …finding lines in such a record are ignored: it registers (exit 0)" "0" "$RC"
expect_regex "SEV-old4 …with result: fail as written, though S4 off alone would derive flag" "o-findings.md .* result=fail scope=piece$" "$(sev_last)"
expect_eq "SEV-old5 …and writes no outcome of its finding (the count reads the call on another record)" "0|1" "$(sev_evs o-findings.md)|$(sev_evs f-said.md)"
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
# through the verb, so the judge reads the result the calls on its causes give.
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
sev_rec c-fix flag "causes: 2" "$(sev_c 1 S2 on 'the core path gives a wrong answer' lib/a.sh:9)" "shown: 1 bash lib/a.sh --core" \
  "$(sev_c 2 S4 off 'a comment misstates it')"
sev_add c-fix; sev_call c-fix.md#1 fix; sev_call c-fix.md#2 defer
expect_eq "SEV-cur0 a reading that rates two causes registers as flag (exit 0), one then called to fix and one to ship" "0|flag" \
  "$RC|$(sev_last | sed -n 's/.* result=\([a-z]*\) .*/\1/p')"
sev_cur 7; s42_snap "$RSEV" "$PSEV"
poke "$RSEV" current 8
s42_unchanged "SEV-cur §CUR8-sev AC-8.5 the newest adversarial fact holds a cause called to fix: current 8" 1 "$PSEV"
expect_contains "SEV-cur2 …naming that reading failing" \
  "$(printf 'review\tadversarial\tbionic:critic\tpiece\tfailing\trecord/wave-01-fixture/c-fix.md')" "$OUT"
# The registration of a reading that owes a call opens `waive:<question>`, the key the waive verb closes; a refusal keeps its one open
# round, the waive verb closes it, a refusal after the waiver is taken back opens none, and once the question holds,
# current 8 closes an item still open.
sev_owed() { ( cd "$RSEV" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && owed_list' _ "${SEV_LIB%/*}" ) 2>/dev/null; }
sev_store() { ( cd "$RSEV" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && owed_lines' _ "${SEV_LIB%/*}" ) 2>/dev/null; }
SEV_WKEYS="$(sev_owed | cut -f1)"
expect_contains "AW-1 T35 AC-2.2 the refusal on a failing question opens waive:<question>, the waive verb's key" \
  "waive:adversarial" "$SEV_WKEYS"
expect_absent "AW-1a …and none for the questions that hold (same reader)" "waive:evidence" "$SEV_WKEYS"
expect_contains "AW-1b …the item the first such reading's registration opened, which the refusal keeps" \
  "proof-add: the adversarial review record/wave-01-fixture/" "$(sev_owed | awk -F'\t' '$1 == "waive:adversarial" { print $4 }')"
SEV_AW="$(sev_store | /usr/bin/grep "|key=waive:adversarial|")"; poke "$RSEV" current 8
expect_eq "AW-2 a second refusal on the same failing question opens nothing new: one open round, the key's rounds unchanged" "1|1|same" \
  "$RC|$(sev_store | /usr/bin/grep -c '|key=waive:adversarial|state=open|')|$([ "$(sev_store | /usr/bin/grep '|key=waive:adversarial|')" = "$SEV_AW" ] && echo same)"
poke "$RSEV" waive adversarial --why 'the fixture takes the finding'
expect_eq "AW-3 the waive verb, with its why and no message to read, records the waiver the refusal asked for (exit 0)" "0" "$RC"
verb_said
expect_contains "AW-3a …and closes the item it answers" "|key=waive:adversarial|state=closed|by=waive|" "$(sev_store)"
# The waiver taken back where it stands: no verb takes one back, so its event comes out of the run's log by hand.
AW_LOG="$(run_log "$PSEV")"
/usr/bin/grep -v '^run/v1|ev=waiver|question=adversarial|' "$AW_LOG" > "$TMPROOT/aw-log"; cat "$TMPROOT/aw-log" > "$AW_LOG"; seal_fixture "$PSEV" "$AW_LOG"
poke "$RSEV" current 8
expect_eq "AW-4 the waiver taken back out of the run's log, the refused advance opens no item (AW-1's reader)" "1|" \
  "$RC|$(sev_owed | cut -f1 | /usr/bin/grep '^waive:')"
sev_cur 4
sev_rec c-later flag "causes: 2" "$(sev_c 1 S2 off 'a side path still wrong')" "$(sev_c 2 S4 off 'a comment misstates it')"
sev_add c-later; sev_call c-later.md#1 defer; sev_call c-later.md#2 defer
expect_eq "SEV-cur3 a later pass over the fix registers as flag (exit 0), each of its causes then called to ship" "0|flag" \
  "$RC|$(sev_last | sed -n 's/.* result=\([a-z]*\) .*/\1/p')"
sev_cur 7
sp4_rule_rows "$PSEV" "$SEV_C1"
( cd "$RSEV" && CLAUDE_CODE_SESSION_ID="$SID" bash -c '. "$1/owed.sh" && owed_open waive:adversarial "waiver: adversarial" planted' _ "${SEV_LIB%/*}" ) >/dev/null 2>&1
poke "$RSEV" current 8
expect_eq "SEV-cur4 §CUR8-sev …and current 8 is admitted on it: causes called to ship do not hold the step" "0|n=8" \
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
    sed 's/ A criterion the person waived[^.]*\.//' "$t/agents-src/blocks/procedure-evidence.md" > "$t/cut.md" \
      && cat "$t/cut.md" > "$t/agents-src/blocks/procedure-evidence.md"
  fi
  ( cd "$t" && bash agents-src/render.sh >/dev/null 2>&1 ); echo "$?|$t/$SEV_PAGE"
}
sev_waive() { /usr/bin/grep -o 'A criterion the person waived[^.]*\.' "$1" 2>/dev/null; }
expect_contains "SEV-waive1 the auditor's page holds one sentence naming a waived criterion and result" "result" "$(sev_waive "$SEV_REPO/$SEV_PAGE")"
expect_eq "SEV-waive1b …and it is one sentence" "1" "$(sev_waive "$SEV_REPO/$SEV_PAGE" | wc -l | tr -d ' ')"
expect_contains "SEV-waive2 the page has every row's verdict in the one table proof-add review reads" \
  'one table `proof-add review` reads, `| AC | verdict |`' "$(cat "$SEV_REPO/$SEV_PAGE")"
expect_contains "SEV-waive2b …WAIVED among its words" "WAIVED" \
  "$(/usr/bin/grep -F '| AC | verdict |' "$SEV_REPO/$SEV_PAGE")"
expect_contains "SEV-person …it says to judge a person's criterion on its proof, their approval not waited for" \
  "Judge the proof of a T4 row as any other and never wait for the user's approval." "$(cat "$SEV_REPO/$SEV_PAGE")"
expect_contains "SEV-person2 …and step 5 gives the approval no proof to make" "An approval confirms a T4 criterion and proves nothing." \
  "$(cat "$SEV_REPO/skills/canonical-sdlc/steps/5.md")"
SEV_PLAIN="$(sev_render plain)"
expect_eq "SEV-waive3 the render leaves the page as committed (render exit 0, page identical)" "0|0" \
  "${SEV_PLAIN%%|*}|$(cmp -s "$SEV_REPO/$SEV_PAGE" "${SEV_PLAIN#*|}"; echo $?)"
SEV_CUT="$(sev_render cut)"
expect_eq "SEV-waive4 with the sentence cut from the block, the render runs and the page differs from the committed one" "0|1" \
  "${SEV_CUT%%|*}|$(cmp -s "$SEV_REPO/$SEV_PAGE" "${SEV_CUT#*|}"; echo $?)"
expect_eq "SEV-waive4b …and the sentence's extractor finds nothing in it" "" "$(sev_waive "${SEV_CUT#*|}")"

section "§HOLDS-AT-ANY-READ: a cause called to be fixed fails the reading that found it at the first and second full read and at a confirming read, and its rating alone fails it at none (AC-5.2)"
# fails-when: a rating fails a reading at some read, a call to fix is read as a limit at one, or a confirming read is refused as a full one.
SEV_C2="$(s57_commit "$SEV_WT" lib/a.sh C2)"; SEV_C3="$(s57_commit "$SEV_WT" lib/a.sh C3)"
ha_add() {  # <n> <from> <to> <severity> -> RC of registering h-<n>, one cause of <severity> on
  { printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: piece\ncauses: 1\n' "$2" "$3"
    sev_c 1 "$4" on "the h$1 cell fails you" lib/a.sh:1; printf 'shown: 1 bash lib/a.sh\n'; } > "$SEV_DIR/h-$1.md"; sev_add "h-$1"
}
ha_read() { bash -c '. "$1"; proof_readings_derived "$2" "$3"' _ "$SEV_LIB" "$PSEV" "$RSEV" 2>/dev/null | sed -n 's/.*h-[123][.]md|.*|result=\([a-z]*\)|.*/\1/p' | paste -sd'|' -; }  # -> each reading's result as its calls stand
ha_add 1 "$SEV_B" "$SEV_C1" S1; ha_add 2 "$SEV_B" "$SEV_C2" S4; ha_add 3 "$SEV_C2" "$SEV_C3" S1
expect_eq "HA-1 the first read (S1), the second full read (S4) and a confirming read from its head (S1) each wait on a call" "unweighed|unweighed|unweighed" "$(ha_read)"
for n in 1 2 3; do sev_call "h-$n.md#1" fix; done
expect_eq "HA-2 …each fails once its cause is called to fix, the least rating as the gravest" "fail|fail|fail" "$(ha_read)"
for n in 1 2 3; do sev_call "h-$n.md#1" defer; done
expect_eq "HA-3 …and each flags once its newest call ships it" "flag|flag|flag" "$(ha_read)"
POKE_BOUND="$SEV_BOUND_WAS"

section "§FLAG-FINDING: a structure flag is a numbered finding rated on the harm table, and a debt: line is no line of a review's grammar"
# A duplication is rated S2 on, and the reuse check that raises it answers FLAG beside it.
ff_rows() { bash -c '. "$1"; proof_findings "$2" | cut -f1-4 | tr "\t" " " | paste -sd"|" -' _ "$SEV_LIB" "$SEV_DIR/$1.md" 2>/dev/null; }
sev_st ff-dup flag FLAG "causes: 1" "$(sev_c 1 S2 on 'tree_count is counted again beside lib/c.sh:5' lib/b.sh:2)" \
  "shown: 1 grep -n tree_count lib/b.sh lib/c.sh"
expect_regex "FF-1 a duplication rated S2 on beside a FLAG reuse check reads as flag" "^flag piece [0-9a-f]+ rc=0$" "$(sev_stread ff-dup)"
expect_eq "FF-1b …and its one row is finding 1, S2 on at its site" "1 S2 on lib/b.sh:2" "$(ff_rows ff-dup)"
sev_st ff-mix flag FLAG "causes: 1" "$(sev_c 1 S3 on 'a registry holds one scheme and has one caller' lib/d.sh:1)" \
  "shown: 1 grep -rn registry lib" "debt: duplicate tree_count lib/b.sh:2, lib/c.sh:5"
expect_eq "FF-2 a record holding a cause and a debt: line rows the cause alone" "1 S3 on lib/d.sh:1" "$(ff_rows ff-mix)"
sev_st ff-debt flag FLAG "causes: 0" "debt: duplicate tree_count lib/b.sh:2, lib/c.sh:5"
expect_contains "FF-3 a FLAG check whose flag is written only as a debt: line is refused: no cause gives the flag" \
  "says result: flag beside no cause" "$(sev_stread ff-debt)"

section "§CAUSES: a review rates each cause once, lists its places under it and says who meets it and whether plain mistake reaches it (AC-3.1, AC-4.1)"
# fails-when: the parser takes a finding: line whose number has no cause: line, a cause rated twice or left with no place,
# or a wrong count; it asks met-by:, by-mistake: or sentence: of the grave ratings alone; record-check and registration
# part; a reader of the columns takes a later one for the link; or a record in the older form registers, or one the log
# holds is no longer read.
cz_put() {  # <name> [<sed script>] -> two causes, the first in three places, the second a trifle with none, edited
  fr_causes "$SEV_B" "$SEV_C1" adversarial flag piece "S2 on yes lib/c.sh:3 lib/a.sh:9 lib/c.sh:40" "S4 off no -" | sed "${2:-}" > "$SEV_DIR/$1.md"
}
cz_got() { bash -c '. "$1"; proof_findings "$2"' _ "$SEV_LIB" "$SEV_DIR/$1.md" 2>/dev/null; }
cz_of() { bash -c '. "$1"; proof_cause_of "$(proof_findings "$2")" "$3"; echo "rc=$?"' _ "$SEV_LIB" "$SEV_DIR/$1.md" "$2" 2>/dev/null | paste -sd'|' -; }
cz_put cz-one '/^sentence: 1/a\
restates: 1 record/none.md#7
'
poke "$RSEV" record-check record/wave-01-fixture/cz-one.md; CZ_RC="$RC"; sev_add cz-one
expect_eq "CZ-1 one cause with three places, beside a second, is held by record-check and registers" "0|0" "$CZ_RC|$RC"
expect_contains "CZ-1b …its restates: read as its link" "cz-one.md#1 restates record/none.md#7, which names no finding" "$OUT"
expect_regex "CZ-1c …with the reviewer's flag" "cz-one.md .* result=flag scope=piece$" "$(sev_last)"
expect_eq "CZ-2 one row a cause: its first place in the place's column, the rest of what it holds after the link" \
  "1|S2|on|lib/c.sh:3|1|writer 1 drops its error|A save can be lost.|record/none.md#7|lib/a.sh:9 lib/c.sh:40|yes|a person saving twice loses the second save
2|S4|off|-|0|writer 2 drops its error|A save can be lost.|-|-|no|a person saving twice loses the second save" "$(cz_got cz-one | tr '\t' '|')"
expect_eq "CZ-3 a call is held to the rating, the plain-mistake answer and each file once, in order, with no line" \
  "S2 on yes lib/a.sh lib/c.sh|rc=0~S4 off no|rc=0~rc=1" "$(cz_of cz-one 1)~$(cz_of cz-one 2)~$(cz_of cz-one 3)"
printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: piece\nfindings: 1\nfinding: 1 S3 off lib/a.sh:3 a message misnames the flag\n' \
  "$SEV_B" "$SEV_C1" > "$SEV_DIR/cz-old.md"
expect_eq "CZ-3b …and a finding in the old form to its rating and file, the answer unsaid" "S3 off - lib/a.sh|rc=0" "$(cz_of cz-old 1)"
for c in 'cz-uncaused@/^cause: 2/d; s/^causes: 2/causes: 1/@gives finding 2 no cause: line; write cause: 2 <S1, S2, S3 or S4> <on or off> <the cause>' \
         'cz-tworated@s/^cause: 2 S4 off/cause: 1 S3 on/@gives cause 1 twice' \
         'cz-nomet@/^met-by: 2/d@gives cause 2 no met-by: line; write met-by: 2 <who meets it in practice, doing what, and how badly>'; do
  f="${c%%@*}"; rest="${c#*@}"; cz_put "$f" "${rest%%@*}"
  poke "$RSEV" record-check "record/wave-01-fixture/$f.md"
  expect_eq "CZ-4 $f is refused by record-check" "1" "$RC"
  expect_contains "CZ-4 …naming the number and the line" "${rest#*@}" "$OUT"
  s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "CZ-4b …and by registration" 1 "$PSEV"
  expect_contains "CZ-4c …in the same words" "${rest#*@}" "$OUT"
done
for c in '/^finding: 2/d@gives cause 2 no finding: line; write finding: 2 <path:line or -> <what is seen there>' \
         's/^causes: 2/causes: 3/@says causes: 3 but holds 2 cause: lines' '/^causes:/d@carries no causes: <n> line' \
         '/^by-mistake: 2/d@write by-mistake: 2 <yes or no>' 's/^by-mistake: 2 no/by-mistake: 2 maybe/@write by-mistake: 2 <yes or no>' \
         '/^sentence: 2/d@gives cause 2 no sentence: line; write sentence: 2 <' '/^shown: 1/d@gives cause 1 no shown: line; write shown: 1 <command>' \
         's/^met-by: 2.*/met-by: 2/@write met-by: 2 <who' 's/^met-by: 2/met-by: 1/@gives cause 1 two met-by: lines' \
         's/^met-by: 2/met-by: 5/@has a met-by: line for cause 5, which it does not hold' \
         's/^cause: 2 S4 off.*/cause: 2 S4 off/@gives cause 2 no title' 's/^cause: 2 S4/cause: 2 S9/@rates cause 2 .S9.' \
         's/^finding: 2 -/finding: 2 lib.a.sh/@where finding 2 takes a <path>:<line> or -' \
         '/^causes:/{p;s/causes/findings/;}@counts findings: beside its causes' 's/^result: flag/result: fail/@says result: fail beside a cause'; do
  cz_put cz-edge "${c%%@*}"
  expect_contains "CZ-5 ${c%%@*}: refused by name" "${c#*@}" "$(sev_read "$SEV_LIB" "$SEV_DIR/cz-edge.md" | tr "'" .)"
done
cz_put cz-edge '/^cause: 1/{h;d;};/^finding: 1 lib.c.sh:40/G'
expect_regex "CZ-6 a cause written after its places is read the same" "^flag piece [0-9a-f]+ rc=0$" "$(sev_read "$SEV_LIB" "$SEV_DIR/cz-edge.md")"
{ cat "$SEV_DIR/cz-nomet.md"; fr_causes "$SEV_C1" "$SEV_C1" adversarial flag piece "S3 on no -"; } > "$SEV_DIR/cz-edge.md"
expect_regex "CZ-7 the newest range alone is held, and a cause in no file owes no command" "^flag piece [0-9a-f]+ rc=0$" "$(sev_read "$SEV_LIB" "$SEV_DIR/cz-edge.md")"
fr_causes "$SEV_B" "$SEV_C1" evidence flag piece "S3 on no -" | sed '/^met-by/d' > "$SEV_DIR/cz-edge.md"
poke "$RSEV" record-check record/wave-01-fixture/cz-edge.md
expect_contains "CZ-8 an evidence record that rates causes is held to the form too" "gives cause 1 no met-by: line" "$OUT"
sev_rec cz-edge fail; poke "$RSEV" record-check record/wave-01-fixture/cz-edge.md
expect_contains "CZ-9 a record with no count is told the whole form, to its last line" "sentence: <n> <what goes wrong for the person>, shown: <n> <command>, with one" "$OUT"

# The older form, `findings:` and a rated `finding:` line for each, registers no more.
CZ_WRITE="write causes: <n> (causes: 0 when it found none), then for each cause cause: <n> <S1, S2, S3 or S4> <on or off> <the cause>"
sev_rec cz-older fail "findings: 2" "finding: 1 S2 on lib/a.sh:3 a message misnames the flag" "shown: 1 bash lib/a.sh" \
  "sentence: 1 A message names the wrong flag." "finding: 2 S4 off - a typo"
sev_rec cz-older-none pass "findings: 0"
sev_rec cz-older-lines flag "finding: 1 S3 off lib/a.sh:3 a message misnames the flag" "sentence: 1 A message names the wrong flag."
for f in cz-older cz-older-none cz-older-lines; do
  poke "$RSEV" record-check "record/wave-01-fixture/$f.md"
  expect_eq "CZ-10 $f, in the older form, is refused by record-check" "1" "$RC"
  expect_contains "CZ-10 …$f told the form is the older one" "in the older form, which registers no more" "$OUT"
  expect_contains "CZ-10 …$f told the lines to write" "$CZ_WRITE" "$OUT"
  s42_snap "$RSEV" "$PSEV"; sev_add "$f"
  s42_unchanged "CZ-10b …and by registration ($f)" 1 "$PSEV"
  expect_contains "CZ-10c …in the same words ($f)" "in the older form, which registers no more; $CZ_WRITE" "$OUT"
done
for c in "findings: 0" "finding: 1 S3 off - a typo"; do  # its count alone, or a rated line alone
  SEV_Q=evidence; sev_rec cz-edge flag "$c"; SEV_Q=""
  poke "$RSEV" record-check record/wave-01-fixture/cz-edge.md
  expect_contains "CZ-11 an evidence record in the older form is refused by record-check too ($c)" "in the older form, which registers no more; $CZ_WRITE" "$OUT"
done
# A rating left on a place's line, under a cause that rates it, is the older form's line too.
fr_causes "$SEV_B" "$SEV_C1" adversarial flag piece "S2 on yes lib/c.sh:3" "S4 off no -" | sed 's/^finding: 2 - .*/finding: 2 S4 off - a typo/' > "$SEV_DIR/cz-rated-place.md"
s42_snap "$RSEV" "$PSEV"; sev_add cz-rated-place
s42_unchanged "CZ-12 a rated finding: line beside its cause: line is refused" 1 "$PSEV"
expect_contains "CZ-12 …told where the rating stands and what the place's line takes" \
  "rates finding 2 on the line of a place; the rating stands on the cause line: write cause: 2 <S1, S2, S3 or S4> <on or off> <the cause> and finding: 2 <path:line or -> <what is seen there>" "$OUT"
# The older record the log already holds is read as before: each finding a cause with one place, nothing said of the rest.
cp "$(plan_fixture_log "$PSEV")" "$TMPROOT/cz-log"
sp_fact "$PSEV" "$(bash -c '. "$1" && proof_line review "$2" 2026-10-07T12:00:00Z record/wave-01-fixture/cz-older.md adversarial w-read fail piece' _ "$SEV_LIB" "$SEV_C1")"
expect_eq "CZ-13 the older record in the log is read, one place a cause" \
  "1|S2|on|lib/a.sh:3|1|a message misnames the flag|A message names the wrong flag.|-|-|-|-
2|S4|off|-|0|a typo||-|-|-|-" "$(cz_got cz-older | tr '\t' '|')"
expect_eq "CZ-13b …whether plain mistake reaches it is unknown to a call on it" "S2 on - lib/a.sh|rc=0" "$(cz_of cz-older 1)"
expect_eq "CZ-13c …and its findings stand in the run at their ratings, each waiting on a call" \
  "record/wave-01-fixture/cz-older.md#1 S2 on unweighed|record/wave-01-fixture/cz-older.md#2 S4 off unweighed" \
  "$(bash -c '. "$1"; proof_findings_standing "$2"' _ "$SEV_LIB" "$PSEV" 2>/dev/null | awk '$1 ~ /cz-older.md#/ { print $1, $2, $3, $4 }' | paste -sd'|' -)"
cat "$TMPROOT/cz-log" > "$(plan_fixture_log "$PSEV")"; seal_fixture "$PSEV" "$(plan_fixture_log "$PSEV")"

section "§CALLS: a cause stands at its newest whole call, the orchestrator's only while the cause is what it was held to (AC-5.2)"
# fails-when: a call outlives the cause it weighed, the person's or an older log's is dropped with it, a move that calls
# nothing is taken for a call, a sentence stated for a cause changes whose call it is, or the act owed is not told once.
CA=record/wave-01-fixture/cz-one.md; CA_LOG="$(plan_fixture_log "$PSEV")"; CA_OF="S2 on yes lib/a.sh lib/c.sh"
cz_put cz-one; cp "$CA_LOG" "$TMPROOT/ca-log"
ca_ev() { local n=0 l; for l in "$@"; do n=$((n + 1)); printf 'run/v1|ev=finding|ref=%s#1|%s|at=2026-10-08T12:0%s:00Z\n' "$CA" "$l" "$n"; done; }  # <fields>... -> a finding event of the first cause each, a minute apart
ca_state() {  # [<lib>] <event fields>... -> the state the first cause stands at after them
  local lib="$SEV_LIB"; [ ! -f "${1:-}" ] || { lib="$1"; shift; }
  { cat "$TMPROOT/ca-log"; ca_ev "$@"; } > "$CA_LOG"; seal_fixture "$PSEV" "$CA_LOG"
  bash -c '. "$1"; proof_findings_standing "$2"' _ "$lib" "$PSEV" 2>/dev/null | awk -v r="$CA#1" '$1 == r { print $4 }'
}
OC="by=orchestrator|why=w|of="
expect_eq "CA-1 no call: unweighed; a call held to the cause as it is: what it calls for; the newest call wins" "unweighed fix defer fix" \
  "$(ca_state) $(ca_state "to=fix|$OC$CA_OF") $(ca_state "to=defer|$OC$CA_OF") $(ca_state "to=defer|$OC$CA_OF" "to=fix|$OC$CA_OF")"
expect_eq "CA-2 the cause's rating, its reach, its plain-mistake answer or its files changed since the orchestrator's call: unweighed" \
  "unweighed unweighed unweighed unweighed" \
  "$(ca_state "to=defer|${OC}S3 on yes lib/a.sh lib/c.sh") $(ca_state "to=fix|${OC}S2 off yes lib/a.sh lib/c.sh") $(ca_state "to=defer|${OC}S2 on no lib/a.sh lib/c.sh") $(ca_state "to=defer|${OC}S2 on yes lib/a.sh")"
expect_eq "CA-3 the person's call stands whatever changed, and one that says nothing of what it was held to stands" "defer fix defer" \
  "$(ca_state "to=defer|by=Pat|of=S4 off no") $(ca_state "to=fix|by=orchestrator|why=w") $(ca_state "to=deferred|severity=S2|reach=on|title=t")"
expect_eq "CA-4 a move to a row the finding is carried to calls nothing" "unweighed" "$(ca_state "to=carried|row=T9|by=Pat")"
expect_eq "CA-5 a sentence stated after a call leaves it its caller's: the orchestrator's still falls with its cause, the person's still stands" "unweighed defer" \
  "$(ca_state "to=defer|${OC}S4 off no" "to=defer|stated=A save can be lost.|by=orchestrator") $(ca_state "to=defer|by=Pat|of=S4 off no" "to=defer|stated=A save can be lost.|by=orchestrator")"
sed 's/^  \[ -z "\$of" \] || {/  true || {/' "$SEV_LIB" > "$SEV_MUT/held.sh"
mkdir -p "$SEV_MUT/held" && cp "${SEV_LIB%/*}"/*.sh "$SEV_MUT/held/" && mv "$SEV_MUT/held.sh" "$SEV_MUT/held/proof.sh"; CA_M="$SEV_MUT/held/proof.sh"
expect_eq "CA-m with the comparison out of the library the mutant runs, and a call outlives the cause it weighed" "1|fix defer" \
  "$(diff "$SEV_LIB" "$CA_M" | /usr/bin/grep -c '^>')|$(ca_state "$CA_M" "to=fix|$OC$CA_OF") $(ca_state "$CA_M" "to=defer|${OC}S3 on yes lib/a.sh")"
ca_state "to=fix|$OC$CA_OF" >/dev/null; POKE_BOUND=180 poke_pressure "$RSEV" 8192 1.0 tick
expect_eq "CA-6 the tick names the weighing of the cause still without a call as the next act, once, and not the one called to fix" "1|1|0" \
  "$(CA_T="$(printf '%s\n' "$OUT" | /usr/bin/grep -F 'weigh each cause with no call')"; for ca_p in 'weigh each' "$CA#2" "$CA#1"; do printf '%s\n' "$CA_T" | /usr/bin/grep -cF -- "$ca_p" || :; done | paste -sd'|' -)"
cat "$TMPROOT/ca-log" > "$CA_LOG"; seal_fixture "$PSEV" "$CA_LOG"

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
poke "$RVG" waive all
expect_eq "VG-2a a waiver with no why is the usage error (exit 2), and waives nothing" "2|0" "$RC|$(vg_waivers "$VG_A")"
poke "$RVG" waive all --why 'the readings at A are the fixture'
expect_eq "VG-2 waive all with its why waives every question at A (exit 0), each naming the why" "0|3|3" \
  "$RC|$(vg_waivers "$VG_A")|$(/usr/bin/grep -c '|ev=waiver|question=.*|why=the readings at A are the fixture|' "$VG_LOG")"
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
poke "$RVG" waive all --why 'the readings at C2 are the fixture'
awk '{ print } /^\| T5 \| 5 \| verify / {
  print "| T6 | 5 | test | the whole run | — | 30 | REQ-1 | — | — |"
  print "| T7 | 7 | doc | the release | — | 30 | REQ-1 | CHANGELOG.md | — |"
  print "| T8 | 8 | integrate | the merge | — | 30 | REQ-1 | — | — |" }' "$PVG" > "$PVG.tmp" && mv "$PVG.tmp" "$PVG"
printf 'run/v1|ev=%s|at=2026-10-04T00:4%s:00Z\n' 'dispatch|row=T6|name=test-runner' 0 'published|row=T6' 1 'dispatch|row=T7|name=implementor' 2 \
  'published|row=T7' 3 >> "$VG_LOG"
# vg_approved: the release approved at C2, as release records it before its push.
vg_approved() { bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approval_event "$2" release by=fixture "head=$3" "said=release 1.0.0"' _ "${S46_LIB%/*}" "$PVG" "$VG_C2"; RC=$?; }
vg_approved
expect_eq "VG-5 the plan is in the order, and the release is approved at C2 as release records it (exit 0)" "0|T6|$VG_C2" \
  "$RC|$(bash -c '. "$1/units.sh" && units_order "$2"' _ "${S46_LIB%/*}" "$PVG")|$(bash -c '. "$1" && proof_approved_head "$2" release' _ "$S46_LIB" "$PVG")"
s57_commit "$VG_WT" .bionic/docs/record/wave-01-fixture/notes.md P1 >/dev/null
s57_commit "$VG_WT" README.md P2 >/dev/null
bash -c '. "$1" && proof_step_event "$2" 7' _ "$S46_LIB" "$PVG"
sp4_rule_rows "$PVG" "$(git -C "$VG_WT" rev-parse HEAD)"
poke "$RVG" current 8 --check
expect_eq "VG-5b AC-20.5 the approval and the waivers at C2, two prose commits after: green by content, admitted with no word (exit 0)" "0|yes" "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -q 'would advance' && echo yes)"
expect_absent "VG-5b2 …and the judge reads no regression unproved there" "unproved" "$OUT"
ck_said() {
  printf '%s:%s' "$1" "$(printf '%s\n' "$2" | awk 'index($0, "--check: would advance") { print "advance"; exit }
    index($0, "--check: would refuse") { print "refuse"; exit }')"
}
vg_unproved() { printf '%s\n' "$OUT" | /usr/bin/grep -c 'regression.*unproved'; }
VG_C3="$(s57_commit "$VG_WT" lib/b.sh C3)"
{ printf 'run/v1|ev=ready|row=T10|suites=a.test.sh|at=2026-10-04T14:00:00Z\n'; printf 'run/v1|ev=verdict|row=T10|commit=%s|suite=a.test.sh|result=green|log=/fixture/T10.log|at=2026-10-04T14:05:00Z\n' "$VG_C3"
  printf 'run/v1|ev=published|row=T10|commit=%s|kind=land|by=w-T10|why=landed|at=2026-10-04T14:10:00Z\n' "$VG_C3"; } >> "$VG_LOG"
seal_fixture "$PVG" "$VG_LOG"
# fails-when: the judge holds a head a landing proved green on its own suite past the whole run with no word from Step 7 on.
vg_reg() { bash -c '. "$1" && proof_step_event "$2" "$4" && facts_state "$2" "$3"' _ "$S46_LIB" "$PVG" "$VG_C3" "$1" 2>/dev/null | awk -F'\t' '$1 == "regression" { print $2 }'; }
expect_eq "VG-7b …and at Step 7 the same head is unproved until the follower proves it" "unproved" "$(vg_reg 7)"
poke "$RVG" current 8 --check
expect_eq "VG-5c a code commit C3 past them, landed green on its own suite: covered, not green, refused as regression unproved, naming the follower" "0:refuse|1|1" "$(ck_said "$RC" "$OUT")|$(vg_unproved)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'needs: the follower')"
/usr/bin/grep -v '|row=T10|' "$VG_LOG" > "$VG_LOG.n" && mv "$VG_LOG.n" "$VG_LOG"; seal_fixture "$PVG" "$VG_LOG"
poke "$RVG" current 8 --check

POKE_BOUND="$VG_BOUND_WAS"


section "§TYPED-ANSWER: an approval and a waiver take their choice on the command, a why folded to one line, and check-from reads no message"
RS_H="$(git -C "$RVG" rev-parse wave/01-fixture)"
rs_approval() { /usr/bin/grep -F "|ev=approval|key=$1|" "$VG_LOG"; }  # <key> -> the run's approval lines of it
printf '\n## Goal\n\nThe goal step 0 is approved over.\n' >> "$PVG"   # approve step0 checks the plan holds a Goal
bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" OWED_SID="$4" BIONIC_NOW_EPOCH=1792540800 && owed_open --answers approved approve:step0 "Step 0" "approve step0"' \
  _ "${S46_LIB%/*}" "$RVG" "$PVG" "$SID"
expect_eq "RS-8a precondition: the ask approve:step0 stands open in the run's log at its instant" "1" \
  "$(/usr/bin/grep -c '|ev=ask|key=approve:step0|.*|at=2026-10-21T00:00:00Z$' "$VG_LOG")"
RS_A0="$(rs_approval step0 | /usr/bin/grep -c .)"; BIONIC_NOW_EPOCH=1792541000 poke "$RVG" approve step0
expect_eq "RS-8c approve step0, with no message to read, is one more approval, naming no words, and closes its ask (exit 0)" \
  "0|$((RS_A0 + 1))|0|1" "$RC|$(rs_approval step0 | /usr/bin/grep -c .)|$(rs_approval step0 | tail -1 | /usr/bin/grep -c '|said=')|$(/usr/bin/grep -c '|ev=ask|key=approve:step0|reply=approve' "$VG_LOG")"
poke "$RVG" waive structure --why $'the fixture\ntakes it'
expect_eq "RS-9b a question's waiver, its why given with a line break, is written folded to one line (exit 0)" "0|1" \
  "$RC|$(/usr/bin/grep -c "|ev=waiver|question=structure|.*|why=the fixture takes it|" "$VG_LOG")"
RS_JN="$(rs_approval judge | /usr/bin/grep -c .)"; poke "$RVG" check-from
expect_eq "RS-9c check-from moves the judge at once (exit 0), reading no message: one judge approval more" "0|$((RS_JN + 1))" \
  "$RC|$(rs_approval judge | /usr/bin/grep -c .)"

section "§CHECK-MOVED: after check-from, a check passed over the moved judge is printed passed"
# fails-when: the release approval pairs the check's log by the release base, not its judge, or prints more of the head than eight characters.
CM_M="$(s57_commit "$VG_WT" lib/b.sh M)"; CM_L="release check over ${RS_H:0:8}..${CM_M:0:8}"
cp "$RVG/.bionic/config.yaml" "$TMPROOT/cm-cfg" 2>/dev/null; printf 'release-check: true\n' >> "$RVG/.bionic/config.yaml"
poke "$RVG" release-check; CM_RC="$RC"
poke "$RVG" release-approval --preview "$PVG"
expect_eq "CM-1 the check passes (exit 0) and is printed passed" "0|before: $CM_L · rc=0 at ${CM_M:0:8}" \
  "$CM_RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -F 'release check over')"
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
expect_eq "BP-1 AC-12.1 a suite in the row's Files declaring # pins: tests/fixtures/x puts that path on the brief's Files, marked" \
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

section "§AMEND-FILES: amend widens a live contract's files and takes no test list"
# fails-when: amend accepts an option naming tests to run, or writes a row for one; or --files+ stops widening.
AN="$(make_repo amend-files)"; new_roster "$AN"
AN_P="$(vc_plan "$AN" '| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | hooks/a.sh | active | — | — |')"; vc_15 "$AN" "$AN_P"
s30_row "$AN"
AN_ROWS="$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN")")"
for AN_OPT in --suites+ --suites=a.test.sh --reexec+; do
  case "$AN_OPT" in *=*) poke "$AN" amend w1 "$AN_OPT" --reason 'a list' ;; *) poke "$AN" amend w1 "$AN_OPT" a.test.sh --reason 'a list' ;; esac
  expect_eq "AN-1 $AN_OPT is no option of amend (exit 2), called unknown, and writes nothing" "2|1|$AN_ROWS" \
    "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c "unknown argument for amend: ${AN_OPT%%=*}")|$(/usr/bin/grep -c '|name=w1|' "$(roster_of "$AN")")"
done
poke "$AN" amend w1 --files+ lib/b.sh --reason 'one more file'
expect_eq "AN-2 --files+ still widens (exit 0): the successor holds both files and no test field" "0|hooks/a.sh,lib/b.sh|0" \
  "$RC|$(s30_field "$(s30_last "$AN")" files)|$(s30_last "$AN" | /usr/bin/grep -cE '[|](suites_allowed|suites_source|re_executes)=' || true)"
# fails-when: amend writes the hand line again, or its grant leaves out the files or the reason.
AN_LOG="$(plan_fixture_log "$AN_P")"
expect_eq "AN-3 the widening is no act of the person's hand: the run's log holds no ev=hand|what=amend line" "0" \
  "$(/usr/bin/grep -c '^run/v1|ev=hand|what=amend|' "$AN_LOG")"
expect_eq "AN-3b …and it holds one grant of the added file, with its reason" "1|files=lib/b.sh|by=grant|text=granted: files lib/b.sh; why: one more file" \
  "$(/usr/bin/grep -c '^run/v1|ev=ruling|.*|by=grant|' "$AN_LOG")|$(/usr/bin/grep '^run/v1|ev=ruling|.*|by=grant|' "$AN_LOG" | sed -n 's/.*|\(files=[^|]*|by=grant|text=[^|]*\).*/\1/p')"
expect_contains "AN-3c …and the row records the reason as before" "|amended=" "$(s30_last "$AN")"
AN7="$(make_repo amend-unbound)"; new_roster "$AN7"; s30_row "$AN7"
poke "$AN7" amend w1 --files+ lib/b.sh --reason 'no run to carry it'
expect_eq "AN-3d with no run to hold the grant the row is widened, the refusal says its grant is unwritten, and the exit is not 0" \
  "2|hooks/a.sh,lib/b.sh|1" "$RC|$(s30_field "$(s30_last "$AN7")" files)|$(printf '%s' "$OUT" | /usr/bin/grep -c 'its row is widened, its grant unwritten')"
poke "$AN" amend w1 --lands+ c.test.sh --reason 'no such flag'
expect_eq "AN-9 --lands+ is no flag of amend (exit 2)" "2" "$RC"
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
printf '%s\n' "$(roster_row_fixture session="$SID" name=w-T2 agent_id=a-w-T2 launched_at=2026-10-22T10:00:00Z row=T2 plan="$VC_P" files=lib/b.sh)" >> "$(roster_of "$VC")"
printf '%s\n' "$(roster_row_fixture session="$SID" name=w-T3 agent_id=a-w-T3 launched_at=2026-10-22T10:00:00Z row=T3 plan="$VC_P" files=lib/c.sh)" >> "$(roster_of "$VC")"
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

section "§TWO-NAMES: two open names of one task are one reviewer; a name of another task, or of none, holds its record"
tn_row() {  # <name> <record> [<task>]
  roster_row_fixture session="$SID" name="$1" agent_id="a-$1" subagent_type=bionic:critic questions=adversarial \
    files="$S59_REL/$2" ${3:+row="$3"} >> "$(roster_of "$RP")"
}
tn() {  # <label> <reader> <record> <exit|count of its proofs> [<name refused for>]
  rp_rec "$3" "$RP_BASE" "$RP_D"; rp_add "$3" "$2"
  expect_eq "$1" "$4" "$RC|$(rp_regs "$3")"
  [ -z "${5-}" ] || expect_contains "$1: …naming that row" "also named by the roster row $5 " "$OUT"
}
tn_row w-a tn-1.md T6; tn_row w-a2 tn-1.md T6; tn "TN-1 a second name of one task registers" w-a2 tn-1.md "0|1"
tn_row w-b tn-2.md T7; tn_row w-c tn-2.md T6; tn "TN-2 another task's record is refused" w-c tn-2.md "1|0" w-b
tn_row w-d tn-3.md; tn_row w-e tn-3.md; tn "TN-3 two names with no task are two reviewers" w-e tn-3.md "1|0" w-d
# A name no roster holds takes its task from its dispatch.
tn_row w-f tn-4.md T6
bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append dispatch row=T6 name=w-g role=bionic:critic questions=adversarial files="$3" brief=b sum=s' \
  _ "$BIONIC_HOOKS_DIR/../payload/scripts/lib" "$RP_LOG" "$S59_REL/tn-4.md"
tn "TN-4 a second name only the log records registers" w-g tn-4.md "0|1"
POKE_BOUND="$RP_BOUND_WAS"

section "§LATER-RECORD: a review row of a question already read is given that reading's own record, the next free numbered name"
# On the single-rigor plan of §REVIEW-FILES the rendered Files name one record per question. A question with a
# registered reading is named for the record of its newest reading, `critic-<q>.md` or a numbered `critic-<q>-<n>.md`
# an earlier pass left, since a later read adds its range to that record; a question with none keeps `critic-<q>.md`,
# so the three questions of one row are named each on its own.
LR_REC="$VC_REC"
lr_cell() { s48_row "$VC_P" "$1" | cut -d'|' -f"$2"; }  # <row> <8 Files | 9 artifact>
lr_read() {  # <record name> <question> -> a registered passing reading of <question> in the record folder
  sp_fact "$VC_P" "proved: kind=review head=abcdef1234 at=2026-10-22T12:00:00Z evidence=record/wave-01-fixture/$1 question=$2 reader=critic result=pass scope=whole"
}
lr_read critic-evidence.md evidence
TA_PASTE=1 ta_add "$VC" T14 6 review "the critic's second read. The critic reads the run again." critic — 30 REQ-1 — head
expect_eq "LR-1 AC-7.1 a review row of a question with one registered reading names that reading's record, to take the next range, the other questions' first"   "0|$LR_REC/critic-evidence.md, $LR_REC/critic-adversarial.md, $LR_REC/critic-structure.md" "$RC|$(lr_cell T14 8)"
verb_said
expect_eq "LR-1b …its artifact cell, the record its landing takes, is that same record" "$LR_REC/critic-evidence.md" "$(lr_cell T14 9)"
lr_read critic-evidence-2.md evidence; lr_read critic-adversarial.md adversarial
TA_PASTE=1 ta_add "$VC" T15 6 review "the critic's third read. The critic reads the run again." critic — 30 REQ-1 — head
expect_eq "LR-2 …a question whose newest reading is a numbered record is named for it, one read once for its own record, one unread for its first"   "0|$LR_REC/critic-evidence-2.md, $LR_REC/critic-adversarial.md, $LR_REC/critic-structure.md|$LR_REC/critic-evidence-2.md" \
  "$RC|$(lr_cell T15 8)|$(lr_cell T15 9)"
poke "$VC" brief T15 lr-T15
LR_BRIEF="$(cat "$VC/$VC_REC/briefs/lr-T15.md" 2>/dev/null)"
expect_contains "LR-3 the brief of that row names the newest reading's record as its expected artifact" "Expected artifact: $LR_REC/critic-evidence-2.md" "$LR_BRIEF"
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
printf '\n## T9 — Fix the red\n\ncause: the defect · belongs: lib · removes · removed by: the fix\nchanges: none\n%s\n' "$PLAN_FIXTURE_REUSE" >> "$RR_P"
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
# A wait on a row it shares a file with, its need unsaid, is a fault of the row that waits. The approved plan holds five
# such rows; the verb refuses a fault only in a row the plan's approved text does not hold as it stands.
AR="$(make_repo approved-row)"; ( cd "$AR" && git commit -q --allow-empty -m init && git branch -M main ) >/dev/null 2>&1
ar_row() { printf '| %s | 4 | build | %s. It builds. | implementor | T2 | %s | REQ-1 | lib/%s.sh | pending | — | — |\n' "$1" "the row $1" "${2:-30}" "$1"; }
AR_P="$(vc_plan "$AR" \
  '| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | lib/a.sh | landed | — | — |' \
  '| T2 | 4 | build | the second build | implementor | T1 | 30 | REQ-1 | lib/T3.sh, lib/T5.sh, lib/T6.sh, lib/T7.sh, lib/T8.sh, lib/T9.sh | pending | — | — |' \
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
printf '\n## T6 — the row T6\n\ncause: the defect it answers · belongs: lib · removed by: the fix\nchanges: none\n' | plan_fixture_add "$AR_P"
poke "$AR" task-add T6
verb_said
expect_eq "AR-5 a row new since the approval is refused (exit 1) for its own fault" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'T6 cannot run as written')"

section "§START-WAITS: start gives a review row the wait the tick gives"
s59_world sw "proved: kind=review head=@A at=2026-10-04T10:01:00Z evidence=$S59_REL/w.md question=adversarial reader=w-crit result=fail scope=whole" \
  "$S60_T1" "$(s59w_q T3 adversarial)" "$S59W_T5"
poke "$R59W" start T3; SW_S="$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'session-poker.sh start T3')|$(printf '%s\n' "$OUT" | sed -n 's/.*waits on \(.*\); start it once that is met.*/\1/p')"
s60_tick; SW_T="$(printf '%s\n' "$OUT" | sed -n 's/.*WAIT T3 — //p')"
expect_nonempty "SW-0 the tick's wait line is read" "$SW_T"
expect_eq "SW-1 start (exit 1) says the tick's wait and names start" "1|1|$SW_T" "$SW_S"

section "§HELD-BY-DECISION: start and the dispatch wall refuse a task an open decision holds, naming the decision, and the tick neither offers it nor asks for its review again until it is ruled"
# fails-when: start or the wall does not ask what holds the row (HD-2, HD-3, HD-6); the tick asks for the held review again
# (HD-4) or offers a held row (HD-6); a ruling, the person's or the orchestrator's own, leaves the row held (HD-5, HD-7); a
# decision holds what its first put named (HD-9); an unread one holds nothing (HD-10).
# T3's review of A failed, T7 fixed it at B and a whole run is green at C, so its confirming read is owed; T4 is dropped.
HD_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
s59_world held "proved: kind=review head=@A at=2026-10-04T10:01:00Z evidence=record/wave-01-fixture/T3.md question=structure reader=critic result=fail scope=whole" \
  "$S60_T1" "$(s59w_q T3 structure)" "$(s59w_q T4 structure)" "${S60_T7/b.sh/a.sh}" "| T9 | 4 | build | free | implementor | — | 30 | REQ-1 | $S59_REL/T9.md | — | — | pending |  |"
watch_rested "$R59W" "$SID"; HD_L="$(run_log "$P59W")"; HD_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"; mkdir -p "$R59W/$S59_REL"
fr_record "$(git -C "$R59W" rev-parse --short=10 "$S59W_A~1")" "${S59W_A:0:10}" structure fail whole 1 > "$R59W/$S59_REL/T3.md"
{ printf 'run/v1|ev=%s|at=2026-10-04T1%s:00Z\n' "drop|row=T4|why=twice" 0:00 "dispatch|row=T3|name=critic" 0:01 "published|row=T3|commit=$S59W_A|kind=record|by=-|why=-" 0:02
  fr_born T7 record/wave-01-fixture/T3.md#1 2026-10-04T10:03:00Z; fr_landed T7 "$S59W_B" 04
  printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=record/wave-01-fixture/run.log|at=2026-11-02T01:00:00Z\n' "$S59W_C"; } >> "$HD_L"
awk -v f="$S59_REL/T3.md" '/^\| T3 /{ sub(/— \|$/, f " |") } { print }' "$P59W" > "$P59W.t" && mv "$P59W.t" "$P59W"; seal_fixture "$P59W" "$HD_L"
OWED_ROOT="$R59W" OWED_PLAN="$P59W" OWED_SID="$SID" bash -c '. "$1/roots.sh" && . "$1/owed.sh" && owed_open waive:structure "waiver: structure" "fix it, or waive it"' _ "$HD_LIB" >/dev/null 2>&1
hd_tick() { s60_tick; printf '%s|%s|%s' "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: STUCK structure .*confirming read')" "$(printf '%s\n' "$OUT" | /usr/bin/grep '^poker: FILL T')" "$(printf '%s\n' "$OUT" | sed -n 's/^poker: WAIT \(T[89]\) — /\1 /p')"; }
hd_start() { poke "$R59W" start "$@"; printf '%s|%s' "$RC" "$(printf '%s\n' "$OUT" | sed -n 's/.*row \(T[0-9]*\) waits on \(.*\); start it once.*/\1 \2/p')"; }
hd_wall() {  # <row> <role> -> the approval the wall says the row waits for
  ( cd "${HD_R:-$R59W}" && env CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$SID" ANTHROPIC_API_KEY=sk-fixture-marker bash "$BIONIC_HOOKS_DIR/dispatch-preflight.sh" 2>&1 <<< \
    "$(jq -nc --arg c "${HD_R:-$R59W}" --arg s "$SID" --arg r "$1" --arg t "bionic:$2" '{session_id:$s,cwd:$c,hook_event_name:"PreToolUse",tool_name:"Agent",tool_input:{description:$r,prompt:("do it\nRow: "+$r),subagent_type:$t,name:("w-"+$r)}}')" ) \
    > "$TMPROOT/hd.wall"; [ -s "$TMPROOT/hd.wall" ] || echo silent
  sed -n 's/.*row \(T[0-9]*\) waits for \(approval:D[0-9]*\).*/\1 \2/p' "$TMPROOT/hd.wall" | head -1
}
expect_eq "HD-1 precondition: with no decision open the tick asks for the confirming read and offers T9, and the wall names no approval" \
  "1|poker: FILL T9||" "$(hd_tick)|$(hd_wall T3 critic)"
poke "$R59W" decisions put D7 'what the review is held to' T3 T9 "${PUT_PARTS[@]}"; verb_said
expect_eq "HD-2 AC-13.1 start of T3, read before, is refused (exit 1) naming D7" "1|T3 approval:D7" "$(hd_start T3)"
expect_eq "HD-3 AC-13.1 …and so is its dispatch, sent without start" "T3 approval:D7" "$(hd_wall T3 critic)"
expect_eq "HD-4 AC-13.1 …and the tick asks for no read and offers nothing: T9, held and never run, waits on D7" "0||T9 approval:D7" "$(hd_tick)"
expect_eq "HD-6 start and the wall refuse T9 the same" "1|T9 approval:D7|T9 approval:D7" "$(hd_start T9 --role bionic:implementor)|$(hd_wall T9 implementor)"
poke "$R59W" decisions put D8 'a second one' T9 "${PUT_PARTS[@]}"; poke "$R59W" decisions rule D7 --option 1; verb_said
expect_eq "HD-5 D7 ruled: the tick asks for the read again and the wall lets T3 by; T9 waits on D8, which holds it too" \
  "1||T9 approval:D8||T9 approval:D8" "$(hd_tick)|$(hd_wall T3 critic)|$(hd_wall T9 implementor)"
poke "$R59W" decisions rule D8 --own 'the short one' --cause 'two were open' --belongs 'the page' --adds 0; verb_said
expect_eq "HD-7 …which the orchestrator's own ruling frees, as no approval of D8 is in its plan cell" "1|poker: FILL T9||" "$(hd_tick)|$(hd_wall T9 implementor)"
poke "$R59W" decisions put D9 'a third one' T3 "${PUT_PARTS[@]}"; poke "$R59W" decisions put D9 'a third one' T9 "${PUT_AGAIN[@]}"
expect_eq "HD-9 D9, put for T3 and again for T9, holds T9 alone" "1||T9 approval:D9" "$(hd_tick)"
expect_eq "HD-8 …and start takes T3 (exit 0)" "0|" "$(hd_start T3)"; verb_said
chmod 000 "$R59W"/.git/bionic-seal/*.log
expect_eq "HD-10 with the log unreadable, start refuses T3 for a decision not read" "1|T3 a decision not read" "$(hd_start T3)"
POKE_BOUND="$HD_BOUND_WAS"

section "§RULED: a decision the person ruled frees the task that waits on its approval, by either command; one they have not is asked once and said, whoever else ruled it"
# fails-when: the ruling writes no approval, so start refuses the task (RU-1); each pass of the watch opens the answered
# question again (RU-2); an own ruling frees the task, closes the person's question or hides it from the status (RU-3 to
# RU-5); the person cannot answer over an own ruling by both commands (RU-6); a decision put again leaves its approval
# standing (RU-7); a ruling with no approval beside it is asked at each pass, or said by nobody (RU-9); an early yes is taken for a decision, which it never answers (RU-8).
ru_row() { printf '| %s | 4 | build | %s. It builds. | implementor | approval:%s | 30 | REQ-x | lib/%s.sh, record/wave-01-fixture/%s.md | pending | — |\n' "$1" "the build $1" "$2" "$1" "$1"; }
ru_world() {  # <repo name> [<row>…] -> RU, RU_P, RU_L: T1 waits on D1 and T2 on D2, each put with two options
  RU="$(make_repo "$1")"; git -C "$RU" commit -q --allow-empty -m i; git -C "$RU" checkout -q -b wave/01-fixture; new_roster "$RU"
  RU_P="$(s47_plan "$RU" 8 "$(ru_row T1 D1)" "$(ru_row T2 D2)" "${@:2}")"; RU_L="$(run_log "$RU_P")"
  sed 's|^governing-skill: .*|&\nworking-branch: wave/01-fixture|' "$RU_P" > "$RU_P.t"; mv "$RU_P.t" "$RU_P"; seal_fixture "$RU_P" "$RU_L"
  printf '\n## %s\n\ncause: the defect it answers · belongs: lib · removed by: the fix\nchanges: none\n' T1 T2 | plan_fixture_add "$RU_P"; plan_fixture_reuse "$RU_P" T1 T2; seal_fixture "$RU_P" "$RU_L"
  bound_marker "$RU" "$SID" "$RU_P" >/dev/null 2>&1
  poke "$RU" decisions put D1 'the word it says' T1 "${PUT_PARTS[@]}"; poke "$RU" decisions put D2 'the colour it has' T2 "${PUT_PARTS[@]}"
}
ru_ready() { bash -c '. "$1/units.sh" && units_ready "$2" 4' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$RU_P" 2>/dev/null | paste -sd' ' -; }
ru_start() { poke "$RU" start "$1" --role bionic:implementor; printf '%s|%s' "$RC" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c "waits on approval:")"; }
ru_wrote() { /usr/bin/grep "|ev=approval|key=$1|" "$RU_L" | tr '|' '\n' | sed -n 's/^\([a-z]*\)=.*/\1/p' | /usr/bin/grep -v '^ev$' | paste -sd' ' -; }
ru_stands() { bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh" "$RU_P" approved "$1" >/dev/null 2>&1; echo $?; }
ru_opened() { /usr/bin/grep "|ev=ask|key=decide:$1|" "$RU_L" | /usr/bin/grep -c '|title='; }   # the rounds opened of it
ru_pass() { local i; for i in 1 2 3; do forget_digest "$RU"; poke "$RU" tick --watch; done; }
ru_owes() { bash "${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh" "$RU_P" asks | /usr/bin/grep -c "|key=decide:$1|" || :; }
ru_said() { poke "$RU" sitrep; printf '%s\n' "$OUT" | /usr/bin/grep -c "^ask: key=decide:$1 .*holds=.*waits=user" || :; }
ru_status() { poke "$RU" sitrep --line; printf '%s\n' "$OUT" | sed -n 's/.*owed: \([0-9]*\) on you.*/\1/p' | head -1; }

ru_world ruled; watch_rested "$RU" "$SID"
expect_eq "RU-0 precondition: T1 and T2 wait on their decisions: neither ready, start refused on the approval, two asked of the person" \
  "|1|1|2|1" "$(ru_ready)|$(ru_start T1)|$(ru_status)|$(ru_said D1)"
poke "$RU" decisions rule D1 --option 2; RU_1="$RC|$(ru_ready)|$(ru_owes D1)"
expect_eq "RU-1 decisions rule D1 --option 2 frees T1 (exit 0): ready, its question closed" "0|T1|0" "$RU_1"
RU_N="$(ru_opened D1)|$(ru_opened D2)"; ru_pass
expect_eq "RU-2 three passes of the watch open no new round of the answered D1, nor of the open D2" "1|1|1|1" "$RU_N|$(ru_opened D1)|$(ru_opened D2)"
expect_eq "RU-1b …and start takes T1 (exit 0)" "0|0" "$(ru_start T1)"
poke "$RU" approve D2 --option 1
expect_eq "RU-1c approve D2 --option 1 frees T2 the same (exit 0), its question closed" "0|T1 T2|0" "$RC|$(ru_ready)|$(ru_owes D2)"
expect_eq "RU-1d …each command wrote one approval, of the same fields, which the dispatch wall's reader finds" "key by head said v use at|key by head said v use at|0|0" \
  "$(ru_wrote D1)|$(ru_wrote D2)|$(ru_stands D1)|$(ru_stands D2)"

ru_world ruled-own
poke "$RU" decisions rule D1 --own 'the shorter word wins' --cause 'two words were open' --belongs 'the greeting' --adds 0; RU_3="$RC"
expect_eq "RU-3 an own ruling of D1 (exit 0) is written, and leaves T1 waiting, start refused on the approval" "0|1||1|1" \
  "$RU_3|$(/usr/bin/grep -c '|d=D1|verb=ruled|.*|by=orchestrator|' "$RU_L")|$(ru_ready)|$(ru_start T1)"
expect_eq "RU-4 …the status still owes it on the person, by name, beside D2" "2|1|1" "$(ru_status)|$(ru_said D1)|$(ru_said D2)"
ru_pass
expect_eq "RU-5 …and three passes of the watch leave its one round open, opening none" "1|1" "$(ru_opened D1)|$(ru_owes D1)"
poke "$RU" decisions rule D1 --option 3
expect_eq "RU-6 an option its question lacks rules nothing over it (exit 1)" "1|0" "$RC|$(/usr/bin/grep -c '|d=D1|verb=ruled|said=3|' "$RU_L")"
poke "$RU" decisions rule D1 --option 1; RU_6="$RC|$(ru_ready)"
poke "$RU" decisions rule D2 --own 'the darker one' --cause 'two were open' --belongs 'the greeting' --adds 0; poke "$RU" approve D2 --option 2
expect_eq "RU-6b the person's option over an own ruling frees the task, by decisions rule and by approve" "0|T1|0|T1 T2|0|0" \
  "$RU_6|$RC|$(ru_ready)|$(ru_owes D1)|$(ru_owes D2)"
poke "$RU" decisions put D1 again; RU_7="$RC|$(ru_ready)|$(ru_owes D1)"; ru_pass
expect_eq "RU-7 D1 put again (exit 0) holds T1 once more, its question open and opened once by the put" "0|T2|1|2" "$RU_7|$(ru_opened D1)"
# A log an older version wrote holds the person's ruling and no approval beside it.
ru_world ruled-old
printf 'run/v1|ev=decision|entry=Δ8|d=D1|verb=ruled|said=2|by=%s|title=the word it says|at=2026-10-04T10:00:00Z\nrun/v1|ev=ask|key=decide:D1|reply=ruled|at=2026-10-04T10:00:00Z\n' "$GIT_AUTHOR_NAME" >> "$RU_L"; seal_fixture "$RU_P" "$RU_L"
RU_9="$(ru_owes D1)"; ru_pass; RU_9="$RU_9|$(ru_ready)|$(ru_opened D1)|$(ru_owes D1)|$(ru_status)"; poke "$RU" approve D1 --option 2
expect_eq "RU-9 a ruling logged with no approval holds T1, asked again once in three passes and said; approve frees it (exit 0)" \
  "0||2|1|2|0|T1|0" "$RU_9|$RC|$(ru_ready)|$(ru_owes D1)"
poke "$RU" standing give approval:D2
expect_eq "RU-8 an early yes for a decision is refused (exit 1), as a decision is answered on an option" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'approval:D2 reaches a decision')"

section "§REFRAME: a question the person rejects as framed keeps their words, takes no answer, frees no task and comes back only in new words"
# fails-when: a script rejects it (RE-1); an answer or the words rule it (RE-3, RE-5); a task it holds starts (RE-2, RE-5); it
# is asked again (RE-4) or its sentence taken (RE-6); the new round takes no answer (RE-7); a settled one is rejected (RE-8).
re_n() { /usr/bin/grep -c "$1" "$RU_L" || :; }
ru_world reframe "| T3 | 4 | build | the build T3. It builds. | implementor | — | 30 | REQ-x | lib/T3.sh | pending | — |"
RE_0="$(ru_ready)"; poke "$RU" decisions put D3 'the shade it takes' T3 "${PUT_PARTS[@]}"
expect_eq "RE-0 precondition: T3 is ready until D3 holds it" "T3|" "$RE_0|$(ru_ready)"
( cd "$RU" && CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER" decisions rule D1 --reframe 'mine' ) >/dev/null 2>&1
expect_eq "RE-1 a script's is refused (exit 1)" "1|0" "$?|$(re_n '|verb=withdrawn|')"
poke "$RU" decisions rule D1 --reframe 'it asks the "wrong" thing'
expect_eq "RE-2 AC-17.1 the person's (exit 0) keeps their words and name, closes the question and approves nothing: T1 waits" \
  "0|1|0|0|" "$RC|$(re_n "|d=D1|verb=withdrawn|said=it asks the 'wrong' thing|by=$GIT_AUTHOR_NAME|")|$(ru_owes D1)|$(re_n '|ev=approval|key=D')|$(ru_ready)"
poke "$RU" decisions rule D1 --option 1; RE_3="$RC"; poke "$RU" approve D1 --option 1
expect_eq "RE-3 AC-17.1 both commands refuse an answer to it (exit 1), saying why, and T1 waits" \
  "1|1|1|0|0|" "$RE_3|$RC|$(/usr/bin/grep -c 'rejected as framed.*in new words' <<< "$OUT")|$(re_n '|verb=ruled|')|$(re_n '|ev=approval|key=D')|$(ru_ready)"
ru_pass; forget_digest "$RU"; poke "$RU" tick; RE_4="$(/usr/bin/grep -c 'T1 — approval:D1, rejected as framed: put D1 again in new words' <<< "$OUT")"
OWED_ROOT="$RU" OWED_SID="$SID" OWED_PLAN="$RU_P" bash -c '. "$1/owed.sh" && owed_open --answers approved approve:D1 "approval: D1" x' _ "$HD_LIB" >/dev/null 2>&1
RE_4="$RE_4|$(ru_opened D1)|$(ru_owes D1)"; HD_R="$RU"; hd_wall T1 implementor >/dev/null
RE_4="$RE_4|$(/usr/bin/grep -cm1 'rejected as framed (put D1 again in new words)' "$TMPROOT/hd.wall")|$(/usr/bin/grep -c 'approve verb' "$TMPROOT/hd.wall")"; poke "$RU" decisions open
expect_eq "RE-4 nothing asks it again; tick, wall, list say why it waits" "1|1|0|1|0|1" \
  "$RE_4|$(/usr/bin/grep -c '^D1 .*in new words' <<< "$OUT")"
poke "$RU" decisions rule D3 --reframe 2
expect_eq "RE-5 words that read as an option rule nothing, and T3, held by the put alone, waits" "0|0|" \
  "$RC|$(re_n '|verb=ruled|')|$(ru_ready)"
RE_6=""; for d in D1 next; do poke "$RU" decisions put "$d" ' The WORD it  says' T1 "${PUT_AGAIN[@]}"; RE_6="$RE_6$RC|"; done; poke "$RU" decisions put D1 again
expect_eq "RE-6 AC-17.2 its sentence is refused (exit 1) respaced, under another number and by again" "1|1|1|3" "$RE_6$RC|$(re_n '|verb=put|')"
poke "$RU" decisions put D1 'the sound it makes' T1 "${PUT_AGAIN[@]}"; RE_7="$RC|$(/usr/bin/grep -c '^put: D1 · round 2 ' <<< "$OUT")|$(ru_ready)"
poke "$RU" decisions rule D1 --option 1
expect_eq "RE-7 AC-17.2 a new one opens round 2 (exit 0), and its answer frees T1" "0|1||0|T1" "$RE_7|$RC|$(ru_ready)"
RE_8=""; for d in D1 D3 D9; do poke "$RU" decisions rule "$d" --reframe 'no'; RE_8="$RE_8$RC|"; done
expect_eq "RE-8 one ruled, rejected or never put is refused (exit 1)" "1|1|1|2" "$RE_8$(re_n '|verb=withdrawn|')"
poke "$RU" decisions rule D2 --own 'the darker one' --cause 'two were open' --belongs 'the greeting' --adds 0; poke "$RU" decisions rule D2 --reframe 'neither'
expect_eq "RE-9 one the orchestrator ruled is still the person's to reject (exit 0), and T2 waits" "0|0|T1" "$RC|$(ru_owes D2)|$(ru_ready)"

section "§FREE: an approval, a ruling, an order and a finding's move each take their choice as arguments, with no conversation to read, write one event and print a way back that puts the state back as printed"
# fails-when: a free verb refuses, or picks its answer, for want of a message; it prints no way back, or prose; the
# printed command, run as printed, leaves the state moved; a ruling that grants a raise raises it with no prompt.
FR="$(make_repo free)"; git -C "$FR" commit -q --allow-empty -m i; FRP="$(s34_plan "$FR" 4)"; FRL="$(run_log "$FRP")"
sed 's/^parallel-budget: .*/&\noverrun-code: 3000/' "$FRP" > "$FRP.t"; mv "$FRP.t" "$FRP"
sed -e 's/| T1, T2 | 30/| T1, T2, approval:web | 30/' "$FRP" > "$FRP.t"; mv "$FRP.t" "$FRP"
FR_R="${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh"
fr_n() { /usr/bin/grep -c -- "$1" "$FRL" || :; }
# fr_back: the way back the verb printed, run as printed; FR_U holds it.
fr_back() { FR_U="$(printf '%s\n' "$OUT" | sed -n 's/^poker: [a-z-]* — undo: //p')"; [ -n "$FR_U" ] && ( cd "$FR" && export CLAUDE_CODE_SESSION_ID="$SID" && eval "${FR_U/#bash /bash \"\$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh\" }" ) >/dev/null 2>&1; }
fr_open() { bash "$FR_R" "$FRP" asks | /usr/bin/grep -c "key=$1|" || :; }
bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" owed_open --answers approved approve:web "approval: web" "Approve web?"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$FR" "$FRP" >/dev/null 2>&1
poke "$FR" approve web; FR_A="$RC|$(fr_n '|ev=approval|key=web|')|$(bash "$FR_R" "$FRP" approved web; echo $?)"; fr_back
expect_eq "FREE-1 approve web records it (exit 0) in one event with no message read; its way back cancels it" \
  "0|1|0|0|1" "$FR_A|$?|$(bash "$FR_R" "$FRP" approved web; echo $?)"
expect_contains "FREE-1b …and the way back is the command, not prose" "session-poker.sh approve web --undo" "$FR_U"
poke "$FR" decisions put D1 'the room' --holds none "${PUT_PARTS[@]}"; poke "$FR" decisions rule D1 --option 2
FR_D="$RC|$(fr_n '|d=D1|verb=ruled|')|$(fr_open decide:D1)|$(printf '%s' "$OUT" | /usr/bin/grep -c 'ruled: D1 · option 2')"; fr_back
expect_eq "FREE-2 decisions rule D1 --option 2 rules it (exit 0), closing its question; its way back puts D1 again, open" \
  "0|1|0|1|0|1|2" "$FR_D|$?|$(fr_open decide:D1)|$(fr_n '|d=D1|verb=put|')"
poke "$FR" decisions put D2 'the budget' --holds none "${PUT_PARTS[@]}" --grants 1=raise:overrun-code:6; poke "$FR" decisions rule D2 --option 1
expect_eq "FREE-3 a ruling whose option grants a raise raises nothing (exit 0) and prints the raise command, which asks" \
  "0|0|1" "$RC|$(fr_n '|ev=raise|')|$(printf '%s' "$OUT" | /usr/bin/grep -c 'session-poker.sh approve raise overrun-code --to 6 --adds 0')"
poke "$FR" order 'hold the suites'; FR_O="$RC|$(bash "$FR_R" "$FRP" order | /usr/bin/grep -c 'order=given')"; fr_back
expect_eq "FREE-4 order records its words (exit 0) with no message read; its way back lifts it" \
  "0|1|0|1" "$FR_O|$?|$(bash "$FR_R" "$FRP" order | /usr/bin/grep -c 'order=none')"
FR="$RVG"; FRL="$VG_LOG"; RS_F="record/wave-01-fixture/past-waiver.md#1"
printf 'findings: 1\nfinding: 1 S3 off lib/a.sh:1 a side path\n' >> "$VG_DIR/past-waiver.md"; poke "$RVG" finding-move "$RS_F" defer --why 'carried this release' --starter person
fr_to() { bash -c '. "$1"; proof_move_line "$2" "$3"' _ "$S46_LIB" "$PVG" "$RS_F" | /usr/bin/grep -o '|to=[a-z]*|'; }
FR_W="$(fr_to)"; FR_N="$(fr_n "|ev=finding|ref=$RS_F|")"; poke "$RVG" finding-move "$RS_F" defer
expect_eq "FREE-5a a move to defer with no --why is the usage error (exit 2), and writes no move" "2|$FR_N|1" \
  "$RC|$(fr_n "|ev=finding|ref=$RS_F|")|$(printf '%s' "$OUT" | /usr/bin/grep -c -- "fix or defer, --why")"
poke "$RVG" finding-move "$RS_F" fix --why 'fix it' --starter person; FR_F="$RC|$(fr_to)"; fr_back
expect_eq "FREE-5 finding-move to fix by the person, with no message to read, moves it (exit 0); its way back moves it to its old place, with its why" \
  "|to=defer||0||to=fix||0||to=defer|" "$FR_W|$FR_F|$?|$(fr_to)"

finish
