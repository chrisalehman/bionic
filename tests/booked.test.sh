#!/bin/bash
# tests/booked.test.sh — THE DETACHED SHIM.
#
# WHAT IT COVERS. `payload/scripts/booked.sh --detach` forks its whole tail (ask → run → end →
# stamp) into a session of its own, so a run outlives the call that started it. The caller prints
# one line, `booked: started pid=<pid> log=<path> run=<id>`, and exits 0. These rows kill the
# CALLER's whole process group with SIGKILL, which runs no trap, and then read what the run left
# behind: a log whose last line is `rc=<n>`, the `.pid` written at start, the stamp in the tree's
# own git dir, the gate's request ended by the run itself, and the run record on the roster.
#
#   §DETACH  AC-3.1, AC-3.6, AC-3.8 — the run survives its caller's group and ends `rc=<n>`; its
#            place is held by the detached pid until the end; the stamp, the end and the roster
#            record are written with nobody waiting; the progress file is exported; the caller's project
#            and plugin roots and its hold (BIONIC_HELD) are not handed to the run.
#   §DETACH-START  lib/detach.sh `detach_start`, driven alone: its pid leads a group of its own, the log
#            takes the output, the same three names are scrubbed.
#   §LOG2    AC-3.4 — a second attempt writes `…-2.log` and never truncates the first.
#   §WAIT-CALLER  (T12; A-orch-7) the caller waits on its run: the log's lines on stdout, the progress
#            line on stderr, the run's own code; a re-run of a live run attaches; LOST exits 70.
#   §DETACH-CEILING  (T12; D10; AC-9.4) a detached run the gate has not admitted within the bound ends
#            75 with the one line, in its log, `<log>.rc` and its roster row; the command never ran.
#   §RUNLINE  the run close writes the run's line to the bound plan's landing record, and the floor's one
#            reader reads it.
#   §SIGNALS  a launcher started with HUP, INT and QUIT ignored hands what it launches all three at their
#            defaults.
#   §CLASS  a browser or compile run is asked as work with its class on the request; a bad class asks nothing.
#   §EXPECT-RED  a run declared meant to fail exits 0 when its suite fails and 1 when it passes, while the
#            stamp, the run log and the proof reader keep the suite's own code.
#
# The gate (gate.test.sh, slots.test.sh) owns the foreground shim; nothing here re-proves it.
#
# FIXTURE FIDELITY ("Fixture fidelity", .claude/rules/test-harness.md). The caller is a real
# process group leader killed by a real SIGKILL to the whole group, the shape a harness gives a
# Bash call and takes away at a /clear; the detached side is the real shim under the real perl;
# the tree is a real git worktree with the `.bionic` link spawn-worktree plants; the roster is
# world.sh's, written by the real roster_row. SYNTHESIZED: the commands run (a mark, a hold on a
# go-file, an `exit 3`), which stand for a suite and pin nothing a suite would change.
#
# ANTI-VACUITY ("Anti-vacuity"). DT.0 is the control the whole section stands on: the same kill
# over a command left in the caller's group takes the command with it, so a later rc line is a
# run that escaped, not a kill that missed. Every empty readback (DT.0, DT.9, DT.23) sits beside
# a positive on the same file (DT.0a, DT.9b, DT.18).
#
# HERMETIC. Every run happens in the model world (tests/lib/world.sh): its own gate store, its own
# fixture repository with row trees T1 and T2 and a roster naming wx-T1 and wx-T2 under WORLD_SID.
#
# Usage: bash tests/booked.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="$BIONIC_SCRIPTS_DIR"
BOOKED="$REPO/payload/scripts/booked.sh"

. "$(dirname "$0")/lib/world.sh"
world_machine 8 8192 10 0.5
unset BIONIC_GATE_ADMIT BIONIC_GATE_AGENT BIONIC_TEST_PROGRESS _BIONIC_TEST_PROGRESS_FILE
export BIONIC_GATE_POLL=0.1
export CLAUDE_CODE_SESSION_ID="$WORLD_SID"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1

D="$WORLD_ROOT/d"; mkdir -p "$D"

# bk_wait <seconds> <test...> — polls every 0.1 s until the test passes; rc 1 when time runs out.
bk_wait() {
  local n=$(( $1 * 10 )) i=0
  shift
  while ! "$@" 2>/dev/null; do
    i=$((i + 1)); [ "$i" -lt "$n" ] || return 1
    sleep 0.1
  done
  return 0
}
bk_has() { [ -s "$1" ]; }
bk_grep() { grep -q "$1" "$2"; }
bk_last_rc() { tail -n 1 "$1" 2>/dev/null | grep -q '^rc=[0-9][0-9]*$'; }
bk_dead() { ! kill -0 "$1"; }

# bk_caller <name> <dir> <booked args...> — THE CALLER, in a process group of its own (`set -m`),
# as a harness Bash call is: it runs the shim, then lingers, so the kill below lands on a live
# caller and not on one that already left. Sets BK_PG to the group's id; its output goes to
# $D/<name>.out.
BK_PG=""
bk_caller() {
  local name="$1" dir="$2"
  shift 2
  set -m
  ( cd "$dir" && bash "$BOOKED" "$@"; echo "caller-rc=$?"; sleep 60 ) > "$D/$name.out" 2>&1 &
  BK_PG=$!
  set +m
}
# bk_started <name> <field> — a field of the caller's `booked: started` line.
bk_started() { sed -n "s/^booked: started .*$2=\\([^ ]*\\).*/\\1/p" "$D/$1.out" | head -n 1; }
bk_kill_group() { kill -KILL -- "-$1" 2>/dev/null; bk_wait 5 bk_dead "$1"; }

WR="$(world_repo)"
T1="$WR/.worktrees/T1"
expect_true "(fixture) the world repository and its row tree T1 exist" test -d "$T1/.git" -o -f "$T1/.git"
ROSTER="$WR/.bionic/tmp/roster-$WORLD_SID.state"
expect_true "(fixture) the world's roster exists and names wx-T1" grep -q '|name=wx-T1|' "$ROSTER"

section "§DETACH — the run outlives its caller's process group and ends rc=<n> (AC-3.1, AC-3.6, AC-3.8)"
#
# THE CONTROL FIRST: the same SIGKILL of the same kind of group, over a command that is NOT
# detached, takes the command with it. So "the detached run wrote its rc" below is a run that
# escaped the kill, not a kill that missed.
# The command waits on a go-file the test makes only after the kill, never on a clock: a mark
# left on a timer races the kill, and a loaded machine delivers the kill after the timer. So
# the mark can appear only when the command outlived the kill, whenever the kill lands. Its
# wait is bounded so an escaped command cannot linger; at the bound it leaves no mark.
set -m
( cd "$T1" && bash -c ": > '$D/ctl.up'; i=0; while [ ! -f '$D/ctl.go' ] && [ \$i -lt 600 ]; do i=\$((i+1)); sleep 0.05; done; [ -f '$D/ctl.go' ] && : > '$D/ctl.ran'"; sleep 60 ) >/dev/null 2>&1 &
CTL_PG=$!
set +m
expect_true "DT.0a control: the command is running in the caller's group before the kill" \
  bk_wait 10 test -e "$D/ctl.up"
bk_kill_group "$CTL_PG"
touch "$D/ctl.go"
sleep 2
expect_false "DT.0 control: a command in the caller's group dies with the group (no mark after the kill)" \
  test -e "$D/ctl.ran"

DT_CMD="printf '%s' \"\$BIONIC_TEST_PROGRESS\" > '$D/dt.prog'; printf '%s' \"\$BIONIC_GATE_ADMIT\" > '$D/dt.admit'; : > '$D/dt.ran'; i=0; while [ ! -f '$D/dt.go' ] && [ \$i -lt 200 ]; do i=\$((i+1)); sleep 0.05; done; echo detached-body; exit 0"
bk_caller dt "$T1" --detach --agent wx-T1 --suites probe.test.sh -- "$DT_CMD"
bk_wait 10 bk_grep '^booked: started ' "$D/dt.out"
DT_PID="$(bk_started dt pid)"; DT_LOG="$(bk_started dt log)"; DT_RUN="$(bk_started dt run)"
expect_regex "DT.1 the caller prints one started line naming the pid, the log and the run" \
  '^booked: started pid=[0-9]+ log=/.+\.log run=[^ ]+$' "$(grep '^booked: started ' "$D/dt.out" 2>/dev/null)"
# DETACH AND WAIT (A-orch-7, T12): the caller does not leave; it waits on the run from inside the
# caller's group, so the kill below lands on a caller that is still there.
expect_nonempty "DT.2 …and does not exit: the caller is still waiting on the run in the caller's group" \
  "$(pgrep -g "$BK_PG" -f 'booked\.sh' 2>/dev/null)"
expect_true "DT.3 the command started" bk_wait 10 test -e "$D/dt.ran"
expect_eq "DT.4 a .pid file was written at start, holding the started pid" "${DT_PID:-<none>}" \
  "$(cat "$DT_LOG.pid" 2>/dev/null)"
DT_PGID="$(ps -o pgid= -p "$DT_PID" 2>/dev/null | tr -d ' ')"
expect_nonempty "DT.5a the detached side is alive while its command runs" "$DT_PGID"
expect_true "DT.5 …and it is not in the caller's process group" test "${DT_PGID:-x}" != "$BK_PG"
DT_REQ="$(grep -l "^who=$WORLD_SID:wx-T1\$" "$BIONIC_GATE_DIR"/requests/[0-9]* 2>/dev/null | tail -n 1)"
DT_REQ_ID="${DT_REQ##*/}"
expect_nonempty "DT.6a the detached side asked the gate as wx-T1" "$DT_REQ"
expect_eq "DT.6 the place is held by the detached pid, not the caller" "${DT_PID:-<none>}" \
  "$(sed -n 's/^holder=//p' "$DT_REQ" 2>/dev/null | tail -n 1 | cut -d: -f1)"
expect_eq "DT.7 …and the command runs under that admission" "${DT_REQ_ID:-<none>}" "$(cat "$D/dt.admit" 2>/dev/null)"

# THE KILL: the caller's whole group, SIGKILL, no trap anywhere.
bk_kill_group "$BK_PG"
expect_true "DT.8 the caller's group is dead" bk_dead "$BK_PG"
expect_eq "DT.9 the place stays booked after the caller died (no ended= yet)" "" \
  "$(sed -n 's/^ended=//p' "$DT_REQ" 2>/dev/null)"
expect_true "DT.9b …while the request itself is admitted" grep -q '^admitted=' "$DT_REQ"
touch "$D/dt.go"
expect_true "DT.10 the run continues to its end with nobody waiting" bk_wait 20 bk_last_rc "$DT_LOG"
expect_eq "DT.11 the log's last line is rc=0" "rc=0" "$(tail -n 1 "$DT_LOG" 2>/dev/null)"
expect_contains "DT.12 …and the log carries the command's own output" "detached-body" "$(cat "$DT_LOG" 2>/dev/null)"
expect_eq "DT.13 the run's id is the log's name" "${DT_RUN:-<none>}" "$(basename "$DT_LOG" .log)"

# AC-3.6: the end and the stamp, by the detached side.
bk_wait 5 bk_grep '^ended=' "$DT_REQ"
expect_eq "DT.14 the gate's request was ended by the run, with its rc" "0" \
  "$(sed -n 's/^rc=//p' "$DT_REQ" 2>/dev/null | tail -n 1)"
T1_HEAD="$(git -C "$T1" rev-parse HEAD)"
T1_STAMPS="$(git -C "$T1" rev-parse --absolute-git-dir)/bionic-stamps"
expect_regex "DT.15 the stamp is in T1's own git dir: its head, clean, rc 0, its suite" \
  "^stamp/v1[|]head=$T1_HEAD[|]dirty=0[|]rc=0[|]at=[0-9TZ:-]+[|]suites=probe\\.test\\.sh[|]cmd=" \
  "$(tail -n 1 "$T1_STAMPS" 2>/dev/null)"

# AC-3.8: the progress file the run owns.
expect_eq "DT.16 the detached run exported BIONIC_TEST_PROGRESS=<log>.progress.tsv" \
  "$DT_LOG.progress.tsv" "$(cat "$D/dt.prog" 2>/dev/null)"
expect_true "DT.17 …and the progress file exists" test -f "$DT_LOG.progress.tsv"

# The run record on the roster: the name's latest row.
DT_ROW="$(grep '|name=wx-T1|' "$ROSTER" | tail -n 1)"
expect_contains "DT.18 the roster row carries the run's pid" "|run_pid=$DT_PID|" "$DT_ROW|"
expect_contains "DT.19 …its log" "|run_log=$DT_LOG|" "$DT_ROW|"
expect_contains "DT.20 …the head it ran on" "|run_head=$T1_HEAD|" "$DT_ROW|"
expect_regex "DT.21 …the command and the start" '[|]run_cmd=printf [^|]*[|]run_started_at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z[|]' "$DT_ROW|"
expect_regex "DT.22 …and, at the end, its rc and when" '[|]run_rc=0[|]run_ended_at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$' "$DT_ROW"
expect_eq "DT.23 every row of wx-T1 still carries its contract (name, session)" "" \
  "$(grep '|name=wx-T1|' "$ROSTER" | grep -v "|session=$WORLD_SID|")"

# An exit code that is not 0 is the log's too, through a command that ends in `exit`.
bk_caller dx "$T1" --detach --agent wx-T2 --suites probe-x.test.sh -- "echo before; exit 3"
bk_wait 10 bk_grep '^booked: started ' "$D/dx.out"
DX_LOG="$(bk_started dx log)"
bk_kill_group "$BK_PG"
expect_true "DT.24 a command that exits 3 still ends its log with an rc line" bk_wait 20 bk_last_rc "$DX_LOG"
expect_eq "DT.25 …and that line is rc=3" "rc=3" "$(tail -n 1 "$DX_LOG" 2>/dev/null)"

# A detached run outlives the command that started it, and that command removes its hold (lib/proof.sh
# `proof_hold_end`) when it ends, so the run never shares it; and the starter's project and plugin roots, which a
# hook's environment sets, would make the run's commands judge the hook's roots and not their own tree. None of the
# three is in the run's environment, while a variable exported beside them is. The roots name paths that do not
# exist, so the caller's own reads of them find nothing.
BK_SAW="\${BK_KEPT-unset}|\${CLAUDE_PROJECT_DIR-unset}|\${CLAUDE_PLUGIN_ROOT-unset}|\${BIONIC_HELD-unset}"
export BIONIC_HELD="$D/bionic-held-$$.fixture" BK_KEPT=kept \
  CLAUDE_PROJECT_DIR="$D/starter-project" CLAUDE_PLUGIN_ROOT="$D/starter-plugin"
bk_caller hd "$T1" --detach --agent wx-T2 --suites probe-h.test.sh -- "printf '%s' \"$BK_SAW\" > '$D/hd.saw'"
unset BIONIC_HELD BK_KEPT CLAUDE_PROJECT_DIR CLAUDE_PLUGIN_ROOT
bk_wait 10 bk_grep '^booked: started ' "$D/hd.out"
HD_LOG="$(bk_started hd log)"
bk_kill_group "$BK_PG"
expect_true "DT.26 a detached run started from inside a held command ends its log with an rc line" bk_wait 20 bk_last_rc "$HD_LOG"
expect_contains "DT.26b …its command saw the variable the caller exported beside the hold" "kept|" "$(cat "$D/hd.saw" 2>/dev/null)"
expect_eq "DT.27 …and did not see the caller's project root, plugin root or hold" "kept|unset|unset|unset" \
  "$(cat "$D/hd.saw" 2>/dev/null)"

section "§DETACH-START — lib/detach.sh starts its command in a session of its own, scrubbed, its output in the log"
# The one detached start, driven without booked.sh, as any other starter calls it: the pid it answers is the
# command's own (the exec keeps it), that pid leads its own process group, the log takes the command's output, and
# the scrub holds as it does through the shim.
DS_LOG="$D/ds.log"; : > "$DS_LOG"
DS_CMD="printf '%s\n' \"\$\$|\$(ps -o pgid= -p \$\$ | tr -d ' ')|$BK_SAW\"; echo ds-body"
(
  export BIONIC_HELD="$D/bionic-held-ds.fixture" BK_KEPT=kept \
    CLAUDE_PROJECT_DIR="$D/starter-project" CLAUDE_PLUGIN_ROOT="$D/starter-plugin"
  # shellcheck disable=SC1091
  . "$REPO/payload/scripts/lib/detach.sh" || exit 1
  detach_start "$DS_LOG" bash -c "$DS_CMD" || exit 1
  printf '%s' "$DETACH_PID" > "$D/ds.pid-answer"
)
expect_true "DS.1 detach_start answered a pid" test -s "$D/ds.pid-answer"
DS_PID="$(cat "$D/ds.pid-answer" 2>/dev/null)"
expect_eq "DS.2 …the one its pid file holds" "${DS_PID:-<none>}" "$(cat "$DS_LOG.pid" 2>/dev/null)"
expect_true "DS.3 the command ran and wrote to the log" bk_wait 10 bk_grep '^ds-body$' "$DS_LOG"
DS_LINE="$(grep '|kept|' "$DS_LOG" 2>/dev/null | head -n 1)"
expect_eq "DS.4 the command is the started pid, and it leads its own process group" "${DS_PID:-<none>}|${DS_PID:-<none>}" \
  "$(printf '%s' "$DS_LINE" | cut -d'|' -f1-2)"
expect_true "DS.5 …which is not this suite's group" test "$(printf '%s' "$DS_LINE" | cut -d'|' -f2)" != "$(ps -o pgid= -p $$ | tr -d ' ')"
expect_eq "DS.6 the command kept what was exported beside the scrubbed three, and none of the three" \
  "kept|unset|unset|unset" "$(printf '%s' "$DS_LINE" | cut -d'|' -f3-)"

section "§LOG2 — a second attempt writes …-2.log and never truncates the first (AC-3.4)"
L1_BYTES="$(wc -c < "$DT_LOG" | tr -d ' ')"
bk_caller l2 "$T1" --detach --agent wx-T1 --suites probe.test.sh -- "echo second-attempt"
bk_wait 10 bk_grep '^booked: started ' "$D/l2.out"
L2_LOG="$(bk_started l2 log)"; L2_RUN="$(bk_started l2 run)"
bk_kill_group "$BK_PG"
bk_wait 20 bk_last_rc "$L2_LOG"
expect_eq "L2.1 the second attempt of the same run writes …-2.log beside the first" \
  "${DT_LOG%.log}-2.log" "$L2_LOG"
expect_eq "L2.2 …its run id carries the -2" "${DT_RUN}-2" "$L2_RUN"
expect_eq "L2.4 …and still ends rc=0" "rc=0" "$(tail -n 1 "$DT_LOG" 2>/dev/null)"
expect_contains "L2.5 the second log holds the second run's output" "second-attempt" "$(cat "$L2_LOG" 2>/dev/null)"
bk_caller l3 "$T1" --detach --agent wx-T1 --suites probe.test.sh -- "echo third-attempt"
bk_wait 10 bk_grep '^booked: started ' "$D/l3.out"
L3_LOG="$(bk_started l3 log)"
bk_kill_group "$BK_PG"
bk_wait 20 bk_last_rc "$L3_LOG"
expect_eq "L2.6 a third attempt writes …-3.log" "${DT_LOG%.log}-3.log" "$L3_LOG"
expect_eq "L2.7 …and the roster's latest wx-T1 row names that third run" "${L3_LOG:-<none>}" \
  "$(grep '|name=wx-T1|' "$ROSTER" | tail -n 1 | tr '|' '\n' | sed -n 's/^run_log=//p')"

section "§WAIT-CALLER — the caller waits on its run, streams it, and a re-run attaches (T12; A-orch-7; AC-3.2, AC-3.3, AC-3.8)"
#
# DETACH AND WAIT. The caller of --detach polls the run's log every BIONIC_RUN_POLL seconds until
# its last line is `rc=<n>`, copies each new whole line of the log to its stdout, prints the run's
# last progress line on stderr when it changes, and exits with the run's own code. A caller that
# finds a LIVE run of the same id, tree and command attaches to it and never starts a second.
export BIONIC_RUN_POLL=0.1
AW_CMD="echo aw-body; printf '%s\\t%s\\t§%s\\n' 2026-10-08T00:00:00Z aw.test.sh one >> \"\$BIONIC_TEST_PROGRESS\"; sleep 0.6; echo aw-last; exit 4"
AW_OUT="$(cd "$T1" && bash "$BOOKED" --detach --agent wx-T2 --suites aw.test.sh -- "$AW_CMD" 2>"$D/aw.err")"; AW_RC=$?
expect_eq "AW.1 a caller left alone exits with the run's own code" "4" "$AW_RC"
expect_contains "AW.2 …its stdout carries the command's output, read from the log" "aw-body" "$AW_OUT"
expect_eq "AW.3 …up to the command's last line, and not the log's rc line after it" "aw-last" \
  "$(printf '%s\n' "$AW_OUT" | tail -n 1)"
expect_contains "AW.4 …and the run's progress line was printed on stderr while it ran" \
  "booked: progress 2026-10-08T00:00:00Z aw.test.sh §one" "$(cat "$D/aw.err" 2>/dev/null)"

# A COMMAND WHOSE OWN LAST LINE IS `rc=<n>` (a door command's `echo "rc=$rc"`) is not the run's end:
# the caller waits for the shim's own end and exits with the run's code.
RL_OUT="$(cd "$T1" && bash "$BOOKED" --detach --agent wx-T2 --suites rl.test.sh -- 'echo rc=3; sleep 0.4; exit 0' 2>/dev/null)"; RL_RC=$?
expect_eq "AW.5 a command that prints rc=3 and exits 0: the caller exits 0, the run's own code" "0" "$RL_RC"
expect_eq "AW.6 …and the command's rc=3 line is output, printed as its last line" "rc=3" \
  "$(printf '%s\n' "$RL_OUT" | tail -n 1)"

# THE ATTACH: a held run, its first caller's group killed, then the same command again.
AT_CMD="echo x >> '$D/at.count'; i=0; while [ ! -f '$D/at.go' ] && [ \$i -lt 300 ]; do i=\$((i+1)); sleep 0.05; done; echo at-body; exit 5"
bk_caller at1 "$T1" --detach --agent wx-T2 --suites at.test.sh -- "$AT_CMD"
bk_wait 10 bk_grep '^booked: started ' "$D/at1.out"
AT_PID="$(bk_started at1 pid)"; AT_LOG="$(bk_started at1 log)"
bk_wait 10 test -s "$D/at.count"
bk_kill_group "$BK_PG"
( cd "$T1" && bash "$BOOKED" --detach --agent wx-T2 --suites at.test.sh -- "$AT_CMD" > "$D/at2.out" 2>&1; echo "rc=$?" > "$D/at2.rc" ) &
AT2=$!
bk_wait 10 bk_grep '^booked: attached ' "$D/at2.out"
expect_eq "AT.1 a second caller of the same live run attaches: one line naming the same pid and log" \
  "booked: attached pid=${AT_PID:-<none>} log=${AT_LOG:-<none>} run=$(basename "${AT_LOG:-x}" .log)" \
  "$(grep '^booked: attached ' "$D/at2.out" 2>/dev/null)"
touch "$D/at.go"
wait "$AT2"
expect_eq "AT.2 …it exits with the run's own code" "rc=5" "$(cat "$D/at2.rc" 2>/dev/null)"
expect_eq "AT.3 …and the command ran once" "1" "$(wc -l < "$D/at.count" | tr -d ' ')"
expect_true "AT.4a the run's own log is there" test -f "$AT_LOG"
expect_false "AT.4 …and no second log was claimed for it" test -e "${AT_LOG%.log}-2.log"
expect_contains "AT.5 the attached caller streamed the run's output" "at-body" "$(cat "$D/at2.out" 2>/dev/null)"

# A DIFFERENT COMMAND UNDER THE SAME ID never attaches: it is a run of its own.
AD_CMD="i=0; while [ ! -f '$D/ad.go' ] && [ \$i -lt 300 ]; do i=\$((i+1)); sleep 0.05; done; exit 0"
bk_caller ad1 "$T1" --detach --agent wx-T2 --suites ad.test.sh -- "$AD_CMD"
bk_wait 10 bk_grep '^booked: started ' "$D/ad1.out"
AD_LOG="$(bk_started ad1 log)"
bk_caller ad2 "$T1" --detach --agent wx-T2 --suites ad.test.sh -- "echo other-command"
bk_wait 10 bk_grep '^booked: ' "$D/ad2.out"
expect_eq "AT.6 a different command under a live id starts a run of its own, on the next log" \
  "${AD_LOG%.log}-2.log" "$(bk_started ad2 log)"
touch "$D/ad.go"
bk_kill_group "$BK_PG"

# LOST: the detached side itself SIGKILLed (no trap, no rc line) while a caller waits on it.
LS_CMD="i=0; while [ ! -f '$D/ls.go' ] && [ \$i -lt 300 ]; do i=\$((i+1)); sleep 0.05; done; exit 0"
( cd "$T1" && bash "$BOOKED" --detach --agent wx-T2 --suites ls.test.sh -- "$LS_CMD" > "$D/ls.out" 2>&1; echo "rc=$?" > "$D/ls.rc" ) &
LS_W=$!
bk_wait 10 bk_grep '^booked: started ' "$D/ls.out"
LS_PID="$(bk_started ls pid)"
kill -KILL "${LS_PID:-0}" 2>/dev/null
wait "$LS_W"
touch "$D/ls.go"
expect_eq "LS.1 a waiting caller whose run's pid died with no rc line exits 70" "rc=70" "$(cat "$D/ls.rc" 2>/dev/null)"
expect_regex "LS.2 …with one LOST line naming the run and when its log was last written" \
  '^booked: LOST run=[^ ]+ last-written=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' \
  "$(grep '^booked: LOST ' "$D/ls.out" 2>/dev/null)"
expect_eq "LS.3 …and never the word timeout (beside LS.2 on the same output)" "0" \
  "$(grep -ci 'timeout' "$D/ls.out" 2>/dev/null)"

section "§DETACH-CEILING — a detached run the gate has not admitted within the bound ends 75 with one line (T12; D10; AC-9.4)"
#
# A detached run's wait is inside no call, so with nothing else to bound it the wait had no end. The
# detached side now asks the gate with --within BIONIC_SETTLE_MAX_WAIT (1200 s by default; 3 here), and
# a run not admitted inside it ends through the shim's one not-admitted path: exit 75, the line in the
# log (stderr is the log in the detached side), `rc=75` on the log's last line, `75` in `<log>.rc`,
# `run_rc=75` on the roster row. The caller follows the log, copies the line and exits 0: not admitted is an
# ordinary answer at the console, and the records alone say the run never ran.
#
# FIXTURE FIDELITY. gate.test.sh's held gate (B.7): the share is 80 on 8 cores (6.4, less the reserve
# of 1: 5.4), the machine reads 3.0 busy cores, a REAL background process holds an admission of one suite's
# prior (1.61), and the request the detached run makes would add another (3.0 + 1.61 + 1.61 > 5.4; a lone
# request is no longer admitted past the room, so the holder must fit: 3.0 + 1.61 <= 5.4). The machine and clock are SYNTHESIZED (the world's pins);
# the holder, the shim, the perl detach and the roster write are real. The share is pinned here
# because the default moved.
CE_HOME="$D/ce-home"; mkdir -p "$CE_HOME/bionic"; printf '80\n' > "$CE_HOME/bionic/share"
CE_CFG_WAS="${CLAUDE_CONFIG_DIR:-}"; export CLAUDE_CONFIG_DIR="$CE_HOME"
export BIONIC_GATE_DIR="$D/ce-gate"
world_machine 8 8192 60 3.0
world_clock 1000
cat > "$D/ce-holder.sh" <<'CEHOLD'
d="$1"
. "$2"
export BIONIC_GATE_AGENT=ce-holder
id="$(gate_ask work h --within 0)"; rc=$?
printf '%s\n' "$rc" > "$d/ce-holder.rc"
[ "$rc" = 0 ] || exit 0
i=0; while [ ! -f "$d/ce-holder.go" ] && [ "$i" -lt 1200 ]; do i=$((i + 1)); sleep 0.05; done
gate_end "$id" 0
CEHOLD
bash "$D/ce-holder.sh" "$D" "$BIONIC_SCRIPTS_DIR/payload/scripts/lib/gate.sh" >/dev/null 2>&1 &
CE_HOLDER=$!
bk_wait 10 bk_has "$D/ce-holder.rc"
expect_eq "DC.0 precondition: the holder is admitted, so the run below finds no room (3.0 + 1.61 fits 5.4, and 3.0 + 1.61 + 1.61 does not)" "0" \
  "$(cat "$D/ce-holder.rc" 2>/dev/null)"
export BIONIC_SETTLE_MAX_WAIT=3
CE_CMD="touch '$D/ce.ran'"
( cd "$T1" && bash "$BOOKED" --detach --agent wx-T2 --suites ce.test.sh -- "$CE_CMD" > "$D/ce.out" 2> "$D/ce.err"; echo "$?" > "$D/ce.rc" ) &
CE_CALLER=$!
bk_wait 10 bk_grep '^booked: started ' "$D/ce.out"
CE_LOG="$(sed -n 's/^booked: started .* log=\([^ ]*\) .*/\1/p' "$D/ce.out" | head -n 1)"
expect_nonempty "DC.1 precondition: the detached run started and named its log" "$CE_LOG"
bk_ce_asked() { ls "$BIONIC_GATE_DIR/requests" 2>/dev/null | grep -q '^[0-9][0-9]*$' \
  && grep -qs '^key=ce.test.sh$' "$BIONIC_GATE_DIR"/requests/[0-9]*; }
bk_wait 10 bk_ce_asked
expect_true "DC.2 …and it is waiting at the gate: its request is there, unadmitted" bk_ce_asked
sleep 0.5
expect_false "DC.3 at 1000 of a 3-second bound the run has not ended (beside DC.2 on the same run)" \
  test -e "${CE_LOG:-$D/none}.rc"
world_tick 3
bk_wait 20 bk_has "$D/ce.rc"
expect_eq "DC.4 at 1003 the caller exits 0, an ordinary answer, while the records below keep 75" "0" "$(cat "$D/ce.rc" 2>/dev/null)"
expect_eq "DC.6 …<log>.rc holds 75" "75" "$(cat "${CE_LOG:-$D/none}.rc" 2>/dev/null)"
expect_eq "DC.7 …the log's last line is rc=75" "rc=75" "$(tail -n 1 "${CE_LOG:-$D/none}" 2>/dev/null)"
expect_eq "DC.8 …the roster row carries run_rc=75" "75" \
  "$(grep -F "run_log=$CE_LOG" "$ROSTER" | tail -n 1 | tr '|' '\n' | sed -n 's/^run_rc=//p')"
expect_false "DC.10 …and the command never ran" test -e "$D/ce.ran"
touch "$D/ce-holder.go"
wait "$CE_HOLDER" "$CE_CALLER" 2>/dev/null
unset BIONIC_SETTLE_MAX_WAIT BIONIC_NOW_FILE
if [ -n "$CE_CFG_WAS" ]; then export CLAUDE_CONFIG_DIR="$CE_CFG_WAS"; else unset CLAUDE_CONFIG_DIR; fi
export BIONIC_GATE_DIR="$WORLD_ROOT/gate"
world_machine 8 8192 10 0.5

section "§RUNLINE — the run close writes the run's line to the bound plan's landing record, and the floor's one reader reads it (wave-37 T4; D7; REQ-6 AC-6.1, AC-6.2; ADR-057)"
#
# THE OTHER WRITER. floor-run is one (session-poker-4 §RUNLINE); booked.sh's run close is the other: a detached run
# whose session is bound to a plan appends, after the log's rc line and before `<log>.rc`,
#   run/v1|ev=run|log=<rel path>|head=<40-hex>|dirty=<n>|rc=<n>|sha256=<log hash>|starter=<who>|at=<ISO>
# to that plan's run log. WHO STARTED IT is the command's own `--starter <tick|orchestrator|person>`, else
# orchestrator, so the hand-holds count reads a person's run alone. Its log lies under the project's .bionic/tmp/runs, so `log=` is the path from the
# project root. ONE READER: lib/proof.sh `proof_attested floor` (what `proof-add floor` runs) reads booked's line as
# it reads floor-run's: the log in place, and a byte copy of it under record/ (the only place proof-add cites from),
# known by its hash. THE MUTANT: the reader with its hash comparison dropped accepts the log edited after its run.
#
# FIXTURE FIDELITY. A fresh world repository (the earlier sections dirtied T1 and emptied the engaged marker): its
# plan bound to WORLD_SID, T1 clean. The command is SYNTHESIZED: it prints the floor grammar's header for the head it
# stands on, a body, and exits 0, as a project's own runner run detached would.
RL_WR="$(world_repo)"
RL_T="$RL_WR/.worktrees/T1"
RL_PLAN="$RL_WR/.bionic/docs/plans/epic-x/wave-x.plan.md"
RL_RECORD="$RL_WR/.bionic/docs/record/wave-x/run.log"
RL_H="$(git -C "$RL_T" rev-parse HEAD 2>/dev/null)"
RL_PROOF="$REPO/payload/scripts/lib/proof.sh"
RL_ROOTS="$REPO/payload/scripts/lib/roots.sh"
rl_runs() { /usr/bin/grep -E '^run/v1[|]ev=run[|]' "${RL_RECORD%/*}/run.log" 2>/dev/null; }
rl_sha() { shasum -a 256 "$1" 2>/dev/null | awk '{ print $1 }'; }
# rl_judge <proof.sh> <log> -> "<exit>|<what proof_attested floor printed>|<proof_floor_run's answer>"
rl_judge() {
  bash -c '. "$1" && . "$2" || exit 9; o="$(proof_attested floor "$3" "$4" "$5" "" "$6")"; r=$?
    printf "%s|%s|%s" "$r" "$o" "$(proof_floor_run "$3" "$5" "$6" 2>/dev/null)"' \
    _ "$RL_ROOTS" "$1" "$2" "$RL_T" "$RL_PLAN" "$RL_WR" 2>/dev/null
}
expect_eq "BR-0 precondition: T1 is clean at a 40-hex head, and the plan's record holds no run line" "|yes|0" \
  "$(git -C "$RL_T" status --porcelain 2>/dev/null)|$(printf '%s' "$RL_H" | grep -qE '^[0-9a-f]{40}$' && echo yes)|$(rl_runs | awk 'END { print NR + 0 }')"

RL_CMD="printf 'head=%s dirty=0\\n' \"\$(git rev-parse HEAD)\"; echo floor-body; exit 0"
bk_caller rl "$RL_T" --detach --agent wx-T1 --suites rl.test.sh -- "$RL_CMD"
bk_wait 10 bk_grep '^booked: started ' "$D/rl.out"
RL_LOG="$(bk_started rl log)"
expect_true "BR-1 the detached run ends: its log's last line is rc=0 and <log>.rc is written" \
  bk_wait 20 test -s "${RL_LOG:-$D/none}.rc"
bk_kill_group "$BK_PG"
RL_SHA="$(rl_sha "${RL_LOG:-$D/none}")"
expect_regex "BR-1b precondition: the log's hash reads as 64 hex" '^[0-9a-f]{64}$' "$RL_SHA"
expect_eq "BR-2 AC-6.1 the run close appends exactly one run line to the bound plan's landing record" "1" \
  "$(rl_runs | awk 'END { print NR + 0 }')"
expect_regex "BR-2b …in the grammar: the log from the project root, T1's head, dirty=0, rc=0, the log's sha256, the orchestrator as its starter (the command names none), when" \
  "^run/v1[|]ev=run[|]log=${RL_LOG#"$RL_WR"/}[|]head=${RL_H}[|]dirty=0[|]rc=0[|]sha256=${RL_SHA}[|]starter=orchestrator[|]at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\$" \
  "$(rl_runs | tail -n 1)"
RL_AT="$(rl_runs | tail -n 1 | tr '|' '\n' | sed -n 's/^at=//p')"

# ONE READER: the floor's judge reads booked's line, in place and as a copy under record/.
expect_eq "BR-3 AC-6.2 the floor's one reader accepts booked's log by its run line, and names the run (at, head, rc)" \
  "0|$RL_H|$RL_AT $RL_H 0" "$(rl_judge "$RL_PROOF" "$RL_LOG")"
mkdir -p "${RL_RECORD%/*}"; cp "$RL_LOG" "${RL_RECORD%/*}/booked-floor.log"
expect_eq "BR-4 …and a byte copy under record/, where proof-add cites from, is the same run by its hash" \
  "0|$RL_H|$RL_AT $RL_H 0" "$(rl_judge "$RL_PROOF" "${RL_RECORD%/*}/booked-floor.log")"

# THE HASH BINDS THE LOG: edited after its run, refused; the mutant that drops the comparison accepts it.
sed 's/floor-body/floor-body-edited/' "$RL_LOG" > "$RL_LOG.tmp" && mv "$RL_LOG.tmp" "$RL_LOG"
RL_EDIT="$(rl_judge "$RL_PROOF" "$RL_LOG")"
expect_contains "BR-5 AC-6.1 the log edited after its run is refused (exit 1)…" "1|" "${RL_EDIT%%|*}|"
RL_MUT="$D/rl-mutlib"; rm -rf "$RL_MUT"; cp -R "$REPO/payload/scripts/lib" "$RL_MUT"
sed 's/s == h \&\& line_kv("head") == hd/line_kv("head") == hd/' "$RL_PROOF" > "$RL_MUT/proof.sh"
expect_false "BR-mut0 the mutant differs from the reader (its hash comparison dropped)" cmp -s "$RL_PROOF" "$RL_MUT/proof.sh"
expect_eq "BR-mut1 …and still runs: it accepts the unedited copy as the reader does" \
  "0|$RL_H|$RL_AT $RL_H 0" "$(rl_judge "$RL_MUT/proof.sh" "${RL_RECORD%/*}/booked-floor.log")"
expect_eq "BR-mut2 MUTANT: a hash mismatch accepted — the edited log passes the mutant, which BR-5 refuses" \
  "0|$RL_H" "$(rl_judge "$RL_MUT/proof.sh" "$RL_LOG" | cut -d'|' -f1-2)"

# WHO STARTED IT: a command carrying `--starter <one of the three>` names it on its run line; any other word reads as
# the orchestrator. Each run is a detached run of its own, read by its own log.
rl_starter() {  # <name> <command> -> the starter= its run line carries, once the run has ended
  local lg
  bk_caller "$1" "$RL_T" --detach --agent "wx-$1" --suites rl.test.sh -- "$2"
  bk_wait 10 bk_grep '^booked: started ' "$D/$1.out"
  lg="$(bk_started "$1" log)"
  bk_wait 20 test -s "${lg:-$D/none}.rc"
  bk_kill_group "$BK_PG"
  rl_runs | /usr/bin/grep -F "|log=${lg#"$RL_WR"/}|" | tail -n 1 | tr '|' '\n' | sed -n 's/^starter=//p'
}
expect_eq "BR-6 a command carrying --starter tick: its run line names the tick" "tick" \
  "$(rl_starter rlt "echo the tick whole run; : regression-run --starter tick; exit 0")"
expect_eq "BR-6b …--starter person names the person" "person" \
  "$(rl_starter rlp "echo a person run; : regression-run --starter person --reason why; exit 0")"
expect_eq "BR-6c …a word that is none of the three reads as the orchestrator" "orchestrator" \
  "$(rl_starter rlx "echo a stray word; : regression-run --starter someone; exit 0")"

section "§SIGNALS — a launcher started with HUP, INT and QUIT ignored hands what it launches all three at their defaults (wave-39 T14; D17; AC-10.1)"
#
# A shell that starts with a signal ignored cannot trap it and cannot be ended by it, and the ignored
# state is inherited by everything below: the whole run at d3c4ed2e started with HUP, INT and QUIT
# ignored (a background job of a script, a nohup'd one), so 0 of 50 name-scan runs ended by HUP and K8
# [HUP] hung (wave-38 T33, T34; A-orch-69). Each suite carried its own perl reset for it. The reset
# belongs to the launcher: --detach starts the detached side through a perl that resets the three
# before it execs, and tests/run.sh re-execs itself through the same reset at entry (D17).
#
# THE DRIVE. `bash -c 'trap "" HUP INT QUIT; <launcher>'` starts the launcher with all three ignored,
# as a nohup'd background job does. The command it launches traps HUP, INT and QUIT, writes its pid,
# marks itself up, and waits; this suite sends it each signal and reads what it saw. A command that
# never saw a signal ends by itself after 10 s (it waits on a timed read of a fifo nobody writes, which a trapped
# signal interrupts, so no poll or sleep stands in for the signal), so a regression fails in seconds and never hangs.
# THE CONTROL. The same command under the same ignored start with NO launcher between (a bash started
# with the three ignored, run by a bash that ignores them) sees none: the fixture can fail. The same
# command through a perl reset sees all three: the signals are really delivered.
#
# FIXTURE FIDELITY. The shim is the real booked.sh under the real perl; the runner is a byte copy of
# tests/run.sh in a scratch tree with one suite, as tests/runner-roster.test.sh drives it. SYNTHESIZED:
# the command and the one suite, whose body is that command.

sg_cmd() {  # <name> — writes the command's script and prints the line that runs it
  local n="$1"
  cat > "$D/$n.cmd.sh" <<SGEOF
for s in HUP INT QUIT; do trap "echo trapped-\$s >> '$D/$n.saw'" \$s; done
mkfifo '$D/$n.fifo' 2>/dev/null
exec 3<> '$D/$n.fifo'
echo \$\$ > '$D/$n.pid'
: > '$D/$n.up'
i=0
while [ "\$(wc -l < '$D/$n.saw' 2>/dev/null || echo 0)" -lt 3 ] && [ \$i -lt 10 ]; do i=\$((i+1)); read -t 1 -u 3 _; done
exit 0
SGEOF
  printf "bash '%s/%s.cmd.sh'" "$D" "$n"
}
SG_SAW=""
sg_drive() {
  local n="$1" i pid
  shift
  rm -f "$D/$n".saw "$D/$n".pid "$D/$n".up
  set -m
  bash -c 'trap "" HUP INT QUIT; exec "$@"' _ "$@" > "$D/$n.out" 2>&1 < /dev/null &
  local grp=$!
  set +m
  bk_wait 15 test -e "$D/$n.up" || true
  pid="$(cat "$D/$n.pid" 2>/dev/null)"
  if [ -n "$pid" ]; then
    for sig in HUP INT QUIT; do
      kill -"$sig" "$pid" 2>/dev/null
      bk_wait 2 grep -q "trapped-$sig" "$D/$n.saw" || true
    done
    kill -KILL "$pid" 2>/dev/null
  fi
  kill -KILL -- "-$grp" 2>/dev/null
  bk_wait 5 bk_dead "$grp" || true
  wait "$grp" 2>/dev/null
  SG_SAW="$(cat "$D/$n.saw" 2>/dev/null | tr '\n' ' ')"
}
SG_ALL="trapped-HUP trapped-INT trapped-QUIT "

# the control, both ways
SG_C="$(sg_cmd ctl0)"
sg_drive ctl0 bash -c "$SG_C"
expect_eq "SG-C0 control: a command started with the three ignored and no launcher between sees none of them (the fixture can fail)" "" "$SG_SAW"
SG_C="$(sg_cmd ctl1)"
sg_drive ctl1 perl -e '$SIG{$_} = "DEFAULT" for qw(HUP INT QUIT); exec @ARGV or exit 126' bash -c "$SG_C"
expect_eq "SG-C1 control: …and through a perl reset it sees HUP, INT and QUIT (the signals are delivered)" "$SG_ALL" "$SG_SAW"

# booked.sh --detach
SG_C="$(sg_cmd det)"
sg_drive det bash -c "cd '$T1' && exec bash '$BOOKED' --detach --agent wx-T1 --suites sg.test.sh -- \"\$1\"" _ "$SG_C"
expect_eq "SG-1 AC-10.1 booked.sh --detach started with the three ignored: its command sees HUP, INT and QUIT" "$SG_ALL" "$SG_SAW"

# tests/run.sh, a byte copy in a scratch tree with one suite whose body is the command
SGR="$D/sg-run"; rm -rf "$SGR"; mkdir -p "$SGR/tests/lib" "$SGR/payload/scripts/lib"
cp "$REPO/tests/run.sh" "$SGR/tests/run.sh"
cp "$REPO/tests/lib/resolve-roots.sh" "$REPO/tests/lib/assert.sh" "$SGR/tests/lib/"
cp "$REPO"/payload/scripts/lib/*.sh "$SGR/payload/scripts/lib/" 2>/dev/null
{ printf '#!/bin/bash\nset -uo pipefail\n. "$(dirname "$0")/lib/assert.sh"\nsection "sg"\n'
  printf '%s\n' "$(sg_cmd run)"
  printf 'expect_eq "sg ran" "x" "x"\nfinish\n'; } > "$SGR/tests/sg.test.sh"
expect_true "(fixture) the scratch runner is a byte copy of the shipped one and the one suite parses" \
  bash -c 'cmp -s "$1" "$2" && bash -n "$3"' _ "$REPO/tests/run.sh" "$SGR/tests/run.sh" "$SGR/tests/sg.test.sh"
sg_drive run bash -c "cd '$SGR' && exec env -u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT BIONIC_GATE_DIR='$D/sg-gate' BIONIC_GATE_POLL=0.1 BIONIC_PROBE_USED_PCT=10 BIONIC_PROBE_BUSY_CORES=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_TOTAL_MB=8192 BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_LOAD_1M=0.1 BIONIC_PRESSURE_RING='$D/sg-ring' BIONIC_TEST_JOBS_CEILING=2 bash tests/run.sh"
expect_eq "SG-2 AC-10.1 tests/run.sh started with the three ignored: the suite it runs sees HUP, INT and QUIT" "$SG_ALL" "$SG_SAW"

section "§CLASS — a browser or compile run is asked as work with its class on the request, and a bad class asks nothing"
# The wall wraps such a run as `booked.sh --class <c> --suites <key> -- <cmd>`; the request carries class=<c> and the room
# free as its promise. A store per case; the machine reads no busy cores, so the room is the whole width.
cl_run() { CL_GD="$D/cl-$1"; rm -rf "$CL_GD"; shift; ( cd "$T1" && BIONIC_GATE_DIR="$CL_GD" bash "$BOOKED" --agent wx-T1 --suites cl.test.sh "$@" -- true ) > "$CL_GD.out" 2>&1; CL_RC=$?; }
cl_req() { cat "$CL_GD"/requests/[0-9]* 2>/dev/null | grep -E '^(class|promise)=' | tr '\n' ' '; }
world_machine 8 8192 10 0
cl_run on --class browser
expect_eq "CL.1 --class browser leaves a request reading class=browser, promised the room free" "class=browser promise=0:$( . "$REPO/payload/scripts/lib/gate.sh" && gate_width ):0 " "$(cl_req)"
cl_run off
expect_eq "CL.2 without --class the same request carries no class line and the suite prior" "promise=0:$( . "$REPO/payload/scripts/lib/resources.sh" && _res_suite_cores ):0 " "$(cl_req)"
cl_run bad --class build
expect_eq "CL.3 --class build exits 2 and asks nothing: no request in the store" "2 0" "$CL_RC $(ls "$CL_GD"/requests 2>/dev/null | wc -l | tr -d ' ')"
expect_true "CL.3b …and its usage line names the option" grep -q 'usage:.*--class' "$CL_GD.out"
world_machine 8 8192 10 0.5

section "§EXPECT-RED — a run declared meant to fail: the console's code inverts, the record keeps the suite's own"
# The wall reads `BIONIC_EXPECT=red` on a suite segment and hands the shim `--expect red`. The console then exits 0
# when the suite failed and non-zero when it passed, while the stamp, the run log and the proof reader keep the
# suite's own code, so a meant-to-fail run is never read as a green run of that suite. The suite is a stand-in
# that prints the door's failing count and exits 1, run in the doctrine's shape: tee to a log, `rc=` appended, `exit $rc`.
ER_STAMPS="$(git -C "$T1" rev-parse --absolute-git-dir 2>/dev/null)/bionic-stamps"
printf '#!/bin/bash\necho "Gating: 0 passed, 1 failed"\necho "Failed: er-red.test.sh"\nexit 1\n' > "$D/er-red.sh"
printf '#!/bin/bash\necho "Gating: 1 passed, 0 failed"\nexit 0\n' > "$D/er-green.sh"
er_cmd() {  # <stand-in> <log> -> the doctrine-shaped line over it
  printf "set -o pipefail; bash '%s' 2>&1 | tee '%s'; rc=\$?; echo \"rc=\$rc\" >> '%s'; exit \$rc" "$1" "$2" "$2"
}
er_stamp_rc() {  # <suite> -> the rc= of the newest stamp naming it
  grep "|suites=$1|" "$ER_STAMPS" 2>/dev/null | tail -n 1 | sed -n 's/.*|rc=\([0-9]*\)|.*/\1/p'
}
er_proof() {  # <suite> -> the verdicts the proof reader takes from the tree's stamps for it, one per line
  ( . "$REPO/payload/scripts/lib/proof.sh" >/dev/null 2>&1; _proof_records "$T1" ) 2>/dev/null \
    | awk -F'\t' -v s="$1" '$1 == "R" && $4 == s && $6 == "stamp" { print $5 }' | sort -u
}

( cd "$T1" && bash "$BOOKED" --agent wx-T1 --suites er-red.test.sh --expect red -- "$(er_cmd "$D/er-red.sh" "$D/er-red.log")" ) \
  > "$D/er-red.out" 2> "$D/er-red.err"; ER_RC=$?
expect_eq "ER.1 a run declared meant to fail whose suite fails exits 0" "0" "$ER_RC"
expect_contains "ER.1b …and says on stderr that it failed as declared, with the suite's own code" "failed as declared (rc=1" \
  "$(cat "$D/er-red.err" 2>/dev/null)"
expect_eq "ER.2 the stamp holds the suite's own failure, rc=1" "1" "$(er_stamp_rc er-red.test.sh)"
expect_contains "ER.3 the log holds the suite's failing count" "Gating: 0 passed, 1 failed" "$(cat "$D/er-red.log" 2>/dev/null)"
expect_eq "ER.3b …and the suite's own rc line" "rc=1" "$(tail -n 1 "$D/er-red.log" 2>/dev/null)"
expect_eq "ER.4 the proof reader reads that suite red at the head, from its stamp" "red" "$(er_proof er-red.test.sh)"

( cd "$T1" && bash "$BOOKED" --agent wx-T1 --suites er-green.test.sh --expect red -- "$(er_cmd "$D/er-green.sh" "$D/er-green.log")" ) \
  > "$D/er-green.out" 2> "$D/er-green.err"; ER_RC=$?
expect_eq "ER.5 the same declaration over a suite that passes exits non-zero (1)" "1" "$ER_RC"
expect_contains "ER.5b …and says the suite passed though it was declared meant to fail" "declared meant to fail, and it passed" \
  "$(cat "$D/er-green.err" 2>/dev/null)"
expect_eq "ER.6 the stamp keeps the pass, rc=0" "0" "$(er_stamp_rc er-green.test.sh)"
expect_eq "ER.6b …which the proof reader reads green, the suite's own result" "green" "$(er_proof er-green.test.sh)"

( cd "$T1" && bash "$BOOKED" --agent wx-T1 --suites er-plain.test.sh -- "$(er_cmd "$D/er-red.sh" "$D/er-plain.log")" ) \
  > /dev/null 2>&1; ER_RC=$?
expect_eq "ER.7 control: the same failing suite with no declaration exits its own 1" "1" "$ER_RC"

( cd "$T1" && bash "$BOOKED" --agent wx-T1 --suites er-none.test.sh --expect red -- 'no-such-command-er' ) \
  > /dev/null 2> "$D/er-none.err"; ER_RC=$?
expect_eq "ER.8 a declared run whose command never ran (127) keeps its code: not run is never failed as declared" "127" "$ER_RC"
expect_eq "ER.8b …and its stamp keeps 127" "127" "$(er_stamp_rc er-none.test.sh)"

ER_OUT="$(cd "$T1" && bash "$BOOKED" --detach --agent wx-T2 --suites er-det.test.sh --expect red -- "$(er_cmd "$D/er-red.sh" "$D/er-det.log")" 2>"$D/er-det.err")"; ER_RC=$?
ER_LOG="$(printf '%s\n' "$ER_OUT" | sed -n 's/^booked: started .*log=\([^ ]*\).*/\1/p' | head -n 1)"
expect_eq "ER.9 detached and waited on: the caller of a declared run whose suite fails exits 0" "0" "$ER_RC"
expect_true "ER.9a …the run's own log was named on its started line" test -f "$ER_LOG"
expect_eq "ER.9b …while the run's end keeps the suite's own code, 1" "1" "$(cat "$ER_LOG.rc" 2>/dev/null)"
expect_eq "ER.9c …and so does the log's last line" "rc=1" "$(tail -n 1 "$ER_LOG" 2>/dev/null)"

( cd "$T1" && bash "$BOOKED" --suites er-bad.test.sh --expect green -- true ) > /dev/null 2>&1; ER_RC=$?
expect_eq "ER.10 --expect with any word but red is usage, 2" "2" "$ER_RC"

finish
