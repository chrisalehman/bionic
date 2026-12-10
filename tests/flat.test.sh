#!/bin/bash
# tests/flat.test.sh — what a timed command costs does not grow with the log, and no count passes its ceiling: §BUDGET (the
# turn end folding the log four times is caught), §FLAT (the kept state and the log's edge), § LOAD (each key of
# SC_CEILING loads as much at 11,701 lines as at 1,914 and reads no log whole), §CEILING (SC_CEILING), §DOOR (a report
# over kept answers that cannot load says it could not tell).
# The speed copies take minutes and measure the committed head.
# Usage: bash tests/flat.test.sh

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
READER="${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh"
D="$(mktemp -d)/docs"; H="$(printf 'a%.0s' {1..40})"; G="$(printf 'b%.0s' {1..40})"; N9="$(printf 'f%.0s' {1..40})"
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/flat-test.XXXXXX")" && pwd -P)"
SPT="$BIONIC_SCRIPTS_DIR/tools/speed.sh"; SPD="$(mktemp -d)"
# The cases a later change still owes, one `<case>=<row>` a line: each runs and must fail, and once it passes it fails the
# suite until its line goes. A run may empty the list from the environment to see every case judged.
FLAT_OWED="${FLAT_OWED-L-LOAD=T63
LS-_proof_present=later
LS-_proof_findings_load=later
LS-reader_main=later
LS-line_standing_open=later}"
fl_owed() { printf '%s\n' "$FLAT_OWED" | awk -F= -v c="$1" '$1 == c { print $2; exit }'; }  # <case> -> the row owing it, or nothing
# fl_judge <case> <label> <figures> <command…> -> the case judged by the command; owed, the command must fail, and the case
# fails once it passes.
fl_judge() {
  local c="$1" l="$2" f="$3" r; shift 3; r="$(fl_owed "$c")"
  if [ -z "$r" ]; then if "$@" >/dev/null 2>&1; then ok "$l: $f"; else no "$l: $f" "command failed: $*"; fi
  elif "$@" >/dev/null 2>&1; then no "$c passes but is owed by $r: take it off the owed list" "$l: $f"
  else ok "OWED $c until $r: $f"; fi
}
fl_copy() {  # <lines> -> the folder of the speed tool's copies of a 100-row run of about <lines> lines, built once
  [ -d "$SPD/l$1/plain/snap" ] || SPEED_DIR="$SPD/l$1" bash "$SPT" build 100 "$1" > "$SPD/build-$1.log" 2>&1 || return 1
  printf '%s' "$SPD/l$1"
}
fl_why() { tail -1 "$SPD/build-$1.log"; }  # <lines> -> why that copy was not built
fl_keys() { ( . "$1" && printf '%s\n' $SC_CEILING ) 2>/dev/null | sed -n 's/^\([^=][^=]*\)=.*/\1/p'; }  # <ceilings file> -> its SC_CEILING's keys
# fl_count <copy> <key> [<as>] -> the key counted once on its copy, kept as <copy>/fl/<as>.line, the count line with the
# copy it ran on and the size of the log it started from (the copy's snapshot), and <as>.bytes, the count's reads; fl_f
# reads a field by its name.
fl_count() {
  local as="${3:-$2}" b l
  mkdir -p "$1/fl" && rm -f "$1"/*/out/"count-$2.bytes"
  l="$(SPEED_DIR="$1" bash "$SPT" count "$2" 2>/dev/null | sed -n '/^starts=/{p;q;}')"
  b="$(ls "$1"/*/out/"count-$2.bytes" 2>/dev/null | head -1)"
  if [ -n "$b" ]; then cp "$b" "$1/fl/$as.bytes"; else : > "$1/fl/$as.bytes"; fi
  b="${b%/out/*}"
  printf '%s copy=%s log_size=%s\n' "$l" "${b##*/}" "$(cat "$b"/snap/seal/*.log 2>/dev/null | wc -c | tr -d ' ')" > "$1/fl/$as.line"
}
fl_f() { awk -v f="$3=" '{ for (i = 1; i <= NF; i++) if (index($i, f) == 1) { print substr($i, length(f) + 1); exit } }' "$1/fl/$2.line" 2>/dev/null; }  # <copy> <as> <field>
FL_BY=loaded  # the count's field the load judgment reads
fl_within() { awk -v a="$1" -v b="$2" 'BEGIN { m = a / 100; if (m < 16384) m = 16384; exit !(a ~ /^[0-9]+$/ && b ~ /^[0-9]+$/ && b - a <= m) }'; }  # <short> <long>
# fl_whole <bytes file> <log size> -> 0 when no read is the log's size or more and none is a reader_lines or state_rebuild one
fl_whole() { awk -v L="$2" '$1 == "bytes" && ($2 == "reader_lines" || $2 == "state_rebuild" || $3 + 0 >= L + 0) { w = 1 } END { exit w || L !~ /^[0-9]+$/ }' "$1"; }
SCT="$(. "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh" && printf '%s' "$SC_CEILING")"
sc_ceil() { tr ' ' '\n' <<< "$1" | awk -F= -v k="$2" '$1 == k { print $2; exit }'; }
sc_judge() { local c; c="$(sc_ceil "$1" "$2")"; case "$c" in '') echo none ;; *[!0-9]*) echo nan ;; *) [[ $3 =~ ^[0-9]+$ ]] && [ "$3" -le "$c" ] && echo within || echo over ;; esac; }  # <table> <command> <starts>
cleanup() { rm -rf "$SANDBOX" "$SPD" "${D%/docs}"; }
trap cleanup EXIT
plan() {
  mkdir -p "$D/plans/epic-x" "$D/record/$1"; printf '# %s\n' "$1" > "$D/plans/epic-x/$1.plan.md"
  cat > "$(run_log "$D/plans/epic-x/$1.plan.md")"
}
. "$(dirname "$0")/lib/newest-bash.sh"
NEWEST_BASH="$(ht_newest_bash)"

section "BUDGET — the turn end folding the log four times is caught on the speed tool's copies"
# fails-when: the turn end folds the log four times, as at 2.6.0 (B0, planted in both copies), and its starts stay within
# the ceiling, its log reads at 11,701 lines stay within a tenth of those at 1,914, and its starts at 15 ms plus own work
# within half the deadline its wall cuts at (sc_deadline: the host's limit less the margin). Starts and bytes are the
# tool's `count`; own work is the best of three `time` runs less the starts at the start cost measured beside it.
BT_SH="$SANDBOX/budget.sh"
cat > "$BT_SH" <<'BT'
. "$1/tools/speed.sh" || exit 1
SPEED_DIR="$2"; SPEED_LOAD_WAIT=0; SPEED_HOOK_SHELL="$SP_BASH"
c="$(sp_count "$3" | sed -n '/^starts=/p')"; [ "${4:-}" != count ] || { printf '%s\n' "$c"; exit; }
w="$(sp_time "$3" 3 | sed -n 's/^median .* walls=\[\([0-9.]*\).*/\1/p')"
t0=$EPOCHREALTIME; for ((i = 0; i < 300; i++)); do x=$(/usr/bin/true); done; t1=$EPOCHREALTIME
printf '%s wall_s=%s start_ms=%s\n' "$c" "$w" "$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", (b - a) * 1000 / 300 }')"
BT
expect_true "BUDGET fixture: ${NEWEST_BASH:-no bash} keeps the clock the speed tool times with" \
  "${NEWEST_BASH:-false}" -c '[ -n "${EPOCHREALTIME:-}" ]'
FS="$(fl_copy 1900)"; FL="$(fl_copy 11700)"; BT_S="$FS"; BT_L="$FL"; BT_PLAN=.bionic/docs/plans/epic-01-fx/wave-01-fx.plan.md
for bt_n in 1914 11701; do
  BT_N="$(awk 'END { print NR }' "$(run_log "$SPD/l${bt_n%??}00/plain/proj/$BT_PLAN")" 2>/dev/null)"
  expect_true "BUDGET fixture: the tool's copy's log holds $bt_n lines (${BT_N:-none: $(fl_why "${bt_n%??}00")})" \
    test "${BT_N:-0}" -ge "$bt_n"
done
fl_copy x >/dev/null; expect_contains "B-WHY a copy not built says why in its builder's words" "are numbers" "$(fl_why x)"
bt_v() { printf '%s\n' "$2" | sed -n "s/.*$1=\\([0-9.]*\\).*/\\1/p"; }  # <key> <count line> -> its value
bt_log() { wc -c < "$(run_log "$1/plain/proj/$BT_PLAN")" | tr -d ' '; }
# bt_hook <hook> <label> <exit> <stderr witness> <starts reached> <whole reads> -> the planted fold caught
bt_hook() {
  local l s half o e sum n flat
  l="$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$BT_L" "$1" 2>&1 | tail -1)"
  s="$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$BT_S" "$1" count 2>&1 | tail -1)"
  half="$(/bin/bash -c '. "$1" && sc_deadline "$2" && echo "$SC_S"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh" "$1")"
  sum="$(printf '%s\n' "$l" | awk -v d="${half:-0}" '{ for (i = 1; i <= NF; i++) { split($i, kv, "="); v[kv[1]] = kv[2] } }
    END { own = v["wall_s"] - v["starts"] * v["start_ms"] / 1000; printf "%.2f %.2f %.2f", v["starts"] * 0.015 + own, own, d / 2 }')"
  n="$(bt_v starts "$l")"
  # past its whole reads, the long log costs at most a tenth over the short one
  flat="$(awk -v a="$(bt_v log_read "$l")" -v b="$(bt_v log_read "$s")" -v k="$6" -v x="$(bt_log "$BT_L")" -v y="$(bt_log "$BT_S")" \
    'BEGIN { if (a == "" || b == "") print "unread"; else if (a - k * x <= (b - k * y) * 1.1) print "flat"; else print "grows" }')"
  echo "hook-timeout: $2 $1: long $l; short $s → bytes $flat; starts at 15 ms plus own work, own work, half the deadline: $sum"
  o="$(cat "$BT_L/plain/out/count-$1.out" 2>/dev/null)"; e="$(cat "$BT_L/plain/out/count-$1.err" 2>/dev/null)"
  expect_regex "$2 $1 answered as at its far side: exit $3, the log read" "^starts=[1-9][0-9]* rc=$3 log_read=[1-9]" "$l"
  if [ "$4" = SILENT ]; then expect_eq "$2 $1 …silent" "" "$o$e"; else expect_contains "$2 $1 …$4" "$4" "$e"; fi
  set -- "$1" "$2" ${sum:-9 9 0} "$5" "$6"
  expect_true "$2 $1 folding the log four times is caught: ${n:-?} starts > $6, bytes $flat, or $3 s > $5 s" \
    awk -v n="${n:-0}" -v r="$6" -v f="$flat" -v b="$3" -v h="$5" 'BEGIN { exit !(n > r || f != "flat" || (h > 0 && b > h)) }'
}
for bt in "$BT_L" "$BT_S"; do cat >> "$bt/plain/proj/payload/scripts/lib/proof.sh" <<'PLANT'
f="$(declare -f proof_step_held)"; eval "_bt_held${f#proof_step_held}"
proof_step_held() {
  ( _proof_reader_load; ev="$(reader_events "$1")"; reader_events() { printf '%s\n' "$ev"; }
    for i in 1 2 3 4; do reader_facts "$1"; done ) >/dev/null 2>&1
  _bt_held "$@"
}
PLANT
done
expect_true "B0 meta: the plant wraps the long copy's proof_step_held" /bin/bash -c '. "$1/proof.sh" && declare -F _bt_held' _ "$BT_L/plain/proj/payload/scripts/lib"
bt_hook stop B0 0 SILENT "$(sc_ceil "$SCT" stop)" 0
for bt in "$BT_L" "$BT_S"; do git -C "$bt/plain/proj" checkout -q -- payload/scripts/lib/proof.sh; done

section "FLAT"
# fails-when: an answer from the kept state is not the reader's over the whole log, the late turn ends taken as their
# count, as when a question reads a fact the answers dropped; or a fold forward's state is not a rebuild's; a grown log
# is read again whole, as under a checksum of the file; 200 run, stop and late turn-end lines change the facts past
# their digits, as when each run line is kept as a fact (F-FACTS).
N=0; P="$D/plans/epic-x/flat.plan.md"; PL="$(mktemp -d)"; git init -q "${D%/*}"
fl() { printf 'run/v1|ev=%s|%s|at=2026-12-01T00:%02d:00Z\n' "$1" "$2" $((N += 1)); }
FA="$(fl step n=3; fl approval key=release; fl approval key=step3; fl ask 'key=approve:D1|sent=x|title=t'; fl approval 'key=standing.1|scope=approval:D*'
  fl ask key=decide:D2; fl published "row=T1|commit=$H|kind=queue"; fl dispatch 'row=T2|name=a'
  fl proof "kind=regression|head=$H|rc=0|evidence=e"; fl verdict "row=T1|commit=$H|suite=a.test.sh|result=green"
  fl debt 'concept=c|kind=k'; fl finding 'ref=F1|to=carried'; fl order 'act=given|said=go'; fl bind session=s1
  fl hand 'what=amend|why=w'; fl hand what=turn-end-unjudged; fl stop turn=1; fl run "log=a-1.log|head=$H|rc=1"; fl instruct 'id=I1|act=given|said=x')"
FB="$(fl cancel 'of=approval|key=release'; fl ask 'key=approve:D1|reply=yes'; fl step n=4; fl stop turn=2; fl approval 'key=D1|by=standing.1'
  fl approval 'key=standing.1|lifted=1'
  fl run "log=a-2.log|head=$H|rc=0"; fl cancel 'of=hand|what=amend|why=w'; fl published "row=T2|commit=$G|kind=queue")"
FB0="$FB"; FB="$FB$(awk -v h="$H" 'BEGIN { for (i = 1; i <= 200; i++) printf "\nrun/v1|ev=%s|at=2026-12-01T01:%02d:%02dZ", (i % 3 == 0 ? "run|log=a-" i ".log|head=" h "|rc=0" \
  : i % 3 == 1 ? "stop|turn=" i : "hand|what=turn-end-unjudged|why=late"), i / 60, i % 60 }')"
pk() { ( . "${READER%/*}/lib/present.sh" && for f in ${PLANT:-}; do . "$f"; done && "$@" ) 2>/dev/null; }
fq() {  # <whole|kept> -> each question's exit and answer, the late turn ends one count
  local q r; for q in step asks holds landed debts stop order instructions hands sessions verdicts findings statuses \
    'approved release' 'approved step3' "proof $H" "green $H"; do set -- "$1" $q
    o="$(w="$1" f="$2"; shift 2; if [ "$w" = whole ]; then pk "reader_q_$f" "$P" "$@"; else pk present_ask "$P" "reader_q_$f" "$P" "$@"; fi)"; r=$?
    printf '%s rc=%s %s\n' "$q" "$r" "$(printf '%s\n' "$o" | awk 'index($0, "|what=turn-end-unjudged|") { n += match($0, /[|]n=[0-9]+/) ? substr($0, RSTART + 3, RLENGTH - 3) : 1; next }
      { print } END { if (n) print "late=" n }')"; done; }
# The log is sealed at FA and grows by FB as an append grows it, the tool's copy first; its present is kept beside the copy.
fseal() { printf '%s\n' "$FA" | plan flat; seal_fixture "$P"; FK="$(ls "${D%/*}"/.git/bionic-seal/flat.*.log)"; ST="${FK%.log}.present"; }
fadd() { printf '%s\n' "$FB" >> "$FK"; }
fgrow() { fseal; pk present_at "$P"; fadd; }
fgrow; FC="$(fq kept)"; SC="$(cat "$ST")"; rm -f "$ST"; FR="$(fq kept)"
expect_eq "F3 meta: the kept state holds the facts, the cancel's approval gone" "release rc=1 |step3 rc=0 " \
  "$(printf '%s\n' "$FC" | sed -n 's/^approved //p' | paste -sd'|' -)"
expect_eq "F3-1 every answer from the kept state is the reader's own over the whole log" "$(fq whole)" "$FR"
expect_eq "F3-2 …after a fold forward from a shorter log, the answers and the state are a rebuild's" "$FR|$SC" "$FC|$(cat "$ST")"
ff() { printf '%s\n' "$@" | plan ff; pk eval 'PRESENT_STATE=- present_at "$D/plans/epic-x/ff.plan.md" && present_facts'; }
F0="$(ff "$FA" "$FB0")"; F1="$(ff "$FA" "$FB")"
expect_contains "F-FACTS meta: the late turn ends are one fact, their count" "|n=68|what=turn-end-unjudged|" "$F1"
expect_eq "F-FACTS 200 run, stop and late turn-end lines change the facts' digits alone" \
  "$(tr -d 0-9 <<< "$F0" | LC_ALL=C sort)" "$(tr -d 0-9 <<< "$F1" | LC_ALL=C sort)"
fs() { present_at "$P" && printf '%s|' "$PRESENT_WHOLE" && _present_lines act all run/v1 | grep standing; }
expect_eq "F3-4 the standing rulings appended after the present was kept are folded forward, in log order" \
  "|$(printf '%s\n' "$FA" "$FB" | grep 'key=standing')" "$(fgrow; pk fs)"
printf '%s\n' 'f="$(declare -f _present_fold)"; eval "_pf${f#_present_fold}"' \
  '_present_fold() { set -- "$1" "$2" "$3" "$4" "$(printf %s "$5" | grep -v "|ev=cancel|")" "${@:6}"; _pf "$@"; }' > "$PL/cancel"
PLANT="$PL/cancel" fgrow; expect_match "F3-3 a fold forward that drops a cancel before its offset answers otherwise" \
  "*approved release rc=0 *" "$(PLANT="$PL/cancel" fq kept | paste -sd' ' -)"
fgrow; E="$(printf '%s\n' "$FA" | tail -1)"; FW="$(printf '%s\n%s\n' "$E" "$FB" | wc -c | tr -d ' ')"; CT="$PL/count"; : > "$CT"; BIONIC_COUNT="$CT" pk present_at "$P"
expect_eq "F2 grown by $(printf '%s\n' "$FB" | wc -l | tr -d ' ') lines, the module reads the bytes past its offset and the edge alone" \
  "bytes present_at $FW" "$(grep '^bytes ' "$CT" | grep -v -e '^bytes present_load ' -e '^bytes reader_fold_load ' | paste -sd'|' -)"
# fails-when: the kept file holds a 0x1E or a NUL, or a fresh read of it takes more than the lines before its facts.
pk present_at "$P"; : > "$CT"; BIONIC_COUNT="$CT" pk present_at "$P"; SH="$(head -n $(($(sed -n '1s/.*|//p' "$ST") + 5)) "$ST" | wc -c)"
expect_eq "S2 no 0x1E or NUL in the kept file, and a fresh read takes its lines before the facts alone" "clean 1 0 yes" \
  "$(LC_ALL=C tr -d '\000\036' < "$ST" | cmp -s - "$ST" && echo clean) $(grep -c '^bytes present_load ' "$CT") $(awk -v h="$SH" '$2 == "present_load" && $3 > h + 0' "$CT" | grep -c .) $([ "$SH" -lt "$(wc -c < "$ST")" ] && echo yes)"
pg() { sed "$1" "${READER%/*}/lib/present.sh"; printf '_PRESENT_SRC=%q\n' "${READER%/*}/lib/present.sh"; }
pg 's/_present_edge "\$new" \$((pa - at)) "\$edge" "\$off" || off=""/off=""/' > "$PL/sum"; fgrow; : > "$CT"
BIONIC_COUNT="$CT" PLANT="$PL/sum" pk present_at "$P"
expect_match "F2-1 freshness by a checksum of the file, never folding forward, reads the log whole" "*bytes reader_events *" \
  "$(cmp -s "$PL/sum" "${READER%/*}/lib/present.sh" || grep '^bytes ' "$CT")"
# fails-when: a reader question opens the log itself, so a log grown by n lines is read whole again at the next ask.
# Each door asked once, the log grown, then asked again under the count: its answer is the whole reader's, and the
# bytes it read are the edge and the lines added.
fdoor() {  # <door> -> the step its question answers
  case "$1" in
    ask) bash -c '. "$1/lib/proof.sh" && _proof_ask "$2" reader_q_step "$2"' _ "${READER%/*}" "$P" ;;
    reader) bash "$READER" "$P" step ;;
    place) bash -c '. "$1/lib/proof.sh" && proof_step_held "$2" | grep "^n="' _ "${READER%/*}" "$P" ;;
    facts) bash -c '. "$1/lib/proof.sh" && proof_facts_at "$2" && _proof_facts_awk "index(\$0, \"run/v1|ev=step|\") == 1"' _ "${READER%/*}" "$P" ;;
    held) bash -c '. "$1/lib/proof.sh" && proof_hold_begin && _PROOF_FRESH=1 _proof_ask "$2" reader_q_step "$2"; proof_hold_end' _ "${READER%/*}" "$P" ;;
    *) f="$1"; [ "$f" != fresh ] || f="${READER%/*}/lib/present.sh"
      bash -c '. "$1/lib/proof.sh" && . "$3" && _PROOF_FRESH=1 _proof_ask "$2" reader_q_step "$2"' _ "${READER%/*}" "$P" "$f" ;;
  esac 2>/dev/null | sed -n 's/.*n=\([0-9]*\).*/\1/p' | tail -1
}
for door in ask reader place facts held fresh; do
  fseal; F0="$(fdoor "$door")"; fadd; : > "$CT"
  F1="$(BIONIC_COUNT="$CT" fdoor "$door")"
  expect_eq "F2-$door a question through $door, asked again after the log grew by $(printf '%s\n' "$FB" | wc -l | tr -d ' ') lines, answers the new step and reads the edge and those lines alone" \
    "3|4|present_at $FW" "$F0|$F1|$(awk '$1 == "bytes" && $2 !~ /^(present_load|reader_fold_load)$/ && $3 + 0 > m[$2] { m[$2] = $3 + 0 } END { for (x in m) print x, m[x] }' "$CT" | sort | paste -sd' ' -)"
done
# fails-when: a landing reader answers otherwise from the kept lines or answers than from the whole log at some prefix,
# as when a row made ready again after a return (line 11) is folded into its closed entry; an entry reader reads lines.
N=0; HP="$D/plans/epic-x/hist.plan.md"; HR="$(mktemp -d)"
HX="$(fl ready "row=T18|commit=$H|name=a|sid=s1|debt=a.test.sh"; fl carry "row=T18|commit=$H"; fl carry "row=T18|commit=$H"
  fl candidate "row=T18|commit=$G|base=$H"; for v in none none red; do fl verdict "row=T18|commit=$G|suite=a.test.sh|result=$v|log=$v.log"; done
  fl batch "id=b1|rows=T18,T15|commit=$G"; fl carry "row=T18|commit=$H"; fl returned "row=T18|commit=$H|why=red"
  fl ready "row=T18|commit=$H|name=a|sid=s1|debt=a.test.sh"; fl ready "row=T15|commit=$G|name=b"; fl returned "row=T15|commit=$G|why=x"
  fl ready "row=T15|commit=$H|name=b|tree=/t/T15"; fl returned "row=T15|commit=$G|why=x"; fl run "log=r.log|head=$H|rc=0|starter=person"
  fl stop 'turn=1|idle=T9'; fl room 'free=1|waiting=1'; fl check "state=waiting|row=T19"; fl verdict "row=T19|suite=a|result=none"; fl tree "commit=$H"
  fl verdict "row=T18|commit=$G|suite=a.test.sh|result=green|log=g.log|admitted=5"; fl published "row=T18|commit=$G|kind=queue"
  fl verdict "row=regression|commit=$G|suite=a.test.sh|result=green|log=r.log|admitted=-|kind=regression"; fl admitted "id=d1|suite=a.test.sh|token=t"
  fl hand "what=commit-unjudged|commit=$H|why=w"; fl standing "head=$G|suite=a.test.sh|cause=code|against=-"
  fl verdict "row=regression|commit=$H|suite=a.test.sh|result=red|log=rr.log|admitted=-|kind=regression"; fl ready "row=T19|commit=$H|name=c"
  fl verdict "row=T15|commit=$G|suite=a.test.sh|result=red|log=w.log|admitted=6|whole=$G"; fl published "row=T15|commit=$H|kind=queue|numbers=$N9"
  fl hand "what=bypass|act=unjudged commit $H|why=w")"
hist() {  # -> `<prefix> <fold>` per kept answer not the whole log's; |<folds answering>|<T18 open at 11>|<tree, published>
  printf 'Gating suites:\n  a.test.sh ✓ PASS\nGating: 1\n' > "$HR/r.log"; mkdir -p "${D%/*}/.bionic"; echo 'docs-root: docs' > "${D%/*}/.bionic/config.yaml"
  printf '%s\n' "$HX" | head -1 | plan hist; seal_fixture "$HP"
  printf '%s\n' "$HX" | tail -n +2 | bash -c '. "$1/lib/line.sh" && . "$1/lib/units.sh" && . "$1/lib/proof.sh" && . "$1/lib/patrol.sh" && . "$1/lib/gate.sh" && . "$3/poker/line.sh" && . "$1/lib/plan.sh" && . "$3/poker/plan.sh" && . "$3/poker/tick.sh" && _lr_reader || exit 9
    for f in ${PLANT:-}; do . "$f"; done; L="$2"; LT_REC="$L"; K="$(ls "$4"/.git/bionic-seal/hist.*.log)"; BIONIC_GATE_DIR="$7/gate"; line_verdict_event() { echo "$*"; }
    uj() { git() { case "$3" in merge-base) [ "${@: -1}" = HEAD ] ;; *) command git "$@" ;; esac; }; line_unjudged "$1" "$2" x; }
    cg() { line_published_event() { echo "$2" >&3; }; git() { [ "$3" = merge-base ] || command git "$@"; }; { _line_count_git "$1" "$L" "$2" "$3"; } 3>&1; }
    ro() { local g="$2"; line_head() { echo "$g"; }; _line_once() { LINE_RESULT=gate; }; line_event() { echo "$2 $3"; }; _line_red_owner "$1" "$L" T18 "$2" a.test.sh x.log - "$2"; echo "$LINE_RED"; }
    bf() { git() { case "$3" in rev-parse) echo "${6%^*}" ;; esac; }; _bfb_newest "$L" "$1" bh a.test.sh "${@:2}"; }; bs() { bf "$1" standing head; }; bv() { bf "$1" verdict commit; }; bw() { bf "$1" verdict commit whole; }
    gr() { plan_goals() { printf "t\tm\ta.test.sh §H\n"; }; _plan_theme_reads() { :; }; plan_goals_read "$1" "$L" -; }
    hf() { local f; for f in "_line_fold $L" "_line_entry_facts $L" "_line_none_logs $L T18 $6 a.test.sh" "_line_red_log $L T18 $6 a.test.sh" \
      "_line_proved $L a.test.sh $6 full" "_line_head_verdict $L $6 a.test.sh" "_line_declared $L T18 $6" "units_record_landings $L" "_lr_made $5 $7" \
      "_proof_regression_heads $5 $L" "_proof_records $4 $L" "proof_regression_fold $5 $4 $6 $7/r.log r.log" "proof_debts_read $L" \
      "_line_closed $L T18" "_gate_row_done $L T18 0 && echo done" "uj $5 $4" "cg $5 $4 $8" "ro $5 $6" "bs $4" "bv $4" "bw $4" "gr $5" "tick_room_last $L" "tick_ready_of T15" "tick_published_of T18" "tick_untold /dev/null"
      do case "$f" in ${HO:-*}) ;; *) continue ;; esac; printf "%s %s\n" "${f%% *}" "$(eval "$f" 2>/dev/null | sed "s/^[0-9]*	//" | paste -sd";" -)"; done; }
    n=1; while IFS= read -r l; do n=$((n + 1)); printf "%s\n" "$l" >> "$K"; line_held "$L" && bionic_need present.sh present_log && present_log "$L"
      w="$(present_log() { W=$1; }; present_read() { { printf "\035\n"; cat "$K"; } | awk -F"|" "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_PRESENT_MF_AWK$_PRESENT_ANSWER_AWK" |
        awk -F"|" "${@:1:$#-1}" "$_LINE_FIELDS_AWK"'"'"'$1 == "run/v1" && !_s { NR = 0; next } { _s = 1 }'"'"'"${!#}"; }; hf "$@")"; a="$(hf "$@")"; r="$(_PRESENT_ST=""; PRESENT_STATE=-; line_held "$L" && bionic_need present.sh present_log && present_log "$L"; hf "$@")"
      [ "$n" != 11 ] || o="$(_line_fold "$L" | cut -f1 | paste -sd, -)"; y="$y $(printf "%s\n" "$a" | sed -n "s/^\([^ ]*\) ..*/\1/p" | paste -sd" " -)"
      { diff <(printf "%s\n" "$w") <(printf "%s\n" "$a"); diff <(printf "%s\n" "$w") <(printf "%s\n" "$r"); } | sed -n "s/^> \([^ ]*\).*/$n \1/p" | sort -u; done
    printf "|%s|%s\n" "$(printf "%s\n" $y | sort -u | grep -c .)" "$o"' \
    _ "${READER%/*}" "$D/record/hist/run.log" "$BIONIC_HOOKS_DIR" "${D%/*}" "$HP" "$G" "$HR" "$N9" 2>&1; rm "${D%/*}/.bionic/config.yaml"; }
expect_eq "H1 every landing fold answers the same from the kept answers, folded forward and rebuilt, as from the whole log at every prefix" \
  "|26|T18" "$(hist | paste -sd' ' -)"
hp() { { sed 's#\$_PRESENT_ANSWER_AWK\$_PRESENT_WRITE_AWK#$_PLANT$_PRESENT_WRITE_AWK#' "${READER%/*}/lib/present.sh"; printf 'o=%q; n=%q; _PLANT=${_PRESENT_ANSWER_AWK/"$o"/$n}\n' "$@"; } > "$PL/hp"; PLANT="$PL/hp" hist; }
expect_match "H1-1 …where answers kept by a fold collapsing the row made ready again list nothing for it, and answer otherwise" \
  "*11 _line_fold*|*|" "$(HO="_line_fold*" hp 'if (!Y)' 'if (!(Y Z))' | paste -sd' ' -)"
h12() { HO="tick_*" hp "$@" | sed -n 's/^[0-9]* //p' | sort -u | paste -sd, -; }
expect_eq "H1-2 …a stale ret, wait or told, a byte off the log's, names a tick reader" \
  "tick_untold|tick_untold|tick_untold" "$(h12 'ready|published' published)|$(h12 candidate\|verdict candidate)|$(h12 'am("told|" $0)' 'am("told|" $0 " ")')"
sed -e '/"told|"/d;/"ret|row=/d;/"wait|row=/d' "${READER%/*}/lib/present.sh" > "$PL/old"
{ fl standing head=$G; fl published row=T1; fl published row=T2; } | plan old3; O3="$D/plans/epic-x/old3.plan.md"; seal_fixture "$O3"
td() { pk eval 'present_at "$O3" && present_read '\''$1 == "told"'\'' | grep -c .'; }
expect_eq "H1-3 a state of the old fold is rebuilt" "0 1" "$(PLANT="$PL/old" td) $(td)"
OL="$(run_log "$O3")"; tu() { bash -c '. "$1/lib/line.sh" && . "${3:-$BIONIC_HOOKS_DIR/poker/tick.sh}" && LT_REC=$2 tick_untold "$4"' _ "${READER%/*}" "$OL" "${2:-}" "$1" | grep -c ev=published; }
sed 's/t\[pk()\] = 1//' "$BIONIC_HOOKS_DIR/poker/tick.sh" > "$PL/tk"
expect_eq "H1-4 a told file of whole published lines tells no landing twice" "0 2 2" "$(tu "$OL") $(tu /dev/null) $(tu "$OL" "$PL/tk")"
ti() { BIONIC_LIB="${READER%/*}/lib" /bin/bash -c 'for f in line proof; do . "$BIONIC_LIB/$f.sh" || exit; done; [ -z "$2" ] || IFS=$(printf \\t)
  o=(-v a=1 -v b=2 "END { printf a b }"); line_answers "$1" "${o[@]}"; present_read "${o[@]}"; _proof_read "$1" "${o[@]}"' _ "$OL" "$@"; }
expect_eq "H1-5 a tab IFS moves no door" "121212121212" "$(ti)$(ti tab)"
# fails-when: the answers kept, folded forward or rebuilt, are not the log's fold at a prefix; a return resets the
# first ready (H2-1); a verdict repeated grows them.
N=0; fv() { fl verdict "row=$1|commit=$G|suite=$2|result=$3|log=$4${5:+|asked=1|admitted=$5}"; }
HA="$(fl ready row=T1; fl check "state=start|row=T1"; fl candidate "row=T1|commit=$G"; fv T1 a red r 1; fl returned row=T1
  fl check "state=stop|row=T1"; fl ready row=T2; fl ready row=T1; fl check "state=start|row=T1"; fl carry row=T1
  fl candidate "row=T1|commit=$G"; fv T1 a red r2 1; fl standing "head=$H|suite=a"; fv T1 a green g 1; fv T1 b none n -
  fl admitted "id=d1|row=T1"; fl void id=d1; fl published "row=T1|commit=$G"
  fl check "state=stop|row=T1"; fl check "state=start|row=T2"; fv T2 a green g2 1; fl published "row=T2|commit=$G")"
cat > "$SANDBOX/ans.sh" <<'ANS'
. "$1/present.sh" && . "${PLANT:-/dev/null}" || exit 9
L="$2"; K="$(ls "$3"/.git/bionic-seal/ans.*.log)"; add() { printf '%s\n' "$1" >> "$K"; }
kv() { printf '%s' "$a" | awk -F'|' -v OFS=, "$_LINE_FIELDS_AWK$1" | LC_ALL=C sort | paste -sd' ' -; }
n=1; while IFS= read -r l; do add "$l"; _PRESENT_ST=""; present_log "$L"; a="$(present_read '{ print }')"
  r="$(PRESENT_STATE=- present_log "$L" && present_read '{ print }')"
  w="$({ printf '\035\n'; cat "$K"; } | awk -F'|' "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_PRESENT_MF_AWK$_PRESENT_ANSWER_AWK")"
  [ "$a" = "$r" ] && [ "$a" = "$w" ] || printf '%s ' "$n"
  [ $((n += 1)) != 17 ] || s="$(kv '$1 == "seen" { print line_kv("suite"), line_kv("result"), line_kv("nones") }')"
done
printf '|%s|%s' "$s" "$(kv '$1 == "debt" { print "void" line_kv("void") }
  $1 == "attempt" { print line_kv("row"), line_kv("first"), line_kv("returns"), line_kv("checks"), split(line_kv("gates"), g, ","), split(line_kv("ran"), g, ",") }')"
b="$a"; add "$(yes "$(grep '|ev=verdict|' "$K" | tail -1)" | head -300)"; present_log "$L"; a="$(present_read '{ print }')"
printf '|bound %s %s' "$(printf '%s\n' "$a" "$b" | sed 's/|[no]=[0-9]*//g' | sort | uniq -u | grep -c .)" "$(kv '$1 == "verdict" { print line_kv("n") }')"
ANS
ans() { rm -f "${D%/*}"/.git/bionic-seal/ans.*; printf '%s\n' "$HA" | head -1 | plan ans; seal_fixture "$D/plans/epic-x/ans.plan.md"
  printf '%s\n' "$HA" | tail -n +2 | bash "$SANDBOX/ans.sh" "${READER%/*}/lib" "$D/record/ans/run.log" "${D%/*}" "$PL" 2>&1; }
IFS='|' read -r Q1 Q2 Q3 Q4 <<< "$(ans)"
expect_eq "H2 the kept answers, folded forward and rebuilt, are the log's fold at every prefix" \
  "|a,green, b,none,n|T1,2026-12-01T00:01:00Z,1796083500-1796083680,1796083320-1796083500,1796083740-1796084280,4,3 T2,2026-12-01T00:07:00Z,,1796084400-1796084520,1,1 void1" "$Q1|$Q2|$Q3"
expect_eq "H2-BOUND 300 more verdicts on one key change only n=" "bound 0 1 1 2 301" "$Q4"
sed 's/aa(K, "returns", U "-")/& ; as(K, "first", "")/' "${READER%/*}/lib/present.sh" > "$PL/first"
expect_match "H2-1 …where a fold resetting the first ready at a return answers the second" "*T1,2026-12-01T00:08:00Z,*" \
  "$(cmp -s "$PL/first" "${READER%/*}/lib/present.sh" || PLANT="$PL/first" ans)"
# fails-when: the other answers folded a line at a time are not the log's fold at a prefix; two uses of one key in one
# second are two answers; the minutes are not _sitrep_span_minutes', as when summed in arrival order (H3); 300 more run,
# stop, room and late turn-end lines grow the answers past their digits, as when each stop is kept (H3-BOUND).
cat > "$SANDBOX/b3.sh" <<'B3'
. "$1/present.sh" && . "${PLANT:-/dev/null}" || exit 9
f() { awk -F'|' "$_LINE_FIELDS_AWK$_TIME_ISO_AWK$_PRESENT_MF_AWK$_PRESENT_ANSWER_AWK"; }
g() { printf 'run/v1|ev=%s|%s|at=2026-12-02T%02d:%02d:00Z\n' "$1" "$2" $((M / 60)) $((M % 60)); M=$((M + ${3:-1})); }
_lr_reader() { :; }; reader_log() { :; }; line_answers_v3() { printf '%s\n' "$a" | awk -F'|' "${@:2:$#-2}" "$_LINE_FIELDS_AWK${@: -1}"; }; line_answers() { line_answers_v3 "$@"; }
x=(T5 '' T5 T5); y="$(g stop state=decline; for i in {1..40}; do g stop "turn=$((i % 3))|idle=${x[i % 4]}"; done
  for i in {1..20}; do g room "free=1|waiting=$((i % 2))" $((i == 9 ? -3 : 1)); done
  g run "log=regression-run-1.log|rc=0"; g run log=x.log; g run "log=p.log|answers=AC-1"; g run "log=point-run-T2-b.log|point=T2"; g proof "kind=point|evidence=point-run-T2-b.log"; g hand what=turn-end-unjudged
  g hand what=amend; g waiver question=q; g finding ref=F1; g instruct id=I1; g approval "key=standing.1|scope=D*"
  g approval "key=D1|by=standing.1|said=s" 0; g approval "key=D1|by=standing.1|said=s"; g ruling "id=R1|recorded=1|text=t"
  g ruling "id=R1|pushed=2|call=c"; g ruling "id=R1|pushed=3"; g dispatch "row=T1|name=a"; g dispatch "row=T1|name=b"; g decision "entry=Δ0|d=D1"
  g born "row=T3|reason=r"; g unborn "row=T3|why=y"; g width key=k; g ask "key=approve:D1|sent=x|title=t"; g ask "key=decide:D1|answer=yes"
  g ask "key=decide:D1|reply=yes"; g proof "kind=inherited|suite=a")"
while IFS= read -r l; do w="$w$l"$'\n'; a="$(printf '%s\035\n%s\n' "${a:+$a$'\n'}" "$l" | f)"; [ "$a" = "$(printf '\035\n%s' "$w" | f)" ] || p="$p ${l:10:12}"; done <<< "$y"
eval "$(sed -n '/^_sitrep_span_minutes()/,/^}/p' "$2")"; run_open() { return 1; }
_PATROL_ISO_AWK="$_TIME_ISO_AWK"; s() { printf '%s\n' "$a" | awk -F'|' "$_LINE_FIELDS_AWK$1"; }
eval "$(sed -n '/^sitrep_whole_runs()/,/^}/p' "$2")"; w9="$(sitrep_whole_runs -)"
printf '%s|%s|%s %s|%s|' "$p" "$(s '{ print $1 }' | sort | uniq -c | xargs)" "$(_sitrep_span_minutes - stop)" \
  "$(_sitrep_span_minutes - room)" "$(s '$1 == "sum" { printf "%d %s ", (line_kv("t") + 30) / 60, line_kv("n") }')"
b="$a"; a="$(printf '%s\n\035\n' "$a"; for i in {1..75}; do g run log=x.log; g stop "turn=1|idle=T5"; g room "free=1|waiting=0"; g hand what=turn-end-unjudged; done)"
a="$(printf '%s\n' "$a" | f)"; r() { sed '/^count|of=run|/s/|e=[-0-9,]*//' <<< "$1" | tr -d 0-9; }; e() { awk -F'|' "$_LINE_FIELDS_AWK"'$1 == "count" && line_kv("of") == "run" { print split(line_kv("e"), q, ",") }' <<< "$1"; }
printf 'bound %s %s+%s|' "$([ "$(r "$a")" = "$(r "$b")" ] && echo same)" "$(s '$1 == "count" { printf "%s ", line_kv("n") }')" $(($(e "$a") - $(e "$b")))
a="$(printf '\035\n%s\n' "$(M=0; g stop 'turn=1|idle=a' 10; g stop 'turn=2|idle=' 10; g stop 'turn=3|idle=b')" | f)"
time_now() { echo 1796171220; }
printf '%s %s|%s' "$(_sitrep_span_minutes - stop)" "$(run_open() { return 0; }; _sitrep_span_minutes - stop)" "$w9"
B3
b3() { PLANT="${1:-}" bash "$SANDBOX/b3.sh" "${READER%/*}/lib" "$BIONIC_HOOKS_DIR/poker/sitrep.sh" 2>&1; }
IFS='|' read -r Q1 Q2 Q3 Q4 Q5 Q6 Q7 <<< "$(b3)"
expect_eq "H3 the answers folded line by line are the whole log's at each prefix: one use a key, the sitrep's minutes" \
  "|6 act 1 ask 2 count 1 inherited 2 last 7 one 1 proof 3 run 2 sum 1 use|2 4 8 20|2 4 8 20 " "$Q1|$Q2|$Q3|$Q4"
expect_eq "H3-BOUND 300 more run, stop, room and late turn-end lines change the answers' digits alone, and add one time for each of the 75 run lines" "bound same 79 76 +75" "$Q5"
sed 's#lv("kind") ~ /^(regression|point)\$/#lv("kind") == "regression"#' "${READER%/*}/lib/present.sh" > "$PL/pt"
expect_eq "H3-RUNS a point run its proof cites has a result, none where the fold keeps regression proofs alone" "2 3" \
  "$(awk '{ print $5 }' <<< "$Q7") $(b3 "$PL/pt" | awk -F'|' '{ split($NF, w, " "); print w[5] }')"
expect_eq "H3-OPEN …an open run's last stop runs to now" "10 3 17 3" "$Q6"
# fails-when: a line reader over the answers proves a green the gate never admitted, or orders verdicts written in one
# second by their time, not their place; the fold drops a verdict's admitted or whole, a landing's numbers commit, or
# the verdict's place; a closed entry's words change; a carried green loses its promise or actual.
C9="$(printf 'c%.0s' {1..40})"; A9="$H"; X9="$(printf 'e%.0s' {1..40})"
VO="$(vl() { printf 'run/v1|ev=%s|%s|at=2026-12-01T00:01:00Z\n' "$1" "$2"; }; vd() { vl verdict "row=$1|commit=$C9|suite=$2|result=$3|log=l${4:+|$4}"; }
  vl ready "row=T1|commit=$X9|debt=g|name=n"; vd T1 a green admitted=-; vd T2 b green admitted=5; vd regression c green 'admitted=-|kind=regression'
  vd T3 d green; for s in e:red e:green f:green f:red g:red g:green g:red h:green h:red; do vd T1 "${s%:*}" "${s#*:}" admitted=1; done
  vd T1 h green 'admitted=1|promised=p|actual=q'; vl returned "row=T1|commit=$X9|why=red|log=line/T1.check.log"; vl ready "row=T1|commit=$X9|debt=g|name=n"
  vl ready "row=T5|commit=$A9|name=a"; vl returned "row=T5|commit=$A9|why=red|log=line/T5.check.log"; vl ready "row=T6|commit=$A9|name=b"
  vl published "row=T6|commit=$A9|kind=queue|numbers=$N9"; vl verdict "row=T7|commit=$X9|suite=x.test.sh|result=red|log=w|whole=$X9")"
cat > "$SANDBOX/vo.sh" <<'VOS'
. "$1/line.sh" && . "$1/present.sh" && . "${PLANT:-/dev/null}" && . "$2/poker/plan.sh" || exit 9
V="$3/run.log"; C="$4"; git() { case "$3" in rev-parse) echo "${6%^*}" ;; esac; }
for s in a b c d e f g h; do _line_proved "$V" "$s" "$C" >/dev/null && printf %s "$s"; done; ln -s "$V" "$3/link.log"
_line_proved "$3/link.log" b "$C" >/dev/null && printf '!'; printf '|'
printf %s "$(for s in e f g h; do _line_head_verdict "$V" "$C" "$s" | cut -f1; done | paste -sd' ' -)"
printf '|%s rc=%s' "$(_line_declared "$V" T1 "$C")" "$?"
_line_debt() { :; }; _line_growth() { :; }; _line_stops() { :; }; _line_owed() { :; }; line_published_event() { echo "$2" >&3; }
for r in T5 T6; do printf '|%s rc=%s' "$(_line_closed "$V" "$r")" "$?"; done
n() { { _line_count_git "$3/p" "$V" "$3" "$1"; } 3>&1; }; printf '|%s;%s' "$(n "$5")" "$(n "$4")"
printf '|%s' "$(_bfb_newest "$V" "$3" bh x.test.sh verdict commit whole | tr '\t' ' ')"
_line_verdict_put() { echo "$4 $5 $6 $7 $8 $9" >&3; }; printf '|%s\n' "$({ _line_carry_greens "$3/p" "$V" T1 "$C" x; } 3>&1 | paste -sd';' -)"
VOS
vo() { rm -rf "$SANDBOX/v"; mkdir -p "$SANDBOX/v"; printf '%s\n' "$VO" > "$SANDBOX/v/run.log"; bash "$SANDBOX/vo.sh" "${READER%/*}/lib" "$BIONIC_HOOKS_DIR" "$SANDBOX/v" "$C9" "$N9" 2>&1; }
vp() { sed "$1" "${READER%/*}/lib/present.sh" > "$PL/v$2"; cmp -s "$PL/v$2" "${READER%/*}/lib/present.sh" || PLANT="$PL/v$2" vo; }
IFS='|' read -r V1 V2 V3 V4 V5 V6 V7 V8 <<< "$(vo)"
expect_eq "V1 a green the gate never admitted proves nothing beside a whole run's, the newest verdict of one second decides, and a link proves nothing" "bcdeh" "$V1"
expect_eq "V2 …the newest green or red at a commit is the last written in its second" "green red red green" "$V2"
expect_eq "V3 a row made ready again owes its debt when the debt suite's newest verdict of one second is red" "g rc=0" "$V3"
expect_eq "V4 a closed entry prints RETURNED with its why and log, or LANDED with its commit" \
  "RETURNED T5 red line/T5.check.log rc=1|LANDED T6 $A9 rc=0" "$V4|$V5"
expect_eq "V5 a head the line named as a landing's numbers commit is not counted as a git merge; another head is" ";row=T1" "$V6"
expect_eq "V6 a whole run's red backs its floor at the commit it names" "$X9 T7" "$V7"
expect_eq "V7 a green carried to a rebuilt candidate keeps its log, admission, promise and actual" \
  "a green l - - -;e green l 1 - -;h green l 1 p q" "$V8"
expect_match "V1-1 …where the fold keeps no admitted, the unadmitted green proves" "abcdeh|*" "$(vp 's/split("admitted /split("/' adm)"
expect_match "V2-1 …where the fold keeps no place, no verdict of the second is read" "|| rc=1|*" "$(vp 's/ as(X, "o", ag("count|of=verdict", "n"))//' ord)"
expect_match "V5-1 …where the fold keeps no numbers commit, the line's own head is counted" "*|row=T1;row=T1|*" \
  "$(vp 's/ ((V = lv("numbers")) == "" ? "" : "|numbers=" V)//' num)"
expect_match "V6-1 …where the fold keeps no whole, no red backs it" "*|;row=T1||*" "$(vp 's/kind whole/kind/' who)"
# fails-when: the landing report reads the log whole again once grown.
ldoor() { bash -c '. "$1/lib/line.sh" && . "$1/lib/patrol.sh" && . "$2/poker/line.sh" && landing_report "$3" / no | sed -n "s/^landings: queue=\([0-9]*\).*/\1/p"' _ "${READER%/*}" "$BIONIC_HOOKS_DIR" "$P" 2>/dev/null; }
fseal; F0="$(ldoor)"; fadd; : > "$CT"; F1="$(BIONIC_COUNT="$CT" ldoor)"
expect_eq "F2-report the landing report, read again after the log grew, reads the edge and the new lines alone" \
  "1|2|present_at $FW" "$F0|$F1|$(awk '$1 == "bytes" && $2 !~ /^(present_load|reader_fold_load|present_read|state_load|lists_load)$/ && $3 + 0 > m[$2] { m[$2] = $3 + 0 } END { for (x in m) print x, m[x] }' "$CT" | sort | paste -sd' ' -)"
# fails-when: the key is a shell's own print, or has no fold program.
xs() { ( . "$SPT"; sp_cmd stop "$FS"; c="$FS/plain"; i="$(sp_input "$c" stop)"; sp_restore "$c"
  for s in /bin/bash "$SP_BASH" /bin/bash; do : > "$c/xs"; sp_env "$c" BIONIC_COUNT="$c/xs" "$s" hooks/stop.sh < "$i" >/dev/null 2>&1; printf '%s %s|' "$("$s" -c 'echo $BASH_VERSION')" \
    "$(awk '$2 == "present_at" { a = 1 } $2 == "reader_events" { w++ } END { print a w + 0 }' "$c/xs")"; done; sp_restore "$c" ); }
expect_regex "X1 a stop under /bin/bash, the tool's bash, /bin/bash reads forward the state the other wrote" '^([^ ]+ 10[|]){3}$' "$(xs)"
pc() { : > "$CT"; BIONIC_COUNT="$CT" PLANT="${1:-}" pk present_at "$P"; grep -c '^bytes reader_events ' "$CT"; }
echo '_READER_FACTS_AWK+=" "' > "$PL/prog"; fseal; pk present_at "$P"
expect_eq "X2 a fold program changed, the kept state is folded whole; unchanged, read" "0 1" "$(pc) $(pc "$PL/prog")"
# fails-when: the release base walks the tags one git start each, or a git without the ahead-behind atom finds another base.
RBR="$(mktemp -d)"; mkdir -p "$RBR/bin" "$RBR/r/docs/plans/x"; git -C "$RBR/r" init -q -b main
rbc() { git -C "$RBR/r" commit -q --allow-empty -m "$1"; }
rbc a; git -C "$RBR/r" tag v1; rbc b; git -C "$RBR/r" tag -a v2 -m v2; rbc c
git -C "$RBR/r" tag v3; git -C "$RBR/r" checkout -q -b side; rbc d; git -C "$RBR/r" tag v9; git -C "$RBR/r" checkout -q main
printf -- '---\nintegration-branch: main\n---\n# w\n' > "$RBR/r/docs/plans/x/w.plan.md"
printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/calls"\ncase "$*" in *ahead-behind*) [ -z "${RB_OLD:-}" ] || exit 128 ;; esac\nexec "%s" "$@"\n' \
  "$RBR" "$(command -v git)" > "$RBR/bin/git"; chmod +x "$RBR/bin/git"
rb() {  # [old] -> the release base at the main tip and from where, then how many git starts walked the tags
  : > "$RBR/calls"; ( PATH="$RBR/bin:$PATH"; export RB_OLD="${1:-}"; . "${READER%/*}/lib/worktree.sh" \
    && release_base "$RBR/r/docs/plans/x/w.plan.md" "$RBR/r" "$(git -C "$RBR/r" rev-parse main)" && printf '%s|%s' "$RB_BASE" "$RB_FROM" ) 2>/dev/null
  printf '|%s' "$(/usr/bin/grep -cE '^-C .* (for-each-ref|tag --merged|rev-parse --verify|merge-base|rev-list --count)' "$RBR/calls")"; }
RBV="$(git -C "$RBR/r" rev-parse 'v2^{commit}')"
expect_eq "RB-1 the nearest tag merged into the branch, the head's own and a side branch's left out, read in one git start" "$RBV|tag v2 on main|1" "$(rb)"
expect_eq "RB-2 a git without the ahead-behind atom walks each tag and finds the same base" "$RBV|tag v2 on main|yes" \
  "$(rb old | awk -F'|' '{ print $1 "|" $2 "|" ($3 > 3 ? "yes" : $3) }')"


section "LOAD — each key of SC_CEILING loads at 11,701 lines within max(1%, 16384) of what it loads at 1,914"
# fails-when: a timed command loads more on the longer log than a hundredth of its load on the shorter one, or 16,384
# bytes, whichever is more, as when the kept state keeps a line per past event of a kind a real run grows (L-<key>); it
# reads the 11,701-line log whole, or rebuilds the kept state (L-WHOLE <key>); a whole read planted on the tick's path is
# judged within, as when the judge reads another field than loaded= (L-PLANT). Every key is counted once a length, from
# the table's own keys, on copies whose padding draws a real run's event mix; every judgment below reads those runs.
FL_KEYS="$(fl_keys "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh")"
for k in $FL_KEYS; do fl_count "$FS" "$k"; fl_count "$FL" "$k"; done
FL_N="$(printf '%s\n' $FL_KEYS | grep -c .)"
expect_eq "L meta: the table names its keys, each counted at both lengths" "$FL_N $FL_N" \
  "$(ls "$FS"/fl/*.line 2>/dev/null | grep -c .) $(ls "$FL"/fl/*.line 2>/dev/null | grep -c .)"
expect_true "L meta: the table's keys are read, $FL_N of them" test "$FL_N" -ge 19
FL_OVER=""
for k in $FL_KEYS; do
  a="$(fl_f "$FS" "$k" "$FL_BY")"; b="$(fl_f "$FL" "$k" "$FL_BY")"
  expect_regex "L meta: $k's count reads $FL_BY= at both lengths" '^[0-9]+ [0-9]+$' "$a $b"
  f="$a at 1,914, $b at 11,701: +$((${b:-0} - ${a:-0})), allowed $(awk -v a="${a:-0}" 'BEGIN { m = a / 100; printf "%d", (m < 16384 ? 16384 : m) }')"
  if [ -n "$(fl_owed L-LOAD)" ]; then fl_within "$a" "$b" && echo "  L-$k within: $f" || { echo "  L-$k over: $f"; FL_OVER="$FL_OVER $k"; }
  else fl_judge "L-$k" "L-$k loads at 11,701 within max(1%, 16384) of 1,914" "$f" fl_within "$a" "$b"; fi
  fl_judge "L-WHOLE:$k" "L-WHOLE $k reads no log whole at 11,701 lines and rebuilds no state" \
    "$(awk '$1 == "bytes" { n++; if ($3 + 0 > m) { m = $3 + 0; w = $2 } } END { printf "%d reads, the largest %s %d", n, w, m }' "$FL/fl/$k.bytes") of a $(fl_f "$FL" "$k" log_size)-byte log" \
    fl_whole "$FL/fl/$k.bytes" "$(fl_f "$FL" "$k" log_size)"
done
[ -z "$(fl_owed L-LOAD)" ] || fl_judge L-LOAD "L-LOAD all $FL_N keys load at 11,701 within max(1%, 16384) of 1,914" \
  "over:${FL_OVER:- none}" test -z "$FL_OVER"
# The plant: one whole read of the log added on the tick's path in both copies, counted, and taken out.
FL_PLANT='    bionic_need reader.sh reader_events && reader_events "$POKER_RUN_PLAN" >/dev/null'
fl_plant() {  # <copy> -> the plant's count kept as tick-plant; prints `<clean before> <planted> <clean after>`
  local p="$1/plain/proj" t="$1/plain/proj/hooks/poker/tick.sh" n
  printf '%s ' "$([ -z "$(git -C "$p" status --porcelain)" ] && echo clean)"
  awk -v l="$FL_PLANT" '{ print } index($0, "[ -z \"$LT_REC\" ] || bionic_need line.sh line_answers") { print l }' "$t" > "$SANDBOX/tick.sh" \
    && cat "$SANDBOX/tick.sh" > "$t"; n="$(grep -cF "$FL_PLANT" "$t")"
  fl_count "$1" tick tick-plant; git -C "$p" checkout -q -- .
  printf '%s %s\n' "$n" "$([ -z "$(git -C "$p" status --porcelain)" ] && echo clean)"
}
expect_eq "L-PLANT meta: each copy clean before the plant, planted once, clean after" "clean 1 clean|clean 1 clean" "$(fl_plant "$FS")|$(fl_plant "$FL")"
PS="$(fl_f "$FS" tick-plant "$FL_BY")"; PL2="$(fl_f "$FL" tick-plant "$FL_BY")"; US="$(fl_f "$FS" tick "$FL_BY")"; UL="$(fl_f "$FL" tick "$FL_BY")"
LG=$(( $(fl_f "$FL" tick log_size) - $(fl_f "$FS" tick log_size) ))
expect_false "L-PLANT a reader_events read planted on the tick's path: the tick reads over its allowance ($PS at 1,914, $PL2 at 11,701)" fl_within "$PS" "$PL2"
expect_true "L-PLANT …and its growth passes the unplanted tick's by the log's growth: $((${PL2:-0} - ${PS:-0})) against $((${UL:-0} - ${US:-0})) + $LG" \
  test "$(( (${PL2:-0} - ${PS:-0}) - (${UL:-0} - ${US:-0}) ))" -ge "$LG"
expect_false "L-WHOLE meta: the planted tick's whole read is named" fl_whole "$FL/fl/tick-plant.bytes" "$(fl_f "$FL" tick log_size)"
# fl_mut <copy> <as> <line> <awk program over l> -> the close counted once with the awk program's edit of close-out.sh (l the line it
# lays), kept as <as>, and taken out; prints `clean` before and after.
fl_mut() {
  local p="$1/plain/proj" t="$1/plain/proj/payload/scripts/close-out.sh"
  printf '%s ' "$([ -z "$(git -C "$p" status --porcelain)" ] && echo clean)"
  awk -v l="$3" "$4" "$t" > "$SANDBOX/close-out.sh" && cat "$SANDBOX/close-out.sh" > "$t"
  fl_count "$1" close "$2"; git -C "$p" checkout -q -- .
  printf '%s\n' "$([ -z "$(git -C "$p" status --porcelain)" ] && echo clean)"
}
FL_M1='  reader_events "$PLAN" >/dev/null'
expect_eq "L-WHOLE close mutant: the copy clean before and after reader_events read again in co_rows_sent" "clean clean" \
  "$(fl_mut "$FL" close-m1 "$FL_M1" '{ print } $0 == "co_rows_sent() {" { print l }')"
expect_true "L-WHOLE close mutant: the close's own reads pass the judge" fl_whole "$FL/fl/close.bytes" "$(fl_f "$FL" close log_size)"
expect_false "L-WHOLE close mutant: reader_events read again in co_rows_sent reads the log whole" fl_whole "$FL/fl/close-m1.bytes" "$(fl_f "$FL" close-m1 log_size)"

section "CEILING"
# fails-when: a key's starts at 1,914 lines pass its ceiling (C-<key>); a key added to the table goes unmeasured, as when
# the loop reads a fixed list (C0).
fl_ceilings() {  # <ceilings file> <copy> -> `<key> <starts> <within|over|none|nan>` per key; `<key>: no measurement` and 1 for a key not counted
  local k s t rc=0; t="$( . "$1" && printf '%s' "$SC_CEILING")"
  for k in $(fl_keys "$1"); do s="$(fl_f "$2" "$k" starts)"
    case "$s" in ''|*[!0-9]*) echo "$k: no measurement"; rc=1 ;; *) echo "$k $s $(sc_judge "$t" "$k" "$s")" ;; esac
  done
  return $rc
}
FC="$(fl_ceilings "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh" "$FS")"; FCR=$?
expect_eq "C0 meta: the table's own loop measures each of its keys" "0 $(printf '%s\n' $FL_KEYS | grep -c .)" "$FCR $(printf '%s\n' "$FC" | awk 'NF == 3 { n++ } END { print n + 0 }')"
while read -r k s v; do
  fl_judge "C-$k" "C-$k starts within its ceiling, $(sc_ceil "$SCT" "$k")" "$s starts at 1,914 lines" test "$v" = within
done <<< "$FC"
FL_M2='  [ -n "$CO_SC_LINES" ] || co_scorecard'
expect_eq "C-close mutant: the copy clean before and after co_scorecard called again in the check" "clean clean" \
  "$(fl_mut "$FS" close-m2 "$FL_M2" 'index($0, "if ! co_cont_has_heading \"## Scorecard\"") { print l } { print }')"
expect_eq "C-close mutant: the close's own count is within its ceiling and the one with the scorecard child is over" "within over" \
  "$(sc_judge "$SCT" close "$(fl_f "$FS" close starts)") $(sc_judge "$SCT" close "$(fl_f "$FS" close-m2 starts)")"
{ cat "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh"; echo 'SC_CEILING="$SC_CEILING zz=1"'; } > "$SANDBOX/ceilings.sh"
FZ="$(fl_ceilings "$SANDBOX/ceilings.sh" "$FS")"; FZR=$?
expect_eq "C0 a key added to the table with no measurement fails the loop" "1 zz: no measurement" "$FZR $(printf '%s\n' "$FZ" | tail -1)"
expect_eq "C-ONE only ceilings.sh states a ceiling, and starts_check reads it alone" "payload/scripts/lib/ceilings.sh lib/ceilings.sh" \
  "$(git -C "$BIONIC_SCRIPTS_DIR" grep -lE '^(SC_CEILING=|stop [0-9]+)') $(sed -n '/^starts_check()/,/^}/p' "$BIONIC_SCRIPTS_DIR/tests/lib/release-check.sh" | /usr/bin/grep -o 'lib/ceilings\.sh\|starts\.ceiling' | sort -u)"
# fails-when: C6 reads a copy the tool did not build.
CN="$(fl_f "$FS" stop starts)"; case "$CN" in ''|*[!0-9]*) CN=-2 ;; esac; CP="$FS/plain/proj/hooks/stop.sh"; SC6="stop=$CN"
awk 'NR == 1 { print; print "/usr/bin/true"; next } 1' "$CP" > "$SANDBOX/stop.sh" && cat "$SANDBOX/stop.sh" > "$CP"
CS6="$(bt_v starts "$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$FS" stop count 2>&1 | tail -1)")"; fl_count "$FS" stop stop-c6; CT6="$(fl_f "$FS" stop-c6 starts)"
git -C "$FS/plain/proj" checkout -q -- hooks/stop.sh
expect_eq "C6-1 one start planted on the stop hook's path in the tool's copy: the tool's count and the suite's reading both rise by one, past a ceiling held at the unplanted count" \
  "$((CN + 1)) $((CN + 1)) within over" "${CS6:-none} ${CT6:-none} $(sc_judge "$SC6" stop "$CN") $(sc_judge "$SC6" stop "${CS6:-x}")"
SCP="tick=300 wall=x"
SCR=""; for c in "tick 300" "tick 301" "wall 1" "stop 1"; do set -- $c; SCR="$SCR$1:$(sc_judge "$SCP" "$1" "$2")|"; done
expect_eq "C8 at the ceiling holds; over it, no number, no line" "tick:within|tick:over|wall:nan|stop:none|" "$SCR"

section "DOOR"
# fails-when: a report over a run with landings whose kept answers cannot load prints an answer or exits 0, as when
# _proof_read reads an unloaded record as no landings (D-1).
fl_door() {  # <copy> <plant: yes|no> <command…> -> `<0|rc> <told|-> <landings>` of the command on the copy; planted, each kept file is a directory and the logs mode 000
  local c="$1/plain" p="$1/plain/proj" pt="$2" r f; shift 2
  ( . "$SPT"; sp_restore "$c" || exit 9
    if [ "$pt" = yes ]; then
      for f in "$p"/.git/bionic-seal/*.present "$p"/.git/bionic-seal/*.state "$p"/.git/bionic-seal/*.lists; do [ ! -e "$f" ] || { rm -f "$f" && mkdir "$f"; }; done
      chmod 000 "$p/$SP_REC_REL/run.log" "$p"/.git/bionic-seal/*.log
    fi
    sp_env "$c" "$SP_BASH" hooks/session-poker.sh "$@" > "$c/out/door.out" 2>&1; r=$?
    chmod 644 "$p/$SP_REC_REL/run.log" "$p"/.git/bionic-seal/*.log; sp_restore "$c"
    printf '%s %s %s' "$([ "$r" = 0 ] && echo 0 || echo rc)" "$(/usr/bin/grep -q "could not tell: the run's kept answers did not load" "$c/out/door.out" && echo told || echo -)" \
      "$(sed -n 's/^landings: queue=\([0-9]*\).*/\1/p' "$c/out/door.out")" )
}
fl_doors() {  # <copy> <plant> -> fl_door's answer for landing-report, sitrep and the card, each ended by `|`
  local a; for a in landing-report sitrep "release-approval --preview $1/plain/proj/.bionic/docs/plans/epic-01-fx/wave-01-fx.plan.md"; do
    fl_door "$1" "$2" $a; printf '|'; done; }
expect_regex "D-1 meta: unplanted, each report answers, and the run has landings" '^0 - [1-9][0-9]*[|]0 - [|]0 - [|]$' "$(fl_doors "$FS" no)"
expect_eq "D-1 the kept answers unloadable: landing-report, sitrep and the card each say could not tell and exit non-zero" \
  "rc told |rc told |rc told |" "$(fl_doors "$FS" yes)"
cat > "$SANDBOX/door-mut" <<'MUT'
line_answers() { line_held "$1" || return 0; present_log "$1" 2>/dev/null && present_state "${@:2}" || awk -F'|' "${@:2:$#-2}" "$_LINE_FIELDS_AWK${!#}" < /dev/null; }
present_lists() { log_file "$1" || return 0; present_log "$1" 2>/dev/null && present_lists_read "${@:2}" || awk -F'|' "${@:2:$#-2}" "$_LINE_FIELDS_AWK${!#}" < /dev/null; }
MUT
fl_mut() {  # <copy> -> landing-report, planted, with the doors' /dev/null arm restored in the copy, then the copy clean again
  local p="$1/plain/proj"
  cat "$SANDBOX/door-mut" >> "$p/payload/scripts/lib/present.sh"; fl_door "$1" yes landing-report
  git -C "$p" checkout -q -- payload/scripts/lib/present.sh; [ -z "$(git -C "$p" status --porcelain)" ] && echo " clean"
}
expect_eq "D-1m …where the doors read an unloaded record through /dev/null, landing-report says no landings and exits 0" "0 - 0 clean" "$(fl_mut "$FS")"
section "STATE — the stored state and the printed lists, folded forward, equal a rebuild and keep their size"
# fails-when: a fold forward keeps other state or lists than a rebuild at the same prefix (ST-1); the state at 11,701 lines is
# over a hundredth larger than at 1,914, as when a told line is kept per standing or stalled event (ST-2); a spoiled edge,
# head or offset is trusted or rebuilds more than once (ST-3); two folds at once lose a list item (ST-4); the lists hold more
# items at 11,701 lines (ST-5); a load reads or moves the file of another fold (ST-6); a shown ruling or a ruled decision
# round stays in the state (ST-RULED); a byte that is not UTF-8 folds otherwise by locale (ST-BYTES); a held read starts a
# read of the log, or misses an append in its shell or a child's (ST-HOLD); a load site off the door (LS-<function>).
cat > "$SANDBOX/st.sh" <<'ST'
. "$1/line.sh" && bionic_need present.sh present_log && . "${PLANT:-/dev/null}" || exit 9
A="$2"; K="${A%/run.log}"; K="$(ls "$3"/.git/bionic-seal/"${K##*/}".*.log 2>/dev/null | head -1)"; S="${K%.log}.$PRESENT_FOLD"; shift 3
q() { [ $# != 0 ] || set -- 'END { }'; line_answers "$A" "$@"; }; kp() { cat "$S.state" "$S.lists"; }; re() { rm -f "$S.state"; q; }
case "$1" in
  fwd) n=$(wc -l < "$2"); head -n 100 "$2" > "$K"; q; i=100
    while [ $i -lt "$n" ]; do s=100; [ $i -lt 1800 ] || s=1; sed -n "$((i + 1)),$((i + s))p" "$2" >> "$K"; i=$((i + s)); q
      [ $((i % 100)) = 0 ] || [ $i = "$n" ] || continue; f="$(kp)"; re; [ "$f" = "$(kp)" ] || printf '%s ' "$i"; done; printf 'at %s' "$i" ;;
  size) q; printf '%s %s' "$(wc -c < "$S.state" | tr -d ' ')" "$(grep -vcE '^(  |(hand|round|finding|whole)\|)' "$S.lists")" ;;
  spoil) q; f="$(kp)"; for e in 's/^edge|.*/edge|x/' "1s/fold=[0-9]*/fold=1/" "s/off=\\([0-9]*\\)/off=\\19/"; do
      for x in state lists; do sed "$e" "$S.$x" > "$S.t" && mv "$S.t" "$S.$x"; done; : > "$3"; BIONIC_COUNT="$3" q; [ "$f" = "$(kp)" ] && printf '%s,' "$(grep -c '^bytes state_rebuild ' "$3")$(grep -c '^bytes reader_events ' "$3")"; done ;;
  race) for r in 1 2 3 4 5; do printf '%s\n' "$(sed -n "$((1800 + r))p" "$2")" >> "$K"; q & q & wait; done; f="$(kp)"; re; [ "$f" = "$(kp)" ] && echo same ;;
  other) for x in state lists; do echo "$x/v1|fold=1" > "${K%.log}.1.$x"; done; o="$(cat "${K%.log}.1."*)"; q
    printf '%s|%s' "$(q '$1 == "run" { print "run" }')" "$([ "$o" = "$(cat "${K%.log}.1."*)" ] && echo kept)" ;;
  ruled) printf '%s/%s' "$(q '$1 ~ /^(one|last)$/ && $0 ~ /ruling|decision/ { print $1 "|" $2 }' | paste -sd' ' -)" \
      "$(present_lists "$A" '$1 ~ /^(ruling|decision)$/ { print $1 "|" $2 }' | paste -sd' ' -)" ;;
  bytes) for l in en_US.UTF-8 C; do rm -f "$S.state"; LC_ALL=$l q >/dev/null; grep -c '^ask|' "$S.state"; cksum < "$S.state"; done | paste -sd' ' - ;;
  hold) c="$2"; n() { : > "$c"; BIONIC_COUNT="$c" q >/dev/null; grep -c '^bytes present_at ' "$c"; }; s() { q '$1 == "run" { print line_kv("step") }'; }
    bionic_need log.sh log_append; a="$(line_hold "$A"; n; n)"; b="$(n; n)"; e="$(line_hold "$A"; RUN_LOG="$A" log_append step n=8; s)"
    d="$(q >/dev/null; bash -c '. "$1/line.sh" && bionic_need log.sh log_append && RUN_LOG="$2" log_append step n=9' _ "$LIB" "$A"; s)"; echo "$a $b|$e $d" | tr '\n' ' ' ;;
  show) l='END { }'; { q "$2"; present_lists "$A" "${3:-$l}"; } | paste -sd' ' - ;;
esac
ST
st() { local n="$1"; shift; if [ "$1" = - ]; then cat; else head -n "${STN:-99999}" "$1"; fi | plan "$n"; LIB="${READER%/*}/lib" bash "$SANDBOX/st.sh" "${READER%/*}/lib" "$D/record/$n/run.log" "${D%/*}" "${@:2}" 2>&1; }
ST4="$(run_log "$FS/plain/proj/$BT_PLAN")"; ST11="$(run_log "$FL/plain/proj/$BT_PLAN")"
expect_eq "ST-1 the state and the lists folded forward, a hundred lines then a line at a time, equal a rebuild at every 100th prefix of the 1,914 log" \
  "at $(wc -l < "$ST4" | tr -d ' ')" "$(STN=100 st st1 "$ST4" fwd "$ST4")"
read -r SA SI <<< "$(st st4 "$ST4" size)"; read -r SB SJ <<< "$(st st11 "$ST11" size)"
expect_true "ST-2 the state at 11,701 lines is at most a hundredth larger than at 1,914: $SA B, $SB B" awk -v a="${SA:-x}" -v b="${SB:-x}" 'BEGIN { exit !(a ~ /^[1-9][0-9]+$/ && b - a <= a / 100) }'
expect_eq "ST-3 an edge that does not match, a head of another fold sum and an offset past the end each rebuild once, counted state_rebuild" "10,10,10," "$(st st3 "$ST4" spoil x "$SANDBOX/st3.count")"
expect_eq "ST-4 two folds racing in the home lose no list item" "same" "$(STN=1800 st st5 "$ST4" race "$ST4")"
expect_eq "ST-5 the lists hold as many items at 11,701 lines as at 1,914, less the kinds one per printed thing: hand, round, finding, whole (${SI:-none})" "${SI:-none}" "${SJ:-}"
expect_eq "ST-6 a state of another fold sum stands beside this one, and a load reads its own file and leaves the other" "run|kept" "$(st st6 "$ST4" other)"
expect_eq "ST-SUM the fold's name is the cksum of the whole program handed to awk" "$(bash -c '. "$1/present.sh" && printf %s "$PRESENT_FOLD"' _ "${READER%/*}/lib")" \
  "$(bash -c '. "$1/present.sh" && _present_awk && printf %s "$_PRESENT_AWK" | cksum' _ "${READER%/*}/lib" | cut -d' ' -f1)"
N=0; SR="$(fl ruling 'id=R1|recorded=1|text=t'; fl decision 'entry=Δ0|d=D1|verb=put|title=t'; fl decision 'entry=Δ1|d=D1|verb=ruled|said=yes')"
expect_eq "ST-RULED …an unshown ruling is an answer" "last|of=decision one|of=ruling/decision|entry=Δ0 decision|entry=Δ1" "$(printf '%s\n' "$SR" | st str - ruled)"
expect_eq "ST-RULED a ruling once shown and a ruled decision round leave the state for the lists" "last|of=decision/ruling|id=R1 decision|entry=Δ0 decision|entry=Δ1" \
  "$(printf '%s\n%s\n' "$SR" "$(fl ruling 'id=R1|shown=2|by=x')" | st strs - ruled)"
printf '%s\n' "$(fl ask "key=decide:D1|title=caf$(printf '\351') t")" > "$SANDBOX/latin1.log"
expect_regex "ST-BYTES a log holding a Latin-1 byte folds to the same state under en_US.UTF-8 and under C" '^1 ([0-9]+ [0-9]+) 1 \1$' "$(st stb "$SANDBOX/latin1.log" bytes)"
expect_eq "ST-HOLD two held reads start no read of the log, two unheld read it twice; an append in the shell and a child's append to an unheld parent are seen" \
  "0 0 1 1|8 9 " "$(st sth "$ST4" hold "$SANDBOX/sth.count")"
N=0; SS="$(fl standing 'suite=s.test.sh|head=h1'; fl verdict "suite=s.test.sh|result=green|admitted=x")"
SP='$1 == "standing" { print line_kv("head") }'
expect_eq "ST-STAND a standing red stays open past a green that is not admitted, closes at the admitted green, and at one logged before it with a later time" "h1//h3" \
  "$(printf '%s\n' "$SS" | st sts - show "$SP")/$(printf '%s\n%s\n' "$SS" "$(N=5; fl verdict "suite=tests/s.test.sh|result=green|admitted=1")" | st stc - show "$SP")/$(N=8
  { fl verdict "suite=s.test.sh|result=green"; N=2; fl standing 'suite=s.test.sh|head=h2'; N=9; fl standing 'suite=s.test.sh|head=h3'; } | st sto - show "$SP")"
expect_eq "ST-PUB a record row's newest publication is kept by row, and makes no row line" "pub|row=T9|c2" \
  "$({ fl published 'row=T9|commit=c1|kind=record'; fl published 'row=T9|commit=c2|kind=record'; } | st stp - show '$1 ~ /^(pub|row)$/ { print $1 "|" $2 "|" line_kv("commit") }')"
expect_eq "ST-FIX a fixed finding stays an item with its sentence and the landing that fixed it" "fixed|The sentence.|T1" \
  "$({ fl finding 'ref=F1|stated=The sentence.|to=deferred'; fl finding 'ref=F1|to=fixed|row=T1|by=landing|landing=c1'; } \
  | st stf - show 'END { }' '$1 == "finding" { print line_kv("state") "|" line_kv("said") "|" line_kv("lrow") }')"
expect_eq "ST-HAND a cancel removes each act it names, and the counts with them; another act stays an item of its own" "of=hand.amend:0 of=hand.hold:1 hold@1" \
  "$({ fl hand 'what=amend|why=w'; fl hand 'what=amend|why=w'; fl hand 'what=hold|why=v'; fl cancel 'of=hand|what=amend|why=w'; } | st sth2 - show \
  '$1 == "count" && $2 ~ /hand/ { print $2 ":" line_kv("n") }' '$1 == "hand" { print line_kv("what") "@" (line_kv("at") != "") }')"
expect_eq "ST-ROUND a round opened before the plan's approval is not counted after it; one opened after is, in seconds" "2|1|120" \
  "$({ fl ask 'key=approve:x'; fl approval key=step3; fl ask 'key=approve:y'; fl ask 'key=approve:x|reply=y'; fl ask 'key=approve:y|reply=y'; } \
  | st str2 - show '$1 == "asked" && $2 == "kind=approve" { print line_kv("n") "|" line_kv("n_after") "|" line_kv("secs_after") }')"
# The load sites still off the door, each owed by the row that moves it onto line_answers or present_lists.
LL="${READER%/*}/lib"; for ls in "$LL/proof.sh:proof_inherited_lines" "$LL/proof.sh:_proof_present" "$LL/proof.sh:_proof_findings_load" \
  "$LL/reader.sh:reader_main" "$LL/line.sh:line_standing_open" "$BIONIC_HOOKS_DIR/poker/sitrep.sh:_sitrep_ledger_facts"; do
  b="$(sed -n "/^${ls#*:}() {/,/^}/p" "${ls%%:*}")"
  fl_judge "LS-${ls#*:}" "LS-${ls#*:} loads the answers through the door alone" "$(printf '%s\n' "$b" | grep -c .) lines" \
    env B="$b" awk 'BEGIN { b = ENVIRON["B"]; exit !(b != "" && b !~ /present_(at|ask|log|read)|_present_lines/) }'
done

setup_section "MOVE — each reader moved onto the stored state answers as it did over the kept present"
# fails-when: a reader moved by its row answers otherwise than before; each reader row adds its rows here.
# The landing line's readers: what each prints at five prefixes of the 1,914 log, as a cksum taken after the copy's path
# and every hash, time and epoch are named by their first appearance, so a build at another hour or head pins the same.
cat > "$SANDBOX/mv.sh" <<'MV'
. "$1/line.sh" && . "${PLANT:-/dev/null}" || exit 9
P="$2"; K="$3"; A="$P/.bionic/docs/record/wave-01-fx/run.log"; cd "$P" && cp "$K" "$K.all" || exit 9
for n in 400 800 1200 1600 1914; do head -n "$n" "$K.all" > "$K"; rm -f "${K%.log}".*.state "${K%.log}".*.lists "${K%.log}.present"
  read -r R C S <<< "$(awk -F'|' "$_LINE_FIELDS_AWK"'$2 == "ev=candidate" { r = line_kv("row"); c = line_kv("commit") }
    $2 == "ev=verdict" && line_kv("row") == r && line_kv("commit") == c { s = line_kv("suite") } END { print r, c, s }' "$K")"
  ( case $4 in _line_entry_facts) _line_entry_facts "$A" ;; _line_seen) _line_seen "$A" "$R" "$C" "$S" '{ print }' ;; esac ) 2>&1 | awk -v p="$P" '{ gsub(p, "P"); o = ""
    while (match($0, /[0-9a-f]{8,}|[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z|[0-9]{9,}/)) { t = substr($0, RSTART, RLENGTH); if (!(t in m)) m[t] = "x" ++n
      o = o substr($0, 1, RSTART - 1) m[t]; $0 = substr($0, RSTART + RLENGTH) } print o $0 }' | cksum | cut -d' ' -f1
done | paste -sd' ' -; mv "$K.all" "$K"
MV
while read -r f p; do expect_eq "M-$f answers on the 1,914 copy as before at five prefixes" "$p" \
  "$(bash "$SANDBOX/mv.sh" "${READER%/*}/lib" "$FS/plain/proj" "$ST4" "$f" 2>&1)"; done <<'PIN'
_line_entry_facts 921338800 2598575623 3362433007 2701544211 141629914
_line_seen 4294967295 4294967295 4294967295 4038815358 4294967295
PIN

# Four readers at five prefixes, a standing approval, its use and a width planted; hex and times renamed x<n>.
MV_X="$(N=0; fl approval 'key=standing.1|scope=approval:*|said=s'; fl approval 'key=x|by=standing.1|said=s'; fl width key=k)"
MV_T="$(for n in 400 800 1200 1600 1914; do { head -n $n "$ST4"; printf '%s\n' "$MV_X"; } | plan mvt$n
  bash -c '. "$1/lib/line.sh" && . "$1/lib/units.sh" && . "$1/lib/proof.sh" && . "$1/lib/owed.sh" && . "$2/poker/tick.sh" || exit 9
    P=$3; POKER_RUN_PLAN=$P; A="$(reader_log "$P")"; LT_REC=$A; for f in "tick_untold /dev/null" "owed_standing $P" "units_record_landings $A" \
      "tick_width_answered $P k && echo y"; do echo "${f%% *} $(eval "$f" 2>&1 | awk "$4" | cksum | cut -d" " -f1)"; done' _ "${READER%/*}" "$BIONIC_HOOKS_DIR" \
    "$D/plans/epic-x/mvt$n.plan.md" '{ o = ""; while (match($0, /[0-9a-f]{8,}|[0-9]{4}-[0-9][0-9]-[0-9][0-9](T[0-9:]+Z)?/)) { t = substr($0, RSTART, RLENGTH)
      if (!(t in m)) m[t] = "x" ++n; o = o substr($0, 1, RSTART - 1) m[t]; $0 = substr($0, RSTART + RLENGTH) } print o $0 }'; done)"
for c in "tick_untold 1989560754 2092207270 2566705862 4270398015 63504504" "owed_standing$(printf ' 670874902%.0s' 1 2 3 4 5)" \
  "units_record_landings 3488740148 1122064608 3829226981 594878359 2198818052" "tick_width_answered$(printf ' 2205067299%.0s' 1 2 3 4 5)"; do
  expect_eq "M-${c%% *} at five prefixes of the 1,914 log, as over the kept present" "${c#* }" "$(awk -v f="${c%% *}" '$1 == f { printf "%s%s", s, $2; s = " " }' <<< "$MV_T")"
done

# The reader's questions, each asked at five prefixes of the 1,914 log on a copy restored from its snapshot; the copy's path,
# the commits and the times are cut before the cksum, since a build takes them from its clock.
MV="$SANDBOX/mv"; MS="$FS/plain/snap"; MR=.bionic/docs/record/wave-01-fx; mkdir -p "$MV/a"; cp -R "$FS/plain/proj" "$MV/p"; rm -rf "$MV"/p/.git/bionic-seal "$MV/p/$MR"
cp -R "$MS/seal" "$MV/p/.git/bionic-seal"; cp -R "$MS/rec" "$MV/p/$MR"; cp "$MS/plan" "$MV/p/$BT_PLAN"; ML="$(ls "$MV"/p/.git/bionic-seal/*.log)"
cp "$ML" "$MV/log"; MH="$(grep -o -m1 'kind=regression|head=[0-9a-f]*' "$MV/log" | cut -d= -f3)"; MF="$(cd "$FS/plain/proj" && pwd -P)"
for n in 53 700 1300 1848 99999; do head -n "$n" "$MV/log" > "$ML"; rm -f "${ML%.log}".*[est]
  while read -r q a; do (cd "$MV/p" && bash "$READER" "$MV/p/$BT_PLAN" "$q" $a 2>&1; echo "rc=$?") \
    | sed -E "s#$MV/p#C#g; s#$MF#C#g; s/[0-9a-f]{40}/H/g; s/[0-9-]{10}T[0-9:]{8}Z/T/g; s#/handoffs/[0-9-]{10}#/handoffs/D#g" >> "$MV/a/$q"
  done <<< "step
approved step3
approved release
proof $MH
green $MH
head-proof
landed
asks
holds
reviews
ledger D1
findings
debts all
stop
order
instructions
hands
status T60
statuses
handoff
sessions
verdicts
header
row T5
criterion AC-1.1
cell AC-1.1"
  (cd "$MV/p" && bash "${READER%/*}/readings.sh" HEAD "$MR" | grep '^r7_') >> "$MV/a/readings" 2>&1
done
for p in step:3842798462 approved:3978847954 proof:3731006667 green:633351661 head-proof:2519513163 landed:2926173984 asks:1640215638 \
  holds:4282704393 reviews:905554309 ledger:2244862718 findings:3665158308 debts:3815456505 stop:2184985037 order:1485592160 \
  instructions:1246725197 hands:1640106253 status:1973753911 statuses:1114228166 handoff:2380414150 sessions:4244688041 \
  verdicts:419698522 header:640373856 row:3645637296 criterion:2854152738 cell:3001448251 readings:361396369; do
  expect_eq "M-${p%%:*} answers at five prefixes of the 1,914 log as it did over the kept present" "${p#*:}" "$(cksum < "$MV/a/${p%%:*}" | cut -d' ' -f1)"
done
# Proof's readers of inherited proofs and admitted debts, each over the 1,914 log at five prefixes with its events planted.
mvp() { local p o=""; for p in 400 800 1200 1600 1914; do { head -n $p "$ST4"; printf '%s\n' "$2"; } | plan mvp
  o="$o $(bash -c '. "$1/line.sh" && . "$1/proof.sh" && eval "$2"' _ "$LL" "$1" "$D/record/mvp/run.log" "$D/plans/epic-x/mvp.plan.md" | fl_x | cksum | cut -d' ' -f1)"; done; echo $o; }
# fl_x: hex tokens of eight or more, ISO times, dates and epochs renamed x<n> by first appearance; a copy makes its commits and clock at its build
fl_x() { awk '{ o = ""; while (match($0, /[0-9a-f]{8,}|[0-9]{4}-[0-9][0-9]-[0-9][0-9](T[0-9:]{8}Z)?/)) { t = substr($0, RSTART, RLENGTH); if (!(t in m)) m[t] = "x" ++k; o = o substr($0, 1, RSTART - 1) m[t]; $0 = substr($0, RSTART + RLENGTH) } print o $0 }'; }
x5() { echo $1 $1 $1 $1 $1; }
N=0; expect_eq "M-proof_inherited_lines prints the planted inherited proofs" "$(x5 1704797185)" "$(mvp 'proof_inherited_lines "$4"' \
  "$(fl proof "kind=inherited|suite=t/a.sh|base=$H|head=$G|evidence=e"; fl proof "kind=inherited|suite=b.sh|base=$G|head=$H")")"
expect_eq "M-proof_debts_read prints the newest open admission per suite and token" "$(x5 2893844987)" "$(mvp 'proof_debts_read "$3" "$4"' \
  "$(fl admitted "id=d1|suite=a.sh|token=t|head=$H"; fl admitted "id=d2|suite=b.sh|token=t"; fl void id=d2; fl admitted "id=d3|suite=a.sh|token=t")")"
# Proof's readers of findings, publications, regression heads and approvals, over one plant: a deferral with its sentence,
# a move to defer, a move to fixed, a landing's fix, a review proof, a green regression, an approval and a record.
MV_F="$(N=0; fl finding 'ref=r.md#1|to=deferred|severity=S3|reach=on|title=t1|stated=It is\, kept.|by=fixture'
  fl finding 'ref=r.md#2|to=defer|by=person|words=w|why=y'; fl finding 'ref=r.md#3|to=fixed|row=T5|by=person|words=w|why=y'
  fl finding "ref=r.md#4|to=fixed|row=T6|by=landing|landing=$H"; fl finding 'ref=q.md#1|severity=S2|title=t'
  fl proof "kind=review|question=q1|scope=s|head=$G|evidence=r.md|result=pass|reader=x"
  fl verdict "kind=regression|commit=$H|suite=a.sh|result=green"; fl approval key=step3; fl published "row=T5|commit=$G|kind=record")"
while IFS=: read -r f p c; do expect_eq "M-$f prints over the planted 1,914 log at five prefixes as before" "$p" "$(mvp "$c" "$MV_F")"; done <<'MVP'
proof_finding_stated:2073951409 2073951409 2073951409 2073951409 2073951409:proof_finding_stated "$4" "r.md#1"; echo $?
_proof_moved_to:446305782 446305782 446305782 446305782 446305782:_proof_moved_to "$4" "r.md#2"
proof_move_line:694656001 694656001 694656001 694656001 694656001:proof_move_line "$4" "r.md#2"
_proof_moved_fixed:252504673 252504673 252504673 252504673 252504673:_proof_moved_fixed "$4"
_proof_binding_table:1284494964 1284494964 1284494964 1284494964 1284494964:_proof_binding_table "$4" r.md | sort
proof_pass_conflict:710707774 710707774 710707774 710707774 710707774:proof_pass_conflict "$4" r.md x
proof_readings_derived:3329073577 3329073577 3329073577 3329073577 3181536729:proof_readings_derived "$4"
_proof_regression_heads:3393557345 3393557345 3393557345 3393557345 14028005:_proof_regression_heads "$4" "$3"
_proof_records:3154750455 2744137501 3574832124 566644623 1288515958:_proof_records "" "$3"
proof_approved:2756746158 2756746158 2756746158 2756746158 2756746158:proof_approved "$4" step3; echo $?; proof_approved "$4" x; echo $?; proof_hold_begin; proof_approved "$4" step3; echo $?
MVP

# The landing report with its rows; every hash, time and epoch is named by its first appearance, since the copy's
# commits and clock are made at build time.
mv_sum() {  # -> the cksum of what landing_report prints at each of five prefixes of the 1,914 log
  local n p; for n in 400 800 1200 1600 1914; do head -n "$n" "$ST4" | plan "mv$n"; p="$D/plans/epic-x/mv$n.plan.md"
    BIONIC_GATE_DIR="$SANDBOX/mv-gate" bash -c '. "$1/lib/line.sh" && . "$1/lib/patrol.sh" && . "$1/lib/gate.sh" && . "$2/poker/line.sh" &&
      landing_report "$3" / yes' _ "${READER%/*}" "$BIONIC_HOOKS_DIR" "$p" 2>&1 | awk '{ o = ""
      while (match($0, /[0-9a-f]{8,}|[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z|[0-9]{9,}/)) { t = substr($0, RSTART, RLENGTH); if (!(t in m)) m[t] = "x" ++k
        o = o substr($0, 1, RSTART - 1) m[t]; $0 = substr($0, RSTART + RLENGTH) } print o $0 }' | cksum | cut -d' ' -f1; done | paste -sd' ' -; }
expect_eq "M-landing_report its line and rows at five prefixes of the 1,914 log are as over the kept present" \
  "319031833 597204344 2893689632 2357859171 1417040397" "$(mv_sum)"

# The sitrep's and the close's printers over five prefixes of the 1,914 log; dates, clocks and the copy's folder are cut.
cat > "$SANDBOX/pr.sh" <<'M'
T="$1"; W="$(mktemp -d "$4/m.XXXX")"; D="$W/.bionic/docs"; P="$D/plans/m.plan.md"; L="$T/payload/scripts/lib"
mkdir -p "$D/plans" "$D/record/m"; echo '# m' > "$P"; head -n "$3" "$2" > "$D/record/m/run.log"
for b in line time patrol run worktree; do . "$L/$b.sh"; done; . "$T/hooks/poker/line.sh"; . "$T/hooks/poker/sitrep.sh"
eval "$(sed -n '/^clean()/,/^}/p' "$T/hooks/session-poker.sh")"
eval "$(sed -n '/^co_rows_sent() {/,/^}/p' "$T/payload/scripts/close-out.sh")"; PLAN="$P"; g="$D/record/m/design-ledger.md"
sitrep_now() { iso_epoch "$(tail -1 "$D/record/m/run.log" | sed 's/.*at=//')"; }; sitrep_clock() { echo $(($2 - $1)); }; _line_alive() { :; }
c() { sed -E 's/ from [^ ]* / /; s/[0-9]{4}-[0-9]{2}-[0-9]{2}|[0-9]{1,2}:[0-9]{2}( [AP]M)?|[0-9]{10}//g' | cksum; }
decisions_list "$g" puts | c; { _sitrep_span_minutes "$P" stop; _sitrep_span_minutes "$P" room; } | c
handoff_landing_lines "$P" "$W" | c; co_rows_sent | c
M
MP="$(for n in 40 80 800 1600 99999; do bash "$SANDBOX/pr.sh" "$BIONIC_SCRIPTS_DIR" "$ST4" $n "$SANDBOX" 2>/dev/null | cut -d' ' -f1 | paste -sd' ' -; done)"; i=0
while read -r f p; do i=$((i + 1)); expect_eq "M-$f prints what it printed before" "$p" "$(cut -d' ' -f$i <<< "$MP" | paste -sd' ' -)"; done <<'P'
_sitrep_ledger_facts 3905212768 3052562318 3926873250 3926873250 3926873250
_sitrep_span_minutes 158717005 158717005 2741511979 1802060136 893006758
handoff_landing_lines 4294967295 4294967295 551271921 3561186008 4294967295
co_rows_sent 4294967295 4294967295 3752116308 3731413094 1829095819
P

echo "flat.test.sh: ${SECONDS}s from its start, the copies' builds and every count included"

finish
