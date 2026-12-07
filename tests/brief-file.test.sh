#!/bin/bash
# tests/brief-file.test.sh — `session-poker.sh brief <row> [<name>]`: the dispatch brief rendered whole.
#
#   §RENDER  a review brief's range starts at the last proof's head; the Questions and Lands-red are rendered;
#            a row's section is its judgment, and a row with none is marked absent in words; every verb the
#            file names is listed; a section naming no verb, or typing a contract label, is refused with
#            nothing written; a brief this verb did not render is never rewritten.
#   §RULINGS the brief of a review that reads structure carries every ruling of the run; no other review's does.
#   §BAR     no suite leaves Lands-on for the landing bar, edited or not; a command over it leaves, stays in Suites and is named.
#   §LANDS-ONE a review-born row is born naming the suites its brief lands on: one reader of a row's suites serves the
#            brief and the birth line, over a table that carries no lands-on column.
#   §NAMES   the dispatch wall: a dispatch that binds a plan row names its row's rendered brief file on the
#            prompt's first line, or is refused with the render to run; the file's path and sum go on the
#            roster row; a read-only dispatch that binds no row needs no file.
#   §SPELL   a brief rendered from a row whose Files is spelled from the docs root is admitted by the wall.
#   §PROSE   with one brief file, prose in the prompt naming other suites changes neither the verdict nor
#            the roster contract.
#   §SUM     a file edited after its render, or marked before sums existed, is refused; a roster row that
#            carries no brief path or sum is not refused by amend or hold.
#   §LIFT    the library carries one reader and no lift; a row dispatch's roster contract is its brief file's
#            as that reader reads it, and a label typed only in the prompt's prose changes nothing; amend,
#            hold and extend keep the row's brief path and sum.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
. "$(dirname "$0")/session-poker.prelude.sh"

section "§RENDER: the brief is the row, its section and the reader's answers, and nothing typed"
BR="$(make_repo brief-render)"
cm() { git -C "$BR" commit -q --allow-empty -m "$1" && git -C "$BR" rev-parse HEAD; }
( cd "$BR" && git checkout -q -b wave/01-fixture )
O="$(cm old)"; A="$(cm a)"; B="$(cm b)"; C="$(cm c)"; HD="$(cm head)"
REC="$BR/.bionic/docs/record/wave-01-fixture"; BD="$REC/briefs"; mkdir -p "$BD"
BP="$BR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${BP%/*}"
{ printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nworking-branch: wave/01-fixture\nbase-sha: %s\n---\n\n# fixture\n\n' "${O:0:9}"
  plan_fixture_head
  printf '| T1 | 4 | build | the build with a section | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |\n'
  printf '| T2 | 4 | build | the build with none | — | 30 | REQ-1 | lib/b.sh, tests/b.test.sh | — |\n'
  printf '| T3 | 4 | build | a section naming no verb | — | 30 | REQ-1 | lib/c.sh, tests/c.test.sh | — |\n'
  printf '| T4 | 4 | build | a section typing a contract | — | 30 | REQ-1 | lib/d.sh, tests/d.test.sh | — |\n'
  printf '| T5 | 4 | build | a command lands | — | 30 | REQ-1 | lib/e.sh, tests/e2.test.sh | — |\n'
  printf '| V1 | 5 | verify | walk | — | 30 | REQ-1 | record/wave-01-fixture/walk.md | record/wave-01-fixture/walk.md |\n'
  printf '| V2 | 5 | verify | criteria | — | 30 | REQ-1 | record/wave-01-fixture/criteria.md, record/wave-01-fixture/walk.md | record/wave-01-fixture/criteria.md |\n'
  printf '| R1 | 6 | review | the critic reads it · questions: adversarial,structure | — | 30 | REQ-1 | record/wave-01-fixture/critic-adversarial.md, record/wave-01-fixture/critic-structure.md | — |\n'
  printf '| R2 | 6 | review | the auditor reads it · questions: evidence | — | 30 | REQ-1 | record/wave-01-fixture/auditor-evidence.md | — |\n\n'
  printf '## T1 — the build with a section\n\nResearch to read: record/wave-01-fixture/research.md\nRulings: render again with bash /x/hooks/session-poker.sh brief T1 once this section changes.\n\nsuites: a.test.sh, shared.test.sh\n\n'
  printf '## T3 — naming no verb\n\nRun bash /x/hooks/session-poker.sh floor-run first.\n\n'
  printf '## T4 — typing a contract\n\nRe-executes: `cd /tmp/x && bash tests/d.test.sh`\n\n'
  printf '## T5 — a command lands\n\nsuites: e2.test.sh\nlands-on: `bash%%20e.test.sh`, e2.test.sh\n'
} > "$BP"
bind_marker "$BR" "$BP"
t=2026-11-01T00:00
cat > "$REC/run.log" <<EOF
run/v1|ev=step|n=4|at=${t}:00Z
run/v1|ev=proof|kind=review|head=$O|question=adversarial|result=pass|scope=piece|at=${t}:01Z
run/v1|ev=proof|kind=review|head=$A|question=adversarial|result=flag|scope=piece|at=${t}:02Z
run/v1|ev=proof|kind=review|head=$A|question=structure|result=pass|scope=piece|at=${t}:03Z
run/v1|ev=proof|kind=review|head=$B|question=evidence|result=pass|scope=piece|at=${t}:04Z
run/v1|ev=proof|kind=regression|head=$C|rc=0|at=${t}:05Z
run/v1|ev=admitted|id=d1|row=T1|suite=a.test.sh|token=ext:ci|at=${t}:06Z
EOF
printf '# typed by hand before the brief was rendered\n' > "$BD/T2.md"; cp "$BD/T2.md" "$TMPROOT/T2.before"

poke "$BR" brief R1 w01-R1
expect_eq "R0 the review brief is written under its dispatch name (exit 0)" "0" "$RC"
expect_eq "R1 AC-6.3 its range starts at the last proof's head of its questions and ends at the working head" \
  "Reviewed range: $A..$HD" "$(grep '^Reviewed range:' "$BD/w01-R1.md" | sed 's/ (scope: [a-z]*)$//')"
expect_eq "R1b a range that starts past the base prints scope: piece beside it, which a record of it registers on" \
  "Reviewed range: $A..$HD (scope: piece)" "$(grep '^Reviewed range:' "$BD/w01-R1.md")"
expect_eq "R2 its Questions are the row's, rendered" "Questions: adversarial, structure" "$(grep '^Questions:' "$BD/w01-R1.md")"
cp "$REC/run.log" "$TMPROOT/run.log.proofs"; printf 'run/v1|ev=step|n=4|at=%s:00Z\n' "$t" > "$REC/run.log"
poke "$BR" brief R1 first-R1
expect_eq "R2b with no proof held, the range starts at the base and prints scope: whole" \
  "Reviewed range: ${O:0:9}..$HD (scope: whole)" "$(grep '^Reviewed range:' "$BD/first-R1.md")"
cp "$TMPROOT/run.log.proofs" "$REC/run.log"

poke "$BR" brief T1 w01-T1
expect_eq "R3 a build row with a section of its own renders (exit 0)" "0" "$RC"
judg() { awk '/^## Judgment/ { f = 1; next } f' "$BD/$1.md"; }
expect_contains "R3b …the section's words are its judgment" "Research to read: record/wave-01-fixture/research.md" "$(judg w01-T1)"
expect_absent "R3c …and its suites line is no judgment line" "suites:" "$(judg w01-T1)"
expect_eq "R3d …it is the contract's Suites, read from the section" "Suites: a.test.sh, shared.test.sh" "$(grep '^Suites:' "$BD/w01-T1.md")"
expect_eq "R4 the row's admitted red is its Lands-red, with the evidence the writer writes" \
  "Lands-red: a.test.sh until ext:ci|Red-evidence: .bionic/docs/record/wave-01-fixture/w01-T1-red.md" \
  "$(grep '^Lands-red:\|^Red-evidence:' "$BD/w01-T1.md" | tr '\n' '|' | sed 's/|$//')"
expect_absent "R4b …and a row with none has no Lands-red line (beside R4's, the same reader)" "Lands-red:" "$(cat "$BD/w01-R1.md")"

poke "$BR" brief T2
expect_eq "R5 a brief this verb did not render is not rewritten (exit 1)" "1" "$RC"
expect_true "R5b …it is byte for byte as it was" cmp -s "$TMPROOT/T2.before" "$BD/T2.md"
poke "$BR" brief T2 w01-T2
expect_eq "R6 a row with no section renders under its dispatch name (exit 0)" "0" "$RC"
expect_contains "R6b …its judgment marked absent, in words" "NO JUDGMENT: the plan has no section for T2" "$(judg w01-T2)"
expect_contains "R6c …beside the way to give it one" "brief T2 w01-T2" "$(judg w01-T2)"
poke "$BR" brief T2 w01-T2
expect_eq "R6d a second render of a row not yet dispatched replaces its own file (exit 0)" "0" "$RC"

BF_SHAPE="$(bash -c '. "$1" && printf %s "$PROOF_RECORD_SHAPE"' _ "$BIONIC_HOOKS_DIR/poker/proof.sh")"
bf_shape() { grep -cFx "Record shape: $BF_SHAPE" "$BD/$1.md"; }
poke "$BR" brief V1 w01-V1
expect_eq "R6e a walk row's brief carries the shape right after Expected artifact" "0|1|1" \
  "$RC|$(bf_shape w01-V1)|$(grep -A1 '^Expected artifact:' "$BD/w01-V1.md" | grep -c '^Record shape: ')"
expect_eq "R6f …naming the header, the four words and the verdict: line" "3" \
  "$(grep -o 'columns AC and verdict\|UNVERIFIABLE or WAIVED\|line: verdict: <VERDICT>' <<< "$BF_SHAPE" | wc -l | tr -d ' ')"
poke "$BR" brief V2 w01-V2
expect_eq "R6g a row whose Files name the walk's record carries it, a build row none" "0|1|0" "$RC|$(bf_shape w01-V2)|$(bf_shape w01-T1)"

VL="$(bash "$POKER" 2>&1 | sed -n 's/.*session-poker\.sh \([a-z][a-z-]*\).*/\1/p' | sort -u)"
NAMED="$(cat "$BD/w01-T1.md" "$BD/w01-T2.md" "$BD/w01-R1.md" | grep -o 'session-poker\.sh [a-z][a-z-]*' | sed 's/^session-poker\.sh //' | sort -u)"
expect_contains "R7 setup: the verb listing is read" "brief" "$VL"
expect_contains "R7b setup: the rendered briefs name a verb" "brief" "$NAMED"
expect_eq "R7c AC-6.3 every verb a rendered brief names is in the verb listing" "" "$(comm -23 <(printf '%s\n' "$NAMED") <(printf '%s\n' "$VL"))"

poke "$BR" brief T3 w01-T3
expect_eq "R8 a section naming a verb the listing lacks is refused (exit 1)" "1" "$RC"
expect_contains "R8b …the refusal names it" "floor-run" "$OUT"
expect_false "R8c …and nothing is written" test -e "$BD/w01-T3.md"
poke "$BR" brief T4 w01-T4
expect_eq "R9 a section typing a contract label is refused: the contract is rendered (exit 1)" "1" "$RC"
expect_contains "R9b …the refusal names the label" "Re-executes:" "$OUT"
expect_false "R9c …and nothing is written" test -e "$BD/w01-T4.md"
poke "$BR" brief T1 w01-T2
expect_eq "R10 a name another row's dispatch carries is refused (exit 1)" "1" "$RC"
expect_true "R10b …and the row's own file stands" test -s "$BD/w01-T1.md"

# A verb with no script before it is a command a writer cannot run.
lands_by() { grep '^Lands-by:' "$BD/$1.md"; }
land_sh() { lands_by "$1" | sed -n 's/^Lands-by: bash \(\/[^ ]*\/spawn-worktree\.sh\) ready --within <seconds under your Bash timeout>$/\1/p'; }
expect_true "R11 setup: the build brief carries a Lands-by line" test -n "$(lands_by w01-T1)"
expect_true "R11b the build brief's Lands-by names the script by its full path, then the verb" test -f "$(land_sh w01-T1)"
expect_true "R11c …and the review brief's does too (beside R11b, the same extractor)" test -f "$(land_sh w01-R1)"
expect_eq "R11d …one script for both briefs" "$(land_sh w01-T1)" "$(land_sh w01-R1)"
ROLE_BAD=""; ROLE_N=0
for rf in "$BIONIC_HOOKS_DIR"/../agents/*.md; do
  ROLE_N=$((ROLE_N + 1))
  grep -q 'ready --within' "$rf" || ROLE_BAD="$ROLE_BAD ${rf##*/}:none"
  grep 'ready --within' "$rf" | grep -qv 'spawn-worktree\.sh ready --within' && ROLE_BAD="$ROLE_BAD ${rf##*/}"
done
expect_eq "R12 setup: the six role files are read" "6" "$ROLE_N"
expect_eq "R12b each role file that names the landing verb has the script before it (and each names it)" "" "$ROLE_BAD"

section "§RULINGS: the brief of a review that reads structure carries every ruling of the run, and no other review's does"
# fails-when: the review branch reads the run's rulings only for grants.
cat >> "$REC/run.log" <<EOF
run/v1|ev=ruling|id=r1|row=T1|writer=w01-T1|recorded=1|cause=the cause|belongs=lib|kind=fences|leaves=the old path|text=t|at=${t}:07Z
run/v1|ev=ruling|writer=-|d=D3|cause=no page states it|belongs=the page|kind=removes|by=decision|at=${t}:08Z
EOF
poke "$BR" brief R1 rul-R1; RL_RC="$RC"; poke "$BR" brief R2 rul-R2
rl_lines() { grep '^ruling ' "$BD/$1.md" | paste -sd'|' -; }
expect_eq "RL-1 the structure review's brief holds each ruling's id, cause and removes or fences, a fence with what it leaves" \
  "0|ruling r1: the cause · fences · leaves the old path|ruling D3: no page states it · removes" "$RL_RC|$(rl_lines rul-R1)"
expect_eq "RL-2 a review brief with no structure question renders (exit 0) and holds none" "0|" "$RC|$(rl_lines rul-R2)"

section "§BAR: no suite leaves Lands-on for the landing bar; a command over it leaves, kept in Suites, and named"
# The landing judges a suite by the row's edit (landing-line-1 §TOO-LONG), which no brief can know.
BPK="$(cd "$BR" && . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/gate.sh" 2>/dev/null && _gate_project)"
BCK="$(cd "$BR" && . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/gate.sh" 2>/dev/null && . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/line.sh" 2>/dev/null && _line_gate_key '`bash%20e.test.sh`')"
bar_cost() { printf '%s:%s\n' "$2" "$(date +%s)" > "$BIONIC_GATE_DIR/cost/${BPK}%$1"; }
bar_cost shared.test.sh 700; bar_cost a.test.sh 5; bar_cost e2.test.sh 5; bar_cost "$BCK" 5
expect_contains "B0 setup: the gate promises the fixture suite 700 s, read as the brief reads it" ":700" \
  "$(bash -c '. "$1/payload/scripts/lib/gate.sh" && _gate_store && _gate_promise shared.test.sh "$2"' _ "$BIONIC_SCRIPTS_DIR" "$BR")"
poke "$BR" brief T1 bar-T1
expect_eq "B1 a row with a suite over the bar renders (exit 0)" "0" "$RC"
expect_eq "B2 the suite its Files do not name stays in Lands-on" "Lands-on: a.test.sh, shared.test.sh  # the landing runs these once" "$(grep '^Lands-on:' "$BD/bar-T1.md")"
expect_eq "B3 …and in Suites" "Suites: a.test.sh, shared.test.sh" "$(grep '^Suites:' "$BD/bar-T1.md")"
bar_cost shared.test.sh 5; bar_cost a.test.sh 700; poke "$BR" brief T1 bar-edit-T1
expect_eq "B4 the suite its Files name, over the bar, stays too" "Lands-on: a.test.sh, shared.test.sh  # the landing runs these once" "$(grep '^Lands-on:' "$BD/bar-edit-T1.md")"
bar_cost "$BCK" 700; poke "$BR" brief T5 bar-T5
expect_eq "B5 a command promised 700 s leaves Lands-on" "Lands-on: e2.test.sh  # the landing runs these once" "$(grep '^Lands-on:' "$BD/bar-T5.md")"
expect_contains "B5b …named with its promise and the bar" '`bash%20e.test.sh` promises 700s, over the landing bar of 600s' "$(cat "$BD/bar-T5.md")"
expect_absent "B5c …and no suite is named so (beside B5b)" "over the landing bar" "$(cat "$BD/bar-T1.md" "$BD/bar-edit-T1.md")"
bar_cost e2.test.sh 700; poke "$BR" brief T5 bar-all-T5
expect_eq "B6 a suite over the bar beside it does not keep the command" "Lands-on: e2.test.sh  # the landing runs these once" "$(grep '^Lands-on:' "$BD/bar-all-T5.md")"
# The bar is judged at a quiet load, so the same kept lines print one verdict at any load.
bar_loaded() {  # <key> <seconds:load>... -> the key's three kept lines, each with its load
  local f="$BIONIC_GATE_DIR/cost/${BPK}%$1" l; shift; : > "$f"
  for l in "$@"; do printf '%s:%s:%s\n' "${l%%:*}" "$(date +%s)" "${l##*:}" >> "$f"; done
}
bar_at() {  # <busy now> <name> -> the brief of T5 rendered under that load
  BIONIC_PROBE_BUSY_CORES="$1" poke "$BR" brief T5 "$2"
}
bar_loaded "$BCK" 400:1 400:1 700:4; bar_loaded e2.test.sh 5:1 5:1 5:1
bar_at 5 bar-busyq-T5; bar_at 0 bar-calmq-T5
expect_eq "B7 a command whose kept lines promise 700 s at load 5 stays in Lands-on at load 5: the bar asks it quiet, 400 s" \
  'Lands-on: `bash%20e.test.sh`, e2.test.sh  # the landing runs these once' "$(grep '^Lands-on:' "$BD/bar-busyq-T5.md")"
expect_eq "B7b …and at load 0 the brief is the same" 'Lands-on: `bash%20e.test.sh`, e2.test.sh  # the landing runs these once' "$(grep '^Lands-on:' "$BD/bar-calmq-T5.md")"
expect_absent "B7c …and no line names a bar at either load" "landing bar" "$(cat "$BD/bar-busyq-T5.md" "$BD/bar-calmq-T5.md")"
bar_loaded "$BCK" 1000:1 1000:1 1000:1
bar_at 5 bar-busyo-T5; bar_at 0 bar-calmo-T5
expect_eq "B8 a command over the bar at a quiet load is left out at load 5" "Lands-on: e2.test.sh  # the landing runs these once" "$(grep '^Lands-on:' "$BD/bar-busyo-T5.md")"
expect_eq "B8b …and at load 0, the same" "Lands-on: e2.test.sh  # the landing runs these once" "$(grep '^Lands-on:' "$BD/bar-calmo-T5.md")"
expect_contains "B8c …named with its promise at load 5" '`bash%20e.test.sh` promises 1000s, over the landing bar of 600s' "$(cat "$BD/bar-busyo-T5.md")"
expect_contains "B8d …and at load 0 the same line" '`bash%20e.test.sh` promises 1000s, over the landing bar of 600s' "$(cat "$BD/bar-calmo-T5.md")"

section "§LANDS-ONE: a review-born row is born naming the suites its brief lands on (AC-3.1)"
LR="$(make_repo lands-one)"
( cd "$LR" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base )
LREC="$LR/.bionic/docs/record/wave-01-fixture"; LBD="$LREC/briefs"; mkdir -p "$LBD"
LP="$LR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${LP%/*}"
{ printf -- '---\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nworking-branch: wave/01-fixture\n---\n\n# fixture\n\n'
  plan_fixture_head
  printf '| T1 | 4 | build | the first build | — | 30 | REQ-1 | lib/a.sh, tests/a.test.sh | — |\n\n'
  printf '## T11 — a fix whose section names suites\n\nsuites: x.test.sh, y.test.sh\nlands-on: x.test.sh, y.test.sh\n\n'
  printf '## T14 — a fix whose section names a suite the gate promises long\n\nsuites: x.test.sh, y.test.sh\n\n'
  printf '## T12 — a fix whose section names none\n\nRulings: the Files name the suite.\n\n'
  printf '## T13 — a fix with no suite anywhere\n\nRulings: none.\n'
} > "$LP"
bind_marker "$LR" "$LP"
for n in 1 2 3 4; do printf 'run/v1|ev=step|n=%s|at=2026-11-01T00:0%s:00Z\n' "$n" "$n"; done > "$LREC/run.log"
printf 'run/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-11-01T00:05:00Z\n' >> "$LREC/run.log"
LPK="$(cd "$LR" && . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/gate.sh" 2>/dev/null && _gate_project)"
lo_cost() { printf '%s:%s\n' "$2" "$(date +%s)" > "$BIONIC_GATE_DIR/cost/${LPK}%$1"; }
lo_born() { printf '%s\n' "$LO_OUT" | /usr/bin/grep "task-add — $1 lands" | sed 's/^poker: //' || :; }
lo_lands() { grep '^Lands-on:' "$LBD/$1.md"; }
lo_cost x.test.sh 5; lo_cost y.test.sh 5
LO_REC="record/wave-01-fixture/critic.md"; LH="$(git -C "$LR" rev-parse HEAD)"
printf 'reviewed: %s..%s\nquestion: adversarial\nresult: fail\nscope: piece\n\nfindings: 4\n' "$LH" "$LH" > "$LR/.bionic/docs/$LO_REC"
for n in "1 1" "2 4" "3 2" "4 3"; do set -- $n; printf 'finding: %s S2 on lib/l%s.sh:1 a defect\n' "$1" "$2" >> "$LR/.bionic/docs/$LO_REC"; done
printf 'run/v1|ev=proof|kind=review|head=%s|evidence=%s|question=adversarial|reader=lo-adv|result=fail|scope=piece|at=2026-11-01T00:06:00Z\n' "$LH" "$LO_REC" >> "$LREC/run.log"
for n in "1 1" "2 4" "3 2" "4 3"; do set -- $n; printf 'shown: %s cat lib/l%s.sh\n' "$1" "$2" >> "$LR/.bionic/docs/$LO_REC"; done

ta_add "$LR" T11 4 build "Fix T11. The defect is gone." bionic:implementor '—' 30 REQ-1 "lib/l1.sh" --born "$LO_REC#1"
LO_OUT="$OUT"
expect_eq "LO0 setup: the row is born (exit 0)" "0" "$RC"
poke "$LR" brief T11 lo-T11
expect_eq "LO1 AC-3.1 the brief of a row whose section names suites lands on them" "Lands-on: x.test.sh, y.test.sh  # the landing runs these once" "$(lo_lands lo-T11)"
expect_eq "LO1b …and its birth names the same suites, not none" "task-add — T11 lands on x.test.sh, y.test.sh." "$(lo_born T11)"
expect_absent "LO1c …and does not say it lands none (beside LO1b, the same line)" "lands none" "$(lo_born T11)"

lo_cost y.test.sh 700
ta_add "$LR" T14 4 build "Fix T14. The defect is gone." bionic:implementor '—' 30 REQ-1 "lib/l4.sh" --born "$LO_REC#2"
LO_OUT="$OUT"
poke "$LR" brief T14 lo-T14
expect_eq "LO2 a suite over the landing bar stays in the brief's Lands-on" "Lands-on: x.test.sh, y.test.sh  # the landing runs these once" "$(lo_lands lo-T14)"
expect_contains "LO2b …and the birth names the same set" "task-add — T14 lands on x.test.sh, y.test.sh." "$(lo_born T14)"
expect_absent "LO2c …and names no bar (beside LO2b)" "over the landing bar" "$(lo_born T14)"

ta_add "$LR" T12 4 build "Fix T12. The defect is gone." bionic:implementor '—' 30 REQ-1 "lib/l2.sh, tests/f.test.sh" --born "$LO_REC#3"
LO_OUT="$OUT"
poke "$LR" brief T12 lo-T12
expect_eq "LO3 a section naming none falls back on the Files cell's suite in the brief" "Lands-on: f.test.sh  # the landing runs these once" "$(lo_lands lo-T12)"
expect_eq "LO3b …and the birth says the same" "task-add — T12 lands on f.test.sh." "$(lo_born T12)"

ta_add "$LR" T13 4 build "Fix T13. The defect is gone." bionic:implementor '—' 30 REQ-1 "lib/l3.sh" --born "$LO_REC#4"
LO_OUT="$OUT"
[ "$RC" = 0 ] || printf "   said: %s\n" "$OUT"
expect_contains "LO4 a code row that names no suite anywhere is still born saying it lands none" "task-add — T13 lands none — counts on the next green regression" "$(lo_born T13)"

section "§NAMES: a dispatch that binds a plan row names its row's rendered brief file (AC-6.1)"
NR="$(make_repo wall-names)"
( cd "$NR" && git checkout -q -b wave/01-fixture && git commit -q --allow-empty -m base )
mkdir -p "$NR/tests" "$NR/lib"; printf '#!/bin/bash\n' > "$NR/tests/n.test.sh"
NREC="$NR/.bionic/docs/record/wave-01-fixture"; NBD="$NREC/briefs"; mkdir -p "$NBD"
NP="$NR/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"; mkdir -p "${NP%/*}"
{ printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nrigor: double\nscale: wave\nworking-branch: wave/01-fixture\n---\n\n# fixture\n\n## Tasks\n\n'
  printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
  printf '| N1 | 4 | build | the wall reads its brief | — | 30 | REQ-6 | lib/n.sh, tests/n.test.sh, record/wave-01-fixture/N1.md | — |\n\n'
  printf '## N1 — the wall reads its brief\n\nRulings: the file is the contract.\n'
} > "$NP"
bind_marker "$NR" "$NP"
for n in 1 2 3 4; do printf 'run/v1|ev=step|n=%s|at=2026-10-04T00:0%s:00Z\n' "$n" "$n"; done > "$NREC/run.log"
printf 'run/v1|ev=approval|key=step3|by=fixture|said=approved|at=2026-10-04T00:05:00Z\n' >> "$NREC/run.log"
printf 'version=1\nkind=preflight-attestation\nsession_id=%s\nwritten_at=1785790000\nrepo=%s\n' "$SID" "$NR" > "$NR/.bionic/tmp/preflight-$SID.state"
chmod 600 "$NR/.bionic/tmp/preflight-$SID.state"
printf 'state=resting\nwhy=person\nat=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$NR/.bionic/tmp/watch-$SID.state"
: > "$TMPROOT/wall.jsonl"
WALL="${BIONIC_HOOKS_DIR}/dispatch-preflight.sh"
# No reader counts the wall's `launching` and `refused` lines, so WROW reads past them.
wall() {  # <name> <subagent type> <prompt> -> WV (allow|deny), WR (the deny reason), WROW (the live roster row, its clock off)
  local p; rm -f "$(roster_of "$NR")"
  p="$(jq -n --arg s "$SID" --arg c "$NR" --arg t "$TMPROOT/wall.jsonl" --arg n "$1" --arg y "$2" --arg pr "$3" \
    '{session_id:$s, transcript_path:$t, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Agent", tool_use_id:"toolu_wall",
      tool_input:{description:"a dispatch", subagent_type:$y, prompt:$pr, name:$n, run_in_background:true}}')"
  WOUT="$(printf '%s' "$p" | ( cd "$NR" && env CLAUDE_CODE_SESSION_ID="$SID" bash "$WALL" 2>"$TMPROOT/wall.err" ))"; WST=$?
  WR="$(printf '%s' "$WOUT" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""' 2>/dev/null)"
  if [ -n "$WR" ]; then WV=deny; elif [ "$WST" -eq 0 ]; then WV=allow; else WV="exit$WST"; WR="$(cat "$TMPROOT/wall.err")"; fi
  WROW="$(grep -v '^#' "$(roster_of "$NR")" 2>/dev/null | grep -vE '^roster-state/[^|]*\|status=(launching|refused)\|' | tail -1 | tr '|' '\n' | grep -v '^launched_at=' | tr '\n' '|')"
}
said_as() {  # <the verdict a row expects> -> it, or the verdict given with the wall's own words
  if [ "$WV" = "$1" ]; then printf '%s' "$1"; else printf '%s — %s' "$WV" "$WR"; fi
}
poke "$NR" brief N1 w01-N1
NB=".bionic/docs/record/wave-01-fixture/briefs/w01-N1.md"
expect_eq "N0 setup: the row's brief renders (exit 0)" "0" "$RC"
wall w01-N1 bionic:implementor "$NB
Read the file whole before your first act."
expect_eq "N1 a row dispatch whose prompt names its rendered brief file is admitted" "allow" "$(said_as allow)"
expect_contains "N1b …and the roster row carries the brief's path" "|brief=$NB|" "|$WROW"
expect_regex "N1c …and its sum" '\|brief_sum=[0-9a-f]{64}\|' "|$WROW"
NCONTRACT="$WROW"
wall w01-N1 bionic:implementor "$(tail -n +2 "$NR/$NB")"
expect_eq "N2 the same row dispatched with its brief pasted and no file named is refused" "deny" "$(said_as deny)"
expect_contains "N2b …the refusal names the render that fixes it" "session-poker.sh brief N1 w01-N1" "$WR"
expect_absent "N2c …and no live roster row is written (beside N1's, the same reader)" "name=w01-N1" "$WROW"
cp "$NR/$NB" "$NBD/w01-N1-r2.md"
wall w01-N1-r2 bionic:implementor ".bionic/docs/record/wave-01-fixture/briefs/w01-N1-r2.md"
expect_eq "N3 a brief rendered for another name is refused" "deny" "$(said_as deny)"
expect_contains "N3b …the refusal names the name it was rendered for" "w01-N1" "$WR"
wall w01-research bionic:researcher "Read lib/n.sh and say what it does.
Suites: none
Expected artifact: .bionic/docs/record/wave-01-fixture/research-n.md"
expect_eq "N4 a read-only dispatch that binds no row needs no brief file" "allow" "$(said_as allow)"
expect_contains "N4b …its row is written (the same reader as N1b)" "|name=w01-research|" "|$WROW"
expect_absent "N4c …and carries no brief path" "brief=" "$WROW"

section "§SPELL: a brief rendered from a row whose files are spelled from the docs root is admitted (AC-16.2)"
sed -i.bak 's#^\(| N1 .*\)$#\1\n| N2 | 4 | build | a record only | — | 30 | REQ-6 | record/wave-01-fixture/N2.md | — |#' "$NP"; printf '\n## N2 — a record only\n\nRulings: the record is prose.\n' >> "$NP"
for sp in record/wave-01-fixture/N2.md .bionic/docs/record/wave-01-fixture/N2.md; do
  sed -i.bak "s#^\(| N2 .*| REQ-6 | \)[^|]*|#\1$sp |#" "$NP"; poke "$NR" brief N2 w01-N2; NB2=".bionic/docs/record/wave-01-fixture/briefs/w01-N2.md"
  expect_contains "SP setup: the brief says it lands on no suite ($sp)" "Lands-on: none" "$(cat "$NR/$NB2")"
  wall w01-N2 bionic:implementor "$NB2"
  expect_eq "SP the wall admits the tool's own brief for a row whose Files is $sp" "allow" "$(said_as allow)"
done

section "§PROSE: with one brief file, the prompt's prose changes neither the verdict nor the contract (AC-6.2)"
wall w01-N1 bionic:implementor "$NB
Suites: other.test.sh, c.test.sh
Files: lib/zzz.sh
Lands-on: other.test.sh"
expect_eq "P1 a prompt whose prose names other suites gets the same verdict" "allow" "$(said_as allow)"
expect_eq "P2 …and the same roster contract, row for row" "$NCONTRACT" "$WROW"
expect_contains "P2b setup: the contract holds the brief's suites, read from the row" "|suites_allowed=n.test.sh|" "|$WROW"

section "§SUM: a brief edited after rendering is refused; an old roster row asks for no sum"
printf 'Files: lib/zzz.sh\n' >> "$NR/$NB"
wall w01-N1 bionic:implementor "$NB"
expect_eq "S1 a brief edited after its render is refused" "deny" "$(said_as deny)"
expect_contains "S1b …the refusal says the sum differs and names the render" "session-poker.sh brief N1 w01-N1" "$WR"
poke "$NR" brief N1 w01-N1
wall w01-N1 bionic:implementor "$NB"
expect_eq "S2 rendered again, it is admitted" "allow" "$(said_as allow)"
{ printf '<!-- brief: rendered from row N1 for w01-N1; render it again to change it, never edit it -->\n'; tail -n +2 "$NR/$NB"; } > "$TMPROOT/nosum.md"
cp "$TMPROOT/nosum.md" "$NR/$NB"
wall w01-N1 bionic:implementor "$NB"
expect_eq "S3 a brief rendered before its sum was written is refused, to be rendered again" "deny" "$(said_as deny)"
expect_contains "S3b …naming the render" "session-poker.sh brief N1 w01-N1" "$WR"
poke "$NR" brief N1 w01-N1; wall w01-N1 bionic:implementor "$NB"
expect_eq "S3c …and the render replaces that file, which is then admitted" "0|allow" "$RC|$(said_as allow)"
printf "done\n" > "$NR/n-done.md"
new_roster "$NR"; s30_row "$NR" row=N1 lands_on=n.test.sh "deliverable=$NR/n-done.md" "$(said "$NR" w1)"
expect_absent "S4 setup: the old row carries neither a brief path nor a sum" "brief" "$(s30_last "$NR")"
expect_contains "S4b setup: …read by the same reader that finds its row" "|row=N1|" "$(s30_last "$NR")"
rc_said() { if [ "$RC" = 0 ]; then echo 0; else echo "$RC $OUT"; fi; }
poke "$NR" amend w1 --files+ lib/z.sh --reason 'one more file'
expect_eq "S5 amend on such a row is not refused" "0" "$(rc_said)"
poke "$NR" hold w1 "kept on purpose"
expect_eq "S6 hold on such a row is not refused" "0" "$(rc_said)"

section "§LIFT: the brief file is a row dispatch's contract, and no prose is lifted"
BLIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/brief.sh"
# read from the deletion list, so no line of this suite spells a removed function
BLIFT="$(/usr/bin/grep -o '`[a-z_]*`' "${BIONIC_SCRIPTS_DIR}/tests/fixtures/deletion-list.txt" | tr -d '`' | /usr/bin/grep -E '^(lift|brief)_' | paste -sd' ' -)"
expect_eq "L1 the library keeps the one reader and the file check, and defines no lift, grammar or advisory" \
  "3|brief_contract brief_file_read" "$(printf '%s\n' $BLIFT | grep -c .)|$(bash -c '. "$1" >/dev/null 2>&1 || exit 9
  for f in $2 _brief_lift_awk brief_files_entry brief_contract brief_file_read; do
    declare -F "$f"; done | tr "\n" " " | sed "s/ $//"' _ "$BLIB" "$BLIFT")"
poke "$NR" brief N1 w01-N1
wall w01-N1 bionic:implementor "$NB"
NCONTRACT="$WROW"
BC="$(bash -c '. "$1" >/dev/null 2>&1; brief_contract "$(cat "$2")"' _ "$BLIB" "$NR/$NB")"
expect_contains "L2 setup: the one reader reads the file's Files" "files=lib/n.sh,tests/n.test.sh" "$BC"
for k in files deliverable duration row lands_on; do
  expect_contains "L2 the roster's ${k}= is the brief file's, as the one reader reads it" \
    "|${k}=$(printf '%s\n' "$BC" | sed -n "s/^${k}=//p" | head -1)|" "|$WROW"
done
expect_contains "L2b …and its suites are the file's Suites:" "|suites_allowed=n.test.sh|" "|$WROW"
expect_eq "L2c a rendered brief's Lands-on line says the landing runs its suites once" "Lands-on: n.test.sh  # the landing runs these once" "$(grep '^Lands-on:' "$NR/$NB")"
expect_eq "L2d …and the one reader lands on the suites alone" "lands_on=n.test.sh" "$(printf '%s\n' "$BC" | grep '^lands_on=')"
wall w01-N1 bionic:implementor "$NB
Deliverable-waiver: a report by message
Done marker: .bionic/docs/record/wave-01-fixture/done.md
Lands-red: n.test.sh until ext:ci
Red-evidence: record/wave-01-fixture/N1-red.md
Re-executes: \`make check\`
Questions: evidence
Subprocess claim: \`gh run watch\`"
expect_eq "L3 a label typed only in the prompt's prose changes neither the verdict" "allow" "$(said_as allow)"
expect_eq "L3b …nor the roster contract, row for row" "$NCONTRACT" "$WROW"
expect_contains "L3c setup: the contract read is the file's (beside L3b, the same reader)" "|row=N1|" "|$WROW"
NBS="$(printf '%s' "$WROW" | tr '|' '\n' | sed -n 's/^brief_sum=//p')"
new_roster "$NR"; s30_row "$NR" row=N1 lands_on=n.test.sh "brief=$NB" "brief_sum=$NBS" "deliverable=$NR/n-done.md" "$(said "$NR" w1)"
expect_contains "L4 setup: the row carries the brief's path and sum" "|brief=$NB|brief_sum=$NBS" "$(s30_last "$NR")"
poke "$NR" amend w1 --files+ lib/z.sh --reason 'one more file'
expect_eq "L4b amend writes its row (exit 0)" "0" "$(rc_said)"
expect_contains "L4c …and the amended row keeps the brief's path and sum" "|brief=$NB|brief_sum=$NBS" "$(s30_last "$NR")"
poke "$NR" hold w1 "kept on purpose"
expect_eq "L5 hold writes its row (exit 0)" "0" "$(rc_said)"
expect_contains "L5b …and the held row keeps them" "|brief=$NB|brief_sum=$NBS" "$(s30_last "$NR")"
poke "$NR" extend w1 "more to do"
expect_eq "L6 extend writes its row (exit 0)" "0" "$(rc_said)"
expect_contains "L6b …and the extended row keeps them" "|brief=$NB|brief_sum=$NBS" "$(s30_last "$NR")"

finish
