#!/bin/bash
# hooks/session-poker.sh, shard 3 of 4: Sections 56 to 74.
# Design: tests/session-poker.test.sh's header. Sections 57 to 70 share repositories.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/poker-helpers.sh"

# Red evidence: W2_POKER_UNDER_TEST=/tmp/mutant.sh bash tests/session-poker-3.test.sh
POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"

# Named here: a suite is mapped from its own lines, never the prelude's.
S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
S31_STOP_HOOK="${BIONIC_HOOKS_DIR}/stop.sh"
. "$(dirname "$0")/session-poker.prelude.sh"

section "Section 56 §FACT: a reading is a review proof with a question, a reader, a result and a scope (wave-27 T2; REQ-2 AC-2.1, REQ-1 AC-1.4, REQ-4 AC-4.3; D1, D7)"
# Every refusal of proof-add review leaves the plan byte-identical.
# Roster `questions=` are by hand; the checks file is a copy a case may remove.
S56_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
s56_last() {
  bash -c '. "$1" && proof_last "$2" "$3" "$4"' _ "$S46_LIB" "$1" "$2" "${3:-}" 2>/dev/null
}
R56="$(make_repo s56-fact)"; ( cd "$R56" && git commit -q --allow-empty -m init )
S56_B="$(git -C "$R56" rev-parse HEAD)"
P56="$(s42_plan "$R56" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${S56_B:0:8}
  branch: wave/01-fixture")"
s42_builds_landed "$P56"
git -C "$R56" worktree add -q -b wave/01-fixture "$R56/.worktrees/01-fixture" "$S56_B" >/dev/null 2>&1
for s56c in 1 2 3 4; do git -C "$R56/.worktrees/01-fixture" commit -q --allow-empty -m "C$s56c" >/dev/null 2>&1; done
S56_C2="$(git -C "$R56/.worktrees/01-fixture" rev-parse HEAD~2)"
S56_C3="$(git -C "$R56/.worktrees/01-fixture" rev-parse HEAD~1)"; S56_C4="$(git -C "$R56/.worktrees/01-fixture" rev-parse HEAD)"
S56_REC="$R56/.bionic/docs/record/wave-01-fixture"; mkdir -p "$S56_REC"
s56_rec() {
  local f="$S56_REC/$1" a="$2" b="$3" q="$4" r="$5" s="$6" l; shift 6
  { printf '# reading\n\n'
    [ "$a" = - ] || printf 'reviewed: %s..%s\n' "$a" "$b"
    [ "$q" = - ] || printf 'question: %s\n' "$q"
    [ "$r" = - ] || printf 'result: %s\n' "$r"
    [ "$s" = - ] || printf 'scope: %s\n' "$s"
    for l in "$@"; do printf '%s\n' "$l"; done
    printf '\nwhat the reader found\n'; } > "$f"
}
S56_OSID="5f5f5f5f-0000-4000-8000-000000000055"
new_roster "$R56"; roster_header > "$(roster_of "$R56" "$S56_OSID")"
s56_files() { local o="" n; for n in "$@"; do o="${o:+$o,}.bionic/docs/record/wave-01-fixture/$n.md"; done; printf '%s' "$o"; }
s56_row() {
  local r
  if [ $# -ge 4 ]; then
    r="$(roster_row_fixture session="$SID" name="$2" agent_id="a-$2" subagent_type="$3" files="${5-}")"
    printf '%s|questions=%s\n' "$r" "$4"
  else
    roster_row_fixture session="$SID" name="$2" agent_id="a-$2" subagent_type="$3"
  fi >> "$1"
}
p56() { poke "$R56" proof-add review "record/wave-01-fixture/$1.md" "${@:2}"; }
# s56_reading <record> <question> [<checks file>] -> RC and OUT as poke sets them, from lib/proof.sh proof_reading alone: a
# record's shape is that one function's rule, so it is read without starting the verb; the cases that run proof-add review
# keep the verb's own wiring tested, its refusal leaving the plan as it was among them.
s56_reading() { OUT="$(bash -c '. "$1" && proof_reading "$2" "$3" "${4:-}"' _ "$S46_LIB" "$@" 2>&1)"; RC=$?; }
S56_RS="$(roster_of "$R56")"; S56_RO="$(roster_of "$R56" "$S56_OSID")"
s56_row "$S56_RS" implementor implementor
s56_row "$S56_RS" w-aud bionic:auditor evidence \
  "$(s56_files ev1 no-reviewed no-question no-result no-scope fine partial other-q ev-fail ev-narrow ev2)"
s56_row "$S56_RS" w-crit bionic:critic adversarial,structure "$(s56_files adv-late adv1 st-crit)"
s56_row "$S56_RS" w-rev bionic:critic structure "$(s56_files st-all st-no-single st-maybe st-bare)"
s56_row "$S56_RS" w-impl bionic:implementor evidence
s56_row "$S56_RS" w-noq bionic:auditor
s56_row "$S56_RO" w-old bionic:critic adversarial "$(s56_files adv2)"
s56_row "$S56_RS" w-two bionic:critic adversarial
s56_row "$S56_RO" w-two bionic:implementor adversarial
# The other session is one that still runs (this suite's own process stands in for it): only an ended session's roster is skipped.
mkdir -p "$CLAUDE_CONFIG_DIR/sessions"
jq -n --argjson p "$$" --arg t "$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$$" | awk '{ $1 = $1; print }')" --arg s "$S56_OSID" --arg c "$R56" \
  '{pid: $p, sessionId: $s, procStart: $t, cwd: $c}' > "$CLAUDE_CONFIG_DIR/sessions/$$.json"
expect_regex "56a0 precondition: the working branch's head is C4, a 40-hex commit" '^[0-9a-f]{40}$' "$S56_C4"
expect_eq "56a0b precondition: a fixture row carries the appended questions key, read by key" "evidence" \
  "$(/usr/bin/grep -F '|name=w-aud|' "$S56_RS" | tr '|' '\n' | sed -n 's/^questions=//p')"
expect_eq "56a0c precondition: …and its role, as the production writer wrote it" "bionic:auditor" \
  "$(/usr/bin/grep -F '|name=w-aud|' "$S56_RS" | tr '|' '\n' | sed -n 's/^subagent_type=//p')"
s34_gate "$R56"
expect_eq "56a0d precondition: the fixture's run at 15 is admitted by the real commit gate" "0" "$GATE_RC"
[ "$GATE_RC" = 0 ] || printf '      the gate said: %s\n' "$GATE_ERR" | head -6

s56_rec ev1.md "${S56_B:0:10}" "$S56_C2" evidence pass piece
# fails-when: the refusal for a page naming no branch names a state section, which the write hook refuses.
cp "$P56" "$TMPROOT/p56-wb"; /usr/bin/grep -v '^working-branch:' "$TMPROOT/p56-wb" > "$P56"
p56 ev1 --question evidence --reader w-aud; S56_WB1="$RC|$OUT"
sed 's#^working-branch: .*#working-branch: wave/none#' "$TMPROOT/p56-wb" > "$P56"
p56 ev1 --question evidence --reader w-aud; S56_WB2="$RC|$OUT"; cp "$TMPROOT/p56-wb" "$P56"
expect_contains "56WB a page whose header names no working-branch: refused, naming the header as its place" "1|poker: REFUSED" "$S56_WB1"
expect_contains "56WB2 …the act that clears it: working-branch: in the plan's header" "to the plan's header" "$S56_WB1"
expect_absent "56WB3 …and no state section" "SDLC State" "$S56_WB1"
expect_contains "56WB4 a working branch naming no commit: refused, naming the header's working-branch: line" "working-branch: in the plan's header" "$S56_WB2"
expect_absent "56WB5 …and no state section" "SDLC State" "$S56_WB2"
s42_snap "$R56" "$P56"
p56 ev1 --question evidence --reader w-aud
expect_eq "56a §FACT-shape a whole reading record registers (exit 0)" "0" "$RC"
expect_eq "56a2 …the plan byte for byte as it was: the proof is the run's log's" "$(cksum < "$TMPROOT/s42-before")" "$(cksum < "$P56")"
expect_regex "56a3 …the proof line with the four reading fields, in the table's order" \
  "^proved: kind=review head=${S56_C2} at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z evidence=record/wave-01-fixture/ev1.md question=evidence reader=w-aud result=pass scope=piece$" \
  "$(s46_proved "$P56")"
expect_contains "56a4 …and the success line names them" "question=evidence reader=w-aud result=pass scope=piece" "$OUT"
expect_eq "56a5 proof_last review evidence reads that question's head" "$S56_C2" "$(s56_last "$P56" review evidence)"
expect_eq "56a6 …a question never read reads nothing" "" "$(s56_last "$P56" review adversarial)"
expect_eq "56a7 …and with no question, the last review proof of any question (1.11.0's reading)" "$S56_C2" "$(s56_last "$P56" review)"
s34_gate "$R56"
expect_eq "56a8 …and with the reading registered, the next commit against it is admitted by the real gate" "0" "$GATE_RC"
[ "$GATE_RC" = 0 ] || printf '      the gate said: %s\n' "$GATE_ERR" | head -6

s56_rec no-reviewed.md - - evidence pass piece
s56_rec no-question.md "$S56_C2" "$S56_C3" - pass piece
s56_rec no-result.md "$S56_C2" "$S56_C3" evidence - piece
s56_rec no-scope.md "$S56_C2" "$S56_C3" evidence pass -
s56_rec fine.md "$S56_C2" "$S56_C3" evidence fine piece
s56_rec partial.md "$S56_C2" "$S56_C3" evidence pass partial
s56_rec other-q.md "$S56_C2" "$S56_C3" adversarial pass piece
s56_reading "$S56_REC/no-reviewed.md" evidence
expect_eq "56b a record with no reviewed: line is refused (exit 1)" 1 "$RC"
expect_contains "56b2 …naming the line" "no reviewed:" "$OUT"
s56_reading "$S56_REC/no-question.md" evidence
expect_eq "56b3 a record with no question: line is refused (exit 1)" 1 "$RC"
expect_contains "56b4 …naming the line" "no question:" "$OUT"
s56_reading "$S56_REC/no-result.md" evidence
expect_eq "56b5 a record with no result: line is refused (exit 1)" 1 "$RC"
expect_contains "56b6 …naming the line" "no result:" "$OUT"
s56_reading "$S56_REC/no-scope.md" evidence
expect_eq "56b7 a record with no scope: line is refused (exit 1)" 1 "$RC"
expect_contains "56b8 …naming the line" "no scope:" "$OUT"
s56_reading "$S56_REC/fine.md" evidence
expect_eq "56b9 AC-2.1 result: fine, outside the set, is refused (exit 1)" 1 "$RC"
expect_contains "56b10 …naming the value and the set" "'fine', which is not one of pass, flag or fail" "$OUT"
s56_reading "$S56_REC/partial.md" evidence
expect_eq "56b11 scope: partial, outside the set, is refused (exit 1)" 1 "$RC"
expect_contains "56b11b …naming the value" "'partial'" "$OUT"
s56_reading "$S56_REC/other-q.md" evidence
expect_eq "56b12 a record whose question: is not the operand is refused (exit 1)" 1 "$RC"
expect_contains "56b13 …naming both" "question: adversarial, but the proof is for evidence" "$OUT"
s56_reading "$S56_REC/ev1.md" evidence
expect_eq "56b13b control: the whole record 56a registered reads as its result, scope and start (exit 0)" "0|pass piece ${S56_B:0:10}" "$RC|$OUT"
s42_snap "$R56" "$P56"
p56 fine --question evidence --reader w-aud
s42_unchanged "56b13c the verb refuses a record proof_reading refuses, in its words" 1 "$P56"
expect_contains "56b13d …naming the value and the set" "'fine', which is not one of pass, flag or fail" "$OUT"
p56 ev1 --question style --reader w-aud
s42_unchanged "56b14 a question outside evidence, adversarial, structure" 1 "$P56"
expect_contains "56b15 …naming the three" "evidence, adversarial or structure" "$OUT"
p56 ev1 --question evidence
s42_unchanged "56b16 --question with no --reader is the usage error" 2 "$P56"
p56 ev1 --reader w-aud
s42_unchanged "56b17 --reader with no --question is the usage error" 2 "$P56"
poke "$R56" proof-add regression record/wave-01-fixture/ev1.md --question evidence --reader w-aud
s42_unchanged "56b18 the reading flags on a floor proof are the usage error" 2 "$P56"
p56 ev1 --question evidence --reader w-aud --scope whole
s42_unchanged "56b19 …and so is a flag the verb does not take" 2 "$P56"

s56_rec ev-fail.md "${S56_B:0:10}" "$S56_C3" evidence fail whole
s42_snap "$R56" "$P56"
p56 ev-fail --question evidence --reader w-aud
expect_eq "56c a failing reading registers (exit 0)" "0" "$RC"
expect_contains "56c2 …carrying result=fail scope=whole" \
  "evidence=record/wave-01-fixture/ev-fail.md question=evidence reader=w-aud result=fail scope=whole" "$(s46_proved "$P56" | tail -1)"

printf '# review\n\nreviewed: %s..%s\n' "$S56_C3" "$S56_C4" > "$S56_REC/legacy.md"
s42_snap "$R56" "$P56"
p56 legacy
expect_eq "56d a review proof with no --question registers as before (exit 0)" "0" "$RC"
expect_regex "56d2 …in 1.11.0's four-field shape" \
  "^proved: kind=review head=${S56_C4} at=[^ ]+ evidence=record/wave-01-fixture/legacy.md$" "$(s46_proved "$P56" | tail -1)"
expect_eq "56d3 …which no question reads as its own" "$S56_C3" "$(s56_last "$P56" review evidence)"

# The adversarial reading starts at the plan's base, though evidence was read to C3.
s56_rec adv-late.md "$S56_C2" "$S56_C4" adversarial pass piece
s56_rec adv1.md "${S56_B:0:10}" "$S56_C4" adversarial flag whole
s42_snap "$R56" "$P56"
p56 adv-late --question adversarial --reader w-crit
s42_unchanged "56e a first adversarial reading starting past the plan's base" 1 "$P56"
expect_contains "56e2 …naming the base" "past the plan's base ${S56_B:0:12}" "$OUT"
p56 adv1 --question adversarial --reader w-crit
expect_eq "56e3 …and one from the base registers" "0" "$RC"
expect_eq "56e4 proof_last review adversarial reads its head" "$S56_C4" "$(s56_last "$P56" review adversarial)"
s56_rec ev-narrow.md "$S56_C4" "$S56_C4" evidence pass piece
s56_rec ev2.md "$S56_C3" "$S56_C4" evidence pass piece
s42_snap "$R56" "$P56"
p56 ev-narrow --question evidence --reader w-aud
s42_unchanged "56e5 an evidence reading past evidence's own last proof, though the last review of any question is at C4" 1 "$P56"
expect_contains "56e6 …naming that proof" "past the last evidence proof ${S56_C3:0:12}" "$OUT"
p56 ev2 --question evidence --reader w-aud
expect_eq "56e7 …and one from it registers" "0" "$RC"

s56_rec adv2.md "$S56_C2" "$S56_C4" adversarial pass piece
s42_snap "$R56" "$P56"
p56 adv2 --question adversarial --reader ghost
s42_unchanged "56f AC-1.4 a reader with no roster row on this machine" 1 "$P56"
expect_contains "56f2 …naming the name" "ghost" "$OUT"
p56 ev2 --question evidence --reader w-impl
s42_unchanged "56f3 AC-1.4 a reader whose row is a writer's, though it names the question" 1 "$P56"
expect_contains "56f4 …naming its role" "bionic:implementor" "$OUT"
p56 ev2 --question evidence --reader w-noq
s42_unchanged "56f5 a reader role whose row names no questions" 1 "$P56"
expect_contains "56f6 …naming the question it was not dealt" "evidence" "$OUT"
p56 adv2 --question adversarial --reader w-aud
s42_unchanged "56f7 a reader role dealt another question" 1 "$P56"
p56 adv2 --question adversarial --reader w-two
s42_unchanged "56f8 a name a writer row carries in another session's roster" 1 "$P56"
expect_contains "56f9 …naming the writer role" "bionic:implementor" "$OUT"
p56 adv2 --question adversarial --reader 'w old'
s42_unchanged "56f10 a reader name the space-separated line cannot hold" 1 "$P56"
p56 adv2 --question adversarial --reader w-old
expect_eq "56f11 a reader row in a predecessor session's roster is found (exit 0)" "0" "$RC"
expect_contains "56f12 …and reader= is that row's name" "question=adversarial reader=w-old result=pass scope=piece" \
  "$(s46_proved "$P56" | tail -1)"

# A reviewer whose roster is gone is found by the wall's own dispatch event.
s56_dispatch() {  # <name> <role> [cancel]
  local r; r="$(roster_row_fixture status=launching session="$S56_OSID" name="$1" agent_id= subagent_type="$2" row=T3 \
    files="$(s56_files "$1-adv")" brief=".bionic/docs/record/wave-01-fixture/briefs/$1.md" plan="$P56")|questions=adversarial"
  printf '# brief\n' > "$S56_REC/briefs/$1.md"; s56_rec "$1-adv.md" "$S56_C2" "$S56_C4" adversarial pass piece
  ( . "${S46_LIB%/*}/loader.sh" && bionic_need fields.sh line_field && bionic_need roster.sh roster_dispatch_event \
    && bionic_need units.sh units_dispatch_back && BIONIC_ROOT="$R56" BIONIC_SID="$S56_OSID" roster_dispatch_event "$r" ${3:-} )
}
mkdir -p "$S56_REC/briefs"; S56_LOG="$(plan_fixture_log "$P56")"
s56_dispatch w-gone bionic:critic; s56_dispatch w-cut bionic:critic; s56_dispatch w-cut bionic:critic cancel
s56_rec w-gone-x.md "$S56_C2" "$S56_C4" adversarial pass piece
expect_eq "R-RESTART0 the wall's dispatch event carries the row's questions= and files=" \
  "adversarial .bionic/docs/record/wave-01-fixture/w-gone-adv.md" "$(/usr/bin/grep -F '|name=w-gone|' "$S56_LOG" \
  | tr '|' '\n' | sed -n 's/^questions=//p; s/^files=//p' | tr '\n' ' ' | sed 's/ $//')"
expect_contains "R-RESTART0b …and w-cut's launch is cancelled" "|ev=cancel|of=dispatch|row=T3|name=w-cut|" "$(cat "$S56_LOG")"
expect_eq "R-RESTART0c a roster names w-old, none w-gone or w-cut" "${S56_RO##*/}" "$(for s56n in w-old w-gone w-cut; do /usr/bin/grep -lF "|name=$s56n|" "$R56/.bionic/tmp"/roster-*.state; done | sed 's#.*/##')"
s42_snap "$R56" "$P56"
p56 w-gone-adv --question adversarial --reader w-gone
expect_eq "R-RESTART1 a reviewer only the run's log names registers (exit 0)" "0" "$RC"
expect_contains "R-RESTART2 …as its reading" "question=adversarial reader=w-gone result=pass scope=piece (bionic:critic)" "$OUT"
s42_snap "$R56" "$P56"
p56 w-gone-x --question adversarial --reader w-gone
s42_unchanged "R-RESTART3 a record its dispatch does not name" 1 "$P56"
expect_contains "R-RESTART3b …is not its own" "was not written by the reviewer w-gone" "$OUT"
p56 w-cut-adv --question adversarial --reader w-cut
s42_unchanged "R-RESTART4 a reviewer whose one dispatch was cancelled" 1 "$P56"
expect_contains "R-RESTART4b …is a name nothing records" "names the reviewer w-cut" "$OUT"

S56_IDS="reuse one-site first-principles single-job open-closed substitution narrow-interface dependency-direction"
s56_tree() {
  mkdir -p "$1/hooks" "$1/scripts"
  cp "$BIONIC_HOOKS_DIR"/*.sh "$1/hooks/"; cp -R "$BIONIC_HOOKS_DIR/poker" "$1/hooks/poker"
  cp -R "$(cd "$BIONIC_HOOKS_DIR/../payload/scripts/lib" && pwd -P)" "$1/scripts/lib"
  cp "$BIONIC_HOOKS_DIR"/../payload/scripts/*.sh "$1/scripts/"
  if [ $# -ge 2 ]; then mkdir -p "$1/context"; printf '%s' "$2" > "$1/context/checks-structure.md"; fi
}
S56_CHECKS="$(printf '# Structure checks\n\n'; for s56i in $S56_IDS; do printf -- '- **%s** — the check, and a failing case.\n' "$s56i"; done)"
s56_tree "$TMPROOT/s56-tree" "$S56_CHECKS"
S56_CK="$TMPROOT/s56-tree/context/checks-structure.md"
mkdir -p "$TMPROOT/s56-noids"; printf '# Structure checks\n\nNo items here.\n' > "$TMPROOT/s56-noids/checks-structure.md"
s56_checks() {
  local i; for i in $S56_IDS; do [ "$i" = "$1" ] || printf 'check: %s PASS nothing to report\n' "$i"; done
  [ -z "${2:-}" ] || printf '%s\n' "$2"
}
S56_ALL="$(s56_checks none)"
s56_rec st-all.md "${S56_B:0:10}" "$S56_C4" structure pass whole "$S56_ALL"
s56_rec st-no-single.md "${S56_B:0:10}" "$S56_C4" structure pass whole "$(s56_checks single-job)"
s56_rec st-maybe.md "${S56_B:0:10}" "$S56_C4" structure pass whole "$(s56_checks single-job 'check: single-job MAYBE unsure')"
s56_rec st-bare.md "${S56_B:0:10}" "$S56_C4" structure pass whole "$(s56_checks single-job 'check: single-job PASS')"
S56_POKER_REAL="$POKER"
s56_reading "$S56_REC/st-no-single.md" structure "$S56_CK"
expect_eq "56g AC-4.3 a structure record that leaves single-job unanswered is refused (exit 1)" 1 "$RC"
expect_contains "56g2 …naming the id" "leaves single-job unanswered" "$OUT"
s56_reading "$S56_REC/st-maybe.md" structure "$S56_CK"
expect_eq "56g3 a check answered outside PASS, FLAG, FAIL, n/a is refused (exit 1)" "1|1" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c 'leaves single-job unanswered')"
s56_reading "$S56_REC/st-bare.md" structure "$S56_CK"
expect_eq "56g4 a check answered with no reason is refused (exit 1)" "1|1" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c 'leaves single-job unanswered')"
s56_reading "$S56_REC/st-all.md" structure "$TMPROOT/s56-bare/context/checks-structure.md"
expect_eq "56g5 a structure reading where the lib root holds no checks file is refused (exit 1)" 1 "$RC"
expect_contains "56g6 …naming the file it read for the ids" "s56-bare/context/checks-structure.md could not be read" "$OUT"
s56_reading "$S56_REC/st-all.md" structure "$TMPROOT/s56-noids/checks-structure.md"
expect_eq "56g7 a checks file that names no check id is refused (exit 1)" 1 "$RC"
expect_contains "56g7b …saying so" "names no check id" "$OUT"
s42_snap "$R56" "$P56"
POKER="$TMPROOT/s56-tree/hooks/session-poker.sh"
p56 st-all --question structure --reader w-rev
expect_eq "56g8 a structure record answering all eight registers (exit 0)" "0" "$RC"
expect_contains "56g9 …as a structure reading by a critic dealt structure alone" "question=structure reader=w-rev result=pass scope=whole" \
  "$(s46_proved "$P56" | tail -1)"
s56_rec st-crit.md "$S56_C4" "$S56_C4" structure flag piece "$S56_ALL"
p56 st-crit --question structure --reader w-crit
expect_eq "56g10 …and by a critic whose row lists it among two questions" "0" "$RC"
POKER="$S56_POKER_REAL"
# The shipped checks file owes three checks, so all eight or those three pass.
S56_SHIPPED="${BIONIC_HOOKS_DIR}/../payload/context/checks-structure.md"
s56_read() { s56_reading "$1" structure "$S56_SHIPPED"; printf '%s' "$OUT"; }
s56_rec st-three.md "${S56_B:0:10}" "$S56_C4" structure pass whole 'check: reuse PASS nothing to report' 'check: one-site PASS nothing to report' \
  'check: first-principles PASS the change removes its cause'
s56_rec st-no-fp.md "${S56_B:0:10}" "$S56_C4" structure pass whole 'check: reuse PASS nothing to report' 'check: one-site PASS nothing to report'
s56_rec st-no-onesite.md "${S56_B:0:10}" "$S56_C4" structure pass whole 'check: reuse PASS nothing to report' \
  'check: first-principles PASS the change removes its cause'
expect_eq "56g11 the shipped checks file accepts a record answering the eight ids" "pass whole ${S56_B:0:10}" "$(s56_read "$S56_REC/st-all.md")"
expect_eq "56g11b …and one answering reuse, one-site and first-principles alone" "pass whole ${S56_B:0:10}" "$(s56_read "$S56_REC/st-three.md")"
expect_contains "56g11c …and refuses one that leaves first-principles unanswered" "leaves first-principles unanswered" \
  "$(s56_read "$S56_REC/st-no-fp.md")"
expect_contains "56g12 …and refuses one that leaves one-site unanswered" "leaves one-site unanswered" \
  "$(s56_read "$S56_REC/st-no-onesite.md")"
expect_eq "56h no projection copy is left beside the plan" "" \
  "$(find "$R56/.bionic/docs/plans" -name '*.plan.md.*' 2>/dev/null)"
POKE_BOUND="$S56_BOUND_WAS"

section "Section 57 §JUDGE §WHOLE §WAIVE: facts_state says, per owed fact, whether it holds at a head; waive is the user's act (wave-27 T9; REQ-1 AC-1.2 AC-1.6, REQ-2 AC-2.3 AC-2.4, REQ-3 AC-3.1; D2, D10)"
# Fact lines are the production writer's, appended as the verbs write them (`sp_fact`).
S57_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
S57_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
R57="$(make_repo s57-judge)"; ( cd "$R57" && git commit -q --allow-empty -m init )
S57_B="$(git -C "$R57" rev-parse HEAD)"
P57="$(s42_plan "$R57" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${S57_B:0:8}
  branch: wave/01-fixture")"
git -C "$R57" worktree add -q -b wave/01-fixture "$R57/.worktrees/01-fixture" "$S57_B" >/dev/null 2>&1
S57_WT="$R57/.worktrees/01-fixture"
S57_C1="$(s57_commit "$S57_WT" lib/a.sh C1)"
S57_C2="$(s57_commit "$S57_WT" lib/a.sh C2)"
S57_C3="$(s57_commit "$S57_WT" .bionic/docs/record/wave-01-fixture/note.md C3)"
S57_C4="$(s57_commit "$S57_WT" lib/b.sh C4)"
L57="$(run_log "$P57")"
cp "$P57" "$TMPROOT/s57-clean"; cp "$L57" "$TMPROOT/s57-clean.log"
s57_reset() { cp "$TMPROOT/s57-clean" "$P57"; cp "$TMPROOT/s57-clean.log" "$L57"; }
s57_add() { sp_fact "$1" "$2"; }
s57_fact() {
  s57_add "${5:-$P57}" "$(bash -c '. "$1" && proof_line review "$2" 2026-10-04T12:00:00Z "$3" "$4" w-read "$5" "$6"' \
    _ "$S57_LIB" "$2" "record/wave-01-fixture/$1-$3-$4.md" "$1" "$3" "$4")"
}
s57_floor() {
  s57_add "${2:-$P57}" "$(bash -c '. "$1" && proof_line regression "$2" 2026-10-04T12:00:00Z record/wave-01-fixture/floor.log' _ "$S57_LIB" "$1")"
}
s57_waiver() {
  s57_add "$P57" "$(bash -c '. "$1" && proof_waiver_line "$2" "$3" "$GIT_AUTHOR_NAME" 2026-10-04T12:00:00Z "ship it"' _ "$S57_LIB" "$1" "$2")"
}
s57_state() {
  S57_OUT="$(bash -c '. "$1" && facts_state "$2" "$3"' _ "$S57_LIB" "$1" "$2" 2>/dev/null)"; S57_RC=$?
}
s57_of() {
  printf '%s\n' "$S57_OUT" | F="$1" awk 'index($0, ENVIRON["F"] "\t") == 1 { print substr($0, length(ENVIRON["F"]) + 2); exit }'
}
# A landing and the person's words, each one line of the run's log in the shape its verb writes.
s57_event() { printf 'run/v1|%s|at=2026-10-04T12:30:00Z\n' "$1" >> "$L57" && seal_fixture "$P57" "$L57"; }
s57_landed() { s57_event "ev=published|row=$1|commit=$2|kind=queue|by=-|why=-"; }
s57_instructed() {
  s57_event "ev=instruct|act=given|id=I1|said=land $1 past the waiver"
  s57_event "ev=instruct|act=disposed|id=I1|to=mechanism|ref=$1"
}
S57_EV="$(printf 'review\tevidence\tbionic:auditor\tpiece')"
S57_AD="$(printf 'review\tadversarial\tbionic:critic\tpiece')"
S57_ST="$(printf 'review\tstructure\tbionic:critic\tpiece')"
S57_ADW="$(printf 'review\tadversarial\tbionic:critic\twhole')"
S57_STW="$(printf 'review\tstructure\tbionic:critic\twhole')"
s57_all() {
  printf 'regression\t%s\n%s\t%s\n%s\t%s\n%s\t%s\n%s\t%s\n%s\t%s' "$1" "$S57_EV" "$2" "$S57_AD" "$3" "$S57_ST" "$4" "$S57_ADW" "$5" "$S57_STW" "$6"
}
expect_regex "57a0 precondition: the working branch's head is C4, a 40-hex commit" '^[0-9a-f]{40}$' "$S57_C4"
expect_eq "57a0b precondition: C3 touches the docs root alone" ".bionic/docs/record/wave-01-fixture/note.md" \
  "$(git -C "$S57_WT" show --name-only --format= "$S57_C3")"
expect_eq "57a0c precondition: …and C4 a tracked path outside it" "lib/b.sh" "$(git -C "$S57_WT" show --name-only --format= "$S57_C4")"
expect_eq "57a0d precondition: the dealing for this plan (double, wave): the floor, three piece reads, two whole reads" \
  "$(printf 'regression\n%s\n%s\n%s\n%s\n%s' "$S57_EV" "$S57_AD" "$S57_ST" "$S57_ADW" "$S57_STW")" \
  "$(bash -c '. "$1" && facts_owed double wave' _ "$S57_LIB")"

s57_reset; s57_floor "$S57_C4"
for s57q in evidence adversarial structure; do s57_fact "$s57q" "$S57_C4" pass piece; done
s57_fact adversarial "$S57_C4" pass whole; s57_fact structure "$S57_C4" pass whole
s57_state "$P57" "$S57_C4"
expect_eq "57a §JUDGE every owed fact read at the head: each owed line, covered" \
  "$(s57_all covered covered covered covered covered covered)" "$S57_OUT"
expect_eq "57a2 …and rc 0" "0" "$S57_RC"
s57_reset; s57_floor "$S57_C4"
s57_fact evidence "$S57_C4" pass piece; s57_fact structure "$S57_C4" pass piece; s57_fact structure "$S57_C4" pass whole
s57_fact adversarial "$S57_C1" pass whole; s57_fact adversarial "$S57_C1" pass piece
s57_state "$P57" "$S57_C4"
expect_eq "57b §JUDGE AC-2.3 code landed past the last adversarial head: uncovered, naming the range nobody read" \
  "uncovered	${S57_C1}..${S57_C4}" "$(s57_of "$S57_AD")"
expect_eq "57b2 …the run does not hold (rc 1)" "1" "$S57_RC"
expect_eq "57b3 …while the questions read at the head stay covered" "covered" "$(s57_of "$S57_ST")"
expect_eq "57b4 …and the whole read taken at C1 holds only as far as its question's chain: uncovered over the same range (wave-36 T7; D9: the whole-scope rule is gone)" \
  "uncovered	${S57_C1}..${S57_C4}" "$(s57_of "$S57_ADW")"
s57_reset; s57_floor "$S57_C4"
for s57q in evidence adversarial structure; do s57_fact "$s57q" "$S57_C2" pass piece; done
s57_fact adversarial "$S57_C2" pass whole; s57_fact structure "$S57_C2" pass whole
s57_state "$P57" "$S57_C3"
expect_eq "57c §JUDGE a docs-only tail: past the last head only the docs root changed, so every reading line is covered" \
  "$(s57_all "unproved	no whole run in this head's history; the newest, at ${S57_C4:0:8}, passed; the last whole run read ${S57_C4:0:12}, which is not in the history of ${S57_C3:0:12}" covered covered covered covered covered)" \
  "$(printf '%s\n' "$S57_OUT" | awk -F'\t' -v OFS='\t' '$1 == "regression" { NF = 3 } { print }')"
expect_eq "57c2 …rc 1, for the floor alone" "1" "$S57_RC"
s57_state "$P57" "$S57_C4"
expect_eq "57c3 …and one code commit more is uncovered from the same last head" "uncovered	${S57_C2}..${S57_C4}" "$(s57_of "$S57_EV")"
s57_reset; s57_floor "$S57_C4"
for s57q in evidence adversarial structure; do s57_fact "$s57q" "$S57_C1" pass piece; done
s57_state "$P57" "$S57_C3"
expect_eq "57c4 …a tail whose docs commit follows a code commit is not docs-only" "uncovered	${S57_C1}..${S57_C3}" "$(s57_of "$S57_ST")"

s57_reset; s57_floor "$S57_C4"
s57_fact evidence "$S57_C2" pass piece; s57_fact evidence "$S57_C4" fail piece
s57_state "$P57" "$S57_C4"
expect_eq "57d §JUDGE AC-2.4 the question's newest fact is result=fail: failing, naming its evidence" \
  "failing	record/wave-01-fixture/evidence-fail-piece.md" "$(s57_of "$S57_EV")"
expect_eq "57d2 …rc 1" "1" "$S57_RC"
s57_fact evidence "$S57_C4" pass piece
s57_state "$P57" "$S57_C4"
expect_eq "57d3 …a later pass over the fix clears it" "covered" "$(s57_of "$S57_EV")"
s57_fact evidence "$S57_C4" flag piece
s57_state "$P57" "$S57_C4"
expect_eq "57d4 …and a flag is not a failure" "covered" "$(s57_of "$S57_EV")"

s57_reset; s57_fact evidence "$S57_C4" fail piece; s57_waiver evidence "$S57_C4"
s57_state "$P57" "$S57_C4"
expect_eq "57e §JUDGE a waiver newer than the failing fact covers the question" "covered" "$(s57_of "$S57_EV")"
s57_reset; s57_waiver evidence "$S57_C4"; s57_fact evidence "$S57_C4" fail piece
s57_state "$P57" "$S57_C4"
expect_eq "57e2 …a waiver older than it does not" "failing	record/wave-01-fixture/evidence-fail-piece.md" "$(s57_of "$S57_EV")"
s57_reset; s57_fact evidence "$S57_C2" fail piece; s57_waiver evidence "$S57_C2"
s57_state "$P57" "$S57_C4"
expect_eq "57e3 …a waiver covers its question up to its own head, and code past it is uncovered" \
  "uncovered	${S57_C2}..${S57_C4}" "$(s57_of "$S57_EV")"
s57_reset; s57_fact evidence "$S57_C1" fail piece; s57_waiver evidence "$S57_C1"
s57_instructed T1; s57_landed T1 "$S57_C2"; s57_landed T2 "$S57_C4"
s57_state "$P57" "$S57_C4"
expect_eq "57e3b …and a landing nobody ordered, past an ordered one, is uncovered from the waiver's head" \
  "uncovered	${S57_C1}..${S57_C4}" "$(s57_of "$S57_EV")"
s57_reset; s57_waiver structure "$S57_C4"
s57_state "$P57" "$S57_C4"
expect_eq "57e4 …a waiver alone covers its question at its head" "covered" "$(s57_of "$S57_ST")"
expect_eq "57e5 …and its whole read, which the user waived with the question" "covered" "$(s57_of "$S57_STW")"

s57_reset; s57_floor "$S57_C4"; s57_fact evidence "$S57_C4" pass piece
s57_add "$P57" "$(bash -c '. "$1" && proof_line review "$2" 2026-10-04T12:00:00Z record/wave-01-fixture/old.md' _ "$S57_LIB" "$S57_C4")"
s57_state "$P57" "$S57_C4"
expect_eq "57f §JUDGE a question with no fact and no waiver is absent" "absent" "$(s57_of "$S57_ST")"
expect_eq "57f2 …a review line carrying no question (1.11.0's) answers no question" "absent" "$(s57_of "$S57_AD")"
expect_eq "57f3 …while the question that has a fact is judged" "covered" "$(s57_of "$S57_EV")"
expect_eq "57f4 …and the floor is proof_state's answer: the floor proof names the working head, covered" "covered" "$(s57_of regression)"
s57_reset; s57_fact evidence "$S57_C4" pass piece
s57_state "$P57" "$S57_C4"
expect_eq "57f5 …with no floor proof the floor is absent" "absent" "$(s57_of regression)"
sed '/^rigor: /d' "$P57" > "$TMPROOT/s57-norigor.plan.md"
s57_state "$TMPROOT/s57-norigor.plan.md" "$S57_C4"
expect_eq "57f6 a plan whose rigor cannot be read is judged nothing: rc 2" "2" "$S57_RC"
expect_eq "57f7 …and no line is printed for it" "" "$S57_OUT"

# A proof line has no range start: the verb refuses a whole read starting past the base.
s57_reset; s57_floor "$S57_C4"
for s57q in evidence adversarial structure; do s57_fact "$s57q" "$S57_C4" pass piece; done
s57_state "$P57" "$S57_C4"
expect_eq "57w §WHOLE AC-1.6 a wave with piece facts and no scope=whole fact: every piece covered, each whole read absent" \
  "$(s57_all covered covered covered covered absent absent)" "$S57_OUT"
expect_eq "57w2 …so the run does not hold (rc 1)" "1" "$S57_RC"
s57_fact adversarial "$S57_C4" pass whole
s57_state "$P57" "$S57_C4"
expect_eq "57w3 …a whole read of one code question covers that line alone" "covered absent" \
  "$(s57_of "$S57_ADW") $(s57_of "$S57_STW")"
s57_fact structure "$S57_C4" fail whole
s57_state "$P57" "$S57_C4"
expect_eq "57w4 …a failing whole read is failing, on the whole line" "failing	record/wave-01-fixture/structure-fail-whole.md" "$(s57_of "$S57_STW")"
expect_eq "57w5 …and on the question's piece line, whose newest fact it is" "failing	record/wave-01-fixture/structure-fail-whole.md" "$(s57_of "$S57_ST")"
s57_reset; s57_floor "$S57_C4"
s57_fact adversarial "$S57_C2" pass whole; s57_fact adversarial "$S57_C4" pass piece
s57_state "$P57" "$S57_C4"
expect_eq "57w6 D10 a fix landed after the whole read is covered by a piece read" "covered covered" \
  "$(s57_of "$S57_AD") $(s57_of "$S57_ADW")"
s57_reset; s57_fact structure "$S57_C4" pass whole
s57_state "$P57" "$S57_C4"
expect_eq "57w8 a planted scope=whole line, whatever range its record read, is taken as written: the whole read and the piece chain both covered at its head" \
  "covered covered" "$(s57_of "$S57_STW") $(s57_of "$S57_ST")"
expect_eq "57w7 a task-scale dealing owes no whole read" "" \
  "$(bash -c '. "$1" && facts_owed double task' _ "$S57_LIB" | /usr/bin/grep -F whole)"

# fails-when: waive writes no waiver with its why, or one with none; a question outside the set or words with no --why waive one.
s57_reset; s42_snap "$R57" "$P57"; poke "$R57" waive adversarial
expect_eq "57v0 waive with no why is the usage error (exit 2) and writes no waiver" "2|0" "$RC|$(/usr/bin/grep -c '|ev=waiver|' "$L57")"
poke "$R57" waive adversarial --why 'the fix is one line'
expect_eq "57v §WAIVE waive writes the waiver with its why, the person's (exit 0)" "0" "$RC"
expect_eq "57v2 …as one waiver event in the run's log naming the why, the plan unchanged" \
  "run/v1|ev=waiver|question=adversarial|head=${S57_C4}|by=$GIT_AUTHOR_NAME|why=the fix is one line|use=toolu_typed|same" \
  "$(/usr/bin/grep -F '|ev=waiver|' "$L57" 2>/dev/null | log_untag | sed 's/[0-9]*|at=.*//')|$(cmp -s "$TMPROOT/s42-before" "$P57" && echo same)"
expect_contains "57v4 …and the success line names it" "question=adversarial head=${S57_C4}" "$OUT"
s57_state "$P57" "$S57_C4"
expect_eq "57v5 …which the judge reads: adversarial covered at the working head" "covered" "$(s57_of "$S57_AD")"
s57_add "$P57" "$(bash -c '. "$1" && proof_line review "$2" "$(date -u -v+1M +%Y-%m-%dT%H:%M:%SZ)" "$3" adversarial w-read fail piece' \
  _ "$S57_LIB" "$S57_C4" record/wave-01-fixture/adversarial-fail-piece.md)"
s57_state "$P57" "$S57_C4"
expect_eq "57v7 …so a failing fact registered after it is newer than the waiver" "failing	record/wave-01-fixture/adversarial-fail-piece.md" "$(s57_of "$S57_AD")"
s42_snap "$R57" "$P57"
poke "$R57" waive verdict --why x
s42_unchanged "57v8 a question outside the set" 1 "$P57"
poke "$R57" waive regression --why x
s42_unchanged "57v9 the regression is no question to waive: its whole run runs once" 1 "$P57"
poke "$R57" waive adversarial 'Ship it.'
s42_unchanged "57v11 words passed to waive with no --why (the usage error)" 2 "$P57"
poke "$R57" waive
s42_unchanged "57v12 no question (the usage error)" 2 "$P57"
expect_eq "57v13 no projection copy is left beside the plan" "" \
  "$(find "$R57/.bionic/docs/plans" -name '*.plan.md.*' 2>/dev/null)"

R57T="$(make_repo s57-task)"; ( cd "$R57T" && git commit -q --allow-empty -m init )
S57T_B="$(git -C "$R57T" rev-parse HEAD)"
P57T="$R57T/.bionic/docs/plans/epic-99-fixture/task-01-fixture.plan.md"
# Step 4, one row in flight; with no `base-sha:` the judge exits 2 (section 63).
s57t_task_plan() {
  plan_fixture "$1" task "| T1 | 4 | build | the fix | — | — | — | 30 | REQ-1 | lib/fix.sh | .worktrees/01-task | — | active |" > /dev/null || return 1
  sed -e 's|^working-branch: .*|working-branch: task/01-fixture|' -e "s|^base-sha: .*|base-sha: $2|" "$1" > "$1.tmp" && mv "$1.tmp" "$1"
  seal_fixture "$1"
}
s57t_task_plan "$P57T" "$S57T_B"
expect_eq "57t0a precondition: the fixture is a task-scale plan at step 4 whose base is the init commit" \
  "scale: task|base-sha: $S57T_B|ev=step|n=4" \
  "$(/usr/bin/grep -E '^scale: |^base-sha: ' "$P57T" | tr '\n' '|')$(/usr/bin/grep -o 'ev=step|n=4' "$(plan_fixture_log "$P57T")")"
bound_marker "$R57T" "$SID" "$P57T" >/dev/null 2>&1
( cd "$R57T" && git add -f "$P57T" && git commit -qm plan \
  && git worktree add -q -b task/01-fixture "$R57T/.worktrees/01-task" "$S57T_B" ) >/dev/null 2>&1
S57T_C1="$(s57_commit "$R57T/.worktrees/01-task" lib/fix.sh C1)"
new_roster "$R57T"
s56_row "$(roster_of "$R57T")" w-tcrit bionic:critic evidence,adversarial,structure \
  .bionic/docs/record/task-01-fixture/evidence.md,.bionic/docs/record/task-01-fixture/adversarial.md,.bionic/docs/record/task-01-fixture/structure.md
S57T_REC="$R57T/.bionic/docs/record/task-01-fixture"; mkdir -p "$S57T_REC"
S57T_CHECKS="$(awk '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s); printf "check: %s PASS nothing to report\n", s }' \
  "${BIONIC_HOOKS_DIR}/../payload/context/checks-structure.md")"
for s57q in evidence adversarial structure; do
  { printf 'reviewed: %s..%s\nquestion: %s\nresult: pass\nscope: piece\n' "$S57T_B" "$S57T_C1" "$s57q"
    [ "$s57q" = structure ] && printf '%s\n' "$S57T_CHECKS"; printf '\nwhat the reader found\n'
    [ "$s57q" = evidence ] && printf '\n| AC | verdict | why |\n|---|---|---|\n| AC-1.1 | CONFIRMED | the fixture holds |\n\nverdict: CONFIRMED — the one criterion has a row\n'
    :; } > "$S57T_REC/$s57q.md"
done
s34_gate "$R57T"
expect_eq "57t0b precondition: the task-scale fixture's run at 15 is admitted by the real commit gate" "0" "$GATE_RC"
[ "$GATE_RC" = 0 ] || printf '      the gate said: %s\n' "$GATE_ERR" | head -6
for s57q in evidence adversarial structure; do
  poke "$R57T" proof-add review "record/task-01-fixture/$s57q.md" --question "$s57q" --reader w-tcrit
  expect_eq "57t §TASK a task-scale plan registers a $s57q reading through the verb (exit 0)" "0" "$RC"
done
expect_eq "57t2 …three reading lines, at the task branch's head" "3" \
  "$(s46_proved "$P57T" | /usr/bin/grep -cE "^proved: kind=review head=${S57T_C1} .* reader=w-tcrit result=pass scope=piece$")"
s57_floor "$S57T_C1" "$P57T"
s57_state "$P57T" "$S57T_C1"
expect_eq "57t4 …rc 0" "0" "$S57_RC"
S57T_C2="$(s57_commit "$R57T/.worktrees/01-task" lib/fix.sh C2)"
s57_state "$P57T" "$S57T_C2"
expect_eq "57t5 …and a commit past the readings is uncovered there too" "uncovered	${S57T_C1}..${S57T_C2}" \
  "$(s57_of "$(printf 'review\tadversarial\tbionic:critic\tpiece')")"
POKE_BOUND="$S57_BOUND_WAS"

section "§WAIVE-ORDERED: the landing of a task the person ordered, by an instruction given it as its home or a decision they ruled that it waits on, keeps a question they waived covered"
# Section 57's repository: C2 and C4 change code, C3 the docs root alone. Each case waives evidence at C2 and lands T1 at C4.
s57_ruled() {  # <by> [holds] -> D1 put by the orchestrator, then ruled by <by>
  s57_event "ev=decision|entry=Δ1|d=D1|verb=put|by=orchestrator|title=land the fix${2:+|holds=$2}|options=1"
  s57_event "ev=decision|entry=Δ2|d=D1|verb=ruled|said=D1: 1|by=$1|title=land the fix"
}
s57_waits_d1() { sed '/^| T1 | /s/| the first build | — |/| the first build | approval:D1 |/' "$P57" > "$P57.new" && mv "$P57.new" "$P57" && seal_fixture "$P57" "$L57"; }
wo_base() { s57_reset; s57_fact evidence "$S57_C2" fail piece; s57_waiver evidence "$S57_C2"; }

wo_base; s57_event "ev=instruct|act=given|id=I1|said=land T1 past the waiver"; s57_landed T1 "$S57_C4"
s57_state "$P57" "$S57_C4"
expect_eq "WO-0 an instruction with no home orders nothing: T1's landing past the waiver is uncovered" \
  "uncovered	${S57_C2}..${S57_C4}" "$(s57_of "$S57_EV")"
s57_event "ev=instruct|act=disposed|id=I1|to=mechanism|ref=T1"
s57_state "$P57" "$S57_C4"
expect_eq "WO-1 AC-6.1 once the instruction is given T1 as its home, T1's landing keeps the waived question covered" \
  "covered" "$(s57_of "$S57_EV")"
s57_event "ev=instruct|act=lifted|id=I1"
s57_state "$P57" "$S57_C4"
expect_eq "WO-2 a lifted instruction orders nothing: uncovered again" "uncovered	${S57_C2}..${S57_C4}" "$(s57_of "$S57_EV")"

wo_base; s57_waits_d1; s57_landed T1 "$S57_C4"
expect_eq "WO-3a precondition: T1 waits on approval:D1 in the plan" "1" "$(/usr/bin/grep -c '^| T1 | .*| approval:D1 |' "$P57")"
s57_state "$P57" "$S57_C4"
expect_eq "WO-3b a decision not yet ruled orders nothing: uncovered" "uncovered	${S57_C2}..${S57_C4}" "$(s57_of "$S57_EV")"
s57_ruled "$GIT_AUTHOR_NAME"
s57_state "$P57" "$S57_C4"
expect_eq "WO-3 AC-6.1 a task that waits on a decision the person ruled: its landing keeps the waived question covered" \
  "covered" "$(s57_of "$S57_EV")"
wo_base; s57_waits_d1; s57_landed T1 "$S57_C4"; s57_ruled orchestrator
s57_state "$P57" "$S57_C4"
expect_eq "WO-4 the orchestrator's own ruling is no word of the person's: uncovered" \
  "uncovered	${S57_C2}..${S57_C4}" "$(s57_of "$S57_EV")"
wo_base; s57_landed T1 "$S57_C4"; s57_ruled "$GIT_AUTHOR_NAME" T1
s57_state "$P57" "$S57_C4"
expect_eq "WO-5 a ruled decision whose put holds T1, the plan sealed, orders T1 as the wait does: covered" \
  "covered" "$(s57_of "$S57_EV")"

s57_reset; s57_fact evidence "$S57_C2" pass piece; s57_instructed T1; s57_landed T1 "$S57_C4"
s57_state "$P57" "$S57_C4"
expect_eq "WO-6 an order keeps only a waiver: past a reading, the ordered landing is code that reading never saw" \
  "uncovered	${S57_C2}..${S57_C4}" "$(s57_of "$S57_EV")"
s57_reset; s57_fact evidence "$S57_C1" fail piece; s57_waiver evidence "$S57_C1"; s57_instructed T1; s57_landed T1 "$S57_C2"
s57_state "$P57" "$S57_C3"
expect_eq "WO-7 an ordered landing and a docs commit after it: covered at the docs commit, as 57e3b's unordered landing past it is not" \
  "covered" "$(s57_of "$S57_EV")"
s57_reset

section "Section 58 §READING: a reading is one pass, by the reader dealt it, saying what its record says (wave-27 T41; review pass 10 F1 to F6, F8; REQ-2 AC-2.1, REQ-1 AC-1.4, REQ-4 AC-4.3; D1, D7)"
# The plan's base is C1, so B is an ancestor.
S58_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
R58="$(make_repo s58-reading)"
mkdir -p "$R58/tests"; for s58s in a b c; do printf '#!/bin/bash\n' > "$R58/tests/$s58s.test.sh"; done
( cd "$R58" && git add tests && git commit -qm init ) >/dev/null 2>&1
S58_B="$(git -C "$R58" rev-parse HEAD)"
git -C "$R58" worktree add -q -b wave/01-fixture "$R58/.worktrees/01-fixture" "$S58_B" >/dev/null 2>&1
for s58c in 1 2 3 4; do git -C "$R58/.worktrees/01-fixture" commit -q --allow-empty -m "C$s58c" >/dev/null 2>&1; done
S58_C1="$(git -C "$R58/.worktrees/01-fixture" rev-parse HEAD~3)"; S58_C2="$(git -C "$R58/.worktrees/01-fixture" rev-parse HEAD~2)"
S58_C3="$(git -C "$R58/.worktrees/01-fixture" rev-parse HEAD~1)"; S58_C4="$(git -C "$R58/.worktrees/01-fixture" rev-parse HEAD)"
P58="$(s42_plan "$R58" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${S58_C1:0:8}
  branch: wave/01-fixture")"
s42_builds_landed "$P58"
S58_REC="$R58/.bionic/docs/record/wave-01-fixture"; mkdir -p "$S58_REC"
S58_REL=".bionic/docs/record/wave-01-fixture"
s58_rec() {
  local f="$S58_REC/$1"; shift
  { printf '# reading\n\n'; printf '%s\n' "$@"; printf '\nwhat the reader found\n'; } > "$f"
}
s58_files() { local o="" n; for n in "$@"; do o="${o:+$o,}$S58_REL/$n"; done; printf '%s' "$o"; }
new_roster "$R58"; S58_RS="$(roster_of "$R58")"
s58_row() {
  printf '%s|questions=%s\n' "$(roster_row_fixture session="$SID" name="$1" agent_id="a-$1" subagent_type="$2" \
    status="$3" deliverable="$5" files="$6")" "$4" >> "$S58_RS"
}
roster_row_fixture session="$SID" name=implementor agent_id=a-implementor subagent_type=implementor >> "$S58_RS"
S58_REV_FILES="$(s58_files stack.md rc-pass-flag.md rc-pass-fail.md rc-flag-fail.md rc-flag-flag.md rc-fail-fail.md rc-pass-na.md)"
S58_CRIT_FILES="$(s58_files stack-ok.md stack-one.md w-tail.md w-base.md w-anc.md w-piece-tail.md)"
S58_AUD_FILES="$(s58_files above.md v-pipe.md v-two.md v-scope.md aud-files.md)"
for s58st in intended confirmed; do
  s58_row r-rev bionic:critic "$s58st" structure "$S58_REC/rev.md" "$S58_REV_FILES"
  s58_row r-crit bionic:critic "$s58st" adversarial "$S58_REL/crit.md" "$S58_CRIT_FILES"
  s58_row r-aud bionic:auditor "$s58st" evidence "$S58_REL/aud.md" "$S58_AUD_FILES"
done
s58_row r-int bionic:auditor intended evidence "$S58_REL/int.md" ""
s58_row r.aud bionic:auditor confirmed evidence "$S58_REL/dot.md" ""
s58_row r-tint "$(printf 'bionic:impl\033[31mementor')" confirmed evidence "$S58_REL/tint.md" ""
S58_ALL="$(s56_checks none)"
S58_POKER_REAL="$POKER"; S58_POKER_TREE="$TMPROOT/s56-tree/hooks/session-poker.sh"
expect_regex "58a0 precondition: C1 to C4 are 40-hex commits on the working branch" '^[0-9a-f]{40}$' "$S58_C1"
expect_eq "58a0b precondition: the root commit B is C1's parent, so B is an ancestor of the base" "$S58_B" \
  "$(git -C "$R58/.worktrees/01-fixture" rev-parse "$S58_C1~1")"
expect_eq "58a0c precondition: the confirmed r-aud row carries its files= list, read by key" "$S58_AUD_FILES" \
  "$(/usr/bin/grep -F '|status=confirmed|' "$S58_RS" | /usr/bin/grep -F '|name=r-aud|' | tr '|' '\n' | sed -n 's/^files=//p')"
expect_eq "58a0d precondition: …and its deliverable=" "$S58_REL/aud.md" \
  "$(/usr/bin/grep -F '|status=confirmed|' "$S58_RS" | /usr/bin/grep -F '|name=r-aud|' | tr '|' '\n' | sed -n 's/^deliverable=//p')"
s34_gate "$R58"
expect_eq "58a0e precondition: the fixture's run at 15 is admitted by the real commit gate" "0" "$GATE_RC"
[ "$GATE_RC" = 0 ] || printf '      the gate said: %s\n' "$GATE_ERR" | head -6

s58_rec stack.md "reviewed: ${S58_C1}..${S58_C2}" "question: structure" "result: pass" "scope: piece" "$S58_ALL" "" \
  "reviewed: ${S58_C2}..${S58_C4}" "question: structure" "check: reuse FAIL dup"
s58_rec above.md "result: pass" "scope: piece" "" "reviewed: ${S58_C1}..${S58_C2}" "question: evidence"
s58_rec stack-ok.md "reviewed: ${S58_C1}..${S58_C2}" "question: adversarial" "result: pass" "scope: whole" "" \
  "reviewed: ${S58_C1}..${S58_C3}" "question: adversarial" "result: fail" "scope: piece"
s58_rec stack-one.md "reviewed: ${S58_C1}..${S58_C3}" "question: adversarial" "result: fail" "scope: piece"
s56_reading "$S58_REC/stack.md" structure "$S56_CK"
expect_eq "58a F1 a newest range with no result: is not given the result of the range before it: refused (exit 1)" 1 "$RC"
expect_contains "58a2 …naming the line it lacks" "no result: line" "$OUT"
s56_reading "$S58_REC/above.md" evidence
expect_eq "58a3 F1 a result: and scope: above the first reviewed: line are outside the pass: refused (exit 1)" 1 "$RC"
expect_contains "58a4 …naming the line" "no result: line" "$OUT"
s56_reading "$S58_REC/stack-ok.md" adversarial
expect_eq "58a5 a range that does not start where the record's last range ended is refused (exit 1)" 1 "$RC"
expect_contains "58a5b …naming where the last one ended" "ended at ${S58_C2}" "$OUT"
s42_snap "$R58" "$P58"
poke "$R58" proof-add review record/wave-01-fixture/stack-one.md --question adversarial --reader r-crit
expect_eq "58a5c control: that top pass alone, one pass, registers (exit 0)" "0" "$RC"
expect_contains "58a6 …with its head, result and scope" \
  "proved: kind=review head=${S58_C3} " "$(s46_proved "$P58" | tail -1)"
expect_contains "58a7 …result=fail scope=piece" "reader=r-crit result=fail scope=piece" "$(s46_proved "$P58" | tail -1)"
cp "$S58_REC/stack-one.md" "$S58_REC/stack-one.was"
{ sed -n '1,/^reviewed:/p' "$S58_REC/stack-one.was" | sed "s/${S58_C1}..${S58_C3}/${S58_C1}..${S58_C2}/"; sed '1,/^reviewed:/d' "$S58_REC/stack-one.was"
  printf '\n%s\n' "reviewed: ${S58_C2}..${S58_C4}" "question: adversarial" "result: pass" "scope: piece"; } > "$S58_REC/stack-one.md"
s42_snap "$R58" "$P58"
poke "$R58" proof-add review record/wave-01-fixture/stack-one.md --question adversarial --reader r-crit
s42_unchanged "58a8 a record registered at C3 whose newest range starts at C2, though its own ranges chain" 1 "$P58"
expect_contains "58a8b …naming the head it was registered at" "registered at ${S58_C3:0:12}" "$OUT"
{ cat "$S58_REC/stack-one.was"; printf '\n%s\n' "reviewed: ${S58_C3}..${S58_C4}" "question: adversarial" "result: pass" "scope: piece"; } > "$S58_REC/stack-one.md"
poke "$R58" proof-add review record/wave-01-fixture/stack-one.md --question adversarial --reader r-crit
expect_eq "58a9 AC-17.1 the same record with the next range appended, from where it was registered, registers again at that range's end (exit 0)" \
  "0|yes" "$RC|$(case "$(s46_proved "$P58" | tail -1)" in (*"head=${S58_C4} at="*" evidence=record/wave-01-fixture/stack-one.md "*"result=pass scope=piece"*) echo yes ;; esac)"

s58_rec v-pipe.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass|whole"
s58_rec v-two.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass flag" "scope: piece"
s58_rec v-scope.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass" "scope: piece whole"
s56_reading "$S58_REC/v-pipe.md" evidence
expect_eq "58b F2 result: pass|whole with no scope: line is refused (exit 1)" "1|1" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c "result: 'pass|whole'")"
s56_reading "$S58_REC/v-two.md" evidence
expect_eq "58b3 F2 result: pass flag, two of the set's words, is refused (exit 1)" "1|1" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c "result: 'pass flag'")"
s56_reading "$S58_REC/v-scope.md" evidence
expect_eq "58b5 F2 scope: piece whole is refused (exit 1)" "1|1" "$RC|$(printf '%s' "$OUT" | /usr/bin/grep -c "scope: 'piece whole'")"
s58_rec v-ok.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass" "scope: whole"
s56_reading "$S58_REC/v-ok.md" evidence
expect_eq "58b6 control: result: pass and scope: whole, one word each, read (exit 0)" "0|pass whole ${S58_C1}" "$RC|$OUT"

s58_rec aud.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass" "scope: piece"
poke "$R58" proof-add review record/wave-01-fixture/aud.md --question evidence --reader 'r\055aud'
s42_unchanged "58c F3 an escaped name that awk would decode to r-aud" 1 "$P58"
expect_contains "58c2 …naming the characters a reader name may carry" "A-Z, a-z, 0-9, _ and -" "$OUT"
s58_rec dot.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass" "scope: piece"
poke "$R58" proof-add review record/wave-01-fixture/dot.md --question evidence --reader 'r.aud'
s42_unchanged "58c3 a name with a character outside the set, though a reader row carries it and names the record" 1 "$P58"
expect_contains "58c4 …naming the characters" "A-Z, a-z, 0-9, _ and -" "$OUT"
poke "$R58" proof-add review record/wave-01-fixture/aud.md --question evidence --reader r-aud
expect_eq "58c5 control: the row's own name registers its deliverable (exit 0)" "0" "$RC"
expect_contains "58c6 …and reader= is the row's name" "question=evidence reader=r-aud result=pass scope=piece" \
  "$(s46_proved "$P58" | tail -1)"

s58_rec stranger.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass" "scope: piece"
s58_rec aud-files.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: flag" "scope: piece"
s58_rec int.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass" "scope: piece"
s58_rec tint.md "reviewed: ${S58_C1}..${S58_C2}" "question: evidence" "result: pass" "scope: piece"
s42_snap "$R58" "$P58"
poke "$R58" proof-add review record/wave-01-fixture/stranger.md --question evidence --reader r-aud
s42_unchanged "58d F4 a record that is neither the reader's deliverable nor one of its files" 1 "$P58"
expect_contains "58d2 …naming the record" "record/wave-01-fixture/stranger.md" "$OUT"
expect_contains "58d3 …and the rule" "deliverable" "$OUT"
poke "$R58" proof-add review record/wave-01-fixture/int.md --question evidence --reader r-int
s42_unchanged "58d4 F4 a reader whose only row is still intended, its deliverable named" 1 "$P58"
expect_contains "58d5 …naming the status" "intended" "$OUT"
poke "$R58" proof-add review record/wave-01-fixture/aud-files.md --question evidence --reader r-aud
expect_eq "58d6 control: a record among the row's files= registers (exit 0)" "0" "$RC"
expect_contains "58d7 …as that reader's reading" "evidence=record/wave-01-fixture/aud-files.md question=evidence reader=r-aud result=flag" \
  "$(s46_proved "$P58" | tail -1)"

s42_snap "$R58" "$P58"
poke "$R58" proof-add review record/wave-01-fixture/tint.md --question evidence --reader r-tint
s42_unchanged "58e F8 a reader name a writer row carries, its subagent_type holding an escape" 1 "$P58"
expect_absent "58e3 …and the escape character never reaches the terminal" "$(printf '\033')" "$OUT"

s58_rec w-tail.md "reviewed: ${S58_C3}..${S58_C4}" "question: adversarial" "result: pass" "scope: whole"
s58_rec w-piece-tail.md "reviewed: ${S58_C3}..${S58_C4}" "question: adversarial" "result: pass" "scope: piece"
s58_rec w-base.md "reviewed: ${S58_C1:0:10}..${S58_C4}" "question: adversarial" "result: pass" "scope: whole"
s58_rec w-anc.md "reviewed: ${S58_B}..${S58_C4}" "question: adversarial" "result: flag" "scope: whole"
s42_snap "$R58" "$P58"
poke "$R58" proof-add review record/wave-01-fixture/w-tail.md --question adversarial --reader r-crit
s42_unchanged "58f F5 scope: whole over a tail range C3..C4" 1 "$P58"
expect_contains "58f2 …naming the plan's base" "base ${S58_C1:0:12}" "$OUT"
poke "$R58" proof-add review record/wave-01-fixture/w-piece-tail.md --question adversarial --reader r-crit
expect_eq "58f3 control: the same tail as scope: piece registers (exit 0)" "0" "$RC"
poke "$R58" proof-add review record/wave-01-fixture/w-base.md --question adversarial --reader r-crit
expect_eq "58f4 control: scope: whole from the base registers (exit 0)" "0" "$RC"
expect_contains "58f5 …as a whole reading" "evidence=record/wave-01-fixture/w-base.md question=adversarial reader=r-crit result=pass scope=whole" \
  "$(s46_proved "$P58" | tail -1)"
poke "$R58" proof-add review record/wave-01-fixture/w-anc.md --question adversarial --reader r-crit
expect_eq "58f6 control: scope: whole from an ancestor of the base registers (exit 0)" "0" "$RC"

s58_rec rc-pass-flag.md "reviewed: ${S58_C1}..${S58_C4}" "question: structure" "result: pass" "scope: piece" \
  "$(s56_checks reuse 'check: reuse FLAG a second copy')"
s58_rec rc-pass-fail.md "reviewed: ${S58_C1}..${S58_C4}" "question: structure" "result: pass" "scope: piece" \
  "$(s56_checks one-site 'check: one-site FAIL two sites')"
s58_rec rc-flag-fail.md "reviewed: ${S58_C1}..${S58_C4}" "question: structure" "result: flag" "scope: piece" \
  "$(s56_checks one-site 'check: one-site FAIL two sites')"
s58_rec rc-flag-flag.md "reviewed: ${S58_C1}..${S58_C4}" "question: structure" "result: flag" "scope: piece" \
  "$(s56_checks reuse 'check: reuse FLAG a second copy')"
s58_rec rc-fail-fail.md "reviewed: ${S58_C1}..${S58_C4}" "question: structure" "result: fail" "scope: piece" \
  "$(s56_checks one-site 'check: one-site FAIL two sites')"
s58_rec rc-pass-na.md "reviewed: ${S58_C1}..${S58_C4}" "question: structure" "result: pass" "scope: piece" \
  "$(s56_checks substitution 'check: substitution n/a no subtypes')"
s56_reading "$S58_REC/rc-pass-flag.md" structure "$S56_CK"
expect_eq "58g F6 result: pass beside a FLAG check is refused (exit 1)" 1 "$RC"
expect_contains "58g2 …naming the check" "check: reuse FLAG" "$OUT"
s56_reading "$S58_REC/rc-pass-fail.md" structure "$S56_CK"
expect_eq "58g3 F6 result: pass beside a FAIL check is refused (exit 1)" 1 "$RC"
expect_contains "58g4 …naming the check" "check: one-site FAIL" "$OUT"
s56_reading "$S58_REC/rc-flag-fail.md" structure "$S56_CK"
expect_eq "58g5 F6 result: flag beside a FAIL check is refused (exit 1)" 1 "$RC"
expect_contains "58g6 …naming the check" "check: one-site FAIL" "$OUT"
s56_reading "$S58_REC/rc-flag-flag.md" structure "$S56_CK"
expect_eq "58g7 control: result: flag beside a FLAG check reads as a flag (exit 0)" "0|flag piece ${S58_C1}" "$RC|$OUT"
s56_reading "$S58_REC/rc-fail-fail.md" structure "$S56_CK"
expect_eq "58g8 control: result: fail beside a FAIL check reads as a fail (exit 0)" "0|fail piece ${S58_C1}" "$RC|$OUT"
POKER="$S58_POKER_TREE"
poke "$R58" proof-add review record/wave-01-fixture/rc-pass-na.md --question structure --reader r-rev
expect_eq "58g9 control: result: pass beside PASS and n/a registers (exit 0)" "0" "$RC"
expect_contains "58g10 …from the absolute deliverable's reader, as a pass" \
  "evidence=record/wave-01-fixture/rc-pass-na.md question=structure reader=r-rev result=pass scope=piece" \
  "$(s46_proved "$P58" | tail -1)"
POKER="$S58_POKER_REAL"

printf 'Gating: 3 passed, 0 failed\n' | regression_fixture --pre 'floor log' "$P58" "$S58_REC/floor.txt" "$S58_C4" 0 0
printf '# review\n\nreviewed: %s..%s\n' "$S58_C1" "$S58_C4" > "$S58_REC/plain.md"
s42_snap "$R58" "$P58"
poke "$R58" proof-add regression record/wave-01-fixture/floor.txt
expect_eq "58h control: a floor proof registers (exit 0)" "0" "$RC"
expect_regex "58h2 …in its four-field shape" \
  "^proved: kind=regression head=${S58_C4} at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z evidence=record/wave-01-fixture/floor\\.txt run=[^ ]+ head=${S58_C4} rc=0$" \
  "$(s46_proved "$P58" | tail -1)"
poke "$R58" proof-add task record/wave-01-fixture/floor.txt
expect_eq "58h3 control: a task proof registers (exit 0)" "0" "$RC"
expect_regex "58h4 …in its four-field shape" \
  "^proved: kind=task head=${S58_C4} at=[^ ]+ evidence=record/wave-01-fixture/floor.txt$" "$(s46_proved "$P58" | tail -1)"
poke "$R58" proof-add review record/wave-01-fixture/plain.md
expect_eq "58h5 control: a review proof with no flags registers (exit 0)" "0" "$RC"
expect_regex "58h6 …in 1.11.0's four-field shape, its record in no reader's row" \
  "^proved: kind=review head=${S58_C4} at=[^ ]+ evidence=record/wave-01-fixture/plain.md$" "$(s46_proved "$P58" | tail -1)"
expect_eq "58i the floor, the task and the plain review leave the plan byte for byte as it was, and no copy beside it" "$(cksum < "$TMPROOT/s42-before")|" \
  "$(cksum < "$P58")|$(find "$R58/.bionic/docs/plans" -name '*.plan.md.*' 2>/dev/null)"
POKE_BOUND="$S58_BOUND_WAS"

section "Section 59 §RANGE-Q: the tick offers each read row its own range, and a reading returns the row carrying its question (wave-27 T10; REQ-1 AC-1.5, REQ-2 AC-2.3; D4)"
# T3 reads evidence, T4 adversarial+structure; adversarial read at A, structure and evidence at B; branch at C.
S59_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
R59="$(make_repo s59-range-q)"; new_roster "$R59"; ( cd "$R59" && git commit -q --allow-empty -m init )
S59_RS="$(roster_of "$R59")"
s59_row() {
  printf '%s|questions=%s\n' "$(roster_row_fixture session="$SID" name="$1" agent_id="a-$1" subagent_type="$2" \
    status="$3" deliverable="$5" files="$6")" "$4" >> "$S59_RS"
}
for s59st in intended confirmed; do
  s59_row w-aud bionic:auditor "$s59st" evidence "$S59_REL/ev.md" ""
  s59_row w-crit bionic:critic "$s59st" adversarial,structure "$S59_REL/adv.md" "$S59_REL/adv-2.md,$S59_REL/str-2.md"
  s59_row w-rev bionic:critic "$s59st" structure "$S59_REL/str-rev.md" ""
done
# facts_state judges only a plan whose base-sha: is a commit.
P59="$(s34_page "$R59" 4 "  worktree: .worktrees/01-fixture
  base-sha: $(git -C "$R59" rev-parse --short=8 HEAD)
  branch: wave/01-fixture")"; bound_marker "$R59" "$SID" "$P59" >/dev/null 2>&1
# A commit touching nothing is prose and owes no reading.
( cd "$R59" && git worktree add -q -b wave/01-fixture "$R59/.worktrees/01-fixture" \
  && for c in A B C; do printf '%s\n' "$c" >> "$R59/.worktrees/01-fixture/a.sh" \
       && git -C "$R59/.worktrees/01-fixture" add a.sh && git -C "$R59/.worktrees/01-fixture" commit -q -m "landing $c"; done ) >/dev/null 2>&1
S59_A="$(git -C "$R59/.worktrees/01-fixture" rev-parse HEAD~2 2>/dev/null)"
S59_B="$(git -C "$R59/.worktrees/01-fixture" rev-parse HEAD~1 2>/dev/null)"
S59_C="$(git -C "$R59/.worktrees/01-fixture" rev-parse HEAD 2>/dev/null)"
s59_read() {
  printf 'proved: kind=review head=%s at=2026-10-04T10:%s:00Z evidence=record/wave-01-fixture/%s.md question=%s reader=%s result=pass scope=piece' \
    "$2" "$3" "$1" "$1" "$4"
}
printf '%s\n' "| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | a.sh | — | — | landed |  |" \
  "| T3 | 6 | review | the evidence read | auditor | — | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/ev.md | — | — | pending | approval:plan, live:head:evidence |" \
  "| T4 | 6 | review | the two questions read | — | — | 30 | REQ-1 | .bionic/docs/record/wave-01-fixture/adv.md | — | — | pending | approval:plan, live:head:adversarial+structure |" \
  "| T5 | 5 | verify | the floor | test-runner | — | 30 | REQ-1 | — | — | — | pending |  |" | sp_q_rows > "$R59.rows"
awk -v rf="$R59.rows" '/^\| id \| step \|/ { intab = 1
    print "| id | step | kind | task | agent | deps | size | serves | Files | worktree | base | status | reads |"
    print "|---|---|---|---|---|---|---|---|---|---|---|---|---|"; while ((getline l < rf) > 0) print l; next }
  intab && /^\|/ { next }
  { intab = 0; print }' "$P59" > "$P59.tmp" && mv "$P59.tmp" "$P59"
sp_at15 "$P59"; for l in "$(s59_read adversarial "$S59_A" 01 w-crit)" "$(s59_read structure "$S59_B" 02 w-crit)" "$(s59_read evidence "$S59_B" 03 w-aud)"; do sp_fact "$P59" "$l"; done
( cd "$R59" && git add -f "$P59" && git commit -qm "two read rows" ) >/dev/null 2>&1
expect_eq "59a0 precondition: three readings planted, each with its question" "adversarial structure evidence" \
  "$(/usr/bin/grep -E '\|ev=proof\|kind=review\|' "$(plan_fixture_log "$P59")" | sed 's/.*|question=\([a-z]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//')"
expect_true "59a0b precondition: A, B and C are three commits" test -n "$S59_A" -a "$S59_A" != "$S59_B" -a "$S59_B" != "$S59_C"
s34_gate "$R59"
expect_eq "59a0c precondition: the two-read-row run at 15 is admitted by the real commit gate" "0" "$GATE_RC"
[ "$GATE_RC" = 0 ] || printf '      the gate said: %s\n' "$GATE_ERR" | head -6

rm -f "$R59/.bionic/tmp/tick-digest-$SID.state"
poke_pressure "$R59" 8192 1.0 tick
expect_nonempty "59a the tick prints a FILL line (the extractor reads real output)" "$(s47_lines FILL)"
expect_eq "59a2 AC-1.5 both read rows are offered at once" "yes yes" \
  "$(s48_fill_has T3) $(s48_fill_has T4)"

s59_live() { bash -c '. "$1/units.sh" && units_rows "$2"' _ "$BIONIC_HOOKS_DIR/../payload/scripts/lib" "$P59" | awk -F'\t' -v r="$1" '$1 == r { print $10 "|" $5 }'; }
S59_LOG="$(run_log "$P59")"
bash -c '. "$1/log.sh" && RUN_LOG="$2" log_append dispatch row=T3 name=w-aud brief=b sum=s && RUN_LOG="$2" log_append dispatch row=T4 name=w-crit brief=b sum=s' _ "$BIONIC_HOOKS_DIR/../payload/scripts/lib" "$S59_LOG"
expect_eq "59c0 precondition: T3's launch is in the log alone: the run's state active under w-aud" "active|w-aud" "$(s59_live T3)"
expect_eq "59c0b precondition: T4 is launched by the log too" "active|w-crit" "$(s59_live T4)"
printf '# reading\n\nreviewed: %s..%s\nquestion: adversarial\nresult: pass\nscope: piece\n\nthe second pass\n' "$S59_A" "$S59_C" \
  > "$R59/.bionic/docs/record/wave-01-fixture/adv-2.md"
s42_snap "$R59" "$P59"
poke "$R59" proof-add review record/wave-01-fixture/adv-2.md --question adversarial --reader w-crit
expect_eq "59c the adversarial reading registers (exit 0)" "0" "$RC"
expect_contains "59c2 …with its question" "evidence=record/wave-01-fixture/adv-2.md question=adversarial reader=w-crit" \
  "$(s46_proved "$P59" | tail -1)"
expect_eq "59c3 §RANGE-Q F3 the adversarial reading leaves T4, the row carrying it, active under w-crit while structure is unread at C" \
  "active|w-crit" "$(s59_live T4)"
expect_eq "59c4 …and leaves the evidence row T3 active under its reader" "active|w-aud" "$(s59_live T3)"
expect_absent "59c5b …and gives no Files advice for it" "its Files name another record" "$OUT"
printf '# reading\n\nreviewed: %s..%s\nquestion: structure\nresult: pass\nscope: piece\n%s\n\nanother reader\n' "$S59_B" "$S59_C" "$S56_ALL" \
  > "$R59/.bionic/docs/record/wave-01-fixture/str-rev.md"
poke "$R59" proof-add review record/wave-01-fixture/str-rev.md --question structure --reader w-rev
expect_eq "59c5c F3 w-rev's structure reading at C registers (exit 0)" "0" "$RC"
expect_eq "59c5d F3 …and never moves T4, which carries structure: still active under w-crit" \
  "active|w-crit" "$(s59_live T4)"
printf '# reading\n\nreviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n%s\n\nthe structure pass\n' "$S59_B" "$S59_C" \
  "$(s56_checks one-site 'check: one-site FAIL two sites')" > "$R59/.bionic/docs/record/wave-01-fixture/str-2.md"
# fails-when: a returning reading writes the plan, or its proof is not in the log once.
S59_SUM="$(cksum < "$P59")"; poke "$R59" proof-add review record/wave-01-fixture/str-2.md --question structure --reader w-crit
expect_eq "59c6 F3 w-crit's failing structure reading at C registers (exit 0), its proof in the run's log once, the plan byte for byte as it was" "0|1|$S59_SUM" \
  "$RC|$(/usr/bin/grep -c '^run/v1|ev=proof|kind=review|.*|evidence=record/wave-01-fixture/str-2.md|' "$S59_LOG")|$(cksum < "$P59")"
S59_READER="$BIONIC_HOOKS_DIR/../payload/scripts/reader.sh"
expect_eq "59c7 F3 …and with both its questions read at C, T4 reads pending by the reader" "state=pending" "$(bash "$S59_READER" "$P59" status T4 | head -1)"
expect_contains "59c8 …naming the row it returned" "T4 back to pending" "$OUT"
printf '# reading\n\nreviewed: %s..%s\nquestion: evidence\nresult: pass\nscope: piece\n\nthe evidence pass\n' "$S59_B" "$S59_C" \
  > "$R59/.bionic/docs/record/wave-01-fixture/ev.md"
S59_SUM="$(cksum < "$P59")"; poke "$R59" proof-add review record/wave-01-fixture/ev.md --question evidence --reader w-aud
expect_eq "59d the evidence reading of the live T3 registers (exit 0), the plan byte for byte as it was" "0|$S59_SUM" "$RC|$(cksum < "$P59")"
expect_eq "59d2 …and returns T3: pending in the run, its launch taken back in the log, once" "pending|1" \
  "$(s59_live T3 | cut -d'|' -f1)|$(/usr/bin/grep -c '^run/v1|ev=cancel|of=dispatch|row=T3|name=w-aud|' "$S59_LOG")"

rm -f "$R59/.bionic/tmp/tick-digest-$SID.state"
poke_pressure "$R59" 8192 1.0 tick
# The critic read both questions at C, so it is idle.
expect_absent "59e3 …and neither idle row has a RANGE line" "poker: RANGE T" "$OUT"
( printf 'D\n' >> "$R59/.worktrees/01-fixture/a.sh" && git -C "$R59/.worktrees/01-fixture" commit -qam "landing D" ) >/dev/null 2>&1
rm -f "$R59/.bionic/tmp/tick-digest-$SID.state"
poke_pressure "$R59" 8192 1.0 tick
expect_eq "59e4 …and past a landing D the tick offers T3 again" "yes" "$(s48_fill_has T3)"

S59W_T1="| T1 | 4 | build | the first build | implementor | — | 30 | REQ-1 | a.sh | — | — | landed |  |"
S59W_BARE="| T3 | 6 | review | the bare pass, reads empty | critic | — | 30 | REQ-1 | $S59_REL/review.md | — | — | pending |  |"
s59w_bare() { printf 'proved: kind=review head=%s at=2026-10-04T09:00:00Z evidence=record/wave-01-fixture/review.md' "$1"; }
s59_world s59-f1 "$(s59_read adversarial @A 01 w-crit)
$(s59w_bare @C)" "$S59W_T1" "$S59W_BARE" "$(s59w_q T4 adversarial)" "$S59W_T5"
s34_gate "$R59W"
expect_eq "59f0 precondition: the bare-above-read run at 15 is admitted by the real commit gate" "0" "$GATE_RC"
[ "$GATE_RC" = 0 ] || printf '      the gate said: %s\n' "$GATE_ERR" | head -6
poke_pressure "$R59W" 8192 1.0 tick
expect_nonempty "59f F1 the tick prints a FILL line (the extractor reads real output)" "$(s47_lines FILL)"
expect_absent "59f4 F1 …and no WAIT line says T3 goes first" "review T3 goes first" "$(s47_lines WAIT)"
s59_world s59-f1-bare "$(s59w_bare @A)
$(s59w_bare @C)" "$S59W_T1" "$S59W_BARE" \
  "| T4 | 6 | review | a second bare pass | critic | — | 30 | REQ-1 | $S59_REL/r4.md | — | — | pending |  |" "$S59W_T5"
poke_pressure "$R59W" 8192 1.0 tick
s59_world s59-f2 "$(s59_read structure @B 01 w-crit)
$(s59_read adversarial @A 02 w-crit)" "$S59W_T1" "$(s59w_q T3 adversarial+structure)" "$S59W_T5"
poke_pressure "$R59W" 8192 1.0 tick
s59_world s59-share "$(s59_read adversarial @A 01 w-crit)" "$S59W_T1" "$(s59w_q T3 adversarial)" "$(s59w_q T4 adversarial)" "$S59W_T5"
poke_pressure "$R59W" 8192 1.0 tick
expect_eq "59g AC-1.5 two read rows sharing a question are not ready together: T3 offered, T4 not" "yes no" "$(s48_fill_has T3) $(s48_fill_has T4)"
expect_contains "59g2 …T4 waits, naming the row that goes first" "poker: WAIT T4 — live:head:adversarial: review T3 goes first" "$(s47_lines WAIT)"
POKE_BOUND="$S59_BOUND_WAS"

section "§LOG-REVIEW: waive, the release approval and finding-move read a run's review proofs through the reader, so one its log alone holds is read"
# fails-when: a reader under hooks/poker reads the plan's proved: lines. The log's lines are by hand.
LR_BOUND_WAS="$POKE_BOUND"; POKE_BOUND=180
RLR="$(make_repo s-log-review)"; ( cd "$RLR" && git commit -q --allow-empty -m init )
PLR="$(s42_plan "$RLR" 6)"; git -C "$RLR" branch -q wave/01-fixture
LR_H="$(git -C "$RLR" rev-parse wave/01-fixture)"; LR_REC="record/wave-01-fixture/adv-log.md"
LR_DIR="$RLR/.bionic/docs/record/wave-01-fixture"
printf 'question: adversarial\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 1\nfinding: 1 S2 on lib/a.sh:1 data lost\nshown: 1 bash lib/a.sh\nsentence: 1 your data is lost\n' "$LR_H" "$LR_H" > "$LR_DIR/adv-log.md"
# lr_review <record> <head> <plan> <log> -> the record's adversarial proof appended to <log>
lr_review() {
  printf 'run/v1|ev=step|n=6|at=2026-10-04T11:00:00Z\nrun/v1|ev=proof|evidence=%s|head=%s|kind=review|question=adversarial|reader=w-crit|result=fail|scope=piece|at=2026-10-04T12:00:00Z\n' \
    "$1" "$2" >> "$4"; seal_fixture "$3" "$4"
}
lr_review "$LR_REC" "$LR_H" "$PLR" "$(run_log "$PLR")"
lr_reg() {
  bash -c '. "$1/roots.sh"; . "$1/owed.sh"; OWED_ROOT="$2" OWED_PLAN="$3" OWED_SID="$4"; export OWED_ROOT OWED_PLAN OWED_SID
    shift 4; "$@"' _ "${S46_LIB%/*}" "$RLR" "$PLR" "$SID" "$@"
}
lr_owed() { lr_reg owed_list 2>/dev/null | cut -f1; }
expect_eq "LR-0 precondition: the plan holds no proved: line, and the reader holds the log's review proof" "0|1" \
  "$(/usr/bin/grep -c '^proved:' "$PLR")|$(bash "${S46_LIB%/lib/*}/reader.sh" "$PLR" reviews | /usr/bin/grep -c "|evidence=$LR_REC|")"
poke "$RLR" release-approval --preview
expect_contains "LR-1 the release approval lists the finding of the review the log alone holds" "your data is lost" "$OUT"
poke "$RLR" finding-move "$LR_REC#9" fixed T1
expect_contains "LR-3 finding-move takes the record as registered, and refuses only the finding it lacks" "holds no finding 9" "$OUT"
lr_reg owed_open finding:record:wave-01-fixture:adv-log.md:1 'fixture: the finding' 'poker: fixture item' >/dev/null 2>&1
expect_contains "LR-4a precondition: the finding's item is open before the waiver" \
  "finding:record:wave-01-fixture:adv-log.md:1" "$(lr_owed)"
poke "$RLR" waive adversarial --why 'the log holds it'
expect_eq "LR-4 waive writes the waiver (exit 0)" "0" "$RC"
expect_absent "LR-4b …and closes the finding's item of the review the log alone holds (LR-4a read the same register)" \
  "finding:record:wave-01-fixture:adv-log.md:1" "$(lr_owed)"
POKE_BOUND="$LR_BOUND_WAS"

section "§WHO: a decision is ruled on the person's option given on the command, an option its ask does not state refused, and the orchestrator's own ruling has its own form"
# fails-when: the person's option is refused or ruled as another's; an option its ask states not is ruled; --own writes no ruling.
RWHO="$(make_repo who)"; PWHO="$(s34_plan "$RWHO" 4)"
who_act() { local m="${1%%:*}" s="${1#*:}"
  BIONIC_NOW_EPOCH=$((1795168800 + 10#$m * 60 + 10#$s)) LOG_AT="2026-11-20T10:$1Z" poke "$RWHO" decisions "${@:2}"; }
for d in D1 D2 D3; do who_act 00:00 put "$d" "the decision $d" "${PUT_PARTS[@]}" --option 'the third way' --answer 'a week' --answer 'none'; done
who_act 01:00 rule D1 --option 1; who_act 01:00 rule D2 --option 3; who_act 01:00 rule D3 --option 1
who_act 22:00 put D6 'the sixth' "${PUT_PARTS[@]}"; who_act 22:01 rule D6 --option 3; WHO_D6="$RC|$(printf '%s\n' "$OUT" | grep -c "D6's ask states no option 3")"
who_act 23:00 put D7 'the seventh' "${PUT_PARTS[@]}"; who_act 23:01 rule D7 --own 'the stop rule names it' --cause 'the stop rule' --belongs 'the stop' --adds 0
poke "$RWHO" decisions; WHO_BY="$(printf '%s\n' "$OUT" | awk -F' · ' '/^D[0-9]+ · "/ { w = $3; sub(/ [0-9-]+$/, "", w); printf "%s=%s ", $1, w }')"
expect_eq "WHO-1 AC-27.2 each decision is ruled on the option the person gave on the command, as the person's" \
  "D1=$GIT_AUTHOR_NAME D2=$GIT_AUTHOR_NAME D3=$GIT_AUTHOR_NAME " "$(printf '%s' "$WHO_BY" | sed 's/ D[4-9]=.*/ /')"
expect_eq "WHO-3 AC-5.2 an option its ask does not state is refused (exit 1), naming it" "1|1" "$WHO_D6"
expect_contains "WHO-4 the orchestrator's own ruling is written as its own (WHO-1 read the same register)" "D7=orchestrator " "$WHO_BY"
expect_absent "WHO-3b …and the refused option writes no ruling of D6 (WHO-4 read the orchestrator's through the same extractor)" "D6=" "$WHO_BY"
# fails-when: approve of a decision takes no option, writes the approval alone, or leaves its ask open.
sed '/^| T5 | /s/| T1, T2 |/| T1, T2, approval:D8 |/' "$PWHO" > "$PWHO.new" && mv "$PWHO.new" "$PWHO"
who_appr() { /usr/bin/grep -c '|ev=approval|key=D8|' "$(run_log "$PWHO")"; }
who_act 30:00 put D8 'the eighth' "${PUT_PARTS[@]}"
LOG_AT=2026-11-20T10:30:30Z poke "$RWHO" approve D8
WHO_D8="$RC|$(printf '%s\n' "$OUT" | grep -c 'approve D8 --option <k>')|$(who_appr)"
poke "$RWHO" decisions; WHO_D8="$WHO_D8|$(printf '%s\n' "$OUT" | grep -c '^D8 · "')"
expect_eq "WHO-5 D55 approve D8 with no option is refused (exit 1), naming --option: no approval and no ruling, one act" "1|1|0|0" "$WHO_D8"
LOG_AT=2026-11-20T10:31:30Z poke "$RWHO" approve D8 --option 1; WHO_D8="$RC|$(who_appr)"
poke "$RWHO" decisions; WHO_D8="$WHO_D8|$(printf '%s\n' "$OUT" | awk -F' · ' '$1 == "D8" { w = $3; sub(/ [0-9-]+$/, "", w); print w }')"
expect_eq "WHO-6 …with --option 1 both are written: the approval and the ruling under the person's name (exit 0)" "0|1|$GIT_AUTHOR_NAME" "$WHO_D8"
expect_eq "WHO-6b …the approval holds the option, and the decision's ask is closed" "1|1" \
  "$(/usr/bin/grep -c "|ev=approval|key=D8|.*|said=1|" "$(run_log "$PWHO")")|$(/usr/bin/grep -c "|ev=ask|key=decide:D8|reply=" "$(run_log "$PWHO")")"
# fails-when: an option grants another option's or decision's approval.
sed '/^| T5 | /s/approval:D8 |/approval:D8, approval:room-a, approval:room-b, approval:room-c, approval:room-d |/' "$PWHO" > "$PWHO.new" && mv "$PWHO.new" "$PWHO"
who_grant() { /usr/bin/grep -c "|ev=approval|key=$1|.*|via=$2|" "$(run_log "$PWHO")"; }
for g in D10:3=room-a D11:1=room-b D12:1=room-c D13:2=room-d; do
  who_act 40:00 put "${g%%:*}" "the room ${g%%:*}" --holds none --grants "${g#*:}:the room" "${PUT_PARTS[@]}" --option 'the third way' --answer 'a week' --answer 'none'; done
who_act 41:30 rule D10 --option 3; who_act 41:30 rule D11 --option 2; who_act 41:30 rule D12 --option 1
expect_eq "GRANT-1 each decision's option grants its option's approval: D10 its 3, D12 its 1, D11's 2 nothing" \
  "1|0|1" "$(who_grant room-a D10)|$(who_grant room-b D11)|$(who_grant room-c D12)"
who_act 42:30 rule D13 --option 2
expect_eq "GRANT-2 …and D13's, its 2" "0|1" "$RC|$(who_grant room-d D13)"
# The person signs an act only on a flag or a why of theirs (tests/lib/identity.sh). All but the last act run under
# CLAUDECODE=1.
# fails-when: finding-move stated, or a move to a row, signs the git name; a defer is signed without its why; a hand
# landing under Claude Code signs the git name without --starter person, or takes words passed to it.
RWF="$(make_repo who-findings)"; ( cd "$RWF" && git commit -q --allow-empty -m init )
PWF="$(s42_plan "$RWF" 6)"; git -C "$RWF" branch -q wave/01-fixture
WF_H="$(git -C "$RWF" rev-parse wave/01-fixture)"; WF_REC="record/wave-01-fixture/adv-who.md"; WF_LOG="$(plan_fixture_log "$PWF")"
{ printf 'question: adversarial\nresult: fail\nscope: piece\nreviewed: %s..%s\nfindings: 3\n' "$WF_H" "$WF_H"
  for n in 1 2 3; do printf 'finding: %s S2 on lib/a.sh:%s data lost %s\nshown: %s bash lib/a.sh\nsentence: %s data is lost %s\n' "$n" "$n" "$n" "$n" "$n" "$n"; done
} > "$RWF/.bionic/docs/$WF_REC"
lr_review "$WF_REC" "$WF_H" "$PWF" "$WF_LOG"
wf_move() { CLAUDECODE=1 poke "$RWF" finding-move "$@"; }
# who_sign <log> <pattern> -> by=, said=, words=, session= of the newest event holding it
who_sign() { log_untag < "$1" | /usr/bin/grep -F -- "$2" | tail -1 | tr '|' '\n' | /usr/bin/grep -E '^(by|said|words|latest|session)=' | paste -sd' ' -; }
wf_move "$WF_REC#1" stated 'The data is lost on a restart.'
expect_eq "WHO-7 AC-9.1 finding-move … stated by orchestrator session=<id>: the git name is the person's, and no prompt of theirs holds words (exit 0)" \
  "0|by=orchestrator session=$SID" "$RC|$(who_sign "$WF_LOG" "|ref=$WF_REC#1|")"
wf_move "$WF_REC#2" fixed T1
expect_eq "WHO-8 …and a move to a row, which takes no words, by orchestrator session=<id> (exit 0)" \
  "0|by=orchestrator session=$SID" "$RC|$(who_sign "$WF_LOG" "|ref=$WF_REC#2|")"
wf_move "$WF_REC#3" defer --why 'it waits on the cache rewrite'
expect_eq "WHO-9 a defer with its why is the person's, beside the why (exit 0)" \
  "0|by=$GIT_AUTHOR_NAME|1" "$RC|$(who_sign "$WF_LOG" "|ref=$WF_REC#3|")|$(log_untag < "$WF_LOG" | /usr/bin/grep -F "|ref=$WF_REC#3|" | /usr/bin/grep -cF '|why=it waits on the cache rewrite|')"
WL="$TMPROOT/who-land"; mkdir -p "$WL/.bionic/docs/plans/epic-x" "$WL/.bionic/docs/record/wave-x" "$WL/.bionic/tmp"
git -C "$WL" init -q; git -C "$WL" symbolic-ref HEAD refs/heads/main
printf '.bionic\n.bionic/\n.worktrees/\n' > "$WL/.gitignore"; echo one > "$WL/file.txt"
git -C "$WL" add .gitignore file.txt; git -C "$WL" commit -qm c1; WL="$(cd "$WL" && pwd -P)"
WL_SPAWN="${BIONIC_HOOKS_DIR}/../payload/scripts/spawn-worktree.sh"; WL_BASE="$(git -C "$WL" rev-parse HEAD)"
# wl_tree <branch> -> its spawned tree; stops when none.
wl_tree() {
  local p; p="$( ( cd "$WL" && bash "$WL_SPAWN" create "$WL_BASE" "$1" 2>/dev/null ) | tr ' ' '\n' | sed -n 's/^path=//p')"
  case "$p" in "$WL"/.worktrees/?*) [ -d "$p" ] && printf '%s' "$p" && return 0 ;; esac
  maker_stop wl_tree "spawn-worktree.sh made no tree for $1"
}
wl_tree wave/22-who >/dev/null
for t in 1 2 3 4; do WL_T[$t]="$(wl_tree "wt/22-T$t")" || exit 1; echo "$t" > "${WL_T[$t]}/t$t.txt"; git -C "${WL_T[$t]}" add "t$t.txt"; git -C "${WL_T[$t]}" commit -qm "T$t work"; done
WL_PLAN="$WL/.bionic/docs/plans/epic-x/wave-x.plan.md"
printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: wave/22-who\n---\n# plan\n' > "$WL_PLAN"
WL_LOG="$(run_log "$WL_PLAN")"; printf 'run/v1|ev=step|n=4|at=2026-09-23T00:00:00Z\n' > "$WL_LOG"
printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$WL_PLAN" > "$WL/.bionic/tmp/engaged-$SID.state"
wl_land() {  # <n> <env…> -- <land args…> -> OUT, RC
  local n="$1" e=(); shift; while [ "$1" != -- ]; do e+=("$1"); shift; done; shift
  OUT="$( cd "$WL" && env "${e[@]}" CLAUDE_CODE_SESSION_ID="$SID" bash ${WL_TYPED-"$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh"} "$WL_SPAWN" land "${WL_T[$n]}" --by-hand --reason "hand $n" "$@" 2>&1 )"; RC=$?
}
wl_rows() { log_untag < "$WL_LOG" | /usr/bin/grep -F '|ev=published|' | tr '|' '\n' | sed -n 's/^branch=wt\/22-//p' | paste -sd' ' -; }
wl_land 1 CLAUDECODE=1 --
expect_eq "WHO-10 a hand landing under Claude Code with no words is the orchestrator's, by orchestrator session=<id> (exit 0)" \
  "0|by=orchestrator session=$SID" "$RC|$(who_sign "$WL_LOG" '|branch=wt/22-T1|')"
WL_TYPED= wl_land 2 CLAUDECODE=1 -- --starter person
expect_eq "WHO-11a …with --starter person from a script: refused (exit 2), saying who types it, and nothing lands" "2|1|T1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'reason=not-typed — only a command the lead typed records')|$(wl_rows)"
wl_land 2 CLAUDECODE=1 -- --starter person
expect_eq "WHO-11 AC-5.7 …with --starter person: landed as the person's with no question (exit 0), with the way back" \
  "0|0|by=$GIT_AUTHOR_NAME|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'Ask them')|$(who_sign "$WL_LOG" '|branch=wt/22-T2|')|$(log_untag < "$WL_LOG" | /usr/bin/grep -F '|branch=wt/22-T2|' | /usr/bin/grep -c '|undo=a row that reverts it|')"
wl_land 3 CLAUDECODE=1 -- --words 'nobody typed these words at all'
expect_eq "WHO-12 …passed words, refused as an argument it does not take (exit 2): T1 and T2 are published, T3 is not, and its tree stands" \
  "2|T1 T2|yes" "$RC|$(wl_rows)|$([ -d "${WL_T[3]}" ] && echo yes)"
wl_land 4 -u CLAUDECODE --
expect_eq "WHO-14 …and a hand landing from the person's own terminal, outside Claude Code, signs the git name as before (exit 0)" \
  "0|by=$GIT_AUTHOR_NAME" "$RC|$(who_sign "$WL_LOG" '|branch=wt/22-T4|')"
new_roster "$WL"; s56_row "$(roster_of "$WL")" w-rl implementor
poke "$WL" rule w-rl 'the call' --cause c --belongs b --adds 0 --starter person
expect_eq "WHO-15 AC-5.7 a ruling in the person's name is recorded with no question (exit 0), its way back in it, and says how to undo it" \
  "0|0|1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'Ask them')|$(log_untag < "$WL_LOG" | /usr/bin/grep -F '|ev=ruling|' | /usr/bin/grep -cF 'undo="a new ruling for w-rl"')|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'rule — undo: a new ruling for w-rl')"

section "§EARLY-YES: an early yes names each approval and the task that waits on it, answers only those, and lapses for a task that changes (REQ-7)"
# fails-when: a grant matches by pattern (EY-2); a changed or later task is answered (EY-3); a kind is unlisted (EY-4);
# a pattern, budget or old pattern grant is read (EY-5); an earlier ask stays open (EY-6); one ask counts twice (EY-7, EY-8).
EYR="$(make_repo early-yes)"; EYP="$(s34_plan "$EYR" 4)"; EYL="$(run_log "$EYP")"
ey_row() { printf '| %s | 4 | build | %s | approval:%s | 30 | REQ-1 | %s.sh | — |' "$@"; }
ta_put "$EYP" "$(ey_row T6 'deploy the database' deploy-db db; echo; ey_row T7 'deploy the web' deploy-web web; echo; ey_row T8 'deploy the cache' deploy-cache cache)"
ey_reg() {
  bash -c '. "$1/roots.sh"; . "$1/owed.sh"; OWED_ROOT="$2" OWED_PLAN="$3" OWED_SID="$4"; export OWED_ROOT OWED_PLAN OWED_SID
    shift 4; "$@"' _ "${S46_LIB%/*}" "$EYR" "$EYP" "$SID" "$@"
}
ey_has() { case "$1" in *"$2"*) echo 1 ;; *) echo 0 ;; esac; }
ey_n() { /usr/bin/grep -c -- "$1" "$EYL"; }
ey_put() { ey_reg owed_unsent approve: 2>/dev/null | /usr/bin/grep -cx "approve:$1"; }
ey_give() { BIONIC_NOW_EPOCH=1767261720 poke "$EYR" standing give "$1"; }
ey_yes() { poke "$EYR" approve "standing.$1"; }
ey_q() { log_untag < "$EYL" | /usr/bin/grep -F "|key=approve:standing.$1|" | /usr/bin/grep -o 'prompt=[^|]*' | tail -1; }
ey_give approval:deploy-db,deploy-web; EY_RC="$RC"; EY_Q="$(ey_q 1)"
expect_eq "EY-1 AC-7.1 give asks (exit 0), its question naming each approval with the task that waits on it" "0|1|1" \
  "$EY_RC|$(ey_has "$EY_Q" 'approval deploy-db, which T6 waits on')|$(ey_has "$EY_Q" 'approval deploy-web, which T7 waits on')"
expect_absent "EY-1b …and no approval it was not given (EY-1 read the same question)" "deploy-cache" "$EY_Q"
ey_yes 1
expect_eq "EY-1c the yes records the list, each name with its task and the sum of that task's text" "0|1" \
  "$RC|$(ey_n '|ev=approval|key=standing.1|.*|scope=approval:deploy-db,deploy-web|covers=deploy-db:T6:[0-9.]*,deploy-web:T7:[0-9.]*|')"
# Three owed_open at once, held until all three read the grants.
EYB="$EYR/ey-hold"; mkdir -p "$EYB"
ey_held() { EYK="$1" EYB="$EYB" ey_reg eval 'f="$(declare -f owed_standing)"; eval "_ey${f#owed_standing}"
  owed_standing() { local n=0; _ey "$@"; : > "$EYB/$BASHPID"; while set -- "$EYB"/*; [ $# -lt 3 ] && [ $((n += 1)) -le 100 ]; do sleep 0.1; done; }
  owed_open "approve:$EYK" t r' >/dev/null 2>&1; }
ey_held deploy-db & ey_held deploy-db & ey_held deploy-cache & wait
expect_eq "EY-2 AC-7.1 the two listed are answered by approvals naming the grant; the one not listed is put" \
  "2|1|0|1" "$(ey_n '|ev=approval|key=deploy-db|by=standing.1|')|$(ey_reg owed_open approve:deploy-web t r >/dev/null 2>&1; ey_n '|ev=approval|key=deploy-web|by=standing.1|')|$(ey_n '|key=deploy-cache|by=standing')|$(ey_put deploy-cache)"
ey_used() { ey_reg owed_standing "$EYP" 2>/dev/null | awk -F'\t' '$1 == "standing.1" { gsub(/@[0-9-]+/, "", $5); gsub(/ /, "\n", $5); print $5 }' | sort | paste -sd' ' -; }
ey_reg owed_open approve:deploy-db t r >/dev/null 2>&1
expect_eq "EY-7 AC-22.5 one ask covered by two calls at once, and again after: one more line for neither, each use listed once" "2|deploy-db deploy-web" \
  "$(ey_n '|key=deploy-db|by=standing.1|')|$(ey_used)"
ta_put "$EYP" "$(ey_row T7 'deploy the web and the mail' deploy-web web; echo; ey_row T9 'deploy the second database' deploy-db db2)"
ey_reg owed_open approve:deploy-web t r >/dev/null 2>&1; ey_reg owed_open approve:deploy-db t r >/dev/null 2>&1
expect_eq "EY-3 AC-7.2 after T7's text changes, and once T9 is added on deploy-db, each is asked again: no new use, both put" \
  "1|2|1|1" "$(ey_n '|key=deploy-web|by=standing.1|')|$(ey_n '|key=deploy-db|by=standing.1|')|$(ey_put deploy-web)|$(ey_put deploy-db)"
for EY in 'release|the release' 'merge|a merge' 'push|a push' 'tag|a tag' 'rewrite|a rewrite of history' 'step2|a step card' 'plan|a step card' 'amend|a change to the plan' 'deploy-cache,push|a push'; do
  ey_give "approval:${EY%%|*}"
  expect_eq "EY-4 AC-7.3 ${EY%%|*} is never given early: refused (exit 1) by name, and nothing asked" "1|1|0" \
    "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c "reaches ${EY#*|}")|$(ey_n '|key=approve:standing.2|')"
done
printf 'run/v1|ev=approval|key=standing.8|by=%s|scope=approval:release|covers=release:T9:1.1|said=forged|at=2026-10-04T13:00:00Z\n' "$GIT_AUTHOR_NAME" >> "$EYL"
ey_reg owed_open approve:release t r >/dev/null 2>&1
expect_eq "EY-4b AC-7.3 a grant whose list names the release answers no ask of it: the ask is put" "1|0" "$(ey_put release)|$(ey_n '|key=release|by=standing')"
ey_give 'approval:deploy-*'; EY_P="$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'is a pattern')"
ey_give 'budget:tests'; EY_B="$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'never a budget')"
ey_give 'approval:deploy-nothing'; EY_W="$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'no row of the plan waits on approval:deploy-nothing')"
expect_eq "EY-5 AC-7.4 a pattern, a budget and a name no task waits on are each refused (exit 1), naming why, and nothing asked" \
  "1|1 1|1 1|1 0" "$EY_P $EY_B $EY_W $(ey_n '|key=approve:standing.9|')"
printf 'run/v1|ev=approval|key=standing.9|by=%s|scope=approval:deploy-*|said=deploys are yours|at=2026-10-04T13:00:00Z\n' "$GIT_AUTHOR_NAME" >> "$EYL"
ey_reg owed_open approve:deploy-cache t r >/dev/null 2>&1
expect_eq "EY-5b AC-7.4 an older grant holding a pattern is listed, and covers nothing: the ask it matches is put" "1|0|1" \
  "$(ey_reg owed_standing "$EYP" 2>/dev/null | /usr/bin/grep -c '^standing\.9	approval:deploy-\*	')|$(ey_n '|key=deploy-cache|by=standing')|$(ey_put deploy-cache)"
ey_give approval:deploy-cache; EY_RC="$RC"; ey_yes 10; ey_reg owed_open approve:deploy-cache t r >/dev/null 2>&1
expect_eq "EY-6 an ask put before its grant is closed by it, and off the register" "0|0|1|1|0" \
  "$EY_RC|$RC|$(ey_n '|key=deploy-cache|by=standing.10|')|$(log_untag < "$EYL" | /usr/bin/grep -c '|key=approve:deploy-cache|reply=standing.10|')|$(ey_put deploy-cache)"

section "§CALLS-ANSWERED: a structure review answers by name each call recorded since the plan's approval, and its proof keeps the answers"
# fails-when: a structure record that skips a call registers; calls_since lists a call before the approval, a grant, a
# stamp or an id-less line, or reads the rosters; or the event carries no calls=. Call lines are in ruling_call's shape.
CA_R="$(make_repo calls-answered)"; ( cd "$CA_R" && git commit -q --allow-empty -m init )
CA_B="$(git -C "$CA_R" rev-parse HEAD)"
CA_P="$(s42_plan "$CA_R" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${CA_B:0:8}
  branch: wave/01-fixture")"
s42_builds_landed "$CA_P"
git -C "$CA_R" worktree add -q -b wave/01-fixture "$CA_R/.worktrees/01-fixture" "$CA_B" >/dev/null 2>&1
git -C "$CA_R/.worktrees/01-fixture" commit -q --allow-empty -m C1 >/dev/null 2>&1
CA_C="$(git -C "$CA_R/.worktrees/01-fixture" rev-parse HEAD)"
CA_REC="$CA_R/.bionic/docs/record/wave-01-fixture"; mkdir -p "$CA_REC"; CA_LOG="$(run_log "$CA_P")"
ca_rec() {
  local f="$CA_REC/$1.md" l; shift
  { printf '# reading\n\nreviewed: %s..%s\nquestion: structure\nresult: pass\nscope: whole\n' "${CA_B:0:10}" "$CA_C"
    printf 'check: %s PASS nothing to report\n' reuse one-site first-principles; for l in "$@"; do printf '%s\n' "$l"; done; } > "$f"
}
ca_log() { printf '%s\n' "$@" >> "$CA_LOG" && seal_fixture "$CA_P" "$CA_LOG"; }
ca_calls() { bash -c '. "$1/roster.sh" && calls_since "$2"; echo "rc=$?"' _ "${S46_LIB%/*}" "$CA_P" 2>/dev/null | paste -sd'|' -; }
ca_proof() { log_untag < "$CA_LOG" | /usr/bin/grep -F '|ev=proof|' | /usr/bin/grep -F "evidence=record/wave-01-fixture/$1.md" | tail -1; }
new_roster "$CA_R"
s56_row "$(roster_of "$CA_R")" w-st0 bionic:critic structure "$(s56_files ca-bare)"
s56_row "$(roster_of "$CA_R")" w-st bionic:critic structure "$(s56_files ca-none ca-r2 ca-both)"
CA_A="$(/usr/bin/grep -F '|ev=approval|key=step3|' "$CA_LOG" | sed -n 's/.*|at=\([^|]*\)$/\1/p')"
expect_eq "CA-0 setup: the run's plan approval is in its log" "2026-10-04T00:05:00Z" "$CA_A"
# Before the approval: an older call, a grant, an id-less line in 2.8.0's shape.
ca_log "run/v1|ev=ruling|id=r0|row=T1|writer=w-a|recorded=1791000000|cause=a cause before approval|belongs=lib/a.sh|opinion=o0|answer=pass|by=rule|text=before|at=2026-10-03T00:00:00Z" \
  "run/v1|ev=ruling|id=g1|row=T1|writer=w-a|recorded=1791080000|files=lib/z.sh|by=grant|text=granted: files lib/z.sh|at=2026-10-04T02:13:20Z" \
  "run/v1|ev=ruling|writer=-|d=D3|cause=an own call with no id|belongs=the page|kind=removes|by=decision|at=2026-10-04T02:13:30Z"
expect_eq "CA-0b with no call since the approval but a grant and an id-less own line, calls_since prints nothing and exits 0" "rc=0" "$(ca_calls)"
ca_rec ca-bare
poke "$CA_R" proof-add review record/wave-01-fixture/ca-bare.md --question structure --reader w-st0
expect_eq "CA-0c …and a structure record with no call: line registers (exit 0), its proof carrying no calls=" "0|0" \
  "$RC|$(ca_proof ca-bare | /usr/bin/grep -c 'calls=')"
expect_contains "CA-0d …the proof line is there (beside CA-0c, the same extractor)" "question=structure" "$(ca_proof ca-bare)"

# Two calls since the approval, one kept over an objection; a stamp of the first by a second name.
ca_log "run/v1|ev=ruling|id=r1|row=T1|writer=w-a|recorded=1791080100|cause=the cause|belongs=lib/a.sh|opinion=o1|answer=pass|by=rule|text=the decision|at=2026-10-04T02:15:00Z" \
  "run/v1|ev=ruling|id=r2|row=T2|writer=-|d=D4|recorded=1791080200|cause=the second cause|belongs=lib/b.sh|opinion=o2|answer=object|kept=over-objection|fallback=the named design does not fit|by=decision|text=the second decision|at=2026-10-04T02:16:40Z" \
  "run/v1|ev=ruling|id=r1|row=T1|writer=w-a-r2|shown=1791080300|shown-by=ack|at=2026-10-04T02:18:20Z"
CA_WANT="r1	T1	the cause	the decision	lib/a.sh	pass	-	-	-|r2	T2	the second cause	the second decision	lib/b.sh	object	over-objection	the named design does not fit	-|rc=0"
expect_eq "CA-1 calls_since lists r1 and r2 once each, in written order, with their facts and the opinion's answer, and nothing else" \
  "$CA_WANT" "$(ca_calls)"
ca_rec ca-none; ca_rec ca-r2 'call: r2 FAIL the design it named fits'
ca_rec ca-both 'call: r1 PASS the change removes its cause' 'call: r2 FAIL the design it named fits'
s42_snap "$CA_R" "$CA_P"
poke "$CA_R" proof-add review record/wave-01-fixture/ca-none.md --question structure --reader w-st
s42_unchanged "CA-2 a structure record answering no call" 1 "$CA_P"
expect_contains "CA-2b …refused: leaves call r1 r2 unanswered, naming the line to write" "leaves call r1 r2 unanswered; write one line call: <id> <answer> <reason>" "$OUT"
poke "$CA_R" proof-add review record/wave-01-fixture/ca-r2.md --question structure --reader w-st
s42_unchanged "CA-3 AC-8.5 a structure record answering r2 alone" 1 "$CA_P"
expect_contains "CA-3b AC-8.5 …refused: leaves call r1 unanswered" "leaves call r1 unanswered" "$OUT"
poke "$CA_R" proof-add review record/wave-01-fixture/ca-both.md --question structure --reader w-st
expect_eq "CA-4 AC-8.5 with both lines it registers (exit 0), and the proof event holds calls=r1:PASS,r2:FAIL" "0|1" \
  "$RC|$(ca_proof ca-both | /usr/bin/grep -c '|calls=r1:PASS,r2:FAIL|')"

rm -f "$(roster_of "$CA_R")"
expect_eq "CA-5 with the rosters gone, calls_since lists the same calls from the log" "$CA_WANT" "$(ca_calls)"
ca_log "run/v1|ev=ruling|id=r3|row=T5|writer=w-b|recorded=1791080400|cause=a fence|belongs=lib/c.sh|kind=fences|leaves=the old path|text=the third decision|at=2026-10-04T02:20:00Z"
expect_eq "CA-6 a ruling in 2.8.0's shape since the approval is a call, its opinion's answer -" \
  "r3	T5	a fence	the third decision	lib/c.sh	-	-	-	-|rc=0" "$(ca_calls | tr '|' '\n' | sed -n '3,4p' | paste -sd'|' -)"
new_roster "$CA_R"
ca_fold() { bash -c '. "$1/roster.sh" && ruling_fold "$2" w-a' _ "${S46_LIB%/*}" "$(roster_of "$CA_R")" 2>/dev/null | tr '\037' ':' | cut -d: -f1-3,6-7 | paste -sd'|' -; }
expect_eq "CA-8 ruling_fold lists w-a's rulings from the run's log, r1 with its shown stamp" \
  "r0:w-a:1791000000::|g1:w-a:1791080000::|r1:w-a:1791080100:1791080300:ack" "$(ca_fold)"

# r3 is recorded after a brief listing r1 and r2.
# fails-when: a reader with a kept brief is held to every call since (r3) or a judgment line naming r3; a brief whose
# sum differs, or none, demands no call.
ca_brief() {  # <name> <listed id>... -> record/<wave>/briefs/<name>.md as the brief verb renders it, then a judgment line naming r3
  local n="$1" b="$CA_REC/briefs/$1.md" t id; shift; mkdir -p "$CA_REC/briefs"; t="$(mktemp "$TMPROOT/brief.XXXXXX")"
  { printf '<!-- mark -->\nRow: T9\n\n## The row\n\nthe task\n\nWorking head: %s\n' "$CA_C"
    for id in "$@"; do printf 'call %s: the cause · the decision · lib/a.sh · -\n' "$id"; done
    printf 'Plan: plan.md\n\n## Judgment\n\ncall r3: a line of the plan'"'"'s own words, not a listed call\n'; } > "$t"
  { bash -c '. "$1/brief.sh" && brief_mark T9 "$3" "$(brief_sum "$2")"' _ "${S46_LIB%/*}" "$t" "$n"; printf '\n'; tail -n +2 "$t"; } > "$t.m" && mv -f "$t.m" "$b"; rm -f "$t"
}
ca_reader() { s56_row "$(roster_of "$CA_R")" "$1" bionic:critic structure "$(s56_files "$2")"; }
ca_reader w-cut ca-cut; ca_reader w-cut-more ca-cut-more; ca_reader w-edit ca-edit; ca_reader w-nobrief ca-nobrief
ca_brief w-cut r1 r2; ca_brief w-cut-more r1 r2 r3; ca_brief w-edit r1 r2
printf '%s\n' 'an edit after the render' >> "$CA_REC/briefs/w-edit.md"
expect_contains "CA-8b setup: the brief file holds the call lines it listed, through the extractor the verb reads them by" "call r2:" "$(cat "$CA_REC/briefs/w-cut.md")"
ca_rec ca-cut 'call: r1 PASS the change removes its cause' 'call: r2 FAIL the design it named fits'
ca_rec ca-cut-more 'call: r1 PASS the change removes its cause' 'call: r2 FAIL the design it named fits'
ca_rec ca-edit 'call: r1 PASS the change removes its cause' 'call: r2 FAIL the design it named fits'
ca_rec ca-nobrief 'call: r1 PASS the change removes its cause' 'call: r2 FAIL the design it named fits'
poke "$CA_R" proof-add review record/wave-01-fixture/ca-cut.md --question structure --reader w-cut
expect_eq "CA-9 AC-8.1 a reading that answers each call its brief listed registers though r3 was recorded after, its proof holding calls=r1:PASS,r2:FAIL" "0|1" \
  "$RC|$(ca_proof ca-cut | /usr/bin/grep -c '|calls=r1:PASS,r2:FAIL|')"
poke "$CA_R" proof-add review record/wave-01-fixture/ca-cut-more.md --question structure --reader w-cut-more
s42_unchanged "CA-10 AC-8.1 a reading that answers r1 and r2 beside a brief listing r3 too" 1 "$CA_P"
expect_contains "CA-10b …is refused for r3, which its brief listed" "leaves call r3 unanswered" "$OUT"
poke "$CA_R" proof-add review record/wave-01-fixture/ca-edit.md --question structure --reader w-edit
s42_unchanged "CA-11 AC-8.1 a reading whose brief was edited after its render" 1 "$CA_P"
expect_contains "CA-11b …is held to every call recorded, r3 among them" "leaves call r3 unanswered" "$OUT"
poke "$CA_R" proof-add review record/wave-01-fixture/ca-nobrief.md --question structure --reader w-nobrief
s42_unchanged "CA-12 AC-8.1 a reading whose reader has no kept brief" 1 "$CA_P"
expect_contains "CA-12b …is held to every call recorded, r3 among them" "leaves call r3 unanswered" "$OUT"

section "§CONFIRM: a failed question passes only on a reading whose head holds every fix landing, registered by a reviewer; a question that passed before the fixes owes one reading of them all"
# fails-when: a fix landing covers its question unread; a fix's writer registers the reading; a failed whole reading is
# never passed by its fixes' read; a pass before the fixes covers them; or each fix owes a reading.
# Base, T1's code, then two fixes past the failed reading, each from one of its findings.
CF_R="$(make_repo confirm)"; ( cd "$CF_R" && git commit -q --allow-empty -m init && git checkout -q -b wave/01-fixture )
CF_B="$(git -C "$CF_R" rev-parse HEAD)"
CF_C="$(s57_commit "$CF_R" lib/x.sh 'T1: the code')"
CF_F1="$(s57_commit "$CF_R" lib/f1.sh 'F1: the first fix')"
CF_F2="$(s57_commit "$CF_R" lib/f2.sh 'F2: the second fix')"
CF_P="$CF_R/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${CF_P%/*}"
CF_REC="$CF_R/.bionic/docs/record/wave-01-fixture"; mkdir -p "$CF_REC"; CF_EV=record/wave-01-fixture/critic-adversarial.md
fr_page "$CF_B" F1 lib/f1.sh F2 lib/f2.sh > "$CF_P"
bind_marker "$CF_R" "$CF_P"
fr_record "${CF_B:0:10}" "${CF_C:0:10}" adversarial fail piece 2 > "$CF_R/.bionic/docs/$CF_EV"
CF_LOG="$(run_log "$CF_P")"; mkdir -p "${CF_LOG%/*}"
{ fr_open "$CF_C" 4 5 6
  fr_proof "$CF_C" "$CF_EV" adversarial fail piece 2026-11-02T00:02:00Z
  fr_proof "$CF_C" record/wave-01-fixture/critic-structure.md structure pass piece 2026-11-02T00:02:01Z
  fr_born F1 "$CF_EV#1" 2026-11-02T00:03:01Z; fr_born F2 "$CF_EV#2" 2026-11-02T00:03:02Z
  fr_landed F1 "$CF_F1" 04; fr_landed F2 "$CF_F2" 05; } > "$CF_LOG"
seal_fixture "$CF_P" "$CF_LOG"
new_roster "$CF_R"
s56_row "$(roster_of "$CF_R")" w-cf bionic:critic adversarial "$(s56_files critic-adversarial)"
s56_row "$(roster_of "$CF_R")" w-F2 bionic:implementor
cf_pass() { fr_record "$2" "$3" adversarial pass piece > "$CF_REC/critic-adversarial-$1.md"; }  # <n> <from> <to>
cf_line() {  # <question> <scope> -> `<state>|<reason>` of that review line, as the judge reads it at the second fix
  bash -c '. "$1" && facts_state "$2" "$3"' _ "$S46_LIB" "$CF_P" "$CF_F2" 2>/dev/null \
    | awk -F'\t' -v q="$1" -v s="$2" '$1 == "review" && $2 == q && $4 == s { print $5 "|" $7 }'
}
cf_proofs() { log_untag < "$CF_LOG" | /usr/bin/grep -cF "evidence=record/wave-01-fixture/critic-adversarial-$1.md"; }
expect_eq "CF-0 precondition: both fixes landed and no reading came after the failed one: adversarial failing, unconfirmed" \
  "failing|unconfirmed" "$(cf_line adversarial piece)"
cf_range() {  # <question> -> the range the judge reads it uncovered over, as `<from12>..<to12>`
  bash -c '. "$1" && facts_state "$2" "$3"' _ "$S46_LIB" "$CF_P" "$CF_F2" 2>/dev/null \
    | awk -F'\t' -v q="$1" '$1 == "review" && $2 == q && $4 == "piece" && $5 == "uncovered" { split($6, r, /\.\./); print substr(r[1], 1, 12) ".." substr(r[2], 1, 12) }'
}
expect_eq "CF-0b AC-33.3 the structure question, passed at C, owes one reading of the two review fix landings past it: uncovered from C to F2" \
  "uncovered||${CF_C:0:12}..${CF_F2:0:12}" "$(cf_line structure piece)|$(cf_range structure)"
cf_pass 2 "${CF_C:0:10}" "$CF_F1"
poke "$CF_R" proof-add review record/wave-01-fixture/critic-adversarial-2.md --question adversarial --reader w-cf
expect_eq "CF-1 a reviewer's pass over C..F1 registers (exit 0), its proof line written" "0|1" "$RC|$(cf_proofs 2)"
expect_eq "CF-1b AC-3.2 …its head is before F2 landed, so the question stays failing, unconfirmed" "failing|unconfirmed" "$(cf_line adversarial piece)"
cf_pass 3 "${CF_C:0:10}" "$CF_F2"
poke "$CF_R" proof-add review record/wave-01-fixture/critic-adversarial-3.md --question adversarial --reader w-F2
expect_eq "CF-2 AC-3.2 the same pass over C..F2 under F2's writer is refused (exit 1), no proof line written" "1|0" "$RC|$(cf_proofs 3)"
expect_contains "CF-2b …by the refusal that stands, naming the way out: a reviewer registers it" "a review is registered for a reviewer, never a writer" "$OUT"
# An ended session's roster names the reviewer's own name as a writer: only a live session's roster answers who a name is.
CF_DEAD="ended-session-cf"; CF_DEAD_RF="$(roster_of "$CF_R" "$CF_DEAD")"; roster_header > "$CF_DEAD_RF"
roster_row_fixture session="$CF_DEAD" name=w-cf agent_id=a-ended-w-cf subagent_type=bionic:implementor >> "$CF_DEAD_RF"
expect_eq "CF-2c AC-2.5 an ended session's roster holds a writer row of the reviewer's name, a session no process holds" "1|1" \
  "$(/usr/bin/grep -c '|name=w-cf|.*|subagent_type=bionic:implementor|' "$CF_DEAD_RF")|$(bash -c '. "$1/alive.sh" && ! alive_session "$2" && echo 1' _ "${S46_LIB%/*}" "$CF_DEAD" 2>/dev/null)"
poke "$CF_R" proof-add review record/wave-01-fixture/critic-adversarial-3.md --question adversarial --reader w-cf
expect_eq "CF-3 AC-3.2 under the reviewer it registers (exit 0) and the question reads covered: its head holds both fix landings" \
  "0|1|covered|" "$RC|$(cf_proofs 3)|$(cf_line adversarial piece)"
expect_eq "CF-3b …and the structure question still owes its reading: the adversarial pass reads no other question" "uncovered|" "$(cf_line structure piece)"
printf '%s\n' "$(fr_proof "$CF_F1" record/wave-01-fixture/critic-structure-2.md structure pass piece 2026-11-02T00:06:00Z)" >> "$CF_LOG"; seal_fixture "$CF_P" "$CF_LOG"
expect_eq "CF-3c a structure pass at F1 reads the first fix alone: the question still owes the reading of F2" \
  "uncovered||${CF_F1:0:12}..${CF_F2:0:12}" "$(cf_line structure piece)|$(cf_range structure)"
printf '%s\n' "$(fr_proof "$CF_F2" record/wave-01-fixture/critic-structure-3.md structure pass piece 2026-11-02T00:06:01Z)" >> "$CF_LOG"; seal_fixture "$CF_P" "$CF_LOG"
expect_eq "CF-3d one structure pass at F2 covers both fixes: the question reads covered" "covered|" "$(cf_line structure piece)"
sed -i '' 's/^scope: piece$/scope: whole/' "$CF_R/.bionic/docs/$CF_EV"
sed -i '' '/critic-adversarial\.md|question=adversarial/s/|scope=piece|/|scope=whole|/' "$CF_LOG"; seal_fixture "$CF_P" "$CF_LOG"
expect_eq "CF-4 the failed reading whole, answered by both fixes and read past both: the whole line reads covered" "covered|" "$(cf_line adversarial whole)"
sed -i '' '/critic-adversarial-3\.md/d' "$CF_LOG"; seal_fixture "$CF_P" "$CF_LOG"
expect_eq "CF-4b …with only the pass before F2, the whole line stays failing, unconfirmed" "failing|unconfirmed" "$(cf_line adversarial whole)"

section "§CONFIRM-FAILS: a confirming read with a new second-severity finding in the changed code leaves the question failing"
# fails-when: a finding that owes a fix is read as a flag, so the confirming read passes the question with it open; or
# the failed whole reading's landed fix passes the question past a confirming read that failed.
# Base, T1's code, one fix past a failed whole reading of one finding; the confirming read finds a new S2 on in the fix.
CX_R="$(make_repo confirm-fails)"; ( cd "$CX_R" && git commit -q --allow-empty -m init && git checkout -q -b wave/01-fixture )
CX_B="$(git -C "$CX_R" rev-parse HEAD)"
CX_C="$(s57_commit "$CX_R" lib/x.sh 'T1: the code')"
CX_F1="$(s57_commit "$CX_R" lib/f1.sh 'F1: the fix')"
CX_P="$CX_R/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${CX_P%/*}"
CX_REC="$CX_R/.bionic/docs/record/wave-01-fixture"; mkdir -p "$CX_REC"; CX_EV=record/wave-01-fixture/critic-adversarial.md
fr_page "$CX_B" F1 lib/f1.sh > "$CX_P"
bind_marker "$CX_R" "$CX_P"
fr_record "${CX_B:0:10}" "${CX_C:0:10}" adversarial fail whole 1 > "$CX_R/.bionic/docs/$CX_EV"
CX_LOG="$(run_log "$CX_P")"; mkdir -p "${CX_LOG%/*}"
{ fr_open "$CX_C" 4 5 6
  fr_proof "$CX_C" "$CX_EV" adversarial fail whole 2026-11-02T00:02:00Z
  fr_born F1 "$CX_EV#1" 2026-11-02T00:03:01Z; fr_landed F1 "$CX_F1" 04; } > "$CX_LOG"
seal_fixture "$CX_P" "$CX_LOG"
new_roster "$CX_R"
s56_row "$(roster_of "$CX_R")" w-cx bionic:critic adversarial "$(s56_files critic-adversarial)"
cx_lines() {  # -> each adversarial line the judge reads at the fix, `<scope> <state> <evidence> <reason>`, comma-joined
  bash -c '. "$1" && facts_state "$2" "$3"' _ "$S46_LIB" "$CX_P" "$CX_F1" 2>/dev/null \
    | awk -F'\t' '$1 == "review" && $2 == "adversarial" { print $4 " " $5 " " $6 " " $7 }' | paste -sd, -
}
expect_eq "CX-0 precondition: the fix landed and no reading came after the failed one: both lines read failing, unconfirmed" \
  "piece failing $CX_EV unconfirmed,whole failing $CX_EV unconfirmed" "$(cx_lines)"
fr_record "${CX_C:0:10}" "$CX_F1" adversarial fail piece 1 | sed 's/the f1 writer drops its error/the fix opens a second error path/' \
  > "$CX_REC/critic-adversarial-2.md"
poke "$CX_R" proof-add review record/wave-01-fixture/critic-adversarial-2.md --question adversarial --reader w-cx
expect_eq "CX-1 the reviewer's confirming read over C..F1, failed, registers (exit 0), its proof line written" "0|1" \
  "$RC|$(log_untag < "$CX_LOG" | /usr/bin/grep -cF 'evidence=record/wave-01-fixture/critic-adversarial-2.md')"
expect_eq "CX-2 AC-11.4 its head holds the fix, yet its new S2 on finding leaves the question failing: the piece line on the confirming read with no fix to answer it, the whole line still on the first" \
  "piece failing record/wave-01-fixture/critic-adversarial-2.md ,whole failing $CX_EV unconfirmed" "$(cx_lines)"

section "§BUILD-END: the adversarial and structure reviews start once the build has landed, beside the full run and the walk; the evidence review waits for both"
# fails-when: adversarial or structure waits on the walk or a test; or evidence registers, or stops waiting, before the walk.
# Base and T1 landed; the test T2 and the walk T3 owed; the critic's and the auditor's rows.
BE_R="$(make_repo build-end)"; ( cd "$BE_R" && git commit -q --allow-empty -m init && git checkout -q -b wave/01-fixture )
BE_B="$(git -C "$BE_R" rev-parse HEAD)"
BE_C="$(s57_commit "$BE_R" lib/x.sh 'T1: the code')"
BE_P="$BE_R/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${BE_P%/*}"
BE_REC="$BE_R/.bionic/docs/record/wave-01-fixture"; mkdir -p "$BE_REC"; BE_RD=record/wave-01-fixture
{ fr_top "$BE_B"
  printf '| T1 | 4 | build | the x code | — | 30 | REQ-1 | lib/x.sh | — |\n'
  printf '| T2 | 5 | test | the full run | — | 30 | REQ-1 | %s/T2.md | — |\n' "$BE_RD"
  printf '| T3 | 5 | walk | the walk | — | 30 | REQ-1 | %s/walk.md | — |\n' "$BE_RD"
  printf '| R1 | 6 | review | the critic reads it · questions: adversarial,structure | — | 30 | REQ-1 | %s/critic-adversarial.md, %s/critic-structure.md | — |\n' "$BE_RD" "$BE_RD"
  printf '| R2 | 6 | review | the auditor reads it · questions: evidence | — | 30 | REQ-1 | %s/auditor-evidence.md | — |\n\n' "$BE_RD"
} > "$BE_P"
bind_marker "$BE_R" "$BE_P"
BE_LOG="$(run_log "$BE_P")"; mkdir -p "${BE_LOG%/*}"
fr_open "$BE_C" 4 5 > "$BE_LOG"
seal_fixture "$BE_P" "$BE_LOG"
new_roster "$BE_R"
s56_row "$(roster_of "$BE_R")" w-be-crit bionic:critic adversarial,structure "$BE_RD/critic-adversarial.md,$BE_RD/critic-structure.md"
s56_row "$(roster_of "$BE_R")" w-be-aud bionic:auditor evidence "$BE_RD/auditor-evidence.md"
# be_rec <name> <from> <to> <question> <scope> -> a passing record; a structure one answers checks-structure.md.
be_rec() {
  { fr_record "$2" "$3" "$4" pass "$5" | sed '/^$/,$d'
    [ "$4" != structure ] || sed -n 's/^- \*\*\([a-z-]*\)\*\*.*/check: \1 PASS nothing to report/p' "$BIONIC_HOOKS_DIR/../payload/context/checks-structure.md"
    printf '\nwhat the reader found\n'; } > "$BE_REC/$1.md"
}
for be_q in adversarial structure; do be_rec "critic-$be_q" "${BE_B:0:10}" "${BE_C:0:10}" "$be_q" whole; done
fr_record "${BE_B:0:10}" "${BE_C:0:10}" evidence pass whole > "$BE_REC/auditor-evidence.md"
be_proofs() { log_untag < "$BE_LOG" | /usr/bin/grep -c "|ev=proof|kind=review|.*|question=$1|"; }
be_rows() {  # <row> -> the rows the plan's waits name for it, sorted, space-joined
  bash -c '. "$1/units.sh" >/dev/null 2>&1 && . "$1/plan-read.sh" && plan_read_waits "$2" "$3"' _ "$(dirname "$S46_LIB")" "$BE_P" "$1" 2>/dev/null \
    | awk -F'\t' '$2 == "row" { print $3 }' | sort | paste -sd' ' -
}
be_plant() { printf '%s\n' "$1" >> "$BE_LOG"; seal_fixture "$BE_P" "$BE_LOG"; }
expect_eq "BE-0 precondition: the plan's waits are read: the auditor's row R2 waits on the build T1" "T1" "$(be_rows R2 | /usr/bin/grep -o T1)"
expect_eq "BE-1 AC-33.1 the critic's row R1 waits on neither the test row T2 nor the walk T3; the auditor's row R2 waits on both" \
  "T1|T1 T2 T3" "$(be_rows R1)|$(be_rows R2)"
cp "$BE_P" "$TMPROOT/be-plan-1"; sed -i '' 's/^\(| R2 | 6 | review | .* | \)— \(| 30 |\)/\1T1 \2/' "$BE_P"
expect_eq "BE-1b …and with R2's Waits cell naming only T1, R2 still waits on the test row T2 and the walk T3" "T1 T2 T3" "$(be_rows R2)"
cp "$TMPROOT/be-plan-1" "$BE_P"
poke "$BE_R" proof-add review "$BE_RD/critic-adversarial.md" --question adversarial --reader w-be-crit
expect_eq "BE-2 AC-33.1 with the walk owed, an adversarial reading registers (exit 0), one proof" "0|1" "$RC|$(be_proofs adversarial)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
poke "$BE_R" proof-add review "$BE_RD/critic-structure.md" --question structure --reader w-be-crit
expect_eq "BE-3 AC-33.1 …and so does a structure reading (exit 0), one proof" "0|1" "$RC|$(be_proofs structure)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
poke "$BE_R" proof-add review "$BE_RD/auditor-evidence.md" --question evidence --reader w-be-aud
expect_eq "BE-4 AC-33.2 an evidence reading with both owed is refused (exit 1), no proof written" "1|0" "$RC|$(be_proofs evidence)"
expect_contains "BE-4b …naming the walk row and the verb that registers it" "T3, its walk (register it: bash" "$OUT"
expect_contains "BE-4c …and the walk's verb" "proof-add walk $BE_RD/walk.md" "$OUT"
expect_contains "BE-4d …saying it reads the tests before it" "reads the walk and the tests before it" "$OUT"
# The check owes only the walk: none planned, a row dropped.
be_owed() { bash -c '. "$1" && proof_run_owed "$2" "$3"' _ "$S46_LIB" "$BE_P" "$BE_R" 2>/dev/null | cut -f1,2 | tr '\t' ':' | paste -sd' ' -; }
be_header() {  # <line> -> the plan with <line> added to its header, sealed with its log
  awk -v l="$1" '{ print } $0 == "rigor: double" { print l }' "$BE_P" > "$BE_P.t" && mv "$BE_P.t" "$BE_P"; seal_fixture "$BE_P" "$BE_LOG"
}
cp "$BE_P" "$TMPROOT/be-plan"
expect_eq "BE-4e precondition: with the walk owed, the check names the walk T3" "T3:walk" "$(be_owed)"
/usr/bin/grep -v '^| T3 ' "$BE_P" > "$BE_P.t" && mv "$BE_P.t" "$BE_P"; be_header 'walk: exempt'
expect_eq "BE-4f a plan reading walk: exempt with no walk row owes no walk" "" "$(be_owed)"
cp "$TMPROOT/be-plan" "$BE_P"; be_header 'regression: no'
expect_eq "BE-4g a plan reading regression: no still owes the walk T3" "T3:walk" "$(be_owed)"
cp "$TMPROOT/be-plan" "$BE_P"; seal_fixture "$BE_P" "$BE_LOG"
be_plant 'run/v1|ev=drop|row=T3|why=the person dropped it|at=2026-11-02T00:09:00Z'
expect_eq "BE-4h a walk row the person dropped counts as settled: nothing is owed" "" "$(be_owed)"
/usr/bin/grep -v '|ev=drop|row=T3|' "$BE_LOG" > "$BE_LOG.t" && mv "$BE_LOG.t" "$BE_LOG"; seal_fixture "$BE_P" "$BE_LOG"
expect_eq "BE-4i …and with the drop taken back, the walk is owed again" "T3:walk" "$(be_owed)"
sp_fact "$BE_P" "$(bash -c '. "$1" && proof_line walk "$2" 2026-11-02T00:10:00Z "$3"' _ "$S46_LIB" "$BE_C" "$BE_RD/walk.md")"
poke "$BE_R" proof-add review "$BE_RD/auditor-evidence.md" --question evidence --reader w-be-aud
expect_eq "BE-5 AC-33.2 the walk proved: the same evidence reading registers (exit 0), one proof" "0|1" "$RC|$(be_proofs evidence)"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_absent "BE-5d …and no longer names the walk (BE-4b read the same words)" "T3, its walk" "$OUT"

# fails-when: a fix is offered while one is open; the range starts anywhere but the passed head; one past the last fix
# leaves anything owed; or a pass counts as a review-loop pass.
# Two fix tasks: the first lands, the second is open.
BE_F1="$(s57_commit "$BE_R" lib/f1.sh 'F1: the first fix')"
sed -i '' 's#^| R1 | 6 |#| F1 | 6 | build | the first fix | — | 30 | REQ-1 | lib/f1.sh | — |\n| F2 | 6 | build | the second fix | — | 30 | REQ-1 | lib/f2.sh | — |\n&#' "$BE_P"
be_plant "$(fr_landed F1 "$BE_F1" 20)"
be_ready() { UNITS_LIVE_HEAD="$1" bash -c '. "$1" >/dev/null 2>&1 && units_ready "$2" 6' _ "$(dirname "$S46_LIB")/units.sh" "$BE_P" 2>/dev/null | paste -sd' ' -; }
be_waiting() { UNITS_LIVE_HEAD="$1" bash -c '. "$1" >/dev/null 2>&1 && units_waiting "$2" 6' _ "$(dirname "$S46_LIB")/units.sh" "$BE_P" 2>/dev/null \
  | awk -F'\t' -v r="$2" '$1 == r { print $2 }'; }
be_in() { case " $1 " in *" $2 "*) printf '%s' "$2" ;; esac; }  # <words> <word> -> <word> when it is one of <words>
be_has() { case "$1" in *"$2"*) printf '%s' "$2" ;; esac; }  # <text> <words> -> <words> when <text> holds them
be_line() {  # <question> <scope> -> the judge's state of that review line at <head> ($3)
  bash -c '. "$1" && facts_state "$2" "$3"' _ "$S46_LIB" "$BE_P" "$3" 2>/dev/null | awk -F'\t' -v q="$1" -v s="$2" '$1 == "review" && $2 == q && $4 == s { print $5 }'
}
expect_eq "BE-7 precondition: the plan's rows read F2 pending, so the fill can be asked of it: F2 is ready" "F2" "$(be_in "$(be_ready "$BE_F1")" F2)"
expect_eq "BE-7b with F1 landed and F2 open, the questions that passed at C read uncovered, and the critic's row R1 is not offered: it waits on F2, open" \
  "uncovered uncovered||F2 is open" "$(be_line adversarial piece "$BE_F1") $(be_line structure piece "$BE_F1")|$(be_in "$(be_ready "$BE_F1")" R1)|$(be_has "$(be_waiting "$BE_F1" R1)" "F2 is open")"
BE_F2="$(s57_commit "$BE_R" lib/f2.sh 'F2: the second fix')"
be_plant "$(fr_landed F2 "$BE_F2" 21)"
be_range() { UNITS_LIVE_HEAD="$BE_F2" bash -c '. "$1" >/dev/null 2>&1 && units_live_range "$2" R1' _ "$(dirname "$S46_LIB")/units.sh" "$BE_P" 2>/dev/null; }
expect_eq "BE-8 once F2 lands the critic's row R1 is offered, its range from the passed head C to F2: the fixes alone, not the build again" \
  "R1|$BE_C..$BE_F2" "$(be_in "$(be_ready "$BE_F2")" R1)|$(be_range)"
for be_q in adversarial structure; do be_rec "critic-$be_q-2" "${BE_C:0:10}" "${BE_F2:0:10}" "$be_q" piece; done
s56_row "$(roster_of "$BE_R")" w-be-crit2 bionic:critic adversarial,structure "$BE_RD/critic-adversarial-2.md,$BE_RD/critic-structure-2.md"
poke "$BE_R" proof-add review "$BE_RD/critic-adversarial-2.md" --question adversarial --reader w-be-crit2; BE_RC9="$RC"
poke "$BE_R" proof-add review "$BE_RD/critic-structure-2.md" --question structure --reader w-be-crit2
expect_eq "BE-9 one reading of each question past F2 registers (exit 0 each)" "0|0" "$BE_RC9|$RC"
[ "$RC" = 0 ] || printf '      the verb said: %s\n' "$OUT"
expect_eq "BE-9b …and covers both fixes: each question's piece and whole lines read covered at F2" "covered covered covered covered" \
  "$(be_line adversarial piece "$BE_F2") $(be_line adversarial whole "$BE_F2") $(be_line structure piece "$BE_F2") $(be_line structure whole "$BE_F2")"
be_loop() { bash -c '. "$1/units.sh" >/dev/null 2>&1 && . "$1/proof.sh" && units_loop_stop "$2" "$3"; echo "rc=$? n=$UNITS_LOOP_N"' _ "$(dirname "$S46_LIB")" "$BE_P" "$1" 2>/dev/null | tail -1; }
expect_eq "BE-10 the passing readings are no pass of the review loop: no diagnosis is counted for either question" "rc=1 n=0|rc=1 n=0" "$(be_loop adversarial)|$(be_loop structure)"

section "§RECORD-CHECK: record-check holds a record to the form proof-add holds it to, and writes nothing"
# fails-when: record-check refuses a record registration takes, takes one it refuses, words the refusal otherwise, writes the run's
# log or the plan, is not a verb a dispatched agent may run, or is wired to a copy of the check, so a change to the one in lib/proof.sh
# moves registration and not it.
RK_R="$(make_repo record-check)"; ( cd "$RK_R" && git commit -q --allow-empty -m init )
RK_B="$(git -C "$RK_R" rev-parse HEAD)"
RK_P="$(s42_plan "$RK_R" 4 "  worktree: .worktrees/01-fixture
  base-sha: ${RK_B:0:8}
  branch: wave/01-fixture")"
s42_builds_landed "$RK_P"
git -C "$RK_R" worktree add -q -b wave/01-fixture "$RK_R/.worktrees/01-fixture" "$RK_B" >/dev/null 2>&1
git -C "$RK_R/.worktrees/01-fixture" commit -q --allow-empty -m C1 >/dev/null 2>&1
RK_C="$(git -C "$RK_R/.worktrees/01-fixture" rev-parse HEAD)"
RK_REC="$RK_R/.bionic/docs/record/wave-01-fixture"; mkdir -p "$RK_REC"; RK_LOG="$(run_log "$RK_P")"
rk_row() {  # <name> <role> <question> <pushed: severity or ''> <file>... -> a roster row of the reader, dealt the question
  local n="$1" r="$2" q="$3" pu="$4" f="" x; shift 4
  for x in "$@"; do f="${f:+$f,}.bionic/docs/record/wave-01-fixture/$x.md"; done
  printf '%s|questions=%s\n' "$(roster_row_fixture session="$SID" name="$n" agent_id="a-$n" subagent_type="$r" ${pu:+pushed=$pu} files="$f")" "$q" >> "$(roster_of "$RK_R")"
}
rk_rec() {  # <name> <header lines, '-' for none> then the lines of the pass
  local f="$RK_REC/$1.md" l; shift
  { printf '# reading\n\n'; for l in "$@"; do printf '%s\n' "$l"; done; printf '\nwhat the reader found\n'; } > "$f"
}
new_roster "$RK_R"
rk_row rk-ev bionic:auditor evidence "" ev-ok ev-noreviewed ev-twice ev-badresult ev-wrongq
rk_row rk-adv bionic:critic adversarial severity adv-ok adv-nofinding adv-badsite adv-nosentence adv-count adv-nocount
rk_row rk-st bionic:critic structure severity st-ok st-skip st-flag
RK_HEAD="reviewed: ${RK_B:0:10}..$RK_C"
RK_ALL="$(s56_checks none)"
rk_rec ev-ok "$RK_HEAD" 'question: evidence' 'result: pass' 'scope: piece'
rk_rec ev-noreviewed 'question: evidence' 'result: pass' 'scope: piece'
rk_rec ev-twice "$RK_HEAD" 'question: evidence' 'result: pass' 'result: pass' 'scope: piece'
rk_rec ev-badresult "$RK_HEAD" 'question: evidence' 'result: fine' 'scope: piece'
rk_rec ev-wrongq "$RK_HEAD" 'question: adversarial' 'result: pass' 'scope: piece'
rk_rec adv-ok "$RK_HEAD" 'question: adversarial' 'result: flag' 'scope: whole' 'findings: 1' 'finding: 1 S3 on lib/x.sh:1 a name is unclear' 'sentence: 1 a name you read is unclear'
rk_rec adv-nofinding "$RK_HEAD" 'question: adversarial' 'result: pass' 'scope: whole'
rk_rec adv-badsite "$RK_HEAD" 'question: adversarial' 'result: flag' 'scope: whole' 'findings: 1' 'finding: 1 S3 on lib/x.sh a name is unclear' 'sentence: 1 a name you read is unclear'
rk_rec adv-nosentence "$RK_HEAD" 'question: adversarial' 'result: flag' 'scope: whole' 'findings: 1' 'finding: 1 S3 on lib/x.sh:1 a name is unclear'
rk_rec adv-count "$RK_HEAD" 'question: adversarial' 'result: flag' 'scope: whole' 'findings: 2' 'finding: 1 S3 on lib/x.sh:1 a name is unclear' 'sentence: 1 a name you read is unclear'
rk_rec adv-nocount "$RK_HEAD" 'question: adversarial' 'result: flag' 'scope: whole' 'finding: 1 S3 on lib/x.sh:1 a name is unclear' 'sentence: 1 a name you read is unclear'
rk_rec st-ok "$RK_HEAD" 'question: structure' 'result: pass' 'scope: whole' 'findings: 0' "$RK_ALL"
rk_rec st-skip "$RK_HEAD" 'question: structure' 'result: pass' 'scope: whole' 'findings: 0' "$(s56_checks reuse)"
rk_rec st-flag "$RK_HEAD" 'question: structure' 'result: pass' 'scope: whole' 'findings: 0' "$(s56_checks reuse 'check: reuse FLAG a copy of one site')"
rk_pair() {  # <case> <record> <question> -> the same record through record-check and through proof-add review: RK_RC1/RK_OUT1 and RK_RC2/RK_OUT2
  local reader="$4"
  s42_snap "$RK_R" "$RK_P"; RK_LOGSUM="$(cksum < "$RK_LOG")"
  poke "$RK_R" record-check "record/wave-01-fixture/$2.md" "$3"; RK_RC1="$RC"; RK_OUT1="$OUT"
  RK_UNCHANGED="$(cmp -s "$TMPROOT/s42-before" "$RK_P" && [ "$RK_LOGSUM" = "$(cksum < "$RK_LOG")" ] && echo yes || echo no)"
  poke "$RK_R" proof-add review "record/wave-01-fixture/$2.md" --question "$3" --reader "$reader"; RK_RC2="$RC"; RK_OUT2="$OUT"
}
rk_msg() {  # <record-check's output> -> its refusal's words, the head and the closing cut
  local m="${1#*REFUSED — }"; printf '%s' "${m%. Nothing was written*}"
}
# A record registration takes is held ok and writes nothing; one it refuses, record-check refuses in the same words.
rk_pair RK-1 ev-ok evidence rk-ev
expect_eq "RK-1 a well-formed evidence record: record-check exits 0, writing neither the plan nor the log, and registration takes it (exit 0)" "0|yes|0" "$RK_RC1|$RK_UNCHANGED|$RK_RC2"
expect_contains "RK-1b …and says the form is held" "form held" "$RK_OUT1"
rk_pair RK-2 adv-ok adversarial rk-adv
expect_eq "RK-2 a rated adversarial record whose finding carries its sentence: both exit 0" "0|0" "$RK_RC1|$RK_RC2"
rk_pair RK-3 st-ok structure rk-st
expect_eq "RK-3 a structure record answering each check: both exit 0" "0|0" "$RK_RC1|$RK_RC2"
for rk_c in "ev-noreviewed evidence rk-ev" "ev-twice evidence rk-ev" "ev-badresult evidence rk-ev" "ev-wrongq evidence rk-ev" \
  "adv-nofinding adversarial rk-adv" "adv-badsite adversarial rk-adv" "adv-nosentence adversarial rk-adv" "adv-count adversarial rk-adv" \
  "adv-nocount adversarial rk-adv" "st-skip structure rk-st" "st-flag structure rk-st"; do
  set -- $rk_c; rk_pair "RK-$1" "$1" "$2" "$3"
  expect_eq "RK-$1 refused by both, record-check leaving the plan and the log as they were" "1|yes|1" "$RK_RC1|$RK_UNCHANGED|$RK_RC2"
  expect_contains "RK-$1b …and registration's refusal holds record-check's words" "$(rk_msg "$RK_OUT1")" "$RK_OUT2"
  expect_regex "RK-$1c …which are no empty words" 'review|record' "$(rk_msg "$RK_OUT1")"
done
poke "$RK_R" record-check "record/wave-01-fixture/adv-nosentence.md"
expect_contains "RK-4 with no question operand, the record's own question: line decides: the rated record's missing sentence is refused" "carries no sentence: line" "$OUT"
poke "$RK_R" record-check "$RK_REC/ev-ok.md"
expect_eq "RK-5 a path as well as one under the docs root names the record (exit 0)" "0" "$RC"
poke "$RK_R" record-check record/wave-01-fixture/none.md
RK_NAMED=no; case "$OUT" in *none.md*) RK_NAMED=yes ;; esac
expect_eq "RK-6 a record that is not there is refused (exit 1), naming it" "1|yes" "$RC|$RK_NAMED"
poke "$RK_R" record-check record/wave-01-fixture/ev-ok.md reading
expect_eq "RK-7 a question outside the three is a usage error (exit 2)" "2" "$RC"
# A walk record: the table and verdict: line proof_verdicts reads, read the same by registration.
rk_walk() {  # <name> <verdict line, '-' for none> <row>... 
  local f="$RK_REC/$1.md" v="$2" r; shift 2
  { printf '# walk\n\n'; if [ "$#" -gt 0 ]; then printf '| AC | verdict | why |\n|---|---|---|\n'; for r in "$@"; do printf '%s\n' "$r"; done; fi
    [ "$v" = - ] || printf '\n%s\n' "$v"; } > "$f"
}
rk_walk walk-ok 'verdict: CONFIRMED — it ran' '| AC-1.1 | CONFIRMED | it printed |'
rk_walk walk-noverdict - '| AC-1.1 | CONFIRMED | it printed |'
rk_walk walk-twice 'verdict: CONFIRMED' '| AC-1.1 | CONFIRMED | it printed |' '| AC-1.1 | REFUTED | it did not |'
rk_walk walk-word 'verdict: CONFIRMED' '| AC-1.1 | probably | it printed |'
poke "$RK_R" record-check record/wave-01-fixture/walk-ok.md
expect_eq "RK-8 a well-formed walk record is held ok (exit 0), writing nothing" "0|yes" "$RC|$(cmp -s "$TMPROOT/s42-before" "$RK_P" && echo yes)"
for rk_c in walk-noverdict walk-twice walk-word; do
  poke "$RK_R" record-check "record/wave-01-fixture/$rk_c.md"; RK_RC1="$RC"; RK_OUT1="$OUT"
  poke "$RK_R" proof-add walk "record/wave-01-fixture/$rk_c.md"
  expect_eq "RK-$rk_c refused by both" "1|1" "$RK_RC1|$RC"
  expect_contains "RK-$rk_c b …registration's refusal holding record-check's words" "$(rk_msg "$RK_OUT1")" "$OUT"
done
# A dispatched agent may run it: it is no verb that changes the contract.
rk_wl() { bash -c '. "$1/git-argv.sh" && . "$1/walls.sh" && _wall_poker_contract_verb "$2"; printf "%s|%s" "$?" "$_WALL_POKER_VERB"' _ "${S46_LIB%/*}" "$1" 2>/dev/null; }
RK_WALL="bash $BIONIC_HOOKS_DIR/session-poker.sh record-check record/wave-01-fixture/ev-ok.md"
expect_eq "RK-9 the contract-verb reader finds a contract verb in a proof-add call, and none in a record-check call, so a dispatched agent may run it" "0|proof-add|1|" \
  "$(rk_wl "${RK_WALL/record-check/proof-add}")|$(rk_wl "$RK_WALL")"

section "§RECORD-FORM: record-check's refusal of a review names the range and the file name registration accepts (AC-29.6)"
# fails-when: the refusal names neither; the range is not the one since the last review proof; or an unbound session is given none.
git -C "$RK_R/.worktrees/01-fixture" commit -q --allow-empty -m C2 >/dev/null 2>&1
RF_C2="$(git -C "$RK_R/.worktrees/01-fixture" rev-parse HEAD)"
rk_row rk-form bionic:critic adversarial severity form-one
rk_rec form-one 'question: adversarial' 'result: pass' 'scope: piece'
rk_rec form-wrong "$RK_HEAD" 'question: adversarial' 'result: flag' 'scope: whole' 'findings: 1' 'finding: 1 S3 on lib/x.sh:1 a name is unclear'
RF_N=".bionic/docs/record/wave-01-fixture/form-one.md (the first reading), .bionic/docs/record/wave-01-fixture/form-one-<n>.md (a later reading, n from 2)"
poke "$RK_R" record-check record/wave-01-fixture/form-one.md adversarial
expect_eq "RF-1 a record with no reviewed: line is refused" "1" "$RC"
expect_contains "RF-2 …naming the range since the last review proof" "reviewed: $RK_C..$RF_C2" "$OUT"
expect_contains "RF-3 …and the names its reader's row gives" "in a record named $RF_N" "$OUT"
poke "$RK_R" record-check record/wave-01-fixture/form-wrong.md adversarial
expect_eq "RF-4 a record under a name no row gives, refused for a finding with no sentence" "1|1" \
  "$RC|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'carries no sentence: line')"
expect_contains "RF-5 …names the range and the newest reader's names too" "reviewed: $RK_C..$RF_C2 in a record named $RF_N" "$OUT"
RF_U="$(make_repo record-unbound)"; ( cd "$RF_U" && git commit -q --allow-empty -m init )
poke "$RF_U" record-check "$RK_REC/form-one.md" adversarial
expect_contains "RF-6 with no run bound the refusal gives the line's form and the rule of the name" \
  "reviewed: <first>..<last> in a record named what the reviewer's row names, or that name with -<n> before .md (n from 2)" "$OUT"

section "§THIRD-READ: a question is read in full twice; a third full reading is refused without the person's grant, and a reading from an earlier reading's head registers (AC-14.3)"
# fails-when: a confirming read is counted as a full read, the first full read is not counted, or a grant admits nothing.
TR_R="$(make_repo third-read)"; ( cd "$TR_R" && git commit -q --allow-empty -m init && git checkout -q -b wave/01-fixture )
TR_B="$(git -C "$TR_R" rev-parse HEAD)"; TR_C1="$(s57_commit "$TR_R" lib/x.sh C1)"
TR_C2="$(s57_commit "$TR_R" lib/x.sh C2)"; TR_C3="$(s57_commit "$TR_R" lib/x.sh C3)"
TR_P="$TR_R/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${TR_P%/*}" "$TR_R/.bionic/docs/record/wave-01-fixture"
fr_page "$TR_B" > "$TR_P"; bind_marker "$TR_R" "$TR_P"
TR_LOG="$(run_log "$TR_P")"; mkdir -p "${TR_LOG%/*}"; fr_open "$TR_C1" 4 5 6 > "$TR_LOG"; seal_fixture "$TR_P" "$TR_LOG"
new_roster "$TR_R"; s56_row "$(roster_of "$TR_R")" w-tr bionic:critic adversarial "$(s56_files tr-1 tr-2 tr-3 tr-4)" >> "$(roster_of "$TR_R")"
tr_read() {  # <n> <from> <to> -> RC and OUT of registering a passing reading tr-<n> of <from>..<to>
  fr_record "$2" "$3" adversarial pass piece > "$TR_R/.bionic/docs/record/wave-01-fixture/tr-$1.md"
  poke "$TR_R" proof-add review "record/wave-01-fixture/tr-$1.md" --question adversarial --reader w-tr
}
tr_proofs() { log_untag < "$TR_LOG" | /usr/bin/grep -c "evidence=record/wave-01-fixture/tr-$1.md" || :; }
tr_read 1 "$TR_B" "$TR_C1"; tr_read 2 "$TR_B" "$TR_C2"
expect_eq "TR-1 two full readings from the base, at C1 and at C2, register (exit 0)" "0|1|1" "$RC|$(tr_proofs 1)|$(tr_proofs 2)"
tr_read 3 "$TR_B" "$TR_C3"
expect_eq "TR-2 a third full reading, from the base to C3, is refused (exit 1), no proof written" "1|0" "$RC|$(tr_proofs 3)"
expect_contains "TR-2b …naming the count and the grant that admits it" "read in full 3 times" "$OUT"
tr_read 4 "$TR_C2" "$TR_C3"
expect_eq "TR-3 a reading from C2, the second reading's head, to C3 is a confirming read and registers (exit 0)" "0|1" "$RC|$(tr_proofs 4)"
printf 'run/v1|ev=raise|allowance=passes|from=0|to=1|by=person|said=approve raise passes --to 1|adds=10|at=2026-11-02T00:09:00Z\n' >> "$TR_LOG"; seal_fixture "$TR_P" "$TR_LOG"
tr_read 3 "$TR_B" "$TR_C3"
expect_eq "TR-4 with the person's grant of one pass, approve raise passes --to 1, the third full reading registers (exit 0)" "0|1" "$RC|$(tr_proofs 3)"

finish
