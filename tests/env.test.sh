#!/bin/bash
# tests/env.test.sh — payload/scripts/lib/env.sh: the `env` object in the CLI's settings.json, and a value the FILE
# carries versus one THIS PROCESS has. Every read arm is doubled, file and process planted independently, so an
# implementation that answered one from the other fails. Hermetic: each arm builds its settings file under $TMP and
# hands it over in BIONIC_SETTINGS_FILE; jq is the real jq. Containment is bash `[[ == * ]]`, never `printf | grep -q`.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
ENV_SH="${REPO}/payload/scripts/lib/env.sh"
SETUP_SH="${REPO}/payload/scripts/setup.sh"
REMOVE_SH="${REPO}/payload/scripts/remove.sh"
DOCTOR_SH="${REPO}/payload/scripts/doctor.sh"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

command -v jq >/dev/null 2>&1 || { echo "env.test.sh: jq is required"; exit 1; }

# Fixtures: a foreign env name beside `permissions` and other keys; a write that assigned `.env`, or rebuilt the
# document, would lose them.
# <path> — a settings file with a foreign env name and a permissions block.
plant_settings_populated() {
  cat > "$1" <<'JSON'
{
  "env": {
    "OTHER": "x"
  },
  "permissions": {
    "defaultMode": "auto",
    "allow": [
      "Bash(git status:*)"
    ]
  },
  "statusLine": {
    "type": "command",
    "command": "ccstatusline"
  }
}
JSON
}

# <path> — a settings file with no env object (a machine that never ran setup).
plant_settings_no_env() {
  cat > "$1" <<'JSON'
{
  "permissions": {
    "allow": []
  }
}
JSON
}

# Run one env.sh call against a fixture settings file in a fresh bash; what precedes `--` is env assignments.
env_run() {  # <settings-file> [env assignments...] -- <function> [args...]
  local settings="$1"; shift
  local a seen=0
  local -a envs=() args=()
  for a in "$@"; do
    if [ "$seen" = "0" ] && [ "$a" = "--" ]; then seen=1; continue; fi
    if [ "$seen" = "1" ]; then args+=("$a"); else envs+=("$a"); fi
  done
  env -i \
    HOME="$TMP/home" \
    PATH="$PATH" \
    BIONIC_SETTINGS_FILE="$settings" \
    ${envs[@]+"${envs[@]}"} \
    bash -c '. "$1"; shift; "$@"' _ "$ENV_SH" ${args[@]+"${args[@]}"} 2>&1
}

# The same, reporting the exit status.
env_status() {  # <settings-file> [env assignments...] -- <function> [args...]
  env_run "$@" >/dev/null 2>&1
}

mkdir -p "$TMP/home"

section "Group 1: the roster and the defaults"

# The names setup writes, remove deletes and doctor reports all walk this one string.
expect_eq "ENV_KEYS is exactly the four names bionic owns" \
  "CLAUDE_CODE_ENABLE_TODO_TOOLS BASH_MAX_TIMEOUT_MS CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS CLAUDE_CODE_DISABLE_AUTO_MEMORY" \
  "$(env_run "$TMP/nonexistent.json" -- eval 'echo "$ENV_KEYS"')"

# The fourth name: auto-memory loads text into every session unreviewed.
expect_eq "the auto-memory name defaults to 1, which is off" "1" \
  "$(env_run "$TMP/nonexistent.json" -- env_default CLAUDE_CODE_DISABLE_AUTO_MEMORY)"

# Setup's reason for each name is read out of setup.sh by function; a name with no arm gets a generic fallback.
_ENV_WHY_FN="$(sed -n '/^_setup_env_why() {/,/^}/p' "$SETUP_SH")"
ENV_WHY_MEM="$(bash -c "$_ENV_WHY_FN"'
_setup_env_why CLAUDE_CODE_DISABLE_AUTO_MEMORY' 2>&1)"
expect_match "setup gives the auto-memory name a reason that names memory" \
  "*memory*" "$ENV_WHY_MEM"
expect_absent "…and not the fallback every unlisted name gets" \
  "a setting bionic needs" "$ENV_WHY_MEM"

# remove.sh's standalone door cannot source env.sh, so `RM_ENV_KEYS` is a literal copy of `ENV_KEYS`; both are read
# by `sed` and compared, and the comparison is proved able to fail on a copy that lost the newest name.
env_keys_literal() {  # <env.sh> -> the ENV_KEYS literal, unquoted
  sed -n 's/^ENV_KEYS="\(.*\)"$/\1/p' "$1"
}
rm_env_keys_literal() {  # <remove.sh> -> the RM_ENV_KEYS literal, unquoted
  sed -n "s/^RM_ENV_KEYS='\(.*\)'$/\1/p" "$1"
}
roster_copy_agrees() {  # <env.sh> <remove.sh> -> 0 when the two literals are byte-equal
  local a b
  a="$(env_keys_literal "$1")"; b="$(rm_env_keys_literal "$2")"
  [ -n "$a" ] && [ "$a" = "$b" ]
}
expect_true "remove.sh's RM_ENV_KEYS is byte-equal to env.sh's ENV_KEYS" \
  roster_copy_agrees "$ENV_SH" "$REMOVE_SH"
DOCTORED_RM="$TMP/remove-three-names.sh"
anchor insert payload/scripts/remove.sh "RM_ENV_KEYS='"
anchor file payload/scripts/remove.sh " CLAUDE_CODE_DISABLE_AUTO_MEMORY'"
sed "/^RM_ENV_KEYS=/s/ CLAUDE_CODE_DISABLE_AUTO_MEMORY//" "$REMOVE_SH" > "$DOCTORED_RM"
expect_false "…and the comparison goes red on it" \
  roster_copy_agrees "$ENV_SH" "$DOCTORED_RM"

expect_eq "the task-list name defaults to 1" "1" \
  "$(env_run "$TMP/nonexistent.json" -- env_default CLAUDE_CODE_ENABLE_TODO_TOOLS)"
expect_eq "the agent-teams name defaults to 1" "1" \
  "$(env_run "$TMP/nonexistent.json" -- env_default CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS)"
expect_eq "the long-command ceiling defaults to thirty minutes, in milliseconds" "1800000" \
  "$(env_run "$TMP/nonexistent.json" -- env_default BASH_MAX_TIMEOUT_MS)"
expect_false "a name that is not bionic's has no default" \
  env_status "$TMP/nonexistent.json" -- env_default SOMETHING_ELSE

# The ceiling is stated as an inequality against the longest command, not as a second copy of the number.
CEILING="$(env_run "$TMP/nonexistent.json" -- env_default BASH_MAX_TIMEOUT_MS)"
expect_true "…and that ceiling clears the serial suite's own wall-clock" \
  test "$CEILING" -gt 900000

section "Group 2: env_set merges into a populated file"

S="$TMP/populated.json"
plant_settings_populated "$S"
expect_true "env_set reports success" \
  env_status "$S" -- env_set BASH_MAX_TIMEOUT_MS 1800000
expect_eq "…the new name is in .env" "1800000" \
  "$(jq -r '.env.BASH_MAX_TIMEOUT_MS' "$S")"
expect_eq "…the foreign env name is untouched" "x" "$(jq -r '.env.OTHER' "$S")"
expect_eq "…and permissions came through whole" "auto" \
  "$(jq -r '.permissions.defaultMode' "$S")"
expect_eq "…including the accreted allow list" "Bash(git status:*)" \
  "$(jq -r '.permissions.allow[0]' "$S")"
expect_eq "…and an unrelated top-level key survives too" "command" \
  "$(jq -r '.statusLine.type' "$S")"

expect_true "the second name writes beside the first" \
  env_status "$S" -- env_set CLAUDE_CODE_ENABLE_TODO_TOOLS 1
expect_eq "…and both are there" "1 1800000" \
  "$(jq -r '[.env.CLAUDE_CODE_ENABLE_TODO_TOOLS, .env.BASH_MAX_TIMEOUT_MS] | join(" ")' "$S")"
expect_eq "…with the foreign name still beside them" "x" "$(jq -r '.env.OTHER' "$S")"

BYTES_BEFORE="$(shasum -a 256 "$S" | awk '{print $1}')"
env_status "$S" -- env_set CLAUDE_CODE_ENABLE_TODO_TOOLS 1
expect_eq "writing the same value twice changes no bytes" \
  "$BYTES_BEFORE" "$(shasum -a 256 "$S" | awk '{print $1}')"

section "Group 3: env_set creates the env object when there is none"

S2="$TMP/no-env.json"
plant_settings_no_env "$S2"
expect_true "env_set on a file with no env object succeeds" \
  env_status "$S2" -- env_set CLAUDE_CODE_ENABLE_TODO_TOOLS 1
expect_eq "…the object was created with the name in it" "1" \
  "$(jq -r '.env.CLAUDE_CODE_ENABLE_TODO_TOOLS' "$S2")"
expect_eq "…and the rest of the document is unchanged" "0" \
  "$(jq -r '.permissions.allow | length' "$S2")"

S3="$TMP/absent.json"
expect_true "env_set on a machine with no settings file creates it" \
  env_status "$S3" -- env_set BASH_MAX_TIMEOUT_MS 1800000
expect_eq "…carrying the name" "1800000" "$(jq -r '.env.BASH_MAX_TIMEOUT_MS' "$S3")"

section "Group 4: env_get reads the file, and only the file"

S4="$TMP/get.json"
plant_settings_populated "$S4"
env_status "$S4" -- env_set BASH_MAX_TIMEOUT_MS 1800000
expect_eq "env_get prints the configured value" "1800000" \
  "$(env_run "$S4" -- env_get BASH_MAX_TIMEOUT_MS)"
expect_false "env_get exits non-zero for a name the file does not carry" \
  env_status "$S4" -- env_get CLAUDE_CODE_ENABLE_TODO_TOOLS
expect_eq "…and prints nothing" "" \
  "$(env_run "$S4" -- env_get CLAUDE_CODE_ENABLE_TODO_TOOLS)"

# A value live in the process must not make env_get answer yes: the next session would not have it.
expect_false "a name live in the process is still absent from the file" \
  env_status "$S4" CLAUDE_CODE_ENABLE_TODO_TOOLS=1 -- env_get CLAUDE_CODE_ENABLE_TODO_TOOLS

expect_false "env_get on a machine with no settings file exits non-zero" \
  env_status "$TMP/never-existed.json" -- env_get BASH_MAX_TIMEOUT_MS

section "Group 5: env_unset deletes exactly one name"

S5="$TMP/unset.json"
plant_settings_populated "$S5"
env_status "$S5" -- env_set BASH_MAX_TIMEOUT_MS 1800000
env_status "$S5" -- env_set CLAUDE_CODE_ENABLE_TODO_TOOLS 1

expect_true "env_unset succeeds" env_status "$S5" -- env_unset BASH_MAX_TIMEOUT_MS
expect_eq "…the name is gone" "" "$(jq -r '.env.BASH_MAX_TIMEOUT_MS // ""' "$S5")"
expect_eq "…the other bionic name is still there" "1" \
  "$(jq -r '.env.CLAUDE_CODE_ENABLE_TODO_TOOLS' "$S5")"
expect_eq "…and the foreign name is untouched" "x" "$(jq -r '.env.OTHER' "$S5")"

expect_true "the second delete succeeds too" \
  env_status "$S5" -- env_unset CLAUDE_CODE_ENABLE_TODO_TOOLS
expect_eq "…leaving the env object holding exactly the foreign name" '{"OTHER":"x"}' \
  "$(jq -c '.env' "$S5")"
expect_eq "…and permissions still whole" "auto" "$(jq -r '.permissions.defaultMode' "$S5")"

# The object goes when it empties: an `"env": {}` left behind reads like a bionic setting.
S6="$TMP/unset-empty.json"
plant_settings_no_env "$S6"
env_status "$S6" -- env_set CLAUDE_CODE_ENABLE_TODO_TOOLS 1
env_status "$S6" -- env_set BASH_MAX_TIMEOUT_MS 1800000
env_status "$S6" -- env_unset CLAUDE_CODE_ENABLE_TODO_TOOLS
env_status "$S6" -- env_unset BASH_MAX_TIMEOUT_MS
expect_eq "the env object is deleted once bionic's last name leaves it" "false" \
  "$(jq -r 'has("env")' "$S6")"
expect_eq "…and the document that carried it is otherwise unchanged" "0" \
  "$(jq -r '.permissions.allow | length' "$S6")"

expect_true "env_unset of a name that is not there succeeds" \
  env_status "$S6" -- env_unset BASH_MAX_TIMEOUT_MS
expect_true "env_unset on a machine with no settings file succeeds" \
  env_status "$TMP/never-existed-2.json" -- env_unset BASH_MAX_TIMEOUT_MS
expect_false "…and does not create one" test -f "$TMP/never-existed-2.json"

section "Group 6: env_live reads the process, and only the process"

S7="$TMP/live.json"
plant_settings_populated "$S7"
env_status "$S7" -- env_set BASH_MAX_TIMEOUT_MS 1800000

expect_eq "env_live prints the value the process actually carries" "1800000" \
  "$(env_run "$S7" BASH_MAX_TIMEOUT_MS=1800000 -- env_live BASH_MAX_TIMEOUT_MS)"
expect_false "env_live exits non-zero when the process does not carry it" \
  env_status "$S7" -- env_live BASH_MAX_TIMEOUT_MS
expect_eq "…and prints nothing" "" "$(env_run "$S7" -- env_live BASH_MAX_TIMEOUT_MS)"

# Configured-not-live (a restart fixes it) and live-not-configured (dies with the session) never answer for each other.
expect_true "configured and not live: the file says yes" \
  env_status "$S7" -- env_get BASH_MAX_TIMEOUT_MS
expect_false "…and the process says no" \
  env_status "$S7" -- env_live BASH_MAX_TIMEOUT_MS
expect_true "live and not configured: the process says yes" \
  env_status "$S7" CLAUDE_CODE_ENABLE_TODO_TOOLS=1 -- env_live CLAUDE_CODE_ENABLE_TODO_TOOLS
expect_false "…and the file says no" \
  env_status "$S7" CLAUDE_CODE_ENABLE_TODO_TOOLS=1 -- env_get CLAUDE_CODE_ENABLE_TODO_TOOLS

expect_true "a name exported empty is live" \
  env_status "$S7" BASH_MAX_TIMEOUT_MS= -- env_live BASH_MAX_TIMEOUT_MS

section "Group 7: the file's mode survives a write"

# A settings.json kept at 0600 must not come back at 0644; env.sh calls deps.sh's writer, so this is the only test of
# mode survival.
S8="$TMP/mode.json"
plant_settings_populated "$S8"
chmod 600 "$S8"
env_status "$S8" -- env_set BASH_MAX_TIMEOUT_MS 1800000
expect_eq "a 0600 settings file is still 0600 after env_set" "600" \
  "$(stat -f '%Lp' "$S8" 2>/dev/null || stat -c '%a' "$S8" 2>/dev/null)"
env_status "$S8" -- env_unset BASH_MAX_TIMEOUT_MS
expect_eq "…and after env_unset" "600" \
  "$(stat -f '%Lp' "$S8" 2>/dev/null || stat -c '%a' "$S8" 2>/dev/null)"

# `stat -L`, not `stat -f '%Lp'`: a symlinked settings.json reports the link's own mode. The link must survive the
# write: `_dep_settings_write_jq` resolves to the final target.
S8_DIR="$TMP/symlink-mode"; mkdir -p "$S8_DIR/dotfiles" "$S8_DIR/home"
plant_settings_populated "$S8_DIR/dotfiles/settings.json"
chmod 600 "$S8_DIR/dotfiles/settings.json"
ln -s "$S8_DIR/dotfiles/settings.json" "$S8_DIR/home/settings.json"
S8_LINK="$S8_DIR/home/settings.json"
env_status "$S8_LINK" -- env_set BASH_MAX_TIMEOUT_MS 1800000
expect_true "symlink arm: env_set really wrote through the link (not vacuous)" \
  bash -c 'jq -e ".env.BASH_MAX_TIMEOUT_MS == \"1800000\"" "$1" >/dev/null' _ "$S8_LINK"
expect_eq "a symlinked settings.json is published at its TARGET's 0600, never the link's 755" \
  "600" "$(stat -L -f '%Lp' "$S8_LINK" 2>/dev/null || stat -L -c '%a' "$S8_LINK" 2>/dev/null)"
expect_true "symlink arm: settings.json is STILL a symlink after env_set" test -L "$S8_LINK"
expect_eq "…and still points where it did" \
  "$S8_DIR/dotfiles/settings.json" "$(readlink "$S8_LINK")"
expect_true "…and it is the dotfiles TARGET that carries the new key, not a detached copy" \
  bash -c 'jq -e ".env.BASH_MAX_TIMEOUT_MS == \"1800000\"" "$1" >/dev/null' _ "$S8_DIR/dotfiles/settings.json"

# env.sh renames no tmp over a settings file of its own: the wall against a private writer.
expect_true "…it calls the pinned one by name" \
  /usr/bin/grep -q '_dep_settings_write_jq' "$ENV_SH"

section "Group 8: the three callers reach this file and not around it"

# One reader and one writer: a caller reaching into `.env` with its own jq is a second opinion. remove.sh is the
# documented exemption, its standalone door cannot source this file.
for caller in "$SETUP_SH" "$DOCTOR_SH"; do
  expect_eq "$(basename "$caller") reaches .env through no jq of its own" "" \
    "$(/usr/bin/grep -n '\.env\[\|\.env\.\|\.env //' "$caller" || true)"
done
# remove.sh's delete program is spelled once, as a named constant, so the pin has something to hold.
expect_true "remove.sh calls env_unset when the library is beside it" \
  /usr/bin/grep -q 'env_unset' "$REMOVE_SH"
expect_true "setup.sh sources env.sh" /usr/bin/grep -q 'env\.sh' "$SETUP_SH"
expect_true "doctor.sh sources env.sh" /usr/bin/grep -q 'env\.sh' "$DOCTOR_SH"

expect_true "setup.sh writes through env_set" /usr/bin/grep -q 'env_set' "$SETUP_SH"
expect_true "doctor.sh reads through env_get and env_live" \
  bash -c 'grep -q "env_get" "$1" && grep -q "env_live" "$1"' _ "$DOCTOR_SH"

expect_eq "setup.sh appends no CLAUDE_CODE_ENABLE_TODO_TOOLS export to a shell rc" "" \
  "$(/usr/bin/grep -n 'export CLAUDE_CODE_ENABLE_TODO_TOOLS' "$SETUP_SH" || true)"

finish
