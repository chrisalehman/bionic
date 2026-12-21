#!/bin/bash
# tests/time-target-2.test.sh — each timed command within its target, and each hook within its bar on a long log. Every row
# reads a clock a loaded machine can pass, so the file runs alone (tests/run.sh --timed); its counts are the first suite's.
#   §TIME     each key's least wall over the 11,701-line copy within its target, both parts of tt_part
#   §LONG-RUN on the speed tool's 20,000-line copy of a 96-row run each hook runs under /bin/bash inside its bar, the turn end
#             too with a channel whose send hangs, an ask of the person's unsent and agents on the roster
# FIXTURE FIDELITY: as tests/time-target.test.sh's.
# ANTI-VACUITY: the copy's length and a key count are read; the judge's planted reds are the first suite's.
# timed

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/time-target.prelude.sh"
. "$(dirname "$0")/lib/roster-row.sh"

FL="$(fl_copy 11700)"

section "TIME — each timed command over the 11,701-line log within its bound"
# fails-when: a key's least wall passes its target (T-<key>, t1); a key goes untimed (T meta, its count).
tt_time_part 1
tt_time_part 2

section "LONG-RUN — on the speed tool's 20,000-line copy each hook runs under /bin/bash inside its bar"
# fails-when: the wall reads the log whole, or the fold keeps every stop line.
LR="$SANDBOX/long"; LR_T="$BIONIC_SCRIPTS_DIR/tools/speed.sh"
SPEED_DIR="$LR" bash "$LR_T" build 96 20000 > "$SANDBOX/long.log" 2>&1 || no "LONG meta: the copy is built" "$(tail -2 "$SANDBOX/long.log")"
lr_kv() { printf '%s\n' "$2" | sed -n "s/.* $1=\\([^ ]*\\).*/\\1/p" | xargs; }
lr_run() {  # <command> <bar> [<label>]
  local m t="${3:-$1}"
  LR_O="$(SPEED_DIR="$LR" SPEED_LOAD_WAIT=0 bash "$LR_T" time "$1" 3 2>/dev/null)"; m="$(lr_kv median "$LR_O")"
  expect_eq "LONG $t: three runs, each under /bin/bash" "/bin/bash /bin/bash /bin/bash" "$(lr_kv shell "$LR_O")"
  expect_regex "LONG $t: the median is read" '^[0-9]+\.[0-9]+$' "$m"
  expect_true "LONG $t: the median ${m:-?} s is under $2 s" awk -v m="${m:-99}" -v b="$2" 'BEGIN { exit !(m < b) }'
}
# lr_hang <copy> -> the copy, and the snapshot each timed run starts from, gain a declared channel whose send records its
# call and hangs the 5 s notify.sh allows it, one ask of the person's not yet sent, and four agents on the roster.
LR_CALLS="$SANDBOX/hang.calls"
lr_env() { local c="$1"; shift; ( cd "$c/proj" && env -u CLAUDE_PROJECT_DIR PATH="$c/bin:$PATH" HOME="$c/home" TMPDIR="$c/tmpdir/" \
  CLAUDE_CONFIG_DIR="$c/config" CLAUDE_CODE_SESSION_ID="$LR_SID" "$@" ); }
lr_hang() {
  local c="$1" i
  LR_SID="$(ls "$c/proj/.bionic/tmp" | sed -n 's/^engaged-\(.*\)\.state$/\1/p')"
  mkdir -p "$c/config/bionic" "$c/bin"
  printf 'topic-from=cron.env:BIONIC_NTFY_TOPIC\ntitle-prefix=bionic-fixture\n' > "$c/config/bionic/notify"
  printf 'export BIONIC_NTFY_TOPIC=fixture-hang\n' > "$c/config/cron.env"
  printf '#!/bin/bash\nprintf "call\\n" >> "%s"\n/bin/sleep 5\nexit 28\n' "$LR_CALLS" > "$c/bin/curl"; chmod +x "$c/bin/curl"; : > "$LR_CALLS"
  lr_env "$c" bash -c '. payload/scripts/lib/owed.sh && owed_open --answers approved approve:hang "approval: hang" "Approve the hang?"' >/dev/null 2>&1
  { cat "$c/proj/.bionic/tmp/roster-$LR_SID.state" 2>/dev/null || roster_header
    for i in 1 2 3 4; do
      roster_row_fixture status=identified session="$LR_SID" name="w-hang-$i" agent_id="a-hang-$i" \
        deliverable=".bionic/docs/record/never-$i.md" launched_at=2026-12-01T00:00:00Z tool_use_id="toolu_hang$i"
    done; } > "$SANDBOX/roster.new" && cp "$SANDBOX/roster.new" "$c/proj/.bionic/tmp/roster-$LR_SID.state"
  rm -rf "$c/snap/tmp" "$c/snap/seal" && cp -R "$c/proj/.bionic/tmp" "$c/snap/tmp" && cp -R "$c/proj/.git/bionic-seal" "$c/snap/seal"
}
lr_unsent() { lr_env "$1" bash -c '. payload/scripts/lib/owed.sh && owed_unsent' 2>/dev/null; }
lr_run wall 11
expect_eq "LONG-RUN the probe commit is judged and refused each run" "2 2 2" "$(lr_kv rc "$LR_O")"
LR_E="$(cat "$LR"/plain/out/wall-[123].err)"
expect_eq "LONG-RUN …the refusal names the missing fact each time" 3 "$(printf '%s\n' "$LR_E" | /usr/bin/grep -c 'a fact this step owes is missing')"
expect_absent "LONG-RUN …and not the time" "ran out of time" "$LR_E"
lr_run stop 7
expect_eq "L-STOP the turn end exits 0 each run" "0 0 0" "$(lr_kv rc "$LR_O")"
expect_regex "L-STOP the log's sum is read before each run" '^[0-9]+:[0-9]+ [0-9]+:[0-9]+ [0-9]+:[0-9]+$' "$(lr_kv log-before "$LR_O")"
expect_eq "L-STOP …and no line is added" "$(lr_kv log-before "$LR_O")" "$(lr_kv log-after "$LR_O")"
# fails-when: the turn end sends the person's asks again, so a send that hangs spends its 5 s inside the turn end's bar.
lr_hang "$LR/plain"
expect_eq "L-HANG meta: the copy holds the person's ask unsent, the one the turn end once sent" "approve:hang" "$(lr_unsent "$LR/plain")"
expect_eq "L-HANG meta: …and four agents on its roster" 4 "$(/usr/bin/grep -c '|name=w-hang-' "$LR/plain/proj/.bionic/tmp/roster-$LR_SID.state")"
lr_run stop 7 stop-hang
expect_eq "L-HANG the turn end with a hanging channel exits 0 each run" "0 0 0" "$(lr_kv rc "$LR_O")"
expect_eq "L-HANG …and never calls the channel" 0 "$(/usr/bin/grep -c . "$LR_CALLS")"
LR_T0=$SECONDS; lr_env "$LR/plain" bash -c '. payload/scripts/lib/owed.sh && owed_send' >/dev/null 2>&1
expect_eq "L-HANG beside it, the one sender on the same copy calls the channel once" 1 "$(/usr/bin/grep -c . "$LR_CALLS")"
expect_true "L-HANG …which hangs at least 4 s ($((SECONDS - LR_T0)) s)" test "$((SECONDS - LR_T0))" -ge 4
lr_run dispatch 22
expect_eq "L-DISPATCH the wall admits each launch, printing nothing" "0 0 0|0 0 0" "$(lr_kv rc "$LR_O")|$(lr_kv out-bytes "$LR_O")"
expect_eq "L-DISPATCH …and each launch wrote to the log" 3 "$(printf '%s\n' "$LR_O" | awk '/^label=/ { for (i = 1; i <= NF; i++) { sub(/^log-before=/, "B", $i); sub(/^log-after=/, "A", $i) } for (i = 1; i <= NF; i++) { if ($i ~ /^B/) b = substr($i, 2); if ($i ~ /^A/) a = substr($i, 2) } n += (a != b) } END { print n + 0 }')"

finish
