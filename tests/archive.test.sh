#!/bin/bash
# payload/scripts/lib/archive.sh: Step 9 archives a closed run's own files.
# Each case sets HOME to its own sandbox directory, so none touches the real ~/bionic-archive.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/identity.sh"; git_reads_no_machine

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB="$REPO_ROOT/payload/scripts/lib/archive.sh"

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

there() { [ -e "$1" ] && echo yes || echo no; }

# fixture_plan <plan> <current> [delivered] [header lines]: a plan and its run's log; 9 delivered is CLOSED, else OPEN.
fixture_plan() {
  local file="$1" current="$2" log held=""
  [ "$current" = 9 ] && [ "${3:-}" != yes ] && held="|delivered=no"
  mkdir -p "$(dirname "$file")"
  printf -- '---\ncanonical_sdlc_version: 15\n%s---\n' "${4:+$4$'\n'}" > "$file"
  log="$(run_log "$file")"; mkdir -p "${log%/*}"
  printf 'run/v1|ev=step|n=%s%s|at=2026-10-04T00:00:00Z\n' "$current" "$held" > "$log"
}

put() { mkdir -p "${1%/*}"; printf '%s\n' "$2" > "$1"; }

new_project() {
  local name="$1" p
  p="$SANDBOX/$name"
  mkdir -p "$p/.bionic/docs/plans" "$p/.bionic/docs/specs" "$p/.bionic/docs/adrs" \
    "$p/.bionic/docs/record"
  printf '%s\n' "$p"
}

call_archive() {
  local cwd="$1" plan="$2"
  ( cd "$cwd" && /bin/bash -c '. "$1" || exit 1; archive_run "$2"' _ "$LIB" "$plan" ) 2>&1
}

call_list() {
  local cwd="$1" plan="$2"
  ( cd "$cwd" && /bin/bash -c '. "$1" || exit 1; archive_list "$2"' _ "$LIB" "$plan" ) 2>&1
}

sums() {
  local f
  find "$@" -type f 2>/dev/null | LC_ALL=C sort | while IFS= read -r f; do printf '%s %s\n' "$f" "$(cksum < "$f")"; done
}

co_fn() { awk -v n="$2() {" 'index($0, n) == 1 { p = 1 } p { print } p && /^}/ { exit }' "$1"; }
export -f co_fn

section "1 — a closed run's plan, requirements, design and decision records move; a rename; the record stays"

P1="$(new_project p1)"; D1="$P1/.bionic/docs"
fixture_plan "$D1/plans/epic-01/wave-01.plan.md" 9 yes "spec: specs/epic-01/wave-01.spec.md
requirements: specs/epic-01/wave-01.requirements.md
adrs: adrs/epic-01/adr-001.md"
put "$D1/specs/epic-01/wave-01.spec.md" 'a spec'
put "$D1/specs/epic-01/wave-01.requirements.md" 'requirements'
put "$D1/adrs/epic-01/adr-001.md" 'an adr'
put "$D1/record/s01.md" 'a record, never moved'
export HOME="$SANDBOX/home-p1"; mkdir -p "$HOME"

OUT1="$(call_archive "$P1" "$D1/plans/epic-01/wave-01.plan.md")"
RC1=$?
DEST1="$HOME/bionic-archive/p1/.bionic/docs"

expect_eq "1a: archive_run on a closed run's plan exits 0" "0" "$RC1"
expect_eq "1b: the plan moved to <archive-root>/<project>/.bionic/<same relative path>" \
  "yes" "$(there "$DEST1/plans/epic-01/wave-01.plan.md")"
expect_eq "1c: …and the design and requirements its header names" \
  "yes|yes" "$(there "$DEST1/specs/epic-01/wave-01.spec.md")|$(there "$DEST1/specs/epic-01/wave-01.requirements.md")"
expect_eq "1d: …and the decision record its header names" "yes" "$(there "$DEST1/adrs/epic-01/adr-001.md")"
expect_eq "1e: …while record/ was never moved" "yes" "$(there "$D1/record/s01.md")"
expect_eq "1f: …and no record/ tree was created under the archive" "no" "$(there "$DEST1/record")"
expect_eq "1g: the emptied source folders are gone, not merely duplicated (rename semantics)" \
  "no|no|no" "$(there "$D1/plans/epic-01")|$(there "$D1/specs/epic-01")|$(there "$D1/adrs/epic-01")"
expect_eq "1i: an origin file was written naming this project's absolute root" \
  "$P1" "$(cat "$HOME/bionic-archive/p1/origin" 2>/dev/null)"
expect_eq "1j: one printed line a file, each naming its move" "4|yes" \
  "$(printf '%s\n' "$OUT1" | /usr/bin/grep -c '^bionic: archived ')|$(contains "$OUT1" "$DEST1/plans/epic-01/wave-01.plan.md")"

ARCHED="$DEST1/plans/epic-01/wave-01.plan.md"
step_of() { bash "$BIONIC_SCRIPTS_DIR/payload/scripts/reader.sh" "$1" step 2>&1 | paste -sd' ' -; }
expect_eq "1l: the archived plan reads its own log through the origin file: step 9, delivered" "n=9 state=delivered" "$(step_of "$ARCHED")"
mv "$HOME/bionic-archive/p1/origin" "$SANDBOX/p1.origin"
expect_eq "1m: with the origin removed the archived plan reads unlogged, never open" "state=unlogged" "$(step_of "$ARCHED")"
mv "$SANDBOX/p1.origin" "$HOME/bionic-archive/p1/origin"

section "OWN — closing one run of a shared folder moves its files and no other's"

PO="$(new_project pown)"; DO="$PO/.bionic/docs"
fixture_plan "$DO/plans/epic-o/wave-01-a.plan.md" 9 yes "adrs: adrs/epic-o/adr-001-a.md"
fixture_plan "$DO/plans/epic-o/wave-02-b.plan.md" 9 yes "adrs: adrs/epic-o/adr-002-b.md, adrs/epic-o/adr-004-b.md"
fixture_plan "$DO/plans/epic-o/task-03-c.plan.md" 4
fixture_plan "$DO/plans/epic-o/wave-02-bb.plan.md" 9 yes
put "$DO/specs/epic-o/wave-02-b.spec.md" '---
adrs: adrs/epic-o/adr-005-b.md · adrs/epic-o/adr-006-b.md
---
b spec'
put "$DO/specs/epic-o/wave-02-b.requirements.md" 'b requirements'
for a in 002-b 004-b 005-b 006-b; do put "$DO/adrs/epic-o/adr-$a.md" "adr $a"; done
put "$DO/specs/epic-o/wave-01-a.spec.md" 'a spec'
put "$DO/specs/epic-o/task-03-c.spec.md" 'c spec'
put "$DO/specs/epic-o/wave-02-bb.spec.md" 'bb spec, a longer name'
put "$DO/specs/epic-o/epic.spec.md" 'the epic as a whole'
put "$DO/specs/epic-o/notes.md" 'no run'
put "$DO/adrs/epic-o/adr-001-a.md" 'adr of a'
put "$DO/adrs/epic-o/adr-003.md" 'named by no run'
export HOME="$SANDBOX/home-pown"; mkdir -p "$HOME"
AO="$HOME/bionic-archive/pown/.bionic/docs"
OWN_B="plans/epic-o/wave-02-b.plan.md specs/epic-o/wave-02-b.spec.md specs/epic-o/wave-02-b.requirements.md adrs/epic-o/adr-002-b.md adrs/epic-o/adr-004-b.md adrs/epic-o/adr-005-b.md adrs/epic-o/adr-006-b.md"
OTHERS0="$(sums "$DO/plans" "$DO/specs" "$DO/adrs" | /usr/bin/grep -v -e 'wave-02-b\.' -e 'adr-00[2456]-b')"
expect_eq "O0: precondition: the other runs' and the group's files stand, ten of them" "10" "$(printf '%s\n' "$OTHERS0" | wc -l | tr -d ' ')"

OUTO="$(call_archive "$PO" "$DO/plans/epic-o/wave-02-b.plan.md")"; RCO=$?
OWN_IN=""; OWN_OUT=""
for f in $OWN_B; do OWN_IN="$OWN_IN$(there "$AO/$f")"; OWN_OUT="$OWN_OUT$(there "$DO/$f")"; done
expect_eq "O1: the closing run's seven files are in the archive and gone from the project: rc 0" \
  "0|yesyesyesyesyesyesyes|nonononononono|7" "$RCO|$OWN_IN|$OWN_OUT|$(find "$AO" -type f | wc -l | tr -d ' ')"
expect_eq "O2: every file of another run in the folder is in place with its content unchanged" \
  "$OTHERS0" "$(sums "$DO/plans" "$DO/specs" "$DO/adrs")"
expect_eq "O3: the epic's own spec, a file of no run and a record named by none stay, and a longer name that begins with the run's" \
  "yes|yes|yes|yes" "$(there "$DO/specs/epic-o/epic.spec.md")|$(there "$DO/specs/epic-o/notes.md")|$(there "$DO/adrs/epic-o/adr-003.md")|$(there "$DO/specs/epic-o/wave-02-bb.spec.md")"

section "2 — while the epic that holds the run is open, none of its files moves"

P2="$(new_project p2)"; D2="$P2/.bionic/docs"
fixture_plan "$D2/plans/epic-02/wave-01.plan.md" 9 yes "spec: specs/epic-02/wave-01.spec.md"
fixture_plan "$D2/plans/epic-02/epic.plan.md" 3
put "$D2/specs/epic-02/wave-01.spec.md" 'a spec'
export HOME="$SANDBOX/home-p2"; mkdir -p "$HOME"

OUT2="$(call_archive "$P2" "$D2/plans/epic-02/wave-01.plan.md")"
RC2=$?
expect_eq "2a: a wave of an open epic exits 0 (a no-op, not a refusal)" "0" "$RC2"
expect_eq "2b: …nothing moved: the plan and its spec stand, no archive made" "yes|yes|no" \
  "$(there "$D2/plans/epic-02/wave-01.plan.md")|$(there "$D2/specs/epic-02/wave-01.spec.md")|$(there "$HOME/bionic-archive/p2")"
expect_eq "2e: …and each kept file is named with the open epic as its reason" "2" \
  "$(printf '%s\n' "$OUT2" | /usr/bin/grep -cE '^bionic: archive kept .*/(wave-01\.plan|wave-01\.spec)\.md — the epic epic-02 is open \(epic\.plan\.md\)$')"

fixture_plan "$D2/plans/epic-02/epic.plan.md" 9 yes
fixture_plan "$D2/plans/epic-02/wave-02.plan.md" 4
call_archive "$P2" "$D2/plans/epic-02/wave-01.plan.md" >/dev/null 2>&1
expect_eq "2f: the paired positive — the epic closed, a sibling still open: the run's plan and spec move, the epic's and the sibling's plans stay" \
  "yes|yes|yes|yes" "$(there "$HOME/bionic-archive/p2/.bionic/docs/plans/epic-02/wave-01.plan.md")|$(there "$HOME/bionic-archive/p2/.bionic/docs/specs/epic-02/wave-01.spec.md")|$(there "$D2/plans/epic-02/epic.plan.md")|$(there "$D2/plans/epic-02/wave-02.plan.md")"

section "2w — an epic plan naming a wave with no delivered run holds the epic, with or without a plan file"

epic_w() {
  local d="$(new_project "$1")/.bionic/docs"
  fixture_plan "$d/plans/epic-w/wave-01.plan.md" "${3:-9}" yes
  fixture_plan "$d/plans/epic-w/epic.plan.md" 9 yes
  mv "$d/record/epic" "$d/record/epic-w"
  printf '## Waves — planned\n\n| wave | slug | status |\n|---|---|---|\n| %s | `%s` | %s |\n' "${4:-02}" "${5:-wave-02}" "$2" >> "$d/plans/epic-w/epic.plan.md"
  export HOME="$SANDBOX/home-$1"; mkdir -p "$HOME"
}

epic_w p2w CHARTERED
OUT2W="$(call_archive "$SANDBOX/p2w" "$SANDBOX/p2w/.bionic/docs/plans/epic-w/wave-01.plan.md")"
RC2W=$?
expect_eq "2w.1: a wave named with no delivered run exits 0" "0" "$RC2W"
expect_eq "2w.2: …and names the kept plan with wave 02 as the reason" \
  "bionic: archive kept $SANDBOX/p2w/.bionic/docs/plans/epic-w/wave-01.plan.md — the epic epic-w names wave 02, not yet delivered (epic.plan.md)" \
  "$(printf '%s\n' "$OUT2W" | /usr/bin/grep 'wave-01.plan.md')"
expect_eq "2w.3: …and the plan stayed" "yes" "$(there "$SANDBOX/p2w/.bionic/docs/plans/epic-w/wave-01.plan.md")"

epic_w p2ws SHIPPED
call_archive "$SANDBOX/p2ws" "$SANDBOX/p2ws/.bionic/docs/plans/epic-w/wave-01.plan.md" >/dev/null
expect_eq "2w.4: the paired positive — wave 02 SHIPPED, the run's plan moves and the epic's own plan stays" "yes|no|yes" \
  "$(there "$HOME/bionic-archive/p2ws/.bionic/docs/plans/epic-w/wave-01.plan.md")|$(there "$SANDBOX/p2ws/.bionic/docs/plans/epic-w/wave-01.plan.md")|$(there "$SANDBOX/p2ws/.bionic/docs/plans/epic-w/epic.plan.md")"

epic_w p2wo 'IN PROGRESS' 8 01 wave-01.plan.md
OUT2WO="$(call_list "$SANDBOX/p2wo" "$SANDBOX/p2wo/.bionic/docs/plans/epic-w/wave-01.plan.md")"
expect_eq "2w.5: the list of a wave the table names in progress, at its preview, marks its plan move" "1|0" \
  "$(printf '%s\n' "$OUT2WO" | /usr/bin/grep -c "^move	$SANDBOX/p2wo/.bionic/docs/plans/epic-w/wave-01.plan.md	")|$(printf '%s\n' "$OUT2WO" | /usr/bin/grep -c 'names wave')"

section "3 — a file whose place in the archive holds other bytes refuses, and nothing moves"

P3="$(new_project p3)"; D3="$P3/.bionic/docs"
fixture_plan "$D3/plans/epic-03/wave-01.plan.md" 9 yes "spec: specs/epic-03/wave-01.spec.md"
put "$D3/specs/epic-03/wave-01.spec.md" 'a spec'
export HOME="$SANDBOX/home-p3"; mkdir -p "$HOME"
A3="$HOME/bionic-archive/p3/.bionic/docs"
put "$A3/plans/epic-03/wave-01.plan.md" 'already here'

OUT3="$(call_archive "$P3" "$D3/plans/epic-03/wave-01.plan.md")"
RC3=$?

expect_eq "3a: a place holding other bytes exits non-zero (refused)" "1" "$RC3"
expect_eq "3b: …the source plan untouched (fails-when: the plan overwrote the occupant)" "yes" "$(there "$D3/plans/epic-03/wave-01.plan.md")"
expect_eq "3c: …the occupant keeps its own bytes" "already here" "$(cat "$A3/plans/epic-03/wave-01.plan.md")"
expect_eq "3d: …and the spec, free in the archive, ALSO stayed — all-or-nothing" \
  "yes|no" "$(there "$D3/specs/epic-03/wave-01.spec.md")|$(there "$A3/specs/epic-03")"
expect_eq "3e: the one printed line names the occupied file" \
  "1|yes" "$(printf '%s\n' "$OUT3" | wc -l | tr -d ' ')|$(contains "$OUT3" "plans/epic-03/wave-01.plan.md")"

section "EACH-WAVE — AC-31.1: an epic whose archive folder holds earlier waves takes the later wave's files"
PE="$(new_project pew)"; DE="$PE/.bionic/docs"
export HOME="$SANDBOX/home-pew"; mkdir -p "$HOME"
AE="$HOME/bionic-archive/pew/.bionic/docs"
put "$AE/plans/epic-x/wave-1.plan.md" 'wave one, archived before'
put "$AE/specs/epic-x/wave-1.spec.md" 'wave one spec'
put "$AE/adrs/epic-x/adr-shared.md" 'the same bytes'
printf '%s\n' "$PE" > "$HOME/bionic-archive/pew/origin"
fixture_plan "$DE/plans/epic-x/wave-2.plan.md" 9 yes "spec: specs/epic-x/sub/wave-2.spec.md
adrs: adrs/epic-x/adr-2.md, adrs/epic-x/adr-shared.md"
put "$DE/specs/epic-x/sub/wave-2.spec.md" 'wave two spec'
put "$DE/adrs/epic-x/adr-2.md" 'an adr'
put "$DE/adrs/epic-x/adr-shared.md" 'the same bytes'
OUTE="$(call_archive "$PE" "$DE/plans/epic-x/wave-2.plan.md")"; RCE=$?
expect_eq "E1: the later wave moves into the folder the earlier waves hold: rc 0, wave-2's plan, spec and adr in the archive" "0|yes|yes|yes" \
  "$RCE|$(there "$AE/plans/epic-x/wave-2.plan.md")|$(there "$AE/specs/epic-x/sub/wave-2.spec.md")|$(there "$AE/adrs/epic-x/adr-2.md")"
expect_eq "E2: …the earlier wave's files keep their bytes, the equal file stays once" "wave one, archived before|wave one spec|the same bytes" \
  "$(cat "$AE/plans/epic-x/wave-1.plan.md")|$(cat "$AE/specs/epic-x/wave-1.spec.md")|$(cat "$AE/adrs/epic-x/adr-shared.md")"
expect_eq "E3: …and the project holds none of the three folders, the equal file with them" "no|no|no" \
  "$(there "$DE/plans/epic-x")|$(there "$DE/specs/epic-x")|$(there "$DE/adrs/epic-x")"
expect_eq "E4: …one line a file, the equal one said to be there already" "4|yes" \
  "$(printf '%s\n' "$OUTE" | /usr/bin/grep -c '^bionic: archived ')|$(printf '%s\n' "$OUTE" | /usr/bin/grep -q 'adr-shared\.md .*(already there)$' && echo yes || echo no)"

section "3f — an unwritable archive root: the refusal is the ONLY line"
# A read-only parent (chmod 500) makes `mkdir -p` fail without root; root ignores the mode, so the case skips.
P3F="$(new_project p3f)"
fixture_plan "$P3F/.bionic/docs/plans/epic-3f/wave-01.plan.md" 9 yes
RO_BASE="$SANDBOX/ro-archive"
mkdir -p "$RO_BASE"
printf 'archive-root: %s\n' "$RO_BASE" > "$P3F/.bionic/config.yaml"
chmod 500 "$RO_BASE"

if [ -w "$RO_BASE" ]; then
  ok "3f: SKIPPED — the read-only parent stayed writable, so this is a root shell"
else
  OUT3F="$(call_archive "$P3F" "$P3F/.bionic/docs/plans/epic-3f/wave-01.plan.md")"
  RC3F=$?
  expect_eq "3f.1 an unwritable archive root refuses" "1" "$RC3F"
  expect_eq "3f.2 …and the refusal is the only line of output" "1" \
    "$(printf '%s\n' "$OUT3F" | wc -l | tr -d ' ')"
  expect_eq "3f.3 …no raw mkdir diagnostic in front of it" "no" \
    "$(contains "$OUT3F" "mkdir:")"
  expect_eq "3f.5 …the source plan is untouched" "yes" "$(there "$P3F/.bionic/docs/plans/epic-3f/wave-01.plan.md")"
fi
chmod 700 "$RO_BASE" 2>/dev/null || true

section "binding — AC-4.2: the destination approval fixed at Step 0 binds the move"
# The plan's `archive-root:` is the root Step 0 approved; `.bionic/config.yaml` holds the machine's today.
fixture_binding_plan() { fixture_plan "$1" 9 yes "archive-root: $2
spec: specs/epic-bind/wave-01.spec.md"; }

PB1="$(new_project pbind1)"
export HOME="$SANDBOX/home-pbind1"; mkdir -p "$HOME"
BIND_APPROVED="$SANDBOX/bind-approved"
BIND_LIVE="$SANDBOX/bind-live"
printf 'archive-root: %s\n' "$BIND_LIVE" > "$PB1/.bionic/config.yaml"
fixture_binding_plan "$PB1/.bionic/docs/plans/epic-bind/wave-01.plan.md" "$BIND_APPROVED"
put "$PB1/.bionic/docs/specs/epic-bind/wave-01.spec.md" 'spec'

OUTB1="$(call_archive "$PB1" "$PB1/.bionic/docs/plans/epic-bind/wave-01.plan.md")"
RCB1=$?

expect_eq "b1: AC-4.2 — a drifted archive root refuses" "1" "$RCB1"
expect_eq "b2: …in exactly one line" "1" "$(printf '%s\n' "$OUTB1" | wc -l | tr -d ' ')"
expect_eq "b3: …naming the value the plan's approval fixed" "yes" \
  "$(contains "$OUTB1" "$BIND_APPROVED")"
expect_eq "b4: …and the value the live config carries" "yes" "$(contains "$OUTB1" "$BIND_LIVE")"
expect_eq "b5: …nothing moved: the plan is still in the project" "yes" "$(there "$PB1/.bionic/docs/plans/epic-bind/wave-01.plan.md")"
expect_eq "b6: …and neither did its spec" "yes" "$(there "$PB1/.bionic/docs/specs/epic-bind/wave-01.spec.md")"
expect_eq "b7: …nothing was created under either root" "no" \
  "$([ -e "$BIND_LIVE/pbind1" ] || [ -e "$BIND_APPROVED/pbind1" ] && echo yes || echo no)"

PB2="$(new_project pbind2)"
export HOME="$SANDBOX/home-pbind2"; mkdir -p "$HOME"
BIND_OK="$SANDBOX/bind-ok"
printf 'archive-root: %s\n' "$BIND_OK" > "$PB2/.bionic/config.yaml"
fixture_binding_plan "$PB2/.bionic/docs/plans/epic-bind/wave-01.plan.md" "$BIND_OK"
put "$PB2/.bionic/docs/specs/epic-bind/wave-01.spec.md" 'spec'

OUTB2="$(call_archive "$PB2" "$PB2/.bionic/docs/plans/epic-bind/wave-01.plan.md")"
RCB2=$?

expect_eq "b8: AC-4.2 — an agreeing archive root moves" "0" "$RCB2"
expect_eq "b9: …the source is gone from the project (a rename, not a copy)" "no" "$(there "$PB2/.bionic/docs/plans/epic-bind")"
expect_eq "b10: …and it landed under the approved root" "yes" "$(there "$BIND_OK/pbind2/.bionic/docs/plans/epic-bind/wave-01.plan.md")"
expect_eq "b11: …with the line naming the move" "yes" "$(contains "$OUTB2" "bionic: archived ")"

PB3="$(new_project pbind3)"
export HOME="$SANDBOX/home-pbind3"; mkdir -p "$HOME"
BIND_SILENT="$SANDBOX/bind-silent"
printf 'archive-root: %s\n' "$BIND_SILENT" > "$PB3/.bionic/config.yaml"
fixture_plan "$PB3/.bionic/docs/plans/epic-bind/wave-01.plan.md" 9 yes

OUTB3="$(call_archive "$PB3" "$PB3/.bionic/docs/plans/epic-bind/wave-01.plan.md")"
RCB3=$?

expect_eq "b12: a plan with no archive-root: key is not a drift" "0" "$RCB3"
expect_eq "b13: …and it moved to the live root" "yes" "$(there "$BIND_SILENT/pbind3/.bionic/docs/plans/epic-bind/wave-01.plan.md")"
expect_eq "b14: …with no binding refusal in the output" "no" \
  "$(contains "$OUTB3" "archive-root")"

section "4 — AC-C.4: an origin-file mismatch (basename collision) refuses"

P4="$(new_project p4)"
fixture_plan "$P4/.bionic/docs/plans/epic-04/wave-01.plan.md" 9 yes
export HOME="$SANDBOX/home-p4"; mkdir -p "$HOME"
mkdir -p "$HOME/bionic-archive/p4"
printf '%s\n' "$SANDBOX/some-other-p4" > "$HOME/bionic-archive/p4/origin"

OUT4="$(call_archive "$P4" "$P4/.bionic/docs/plans/epic-04/wave-01.plan.md")"
RC4=$?

expect_eq "4a: AC-C.4 — an origin mismatch exits non-zero (refused)" "1" "$RC4"
expect_eq "4b: …source untouched (fails-when: the move proceeds)" "yes" "$(there "$P4/.bionic/docs/plans/epic-04/wave-01.plan.md")"
expect_eq "4c: …no plans/ tree created under the archive" "no" "$(there "$HOME/bionic-archive/p4/.bionic")"
expect_eq "4d: the printed line names THIS project's own root" "yes" "$(contains "$OUT4" "$P4")"
expect_eq "4e: …and the recorded, colliding one" "yes" "$(contains "$OUT4" "some-other-p4")"

section "flat — a flat plan is archived by its own name; its record stays, read through the origin"

PF="$(new_project pflat)"; DF="$PF/.bionic/docs"
fixture_plan "$DF/plans/s-flat.plan.md" 9 yes; SF_LOG="$(run_log "$DF/plans/s-flat.plan.md")"
fixture_plan "$DF/plans/s-open.plan.md" 4
put "$DF/adrs/s-flat/adr-1.md" 'an adr'
export HOME="$SANDBOX/home-pflat"; mkdir -p "$HOME"
OUTF="$(call_archive "$PF" "$DF/plans/s-open.plan.md")"; RCO=$?
expect_eq "f1: an open flat plan is skipped: rc 0, in place, the line naming it" "0|yes|yes" \
  "$RCO|$(there "$DF/plans/s-open.plan.md")|$(contains "$OUTF" "s-open is not proved ended (its log reads open)")"
OUTF2="$( cd "$PF" && PLAN="$DF/plans/s-flat.plan.md" bash -c '. "$1/lib/archive.sh" || exit 9; PLANS_DIR="${PLAN%/*}"; say() { printf "%s\n" "$*"; }
  _co_refuse() { exit 2; }; eval "$(co_fn "$1/close-out.sh" act_archive)"; eval "$(co_fn "$1/close-out.sh" co_say_archived)"
  act_archive; co_say_archived; printf "LINE=%s\n" "$ARCHIVED_LINE"' _ "$REPO_ROOT/payload/scripts" 2>&1 )"; RCF=$?
AF="$HOME/bionic-archive/pflat/.bionic/docs"
expect_eq "f2: the close's act on a closed one moves it by its name with its adrs, the sibling and its record left: rc 0" "0|no|yes|yes|yes|yes" \
  "$RCF|$(there "$DF/plans/s-flat.plan.md")|$(there "$AF/plans/s-flat.plan.md")|$(there "$AF/adrs/s-flat/adr-1.md")|$(there "$DF/plans/s-open.plan.md")|$(there "$SF_LOG")"
expect_eq "f3: …and the archived flat plan reads its log through the origin" "n=9 state=delivered" "$(step_of "$AF/plans/s-flat.plan.md")"
expect_eq "f4: the close prints each archive line on its own, no record-separator byte, and the log's value joins them with a semicolon" "2|0|1" \
  "$(printf '%s\n' "$OUTF2" | /usr/bin/grep -c '^archived: bionic: archived /[^ ]* -> /[^ ]*$')|$(printf '%s' "$OUTF2" | /usr/bin/grep -c "$(printf '\036')")|$(printf '%s\n' "$OUTF2" | /usr/bin/grep -c '^LINE=bionic: archived [^;]*; bionic: archive')"

section "TRACKED — a file git tracks stays and is named, and the close finishes"
# The ignore file says `*`, and the plan and its spec were added past it: git tracks them all the same.
PT="$(new_project ptrack)"; DT="$PT/.bionic/docs"
fixture_plan "$DT/plans/epic-t/wave-01.plan.md" 9 yes "spec: specs/epic-t/wave-01.spec.md
requirements: specs/epic-t/wave-01.requirements.md"
put "$DT/specs/epic-t/wave-01.spec.md" 'a tracked spec'
put "$DT/specs/epic-t/wave-01.requirements.md" 'untracked requirements'
put "$DT/record/wave-01/tracked-note.md" 'a tracked working record'
put "$DT/record/wave-01/note.md" 'an untracked working record'
printf '*\n' > "$PT/.bionic/.gitignore"
( cd "$PT" && git init -q . && git commit -q --allow-empty -m seed \
  && git add -f .bionic/docs/plans/epic-t/wave-01.plan.md .bionic/docs/specs/epic-t/wave-01.spec.md \
    .bionic/docs/record/wave-01/tracked-note.md \
  && git commit -q -m tracked ) >/dev/null 2>&1
export HOME="$SANDBOX/home-ptrack"; mkdir -p "$HOME"
AT="$HOME/bionic-archive/ptrack/.bionic/docs"
expect_eq "T0: precondition: git tracks the plan, its spec and one working record, and not the requirements" "3" \
  "$(git -C "$PT" ls-files .bionic | wc -l | tr -d ' ')"
ST0="$(git -C "$PT" status --porcelain)"
OUTT="$(call_archive "$PT" "$DT/plans/epic-t/wave-01.plan.md")"; RCT=$?
expect_eq "T1: the close finishes, the tracked plan and spec in place, git status as before" "0|yes|yes|$ST0" \
  "$RCT|$(there "$DT/plans/epic-t/wave-01.plan.md")|$(there "$DT/specs/epic-t/wave-01.spec.md")|$(git -C "$PT" status --porcelain)"
expect_eq "T2: each tracked file left is named, with git as the reason" "3" \
  "$(printf '%s\n' "$OUTT" | /usr/bin/grep -cE '^bionic: archive kept .*/(wave-01\.(plan|spec)\.md|record/wave-01/tracked-note\.md) — tracked by git$')"
expect_eq "T3: …while the files git does not track move, a working record among them" "yes|no|yes|no|yes" \
  "$(there "$AT/specs/epic-t/wave-01.requirements.md")|$(there "$DT/specs/epic-t/wave-01.requirements.md")|$(there "$AT/record/wave-01/note.md")|$(there "$DT/record/wave-01/note.md")|$(there "$DT/record/wave-01/tracked-note.md")"

section "LIST — the preview's list is the close's"
PL="$(new_project plist)"; DL="$PL/.bionic/docs"
LHEAD="spec: specs/epic-l/wave-01.spec.md
requirements: specs/epic-l/wave-01.requirements.md
adrs: adrs/epic-l/adr-001.md"
fixture_plan "$DL/plans/epic-l/wave-01.plan.md" 8 "" "$LHEAD"
put "$DL/specs/epic-l/wave-01.spec.md" 'a tracked spec'
put "$DL/specs/epic-l/wave-01.requirements.md" 'requirements'
put "$DL/adrs/epic-l/adr-001.md" 'an adr'
put "$DL/record/wave-01/notes.md" 'a working note'
put "$DL/record/wave-01/briefs/T1.md" 'brief one'
put "$DL/record/wave-01/briefs/T2.md" 'brief two'
printf '*\n' > "$PL/.bionic/.gitignore"
( cd "$PL" && git init -q . && git add -f .bionic/docs/specs/epic-l/wave-01.spec.md \
  && git commit -q -m tracked ) >/dev/null 2>&1
export HOME="$SANDBOX/home-plist"; mkdir -p "$HOME"
AL="$HOME/bionic-archive/plist/.bionic/docs"

LIST="$(call_list "$PL" "$DL/plans/epic-l/wave-01.plan.md")"; RCL=$?
L_MOVES="$(printf '%s\n' "$LIST" | awk -F'\t' '$1 == "move" { print $2 }' | LC_ALL=C sort)"
expect_eq "L1: the list of a run open at its preview marks its plan, requirements, decision record and working records move, each to its place in the archive: rc 0" \
  "0|$DL/adrs/epic-l/adr-001.md
$DL/plans/epic-l/wave-01.plan.md
$DL/record/wave-01/briefs/T1.md
$DL/record/wave-01/briefs/T2.md
$DL/record/wave-01/notes.md
$DL/specs/epic-l/wave-01.requirements.md|6" \
  "$RCL|$L_MOVES|$(printf '%s\n' "$LIST" | awk -F'\t' -v d="$DL/" -v a="$AL/" '$1 == "move" && index($2, d) == 1 && $3 == a substr($2, length(d) + 1)' | wc -l | tr -d ' ')"
expect_eq "L2: the tracked spec is marked stay, with git as the reason" "1" \
  "$(printf '%s\n' "$LIST" | /usr/bin/grep -c "^stay	$DL/specs/epic-l/wave-01.spec.md	tracked by git$")"
expect_eq "L3: the run's log is marked stay, later work its reason" "1" \
  "$(printf '%s\n' "$LIST" | /usr/bin/grep -c "^stay	$DL/record/wave-01/run.log	later work reads it$")"
expect_eq "L4: every stay line carries a reason: two stay lines, none with an empty reason" "2|0" \
  "$(printf '%s\n' "$LIST" | awk -F'\t' '$1 == "stay"' | wc -l | tr -d ' ')|$(printf '%s\n' "$LIST" | awk -F'\t' '$1 == "stay" && $3 == ""' | wc -l | tr -d ' ')"

fixture_plan "$DL/plans/epic-l/wave-01.plan.md" 9 yes "$LHEAD"
OUTL="$(call_archive "$PL" "$DL/plans/epic-l/wave-01.plan.md")"; RCLA=$?
A_MOVED="$(find "$AL" -type f 2>/dev/null | sed "s|^$AL/|$DL/|" | LC_ALL=C sort)"
expect_eq "L5: once closed, the close moves exactly the files the preview listed to move" "0|$L_MOVES" "$RCLA|$A_MOVED"

PL2="$(new_project plist2)"; DL2="$PL2/.bionic/docs"
fixture_plan "$DL2/plans/epic-l/wave-01.plan.md" 9 yes "$LHEAD"
put "$DL2/specs/epic-l/wave-01.requirements.md" 'requirements'
put "$DL2/adrs/epic-l/adr-001.md" 'an adr'
export HOME="$SANDBOX/home-plist2"; mkdir -p "$HOME"
AL2="$HOME/bionic-archive/plist2/.bionic/docs"
OUTL2="$( cd "$PL2" && /bin/bash -c '. "$1" || exit 1; D="$3" A="$4"
  archive_list() { printf "move\t%s\t%s\n" "$D/specs/epic-l/wave-01.requirements.md" "$A/specs/epic-l/wave-01.requirements.md"; }
  archive_run "$2"' _ "$LIB" "$DL2/plans/epic-l/wave-01.plan.md" "$DL2" "$AL2" 2>&1 )"; RCL2=$?
expect_eq "L6: the close acts on the list it is given: the one file listed moves, the plan and the adr not listed stay" "0|yes|yes|yes" \
  "$RCL2|$(there "$AL2/specs/epic-l/wave-01.requirements.md")|$(there "$DL2/plans/epic-l/wave-01.plan.md")|$(there "$DL2/adrs/epic-l/adr-001.md")"

section "BULK — a finished run's working records and its charter move; the four files later work reads stay"
# FIXTURE FIDELITY: SYNTHESIZED. The epic is open, as every epic of this project is, so each plan stays and only the
# records and charters can move; a run's log names its step as the close writes it.
PK="$(new_project pbulk)"; DK="$PK/.bionic/docs"; EK="$DK/plans/epic-k"
export HOME="$SANDBOX/home-pbulk"; mkdir -p "$HOME"
AK="$HOME/bionic-archive/pbulk/.bionic/docs"
fixture_plan "$EK/epic.plan.md" 3
fixture_plan "$EK/wave-01-a.plan.md" 9 yes "seed: ideas/charter-a.md"
fixture_plan "$EK/wave-02-b.plan.md" 4 "" "seed: ideas/charter-c.md"
fixture_plan "$EK/wave-03-c.plan.md" 9 yes "seed: ideas/charter-c.md"
put "$EK/wave-04-d.plan.md" $'---\ncanonical_sdlc_version: 14\nseed: ideas/charter-e.md\n---'
fixture_plan "$EK/wave-05-e.plan.md" 9 yes "seed: ideas/charter-e.md"
fixture_plan "$EK/wave-06-f.plan.md" 6
printf 'run/v1|ev=abandon|why=superseded|at=2026-10-04T00:01:00Z\n' >> "$(run_log "$EK/wave-06-f.plan.md")"
RK="$DK/record/wave-01-a"
put "$RK/continuation.md" $'## Deferrals\n\ndeferred: wave-01-a#1 a thing left for later'
put "$RK/design-ledger.md" 'the decisions'
put "$RK/assumptions.md" 'the assumptions'
put "$RK/notes.md" 'a working note'
put "$RK/briefs/T1.md" 'a brief'
put "$RK/evidence/deep/run.log" 'an evidence log, not the run'"'"'s'
put "$RK/close.lock/pid" '1'
for w in wave-03-c wave-04-d wave-05-e wave-06-f; do put "$DK/record/$w/notes.md" "$w note"; done
for c in a c e; do put "$DK/ideas/charter-$c.md" "charter $c"; done
expect_eq "K0: precondition: the run's log stands in its record, and it reads delivered" "yes|n=9 state=delivered" \
  "$(there "$RK/run.log")|$(step_of "$EK/wave-01-a.plan.md")"

K_SAID="$(cd "$PK" && /bin/bash -c '. "$1" || exit 1; archive_list "$2" | archive_said "$3" "said" "kept"' _ "$LIB" "$EK/wave-01-a.plan.md" "$DK" 2>&1)"
OUTK="$(call_archive "$PK" "$EK/wave-01-a.plan.md")"; RCK=$?
expect_eq "K1: the working records and the charter are in the archive and gone from the project: rc 0" \
  "0|yesyesyesyes|nononono" \
  "$RCK|$(there "$AK/record/wave-01-a/notes.md")$(there "$AK/record/wave-01-a/briefs/T1.md")$(there "$AK/record/wave-01-a/evidence/deep/run.log")$(there "$AK/ideas/charter-a.md")|$(there "$RK/notes.md")$(there "$RK/briefs")$(there "$RK/evidence")$(there "$DK/ideas/charter-a.md")"
expect_eq "K2: the four files later work reads stay, each named with its reason" "yesyesyesyes|4" \
  "$(there "$RK/run.log")$(there "$RK/continuation.md")$(there "$RK/design-ledger.md")$(there "$RK/assumptions.md")|$(printf '%s\n' "$OUTK" | /usr/bin/grep -cE "^bionic: archive kept $RK/(run\.log|continuation\.md|design-ledger\.md|assumptions\.md) — later work reads it$")"
expect_eq "K3: the moved records are said in one line, with their number and their size" "1" \
  "$(printf '%s\n' "$OUTK" | /usr/bin/grep -cF "bionic: archived the run's working records, 3 files, 54 B: $RK/ -> $AK/record/wave-01-a/")"
expect_eq "K3b: …the preview before the move says the same size" "1" \
  "$(printf '%s\n' "$K_SAID" | /usr/bin/grep -cF "said the run's working records, 3 files, 54 B: $RK/ -> $AK/record/wave-01-a/")"
mkdir -p "$SANDBOX/bigdocs/record/wave-x" && head -c 3000 /dev/zero > "$SANDBOX/bigdocs/record/wave-x/big.md"
expect_eq "K3c: …a folder past a thousand bytes is said in KB, one file in the singular" "yes" \
  "$(contains "$(printf 'move\t%s\t%s\n' "$SANDBOX/bigdocs/record/wave-x/big.md" "$SANDBOX/arch/record/wave-x/big.md" | /bin/bash -c '. "$1" || exit 1; archive_said "$2" m s' _ "$LIB" "$SANDBOX/bigdocs")" "the run's working records, 1 file, 2.9 KB: ")"
# A close run before leaves a file at both places (the archive's copy equal, the source not yet cleared): the preview
# counts it once. a.md stands at both places (10 B), b.md at its source only (3 B), c.md at its destination only (5 B).
TW="$SANDBOX/twice"; mkdir -p "$TW/docs/record/r" "$TW/arch/record/r"
printf '0123456789' > "$TW/docs/record/r/a.md"; cp "$TW/docs/record/r/a.md" "$TW/arch/record/r/a.md"
printf 'abc' > "$TW/docs/record/r/b.md"; printf 'hello' > "$TW/arch/record/r/c.md"
expect_eq "K3d: …a file at its source and at its destination is sized once, a file at one place by that place" "yes" \
  "$(contains "$(for n in a b c; do printf 'move\t%s\t%s\n' "$TW/docs/record/r/$n.md" "$TW/arch/record/r/$n.md"; done | /bin/bash -c '. "$1" || exit 1; archive_said "$2" m s' _ "$LIB" "$TW/docs")" "the run's working records, 3 files, 18 B: ")"
expect_eq "K4: a lock held in the record is no record: it stays" "yes|no" "$(there "$RK/close.lock/pid")|$(there "$AK/record/wave-01-a/close.lock")"
expect_eq "K5: the run still reads delivered, and the plan of its open epic stays" "n=9 state=delivered|yes" \
  "$(step_of "$EK/wave-01-a.plan.md")|$(there "$EK/wave-01-a.plan.md")"
mkdir -p "$DK/specs/epic-k"
expect_eq "K6: the next run's requirements inherit the deferral the moved run carried" \
  "open	deferred: wave-01-a#1 a thing left for later" \
  "$(cd "$PK" && bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && plan_read_carried "$2"' _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "$DK/specs/epic-k/wave-07-g.requirements.md" 2>&1)"

OUTK3="$(call_archive "$PK" "$EK/wave-03-c.plan.md")"
expect_eq "K7: a charter an unfinished run also names stays, that run named; the run's own records move" "yes|1|yes" \
  "$(there "$DK/ideas/charter-c.md")|$(printf '%s\n' "$OUTK3" | /usr/bin/grep -cF "bionic: archive kept $DK/ideas/charter-c.md — named by $EK/wave-02-b.plan.md, not proved ended (its log reads open)")|$(there "$AK/record/wave-03-c/notes.md")"
OUTK5="$(call_archive "$PK" "$EK/wave-05-e.plan.md")"
expect_eq "K8: so does a charter a run with no step in any log names" "yes|1" \
  "$(there "$DK/ideas/charter-e.md")|$(printf '%s\n' "$OUTK5" | /usr/bin/grep -cF "bionic: archive kept $DK/ideas/charter-e.md — named by $EK/wave-04-d.plan.md, not proved ended")"

K_BEFORE="$(sums "$EK/wave-04-d.plan.md" "$DK/record/wave-04-d" "$EK/wave-02-b.plan.md" "$DK/record/wave-02-b")"
OUTK4="$(call_archive "$PK" "$EK/wave-04-d.plan.md")"; RCK4=$?
OUTK2="$(call_archive "$PK" "$EK/wave-02-b.plan.md")"
expect_eq "K9: a run whose log names no end stays whole and is named: rc 0, every file in place" "0|$K_BEFORE|yes|yes" \
  "$RCK4|$(sums "$EK/wave-04-d.plan.md" "$DK/record/wave-04-d" "$EK/wave-02-b.plan.md" "$DK/record/wave-02-b")|$(contains "$OUTK4" "bionic: archive skipped — wave-04-d is not proved ended")|$(contains "$OUTK2" "bionic: archive skipped — wave-02-b is not proved ended (its log reads open)")"
expect_eq "K9b: …its file is listed, so the skip is the run's state and not an empty list" "1" \
  "$(call_list "$PK" "$EK/wave-04-d.plan.md" | /usr/bin/grep -c "^move	$DK/record/wave-04-d/notes.md	")"

OUTK6="$(call_archive "$PK" "$EK/wave-06-f.plan.md")"; RCK6=$?
expect_eq "K10: an abandoned run's working records move, its log stays and it still reads abandoned" "0|yes|no|yes|state=abandoned" \
  "$RCK6|$(there "$AK/record/wave-06-f/notes.md")|$(there "$DK/record/wave-06-f/notes.md")|$(there "$DK/record/wave-06-f/run.log")|$(step_of "$EK/wave-06-f.plan.md" | sed 's/^n=[0-9]* //')"

section "NAMED — a file an open run names stays"
PN="$(new_project pnamed)"; DN="$PN/.bionic/docs"
export HOME="$SANDBOX/home-pnamed"; mkdir -p "$HOME"
fixture_plan "$DN/plans/wave-a.plan.md" 9 yes "spec: specs/a.spec.md
requirements: specs/req.md
adrs: adrs/1.md, adrs/2.md, adrs/5.md"
fixture_plan "$DN/plans/wave-b.plan.md" 4 "" "requirements: specs/req.md
adrs: adrs/1.md"
fixture_plan "$DN/incidents/e/e.plan.md" 4 "" "spec: incidents/e/spec.md"
put "$DN/incidents/e/spec.md" $'---\nadrs: adrs/4.md\n---'
fixture_plan "$DN/plans/wave-c.plan.md" 9 yes "adrs: adrs/3.md"
put "$DN/specs/a.spec.md" $'---\nadrs: adrs/3.md · adrs/4.md\n---'
fixture_plan "$DN/plans/wave-d.plan.md" 4 ""
put "$DN/specs/wave-d/wave-d.spec.md" $'---\nadrs: adrs/5.md\n---'
for n in 1 2 3 4 5; do put "$DN/adrs/$n.md" "adr $n"; done; put "$DN/specs/req.md" 'requirements'
OUTN="$(call_archive "$PN" "$DN/plans/wave-a.plan.md")"
expect_eq "N1: what an open run names in plan or spec stays; the rest moves" "yesyesyesyes|nonono" \
  "$(there "$DN/adrs/1.md")$(there "$DN/adrs/4.md")$(there "$DN/adrs/5.md")$(there "$DN/specs/req.md")|$(there "$DN/adrs/2.md")$(there "$DN/adrs/3.md")$(there "$DN/specs/a.spec.md")"
expect_eq "N2: …and a kept file names the plan that names it" "1" \
  "$(printf '%s\n' "$OUTN" | /usr/bin/grep -cF "bionic: archive kept $DN/adrs/1.md — named by $DN/plans/wave-b.plan.md, not proved ended (its log reads open)")"

finish
