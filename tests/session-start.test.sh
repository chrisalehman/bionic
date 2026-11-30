#!/bin/bash
# tests/session-start.test.sh — hooks/session-start.sh, the post-`/clear` detector: `/clear` re-keys the session id and
# leaves the previous conversation's state on disk; the hook announces it in one stdout block and arms, writes and
# refuses nothing, so every assertion also checks `writes nothing` (`snap` fingerprints the `.bionic` subtree around each
# drive). Nothing is clocked: staleness is a backdated mtime against a tiny `poker-interval:`. The hook reads
# `<claude-home>/sessions/$PPID.json`, so fixtures launch it as a child (never `exec`) of `wrap.sh`.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"

HOOK="${BIONIC_SESSION_START_UNDER_TEST:-${BIONIC_HOOKS_DIR}/session-start.sh}"

eq()  { if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "expected '$2', got '$3'"; fi; }
# has/hasnt read the haystack without a pipe: under pipefail `printf | grep -qF` fails a present needle once the report
# outgrows the pipe buffer.
has()   { expect_contains "$@"; }
hasnt() { expect_absent "$@"; }

command -v jq >/dev/null 2>&1 || { echo "session-start: jq absent — suite cannot run"; exit 1; }

# Most assertions read "rc 0 and no stdout", which a missing hook also produces (the 127 is discarded): prove the
# subject exists and parses first.
[ -f "$HOOK" ] || { echo "session-start: no hook at $HOOK — suite refuses to run"; exit 1; }
bash -n "$HOOK" || { echo "session-start: $HOOK does not parse — suite refuses to run"; exit 1; }

CUR_SID="11111111-2222-3333-4444-555555555555"
OLD_SID="99999999-8888-7777-6666-555555555555"
OLD2_SID="aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
PAY_SID="77777777-6666-5555-4444-333333333333"

WORK=$(mktemp -d)
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT


# A scratch project with `.bionic/tmp` and a tiny poker-interval, so a backdated stamp is stale with no wait; no git
# repository (project_root answers at the nearest real `.bionic/`).
make_env() {  # [interval] -> project dir on stdout
  local dir; dir=$(mktemp -d "$WORK/proj.XXXXXX")
  mkdir -p "$dir/.bionic/tmp"
  printf 'poker-interval: %s\n' "${1:-1s}" > "$dir/.bionic/config.yaml"
  printf '%s' "$dir"
}

# One roster row per status transition (`intended`, `identified`, `confirmed`) as the wall and recorder append them;
# open rows are counted by name, so three rows for one agent are one.
roster_rows() {  # <file> <sid> <name>
  local f="$1" sid="$2" n="$3" st
  for st in intended identified confirmed; do
    roster_row_fixture status="$st" session="$sid" name="$n" \
      agent_id="a$n-1111111111111111" launched_at=2026-09-02T20:00:00Z model= \
      deliverable=".bionic/docs/record/$n.md" >> "$f"
  done
}

# Through the one writer: `swept_marker_write` is hooks/landing-gate.sh's own function (tests/lib/swept-marker.sh); a
# hand-written printf could drift from the originator's fields and stay green.
swept() {  # <file> <sid> <name>
  swept_marker_write "$1" 2026-09-02T21:00:00Z "$2" "$3" "" MET
}

# The ack, the one thing that closes a name: the sweeper's ledger line beside the roster as `sweeper-<sid>.state`. A name
# closes only on an ack stamped after its latest live row's `launched_at=` (2026-09-02T20:00:00Z); a MET marker alone
# closes nothing.
acked() {  # <project> <sid> <name> [at]
  local l="$1/.bionic/tmp/sweeper-$2.state"
  [ -f "$l" ] || printf '# bionic session sweeper ledger — schema sweeper-ledger/v1 — machine-local, safe to delete\n' > "$l"
  printf 'sweeper-ledger/v1|event=ack|at=%s|epoch=0|pid=1|session=%s|name=%s|by=patrol|reason=landed\n' \
    "${4:-2026-09-02T21:30:00Z}" "$2" "$3" >> "$l"
}

backdate() {  # <file> <seconds ago>
  local ts
  ts="$(date -v-"$2"S +%Y%m%d%H%M.%S 2>/dev/null || date -d "-$2 seconds" +%Y%m%d%H%M.%S)"
  touch -t "$ts" "$1"
}

write_stamp() {  # <project> <sid>
  printf 'patrol-stamp/v1|at=2026-09-02T20:00:00Z|session=%s|verb=arm\n' "$2" \
    > "$1/.bionic/tmp/patrol-$2.state"
}

write_open_plan() {  # <project> [name] [step] -> plan path on stdout
  local f="$1/.bionic/docs/plans/fixture/${2:-fixture}.plan.md" l="$1/.bionic/docs/record/${2:-fixture}/run.log"
  mkdir -p "${f%/*}" "${l%/*}"
  printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 15\nintent: bugfix\nrigor: single\nscale: task\n---\n' > "$f"
  printf 'run/v1|ev=step|n=%s|at=2026-11-01T00:00:00Z\n' "${3:-4}" > "$l"
  printf '%s' "$f"
}

write_delivered_plan() { write_open_plan "$1" "${2:-delivered}" 9; }

# A bound marker (lib/binding.sh's shape): `plan=<path>` naming an open run, plus `engaged_at=`, through the real
# `bind_plan` (tests/lib/bound-marker.sh); `plant_engaged` writes an unbound one.
plant_bound() {  # <project> <sid> <plan-path>
  bound_marker "$1" "$2" "$3"
}

plant_engaged() {  # <project> <sid>
  mkdir -p "$1/.bionic/tmp"
  : > "$1/.bionic/tmp/engaged-$2.state"
}

snap() {  # <project>
  find "$1/.bionic" 2>/dev/null | sort | while read -r f; do
    printf '%s %s\n' "$f" "$(stat -f %m "$f" 2>/dev/null || stat -c %Y "$f" 2>/dev/null)"
  done
}

WRAP="$WORK/wrap.sh"
cat > "$WRAP" <<'WRAP_EOF'
#!/bin/bash
# $1 = fixture claude home, $2 = sessionId to record (or "-" for no pid file),
# $3 = hook path. Payload arrives on stdin and is inherited by the child.
# NOT `exec`: the hook must be a CHILD so that its $PPID is this shell's $$,
# which is the pid this file is named for.
if [ "$2" != "-" ]; then
  mkdir -p "$1/sessions"
  printf '{"pid":%s,"sessionId":"%s","cwd":"%s"}\n' "$$" "$2" "$PWD" > "$1/sessions/$$.json"
fi
"${DRIVE_HOOK_BASH:-bash}" "$3"
WRAP_EOF

# One drive. Prints stdout and leaves stdout/stderr/rc in three files: `OUT=$(drive …)` runs in a subshell whose
# assignments are discarded, so status and stderr cross it on disk and `rc` / `errtext` read them back.
STANDING_MARK='goes through the bionic:decision skill'
drive() {  # <project> <source> <env-sid> <payload-sid> <pidfile-sid|-> -> stdout
  local proj="$1" src="$2" esid="$3" psid="$4" fsid="$5" home
  home="$WORK/home.$RANDOM.$RANDOM"; mkdir -p "$home"
  # DRIVE_PLUGIN_ROOT=<dir>: the CLAUDE_PLUGIN_ROOT handed to the hook, empty by default and never inherited.
  # DRIVE_HOOK_BASH=<path>: the bash that runs the hook (§22). DRIVE_LIVE=<sid>: one more live session in the fixture
  # home, at this suite's own pid.
  if [ -n "${DRIVE_LIVE:-}" ]; then
    mkdir -p "$home/sessions"
    printf '{"pid":%s,"sessionId":"%s","cwd":"%s"}\n' "$$" "$DRIVE_LIVE" "$proj" > "$home/sessions/$$.json"
  fi
  (
    cd "$proj" || exit 1
    printf '{"session_id":"%s","transcript_path":"%s","cwd":"%s","hook_event_name":"SessionStart","source":"%s"}' \
      "$psid" "$home/t.jsonl" "$proj" "$src" \
    | CLAUDE_CODE_SESSION_ID="$esid" BIONIC_CLAUDE_HOME="$home" CLAUDE_PLUGIN_ROOT="${DRIVE_PLUGIN_ROOT:-}" \
      DRIVE_HOOK_BASH="${DRIVE_HOOK_BASH:-bash}" bash "$WRAP" "$home" "$fsid" "$HOOK" > "$WORK/last.out" 2>"$WORK/last.err"
  )
  printf '%s' "$?" > "$WORK/last.rc"
  # The standing decision line is printed in every session and is not part of the report the assertions read, so it is
  # removed from what `drive` returns; the raw stdout stays in last.out (§20).
  grep -vF -- "$STANDING_MARK" "$WORK/last.out" || true
}
rc()      { cat "$WORK/last.rc" 2>/dev/null; }
errtext() { cat "$WORK/last.err" 2>/dev/null; }

# Catch-proof: a script exiting 3 with a known stderr line must be read as 3 with that line.
printf '#!/bin/bash\ncat >/dev/null\necho "harness-probe-stderr" >&2\nexit 3\n' > "$WORK/probe.sh"
P0=$(make_env 1s)
BIONIC_SESSION_START_UNDER_TEST_SAVE="$HOOK"; HOOK="$WORK/probe.sh"
drive "$P0" clear "$CUR_SID" "$CUR_SID" "$CUR_SID" >/dev/null
eq  "0.1 the harness reads a non-zero exit as non-zero" "3" "$(rc)"
has "0.2 …and reads the driven script's stderr" "harness-probe-stderr" "$(errtext)"
HOOK="$BIONIC_SESSION_START_UNDER_TEST_SAVE"

section "1 — a predecessor roster on a /clear: the block, and the adopt line"
# The hook driven as the probe left the disk: same process, new sid, the old conversation's roster still open. 3600s,
# not the 1s default: session-start.sh sweeps a dead predecessor's state older than one interval
# (session-sweep.test.sh §7), and OLD_SID's roster is written moments before `drive()`, so a short interval would make
# its freshness a coin flip.
P1=$(make_env 3600s)
roster_rows "$P1/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-ALPHA"
roster_rows "$P1/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-BETA"
swept "$P1/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-BETA"
# W-BETA is closed by the ack the Patrol takes once it sees the agent gone, not by the MET marker alone, so 1.3's "ONE
# open row" counts W-ALPHA only (§18 pins the marker-alone case).
acked "$P1" "$OLD_SID" "W-BETA"
roster_rows "$P1/.bionic/tmp/roster-$CUR_SID.state" "$CUR_SID" "W-MINE"
S1_BEFORE=$(snap "$P1")
OUT=$(drive "$P1" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq   "1.1 exit 0" "0" "$(rc)"
has  "1.2 the block names the predecessor roster file" "roster-$OLD_SID.state" "$OUT"
has  "1.3 …with ONE open row (three status rows for W-ALPHA are one agent)" "1 open row" "$OUT"
has  "1.4 …under the predecessor's sid8" "${OLD_SID:0:8}" "$OUT"
hasnt "1.5 …and THIS session's own open roster is not a predecessor" "roster-$CUR_SID.state" "$OUT"
S1_POKER="$(cd "$(dirname "$HOOK")/.." && pwd -P)/hooks/session-poker.sh"
has  "1.10 …then adopt, by this hook's own poker" "adopt: bash $S1_POKER adopt" "$OUT"
has  "1.11 the session-id triple agrees" "— agree" "$OUT"
eq   "1.12 the hook wrote nothing under .bionic" "$S1_BEFORE" "$(snap "$P1")"

section "2 — startup with nothing to report: silence"
P2=$(make_env 1s)
S2_BEFORE=$(snap "$P2")
OUT=$(drive "$P2" startup "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq "2.1 exit 0" "0" "$(rc)"
eq "2.2 nothing on stdout" "" "$OUT"
eq "2.3 wrote nothing" "$S2_BEFORE" "$(snap "$P2")"

section "3 — no .bionic anywhere above the cwd: silence"
P3=$(mktemp -d "$WORK/bare.XXXXXX")
OUT=$(drive "$P3" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq "3.1 exit 0" "0" "$(rc)"
eq "3.2 nothing on stdout" "" "$OUT"
eq "3.3 no .bionic was created" "" "$(ls -A "$P3")"

section "4 — a divergent session-id triple: DIVERGE, named channel by channel"
P4=$(make_env 1s)
OUT=$(drive "$P4" clear "$CUR_SID" "$PAY_SID" "$OLD_SID")
eq  "4.1 exit 0" "0" "$(rc)"
has "4.2 the verdict is DIVERGE" "DIVERGE" "$OUT"
has "4.3 env is named" "env=$CUR_SID" "$OUT"
has "4.4 payload is named" "payload=$PAY_SID" "$OUT"
has "4.5 pidfile is named" "pidfile=$OLD_SID" "$OUT"
has "4.6 lib/session.sh's divergence warning reached stderr" \
  "session-id: payload $PAY_SID ≠ env $CUR_SID — using env" "$(errtext)"

P4b=$(make_env 1s)
OUT=$(drive "$P4b" clear "$CUR_SID" "$PAY_SID" "-")
has "4.7 an absent pid file is reported absent" "pidfile=absent" "$OUT"
has "4.8 …and two channels that still disagree still DIVERGE" "DIVERGE" "$OUT"

section "5 — a legacy .bionic symlink under .worktrees (AC-11/AC-7.1, ledger C2, narrowed A-orch-24)"
# `wt-three` resolves to this project's own `.bionic` (the alias `spawn-worktree.sh create` plants) and is not reported.
P5=$(make_env 1s)
mkdir -p "$P5/.worktrees/wt-one" "$P5/.worktrees/wt-three"
mkdir -p "$P5/elsewhere/.bionic"
ln -s "$P5/elsewhere/.bionic" "$P5/.worktrees/wt-one/.bionic"
mkdir -p "$P5/.worktrees/wt-two/.bionic"
ln -s "$P5/.bionic" "$P5/.worktrees/wt-three/.bionic"
S5_BEFORE=$(snap "$P5")
OUT=$(drive "$P5" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq  "5.1 exit 0" "0" "$(rc)"
has "5.2 the legacy link is listed" "legacy .bionic symlinks:" "$OUT"
has "5.3 …by its path" ".worktrees/wt-one/.bionic" "$OUT"
hasnt "5.4 …and a real directory beside it is not" ".worktrees/wt-two/.bionic" "$OUT"
hasnt "5.4b …and an alias correctly pointing at the main root's .bionic is not (D7)" \
  ".worktrees/wt-three/.bionic" "$OUT"
eq  "5.5 wrote nothing" "$S5_BEFORE" "$(snap "$P5")"

section "6 — predecessor stamps an older build left: swept per session"
# The class stays so the sweep clears a predecessor's stamp from an older build: 60s interval; predecessors ten minutes
# and five seconds old, and this session's own, backdated.
P6=$(make_env 60s)
write_stamp "$P6" "$OLD_SID";  backdate "$P6/.bionic/tmp/patrol-$OLD_SID.state" 600
write_stamp "$P6" "$OLD2_SID"; backdate "$P6/.bionic/tmp/patrol-$OLD2_SID.state" 5
write_stamp "$P6" "$CUR_SID";  backdate "$P6/.bionic/tmp/patrol-$CUR_SID.state" 600
OUT=$(drive "$P6" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq  "6.1 exit 0" "0" "$(rc)"

# The sweep, per session: both predecessors are dead; the ten-minute-old one is past the 60s window and goes, the
# five-second-old one is deferred alone. This session's 600s-old stamp survives because it is live, not because of its age.
expect_false "6.7 the dead, 600s-old predecessor stamp is swept" \
  test -e "$P6/.bionic/tmp/patrol-$OLD_SID.state"
expect_true "6.8 …while the OTHER dead predecessor, younger than the window, is deferred alone" \
  test -f "$P6/.bionic/tmp/patrol-$OLD2_SID.state"
expect_true "6.9 THIS session's own 600s-old stamp survives — it is live, not young" \
  test -f "$P6/.bionic/tmp/patrol-$CUR_SID.state"
expect_false "6.10 …and no sweep-failure marker appeared — nothing failed here" \
  test -e "$P6/.bionic/tmp/sweep-failed.state"

section "7 — the hook never blocks and never refuses"
# What is left is the degenerate input a real SessionStart can still deliver: no payload, no session key. 3600s: see §1.
P7=$(make_env 3600s)
roster_rows "$P7/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-GAMMA"
S7_BEFORE=$(snap "$P7")
OUT=$( cd "$P7" && printf '' | CLAUDE_CODE_SESSION_ID="" BIONIC_CLAUDE_HOME="$WORK/nohome" bash "$HOOK" 2>/dev/null )
eq "7.1 empty payload, no session key: exit 0" "0" "$?"
eq "7.2 …and still wrote nothing" "$S7_BEFORE" "$(snap "$P7")"
OUT=$( cd "$P7" && printf 'not json at all' | CLAUDE_CODE_SESSION_ID="$CUR_SID" BIONIC_CLAUDE_HOME="$WORK/nohome" bash "$HOOK" 2>/dev/null )
eq "7.3 unparsable payload: exit 0" "0" "$?"

section "8 — an open run, no engagement marker: one line, nothing else (AC-11)"
P8=$(make_env 1s)
PLAN8="$(write_open_plan "$P8")"
roster_rows "$P8/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-DELTA"
write_stamp "$P8" "$OLD_SID"
S8_BEFORE=$(snap "$P8")
OUT=$(drive "$P8" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "8.1 exit 0" "0" "$(rc)"
has   "8.2 the one-line notice names the plan path" "$PLAN8" "$OUT"
has   "8.3 …and names the skill to invoke" "/bionic:canonical-sdlc" "$OUT"
eq    "8.4 exactly one line of output" "1" "$(printf '%s\n' "$OUT" | grep -c .)"
hasnt "8.6 no adopt instruction" "adopt" "$OUT"
hasnt "8.7 no predecessor roster line" "roster-$OLD_SID.state" "$OUT"
eq    "8.9 the hook wrote nothing under .bionic" "$S8_BEFORE" "$(snap "$P8")"

section "9 — an open run + the engagement marker: today's block, unchanged (AC-12)"
P9=$(make_env 3600s)
write_open_plan "$P9" >/dev/null
roster_rows "$P9/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-DELTA"
plant_engaged "$P9" "$CUR_SID"
S9_BEFORE=$(snap "$P9")
OUT=$(drive "$P9" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "9.1 exit 0" "0" "$(rc)"
has   "9.2 the predecessor roster is listed, exactly as with no run open" \
  "roster-$OLD_SID.state" "$OUT"
has   "9.4 …through adopt" "adopt" "$OUT"
hasnt "9.5 the bystander notice does not also print" \
  "invoke /bionic:canonical-sdlc to engage it" "$OUT"
eq    "9.6 the hook wrote nothing under .bionic" "$S9_BEFORE" "$(snap "$P9")"

section "11 — no open run at all: the marker's presence or absence changes nothing (AC-11 pair)"
P11=$(make_env 1s)
OUT=$(drive "$P11" startup "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq "11.1 exit 0" "0" "$(rc)"
eq "11.2 nothing on stdout" "" "$OUT"
P11b=$(make_env 1s)
plant_engaged "$P11b" "$CUR_SID"
OUT=$(drive "$P11b" startup "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq "11.3 exit 0 with the marker present too" "0" "$(rc)"
eq "11.4 …and still nothing on stdout" "" "$OUT"

section "12 — two or more open runs (AC-5, S7)"

echo "--- 12a: two open plans, not engaged: the listing block, and nothing else ---"
P12=$(make_env 1s)
PLAN12A="$(write_open_plan "$P12" alpha)"
PLAN12B="$(write_open_plan "$P12" beta)"
PLAN12C="$(write_delivered_plan "$P12" gamma)"
roster_rows "$P12/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-EPSILON"
write_stamp "$P12" "$OLD_SID"
S12_BEFORE=$(snap "$P12")
OUT=$(drive "$P12" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "12a.1 exit 0" "0" "$(rc)"
has   "12a.2 the header names the count" "bionic: 2 open runs exist here" "$OUT"
has   "12a.3 …and the engage instruction" "invoke /bionic:canonical-sdlc" "$OUT"
has   "12a.4 …and the bind instruction" "session-poker.sh bind <plan>" "$OUT"
# Docs-root-relative, not absolute: the instruction beside the listing says where paths resolve. The absolute row is
# pinned absent beside each relative one, since the relative string is a substring of the absolute one.
has   "12a.5 the first open plan is listed relative to the docs root" \
  "  ${PLAN12A#$P12/.bionic/docs/}" "$OUT"
hasnt "12a.5b …and not as an absolute path" "$P12/.bionic/docs/" "$OUT"
has   "12a.6 the second open plan is listed relative to the docs root" \
  "  ${PLAN12B#$P12/.bionic/docs/}" "$OUT"
eq    "12a.6b both listed paths are indented two spaces" "2" \
  "$(printf '%s\n' "$OUT" | grep -cE '^  .*\.plan\.md$')"
hasnt "12a.7 the CLOSED plan's path is absent" "$(basename "$PLAN12C")" "$OUT"
hasnt "12a.8 no roster text — the listing is the whole block" "predecessor rosters:" "$OUT"
eq    "12a.10 wrote nothing" "$S12_BEFORE" "$(snap "$P12")"

echo ""
echo "--- 12b: one open plan, not engaged: today's singular line, byte-identical to §8 ---"
P12b=$(make_env 1s)
PLAN12b="$(write_open_plan "$P12b")"
S12b_BEFORE=$(snap "$P12b")
OUT=$(drive "$P12b" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "12b.1 exit 0" "0" "$(rc)"
has   "12b.2 the one-line notice names the plan path, exactly as §8.2 pins" "$PLAN12b" "$OUT"
has   "12b.3 …and names the skill to invoke, exactly as §8.3 pins" "/bionic:canonical-sdlc" "$OUT"
eq    "12b.4 exactly one line of output, exactly as §8.4 pins" "1" "$(printf '%s\n' "$OUT" | grep -c .)"
hasnt "12b.5 no count-style header" "open runs exist here" "$OUT"
eq    "12b.6 wrote nothing" "$S12b_BEFORE" "$(snap "$P12b")"

echo ""
echo "--- 12c: two open plans, engaged and bound-open to one: today's engaged block, no listing ---"
P12c=$(make_env 3600s)
PLAN12cA="$(write_open_plan "$P12c" alpha)"
PLAN12cB="$(write_open_plan "$P12c" beta)"
roster_rows "$P12c/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-ZETA"
sed 's/^scale: task$/scale: wave/' "$PLAN12cA" > "$PLAN12cA.tmp" && mv "$PLAN12cA.tmp" "$PLAN12cA"
plant_bound "$P12c" "$CUR_SID" "$PLAN12cA"
S12c_BEFORE=$(snap "$P12c")
OUT=$(drive "$P12c" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "12c.1 exit 0" "0" "$(rc)"
has   "12c.2 the predecessor roster is listed, exactly as an engaged session sees it" \
  "roster-$OLD_SID.state" "$OUT"
hasnt "12c.4 no count-style listing" "open runs exist here" "$OUT"
hasnt "12c.5 the sibling (unbound) plan is not named" "$PLAN12cB" "$OUT"
eq    "12c.6 wrote nothing" "$S12c_BEFORE" "$(snap "$P12c")"

echo ""
echo "--- 12d: two open plans, engaged with an EMPTY (unbound) marker: the listing, then today's engaged block ---"
P12d=$(make_env 3600s)
PLAN12dA="$(write_open_plan "$P12d" alpha)"
PLAN12dB="$(write_open_plan "$P12d" beta)"
roster_rows "$P12d/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-ETA"
plant_engaged "$P12d" "$CUR_SID"   # empty marker: engaged, unbound
S12d_BEFORE=$(snap "$P12d")
OUT=$(drive "$P12d" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "12d.1 exit 0" "0" "$(rc)"
has   "12d.3 …and the bind instruction" "session-poker.sh bind <plan>" "$OUT"
has   "12d.4 the first open plan is listed relative to the docs root" \
  "  ${PLAN12dA#$P12d/.bionic/docs/}" "$OUT"
hasnt "12d.4b …and not as an absolute path" "$P12d/.bionic/docs/" "$OUT"
has   "12d.5 the second open plan is listed relative to the docs root" \
  "  ${PLAN12dB#$P12d/.bionic/docs/}" "$OUT"
has   "12d.6 today's engaged roster block still follows — no early exit" \
  "roster-$OLD_SID.state" "$OUT"
has   "12d.7 …through the adopt line" "adopt: bash " "$OUT"
eq    "12d.8 wrote nothing" "$S12d_BEFORE" "$(snap "$P12d")"

echo ""
echo "--- 12e: ten open plans: the listing is CAPPED at 8, with a trailer naming the rest ---"
# A cap: SessionStart stdout is context the model pays for on every start. `open_runs` stays uncapped (a membership
# predicate with three callers); only the display is bounded, and the header still names the true count.
P12e=$(make_env 1s)
_i=1
while [ "$_i" -le 10 ]; do
  write_open_plan "$P12e" "p$_i" >/dev/null
  _i=$((_i + 1))
done
S12e_BEFORE=$(snap "$P12e")
OUT=$(drive "$P12e" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "12e.1 exit 0" "0" "$(rc)"
has   "12e.2 the header names the TRUE count, not the capped one" \
  "bionic: 10 open runs exist here" "$OUT"
eq    "12e.3 exactly 8 plan lines are listed" "8" \
  "$(printf '%s\n' "$OUT" | grep -cE '^  .*\.plan\.md$')"
hasnt "12e.5 no absolute path anywhere in the block" "$P12e/.bionic/docs/" "$OUT"
eq    "12e.6 wrote nothing" "$S12e_BEFORE" "$(snap "$P12e")"

echo ""
echo "--- 12f: three open plans: all three listed, and NO trailer ---"
P12f=$(make_env 1s)
_i=1
while [ "$_i" -le 3 ]; do
  write_open_plan "$P12f" "q$_i" >/dev/null
  _i=$((_i + 1))
done
S12f_BEFORE=$(snap "$P12f")
OUT=$(drive "$P12f" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "12f.1 exit 0" "0" "$(rc)"
has   "12f.2 the header names the count" "bionic: 3 open runs exist here" "$OUT"
eq    "12f.3 all three plan lines are listed" "3" \
  "$(printf '%s\n' "$OUT" | grep -cE '^  .*\.plan\.md$')"
eq    "12f.5 wrote nothing" "$S12f_BEFORE" "$(snap "$P12f")"

# Eight days ago: past the default 7d `live-window`, so `live_runs` excludes it while `open_runs` still counts it.
QUIET_AGO=$((8 * 86400))

section "13 — live vs open: the quiet-count line replaces the quiet listing (AC-3, S3)"

echo "--- 13a: 3 open, 1 live, not engaged: only the live plan is listed, plus a quiet-count line ---"
P13=$(make_env 1s)
PLAN13A="$(write_open_plan "$P13" alpha)"
PLAN13B="$(write_open_plan "$P13" beta)"
PLAN13C="$(write_open_plan "$P13" gamma)"
backdate "$PLAN13B" "$QUIET_AGO"
backdate "$PLAN13C" "$QUIET_AGO"
S13_BEFORE=$(snap "$P13")
OUT=$(drive "$P13" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "13a.1 exit 0" "0" "$(rc)"
has   "13a.2 the header still names the true OPEN count" "bionic: 3 open runs exist here" "$OUT"
has   "13a.3 the live plan is listed relative to the docs root" \
  "  ${PLAN13A#$P13/.bionic/docs/}" "$OUT"
hasnt "13a.4 the first quiet plan is NOT listed" "$(basename "$PLAN13B")" "$OUT"
hasnt "13a.5 the second quiet plan is NOT listed" "$(basename "$PLAN13C")" "$OUT"
eq    "13a.7 wrote nothing" "$S13_BEFORE" "$(snap "$P13")"

echo ""
echo "--- 13b: same shape, engaged and NOT bound: the quiet-count line still appears ---"
P13b=$(make_env 1s)
PLAN13bA="$(write_open_plan "$P13b" alpha)"
PLAN13bB="$(write_open_plan "$P13b" beta)"
backdate "$PLAN13bB" "$QUIET_AGO"
plant_engaged "$P13b" "$CUR_SID"
OUT=$(drive "$P13b" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq  "13b.1 exit 0" "0" "$(rc)"
has "13b.3 the live plan is listed" "  ${PLAN13bA#$P13b/.bionic/docs/}" "$OUT"
hasnt "13b.4 the quiet plan is not listed" "$(basename "$PLAN13bB")" "$OUT"

echo ""
echo "--- 13c: all open runs live: no quiet-count line at all (anti-vacuity) ---"
P13c=$(make_env 1s)
write_open_plan "$P13c" alpha >/dev/null
write_open_plan "$P13c" beta >/dev/null
OUT=$(drive "$P13c" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
hasnt "13c.1 no quiet-count line when nothing is quiet" "quiet open run(s)" "$OUT"

section "14 — engaged and bound: the bound-run line names the plan and its step (AC-21, S3)"

echo "--- 14a: exactly one open run, engaged and bound to it: one line, nothing else ---"
P14=$(make_env 1s)
PLAN14="$(write_open_plan "$P14")"
plant_bound "$P14" "$CUR_SID" "$PLAN14"
S14_BEFORE=$(snap "$P14")
OUT=$(drive "$P14" startup "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq  "14a.1 exit 0" "0" "$(rc)"
has "14a.2 the bound line names the docs-root-relative plan and its current step" \
  "bionic: bound to ${PLAN14#$P14/.bionic/docs/} — current: 4" "$OUT"
# Two lines: the bound line names the run and its step, the line under it the step file the skill reads. The count is
# pinned exactly: a third line would be predecessor state this fixture has none of.
eq  "14a.3 exactly two lines — the bound line and its step-file pointer; no predecessor state" \
  "2" "$(printf '%s\n' "$OUT" | grep -c .)"
has "14a.3b the second line points at the step file for the plan's own current step" \
  "skills/canonical-sdlc/steps/4.md" "$OUT"
eq  "14a.4 wrote nothing" "$S14_BEFORE" "$(snap "$P14")"

echo ""
echo "--- 14b: the same fixture on resume and on compact: the bound line fires on every source ---"
for BSRC in resume compact; do
  OUT=$(drive "$P14" "$BSRC" "$CUR_SID" "$CUR_SID" "$CUR_SID")
  has "14b.$BSRC the bound line fires on source=$BSRC" \
    "bionic: bound to ${PLAN14#$P14/.bionic/docs/} — current: 4" "$OUT"
done

echo ""
echo "--- 14c: two open runs, engaged and bound to one: the bound line, no listing, roster unaffected ---"
P14c=$(make_env 1s)
PLAN14cA="$(write_open_plan "$P14c" alpha)"
PLAN14cB="$(write_open_plan "$P14c" beta)"
roster_rows "$P14c/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-THETA"
plant_bound "$P14c" "$CUR_SID" "$PLAN14cA"
OUT=$(drive "$P14c" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "14c.1 exit 0" "0" "$(rc)"
has   "14c.2 the bound line names the bound plan" \
  "bionic: bound to ${PLAN14cA#$P14c/.bionic/docs/} — current: 4" "$OUT"
hasnt "14c.3 the sibling (unbound) plan is not named" "$(basename "$PLAN14cB")" "$OUT"
hasnt "14c.4 no count-style listing" "open runs exist here" "$OUT"
has   "14c.5 the predecessor roster still prints alongside it" "roster-$OLD_SID.state" "$OUT"

echo ""
echo "--- 14d: the run's log moves on a step: the bound line prints the log's newest ---"
printf 'run/v1|ev=step|n=5|at=2026-11-02T00:00:00Z\n' >> "$P14/.bionic/docs/record/fixture/run.log"
OUT=$(drive "$P14" resume "$CUR_SID" "$CUR_SID" "$CUR_SID")
has   "14d.1 the bound line names the log's step" "bionic: bound to ${PLAN14#$P14/.bionic/docs/} — current: 5" "$OUT"
has   "14d.2 …and that step's file" "skills/canonical-sdlc/steps/5.md" "$OUT"
hasnt "14d.3 …and not the step before it" "current: 4" "$OUT"

section "15 — engaged, one live run, unbound: the bind line, and otherwise unchanged (S3 scope (c); wave-23 T13, critic C-4)"
# An engaged, unbound session with one open run is told so, as the N>=2 branch lists runs and the bind verb: the one-run
# root is where an engaged session most needs to know it is unbound. The line rides stdout, one header line plus one
# per run (§12's shape). 3600s: see §1.
P15=$(make_env 3600s)
PLAN15="$(write_open_plan "$P15")"
roster_rows "$P15/.bionic/tmp/roster-$OLD_SID.state" "$OLD_SID" "W-IOTA"
plant_engaged "$P15" "$CUR_SID"
S15_BEFORE=$(snap "$P15")
OUT=$(drive "$P15" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "15.1 exit 0" "0" "$(rc)"
hasnt "15.2 no bound line — this session never bound" "bionic: bound to" "$OUT"
hasnt "15.3 no quiet-count line — nothing is quiet" "quiet open run(s)" "$OUT"
has   "15.4 the predecessor roster still prints, exactly as today" "roster-$OLD_SID.state" "$OUT"
eq    "15.5 wrote nothing" "$S15_BEFORE" "$(snap "$P15")"
has   "15.7 …naming the poker's bind verb" "/hooks/session-poker.sh bind <plan>" "$OUT"
has   "15.8 …and then the one run, docs-root-relative, on its own line" \
  "  ${PLAN15#$P15/.bionic/docs/}" "$OUT"
eq    "15.9 …on stdout, the model's channel: nothing of it on stderr" "0" \
  "$(errtext | grep -c 'not bound to it')"
eq    "15.10 …exactly one header line and one run line" "2" \
  "$(printf '%s\n' "$OUT" | grep -c -e 'not bound to it' -e "^  ${PLAN15#$P15/.bionic/docs/}\$")"
plant_bound "$P15" "$CUR_SID" "$PLAN15"
OUT=$(drive "$P15" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
has   "15.11 paired: bound on the same root, the bound line prints" "bionic: bound to" "$OUT"
hasnt "15.12 …and no bind line" "not bound to it" "$OUT"

section "15h — engaged, unbound, the one run HELD by a live session: the line names the holder (wave-23 T15, critic N-2)"
# A run held by another live session is named: §15's bare bind verb is a reflex bind on resume or compaction, so when
# the sole run is held by a live session (the sweeper's predicate, as engage.sh asks it) the header names the holder's
# id prefix and says to bind only when resuming that run. Unheld, it is §15's line.
HOLD_SID="40ld0000-aaaa-4bbb-8ccc-dddddddddddd"
P15h=$(make_env 3600s)
PLAN15h="$(write_open_plan "$P15h")"
plant_engaged "$P15h" "$CUR_SID"
plant_bound "$P15h" "$HOLD_SID" "$PLAN15h"
OUT=$(DRIVE_LIVE="$HOLD_SID" drive "$P15h" compact "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq    "15h.1 exit 0" "0" "$(rc)"
has   "15h.5 …the run still listed on its own line" "  ${PLAN15h#$P15h/.bionic/docs/}" "$OUT"
eq    "15h.6 …exactly one header line and one run line, on stdout" "2" \
  "$(printf '%s\n' "$OUT" | grep -c -e 'not bound to it' -e "^  ${PLAN15h#$P15h/.bionic/docs/}\$")"
eq    "15h.7 …nothing of it on stderr" "0" "$(errtext | grep -c 'not bound to it')"
OUT=$(drive "$P15h" compact "$CUR_SID" "$CUR_SID" "$CUR_SID")
hasnt "15h.9 …and no holder named" "holds it" "$OUT"
has   "15h.10 …and the run on its own line" "  ${PLAN15h#$P15h/.bionic/docs/}" "$OUT"


section "16 — predecessor watches: each record but this session's own, read by the alive rule"
# `watch-<sid>.state` (hooks/watch.sh) per predecessor: watching over a live process, stopped over a dead one, or
# resting and why; this session's own record is not listed (planted too, and the listing omits it).
# fails-when: a predecessor's dead watcher reads as watching, a live one as stopped, or this session is listed.
sleep 600 & W16_LIVE=$!
W16_START="$(bash -c '. "$1/alive.sh" && alive_since "$2"' _ "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib" "$W16_LIVE")"
( exit 0 ) & W16_DEAD=$!; wait "$W16_DEAD" 2>/dev/null
W16_THIRD="33333333-4444-5555-6666-777777777777"
P16=$(make_env 60s)
printf 'state=watching\npid=%s\nstart=%s\n' "$W16_LIVE" "$W16_START" > "$P16/.bionic/tmp/watch-$OLD_SID.state"
printf 'state=watching\npid=%s\nstart=%s\n' "$W16_DEAD" "$W16_START" > "$P16/.bionic/tmp/watch-$OLD2_SID.state"
printf 'state=resting\nwhy=cleared\n' > "$P16/.bionic/tmp/watch-$W16_THIRD.state"
printf 'state=resting\nwhy=person\n' > "$P16/.bionic/tmp/watch-$CUR_SID.state"
OUT=$(drive "$P16" clear "$CUR_SID" "$CUR_SID" "$CUR_SID")
eq  "16.1 exit 0" "0" "$(rc)"
has "16.2 the watches section is present" "predecessor watches:" "$OUT"
has "16.3 a predecessor's live watcher reads watching" "  ${OLD_SID:0:8} — watch watching (pid $W16_LIVE)" "$OUT"
has "16.4 a dead one reads stopped without a word, naming it" "  ${OLD2_SID:0:8} — watch stopped without a word (pid $W16_DEAD)" "$OUT"
has "16.5 a rested one says why" "  ${W16_THIRD:0:8} — watch resting (cleared)" "$OUT"
hasnt "16.6 THIS session's own record is not a predecessor's" "  ${CUR_SID:0:8} — watch" "$OUT"
kill "$W16_LIVE" 2>/dev/null

section "MARKER-REPAIR — a lost load record is written again from the session's transcript, and the words are taken with no new start"
# lib/said.sh `user_said` reads a session only while its load record stands, and only a session start writes one. With
# it gone the refusal names `session-poker.sh marker`, which writes the record again from the transcript
# (hashes=unknown, no sha256 line for doctor's restart reader); then the same words are taken with no second start.
# Anti-vacuity: the sha256-line count is above zero on the hook's record before it reads zero on the repaired one.
# fails-when: the refusal names no repair.
MR_PAY="$(cd "$BIONIC_SCRIPTS_DIR/payload" && pwd -P)"
PMR=$(make_env 60s); PMR_REAL="$(cd "$PMR" && pwd -P)"
MR_CFG="$WORK/mr-config"; MR_REC="$PMR/.bionic/tmp/loaded-$CUR_SID.state"
MR_T="$MR_CFG/projects/$(printf '%s' "$PMR_REAL" | sed 's/[^a-zA-Z0-9]/-/g')/$CUR_SID.jsonl"; mkdir -p "${MR_T%/*}"
jq -c --arg cwd "$PMR_REAL" --arg sid "$CUR_SID" '.message.content = "carry the marker repair through" | .cwd = $cwd | .sessionId = $sid' \
  "$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move/typed.jsonl" > "$MR_T"
mr_said() {  # -> user_said's status, SAID_SESSION and SAID_REFUSED for this session's typed words
  ( cd "$PMR" && CLAUDE_CONFIG_DIR="$MR_CFG" CLAUDE_CODE_SESSION_ID="$CUR_SID" \
      bash -c '. "$1/said.sh" || exit 9; user_said "carry the marker repair"; printf "%s|%s|%s" "$?" "$SAID_SESSION" "$SAID_REFUSED"' _ \
      "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" )
}
mr_marker() {  # -> the marker verb's output and its status, run in the session
  ( cd "$PMR" && CLAUDE_CONFIG_DIR="$MR_CFG" CLAUDE_CODE_SESSION_ID="$CUR_SID" BIONIC_CLAUDE_HOME="$WORK/mr-home" \
      bash "$BIONIC_HOOKS_DIR/session-poker.sh" marker 2>&1; printf '|rc=%s' "$?" )
}
mr_key() { sed -n "s/^$2=//p" "$1" | head -1; }
mr_hashes() { /usr/bin/grep -cE '^[0-9a-f]{64} ' "$1" | tr -d ' '; }
DRIVE_PLUGIN_ROOT="$MR_PAY" drive "$PMR" startup "$CUR_SID" "$CUR_SID" "$CUR_SID" >/dev/null
MR_H0="$(mr_hashes "$MR_REC")"; MR_C0="$(mr_key "$MR_REC" commit)"
expect_eq "MR-0 precondition: the start wrote the record, with its hashes, and the typed words are taken" "yes|0|$CUR_SID|" \
  "$([ "${MR_H0:-0}" -gt 0 ] && echo yes)|$(mr_said)"
rm -f "$MR_REC"
MR_NO="$(mr_said)"
eq  "MR-1 with the record gone the words are refused: no session can be read" "2" "${MR_NO%%|*}"
has "MR-2 …and the refusal names the verb that writes it again" "$CUR_SID (no loaded-$CUR_SID.state; session-poker.sh marker writes it again)" "$MR_NO"
MR_OUT="$(mr_marker)"
has "MR-3 the marker verb exits 0" "|rc=0" "$MR_OUT"
eq  "MR-4 …and writes the record from the transcript: this root, its start instant and directory, hashes unknown" \
  "$MR_PAY|2026-01-01T10:05:00Z|$PMR_REAL|unknown" \
  "$(mr_key "$MR_REC" root)|$(mr_key "$MR_REC" started)|$(mr_key "$MR_REC" cwd)|$(mr_key "$MR_REC" hashes)"
eq  "MR-5 …a commit only where the start named one, and then unknown; no sha256 line for the restart reader" \
  "${MR_C0:+unknown}|0" "$(mr_key "$MR_REC" commit)|$(mr_hashes "$MR_REC")"
eq  "MR-6 after it the same words are taken, with no new start" "0|$CUR_SID|" "$(mr_said)"
MR_CK="$(cksum < "$MR_REC")"; MR_OUT2="$(mr_marker)"
eq  "MR-7 run again over a standing record, it exits 0 and leaves the record as it was" "rc=0|$MR_CK" "${MR_OUT2##*|}|$(cksum < "$MR_REC")"

finish
