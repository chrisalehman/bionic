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
expect_eq "(e1) the run's log is the home's file, and line_record's address holds no file" "home|no" "$(case "$(ll_log "$RE")" in (*/.git/bionic-seal/*.log) echo home ;; esac)|$([ -e "$(line_record "$PE")" ] && echo yes || echo no)"
CE="$(ll_carrier)"
TE="$RE/.worktrees/T1"
line_ready_event "$PE" row=T1 name=wx-T1 "commit=$(git -C "$TE" rev-parse HEAD)" branch=wt/T1 "tree=$TE" debt=- "carrier=$CE" >/dev/null; RCE=$?
expect_eq "(e2) a ready event is appended (rc 0)" "0" "$RCE"
LE1="$(ll_ev "$RE" ready | log_untag)"
expect_regex "(e2) …as one line in the interface's shape, no suites, at= ISO-UTC last" \
  "^run/v1\\|ev=ready\\|row=T1\\|name=wx-T1\\|commit=[0-9a-f]{40}\\|branch=wt/T1\\|tree=${TE}\\|debt=-\\|carrier=${CE}\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" "$LE1"
# The candidate names the suites its change adds or changes against its base: here T1 changes a.
printf '# a second look\n' >> "$TE/tests/a.test.sh" && git -C "$TE" commit -qam "T1: a changed"
LTE="$(landing_tree_take "$RE")"; HE="$(ll_head "$RE")"
KE="$(line_build "$LTE" "$HE" "$(git -C "$TE" rev-parse HEAD)" wt/T1)"; landing_tree_free "$LTE"
expect_nonempty "(e2c-pre) T1's candidate was built" "$KE"
line_candidate_event "$PE" row=T1 "base=$HE" "commit=$KE" "tree=$LTE" >/dev/null; RCK=$?
expect_regex "(e2c) a candidate event, its suites last before at=: the change's own" \
  "^0 run/v1\\|ev=candidate\\|row=T1\\|base=${HE}\\|commit=${KE}\\|tree=${LTE}\\|suites=a.test.sh\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" \
  "$RCK $(ll_ev "$RE" candidate | log_untag)"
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

section "§FOLD: line_state prints each open entry in record order, each based on the accepted head"
# `<row> <name> <commit> <present> <base> <candidate> <outcome> <suites>`, tab-separated; an absent entry holds nothing.
# Each row here changes a.test.sh.
ll_cand_suites() {  # <root> <row> <base> -> the candidate, its event written by the line's own writer
  local t lt c
  t="$1/.worktrees/$2"
  lt="$(landing_tree_take "$1")" || return 1
  c="$(line_build "$lt" "$3" "$(git -C "$t" rev-parse HEAD)" "wt/$2")" || { landing_tree_free "$lt"; return 1; }
  landing_tree_free "$lt"
  line_candidate_event "$(ll_plan "$1")" "row=$2" "base=$3" "commit=$c" "tree=$lt" >/dev/null || return 1
  printf '%s' "$c"
}
RF="$(ll_world)"; PF="$(ll_plan "$RF")"; HF="$(ll_head "$RF")"
for FT in T1 T2; do printf '# a second look\n' >> "$RF/.worktrees/$FT/tests/a.test.sh"; git -C "$RF/.worktrees/$FT" commit -qam "$FT: a changed"; done
CF1="$(ll_carrier)"; CF2="$(ll_carrier)"
ll_ready "$RF" T1 "$CF1" >/dev/null; ll_ready "$RF" T2 "$CF2" >/dev/null
T1C="$(git -C "$RF/.worktrees/T1" rev-parse HEAD)"; T2C="$(git -C "$RF/.worktrees/T2" rev-parse HEAD)"
expect_eq "(f1) two entries waiting, each based on the accepted head, naming no suite before a candidate" \
  "$(printf 'T1\twx-T1\t%s\tyes\t%s\t-\twaiting\tnone\nT2\twx-T2\t%s\tyes\t%s\t-\twaiting\tnone' "$T1C" "$HF" "$T2C" "$HF")" \
  "$(line_state "$PF")"
KF1="$(ll_cand_suites "$RF" T1 "$HF")"
expect_nonempty "(f2-pre) T1's candidate was built" "$KF1"
expect_eq "(f2) T1 is proving on its candidate, and T2's base is still the accepted head, not that candidate" \
  "$(printf 'T1\twx-T1\t%s\tyes\t%s\t%s\tproving\ta.test.sh\nT2\twx-T2\t%s\tyes\t%s\t-\twaiting\tnone' "$T1C" "$HF" "$KF1" "$T2C" "$HF")" \
  "$(line_state "$PF")"
ll_green "$RF" T1 "$KF1"
expect_eq "(f3) a green verdict on every suite makes T1 green" "green" "$(line_state "$PF" | awk -F'\t' '$1 == "T1" { print $7 }')"
line_event "$PF" verdict row=T1 "commit=$HF" suite=a.test.sh result=red log=- >/dev/null
expect_eq "(f3b) a verdict on another commit is not this candidate's" "green" "$(line_state "$PF" | awk -F'\t' '$1 == "T1" { print $7 }')"
IFS=$'\t' read -r _ _ _ _ FB _ FO _ FC _ <<< "$(_line_entries "$(line_record "$PF")" "" | head -1)"
expect_eq "(f6) with no head named each base is -, so a tab-split read keeps every field: T1's outcome and carrier" "- green $CF1" "$FB $FO $FC"
RF2="$(ll_world)"; PF2="$(ll_plan "$RF2")"; HF2="$(ll_head "$RF2")"
ll_ready "$RF2" T1 "$(ll_dead)" >/dev/null; ll_ready "$RF2" T2 "$(ll_carrier)" >/dev/null
ll_cand "$RF2" T1 "$HF2" >/dev/null
expect_eq "(f4) an entry whose carrier is gone is printed absent" "no" "$(line_state "$PF2" | awk -F'\t' '$1 == "T1" { print $4 }')"
expect_eq "(f4) …and every open entry's base is the accepted head" "$HF2 $HF2" \
  "$(line_state "$PF2" | awk -F'\t' '{ printf "%s%s", s, $5; s = " " }')"
line_event "$PF2" returned row=T1 why=red detail=- >/dev/null
expect_eq "(f5) a returned entry leaves the fold" "T2" "$(line_state "$PF2" | cut -f1 | tr '\n' ' ' | sed 's/ $//')"

section "§ASKS: the line's readers ask the reader over the run's log"
RCF="$(line_record "$PF")"; TU="$RF/.worktrees/T1"
for FT in u1 u2; do printf '%s\n' "$FT" > "$TU/$FT.txt"; git -C "$TU" add "$FT.txt"; git -C "$TU" commit -qm "T1: $FT"; done
U2="$(git -C "$TU" rev-parse HEAD)"; U1="$(git -C "$TU" rev-parse HEAD^)"
for FT in "$U1" "$U2"; do line_event "$PF" hand what=commit-unjudged "commit=$FT" why=a >/dev/null; done
line_event "$PF" hand what=bypass "act=unjudged commit $U1" why=b >/dev/null
expect_eq "(as1) line_unjudged: each unjudged commit in the range that no bypass names" "$U2" "$(line_unjudged "$PF" "$TU" "$HF")"
line_event "$PF" standing suite=tests/b.test.sh "head=$HF" cause=lines against=- log=/b.log >/dev/null
expect_eq "(as2) line_standing_open: the open standing red" "$(printf 'tests/b.test.sh\t%s\tlines\t/b.log' "$HF")" "$(line_standing_open "$RCF")"
line_event "$PF" ready row=T2 name=wx-T2 "commit=$T2C" branch=wt/T2 "tree=$RF/.worktrees/T2" debt=d.test.sh sid=S8 until=tok8 "carrier=$CF2" >/dev/null
expect_eq "(as3) _line_entry_facts: each open entry's sid, debt and until" "$(printf 'T1\t-\t-\t-\nT2\tS8\td.test.sh\ttok8')" "$(_line_entry_facts "$RCF")"
line_event "$PF" verdict row=T1 "commit=$KF1" suite=b.test.sh result=red log=/red.log >/dev/null
expect_eq "(as4) _line_red_log: the entry's red verdict's log" "/red.log" "$(_line_red_log "$RCF" T1 "$KF1" b.test.sh)"
expect_eq "(as5) line_state: each open entry and its outcome" "T1:green T2:waiting" "$(line_state "$PF" | awk -F'\t' '{ printf "%s%s:%s", s, $1, $7; s = " " }')"
line_event "$PF" finding 'ref=r.md#1' to=fixed by=landing landing=L1 row=T1 >/dev/null
line_event "$PF" finding 'ref=r.md#2' to=fixed by=T1 row=T1 >/dev/null
expect_eq "(as6) _line_landing_moves: the finding a landing fixed" "$(printf 'r.md#1\tT1\tL1')" "$(_line_landing_moves "$PF")"
expect_eq "(as7) _line_moves: the finding the row settles" "$(printf 'r.md#2\tfixed\tT1')" "$(_line_moves "$PF" T1)"
bionic_need gate.sh _gate_row_done
# Its caller, the gate's pass, clears what it read once a pass.
ll_done() { _G_DONE_FOR=''; _gate_row_done "$(line_record "$PF2")" T1 "$1"; printf '%s' "$?"; }
expect_eq "(as8) _gate_row_done: a returned row is done after the epoch 0 and not after the far future" "0 1" "$(ll_done 0) $(ll_done 9999999999)"
# `ready` is one short command: its asks share one fill of the log in a hold, and the check it starts holds none.
expect_eq "(as9) line_ready runs its body inside a hold it opened, and ends it" "held none" \
  "$(bash -c '. "$1" || exit 9; _line_ready() { printf "%s" "${BIONIC_HELD:+held}"; }; line_ready; printf " %s" "${BIONIC_HELD:-none}"' _ "$LINE" 2>/dev/null)"
LLH="$WORLD_ROOT/held"; mkdir -p "$LLH"
BIONIC_HELD="$LLH" line_check_ensure "$PF" "$RCF" T9 "sh -c 'env > $LLH/env.t && mv $LLH/env.t $LLH/env.out' #" >/dev/null 2>&1; ll_wait_file "$LLH/env.out"
expect_eq "(as10) the check line_check_ensure starts keeps the starter's PATH and not its hold" "1 0" \
  "$(/usr/bin/grep -c '^PATH=' "$LLH/env.out") $(/usr/bin/grep -c '^BIONIC_HELD=' "$LLH/env.out")"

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

section "§KINDS: the one-reader check rules the log kinds the judged tree declares, read as text and never run"
# The judge is this tree's checker, whose own lib/log.sh lacks the kind `probe`. Each judged tree is a hooks/probe.sh
# beside this tree's lib/log.sh with its LOG_TYPES lines edited by one sed program.
# fails-when: the check takes its kinds from the lib/log.sh beside the checker (k1, k2b), rules a kind no table
# declares (k2), sources the judged tree's lib/log.sh (k5), or reads a LOG_TYPES line outside its grammar (k3, k4).
KD="$WORLD_ROOT/kinds"; ORK="$REPO/payload/scripts/one-reader-check.sh"
kd_tree() {  # <name> <sed program for lib/log.sh> <hook line>... -> the judged tree's path
  local t="$KD/$1" p="$2"; shift 2
  mkdir -p "$t/hooks" "$t/payload/scripts/lib"
  sed "$p" "$REPO/payload/scripts/lib/log.sh" > "$t/payload/scripts/lib/log.sh"; printf '%s\n' "$@" > "$t/hooks/probe.sh"
  printf '%s' "$t"
}
kd_run() { KD_OUT="$(bash "$ORK" "$1" 2>"$1.err")"; KD_RC=$?; KD_ERR="$(cat "$1.err")"; }
kd_line() { printf '%s\n' "$KD_OUT" | /usr/bin/grep -E "^$1"$'\t' | head -1; }
KD_ADD='/^LOG_TYPES=.* "$/s/ "$/ probe "/'
expect_eq "(k0-pre) the judge's own lib/log.sh declares no probe, and the edit declares it in the judged tree" "0 1" \
  "$(/usr/bin/grep -c ' probe ' "$REPO/payload/scripts/lib/log.sh") $(sed "$KD_ADD" "$REPO/payload/scripts/lib/log.sh" | /usr/bin/grep -c '^LOG_TYPES=.* probe "$')"
K1="$(kd_tree k1 "$KD_ADD" 'probe_note() {' '  log_append probe what=x' '}')"; kd_run "$K1"
expect_eq "(k1) a tree declaring probe and writing it passes a judge whose own table lacks it (exit 0, unruled=0)" "0 unruled=0" \
  "$KD_RC $(printf '%s\n' "$KD_OUT" | /usr/bin/grep '^unruled=')"
expect_eq "(k1) …its writer seen, of probe" "$(printf 'writer\tprobe\thooks/probe.sh:2 probe_note')" "$(kd_line writer)"
K2="$(kd_tree k2 's/^//' 'probe_note() {' '  log_append undeclared what=x' '}')"; kd_run "$K2"
expect_eq "(k2) a kind declared nowhere is refused (exit 1), named" "1|$(printf 'unruled\thooks/probe.sh:2\tundeclared')" "$KD_RC|$(kd_line unruled)"
expect_contains "(k2) …on stderr by its site" "one-reader-check: refused — unruled hooks/probe.sh:2" "$KD_ERR"
K2B="$(kd_tree k2b 's/^LOG_TYPES=" ready /LOG_TYPES=" /' 'probe_note() {' '  log_append ready what=x' '}')"; kd_run "$K2B"
expect_eq "(k2b) a kind the judge declares and the judged tree's table dropped is refused, named" "1|$(printf 'unruled\thooks/probe.sh:2\tready')" \
  "$KD_RC|$(kd_line unruled)"
K3="$(kd_tree k3 '/^LOG_TYPES="\${LOG_TYPES}/s/.*/LOG_TYPES="$(cat x)"/' 'probe_note() {' '  log_append probe what=x' '}')"; kd_run "$K3"
expect_eq "(k3-pre) the judged table holds the planted line" "1" "$(/usr/bin/grep -cxF 'LOG_TYPES="$(cat x)"' "$K3/payload/scripts/lib/log.sh")"
expect_eq "(k3) a LOG_TYPES line outside the grammar refuses the judgment: exit 2, one stderr line naming the file, no counts" \
  "2|1|yes|" "$KD_RC|$(printf '%s\n' "$KD_ERR" | wc -l | tr -d ' ')|$(case "$KD_ERR" in (*"$K3/payload/scripts/lib/log.sh"*) echo yes ;; esac)|$KD_OUT"
KD_RCS=""
for KD_P in '/^LOG_TYPES=.* "$/s/ "$/ Probe "/' '/^LOG_TYPES=.* "$/s/ "$/ probe2 "/' 's/^LOG_TYPES="\${LOG_TYPES}/LOG_TYPES+="/' \
  's/^LOG_TYPES=/  LOG_TYPES=/' '/^LOG_TYPES=.* "$/s/ "$/ " # kinds/' '/^LOG_TYPES=/d' '$a\
read -r LOG_TYPES < x'; do
  kd_run "$(kd_tree k4 "$KD_P" 'probe_note() {' '  log_append probe what=x' '}')"; KD_RCS="$KD_RCS $KD_RC"
done
expect_eq "(k4) each grammar breach is exit 2: a capital, a digit, +=, an indent, a trailing comment, no line, a read" \
  " 2 2 2 2 2 2 2" "$KD_RCS"
K5="$(kd_tree k5 "1a\\
: > \"$KD/k5.ran\"" 'probe_note() {' '  log_append probe what=x' '}')"
bash "$K5/payload/scripts/lib/log.sh" >/dev/null 2>&1
expect_true "(k5-pre) the judged lib/log.sh, run, writes its mark" test -e "$KD/k5.ran"
rm -f "$KD/k5.ran"; kd_run "$K5"
expect_eq "(k5) the check reads it and runs none of it: exit 1 (probe unruled), no mark" "1 no" "$KD_RC $([ -e "$KD/k5.ran" ] && echo yes || echo no)"
K6="$(kd_tree k6 's/^//' 'probe_say() {' '  log_append "$1" what=x' '}' 'probe_call() {' '  probe_say indirect' '}')"; kd_run "$K6"
expect_eq "(k6) a kind declared nowhere, written through a pass-through, is refused, named at the call" \
  "1|$(printf 'unruled\thooks/probe.sh:5\tindirect')" "$KD_RC|$(kd_line unruled)"
# fails-when: a file outside the reader's opens the run's log itself (a cat, a redirect, an awk or a cksum of it) and
# the check passes it; or a file that asks the reader for the same lines is refused.
K7="$(kd_tree k7 's/^//' 'probe_cat() {' '  local log' '  log="$(reader_log "$1")" || return' '  cat "$log"' '}' \
  'probe_sum() { cksum "$LOG_READ"; }' 'probe_in() { local l; l="$(reader_log_in "$1")"; while read -r x; do :; done < "$l"; }' \
  'probe_awk() { local rec; rec="$(line_record "$1")"; awk -F"|" "{ n++ }" "$rec"; }')"; kd_run "$K7"
expect_eq "(k7) a planted file that cats the run's log, sums it, reads it by redirect and by awk is refused (exit 1), each site a parse" \
  "1|$(printf 'parser\thooks/probe.sh\tsites=4 first=4')|parsers=1" "$KD_RC|$(kd_line parser)|$(printf '%s\n' "$KD_OUT" | /usr/bin/grep '^parsers=')"
expect_contains "(k7) …on stderr by its first site" "one-reader-check: refused — parser hooks/probe.sh:4" "$KD_ERR"
K8="$(kd_tree k8 's/^//' 'probe_ask() {' '  local log' '  log="$(reader_log "$1")" || return' '  [ -f "$log" ] || return' '  log="$(reader_events "$1")" || return' '  printf "%s\\n" "$log"' '}')"; kd_run "$K8"
expect_eq "(k8) the same lines asked of the reader pass: exit 0, no parser" "0||parsers=0" "$KD_RC|$(kd_line parser)|$(printf '%s\n' "$KD_OUT" | /usr/bin/grep '^parsers=')"

section "§READ-LOG: the one-reader check refuses any program given the log outside lib/log.sh; a function of the tree passes"
# fails-when: the check names seven programs, not sort, or reads no nested call's log; log_newer reads whole seconds.
rl() { kd_run "$(kd_tree "$1" 's/^//' 'probe_f() { :; }' "$2" "$3")"; printf '%s|%s|%s' "$KD_RC" "$(kd_line parser)" "${KD_ERR##*— }"; }
RL_P="$(printf 'parser\thooks/probe.sh\tsites=1 first=')"
expect_eq "(r1) sort given the log is refused at its site; a tree function passes" "1|${RL_P}3|parser hooks/probe.sh:3" \
  "$(rl r1 'probe_s() { local lf=$(reader_log "$plan"); probe_f "$lf"' '  sort "$lf"; }')"
expect_eq "(r2) so is cat given it by a nested call; a function passes" "1|${RL_P}3|parser hooks/probe.sh:3" \
  "$(rl r2 'probe_g() { probe_f "$(reader_log "$plan")"; }' 'probe_c() { cat "$(reader_log "$plan")"; }')"
bionic_need log.sh log_newer; : > "$KD/n.log"; : > "$KD/n.stamp"; RL_N="$(log_newer "$KD/n.log" "$KD/n.stamp"; echo $?)"; echo x >> "$KD/n.log"
expect_eq "(r3) a log written after the stamp, in its second, is newer" "1 0" \
  "$RL_N $(log_newer "$KD/n.log" "$KD/n.stamp"; echo $?)"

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
  "^run/v1\\|ev=published\\|row=T1\\|commit=${KS1}\\|kind=queue\\|by=-\\|why=-\\|branch=wt/T1\\|head=[0-9a-f]{40}\\|suites=none\\|at=" "$(ll_ev "$RS" published | log_untag)"
expect_eq "(s1) …and T1 leaves the fold" "" "$(line_state "$PS")"
ll_ready "$RS" T2 "$(ll_carrier)" >/dev/null
echo "# a hand edit" >> "$RS/tests/a.test.sh"
git -C "$RS" commit -qam "a hand commit to a mapped file, under the candidate"
HS2="$(ll_head "$RS")"
KS2="$(ll_cand "$RS" T2 "$KS1")"; ll_green "$RS" T2 "$KS2"
ll_pub "$RS" T2; KS2N="$(ll_last_cand "$RS" T2)"
expect_eq "(s2) a commit to the branch past the candidate's base, in no file T2 changes: T2 built again on it, published" \
  "0 $KS2N $HS2" "$LL_RC $(ll_head "$RS") $(git -C "$RS" rev-parse -q --verify "$KS2N^1")"
VS2="$(ll_ev "$RS" verdict | grep -F "|row=T2|commit=$KS2N|" | tail -1)"
expect_eq "(s2) …its green carried to the new candidate" "green $KS2" "$(ll_field "$VS2" result) $(ll_field "$VS2" carried)"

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
expect_eq "(cl1) the owed line, last, names the stop and nothing else" "landed T1 $KCL on a.test.sh — owed: stop wx-T1" "$(printf '%s\n' "$LL_OUT" | tail -1)"
expect_contains "(cl2) the roster row is closed: acked on the sweeper's ledger, reason landed" "|name=wx-T1|by=patrol|reason=landed" \
  "$(cat "$RCL/.bionic/tmp/sweeper-$WORLD_SID.state" 2>/dev/null)"
expect_false "(cl3) the tree is gone" test -e "$RCL/.worktrees/T1"
expect_eq "(cl3) …and its branch stays" "$(git -C "$RCL" rev-parse "$KCL^2")" "$(git -C "$RCL" rev-parse --verify -q wt/T1)"
cl_items() { grep -c '^- (T1): A-T1\.' "$DCL/assumptions.md"; }
expect_eq "(cl4) the record's two assumptions stand in the run's, a carried line joined, the older line kept" \
  "2|- (T1): A-T1.2 — two, carried on.|- (T0): older." \
  "$(cl_items)|$(grep -F 'A-T1.2' "$DCL/assumptions.md")|$(grep -F '(T0)' "$DCL/assumptions.md")"
_line_close_assumptions "$(run_address "$(ll_plan "$RCL")")" T1 >/dev/null
expect_eq "(cl5) …and a second close appends none: each stands once" "2" "$(cl_items)"

section "§OPEN-PLACES: the places a writer left open are read from its record, and no publish while one stands (AC-2.1, AC-2.2)"
# An item of `## Open` in `<row>.md` is answered when it opens `fixed:`, or `ruled <id>:` with the id of a ruling the
# run's log holds. fails-when: the reader lists an answered item or misses an open one; a ruled mark naming an id the log
# lacks reads answered; a place written after ready is published over.
RO="$(ll_world)"; PO="$(ll_plan "$RO")"; DO="$RO/.bionic/docs/record/wave-x"; HO="$(ll_head "$RO")"
expect_eq "(op0) a row with no record has no open place (rc 0)" "0:" "$(line_open_places "$PO" T1; printf '%s:' "$?")"
line_event "$PO" ruling id=r-held row=T1 writer=wx-T1 recorded=1700000000 text=keep >/dev/null
printf '# T1\n\n## Open\n\n- lib/a.sh:12 the empty list\n  is not handled\n- fixed: lib/b.sh:3 the second caller\n- ruled r-held: lib/c.sh:9 the tab split\n- ruled r-gone: lib/e.sh:1 the old reader\n\n## Assumptions\n\n- lib/d.sh:4 an assumption, no place\n' > "$DO/T1.md"
expect_eq "(op1) the reader lists each open place, carried lines joined, and a ruled mark whose id the log lacks" \
  "$(printf '%s\n' 'lib/a.sh:12 the empty list is not handled' "ruled r-gone: lib/e.sh:1 the old reader — no ruling r-gone is in the run's log")" \
  "$(line_open_places "$PO" T1)"
ll_ready "$RO" T1 "$(ll_carrier)" >/dev/null
KO="$(ll_cand "$RO" T1 "$HO")"; ll_green "$RO" T1 "$KO"
ll_pub "$RO" T1
expect_eq "(op2) a publish over a place still open is refused (exit 2), the branch unmoved" "2 $HO" "$LL_RC $(ll_head "$RO")"
expect_contains "(op2) …saying why" "REFUSED reason=open-place row=T1" "$LL_OUT"
expect_contains "(op2) …naming each place" "lib/a.sh:12 the empty list is not handled · ruled r-gone: lib/e.sh:1" "$LL_OUT"
expect_eq "(op2) …and nothing published" "" "$(ll_ev "$RO" published)"
perl -pi -e 's/^- lib\/a\.sh:12 /- fixed: lib\/a.sh:12 /; s/^- ruled r-gone: /- ruled r-held: /' "$DO/T1.md"
expect_eq "(op3) once each is fixed or ruled by a held ruling, the reader lists none" "" "$(line_open_places "$PO" T1)"
ll_pub "$RO" T1
expect_eq "(op3) …and the publish goes through: the branch at the candidate" "0 $KO" "$LL_RC $(ll_head "$RO")"

section "§GATE: the line runs the suites the brief names, asks the gate before each start, and holds no width of its own"
# A fixture gate answers 2, then 5; seven named suites log their start and wait for a go file. x, named by no brief, is
# the project's declared floor, the old background switch on. A width of the line's own would start more or fewer.
GT_FIX='s|_gate_width "\$1"|{ _G_WHOLE=0 _G_LWAIT=0; bash "$LL_SIG/gate-fix.sh"; }|'
printf '#!/bin/bash\na=5; [ -e "$LL_SIG/g.asked" ] || { a=2; : > "$LL_SIG/g.asked"; }\necho "ask $a" >> "$LL_SIG/g.log"; echo "$a - 0"\n' > "$LL_SIG/gate-fix.sh"
expect_contains "(g0-pre) the fixture gate is in _line_width_ask" 'bash "$LL_SIG/gate-fix.sh"' "$(declare -f _line_width_ask | sed "$GT_FIX")"
# T1 adds the seven; x stands on the branch before it.
RG="$(ll_world)"
for s in n1 n2 n3 n4 n5 n6 n7 x; do
  GD="$RG/.worktrees/T1"; [ "$s" != x ] || GD="$RG"
  printf '#!/bin/bash\necho "start %s" >> "$LL_SIG/g.log"\ni=0; while [ %s = 1 ] && [ ! -e "$LL_SIG/g-%s.go" ] && [ "$i" -lt 300 ]; do sleep 0.1; i=$((i + 1)); done\necho "PASS: %s"; echo; echo "%s.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"\n' \
    "$s" "$([ "$s" = x ] && echo 0 || echo 1)" "$s" "$s" "$s" > "$GD/tests/$s.test.sh"
done
git -C "$RG" add tests && git -C "$RG" commit -qm "x, the floor"
git -C "$RG/.worktrees/T1" add tests && git -C "$RG/.worktrees/T1" commit -qm "T1: seven suites"
ll_launch "$RG" T1 'n1 n2 n3 n4 n5 n6 n7'
printf 'floor: bash tests/x.test.sh\nbackground-pass: on\n' > "$RG/.bionic/config.yaml"; world_machine 64 65536 40 0.5
LL_MUTANT="$GT_FIX" LL_MUTANT_FN=_line_width_ask ll_drive "$RG" T1 "$WORLD_ROOT/g.out"; G_BG=$!
ll_wait_lines "$LL_SIG/g.log" 3 300 && touch "$LL_SIG/g-n1.go"
ll_wait_lines "$LL_SIG/g.log" 9 300
expect_eq "(g1) asked before the first start and again as n1 ended, it starts exactly each answer: 2, then 5 beside n2" \
  "ask 2|start|start|ask 5|start|start|start|start|start" "$(sed 's/^start n[1-7]$/start/' "$LL_SIG/g.log" | paste -sd'|' -)"
touch "$LL_SIG"/g-n[1-7].go
ll_wait_file "$WORLD_ROOT/g.out.rc" 600 || ll_kill_bg "$G_BG"; KG="$(ll_last_cand "$RG" T1)"
expect_eq "(g2) the row lands on its seven suites: exit 0, the branch at its candidate" "0 $KG" "$(cat "$WORLD_ROOT/g.out.rc" 2>/dev/null) $(ll_head "$RG")"
expect_false "(g3) x, which no brief names, never ran, though the project declares it its floor (read once the landing has ended)" grep -q '^start x$' "$LL_SIG/g.log"
( cd "$RG" && bash tests/x.test.sh >/dev/null )
expect_true "(g3) …while x run by hand logs its start (the control)" grep -q '^start x$' "$LL_SIG/g.log"
( unset LINE_WIDTH; _line_verdict_put "$(ll_plan "$RG")" T9 "$KG" z.test.sh absent - >/dev/null )
expect_eq "(g4) n1's verdict carries the gate's first answer as its width; one written with no answer asked carries -" "2 -" \
  "$(ll_field "$(ll_ev "$RG" verdict | grep -F '|suite=n1.test.sh|')" width) $(ll_field "$(ll_ev "$RG" verdict | grep -F '|suite=z.test.sh|')" width)"
world_machine 8 8192 40 0.5

section "§HOLDER: the landing runner asks the gate in its own shell, so the run's baseline holds what that shell had reaped"
# gate_ask writes cpu0= from `times` in the shell that runs it and gate_end subtracts it from the same shell's count, so an
# ask inside `$( )` baselines only the subshell's children: what the runner reaped before (a planted burn here) and the
# subshell's own scans are charged to the run. Another process holds the gate until the runner has printed that it waits.
HD="$WORLD_ROOT/holder"; mkdir -p "$HD"
(
  export BIONIC_GATE_DIR="$HD/gate" BIONIC_GATE_POLL=0.3; bionic_need gate.sh gate_ask || exit 1
  bash -c '. "$1/payload/scripts/lib/gate.sh"; id="$(gate_ask whole blocker)"; i=0
    while [ "$i" -lt 600 ] && ! grep -qF "waits for its turn and room" "$2" 2>/dev/null; do sleep 0.1; i=$((i + 1)); done
    gate_end "$id" 0' _ "$REPO" "$HD/err" >/dev/null 2>&1 &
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
# fails-when: a check learns of a head moved under its pass only at the publish, after every suite has run.
# T1 changes shared.txt's first line and plants a and b, each noting the commit it runs at and waiting for its go file. The
# fixture gate grants one run at a time, so b starts only once a has ended; T2 lands while a runs.
XW_GATE='s|_gate_width "\$1"|{ _G_WHOLE=0 _G_LWAIT=0; echo "1 - 0"; }|'
xw_world() {  # <name> -> root
  local r
  r="$(ll_world)" || return 1
  printf 'first\nsecond\nthird\nfourth\nlast\n' > "$r/shared.txt" && git -C "$r" add shared.txt && git -C "$r" commit -qm "a file T1 changes" \
    && git -C "$r/.worktrees/T1" merge -q --no-edit wave/x && git -C "$r/.worktrees/T2" merge -q --no-edit wave/x || return 1
  printf 'first, by T1\nsecond\nthird\nfourth\nlast\n' > "$r/.worktrees/T1/shared.txt" && git -C "$r/.worktrees/T1" commit -qam "T1: the first line" \
    && ll_commit_suite "$r" T1 a "$(ll_block_body "$1-a" a green)" && ll_commit_suite "$r" T1 b "$(ll_block_body "$1-b" b green)" \
    && ll_launch "$r" T1 'a.test.sh b.test.sh' && printf '%s' "$r"
}
xw_drive() {  # <root> <name> <file> <text> -> T1's ready driven to its answer; T2, writing <text> to <file>, lands while a runs
  local t="$1/.worktrees/T2" c m="$XW_GATE" at="$LL_SIG/$2-a.runs"
  # XW_HOLD holds the pass at its first ask, once the candidate stands and before any run starts, and runs the pass under
  # `set -u` as spawn-worktree.sh does, so a result handed back with a variable unset is met here as there.
  if [ -n "${XW_HOLD:-}" ]; then
    at="$LL_SIG/$2.asked"; m="$m;\$s|\$|;set -u|"
    m="$m;s|local n rc w;|local n rc w; if [ ! -e \"\$LL_SIG/$2.hold\" ]; then echo held >> \"\$LL_SIG/$2.asked\"; while [ ! -e \"\$LL_SIG/$2.hold\" ]; do sleep 0.1; done; fi;|"
  fi
  LL_MUTANT="$m" LL_MUTANT_FN=_line_width_ask ll_drive "$1" T1 "$WORLD_ROOT/$2.out"; XW_BG=$!
  ll_wait_lines "$at" 1 300 || { no "($2-pre) the pass reaches its mark" "nothing at $at within 30 s"; return 1; }
  printf '%s\n' "$4" > "$t/$3" && git -C "$t" add "$3" && git -C "$t" commit -qm "T2: writes $3" && c="$(git -C "$t" rev-parse HEAD)" && ll_ready "$1" T2 - >/dev/null \
    && ( cd "$1" && bash "$SPAWN" check "$(ll_plan "$1")" T2 ) > "$WORLD_ROOT/$2-T2.out" 2>&1
  XW_MOVED="$(ll_head "$1")"
  [ "$(git -C "$1" rev-parse -q --verify "$XW_MOVED^2" 2>/dev/null)" = "$c" ] \
    || { no "($2-pre) T2 lands while a runs" "the head $XW_MOVED is no landing of T2; its check said: $(tr '\n' ' ' < "$WORLD_ROOT/$2-T2.out")"; return 1; }
  touch "$LL_SIG/$2-a.go" "$LL_SIG/$2-b.go" "$LL_SIG/$2.hold"
  ll_wait_file "$WORLD_ROOT/$2.out.rc" 600 || ll_kill_bg "$XW_BG" "$1"
}
xw_runs() { printf '%s %s' "$(ll_lines "$LL_SIG/$1-a.runs")" "$(ll_lines "$LL_SIG/$1-b.runs")"; }   # <name> -> how often a and b ran
xw_verdicts() { printf '%s %s' "$(ll_ev "$1" verdict | grep -c '|suite=a.test.sh|')" "$(ll_ev "$1" verdict | grep -c '|suite=b.test.sh|')"; }
xw_conflict() {  # <cell> <root> <name>
  expect_eq "($1) a head moved into a conflict while a ran: returned (exit 1) before b starts; a ran once, b never" "1 1 0" \
    "$(cat "$WORLD_ROOT/$3.out.rc" 2>/dev/null) $(xw_runs "$3")"
  expect_contains "($1) …printing CONFLICT and the file" "CONFLICT T1 T1.txt" "$(cat "$WORLD_ROOT/$3.out" 2>/dev/null)"
  expect_regex "($1) …returned why=conflict, naming it" "^run/v1\\|ev=returned\\|row=T1\\|why=conflict\\|detail=T1.txt\\|" "$(ll_ev "$2" returned)"
  expect_eq "($1) …a's verdict written, and none for b" "1 0" "$(xw_verdicts "$2")"
  expect_eq "($1) …nothing published: the head is T2's landing" "$XW_MOVED" "$(ll_head "$2")"
}
RW="$(xw_world xw1)"; xw_drive "$RW" xw1 T1.txt "the head's own T1"; xw_conflict xw1 "$RW" xw1
RW2="$(xw_world xw2)"; xw_drive "$RW2" xw2 shared.txt "$(printf 'first\nsecond\nthird\nfourth\nlast, by the head')"
KW1="$(ll_nth_cand "$RW2" T1 1)"; KW2="$(ll_nth_cand "$RW2" T1 2)"
expect_eq "(xw2) a head moved by a path the change shares, merging clean: the pass stops before b and lands rebuilt on that head" \
  "0 $KW2 $XW_MOVED" "$(cat "$WORLD_ROOT/xw2.out.rc" 2>/dev/null) $(ll_head "$RW2") $(git -C "$RW2" rev-parse -q --verify "$KW2^1" 2>/dev/null)"
expect_eq "(xw2) …a ran at both candidates, b at the second alone" "$KW1 $KW2|$KW2" \
  "$(paste -sd' ' - < "$LL_SIG/xw2-a.runs" 2>/dev/null)|$(paste -sd' ' - < "$LL_SIG/xw2-b.runs" 2>/dev/null)"
expect_eq "(xw2) …the second candidate names the shared path as its cause" "shared shared.txt" \
  "$(ll_field "$(ll_ev "$RW2" candidate | grep -F "|commit=$KW2|")" cause) $(ll_field "$(ll_ev "$RW2" candidate | grep -F "|commit=$KW2|")" paths)"
RW3="$(xw_world xw3)"; xw_drive "$RW3" xw3 other.txt "a file T1 does not change"
KW3="$(ll_nth_cand "$RW3" T1 1)"; KW3N="$(ll_last_cand "$RW3" T1)"
expect_eq "(xw3) a head moved by a path the change does not share: the pass goes on, b runs at the first candidate, and it lands" \
  "0 1 1 $KW3 $KW3N" "$(cat "$WORLD_ROOT/xw3.out.rc" 2>/dev/null) $(xw_runs xw3) $(cat "$LL_SIG/xw3-b.runs" 2>/dev/null) $(ll_head "$RW3")"
expect_eq "(xw3) …b's green carried to the candidate rebuilt at the publish" "green $KW3" \
  "$(ll_field "$(ll_ev "$RW3" verdict | grep -F "|commit=$KW3N|suite=b.test.sh|")" result) $(ll_field "$(ll_ev "$RW3" verdict | grep -F "|commit=$KW3N|suite=b.test.sh|")" carried)"
RW5="$(xw_world xw5)"; XW_HOLD=1 xw_drive "$RW5" xw5 shared.txt "$(printf 'first\nsecond\nthird\nfourth\nlast, by the head')"
KW52="$(ll_nth_cand "$RW5" T1 2)"; : "${KW52:=no second candidate}"
expect_eq "(xw5) a head moved by a path the change shares, after the candidate stands and before any run starts: the pass stops, the row lands rebuilt on that head" \
  "0 $KW52 $XW_MOVED" "$(cat "$WORLD_ROOT/xw5.out.rc" 2>/dev/null) $(ll_head "$RW5") $(git -C "$RW5" rev-parse -q --verify "$KW52^1" 2>/dev/null)"
expect_eq "(xw5) …a and b each ran once, at the rebuilt candidate alone" "$KW52|$KW52" \
  "$(paste -sd' ' - < "$LL_SIG/xw5-a.runs" 2>/dev/null)|$(paste -sd' ' - < "$LL_SIG/xw5-b.runs" 2>/dev/null)"
expect_eq "(xw5) …the rebuilt candidate names the shared path as its cause" "shared shared.txt" \
  "$(ll_field "$(ll_ev "$RW5" candidate | grep -F "|commit=$KW52|")" cause) $(ll_field "$(ll_ev "$RW5" candidate | grep -F "|commit=$KW52|")" paths)"
expect_eq "(xw5) …no check died on an unset variable" "" "$(grep -rhF 'unbound variable' "$RW5/.bionic" "$WORLD_ROOT/xw5.out" 2>/dev/null | sort -u)"
# A git with no `merge-tree --write-tree` refuses it as an older git does, and the check merges in a landing tree instead.
XW_GIT="$WORLD_ROOT/git-old"; mkdir -p "$XW_GIT"
printf '#!/bin/bash\nfor a in "$@"; do [ "$a" != merge-tree ] || { echo asked >> "%s/git-old.log"; echo "usage: git merge-tree <base-tree> <b1> <b2>" >&2; exit 129; }; done\nexec %q "$@"\n' \
  "$LL_SIG" "$(command -v git)" > "$XW_GIT/git" && chmod +x "$XW_GIT/git"
expect_eq "(xw4-pre) the planted git refuses merge-tree (rc 129) and runs any other command" "129 0" \
  "$(PATH="$XW_GIT:$PATH" git merge-tree --write-tree a b >/dev/null 2>&1; echo $?) $(PATH="$XW_GIT:$PATH" git -C "$REPO" rev-parse -q --verify HEAD >/dev/null; echo $?)"
: > "$LL_SIG/git-old.log"
RW4="$(xw_world xw4)"; PATH="$XW_GIT:$PATH" xw_drive "$RW4" xw4 T1.txt "the head's own T1"
xw_conflict xw4 "$RW4" xw4
expect_true "(xw4) …the check asked the planted git for merge-tree" test -s "$LL_SIG/git-old.log"
ll_order() { LOG_AT="$2" bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_order_event "${@:2}"' _ "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "${@:3}"; }
RO="$(ll_rworld)"; HO="$(ll_head "$RO")"
ll_order "$RO" 2026-10-20T00:00:00Z given "no suites, I said"; ll_verb "$RO" T1
expect_eq "(x5) an order standing: ready exits 1" "1" "$LL_RC"
expect_contains "(x5) …printing the user's words" 'the user'"'"'s order stands: "no suites, I said"' "$LL_OUT"
expect_eq "(x5) …no suite started and the row is returned for the order" "0 $HO order" "$(ll_ev "$RO" verdict | wc -l | tr -d ' ') $(ll_head "$RO") $(ll_field "$(ll_ev "$RO" returned)" why)"
ll_order "$RO" 2026-10-20T00:01:00Z lifted "go on"; ll_verb "$RO" T1
expect_eq "(x6) once lifted, the same ready runs the suite and lands (exit 0, a green verdict)" "0 green" "$LL_RC $(ll_field "$(ll_ev "$RO" verdict)" result)"
dd_world() {  # <T1's a> -> a world whose head fails one line of a, T1 on that head
  local r; r="$(ll_world)"
  ( cd "$r" && world_suite a red >/dev/null ) && git -C "$r" commit -qam "a fails one line"
  git -C "$r/.worktrees/T1" merge -q --no-edit wave/x && ll_commit_suite "$r" T1 a "$1" && ll_launch "$r" T1 a.test.sh && printf '%s' "$r"
}
RD="$(dd_world 'echo "PASS: a ran"; if then')"; HD="$(ll_head "$RD")"; ll_verb "$RD" T1
expect_eq "(dd1) a dies on a head failing one line of it: no verdict twice, stalled, never standing, nothing lands" \
  "70 none none 1 0 $HD" "$LL_RC $(ll_results "$RD" T1 "$(ll_last_cand "$RD" T1)") $(ll_ev "$RD" stalled | grep -c .) $(ll_ev "$RD" standing | grep -c .) $(ll_head "$RD")"
RD="$(dd_world 'echo "FAIL: a planted red"; echo "a.test.sh: 0/1 passed, 1 failed"; exit 1')"; ll_verb "$RD" T1
expect_eq "(dd2) a finishes with the head's one failing line: standing, it lands" "0 1" \
  "$LL_RC $(ll_ev "$RD" standing | grep -c 'suite=a.test.sh')"

section "§CHANGED: a landing runs the suites its change adds or changes, read off its candidate (AC-3.1, AC-3.2)"
# fails-when: the check runs a list older than the change, or a no-suite landing is silent.
ch_row() {  # <world> [<roster field>] -> T1's launch line, naming the suites a list written before the change would
  printf '%s|row=T1%s\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$1")")" \
    "${2:+|$2}" >> "$1/.bionic/tmp/roster-$WORLD_SID.state"
}
ch_world() {  # -> a world whose T1 launch line names b.test.sh, and whose T1 commit changes a and adds c
  local r t
  r="$(ll_world)" || return 1; t="$r/.worktrees/T1"
  ch_row "$r" suites_allowed=b.test.sh
  printf '# a second look\n' >> "$t/tests/a.test.sh"
  ( cd "$t" && world_suite c green >/dev/null ) && git -C "$t" add tests && git -C "$t" commit -qm "T1: a changed, c added" \
    && printf '%s' "$r"
}
ns_world() {  # -> a world whose T1 commit changes lib/x.sh alone
  local r t
  r="$(ll_world)" || return 1; t="$r/.worktrees/T1"
  ch_row "$r"
  mkdir -p "$t/lib" && printf 'x=1\n' > "$t/lib/x.sh" && git -C "$t" add lib && git -C "$t" commit -qm "T1: lib/x.sh" \
    && printf '%s' "$r"
}
ch_verdicts() { ll_ev "$1" verdict | sed 's/.*|suite=\([^|]*\)|result=\([^|]*\)|.*/\1:\2/' | LC_ALL=C sort | paste -sd' ' -; }
ch_landed() { printf '%s\n' "$1" | grep '^landed ' | tail -1; }
RCH="$(ch_world)"
expect_nonempty "(fixture) the changed world was made" "$RCH"
ll_verb "$RCH" T1; KCH="$(ll_last_cand "$RCH" T1)"
expect_eq "(ch1) the candidate's suites are a.test.sh,c.test.sh: verdicts for both, none for b.test.sh" \
  "0|a.test.sh,c.test.sh|a.test.sh:green c.test.sh:green" \
  "$LL_RC|$(ll_field "$(ll_ev "$RCH" candidate | tail -1)" suites)|$(ch_verdicts "$RCH")"
expect_eq "(ch2) …published with that list, and the landed line names both" \
  "a.test.sh,c.test.sh|landed T1 $KCH on a.test.sh, c.test.sh — owed: stop wx-T1" \
  "$(ll_field "$(ll_ev "$RCH" published)" suites)|$(ch_landed "$LL_OUT")"
anchor fn payload/scripts/lib/line.sh '"$sui" "$debt"' _line_check_carry '"b.test.sh" "$debt"'
RCHM="$(ch_world)"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_check_carry ll_drive "$RCHM" T1 "$WORLD_ROOT/ch1m.out"; CH_BG=$!
ll_wait_file "$WORLD_ROOT/ch1m.out.rc" 1200 || ll_kill_bg "$CH_BG" "$RCHM"
expect_eq "(ch1m) MUTANT the check runs the launch line's list: it runs b.test.sh alone, so (ch1) can fail" \
  "b.test.sh:green" "$(ch_verdicts "$RCHM")"
RNS="$(ns_world)"
expect_nonempty "(fixture) the lib-only world was made" "$RNS"
ll_verb "$RNS" T1; KNS="$(ll_field "$(ll_ev "$RNS" published)" commit)"
expect_nonempty "(ns1-pre) T1 was published" "$KNS"
expect_eq "(ns1) landed on the quick checks alone: published suites=none and the landed line says no suite ran" \
  "0|none|none||landed T1 $KNS on the quick checks alone: its change adds or changes no suite — owed: stop wx-T1" \
  "$LL_RC|$(ll_field "$(ll_ev "$RNS" candidate | tail -1)" suites)|$(ll_field "$(ll_ev "$RNS" published)" suites)|$(ch_verdicts "$RNS")|$(ch_landed "$LL_OUT")"
anchor fn payload/scripts/lib/line.sh 'on the quick checks alone: its change adds or changes no suite' line_quick_words ''
RNSM="$(ns_world)"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=line_quick_words ll_drive "$RNSM" T1 "$WORLD_ROOT/ns1m.out"; NS_BG=$!
ll_wait_file "$WORLD_ROOT/ns1m.out.rc" 1200 || ll_kill_bg "$NS_BG" "$RNSM"
KNSM="$(ll_field "$(ll_ev "$RNSM" published)" commit)"
expect_nonempty "(ns1m-pre) the mutant still lands T1" "$KNSM"
expect_eq "(ns1m) MUTANT the landed line without the no-suite words: it says nothing of the suites, so (ns1) can fail" \
  "landed T1 $KNSM  — owed: stop wx-T1" "$(ch_landed "$(cat "$WORLD_ROOT/ns1m.out" 2>/dev/null)")"
RNS2="$(ns_world)"; TNS2="$RNS2/.worktrees/T1"
mkdir -p "$TNS2/tests/lib" && printf '# the wave-40 run said so\n' > "$TNS2/tests/lib/cited.sh" \
  && git -C "$TNS2" add tests && git -C "$TNS2" commit -qm "T1: a helper whose comment cites the run"
HNS2="$(ll_head "$RNS2")"; ll_verb "$RNS2" T1
expect_eq "(ns2) a lint hit in the same row still returns it: why=lint, no suite run, nothing published" \
  "lint|none||0|$HNS2" \
  "$(ll_field "$(ll_ev "$RNS2" returned)" why)|$(ll_field "$(ll_ev "$RNS2" candidate | tail -1)" suites)|$(ch_verdicts "$RNS2")|$(ll_ev "$RNS2" published | grep -c . || :)|$(ll_head "$RNS2")"
RCS="$(ll_world)"; TCS="$RCS/.worktrees/T1"; HCS="$(git -C "$TCS" rev-parse HEAD)"
mkdir -p "$TCS/tests/lib" "$TCS/tests/deep"
printf '# a second look\n' >> "$TCS/tests/a.test.sh"; printf 'x\n' > "$TCS/tests/lib/h.sh"; printf 'x\n' > "$TCS/tests/deep/d.test.sh"
git -C "$TCS" rm -q tests/b.test.sh && git -C "$TCS" add tests && git -C "$TCS" commit -qm "T1: a changed, b deleted, a helper and a nested file"
CS1="$(line_change_suites "$RCS" "$HCS" "$(git -C "$TCS" rev-parse HEAD)")"; CS1R=$?
expect_eq "(cs1) a deleted suite, a helper and a file below tests/ are no suite of the change; a changed one is" "a.test.sh 0" "$CS1 $CS1R"
CS2="$(line_change_suites "$RCS" "$(ll_head "$RCS")" "$HCS")"; CS2R=$?
expect_eq "(cs2) a change of no suite prints none" "none 0" "$CS2 $CS2R"
expect_eq "(cs3) a commit git cannot read: exit 1, nothing printed" "|1" "$(line_change_suites "$RCS" "$HCS" 0000000000000000000000000000000000000000; printf '|%s' $?)"
section "§NO-SUITE-DRIVE: a task naming no shell suite goes from start to its landed line with no edit by hand (AC-1.3)"
# fails-when: a step of the drive needs the plan or the brief edited by hand, or the landed line says a suite ran.
nd_world() {  # -> a world whose approved plan holds T3, a library row naming no suite, not yet started
  local r p
  r="$(ll_world)" || return 1; p="$(ll_plan "$r")"
  printf '| T3 | 4 | build | A library file. It names no suite. · complexity: standard | — | 10 | REQ-1 | lib/x.sh, record/wave-x/T3.md | — |\n' >> "$p" \
    && seal_fixture "$p" "$(ll_log "$r")" && printf '%s' "$r"
}
RND="$(nd_world)"; PND="$(ll_plan "$RND")"
expect_nonempty "(nd0) the world holds the unstarted row T3" "$RND"
cksum < "$PND" > "$WORLD_ROOT/nd.plan.sum"
ND_OUT="$( cd "$RND" && env CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" start T3 2>&1 )"; ND_RC=$?
ND_BRIEF="$(ls "$RND"/.bionic/docs/record/wave-x/briefs/*.md 2>/dev/null | head -1)"
ND_CALL="$(printf '%s\n' "$ND_OUT" | sed -n 's/^.*start — dispatch: //p' | head -1)"
ND_NAME="$(printf '%s' "$ND_CALL" | jq -r '.name // empty' 2>/dev/null)"
ND_TREE="$(printf '%s' "$ND_CALL" | jq -r '.prompt // empty' 2>/dev/null | sed -n 's/^.*Your tree is \([^,]*\), branch.*$/\1/p')"
expect_eq "(nd1) start T3 exits 0 and prints the call for a dispatch with a tree" "0|1|1" \
  "$ND_RC|$([ -n "$ND_NAME" ] && echo 1)|$([ -d "$ND_TREE" ] && echo 1)"
expect_eq "(nd2) …its brief says Suites: none and holds no slot for the orchestrator" "Suites: none|0" \
  "$(grep -h '^Suites:' "$ND_BRIEF" 2>/dev/null)|$(grep -c '<ORCHESTRATOR' "$ND_BRIEF" 2>/dev/null)"
cksum < "$ND_BRIEF" > "$WORLD_ROOT/nd.brief.sum"
printf '%s|row=T3\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name="$ND_NAME" agent_id=b00T3 plan="$PND")" \
  >> "$RND/.bionic/tmp/roster-$WORLD_SID.state"
mkdir -p "$ND_TREE/lib" && printf 'x=1\n' > "$ND_TREE/lib/x.sh" && git -C "$ND_TREE" add lib && git -C "$ND_TREE" commit -qm "T3: lib/x.sh"
printf 'ready\n' >> "$(world_verbs)"
ND_FROM="$(ll_drain_at "$RND")"
LL_READY="$( cd "$ND_TREE" && bash "$SPAWN" ready 2>&1 )"; LL_READY_RC=$?
ll_answer "$RND" T3 "$ND_FROM"
KND="$(ll_field "$(ll_ev "$RND" published)" commit)"
expect_nonempty "(nd3) T3 was published" "$KND"
expect_eq "(nd4) the landed line says the quick checks alone ran, and no suite verdict was written" \
  "0|none|landed T3 $KND on the quick checks alone: its change adds or changes no suite — owed: stop $ND_NAME|" \
  "$LL_RC|$(ll_field "$(ll_ev "$RND" published)" suites)|$(ch_landed "$LL_OUT")|$(ch_verdicts "$RND")"
expect_eq "(nd5) the plan and the brief are the bytes the tool wrote: no edit by hand between start and landing" "same|same" \
  "$(cksum < "$PND" | cmp -s - "$WORLD_ROOT/nd.plan.sum" && echo same)|$(cksum < "$ND_BRIEF" | cmp -s - "$WORLD_ROOT/nd.brief.sum" && echo same)"

section "§QUICK-WORDS: with no landing command, the landed line and the tick say one sentence, held in one place (AC-4.1)"
# fails-when: a missing setting returns the row, or a surface keeps a copy of the words of its own. The dispatch wall's
# match of the tick's line reads the same function: tests/dispatch-preflight-3.test.sh mg-land.b.
RQW="$(ns_world)"
qw_tick() { ( cd "$RQW" && env -u CLAUDECODE CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick 2>&1 ); }
qw_tick >/dev/null
ll_verb "$RQW" T1; KQW="$(ll_field "$(ll_ev "$RQW" published)" commit)"
expect_nonempty "(qw0-pre) with no landing-command: T1 lands" "$KQW"
expect_eq "(qw1) the landed line and the tick's LANDED line carry the one sentence" \
  "landed T1 $KQW $(line_quick_words) — owed: stop wx-T1|poker: LANDED T1 $KQW — $(line_quick_words)" \
  "$(ch_landed "$LL_OUT")|$(qw_tick | grep "^poker: LANDED T1 ")"
expect_eq "(qw2) the sentence's words stand in one file of the code, on one line" "payload/scripts/lib/line.sh:1" \
  "$(cd "$REPO" && /usr/bin/grep -rcF 'quick checks alone' hooks payload/scripts | /usr/bin/grep -v ':0$')"

section "§SAME-RED: a red stands only when it fails at least one line and every one fails at the head too (AC-2.1)"
# fails-when: a red with no FAIL line on either side reads the same red as the head's and lands standing (sr1, sr1m); a
# red whose failing lines are a part of the head's is called the row's (sr2); lines are not counted one for one (sr3).
sr_world() {  # <head's a> <T1's a> -> a world whose head runs the first body as a, T1 on that head running the second
  local r; r="$(ll_world)" || return 1
  printf '#!/bin/bash\n%s\n' "$1" > "$r/tests/a.test.sh" && git -C "$r" commit -qam "a as planted at the head" \
    && git -C "$r/.worktrees/T1" merge -q --no-edit wave/x && ll_commit_suite "$r" T1 a "$2" && ll_launch "$r" T1 a.test.sh \
    && printf '%s' "$r"
}
sr_seen() {  # <root> -> `<rc> <T1's verdicts> <standing lines> <published lines> <head>`
  printf '%s %s %s %s %s' "$LL_RC" "$(ll_results "$1" T1 "$(ll_last_cand "$1" T1)")" "$(ll_ev "$1" standing | grep -c .)" \
    "$(ll_ev "$1" published | grep -c .)" "$(ll_head "$1")"
}
SR_HEAD='echo "a died at the head"; echo "a.test.sh: 0/0 passed, 0 failed"; exit 1'
SR_ROW='echo "a died on the row"; echo "a.test.sh: 0/0 passed, 0 failed"; exit 1'
RS="$(sr_world "$SR_HEAD" "$SR_ROW")"; HS="$(ll_head "$RS")"; ll_verb "$RS" T1
expect_eq "(sr1) no FAIL line on either side: the row comes back, no ev=standing, nothing published" "1 red red 0 0 $HS red" \
  "$(sr_seen "$RS") $(ll_field "$(ll_ev "$RS" returned)" why)"
RS="$(sr_world "$SR_HEAD" "$SR_ROW")"
anchor fn payload/scripts/lib/line.sh 'END { exit !(n > 0 && x == 0) }' _line_same_red 'END { exit !(x == 0) }'
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_same_red ll_drive "$RS" T1 "$WORLD_ROOT/sr1m.out"; wait "$!"
LL_RC="$(cat "$WORLD_ROOT/sr1m.out.rc" 2>/dev/null)"
expect_eq "(sr1m) MUTANT _line_same_red without its non-empty test: two empty sets read the same, so the row lands standing (sr1 can fail)" \
  "0 red 1 1 $(ll_last_cand "$RS" T1)" "$(sr_seen "$RS")"
RS="$(sr_world 'echo "FAIL: one"; echo "FAIL: two"; echo "a.test.sh: 0/2 passed, 2 failed"; exit 1' \
  'echo "FAIL: two"; echo "a.test.sh: 1/2 passed, 1 failed"; exit 1')"; ll_verb "$RS" T1
expect_eq "(sr2) a red whose one failing line is one of the head's two: standing, it lands" "0 red 1 1 $(ll_last_cand "$RS" T1)" "$(sr_seen "$RS")"
printf 'FAIL: x\n' > "$WORLD_ROOT/sr-one.log"; printf '  FAIL: x\nFAIL: x  \n' > "$WORLD_ROOT/sr-two.log"
sr_same() { if _line_same_red "$1" "$2" > "$WORLD_ROOT/sr.out"; then printf 'same'; else printf 'new'; fi; printf '[%s]' "$(cat "$WORLD_ROOT/sr.out")"; }
expect_eq "(sr3) counted one for one: a line failed twice against once is new, once against twice the same, each printing nothing" \
  "new[] same[]" "$(sr_same "$WORLD_ROOT/sr-two.log" "$WORLD_ROOT/sr-one.log") $(sr_same "$WORLD_ROOT/sr-one.log" "$WORLD_ROOT/sr-two.log")"

section "§END: a run has ended only on its own suite's end line, or the runner's row for it and the runner's Gating line (AC-2.2)"
# fails-when: another suite's end line ends the run, so a row that dies after printing it is judged (en1, en1m); the
# runner's row and Gating line do not end a run through tests/run.sh, or end it for a suite the row does not name (en2).
RE="$(dd_world 'echo "b.test.sh: 3/3 passed, 0 failed"; exit 1')"; HE="$(ll_head "$RE")"; ll_verb "$RE" T1
expect_eq "(en1) another suite's end line is no end: the verdict is none, the row stalls on its second run, never green or red" \
  "70 none none 1 0 $HE" "$LL_RC $(ll_results "$RE" T1 "$(ll_last_cand "$RE" T1)") $(ll_ev "$RE" stalled | grep -c .) $(ll_ev "$RE" standing | grep -c .) $(ll_head "$RE")"
RE="$(dd_world 'echo "b.test.sh: 3/3 passed, 0 failed"; exit 1')"; HE="$(ll_head "$RE")"
anchor fn payload/scripts/lib/line.sh 'index($0, s ": ") == 1 && substr($0, length(s) + 3)' _line_ended '$0 ~ /^[^ ]+: / && substr($0, index($0, ": ") + 2)'
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_ended ll_drive "$RE" T1 "$WORLD_ROOT/en1m.out"; wait "$!"
expect_eq "(en1m) MUTANT the end line not anchored to the suite's own name: the row is judged red twice and returned (en1 can fail)" \
  "1 red red $HE" "$(cat "$WORLD_ROOT/en1m.out.rc" 2>/dev/null) $(ll_results "$RE" T1 "$(ll_last_cand "$RE" T1)") $(ll_head "$RE")"
en_door() {  # <suite on the runner's row> <its mark> <gating line> -> a log as tests/run.sh --only writes one
  printf 'Gating suites:\n  %-36s %s\n──────────────\n%s\nenv: os=darwin\n' "$1" "$2" "$3" > "$WORLD_ROOT/en-door.log"
  printf '%s' "$WORLD_ROOT/en-door.log"
}
expect_eq "(en2) through the runner: its row for a.test.sh and its Gating line end a's run, green on rc 0 and red on rc 1" "green red" \
  "$(_line_verdict 0 "$(en_door a.test.sh '✓ PASS' 'Gating: 1 passed, 0 failed')" a.test.sh) $(_line_verdict 1 "$(en_door a.test.sh '✗ FAIL' 'Gating: 0 passed, 1 failed')" a.test.sh)"
expect_eq "(en2) …the same log with b.test.sh on the row, or a's row with no Gating line after it, is no end of a's run" "none none" \
  "$(_line_verdict 0 "$(en_door b.test.sh '✓ PASS' 'Gating: 1 passed, 0 failed')" a.test.sh) $(_line_verdict 0 "$(en_door a.test.sh '✓ PASS' 'All gating suites green')" a.test.sh)"
printf 'a.test.sh: 2/3 passed, 1 failed  sections=1 setup=0\n' > "$WORLD_ROOT/en-own.log"
expect_eq "(en2) …a suite's own end line ends it; the same line read for b.test.sh does not" "red none" \
  "$(_line_verdict 1 "$WORLD_ROOT/en-own.log" a.test.sh) $(_line_verdict 1 "$WORLD_ROOT/en-own.log" b.test.sh)"

section "§CHECK: a row's check proves and publishes that row alone, and any failure returns that row alone (AC-24.3)"
# fails-when: `check` is no verb (ck1); the check carries every open entry (ck2); a refusal returns every open entry
# (ck3); the check takes no lock, so a second runs beside a live one (ck4); a check's verdict carries no tree= (ck5).
# The driver runs the check in the foreground; entries are written by `ll_ready` with no carrier (`-`).
ll_check() { LL_OUT="$( cd "$1" && bash "$SPAWN" check "$(ll_plan "$1")" "$2" 2>&1 )"; LL_RC=$?; }   # <root> <row>
ck_states() { ll_ev "$1" check | awk -F'|' "$_LINE_FIELDS_AWK"'{ w = line_kv("why"); printf "%s%s:%s:%s", s, line_kv("state"), line_kv("row"), (w == "" ? line_kv("commit") : w); s = " " }'; }
ck_returned() { ll_ev "$1" returned | awk -F'|' "$_LINE_FIELDS_AWK"'{ printf "%s%s:%s", s, line_kv("row"), line_kv("why"); s = " " }'; }
ck_gone() { ! kill -0 "$1" 2>/dev/null; }
ck_cands() { ll_ev "$1" candidate | awk -F'|' "$_LINE_FIELDS_AWK"'{ printf "%s%s", s, line_kv("row"); s = " " }'; }
RK="$(ll_rworld)"; HK="$(ll_head "$RK")"; TK1="$(git -C "$RK/.worktrees/T1" rev-parse HEAD)"
ll_ready "$RK" T1 - >/dev/null
ll_check "$RK" T1
KK="$(ll_last_cand "$RK" T1)"
expect_nonempty "(ck1-pre) the check built T1's candidate" "$KK"
expect_eq "(ck1) one row green publishes: exit 0, the branch at its candidate, whose first parent is the head it began on" \
  "0 $KK $HK" "$LL_RC $(ll_head "$RK") $(git -C "$RK" rev-parse "${KK}^1" 2>/dev/null)"
[ "$LL_RC" = 0 ] || printf 'DIAG (ck1) the check said: %s\n' "$(printf '%s\n' "$LL_OUT" | tr '\n' ' ')"
expect_eq "(ck1) …its check began on the row's commit and stopped published" "start:T1:$TK1 stop:T1:published" "$(ck_states "$RK")"
expect_eq "(ck1) …its words framed: carry first, carried rc=0 last" "carry T1 $TK1|carried T1 rc=0" \
  "$(printf '%s\n' "$LL_OUT" | head -1)|$(printf '%s\n' "$LL_OUT" | tail -1)"
expect_eq "(ck5) its verdict carries tree=, the candidate's tree" "green $(git -C "$RK" rev-parse "${KK}^{tree}")" \
  "$(ll_field "$(ll_ev "$RK" verdict | grep -F '|suite=a.test.sh|')" result) $(ll_field "$(ll_ev "$RK" verdict | grep -F '|suite=a.test.sh|')" tree)"
ck_kinds() { ll_all "$1" | awk -F'|' "$_LINE_FIELDS_AWK"'{ e = line_ev() } index(" ready candidate verdict published batch drain carry ", " " e " ") && !s[e]++ { print e }' | LC_ALL=C sort | paste -sd' ' -; }
expect_eq "(ck6) the landing wrote its ready, candidate, verdict and published lines, and no batch, drain or carry line" \
  "candidate published ready verdict" "$(ck_kinds "$RK")"
LL_OUT="$( cd "$RK" && bash "$SPAWN" drain "$(ll_plan "$RK")" 2>&1 )"; LL_RC=$?
expect_eq "(ck7) drain is no verb: refused unknown-verb (exit 2), and the log still holds no drain line" "2 1 candidate published ready verdict" \
  "$LL_RC $(printf '%s\n' "$LL_OUT" | grep -c 'reason=unknown-verb') $(ck_kinds "$RK")"
# T1's carrier is gone, the check must leave it alone.
RK2="$(ll_rworld)"; HK2="$(ll_head "$RK2")"
ll_ready "$RK2" T1 "$(ll_dead)" >/dev/null; ll_ready "$RK2" T2 - b.test.sh >/dev/null
ll_check "$RK2" T2
KK2="$(ll_last_cand "$RK2" T2)"
expect_eq "(ck2) with two rows open, the check of the second runs alone and publishes: exit 0, the branch at its candidate on the head" \
  "0 $KK2 $HK2" "$LL_RC $(ll_head "$RK2") $(git -C "$RK2" rev-parse "${KK2}^1" 2>/dev/null)"
expect_eq "(ck2) …T2 alone was built and checked" "T2|start:T2 stop:T2" "$(ck_cands "$RK2")|$(ck_states "$RK2" | awk '{ for (i = 1; i <= NF; i++) { split($i, a, ":"); printf "%s%s:%s", (i > 1 ? " " : ""), a[1], a[2] } }')"
expect_eq "(ck2) …and T1 stays open with no candidate" "T1 -" "$(line_state "$(ll_plan "$RK2")" | awk -F'\t' '{ print $1, $6 }')"
RK3="$(ll_rworld)"; HK3="$(ll_head "$RK3")"
printf 'echo "release-check: planted failure"; exit 1\n' > "$RK3/chk.sh"; printf 'release-check: bash chk.sh\n' >> "$RK3/.bionic/config.yaml"
git -C "$RK3" add chk.sh && git -C "$RK3" commit -qm "a release check that fails"; HK3="$(ll_head "$RK3")"
ll_ready "$RK3" T1 - >/dev/null; ll_ready "$RK3" T2 - b.test.sh >/dev/null
ll_check "$RK3" T1
expect_eq "(ck3) a row whose release judgment fails is returned refused, and the other open row is not: exit 2, the head unmoved" \
  "2 T1:refused $HK3" "$LL_RC $(ck_returned "$RK3") $(ll_head "$RK3")"
expect_contains "(ck3) …saying the check's refusal" "check-failed why=release-check" "$LL_OUT"
expect_eq "(ck3) …T2 still open, and T1's check stopped returned" "T2|stop:T1:returned" \
  "$(line_state "$(ll_plan "$RK3")" | cut -f1 | paste -sd' ' -)|$(ck_states "$RK3" | awk '{ print $NF }')"
RK4="$(ll_rworld)"; HK4="$(ll_head "$RK4")"; DK4="$RK4/.bionic/docs/record/wave-x"
ll_ready "$RK4" T1 - >/dev/null; TK4="$(git -C "$RK4/.worktrees/T1" rev-parse HEAD)"
CK4="$(ll_carrier)"
_slots_take_one "$DK4" "$DK4/check-T1.lock" "${CK4%%:*}" check && printf '%s\n' "$CK4" > "$DK4/check-T1.lock/holder"
expect_true "(ck4-pre) a live process holds T1's check lock" _line_held_live "$DK4/check-T1.lock"
ll_check "$RK4" T1
expect_eq "(ck4) a second check of a row whose lock a live process holds starts nothing and exits 0" "0||0|$HK4" \
  "$LL_RC|$(ck_states "$RK4")|$(ll_ev "$RK4" candidate | grep -c . || :)|$(ll_head "$RK4")"
own_end -TERM "$(own_pid "${CK4%%:*}")"; wait_ticks 50 0.1 ck_gone "${CK4%%:*}"
ll_check "$RK4" T1
expect_eq "(ck4) …and once its holder is gone the same check starts and publishes: exit 0, a start line, the branch at its candidate" \
  "0 start:T1:$TK4 $(ll_last_cand "$RK4" T1)" "$LL_RC $(ck_states "$RK4" | cut -d' ' -f1) $(ll_head "$RK4")"

section "§AHEAD-RED: a refused row holds nothing behind it (AC-1.6), and a red returns its own row once red twice (AC-24.3)"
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
expect_true "(a0) rows are checked side by side: T2's run starts while T1's is open" ll_wait_lines "$LL_SIG/a-T2.runs" 1 300
KA2="$(ll_nth_cand "$RA" T2 '$')"
expect_eq "(a0) …on a candidate of T2's own, built on the accepted head, T1's run not ended" "$KA2 $HA 1 no" \
  "$(head -1 "$LL_SIG/a-T2.runs" 2>/dev/null) $(git -C "$RA" rev-parse "${KA2}^1" 2>/dev/null) $(ll_lines "$LL_SIG/a-T1.runs") $([ -e "$WORLD_ROOT/a-T1.out.rc" ] && echo yes || echo no)"
RA_K1="$(_line_landing_key "$RA" "$(ll_plan "$RA")" T1)"; RA_K2="$(_line_landing_key "$RA" "$(ll_plan "$RA")" T2)"
expect_eq "(a0) …each landing holds a lease of its own, carried" "yes yes" \
  "$(ll_lease_carried "$RA_K1" && echo yes) $(ll_lease_carried "$RA_K2" && echo yes)"
expect_eq "(a0) …each started by the shipped ready as the row's check, and no drainer" "T1 T2|" \
  "$(ll_ev "$RA" check | sed -n 's/.*|state=start|row=\([^|]*\)|.*/\1/p' | tr '\n' ' ' | sed 's/ $//')|$(ll_ev "$RA" drain)"
touch "$LL_SIG/a-T2.go"; ll_wait_file "$WORLD_ROOT/a-T2.out.rc" 300
expect_eq "(a2) T2 publishes while T1's run is open: exit 0, the branch at that candidate" "0 $KA2 1 no" \
  "$(cat "$WORLD_ROOT/a-T2.out.rc" 2>/dev/null) $(ll_head "$RA") $(ll_lines "$LL_SIG/a-T1.runs") $([ -e "$WORLD_ROOT/a-T1.out.rc" ] && echo yes || echo no)"
[ "$(cat "$WORLD_ROOT/a-T2.out.rc" 2>/dev/null)" = 0 ] || printf 'DIAG (a2) T2 said: %s | its events: %s\n' \
  "$(tr '\n' ' ' < "$WORLD_ROOT/a-T2.out" 2>/dev/null)" "$(ll_all "$RA" | grep '|row=T2|' | cut -d'|' -f2,4- | tr '\n' ' ')"
expect_eq "(a5) T2's lease closed at its publish, T1's still held" "no yes" "$(ll_lease_has "$RA_K2") $(ll_lease_has "$RA_K1")"
touch "$LL_SIG/a-T1.go"; ll_wait_file "$WORLD_ROOT/a-T1.out.rc" 300
expect_eq "(a1) T1 is red: exit 1, the branch where T2 left it" "1 $KA2" "$(cat "$WORLD_ROOT/a-T1.out.rc" 2>/dev/null) $(ll_head "$RA")"
expect_eq "(a3) …T2 proved by one run, on that candidate" "$KA2" "$(cat "$LL_SIG/a-T2.runs" 2>/dev/null)"
expect_regex "(a3) T1 stays returned, red" "^run/v1\\|ev=returned\\|row=T1\\|why=red\\|" "$(ll_ev "$RA" returned)"
expect_eq "(a3) …and only T2 is published" "T2" "$(ll_ev "$RA" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//')"
expect_eq "(a5) …and T1's lease closed at its return" "no" "$(ll_lease_has "$RA_K1")"
RA3="$(ll_rworld)"; ll_commit_suite "$RA3" T1 a "$(ll_block_body d-T1 a green)"
ll_verb_bg "$RA3" T1 "$WORLD_ROOT/d-T1.out"
expect_true "(a4-pre) T1's first run started" ll_wait_lines "$LL_SIG/d-T1.runs" 1
ll_ready "$RA3" T2 - b.test.sh >/dev/null; ll_check "$RA3" T2; HA3="$(ll_head "$RA3")"
expect_eq "(a4-pre) T2 published under T1's run" "0 $(ll_last_cand "$RA3" T2)" "$LL_RC $HA3"
touch "$LL_SIG/d-T1.go"; ll_wait_file "$WORLD_ROOT/d-T1.out.rc" 300
KA3="$(ll_last_cand "$RA3" T1)"
expect_eq "(a4) the head moved under T1's live run by a commit sharing no file: one run, none discarded" "1|" \
  "$(ll_lines "$LL_SIG/d-T1.runs")|$(ll_ev "$RA3" verdict | grep 'result=discarded')"
expect_eq "(a4) …T1 publishes a candidate rebuilt on the moved head, its verdict carried from the run's" \
  "0 $KA3 $HA3 $(head -1 "$LL_SIG/d-T1.runs")" "$(cat "$WORLD_ROOT/d-T1.out.rc" 2>/dev/null) $(ll_head "$RA3") \
$(git -C "$RA3" rev-parse "${KA3}^1" 2>/dev/null) $(ll_field "$(ll_ev "$RA3" verdict | grep -F "|commit=$KA3|")" carried)"
RA2="$(ll_rworld)"; ll_commit_suite "$RA2" T1 a "$(ll_block_body m-T1 a green)"
anchor fn payload/scripts/lib/line.sh 'cut -f3)" != "$3" ]' _line_check_replaced \
  'cut -f3)" != "$3" ] || [ "$(_line_check_entry "$1" "$2" | cut -f6)" != "$(line_head "$_LINE_CHECK_PLAN")" ]'
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=_line_check_replaced ll_drive "$RA2" T1 "$WORLD_ROOT/m-T1.out"; M_BG=$!
expect_true "(a4m-pre) the mutant ran: T1's first run started" ll_wait_lines "$LL_SIG/m-T1.runs" 1
printf 'm\n' > "$RA2/moved-m.txt" && git -C "$RA2" add moved-m.txt && git -C "$RA2" commit -qm "a plain commit on the working branch"
am_discarded() { ll_ev "$1" verdict | grep -qF "|row=T1|commit=$(head -1 "$LL_SIG/m-T1.runs")|suite=a.test.sh|result=discarded|"; }
expect_true "(a4m) MUTANT the files test removed: the moved head discards T1's run (the rows can fail)" wait_ticks 600 0.1 am_discarded "$RA2"
ll_kill_bg "$M_BG" "$RA2"
# fails-when: a check returns its row on the first new red, with no second run (AR-FLAKY, AR-THREE); a check's failure
# returns every open entry (AR-THREE, AR-JUDGE).
ll_t3() {  # <root> <suite>: a third row, T3, with a tree of one commit on wt/T3, in the plan, the log and the roster
  local r="$1" p
  p="$(ll_plan "$r")"
  git -C "$r" worktree add --quiet -b wt/T3 "$r/.worktrees/T3" wave/x >/dev/null 2>&1 && ln -s "$r/.bionic" "$r/.worktrees/T3/.bionic" \
    && printf 'T3 work\n' > "$r/.worktrees/T3/T3.txt" && git -C "$r/.worktrees/T3" add T3.txt && git -C "$r/.worktrees/T3" commit -qm "T3: one commit"
  awk '{ print } /^\| T2 \|/ { print "| T3 | 4 | build | row three | — | 10 | REQ-1 | T3.txt | — |" }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf 'run/v1|ev=%s|at=2026-10-20T00:09:0%s\n' 'dispatch|row=T3|name=wx-T3' 1Z 'tree|row=T3|path=.worktrees/T3' 2Z >> "$(ll_log "$r")"; seal_fixture "$p" "$(ll_log "$r")"
  roster_row_fixture session="$WORLD_SID" name=wx-T3 agent_id=a00T3 plan="$p" >> "$r/.bionic/tmp/roster-$WORLD_SID.state"; ll_launch "$r" T3 "$2"
}
ar_rc() { cat "$WORLD_ROOT/$1.out.rc" 2>/dev/null || echo open; }
ar_published() { ll_ev "$1" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | sort | tr '\n' ' ' | sed 's/ $//'; }
# a's first run is red and every later one green, counted in a file: the head holds the world's own green a.
RF="$(ll_rworld)"
ll_commit_suite "$RF" T1 a 'n=$(($(cat "$LL_SIG/f.n" 2>/dev/null || echo 0) + 1)); echo "$n" > "$LL_SIG/f.n"
[ "$n" -gt 1 ] || { echo "FAIL: f red once"; echo; echo "a.test.sh: 0/1 passed, 1 failed  sections=1 setup=0"; exit 1; }
echo "PASS: f"; echo; echo "a.test.sh: 1/1 passed, 0 failed  sections=1 setup=0"'
ll_verb "$RF" T1
KF="$(ll_last_cand "$RF" T1)"
expect_eq "(AR-FLAKY) a red on the first run and green on the second lands the row: exit 0, the branch at its candidate, red then green there" \
  "0 $KF red green 2 T1" "$LL_RC $(ll_head "$RF") $(ll_results "$RF" T1 "$KF") $(cat "$LL_SIG/f.n" 2>/dev/null) $(ar_published "$RF")"
# T1 is red on every run; T2's and T3's runs are held open until told to end.
RT="$(ll_rworld)"; ll_t3 "$RT" c.test.sh
ll_commit_suite "$RT" T1 a "$(ll_block_body t-T1 a red)"; touch "$LL_SIG/t-T1.go"
ll_commit_suite "$RT" T2 b "$(ll_block_body t-T2 b green)"
ll_commit_suite "$RT" T3 c "$(ll_block_body t-T3 c green)"
ll_verb_bg "$RT" T2 "$WORLD_ROOT/t-T2.out"; ll_verb_bg "$RT" T3 "$WORLD_ROOT/t-T3.out"
expect_true "(AR-THREE-pre) T2's run started" ll_wait_lines "$LL_SIG/t-T2.runs" 1
expect_true "(AR-THREE-pre) T3's run started" ll_wait_lines "$LL_SIG/t-T3.runs" 1
ll_verb "$RT" T1
KT="$(ll_last_cand "$RT" T1)"
expect_eq "(AR-THREE) T1, red twice, is returned alone while T2's and T3's runs are open: exit 1, both runs on its one candidate" \
  "1 T1:red 1 $KT $KT open open" \
  "$LL_RC $(ck_returned "$RT") $(ll_ev "$RT" candidate | grep -c '|row=T1|') $(tr '\n' ' ' < "$LL_SIG/t-T1.runs" 2>/dev/null)$(ar_rc t-T2) $(ar_rc t-T3)"
touch "$LL_SIG/t-T2.go" "$LL_SIG/t-T3.go"; ll_wait_file "$WORLD_ROOT/t-T2.out.rc" 300; ll_wait_file "$WORLD_ROOT/t-T3.out.rc" 300
expect_eq "(AR-THREE) …and T2 and T3 publish: exit 0 each, T1 the only return" "0 0 T2 T3 T1:red" \
  "$(ar_rc t-T2) $(ar_rc t-T3) $(ar_published "$RT") $(ck_returned "$RT")"
# The release check fails T1's landing alone, by the file its range adds; T2's run is held open.
RJ="$(ll_rworld)"
printf '! git diff --name-only "$BIONIC_CHECK_BASE" "$BIONIC_CHECK_HEAD" | grep -qx T1.txt || { echo "release-check: T1 fails"; exit 1; }\n' > "$RJ/chk.sh"
printf 'release-check: bash chk.sh\n' >> "$RJ/.bionic/config.yaml"; git -C "$RJ" add chk.sh && git -C "$RJ" commit -qm "a release check that fails T1"
ll_commit_suite "$RJ" T2 b "$(ll_block_body j-T2 b green)"
ll_verb_bg "$RJ" T2 "$WORLD_ROOT/j-T2.out"
expect_true "(AR-JUDGE-pre) T2's run started" ll_wait_lines "$LL_SIG/j-T2.runs" 1
ll_verb "$RJ" T1
expect_eq "(AR-JUDGE) T1, whose release judgment fails, is returned refused alone while T2's run is open: exit 2" "2 T1:refused open" \
  "$LL_RC $(ck_returned "$RJ") $(ar_rc j-T2)"
touch "$LL_SIG/j-T2.go"; ll_wait_file "$WORLD_ROOT/j-T2.out.rc" 300
expect_eq "(AR-JUDGE) …and T2 publishes: exit 0, T1 the only return" "0 T2 T1:refused" "$(ar_rc j-T2) $(ar_published "$RJ") $(ck_returned "$RJ")"

ret_n() { ll_ev "$1" returned | grep -c "${2:+|row=$2|}"; }   # <root> [<row>] -> its returns
section "§RETURN-RECORDED: a return is cleaned and read, and no check carries a commit twice with nothing recorded"
# The driver runs one row's check, or one line_returned_event, in a process of its own. A check runs twice, as the tick
# starts it, unless its log ends stopped at $PD_CHECK. PD_MUTANT is a sed over PD_MUTANT_FN; mode `refuse` refuses every
# return, `refuse-once` the first; $PD_CALL writes one return.
LL_PD="$WORLD_ROOT/pass-driver.sh"
cat > "$LL_PD" <<'PD'
#!/bin/bash
. "$1/worktree.sh" && . "$1/session.sh" && . "$1/line.sh" || exit 99
bionic_need log.sh log_append || exit 99
PD_MODE="$3"
if [ -n "${PD_MUTANT:-}" ]; then eval "$(declare -f "$PD_MUTANT_FN" | sed "$PD_MUTANT")"; fi
eval "$(declare -f log_append | sed '1s/^log_append/_pd_append/')"
log_append() {
  if [ "$1" = returned ]; then
    case "$PD_MODE" in
      refuse) return 2 ;;
      refuse-once) [ -e "$PD_PASSES.once" ] || { : > "$PD_PASSES.once"; return 2; } ;;
    esac
  fi
  _pd_append "$@"
}
if [ -n "${PD_CALL:-}" ]; then LINE_RETURN_LOG="$PD_LOG" line_returned_event "$2" row=T1 why=lint "detail=$PD_DETAIL"; exit $?; fi
R="$(line_record "$2")" && L="$(_line_check_log "$R" "$4")" && mkdir -p "${L%/*}" && cd "$(git rev-parse --show-toplevel)" || exit 99
( line_check "$2" "$4" false ) >> "$L" 2>&1; r=$?
_line_check_stopped "$R" "$4" "$PD_CHECK" || ( line_check "$2" "$4" false ) >> "$L" 2>&1
exit "$r"
PD
# pd_call <world> <mode: ok|refuse|refuse-once> <detail> -> the plan's return written once; PD_RC its exit, PD_GOT the last return's detail
pd_call() {
  ( cd "$1" && PD_CALL=1 PD_PASSES="$WORLD_ROOT/pd-call.$$.$RANDOM" PD_LOG="$WORLD_ROOT/pd.drain.log" PD_DETAIL="$3" PD_MUTANT="${PD_MUTANT:-}" \
      PD_MUTANT_FN="${PD_MUTANT_FN:-}" bash "$LL_PD" "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "$2" ) >/dev/null 2>&1
  PD_RC=$?
  PD_GOT="$(ll_field "$(ll_ev "$1" returned | tail -1)" detail)"
}
RR="$(ll_world)"
pd_call "$RR" ok "a | b"
expect_eq "(rr1) a detail holding a bar is recorded, the bar a slash (rc 0)" "0|a / b" "$PD_RC|$PD_GOT"
pd_call "$RR" ok "a"$'\t'"b"
expect_eq "(rr2) a tab is recorded as a space, by the log's writer" "0|a b" "$PD_RC|$PD_GOT"
pd_call "$RR" ok "a"$'\n'"b"
expect_eq "(rr3) a line break is recorded as a space" "0|a b" "$PD_RC|$PD_GOT"
pd_call "$RR" ok "a"$'\r'"b"
expect_eq "(rr4) a carriage return is recorded as a space" "0|a b" "$PD_RC|$PD_GOT"
RRL="$(printf 'x%.0s' $(seq 1 1000))"
pd_call "$RR" ok "$RRL"
expect_eq "(rr5) a detail of a thousand characters is recorded cut to 300" "0|300" "$PD_RC|${#PD_GOT}"
pd_call "$RR" refuse-once "a | b"
expect_eq "(rr6) a return the log refuses once is written again with the fixed detail, and the call is recorded (rc 0)" \
  "0|unrecorded, its words in $WORLD_ROOT/pd.drain.log" "$PD_RC|$PD_GOT"
RRN="$(ret_n "$RR")"
pd_call "$RR" refuse "a | b"
expect_eq "(rr7) a return the log refuses twice is not recorded, and the call says so (rc 1, no new return)" "1|$RRN" \
  "$PD_RC|$(ret_n "$RR")"
RRM="unrecorded, its words in $WORLD_ROOT/pd.drain.log"
anchor fn payload/scripts/lib/line.sh 'LINE_CLEAN="${1//|//}"' _line_clean 'LINE_CLEAN="$1"'
PD_MUTANT="$ANCHOR_SED" PD_MUTANT_FN=_line_clean pd_call "$RR" ok "a | b"
expect_eq "(rr1m) MUTANT the bar not cleaned: the log refuses it and only the fixed detail is recorded (the row can fail)" "0|$RRM" "$PD_RC|$PD_GOT"
anchor fn payload/scripts/lib/log.sh 'f="${f//[$_LOG_CTL]/ }"' log_append ':'
PD_MUTANT="$ANCHOR_SED" PD_MUTANT_FN=log_append pd_call "$RR" ok "a"$'\t'"b"
expect_eq "(rr2m) MUTANT the writer's fold dropped: no second cleaning stands, so the detail is recorded with its tab" "0|a"$'\t'"b" "$PD_RC|$PD_GOT"
anchor fn payload/scripts/lib/line.sh 'LINE_CLEAN="${LINE_CLEAN//$nl/ }"' _line_clean ':'
PD_MUTANT="$ANCHOR_SED" PD_MUTANT_FN=_line_clean pd_call "$RR" ok "a"$'\n'"b"
expect_eq "(rr3m) MUTANT the line break not cleaned: the fixed detail stands in its place" "0|$RRM" "$PD_RC|$PD_GOT"
anchor fn payload/scripts/lib/line.sh 'LINE_CLEAN="${LINE_CLEAN//$cr/ }"' _line_clean ':'
PD_MUTANT="$ANCHOR_SED" PD_MUTANT_FN=_line_clean pd_call "$RR" ok "a"$'\r'"b"
expect_eq "(rr4m) MUTANT the carriage return not cleaned: the fixed detail stands in its place" "0|$RRM" "$PD_RC|$PD_GOT"
anchor fn payload/scripts/lib/line.sh 'a="${a:0:307}"' line_returned_event ':'
PD_MUTANT="$ANCHOR_SED" PD_MUTANT_FN=line_returned_event pd_call "$RR" ok "$RRL"
expect_eq "(rr5m) MUTANT the cut dropped: a thousand characters are recorded whole" "0|1000" "$PD_RC|${#PD_GOT}"
anchor fn payload/scripts/lib/line.sh 'for pass in 1 2' line_returned_event 'for pass in 1'
RRN="$(ret_n "$RR")"
PD_MUTANT="$ANCHOR_SED" PD_MUTANT_FN=line_returned_event pd_call "$RR" refuse-once "a | b"
expect_eq "(rr6m) MUTANT no second write: the return the log refuses once is not recorded (rc 1, no new return)" "1|$RRN" \
  "$PD_RC|$(ret_n "$RR")"

# pd_world -> a world whose T1 adds a line the project's lint names, a pipeline, and whose T2 adds a plain file; both ready, carried by no process
pd_world() {
  local r t
  r="$(ll_rworld)" || return 1
  t="$r/.worktrees/T1"
  mkdir -p "$t/tests/lib"
  printf '%s\n' '#!/bin/bash' 'hit=0' 'while read -r p; do [ "$p" != tests/hit.txt ] || { printf "BP tests/hit.txt printf x | grep -q x\n"; hit=1; }; done' 'exit "$hit"' > "$t/tests/lib/lint.sh"
  printf 'printf x | grep -q x\n' > "$t/tests/hit.txt"
  git -C "$t" add tests/lib/lint.sh tests/hit.txt && git -C "$t" commit -qm "T1: a line the lint names"
  printf 'two\n' > "$r/.worktrees/T2/second.txt"
  git -C "$r/.worktrees/T2" add second.txt && git -C "$r/.worktrees/T2" commit -qm "T2: a plain file"
  ll_ready "$r" T1 - none >/dev/null; ll_ready "$r" T2 - none >/dev/null
  printf '%s' "$r"
}
# pd_check <world> <mode> [<row>] -> the row's check (T1 by default) run by the pass driver; PD_RC the first's exit, PD_OUT its log
pd_check() {
  ( cd "$1" && PD_CHECK="$(git -C "$1/.worktrees/${3:-T1}" rev-parse HEAD)" PD_MUTANT="${PD_MUTANT:-}" PD_MUTANT_FN="${PD_MUTANT_FN:-}" \
      bash "$LL_PD" "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "$2" "${3:-T1}" ) >/dev/null 2>&1
  PD_RC=$?
  PD_OUT="$(_line_check_log "$(line_record "$(ll_plan "$1")")" "${3:-T1}")"
}
RD1="$(pd_world)"
pd_check "$RD1" ok; RD1_T1="$PD_RC $(grep -c '^carry T1 ' "$PD_OUT")"
pd_check "$RD1" ok T2
expect_eq "(rd1) a row whose lint line is a pipeline is returned once by its check (exit 1), why=lint, its detail the line with the bar a slash" \
  "1 1 lint BP tests/hit.txt printf x / grep -q x" \
  "${RD1_T1% *} $(ll_ev "$RD1" returned | grep -c '|row=T1|') $(ll_field "$(ll_ev "$RD1" returned)" why) $(ll_field "$(ll_ev "$RD1" returned)" detail)"
expect_eq "(rd2) …the other row's own check publishes it (exit 0), T1 the only return" \
  "T2 0 T1:lint" "$(ll_ev "$RD1" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//') $PD_RC $(ck_returned "$RD1")"
expect_eq "(rd3) …each row's commit carried once, each in its own check's log" "1 1" "${RD1_T1#* } $(grep -c '^carry T2 ' "$PD_OUT")"
RD2="$(pd_world)"; TD2="$(git -C "$RD2/.worktrees/T1" rev-parse HEAD)"
pd_check "$RD2" refuse
expect_eq "(rd4) a return the log refuses twice: the check exits 2" "2" "$PD_RC"
expect_eq "(rd5) …T1's commit carried once, one stop line naming the row and its commit, the check stopped unrecorded, no return and no publish" \
  "1 1 start:T1:$TD2 stop:T1:unrecorded 0 0" \
  "$(grep -c '^carry T1 ' "$PD_OUT") $(grep -c "^stopped: T1 $TD2 " "$PD_OUT") $(ck_states "$RD2") $(ll_ev "$RD2" returned | grep -c .) $(ll_ev "$RD2" published | grep -c .)"
anchor fn payload/scripts/lib/line.sh "printf 'stopped: " line_check ": 'stopped: "
RD3="$(pd_world)"
PD_MUTANT="$ANCHOR_SED" PD_MUTANT_FN=line_check pd_check "$RD3" refuse
expect_eq "(rd4m) MUTANT the stop dropped: no stop line, so the check carries T1 again" "2 0" \
  "$(grep -c '^carry T1 ' "$PD_OUT") $(grep -c '^stopped: ' "$PD_OUT")"
anchor fn payload/scripts/lib/line.sh 'LINE_CLEAN="${1//|//}"' _line_clean 'LINE_CLEAN="$1"'
RD4="$(pd_world)"
PD_MUTANT="$ANCHOR_SED" PD_MUTANT_FN=_line_clean pd_check "$RD4" ok
expect_eq "(rd1m) MUTANT the bar not cleaned: the lint return holds the fixed detail, not the line (the row can fail)" \
  "unrecorded, its words in $PD_OUT" "$(ll_field "$(ll_ev "$RD4" returned)" detail)"

section "§SIDE: two rows' checks run side by side (AC-24.1), and the one whose run ends first publishes first (AC-24.2)"
# fails-when: ready starts a check only while no other check lives (w1); the publish refuses a row not first in ready
# order (w2). The gate has room for both runs.
RW="$(ll_rworld)"; HW="$(ll_head "$RW")"
ll_commit_suite "$RW" T1 a "$(ll_block_body s-T1 a green)"
ll_commit_suite "$RW" T2 b "$(ll_block_body s-T2 b green)"
ll_verb_bg "$RW" T1 "$WORLD_ROOT/s-T1.out"
expect_true "(w1-pre) T1's run started" ll_wait_lines "$LL_SIG/s-T1.runs" 1
ll_verb_bg "$RW" T2 "$WORLD_ROOT/s-T2.out"
expect_true "(w1) T2's run starts while T1's is open" ll_wait_lines "$LL_SIG/s-T2.runs" 1 300
KW2="$(ll_nth_cand "$RW" T2)"
expect_eq "(w1) …on T2's candidate, built on the head, T1's run not ended" "$KW2 $HW 1 no" \
  "$(head -1 "$LL_SIG/s-T2.runs" 2>/dev/null) $(git -C "$RW" rev-parse "${KW2}^1" 2>/dev/null) $(ll_lines "$LL_SIG/s-T1.runs") $([ -e "$WORLD_ROOT/s-T1.out.rc" ] && echo yes || echo no)"
SW1="$(ll_drainer "$RW" T1)"; SW2="$(ll_drainer "$RW" T2)"
expect_eq "(w1) …T1's and T2's checks are two live processes" "yes" \
  "$([ -n "$SW1" ] && [ -n "$SW2" ] && [ "$SW1" != "$SW2" ] && kill -0 "$SW1" && kill -0 "$SW2" && echo yes)"
touch "$LL_SIG/s-T2.go"; ll_wait_file "$WORLD_ROOT/s-T2.out.rc" 300
expect_eq "(w2) T2, ready second and its files apart from T1's, publishes while T1's run is open: exit 0, the branch at its candidate" \
  "0 $KW2 1 no" "$(cat "$WORLD_ROOT/s-T2.out.rc" 2>/dev/null) $(ll_head "$RW") $(ll_lines "$LL_SIG/s-T1.runs") \
$([ -e "$WORLD_ROOT/s-T1.out.rc" ] && echo yes || echo no)"
touch "$LL_SIG/s-T1.go"; ll_wait_file "$WORLD_ROOT/s-T1.out.rc" 300
expect_eq "(w2) …then T1 publishes on T2's landing, by the one run it had: T2 T1 published, exit 0" "T2 T1 0 1 $KW2" \
  "$(ll_ev "$RW" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ')$(cat "$WORLD_ROOT/s-T1.out.rc" 2>/dev/null) \
$(ll_lines "$LL_SIG/s-T1.runs") $(git -C "$RW" rev-parse "$(ll_head "$RW")^1" 2>/dev/null)"

section "§WITHIN: --within bounds no landing: the call queues the row and the line carries it past the time"
# The gate keeps each suite's duration under its project: the 600 s is planted in the fixture repository the landing
# runs in, ten times the --within the call is given.
RN="$(ll_world)"
( cd "$RN" && world_cost c.test.sh 600 )
( cd "$RN/.worktrees/T1" && world_suite c green >/dev/null ) && git -C "$RN/.worktrees/T1" add tests/c.test.sh \
  && git -C "$RN/.worktrees/T1" commit -qm "T1: suite c"
ll_launch "$RN" T1 c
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

section "§NUMBERS-HEAD: the release numbers a landing past the release writes are the candidate's own release-note, as the check renders them"
# The last release's copy of release-note prints the block one way and the candidate's own copy one field more; a row landing past the
# published release row has its numbers rendered by the candidate's copy, the one the release check holds the entry to.
# fails-when: the renderer is the release base's or the plugin root's, so the block lacks extra=1 and the check refuses it; or a
# candidate whose verb fails is published with no numbers.
nj_stub() {
  printf '%s\n' '#!/bin/bash' '[ "$1" = release-note ] || exit 2' \
    "printf '### The landing numbers\\n\\n\`landing-report --rows\` at %s on %s:\\n\\n\`\`\`\\nlandings: judge=1$1\\n\`\`\`\\n' \"\$3\" \"\$5\""
}
nj_entry() {  # <root> -> the 9.9.9 entry with a landing-numbers block, as released
  printf '# Changelog\n\n## 9.9.9 — 2026-10-20\n\n### The landing numbers\n\n`landing-report --rows` at 0 on 2026-10-20T00:00:00Z:\n\n```\nlandings: as released\n```\n\n## 9.9.8 — 2026-10-01\n\n- before\n' \
    > "$1/CHANGELOG.md"
}
nj_release() {  # <root> <base> -> its plan names release 9.9.9 at <base>, and the release row T9 published there
  local p; p="$(ll_plan "$1")"
  awk -v j="$2" '{ print } /^working-branch: / { print "release: 9.9.9"; print "base-sha: " j }
    /^\| T2 \| 4 \| build \|/ { print "| T9 | 7 | doc | the release 9.9.9 | — | 10 | REQ-1 | CHANGELOG.md | — |" }' \
    "$p" > "$p.n" && mv "$p.n" "$p"
  printf 'run/v1|ev=%s|at=2026-10-20T00:00:0%s\n' 'dispatch|row=T9|name=wx-T9' 1Z 'tree|row=T9|path=.worktrees/T9' 2Z \
    "published|row=T9|commit=$2|kind=hand|by=t|why=w" 3Z >> "$(ll_log "$1")"; seal_fixture "$p" "$(ll_log "$1")"
}
RJ="$(ll_world)"; PJ="$(ll_plan "$RJ")"
mkdir -p "$RJ/hooks"; nj_stub "" > "$RJ/hooks/session-poker.sh"; nj_entry "$RJ"
git -C "$RJ" add hooks/session-poker.sh CHANGELOG.md && git -C "$RJ" commit -qm "the release and its renderer"
NJ_JUDGE="$(ll_head "$RJ")"
nj_stub " extra=1" > "$RJ/hooks/session-poker.sh" && git -C "$RJ" commit -qam "the renderer prints a field more"
NJ_HEAD="$(ll_head "$RJ")"
nj_release "$RJ" "$NJ_JUDGE"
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
expect_eq "(nj2) …and equals, line for line, what the candidate's copy prints for that head and instant" \
  "$(git -C "$RJ" show "$KJ:hooks/session-poker.sh" | bash -s release-note --at "$KJ" --on "$NJ_ON" "$PJ" | awk NF)" "$NJ_BLOCK"
expect_contains "(nj2b) …so it carries the field the last release does not print" "landings: judge=1 extra=1" "$NJ_BLOCK"
printf '%s\n' '#!/bin/bash' 'echo "release-note: the counts cannot be read" >&2; exit 2' > "$RJ/hooks/session-poker.sh"
git -C "$RJ" commit -qam "the renderer fails"
ll_ready "$RJ" T2 "$(ll_carrier)" >/dev/null
KF="$(ll_cand "$RJ" T2 "$(ll_head "$RJ")")"; ll_green "$RJ" T2 "$KF"
ll_pub "$RJ" T2
expect_eq "(nj3) a candidate whose release-note fails is refused, naming the verb's words, and nothing is published" \
  "2|yes|0" "$LL_RC|$(printf '%s' "$LL_OUT" | /usr/bin/grep -q 'numbers-unrendered row=T2 .*the counts cannot be read' && echo yes)|$(ll_ev "$RJ" published | /usr/bin/grep -c '|row=T2|')"
# A project that holds no release-note of its own: the plugin's renders, whose block holds the run's counts.
RV="$(ll_world)"; nj_entry "$RV"; git -C "$RV" add CHANGELOG.md && git -C "$RV" commit -qm "the release"
nj_release "$RV" "$(ll_head "$RV")"
ll_ready "$RV" T1 "$(ll_carrier)" >/dev/null
KV="$(ll_cand "$RV" T1 "$(ll_head "$RV")")"; ll_green "$RV" T1 "$KV"
ll_pub "$RV" T1
NV_BLOCK="$(git -C "$RV" show "$(ll_head "$RV"):CHANGELOG.md" 2>/dev/null | awk '/^## 9\.9\.9 / { f = 1; next } /^## / { f = 0 } f && NF')"
expect_eq "(nj4) with no verb in the candidate the row lands, its block the plugin's: at the candidate, the run's counts in it" \
  "0|none|1|1" "$LL_RC|$(git -C "$RV" cat-file -e "$KV:hooks/session-poker.sh" 2>/dev/null && echo held || echo none)|$(printf '%s\n' "$NV_BLOCK" | /usr/bin/grep -c "^\`landing-report --rows\` at $KV on ")|$(printf '%s\n' "$NV_BLOCK" | /usr/bin/grep -c '^run: tasks=')"

section "§BORN-AT-8: past judgment only a fix born of a failing review lands; any other row is refused past-judgment; the fix keeps the question failing, and only the person's waiver covers it"
# The reading, the waiver's ask and the markers are planted in the shapes `proof-add review` and `task-add --born` write them.
# fails-when: lib/worktree.sh `_wt_land_checks` keeps the past-judgment refusal for the born row (ba3), or admits a row the born rule does not name: unborn (ba1), regression-born (ba2); or a landed fix turns the question covered, so a second fix of the same finding is refused (ba4) or the waiver's ask closes with no reply and no passing reading (ba5).
ba_born() { LOG_AT=2026-10-20T00:00:00Z bash -c '. "$1/units.sh" && units_born_event "${@:2}"' _ "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "${@:2}"; }
ba_world() {
  local r p h b
  r="$(ll_rworld)" || return 1
  p="$(ll_plan "$r")"; h="$(ll_head "$r")"; b="$(git -C "$r" rev-parse main)"
  printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 1\nfinding: 1 S1 off T1.txt:1 the row is wrong\nshown: 1 cat T1.txt\nsentence: 1 the row you read is wrong\n' \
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
ba_owed() { ( cd "$RB" && bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" '"$1" _ "$REPO/payload/scripts/lib" "$RB" "$PB" "${@:2}" ) 2>/dev/null; }  # <script> [<arg>...] -> it run with lib/owed.sh over the run's register
ba_asks() { ba_owed 'owed_list' | cut -f1 | /usr/bin/grep -cx waive:structure; }  # -> how many waive:structure asks are open
ba_judged() {  # -> the judge's structure state and its reason, `<state>|<reason>`
  bash -c '. "$1/proof.sh" && facts_state "$2" "$3"' _ "$REPO/payload/scripts/lib" "$PB" "$(ll_head "$RB")" 2>/dev/null \
    | awk -F'\t' '$1 == "review" && $2 == "structure" { print $5 "|" $7 }'
}
ba_owed 'owed_open waive:structure "waiver: structure" "proof-add: the structure review record/wave-x/rev.md failed"' >/dev/null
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
ll_t3 "$RB" a.test.sh
ba_born "$RB" T3 "review S1 off" record/wave-x/rev.md#1
ll_verb "$RB" T3
expect_eq "(ba4) T1 answered the review's one finding and no reading came after, so the question is still failing: a second row born of the same finding lands too (exit 0)" "0 yes" \
  "$LL_RC $(printf '%s' "$LL_OUT" | grep -qF 'LANDED T3 ' && echo yes || echo no)"
expect_eq "(ba5) AC-3.1 AC-3.3 with both fixes landed the judge reads the question failing with the reason unconfirmed, and the waiver's ask opened before them is still open" \
  "failing|unconfirmed|1" "$(ba_judged)|$(ba_asks)"
# The person's waiver, the answer the ask states, typed in the session's transcript and read by the waive verb.
ba_typed() {  # <words> -> the words typed in the world session's transcript, after every ask
  local fx="$REPO/tests/fixtures/transcript-move" d
  d="$CLAUDE_CONFIG_DIR/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$REPO/payload/scripts/lib" "$RB")"
  mkdir -p "$d" "$RB/.bionic/tmp"; cat "$fx/frame.jsonl" > "$d/$WORLD_SID.jsonl"
  jq -c --arg t "$1" '.message.content = $t | .timestamp = "2099-01-01T00:00:00.000Z"' "$fx/typed.jsonl" >> "$d/$WORLD_SID.jsonl"
  printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_HOOKS_DIR%/*}" "$RB" > "$RB/.bionic/tmp/loaded-$WORLD_SID.state"
}
# The ask was opened stating no answers, so the first waive draws it again with its answer, and the second reads it.
ba_typed waive
ba_wv() { BA_WV="$( cd "$RB" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" CLAUDE_PROJECT_DIR="" bash "$BIONIC_HOOKS_DIR/session-poker.sh" waive structure 2>&1 )"; BA_WV_RC=$?; }
ba_wv; BA_WV1="$BA_WV_RC|$(printf '%s\n' "$BA_WV" | /usr/bin/grep -c 'asked: nothing is recorded')|$(ba_judged)"; ba_wv
expect_eq "(ba6) AC-3.3 the waive draws its ask again and records nothing (exit 0); then the person's waiver is recorded (exit 0), the judge reads the question covered and the ask is closed (ba5's extractors)" \
  "0|1|failing|unconfirmed~0|covered||0" "$BA_WV1~$BA_WV_RC|$(ba_judged)|$(ba_asks)"
[ "$BA_WV_RC" = 0 ] || printf '      the waive verb said: %s\n' "$BA_WV"

section "§INTEGRATE: an integrate row is told its own route, and a removed tree lets the tick land its record"
# The tick lands a launched row only while the fill's tree cell for it is empty (hooks/poker/tick.sh), so that cell is the tick's answer.
# fails-when: ready tells the integrate row to set the step back, or the tree cell outlives the tree's removal.
# A world of its own at current 8, with T3 launched and its tree standing.
RB="$(ba_world)"; PB="$(ll_plan "$RB")"; ll_t3 "$RB" a.test.sh
awk '/^\| T3 \|/ { sub(/\| 4 \| build \|/, "| 8 | integrate |") } { print }' "$PB" > "$PB.n" && mv "$PB.n" "$PB"
ll_verb "$RB" T3
expect_match "(in1) ready refuses the integrate row (exit 2) by its route: a record row, landed by the tick with no tree" \
  "2 *REFUSED reason=integrate-row row=T3 kind=integrate *" "$LL_RC $LL_OUT"
expect_absent "(in2) …never told to set the step back" "set the step back" "$LL_OUT"
in_cell() { ( bionic_need units.sh units_rows && units_rows "$PB" ) | awk -F'\t' '$1 == "T3" { print $3 "|" $11 }'; }
expect_eq "(in3) the fill reads T3's tree while it stands" "integrate|.worktrees/T3" "$(in_cell)"
( cd "$RB" && bash "$SPAWN" remove "$RB/.worktrees/T3" >/dev/null 2>&1 )
expect_eq "(in4) …and none once it is removed, so the tick lands the row's record" "integrate|" "$(in_cell)"

R="$(ll_rworld)"; P="$(ll_plan "$R")"; echo '| T9 | 4 | test | w | T1 | 9 | REQ-1 | — | — |' >> "$P"; perl -pi -e 's|T2.txt|.bionic/n|' "$P"; seal_fixture "$P"
# The whole run holds its request as a run does: killed, it ends it, so no later section meets an admitted holder.
rm -f "$WORLD_ROOT/v1-id"
( cd "$R" && . "$REPO/payload/scripts/lib/gate.sh" && gate_ask_here ll-v1 whole k && echo "$GATE_ASK_ID" > "$WORLD_ROOT/v1-id" \
  && trap 'kill "$S" 2>/dev/null; gate_end "$GATE_ASK_ID" 143; exit 143' TERM && { sleep 60 & S=$!; wait "$S"; } ) >/dev/null & V=$!
ll_wait_file "$WORLD_ROOT/v1-id"; V1="$BIONIC_GATE_DIR/requests/$(cat "$WORLD_ROOT/v1-id")"; vr() ( cd "$R/.worktrees/$1" && bash "$SPAWN" ready 2>&1 | grep -c "$2" )
expect_eq "(v1) ready names the run void for T1, not T2" "1 0" "$(vr T1 'VOID.*stop-run') $(vr T2 VOID)"
kill $V; wait $V 2>/dev/null; ll_kill_drain "$R"
expect_eq "(v2) the killed whole run's request reads ended, rc 143" "1|rc=143" \
  "$(/usr/bin/grep -c '^ended=' "$V1" | tr -d ' ')|$(/usr/bin/grep '^rc=' "$V1")"

bionic_need detect.sh project_slug
# The gate store the earlier sections used still holds their open whole request, which gives a landing no room.
export BIONIC_GATE_DIR="$WORLD_ROOT/gate-queue"
# qa_said <root> <message> -> the session's transcript holds <message> as a prompt the person typed a second from now,
# QA_ID its id; the session's load record stands under the root, as lib/said.sh asks of a session it reads.
qa_said() {
  local tx="$CLAUDE_CONFIG_DIR/projects/$(project_slug "$1")/$WORLD_SID.jsonl" fx="$REPO/tests/fixtures/transcript-move"
  printf 'root=%s\nstarted=2026-01-01T09:59:00Z\ncwd=%s\n' "$REPO" "$1" > "$1/.bionic/tmp/loaded-$WORLD_SID.state"
  [ -f "$tx" ] || { mkdir -p "${tx%/*}" && cat "$fx/frame.jsonl" > "$tx"; }
  QA_N=$((${QA_N:-0} + 1)); QA_ID="$(printf '90000000-0000-4000-8000-%012d' "$QA_N")"
  QA_T="$2" jq -c --arg u "$QA_ID" --arg at "$(epoch_iso "$(($(date +%s) + 1))")" \
    '.message.content = env.QA_T | .uuid = $u | .timestamp = $at' "$fx/typed.jsonl" >> "$tx"
}
qa_ask() { ll_ev "$1" ask | grep -F "|key=$2|" | tail -1 | sed -E -e 's/.*[|]reply=[^|]*[|]message=([^|]*).*/closed:\1/' -e t -e 's/.*/open/'; }
qa_says() { printf '%s' "$QA_OUT" | grep -qF -- "${1:-Fix: }" && echo yes; }   # [<text>] -> yes when printed
qa_verb() {  # <cwd> <verb> <row> -> QA_OUT, both streams, and QA_RC: the verb run on the main thread of the world's session
  QA_OUT="$( cd "$1" && env -u CLAUDECODE CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$2" "$3" 2>&1 )"; QA_RC=$?
}
qa_last() { ll_ev "$1" "$2" | grep -F "|row=$3|" | tail -1; }   # <root> <event> <row> -> its latest such line
qa_fields() { local l="$1" f o=""; shift; for f in "$@"; do o="$o|$(ll_field "$l" "$f")"; done; printf '%s' "${o#|}"; }
QA_WL() { bash -c '. "$1/git-argv.sh" && . "$1/walls.sh" && _wall_poker_contract_verb "$2"; printf "%s|%s" "$?" "$_WALL_POKER_VERB"' \
  _ "$REPO/payload/scripts/lib" "$1" 2>/dev/null; }

section "§WITHDRAW: the person withdraws a queued landing, which then lands nothing; a writer's tree and an agent are refused"
# fails-when: the withdrawal is a note no check reads, so T1 publishes once its run is let through (wd3); the act is
# written with no typed message, on one naming no T1, from a writer's tree, or by an agent the wall lets through (wd1,
# wd2, wd5); it prints the person's words (wd2, wd5); a row that landed is withdrawn again or asked about (wd4).
RQ="$(ll_rworld)"; HQ="$(ll_head "$RQ")"
ll_commit_suite "$RQ" T1 a "$(ll_block_body q-T1 a green)"
ll_verb_bg "$RQ" T1 "$WORLD_ROOT/q-T1.out"
expect_true "(wd1-pre) T1's run started and waits" ll_wait_lines "$LL_SIG/q-T1.runs" 1 900
qa_verb "$RQ" withdraw T1
expect_eq "(wd1) with no message the person typed, withdraw is refused (exit 1), naming its way out, and writes nothing" "1|yes|0" \
  "$QA_RC|$(qa_says)|$(ret_n "$RQ" T1)"
qa_said "$RQ" 'Hold T11 and wt-T1.2 back, zebra-18.'
qa_verb "$RQ" withdraw T1; WA="$QA_RC|$(qa_says "Withdraw T1's landing?")|$(qa_ask "$RQ" act:withdraw-T1)"; qa_verb "$RQ" withdraw T1
expect_eq "(wd5) a message naming T11 and T1.2, not T1: asked (exit 1, its ask open), asked again (exit 1), their words unprinted, no return" \
  "1|yes|open 1|yes| 0" "$WA $QA_RC|$(qa_says "Withdraw T1's landing?")|$(qa_says zebra-18) $(ret_n "$RQ" T1)"
qa_said "$RQ" 'Take T1 off the line.'
worktree_mark "$RQ/.worktrees/T1" wx-T1
qa_verb "$RQ/.worktrees/T1" withdraw T1
expect_eq "(wd1) …from a writer's tree it is refused (exit 1), naming its way out, and writes nothing" "1|yes|0" \
  "$QA_RC|$(qa_says)|$(ret_n "$RQ" T1)"
expect_eq "(wd1) …and the Bash wall reads withdraw and first as verbs a dispatched agent may not run" "0|withdraw 0|first" \
  "$(QA_WL 'bash hooks/session-poker.sh withdraw T1') $(QA_WL 'bash hooks/session-poker.sh first T2')"
qa_verb "$RQ" withdraw T1
WQ="$(qa_last "$RQ" returned T1)"
expect_eq "(wd2) on the main thread after a message stating it: exit 0, T1's return written withdrawn, with who, the message and its session" \
  "0|withdrawn|$BIONIC_TEST_NAME|Take T1 off the line.|$QA_ID|$WORLD_SID" "$QA_RC|$(qa_fields "$WQ" why by said message session)"
expect_absent "(wd2) …and the verb prints none of the person's words" "Take T1" "$QA_OUT"
expect_eq "(wd2) …closing its ask by that message" "closed:$QA_ID" "$(qa_ask "$RQ" act:withdraw-T1)"
touch "$LL_SIG/q-T1.go"; ll_wait_file "$WORLD_ROOT/q-T1.out.rc" 300
expect_eq "(wd3) let through, nothing publishes T1: ready's answer is its return, and the head stands" "RETURNED T1 withdrawn|0|$HQ" \
  "$(grep -o '^RETURNED T1 withdrawn' "$WORLD_ROOT/q-T1.out")|$(ll_ev "$RQ" published | grep -c '|row=T1|')|$(ll_head "$RQ")"
qa_verb "$RQ" withdraw T1
expect_eq "(wd4) a row with no landing on the line is refused (exit 1), naming its way out" "1|yes" \
  "$QA_RC|$(qa_says)"
ll_ready "$RQ" T2 "$(ll_carrier)" >/dev/null
line_event "$(ll_plan "$RQ")" published row=T2 "commit=$HQ" kind=queue by=- why=- >/dev/null
qa_verb "$RQ" withdraw T2
expect_eq "(wd4) …and a row that landed is landed already (exit 1), with no return written and nothing asked" "1|landed already|0|" \
  "$QA_RC|$(printf '%s' "$QA_OUT" | grep -o 'landed already' | head -1)|$(ret_n "$RQ" T2)|$(qa_ask "$RQ" act:withdraw-T2)"
ll_kill_drain "$RQ"

section "§FIRST: the person puts a named landing first, and every other check of the run yields to it"
# A fixture gate stands for a scarce machine that gives its one room to the older landing: T1 on its first ask once
# room appears, T2 only on its third; it says a landing's request waits, so no check stands a runner in the queue. fails-when: the checks start by age alone, so T1 asks on and takes the room
# (fs2, fs3); the put-first is no act of the person's (fs1, fs5); it outlives its row's close (fs4).
FS_FIX='s|_gate_width "\$1"|{ _G_WHOLE=0 _G_LWAIT=1; bash "$LL_SIG/room.sh" "$1"; }|'
printf '%s\n' '#!/bin/bash' 'k="${1##*:}"; printf "%s\n" "$k" >> "$LL_SIG/asks-$k"' \
  '[ -e "$LL_SIG/room" ] || { echo "0 - 0"; exit 0; }; printf "%s\n" "$k" >> "$LL_SIG/room"' \
  'if [ "$k" = T1 ] || [ "$(grep -c "^$k\$" "$LL_SIG/room")" -ge 3 ]; then mv "$LL_SIG/room" "$LL_SIG/room.taken" 2>/dev/null && { echo "1 - 0"; exit 0; }; fi' \
  'echo "0 - 0"' > "$LL_SIG/room.sh"
RS="$(ll_rworld)"
ll_commit_suite "$RS" T1 a "$(ll_block_body f-T1 a green)"; ll_commit_suite "$RS" T2 b "$(ll_block_body f-T2 b green)"
LL_MUTANT="$FS_FIX" LL_MUTANT_FN=_line_width_ask ll_drive "$RS" T1 "$WORLD_ROOT/f-T1.out"; FS_B1=$!
expect_true "(fs0-pre) T1's check asks for room and is answered none" ll_wait_lines "$LL_SIG/asks-T1" 1
LL_MUTANT="$FS_FIX" LL_MUTANT_FN=_line_width_ask ll_drive "$RS" T2 "$WORLD_ROOT/f-T2.out"; FS_B2=$!
expect_true "(fs0-pre) …and so does T2's, the younger" ll_wait_lines "$LL_SIG/asks-T2" 1
qa_said "$RS" 'Carry on.'
qa_verb "$RS" first T9
expect_eq "(fs1) a row with no landing on the line is not put first (exit 1), naming its way out" "1|yes|0" \
  "$QA_RC|$(qa_says)|$(ll_ev "$RS" hand | grep -c '|what=first|')"
printf 'run/v1|ev=approval|key=standing.1|by=t|scope=approval:*|said=s|at=2026-10-04T13:00:00Z\n' >> "$(ll_log "$RS")"
seal_fixture "$(ll_plan "$RS")" "$(ll_log "$RS")"; qa_verb "$RS" first T2
expect_eq "(fs5) a message naming no T2, a standing approval of all: asked (exit 1, its ask open), no hand line" \
  "1|yes|open|0" "$QA_RC|$(qa_says "Put T2's landing first?")|$(qa_ask "$RS" act:first-T2)|$(ll_ev "$RS" hand | grep -c '|what=first|')"
qa_said "$RS" 'yes'; qa_verb "$RS" first T2
FQ="$(ll_ev "$RS" hand | grep -F '|what=first|' | tail -1)"
expect_eq "(fs1) on their yes: exit 0, a hand line of the row, who, the yes, its message and session; the ask closed by it" \
  "0|T2|$BIONIC_TEST_NAME|yes|$QA_ID|$WORLD_SID closed:$QA_ID" "$QA_RC|$(qa_fields "$FQ" row by why message session) $(qa_ask "$RS" act:first-T2)"
FS_N2="$(ll_lines "$LL_SIG/asks-T2")"; ll_wait_lines "$LL_SIG/asks-T2" $((FS_N2 + 2)) 100
FS_N1="$(ll_lines "$LL_SIG/asks-T1")"; FS_N2="$(ll_lines "$LL_SIG/asks-T2")"
expect_true "(fs2) T2's check asks on" ll_wait_lines "$LL_SIG/asks-T2" $((FS_N2 + 5)) 100
expect_eq "(fs2) …while T1's asks no more: it yields to the landing put first" "$FS_N1" "$(ll_lines "$LL_SIG/asks-T1")"
: > "$LL_SIG/room"
expect_true "(fs3-pre) a run starts once there is room" ll_wait_file "$LL_SIG/room.taken" 100
ll_wait_lines "$LL_SIG/f-T2.runs" 1 600
expect_eq "(fs3) the next check to start a test is T2's, not the older T1's" "1 0" "$(ll_lines "$LL_SIG/f-T2.runs") $(ll_lines "$LL_SIG/f-T1.runs")"
expect_eq "(fs4) the run's log names T2 first while its landing is open" "T2" "$(_line_first "$(line_record "$(ll_plan "$RS")")")"
line_event "$(ll_plan "$RS")" returned row=T2 why=red detail=- >/dev/null
expect_eq "(fs4) …and none once it closes" "" "$(_line_first "$(line_record "$(ll_plan "$RS")")")"
ll_kill_bg "$FS_B1"; ll_kill_bg "$FS_B2" "$RS"

section "§NAMED-ONLY: a message that names a queued landing and states no act leaves the queue as it was and asks; one yes takes the act"
# fails-when: the row's name in a message is taken as the act, so "how is T1 doing?" withdraws T1 or puts T2 first; no
# question is opened; or the yes to the question is not read, or is read for another act than its own.
# FIXTURE FIDELITY: a line world whose two rows are entered by their ready events alone, each carried by an idle
# process, so no check runs and the queue changes only by the verbs under test.
RN="$(ll_rworld)"; ll_ready "$RN" T1 "$(ll_carrier)" >/dev/null; ll_ready "$RN" T2 "$(ll_carrier)" >/dev/null
nm_entries() { local r; for r in T1 T2; do [ -n "$(_line_check_entry "$(line_record "$(ll_plan "$RN")")" "$r")" ] && printf '%s ' "$r"; done; }
expect_eq "(nm0) both rows wait on the line" "T1 T2 " "$(nm_entries)"
qa_said "$RN" 'how is T1 doing?'; qa_verb "$RN" withdraw T1
expect_eq "(nm1) withdraw T1 on \"how is T1 doing?\": refused (exit 1), asking it; the queue as it was, no return" \
  "1|yes|open|T1 T2 |0" "$QA_RC|$(qa_says "Withdraw T1's landing?")|$(qa_ask "$RN" act:withdraw-T1)|$(nm_entries)|$(ret_n "$RN" T1)"
qa_said "$RN" 'yes'; qa_verb "$RN" withdraw T1
expect_eq "(nm2) …their one yes withdraws it (exit 0), the return naming the yes and its message, the ask closed by it" \
  "0|withdrawn|yes|$QA_ID|closed:$QA_ID|T2 " "$QA_RC|$(qa_fields "$(qa_last "$RN" returned T1)" why said message)|$(qa_ask "$RN" act:withdraw-T1)|$(nm_entries)"
qa_said "$RN" 'how is T2 doing?'; qa_verb "$RN" first T2
expect_eq "(nm3) first T2 on \"how is T2 doing?\": refused (exit 1), asking it; no row put first" \
  "1|yes|open|" "$QA_RC|$(qa_says "Put T2's landing first?")|$(qa_ask "$RN" act:first-T2)|$(_line_first "$(line_record "$(ll_plan "$RN")")")"
qa_said "$RN" 'yes'; qa_verb "$RN" first T2
expect_eq "(nm4) …their one yes puts it first (exit 0), the ask closed by it" "0|T2|closed:$QA_ID" \
  "$QA_RC|$(_line_first "$(line_record "$(ll_plan "$RN")")")|$(qa_ask "$RN" act:first-T2)"

section "§KEEPS-PLACE: while a landing has a suite left, one runner of it waits in the gate's queue, where a landing goes first"
# Each cell has a gate store of its own. Writers ask it from their own shells until the room is full and older writers
# wait; a whole run or another landing's request is planted the same way. fails-when: a pass with no place free starts no
# runner, so the place a writer's run frees goes to the writers' older requests (qu1, qu4, qu5); a red's second run waits
# for a free place the same way (qu6); it stands one beside another landing's waiting request or a whole run (qu2, qu3).
QU_ASKER="$WORLD_ROOT/qu-ask.sh"; QU_GATE0="$BIONIC_GATE_DIR"
printf '%s\n' '#!/bin/bash' '. "$1/gate.sh" || exit 9' '[ -z "${5:-}" ] || export BIONIC_GATE_LANDING="$5"' \
  'gate_ask_here qu "$4" "qu-$3" || exit 0' ': > "$2/$3.in"' 'while [ ! -e "$2/$3.go" ]; do sleep 0.1; done' \
  'gate_end "$GATE_ASK_ID" 0 >/dev/null 2>&1' > "$QU_ASKER"
qu_cell() { QD="$WORLD_ROOT/qu-$1"; mkdir -p "$QD"; export BIONIC_GATE_DIR="$QD/gate"; QU_PIDS=""; }   # <cell>
qu_answered() { [ -e "$QD/$1.in" ] || grep -qF 'waits for its turn and room' "$QD/$1.err" 2>/dev/null; }
qu_ask() {  # <name> <kind> [<landing key>] -> an asker of its own, holding its admission until <name>.go; 0 once answered
  ( cd "$QD" && exec bash "$QU_ASKER" "$REPO/payload/scripts/lib" "$QD" "$@" ) 2> "$QD/$1.err" &
  QU_PIDS="$QU_PIDS $!"; printf '%s\n' "$(own_pid "$!")" >> "$WORLD_ROOT/pids"; disown "$!"
  wait_ticks 100 0.1 qu_answered "$1"
}
qu_fill() {  # <n> -> writers asked until <n> of them wait: QU_IN the first admitted, QU_Q the waiting, oldest first
  local i=0
  QU_IN=""; QU_Q=""
  while [ "$(set -- $QU_Q; echo $#)" -lt "$1" ] && [ "$i" -lt 12 ]; do
    i=$((i + 1)); qu_ask "w$i" work || return 1
    if [ -e "$QD/w$i.in" ]; then QU_IN="${QU_IN:-w$i}"; else QU_Q="$QU_Q w$i"; fi
  done
  [ -n "$QU_IN" ]
}
qu_ours() {  # <landing key> -> `<waiting> <admitted>`, its open requests in the cell's store
  local f w=0 a=0
  for f in "$BIONIC_GATE_DIR"/requests/[0-9]*; do
    [ -f "$f" ] && grep -qxF "landing=$1" "$f" && ! grep -q '^ended=' "$f" || continue
    if grep -q '^admitted=' "$f"; then a=$((a + 1)); else w=$((w + 1)); fi
  done
  printf '%s %s' "$w" "$a"
}
qu_is() { [ "$(qu_ours "$1")" = "$2" ]; }
qu_in() { local n s=""; for n in $QU_Q; do [ -e "$QD/$n.in" ] && s="$s in" || s="$s waits"; done; printf '%s' "${s# }"; }
qu_world() {  # <cell> -> a world whose T1 lands a and b, each held until its go file
  local r
  r="$(ll_world)" && ll_commit_suite "$r" T1 a "$(ll_block_body "$1-a" a green)" && ll_commit_suite "$r" T1 b "$(ll_block_body "$1-b" b green)" \
    && ll_launch "$r" T1 'a.test.sh b.test.sh' && printf '%s' "$r"
}
qu_drive() {  # <root> <cell> -> T1's ready driven in the background, QU_BG; each width ask logged to <cell>.asks
  LL_MUTANT="s|local n rc w;|local n rc w; echo ask >> \"\$LL_SIG/$2.asks\";|" LL_MUTANT_FN=_line_width_ask ll_drive "$1" T1 "$WORLD_ROOT/$2.out"; QU_BG=$!
}
qu_done() {  # <root> -> the cell's landing and askers stopped, the suite's own store again
  local p
  ll_kill_bg "$QU_BG" "$1"
  for p in $QU_PIDS; do kill "$p" 2>/dev/null; done
  export BIONIC_GATE_DIR="$QU_GATE0"
}
qu_cell q1; RU="$(qu_world q1)"; KU="$(_line_landing_key "$RU" "$(ll_plan "$RU")" T1)"
qu_fill 2; expect_eq "(qu1-pre) the room is full of writers' runs, two more waiting: the gate answers the landing 0" "0|waits waits" \
  "$(gate_width_ask "$KU" 2>/dev/null)|$(qu_in)"
qu_drive "$RU" q1
expect_true "(qu1) a pass with a suite left and no place free stands one runner in the gate's queue" wait_ticks 300 0.1 qu_is "$KU" "1 0"
expect_eq "(qu1) …one alone, and no suite started" "1 0|0 0" "$(qu_ours "$KU")|$(ll_lines "$LL_SIG/q1-a.runs") $(ll_lines "$LL_SIG/q1-b.runs")"
touch "$QD/$QU_IN.go"
qu_moved() { [ "$(set -- $(qu_ours "$KU"); echo "$2")" != 0 ] || [ "$(qu_in)" != "waits waits" ]; }
wait_ticks 300 0.1 qu_moved
expect_eq "(qu4) a writer's run ends: the landing's request takes the place, ahead of the writers' older two" "1|waits waits" \
  "$(set -- $(qu_ours "$KU"); echo "$2")|$(qu_in)"
expect_true "(qu5) …and with that runner admitted the pass stands the next in the queue" wait_ticks 300 0.1 qu_is "$KU" "1 1"
qu_done "$RU"
qu_cell q2; RU2="$(qu_world q2)"; KU2="$(_line_landing_key "$RU2" "$(ll_plan "$RU2")" T1)"
qu_fill 1 && qu_ask l2 landing "other:wave-y:L2"
qu_drive "$RU2" q2
expect_true "(qu2-pre) the pass asks the gate, another landing's request waiting there" ll_wait_lines "$LL_SIG/q2.asks" 10 300
expect_eq "(qu2) while another landing's request waits in the queue, the pass stands none" "0 0|waits" "$(qu_ours "$KU2")|$([ -e "$QD/l2.in" ] && echo in || echo waits)"
touch "$QD/$QU_IN.go"
expect_true "(qu2) …once that landing is admitted, the room full again, the pass stands one" wait_ticks 300 0.1 qu_is "$KU2" "1 0"
expect_eq "(qu2) …the other landing having had its turn first" "in" "$([ -e "$QD/l2.in" ] && echo in || echo waits)"
qu_done "$RU2"
qu_cell q3; RU3="$(qu_world q3)"; KU3="$(_line_landing_key "$RU3" "$(ll_plan "$RU3")" T1)"
qu_ask wh whole
qu_drive "$RU3" q3
expect_true "(qu3-pre) the pass asks the gate beside an admitted whole run" ll_wait_lines "$LL_SIG/q3.asks" 10 300
expect_eq "(qu3) beside an admitted whole run the pass stands none" "0 0|in" "$(qu_ours "$KU3")|$([ -e "$QD/wh.in" ] && echo in || echo waits)"
touch "$QD/wh.go"
expect_true "(qu3) …and once it ends a runner starts and is admitted" wait_ticks 300 0.1 qu_is "$KU3" "0 1"
qu_done "$RU3"
qu_cell q4; RU4="$(ll_rworld)"; KU4="$(_line_landing_key "$RU4" "$(ll_plan "$RU4")" T1)"
ll_commit_suite "$RU4" T1 a "$(ll_block_body q4-T1 a red)"
qu_drive "$RU4" q4
expect_true "(qu6-pre) T1's first run of a started" ll_wait_lines "$LL_SIG/q4-T1.runs" 1 300
qu_fill 1; touch "$LL_SIG/q4-T1.go"
expect_true "(qu6) a's first run red and its place taken by a writer, the run once more stands in the queue too" wait_ticks 300 0.1 qu_is "$KU4" "1 0"
touch "$QD/$QU_IN.go"
expect_true "(qu6) …and a writer's end lets it run: a runs twice" ll_wait_lines "$LL_SIG/q4-T1.runs" 2 600
qu_done "$RU4"

finish
