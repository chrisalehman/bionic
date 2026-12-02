#!/bin/bash
# tests/landing-line-2.test.sh — the landing line, part 2 of 3; part 1 is tests/landing-line-1.test.sh.
# Usage: bash tests/landing-line-2.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"

section "§EVENTS: each event is one line, appended by one write, to the landing record"
# The record is the run's log under the bound plan's record directory; a landing line separates its
# fields with `|`, so a value holding `|` or a line break is refused unwritten.
RE="$(ll_world)"
expect_nonempty "(fixture) the world repository was made" "$RE"
PE="$(ll_plan "$RE")"
expect_eq "(e1) line_record names the bound plan's landing record, the run's log" "$(ll_log "$RE")" "$(line_record "$PE")"
CE="$(ll_carrier)"
ll_ready "$RE" T1 "$CE" >/dev/null; RCE=$?
expect_eq "(e2) a ready event is appended (rc 0)" "0" "$RCE"
LE1="$(ll_ev "$RE" ready | log_untag)"
expect_regex "(e2) …as one line in the interface's shape, at= ISO-UTC last" \
  "^run/v1\\|ev=ready\\|row=T1\\|name=wx-T1\\|commit=[0-9a-f]{40}\\|branch=wt/T1\\|tree=${RE}/.worktrees/T1\\|suites=a.test.sh\\|debt=-\\|carrier=${CE}\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" "$LE1"
line_event "$PE" verdict row=T1 "commit=$(ll_head "$RE")" "suite=a|b" result=green log=- >/dev/null 2>&1; RCB=$?
expect_ne "(e4) a value holding | is refused" "0" "$RCB"
expect_eq "(e5) line_head prints the working branch's head" "$(ll_head "$RE")" "$(line_head "$PE")"
ll_alone() {
  bash -c '. "$1" >/dev/null 2>&1; declare -F | awk "{ print \$3 }"' _ "$REPO/payload/scripts/lib/$1" \
    | /usr/bin/grep -xE "$2" | LC_ALL=C sort | paste -sd' ' -
}
expect_eq "(e6) line.sh alone: bionic_need and line_head, and of its loaders only _line_load_proof, the poker's" \
  "_line_load_proof bionic_need line_head" \
  "$(ll_alone line.sh 'bionic_need|line_head|_line_self_dir|_line_load_[a-z_]+|_line_log_load')"
expect_eq "(e7) worktree.sh alone: bionic_need and worktree_root, and no private loader" "bionic_need worktree_root" \
  "$(ll_alone worktree.sh 'bionic_need|worktree_root|_wt_self_dir|_wt_[a-z]+_load|_wt_liveness')"
expect_eq "(e8) gate.sh alone: bionic_need and gate_ask, and no private loader" "bionic_need gate_ask" \
  "$(ll_alone gate.sh 'bionic_need|gate_ask|_gate_self_dir|_gate_load_line')"

section "§FOLD: line_state prints each open entry in record order, and the base rule"
# `<row> <name> <commit> <present> <base> <candidate> <outcome> <suites>`, tab-separated; an entry's
# base is the candidate of the nearest earlier entry that is present and not returned or stalled,
# else the accepted head; an absent entry is skipped and holds nothing.
RF="$(ll_world)"; PF="$(ll_plan "$RF")"; HF="$(ll_head "$RF")"
CF1="$(ll_carrier)"; CF2="$(ll_carrier)"
ll_ready "$RF" T1 "$CF1" >/dev/null; ll_ready "$RF" T2 "$CF2" >/dev/null
T1C="$(git -C "$RF/.worktrees/T1" rev-parse HEAD)"; T2C="$(git -C "$RF/.worktrees/T2" rev-parse HEAD)"
expect_eq "(f1) two entries waiting; T2's base is unknown while T1 has no candidate" \
  "$(printf 'T1\twx-T1\t%s\tyes\t%s\t-\twaiting\ta.test.sh\nT2\twx-T2\t%s\tyes\t-\t-\twaiting\ta.test.sh' "$T1C" "$HF" "$T2C")" \
  "$(line_state "$PF")"
KF1="$(ll_cand "$RF" T1 "$HF")"
expect_nonempty "(f2-pre) T1's candidate was built" "$KF1"
expect_eq "(f2) T1 is proving on its candidate, and T2's base is that candidate" \
  "$(printf 'T1\twx-T1\t%s\tyes\t%s\t%s\tproving\ta.test.sh\nT2\twx-T2\t%s\tyes\t%s\t-\twaiting\ta.test.sh' "$T1C" "$HF" "$KF1" "$T2C" "$KF1")" \
  "$(line_state "$PF")"
ll_green "$RF" T1 "$KF1"
expect_eq "(f3) a green verdict on every suite makes T1 green" "green" "$(line_state "$PF" | awk -F'\t' '$1 == "T1" { print $7 }')"
line_event "$PF" verdict row=T1 "commit=$HF" suite=a.test.sh result=red log=- >/dev/null
expect_eq "(f3b) a verdict on another commit is not this candidate's" "green" "$(line_state "$PF" | awk -F'\t' '$1 == "T1" { print $7 }')"
RF2="$(ll_world)"; PF2="$(ll_plan "$RF2")"; HF2="$(ll_head "$RF2")"
ll_ready "$RF2" T1 "$(ll_dead)" >/dev/null; ll_ready "$RF2" T2 "$(ll_carrier)" >/dev/null
ll_cand "$RF2" T1 "$HF2" >/dev/null
expect_eq "(f4) an entry whose carrier is gone is printed absent" "no" "$(line_state "$PF2" | awk -F'\t' '$1 == "T1" { print $4 }')"
expect_eq "(f4) …and holds nothing: the next entry's base is the accepted head" "$HF2" \
  "$(line_state "$PF2" | awk -F'\t' '$1 == "T2" { print $5 }')"
line_event "$PF2" returned row=T1 why=red detail=- >/dev/null
expect_eq "(f5) a returned entry leaves the fold" "T2" "$(line_state "$PF2" | cut -f1 | tr '\n' ' ' | sed 's/ $//')"

section "§ONE-READER: every reader reads a landing line's fields by name, through lib/line.sh line_kv"
# Every line here carries a field ahead of its own, as a writer that adds one writes it.
# fails-when: a reader reads a field by its place, or a grep of hooks/ and payload/scripts/ finds a second parser beside the planted one.
OD="$WORLD_ROOT/one-reader"; ORC="$OD/run.log"; OC=0123456789abcdef0123456789abcdef01234567; mkdir -p "$OD/t/payload"
printf 'line/v1|ev=%s|x=-|row=T1|commit=%s|%s|at=2026-10-20T00:00:00Z\n' ready "$OC" debt=a.test.sh verdict "$OC" 'suite=a.test.sh|result=red|log=/r.log' \
  verdict "$OC" 'suite=b.test.sh|result=none|log=/n.log' verdict "$OC" 'suite=c.test.sh|result=green|log=/g.log' > "$ORC"
cp -R "$BIONIC_HOOKS_DIR" "$OD/t/hooks"; cp -R "$REPO/payload/scripts" "$OD/t/payload/scripts"
printf '%s\n' '  function fv(k,   i) { return "" }' '  $2 == "ev=verdict" { print fv("row") }' > "$OD/t/hooks/planted.sh"
expect_eq "(o2) outside the reader's files, its field reader's among them, the grep finds the planted parser and nothing else" "hooks/planted.sh:2" \
  "$( (cd "$OD/t" && /usr/bin/grep -rnE 'function [a-z_]+\(k, *i\)|"ev=|-v [a-z]+="(row|commit|suite|head|log|cause)=|\$[0-9]+ *[!=]= *"line/v1"|substr\(\$2, *4\)|\|ev=\(|index\(\$0, *"line/v1\|"\)|substr\(\$0, *1, *8\) *== *"line/v1\|"' hooks payload) \
     | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' | cut -d: -f1 | uniq -c | awk -v r=" $(sed -n 's/^READER_FILES="\(.*\)"$/\1/p' payload/scripts/one-reader-check.sh) " '!index(r, " " $2 " ") { print $2 ":" $1 }' | LC_ALL=C sort | paste -sd' ' -)"

section "§TREES: landing trees are the tool's, detached, held by a live process, reused"
RT="$(ll_world)"
LT1="$(landing_tree_take "$RT")"
expect_eq "(t1) the first tree is <root>/.bionic/tmp/landing/1" "$RT/.bionic/tmp/landing/1" "$LT1"
expect_regex "(t1) …held by <pid>:<start>" "^[0-9]+:.+" "$(cat "$LT1.held" 2>/dev/null)"
expect_contains "(t1) …a detached checkout git lists" "detached" \
  "$(git -C "$RT" worktree list --porcelain | awk -v p="$LT1" '$0 == "worktree " p { f = 1; next } f && /^$/ { exit } f')"
LT2="$( cd "$RT" && bash -c '. "$1"; landing_tree_take "$2"' _ "$LINE" "$RT" )"
expect_eq "(t2) a second taker, while the first holds, gets the next tree" "$RT/.bionic/tmp/landing/2" "$LT2"
landing_tree_point "$LT1" "$(git -C "$RT" rev-parse main)"
expect_eq "(t3) landing_tree_point re-points it, detached" "$(git -C "$RT" rev-parse main) HEAD" \
  "$(git -C "$LT1" rev-parse HEAD) $(git -C "$LT1" rev-parse --abbrev-ref HEAD)"
landing_tree_free "$LT1"
expect_false "(t4) freed by removing the hold" test -e "$LT1.held"
expect_eq "(t4) …and taken again" "$LT1" "$(landing_tree_take "$RT")"
landing_tree_free "$LT1"
# Never a bare `.held`: with no tree 2 (the library absent) nothing is planted, in the cwd or anywhere.
[ -z "$LT2" ] || printf '%s\n' "$(ll_dead)" > "$LT2.held"
LT3="$(landing_tree_take "$RT")"; LT4="$(landing_tree_take "$RT")"
expect_eq "(t5) a hold whose holder is not alive is free (tree 2 taken after tree 1)" "$LT2" "$LT4"
landing_tree_free "$LT3"; landing_tree_free "$LT4"

section "§SAME: what is published is what was proved (AC-1.3)"
RS="$(ll_world)"; PS="$(ll_plan "$RS")"; HS="$(ll_head "$RS")"
ll_ready "$RS" T1 "$(ll_carrier)" >/dev/null
KS1="$(ll_cand "$RS" T1 "$HS")"; ll_green "$RS" T1 "$KS1"
ll_pub "$RS" T1
expect_eq "(s1) the publish exits 0" "0" "$LL_RC"
expect_eq "(s1) the working branch is the proved candidate, exactly" "$KS1" "$(ll_head "$RS")"
expect_eq "(s1) …and the checkout that holds it is there, clean" "$KS1:" \
  "$(git -C "$RS" rev-parse HEAD):$(git -C "$RS" status --porcelain)"
expect_regex "(s1) the published event names that candidate" \
  "^run/v1\\|ev=published\\|row=T1\\|commit=${KS1}\\|kind=queue\\|by=-\\|why=-\\|branch=wt/T1\\|head=[0-9a-f]{40}\\|at=" "$(ll_ev "$RS" published | log_untag)"
expect_eq "(s1) …and T1 leaves the fold" "" "$(line_state "$PS")"
ll_ready "$RS" T2 "$(ll_carrier)" >/dev/null
KS2="$(ll_cand "$RS" T2 "$KS1")"; ll_green "$RS" T2 "$KS2"
echo "# a hand edit" >> "$RS/tests/a.test.sh"
git -C "$RS" commit -qam "a hand commit to a mapped file, after the verdict"
HS2="$(ll_head "$RS")"
ll_pub "$RS" T2
expect_eq "(s2) a commit to the branch between verdict and publish: rc 3, rebuild" "3" "$LL_RC"
expect_contains "(s2) …saying so" "REBUILD T2" "$LL_OUT"
expect_eq "(s2) …nothing is published" "$HS2" "$(ll_head "$RS")"

section "§PAIR: two publishes never interleave (AC-3.8)"
ll_pair_world() {
  local r h k1 k2
  r="$(ll_world)" || return 1; h="$(ll_head "$r")"
  ll_ready "$r" T1 "$(ll_carrier)" >/dev/null; ll_ready "$r" T2 "$(ll_carrier)" >/dev/null
  k1="$(ll_cand "$r" T1 "$h")"; ll_green "$r" T1 "$k1"
  k2="$(ll_cand "$r" T2 "$k1")"; ll_green "$r" T2 "$k2"
  printf '%s' "$r"
}
RP="$(ll_pair_world)"; KP2="$(line_state "$(ll_plan "$RP")" | awk -F'\t' '$1 == "T2" { print $6 }')"
PAUSE="$WORLD_ROOT/pause-p1"; mkdir -p "$PAUSE"
export BIONIC_LINE_PAUSE_BEFORE_PUBLISH="$PAUSE"
ll_pub_bg "$RP" T1 "$WORLD_ROOT/p1-T1.out" >/dev/null
expect_true "(p1) T1 reaches the seam" ll_wait_file "$PAUSE/T1.at-publish"
ll_pub_bg "$RP" T2 "$WORLD_ROOT/p1-T2.out" >/dev/null
sleep 1
expect_false "(p1) T2 does not reach the seam while T1 holds the lock" test -e "$PAUSE/T2.at-publish"
touch "$PAUSE/T1.go" "$PAUSE/T2.go"
ll_wait_file "$WORLD_ROOT/p1-T1.out.rc" 300; ll_wait_file "$WORLD_ROOT/p1-T2.out.rc" 300
expect_eq "(p1) both exit 0" "0 0" "$(cat "$WORLD_ROOT/p1-T1.out.rc") $(cat "$WORLD_ROOT/p1-T2.out.rc")"
expect_eq "(p1) the branch is T2's candidate, which holds T1's" "$KP2" "$(ll_head "$RP")"
expect_eq "(p1) published in order: T1, then T2" "T1 T2" \
  "$(ll_ev "$RP" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//')"
unset BIONIC_LINE_PAUSE_BEFORE_PUBLISH

RP2="$(ll_pair_world)"; HP2="$(ll_head "$RP2")"
ll_pub "$RP2" T2
expect_eq "(p2) T2 asking first is told to rebuild (rc 3)" "3" "$LL_RC"
ll_pub "$RP2" T1; RCP21=$LL_RC
ll_pub "$RP2" T2
expect_eq "(p2) then T1 publishes, then T2" "0 0" "$RCP21 $LL_RC"
expect_eq "(p2) published in order: T1, then T2" "T1 T2" \
  "$(ll_ev "$RP2" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//')"

RP3="$(ll_world)"; HP3="$(ll_head "$RP3")"
ll_ready "$RP3" T1 "$(ll_carrier)" >/dev/null; ll_ready "$RP3" T2 "$(ll_carrier)" >/dev/null
KP3="$(ll_cand "$RP3" T2 "$HP3")"; ll_green "$RP3" T2 "$KP3"
ll_pub "$RP3" T2
expect_eq "(p3) an entry behind a present one does not publish, even on the accepted head (rc 3)" "3" "$LL_RC"
expect_eq "(p3) …and nothing is published" "$HP3" "$(ll_head "$RP3")"
LL_MUTANT='/_line_first_in_line/d'
export LL_MUTANT
ll_pub "$RP3" T2
expect_eq "(p3m) MUTANT first-in-line skipped: T2 publishes ahead of T1 (the row can fail)" "0:$KP3" "$LL_RC:$(ll_head "$RP3")"
unset LL_MUTANT

ll_p4() {
  local r="$1" pause="$2"
  export BIONIC_LINE_PAUSE_BEFORE_PUBLISH="$pause"
  ll_pub_bg "$r" T1 "$3-a.out" >/dev/null
  ll_wait_file "$pause/T1.at-publish"
  rm -f "$pause/T1.at-publish"
  ll_pub_bg "$r" T1 "$3-b.out" >/dev/null
  # The second publisher's mark at the seam: with the lock taken it never comes, and the wait is a second.
  LL_P4_SEAM=no; ! ll_wait_file "$pause/T1.at-publish" "${4:-10}" || LL_P4_SEAM=yes
  touch "$pause/T1.go"; ll_wait_file "$3-a.out.rc" 300; ll_wait_file "$3-b.out.rc" 300
  unset BIONIC_LINE_PAUSE_BEFORE_PUBLISH
}
RP4="$(ll_pair_world)"; mkdir -p "$WORLD_ROOT/pause-p4"
ll_p4 "$RP4" "$WORLD_ROOT/pause-p4" "$WORLD_ROOT/p4"
expect_eq "(p4) the second publisher of a row already published is told to rebuild" "0 3" \
  "$(cat "$WORLD_ROOT/p4-a.out.rc") $(cat "$WORLD_ROOT/p4-b.out.rc")"
RP5="$(ll_pair_world)"; mkdir -p "$WORLD_ROOT/pause-p5"
export LL_MUTANT='/_line_lock_take /d'
ll_p4 "$RP5" "$WORLD_ROOT/pause-p5" "$WORLD_ROOT/p5" 3000
unset LL_MUTANT
# Neither mutant publisher is released until both stand at the seam, so the second has passed every check before the
# first publishes, however slow the machine; their fast-forwards then race on the index lock and either may be refused.
expect_eq "(p5m) precondition: with the lock skipped, the second publisher reaches the seam while the first is held there" \
  "yes" "$LL_P4_SEAM"
expect_ne "(p5m) MUTANT lock skipped: the second publisher of the row is not told to rebuild (the row can fail)" "3" \
  "$(cat "$WORLD_ROOT/p5-b.out.rc" 2>/dev/null)"

RH="$(ll_world)"; HH="$(ll_head "$RH")"
ll_ready "$RH" T1 "$(ll_carrier)" >/dev/null
KH1="$(ll_cand "$RH" T1 "$HH")"; ll_green "$RH" T1 "$KH1"
PAUSEH="$WORLD_ROOT/pause-h"; mkdir -p "$PAUSEH"
export BIONIC_LINE_PAUSE_BEFORE_PUBLISH="$PAUSEH"
ll_pub_bg "$RH" T1 "$WORLD_ROOT/h-T1.out" >/dev/null
ll_wait_file "$PAUSEH/T1.at-publish"
( cd "$RH" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$SPAWN" land "$RH/.worktrees/T2" --by-hand --reason 'pair' \
    > "$WORLD_ROOT/h-T2.out" 2>&1; echo $? > "$WORLD_ROOT/h-T2.out.rc" ) &
sleep 2
expect_false "(h1) the hand landing does not reach the seam while T1 holds the lock" test -e "$PAUSEH/T2.at-publish"
touch "$PAUSEH/T1.go" "$PAUSEH/T2.go"
ll_wait_file "$WORLD_ROOT/h-T1.out.rc" 300; ll_wait_file "$WORLD_ROOT/h-T2.out.rc" 600
unset BIONIC_LINE_PAUSE_BEFORE_PUBLISH
expect_eq "(h1) both exit 0" "0 0" "$(cat "$WORLD_ROOT/h-T1.out.rc" 2>/dev/null) $(cat "$WORLD_ROOT/h-T2.out.rc" 2>/dev/null)"
expect_eq "(h1) published in order: T1 by the queue, then T2 by hand" "T1:queue T2:hand" \
  "$(ll_ev "$RH" published | sed 's/.*|row=\([^|]*\)|commit=[^|]*|kind=\([^|]*\)|.*/\1:\2/' | tr '\n' ' ' | sed 's/ $//')"
expect_true "(h1) the branch holds both rows' commits" git -C "$RH" merge-base --is-ancestor wt/T2 wave/x
expect_true "(h1) …T1's too" git -C "$RH" merge-base --is-ancestor "$KH1" wave/x

section "§BUSY: never a publish under a live run in the checkout that holds the branch (AC-3.6)"
RB="$(ll_world)"; HB="$(ll_head "$RB")"
ll_ready "$RB" T1 "$(ll_carrier)" >/dev/null
KB="$(ll_cand "$RB" T1 "$HB")"; ll_green "$RB" T1 "$KB"
mkdir -p "$BIONIC_GATE_DIR/requests"
printf 'key=a.test.sh\nkind=work\nwho=%s:main\ntree=%s\nasked=1\nholder=%s\nadmitted=2\npromise=1:1:1\n' \
  "$WORLD_SID" "$RB" "$(ll_carrier)" > "$BIONIC_GATE_DIR/requests/41"
ll_pub "$RB" T1
expect_eq "(b1) an admitted, unended request in that checkout holds the publish (rc 4)" "4" "$LL_RC"
expect_match "(b1) …printing HELD and naming the run" "HELD T1 — *41*a.test.sh*" "$LL_OUT"
expect_eq "(b1) …and the branch did not move" "$HB" "$(ll_head "$RB")"
printf 'key=a.test.sh\nkind=work\nwho=%s:main\ntree=%s\nasked=1\nholder=%s\nadmitted=2\npromise=1:1:1\n' \
  "$WORLD_SID" "$RB/.worktrees/T2" "$(ll_carrier)" > "$BIONIC_GATE_DIR/requests/41"
expect_true "(b2-pre) a stand-in runner started in the checkout that holds the branch" ll_runner "$RB"
ll_pub "$RB" T1
expect_eq "(b2) an unadmitted suite process there holds the publish too (rc 4)" "4" "$LL_RC"
expect_match "(b2) …naming it" "HELD T1 — *pid=${LL_RUNNER_PID} cwd=${RB}*" "$LL_OUT"
expect_eq "(b2) …and the branch did not move" "$HB" "$(ll_head "$RB")"
kill "$LL_RUNNER_PID" 2>/dev/null; wait "$LL_RUNNER_PID" 2>/dev/null
expect_true "(b3-pre) a stand-in runner started in a row tree under the root" ll_runner "$RB/.worktrees/T2"
ll_pub "$RB" T1
expect_eq "(b3) a run in a row tree, and a request for a row tree, hold nothing: it publishes" "0:$KB" "$LL_RC:$(ll_head "$RB")"
kill "$LL_RUNNER_PID" 2>/dev/null; wait "$LL_RUNNER_PID" 2>/dev/null
rm -f "$BIONIC_GATE_DIR/requests/41"

section "§MOVED: no publish after a run that moved a real checkout (AC-3.9)"
RM="$(ll_world)"; HM="$(ll_head "$RM")"
ll_ready "$RM" T1 "$(ll_carrier)" >/dev/null
KM="$(ll_cand "$RM" T1 "$HM")"
sleep 1
LTM="$(landing_tree_take "$RM")"; landing_tree_point "$LTM" "$KM"
printf '#!/bin/bash\ngit -C %s checkout -q -b moved-by-a-suite\n' "$RM" > "$WORLD_ROOT/mover.sh"
( cd "$LTM" && bash "$WORLD_ROOT/mover.sh" )
landing_tree_free "$LTM"
ll_green "$RM" T1 "$KM"
ll_pub "$RM" T1
expect_eq "(m1) the publish stops (rc 5)" "5" "$LL_RC"
expect_eq "(m1) …and the report names the checkout" "MOVED $RM" "$(printf '%s\n' "$LL_OUT" | grep '^MOVED')"
expect_eq "(m1) …and the branch did not move" "$HM" "$(ll_head "$RM")"

section "§GIT: a plain git merge is counted, not refused (AC-5.3)"
RG="$(ll_world)"; PG="$(ll_plan "$RG")"
ll_ready "$RG" T1 "$(ll_carrier)" >/dev/null
expect_eq "(g0) T1 is open before the merge" "T1" "$(line_state "$PG" | cut -f1)"
git -C "$RG" merge -q --no-ff -m "a person merges T1 by hand" wt/T1
HG="$(ll_head "$RG")"
expect_eq "(g1) after a plain merge of its branch, the next read closes T1" "" "$(line_state "$PG")"
expect_regex "(g1) …marked landed by git, naming the accepted head" \
  "^run/v1\\|ev=published\\|row=T1\\|commit=${HG}\\|kind=git\\|by=-\\|why=-\\|at=" "$(ll_ev "$RG" published | log_untag)"
line_state "$PG" >/dev/null
expect_eq "(g2) a second read adds nothing" "1" "$(ll_ev "$RG" published | awk 'END { print NR }')"
git -C "$RG" merge -q --no-ff -m "and T2, never on the line" wt/T2
line_state "$PG" >/dev/null
expect_regex "(g3) a plan row never on the line is marked landed by git too" \
  "^run/v1\\|ev=published\\|row=T2\\|commit=$(ll_head "$RG")\\|kind=git\\|" "$(ll_ev "$RG" published | sed -n 2p)"
ll_t3_world() {
  local r
  r="$(ll_world)" || return 1
  git -C "$r" worktree add -q -b wt/T3 "$r/.worktrees/T3" wave/x >/dev/null 2>&1 || return 1
  printf '| T3 | 4 | build | row three | — | 10 | REQ-1 | T3.txt | — |\n' >> "$(ll_plan "$r")"
  printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%s\n' 'dispatch|row=T3|name=wx-T3' 1Z 'tree|row=T3|path=.worktrees/T3' 2Z >> "$(ll_log "$r")"
  seal_fixture "$(ll_plan "$r")" "$(ll_log "$r")"
  printf '%s' "$r"
}
RG4="$(ll_t3_world)"; PG4="$(ll_plan "$RG4")"
ll_ready "$RG4" T1 "$(ll_carrier)" >/dev/null
expect_eq "(g4-pre) T3's tree is at the accepted head" "$(ll_head "$RG4")" "$(git -C "$RG4/.worktrees/T3" rev-parse HEAD)"
line_state "$PG4" >/dev/null
expect_eq "(g4) a row tree with no commit of its own is not counted landed by git" "" "$(ll_ev "$RG4" published)"
printf 't3\n' > "$RG4/.worktrees/T3/T3.txt"; git -C "$RG4/.worktrees/T3" add T3.txt; git -C "$RG4/.worktrees/T3" commit -qm "T3 work"
git -C "$RG4" merge -q --no-ff -m "a person merges T3" wt/T3
line_state "$PG4" >/dev/null
expect_regex "(g4) …and its real plain merge is, once it has one" \
  "^run/v1\\|ev=published\\|row=T3\\|commit=$(ll_head "$RG4")\\|kind=git\\|" "$(ll_ev "$RG4" published)"
RG5="$(ll_t3_world)"; ll_ready "$RG5" T1 "$(ll_carrier)" >/dev/null
( eval "$(declare -f _line_count_git | sed '/_line_cut_at/d')"; line_state "$(ll_plan "$RG5")" >/dev/null )
expect_contains "(g5m) MUTANT the cut check removed: the tree with no commit is counted landed (the row can fail)" \
  "|row=T3|" "$(ll_ev "$RG5" published)"

section "§GUARD: a candidate that commits .bionic is returned before anything is published (AC-14.1, publish half)"
RD="$(ll_world)"; HD="$(ll_head "$RD")"
git -C "$RD/.worktrees/T1" add -f .bionic && git -C "$RD/.worktrees/T1" commit -qm "T1: the link, committed"
TDC="$(git -C "$RD/.worktrees/T1" rev-parse HEAD)"
ll_ready "$RD" T1 "$(ll_carrier)" >/dev/null
KD="$(ll_cand "$RD" T1 "$HD")"; ll_green "$RD" T1 "$KD"
LTD="$(line_state "$(ll_plan "$RD")" | cut -f6)"
expect_nonempty "(d0) the candidate was built" "$LTD"
ll_pub "$RD" T1
expect_eq "(d1) the publish is refused by the guard (rc 6)" "6" "$LL_RC"
expect_absent "(d1) …never the landing tree" ".bionic/tmp/landing" "$LL_OUT"
expect_absent "(d1) …and nothing of stamps" "stamps" "$LL_OUT"
expect_eq "(d1) nothing is published" "$HD" "$(ll_head "$RD")"
expect_regex "(d1) the row is returned with why=guard" "^run/v1\\|ev=returned\\|row=T1\\|why=guard\\|detail=.bionic\\|log=-\\|at=" "$(ll_ev "$RD" returned | log_untag)"
expect_true "(d1) the project's .bionic is still a directory" test -d "$RD/.bionic" -a ! -L "$RD/.bionic"
RD2="$(ll_world)"; HD2="$(ll_head "$RD2")"
git -C "$RD2/.worktrees/T1" add -f .bionic && git -C "$RD2/.worktrees/T1" commit -qm "T1: the link, committed"
ll_ready "$RD2" T1 "$(ll_carrier)" >/dev/null
KD2="$(ll_cand "$RD2" T1 "$HD2")"; ll_green "$RD2" T1 "$KD2"
export LL_MUTANT='/_line_guard /d'
ll_pub "$RD2" T1
unset LL_MUTANT
expect_eq "(d2m) MUTANT guard call removed: the link is published (the row can fail)" "0:$KD2" "$LL_RC:$(ll_head "$RD2")"

ll_carrier_env

section "§CLOSES: the landing closes its row: the roster row acked, the tree gone, the record's assumptions in the run's once, the stop alone owed (AC-15.1, AC-15.3)"
# fails-when: a command is owed to close the row or remove the tree; the assumptions are absent, or there twice.
RCL="$(ll_rworld)"; DCL="$RCL/.bionic/docs/record/wave-x"
printf '# T1\n\n## Assumptions\n\n- A-T1.1 — one.\n- A-T1.2 — two,\n  carried on.\n\n## Reuse\n\n- not one.\n' > "$DCL/T1.md"
printf '# assumptions\n\n- (T0): older.\n' > "$DCL/assumptions.md"
ll_verb "$RCL" T1
KCL="$(ll_field "$(ll_ev "$RCL" published)" commit)"
expect_eq "(cl0) T1 lands (exit 0)" "0" "$LL_RC"
expect_nonempty "(cl0) …and its landing was published" "$KCL"
expect_eq "(cl1) the owed line, last, names the stop and nothing else" "landed T1 $KCL — owed: stop wx-T1" "$(printf '%s\n' "$LL_OUT" | tail -1)"
expect_contains "(cl2) the roster row is closed: acked on the sweeper's ledger, reason landed" "|name=wx-T1|by=patrol|reason=landed" \
  "$(cat "$RCL/.bionic/tmp/sweeper-$WORLD_SID.state" 2>/dev/null)"
expect_false "(cl3) the tree is gone" test -e "$RCL/.worktrees/T1"
expect_eq "(cl3) …and its branch stays" "$(git -C "$RCL" rev-parse "$KCL^2")" "$(git -C "$RCL" rev-parse --verify -q wt/T1)"
cl_items() { grep -c '^- (T1): A-T1\.' "$DCL/assumptions.md"; }
expect_eq "(cl4) the record's two assumptions stand in the run's, a carried line joined, the older line kept" \
  "2|- (T1): A-T1.2 — two, carried on.|- (T0): older." \
  "$(cl_items)|$(grep -F 'A-T1.2' "$DCL/assumptions.md")|$(grep -F '(T0)' "$DCL/assumptions.md")"
_line_close_assumptions "$(ll_log "$RCL")" T1 >/dev/null
expect_eq "(cl5) …and a second close appends none: each stands once" "2" "$(cl_items)"

section "§GATE: the line runs the suites the brief names, asks the gate before each start, and holds no width of its own"
# A fixture gate answers 2, then 5; seven named suites log their start and wait for a go file. x, named by no brief, is
# the project's declared floor, the old background switch on. A width of the line's own would start more or fewer.
GT_FIX='s|_gate_width "\$1"|bash "$LL_SIG/gate-fix.sh"|'
printf '#!/bin/bash\na=5; [ -e "$LL_SIG/g.asked" ] || { a=2; : > "$LL_SIG/g.asked"; }\necho "ask $a" >> "$LL_SIG/g.log"; echo "$a"\n' > "$LL_SIG/gate-fix.sh"
expect_contains "(g0-pre) the fixture gate is in _line_width_ask" 'bash "$LL_SIG/gate-fix.sh"' "$(declare -f _line_width_ask | sed "$GT_FIX")"
RG="$(ll_world)"; ll_launch "$RG" T1 'n1 n2 n3 n4 n5 n6 n7'
for s in n1 n2 n3 n4 n5 n6 n7 x; do
  printf '#!/bin/bash\necho "start %s" >> "$LL_SIG/g.log"\ni=0; while [ %s = 1 ] && [ ! -e "$LL_SIG/g-%s.go" ] && [ "$i" -lt 300 ]; do sleep 0.1; i=$((i + 1)); done\necho "PASS: %s"; echo; echo "%s.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"\n' \
    "$s" "$([ "$s" = x ] && echo 0 || echo 1)" "$s" "$s" "$s" > "$RG/tests/$s.test.sh"
done
git -C "$RG" add tests && git -C "$RG" commit -qm "eight suites"
printf 'floor: bash tests/x.test.sh\nbackground-pass: on\n' > "$RG/.bionic/config.yaml"; world_machine 64 65536 40 0.5
LL_MUTANT="$GT_FIX" LL_MUTANT_FN=_line_width_ask ll_drive "$RG" T1 "$WORLD_ROOT/g.out"; G_BG=$!
ll_wait_lines "$LL_SIG/g.log" 3 300 && touch "$LL_SIG/g-n1.go"
ll_wait_lines "$LL_SIG/g.log" 9 300
expect_eq "(g1) asked before the first start and again as n1 ended, it starts exactly each answer: 2, then 5 beside n2" \
  "ask 2|start|start|ask 5|start|start|start|start|start" "$(sed 's/^start n[1-7]$/start/' "$LL_SIG/g.log" | paste -sd'|' -)"
touch "$LL_SIG"/g-n[1-7].go
ll_wait_file "$WORLD_ROOT/g.out.rc" 600 || ll_kill_bg "$G_BG"; KG="$(ll_last_cand "$RG" T1)"
expect_eq "(g2) the row lands on its seven suites: exit 0, the branch at its candidate" "0 $KG" "$(cat "$WORLD_ROOT/g.out.rc" 2>/dev/null) $(ll_head "$RG")"
expect_false "(g3) x, which no brief names, never ran, though the project declares it its floor" wait_for 2 grep -q '^start x$' "$LL_SIG/g.log"
( cd "$RG" && bash tests/x.test.sh >/dev/null )
expect_true "(g3) …while x run by hand logs its start (the control)" grep -q '^start x$' "$LL_SIG/g.log"
( unset LINE_WIDTH; _line_verdict_put "$(ll_plan "$RG")" T9 "$KG" z.test.sh absent - >/dev/null )
expect_eq "(g4) n1's verdict carries the gate's first answer as its width; one written with no answer asked carries -" "2 -" \
  "$(ll_field "$(ll_ev "$RG" verdict | grep -F '|suite=n1.test.sh|')" width) $(ll_field "$(ll_ev "$RG" verdict | grep -F '|suite=z.test.sh|')" width)"
world_machine 8 8192 40 0.5

section "§HOLDER: the landing runner asks the gate in its own shell, so the run's baseline holds what that shell had reaped"
# gate_ask writes cpu0= from `times` in the shell that runs it and gate_end subtracts it from the same shell's count, so an
# ask inside `$( )` baselines only the subshell's children: what the runner reaped before (a planted burn here) and the
# subshell's own scans are charged to the run. Another process holds the gate until the runner's request is filed.
HD="$WORLD_ROOT/holder"; mkdir -p "$HD"
(
  export BIONIC_GATE_DIR="$HD/gate" BIONIC_GATE_POLL=0.3; bionic_need gate.sh gate_ask || exit 1
  bash -c '. "$1/payload/scripts/lib/gate.sh"; id="$(gate_ask whole blocker)"; i=0
    while [ ! -e "$BIONIC_GATE_DIR/requests/$((id + 1))" ] && [ "$i" -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
    sleep 0.5; gate_end "$id" 0' _ "$REPO" >/dev/null 2>&1 &
  wait_ticks 50 0.1 grep -q '^admitted=' "$HD/gate/requests/1"
  awk 'BEGIN { for (i = 0; i < 1.5e7; i++) x += i }'; times > "$HD/t0"
  _line_runner a.test.sh "$HD/notree" "$HD/log" "$HD/res" $$ 2> "$HD/err"; wait
)
HID="$(sed -n 's/^admitted=//p' "$HD/res" 2>/dev/null)"; hd_req() { sed -n "s/^$1=//p" "$HD/gate/requests/$HID" 2>/dev/null | tail -n 1; }
expect_contains "(h0) the runner's ask waited behind the planted holder" "waits for its turn and room" "$(cat "$HD/err" 2>/dev/null)"
expect_regex "(h1-pre) the extractor reads the runner's request: its admitted= is a clock reading" '^[0-9]+$' "$(hd_req admitted)"
# cpu0= is written to two decimals, so it may round 0.005 under the seconds it counts.
expect_eq "(h1) its cpu0= is at least the children seconds the asking shell had reaped before it asked" "yes" \
  "$(awk -v c="$(hd_req cpu0)" 'NR == 2 { gsub(",", "."); gsub(/[ms]/, " "); b = $1 * 60 + $2 + $3 * 60 + $4 }
     END { print (c != "" && c + 0.005 >= b) ? "yes" : "no: cpu0=" c " before=" b }' "$HD/t0")"

section "§PROOF: the tool makes the proof; no stamp is read (AC-1.2)"
# A stamp is what 1.12.0's land judged: a line in the tree's `bionic-stamps`. Each world plants one
# that contradicts the candidate's own run; the run decides.
ll_stamp() {
  local t="$1/.worktrees/$2"
  printf 'stamp/v1|head=%s|dirty=0|rc=%s|at=2026-10-06T00:00:00Z|suites=a.test.sh|cmd=bash tests/a.test.sh\n' \
    "$(git -C "$t" rev-parse HEAD)" "$3" >> "$(git -C "$t" rev-parse --absolute-git-dir)/bionic-stamps"
}
RQ="$(ll_rworld)"; HQ="$(ll_head "$RQ")"
ll_redsuite "$RQ" T1 a; ll_stamp "$RQ" T1 0
expect_true "(q1-pre) the planted stamp stands green at the row's head" \
  grep -q "^stamp/v1|head=$(git -C "$RQ/.worktrees/T1" rev-parse HEAD)|dirty=0|rc=0|" "$(git -C "$RQ/.worktrees/T1" rev-parse --absolute-git-dir)/bionic-stamps"
ll_verb "$RQ" T1
expect_eq "(q1) a green stamp beside a red candidate: red (exit 1)" "1" "$LL_RC"
expect_match "(q1) …printing RED" "RED T1 a.test.sh *" "$LL_OUT"
expect_eq "(q1) …and nothing is published" "$HQ" "$(ll_head "$RQ")"
RQ2="$(ll_rworld)"; ll_stamp "$RQ2" T1 1
expect_true "(q2-pre) the planted stamp stands red at the row's head" \
  grep -q "^stamp/v1|head=$(git -C "$RQ2/.worktrees/T1" rev-parse HEAD)|dirty=0|rc=1|" "$(git -C "$RQ2/.worktrees/T1" rev-parse --absolute-git-dir)/bionic-stamps"
ll_verb "$RQ2" T1
expect_eq "(q2) a red stamp beside a green candidate: published (exit 0)" "0" "$LL_RC"

section "§RED: green publishes, the row's red publishes nothing (AC-1.5)"
RX="$(ll_rworld)"; HX="$(ll_head "$RX")"
ll_redsuite "$RX" T1 a
ll_verb "$RX" T1
KX="$(ll_field "$(ll_ev "$RX" candidate)" commit)"
LX="$RX/.bionic/docs/record/wave-x/line/T1-a-${KX:0:12}.log"
expect_eq "(x1) a red candidate: ready exits 1" "1" "$LL_RC"
expect_eq "(x1) …printing RED, the suite and the log's path, then the command that reads the log" \
  "RED T1 a.test.sh $LX"$'\n'"run: tail -n 40 $LX" "$LL_OUT"
expect_contains "(x1) …a log that holds the failing line" "FAIL: a planted red" "$(cat "$LX" 2>/dev/null)"
expect_eq "(x1) the branch's head is unchanged" "$HX" "$(ll_head "$RX")"
expect_regex "(x2) the verdict is red on the candidate" "\\|commit=${KX}\\|suite=a.test.sh\\|result=red\\|log=${LX}\\|" "$(ll_ev "$RX" verdict)"
expect_regex "(x2) …and the row is returned, naming the log" "^run/v1\\|ev=returned\\|row=T1\\|why=red\\|detail=${LX}\\|log=${LX}\\|at=" "$(ll_ev "$RX" returned | log_untag)"
expect_eq "(x3) T1 leaves the line" "" "$(line_state "$(ll_plan "$RX")")"
RC1="$(ll_rworld)"; HC1="$(ll_head "$RC1")"
printf 'one\n' > "$RC1/T1.txt"; git -C "$RC1" add T1.txt; git -C "$RC1" commit -qm "the branch writes T1.txt too"
HC1="$(ll_head "$RC1")"
ll_verb "$RC1" T1
expect_eq "(x4) a conflict with the accepted head returns the row (exit 1)" "1" "$LL_RC"
expect_eq "(x4) …printing CONFLICT and the files, then the merge that settles it in the tree" \
  "CONFLICT T1 T1.txt"$'\n'"run: git -C $RC1/.worktrees/T1 merge $HC1" "$LL_OUT"
expect_regex "(x4) …returned why=conflict" "^run/v1\\|ev=returned\\|row=T1\\|why=conflict\\|detail=T1.txt\\|" "$(ll_ev "$RC1" returned)"
expect_eq "(x4) …nothing published" "$HC1" "$(ll_head "$RC1")"
ll_order() { LOG_AT="$2" bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_order_event "${@:2}"' _ "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "${@:3}"; }
RO="$(ll_rworld)"; HO="$(ll_head "$RO")"
ll_order "$RO" 2026-10-20T00:00:00Z given "no suites, I said"; ll_verb "$RO" T1
expect_eq "(x5) an order standing: ready exits 1" "1" "$LL_RC"
expect_contains "(x5) …printing the user's words" 'the user'"'"'s order stands: "no suites, I said"' "$LL_OUT"
expect_eq "(x5) …no suite started and the row is returned for the order" "0 $HO order" "$(ll_ev "$RO" verdict | wc -l | tr -d ' ') $(ll_head "$RO") $(ll_field "$(ll_ev "$RO" returned)" why)"
ll_order "$RO" 2026-10-20T00:01:00Z lifted "go on"; ll_verb "$RO" T1
expect_eq "(x6) once lifted, the same ready runs the suite and lands (exit 0, a green verdict)" "0 green" "$LL_RC $(ll_field "$(ll_ev "$RO" verdict)" result)"

section "§AHEAD-RED: a refused row holds nothing behind it (AC-1.6)"
ll_ahead_world() {
  local r
  r="$(ll_rworld)" || return 1
  ll_commit_suite "$r" T1 a "$(ll_block_body "$1-T1" a red)"
  ll_commit_suite "$r" T2 b "$(ll_block_body "$1-T2" b green)"
  printf '%s' "$r"
}
RA="$(ll_ahead_world a)"; HA="$(ll_head "$RA")"; T1A="$(git -C "$RA/.worktrees/T1" rev-parse HEAD)"
ll_verb_bg "$RA" T1 "$WORLD_ROOT/a-T1.out"
expect_true "(a0-pre) T1's run started" ll_wait_lines "$LL_SIG/a-T1.runs" 1
ll_verb_bg "$RA" T2 "$WORLD_ROOT/a-T2.out"
expect_true "(a0-pre) T2 is queued: its ready entered the line" ll_wait_ready "$RA" T2
expect_false "(a0) the line carries one entry at a time: no candidate of T2 in the 2 s while T1's run is open" \
  wait_for 2 ll_has_cand "$RA" T2
expect_eq "(a0) …T1's run the open landing run, and none of T2's" "T1 0" "$(ll_open_landing | sed 's/.*://') $(ll_lines "$LL_SIG/a-T2.runs")"
RA_K1="$(_line_landing_key "$RA" "$(ll_plan "$RA")" T1)"; RA_K2="$(_line_landing_key "$RA" "$(ll_plan "$RA")" T2)"
expect_eq "(a0) …T1's landing holds its lease, carried, and T2's holds none yet" "yes no" \
  "$(ll_lease_carried "$RA_K1" && echo yes) $(ll_lease_has "$RA_K2")"
touch "$LL_SIG/a-T2.go" "$LL_SIG/a-T1.go"
ll_wait_file "$WORLD_ROOT/a-T1.out.rc" 300
expect_eq "(a1) T1 is red: exit 1" "1" "$(cat "$WORLD_ROOT/a-T1.out.rc" 2>/dev/null)"
ll_wait_file "$WORLD_ROOT/a-T2.out.rc" 300
KA2="$(ll_nth_cand "$RA" T2 '$')"
expect_nonempty "(a2-pre) T2 was rebuilt" "$KA2"
expect_eq "(a2) T2 publishes: exit 0, the branch at its latest candidate, which is built on the accepted head" "0 $KA2 $HA" \
  "$(cat "$WORLD_ROOT/a-T2.out.rc" 2>/dev/null) $(ll_head "$RA") $(git -C "$RA" rev-parse "${KA2}^1" 2>/dev/null)"
[ "$(cat "$WORLD_ROOT/a-T2.out.rc" 2>/dev/null)" = 0 ] || printf 'DIAG (a2) T2 said: %s | its events: %s\n' \
  "$(tr '\n' ' ' < "$WORLD_ROOT/a-T2.out" 2>/dev/null)" "$(ll_all "$RA" | grep '|row=T2|' | cut -d'|' -f2,4- | tr '\n' ' ')"
expect_eq "(a3) …proved by its last run, on that candidate" "$KA2" "$(tail -1 "$LL_SIG/a-T2.runs" 2>/dev/null)"
expect_regex "(a3) T1 stays returned, red" "^run/v1\\|ev=returned\\|row=T1\\|why=red\\|" "$(ll_ev "$RA" returned)"
expect_eq "(a3) …and only T2 is published" "T2" "$(ll_ev "$RA" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//')"
expect_eq "(a5) both leases are closed: T1's at its return, T2's at its publish (wave-38 T30)" "no no" \
  "$(ll_lease_has "$RA_K1") $(ll_lease_has "$RA_K2")"
ll_move_head() {
  printf '%s\n' "$2" > "$1/moved-$2.txt" && git -C "$1" add "moved-$2.txt" && git -C "$1" commit -qm "a plain commit on the working branch ($2)"
}
RA3="$(ll_rworld)"; ll_commit_suite "$RA3" T1 a "$(ll_block_body d-T1 a green)"
ll_verb_bg "$RA3" T1 "$WORLD_ROOT/d-T1.out"
expect_true "(a4-pre) T1's first run started" ll_wait_lines "$LL_SIG/d-T1.runs" 1
ll_move_head "$RA3" d; HA3="$(ll_head "$RA3")"
expect_true "(a4) the head moved under the live run: T1 is rebuilt and proved again while its first run never ended" ll_wait_lines "$LL_SIG/d-T1.runs" 2 300
expect_regex "(a4) …its first run discarded" \
  "\\|row=T1\\|commit=$(head -1 "$LL_SIG/d-T1.runs")\\|suite=a.test.sh\\|result=discarded\\|" "$(ll_ev "$RA3" verdict)"
expect_eq "(a4) …the second candidate built on the moved head" "$HA3" "$(git -C "$RA3" rev-parse "$(sed -n 2p "$LL_SIG/d-T1.runs")^1")"
touch "$LL_SIG/d-T1.go"; ll_wait_file "$WORLD_ROOT/d-T1.out.rc" 300
expect_eq "(a4) T1 publishes its second candidate: exit 0" "0 $(sed -n 2p "$LL_SIG/d-T1.runs")" "$(cat "$WORLD_ROOT/d-T1.out.rc" 2>/dev/null) $(ll_head "$RA3")"
RA2="$(ll_rworld)"; ll_commit_suite "$RA2" T1 a "$(ll_block_body m-T1 a green)"
LL_MUTANT='s/_line_replaced "\$2" "\$1" "\$3" "\$5"/false/' LL_MUTANT_FN=_line_drain_next ll_drive "$RA2" T1 "$WORLD_ROOT/m-T1.out"
expect_true "(a4m-pre) the mutant ran: T1's first run started" ll_wait_lines "$LL_SIG/m-T1.runs" 1
ll_move_head "$RA2" m
sleep 3
expect_eq "(a4m) MUTANT discard removed: no second run while the first waits (the rows can fail)" "1" "$(ll_lines "$LL_SIG/m-T1.runs")"
expect_eq "(a4m) …and no discarded verdict" "" "$(ll_ev "$RA2" verdict | grep 'result=discarded')"
touch "$LL_SIG/m-T1.go"; ll_wait_file "$WORLD_ROOT/m-T1.out.rc" 300

finish
