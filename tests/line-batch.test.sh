#!/bin/bash
# tests/line-batch.test.sh — the line carries the landing; the writer's call only enters it.
#
#   §NO-CALLER  ready prints QUEUED and exits; the line's drainer, in its own process group, lands the row after.
#   §REVIVE     an open entry with no drainer alive has one started; a live drainer is left alone.
#   §ONE-RUN    three rows ready at once that share two suites are one batch, each suite run once on its top.
#   §ORDER      a green batch lands every row, in ready order, each at the top commit.
#   §DOOR       the landing runs a suite through the project's door, which runs under the runner's one admission.
#   §RETURNED   a return carries its log and wakes the watch through the tick; a landing is said and wakes nothing.
#
# FIXTURE FIDELITY: the model world of tests/landing-line.prelude.sh, the tree under test's spawn-worktree.sh.
# SYNTHESIZED: the suite's body and the go file it waits on.
# ANTI-VACUITY: each absence sits beside its positive in the same world.
#
# Usage: bash tests/line-batch.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
ll_carrier_env

lb_published() { [ -n "$(ll_ev "$1" published | grep -F "|row=$2|")" ]; }   # <root> <row>
lb_alive() { [ -n "$1" ] && kill -0 "$1" 2>/dev/null; }   # <pid>
lb_ready() {  # <root> <row> <suites> — the ready event `ready` appends for a row the drainer carries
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
for t in T1 T2 T3; do
  ll_launch "$OB" "$t" a.test.sh,b.test.sh; echo "$t" > "$OB/.worktrees/$t/$t.txt"
  git -C "$OB/.worktrees/$t" add "$t.txt" && git -C "$OB/.worktrees/$t" commit -qm "$t" && lb_ready "$OB" "$t" a.test.sh,b.test.sh
done
( cd "$OB" && line_drain_ensure "$(ll_plan "$OB")" "$(ll_log "$OB")" )
expect_true "(ob0-pre) the line lands the third row" wait_ticks 900 0.1 lb_published "$OB" T3
OB_K="$(ll_head "$OB")"
lb_kv() { ll_ev "$OB" "$1" | while IFS= read -r l; do printf '%s ' "$(ll_field "$l" "$2")" "$(ll_field "$l" "$3")"; done; }   # <ev> <key> <key>
expect_eq "(ob1) one batch line, naming the three rows in ready order on the top" "T1,T2,T3 $OB_K " "$(lb_kv batch rows commit)"
expect_eq "(ob2) one verdict for each suite, both on the top" "a.test.sh $OB_K b.test.sh $OB_K " "$(lb_kv verdict suite commit)"

section "§ORDER: a green batch lands every row, in ready order, each at the top commit (AC-9.2)"
# fails-when: one row of a green batch has no published line.
expect_eq "(or1) three published lines in ready order, each naming the top" "T1 $OB_K T2 $OB_K T3 $OB_K " "$(lb_kv published row commit)"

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
lb_tick() { ( cd "$1" && bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick ) > "$WORLD_ROOT/tick.out" 2>&1; cat "$WORLD_ROOT/tick.out"; }   # <root>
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

finish
