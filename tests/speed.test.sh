#!/bin/bash
# tests/speed.test.sh — the speed tool times and counts what the host runs: each hook under the shell its first line names,
# and every byte a command loads, the kept state with the log's reads. The copy takes about half a minute to build.
# Usage: bash tests/speed.test.sh

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
SPT="$BIONIC_SCRIPTS_DIR/tools/speed.sh"; SPD="$(mktemp -d)"
trap 'rm -rf "$SPD"' EXIT

section "SHELL — each hook is timed under its first line's shell, and a command's loaded bytes include the kept state"
# fails-when: sp_cmd starts every hook under the tool's own shell, not the one its first line names, or the tool's time line
# leaves the shell out (B-SHELL); the kept state's load is no `bytes` line, so loaded= does not pass log_read= by its size
# (B-SHELL-1). The kept state's size is read after one plain run of the command, which writes it where the host would.
SPB="$SPD/shell"; SPEED_DIR="$SPB" bash "$SPT" build 100 1500 > "$SPD/build-shell.log" 2>&1 || no "B-SHELL meta: the 1,500-line copy is built" "$(tail -2 "$SPD/build-shell.log")"
bs_kv() { printf '%s\n' "$2" | sed -n "s/.* $1=\\([^ ]*\\).*/\\1/p" | head -1; }  # <key> <line> -> its value
bs_time() { SPEED_DIR="$SPB" SPEED_LOAD_WAIT=0 bash "$SPT" time "$1" 1 2>/dev/null | sed -n '/^label=/p' | head -1; }
bs_size() {  # <command> -> the bytes of the kept state after one plain run of the command
  ( . "$SPT"; c="$SPB/plain"; sp_cmd "$1" "$SPB"; in="$(sp_input "$c" "$1-size")"; sp_restore "$c" && sp_env "$c" "${SP_CMD[@]}" < "$in" >/dev/null 2>&1
    cat "$c"/proj/.git/bionic-seal/*.present 2>/dev/null | wc -c | tr -d ' '; sp_restore "$c" )
}
for k in wall stop recorder ruling guard engage opening permission session-start; do
  bs_f="$(. "$SPT"; sp_hook "$k" | sed 's/ .*//')"; bs_l="$(bs_time "$k")"
  expect_eq "B-SHELL $k: the time line names the shell its hook's first line names, $(head -1 "$BIONIC_HOOKS_DIR/$bs_f")" \
    "$(sed -n '1s/^#!//p' "$BIONIC_HOOKS_DIR/$bs_f" | sed 's/ .*//')" "$(bs_kv shell "$bs_l")"
done
for c in tick card check resume sitrep stop wall; do
  bs_l="$(bs_time "$c")"; bs_c="$(SPEED_DIR="$SPB" bash "$SPT" count "$c" 2>/dev/null | sed -n '/^starts=/p')"; bs_n="$(bs_size "$c")"
  bs_g="$(bs_kv loaded "$bs_l")"; bs_r="$(bs_kv log_read "$bs_c")"
  expect_regex "B-SHELL-1 meta: $c's time line prints loaded= and wall=, its count line log_read=, and the kept state is on disk" \
    '^[1-9][0-9]* [1-9][0-9]* [0-9.]+ [1-9][0-9]*$' "${bs_g:-x} ${bs_r:-x} $(bs_kv wall "$bs_l") ${bs_n:-x}"
  expect_true "B-SHELL-1 $c: loaded= passes log_read= by at least the kept state's ${bs_n:-?} bytes (loaded ${bs_g:-?}, log_read ${bs_r:-?})" \
    awk -v g="${bs_g:-0}" -v r="${bs_r:-0}" -v n="${bs_n:-0}" 'BEGIN { exit !(n > 0 && g - r >= n) }'
done

section "DISPATCH — the dispatch wall is timed on a copy snapped before its launch, and counted from a run of it"
# fails-when: the launch's copy is not put back between runs, so the second launch finds the timing row's roster slot
# taken, or the wall is not started under its first line's shell (D1); `count dispatch` prints the build's kept count, not
# one traced from a run on the dispatch copy (D2). The wrapper prints the row's launch lines after each run sp_time makes.
. "$(dirname "$0")/lib/newest-bash.sh"
SDC="$SPB/dispatch"; sd_nm="$(jq -r '.tool_input.name // empty' "$SDC/dispatch.json" 2>/dev/null)"
expect_regex "D1 meta: the dispatch copy keeps its launch's payload, which names the timing row" '^T[0-9]+$' "$sd_nm"
sd_o="$(SPEED_DIR="$SPB" SPEED_LOAD_WAIT=0 "$(ht_newest_bash)" -c 'nm="$2"; . "$1" && eval "sd_$(declare -f sp_timeit)" || exit 1
  sp_timeit() { sd_sp_timeit "$@"; echo "launches=$(cat "$1"/proj/.bionic/tmp/roster-*.state | /usr/bin/grep -c "|status=intended|.*|name=$nm|")"; }
  sp_time dispatch 2' _ "$SPT" "$sd_nm" 2>&1)"
sd_l="$(printf '%s\n' "$sd_o" | sed -n '/^label=dispatch-/p')"
expect_eq "D1: time dispatch 2 makes two runs ($(printf '%s\n' "$sd_o" | tail -1))" 2 "$(printf '%s\n' "$sd_l" | awk 'NF { n++ } END { print n + 0 }')"
for i in 1 2; do
  expect_regex "D1 run $i: the wall ran under /bin/bash, ended rc=0, loaded bytes and is valid" \
    ' rc=0 .* shell=/bin/bash loaded=[1-9][0-9]* quiet=[a-z]+ void=no$' "$(printf '%s\n' "$sd_l" | sed -n "${i}p")"
done
expect_eq "D1: after each run the roster holds exactly one launch line for $sd_nm" "launches=1 launches=1" \
  "$(printf '%s\n' "$sd_o" | sed -n '/^launches=/p' | paste -sd' ' -)"
rm -f "$SDC/out/count-dispatch.bytes"
sd_c="$(SPEED_DIR="$SPB" bash "$SPT" count dispatch 2>/dev/null | sed -n '/^starts=/p')"
sd_k="$(awk '$1 == "bytes" { s += $3 } END { if (NR) print s }' "$SDC/out/count-dispatch.bytes" 2>/dev/null)"
expect_regex "D2: count dispatch prints a starts= line from a run that ended rc=0" '^starts=[1-9][0-9]* rc=0 ' "$sd_c"
expect_eq "D2: its loaded= is the sum of the bytes the run on the dispatch copy just wrote" "loaded=${sd_k:-none}" \
  "$(printf '%s\n' "$sd_c" | sed -n 's/.* \(loaded=[0-9]*\).*/\1/p')"

finish
