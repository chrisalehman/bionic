#!/bin/bash
# tests/doctor-fleet.test.sh — doctor's RESOURCES section and the three run-scoped rows.
#
#   RESOURCES. The live probe, and per live session holding a preflight attestation in this project, the budget
#   that session dispatches under. A version-1 attestation prints as "no budget recorded", never as zeroes.
#   THE ACTIVE RUN. Doctor prints what `active_run` sees (the plan, its step, how long since it was touched), so a
#   person can tell a machine whose walls are armed from one whose walls are inert.
#   PREDECESSOR ROSTERS. A `/clear` leaves the previous roster on disk with rows nobody will close; doctor lists
#   them, counting through lib/patrol.sh's `patrol_roster_state`, never the tick's adopt verb.
#   LEGACY .bionic SYMLINKS. `<wt>/.bionic -> <main>/.bionic` was once planted by spawn-worktree.sh; lib/root.sh now
#   steps over such a link, so one left on disk is a silent second path to the same state. Doctor lists them.
#
# Hermetic: doctor runs with its cwd inside a fixture project holding its own `.bionic/`. The "live" sessions are
# session files naming THIS test's own pid, alive by construction.
#
# Usage: bash tests/doctor-fleet.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/swept-marker.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
PAYLOAD="${REPO}/payload"
DOCTOR_SH="${PAYLOAD}/scripts/doctor.sh"

command -v jq >/dev/null 2>&1 || { echo "doctor-fleet.test.sh: jq is required"; exit 1; }

TMP="$(mktemp -d /tmp/bionic-doctor-fleet.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

CHOME="${TMP}/claude-home"
mkdir -p "${CHOME}/plugins" "${CHOME}/sessions"
PROJ="${TMP}/proj"
mkdir -p "${PROJ}/.bionic/tmp" "${PROJ}/.bionic/docs/plans/w"
FIXTURE_RC="${TMP}/dot.zshrc"
: > "$FIXTURE_RC"

# The sessions are live because their pid is this process: a fabricated pid would be dropped by `patrol_live_sessions`.
LIVE_PID=$$
SID_V2="aaaaaaaa-1111-2222-3333-444444444444"
SID_V1="bbbbbbbb-5555-6666-7777-888888888888"
GONE_SID="cccccccc-9999-0000-1111-222222222222"

write_session() {  # <file-stem> <session-id> <pid>
  jq -nc --arg sid "$2" --arg cwd "$PROJ" --argjson pid "$3" \
    '{pid:$pid, sessionId:$sid, cwd:$cwd, startedAt:1788000000000, status:"busy"}' \
    > "${CHOME}/sessions/$1.json"
}

BUDGET="writers=22 suites=18 worktrees=32 test_jobs=18 source=probe"
write_attestation_v2() {  # <session-id>
  {
    printf '# bionic environment attestation — machine-local, safe to delete\n'
    printf 'version=2\nkind=preflight-attestation\n'
    printf 'session_id=%s\n' "$1"
    printf 'written_at=1788000000\nrepo=%s\n' "$PROJ"
    printf 'cores=18\nmem_gb=128\ndisk_free_gb=1663\nload_1m=2.28\nos=darwin\n'
    printf 'budget=%s\n' "$BUDGET"
  } > "${PROJ}/.bionic/tmp/preflight-$1.state"
}
write_attestation_v1() {  # <session-id>
  {
    printf '# bionic environment attestation — machine-local, safe to delete\n'
    printf 'version=1\nkind=preflight-attestation\n'
    printf 'session_id=%s\n' "$1"
    printf 'written_at=1788000000\nrepo=%s\n' "$PROJ"
  } > "${PROJ}/.bionic/tmp/preflight-$1.state"
}

# ─── The bin dir: real tools doctor legitimately needs, and nothing else
#
# PATH is replaced: doctor's THIRD PARTY table asks the machine's package managers (`brew`, `npm ls -g`, `npx`,
# `pnpm store path`, `uv tool list`) outside `BIONIC_DOCTOR_PROBE_SECONDS`, which took 32 seconds a run with the full
# PATH. Nothing here asserts a dependency row, so the fixture is a machine with base tools only. It also owns the
# set doctor asks `command -v` about (six `brew-dep` rows live under /opt/homebrew; with the CLI off PATH four
# `mcp-server` rows turn `unknown`): every program doctor RUNS is symlinked from the real one, every program it only
# ASKS ABOUT is an inert stub answering `--version`, and `claude` is present or absent because this file says so.
_TOOLS_REAL="bash sh env cat grep sed awk mkdir rm cp mv chmod stat readlink ls tr head tail
sort uniq wc cut jq mktemp find xargs shasum uname date touch diff cmp printf true false
sleep dirname basename realpath id ps df sysctl vm_stat git strings cksum"
_TOOLS_STUB="node pnpm gh rg uv docker aws perl"

make_tool_dir() {  # <dir> <claude: yes|no> -> prints the reals it could NOT find
  local d="$1" want="$2" t p missing=""
  mkdir -p "$d"
  for t in $_TOOLS_REAL; do
    if p="$(command -v "$t" 2>/dev/null)"; then ln -sf "$p" "${d}/${t}"
    else missing="${missing}${missing:+ }${t}"; fi
  done
  for t in $_TOOLS_STUB; do
    printf '#!/bin/sh\ncase "$1" in --version) echo 1.0.0 ;; esac\nexit 0\n' > "${d}/${t}"
    chmod +x "${d}/${t}"
  done
    # A CLI that answers "no such thing" to `claude mcp get <name>`, as a real CLI does with no MCP server
    # registered: present-and-negative and absent are different renders, and this suite's AC-7 pair tells them apart.
  if [ "$want" = yes ]; then
    printf '#!/bin/sh\nexit 1\n' > "${d}/claude"; chmod +x "${d}/claude"
  else
    rm -f "${d}/claude"
  fi
  printf '%s' "$missing"
}

BIN="${TMP}/toolbox"
BIN_NO_CLAUDE="${TMP}/toolbox-no-claude"
_TOOLS_MISSING="$(make_tool_dir "$BIN" yes)$(make_tool_dir "$BIN_NO_CLAUDE" no)"
if [ -z "$_TOOLS_MISSING" ]; then ok "T0: the fixture's tool directory carries every program doctor runs"
else no "T0: a program doctor runs is missing from the fixture's tool directory" "$_TOOLS_MISSING"; fi

run_doctor() {
  ( cd "$PROJ" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$CHOME" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$DOCTOR_SH" < /dev/null 2>&1 )
}

run_doctor_no_claude() {  # the same machine with the CLI off PATH (AC-7)
  ( cd "$PROJ" && HOME="$TMP" PATH="$BIN_NO_CLAUDE" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$CHOME" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$DOCTOR_SH" < /dev/null 2>&1 )
}

# doctor_section <output> <SECTION NAME> -> the lines under that heading in doctor's own rendered output. An output
# EXTRACTOR, not the framework's section() banner.
doctor_section() {
  printf '%s\n' "$1" | awk -v h="$2" '
    $0 == h { on = 1; next }
    on && /^[A-Z][A-Z ]*$/ { on = 0 }
    on { print }'
}

section "Section 1: the live probe"

OUT1="$(run_doctor)"
RES1="$(doctor_section "$OUT1" "RESOURCES")"

expect_match "1: the section exists" "*machine*" "$RES1"
expect_match "2: it names cores, memory, free disk, load and os" \
  "*core*GB*free*load*" "$RES1"

section "Section 2: a version-2 attestation prints its recorded budget and source"

write_session "1001" "$SID_V2" "$LIVE_PID"
write_attestation_v2 "$SID_V2"

OUT2="$(run_doctor)"
RES2="$(doctor_section "$OUT2" "RESOURCES")"

expect_match "3: the session is named by its short id" "*${SID_V2%%-*}*" "$RES2"
expect_match "4: the budget is the recorded string, not a re-derivation" \
  "*writers=22 suites=18 worktrees=32 test_jobs=18*" "$RES2"
expect_match "5: and the source it was recorded with" "*source=probe*" "$RES2"

section "Section 3: a version-1 attestation records no budget, and says so"

write_session "1002" "$SID_V1" "$LIVE_PID"
write_attestation_v1 "$SID_V1"

OUT3="$(run_doctor)"
RES3="$(doctor_section "$OUT3" "RESOURCES")"

expect_match "6: the v1 session is named" "*${SID_V1%%-*}*" "$RES3"
expect_match "7: with the honest line, never a budget of zeroes" \
  "*${SID_V1%%-*}*no budget recorded*" "$RES3"
expect_no_match "8: and no fabricated writers count rides it" \
  "*${SID_V1%%-*}*writers=*" "$RES3"

section "Section 4: the active-run row"

# A run the `active_run` predicate calls OPEN: a page at version 15 whose run's log stands at a step below 9.
cat > "${PROJ}/.bionic/docs/plans/w/wave.plan.md" <<'PLAN'
---
canonical_sdlc_version: 15
integration-branch: main
---

# a fixture plan
PLAN
mkdir -p "${PROJ}/.bionic/docs/record/wave"
printf 'run/v1|ev=step|n=4|at=2026-11-01T00:00:00Z\n' > "${PROJ}/.bionic/docs/record/wave/run.log"

OUT4="$(run_doctor)"

expect_match "9: the row names the plan the predicate resolved" "*active run*wave.plan.md*" "$OUT4"
expect_match "10: and the step it is on" "*active run*current: 4*" "$OUT4"
printf 'run/v1|ev=step|n=5|at=2026-11-02T00:00:00Z\n' >> "${PROJ}/.bionic/docs/record/wave/run.log"
expect_match "10b: a later step the run's log appends is the step it is on" "*active run*current: 5*" "$(run_doctor)"

# Closed: the log's step 9. `active_run` refuses, and the row follows it rather than report a run nobody is in.
printf 'run/v1|ev=step|n=9|at=2026-11-03T00:00:00Z\n' >> "${PROJ}/.bionic/docs/record/wave/run.log"

OUT5="$(run_doctor)"
expect_match "11: a closed run reads as no active run" "*active run*none*" "$OUT5"
expect_no_match "12: and does not quote a step" "*active run*current: 9*" "$OUT5"

# The permission-answers row: the hook's off switch (`on`/`off`) and the path `answers_path` returns for this root.
# Doctor reads and creates nothing, so a missing `.bionic/config.yaml`, a missing log directory and an unset HOME
# are all rows, not errors.
_pa_row() { printf '%s\n' "$1" | grep -m1 'permission answers'; }
_pa_expect_path="$( cd "$PROJ" && . "${PAYLOAD}/scripts/lib/root.sh" \
                      && HOME="$TMP" answers_path "$(project_root "$PWD")" )"
_pa_tilde="~${_pa_expect_path#"$TMP"}"
expect_nonempty "12a: the answer log's path is derived by answers_path (the oracle is not empty)" "$_pa_expect_path"

PA_ROW="$(_pa_row "$OUT5")"
expect_nonempty "12b: the project section has a permission-answers row" "$PA_ROW"
expect_match "12c: a config with no key reads on" "*permission answers*on *" "$PA_ROW"
expect_match "12d: and names the path answers_path prints for this root" "*${_pa_tilde}*" "$PA_ROW"
expect_no_match "12e: and does not read off" "*permission answers*off*" "$PA_ROW"
if [ ! -e "$(dirname "$_pa_expect_path")" ]; then ok "12f: doctor created no log directory to name it"
else no "12f: doctor created the log directory" "$(dirname "$_pa_expect_path")"; fi

mkdir -p "${PROJ}/.bionic"
printf 'permission-answers: false\n' > "${PROJ}/.bionic/config.yaml"
PA_ROW="$(_pa_row "$(run_doctor)")"
expect_nonempty "12g: the row is there with the switch off" "$PA_ROW"
expect_match "12h: permission-answers: false reads off" "*permission answers*off *" "$PA_ROW"
expect_match "12i: and still names the log" "*${_pa_tilde}*" "$PA_ROW"

for _pa_val in true 'yes' 'False' '"false"x' 'off' '0'; do
  printf 'permission-answers: %s\n' "$_pa_val" > "${PROJ}/.bionic/config.yaml"
  PA_ROW="$(_pa_row "$(run_doctor)")"
  expect_match "12j: permission-answers: ${_pa_val} reads on (only the literal false is off)" \
    "*permission answers*on *" "$PA_ROW"
done
printf "permission-answers: 'false'\n" > "${PROJ}/.bionic/config.yaml"
PA_ROW="$(_pa_row "$(run_doctor)")"
expect_match "12k: a quoted false reads off, as the hook's config_value reads it" \
  "*permission answers*off *" "$PA_ROW"
rm -f "${PROJ}/.bionic/config.yaml"

PA_ROW="$(_pa_row "$( cd "$PROJ" && HOME= PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$CHOME" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      BIONIC_DOCTOR_PROBE_SECONDS=15 bash "$DOCTOR_SH" < /dev/null 2>&1 )")"
expect_nonempty "12l: with no HOME the row is still there" "$PA_ROW"
expect_match "12m: and says there is no path rather than printing an empty one" \
  "*permission answers*no log path*" "$PA_ROW"
expect_no_match "12n: and prints no path" "*logs/*" "$PA_ROW"

section "Section 5: predecessor rosters with open rows"

# A roster of a session that is NOT live: three dispatches, one swept closed by the landing gate, one never answered
# for, one answered with a FAILED contract.
#
# The markers are the originator's exact shape (hooks/landing-gate.sh: `landing-swept/v1|at=…|session=…|name=…|
# agent_id=…|state=…`): `patrol_roster_state` closes by the `state=MET` field. W-ALPHA is closed by a sweeper ledger
# ack stamped after its launch (`roster_open_names`, the predicate every wall shares), so the rows carry a real
# launch stamp.
#
# The UNMET row is the discriminator: with one closed, one unanswered and one UNMET the count is 2, where a reader
# that ignored the close would say 3 and one that closed on any marker would say 1. This is the predecessor path
# (doctor's `_run_add`), not the live PATROL block doctor-patrol.test.sh covers.
{
  roster_header
  roster_row_fixture status=intended session="$GONE_SID" name=W-ALPHA agent_id= launched_at=2026-09-02T00:00:00Z
  roster_row_fixture status=intended session="$GONE_SID" name=W-BETA  agent_id= launched_at=2026-09-02T00:00:00Z
  roster_row_fixture status=intended session="$GONE_SID" name=W-GAMMA agent_id= launched_at=2026-09-02T00:00:00Z
  swept_marker_write /dev/stdout 2026-09-02T00:00:02Z "$GONE_SID" W-GAMMA a001 UNMET
} > "${PROJ}/.bionic/tmp/roster-${GONE_SID}.state"
GONE_LEDGER="${PROJ}/.bionic/tmp/sweeper-${GONE_SID}.state"
fleet_ack() {  # <name> — the sweeper ledger's ack line, in its writer's shape, after the launch
  [ -f "$GONE_LEDGER" ] || printf '# bionic session sweeper ledger — schema sweeper-ledger/v1 — machine-local, safe to delete\n' > "$GONE_LEDGER"
  printf 'sweeper-ledger/v1|event=ack|at=2026-09-02T00:00:03Z|epoch=0|pid=1|session=%s|name=%s|by=patrol|reason=landed\n' \
    "$GONE_SID" "$1" >> "$GONE_LEDGER"
}
fleet_ack W-ALPHA

OUT6="$(run_doctor)"

expect_match "13: the predecessor roster is listed by its short id" \
  "*predecessor*${GONE_SID%%-*}*" "$OUT6"
expect_match "14 (T17: was '…the MET row is not among them'): with the count of rows nobody closed — the acked row is not among them" \
  "*predecessor*2 open*" "$OUT6"
# The paired half: a MET marker records a landing, not an agent gone, so flipping W-GAMMA to MET leaves the count at
# 2 and acking it takes it to 1; otherwise "2 open" fits a reader that stopped closing rows altogether.
sed 's/|name=W-GAMMA|agent_id=a001|state=UNMET$/|name=W-GAMMA|agent_id=a001|state=MET/' \
  "${PROJ}/.bionic/tmp/roster-${GONE_SID}.state" > "${PROJ}/.bionic/tmp/roster.met" \
  && mv "${PROJ}/.bionic/tmp/roster.met" "${PROJ}/.bionic/tmp/roster-${GONE_SID}.state"
OUT6B="$(run_doctor)"
expect_match "14b (T17: was '…and flipping that same marker to MET closes it'): a MET marker alone closes nothing — still 2 open" \
  "*predecessor*2 open*" "$OUT6B"
fleet_ack W-GAMMA
OUT6C="$(run_doctor)"
expect_match "14c …and an ack after its launch closes it (14 discriminates)" \
  "*predecessor*1 open row*" "$OUT6C"
# Restored to the two-open state: the marker back to UNMET, W-GAMMA's ack off the ledger.
sed 's/|name=W-GAMMA|agent_id=a001|state=MET$/|name=W-GAMMA|agent_id=a001|state=UNMET/' \
  "${PROJ}/.bionic/tmp/roster-${GONE_SID}.state" > "${PROJ}/.bionic/tmp/roster.unmet" \
  && mv "${PROJ}/.bionic/tmp/roster.unmet" "${PROJ}/.bionic/tmp/roster-${GONE_SID}.state"
grep -v '|name=W-GAMMA|' "$GONE_LEDGER" > "$GONE_LEDGER.tmp" && mv "$GONE_LEDGER.tmp" "$GONE_LEDGER"
# Matched per line: a whole-output glob would span from the predecessor row down to RESOURCES, where a live
# session's short id legitimately appears.
PRED_LINES="$(printf '%s\n' "$OUT6" | awk '/predecessor/')"
expect_no_match "15: a LIVE session's roster is not called a predecessor" \
  "*${SID_V2%%-*}*" "$PRED_LINES"

section "Section 6: legacy .bionic symlinks under .worktrees/ (narrowed AC-11/AC-7.1, A-orch-24)"

# `alpha` resolves somewhere else (a mis-pointed link, the legacy shape). `beta` is a real directory. `gamma`
# resolves to THIS project's own `.bionic`, which `spawn-worktree.sh create` plants on purpose, so it must not be
# reported: `worktree_legacy_links` (lib/worktree.sh) is the one predicate deciding this.
mkdir -p "${PROJ}/.worktrees/alpha" "${PROJ}/.worktrees/beta" "${PROJ}/.worktrees/gamma"
mkdir -p "${PROJ}/elsewhere/.bionic"
ln -s "${PROJ}/elsewhere/.bionic" "${PROJ}/.worktrees/alpha/.bionic"
mkdir -p "${PROJ}/.worktrees/beta/.bionic"   # a real directory is not a legacy link
ln -s "${PROJ}/.bionic" "${PROJ}/.worktrees/gamma/.bionic"

OUT7="$(run_doctor)"

expect_match "16: a mis-pointed symlinked worktree is listed" "*legacy .bionic symlink*alpha*" "$OUT7"
expect_no_match "17: a real .bionic directory is not" "*legacy .bionic symlink*beta*" "$OUT7"
expect_no_match "17b: an alias correctly pointing at the main root's .bionic is not (D7)" \
  "*legacy .bionic symlink*gamma*" "$OUT7"
expect_match "18: and the row carries a repair" "*legacy .bionic symlink*1*" "$OUT7"

section "Section 6b: the attestation set is THIS PROJECT's, not the machine's"

# Doctor must not say "none has taken an attestation in this project" when `<proj>/.bionic/tmp/preflight-<sid>.state`
# is on disk. A `/clear` re-keys the session, so the one that took the attestation is routinely gone; the set read is
# the files, `${root}/.bionic/tmp/preflight-*.state`, bounded to this project by path, whether or not the writer runs.

GONE_ATT_SID="dddddddd-3333-4444-5555-666677778888"
write_attestation_v2 "$GONE_ATT_SID"   # …and NO session file: its writer is gone

# A second project on the same machine, with its own attestation, which must not reach this page.
OTHER="${TMP}/other-proj"
mkdir -p "${OTHER}/.bionic/tmp"
OTHER_SID="eeeeeeee-3333-4444-5555-666677778888"
{
  printf '# bionic environment attestation — machine-local, safe to delete\n'
  printf 'version=2\nkind=preflight-attestation\n'
  printf 'session_id=%s\n' "$OTHER_SID"
  printf 'written_at=1788000000\nrepo=%s\n' "$OTHER"
  printf 'cores=18\nmem_gb=128\ndisk_free_gb=1663\nload_1m=2.28\nos=darwin\n'
  printf 'budget=writers=99 suites=99 worktrees=99 test_jobs=99 source=probe\n'
} > "${OTHER}/.bionic/tmp/preflight-${OTHER_SID}.state"
jq -nc --arg sid "$OTHER_SID" --arg cwd "$OTHER" --argjson pid "$LIVE_PID" \
  '{pid:$pid, sessionId:$sid, cwd:$cwd, startedAt:1788000000000, status:"busy"}' \
  > "${CHOME}/sessions/1003.json"

OUT6B="$(run_doctor)"
RES6B="$(doctor_section "$OUT6B" "RESOURCES")"

# A record of THIS project is not dropped the instant its writer exits. A session whose owner is gone is one line in
# PATROL naming its leftover files, with the verb that clears them, so a file is reported once, not once per
# section, and its budget is not rendered as a current one. Both halves are asserted: the first catches a page that
# prints everything twice, the second one that dropped the file silently.
expect_match "18b: an attestation whose writer has exited is still this project's record" \
  "*predecessor ${GONE_ATT_SID%%-*}*" "$OUT6B"
expect_no_match "18b2: …and its stale budget no longer renders as a live one" \
  "*${GONE_ATT_SID%%-*}*writers=22*" "$RES6B"
expect_no_match "18c: another project's attestation never reaches this page" \
  "*${OTHER_SID%%-*}*" "$RES6B"
expect_no_match "18d: nor its budget numbers" "*writers=99*" "$RES6B"
expect_no_match "18e: and the page does not claim the project has no attestation" \
  "*none has taken an attestation*" "$RES6B"

# The positive the fallback line is true for: a project holding no attestation file, with the same live sessions
# on the machine.
BARE="${TMP}/bare-proj"
mkdir -p "${BARE}/.bionic/tmp"
OUT6C="$( cd "$BARE" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
  BIONIC_CLAUDE_HOME="$CHOME" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
  BIONIC_DOCTOR_PROBE_SECONDS=15 bash "$DOCTOR_SH" < /dev/null 2>&1 )"
RES6C="$(doctor_section "$OUT6C" "RESOURCES")"

# A project holding attestations whose sessions are all gone: the fallback must not say none was taken over a
# directory holding two.
DEADONLY="${TMP}/deadonly-proj"
mkdir -p "${DEADONLY}/.bionic/tmp"
for _dsid in "aaaa1111-9999-4444-5555-666677778888" "bbbb2222-9999-4444-5555-666677778888"; do
  {
    printf '# bionic environment attestation — machine-local, safe to delete\n'
    printf 'version=2\nkind=preflight-attestation\n'
    printf 'session_id=%s\n' "$_dsid"
    printf 'written_at=1788000000\nrepo=%s\n' "$DEADONLY"
    printf 'cores=18\nmem_gb=128\ndisk_free_gb=1663\nload_1m=2.28\nos=darwin\n'
    printf 'budget=writers=77 suites=77 worktrees=77 test_jobs=77 source=probe\n'
  } > "${DEADONLY}/.bionic/tmp/preflight-${_dsid}.state"
done
OUT6D="$( cd "$DEADONLY" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
  BIONIC_CLAUDE_HOME="$CHOME" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
  BIONIC_DOCTOR_PROBE_SECONDS=15 bash "$DOCTOR_SH" < /dev/null 2>&1 )"
RES6D="$(doctor_section "$OUT6D" "RESOURCES")"
expect_no_match "18i: …and still does not render their budgets as live capacity" \
  "*writers=77*" "$RES6D"
# The page names the verb only when the auto-sweep of hooks/session-start.sh itself failed, a fact this fixture
# never plants (doctor-patrol.test.sh §16 and doctor-reads.test.sh §19 hold the marker-present case).
expect_absent "18j: …and the page names no verb without a failure marker to justify one" \
  "session-poker.sh sweep" "$OUT6D"

section "Section 8: the claude CLI absent, and present, on one fixture (AC-7)"

# `claude` is the one program on the fixture's PATH whose presence changes this page: with the CLI gone the four
# `mcp-server` rows turn from a plain absence into an UNKNOWN with a cause. Both halves are asserted: the absent
# render, and the present one that proves the absent assertion is not matching everything.
OUT_NOCLI="$(run_doctor_no_claude)"
OUT_WITHCLI="$(run_doctor)"

expect_match "21.1: with the CLI off PATH, an MCP row names that as the cause"   "*chrome-devtools*the claude CLI is not on PATH*" "$OUT_NOCLI"
expect_no_match "21.2: …and with the CLI present that cause is nowhere on the page"   "*the claude CLI is not on PATH*" "$OUT_WITHCLI"
expect_match "21.3: …which answers the same row from the CLI instead (the pair is not vacuous)"   "*chrome-devtools*not installed*" "$OUT_WITHCLI"
too_wide() {
  printf '%s\n' "$1" | awk '
    { s = $0
      gsub(/✓|✗|–|—|≥|…|·|→|•/, ".", s)
      if (length(s) > 100) print length(s) ": " $0 }'
}
_over="$(too_wide "$OUT_NOCLI")"
if [ -z "$_over" ]; then ok "21.4: the CLI-absent page still fits 100 columns"
else no "21.4: a line of the CLI-absent page exceeds 100 columns" "$_over"; fi

finish
