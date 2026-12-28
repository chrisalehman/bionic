#!/bin/bash
# tests/speed.test.sh — the speed tool times and counts what the host runs: each hook under the shell its first line names,
# and every byte a command loads, the hold's facts file with the log's reads. The copy takes about half a minute to build.
# Usage: bash tests/speed.test.sh

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/wait.sh"
SPT="$BIONIC_SCRIPTS_DIR/tools/speed.sh"; SPD="$(mktemp -d)"
trap 'rm -rf "$SPD"' EXIT

section "SHELL — each hook is timed under its first line's shell, and a command's loaded bytes are the log's reads and the hold's facts"
# fails-when: sp_cmd starts every hook under the tool's own shell, not the one its first line names, or the tool's time line
# leaves the shell out (B-SHELL); loaded= is not log_read= and the hold's facts file read, or log_read= counts that file (B-SHELL-1). A count
# is run under the tool's bash, not the hook's own, or either line leaves the shell out (B-COUNT); a timed run counts, so it writes
# the count's bytes file or prints loaded= (B-TIME); the detached check `ready` starts keeps the counter's environment, so it is
# counted and writes its trace into its log, and two counts of ready on one copy load different bytes (B-READY).
SPB="$SPD/shell"; SPEED_DIR="$SPB" bash "$SPT" build 100 1500 > "$SPD/build-shell.log" 2>&1 || no "B-SHELL meta: the 1,500-line copy is built" "$(tail -2 "$SPD/build-shell.log")"
bs_kv() { printf '%s\n' "$2" | sed -n "s/.* $1=\\([^ ]*\\).*/\\1/p" | head -1; }  # <key> <line> -> its value
# bs_has <text> <word> -> has | none
bs_has() { case "$1" in *"$2"*) echo has ;; *) echo none ;; esac; }
bs_time() { SPEED_DIR="$SPB" BIONIC_PROBE_BUSY_CORES=0 bash "$SPT" time "$1" 1 2>/dev/null | sed -n '/^label=/p' | head -1; }
bs_held() { awk '$1 == "bytes" && $2 == "reader_fold_load" { n += $3 } END { print n + 0 }' "$SPB/plain/out/count-$1.bytes" 2>/dev/null; }  # <command> -> the hold's facts bytes its count read
for k in wall stop recorder ruling guard engage opening permission session-start; do
  bs_f="$(. "$SPT"; sp_hook "$k" | sed 's/ .*//')"; bs_l="$(bs_time "$k")"
  expect_eq "B-SHELL $k: the time line names the shell its hook's first line names, $(head -1 "$BIONIC_HOOKS_DIR/$bs_f")" \
    "$(sed -n '1s/^#!//p' "$BIONIC_HOOKS_DIR/$bs_f" | sed 's/ .*//')" "$(bs_kv shell "$bs_l")"
done
BS_HELD=""
for c in tick card check resume sitrep stop wall; do
  bs_l="$(bs_time "$c")"; bs_c="$(SPEED_DIR="$SPB" bash "$SPT" count "$c" 2>/dev/null | sed -n '/^starts=/p')"; bs_n="$(bs_held "$c")"
  bs_g="$(bs_kv loaded "$bs_c")"; bs_r="$(bs_kv log_read "$bs_c")"
  expect_regex "B-SHELL-1 meta: $c's count line prints loaded= and log_read=, and its time line wall=" \
    '^[1-9][0-9]* [1-9][0-9]* [0-9.]+$' "${bs_g:-x} ${bs_r:-x} $(bs_kv wall "$bs_l")"
  expect_eq "B-SHELL-1 $c: loaded= is log_read= and the hold's facts read (loaded ${bs_g:-?}, log_read ${bs_r:-?}, facts ${bs_n:-?})" \
    "${bs_g:-x}" "$(( ${bs_r:-0} + ${bs_n:-0} ))"
  [ "${bs_n:-0}" -eq 0 ] || BS_HELD="$BS_HELD $c"
done
expect_nonempty "B-SHELL-1 meta: a count reads the hold's facts file, so log_read= is seen to leave it out" "$BS_HELD"

# bs_plant <hook> -> the hook's second line appends the bash version it runs under to the file BS_VF
BS_VF="$SPD/bs-version"; export BS_VF; : > "$BS_VF"
bs_plant() { awk 'NR == 1 { print; print "printf \"%s\\n\" \"$BASH_VERSION\" >> \"${BS_VF:-/dev/null}\""; next } 1' "$1" > "$SPD/hook.new" && cat "$SPD/hook.new" > "$1"; }
bs_h="$SPB/plain/proj/hooks/stop.sh"
bs_plant "$bs_h"; bs_tl="$(bs_time stop)"; bs_cl="$(SPEED_DIR="$SPB" bash "$SPT" count stop 2>/dev/null | sed -n '/^starts=/p')"; git -C "$SPB/plain/proj" checkout -q -- hooks/stop.sh
expect_eq "B-COUNT the stop hook is timed and counted under /bin/bash, and both lines say shell=/bin/bash" "3.2 3.2 /bin/bash /bin/bash" \
  "$(cut -c1-3 "$BS_VF" | paste -sd' ' -) $(bs_kv shell "$bs_tl") $(bs_kv shell "$bs_cl")"
expect_regex "B-COUNT meta: the planted hook ran once a line, and the count reached its programs" '^3\.2\.[0-9]+.* 3\.2\.[0-9]+.* starts=[1-9][0-9]*$' "$(paste -sd' ' "$BS_VF") ${bs_cl%% *}"
bs_tl="$(bs_time tick)"
expect_regex "B-TIME meta: the time line of tick has its wall" '^[0-9.]+$' "$(bs_kv wall "$bs_tl")"
expect_true "B-TIME meta: a count of tick writes its bytes file" test -s "$SPB/plain/out/count-tick.bytes"
expect_eq "B-TIME the time of tick writes no count and prints no loaded=" "empty none" \
  "$([ -s "$SPB/plain/out/tick-1.bytes" ] && echo bytes || echo empty) $(bs_has "$bs_tl" ' loaded=')"
bs_marks() { LC_ALL=C /usr/bin/grep -c "$(printf '\037') ;; " "$1" 2>/dev/null; }  # <file> -> its trace records
expect_eq "B-READY meta: the reader of a log's trace records finds one in a planted line and none in a plain one" "1 0" \
  "$(printf 'a\n\037 ;; b\n' > "$SPD/marks"; bs_marks "$SPD/marks") $(printf 'a\nb\n' > "$SPD/marks"; bs_marks "$SPD/marks")"
# bs_still <file> -> 0 when the file's size is what the last call saw
bs_still() { local n; n="$(wc -c < "$1" 2>/dev/null | tr -d ' ')"; [ "$n" = "${BS_PREV:-}" ] || { BS_PREV="$n"; return 1; }; }
# bs_ready -> ready counted once on its copy, its check let to settle, and the copy put back once the check ends; prints `<loaded>
# <trace records in the check's log> <bytes lines the count's file gained after the count>`
bs_ready() {
  ( . "$SPT"; sp_cmd ready "$SPB"; c="$SPB/ready"; in="$(sp_input "$c" ready-own)"; BS_PREV=""; sp_restore "$c" || exit 9
    o="$(sp_traced "$c" ready "$in" "${SP_CMD[@]}" | sed -n '/^starts=/p')"; l="$(sed -n 's/.*its words go to //p' "$c/out/count-ready.out")"
    a="$(wc -l < "$c/out/count-ready.bytes" | tr -d ' ')"
    wait_ticks 60 3 bs_still "$l"
    printf '%s %s %s' "$(bs_kv loaded "$o")" "$(bs_marks "$l")" "$(( $(wc -l < "$c/out/count-ready.bytes" | tr -d ' ') - a ))"
    sp_restore "$c" )
}
bs_r1="$(bs_ready)"; bs_r2="$(bs_ready)"
expect_regex "B-READY meta: a count of ready loads bytes, and the check's log was read" '^[1-9][0-9]* [0-9]+ [0-9]+ [1-9][0-9]* [0-9]+ [0-9]+$' "$bs_r1 $bs_r2"
expect_eq "B-READY the detached check is not counted: no trace in its log, no bytes line after the count, and two counts load the same" "0 0 same" \
  "$(printf '%s\n' "$bs_r1" | cut -d' ' -f2) $(printf '%s\n' "$bs_r1" | cut -d' ' -f3) $([ "${bs_r1%% *}" = "${bs_r2%% *}" ] && echo same || echo "differ ${bs_r1%% *} ${bs_r2%% *}")"

section "SETTLE — the snapshot is put back once nothing the copy started still runs"
# fails-when: sp_restore puts the snapshot back while a process the copy started, as ready's detached check, still runs, so the
# next run finds its launch row gone and is void (B-SETTLE); it waits with nothing running (B-SETTLE meta); or past SPEED_SETTLE
# it ends what still runs, or puts the snapshot back, or fails without naming it (B-SETTLE-2).
# bs_settle <seconds a stand-in runs the copy's code> [<SPEED_SETTLE>] -> `<stand-in alive after the restore> <the sleeps the
# restore asked for> <its exit> <stderr lines naming the stand-in>`; a stand-in still alive is ended by its own pid
bs_runs() { pgrep -f "$1/proj/" > /dev/null; }  # <copy> -> 0 while a process runs the copy's code
bs_settle() {
  ( . "$SPT"; c="$SPB/plain"; p=""
    [ "$1" = 0 ] || { bash -c 'sleep "$1"; :' "$c/proj/payload/scripts/stand-in" "$1" & p=$!; wait_ticks 40 0.05 bs_runs "$c"; }
    naps=0; sleep() { naps=$((naps + 1)); command sleep "$1"; }   # clock-wait: the pause is the restore's own, counted
    SPEED_SETTLE="${2:-300}" sp_restore "$c" 2> "$SPD/settle.err"; r=$?
    printf '%s %s %s %s' "$([ -n "$p" ] && kill -0 "$p" 2>/dev/null && echo alive || echo ended)" "$naps" "$r" \
      "$(grep -c 'still running: .*stand-in' "$SPD/settle.err")"
    [ -z "$p" ] || ! kill -0 "$p" 2>/dev/null || { kill "$p"; wait "$p"; } 2>/dev/null )
}
BS_S0="$(bs_settle 0)"; BS_S3="$(bs_settle 3)"; BS_SF="$(bs_settle 8 1)"
expect_eq "B-SETTLE meta: with nothing of the copy's running the restore puts the snapshot back at once (exit 0, no sleep)" \
  "ended 0 0 0" "$BS_S0"
expect_eq "B-SETTLE a stand-in of the copy's code running three seconds has ended when the restore, which slept for it, returns" \
  "ended yes 0" "$(set -- $BS_S3; echo "$1 $([ "$2" -ge 1 ] && echo yes) $3")"
expect_eq "B-SETTLE-2 one still running past SPEED_SETTLE fails the restore, named on stderr, and is left running" "alive 1 1" \
  "$(set -- $BS_SF; echo "$1 $3 $4")"

section "SCRUB — a suite inherits none of the counter's environment, and the scrub prints nothing"
# fails-when: lib/suite.sh's scrub leaves a name of the counter's environment standing (S-SCRUB), or prints the shell's refusal to
# unset the read-only SHELLOPTS (S-SCRUB-1).
sx_env() { env BIONIC_COUNT=x BASH_XTRACEFD=2 BASH_ENV=/dev/null BIONIC_WATCH_PR=x SHELLOPTS=braceexpand:hashall:interactive-comments \
  bash -c "$1" _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/suite.sh" "$SPD" 2> "$SPD/scrub.err" | grep -cE '^(BIONIC_COUNT|BASH_XTRACEFD|BASH_ENV|BIONIC_WATCH_PR|SHELLOPTS)='; }
expect_eq "S-SCRUB meta: the five names stand in a shell that scrubs nothing" "5" "$(sx_env 'exec /usr/bin/env')"
expect_eq "S-SCRUB a suite's shell holds none of the five names after the scrub" "0" "$(sx_env '. "$1"; _bionic_suite_env "" "$2"; exec /usr/bin/env')"
expect_eq "S-SCRUB-1 the scrub printed nothing" "" "$(cat "$SPD/scrub.err")"

section "DISPATCH — the dispatch wall, timed and counted on its own copy"
# fails-when: the copy not put back between runs, or another shell (D1); the build's kept count printed (D2).
. "$(dirname "$0")/lib/newest-bash.sh"
sdo="$(SPEED_DIR="$SPB" BIONIC_PROBE_BUSY_CORES=0 "$(ht_newest_bash)" -c '. "$1"; eval "s_$(declare -f sp_timeit)"
  n() { cat "$1"/proj/.bionic/tmp/roster-* | grep -c intended; }
  sp_timeit() { b=$(n "$1"); s_sp_timeit "$@"; echo "launches=$b>$(n "$1")"; }; sp_time dispatch 2' _ "$SPT" 2>&1 \
  | sed -n -e 's/^label=.* \(rc=[0-9]*\) .* shell=\/bin\/bash own=[0-9.]* void=no$/\1/p' -e '/^launches=/p' | paste -sd' ' -)"
expect_eq "D1: two valid runs, rc=0 under /bin/bash, one launch each" "rc=0 launches=0>1 rc=0 launches=0>1" "$sdo"
sdc="$(SPEED_DIR="$SPB" bash "$SPT" count dispatch | sed -n 's/^starts=[1-9].* \(rc=[0-9]*\) .* \(loaded=.*\)/\1 \2/p')"
expect_eq "D2: the count is a run's, loaded= its bytes, and it names its shell" "rc=0 loaded=$(awk '$1 == "bytes" { s += $3 } END { print s }' "$SPB/dispatch/out/count-dispatch.bytes") shell=/bin/bash" "$sdc"

section "BUSY — a run the machine was busy in is void and taken again, and too few quiet ones are no measurement"
# fails-when: the processor is read before the run alone, or a busy run is timed anyway (Y1); a void run's line or print is left
# among the quiet ones' (Y1, Y2); the tries have no end, or too few quiet runs still give a median, or an exit that reads as red or
# green, or name no program (Y3); a command that is not the tool's own is not read (Y4); the work a run leaves on its copy counts
# against it, as `ready`'s detached check would (Y5).
mkdir "$SPD/bin"; export BS_ON="$SPD/on"
printf '#!/bin/sh\necho Darwin\n' > "$SPD/bin/uname"; printf '#!/bin/sh\necho " 210.0 /usr/bin/a busy one"\n' > "$SPD/bin/ps"
# The planted machine is busy in one reading, the one that ends after the run has made the file $BS_ON.
printf '#!/bin/sh\nsleep 0.3\nprintf " cpu\\n us sy id\\n  0  0100\\n"\nif rm "$BS_ON" 2>/dev/null || [ -e "$BS_ON.left" ]; then echo " 90 10  0"; else echo "  0  0100"; fi\n' > "$SPD/bin/iostat"
chmod +x "$SPD"/bin/*
by_tool() { ( unset BIONIC_PROBE_BUSY_CORES; SPEED_DIR="$SPB" BIONIC_PROBE_CORES=8 PATH="$SPD/bin:$PATH" bash "$SPT" "$@" 2> "$SPD/busy.err"; echo "rc=$?" ); }
by_hook="$SPB/plain/proj/hooks/opening-line.sh"
by_plant() {  # <the tries the machine is busy in>
  awk -v l="n=\$((\$(cat '$SPD/tries' 2>/dev/null || echo 0) + 1)); echo \$n > '$SPD/tries'; echo try \$n >&2; case ' $1 ' in *' '\$n' '*) : > '$BS_ON' ;; esac" \
    'NR == 1 { print; print l; next } 1' "$by_hook" > "$SPD/hook.new" && cat "$SPD/hook.new" > "$by_hook"
}
by_words='[5-8]\.[0-9] cores are in use where [0-9.]+ are left beside it; the most: a busy one 2\.1'
by_plant "1 2"; Y1="$(by_tool time opening 2)"; git -C "$SPB/plain/proj" checkout -q -- hooks/opening-line.sh
expect_eq "Y1 busy in the first two tries, two quiet runs come of four, each line a quiet one's, and the exit is 0 (labels|void of each|median|exit)" \
  "opening-1 opening-2|no no|runs=2 void=2|rc=0" "$(printf '%s\n' "$Y1" | sed -n 's/^label=\([^ ]*\) .*/\1/p' | paste -sd' ' -)|$(printf '%s\n' "$Y1" | sed -n 's/^label=.* void=//p' | paste -sd' ' -)|$(
  printf '%s\n' "$Y1" | sed -n 's/^median .*\(runs=.*\) walls=.*/\1/p')|$(printf '%s\n' "$Y1" | tail -n 1)"
expect_eq "Y2 …the prints kept are the quiet runs', and each void one said why" "try 3 try 4|2" \
  "$(grep -h '^try ' "$SPB"/plain/out/opening-[12].err | paste -sd' ' -)|$(grep -cE "void: $by_words\$" "$SPD/busy.err")"
rm "$SPD/tries"; by_plant "1 2 3 4"; Y3="$(by_tool time opening 2)"; git -C "$SPB/plain/proj" checkout -q -- hooks/opening-line.sh
expect_regex "Y3 busy in every try, the tool stops at the fourth, gives no line and no median, names the program and exits 75" \
  "^not measured: opening: 0 quiet runs of the 2 asked, in 4 tries; $by_words rc=75\$" "$(printf '%s\n' "$Y3" | paste -sd' ' -)"
by_cmd='n=$(cat "$1" 2>/dev/null); echo $((n + 1)) > "$1"; [ "$((n + 1))" -gt "$2" ] || : > "$BS_ON"; echo "try $((n + 1))"; exit 3'
expect_regex "Y4 any command is read so: busy once, its second run's print and exit; busy twice, not measured" \
  "^try 2 rc=3 not measured: sh: no quiet run in 2 tries; $by_words rc=75\$" \
  "$({ by_tool watch sh -c "$by_cmd" _ "$SPD/w1" 1; by_tool watch sh -c "$by_cmd" _ "$SPD/w2" 9; } | paste -sd' ' -)"
by_left='. "$1"; sp_watched "$2" bash -c '"'"': > "$2.left"; bash -c "sleep 1; rm \"\$1\"" "$1/proj/stand-in" "$2.left" > /dev/null 2>&1 & exit 4'"'"' _ "$2" "$BS_ON"; echo "$?:$GATE_BUSY:$([ -e "$BS_ON.left" ] && echo runs || echo ended)"'
expect_eq "Y5 work a run leaves on its copy, busy until it ends, is waited for and not held against the run" "4::ended" \
  "$(unset BIONIC_PROBE_BUSY_CORES; BIONIC_PROBE_CORES=8 PATH="$SPD/bin:$PATH" "$(ht_newest_bash)" -c "$by_left" _ "$SPT" "$SPB/plain")"

finish
