#!/bin/bash
# tests/archive.test.sh — payload/scripts/lib/archive.sh: Step 9 archives a closed run.
# Each case sets HOME to its own sandbox directory, so none touches the real ~/bionic-archive.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/run-log.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB="$REPO_ROOT/payload/scripts/lib/archive.sh"
SKILL_MD="$REPO_ROOT/skills/canonical-sdlc/steps/9.md"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/archive-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

# contains <haystack> <needle> -> yes|no; a function because bash 3.2 ends a `case` in `$( )` at its first `)`.
contains() {
  case "$1" in
    *"$2"*) printf 'yes' ;;
    *)      printf 'no'  ;;
  esac
}

# fixture_plan <plan> <current> [delivered] [header line]: a plan and its run's log; 9 delivered is CLOSED, else OPEN.
fixture_plan() {
  local file="$1" current="$2" log held=""
  [ "$current" = 9 ] && [ "${3:-}" != yes ] && held="|delivered=no"
  mkdir -p "$(dirname "$file")"
  printf -- '---\ncanonical_sdlc_version: 15\n%s---\n' "${4:+$4$'\n'}" > "$file"
  log="$(run_log "$file")"; mkdir -p "${log%/*}"
  printf 'run/v1|ev=step|n=%s%s|at=2026-10-04T00:00:00Z\n' "$current" "$held" > "$log"
}

new_project() {
  local name="$1" p
  p="$SANDBOX/$name"
  mkdir -p "$p/.bionic/docs/plans" "$p/.bionic/docs/specs" "$p/.bionic/docs/adrs" \
    "$p/.bionic/docs/record"
  printf '%s\n' "$p"
}

call_archive() {
  local cwd="$1" run_dir="$2"
  ( cd "$cwd" && /bin/bash -c '. "$1" || exit 1; archive_run "$2"' _ "$LIB" "$run_dir" ) 2>&1
}

section "1 — AC-C.1: a standalone run (no open sibling) moves; a RENAME, not a copy"

P1="$(new_project p1)"
fixture_plan "$P1/.bionic/docs/plans/epic-01/wave-01.plan.md" 9 yes
mkdir -p "$P1/.bionic/docs/specs/epic-01" "$P1/.bionic/docs/adrs/epic-01"
printf 'a spec\n' > "$P1/.bionic/docs/specs/epic-01/w.spec.md"
printf 'an adr\n' > "$P1/.bionic/docs/adrs/epic-01/adr-001.md"
printf 'a record, never moved\n' > "$P1/.bionic/docs/record/s01.md"
export HOME="$SANDBOX/home-p1"; mkdir -p "$HOME"

OUT1="$(call_archive "$P1" "$P1/.bionic/docs/plans/epic-01")"
RC1=$?
DEST1="$HOME/bionic-archive/p1/.bionic/docs"

expect_eq "1a: archive_run on a standalone-run directory exits 0" "0" "$RC1"
expect_eq "1b: AC-C.1 — plans/epic-01 moved to <archive-root>/<project>/.bionic/<same relative path>" \
  "yes" "$([ -d "$DEST1/plans/epic-01" ] && [ -f "$DEST1/plans/epic-01/wave-01.plan.md" ] && echo yes || echo no)"
expect_eq "1c: …and specs/epic-01 moved alongside it (the trio, not just the plan dir)" \
  "yes" "$([ -f "$DEST1/specs/epic-01/w.spec.md" ] && echo yes || echo no)"
expect_eq "1d: …and adrs/epic-01 too" \
  "yes" "$([ -f "$DEST1/adrs/epic-01/adr-001.md" ] && echo yes || echo no)"
expect_eq "1e: …while record/ — never owned by a run — was never moved" \
  "yes" "$([ -f "$P1/.bionic/docs/record/s01.md" ] && echo yes || echo no)"
expect_eq "1f: …and no record/ tree was created under the archive" \
  "no" "$([ -e "$DEST1/record" ] && echo yes || echo no)"

expect_eq "1g: the source plans/epic-01 is GONE, not merely duplicated (rename semantics)" \
  "no" "$([ -e "$P1/.bionic/docs/plans/epic-01" ] && echo yes || echo no)"
expect_eq "1h: …and the source specs/epic-01 is gone too" \
  "no" "$([ -e "$P1/.bionic/docs/specs/epic-01" ] && echo yes || echo no)"

expect_eq "1i: an origin file was written naming this project's absolute root" \
  "$P1" "$(cat "$HOME/bionic-archive/p1/origin" 2>/dev/null)"

expect_eq "1j: the printed line names the moved path (what Step 9's archived: line quotes)" \
  "yes" "$(contains "$OUT1" "$DEST1/plans/epic-01")"

expect_eq "1k: fails-when discriminates — a copy-not-move would leave 1g false; it is true" \
  "no" "$([ -d "$P1/.bionic/docs/plans/epic-01" ] && echo yes || echo no)"

# fails-when: the archived plan reads open at step 0 (no origin arm in reader_record), or reads its log lost with the origin standing.
ARCHED="$DEST1/plans/epic-01/wave-01.plan.md"
step_of() { bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$1" step 2>&1 | paste -sd' ' -; }
expect_eq "1l: the archived plan reads its own log through the origin file: step 9, delivered" "n=9 state=delivered" "$(step_of "$ARCHED")"
mv "$HOME/bionic-archive/p1/origin" "$SANDBOX/p1.origin"
expect_eq "1m: with the origin removed the archived plan reads unlogged, never open" "state=unlogged" "$(step_of "$ARCHED")"
mv "$SANDBOX/p1.origin" "$HOME/bionic-archive/p1/origin"

section "2 — AC-C.2: a wave inside an OPEN epic moves nothing"

P2="$(new_project p2)"
mkdir -p "$P2/.bionic/docs/plans/epic-02" "$P2/.bionic/docs/specs/epic-02" "$P2/.bionic/docs/adrs/epic-02"
fixture_plan "$P2/.bionic/docs/plans/epic-02/wave-01.plan.md" 9 yes
fixture_plan "$P2/.bionic/docs/plans/epic-02/wave-02.plan.md" 4
printf 'a spec\n' > "$P2/.bionic/docs/specs/epic-02/w.spec.md"
printf 'an adr\n' > "$P2/.bionic/docs/adrs/epic-02/adr-001.md"
export HOME="$SANDBOX/home-p2"; mkdir -p "$HOME"

OUT2="$(call_archive "$P2" "$P2/.bionic/docs/plans/epic-02")"
RC2=$?

expect_eq "2a: archive_run against an open-sibling epic exits 0 (a no-op, not a refusal)" "0" "$RC2"
expect_eq "2b: AC-C.2 — nothing moved: plans/epic-02 is still exactly where it was" \
  "yes" "$([ -f "$P2/.bionic/docs/plans/epic-02/wave-01.plan.md" ] && [ -f "$P2/.bionic/docs/plans/epic-02/wave-02.plan.md" ] && echo yes || echo no)"
expect_eq "2c: …and specs/epic-02 stayed too" \
  "yes" "$([ -f "$P2/.bionic/docs/specs/epic-02/w.spec.md" ] && echo yes || echo no)"
expect_eq "2d: …and no archive directory was created for p2 at all" \
  "no" "$([ -e "$HOME/bionic-archive/p2" ] && echo yes || echo no)"
expect_eq "2e: the printed line names the open sibling (why nothing moved)" \
  "yes" "$(contains "$OUT2" "wave-02.plan.md")"

rm -f "$P2/.bionic/docs/plans/epic-02/wave-02.plan.md"
call_archive "$P2" "$P2/.bionic/docs/plans/epic-02/wave-01.plan.md" >/dev/null 2>&1
expect_eq "2f: the paired positive — remove the open sibling, and the plan given moves its folder" \
  "no" "$([ -e "$P2/.bionic/docs/plans/epic-02" ] && echo yes || echo no)"

section "2w — an epic plan naming a wave with no delivered run holds the epic, with or without a plan file"

epic_w() {
  local d="$(new_project "$1")/.bionic/docs"
  fixture_plan "$d/plans/epic-w/wave-01.plan.md" 9 yes
  fixture_plan "$d/plans/epic-w/epic.plan.md" 9 yes
  mv "$d/record/epic" "$d/record/epic-w"
  printf '## Waves — planned\n\n| wave | slug | status |\n|---|---|---|\n| 02 | `wave-02` | %s |\n' "$2" >> "$d/plans/epic-w/epic.plan.md"
  mkdir -p "$d/specs/epic-w" "$d/adrs/epic-w"
  export HOME="$SANDBOX/home-$1"; mkdir -p "$HOME"
}

epic_w p2w CHARTERED
OUT2W="$(call_archive "$SANDBOX/p2w" "$SANDBOX/p2w/.bionic/docs/plans/epic-w")"
RC2W=$?
expect_eq "2w.1: a wave named with no delivered run exits 0" "0" "$RC2W"
expect_eq "2w.2: …and prints the one skip line naming wave 02"   "bionic: archive skipped — epic-w names wave 02, not yet delivered (epic.plan.md)" "$OUT2W"
expect_eq "2w.3: …and plans, specs and adrs stayed" "yes" \
  "$([ -f "$SANDBOX/p2w/.bionic/docs/plans/epic-w/wave-01.plan.md" ] && [ -d "$SANDBOX/p2w/.bionic/docs/specs/epic-w" ] && [ -d "$SANDBOX/p2w/.bionic/docs/adrs/epic-w" ] && echo yes || echo no)"

epic_w p2ws SHIPPED
call_archive "$SANDBOX/p2ws" "$SANDBOX/p2ws/.bionic/docs/plans/epic-w" >/dev/null
expect_eq "2w.4: the paired positive — wave 02 SHIPPED, and the folder moves" "yes" \
  "$([ -d "$HOME/bionic-archive/p2ws/.bionic/docs/plans/epic-w" ] && [ ! -e "$SANDBOX/p2ws/.bionic/docs/plans/epic-w" ] && echo yes || echo no)"

section "3 — AC-C.3: a file whose place in the archive holds other bytes refuses, and nothing moves"

P3="$(new_project p3)"
mkdir -p "$P3/.bionic/docs/plans/epic-03" "$P3/.bionic/docs/specs/epic-03" "$P3/.bionic/docs/adrs/epic-03"
fixture_plan "$P3/.bionic/docs/plans/epic-03/wave-01.plan.md" 9 yes
printf 'a spec\n' > "$P3/.bionic/docs/specs/epic-03/w.spec.md"
export HOME="$SANDBOX/home-p3"; mkdir -p "$HOME"
A3="$HOME/bionic-archive/p3/.bionic/docs"
mkdir -p "$A3/plans/epic-03"
printf 'already here\n' > "$A3/plans/epic-03/wave-01.plan.md"

OUT3="$(call_archive "$P3" "$P3/.bionic/docs/plans/epic-03")"
RC3=$?

expect_eq "3a: AC-C.3 — a place holding other bytes exits non-zero (refused)" "1" "$RC3"
expect_eq "3b: …source plans/epic-03 untouched (fails-when: the plan overwrote the occupant)" \
  "yes" "$([ -f "$P3/.bionic/docs/plans/epic-03/wave-01.plan.md" ] && echo yes || echo no)"
expect_eq "3c: …the occupant keeps its own bytes" "already here" "$(cat "$A3/plans/epic-03/wave-01.plan.md")"
expect_eq "3d: …and specs/epic-03, walked before plans and free in the archive, ALSO stayed — all-or-nothing" \
  "yes|no" "$([ -f "$P3/.bionic/docs/specs/epic-03/w.spec.md" ] && echo yes || echo no)|$([ -e "$A3/specs/epic-03" ] && echo yes || echo no)"
expect_eq "3e: the one printed line names the occupied file" \
  "1|yes" "$(printf '%s\n' "$OUT3" | wc -l | tr -d ' ')|$(contains "$OUT3" "plans/epic-03/wave-01.plan.md")"

section "EACH-WAVE — AC-31.1: an epic whose archive folder holds earlier waves takes the later wave's files"
# fails-when: the archive refuses because the epic's folder exists, moves over an earlier wave's file, leaves the
# source's emptied folders behind, or keeps in the project a file the archive already holds byte for byte.
PE="$(new_project pew)"; DE="$PE/.bionic/docs"
export HOME="$SANDBOX/home-pew"; mkdir -p "$HOME"
AE="$HOME/bionic-archive/pew/.bionic/docs"
mkdir -p "$AE/plans/epic-x" "$AE/specs/epic-x/sub" "$DE/specs/epic-x/sub" "$DE/adrs/epic-x"
printf 'wave one, archived before\n' > "$AE/plans/epic-x/wave-1.plan.md"
printf 'wave one spec\n' > "$AE/specs/epic-x/wave-1.spec.md"
printf 'the same bytes\n' | tee "$AE/specs/epic-x/sub/shared.md" > "$DE/specs/epic-x/sub/shared.md"
printf '%s\n' "$PE" > "$HOME/bionic-archive/pew/origin"
fixture_plan "$DE/plans/epic-x/wave-2.plan.md" 9 yes
printf 'wave two spec\n' > "$DE/specs/epic-x/sub/wave-2.spec.md"
printf 'an adr\n' > "$DE/adrs/epic-x/adr-2.md"
OUTE="$(call_archive "$PE" "$DE/plans/epic-x")"; RCE=$?
expect_eq "E1: the later wave moves into the folder the earlier waves hold: rc 0, wave-2's plan, spec and adr in the archive" "0|yes|yes|yes" \
  "$RCE|$([ -f "$AE/plans/epic-x/wave-2.plan.md" ] && echo yes)|$([ -f "$AE/specs/epic-x/sub/wave-2.spec.md" ] && echo yes)|$([ -f "$AE/adrs/epic-x/adr-2.md" ] && echo yes)"
expect_eq "E2: …the earlier wave's files keep their bytes, the equal file stays once" "wave one, archived before|wave one spec|the same bytes" \
  "$(cat "$AE/plans/epic-x/wave-1.plan.md")|$(cat "$AE/specs/epic-x/wave-1.spec.md")|$(cat "$AE/specs/epic-x/sub/shared.md")"
expect_eq "E3: …and the project holds none of the three folders, the equal file with them" "no|no|no" \
  "$([ -e "$DE/plans/epic-x" ] && echo yes || echo no)|$([ -e "$DE/specs/epic-x" ] && echo yes || echo no)|$([ -e "$DE/adrs/epic-x" ] && echo yes || echo no)"
expect_eq "E4: …one line a folder, each naming its move" "3|yes" \
  "$(printf '%s\n' "$OUTE" | /usr/bin/grep -c '^bionic: archived ')|$(contains "$OUTE" "$AE/plans/epic-x")"
section "3f — an unwritable archive root: the refusal is the ONLY line"
# A read-only parent (chmod 500) makes `mkdir -p` fail without root; root ignores the mode, so the case skips.
P3F="$(new_project p3f)"
mkdir -p "$P3F/.bionic/docs/plans/epic-3f"
fixture_plan "$P3F/.bionic/docs/plans/epic-3f/wave-01.plan.md" 9 yes
RO_BASE="$SANDBOX/ro-archive"
mkdir -p "$RO_BASE"
printf 'archive-root: %s\n' "$RO_BASE" > "$P3F/.bionic/config.yaml"
chmod 500 "$RO_BASE"

if [ -w "$RO_BASE" ]; then
  ok "3f: SKIPPED — the read-only parent stayed writable, so this is a root shell"
else
  OUT3F="$(call_archive "$P3F" "$P3F/.bionic/docs/plans/epic-3f")"
  RC3F=$?
  expect_eq "3f.1 an unwritable archive root refuses" "1" "$RC3F"
  expect_eq "3f.2 …and the refusal is the only line of output" "1" \
    "$(printf '%s\n' "$OUT3F" | wc -l | tr -d ' ')"
  expect_eq "3f.3 …no raw mkdir diagnostic in front of it" "no" \
    "$(contains "$OUT3F" "mkdir:")"
  expect_eq "3f.5 …the source plan is untouched" "yes" \
    "$([ -f "$P3F/.bionic/docs/plans/epic-3f/wave-01.plan.md" ] && echo yes || echo no)"
fi
chmod 700 "$RO_BASE" 2>/dev/null || true

section "binding — AC-4.2: the destination approval fixed at Step 0 binds the move"
# The plan's `archive-root:` is the root Step 0 approved; `.bionic/config.yaml` holds the machine's today.
fixture_binding_plan() { fixture_plan "$1" 9 yes "archive-root: $2"; }

PB1="$(new_project pbind1)"
export HOME="$SANDBOX/home-pbind1"; mkdir -p "$HOME"
BIND_APPROVED="$SANDBOX/bind-approved"
BIND_LIVE="$SANDBOX/bind-live"
printf 'archive-root: %s\n' "$BIND_LIVE" > "$PB1/.bionic/config.yaml"
mkdir -p "$PB1/.bionic/docs/plans/epic-bind" "$PB1/.bionic/docs/specs/epic-bind"
fixture_binding_plan "$PB1/.bionic/docs/plans/epic-bind/wave-01.plan.md" "$BIND_APPROVED"
printf 'spec\n' > "$PB1/.bionic/docs/specs/epic-bind/wave-01.spec.md"

OUTB1="$(call_archive "$PB1" "$PB1/.bionic/docs/plans/epic-bind")"
RCB1=$?

expect_eq "b1: AC-4.2 — a drifted archive root refuses" "1" "$RCB1"
expect_eq "b2: …in exactly one line" "1" "$(printf '%s\n' "$OUTB1" | wc -l | tr -d ' ')"
expect_eq "b3: …naming the value the plan's approval fixed" "yes" \
  "$(contains "$OUTB1" "$BIND_APPROVED")"
expect_eq "b4: …and the value the live config carries" "yes" "$(contains "$OUTB1" "$BIND_LIVE")"
expect_eq "b5: …nothing moved: plans/epic-bind is still in the project" "yes" \
  "$([ -f "$PB1/.bionic/docs/plans/epic-bind/wave-01.plan.md" ] && echo yes || echo no)"
expect_eq "b6: …and neither did its spec sibling" "yes" \
  "$([ -f "$PB1/.bionic/docs/specs/epic-bind/wave-01.spec.md" ] && echo yes || echo no)"
expect_eq "b7: …nothing was created under either root" "no" \
  "$([ -e "$BIND_LIVE/pbind1" ] || [ -e "$BIND_APPROVED/pbind1" ] && echo yes || echo no)"

PB2="$(new_project pbind2)"
export HOME="$SANDBOX/home-pbind2"; mkdir -p "$HOME"
BIND_OK="$SANDBOX/bind-ok"
printf 'archive-root: %s\n' "$BIND_OK" > "$PB2/.bionic/config.yaml"
mkdir -p "$PB2/.bionic/docs/plans/epic-bind" "$PB2/.bionic/docs/specs/epic-bind"
fixture_binding_plan "$PB2/.bionic/docs/plans/epic-bind/wave-01.plan.md" "$BIND_OK"
printf 'spec\n' > "$PB2/.bionic/docs/specs/epic-bind/wave-01.spec.md"

OUTB2="$(call_archive "$PB2" "$PB2/.bionic/docs/plans/epic-bind")"
RCB2=$?

expect_eq "b8: AC-4.2 — an agreeing archive root moves" "0" "$RCB2"
expect_eq "b9: …the source is gone from the project (a rename, not a copy)" "no" \
  "$([ -d "$PB2/.bionic/docs/plans/epic-bind" ] && echo yes || echo no)"
expect_eq "b10: …and it landed under the approved root" "yes" \
  "$([ -f "$BIND_OK/pbind2/.bionic/docs/plans/epic-bind/wave-01.plan.md" ] && echo yes || echo no)"
expect_eq "b11: …with the line naming the move" "yes" "$(contains "$OUTB2" "bionic: archived ")"

PB3="$(new_project pbind3)"
export HOME="$SANDBOX/home-pbind3"; mkdir -p "$HOME"
BIND_SILENT="$SANDBOX/bind-silent"
printf 'archive-root: %s\n' "$BIND_SILENT" > "$PB3/.bionic/config.yaml"
mkdir -p "$PB3/.bionic/docs/plans/epic-bind"
fixture_plan "$PB3/.bionic/docs/plans/epic-bind/wave-01.plan.md" 9 yes

OUTB3="$(call_archive "$PB3" "$PB3/.bionic/docs/plans/epic-bind")"
RCB3=$?

expect_eq "b12: a plan with no archive-root: key is not a drift" "0" "$RCB3"
expect_eq "b13: …and it moved to the live root" "yes" \
  "$([ -f "$BIND_SILENT/pbind3/.bionic/docs/plans/epic-bind/wave-01.plan.md" ] && echo yes || echo no)"
expect_eq "b14: …with no binding refusal in the output" "no" \
  "$(contains "$OUTB3" "archive-root")"

section "4 — AC-C.4: an origin-file mismatch (basename collision) refuses"

P4="$(new_project p4)"
mkdir -p "$P4/.bionic/docs/plans/epic-04"
fixture_plan "$P4/.bionic/docs/plans/epic-04/wave-01.plan.md" 9 yes
export HOME="$SANDBOX/home-p4"; mkdir -p "$HOME"
mkdir -p "$HOME/bionic-archive/p4"
printf '%s\n' "$SANDBOX/some-other-p4" > "$HOME/bionic-archive/p4/origin"

OUT4="$(call_archive "$P4" "$P4/.bionic/docs/plans/epic-04")"
RC4=$?

expect_eq "4a: AC-C.4 — an origin mismatch exits non-zero (refused)" "1" "$RC4"
expect_eq "4b: …source untouched (fails-when: the move proceeds)" \
  "yes" "$([ -f "$P4/.bionic/docs/plans/epic-04/wave-01.plan.md" ] && echo yes || echo no)"
expect_eq "4c: …no plans/ tree created under the archive" \
  "no" "$([ -e "$HOME/bionic-archive/p4/.bionic" ] && echo yes || echo no)"
expect_eq "4d: the printed line names THIS project's own root" "yes" "$(contains "$OUT4" "$P4")"
expect_eq "4e: …and the recorded, colliding one" "yes" "$(contains "$OUT4" "some-other-p4")"

section "flat — a flat plan is archived by its own name; its record stays, read through the origin"

PF="$(new_project pflat)"; DF="$PF/.bionic/docs"
fixture_plan "$DF/plans/s-flat.plan.md" 9 yes; SF_LOG="$(run_log "$DF/plans/s-flat.plan.md")"
fixture_plan "$DF/plans/s-open.plan.md" 4
mkdir -p "$DF/adrs/s-flat" && printf 'an adr\n' > "$DF/adrs/s-flat/adr-1.md"
export HOME="$SANDBOX/home-pflat"; mkdir -p "$HOME"
OUTF="$(call_archive "$PF" "$DF/plans/s-open.plan.md")"; RCO=$?
expect_eq "f1: an open flat plan is skipped: rc 0, in place, the line naming it" "0|yes|yes" \
  "$RCO|$([ -f "$DF/plans/s-open.plan.md" ] && echo yes)|$(contains "$OUTF" "open run")"
# The close's archive act, read out of close-out.sh, run with the plan and its folder as the close sets them.
( cd "$PF" && PLAN="$DF/plans/s-flat.plan.md" bash -c '. "$1/lib/archive.sh" || exit 9; PLANS_DIR="${PLAN%/*}"; say() { :; }
  _co_refuse() { exit 2; }; eval "$(awk "index(\$0, \"act_archive() {\") == 1 { p = 1 } p { print } p && /^}/ { exit }" "$1/close-out.sh")"
  act_archive' _ "$REPO_ROOT/payload/scripts" ) >/dev/null 2>&1; RCF=$?
AF="$HOME/bionic-archive/pflat/.bionic/docs"
expect_eq "f2: the close's act on a closed one moves it by its name with its adrs, the sibling and its record left: rc 0" "0|no|yes|yes|yes|yes" \
  "$RCF|$([ -e "$DF/plans/s-flat.plan.md" ] && echo yes || echo no)|$([ -f "$AF/plans/s-flat.plan.md" ] && echo yes)|$([ -f "$AF/adrs/s-flat/adr-1.md" ] && echo yes)|$([ -f "$DF/plans/s-open.plan.md" ] && echo yes)|$([ -f "$SF_LOG" ] && echo yes)"
expect_eq "f3: …and the archived flat plan reads its log through the origin" "n=9 state=delivered" "$(step_of "$AF/plans/s-flat.plan.md")"

finish
