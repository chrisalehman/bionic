#!/bin/bash
# tests/flat.test.sh — what a timed command costs does not grow with the log, and no count passes its ceiling.
# The speed copies are generated runs of 100 rows, built once a run by tools/speed.sh and read by the sections below;
# each takes minutes, which is why these cases have a suite of their own. §FLAT and §CEILING read sp_copy's, at 1,500
# and 11,700 lines, handoff and all. §BUDGET reads two of its own, at 5,850 and 11,700 lines, built as the run
# stood before its handoff is written: a handoff line in the log costs the turn end and the wall four starts more, so
# the counts reached below hold on that copy and no other.
#
#   §BUDGET   on the longest copy each hook's starts at 15 ms plus its own work is at most half its own deadline, its
#             starts and the bytes it reads the same at 5,850 lines as at 11,700, and a turn end that folds the log
#             four times is caught.
#   §FLAT     the kept state answers every question as the reader over the whole log, after a fold forward as after
#             a rebuild, and a grown log is read from its edge alone, by each door the reader is asked through, a
#             held or deciding one too; a line rewritten in the log past the kept offset never decides; the tick,
#             the release card, the checked advance, resume and the situation report each start as many programs
#             on a long log as on a short one and read a grown log whole no more often than the count reached, and
#             the release base reads every tag in one git start.
#   §CEILING  every timed command the ceiling file names starts no more programs than its ceiling, the file names
#             the commands measured here and no others, and no ceiling is above half its 2.6.0 count unless its line
#             states the raise the approved plan holds.
# Usage: bash tests/flat.test.sh

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
READER="${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh"
D="$(mktemp -d)/docs"; H="$(printf 'a%.0s' {1..40})"; G="$(printf 'b%.0s' {1..40})"
SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/flat-test.XXXXXX")" && pwd -P)"
# sp_copy builds the copy of a given length once a run.
SPT="$BIONIC_SCRIPTS_DIR/tools/speed.sh"; SPD="$(mktemp -d)"
sp_copy() {  # <lines> -> the copy's folder
  [ -d "$SPD/l$1/plain/snap" ] || SPEED_DIR="$SPD/l$1" bash "$SPT" build 100 "$1" > "$SPD/build-$1.log" 2>&1 || return 1
  printf '%s' "$SPD/l$1"
}
sp_count() { SPEED_DIR="$1" bash "$SPT" count "$2" 2>/dev/null | sed -n 's/^starts=\([0-9]*\) rc=[0-9]* log_read=\([0-9]*\)$/\1 \2/p'; }
sp_grow() {  # <copy> <command> -> the command run once on its copy, the log grown by 8 lines and snapped; prints its length
  ( . "$SPT"; c="$1/plain"; sp_cmd "$2" "$1"; sp_restore "$c" && sp_env "$c" "${SP_CMD[@]}" >/dev/null 2>&1
    l="$c/proj/$SP_REC_REL/run.log"
    for i in 1 2 3 4 5 6 7 8; do RUN_LOG="$l" LOG_AT="2026-12-0${i}T00:00:00Z" bash -c '. "$1/log.sh" && log_append stop "turn=$2"' _ "$c/proj/payload/scripts/lib" "9$i" || exit; done
    wc -c < "$l"; sp_snap "$c" )
}
sp_whole() {  # <copy> <command> <grown length> -> "<reads> <whole reads>" of the command counted after sp_grow
  sp_count "$1" "$2" >/dev/null
  awk -v L="${3:-0}" '$1 == "bytes" { n++; if ($3 + 0 >= L + 0) w++ } END { print n + 0, w + 0 }' "$1/plain/out/count-$2.bytes" 2>/dev/null
}
# The ceilings, one line a timed command: `<command> <ceiling> <count at 2.6.0>`, held by tests/lib/release-check.sh
# against the approved plan. A line above half its count ends `# raise: starts-raise: <command> <ceiling>`.
SCF="$(dirname "$0")/lib/starts.ceiling"
sc_ceil() { awk -v k="$2" '$1 == k { print $2; exit }' "$1"; }  # <file> <command> -> its ceiling
sc_judge() {  # <file> <command> <starts> -> `within`, or what holds the line from it
  awk -v k="$2" -v n="$3" '$1 == k { f = 1; c = $2; w = $3; r = ($0 ~ ("# raise: starts-raise: " k " " c "$")) }
    END { if (!f) print "no line for " k
      else if (c !~ /^[0-9]+$/ || w !~ /^[0-9]+$/) print "the ceiling or the count of " k " is no number"
      else if (c + 0 > w + 0) print "ceiling " c " is above the 2.6.0 count " w
      else if (2 * c > w && !r) print "ceiling " c " is above half the 2.6.0 count " w " and states no raise"
      else if (n !~ /^[0-9]+$/ || n + 0 > c + 0) print "starts=" n " over ceiling " c
      else print "within" }' "$1" 2>/dev/null
}
cleanup() { rm -rf "$SANDBOX" "$SPD" "${D%/docs}"; }
trap cleanup EXIT
plan() {
  mkdir -p "$D/plans/epic-x" "$D/record/$1"; printf '# %s\n' "$1" > "$D/plans/epic-x/$1.plan.md"
  cat > "$D/record/$1/run.log"
}
ask() { bash "$READER" "$D/plans/epic-x/$W.plan.md" "$@"; }
# The newest bash on PATH is the shell the budget cases time under.
ht_newest_bash() {
  local best="" bestv=-1 cand v
  while IFS= read -r cand; do
    [ -x "$cand" ] || continue
    v=$("$cand" -c 'printf "%d" $(( BASH_VERSINFO[0] * 10000 + BASH_VERSINFO[1] * 100 + BASH_VERSINFO[2] ))' 2>/dev/null) || continue
    case "$v" in ''|*[!0-9]*) continue ;; esac
    if [ "$v" -gt "$bestv" ]; then best="$cand"; bestv="$v"; fi
  done <<EOT
$(type -ap bash)
EOT
  printf '%s' "$best"
}
NEWEST_BASH="$(ht_newest_bash)"

section "BUDGET — on the longest fixture each hook's starts at 15 ms plus its own work is at most half its own deadline"
# fails-when: a hook's starts at 15 ms and its own work pass half the deadline its wall cuts at (sc_deadline: the host's
# limit less the margin) on tools/speed.sh's long copy, 100 rows and 11,700 lines (B1, B2); a hook's starts pass the
# count reached or differ between the 5,850-line copy and the long one, or it reads more of the long log than of the
# short beyond the whole reads it is allowed (B1, B2); the turn end folds the log four times, as at 2.6.0 (B0, planted
# in both copies). Starts and bytes are the tool's `count`; own work is the best of three `time` runs less the starts
# at the start cost measured beside it, so a loaded machine slows the time and nothing else asserted here.
BT_SH="$SANDBOX/budget.sh"; BT_L="$SPD/bare-11700"; BT_S="$SPD/bare-5850"
cat > "$BT_SH" <<'BT'
. "$1/tools/speed.sh" || exit 1
SPEED_DIR="$2"; SPEED_LOAD_WAIT=0; d="$2/plain"
if [ "$3" = build ]; then
  mkdir -p "$d/out" "$d/tmpdir" "$d/gate" "$d/config" "$d/bin" && git clone -q --shared "$1" "$d/proj" \
    && git -C "$d/proj" checkout -q -B main "$(git -C "$1" rev-parse HEAD)" \
    && cp -R "$1/payload/scripts/." "$d/proj/payload/scripts/" && cp -R "$4/." "$d/proj/hooks/" || exit 1
  FIXTURE_LIB="$d/proj/payload/scripts/lib" FIXTURE_JOBS=16 fixture_run "$d/proj" 100 "$5" > "$d/out/fixture.out" \
    && sp_bind "$d" && sp_snap "$d"; exit
fi
c="$(sp_count "$3" | sed -n '/^starts=/p')"; [ "${4:-}" != count ] || { printf '%s\n' "$c"; exit; }
w="$(sp_time "$3" 3 | sed -n 's/^median .* walls=\[\([0-9.]*\).*/\1/p')"
t0=$EPOCHREALTIME; for ((i = 0; i < 300; i++)); do x=$(/usr/bin/true); done; t1=$EPOCHREALTIME
printf '%s wall_s=%s start_ms=%s\n' "$c" "$w" "$(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.2f", (b - a) * 1000 / 300 }')"
BT
expect_true "BUDGET fixture: ${NEWEST_BASH:-no bash} keeps the clock the speed tool times with" \
  "${NEWEST_BASH:-false}" -c '[ -n "${EPOCHREALTIME:-}" ]'
for bt in "$BT_S 5850" "$BT_L 11700"; do
  bt_d="${bt% *}"; bt_n="${bt#* }"
  "${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$bt_d" build "$BIONIC_HOOKS_DIR" "$bt_n" > "$bt_d.build.log" 2>&1
  BT_N="$(awk 'END { print NR }' "$bt_d/plain/proj/.bionic/docs/record/wave-01-fx/run.log" 2>/dev/null)"
  expect_true "BUDGET fixture: the copy's log holds $bt_n lines (${BT_N:-none}; $(tail -1 "$bt_d.build.log"))" \
    test "${BT_N:-0}" -ge "$bt_n"
done
bt_v() { printf '%s\n' "$2" | sed -n "s/.*$1=\\([0-9.]*\\).*/\\1/p"; }  # <key> <count line> -> its value
bt_log() { wc -c < "$1/plain/proj/.bionic/docs/record/wave-01-fx/run.log" | tr -d ' '; }
# bt_hook <hook> <label> <exit> <stderr witness> <starts reached> <whole reads> -> held (B1, B2) or caught (B0)
bt_hook() {
  local l s half o e sum n m flat
  l="$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$BT_L" "$1" 2>&1 | tail -1)"
  s="$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$BT_S" "$1" count 2>&1 | tail -1)"
  half="$(/bin/bash -c '. "$1" && sc_deadline "$2" && echo "$SC_S"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/ceilings.sh" "$1")"
  sum="$(printf '%s\n' "$l" | awk -v d="${half:-0}" '{ for (i = 1; i <= NF; i++) { split($i, kv, "="); v[kv[1]] = kv[2] } }
    END { own = v["wall_s"] - v["starts"] * v["start_ms"] / 1000; printf "%.2f %.2f %.2f", v["starts"] * 0.015 + own, own, d / 2 }')"
  n="$(bt_v starts "$l")"; m="$(bt_v starts "$s")"
  # beyond its allowed whole reads, the long log costs no more than a tenth over the short one
  flat="$(awk -v a="$(bt_v log_read "$l")" -v b="$(bt_v log_read "$s")" -v k="$6" -v x="$(bt_log "$BT_L")" -v y="$(bt_log "$BT_S")" \
    'BEGIN { if (a == "" || b == "") print "unread"; else if (a - k * x <= (b - k * y) * 1.1) print "flat"; else print "grows" }')"
  echo "hook-timeout: $2 $1: long $l; short $s → bytes $flat; starts at 15 ms plus own work, own work, half the deadline: $sum"
  o="$(cat "$BT_L/plain/out/count-$1.out" 2>/dev/null)"; e="$(cat "$BT_L/plain/out/count-$1.err" 2>/dev/null)"
  expect_regex "$2 $1 answered as at its far side: exit $3, the log read" "^starts=[1-9][0-9]* rc=$3 log_read=[1-9]" "$l"
  if [ "$4" = SILENT ]; then expect_eq "$2 $1 …silent" "" "$o$e"; else expect_contains "$2 $1 …$4" "$4" "$e"; fi
  set -- "$1" "$2" ${sum:-9 9 0} "$5" "$6"
  case "$2" in
    B0) expect_true "$2 $1 folding the log four times is caught: ${n:-?} starts > $6, bytes $flat, or $3 s > $5 s" \
          awk -v n="${n:-0}" -v r="$6" -v f="$flat" -v b="$3" -v h="$5" 'BEGIN { exit !(n > r || f != "flat" || (h > 0 && b > h)) }' ;;
    *) printf -v "BT_START_$1" '%s' "${n:-x}"
       expect_true "$2 $1 starts no more programs than its ceiling, $6 (before this row: stop 44, wall 189)" test "${n:-999}" -le "${6:-0}"
       expect_eq "$2 $1 …as many at 5,850 lines as at 11,700" "${m:-none}" "${n:-}"
       expect_eq "$2 $1 …and reads the long log no more than the short beyond its $7 whole reads" flat "$flat"
       expect_true "$2 $1: starts at 15 ms plus own work is at most half its ${half:-?} s deadline: $3 s ≤ $5 s" \
          awk -v b="$3" -v h="$5" 'BEGIN { exit !(h > 0 && b <= h) }' ;;
  esac
}
bt_hook stop B1 0 SILENT "$(sc_ceil "$SCF" stop)" 0
bt_hook wall B2 2 "a fact this step owes is missing" "$(sc_ceil "$SCF" wall)" 0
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
bt_hook stop B0 0 SILENT "$(sc_ceil "$SCF" stop)" 0

section "FLAT"
# fails-when: an answer from the kept state is not the reader's over the whole log, or a fold forward's state is
# not a rebuild's; a grown log is read again whole, as under a checksum of the file.
W=flat; N=0; P="$D/plans/epic-x/flat.plan.md"; PL="$(mktemp -d)"; git init -q "${D%/*}"
fl() { printf 'run/v1|ev=%s|%s|at=2026-12-01T00:%02d:00Z\n' "$1" "$2" $((N += 1)); }
FA="$(fl step n=3; fl approval key=release; fl approval key=step3; fl ask 'key=approve:D1|sent=x|title=t'
  fl ask key=decide:D2; fl published "row=T1|commit=$H|kind=queue"; fl dispatch 'row=T2|name=a'
  fl proof "kind=regression|head=$H|rc=0|evidence=e"; fl verdict "row=T1|commit=$H|suite=a.test.sh|result=green"
  fl debt 'concept=c|kind=k'; fl finding 'ref=F1|to=carried'; fl order 'act=given|said=go'; fl bind session=s1
  fl hand 'what=amend|why=w'; fl stop turn=1; fl run "log=a.log|head=$H|rc=1"; fl instruct 'id=I1|act=given|said=x')"
FB="$(fl cancel 'of=approval|key=release'; fl ask 'key=approve:D1|reply=yes'; fl step n=4; fl stop turn=2
  fl run "log=a.log|head=$H|rc=0"; fl cancel 'of=hand|what=amend|why=w'; fl published "row=T2|commit=$G|kind=queue")"
pk() { ( . "${READER%/*}/lib/present.sh" && for f in ${PLANT:-}; do . "$f"; done && "$@" ) 2>/dev/null; }
fq() {  # <whole|kept> -> each question's exit and answer
  local q; for q in step asks holds landed debts stop order instructions hands sessions verdicts findings statuses \
    'approved release' 'approved step3' "proof $H" "green $H"; do set -- "$1" $q
    if [ "$1" = whole ]; then o="$(shift; PRESENT_STATE=- ask "$@")"; else o="$(f="$2"; shift 2; pk present_ask "$P" "reader_q_$f" "$P" "$@")"; fi
    printf '%s rc=%s %s\n' "$q" "$?" "$o"; done; }
# The log is sealed at FA and grows by FB as an append grows it, the tool's copy first; its present is kept beside the copy.
fseal() { printf '%s\n' "$FA" | plan flat; seal_fixture "$P"; FK="$(ls "${D%/*}"/.git/bionic-seal/flat.*.log)"; ST="${FK%.log}.present"; }
fadd() { printf '%s\n' "$FB" | tee -a "$FK" >> "$D/record/flat/run.log"; }
fgrow() { fseal; pk present_at "$P"; fadd; }
fgrow; FC="$(fq kept)"; SC="$(cat "$ST")"; rm -f "$ST"; FR="$(fq kept)"
expect_eq "F3 meta: the kept state holds the facts, the cancel's approval gone" "release rc=1 |step3 rc=0 " \
  "$(printf '%s\n' "$FC" | sed -n 's/^approved //p' | paste -sd'|' -)"
expect_eq "F3-1 every answer from the kept state is the reader's own over the whole log" "$(fq whole)" "$FR"
expect_eq "F3-2 …after a fold forward from a shorter log, the answers and the state are a rebuild's" "$FR|$SC" "$FC|$(cat "$ST")"
printf '%s\n' 'f="$(declare -f _present_fold)"; eval "_pf${f#_present_fold}"' \
  '_present_fold() { set -- "$1" "$2" "$3" "$4" "$(printf %s "$5" | grep -v "|ev=cancel|")"; _pf "$@"; }' > "$PL/cancel"
PLANT="$PL/cancel" fgrow; expect_match "F3-3 a fold forward that drops a cancel before its offset answers otherwise" \
  "*approved release rc=0 *" "$(PLANT="$PL/cancel" fq kept | paste -sd' ' -)"
fgrow; E="$(printf '%s\n' "$FA" | tail -1)"; FW="$(printf '%s\n%s\n' "$E" "$FB" | wc -c | tr -d ' ')"; CT="$PL/count"; : > "$CT"; BIONIC_COUNT="$CT" pk present_at "$P"
expect_eq "F2 grown by $(printf '%s\n' "$FB" | wc -l | tr -d ' ') lines, the module reads the bytes past its offset and the edge alone" \
  "bytes _log_edge $((2 * FW))|bytes present_at $FW" "$(grep '^bytes ' "$CT" | paste -sd'|' -)"
sed 's/\[ "\$off" = 0 \] || case/off=""; case/' "${READER%/*}/lib/present.sh" > "$PL/sum"; fgrow; : > "$CT"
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
    "3|4|_log_edge $((2 * FW)) present_at $FW" "$F0|$F1|$(awk '$1 == "bytes" && $3 + 0 > m[$2] { m[$2] = $3 + 0 } END { for (x in m) print x, m[x] }' "$CT" | sort | paste -sd' ' -)"
done
# fails-when: the fold forward reads the tree's log, not the copy, past an edge a plain read moved: a line rewritten
# there at equal length decides.
fsound() { fgrow; pk reader_events "$P" >/dev/null; sed -i '' 's/|ev=step|n=4|/|ev=step|n=7|/' "$D/record/flat/run.log"; fdoor "$1"; }
sed 's/src="\$_LC_COPY"/src="$LOG_READ"/' "${READER%/*}/lib/present.sh" > "$PL/tree"
expect_eq "S1 the copy's edge moved past the kept offset and a step rewritten in the log behind it: a decider answers the copy's step" \
  "1|4" "$(fgrow; pk reader_events "$P" >/dev/null; [ "$(cat "$FK.edge")" -gt "$(sed -n '1s/^present\/v2|\([0-9]*\)|.*/\1/p' "$ST")" ] && echo 1)|$(fsound fresh)"
expect_eq "S1-1 …where a fold reading the tree's log answers the hand's" "7" "$(cmp -s "$PL/tree" "${READER%/*}/lib/present.sh" || fsound "$PL/tree")"
# fails-when: a landing reader answers otherwise from the kept landing lines than from the whole log at some prefix, as
# when a row made ready again after a return (line 11), or returned again after a later ready, reads through the facts.
N=0; HP="$D/plans/epic-x/hist.plan.md"; HR="$(mktemp -d)"
HX="$(fl ready "row=T18|commit=$H|name=a|sid=s1|debt=a.test.sh"; fl carry "row=T18|commit=$H"; fl carry "row=T18|commit=$H"
  fl candidate "row=T18|commit=$G|base=$H"; for v in none none red; do fl verdict "row=T18|commit=$G|suite=a.test.sh|result=$v|log=$v.log"; done
  fl batch "id=b1|rows=T18,T15|commit=$G"; fl carry "row=T18|commit=$H"; fl returned "row=T18|commit=$H|why=red"
  fl ready "row=T18|commit=$H|name=a|sid=s1|debt=a.test.sh"; fl ready "row=T15|commit=$G|name=b"; fl returned "row=T15|commit=$G|why=x"
  fl ready "row=T15|commit=$H|name=b"; fl returned "row=T15|commit=$G|why=x"; fl run "log=r.log|head=$H|rc=0|starter=person"
  fl stop 'turn=1|idle=T9'; fl room 'free=1|waiting=1'; fl tree "commit=$H"
  fl verdict "row=T18|commit=$G|suite=a.test.sh|result=green|log=g.log|admitted=5"; fl published "row=T18|commit=$G|kind=queue")"
hist() {  # -> `<prefix> <fold>` per kept answer not the whole log's; |<folds answering>|<T18 open at 11>|<tree, published>
  printf '%s\n' "$HX" | head -1 | plan hist; seal_fixture "$HP"
  printf '%s\n' "$HX" | tail -n +2 | bash -c '. "$1/lib/line.sh" && . "$1/lib/units.sh" && . "$1/lib/proof.sh" && . "$1/lib/patrol.sh" && . "$3/poker/line.sh" && _lr_reader || exit 9
    for f in ${PLANT:-}; do . "$f"; done; L="$2"; K="$(ls "$4"/.git/bionic-seal/hist.*.log)"
    typed() { line_lines "$1" | awk -F"|" -v t=" ${PRESENT_LANDING:-} " "$_LINE_FIELDS_AWK"'\''{ e = line_kv("ev") } e != "carry" && index(t, " " e " ")'\''; }
    hf() { local f; for f in "typed $L" "_line_fold $L" "_line_entry_facts $L" "_line_none_logs $L T18 $6 a.test.sh" "_line_red_log $L T18 $6 a.test.sh" \
      "_line_proved $L a.test.sh $6 full" "_line_head_verdict $L $6 a.test.sh" "_line_declared $L T18 $6" "units_record_landings $L" "_lr_made $5 $7"
      do printf "%s %s\n" "${f%% *}" "$($f 2>/dev/null | sed "s/^[0-9]*	//" | paste -sd";" -)"; done; }
    n=1; while IFS= read -r l; do n=$((n + 1)); printf "%s\n" "$l" | tee -a "$K" >> "$L"; line_lines_keep "$L"
      w="$(line_lines() { line_held "$1" && cat "$1"; }; hf "$@")"; a="$(hf "$@")"; r="$(_PRESENT_ST=""; PRESENT_STATE=-; line_lines_keep "$L"; hf "$@")"
      [ "$n" != 11 ] || o="$(_line_fold "$L" | cut -f1 | paste -sd, -)"; y="$y $(printf "%s\n" "$a" | sed -n "s/^\([^ ]*\) ..*/\1/p" | paste -sd" " -)"
      { diff <(printf "%s\n" "$w") <(printf "%s\n" "$a"); diff <(printf "%s\n" "$w") <(printf "%s\n" "$r"); } | sed -n "s/^> \([^ ]*\).*/$n \1/p" | sort -u; done
    printf "|%s|%s|%s %s\n" "$(printf "%s\n" $y | sort -u | grep -c .)" "$o" "$(line_lines "$L" | grep -c "|ev=tree|")" "$(line_lines "$L" | grep -c "|ev=published|")"' \
    _ "${READER%/*}" "$D/record/hist/run.log" "$BIONIC_HOOKS_DIR" "${D%/*}" "$HP" "$G" "$HR" 2>&1; }
expect_eq "H1 every landing fold answers the same from the kept lines, folded forward and rebuilt, as from the whole log at every prefix" \
  "|10|T18|0 1" "$(hist | paste -sd' ' -)"
sed 's/printf .%s. "\$PRESENT_LINES"/printf "%s" "$PRESENT_FACTS"/' "${READER%/*}/lib/line.sh" > "$PL/facts"
expect_match "H1-1 …where lines served by the collapsing fold list nothing for the row made ready again, and answer otherwise" \
  "*11 _line_fold*|*||*" "$(cmp -s "$PL/facts" "${READER%/*}/lib/line.sh" || PLANT="$PL/facts" hist | paste -sd' ' -)"
# fails-when: a landing reader reads the log whole again once it has grown, where the kept landing lines hold it.
ldoor() {  # <lines|report> -> the landings it reads
  bash -c '. "$1/lib/line.sh" && . "$1/lib/patrol.sh" && . "$3/poker/line.sh" && case "$4" in lines) line_lines "$2" | grep -c "|ev=published|" ;;
    *) landing_report "$5" / no | sed -n "s/^landings: queue=\([0-9]*\).*/\1/p" ;; esac' _ "${READER%/*}" "$D/record/flat/run.log" "$BIONIC_HOOKS_DIR" "$1" "$P" 2>/dev/null
}
for door in lines report; do
  fseal; F0="$(ldoor "$door")"; fadd; : > "$CT"; F1="$(BIONIC_COUNT="$CT" ldoor "$door")"
  expect_eq "F2-$door the landing $door, read again after the log grew, reads the edge and the new lines alone" \
    "1|2|_log_edge $((2 * FW)) present_at $FW" "$F0|$F1|$(awk '$1 == "bytes" && $3 + 0 > m[$2] { m[$2] = $3 + 0 } END { for (x in m) print x, m[x] }' "$CT" | sort | paste -sd' ' -)"
done
# fails-when: a reader fed by line_lines, _lr_lines or _lr_events compares an event type the kept landing lines leave out.
ltypes() {  # <files> -> `<function> <type>` per type a function fed by a landing door compares
  awk -v types="$(. "${READER%/*}/lib/log.sh" >/dev/null 2>&1; printf '%s settled' "$LOG_TYPES")" '
    BEGIN { n = split(types, t, " "); for (i = 1; i <= n; i++) ty[t[i]] = 1 }
    FNR == 1 { fn = "" }
    /^[A-Za-z_][A-Za-z0-9_]*\(\) *\{/ { fn = $0; sub(/\(.*/, "", fn) }
    { k = (fn == "") ? "main:" FILENAME : fn; body[k] = body[k] "\n" $0 }
    /^}( |;|$)/ { fn = "" }
    END {
      for (f in body) if (f !~ /^(line_lines|_lr_lines|_lr_events|line_lines_keep)$/ && body[f] ~ /(line_lines|_lr_lines|_lr_events) "/) {
        fed[f] = 1; s = body[f]
        while (match(s, /\| *[A-Za-z_][A-Za-z0-9_]*/)) { g = substr(s, RSTART + 1, RLENGTH - 1); sub(/^ */, "", g); if (g in body) fed[g] = 1; s = substr(s, RSTART + RLENGTH) }
      }
      for (f in fed) { s = body[f]
        while (match(s, /ev=[a-z]+|[^ ]+ *[!=]= *"[a-z]+"|[^ ]+ *!?~ *\/\^?\(?[a-z|]+\)?\$?\//)) {
          w = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
          sub(/^[^ ]+ *(!?~|[!=]=) */, "", w); gsub(/^ev=|["\/^()$]/, "", w); m = split(w, ws, "|")
          for (i = 1; i <= m; i++) if (ws[i] in ty) print f, ws[i] } } }' "$@" | sort -u
}
LT="$(ltypes "$BIONIC_HOOKS_DIR"/*.sh "$BIONIC_HOOKS_DIR"/poker/*.sh "${READER%/*}"/*.sh "${READER%/*}"/lib/*.sh)"
LS="$(. "${READER%/*}/lib/present.sh" 2>/dev/null; printf ' %s ' "${PRESENT_LANDING:-}")"
expect_regex "L1 meta: the compared types are found" '^[1-9][0-9]* published$' "$(printf '%s\n' "$LT" | grep -c ' ') $(printf '%s\n' "$LT" | sed -n 's/^_line_count_git //p')"
expect_eq "L1 every type a landing reader compares is one the kept landing lines hold" "" "$(printf '%s\n' "$LT" | awk -v s="$LS" 'NF == 2 && !index(s, " " $2 " ")')"
printf 'r_tree() {\n  line_lines "$1" | awk -F"|" "$_LINE_FIELDS_AWK"'"'"'line_ev() == "tree"'"'"'\n}\n' > "$PL/tree.sh"
expect_eq "L1-1 …where a reader of a type the lines leave out is found" "r_tree tree" "$(ltypes "$PL/tree.sh")"
# fails-when: a timed command starts more programs on a longer log, or reads its log whole again once it has grown.
SPS="$(sp_copy 1500)" && SPL="$(sp_copy 11700)" || no "F1 meta: the copies are built" "$(tail -2 "$SPD"/build-*.log)"
read -r CS CSR <<< "$(sp_count "$SPS" card)"; read -r CL CLR <<< "$(sp_count "$SPL" card)"
expect_regex "F1 meta: the release card's count reads, at both lengths" '^[1-9][0-9]* [1-9][0-9]*$' "$CS $CL"
expect_eq "F1 card: the release card starts the same programs on about 1,500 and about 11,700 lines" "$CS" "$CL"
read -r TS TSR <<< "$(sp_count "$SPS" tick)"; read -r TL TLR <<< "$(sp_count "$SPL" tick)"
expect_regex "F1 meta: the tick's count reads, at both lengths" '^[1-9][0-9]* [1-9][0-9]*$' "$TS $TL"
expect_eq "F1 tick: the same programs start on about 1,500 and about 11,700 lines" "$TS" "$TL"
read -r KS KSR <<< "$(sp_count "$SPS" check)"; read -r KL KLR <<< "$(sp_count "$SPL" check)"
expect_regex "F1 meta: the checked advance's count reads, at both lengths, and it advances" '^[1-9][0-9]* [1-9][0-9]* would advance$' \
  "$KS $KL $(sed -n 's/.*--check: //p' "$SPL/plain/out/count-check.out")"
expect_eq "F1 check: the checked advance starts the same programs on about 1,500 and about 11,700 lines" "$KS" "$KL"
for c in resume sitrep; do
  read -r a _ <<< "$(sp_count "$SPS" "$c")"; read -r b _ <<< "$(sp_count "$SPL" "$c")"; printf -v "SPN_$c" '%s' "$a"
  expect_regex "F1 meta: $c's count reads, at both lengths" '^[1-9][0-9]* [1-9][0-9]*$' "$a $b"
  expect_eq "F1 $c: the same programs start on about 1,500 and about 11,700 lines" "$a" "$b"
done
# Each grown case below runs on the copy as the last one left it, so every count before them reads the copy as built.
CW="$(sp_whole "$SPL" card "$(sp_grow "$SPL" card)")"
expect_regex "F2 meta: the grown card's reads are counted" '^[1-9][0-9]* [0-9]+$' "$CW"
expect_eq "F2 card: the grown log is read whole at most 13 times, the count reached (14 at 4e17b862a)" "within" \
  "$(awk -v w="${CW#* }" 'BEGIN { print (w <= 13) ? "within" : w " whole reads" }')"
TW="$(sp_whole "$SPL" tick "$(sp_grow "$SPL" tick)")"
expect_regex "F2 meta: the grown tick's reads are counted" '^[1-9][0-9]* [0-9]+$' "$TW"
expect_eq "F2 tick: the grown log is read whole at most 2 times, the count reached (16 in a tick at 4e17b862a)" "within" \
  "$(awk -v w="${TW#* }" 'BEGIN { print (w <= 2) ? "within" : w " whole reads" }')"
KW="$(sp_whole "$SPL" check "$(sp_grow "$SPL" check)")"
expect_regex "F2 meta: the grown check's reads are counted" '^[1-9][0-9]* [0-9]+$' "$KW"
expect_eq "F2 check: the grown log is read whole at most 2 times, the count reached (5 at 4e17b862a)" "within" \
  "$(awk -v w="${KW#* }" 'BEGIN { print (w <= 2) ? "within" : w " whole reads" }')"
for c in "resume 1 5" "sitrep 0 9"; do
  set -- $c; w="$(sp_whole "$SPL" "$1" "$(sp_grow "$SPL" "$1")")"
  expect_regex "F2 meta: the grown $1's reads are counted" '^[1-9][0-9]* [0-9]+$' "$w"
  expect_eq "F2 $1: the grown log is read whole no more often than the count reached, $2 ($3 at d4fc46430)" "within" \
    "$(awk -v w="${w#* }" -v n="$2" 'BEGIN { print (w <= n) ? "within" : w " whole reads" }')"
done
# fails-when: the release base walks the tags one git start each, or a git without the ahead-behind atom finds another base.
RBR="$(mktemp -d)"; mkdir -p "$RBR/bin" "$RBR/r/docs/plans/x"; git -C "$RBR/r" init -q -b main
rbc() { git -C "$RBR/r" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "$1"; }
rbc a; git -C "$RBR/r" tag v1; rbc b; git -C "$RBR/r" -c user.name=t -c user.email=t@t tag -a v2 -m v2; rbc c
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


section "CEILING"
# fails-when: a timed command starts more programs than tests/lib/starts.ceiling allows it; the file names a command
# this suite does not measure, or leaves one out; a line's ceiling is above half its 2.6.0 count and the line states no
# raise (C0 to C7, planted in C8).
expect_eq "C0 the file names the seven timed commands measured here, each once" "card check resume sitrep stop tick wall" \
  "$(awk '$1 !~ /^#/ && NF { print $1 }' "$SCF" 2>/dev/null | sort | paste -sd' ' -)"
for c in "C1 tick TS" "C2 card CS" "C3 check KS" "C4 resume SPN_resume" "C5 sitrep SPN_sitrep" "C6 stop BT_START_stop" "C7 wall BT_START_wall"; do
  set -- $c; n="$3"
  echo "flat: $2 starts=${!n:-none} ceiling=$(sc_ceil "$SCF" "$2") 2.6.0=$(awk -v k="$2" '$1 == k { print $3 }' "$SCF")"
  expect_eq "$1 $2: at most $(sc_ceil "$SCF" "$2") programs start on the 100-row copy, its ceiling in tests/lib/starts.ceiling" "within" \
    "$(sc_judge "$SCF" "$2" "${!n:-x}")"
done
# The judge on a planted file: each line is refused for its own reason, and the lines that hold say so beside them.
SCP="$SANDBOX/starts.ceiling"
printf '%s\n' 'tick 300 602' 'card 301 602' 'resume 500 782' 'sitrep 500 782 # raise: starts-raise: sitrep 500' \
  'check 500 782 # raise: starts-raise: check 499' 'wall 190 159 # raise: starts-raise: wall 190' > "$SCP"
SCR=""; for c in "tick 300" "tick 301" "card 1" "resume 1" "sitrep 1" "check 1" "wall 1" "stop 1"; do set -- $c; SCR="$SCR$1:$(sc_judge "$SCP" "$1" "$2")|"; done
expect_eq "C8 a ceiling above half its 2.6.0 count is refused unless its line states the raise; half itself, and a stated raise, hold" \
  "tick:within|tick:starts=301 over ceiling 300|card:within|resume:ceiling 500 is above half the 2.6.0 count 782 and states no raise|sitrep:within|check:ceiling 500 is above half the 2.6.0 count 782 and states no raise|wall:ceiling 190 is above the 2.6.0 count 159|stop:no line for stop|" \
  "$SCR"


finish
