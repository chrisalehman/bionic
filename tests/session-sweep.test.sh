#!/bin/bash
# tests/session-sweep.test.sh — hooks/session-poker.sh `sweep`: the verb that deletes what dead sessions left under a
# project's .bionic/tmp. It has its own file because it is the one verb that deletes: its cases want state of several
# sessions planted in a directory plus a live process to be dead against. Hermetic, in a throwaway sandbox git repo under
# $TMPROOT; the only machine-global fact consulted is liveness of a process this suite starts and kills itself. File
# content is minimal on purpose: the verb decides from a filename and a pid, never from a line inside a state file.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/own-pid.sh"

# T5_POKER_UNDER_TEST=/tmp/mutant.sh runs the suite against a mutated copy.
POKER="${T5_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
TMPROOT="$(mktemp -d)"
LIVE_PIDS=""

cleanup() {
  own_end $LIVE_PIDS
  chmod -R u+rwX "$TMPROOT" 2>/dev/null
  rm -rf "$TMPROOT"
}
trap cleanup EXIT

# The loader's registry lane points at nothing, so a run that reached the plugin registry fails visibly instead of
# reading this machine's install.
export BIONIC_PLUGINS_DIR="$TMPROOT/no-plugins"
mkdir -p "$BIONIC_PLUGINS_DIR"

SID_LIVE="1a2b3c4d-1111-4e05-9f21-7d0c5a8e6b44"
SID_DEAD="5e6f7a8b-2222-42d6-b0e8-3c1f2a94d7e0"
SID_DEAD2="9c0d1e2f-3333-4a17-8b55-6e2d9f0a1c33"
SID_SELF="7f8e9d0c-4444-4b28-9a66-1d3c5e7f9b22"


spawn_live_pid() {
# 3600, not 100: the fixture must outlive the suite, not a case; the EXIT trap kills every one.
  sleep 3600 &
  LIVE_PID=$!
  LIVE_PIDS="${LIVE_PIDS} $(own_pid $LIVE_PID)"
}

make_repo() {  # <label> -> repo path
  local r="$TMPROOT/$1"
  mkdir -p "$r/.bionic/tmp"
  ( cd "$r" && git init -q . 2>/dev/null )
  printf '%s' "$r"
}

# A claude-home whose sessions/ names zero or more live sessions, the one input patrol_live_sessions reads. The pid is
# spawned by the caller, never in here: a background job started inside a `$(...)` dies with its subshell.
make_claude_home() {  # <label> <sid> <pid> -> claude-home path
  local h="$TMPROOT/home-$1"
  mkdir -p "$h/sessions"
  jq -nc --arg sid "$2" --argjson pid "$3" --arg cwd "$TMPROOT" \
    '{sessionId:$sid,pid:$pid,cwd:$cwd}' > "$h/sessions/${2}.json"
  printf '%s' "$h"
}

# A claude-home naming one live session, pid and all; sets $CLAUDE_HOME.
live_home() {  # <label> <sid> -> sets $CLAUDE_HOME
  spawn_live_pid
  CLAUDE_HOME="$(make_claude_home "$1" "$2" "$LIVE_PID")"
}

plant_session() {  # <repo> <sid> [class...]
  local r="$1" sid="$2" c; shift 2
  [ $# -gt 0 ] || set -- roster preflight engaged sweeper patrol stop-orders
  for c in "$@"; do
    printf '%s state for %s\n' "$c" "$sid" > "$r/.bionic/tmp/$c-$sid.state"
    [ "$c" = patrol ] \
      && printf 'patrol-armed/v1|session=%s\n' "$sid" > "$r/.bionic/tmp/patrol-$sid.state.armed"
  done
  return 0
}

# The three files under .bionic/tmp that carry no session id, so no id the verb derives can address them.
plant_unkeyed() {  # <repo>
  printf 'context-spend/v1\n' > "$1/.bionic/tmp/context-spend.state"
  printf 'farm-out/v1\n'      > "$1/.bionic/tmp/farm-out.state"
  printf 'stop-check/v1\n'    > "$1/.bionic/tmp/stop-check.state"
}

f_of() {  # <repo> <class> <sid> -> the path of one planted file
  printf '%s/.bionic/tmp/%s-%s.state' "$1" "$2" "$3"
}

# One invocation from inside the repo against a pinned claude-home and session key. Sets $OUT and $RC.
poke() {  # <repo> <claude-home> <session-key|-> [args...]
  local r="$1" h="$2" k="$3"; shift 3
  [ "$k" = "-" ] && k=""
  OUT="$( cd "$r" 2>/dev/null \
          && BIONIC_CLAUDE_HOME="$h" CLAUDE_CODE_SESSION_ID="$k" \
             bash "$POKER" "$@" 2>&1 )"
  RC=$?
}

expect_true "hooks/session-poker.sh exists" test -f "$POKER"

section "1. --report-only lists exactly the dead sessions' files, and writes nothing"

R1="$(make_repo r1)"
live_home 1 "$SID_LIVE"; H1="$CLAUDE_HOME"
plant_session "$R1" "$SID_LIVE"
plant_session "$R1" "$SID_DEAD"
plant_session "$R1" "$SID_DEAD2"
plant_unkeyed "$R1"

poke "$R1" "$H1" "$SID_SELF" sweep --report-only

expect_eq "1.1 a report over dead state completes (exit 0)" "0" "$RC"
expect_contains "1.2 the first dead session is named dead"  "$SID_DEAD — dead"  "$OUT"
expect_contains "1.3 the second dead session is named dead" "$SID_DEAD2 — dead" "$OUT"
expect_contains "1.4 the live session is named live, and kept" "$SID_LIVE — live, kept" "$OUT"

expect_contains "1.5 a dead session's roster file is listed"    "$(f_of "$R1" roster "$SID_DEAD")"    "$OUT"
expect_contains "1.6 …its preflight file is listed"             "$(f_of "$R1" preflight "$SID_DEAD")" "$OUT"
expect_contains "1.7 …its engaged file is listed"               "$(f_of "$R1" engaged "$SID_DEAD")"   "$OUT"
expect_contains "1.8 …its sweeper file is listed"               "$(f_of "$R1" sweeper "$SID_DEAD")"   "$OUT"
expect_contains "1.9 …its patrol stamp is listed"               "$(f_of "$R1" patrol "$SID_DEAD")"    "$OUT"
expect_contains "1.10 …and the stamp's .armed sibling is listed" "$(f_of "$R1" patrol "$SID_DEAD").armed" "$OUT"
expect_contains "1.10b …and its stop-orders file is listed (AC-6.2)" "$(f_of "$R1" stop-orders "$SID_DEAD")" "$OUT"

expect_absent "1.11 the live session's roster file is not listed"    "$(f_of "$R1" roster "$SID_LIVE")"    "$OUT"
expect_absent "1.12 the live session's preflight file is not listed" "$(f_of "$R1" preflight "$SID_LIVE")" "$OUT"
expect_absent "1.13 context-spend.state is not listed" "$R1/.bionic/tmp/context-spend.state" "$OUT"
expect_absent "1.14 farm-out.state is not listed"      "$R1/.bionic/tmp/farm-out.state"      "$OUT"
expect_absent "1.15 stop-check.state is not listed"    "$R1/.bionic/tmp/stop-check.state"    "$OUT"

expect_contains "1.16 the machine line reports the mode" "|mode=report-only|" "$OUT"
expect_contains "1.17 …and counts two dead sessions against one live" "|dead=2|live=1|" "$OUT"
expect_contains "1.18 …and removed nothing" "|removed=0|" "$OUT"
expect_contains "1.19 the tail says nothing was written" "nothing was written" "$OUT"

# A report writes nothing: every planted file, the dead ones included, is still on disk.
expect_true "1.20 a dead session's roster survives a report" test -f "$(f_of "$R1" roster "$SID_DEAD")"
expect_true "1.21 …its patrol .armed sibling survives too"   test -f "$(f_of "$R1" patrol "$SID_DEAD").armed"
expect_true "1.22 the second dead session's files survive"   test -f "$(f_of "$R1" sweeper "$SID_DEAD2")"
expect_true "1.23 the live session's files survive"          test -f "$(f_of "$R1" roster "$SID_LIVE")"
expect_true "1.24 context-spend.state survives"              test -f "$R1/.bionic/tmp/context-spend.state"

section "2. sweep removes the dead sessions' files and leaves everything else"

R2="$(make_repo r2)"
live_home 2 "$SID_LIVE"; H2="$CLAUDE_HOME"
plant_session "$R2" "$SID_LIVE"
plant_session "$R2" "$SID_DEAD"
plant_session "$R2" "$SID_DEAD2"
plant_unkeyed "$R2"

poke "$R2" "$H2" "$SID_SELF" sweep

expect_eq "2.1 a sweep over dead state completes (exit 0)" "0" "$RC"
expect_contains "2.2 the machine line reports the mode"    "|mode=sweep|" "$OUT"
expect_contains "2.3 …and removes fourteen files"           "|files=14|removed=14|" "$OUT"
expect_contains "2.4 the tail counts what it swept and what it kept" \
  "swept 14 file(s) across 2 dead session(s); 1 live session(s) kept." "$OUT"

expect_false "2.5 the first dead session's roster is gone"    test -e "$(f_of "$R2" roster "$SID_DEAD")"
expect_false "2.6 …its preflight is gone"                     test -e "$(f_of "$R2" preflight "$SID_DEAD")"
expect_false "2.7 …its engaged marker is gone"                test -e "$(f_of "$R2" engaged "$SID_DEAD")"
expect_false "2.8 …its ack ledger is gone"                    test -e "$(f_of "$R2" sweeper "$SID_DEAD")"
expect_false "2.9 …its patrol stamp is gone"                  test -e "$(f_of "$R2" patrol "$SID_DEAD")"
expect_false "2.10 …and the stamp's .armed sibling is gone"   test -e "$(f_of "$R2" patrol "$SID_DEAD").armed"
expect_false "2.10b …its stop-orders file is gone (AC-6.2)"   test -e "$(f_of "$R2" stop-orders "$SID_DEAD")"
expect_false "2.11 the second dead session's roster is gone"  test -e "$(f_of "$R2" roster "$SID_DEAD2")"
expect_false "2.12 …and its patrol .armed sibling is gone"    test -e "$(f_of "$R2" patrol "$SID_DEAD2").armed"

# Each negative above has its positive here: the same walk that removed fourteen files left ten alone.
expect_true "2.13 the live session's roster survives"    test -f "$(f_of "$R2" roster "$SID_LIVE")"
expect_true "2.14 …its preflight survives"              test -f "$(f_of "$R2" preflight "$SID_LIVE")"
expect_true "2.15 …its engaged marker survives"         test -f "$(f_of "$R2" engaged "$SID_LIVE")"
expect_true "2.16 …its ack ledger survives"             test -f "$(f_of "$R2" sweeper "$SID_LIVE")"
expect_true "2.17 …its patrol stamp survives"           test -f "$(f_of "$R2" patrol "$SID_LIVE")"
expect_true "2.18 …and the stamp's .armed sibling survives" test -f "$(f_of "$R2" patrol "$SID_LIVE").armed"
expect_true "2.18b …and its stop-orders file survives (AC-6.2)" test -f "$(f_of "$R2" stop-orders "$SID_LIVE")"
expect_true "2.19 context-spend.state survives"         test -f "$R2/.bionic/tmp/context-spend.state"
expect_true "2.20 farm-out.state survives"              test -f "$R2/.bionic/tmp/farm-out.state"
expect_true "2.21 stop-check.state survives"            test -f "$R2/.bionic/tmp/stop-check.state"

# After the sweep a re-run has nothing left it may remove.
poke "$R2" "$H2" "$SID_SELF" sweep
expect_eq "2.22 a second sweep finds only live state (exit 1)" "1" "$RC"
expect_contains "2.23 …and says so" "nothing swept" "$OUT"
expect_true "2.24 …having removed nothing on the second pass" test -f "$(f_of "$R2" roster "$SID_LIVE")"

section "3. a live session is refused: non-zero, nothing deleted, and it says why"

R3="$(make_repo r3)"
live_home 3 "$SID_LIVE"; H3="$CLAUDE_HOME"
plant_session "$R3" "$SID_LIVE"
plant_unkeyed "$R3"

poke "$R3" "$H3" "$SID_SELF" sweep

expect_eq "3.1 a live-only sweep exits non-zero" "1" "$RC"
expect_contains "3.2 …refusing out loud"        "REFUSED — nothing swept" "$OUT"
expect_contains "3.3 …naming liveness as the reason" "are LIVE" "$OUT"
expect_contains "3.4 …and naming the session it kept" "$SID_LIVE — live, kept" "$OUT"
expect_contains "3.5 the machine line counts one live session and no dead one" "|dead=0|live=1|" "$OUT"
expect_true "3.6 the live session's roster is untouched"   test -f "$(f_of "$R3" roster "$SID_LIVE")"
expect_true "3.7 …its patrol stamp is untouched"           test -f "$(f_of "$R3" patrol "$SID_LIVE")"
expect_true "3.8 …and its .armed sibling is untouched"     test -f "$(f_of "$R3" patrol "$SID_LIVE").armed"

# --report-only changes what is written, never what is decided.
poke "$R3" "$H3" "$SID_SELF" sweep --report-only
expect_eq "3.9 --report-only over live-only state refuses the same way" "1" "$RC"
expect_contains "3.10 …with the same reason" "REFUSED — nothing swept" "$OUT"

# The current session is live by construction even when the claude-home says nothing: this arm holds when jq is missing
# or ~/.claude/sessions is unreadable.
R3B="$(make_repo r3b)"
H3B="$TMPROOT/home-empty"; mkdir -p "$H3B"
plant_session "$R3B" "$SID_SELF"
plant_session "$R3B" "$SID_DEAD"

poke "$R3B" "$H3B" "$SID_SELF" sweep
expect_eq "3.11 a sweep beside the caller's own state completes (exit 0)" "0" "$RC"
expect_true "3.12 the caller's own roster is never swept"  test -f "$(f_of "$R3B" roster "$SID_SELF")"
expect_true "3.13 …nor its own patrol stamp"               test -f "$(f_of "$R3B" patrol "$SID_SELF")"
expect_contains "3.14 …and it is named live, kept"         "$SID_SELF — live, kept" "$OUT"
expect_false "3.15 while the dead session beside it is swept" test -e "$(f_of "$R3B" roster "$SID_DEAD")"

section "4. a symlink at a target path is refused, not followed"
# A link is not a file the script wrote, so it is neither followed nor unlinked; the decoy lives outside .bionic/tmp so
# "not followed" is a claim about a file a link could reach.

R4="$(make_repo r4)"
live_home 4 "$SID_LIVE"; H4="$CLAUDE_HOME"
plant_session "$R4" "$SID_DEAD"
plant_session "$R4" "$SID_LIVE"
DECOY="$TMPROOT/decoy-outside-tmp.txt"
printf 'a file the sweep must never reach\n' > "$DECOY"
rm -f "$(f_of "$R4" roster "$SID_DEAD")"
ln -sf "$DECOY" "$(f_of "$R4" roster "$SID_DEAD")"

poke "$R4" "$H4" "$SID_SELF" sweep

expect_eq "4.1 a sweep carrying a symlinked target still completes (exit 0)" "0" "$RC"
expect_true  "4.2 the decoy outside .bionic/tmp is not followed"  test -f "$DECOY"
expect_true  "4.3 the symlink itself is left in place, not unlinked" test -L "$(f_of "$R4" roster "$SID_DEAD")"
expect_contains "4.4 …and the refusal is reported" "refused (symlink" "$OUT"
# The machine line ends at `refused=` with no trailing delimiter, so the needle stops there too.
expect_contains "4.5 the machine line counts one refusal" "|refused=1" "$OUT"
# Paired positive: the same session's real files went, so the refusal is about the link.
expect_false "4.6 the same dead session's real preflight file is still swept" \
  test -e "$(f_of "$R4" preflight "$SID_DEAD")"
expect_false "4.7 …and its real patrol stamp too" test -e "$(f_of "$R4" patrol "$SID_DEAD")"

R4B="$(make_repo r4b)"
live_home 4b "$SID_LIVE"; H4B="$CLAUDE_HOME"
plant_session "$R4B" "$SID_DEAD"
rm -f "$(f_of "$R4B" roster "$SID_DEAD")"
ln -sf "$DECOY" "$(f_of "$R4B" roster "$SID_DEAD")"
poke "$R4B" "$H4B" "$SID_SELF" sweep --report-only
expect_contains "4.8 a report names the link as refused, not as a file to delete" \
  "refused (symlink" "$OUT"
expect_true "4.9 …and the decoy is still there afterwards" test -f "$DECOY"

# A .bionic/tmp that is itself a link is refused before the walk, because a delete is a write.
R4C="$(make_repo r4c)"
rm -rf "$R4C/.bionic/tmp"
mkdir -p "$TMPROOT/elsewhere-tmp"
printf 'not ours\n' > "$TMPROOT/elsewhere-tmp/roster-$SID_DEAD.state"
ln -sf "$TMPROOT/elsewhere-tmp" "$R4C/.bionic/tmp"
poke "$R4C" "$H4B" "$SID_SELF" sweep
expect_eq "4.10 a symlinked .bionic/tmp is refused outright (exit 2)" "2" "$RC"
expect_true "4.11 …and the aimed-at file is untouched" \
  test -f "$TMPROOT/elsewhere-tmp/roster-$SID_DEAD.state"

section "5. every session-keyed class, and only those"
# The six classes are the verb's whole reach: a session that left only one is swept for that one.

R5="$(make_repo r5)"
live_home 5 "$SID_LIVE"; H5="$CLAUDE_HOME"
plant_session "$R5" "$SID_DEAD" roster
plant_session "$R5" "$SID_DEAD2" engaged
plant_unkeyed "$R5"

poke "$R5" "$H5" "$SID_SELF" sweep
expect_eq "5.1 a sweep over one-class sessions completes (exit 0)" "0" "$RC"
expect_false "5.2 a session with only a roster is swept"  test -e "$(f_of "$R5" roster "$SID_DEAD")"
expect_false "5.3 a session with only an engaged marker is swept" test -e "$(f_of "$R5" engaged "$SID_DEAD2")"
expect_contains "5.4 both are counted dead" "|dead=2|" "$OUT"
expect_true "5.5 the unkeyed files are still untouched" test -f "$R5/.bionic/tmp/farm-out.state"

# An empty directory is not a refusal: nothing keyed to a session means nothing is kept from anyone.
R5B="$(make_repo r5b)"
plant_unkeyed "$R5B"
poke "$R5B" "$H5" "$SID_SELF" sweep
expect_eq "5.6 a tmp holding only unkeyed files sweeps nothing, and says so (exit 0)" "0" "$RC"
expect_contains "5.7 …naming what it looked for" "no session-keyed state" "$OUT"
expect_true "5.8 …with the unkeyed files still on disk" test -f "$R5B/.bionic/tmp/context-spend.state"

R5C="$(make_repo r5c)"
rm -rf "$R5C/.bionic/tmp"
poke "$R5C" "$H5" "$SID_SELF" sweep
expect_eq "5.9 a project with no .bionic/tmp sweeps nothing (exit 0)" "0" "$RC"
expect_contains "5.10 …and says which directory it did not find" "no .bionic/tmp" "$OUT"

# A dead session's order queue is `<class>-<sid>.state` like every other class.
R5D="$(make_repo r5d)"
live_home 5d "$SID_LIVE"; H5D="$CLAUDE_HOME"
plant_session "$R5D" "$SID_LIVE" stop-orders
plant_session "$R5D" "$SID_DEAD" stop-orders

poke "$R5D" "$H5D" "$SID_SELF" sweep
expect_eq "5.11 a sweep over a stop-orders-only session completes (exit 0)" "0" "$RC"
expect_false "5.12 a dead session's stop-orders state is swept" \
  test -e "$(f_of "$R5D" stop-orders "$SID_DEAD")"
expect_true "5.13 …and a live session's stop-orders state is kept" \
  test -f "$(f_of "$R5D" stop-orders "$SID_LIVE")"

# `tick-digest-<sid>.state` is named off the `patrol-` prefix on purpose: `patrol-*.state` is the stamp glob.
R5E="$(make_repo r5e)"
live_home 5e "$SID_LIVE"; H5E="$CLAUDE_HOME"
plant_session "$R5E" "$SID_LIVE" tick-digest
plant_session "$R5E" "$SID_DEAD" tick-digest
poke "$R5E" "$H5E" "$SID_SELF" sweep
expect_eq "5.14 a sweep over a tick-digest-only session completes (exit 0)" "0" "$RC"
expect_false "5.15 a dead session's tick digest is swept" \
  test -e "$(f_of "$R5E" tick-digest "$SID_DEAD")"
expect_true "5.16 …and a live session's tick digest is kept" \
  test -f "$(f_of "$R5E" tick-digest "$SID_LIVE")"

R5F="$(make_repo r5f)"
live_home 5f "$SID_LIVE"; H5F="$CLAUDE_HOME"
plant_session "$R5F" "$SID_LIVE" workspaces gate duty stop-said
plant_session "$R5F" "$SID_DEAD" workspaces gate duty stop-said
poke "$R5F" "$H5F" "$SID_SELF" sweep
expect_eq "5.17 a sweep over a workspaces-and-gate-only session completes (exit 0)" "0" "$RC"
expect_contains "5.18 …and counts the session that holds only those two files dead" "|dead=1|" "$OUT"
for c in workspaces gate duty stop-said; do
  expect_false "5.19 ($c) a dead session's $c state is swept" \
    test -e "$(f_of "$R5F" "$c" "$SID_DEAD")"
  expect_true "5.20 ($c) …and a live session's $c state is kept" \
    test -f "$(f_of "$R5F" "$c" "$SID_LIVE")"
done

# `tick-run-<sid>.state` (hooks/poker/tick.sh): a dead session's copy is removed, a live one's kept.
R5T="$(make_repo r5t)"
live_home 5t "$SID_LIVE"; H5T="$CLAUDE_HOME"
plant_session "$R5T" "$SID_LIVE" tick-run
plant_session "$R5T" "$SID_DEAD" tick-run
poke "$R5T" "$H5T" "$SID_SELF" sweep
expect_contains "5.20t a sweep over a tick-run-only session counts it dead" "|dead=1|" "$OUT"
expect_false "5.20u a dead session's tick-run record is swept" test -e "$(f_of "$R5T" tick-run "$SID_DEAD")"
expect_true "5.20v …and a live session's is kept" test -f "$(f_of "$R5T" tick-run "$SID_LIVE")"

# `watch-<sid>.state` (hooks/watch.sh): likewise.
R5W="$(make_repo r5w)"
live_home 5w "$SID_LIVE"; H5W="$CLAUDE_HOME"
plant_session "$R5W" "$SID_LIVE" watch
plant_session "$R5W" "$SID_DEAD" watch
poke "$R5W" "$H5W" "$SID_SELF" sweep
expect_contains "5.20w a sweep over a watch-only session counts it dead" "|dead=1|" "$OUT"
expect_false "5.20x a dead session's watch record is swept" test -e "$(f_of "$R5W" watch "$SID_DEAD")"
expect_true "5.20y …and a live session's is kept" test -f "$(f_of "$R5W" watch "$SID_LIVE")"

R5G="$(make_repo r5g)"
live_home 5g "$SID_LIVE"; H5G="$CLAUDE_HOME"
plant_session "$R5G" "$SID_DEAD" roster
for _ck in a1b2c3 a9.x; do
  printf '1767225600\n' > "$R5G/.bionic/tmp/start-clock-$SID_DEAD.$_ck.state"
  printf '1767225600\n' > "$R5G/.bionic/tmp/start-clock-$SID_LIVE.$_ck.state"
done
plant_session "$R5G" "$SID_DEAD2" roster
printf '1767225600\n' > "$R5G/.bionic/tmp/start-clock-$SID_DEAD2.only.state"
rm -f "$(f_of "$R5G" roster "$SID_DEAD2")"
mkdir "$R5G/.bionic/tmp/start-clock-$SID_DEAD.adir.state"
ln -s "$TMPROOT/decoy-outside-tmp.txt" "$R5G/.bionic/tmp/start-clock-$SID_DEAD.alink.state"
poke "$R5G" "$H5G" "$SID_SELF" sweep
expect_eq "5.21 a sweep over sessions holding clock files completes (exit 0)" "0" "$RC"
expect_false "5.22 a dead session's clock files are swept with its other state" \
  test -e "$R5G/.bionic/tmp/start-clock-$SID_DEAD.a1b2c3.state"
expect_false "5.23 …its clock file whose agent id holds a dot too" test -e "$R5G/.bionic/tmp/start-clock-$SID_DEAD.a9.x.state"
expect_false "5.24 …and its roster beside them" test -e "$(f_of "$R5G" roster "$SID_DEAD")"
expect_false "5.25 a dead session holding only a clock file is swept" test -e "$R5G/.bionic/tmp/start-clock-$SID_DEAD2.only.state"
expect_contains "5.26 …and both are counted dead, nothing refused" "|dead=2|" "$OUT"
expect_true "5.27 a live session's clock files are kept" test -f "$R5G/.bionic/tmp/start-clock-$SID_LIVE.a1b2c3.state"
expect_true "5.28 a directory named like a clock file is left alone" test -d "$R5G/.bionic/tmp/start-clock-$SID_DEAD.adir.state"
expect_true "5.29 …and so is a link, not followed" test -L "$R5G/.bionic/tmp/start-clock-$SID_DEAD.alink.state"
expect_absent "5.30 …and neither is counted a refusal" "refused (symlink" "$OUT"

section "6. the surface: one verb, one flag, no operand, no engagement gate"

R6="$(make_repo r6)"
live_home 6 "$SID_LIVE"; H6="$CLAUDE_HOME"
plant_session "$R6" "$SID_DEAD"

poke "$R6" "$H6" "$SID_SELF" sweep --bogus
expect_eq "6.1 an unknown flag is a usage error (exit 2)" "2" "$RC"
expect_contains "6.2 …naming the flag it did not know" "unknown flag for sweep" "$OUT"
expect_true "6.3 …having deleted nothing" test -f "$(f_of "$R6" roster "$SID_DEAD")"

poke "$R6" "$H6" "$SID_SELF" sweep "$SID_DEAD"
expect_eq "6.4 a session id operand is refused (exit 2)" "2" "$RC"
expect_true "6.5 …having deleted nothing" test -f "$(f_of "$R6" roster "$SID_DEAD")"

poke "$R6" "$H6" "$SID_SELF" sweep --report-only --report-only
expect_eq "6.6 a repeated flag is a usage error (exit 2)" "2" "$RC"
expect_contains "6.7 …saying the verb takes at most one flag" "at most one flag" "$OUT"

poke "$R6" "$H6" "$SID_SELF" nosuchverb
expect_contains "6.8 the usage block offers sweep beside the other verbs" \
  "session-poker.sh sweep" "$OUT"
expect_contains "6.9 …and offers its one flag" "sweep --report-only" "$OUT"

# Not engagement-gated: no `engaged-<sid>.state` exists for the caller (the verb removes that marker), so a sweep that
# behaved like `tick` would answer NOT-ENGAGED.
R6B="$(make_repo r6b)"
plant_session "$R6B" "$SID_DEAD"
poke "$R6B" "$H6" "$SID_SELF" sweep
expect_absent "6.10 a sweep never answers NOT-ENGAGED" "NOT-ENGAGED" "$OUT"
expect_false "6.11 …it sweeps for an unengaged caller" test -e "$(f_of "$R6B" roster "$SID_DEAD")"

# The verb works without a session key: it answers for the directory, not a session.
R6C="$(make_repo r6c)"
plant_session "$R6C" "$SID_DEAD"
poke "$R6C" "$H6" "-" sweep
expect_eq "6.12 a sweep with no session key completes (exit 0)" "0" "$RC"
expect_false "6.13 …and sweeps the dead session" test -e "$(f_of "$R6C" roster "$SID_DEAD")"
expect_contains "6.14 …reporting no session of its own" "|session=none|" "$OUT"

section "7a. AC-R2.1 — a dead session, aged past the interval, is fully swept"

# No wrap.sh / PPID dance: the session's own liveness is CLAUDE_CODE_SESSION_ID alone, passed to `patrol_dead_sessions`
# as an also-live id, so only the other sessions under test need `live_home`'s pid files.
HOOK_SESSION_START="${BIONIC_HOOKS_DIR}/session-start.sh"

CUR_SELF="$SID_SELF"

ss_make_project() {  # <label> [poker-interval, default 1s] -> project dir
  local r="$TMPROOT/$1" interval="${2:-1s}"
  mkdir -p "$r/.bionic/tmp"
  ( cd "$r" && git init -q . 2>/dev/null )
  printf 'poker-interval: %s\n' "$interval" > "$r/.bionic/config.yaml"
  printf '%s' "$r"
}

# Portable across BSD and GNU `date`; nothing sleeps.
ss_backdate() {  # <file> <seconds ago>
  local ts
  ts="$(date -v-"$2"S +%Y%m%d%H%M.%S 2>/dev/null || date -d "-$2 seconds" +%Y%m%d%H%M.%S)"
  touch -t "$ts" "$1"
}

ss_drive_start() {  # <hook path> <repo> <claude-home> <cur sid> [extra env NAME=VALUE ...]
  local hook="$1" r="$2" h="$3" cur="$4"; shift 4
  OUT="$( cd "$r" \
          && printf '{"session_id":"%s","cwd":"%s","source":"startup"}' "$cur" "$r" \
          | env "$@" CLAUDE_CODE_SESSION_ID="$cur" BIONIC_CLAUDE_HOME="$h" \
                BIONIC_PLUGINS_DIR="$TMPROOT/no-plugins" \
                bash "$hook" 2>&1 )"
  RC=$?
}

R7A="$(ss_make_project r7a 1s)"
H7A="$TMPROOT/home-r7a"; mkdir -p "$H7A/sessions"
plant_session "$R7A" "$SID_DEAD"
for f7a in "$R7A/.bionic/tmp/"*"-$SID_DEAD.state"*; do ss_backdate "$f7a" 5; done

ss_drive_start "$HOOK_SESSION_START" "$R7A" "$H7A" "$CUR_SELF"
expect_eq "7a.1 session-start still exits 0" "0" "$RC"
expect_false "7a.2 …its roster is gone"    test -e "$(f_of "$R7A" roster "$SID_DEAD")"
expect_false "7a.3 …its preflight is gone" test -e "$(f_of "$R7A" preflight "$SID_DEAD")"
expect_false "7a.4 …its engaged marker is gone" test -e "$(f_of "$R7A" engaged "$SID_DEAD")"
expect_false "7a.5 …its sweeper ledger is gone"  test -e "$(f_of "$R7A" sweeper "$SID_DEAD")"
expect_false "7a.6 …its patrol stamp is gone"    test -e "$(f_of "$R7A" patrol "$SID_DEAD")"
expect_false "7a.7 …and no sweep-failure marker was left behind" \
  test -e "$R7A/.bionic/tmp/sweep-failed.state"

section "7c. AC-R2.3 — files younger than one Patrol interval survive, even though the session is dead"

R7C="$(ss_make_project r7c 3600s)"
H7C="$TMPROOT/home-r7c"; mkdir -p "$H7C/sessions"
plant_session "$R7C" "$SID_DEAD"

ss_drive_start "$HOOK_SESSION_START" "$R7C" "$H7C" "$CUR_SELF"
expect_eq "7c.1 session-start exits 0" "0" "$RC"
expect_true "7c.2 a fresh dead session's roster survives (deferred, not swept)" \
  test -f "$(f_of "$R7C" roster "$SID_DEAD")"
expect_true "7c.3 …its preflight survives too"           test -f "$(f_of "$R7C" preflight "$SID_DEAD")"
expect_true "7c.4 …its patrol stamp survives too"        test -f "$(f_of "$R7C" patrol "$SID_DEAD")"
expect_false "7c.5 …and no sweep-failure marker either — nothing FAILED, it was deferred" \
  test -e "$R7C/.bionic/tmp/sweep-failed.state"

R7C2="$(ss_make_project r7c2 1s)"
H7C2="$TMPROOT/home-r7c2"; mkdir -p "$H7C2/sessions"
plant_session "$R7C2" "$SID_DEAD"
for f7c2 in "$R7C2/.bionic/tmp/"*"-$SID_DEAD.state"*; do ss_backdate "$f7c2" 5; done
ss_drive_start "$HOOK_SESSION_START" "$R7C2" "$H7C2" "$CUR_SELF"
expect_false "7c.6 …the paired positive: aged past a SHORT interval, it IS swept" \
  test -e "$(f_of "$R7C2" roster "$SID_DEAD")"

section "7d. the failure path — a marker is written, one line prints, and it clears on the next success"

# A stubbed hook tree makes `sweep` answer something other than 0 or 1 deterministically (its own rc=2 causes are too
# machine-fragile to plant); every other verb the hook calls, `interval`, gets a real trivial answer.
ss_plant_hook_tree() {  # <root> <sweep-exit-code|"hang"> -> echoes <root>/hooks
  local root="$1" mode="$2" lib_src
  lib_src="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
  [ -d "$lib_src" ] || lib_src="${BIONIC_HOOKS_DIR}/../scripts/lib"
  mkdir -p "$root/hooks" "$root/scripts/lib"
  cp "$HOOK_SESSION_START" "$root/hooks/session-start.sh"
  cp "$lib_src"/*.sh "$root/scripts/lib/" 2>/dev/null
  {
    printf '#!/bin/bash\ncase "$1" in\n'
    printf '  interval) echo 1; exit 0 ;;\n'
    if [ "$mode" = hang ]; then
      printf '  sweep) echo asked > "$0.log"; sleep 999; echo ended >> "$0.log" ;;\n'
    else
      printf '  sweep) exit %s ;;\n' "$mode"
    fi
    printf '  *) exit 0 ;;\nesac\n'
  } > "$root/hooks/session-poker.sh"
  chmod +x "$root/hooks/session-poker.sh"
  printf '%s' "$root/hooks"
}

R7D="$(ss_make_project r7d 1s)"
H7D="$TMPROOT/home-r7d"; mkdir -p "$H7D/sessions"
plant_session "$R7D" "$SID_DEAD" roster
ss_backdate "$(f_of "$R7D" roster "$SID_DEAD")" 5
HOOKS_R7D="$(ss_plant_hook_tree "$TMPROOT/tree-r7d" 2)"

ss_drive_start "$HOOKS_R7D/session-start.sh" "$R7D" "$H7D" "$CUR_SELF"
expect_eq "7d.1 session-start still exits 0 — a sweep failure never blocks a start" "0" "$RC"
expect_contains "7d.2 the one line names the failure and the rc" \
  "automatic dead-session sweep failed (rc=2)" "$OUT"
D7D_HITS="$(printf '%s\n' "$OUT" | grep -c 'automatic dead-session sweep failed')"
expect_eq "7d.3 …exactly once" "1" "$D7D_HITS"
expect_true "7d.4 a marker is left under .bionic/tmp" test -f "$R7D/.bionic/tmp/sweep-failed.state"
expect_contains "7d.5 …carrying the schema and the rc" "sweep-failed/v1" \
  "$(cat "$R7D/.bionic/tmp/sweep-failed.state")"
expect_contains "7d.6 …the rc field itself" "rc=2" "$(cat "$R7D/.bionic/tmp/sweep-failed.state")"

R7E="$(ss_make_project r7e 1s)"
H7E="$TMPROOT/home-r7e"; mkdir -p "$H7E/sessions"
plant_session "$R7E" "$SID_DEAD" roster
ss_backdate "$(f_of "$R7E" roster "$SID_DEAD")" 5
HOOKS_R7E="$(ss_plant_hook_tree "$TMPROOT/tree-r7e" hang)"

ss_drive_start "$HOOKS_R7E/session-start.sh" "$R7E" "$H7E" "$CUR_SELF" BIONIC_SWEEP_BOUND_SECONDS=2
expect_eq "7e.1 session-start exits 0 even after killing a hung sweep" "0" "$RC"
expect_eq "7e.2 the bound actually bound it — the sweep began and never reached its own end" "asked" \
  "$(xargs < "$HOOKS_R7E/session-poker.sh.log")"
expect_contains "7e.3 the failure line prints (a bounded timeout counts as a failure)" \
  "automatic dead-session sweep failed (rc=124)" "$OUT"
expect_true "7e.4 a marker is left" test -f "$R7E/.bionic/tmp/sweep-failed.state"

R7F="$(ss_make_project r7f 1s)"
H7F="$TMPROOT/home-r7f"; mkdir -p "$H7F/sessions"
printf 'sweep-failed/v1|at=2026-01-01T00:00:00Z|rc=2\n' > "$R7F/.bionic/tmp/sweep-failed.state"
ss_drive_start "$HOOK_SESSION_START" "$R7F" "$H7F" "$CUR_SELF"
expect_eq "7f.1 session-start exits 0" "0" "$RC"
expect_false "7f.2 a stale failure marker is cleared the next time sweeping works" \
  test -e "$R7F/.bionic/tmp/sweep-failed.state"
expect_no_match "7f.3 …and nothing about a failure prints" \
  "*automatic dead-session sweep failed*" "$OUT"

section "7g. the age gate's COST: one stat call for the whole gate, not one per file"
# The gate's cost is bounded in process counts, not a clock (a wall clock beside sibling agents measures the machine):
# 400 dead sessions with one `stat` per state file would outlast the hook's 10-second timeout, which
# BIONIC_SWEEP_BOUND_SECONDS shares, so the internal guard could never fire first. A PATH shim counts every `stat` the
# hook runs and execs the real one.

SS_SHIM="$TMPROOT/shim"; mkdir -p "$SS_SHIM"
SS_STAT_LOG="$TMPROOT/stat-calls.log"
SS_REAL_STAT="$(command -v stat)"
{
  printf '#!/bin/bash\n'
  printf 'printf "x\\n" >> "%s"\n' "$SS_STAT_LOG"
  printf 'exec "%s" "$@"\n' "$SS_REAL_STAT"
} > "$SS_SHIM/stat"
chmod +x "$SS_SHIM/stat"

ss_plant_dead_many() {  # <repo> <n> [class...]
  local r="$1" n="$2" i=0 sid; shift 2
  while [ "$i" -lt "$n" ]; do
    sid="$(printf 'dead-%04d-aaaa-bbbb-cccccccccccc' "$i")"
    plant_session "$r" "$sid" "$@"
    i=$(( i + 1 ))
  done
  for f in "$r/.bionic/tmp/"*.state "$r/.bionic/tmp/"*.armed; do
    [ -e "$f" ] && ss_backdate "$f" 60
  done
  return 0
}

R7G="$(ss_make_project r7g 1s)"
H7G="$TMPROOT/home-r7g"; mkdir -p "$H7G/sessions"
ss_plant_dead_many "$R7G" 60 roster preflight engaged sweeper patrol
SS_FILE_COUNT="$(ls "$R7G/.bionic/tmp/" | wc -l | tr -d ' ')"
SS_STAMPS="$(ls "$R7G/.bionic/tmp/"patrol-*.state 2>/dev/null | wc -l | tr -d ' ')"
expect_true "7g.0 the fixture really does carry hundreds of dead-session files" \
  test "$SS_FILE_COUNT" -ge 300

: > "$SS_STAT_LOG"
# The bound here is a hang-catcher: a small one would kill the sweep and leave `rc=124` (the bound's own code) in
# `sweep-failed.state`; the hang path has its own arm at 7e. The `stat` counts are unaffected: the gate runs before the sweep.
ss_drive_start "$HOOK_SESSION_START" "$R7G" "$H7G" "$CUR_SELF" \
  "PATH=$SS_SHIM:$PATH" BIONIC_SWEEP_BOUND_SECONDS=120
SS_STATS="$(wc -l < "$SS_STAT_LOG" | tr -d ' ')"

expect_eq "7g.1 session-start still exits 0" "0" "$RC"

# The budget is one `stat` per patrol stamp plus a handful: the predecessor-stamp loop reads one mtime per
# `patrol-*.state` (60 here); everything above that was the age gate spending one process per state file (360).
expect_true "7g.2 the gate spends no stat per state file: $SS_STATS calls over $SS_FILE_COUNT files, against $SS_STAMPS pre-existing stamp reads" \
  test "$SS_STATS" -le "$(( SS_STAMPS + 5 ))"

# Same sessions, fewer files each: `roster patrol` gives two classes instead of five, so the stamp count is identical
# and only the number of files the gate visits differs (~180 processes for a per-file gate).
R7G2="$(ss_make_project r7g2 1s)"
H7G2="$TMPROOT/home-r7g2"; mkdir -p "$H7G2/sessions"
ss_plant_dead_many "$R7G2" 60 roster patrol
SS_FILE_COUNT2="$(ls "$R7G2/.bionic/tmp/" | wc -l | tr -d ' ')"
SS_STAMPS2="$(ls "$R7G2/.bionic/tmp/"patrol-*.state 2>/dev/null | wc -l | tr -d ' ')"
: > "$SS_STAT_LOG"
ss_drive_start "$HOOK_SESSION_START" "$R7G2" "$H7G2" "$CUR_SELF" \
  "PATH=$SS_SHIM:$PATH" BIONIC_SWEEP_BOUND_SECONDS=120
SS_STATS2="$(wc -l < "$SS_STAT_LOG" | tr -d ' ')"

expect_eq "7g.2a the control fixture has the same stamp count, so only the file count differs" \
  "$SS_STAMPS" "$SS_STAMPS2"
expect_true "7g.2b …and the gate costs the same on $SS_FILE_COUNT files as on $SS_FILE_COUNT2 ($SS_STATS vs $SS_STATS2 stat calls)" \
  test "$(( SS_STATS - SS_STATS2 ))" -le 5

expect_false "7g.4 …and no sweep-failure marker: the bounded sweep ran to the end, it was not killed" \
  test -e "$R7G/.bionic/tmp/sweep-failed.state"
expect_false "7g.5 …and the dead residue is actually gone, so the gate still OPENED" \
  test -e "$(f_of "$R7G" roster "dead-0000-aaaa-bbbb-cccccccccccc")"

R7H="$(ss_make_project r7h 3600s)"
H7H="$TMPROOT/home-r7h"; mkdir -p "$H7H/sessions"
ss_plant_dead_many "$R7H" 60 roster preflight engaged sweeper patrol
touch "$(f_of "$R7H" roster "dead-0059-aaaa-bbbb-cccccccccccc")"
ss_drive_start "$HOOK_SESSION_START" "$R7H" "$H7H" "$CUR_SELF"
expect_eq "7h.1 session-start exits 0" "0" "$RC"
expect_true "7h.2 one young file among 60 dead sessions still defers the whole batch" \
  test -f "$(f_of "$R7H" roster "dead-0000-aaaa-bbbb-cccccccccccc")"

section "7i. the gate reads mtimes on a GNU machine too, not only on a BSD one"
# A gate that picks its `stat` flavour by emptiness fails on GNU: `stat -f %m` there prints a file-system report on
# stdout and exits 1, so the capture is non-empty, the `-c %Y` arm is never reached and state seconds old would be
# deleted on Linux and WSL. The shim plants that behaviour on PATH (a multi-line dump on stdout, a complaint on stderr,
# exit 1 for `-f`; real mtimes for `-c %Y`) so the arm runs everywhere: a gate that discriminates by flavour passes,
# one that discriminates by emptiness cannot.
SS_GNU="$TMPROOT/gnu-shim"; mkdir -p "$SS_GNU"
if [ -n "$(/usr/bin/stat -c %Y /dev/null 2>/dev/null | tr -dc '0-9')" ]; then
  SS_REAL_MTIME='/usr/bin/stat -c %Y'
else
  SS_REAL_MTIME='/usr/bin/stat -f %m'
fi
{
  printf '#!/bin/bash\n'
  printf 'REAL_MTIME="%s"\n' "$SS_REAL_MTIME"
  cat <<'SS_GNU_SHIM'
case "${1:-}" in
  -c)
    shift 2
    for f in "$@"; do $REAL_MTIME "$f"; done
    exit 0
    ;;
  -f)
    shift 2
    echo "stat: cannot read file system information for '%m': No such file or directory" >&2
    for f in "$@"; do
      printf '  File: "%s"\n' "$f"
      printf '    ID: 28d79cb6769f8344 Namelen: 255     Type: ext2/ext3\n'
      printf 'Block size: 4096       Fundamental block size: 4096\n'
      printf 'Blocks: Total: 58623224   Free: 54873547   Available: 51877439\n'
      printf 'Inodes: Total: 14966784   Free: 14381835\n'
    done
    exit 1
    ;;
esac
exec /usr/bin/stat "$@"
SS_GNU_SHIM
} > "$SS_GNU/stat"
chmod +x "$SS_GNU/stat"

SS_SHIM_F="$( "$SS_GNU/stat" -f %m /dev/null 2>/dev/null )"; SS_SHIM_F_RC=$?
expect_true "7i.0 the shim answers -f the GNU way: a file-system dump on stdout, not a number" \
  test -n "$SS_SHIM_F" -a "$SS_SHIM_F_RC" -ne 0
expect_no_match "7i.0a …and what it printed is not mtime-shaped" "*[0-9][0-9][0-9][0-9][0-9]*" \
  "$(printf '%s' "$SS_SHIM_F" | head -1)"
expect_match "7i.0b …while -c %Y answers with a number" "[0-9]*" \
  "$( "$SS_GNU/stat" -c %Y /dev/null )"

R7I="$(ss_make_project r7i 3600s)"
H7I="$TMPROOT/home-r7i"; mkdir -p "$H7I/sessions"
plant_session "$R7I" "$SID_DEAD"
ss_drive_start "$HOOK_SESSION_START" "$R7I" "$H7I" "$CUR_SELF" "PATH=$SS_GNU:$PATH"
expect_eq "7i.1 session-start exits 0 under a GNU-shaped stat" "0" "$RC"
expect_true "7i.2 a seconds-old dead session survives on a GNU machine (deferred, not swept)" \
  test -f "$(f_of "$R7I" roster "$SID_DEAD")"
expect_true "7i.3 …its patrol stamp survives too" \
  test -f "$(f_of "$R7I" patrol "$SID_DEAD")"

R7I2="$(ss_make_project r7i2 1s)"
H7I2="$TMPROOT/home-r7i2"; mkdir -p "$H7I2/sessions"
plant_session "$R7I2" "$SID_DEAD"
for f7i2 in "$R7I2/.bionic/tmp/"*"-$SID_DEAD.state"*; do ss_backdate "$f7i2" 60; done
ss_drive_start "$HOOK_SESSION_START" "$R7I2" "$H7I2" "$CUR_SELF" "PATH=$SS_GNU:$PATH"
expect_eq "7i.4 session-start exits 0" "0" "$RC"
expect_false "7i.5 …and an AGED dead session is still swept under the same GNU stat" \
  test -e "$(f_of "$R7I2" roster "$SID_DEAD")"

finish
