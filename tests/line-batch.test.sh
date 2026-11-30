#!/bin/bash
# tests/line-batch.test.sh — the line carries the landing; the writer's call only enters it.
#   §NO-CALLER  ready prints QUEUED and exits; the line's drainer, in its own process group, lands the row after.
#   §REVIVE     an open entry with no drainer alive has one started; a live drainer is left alone.
#   §ONE-RUN    three rows ready at once that share two suites are one batch, each suite run once on its top.
#   §ORDER      a green batch lands every row, in ready order, each at the top commit.
#   §PROOF-NAMES each landed row's published line, and each verdict, names the batch, the commit and its tree.
#   §BISECT     a red row of four is found over the prefixes and returned alone on a red seen twice; one red returns none.
#   §STANDING   a batch over a red the head holds lands, the red written once as standing.
#   §WHOLE-RED  a whole run's red is bisected from F over the landings since; red at F too is standing, naming no row.
#   §GREEN-ONE  an unadmitted run and a log with no end line are green to no reader; a hand landing asks the whole run.
#   §DOOR       the landing runs a suite through the project's door, which runs under the runner's one admission.
#   §RETURNED   a return carries its log and wakes the watch through the tick; a landing is said and wakes nothing.
#   §WAITING    a landing answered no for a whole run, or held at the publish by one, is named by the tick once.
#   §PUBLISH    the live-run check reads a 700-request gate store in one pass, with no sed fork per request.
#   §WORLD      the model world is built once a run, read-only, and each asker's copy reads as a fresh build does.
# The model world of tests/landing-line.prelude.sh; the suite's body and the go file it waits on are synthesized.
# Usage: bash tests/line-batch.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
ll_carrier_env

lb_published() { [ -n "$(ll_ev "$1" published | grep -F "|row=$2|")" ]; }
lb_alive() { [ -n "$1" ] && kill -0 "$1" 2>/dev/null; }
lb_ready() {
  line_ready_event "$(ll_plan "$1")" "row=$2" "name=wx-$2" "commit=$(git -C "$1/.worktrees/$2" rev-parse HEAD)" "branch=wt/$2" \
    "tree=$1/.worktrees/$2" "suites=$3" debt=- "sid=$WORLD_SID" >/dev/null
}

section "§NO-CALLER: ready queues the row and exits; the line's drainer lands it with no ready alive (AC-8.1)"
# fails-when: the drain runs inside the caller's process, so ready ends only once the row is published.
NC="$(ll_world)"; ll_launch "$NC" T1 a.test.sh
ll_commit_suite "$NC" T1 a "$(ll_block_body nc-T1 a green)"
NC_C="$(git -C "$NC/.worktrees/T1" rev-parse HEAD)"
NC_OUT="$( cd "$NC/.worktrees/T1" && bash "$SPAWN" ready 2>&1 )"; NC_RC=$?
expect_eq "(nc1) ready exits 0, its first line QUEUED naming the row and its commit" "0|QUEUED T1 ${NC_C}" \
  "$NC_RC|$(printf '%s\n' "$NC_OUT" | head -1 | sed 's/ — .*//')"
expect_false "(nc2) …and when it has ended the row is not published: its suite still waits on the go file" lb_published "$NC" T1
NC_D="$(ll_drainer "$NC")"
expect_true "(nc3) the line's drainer is alive with no ready call open" lb_alive "$NC_D"
expect_eq "(nc3) …and it leads its own process group, not the suite's" "yes|$NC_D" \
  "$([ -n "$NC_D" ] && echo yes)|$(ps -o pgid= -p "$NC_D" 2>/dev/null | tr -d ' ')"
expect_true "(nc3-pre) …its suite has started in the landing" ll_wait_lines "$LL_SIG/nc-T1.runs" 1
NC2_OUT="$( cd "$NC/.worktrees/T1" && bash "$SPAWN" ready 2>&1 )"
expect_eq "(nc4) a second ready of the open entry queues it again and starts no second drainer" "QUEUED|$NC_D" \
  "$(printf '%s\n' "$NC2_OUT" | head -1 | cut -d' ' -f1)|$(ll_drainer "$NC")"
touch "$LL_SIG/nc-T1.go"
expect_true "(nc5) once the go file stands, the row's published line appears with no ready process alive" \
  wait_ticks 600 0.1 lb_published "$NC" T1
expect_eq "(nc5) …the branch at the published commit" "$(ll_field "$(ll_ev "$NC" published | grep -F '|row=T1|')" commit)" "$(ll_head "$NC")"
expect_true "(nc6) the drainer exits once no entry is open" wait_ticks 300 0.1 eval '! lb_alive "$NC_D"'
expect_contains "(nc6) …its log carried the row and says it landed" "carried T1 rc=0" "$(cat "$(ll_drain_log "$NC")" 2>/dev/null)"

section "§REVIVE: an open entry with no drainer alive has one started; a live drainer is left alone"
# fails-when: an entry whose drainer died stays open with nothing carrying it.
RV="$(ll_world)"; ll_launch "$RV" T1 a.test.sh
lb_ready "$RV" T1 a.test.sh
expect_eq "(rv0-pre) the entry is open, present, and no drainer was ever started" "T1 yes|" \
  "$(line_state "$(ll_plan "$RV")" | cut -f1,4 | tr '\t' ' ')|$(ll_drainer "$RV")"
( cd "$RV" && line_drain_ensure "$(ll_plan "$RV")" "$(ll_log "$RV")" )
RV_D="$(ll_drainer "$RV")"
expect_nonempty "(rv1) the revive starts a drainer" "$RV_D"
expect_true "(rv1) …which lands the row" wait_ticks 600 0.1 lb_published "$RV" T1
expect_true "(rv1) …and exits with the line empty" wait_ticks 300 0.1 eval '! lb_alive "$RV_D"'
lb_ready "$RV" T1 a.test.sh
sleep 30 & RV_L=$!; printf '%s\n' "$RV_L" >> "$WORLD_ROOT/pids"
mkdir -p "$RV/.bionic/docs/record/wave-x/drain.lock"; printf '%s:%s\n' "$RV_L" "$(_slots_since "$RV_L")" > "$RV/.bionic/docs/record/wave-x/drain.lock/holder"
( cd "$RV" && line_drain_ensure "$(ll_plan "$RV")" "$(ll_log "$RV")" )
expect_eq "(rv2) with a live holder of the drain lock the same call starts nothing" "$RV_D" "$(ll_drainer "$RV")"

section "§ONE-RUN: three rows ready at once that share two suites are one batch, each suite run once on its top (AC-9.1)"
# fails-when: each row's suites are run on its own candidate.
OB="$(ll_world)"; git -C "$OB" worktree add -q -b wt/T3 "$OB/.worktrees/T3" wave/x && ln -s "$OB/.bionic" "$OB/.worktrees/T3/.bionic"
# a takes four seconds, so a share of its run reads at least 0.1 minutes.
printf '#!/bin/bash\nsleep 4\necho; echo "a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"\n' > "$OB/tests/a.test.sh" && git -C "$OB" commit -qam "a: four seconds"
for t in T1 T2 T3; do
  ll_launch "$OB" "$t" a.test.sh,b.test.sh; echo "$t" > "$OB/.worktrees/$t/$t.txt"
  git -C "$OB/.worktrees/$t" add "$t.txt" && git -C "$OB/.worktrees/$t" commit -qm "$t" && lb_ready "$OB" "$t" a.test.sh,b.test.sh
done
( cd "$OB" && line_drain_ensure "$(ll_plan "$OB")" "$(ll_log "$OB")" )
expect_true "(ob0-pre) the line lands the third row" wait_ticks 900 0.1 lb_published "$OB" T3
OB_K="$(ll_head "$OB")"
LB="$OB"; lb_kv() { local k; ll_ev "$LB" "$1" | while IFS= read -r l; do for k in "${@:2}"; do printf '%s ' "$(ll_field "$l" "$k")"; done; done; }
expect_eq "(ob1) one batch line, naming the three rows in ready order on the top" "T1,T2,T3 $OB_K " "$(lb_kv batch rows commit)"
expect_eq "(ob2) one verdict for each suite, both on the top" "a.test.sh $OB_K b.test.sh $OB_K " "$(lb_kv verdict suite commit)"
expect_eq "(ob3) AC-16.1 each row of the batch reads a share of its suites' time" "T1:some T2:some T3:some " \
  "$( ( cd "$OB" && CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO/payload" bash "$BIONIC_HOOKS_DIR/session-poker.sh" landing-report --rows "$(ll_plan "$OB")" 2>/dev/null ) \
     | awk '$2 == "queue" { s = "-"; for (i = 3; i <= NF; i++) if (index($i, "suites=") == 1) s = substr($i, 8); printf "%s:%s ", $1, (s + 0 > 0 ? "some" : s) }')"

section "§ORDER: a green batch lands every row, in ready order, each at the top commit (AC-9.2)"
# fails-when: one row of a green batch has no published line.
expect_eq "(or1) three published lines in ready order, each naming the top" "T1 $OB_K T2 $OB_K T3 $OB_K " "$(lb_kv published row commit)"

section "§PROOF-NAMES: each landed row's published line names the batch, the top and its tree, as each verdict does (AC-11.1)"
# fails-when: published names the row's own merge, or a verdict names no tree.
OB_T="$(git -C "$OB" rev-parse "$OB_K^{tree}")"; OB_B="$(ll_field "$(ll_ev "$OB" batch)" id)"
expect_nonempty "(pn0-pre) the batch line names its id" "$OB_B"
expect_eq "(pn1) each published line names the batch, the top and its tree" "$(printf "$OB_B $OB_K $OB_T %.0s" 1 2 3)" "$(lb_kv published batch commit tree)"
expect_eq "(pn2) …and the batch line and both verdicts name that tree" "$OB_T $OB_T $OB_T " \
  "$(lb_kv batch tree)$(lb_kv verdict tree)"

section "§BISECT: four rows, the third red: it alone is returned, found over two prefixes and seen twice (AC-10.1)"
# fails-when: the whole batch is returned, every prefix is run, or a red seen once returns a row.
lb_rows() {  # a tree per row, each with its own commit, landing on a.test.sh
  local t
  for t in "${@:2}"; do
    [ -d "$1/.worktrees/$t" ] || { git -C "$1" worktree add -q -b "wt/$t" "$1/.worktrees/$t" wave/x && ln -s "$1/.bionic" "$1/.worktrees/$t/.bionic"; }
    ll_launch "$1" "$t" a.test.sh; echo "$t" > "$1/.worktrees/$t/$t.txt"; git -C "$1/.worktrees/$t" add "$t.txt" && git -C "$1/.worktrees/$t" commit -qm "$t"
  done
}
lb_go() { local t; for t in "${@:2}"; do lb_ready "$1" "$t" a.test.sh; done; ( cd "$1" && line_drain_ensure "$(ll_plan "$1")" "$(ll_log "$1")" ); }
LB_RED="echo 'FAIL: a red'; echo; echo 'a.test.sh: 0/1 passed, 1 failed  sections=1 setup=0'; exit 1"
BI="$(ll_world)"; lb_rows "$BI" T1 T2 T3 T4; ll_commit_suite "$BI" T3 a "$LB_RED"; lb_go "$BI" T1 T2 T3 T4
LB="$BI"; expect_true "(bi0-pre) the line lands the fourth row" wait_ticks 1500 0.1 lb_published "$BI" T4
expect_eq "(bi1) the third row alone is returned; the others land in ready order" "T3 |T1 T2 T4 " "$(lb_kv returned row)|$(lb_kv published row)"
expect_contains "(bi2) …with the log of its red run" "FAIL: a red" "$(cat "$(ll_field "$(ll_ev "$BI" returned)" log)" 2>/dev/null)"
expect_eq "(bi3) the suite ran alone on two prefixes, the second row's and the third's" "$(ll_nth_cand "$BI" T2) $(ll_nth_cand "$BI" T3) " \
  "$(ll_ev "$BI" verdict | grep -F '|probe=a.test.sh|' | while IFS= read -r l; do ll_field "$l" commit; done | awk '!s[$0]++ { printf "%s ", $0 }')"
expect_eq "(bi4) …the third row's red seen in two runs" "red red" "$(ll_results "$BI" T3 "$(ll_nth_cand "$BI" T3)")"
LB="$(ll_world)"; lb_rows "$LB" T1
ll_commit_suite "$LB" T1 a "[ -e \"\$LL_SIG/once\" ] || { touch \"\$LL_SIG/once\"; $LB_RED; }; echo; echo 'a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0'"
lb_go "$LB" T1; expect_true "(bi5-pre) the row lands" wait_ticks 900 0.1 lb_published "$LB" T1
expect_eq "(bi5) a red seen once returns nobody: red, then green, and no return" "red green|" "$(ll_results "$LB" T1 "$(ll_last_cand "$LB" T1)")|$(lb_kv returned row)"

section "§STANDING: a batch over a red the head holds lands, the red written once as standing (AC-10.2)"
# fails-when: a standing red is bisected and a row returned.
LB="$(ll_world)"; lb_rows "$LB" T1 T2; ( cd "$LB" && world_suite a red >/dev/null ) && git -C "$LB" commit -qam "a red"; lb_go "$LB" T1 T2
expect_true "(sd0-pre) the line lands the second row" wait_ticks 900 0.1 lb_published "$LB" T2
expect_eq "(sd1) both land, none is returned, one standing line" "T1 T2 ||1" "$(lb_kv published row)|$(lb_kv returned row)|$(ll_ev "$LB" standing | wc -l | tr -d ' ')"

section "§WHOLE-RED: a whole run's red runs alone at F, then over the landings since; a red at F too is standing (AC-19.1, AC-19.3)"
# fails-when: the range starts at the newest landing, so T3 is named; or the run at F is skipped, so a red there is charged to T1.
WR="$(ll_world)"; WR_P="$(ll_plan "$WR")"
printf '#!/bin/bash\n[ -e "$LL_SIG/wr-f" ] && { %s; }\necho; echo "a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"\n' "$LB_RED" > "$WR/tests/a.test.sh"
git -C "$WR" commit -qam F; WR_F="$(ll_head "$WR")"
( _line_load_proof && proof_event "$WR_P" kind=regression "head=$WR_F" evidence=record/wave-x/f.log >/dev/null )
for t in T1 T2 T3; do [ "$t" != T2 ] || printf '#!/bin/bash\n%s\n' "$LB_RED" > "$WR/tests/a.test.sh"
  echo "$t" > "$WR/$t.txt"; git -C "$WR" add -A && git -C "$WR" commit -qm "$t"; line_event "$WR_P" published "row=$t" "commit=$(ll_head "$WR")" >/dev/null; done
WR_H="$(ll_head "$WR")"; WR_L2="$(git -C "$WR" rev-parse "$WR_H~1")"; LB="$WR"
WR_OUT="$( cd "$WR" && line_whole_red "$WR_P" a.test.sh "$WR_H" )"
expect_eq "(wr1) it names T2 at its landing, and the record's verdict of the whole run's red says so" "a.test.sh red at T2 $WR_L2|T2 $WR_L2 " \
  "$WR_OUT|$(ll_ev "$WR" verdict | grep -F "|whole=$WR_H|" | while IFS= read -r l; do printf '%s %s ' "$(ll_field "$l" row)" "$(ll_field "$l" commit)"; done)"
expect_eq "(wr2) only the red suite ran: at F, then at T1's landing and T2's" "a.test.sh $WR_F $(git -C "$WR" rev-parse "$WR_H~2") $WR_L2 " \
  "$(lb_kv verdict suite | tr ' ' '\n' | sort -u | tr '\n' ' ' | sed 's/^ //')$(lb_kv verdict commit | tr ' ' '\n' | awk 'NF && !s[$0]++' | tr '\n' ' ')"
touch "$LL_SIG/wr-f"; WR_OUT="$( cd "$WR" && line_whole_red "$WR_P" a.test.sh "$WR_H" )"
expect_eq "(wr3) red at F too: standing, its event at the head naming no row, and no second culprit" "standing a.test.sh|$WR_H |0|1" \
  "$WR_OUT|$(lb_kv standing head)|$(ll_ev "$WR" standing | grep -c '|row=')|$(ll_ev "$WR" verdict | grep -cF '|whole=')"

section "§GREEN-ONE: an unadmitted run and a log with no end line are green to none of the three readers (AC-11.2)"
# fails-when: an exit of 0, or a green no admission stands behind, is read as green.
GO="$(ll_world)"; GO_P="$(ll_plan "$GO")"; printf 'PASS: x\n' > "$WORLD_ROOT/go.log"
expect_eq "(go0-pre) an exit of 0 whose log has no end line is judged none" "none" "$(_line_verdict 0 "$WORLD_ROOT/go.log")"
for k in "green 1000" "green -" "none 1000"; do git -C "$GO" commit -q --allow-empty -m "$k"
  ( set -- $k; _line_load_proof && proof_event "$GO_P" kind=check "head=$(ll_head "$GO")" evidence=c.log >/dev/null && for s in a.test.sh $(_proof_release_readers); do
    line_event "$GO_P" verdict row=T1 "commit=$(ll_head "$GO")" "suite=$s" "result=$1" log=- "admitted=$2" width=1 >/dev/null; done ); done
go_read() {
  printf '%s|%s|%s' "$(_line_proved "$(ll_log "$GO")" a.test.sh "$1")" \
    "$(_line_load_proof && _proof_records "$GO" "$(ll_log "$GO")" | awk -F'\t' -v c="$1" '$3 == c && $4 == "a.test.sh" { print $5 }')" \
    "$(_line_load_proof && _proof_release_made "$GO_P" "$GO" | grep -x "$1")"
}
GO1="$(git -C "$GO" rev-parse HEAD~2)"
expect_eq "(go1) an admitted green with its end line is green to all three" "$GO1|green|$GO1" "$(go_read "$GO1")"
expect_eq "(go2) …a green no admission stands behind, and a log with no end line, to none" "||||" \
  "$(go_read "$(git -C "$GO" rev-parse HEAD~1)")$(go_read "$(ll_head "$GO")")"
# A hand landing's greens are a person's word, no admitted run: the floor past it asks the whole run.
HL="$(ll_world)"; HL_P="$(ll_plan "$HL")"; ll_launch "$HL" T1 a.test.sh; printf 'a.test.sh: 1/1 passed\n' > "$WORLD_ROOT/hl.log"
hl_whole() { ( _line_load_proof && proof_event "$HL_P" kind=regression "head=$(ll_head "$HL")" evidence=w.log >/dev/null ); }
hl_judge() { ( _line_load_proof && _proof_floor_judge "$HL_P" "$HL" "$(ll_head "$HL")" | cut -f1 ); }
hl_whole; ( cd "$HL" && bash "$SPAWN" land "$HL/.worktrees/T1" --by-hand --reason pair --suites a.test.sh \
  --green-at "$(git -C "$HL/.worktrees/T1" rev-parse HEAD)" --log "$WORLD_ROOT/hl.log" >/dev/null 2>&1 ); HL_RC=$?
expect_eq "(hl1) a hand landing naming its suites lands, and its greens do not cover the floor" "0|hand|uncovered" \
  "$HL_RC|$(ll_field "$(ll_ev "$HL" published)" kind)|$(hl_judge)"
hl_whole; expect_eq "(hl2) …a whole run at the new head does" "covered" "$(hl_judge)"

section "§DOOR: the landing runs a suite through the project's door, under the runner's one admission (AC-9.3)"
# fails-when: the suite is started as `bash tests/<suite>`, or the door asks the gate again.
DR="$(ll_world)"; ll_launch "$DR" T1 a.test.sh; DT="$DR/.worktrees/T1"
for f in tests/run.sh tests/lib payload; do ln -s "$REPO/$f" "$DT/$f"; done
for s in a b; do printf '#!/bin/bash\n. "$(dirname "$0")/lib/assert.sh"\nexpect_eq "%s runs" 1 1\nfinish\n' "$s" > "$DT/tests/$s.test.sh"; done
git -C "$DT" add -A && git -C "$DT" commit -qm "T1: the door"
lb_asks() { cat "$BIONIC_GATE_DIR"/requests/* "$CLAUDE_CONFIG_DIR"/bionic/gate/requests/* 2>/dev/null | grep -c '^key=a.test.sh$'; }
DR_N="$(lb_asks)"; ( cd "$DT" && bash "$SPAWN" ready >/dev/null 2>&1 )
expect_true "(dr0-pre) the row lands" wait_ticks 900 0.1 lb_published "$DR" T1
expect_contains "(dr1) the suite's log is the door's: its tally" "Gating: 1 passed, 0 failed" \
  "$(cat "$(ll_field "$(ll_ev "$DR" verdict)" log)" 2>/dev/null)"
expect_eq "(dr2) the gate holds one more request for the suite, the runner's, in either store" "$((DR_N + 1))" "$(lb_asks)"
section "§RETURNED: a return carries its log, the tick says it once and the watch wakes for it; a landing is said and wakes nothing (AC-8.2)"
# fails-when: the tick prints nothing for a return.
lb_tick() { ( cd "$1" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick ) > "$WORLD_ROOT/tick.out" 2>&1; cat "$WORLD_ROOT/tick.out"; }
lb_wake() { ( . "$REPO/payload/scripts/lib/patrol.sh" && watch_wake_line "$WORLD_ROOT/tick.out" ); }
RT="$(ll_world)"; ll_launch "$RT" T1 a.test.sh
ll_commit_suite "$RT" T1 a "$(ll_block_body rt-T1 a red)"; touch "$LL_SIG/rt-T1.go"
( cd "$RT/.worktrees/T1" && bash "$SPAWN" ready >/dev/null 2>&1 )
expect_true "(rt0-pre) the drainer returns the red row" wait_ticks 600 0.1 eval '[ -n "$(ll_ev "$RT" returned)" ]'
RT_L="$(ll_field "$(ll_ev "$RT" returned)" log)"
expect_contains "(rt1) the returned line holds the log of the red suite's run" "a.test.sh: 0/1 passed, 1 failed" "$(cat "$RT_L" 2>/dev/null)"
expect_contains "(rt2) the tick prints RETURNED with the row, the reason and the log" "poker: RETURNED T1 red $RT_L" "$(lb_tick "$RT")"
expect_eq "(rt3) the watch wakes with that kind, its act the writer's message" \
  "bionic watch: RETURNED T1 - SendMessage its writer the reason and the log" "$(lb_wake | sed 's/; it fixes.*//')"
expect_absent "(rt4) the next tick does not say the same return again" "RETURNED T1" "$(lb_tick "$RT")"
ll_commit_suite "$RT" T1 a "$(ll_block_body rt-T1 a green)"
( cd "$RT/.worktrees/T1" && bash "$SPAWN" ready >/dev/null 2>&1 )
expect_true "(rt5-pre) the row, ready again and green, lands" wait_ticks 600 0.1 lb_published "$RT" T1
expect_contains "(rt5) the tick prints LANDED with the row and its commit" "poker: LANDED T1 $(ll_head "$RT")" "$(lb_tick "$RT")"
expect_absent "(rt6) …and the watch wakes for no landing" "LANDED" "$(lb_wake)"

section "§WAITING: a landing waiting on a whole run, or held at the publish by one, is named by the tick once (AC-17.1)"
# fails-when: the drain writes no waiting line when it is answered 0 for a whole run, or the publish writes none at rc 4.
lb_whole() {  # <root> <request id> -> a whole run admitted in the checkout that holds the branch, its holder live
  mkdir -p "$BIONIC_GATE_DIR/requests"
  printf 'key=tests/run.sh\nkind=whole\nwho=%s:main\ntree=%s\nasked=1\nholder=%s\nadmitted=2\npromise=1:1:1\n' \
    "$WORLD_SID" "$1" "$(ll_carrier)" > "$BIONIC_GATE_DIR/requests/$2"
}
lb_end() { kill "$(sed -n 's/^holder=//p' "$BIONIC_GATE_DIR/requests/$1" | cut -d: -f1)" 2>/dev/null; }   # <request id> -> its holder gone
lb_waiting() { ll_ev "$1" drain | grep -F '|state=waiting|' | tail -1; }
lb_runs() { [ -s "$LL_SIG/$1.runs" ]; }
WW="$(ll_world)"; ll_launch "$WW" T1 a.test.sh
ll_commit_suite "$WW" T1 a "$(ll_block_body ww-T1 a green)"
lb_whole "$WW" 51
( cd "$WW/.worktrees/T1" && bash "$SPAWN" ready >/dev/null 2>&1 )
expect_true "(wt0-pre) the drain, answered 0 for the whole run, writes its waiting line" wait_ticks 600 0.1 eval '[ -n "$(lb_waiting "$WW")" ]'
expect_eq "(wt1) …naming the row, the whole run and its request" "T1 whole 51" \
  "$(ll_field "$(lb_waiting "$WW")" row) $(ll_field "$(lb_waiting "$WW")" on) $(ll_field "$(lb_waiting "$WW")" req)"
expect_contains "(wt2) the tick prints WAITING with the row and the request" "poker: WAITING T1 — on the whole run, request 51" "$(lb_tick "$WW")"
expect_absent "(wt3) the next tick over the same facts does not say it again" "WAITING T1" "$(lb_tick "$WW")"
expect_false "(wt4-pre) no suite started while the whole run held the machine" lb_runs ww-T1
lb_end 51
touch "$LL_SIG/ww-T1.go"
expect_true "(wt4) the whole run ended, the row's suite runs and it lands" wait_ticks 900 0.1 lb_published "$WW" T1
RW="$(ll_world)"; ll_launch "$RW" T1 a.test.sh
ll_commit_suite "$RW" T1 a "$(ll_block_body rw-T1 a green)"
( cd "$RW/.worktrees/T1" && bash "$SPAWN" ready >/dev/null 2>&1 )
expect_true "(wt5-pre) the row's suite is running" wait_ticks 600 0.1 lb_runs rw-T1
lb_whole "$RW" 52; touch "$LL_SIG/rw-T1.go"
expect_true "(wt5-pre2) the green row, held at the publish, writes its waiting line" wait_ticks 900 0.1 eval '[ -n "$(lb_waiting "$RW")" ]'
expect_eq "(wt5) …naming the row, the publish and the request that holds it" "T1 held 52" \
  "$(ll_field "$(lb_waiting "$RW")" row) $(ll_field "$(lb_waiting "$RW")" on) $(ll_field "$(lb_waiting "$RW")" req)"
expect_contains "(wt6) the tick prints WAITING on the publish, held by that request" "poker: WAITING T1 — on the publish, held by request 52" "$(lb_tick "$RW")"
expect_absent "(wt7) the next tick says it no more" "WAITING T1" "$(lb_tick "$RW")"
lb_end 52
expect_true "(wt8) the request ended, the green row publishes" wait_ticks 900 0.1 lb_published "$RW" T1

section "§PUBLISH: the live-run check reads a 700-request gate store in one pass and still finds the one run in the checkout (AC-16.2)"
# fails-when: _line_live_run reads each request with its own sed, or reads a request that is ended, dead-held or of another tree as live.
PB="$(ll_world)"; PB_CO="$PB/.worktrees/T1"; mkdir -p "$PB_CO" "$PB/other"; PB_CO="$(cd "$PB_CO" && pwd -P)"; PB_OT="$(cd "$PB/other" && pwd -P)"
PB_G="$BIONIC_GATE_DIR/requests"; mkdir -p "$PB_G"
pb_req() {  # <id> <tree> <holder> <admitted> <ended> -> one request file
  printf 'key=k%s.test.sh\nkind=work\nwho=s:a\ntree=%s\nasked=1\nholder=%s\nadmitted=%s\nended=%s\nrc=0\n' "$1" "$2" "$3" "$4" "$5" > "$PB_G/$1"
}
for PB_I in $(seq 100 799); do pb_req "$PB_I" "$PB_CO" - 2 3; done
PB_SHIM="$WORLD_ROOT/pb-shim"; mkdir -p "$PB_SHIM"; PB_N="$WORLD_ROOT/pb-sed.count"; : > "$PB_N"
printf '#!/bin/bash\necho x >> "%s"\nexec /usr/bin/sed "$@"\n' "$PB_N" > "$PB_SHIM/sed"; chmod +x "$PB_SHIM/sed"
pb_live() { ( PATH="$PB_SHIM:$PATH"; _line_live_run "$PB" "$PB_CO" ); }
PB_HOLD="$(ll_carrier)"; PB_DEAD="$(ll_dead)"
pb_req 900 "$PB_OT" "$PB_HOLD" 2 ""; pb_req 901 "$PB_CO" "$PB_DEAD" 2 ""
PB_NONE="$(pb_live)"; PB_NONE_RC=$?
expect_eq "(pu1) 700 ended requests, one live in another tree and one dead-held here: nothing holds the checkout" "1|" "$PB_NONE_RC|$PB_NONE"
pb_req 902 "$PB_CO" "$PB_HOLD" 2 ""
PB_LIVE="$(pb_live)"; PB_LIVE_RC=$?
expect_eq "(pu2) …and one admitted, unended request here with a live holder is named" "0|request 902 key=k902.test.sh tree=$PB_CO" "$PB_LIVE_RC|$PB_LIVE"
expect_true "(pu3) …with fewer than 50 sed starts over both reads" test "$(wc -l < "$PB_N" | tr -d ' ')" -lt 50

section "§WORLD: the model world is built once a run, read-only, and each asker's copy reads as a fresh build does"
# fails-when: ll_build_relocate leaves out the seal or the session binding, so the copy's log has no copy and its session binds nothing; ll_world builds again for each asker; the store's world is left writable.
wl_read() {  # <root> -> what the tool reads of the world, <root> folded to <R>
  bash -c '. "$1/run.sh" && . "$1/seal.sh" && . "$1/log.sh" || exit 9
    r="$2"; l="$r/.bionic/docs/record/wave-x/run.log"
    echo "bound=$(session_plan "$r" "$3")"; echo "binding=$(seal_binding_get "$r" "$3")"
    _log_copy_place "$l"; if cmp -s "$_LC_COPY" "$l"; then echo sealed; else echo unsealed; fi
    git -C "$r/.worktrees/T1" rev-parse --show-toplevel; git -C "$r" worktree list | awk "{ print \$1, \$3 }"' \
    _ "$REPO/payload/scripts/lib" "$1" "$WORLD_SID" 2>&1 | sed "s|$1|<R>|g"
}
WL_S="$WORLD_ROOT/wl-store"; mkdir -p "$WL_S"; printf '%s\n' "$(cd "$BIONIC_SCRIPTS_DIR" && pwd -P)" > "$WL_S/tree"
WL_A="$(BIONIC_TEST_WORLDS="$WL_S" ll_world)"; WL_B="$(BIONIC_TEST_WORLDS="$WL_S" ll_world)"
WL_F="$(unset BIONIC_TEST_WORLDS; ll_world)"
expect_eq "(wl1) two askers of one store: one ready, one repository built, two roots" "1|1|yes" \
  "$(ls "$WL_S"/lw.*/ready 2>/dev/null | wc -l | tr -d ' ')|$(ls -d "$WL_S"/lw.*/world/repo.* 2>/dev/null | wc -l | tr -d ' ')|$([ -n "$WL_A" ] && [ "$WL_A" != "$WL_B" ] && echo yes)"
expect_eq "(wl2) the store's world is read-only and a copy is writable" "no|yes" \
  "$( (: > "$(echo "$WL_S"/lw.*/world/repo.*)/x") 2>/dev/null && echo yes || echo no)|$( (: > "$WL_A/x") 2>/dev/null && echo yes || echo no)"
WL_FRESH="$(wl_read "$WL_F")"
expect_contains "(wl3) a fresh build reads its plan bound, its log sealed, its row tree on its own root" "sealed" "$WL_FRESH"
expect_contains "(wl3b) …the session bound to the plan under its own root" "bound=<R>/.bionic/docs/plans/epic-x/wave-x.plan.md" "$WL_FRESH"
expect_eq "(wl4) a copy reads the same through the same readers, its own root for the build's" "$WL_FRESH" "$(wl_read "$WL_A")"

finish
