#!/bin/bash
# tests/booked.test.sh — payload/scripts/booked.sh --detach: the run outlives its caller, whose whole group a SIGKILL
# ends, and leaves its log, its `.pid`, the stamp, the gate's end and the roster record.
#
#   §DETACH  the run survives its caller's group and ends `rc=<n>`; its
#            place is held by the detached pid until the end; the stamp, the end and the roster
#            record are written with nobody waiting; the progress file is exported; the caller's project
#            and plugin roots and its hold (BIONIC_HELD) are not handed to the run.
#   §DETACH-START  lib/detach.sh `detach_start`, driven alone: its pid leads a group of its own, the log
#            takes the output, the same three names and the watch's whole family are scrubbed.
#   §LOG2    a second attempt writes `…-2.log` and never truncates the first.
#   §WAIT-CALLER  the caller waits on its run: the log's lines on stdout, the progress
#            line on stderr, the run's own code; a re-run of a live run attaches; LOST exits 70.
#   §DETACH-CEILING  a detached run the gate has not admitted within the bound ends
#            75 with the one line, in its log, `<log>.rc` and its roster row; the command never ran.
#   §RUNLINE  the run close writes the run's line to the bound plan's landing record, and the floor's one
#            reader reads it; the line names its agent and when the run asked for room, was let in and ended,
#            read from the gate's requests that name the run, the runner's suites' among them.
#   §SIGNALS  a launcher started with HUP, INT and QUIT ignored hands what it launches all three at their
#            defaults.
#   §CLASS  a browser or compile run is asked as work with its class on the request; a bad class asks nothing.
#   §EXPECT-RED  a run declared meant to fail exits 0 when its suite fails and 1 when it passes, while the
#            stamp, the run log and the proof reader keep the suite's own code.
#   §SUITE-RC  a command that exits 0 over a suite the runner saw fail or killed is recorded with that suite's
#            exit, detached or not, and a nested runner's red is not its parent's; a suite the runner names not
#            admitted is recorded not run, 75, and never masks a failure beside it.
#
# The caller is a real group leader killed by a real SIGKILL; the commands (a mark, a hold on a go-file, an `exit 3`)
# stand for a suite. Every run is in the model world (tests/lib/world.sh).

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="$BIONIC_SCRIPTS_DIR"
. "$REPO/payload/scripts/lib/fields.sh" || exit 1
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
# bk_hold <name> — a command's text that holds until $D/<name>.go is made, 30 s at most.
bk_hold() { printf "i=0; while [ ! -f '%s' ] && [ \$i -lt 600 ]; do i=\$((i+1)); sleep 0.05; done" "$D/$1.go"; }

# bk_caller <name> <dir> <booked args...> — the shim in a group of its own (`set -m`), lingering so the kill lands on a
# live caller; sets BK_PG, output in $D/<name>.out.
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
# The command waits on a go-file made after the kill, never on a clock, which races the kill on a loaded machine.
set -m
( cd "$T1" && bash -c "echo \$\$ > '$D/ctl.up'; $(bk_hold ctl); [ -f '$D/ctl.go' ] && : > '$D/ctl.ran'"; sleep 60 ) >/dev/null 2>&1 &
CTL_PG=$!
set +m
expect_true "DT.0a control: the command is running in the caller's group before the kill" \
  bk_wait 10 test -s "$D/ctl.up"
bk_kill_group "$CTL_PG"
expect_true "DT.0b control: the command's own process is gone once its group is killed" \
  bk_wait 10 bk_dead "$(cat "$D/ctl.up" 2>/dev/null)"
touch "$D/ctl.go"
expect_false "DT.0 control: a command in the caller's group dies with the group (no mark after the kill)" \
  test -e "$D/ctl.ran"

DT_CMD="printf '%s' \"\$BIONIC_TEST_PROGRESS\" > '$D/dt.prog'; printf '%s' \"\$BIONIC_GATE_ADMIT\" > '$D/dt.admit'; : > '$D/dt.ran'; $(bk_hold dt); echo detached-body; exit 0"
bk_caller dt "$T1" --detach --agent wx-T1 --suites probe.test.sh -- "$DT_CMD"
bk_wait 10 bk_grep '^booked: started ' "$D/dt.out"
DT_PID="$(bk_started dt pid)"; DT_LOG="$(bk_started dt log)"; DT_RUN="$(bk_started dt run)"
expect_regex "DT.1 the caller prints one started line naming the pid, the log and the run" \
  '^booked: started pid=[0-9]+ log=/.+\.log run=[^ ]+$' "$(grep '^booked: started ' "$D/dt.out" 2>/dev/null)"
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

bk_wait 5 bk_grep '^ended=' "$DT_REQ"
expect_eq "DT.14 the gate's request was ended by the run, with its rc" "0" \
  "$(sed -n 's/^rc=//p' "$DT_REQ" 2>/dev/null | tail -n 1)"
T1_HEAD="$(git -C "$T1" rev-parse HEAD)"
T1_STAMPS="$(git -C "$T1" rev-parse --absolute-git-dir)/bionic-stamps"
expect_regex "DT.15 the stamp is in T1's own git dir: its head, clean, rc 0, its suite" \
  "^stamp/v1[|]head=$T1_HEAD[|]dirty=0[|]rc=0[|]at=[0-9TZ:-]+[|]suites=probe\\.test\\.sh[|]cmd=" \
  "$(tail -n 1 "$T1_STAMPS" 2>/dev/null)"

expect_eq "DT.16 the detached run exported BIONIC_TEST_PROGRESS=<log>.progress.tsv" \
  "$DT_LOG.progress.tsv" "$(cat "$D/dt.prog" 2>/dev/null)"
expect_true "DT.17 …and the progress file exists" test -f "$DT_LOG.progress.tsv"

DT_ROW="$(grep '|name=wx-T1|' "$ROSTER" | tail -n 1)"
expect_contains "DT.18 the roster row carries the run's pid" "|run_pid=$DT_PID|" "$DT_ROW|"
expect_contains "DT.19 …its log" "|run_log=$DT_LOG|" "$DT_ROW|"
expect_contains "DT.20 …the head it ran on" "|run_head=$T1_HEAD|" "$DT_ROW|"
expect_regex "DT.21 …the command and the start" '[|]run_cmd=printf [^|]*[|]run_started_at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z[|]' "$DT_ROW|"
expect_regex "DT.22 …and, at the end, its rc and when" '[|]run_rc=0[|]run_ended_at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$' "$DT_ROW"
expect_eq "DT.23 every row of wx-T1 still carries its contract (name, session)" "" \
  "$(grep '|name=wx-T1|' "$ROSTER" | grep -v "|session=$WORLD_SID|")"

bk_caller dx "$T1" --detach --agent wx-T2 --suites probe-x.test.sh -- "echo before; exit 3"
bk_wait 10 bk_grep '^booked: started ' "$D/dx.out"
DX_LOG="$(bk_started dx log)"
bk_kill_group "$BK_PG"
expect_true "DT.24 a command that exits 3 still ends its log with an rc line" bk_wait 20 bk_last_rc "$DX_LOG"
expect_eq "DT.25 …and that line is rc=3" "rc=3" "$(tail -n 1 "$DX_LOG" 2>/dev/null)"

# The starter's hold and its project and plugin roots would point the run away from its own tree, so none reaches it;
# the roots name paths that do not exist.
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
DS_LOG="$D/ds.log"; : > "$DS_LOG"
DS_CMD="printf '%s\n' \"\$\$|\$(ps -o pgid= -p \$\$ | tr -d ' ')|$BK_SAW|\${BIONIC_WATCH_PR-unset}|\${BIONIC_WATCH_KEYS-unset}\"; echo ds-body"
(
  export BIONIC_HELD="$D/bionic-held-ds.fixture" BK_KEPT=kept \
    CLAUDE_PROJECT_DIR="$D/starter-project" CLAUDE_PLUGIN_ROOT="$D/starter-plugin" \
    BIONIC_WATCH_PR="$D/ds.pr" BIONIC_WATCH_KEYS=1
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
expect_eq "DS.6 the command kept what was exported beside the scrubbed three and the watch's family, and none of them" \
  "kept|unset|unset|unset|unset|unset" "$(printf '%s' "$DS_LINE" | cut -d'|' -f3-)"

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
export BIONIC_RUN_POLL=0.1
AW_CMD="echo aw-body; printf '%s\\t%s\\t§%s\\n' 2026-10-08T00:00:00Z aw.test.sh one >> \"\$BIONIC_TEST_PROGRESS\"; $(bk_hold aw); echo aw-last; exit 4"
( cd "$T1" && bash "$BOOKED" --detach --agent wx-T2 --suites aw.test.sh -- "$AW_CMD" > "$D/aw.out" 2> "$D/aw.err"; echo "$?" > "$D/aw.rc" ) &
AW_W=$!
expect_true "AW.4 the run's progress line is printed on stderr while it runs, before its go-file" \
  bk_wait 20 bk_grep 'booked: progress 2026-10-08T00:00:00Z aw.test.sh §one' "$D/aw.err"
touch "$D/aw.go"; wait "$AW_W"
AW_OUT="$(cat "$D/aw.out" 2>/dev/null)"; AW_RC="$(cat "$D/aw.rc" 2>/dev/null)"
expect_eq "AW.1 a caller left alone exits with the run's own code" "4" "$AW_RC"
expect_contains "AW.2 …its stdout carries the command's output, read from the log" "aw-body" "$AW_OUT"
expect_eq "AW.3 …up to the command's last line, and not the log's rc line after it" "aw-last" \
  "$(printf '%s\n' "$AW_OUT" | tail -n 1)"

# A command's own last line `rc=<n>` is not the run's end: two progress lines printed after it prove a poll read it.
RL_CMD="echo rc=3; $(bk_hold rl); exit 0"
( cd "$T1" && bash "$BOOKED" --detach --agent wx-T2 --suites rl.test.sh -- "$RL_CMD" > "$D/rl.out" 2> "$D/rl.err"; echo "$?" > "$D/rl.rc" ) &
RL_W=$!
bk_wait 10 bk_grep '^booked: started ' "$D/rl.out"; RL_LOG="$(bk_started rl log)"; bk_wait 10 bk_grep '^rc=3$' "$RL_LOG"
bk_rl() {
  local p; grep -qx rc=3 "$RL_LOG" || return 1
  for p in p1 p2; do printf '0\tx\t§%s\n' "$p" >> "$RL_LOG.progress.tsv"; bk_wait 10 bk_grep "§$p\$" "$D/rl.err" || return 1; done
}
expect_true "AW.5a with rc=3 its log's last line, the caller polls twice and waits on" bk_rl
touch "$D/rl.go"; wait "$RL_W"
RL_OUT="$(cat "$D/rl.out" 2>/dev/null)"; RL_RC="$(cat "$D/rl.rc" 2>/dev/null)"
expect_eq "AW.5 a command that prints rc=3 and exits 0: the caller exits 0, the run's own code" "0" "$RL_RC"
expect_eq "AW.6 …and the command's rc=3 line is output, printed as its last line" "rc=3" \
  "$(printf '%s\n' "$RL_OUT" | tail -n 1)"

AT_CMD="echo x >> '$D/at.count'; $(bk_hold at); echo at-body; exit 5"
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

AD_CMD="$(bk_hold ad); exit 0"
bk_caller ad1 "$T1" --detach --agent wx-T2 --suites ad.test.sh -- "$AD_CMD"
bk_wait 10 bk_grep '^booked: started ' "$D/ad1.out"
AD_LOG="$(bk_started ad1 log)"
bk_caller ad2 "$T1" --detach --agent wx-T2 --suites ad.test.sh -- "echo other-command"
bk_wait 10 bk_grep '^booked: ' "$D/ad2.out"
expect_eq "AT.6 a different command under a live id starts a run of its own, on the next log" \
  "${AD_LOG%.log}-2.log" "$(bk_started ad2 log)"
touch "$D/ad.go"
bk_kill_group "$BK_PG"

LS_CMD="$(bk_hold ls); exit 0"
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
# The share is pinned (80 on 8 cores, 5.4 after the reserve), 3.0 cores are busy and a real holder of 1.61 is admitted,
# so the run's request for another 1.61 never fits; only the machine and the clock are synthesized.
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
expect_true "DC.2a …and its ask decided at the planted 1000 and waits on" \
  bk_wait 10 grep -qsx looked=1000 "$BIONIC_GATE_DIR"/requests/[0-9]*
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
# `log=` is the path from the project root. The mutant reader drops the hash comparison and accepts a log edited after
# its run. The world repository is fresh because earlier sections dirtied T1.
RL_WR="$(world_repo)"
RL_T="$RL_WR/.worktrees/T1"
RL_PLAN="$RL_WR/.bionic/docs/plans/epic-x/wave-x.plan.md"
RL_RECORD="$RL_WR/.bionic/docs/record/wave-x/run.log"
RL_H="$(git -C "$RL_T" rev-parse HEAD 2>/dev/null)"
RL_PROOF="$REPO/payload/scripts/lib/proof.sh"
RL_ROOTS="$REPO/payload/scripts/lib/roots.sh"
rl_runs() { /usr/bin/grep -E '^run/v1[|]ev=run[|]' "$(run_log "$RL_PLAN")" 2>/dev/null; }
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
expect_regex "BR-2b …in the grammar: the log from the project root, T1's head, dirty=0, rc=0, the log's sha256, the orchestrator as its starter (the command names none), its agent and three times, when" \
  "^run/v1[|]ev=run[|]log=${RL_LOG#"$RL_WR"/}[|]head=${RL_H}[|]dirty=0[|]rc=0[|]sha256=${RL_SHA}[|]starter=orchestrator[|]agent=wx-T1[|]asked=[0-9]+[|]admitted=[0-9]+[|]ended=[0-9]+[|]at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\$" \
  "$(rl_runs | tail -n 1 | log_untag)"
RL_AT="$(rl_runs | tail -n 1 | tr '|' '\n' | sed -n 's/^at=//p')"
# rl_kv <line> <field> -> its value
rl_kv() { printf '%s\n' "$1" | tr '|' '\n' | sed -n "s/^$2=//p"; }
# rl_req <log> -> the request whose run= names the run of <log>; rl_rf <file> <field> -> its last <field>=
rl_req() { local f; for f in "$BIONIC_GATE_DIR"/requests/[0-9]*; do
  [ "$(sed -n 's/^run=[0-9]*:[0-9]*://p' "$f" 2>/dev/null | tail -n 1)" != "$1" ] || printf '%s\n' "$f"; done; }
rl_rf() { sed -n "s/^$2=//p" "$1" 2>/dev/null | tail -n 1; }
RL_LINE="$(rl_runs | tail -n 1)"; RL_REQ="$(rl_req "$RL_LOG")"
expect_eq "BR-2c precondition: one request names the run, and it was admitted and ended" "1|yes|yes" \
  "$(printf '%s\n' "$RL_REQ" | grep -c .)|$([ -n "$(rl_rf "$RL_REQ" admitted)" ] && echo yes)|$([ -n "$(rl_rf "$RL_REQ" ended)" ] && echo yes)"
expect_eq "BR-2d the line's asked and admitted are its request's run= time and admission; it ended at or after both" \
  "$(rl_rf "$RL_REQ" run | cut -d: -f1) $(rl_rf "$RL_REQ" admitted) yes" \
  "$(rl_kv "$RL_LINE" asked) $(rl_kv "$RL_LINE" admitted) $([ "$(rl_kv "$RL_LINE" ended)" -ge "$(rl_rf "$RL_REQ" admitted)" ] 2>/dev/null && echo yes)"
# A runner's run asks nothing itself: each suite asks for itself, here two in turn a second apart, as tests/run.sh --one does.
printf '. "%s" && gate_ask_here rw work "$1" && gate_end "$GATE_ASK_ID" 0\n' "$REPO/payload/scripts/lib/gate.sh" > "$D/rw-ask.sh"
RW_CMD="bash '$D/rw-ask.sh' rw-a.test.sh; sleep 1; bash '$D/rw-ask.sh' rw-b.test.sh; exit 0"
bk_caller rw "$RL_T" --detach --agent wx-T1 --runner --suites rw-a.test.sh,rw-b.test.sh -- "$RW_CMD"
bk_wait 10 bk_grep '^booked: started ' "$D/rw.out"
RW_LOG="$(bk_started rw log)"
bk_wait 30 test -s "${RW_LOG:-$D/none}.rc"
bk_kill_group "$BK_PG"
RW_LINE="$(rl_runs | /usr/bin/grep -F "|log=${RW_LOG#"$RL_WR"/}|" | tail -n 1)"
RW_A="$(rl_req "$RW_LOG" | while read -r f; do printf '%s %s\n' "$(rl_rf "$f" run | cut -d: -f1)" "$(rl_rf "$f" admitted)"; done | sort -n)"
expect_eq "BR-8 precondition: the runner's run wrote its line, and its two suites' requests each name it, admitted a second or more apart" \
  "yes|2|yes" "$([ -n "$RW_LINE" ] && echo yes)|$(printf '%s\n' "$RW_A" | grep -c .)|$(printf '%s\n' "$RW_A" | awk 'NR == 1 { a = $2 } NR == 2 && $2 > a { print "yes" }')"
expect_eq "BR-8b the line's asked is the first suite's ask, its admitted the last suite's admission" \
  "$(printf '%s\n' "$RW_A" | awk 'NR == 1 { a = $1 } NR == 2 { print a, $2 }')" "$(rl_kv "$RW_LINE" asked) $(rl_kv "$RW_LINE" admitted)"

expect_eq "BR-3 AC-6.2 the floor's one reader accepts booked's log by its run line, and names the run (at, head, rc)" \
  "0|$RL_H|$RL_AT $RL_H 0" "$(rl_judge "$RL_PROOF" "$RL_LOG")"
mkdir -p "${RL_RECORD%/*}"; cp "$RL_LOG" "${RL_RECORD%/*}/booked-floor.log"
expect_eq "BR-4 …and a byte copy under record/, where proof-add cites from, is the same run by its hash" \
  "0|$RL_H|$RL_AT $RL_H 0" "$(rl_judge "$RL_PROOF" "${RL_RECORD%/*}/booked-floor.log")"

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

rl_starter() {  # <name> <command> -> the starter= its run line carries, once the run has ended
  local lg
  bk_caller "$1" "$RL_T" --detach --agent "wx-$1" --suites rl.test.sh -- "$2"
  bk_wait 10 bk_grep '^booked: started ' "$D/$1.out"
  lg="$(bk_started "$1" log)"
  bk_wait 20 test -s "${lg:-$D/none}.rc"
  bk_kill_group "$BK_PG"
  rl_runs | /usr/bin/grep -F "|log=${lg#"$RL_WR"/}|" | tail -n 1 | tr '|' '\n' | sed -n "s/^${3:-starter}=//p"
}
expect_eq "BR-6 the line regression-run --detach builds, carrying --starter orchestrator: its run line names the orchestrator" "orchestrator" \
  "$(rl_starter rlo "echo a detached run; : regression-run --point T1 --starter orchestrator; exit 0")"
expect_eq "BR-6b …--starter person names the person" "person" \
  "$(rl_starter rlp "echo a person run; : regression-run --starter person --reason why; exit 0")"
expect_eq "BR-6c …a word that names no starter reads as the orchestrator" "orchestrator" \
  "$(rl_starter rlx "echo a stray word; : regression-run --starter someone; exit 0")"
sed -i '' 's/| row one |/| row one · before-card: rl.test.sh |/' "$RL_PLAN"
expect_eq "BR-7 a run whose log ends in a before-card name of the plan names it as its card, for the card's owed checks" "rl.test.sh" \
  "$(rl_starter rlc "echo a declared check; exit 0" card)"

section "§SIGNALS — a launcher started with HUP, INT and QUIT ignored hands what it launches all three at their defaults (wave-39 T14; D17; AC-10.1)"
# A shell started with a signal ignored cannot trap it, and its children inherit that, so the launcher resets HUP, INT
# and QUIT. The command waits on a timed read of an unwritten fifo, which a trapped signal interrupts, so a regression
# fails in 10 s and never hangs.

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

SG_C="$(sg_cmd ctl0)"
sg_drive ctl0 bash -c "$SG_C"
expect_eq "SG-C0 control: a command started with the three ignored and no launcher between sees none of them (the fixture can fail)" "" "$SG_SAW"
SG_C="$(sg_cmd ctl1)"
sg_drive ctl1 perl -e '$SIG{$_} = "DEFAULT" for qw(HUP INT QUIT); exec @ARGV or exit 126' bash -c "$SG_C"
expect_eq "SG-C1 control: …and through a perl reset it sees HUP, INT and QUIT (the signals are delivered)" "$SG_ALL" "$SG_SAW"

SG_C="$(sg_cmd det)"
sg_drive det bash -c "cd '$T1' && exec bash '$BOOKED' --detach --agent wx-T1 --suites sg.test.sh -- \"\$1\"" _ "$SG_C"
expect_eq "SG-1 AC-10.1 booked.sh --detach started with the three ignored: its command sees HUP, INT and QUIT" "$SG_ALL" "$SG_SAW"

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
# A store per case; the machine reads no busy cores, so the room is the whole width.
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
# The stand-in suite prints the door's failing count and exits 1, teed to a log with `rc=` appended.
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

section "§SUITE-RC — a run whose suite failed is recorded failed, whatever its command did after the suite"
# The suites run through a byte copy of the shipped runner, which writes each suite's exit to the progress file the
# shim names; the records are read in the bound plan's tree of §RUNLINE.
RS="$D/rs-run"; rm -rf "$RS"; mkdir -p "$RS/tests/lib" "$RS/payload/scripts/lib"
cp "$REPO/tests/run.sh" "$RS/tests/run.sh"
cp "$REPO/tests/lib/resolve-roots.sh" "$REPO/tests/lib/assert.sh" "$RS/tests/lib/"
cp "$REPO"/payload/scripts/lib/*.sh "$RS/payload/scripts/lib/" 2>/dev/null
RS_ENV="BIONIC_GATE_DIR='$D/rs-gate' BIONIC_GATE_POLL=0.1 BIONIC_PROBE_USED_PCT=10 BIONIC_PROBE_BUSY_CORES=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_TOTAL_MB=8192 BIONIC_PROBE_FREE_PCT=44 BIONIC_PROBE_SWAP_PCT=0 BIONIC_PROBE_LOAD_1M=0.1 BIONIC_PRESSURE_RING='$D/rs-ring' BIONIC_TEST_JOBS_CEILING=2"
rs_suite() {  # <name> <body> — a scratch suite of one section
  printf '#!/bin/bash\nset -uo pipefail\n. "$(dirname "$0")/lib/assert.sh"\nsection "%s"\n%s\nfinish\n' "$1" "$2" > "$RS/tests/$1.test.sh"
}
rs_suite rs-red 'expect_eq "a planted red" "x" "y"'
rs_suite rs-green 'expect_eq "a pass" "x" "x"'
rs_suite rs-kill 'expect_eq "a pass" "x" "x"; kill -KILL $$'
# rs-fork's output holds the shell's own refusal of a process, which the runner counts as never judged; rs-three fails.
rs_suite rs-fork 'echo "tests/rs-fork.test.sh: fork: Resource temporarily unavailable" >&2; exit 1'
rs_suite rs-three 'exit 3'
# The nested runner keeps the scratch gate the suite's scrubbed environment drops.
rs_suite rs-nest "$RS_ENV bash \"\$(dirname \"\$0\")/run.sh\" --only rs-red.test.sh >/dev/null 2>&1; r=\$?
expect_eq \"the nested run is red\" 1 \"\$r\""
printf "cd '%s' && exec env -u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT %s bash tests/run.sh \"\$@\"\n" "$RS" "$RS_ENV" > "$D/rs-go.sh"
expect_true "(fixture) the scratch runner is a byte copy of the shipped one and its suites parse" \
  bash -c 'cmp -s "$1" "$2" && for s in "$3"/rs-*.test.sh; do bash -n "$s" || exit 1; done' _ "$REPO/tests/run.sh" "$RS/tests/run.sh" "$RS/tests"
RS_STAMPS="$(git -C "$RL_T" rev-parse --absolute-git-dir 2>/dev/null)/bionic-stamps"
RS_RC=""; RS_LOG=""
rs_run() {  # <name> <booked args...> — in the bound tree; sets RS_RC to the caller's exit and RS_LOG to the run's log
  local n="$1"; shift
  ( cd "$RL_T" && bash "$BOOKED" --agent wx-T1 "$@" ) > "$D/$n.out" 2> "$D/$n.err"; RS_RC=$?
  RS_LOG="$(sed -n 's/^booked: started .*log=\([^ ]*\).*/\1/p' "$D/$n.out" | head -n 1)"
}
rs_rc_of() { line_field "$1" rc; }
rs_stamp_rc() { rs_rc_of "$(tail -n 1 "$RS_STAMPS" 2>/dev/null)"; }
rs_records() {  # -> "<newest stamp's rc>|<log>.rc|<the run line's rc>" for RS_LOG
  printf '%s|%s|%s' "$(rs_stamp_rc)" "$(cat "${RS_LOG:-$D/none}.rc" 2>/dev/null)" \
    "$(rs_rc_of "$(rl_runs | /usr/bin/grep -F "|log=${RS_LOG#"$RL_WR"/}|" | tail -n 1)")"
}
rs_prog() {  # <suite> -> the exits the run's progress file holds for it, its section lines left out
  awk -F'\t' -v s="$1" '$2 == s && $3 ~ /^[0-9]+$/ { print $3 }' "${RS_LOG:-$D/none}.progress.tsv" 2>/dev/null | tr '\n' ' '
}
RS_GO="bash '$D/rs-go.sh' --only"

rs_run rs-g0 --detach --runner --suites rs-green.test.sh -- "$RS_GO rs-green.test.sh; true"
expect_eq "RS.0 control: a passing suite then true is recorded 0 in the stamp, <log>.rc and the run line" "0|0|0" "$(rs_records)"
expect_eq "RS.0b …the runner wrote the suite's 0 to the run's progress file" "0 " "$(rs_prog rs-green.test.sh)"

rs_run rs-t --detach --runner --suites rs-red.test.sh -- "$RS_GO rs-red.test.sh; true"
expect_eq "RS.1a precondition: the runner wrote the suite's 1 to the run's progress file" "1 " "$(rs_prog rs-red.test.sh)"
expect_eq "RS.1 a failing suite then true is recorded 1 in the stamp, <log>.rc and the run line" "1|1|1" "$(rs_records)"
expect_eq "RS.1b …and its caller exits 1, as the record says" "1" "$RS_RC"

rs_run rs-p --detach --runner --suites rs-red.test.sh -- "$RS_GO rs-red.test.sh 2>&1 | tail -n 1"
expect_eq "RS.2a precondition: the failing suite piped into tail wrote its 1" "1 " "$(rs_prog rs-red.test.sh)"
expect_eq "RS.2 …and the run is recorded 1, not tail's 0" "1|1|1" "$(rs_records)"

rs_run rs-x --detach --runner --suites rs-green.test.sh -- "$RS_GO rs-green.test.sh; exit 3"
expect_eq "RS.3a precondition: the passing suite wrote its 0" "0 " "$(rs_prog rs-green.test.sh)"
expect_eq "RS.3 a passing suite then exit 3 keeps the command's 3" "3|3|3" "$(rs_records)"
expect_eq "RS.3b …at its caller too" "3" "$RS_RC"

rs_run rs-e --detach --runner --suites rs-red.test.sh --expect red -- "$RS_GO rs-red.test.sh; true"
expect_eq "RS.4 a declared red over a failing suite then true exits 0" "0" "$RS_RC"
expect_contains "RS.4b …and says it failed as declared, with the suite's 1" "failed as declared (rc=1" "$(cat "$D/rs-e.err" 2>/dev/null)"
expect_eq "RS.4c …while the records keep the suite's 1" "1|1|1" "$(rs_records)"

rs_run rs-n --detach --runner --suites rs-nest.test.sh -- "$RS_GO rs-nest.test.sh; true"
expect_eq "RS.5a precondition: the suite whose nested run is red passed, its 0 the one line in the progress file" "0 " "$(rs_prog rs-nest.test.sh)"
expect_eq "RS.5b …and the nested run's red reached none of it" "" "$(rs_prog rs-red.test.sh)"
expect_eq "RS.5 …so the run is recorded 0" "0|0|0" "$(rs_records)"

rs_run rs-k --detach --runner --suites rs-kill.test.sh --expect red -- "$RS_GO rs-kill.test.sh; true"
expect_eq "RS.6a precondition: the runner wrote the killed suite's 137" "137 " "$(rs_prog rs-kill.test.sh)"
expect_eq "RS.6 a killed suite then true is recorded 137, no verdict, in each record" "137|137|137" "$(rs_records)"
expect_eq "RS.6b …and a declared red keeps it: the caller exits 137" "137" "$RS_RC"
expect_contains "RS.6c …saying it is a signal and no verdict" "is a signal, no verdict" "$(cat "$D/rs-k.err" 2>/dev/null)"

RS_N="$(wc -l < "$RS_STAMPS" 2>/dev/null | tr -d ' ')"
rs_run rs-f --runner --suites rs-red.test.sh -- "$RS_GO rs-red.test.sh; true"
expect_eq "RS.7a precondition: run in the foreground, the shim wrote one stamp and no run log" "$((RS_N + 1))|" \
  "$(wc -l < "$RS_STAMPS" 2>/dev/null | tr -d ' ')|$RS_LOG"
expect_eq "RS.7 in the foreground a failing suite then true is stamped 1" "1" "$(rs_stamp_rc)"
expect_eq "RS.7b …and exits 1" "1" "$RS_RC"

# A suite the machine refused a process ran and exited 1; the runner judges it never run, exits 0 and names it in the
# not-admitted note, so its 1 is no failure of the run.
rs_run rs-r --detach --runner --suites rs-fork.test.sh -- "$RS_GO rs-fork.test.sh"
expect_eq "RS.8a precondition: the runner wrote the refused suite's own 1 to the run's progress file" "1 " "$(rs_prog rs-fork.test.sh)"
expect_eq "RS.8 a suite refused a process is recorded not run, 75, in the stamp, <log>.rc and the run line" "75|75|75" "$(rs_records)"
expect_eq "RS.8b …and its caller exits 0, an ordinary answer" "0" "$RS_RC"

rs_run rs-r3 --detach --runner --suites rs-fork.test.sh,rs-three.test.sh -- \
  "$RS_GO rs-fork.test.sh; $RS_GO rs-three.test.sh; true"
expect_eq "RS.9a precondition: the progress file holds the refused suite's 1 and the failing suite's 3" "1 |3 " \
  "$(rs_prog rs-fork.test.sh)|$(rs_prog rs-three.test.sh)"
expect_eq "RS.9 a suite not run beside one that failed: the run is recorded with the failure's 3" "3|3|3" "$(rs_records)"

rs_run rs-rf --runner --suites rs-fork.test.sh -- "$RS_GO rs-fork.test.sh"
expect_eq "RS.10 in the foreground a suite refused a process is stamped 75 and its caller exits 0" "75|0" "$(rs_stamp_rc)|$RS_RC"

finish
