#!/bin/bash
# SEAM RESOLUTION CATCH-PROOF.
#
# WHAT THE SEAM IS. `tests/lib/resolve-roots.sh` is a sourced helper owning one
# question: where do the scripts under test live. It exports three per-class root
# variables, each env-overridable with a repo default:
#
#     BIONIC_HOOKS_DIR    <repo>/hooks
#     BIONIC_SKILLS_DIR   <repo>/skills
#     BIONIC_SCRIPTS_DIR  <repo>            (root scripts, e.g. wsl-setup.sh)
#
# It is mechanism-agnostic: it points at directories and knows nothing about how
# those directories came to exist (installer tests own that).
#
# WHAT THIS SUITE PROVES. A seam that is never exercised through its override is
# indistinguishable from the hardcoded offset it replaced — both are green in the
# repo checkout, and the redirect only fails the day someone needs it. So this
# suite plants a DOCTORED TREE (real scripts, copied, with a marker sed into
# them) and drives a named check BOTH directions:
#
#   * override set   -> the check observably reads the DOCTORED copy
#   * override unset -> the same check reads the REPO copy
#
# "Observably" means by CONTENT, not by path string: the doctored copies carry a
# marker the repo copies do not, and the repo copies carry a value the doctored
# ones do not. A helper that returned the right-looking path but whose consumers
# still read the repo cannot pass. Each class is proven separately, and one arm
# proves the classes are independent (redirecting hooks must not drag skills
# along), because a helper deriving all three from a single overridden root would
# otherwise slip through.
#
# Location independence gets its own group: the helper is sourced from
# tests/*.test.sh, by absolute and by relative reference, from whatever cwd the
# runner happens to be in. It must derive
# <repo> from its OWN path, never the caller's pwd — the naive implementation
# is green from the repo root and wrong from anywhere else.
#
# HERMETIC. Copies files into a mktemp tree, forks bash and grep. No sandbox, no
# network, no hooks, no writes outside $TMP.
#
# Usage: bash tests/seam-resolution.test.sh

set -uo pipefail

# NOT the seam: a catch-proof cannot resolve its subject through its subject. This is
# the one legacy-idiom site outside tests/lib/resolve-roots.sh (plan A11).
REPO="$(cd "$(dirname "$0")/.." && pwd -P)"
SEAM="${REPO}/tests/lib/resolve-roots.sh"
MARKER="SEAM-DOCTORED-MARKER-b7f3"

. "$(dirname "$0")/lib/assert.sh"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

# The planted doctored tree: real scripts, copied, marker sed in.
DOC="$TMP/doctored"
mkdir -p "$DOC/hooks" "$DOC/skills/canonical-sdlc" "$DOC/root"

# hooks class — the real pin-sync subject: the evidence gate's fix for an unsupported
# version. The repo copy says "a plan is written at 15."; the doctored copy says 99999.
# Neither value can be read from the other file, so the named check's ANSWER names which
# file it read. The fix is in payload/scripts/lib/walls.sh, inside `_eg_body`, so the
# doctored seam carries a doctored LIBRARY beside an untouched hook.
cp "$REPO/hooks/bash-walls.sh" "$DOC/hooks/bash-walls.sh"
mkdir -p "$DOC/scripts/lib"
cp "$REPO"/payload/scripts/lib/*.sh "$DOC/scripts/lib/" 2>/dev/null
sed -i.bak 's/a plan is written at 15\."$/a plan is written at 99999."/' "$DOC/scripts/lib/walls.sh"
rm -f "$DOC/scripts/lib/walls.sh.bak"
printf '# %s\n' "$MARKER" >> "$DOC/scripts/lib/walls.sh"

# skills class — the real SKILL.md, marker appended.
cp "$REPO/skills/canonical-sdlc/SKILL.md" "$DOC/skills/canonical-sdlc/SKILL.md"
printf '\n<!-- %s -->\n' "$MARKER" >> "$DOC/skills/canonical-sdlc/SKILL.md"

# root-scripts class — a real root script, marker appended. The class under test is
# "scripts at the repo root", not one particular script: any root *.sh would serve —
# what the fixture needs is a file the seam can resolve to and a marker only the
# doctored copy carries.
cp "$REPO/wsl-setup.sh" "$DOC/root/wsl-setup.sh"
printf '# %s\n' "$MARKER" >> "$DOC/root/wsl-setup.sh"

# The probe: a stand-in consumer suite. Sources the seam exactly the way a real
# suite will, then runs ONE named check that reads a file THROUGH the seam var.
# Args: <seam-reference> <check-name>. The seam reference is passed as given
# (absolute or relative) so a relative source resolves against the probe's cwd,
# which is what a suite run from an arbitrary directory actually does.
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

# probe <cwd> <seam-ref> <check> — env overrides come from the caller's own env.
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
# The arm needs only a directory ONE level below the repo, so the seam is reached by
# the same `../tests/lib/...` spelling; skills/ is that, and a directory the payload
# itself ships, so a fresh clone has it.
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
# All three redirected at once — each class must land in its own doctored dir.
probe3() { BIONIC_HOOKS_DIR="$DOC/hooks" BIONIC_SKILLS_DIR="$DOC/skills" BIONIC_SCRIPTS_DIR="$DOC/root" \
             probe "$REPO" "$SEAM" "$1"; }
expect_eq "all three overrides together each bind to their own class" \
  "1 1 1" "$(probe3 mark-hooks) $(probe3 mark-skills) $(probe3 mark-scripts)"

section "Group 6: no suite resolves privately (spec AC-3, enumerated)"
# The seam is only a seam while it is the ONLY answer. A suite added later with a
# hardcoded offset opts out silently: it sources nothing, reds nothing, and goes
# blind the day an overridden root goes live (W5 cold install).
UNSEAMED=""
LEGACY_IDIOM=""
# hooks/ holds only the hook scripts and lib/ holds no suite, so the glob is
# tests/*.test.sh alone: an element kept for an empty directory, behind
# `[ -f ] || continue`, would hide a dead element forever rather than reporting it.
for f in "$REPO"/tests/*.test.sh; do
  [ -f "$f" ] || continue
  case "$f" in */seam-resolution.test.sh) continue ;; esac   # documented exemption, :46
  /usr/bin/grep -q 'resolve-roots\.sh' "$f" || UNSEAMED="$UNSEAMED ${f#$REPO/}"
  # The complementary negative: sourcing the seam does not by itself prove a
  # suite stopped computing its OWN offset alongside it (a partial conversion —
  # the more likely drift shape than a total opt-out, given S2 converted 29
  # sites). Neither pre-seam idiom may appear anywhere in this glob; the two
  # documented exemptions (tests/lib/resolve-roots.sh itself, which the glob
  # never reaches, and this suite's own REPO line at :48, which uses `pwd -P`
  # rather than the legacy `pwd`) are excluded from the match by construction,
  # not by a case-arm here.
  if /usr/bin/grep -qF '$(cd "$(dirname "$0")" && pwd)' "$f" || \
     /usr/bin/grep -qF '$(cd "$(dirname "$0")/.." && pwd)' "$f"; then
    LEGACY_IDIOM="$LEGACY_IDIOM ${f#$REPO/}"
  fi
done
expect_eq "every suite sources the path-resolution seam" "" "$UNSEAMED"
expect_eq "no suite keeps a private legacy offset alongside the seam" "" "$LEGACY_IDIOM"

finish
