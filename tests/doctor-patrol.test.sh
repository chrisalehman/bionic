#!/bin/bash
# tests/doctor-patrol.test.sh — doctor.sh's PATROL section.
#
# Doctor's Patrol section shows each live session of this project: its watch row, then
# `✓ session <short> · <n> open dispatches`, or the launches its roster never saw, and `– none running` when none.
#
# Executed, not sourced (doctor.sh's header), through the one seam lib/patrol.sh offers, BIONIC_CLAUDE_HOME. A
# fixture claude-home carries a `sessions/<id>.json` naming a real live process (a spawned `sleep`) and that
# session's transcript, where each launch is a recorded tool_use; a fixture repo supplies the roster file.
#
# No `printf | grep -q` below (tests/assert-helper-race.test.sh): containment is bash `[[ == * ]]`.
#
# Usage: bash tests/doctor-patrol.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
PAYLOAD="${REPO}/payload"
DOCTOR_SH="${PAYLOAD}/scripts/doctor.sh"

command -v jq >/dev/null 2>&1 || { echo "doctor-patrol.test.sh: jq is required"; exit 1; }

TMP="$(mktemp -d)"
LIVE_PIDS=""
cleanup() {
  for p in $LIVE_PIDS; do kill "$p" 2>/dev/null; done
  rm -rf "$TMP"
}
trap cleanup EXIT

expect_true "payload/scripts/doctor.sh exists" test -f "$DOCTOR_SH"


# A live process `kill -0` will find. It SETS $LIVE_PID rather than printing it: a background job started inside a
# `$(...)` subshell dies when the subshell exits. Call it plain.
spawn_live_pid() {
        # 3600, not 100: the fixture must outlive the suite, not a case; a session whose process exited is reported dead.
  sleep 3600 &
  LIVE_PID=$!
  LIVE_PIDS="${LIVE_PIDS} ${LIVE_PID}"
}

make_claude_home() {  # <sid> <pid> <cwd> -> claude-home dir on stdout
  local sid="$1" pid="$2" cwd="$3" dir
  dir="$(mktemp -d -p "$TMP")"
  mkdir -p "$dir/sessions" "$dir/projects/-fixture-proj"
  jq -nc --arg sid "$sid" --argjson pid "$pid" --arg cwd "$cwd" \
    '{sessionId:$sid,pid:$pid,cwd:$cwd}' > "$dir/sessions/${sid}.json"
  : > "$dir/projects/-fixture-proj/${sid}.jsonl"
  printf '%s' "$dir"
}

make_empty_claude_home() {
  mktemp -d -p "$TMP"
}

transcript_of() {  # <claude-home> <sid>
  printf '%s/projects/-fixture-proj/%s.jsonl' "$1" "$2"
}

make_repo_with_roster() {  # <sid> <open-names...> -- <closed-names...> -> repo dir on stdout
  local sid="$1" dir nm; shift
  dir="$(mktemp -d -p "$TMP")"
  mkdir -p "$dir/.bionic/tmp"
  local f="$dir/.bionic/tmp/roster-${sid}.state"
  local mode=open
  for nm in "$@"; do
    if [ "$nm" = "--" ]; then mode=closed; continue; fi
    roster_row_fixture status=intended session="$sid" name="$nm" >> "$f"
                # The marker in its originator's shape (hooks/landing-gate.sh `SWEPT_SCHEMA`): `state=MET` closes, anything else is
                # a contract judged UNMET, and those travel (`adopt_copy_marker`). A MET marker records a landing, not that the
                # agent left: `roster_open_names` closes a name only on a sweeper ledger ack stamped after the row's
                # `launched_at=` (default 2026-09-02T00:00:00Z).
    if [ "$mode" = "closed" ]; then
      swept_marker_write "$f" 2026-08-27T00:00:01Z "$sid" "$nm" a000 MET
      ack_write "$dir/.bionic/tmp/sweeper-${sid}.state" 2026-09-02T01:00:00Z "$sid" "$nm"
    fi
  done
  printf '%s' "$dir"
}

ack_write() {  # <ledger> <at> <sid> <name>
  [ -f "$1" ] || printf '# bionic session sweeper ledger — schema sweeper-ledger/v1 — machine-local, safe to delete\n' > "$1"
  printf 'sweeper-ledger/v1|event=ack|at=%s|epoch=0|pid=1|session=%s|name=%s|by=patrol|reason=landed\n' \
    "$2" "$3" "$4" >> "$1"
}

make_repo_without_roster() {  # -> repo dir on stdout
  local dir
  dir="$(mktemp -d -p "$TMP")"
  mkdir -p "$dir/.bionic/tmp"
  printf '%s' "$dir"
}

# One launch as the transcript records it: the `Agent` tool_use lib/patrol.sh's scan counts (`_patrol_scan_jq`) plus
# the tool_result it joins to. The result is benign on purpose: a refusal is credited only when a tool_result carrying
# `PreToolUse:Agent hook error:` joins by tool_use_id (`_patrol_join_awk`), so these land in `dispatched=`, none in
# `refused=`. `isSidechain:false` and no `agent_id` key are what the scan's main-thread filters test.
plant_agent_dispatch() {  # <transcript> <tool_use_id>
  local t="$1" tid="$2"
  jq -nc --arg id "$tid" \
    '{type:"assistant",isSidechain:false,
      message:{role:"assistant",content:[{type:"tool_use",id:$id,name:"Agent",
        input:{description:"fixture task",subagent_type:"general-purpose",
               prompt:"Do the fixture work and report back."}}]}}' \
    >> "$t"
  jq -nc --arg id "$tid" \
    '{type:"user",isSidechain:false,
      message:{role:"user",content:[{type:"tool_result",tool_use_id:$id,
        content:"The agent finished and reported back."}]}}' \
    >> "$t"
}


# Doctor must not read the machine it runs on: on the runner's PATH `claude plugin list`, `npm list -g`, `uv
# --version` and the rest would run the real tools. Doctor is launched on a PATH replaced by a fixture directory
# (as doctor-version and doctor-reads) holding only programs doctor RUNS, symlinked from the real ones; nothing it
# only ASKS ABOUT (`claude`, `npm`, `brew`, `notebooklm`, `pnpm`, `uv`) is in it, which doctor renders as missing.
_TOOLS_REAL="bash sh env cat grep sed awk mkdir rm cp mv chmod stat readlink ls tr head tail
sort uniq wc cut jq mktemp find xargs shasum uname date touch diff cmp printf true false
sleep dirname basename realpath id ps df sysctl vm_stat git strings"
_HOST_TOOLS="claude npm brew notebooklm pnpm uv"

BIN="${TMP}/toolbox"
_TOOLS_MISSING=""
mkdir -p "$BIN"
for _t in $_TOOLS_REAL; do
  if _p="$(command -v "$_t" 2>/dev/null)"; then ln -sf "$_p" "${BIN}/${_t}"
  else _TOOLS_MISSING="${_TOOLS_MISSING}${_TOOLS_MISSING:+ }${_t}"; fi
done

FIXTURE_RC="${TMP}/dot.zshrc"
: > "$FIXTURE_RC"


# The probe bound is 15 seconds, doctor's default: `_patrol_scan` runs its jq under `detect_bounded` at it, and a scan
# cut short makes the page drop the session whole. Doctor runs from inside the project it diagnoses (`project_root
# "$PWD"` is `DOCTOR_ROOT`), so the cwd is the fixture repo the session lives in.
run_doctor() {  # <claude-home> <project-cwd>
  ( cd "$2" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$1" BIONIC_PLUGIN_ROOT="$PAYLOAD" BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$DOCTOR_SH" < /dev/null 2>&1 )
}

patrol_block() {  # <full-output>
  printf '%s\n' "$1" | awk '/^PATROL$/{f=1} f'
}

# BIONIC_DOCTOR_ONLY, doctor.sh's test seam: gathers and prints only the "→" fix lines of the Patrol and project
# gathers, PATROL and PROJECT, skipping the dependency sweep and plugin listing (about 7 s of 12). A row may use it
# only if every line it asserts on is one of those; a row asserting a fix line ABSENT only because that line has one
# producer, a single `fix` call. Section 9 checks that the filtered PATROL..end block is the whole page's. Every
# section keeps one whole run, `run_doctor`, to catch a defect at the entry point.
run_doctor_only() {  # <claude-home> <project-cwd>
  ( cd "$2" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" BIONIC_DOCTOR_ONLY="PATROL,PROJECT,FIXES" \
      BIONIC_CLAUDE_HOME="$1" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      BIONIC_DOCTOR_PROBE_SECONDS=15 bash "$DOCTOR_SH" < /dev/null 2>&1 )
}

section "Section 1: no live Patrol anywhere"

EMPTY_HOME="$(make_empty_claude_home)"
EMPTY_PROJ="$(make_repo_without_roster)"
OUT1="$(run_doctor "$EMPTY_HOME" "$EMPTY_PROJ")"
PB1="$(patrol_block "$OUT1")"

expect_match    "1: the fallback line prints" "*none running*" "$PB1"
expect_no_match "2: no session line prints alongside the fallback" "*session*" "$PB1"

# T37: OUT1 is a whole run, read for each host tool's absence: a tool reached through the host's PATH prints as
# installed, one the directory withholds as absent. `brew` is asked only by the `--updates` page, so it is read from
# the directory itself. A directory missing a real program, or a page with no THIRD PARTY table, is itself a leak.
_dep_row() {  # <name> <page> — the THIRD PARTY row that names it
  printf '%s\n' "$2" | awk -v n="$1" '$2 == n'
}
_T37_LEAK=""
[ -z "$_TOOLS_MISSING" ] || _T37_LEAK="${_T37_LEAK} missing:${_TOOLS_MISSING// /,}"
[ -e "${BIN}/jq" ] || _T37_LEAK="${_T37_LEAK} no-jq-in-directory"
[[ "$OUT1" == *"THIRD PARTY"* ]] || _T37_LEAK="${_T37_LEAK} no-third-party-table"
for _t in $_HOST_TOOLS; do
  [ -e "${BIN}/${_t}" ] && _T37_LEAK="${_T37_LEAK} ${_t}(in-directory)"
done
[[ "$OUT1" == *"the claude CLI is not on PATH"* ]] || _T37_LEAK="${_T37_LEAK} claude(page)"
[[ "$OUT1" == *"npm is not on PATH"* ]]            || _T37_LEAK="${_T37_LEAK} npm(page)"
for _t in pnpm uv notebooklm; do
  _row="$(_dep_row "$_t" "$OUT1")"
  [[ "$_row" == *"not installed"* ]] || _T37_LEAK="${_T37_LEAK} ${_t}(page: '${_row}')"
done
expect_eq "T37: a whole run reaches none of claude, npm, brew, notebooklm, pnpm, uv outside the tool directory" \
  "" "${_T37_LEAK# }"

section "Section 2: one live Patrol, one open dispatch (singular)"

SID2="cccccccc-1111-2222-3333-444455556666"
SHORT2="${SID2%%-*}"
spawn_live_pid; PID2="$LIVE_PID"
# The session's cwd must be the fixture repo: patrol_roster_state() resolves the roster's location from it.
REPO2="$(make_repo_with_roster "$SID2" beta -- alpha)"
HOME2="$(make_claude_home "$SID2" "$PID2" "$REPO2")"
TR2="$(transcript_of "$HOME2" "$SID2")"
: >> "$TR2"

OUT2="$(run_doctor "$HOME2" "$REPO2")"
PB2="$(patrol_block "$OUT2")"

expect_match "3: the running Patrol prints session · singular open dispatch" \
  "*✓ session ${SHORT2} · 1 open dispatch*" "$PB2"
expect_no_match "4: 'dispatches' (plural) does not also appear on that line" \
  "*1 open dispatches*" "$PB2"

expect_no_match "5: the reconstruction narrative header is gone" \
  "*reconstructed from the transcript*" "$PB2"
expect_no_match "9: the interval-provenance detail is gone" "*came from the poker*" "$PB2"
expect_no_match "10: the 'dispatch wall' row is gone" "*dispatch wall*" "$PB2"
expect_no_match "11: the this-repo cwd detail is gone" "*this repo*" "$PB2"

section "Section 7: a firing Patrol with NO roster file and launches in the transcript"

# A session whose launch-time hook never registered (hooks do not survive a continue, a /clear+resume or a
# /reload-plugins) writes no roster, and a doctor that renders that absence as the number zero prints `✓ session … ·
# 0 open dispatches` while agents run. The renderer must read `patrol-roster/v1 … present=no` and `patrol-wall/v1 …
# blind=N`; the row keeps its ✓, since the session is live.

SID7="ffffffff-1111-2222-3333-444455556666"
SHORT7="${SID7%%-*}"
spawn_live_pid; PID7="$LIVE_PID"
REPO7="$(make_repo_without_roster)"
HOME7="$(make_claude_home "$SID7" "$PID7" "$REPO7")"
TR7="$(transcript_of "$HOME7" "$SID7")"
: >> "$TR7"
plant_agent_dispatch "$TR7" "toolu_a1"
plant_agent_dispatch "$TR7" "toolu_a2"
plant_agent_dispatch "$TR7" "toolu_a3"

OUT7="$(run_doctor "$HOME7" "$REPO7")"
PB7="$(patrol_block "$OUT7")"

expect_match "27: an absent roster is rendered as absent, not as a count" \
  "*✓ session ${SHORT7} · roster absent — launches unrecorded*" "$PB7"
expect_no_match "28: and the row makes no open-dispatch claim at all" \
  "*open dispatch*" "$PB7"
# All three: `blind` counts from the roster's own birth, and with no roster there is no window. These launches carry
# no `timestamp`, which both readers treat as in-window; Section 12 separates the two with dated launches.
expect_match "29: an undatable transcript is counted whole — the fix line names all three" \
  "*session ${SHORT7}: 3 launches unrostered → re-invoke /bionic:canonical-sdlc*" "$OUT7"

section "Section 9: one cure, two surfaces — and the column budget"

SID8="aaaaaaaa-9999-2222-3333-444455556666"
spawn_live_pid; PID8="$LIVE_PID"
REPO8="$(make_repo_with_roster "$SID8" beta)"
HOME8="$(make_claude_home "$SID8" "$PID8" "$REPO8")"
TR8="$(transcript_of "$HOME8" "$SID8")"
: >> "$TR8"
plant_agent_dispatch "$TR8" "toolu_a1"
plant_agent_dispatch "$TR8" "toolu_a2"
plant_agent_dispatch "$TR8" "toolu_a3"

OUT8="$(run_doctor "$HOME8" "$REPO8")"
PB8="$(patrol_block "$OUT8")"

# One cure, one surface: the cure doctor prints and the row beside it come from one record, `patrol-wall/v1`.
lines_matching() {  # <text> <glob> -> the matching lines
  local line out=""
  while IFS= read -r line || [ -n "$line" ]; do
    # shellcheck disable=SC2053  # RHS is a glob on purpose
    if [[ "$line" == $2 ]]; then out="${out}${line}"$'\n'; fi
  done <<< "$1"
  printf '%s' "$out"
}

CURE='re-invoke /bionic:canonical-sdlc'
PATROL_LIB_TEXT="$(cat "${PAYLOAD}/scripts/lib/patrol.sh")"
DOCTOR_TEXT="$(cat "$DOCTOR_SH")"
DOCTOR_WALL_LINE="$(lines_matching "$DOCTOR_TEXT" '*patrol-wall/v1*')"
expect_match "33: payload/scripts/doctor.sh reads the patrol-wall/v1 record" \
  "*patrol-wall/v1*" "$DOCTOR_WALL_LINE"
expect_match "33b: …and lib/patrol.sh is where that schema token is defined" \
  "*PATROL_WALL_SCHEMA=\"patrol-wall/v1\"*" "$PATROL_LIB_TEXT"
expect_match "34: payload/scripts/doctor.sh spells the cure" "*${CURE}*" "$DOCTOR_TEXT"

# Measured with the product's own ruler (lib/width.sh `bionic_cols`: every glyph on these rows is three bytes and one
# column). It over-counts `→` as three columns, which makes the wall stricter than the terminal, never looser.
# shellcheck source=/dev/null
. "${PAYLOAD}/scripts/lib/width.sh"

first_over_budget() {  # <text> -> the first line wider than the budget, or empty
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    [ -n "$line" ] || continue
    if [ "$(bionic_cols "$line")" -gt "$BIONIC_LINE_WIDTH" ]; then printf '%s' "$line"; return 0; fi
  done <<< "$1"
  return 0
}

# Two captures separated by a real newline: `$(...)` strips the trailing one and would glue the two fix lines.
NEW_FIX="$(lines_matching "$OUT7" '*launches unrostered*')
$(lines_matching "$OUT8" '*launches unrostered*')"

expect_match "35: both new fix lines were extracted for measurement" \
  "*3 launches unrostered*2 launches unrostered*" "$(printf '%s' "$NEW_FIX" | tr '\n' ' ')"

WIDE="$(first_over_budget "${PB7}
${PB8}
${NEW_FIX}")"
if [ -z "$WIDE" ]; then
  ok "36: every new Patrol row and fix line fits the ${BIONIC_LINE_WIDTH}-column budget"
else
  no "36: every new Patrol row and fix line fits the ${BIONIC_LINE_WIDTH}-column budget" \
     "$(bionic_cols "$WIDE") columns: ${WIDE}"
fi

# A filtered page must carry the same lines as the whole one, on Section 7's fixture; the whole page's PATROL..end
# block and launches-unrostered line are the control for each filtered assertion.
ONLY7="$(run_doctor_only "$HOME7" "$REPO7")"
expect_nonempty "36b: the filtered run prints a PATROL block (the equality below is not over air)" \
  "$(patrol_block "$ONLY7")"
expect_eq "36c: …and it is the whole page's PATROL..end block, line for line" \
  "$PB7" "$(patrol_block "$ONLY7")"
expect_eq "36d: …and its fix line is the whole page's, line for line" \
  "$(lines_matching "$OUT7" '*launches unrostered*')" "$(lines_matching "$ONLY7" '*launches unrostered*')"
expect_match "36e: the whole page has the tables the filtered page leaves out" "*THIRD PARTY*" "$OUT7"
expect_no_match "36f: …and the filtered page has neither a table nor the header" "*THIRD PARTY*" "$ONLY7"
expect_no_match "36g: …nor the verdict line" "*→ * problem*" "$ONLY7"

# An unknown section name is refused before anything is gathered: one stderr line, status 2, nothing on stdout.
KNOWN_OUT="$( cd "$EMPTY_PROJ" && PATH="$BIN" BIONIC_DOCTOR_ONLY="PATROL" BIONIC_CLAUDE_HOME="$EMPTY_HOME" \
  BIONIC_PLUGIN_ROOT="$PAYLOAD" bash "$DOCTOR_SH" 2>/dev/null < /dev/null )"
expect_match "36g2: the same call with only a known name prints that section" "*none running*" "$KNOWN_OUT"
UNK_ERR="$( cd "$EMPTY_PROJ" && PATH="$BIN" BIONIC_DOCTOR_ONLY="PATROL,NOPE" BIONIC_CLAUDE_HOME="$EMPTY_HOME" \
  BIONIC_PLUGIN_ROOT="$PAYLOAD" bash "$DOCTOR_SH" 2>&1 >/dev/null < /dev/null )"
UNK_RC=$?
UNK_OUT="$( cd "$EMPTY_PROJ" && PATH="$BIN" BIONIC_DOCTOR_ONLY="PATROL,NOPE" BIONIC_CLAUDE_HOME="$EMPTY_HOME" \
  BIONIC_PLUGIN_ROOT="$PAYLOAD" bash "$DOCTOR_SH" 2>/dev/null < /dev/null )"
expect_eq "36h: an unknown section name exits 2" "2" "$UNK_RC"
expect_match "36i: …with one line on stderr naming the section" "doctor.sh: unknown section 'NOPE'*" "$UNK_ERR"
expect_eq "36j: …exactly one line" "1" "$(printf '%s\n' "$UNK_ERR" | grep -c .)"
expect_eq "36k: …and nothing on stdout" "" "$UNK_OUT"

section "Section 10: a firing Patrol with NO roster file and NOTHING dispatched"

# The healthy half of `present=no`, and why Section 7's row is gated on a count rather than the file: the roster is
# written by the first dispatch (hooks/dispatch-preflight.sh), so a healthy session that has not dispatched has no
# roster either. This is Section 7's fixture with the three `Agent` tool_uses removed; `blind` separates the two, and
# `0 open dispatches` is true here.

SID10="bbbbbbbb-7777-2222-3333-444455556666"
SHORT10="${SID10%%-*}"
spawn_live_pid; PID10="$LIVE_PID"
REPO10="$(make_repo_without_roster)"
HOME10="$(make_claude_home "$SID10" "$PID10" "$REPO10")"
TR10="$(transcript_of "$HOME10" "$SID10")"
: >> "$TR10"

OUT10="$(run_doctor "$HOME10" "$REPO10")"
PB10="$(patrol_block "$OUT10")"

expect_match "37: a session that dispatched nothing keeps its true zero" \
  "*✓ session ${SHORT10} · 0 open dispatches*" "$PB10"
expect_no_match "38: and is never described as a missing record" \
  "*roster absent*" "$PB10"
expect_no_match "39: nor earns an unrostered-launch fix line it cannot have" \
  "*session ${SHORT10}: * unrostered*" "$OUT10"

section "Section 11: two projects on one machine — doctor answers about ONE"

# A PATROL section naming sessions of OTHER projects while the `active run` row resolves the caller's own plan would
# contradict itself. `patrol_report` emits `here=yes|no` per live session, and doctor.sh's parse loop reads `here=`.
#
# The address is `project_root`, not a string compare: a session's cwd is routinely a subdirectory of its project, so
# session A stands in `${REPO_A}/sub/deeper`, which resolves onto the project only through lib/root.sh; a literal
# `cwd = root` test passes every other case here and fails this one.

SID_A="11111111-aaaa-2222-3333-444455556666"
SHORT_A="${SID_A%%-*}"
SID_B="22222222-bbbb-2222-3333-444455556666"
SHORT_B="${SID_B%%-*}"

spawn_live_pid; PID_A="$LIVE_PID"
spawn_live_pid; PID_B="$LIVE_PID"

# Project A, the one doctor is pointed at: one open dispatch, the session two directories below the root.
REPO_A="$(make_repo_with_roster "$SID_A" beta -- alpha)"
mkdir -p "${REPO_A}/sub/deeper"
HOME_AB="$(make_claude_home "$SID_A" "$PID_A" "${REPO_A}/sub/deeper")"
TR_A="$(transcript_of "$HOME_AB" "$SID_A")"
: >> "$TR_A"

# Project B, unrelated, with its own live session, firing Patrol and two Patrol jobs, so a doctor that listened to
# it would emit a duplicate-Patrol fix line.
REPO_B="$(make_repo_with_roster "$SID_B" gamma delta)"
jq -nc --arg sid "$SID_B" --argjson pid "$PID_B" --arg cwd "$REPO_B" \
  '{sessionId:$sid,pid:$pid,cwd:$cwd}' > "${HOME_AB}/sessions/${SID_B}.json"
: > "${HOME_AB}/projects/-fixture-proj/${SID_B}.jsonl"
TR_B="$(transcript_of "$HOME_AB" "$SID_B")"
: >> "$TR_B"
: >> "$TR_B"

OUT11="$(run_doctor "$HOME_AB" "$REPO_A")"
PB11="$(patrol_block "$OUT11")"

expect_match "40: the session belonging to THIS project prints, resolved from a subdirectory" \
  "*✓ session ${SHORT_A} · 1 open dispatch*" "$PB11"
expect_no_match "41: the other project's live session is not listed here" \
  "*session ${SHORT_B}*" "$PB11"
expect_no_match "43: and no row is attributed to the other project's roster" \
  "*2 open dispatches*" "$PB11"

section "Section 12: the wall-blind window is scoped to the roster's OWN birth"
#
# Counted over the transcript's whole life, `agents` and `refused` would read a session's earlier wave, run before
# `.bionic/tmp` was last wiped, against a roster that began at the wipe, and doctor would print `N launches
# unrostered → re-invoke /bionic:canonical-sdlc` at a wall that had rostered everything since.
#
# Every launch here is dated, on both sides of the roster's creation instant, the only shape where the windowed and
# lifetime answers differ. 12a is the false alarm, silent; 12b a real gap inside the window, still named; 12c the
# fallback 12a must not disturb. Assertion numbers continue the file's sequence (75+): a label is the identity a red
# line is looked up by.

plant_agent_dispatch_at() {  # <transcript> <tool_use_id> <iso ts>
  local t="$1" tid="$2" ts="$3"
  jq -nc --arg id "$tid" --arg ts "$ts" \
    '{type:"assistant",isSidechain:false,timestamp:$ts,
      message:{role:"assistant",content:[{type:"tool_use",id:$id,name:"Agent",
        input:{description:"fixture task",subagent_type:"general-purpose",
               prompt:"Do the fixture work and report back."}}]}}' \
    >> "$t"
  jq -nc --arg id "$tid" --arg ts "$ts" \
    '{type:"user",isSidechain:false,timestamp:$ts,
      message:{role:"user",content:[{type:"tool_result",tool_use_id:$id,
        content:"The agent finished and reported back."}]}}' \
    >> "$t"
}

# Nothing sleeps: "before the roster" is a timestamp a day old, "inside the window" is now.
iso_ago() {  # <seconds ago> -> UTC ISO-8601
  date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ 2>/dev/null \
    || date -u -d "-$1 seconds" +%Y-%m-%dT%H:%M:%SZ
}

# `patrol_window` reads `stat %B` / `%W`; a filesystem answering 0 records no birth, so the window falls back to
# empty and every arm would read the whole transcript, a correct fallback and a useless test.
S12_BIRTH_OK=yes
S12_PROBE="$TMP/birth-probe"; : > "$S12_PROBE"
S12_B="$(stat -f %B "$S12_PROBE" 2>/dev/null || stat -c %W "$S12_PROBE" 2>/dev/null)"
case "${S12_B:-0}" in ''|*[!0-9]*|0) S12_BIRTH_OK=no ;; esac

if [ "$S12_BIRTH_OK" = no ]; then
  no "75: this filesystem records no file birth time — Section 12 cannot run" \
     "stat %B/%W returned '${S12_B:-}' for $S12_PROBE"
else

# --- 12a: a wave BEFORE this roster's birth, one rostered dispatch inside the window ---
SID12A="12aaaaaa-1111-2222-3333-444455556666"
SHORT12A="${SID12A%%-*}"
spawn_live_pid; PID12A="$LIVE_PID"
REPO12A="$(make_repo_with_roster "$SID12A" wave-two-row)"   # <- the roster is born HERE
HOME12A="$(make_claude_home "$SID12A" "$PID12A" "$REPO12A")"
TR12A="$(transcript_of "$HOME12A" "$SID12A")"
: >> "$TR12A"
plant_agent_dispatch_at "$TR12A" "toolu_w1a" "$(iso_ago 86400)"   # wave one, before the wipe
plant_agent_dispatch_at "$TR12A" "toolu_w1b" "$(iso_ago 86400)"
plant_agent_dispatch_at "$TR12A" "toolu_w1c" "$(iso_ago 86400)"
plant_agent_dispatch_at "$TR12A" "toolu_w1d" "$(iso_ago 86400)"
plant_agent_dispatch_at "$TR12A" "toolu_w2a" "$(iso_ago 0)"       # wave two, and it IS rostered

OUT12A="$(run_doctor "$HOME12A" "$REPO12A")"
PB12A="$(patrol_block "$OUT12A")"

expect_match "75: a live wall's row prints its true, in-window open count (1)" \
  "*✓ session ${SHORT12A} · 1 open dispatch*" "$PB12A"
expect_no_match "76: …and earns NO fix line — the earlier wave is not this roster's blind spot" \
  "*session ${SHORT12A}: * unrostered*" "$OUT12A"

# --- 12b: the paired negative — a REAL gap INSIDE the window still fires ---
SID12B="12bbbbbb-1111-2222-3333-444455556666"
SHORT12B="${SID12B%%-*}"
spawn_live_pid; PID12B="$LIVE_PID"
REPO12B="$(make_repo_with_roster "$SID12B" wave-two-row)"
HOME12B="$(make_claude_home "$SID12B" "$PID12B" "$REPO12B")"
TR12B="$(transcript_of "$HOME12B" "$SID12B")"
: >> "$TR12B"
plant_agent_dispatch_at "$TR12B" "toolu_w1a" "$(iso_ago 86400)"
plant_agent_dispatch_at "$TR12B" "toolu_w1b" "$(iso_ago 86400)"
plant_agent_dispatch_at "$TR12B" "toolu_w1c" "$(iso_ago 86400)"
plant_agent_dispatch_at "$TR12B" "toolu_w1d" "$(iso_ago 86400)"
plant_agent_dispatch_at "$TR12B" "toolu_w2a" "$(iso_ago 0)"   # rostered
plant_agent_dispatch_at "$TR12B" "toolu_w2b" "$(iso_ago 0)"   # NOT rostered
plant_agent_dispatch_at "$TR12B" "toolu_w2c" "$(iso_ago 0)"   # NOT rostered

OUT12B="$(run_doctor_only "$HOME12B" "$REPO12B")"
PB12B="$(patrol_block "$OUT12B")"

expect_match "77: …and a wall that missed a dispatch INSIDE the window is still caught" \
  "*✓ session ${SHORT12B} · 1 open dispatch*" "$PB12B"
expect_match "78: the fix line counts the window's own gap (2), not the transcript's lifetime (6)" \
  "*session ${SHORT12B}: 2 launches unrostered → re-invoke /bionic:canonical-sdlc*" "$OUT12B"

# --- 12c: the fallback the fix must not disturb — no roster at all, undatable launches ---
SID12C="12cccccc-1111-2222-3333-444455556666"
SHORT12C="${SID12C%%-*}"
spawn_live_pid; PID12C="$LIVE_PID"
REPO12C="$(make_repo_without_roster)"
HOME12C="$(make_claude_home "$SID12C" "$PID12C" "$REPO12C")"
TR12C="$(transcript_of "$HOME12C" "$SID12C")"
: >> "$TR12C"
plant_agent_dispatch "$TR12C" "toolu_c1"
plant_agent_dispatch "$TR12C" "toolu_c2"

OUT12C="$(run_doctor_only "$HOME12C" "$REPO12C")"
PB12C="$(patrol_block "$OUT12C")"

expect_match "79: no roster to scope a window by — the row still says the record is absent" \
  "*✓ session ${SHORT12C} · roster absent — launches unrecorded*" "$PB12C"
expect_match "80: …with a fix line for both unrostered launches" \
  "*session ${SHORT12C}: 2 launches unrostered → re-invoke /bionic:canonical-sdlc*" "$OUT12C"

# The window asked directly, so a section that went green because the window came back empty cannot pass unnoticed.
S12_WIN="$(bash -c '. "$1"; patrol_window "$2" "$3"' _ "${BIONIC_HOOKS_DIR}/../payload/scripts/lib/patrol.sh" "$REPO12A" "$SID12A" 2>/dev/null)"
expect_regex "81: the Patrol library dates 12a's roster — the window is a real instant, not empty" \
  '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$S12_WIN"

fi


section "Section 18: the watch, one row per engaged session of this project"

# hooks/watch.sh keeps `watch-<sid>.state` in the project's tmp directory and doctor reads it through `watch_verdict`,
# the reading the dispatch wall refuses on: a live watcher and a rested watch are rows; a watcher that died without a
# word, and a session that has ended a turn since it engaged with no watch at all, are each a fix line. Fixture: a
# live session whose cwd is a fixture repo carrying the engagement marker and a watch record in hooks/watch.sh's
# shape; the turn end is the transcript's `stop_hook_summary` record. The same session, unengaged, gets no watch row.
# fails-when: a dead watcher or a session never watched reads clean, or a live or rested watch earns a fix.
SID18="cccccccc-1818-2222-3333-444455556666"; SHORT18="${SID18%%-*}"
spawn_live_pid; PID18="$LIVE_PID"
spawn_live_pid; W18_LIVE="$LIVE_PID"
W18_START="$(bash -c '. "$1/alive.sh" && alive_since "$2"' _ "${PAYLOAD}/scripts/lib" "$W18_LIVE")"
( exit 0 ) & W18_DEAD=$!; wait "$W18_DEAD" 2>/dev/null
REPO18="$(make_repo_without_roster)"
HOME18="$(make_claude_home "$SID18" "$PID18" "$REPO18")"
TR18="$(transcript_of "$HOME18" "$SID18")"
w18_iso() { date -u -v-"$1"S +%Y-%m-%dT%H:%M:%SZ; }
printf '{"type":"user","timestamp":"%s","message":{"role":"user","content":"go"}}\n{"type":"system","subtype":"stop_hook_summary","timestamp":"%s"}\n' \
  "$(w18_iso 900)" "$(w18_iso 300)" >> "$TR18"
W18_REC="$REPO18/.bionic/tmp/watch-$SID18.state"

printf 'state=watching\npid=%s\nstart=%s\n' "$W18_LIVE" "$W18_START" > "$W18_REC"
OUT18="$(run_doctor "$HOME18" "$REPO18")"
expect_no_match "S18.1 the control: a session bionic never engaged gets no watch row" "*session ${SHORT18} · watch:*" "$(patrol_block "$OUT18")"
printf 'plan=none\nengaged_at=%s\n' "$(w18_iso 600)" > "$REPO18/.bionic/tmp/engaged-$SID18.state"
OUT18="$(run_doctor_only "$HOME18" "$REPO18")"
expect_match "S18.2 an engaged session's live watcher is a row" "*session ${SHORT18} · watch: watching (pid ${W18_LIVE})*" "$(patrol_block "$OUT18")"
expect_no_match "S18.2a …and no fix" "*session ${SHORT18}: * watch*" "$OUT18"
printf 'state=resting\nwhy=person\n' > "$W18_REC"
OUT18="$(run_doctor_only "$HOME18" "$REPO18")"
expect_match "S18.3 a rested watch is a row saying why" "*session ${SHORT18} · watch: resting (person)*" "$(patrol_block "$OUT18")"
printf 'state=watching\npid=%s\nstart=%s\n' "$W18_DEAD" "$W18_START" > "$W18_REC"
OUT18="$(run_doctor_only "$HOME18" "$REPO18")"
expect_match "S18.4 a watcher that died without a word is a fix naming it" \
  "*session ${SHORT18}: the watch died (pid ${W18_DEAD}) → end a turn; its end starts another*" "$OUT18"
rm -f "$W18_REC"
OUT18="$(run_doctor_only "$HOME18" "$REPO18")"
expect_match "S18.5 no watch record after a turn end since engagement is a fix" \
  "*session ${SHORT18}: no watch has started → exit claude and start it again*" "$OUT18"

finish
