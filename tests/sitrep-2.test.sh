#!/bin/bash
# Tests for `hooks/session-poker.sh sitrep`, part 2: the asks' scope, the goals, the resume, the scorecard and the
# waits. The design and fixture fidelity are in tests/sitrep.test.sh's header; the world and the helpers both parts
# call are tests/sitrep.prelude.sh's.
#
#   §SCOPE
#   §GOALS
#   §REQ-GOALS-1
#   §REQ-GOALS-2
#   §REQ-GOALS-3
#   §RUN-GOAL
#   §FOR
#   §TASK-GOAL
#   §GOAL-AGREE
#   §CAP-LINE
#   §GOAL-MISS
#   §DECLARED-RED
#   §ONE-FILE
#   §DECISIONS
#   §RECAP
#   §RESUME-LINES
#   §FOLD
#   §ONCE
#   §STEPS
#   §NAMES
#   §HELD-NOTE
#   §HELD-15
#   §SCORECARD
#   §ROUNDS
#   §ASKS
#   §RED-KINDS
#   §WAIT
#   §WAIT-LINE
#   §ONE-BLOCKS
#   §FAST
#   §RECORD
# Red evidence against a mutated copy: SITREP_POKER_UNDER_TEST=/path/to/mutant.sh bash tests/sitrep-2.test.sh
# Usage: bash tests/sitrep-2.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

POKER="${SITREP_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
. "$(dirname "$0")/sitrep.prelude.sh"

section "§SCOPE: the asks are read from the named plan's register, never the session running the verb, never a session acting for no run"
SID2="9a8b7c6d-1e2f-4a3b-8c4d-5e6f7a8b9c0d"
SID3="0f1e2d3c-4b5a-4968-8778-695a4b3c2d1e"
sr_world scope "6 6 12 12"
SR_PLAN_A="$SR_PLAN"; SR_PLAN_B="$SR_REPO/.bionic/docs/plans/epic-01-fx/wave-03-fx.plan.md"
sed 's/wave-02-fx/wave-03-fx/g; s/wave\/02-fx/wave\/03-fx/g; s/9\.9\.0/9.10.0/' "$SR_PLAN_A" > "$SR_PLAN_B"
sr_bind "$SR_PLAN_A" "$SID"
sr_bind "$SR_PLAN_B" "$SID2"
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z" "$SR_PLAN_A"
sr_ask_ev "key=approve:merge|sent=-|title=approval: merge|at=2026-10-06T20:01:00Z" "$SR_PLAN_B"
sr_owed_sid "key=waive:structure|sent=-|title=waiver: structure|prompt=poker: the structure review is owed|at=2026-10-06T20:02:00Z" "$SID3"
sr_ask_keys() { sr_lines ask | while IFS= read -r l; do printf '%s %s\n' "$(sr_f "$l" key)" "$(sr_f "$l" holds)"; done | sr_join; }
sr_run "$SR_PLAN_B"
expect_eq "SC0 precondition: the other run's register is read — plan B owes its own ask, which T17 waits on" "approve:merge 4/17" "$(sr_ask_keys)"
sr_run "$SR_PLAN_A"
expect_eq "SC1 plan A owes only its own run's ask: not the other run's, not a session's acting for no run" "approve:release 4/12" "$(sr_ask_keys)"
SR_SID="$SID2" sr_run "$SR_PLAN_A"
expect_eq "SC2 …and the same when the verb runs in the other run's session: the session running it plays no part" "approve:release 4/12" "$(sr_ask_keys)"
sr_run --line "$SR_PLAN_A"
expect_eq "SC3 …the Patrol's status counts the plan's ask alone" "owed: 1" "$(printf '%s\n' "$OUT" | /usr/bin/grep -oE 'owed: [0-9]+')"

section "§GOALS: each goal of the plan's goals: line is read from what it names and has one status, met, not met or not measured"
sr_goal_st() { sr_lines goal | while IFS= read -r l; do printf '%s=%s\n' "$(sr_f "$l" name)" "$(sr_f "$l" status)"; done | sr_join; }
sr_goal_m() { sr_f "$(sr_lines goal | /usr/bin/grep -F "goal: name=$1 status=")" measure; }
sr_goals_sum() {
  sr_lines goal | while IFS= read -r l; do sr_f "$l" status; done | awk '
    { g++ } $0 == "met" { m++ } $0 == "on course" { c++ } $0 == "not measured" { k++ } $0 == "unreadable" { u++ }
    END { if (!g) { print "none declared"; exit }
          s = (m + 0) " of " g " met"; if (c) s = s "; " c " on course"; if (k) s = s "; " k " not measured yet"; if (u) s = s "; " u " with no measure the sitrep can read"; print s }'
}
sr_world goals-none "6 6 12 12"
sr_run "$SR_PLAN"
expect_eq "G0 a plan that declares no goal: none declared, and no goal: line beside it" "none declared|0" \
  "$(sr_goals_sum)|$(sr_lines goal | /usr/bin/grep -c .)"
SR_GOALS="fast landings · one-file median under 15m (landing-report --rows)
tests · whole run under 45 min at the approved head (the Step-5 run log)
handoff · a fresh session continues a no-run handoff (record/reader-test-handoff.md)
taste · the user likes the card" sr_world goals "6 6 12 12"
printf 'Gating: 9 passed, 0 failed\nWall: 3000s · work 9000s · width 4\n' > "$SR_DIR/regression-run-$SR_H.log"
sr_ev "ev=proof|kind=regression|head=$SR_H|evidence=record/wave-02-fx/regression-run-$SR_H.log|at=2026-10-06T20:00:00Z"
sr_run "$SR_PLAN"
expect_eq "G1 four goals: the one-file median of 9 min met, the 50-minute whole run not met, the record not measured yet, the measure the sitrep cannot read unreadable" \
  "fast landings=met|tests=not met|handoff=not measured|taste=unreadable|1 of 4 met; 1 not measured yet; 1 with no measure the sitrep can read" "$(sr_goal_st)|$(sr_goals_sum)"
expect_eq "G2 …each with what it read: 50 min for the whole run; a measure the sitrep cannot read says so and names the forms it reads, never a missing reader" \
  "yes|the user likes the card — the sitrep reads no measure of this form: name a record/<file>.md with a verdict: line, a <suite> §<section>, the run log, the landing report or the hand-holds count|0" \
  "$(sr_goal_m tests | /usr/bin/grep -q 'the whole run took 50 min' && echo yes)|$(sr_goal_m taste)|$(printf '%s\n' "$OUT" | /usr/bin/grep -c 'no reader')"
expect_eq "G2b the status says a goal is not measured once: one goal says it, and no goal line's measure ends in it" "1|0|yes" \
  "$(sr_lines goal | /usr/bin/grep -c ' status=not measured ')|$(sr_lines goal | /usr/bin/grep -c ' — not measured$')|$(sr_goal_m taste | /usr/bin/grep -q . && echo yes)"
printf '# reader test\n\nverdict: pass\n' > "$SR_DIR/reader-test-handoff.md"
sr_run "$SR_PLAN"
expect_eq "G3 a record that passes flips its goal to met; a clause of none is left out" "handoff=met|2 of 4 met; 1 with no measure the sitrep can read" \
  "$(sr_goal_st | tr '|' '\n' | /usr/bin/grep '^handoff=')|$(sr_goals_sum)"

sr_criteria() {
  local e a r
  { printf '\n## Test design\n\n| Requirement | Approach | Criterion | Test type | Test | Fails when |\n|---|---|---|---|---|---|\n'
    for e in "$@"; do a="${e%%:*}"; r="${a#AC-}"; printf '| REQ-%s | x | %s | hermetic | `tests/a.test.sh` | not |\n' "${r%%.*}" "$a"; done; } >> "$SR_PLAN"
  for e in "$@"; do a="${e%%:*}"
    case "${e#*:}" in discharged) sr_ev "ev=proof|kind=eval|ac=$a|head=$SR_H|rc=0|at=2026-10-06T10:00:00Z" ;;
      waived) sr_ev "ev=waiver|ac=$a|head=$SR_H|by=fixture|said=waive it|at=2026-10-06T10:00:00Z" ;; esac; done
}
# sr_themes <current> <nine statuses> -> a wave plan at step <current> with nine criteria (two of the first REQ, one each of the
# second to the fourth, two each of the fifth and sixth) and a requirements file of three themes: REQs 1-2 under the first, 3-5
# under the second, the sixth under the third. SR_REQ_AT names the file the Step-1 line points at; unset, the file is the sibling
# under specs/ by the slug.
sr_themes() {
  local cur="$1" q q2 a; shift
  q="$SR_REPO/.bionic/docs/specs/epic-01-fx/wave-02-fx.requirements.md"
  [ -z "${SR_REQ_AT:-}" ] || q="$SR_REPO/.bionic/docs/$SR_REQ_AT"
  mkdir -p "${q%/*}"
  awk -v at="${SR_REQ_AT:-}" '
    NR > 1 && /^---$/ && !fm { fm = 1; print "scale: wave" }
    /^# fixture plan$/ && at != "" { print; print "\n- Step 1: requirements: " at "; approved by fixture"; next }
    { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
  [ "$cur" = 4 ] || sr_ev "ev=step|n=$cur|at=2026-10-06T10:00:00Z"
  q2=""; for a in AC-1.1 AC-1.2 AC-2.1 AC-3.1 AC-4.1 AC-5.1 AC-5.2 AC-6.1 AC-6.2; do q2="$q2 $a:$1"; shift; done
  sr_criteria $q2
  {
    printf -- '---\nscale: wave\n---\n# fixture requirements\n\n## Goal\n\nThe fixture ships.\n'
    printf '\n## The run closes itself\n\nThe run reaches its card without a person.\n'
    printf '\n### REQ-1 — one\n\n- AC-1.1 a. Fails when: b.\n- AC-1.2 a. Fails when: b.\n\n### REQ-2 — two\n\n- AC-2.1 a. Fails when: b.\n'
    printf '\n## Rules tested where they run\n\nEvery rule is tested through the door.\n'
    printf '\n### REQ-3 — three\n\n- AC-3.1 a. Fails when: b.\n\n### REQ-4 — four\n\n- AC-4.1 a. Fails when: b.\n'
    printf '\n### REQ-5 — five\n\n- AC-5.1 a. Fails when: b.\n- AC-5.2 a. Fails when: b.\n'
    printf '\n## The pages\n\nThe pages say what the run knows.\n\n### REQ-6 — six\n\n- AC-6.1 a. Fails when: b.\n- AC-6.2 a. Fails when: b.\n'
    printf '\n## Not Doing\n\n- nothing\n'
  } > "$q"
}
SR_MIXED="discharged pending pending pending pending pending discharged discharged waived"

section "§REQ-GOALS-1: a wave plan with no goals: line reads its requirements' themes, one goal per theme, its status staged by step"
# fails-when: "none declared", or a theme with open criteria past Step 6 reads anything but not met.
sr_world rg1 "6 6 12 12"; sr_themes 4 $SR_MIXED
sr_run "$SR_PLAN"
expect_eq "RG1-1 at step 4 with rows pending: the two themes with a criterion discharged on course, the third met, in the document's order" \
  "The run closes itself=on course|Rules tested where they run=on course|The pages=met|1 of 3 met; 2 on course" \
  "$(sr_goal_st)|$(sr_goals_sum)"
expect_eq "RG1-1b …each theme with its criteria discharged and its open REQs" "1 of 3 criteria discharged — open: REQ-1, REQ-2" \
  "$(sr_goal_m 'The run closes itself')"
sr_world rg1-late "6 6 12 12"; sr_themes 7 $SR_MIXED
sr_run "$SR_PLAN"
expect_eq "RG1-2 past step 6 a theme with a pending row is not met" \
  "The run closes itself=not met|Rules tested where they run=not met|The pages=met|1 of 3 met" \
  "$(sr_goal_st)|$(sr_goals_sum)"
sr_world rg1-done "6 6 12 12"; sr_themes 7 discharged discharged discharged discharged waived discharged discharged discharged waived
sr_run "$SR_PLAN"
expect_eq "RG1-3 every row discharged or waived: every theme met" "3 of 3 met" "$(sr_goals_sum)"
# fails-when: the line names a serves: line, which no page at 15 holds. A criterion whose Eval design row names no requirement
# and whose id is no dotted one is in no theme's count; the sheet's line names the cell that maps it.
sr_world rg1-unmapped "6 6 12 12"; sr_themes 4 $SR_MIXED
sed 's/^| REQ-1 | x | AC-1\.1 |/| — | x | AC-101 |/' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_run "$SR_PLAN"; SR_UNM="$(printf '%s\n' "$OUT" | /usr/bin/grep '^not mapped: ')"
expect_contains "RG1-4 a criterion naming no requirement: the sheet's line names the Requirement cell of its Eval design row" "Requirement cell" "$SR_UNM"
expect_absent "RG1-4b …and no serves: line, which no page at 15 holds" "serves:" "$SR_UNM"
# fails-when: a criterion mapped by its dotted id draws "rows carry no serves:", or any text naming a serves cell.
sr_world rg1-byid "6 6 12 12"; sr_themes 4 $SR_MIXED
sed 's/^| REQ-1 | x | AC-1\.1 |/| — | x | AC-1.1 |/' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_run "$SR_PLAN"; SR_BYID="$(printf '%s\n' "$OUT" | /usr/bin/grep '^mapped by id: ')"
expect_eq "RG1-5 a page at 15 with a blank Requirement cell and a dotted id: the sheet's line says it is mapped by its id" \
  "15|mapped by id: 1 criteria" "$(sed -n 's/^canonical_sdlc_version: //p' "$SR_PLAN" | head -1)|$(printf '%s' "$SR_BYID" | /usr/bin/grep -o 'mapped by id: 1 criteria')"
expect_contains "RG1-5c …the line names the Requirement cell" "Requirement cell" "$SR_BYID"
expect_absent "RG1-5d …and no text of the sheet names a serves cell (RG1-5 read the sheet)" "serves" "$OUT"

section "§REQ-GOALS-2: a goals: line's measured goals follow the theme goals"
# fails-when: a measured goal is lost.
SR_GOALS="fast landings · one-file median under 15m (landing-report --rows)
handoff · a fresh session continues a no-run handoff (record/reader-test-handoff.md)" sr_world rg2 "6 6 12 12"
SR_REQ_AT=specs/epic-01-fx/named-elsewhere.requirements.md sr_themes 4 $SR_MIXED
sr_run "$SR_PLAN"
expect_eq "RG2-1 the requirements file the Step-1 line names is read: three themes, then the two measured goals" \
  "The run closes itself=on course|Rules tested where they run=on course|The pages=met|fast landings=met|handoff=not measured|2 of 5 met; 2 on course; 1 not measured yet" \
  "$(sr_goal_st)|$(sr_goals_sum)"

section "§REQ-GOALS-3: a hand-holds goal read from the landing report counts the window from the plan's approval to delivery, against its target"
# fails-when: the median reader answers, or it is not measured.
SR_GOALS="hand-holds · zero from the last landing to delivery (landing-report)" sr_world rg3 "6 6 12 12"
sr_run "$SR_PLAN"
expect_eq "RG3-1 no hand-hold since the approval: the zero target is met" "hand-holds=met" "$(sr_goal_st)"
sr_ev "ev=hand|what=stop-run|row=T8|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "RG3-2 one stop-run after the approval: not met, the reading the window's count before the run is delivered" \
  "hand-holds=not met|zero from the last landing to delivery — 1 hand-hold from the plan's approval to now: the run is not delivered" \
  "$(sr_goal_st)|$(sr_goal_m hand-holds)"

sr_goal_put() {
  printf '## Goal\n\n%b\n' "$1" > "$TMPROOT/goal.txt"
  awk -v gf="$TMPROOT/goal.txt" '/^## Tasks$/ && !d { while ((getline l < gf) > 0) print l; print ""; d = 1 } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
}
sr_goal_card() {
  printf -- '---\nscale: wave\n---\n# fx\n\n## Goal\n\n%b\n\n## Theme\n\nOpener.\n\n### REQ-1 — one\n\nThe fixture holds one requirement.\n\nprovenance: fixture\n\n- AC-1.1 a. Fails when: b.\n\n## Not Doing\n\n- nothing\n' "$1" > "$SR_REPO/g.requirements.md"
  ( cd "$SR_REPO" && env BIONIC_LINE_WIDTH=400 bash "$BIONIC_SCRIPTS_DIR/payload/scripts/card.sh" step1 g.requirements.md 2>/dev/null ) \
    | awk '/^  Purpose$/ { on = 1; next } on { sub(/^ +/, ""); print; exit }'
}

section "§RUN-GOAL: the sheet's run.goal: is the plan's Goal paragraph, as the Step-1 card prints it; a plan with no Goal prints none"
# fails-when: a plan with a Goal paragraph prints no run.goal: line, or the line differs from the paragraph; or a plan with no Goal
# prints a line or an error.
sr_world run-goal "6 6 12 12"
sr_run "$SR_PLAN"
SR_RG_NONE="$(sr_lines run.goal | /usr/bin/grep -c .)|$RC|$ERR"
SR_RG_TEXT='Ship the `fixture` so the run\nreads its own purpose.\n\nA second paragraph is not the goal.'
sr_goal_put "$SR_RG_TEXT"
sr_run "$SR_PLAN"
expect_eq "RUNG-1 a plan with a Goal paragraph prints run.goal: its first paragraph on one line, markup as the card drops it; the same plan before the Goal printed no line and no error" \
  "0|0||Ship the fixture so the run reads its own purpose." "$SR_RG_NONE|$(sr_val run.goal)"
expect_eq "RUNG-2 …and the line equals the Purpose the Step-1 card prints for that paragraph" "$(sr_goal_card "$SR_RG_TEXT")" "$(sr_val run.goal)"
expect_eq "RUNG-2b …the card's Purpose was read, not empty" "Ship the fixture so the run reads its own purpose." "$(sr_goal_card "$SR_RG_TEXT")"
expect_eq "RUNG-3 run.goal stands after run.last-landing and before the first step line" "run.last-landing|run.goal|step" \
  "$(sr_keys | tr '|' '\n' | awk '$0 == "run.last-landing" { on = 1 } on { print } $0 == "step" { exit }' | sr_join)"
expect_eq "RUNG-4 the verb's exit and stderr stay clean with the Goal in the plan" "0|" "$RC|$ERR"

section "§FOR: each theme's goal: line ends for=<the theme's opening sentence>, the fields before it as they stood"
# fails-when: a theme that opens on a sentence prints no for=, or the fields before it change.
sr_world for "6 6 12 12"; sr_themes 4 $SR_MIXED
sr_run "$SR_PLAN"
expect_eq "FOR1 each theme's line carries its opener, for= the last field, in the document's order" \
  "The run reaches its card without a person.|Every rule is tested through the door.|The pages say what the run knows." \
  "$(sr_lines goal | while IFS= read -r l; do sr_f "$l" for; done | sr_join)"
expect_eq "FOR2 the first theme's whole line: name, status and measure in their places, for= last" \
  "goal: name=The run closes itself status=on course measure=1 of 3 criteria discharged — open: REQ-1, REQ-2 for=The run reaches its card without a person." \
  "$(sr_lines goal | head -1)"
sed -i.bak -e 's/^Every rule is tested through the door\.$/Every rule is tested through the door. Nothing is read twice./' -e '/^The pages say what the run knows\.$/d' \
  "$SR_REPO/.bionic/docs/specs/epic-01-fx/wave-02-fx.requirements.md" && rm -f "$SR_REPO/.bionic/docs/specs/epic-01-fx/wave-02-fx.requirements.md.bak"
sr_run "$SR_PLAN"
expect_eq "FOR3 a theme with two opening sentences gives the first; a theme with no opener prints no for= while the others keep theirs" \
  "The run reaches its card without a person.|Every rule is tested through the door.||2" \
  "$(sr_lines goal | while IFS= read -r l; do sr_f "$l" for; done | sr_join)|$(sr_lines goal | /usr/bin/grep -c ' for=')"
expect_eq "FOR3b …and the theme with no opener keeps its name, status and measure" \
  "The pages|met|1 of 2 criteria discharged, 1 waived — none open" \
  "$(sr_f "$(sr_lines goal | tail -1)" name)|$(sr_f "$(sr_lines goal | tail -1)" status)|$(sr_f "$(sr_lines goal | tail -1)" measure)"
SR_GOALS="handoff · a fresh session continues a no-run handoff (record/reader-test-handoff.md)" sr_world for-measured "6 6 12 12"; sr_themes 4 $SR_MIXED
sr_run "$SR_PLAN"
expect_eq "FOR4 a measured goal of the goals: line carries no for= while the three themes beside it do" "3||handoff" \
  "$(sr_lines goal | /usr/bin/grep -c ' for=')|$(sr_f "$(sr_lines goal | /usr/bin/grep -F 'goal: name=handoff status=')" for)|$(sr_f "$(sr_lines goal | /usr/bin/grep -F 'goal: name=handoff status=')" name)"

section "§TASK-GOAL: at task scale the sheet reads one goal, the run, over every criterion of the matrix"
# fails-when: a task-scale sheet prints no goal: line. The matrix is the §REQ-GOALS-1 fixture's, the plan made task scale.
sr_world task-goal "6 6 12 12"; sr_themes 4 $SR_MIXED
sed -i.bak 's/^scale: wave$/scale: task/' "$SR_PLAN" && rm -f "$SR_PLAN.bak"
sr_goal_put 'The run proves the fixture. It has two halves.'
sr_run "$SR_PLAN"
expect_eq "TG1 one goal: line named the run, its measure the whole matrix's, for= the Goal's first sentence" \
  "1|goal: name=the run status=on course measure=3 of 9 criteria discharged, 1 waived — open: REQ-1, REQ-2 and 3 more for=The run proves the fixture." \
  "$(sr_lines goal | /usr/bin/grep -c .)|$(sr_lines goal)"
rm -f "$SR_REPO/.bionic/docs/specs/epic-01-fx/wave-02-fx.requirements.md"
sr_run "$SR_PLAN"
expect_eq "TG2 a task plan with no requirements file reads the same matrix: the criteria name the REQs" \
  "goal: name=the run status=on course measure=3 of 9 criteria discharged, 1 waived — open: REQ-1, REQ-2 and 3 more for=The run proves the fixture." \
  "$(sr_lines goal)"
sr_world task-goal-late "6 6 12 12"; sr_themes 7 $SR_MIXED
sed -i.bak 's/^scale: wave$/scale: task/' "$SR_PLAN" && rm -f "$SR_PLAN.bak"
sr_run "$SR_PLAN"
expect_eq "TG3 past Step 6 with a criterion open the run is not met, and with no Goal in the plan the line has no for=" \
  "1|not met|3 of 9 criteria discharged, 1 waived — open: REQ-1, REQ-2 and 3 more|" \
  "$(sr_lines goal | /usr/bin/grep -c .)|$(sr_f "$(sr_lines goal)" status)|$(sr_f "$(sr_lines goal)" measure)|$(sr_f "$(sr_lines goal)" for)"
SR_SCALE=task sr_world task-goal-none "6 6 12 12"
sr_goal_put 'The run proves the fixture.'
sr_run "$SR_PLAN"
expect_eq "TG4 a task plan with a Goal and no matrix has no criterion to read: no goal: line, the Goal still on the sheet, the verb clean" "0|The run proves the fixture.|0" \
  "$(sr_lines goal | /usr/bin/grep -c .)|$(sr_val run.goal)|$RC"

section "§GOAL-AGREE: one plan, both surfaces — the release approval card and the sheet give each goal the same status, from the one function"
# fails-when: a goal reads two ways. The plan holds all three statuses and themes past Step 6 with criteria open; the card is the
# release-approval verb's own, rendered with --preview, its goal rows read back from their mark.
SR_GOALS="fast landings · one-file median under 15m (landing-report --rows)
handoff · a fresh session continues a no-run handoff (record/reader-test-handoff.md)" sr_world goal-agree "6 6 12 12"
sr_themes 7 $SR_MIXED
sr_bind
git -C "$SR_REPO" branch -f wave/02-fx HEAD >/dev/null 2>&1   # the card renders at the working branch's head
sr_run "$SR_PLAN"
SR_GA_SHEET="$(sr_goal_st | tr '|' '\n' | sort | sr_join)"
SR_GA_CARD_OUT="$(sr_poke release-approval --preview "$SR_PLAN" 2>&1)"
sr_card_goals() {
  awk '/^Goals — / { on = 1; next } on && /^$/ { exit } on && /^[^ ]/ { print }' | while IFS= read -r l; do
    mk="${l%% *}"; rest="${l#* }"; nm="${rest%% — *}"
    case "$mk" in ✅) st=met ;; ✖*) st="not met" ;; ❔) st="not measured" ;; ⬜) st="on course" ;; *) st="unknown:$mk" ;; esac
    printf '%s=%s\n' "$nm" "$st"
  done
}
SR_GA_CARD="$(printf '%s\n' "$SR_GA_CARD_OUT" | sr_card_goals | sort | sr_join)"
expect_eq "GA0 precondition: the card renders its Goals and the sheet its goals, five each, all three statuses among them" "5|5|yes" \
  "$(printf '%s\n' "$SR_GA_CARD" | tr '|' '\n' | /usr/bin/grep -c .)|$(printf '%s\n' "$SR_GA_SHEET" | tr '|' '\n' | /usr/bin/grep -c .)|$(printf '%s\n' "$SR_GA_SHEET" | /usr/bin/grep -q '=met' && printf '%s\n' "$SR_GA_SHEET" | /usr/bin/grep -q '=not met' && printf '%s\n' "$SR_GA_SHEET" | /usr/bin/grep -q '=not measured' && echo yes)"
expect_eq "GA1 every goal reads the same on the card and on the sheet" "$SR_GA_SHEET" "$SR_GA_CARD"
expect_eq "GA2 …and the card's count of goals met is the sheet's" \
  "$(sr_goals_sum | sed 's/ met;.*//')" "$(printf '%s\n' "$SR_GA_CARD_OUT" | sed -n 's/^Goals — \([0-9]* of [0-9]*\) reached$/\1/p')"

# Two themes at step 4: Identity with eleven of its twelve criteria discharged, Cleanup with none.
sr_course_world() {
  local q a i st
  sr_world "$1" "6 6 12 12"
  q="$SR_REPO/.bionic/docs/specs/epic-01-fx/wave-02-fx.requirements.md"; mkdir -p "${q%/*}"
  awk '/^---$/ && NR > 1 && !fm { fm = 1; print "scale: wave" } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
  st=""; for a in 1 2; do for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
      st="$st AC-$a.$i:$([ "$a" = 1 ] && [ "$i" -le 11 ] && echo discharged || echo pending)"; done; done
  sr_criteria $st
  printf -- '---\nscale: wave\n---\n# fixture requirements\n\n## Goal\n\nThe fixture ships.\n\n## Identity\n\nIdentity is settled.\n\n### REQ-1 — identity\n\n- AC-1.1 a. Fails when: b.\n\n## Cleanup\n\nThe cruft goes.\n\n### REQ-2 — cleanup\n\n- AC-2.1 a. Fails when: b.\n' > "$q"
}
SR_GOALS="handoff · a fresh session continues a no-run handoff (record/reader-test-handoff.md)" sr_course_world ga-course
sr_bind
git -C "$SR_REPO" branch -f wave/02-fx HEAD >/dev/null 2>&1
sr_run "$SR_PLAN"
SR_GC_SHEET="$(sr_goal_st | tr "|" "\n" | LC_ALL=C sort | sr_join)"
SR_GC_CARD_OUT="$(sr_poke release-approval --preview "$SR_PLAN" 2>&1)"
SR_GC_CARD="$(printf "%s\n" "$SR_GC_CARD_OUT" | sr_card_goals | LC_ALL=C sort | sr_join)"
expect_eq "GA3 the theme at 11 of 12 reads on course and the one at 0 of 12 not measured, on the sheet" \
  "Cleanup=not measured|Identity=on course|handoff=not measured" "$SR_GC_SHEET"
expect_eq "GA4 …and the release card marks every goal as the sheet states it: on course has a mark of its own" "$SR_GC_SHEET" "$SR_GC_CARD"
expect_eq "GA5 …the counts are each theme's own on the sheet: 11 of 12 with REQ-1 open, 0 of 12 with REQ-2 open" \
  "11 of 12 criteria discharged — open: REQ-1|0 of 12 criteria discharged — open: REQ-2" \
  "$(sr_goal_m Identity)|$(sr_goal_m Cleanup)"
expect_eq "GA6 …and the release card's rows carry the same counts under the same names" \
  "11 of 12 criteria discharged, open: REQ-1|0 of 12 criteria discharged, open: REQ-2" \
  "$(printf '%s\n' "$SR_GC_CARD_OUT" | sed -n 's/^[^ ]* Identity — //p')|$(printf '%s\n' "$SR_GC_CARD_OUT" | sed -n 's/^[^ ]* Cleanup — //p')"
expect_eq "GA7 the on-course theme is not a goal reached: the card counts none of the three" "Goals — 0 of 3 reached" \
  "$(printf '%s\n' "$SR_GC_CARD_OUT" | /usr/bin/grep '^Goals')"

section "§CAP-LINE: the sheet carries the release check's reading of the cap on tests, the numbers the release card's Tests line prints from the same log"
# The cap's reading is the release check's own line, `test-size: <tests>/<ceiling> · room <n> — against <whose>`, read from the log
# of the plan's newest check proof by `sitrep_check_quote`; a log from before it holds `test-ratio: <tests>/<code>…`.
# fails-when: the sheet holds no line for it, holds numbers the release card does not print from the same log, keeps the old
# numbers when the log moves, counts a tree itself instead of quoting the log, or states a number when no check has run.
SR_CAP_LOG_NOTE="against the release at 0123456789ab"
sr_cap_world() {
  SR_GOALS="fast landings · one-file median under 15m (landing-report --rows)" sr_world "$1" "6 6 12 12"
  sr_bind
  git -C "$SR_REPO" branch -f wave/02-fx HEAD >/dev/null 2>&1
  SR_CAP_H="$(git -C "$SR_REPO" rev-parse HEAD)"
}
sr_cap_check() {
  printf 'head=%s rc=0\n\n%s\n' "$SR_CAP_H" "$1" > "$SR_DIR/release-check-$SR_CAP_H.log"
  sr_ev "ev=proof|kind=check|head=$SR_CAP_H|evidence=record/wave-02-fx/release-check-$SR_CAP_H.log|at=2026-10-06T20:00:00Z"
}
sr_cap_sheet() { sr_m tests.cap | sed 's/ at [0-9a-f]\{8\}$//'; }
sr_cap_card() { sr_poke release-approval --preview "$SR_PLAN" 2>&1 | sed -nE 's/^test-(size|ratio): //p'; }
sr_cap_world cap
sr_run "$SR_PLAN"; SR_CAP_NONE_SHEET="$(sr_cap_sheet)"
SR_CAP_NONE_CARD="$(sr_cap_card)"
SR_CAP_NONE_SAYS=no; [ "${SR_CAP_NONE_SHEET#not measured: }" = "$SR_CAP_NONE_SHEET" ] || SR_CAP_NONE_SAYS=yes
expect_eq "CAP-0 with no check run, the sheet says the cap is not measured in its own words and the card prints no reading" \
  "yes|" "$SR_CAP_NONE_SAYS|$SR_CAP_NONE_CARD"
sr_cap_check "test-size: 16/40 · room 24 — $SR_CAP_LOG_NOTE"
sr_run "$SR_PLAN"; SR_CAP_SHEET="$(sr_cap_sheet)"
SR_CAP_CARD="$(sr_cap_card)"
expect_eq "CAP-1 precondition: the card prints the log's reading, so the comparison below reads a number from each side" \
  "16/40 · room 24" "$SR_CAP_CARD"
expect_eq "CAP-2 the sheet's reading, limit and room are the ones the release card prints from the same log" "$SR_CAP_CARD" "$SR_CAP_SHEET"
expect_eq "CAP-3 the sheet holds the one line, naming what it measures, its unit and its source, and states the head the check ran at" \
  "1|yes|yes|yes|yes" \
  "$(sr_lines tests.cap | /usr/bin/grep -c .)|$(sr_d tests.cap | /usr/bin/grep -q 'cap on tests' && echo yes)|$(sr_d tests.cap | /usr/bin/grep -q ' · unit: ' && echo yes)|$(sr_d tests.cap | /usr/bin/grep -q ' · source: ' && echo yes)|$(sr_m tests.cap | /usr/bin/grep -q " at ${SR_CAP_H:0:8}\$" && echo yes)"
expect_eq "CAP-4 …and it moved off the not-measured line the same world read before the check ran" "no" \
  "$([ "$SR_CAP_SHEET" = "$SR_CAP_NONE_SHEET" ] && echo yes || echo no)"
sr_cap_check "release-check: test-size: 70/9 · over 61 — the landing grows it past the release at 0123456789ab"
sr_run "$SR_PLAN"; SR_CAP_SHEET2="$(sr_cap_sheet)"; SR_CAP_CARD2="$(sr_cap_card)"
expect_eq "CAP-5 a refusal's line moves the sheet and the card together, each reading the numbers and not the tail" \
  "70/9 · over 61|70/9 · over 61" "$SR_CAP_SHEET2|$SR_CAP_CARD2"
sr_cap_check "test-ratio: 7/9"
sr_run "$SR_PLAN"; SR_CAP_SHEET3="$(sr_cap_sheet)"; SR_CAP_CARD3="$(sr_cap_card)"
expect_eq "CAP-6 a log from a check before test-size holds the old test-ratio counts, and both surfaces read them" \
  "7/9|7/9" "$SR_CAP_SHEET3|$SR_CAP_CARD3"

section "§GOAL-MISS: the first landing that misses a goal makes the tick open decide:goal:<theme> on the run's register, once; it is an ask on the sheet until the goal reads met"
SR_GOALS="fast landings · one-file median under 15m (landing-report --rows)
handoff · a fresh session continues a no-run handoff (record/reader-test-handoff.md)" SR_APPROVED=none sr_tick_world goal-miss "20 20 20 20"
sr_tick
expect_eq "GM1 four 20-minute one-file landings miss the 15-minute goal: the tick opens decide:goal:fast-landings on the register, and nothing for the goal not measured" \
  "decide:goal:fast-landings" "$(/usr/bin/grep -oE '\|key=decide:goal:[^|]*\|state=open\|' <(sr_asks) 2>/dev/null | cut -d'|' -f2 | sed 's/^key=//' | sr_join)"
expect_eq "GM2 …it is owed: the tick's sitrep line counts it" "owed: 1" \
  "$(/usr/bin/grep '^poker: sitrep ' "$TMPROOT/tick.out" | /usr/bin/grep -oE 'owed: [0-9]+')"
sr_run "$SR_PLAN"
expect_eq "GM3 the sheet carries it as one ask, its title naming the goal" "decide:goal:fast-landings|Goal missed: fast landings" \
  "$(sr_lines ask | while IFS= read -r l; do sr_f "$l" key; done | sr_join)|$(sr_f "$(sr_ask decide:goal:fast-landings)" title)"
expect_eq "GM3a …a goal missed holds no task, the release or the merge: the ask reads holds=nothing and blocks=no" "nothing|no" \
  "$(sr_f "$(sr_ask decide:goal:fast-landings)" holds)|$(sr_f "$(sr_ask decide:goal:fast-landings)" blocks)"
sed -i.bak 's/one-file median under 15m/one-file median under 30m/' "$SR_PLAN" && rm -f "$SR_PLAN.bak"
printf '# reader test\n\nverdict: pass\n' > "$SR_DIR/reader-test-handoff.md"
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
sr_run "$SR_PLAN"
expect_eq "GM3b both goals met while the decision is still open: the sheet drops it and keeps the approval, with nothing on stderr" \
  "approve:release|" "$(sr_lines ask | while IFS= read -r l; do sr_f "$l" key; done | sr_join)|$ERR"
SR_AT=$((SR_NOW + 60)) sr_tick
expect_eq "GM4 the goal now met: the tick closes its open decision, and the item stays on the register closed" "1|0" \
  "$(/usr/bin/grep -c '|key=decide:goal:fast-landings|state=closed|' <(sr_asks))|$(/usr/bin/grep -c '|key=decide:goal:fast-landings|state=open|' <(sr_asks))"

section "§DECLARED-RED: a goal missed by a red the plan itself declares opens no decide:goal:; any other miss still does"
# fails-when: the ask opens for a declared red, or a miss the plan did not declare opens none. Three suite goals read red from the
# run's log: one under a debt a Lands-red: landing admitted, one with no debt, one whose debt a void cancelled; the sheet reads all
# three as not met.
SR_GOALS="declared · the declared suite stays green (decl.test.sh §A)
plain · the plain suite stays green (plain.test.sh §A)
voided · the voided suite stays green (void.test.sh §A)" SR_APPROVED=none sr_tick_world declared-red "20 20 20 20"
for sr_s in decl plain void; do
  sr_ev "ev=verdict|row=T9|commit=$SR_C1|suite=$sr_s.test.sh|result=red|log=/rec/$sr_s.log|at=2026-10-06T21:00:00Z"
done
sr_ev "ev=admitted|id=7.1|row=T9|branch=wt/02-T9|head=$SR_C1|suite=decl.test.sh|token=ext:fixture|at=2026-10-06T21:00:00Z"
sr_ev "ev=admitted|id=7.2|row=T9|branch=wt/02-T9|head=$SR_C1|suite=void.test.sh|token=ext:fixture|at=2026-10-06T21:00:00Z"
sr_ev "ev=void|id=7.2|branch=wt/02-T9|why=publish-failed|at=2026-10-06T21:30:00Z"
sr_run "$SR_PLAN"
expect_eq "DR0 precondition: the sheet reads all three suite goals not met, each from its red verdict" "declared=not met|plain=not met|voided=not met" "$(sr_goal_st)"
sr_tick
expect_eq "DR1 the tick opens decide:goal: for the plain miss and the voided debt's, and none for the declared red" \
  "decide:goal:plain|decide:goal:voided" "$(/usr/bin/grep -oE '\|key=decide:goal:[^|]*\|state=open\|' <(sr_asks) 2>/dev/null | cut -d'|' -f2 | sed 's/^key=//' | sr_join)"
expect_eq "DR2 …and it says only the two it opened" "2|0" \
  "$(/usr/bin/grep -c '^poker: GOAL .* missed' "$TMPROOT/tick.out")|$(/usr/bin/grep -c '^poker: GOAL declared' "$TMPROOT/tick.out")"

section "§ONE-FILE: the one-file goal reads the one-file landings only; a landing of more files moves it not"
SR_FORECAST=200h SR_GOALS="fast landings · one-file median under 5m (landing-report --rows)" sr_world one-file "90 90 10 10"
for sr_i in 1 2; do sr_set "T$sr_i" files "lib/t1.sh, lib/x.sh"; done
sr_run "$SR_PLAN"
expect_eq "OF1 two 90-minute landings of two files and two 10-minute one-file landings: the goal reads 10 min against its 5-minute target" \
  "fast landings=not met|yes" "$(sr_goal_st)|$(sr_goal_m 'fast landings' | /usr/bin/grep -q 'median is 10 min over 2 landings' && echo yes)"

section "§DECISIONS: a decision put and not ruled is an ask on the sheet, owed once; ruled, it is gone while the reviews stay"
sr_world decisions "6 6 12 12"
sr_bind
sr_ev "ev=decision|entry=Δ0|d=D19|verb=put|by=orchestrator|title=the regression rule the judge holds|wait=Answered now or in an hour.|at=2026-10-20T13:44:00Z"
sr_reviews
sr_run "$SR_PLAN"
expect_eq "DE1 one put with no ruling: one ask, its number and title, what it holds and when it was put" \
  "decide:D19|D19 · the regression rule the judge holds|nothing|6:44 AM" \
  "$(for f in key title holds raised; do sr_f "$(sr_lines ask)" "$f"; done | sr_join)"
expect_eq "DE1b …holding nothing, it blocks nothing: blocks=no" "no" "$(sr_f "$(sr_lines ask)" blocks)"
sr_run --line "$SR_PLAN"
expect_eq "DE2 …the Patrol's status counts it" "owed: 1" "$(printf '%s\n' "$OUT" | /usr/bin/grep -oE 'owed: [0-9]+')"
sr_ask_ev "key=decide:D19|sent=-|title=reply to D19|at=2026-10-06T20:30:00Z"
sr_ask_ev "key=hold:merge|sent=-|title=held merge: D19 unruled|at=2026-10-06T21:00:00Z"
sr_run "$SR_PLAN"
expect_eq "DE2b the decision is still one ask, now holding the merge a held merge names it in, raised when its ask was opened" \
  "decide:D19|the merge|1:30 PM|hold:merge" \
  "$(sr_f "$(sr_ask decide:D19)" key)|$(sr_f "$(sr_ask decide:D19)" holds)|$(sr_f "$(sr_ask decide:D19)" raised)|$(sr_f "$(sr_ask hold:merge)" key)"
expect_eq "DE2c …and holding the merge, it blocks: blocks=yes" "yes" "$(sr_f "$(sr_ask decide:D19)" blocks)"
sr_ev "ev=decision|entry=Δ1|d=D19|verb=ruled|said=2|by=Chris Lehman|title=the regression rule the judge holds|at=2026-10-20T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "DE3 the same decision ruled: no ask for it though its own ask is not yet closed, the held merge still one, both reviews still print" \
  "0|1|2" \
  "$(sr_lines ask | /usr/bin/grep -c 'key=decide:D19 ')|$(sr_lines ask | /usr/bin/grep -c 'key=hold:merge ')|$(sr_lines review | /usr/bin/grep -c .)"

# fails-when: `decisions --all` reads another run's log with `cat`, so a ruling written by hand there shows as a ruling; D22's
# ruling is the control, written by the tool's own writer in the same log.
SR_PLAN_X="$SR_REPO/.bionic/docs/plans/epic-01-fx/wave-04-hx.plan.md"; SR_REC_X="$SR_REPO/.bionic/docs/record/wave-04-hx/run.log"
sed 's/wave-02-fx/wave-04-hx/g; s/wave\/02-fx/wave\/04-hx/g' "$SR_PLAN" > "$SR_PLAN_X"; mkdir -p "${SR_REC_X%/*}"
printf 'run/v1|ev=decision|entry=Δ0|d=D22|verb=put|by=orchestrator|title=the sealed one|wait=Answered now.|at=2026-10-20T15:00:00Z\nrun/v1|ev=decision|entry=Δ1|d=D22|verb=ruled|said=1|by=Chris Lehman|title=the sealed one|at=2026-10-20T15:01:00Z\n' > "$SR_REC_X"
seal_fixture "$SR_PLAN_X" "$SR_REC_X"
printf 'run/v1|ev=decision|entry=Δ2|d=D23|verb=ruled|said=1|by=Intruder|title=the hand one|at=2026-10-20T15:02:00Z\n' >> "$SR_REC_X"
sr_poke decisions --all > "$TMPROOT/de.out" 2>&1
expect_eq "DE4 another run's ruling the tool wrote shows and one written by hand there does not" "1|0" \
  "$(/usr/bin/grep -c 'wave-04-hx D22 · "1" · Chris Lehman' "$TMPROOT/de.out")|$(/usr/bin/grep -c 'D23' "$TMPROOT/de.out")"

section "§RECAP: the resume recap carries the run's status line and one line per open ask, from the sheet's own facts"
# fails-when: the recap lacks the run line, or an open ask.
sr_handoff() {
  SR_HF="$SR_REPO/.bionic/handoffs/handoff.md"; mkdir -p "${SR_HF%/*}"
  printf 'bionic-handoff/v1\nresume point: Step 4, the build in flight\nwritten: 2026-10-06 2:00 PM PDT\nplan: %s\nworking branch: wave/02-fx\n' \
    "${SR_PLAN#"$SR_REPO"/}" > "$SR_HF"
}
sr_recap() {
  sr_poke resume "$SR_HF" > "$TMPROOT/rs.out" 2> "$TMPROOT/rs.err"; RC=$?
  RECAP="$(cat "$SR_DIR/resume-recap.md" 2>/dev/null)"
}
sr_world recap "6 6 12 12"
sr_bind
sr_ledger_put D21 "the gate the judge holds" "$SR_D_WAIT"
sr_reviews
sr_handoff
sr_recap
expect_eq "RC1 resume exits 0 and the recap names the open decision on its open: line, and no open: none" \
  "0|open: D21 — the gate the judge holds: reply with the option number. $SR_D_WAIT|0" \
  "$RC|$(printf '%s\n' "$RECAP" | /usr/bin/grep '^open: D21 ')|$(printf '%s\n' "$RECAP" | /usr/bin/grep -c '^open: none')"
expect_eq "RC2 …the run's status line, and the decision as an ask with what it holds" "yes|ask: D21 · the gate the judge holds — holds nothing" \
  "$(printf '%s\n' "$RECAP" | /usr/bin/grep -qE '^run: 4 of 17 tasks · owed: [0-9]+ on you · [0-9]+ on events · close [0-9]{1,2}:[0-9]{2} [AP]M$' && echo yes)|$(printf '%s\n' "$RECAP" | /usr/bin/grep '^ask: D21 ')"
sr_ev "ev=decision|entry=Δ1|d=D21|verb=ruled|said=1|by=Chris Lehman|title=the gate the judge holds|at=2026-10-06T21:00:00Z"
sr_recap
expect_eq "RC3 the decision ruled: no open: and no ask: line names it while the tick's approvals still read open, and the recap lists it settled" \
  "0|0|2|settled: D21 · \"1\" · Chris Lehman 2026-10-06 · the gate the judge holds" \
  "$(printf '%s\n' "$RECAP" | /usr/bin/grep -c '^open: .*D21')|$(printf '%s\n' "$RECAP" | /usr/bin/grep -c '^ask: .*D21')|$(printf '%s\n' "$RECAP" | /usr/bin/grep -c '^ask: approval: ')|$(printf '%s\n' "$RECAP" | /usr/bin/grep '^settled: D21')"

section "§RESUME-LINES: a resume says each step to the terminal as the step starts, before the step's own lines reach the recap"
# The terminal is appended to the recap's own path, so its lines and the recap's land in one file in the order written.
# fails-when: a step's line comes after its first line, a step goes unsaid, the lines reach the recap, or the lines arrive out of order.
sr_recap
RL_TERM="$(/usr/bin/grep -c '^poker: resume — step: ' "$TMPROOT/rs.out")"
RL_REC="$(printf '%s\n' "$RECAP" | /usr/bin/grep -c 'resume — step: ')"
RL_F="$SR_DIR/resume-recap.md"; : > "$RL_F"; sr_poke resume "$SR_HF" >> "$RL_F" 2>/dev/null
rl_at() { awk -v p="$1" 'index($0, p) == 1 { print NR; exit }' "$RL_F"; }
RL_PREV=0; RL_GOT=""; RL_WANT=""; RL_N=0
while IFS=$'\t' read -r RL_NAME RL_PFX; do
  RL_OWN="$(rl_at "$RL_PFX")"; RL_SAID="$(rl_at "poker: resume — step: $RL_NAME")"
  RL_N=$((RL_N + 1)); RL_WANT="$RL_WANT $RL_NAME:said-before"
  if [ -n "$RL_OWN" ] && [ -n "$RL_SAID" ] && [ "$RL_SAID" -lt "$RL_OWN" ] && [ "$RL_SAID" -gt "$RL_PREV" ]; then RL_GOT="$RL_GOT $RL_NAME:said-before"
  else RL_GOT="$RL_GOT $RL_NAME:${RL_SAID:-unsaid}/${RL_OWN:-no-lines}"; fi
  [ -z "$RL_SAID" ] || RL_PREV="$RL_SAID"
done <<EOT
bind	poker: bound
adopt	poker-adopt/v1|
task list	task-list: 0:
recap	settled:
step file	step-file:
tick	poker: sitrep
EOT
expect_eq "RL1 each step's line is on the terminal before its first line in the recap and after the step before it" "$RL_WANT" "$RL_GOT"
expect_eq "RL2 …the terminal got one line a step and the recap the verb keeps got none" "$RL_N|0" "$RL_TERM|$RL_REC"

section "§FOLD: a fold that fails is no fact: the sheet prints none and exits 2, the line and the recap say the status could not be read, and nothing is held"
SR_ST="$TMPROOT/stand"; mkdir -p "$SR_ST/payload/scripts"; cp -R "$BIONIC_HOOKS_DIR" "$SR_ST/hooks"; cp -R "${SR_OWED_LIB%/*}" "$SR_ST/payload/scripts/lib"; echo 'reader_facts() { return 128; }' >> "$SR_ST/payload/scripts/lib/reader.sh"
sr_fd() { printf '%s %s %s' "$RC" "$(printf '%s\n' "$OUT" | grep -cE "$1")" "$(printf '%s\n%s\n' "$OUT" "$ERR" | grep -c 'could not be read')"; }
sr_run --line "$SR_PLAN"; SR_F="$(sr_fd '^4 of 17 tasks ')"; POKER="$SR_ST/hooks/session-poker.sh" sr_run --line "$SR_PLAN"
expect_eq "FD1 the reader exiting 128, a refused fork's exit: the line form says the status could not be read and prints no count, exit 2; whole, its count" "0 1 0|2 0 1" "$SR_F|$(sr_fd '^4 of 17 tasks ')"
sr_recap; SR_F="$(OUT="$RECAP" ERR= sr_fd '^run: 4 of 17 tasks ')"; POKER="$SR_ST/hooks/session-poker.sh" sr_recap
expect_eq "FD2 …the resume stops at its bind, the recap naming the run's state that could not be read; whole, the count" "0 1 0|1 0 1|1" \
  "$SR_F|$(OUT="$RECAP" ERR= sr_fd '^run: 4 of 17 tasks ')|$(printf '%s\n' "$RECAP" | grep -c "REFUSED — the run's state could not be read (its facts did not fold)")"
sr_run "$SR_PLAN"; SR_S0="$OUT"; SR_F="$(sr_fd '^run\.step: ')"; POKER="$SR_ST/hooks/session-poker.sh" sr_run "$SR_PLAN"
expect_eq "FD3 …the sheet prints no fact and one line that the run's facts could not be read, exit 2; whole, run.step and exit 0" "0 1 0|2 0 1|" "$SR_F|$(sr_fd '^run\.step: ')|$OUT"
sr_run "$SR_PLAN"; expect_eq "FD4 …and the next sheet, the reader whole, is the whole sheet before it: nothing of the failed fold was held" "$SR_S0" "$OUT"
section "§ONCE: a decision a row waits on is owed once, not as the tick's approval item and the ledger's decision both"
# The real tick opens the item for the row's approval read; the real approve verb closes it. fails-when: the sheet
# carries the decision twice, or the recap names it on two lines.
SR_D_ROW="$(sr_row T20 "Decision-gated row · complexity: standard" approval:D21 30 pending)"
sr_tick_world once "6 6 12 12"
awk -v r="$SR_D_ROW" '{ print } /^\| T17 \|/ { print r }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_ledger_put D21 "the gate the judge holds" "Answered in an hour rather than now, T20 starts an hour later and the predicted close holds: it is off the longest chain."
sr_tick
expect_eq "ON0 precondition: the tick says T20 waits on approval:D21 and opens an item for it on the register" "yes|1" \
  "$(/usr/bin/grep -q '^poker: WAIT T20 — approval:D21$' "$TMPROOT/tick.out" && echo yes)|$(/usr/bin/grep -cE '\|key=[a-z]+:D21\|state=open\|' <(sr_asks))"
sr_run "$SR_PLAN"
expect_eq "ON1 the sheet carries the decision once, beside the two approvals the tick opened, holding the row by its card label (step 4, id 20)" \
  "approve:release|approve:merge|decide:D21|4/20" \
  "$(sr_lines ask | while IFS= read -r l; do sr_f "$l" key; done | sr_join)|$(sr_f "$(sr_ask decide:D21)" holds)"
expect_eq "ON2 …and the row waiting on it is held on you" "held|waits on your approval of D21" \
  "$(sr_f "$(sr_task T20)" state)|$(sr_f "$(sr_task T20)" note)"
sr_handoff
sr_recap
expect_eq "ON3 the recap names D21 on one open: line and owes no second approval line for it" "1|0" \
  "$(printf '%s\n' "$RECAP" | /usr/bin/grep -c '^open: .*D21')|$(printf '%s\n' "$RECAP" | /usr/bin/grep -c '^owned-by-user: approval:D21')"
sr_typed 1; sr_poke approve D21 "1" >/dev/null 2>&1
expect_eq "ON4 the approve verb closes the tick's item: nothing for D21 is left open on the register" "0" \
  "$(/usr/bin/grep -cE '\|key=[a-z]+:D21\|state=open\|' <(sr_asks))"

section "§STEPS: a step past current: with a landed or active task is running; a pending task alone does not make it so"
# fails-when: a plan at current: 5 with an active step-7 task reads step 7 pending, or a pending one reads it running.
sr_step() { sr_lines step | /usr/bin/grep -E "^step: n=$1 " | while IFS= read -r l; do printf '%s %s\n' "$(sr_f "$l" state)" "$(sr_f "$l" tasks)"; done; }
sr_world title-ahead "6 6 12 12"
sed -i.bak -e 's/^| T7 | 4 | build |/| T7 | 7 | build |/' "$SR_PLAN" && rm -f "$SR_PLAN.bak"; sr_ev "ev=step|n=5|at=2026-10-06T12:00:00Z"
sr_run "$SR_PLAN"
expect_eq "TI1 current: 5 with T7 active at step 7: step 4 done, 5 running, 7 running with its one task, 6 pending" \
  "5|done 16|running 0|pending 0|running 1" "$(sr_val run.step)|$(sr_step 4)|$(sr_step 5)|$(sr_step 6)|$(sr_step 7)"
sr_world title-pending "6 6 12 12"
sed -i.bak -e 's/^| T9 | 4 | build |/| T9 | 7 | build |/' "$SR_PLAN" && rm -f "$SR_PLAN.bak"; sr_ev "ev=step|n=5|at=2026-10-06T12:00:00Z"
sr_run "$SR_PLAN"
expect_eq "TI2 a pending task at step 7 is not work at step 7" "pending 1" "$(sr_step 7)"

section "§NAMES: every task has one line, its description its title as the plan card prints it, whole; its note says its state in a few words"
sr_cell() { awk -v id=" $1 " -v t="$2" -F'|' 'BEGIN { OFS = "|" } $2 == id && NF > 9 { $5 = " " t " " } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"; }
SR_LONG300="$(awk 'BEGIN { for (i = 1; length(s) < 300; i++) s = s (i > 1 ? " " : "") "wordnumber" i; print substr(s, 1, 300) }')"
sr_world names "6 6 12 12"
sr_set T10 deps "T5, T6, T7"
sr_cell T1 "$SR_LONG300"
sr_cell T13 "Alpha one (the aside). And the rest"
sr_cell T14 "Beta two: its colon. And the rest"
sr_cell T15 "Gamma three. And the rest"
sr_cell T16 "Delta four · and the rest"
sr_ev "ev=ready|row=T6|name=w-T6|commit=$SR_C1|branch=wt/02-T6|tree=$SR_REPO/.worktrees/02-T6|suites=a.test.sh|debt=-|carrier=1:x|at=2026-10-06T13:30:00Z"
sr_ev "ev=verdict|row=T7|commit=$SR_C1|suite=a.test.sh|result=red|log=/rec/T7.log|at=2026-10-06T14:00:00Z"
sr_run "$SR_PLAN"
expect_eq "NM1 a 300-character cell with no delimiter is the whole description, on the one line" "yes|1" \
  "$([ "$(sr_f "$(sr_task T1)" desc)" = "$SR_LONG300" ] && echo yes)|$(sr_lines task | /usr/bin/grep -c '^task: id=T1 ')"
expect_eq "NM2 the description is the title: a period ends it before a space and a capital, else the first \" · \" does, keeping a paren or a colon before it, and the rest of the cell never prints" \
  "Alpha one (the aside)|Beta two: its colon|Gamma three|Delta four|0" \
  "$(for t in T13 T14 T15 T16; do sr_f "$(sr_task "$t")" desc; done | sr_join)|$(printf '%s\n' "$OUT" | /usr/bin/grep -ci 'and the rest')"
expect_eq "NM3 the note of each kind: done a time, next on the line, queued behind, building, red, waiting on each of three, waiting on one, none" \
  "T1 landed 3:06 AM|T8 next on the line|T6 queued behind 4/8|T5 building|T7 red|T10 waits on 4/5, 4/6 and 4/7|T9 waits on 4/8|T11 -" \
  "$(for t in T1 T8 T6 T5 T7 T10 T9 T11; do printf '%s %s\n' "$t" "$(sr_f "$(sr_task "$t")" note)"; done | sr_join)"
SR_EXTRA=23 sr_world names-forty "6 6 12 12"
sr_run "$SR_PLAN"
expect_eq "NM4 a 40-task plan: ten step lines, forty task lines, every id once" "4 tasks, 120 of 1290 min, 9%|10|40|40" \
  "$(sr_m work.landed)|$(sr_lines step | /usr/bin/grep -c .)|$(sr_lines task | /usr/bin/grep -c .)|$(sr_tasks_f id | sort -u | /usr/bin/grep -c .)"

section "§HELD-NOTE: a task held on you says what it waits on, whether it is building or not yet started"
# fails-when: a task that has started and reads an approval still owed says building.
sr_world heldnote "6 6 12 12"
sr_bind
sr_ev "ev=decision|entry=Δ0|d=D1|verb=put|by=orchestrator|title=the stop rule|wait=Answered now or in an hour.|at=2026-10-20T13:44:00Z"
sr_ev "ev=decision|entry=Δ1|d=D2|verb=put|by=orchestrator|title=the second rule|wait=Answered now or in an hour.|at=2026-10-20T13:45:00Z"
awk -v a="$(sr_row T5 "Row 5 body · complexity: standard" approval:D1 30 active)" -v b="$(sr_row T6 "Row 6 body · complexity: standard" "approval:D1, approval:D2" 30 active)" \
  '/^\| T5 \|/ { print a; next } /^\| T6 \|/ { print b; next } { print }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
sr_run "$SR_PLAN"
expect_eq "HN1 precondition: both decisions are owed on the sheet" "decide:D1|decide:D2" \
  "$(sr_lines ask | while IFS= read -r l; do sr_f "$l" key; done | sr_join)"
expect_eq "HN2 a started task reading an approval still owed is held, and its note names the approval, not building" \
  "held|waits on your approval of D1" "$(sr_f "$(sr_task T5)" state)|$(sr_f "$(sr_task T5)" note)"
expect_eq "HN2b …reading two, it names both" "held|waits on your approval of D1 and your approval of D2" \
  "$(sr_f "$(sr_task T6)" state)|$(sr_f "$(sr_task T6)" note)"
expect_eq "HN2c …a started task reading nothing owed is still running and building (HN2 read the same sheet)" "running|building" \
  "$(sr_f "$(sr_task T7)" state)|$(sr_f "$(sr_task T7)" note)"

section "§HELD-15: a nine-cell row at 15 waits on an approval through its deps, and the sheet reads that wait as it reads a reads cell's"
# fails-when: a launched row waiting on an owed decision reads running; an open approval's ask holds nothing; an approval's minutes
# go uncounted. The plan is plan_fixture's page at 15 (nine cells, each wait in its deps, the launch in the log).
sr_world held15 "6 6 12 12"
plan_fixture "$SR_PLAN" wave "| T1 | 4 | build | the held build | implementor | approval:D7 | — | 30 | REQ-1 | lib/a.sh | — | — | active |" \
  "| T2 | 8 | integrate | the merge, held on the release | — | approval:release | — | 30 | REQ-1 | — | — | — | pending |" \
  "| T3 | 4 | build | waits on the design | — | approval:design | — | 30 | REQ-1 | lib/c.sh | — | — | pending |" > /dev/null
sr_bind
sr_ev "ev=decision|entry=Δ0|d=D7|verb=put|by=orchestrator|title=the rule|wait=Answered now or in an hour.|at=2026-10-06T12:00:00Z"
sr_ask_ev "key=approve:design|sent=-|title=approval: design|at=2026-10-06T13:00:00Z"; sr_ask_ev "key=approve:design|reply=approve|at=2026-10-06T14:00:00Z"
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T13:30:00Z"
sr_run "$SR_PLAN"
expect_eq "H15-1 a launched row waiting on D7 through its deps is held, its note naming the approval" "held|waits on your approval of D7" \
  "$(sr_f "$(sr_task T1)" state)|$(sr_f "$(sr_task T1)" note)"
expect_eq "H15-2 …the release approval's ask holds the integrate task that waits on it, by its label, and blocks" "8/2|yes" \
  "$(sr_f "$(sr_ask approve:release)" holds)|$(sr_f "$(sr_ask approve:release)" blocks)"
expect_eq "H15-3 …and the minutes waiting on you count the decision and both approvals, each overlap once" \
  "600 min: decide:D7, approve:design and approve:release" \
  "$(sr_m waste.waiting-on-you)"

section "§SCORECARD: the scorecard's last three lines are the sheet's pace, correctness and waste; its landing target is LINE_LANDING_BAR in lib/line.sh"
SR_FORECAST=240h SR_EXTRA=22 sr_world scorecard "6 6 12 12"
SR_AT=$((SR_NOW - 3600)) sr_run "$SR_PLAN"
SR_SC="$(SR_AT=$((SR_NOW - 3600)) sr_poke landing-report --scorecard "$SR_PLAN" 2>/dev/null)"
expect_eq "SCO1 the scorecard's widest landing prints against target < 15, the landing bar" \
  "widest landing ready→landed: T3 12.0 min · target < 15" "$(printf '%s\n' "$SR_SC" | /usr/bin/grep '^widest landing ')"
expect_eq "SCO2 …and its last three lines are the sheet's pace, correctness and waste measurements, eight lines in all" \
  "pace: $(sr_m pace.work-landed) of the live work's sized minutes landed, in $(sr_m pace.time-used) of the forecast time|correctness: suites run $(sr_m tests.suites-run); whole run $(sr_m tests.whole-run); reviews $(sr_m reviews); $(sr_m findings.open) open findings|waste: dropped $(sr_m waste.dropped); $(sr_m waste.runs-discarded) suite runs discarded; $(sr_m waste.ready-unstarted) ready and unstarted; $(sr_m waste.waiting-on-you) waiting on you; failed commands $(sr_m waste.failed-commands)|8" \
  "$(printf '%s\n' "$SR_SC" | tail -3 | sr_join)|$(printf '%s\n' "$SR_SC" | /usr/bin/grep -c .)"
printf 'run/v1|ev=approval|key=merge|by=fixture|said=1|at=2026-10-06T14:00:00Z\n' >> "$SR_DIR/run.log"; sr_launch T9 14:04:30
expect_eq "SCO4 a merge approved in the log alone, no state line, starts the agent minutes: a launch 4.5 min after it reads 5" \
  "agent minutes after the final reply: 5 · target 0" "$(SR_AT=$((SR_NOW - 3600)) sr_poke landing-report --scorecard "$SR_PLAN" 2>/dev/null | /usr/bin/grep '^agent minutes ')"
# One constant: a mutant tree whose lib/line.sh sets the bar to 25 moves the scorecard's target.
SR_MUT="$TMPROOT/mut"; mkdir -p "$SR_MUT/payload"
cp -R "$BIONIC_HOOKS_DIR" "$SR_MUT/hooks" && cp -R "$BIONIC_HOOKS_DIR/../payload/scripts" "$SR_MUT/payload/scripts"
sed 's/^LINE_LANDING_BAR=15$/LINE_LANDING_BAR=25/' "$BIONIC_HOOKS_DIR/../payload/scripts/lib/line.sh" > "$SR_MUT/payload/scripts/lib/line.sh"
sr_world bar-plant-mut "20 20 20 20"
SR_MUT_SC="$(sr_poke_with "$SR_MUT/hooks/session-poker.sh" landing-report --scorecard "$SR_PLAN")"
expect_eq "SCO3 a mutant bar of 25 moves the scorecard's target" \
  "widest landing ready→landed: T1 20.0 min · target < 25" "$(printf '%s\n' "$SR_MUT_SC" | /usr/bin/grep '^widest landing ')"

section "§ROUNDS: the scorecard's stops and wait are the register's rounds put after the plan's approval, every round counted"
# A stop is a step card, release card or decision round opened after approved-by:; the wait sums those rounds' at= less opened= (now
# for an open one).
# fails-when: the numbers come from approved: lines or release pages, a re-put counts once, or a round before the
# approval counts (RD-1); an open round counts no wait (RD-2); the approval leaves the Step-3 ask open (RD-0).
SR_RLIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
sr_r_open() {
  BIONIC_NOW_EPOCH="$1" OWED_ROOT="$SR_REPO" OWED_SID="$SID" OWED_PLAN="$SR_PLAN" \
    bash -c '. "$1/run.sh" && . "$1/owed.sh" && owed_open "$2" "approval: $2" "Reply approved."' _ "$SR_RLIB" "$2"
}
sr_r_put() { SR_AT="$1" sr_poke decisions put "$2" "the decision $2" >/dev/null 2>&1; }
sr_r_rule() { SR_AT="$1" sr_poke decisions rule "$2" --own 'the frame rules it' >/dev/null 2>&1; }
sr_r_card() {
  SR_AT="$1" sr_poke landing-report --scorecard "$SR_PLAN" 2>/dev/null | /usr/bin/grep -E '^human( stops|-wait)' | sr_join
}
sr_r_want() { printf 'human stops (autonomous half): %s · target 1|human-wait minutes: %s · no target (the user'"'"'s)' "$1" "$2"; }
SR_APPROVED=none sr_world rounds "6 6 12 12"
git -C "$SR_REPO" config user.name "Dana Fixture"; sr_bind
SR_T="$CLAUDE_CONFIG_DIR/projects/$(cd "$SR_REPO" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')/$SID.jsonl"; mkdir -p "${SR_T%/*}"; : > "$SR_REPO/.bionic/tmp/loaded-$SID.state"
jq -nc '{type:"user",isSidechain:false,userType:"external",message:{role:"user",content:"carry on"}}' > "$SR_T"; sr_typed approved 1
sr_r_open $((SR_E0 - 10800)) approve:step3
sr_r_put $((SR_E0 - 7200)) D9; sr_r_rule $((SR_E0 - 5400)) D9; sr_r_put $((SR_E0 - 3600)) D9; sr_r_rule $((SR_E0 - 1800)) D9   # before
SR_AT=$SR_E0 sr_poke approve plan 'approved' >/dev/null 2>&1
expect_eq "RD-0 precondition: approve plan appended its approval at 10:00Z and closed the Step-3 card's ask at that instant" \
  "key=step3|by=Dana Fixture|2026-10-06T10:00:00Z|2026-10-06T10:00:00Z" \
  "$(sed -n 's/^run\/v1|ev=approval|\(key=step3|by=[^|]*\)|.*|at=\([^|]*\)$/\1|\2/p' "$SR_DIR/run.log")|$(sed -n 's/^run\/v1|ev=ask|key=approve:step3|state=closed|by=[^|]*|at=\([^|]*\)|.*/\1/p' <(sr_asks))"
sr_r_put $((SR_E0 + 600)) D1;    sr_r_rule $((SR_E0 + 1200)) D1     # 10 min
sr_r_put $((SR_E0 + 3600)) D2;   sr_r_rule $((SR_E0 + 5400)) D2     # 30 min
sr_r_put $((SR_E0 + 7200)) D2;   sr_r_rule $((SR_E0 + 8100)) D2     # 15 min, the same decision put again
sr_r_put $((SR_E0 + 48960)) D3;  sr_r_rule $((SR_E0 + 77520)) D3    # 23:36Z to 07:32Z, 476 min
sr_r_open $((SR_E0 + 79200)) approve:release
SR_AT=$((SR_E0 + 79500)) sr_poke approve release '1' >/dev/null 2>&1   # 5 min
expect_eq "RD-1 two rounds of D9 before the approval count none; after it four decision rounds and the release card: 5 stops, 10 + 30 + 15 + 476 + 5 minutes" \
  "2|2|0|$(sr_r_want 5 536)" \
  "$(/usr/bin/grep -c '|key=decide:D9|state=closed|' <(sr_asks) | tr -d ' ')|$(/usr/bin/grep -c '|key=decide:D2|state=closed|' <(sr_asks) | tr -d ' ')|$(/usr/bin/grep -c '|state=open|' <(sr_asks) | tr -d ' ')|$(sr_r_card $((SR_E0 + 82800)))"
sr_r_put $((SR_E0 + 81000)) D4
expect_eq "RD-2 a round still open is a stop, its wait running to now" "$(sr_r_want 6 566)" "$(sr_r_card $((SR_E0 + 82800)))"
sr_r_open $((SR_E0 + 82000)) approve:merge-unproved; sr_r_open $((SR_E0 + 82100)) waive:evidence; sr_r_open $((SR_E0 + 82200)) ruling:r1
BIONIC_NOW_EPOCH=$((SR_E0 + 82300)) OWED_ROOT="$SR_REPO" OWED_SID="$SID" OWED_PLAN="$SR_PLAN" \
  bash -c '. "$1/run.sh" && . "$1/owed.sh" && owed_close "$2" person' _ "$SR_RLIB" waive:evidence
SR_AT=$((SR_E0 + 82800)) sr_run "$SR_PLAN"
expect_eq "RD-3 AC-23.1 AC-23.2 the named approval, an answered waiver and a ruling each count, and the scorecard and the sheet print the one number (9), and the landing prints it too" \
  "9 · target 1|$(sr_r_want 9 593)|stops: 9 since the plan's approval · target 1" \
  "$(sr_m stops.since-approval)|$(sr_r_card $((SR_E0 + 82800)))|$(BIONIC_NOW_EPOCH=$((SR_E0 + 82800)) bash -c '. "$1/line.sh" >/dev/null 2>&1 && _line_stops "$2" "$3"' _ "$SR_RLIB" "$SR_PLAN" "$SR_REPO")"

section "§ASKS: the scorecard's asks put to you after the plan's approval and their minutes, an overlap counted once and an ask never put counting nothing"
# fails-when: the overlap is counted twice, or an ask never put is counted.
sr_world asks "6 6 12 12"; sr_bind
sr_ask_ev "key=approve:step2|sent=-|at=2026-10-06T09:00:00Z"; sr_ask_ev "key=approve:step2|reply=approve|at=2026-10-06T09:30:00Z"
sr_ask_ev "key=decide:D1|sent=-|at=2026-10-06T11:00:00Z"; sr_ask_ev "key=decide:D1|reply=ruled|at=2026-10-06T12:00:00Z"
sr_ask_ev "key=decide:D2|sent=-|at=2026-10-06T11:30:00Z"; sr_ask_ev "key=decide:D2|reply=ruled|at=2026-10-06T12:30:00Z"
sr_ask_ev "key=waive:evidence|sent=-|prompt=proof-add: fix it, or waive evidence|at=2026-10-06T11:00:00Z"; sr_ask_ev "key=waive:evidence|reply=passing reading|at=2026-10-06T13:00:00Z"
sr_as() { sr_poke landing-report --scorecard "$SR_PLAN" 2>/dev/null | /usr/bin/grep -E '^(asks put to you|human-wait)' | sr_join; }
AS_UNPUT="$(sr_as)"
sr_put_page 2026-10-06T12:00:00Z waive:evidence
expect_eq "AS-1 AC-28.1 D1 and D2 overlap half an hour and count 90 minutes, where the old sum counts 120; the waiver never put adds nothing to the asks, though its round is a stop and its 120 minutes the wait; the step card before the approval is no ask of the half" \
  "human-wait minutes: 240 · no target (the user's)|asks put to you: 2 · 90 min" "$AS_UNPUT"
expect_eq "AS-2 …put at 12:00Z, the waiver is an ask put to you and adds its half hour past D2's close" \
  "human-wait minutes: 240 · no target (the user's)|asks put to you: 3 · 120 min" "$(sr_as)"

section "§RED-KINDS: the scorecard counts each failed command of the run's transcripts under the first test of the table it meets"
# The fixture holds one failed Bash call per kind (its id names the kind), a call that passed and another tool's failure; the kinds
# are read from SITREP_RED_TABLE, the table the classifier walks.
# fails-when: a command is counted under another kind or none, a call that passed or is not Bash counts, or two rows trade places or
# one goes and nothing says so.
RK_FX="$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/failed-bash.jsonl"
RK_KINDS="$(sed -n "/^SITREP_RED_TABLE='/,/'\$/{ s/^SITREP_RED_TABLE='//; s/|.*//p; }" "$BIONIC_HOOKS_DIR/poker/sitrep.sh" | paste -sd' ' -)"
expect_eq "RK-0 the table's eight kinds are the fixture's, in its order" "8|$RK_KINDS" \
  "$(echo $RK_KINDS | wc -w | tr -d ' ')|$(sed -n 's/.*"type":"tool_use","id":"toolu_\([a-z-]*\)".*/\1/p' "$RK_FX" | /usr/bin/grep -v '^decoy' | paste -sd' ' -)"
sr_world red-kinds "6 6 12 12"
SR_T="$CLAUDE_CONFIG_DIR/projects/$(cd "$SR_REPO" && pwd -P | sed 's/[^a-zA-Z0-9]/-/g')/$SID.jsonl"; mkdir -p "${SR_T%.jsonl}/subagents"; : > "$SR_REPO/.bionic/tmp/loaded-$SID.state"
rk_got() { sr_poke_with "${1:-$POKER}" landing-report --scorecard "$SR_PLAN" 2>/dev/null | sed -n 's/^waste: .*; failed commands //p'; }
rk_want() { local k o=""; for k in $RK_KINDS; do o="$o, $k $([ "$k" = "$1" ] && echo 1 || echo 0)"; done; printf '1: %s' "${o#, }"; }
for RK_K in $RK_KINDS; do
  /usr/bin/grep -F "\"toolu_$RK_K\"" "$RK_FX" > "$SR_T"
  expect_eq "RK-1 $RK_K, planted alone in the session's transcript, is counted under its kind and no other" "$(rk_want "$RK_K")" "$(rk_got)"
done
: > "$SR_T"; cp "$RK_FX" "${SR_T%.jsonl}/subagents/agent-a1.jsonl"
RK_ALL="8: $(for k in $RK_KINDS; do printf '%s 1, ' "$k"; done | sed 's/, $//')"
expect_eq "RK-2 the whole fixture in an agent's transcript: each kind once, the call that passed and the Edit not at all" "$RK_ALL" "$(rk_got)"
RK_M="$TMPROOT/rk-mut"; mkdir -p "$RK_M/payload"; cp -R "$BIONIC_HOOKS_DIR" "$RK_M/hooks" && cp -R "$BIONIC_SCRIPTS_DIR/payload/scripts" "$RK_M/payload/scripts"
awk '/^meant-to-fail\|/ { h = $0; next } { print } /^red-suite\|/ { print h }' "$BIONIC_HOOKS_DIR/poker/sitrep.sh" > "$RK_M/hooks/poker/sitrep.sh"
expect_eq "RK-3 a table with the declared run's test after the red suite's counts the declared run as a red suite" \
  "8: refusal 1, killed 1, red-suite 2, meant-to-fail 0, ordinary 1, check 1, not-run 1, other 1" "$(rk_got "$RK_M/hooks/session-poker.sh")"
sed '/^ordinary|/d' "$BIONIC_HOOKS_DIR/poker/sitrep.sh" > "$RK_M/hooks/poker/sitrep.sh"
expect_eq "RK-4 a table without the ordinary answers' test counts the landing's WAITING as other" \
  "8: refusal 1, killed 1, meant-to-fail 1, red-suite 1, check 1, not-run 1, other 2" "$(rk_got "$RK_M/hooks/session-poker.sh")"

section "§WAIT: a decision's wait line names everything that waits on it: a row not landed or dropped that reads it, the release its newest approval page lists it on, the merge an open held-merge ask names it in"
# fails-when: a held merge naming D<n> leaves the put's wait line saying nothing waits. The held merge is opened on the run's
# register through lib/owed.sh as close-out opens it.
SR_WLIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
sr_wait() {
  sr_poke decisions put "$1" "the decision $1" 2>&1 | sed -n 's/^wait: //p'
}
sr_hold() {
  OWED_ROOT="$SR_REPO" OWED_SID="$SID" OWED_PLAN="$SR_PLAN" bash -c '. "$1/run.sh" && . "$1/owed.sh" && owed_open hold:merge "$2" "bionic: close-out refused — $2"' \
    _ "$SR_WLIB" "$1"
}
sr_world wait "6 6 12 12"
sr_bind
SR_W_NONE="Answered now or in an hour, nothing moves: no task waits on it."
expect_eq "WA-0 nothing reads D31 and nothing names it: nothing moves" "$SR_W_NONE" "$(sr_wait D31)"
sr_hold "the commit gate refuses the merge until D30 is ruled"
expect_eq "WA-1 an open held merge naming D30: the put's wait line names the merge, and the close moves" \
  "Answered in an hour rather than now, the predicted close moves an hour later: the merge waits on it." "$(sr_wait D30)"
expect_eq "WA-1b …a held merge naming D30 does not name D3 (WA-0 read the same line)" "$SR_W_NONE" "$(sr_wait D3)"
SR_W_ROW="$(sr_row T20 "Decision-gated row · complexity: standard" approval:D32 30 held)"
awk -v r="$SR_W_ROW" '{ print } /^\| T17 \|/ { print r }' "$SR_PLAN" > "$SR_PLAN.t" && mv "$SR_PLAN.t" "$SR_PLAN"
expect_eq "WA-2 a row held, not pending, that reads approval:D32 waits on it" \
  "Answered in an hour rather than now, T20 starts an hour later and the predicted close holds: it is off the longest chain." \
  "$(sr_wait D32)"
sr_state T20 landed
expect_eq "WA-2b …landed, it waits on nothing" "$SR_W_NONE" "$(sr_wait D32)"
printf 'Release approval\n\n## Replay\n\nrelease-approval/v1|plan=%s|head=%s|at=2026-10-06T21:00:00Z|decisions=1\nrelease-approval/v1|dec=1|key=approve:D33|default=approve D33|other=-|pick=default|choices=approve/hold|why=-\n' \
  "$SR_PLAN" "$SR_H" > "$SR_DIR/release-approval-${SR_H:0:8}.md"
expect_eq "WA-3 the newest release approval page lists D33: the release waits on it" \
  "Answered in an hour rather than now, the predicted close moves an hour later: the release waits on it." "$(sr_wait D33)"
sr_hold "the commit gate refuses the merge until D30 is ruled"
printf 'release-approval/v1|dec=2|key=approve:D30|default=approve D30|other=-|pick=default|choices=approve/hold|why=-\n' \
  >> "$SR_DIR/release-approval-${SR_H:0:8}.md"
expect_eq "WA-4 the release and the merge both wait on D30" \
  "Answered in an hour rather than now, the predicted close moves an hour later: the release and the merge wait on it." "$(sr_wait D30)"

section "§WAIT-LINE: a put that names the rows it holds prints them on its wait line and on the sheet; one that names none says nothing waits"
# fails-when: the line says no task waits while a row is held. No row reads approval:D40: a sealed plan cannot gain that read while
# its rows wait on the decision.
sr_poke decisions put D40 "the decision D40" T9 T20 > "$TMPROOT/wl.out" 2>&1
expect_eq "WL-1 AC-27.3 D40 put holding T9 and the landed T20: the wait line names T9, on the chain, and not T20" \
  "Answered in an hour rather than now, the predicted close moves an hour later: T9 is on the longest chain and waits on it." \
  "$(sed -n 's/^wait: //p' "$TMPROOT/wl.out")"
expect_eq "WL-2 …and D41 put naming none: nothing waits (WL-1 read the same line)" "$SR_W_NONE" "$(sr_wait D41)"
sr_run "$SR_PLAN"
expect_eq "WL-3 the sheet's ask for D40 holds T9, its label 4/9, read from the put's round" "4/9" "$(sr_f "$(sr_ask decide:D40)" holds)"
sr_poke decisions put D42 "the decision D42" T99 > "$TMPROOT/wl.out" 2>&1; WL_RC=$?
expect_eq "WL-4 a put naming a row the plan has not is refused, no round written, where D40's put wrote its round naming T9" \
  "1|0|1" "$WL_RC|$(/usr/bin/grep -c '|d=D42|' "$SR_DIR/run.log")|$(/usr/bin/grep -c '|d=D40|verb=put|.*|holds=T9 T20|' "$SR_DIR/run.log")"

sr_launch T9 10:00:00
sr_poke decisions put D43 "the decision D43" T9 2>&1 | sed -n 's/^wait: .* \(1 writer waits: T9\.\)$/\1/p' > "$TMPROOT/wl.out"
expect_eq "WL-5 AC-8.2 T9's writer is open: the wait line ends by counting it and naming T9" "1 writer waits: T9." "$(cat "$TMPROOT/wl.out")"
sr_poke decisions put D44 "the decision D44" > "$TMPROOT/wl.out" 2>&1; WL_RC=$?
expect_eq "WL-6 a put naming no row while T9's writer is open is refused naming T9 and both forms, no round written" "1|1|0" \
  "$WL_RC|$(/usr/bin/grep -c "REFUSED — T9 .*put D44 '<title>' <row>.* put D44 '<title>' --holds none" "$TMPROOT/wl.out")|$(/usr/bin/grep -c '|d=D44|' "$SR_DIR/run.log")"
sr_poke decisions put D44 "the decision D44" --holds none 2>&1 | /usr/bin/grep -c "^wait: $SR_W_NONE\$" > "$TMPROOT/wl.out"
expect_eq "WL-7 …and with --holds none it is put, its wait line saying nothing waits" "1|1" "$(cat "$TMPROOT/wl.out")|$(/usr/bin/grep -c '|d=D44|verb=put|' "$SR_DIR/run.log")"

section "§ONE-BLOCKS: the sheet, the handoff head and the Patrol line read the one function, so what blocks the user reads the same on all three"
# fails-when: a waiver answered `no` reads blocks=yes, the head says Blocked on you: yes over asks that all wait on an
# event, the Patrol counts an event-waiting ask as owed by the user, or any two surfaces read the same asks differently.
sr_ob_world() {
  sr_world "$1" "6 6 12 12"
  sr_set T17 kind integrate
  sr_bind
  sr_ask_ev "key=waive:adversarial|sent=-|title=waiver: adversarial|at=2026-10-06T20:01:00Z"
  ( cd "$SR_REPO" && OWED_ROOT="$SR_REPO" OWED_SID="$SID" OWED_PLAN="$SR_PLAN" bash -c '. "$1" && owed_answer "$2" no "$3"' _ "$SR_OWED_LIB" waive:adversarial "review adversarial re-run" )
  [ "$2" != yes ] || sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T20:00:00Z"
}
sr_ob_read() {
  local pk="$1" sheet line head f
  sheet="$(sr_poke_with "$pk" sitrep "$SR_PLAN" 2>/dev/null)"
  line="$(sr_poke_with "$pk" sitrep --line "$SR_PLAN" 2>/dev/null)"
  rm -rf "$SR_REPO/.bionic/docs/record/handoffs"
  sr_poke_with "$pk" handoff < /dev/null > /dev/null 2>&1
  f="$(ls "$SR_REPO"/.bionic/docs/record/handoffs/*.md 2>/dev/null | head -n 1)"
  head="$(awk -F': ' '$1 == "Blocked on you" { print $2; exit }' "$f" 2>/dev/null)"
  printf '%s|%s|%s|%s|%s|%s\n' \
    "$(printf '%s\n' "$sheet" | /usr/bin/grep -c '^ask: .* blocks=yes waits=')" \
    "$(printf '%s\n' "$sheet" | /usr/bin/grep -c '^ask: .* waits=user$')" \
    "$(printf '%s\n' "$sheet" | /usr/bin/grep -c '^ask: .* waits=event ')" \
    "$head" \
    "$(printf '%s\n' "$line" | sed -n 's/.* owed: \([0-9]*\) on you .*/\1/p')" \
    "$(printf '%s\n' "$line" | sed -n 's/.* on you · \([0-9]*\) on events .*/\1/p')"
}
sr_ob_agree() {
  awk -F'|' '{ ok = (($1 > 0) == ($4 == "yes")) && $1 <= $2 && $5 == $2 && $6 == $3 && $4 != ""; print ok ? "agree" : "disagree" }' <<< "$1"
}
sr_ob_world one-blocks-a no
SR_OB_A="$(sr_ob_read "$POKER")"
expect_eq "OB1 only a waiver answered no, waiting on its review: no ask blocks the user — the sheet reads blocks=no and waits=event, the head says no, the Patrol counts it on events" \
  "0|0|1|no|0|1" "$SR_OB_A"
SR_OB_AL="$(sr_poke_with "$POKER" sitrep "$SR_PLAN" 2>/dev/null | /usr/bin/grep '^ask: key=waive:adversarial ')"
expect_eq "OB1b …that ask holds the integrate row and still blocks=no, its waits= naming the event (OB1 counted it; the held row is why the old rule read yes)" \
  "4/17|no|event review adversarial re-run" "$(sr_f "$SR_OB_AL" holds)|$(sr_f "$SR_OB_AL" blocks)|$(sr_f "$SR_OB_AL" waits)"
sr_ob_world one-blocks-b yes
SR_OB_B="$(sr_ob_read "$POKER")"
expect_eq "OB2 the approval the user owes beside it: one ask blocks — the sheet reads one blocks=yes and one waits=user, the head says yes, the Patrol counts one on you and one on events" \
  "1|1|1|yes|1|1" "$SR_OB_B"
expect_eq "OB3 the three surfaces agree in both worlds" "agree|agree" "$(sr_ob_agree "$SR_OB_A")|$(sr_ob_agree "$SR_OB_B")"
expect_eq "OB3b the agreement reader returns a disagreement for a planted split (it is not a constant)" "disagree|disagree" \
  "$(sr_ob_agree '0|0|1|yes|0|1')|$(sr_ob_agree '1|0|1|yes|0|1')"
expect_eq "OB3c …and returns agree for the two worlds' own reads (OB3 read the same reader)" "agree|agree" "$(sr_ob_agree '0|0|1|no|0|1')|$(sr_ob_agree '1|1|1|yes|1|1')"
# The plants: a copy of the tree with one reader put back to its own rule.
SR_OBM="$TMPROOT/ob-mut"; mkdir -p "$SR_OBM/payload"
cp -R "$BIONIC_HOOKS_DIR" "$SR_OBM/hooks" && cp -R "$BIONIC_HOOKS_DIR/../payload/scripts" "$SR_OBM/payload/scripts"
SR_OBM_F="$SR_OBM/hooks/poker/sitrep.sh"; SR_OBM_ORIG="$TMPROOT/ob-sitrep.orig"; cp "$SR_OBM_F" "$SR_OBM_ORIG"
sr_ob_plant() {
  sed "$1" "$SR_OBM_ORIG" > "$SR_OBM_F"; ! cmp -s "$SR_OBM_ORIG" "$SR_OBM_F"
}
sr_ob_world one-blocks-p no
expect_eq "OB4 precondition: the shipped tree on this world still agrees (the plants below start from agreement)" "0|0|1|no|0|1|agree" \
  "$(sr_ob_read "$POKER")|$(sr_ob_agree "$(sr_ob_read "$POKER")")"
sr_ob_plant 's/"\$HO_BLOCKED"/"$([ -n "$HO_ASKS" ] \&\& echo yes || echo no)"/'; SR_PL1=$?
expect_eq "OB5 the head put back to say yes over any open ask: it says yes while the sheet blocks nothing, and the row reddens" "0|disagree" \
  "$SR_PL1|$(sr_ob_agree "$(sr_ob_read "$SR_OBM/hooks/session-poker.sh")")"
sr_ob_plant 's/index(\$5, "event ") == 1/0/'; SR_PL2=$?
expect_eq "OB6 the Patrol put back to count every ask as owed by the user: it counts the waiver on you, and the row reddens" "0|disagree" \
  "$SR_PL2|$(sr_ob_agree "$(sr_ob_read "$SR_OBM/hooks/session-poker.sh")")"
sr_ob_plant 's/\[ "\$w" = user \]/true/'; SR_PL3=$?
expect_eq "OB7 the sheet put back to block on what an ask holds alone: the waiver blocks=yes while it waits on an event, and the row reddens" "0|disagree" \
  "$SR_PL3|$(sr_ob_agree "$(sr_ob_read "$SR_OBM/hooks/session-poker.sh")")"
# THE CARD HAS NO RULE OF ITS OWN: it reads the sheet's blocks= and waits= fields and decides nothing from holds= (comment lines aside).
expect_eq "OB8 the card draws from the sheet's fields: no line of card.sh outside its comments names a blocks= rule" "0" \
  "$(/usr/bin/grep -v '^[[:space:]]*#' "$BIONIC_HOOKS_DIR/../payload/scripts/card.sh" | /usr/bin/grep -c 'nothing.*blocks\|blocks=')"
SR_OB_CARD="$(/usr/bin/grep -v '^[[:space:]]*#' "$BIONIC_HOOKS_DIR/../payload/scripts/card.sh")"
expect_eq "OB8b the card keeps the sheet's blocks field as the one function wrote it: one line stores it" "1" \
  "$(printf '%s\n' "$SR_OB_CARD" | /usr/bin/grep -c 'SR_ABLOCK\[\${#SR_ABLOCK\[@\]}\]="\$b"')"
expect_eq "OB8c …and no line before it decides blocks again from what the ask waits on (OB8b read the same lines)" "0" \
  "$(printf '%s\n' "$SR_OB_CARD" | /usr/bin/grep -c 'event\*) b=')"

section "§FAST: the sheet verb and the card verb, run one after the other on a run of 35 tasks with four finding asks open; the card verb reads the saved sheet and refreshes its asks from the register alone"
# The world is this suite's at the size of a shipped run (35 tasks, four finding asks open), in a repository of its own because the
# verbs write its tmp folder; a second tree has card.sh replaced by a stub that keeps the sheet it was handed, with sitrep_gather counted.
# fails-when: the card verb gathers a second time, or the sheet the card
# draws from carries the asks as they stood when the sheet was saved rather than as they stand now.
SR_EXTRA=18 sr_world fast "6 6 12 12"
for sr_k in critic-evidence.md:3 critic-evidence.md:4 critic-adversarial.md:1 critic-adversarial.md:3; do
  sr_ask_ev "key=finding:record:wave-02-fx:$sr_k|sent=-|title=Finding S2 needs a ruling|at=2026-10-06T20:00:00Z"
done
sr_ask_ev "key=approve:release|sent=-|title=approval: release|at=2026-10-06T19:00:00Z"; sr_ask_ev "key=approve:release|reply=approve|at=2026-10-06T19:30:00Z"
expect_eq "FA0 precondition: the world's plan holds 35 tasks and its log four finding asks" "35|4" \
  "$(/usr/bin/grep -c '^| T[0-9]' "$SR_PLAN")|$(/usr/bin/grep -c '|ev=ask|key=finding:' "$SR_REC")"
SR_FAST_AT="$SR_NOW"
SR_FAST_J="$TMPROOT/fast-judgment.txt"; printf 'call: Nothing is owed.\n' > "$SR_FAST_J"
SR_AT="$SR_FAST_AT" sr_run "$SR_PLAN"
SR_FA_RC1="$RC"; SR_FA_SHEET="$OUT"
SR_AT="$SR_FAST_AT" sr_run card "$SR_PLAN" < "$SR_FAST_J"
SR_FA_RC2="$RC"; SR_FA_ERR2="$ERR"
expect_eq "FA1 the sheet verb prints the sheet (rc 0, a first line, the wave's own open asks among them)" "0|$SR_HEAD|yes" \
  "$SR_FA_RC1|$(printf '%s\n' "$SR_FA_SHEET" | head -1)|$(printf '%s\n' "$SR_FA_SHEET" | /usr/bin/grep -q '^ask: key=finding:' && echo yes)"
expect_eq "FA2 the card verb read the saved sheet and ran the check: it refused the judgment (rc 1), and said nothing of a sheet that is missing or old" "1|0" \
  "$SR_FA_RC2|$(printf '%s\n' "$SR_FA_ERR2" | /usr/bin/grep -c 'the sheet you wrote from')"
SR_FM="$TMPROOT/fast-mut"; mkdir -p "$SR_FM/payload"
cp -R "$BIONIC_HOOKS_DIR" "$SR_FM/hooks" && cp -R "$BIONIC_HOOKS_DIR/../payload/scripts" "$SR_FM/payload/scripts"
sed 's|^sitrep_gather() {$|sitrep_gather() { [ -z "${SR_GATHER_MARK:-}" ] \|\| echo gather >> "$SR_GATHER_MARK";|' "$BIONIC_HOOKS_DIR/poker/sitrep.sh" > "$SR_FM/hooks/poker/sitrep.sh"
printf '#!/bin/bash\ncat "$2" > "$SR_CARD_KEPT"\necho drawn\n' > "$SR_FM/payload/scripts/card.sh"
# The folds are the reader's own count (BIONIC_COUNT, `reader_facts` writing `fold`), so a sheet that reads its findings by folding
# again is seen. The library copies are the shipped ones, unplanted.
SR_FA_LIB="$BIONIC_HOOKS_DIR/../payload/scripts/lib/proof.sh"
expect_eq "FA4 precondition: the gather plant took effect, and the stub tree's proof library is the shipped one" "yes|same" \
  "$(cmp -s "$BIONIC_HOOKS_DIR/poker/sitrep.sh" "$SR_FM/hooks/poker/sitrep.sh" || echo yes)|$(cmp -s "$SR_FA_LIB" "$SR_FM/payload/scripts/lib/proof.sh" && echo same)"
SR_FA_MARK="$TMPROOT/fast-gathers"; SR_FA_KEPT="$TMPROOT/fast-kept"; SR_FA_COUNT="$TMPROOT/fast-counts"; : > "$SR_FA_MARK"; : > "$SR_FA_COUNT"
export SR_GATHER_MARK="$SR_FA_MARK" SR_CARD_KEPT="$SR_FA_KEPT"
SR_AT="$SR_FAST_AT" BIONIC_COUNT="$SR_FA_COUNT" sr_poke_with "$SR_FM/hooks/session-poker.sh" sitrep "$SR_PLAN" > "$TMPROOT/fast-sheet2.out" 2>/dev/null
SR_FA_G1="$(/usr/bin/grep -c gather "$SR_FA_MARK")"; SR_FA_F1="$(/usr/bin/grep -cx 'fold reader_facts' "$SR_FA_COUNT")"
expect_eq "FA4b the sheet verb enters the kept fold at least once and at most twice: its findings are answered from the fold its own shell holds" "yes" \
  "$([ "$SR_FA_F1" -ge 1 ] && [ "$SR_FA_F1" -le 2 ] && echo yes || echo "no: $SR_FA_F1 entries")"
sr_ask_ev "key=approve:release|round=2|sent=-|title=approval: release|prompt=poker: WAIT T12 — approval:release|at=2026-10-06T21:50:00Z"
SR_AT="$SR_FAST_AT" sr_poke_with "$SR_FM/hooks/session-poker.sh" sitrep card "$SR_PLAN" < "$SR_FAST_J" > "$TMPROOT/fast-card.out" 2>"$TMPROOT/fast-card.err"
SR_FA_RC3=$?
SR_FA_G2="$(/usr/bin/grep -c gather "$SR_FA_MARK")"
unset SR_GATHER_MARK SR_CARD_KEPT
expect_eq "FA5 the sheet verb gathers (at least once), the card verb after it gathers not at all, and the card is drawn from the stub (rc 0)" "yes|0|0" \
  "$([ "$SR_FA_G1" -ge 1 ] && echo yes)|$((SR_FA_G2 - SR_FA_G1))|$SR_FA_RC3"
expect_eq "FA6 the sheet the card draws from keeps every line of the saved sheet but its asks (the saved sheet read through the same extractor is not empty)" "yes|0" \
  "$([ "$(awk 'index($0, "ask: ") != 1' "$TMPROOT/fast-sheet2.out" | /usr/bin/grep -c .)" -gt 20 ] && echo yes)|$(diff <(awk 'index($0, "ask: ") != 1' "$TMPROOT/fast-sheet2.out") <(awk 'index($0, "ask: ") != 1' "$SR_FA_KEPT") | /usr/bin/grep -c '^[<>]')"
expect_eq "FA7 …and its ask lines are the register as it stands: the approval opened after the sheet was saved is there, with waits=user, the finding asks beside it each ending in a waits= field" "yes|yes|0" \
  "$(/usr/bin/grep -q '^ask: key=approve:release .* waits=user$' "$SR_FA_KEPT" && echo yes)|$([ "$(/usr/bin/grep -c '^ask: key=finding:.* waits=' "$SR_FA_KEPT")" -ge 1 ] && echo yes)|$(/usr/bin/grep '^ask: ' "$SR_FA_KEPT" | /usr/bin/grep -vc ' waits=')"
expect_eq "FA7b …and the saved sheet did not have the approval (so FA7 read a refresh)" "0" "$(/usr/bin/grep -c '^ask: key=approve:release ' "$TMPROOT/fast-sheet2.out")"

section "§RECORD: the sitrep and canonical-sdlc skills record an ask through its verb before they put it to the user"
# fails-when: a skill puts an ask to the user with no recording verb named.
sr_put_lines() {
  awk '{ l = tolower($0) } l ~ /(^|[^a-z])put(s|ting)?[^.]*(to the user|in chat)/ { print }' "$1"
}
sr_put_bad() {
  sr_put_lines "$1" | awk 'index($0, "`decisions put") == 0 || tolower($0) !~ /before/ { print }'
}
for sr_f in "$BIONIC_SKILLS_DIR/sitrep/SKILL.md" "$BIONIC_SKILLS_DIR/canonical-sdlc/SKILL.md" \
  "$BIONIC_SCRIPTS_DIR/agents-src/templates/skills/canonical-sdlc/SKILL.md.tmpl"; do
  sr_rel="${sr_f#"$BIONIC_SCRIPTS_DIR"/}"
  expect_nonempty "RC1 $sr_rel puts an ask to the user (the extractor reads the real text)" "$(sr_put_lines "$sr_f")"
  expect_empty "RC2 $sr_rel names the recording verb, decisions put, before every put (RC1 read the same lines)" "$(sr_put_bad "$sr_f")"
  sed 's/`decisions put[^`]*`/the decision skill/' "$sr_f" > "$TMPROOT/record-plant.md"
  expect_nonempty "RC3 $sr_rel with the verb cut from its put line is found" "$(sr_put_bad "$TMPROOT/record-plant.md")"
done


finish
