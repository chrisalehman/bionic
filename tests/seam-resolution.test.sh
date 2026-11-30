#!/bin/bash
# SEAM RESOLUTION CATCH-PROOF. tests/lib/resolve-roots.sh exports BIONIC_HOOKS_DIR, BIONIC_SKILLS_DIR and BIONIC_SCRIPTS_DIR, each env-overridable with a repo default.
# A doctored tree (real scripts, copied, a marker sed in) is driven both ways: override set reads the doctored copy, unset reads the repo copy, judged by content and never by path string.
# One arm proves the three classes independent; another that the helper derives <repo> from its own path, not the caller's pwd.
# Hermetic: a mktemp tree, bash and grep. Usage: bash tests/seam-resolution.test.sh

set -uo pipefail

# NOT the seam: a catch-proof cannot resolve its subject through its subject; the one legacy-idiom site outside tests/lib/resolve-roots.sh.
REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
SEAM="${REPO}/tests/lib/resolve-roots.sh"
MARKER="SEAM-DOCTORED-MARKER-b7f3"

. "$(dirname "$0")/lib/assert.sh"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

DOC="$TMP/doctored"
mkdir -p "$DOC/hooks" "$DOC/skills/canonical-sdlc" "$DOC/root"

# hooks class: the repo copy of walls.sh says "a plan is written at 15."; the doctored copy says 99999, so the check's answer names the file it read.
cp "$REPO/hooks/bash-walls.sh" "$DOC/hooks/bash-walls.sh"
mkdir -p "$DOC/scripts/lib"
cp "$REPO"/payload/scripts/lib/*.sh "$DOC/scripts/lib/" 2>/dev/null
sed -i.bak 's/a plan is written at 15\."$/a plan is written at 99999."/' "$DOC/scripts/lib/walls.sh"
rm -f "$DOC/scripts/lib/walls.sh.bak"
printf '# %s\n' "$MARKER" >> "$DOC/scripts/lib/walls.sh"

cp "$REPO/skills/canonical-sdlc/SKILL.md" "$DOC/skills/canonical-sdlc/SKILL.md"
printf '\n<!-- %s -->\n' "$MARKER" >> "$DOC/skills/canonical-sdlc/SKILL.md"

cp "$REPO/wsl-setup.sh" "$DOC/root/wsl-setup.sh"
printf '# %s\n' "$MARKER" >> "$DOC/root/wsl-setup.sh"

# The probe sources the seam as a real suite does and runs one named check that reads a file through the seam var. <seam-reference> is passed as given so a relative source resolves against the probe's cwd.
cat > "$TMP/probe.sh" <<'PROBE'
#!/bin/bash
set -uo pipefail
# shellcheck source=/dev/null
. "$1" || { echo "PROBE-SOURCE-FAILED"; exit 3; }
case "$2" in
  var-hooks)    printf '%s\n' "${BIONIC_HOOKS_DIR:-UNSET}" ;;
  var-skills)   printf '%s\n' "${BIONIC_SKILLS_DIR:-UNSET}" ;;
  var-scripts)  printf '%s\n' "${BIONIC_SCRIPTS_DIR:-UNSET}" ;;
  # The named check, verbatim in the shape S2 gives the pin-sync rows: read the
  # evidence gate's version fix through BIONIC_HOOKS_DIR.
  # THE LIBRARY BESIDE THE HOOKS, IN EITHER SPELLING. A repo checkout keeps it at
  # payload/scripts/lib and an installed plugin at scripts/lib; the readable one is chosen
  # by a TEST and not by `||` after a pipeline, whose status is `head`'s and never fails.
  read-hooks)   _sr_w="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/walls.sh"
                [ -r "$_sr_w" ] || _sr_w="${BIONIC_HOOKS_DIR}/../scripts/lib/walls.sh"
                grep -o 'a plan is written at [0-9]*\.' "$_sr_w" | head -1 ;;
  # Marker reads: did the consumer land in the doctored copy or the repo copy?
  mark-hooks)   _sr_w="${BIONIC_HOOKS_DIR}/../payload/scripts/lib/walls.sh"
                [ -r "$_sr_w" ] || _sr_w="${BIONIC_HOOKS_DIR}/../scripts/lib/walls.sh"
                grep -c 'SEAM-DOCTORED-MARKER-b7f3' "$_sr_w" ;;
  mark-skills)  grep -c 'SEAM-DOCTORED-MARKER-b7f3' "${BIONIC_SKILLS_DIR}/canonical-sdlc/SKILL.md" ;;
  mark-scripts) grep -c 'SEAM-DOCTORED-MARKER-b7f3' "${BIONIC_SCRIPTS_DIR}/wsl-setup.sh" ;;
  *) echo "PROBE-UNKNOWN-CHECK"; exit 4 ;;
esac
PROBE

probe() { ( cd "$1" && bash "$TMP/probe.sh" "$2" "$3" 2>&1 ); }

section "Group 2: location independence (repo derives from the helper, not the caller)"

expect_eq "absolute source from cwd=/ resolves <repo>/hooks" \
  "$REPO/hooks" "$(probe "/" "$SEAM" var-hooks)"
expect_eq "absolute source from cwd=<repo>/hooks resolves <repo>/hooks" \
  "$REPO/hooks" "$(probe "$REPO/hooks" "$SEAM" var-hooks)"
expect_eq "absolute source from cwd=\$TMP resolves <repo>/hooks" \
  "$REPO/hooks" "$(probe "$TMP" "$SEAM" var-hooks)"
expect_eq "relative source from cwd=<repo> resolves <repo>/hooks" \
  "$REPO/hooks" "$(probe "$REPO" "tests/lib/resolve-roots.sh" var-hooks)"
expect_eq "relative source from cwd=<repo>/tests resolves <repo>/hooks" \
  "$REPO/hooks" "$(probe "$REPO/tests" "lib/resolve-roots.sh" var-hooks)"
expect_eq "relative source from cwd=<repo>/hooks resolves <repo>/skills" \
  "$REPO/skills" "$(probe "$REPO/hooks" "../tests/lib/resolve-roots.sh" var-skills)"
# The arm needs a directory one level below the repo that a fresh clone has; skills/ is that.
expect_eq "relative source from cwd=<repo>/skills resolves <repo>" \
  "$REPO" "$(probe "$REPO/skills" "../tests/lib/resolve-roots.sh" var-scripts)"

section "Group 3: override set -> the named check reads the DOCTORED copy"

_v="$(BIONIC_HOOKS_DIR="$DOC/hooks" probe "$REPO" "$SEAM" read-hooks)"
expect_eq "hooks override: named check reads the doctored fix" \
  "a plan is written at 99999." "$_v"
expect_absent "hooks override: named check does NOT read the repo fix" \
  "a plan is written at 15." "$_v"
expect_eq "hooks override: doctored marker is present in what was read" \
  "1" "$(BIONIC_HOOKS_DIR="$DOC/hooks" probe "$REPO" "$SEAM" mark-hooks)"
expect_eq "skills override: marker is present in what was read" \
  "1" "$(BIONIC_SKILLS_DIR="$DOC/skills" probe "$REPO" "$SEAM" mark-skills)"
expect_eq "scripts override: marker is present in what was read" \
  "1" "$(BIONIC_SCRIPTS_DIR="$DOC/root" probe "$REPO" "$SEAM" mark-scripts)"
expect_eq "override survives a foreign cwd (cwd=/, hooks redirected)" \
  "a plan is written at 99999." "$(BIONIC_HOOKS_DIR="$DOC/hooks" probe "/" "$SEAM" read-hooks)"

section "Group 5: the three classes are independent"

expect_eq "hooks override does not drag skills along" \
  "0" "$(BIONIC_HOOKS_DIR="$DOC/hooks" probe "$REPO" "$SEAM" mark-skills)"
expect_eq "hooks override does not drag root scripts along" \
  "0" "$(BIONIC_HOOKS_DIR="$DOC/hooks" probe "$REPO" "$SEAM" mark-scripts)"
expect_eq "skills override does not drag hooks along" \
  "0" "$(BIONIC_SKILLS_DIR="$DOC/skills" probe "$REPO" "$SEAM" mark-hooks)"
expect_eq "scripts override does not drag hooks along" \
  "0" "$(BIONIC_SCRIPTS_DIR="$DOC/root" probe "$REPO" "$SEAM" mark-hooks)"
probe3() { BIONIC_HOOKS_DIR="$DOC/hooks" BIONIC_SKILLS_DIR="$DOC/skills" BIONIC_SCRIPTS_DIR="$DOC/root" \
             probe "$REPO" "$SEAM" "$1"; }
expect_eq "all three overrides together each bind to their own class" \
  "1 1 1" "$(probe3 mark-hooks) $(probe3 mark-skills) $(probe3 mark-scripts)"

section "Group 6: no suite resolves privately (spec AC-3, enumerated)"
# A suite added later with a hardcoded offset opts out silently and goes blind the day an overridden root goes live.
UNSEAMED=""
LEGACY_IDIOM=""
# The glob is tests/*.test.sh alone; an element kept for an empty directory behind `[ -f ] || continue` would hide a dead element.
for f in "$REPO"/tests/*.test.sh; do
  [ -f "$f" ] || continue
  case "$f" in */seam-resolution.test.sh) continue ;; esac
  /usr/bin/grep -q 'resolve-roots\.sh' "$f" || UNSEAMED="$UNSEAMED ${f#$REPO/}"
  # Sourcing the seam does not prove a suite stopped computing its own offset beside it, so neither pre-seam idiom may appear in this glob; the exemptions are excluded by construction, not by a case-arm.
  if /usr/bin/grep -qF '$(cd "$(dirname "$0")" && pwd)' "$f" || \
     /usr/bin/grep -qF '$(cd "$(dirname "$0")/.." && pwd)' "$f"; then
    LEGACY_IDIOM="$LEGACY_IDIOM ${f#$REPO/}"
  fi
done
expect_eq "every suite sources the path-resolution seam" "" "$UNSEAMED"
expect_eq "no suite keeps a private legacy offset alongside the seam" "" "$LEGACY_IDIOM"

finish
