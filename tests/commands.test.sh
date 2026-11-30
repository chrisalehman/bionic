#!/bin/bash
# tests/commands.test.sh — /bionic:version, run as its generated command file spells it, and the shipped skills it names.
# Hermetic: HOME and BIONIC_CLAUDE_HOME are fresh mktemp trees holding only the registry files detect.sh reads.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
PAYLOAD="${REPO}/payload"
VERSION_MD="${PAYLOAD}/commands/version.md"
VERSION_TMPL="${REPO}/agents-src/templates/commands/version.md.tmpl"
VOICE_BLOCK="${REPO}/agents-src/blocks/voice-contract.md"

command -v jq >/dev/null 2>&1 || { echo "commands.test.sh: jq is required"; exit 1; }

expect_true "0: payload/commands/version.md exists (rendered)" test -f "$VERSION_MD"
expect_true "0b: agents-src/templates/commands/version.md.tmpl exists (its source)" \
  test -f "$VERSION_TMPL"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# The first ```bash fence: the untagged fence below only illustrates the printed line.
extract_bash_fence() {  # <file> -> the body of its first ```bash ... ``` block
  awk '
    /^```bash$/ { inb = 1; next }
    inb && /^```$/ { exit }
    inb { print }
  ' "$1"
}

VERSION_CMD="$(extract_bash_fence "$VERSION_MD")"

# An extraction that found nothing would leave every arm below running an empty string and passing.


make_registry_home() {  # -> claude-home dir on stdout
  local dir
  dir="$(mktemp -d -p "$TMP")"
  mkdir -p "$dir/plugins"
  printf '%s' "$dir"
}

write_known_marketplaces_dir() {  # <claude-home> <source-path>
  jq -nc --arg path "$2" \
    '{bionic:{source:{source:"directory", path:$path}, installLocation:"/nonexistent-cache", lastUpdated:"2026-08-27T00:00:00Z"}}' \
    > "$1/plugins/known_marketplaces.json"
}

write_installed_plugins() {  # <claude-home> <installPath>
  jq -nc --arg path "$2" \
    '{plugins:{"bionic@bionic":[{installPath:$path}]}}' \
    > "$1/plugins/installed_plugins.json"
}

# run_version_cmd <claude-home> -> stdout and stderr of the extracted command, CLAUDE_PLUGIN_ROOT substituted as the CLI does
run_version_cmd() {
  ( cd "$REPO" && HOME="$TMP" BIONIC_CLAUDE_HOME="$1" CLAUDE_PLUGIN_ROOT="$PAYLOAD" \
      bash -c "$VERSION_CMD" < /dev/null 2>&1 )
}

FORMAT_RE='^bionic [0-9][0-9.]* \(installed\) · .+ · .+ · (this checkout|OTHER checkout|github feed|unregistered)$'

assert_one_line_matching() {  # <label> <output>
  local label="$1" out="$2" n
  n="$(printf '%s\n' "$out" | grep -c .)"
  if [ "$n" != "1" ]; then
    no "$label" "expected exactly one line, got ${n}: ${out}"
    return
  fi
  if [[ "$out" =~ $FORMAT_RE ]]; then
    ok "$label"
  else
    no "$label" "line does not match the format: ${out}"
  fi
}

section "Section 1: this checkout — a directory-feed registry naming THIS tree"

HOME_THIS="$(make_registry_home)"
write_known_marketplaces_dir "$HOME_THIS" "$REPO"
write_installed_plugins "$HOME_THIS" "$PAYLOAD"
OUT_THIS="$(run_version_cmd "$HOME_THIS")"

assert_one_line_matching "3: prints exactly one line matching the format" "$OUT_THIS"
expect_match "4: says 'this checkout' when the registry names the tree under test" \
  "*this checkout" "$OUT_THIS"

section "Section GH: a GitHub-feed install — the plugin root is a cache copy with no .git (D15, AC-10.1/10.3)"

# A public install loads from a cache directory with no .git, its marketplace a GitHub `source.repo` no realpath equals.
GH_SHA="0123456789abcdef0123456789abcdef01234567"
GH_CACHE="$(mktemp -d -p "$TMP")/cache/bionic/bionic/1.8.10"
mkdir -p "$GH_CACHE"
cp -R "$PAYLOAD"/. "$GH_CACHE"/
expect_false "GH0: the cache copy is not inside a git tree" \
  bash -c 'cd "$1" && git rev-parse --git-dir' _ "$GH_CACHE"

write_known_marketplaces_github() {  # <claude-home> <repo-slug>
  jq -nc --arg repo "$2" \
    '{bionic:{source:{source:"github", repo:$repo}, installLocation:"/nonexistent-cache", lastUpdated:"2026-08-27T00:00:00Z"}}' \
    > "$1/plugins/known_marketplaces.json"
}

write_installed_plugins_gh() {  # <claude-home> <installPath> [<gitCommitSha>]
  if [ $# -ge 3 ]; then
    jq -nc --arg path "$2" --arg sha "$3" \
      '{plugins:{"bionic@bionic":[{installPath:$path, gitCommitSha:$sha}]}}' \
      > "$1/plugins/installed_plugins.json"
  else
    jq -nc --arg path "$2" \
      '{plugins:{"bionic@bionic":[{installPath:$path}]}}' \
      > "$1/plugins/installed_plugins.json"
  fi
}

run_version_cmd_at() {  # <claude-home> <plugin-root> -> the extracted command, rooted at a copy
  ( cd "$TMP" && HOME="$TMP" BIONIC_CLAUDE_HOME="$1" CLAUDE_PLUGIN_ROOT="$2" \
      bash -c "$VERSION_CMD" < /dev/null 2>&1 )
}

HOME_GH="$(make_registry_home)"
write_known_marketplaces_github "$HOME_GH" "example/bionic"
write_installed_plugins_gh "$HOME_GH" "$GH_CACHE" "$GH_SHA"
OUT_GH="$(run_version_cmd_at "$HOME_GH" "$GH_CACHE")"

assert_one_line_matching "GH1: prints exactly one line matching the format" "$OUT_GH"
expect_match "GH2: the sha field carries the registry sha's first eight characters" \
  "* · 01234567 · *" "$OUT_GH"
expect_no_match "GH3: …not the bare feed kind" "* · git · *" "$OUT_GH"
expect_match "GH4: the checkout word names the feed" "*· github feed" "$OUT_GH"
expect_no_match "GH5: …and a GitHub source is never an OTHER checkout" "*OTHER checkout*" "$OUT_GH"

section "§OPENING: the opening's first line is the line the version command prints"

OP_VERSION="$(cd "$REPO" && HOME="$TMP" BIONIC_CLAUDE_HOME="$HOME_THIS" CLAUDE_PLUGIN_ROOT="$PAYLOAD" bash "${PAYLOAD}/scripts/version.sh" 2>/dev/null </dev/null)"
OP_OPENING="$(cd "$REPO" && HOME="$TMP" BIONIC_CLAUDE_HOME="$HOME_THIS" CLAUDE_PLUGIN_ROOT="$PAYLOAD" bash "${PAYLOAD}/scripts/card.sh" opening double 2>/dev/null </dev/null)"
expect_match "OP1: the version command's line reads" "bionic *" "$OP_VERSION"
expect_eq "OP2: the first line the opening prints is the line the version command prints" \
  "$OP_VERSION" "$(printf '%s\n' "$OP_OPENING" | sed -n 1p)"

op_run() {  # <name> <args...>  -> $TMP/op-<name>.{out,err,rc}
  local n="$1"; shift
  ( cd "$REPO" && HOME="$TMP" BIONIC_CLAUDE_HOME="$HOME_THIS" CLAUDE_PLUGIN_ROOT="$PAYLOAD" \
      bash "${PAYLOAD}/scripts/card.sh" opening "$@" >"$TMP/op-$n.out" 2>"$TMP/op-$n.err" </dev/null )
  echo "$?" >"$TMP/op-$n.rc"
}
op_run none
op_run word notarigor
op_run two single x
op_run four single a b c

expect_eq "OP3a: the opening with no argument prints the version command's line first" \
  "$OP_VERSION" "$(sed -n 1p "$TMP/op-none.out")"
expect_eq "OP3b: …and exits 0" "0" "$(cat "$TMP/op-none.rc")"
expect_eq "OP3c: …its second line says the triple is not yet declared" \
  "Triple not yet declared." "$(sed -n 2p "$TMP/op-none.out")"
expect_eq "OP3d: …and prints those two lines only, no engaged line and no rigor line" \
  "2" "$(wc -l <"$TMP/op-none.out" | tr -d ' ')"
expect_eq "OP4a: a word that is no rigor prints the version command's line first" \
  "$OP_VERSION" "$(sed -n 1p "$TMP/op-word.out")"
expect_eq "OP4b: …and still exits 1" "1" "$(cat "$TMP/op-word.rc")"
expect_match "OP4c: …with its refusal on stderr" "*'notarigor' is no review rigor*" "$(cat "$TMP/op-word.err")"
expect_eq "OP4d: …and nothing else on stdout" "1" "$(wc -l <"$TMP/op-word.out" | tr -d ' ')"
expect_eq "OP5a: two arguments print the version command's line first" \
  "$OP_VERSION" "$(sed -n 1p "$TMP/op-two.out")"
expect_eq "OP5b: …and keep the usage error, exit 64" "64" "$(cat "$TMP/op-two.rc")"
expect_match "OP5c: …on stderr" "*usage:*" "$(cat "$TMP/op-two.err")"
expect_eq "OP6a: four arguments print the version command's line first" \
  "$OP_VERSION" "$(sed -n 1p "$TMP/op-four.out")"
expect_eq "OP6b: …and keep the usage error, exit 64" "64" "$(cat "$TMP/op-four.rc")"
expect_match "OP6c: …on stderr" "*usage:*" "$(cat "$TMP/op-four.err")"

section "§DECISION: /bionic:decision is the decision skill, typed with no argument (wave-33 AC-11.3)"

# A plugin skill named `decision` is /bionic:decision and shadows a same-named command file, so the skill is pinned.
DEC_LINK="${PAYLOAD}/skills/decision"
DEC_SKILL="${DEC_LINK}/SKILL.md"
expect_eq "D1: payload/skills/decision is the symlink the other shipped skills use" \
  "../../skills/decision" "$(readlink "$DEC_LINK" 2>/dev/null)"
expect_true "D2: …and resolves to the skill file" test -f "$DEC_SKILL"
DEC_FM="$(awk 'NR == 1 && /^---$/ { f = 1; next } f && /^---$/ { exit } f { print }' "$DEC_SKILL" 2>/dev/null)"
expect_false "D7b: no command file shadows the skill's name" test -e "${PAYLOAD}/commands/decision.md"

# -R, not -r: payload/skills/<name> and payload/agents are symlinks.
expect_nonempty "D8a: the payload search reaches the skill (bionic:decision is found)" \
  "$(/usr/bin/grep -Rn 'bionic:decision' "$PAYLOAD" 2>/dev/null)"
expect_empty "D8b: …and no shipped file names bionic:reframe" \
  "$(/usr/bin/grep -Rn 'bionic:reframe' "$PAYLOAD" 2>/dev/null)"

section "§HANDOFF: /bionic:handoff is the handoff skill, by the same symlink, name and invocability as decision; it runs the verb and never writes the file by hand (wave-38 T13; AC-3.1, AC-3.3)"

# The resume side has no skill or command of its own: the file's last line is /bionic:canonical-sdlc <path>.
HO_LINK="${PAYLOAD}/skills/handoff"
HO_SKILL="${HO_LINK}/SKILL.md"
expect_eq "HO1: payload/skills/handoff is the symlink the other shipped skills use" \
  "../../skills/handoff" "$(readlink "$HO_LINK" 2>/dev/null)"
expect_true "HO2: …and resolves to the skill file" test -f "$HO_SKILL"
HO_FM="$(awk 'NR == 1 && /^---$/ { f = 1; next } f && /^---$/ { exit } f { print }' "$HO_SKILL" 2>/dev/null)"
HO_DESC="$(printf '%s\n' "$HO_FM" | /usr/bin/grep '^description:')"
expect_nonempty "HO6a: the description reads (the extractor found it)" "$HO_DESC"
expect_true "HO6b: …and makes /bionic:handoff, \"handoff\", \"hand off\" and \"I'm stepping away\" its triggers" \
  bash -c 'for t in /bionic:handoff "\"handoff\"" "\"hand off\"" "stepping away"; do printf "%s\n" "$1" | grep -qF -- "$t" || exit 1; done' _ "$HO_DESC"
expect_false "HO11b: no command file shadows the skill's name" test -e "${PAYLOAD}/commands/handoff.md"
expect_eq "HO13: the skill's directory holds its one Markdown file and nothing else" "SKILL.md" \
  "$(ls "$HO_LINK/" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"
section "§SITREP: /bionic:sitrep is the sitrep skill, by the same symlink, name and invocability as decision (wave-38 T11; AC-2.1)"

SR_LINK="${PAYLOAD}/skills/sitrep"
SR_SKILL="${SR_LINK}/SKILL.md"
expect_eq "SR1: payload/skills/sitrep is the symlink the other shipped skills use" \
  "../../skills/sitrep" "$(readlink "$SR_LINK" 2>/dev/null)"
expect_true "SR2: …and resolves to the skill file" test -f "$SR_SKILL"
SR_FM="$(awk 'NR == 1 && /^---$/ { f = 1; next } f && /^---$/ { exit } f { print }' "$SR_SKILL" 2>/dev/null)"
SR_DESC="$(printf '%s\n' "$SR_FM" | /usr/bin/grep '^description:')"
expect_nonempty "SR6a: the description reads (the extractor found it)" "$SR_DESC"
expect_true "SR6b: …and makes /bionic:sitrep, \"sitrep\", \"status\" and \"where are we\" its triggers" \
  bash -c 'for t in /bionic:sitrep "\"sitrep\"" "\"status\"" "\"where are we\""; do printf "%s\n" "$1" | grep -qF -- "$t" || exit 1; done' _ "$SR_DESC"
expect_false "SR8b: no command file shadows the skill's name" test -e "${PAYLOAD}/commands/sitrep.md"
# macOS /usr/bin/grep -R does not follow a symlink below its start directory.
expect_eq "SR10: the skill's directory holds its one Markdown file and nothing else" "SKILL.md" \
  "$(ls "$SR_LINK/" 2>/dev/null | tr '\n' ' ' | sed 's/ $//')"

finish
