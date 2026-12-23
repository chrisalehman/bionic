#!/bin/bash
# tests/session-poker.test.sh — hooks/session-poker.sh: arm/tick/noop/disarm at an accelerated clock, and a dead agent
# reported at the next wake. Hermetic: every case runs in a throwaway sandbox git repo.
# Nothing sleeps for a declared duration: launch times are roster fields, progress ages are mtimes, the interval is a
# throwaway .bionic/config.yaml override.
# Six shards: Sections 1–34 here, 35–55 in -2, 56–70 in -3, the rest in -4 to -6. The sandbox, pins, fixture builders
# and shared helpers live in tests/session-poker.prelude.sh. This header is the whole suite's.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/plan-fixture.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"
. "$(dirname "$0")/lib/live-answer.sh"

# W2_POKER_UNDER_TEST=/tmp/mutant.sh runs the suite against a mutated copy.
POKER="${W2_POKER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-poker.sh}"
# The dispatcher loads its seven parts from poker/ beside it; a doctored copy carries that directory too.
POKER_PARTS="$(dirname "$POKER")/poker"
. "$(dirname "$0")/session-poker.prelude.sh"

section "Section 1: surface — usage, unknown verb, no session key"

R1="$(make_repo s1)"; new_roster "$R1"

poke "$R1"
expect_eq "no verb is a usage error (exit 2)" "2" "$RC"

poke "$R1" tick extra-arg
expect_eq "more than one arg is a usage error (exit 2)" "2" "$RC"

poke "$R1" nonsense-verb
expect_eq "an unknown verb is a usage error (exit 2)" "2" "$RC"

OUT="$( cd "$R1" && CLAUDE_CODE_SESSION_ID="" bash "$POKER" tick 2>&1 )"; RC=$?
expect_eq "tick with no session key REFUSES with exit 3" "3" "$RC"

section "Section 2: interval — the config knob"

R2="$(make_repo s2)"

poke "$R2" interval
expect_eq "no config.yaml: the default (20m = 1200s) is used" "0" "$RC"
expect_eq "…printed as bare seconds" "1200" "$OUT"

mkdir -p "$R2/.bionic"
printf 'poker-interval: 5m\n' > "$R2/.bionic/config.yaml"
poke "$R2" interval
expect_eq "an override in .bionic/config.yaml is read (exit 0)" "0" "$RC"
expect_eq "…and resolves to its own seconds (5m = 300s)" "300" "$OUT"

printf 'poker-interval: 2s\n' > "$R2/.bionic/config.yaml"
poke "$R2" interval
expect_eq "the interval reads a small override just as faithfully (2s)" "2" "$OUT"

printf 'poker-interval: not-a-duration\n' > "$R2/.bionic/config.yaml"
poke "$R2" interval
expect_eq "a malformed override REFUSES rather than silently defaulting (exit 2)" "2" "$RC"

# The default is lib/patrol.sh's PATROL_INTERVAL_DEFAULT: a copy in a tree shaped as shipped, with that constant moved,
# answers the moved value.
POKER_MUT_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/poker-default-mut.XXXXXX")"
mkdir -p "$POKER_MUT_ROOT/hooks" "$POKER_MUT_ROOT/scripts/lib"
PM_LIB="$(cd "$(dirname "$POKER")/../payload/scripts/lib" && pwd -P)"
for PM_F in "$PM_LIB"/*; do ln -s "$PM_F" "$POKER_MUT_ROOT/scripts/lib/"; done
rm "$POKER_MUT_ROOT/scripts/lib/patrol.sh"
sed 's/^PATROL_INTERVAL_DEFAULT=1200$/PATROL_INTERVAL_DEFAULT=420/' "$PM_LIB/patrol.sh" > "$POKER_MUT_ROOT/scripts/lib/patrol.sh"
ln -s "$(cd "$(dirname "$POKER")/poker" && pwd -P)" "$POKER_MUT_ROOT/hooks/poker"
cp "$POKER" "$POKER_MUT_ROOT/hooks/session-poker.sh"
rm -f "$R2/.bionic/config.yaml"
OUT="$( cd "$R2" && CLAUDE_CODE_SESSION_ID="$SID" bash "$POKER_MUT_ROOT/hooks/session-poker.sh" interval 2>&1 )"; RC=$?
expect_eq "the poker's default is the library's constant: moved to 420 there, interval with no config prints 420" "0|420" "$RC|$OUT"

section "Section 3: tick — the accelerated-clock decisions (AC-7, re-authored for the ack)"
# An acked row is closed for every reader (hooks/session-sweeper.sh): excluded from OPEN counting and NOTIFY
# eligibility. The ack reaches the poker on the verdict line's `acked=`, never from the ledger.

R3E="$(make_repo s3-empty)"; new_roster "$R3E"
# The run says it is delivered, so the empty roster is a finish; the Patrol armed before the delivery was recorded.
bound_ago "$R3E"
delivered_plan "$R3E"
poke "$R3E" tick
expect_eq "an empty roster ticks quietly (exit 0)" "0" "$RC"
expect_contains "…and decides DISARM" "decision=DISARM" "$OUT"
expect_contains "…open=0" "open=0" "$OUT"
expect_absent   "…never QUIET on the same tick" "decision=QUIET" "$OUT"
# The pair: the same delivery, older than this session's binding, is the previous run's.
R3P="$(make_repo s3-prior)"; new_roster "$R3P"; delivered_plan "$R3P"
backdate "$(find "$R3P/.bionic/docs/plans" -name '*.plan.md' | head -1)" 3600
poke "$R3P" tick
expect_contains "a delivery older than the session's binding is the previous run's: QUIET, never DISARM" "decision=QUIET" "$OUT"

R3A="$(make_repo s3-arm)"; new_roster "$R3A"
PROG_A="$R3A/prog-writer.md"
echo "working" > "$PROG_A"; backdate "$PROG_A" 30
add_row "$R3A" name=writer progress="$PROG_A" cadence="5 minutes" \
  deliverable="$R3A/absent-writer.md" duration="4 hours" launched_at="$(iso_ago 60)"
poke "$R3A" tick
expect_eq "an arm-shape row (fresh progress, inside cadence) ticks cleanly (exit 0)" "0" "$RC"
expect_contains "…tick read the row as STILL-LIVE through verdict, and QUIETs" "decision=QUIET" "$OUT"
expect_contains "…open=1" "open=1" "$OUT"
expect_absent   "…never DISARM with an open row present" "decision=DISARM" "$OUT"

R3Q="$(make_repo s3-quiet)"; new_roster "$R3Q"
add_row "$R3Q" name=fresh-unmet deliverable="$R3Q/absent-fresh.md" \
  duration="4 hours" launched_at="$(iso_ago 60)"
poke "$R3Q" tick
expect_eq "an UNMET row inside its duration ticks cleanly (exit 0)" "0" "$RC"
expect_contains "…decides QUIET" "decision=QUIET" "$OUT"
expect_contains "…open=1" "open=1" "$OUT"
expect_absent   "…never DISARM" "decision=DISARM" "$OUT"
expect_absent   "…never NOTIFY — not past duration yet" "decision=NOTIFY" "$OUT"

R3N="$(make_repo s3-notify)"; new_roster "$R3N"
add_row "$R3N" name=overdue-agent deliverable="$R3N/absent-overdue.md" \
  duration="1 minute" launched_at="$(iso_ago 120)"
poke "$R3N" tick
expect_eq "an UNACKED UNMET row past its duration signals NOTIFY (exit 0)" "0" "$RC"
expect_contains "…decision=NOTIFY" "decision=NOTIFY" "$OUT"
expect_contains "…naming the row" "rows=overdue-agent" "$OUT"
expect_absent   "…never QUIET on the same tick" "decision=QUIET" "$OUT"
expect_absent   "…never DISARM on the same tick" "decision=DISARM" "$OUT"

eval "$(grep -m1 '^TURN_END_SCHEMA=' "$BIONIC_SWEPT_SOURCE"; awk '/^turn_end_write\(\)/,/^\}/' "$BIONIC_SWEPT_SOURCE")"
R3L="$(make_repo s3-overdue-live)"; new_roster "$R3L"
echo "working" > "$R3L/prog-busy.md"
add_row "$R3L" name=busy-overdue agent_id=abusy-overdue-0000000000 progress="$R3L/prog-busy.md" cadence="5 minutes" \
  deliverable="$R3L/absent-busy.md" duration="1 minute" launched_at="$(iso_ago 120)"
poke "$R3L" tick
expect_contains "an agent in its turn with fresh notes, past its duration, is NOTIFY naming it" "decision=NOTIFY|total=1|open=1|rows=busy-overdue|" "$OUT"
expect_contains "…as past its duration" "busy-overdue: " "$(printf '%s\n' "$OUT" | grep -F 'past declared duration')"
turn_end_write "$(roster_of "$R3L")" "$(iso_ago 30)" "$SID" busy-overdue abusy-overdue-0000000000 UNMET
poke "$R3L" tick
expect_contains "the same agent after its turn end: the tick still reads the row open" "|total=1|open=1" "$OUT"
expect_absent   "…and the overdue arm does not name it" "rows=busy-overdue" "$OUT"

# A landing-swept/v1 marker after the roster row must not shadow it when NOTIFY reads duration=/launched_at=: the marker
# carries neither.
R3SW="$(make_repo s3-swept-marker)"; new_roster "$R3SW"
roster_row_fixture session="$SID" name=overdue-swept teammate_id=t deliverable="$R3SW/absent-overdue-swept.md" \
  duration="1 minute" launched_at="$(iso_ago 120)" >> "$(roster_of "$R3SW")"
swept_marker_write "$(roster_of "$R3SW")" "$(iso_ago 1)" "$SID" overdue-swept a000 UNMET
poke "$R3SW" tick
expect_eq "a landing-swept marker after the row does not silence NOTIFY (exit 0)" "0" "$RC"
expect_contains "…decision=NOTIFY survives the marker" "decision=NOTIFY" "$OUT"
expect_contains "…naming the row" "rows=overdue-swept" "$OUT"

R3C="$(make_repo s3-closed)"; new_roster "$R3C"; bound_ago "$R3C"; delivered_plan "$R3C"
DEL_C="$R3C/delivered.md"; echo "done" > "$DEL_C"
add_row "$R3C" name=finished deliverable="$DEL_C" duration="1 minute" \
  launched_at="$(iso_ago 600)"
turn_end_write "$(roster_of "$R3C")" "$(iso_ago 30)" "$SID" finished a000 MET
poke "$R3C" tick
expect_eq "a roster with every row MET ticks quietly (exit 0)" "0" "$RC"
expect_contains "…decides DISARM even though the roster is non-empty" "decision=DISARM" "$OUT"
expect_contains "…total=1" "total=1" "$OUT"
expect_contains "…open=0" "open=0" "$OUT"

R3M="$(make_repo s3-mixed)"; new_roster "$R3M"
DEL_M="$R3M/delivered.md"; echo "done" > "$DEL_M"
add_row "$R3M" name=already-landed deliverable="$DEL_M" duration="1 minute" \
  launched_at="$(iso_ago 600)"
add_row "$R3M" name=overdue-agent-2 deliverable="$R3M/absent-2.md" \
  duration="1 minute" launched_at="$(iso_ago 120)"
turn_end_write "$(roster_of "$R3M")" "$(iso_ago 30)" "$SID" already-landed a000 MET
poke "$R3M" tick
expect_eq "a mixed roster still resolves to NOTIFY (exit 0)" "0" "$RC"
expect_contains "…names the overdue row" "rows=overdue-agent-2" "$OUT"
# The NOTIFY set: a landed row is not overdue work; the assertion reads the decision line.
expect_absent   "…never names the already-landed row in the NOTIFY set" \
  "rows=already-landed" "$OUT"
expect_absent   "…nor in the NOTIFY detail" "already-landed:" "$OUT"
expect_contains "…open=1 (the landed row is not open)" "open=1" "$OUT"

R3U="$(make_repo s3-unreadable)"; new_roster "$R3U"
add_row "$R3U" name=vague-duration deliverable="$R3U/absent-vague.md" \
  duration="whenever it feels right" launched_at="$(iso_ago 100000)"
poke "$R3U" tick
expect_eq "an unreadable duration never invents a threshold (exit 0)" "0" "$RC"
expect_contains "…QUIETs rather than guessing, however old the row is" "decision=QUIET" "$OUT"
expect_absent   "…never NOTIFY on a duration the parser refused" "decision=NOTIFY" "$OUT"

# Every fixture acks through the real `ack` verb: the poker reads `acked=` off the verdict line.

R3AK="$(make_repo s3-all-acked)"; new_roster "$R3AK"; bound_ago "$R3AK"; delivered_plan "$R3AK"
add_row "$R3AK" name=acked-1 deliverable="$R3AK/absent-1.md" duration="1 minute" \
  launched_at="$(iso_ago 600)"
add_row "$R3AK" name=acked-2 deliverable="$R3AK/absent-2.md" duration="1 minute" \
  launched_at="$(iso_ago 600)"
add_row "$R3AK" name=acked-3 deliverable="$R3AK/absent-3.md" duration="4 hours" \
  launched_at="$(iso_ago 60)"
ack_rows "$R3AK" acked-1 acked-2 acked-3
poke "$R3AK" tick
expect_eq "a roster of ACKED UNMET rows ticks quietly (exit 0)" "0" "$RC"
expect_contains "…and DISARMs — an acked row is closed for every reader, this one included" \
  "decision=DISARM" "$OUT"
expect_contains "…open=0 though every row is UNMET" "open=0" "$OUT"
expect_contains "…total still counts them (they are on the roster, they are just closed)" \
  "total=3" "$OUT"
expect_absent   "…never NOTIFY on rows a human already closed" "decision=NOTIFY" "$OUT"

# The sandbox label does not contain the row name, so the name in the output comes from the fixture.
R3AN="$(make_repo s3-ack-past-due)"; new_roster "$R3AN"; bound_ago "$R3AN"; delivered_plan "$R3AN"
add_row "$R3AN" name=acked-overdue deliverable="$R3AN/absent-acked-overdue.md" \
  duration="1 minute" launched_at="$(iso_ago 100000)"
ack_rows "$R3AN" acked-overdue
poke "$R3AN" tick
expect_eq "an ACKED row long past its duration raises no notification (exit 0)" "0" "$RC"
expect_absent "…never NOTIFY" "decision=NOTIFY" "$OUT"
expect_absent "…and never names the acked row" "acked-overdue" "$OUT"
expect_contains "…the roster having nothing else open, it DISARMs" "decision=DISARM" "$OUT"

# Same row, unacked: without it the acked case could pass because the fixture never notified.
R3AP="$(make_repo s3-acked-pair)"; new_roster "$R3AP"
add_row "$R3AP" name=acked-overdue deliverable="$R3AP/absent-acked-overdue.md" \
  duration="1 minute" launched_at="$(iso_ago 100000)"
poke "$R3AP" tick
expect_eq "the IDENTICAL row with no ack still signals NOTIFY (exit 0)" "0" "$RC"
expect_contains "…naming it" "rows=acked-overdue" "$OUT"

R3AM="$(make_repo s3-acked-mixed)"; new_roster "$R3AM"
add_row "$R3AM" name=closed-by-ack deliverable="$R3AM/absent-closed.md" \
  duration="1 minute" launched_at="$(iso_ago 100000)"
add_row "$R3AM" name=still-open deliverable="$R3AM/absent-open.md" \
  duration="4 hours" launched_at="$(iso_ago 60)"
ack_rows "$R3AM" closed-by-ack
poke "$R3AM" tick
expect_eq "a mixed roster QUIETs when the only overdue row is acked (exit 0)" "0" "$RC"
expect_contains "…decides QUIET, not DISARM — one row is genuinely still open" \
  "decision=QUIET" "$OUT"
expect_contains "…open=1 counts only the unacked row" "open=1" "$OUT"
expect_contains "…total=2 still counts both" "total=2" "$OUT"
expect_absent   "…and the acked overdue row raises nothing" "decision=NOTIFY" "$OUT"

# `extend --to` gives the new expected time, measured from the extension: the watch reads the appended row's duration.
R3X="$(make_repo s3-extend)"; new_roster "$R3X"
sp_plan_at_step "$R3X" 4 >/dev/null
add_row "$R3X" name=w1 deliverable="$R3X/absent-w1.md" duration="60 minutes" launched_at="$(iso_ago 4200)"
S3X_PLAN="$(find "$R3X/.bionic/docs/plans" -name '*.plan.md' | head -1)"
S3X_SUM="$(shasum "$S3X_PLAN" | cut -d' ' -f1)"
poke "$R3X" tick
expect_contains "x1 a row 70 minutes into a 60-minute duration is late: NOTIFY naming it" "decision=NOTIFY|total=1|open=1|rows=w1|" "$OUT"
poke "$R3X" extend w1 "waited on the slow-test lock" --to 120m
expect_eq "x2 extend with --to is accepted (exit 0)" "0" "$RC"
S3X_ROW="$(grep -F '|name=w1|' "$(roster_of "$R3X")" | tail -1)"
expect_eq "x3 …and the appended row carries the new expected time" "120m" "$(printf '%s\n' "$S3X_ROW" | sed -n 's/.*|duration=\([^|]*\)|.*/\1/p')"
expect_contains "x4 …and the reason" "extended=" "$S3X_ROW"
poke "$R3X" tick
expect_contains "x5 the tick after the extension reads the row open and quiet" "decision=QUIET|total=1|open=1" "$OUT"
expect_absent   "x6 …no longer late at 70 of the old 60 minutes" "decision=NOTIFY" "$OUT"
S3X_AT="$(printf '%s\n' "$S3X_ROW" | sed -n 's/.*|launched_at=\([^|]*\)|.*/\1/p')"
expect_regex "x7 the extension's launch is read back before it is moved" '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9:]{8}Z$' "$S3X_AT"
sed "s/|launched_at=$S3X_AT|/|launched_at=$(iso_ago 7800)|/" "$(roster_of "$R3X")" > "$TMPROOT/s3x.roster" \
  && cp "$TMPROOT/s3x.roster" "$(roster_of "$R3X")"
poke "$R3X" tick
expect_contains "x8 130 minutes after the extension to 120 the row is late again" "decision=NOTIFY|total=1|open=1|rows=w1|" "$OUT"
expect_eq "x9 the plan's sum is the same across the extension" "$S3X_SUM" "$(shasum "$S3X_PLAN" | cut -d' ' -f1)"

# The reason is required, with or without the time; a time the watch cannot read is refused too.
poke "$R3X" extend w1
expect_eq "x10 extend with no reason is the usage error (exit 2)" "2" "$RC"
poke "$R3X" extend w1 "" --to 120m
expect_eq "x11 …and so is an empty reason beside --to" "2" "$RC"
poke "$R3X" extend w1 "more work" --to "whenever it feels right"
expect_eq "x12 a time the watch cannot read is the usage error (exit 2)" "2" "$RC"
poke "$R3X" extend w1 "more work"
expect_eq "x13 the control: the same reason with no --to is accepted (exit 0)" "0" "$RC"
expect_eq "x14 …and keeps the row's expected time as it stood" "120m" \
  "$(grep -F '|name=w1|' "$(roster_of "$R3X")" | tail -1 | sed -n 's/.*|duration=\([^|]*\)|.*/\1/p')"

section "Section 4: refusals propagate from the sweeper's one read"

# A refusal propagated from the sweeper's one read is the tick's own refusal, exit 2 (the exit table's line 2).
# `rm -rf .bionic/tmp` removes the engagement marker, so it is re-planted through the symlink to reach the read.
R4="$(make_repo s4)"; new_roster "$R4"
rm -rf "$R4/.bionic/tmp"
mkdir -p "$TMPROOT/elsewhere-s4"
ln -s "$TMPROOT/elsewhere-s4" "$R4/.bionic/tmp"
engage "$R4"
new_roster "$R4"
poke "$R4" tick
expect_status "a tick over an unreadable state directory REFUSES (exit 2), it does not decide" \
  "2" "$RC"
expect_contains "…quoting the SWEEPER's own refusal rather than inventing one" \
  "sweeper: REFUSED" "$OUT"
expect_contains "…naming the state directory as the symbolic link it is" \
  "is a symbolic link" "$OUT"
expect_absent "…and decides nothing: no DISARM, NOTIFY or QUIET verdict is printed" \
  "poker: QUIET" "$OUT"

# Paired positive: the same builder with the link taken out, and the tick decides.
R4OK="$(make_repo s4ok)"; new_roster "$R4OK"
poke "$R4OK" tick
expect_status "the control: the same tick over a REAL state directory decides (exit 0)" \
  "0" "$RC"
expect_absent "…and refuses nothing" "REFUSED" "$OUT"
expect_regex "…printing a verdict of its own" 'poker: (DISARM|QUIET|NOTIFY)' "$OUT"

section "Section 5: the pinned root — a worktree cwd answers for the MAIN repository (6-axis A-1)"
# From a worktree cwd `git rev-parse --show-toplevel` answers the worktree root, so a roster at the main root reads as
# empty and DISARM (terminal) would end supervision.

R5="$(make_repo s5-worktree)"
( cd "$R5" \
  && echo seed > README.md && git add README.md && git commit -qm seed ) >/dev/null 2>&1
new_roster "$R5"
add_row "$R5" name=live-worker deliverable="$R5/absent-worker.md" \
  duration="1 minute" launched_at="$(iso_ago 120)"

R5WT="$TMPROOT/s5-worktree-wt"
# A real `git worktree add`, built from the repo root (relative paths resolve against pwd).
( cd "$R5" && git worktree add -q -b s5-r3-wt "$R5WT" ) >/dev/null 2>&1

poke "$R5" tick
expect_eq "from the main repo root, tick sees the open overdue row (NOTIFY, exit 0)" "0" "$RC"
expect_contains "…and names it" "rows=live-worker" "$OUT"

forget_digest "$R5"
poke "$R5WT" tick
expect_eq "from the WORKTREE cwd, the SAME session's tick still reads the true roster (NOTIFY, exit 0)" \
  "0" "$RC"
expect_contains "…still names the open row through the worktree cwd" "rows=live-worker" "$OUT"
expect_absent "…never quietly DISARMs because the worktree cwd resolved the wrong root" \
  "decision=DISARM" "$OUT"

( cd "$R5" && git worktree remove --force "$R5WT" ) >/dev/null 2>&1

# `interval` shares the resolver: a config override at the main root holds from the worktree cwd.
mkdir -p "$R5/.bionic"
printf 'poker-interval: 7m\n' > "$R5/.bionic/config.yaml"
( cd "$R5" && git worktree add -q -b s5-r3-wt2 "$R5WT" ) >/dev/null 2>&1
poke "$R5WT" interval
expect_eq "…and the interval knob reads the main repo's override from the worktree too (7m = 420s)" \
  "420" "$OUT"
( cd "$R5" && git worktree remove --force "$R5WT" ) >/dev/null 2>&1

R5B="$(make_repo s5-no-roster)"
# No new_roster call: the roster FILE is absent, distinct from Section 3's header-only roster.
poke "$R5B" tick
expect_eq "an ABSENT roster on an engaged session is QUIET, nothing dispatched yet (exit 0)" "0" "$RC"
expect_contains "…and never DISARMs over a roster it never found" "decision=QUIET" "$OUT"

# A git repo inside a plain workspace that holds the `.bionic` tree: the walk passes the repo and chooses the workspace.
R5C="$TMPROOT/s5-candidates"
mkdir -p "$R5C/.bionic/tmp"
engage "$R5C"
R5CN="$R5C/nested-repo"
mkdir -p "$R5CN"
( cd "$R5CN" && git init -q . ) >/dev/null 2>&1
poke "$R5CN" tick
expect_eq "the nested-repo topology reads the workspace's root: QUIET on an absent roster (exit 0)" "0|1" \
  "$RC|$(printf '%s\n' "$OUT" | grep -c 'QUIET — engaged, nothing dispatched yet')"


section "Section 6: a keyless tick refuses and writes nothing"
mtime_of() { stat -f %m "$1" 2>/dev/null || stat -c %Y "$1" 2>/dev/null; }
R6C="$(make_repo s6-nokey)"
OUT="$( cd "$R6C" && env -u CLAUDE_CODE_SESSION_ID bash "$POKER" tick 2>&1 )"; RC=$?
expect_eq "a keyless tick refuses (exit 3)" "3" "$RC"
# The state directory holds the engagement marker before the tick runs: no other file may appear.
R6C_WROTE="$(ls "$R6C/.bionic/tmp/" 2>/dev/null | /usr/bin/grep -v "^engaged-$SID.state$" || true)"
if [ -n "$R6C_WROTE" ]; then
  no "…and writes nothing: a session-keyed file needs a session key" \
      "wrote: $R6C_WROTE"
else
  ok "…and writes nothing: a session-keyed file needs a session key"
fi


section "Section 7: window — the roster's own birth, read by the Patrol library"
# patrol_window dates the roster's creation instant (birth, never mtime: the roster is append-only). The mtime is
# advanced, never backdated: on APFS `touch -t` before birth lowers st_birthtime.
s7_win() { bash -c '. "$1"; patrol_window "$2" "$3"' _ "$(dirname "$POKER")/../payload/scripts/lib/patrol.sh" "$@" 2>/dev/null; }
s7_birth_iso() {
  local b
  b="$(stat -f %B "$1" 2>/dev/null || stat -c %W "$1" 2>/dev/null)"
  case "${b:-0}" in ''|*[!0-9]*|0) return 1 ;; esac
  date -u -r "$b" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$b" +%Y-%m-%dT%H:%M:%SZ
}
R7B="$(make_repo s7-roster)"; new_roster "$R7B"
S7B_EXPECT="$(s7_birth_iso "$(roster_of "$R7B")" || true)"
if [ -z "$S7B_EXPECT" ]; then
  no "this filesystem records no file birth time — Section 7 cannot run" "stat %B/%W gave nothing for $(roster_of "$R7B")"
else
  expect_eq "the window of a present roster is its own creation instant, as UTC ISO-8601" "$S7B_EXPECT" "$(s7_win "$R7B" "$SID")"
  touch -t "$(date -v+1d +%Y%m%d%H%M.%S 2>/dev/null || date -d '+1 day' +%Y%m%d%H%M.%S)" "$(roster_of "$R7B")"
  expect_ne "the mtime really did move a day off the birth instant" "$S7B_EXPECT" \
    "$(date -u -r "$(mtime_of "$(roster_of "$R7B")")" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$(mtime_of "$(roster_of "$R7B")")" +%Y-%m-%dT%H:%M:%SZ)"
  expect_eq "…and the window does not move with it: the roster is append-only" "$S7B_EXPECT" "$(s7_win "$R7B" "$SID")"
  R7F="$(make_repo s7-nothing)"
  expect_eq "no roster: no window, and nothing written beside the engagement" "|" \
    "$(s7_win "$R7F" "$SID")|$(ls "$R7F/.bionic/tmp" 2>/dev/null | /usr/bin/grep -v "^engaged-$SID.state$")"
fi

finish
