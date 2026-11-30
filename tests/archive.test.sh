#!/bin/bash
# tests/archive.test.sh — payload/scripts/lib/archive.sh: Step 9 archives a closed run
#
# Seven acceptance criteria, each hermetic: a fixture project under a mktemp sandbox with HOME redirected into it,
# never the real ~/bionic-archive:
#
#   C.1  a standalone run (no open sibling under the same epic slug) moves.
#   C.2  a wave inside an open epic (an open sibling under the same slug) moves nothing.
#   C.3  an occupied destination slot refuses, source untouched.
#   C.4  an origin-file mismatch (a different project sharing a basename) refuses.
#   C.5  `archive-on-close: false` moves nothing.
#   C.6  the default archive root, unit-level, straight off lib/roots.sh.
#   C.7  the rendered SKILL.md's Step-9 span names the call and the `archived:` line (also pinned in
#        tests/docs-pins.test.sh §Archive).
#
# A successful move is a rename: the source directories are gone, not duplicated. A run owns three trees —
# specs/<slug>, plans/<slug>, adrs/<slug> — and never record/<anything>; every fixture plants all four and asserts
# record/ survives.
#
# Usage: bash tests/archive.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd -P)"
LIB="$REPO_ROOT/payload/scripts/lib/archive.sh"
# §7 reads the Step-9 span alone, so it names the step file; the extractor starts at `### Step 9 —`.
SKILL_MD="$REPO_ROOT/skills/canonical-sdlc/steps/9.md"

SANDBOX="$(cd "$(mktemp -d "${TMPDIR:-/tmp}/archive-test.XXXXXX")" && pwd -P)"
cleanup() { rm -rf "$SANDBOX"; }
trap cleanup EXIT

# contains <haystack> <needle> -> yes|no. A function, not a `case` in a command substitution: bash 3.2 truncates
# that at the first `)`.
contains() {
  case "$1" in
    *"$2"*) printf 'yes' ;;
    *)      printf 'no'  ;;
  esac
}

# fixture_plan <plan-file> <current> [delivered] [header line] -> a minimal plan at 15, its parent created here (a
# caller-side `>` opens before the body runs), and its run's log, whose run_open verdict is as asked: step 9
# delivered is CLOSED, anything else (or 9 written as not delivered) is OPEN.
fixture_plan() {
  local file="$1" current="$2" log="${1%/plans/*}/record/$(basename "$1" .plan.md)/run.log" held=""
  [ "$current" = 9 ] && [ "${3:-}" != yes ] && held="|delivered=no"
  mkdir -p "$(dirname "$file")" "${log%/*}"
  printf -- '---\ncanonical_sdlc_version: 15\n%s---\n' "${4:+$4$'\n'}" > "$file"
  printf 'run/v1|ev=step|n=%s%s|at=2026-10-04T00:00:00Z\n' "$current" "$held" > "$log"
}

# new_project <name> -> a fresh sandbox project dir with the four owned/spared trees under .bionic/docs; echoes its
# absolute path.
new_project() {
  local name="$1" p
  p="$SANDBOX/$name"
  mkdir -p "$p/.bionic/docs/plans" "$p/.bionic/docs/specs" "$p/.bionic/docs/adrs" \
    "$p/.bionic/docs/record"
  printf '%s\n' "$p"
}

# call_archive <cwd> <run-dir> -> stdout+stderr of one call, HOME already exported by the caller; a subshell keeps
# the cwd from leaking.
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

section "2 — AC-C.2: a wave inside an OPEN epic moves nothing"

P2="$(new_project p2)"
mkdir -p "$P2/.bionic/docs/plans/epic-02" "$P2/.bionic/docs/specs/epic-02" "$P2/.bionic/docs/adrs/epic-02"
fixture_plan "$P2/.bionic/docs/plans/epic-02/wave-01.plan.md" 9 yes
# The open sibling: a second wave under the same epic slug, current: 4.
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

# The paired positive for 2b/2d: the same fixture without the open sibling lets the identical call move it.
rm -f "$P2/.bionic/docs/plans/epic-02/wave-02.plan.md"
call_archive "$P2" "$P2/.bionic/docs/plans/epic-02" >/dev/null 2>&1
expect_eq "2f: the paired positive — remove the open sibling, the same call now moves it" \
  "no" "$([ -e "$P2/.bionic/docs/plans/epic-02" ] && echo yes || echo no)"

section "3 — AC-C.3: an occupied destination slot refuses, source untouched"

P3="$(new_project p3)"
mkdir -p "$P3/.bionic/docs/plans/epic-03" "$P3/.bionic/docs/specs/epic-03" "$P3/.bionic/docs/adrs/epic-03"
fixture_plan "$P3/.bionic/docs/plans/epic-03/wave-01.plan.md" 9 yes
printf 'a spec\n' > "$P3/.bionic/docs/specs/epic-03/w.spec.md"
export HOME="$SANDBOX/home-p3"; mkdir -p "$HOME"
mkdir -p "$HOME/bionic-archive/p3/.bionic/docs/plans/epic-03"
printf 'already here\n' > "$HOME/bionic-archive/p3/.bionic/docs/plans/epic-03/occupant.md"

OUT3="$(call_archive "$P3" "$P3/.bionic/docs/plans/epic-03")"
RC3=$?

expect_eq "3a: AC-C.3 — an occupied slot exits non-zero (refused)" "1" "$RC3"
expect_eq "3b: …source plans/epic-03 untouched (fails-when: merged into the slot)" \
  "yes" "$([ -f "$P3/.bionic/docs/plans/epic-03/wave-01.plan.md" ] && echo yes || echo no)"
expect_eq "3c: …the occupant is unharmed, no merge happened" \
  "yes" "$([ -f "$HOME/bionic-archive/p3/.bionic/docs/plans/epic-03/occupant.md" ] && echo yes || echo no)"
expect_eq "3d: …and the sibling specs/epic-03 (unoccupied) ALSO stayed — all-or-nothing" \
  "yes" "$([ -f "$P3/.bionic/docs/specs/epic-03/w.spec.md" ] && echo yes || echo no)"
expect_eq "3e: the printed line names the occupied path" \
  "yes" "$(contains "$OUT3" "plans/epic-03")"

section "3f — an unwritable archive root: the refusal is the ONLY line"
# `mkdir -p "$dest_base"` must not leak its own diagnostic ahead of the library's one line: archive_run keeps its own
# voice and exit codes, but a refusal says one thing once. A read-only parent (chmod 500) reaches that branch without
# root; skipped when run as root, where the chmod does not bind.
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
# `archive-root:` in the plan's frontmatter is what Step 0's approval fixed; in `.bionic/config.yaml`, what the
# machine says today. When they disagree archive_run refuses in one line naming both values and moves nothing; the
# check is inside archive_run so every caller gets it. A plan with no `archive-root:` line is silent, not drifted.
#
# fixture_binding_plan <file> <archive-root> — fixture_plan's shape plus that key, as a CLOSED run.
fixture_binding_plan() { fixture_plan "$1" 9 yes "archive-root: $2"; }

# --- drifted: the plan names one root, the live config another ---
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

# --- agreed: the same value on both sides moves, exactly as it always did ---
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

# --- a plan that never carried the key is not drifted (older runs keep working) ---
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

finish
