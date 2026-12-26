#!/bin/bash
# tests/session-sweeper.test.sh — hooks/session-sweeper.sh: the landing verdict and the ack that closes a row. No
# resident watcher: every case is one foreground invocation, in a throwaway sandbox git repo; the only machine-global
# fact consulted is the liveness of a process this suite starts and kills itself. Nothing sleeps for a threshold:
# launch times are roster fields (`iso_ago`), artifact ages are mtimes (`backdate`). Rows are hand-built to the
# roster-state/v1 schema of hooks/dispatch-preflight.sh because shapes
# such as an unparseable cadence cannot come from a live dispatch.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/own-pid.sh"
. "$(dirname "$0")/lib/wait.sh"

# W4_SWEEPER_UNDER_TEST=/tmp/mutant.sh runs the suite against a mutated copy.
SWEEPER="${W4_SWEEPER_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-sweeper.sh}"
TMPROOT="$(mktemp -d)"
BG_PIDS=""

cleanup() {
  own_end $BG_PIDS
  chmod -R u+rwX "$TMPROOT" 2>/dev/null
  rm -rf "$TMPROOT"
}
trap cleanup EXIT

# Shape-only session ids: only "a well-formed key, and a second distinct from it" is load-bearing.
SID="4b2f7a10-1c33-4e05-9f21-7d0c5a8e6b44"
SID_FOREIGN="0e91c355-77aa-42d6-b0e8-3c1f2a94d7e0"



make_repo() {  # <label> -> repo path
  local r="$TMPROOT/$1"
  mkdir -p "$r/.bionic/tmp"
  ( cd "$r" && git init -q . 2>/dev/null )
  printf '%s' "$r"
}

roster_of()   { printf '%s/.bionic/tmp/roster-%s.state'          "$1" "${2:-$SID}"; }
ledger_of()   { printf '%s/.bionic/tmp/sweeper-%s.state'         "$1" "${2:-$SID}"; }
state_dir_of(){ printf '%s/.bionic/tmp'                          "$1"; }

iso_ago() {  # <seconds ago> -> UTC ISO-8601, the launched_at shape
  date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || date -u -d "-$1 seconds" +%Y-%m-%dT%H:%M:%SZ
}

backdate() {  # <file> <seconds ago> — sets mtime, the staleness input
  local ts
  ts="$(date -v-"$2"S +%Y%m%d%H%M.%S 2>/dev/null || date -d "-$2 seconds" +%Y%m%d%H%M.%S)"
  touch -t "$ts" "$1"
}

new_roster() {  # <repo>
  roster_header > "$(roster_of "$1")"
}

# Emits one roster-state/v1 row in the writer's field order; every unnamed field takes the empty value.
mkrow() {  # <key=value>...
  local status=confirmed session="$SID" name=agent agent_id=a000 launched_at=""
  local subagent_type=implementor model=opus deliverable="" duration="" progress=""
  local claims="" cadence="" waiver="" tool_use_id=toolu_x source=declared kv
  for kv in "$@"; do
    case "$kv" in
      waiver=*)      waiver="${kv#*=}" ;;
      source=*)      source="${kv#*=}" ;;
      status=*)      status="${kv#*=}" ;;
      session=*)     session="${kv#*=}" ;;
      name=*)        name="${kv#*=}" ;;
      agent_id=*)    agent_id="${kv#*=}" ;;
      launched_at=*) launched_at="${kv#*=}" ;;
      deliverable=*) deliverable="${kv#*=}" ;;
      duration=*)    duration="${kv#*=}" ;;
      progress=*)    progress="${kv#*=}" ;;
      claims=*)      claims="${kv#*=}" ;;
      cadence=*)     cadence="${kv#*=}" ;;
      tool_use_id=*) tool_use_id="${kv#*=}" ;;
      *) printf 'mkrow: unknown key %s\n' "$kv" >&2; return 1 ;;
    esac
  done
  [ -n "$launched_at" ] || launched_at="$(iso_ago 60)"
# The row comes off the production writer (`roster_row`); only house defaults and the unknown-key refusal stay here.
  roster_row_fixture status="$status" session="$session" name="$name" \
    agent_id="$agent_id" launched_at="$launched_at" subagent_type="$subagent_type" \
    model="$model" deliverable="$deliverable" source="$source" duration="$duration" \
    progress="$progress" claims="$claims" cadence="$cadence" waiver="$waiver" \
    tool_use_id="$tool_use_id"
}

add_row() {  # <repo> <key=value>...
  local repo="$1"; shift
  mkrow "$@" >> "$(roster_of "$repo")"
}

# Both runners set globals rather than printing: a `$(...)` would hide the exit code and background pid from `wait` and
# the cleanup trap. The runner is its own watchdog: RC=124 on a run that overruns the bound, so a blocking case fails.

SWEEP_BOUND=20
sweep() {  # <repo> <args...> -> sets OUT, RC; SWEEP_ERR=<file> sends stderr there apart
  local repo="$1"; shift
  ( cd "$repo" && { [ -z "${SWEEP_ERR:-}" ] || exec 2> "$SWEEP_ERR"; } && exec env CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" "$@" ) \
    > "$TMPROOT/sweep.out" 2>&1 &
  local p=$! i=0
  BG_PIDS="$BG_PIDS $(own_pid $p)"
  while kill -0 "$p" 2>/dev/null && [ "$i" -lt $(( SWEEP_BOUND * 10 )) ]; do
    sleep 0.1; i=$((i+1))
  done
  if kill -0 "$p" 2>/dev/null; then
    kill -9 "$p" 2>/dev/null; wait "$p" 2>/dev/null
    RC=124  # clock-wait: a hang guard; the sweep outlived its bound and the case reports it as RC=124
  else
    wait "$p" 2>/dev/null; RC=$?
  fi
  OUT="$(cat "$TMPROOT/sweep.out")"
}

# Like `sweep`, but keeps the streams apart: a verb that exits 0 while complaining on stderr is invisible to a merged capture.
sweep_streams() {  # <repo> <args...> -> sets OUT, ERR, RC
  SWEEP_ERR="$TMPROOT/sweep.err" sweep "$@"; ERR="$(cat "$TMPROOT/sweep.err")"
}

section "Section 1: surface — the two verbs, and the refusals"

R1="$(make_repo s1)"; new_roster "$R1"

OUT="$( cd "$R1" && CLAUDE_CODE_SESSION_ID="" bash "$SWEEPER" verdict 2>&1 )"; RC=$?
expect_eq "no session key REFUSES with exit 3" "3" "$RC"

sweep "$R1"
expect_eq "no verb is a usage error (exit 2)" "2" "$RC"

sweep "$R1" sweep-everything
expect_eq "an unknown verb is a usage error (exit 2)" "2" "$RC"

# The deleted verbs (`arm`, `retire`, `status`) get the unknown-verb refusal, not a silent no-op.
for _dead in arm retire status; do
  sweep "$R1" "$_dead"
  expect_eq "the deleted verb \"$_dead\" is refused as unknown (exit 2)" "2" "$RC"
done
sweep "$R1" arm --tick 1
expect_eq "the deleted --tick flag has no verb left to take it (exit 2)" "2" "$RC"


section "Section 2: the prose-lifted threshold parser (migrated from the deleted loop)"
# `cadence=` arrives as prose; the parser reads known units, a range at its generous end, and guesses nothing else. Its
# one consumer is `row_still_live`, so the observable is the verdict: progress inside the cadence is STILL-LIVE, past it
# UNMET. Each row declares an absent deliverable, so only the cadence separates the two.

R2="$(make_repo s2parse)"; new_roster "$R2"

# <name> <cadence prose> <progress age, seconds> <expected state>
parse_case() {
  local name="$1" cadence="$2" age="$3" want="$4"
  local prog="$R2/prog-$name.md"
  echo "working" > "$prog"; backdate "$prog" "$age"
  add_row "$R2" name="$name" progress="$prog" cadence="$cadence" \
          deliverable="$R2/absent-$name.md" duration="4 hours" launched_at="$(iso_ago 60)"
  sweep "$R2" verdict "$name"
  expect_contains "cadence \"$cadence\" at ${age}s reads $want" "name=$name|state=$want" "$OUT"
}

parse_case in-minutes  "20 minutes"      600  STILL-LIVE
parse_case in-tilde    "every ~10 min"   300  STILL-LIVE
parse_case in-hour     "1 hour"         1800  STILL-LIVE
parse_case in-seconds  "90 seconds"       30  STILL-LIVE
parse_case in-short    "2m"               30  STILL-LIVE

parse_case out-minutes "20 minutes"     1500  UNMET
parse_case out-tilde   "every ~10 min"   900  UNMET
parse_case out-hour    "1 hour"         4200  UNMET
parse_case out-seconds "90 seconds"      200  UNMET
parse_case out-short   "2m"              200  UNMET

# A range is read at its generous end: 35 minutes is inside "30–40 minutes", 45 is not.
parse_case in-range    "30–40 minutes"  2100  STILL-LIVE
parse_case out-range   "30–40 minutes"  2700  UNMET

# Unreadable prose is no guessed interval: the verdict falls through to the disk's answer.
parse_case mush        "whenever it feels right" 30 UNMET
parse_case zero        "0 minutes"               30 UNMET
parse_case units       "20 parsecs"              30 UNMET

# Hours with their minutes are one duration, and a range in words ends at its generous end.
parse_case hm-in       "1h30m"              4000 STILL-LIVE
parse_case hm-out      "1 hour 30 minutes"  6000 UNMET
parse_case hm-zero     "1h 05m"             3800 STILL-LIVE
parse_case to-in       "90 to 150 minutes"  8000 STILL-LIVE
parse_case to-out      "90 to 150 minutes"  9600 UNMET

# Refused forms: `0.5h` (decimal) and `1h30m15s` (numbers outside the pair). `grep -oE` would read a clean pair from
# each (the trailing "5h", the lone "15s"), so a 30-second-old artifact would read STILL-LIVE under that parse.
parse_case malformed-decimal "0.5h"  30 UNMET
parse_case malformed-glued   "1h30m15s" 10 UNMET
parse_case malformed-range   "1-2h 30m" 10 UNMET

# Paired positive: the same artifact under a cadence the parser can read is STILL-LIVE, so the rows above failed on the
# prose, not the clock.
parse_case readable    "5 minutes"                30 STILL-LIVE

parse_case in-30m      "30m"                      30 STILL-LIVE
parse_case in-2h       "2h"                     1800 STILL-LIVE
parse_case in-45s      "45s"                      30 STILL-LIVE

add_row "$R2" name=no-progress cadence="5 minutes" deliverable="$R2/absent-np.md" \
        duration="4 hours" launched_at="$(iso_ago 600)"
sweep "$R2" verdict no-progress
expect_contains "a cadence with no progress path leaves the row UNMET" \
  "name=no-progress|state=UNMET" "$OUT"

# A never-written progress artifact is dated from the launch.
add_row "$R2" name=never-written progress="$R2/no-such-progress.md" cadence="10 minutes" \
        deliverable="$R2/absent-nw.md" duration="4 hours" launched_at="$(iso_ago 120)"
sweep "$R2" verdict never-written
expect_contains "an unwritten progress artifact inside the cadence dates from the launch" \
  "name=never-written|state=STILL-LIVE" "$OUT"
add_row "$R2" name=never-written-late progress="$R2/no-such-progress.md" cadence="10 minutes" \
        deliverable="$R2/absent-nwl.md" duration="4 hours" launched_at="$(iso_ago 1800)"
sweep "$R2" verdict never-written-late
expect_contains "…and past it the same row is UNMET" \
  "name=never-written-late|state=UNMET" "$OUT"

section "Section 3: path safety"
# A repo controls its own .bionic/ contents, so every path the script writes is checked for symlink redirection first.

R3="$(make_repo s3dir)"
rm -rf "$R3/.bionic/tmp"
mkdir -p "$TMPROOT/elsewhere-s3"
ln -s "$TMPROOT/elsewhere-s3" "$R3/.bionic/tmp"
sweep "$R3" ack somebody
expect_eq "a symlinked state directory REFUSES the writing verb (exit 2)" "2" "$RC"
expect_false "nothing was written through the link" test -e "$TMPROOT/elsewhere-s3/sweeper-$SID.state"
sweep "$R3" verdict
expect_eq "…and the reading verb refuses over it too (exit 2)" "2" "$RC"

R3B="$(make_repo s3ledger)"; new_roster "$R3B"
ln -s "$TMPROOT/elsewhere-s3-ledger.state" "$(ledger_of "$R3B")"
sweep "$R3B" ack somebody
expect_eq "a symlinked ledger path REFUSES (exit 2)" "2" "$RC"
expect_false "nothing was written through the ledger link" test -e "$TMPROOT/elsewhere-s3-ledger.state"
# The guard sits ahead of verb dispatch, so the reading verb refuses over the same link.
sweep "$R3B" verdict
expect_eq "…and the reading verb refuses over the same link too (exit 2)" "2" "$RC"

# A symlinked roster splits the verbs: `verdict` refuses (a clean answer over a redirected roster is false), `ack`
# records anyway (the operator asked for the line).
R3C="$(make_repo s3roster)"
roster_row_fixture status=confirmed session="$SID" name=elsewhere duration='1 minute' \
  > "$TMPROOT/elsewhere-s3-roster.state"
ln -s "$TMPROOT/elsewhere-s3-roster.state" "$(roster_of "$R3C")"
sweep "$R3C" verdict
expect_eq "verdict over a symlinked roster REFUSES (exit 2), never a clean session" "2" "$RC"
expect_absent "…and invents no verdict line for the rows it did not read" "landing-verdict/v1|" "$OUT"
sweep "$R3C" ack elsewhere
expect_eq "ack over a symlinked roster still records (exit 0)" "0" "$RC"
expect_contains "…journalling it all the same" "name=elsewhere" \
  "$(grep 'event=ack' "$(ledger_of "$R3C")" 2>/dev/null)"

# A dangling roster symlink is answered the same way: tested before `-f`, which is true through a link to a file and
# false for a dangling one.
R3D="$(make_repo s3dangle)"
ln -s "$TMPROOT/no-such-roster-s3d.state" "$(roster_of "$R3D")"
sweep "$R3D" verdict
expect_eq "verdict over a DANGLING roster symlink refuses the same way (exit 2)" "2" "$RC"

section "Section 4: ack — the orchestrator's completion event"
# A roster row has no completion event of its own; `ack` is the orchestrator's verification made durable. It is read
# through the ledger it appends to and the count it reports: recorded once per name, durably.

R4="$(make_repo s4ack)"; new_roster "$R4"
add_row "$R4" name=done-agent  duration="1 minute" launched_at="$(iso_ago 600)" deliverable="$R4/absent-a.md"
add_row "$R4" name=still-going duration="1 minute" launched_at="$(iso_ago 600)" deliverable="$R4/absent-b.md"
sweep "$R4" ack done-agent
expect_eq "ack exits 0" "0" "$RC"
expect_contains "ack journals an ack event" "event=ack" "$(cat "$(ledger_of "$R4")" 2>/dev/null)"
expect_contains "the ack entry names the row it closed" "name=done-agent" \
  "$(grep 'event=ack' "$(ledger_of "$R4")" 2>/dev/null)"
expect_contains "the ack entry carries the session" "session=$SID" \
  "$(grep 'event=ack' "$(ledger_of "$R4")" 2>/dev/null)"
# The twin row was not closed by its neighbour's ack.
expect_absent "the un-acked twin is not in the ledger" "name=still-going" \
  "$(cat "$(ledger_of "$R4")" 2>/dev/null)"

R5="$(make_repo s5ack)"; new_roster "$R5"
for n in one two three; do
  add_row "$R5" name="row-$n" duration="1 minute" launched_at="$(iso_ago 600)" \
          deliverable="$R5/absent-$n.md"
done
sweep "$R5" ack row-one row-two row-three
sweep "$R5" ack row-one
expect_eq "a repeated ack still exits 0" "0" "$RC"
expect_contains "…while the COUNT of closed rows is de-duplicated by name" "3 row(s) acked" "$OUT"

# A name not on the roster is warned and recorded, never refused.
R6="$(make_repo s6ack)"; new_roster "$R6"
add_row "$R6" name=real-row duration="4 hours" deliverable="$R6/absent.md"
sweep "$R6" ack ghost-row
expect_eq "ack of a name not on the roster still exits 0" "0" "$RC"
expect_contains "…and records it anyway" "name=ghost-row" "$(grep 'event=ack' "$(ledger_of "$R6")")"
# An ack can precede its row: the row that arrives later is closed by the standing ack.
add_row "$R6" name=ghost-row duration="1 minute" launched_at="$(iso_ago 600)" \
        deliverable="$R6/absent-g.md"
sweep "$R6" ack second-ghost
expect_contains "a row that arrived AFTER its ack is counted as closed" "2 row(s) acked" "$OUT"

sweep "$R6" ack
expect_eq "ack with no name is a usage error (exit 2)" "2" "$RC"

# A name cannot forge a ledger field: `clean` folds a `|` to a space, so the line gains no field the operator did not write.
R6P="$(make_repo s6pipe)"; new_roster "$R6P"
sweep "$R6P" ack 'w4-pipe|by=forged'
expect_contains "a | inside an acked name is folded to a space on its ledger line" \
  "name=w4-pipe by=forged|by=" "$(grep 'event=ack' "$(ledger_of "$R6P")" 2>/dev/null)"
expect_absent "…so the name writes no by= field of its own" "|by=forged" \
  "$(grep 'event=ack' "$(ledger_of "$R6P")" 2>/dev/null)"

# The first ack over a ledger holding only its header prints nothing on stderr: `grep -c` prints its count and exits 1
# on zero, so the `|| printf 0` fallback once appended a second line, and no other ack assertion looks at stderr alone.
R7="$(make_repo s7ack)"; new_roster "$R7"
printf '# bionic session sweeper ledger — schema sweeper-ledger/v1 — machine-local, safe to delete\n' \
  > "$(ledger_of "$R7")"
sweep_streams "$R7" ack late-row
expect_eq "the first ack over a header-only ledger exits 0" "0" "$RC"
expect_eq "…and writes NOTHING to stderr" "" "$ERR"
expect_contains "…and journals it" "name=late-row" \
  "$(grep 'event=ack' "$(ledger_of "$R7")" 2>/dev/null)"

sweep "$R7" ack another-row
expect_contains "a later invocation counts the earlier ack too" "2 row(s) acked" "$OUT"

# The ledger line says who closed the row and on what: `by=human|patrol` (default human) and `reason=<word>`; it
# outlives the session and answers why a row closed without its contract landing.
R8A="$(make_repo s8ackby)"; new_roster "$R8A"
add_row "$R8A" name=by-default duration="1 minute" launched_at="$(iso_ago 600)" \
        deliverable="$R8A/absent-d.md"
add_row "$R8A" name=by-patrol duration="1 minute" launched_at="$(iso_ago 600)" \
        deliverable="$R8A/absent-p.md"

sweep "$R8A" ack by-default
expect_eq "an ack with no --by exits 0" "0" "$RC"
expect_contains "…and is attributed to a human, which is what an unattributed ack is" \
  "|name=by-default|by=human" "$(cat "$(ledger_of "$R8A")" 2>/dev/null)"

sweep "$R8A" ack by-patrol --by patrol --reason moot-and-gone
expect_eq "an ack the Patrol writes exits 0" "0" "$RC"
expect_contains "…and carries both the author and the evidence, in that order" \
  "|name=by-patrol|by=patrol|reason=moot-and-gone" "$(cat "$(ledger_of "$R8A")" 2>/dev/null)"

# The attribution is a fact about the ack, never a second class of ack.
expect_contains "a patrol ack closes the row for every reader" "|acked=yes|" \
  "$( cd "$R8A" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" verdict by-patrol 2>/dev/null \
      | grep -F 'landing-verdict/v1|' )"

# An abandoned close is a close: `stop-orders.sh stopped` closes an UNMET row with `--by human --reason abandoned`, and
# the verdict line reports it acked like a hand ack.
add_row "$R8A" name=by-abandon duration="1 minute" launched_at="$(iso_ago 600)" \
        deliverable="$R8A/absent-a.md"
sweep "$R8A" ack by-abandon --by human --reason abandoned
expect_eq "an abandoned ack exits 0" "0" "$RC"
expect_contains "…carries its author and reason on the ledger line" \
  "|name=by-abandon|by=human|reason=abandoned" "$(cat "$(ledger_of "$R8A")" 2>/dev/null)"
expect_contains "…and closes the row for every reader, like any ack" "|acked=yes|" \
  "$( cd "$R8A" && CLAUDE_CODE_SESSION_ID="$SID" bash "$SWEEPER" verdict by-abandon 2>/dev/null \
      | grep -F 'landing-verdict/v1|' )"

# The flags are not names: a mistyped flag must not quietly close a row called `--bye`.
sweep "$R8A" ack by-default --by nobody
expect_eq "--by takes human or patrol, and refuses anything else" "2" "$RC"
sweep "$R8A" ack by-default --by
expect_eq "--by with no value is a usage error" "2" "$RC"
sweep "$R8A" ack --by patrol --reason moot-and-gone
expect_eq "flags alone, with no name, are still a usage error" "2" "$RC"

# The reason is one word: it is machine-read.
sweep "$R8A" ack by-default --reason "two words"
expect_eq "--reason takes one word" "2" "$RC"

# Several names in one call share one attribution.
R8B="$(make_repo s8ackby-many)"; new_roster "$R8B"
for n in one two; do
  add_row "$R8B" name="row-$n" duration="1 minute" launched_at="$(iso_ago 600)" \
          deliverable="$R8B/absent-$n.md"
done
sweep "$R8B" ack row-one row-two --by patrol --reason moot-and-gone

section "Section 5: verdict — the landing readback (epic-16 w1 AC-3, AC-4)"
# The landing predicate: exists AND non-empty AND mtime after the row's `launched_at`; a file already on disk at
# dispatch is not that agent's delivery. Every negative carries its paired positive (same row, one fact about the disk
# changed), since a negative alone cannot tell the predicate caught it from the verb never looking.

RV="$(make_repo vc)"; new_roster "$RV"
L9="$(iso_ago 600)"
DEL9="$RV/report.md"; echo "the landed report" > "$DEL9"
add_row "$RV" name=lander deliverable="$DEL9" duration="4 hours" launched_at="$L9"

sweep "$RV" verdict lander
expect_eq "delivered: a met contract exits 0" "0" "$RC"
expect_contains "delivered: a machine line is printed" "landing-verdict/v1|" "$OUT"
expect_contains "delivered: the line names the row and its state" "name=lander|state=MET" "$OUT"
expect_contains "delivered: the line carries this session" "session=$SID" "$OUT"
expect_contains "delivered: the readback names the file it stat'd" "delivered=$DEL9" "$OUT"

: > "$DEL9"   # exists, zero bytes, written now — only the emptiness is wrong
sweep "$RV" verdict lander
expect_eq "empty: an empty deliverable is UNMET (exit 1)" "1" "$RC"
expect_contains "empty: the state is UNMET" "name=lander|state=UNMET" "$OUT"
expect_contains "empty: the failing conjunct is named" "empty=$DEL9" "$OUT"
expect_absent "empty: and it is not reported as missing" "missing=$DEL9" "$OUT"
echo "written for real this time" > "$DEL9"
sweep "$RV" verdict lander
expect_eq "empty→filled: the paired positive exits 0" "0" "$RC"
expect_contains "empty→filled: the paired positive is MET" "state=MET" "$OUT"

backdate "$DEL9" 1200   # non-empty, but last written 20 min ago against a 10-min-old launch
sweep "$RV" verdict lander
expect_eq "stale: a pre-launch file is UNMET (exit 1)" "1" "$RC"
expect_contains "stale: the failing conjunct is named" "stale=$DEL9" "$OUT"
expect_contains "stale: the detail quotes the row's own launched_at" "launched_at $L9" "$OUT"
touch "$DEL9"
sweep "$RV" verdict lander
expect_eq "stale→rewritten: the paired positive exits 0" "0" "$RC"
expect_contains "stale→rewritten: the paired positive is MET" "state=MET" "$OUT"

rm -f "$DEL9"
sweep "$RV" verdict lander
expect_eq "missing: an absent deliverable is UNMET (exit 1)" "1" "$RC"
expect_contains "missing: the failing conjunct is named" "missing=$DEL9" "$OUT"
expect_absent "missing: and it is not reported as empty" "empty=$DEL9" "$OUT"
echo "finally" > "$DEL9"
sweep "$RV" verdict lander
expect_eq "missing→written: the paired positive exits 0" "0" "$RC"
expect_contains "missing→written: the paired positive is MET" "state=MET" "$OUT"

# A `record/`-led relative deliverable resolves against the docs root (the spelling task briefs use), a bare relative
# path against the project root, and an absolute path stands.
RVR="$(make_repo vrel)"; new_roster "$RVR"
L9R="$(iso_ago 600)"
mkdir -p "$RVR/.bionic/docs/record/epic-17-w6"
echo "the report, where the brief said to put it" > "$RVR/.bionic/docs/record/epic-17-w6/s15.md"
add_row "$RVR" name=docsrooted deliverable="record/epic-17-w6/s15.md" duration="4 hours" \
        launched_at="$L9R"
sweep "$RVR" verdict docsrooted
expect_eq "record/-led: a deliverable under the docs root is MET (exit 0)" "0" "$RC"
expect_contains "record/-led: …and the readback names it as the brief spelled it" \
  "delivered=record/epic-17-w6/s15.md" "$OUT"
expect_absent "record/-led: …and it is not reported missing against the repo root" \
  "missing=record/" "$OUT"

# Paired negative: nothing under the docs root is still missing.
rm -f "$RVR/.bionic/docs/record/epic-17-w6/s15.md"
sweep "$RVR" verdict docsrooted
expect_eq "record/-led: with nothing written there it is UNMET (exit 1)" "1" "$RC"
expect_contains "record/-led: …and the conjunct names the contracted spelling" \
  "missing=record/epic-17-w6/s15.md" "$OUT"

# A file at <repo>/record/… must not satisfy a `record/`-led row, or the resolution would be an alias.
mkdir -p "$RVR/record/epic-17-w6"
echo "the appeasement copy" > "$RVR/record/epic-17-w6/s15.md"
sweep "$RVR" verdict docsrooted
expect_eq "record/-led: a repo-root copy does not satisfy it" "1" "$RC"
expect_contains "record/-led: …still missing, and still named as contracted" \
  "missing=record/epic-17-w6/s15.md" "$OUT"
rm -rf "$RVR/record"

echo "beside the repo root" > "$RVR/plain.md"
add_row "$RVR" name=plainrel deliverable="plain.md" duration="4 hours" launched_at="$L9R"
sweep "$RVR" verdict plainrel
expect_eq "bare relative: still resolved against the project root (exit 0)" "0" "$RC"
expect_contains "bare relative: …and named as contracted" "delivered=plain.md" "$OUT"

echo "absolute" > "$RVR/abs.md"
add_row "$RVR" name=absrow deliverable="$RVR/abs.md" duration="4 hours" launched_at="$L9R"
sweep "$RVR" verdict absrow
expect_eq "absolute: unchanged by the rule (exit 0)" "0" "$RC"
expect_contains "absolute: …and named as contracted" "delivered=$RVR/abs.md" "$OUT"

# `..` is refused, not normalized: a path climbing out of its root is a placement error.
echo "outside" > "$TMPROOT/escaped.md"
add_row "$RVR" name=climber deliverable="record/../../escaped.md" duration="4 hours" \
        launched_at="$L9R"
sweep "$RVR" verdict climber
expect_eq "..: a path that climbs out is UNMET (exit 1)" "1" "$RC"
expect_contains "..: …and the conjunct says it was refused, not that it was missing" \
  "refused=record/../../escaped.md" "$OUT"
expect_absent "..: …and the refusal is not dressed up as an absent file" \
  "missing=record/../../escaped.md" "$OUT"

RVP="$(make_repo vp)"; new_roster "$RVP"
echo "the first half" > "$RVP/one.md"
add_row "$RVP" name=halfway deliverable="$RVP/one.md,$RVP/two.md" duration="4 hours" \
        launched_at="$(iso_ago 600)"
sweep "$RVP" verdict halfway
expect_eq "partial: one absent deliverable is UNMET" "1" "$RC"
expect_contains "partial: the absent one is named" "missing=$RVP/two.md" "$OUT"
expect_absent "partial: the delivered one is not named as a failure" "missing=$RVP/one.md" "$OUT"

RVS="$(make_repo vs)"; new_roster "$RVS"
echo "the first half" > "$RVS/one.md"
add_row "$RVS" name=spaced deliverable="$RVS/one.md, $RVS/two.md" duration="4 hours" \
        launched_at="$(iso_ago 600)"
sweep "$RVS" verdict spaced
expect_eq "spaced list: one absent deliverable is UNMET" "1" "$RC"
expect_contains "spaced list: the absent one is named by its path, the space trimmed" \
  "missing=$RVS/two.md" "$OUT"
echo "the second half" > "$RVS/two.md"
sweep "$RVS" verdict spaced
expect_eq "spaced list: both landed, the paired positive exits 0" "0" "$RC"
expect_contains "spaced list: …and the second is read by its trimmed path" "delivered=$RVS/two.md" "$OUT"

RVD="$(make_repo vd)"; new_roster "$RVD"
mkdir -p "$RVD/record"
add_row "$RVD" name=dirrow deliverable="$RVD/record" duration="4 hours" launched_at="$(iso_ago 600)"
sweep "$RVD" verdict dirrow
expect_eq "empty directory: UNMET (a created path is not a written deliverable)" "1" "$RC"
expect_contains "empty directory: named as empty, never as missing" "empty=$RVD/record" "$OUT"
echo "a landed artifact" > "$RVD/record/report.md"
sweep "$RVD" verdict dirrow
expect_eq "directory with a file in it: the paired positive exits 0" "0" "$RC"
expect_contains "directory with a file in it: MET" "state=MET" "$OUT"

RVB="$(make_repo vb)"; new_roster "$RVB"
L9B="$(iso_ago 600)"
echo "landed" > "$RVB/met.md"
add_row "$RVB" name=row-met    deliverable="$RVB/met.md"   duration="4 hours" launched_at="$L9B"
add_row "$RVB" name=row-unmet  deliverable="$RVB/never.md" duration="4 hours" launched_at="$L9B"
# A genuine waiver row declares no deliverable; a row with both an artifact and a waiver is contradictory (Section 7),
# so it must not stand for WAIVED.
add_row "$RVB" name=row-waived duration="4 hours" launched_at="$L9B" \
        waiver="exploratory probe: no artifact expected"
CLAIM9="$TMPROOT/bionic-verdict-marker-55831.sh"
printf '#!/bin/bash\nsleep 120\n' > "$CLAIM9"; chmod +x "$CLAIM9"
bash "$CLAIM9" & CLAIM9PID=$!; CLAIM9REC="$(own_pid $CLAIM9PID)"; BG_PIDS="$BG_PIDS $CLAIM9REC"
add_row "$RVB" name=row-live claims="$CLAIM9" deliverable="$RVB/never3.md" duration="4 hours" \
        launched_at="$L9B"

sweep "$RVB" verdict
expect_eq "bare verdict: one UNMET row makes the whole run exit 1" "1" "$RC"
expect_eq "bare verdict: one machine line per row, no more" "4" \
  "$(printf '%s\n' "$OUT" | grep -c '^landing-verdict/v1|')"
expect_contains "bare verdict: the delivered row reads MET" "name=row-met|state=MET" "$OUT"
expect_contains "bare verdict: the undelivered row reads UNMET" "name=row-unmet|state=UNMET" "$OUT"
expect_contains "bare verdict: the waived row reads WAIVED" "name=row-waived|state=WAIVED" "$OUT"
expect_contains "bare verdict: the row whose claim is alive reads STILL-LIVE" \
  "name=row-live|state=STILL-LIVE" "$OUT"
expect_contains "bare verdict: the UNMET line still names what is missing" \
  "missing=$RVB/never.md" "$OUT"
expect_contains "bare verdict: the waived line quotes the waiver" "exploratory probe" "$OUT"

sweep "$RVB" verdict row-met
expect_eq "verdict <name>: exactly one machine line" "1" \
  "$(printf '%s\n' "$OUT" | grep -c '^landing-verdict/v1|')"
expect_eq "verdict <name>: a MET row exits 0 even while a sibling row is UNMET" "0" "$RC"
expect_contains "verdict <name>: the line is the row that was asked for" "name=row-met" "$OUT"
expect_absent "verdict <name>: the sibling rows are not answered for" "row-unmet" "$OUT"
sweep "$RVB" verdict row-unmet
expect_eq "verdict <name>: an UNMET row exits 1" "1" "$RC"
expect_contains "verdict <name>: …and names its conjunct" "missing=$RVB/never.md" "$OUT"
own_end "$CLAIM9REC"; wait "$CLAIM9PID" 2>/dev/null
sweep "$RVB" verdict row-live
expect_eq "the same row once its claimed process is gone: UNMET" "1" "$RC"
expect_contains "…and the conjunct is named" "missing=$RVB/never3.md" "$OUT"

RVL="$(make_repo vl)"; new_roster "$RVL"
PROG9="$RVL/w-progress.md"; echo "still working" > "$PROG9"
add_row "$RVL" name=writer progress="$PROG9" cadence="every ~5 minutes" duration="4 hours" \
        deliverable="$RVL/pending.md" launched_at="$(iso_ago 600)"
sweep "$RVL" verdict writer
expect_eq "fresh progress: an undelivered row is STILL-LIVE, not UNMET (exit 0)" "0" "$RC"
expect_contains "fresh progress: the state says so" "state=STILL-LIVE" "$OUT"
expect_contains "fresh progress: the outstanding deliverable is still named" \
  "missing=$RVL/pending.md" "$OUT"
backdate "$PROG9" 1800   # 30 min since the last write, against a 5-minute promise
sweep "$RVL" verdict writer
expect_eq "stale progress: the same row is UNMET once the promise lapses" "1" "$RC"
expect_contains "stale progress: the state says so" "state=UNMET" "$OUT"

RVT="$(make_repo vt)"; new_roster "$RVT"
echo "still working" > "$RVT/notes.md"
add_row "$RVT" name=ended agent_id=aended progress="$RVT/notes.md" cadence="5 minutes" \
        deliverable="$RVT/pending.md" launched_at="$(iso_ago 600)"
sweep "$RVT" verdict ended
expect_contains "ended agent: before its end, fresh notes read STILL-LIVE" "state=STILL-LIVE" "$OUT"
BIONIC_ENDED_ID=aended sweep "$RVT" verdict ended
expect_contains "ended agent: at its own stop, the same notes are no life: UNMET" "state=UNMET" "$OUT"
printf 'turn-end/v1|at=%s|session=%s|name=ended|agent_id=aended|state=UNMET\n' "$(iso_ago 0)" "$SID" >> "$(roster_of "$RVT")"
sweep "$RVT" verdict ended
expect_contains "ended agent: after its turn-end line, the same notes are no life: UNMET" "state=UNMET" "$OUT"
CLAIMT="$TMPROOT/bionic-ended-marker-60412.sh"
printf '#!/bin/bash\nsleep 120\n' > "$CLAIMT"; chmod +x "$CLAIMT"
bash "$CLAIMT" & CLAIMTPID=$!; CLAIMTREC="$(own_pid $CLAIMTPID)"; BG_PIDS="$BG_PIDS $CLAIMTREC"
add_row "$RVT" name=ended agent_id=aended claims="$CLAIMT" progress="$RVT/notes.md" cadence="5 minutes" \
        deliverable="$RVT/pending.md" launched_at="$(iso_ago 600)"
BIONIC_ENDED_ID=aended sweep "$RVT" verdict ended
expect_contains "ended agent: a live claim is still STILL-LIVE" "state=STILL-LIVE" "$OUT"
own_end "$CLAIMTREC"; wait "$CLAIMTPID" 2>/dev/null

RVS="$(make_repo vs)"; new_roster "$RVS"
echo "landed" > "$RVS/final.md"
add_row "$RVS" name=chained status=intended  deliverable="$RVS/never.md" duration="4 hours" \
        launched_at="$(iso_ago 600)"
add_row "$RVS" name=chained status=confirmed deliverable="$RVS/final.md" duration="4 hours" \
        launched_at="$(iso_ago 600)"
sweep "$RVS" verdict
expect_eq "a three-state chain is ONE contract: one line per name" "1" \
  "$(printf '%s\n' "$OUT" | grep -c '^landing-verdict/v1|')"
expect_eq "…and the latest row is the one answered for" "0" "$RC"
expect_contains "…which is the row that landed" "state=MET" "$OUT"

RVF="$(make_repo vf)"; new_roster "$RVF"
add_row "$RVF" name=foreign session="$SID_FOREIGN" deliverable="$RVF/never.md" \
        duration="4 hours" launched_at="$(iso_ago 600)"
sweep "$RVF" verdict
expect_eq "a foreign session's broken row is not this session's UNMET" "0" "$RC"
expect_absent "…and is not answered for at all" "landing-verdict/v1|" "$OUT"

sweep "$RVB" verdict row-met row-unmet
expect_eq "verdict takes at most one name (exit 2)" "2" "$RC"
sweep "$RVB" verdict no-such-agent
expect_eq "a name on no roster row is not an UNMET contract (exit 0)" "0" "$RC"
expect_absent "…and no verdict line is invented for it" "landing-verdict/v1|" "$OUT"
RVE="$(make_repo ve)"
sweep "$RVE" verdict
expect_eq "a session with no roster at all exits 0" "0" "$RC"
expect_absent "…with no verdict lines" "landing-verdict/v1|" "$OUT"
sweep "$RVE" nonsense-verb

RVR="$(make_repo vr)"; new_roster "$RVR"
add_row "$RVR" name=readonly deliverable="$RVR/never.md" duration="4 hours" launched_at="$(iso_ago 600)"
sweep "$RVR" verdict
expect_eq "the read-only run saw its UNMET row" "1" "$RC"
expect_false "verdict writes no ledger" test -e "$(ledger_of "$RVR")"
# The state directory holds the roster it was handed and nothing this verb put there, asserted over the whole directory.
expect_eq "verdict leaves no other state file behind" "roster-$SID.state" \
  "$(ls -1 "$(state_dir_of "$RVR")" 2>/dev/null | tr '\n' ' ' | sed -e 's/ *$//')"

# An acked row is still judged: an ack never closes the contract itself.
sweep "$RVR" ack readonly
expect_eq "the ack is recorded" "0" "$RC"
sweep "$RVR" verdict readonly
expect_eq "an acked row whose artifact is absent is still UNMET" "1" "$RC"
expect_contains "…and still names the missing artifact" "missing=$RVR/never.md" "$OUT"

# A dispatch refused at its brief is no agent: its launching row and its refused row are one cancelled launch, which no
# turn end or pass names. Every negative below sits beside the positive on the same roster: the live row under the
# same name is named, so the silence is the fold's and not a reader that never looked.
RVF="$(make_repo vf)"; new_roster "$RVF"
LF="$(iso_ago 600)"
add_row "$RVF" name=refused-one status=launching tool_use_id=toolu_refA deliverable="$RVF/never.md" \
        duration="4 hours" launched_at="$LF"
add_row "$RVF" name=refused-one status=refused tool_use_id=toolu_refA deliverable="$RVF/never.md" \
        duration="4 hours" launched_at="$LF"
sweep "$RVF" verdict refused-one
expect_eq "refused: a pass over a dispatch refused at its brief exits 0" "0" "$RC"
expect_contains "refused: the name has no contract to hold" "no row named \"refused-one\"" "$OUT"
expect_absent "refused: no verdict line names it" "name=refused-one|" "$OUT"
sweep "$RVF" verdict
expect_eq "refused: the whole-roster pass exits 0" "0" "$RC"
expect_contains "refused: the roster has no contract row" "no contract rows" "$OUT"
expect_absent "refused: the whole pass names no refused row" "landing-verdict/v1|" "$OUT"

# The same name dispatched again and landing: one contract, judged, never AMBIGUOUS.
echo "the redispatch's report" > "$RVF/landed.md"
add_row "$RVF" name=refused-one status=confirmed tool_use_id=toolu_refB deliverable="$RVF/landed.md" \
        duration="4 hours" launched_at="$LF"
sweep "$RVF" verdict refused-one
expect_eq "refused then redispatched: the live contract is judged MET (exit 0)" "0" "$RC"
expect_contains "refused then redispatched: the live row is named" "name=refused-one|state=MET" "$OUT"
expect_absent "refused then redispatched: the refused launch is no second contract" "state=AMBIGUOUS" "$OUT"

RVY="$(make_repo vy)"; new_roster "$RVY"
mv "$(roster_of "$RVY")" "$RVY/real-roster.state"
ln -s "$RVY/real-roster.state" "$(roster_of "$RVY")"
sweep "$RVY" verdict
expect_eq "a symlinked roster refuses (exit 2), it does not report a clean session" "2" "$RC"

section "Section 6: ack — the UNMET warning (epic-16 w1 task 3)"
# An ack does not reach the verdict; acking a row that has not landed records the ack but warns, and journals the
# verdict it overrode.

R16="$(make_repo s16)"; new_roster "$R16"
add_row "$R16" name=unmet-agent deliverable="$R16/absent.md" duration="4 hours" \
        launched_at="$(iso_ago 600)"
sweep "$R16" ack unmet-agent
expect_eq "ack over an UNMET row still exits 0 (it still records)" "0" "$RC"
ACKLINE16="$(grep 'event=ack' "$(ledger_of "$R16")" 2>/dev/null | head -1)"
expect_contains "the ledger line carries verdict=UNMET" "verdict=UNMET" "$ACKLINE16"
expect_contains "…and the failing-conjunct detail" "detail=missing=$R16/absent.md" "$ACKLINE16"

R17="$(make_repo s17)"; new_roster "$R17"
DEL17="$R17/report.md"; echo "landed" > "$DEL17"
add_row "$R17" name=met-agent deliverable="$DEL17" duration="4 hours" launched_at="$(iso_ago 600)"
sweep "$R17" ack met-agent
expect_eq "ack over a MET row exits 0" "0" "$RC"
ACKLINE17="$(grep 'event=ack' "$(ledger_of "$R17")" 2>/dev/null | head -1)"
expect_absent "the ledger line carries no verdict field" "verdict=" "$ACKLINE17"

section "Section 7: own_end — the signal asked goes to a record only while its pid is still that process"
# A process that ignores TERM shows which signal went.

# The holder handles TERM instead of ignoring it: each TERM it receives adds a line to the marks file, and it goes on
# running. The ready file says the handler is installed, so a signal sent before that is never a default TERM.
OWN_MARKS="$TMPROOT/own-term.marks"; OWN_READY="$TMPROOT/own-term.ready"; : > "$OWN_MARKS"
own_marked() { [ "$(wc -l < "$OWN_MARKS" | tr -d ' ')" -ge "$1" ]; }
perl -e '$SIG{TERM} = sub { open(F, ">>", $ARGV[0]); print F "TERM\n"; close F }; open(R, ">", $ARGV[1]); close R; while (1) { sleep 600 }' \
  "$OWN_MARKS" "$OWN_READY" & OWN_P=$!
wait_for 10 test -e "$OWN_READY"
OWN_REC="$(own_pid $OWN_P)"; BG_PIDS="$BG_PIDS $OWN_REC"
own_end -TERM "$OWN_REC"
wait_for 10 own_marked 1
expect_true "OWN1 -TERM is the signal sent: the holder handled a TERM" own_marked 1
expect_true "OWN1 …and it stands: a TERM handled is not a KILL" kill -0 "$OWN_P"
own_end -9 "$OWN_P:Thu_Jan_1_00:00:00_1970"
# A signal that reaches the holder after the call is handled in its turn; one that follows a KILL is never handled.
kill -TERM "$OWN_P"
wait_for 10 own_marked 2
expect_true "OWN2 a record whose start is not the live process's ends nothing: a later TERM is still handled" own_marked 2
expect_true "OWN2 …and the holder stands" kill -0 "$OWN_P"
own_end "$OWN_REC"; wait "$OWN_P" 2>/dev/null
own_dead() { ! kill -0 "$1" 2>/dev/null; }
wait_for 10 own_dead "$OWN_P"
expect_true "OWN3 no signal named: the record's process is killed" own_dead "$OWN_P"

section "Section 8: a message queued for a busy session is said when it is queued, once, and only as its agent's"
# A message to a session in its turn waits in the queue as a `queue-operation` record until the turn ends; the records
# below are the shapes the CLI writes for that and for the delivery after it.
QH="$TMPROOT/qhome"; mkdir -p "$QH/projects/p"; QT="$QH/projects/p/$SID.jsonl"
q_enq() {  # <timestamp> <content> -> a queued record
  jq -nc --arg t "$1" --arg c "$2" '{type:"queue-operation",operation:"enqueue",timestamp:$t,sessionId:"s",content:$c}'
}
q_user() {  # <timestamp> <content> -> a delivered record
  jq -nc --arg t "$1" --arg c "$2" '{type:"user",isSidechain:false,timestamp:$t,message:{role:"user",content:$c}}'
}
RQ="$(make_repo vq)"; new_roster "$RQ"; QD="$RQ/cut-list.md"; echo "the cuts" > "$QD"
add_row "$RQ" name=cut-list deliverable="$QD" duration="4 hours" launched_at="$(iso_ago 600)"
QA="$(iso_ago 30 | sed 's/Z$/.054Z/')"; QB="$(iso_ago 5 | sed 's/Z$/.793Z/')"
QMSG="<agent-message from=\"cut-list\">
The cut list is at $QD.
</agent-message>
"
q_verdict() { BIONIC_CLAUDE_HOME="$QH" sweep "$RQ" verdict cut-list; }
q_enq "$QA" "Create a bionic Issue on it please" > "$QT"
q_verdict
expect_eq "Q0 the agent's message not yet in the transcript: its landed deliverable is unsaid, UNMET (exit 1)" "1" "$RC"
expect_contains "Q0.a …named as no message naming it" "unsaid=cut-list" "$OUT"
q_enq "$QA" "$QMSG" >> "$QT"
q_verdict
expect_eq "Q1 the same message queued, the session in its turn: said, MET (exit 0)" "0|state=MET" \
  "$RC|$(printf '%s' "$OUT" | grep -o 'state=MET')"
expect_contains "Q1.a …said when it was queued" "said=message at ${QA}" "$OUT"
q_events() {  # -> the transcript's events, as the sweeper reads them
  eval "$(sed -n '/^transcript_events() {/,/^}/p' "$SWEEPER")"; transcript_events "$QT"
}
q_user "$QB" "Another Claude session sent a message:
$QMSG" >> "$QT"
expect_eq "Q2 queued, then delivered: one message, at the time it was queued" "R|cut-list|$QA" \
  "$(q_events | awk -F'\t' '$1 == "R" { print $1 "|" $2 "|" $3 }' | paste -sd' ' -)"
q_user "$QB" "Another Claude session sent a message:
$QMSG" >> "$QT"
expect_eq "Q2.a …a second delivery of the same text, never queued, is a second message" "2" \
  "$(q_events | awk -F'\t' '$1 == "R"' | grep -c .)"
q_enq "$QA" "Create a bionic Issue on it please" > "$QT"
q_enq "$QA" "the person, quoting: $QMSG" >> "$QT"
q_enq "$QA" "<task-notification><task-id>acut-list-1</task-id><status>completed</status></task-notification>" >> "$QT"
q_verdict
expect_eq "Q3 a queued record that is not wholly an agent's message is no one's word: the person quoting it, a queued notification" \
  "1|unsaid=cut-list" "$RC|$(printf '%s' "$OUT" | grep -o 'unsaid=cut-list' | head -1)"
expect_eq "Q3.a …the events read over those three records are none" "" "$(q_events)"

finish
