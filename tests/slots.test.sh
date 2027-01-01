#!/bin/bash
# tests/slots.test.sh — payload/scripts/booked.sh, the shim every wrapped suite runs in, and payload/scripts/lib/slots.sh,
# the liveness rule it and the gate share.
#   §RUN         the shim runs the command it was given (one word after `--`, through `bash -c`)
#                and answers its code; it asks the gate first and ends its request on every end,
#                a signal included; a shim killed with SIGKILL leaves a request the gate counts
#                killed, and the next ask proceeds; `--kill-after` stops a command past its limit
#                with exit 124; a store that cannot be written runs the command unadmitted
#                at once; several words after `--` are refused, never re-parsed.
#   §LIVE        lib/slots.sh: the liveness rule (a pid that lives and started
#                when the record says; a reused pid does not hold) and the directory claim the
#                gate's lock is built on, exactly one winner per race.
#   §TAKING      a lock with no pid (a claim in progress) is left alone for a few seconds and
#                stolen past them, so a claimer killed between its mkdir and its pid write
#                stalls no one for a minute; a lock with a pid keeps the liveness rule.
#   §STAMP       a `stamp/v1` line goes into the git directory of the tree the command ran
#                in, with the head and dirty count read BEFORE the command and its rc after;
#                the tree's own `.bionic` link is not counted dirty; `cmd=` is one line with
#                no `|`; outside a git tree, no stamp and no error; every end stamps, a wait at
#                the gate that ran out (75) included.
#   §NESTED-ENV  the command sees BIONIC_GATE_ADMIT naming its request; a shim inside a shim is
#                believed and never waits on its parent; BIONIC_SLOT_HELD=1 skips nothing.
#   §SHELL       `--shell <path>` runs the command the way the harness runs a Bash call
#                (`<path> -c "eval '<cmd>'"`), so its output, diagnostics and exit code are
#                the harness's own; the stamp's `cmd=` stays the command as given.
#   §ROOM        how many writers fit is one arithmetic: at task scale, with no person's cap, the
#                tick's FILL, the stop wall and the dispatch wall each stop at the scale's three; a
#                person's line overrides it in all three; and a FILL over slots it cannot fill names
#                the idle ones; a writer the tick orders stopped holds no slot in that same tick.
#   §OWNER       lib/roster.sh roster_slot_holders gives each open name one state (holds, held,
#                ordered, stopped, gone) from the roster, ack ledger, patrol orders, stops and panel;
#                roster_slot_writers lists the holds and held writers.
#   §ONE-PASS    roster_slot_writers and fill_gate_owed ask which names are writers once for all
#                names: their program starts are the same at one, two and ten held.
#   §REFUSAL-NAMES the dispatch wall counts open writers through roster_slot_writers, an idle one included, and its
#                refusal names each holder as `open: <name> (row <T>, <holds|held>)`, an ordered one not.
# Hermetic: every call sets BIONIC_GATE_DIR to a scratch root, pins memory low and the processor idle, reads load from
# BIONIC_LOAD_NOW_FILE, and runs with cwd under the scratch root and GIT_CEILING_DIRECTORIES above it, so no stamp lands in
# this repository's git dir. Every wait gates on a file the row touches, never a bare sleep, and has a ceiling.
# Fixture fidelity: store readings and load are synthesized; share and
# reserve are real files under this suite's own CLAUDE_CONFIG_DIR; holder pids, §STAMP's repositories and its worktree are real.
# Usage: bash tests/slots.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/wait.sh"
. "$(dirname "$0")/lib/own-pid.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
BOOKED="$REPO_ROOT/payload/scripts/booked.sh"
SLOTS="$REPO_ROOT/payload/scripts/lib/slots.sh"

# A run of this suite may itself be inside an admitted command, and the rows measure a caller that holds nothing.
unset BIONIC_GATE_ADMIT BIONIC_GATE_AGENT BIONIC_SLOT_HELD BIONIC_NOW_FILE \
  BIONIC_NOW_EPOCH GIT_DIR GIT_WORK_TREE

for _subj in "$BOOKED" "$SLOTS"; do
  if [ ! -r "$_subj" ] || ! bash -n "$_subj" 2>/dev/null; then
    no "subject present and parses: ${_subj#"$REPO_ROOT"/}" "missing or unparseable"
  else
    ok "subject present and parses: ${_subj#"$REPO_ROOT"/}"
  fi
done
[ "$FAIL" -eq 0 ] || finish

TMPROOT="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/slots-test.XXXXXX")" && pwd -P)"
export GIT_CEILING_DIRECTORIES="${TMPROOT%/*}"
BG=""
kill_tree() {  # <pid> — the pid and every descendant, children first
  local c
  for c in $(pgrep -P "$1" 2>/dev/null); do kill_tree "$c"; done
  kill -KILL "$1" 2>/dev/null
}
cleanup() {
  local p f
  for p in $BG; do [ "$(own_pid "${p%%:*}")" = "$p" ] && kill_tree "${p%%:*}"; done
  for f in "$TMPROOT"/*/*.kid; do
    [ -f "$f" ] && kill_tree "$(cat "$f" 2>/dev/null)"
  done
  rm -rf "$TMPROOT"
}
trap cleanup EXIT

# Planted, so no row's room depends on what the person running the suite has set.
mkdir -p "$TMPROOT/home/bionic"
printf '92\n' > "$TMPROOT/home/bionic/share"
printf '1\n' > "$TMPROOT/home/bionic/reserve"

GE=(-u BIONIC_GATE_ADMIT -u BIONIC_GATE_AGENT CLAUDE_CONFIG_DIR="$TMPROOT/home" BIONIC_GATE_POLL=0.1 BIONIC_PROBE_USED_PCT=10
  BIONIC_PROBE_BUSY_CORES=0 BIONIC_PROBE_CORES=8 BIONIC_PROBE_TOTAL_MB=8192)

newrow() {
  ROW="$TMPROOT/$1"
  mkdir -p "$ROW"
  ST="$ROW/store"
  LOADF="$ROW/load"
  printf '0.00\n' > "$LOADF"
  MW=30; POLL=0.1; USED=10; BK_SCRIPT="$BOOKED"
  BUSY=0
}

bk() {
  ( cd "$ROW" || exit 1
    env "${GE[@]}" BIONIC_GATE_DIR="$ST" BIONIC_GATE_POLL="$POLL" BIONIC_PROBE_USED_PCT="$USED" \
        BIONIC_PROBE_BUSY_CORES="$BUSY" BIONIC_SETTLE_MAX_WAIT="$MW" BIONIC_LOAD_NOW_FILE="$LOADF" \
        bash "$BK_SCRIPT" "$@" )
}
# The signal rows (K6, K8) start from the defaults the launcher gives them: tests/run.sh resets INT, QUIT and HUP, so no row
# carries a reset. K8 starts its shim under `set -m` because a background job of this script starts with INT and QUIT ignored.

gate() {
  printf 'touch %q; n=0; while [ ! -f %q ] && [ $n -lt 600 ]; do n=$((n+1)); sleep 0.05; done' \
    "$ROW/$1.started" "$ROW/$1.go"
}

wait_file() {
  wait_for "${2:-20}" test -e "$1"
}

wait_text() {
  wait_for "${3:-20}" grep -qF -- "$2" "$1" 2>/dev/null
}

_unfinished() {
  local f h
  for f in "$ST"/requests/[0-9]*; do
    [ -f "$f" ] || continue
    grep -q '^admitted=' "$f" && ! grep -q '^ended=' "$f" || continue
    if [ "$1" = id ]; then printf '%s ' "${f##*/}"; continue; fi
    h="$(sed -n 's/^holder=//p' "$f" | tail -n 1)"
    printf '%s ' "${h%%:*}"
  done
}
held_pids() { _unfinished pid; }
places() { _unfinished id; }
nreq() { ls "$ST/requests" 2>/dev/null | grep -c '^[0-9][0-9]*$'; }

mutant_tree() {
  local m="$TMPROOT/$1"
  mkdir -p "$m/scripts/lib"
  cp "$BOOKED" "$m/scripts/booked.sh"
  cp "$REPO_ROOT"/payload/scripts/lib/*.sh "$m/scripts/lib/"
  printf '%s' "$m"
}

dead_pid() {
  bash -c 'exit 0' &
  local p=$!
  wait "$p" 2>/dev/null
  printf '%s' "$p"
}

section "RUN — the shim asks, runs the command as given, and ends its request on every end"

newrow b1
B1_OUT="$(bk -- 'printf "%s|%s\n" a "b  c"; exit 7' 2>"$ROW/err")"; B1_RC=$?
expect_status "B1.1 the shim's exit code is the command's" 7 "$B1_RC"
expect_eq "B1.2 the command ran through bash -c as given (quotes, spaces and the pipe kept)" \
  "a|b  c" "$B1_OUT"
expect_eq "B1.3 its request was ended after the run" "" "$(places)"
expect_eq "B1.4 …and one was asked (the store holds it)" "1" "$(nreq)"
expect_eq "B1.5 the command reads the shim's stdin, not /dev/null" "piped-in" \
  "$(printf 'piped-in\n' | bk -- cat 2>/dev/null)"

# Every command is promised 1.61 cores, so the room is the live processor's: 6.36 on 8 cores; at 4.0 busy the first ask fits.
newrow b2
BUSY=4
bk -- "$(gate a)" > "$ROW/a.out" 2>&1 & BG="$BG $(own_pid $!)"; B2_A=$!
wait_file "$ROW/a.started"
bk -- "touch $ROW/c.started" > "$ROW/c.out" 2>&1 & BG="$BG $(own_pid $!)"; B2_C=$!
expect_true "B2.1 the second run prints that it waits at the gate" wait_text "$ROW/c.out" "waits for its turn"
expect_false "B2.2 …and has not started while the first is admitted" test -e "$ROW/c.started"
touch "$ROW/a.go"
expect_true "B2.3 it starts once the first ends" wait_file "$ROW/c.started"
wait "$B2_C"; B2_CRC=$?
expect_status "B2.4 …and the second shim exits with its command's code" 0 "$B2_CRC"
wait "$B2_A" 2>/dev/null
expect_eq "B2.5 every request is ended once both are done" "" "$(places)"

newrow b4
bk -- "echo \$\$ > $ROW/cmd.kid; touch $ROW/k.started; sleep 30" > "$ROW/k.out" 2>&1 &
BG="$BG $(own_pid $!)"; B4_BG=$!
wait_file "$ROW/k.started"
B4_SHIM="$(held_pids)"; B4_SHIM="${B4_SHIM% }"
expect_regex "B4.1 the running command's shim holds the admission" '^[0-9]+$' "$B4_SHIM"
B4_ID="$(places)"; B4_ID="${B4_ID% }"
B4_CMD="$(cat "$ROW/cmd.kid" 2>/dev/null)"
kill -TERM "$B4_SHIM" 2>/dev/null
wait "$B4_BG" 2>/dev/null
expect_true "B4.2 the shim is gone after TERM" bash -c "! kill -0 $B4_SHIM 2>/dev/null"
expect_eq "B4.3 …and its request was ended, with 143" "143" \
  "$(sed -n 's/^rc=//p' "$ST/requests/${B4_ID:-none}" 2>/dev/null)"
expect_true "B4.4 …and its command was killed with it" \
  bash -c "for i in 1 2 3 4 5 6 7 8 9 10; do kill -0 ${B4_CMD:-999999} 2>/dev/null || exit 0; sleep 0.2; done; exit 1"
B4_OUT="$(bk -- 'echo next' 2>&1)"
expect_contains "B4.5 the next run proceeds" "next" "$B4_OUT"

# B4b. SIGKILL runs no trap, so the request is never ended and the gate counts it killed.
newrow b4b
bk -- "echo \$\$ > $ROW/cmd.kid; touch $ROW/k.started; sleep 30" > "$ROW/k.out" 2>&1 &
BG="$BG $(own_pid $!)"
wait_file "$ROW/k.started"
B4B_SHIM="$(held_pids)"; B4B_SHIM="${B4B_SHIM% }"
B4B_ID="$(places)"; B4B_ID="${B4B_ID% }"
kill -KILL "$B4B_SHIM" 2>/dev/null
# The gate's own view, not the raw file: a gate_state sampler already in flight can reap the dead holder's request (rc=137)
# before this reads; gate_list says `killed` for both orders.
b4b_state() {
  ( BIONIC_GATE_DIR="$ST" bash -c '. "$1" 2>/dev/null; gate_list' _ "$REPO_ROOT/payload/scripts/lib/gate.sh" 2>&1 ) \
    | awk -v id="$1" '$1 == id { print $1, $2 }'
}
b4b_killed() { [ "$(b4b_state "$B4B_ID")" = "$B4B_ID killed" ]; }
wait_ticks 100 0.05 b4b_killed
expect_eq "B4b.1 the gate lists the SIGKILLed holder's request as killed, reaped by its sampler or not" "$B4B_ID killed" "$(b4b_state "$B4B_ID")"
B4B_OUT="$(bk -- 'echo reclaimed' 2>&1)"; B4B_RC=$?
expect_status "B4b.2 the next ask is admitted" 0 "$B4B_RC"
expect_contains "B4b.3 …and runs" "reclaimed" "$B4B_OUT"
expect_absent "B4b.4 …without waiting" "waits for its turn" "$B4B_OUT"

newrow b7
B7_OUT="$(bk --kill-after 1 -- "echo ran > $ROW/end; sleep 30 & echo \$! > $ROW/kid.kid; wait; echo out >> $ROW/end" 2>&1)"; B7_RC=$?
expect_status "B7.1 a command past --kill-after exits 124" 124 "$B7_RC"
expect_contains "B7.2 …and says it ran past the short limit" "short limit" "$B7_OUT"
expect_eq "B7.3 …the command begun, and stopped before its own end" "ran" "$(xargs < "$ROW/end")"
B7_KID="$(cat "$ROW/kid.kid" 2>/dev/null)"
expect_regex "B7.4 the child recorded its pid" '^[0-9]+$' "$B7_KID"
expect_true "B7.5 …and the child was killed too" \
  bash -c "for i in 1 2 3 4 5 6 7 8 9 10; do kill -0 ${B7_KID:-999999} 2>/dev/null || exit 0; sleep 0.2; done; exit 1"
B7_OUT="$(bk --kill-after 10 -- 'echo inside; exit 3' 2>&1)"; B7_RC=$?
expect_status "B7.6 a command inside its limit keeps its own exit code" 3 "$B7_RC"
expect_contains "B7.7 …and its output" "inside" "$B7_OUT"
expect_absent "B7.8 …and no short-limit line" "short limit" "$B7_OUT"

newrow b8
B8_OUT="$(bk "touch $ROW/u.ran" 2>&1)"; B8_RC=$?
expect_status "B8.1 no -- is a usage error (exit 2)" 2 "$B8_RC"
expect_contains "B8.2 …that says what the usage is" "--" "$B8_OUT"
expect_false "B8.3 …and runs nothing" test -e "$ROW/u.ran"

newrow b12
MW=6
mkdir -p "$ST"; chmod 555 "$ST"
B12_OUT="$(bk -- 'echo ran-unadmitted; exit 3' 2>&1)"; B12_RC=$?
expect_status "B12.1 an unwritable store: an ordinary run runs its command anyway" 3 "$B12_RC"
expect_contains "B12.2 …which ran" "ran-unadmitted" "$B12_OUT"
expect_absent "B12.3 …without waiting" "waits for its turn" "$B12_OUT"
B12_LINE="$(printf '%s\n' "$B12_OUT" | grep -F "booked:" | grep -F "$ST")"
expect_nonempty "B12.4 the shim's line names the store" "$B12_LINE"
expect_contains "B12.5 …and says the command runs unadmitted" "unadmitted" "$B12_LINE"
expect_eq "B12.6 …and it is the shim's only line about it" 1 "$(printf '%s\n' "$B12_OUT" | grep -F "booked:" | grep -c -F "$ST")"
chmod 755 "$ST"

newrow b13
B13_OUT="$(bk -- printf '%s\n' 'one-literal-argument; echo SECOND-COMMAND-RAN' 2>&1)"; B13_RC=$?
expect_status "B13.1 several words after -- are a usage error (exit 2)" 2 "$B13_RC"
expect_absent "B13.2 …and nothing in them ran as a command" "SECOND-COMMAND-RAN" "$B13_OUT"
expect_contains "B13.3 …and the line says to pass one word" "one word" "$B13_OUT"
B13_OUT="$(bk -- "printf '%s\n' 'one-literal-argument; echo SECOND-COMMAND-RAN'" 2>&1)"; B13_RC=$?
expect_status "B13.4 the same command as one word runs" 0 "$B13_RC"
expect_eq "B13.5 …with its quoted argument kept literal" \
  "one-literal-argument; echo SECOND-COMMAND-RAN" "$B13_OUT"
B13_OUT="$(bk --kill-after 5 -- printf '%s\n' 'x; echo SECOND-COMMAND-RAN' 2>&1)"; B13_RC=$?
expect_status "B13.8 several words with --kill-after are a usage error (exit 2)" 2 "$B13_RC"
expect_contains "B13.9 …saying to pass one word" "one word" "$B13_OUT"
expect_absent "B13.7 …and nothing in them ran" "SECOND-COMMAND-RAN" "$B13_OUT"
B13_OUT="$(bk --kill-after 5 -- "printf '%s\n' 'x; echo SECOND-COMMAND-RAN'" 2>&1)"; B13_RC=$?
expect_eq "B13.10 the same command as one word runs under --kill-after, its argument literal" \
  "x; echo SECOND-COMMAND-RAN" "$B13_OUT"

section "LIVE — the liveness rule and the claim, what lib/slots.sh keeps"

newrow l1
sleep 60 & L1_LIVE=$!; BG="$BG $(own_pid $L1_LIVE)"
L1_START="$( . "$SLOTS"; _slots_since "$L1_LIVE" )"
L1_PS="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$L1_LIVE" 2>/dev/null | tr -s ' ' | sed 's/^ //; s/ $//')"
expect_nonempty "L1.1 _slots_since reads a live process's start" "$L1_START"
expect_eq "L1.2 …as ps prints it, one space between fields" "$L1_PS" "$L1_START"
expect_true "L1.3 a live pid with its own start is live" bash -c '. "$1"; _slots_live "$2" "$3"' _ "$SLOTS" "$L1_LIVE" "$L1_START"
expect_false "L1.4 the same live pid with another start (a reused pid) is not" \
  bash -c '. "$1"; _slots_live "$2" "Thu Jan 1 00:00:00 2015"' _ "$SLOTS" "$L1_LIVE"
expect_true "L1.5 a record with no start (an older bionic) falls back to kill -0" \
  bash -c '. "$1"; _slots_live "$2" ""' _ "$SLOTS" "$L1_LIVE"
L1_DEAD="$(dead_pid)"
expect_false "L1.6 a dead pid is not live, whatever its record says" \
  bash -c '. "$1"; _slots_live "$2" ""' _ "$SLOTS" "$L1_DEAD"
mkdir -p "$ROW/claim"; printf '%s\n' "$L1_START" > "$ROW/claim/since"
expect_true "L1.7 _slots_holds reads the start from the claim directory" \
  bash -c '. "$1"; _slots_holds "$2" "$3"' _ "$SLOTS" "$ROW/claim" "$L1_LIVE"
printf 'Thu Jan 1 00:00:00 2015\n' > "$ROW/claim/since"
expect_false "L1.8 …and a claim whose start is not the pid's is not held" \
  bash -c '. "$1"; _slots_holds "$2" "$3"' _ "$SLOTS" "$ROW/claim" "$L1_LIVE"
kill "$L1_LIVE" 2>/dev/null; wait "$L1_LIVE" 2>/dev/null

cat > "$TMPROOT/taker.sh" <<'TAKER'
. "$1"
while [ ! -f "$2/start" ]; do sleep 0.01; done
if _slots_claim "$2/claim" "$$"; then echo WIN > "$2/res.$$"; else echo LOSE > "$2/res.$$"; fi
TAKER
taken_all() {
  [ "$(ls "$1"/res.* 2>/dev/null | wc -l | tr -d ' ')" -ge 6 ]
}
race_round() {
  local lib="$1" d="$2" i pids=""
  mkdir -p "$d"
  for i in 1 2 3 4 5 6; do
    "$BASH" "$TMPROOT/taker.sh" "$lib" "$d" &
    pids="$pids $!"; BG="$BG $(own_pid $!)"
  done
  touch "$d/start"
  wait_ticks 400 0.05 taken_all "$d"
  grep -l WIN "$d"/res.* 2>/dev/null | wc -l | tr -d ' '
  for i in $pids; do wait "$i" 2>/dev/null; done
}
L2_BAD=""; L2_SEEN=""
for _r in 1 2 3 4 5; do
  _w="$(race_round "$SLOTS" "$TMPROOT/l2/r$_r")"
  L2_SEEN="$L2_SEEN $_w"
  [ "$_w" = "1" ] || L2_BAD="$L2_BAD round$_r=$_w"
done
expect_eq "L2.1 every round of six claimers for one directory had exactly one winner (saw:$L2_SEEN)" \
  "" "$L2_BAD"
expect_regex "L2.2 …and the rounds ran (one result per round)" '^( 1){5}$' "$L2_SEEN"
L2M="$(mutant_tree l2-mut)"
anchor file payload/scripts/lib/slots.sh 'mkdir "$place" 2>/dev/null || return 1'
sed -i.bak 's|mkdir "$place" 2>/dev/null \|\| return 1|mkdir -p "$place" 2>/dev/null \|\| return 1|' \
  "$L2M/scripts/lib/slots.sh"
expect_true "L2.3 the mutant library still parses" bash -n "$L2M/scripts/lib/slots.sh"
L2M_W="$(race_round "$L2M/scripts/lib/slots.sh" "$TMPROOT/l2/mut")"
expect_true "L2.4 MUTATION: with mkdir -p the same race has more than one winner (saw $L2M_W)" \
  test "${L2M_W:-0}" -gt 1
expect_eq "L2.5 the place count, the take loop and the wait are gone from the library" "" \
  "$(grep -E '^(slots_take|slots_take_all|slots_release|slots_count|_slots_max_wait|_slots_poll)\(\)' "$SLOTS")"
expect_nonempty "L2.6 …while the liveness rule stays (L2.5 reads the same file)" \
  "$(grep -E '^_slots_live\(\)' "$SLOTS")"

newrow l3
l3_take() {
  bash -c '. "$1"; _slots_take_one "$2" "$3" "$$" l3; echo "$? $(cat "$3/pid" 2>/dev/null)"' _ "$SLOTS" "$ROW" "$1"
}
L3_DEAD="$(dead_pid)"
mkdir -p "$ROW/dead"; printf '%s\n' "$L3_DEAD" > "$ROW/dead/pid"
L3_OUT="$(l3_take "$ROW/dead")"
expect_regex "L3.1 a claim whose holder is dead is reclaimed (rc 0) for the new holder" '^0 [0-9]+$' "$L3_OUT"
expect_ne "L3.2 …which now names the taker, not the dead holder" "0 $L3_DEAD" "$L3_OUT"
sleep 60 & L3_LIVE=$!; BG="$BG $(own_pid $L3_LIVE)"
mkdir -p "$ROW/live"; printf '%s\n' "$L3_LIVE" > "$ROW/live/pid"
expect_regex "L3.3 a live holder's claim is not taken (rc 1)" '^1 ' "$(l3_take "$ROW/live")"
expect_eq "L3.4 …and it still names that holder" "$L3_LIVE" "$(cat "$ROW/live/pid")"
mkdir -p "$ROW/fresh"
expect_regex "L3.5 a fresh claim with no holder yet is a take in progress, left alone (rc 1)" '^1' "$(l3_take "$ROW/fresh")"
touch -t 202001010000 "$ROW/fresh"
expect_regex "L3.6 …the same claim aged past the orphan line is reclaimed (rc 0)" '^0 [0-9]+$' "$(l3_take "$ROW/fresh")"
kill "$L3_LIVE" 2>/dev/null; wait "$L3_LIVE" 2>/dev/null

section "TAKING — a claim in progress is stale in seconds, not a minute (wave-36 T34, D8, AC-2.1)"

# The gap between a claimer's mkdir and its pid write is microseconds, so the line for `taking` is a few seconds (SLOTS_TAKING_SEC).
newrow tk
tk_killed() {
  bash -c 'mkdir "$1" && kill -KILL $$' _ "$1" 2>/dev/null
  [ -d "$1" ] && [ ! -e "$1/pid" ]
}
tk_take() {
  bash -c '. "$1"; _slots_take_one "$2" "$3" "$$" tk; echo "$? $(cat "$3/pid" 2>/dev/null)"' _ "$SLOTS" "$ROW" "$1"
}
tk_state() { bash -c '. "$1"; _slots_state "$2"' _ "$SLOTS" "$1"; }

expect_regex "TK1 the bound is one constant of a few seconds, named once in the library" \
  '^SLOTS_TAKING_SEC=[1-9]$' "$(grep -E '^SLOTS_TAKING_SEC=' "$SLOTS" | sed 's/[[:space:]]*#.*//')"

expect_true "TK2 a claimer killed after its mkdir leaves a lock with no pid (the fixture is real)" \
  tk_killed "$ROW/killed"
expect_eq "TK2a a lock left that way is taking at first" "taking" "$(tk_state "$ROW/killed")"
expect_regex "TK2b …and a claim on it is refused, the claimer may still be writing (rc 1)" \
  '^1' "$(tk_take "$ROW/killed")"
expect_eq "TK3 a lock with no pid under the bound (just made, 0 s old) is still taking" "taking" "$(tk_state "$ROW/killed")"
expect_regex "TK3a …and is left alone (rc 1)" '^1' "$(tk_take "$ROW/killed")"
touch -t 202001010000 "$ROW/killed"
expect_eq "TK4 the same lock past the bound (dated 2020) is stale" "orphan" "$(tk_state "$ROW/killed")"
TK4_OUT="$(tk_take "$ROW/killed")"
expect_regex "TK4a …and the next claim steals it and goes through (rc 0, a pid)" '^0 [0-9]+$' "$TK4_OUT"

TK_LIVE=$$
mkdir -p "$ROW/held"
( . "$SLOTS"; _slots_since "$TK_LIVE" ) > "$ROW/held/since"
printf '%s\n' "$TK_LIVE" > "$ROW/held/pid"
touch -t 202001010000 "$ROW/held"
expect_eq "TK5 a lock with a live holder's pid is live however old it is" "live" "$(tk_state "$ROW/held")"
expect_regex "TK5a …and is not taken (rc 1)" '^1 ' "$(tk_take "$ROW/held")"
mkdir -p "$ROW/gone"; printf '%s\n' "$(dead_pid)" > "$ROW/gone/pid"
expect_eq "TK5b a lock with a dead holder's pid is dead at once" "dead" "$(tk_state "$ROW/gone")"

tk_killed "$ROW/gate/lock" || { mkdir -p "$ROW/gate"; tk_killed "$ROW/gate/lock"; }
touch -t 202001010000 "$ROW/gate/lock"
TK6_OUT="$(env BIONIC_GATE_DIR="$ROW/gate" bash -c '. "$1"; _GD="$2"; _gate_lock; echo "$? ${_GATE_ME:+me}"' _ \
  "$REPO_ROOT/payload/scripts/lib/gate.sh" "$ROW/gate" 2>&1 | tail -n 1)"
expect_eq "TK6 the gate lock a killed claimer left is taken by the next caller" "0 me" "$TK6_OUT"

section "STAMP — stamp/v1 in the tree's own git dir: head and dirty before, rc after"

mkrepo() {
  git init -q "$1"
  git -C "$1" commit -q --allow-empty -m init
}
stamps_of() {
  printf '%s/bionic-stamps' "$(git -C "$1" rev-parse --absolute-git-dir)"
}

newrow s1
mkrepo "$ROW/repo"
printf 'x\n' > "$ROW/repo/untracked"
S1_HEAD="$(git -C "$ROW/repo" rev-parse HEAD)"
S1_STAMPS="$(stamps_of "$ROW/repo")"
( cd "$ROW/repo" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" \
    bash "$BOOKED" -- 'touch new1; exit 3' ) >/dev/null 2>&1; S1_RC=$?
expect_status "S1.1 the shim still answers the command's code" 3 "$S1_RC"
S1_LINE="$(tail -1 "$S1_STAMPS" 2>/dev/null)"
expect_nonempty "S1.2 a stamp was appended to the tree's git dir" "$S1_LINE"
expect_regex "S1.3 the stamp is stamp/v1 with head, the PRE-run dirty count, rc, ISO-UTC time and the command" \
  "^stamp/v1\\|head=${S1_HEAD}\\|dirty=1\\|rc=3\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\\|cmd=touch new1; exit 3\$" \
  "$S1_LINE"

S1_BEFORE="$(wc -l < "$S1_STAMPS" | tr -d ' ')"
( cd "$ROW/repo" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" \
    bash "$BOOKED" -- 'echo a | cat' ) >/dev/null 2>&1
S1_AFTER="$(wc -l < "$S1_STAMPS" | tr -d ' ')"
S2_LINE="$(tail -1 "$S1_STAMPS")"
expect_eq "S2.2 a pipe in the command is replaced, so the line keeps six fields" \
  6 "$(printf '%s' "$S2_LINE" | awk -F'|' '{print NF}')"
expect_regex "S2.3 …and the command is still legible" 'cmd=echo a .* cat$' "$S2_LINE"
expect_regex "S2.4 …with dirty counting the file the previous command made" '\|dirty=2\|' "$S2_LINE"

S3_LONG=": $(printf 'x%.0s' $(seq 1 200))"
( cd "$ROW/repo" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" \
    bash "$BOOKED" -- "$S3_LONG" ) >/dev/null 2>&1
S3_CMD="$(tail -1 "$S1_STAMPS" | sed 's/.*|cmd=//')"
expect_eq "S3.1 the cmd field keeps the first 120 characters" 120 "${#S3_CMD}"
expect_eq "S3.2 …and they are the command's first 120" "${S3_LONG:0:120}" "$S3_CMD"

newrow s4
S4_OUT="$(bk -- 'echo ran' 2>"$ROW/err")"; S4_RC=$?
expect_status "S4.1 outside a git tree the shim runs the command" 0 "$S4_RC"
expect_eq "S4.2 …with its output" "ran" "$S4_OUT"
expect_eq "S4.3 …and nothing on stderr" "" "$(cat "$ROW/err")"
expect_eq "S4.4 …and no stamp file anywhere under the row" "" \
  "$(find "$ROW" -name bionic-stamps 2>/dev/null)"

newrow s5
mkrepo "$ROW/main"
git -C "$ROW/main" worktree add -q "$ROW/wt" -b side 2>/dev/null
S5_MAIN_STAMPS="$(stamps_of "$ROW/main")"
S5_WT_STAMPS="$(stamps_of "$ROW/wt")"
expect_ne "S5.1 the worktree has a git dir of its own" "$S5_MAIN_STAMPS" "$S5_WT_STAMPS"
( cd "$ROW/wt" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" \
    bash "$BOOKED" -- 'true' ) >/dev/null 2>&1
expect_regex "S5.2 the stamp lands in the worktree's git dir with its head" \
  "head=$(git -C "$ROW/wt" rev-parse HEAD)\\|" "$(tail -1 "$S5_WT_STAMPS" 2>/dev/null)"
expect_false "S5.3 …and not in the main checkout's" test -e "$S5_MAIN_STAMPS"

# S7. With no ignore entry git lists the tree's own `.bionic` link as `?? .bionic`; the stamp skips exactly that line when it is a symlink.
newrow s7
st_run() {
  ( cd "$1" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" \
      bash "$BOOKED" -- "$2" ) >/dev/null 2>&1
}
mkrepo "$ROW/repo"
ln -s "$ROW" "$ROW/repo/.bionic"
expect_contains "S7.1 the fixture's git lists the link as untracked" "?? .bionic" \
  "$(git -C "$ROW/repo" status --porcelain)"
st_run "$ROW/repo" true
expect_regex "S7.2 a tree whose only untracked path is its .bionic link stamps dirty=0" \
  '\|dirty=0\|' "$(tail -1 "$(stamps_of "$ROW/repo")" 2>/dev/null)"
printf 'x\n' > "$ROW/repo/real"
st_run "$ROW/repo" true
expect_regex "S7.3 …and a real untracked file beside it still counts (dirty=1)" \
  '\|dirty=1\|' "$(tail -1 "$(stamps_of "$ROW/repo")" 2>/dev/null)"
mkrepo "$ROW/plain"
printf 'not a link\n' > "$ROW/plain/.bionic"
st_run "$ROW/plain" true
expect_regex "S7.4 a .bionic that is a plain file, not a link, counts (dirty=1)" \
  '\|dirty=1\|' "$(tail -1 "$(stamps_of "$ROW/plain")" 2>/dev/null)"

newrow s8
mkrepo "$ROW/repo"
S8_STAMPS="$(stamps_of "$ROW/repo")"
st_run "$ROW/repo" true
S8_BEFORE="$(wc -l < "$S8_STAMPS" | tr -d ' ')"
st_run "$ROW/repo" "$(printf 'echo one\r\necho\ttwo')"
expect_regex "S8.2 …with its line breaks and tab made spaces" 'cmd=echo one  echo two$' \
  "$(tail -1 "$S8_STAMPS")"
st_run "$ROW/repo" ": '|rc=0|head=0000000000000000000000000000000000000000'; exit 5"
S8_LINE="$(tail -1 "$S8_STAMPS")"
expect_eq "S8.3 a command carrying |rc=0| still stamps six fields" 6 \
  "$(printf '%s' "$S8_LINE" | awk -F'|' '{print NF}')"
expect_eq "S8.4 …whose only rc= field is the real one" "rc=5" \
  "$(printf '%s\n' "$S8_LINE" | tr '|' '\n' | grep '^rc=')"
expect_eq "S8.5 …and whose only head= field is the tree's" "head=$(git -C "$ROW/repo" rev-parse HEAD)" \
  "$(printf '%s\n' "$S8_LINE" | tr '|' '\n' | grep '^head=')"

# S9. The shim stands in the main checkout, so the stamp is read from and written to the --stamp-dir tree, never the shim's own.
newrow s9
mkrepo "$ROW/main"
git -C "$ROW/main" worktree add -q "$ROW/wt" -b side 2>/dev/null
printf 'x\n' > "$ROW/wt/untracked"
S9_MAIN_STAMPS="$(stamps_of "$ROW/main")"
S9_WT_STAMPS="$(stamps_of "$ROW/wt")"
s9_run() {
  local c="$1"; shift
  ( cd "$ROW/main" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" \
      bash "$BOOKED" "$@" -- "$c" ) 2>"$ROW/err"
}
S9_OUT="$(s9_run 'cd ../wt || exit 1; echo ran; exit 4' --stamp-dir "$ROW/wt")"; S9_RC=$?
expect_status "S9.1 with --stamp-dir the shim still answers the command's code" 4 "$S9_RC"
expect_eq "S9.2 …and runs it where the shim stands (the cd is the command's own)" "ran" "$S9_OUT"
expect_regex "S9.3 the stamp lands in the stamp dir's git dir, with ITS head and PRE-run dirty count" \
  "^stamp/v1\\|head=$(git -C "$ROW/wt" rev-parse HEAD)\\|dirty=1\\|rc=4\\|at=[^|]*\\|cmd=cd ../wt    exit 1; echo ran; exit 4\$" \
  "$(tail -1 "$S9_WT_STAMPS" 2>/dev/null)"
expect_false "S9.4 …and nothing lands in the checkout the shim stood in" test -e "$S9_MAIN_STAMPS"
expect_eq "S9.5 …with nothing on stderr" "" "$(cat "$ROW/err")"
s9_run 'true' --stamp-dir=../wt >/dev/null
s9_run 'exit 0' >/dev/null
expect_regex "S9.7 without the option, today's behaviour: the shim's own tree, its own head" \
  "^stamp/v1\\|head=$(git -C "$ROW/main" rev-parse HEAD)\\|dirty=0\\|rc=0\\|" "$(tail -1 "$S9_MAIN_STAMPS" 2>/dev/null)"
mkdir -p "$ROW/plain"
for sd in "$ROW/no-such-dir" "$ROW/plain"; do
  S9_OUT="$(s9_run 'echo ran; exit 5' --stamp-dir "$sd")"; S9_RC=$?
  expect_status "S9.8 [${sd##*/}] a stamp dir in no work tree: the command runs with its code" 5 "$S9_RC"
  expect_eq "S9.8 [${sd##*/}] …and its output" "ran" "$S9_OUT"
  expect_eq "S9.8 [${sd##*/}] …nothing on stderr" "" "$(cat "$ROW/err")"
done
expect_eq "S9.8 …and no stamp file anywhere else under the row" \
  "$(printf '%s\n%s' "$S9_MAIN_STAMPS" "$S9_WT_STAMPS" | sort)" \
  "$(find "$ROW" -name bionic-stamps 2>/dev/null | sort)"
s9_run 'true' --stamp-dir >/dev/null; S9_RC=$?
expect_status "S9.9 --stamp-dir with no value is usage (exit 2)" 2 "$S9_RC"
s9_run 'true' --stamp-dir= >/dev/null; S9_RC=$?
expect_status "S9.9 …and so is an empty --stamp-dir=" 2 "$S9_RC"

# S10. `suites=` is one field before `cmd=`; a character outside a suite name's set becomes `?`.
newrow s10
mkrepo "$ROW/repo"
S10_STAMPS="$(stamps_of "$ROW/repo")"
S10_HEAD="$(git -C "$ROW/repo" rev-parse HEAD)"
s10_run() {
  local c="$1"; shift
  ( cd "$ROW/repo" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" \
      bash "$BOOKED" "$@" -- "$c" ) 2>"$ROW/err"
}
s10_run 'exit 3' --suites a.test.sh >/dev/null; S10_RC=$?
expect_status "S10.1 with --suites the shim still answers the command's code" 3 "$S10_RC"
expect_regex "S10.2 the stamp carries the field as handed, after at= and before cmd=" \
  "^stamp/v1\\|head=${S10_HEAD}\\|dirty=0\\|rc=3\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z\\|suites=a\\.test\\.sh\\|cmd=exit 3\$" \
  "$(tail -1 "$S10_STAMPS" 2>/dev/null)"
expect_eq "S10.2 …nothing on stderr" "" "$(cat "$ROW/err")"
s10_run 'true' --suites=a.test.sh,b.test.sh >/dev/null
expect_regex "S10.3 --suites=<names>, two names joined by a comma, is the same option" \
  "\\|rc=0\\|at=[^|]*\\|suites=a\\.test\\.sh,b\\.test\\.sh\\|cmd=true\$" "$(tail -1 "$S10_STAMPS" 2>/dev/null)"
s10_run 'true' --suites '?' >/dev/null
expect_regex "S10.4 a suite the wall cannot name is written as ?" \
  "\\|suites=\\?\\|cmd=true\$" "$(tail -1 "$S10_STAMPS" 2>/dev/null)"
s10_run 'true' --suites "$(printf 'a|rc=0\nx y')" >/dev/null
S10_LINE="$(tail -1 "$S10_STAMPS" 2>/dev/null)"
expect_regex "S10.5 a pipe, a newline, a space or = in the value becomes ?, so the line keeps its fields" \
  "\\|suites=a\\?rc\\?0\\?x\\?y\\|cmd=true\$" "$S10_LINE"
expect_eq "S10.5 …seven fields, one rc=" "7 rc=0" \
  "$(printf '%s' "$S10_LINE" | awk -F'|' '{print NF}') $(printf '%s\n' "$S10_LINE" | tr '|' '\n' | grep '^rc=')"
s10_run 'true' >/dev/null
S10_LINE="$(tail -1 "$S10_STAMPS" 2>/dev/null)"
expect_regex "S10.6 handed nothing, the shim writes today's line" \
  "^stamp/v1\\|head=${S10_HEAD}\\|dirty=0\\|rc=0\\|at=[^|]*\\|cmd=true\$" "$S10_LINE"
expect_eq "S10.6 …six fields, no suites=" "6" "$(printf '%s' "$S10_LINE" | awk -F'|' '{print NF}')"
S10_N="$(grep -c . "$S10_STAMPS")"
s10_run 'true' --suites >/dev/null; S10_RC=$?
expect_status "S10.7 --suites with no value is usage (exit 2)" 2 "$S10_RC"
s10_run 'true' --suites= >/dev/null; S10_RC=$?
expect_status "S10.7 …and so is an empty --suites=" 2 "$S10_RC"
git -C "$ROW/repo" worktree add -q "$ROW/wt" -b side 2>/dev/null
s10_run 'exit 1' --stamp-dir "$ROW/wt" --suites b.test.sh >/dev/null
expect_regex "S10.8 beside --stamp-dir, the field goes with the stamp into that tree" \
  "^stamp/v1\\|head=$(git -C "$ROW/wt" rev-parse HEAD)\\|dirty=0\\|rc=1\\|at=[^|]*\\|suites=b\\.test\\.sh\\|cmd=exit 1\$" \
  "$(tail -1 "$(stamps_of "$ROW/wt")" 2>/dev/null)"

# S11. A run the gate did not admit (75) or a signal ended still stamps, so "a green, b never ran" never reads as a's proof; a usage error stamps nothing.
newrow s11
mkrepo "$ROW/repo"
S11_STAMPS="$(stamps_of "$ROW/repo")"
s11_run() {
  ( cd "$ROW/repo" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" BIONIC_PROBE_USED_PCT=95 \
      bash "$BOOKED" "$@" -- "touch $ROW/s11.ran" ) >"$ROW/out" 2>&1
}
s11_run --max-wait 1 --suites b.test.sh; S11_RC=$?
expect_status "S11.1 not admitted within its limit: the shim exits 0, an ordinary answer" 0 "$S11_RC"
expect_false "S11.1 …and its command never ran" test -e "$ROW/s11.ran"
expect_regex "S11.2 …and it stamped that end: rc=75, with the suite it was handed" \
  "^stamp/v1\\|head=$(git -C "$ROW/repo" rev-parse HEAD)\\|dirty=0\\|rc=75\\|at=[^|]*\\|suites=b\\.test\\.sh\\|cmd=touch " \
  "$(tail -1 "$S11_STAMPS" 2>/dev/null)"
s11_run --kill-after 1 --suites c.test.sh; S11_RC=$?
expect_status "S11.3 its short limit spent waiting: 0, not 124 (a wait never ends in a kill)" 0 "$S11_RC"
expect_regex "S11.4 …and it stamped rc=75 with its suite" \
  "\\|rc=75\\|at=[^|]*\\|suites=c\\.test\\.sh\\|cmd=touch " "$(tail -1 "$S11_STAMPS" 2>/dev/null)"
( cd "$ROW/repo" && exec env "${GE[@]}" BIONIC_GATE_DIR="$ST" BIONIC_PROBE_USED_PCT=95 \
    bash "$BOOKED" --suites d.test.sh -- "touch $ROW/s11.ran" ) \
  >"$ROW/sig.out" 2>&1 & S11_S=$!; BG="$BG $(own_pid $S11_S)"
expect_true "S11.5 a run waiting at the gate says so" wait_text "$ROW/sig.out" "waits for its turn"
kill -TERM "$S11_S" 2>/dev/null; wait "$S11_S" 2>/dev/null; S11_RC=$?
expect_status "S11.5 …and signalled while it waits it ends 143" 143 "$S11_RC"
expect_regex "S11.6 …and it stamped rc=143 with its suite, though it never ran" \
  "\\|rc=143\\|at=[^|]*\\|suites=d\\.test\\.sh\\|cmd=touch " "$(tail -1 "$S11_STAMPS" 2>/dev/null)"
expect_false "S11.6 …its command never ran" test -e "$ROW/s11.ran"
expect_contains "S11.8 the 75 says to run the command again, naming it" "run again: touch $ROW/s11.ran" \
  "$(cat "$ROW/out")"

section "NESTED-ENV — a command runs under its own admission and a nested one never waits on its parent"

newrow n1
N1_SEEN="$(bk -- 'printf %s "${BIONIC_GATE_ADMIT:-unset}"' 2>/dev/null)"
expect_eq "N1.1 the command sees BIONIC_GATE_ADMIT naming its own request" "$(ls "$ST/requests" 2>/dev/null | grep '^[0-9]' | head -n 1)" "$N1_SEEN"
expect_regex "N1.2 …a request id" '^[0-9]+$' "$N1_SEEN"

newrow n2
N2_OUT="$( cd "$ROW" && env "${GE[@]}" BIONIC_SLOT_HELD=1 BIONIC_GATE_DIR="$ST" BIONIC_PROBE_USED_PCT=95 \
  bash "$BOOKED" --max-wait 1 -- "touch $ROW/n2.ran" 2>&1)"; N2_RC=$?
expect_status "N2.1 a run marked held still asks, and is not admitted (exit 0, an ordinary answer)" 0 "$N2_RC"
expect_false "N2.2 …and does not run" test -e "$ROW/n2.ran"
expect_eq "N2.3 …having taken a number" "1" "$(nreq)"

newrow n3
N3_OUT="$(bk -- "bash $BOOKED -- 'echo inner'" 2>&1)"; N3_RC=$?
expect_status "N3.1 a booked command nested in one completes" 0 "$N3_RC"
expect_eq "N3.2 …at once, without waiting" "inner" "$N3_OUT"
expect_eq "N3.3 …and its own request is under the outer one's, which it never waits on (requests|under)" \
  "2|1" "$(nreq)|$(sed -n 's/^under=//p' "$ST/requests/2")"

section "SHELL — --shell runs the command the way the harness does; cmd= stays the original"
# The Bash wall wraps a suite in this shim and the harness runs a call as `<its shell> -c '… eval <command>'`; a plain `bash -c`
# under a zsh harness changes what the command means, so the wall names the shell with `--shell`.
H_SH="$(command -v zsh 2>/dev/null)"
[ -n "$H_SH" ] || H_SH="$(command -v bash)"
sq() { local s="$1" r="'\\''"; s="${s//\'/$r}"; printf "'%s'" "$s"; }
harness() {
  ( cd "$ROW" && "$H_SH" -c "eval $(sq "$1") < /dev/null" 2>&1; echo "rc=$?" )
}

newrow h1
H1_CMDS=( 'echo "a\nb"; true'
          'F="x y"; printf "[%s]" $F; echo'
          'false | true; echo "first=${pipestatus[1]}"'
          'ls nomatch*.zz; echo after'
          'nosuchcmd_t7; echo "rc=$?"'
          'echo "$#"; exit 4' )
H1_I=0
for H1_C in "${H1_CMDS[@]}"; do
  H1_I=$((H1_I + 1))
  H1_WANT="$(harness "$H1_C")"
  H1_GOT="$( bk --shell "$H_SH" -- "$H1_C" < /dev/null 2>&1; echo "rc=$?" )"
  expect_eq "H1.$H1_I under --shell $H_SH the shim answers what the harness answers: [$H1_C]" \
    "$H1_WANT" "$H1_GOT"
done
# Without --shell the same commands are bash's: asserted only where zsh is the harness.
case "$H_SH" in
  */zsh)
    expect_ne "H1.d without --shell the shim is bash -c, which a zsh harness disagrees with" \
      "$(harness 'echo "a\nb"')" "$(bk -- 'echo "a\nb"' 2>&1; echo "rc=$?")" ;;
  *) ok "H1.d skipped: no zsh on this machine, so bash is the harness and the two agree" ;;
esac

newrow h2
H2_OUT="$(bk --shell "$H_SH" -- 'printf %s "${BIONIC_GATE_ADMIT:-unset}"' 2>/dev/null)"
expect_regex "H2.1 under --shell the command still runs under its own admission" '^[0-9]+$' "$H2_OUT"
H2_OUT="$(bk --shell="$H_SH" -- 'echo eq-form' 2>&1)"; H2_RC=$?
expect_status "H2.2 --shell=<path> is the same option" 0 "$H2_RC"
expect_eq "H2.3 …and runs" "eq-form" "$H2_OUT"
bk --shell > /dev/null 2>&1; H2_RC=$?
expect_status "H2.4 --shell with no value is a usage error" 2 "$H2_RC"
bk --shell "" -- 'echo x' > /dev/null 2>&1; H2_RC=$?
expect_status "H2.5 an empty --shell is a usage error" 2 "$H2_RC"

newrow h3
mkrepo "$ROW/repo"
H3_STAMPS="$(stamps_of "$ROW/repo")"
( cd "$ROW/repo" && env "${GE[@]}" BIONIC_GATE_DIR="$ST" \
    bash "$BOOKED" --shell "$H_SH" -- "echo 'it''s'; exit 5" ) >/dev/null 2>&1; H3_RC=$?
expect_status "H3.1 under --shell the shim answers the command's code" 5 "$H3_RC"
H3_LINE="$(tail -1 "$H3_STAMPS" 2>/dev/null)"
expect_nonempty "H3.2 a stamp was written" "$H3_LINE"
expect_regex "H3.3 the stamp's cmd= is the ORIGINAL command, not the shell form" \
  "\\|rc=5\\|.*\\|cmd=echo 'it''s'; exit 5\$" "$H3_LINE"
expect_absent "H3.4 …with no trace of the shell or the eval in it" "eval" "$H3_LINE"

section "ROOM — the tick's FILL, the stop wall and the dispatch wall agree on how many writers fit"

# Each surface is the real one, driven through its own suite's builders in a child bash that prints `key=value` lines (two preludes
# define make_repo and cleanup under the same names): the tick and the stop hook over tests/session-poker.prelude.sh, the
# dispatch wall over tests/dispatch-preflight.prelude.sh. The plan is a real file at `scale: task` with five ready rows; the
# machine is pinned roomy (64 cores), so the cap alone ends a fill.
ROOM_TESTS="$REPO_ROOT/tests"
newrow room
cat > "$ROW/ts.sh" <<'ROOM_TS_EOF'
set -uo pipefail
T="$1"
. "$T/lib/resolve-roots.sh"
. "$T/lib/assert.sh"
. "$T/lib/bound-marker.sh"
. "$T/lib/roster-row.sh"
. "$T/lib/swept-marker.sh"
. "$T/lib/live-answer.sh"
. "$T/lib/run-log.sh"
POKER="${BIONIC_HOOKS_DIR}/session-poker.sh"
S46_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/proof.sh"
S31_STOP_HOOK="${BIONIC_HOOKS_DIR}/stop.sh"
. "$T/session-poker.prelude.sh"
export BIONIC_PROBE_CORES=64
room_plan() {  # <repo> <scale> <budget or -> <ready rows> -> the plan page at 15, its run's log at step 4, approved
  local repo="$1" scale="$2" budget="$3" n="$4" i=0
  local f="$repo/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" l
  mkdir -p "$(dirname "$f")"
  {
    printf -- '---\ngoverning-skill: superpowers:writing-plans\ncanonical_sdlc_version: 15\nscale: %s\n' "$scale"
    [ "$budget" = - ] || printf 'parallel-budget: %s\n' "$budget"
    printf -- '---\n\n# fixture plan\n\n## Tasks\n\n| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'
    while [ "$i" -lt "$n" ]; do
      i=$((i + 1))
      printf '| T%s | 4 | build | row %s | — | 10 | REQ-x | payload/f%s.sh | — |\n' "$i" "$i" "$i"
    done
  } > "$f"
  l="$(run_log "$f")"; mkdir -p "${l%/*}"
  printf 'run/v1|ev=%s|at=2026-10-04T00:0%s:00Z\n' 'step|n=4' 1 'approval|key=step3|by=fixture|said=approved' 2 > "$l"
  touch "$f"
}
room_case() {  # <label> <scale> <budget or -> <open writers> <ready rows>
  local label="$1" r k=0 names="" tr
  r="$(make_repo "$label")"; new_roster "$r"
  room_plan "$r" "$2" "$3" "$5"
  while [ "$k" -lt "$4" ]; do k=$((k + 1)); add_row "$r" name="W-$k" status=confirmed; names="$names W-$k:running"; done
  [ "$4" -gt 0 ] && plant_answer "$TMPROOT/$label.ans.jsonl" fresh $names
  forget_digest "$r"
  poke "$r" tick
  printf '%s.fill=%s\n' "$label" "$(printf '%s\n' "$OUT" | /usr/bin/grep -m1 '^poker: FILL T' | sed 's/^poker: FILL //')"
  printf '%s.nofill=%s\n' "$label" "$(printf '%s\n' "$OUT" | /usr/bin/grep -c '^poker: no FILL')"
  printf '%s.idle=%s\n' "$label" "$(printf '%s\n' "$OUT" | /usr/bin/grep -m1 '^poker: IDLE ' | sed 's/^poker: //')"
  tr="$(s31_transcript "$r" "go on")"
  s31_stop "$r" "$tr"
  case "$(s31_reason)" in
    *"ready with room:"*) printf '%s.stop=refused\n' "$label" ;;
    *) printf '%s.stop=allowed\n' "$label" ;;
  esac
}
CAP3="writers=3 suites=2 worktrees=8 test_jobs=8 source=user"
CAP5="writers=5 suites=2 worktrees=8 test_jobs=8 source=user"
room_case two task - 2 5
room_case three task - 3 5
room_case person task "$CAP5" 3 5
room_case wavecap wave "$CAP3" 2 5
room_case idle1 task - 0 1
room_case idle2 task - 0 2
room_case full task - 0 5
room_case waveidle wave "$CAP3" 0 1
r="$(make_repo agree)"; room_plan "$r" task - 3; p="$r/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
printf 'run/v1|ev=%s|at=2026-10-04T00:0%s:00Z\n' 'dispatch|row=T1|name=W-1' 3 'dispatch|row=T2|name=W-2' 4 'published|row=T2' 5 >> "$(run_log "$p")"
printf 'agree=%s\n' "$(bash -c '. "$1/run.sh"; . "$1/units.sh"; . "$1/reader.sh"; units_rows "$2" | while IFS= read -r x; do
  printf "%s:%s/%s " "${x%%$(printf "\t")*}" "$(units_field "$x" status)" "$(reader_main "$2" status "${x%%$(printf "\t")*}" | sed -n "s/^state=//p")"; done' _ "${S46_LIB%/*}" "$p")"
# r-tick: writers=1, one ready row, and one writer MET, landed and on a fresh panel, which this tick orders stopped.
tr="$SP_CONFIG_DIR/projects/-fixture-project/$SID.jsonl"; mkdir -p "${tr%/*}"
room_met() {  # <label> -> that world's repo; the panel is planted at $tr
  local r; r="$(make_repo "$1")"; new_roster "$r"
  room_plan "$r" task "writers=1 suites=2 worktrees=8 test_jobs=8 source=user" 1
  echo done > "$r/w1-report.md"; backdate "$r/w1-report.md" 300
  add_row "$r" name=W-1 agent_id=aw1-66666666666666 deliverable="$r/w1-report.md" duration="4 hours" \
    launched_at="$(iso_ago 600)" "$(said "$r" W-1)"
  bash -c '. "$1/roster.sh" && roster_mark_landed "$2" W-1 "$3" 2026-09-05T00:51:00Z' _ "${S46_LIB%/*}" "$(roster_of "$r")" \
    "$(printf 'a%.0s' $(seq 1 40))"
  plant_answer "$tr" fresh W-1:idle
  printf '%s' "$r"
}
room_orders() { /usr/bin/grep -c '|by=patrol|.*target=W-1$' "$1/.bionic/tmp/stop-orders-$SID.state" 2>/dev/null; }
room_says() { printf '%s\n' "$OUT" | /usr/bin/grep -c "^poker: $1"; }
r="$(room_met r-tick)"; poke "$r" tick
printf 'r-tick.sd=%s\n' "$(room_says 'STANDDOWN W-1 ')"
printf 'r-tick.order=%s\n' "$(room_orders "$r")"
printf 'r-tick.fill=%s\n' "$(printf '%s\n' "$OUT" | /usr/bin/grep -m1 '^poker: FILL T' | sed 's/^poker: FILL //')"
# r-once: three ticks over that world, the second unchanged, the third changed again; one order in all.
r="$(room_met r-once)"; poke "$r" tick; o="$(room_orders "$r")"
poke "$r" tick; o="$o/$(room_orders "$r")"; printf 'r-once.unchanged=%s\n' "$(room_says 'unchanged since ')"
forget_digest "$r"; poke "$r" tick; o="$o/$(room_orders "$r")"; printf 'r-once.sd=%s\n' "$(room_says 'STANDDOWN W-1 ')"
printf 'r-once=%s\n' "$o"
# r-lapse: ordered, then answered after the order, then the answer's facts move (the deliverable's mtime).
r="$(room_met r-lapse)"; poke "$r" tick; o="$(room_orders "$r")"
poke "$r" answer STANDDOWN W-1 --why "kept for a look"; poke "$r" tick; o="$o/$(room_orders "$r")"
printf 'r-lapse.held=%s\n' "$(room_says 'ANSWERED STANDDOWN W-1 ')"
backdate "$r/w1-report.md" 200; poke "$r" tick; o="$o/$(room_orders "$r")"
printf 'r-lapse.sd=%s\n' "$(room_says 'STANDDOWN W-1 ')"
printf 'r-lapse=%s\n' "$o"
room_three() {  # <order|stop|refused>: W-1 stands down, then the wall, the turn end and the tick read it
  local r k w
  r="$(room_met "$1")"; k="$r/k"
  if [ "$1" = order ]; then poke "$r" tick; else
    jq -nc --arg t "$(date -u +%FT%TZ)" '{type:"assistant",timestamp:$t,message:{role:"assistant",content:[{type:"tool_use",id:"s",name:"TaskStop",input:{task_id:"W-1"}}]}}' >> "$tr"
    [ "$1" = stop ] || jq -nc '{type:"user",message:{role:"user",content:[{type:"tool_result",tool_use_id:"s",is_error:true}]}}' >> "$tr"
  fi
  cp "$(roster_of "$r")" "$k"; w="$(bash ./w.sh "$T" "$r" "$SID" "$TMPROOT" "$1" "$tr" | sed -n "s/^$1.wall=//p")"
  cp "$k" "$(roster_of "$r")"; s31_stop "$r" "$tr"; forget_digest "$r"; poke "$r" tick
  printf '%s=%s %s/%s/%s\n' "$1" "$w" "$(s31_reason | /usr/bin/grep -c 'room: T1')" "$(room_says 'FILL T1')" "$(room_orders "$r")"
}
room_three order; room_three stop; room_three refused
rm -f "$tr"
ROOM_TS_EOF
cat > "$ROW/w.sh" <<'ROOM_W_EOF'
set -uo pipefail
T="$1"
. "$T/lib/resolve-roots.sh"
. "$T/lib/assert.sh"
. "$T/lib/bound-marker.sh"
. "$T/lib/roster-row.sh"
. "$T/lib/live-answer.sh"
. "$T/lib/swept-marker.sh"
. "$T/dispatch-preflight.prelude.sh"
. "$T/lib/landed-cost.sh"
room_wall_repo() {  # <name> <open writers> <budget line or ""> -> a task-scale repo with that many writers open
  local r p k=0
  r="$(make_repo "$1" yes)"
  write_attestation "$r" "$SID_A"
  p="$r/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
  sed 's/^scale: wave$/scale: task/' "$p" > "$p.tmp" && mv "$p.tmp" "$p"
  while [ "$k" -lt "$2" ]; do k=$((k + 1)); s22_roster_row "$r" "$SID_A" "W-$k"; done
  [ -z "$3" ] || s22_set_budget "$r" "$3"
  landed_cost 0.1 "$r"
  printf '%s' "$r"
}
NONE="$SANDBOX/.none.jsonl"; mk_transcript "$NONE" none
room_wall() {  # <label> <repo> -> the verdict, and whether the refusal names the scale's cap
  run_gate "$(mk_agent_payload "$SID_A" "$2" "$BRIEF_FULL" "W-NEW" "claude-sonnet-5" "$NONE" "implementor")"
  printf '%s.wall=%s\n' "$1" "$GATE_VERDICT"
  case "$GATE_VERR" in
    *"writers: budget=3 open=3 with-this-dispatch=4"*) printf '%s.cap=3\n' "$1" ;;
    *) printf '%s.cap=\n' "$1" ;;
  esac
}
if [ "$#" -ge 6 ]; then SID_A="$3"; SANDBOX_P="$4"; NONE="$6"; write_attestation "$2" "$SID_A"
  bound_marker "$2" "$SID_A" "$2"/.bionic/docs/plans/*/*.plan.md; room_wall "$5" "$2"; exit 0; fi
room_wall two "$(room_wall_repo room-two 2 "")"
room_wall three "$(room_wall_repo room-three 3 "")"
room_wall person "$(room_wall_repo room-person 3 "writers=5 source=user")"
BIONIC_COUNT="$SANDBOX/reads" room_wall reads "$(room_wall_repo room-reads 1 "")"
printf 'reads.log=%s\n' "$(/usr/bin/grep -c '^log reader_events' "$SANDBOX/reads")"
# room_due: a plan whose setting names three, that many versions past its base, one of its own builders open.
room_due() {  # <name> <versions> -> its repo
  local r p i=0
  r="$(room_wall_repo "$1" 1 "writers=9 source=user")"; p="$r/.bionic/docs/plans/epic-99-test/wave-01-test.plan.md"
  sed "s#|name=W-1|#&plan=$p|#" "$(roster_path "$r" "$SID_A")" > "$p.r" && mv "$p.r" "$(roster_path "$r" "$SID_A")"
  mkdir -p "$r/tests"; printf 'exit 0\n' > "$r/tests/run.sh"; git -C "$r" add tests/run.sh; git -C "$r" commit -qm runner
  awk -v b="$(git -C "$r" rev-parse HEAD)" -v w="$(git -C "$r" symbolic-ref --short HEAD)" \
    '/^(working-branch|base-sha|regression):/ { next } { print } NR == 1 { print "working-branch: " w; print "base-sha: " b; print "regression: 3" }' "$p" > "$p.tmp" && mv "$p.tmp" "$p"
  while [ "$i" -lt "$2" ]; do i=$((i + 1)); echo "$i" >> "$r/v.sh"; git -C "$r" add v.sh; git -C "$r" commit -qm "v$i"; done
  seal_fixture "$p" "$(run_log "$p")"
  printf '%s' "$r"
}
room_starts() {  # <label> <repo> — a builder, a researcher and an agent with no task, each at the real wall
  local k
  for k in builder:implementor researcher:researcher notask:general-purpose; do
    if [ "${k%%:*}" = notask ]; then run_gate "$(mk_agent_payload "$SID_A" "$2" "Say hello.
Expected duration: 5 minutes
Deliverable-waiver: report by message" "say-hello" "claude-sonnet-5" "$NONE" "${k#*:}")"
    else run_gate "$(mk_agent_payload "$SID_A" "$2" "$BRIEF_FULL" "W-${k%%:*}" "claude-sonnet-5" "$NONE" "${k#*:}")"; fi
    printf '%s.%s=%s %s\n' "$1" "${k%%:*}" "$GATE_VERDICT" "$(printf '%s\n%s\n' "$GATE_VERR" "$GATE_REASON" | /usr/bin/grep -o 'a whole run is due: 3 merges stand unproven; it starts once these agents have ended: W-1' | head -1)"
  done
}
room_starts free "$(room_due room-free 2)"
room_starts due "$(room_due room-due 3)"
ROOM_W_EOF
( cd "$ROW" && env -u GIT_CEILING_DIRECTORIES bash ts.sh "$ROOM_TESTS" > ts.out 2> ts.err ); ROOM_TS_RC=$?
( cd "$ROW" && env -u GIT_CEILING_DIRECTORIES bash w.sh "$ROOM_TESTS" > w.out 2> w.err ); ROOM_W_RC=$?
room_get() {
  sed -n "s/^$2=//p" "$ROW/$1" | head -1
}
expect_status "ROOM.0a the tick and stop children ran to the end" 0 "$ROOM_TS_RC"
expect_status "ROOM.0b the dispatch wall child ran to the end" 0 "$ROOM_W_RC"
expect_eq "ROOM.0c precondition: the stop hook's reading is real, a refusal is seen with two writers open" refused "$(room_get ts.out two.stop)"

expect_eq "ROOM.1 two open at task scale: the FILL names ONE row of five ready" "T1" "$(room_get ts.out two.fill)"
expect_eq "ROOM.1b …the stop wall refuses for room" refused "$(room_get ts.out two.stop)"
expect_eq "ROOM.1c …the dispatch wall admits the third writer" allow "$(room_get w.out two.wall)"

expect_eq "ROOM.2 three open at task scale: the FILL names no row" "" "$(room_get ts.out three.fill)"
expect_eq "ROOM.2b …and says so, in one no-FILL line" 1 "$(room_get ts.out three.nofill)"
expect_eq "ROOM.2c …the stop wall does not refuse for room" allowed "$(room_get ts.out three.stop)"
expect_eq "ROOM.2d …the dispatch wall refuses the fourth writer" deny "$(room_get w.out three.wall)"
expect_eq "ROOM.2e …at the scale's cap of three" 3 "$(room_get w.out three.cap)"

expect_eq "ROOM.3 a person's writers=5 with three open: the FILL names two rows" "T1 T2" "$(room_get ts.out person.fill)"
expect_eq "ROOM.3b …the stop wall refuses for room" refused "$(room_get ts.out person.stop)"
expect_eq "ROOM.3c …the dispatch wall admits the fourth" allow "$(room_get w.out person.wall)"
expect_eq "ROOM.3d a person's writers=3 at wave scale with two open: the FILL names one row, as the task cell does" \
  "T1" "$(room_get ts.out wavecap.fill)"

expect_eq "ROOM.7 a launch is admitted on two reads of the log" \
  "allow 2" "$(room_get w.out reads.wall) $(room_get w.out reads.log)"

ROOM_DUE="deny a whole run is due: 3 merges stand unproven; it starts once these agents have ended: W-1"
expect_eq "ROOM.6 AC-33.6 a plan that names three, two versions unproven: the dispatch wall starts a builder, a researcher and an agent with no task" \
  "allow |allow |allow " "$(room_get w.out free.builder)|$(room_get w.out free.researcher)|$(room_get w.out free.notask)"
expect_eq "ROOM.6b AC-33.6 …at three it refuses each of them, saying a whole run is due and who is open" \
  "$ROOM_DUE|$ROOM_DUE|$ROOM_DUE" "$(room_get w.out due.builder)|$(room_get w.out due.researcher)|$(room_get w.out due.notask)"

expect_eq "ROOM.4 one row ready over three slots: the FILL names it" "T1" "$(room_get ts.out idle1.fill)"
expect_eq "ROOM.4b …and names the two idle slots" "IDLE 2 of 3 writer slots — FILL names T1, every row that is ready" "$(room_get ts.out idle1.idle)"
expect_eq "ROOM.4c two rows ready: one slot idle" "IDLE 1 of 3 writer slots — FILL names T1 T2, every row that is ready" "$(room_get ts.out idle2.idle)"
expect_eq "ROOM.4d five rows over three slots: the FILL names three (the cap is not exceeded)" "T1 T2 T3" "$(room_get ts.out full.fill)"
expect_eq "ROOM.4e …and no slot is idle" "" "$(room_get ts.out full.idle)"
expect_eq "ROOM.4f a person's cap at wave scale reads the same: one row ready over three slots, two idle" \
  "IDLE 2 of 3 writer slots — FILL names T1, every row that is ready" "$(room_get ts.out waveidle.idle)"
expect_eq "ROOM.5 at 15 the scheduler's and the reader's state agree, row by row (scheduler/reader)" \
  "T1:active/dispatched T2:landed/landed T3:pending/pending " "$(room_get ts.out agree)"
expect_eq "r-tick.0 precondition: the tick stands the MET, landed writer down" 1 "$(room_get ts.out r-tick.sd)"
expect_eq "r-tick.0b …and writes its patrol order" 1 "$(room_get ts.out r-tick.order)"
expect_eq "r-tick a writer ordered stopped in this tick holds no slot in it: at writers=1 the FILL names the ready row" \
  "T1" "$(room_get ts.out r-tick.fill)"
expect_eq "r-once.0 precondition: the second tick is unchanged" 1 "$(room_get ts.out r-once.unchanged)"
expect_eq "r-once.0b …and the third, changed, stands W-1 down again" 1 "$(room_get ts.out r-once.sd)"
expect_eq "r-once one order over three ticks, the unchanged one included: a name the owner reads ordered gets no second" \
  "1/1/1" "$(room_get ts.out r-once)"
expect_eq "r-lapse.0 precondition: an answer written after the order is printed" 1 "$(room_get ts.out r-lapse.held)"
expect_eq "r-lapse.0b …and a moved fingerprint stands W-1 down again" 1 "$(room_get ts.out r-lapse.sd)"
expect_eq "r-lapse the answered tick writes no order and the lapsed answer gets a new one" "1/1/2" "$(room_get ts.out r-lapse)"

expect_eq "wall, turn end, tick: ordered, stopped, stop refused" \
  "allow 1/1/1 allow 1/1/ deny 0/1/1" "$(room_get ts.out order) $(room_get ts.out stop) $(room_get ts.out refused)"

section "OWNER — one state per open name"

# One roster, ack ledger and orders file hold every case, each name its own row; the owner is run in a child bash that
# sources payload/scripts/lib/roster.sh, the mutant's copy for o-m. Launches are 10:00; times are 2026-12-07 UTC.
newrow owner
OWN_SID=s59
OWN_R="$ROW/roster-$OWN_SID.state"
OWN_LED="$ROW/sweeper-$OWN_SID.state"
OWN_ORD="$ROW/stop-orders-$OWN_SID.state"
own_row() {  # <key=value>... -> one roster row of this session through the production writer
  ( . "$REPO_ROOT/tests/lib/roster-row.sh"
    roster_row_fixture session="$OWN_SID" launched_at=2026-12-07T10:00:00Z subagent_type=bionic:implementor "$@" )
}
own_order() {  # <target> <epoch> <at> [by] [session]
  printf 'stop-order/v1|at=%s|epoch=%s|session=%s|by=%s|target=%s\n' "$3" "$2" "${5-$OWN_SID}" "${4:-patrol}" "$1"
}
{
  own_row name=W-hold agent_id=a01
  own_row name=W-ord agent_id=a02
  own_row name=W-held agent_id=a03
  own_row name=W-held agent_id=a03 "held=2026-12-07T10:06:00Z done fp=f03"
  own_row name=W-early-hold agent_id=a04 "held=2026-12-07T10:02:00Z early fp=f04"
  own_row name=W-old agent_id=a05 launched_at=2026-12-07T09:00:00Z
  own_row name=W-old agent_id=a05b
  own_row name=W-stop agent_id=a06 "held=2026-12-07T10:06:00Z done fp=f06"
  own_row name=W-early agent_id=a07
  own_row name=W-gone agent_id=a08
  own_row name=R-read agent_id=a09 subagent_type=bionic:researcher
  own_row name=W-acked agent_id=a10
  # The recorder appends `restarted_at=` to an identified row (hooks/execution-recorder.sh); roster_row writes none.
  printf '%s|restarted_at=2026-12-07T10:30:00Z\n' "$(own_row name=W-restart agent_id=a11 launched_at=2026-12-07T09:00:00Z)"
} > "$OWN_R"
printf 'sweeper-ledger/v1|event=ack|name=W-acked|at=2026-12-07T10:01:00Z\n' > "$OWN_LED"
{
  printf '# bionic stop orders — schema stop-order/v1 — machine-local, safe to delete\n'
  own_order W-ord 1000 2026-12-07T09:30:00Z
  own_order W-ord 2300 2026-12-07T10:05:00Z
  own_order W-held 2300 2026-12-07T10:05:00Z
  own_order W-early-hold 2300 2026-12-07T10:05:00Z
  own_order W-old 1000 2026-12-07T09:30:00Z
  own_order W-stop 2300 2026-12-07T10:05:00Z
  own_order W-restart 2000 2026-12-07T10:00:00Z
  own_order W-hold 2300 2026-12-07T10:05:00Z orchestrator
  own_order W-hold 2300 2026-12-07T10:05:00Z patrol other-session
} > "$OWN_ORD"
OWN_STOPS="a06 2026-12-07T10:07:00.500Z
W-early 2026-12-07T09:59:00Z"
OWN_PANEL=""
for _n in W-hold W-ord W-held W-early-hold W-old W-early R-read W-acked W-restart; do
  OWN_PANEL="$OWN_PANEL$_n|bionic:implementor|running
"
done
own() {  # <roster.sh> <function> <args>... -> the function's output
  bash -c '. "$1"; shift; "$@"' _ "$@" 2>/dev/null
}
own_state() {  # <owner output> <name> -> `<state> <at>` of that name
  printf '%s\n' "$1" | awk -F'\t' -v n="$2" '$1 == n { print $2 " " $3 }'
}
OWN_LIB="$REPO_ROOT/payload/scripts/lib/roster.sh"
OWN_OUT="$(own "$OWN_LIB" roster_slot_holders "$OWN_R" "$OWN_LED" "$OWN_SID" "$OWN_ORD" "$OWN_STOPS" "$OWN_PANEL")"
OWN_BARE="$(own "$OWN_LIB" roster_slot_holders "$OWN_R" "$OWN_LED" "$OWN_SID" "$OWN_ORD" "$OWN_STOPS" "")"
OWN_PO="$(own "$OWN_LIB" roster_patrol_orders "$OWN_ORD" "$OWN_SID")"

expect_eq "o1 an unordered open writer reads holds" "holds -" "$(own_state "$OWN_OUT" W-hold)"
expect_eq "o1b one line per open name, in roster_open_names' order; the acked name has none" \
  "W-hold W-ord W-held W-early-hold W-old W-stop W-early W-gone R-read W-restart" \
  "$(printf '%s\n' "$OWN_OUT" | awk -F'\t' 'NF == 3 { printf "%s%s", (NR > 1 ? " " : ""), $1 }')"
expect_eq "o2 a patrol order after its launch reads ordered, at the order's at" \
  "ordered 2026-12-07T10:05:00Z" "$(own_state "$OWN_OUT" W-ord)"
expect_eq "o2b roster_patrol_orders keeps a target's latest patrol order by epoch" \
  "W-ord	2300	2026-12-07T10:05:00Z" "$(printf '%s\n' "$OWN_PO" | grep '^W-ord	')"
expect_eq "o2c …and none for an orchestrator's order or another session's" \
  "" "$(printf '%s\n' "$OWN_PO" | grep '^W-hold	')"
expect_eq "o3 a hold stamped after the order reads held, at the hold's stamp" \
  "held 2026-12-07T10:06:00Z" "$(own_state "$OWN_OUT" W-held)"
expect_eq "o3b a hold stamped before the order does not answer it: ordered" \
  "ordered 2026-12-07T10:05:00Z" "$(own_state "$OWN_OUT" W-early-hold)"
expect_eq "o4 an order older than the latest launch reads holds (a new launch voids it)" \
  "holds -" "$(own_state "$OWN_OUT" W-old)"
expect_eq "o5 a stop naming the agent id, later than the launch, reads stopped whatever the order and hold say" \
  "stopped 2026-12-07T10:07:00.500Z" "$(own_state "$OWN_OUT" W-stop)"
expect_eq "o6 a stop earlier than the launch reads by the other rules" "holds -" "$(own_state "$OWN_OUT" W-early)"
expect_eq "o7 a panel lacking the name reads gone" "gone -" "$(own_state "$OWN_OUT" W-gone)"
expect_eq "o7b an empty panel argument is no reading: the same name reads holds" "holds -" "$(own_state "$OWN_BARE" W-gone)"
expect_eq "o8 roster_slot_writers prints the holds and held writers, not the read-only role's name" \
  "W-hold W-held W-old W-early W-restart" \
  "$(own "$OWN_LIB" roster_slot_writers "$OWN_R" "$OWN_LED" "$OWN_SID" "$OWN_ORD" "$OWN_STOPS" "$OWN_PANEL" | tr '\n' ' ' | sed 's/ $//')"
expect_eq "o8b …while the owner itself reads the read-only name holds" "holds -" "$(own_state "$OWN_OUT" R-read)"
expect_eq "o9 a restart after an ack is a launch: an order before it reads holds" "holds -" "$(own_state "$OWN_OUT" W-restart)"

# o-m: the hold compared with the launch instead of the order, so a hold before the order answers it.
OWN_M="$(mutant_tree owner-mutant)/scripts/lib/roster.sh"
sed 's/substr(h, 1, 19) >= substr(o, 1, 19)/substr(h, 1, 19) >= l/' "$OWN_LIB" > "$OWN_M.new" && mv "$OWN_M.new" "$OWN_M"
expect_ne "o-m.0 the mutant differs from the subject" "$(cksum < "$OWN_LIB")" "$(cksum < "$OWN_M")"
OWN_MOUT="$(own "$OWN_M" roster_slot_holders "$OWN_R" "$OWN_LED" "$OWN_SID" "$OWN_ORD" "$OWN_STOPS" "$OWN_PANEL")"
expect_eq "o-m.1 the mutant runs: its unordered writer reads holds" "holds -" "$(own_state "$OWN_MOUT" W-hold)"
expect_eq "o-m.2 under the mutant the early hold reads held, so o3b fails" \
  "held 2026-12-07T10:02:00Z" "$(own_state "$OWN_MOUT" W-early-hold)"

section "ONE-PASS — which names are writers is asked once, whatever the number held"

# The turn end's two slot reads, roster_slot_writers and fill_gate_owed over its answer, on rosters of 1, 2 and 10
# writers held since their patrol orders, each bound to a task that writes, beside a running writer, a read-only role and
# a walk's agent under a role that can write. PATH shims log every program
# the libraries start by name; a per-name question shows as starts that grow with the number held.
OP_SHIM="$TMPROOT/one-pass-shim"
mkdir -p "$OP_SHIM"
for _p in awk cat grep wc tr sed sort head tail cut; do
  printf '#!/bin/sh\necho %s >> "$OP_LOG"\nexec %s "$@"\n' "$_p" "$(PATH=/usr/bin:/bin command -v "$_p")" > "$OP_SHIM/$_p"
  chmod +x "$OP_SHIM/$_p"
done
op_world() {  # <held> -> the folder holding the roster, ack ledger and orders
  local d="$TMPROOT/one-pass-$1" i=1
  mkdir -p "$d"
  : > "$d/led"
  printf '%s\n' '## Tasks' '' '| id | step | kind | task | waits-on | size | serves | files | artifact |' '|---|---|---|---|---|---|---|---|---|' \
    '| T1 | 4 | build | Build it. | — | 30 | REQ-1 | lib/a.sh | — |' '| T2 | 4 | walk | Walk it. | — | 30 | REQ-1 | .bionic/docs/record/w.md | — |' > "$d/p.plan.md"
  {
    own_row name=W-walk agent_id=b3 plan="$d/p.plan.md" row=T2
    while [ "$i" -le "$1" ]; do
      own_row name="W-$i" agent_id="a$i" plan="$d/p.plan.md" row=T1
      own_row name="W-$i" agent_id="a$i" "held=2026-12-07T10:06:00Z kept fp=f$i" plan="$d/p.plan.md" row=T1
      i=$((i + 1))
    done
    own_row name=W-run agent_id=b1
    own_row name=R-read agent_id=b2 subagent_type=bionic:researcher
  } > "$d/roster"
  i=1
  while [ "$i" -le "$1" ]; do own_order "W-$i" 2300 2026-12-07T10:05:00Z; i=$((i + 1)); done > "$d/orders"
  printf '%s' "$d"
}
op_read() {  # <lib dir> <world> -> `<writers>|<owed>|<starts>`
  local out
  : > "$2/starts"
  out="$(OP_LOG="$2/starts" PATH="$OP_SHIM:$PATH" bash -c '. "$1/roster.sh"; . "$1/fill.sh"
    w="$(roster_slot_writers "$2/roster" "$2/led" "$3" "$2/orders")"
    printf "%s|%s" "$(printf "%s" "$w" | tr "\n" " ")" "$(printf "%s" "$w" | fill_gate_owed "" "$2/roster" "$3")"' \
    _ "$1" "$2" "$OWN_SID" 2>/dev/null)"
  printf '%s|%s' "$out" "$(wc -l < "$2/starts" | tr -d ' ')"
}
OP_LIB="$REPO_ROOT/payload/scripts/lib"
OP_W1="$(op_world 1)"; OP_W2="$(op_world 2)"; OP_W10="$(op_world 10)"
OP_1="$(op_read "$OP_LIB" "$OP_W1")"; OP_2="$(op_read "$OP_LIB" "$OP_W2")"; OP_10="$(op_read "$OP_LIB" "$OP_W10")"
expect_eq "op1 one held: the held writer and the running one are the writers, both owed, the walk's agent none" "W-1 W-run|2" "${OP_1%|*}"
expect_eq "op2 ten held: the ten and the running one, in roster order, all owed" \
  "W-1 W-2 W-3 W-4 W-5 W-6 W-7 W-8 W-9 W-10 W-run|11" "${OP_10%|*}"
expect_true "op3 precondition: the shims counted the reads' program starts" test "${OP_1##*|}" -gt 0
expect_eq "op4 the starts are the same at one, two and ten held" \
  "${OP_1##*|} ${OP_1##*|} ${OP_1##*|}" "${OP_1##*|} ${OP_2##*|} ${OP_10##*|}"

# An agent that has ended still holds its slot, and is owed nothing till it is sent back.
op_end() { printf 'turn-end/v1|at=2026-12-07T10:20:00Z|session=%s|name=%s|agent_id=a|state=UNJUDGED\n' "$OWN_SID" "$2" >> "$1/roster"; }  # <world> <name>
for i in 1 2 3; do op_end "$OP_W10" "W-$i"; done; OP_E10="$(op_read "$OP_LIB" "$OP_W10")"
expect_eq "op4b three of the ten ended: the same writers hold a slot, three fewer are owed, and the starts are the same" "${OP_10%%|*}|8|${OP_10##*|}" "$OP_E10"
/usr/bin/grep '|name=W-3|' "$OP_W10/roster" | /usr/bin/grep '^roster-state/' | tail -1 | sed 's/|status=[^|]*/|status=duplicate-start/' >> "$OP_W10/roster"
expect_eq "op4c …one of them back at work: owed again" "${OP_10%%|*}|9|${OP_10##*|}" "$(op_read "$OP_LIB" "$OP_W10")"
rm -r "$OP_W10"; OP_W10="$(op_world 10)"

# The edge answers stay: with no roster to read every name is a writer, and no names print none.
op_edge() {  # <roster path> <names> -> the names form, space-joined
  bash -c '. "$1/roster.sh"; printf "%s" "$3" | roster_writer_names "$2" | tr "\n" " "' _ "$OP_LIB" "$1" "$2" 2>/dev/null
}
ln -s "$OP_W1/roster" "$TMPROOT/one-pass-link"
expect_eq "op5 the roster read: the read-only role is left out" "W-1 " "$(op_edge "$OP_W1/roster" "W-1
R-read")"
expect_eq "op5b no roster file: both names are writers" "W-1 R-read " "$(op_edge "$TMPROOT/no-roster" "W-1
R-read")"
expect_eq "op5c a roster that is a link: both names are writers" "W-1 R-read " "$(op_edge "$TMPROOT/one-pass-link" "W-1
R-read")"
expect_eq "op5d no names: the names form prints none" "" "$(op_edge "$OP_W1/roster" "")"
op_owed_bare() {  # <drop the names form: 1|0> -> fill_gate_owed over W-1 and R-read
  bash -c '. "$1/roster.sh"; . "$1/fill.sh"; [ "$3" = 1 ] && unset -f roster_writer_names
    printf "W-1\nR-read\n" | fill_gate_owed "" "$2/roster" s59' _ "$OP_LIB" "$OP_W1" "$1" 2>/dev/null
}
expect_eq "op6 fill_gate_owed counts the writers alone" "1" "$(op_owed_bare 0)"
expect_eq "op6b …and without the names form every name counts, as its guard says" "2" "$(op_owed_bare 1)"

# op-m: roster_slot_writers asks per name again, as it did before the one pass.
OP_M="$(mutant_tree one-pass-mutant)/scripts/lib"
sed 's/^  printf .%s. "\$taking" | roster_writer_names "\${1:-}"$/  printf "%s" "$taking" | while IFS= read -r nm; do printf "%s\\n" "$nm" | roster_writer_names "${1:-}"; done/' \
  "$OP_LIB/roster.sh" > "$OP_M/roster.sh"
expect_ne "op-m.0 the mutant differs from the subject" "$(cksum < "$OP_LIB/roster.sh")" "$(cksum < "$OP_M/roster.sh")"
OP_M1="$(op_read "$OP_M" "$OP_W1")"; OP_M10="$(op_read "$OP_M" "$OP_W10")"
expect_eq "op-m.1 the mutant runs: the same writers and owed at ten held" "${OP_10%|*}" "${OP_M10%|*}"
expect_ne "op-m.2 under the mutant the starts grow with the number held, so op4 fails" "${OP_M1##*|}" "${OP_M10##*|}"

section "REFUSAL-NAMES — the dispatch wall counts writers through the owner and names each holder"

# The real wall over tests/dispatch-preflight.prelude.sh, in a child bash that prints `key=value` lines. A person's cap of
# one; W-A holds its row, W-B was ordered stood down by the patrol after its launch, W-C was ordered and then held; the
# ListAgents answer reads W-A and W-C idle. The mutant wall counts roster_open_names in the owner's place.
newrow refusal
cat > "$ROW/rn.sh" <<'RN_EOF'
set -uo pipefail
T="$1"
. "$T/lib/resolve-roots.sh"
. "$T/lib/assert.sh"
. "$T/dispatch-preflight.prelude.sh"
rn_row() {  # <repo> <name> <row> [held]
  roster_row_no_plan status=intended "session=$SID_A" "name=$2" agent_id= launched_at=2026-09-02T00:00:00Z \
    subagent_type=implementor model= "deliverable=/tmp/d-$2" "tool_use_id=t-$2" "row=$3" ${4:+"held=$4"} \
    >> "$(roster_path "$1" "$SID_A")"
}
rn_order() {  # <repo> <target>
  printf 'stop-order/v1|at=2026-09-02T01:00:00Z|epoch=1756774800|session=%s|by=patrol|target=%s\n' "$SID_A" "$2" \
    >> "$1/.bionic/tmp/stop-orders-$SID_A.state"
}
rn_case() {  # <label> <gate> [brief]
  local r
  r="$(make_repo "rn-$1" yes)"; write_attestation "$r" "$SID_A"; mkdir -p "$r/.bionic/tmp"
  rn_row "$r" W-A T1
  rn_row "$r" W-B T2; rn_order "$r" W-B
  rn_row "$r" W-C T3; rn_order "$r" W-C; rn_row "$r" W-C T3 "2026-09-02T02:00:00Z waiting fp=f1"
  s22_set_budget "$r" "writers=1 source=user"
  mk_transcript "$SANDBOX/rn-$1.jsonl" fresh W-A:idle W-B:running W-C:idle
  GATE="$2"
  run_gate "$(mk_agent_payload "$SID_A" "$r" "${3:-$BRIEF_FULL}" "W-NEW" "claude-sonnet-5" "$SANDBOX/rn-$1.jsonl" "implementor")"
  printf '%s.verdict=%s\n' "$1" "$GATE_VERDICT"
  printf '%s.fixes=%s\n' "$1" "$(printf '%s\n' "$GATE_REASON" | /usr/bin/grep -c 'Fix: ' || true)"
  printf '%s.faults=%s\n' "$1" "$(printf '%s\n' "$GATE_REASON" | /usr/bin/grep -c 'names no deliverable' || true)"
  printf '%s.writers=%s\n' "$1" "$(printf '%s\n' "$GATE_VERR" | /usr/bin/grep -m1 -o 'writers: budget=[^ ]* open=[^ ]* with-this-dispatch=[^ ]*')"
  printf '%s.open=%s\n' "$1" "$(printf '%s\n%s\n' "$GATE_VERR" "$GATE_REASON" | sed -n 's/^    open: \([^—]*\) — once it has landed, close it: bash .* ack .*$/\1/p' | awk '!seen[$0]++' | tr '\n' ';')"
}
RN_REAL="$GATE"
rn_case real "$RN_REAL"
rn_case mutant "$2"
rn_case pooled "$RN_REAL" "Your task: review the wave.
Expected duration: 20 minutes"
RN_EOF
RN_M="$(mutant_tree refusal-mutant)"; mkdir -p "$RN_M/hooks"
ln -s "$REPO_ROOT"/hooks/* "$RN_M/hooks/" && ln -s "$REPO_ROOT/payload" "$RN_M/payload"
sed 's/^  w="$(roster_slot_writers /  w="$(roster_open_names /' "$REPO_ROOT/payload/scripts/lib/fill.sh" > "$RN_M/scripts/lib/fill.sh"
( cd "$ROW" && env -u GIT_CEILING_DIRECTORIES bash rn.sh "$ROOM_TESTS" "$RN_M/hooks/dispatch-preflight.sh" > rn.out 2> rn.err ); RN_RC=$?
rn_get() { sed -n "s/^$1=//p" "$ROW/rn.out" | head -1; }
expect_status "RN.0 the wall child ran to the end" 0 "$RN_RC"
expect_eq "RN.1 one holding writer at a cap of one: a writer dispatch is denied" deny "$(rn_get real.verdict)"
expect_eq "RN.1b …counting the holds and the held writer, not the ordered one" \
  "writers: budget=1 open=2 with-this-dispatch=3" "$(rn_get real.writers)"
expect_eq "RN.2 the refusal names each holder with its row and state, the idle ones included, the ordered W-B not" \
  "W-A (row T1, holds);W-C (row T3, held);" "$(rn_get real.open)"
# RN.3: the budget fault pooled with the brief's faults still names each holder, and still carries no Fix: block.
expect_eq "RN.3 a budget fault pooled with a brief fault is one denial" deny "$(rn_get pooled.verdict)"
expect_eq "RN.3b …the brief's fault rides beside it, so the refusal is pooled" 1 "$(rn_get pooled.faults)"
expect_eq "RN.3c …and names each holder, as the lone budget fault does" \
  "W-A (row T1, holds);W-C (row T3, held);" "$(rn_get pooled.open)"
expect_eq "RN.3d …with no Fix: block for any fault" 0 "$(rn_get pooled.fixes)"
expect_ne "RN-m.0 the mutant differs from the count the wall asks" "$(cksum < "$REPO_ROOT/payload/scripts/lib/fill.sh")" \
  "$(cksum < "$RN_M/scripts/lib/fill.sh")"
expect_eq "RN-m.1 the mutant runs: it denies too" deny "$(rn_get mutant.verdict)"
expect_ne "RN-m.2 counting roster_open_names without the owner names the ordered W-B, so RN.2 fails under it" \
  "W-A (row T1, holds);W-C (row T3, held);" "$(rn_get mutant.open)"

finish
