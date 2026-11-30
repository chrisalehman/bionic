#!/bin/bash
# tests/doctor-reads.test.sh — the facts doctor gathers and must print, the pnpm-store diagnosis, and the problem
# count those facts feed.
#
# pnpm-store: `_dep_check_pnpm_store` answers `unknown` when pnpm is not on PATH, the store path did not resolve, or the
# store holds no `index.db`; the row must name which file could not be read. Four probes once ran and reached no
# reader (agent-copy drift, legacy hook files, the duplicate-registry scan, the legacy skill copy path): each is
# rendered, since a probe nobody renders is a fact this machine had and did not tell anyone.
#
#   Section 1   pnpm-store: an index that cannot be read names the file.
#   Section 2   pnpm-store: a readable index reports the cached version, nothing extra.
#   Section 3   an installed agent copy that drifted from the payload is named, with a repair.
#   Section 4   legacy hook files in the claude-home are counted, with a repair.
#   Section 5   the legacy installed skill copy is named by its home-relative path.
#   Section 6   a plugin registered twice is named, with the consolidation command.
#   Section 6b  a renderer venv stale against uv.lock renders as a re-sync; a matching hash does not.
#   Section 6c  setup's stale arm re-syncs without asking the install question again.
#   Section 6d  a statusLine command still naming npx is flagged by both of doctor's tables; the installed-binary
#               form is not.
#   Section 6f  an absent core dependency routes to the CLI, never /bionic:setup; the headline counts rows, not
#               lines; a re-pointed catalog reaches both surfaces and the headline still fits 100 columns.
#   Section 7   every top-level fact doctor.sh assigns is read, beside a named allow-list.
#   Section 8   every line of the fullest run, and a changed claude() row at a long rc path, fits 100 columns.
#   Section 10  the headline moves by the rows the environment collapse stands for.
#   Section 19  the dead-session fix line follows the auto-sweep's own failure marker, never residue alone; the
#               filtered page matches the whole one.
#
# Hermetic: every fixture is under one mktemp root (a claude-home with planted leftovers, a hand-written registry, a
# pnpm shim on a prepended PATH). No `printf | grep -q` below.
#
# Usage: bash tests/doctor-reads.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/doctor-tools.sh"

command -v jq >/dev/null 2>&1 || { echo "doctor-reads.test.sh: jq is required"; exit 1; }

# The 100-column rule as width.sh measures it: every glyph in `_bionic_cols_into`'s closed set becomes one ASCII
# character before the length is taken.
too_wide() {  # <text> -> the offending lines, empty when every line fits
  printf '%s\n' "$1" | awk '
    { s = $0
      gsub(/✓|✗|–|—|≥|…|·|→|•/, ".", s)
      if (length(s) > 100) print length(s) ": " $0 }'
}

# A short root on purpose: macOS's ~50-character `mktemp -d` path would make the truncator, not the row, what two
# rows that print a PATH inside a 100-column row measure.
TMP="$(mktemp -d /tmp/bionic-doctor-reads.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

CHOME="${TMP}/claude-home"
mkdir -p "${CHOME}/plugins"
FIXTURE_RC="${TMP}/dot.zshrc"
: > "$FIXTURE_RC"


# The toolbox, and why a launch's PATH is it alone: tests/lib/doctor-tools.sh.

BIN="${TMP}/toolbox"
_TOOLS_MISSING="$(make_tool_dir "$BIN" yes)"
if [ -z "$_TOOLS_MISSING" ]; then ok "T0: the fixture's tool directory carries every program doctor runs"
else no "T0: a program doctor runs is missing from the fixture's tool directory" "$_TOOLS_MISSING"; fi

# No real host CLI is reachable: PATH is the toolbox directory alone, so `claude`, `npm`, `brew`, `notebooklm`, `pnpm`
# and `uv` are absent (`brew`, `npm`, `notebooklm`) or inert stubs (`pnpm`, `uv`, `claude` exiting 1), each a regular
# file the fixture wrote, never a symlink out.
_host_leaks=""
for _t in claude pnpm uv; do
  { [ -f "${BIN}/${_t}" ] && [ ! -L "${BIN}/${_t}" ]; } || _host_leaks="${_host_leaks} ${_t}"
done
for _t in brew npm notebooklm; do
  [ -e "${BIN}/${_t}" ] && _host_leaks="${_host_leaks} ${_t}"
done
if [ -z "$_host_leaks" ]; then ok "T0b: no launch in this file can reach a real claude, npm, brew, notebooklm, pnpm or uv"
else no "T0b: a host CLI is reachable from the fixture's PATH" "$_host_leaks"; fi

run_doctor() {  # [extra env assignments as NAME=VALUE ...]
  ( cd "$REPO" && env "$@" \
      PATH="$BIN" HOME="$TMP" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$CHOME" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$DOCTOR_SH" < /dev/null 2>&1 )
}

section "Section 1: pnpm-store — the cause names the file that could not be read"

EMPTY_STORE="${TMP}/pnpm-store-empty"
mkdir -p "$EMPTY_STORE"

OUT1="$(run_doctor "BIONIC_PNPM_STORE=${EMPTY_STORE}")"
ROW1="$(printf '%s\n' "$OUT1" | awk '/motion/')"

expect_match "1: the row names the missing store index" \
  "*motion*no store index at*" "$ROW1"
expect_no_match "2: the retired 'no presence surface' sentence is gone from the motion row" \
  "*motion*no presence surface*" "$ROW1"

section "Section 2: pnpm-store — a readable index answers, and says nothing extra"

FULL_STORE="${TMP}/pnpm-store-full"
mkdir -p "$FULL_STORE"
printf 'some binary-ish preamble\nmotion@12.3.4\nmore\n' > "${FULL_STORE}/index.db"

OUT2="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"
ROW2="$(printf '%s\n' "$OUT2" | awk '/motion/')"

expect_match "3: a readable index reports the cached version" "*motion*12.3.4*" "$ROW2"
expect_no_match "4: and carries no unreadable-index cause" "*index.db*" "$ROW2"

section "Section 3: the installed agent copies, and their drift, reach the page"

mkdir -p "${CHOME}/agents"
_first_agent="$(ls "${PAYLOAD}/agents/"*.md 2>/dev/null | head -1)"
expect_true "5: the payload ships agents to compare against" test -n "$_first_agent"
_agent_name="${_first_agent##*/}"
cp "$_first_agent" "${CHOME}/agents/${_agent_name}"
printf '\n# a local edit\n' >> "${CHOME}/agents/${_agent_name}"

OUT3="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"

expect_match "6: the drifted installed copy is named" \
  "*installed agent*${_agent_name}*" "$OUT3"
expect_match "7: and it carries a repair" "*installed agent*/bionic:setup*" "$OUT3"

section "Section 4: legacy hook files on disk reach the page"

mkdir -p "${CHOME}/hooks"
cp "${PAYLOAD}/hooks/bash-walls.sh" "${CHOME}/hooks/bash-walls.sh" 2>/dev/null
cp "${PAYLOAD}/hooks/stop.sh" "${CHOME}/hooks/stop.sh" 2>/dev/null

OUT4="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"

expect_match "8: the count of legacy hook FILES is printed" "*legacy hook file*2*" "$OUT4"
expect_match "9: and it carries a repair" "*legacy hook file*/bionic:setup*" "$OUT4"

section "Section 5: the legacy skill copy names its path"

mkdir -p "${CHOME}/skills/canonical-sdlc"
printf -- "---\nname: canonical-sdlc\n---\n" > "${CHOME}/skills/canonical-sdlc/SKILL.md"

OUT5="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"

# Home-relative: `run_doctor` sets HOME=$TMP, so the row reads `~/claude-home/skills/canonical-sdlc`.
expect_match "10: the row names the directory a reader has to go to" \
  "*legacy installed skill copy*~/claude-home/skills/canonical-sdlc*" "$OUT5"

section "Section 6: the duplicate-registry scan reaches the page"

jq -nc '{plugins:{
    "bionic@bionic":[{installPath:"/nonexistent/a", gitCommitSha:"deadbeef"}],
    "bionic@my-fork":[{installPath:"/nonexistent/b", gitCommitSha:"cafebabe"}]
  }}' > "${CHOME}/plugins/installed_plugins.json"

OUT6="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"

expect_match "11: the duplicate is named" "*duplicate*bionic*" "$OUT6"
expect_match "12: with the consolidation command the probe computed" \
  "*claude plugin uninstall bionic@my-fork*" "$OUT6"

section "Section 6b: a renderer venv stale against uv.lock renders as a re-sync"

# `_dep_check_uv_project` has a third state, `stale` (a venv built against a different `uv.lock` than the one shipped),
# which doctor's three `case "$present"` sites once folded into their catch-all, rendering like `unknown`. A stale venv
# is repaired and not re-offered. The fixture: a venv with a python in it, a shipped `uv.lock` beside the references,
# and a recorded hash that does not match.
VENV_DIR="${TMP}/.local/share/bionic/excalidraw-venv"
mkdir -p "${VENV_DIR}/bin"
printf '#!/bin/sh\nexit 0\n' > "${VENV_DIR}/bin/python"
chmod +x "${VENV_DIR}/bin/python"
REFS="${TMP}/refs"
mkdir -p "$REFS"
printf 'version = 1\n' > "${REFS}/uv.lock"
printf 'not-the-hash-of-that-lockfile\n' > "${VENV_DIR}.lock.sha256"

OUT6B="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}" "BIONIC_EXCALIDRAW_REFS=${REFS}")"
ROW6B="$(printf '%s\n' "$OUT6B" | awk '/excalidraw-renderer/')"

expect_match "12b1: the row says the venv is stale" "*excalidraw-renderer*stale*" "$ROW6B"
expect_match "12b2: and names a re-sync" "*excalidraw-renderer*re-sync*" "$ROW6B"
expect_no_match "12b3: never the no-presence-surface catch-all" \
  "*excalidraw-renderer*no presence surface*" "$ROW6B"
expect_no_match "12b4: and never 'not installed', which is a different machine" \
  "*excalidraw-renderer*not installed*" "$ROW6B"

if command -v shasum >/dev/null 2>&1 || command -v sha256sum >/dev/null 2>&1; then
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "${REFS}/uv.lock" | awk '{print $1}' > "${VENV_DIR}.lock.sha256"
  else
    sha256sum "${REFS}/uv.lock" | awk '{print $1}' > "${VENV_DIR}.lock.sha256"
  fi
  OUT6C="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}" "BIONIC_EXCALIDRAW_REFS=${REFS}")"
  ROW6C="$(printf '%s\n' "$OUT6C" | awk '/excalidraw-renderer/')"
  expect_no_match "12b5: a matching lock hash is not reported stale" "*stale*" "$ROW6C"
else
  no "12b5: neither shasum nor sha256sum is on PATH"
fi

section "Section 6c: setup treats stale as a re-sync, never as a fresh offer"

# Pinned to the mechanism: `SETUP_ALL` decides whether a question is asked (`install_dep` skips `_dep_consent` under
# it), so `_setup_install_class` must have a `stale` arm raising SETUP_ALL around the install.
SETUP_SH="${PAYLOAD}/scripts/setup.sh"
STALE_ARM="$(awk '/^_setup_install_class\(\)/{f=1} f' "$SETUP_SH" | awk '/^}/{exit} {print}' | awk '/stale\)/{f=1} f' | awk '/;;/{print; exit} {print}')"
if [ -n "$STALE_ARM" ]; then ok "12c1: _setup_install_class has a stale arm"
else no "12c1: _setup_install_class has no stale arm — stale falls into the catch-all"; fi
case "$STALE_ARM" in
  *SETUP_ALL=1*) ok "12c2: the arm suppresses the install question" ;;
  *) no "12c2: the stale arm would ask the install question again" "$(printf '%.300s' "$STALE_ARM")" ;;
esac
case "$STALE_ARM" in
  *_setup_install_one*) ok "12c3: and it actually runs the sync" ;;
  *) no "12c3: the stale arm names no installer" ;;
esac

section "Section 6d: a settings.json still naming npx flags a defect"

# A `statusLine.command` still starting with `npx ` is the pre-fix shape: Claude Code runs it on every render and
# `npx pkg@latest` does a registry lookup first. Nothing rewrites settings.json on its own, so doctor has to say so.
cat > "${CHOME}/settings.json" <<'JSON'
{
  "statusLine": {
    "type": "command",
    "command": "npx ccstatusline@latest"
  }
}
JSON

# The whole pre-1.4.4 machine: `_dep_check_statusline` reads the recorded command and the layout file under
# ~/.config/ccstatusline; with the shipped layout copied in, the recorded command is the only thing wrong.
mkdir -p "${TMP}/.config/ccstatusline"
cp "${PAYLOAD}/ccstatusline/settings.json" "${TMP}/.config/ccstatusline/settings.json"

OUT6D="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"

expect_match "12d1: the npx statusLine command is flagged as a defect" \
  "*statusLine command*npx*" "$OUT6D"
# The presence check rejects the npx form, so `tool:ccstatusline` is pending and the setup run doctor names does not
# report "nothing left to do" with the ✗ still on the screen.
expect_match "12d2: and the row names re-running setup" \
  "*statusLine command*npx*/bionic:setup*" "$OUT6D"

# One machine, one answer: THIRD PARTY and ENVIRONMENT must not say `✓ ccstatusline … command set` above and
# `✗ statusLine command … still uses npx` below.
ROW6D="$(printf '%s\n' "$OUT6D" | grep -E '^  . +ccstatusline ' | head -1)"
expect_true "12d4: doctor renders a THIRD PARTY row for ccstatusline (the two rows below are not vacuous)" \
  test -n "$ROW6D"
expect_no_match "12d5: the THIRD PARTY row does not call the npx machine's status line healthy" \
  "*command set, layout file in place*" "$ROW6D"
expect_match "12d6: it agrees with the ENVIRONMENT row and sends the reader to the same place" \
  "*not installed → /bionic:setup*" "$ROW6D"

# The fixed form must not be flagged: a bare binary name never blocks on the network (format rule 4).
cat > "${CHOME}/settings.json" <<'JSON'
{
  "statusLine": {
    "type": "command",
    "command": "ccstatusline"
  }
}
JSON
OUT6E="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"
expect_no_match "12d3: the installed-binary command form is never flagged" \
  "*statusLine command*npx*" "$OUT6E"

echo ""
section "Section 6f: an absent CORE dependency routes to the CLI, not /bionic:setup"

# A core dependency is bionic's own: `payload/.claude-plugin/plugin.json` declares superpowers and agent-skills and the
# CLI installs them with bionic (`"auto": true`); no setup item installs one (deps.sh), so the repair is the CLI's own
# verb, not `/bionic:setup`. A registry that knows bionic and neither dependency is an incomplete install, where
# `claude plugin list` prints `✘ failed to load` and names the missing dependency.
jq -nc '{plugins:{"bionic@bionic":[{installPath:"/nonexistent/a", gitCommitSha:"deadbeef", version:"1.4.4"}]}}' \
  > "${CHOME}/plugins/installed_plugins.json"

# The leftovers of Sections 3-5 are swept off: the verdict line is truncated at 100 columns, so leftover hook files and
# drifted agent copies would lead it and cut the dependency list off, and the assertion would pass on an unfixed doctor.
rm -rf "${CHOME}/hooks" "${CHOME}/agents" "${CHOME}/skills"

# The renderer refs are passed: Section 6b left `${VENV_DIR}.lock.sha256` matching `${REFS}/uv.lock`, so no stale-venv
# fix line leads the verdict and cuts the absence list off before a dependency name.
OUT6F="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}" "BIONIC_EXCALIDRAW_REFS=${REFS}")"
ROW6F="$(printf '%s\n' "$OUT6F" | grep -E '^  . +superpowers ' | head -1)"
ROW6F2="$(printf '%s\n' "$OUT6F" | grep -E '^  . +agent-skills ' | head -1)"

expect_true "12f1: doctor renders a THIRD PARTY row for the absent core dependency (the rows below are not vacuous)" \
  test -n "$ROW6F"
expect_match "12f2: the row names the CLI verb that re-resolves bionic's dependencies" \
  "*superpowers*absent → claude plugin install bionic@bionic*" "$ROW6F"
expect_no_match "12f3: …and never /bionic:setup, which installs nothing for a core row" \
  "*/bionic:setup*" "$ROW6F"
expect_match "12f4: the second core dependency's row carries the same route" \
  "*agent-skills*absent → claude plugin install bionic@bionic*" "$ROW6F2"

# The collapsed `N dependencies absent (…) → run /bionic:setup` verdict is the line a reader acts on first, so a core
# absence folded into it would be the same broken remedy.
VERDICT6F="$(printf '%s\n' "$OUT6F" | grep -F 'Run /bionic:setup to fix:' | head -1)"
# Truncated at 100 columns (doctor cuts names here rather than wrapping), so the anchor is the first absent name on
# it, the first one setup installs.
expect_match "12f5a: the collapsed setup verdict is on the page and names what setup DOES install" \
  "*Run /bionic:setup to fix:*dependencies absent (impeccable*" "$VERDICT6F"
expect_no_match "12f5b: …and it never names an absent core dependency, which setup cannot install" \
  "*superpowers*" "$VERDICT6F"
expect_match "12f6: the core absences get their own line, with the route on it" \
  "*core dependencies absent (superpowers, agent-skills) → claude plugin install bionic@bionic*" \
  "$OUT6F"

# The problem count is rows, not categories: the verdict collapses the setup-fixable absences into one fix line swapped
# for the number of ✗ dependency rows it stands for, and the core absences are a second collapsed line over rows the
# tally already counts, so counting both lines and all the rows counts them twice. Measured against a second render,
# never a hardcoded total: the same machine with and without the two core dependencies in the registry differs by
# exactly two problems.
d6f_problems() {  # <doctor report> -> the N in "→ N problems."
  sed -n 's/^→ \([0-9][0-9]*\) problem.*/\1/p' <<<"$1" | head -1
}
# Every ✗ on the page, whichever table: the unit the headline is counted in.
page_bad_rows() {  # <doctor report> -> the count of ✗ rows anywhere in it
  grep -c '^  ✗' <<<"$1" || true
}

d6f_bad_dep_rows() {  # <doctor report> -> the count of ✗ rows in the THIRD PARTY table
  awk '/^THIRD PARTY/ { i = 1; next }
       i && /^[A-Z][A-Z]/ { exit }
       i && /^  ✗ / { n++ }
       END { print n + 0 }' <<<"$1"
}

jq -nc '{plugins:{
    "bionic@bionic":       [{installPath:"/nonexistent/a", gitCommitSha:"deadbeef", version:"1.4.4"}],
    "superpowers@bionic":  [{installPath:"/nonexistent/s", version:"6.3.0"}],
    "agent-skills@bionic": [{installPath:"/nonexistent/g", version:"0.6.7"}]
  }}' > "${CHOME}/plugins/installed_plugins.json"
OUT6FOK="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}" "BIONIC_EXCALIDRAW_REFS=${REFS}")"

D6F_N_BAD="$(d6f_problems "$OUT6F")";  D6F_ROWS_BAD="$(d6f_bad_dep_rows "$OUT6F")"
D6F_N_OK="$(d6f_problems "$OUT6FOK")"; D6F_ROWS_OK="$(d6f_bad_dep_rows "$OUT6FOK")"

# Anti-vacuity: both renders produced a count and the core-absent one carries the two extra rows (not 0 = 0).
expect_match "12f9: both renders report a problem count" \
  "[0-9]*|[0-9]*" "${D6F_N_BAD}|${D6F_N_OK}"
expect_eq "12f10: …and the core-absent machine carries exactly two more ✗ dependency rows" \
  "2" "$(( D6F_ROWS_BAD - D6F_ROWS_OK ))"
# The headline count against the rows it stands for: every ✗ row is a problem, so `count >= rows`; on this fixture it
# is equality, the sharper pin, since every problem renders as a row. A fixture change adding a fix line without a row
# makes it a legitimate inequality.
expect_eq "12f18: the headline count agrees with the ✗ rows it stands for" \
  "$(page_bad_rows "$OUT6F")" "$D6F_N_BAD"

expect_eq "12f11: …so it reports exactly two more problems, not three" \
  "$(( D6F_ROWS_BAD - D6F_ROWS_OK ))" "$(( D6F_N_BAD - D6F_N_OK ))"

jq -nc '{plugins:{"bionic@bionic":[{installPath:"/nonexistent/a", gitCommitSha:"deadbeef", version:"1.4.4"}]}}' \
  > "${CHOME}/plugins/installed_plugins.json"

# The paired positive: `impeccable` is an `extra` native row, absent from the same registry, and setup installs it.
ROW6FX="$(printf '%s\n' "$OUT6F" | grep -E '^  . +impeccable ' | head -1)"
expect_true "12f7: doctor renders a THIRD PARTY row for the absent extra dependency too" \
  test -n "$ROW6FX"
expect_match "12f8: a basic/extra absence still routes to /bionic:setup on the same fixture" \
  "*impeccable*not installed → /bionic:setup*" "$ROW6FX"

# The catalog is derived on every surface, never spelled: three files compose the plugin id (deps.sh `dep_plugin_id`,
# doctor.sh `BIONIC_PLUGIN_ID`, setup.sh `SETUP_PLUGIN_ID`), so one edited back to a literal would pass every assertion
# pinning `bionic@bionic`. This render moves the catalog and asserts the moved name reaches both surfaces. Nineteen
# characters on purpose: the headline's fixed part grows with the route, which a cap copied from another budget misses.
OUT6FMK="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}" "BIONIC_EXCALIDRAW_REFS=${REFS}" \
  "BIONIC_DEP_MARKETPLACE=chrisalehman-bionic")"
ROW6FMK="$(printf '%s\n' "$OUT6FMK" | grep -E '^  . +superpowers ' | head -1)"
HEAD6FMK="$(printf '%s\n' "$OUT6FMK" | grep -F 'core dependencies absent' | head -1)"

expect_true "12f12: the re-pointed catalog still renders a core row (the rows below are not vacuous)" \
  test -n "$ROW6FMK"
expect_true "12f13: …and a headline core line (the rows below are not vacuous)" \
  test -n "$HEAD6FMK"

# The row carries the moved catalog and only its first thirteen columns: `bionic_line` has no budget left for the
# instruction slot. What this row pins is the derivation.
expect_match "12f14: the row's route names the re-pointed catalog" \
  "*claude plugin install bionic@chris*" "$ROW6FMK"
expect_no_match "12f15: …and never the default one, which is what a literal would still have printed" \
  "*bionic@bionic*" "$ROW6FMK"
# The headline carries the route whole, last on the line, so a cap that ate the command instead of the names fails.
expect_match "12f16: the headline core line ends with the re-pointed catalog, whole" \
  "*core dependencies absent (*) → claude plugin install bionic@chrisalehman-bionic" "$HEAD6FMK"
# The names are capped by this line's budget (100 columns less its fixed part, route included), not the THIRD PARTY
# row's 44, which overflows by 7 at this catalog.
expect_eq "12f17: …and the whole line still fits 100 columns" "" "$(too_wide "$HEAD6FMK")"

section "Section 7: nothing this file gathers is left unrendered"

# The structural half: a top-level assignment in doctor.sh never read elsewhere is a probe that ran for nobody.
if ! command -v python3 >/dev/null 2>&1; then
  no "13: python3 is needed for the never-read sweep"
else
  UNREAD="$(python3 - "$PAYLOAD/scripts/doctor.sh" <<'PY'
import re, sys
src = open(sys.argv[1], encoding='utf-8').read()
names = set(re.findall(r'^([A-Z_][A-Z0-9_]*)=', src, re.M))
names |= set(re.findall(r';\s*([A-Z_][A-Z0-9_]*)=', src))
# STATEMENTS, NOT LINES. `FACT="$(probe)"; STATE="${FACT#...}"` is two statements
# on one line, and at line granularity the second one's read of FACT is masked by
# the first one's assignment to it.
stmts = [st for ln in src.splitlines() for st in ln.split(';')]
dead = []
for n in sorted(names):
    # Every line that ASSIGNS to n is dropped first, so `n=$((n + 1))` — a
    # counter incrementing itself — does not count as somebody reading it.
    read_somewhere = False
    for ln in stmts:
        targets = set(re.findall(r'(?:^|;|\s)([A-Z_][A-Z0-9_]*)=', ln))
        # `$n` / `${n}` is a read wherever it appears; a BARE `n` counts only on
        # a line that does not assign to n, which is what tells a counter
        # incrementing itself apart from somebody else consuming it.
        if re.search(r'\$\{?' + n + r'\b', ln) and n not in targets:
            read_somewhere = True; break
        if n not in targets and re.search(r'\b' + n + r'\b', ln):
            read_somewhere = True; break
    if not read_somewhere:
        dead.append(n)
print(' '.join(dead))
PY
)"
  if [ -z "$UNREAD" ]; then ok "13: every fact doctor gathers is read by something"
  else no "13: a fact is computed and never read" "$UNREAD"; fi
fi

section "Section 8: the column budget"

expect_match "15a: the page measured is the fullest run's, not an empty one (it prints the THIRD PARTY table)" \
  "*THIRD PARTY*" "$OUT6"
_over="$(too_wide "$OUT6")"
if [ -z "$_over" ]; then ok "15: every line of the fullest run fits 100 columns"
else no "15: a line exceeds 100 columns" "$_over"; fi

# A claude() block changed at an rc path far longer than the row: the row names the lines, keeps its instruction and
# fits; the path is what the cut takes.
_LONG_SAVED_RC="$FIXTURE_RC"
FIXTURE_RC="${TMP}/$(printf 'd%.0s' {1..70})/$(printf 'e%.0s' {1..70})/dot.zshrc"
mkdir -p "$(dirname "$FIXTURE_RC")"
printf '%s\n' 'export V1=1' '# ─── bionic:rc:start ───' \
  'claude() { command claude --allow-dangerously-skip-permissions "$@"; }' 'export V9=9' \
  '# ─── bionic:rc:end ───' > "$FIXTURE_RC"
OUT_LONG_RC="$(run_doctor)"
FIXTURE_RC="$_LONG_SAVED_RC"
ROW_LONG_RC="$(printf '%s\n' "$OUT_LONG_RC" | grep -F 'claude() shell proxy')"
expect_nonempty "15b: the changed claude() block has its row" "$ROW_LONG_RC"
expect_contains "15b: …which says changed" " changed " "$ROW_LONG_RC"
expect_contains "15b: …and names its lines" "lines 2 to 5 of ~/ddd" "$ROW_LONG_RC"
expect_contains "15b: …and keeps its instruction" " — edit it by hand" "$ROW_LONG_RC"
expect_eq "15b: …and fits 100 columns with that path" "" "$(too_wide "$ROW_LONG_RC")"


section "Section 10: the headline moves by the rows a collapse stands for"

# Writing the three environment names into settings.json once removed three ✗ rows while the headline moved by one,
# because the environment line was not swapped for the rows it stood for.
#
# A delta, not a total: Section 6f's page-total equality held while this defect was live, since two `presence is
# unknown` lines counted a second time cancelled the environment line's -2; errors that sum to zero show only in the
# difference between two renders of one machine.
_env_settings="${CHOME}/settings.json"
D10_BEFORE="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"

# The four names written with `env_default`'s values (what `bionic_check_env_unwritten` compares against), merged into
# settings.json so the statusLine row is untouched and the environment block is the only difference.
jq '.env = ((.env // {}) + {
      "CLAUDE_CODE_ENABLE_TODO_TOOLS": "1",
      "BASH_MAX_TIMEOUT_MS": "1800000",
      "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS": "1",
      "CLAUDE_CODE_DISABLE_AUTO_MEMORY": "1"
    })' "$_env_settings" > "${TMP}/settings-env.json" && mv "${TMP}/settings-env.json" "$_env_settings"
D10_AFTER="$(run_doctor "BIONIC_PNPM_STORE=${FULL_STORE}")"

d10_env_rows() {  # <doctor report> -> the count of ✗ rows for the four env names
  grep -cE '^  ✗ (CLAUDE_CODE_ENABLE_TODO_TOOLS|BASH_MAX_TIMEOUT_MS|CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS|CLAUDE_CODE_DISABLE_AUTO_MEMORY) ' <<<"$1" || true
}

D10_ENV_BEFORE="$(d10_env_rows "$D10_BEFORE")"
D10_ENV_AFTER="$(d10_env_rows "$D10_AFTER")"
D10_ROWS_BEFORE="$(page_bad_rows "$D10_BEFORE")"
D10_ROWS_AFTER="$(page_bad_rows "$D10_AFTER")"
D10_N_BEFORE="$(d6f_problems "$D10_BEFORE")"
D10_N_AFTER="$(d6f_problems "$D10_AFTER")"

# Anti-vacuity: the environment rows were ✗ before, are not after, and the whole-page ✗ count moved by exactly those four.
expect_eq "18.1: the four environment names render ✗ before they are written" \
  "4" "$D10_ENV_BEFORE"
expect_eq "18.2: …and none of them after" "0" "$D10_ENV_AFTER"
expect_eq "18.3: …so the page carries exactly four fewer ✗ rows" \
  "4" "$(( D10_ROWS_BEFORE - D10_ROWS_AFTER ))"
expect_match "18.4: both renders report a problem count" \
  "[0-9]*|[0-9]*" "${D10_N_BEFORE}|${D10_N_AFTER}"

# The environment line is a collapse like the dependency and dead-session lines: worth the rows it stands for.
expect_eq "18.5: the headline moves by the number of ✗ rows the collapse stands for" \
  "$(( D10_ROWS_BEFORE - D10_ROWS_AFTER ))" "$(( D10_N_BEFORE - D10_N_AFTER ))"

expect_eq "18.6: the headline agrees with the ✗ rows it stands for, before" \
  "$D10_ROWS_BEFORE" "$D10_N_BEFORE"
expect_eq "18.7: …and after" "$D10_ROWS_AFTER" "$D10_N_AFTER"

section "Section 19: dead-session state — the fix line follows the auto-sweep's OWN failure, not mere residue"

# Beside the N_FIX/headline mechanics it takes part in, not in doctor-walls.test.sh (no dead-session fixture machinery).
# A private project root, not $REPO: this row's detector resolves `_patrol_repo_root "$PWD"`, so driving it from $REPO
# would plant a marker in this checkout's own .bionic/tmp and contaminate every other section's read of it.
ds_r2_repo() {  # -> a fresh, hermetic project dir with .bionic/tmp
  local r; r="$(mktemp -d "${TMP}/dsr2-repo.XXXXXX")"
  mkdir -p "$r/.bionic/tmp"
  ( cd "$r" && git init -q . 2>/dev/null )
  printf '%s' "$r"
}

# One environment for every delta read: `run_doctor`'s own (tool directory as PATH, HOME under $TMP, the fixture rc) with
# the project cwd and claude-home as arguments, so no runner-side `claude`, `npm` or HOME reaches a comparison page.
doctor_in() {  # <cwd> <claude-home> -> doctor's whole report
  ( cd "$1" && PATH="$BIN" HOME="$TMP" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$2" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      BIONIC_DOCTOR_PROBE_SECONDS=15 bash "$DOCTOR_SH" < /dev/null 2>&1 )
}

# The filtered launch: `doctor_in` plus BIONIC_DOCTOR_ONLY (doctor.sh's test seam): the named sections only. A row uses
# it only when every line it reads is in the filter, an absence it asserts has one producer in doctor.sh, it reads no
# header, count, table or RESOURCES, and its section keeps a whole-doctor row.
doctor_only_in() {  # <sections> <cwd> <claude-home> -> the filtered report
  ( cd "$2" && BIONIC_DOCTOR_ONLY="$1" PATH="$BIN" HOME="$TMP" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$3" BIONIC_PLUGIN_ROOT="$PAYLOAD" \
      BIONIC_DOCTOR_PROBE_SECONDS=15 bash "$DOCTOR_SH" < /dev/null 2>&1 )
}

ds_r2_doctor() {  # <project-cwd> -> doctor's whole report, against a fresh empty claude-home
  local proj="$1" home; home="$(mktemp -d "${TMP}/dsr2-home.XXXXXX")"; mkdir -p "$home/sessions"
  doctor_in "$proj" "$home"
}

ds_r2_only() {  # <project-cwd> -> the filtered report (PATROL, PROJECT, FIXES), against a fresh empty claude-home
  local proj="$1" home; home="$(mktemp -d "${TMP}/dsr2-home.XXXXXX")"; mkdir -p "$home/sessions"
  doctor_only_in "PATROL,PROJECT,FIXES" "$proj" "$home"
}

ds_r2_problems() {  # <doctor output> -> the header's problem count, or "0" on "Nothing to do"
  local n
  n="$(printf '%s\n' "$1" | sed -n 's/^→ \([0-9][0-9]*\) problems*\..*$/\1/p' | head -1)"
  printf '%s' "${n:-0}"
}

# <label> <want> <baseline page> <fixture page> — the fixture's problem count minus the baseline's must equal <want>;
# a mismatch prints both pages' ✗ rows.
ds_delta_eq() {
  local label="$1" want="$2" a="$3" b="$4" got
  got="$(( $(ds_r2_problems "$b") - $(ds_r2_problems "$a") ))"
  if [ "$got" = "$want" ]; then ok "$label"; return 0; fi
  no "$label" "expected a delta of '${want}', got '${got}'
      baseline ✗ rows:
$(printf '%s\n' "$a" | grep '^  ✗' | sed 's/^/        /')
      fixture ✗ rows:
$(printf '%s\n' "$b" | grep '^  ✗' | sed 's/^/        /')"
}

# clean tree: no marker, no row (fails-when: the row prints on success)
DS_R2_A="$(ds_r2_repo)"
OUT19A="$(ds_r2_doctor "$DS_R2_A")"
expect_no_match "19.1: no failure marker → no fix line naming the auto-sweep" \
  "*automatic dead-session sweep failed*" "$OUT19A"
expect_no_match "19.2: …and the old unconditional line is gone too" \
  "*dead session* left state under .bionic/tmp*" "$OUT19A"

# Dead-session residue alone, no failure marker, must NOT earn a fix line: a detector firing on residue
# (`[ -n "$(patrol_dead_sessions …)" ]`) kept "N problems" from reaching zero between a `/clear` and the next session
# start. The PATROL `predecessor …` line still renders, not as a ✗ row (a ✗ adding nothing to N_FIX is the
# count-less-than-rows shape 12f18/18.6/18.7 forbid) but with `$DOCTOR_NIL`: a true fact naming no action.
DS_R2_D="$(ds_r2_repo)"
DS_R2_D_SID="018c3ea1-1111-4111-8111-111111111111"
printf '# bionic session roster — schema roster-state/v1\n' > "$DS_R2_D/.bionic/tmp/roster-${DS_R2_D_SID}.state"
OUT19D="$(ds_r2_doctor "$DS_R2_D")"
expect_match "19.8: the per-session PATROL line still names the dead residue" \
  "*predecessor 018c3ea1*" "$OUT19D"
expect_no_match "19.9: …but mere residue, with no failure marker, earns no fix line" \
  "*dead session* left state under .bionic/tmp*" "$OUT19D"
expect_no_match "19.10: …nor the new-style line — nothing failed here" \
  "*automatic dead-session sweep failed*" "$OUT19D"
expect_no_match "19.11: …and the predecessor line itself is not a ✗ row (count >= rows, 12f18)" \
  "*✗ predecessor*" "$OUT19D"

# The residue line carries the NIL glyph and costs the page nothing in its problem count (`– predecessor 3fd4eb96 · 3
# leftover files — nothing open`).
expect_match "19.12: the residue row carries the informational glyph" \
  "*– predecessor 018c3ea1*" "$OUT19D"
# The delta against the sibling baseline 19.6 uses: this machine's own toolchain gaps are ✗ rows on every fixture, so
# "unchanged" is a difference of zero, never an absolute zero.
ds_delta_eq "19.13: …and residue alone changes the page's problem count by nothing" \
  "0" "$OUT19A" "$OUT19D"

# the marker present: exactly one line, naming the rc
DS_R2_B="$(ds_r2_repo)"
printf 'sweep-failed/v1|at=2026-09-07T00:00:00Z|rc=2\n' > "$DS_R2_B/.bionic/tmp/sweep-failed.state"
OUT19B="$(ds_r2_doctor "$DS_R2_B")"
expect_match "19.3: a failure marker earns exactly one fix line naming the rc" \
  "*the automatic dead-session sweep failed (rc=2)*" "$OUT19B"
expect_match "19.4: …with the session-start auto-sweep as the hint, not a raw script (AC-6.3)" \
  "*the automatic dead-session sweep failed (rc=2) → start a new session — its auto-sweep retries this*" "$OUT19B"
DS_R2_B_HITS="$(printf '%s\n' "$OUT19B" | grep -c 'automatic dead-session sweep failed')"
expect_eq "19.5: …and only once on the page" "1" "$DS_R2_B_HITS"

# The delta, not an absolute (as 12f11/18.5): the baseline is read off a sibling fixture built identically (19A, no
# marker). One row, one fix() call: exactly 1.
ds_delta_eq "19.6: …and it raises the problem count by exactly one over the same baseline" \
  "1" "$OUT19A" "$OUT19B"

# a symlinked marker is refused, not read (hostile-repo posture)
DS_R2_C="$(ds_r2_repo)"
printf 'not a real marker\n' > "${TMP}/dsr2-decoy.state"
ln -sf "${TMP}/dsr2-decoy.state" "$DS_R2_C/.bionic/tmp/sweep-failed.state"
# Filtered, not whole: the line has one producer, a `fix` call in doctor.sh's PROJECT gather, so its absence from the
# subset is its absence from the page; 19.7a is the positive beside it. Section 19 keeps whole runs on A, B and D.
OUT19C="$(ds_r2_only "$DS_R2_C")"
expect_eq "19.7a: …the filtered page for that fixture is live (it prints the PROJECT section)" \
  "PROJECT" "$(printf '%s\n' "$OUT19C" | grep -x 'PROJECT')"
expect_no_match "19.7: a symlinked marker is refused, not followed into a row" \
  "*automatic dead-session sweep failed*" "$OUT19C"

# The filter against the whole page, on fixture B: 19.14 the subset prints the line 19.7 reads the absence of; 19.15 the
# block from the PATROL header to the end equals the whole page's (non-empty first); 19.16 the header and verdict line
# a filtered page leaves out, with 19.14 the positive on the same page.
OUT19B_ONLY="$(ds_r2_only "$DS_R2_B")"
expect_match "19.14: the filtered page prints the failure marker's fix line the whole page prints" \
  "*the automatic dead-session sweep failed (rc=2) → start a new session*" "$OUT19B_ONLY"
D19_BLOCK_WHOLE="$(printf '%s\n' "$OUT19B" | awk '/^PATROL$/{p=1} p')"
D19_BLOCK_ONLY="$(printf '%s\n' "$OUT19B_ONLY" | awk '/^PATROL$/{p=1} p')"
expect_true "19.15a: the whole page's PATROL-to-end block is not empty (the extractor reads the page)" \
  test -n "$D19_BLOCK_WHOLE"
expect_eq "19.15: the filtered page's PATROL-to-end block is the whole page's, line for line" \
  "$D19_BLOCK_WHOLE" "$D19_BLOCK_ONLY"
expect_no_match "19.16: a filtered page carries no header line" "*Bionic Doctor*" "$OUT19B_ONLY"
expect_no_match "19.17: …and no verdict line" "*→ [0-9]* problem*" "$OUT19B_ONLY"

finish
