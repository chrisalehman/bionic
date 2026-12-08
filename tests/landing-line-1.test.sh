#!/bin/bash
# tests/landing-line-1.test.sh — the landing line, part 1 of 3; parts 2 and 3 are tests/landing-line-2.test.sh and tests/landing-line-3.test.sh.
# Usage: bash tests/landing-line-1.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"

ll_carrier_env

section "§READY: ready is one verb and the writer's last act (AC-1.1)"
world_cost a.test.sh 5 0.5 5; world_cost b.test.sh 5 0.5 5
RR="$(ll_rworld)"; HR="$(ll_head "$RR")"; T1R="$(git -C "$RR/.worktrees/T1" rev-parse HEAD)"
: > "$(world_verbs)"
ll_verb "$RR" T1
KR="$(ll_ev "$RR" candidate | head -1)"; KR="$(ll_field "$KR" commit)"
expect_eq "(r1) ready exits 0" "0" "$LL_RC"
expect_nonempty "(r1-pre) a candidate was built" "$KR"
expect_regex "(r2) the entry: the ready event, with the row, the roster name, the suites, the debt, the session of its launch line, the debt's token and its time" \
  "^run/v1\\|ev=ready\\|row=T1\\|name=wx-T1\\|commit=${T1R}\\|branch=wt/T1\\|tree=${RR}/.worktrees/T1\\|suites=a.test.sh\\|debt=-\\|sid=${WORLD_SID}\\|until=-\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" \
  "$(ll_ev "$RR" ready | log_untag)"
expect_eq "(r2) …and it is the first line the landing wrote to the log" "ready" "$(ll_acts "$RR" | head -1 | cut -d'|' -f2 | sed 's/^ev=//')"
expect_eq "(r3) the verb log holds the one verb, ready" "ready" "$(cat "$(world_verbs)")"
expect_eq "(r4) the branch is the candidate: the row merged onto the accepted head" "$KR $HR $T1R" \
  "$(ll_head "$RR") $(git -C "$RR" rev-parse "$KR^1") $(git -C "$RR" rev-parse "$KR^2")"
expect_regex "(r4) …proved by a green verdict on that candidate, its log under the record directory" \
  "^run/v1\\|ev=verdict\\|row=T1\\|commit=${KR}\\|suite=a.test.sh\\|result=green\\|log=${RR}/.bionic/docs/record/wave-x/line/T1-a-${KR:0:12}.log\\|" \
  "$(ll_ev "$RR" verdict)"
expect_contains "(r4) …the log holds the suite's own end line" "a.test.sh: 1/1 passed" \
  "$(cat "$RR/.bionic/docs/record/wave-x/line/T1-a-${KR:0:12}.log" 2>/dev/null)"
expect_false "(r4) …and the landing tree's hold is freed" test -e "$RR/.bionic/tmp/landing/1.held"
RR2="$(ll_world)"
ll_launch "$RR2" T1 'a, b.test.sh' lands_red='b.test.sh until T9'
ll_verb "$RR2" T1
expect_eq "(r5) suites and the debt are read off the launch line" "a.test.sh,b.test.sh b.test.sh" \
  "$(E="$(ll_ev "$RR2" ready)"; printf '%s %s' "$(ll_field "$E" suites)" "$(ll_field "$E" debt)")"
expect_eq "(r5) …and each suite is run on the candidate" "a.test.sh:green b.test.sh:green" \
  "$(ll_ev "$RR2" verdict | sed 's/.*|suite=\([^|]*\)|result=\([^|]*\)|.*/\1:\2/' | tr '\n' ' ' | sed 's/ $//')"
RR3="$(ll_world)"
printf '%s|row=T1\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$RR3")")" \
  >> "$RR3/.bionic/tmp/roster-$WORLD_SID.state"
ll_verb "$RR3" T1
expect_eq "(r6) a launch line naming no lands_on is refused (exit 2)" "2" "$LL_RC"
expect_contains "(r6) …saying so" "REFUSED reason=no-lands-on row=T1 name=wx-T1" "$LL_OUT"
expect_eq "(r6) …and nothing is appended: the log holds the world's nine events and no act" "9|" "$(grep -c . "$(ll_log "$RR3")")|$(ll_acts "$RR3")"
# A RUN OPEN AT UPGRADE: a launch row 1.12.0 wrote carries `suites_allowed=` and no
# `row=` or `lands_on=`; ready reads its suites from there. A row naming none is refused, with the hand landing.
RR4="$(ll_world)"
printf '%s\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$RR4")" \
  suites_allowed=a.test.sh suites_source=declared)" >> "$RR4/.bionic/tmp/roster-$WORLD_SID.state"
ll_verb "$RR4" T1
expect_eq "(r6b) a 1.12.0 launch row (suites_allowed=, no row=, no lands_on=) lands by ready (exit 0)" "0" "$LL_RC"
expect_eq "(r6b) …on the suites it allowed" "a.test.sh" "$(ll_field "$(ll_ev "$RR4" ready)" suites)"
RR5="$(ll_world)"
printf '%s|row=T1|lands_on=a.test.sh\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$RR5")" \
  suites_allowed=b.test.sh suites_source=declared)" >> "$RR5/.bionic/tmp/roster-$WORLD_SID.state"
ll_verb "$RR5" T1
expect_eq "(r6c) a row naming both reads lands_on=, not suites_allowed=" "0 a.test.sh" "$LL_RC $(ll_field "$(ll_ev "$RR5" ready)" suites)"
RR6="$(ll_world)"
printf '%s\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$RR6")" \
  suites_allowed= suites_source=declared)" >> "$RR6/.bionic/tmp/roster-$WORLD_SID.state"
ll_verb "$RR6" T1
expect_eq "(r6d) a 1.12.0 row that names no suite (suites_allowed= empty) is refused (exit 2)" "2" "$LL_RC"
expect_contains "(r6d) …naming the row" "REFUSED reason=no-lands-on row=T1 name=wx-T1" "$LL_OUT"
expect_contains "(r6d) …and the hand landing" "--by-hand --reason '<why>'" "$LL_OUT"
expect_eq "(r6d) …and nothing is appended: the log holds the world's nine events and no act" "9|" "$(grep -c . "$(ll_log "$RR6")")|$(ll_acts "$RR6")"
ll_launch "$RR6" T1 none
ll_verb "$RR6" T1
expect_true "(r6d-control) …while the same tree, its launch row naming lands_on=none, lands and the log exists" test -e "$(ll_log "$RR6")"
RR6b="$(ll_world)"
printf '%s\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$RR6b")" \
  suites_allowed='none docs only' suites_source=declared)" >> "$RR6b/.bionic/tmp/roster-$WORLD_SID.state"
ll_verb "$RR6b" T1
expect_eq "(r6d2) suites_allowed=none on a 1.12.0 row is an absence, not a waiver: refused (exit 2), naming its key" "2 yes" \
  "$LL_RC $(printf '%s' "$LL_OUT" | grep -qF "REFUSED reason=no-lands-on row=T1 name=wx-T1 suites_allowed=none docs only — " && echo yes || echo no)"
ll_launch "$RR6b" T1 'none docs only'
ll_verb "$RR6b" T1
expect_eq "(r6d3) …while the same tree, lands_on=none <why> (a declared waiver) publishes with no run (the one parser, the key's meaning)" "0 none 0" \
  "$LL_RC $(ll_field "$(ll_ev "$RR6b" ready)" suites) $(ll_ev "$RR6b" verdict | awk 'END { print NR }')"

ll_roster() { printf '%s/.bionic/tmp/roster-%s.state' "$1" "$WORLD_SID"; }
ll_wrow() {
  local r="$1"
  shift
  printf '%s\n' "$(roster_row_fixture session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$r")" \
    suites_source=declared "$@")" >> "$(ll_roster "$r")"
}
ll_wide() {
  ll_wrow "$1" status=intended suites_allowed=a.test.sh
  ll_wrow "$1" status=identified suites_allowed=a.test.sh
  [ -z "${3:-}" ] || ll_wrow "$1" status=identified suites_allowed=a.test.sh "$3"
  ll_wrow "$1" status=identified suites_allowed="$2" amended='2026-10-07T00:00:00Z widened'
}
ll_verdicts() {
  local k
  k="$(ll_field "$(ll_ev "$1" candidate | head -1)" commit)"
  ll_ev "$1" verdict | grep -F "|commit=${k}|" | sed 's/.*|suite=\([^|]*\)|result=\([^|]*\)|.*/\1:\2/' | tr '\n' ' ' | sed 's/ $//'
}
RM1="$(ll_world)"; HM1="$(ll_head "$RM1")"
ll_wide "$RM1" 'a.test.sh b.test.sh'
ll_redsuite "$RM1" T1 b
ll_verb "$RM1" T1
KM1="$(ll_field "$(ll_ev "$RM1" candidate)" commit)"
expect_eq "(r6e) a row amended to a b, b red on the candidate: ready exits 1, RED naming b" \
  "1 RED T1 b.test.sh $RM1/.bionic/docs/record/wave-x/line/T1-b-${KM1:0:12}.log" "$LL_RC $(printf '%s\n' "$LL_OUT" | head -1)"
expect_eq "(r6e) …proved on the amended set, both suites run" "a.test.sh,b.test.sh a.test.sh:green b.test.sh:red b.test.sh:red" \
  "$(ll_field "$(ll_ev "$RM1" ready)" suites) $(ll_verdicts "$RM1")"
expect_eq "(r6e) …and nothing is published" "$HM1" "$(ll_head "$RM1")"
RM2="$(ll_world)"
ll_wide "$RM2" 'a.test.sh b.test.sh'
ll_verb "$RM2" T1
expect_eq "(r6f) the same row, every suite green: LANDED (exit 0)" "0 LANDED" "$LL_RC $(printf '%s\n' "$LL_OUT" | head -1 | cut -d' ' -f1)"
expect_eq "(r6f) …on both suites of the amended set, the stamp read for neither" "a.test.sh,b.test.sh a.test.sh:green b.test.sh:green" \
  "$(ll_field "$(ll_ev "$RM2" ready)" suites) $(ll_verdicts "$RM2")"
RM3="$(ll_world)"
ll_wrow "$RM3" status=identified suites_allowed='a.test.sh b.test.sh' adopted_from=99999999-0000-4000-8000-000000000000
ll_redsuite "$RM3" T1 b
ll_verb "$RM3" T1
expect_eq "(r6g) an adopted row (adopted_from=, no launch row) stands as the launch row: proved on its suites, b red" \
  "1 a.test.sh,b.test.sh a.test.sh:green b.test.sh:red b.test.sh:red" "$LL_RC $(ll_field "$(ll_ev "$RM3" ready)" suites) $(ll_verdicts "$RM3")"
RM3b="$(ll_world)"
grep -v '|name=wx-T1|' "$(ll_roster "$RM3b")" > "$(ll_roster "$RM3b").n" && mv "$(ll_roster "$RM3b").n" "$(ll_roster "$RM3b")"
ll_verb "$RM3b" T1
expect_eq "(r6g) …while a roster with no row of the agent is refused no-launch-row (exit 2)" "2" "$LL_RC"
expect_contains "(r6g) …naming the row" "REFUSED reason=no-launch-row row=T1 roster=" "$LL_OUT"
ll_wrow "$RM3b" status=identified suites_allowed=a.test.sh adopted_from=99999999-0000-4000-8000-000000000000
ll_verb "$RM3b" T1
expect_eq "(r6g) …and the same tree with an adopted row of the agent lands (exit 0)" "0 a.test.sh" "$LL_RC $(ll_field "$(ll_ev "$RM3b" ready)" suites)"
K3B="$(ll_field "$(ll_ev "$RM3b" published)" commit)"
expect_nonempty "(r6g2-pre) the adopted row's landing was published" "$K3B"
expect_contains "(r6g2) the adopted-only row's landing is marked on its roster row (the mark reads the row the wall reads)" "|landed=${K3B}|" \
  "$(grep '|name=wx-T1|' "$(ll_roster "$RM3b")" | tail -1)"
expect_contains "(r6g2) …and the owed line is printed, naming the agent" "owed: stop wx-T1" "$LL_OUT"
# The launch line is wx-T1; the agent's latest row carries the same id as wx-T1b, so the mark goes to wx-T1b's row, never the launch
# line's name.
# fails-when: the landing is marked on wx-T1 while wx-T1b, the writer the landing was held to, carries none.
RM3c="$(ll_world)"
grep -v '|name=wx-T1|' "$(ll_roster "$RM3c")" > "$(ll_roster "$RM3c").n" && mv "$(ll_roster "$RM3c").n" "$(ll_roster "$RM3c")"
ll_wrow "$RM3c" status=intended suites_allowed=a.test.sh
printf '%s\n' "$(roster_row_fixture session="$WORLD_SID" name=wx-T1b agent_id=b00T1 plan="$(ll_plan "$RM3c")" \
  suites_source=declared status=identified suites_allowed=a.test.sh adopted_from=99999999-0000-4000-8000-000000000000)" \
  >> "$(ll_roster "$RM3c")"
ll_verb "$RM3c" T1
K3C="$(ll_field "$(ll_ev "$RM3c" published)" commit)"
expect_eq "(r6g3-pre) the row whose id moved to wx-T1b lands (exit 0)" "0" "$LL_RC"
expect_nonempty "(r6g3-pre) …and its landing was published" "$K3C"
expect_contains "(r6g3) the landing is marked on wx-T1b, the writer the landing was held to" "|landed=${K3C}|" \
  "$(grep '|name=wx-T1b|' "$(ll_roster "$RM3c")" | tail -1)"
expect_eq "(r6g3) …and the launch line's name carries no mark (r6g3 is the positive, same roster)" "" \
  "$(grep '|name=wx-T1|' "$(ll_roster "$RM3c")" | grep -F "|landed=${K3C}|")"
RM4="$(ll_world)"
ll_wide "$RM4" 'a.test.sh b.test.sh' held='2026-10-07T00:10:00Z waiting on T2'
ll_wrow "$RM4" status=identified suites_allowed='a.test.sh b.test.sh' extended='2026-10-07T00:20:00Z more time'
ll_redsuite "$RM4" T1 b
ll_verb "$RM4" T1
expect_eq "(r6h) a hold and an extend after the amend: still the amended set, b red (exit 1)" \
  "1 a.test.sh,b.test.sh a.test.sh:green b.test.sh:red b.test.sh:red" "$LL_RC $(ll_field "$(ll_ev "$RM4" ready)" suites) $(ll_verdicts "$RM4")"
RM4b="$(ll_world)"
ll_wrow "$RM4b" status=intended suites_allowed=a.test.sh
ll_wrow "$RM4b" status=identified suites_allowed=a.test.sh held='2026-10-07T00:10:00Z waiting on T2'
ll_wrow "$RM4b" status=identified suites_allowed=a.test.sh extended='2026-10-07T00:20:00Z more time'
ll_wrow "$RM4b" status=identified suites_allowed='a.test.sh b.test.sh' amended='2026-10-07T00:30:00Z widened'
ll_redsuite "$RM4b" T1 b
ll_verb "$RM4b" T1
expect_eq "(r6h) a hold and an extend BETWEEN the launch and the amend: the same" \
  "1 a.test.sh,b.test.sh a.test.sh:green b.test.sh:red b.test.sh:red" "$LL_RC $(ll_field "$(ll_ev "$RM4b" ready)" suites) $(ll_verdicts "$RM4b")"
RM4c="$(ll_world)"
ll_wide "$RM4c" 'a.test.sh b.test.sh'
ll_wrow "$RM4c" status=identified suites_allowed='a.test.sh b.test.sh' amended='2026-10-07T00:30:00Z widened' \
  landed=0123456789abcdef0123456789abcdef01234567 landed_at=2026-10-07T00:40:00Z
ll_verb "$RM4c" T1
expect_eq "(r6h) …and a landed mark after the amend: the same (exit 0)" "0 a.test.sh,b.test.sh" \
  "$LL_RC $(ll_field "$(ll_ev "$RM4c" ready)" suites)"
# One suite-name parser, the label's (brief.sh, `Lands-on:`): a bare name with or without `.test.sh`, a path by its
# basename; `run.sh` (the budget's full-runner token) is no suite. The refusal names the key the value came from.
RM5="$(ll_world)"
ll_wrow "$RM5" status=intended suites_allowed='a.test.sh run.sh'
ll_verb "$RM5" T1
expect_eq "(r6i) suites_allowed= naming run.sh is refused, naming that key (exit 2)" "2" "$LL_RC"
expect_contains "(r6i) …lands-on-unreadable, the row and suites_allowed=, not lands_on=" \
  "REFUSED reason=lands-on-unreadable row=T1 suites_allowed=a.test.sh run.sh" "$LL_OUT"
expect_contains "(r6i) …with the hand landing" "--by-hand --reason '<why>'" "$LL_OUT"
expect_eq "(r6i) …and nothing is appended: the log holds the world's nine events and no act" "9|" "$(grep -c . "$(ll_log "$RM5")")|$(ll_acts "$RM5")"
ll_wrow "$RM5" status=identified suites_allowed=a.test.sh amended='2026-10-07T00:30:00Z narrowed'
ll_verb "$RM5" T1
expect_eq "(r6i) …while the same tree, its current row naming a.test.sh, lands (exit 0)" "0 a.test.sh" \
  "$LL_RC $(ll_field "$(ll_ev "$RM5" ready)" suites)"
RM6="$(ll_world)"
ll_launch "$RM6" T1 'tests/a.test.sh run.sh'
ll_verb "$RM6" T1
expect_eq "(r6j) lands_on= naming run.sh is refused naming lands_on= (exit 2)" "2 REFUSED reason=lands-on-unreadable row=T1 lands_on=tests/a.test.sh run.sh" \
  "$LL_RC $(printf '%s' "$LL_OUT" | sed 's/^spawn-worktree: //; s/ — .*//')"
expect_eq "(r6j) …and nothing is appended: the log holds the world's nine events and no act" "9|" "$(grep -c . "$(ll_log "$RM6")")|$(ll_acts "$RM6")"
ll_launch "$RM6" T1 'tests/a.test.sh a'
ll_verb "$RM6" T1
expect_eq "(r6j) …while the same tree, its row naming a path and a bare name, lands on each as named, the path kept (exit 0)" "0 tests/a.test.sh,a.test.sh" \
  "$LL_RC $(ll_field "$(ll_ev "$RM6" ready)" suites)"
RM7="$(ll_world)"; HM7="$(ll_head "$RM7")"
ll_wide "$RM7" 'a.test.sh b.test.sh'
ll_redsuite "$RM7" T1 b
anchor fn payload/scripts/lib/line.sh '_line_current_row ' line_row_writer 'false '
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=line_row_writer ll_drive "$RM7" T1 "$WORLD_ROOT/m7-T1.out"
ll_wait_file "$WORLD_ROOT/m7-T1.out.rc" 300
expect_eq "(r6em-pre) the mutant ran: the row entered the line, proved on a.test.sh alone" "a.test.sh a.test.sh:green" \
  "$(ll_field "$(ll_ev "$RM7" ready)" suites) $(ll_verdicts "$RM7")"
expect_eq "(r6em) MUTANT the launch-row read restored: the amended row lands with b unrun, red on the branch (the row can fail)" \
  "0 yes" "$(cat "$WORLD_ROOT/m7-T1.out.rc" 2>/dev/null) $([ "$(ll_head "$RM7")" != "$HM7" ] && echo yes || echo no)"
RM8="$(ll_world)"
printf '%s|row=T1|lands_on=a.test.sh\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$RM8")" \
  suites_allowed=b.test.sh suites_source=declared)" >> "$(ll_roster "$RM8")"
LL_MUTANT='s/\[ -n "\$v" \] || {/false || {/' LL_MUTANT_FN=_line_lands ll_drive "$RM8" T1 "$WORLD_ROOT/m8-T1.out"
ll_wait_file "$WORLD_ROOT/m8-T1.out.rc" 300
expect_eq "(r6cm) MUTANT suites_allowed= wins over lands_on=: the row is proved on b.test.sh (the row can fail)" "b.test.sh" \
  "$(ll_field "$(ll_ev "$RM8" ready)" suites)"
RM9="$(ll_world)"
printf '%s\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$RM9")" \
  suites_allowed=none suites_source=declared)" >> "$(ll_roster "$RM9")"
LL_MUTANT='s/\[ "\$key" = lands_on \] || return 3/:/' LL_MUTANT_FN=_line_lands ll_drive "$RM9" T1 "$WORLD_ROOT/m9-T1.out"
ll_wait_file "$WORLD_ROOT/m9-T1.out.rc" 300
expect_eq "(r6dm) MUTANT the absence arm removed: suites_allowed=none lands with no run (the row can fail)" "0 none" \
  "$(cat "$WORLD_ROOT/m9-T1.out.rc" 2>/dev/null) $(ll_field "$(ll_ev "$RM9" ready)" suites)"
expect_eq "(r6k) the suite-name parser: names, paths, run.sh, none" \
  "a.test.sh|a.test.sh,b.test.sh|tests/a.test.sh|none|FAIL|FAIL|FAIL" \
  "$(_line_suites a)|$(_line_suites 'a.test.sh, b')|$(_line_suites tests/a.test.sh)|$(_line_suites 'none docs')|$(_line_suites run.sh || echo FAIL)|$(_line_suites 'a.b' || echo FAIL)|$(_line_suites -x || echo FAIL)"
expect_eq "(r6k2) …a path keeps its directories, one spelling per file; no .., no absolute path, no empty or . directory" \
  "tests/a.test.sh|./a.test.sh|d/x.test.sh,x.test.sh|FAIL|FAIL|FAIL|FAIL|FAIL" \
  "$(_line_suites './tests/a, tests/a.test.sh')|$(_line_suites ./a)|$(_line_suites 'd/x x')|$(_line_suites ../a.test.sh || echo FAIL)|$(_line_suites /d/a.test.sh || echo FAIL)|$(_line_suites d//a.test.sh || echo FAIL)|$(_line_suites d/./a.test.sh || echo FAIL)|$(_line_suites d/run.sh || echo FAIL)"

section "§TOO-LONG: the bar judges a suite by what the row's edit does to its cost, read per blob; a command whole"
ky_key() { ( cd "$WORLD_ROOT" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && . "$REPO/payload/scripts/lib/line.sh" 2>/dev/null && _line_gate_key "$1" ); }
tl_said() { printf '%s %s %s' "$LL_RC" "$(printf '%s\n' "$LL_OUT" | awk '/^too-long /{ print $1 }')" "$(ll_ev "$1" ready | awk 'END { print NR }')"; }
tl_edit() { printf '# edit\n' >> "$1/.worktrees/T1/tests/a.test.sh"; git -C "$1/.worktrees/T1" commit -qam "T1: a edited"; }
CKEY="$(ky_key '`bash%20c.test.sh`')"
RL0="$(ll_world)"; ll_launch "$RL0" T1 a.test.sh; ( cd "$RL0" && world_cost a.test.sh 700 ); ll_verb "$RL0" T1
expect_eq "(tl1) a row whose unedited suite is recorded at 700 s lands (rc, too-long, readies)" "0  1" "$(tl_said "$RL0")"
RL1="$(ll_world)"; ll_launch "$RL1" T1 a.test.sh; tl_edit "$RL1"; ( cd "$RL1" && world_cost a.test.sh 700 ); ll_verb "$RL1" T1
expect_eq "(tl1b) …edited, no run at the row's blob: refused" "1 too-long 0" "$(tl_said "$RL1")"
RL="$(ll_world)"; ll_launch "$RL" T1 '`bash%20c.test.sh`'; ( cd "$RL" && world_cost "$CKEY" 700 ); ll_verb "$RL" T1
expect_eq "(tl1c) a command, no file, promising 700 s: refused" "1 too-long 0" "$(tl_said "$RL")"
RL5="$(ll_world)"; ll_launch "$RL5" T1 a.test.sh; tl_edit "$RL5"
TLA="$(git -C "$RL5" rev-parse wave/x:tests/a.test.sh)"; TLR="$(git -C "$RL5" rev-parse wt/T1:tests/a.test.sh)"
TLF="$BIONIC_GATE_DIR/cost/$( cd "$RL5" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && _gate_project )%a.test.sh"
tl_seed() { : > "$TLF"; for l in "$@"; do printf '%s:1:0:1:%s\n' "${l%%@*}" "${l#*@}" >> "$TLF"; done; }
TL_PAST0="past the bar's rule of 0s: split it with amend wx-T1 --lands"
tl_bar() {
  ( cd "$RL5" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && . "$REPO/payload/scripts/lib/line.sh" 2>/dev/null && _gate_store >/dev/null 2>&1 \
      && _line_too_long a.test.sh "$RL5/.worktrees/T1" "$RL5" "$(ll_head "$RL5")" "$(git -C "$RL5" rev-parse wt/T1)" "$(ll_plan "$RL5")" wx-T1 )
}
tl_seed "400@$TLA" "400@$TLA" "700@$TLR"
expect_eq "(tl3) an edit taking the suite from 400 s to 700 s: refused" "too-long a.test.sh 700s — $TL_PAST0 a.test.sh=<new>,<new>" "$(tl_bar)"
tl_seed "700@$TLA" "700@$TLA" "700@$TLR"
expect_eq "(tl3b) …from 700 s to 700 s: nothing (beside tl3)" "" "$(tl_bar)"
# Three slow gate runs of the accepted blob; the row's own run is kept beside them.
tl_run() {
  ( cd "$1" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && gate_ask_here tl-id work a.test.sh >/dev/null 2>&1 \
      && [ -n "$GATE_ASK_ID" ] && world_tick "$2" && gate_end "$GATE_ASK_ID" 0 )
}
: > "$TLF"; cp "$BIONIC_NOW_FILE" "$WORLD_ROOT/clock.tl"
tl_run "$RL5/.worktrees/T1" 400; for i in 1 2 3; do tl_run "$RL5" 1257; done
cp "$WORLD_ROOT/clock.tl" "$BIONIC_NOW_FILE"
expect_eq "(tl5-pre) gate_end writes each run's blob and keeps three a blob" "400:$TLR 1257:$TLA 1257:$TLA 1257:$TLA" \
  "$(awk -F: '{ printf "%s%s:%s", (NR > 1 ? " " : ""), $1, $5 }' "$TLF")"
expect_eq "(tl5-pre2) …the newest three, read with no blob, promise 1,257 s" "1257" \
  "$( cd "$RL5" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && . "$REPO/payload/scripts/lib/line.sh" 2>/dev/null && _gate_store >/dev/null 2>&1 && _line_bar_seconds a.test.sh "$RL5" )"
ll_verb "$RL5" T1
expect_eq "(tl5) …and the row lands" "0  1" "$(tl_said "$RL5")"
tl_rule() {
  local p f
  p="$(ll_plan "$1")"
  awk -v r="$2" '{ print } /^canonical_sdlc_version:/ { print "overrun-bar: " r }' "$p" > "$p.n" && mv "$p.n" "$p" && seal_fixture "$p"
  ll_launch "$1" T1 "${4:-a.test.sh}"; tl_edit "$1"
  f="$BIONIC_GATE_DIR/cost/$( cd "$1" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && _gate_project )%a.test.sh"
  printf '400:1:0:1:%s\n400:1:0:1:%s\n%s:1:0:1:%s\n' "$(git -C "$1" rev-parse wave/x:tests/a.test.sh)" \
    "$(git -C "$1" rev-parse wave/x:tests/a.test.sh)" "$3" "$(git -C "$1" rev-parse wt/T1:tests/a.test.sh)" > "$f"
}
RL6="$(ll_world)"; tl_rule "$RL6" 200 700; ll_verb "$RL6" T1
expect_eq "(tl6) an edit taking a from 400 s to 700 s, inside the plan's rule of 200 s: it lands with one overrun line of the bar" \
  "0|1|1" "$LL_RC|$(ll_ev "$RL6" overrun | grep -c . || :)|$(ll_ev "$RL6" overrun | grep -c '|budget=bar|n=700|amount=600|row=T1|' || :)"
RL7="$(ll_world)"; tl_rule "$RL7" 50 700; ll_verb "$RL7" T1
expect_eq "(tl7) …past a rule of 50 s: refused, nothing readied, the refusal naming the verb that splits it" \
  "1 too-long 0|1" "$(tl_said "$RL7")|$(printf '%s\n' "$LL_OUT" | grep -cF "too-long a.test.sh 700s — past the bar's rule of 50s: split it with amend wx-T1 --lands a.test.sh=<new>,<new>" || :)"
RL8="$(ll_world)"; tl_rule "$RL8" 200 700 'a.test.sh, b.test.sh'; ll_redsuite "$RL8" T1 b; ll_verb "$RL8" T1
expect_eq "(tl8) inside the rule, b red beside it: the row is returned and no overrun line is written (tl8b reads one)" \
  "RED T1|0" "$(printf '%s\n' "$LL_OUT" | grep '^RED ' | cut -d' ' -f1-2)|$(ll_ev "$RL8" overrun | grep -c . || :)"
( cd "$RL8/.worktrees/T1" && world_suite b green >/dev/null ) && git -C "$RL8/.worktrees/T1" commit -qam "T1: b green"
ll_verb "$RL8" T1
expect_eq "(tl8b) …re-landed green, it publishes with exactly one overrun line, the bar's" "0|1|1" \
  "$LL_RC|$(ll_ev "$RL8" overrun | grep -c . || :)|$(ll_ev "$RL8" overrun | grep -c '|budget=bar|n=700|amount=600|row=T1|' || :)"

section "§BAR-LOAD: the bar is judged at a quiet load, so the verdict is the same at any load now"
bl_cost() {
  local k="$1" f pk; shift
  pk="$( cd "$RL" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && _gate_project )"; f="$BIONIC_GATE_DIR/cost/${pk}%${k}"; : > "$f"
  for s in "$@"; do printf '%s:%s:%s\n' "${s%%:*}" "$(date +%s)" "${s##*:}" >> "$f"; done
}
bl_ask() {
  ( cd "$WORLD_ROOT" && export BIONIC_PROBE_BUSY_CORES="$1" && . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null \
      && . "$REPO/payload/scripts/lib/line.sh" 2>/dev/null && _gate_store >/dev/null 2>&1 \
      && { _line_too_long "$2" "$RL" "$RL" "" "" "$(ll_plan "$RL")" wx-T1; echo "bar=$(_line_bar_seconds "$(_line_gate_key "$2")" "$RL")"; } )
}
bl_cost "$CKEY" 400:1 400:1 700:4
expect_eq "(bl1) a promise of 700 s at load 5 is not over the bar: judged quiet, it is 400 s" "bar=400" "$(bl_ask 5 '`bash%20c.test.sh`')"
expect_eq "(bl2) …and at load 0 the same, nothing refused" "bar=400" "$(bl_ask 0 '`bash%20c.test.sh`')"
bl_cost "$CKEY" 1000:1 1000:1 1000:1
expect_eq "(bl3) a suite over the bar at a quiet load is refused at load 5" "too-long \`bash%20c.test.sh\` 1000s — $TL_PAST0 \`bash%20c.test.sh\`=<new>,<new>|bar=1000" \
  "$(bl_ask 5 '`bash%20c.test.sh`' | paste -sd'|' -)"
expect_eq "(bl4) …and at load 0, the same line" "too-long \`bash%20c.test.sh\` 1000s — $TL_PAST0 \`bash%20c.test.sh\`=<new>,<new>|bar=1000" \
  "$(bl_ask 0 '`bash%20c.test.sh`' | paste -sd'|' -)"
expect_contains "(bl5) the brief's bar reads the same quiet seconds, not the gate's promise at the load now" \
  '_line_bar_seconds "$(_line_gate_key "$e")"' "$(cat "$REPO/hooks/poker/plan.sh")"

section "§KEY: the bar keys the whole command, the booked history and the landing's bar by one key"
# A half of a command shares the whole's first 60 characters; the key is 40 readable characters and the checksum of the
# whole text, so the half has a history of its own, empty at first, and no bar.
KH=": flag-aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; KW="$KH && : done"
KHE='`'"${KH// /%20}"'`'; KWE='`'"${KW// /%20}"'`'
KEYW="$(ky_key "$KWE")"; KEYH="$(ky_key "$KHE")"
expect_regex "(ky1) the whole's key: its first 40 characters, #, the checksum of the whole" '^: flag-a{33}#[0-9]+$' "$KEYW"
expect_ne "(ky2) the half's key is not the whole's, though both open with the same 60 characters" "$KEYW" "$KEYH"
bl_cost "$KEYW" 1000:1 1000:1 1000:1
expect_eq "(ky3) the whole, with history over the bar, is refused" "too-long $KWE 1000s — $TL_PAST0 $KWE=<new>,<new>|bar=1000" "$(bl_ask 0 "$KWE" | paste -sd'|' -)"
expect_eq "(ky4) …and the half, with no history, has no bar" "bar=0" "$(bl_ask 0 "$KHE" | paste -sd'|' -)"
( cd "$RL" && bash "$REPO/payload/scripts/booked.sh" -- "$KH" >/dev/null 2>&1 )
expect_true "(ky5) a run of the half by booked.sh asks the gate under the half's key" /usr/bin/grep -qsxF "key=$KEYH" "$BIONIC_GATE_DIR"/requests/*

section "§GUARD (ready half): a row that commits .bionic is refused before any landing tree (AC-14.1)"
RU="$(ll_rworld)"; HU="$(ll_head "$RU")"
git -C "$RU/.worktrees/T1" add -f .bionic && git -C "$RU/.worktrees/T1" commit -qm "T1: the link, committed"
TU="$(git -C "$RU/.worktrees/T1" rev-parse HEAD)"
ll_verb "$RU" T1
expect_eq "(u1) ready exits 1" "1" "$LL_RC"
expect_eq "(u1) …printing GUARD, the path and the commit first" "GUARD T1 .bionic $TU" "$(printf '%s\n' "$LL_OUT" | head -1)"
expect_false "(u1) …before any landing tree exists" test -e "$RU/.bionic/tmp/landing"
RU2="$(ll_rworld)"; HU2="$(ll_head "$RU2")"
git -C "$RU2/.worktrees/T1" add -f .bionic && git -C "$RU2/.worktrees/T1" commit -qm "T1: the link, committed"
TU2="$(git -C "$RU2/.worktrees/T1" rev-parse HEAD)"
LL_MUTANT='s/_wt_bionic_committed "\$root" "\$acc" "\$head"/false/' LL_MUTANT_FN=line_ready ll_drive "$RU2" T1 "$WORLD_ROOT/u-T1.out"
ll_wait_file "$WORLD_ROOT/u-T1.out.rc" 300
expect_true "(u2m) MUTANT the ready guard removed: a landing tree is built first (the row can fail)" test -d "$RU2/.bionic/tmp/landing/1"
expect_eq "(u2m) …and the publish's own guard still refuses it, GUARD first, nothing published" "1 GUARD T1 .bionic $TU2 $HU2" \
  "$(cat "$WORLD_ROOT/u-T1.out.rc" 2>/dev/null) $(head -1 "$WORLD_ROOT/u-T1.out") $(ll_head "$RU2")"

section "§WINDOW: the hand-holds count is read over a window, every source by its own time"
ww_report() {
  local root="$1"; shift
  ( cd "$root" && CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
      bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report --hand-holds "$@" "$(ll_plan "$root")" 2>/dev/null )
}
ww_hh() { ww_report "$@" | grep '^hand-holds: '; }
ww_ends() { ww_report "$@" | grep '^hand-holds window: '; }
ww_put() { LOG_AT="$2" bash -c '. "$1/run.sh" && . "$1/proof.sh" && "${@:2}"' _ "$REPO/payload/scripts/lib" "$3" "$(ll_plan "$1")" "${@:4}"; }
ww_poke() {
  local root="$1"; shift
  ( cd "$root" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
      bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$@" 2>&1 )
}
WW_C="$(printf 'c%.0s' $(seq 40))"
WW_D="$(printf 'd%.0s' $(seq 40))"
ww_pub() { printf 'run/v1|ev=published|row=%s|commit=%s|kind=%s|by=-|why=-|at=%s\n' "$1" "$WW_C" "$2" "$3"; }
ww_dec() { printf 'run/v1|ev=stop|session=fixture|turn=|current=4|state=%s|ceiling=6|width=|open=|free=|ready=T1|launched=|declined=no room|missed=0|idle=|room=|at=%s\n' "$2" "$1"; }
ww_seal() { seal_fixture "$(ll_plan "$1")" "$(ll_log "$1")"; }

RW1="$(ll_world)"
ww_pub T1 hand 2026-10-20T10:00:00Z >> "$(ll_log "$RW1")"
ww_dec 2026-10-20T12:00:00Z decline >> "$(ll_log "$RW1")"
ww_seal "$RW1"
expect_eq "WINDOW-1 a hand landing before the window and a decline inside it read declines=1 by-hand=0" \
  "hand-holds: total=1 · acts=0 · by-hand=0 · stop-runs=0 · declines=1 · lifts=0 · amends=0 · holds=0 · extensions=0 · waivers=0 · second-regressions=0 · adoptions=0 · fixed=0 · needs-you=0 · unplaced=0" \
  "$(ww_hh "$RW1" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"
expect_contains "WINDOW-1a …and a window that opens before the landing counts it: the record is read, the window moved it" \
  "hand-holds: total=2 · acts=1 · by-hand=1 · stop-runs=0 · declines=1 " "$(ww_hh "$RW1" --since 2026-10-20T09:00:00Z --until 2026-10-20T13:00:00Z)"
expect_contains "WINDOW-1b …and one that closes before the decline drops it" \
  "hand-holds: total=1 · acts=1 · by-hand=1 · stop-runs=0 · declines=0 " "$(ww_hh "$RW1" --since 2026-10-20T09:00:00Z --until 2026-10-20T11:00:00Z)"

RW2="$(ll_world)"; WW_RD="$(dirname "$(ll_log "$RW2")")"; mkdir -p "$WW_RD"
WW_PL="$(ll_plan "$RW2")"; WW_RO="$RW2/.bionic/tmp/roster-$WORLD_SID.state"
for t in 10:30 12:30 14:30; do
  ww_pub "T9${t%%:*}" hand "2026-10-20T$t:00Z"
  printf 'run/v1|ev=hand|what=stop-run|request=2%s|who=fixture:w-T3|kind=whole|key=tests/run.sh|by=fixture|why=parked|at=2026-10-20T%s:00Z\n' "${t%%:*}" "$t"
done >> "$(ll_log "$RW2")"
ww_pub T1 queue 2026-10-20T10:00:00Z >> "$(ll_log "$RW2")"
for t in 10:30 12:30 14:30; do ww_dec "2026-10-20T$t:00Z" decline; ww_dec "2026-10-20T$t:05Z" lift; done >> "$WW_RD/run.log"
ww_hand() { printf 'run/v1|ev=hand|by=fixture|name=%s|what=%s|why=%s|at=%s\n' "$2${t%%:*}" "$1" "$3" "2026-10-20T$t:00Z"; }
for t in 10:30 12:30 14:30; do
  ww_hand amend w-a "widen the files"; ww_hand hold w-b "waiting on the reader"
  ww_hand extend w-c "more work"; ww_hand adopt w-d "the session was cleared"
done >> "$(ll_log "$RW2")"
ww_seal "$RW2"
# A roster row's audit keys with no event beside them are no act: inside the window, and counted nowhere.
{ roster_row_fixture status=identified name=w-x agent_id=ax plan="$WW_PL" amended="2026-10-20T12:30:00Z widen the files"
  roster_row_fixture status=identified name=w-x agent_id=ax plan="$WW_PL" held="2026-10-20T12:30:00Z waiting fp=1-2-3"
  roster_row_fixture status=identified name=w-x agent_id=ax plan="$WW_PL" extended="2026-10-20T12:30:00Z more work"
  roster_row_fixture status=identified name=w-y agent_id=ay source=adopted adopted_from=old-sid plan="$WW_PL"; } >> "$WW_RO"
for t in 09:00:00 10:30:00 12:30:00 14:30:00; do
  ww_put "$RW2" "2026-10-20T${t}Z" proof_event kind=regression "head=$WW_D" "evidence=record/wave-x/floor-${t%%:*}.log"; done
n=0; for q in adversarial structure evidence; do n=$((n + 1)); t="$(echo 10:30 12:30 14:30 | cut -d' ' -f$n)"
  ww_put "$RW2" "2026-10-20T$t:00Z" proof_waiver_event "question=$q" "head=$WW_D" by="$GIT_AUTHOR_NAME" "said=waive it"
  ww_put "$RW2" "2026-10-20T$t:00Z" proof_waiver_event "ac=AC-1.$n" "by=$GIT_AUTHOR_NAME" "said=waive the row"
  ww_put "$RW2" "2026-10-20T$t:00Z" proof_finding_event "ref=record/wave-x/rev.md#$n" to=fixed row=T1 by="$GIT_AUTHOR_NAME"; done
expect_eq "WINDOW-1c-0 precondition: the run's log holds the four regression proofs, six waivers (three of a question, three of a criterion) and three moves to fixed" "4/3/3/3" \
  "$(grep -c '|ev=proof|kind=regression|' "$(ll_log "$RW2")")/$(grep -c '|ev=waiver|question=' "$(ll_log "$RW2")")/$(grep -c '|ev=waiver|ac=' "$(ll_log "$RW2")")/$(grep -c '|ev=finding|.*|to=fixed|' "$(ll_log "$RW2")")"
expect_eq "WINDOW-1c a wide window reads three of every kind, the adoptions placed by their events, the regressions past the first" \
  "hand-holds: total=36 · acts=18 · by-hand=3 · stop-runs=3 · declines=3 · lifts=3 · amends=3 · holds=3 · extensions=3 · waivers=6 · second-regressions=3 · adoptions=3 · fixed=3 · needs-you=0 · unplaced=0" \
  "$(ww_hh "$RW2" --since 2026-10-20T08:00:00Z --until 2026-10-20T16:00:00Z)"
WW_1D="hand-holds: total=12 · acts=6 · by-hand=1 · stop-runs=1 · declines=1 · lifts=1 · amends=1 · holds=1 · extensions=1 · waivers=2 · second-regressions=1 · adoptions=1 · fixed=1 · needs-you=0 · unplaced=0"
expect_eq "WINDOW-1d …and the window 11:00 to 13:00 reads one of each, every source filtered by its own time" \
  "$WW_1D" "$(ww_hh "$RW2" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"
rm -f "$WW_RO"
expect_eq "WINDOW-1e …and with the rosters gone, as a close leaves them, the line is the same: each of the four kinds is read from its event" \
  "$WW_1D" "$(ww_hh "$RW2" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"
t=12:45; ww_hand amend w-a "widen the files" >> "$(ll_log "$RW2")"; ww_seal "$RW2"
expect_eq "WINDOW-1f …and a second amend of one agent for one reason at another time is a second act" \
  "$(printf '%s\n' "$WW_1D" | sed 's/total=12/total=13/; s/acts=6 /acts=7 /; s/amends=1 /amends=2 /')" "$(ww_hh "$RW2" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"

RW5="$(ll_world)"
printf 'run/v1|ev=hand|what=bypass|act=ran the gate by hand|by=fixture|why=the gate was down|at=2026-10-20T12:00:00Z\n' >> "$(ll_log "$RW5")"
printf 'run/v1|ev=hand|what=end|why=stop the run|session=fixture|at=2026-10-20T12:10:00Z\n' >> "$(ll_log "$RW5")"
ww_seal "$RW5"
expect_eq "WINDOW-4 a bypass and an end in the window read by-hand=1 and stop-runs=1, and total=2" \
  "hand-holds: total=2 · acts=2 · by-hand=1 · stop-runs=1 · declines=0 · lifts=0 · amends=0 · holds=0 · extensions=0 · waivers=0 · second-regressions=0 · adoptions=0 · fixed=0 · needs-you=0 · unplaced=0" \
  "$(ww_hh "$RW5" --since 2026-10-20T11:00:00Z --until 2026-10-20T13:00:00Z)"
expect_contains "WINDOW-4a …and a window that closes before both reads neither" \
  "hand-holds: total=0 · acts=0 · by-hand=0 · stop-runs=0 · " "$(ww_hh "$RW5" --since 2026-10-20T09:00:00Z --until 2026-10-20T11:00:00Z)"

RW4="$(ll_world)"; WW_RD4="$(dirname "$(ll_log "$RW4")")"
{ printf 'run/v1|ev=approval|key=step3|by=fixture|said=1|at=2026-10-20T11:00:00Z\n'; ww_pub T9 hand 2026-10-20T11:30:00Z; } >> "$(ll_log "$RW4")"
ww_dec 2026-10-20T10:00:00Z decline >> "$WW_RD4/run.log"
ww_seal "$RW4"
ww_times() { printf '%s\n' "$1" | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{5,8}Z' | paste -sd' ' -; }
WW_E4="$(ww_ends "$RW4")"
expect_contains "WINDOW-3 with no delivered: time the ends line runs the window to now" "until now: the run's log holds no delivery yet" "$WW_E4"
expect_eq "WINDOW-3a …and prints one time, the start: the plan's approval, never an end" \
  "2026-10-20T11:00:00Z" "$(ww_times "$WW_E4")"
expect_contains "WINDOW-3b …and the counts read from the approval to now: the hand landing after it counts, the earlier decline does not" \
  "hand-holds: total=1 · acts=1 · by-hand=1 · stop-runs=0 · declines=0 " "$(ww_hh "$RW4")"
printf '# page\n\n## Replay\n\nrelease-approval/v1|plan=%s|head=%s|at=2026-10-20T11:20:00Z|decisions=1\n' "$(ll_plan "$RW4")" "$WW_C" > "$WW_RD4/release-approval-cccccccc.md"
WW_E4="$(ww_ends "$RW4")"
expect_eq "WINDOW-3c a release approval page is no end: the ends line still prints the start alone and runs to now" \
  "2026-10-20T11:00:00Z|1" "$(ww_times "$WW_E4")|$(printf '%s\n' "$WW_E4" | grep -c 'until now')"
expect_contains "WINDOW-3d …and the hand landing after the page is counted: the card does not stop the count" \
  "hand-holds: total=1 · acts=1 · by-hand=1 · " "$(ww_hh "$RW4")"
LOG_AT=2026-10-20T11:40:00Z bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_step_event "$2" 9 "delivered=2026-10-20T11:40Z wave-x"' _ \
  "$REPO/payload/scripts/lib" "$(ll_plan "$RW4")"
ww_pub T10 hand 2026-10-20T11:40:30Z >> "$(ll_log "$RW4")"
ww_pub T11 hand 2026-10-20T11:41:00Z >> "$(ll_log "$RW4")"
ww_seal "$RW4"
WW_E4="$(ww_ends "$RW4")"
expect_eq "WINDOW-3e with a delivered: time the ends line prints both ends, the start and the plan's delivered: time, named as such" \
  "2026-10-20T11:00:00Z 2026-10-20T11:40Z|1" "$(ww_times "$WW_E4")|$(printf '%s\n' "$WW_E4" | grep -c 'until 2026-10-20T11:40Z (delivered:)')"
expect_contains "WINDOW-3f …and the count reaches through the delivered minute: the act at 11:40:30 counts, the one at 11:41 does not" \
  "hand-holds: total=2 · acts=2 · by-hand=2 · " "$(ww_hh "$RW4")"
section "§MOVED: a finding moved to fixed is placed by its time against the landing it names"
# A move to fixed written before <T> lands is the landing's own business, outside the count; one written after <T> landed is a hand
# marking a fix, inside it. The events stand after-first in the log, so a placement by line order reads them wrong.
# fails-when: a move a minute before its landing counts, or one a minute after does not.
RW6="$(ll_world)"
ww_pub T2 queue 2026-10-20T12:00:00Z >> "$(ll_log "$RW6")"
ww_seal "$RW6"
ww_put "$RW6" 2026-10-20T12:01:00Z proof_finding_event "ref=record/wave-x/rev.md#2" to=fixed row=T2 by="$GIT_AUTHOR_NAME"
ww_put "$RW6" 2026-10-20T11:59:00Z proof_finding_event "ref=record/wave-x/rev.md#1" to=fixed row=T2 by="$GIT_AUTHOR_NAME"
ww_put "$RW6" 2026-10-20T12:30:00Z proof_finding_event "ref=record/wave-x/rev.md#3" to=fixed row=T9 by="$GIT_AUTHOR_NAME"
expect_eq "MOVED-0 precondition: the run's log holds the three moves and T2's one landing" "3|1" \
  "$(grep -c '|ev=finding|.*|to=fixed|' "$(ll_log "$RW6")")|$(grep -c '|ev=published|row=T2|' "$(ll_log "$RW6")")"
expect_eq "MOVED-1 the move a minute after T2 landed counts, the one a minute before does not, the one naming a row never landed is unplaced" \
  "hand-holds: total=1 · acts=0 · by-hand=0 · stop-runs=0 · declines=0 · lifts=0 · amends=0 · holds=0 · extensions=0 · waivers=0 · second-regressions=0 · adoptions=0 · fixed=1 · needs-you=0 · unplaced=1" \
  "$(ww_hh "$RW6" --since 2026-10-20T09:00:00Z --until 2026-10-20T14:00:00Z)"
RW7="$(ll_world)"
ww_pub T2 queue 2026-10-20T12:00:00Z >> "$(ll_log "$RW7")"
ww_seal "$RW7"
ww_put "$RW7" 2026-10-20T11:59:00Z proof_finding_event "ref=record/wave-x/rev.md#1" to=fixed row=T2 by="$GIT_AUTHOR_NAME"
expect_contains "MOVED-2 …and the move before the landing alone, inside the same window, reads fixed=0 and nothing unplaced" \
  "fixed=0 · needs-you=0 · unplaced=0" "$(ww_hh "$RW7" --since 2026-10-20T09:00:00Z --until 2026-10-20T14:00:00Z)"

RW9="$(ll_world)"
ww_pub T2 queue 2026-10-20T12:00:00Z >> "$(ll_log "$RW9")"
ww_seal "$RW9"
ww_put "$RW9" 2026-10-20T12:01:00Z proof_finding_event "ref=record/wave-x/rev.md#2" to=fixed row=T2 by="$GIT_AUTHOR_NAME"
ww_put "$RW9" 2026-10-20T12:02:00Z proof_finding_event "ref=record/wave-x/rev.md#4" to=fixed row=T2 by=landing "landing=$WW_C"
expect_contains "MOVED-3 a move the landing wrote (by=landing) is its settlement: beside a hand move after the landing, fixed=1" \
  "fixed=1 · needs-you=0 · unplaced=0" "$(ww_hh "$RW9" --since 2026-10-20T09:00:00Z --until 2026-10-20T14:00:00Z)"

section "§ORDER: the reader rule and the numbers re-renderer read one publish order"
# The log here holds two landings alone: the release row's and T2's.
# fails-when: one reader is changed and the other is not: the two disagree on the release row, or on which line came first.
RW8="$(ll_world)"; WW_P8="$(ll_plan "$RW8")"
awk '{ print } /^\| T2 \| 4 \| build / { print "| D7 | 7 | doc | the release | — | 10 | REQ-1 | CHANGELOG.md | — |" }' \
  "$WW_P8" > "$WW_P8.o" && mv "$WW_P8.o" "$WW_P8"
ww_order() {
  ( bionic_need units.sh units_rows || exit 9
    printf '%s|%s' "$(_units_publish_order "$(ll_plan "$1")" "$(units_rows "$(ll_plan "$1")")" | tr ' ' '\n' | LC_ALL=C sort | paste -sd' ' -)" \
      "$(_line_release_landed "$(ll_plan "$1")" "$(ll_log "$1")" 2>/dev/null)" )
}
{ ww_pub D7 queue 2026-10-20T10:00:00Z; ww_pub T2 queue 2026-10-20T11:00:00Z; } > "$(ll_log "$RW8")"
ww_seal "$RW8"
expect_eq "ORDER-0 precondition: the plan holds the release row D7, a doc row at step 7, landed" "D7	7	doc" \
  "$( ( bionic_need units.sh units_rows && units_rows "$WW_P8" ) | awk -F'\t' '$1 == "D7" { print $1 "\t" $2 "\t" $3 }')"
expect_eq "ORDER-1 both readers read the release row's event as its landing, and units places it before T2's" \
  "D7=1 T2=2|D7" "$(ww_order "$RW8")"
{ ww_pub T2 queue 2026-10-20T09:00:00Z; ww_pub D7 queue 2026-10-20T10:00:00Z; } > "$(ll_log "$RW8")"
ww_seal "$RW8"
expect_eq "ORDER-2 …and with the two lines swapped, T2 first, both still name D7 and units places T2 first" \
  "D7=2 T2=1|D7" "$(ww_order "$RW8")"
section "§KNOWN: the entry's Known limits are rendered from the plan's deferrals, by the verb, on the working branch"
# `known-limits-part <row>` renders the release entry's `### Known limits` from the standing findings that read defer
# (`proof_findings_standing`), one bullet each, its `stated=` sentence unescaped, in the reading's order. The deferrals are
# findings of one adversarial pass, critic.md, registered in the shape `proof-add review` writes; the record holds each
# finding the test defers.
# fails-when: a stated sentence is absent from the part, out of order, still escaped; a written line is replaced or one
# written in other spacing is listed again, or another entry's part changes; the part lands after The landing numbers; the commit is
# not the line's, touches more than CHANGELOG.md, or no record line names it; a second render makes a commit; a
# build row, or a deferral with no sentence, is rendered rather than refused.
KL_V=9.9.9
KL_S1='The first limit says "quoted" words, unescaped.'
KL_S2='The second limit is the one registered after it.'
kl_lib() { bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9; shift; "$@"' _ "$REPO/payload/scripts/lib" "$@"; }
kl_tip() { git -C "$1" rev-parse --verify -q refs/heads/wave/x; }
kl_rec() {  # <root> <n>... -> critic.md, an adversarial pass holding an S3 on finding numbered <n> for each, in that order
  local r="$1" n; shift
  { printf 'reviewed: %s..%s\nquestion: adversarial\nresult: flag\nscope: piece\nfindings: %s\n' "$WW_D" "$WW_C" "$#"
    for n in "$@"; do printf 'finding: %s S3 on lib/x.sh:1 the title of %s\nsentence: %s the limit numbered %s\n' "$n" "$n" "$n" "$n"; done
    printf '\nwhat the reader found\n'; } > "$r/.bionic/docs/record/wave-x/critic.md"
}
# kl_part <root> -> the lines of the ## 9.9.9 entry's ### Known limits on the branch tip, heading excluded
kl_part() {
  git -C "$1" show "$(kl_tip "$1"):CHANGELOG.md" 2>/dev/null | awk -v v="## $KL_V " '
    /^## / { inb = (index($0, v) == 1); inp = 0; next }
    inb && /^### / { inp = ($0 == "### Known limits"); next }
    inb && inp'
}
kl_heads() { git -C "$1" show "$(kl_tip "$1"):CHANGELOG.md" 2>/dev/null | awk -v v="## $KL_V " '/^## / { inb = (index($0, v) == 1); next } inb && /^### / { printf "%s%s", s, $0; s = "|" } END { print "" }'; }
kl_old() { git -C "$1" show "$(kl_tip "$1"):CHANGELOG.md" 2>/dev/null | awk '/^## 9\.9\.8 /, 0'; }
kl_world() {
  local r p
  r="$(ll_world)" || return 1; p="$(ll_plan "$r")"
  awk '{ print } /^working-branch: / && !d { print "release: '"$KL_V"'"; d = 1 }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf '# Changelog\n\n## %s — 2026-10-24\n\n### The work\n\n- one change\n\n### Known limits\n\n- a limit typed by hand\n\n### The landing numbers\n\nthe numbers\n\n## 9.9.8 — 2026-10-01\n\n### Known limits\n\n- an older limit\n' \
    "$KL_V" > "$r/CHANGELOG.md"
  git -C "$r" add CHANGELOG.md && git -C "$r" commit --quiet -m "the entry" || return 1
  awk '{ print } /^\| T2 \| 4 \|/ { print "| T3 | 7 | doc | the entry. The release entry is rendered. | — | 10 | REQ-1 | CHANGELOG.md | — |" }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf '\n## T3 — the entry\n\ncause: the release owes its entry · removed by: the row\n' >> "$p"
  ww_poke "$r" task-add T3 >/dev/null || return 1
  kl_rec "$r" 1 3
  ww_put "$r" 2026-10-20T00:00:00Z proof_event kind=review "head=$(kl_tip "$r")" evidence=record/wave-x/critic.md question=adversarial \
    reader=w-crit result=flag scope=piece || return 1
  ww_put "$r" 2026-10-20T00:00:01Z proof_finding_event ref=record/wave-x/critic.md#1 severity=S3 reach=on to=deferred "title=the first title" "stated=$(printf '%s' "$KL_S1" | sed 's/["\\]/\\&/g')" \
    && ww_put "$r" 2026-10-20T00:00:02Z proof_finding_event ref=record/wave-x/critic.md#3 severity=S3 reach=on to=deferred "title=the second title" "stated=$KL_S2" || return 1
  printf '%s' "$r"
}
RK="$(kl_world)"; PK="$(ll_plan "$RK")"; KL_H="$(kl_tip "$RK")"
expect_eq "(k0) precondition: the standing findings read two deferrals, and the second's sentence is stated" \
  "record/wave-x/critic.md#1 defer|record/wave-x/critic.md#3 defer|$KL_S2" \
  "$(kl_lib proof_findings_standing "$PK" | awk '{ printf "%s%s %s", s, $1, $4; s = "|" }')|$(/usr/bin/grep -F 'critic.md#3|' "$(ll_log "$RK")" | sed -n 's/^.*|stated=\([^|]*\)|.*$/\1/p')"
expect_eq "(k0b) …and the entry on the branch carries the hand's limit" "- a limit typed by hand" "$(kl_part "$RK" | /usr/bin/grep '^- ')"
KL_OUT="$(ww_poke "$RK" known-limits-part T3)"; KL_RC=$?
KL_T="$(kl_tip "$RK")"
expect_eq "(k1) known-limits-part renders the part: exit 0, a commit by the checkout's own author on the old head" "0|$GIT_AUTHOR_NAME <$GIT_AUTHOR_EMAIL>|$KL_H" \
  "$KL_RC|$(git -C "$RK" log -1 --format='%an <%ae>|%P' "$KL_T" 2>/dev/null)"
[ "$KL_RC" = 0 ] || printf '%s\n' "$KL_OUT" | sed 's/^/    | /' | head -8
expect_eq "(k2) …touching CHANGELOG.md alone" "CHANGELOG.md" "$(git -C "$RK" diff --name-only "$KL_H" "$KL_T" 2>/dev/null)"
KL_CODE="$(/usr/bin/grep -rn 'line_reviews_commit' "$BIONIC_HOOKS_DIR" "$BIONIC_SCRIPTS_DIR/payload/scripts" 2>/dev/null | wc -l | tr -d ' ')"
expect_eq "(k2b) the scan of the code finds the commit's maker, and no author name or address of the tool's own beside it" "yes|" \
  "$([ "${KL_CODE:-0}" -gt 0 ] && echo yes)|$(/usr/bin/grep -rnE 'bionic\.invalid|bionic line|bionic close-out' "$BIONIC_HOOKS_DIR" "$BIONIC_SCRIPTS_DIR/payload/scripts" 2>/dev/null)"
expect_eq "(k3) the written line stands, then each stated sentence, unescaped, in order" \
  "- a limit typed by hand|- $KL_S1|- $KL_S2" "$(kl_part "$RK" | /usr/bin/grep '^- ' | paste -sd'|' -)"
expect_eq "(k4) the part keeps its place before The landing numbers" "### The work|### Known limits|### The landing numbers" "$(kl_heads "$RK")"
expect_contains "(k5) the older entry's part is untouched" "- an older limit" "$(kl_old "$RK")"
expect_contains "(k6) the run's log names the commit as the row's render: a part, with the row that published it and no row" \
  "run/v1|ev=published|part=known-limits|commit=$KL_T|branch=wave/x|tree=$(cd "$RK" && pwd -P)|by=T3|at=" "$(ll_ev "$RK" published | log_untag)"
expect_eq "(k7) the checkout holding the branch is at the commit" "$KL_T" "$(git -C "$RK" rev-parse HEAD)"
ww_poke "$RK" known-limits-part T3 >/dev/null; KL_RC=$?
expect_eq "(k8) a second render finds the part listed: exit 0, no commit" "0|$KL_T" "$KL_RC|$(kl_tip "$RK")"
awk '{ print } $0 == "### Known limits" && !d { getline; print; print "- a bullet typed by hand"; d = 1 }' "$RK/CHANGELOG.md" > "$RK/CHANGELOG.md.n" \
  && mv "$RK/CHANGELOG.md.n" "$RK/CHANGELOG.md" && git -C "$RK" commit --quiet -am h2
KL_T="$(kl_tip "$RK")"
expect_contains "(k12-pre) the hand's bullet is in the part on the branch" "- a bullet typed by hand" "$(kl_part "$RK")"
ww_poke "$RK" known-limits-part T3 >/dev/null; KL_RC=$?
expect_eq "(k12) a typed bullet stands beside the plan's: exit 0, no commit" \
  "0|$KL_T|- a bullet typed by hand|- a limit typed by hand|- $KL_S1|- $KL_S2" \
  "$KL_RC|$(kl_tip "$RK")|$(kl_part "$RK" | /usr/bin/grep '^- ' | paste -sd'|' -)"
KL_S3='Third, written by hand.'; KL_S4='Fourth, absent.'
kl_rec "$RK" 1 3 5 6
ww_put "$RK" 2026-10-20T00:00:04Z proof_finding_event ref=record/wave-x/critic.md#5 severity=S3 reach=on to=deferred "title=t3" "stated=$KL_S3" \
  && ww_put "$RK" 2026-10-20T00:00:05Z proof_finding_event ref=record/wave-x/critic.md#6 severity=S3 reach=on to=deferred "title=t4" "stated=$KL_S4"
awk '{ print } $0 == "- a limit typed by hand" { print "- Third,   written  by hand." }' "$RK/CHANGELOG.md" > "$RK/CHANGELOG.md.n" \
  && mv "$RK/CHANGELOG.md.n" "$RK/CHANGELOG.md" && git -C "$RK" commit --quiet -am h3
KL_T="$(kl_tip "$RK")"
ww_poke "$RK" known-limits-part T3 >/dev/null; KL_RC=$?
expect_eq "(k12b) the sentence written in other spacing is not listed again, the absent one is appended: one commit" \
  "0|1|- Third,   written  by hand.|- $KL_S4" \
  "$KL_RC|$(git -C "$RK" rev-list --count "$KL_T..$(kl_tip "$RK")")|$(kl_part "$RK" | /usr/bin/grep -E 'Third|Fourth' | paste -sd'|' -)"
KL_T="$(kl_tip "$RK")"; ww_poke "$RK" known-limits-part T3 >/dev/null
expect_eq "(k12d) a second render changes nothing" "$KL_T" "$(kl_tip "$RK")"
KL_T="$(kl_tip "$RK")"
KL_OUT="$(ww_poke "$RK" known-limits-part T1)"; KL_RC=$?
expect_eq "(k10) a build row is refused, the branch unmoved" "1|$KL_T" "$([ "$KL_RC" -ne 0 ] && echo 1)|$(kl_tip "$RK")"
expect_contains "(k10b) …naming the row's kind" "T1 is a build row" "$KL_OUT"
kl_rec "$RK" 1 3 4 5 6
ww_put "$RK" 2026-10-20T00:00:03Z proof_finding_event ref=record/wave-x/critic.md#4 severity=S3 reach=on to=deferred "title=an unstated one"
KL_OUT="$(ww_poke "$RK" known-limits-part T3)"; KL_RC=$?
expect_eq "(k11) a deferral with no stated sentence is refused, the branch unmoved" "1|$KL_T" "$([ "$KL_RC" -ne 0 ] && echo 1)|$(kl_tip "$RK")"
expect_contains "(k11b) …naming the finding and the verb that states it" "finding-move record/wave-x/critic.md#4 defer" "$KL_OUT"
# A deferral that a row born of it answers: the row born by `task-add --born`, then landed green past the reading's head.
# fails-when: the born-landed finding reads deferred after the landing, or its sentence is still rendered under Known limits.
kl_lib_at() { bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 9; shift; "$@"' _ "$@"; }
RK9="$(kl_world)"; PK9="$(ll_plan "$RK9")"
awk '{ print } /^working-branch: / && !d { print "fix-cap: 3"; d = 1 }' "$PK9" > "$PK9.n" && mv "$PK9.n" "$PK9"
awk '{ print } /^\| T3 \| 7 \|/ { print "| T6 | 4 | build | the first limit. The stale entry is fixed. · born: review | — | 10 | REQ-1 | lib/x.sh | — |" }' "$PK9" > "$PK9.n" && mv "$PK9.n" "$PK9"
printf '\n## T6 — the first limit\n\ncause: the first deferral is cheap to fix · removed by: the row\n' >> "$PK9"
KL9_ADD="$(ww_poke "$RK9" task-add T6 --born record/wave-x/critic.md#1 --judged 'the first limit is cheap to fix')"; KL9_RC=$?
printf 'fixed\n' > "$RK9/fix.txt"; git -C "$RK9" add fix.txt && git -C "$RK9" commit --quiet -m 'T6: the first limit fixed'
KL9_C="$(kl_tip "$RK9")"; KL9_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
printf 'run/v1|ev=dispatch|row=T6|name=implementor|at=%s\nrun/v1|ev=verdict|row=T6|commit=%s|suite=a.test.sh|result=green|log=/fixture/T6.log|at=%s\nrun/v1|ev=published|row=T6|commit=%s|kind=land|by=-|why=-|at=%s\n' \
  "$KL9_AT" "$KL9_C" "$KL9_AT" "$KL9_C" "$KL9_AT" >> "$(ll_log "$RK9")"
ww_seal "$RK9"
expect_eq "(k9-pre) precondition: task-add --born writes the born event naming the deferral (exit 0), and the row reads landed" \
  "0|1|landed" "$KL9_RC|$(/usr/bin/grep -c '|ev=born|row=T6|.*|finding=record/wave-x/critic.md#1|' "$(ll_log "$RK9")")|$( ( bionic_need units.sh units_rows && units_rows "$PK9" ) | awk -F'\t' '$1 == "T6" { print $10 }')"
[ "$KL9_RC" = 0 ] || printf '%s\n' "$KL9_ADD" | sed 's/^/    | /' | head -6
ww_poke "$RK9" known-limits-part T3 >/dev/null; KL9_KRC=$?
expect_eq "(k9) the born-landed finding reads fixed and Known limits omits its sentence" \
  "record/wave-x/critic.md#1 fixed|record/wave-x/critic.md#3 defer|0|- a limit typed by hand|- $KL_S2" \
  "$(kl_lib proof_findings_standing "$PK9" | awk '{ printf "%s%s %s", s, $1, $4; s = "|" }')|$KL9_KRC|$(kl_part "$RK9" | /usr/bin/grep '^- ' | paste -sd'|' -)"
# The mutant reads the move events alone, so a finding no move fixed stays deferred after its row landed.
KL9_M="$WORLD_ROOT/kl9-mut"; cp -R "$REPO/payload/scripts/lib" "$KL9_M"
sed 's/^        \*"\$nl\$rec#\$n\$nl"\*) _PROOF_RATING="\$s \$r fixed" ;;$/        "") : ;;/' "$REPO/payload/scripts/lib/proof.sh" > "$KL9_M/proof.sh"
expect_eq "(k9-m) the plant reads moves alone, and under it the born-landed finding reads defer" "1|record/wave-x/critic.md#1 defer" \
  "$(cmp -s "$REPO/payload/scripts/lib/proof.sh" "$KL9_M/proof.sh" && echo 0 || echo 1)|$(kl_lib_at "$KL9_M" proof_findings_standing "$PK9" | awk 'NR == 1 { print $1, $4 }')"

section "§HEALTH: a landing writes nothing of its row, and the judge's owed set moves with it"
# fails-when: a landing writes its row, or the judge misses a suite it greened.
# THE WORLD. The working branch's head F carries a whole run's proof in the run's log that left a.test.sh and b.test.sh
# red. T1 lands on a.test.sh through ready, its run green.
hl_lib() { ( . "$REPO/payload/scripts/lib/roots.sh" >/dev/null 2>&1; . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1 && "$@" ) 2>/dev/null; }
HL="$(ll_world)"; HLP="$(ll_plan "$HL")"; HL_F="$(ll_head "$HL")"
mkdir -p "$HL/.bionic/docs/record/wave-x"
printf 'head=%s dirty=0\nGating: 3 passed, 2 failed\nFailed:\n    - a.test.sh\n    - b.test.sh\nrc=1\n' "$HL_F" > "$HL/.bionic/docs/record/wave-x/whole.log"
hl_lib proof_event "$HLP" kind=regression "head=$HL_F" evidence=record/wave-x/whole.log owed=a.test.sh,b.test.sh
expect_eq "(hl0) precondition: before the landing the judge owes both suites at F" \
  "owed a.test.sh,b.test.sh" "$(hl_lib proof_state "$HLP" "$HL" | tr '\t' ' ')"
hl_own() { awk '/^## / { s = $0 } s == "## Tasks" && /^\| T1 \|/' "$1"; }
HL_OWN="$(hl_own "$HLP")"
ll_launch "$HL" T1 a.test.sh
ll_verb "$HL" T1
expect_eq "(hl1) T1 lands through ready on a.test.sh, green" "0" "$LL_RC"
expect_eq "(hl1c) the landing writes nothing of its row: its Tasks row stands as it was, and it reads landed" \
  "1|$HL_OWN|landed" "$(printf '%s\n' "$HL_OWN" | grep -c .)|$(hl_own "$HLP")|$( ( . "$REPO/payload/scripts/lib/units.sh" >/dev/null 2>&1; units_rows "$HLP" ) | awk -F'\t' '$1 == "T1" { print $10 }')"
[ "$LL_RC" = 0 ] || printf '      ready said: %s\n' "$LL_OUT" | head -20
expect_contains "(hl1b) …the landing record holds its green verdict for a.test.sh, the close the judge reads" "|suite=a.test.sh|result=green|" \
  "$(ll_ev "$HL" verdict | /usr/bin/grep '|row=T1|')"
expect_eq "(hl2) after the landing the judge owes b.test.sh alone, the landing having closed a.test.sh" \
  "owed b.test.sh" "$(hl_lib proof_state "$HLP" "$HL" | tr '\t' ' ')"

section "§REUSE: a suite green at a tree is not run again at a new commit of that tree (AC-8.1 to AC-8.3, AC-13.3)"
# fails-when: the skip reads a writer's run line (ru1); is keyed by the row, so a one-byte red lands (ru2); asks for the
# candidate's commit, so the proved tree runs again (ru3); writes no reused= (ru4); the report counts none (ru5).
# THE WORLD. T1 lands on a.test.sh, which appends the commit it runs at to a marker file and fails while F=1, and on
# b.test.sh, green once a file outside the tree is made. The writer's green run of a at T1's tree is in the run's log.
RU="$(ll_world)"; RUP="$(ll_plan "$RU")"; RUT="$RU/.worktrees/T1"; RUH="$(ll_head "$RU")"; RUM="$LL_SIG/ru-a.runs"
printf 'head=%s dirty=0\nGating: 2 passed, 0 failed\nrc=0\n' "$RUH" > "$RU/.bionic/docs/record/wave-x/whole.log"
hl_lib proof_event "$RUP" kind=regression "head=$RUH" evidence=record/wave-x/whole.log
ll_launch "$RU" T1 'a, b.test.sh'
ll_commit_suite "$RU" T1 a 'F=0
git rev-parse HEAD >> "$LL_SIG/ru-a.runs"; [ "$F" = 0 ] || echo "FAIL: a planted red"
echo; echo "a.test.sh: $((1 - F))/1 passed, $F failed  sections=1 setup=0"; exit "$F"'
ll_commit_suite "$RU" T1 b 'if [ -e "$LL_SIG/ru-b.ok" ]; then echo; echo "b.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"; exit 0; fi
echo "FAIL: b waits for its file"; echo; echo "b.test.sh: 0/1 passed, 1 failed  sections=1 setup=0"; exit 1'
RUX="$(git -C "$RUT" rev-parse 'HEAD^{tree}')"
line_run_event "$(ll_log "$RU")" "log=$RUT/a.log" "head=$(git -C "$RUT" rev-parse HEAD)" dirty=0 rc=0 suite=a.test.sh "tree=$RUX" admitted=1000 starter=wx-T1 >/dev/null
ru_v() { ll_ev "$RU" verdict | awk -F'|' -v c="commit=$1" -v s="suite=$2" '$4 == c && $5 == s' | tail -n 1; }
ll_verb "$RU" T1; RUK1="$(ll_last_cand "$RU" T1)"
expect_eq "(ru1-pre) the writer's green run of a at the candidate's tree stands in the log, and b's red returns T1" \
  "1|$RUX|1" "$(ll_ev "$RU" run | grep -c "|rc=0|suite=a.test.sh|tree=$RUX|")|$(git -C "$RU" rev-parse "$RUK1^{tree}")|$LL_RC"
expect_eq "(ru1) the landing ran a itself: one marker line at its candidate, its green verdict naming no reuse" \
  "$RUK1|green|" "$(paste -sd' ' "$RUM" 2>/dev/null)|$(ll_field "$(ru_v "$RUK1" a.test.sh)" result)|$(ll_field "$(ru_v "$RUK1" a.test.sh)" reused)"
sed 's/^F=0$/F=1/' "$RUT/tests/a.test.sh" > "$WORLD_ROOT/ru-a1" && cat "$WORLD_ROOT/ru-a1" > "$RUT/tests/a.test.sh"
touch "$LL_SIG/ru-b.ok"; git -C "$RUT" commit -qam "T1: a fails"
ll_verb "$RU" T1; RUK2="$(ll_last_cand "$RU" T1)"
expect_eq "(ru2) a one-byte change that reddens a after its green: a runs again at its candidate, RED, nothing published" \
  "1|$RUK1 $RUK2|RED T1 a.test.sh|$RUH" \
  "$(cmp -l <(git -C "$RUT" show HEAD~1:tests/a.test.sh) <(git -C "$RUT" show HEAD:tests/a.test.sh) | wc -l | tr -d ' ')|$(uniq "$RUM" | paste -sd' ' -)|$(printf '%s\n' "$LL_OUT" | grep '^RED ' | cut -d' ' -f1-3)|$(ll_head "$RU")"
RUN2="$(paste -sd' ' "$RUM")"; git -C "$RUT" revert --no-edit HEAD >/dev/null
ll_verb "$RU" T1; RUK3="$(ll_last_cand "$RU" T1)"
expect_eq "(ru3-pre) the revert lands T1 on a new commit of the first candidate's tree" "0|$RUK3|$RUX|new" \
  "$LL_RC|$(ll_head "$RU")|$(git -C "$RU" rev-parse "$RUK3^{tree}")|$([ "$RUK3" != "$RUK1" ] && echo new)"
expect_eq "(ru3) a is not run at it: the marker holds the lines it held before this ready, none at the candidate" \
  "$RUN2|0" "$(paste -sd' ' "$RUM")|$(grep -c "^$RUK3\$" "$RUM")"
RUVA="$(ru_v "$RUK3" a.test.sh)"; RUVB="$(ru_v "$RUK3" b.test.sh)"
expect_eq "(ru4) the candidate holds a green verdict of a resting on the first, with that run's log, and b's own run" \
  "green|$RUK1|$(ll_field "$(ru_v "$RUK1" a.test.sh)" log)|green|" \
  "$(ll_field "$RUVA" result)|$(ll_field "$RUVA" reused)|$(ll_field "$RUVA" log)|$(ll_field "$RUVB" result)|$(ll_field "$RUVB" reused)"
expect_eq "(ru4) …and the head's proof lists the landing green on both suites" "landing $RUK3 row=T1 suites=a.test.sh,b.test.sh green" \
  "$(bash "$REPO/payload/scripts/reader.sh" "$RUP" head-proof 2>/dev/null | grep "^landing $RUK3 ")"
RUR="$( cd "$RU" && CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
  bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report "$RUP" 2>/dev/null | grep '^landings: ')"
expect_eq "(ru5) the landing report counts one landing and the one reused verdict" "1|1" \
  "$(printf '%s\n' "$RUR" | sed -n 's/^landings: queue=\([0-9]*\) .*/\1/p')|$(printf '%s\n' "$RUR" | sed -n 's/.* reused=\([0-9]*\) .*/\1/p')"

section "§PARTS: the report splits each landing's wait into queued, gate, suites and rework, and names who held the room"
# fails-when: a return's seconds count in rework and again in queued (pt1); the parts line is missing (pt2); the gate
# is kept without the runs that overlapped it (pg); the 2.7.0 shape's batch and drain lines read as other parts (pto).
# THE LOG, by hand, minutes after 2026-11-03T00:00Z: T1 is checked 2-16 and runs a 3-15. T4 is checked 3-21, asks for
# b at 4 and is admitted at 14 while T1's a holds the room. T3 runs a red 34-37, is returned, ready again at 42, green.
pt_e() { printf '%d' $((1793664000 + $1 * 60)); }
pt_l() { printf 'run/v1|%s|at=2026-11-03T00:%s:00Z\n' "$2" "$1"; }
pt_v() {  # <at mm> <row> <commit> <suite> <result> <asked mm> <admitted mm> [k=v]
  pt_l "$1" "ev=verdict|row=$2|commit=$3|suite=$4|result=$5|log=-|admitted=$(pt_e "$7")|asked=$(pt_e "$6")|behind=-|width=2|${8:-tree=-}"
}
pt_report() { ( cd "$1" && bash -c '. "$1/lib/line.sh" && . "$1/lib/patrol.sh" && . "$1/lib/gate.sh" && . "$2/poker/line.sh" && _lr_reader || exit 9
  landing_report "$3" "$PWD" yes "$4"' _ "$REPO/payload/scripts" "$BIONIC_HOOKS_DIR" "$(ll_plan "$1")" "${2:-}" 2>/dev/null ); }
pt_parts() { printf '%s\n' "$1" | awk -v r="$2" '$1 == r { for (i = 3; i <= NF; i++) if ($i ~ /^(minutes|queued|gate|suites|rework|held-by)=/) s = s " " $i; print substr(s, 2) }'; }
PT="$(ll_world)"
{ pt_l 00 'ev=ready|row=T1|commit=c1'; pt_l 01 'ev=ready|row=T4|commit=c4'
  pt_l 02 'ev=check|state=start|row=T1|commit=c1'; pt_l 02 'ev=candidate|row=T1|base=b0|commit=k1'
  pt_l 03 'ev=check|state=start|row=T4|commit=c4'; pt_l 03 'ev=candidate|row=T4|base=b0|commit=k4'
  pt_l 08 'ev=check|state=waiting|row=T4|on=held|req=-'
  pt_v 15 T1 k1 a.test.sh green 03 03; pt_l 16 'ev=published|row=T1|commit=k1|kind=queue|by=-|why=-'
  pt_l 16 'ev=check|state=stop|row=T1|commit=c1|why=published'
  pt_v 20 T4 k4 b.test.sh green 04 14; pt_l 21 'ev=published|row=T4|commit=k4|kind=queue|by=-|why=-'
  pt_l 21 'ev=check|state=stop|row=T4|commit=c4|why=published'
  pt_l 30 'ev=ready|row=T3|commit=c3'; pt_l 33 'ev=check|state=start|row=T3|commit=c3'
  pt_l 33 'ev=candidate|row=T3|base=b1|commit=k3'; pt_v 37 T3 k3 a.test.sh red 34 34
  pt_l 37 'ev=returned|row=T3|why=red|detail=-|log=-'; pt_l 37 'ev=check|state=stop|row=T3|commit=c3|why=returned'
  pt_l 42 'ev=ready|row=T3|commit=c3b'; pt_l 43 'ev=check|state=start|row=T3|commit=c3b'
  pt_l 43 'ev=candidate|row=T3|base=b2|commit=k3b'; pt_v 48 T3 k3b a.test.sh green 44 44
  pt_l 49 'ev=published|row=T3|commit=k3b|kind=queue|by=-|why=-'; pt_l 49 'ev=check|state=stop|row=T3|commit=c3b|why=published'
} >> "$(ll_log "$PT")"
seal_fixture "$(ll_plan "$PT")" "$(ll_log "$PT")"
PTR="$(pt_report "$PT")"
expect_eq "(pt1) each landing's four parts, the return's five minutes in rework alone" \
  "minutes=16.0 queued=2.0 gate=0.0 suites=14.0 rework=0.0|minutes=20.0 queued=2.0 gate=10.0 suites=8.0 rework=0.0|minutes=19.0 queued=4.0 gate=0.0 suites=10.0 rework=5.0" \
  "$(for r in T1 T4 T3; do pt_parts "$PTR" "$r" | sed 's/ held-by=[^ ]*//'; done | paste -sd'|' -)"
expect_eq "(pt1b) …and on every row the four sum to its minutes within 1.0" "T1 T4 T3" \
  "$(printf '%s\n' "$PTR" | awk '$2 == "queue" { s = 0; for (i = 3; i <= NF; i++) { split($i, kv, "=")
    if (kv[1] == "minutes") m = kv[2]; else if (kv[1] ~ /^(queued|gate|suites|rework)$/) s += kv[2] }
    d = s - m; if (d < 0) d = -d; if (d <= 1.0) o = o " " $1 } END { print substr(o, 2) }')"
expect_eq "(pt2) a second line prints each part's median and 75th percentile" \
  "parts: queued median=2.0m p75=3.0m · gate median=0.0m p75=5.0m · suites median=10.0m p75=12.0m · rework median=0.0m p75=2.5m" \
  "$(printf '%s\n' "$PTR" | sed -n 2p)"
expect_eq "(pg) the gate's ten minutes name T1's a, which held the room; the rows that never waited name none" \
  "held-by=T1/a.test.sh:10.0m|held-by=-|held-by=-" \
  "$(for r in T4 T1 T3; do pt_parts "$PTR" "$r" | sed 's/.* //'; done | paste -sd'|' -)"
# THE 2.7.0 SHAPE: T3 again, carried by a drainer; a batch stands for the check's start, no drainer is queued.
PO="$(ll_world)"
{ pt_l 29 'ev=drain|state=stop|why=idle'; pt_l 30 'ev=ready|row=T3|commit=c3'; pt_l 31 'ev=drain|state=start'
  pt_l 31 'ev=carry|row=T3|commit=c3'; pt_l 32 'ev=candidate|row=T3|base=b1|commit=k3'
  pt_l 33 'ev=batch|id=bA|rows=T3|base=b1|commit=k3|tree=-'; pt_v 37 T3 k3 a.test.sh red 34 34 batch=bA
  pt_l 37 'ev=returned|row=T3|why=red|detail=-|log=-'; pt_l 38 'ev=drain|state=stop|why=idle'
  pt_l 42 'ev=ready|row=T3|commit=c3b'; pt_l 42 'ev=drain|state=start'; pt_l 42 'ev=carry|row=T3|commit=c3b'
  pt_l 43 'ev=batch|id=bB|rows=T3|base=b2|commit=k3b|tree=-'; pt_v 48 T3 k3b a.test.sh green 44 44 batch=bB
  pt_l 49 'ev=published|row=T3|commit=k3b|kind=queue|by=-|why=-|batch=bB'; pt_l 49 'ev=drain|state=stop|why=idle'
} >> "$(ll_log "$PO")"
seal_fixture "$(ll_plan "$PO")" "$(ll_log "$PO")"
expect_eq "(pto) the same landing written by the 2.7.0 line gives the same four parts" \
  "minutes=19.0 queued=4.0 gate=0.0 suites=10.0 rework=5.0 held-by=-" "$(pt_parts "$(pt_report "$PO")" T3)"
pt_run() { pt_l "$1" "ev=run|log=r$1.log|rc=0" >> "$(ll_log "$PT")"; seal_fixture "$(ll_plan "$PT")" "$(ll_log "$PT")"
  pt_report "$PT" 2026-11-03T00:52:00Z | sed -n 's/.* run=\([0-9]*\) .*/\1/p'; }
expect_eq "(pti) a note at an instant counts the runs to it, the same once a later run is written" "1|1" "$(pt_run 50)|$(pt_run 55)"

section "§LANDS: the entries amend --lands set are the ones the row's next ready runs, with its writer and tree"
# fails-when: ready reads lands_on= from the first roster row (it runs a), or the writer or tree moves.
LS="$(ll_world)"; ll_launch "$LS" T1 a.test.sh
( cd "$LS" && CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" \
  bash "$BIONIC_HOOKS_DIR/session-poker.sh" amend wx-T1 --lands a.test.sh=b.test.sh --reason 'b proves it' >/dev/null 2>&1 )
ll_verb "$LS" T1; LSE="$(ll_ev "$LS" ready)"
expect_eq "(ls1) ready runs b alone, green, with the launch row's writer and tree" \
  "0|b.test.sh|wx-T1|$LS/.worktrees/T1|b.test.sh:green" "$LL_RC|$(ll_field "$LSE" suites)|$(ll_field "$LSE" name)|$(ll_field "$LSE" tree)|$(
  ll_ev "$LS" verdict | sed 's/.*|suite=\([^|]*\)|result=\([^|]*\)|.*/\1:\2/' | paste -sd' ' -)"
expect_contains "(ls2) …after the change's hand line" "|name=wx-T1|row=T1|lands=a.test.sh>b.test.sh|" "$(ll_ev "$LS" hand)"

section "§OVERRUN: a queued landing's overrun line is written at its publish, never for a red that did not land"
# fails-when: the line is written when the check passes, before the suites, so a red writes one (ov1) and its re-land a second (ov2).
OV="$(ll_world)"; OVT="$OV/.worktrees/T1"
printf 'echo "overrun: tests 5/0 · within 10"\n' > "$OV/chk.sh"; printf 'release-check: bash chk.sh\n' >> "$OV/.bionic/config.yaml"
git -C "$OV" add chk.sh && git -C "$OV" commit -qm "a check inside its rule"
ll_launch "$OV" T1 a.test.sh
ll_commit_suite "$OV" T1 a 'F=1; [ "$F" = 0 ] || echo "FAIL: a planted red"
echo; echo "a.test.sh: $((1 - F))/1 passed, $F failed  sections=1 setup=0"; exit "$F"'
ll_verb "$OV" T1
expect_eq "(ov1) the check passes, a is red: T1 is returned and no overrun line is written (ov2 reads one)" "RED T1|0" \
  "$(printf '%s\n' "$LL_OUT" | grep '^RED ' | cut -d' ' -f1-2)|$(ll_ev "$OV" overrun | grep -c . || :)"
sed 's/^F=1;/F=0;/' "$OVT/tests/a.test.sh" > "$WORLD_ROOT/ov-a" && cat "$WORLD_ROOT/ov-a" > "$OVT/tests/a.test.sh" && git -C "$OVT" commit -qam "T1: a green"
ll_verb "$OV" T1
expect_eq "(ov2) re-landed green it publishes with exactly one overrun line, its row's" "0|1|1" \
  "$LL_RC|$(ll_ev "$OV" overrun | grep -c . || :)|$(ll_ev "$OV" overrun | grep -c '|budget=tests|n=5|amount=0|row=T1|' || :)"

section "§LOG:ready writes its acts to the run's log, and no landing record; a part is no landing"
# fails-when: §READY leaves no ready of T1 in run.log or a second file of events beside it; a row-less part reads as a landing.
expect_eq "(lg1) the run's log holds T1's ready event, and of the record's files run.log alone holds event lines" "T1|run.log" \
  "$(awk -F'|' '$1 == "run/v1" && $2 == "ev=ready" { print substr($3, 5); exit }' "$(ll_log "$RR")" 2>/dev/null)|$(cd "$RR/.bionic/docs/record/wave-x" 2>/dev/null && /usr/bin/grep -lE '^(line|owed|run)/v1[|]' -- * 2>/dev/null | paste -sd' ' -)"
TW="$(ll_world)"; TWP="$(ll_plan "$TW")"; TWL="$(ll_log "$TW")"; TWC=0123456789abcdef0123456789abcdef01234567
tw_lib() { ( . "$REPO/payload/scripts/lib/roots.sh" >/dev/null 2>&1; . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1 \
  && . "$REPO/payload/scripts/lib/units.sh" >/dev/null 2>&1 && "$@" ) 2>/dev/null; }
printf 'run/v1|ev=published|row=T3|commit=c3|kind=queue|by=-|why=-|at=2026-11-03T00:00:03Z\n' >> "$TWL"
printf 'run/v1|ev=published|part=reviews|commit=%s|branch=wave/x|tree=-|by=T3|at=2026-11-03T00:00:05Z\n' "$TWC" >> "$TWL"
seal_fixture "$TWP" "$TWL"
expect_eq "(lg3) a part is no landing: the record's landings and the reader's landed rows are T3 alone, the part in the log" "T3|T3|1" \
  "$(tw_lib units_record_landings "$TWL" | cut -f2 | paste -sd' ' -)|$(bash "$REPO/payload/scripts/reader.sh" "$TWP" landed | sed -n 's/.*|row=\([^|]*\)|.*/\1/p' | paste -sd' ' -)|$(grep -c '|part=reviews|' "$TWL")"

finish
