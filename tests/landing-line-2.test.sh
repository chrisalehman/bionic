#!/bin/bash
# tests/landing-line-2.test.sh — the landing line, part 2 of 3; part 1 is tests/landing-line-1.test.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/landing-line.prelude.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/landed-cost.sh"

KD="$WORLD_ROOT/kinds"; ORK="$REPO/payload/scripts/one-reader-check.sh"
kd_tree() {  # <name> <sed program for lib/log.sh> <hook line>... -> the judged tree's path
  local t="$KD/$1" p="$2"; shift 2
  mkdir -p "$t/hooks" "$t/payload/scripts/lib"
  sed "$p" "$REPO/payload/scripts/lib/log.sh" > "$t/payload/scripts/lib/log.sh"; printf '%s\n' "$@" > "$t/hooks/probe.sh"
  printf '%s' "$t"
}
kd_run() { KD_OUT="$(bash "$ORK" "$1" 2>"$1.err")"; KD_RC=$?; KD_ERR="$(cat "$1.err")"; }
kd_line() { printf '%s\n' "$KD_OUT" | /usr/bin/grep -E "^$1"$'\t' | head -1; }
ch_row() {  # <world> -> T1's launch line
  printf '%s|row=T1\n' "$(roster_row_fixture status=intended session="$WORLD_SID" name=wx-T1 agent_id=b00T1 plan="$(ll_plan "$1")")" \
    >> "$1/.bionic/tmp/roster-$WORLD_SID.state"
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
ll_check() { LL_OUT="$( cd "$1" && bash "$SPAWN" check "$(ll_plan "$1")" "$2" 2>&1 )"; LL_RC=$?; }   # <root> <row>
ck_states() { ll_ev "$1" check | awk -F'|' "$_LINE_FIELDS_AWK"'{ w = line_kv("why"); printf "%s%s:%s:%s", s, line_kv("state"), line_kv("row"), (w == "" ? line_kv("commit") : w); s = " " }'; }
ck_returned() { ll_ev "$1" returned | awk -F'|' "$_LINE_FIELDS_AWK"'{ printf "%s%s:%s", s, line_kv("row"), line_kv("why"); s = " " }'; }
ret_n() { ll_ev "$1" returned | grep -c "${2:+|row=$2|}"; }   # <root> [<row>] -> its returns
ll_t3() {  # <root> <suite>: a third row, T3, with a tree of one commit on wt/T3, in the plan, the log and the roster
  local r="$1" p
  p="$(ll_plan "$r")"
  git -C "$r" worktree add --quiet -b wt/T3 "$r/.worktrees/T3" wave/x >/dev/null 2>&1 && ln -s "$r/.bionic" "$r/.worktrees/T3/.bionic" \
    && printf 'T3 work\n' > "$r/.worktrees/T3/T3.txt" && git -C "$r/.worktrees/T3" add T3.txt && git -C "$r/.worktrees/T3" commit -qm "T3: one commit"
  awk '{ print } /^\| T2 \|/ { print "| T3 | 4 | build | row three | — | 10 | REQ-1 | T3.txt | — |" }' "$p" > "$p.n" && mv "$p.n" "$p"
  printf 'run/v1|ev=%s|at=2026-10-20T00:09:0%s\n' 'dispatch|row=T3|name=wx-T3' 1Z 'tree|row=T3|path=.worktrees/T3' 2Z >> "$(ll_log "$r")"; seal_fixture "$p" "$(ll_log "$r")"
  roster_row_fixture session="$WORLD_SID" name=wx-T3 agent_id=a00T3 plan="$p" >> "$r/.bionic/tmp/roster-$WORLD_SID.state"; ll_launch "$r" T3 "$2"
}
ba_born() { LOG_AT=2026-10-20T00:00:00Z bash -c '. "$1/units.sh" && units_born_event "${@:2}"' _ "$REPO/payload/scripts/lib" "$(ll_plan "$1")" "${@:2}"; }
ba_world() {
  local r p h b
  r="$(ll_rworld)" || return 1
  p="$(ll_plan "$r")"; h="$(ll_head "$r")"; b="$(git -C "$r" rev-parse main)"
  printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 2\nfinding: 1 S1 off T1.txt:1 the row is wrong\nshown: 1 cat T1.txt\nsentence: 1 the row you read is wrong\nfinding: 2 S3 off T1.txt:1 no end\n' \
    "$b" "$h" > "$r/.bionic/docs/record/wave-x/rev.md"
  BA_B="$b" awk '{ print } /^working-branch: / && !fm { fm = 1; print "rigor: single"; print "scale: task"; print "base-sha: " ENVIRON["BA_B"] }' \
    "$p" > "$p.n" && mv "$p.n" "$p"
  printf 'run/v1|ev=%s|at=2026-10-20T00:0%s:00Z\n' 'step|n=5' 1 'step|n=6' 2 'step|n=7' 3 'step|n=8' 4 \
    "proof|kind=review|head=$h|evidence=record/wave-x/rev.md|question=structure|reader=w-rev|result=fail|scope=piece" 5 >> "$(ll_log "$r")"
  seal_fixture "$p" "$(ll_log "$r")"; ba_born "$r" T1 "review S1 off" record/wave-x/rev.md#1 || return 1
  printf '%s' "$r"
}
# ll_gate_own <name> -> a gate store of the section's own: a whole request another section left admitted gives a landing no room.
ll_gate_own() { export BIONIC_GATE_DIR="$WORLD_ROOT/gate-$1"; }
qa_says() { printf '%s' "$QA_OUT" | grep -qF -- "${1:-Fix: }" && echo yes; }   # [<text>] -> yes when printed
qa_verb() {  # <cwd> <verb> <arg>... -> QA_OUT, both streams, and QA_RC: the verb run on the main thread of the world's session
  QA_OUT="$( cd "$1" && env -u CLAUDECODE CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$BIONIC_HOOKS_DIR/session-poker.sh" "${@:2}" 2>&1 )"; QA_RC=$?
}
qa_last() { ll_ev "$1" "$2" | grep -F "|row=$3|" | tail -1; }   # <root> <event> <row> -> its latest such line
qa_fields() { local l="$1" f o=""; shift; for f in "$@"; do o="$o|$(ll_field "$l" "$f")"; done; printf '%s' "${o#|}"; }
QA_WL() { bash -c '. "$1/git-argv.sh" && . "$1/walls.sh" && _wall_poker_contract_verb "$2"; printf "%s|%s" "$?" "$_WALL_POKER_VERB"' \
  _ "$REPO/payload/scripts/lib" "$1" 2>/dev/null; }
ll_carrier_env

section "§EVENTS: each event is one line, appended by one write, to the landing record"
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
# A merge runs no test file, so the candidate names none, though T1 changes a.
printf '# a second look\n' >> "$TE/tests/a.test.sh" && git -C "$TE" commit -qam "T1: a changed"
LTE="$(landing_tree_take "$RE")"; HE="$(ll_head "$RE")"
KE="$(line_build "$LTE" "$HE" "$(git -C "$TE" rev-parse HEAD)" wt/T1)"; landing_tree_free "$LTE"
expect_nonempty "(e2c-pre) T1's candidate was built" "$KE"
line_candidate_event "$PE" row=T1 "base=$HE" "commit=$KE" "tree=$LTE" >/dev/null; RCK=$?
expect_regex "(e2c) a candidate event, its tree last before at=: no suites, though the change adds one" \
  "^0 run/v1\\|ev=candidate\\|row=T1\\|base=${HE}\\|commit=${KE}\\|tree=${LTE}\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" \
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

section "§FOLD: line_state prints each open entry in record order, each based on the accepted head, and the line's readers ask the reader over the run's log"
# `<row> <name> <commit> <present> <base> <candidate> <outcome> <suites>`, tab-separated; an absent entry holds nothing.
# Each row here changes a.test.sh, and a candidate is green on its quick checks alone: no verdict is asked for.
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
expect_eq "(f2) T1 is green on its candidate with no verdict, naming no suite, and T2's base is still the accepted head" \
  "$(printf 'T1\twx-T1\t%s\tyes\t%s\t%s\tgreen\tnone\nT2\twx-T2\t%s\tyes\t%s\t-\twaiting\tnone' "$T1C" "$HF" "$KF1" "$T2C" "$HF")" \
  "$(line_state "$PF")"
IFS=$'\t' read -r _ _ _ _ FB _ FO _ FC _ <<< "$(_line_entries "$(line_record "$PF")" "" | head -1)"
expect_eq "(f6) with no head named each base is -, so a tab-split read keeps every field: T1's outcome and carrier" "- green $CF1" "$FB $FO $FC"
RF2="$(ll_world)"; PF2="$(ll_plan "$RF2")"; HF2="$(ll_head "$RF2")"
ll_ready "$RF2" T1 "$(ll_dead)" >/dev/null; ll_ready "$RF2" T2 "$(ll_carrier)" >/dev/null
ll_cand "$RF2" T1 "$HF2" >/dev/null
SF2="$(line_state "$PF2")"
expect_eq "(f4) an entry whose carrier is gone is printed absent" "no" "$(printf '%s\n' "$SF2" | awk -F'\t' '$1 == "T1" { print $4 }')"
expect_eq "(f4) …and every open entry's base is the accepted head" "$HF2 $HF2" \
  "$(printf '%s\n' "$SF2" | awk -F'\t' '{ printf "%s%s", s, $5; s = " " }')"
line_event "$PF2" returned row=T1 why=red detail=- >/dev/null
expect_eq "(f5) a returned entry leaves the fold" "T2" "$(line_state "$PF2" | cut -f1 | tr '\n' ' ' | sed 's/ $//')"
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
expect_eq "(as5) line_state: each open entry and its outcome" "T1:green T2:waiting" "$(line_state "$PF" | awk -F'\t' '{ printf "%s%s:%s", s, $1, $7; s = " " }')"
line_event "$PF" finding 'ref=r.md#1' to=fixed by=landing landing=L1 row=T1 >/dev/null
line_event "$PF" finding 'ref=r.md#2' to=fixed by=T1 row=T1 >/dev/null
expect_eq "(as6) _line_landing_moves: the finding a landing fixed" "$(printf 'r.md#1\tT1\tL1')" "$(_line_landing_moves "$PF")"
expect_eq "(as7) _line_moves: the finding the row settles" "$(printf 'r.md#2\tfixed\tT1')" "$(_line_moves "$PF" T1)"
bionic_need gate.sh _gate_row_done
# Its caller, the gate's pass, clears what it read once a pass.
ll_done() { _G_DONE_FOR=''; _gate_row_done "$(line_record "$PF2")" T1 "$1"; printf '%s' "$?"; }
expect_eq "(as8) _gate_row_done: a returned row is done after the epoch 0 and not after the far future" "0 1" "$(ll_done 0) $(ll_done 9999999999)"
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
  "^run/v1\\|ev=published\\|row=T1\\|commit=${KS1}\\|kind=queue\\|by=-\\|why=-\\|branch=wt/T1\\|head=[0-9a-f]{40}\\|suites=none\\|grew=code:[+]0,comment:[+]0,tests:[+]0,tools:[+]0\\|planned=[0-9]+\\|at=" "$(ll_ev "$RS" published | log_untag)"
expect_eq "(s1) …and T1 leaves the fold" "" "$(line_state "$PS")"
ll_ready "$RS" T2 "$(ll_carrier)" >/dev/null
echo "# a hand edit" >> "$RS/tests/a.test.sh"
git -C "$RS" commit -qam "a hand commit to a mapped file, under the candidate"
HS2="$(ll_head "$RS")"
KS2="$(ll_cand "$RS" T2 "$KS1")"; ll_green "$RS" T2 "$KS2"
ll_pub "$RS" T2; KS2N="$(ll_last_cand "$RS" T2)"
expect_eq "(s2) a commit to the branch past the candidate's base, in no file T2 changes: T2 built again on it, published" \
  "0 $KS2N $HS2" "$LL_RC $(ll_head "$RS") $(git -C "$RS" rev-parse -q --verify "$KS2N^1")"
expect_eq "(s2) …and no verdict is carried to the new candidate: T2's one verdict is the planted green on the first" \
  "$KS2|" "$(ll_ev "$RS" verdict | grep -F '|row=T2|' | sed 's/.*|commit=\([0-9a-f]*\)|.*/\1/' | paste -sd' ' -)|$(ll_ev "$RS" verdict | grep -F "|commit=$KS2N|")"

section "§CLOSES: the landing closes its row: the roster row acked, the tree gone, the record's assumptions in the run's once, the stop alone owed (AC-15.1, AC-15.3)"
# fails-when: a command is owed to close the row or remove the tree; the assumptions are absent, or there twice.
RCL="$(ll_rworld)"; DCL="$RCL/.bionic/docs/record/wave-x"
printf '# T1\n\n## Assumptions\n\n- A-T1.1 — one.\n- A-T1.2 — two,\n  carried on.\n\n## Reuse\n\n- not one.\n' > "$DCL/T1.md"
printf '# assumptions\n\n- (T0): older.\n' > "$DCL/assumptions.md"
ll_verb "$RCL" T1
KCL="$(ll_field "$(ll_ev "$RCL" published)" commit)"
expect_eq "(cl0) T1 lands (exit 0)" "0" "$LL_RC"
expect_nonempty "(cl0) …and its landing was published" "$KCL"
expect_eq "(cl1) the owed line, last, names the stop and nothing else, the row landed on its quick checks though its launch names a.test.sh" \
  "landed T1 $KCL $(line_quick_words) — owed: stop wx-T1" "$(printf '%s\n' "$LL_OUT" | tail -1)"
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

section "§CONFLICT: a conflict with the accepted head returns the row, naming its files and the merge that settles it"
# fails-when: the check publishes over a conflict, or returns the row without the files and the merge.
RC1="$(ll_rworld)"
printf 'one\n' > "$RC1/T1.txt"; git -C "$RC1" add T1.txt; git -C "$RC1" commit -qm "the branch writes T1.txt too"
HC1="$(ll_head "$RC1")"
ll_verb "$RC1" T1
expect_eq "(x4) a conflict with the accepted head returns the row (exit 1)" "1" "$LL_RC"
expect_eq "(x4) …printing CONFLICT and the files, then the merge that settles it in the tree" \
  "CONFLICT T1 T1.txt"$'\n'"run: git -C $RC1/.worktrees/T1 merge $HC1" "$LL_OUT"
expect_regex "(x4) …returned why=conflict" "^run/v1\\|ev=returned\\|row=T1\\|why=conflict\\|detail=T1.txt\\|" "$(ll_ev "$RC1" returned)"
expect_eq "(x4) …nothing published" "$HC1" "$(ll_head "$RC1")"

section "§QUICK-ONLY: a row that changes code and a test file lands on its quick checks, and no test file runs for it (AC-1.1)"
# The row's test file fails and marks each run of it, so a landing that ran it would return the row red and leave a mark.
# fails-when: the line picks the test files the change adds or changes and runs them at the merge.
RQO="$(ns_world)"; TQO="$RQO/.worktrees/T1"
ll_commit_suite "$RQO" T1 q 'echo run >> "$LL_SIG/qo.runs"; echo "FAIL: q is red"; echo; echo "q.test.sh: 0/1 passed, 1 failed  sections=1 setup=0"; exit 1'
expect_eq "(qo0-pre) T1 changes code and a test file, and its test file marks a run and fails" "2|1|1" \
  "$(git -C "$TQO" diff --name-only "$(ll_head "$RQO")" HEAD | /usr/bin/grep -cxE 'lib/x\.sh|tests/q\.test\.sh')|$( ( cd "$TQO" && LL_SIG="$WORLD_ROOT/qo-pre" && mkdir -p "$LL_SIG" && export LL_SIG && bash tests/q.test.sh >/dev/null ); echo $?)|$(ll_lines "$WORLD_ROOT/qo-pre/qo.runs")"
ll_verb "$RQO" T1; KQO="$(ll_field "$(ll_ev "$RQO" published)" commit)"
expect_eq "(qo1) T1 lands: exit 0, published at its candidate, the branch there" "0|$(ll_last_cand "$RQO" T1)|$(ll_last_cand "$RQO" T1)" \
  "$LL_RC|$KQO|$(ll_head "$RQO")"
expect_eq "(qo2) …and the log holds no result of a test file for it, and its test file never ran" "|0" \
  "$(ch_verdicts "$RQO")|$(ll_lines "$LL_SIG/qo.runs")"
line_event "$(ll_plan "$RQO")" verdict row=T1 "commit=$KQO" suite=q.test.sh result=red log=- >/dev/null
expect_eq "(qo2-pre) the verdict reader reads a result once one is written in that log" "q.test.sh:red" "$(ch_verdicts "$RQO")"

section "§NO-SUITE-DRIVE: a task naming no shell suite goes from start to its landed line with no edit by hand (AC-1.3)"
# fails-when: a step of the drive needs the plan or the brief edited by hand, or the landed line says a suite ran.
nd_world() {  # -> a world whose approved plan holds T3, a library row naming no suite, not yet started
  local r p
  r="$(ll_world)" || return 1; p="$(ll_plan "$r")"; . "$BIONIC_SCRIPTS_DIR/tests/lib/bound-marker.sh"
  printf '| T3 | 4 | build | A library file. It names no suite. · complexity: standard | — | 10 | REQ-1 | lib/x.sh, record/wave-x/T3.md | — |\n' >> "$p" \
    && plan_fixture_reuse "$p" T3 && seal_fixture "$p" "$(ll_log "$r")" && landed_cost 0.1 "$r" && watch_rested "$r" "$WORLD_SID" && printf '%s' "$r"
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
expect_eq "(nd2) …its brief names its row, no test list and no slot for the orchestrator" "1|0|0" \
  "$(grep -c '^Row: T3$' "$ND_BRIEF" 2>/dev/null)|$(grep -c '^Suites:' "$ND_BRIEF" 2>/dev/null)|$(grep -c '<ORCHESTRATOR' "$ND_BRIEF" 2>/dev/null)"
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
  "0|none|landed T3 $KND on the quick checks alone: the whole suite runs alone on a quiet machine: at 10 unproven merges no new task starts until it has run; sooner, when no agent that writes to this run is open and no task can start — owed: stop $ND_NAME|" \
  "$LL_RC|$(ll_field "$(ll_ev "$RND" published)" suites)|$(ch_landed "$LL_OUT")|$(ch_verdicts "$RND")"
expect_eq "(nd5) the plan and the brief are the bytes the tool wrote: no edit by hand between start and landing" "same|same" \
  "$(cksum < "$PND" | cmp -s - "$WORLD_ROOT/nd.plan.sum" && echo same)|$(cksum < "$ND_BRIEF" | cmp -s - "$WORLD_ROOT/nd.brief.sum" && echo same)"

section "§QUICK-WORDS: with no landing command, the landed line and the tick say one sentence, held in one place (AC-4.1)"
# fails-when: a landing on its quick checks is silent, a missing setting returns the row, or a surface keeps a copy of the
# words of its own. The dispatch wall's match of the tick's line reads the same function: tests/dispatch-preflight-3.test.sh mg-land.b.
RQW="$(ns_world)"
expect_nonempty "(fixture) the lib-only world was made" "$RQW"
qw_tick() { ( cd "$RQW" && env -u CLAUDECODE CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick 2>&1 ); }
qw_tick >/dev/null
ll_verb "$RQW" T1; KQW="$(ll_field "$(ll_ev "$RQW" published)" commit)"
expect_nonempty "(qw0-pre) with no landing-command: T1 lands" "$KQW"
expect_eq "(ns1) landed on the quick checks alone: the candidate names no suites, published suites=none, and the landed line says the whole suite follows" \
  "0||none||landed T1 $KQW on the quick checks alone: the whole suite runs alone on a quiet machine: at 10 unproven merges no new task starts until it has run; sooner, when no agent that writes to this run is open and no task can start — owed: stop wx-T1" \
  "$LL_RC|$(ll_field "$(ll_ev "$RQW" candidate | tail -1)" suites)|$(ll_field "$(ll_ev "$RQW" published)" suites)|$(ch_verdicts "$RQW")|$(ch_landed "$LL_OUT")"
expect_eq "(qw1) the landed line and the tick's LANDED line carry the one sentence" \
  "landed T1 $KQW $(line_quick_words) — owed: stop wx-T1|poker: LANDED T1 $KQW — $(line_quick_words)" \
  "$(ch_landed "$LL_OUT")|$(qw_tick | grep "^poker: LANDED T1 ")"
RQE="$(ns_world)"; PQE="$(ll_plan "$RQE")"
awk 'NR == 2 { print "regression: end" } { print }' "$PQE" > "$PQE.t" && mv "$PQE.t" "$PQE" && seal_fixture "$PQE" "$(ll_log "$RQE")"
qe_tick() { ( cd "$RQE" && env -u CLAUDECODE CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$BIONIC_HOOKS_DIR/session-poker.sh" tick 2>&1 ); }
qe_tick >/dev/null
ll_verb "$RQE" T1; KQE="$(ll_field "$(ll_ev "$RQE" published)" commit)"
expect_nonempty "(qw3-pre) at regression: end T1 lands" "$KQE"
expect_eq "(qw3) AC-20.4 at regression: end the landed line and the tick's LANDED line say the whole suite waits for the last build task, never that it follows the merge" \
  "landed T1 $KQE on the quick checks alone: the whole suite runs alone on a quiet machine once the last build task has merged and no agent that writes to this run is open — owed: stop wx-T1|poker: LANDED T1 $KQE — on the quick checks alone: the whole suite runs alone on a quiet machine once the last build task has merged and no agent that writes to this run is open|0" \
  "$(ch_landed "$LL_OUT")|$(qe_tick | grep "^poker: LANDED T1 ")|$(printf '%s\n' "$LL_OUT" | grep -c 'follows the merge')"
anchor fn payload/scripts/lib/line.sh 'on the quick checks alone: %s' line_quick_words ''
RNSM="$(ns_world)"
LL_MUTANT="$ANCHOR_SED" LL_MUTANT_FN=line_quick_words ll_drive "$RNSM" T1 "$WORLD_ROOT/ns1m.out"; NS_BG=$!
ll_wait_file "$WORLD_ROOT/ns1m.out.rc" 1200 || ll_kill_bg "$NS_BG" "$RNSM"
KNSM="$(ll_field "$(ll_ev "$RNSM" published)" commit)"
expect_nonempty "(ns1m-pre) the mutant still lands T1" "$KNSM"
expect_eq "(ns1m) MUTANT the landed line without the quick-checks words: it says nothing of what it landed on, so (ns1) can fail" \
  "landed T1 $KNSM  — owed: stop wx-T1" "$(ch_landed "$(cat "$WORLD_ROOT/ns1m.out" 2>/dev/null)")"
expect_eq "(qw2) the sentence's words stand in one file of the code, on one line" "payload/scripts/lib/line.sh:1" \
  "$(cd "$REPO" && /usr/bin/grep -rcF 'quick checks alone' hooks payload/scripts | /usr/bin/grep -v ':0$')"

section "§SAME-RED: a red stands only when it fails at least one line and every one fails at the head too (AC-2.1)"
# The break search and a whole run's red judge a red against the head's by these logs. fails-when: a red with no FAIL
# line on either side reads the same red as the head's (sr1, sr1m); a red whose failing lines are a part of the head's
# is called new (sr2); lines are not counted one for one (sr3).
sr_log() { printf '%s\n' "${@:2}" > "$WORLD_ROOT/sr-$1.log"; printf '%s' "$WORLD_ROOT/sr-$1.log"; }
sr_same() { if _line_same_red "$1" "$2" > "$WORLD_ROOT/sr.out"; then printf 'same'; else printf 'new'; fi; printf '[%s]' "$(cat "$WORLD_ROOT/sr.out")"; }
SR_HEAD="$(sr_log head 'a died at the head' 'a.test.sh: 0/0 passed, 0 failed')"
SR_ROW="$(sr_log row 'a died on the row' 'a.test.sh: 0/0 passed, 0 failed')"
expect_eq "(sr1) no FAIL line on either side: the red is new, not the head's" "new[]" "$(sr_same "$SR_ROW" "$SR_HEAD")"
anchor fn payload/scripts/lib/line.sh 'END { exit !(n > 0 && x == 0) }' _line_same_red 'END { exit !(x == 0) }'
expect_eq "(sr1m) MUTANT _line_same_red without its non-empty test: two empty sets read the same (sr1 can fail)" "same[]" \
  "$( eval "$(declare -f _line_same_red | sed "$ANCHOR_SED")"; sr_same "$SR_ROW" "$SR_HEAD")"
expect_eq "(sr2) a red whose one failing line is one of the head's two is the head's red" "same[]" \
  "$(sr_same "$(sr_log two 'FAIL: two' 'a.test.sh: 1/2 passed, 1 failed')" "$(sr_log both 'FAIL: one' 'FAIL: two' 'a.test.sh: 0/2 passed, 2 failed')")"
printf 'FAIL: x\n' > "$WORLD_ROOT/sr-one.log"; printf '  FAIL: x\nFAIL: x  \n' > "$WORLD_ROOT/sr-two.log"
expect_eq "(sr3) counted one for one: a line failed twice against once is new, once against twice the same, each printing nothing" \
  "new[] same[]" "$(sr_same "$WORLD_ROOT/sr-two.log" "$WORLD_ROOT/sr-one.log") $(sr_same "$WORLD_ROOT/sr-one.log" "$WORLD_ROOT/sr-two.log")"

section "§END: a run has ended only on its own suite's end line, or the runner's row for it and the runner's Gating line (AC-2.2)"
# fails-when: another suite's end line ends the run, so a run that dies after printing it is judged (en1, en1m); the
# runner's row and Gating line do not end a run through tests/run.sh, or end it for a suite the run does not name (en2).
printf 'b.test.sh: 3/3 passed, 0 failed\n' > "$WORLD_ROOT/en-other.log"
expect_eq "(en1) another suite's end line is no end of a's run: its verdict is none, on rc 0 and rc 1" "none none" \
  "$(_line_verdict 0 "$WORLD_ROOT/en-other.log" a.test.sh) $(_line_verdict 1 "$WORLD_ROOT/en-other.log" a.test.sh)"
anchor fn payload/scripts/lib/line.sh 'index($0, s ": ") == 1 && substr($0, length(s) + 3)' _line_ended '$0 ~ /^[^ ]+: / && substr($0, index($0, ": ") + 2)'
expect_eq "(en1m) MUTANT the end line not anchored to the suite's own name: the run is judged red on rc 1 (en1 can fail)" "red" \
  "$( eval "$(declare -f _line_ended | sed "$ANCHOR_SED")"; _line_verdict 1 "$WORLD_ROOT/en-other.log" a.test.sh)"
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
# (ck3); the check takes no lock, so a second runs beside a live one (ck4); the check runs a test file (ck6).
# The driver runs the check in the foreground; entries are written by `ll_ready` with no carrier (`-`).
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
ck_kinds() { ll_all "$1" | awk -F'|' "$_LINE_FIELDS_AWK"'{ e = line_ev() } index(" ready candidate verdict published batch drain carry ", " " e " ") && !s[e]++ { print e }' | LC_ALL=C sort | paste -sd' ' -; }
expect_eq "(ck6) the landing wrote its ready, candidate and published lines, and no verdict, batch, drain or carry line" \
  "candidate published ready" "$(ck_kinds "$RK")"
LL_OUT="$( cd "$RK" && bash "$SPAWN" drain "$(ll_plan "$RK")" 2>&1 )"; LL_RC=$?
expect_eq "(ck7) drain is no verb: refused unknown-verb (exit 2), and the log still holds no drain line" "2 1 candidate published ready" \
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
expect_eq "(ck3) a row whose release judgment fails is returned by that check's name, and the other open row is not: exit 1, the head unmoved" \
  "1 T1:release-check $HK3" "$LL_RC $(ck_returned "$RK3") $(ll_head "$RK3")"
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

section "§CAUSE: a return is recorded under the name of the check that made it, with its part, and what it says is the refusal's own first line (AC-2.1)"
# fails-when: a check's return is written under another word than its name in LINE_CHECKS, or a refusal behind the first is
# not in also= (cz1 to cz8); a failure no check made is `refused` (cz9, cz9m); detail= says only where its words are.
# cz_world <file in T1's tree> <its text>: a world with T1 queued, its commit adding that file.
cz_world() {
  local r t
  r="$(ll_world)" || return 1; t="$r/.worktrees/T1"
  mkdir -p "$(dirname "$t/$1")" && printf '%s\n' "$2" > "$t/$1" && git -C "$t" add "$1" && git -C "$t" commit -qm "T1: $1" && ll_ready "$r" T1 - >/dev/null
  printf '%s' "$r"
}
cz_release() { printf '%s\n' "$2" > "$1/chk.sh"; printf 'release-check: bash chk.sh\n' >> "$1/.bionic/config.yaml"; git -C "$1" add chk.sh && git -C "$1" commit -qm "a release check"; }   # <root> <its text>
cz_said() { local e; e="$(ll_ev "$1" returned)"; printf '%s|%s|%s' "$(ll_field "$e" why)" "$(ll_field "$e" also)" "$(ll_field "$e" detail)"; }   # <root> -> why|also|detail of its one return
cz_in() { LL_OUT="$( cd "$1" && eval "$2" && line_check "$(ll_plan "$1")" T1 false 2>&1 )"; LL_RC=$?; }   # <root> <a change to the line's functions>

CZ="$(cz_world tests/lib/lint.sh 'printf "CLOCK tests/a.txt a sleep\nCOMMENT tests/a.txt a third\n"; exit 1')"; ll_check "$CZ" T1
expect_eq "(cz1) the project's lint: the first word of its first hit is the part, the other part in also=" \
  "1 lint:CLOCK|lint:COMMENT|CLOCK tests/a.txt a sleep" "$LL_RC $(cz_said "$CZ")"
expect_contains "(cz1) …the check named ahead of its words" $'CHECK T1 lint:CLOCK refused\nLINT T1 CLOCK tests/a.txt a sleep' "$LL_OUT"

CZ="$(cz_world lib/x.sh 'x=1')"; cz_release "$CZ" 'printf "size: 1/2\nrelease-check: copy: one text twice\nrefused-by: copies\nrelease-check: past its size\nrefused-by: size\n"; exit 1'
ll_check "$CZ" T1
expect_eq "(cz2) the release check: its first refused-by: line is the part, the next in also=, the detail the line it failed on" \
  "1 release-check:copies|release-check:size|release-check: copy: one text twice" "$LL_RC $(cz_said "$CZ")"
CZ="$(cz_world lib/x.sh 'x=1')"; cz_release "$CZ" 'printf "size: 1/2\nrelease-check: planted failure\nidentity: none\n"; exit 1'
ll_check "$CZ" T1
expect_eq "(cz3) one that names no part is release-check, the detail the line it failed on" "1 release-check||release-check: planted failure" "$LL_RC $(cz_said "$CZ")"

CZ="$(cz_world f.txt one)"; echo two > "$CZ/f.txt"; git -C "$CZ" add f.txt && git -C "$CZ" commit -qm "the head writes it too"
ll_check "$CZ" T1
expect_eq "(cz4) a conflict" "1 conflict||f.txt" "$LL_RC $(cz_said "$CZ")"

CZ_M="$WORLD_ROOT/cz-model"; mkdir -p "$CZ_M"; CZ_WHY="It builds a total again. $(printf 'word %.0s' $(seq 1 120))and that is the end of it."
jq -cn --arg r "{\"ok\": false, \"reason\": \"$CZ_WHY\", \"searched\": [{\"for\": \"x\", \"nearest\": \"lib/sum.sh:3\", \"same\": true}]}" '{result: $r}' > "$CZ_M/reply"
printf '#!/bin/sh\ncat > /dev/null; cat "${0%%/*}/reply"\n' > "$CZ_M/claude"; chmod +x "$CZ_M/claude"
CZ="$(cz_world lib/x.sh 'x=1')"; CZ_P="$PATH"; PATH="$CZ_M:$PATH"; ll_check "$CZ" T1; PATH="$CZ_P"
expect_match "(cz5) existing code named by the fresh model" "1 built||lib/sum.sh:3 — It builds a total again. *" "$LL_RC $(cz_said "$CZ")"
expect_contains "(cz5) …the whole objection in the check's words, past the length the log's line keeps" \
  $'BUILT T1 lib/sum.sh:3\nobjects: '"$CZ_WHY" "$LL_OUT"

CZ="$(cz_world tests/z.sh "# $(printf 'wave %s' 9) says so")"; mkdir -p "$CZ/.worktrees/T1/tests/lib"
printf 'exit 3\n' > "$CZ/.worktrees/T1/tests/lib/lint.sh"; git -C "$CZ/.worktrees/T1" add tests && git -C "$CZ/.worktrees/T1" commit -qm "T1: a lint that cannot run"
ll_ready "$CZ" T1 - >/dev/null; cz_release "$CZ" 'echo asked > "$BIONIC_CHECK_PROJECT/.bionic/asked"; exit 1'; ll_check "$CZ" T1
expect_eq "(cz6) two checks refuse: the first in the list's order is why=, the one that could not run is in also=, and the release check behind them is not asked" \
  "1 comment-rule|lint|tests/z.sh:1 wave no" "$LL_RC $(cz_said "$CZ") $([ -e "$CZ/.bionic/asked" ] && echo asked || echo no)"
expect_contains "(cz6) …each check's words printed at once" "CHECK T1 lint could not run" "$LL_OUT"

CZ="$(cz_world f.txt one)"; mkdir -p "$CZ/.bionic/docs/record/wave-x"; printf '## Open\n\n- lib/a.sh:1 left\n' > "$CZ/.bionic/docs/record/wave-x/T1.md"
ll_check "$CZ" T1
expect_match "(cz7) what the publish asks again returns by its name too" "2 record||open-place row=T1 *lib/a.sh:1 left*" "$LL_RC $(cz_said "$CZ")"
CZ="$(cz_world f.txt one)"; cz_in "$CZ" '_line_moved() { printf /co; }'
expect_eq "(cz8) a checkout that moved" "1 checkout-moved||/co" "$LL_RC $(cz_said "$CZ")"

cz_no_tree() { CZ="$(cz_world f.txt one)"; rm -rf "$CZ/.bionic/tmp/landing"; mkdir -p "$CZ/.bionic/tmp"; : > "$CZ/.bionic/tmp/landing"; }
cz_no_tree; ll_check "$CZ" T1
expect_eq "(cz9) a failure no check made: the word of its last refusal, and what that refusal says" \
  "2 landing-tree-unavailable||root=$CZ" "$LL_RC $(cz_said "$CZ")"
anchor fn payload/scripts/lib/line.sh '_line_why "${WT_REFUSED%% *}" "${WT_REFUSED#* }"' _line_return '_line_why refused "its words in ${LINE_RETURN_LOG}"'
cz_no_tree; cz_in "$CZ" 'eval "$(declare -f _line_return | sed "$ANCHOR_SED")"'
expect_match "(cz9m) MUTANT the return of any failure written refused: (cz9) can fail" "2 refused||its words in *" "$LL_RC $(cz_said "$CZ")"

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
expect_eq "(rd1) a row whose lint line is a pipeline is returned once by its check (exit 1), why= the lint and its part, its detail the line with the bar a slash" \
  "1 1 lint:BP BP tests/hit.txt printf x / grep -q x" \
  "${RD1_T1% *} $(ll_ev "$RD1" returned | grep -c '|row=T1|') $(ll_field "$(ll_ev "$RD1" returned)" why) $(ll_field "$(ll_ev "$RD1" returned)" detail)"
expect_eq "(rd2) …the other row's own check publishes it (exit 0), T1 the only return" \
  "T2 0 T1:lint:BP" "$(ll_ev "$RD1" published | sed 's/.*|row=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//') $PD_RC $(ck_returned "$RD1")"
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
expect_eq "(n2) …and the line carries the row to its landing on its quick checks, writing no verdict" "0|LANDED T1|" \
  "$LL_RC|$(printf '%s\n' "$LL_OUT" | grep '^LANDED ' | cut -d' ' -f1-2)|$(ll_ev "$RN" verdict)"
line_event "$(ll_plan "$RN")" verdict row=T1 commit=- suite=c.test.sh result=green log=- >/dev/null
expect_eq "(n2-pre) the verdict reader reads one once it is written in that log" "1" "$(ll_ev "$RN" verdict | grep -c '|suite=c.test.sh|')"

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
# fails-when: lib/worktree.sh `_wt_land_checks` keeps the past-judgment refusal for the born row (ba3), or admits a row the born rule does not name: unborn (ba1), regression-born (ba2); or a landed fix turns the question covered, so a second fix of the same finding is refused (ba4) or the waiver's ask closes with no reply and no passing reading (ba5); or a landing marks fixed another finding of a record its row answers (ba7, ba8), or its wrong mark cannot be taken back (ba10).
ba_step() { bash "$REPO/payload/scripts/reader.sh" "$1" step 2>/dev/null | sed -n 's/^n=//p'; }
ba_ready_rows() { ll_ev "$1" ready | sed -n 's/^[a-z]*\/v1|ev=ready|row=\([^|]*\)|.*/\1/p' | tr '\n' ' ' | sed 's/ $//'; }
RB="$(ba_world)"; PB="$(ll_plan "$RB")"
ba_owed() { ( cd "$RB" && bash -c '. "$1/owed.sh" && OWED_ROOT="$2" OWED_PLAN="$3" '"$1" _ "$REPO/payload/scripts/lib" "$RB" "$PB" "${@:2}" ) 2>/dev/null; }  # <script> [<arg>...] -> it run with lib/owed.sh over the run's register
ba_asks() { ba_owed 'owed_list' | cut -f1 | /usr/bin/grep -cx waive:structure; }  # -> how many waive:structure asks are open
ba_judged() {  # -> the judge's structure state, its evidence and its reason, `|` between
  bash -c '. "$1/proof.sh" && facts_state "$2" "$3"' _ "$REPO/payload/scripts/lib" "$PB" "$(ll_head "$RB")" 2>/dev/null \
    | awk -F'\t' '$1 == "review" && $2 == "structure" { print $5 "|" $6 "|" $7 }'
}
# Three reviews name one place twice each; T1 answers rev.md#1 and carries ev.md#1.
ba_log() { printf 'run/v1|ev=%s|at=2026-10-20T00:06:00Z\n' "$1" >> "$(ll_log "$RB")"; seal_fixture "$PB" "$(ll_log "$RB")"; }
# <record> <question> <result> -> the reading registered at the head
ba_read() { ba_log "proof|kind=review|head=$(ll_head "$RB")|evidence=record/wave-x/$1.md|question=$2|result=$3|scope=piece"; }
BA_D="$RB/.bionic/docs/record/wave-x"; for a in adv ev; do cp "$BA_D/rev.md" "$BA_D/$a.md"; done
ba_read adv adversarial fail; ba_read ev evidence fail; qa_verb "$RB" finding-move record/wave-x/ev.md#1 carried T1
# A later reading of adv.md, not registered, takes none of its places from the landing (ba7).
printf 'reviewed: %s..%s\nquestion: adversarial\n' "$(ll_head "$RB")" ffffffff >> "$BA_D/adv.md"
ba_owed 'owed_open waive:structure "waiver: structure" "proof-add: the structure review record/wave-x/rev.md failed"' >/dev/null
# The review's first finding is called to fix, and its second ships.
for a in 1=fix 2=defer; do ba_log "finding|ref=record/wave-x/rev.md#${a%=*}|to=${a#*=}|by=orchestrator|why=weighed"; done
expect_eq "(ba0) precondition: the run reads step 8 and the judge reads structure failing on rev.md" "8|failing|record/wave-x/rev.md|" \
  "$(ba_step "$PB")|$(ba_judged)"
ll_verb "$RB" T2
expect_eq "(ba1) an unborn row is refused (exit 2)" "2" "$LL_RC"
expect_contains "(ba1) …past-judgment, as before" "REFUSED reason=past-judgment why=current-8" "$LL_OUT"
ba_born "$RB" T2 "regression a.test.sh" floor
expect_contains "(ba2-pre) T2 carries the regression-born marker" "|ev=born|row=T2|reason=regression a.test.sh|finding=floor|" "$(cat "$(ll_log "$RB")")"
ll_verb "$RB" T2
expect_eq "(ba2) a row born of a regression's red is refused past-judgment too (exit 2)" "2 yes" \
  "$LL_RC $(printf '%s' "$LL_OUT" | grep -qF 'REFUSED reason=past-judgment why=current-8' && echo yes || echo no)"
# A fix of a finding lands only with its class and a planted case in its record.
world_fix_record "$RB" T1
ll_verb "$RB" T1
expect_eq "(ba3) the row born of the failing review's finding lands by ready at current 8 (exit 0)" "0" "$LL_RC"
expect_contains "(ba3) …printing LANDED" "LANDED T1 " "$LL_OUT"
expect_contains "(ba3) …published by the queue" "|row=T1|commit=$(ll_head "$RB")|kind=queue|" "$(ll_ev "$RB" published)"
expect_eq "(ba3) …the step never moved back" "8" "$(ba_step "$PB")"
expect_eq "(ba1-ba2) the refused rows entered nothing: the record's ready events are T1's alone (ba3 read the same extractor)" "T1" \
  "$(ba_ready_rows "$RB")"
expect_eq "(ba7) T1's landing marks fixed the finding carried to it and those of a third record at the same place, and no other finding of the two records it answers" "adv.md#1 adv.md#2 ev.md#1" \
  "$(ll_ev "$RB" finding | sed -n 's/.*wave-x.\(.*\)|to=fixed|.*/\1/p' | sort | paste -sd' ' -)"
ll_t3 "$RB" a.test.sh
ba_born "$RB" T3 "review S1 off" record/wave-x/rev.md#1
world_fix_record "$RB" T3
ll_verb "$RB" T3
expect_eq "(ba4) T1 answered the finding and no reading came after, so the question is still failing: a second row born of the same finding lands too (exit 0)" "0 yes" \
  "$LL_RC $(printf '%s' "$LL_OUT" | grep -qF 'LANDED T3 ' && echo yes || echo no)"
expect_eq "(ba5) AC-3.1 AC-3.3 with both fixes landed and no whole run past them, the judge reads the question failing, no fix confirmed, and the waiver's ask opened before them is still open" \
  "failing|record/wave-x/rev.md||1" "$(ba_judged)|$(ba_asks)"
qa_verb "$RB" waive structure --why 'the fixture takes the finding'
expect_eq "(ba6) AC-3.3 a waive of it is refused (exit 1), naming the decision, the question still failing and its ask open (ba5's extractors)" \
  "1|1|failing|record/wave-x/rev.md||1" "$QA_RC|$(/usr/bin/grep -c 'grants <k>=release-over' <<< "$QA_OUT")|$(ba_judged)|$(ba_asks)"
sed -i.b "/: 1 /d; s/^findings: 2/findings: 1/; s/fail$/flag/; s/[.][.].*/..$(ll_head "$RB")/" "$BA_D/rev.md"; ba_read rev structure flag
expect_eq "(ba8) a passing reading that names the second finding as not fixed covers the question" "covered||" "$(ba_judged)"
# A landing's mark on a fault it left makes the passing reading fail, so the person can take the mark back.
ba_log "finding|ref=record/wave-x/rev.md#2|to=fixed|row=T1|by=landing|landing=$(ll_head "$RB")"
ba_move() { qa_verb "$RB" finding-move record/wave-x/rev.md#2 "$@"; }
BA_WAS="$(ba_judged)"; ba_move fixed T3
expect_eq "(ba9) a wrong mark reads the question failing, and a move to a row is refused, naming the landing and the form that takes it back" \
  "failing|record/wave-x/rev.md||1|yes|yes" "$BA_WAS|$QA_RC|$(qa_says 'settled by the landing of T1')|$(qa_says "<fix|defer> --why '<why>'")"
ba_move defer --why 'T1 left it' --starter person
expect_eq "(ba10) by the person's call the mark is taken back (exit 0), the reason is in the log and the question reads covered" "0|T1 left it|covered||" \
  "$QA_RC|$(ll_field "$(ll_ev "$RB" finding | grep -F 'rev.md#2|to=defer|' | tail -1)" why)|$(ba_judged)"
ba_move fixed T3
expect_eq "(ba11) …and no landing holds the finding any more: a later move of it is taken" "0" "$QA_RC"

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

R="$(ll_rworld)"
# The whole run holds its request as a run does: killed, it ends it, so no later section meets an admitted holder.
rm -f "$WORLD_ROOT/v1-id"
( cd "$R" && . "$REPO/payload/scripts/lib/gate.sh" && gate_ask_here ll-v1 whole k && echo "$GATE_ASK_ID" > "$WORLD_ROOT/v1-id" \
  && trap 'kill "$S" 2>/dev/null; gate_end "$GATE_ASK_ID" 143; exit 143' TERM && { sleep 60 & S=$!; wait "$S"; } ) >/dev/null & V=$!
ll_wait_file "$WORLD_ROOT/v1-id"; V1="$BIONIC_GATE_DIR/requests/$(cat "$WORLD_ROOT/v1-id")"
kill $V; wait $V 2>/dev/null; ll_kill_drain "$R"
expect_eq "(v2) the killed whole run's request reads ended, rc 143" "1|rc=143" \
  "$(/usr/bin/grep -c '^ended=' "$V1" | tr -d ' ')|$(/usr/bin/grep '^rc=' "$V1")"

section "§WITHDRAW: a queued landing is withdrawn at once, with who withdrew it, and then lands nothing; a writer's tree and an agent are refused"
# T1 is queued, its check not yet started. fails-when: the withdrawal is a note no check reads, so T1's check publishes
# it (wd3); the act asks, or is written from a writer's tree or by an agent the wall lets through (wd1, wd2); it records
# no one or no way back (wd2); a row that landed is withdrawn again (wd4).
ll_gate_own withdraw
RQ="$(ll_rworld)"; HQ="$(ll_head "$RQ")"
ll_ready "$RQ" T1 - >/dev/null
worktree_mark "$RQ/.worktrees/T1" wx-T1
qa_verb "$RQ/.worktrees/T1" withdraw T1
expect_eq "(wd1) …from a writer's tree it is refused (exit 1), naming its way out, and writes nothing" "1|yes|0" \
  "$QA_RC|$(qa_says)|$(ret_n "$RQ" T1)"
expect_eq "(wd1) …and the Bash wall reads withdraw as a verb a dispatched agent may not run" "0|withdraw" \
  "$(QA_WL 'bash hooks/session-poker.sh withdraw T1')"
qa_verb "$RQ" withdraw T1
WQ="$(qa_last "$RQ" returned T1)"
expect_eq "(wd2) AC-6.1 AC-6.2 on the main thread: exit 0 with no question, T1's return written withdrawn, with who and the way back, and no message" \
  "0|0|withdrawn|$BIONIC_TEST_NAME|the writer of T1 says ready again|" \
  "$QA_RC|$(printf '%s' "$QA_OUT" | grep -c 'Ask them')|$(qa_fields "$WQ" why by undo latest)"
expect_eq "(wd2) …and the verb prints the way back" "yes" "$(qa_says 'withdraw — undo: the writer of T1 says ready again.')"
ll_check "$RQ" T1
expect_eq "(wd3) T1's check then starts nothing and publishes nothing: exit 0, no candidate, the head stands" "0|0|0|$HQ" \
  "$LL_RC|$(ll_ev "$RQ" candidate | grep -c '|row=T1|')|$(ll_ev "$RQ" published | grep -c '|row=T1|')|$(ll_head "$RQ")"
qa_verb "$RQ" withdraw T1
expect_eq "(wd4) a row with no landing on the line is refused (exit 1), naming its way out" "1|yes" \
  "$QA_RC|$(qa_says)"
ll_ready "$RQ" T2 "$(ll_carrier)" >/dev/null
line_event "$(ll_plan "$RQ")" published row=T2 "commit=$HQ" kind=queue by=- why=- >/dev/null
qa_verb "$RQ" withdraw T2
expect_eq "(wd4) …and a row that landed is landed already (exit 1), with no return written" "1|landed already|0" \
  "$QA_RC|$(printf '%s' "$QA_OUT" | grep -o 'landed already' | head -1)|$(ret_n "$RQ" T2)"
ll_kill_drain "$RQ"

finish
