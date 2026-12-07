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

section "DISPATCH — the dispatch wall, timed and counted on its own copy"
# fails-when: the copy not put back between runs, or another shell (D1); the build's kept count printed (D2).
. "$(dirname "$0")/lib/newest-bash.sh"
sdo="$(SPEED_DIR="$SPB" SPEED_LOAD_WAIT=0 "$(ht_newest_bash)" -c '. "$1"; eval "s_$(declare -f sp_timeit)"
  n() { cat "$1"/proj/.bionic/tmp/roster-* | grep -c intended; }
  sp_timeit() { b=$(n "$1"); s_sp_timeit "$@"; echo "launches=$b>$(n "$1")"; }; sp_time dispatch 2' _ "$SPT" 2>&1 \
  | sed -n -e 's/^label=.* \(rc=[0-9]*\) .* shell=\/bin\/bash loaded=[1-9].* void=no$/\1/p' -e '/^launches=/p' | paste -sd' ' -)"
expect_eq "D1: two valid runs, rc=0 under /bin/bash, one launch each" "rc=0 launches=0>1 rc=0 launches=0>1" "$sdo"
sdc="$(SPEED_DIR="$SPB" bash "$SPT" count dispatch | sed -n 's/^starts=[1-9].* \(rc=[0-9]*\) .* \(loaded=.*\)/\1 \2/p')"
expect_eq "D2: the count is a run's, loaded= its bytes" "rc=0 loaded=$(awk '$1 == "bytes" { s += $3 } END { print s }' "$SPB/dispatch/out/count-dispatch.bytes")" "$sdc"

finish
