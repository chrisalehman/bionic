#!/bin/bash
# DETECT PROBES.
#
# Two read-only probes of payload/scripts/lib/detect.sh: `detect_plugin_load_state <plugin-id>` (is the CLI actually
# loading this plugin) and `detect_plugin_duplicates` (two catalogs, one bare name).
#
# FIXTURE FIDELITY: the CLI prints a BLOCK per plugin, the report a one-line reflow, and both families are parsed.
# tests/fixtures/plugin-list-healthy.txt is MEASURED, VERBATIM `claude plugin list` bytes (unrelated blocks removed);
# plugin-list-dep-broken.txt is RECONSTRUCTED from it, carrying the failed status and Error line verbatim (no live
# dependency-broken machine exists to capture), so only the indentation of the Error line is inferred and the parser
# is indent-agnostic; the f12 pair is the report's quoted rendering, kept because it may equally be an older CLI's
# output. The trailing `…` on the Error line is the report's own elision and is kept.
#
# HERMETIC: no network, no `claude` CLI, no live ~/.claude. The listing command is reached only through
# BIONIC_PLUGIN_LIST_CMD and the registry through BIONIC_INSTALLED_PLUGINS_FILE, and PATH is REPLACED so a real
# `claude` cannot be hit. Every state is asserted with its opposite beside it.
# Usage: bash tests/detect-probes.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
DETECT_SH="${REPO}/payload/scripts/lib/detect.sh"
FIX_DIR="${REPO}/tests/fixtures"
FIX_HEALTHY="${FIX_DIR}/plugin-list-healthy.txt"
FIX_BROKEN="${FIX_DIR}/plugin-list-dep-broken.txt"
FIX_F12_HEALTHY="${FIX_DIR}/plugin-list-f12-healthy.txt"
FIX_F12_BROKEN="${FIX_DIR}/plugin-list-f12-dep-broken.txt"
FIX_DUP="${FIX_DIR}/installed-plugins-dup.json"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/home"

# PATH is REPLACED (never prefixed), so the real `claude` is unreachable.
BASE_BIN="$TMP/base-bin"
mkdir -p "$BASE_BIN"
for real in bash sh env cat grep sed awk mkdir rm cp mv chmod ls tr head tail sort uniq wc jq; do
  p="$(command -v "$real" 2>/dev/null)" && ln -sf "$p" "${BASE_BIN}/${real}" 2>/dev/null
done
# The same bin dir minus jq, built by deleting one link, so the two lanes cannot drift.
NOJQ_BIN="$TMP/nojq-bin"
mkdir -p "$NOJQ_BIN"
for f in "$BASE_BIN"/*; do ln -sf "$(readlink "$f")" "${NOJQ_BIN}/${f##*/}" 2>/dev/null; done
rm -f "${NOJQ_BIN}/jq"

# probe_run <env-assignments...> -- <function> [args]: one library function, fresh bash, controlled environment;
# R_PATH overrides PATH. `${envs[@]+"${envs[@]}"}`, never a bare `"${envs[@]}"`: under `set -u` bash 3.2 treats an
# EMPTY array's expansion as unbound.
probe_run() {
  local -a envs=()
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do envs+=("$1"); shift; done
  shift  # drop --
  env -i \
    HOME="$TMP/home" \
    PATH="${R_PATH:-$BASE_BIN}" \
    ${envs[@]+"${envs[@]}"} \
    bash -c '. "$1"; shift; "$@"' _ "$DETECT_SH" "$@" 2>/dev/null
}

# Same, but keeps the exit status in P_ST and stderr in P_ERR.
probe_run_st() {
  local -a envs=()
  while [ $# -gt 0 ] && [ "$1" != "--" ]; do envs+=("$1"); shift; done
  shift
  P_OUT=$(env -i HOME="$TMP/home" PATH="${R_PATH:-$BASE_BIN}" ${envs[@]+"${envs[@]}"} \
    bash -c '. "$1"; shift; "$@"' _ "$DETECT_SH" "$@" 2>"$TMP/probe.err")
  P_ST=$?
  P_ERR=$(cat "$TMP/probe.err")
}

section "Group 2: detect_plugin_load_state — the four states"
#
# The contract: load-state=<loaded|failed|absent|unknown> error=<verbatim Error: text or ->; `unknown` additionally
# carries `cause=` after the first two fields.

expect_eq "healthy listing: bionic@bionic is loaded" \
  "load-state=loaded error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $FIX_HEALTHY" -- detect_plugin_load_state bionic@bionic)"

expect_eq "…and so is a dependency in the same listing (not a bionic-only parse)" \
  "load-state=loaded error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $FIX_HEALTHY" -- detect_plugin_load_state superpowers@bionic)"

# THE ROW THIS SUITE EXISTS FOR: installed, green, and loading nothing.

expect_eq "a plugin the listing does not name is absent, not unknown" \
  "load-state=absent error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $FIX_HEALTHY" -- detect_plugin_load_state nosuch@bionic)"

# Whole-token match: a longer id that CONTAINS a listed one is still absent.
expect_eq "'bionic@bionic-extras' is not 'bionic@bionic' (id matched whole, not by prefix)" \
  "load-state=absent error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $FIX_HEALTHY" -- detect_plugin_load_state bionic@bionic-extras)"

section "Group 2b: the same four states in the report's one-line rendering"
# A parser written against the one-line rendering alone would answer `absent` against the real CLI's block format, so
# both families are asserted.

expect_eq "one-line rendering: bionic@bionic is loaded" \
  "load-state=loaded error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $FIX_F12_HEALTHY" -- detect_plugin_load_state bionic@bionic)"


expect_eq "one-line rendering: a plugin it does not name is absent" \
  "load-state=absent error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $FIX_F12_HEALTHY" -- detect_plugin_load_state nosuch@bionic)"

# A listing with no `❯` glyph is still a listing.
sed 's/❯ //' "$FIX_F12_HEALTHY" > "$TMP/noglyph.txt"
expect_eq "a glyphless one-line listing is still read, not called garbage" \
  "load-state=loaded error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/noglyph.txt" -- detect_plugin_load_state bionic@bionic)"

section "Group 3: detect_plugin_load_state — every way of not knowing"
#
# Any unrecognized shape is `unknown`, NEVER `loaded`.

printf 'this is not a plugin listing\nneither is this\n' > "$TMP/garbage.txt"
GARBAGE="$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/garbage.txt" -- detect_plugin_load_state bionic@bionic)"
expect_match "garbage output is unknown, never loaded and never absent" \
  "load-state=unknown *" "$GARBAGE"
expect_match "…and names its cause" "*cause=*" "$GARBAGE"
expect_no_match "…and does not smuggle a status into the error field" "*error=-*cause=*loaded*" "$GARBAGE"

: > "$TMP/empty.txt"
expect_match "empty output is unknown (no listing was recognized), never absent" \
  "load-state=unknown *" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/empty.txt" -- detect_plugin_load_state bionic@bionic)"

expect_match "a listing command that does not exist is unknown" \
  "load-state=unknown *" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="no-such-command-at-all" -- detect_plugin_load_state bionic@bionic)"

expect_match "a listing command that exits non-zero is unknown" \
  "load-state=unknown *" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/no-such-file" -- detect_plugin_load_state bionic@bionic)"

expect_match "no plugin id at all is unknown, not a guess about bionic" \
  "load-state=unknown *" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $FIX_HEALTHY" -- detect_plugin_load_state)"

printf '  ❯ bionic@bionic  0.1.0  user  Status: ✽ reticulating\n' > "$TMP/oddstatus.txt"
expect_match "an unrecognized status word is unknown, never loaded" \
  "load-state=unknown *" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/oddstatus.txt" -- detect_plugin_load_state bionic@bionic)"

# Installed and switched off: not a failure, not loaded, so unknown.
printf '  ❯ bionic@bionic  0.1.0  user  Status: ✘ disabled\n' > "$TMP/disabled.txt"
DIS="$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/disabled.txt" -- detect_plugin_load_state bionic@bionic)"
expect_match "an installed-but-disabled plugin is unknown, never loaded" "load-state=unknown *" "$DIS"

# Named but statusless (truncated output) is not the same as enabled.
printf 'Installed plugins:\n\n  ❯ bionic@bionic\n    Version: 0.1.0\n' > "$TMP/nostatus.txt"
NOSTATUS="$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/nostatus.txt" -- detect_plugin_load_state bionic@bionic)"
expect_match "an entry with no Status line is unknown, never loaded" "load-state=unknown *" "$NOSTATUS"

# A neighbouring block's status must not be read as ours (block format).
{ printf 'Installed plugins:\n\n  ❯ bionic@bionic\n    Status: ✔ enabled\n\n'
  printf '  ❯ other@elsewhere\n    Status: ✘ failed to load\n'
  printf '    Error: Dependency "nope@nope" is not installed\n'; } > "$TMP/twoblocks.txt"
expect_eq "block format: a neighbour's failure is not ours" \
  "load-state=loaded error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/twoblocks.txt" -- detect_plugin_load_state bionic@bionic)"
expect_eq "block format: …and the neighbour keeps its own status and error" \
  'load-state=failed error=Dependency "nope@nope" is not installed' \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/twoblocks.txt" -- detect_plugin_load_state other@elsewhere)"

# `failed to load` with no Error: line beneath it — the state is still known.
printf '  ❯ bionic@bionic  0.1.0  user  Status: ✘ failed to load\n' > "$TMP/failed-bare.txt"
expect_eq "a failure with no Error line beneath it still reports failed, error=-" \
  "load-state=failed error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/failed-bare.txt" -- detect_plugin_load_state bionic@bionic)"

# An Error line belonging to the NEXT plugin must not be attributed to ours.
{ printf '  ❯ bionic@bionic  0.1.0  user  Status: ✔ enabled\n'
  printf '  ❯ other@elsewhere  1.0.0  user  Status: ✘ failed to load\n'
  printf '    Error: Dependency "nope@nope" is not installed\n'; } > "$TMP/twoplugins.txt"
expect_eq "another plugin's Error line is not attributed to ours" \
  "load-state=loaded error=-" \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/twoplugins.txt" -- detect_plugin_load_state bionic@bionic)"
expect_match "…and the neighbour keeps its own error" \
  'load-state=failed error=Dependency "nope@nope" is not installed' \
  "$(probe_run BIONIC_PLUGIN_LIST_CMD="cat $TMP/twoplugins.txt" -- detect_plugin_load_state other@elsewhere)"

# The seam itself: unstubbed on a PATH with no `claude`, the default is unreachable, so unknown.
expect_match "with no seam set and no claude on PATH, the default is unknown (hermetic proof)" \
  "load-state=unknown *" \
  "$(probe_run -- detect_plugin_load_state bionic@bionic)"
expect_true "detect.sh names 'claude plugin list' as the seam's default" \
  /usr/bin/grep -q 'BIONIC_PLUGIN_LIST_CMD-claude plugin list' "$DETECT_SH"

# An explicitly-empty seam is honoured as empty: `${VAR:-d}` would fall back to the default and reach the real CLI;
# `${VAR-d}` keeps it empty.
EMPTY_SEAM="$(probe_run BIONIC_PLUGIN_LIST_CMD="" -- detect_plugin_load_state bionic@bionic)"
expect_match "an explicitly-empty seam reaches the empty-command guard" \
  "load-state=unknown *" "$EMPTY_SEAM"
# An empty seam must not fall back to the real listing.
expect_no_match "…and never falls back to the shipped default command" \
  "*claude plugin list*" "$EMPTY_SEAM"

section "Group 4: detect_plugin_load_state exits 0 and writes nothing"
# Fact functions REPORT: callers parse fields and never branch on the exit code.

for arm in "$FIX_HEALTHY" "$FIX_BROKEN" "$TMP/garbage.txt"; do
  probe_run_st BIONIC_PLUGIN_LIST_CMD="cat $arm" -- detect_plugin_load_state bionic@bionic
  expect_eq "exit 0 even for ${arm##*/}" "0" "$P_ST"
done
probe_run_st BIONIC_PLUGIN_LIST_CMD="no-such-command-at-all" -- detect_plugin_load_state bionic@bionic
expect_eq "exit 0 even when the listing command is missing" "0" "$P_ST"
expect_eq "…and says nothing on stderr (doctor renders this in a table cell)" "" "$P_ERR"

section "Group 5: detect_plugin_duplicates — bare-name collisions across catalogs"
#
# Bare-name collision = two registry keys whose split("@")[0] match; the loser in `fix=` is the non-@bionic copy, and
# with no @bionic side the fix names both ids.

DUP_OUT="$(probe_run BIONIC_INSTALLED_PLUGINS_FILE="$FIX_DUP" -- detect_plugin_duplicates)"
expect_eq "the planted registry yields exactly two duplicate rows" \
  "2" "$(printf '%s\n' "$DUP_OUT" | /usr/bin/grep -c '^dup=')"
expect_eq "bionic's own duplicate names the foreign copy as the loser" \
  "dup=bionic ids=bionic@bionic,bionic@claude-plugins-official fix=claude plugin uninstall bionic@claude-plugins-official" \
  "$(printf '%s\n' "$DUP_OUT" | /usr/bin/grep '^dup=bionic ')"
expect_eq "superpowers' duplicate names the foreign copy as the loser" \
  "dup=superpowers ids=superpowers@bionic,superpowers@claude-plugins-official fix=claude plugin uninstall superpowers@claude-plugins-official" \
  "$(printf '%s\n' "$DUP_OUT" | /usr/bin/grep '^dup=superpowers ')"
expect_no_match "the non-colliding row in the same file is silent" "*agent-skills*" "$DUP_OUT"

# NO @bionic SIDE: bionic has no standing to pick a winner, so it does not.
NEUTRAL="$TMP/neutral.json"
cat > "$NEUTRAL" <<'JSON'
{ "version": 2, "plugins": {
  "foo@alpha": [ { "scope": "user", "installPath": "/tmp/a", "version": "1.0.0" } ],
  "foo@beta":  [ { "scope": "user", "installPath": "/tmp/b", "version": "2.0.0" } ] } }
JSON

section "Group 6: detect_plugin_duplicates — the negative arms"

CLEAN="$TMP/clean.json"
cat > "$CLEAN" <<'JSON'
{ "version": 2, "plugins": {
  "agent-skills@bionic": [ { "scope": "user", "installPath": "/tmp/as", "version": "0.6.7" } ],
  "bionic@bionic":       [ { "scope": "user", "installPath": "/tmp/b",  "version": "0.1.0" } ],
  "superpowers@bionic":  [ { "scope": "user", "installPath": "/tmp/sp", "version": "6.3.0" } ] } }
JSON
probe_run_st BIONIC_INSTALLED_PLUGINS_FILE="$CLEAN" -- detect_plugin_duplicates
expect_eq "a registry with no collision prints nothing at all" "" "$P_OUT"
expect_eq "…and exits 0" "0" "$P_ST"
expect_eq "…and says nothing on stderr" "" "$P_ERR"

probe_run_st BIONIC_INSTALLED_PLUGINS_FILE="$TMP/no-such-registry.json" -- detect_plugin_duplicates
expect_eq "no registry file means nothing is installed, so no duplicates" "" "$P_OUT"
expect_eq "…and exits 0" "0" "$P_ST"

# Present and unparseable is NOT the same as absent: it supports no claim.
printf '%s' '{"plugins": {' > "$TMP/malformed.json"
MAL="$(probe_run BIONIC_INSTALLED_PLUGINS_FILE="$TMP/malformed.json" -- detect_plugin_duplicates)"
expect_match "an unparseable registry is unknown, never a clean bill of health" \
  "dup=unknown ids=- fix=- cause=*" "$MAL"

# No jq: the registry cannot be read honestly, so it is not read.
NOJQ="$(R_PATH="$NOJQ_BIN" probe_run BIONIC_INSTALLED_PLUGINS_FILE="$FIX_DUP" -- detect_plugin_duplicates)"
expect_match "without jq the answer is unknown, not silence" "dup=unknown ids=- fix=- cause=*" "$NOJQ"

CH_DIR="$TMP/ch-dup"; mkdir -p "$CH_DIR/plugins"
cp "$FIX_DUP" "$CH_DIR/plugins/installed_plugins.json"
expect_match "BIONIC_CLAUDE_HOME reaches the same registry (the shared chain)" \
  "*dup=bionic ids=bionic@bionic,bionic@claude-plugins-official*" \
  "$(probe_run BIONIC_CLAUDE_HOME="$CH_DIR" -- detect_plugin_duplicates)"
expect_match "CLAUDE_CONFIG_DIR is honoured when BIONIC_CLAUDE_HOME is not set" \
  "*dup=superpowers *" \
  "$(probe_run CLAUDE_CONFIG_DIR="$CH_DIR" -- detect_plugin_duplicates)"

section "Group 6b: detect_plugin_duplicates is BOUNDED, by the same runner (A-6.6 (b))"
#
# The load-state probe is bounded by `detect_bounded`; this probe's `jq` read can stall on a mount too, so a timeout
# must render as the `dup=unknown … cause=` line, not silence (which claims "no duplicates").

SLOWJQ_BIN="$TMP/slowjq-bin"
mkdir -p "$SLOWJQ_BIN"
for f in "$BASE_BIN"/*; do ln -sf "$(readlink "$f")" "${SLOWJQ_BIN}/${f##*/}" 2>/dev/null; done
# `sleep` is what the bound polls with; without it `detect_bounded` degrades to an unbounded `wait`.
SLEEP_REAL="$(command -v sleep 2>/dev/null)"
[ -n "$SLEEP_REAL" ] && ln -sf "$SLEEP_REAL" "${SLOWJQ_BIN}/sleep"

# A jq that stalls on the duplicates program only; every other jq call is the real one.
JQ_REAL="$(command -v jq 2>/dev/null)"
rm -f "${SLOWJQ_BIN}/jq"
cat > "${SLOWJQ_BIN}/jq" <<STUB
#!/bin/bash
case "\$*" in
  *'group_by(split("@")[0])'*) /bin/sleep 45; echo "too late"; exit 0 ;;
  *) exec "${JQ_REAL}" "\$@" ;;
esac
STUB
chmod +x "${SLOWJQ_BIN}/jq"

DUP_START="$(date +%s)"
R_PATH="$SLOWJQ_BIN" probe_run_st BIONIC_DOCTOR_PROBE_SECONDS=2 \
  BIONIC_INSTALLED_PLUGINS_FILE="$FIX_DUP" -- detect_plugin_duplicates
DUP_ELAPSED=$(( $(date +%s) - DUP_START ))
unset R_PATH

expect_true "a stalled registry read does not wedge the caller: it returns inside 10s" \
  bash -c '[ "$1" -le 10 ]' _ "$DUP_ELAPSED"
expect_match "…and the answer is unknown, carrying its cause" \
  "dup=unknown ids=- fix=- cause=*" "$P_OUT"
expect_eq "…and exits 0, like every other lane of this probe" "0" "$P_ST"
# A probe cut off mid-parse hands back none of the fixture's two real collisions.
expect_eq "…and reports no duplicate it did not finish reading" "1" \
  "$(printf '%s\n' "$P_OUT" | /usr/bin/grep -c .)"
expect_no_match "…specifically not the collision the fixture holds" "*dup=bionic *" "$P_OUT"
echo "      (bounded duplicates arm: elapsed=${DUP_ELAPSED}s, bound=2s, probe sleeps 45s)"

expect_true "the duplicates probe reaches the shared bound rather than carrying its own" \
  /usr/bin/grep -q 'detect_bounded "$(detect_probe_seconds)" _detect_plugin_duplicates_probe' \
  "$DETECT_SH"

expect_match "with a jq that answers, the duplicate is still found" \
  "*dup=bionic ids=bionic@bionic,bionic@claude-plugins-official*" \
  "$(probe_run BIONIC_INSTALLED_PLUGINS_FILE="$FIX_DUP" -- detect_plugin_duplicates)"

section "Group 6c: detect_marketplace_source_path — keyed on the installed name, not the literal 'bionic' (W4 4/4, D1)"
#
# Which tree the CLI loads the plugin from: a directory feed's `source.path` or a git feed's `source.repo`, passed
# through raw (the checkout comparison is doctor.sh's). Absent, unparseable, no entry, or no jq: empty stdout and exit
# 1. Never a fixture keyed literally "bionic": `_detect_marketplace_name` resolves the name from
# installed_plugins.json's `bionic@<name>` key, so every positive arm registers under a non-"bionic" name built at
# run time.

FORK_NAME="bionic-fork"
FORK_MP="$TMP/mp-source-fork-known.json"
FORK_REG="$TMP/mp-source-fork-installed.json"
FORK_SRC_PATH="$TMP/fork-src-tree"
mkdir -p "$FORK_SRC_PATH"

jq -n --arg name "$FORK_NAME" --arg p "$FORK_SRC_PATH" \
  '{($name): {source: {source: "directory", path: $p}}}' > "$FORK_MP"
jq -n --arg name "$FORK_NAME" \
  '{plugins: {("bionic@" + $name): [{installPath: "/nowhere", gitCommitSha: "deadbeef"}]}}' \
  > "$FORK_REG"

expect_eq "the fork fixture's directory-source path comes back verbatim" \
  "$FORK_SRC_PATH" \
  "$(probe_run BIONIC_INSTALLED_PLUGINS_FILE="$FORK_REG" BIONIC_KNOWN_MARKETPLACES_FILE="$FORK_MP" -- detect_marketplace_source_path)"

probe_run_st BIONIC_INSTALLED_PLUGINS_FILE="$FORK_REG" BIONIC_KNOWN_MARKETPLACES_FILE="$FORK_MP" -- detect_marketplace_source_path
expect_eq "…and exits 0 when registered" "0" "$P_ST"

# A git-source entry has no `path` at all — `source.repo` is what comes back.
GIT_MP="$TMP/mp-source-git-known.json"
jq -n --arg name "$FORK_NAME" \
  '{($name): {source: {source: "github", repo: "example/bionic"}}}' > "$GIT_MP"
expect_eq "a git feed with no path hands back the repo slug instead" \
  "example/bionic" \
  "$(probe_run BIONIC_INSTALLED_PLUGINS_FILE="$FORK_REG" BIONIC_KNOWN_MARKETPLACES_FILE="$GIT_MP" -- detect_marketplace_source_path)"

# UNREGISTERED, every way that can be true: absent file, no matching entry, no jq.
probe_run_st BIONIC_INSTALLED_PLUGINS_FILE="$FORK_REG" BIONIC_KNOWN_MARKETPLACES_FILE="$TMP/no-such-mp-registry.json" -- detect_marketplace_source_path
expect_eq "an absent registry is unregistered: empty stdout" "" "$P_OUT"
expect_eq "…and exit 1" "1" "$P_ST"

NO_MATCH_MP="$TMP/mp-source-no-match-known.json"
jq -n '{"claude-plugins-official": {source: {source: "github", repo: "anthropics/x"}}}' > "$NO_MATCH_MP"
probe_run_st BIONIC_INSTALLED_PLUGINS_FILE="$FORK_REG" BIONIC_KNOWN_MARKETPLACES_FILE="$NO_MATCH_MP" -- detect_marketplace_source_path
expect_eq "a registry present but naming no entry for the resolved name is unregistered too" "" "$P_OUT"
expect_eq "…and exit 1" "1" "$P_ST"

R_PATH="$NOJQ_BIN" probe_run_st BIONIC_INSTALLED_PLUGINS_FILE="$FORK_REG" BIONIC_KNOWN_MARKETPLACES_FILE="$FORK_MP" -- detect_marketplace_source_path
expect_eq "without jq the registry cannot be read honestly, so it is not read" "" "$P_OUT"
expect_eq "…and exit 1, never a guessed path" "1" "$P_ST"

CH_DIR_MP="$TMP/ch-mp-source"; mkdir -p "$CH_DIR_MP/plugins"
cp "$FORK_MP" "$CH_DIR_MP/plugins/known_marketplaces.json"
cp "$FORK_REG" "$CH_DIR_MP/plugins/installed_plugins.json"
expect_eq "BIONIC_CLAUDE_HOME reaches the same registry (the shared chain)" \
  "$FORK_SRC_PATH" \
  "$(probe_run BIONIC_CLAUDE_HOME="$CH_DIR_MP" -- detect_marketplace_source_path)"

# The discriminator, shown once and never asserted: a fixture keyed literally "bionic" passes on the fallback name,
# not on name resolution.
LITERAL_MP="$TMP/mp-source-literal-bionic-known.json"
jq -n --arg p "$FORK_SRC_PATH" '{bionic: {source: {source: "directory", path: $p}}}' > "$LITERAL_MP"
LITERAL_OUT="$(probe_run BIONIC_KNOWN_MARKETPLACES_FILE="$LITERAL_MP" -- detect_marketplace_source_path)"
echo "      (discriminator: a fixture keyed literally 'bionic' also returns '$LITERAL_OUT' —"
echo "       passing on the fallback name, not on name-resolution; the fork fixture above is"
echo "       what actually exercises _detect_marketplace_name's jq path)"

section "Group 6d: the bound's own noise, and the bound without a group (T22)"
#
# `detect_bounded` puts its probe in its own process group so a timeout can signal the GROUP and reach a grandchild.
# Where the kernel refuses the group, bash prints a 151-column `setpgid` diagnostic on the inherited stderr (which
# failed the doctor suites' 100-column rows), and the group kill silently degrades to leaving a grandchild running. A
# real refusal cannot be manufactured here, so the noise half is pinned structurally beside a behavioural pair, and
# the kill half on a stand-in: a job left in its caller's group.

T22_BIN="$TMP/t22-bin"
mkdir -p "$T22_BIN"
for f in "$BASE_BIN"/*; do ln -sf "$(readlink "$f")" "${T22_BIN}/${f##*/}" 2>/dev/null; done
# The bound polls with `sleep`, reads the job's group with `ps`, and the arms time themselves with `date`.
for _t22_extra in sleep ps date; do
  _t22_p="$(command -v "$_t22_extra" 2>/dev/null)" \
    && ln -sf "$_t22_p" "${T22_BIN}/${_t22_extra}" 2>/dev/null
done

t22_bounded() {  # <stderr-file> <seconds> <command...> — one hermetic detect_bounded call
  local errf="$1"; shift
  env -i HOME="$TMP/home" PATH="$T22_BIN" TMPDIR="$TMP" \
    bash -c '. "$1"; shift; detect_bounded "$@"' _ "$DETECT_SH" "$@" 2>"$errf"
}

T22_E1="$TMP/t22-probe.err"
T22_O1="$(t22_bounded "$T22_E1" 5 sh -c 'echo STDOUT_OK; echo PROBE_SAID_THIS >&2')"
expect_eq "a bounded probe's stdout is passed through unchanged" "STDOUT_OK" "$T22_O1"
expect_match "…and the probe's OWN stderr still reaches the caller" \
  "*PROBE_SAID_THIS*" "$(cat "$T22_E1")"

T22_E2="$TMP/t22-quiet.err"
t22_bounded "$T22_E2" 5 sh -c 'echo quiet' >/dev/null
expect_eq "…while a probe that says nothing leaves the caller's stderr empty: the fork adds none of its own" \
  "" "$(cat "$T22_E2")"

# The structural half: the fork runs inside a group whose own stderr is discarded, and the probe is handed the
# caller's real stderr explicitly; remove either and the arm above still passes where setpgid succeeds.
expect_true "the fork runs with its own stderr, so a shell job-control warning cannot reach the caller" \
  /usr/bin/grep -q '} 9>&2 2>/dev/null' "$DETECT_SH"
expect_true "…and the probe is handed the caller's stderr through fd 9 rather than losing it" \
  /usr/bin/grep -q '2>&9 9>&-' "$DETECT_SH"

cat > "$TMP/t22-kid.sh" <<'T22KID'
#!/bin/sh
# A job with a grandchild — the shape both real probes have (`brew` runs Ruby, `npm`
# runs node), and the shape a bound that signals only the child fails to stop.
sleep 40 &
echo $! > "$1"
wait
T22KID

cat > "$TMP/t22-nogroup.sh" <<'T22NG'
#!/bin/bash
# The refused-setpgid stand-in: a background job started WITHOUT `set -m`, which leaves
# it in its caller's process group — the same place a refusal leaves it.
. "$1" >/dev/null 2>&1 || { echo "source-failed"; exit 2; }
# NAMED BEFORE IT IS CALLED. An absent helper is a missing command, which bash reports
# on a stderr this driver discards and then walks straight past — the arm would then
# measure a 40-second `wait` and read as a pass. Say so instead, and let both arms fail.
command -v _detect_bound_kill >/dev/null 2>&1 || { echo "kill_helper=missing"; exit 3; }
gcfile="$2"; kidscript="$3"; rm -f "$gcfile"
sh "$kidscript" "$gcfile" </dev/null >/dev/null 2>&1 &
kid=$!
sleep 1
kid_pgid="$(ps -o pgid= -p "$kid" 2>/dev/null | tr -d ' ')"
gc="$(cat "$gcfile" 2>/dev/null)"
leader=no; [ "$kid_pgid" = "$kid" ] && leader=yes
_detect_bound_kill "$kid"
wait "$kid" 2>/dev/null
sleep 1
alive=no
if [ -n "$gc" ] && kill -0 "$gc" 2>/dev/null; then alive=yes; kill -TERM "$gc" 2>/dev/null; fi
echo "kid=$kid kid_pgid=$kid_pgid leader=$leader grandchild=$gc grandchild_alive=$alive"
T22NG

T22_NG="$(PATH="$T22_BIN:$PATH" bash "$TMP/t22-nogroup.sh" \
  "$DETECT_SH" "$TMP/t22-gc" "$TMP/t22-kid.sh" 2>/dev/null)"
expect_match "the stand-in really is the no-group state: the job does not lead a group of its own" \
  "*leader=no*" "$T22_NG"
expect_match "…and the bound reaps its grandchild there anyway, where the group signal alone reached nothing" \
  "*grandchild_alive=no*" "$T22_NG"
echo "      (no-group arm: $T22_NG)"

cat > "$TMP/t22-timeout.sh" <<'T22TO'
#!/bin/bash
. "$1" >/dev/null 2>&1 || { echo "source-failed"; exit 2; }
gcfile="$2"; kidscript="$3"; rm -f "$gcfile"
start="$(date +%s)"
detect_bounded 2 sh "$kidscript" "$gcfile" >/dev/null 2>/dev/null
rc=$?
elapsed=$(( $(date +%s) - start ))
gc="$(cat "$gcfile" 2>/dev/null)"
sleep 1
alive=no
if [ -n "$gc" ] && kill -0 "$gc" 2>/dev/null; then alive=yes; kill -TERM "$gc" 2>/dev/null; fi
echo "rc=$rc elapsed=${elapsed}s grandchild=$gc grandchild_alive=$alive"
T22TO

T22_TO="$(PATH="$T22_BIN:$PATH" bash "$TMP/t22-timeout.sh" \
  "$DETECT_SH" "$TMP/t22-gc2" "$TMP/t22-kid.sh" 2>/dev/null)"
expect_match "a probe that outruns its bound is cut off, and says so with 124" "*rc=124*" "$T22_TO"
expect_true "…inside the bound rather than at the probe's own pace" \
  bash -c 'case "$1" in *elapsed=[0-9]s*) exit 0 ;; *) exit 1 ;; esac' _ "$T22_TO"
expect_match "…and its grandchild is not left running on the machine afterwards" \
  "*grandchild_alive=no*" "$T22_TO"
echo "      (timeout arm: $T22_TO, bound=2s, probe sleeps 40s)"

section "Group 6d2: the bound lets go when the probe does (T38)"
#
# The poll slept a whole second before its first look, so a fast probe held its caller for a second. The rows pin the
# release and the half that must not move: the limit is still whole seconds and still kills. No tight bound (`date
# +%s`, a loaded machine): each row asserts a relation with room in it.

cat > "$TMP/t38-fast.sh" <<'T38FAST'
#!/bin/bash
. "$1" >/dev/null 2>&1 || { echo "source-failed"; exit 2; }
start="$(date +%s)"
outs=""
for _n in 1 2 3 4; do outs="$outs$(detect_bounded 5 sh -c 'echo FAST')"; done
elapsed=$(( $(date +%s) - start ))
echo "outs=$outs elapsed=$elapsed"
T38FAST

T38_FAST="$(PATH="$T22_BIN" bash "$TMP/t38-fast.sh" "$DETECT_SH" 2>/dev/null)"
T38_FAST_S="${T38_FAST##*elapsed=}"
expect_match "four instant probes in a row each answer" "outs=FASTFASTFASTFAST *" "$T38_FAST"
expect_true "…and together take under two seconds, not a second apiece" \
  bash -c '[ -n "$1" ] && [ "$1" -le 2 ]' _ "$T38_FAST_S"
echo "      (fast arm: $T38_FAST, four probes, each bound 5s)"

T38_RC_OUT="$(t22_bounded "$TMP/t38-rc.err" 5 sh -c 'echo SAID_IT; exit 7')"
T38_RC=$?
expect_eq "an instant probe's output is passed through unchanged" "SAID_IT" "$T38_RC_OUT"
expect_eq "…and its own exit code is the bound's exit code" "7" "$T38_RC"

# The limit is still whole seconds: one second under a three-second bound finishes.
T38_LATE_OUT="$(t22_bounded "$TMP/t38-late.err" 3 sh -c 'sleep 1; echo LATE_OK')"
T38_LATE=$?
expect_eq "a probe that takes a second under a three-second bound is not cut off early" \
  "LATE_OK" "$T38_LATE_OUT"
expect_eq "…and exits with its own code, not 124" "0" "$T38_LATE"

cat > "$TMP/t38-hung.sh" <<'T38HUNG'
#!/bin/bash
. "$1" >/dev/null 2>&1 || { echo "source-failed"; exit 2; }
start="$(date +%s)"
out="$(detect_bounded 2 sh -c 'echo PARTIAL; sleep 40')"
rc=$?
elapsed=$(( $(date +%s) - start ))
echo "rc=$rc out=$out elapsed=$elapsed"
T38HUNG

T38_HUNG="$(PATH="$T22_BIN" bash "$TMP/t38-hung.sh" "$DETECT_SH" 2>/dev/null)"
T38_HUNG_S="${T38_HUNG##*elapsed=}"
expect_match "a hung probe is still cut off with 124, and what it said first is read" \
  "rc=124 out=PARTIAL *" "$T38_HUNG"
expect_true "…no sooner than its two-second limit and well inside ten" \
  bash -c '[ -n "$1" ] && [ "$1" -ge 2 ] && [ "$1" -le 9 ]' _ "$T38_HUNG_S"
echo "      (hung arm: $T38_HUNG, bound=2s, probe sleeps 40s)"


section "Group 6e: detect_auto_memory — the four states (wave-23 D5, AC-3.2, AC-3.3)"
#
# Two facts about one project: its settings files, where an `env` block can set CLAUDE_CODE_DISABLE_AUTO_MEMORY back
# to "0" over the user-scope "1", and the CLI's projects directory, where earlier memory files sit; driven in all four
# combinations. The slug is taken from the physical root, since the CLI names the directory from the resolved path and
# `mktemp -d` returns a symlinked `/var` path.
am_slug() { (cd "$1" && pwd -P) | sed 's/[^a-zA-Z0-9]/-/g'; }
am_fixture() {  # <name> <override: yes|no> <files: yes|no> -> sets AM_ROOT, AM_HOME
  AM_ROOT="$TMP/am-$1-root"; AM_HOME="$TMP/am-$1-home"
  mkdir -p "$AM_ROOT" "$AM_HOME"
  if [ "$2" = yes ]; then
    mkdir -p "$AM_ROOT/.claude"
    printf '{"env": {"CLAUDE_CODE_DISABLE_AUTO_MEMORY": "0"}}\n' > "$AM_ROOT/.claude/settings.json"
  fi
  if [ "$3" = yes ]; then
    mkdir -p "$AM_HOME/projects/$(am_slug "$AM_ROOT")/memory"
    printf 'index\n' > "$AM_HOME/projects/$(am_slug "$AM_ROOT")/memory/MEMORY.md"
    printf 'a fact\n' > "$AM_HOME/projects/$(am_slug "$AM_ROOT")/memory/some-fact.md"
  fi
}
am_probe() { probe_run BIONIC_CLAUDE_HOME="$AM_HOME" BIONIC_ROOT="$AM_ROOT" -- detect_auto_memory; }

am_fixture clean no no
expect_eq "clean: no override, no directory" \
  "env:auto-memory override=none dir=none files=0" "$(am_probe)"

am_fixture override yes no
expect_eq "override: the project settings.json carrying \"0\" is named, relative to the root" \
  "env:auto-memory override=.claude/settings.json dir=none files=0" "$(am_probe)"

am_fixture dir no yes
expect_eq "dir: the memory directory and its two files" \
  "env:auto-memory override=none dir=$AM_HOME/projects/$(am_slug "$AM_ROOT")/memory files=2" "$(am_probe)"

am_fixture both yes yes
expect_eq "both: the override and the directory on one line" \
  "env:auto-memory override=.claude/settings.json dir=$AM_HOME/projects/$(am_slug "$AM_ROOT")/memory files=2" "$(am_probe)"

# The local file outranks the shared one.
am_fixture local-wins yes no
printf '{"env": {"CLAUDE_CODE_DISABLE_AUTO_MEMORY": "1"}}\n' > "$AM_ROOT/.claude/settings.local.json"
expect_eq "a local \"1\" over a shared \"0\" is no override" \
  "env:auto-memory override=none dir=none files=0" "$(am_probe)"
am_fixture local-off no no
mkdir -p "$AM_ROOT/.claude"
printf '{"env": {"CLAUDE_CODE_DISABLE_AUTO_MEMORY": 0}}\n' > "$AM_ROOT/.claude/settings.local.json"
expect_eq "a local numeric 0 is an override, and the local file is the one named" \
  "env:auto-memory override=.claude/settings.local.json dir=none files=0" "$(am_probe)"

# The CLI lowercases and trims the value: "1", "true", "yes", "on" disable (no override); every other value turns
# memory back on.
am_value_case() {  # <label> <raw JSON value> <expected override field>
  am_fixture "val-$1" no no
  mkdir -p "$AM_ROOT/.claude"
  printf '{"env": {"CLAUDE_CODE_DISABLE_AUTO_MEMORY": %s}}\n' "$2" > "$AM_ROOT/.claude/settings.json"
  expect_eq "value $2: override=$3" \
    "env:auto-memory override=$3 dir=none files=0" "$(am_probe)"
}
am_value_case true  '"true"'  none
am_value_case TRUE  '"YES"'   none
am_value_case on    '"on"'    none
am_value_case pad   '" 1 "'   none
am_value_case zero  '"0"'     .claude/settings.json
am_value_case off   '"off"'   .claude/settings.json
am_value_case no    '"no"'    .claude/settings.json
am_value_case false '"false"' .claude/settings.json
am_value_case empty '""'      .claude/settings.json
am_value_case junk  '"maybe"' .claude/settings.json

# AN EMPTY DIRECTORY IS NAMED BUT COUNTS NOTHING, and the row reads files, not the directory.
am_fixture empty no no
mkdir -p "$AM_HOME/projects/$(am_slug "$AM_ROOT")/memory"
expect_eq "an empty memory directory: named, zero files" \
  "env:auto-memory override=none dir=$AM_HOME/projects/$(am_slug "$AM_ROOT")/memory files=0" "$(am_probe)"

# NO jq, A SETTINGS FILE PRESENT: the override cannot be read, and says so.
am_fixture nojq yes no
expect_eq "no jq: an unreadable override is unknown, never none" \
  "env:auto-memory override=unknown dir=none files=0" \
  "$(R_PATH="$NOJQ_BIN" probe_run BIONIC_CLAUDE_HOME="$AM_HOME" BIONIC_ROOT="$AM_ROOT" -- detect_auto_memory)"

# READ-ONLY: the probe over the fullest fixture changes nothing it read.
am_fixture ro yes yes
AM_RO_BEFORE="$(cd "$TMP" && ls -laR "am-ro-root" "am-ro-home" 2>/dev/null; cat "$AM_ROOT/.claude/settings.json")"
am_probe >/dev/null
AM_RO_AFTER="$(cd "$TMP" && ls -laR "am-ro-root" "am-ro-home" 2>/dev/null; cat "$AM_ROOT/.claude/settings.json")"
expect_eq "the probe wrote nothing under the root or the home" "$AM_RO_BEFORE" "$AM_RO_AFTER"

finish
