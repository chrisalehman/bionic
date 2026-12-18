#!/bin/bash
# tests/time-target-2.test.sh — each timed command within its target, and each hook within its bar on a long log. Every row
# reads a clock a loaded machine can pass, so the file runs alone (tests/run.sh --timed); its counts are the first suite's.
#   §TIME     each key's least wall over the 11,701-line copy within its target, both parts of tt_part
#   §LONG-RUN on the speed tool's 20,000-line copy each hook runs under /bin/bash inside its bar
# FIXTURE FIDELITY: as tests/time-target.test.sh's.
# ANTI-VACUITY: the copy's length and a key count are read; the judge's planted reds are the first suite's.
# timed

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/time-target.prelude.sh"

FL="$(fl_copy 11700)"

section "TIME — each timed command over the 11,701-line log within its bound"
# fails-when: a key's least wall passes its target (T-<key>, t1); a key goes untimed (T meta, its count).
tt_time_part 1
tt_time_part 2

section "LONG-RUN — on the speed tool's 20,000-line copy each hook runs under /bin/bash inside its bar"
# fails-when: the wall reads the log whole, or the fold keeps every stop line.
LR="$SANDBOX/long"; LR_T="$BIONIC_SCRIPTS_DIR/tools/speed.sh"
SPEED_DIR="$LR" bash "$LR_T" build 100 20000 > "$SANDBOX/long.log" 2>&1 || no "LONG meta: the copy is built" "$(tail -2 "$SANDBOX/long.log")"
lr_kv() { printf '%s\n' "$2" | sed -n "s/.* $1=\\([^ ]*\\).*/\\1/p" | xargs; }
lr_run() {
  LR_O="$(SPEED_DIR="$LR" SPEED_LOAD_WAIT=0 bash "$LR_T" time "$1" 3 2>/dev/null)"; local m; m="$(lr_kv median "$LR_O")"
  expect_eq "LONG $1: three runs, each under /bin/bash" "/bin/bash /bin/bash /bin/bash" "$(lr_kv shell "$LR_O")"
  expect_regex "LONG $1: the median is read" '^[0-9]+\.[0-9]+$' "$m"
  expect_true "LONG $1: the median ${m:-?} s is under $2 s" awk -v m="${m:-99}" -v b="$2" 'BEGIN { exit !(m < b) }'
}
lr_run wall 11
expect_eq "LONG-RUN the probe commit is judged and refused each run" "2 2 2" "$(lr_kv rc "$LR_O")"
LR_E="$(cat "$LR"/plain/out/wall-[123].err)"
expect_eq "LONG-RUN …the refusal names the missing fact each time" 3 "$(printf '%s\n' "$LR_E" | /usr/bin/grep -c 'a fact this step owes is missing')"
expect_absent "LONG-RUN …and not the time" "ran out of time" "$LR_E"
lr_run stop 7
expect_eq "L-STOP the turn end exits 0 each run" "0 0 0" "$(lr_kv rc "$LR_O")"
expect_regex "L-STOP the log's sum is read before each run" '^[0-9]+:[0-9]+ [0-9]+:[0-9]+ [0-9]+:[0-9]+$' "$(lr_kv log-before "$LR_O")"
expect_eq "L-STOP …and no line is added" "$(lr_kv log-before "$LR_O")" "$(lr_kv log-after "$LR_O")"
lr_run dispatch 22
expect_eq "L-DISPATCH the wall admits each launch, printing nothing" "0 0 0|0 0 0" "$(lr_kv rc "$LR_O")|$(lr_kv out-bytes "$LR_O")"
expect_eq "L-DISPATCH …and each launch wrote to the log" 3 "$(printf '%s\n' "$LR_O" | awk '/^label=/ { for (i = 1; i <= NF; i++) { sub(/^log-before=/, "B", $i); sub(/^log-after=/, "A", $i) } for (i = 1; i <= NF; i++) { if ($i ~ /^B/) b = substr($i, 2); if ($i ~ /^A/) a = substr($i, 2) } n += (a != b) } END { print n + 0 }')"

finish
