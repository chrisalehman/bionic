#!/bin/bash
# tests/speed.test.sh — the speed tool times and counts what the host runs: each hook under the shell its first line names,
# and every byte a command loads, the hold's facts file with the log's reads. The copy takes about half a minute to build.
# Usage: bash tests/speed.test.sh
# timed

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
bs_time() { SPEED_DIR="$SPB" SPEED_LOAD_WAIT=0 bash "$SPT" time "$1" 1 2>/dev/null | sed -n '/^label=/p' | head -1; }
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
# bs_settle <seconds a stand-in runs the copy's code> [<SPEED_SETTLE>] -> `<stand-in alive after the restore> <whole seconds the
# restore took> <its exit> <stderr lines naming the stand-in>`; a stand-in still alive is ended by its own pid
bs_runs() { pgrep -f "$1/proj/" > /dev/null; }  # <copy> -> 0 while a process runs the copy's code
bs_settle() {
  ( . "$SPT"; c="$SPB/plain"; p=""
    [ "$1" = 0 ] || { bash -c 'sleep "$1"; :' "$c/proj/payload/scripts/stand-in" "$1" & p=$!; wait_ticks 40 0.05 bs_runs "$c"; }
    t0=$SECONDS; SPEED_SETTLE="${2:-300}" sp_restore "$c" 2> "$SPD/settle.err"; r=$?; t1=$SECONDS
    printf '%s %s %s %s' "$([ -n "$p" ] && kill -0 "$p" 2>/dev/null && echo alive || echo ended)" "$((t1 - t0))" "$r" \
      "$(grep -c 'still running: .*stand-in' "$SPD/settle.err")"
    [ -z "$p" ] || ! kill -0 "$p" 2>/dev/null || { kill "$p"; wait "$p"; } 2>/dev/null )
}
BS_S0="$(bs_settle 0)"; BS_S3="$(bs_settle 3)"; BS_SF="$(bs_settle 8 1)"
expect_eq "B-SETTLE meta: with nothing of the copy's running the restore puts the snapshot back at once (exit 0, under two seconds)" \
  "ended yes 0" "$(set -- $BS_S0; echo "$1 $([ "$2" -lt 2 ] && echo yes || echo "no: $2 s") $3")"
expect_eq "B-SETTLE a stand-in of the copy's code running three seconds has ended when the restore returns, two seconds or more on" \
  "ended yes 0" "$(set -- $BS_S3; echo "$1 $([ "$2" -ge 2 ] && echo yes || echo "no: $2 s") $3")"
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
sdo="$(SPEED_DIR="$SPB" SPEED_LOAD_WAIT=0 "$(ht_newest_bash)" -c '. "$1"; eval "s_$(declare -f sp_timeit)"
  n() { cat "$1"/proj/.bionic/tmp/roster-* | grep -c intended; }
  sp_timeit() { b=$(n "$1"); s_sp_timeit "$@"; echo "launches=$b>$(n "$1")"; }; sp_time dispatch 2' _ "$SPT" 2>&1 \
  | sed -n -e 's/^label=.* \(rc=[0-9]*\) .* shell=\/bin\/bash quiet=[a-z]* void=no$/\1/p' -e '/^launches=/p' | paste -sd' ' -)"
expect_eq "D1: two valid runs, rc=0 under /bin/bash, one launch each" "rc=0 launches=0>1 rc=0 launches=0>1" "$sdo"
sdc="$(SPEED_DIR="$SPB" bash "$SPT" count dispatch | sed -n 's/^starts=[1-9].* \(rc=[0-9]*\) .* \(loaded=.*\)/\1 \2/p')"
expect_eq "D2: the count is a run's, loaded= its bytes, and it names its shell" "rc=0 loaded=$(awk '$1 == "bytes" { s += $3 } END { print s }' "$SPB/dispatch/out/count-dispatch.bytes") shell=/bin/bash" "$sdc"

finish
