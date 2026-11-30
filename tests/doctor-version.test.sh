#!/bin/bash
# tests/doctor-version.test.sh — doctor.sh's installed-vs-latest version row
#
# Doctor's BIONIC NATIVE table carries a `version` row, answered per feed kind
# (payload/scripts/lib/detect.sh:detect_marketplace_feed_kind):
#   - git feed: the installed plugin.json against the marketplace's cached clone (known_marketplaces.json's
#     `installLocation`): current is one quiet ✓ line, lag names the repair command and earns a FIX_LINES_OTHER line.
#   - directory feed: the row reuses the registry-sha/reconverge machinery (detect_registry_sha_lag +
#     detect_reconverge_hint); a remote-latest compare is meaningless there.
#   - feed kind unknown: an honest `unknown` line, never a guessed verdict.
#
# Executed, not sourced, as doctor-patrol.test.sh, through detect.sh's seams (BIONIC_CLAUDE_HOME, BIONIC_PLUGIN_ROOT)
# over fixture registry files. detect_registry_sha_lag() compares the recorded gitCommitSha against `git rev-parse
# HEAD` of the caller's $PWD, so doctor runs from `(cd "$REPO" && ...)`.
#
# No `printf | grep -q` below (tests/assert-helper-race.test.sh): containment is bash `[[ == * ]]`.
#
# Usage: bash tests/doctor-version.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/doctor-tools.sh"

command -v jq >/dev/null 2>&1 || { echo "doctor-version.test.sh: jq is required"; exit 1; }
command -v git >/dev/null 2>&1 || { echo "doctor-version.test.sh: git is required"; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

expect_true "payload/scripts/doctor.sh exists" test -f "$DOCTOR_SH"

REAL_VERSION="$(jq -r '.version // empty' "${PAYLOAD}/.claude-plugin/plugin.json")"
expect_true "the real payload plugin.json carries a version" test -n "$REAL_VERSION"


make_registry_home() {  # -> claude-home dir on stdout
  local dir
  dir="$(mktemp -d -p "$TMP")"
  mkdir -p "$dir/plugins"
  printf '%s' "$dir"
}

write_known_marketplaces() {  # <claude-home> <source-json> <installLocation>
  jq -nc --argjson src "$2" --arg loc "$3" \
    '{bionic:{source:$src, installLocation:$loc, lastUpdated:"2026-08-27T00:00:00Z"}}' \
    > "$1/plugins/known_marketplaces.json"
}

write_empty_known_marketplaces() {  # <claude-home> — no bionic entry at all
  printf '{}' > "$1/plugins/known_marketplaces.json"
}

write_installed_plugins_sha() {  # <claude-home> <installPath> <gitCommitSha>
  jq -nc --arg path "$2" --arg sha "$3" \
    '{plugins:{"bionic@bionic":[{installPath:$path, gitCommitSha:$sha}]}}' \
    > "$1/plugins/installed_plugins.json"
}

# A git-feed marketplace's cached clone: `.claude-plugin/marketplace.json` naming bionic's source "./payload", plus
# the plugin.json it resolves to.
make_git_marketplace_clone() {  # <version> -> clone dir on stdout
  local version="$1" dir
  dir="$(mktemp -d -p "$TMP")"
  mkdir -p "$dir/.claude-plugin" "$dir/payload/.claude-plugin"
  jq -nc '{plugins:[{name:"bionic", source:"./payload"}]}' \
    > "$dir/.claude-plugin/marketplace.json"
  jq -nc --arg v "$version" '{name:"bionic", version:$v}' \
    > "$dir/payload/.claude-plugin/plugin.json"
  printf '%s' "$dir"
}


LONGSEG="$(printf 'segment-%.0s' $(seq 1 8))"

# The shell rc is a fixture, so the ENVIRONMENT row's width and proxy state do not depend on whose `$HOME/.zshrc` ran
# the suite: bionic's own block (read from the payload's env.sh) at a deliberately long path.
RC_PROXY_BODY="$(bash -c '. "$1"; rc_default claude-proxy' _ "${PAYLOAD}/scripts/lib/env.sh")"
FIXTURE_RC="${TMP}/${LONGSEG}/${LONGSEG}/dot.zshrc"
mkdir -p "$(dirname "$FIXTURE_RC")"
{
  echo '# ─── bionic:rc:start ───'
  printf '%s\n' "$RC_PROXY_BODY"
  echo '# ─── bionic:rc:end ───'
} > "$FIXTURE_RC"

# `cd "$REPO"` always, so REPO's HEAD matches what a run through tests/run.sh sees.

# The toolbox, and why a launch's PATH is it alone: tests/lib/doctor-tools.sh.

BIN="${TMP}/toolbox"
BIN_NO_CLAUDE="${TMP}/toolbox-no-claude"
_TOOLS_MISSING="$(make_tool_dir "$BIN" yes)$(make_tool_dir "$BIN_NO_CLAUDE" no)"
if [ -z "$_TOOLS_MISSING" ]; then ok "T0: the fixture's tool directory carries every program doctor runs"
else no "T0: a program doctor runs is missing from the fixture's tool directory" "$_TOOLS_MISSING"; fi
_T0B_FOUND=""
for _t0b in npm brew notebooklm; do
  [ -e "${BIN}/${_t0b}" ] && _T0B_FOUND="${_T0B_FOUND} ${_t0b}"
done
expect_eq "T0b: the fixture's tool directory carries no npm, brew or notebooklm" "" "$_T0B_FOUND"

# The page is stdout and stderr is kept aside: the budget arms measure "every line doctor PRINTS", and doctor writes to
# stderr only a usage refusal and a cannot-load fatal. A merged capture would count any diagnostic (bash's job-control
# message from the `set -m` in `detect_bounded`) as an over-budget line. stderr goes to $DOCTOR_ERR_FILE, the last
# drive's, so a dying doctor says why and the split is asserted (23b/23c).
DOCTOR_ERR_FILE="${TMP}/doctor.stderr"

# One program-start cost for every drive: the NATIVE table's `starts` row is timed afresh by each run, and §11's
# line-for-line comparison would read the minute it ran. The planted cost (lib/checks.sh's seam) is under every wall's limit.
export BIONIC_DOCTOR_START_MS=3

run_doctor() {  # <claude-home> [shell-rc] [extra doctor args...]
  local h="$1" rcfile="${2:-$FIXTURE_RC}"
  if [ $# -ge 2 ]; then shift 2; else shift $#; fi
  ( cd "$REPO" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$rcfile" \
      BIONIC_CLAUDE_HOME="$h" BIONIC_PLUGIN_ROOT="$PAYLOAD" BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$DOCTOR_SH" "$@" < /dev/null 2>"$DOCTOR_ERR_FILE" )
}

# BIONIC_DOCTOR_ONLY, doctor.sh's test seam: doctor gathers and prints only the sections named, skipping the dependency
# sweep. Every launch here runs with PATH replaced by the tool directory above, so none reaches the host's claude, npm,
# brew, notebooklm, pnpm or uv.
#
# A row may use it only if (1) every line it asserts on is in the filter: the NATIVE table, PATROL (the drift line),
# PROJECT or the fix lines; (2) a row asserting a line ABSENT reads one with a single producer in doctor.sh; (3) it
# does not read the header, the problem count, the verdict block, `plugin source:`, the other tables or RESOURCES;
# (4) its section keeps a whole run, since a defect at the entry point is seen only by the real page; (5) Section 11
# compares a filtered page with the whole page on one fixture.
run_doctor_only() {  # <sections> <claude-home> [cwd] — the filtered page; stderr kept in $DOCTOR_ERR_FILE
  ( cd "${3:-$REPO}" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" BIONIC_DOCTOR_ONLY="$1" \
      BIONIC_CLAUDE_HOME="$2" BIONIC_PLUGIN_ROOT="$PAYLOAD" BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$DOCTOR_SH" < /dev/null 2>"$DOCTOR_ERR_FILE" )
}

# The version row alone: the one line in BIONIC NATIVE beginning with a status glyph followed by "version". `[^ ]+`,
# not `.`: the glyph is three bytes and one column, and awk's `.` matches a character only under a UTF-8 locale.
version_row() {  # <full-output>
  printf '%s\n' "$1" | awk '/^  [^ ]+ version /'
}

native_block() {  # <output>
  printf '%s\n' "$1" | awk '/^BIONIC NATIVE/ { p = 1 } p && /^$/ { exit } p'
}

section "Section 1: git feed, installed == marketplace latest"

CLONE1="$(make_git_marketplace_clone "$REAL_VERSION")"
HOME1="$(make_registry_home)"
write_known_marketplaces "$HOME1" '{"source":"github","repo":"example/bionic"}' "$CLONE1"

OUT1="$(run_doctor "$HOME1")"
ROW1="$(version_row "$OUT1")"

expect_match "1: the row is a quiet checkmark" "*✓ version*${REAL_VERSION}*up to date*" "$ROW1"
expect_no_match "2: no update command rides the row when current" "*claude plugin update*" "$ROW1"
expect_no_match "3: no update-command verdict line prints when current" \
  "*claude plugin update bionic@bionic*" "$OUT1"

section "Section 2: git feed, installed lags the marketplace"

CLONE2="$(make_git_marketplace_clone "9.9.9")"
HOME2="$(make_registry_home)"
write_known_marketplaces "$HOME2" '{"source":"github","repo":"example/bionic"}' "$CLONE2"

OUT2="$(run_doctor "$HOME2")"
ROW2="$(version_row "$OUT2")"

expect_match "4: the row names installed and the exact update command" \
  "*✗ version*${REAL_VERSION}*9.9.9 available*claude plugin update bionic@bionic*" "$ROW2"
expect_match "5: the verdict area carries a matching fix line" \
  "*bionic ${REAL_VERSION} installed, 9.9.9 available*claude plugin update bionic@bionic*" "$OUT2"

section "Section 4: feed kind cannot be determined — honest unknown, never a guess"

HOME4="$(make_registry_home)"
write_empty_known_marketplaces "$HOME4"

OUT4="$(run_doctor "$HOME4")"
ROW4="$(version_row "$OUT4")"

expect_match "8: the degraded case reads unknown with a stated cause" \
  "*– version*unknown —*" "$ROW4"
expect_no_match "9: a degraded feed kind never claims current or lag" \
  "*up to date*" "$ROW4"
expect_no_match "10: a degraded feed kind never prints an update command" \
  "*claude plugin update*" "$ROW4"

section "Section 5: every line doctor prints fits the column budget"

# The directory-feed arm: a registry naming this checkout at its own head.
HOME3="$(make_registry_home)"
write_known_marketplaces "$HOME3" '{"source":"directory","path":"'"$REPO"'"}' "$REPO"
REPO_HEAD="$(git -C "$REPO" rev-parse HEAD)"
write_installed_plugins_sha "$HOME3" "$REPO" "$REPO_HEAD"
OUT3="$(run_doctor "$HOME3")"

# doctor.sh's format rules budget 100 columns per line (a wrapped line is one row turned into two); this is that wall,
# driving the four feed-kind arms plus the worst case below. `unknown — ${LATEST_CAUSE}` interpolates unbounded text.
# The ruler is the product's own `bionic_cols` (lib/width.sh), the function doctor truncates with; bytes would leave a gap.
# shellcheck source=/dev/null
. "${PAYLOAD}/scripts/lib/width.sh"

# One exemption, named: the half-uninstalled teardown line is a raw URL in a pipefail wrapper a person has to PASTE
# (132 columns), and eliding it would hand them a failing command. The arms prove it load-bearing: on a fixture that
# prints it, at least one over-budget line exists and every over-budget line is it.
REMOVE_CMD_LINE='*curl -fsSL *remove.sh | bash'"'"

over_budget_lines() {  # <text> -> every line wider than the budget
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    [ "$(bionic_cols "$line")" -gt "$BIONIC_LINE_WIDTH" ] && printf '%s\n' "$line"
  done <<< "$1"
  return 0
}

expect_all_lines_fit() {  # <label> <text>
  local label="$1" over line bad=""
  over="$(over_budget_lines "$2")"
  while IFS= read -r line || [ -n "$line" ]; do
    [ -n "$line" ] || continue
    # shellcheck disable=SC2254  # RHS is a glob on purpose
    case "$line" in $REMOVE_CMD_LINE) continue ;; esac
    bad="$line"; break
  done <<< "$over"
  if [ -z "$bad" ]; then ok "$label"
  else no "$label" "$(bionic_cols "$bad") columns (budget ${BIONIC_LINE_WIDTH}): ${bad}"; fi
}

# The worst case, built: a git feed whose clone has no plugin.json, so `detect_plugin_latest`'s cause is `no plugin.json
# at <installLocation>/payload/.claude-plugin/plugin.json`, an absolute path in a row that spends 25 columns on its
# prefix, under a long directory so the untruncated row would pass 280 columns.
CLONE5="${TMP}/${LONGSEG}/${LONGSEG}/clone"
mkdir -p "$CLONE5/.claude-plugin"
jq -nc '{plugins:[{name:"bionic", source:"./payload"}]}' \
  > "$CLONE5/.claude-plugin/marketplace.json"
HOME5="$(make_registry_home)"
write_known_marketplaces "$HOME5" '{"source":"github","repo":"example/bionic"}' "$CLONE5"

OUT5="$(run_doctor "$HOME5")"
ROW5="$(version_row "$OUT5")"

expect_match "12: the missing-manifest fixture reaches the unknown arm" \
  "*version*unknown — no plugin.json at *" "$ROW5"
expect_match "13: and the long clone path was elided rather than printed whole" \
  "*…" "$ROW5"

expect_all_lines_fit "14: git feed, current — every line fits the budget"          "$OUT1"
expect_all_lines_fit "15: git feed, lagging — every line fits the budget"          "$OUT2"
expect_all_lines_fit "16: directory feed — every line fits the budget"             "$OUT3"
expect_all_lines_fit "17: unknown feed kind — every line fits the budget"          "$OUT4"
expect_all_lines_fit "18: git feed, missing manifest, long path — every line fits" "$OUT5"

# The exemption is load-bearing: with no bionic entry in installed_plugins.json doctor calls the machine
# half-uninstalled (registered=no, plus a legacy rc footprint from `detect_env_todo_tools`) and prints the teardown command.
HALF_RC="${TMP}/${LONGSEG}/half.zshrc"
{
  echo '# ─── bionic:rc:start ───'
  printf '%s\n' "$RC_PROXY_BODY"
  echo '# ─── bionic:rc:end ───'
      # The retired env block, between its markers: a bare export of that name is the user's.
  echo '# ─── bionic:env:start ───'
  echo 'export CLAUDE_CODE_ENABLE_TODO_TOOLS=1'
  echo '# ─── bionic:env:end ───'
} > "$HALF_RC"
HOME6="$(make_registry_home)"
write_empty_known_marketplaces "$HOME6"
OUT6="$(run_doctor "$HOME6" "$HALF_RC")"
OVER6="$(over_budget_lines "$OUT6")"

expect_match "20: the half-uninstalled fixture prints the teardown command" \
  "*curl -fsSL *remove.sh | bash*" "$OUT6"
OVER6_N="$(printf '%s\n' "$OVER6" | awk 'NF { n++ } END { print n + 0 }')"
expect_eq "21: exactly one line on that machine is over the budget" "1" "$OVER6_N"
expect_match "22: and it is that paste-verbatim command" \
  "$REMOVE_CMD_LINE" "$OVER6"
expect_all_lines_fit "23: half-uninstalled — every other line still fits" "$OUT6"

# `--nonsense` is the one refusal doctor renders on stderr: it must reach the kept file and not the measured page.
OUT_BADOPT="$(run_doctor "$HOME6" "$HALF_RC" --nonsense)"
expect_match "23b: doctor's error stream is kept, not merged — its usage refusal lands there" \
  "*unknown option*" "$(cat "$DOCTOR_ERR_FILE" 2>/dev/null)"
expect_no_match "23c: …and never on the page every column-budget arm measures" \
  "*unknown option*" "$OUT_BADOPT"

# The fixture rc path is far longer than the 101-column rc row seen on a short $HOME, so the row is elided.
RC_ROW="$(printf '%s\n' "$OUT1" | awk '/claude\(\) shell proxy/')"
expect_match "24: the proxy row's rc path was elided to fit" "*…*" "$RC_ROW"
# Truncation takes the end of a string, so the path gives way and the closing sentence does not.
expect_match "25: and the sentence after the path survived the cut whole" \
  "* — new shells pick it up" "$RC_ROW"

section "Section 6: a version that is not version-shaped is not printed"

# `latest` comes out of a file bionic does not write (the clone's plugin.json) and is printed verbatim into the row, the
# FIX section and a block a person pastes from. detect.sh's fact line is space-separated `key=value`, so a version with
# a space or newline fabricates a second fact line: grammar hardening, not a threat model. Section 2 is the positive
# on the same builder; this section is its twin with a crafted value, and nothing of it on the page.

# A newline and no spaces discriminates: readers cut a field at the first space (`${LATEST_LATEST%% *}`), so spaces
# are merely mangled (assertions 26 and 28), while a space-free value carries its own LINE onto the page.
CRAFTED='9.9.9
✗dep-sudo-fabricated-by-a-crafted-version'
CLONE7="$(make_git_marketplace_clone "$CRAFTED")"
HOME7="$(make_registry_home)"
write_known_marketplaces "$HOME7" '{"source":"github","repo":"example/bionic"}' "$CLONE7"

OUT7="$(run_doctor "$HOME7")"
ROW7="$(version_row "$OUT7")"

# The cause is asserted by its opening: the row is under the column budget and may be elided on a narrow prefix.
expect_match "26: a malformed version reads unknown with a stated cause" \
  "*version*unknown — the marketplace's plugin.json version is not*" "$ROW7"
expect_no_match "27: the line the value tried to fabricate never reaches the page" \
  "*✗dep-sudo-fabricated*" "$OUT7"
expect_no_match "28: and it never becomes a fix line" \
  "*claude plugin update bionic@bionic*" "$OUT7"
expect_all_lines_fit "29: the malformed-version page still fits the budget" "$OUT7"

CLONE8="$(make_git_marketplace_clone "9.9.9-rc.1")"
HOME8="$(make_registry_home)"
write_known_marketplaces "$HOME8" '{"source":"github","repo":"example/bionic"}' "$CLONE8"
ROW8="$(version_row "$(run_doctor_only NATIVE "$HOME8")")"
expect_match "30: a dotted/dashed prerelease version is still reported" \
  "*9.9.9-rc.1 available*" "$ROW8"

section "Section 7: plugin source — which tree the seat loads (W4 4/4)"

# `detect_marketplace_source_path` reads what the registry names as bionic's source; doctor.sh prints one line
# comparing it against the checkout doctor runs from. `run_doctor` `cd`s to `$REPO`, so a fixture naming `$REPO` is
# "this checkout" and a different path is the other one.

plugin_source_line() {  # <full-output>
  printf '%s\n' "$1" | awk '/^plugin source: /'
}

echo "--- 7a: this checkout ---"

# Not asserted against the full $REPO: `bionic_line` keeps the bracket verdict and shortens the path. The budget is 100
# columns minus the "plugin source: " prefix (15) and the " [this checkout]" tail (16) = 69, of which `bionic_trunc`
# keeps the front 68 plus an ellipsis, so a 40-character prefix of $REPO survives at any path length.
HOME9="$(make_registry_home)"
write_known_marketplaces "$HOME9" '{"source":"directory","path":"'"$REPO"'"}' "$REPO"
OUT9="$(run_doctor "$HOME9")"
LINE9="$(plugin_source_line "$OUT9")"
expect_match "31: a registration naming this checkout's own root reads [this checkout]" \
  "*${REPO:0:40}*\[this checkout\]" "$LINE9"
expect_no_match "31b: …and never carries the OTHER-checkout warning" "*OTHER checkout*" "$LINE9"

echo "--- 7b: OTHER checkout ---"

# Not asserted against the full path: a mktemp root is long enough that the bracket leaves no room for it whole.
OTHER_ROOT="$(mktemp -d -p "$TMP")"
HOME10="$(make_registry_home)"
write_known_marketplaces "$HOME10" '{"source":"directory","path":"'"$OTHER_ROOT"'"}' "$OTHER_ROOT"
LINE10="$(plugin_source_line "$(run_doctor "$HOME10")")"
expect_no_match "31d: …and it is not read as this checkout" "*\[this checkout\]" "$LINE10"

echo "--- 7c: unregistered ---"

HOME11="$(make_registry_home)"
write_empty_known_marketplaces "$HOME11"
LINE11="$(plugin_source_line "$(run_doctor "$HOME11")")"
expect_eq "31e: no bionic entry at all prints the plain unregistered line" \
  "plugin source: unregistered" "$LINE11"

echo "--- 7d: a git feed has no filesystem path, so it can never read 'this checkout' ---"

HOME12="$(make_registry_home)"
write_known_marketplaces "$HOME12" '{"source":"github","repo":"example/bionic"}' "/tmp/some-clone"
LINE12="$(plugin_source_line "$(run_doctor "$HOME12")")"
expect_match "31f: the repo slug prints as-is, verdict is the feed word — nothing here can match a root" \
  "*example/bionic*\[github feed\]" "$LINE12"
expect_no_match "31f2: …and a GitHub source is never an OTHER checkout" "*OTHER checkout*" "$LINE12"

echo "--- 7e: the bracket verdict survives truncation; the path gives way instead ---"

LONGROOT="${TMP}/${LONGSEG}/${LONGSEG}/checkout"
mkdir -p "$LONGROOT"
HOME13="$(make_registry_home)"
write_known_marketplaces "$HOME13" '{"source":"directory","path":"'"$LONGROOT"'"}' "$LONGROOT"
LINE13="$(plugin_source_line "$(run_doctor "$HOME13")")"
expect_match "31g: the long path was elided" "*…*" "$LINE13"

echo "--- 7f: a sibling worktree of the SAME repository qualifies the OTHER-checkout verdict (AC-6.4) ---"

# detect_checkout_verdict is called directly: doctor's DOCTOR_REPO_ROOT (doctor.sh:126) resolves from doctor.sh's own
# location and no fixture overrides it, so a "same repository, different worktree" comparison needs a sandboxed
# main-repo/worktree pair and a direct call; no git fixture may run inside the real repo.
DCV_MAIN="${TMP}/dcv-main"
mkdir -p "$DCV_MAIN"
( cd "$DCV_MAIN" && git init -q . && git -c user.email=t@t -c user.name=t \
    commit -q --allow-empty -m "dcv main" ) >/dev/null 2>&1
DCV_WT="${TMP}/dcv-wt"
( cd "$DCV_MAIN" && git worktree add -q "$DCV_WT" -b dcv-wt-branch ) >/dev/null 2>&1

dcv_verdict() {  # <claude-home> <compare-root> -> detect_checkout_verdict's answer
  ( BIONIC_CLAUDE_HOME="$1" DCV_CMP="$2" bash -c \
      '. "$1/scripts/lib/detect.sh"; detect_checkout_verdict "$DCV_CMP"' _ "$PAYLOAD" )
}

HOME_DCV1="$(make_registry_home)"
write_known_marketplaces "$HOME_DCV1" '{"source":"directory","path":"'"$DCV_WT"'"}' "$DCV_WT"
VERDICT_DCV1="$(dcv_verdict "$HOME_DCV1" "$DCV_MAIN")"

# Not re-proven through doctor.sh's rendering (that needs doctor.sh's lib/ tree copied out of the real repo): §7b
# (31c) proves the bracket renders the verdict verbatim for the "OTHER checkout" case, and 31i proves the string.

echo "--- 7g: an unrelated separate clone — a git repo, but NOT a worktree of this one — carries no qualifier (AC-6.4 control) ---"

DCV_OTHER="${TMP}/dcv-other"
mkdir -p "$DCV_OTHER"
( cd "$DCV_OTHER" && git init -q . && git -c user.email=t@t -c user.name=t \
    commit -q --allow-empty -m "dcv other" ) >/dev/null 2>&1

HOME_DCV2="$(make_registry_home)"
write_known_marketplaces "$HOME_DCV2" '{"source":"directory","path":"'"$DCV_OTHER"'"}' "$DCV_OTHER"
VERDICT_DCV2="$(dcv_verdict "$HOME_DCV2" "$DCV_MAIN")"
expect_eq "31j: an unrelated separate clone reads the PLAIN verdict, no qualifier" \
  "OTHER checkout" "$VERDICT_DCV2"

section "Section GH: a GitHub-feed install — plugin root is a cache copy with no .git (D15, AC-10.2/10.3)"

# On a public install the CLI runs the plugin from a cache copy with no .git, and the registry's `gitCommitSha` is the
# one fact doctor holds; it has to print. The copy below is laid out like that cache (no payload/), outside any
# repository, and the doctor driven is the copy's own.
GH_SHA="0123456789abcdef0123456789abcdef01234567"
GH_CACHE="$(mktemp -d -p "$TMP")/cache/bionic/bionic/${REAL_VERSION}"
mkdir -p "$GH_CACHE"
cp -R "$PAYLOAD"/. "$GH_CACHE"/
expect_false "GH0: the cache copy is not inside a git tree" \
  bash -c 'cd "$1" && git rev-parse --git-dir' _ "$GH_CACHE"

write_installed_plugins_gh() {  # <claude-home> <installPath> [<gitCommitSha>]
  if [ $# -ge 3 ]; then write_installed_plugins_sha "$1" "$2" "$3"
  else
    jq -nc --arg path "$2" '{plugins:{"bionic@bionic":[{installPath:$path}]}}' \
      > "$1/plugins/installed_plugins.json"
  fi
}

run_doctor_at_cache() {  # <claude-home> -> the cache copy's own doctor, from outside any repo
  ( cd "$TMP" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
      BIONIC_CLAUDE_HOME="$1" BIONIC_PLUGIN_ROOT="$GH_CACHE" BIONIC_DOCTOR_PROBE_SECONDS=15 \
      bash "$GH_CACHE/scripts/doctor.sh" < /dev/null 2>"$DOCTOR_ERR_FILE" )
}

HOME_GH="$(make_registry_home)"
write_known_marketplaces "$HOME_GH" '{"source":"github","repo":"example/bionic"}' "$CLONE1"
write_installed_plugins_gh "$HOME_GH" "$GH_CACHE" "$GH_SHA"
OUT_GH="$(run_doctor_at_cache "$HOME_GH")"
HEAD_GH="$(printf '%s\n' "$OUT_GH" | awk 'NR==1')"
LINE_GH="$(plugin_source_line "$OUT_GH")"

expect_match "GH1: the header carries the registry sha's first eight characters" \
  "Bionic Doctor — payload ${REAL_VERSION} @ 01234567" "$HEAD_GH"
expect_no_match "GH2: …and does not read unknown" "*@ unknown*" "$HEAD_GH"
expect_match "GH3: the plugin-source bracket names the feed" \
  "plugin source: example/bionic*\[github feed*\]" "$LINE_GH"
expect_no_match "GH4: …and a GitHub source is never an OTHER checkout" "*OTHER checkout*" "$LINE_GH"

HOME_GHN="$(make_registry_home)"
write_known_marketplaces "$HOME_GHN" '{"source":"github","repo":"example/bionic"}' "$CLONE1"
write_installed_plugins_gh "$HOME_GHN" "$GH_CACHE"
HEAD_GHN="$(run_doctor_at_cache "$HOME_GHN" | awk 'NR==1')"
expect_match "GH5: no gitCommitSha in the registry reads unknown — never an invented sha" \
  "Bionic Doctor — payload ${REAL_VERSION} @ unknown" "$HEAD_GHN"

section "Section 8: feed kind is keyed on the installed plugin's own marketplace name (AC-18, L-DETECT/4.1)"

# The marketplace name is read from installed_plugins.json's `bionic@<name>` key, never assumed: a fork registered as
# `bionic@my-fork` holds every fact needed. The fixture is a directory source under "my-fork", with "bionic" in neither file.
HOME9="$(make_registry_home)"
jq -nc --argjson src '{"source":"directory","path":"'"$REPO"'"}' --arg loc "$REPO" \
  '{"my-fork":{source:$src, installLocation:$loc, lastUpdated:"2026-08-27T00:00:00Z"}}' \
  > "$HOME9/plugins/known_marketplaces.json"
jq -nc --arg path "$REPO" --arg sha "$REPO_HEAD" \
  '{plugins:{"bionic@my-fork":[{installPath:$path, gitCommitSha:$sha}]}}' \
  > "$HOME9/plugins/installed_plugins.json"

OUT9="$(run_doctor "$HOME9")"
ROW9="$(version_row "$OUT9")"

expect_match "32: a bionic@my-fork registry still reads as a directory feed, not unknown" \
  "*✓ version*${REAL_VERSION}*tree matches the registered cache*" "$ROW9"
expect_no_match "33: no marketplace-latest language leaks in for the fork's feed" \
  "*available*claude plugin update*" "$ROW9"

section "Section 9: the version row reads the registry installPath, never the cwd (AC-20)"

# The plugin tree is the registry's answer, never the cwd: `detect_registry_sha_lag` defaults to `$PWD`, which would
# compare the registry's sha against the HEAD of wherever the user stands. The proof is a differential: the same
# registry, read from two working directories, produces the same row.

UNRELATED="${TMP}/unrelated-repo"
mkdir -p "$UNRELATED"
( cd "$UNRELATED" && git init -q . && git -c user.email=t@t -c user.name=t \
    commit -q --allow-empty -m "an unrelated history" ) >/dev/null 2>&1

HOME10="$(make_registry_home)"
write_known_marketplaces "$HOME10" '{"source":"directory","path":"'"$REPO"'"}' "$REPO"
write_installed_plugins_sha "$HOME10" "$REPO" "$REPO_HEAD"

# `run_doctor` cd's to $REPO, so this case spells its own cd.
OUT10="$( cd "$UNRELATED" && HOME="$TMP" PATH="$BIN" BIONIC_SHELL_RC="$FIXTURE_RC" \
    BIONIC_CLAUDE_HOME="$HOME10" BIONIC_PLUGIN_ROOT="$PAYLOAD" BIONIC_DOCTOR_PROBE_SECONDS=15 \
    bash "$DOCTOR_SH" < /dev/null 2>&1 )"
ROW10="$(version_row "$OUT10")"

expect_match "34: from an unrelated cwd the row still reads the plugin tree" \
  "*✓ version*${REAL_VERSION}*tree matches the registered cache*" "$ROW10"
expect_no_match "35: the unrelated repository's history never reaches the row" \
  "*registered build not in this tree*" "$ROW10"

REPO_HEAD8="$(printf '%.8s' "$REPO_HEAD")"
UNREL_HEAD8="$( cd "$UNRELATED" && git rev-parse HEAD 2>/dev/null | cut -c1-8 )"
expect_match "36: the header names the plugin tree's commit" "*@ ${REPO_HEAD8}*" "$OUT10"

# On a directory feed the CLI records the cache as installPath and reads the source tree instead, so a registry answer
# with no git history falls through to the plugin root rather than `unknown`, still never the cwd.
NOREPO="${TMP}/registry-names-a-non-repo"
mkdir -p "$NOREPO"
HOME12="$(make_registry_home)"
write_known_marketplaces "$HOME12" '{"source":"directory","path":"'"$REPO"'"}' "$REPO"
write_installed_plugins_sha "$HOME12" "$NOREPO" "$REPO_HEAD"

# The filtered run from the unrelated cwd: 37b and 37c read only the version row; OUT10 above is the whole run.
OUT12="$(run_doctor_only NATIVE "$HOME12" "$UNRELATED")"
ROW12="$(version_row "$OUT12")"

expect_match "37b: a registry path with no history falls through to the plugin root" \
  "*✓ version*${REAL_VERSION}*tree matches the registered cache*" "$ROW12"
expect_no_match "37c: and still never reaches the cwd's history" \
  "*registered build not in this tree*" "$ROW12"
if [ -n "$UNREL_HEAD8" ]; then
  expect_no_match "37: the header never names the cwd's commit" "*@ ${UNREL_HEAD8}*" "$OUT10"
else
  no "37: the unrelated fixture repo has no HEAD to compare against"
fi

section "Section 10: a git feed whose installed build is AHEAD of the marketplace (AC-19)"

# `version_compare` gives detect_plugin_latest a real `ahead` state: a string inequality would print "N available" and
# an update command for a machine newer than the copy.
CLONE11="$(make_git_marketplace_clone "0.0.1")"
HOME11="$(make_registry_home)"
write_known_marketplaces "$HOME11" '{"source":"github","repo":"example/bionic"}' "$CLONE11"

OUT11="$(run_doctor "$HOME11")"
ROW11="$(version_row "$OUT11")"

expect_match "38: an ahead install is stated as newer than the marketplace copy" \
  "*version*${REAL_VERSION}*newer than the marketplace copy*" "$ROW11"
expect_match "39: and says there is nothing to do" "*no action*" "$ROW11"
expect_no_match "40: no update command rides an ahead row" \
  "*claude plugin update*" "$ROW11"
expect_no_match "41: an ahead install raises no verdict line" \
  "*claude plugin update bionic@bionic*" "$OUT11"
expect_no_match "42: an ahead install is not marked broken" "*✗ version*" "$ROW11"


section "Section 11: the NATIVE filter prints the BIONIC NATIVE table, and only it"

# Rows 30, 37b, 37c, 62 and 63 run the filtered doctor and are only as good as the claim that a filtered page carries
# the same lines as the whole one: Section 2's whole page (OUT2, a lagging git feed with a ✗ version row) against the
# same fixture through the seam.
BLOCK_WHOLE2="$(native_block "$OUT2")"
OUT_ONLY2="$(run_doctor_only NATIVE "$HOME2")"
BLOCK_ONLY2="$(native_block "$OUT_ONLY2")"

expect_match "64: the whole page's table carries the lagging version row (the positive for 65)" \
  "*✗ version*9.9.9 available*" "$BLOCK_WHOLE2"
expect_match "65: a filtered NATIVE run prints the BIONIC NATIVE table, with the version row" \
  "BIONIC NATIVE*✗ version*9.9.9 available*" "$BLOCK_ONLY2"
expect_eq "66: …and that table is the whole page's, line for line" "$BLOCK_WHOLE2" "$BLOCK_ONLY2"
expect_eq "67: …so the version row a filtered run prints is the whole page's" \
  "$ROW2" "$(version_row "$OUT_ONLY2")"

# The verdict line is the `→` that begins a line (the version row carries one mid-line).
arrow_lines() { printf '%s\n' "$1" | awk '/^→ /'; }
expect_match "68: the whole page carries the header and the THIRD PARTY table" \
  "Bionic Doctor — payload*THIRD PARTY*" "$OUT2"
expect_nonempty "69: …and a verdict line (the positive for 72)" "$(arrow_lines "$OUT2")"
expect_no_match "70: a filtered NATIVE page has no header" "*Bionic Doctor — payload*" "$OUT_ONLY2"
expect_no_match "71: …no THIRD PARTY table" "*THIRD PARTY*" "$OUT_ONLY2"
expect_empty "72: …and no verdict line" "$(arrow_lines "$OUT_ONLY2")"

# The duplicate-registration gather still runs on the filtered page: a registry naming bionic under two marketplaces
# carries a `duplicates` row. The control is the same fixture with the second registration removed.
dup_row() { printf '%s\n' "$1" | awk '/^  [^ ]+ duplicates /'; }
HOME_DUP="$(make_registry_home)"
write_known_marketplaces "$HOME_DUP" '{"source":"github","repo":"example/bionic"}' "$CLONE1"
jq -nc '{plugins:{"bionic@bionic":[{installPath:"/x/a"}], "bionic@my-fork":[{installPath:"/x/b"}]}}' \
  > "$HOME_DUP/plugins/installed_plugins.json"
HOME_ONE="$(make_registry_home)"
write_known_marketplaces "$HOME_ONE" '{"source":"github","repo":"example/bionic"}' "$CLONE1"
jq -nc '{plugins:{"bionic@bionic":[{installPath:"/x/a"}]}}' > "$HOME_ONE/plugins/installed_plugins.json"
expect_match "73: a registry naming bionic twice prints a duplicates row on the filtered page" \
  "*duplicates*registered twice*" "$(dup_row "$(run_doctor_only NATIVE "$HOME_DUP")")"
expect_empty "74: …and the same registry naming it once prints none" \
  "$(dup_row "$(run_doctor_only NATIVE "$HOME_ONE")")"

UNK_OUT="$(run_doctor_only NOPE "$HOME2")"; UNK_RC=$?
expect_eq "75: an unknown section name exits 2 with nothing on stdout" "2:" "${UNK_RC}:${UNK_OUT}"
expect_match "76: …and the refusal on stderr lists NATIVE among the valid names" \
  "doctor.sh: unknown section 'NOPE'*NATIVE*" "$(cat "$DOCTOR_ERR_FILE" 2>/dev/null)"

section "Section V14: a plan at version 14 is an older run's document, and the doctor says nothing of it"
V14="$(mktemp -d -p "$TMP")"; ( cd "$V14" && git init -q . ); V14P="$V14/.bionic/docs/plans/epic-99-fixture"; mkdir -p "$V14P"
v14_page() {  # <path> <current> -> an older run's page: version 14 in the header, its step in a state section
  printf -- '---\ngoverning-skill: canonical-sdlc\ncanonical_sdlc_version: 14\nintent: bugfix\nrigor: single\nscale: wave\n---\n\n# fixture plan\n\n## SDLC State\n\ncurrent: %s\n' "$2" > "$1"
}
v14_page "$V14P/wave-01-open.plan.md" 4
v14_page "$V14P/wave-02-closed.plan.md" 9
bash -c '. "$1/proof.sh" && proof_step_event "$2" 9 delivered=x' _ "$PAYLOAD/scripts/lib" "$V14P/wave-02-closed.plan.md" >/dev/null 2>&1
V14_OUT="$(run_doctor_only PROJECT "$HOME2" "$V14")"
expect_match "V14.1: the PROJECT table over two plans at 14, one open and one closed, reads no active run" \
  "*active run*none*" "$V14_OUT"
expect_no_match "V14.2: …and names neither plan, nor version 14" "*wave-0[12]*" "$V14_OUT"
expect_no_match "V14.3: …nor a run at version 14" "*version 14*" "$V14_OUT"

finish
