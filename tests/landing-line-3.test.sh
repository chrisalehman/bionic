#!/bin/bash
# tests/landing-line-3.test.sh — the landing line, part 3 of 3; part 1 is tests/landing-line-1.test.sh.
# Usage: bash tests/landing-line-3.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"

ll_carrier_env

section "§SIDE: one drainer carries two landings in line order, the younger built on the elder's landing"
RW="$(ll_rworld)"
ll_commit_suite "$RW" T1 a "$(ll_block_body s-T1 a green)"
ll_commit_suite "$RW" T2 b "$(ll_block_body s-T2 b green)"
ll_verb_bg "$RW" T1 "$WORLD_ROOT/s-T1.out"
ll_wait_lines "$LL_SIG/s-T1.runs" 1
ll_verb_bg "$RW" T2 "$WORLD_ROOT/s-T2.out"
expect_true "(w1-pre) T2 is queued while T1's run holds" ll_wait_ready "$RW" T2
expect_false "(w1) T2 has no candidate in the 2 s while T1's run is open" wait_for 2 ll_has_cand "$RW" T2
SW_KEY="$(ll_open_landing)"
expect_eq "(w1) T1's run is the one open landing run, tagged with T1's landing key" "a.test.sh|T1" \
  "$(for f in "$BIONIC_GATE_DIR"/requests/*; do
       grep -q '^admitted=' "$f" && ! grep -q '^ended=' "$f" && grep -q '^kind=landing$' "$f" && sed -n 's/^key=//p' "$f"
     done | sort | tr '\n' ' ' | sed 's/ $//')|${SW_KEY##*:}"
SW_D="$(ll_drainer "$RW")"
touch "$LL_SIG/s-T1.go"
expect_true "(w2-pre) T2's run starts once T1 has landed" ll_wait_lines "$LL_SIG/s-T2.runs" 1
touch "$LL_SIG/s-T2.go"
ll_wait_file "$WORLD_ROOT/s-T1.out.rc" 300; ll_wait_file "$WORLD_ROOT/s-T2.out.rc" 300
expect_eq "(w2) both publish" "0 0" "$(cat "$WORLD_ROOT/s-T1.out.rc" 2>/dev/null) $(cat "$WORLD_ROOT/s-T2.out.rc" 2>/dev/null)"
expect_eq "(w2) …in order, T2's run on its candidate, built on the commit T1 published: one run each" \
  "T1 T2 1 1 $(ll_nth_cand "$RW" T2) $(ll_nth_cand "$RW" T1)" \
  "$(ll_ev "$RW" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ')$(ll_lines "$LL_SIG/s-T1.runs") $(ll_lines "$LL_SIG/s-T2.runs") $(head -1 "$LL_SIG/s-T2.runs" 2>/dev/null) $(git -C "$RW" rev-parse "$(ll_nth_cand "$RW" T2)^1")"
expect_eq "(w2) …both carried by the one drainer the first ready started" "yes|carry T1 carry T2" \
  "$([ -n "$SW_D" ] && [ "$SW_D" = "$(ll_drainer "$RW")" ] && echo yes)|$(grep '^carry ' "$(ll_drain_log "$RW")" | cut -d' ' -f1-2 | tr '\n' ' ' | sed 's/ $//')"

section "§WITHIN: --within bounds no landing: the call queues the row and the line carries it past the time"
# The gate keeps each suite's duration under its project: the 600 s is planted in the fixture repository the landing
# runs in, ten times the --within the call is given.
RN="$(ll_world)"; ll_launch "$RN" T1 c
( cd "$RN" && world_cost c.test.sh 600 )
( cd "$RN" && world_suite c green >/dev/null ) && git -C "$RN" add tests/c.test.sh && git -C "$RN" commit -qm "suite c"
ll_verb "$RN" T1 --within 60
expect_eq "(n1) a suite promising 600 s and a call given 60 s: the call says QUEUED and exits 0" "0|QUEUED T1" \
  "$LL_READY_RC|$(printf '%s\n' "$LL_READY" | head -1 | cut -d' ' -f1-2)"
expect_eq "(n2) …and the line carries the row to its landing" "0|LANDED T1" \
  "$LL_RC|$(printf '%s\n' "$LL_OUT" | grep '^LANDED ' | cut -d' ' -f1-2)"
N2V="$(ll_ev "$RN" verdict | log_untag)"
expect_regex "(n2f-pre) the gate's request for the run holds its promise and its admission and end" '^600 [0-9]+$' \
  "$(ll_req_last c.test.sh promise) $(ll_req_last c.test.sh actual)"
expect_eq "(n2f) AC-4.2 the verdict carries promised=600 and actual= the gate's ended less admitted, after width=" \
  "600 $(ll_req_last c.test.sh actual) yes" \
  "$(ll_field "$N2V" promised) $(ll_field "$N2V" actual) $(printf '%s\n' "$N2V" | grep -qE '\|width=[^|]+\|promised=600\|actual=[0-9]+\|' && echo yes)"

section "§ANCHORS: ready checks every anchor on the candidate and refuses a moved one (wave-35 T3; D16, AC-7.2)"
# The accepted head carries lib/line.sh and tests/c.test.sh, whose anchor inserts before a comment in it.
# T1 takes the head, then rewords (or leaves) that comment, and lands on a.test.sh alone: c.test.sh is
# never run, so only the check over every suite in the tree can see the anchor it moved.
ll_anchor_world() {
  local r t
  r="$(ll_rworld)" || return 1
  t="$r/.worktrees/T1"
  mkdir -p "$r/lib"
  printf '%s\n' '#!/bin/bash' '  # THE ANCHORED COMMENT' 'echo shipped' > "$r/lib/line.sh"
  printf '%s\n' '#!/bin/bash' '. "$(dirname "$0")/lib/assert.sh"' \
    "anchor insert lib/line.sh '  # THE ANCHORED COMMENT' 'echo mutant' \"\$TMPDIR/m\"" > "$r/tests/c.test.sh"
  git -C "$r" add lib/line.sh tests/c.test.sh && git -C "$r" commit -qm "head: an anchored comment"
  git -C "$t" merge -q --no-edit wave/x
  printf '%s\n' '#!/bin/bash' "$1" 'echo shipped, edited' > "$t/lib/line.sh"
  git -C "$t" commit -qam "T1: line.sh edited"
  printf '%s' "$r"
}
RAN="$(ll_anchor_world '  # THE ANCHORED COMMENT')"; HAN="$(ll_head "$RAN")"
ll_verb "$RAN" T1
expect_eq "(an1-pre) a row that keeps the anchored comment lands (exit 0), the check run over the candidate" "0" "$LL_RC"
expect_contains "(an1-pre) …printing LANDED" "LANDED T1 " "$LL_OUT"
RAM="$(ll_anchor_world '  # THE COMMENT, REWORDED')"; HAM="$(ll_head "$RAM")"
ll_verb "$RAM" T1
expect_eq "(an1) the row that rewords it, landing on a.test.sh, is refused (exit 2)" "2" "$LL_RC"
expect_contains "(an1) …saying the anchor moved, for this row" "REFUSED reason=anchor-moved row=T1" "$LL_OUT"
expect_contains "(an1) …naming the suite and line whose anchor it moved" \
  "MOVED tests/c.test.sh:3 insert lib/line.sh found=0" "$LL_OUT"
expect_eq "(an1) …and nothing is published" "$HAM" "$(ll_head "$RAM")"
expect_eq "(an1) …the entry is returned, why=anchor-moved" "anchor-moved" \
  "$(ll_field "$(ll_ev "$RAM" returned)" why)"
expect_eq "(an1) …before any suite ran on the candidate" "" "$(ll_ev "$RAM" verdict)"
expect_nonempty "(an1) …over a candidate that was built" "$(ll_ev "$RAM" candidate)"

ll_flaky_body() {
  local cut="kill -9 \$\$"
  [ "$4" = none ] && cut="exit 0"
  printf 'n=$(cat "$LL_SIG/%s.n" 2>/dev/null || echo 0); n=$((n + 1)); echo "$n" > "$LL_SIG/%s.n"\necho "PASS: run $n"\nif [ "$n" -le %s ]; then %s; fi\necho; echo "%s.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"; exit 0\n' \
    "$1" "$1" "$3" "$cut" "$2"
}

section "§NOVERDICT: a run with no verdict sends nothing back; the suite is asked again (AC-9.1)"
RV="$(ll_rworld)"
ll_commit_suite "$RV" T1 a "$(ll_flaky_body v1 a 1 kill)"
ll_verb "$RV" T1
KV="$(ll_last_cand "$RV" T1)"
expect_nonempty "(v1-pre) a candidate was built" "$KV"
expect_eq "(v1) a run killed by a signal, then a green one: ready exits 0" "0" "$LL_RC"
expect_match "(v1) …printing LANDED" "LANDED T1 ${KV}*" "$LL_OUT"
expect_eq "(v1) the suite was asked again on the one candidate: none, then green" "none green" "$(ll_results "$RV" T1 "$KV")"
expect_regex "(v1) …the none verdict names its own log" \
  "\\|commit=${KV}\\|suite=a.test.sh\\|result=none\\|log=${RV}/.bionic/docs/record/wave-x/line/T1-a-${KV:0:12}.log\\|" "$(ll_ev "$RV" verdict)"
expect_eq "(v1) the row is published, never returned" "T1|" \
  "$(ll_ev "$RV" published | sed 's/.*|row=\([^|]*\)|.*/\1/')|$(ll_ev "$RV" returned)"
RV2="$(ll_rworld)"
ll_commit_suite "$RV2" T1 a "$(ll_flaky_body v2 a 1 none)"
ll_verb "$RV2" T1
KV2="$(ll_last_cand "$RV2" T1)"
expect_eq "(v2) a run that exits 0 with no end line is no verdict, not green: none, then green, published" "0 none green" \
  "$LL_RC $(ll_results "$RV2" T1 "$KV2")"

section "§STALLED: a second run with no verdict stalls the entry; no third run starts; the line passes over it (AC-9.2)"
RT="$(ll_rworld)"; HT="$(ll_head "$RT")"
( cd "$RT/.worktrees/T1" && world_suite a none >/dev/null ) && git -C "$RT/.worktrees/T1" commit -qam "T1: a ends early"
ll_verb "$RT" T1
KT="$(ll_last_cand "$RT" T1)"
LT1="$RT/.bionic/docs/record/wave-x/line/T1-a-${KT:0:12}.log"; LT2="$RT/.bionic/docs/record/wave-x/line/T1-a-${KT:0:12}-2.log"
expect_eq "(t1) two runs with no end line: ready exits 70" "70" "$LL_RC"
expect_eq "(t1) …printing STALLED, both logs and the end line it read for" \
  "STALLED T1 ${LT1},${LT2} — neither log holds the end line ready reads: \"a.test.sh: <p>/<t> passed, <f> failed\"" "$LL_OUT"
expect_regex "(t1) …one stalled event naming both logs" "^run/v1\\|ev=stalled\\|row=T1\\|logs=${LT1},${LT2}\\|at=[0-9T:-]+Z$" "$(ll_ev "$RT" stalled | log_untag)"
expect_eq "(t1) …two runs, no third" "none none" "$(ll_results "$RT" T1 "$KT")"
expect_eq "(t1) …the entry kept on the line, stalled, nothing returned or published" "T1 stalled||$HT" \
  "$(line_state "$(ll_plan "$RT")" | cut -f1,7 | tr '\t' ' ')|$(ll_ev "$RT" returned)|$(ll_head "$RT")"
RT2="$(ll_rworld)"
( cd "$RT2/.worktrees/T1" && world_suite a kill >/dev/null ) && git -C "$RT2/.worktrees/T1" commit -qam "T1: a is killed"
ll_verb "$RT2" T1
expect_eq "(t2) two runs killed by a signal: exit 70, two none verdicts" "70 none none" "$LL_RC $(ll_results "$RT2" T1 "$(ll_last_cand "$RT2" T1)")"
RT3="$(ll_world)"; ll_launch "$RT3" T1 z
ll_verb "$RT3" T1
expect_eq "(t3) a suite that cannot start (the candidate has no tests/z.test.sh): exit 70, two none verdicts" "70 none none" \
  "$LL_RC $(ll_results "$RT3" T1 "$(ll_last_cand "$RT3" T1)")"
RT4="$(ll_world)"; HT4="$(ll_head "$RT4")"
ll_ready "$RT4" T1 "$(ll_carrier)" >/dev/null; ll_cand "$RT4" T1 "$HT4" >/dev/null
line_event "$(ll_plan "$RT4")" stalled row=T1 logs=x.log,y.log >/dev/null
ll_ready "$RT4" T2 "$(ll_carrier)" >/dev/null; KT4="$(ll_cand "$RT4" T2 "$HT4")"; ll_green "$RT4" T2 "$KT4"
expect_eq "(t4-pre) T1 is present and stalled ahead of T2, whose base the base rule makes the accepted head" \
  "T1 yes stalled|T2 yes $HT4" \
  "$(line_state "$(ll_plan "$RT4")" | awk -F'\t' '$1 == "T1" { a = $1 " " $4 " " $7 } $1 == "T2" { b = $1 " " $4 " " $5 } END { print a "|" b }')"
ll_pub "$RT4" T2
expect_eq "(t4) the publish passes over the stalled entry: T2 is published (rc 0)" "0 $KT4" "$LL_RC $(ll_head "$RT4")"
RT5="$(ll_rworld)"
ll_commit_suite "$RT5" T1 a "$(ll_flaky_body t5 a 2 kill)"
ll_verb "$RT5" T1
expect_eq "(t5-pre) the first ready stalls" "70" "$LL_RC"
ll_verb_bg "$RT5" T1 "$WORLD_ROOT/t5.out"; T5_BG=$!
ll_wait_file "$WORLD_ROOT/t5.out.rc" 1200 || ll_kill_bg "$T5_BG" "$RT5"
expect_eq "(t5) ready again after STALLED carries the entry and lands it (a third run, asked for)" "0 none none green" \
  "$(cat "$WORLD_ROOT/t5.out.rc" 2>/dev/null) $(ll_results "$RT5" T1 "$(ll_last_cand "$RT5" T1)")"
RT6="$(ll_rworld)"
( cd "$RT6/.worktrees/T1" && world_suite a none >/dev/null ) && git -C "$RT6/.worktrees/T1" commit -qam "T1: a ends early"
LL_MUTANT='s/-ge 2 \]/-ge 99 ]/' LL_MUTANT_FN=_line_carry ll_drive "$RT6" T1 "$WORLD_ROOT/t6.out"; T6_BG=$!
i=0; while [ "$i" -lt 300 ] && [ "$(ll_ev "$RT6" verdict | grep -c 'result=none')" -lt 3 ]; do sleep 0.1; i=$((i + 1)); done
ll_kill_bg "$T6_BG" "$RT6"
expect_eq "(t6m) …and no stalled event" "" "$(ll_ev "$RT6" stalled)"

section "§STALL-LINE: a stall says which end line the suite's log lacks (AC-25.1)"
# A suite that exits 0 and prints no end line is no verdict, so the entry stalls on its second run.
RSL="$(ll_rworld)"
( cd "$RSL/.worktrees/T1" && world_suite a none >/dev/null ) && git -C "$RSL/.worktrees/T1" commit -qam "T1: a prints no end line"
ll_verb "$RSL" T1
KSL="$(ll_last_cand "$RSL" T1)"
LSL1="$RSL/.bionic/docs/record/wave-x/line/T1-a-${KSL:0:12}.log"; LSL2="$RSL/.bionic/docs/record/wave-x/line/T1-a-${KSL:0:12}-2.log"
expect_eq "(sl0) precondition: the suite exited 0, both logs hold its output and neither holds an end line" "70|PASS: a ran|PASS: a ran|0" \
  "$LL_RC|$(head -n1 "$LSL1")|$(head -n1 "$LSL2")|$(cat "$LSL1" "$LSL2" | grep -Ec '^[^ ]+: [0-9]+/[0-9]+ passed, [0-9]+ failed' || true)"
expect_contains "(sl1) the stall names the end line ready reads" "neither log holds the end line ready reads" "$LL_OUT"
expect_contains "(sl2) …in the shape the harness prints it, for the suite that lacks it" "\"a.test.sh: <p>/<t> passed, <f> failed\"" "$LL_OUT"
expect_contains "(sl3) …and still names both logs, as a writer reads them first" "${LSL1},${LSL2}" "$LL_OUT"

section "§NUMBERS-JUDGE: the release numbers a landing past the release writes are the judge copy's release-note"
# The judge's copy of release-note prints the block one way and the accepted head's own copy one field more; a row landing past the
# published release row has its numbers rendered by the judge's copy.
# fails-when: the renderer is the plugin root's or the head's, so the landing is refused in the renderer's words or the block carries extra=1.
nj_stub() {
  printf '%s\n' '#!/bin/bash' '[ "$1" = release-note ] || exit 2' \
    "printf '### The landing numbers\\n\\n\`landing-report --rows\` at %s on %s:\\n\\n\`\`\`\\nlandings: judge=1$1\\n\`\`\`\\n' \"\$3\" \"\$5\""
}
RJ="$(ll_world)"; PJ="$(ll_plan "$RJ")"
mkdir -p "$RJ/hooks"; nj_stub "" > "$RJ/hooks/session-poker.sh"
printf '# Changelog\n\n## 9.9.9 — 2026-10-20\n\n### The landing numbers\n\n`landing-report --rows` at 0 on 2026-10-20T00:00:00Z:\n\n```\nlandings: as released\n```\n\n## 9.9.8 — 2026-10-01\n\n- before\n' \
  > "$RJ/CHANGELOG.md"
git -C "$RJ" add hooks/session-poker.sh CHANGELOG.md && git -C "$RJ" commit -qm "the release and its renderer"
NJ_JUDGE="$(ll_head "$RJ")"
nj_stub " extra=1" > "$RJ/hooks/session-poker.sh" && git -C "$RJ" commit -qam "the renderer prints a field more"
NJ_HEAD="$(ll_head "$RJ")"
awk -v j="$NJ_JUDGE" '{ print } /^working-branch: / { print "release: 9.9.9"; print "base-sha: " j }
  /^\| T2 \| 4 \| build \|/ { print "| T9 | 7 | doc | the release 9.9.9 | — | 10 | REQ-1 | CHANGELOG.md | — |" }' \
  "$PJ" > "$PJ.n" && mv "$PJ.n" "$PJ"
printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%s\n' 'dispatch|row=T9|name=wx-T9' 1Z 'tree|row=T9|path=.worktrees/T9' 2Z \
  "published|row=T9|commit=$NJ_JUDGE|kind=hand|by=t|why=w" 3Z >> "$(ll_log "$RJ")"; seal_fixture "$PJ" "$(ll_log "$RJ")"
expect_eq "(nj0) precondition: the judge's copy and the head's differ by the one field, and the plan names the judge as its base" \
  "1 0 1 base-sha: $NJ_JUDGE" \
  "$(git -C "$RJ" show "$NJ_HEAD:hooks/session-poker.sh" | grep -c 'judge=1 extra=1') $(git -C "$RJ" show "$NJ_JUDGE:hooks/session-poker.sh" | grep -c 'extra=1') $(grep -c '^| T9 | 7 | doc |' "$PJ") $(grep '^base-sha: ' "$PJ")"
ll_ready "$RJ" T1 "$(ll_carrier)" >/dev/null
KJ="$(ll_cand "$RJ" T1 "$NJ_HEAD")"; ll_green "$RJ" T1 "$KJ"
ll_pub "$RJ" T1
NJ_TIP="$(ll_head "$RJ")"
expect_eq "(nj1) the row past the release lands (exit 0)" "0" "$LL_RC"
expect_contains "(nj1b) …its publish names the numbers commit on the candidate" "|row=T1|commit=$KJ|kind=queue|by=-|why=-|numbers=$NJ_TIP|" \
  "$(ll_ev "$RJ" published)"
NJ_BLOCK="$(git -C "$RJ" show "$NJ_TIP:CHANGELOG.md" 2>/dev/null | awk '/^## 9\.9\.9 / { f = 1; next } /^## / { f = 0 } f && NF')"
NJ_ON="$(printf '%s\n' "$NJ_BLOCK" | sed -n 's/^`landing-report --rows` at [0-9a-f]* on \([0-9TZ:-]*\):$/\1/p')"
expect_regex "(nj2-0) the entry's block names the candidate and an instant" '^[0-9]{4}-[0-9]{2}-[0-9]{2}T' "$NJ_ON"
expect_eq "(nj2) …and equals, line for line, what the judge's copy prints for that head and instant" \
  "$(git -C "$RJ" show "$NJ_JUDGE:hooks/session-poker.sh" | bash -s release-note --at "$KJ" --on "$NJ_ON" "$PJ" | awk NF)" "$NJ_BLOCK"
expect_absent "(nj2b) …never the head's field" "extra=1" "$NJ_BLOCK"

section "§BORN-AT-8: past judgment only a fix born of a failing review lands; any other row is refused past-judgment"
# The reading and the markers are planted in the shapes `proof-add review` and `task-add --born` write them.
# fails-when: lib/worktree.sh `_wt_land_checks` keeps the past-judgment refusal for the born row (ba3), or admits a row the born rule does not name: unborn (ba1), regression-born (ba2), born of a review no longer failing (ba4).
ba_born() { LOG_AT=2026-10-20T00:00:00Z bash -c '. "$1/units.sh" && units_born_event "${@:2}"' _ "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "${@:2}"; }
ba_world() {
  local r p h b
  r="$(ll_rworld)" || return 1
  p="$(ll_plan "$r")"; h="$(ll_head "$r")"; b="$(git -C "$r" rev-parse main)"
  printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 1\nfinding: 1 S1 off T1.txt:1 the row is wrong\nshown: 1 cat T1.txt\n' \
    "$b" "$h" > "$r/.bionic/docs/record/wave-x/rev.md"
  BA_B="$b" awk '{ print } /^working-branch: / && !fm { fm = 1; print "rigor: single"; print "scale: task"; print "base-sha: " ENVIRON["BA_B"] }' \
    "$p" > "$p.n" && mv "$p.n" "$p"
  printf 'run/v1|ev=%s|at=2026-10-20T00:0%s:00Z\n' 'step|n=5' 1 'step|n=6' 2 'step|n=7' 3 'step|n=8' 4 \
    "proof|kind=review|head=$h|evidence=record/wave-x/rev.md|question=structure|reader=w-rev|result=fail|scope=piece" 5 >> "$(ll_log "$r")"
  seal_fixture "$p" "$(ll_log "$r")"; ba_born "$r" T1 "review S1 off" record/wave-x/rev.md#1 || return 1
  printf '%s' "$r"
}
ba_step() { bash "$REPO/payload/scripts/reader.sh" "$1" step 2>/dev/null | sed -n 's/^n=//p'; }
ba_ready_rows() { ll_ev "$1" ready | sed -n 's/^[a-z]*\/v1|ev=ready|row=\([^|]*\)|.*/\1/p' | tr '\n' ' ' | sed 's/ $//'; }
RB="$(ba_world)"; PB="$(ll_plan "$RB")"
expect_eq "(ba0) precondition: the run reads step 8 and the judge reads structure failing on rev.md" "8|failing	record/wave-x/rev.md" \
  "$(ba_step "$PB")|$(bash -c '. "$1/proof.sh" && facts_state "$2" "$3"' _ "$REPO/payload/scripts/lib" "$PB" "$(ll_head "$RB")" 2>/dev/null \
     | awk -F'\t' '$1 == "review" && $2 == "structure" { print $5 "\t" $6 }')"
ll_verb "$RB" T2
expect_eq "(ba1) an unborn row is refused (exit 2)" "2" "$LL_RC"
expect_contains "(ba1) …past-judgment, as before" "REFUSED reason=past-judgment why=current-8" "$LL_OUT"
ba_born "$RB" T2 "regression a.test.sh" floor
expect_contains "(ba2-pre) T2 carries the regression-born marker" "|ev=born|row=T2|reason=regression a.test.sh|finding=floor|" "$(cat "$(ll_log "$RB")")"
ll_verb "$RB" T2
expect_eq "(ba2) a row born of a regression's red is refused past-judgment too (exit 2)" "2 yes" \
  "$LL_RC $(printf '%s' "$LL_OUT" | grep -qF 'REFUSED reason=past-judgment why=current-8' && echo yes || echo no)"
ll_verb "$RB" T1
expect_eq "(ba3) the row born of the failing review's finding lands by ready at current 8 (exit 0)" "0" "$LL_RC"
expect_contains "(ba3) …printing LANDED" "LANDED T1 " "$LL_OUT"
expect_contains "(ba3) …published by the queue" "|row=T1|commit=$(ll_head "$RB")|kind=queue|" "$(ll_ev "$RB" published)"
expect_eq "(ba3) …the step never moved back" "8" "$(ba_step "$PB")"
expect_eq "(ba1-ba2) the refused rows entered nothing: the record's ready events are T1's alone (ba3 read the same extractor)" "T1" \
  "$(ba_ready_rows "$RB")"
git -C "$RB" worktree add --quiet -b wt/T3 "$RB/.worktrees/T3" wave/x >/dev/null 2>&1 && ln -s "$RB/.bionic" "$RB/.worktrees/T3/.bionic" \
  && printf 'T3 work\n' > "$RB/.worktrees/T3/T3.txt" && git -C "$RB/.worktrees/T3" add T3.txt && git -C "$RB/.worktrees/T3" commit -qm "T3: one commit"
awk '{ print } /^\| T2 \|/ { print "| T3 | 4 | build | row three | — | 10 | REQ-1 | T3.txt | — |" }' "$PB" > "$PB.n" && mv "$PB.n" "$PB"
printf 'run/v1|ev=%s|at=2026-10-20T00:09:0%s\n' 'dispatch|row=T3|name=wx-T3' 1Z 'tree|row=T3|path=.worktrees/T3' 2Z >> "$(ll_log "$RB")"; seal_fixture "$PB" "$(ll_log "$RB")"
roster_row_fixture session="$WORLD_SID" name=wx-T3 agent_id=a00T3 plan="$PB" >> "$RB/.bionic/tmp/roster-$WORLD_SID.state"; ll_launch "$RB" T3 a.test.sh
ba_born "$RB" T3 "review S1 off" record/wave-x/rev.md#1
ll_verb "$RB" T3
expect_eq "(ba4) once T1 answered the review, a row born of the same finding is refused past-judgment (exit 2)" "2 yes" \
  "$LL_RC $(printf '%s' "$LL_OUT" | grep -qF 'REFUSED reason=past-judgment why=current-8' && echo yes || echo no)"

section "§INTEGRATE: an integrate row is told its own route, and a removed tree lets the tick land its record"
# The tick lands a launched row only while the fill's tree cell for it is empty (hooks/poker/tick.sh), so that cell is the tick's answer.
# fails-when: ready tells the integrate row to set the step back, or the tree cell outlives the tree's removal.
awk '/^\| T3 \|/ { sub(/\| 4 \| build \|/, "| 8 | integrate |") } { print }' "$PB" > "$PB.n" && mv "$PB.n" "$PB"
ll_verb "$RB" T3
expect_match "(in1) ready refuses the integrate row (exit 2) by its route: a record row, landed by the tick with no tree" \
  "2 *REFUSED reason=integrate-row row=T3 kind=integrate *" "$LL_RC $LL_OUT"
expect_absent "(in2) …never told to set the step back" "set the step back" "$LL_OUT"
in_cell() { ( bionic_need units.sh units_rows && units_rows "$PB" ) | awk -F'\t' '$1 == "T3" { print $3 "|" $11 }'; }
expect_eq "(in3) the fill reads T3's tree while it stands" "integrate|.worktrees/T3" "$(in_cell)"
( cd "$RB" && bash "$SPAWN" remove "$RB/.worktrees/T3" >/dev/null 2>&1 )
expect_eq "(in4) …and none once it is removed, so the tick lands the row's record" "integrate|" "$(in_cell)"

section "§ONE-REASON: a tree whose plan names no working branch is refused with the run library's reason; both request keys have one maker"
# fails-when: the landing spells its own no-working-branch reason, so its words and the run verb's can part: a tree with
# its own record (the plan read from the record) or with none (the plan read through the binding) refused in words
# other than lib/run.sh `run_no_branch_why` prints, or in other bytes than the refusal has always carried; or either
# request key not `<prefix>:` and the branch with every character outside [A-Za-z0-9._-] written `:`.
NB="$(ll_world)"; NBP="$(ll_plan "$NB")"
awk '!/^working-branch: /' "$NBP" > "$NBP.n" && mv "$NBP.n" "$NBP"
printf 'tree/v1|path=%s|plan=%s|row=T1|worker=wx-T1|spawned-by=%s|at=2026-10-04T00:06:00Z\n' "$NB/.worktrees/T1" "$NBP" "$WORLD_SID" \
  > "$(git -C "$NB/.worktrees/T1" rev-parse --absolute-git-dir)/bionic-tree"
nb_run() { ( bionic_need run.sh plan_working_branch || exit 9; line_tree_run "$NB/.worktrees/$1" "$NB" "$WORLD_SID"
  printf '%s|%s|%s' "$?" "$LINE_RUN_WHY" "$(run_no_branch_why "$NBP")" ) 2>&1; }
expect_eq "(nb0) precondition: the plan names no working branch and T1's tree has its own record naming the plan" "0|$NBP" \
  "$(/usr/bin/grep -c '^working-branch: ' "$NBP")|$(line_field "$(worktree_tree_record "$NB/.worktrees/T1")" plan)"
expect_eq "(nb1) a tree with its own record is refused in the run library's words, the bytes the refusal has carried" \
  "1|no-working-branch plan=$NBP|no-working-branch plan=$NBP" "$(nb_run T1)"
expect_eq "(nb2) …and a tree with none, through the binding, in the same words" \
  "1|no-working-branch plan=$NBP|no-working-branch plan=$NBP" "$(nb_run T2)"
expect_eq "(nb3) the publish ask and the closed-unmerged ask are made by one maker, the branch escaped alike" \
  "pr:wave:x-1.a_b:c|pr-closed:wave:x-1.a_b:c|pr-closed:wave:x-1.a_b:c" \
  "$(line_ask_key pr 'wave/x-1.a_b c')|$(line_ask_key pr-closed 'wave/x-1.a_b c')|$(line_merge_ask_key 'wave/x-1.a_b c')"

section "§GROWTH: each landing names the rows planned and added against the forecast, and each added row's cause (AC-20.2)"
# fails-when: the landing drops the growth line or its added: line, a row the approved text holds reads added, a row it
# lacks reads planned, or with no approved text a bare birth (the start verb's of a planned row) reads added.
. "$(dirname "$0")/lib/plan-fixture.sh"
GR_RUN() { bash -c '. "$1/line.sh" >/dev/null 2>&1 || exit 9; _line_growth "$2"' _ "$REPO/payload/scripts/lib" "$1"; }
gr_plan() {  # <label> <keep the approved text: 1|0> <T5's born reason or empty> -> a plan of T1-T4 approved, T5 and T6 added after
  local r="$WORLD_ROOT/growth-$1" p row='| T%s | 4 | build | REQ-1: row %s. A sentence. | implementor | — | — | 30 | REQ-1 | %s.sh | — | — | pending |' log
  mkdir -p "$r" && git -C "$r" init -q && git -C "$r" -c user.name=w -c user.email=w@x commit -q --allow-empty -m init
  p="$(plan_fixture "$r/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave \
    "$(printf "$row" 1 1 a)" "$(printf "$row" 2 2 b)" "$(printf "$row" 3 3 c)" "$(printf "$row" 4 4 d)")"
  awk '{ print } /^rigor: / { print "fix-cap: 5" }' "$p" > "$p.n" && mv "$p.n" "$p"
  [ "$2" = 0 ] || bash -c '. "$1/owed.sh" && owed_approved_keep "$2"' _ "$REPO/payload/scripts/lib" "$p"
  awk -v a="$(printf "$row" 5 5 e)" -v b="$(printf "$row" 6 6 f)" '{ print } /^\| T4 / { print a; print b }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf '\n## T5 — row 5\n\ncause: x\n' >> "$p"
  log="$(plan_fixture_log "$p")"
  printf 'run/v1|ev=born|row=T5%s|at=2026-10-05T00:00:00Z\n' "${3:+|reason=$3}" >> "$log"
  printf 'run/v1|ev=born|row=T6|reason=regression y.test.sh|at=2026-10-05T00:01:00Z\nrun/v1|ev=born|row=T2|at=2026-10-05T00:02:00Z\n' >> "$log"
  seal_fixture "$p" "$log"
  printf '%s' "$p"
}
GR_P="$(gr_plan kept 1 own)"
expect_eq "GROWTH-1 an approved text that holds T1-T4: T5 (own, cause: x) and T6 (regression) are added, each with its cause, against the forecast and the cap" \
  "rows: 4 planned · 2 added of 3 forecast · 1 of cap 5 counted (0 exempt)
added: T5 · x ; T6 · regression y.test.sh" "$(GR_RUN "$GR_P")"
GR_P="$(gr_plan bare-kept 1 '')"
expect_eq "GROWTH-2 the approved text decides, not the born event: T5 born bare by the start verb, lacking from that text, is added" \
  "rows: 4 planned · 2 added of 3 forecast · 0 of cap 5 counted (0 exempt)
added: T5 · x ; T6 · regression y.test.sh" "$(GR_RUN "$GR_P")"
GR_P="$(gr_plan bare-none 0 '')"
expect_eq "GROWTH-3 with no approved text a bare birth is the start verb's of a planned row; a reason= marks the added one" \
  "rows: 5 planned · 1 added of 3 forecast · 0 of cap 5 counted (0 exempt)
added: T6 · regression y.test.sh" "$(GR_RUN "$GR_P")"
GR_W="$(ll_rworld)"
ll_verb "$GR_W" T1
expect_eq "GROWTH-4 the landing report carries the growth line, next after LANDED and its debt line" "0|LANDED T1|rows: 1" \
  "$LL_RC|$(printf '%s\n' "$LL_OUT" | grep '^LANDED ' | cut -d' ' -f1-2)|$(printf '%s\n' "$LL_OUT" | awk '/^LANDED / { on = 1; next } on && /^debt: / { next } on { print substr($0, 1, 6); exit }')$(printf '%s\n' "$LL_OUT" | grep -c '^rows: [0-9]* planned · [0-9]* added')"

section "§WORLD: a world that lies inside a checkout ends the suite that sourced it"
# fails-when: the refusal returns to the sourcing suite, which goes on and commits the checkout's tracked change.
WL_CO="$WORLD_ROOT/leak-co"; mkdir -p "$WL_CO/tmp"
git -C "$WL_CO" init -q && printf 'a\n' > "$WL_CO/f" && git -C "$WL_CO" add f \
  && git -C "$WL_CO" -c user.name=w -c user.email=w@x commit -qm base && printf 'b\n' > "$WL_CO/f"
WL_HEAD="$(git -C "$WL_CO" rev-parse HEAD 2>/dev/null)"
WL_OUT="$(cd "$WL_CO" && TMPDIR="$WL_CO/tmp" bash -c '. "$1"; git -C "${WL_NONE:-}" -c user.name=w -c user.email=w@x commit -qam leaked; echo went-on' \
  _ "$REPO/tests/lib/world.sh" 2>&1)"; WL_RC=$?
expect_eq "WORLD-1 the suite ends at the refusal: its line, a failing exit, nothing after it run, the checkout's head unmoved" \
  "1|1|0|$WL_HEAD" "$(grep -c 'lies inside a git checkout' <<< "$WL_OUT")|$WL_RC|$(grep -c went-on <<< "$WL_OUT")|$(git -C "$WL_CO" rev-parse HEAD 2>/dev/null)"
expect_nonempty "WORLD-1a precondition: the scratch checkout has a head to compare" "$WL_HEAD"

finish
