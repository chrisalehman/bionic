#!/bin/bash
# tests/time-target.test.sh — every key within its ceiling, and the judge of its target; tests/time-target-2.test.sh,
# which runs alone, times each key against it:
#   §TIME     the tick's planted fold caught past its target (load only slows a run, so it cannot pass it), the
#             targets' reader, and nothing left beside the log by any key
#   §TOOL     tools/speed.sh's least=, its stop at a run within, the ready copy's tree
#   §BUDGET   the turn end folding the log four times is caught on the speed tool's copies
#   §TURN-END a turn end that reaches its duties costs in UTF-8 what it costs in C
#   §CEILING  each key's program starts at 1,914 lines within its ceiling
#   §NO-WAIVER a log with no waiver pays nothing for the waiver's rule
#   §KEPT     a pass over a still run reads no byte of the log
# FIXTURE FIDELITY: every figure is the speed tool's own run of the command, under the shell the host starts it with, on copies
# of the generator's 100-row run (tests/lib/fixture-run.sh). The copies live under the
# suite's TMPDIR, outside any `.bionic` path, so the governing-skill wall answers the guard key's edit on its usual path.
# ANTI-VACUITY: t2's red sits beside the tick's row on the same copy and the same reader; t3's two refusals beside the real
# table read whole; each plant is proven planted once and taken out.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/time-target.prelude.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/newest-bash.sh"
NEWEST_BASH="$(ht_newest_bash)"

fl_count() {
  mkdir -p "$1/fl" && SPEED_DIR="$1" bash "$SPT" count "$2" 2>/dev/null | sed -n '/^starts=/{p;q;}' > "$1/fl/${3:-$2}.line"
}
fl_f() { tt_kv "$3" "$(cat "$1/fl/$2.line" 2>/dev/null)"; }  # <copy> <as> <field>
SCT="$(. "$CEILINGS" && printf '%s' "$SC_CEILING")"
sc_ceil() { tr ' ' '\n' <<< "$1" | awk -F= -v k="$2" '$1 == k { print $2; exit }'; }
sc_judge() { local c; c="$(sc_ceil "$1" "$2")"; case "$c" in '') echo none ;; *[!0-9]*) echo nan ;; *) [[ $3 =~ ^[0-9]+$ ]] && [ "$3" -le "$c" ] && echo within || echo over ;; esac; }  # <table> <command> <starts>
tt_clean() { [ -z "$(git -C "$1" status --porcelain)" ] && echo clean; }  # <tree> -> clean when nothing differs

# Both built before any timing, so no timed run shares the machine with a build.
tt_build 1900 & tt_build 11700 & wait
FS="$(fl_copy 1900)"; FL="$(fl_copy 11700)"; BT_S="$FS"; BT_L="$FL"

section "TIME — each timed command over the 11,701-line log within its bound"
# fails-when: the log folded whole on the tick's path goes uncaught, as when the judge reads another command, another field than least=,
# or compares the other way (t2, planted); a key of the table with no target, or a target that is no number, passes, as when the
# loop reads the targets' keys and not the table's (t3).
TT_B="$(tt_bounds "$CEILINGS" "$TARGETS")"; TT_BR=$?
TT_KEYS="$(fl_keys "$CEILINGS")"; TT_KN="$(printf '%s\n' $TT_KEYS | grep -c .)"
expect_eq "T meta: every key of the table has a number for its target, read from a file in seconds" "0 $TT_KN" \
  "$TT_BR $(printf '%s\n' "$TT_B" | awk 'NF == 2 { n++ } END { print n + 0 }')"
# One whole fold costs the tick about half a second here, inside the margin a target keeps; twenty pass it.
TT_PLANT='    bionic_need reader.sh reader_facts && for _tt in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do reader_facts "$POKER_RUN_PLAN" >/dev/null; done'
anchor insert hooks/poker/tick.sh '    [ -z "$LT_REC" ] || { bionic_need line.sh line_held && bionic_need reader.sh reader_kept_read; }' "$TT_PLANT" "$SANDBOX/tick.sh"
TT_TB="$(printf '%s\n' "$TT_B" | awk '$1 == "tick" { print $2 }')"
tt_plant() {  # <copy> -> `<clean before> <planted> <clean after>`; the planted tick timed as tick-plant
  local p="$1/plain/proj" n
  printf '%s ' "$(tt_clean "$p")"
  cat "$SANDBOX/tick.sh" > "$p/hooks/poker/tick.sh"; n="$(grep -cF "$TT_PLANT" "$p/hooks/poker/tick.sh")"
  tt_time "$1" tick "$TT_TB" tick-plant >/dev/null; git -C "$p" checkout -q -- .
  printf '%s %s\n' "$n" "$(tt_clean "$p")"
}
expect_eq "t2 meta: the copy clean before the plant, planted once, clean after" "clean 1 clean" "$(tt_plant "$FL")"
TT_PW="$(tt_kv least "$(cat "$SPD/time/tick-plant.line" 2>/dev/null)")"
expect_regex "t2 meta: the planted tick was timed, $(tt_kv runs "$(cat "$SPD/time/tick-plant.line" 2>/dev/null)") run(s)" '^[0-9]+\.[0-9]+$' "$TT_PW"
expect_true "(t2) a fold planted in the tick is caught: least ${TT_PW:-none} s past its bound ${TT_TB:-none} s" tt_past "$TT_PW" "$TT_TB"
{ cat "$CEILINGS"; echo 'SC_CEILING="$SC_CEILING zz=1"'; } > "$SANDBOX/ceilings.sh"
TT_Z="$(tt_bounds "$SANDBOX/ceilings.sh" "$TARGETS")"; TT_ZR=$?
awk -F'\t' '$1 != "tick"' "$TARGETS" > "$SANDBOX/no-tick.target"
TT_T="$(tt_bounds "$CEILINGS" "$SANDBOX/no-tick.target")"; TT_TR=$?
awk -F'\t' 'BEGIN { OFS = "\t" } $1 == "tick" { $2 = "fast" } 1' "$TARGETS" > "$SANDBOX/nan.target"
TT_X="$(tt_bounds "$CEILINGS" "$SANDBOX/nan.target")"; TT_XR=$?
expect_eq "(t3) a key with no target fails" "1 zz: no target|1 tick: no target|1 tick: no target" \
  "$TT_ZR $(printf '%s\n' "$TT_Z" | grep -F ': no target')|$TT_TR $(printf '%s\n' "$TT_T" | grep -F ': no target')|$TT_XR $(printf '%s\n' "$TT_X" | grep -F ': no target')"
printf 'unit\tms\n' > "$SANDBOX/ms.target"; tail -n +2 "$TARGETS" >> "$SANDBOX/ms.target"
expect_eq "t3 a first line naming another unit fails" 2 "$(tt_bounds "$CEILINGS" "$SANDBOX/ms.target" >/dev/null; echo $?)"
# fails-when: a line holds an interim ceiling past its target and the judge reads either field, so the key passes (t4).
awk -F'\t' 'BEGIN { OFS = "\t" } $1 == "tick" { $3 = $2 * 2 } 1' "$TARGETS" > "$SANDBOX/interim.target"
TT_I="$(tt_bounds "$CEILINGS" "$SANDBOX/interim.target")"; TT_IR=$?
expect_eq "(t4) a line with a third field fails, where the table as written passes" "3 tick: a third field|0" \
  "$TT_IR $(printf '%s\n' "$TT_I" | grep -F ': a third field')|$TT_BR"
# fails-when: a command writes a file of answers beside the log, or leaves an empty file in the home (o1); the reader of the home
# misses a planted leftover and an empty token (o1 meta).
tt_leave() {
  ( . "$SPT" || exit 9; for c in plain pr ready dispatch; do sp_restore "$1/$c" || exit 9; done
    for k in $TT_KEYS; do sp_cmd "$k" "$1"; in="$(sp_input "$1/$SP_COPY" "$k-leave")"; sp_env "$1/$SP_COPY" "${SP_CMD[@]}" < "$in" > /dev/null 2>&1; done
    for c in plain pr ready dispatch; do sp_settle "$1/$c"; tt_home "$1/$c" "$c"; done )
}
tt_home() {  # <copy> <name> -> `<name> <file>` per file of the home named for its log, or empty
  local h="$1/proj/.git/bionic-seal" f s
  s="$(cd "$h" && ls -- *.copy 2>/dev/null | head -1)"; s="${s%.copy}"
  for f in "$h"/* "$h"/.[!.]*; do [ -f "$f" ] || continue
    case "${f##*/}" in "$s".*) printf '%s %s\n' "$2" "${f##*/}" ;; *) [ -s "$f" ] || printf '%s %s\n' "$2" "${f##*/}" ;; esac
  done | sed "s|$s|<log>|"
}
tt_left() { /usr/bin/grep -v -E ' <log>\.(log|keys|copy)$' || true; }
TT_L="$(tt_leave "$FL")"
expect_eq "o1 meta: each copy's home holds the log, its keys and its record" "4 4 4" \
  "$(for x in log keys copy; do printf '%s\n' "$TT_L" | grep -c " <log>\.$x\$"; done | paste -sd' ' -)"
expect_eq "(o1) beside the log stand only the keys file and the copy's record, and no empty file" "" "$(printf '%s\n' "$TT_L" | tt_left)"
TT_PL="$(seal_leftover "$FL/plain/proj/$BT_PLAN" .present x)"; TT_PE="$(seal_leftover "$FL/plain/proj/$BT_PLAN" .log.w.4242)"
expect_eq "o1 meta: a planted leftover and an empty token are both read" "plain <log>.log.w.4242|plain <log>.present" \
  "$(tt_home "$FL/plain" plain | tt_left | sort | paste -sd'|' -)"
rm -f "$TT_PL" "$TT_PE"

section "TOOL — the speed tool's least, its stop at a run within, and the ready copy's tree"
# fails-when: the median line's least= is not the least of its valid walls (W-LEAST); SPEED_WITHIN stops before a run within
# or runs on past one (W-WITHIN); the ready copy links a tree the launch did not make, so a dangling link stands where its
# fallback should run (W-TREE).
expect_eq "W-LEAST each median line's least= is the first of its sorted walls: the planted tick's" "1 0" \
  "$(cat "$SPD"/time/*.line 2>/dev/null | awk '{ w = l = "-"; for (i = 1; i <= NF; i++) { if ($i ~ /^walls=\[/) { w = substr($i, 8); sub(/\]$/, "", w) } else if ($i ~ /^least=/) l = substr($i, 7) }
    n++; if (w == "-" || w != l) bad++ } END { print n + 0, bad + 0 }')"
tt_runs() { SPEED_DIR="$FL" SPEED_WITHIN="$1" SPEED_LOAD_WAIT=0 bash "$SPT" time opening 3 2>/dev/null | sed -n 's/^median .* runs=\([0-9]*\) .*/\1/p'; }
expect_eq "W-WITHIN a bound no run meets takes the three runs asked, one every run meets stops at the first" "3 1" "$(tt_runs 0.01) $(tt_runs 60)"
tt_tree() {  # <made tree> -> where the ready copy's tree link points, or `none` with the link's exit
  local d="$SANDBOX/tree-$1"
  mkdir -p "$d/proj/.worktrees" && { [ "$1" = none ] || mkdir -p "$d/proj/.worktrees/$1"; }
  "${NEWEST_BASH:-false}" -c '. "$1" && sp_tree_link "$2/proj" 7 "$2/tree"; r=$?; if [ -L "$2/tree" ]; then readlink "$2/tree"; else echo none; fi; echo "rc=$r"' _ "$SPT" "$d" \
    | sed "s|$d/proj/||" | paste -sd' ' -
}
expect_eq "W-TREE the tree the launch made is linked whatever its wave's prefix, and none is linked when it made none" \
  ".worktrees/01-T7 rc=0|.worktrees/60-T7 rc=0|none rc=1" "$(tt_tree 01-T7)|$(tt_tree 60-T7)|$(tt_tree none)"

section "BUDGET — the turn end folding the log four times is caught on the speed tool's copies"
# fails-when: the turn end folds the log four times, as at 2.6.0 (B0, planted in both copies where it reads the run's step,
# lib/run.sh `run_open`), and its starts stay within the ceiling, its log reads at 11,701 lines stay within a tenth of those
# at 1,914, and its starts at 15 ms plus own work within half the deadline its wall cuts at (sc_deadline: the host's limit
# less the margin). Starts and bytes are the tool's `count`; own work is the best of three `time` runs less the starts at the
# start cost measured beside it. A plant the turn end no longer reaches is caught by its reads (B0 meta).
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
for bt_n in 1914 11701; do
  BT_N="$(awk 'END { print NR }' "$(run_log "$SPD/l${bt_n%??}00/plain/proj/$BT_PLAN")" 2>/dev/null)"
  expect_true "BUDGET fixture: the tool's copy's log holds $bt_n lines (${BT_N:-none: $(fl_why "${bt_n%??}00")})" \
    test "${BT_N:-0}" -ge "$bt_n"
done
fl_copy x >/dev/null; expect_contains "B-WHY a copy not built says why in its builder's words" "are numbers" "$(fl_why x)"
bt_log() { wc -c < "$(run_log "$1/${2:-plain}/proj/$BT_PLAN")" | tr -d ' '; }  # <copies> [<copy>] -> its log's bytes
# bt_hook <hook> <label> <exit> <stderr witness> <starts reached> <whole reads> -> the planted fold caught
bt_hook() {
  local l s half o e sum n flat
  l="$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$BT_L" "$1" 2>&1 | tail -1)"; printf '%s\n' "$l" > "$SANDBOX/bt-long.line"
  s="$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$BT_S" "$1" count 2>&1 | tail -1)"
  half="$(/bin/bash -c '. "$1" && sc_deadline "$2" && echo "$SC_S"' _ "$CEILINGS" "$1")"
  sum="$(printf '%s\n' "$l" | awk -v d="${half:-0}" '{ for (i = 1; i <= NF; i++) { split($i, kv, "="); v[kv[1]] = kv[2] } }
    END { own = v["wall_s"] - v["starts"] * v["start_ms"] / 1000; printf "%.2f %.2f %.2f", v["starts"] * 0.015 + own, own, d / 2 }')"
  n="$(tt_kv starts "$l")"
  flat="$(awk -v a="$(tt_kv log_read "$l")" -v b="$(tt_kv log_read "$s")" -v k="$6" -v x="$(bt_log "$BT_L")" -v y="$(bt_log "$BT_S")" \
    'BEGIN { if (a == "" || b == "") print "unread"; else if (a - k * x <= (b - k * y) * 1.1) print "flat"; else print "grows" }')"
  echo "hook-timeout: $2 $1: long $l; short $s → bytes $flat; starts at 15 ms plus own work, own work, half the deadline: $sum"
  # What it prints is read from its untraced first run: under the count's exported xtrace, a shell with no BASH_XTRACEFD
  # (bash 3.2 as /bin/sh) traces to stderr.
  o="$(cat "$BT_L/plain/out/$1-1.out" 2>/dev/null)"; e="$(cat "$BT_L/plain/out/$1-1.err" 2>/dev/null)"
  expect_true "$2 $1 meta: its first timed run kept what it printed" test -f "$BT_L/plain/out/$1-1.out" -a -f "$BT_L/plain/out/$1-1.err"
  expect_regex "$2 $1 answered as at its far side: exit $3, the log read" "^starts=[1-9][0-9]* rc=$3 log_read=[1-9]" "$l"
  if [ "$4" = SILENT ]; then expect_eq "$2 $1 …silent" "" "$o$e"; else expect_contains "$2 $1 …$4" "$4" "$e"; fi
  set -- "$1" "$2" ${sum:-9 9 0} "$5" "$6"
  expect_true "$2 $1 folding the log four times is caught: ${n:-?} starts > $6, bytes $flat, or $3 s > $5 s" \
    awk -v n="${n:-0}" -v r="$6" -v f="$flat" -v b="$3" -v h="$5" 'BEGIN { exit !(n > r || f != "flat" || (h > 0 && b > h)) }'
}
for bt in "$BT_L" "$BT_S"; do cat >> "$bt/plain/proj/payload/scripts/lib/run.sh" <<'PLANT'
f="$(declare -f run_open)"; eval "_bt_open${f#run_open}"
run_open() {
  ( bionic_need reader.sh reader_facts && ev="$(reader_events "$1")" && reader_events() { printf '%s\n' "$ev"; }
    for i in 1 2 3 4; do reader_facts "$1"; done ) >/dev/null 2>&1
  _bt_open "$@"
}
PLANT
done
expect_true "B0 meta: the plant wraps the long copy's run_open" /bin/bash -c '. "$1/run.sh" && declare -F _bt_open' _ "$BT_L/plain/proj/payload/scripts/lib"
bt_hook stop B0 0 SILENT "$(sc_ceil "$SCT" stop)" 0
BT_R="$(tt_kv log_read "$(cat "$SANDBOX/bt-long.line" 2>/dev/null)")"
expect_true "B0 meta: the planted turn end reads the long log whole, ${BT_R:-none} bytes of $(bt_log "$BT_L")" test "${BT_R:-0}" -ge "$(bt_log "$BT_L")"
for bt in "$BT_L" "$BT_S"; do git -C "$bt/plain/proj" checkout -q -- payload/scripts/lib/run.sh; done

section "TURN-END — a turn end that reaches its duties costs in a UTF-8 locale what it costs in the C one"
# fails-when: lib/stop.sh `stop_fill_ledger` judges in the caller's locale, where bash 3.2 and awk walk the run's facts a
# character at a time, a quarter more; or it leaves before its duties, as the tool's `stop` payload, which names no
# transcript, does (E1, said=). Runs taken in turn, so load slows both.
cat > "$SANDBOX/turn-end.sh" <<'TE'
. "$1/tools/speed.sh"; d="$2/plain"; t="$d/turn"; sp_shell "$d/proj/hooks/stop.sh"; TIMEFORMAT=%R
echo '{"type":"user","message":{"content":"go on"},"uuid":"u-turn"}' > "$t"
SP_IN="{transcript_path:\"$t\", hook_event_name:\"Stop\"}"; in="$(sp_input "$d" turn)"
turn() { sp_restore "$d"; { time sp_env "$d" env LANG=en_US.UTF-8 LC_ALL="$2" "$SP_SHELL" hooks/stop.sh < "$in" > /dev/null 2>&1; } 2>&1 | sed "s/^/$1=/"; }
for i in 1 2 3 4 5; do turn utf ''; turn c C; done | sort -t= -k1,1 -k2n | awk -F= '!s[$1]++'
echo "said=$(tail -1 "$(sp_log "$d")" | grep -c '|ev=stop|.*|turn=u-turn|')"
sp_restore "$d"
TE
TE_L="$("${NEWEST_BASH:-false}" "$SANDBOX/turn-end.sh" "$BIONIC_SCRIPTS_DIR" "$FL" 2>&1 | xargs)"
expect_true "E1 UTF-8 costs under an eighth more than C: $TE_L" \
  awk -v l="$TE_L" 'BEGIN { split(l, t, /[ =]/); exit !(t[1] == "c" && t[3] == "utf" && t[4] * 8 < t[2] * 9 && t[6] == 1) }'

section "CEILING — each key's program starts at 1,914 lines within its ceiling"
# fails-when: a key's starts at 1,914 lines pass its ceiling (C-<key>); a key added to the table goes unmeasured, as when
# the loop reads a fixed list (C0).
for k in $TT_KEYS; do fl_count "$FS" "$k"; done
fl_ceilings() {  # <ceilings file> <copy> -> `<key> <starts> <verdict>` per key; `<key>: no measurement` and 1 for one not counted
  local k s t rc=0; t="$( . "$1" && printf '%s' "$SC_CEILING")"
  for k in $(fl_keys "$1"); do s="$(fl_f "$2" "$k" starts)"
    case "$s" in ''|*[!0-9]*) echo "$k: no measurement"; rc=1 ;; *) echo "$k $s $(sc_judge "$t" "$k" "$s")" ;; esac
  done
  return $rc
}
FC="$(fl_ceilings "$CEILINGS" "$FS")"; FCR=$?
expect_eq "C0 meta: the table's own loop measures each of its keys" "0 $TT_KN" "$FCR $(printf '%s\n' "$FC" | awk 'NF == 3 { n++ } END { print n + 0 }')"
while read -r k s v; do
  expect_true "C-$k starts within its ceiling, $(sc_ceil "$SCT" "$k"): $s starts at 1,914 lines" test "$v" = within
done <<< "$FC"
# fails-when: the tool traces on a descriptor a hook closes.
expect_true "C-FD the wall's own checks are counted" test "$(fl_f "$FS" wall starts)" -gt 9
# fl_mut <copy> <as> <line> <awk over l> -> the close counted as <as> on an edited close-out.sh
fl_mut() {
  local p="$1/plain/proj" t="$1/plain/proj/payload/scripts/close-out.sh"
  printf '%s ' "$(tt_clean "$p")"
  awk -v l="$3" "$4" "$t" > "$SANDBOX/close-out.sh" && cat "$SANDBOX/close-out.sh" > "$t"
  fl_count "$1" close "$2"; git -C "$p" checkout -q -- .
  tt_clean "$p"
}
FL_M2='  [ -n "$CO_SC_LINES" ] || co_scorecard'
expect_eq "C-close mutant: the copy clean before and after co_scorecard called again in the check" "clean clean" \
  "$(fl_mut "$FS" close-m2 "$FL_M2" 'index($0, "if ! co_cont_has_heading \"## Scorecard\"") { print l } { print }')"
expect_eq "C-close mutant: the close's own count is within its ceiling and the one with the scorecard child is over" "within over" \
  "$(sc_judge "$SCT" close "$(fl_f "$FS" close starts)") $(sc_judge "$SCT" close "$(fl_f "$FS" close-m2 starts)")"
FZ="$(fl_ceilings "$SANDBOX/ceilings.sh" "$FS")"; FZR=$?
expect_eq "C0 a key added to the table with no measurement fails the loop" "1 zz: no measurement" "$FZR $(printf '%s\n' "$FZ" | tail -1)"
expect_eq "C-ONE only ceilings.sh states a ceiling, and starts_check reads it alone" "payload/scripts/lib/ceilings.sh lib/ceilings.sh" \
  "$(git -C "$BIONIC_SCRIPTS_DIR" grep -lE '^(SC_CEILING=|stop [0-9]+)') $(sed -n '/^starts_check()/,/^}/p' "$BIONIC_SCRIPTS_DIR/tests/lib/release-check.sh" | /usr/bin/grep -o 'lib/ceilings\.sh\|starts\.ceiling' | sort -u)"
# fails-when: C6 reads a copy the tool did not build.
CN="$(fl_f "$FS" stop starts)"; case "$CN" in ''|*[!0-9]*) CN=-2 ;; esac; CP="$FS/plain/proj/hooks/stop.sh"; SC6="stop=$CN"
awk 'NR == 1 { print; print "/usr/bin/true"; next } 1' "$CP" > "$SANDBOX/stop.sh" && cat "$SANDBOX/stop.sh" > "$CP"
CS6="$(tt_kv starts "$("${NEWEST_BASH:-false}" "$BT_SH" "$BIONIC_SCRIPTS_DIR" "$FS" stop count 2>&1 | tail -1)")"; fl_count "$FS" stop stop-c6; CT6="$(fl_f "$FS" stop-c6 starts)"
git -C "$FS/plain/proj" checkout -q -- hooks/stop.sh
expect_eq "C6-1 one start planted on the stop hook's path in the tool's copy: the tool's count and the suite's reading both rise by one, past a ceiling held at the unplanted count" \
  "$((CN + 1)) $((CN + 1)) within over" "${CS6:-none} ${CT6:-none} $(sc_judge "$SC6" stop "$CN") $(sc_judge "$SC6" stop "${CS6:-x}")"
# fails-when: the counted command's own deadline ends its count, so on a busy machine a count reads low and passes a ceiling it should fail.
cut_n() { BIONIC_DEADLINE_S=1 fl_count "$FS" "$1" "$1-cut"; fl_f "$FS" "$1-cut" starts; }  # <key> -> its starts, its deadline at one second
expect_eq "C-CUT with their deadline at one second, the commit check and the dispatch wall are counted whole" \
  "$(fl_f "$FS" wall starts) $(fl_f "$FS" dispatch starts)" "$(cut_n wall) $(cut_n dispatch)"
CW="$(fl_f "$FS" wall starts)"; CP="$FS/plain/proj/hooks/bash-walls.sh"
awk 'NR == 1 { print; print "/usr/bin/true"; next } 1' "$CP" > "$SANDBOX/wall.sh" && cat "$SANDBOX/wall.sh" > "$CP"; CWP="$(cut_n wall)"
git -C "$FS/plain/proj" checkout -q -- hooks/bash-walls.sh
expect_eq "C-CUT …and one start planted in the commit check is over a ceiling held at the count without it" "within over" \
  "$(sc_judge "wall=$CW" wall "$CW") $(sc_judge "wall=$CW" wall "$CWP")"
SCP="tick=300 wall=x"
SCR=""; for c in "tick 300" "tick 301" "wall 1" "stop 1"; do set -- $c; SCR="$SCR$1:$(sc_judge "$SCP" "$1" "$2")|"; done
expect_eq "C8 at the ceiling holds; over it, no number, no line" "tick:within|tick:over|wall:nan|stop:none|" "$SCR"

section "NO-WAIVER — on a log with no waiver the waiver's rule starts no program"
# fails-when: a rule makes the kept index again or goes on past it with no waiver in the log, so a run where nobody waived
# pays for the rule at each tick. The count to hold is the same command's with both rules answering nothing. The commit check asks neither.
NW_P="$FS/plain/proj/payload/scripts/lib/proof.sh"; NW_L="$(ls "$FS"/plain/snap/seal/*.log)"; cp "$NW_L" "$SANDBOX/nw.log"
nw_n() { fl_count "$FS" "$1" "$1-nw"; fl_f "$FS" "$1-nw" starts; }  # <key> -> its starts
nw_with() { cat >> "$NW_P"; nw_n "$1"; git -C "$FS/plain/proj" checkout -q -- .; }  # <key> <lines on stdin> -> its starts, the lines last in lib/proof.sh
expect_eq "NW-0 meta: the copy's log holds a waiver, and none once its lines are out" "1 0" \
  "$(/usr/bin/grep -c '|ev=waiver|' "$NW_L") $(/usr/bin/grep -v '|ev=waiver|' "$SANDBOX/nw.log" > "$NW_L"; /usr/bin/grep -c '|ev=waiver|' "$NW_L")"
NW_W="$(nw_n wall)"; NW_T="$(nw_n tick)"
expect_regex "NW-0b meta: the commit check and the tick are counted there" '^[1-9][0-9]+ [1-9][0-9]+$' "$NW_W $NW_T"
NW_NONE='proof_waived() { :; }; proof_findings_waived() { :; }'
expect_eq "NW-1 AC-1.4 each starts as many programs as with no waiver rule at all" "$(nw_with wall <<< "$NW_NONE") $(nw_with tick <<< "$NW_NONE")" "$NW_W $NW_T"
nw_plant() {  # <function> <its line> <the line planted for it> -> the tick's starts with it, `unplanted` when the line is gone
  local f; f="$(sed -n "/^$1() {/,/^}/p" "$NW_P")"
  case "$f" in *"  $2"*) nw_with tick <<< "${f/"  $2"/  $3}" ;; *) echo unplanted ;; esac
}
NW_M="$(nw_plant proof_waived '_proof_index "$1" || return 2' "_PROOF_INDEX=\$'\\n'\"\$(proof_facts_at \"\$1\" && _proof_index_made)\"\$'\\n'")"
expect_true "NW-2 with the kept index made again for proof_waived, the tick starts more: ${NW_M:-none} > $NW_T" test "${NW_M:-0}" -gt "$NW_T"
NW_M="$(nw_plant proof_findings_waived '_proof_index_find V || return 0' :)"
expect_true "NW-2b with its early return out of proof_findings_waived, the tick starts more: ${NW_M:-none} > $NW_T" test "${NW_M:-0}" -gt "$NW_T"
cp "$SANDBOX/nw.log" "$NW_L"

section "KEPT — a pass over a still run reads what its look kept, and no byte of the log"
# fails-when: a kept pass reads the log (K1); merge facts gone, short or of another version are trusted (K3); a request
# closed on the host, seen on a kept pass, opens no ask, or the pass after that write is kept (K2).
for kc in "$FS" "$FL"; do
  [ "$kc" = "$FS" ] || fl_count "$kc" watch-kept; fl_count "$kc" watch-cold
  KB="$(bt_log "$kc" pr)"; KC="$(fl_f "$kc" watch-cold log_read)"
  expect_true "K1 meta: a cold pass on ${kc##*/} reads its log whole, ${KC:-none} of ${KB:-?} bytes" test "${KC:-0}" -ge "${KB:-1}"
  expect_eq "K1 a kept pass reads none of it" "0" "$(fl_f "$kc" watch-kept log_read)"
done
KT_SH="$SANDBOX/kept.sh"
cat > "$KT_SH" <<'KT'
. "$1/tools/speed.sh" || exit 1
SPEED_DIR="$2"; sp_cmd watch-kept "$2"; c="$2/$SP_COPY"; in="$(sp_input "$c" kept)"; l="$(sp_log "$c")"
asks() { /usr/bin/grep -c '|ev=ask|.*key=pr-closed:' "$l"; }
pass() {  # <label> -> one pass counted from the look as it stands
  local n r p
  n="$(asks)"; p="$(cmp -s "$c/look" "$c/look.kept" && echo no || echo yes)"
  r="$(sp_traced "$c" "kept-$1" "$in" "${SP_CMD[@]}" | sed -n 's/^starts=.* log_read=\([0-9]*\) .*/\1/p')"
  case "$r" in 0) r=0 ;; [1-9]*) r=some ;; *) r=none ;; esac
  printf '%s planted=%s read=%s asks+%s tick=%s\n' "$1" "$p" "$r" "$(( $(asks) - n ))" \
    "$(awk '$1 == "tick" { n++ } END { print n + 0 }' "$c/out/count-kept-$1.bytes")"
}
sp_look "$c"; cp "$c/look" "$c/look.kept"
echo "facts=$(/usr/bin/grep -c '^merge=merge-facts/v1|' "$c/look.kept")"
pass kept
for v in gone short other; do
  case "$v" in
    gone) /usr/bin/grep -v '^merge=' "$c/look.kept" ;;
    short) sed 's/^\(merge=.*\)|[^|]*$/\1/' "$c/look.kept" ;;
    other) sed 's|^merge=merge-facts/v1|merge=merge-facts/v0|' "$c/look.kept" ;;
  esac > "$c/look"
  pass "$v"
done
cp "$c/look.kept" "$c/look"
printf '#!/bin/sh\nprintf "CLOSED -\\n"\n' > "$c/bin/gh"
pass closed; pass after
printf '#!/bin/sh\nprintf "OPEN -\\n"\n' > "$c/bin/gh"; sp_restore "$c"; rm -f "$c/look.kept"
KT
KT_R="$("${NEWEST_BASH:-false}" "$KT_SH" "$BIONIC_SCRIPTS_DIR" "$FS" 2>&1)"
kt_l() { printf '%s\n' "$KT_R" | /usr/bin/grep -E "^$1( |\$)"; }  # <label> -> its line
expect_eq "K3 meta: the look keeps one line of merge facts, and a pass from it reads no log" "facts=1|kept planted=no read=0 asks+0 tick=0" \
  "$(kt_l facts=1)|$(kt_l kept)"
KT_X=" planted=yes read=some asks+0 tick=0"
expect_eq "K3 merge facts gone, short or of another version: the pass reads the log as a cold one, writing nothing" \
  "gone$KT_X|short$KT_X|other$KT_X" "$(kt_l gone)|$(kt_l short)|$(kt_l other)"
expect_eq "K2 a request closed on the host, seen on a kept pass, opens its ask; the pass after runs the tick" \
  "closed planted=no read=some asks+1 tick=0|after planted=no read=some asks+0 tick=1" "$(kt_l closed)|$(kt_l after)"

echo "time-target.test.sh: ${SECONDS}s from its start, the copies' builds and every count included"

finish
