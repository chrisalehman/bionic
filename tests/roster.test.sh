#!/bin/bash
# ROSTER ROW — the writer's own round-trip.
# `payload/scripts/lib/roster.sh` is the one writer of the `roster-state/v1` row, and what is written is what is read back. A pipe in a value would forge a segment on a line every reader parses by key: `re_executes=`, the one field compared character for character against a typed command, carries it percent-encoded; every other field keeps the fold to a space.
# NOT THE READERS: `_run_is_declared` is tests/background-suite-guard.test.sh §B13's, the lift is tests/dispatch-preflight.test.sh's, `adopt`'s re-write is tests/session-poker.test.sh's. Hermetic: the library is sourced into a clean subshell; no repo, roster file or hook.
# Usage: bash tests/roster.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
# R6's MET marker, written by hooks/landing-gate.sh's own function: no suite hand-writes it.
. "$(dirname "$0")/lib/swept-marker.sh"

ROSTER_SH="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/roster.sh"

# The library is sourced once, never into this suite's own shell: a private `roster_row` or `live_ids_of_name` in a test file is the shadow tests/fail-direction-table.test.sh warns about.
lib() {
  bash -c '. "$1"; shift; "$@"' _ "$ROSTER_SH" "$@"
}

field_of_row() {
  printf '%s' "$1" | tr '|' '\n' | grep "^$2=" | head -1 | cut -d= -f2-
}

# The readers' decode (lib/gate.sh, lib/walls.sh): `%7C` first, then `%25`, the escape's reverse.
roster_pipe_unescape() {  # <stored value> -> the value as its author typed it
  local v="${1//\%7C/|}"
  printf '%s' "${v//\%25/%}"
}

count_fields() {
  printf '%s' "$1" | tr '|' '\n' | grep -c "^$2\$" | tr -d ' '
}

section "R1 — the escape pair is a bijection on the values a run can hold"

# The consumer's own command (the jest case): a pipe inside single quotes and regex backslashes, which is why the escape is percent, not backslash.
R1_JEST="npx jest --testPathPattern='(a|b)\\.spec\\.ts\$'"
R1_ENC="$(lib roster_pipe_escape "$R1_JEST")"
expect_eq "R1a the pipe leaves the value as %7C" \
  "npx jest --testPathPattern='(a%7Cb)\\.spec\\.ts\$'" "$R1_ENC"
expect_eq "R1b …and it decodes back to the exact command" "$R1_JEST" \
  "$(roster_pipe_unescape "$R1_ENC")"

# The escape character is escaped too: otherwise a command holding the literal %7C would decode into one holding a pipe.
R1_PCT='printf "50%% done" | tee %7C'
R1_PENC="$(lib roster_pipe_escape "$R1_PCT")"
expect_absent "R1c an encoded value carries no bare pipe" "|" "$R1_PENC"
expect_eq "R1d …and a literal %7C in the command survives as itself" "$R1_PCT" \
  "$(roster_pipe_unescape "$R1_PENC")"

R1_PLAIN="npx jest --testPathPatterns 'x'"
expect_eq "R1e a value with neither pipe nor percent is untouched" "$R1_PLAIN" \
  "$(lib roster_pipe_escape "$R1_PLAIN")"
expect_eq "R1f …and decoding it is the same no-op" "$R1_PLAIN" \
  "$(roster_pipe_unescape "$R1_PLAIN")"

section "R2 — re_executes= round-trips its own delimiter through the row"

R2_ROW="$(lib roster_row status=intended session=s1 name=w-t4 agent_id=a000 \
  launched_at=2026-09-22T00:00:00Z subagent_type=implementor model=opus \
  deliverable= source=declared duration= progress= claims= cadence= absent= waiver= \
  "re_executes=$R1_JEST" tool_use_id=toolu_x plan=none)"

expect_nonempty "R2a the writer emitted a row" "$R2_ROW"
expect_eq "R2b the row is ONE line" "1" "$(printf '%s\n' "$R2_ROW" | wc -l | tr -d ' ')"
expect_eq "R2c the field carries the ESCAPED command, not the typed one" \
  "npx jest --testPathPattern='(a%7Cb)\\.spec\\.ts\$'" "$(field_of_row "$R2_ROW" re_executes)"
expect_eq "R2d …and decoding that field gives back exactly what was written" \
  "$R1_JEST" "$(roster_pipe_unescape "$(field_of_row "$R2_ROW" re_executes)")"

expect_eq "R2e the value forged no segment of its own" "0" "$(count_fields "$R2_ROW" 'b)\\.spec\\.ts\$=')"
expect_eq "R2f every field of the row is a key=value" "0" \
  "$(printf '%s' "$R2_ROW" | tr '|' '\n' | sed 1d | grep -cv '^[a-z_]*=' | tr -d ' ')"

section "R3 — every OTHER field still folds the pipe, and a plain row is byte-identical"

R3_ROW="$(lib roster_row status=intended session=s1 name=w-t4 agent_id=a000 \
  launched_at= subagent_type= model= "deliverable=rec|status=landed|name=ghost.md" \
  source= duration= progress= claims= cadence= absent= waiver= tool_use_id= plan=none)"
expect_eq "R3a a pipe in deliverable= is still folded to a space" \
  "rec status=landed name=ghost.md" "$(field_of_row "$R3_ROW" deliverable)"
expect_eq "R3b …so the forged status= is not a segment" "0" \
  "$(count_fields "$R3_ROW" 'status=landed')"
expect_eq "R3c …and the real one still is, exactly once" "1" \
  "$(count_fields "$R3_ROW" 'status=intended')"

R3_PLAIN="$(lib roster_row status=confirmed session=s1 name=w-t4 agent_id=a000 \
  launched_at=2026-09-22T00:00:00Z subagent_type=implementor model=opus \
  deliverable=rec/x.md source=declared duration= progress= claims= cadence= absent= \
  waiver= "re_executes=\`npx jest --testPathPatterns 'x'\`" tool_use_id=toolu_x plan=none)"
expect_contains "R3d a run with no pipe lands on the row verbatim" \
  "re_executes=\`npx jest --testPathPatterns 'x'\`" "$R3_PLAIN"
expect_absent "R3e …and nothing was percent-encoded into it" "%" "$R3_PLAIN"

section "R4 — the writer's refusals are unchanged"

# R2 and R3 would pass against a writer that had stopped refusing anything, so the two refusals that make `roster_row` the one writer are driven beside them.
lib roster_row status=intended "ts=2026-09-22" >/dev/null 2>&1
expect_status "R4a an unrecognised key is still a refusal" "2" "$?"
lib roster_row status=intended barewordarg >/dev/null 2>&1
expect_status "R4b a bare word is still a refusal" "2" "$?"

section "R5 — the two audit keys a successor row carries (wave-20 T9, REQ-4, AC-4.2/4.4)"

# `extend` records its reason as data (`extended=`), not in `claims=`, which the sweeper hands to `pgrep -f`. Both keys present-if-passed: a row naming neither is the plain row, byte for byte.
R5_BASE=(status=identified session=s1 name=w-t9 agent_id=a9 launched_at=2026-09-23T00:00:00Z
  subagent_type=bionic:implementor model=opus deliverable=rec/x.md source=declared duration=
  progress= claims=worker-proc cadence= absent= waiver= tool_use_id=toolu_x plan=none)
R5_PLAIN="$(lib roster_row "${R5_BASE[@]}")"
R5_AM="$(lib roster_row "${R5_BASE[@]}" "amended=2026-09-23T01:00:00Z the fix touches b")"
R5_EX="$(lib roster_row "${R5_BASE[@]}" "extended=2026-09-23T01:00:00Z retry .* (x|y)")"
expect_absent "R5a a row that names neither carries neither" "amended=" "$R5_PLAIN$(printf '%s' "$R5_PLAIN" | grep -o 'extended=')"
expect_contains "R5b amended= is written when passed" "|amended=2026-09-23T01:00:00Z the fix touches b|" "$R5_AM"
expect_contains "R5c extended= is written when passed, its pipe folded like every prose field" \
  "|extended=2026-09-23T01:00:00Z retry .* (x y)|" "$R5_EX"
expect_contains "R5d …and claims= is whatever the caller passed, untouched by it" "|claims=worker-proc|" "$R5_EX"
expect_eq "R5e the keys sit before tool_use_id=, after the instrument fields: the row minus them is the plain row" \
  "$R5_PLAIN" "$(printf '%s' "$R5_AM" | sed 's/|amended=[^|]*//')"

section "R5h — the hold and the done marker are row keys (wave-24 T7, REQ-4 AC-4.3; D1, D3; A-orch-4)"

# `hold` records `held=<at> <reason> fp=<fp>` and a brief's `Done marker:` lifts to `done=<path>`; both present-if-passed.
R5H_HELD="$(lib roster_row "${R5_BASE[@]}" "held=2026-10-03T01:00:00Z idle | on purpose fp=2026-09-23T00:00:00Z:1790000000:1")"
R5H_DONE="$(lib roster_row "${R5_BASE[@]}" "done=rec/x.done")"
expect_contains "R5h-a held= is written when passed, its pipe folded" \
  "|held=2026-10-03T01:00:00Z idle   on purpose fp=2026-09-23T00:00:00Z:1790000000:1|" "$R5H_HELD"
expect_contains "R5h-b done= is written when passed" "|done=rec/x.done|" "$R5H_DONE"
expect_absent "R5h-c a row that names neither carries neither" "held=" \
  "$R5_PLAIN$(printf '%s' "$R5_PLAIN" | grep -o 'done=')"
expect_eq "R5h-d the row minus held= is the plain row" \
  "$R5_PLAIN" "$(printf '%s' "$R5H_HELD" | sed 's/|held=[^|]*//')"
expect_eq "R5h-e the row minus done= is the plain row" \
  "$R5_PLAIN" "$(printf '%s' "$R5H_DONE" | sed 's/|done=[^|]*//')"
lib roster_row "${R5_BASE[@]}" "helds=x" >/dev/null
expect_status "R5h-f a near-miss key is still refused" "2" "$?"

section "R6 — live_ids_of_name asks the one close predicate (epic-23 wave-20 T17, REQ-10; D10)"

# `live_ids_of_name` closes a name only on an ack taken after its latest launch (`roster_open_names`); discharging it on a MET marker would read a MET-but-unacked agent as gone.
# An id is discharged by an ack stamped later than its row's `launched_at=`; the ledger is `sweeper-<sid>.state`. A temp directory, not the no-file shape of R0-R4: the function reads a file.
R6_DIR="$(mktemp -d "${TMPDIR:-/tmp}/roster-r6.XXXXXX")"
trap 'rm -rf "$R6_DIR"' EXIT
r6_row() {
  lib roster_row status=intended session=s1 name="$2" agent_id= launched_at="$4" \
    subagent_type=implementor model=opus deliverable= source=declared duration= progress= \
    claims= cadence= absent= waiver= tool_use_id=toolu_r6 plan=none >> "$1"
  lib roster_row status=identified session=s1 name="$2" agent_id="$3" launched_at="$4" \
    subagent_type=implementor model=opus deliverable= source=declared duration= progress= \
    claims= cadence= absent= waiver= tool_use_id=toolu_r6 plan=none >> "$1"
}
r6_ack() {
  printf 'sweeper-ledger/v1|event=ack|at=%s|epoch=0|pid=1|session=s1|name=%s|by=patrol|reason=landed\n' \
    "$2" "$3" >> "$1"
}
r6_met() {
  swept_marker_write "$1" "$2" s1 "$3" "$4" MET
}
r6_ids() {
  ROSTER_FILE="$1/roster-s1.state" lib live_ids_of_name "$2" | tr '\n' ' ' | sed 's/ $//'
}

mkdir -p "$R6_DIR/met"
r6_row "$R6_DIR/met/roster-s1.state" w-met a-met-1 2026-09-01T00:00:00Z
r6_met "$R6_DIR/met/roster-s1.state" 2026-09-01T01:00:00Z w-met a-met-1
expect_eq "R6a a MET marker with no ack discharges nothing: the id is still live" \
  "a-met-1" "$(r6_ids "$R6_DIR/met" w-met)"

mkdir -p "$R6_DIR/acked"
r6_row "$R6_DIR/acked/roster-s1.state" w-acked a-acked-1 2026-09-01T00:00:00Z
r6_ack "$R6_DIR/acked/sweeper-s1.state" 2026-09-01T01:00:00Z w-acked
expect_eq "R6b an ack after the launch discharges the name: nothing is live" \
  "" "$(r6_ids "$R6_DIR/acked" w-acked)"

mkdir -p "$R6_DIR/again"
r6_row "$R6_DIR/again/roster-s1.state" w-again a-again-1 2026-09-01T00:00:00Z
r6_ack "$R6_DIR/again/sweeper-s1.state" 2026-09-01T01:00:00Z w-again
r6_row "$R6_DIR/again/roster-s1.state" w-again a-again-2 2026-09-01T02:00:00Z
expect_eq "R6c acked, then dispatched again: only the id launched after the ack is live" \
  "a-again-2" "$(r6_ids "$R6_DIR/again" w-again)"

# Paired positive: two ids of one name, neither acked, are both live.
mkdir -p "$R6_DIR/twin"
r6_row "$R6_DIR/twin/roster-s1.state" w-twin a-twin-1 2026-09-01T00:00:00Z
r6_row "$R6_DIR/twin/roster-s1.state" w-twin a-twin-2 2026-09-01T02:00:00Z
expect_eq "R6d two unacked ids of one name are both live (the ambiguity)" \
  "a-twin-1 a-twin-2" "$(r6_ids "$R6_DIR/twin" w-twin)"

# Strictly later: an ack in the launch's own second cannot be ordered against it, and the safe direction is live.
mkdir -p "$R6_DIR/same"
r6_row "$R6_DIR/same/roster-s1.state" w-same a-same-1 2026-09-01T00:00:00Z
r6_ack "$R6_DIR/same/sweeper-s1.state" 2026-09-01T00:00:00Z w-same
expect_eq "R6e an ack stamped in the launch's own second discharges nothing" \
  "a-same-1" "$(r6_ids "$R6_DIR/same" w-same)"

mkdir -p "$R6_DIR/link"
r6_row "$R6_DIR/link/roster-s1.state" w-link a-link-1 2026-09-01T00:00:00Z
r6_ack "$R6_DIR/link/real-ledger" 2026-09-01T01:00:00Z w-link
ln -s "$R6_DIR/link/real-ledger" "$R6_DIR/link/sweeper-s1.state"
expect_eq "R6f a symlinked ledger closes nothing" \
  "a-link-1" "$(r6_ids "$R6_DIR/link" w-link)"

section "R7 — roster_open_names takes the LATEST launch, not the last row in file order (epic-23 wave-20 T20b, C7)"

# A name's launch is its latest `launched_at`, not its last row on disk: adoption can append a predecessor's older-stamped row after a fresher one, and a `born` from the last row would let an ack between the stamps close a name still open.
R7_DIR="$(mktemp -d "${TMPDIR:-/tmp}/roster-r7.XXXXXX")"
trap 'rm -rf "$R6_DIR" "$R7_DIR"' EXIT  # one trap for both: a second `trap … EXIT` replaces the first
r7_open() {
  lib roster_open_names "$1/roster-s1.state" "$1/sweeper-s1.state" | tr '\n' ' ' | sed 's/ $//'
}

mkdir -p "$R7_DIR/outoforder"
r6_row "$R7_DIR/outoforder/roster-s1.state" w-outoforder a-outoforder-1 2026-09-01T05:00:00Z
r6_row "$R7_DIR/outoforder/roster-s1.state" w-outoforder a-outoforder-2 2026-09-01T01:00:00Z
r6_ack "$R7_DIR/outoforder/sweeper-s1.state" 2026-09-01T02:00:00Z w-outoforder
expect_eq "R7a the name stays open: the ack (02:00) is not later than the LATEST launch (05:00), whichever row is last on disk" \
  "w-outoforder" "$(r7_open "$R7_DIR/outoforder")"

mkdir -p "$R7_DIR/infileorder"
r6_row "$R7_DIR/infileorder/roster-s1.state" w-infileorder a-infileorder-1 2026-09-01T01:00:00Z
r6_row "$R7_DIR/infileorder/roster-s1.state" w-infileorder a-infileorder-2 2026-09-01T05:00:00Z
r6_ack "$R7_DIR/infileorder/sweeper-s1.state" 2026-09-01T02:00:00Z w-infileorder
expect_eq "R7b …and stays open when the fresher launch is already last on disk (the control)" \
  "w-infileorder" "$(r7_open "$R7_DIR/infileorder")"

section "R8 — an unreadable stamp on ANY live row of a name keeps it open, in either file order (epic-23 wave-20 T20c, review R2-2)"

# An unreadable stamp on any live row makes `born` unreadable, in either order, or an ack between a well-formed older launch and a later unreadable row would close the name. The writers cannot produce the empty stamp; a hand-edited or legacy row can.
mkdir -p "$R7_DIR/unread"
r6_row "$R7_DIR/unread/roster-s1.state" unread a-unread-1 2026-09-01T01:00:00Z
r6_row "$R7_DIR/unread/roster-s1.state" unread a-unread-2 ""
r6_ack "$R7_DIR/unread/sweeper-s1.state" 2026-09-01T02:00:00Z unread
expect_eq "R8a the review's fixture: a later live row with an unreadable stamp keeps the name open (fail closed)" \
  "unread" "$(r7_open "$R7_DIR/unread")"

mkdir -p "$R7_DIR/unreadfirst"
r6_row "$R7_DIR/unreadfirst/roster-s1.state" unreadfirst a-unreadfirst-1 "not-a-time"
r6_row "$R7_DIR/unreadfirst/roster-s1.state" unreadfirst a-unreadfirst-2 2026-09-01T01:00:00Z
r6_ack "$R7_DIR/unreadfirst/sweeper-s1.state" 2026-09-01T02:00:00Z unreadfirst
expect_eq "R8b …and in the other file order: an unreadable stamp seen first sticks (the order control)" \
  "unreadfirst" "$(r7_open "$R7_DIR/unreadfirst")"

mkdir -p "$R7_DIR/readable"
r6_row "$R7_DIR/readable/roster-s1.state" readable a-readable-1 2026-09-01T00:30:00Z
r6_row "$R7_DIR/readable/roster-s1.state" readable a-readable-2 2026-09-01T01:00:00Z
r6_ack "$R7_DIR/readable/sweeper-s1.state" 2026-09-01T02:00:00Z readable
expect_eq "R8c …while the same history with every stamp readable is closed by the ack (the row discriminates)" \
  "" "$(r7_open "$R7_DIR/readable")"

section "R9 — a restart after an ack holds the name open by its restarted_at, not by moving launched_at (epic-23 wave-20 T20c, critic C2-2)"

# A restart (a SubagentStart for an id an ack closed) holds a slot, but `launched_at` stays the contract's launch and the recorder writes the restart's time as `restarted_at=`; the close predicate takes occupancy from it when present.
r9_restart_row() {
  printf '%s|restarted_at=%s\n' "$(lib roster_row status=identified session=s1 name="$2" agent_id="$3" \
    launched_at="$4" subagent_type=implementor model=opus deliverable= source=declared duration= \
    progress= claims= cadence= absent= waiver= tool_use_id=toolu_r6 plan=none)" "$5" >> "$1"
}
mkdir -p "$R7_DIR/restart"
r6_row "$R7_DIR/restart/roster-s1.state" w-restart a-restart-1 2026-09-01T01:00:00Z
r6_ack "$R7_DIR/restart/sweeper-s1.state" 2026-09-01T02:00:00Z w-restart
r9_restart_row "$R7_DIR/restart/roster-s1.state" w-restart a-restart-1 2026-09-01T01:00:00Z 2026-09-01T03:00:00Z
expect_eq "R9a a restart row whose restarted_at postdates the ack holds the name open — though its launched_at does not" \
  "w-restart" "$(r7_open "$R7_DIR/restart")"

mkdir -p "$R7_DIR/norestart"
r6_row "$R7_DIR/norestart/roster-s1.state" w-norestart a-norestart-1 2026-09-01T01:00:00Z
r6_ack "$R7_DIR/norestart/sweeper-s1.state" 2026-09-01T02:00:00Z w-norestart
r6_row "$R7_DIR/norestart/roster-s1.state" w-norestart a-norestart-1 2026-09-01T01:00:00Z
expect_eq "R9b …the same history with no restarted_at is closed by the ack (the control)" \
  "" "$(r7_open "$R7_DIR/norestart")"

mkdir -p "$R7_DIR/restartacked"
r6_row "$R7_DIR/restartacked/roster-s1.state" w-racked a-racked-1 2026-09-01T01:00:00Z
r9_restart_row "$R7_DIR/restartacked/roster-s1.state" w-racked a-racked-1 2026-09-01T01:00:00Z 2026-09-01T03:00:00Z
r6_ack "$R7_DIR/restartacked/sweeper-s1.state" 2026-09-01T04:00:00Z w-racked
expect_eq "R9c …and an ack after the restart closes the restarted name (the close still works)" \
  "" "$(r7_open "$R7_DIR/restartacked")"

section "R10 — live_ids_of_name discharges by the occupancy stamp, not launched_at alone (epic-23 wave-20 T20d, review R3-1)"

# `live_ids_of_name` is the per-id half of the predicate R9 pins, so it too discharges a restarted id by `restarted_at`.
mkdir -p "$R7_DIR/restartid"
r6_row "$R7_DIR/restartid/roster-s1.state" w-restartid a-restartid-1 2026-09-01T01:00:00Z
r6_ack "$R7_DIR/restartid/sweeper-s1.state" 2026-09-01T02:00:00Z w-restartid
r9_restart_row "$R7_DIR/restartid/roster-s1.state" w-restartid a-restartid-1 2026-09-01T01:00:00Z 2026-09-01T03:00:00Z
expect_eq "R10a a restarted id after an ack is live under live_ids_of_name too (occupancy stamp, not launched_at)" \
  "a-restartid-1" "$(r6_ids "$R7_DIR/restartid" w-restartid)"

# A restarted id plus a fresh re-dispatch under one name: both must read live, or the ambiguity refusal and the same-name guard see the name occupied once.
mkdir -p "$R7_DIR/restarttwin"
r6_row "$R7_DIR/restarttwin/roster-s1.state" w-restarttwin a-restarttwin-1 2026-09-01T01:00:00Z
r6_ack "$R7_DIR/restarttwin/sweeper-s1.state" 2026-09-01T02:00:00Z w-restarttwin
r9_restart_row "$R7_DIR/restarttwin/roster-s1.state" w-restarttwin a-restarttwin-1 2026-09-01T01:00:00Z 2026-09-01T03:00:00Z
r6_row "$R7_DIR/restarttwin/roster-s1.state" w-restarttwin a-restarttwin-2 2026-09-01T04:00:00Z
expect_eq "R10b …and a fresh re-dispatch after the restart still counts BOTH ids (the ambiguity, restored)" \
  "a-restarttwin-1 a-restarttwin-2" "$(r6_ids "$R7_DIR/restarttwin" w-restarttwin)"

mkdir -p "$R7_DIR/restartidacked"
r6_row "$R7_DIR/restartidacked/roster-s1.state" w-restartidacked a-restartidacked-1 2026-09-01T01:00:00Z
r9_restart_row "$R7_DIR/restartidacked/roster-s1.state" w-restartidacked a-restartidacked-1 2026-09-01T01:00:00Z 2026-09-01T03:00:00Z
r6_ack "$R7_DIR/restartidacked/sweeper-s1.state" 2026-09-01T04:00:00Z w-restartidacked
expect_eq "R10c …and an ack after the restart discharges the id too (the close still works)" \
  "" "$(r6_ids "$R7_DIR/restartidacked" w-restartidacked)"


section "R11 — roster_row_for_id is the wall's pick for an id: the last row carrying it, any status (epic-23 wave-22 T1; REQ-1 AC-1.1/AC-1.6, D2)"

# The budget arm and `session-poker.sh amend`'s self-check both call this reader. The roster is the teammate shape (intended, identified, confirmed) plus a later `duplicate-start` row for the same id, a second agent, and a line that is no roster row but carries the id.
mkdir -p "$R7_DIR/r11"
R11_F="$R7_DIR/r11/roster-s1.state"
R11_BASE=(session=s1 name=w1 launched_at=2026-10-01T10:00:00Z deliverable=d.md duration=1h
  tool_use_id=toolu_w1 teammate_id=w1@s)
R11_INT="$(lib roster_row status=intended agent_id= "${R11_BASE[@]}" suites_allowed=a.test.sh)"
R11_IDN="$(lib roster_row status=identified agent_id=aw1-11 "${R11_BASE[@]}" suites_allowed=a.test.sh)"
R11_CNF="$(lib roster_row status=confirmed agent_id= "${R11_BASE[@]}" suites_allowed=a.test.sh)"
R11_DUP="$(lib roster_row status=duplicate-start agent_id=aw1-11 "${R11_BASE[@]}" suites_allowed=b.test.sh)"
R11_W2="$(lib roster_row status=identified agent_id=aw2-11 session=s1 name=w2 launched_at=2026-10-01T10:00:00Z deliverable=e.md duration=1h)"
printf '%s\n' "$R11_INT" "$R11_IDN" "$R11_CNF" "$R11_DUP" "$R11_W2" \
  'sweeper-ledger/v1|event=ack|name=w1|agent_id=aw1-11|at=2026-10-01T11:00:00Z' > "$R11_F"

R11_OUT="$(lib roster_row_for_id "$R11_F" aw1-11)"; R11_RC=$?
expect_eq "R11a the LAST roster row carrying the id is the pick (a later non-roster line carrying it is not)" \
  "$R11_DUP" "$R11_OUT"
expect_eq "R11a2 …found is rc 0" "0" "$R11_RC"
expect_eq "R11b no status filter: a duplicate-start row is picked like any other" \
  "duplicate-start" "$(field_of_row "$R11_OUT" status)"
expect_eq "R11b2 …and its budget is the one the wall then reads" "b.test.sh" "$(field_of_row "$R11_OUT" suites_allowed)"
expect_eq "R11c another agent's id picks that agent's row" "$R11_W2" "$(lib roster_row_for_id "$R11_F" aw2-11)"

# An empty id is not a key: it would match unidentified rows.
R11_OUT="$(lib roster_row_for_id "$R11_F" "")"; R11_RC=$?
expect_eq "R11d an empty id prints nothing, though rows with an empty agent_id= exist" "" "$R11_OUT"
expect_eq "R11d2 …and is rc 1" "1" "$R11_RC"
R11_OUT="$(lib roster_row_for_id "$R11_F" anobody-11)"; R11_RC=$?
expect_eq "R11e an id on no row prints nothing" "" "$R11_OUT"
expect_eq "R11e2 …and is rc 1" "1" "$R11_RC"
R11_OUT="$(lib roster_row_for_id "$R7_DIR/r11/no-such.state" aw1-11)"; R11_RC=$?
expect_eq "R11e3 a missing roster is rc 1, nothing printed" "1:" "$R11_RC:$R11_OUT"

# The first occurrence of a key wins, as `line_field` takes it.
mkdir -p "$R7_DIR/r11forge"
R11_FF="$R7_DIR/r11forge/roster-s1.state"
R11_FORGED="${R11_IDN}|agent_id=aforged-11|suites_allowed=forged.test.sh"
printf '%s\n' "$R11_FORGED" > "$R11_FF"
expect_eq "R11f a forged second agent_id= is not the row's id (first key wins)" "" \
  "$(lib roster_row_for_id "$R11_FF" aforged-11)"
expect_eq "R11f2 …the row answers to its first id" "$R11_FORGED" "$(lib roster_row_for_id "$R11_FF" aw1-11)"
R11_V2="${R11_IDN/roster-state\/v1|/roster-state/v2|}"
mkdir -p "$R7_DIR/r11v2"; printf '%s\n' "$R11_V2" > "$R7_DIR/r11v2/roster-s1.state"
expect_eq "R11g a roster-state/v2| row carrying the id is the pick" "$R11_V2" \
  "$(lib roster_row_for_id "$R7_DIR/r11v2/roster-s1.state" aw1-11)"

section "R13 — a reader's questions are a row key (wave-27 T15; REQ-5 AC-5.1, D5)"
# `Questions:` is recorded as `questions=<q>[,<q>]`; present-if-passed, trailing `plan=`.
R13_Q="$(lib roster_row "${R5_BASE[@]}" "questions=adversarial,structure")"
expect_eq "R13a questions= is written when passed, after plan=" \
  "${R5_PLAIN}|questions=adversarial,structure" "$R13_Q"
expect_eq "R13b …read back by key as written" "adversarial,structure" "$(field_of_row "$R13_Q" questions)"
expect_absent "R13c a row that names none carries none" "questions=" "$R5_PLAIN"
expect_contains "R13c …while the same plain row does carry plan= (the positive on that extractor)" \
  "|plan=none" "$R5_PLAIN"
lib roster_row "${R5_BASE[@]}" "question=evidence" >/dev/null
expect_status "R13d a near-miss key is still refused" "2" "$?"

section "R14 — a declared debt is two row keys (wave-27 T31; REQ-14 AC-14.1, AC-14.2, D23)"
# `lands_red=` and `red_evidence=`; present-if-passed, trailing `questions=`.
R14_R="$(lib roster_row "${R5_BASE[@]}" "questions=evidence" "lands_red=widget.test.sh until approval:release" \
  "red_evidence=.bionic/docs/record/wave-01-fixture/T9-red.md")"
expect_eq "R14a lands_red= and red_evidence= are written when passed, after questions=" \
  "${R5_PLAIN}|questions=evidence|lands_red=widget.test.sh until approval:release|red_evidence=.bionic/docs/record/wave-01-fixture/T9-red.md" "$R14_R"
expect_eq "R14b …lands_red read back by key, its blanks kept" "widget.test.sh until approval:release" \
  "$(field_of_row "$R14_R" lands_red)"
expect_eq "R14c …red_evidence read back by key" ".bionic/docs/record/wave-01-fixture/T9-red.md" \
  "$(field_of_row "$R14_R" red_evidence)"
expect_absent "R14d a row that names neither carries neither" "lands_red=" "$R5_PLAIN"
expect_absent "R14d2 …nor red_evidence=" "red_evidence=" "$R5_PLAIN"
lib roster_row "${R5_BASE[@]}" "lands-red=widget.test.sh until approval:release" >/dev/null
expect_status "R14e the label's own spelling is not a key" "2" "$?"

section "R15 — what a reader was pushed at start is a row key (wave-28 T16; REQ-8 AC-8.2, D20)"
# `pushed=<name>[,<name>]` names the context files pushed at start, without `.md`. Present-if-passed and last: a row without it still reads by every key it carries.
R15_R="$(lib roster_row "${R5_BASE[@]}" "questions=adversarial" "pushed=checks-adversarial,severity")"
expect_eq "R15a pushed= is written when passed, after questions=" \
  "${R5_PLAIN}|questions=adversarial|pushed=checks-adversarial,severity" "$R15_R"
expect_eq "R15b …read back by key as written" "checks-adversarial,severity" "$(field_of_row "$R15_R" pushed)"
R15_D="$(lib roster_row "${R5_BASE[@]}" "questions=evidence" "lands_red=widget.test.sh until approval:release" \
  "red_evidence=.bionic/docs/record/wave-01-fixture/T9-red.md" "pushed=checks-evidence")"
expect_eq "R15c …and after lands_red= and red_evidence=, the keys before it unmoved" \
  "${R14_R}|pushed=checks-evidence" "$R15_D"
# `row_copy_args` and `adopt_write_row` hand a row's keys back to this writer, so a row carrying `pushed=` must not be refused as an unknown key.
R15_ARGS=()
while IFS= read -r R15_SEG; do R15_ARGS+=("$R15_SEG"); done < <(printf '%s\n' "$R15_R" | tr '|' '\n' | tail -n +2)
R15_COPY="$(lib roster_row "${R15_ARGS[@]}")"; R15_RC=$?
expect_eq "R15d a row carrying pushed=, fed back key by key, is accepted" "0" "$R15_RC"
expect_eq "R15d2 …and reproduces byte for byte" "$R15_R" "$R15_COPY"
mkdir -p "$R7_DIR/r15"
R15_F="$R7_DIR/r15/roster-s1.state"
R15_NEW="$(lib roster_row status=identified session=s1 name=w28-crit agent_id=a15-new launched_at=2026-10-06T10:00:00Z \
  subagent_type=bionic:critic deliverable=record/c.md tool_use_id=toolu_c plan=none \
  questions=adversarial pushed=checks-adversarial,severity)"
R15_OLD="$(lib roster_row status=identified session=s1 name=w27-rev agent_id=a15-old launched_at=2026-10-05T10:00:00Z \
  subagent_type=bionic:critic deliverable=record/r.md tool_use_id=toolu_r plan=none questions=structure)"
expect_absent "R15f0 precondition: the 1.12.0 row carries no pushed=" "pushed=" "$R15_OLD"
expect_contains "R15f0 …beside the questions= it does carry" "|questions=structure" "$R15_OLD"
printf '%s\n' "$R15_NEW" "$R15_OLD" > "$R15_F"
R15_GOT="$(lib roster_row_for_id "$R15_F" a15-new)"
expect_eq "R15e a 1.13.0 row is read by id" "$R15_NEW" "$R15_GOT"
expect_eq "R15e2 …and its pushed= reads by key" "checks-adversarial,severity" "$(field_of_row "$R15_GOT" pushed)"
R15_GOT="$(lib roster_row_for_id "$R15_F" a15-old)"
expect_eq "R15f a 1.12.0 row with no pushed= is read by id" "$R15_OLD" "$R15_GOT"
expect_eq "R15f2 …its questions= reads by key (the positive on that extractor)" "structure" "$(field_of_row "$R15_GOT" questions)"
expect_eq "R15f3 …and its pushed= reads empty: absent, the 1.12.0 state" "" "$(field_of_row "$R15_GOT" pushed)"
lib roster_row "${R5_BASE[@]}" "push=severity" >/dev/null
expect_status "R15g a near-miss key is still refused" "2" "$?"

section "R16 — the landing's mark: landed= and landed_at= on the row's roster line (wave-28 T6; REQ-3 AC-3.2, D7)"
# `line_publish` marks the landed row's roster line (`roster_mark_landed`): the name's latest row, copied, gaining `landed=<40-hex> landed_at=<ISO-UTC>` last, in one write.
R16_C="0123456789abcdef0123456789abcdef01234567"
R16_AT="2026-10-07T03:30:00Z"
R16_R="$(lib roster_row "${R5_BASE[@]}" "pushed=checks-evidence" "landed=$R16_C" "landed_at=$R16_AT")"
expect_eq "R16a landed= and landed_at= are written when passed, last, after pushed=" \
  "${R5_PLAIN}|pushed=checks-evidence|landed=${R16_C}|landed_at=${R16_AT}" "$R16_R"
R16_ARGS=()
while IFS= read -r R16_SEG; do R16_ARGS+=("$R16_SEG"); done < <(printf '%s\n' "$R16_R" | tr '|' '\n' | tail -n +2)
expect_eq "R16b a marked row, fed back key by key, reproduces byte for byte" "$R16_R" "$(lib roster_row ${R16_ARGS[@]+"${R16_ARGS[@]}"})"
mkdir -p "$R7_DIR/r16"
R16_F="$R7_DIR/r16/roster-s1.state"
R16_L="$(lib roster_row status=intended session=s1 name=w28-T6 agent_id= launched_at=2026-10-07T03:15:00Z \
  subagent_type=bionic:senior-implementor deliverable=record/T6.md tool_use_id=toolu_6 plan=none)"
R16_I="$(lib roster_row status=identified session=s1 name=w28-T6 agent_id=a16 launched_at=2026-10-07T03:15:00Z \
  subagent_type=bionic:senior-implementor deliverable=record/T6.md tool_use_id=toolu_6 plan=none)"
R16_O="$(lib roster_row status=identified session=s1 name=w28-T7 agent_id=a17 launched_at=2026-10-07T03:15:00Z \
  subagent_type=bionic:senior-implementor deliverable=record/T7.md tool_use_id=toolu_7 plan=none)"
printf '%s\n' "$R16_L" "$R16_I" "$R16_O" > "$R16_F"
lib roster_mark_landed "$R16_F" w28-T6 "$R16_C" "$R16_AT"
expect_status "R16c roster_mark_landed marks the name (rc 0)" "0" "$?"
expect_eq "R16c2 …appending ONE line: the name's latest row gaining the two keys, last" \
  "${R16_I}|landed=${R16_C}|landed_at=${R16_AT}" "$(tail -n +4 "$R16_F")"
expect_eq "R16c3 …and leaving every earlier line as it was" "$(printf '%s\n' "$R16_L" "$R16_I" "$R16_O")" "$(head -3 "$R16_F")"
R16_GOT="$(lib roster_row_for_id "$R16_F" a16)"
expect_eq "R16d the existing by-id reader returns the marked row" "${R16_I}|landed=${R16_C}|landed_at=${R16_AT}" "$R16_GOT"
expect_eq "R16d2 …its landed= reads by key" "$R16_C" "$(field_of_row "$R16_GOT" landed)"
expect_eq "R16d3 …and so does its landed_at=" "$R16_AT" "$(field_of_row "$R16_GOT" landed_at)"
expect_eq "R16e roster_landed reads the mark back: commit and time" "$(printf '%s\t%s' "$R16_C" "$R16_AT")" \
  "$(lib roster_landed "$R16_F" w28-T6)"
expect_eq "R16e2 …the other name's row reads its agent id by key (the positive on that row)" "a17" \
  "$(field_of_row "$(lib roster_row_for_id "$R16_F" a17)" agent_id)"
lib roster_landed "$R16_F" w28-T7 >/dev/null
expect_status "R16e3 …and a name with no mark answers 1" "1" "$?"
lib roster_mark_landed "$R16_F" w28-T6 "$R16_C" "$R16_AT"
lib roster_mark_landed "$R16_F" w28-T6 "not-a-commit" "$R16_AT"
expect_status "R16g a commit that is not 40 hex is refused (rc 2)" "2" "$?"
lib roster_mark_landed "$R16_F" w28-T6 "$R16_C" "2026-10-07 03:30"
expect_status "R16g2 …and so is a time that is not ISO-UTC" "2" "$?"
lib roster_mark_landed "$R16_F" w28-none "$R16_C" "$R16_AT"
expect_status "R16g3 …and a name with no row (rc 1)" "1" "$?"
# A new launch of the name is new work, and so is an `extend` row: the mark belongs to the work it marked.
printf '%s\n' "$R16_L" >> "$R16_F"
lib roster_landed "$R16_F" w28-T6 >/dev/null
expect_status "R16h a later launch line of the name clears the mark (rc 1)" "1" "$?"
printf '%s|extended=2026-10-07T04:00:00Z more\n' "${R16_I}|landed=${R16_C}|landed_at=${R16_AT}" >> "$R16_F"
lib roster_landed "$R16_F" w28-T6 >/dev/null
expect_status "R16h2 …and so does an extend row, even one that copied the keys" "1" "$?"
printf '%s|held=2026-10-07T04:10:00Z x fp=1:2:3|landed=%s|landed_at=%s\n' "$R16_I" "$R16_C" "$R16_AT" >> "$R16_F"
expect_eq "R16h3 …while a later mark reads again" "$(printf '%s\t%s' "$R16_C" "$R16_AT")" "$(lib roster_landed "$R16_F" w28-T6)"

# A writer re-opened with `extend` before it lands: the mark is on the extend row's copy; an extend row that merely copied an earlier landing's keys (R16h2) still clears it.
R16_F2="$R7_DIR/r16/roster-s2.state"
printf '%s\n' "$R16_L" "$R16_I" "${R16_I}|extended=2026-10-07T04:00:00Z more" > "$R16_F2"
lib roster_mark_landed "$R16_F2" w28-T6 "$R16_C" "$R16_AT"
expect_status "R16i precondition: roster_mark_landed marks the re-opened row (rc 0)" "0" "$?"
expect_contains "R16i2 …the marked row carries extended= beside the mark (the positive on that extractor)" "|extended=2026-10-07T04:00:00Z more|" "$(tail -1 "$R16_F2")"
expect_eq "R16i3 roster_landed reads the mark past extended=" "$(printf '%s\t%s' "$R16_C" "$R16_AT")" "$(lib roster_landed "$R16_F2" w28-T6)"

section "R17 — the row a dispatch binds and the suites it lands on are row keys (wave-28 T7; REQ-1, REQ-3, D4, D17)"
# `row=<id>` and `lands_on=<a.test.sh,b.test.sh|none>`, present-if-passed, trailing `pushed=`. fails-when: either key is refused or misplaced, or a 1.12.0 row stops reading.
R17_R="$(lib roster_row "${R5_BASE[@]}" "pushed=checks-evidence" "row=T23" "lands_on=a.test.sh,b.test.sh")"
expect_eq "R17a row= and lands_on= are written when passed, after pushed=" \
  "${R5_PLAIN}|pushed=checks-evidence|row=T23|lands_on=a.test.sh,b.test.sh" "$R17_R"
expect_eq "R17b …row= read back by key" "T23" "$(field_of_row "$R17_R" row)"
expect_eq "R17c …lands_on= read back by key" "a.test.sh,b.test.sh" "$(field_of_row "$R17_R" lands_on)"
R17_N="$(lib roster_row "${R5_BASE[@]}" "lands_on=none")"
expect_eq "R17d lands_on=none alone, with no row=, follows the base row" "${R5_PLAIN}|lands_on=none" "$R17_N"
R17_ARGS=()
while IFS= read -r R17_SEG; do R17_ARGS+=("$R17_SEG"); done < <(printf '%s\n' "$R17_R" | tr '|' '\n' | tail -n +2)
R17_COPY="$(lib roster_row "${R17_ARGS[@]}")"; R17_RC=$?
expect_eq "R17e a row carrying both, fed back key by key, is accepted" "0" "$R17_RC"
expect_eq "R17e2 …and reproduces byte for byte" "$R17_R" "$R17_COPY"
mkdir -p "$R7_DIR/r17"
R17_F="$R7_DIR/r17/roster-s1.state"
R17_NEW="$(lib roster_row status=identified session=s1 name=w-A2 agent_id=a16-new launched_at=2026-10-07T01:00:00Z \
  subagent_type=implementor deliverable=record/n.md tool_use_id=toolu_n plan=none row=T23 lands_on=a.test.sh)"
R17_OLD="$(lib roster_row status=identified session=s1 name=w27-T5 agent_id=a16-old launched_at=2026-10-05T01:00:00Z \
  subagent_type=implementor deliverable=record/o.md tool_use_id=toolu_o plan=none files=a.sh)"
expect_absent "R17f0 precondition: the 1.12.0 row carries no row=" "|row=" "$R17_OLD"
expect_absent "R17f0b …nor lands_on=" "lands_on=" "$R17_OLD"
expect_contains "R17f0c …beside the files= it does carry" "|files=a.sh" "$R17_OLD"
printf '%s\n' "$R17_NEW" "$R17_OLD" > "$R17_F"
R17_GOT="$(lib roster_row_for_id "$R17_F" a16-new)"
expect_eq "R17g a row with both keys is read by id" "$R17_NEW" "$R17_GOT"
expect_eq "R17g2 …its row= reads by key" "T23" "$(field_of_row "$R17_GOT" row)"
R17_GOT="$(lib roster_row_for_id "$R17_F" a16-old)"
expect_eq "R17h a 1.12.0 row with neither is read by id" "$R17_OLD" "$R17_GOT"
expect_eq "R17h2 …its files= reads by key (the positive on that extractor)" "a.sh" "$(field_of_row "$R17_GOT" files)"
expect_eq "R17h3 …and its row= reads empty: absent, the 1.12.0 state" "" "$(field_of_row "$R17_GOT" row)"
lib roster_row "${R5_BASE[@]}" "lands-on=a.test.sh" >/dev/null
expect_status "R17i a near-miss key (lands-on=) is still refused" "2" "$?"
# The landing's mark stays last, after row= and lands_on=. fails-when: the merge orders the two pairs the other way, or the mark's copy drops a label.
lib roster_mark_landed "$R17_F" w-A2 "0123456789abcdef0123456789abcdef01234567" "2026-10-07T03:30:00Z"
expect_status "R17j precondition: roster_mark_landed marks the labelled row (rc 0)" "0" "$?"
R17_GOT="$(lib roster_row_for_id "$R17_F" a16-new)"
expect_eq "R17j the marked row keeps row= and lands_on=, the mark last" \
  "${R17_NEW}|landed=0123456789abcdef0123456789abcdef01234567|landed_at=2026-10-07T03:30:00Z" "$R17_GOT"
R17_ARGS=()
while IFS= read -r R17_SEG; do R17_ARGS+=("$R17_SEG"); done < <(printf '%s\n' "$R17_GOT" | tr '|' '\n' | tail -n +2)
expect_eq "R17j2 …and, fed back key by key, the one writer reproduces it byte for byte" "$R17_GOT" \
  "$(lib roster_row "${R17_ARGS[@]}")"
expect_eq "R17j3 …its row= still reads by key" "T23" "$(field_of_row "$R17_GOT" row)"

section "R18 — the stop's reason is a row key: reason= (wave-28 T77; REQ-5, REQ-6, D8; A-orch-239 2a)"
# `reason=` is the stop guard's own key (`waiver=` is read by the sweeper as a waived contract), present-if-passed, between the done marker and `tool_use_id=`. fails-when: the key is refused or misplaced, a pipe in the reason forges a segment, or a row carrying it does not read back by key.
R18_WHY="spawned past its hook timeout; the roster never saw it: a=b"
R18_R="$(lib roster_row "${R5_BASE[@]}" "reason=$R18_WHY")"; R18_RC=$?
expect_eq "R18a reason= is accepted (rc 0)" "0" "$R18_RC"
expect_absent "R18d a row passed no reason carries no reason= (the 1.12.0 row, byte for byte)" "reason=" "$(lib roster_row "${R5_BASE[@]}")"
expect_eq "R18d2 …and still equals the plain row the suite pins" "$R5_PLAIN" "$(lib roster_row "${R5_BASE[@]}")"
R18_P="$(lib roster_row "${R5_BASE[@]}" "reason=one|two=three")"
expect_eq "R18e a pipe in the reason is folded, so no segment is forged" "0" "$(count_fields "$R18_P" "two=three")"
expect_eq "R18e2 …and the reason reads back with the fold (the positive on that extractor)" "one two=three" "$(field_of_row "$R18_P" reason)"
R18_ARGS=()
while IFS= read -r R18_SEG; do R18_ARGS+=("$R18_SEG"); done < <(printf '%s\n' "$R18_R" | tr '|' '\n' | tail -n +2)
expect_eq "R18f a row carrying it, fed back key by key, reproduces byte for byte" "$R18_R" "$(lib roster_row ${R18_ARGS[@]+"${R18_ARGS[@]}"})"
mkdir -p "$R7_DIR/r18"
R18_F="$R7_DIR/r18/roster-s1.state"
R18_C="$(lib roster_row status=closed session=s1 name=ghost agent_id= launched_at=2026-10-07T03:15:00Z plan=none "reason=$R18_WHY")"
printf '%s\n' "$R18_C" > "$R18_F"
lib roster_open_names "$R18_F" "" | grep -qx ghost
expect_status "R18g2 …and the open-name reader does not list it (a reason is not a live contract)" "1" "$?"
lib roster_row "${R5_BASE[@]}" "reasons=x" >/dev/null
expect_status "R18h a near-miss key (reasons=) is still refused" "2" "$?"

section "R19 — roster_sessions_with_name: which rosters of the project hold a row of a name (wave-28 T77; A-orch-239, A-orch-241)"
# One read over every roster-*.state of a state directory, adopt's walk (a regular file, never a link) without adopt's skip of the caller's own roster or any liveness question. An answer is `<session-id>|<status of the name's last row there>`. fails-when: a roster holding the name is missed, a link is followed, a dead session's roster is skipped, the first row of a name is reported where the last is the current one, or a name that only appears inside another field is matched.
R19_D="$R7_DIR/r19"
mkdir -p "$R19_D"
R19_PLANT() {
  local f="$R19_D/roster-$1.state" sid="$1" n st; shift
  : > "$f"
  while [ $# -ge 2 ]; do
    lib roster_row "status=$2" "session=$sid" "name=$1" agent_id= launched_at=2026-10-07T00:00:00Z plan=none >> "$f"
    shift 2
  done
}
R19_PLANT s1 ghost intended ghost identified other confirmed
R19_PLANT s2-dead ghost confirmed
touch -t 202001010000 "$R19_D/roster-s2-dead.state"
R19_PLANT s4 other confirmed
ln -s "$R19_D/roster-s1.state" "$R19_D/roster-s3-link.state"
# s5's row is the writer's, then forged: no writer emits a duplicate key, so the second `name=` is spliced into roster_row's output.
lib roster_row status=confirmed session=s5 name=bystander agent_id= launched_at=2026-10-07T00:00:00Z plan=none \
  | sed 's/|plan=none$/|name=ghost|plan=none/' > "$R19_D/roster-s5.state"
expect_contains "R19 fixture: s5's row carries the spliced duplicate name= after its own" \
  "|name=bystander|" "$(grep -F '|name=ghost|plan=none' "$R19_D/roster-s5.state")"
R19_GOT="$(lib roster_sessions_with_name "$R19_D" ghost)"
expect_eq "R19a two rosters hold the name: this session's kind and a dead session's, the last row's status on each" \
  "$(printf 's1|identified\ns2-dead|confirmed')" "$R19_GOT"
expect_eq "R19b a symlinked roster is skipped, though it points at one that holds the name (the positive is R19a's s1)" "0" \
  "$(printf '%s\n' "$R19_GOT" | grep -c 's3-link')"
expect_eq "R19c a name appearing only as a later duplicate key on a bystander's row is not matched (s5: the first name= decides)" "0" \
  "$(printf '%s\n' "$R19_GOT" | grep -c 's5')"
expect_eq "R19d another name finds its own rosters" "$(printf 's1|confirmed\ns4|confirmed')" "$(lib roster_sessions_with_name "$R19_D" other)"
expect_eq "R19e a name no roster holds prints nothing" "" "$(lib roster_sessions_with_name "$R19_D" nobody)"
lib roster_sessions_with_name "$R19_D" nobody >/dev/null
expect_status "R19e2 …and is rc 0" "0" "$?"
expect_eq "R19f an empty name prints nothing" "" "$(lib roster_sessions_with_name "$R19_D" "")"
expect_eq "R19g a directory with no roster prints nothing" "" "$(lib roster_sessions_with_name "$R7_DIR/r19-none" ghost)"

finish
