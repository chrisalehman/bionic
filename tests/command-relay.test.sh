#!/bin/bash
# tests/command-relay.test.sh — the command-relay contract.
#
#   Group A  the shared voice-contract block and every rendered command file demand a FENCED code block (prose
#            collapses the leading whitespace item()/_doctor_cell align with), and render.sh --check finds no drift.
#   Group B  setup.sh's item() third field and the --all plan's verb lines print no line past the 100-column
#            budget. setup.sh is EXECUTED, not sourced (it has no sourcing guard); each long-path arm has a short twin.
#   Group C  the cut is a character cut under a UTF-8 locale, judged by iconv.
#
# Hermetic: PATH is /usr/bin:/bin, so bionic_cli_plugin_state and check_dep degrade to unknown/no with no network
# call; HOME is a fresh mktemp tree.
#
# Usage: bash tests/command-relay.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
PAYLOAD="${REPO}/payload"
SETUP_SH="${PAYLOAD}/scripts/setup.sh"
RENDER_SH="${REPO}/agents-src/render.sh"
WIDTH_SH="${PAYLOAD}/scripts/lib/width.sh"

# The column budget and its ruler come from the product, so the assertion moves with `BIONIC_LINE_WIDTH`.
# shellcheck source=/dev/null
. "$WIDTH_SH"

command -v jq >/dev/null 2>&1 || { echo "command-relay.test.sh: jq is required"; exit 1; }

# expect_all_lines_fit <label> <max-width> <text>: no line exceeds the budget in COLUMNS, measured by `bionic_cols`
# (lib/width.sh), the product's own ruler; a byte ruler condemns 3-byte glyphs that fit. B0 pins the ruler itself.
expect_all_lines_fit() {  # <label> <max-width> <text>
  local label="$1" max="$2" text="$3" longest=0 n
  while IFS= read -r line || [ -n "$line" ]; do
    n="$(bionic_cols "$line")"
    [ "$n" -gt "$longest" ] && longest="$n"
  done <<< "$text"
  if [ "$longest" -le "$max" ]; then ok "$label"; else no "$label" "longest line is ${longest} columns (budget ${max})"; fi
}

# An explicit /tmp template: macOS `mktemp -d` ignores TMPDIR and roots under /var/folders, 50-60 columns before any
# fixture byte, which would make the short arms need eliding.
TMP="$(mktemp -d "/tmp/cr.XXXXXX")"; trap 'rm -rf "$TMP"' EXIT

# Group A — the relay contract demands a fenced code block

expect_true "A5: render.sh --check finds no drift (templates, finals and manifest agree)" \
  bash "$RENDER_SH" --check

# Group B0 — the ruler and the truncator (lib/width.sh): every Group B assertion is measured with `bionic_cols`, so
# these pin it directly, each negative beside its positive.

ASCII_S='abcdefghij'                       # 10 bytes, 10 columns
GLYPH_S='✓ ✗ – — ≥ … ·'                    # 7 glyphs (six 3-byte, · is 2) + 6 spaces
expect_eq "B0a: bionic_cols counts a plain ASCII string as its length" \
  "10" "$(bionic_cols "$ASCII_S")"
expect_eq "B0b: bionic_cols counts each 3-byte glyph as one column" \
  "13" "$(bionic_cols "$GLYPH_S")"
# `wc -c`, not `${#GLYPH_S}`: that length is characters under UTF-8 and bytes under C, and this arm needs bytes (26 against 13).
expect_eq "B0c: and that is fewer columns than the string has bytes" \
  "26" "$(printf '%s' "$GLYPH_S" | wc -c | tr -d ' ')"

expect_eq "B0d: bionic_trunc leaves a string inside the budget untouched" \
  "$ASCII_S" "$(bionic_trunc "$ASCII_S" 20)"
expect_eq "B0e: bionic_trunc elides a string past the budget, to the budget" \
  "abcd…" "$(bionic_trunc "$ASCII_S" 5)"
expect_eq "B0f: an elided string measures exactly its budget in columns" \
  "5" "$(bionic_cols "$(bionic_trunc "$ASCII_S" 5)")"

expect_eq "B0g: the budget setup and doctor share is 100 columns" \
  "100" "$BIONIC_LINE_WIDTH"

# Group B — width truncation on setup's free-form fields

# A curated PATH: real jq/git/bash/coreutils, no claude/brew/npm/uv/pnpm/gh/node, so the plugin-state probes stay
# fast and network-free.
BIN_PATH="/usr/bin:/bin"

# One absolute path over 150 columns: any item() or plan verb line carrying it whole passes 100.
LONGSEG="$(printf 'segment-%.0s' $(seq 1 20))"

# <extra-env-assignment>... -- <setup.sh args...>: the `--` is this function's sentinel and never reaches `env`.
run_setup() {
  local envs=() args=() past_dash=0 a
  for a in "$@"; do
    if [ "$past_dash" = "0" ] && [ "$a" = "--" ]; then past_dash=1; continue; fi
    if [ "$past_dash" = "0" ]; then envs+=("$a"); else args+=("$a"); fi
  done
  env -i PATH="$BIN_PATH" HOME="$TMP/home" \
    BIONIC_PLUGIN_ROOT="$PAYLOAD" CLAUDE_PLUGIN_ROOT="$PAYLOAD" \
    "${envs[@]}" bash "$SETUP_SH" "${args[@]}" < /dev/null 2>&1
}

mkdir -p "$TMP/home"

# ── B1/B2: item()'s third field — the "environment" idempotence guard
# The fixture matches env.sh's ENV_KEYS, so the guard fires with no consent needed.
write_env_fixture() {  # <settings-file>
  mkdir -p "$(dirname "$1")"
  jq -n '{env: {CLAUDE_CODE_ENABLE_TODO_TOOLS: "1", BASH_MAX_TIMEOUT_MS: "1800000", CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS: "1", CLAUDE_CODE_DISABLE_AUTO_MEMORY: "1"}}' \
    > "$1"
}

SHORT_SETTINGS="$TMP/s.json"
write_env_fixture "$SHORT_SETTINGS"
SHORT_OUT="$(run_setup BIONIC_SETTINGS_FILE="$SHORT_SETTINGS" -- --only environment)"
expect_all_lines_fit "B1: --only environment, short path — every line fits 100 columns" "$BIONIC_LINE_WIDTH" "$SHORT_OUT"
expect_contains      "B2: --only environment, short path — full path shown, untouched" "$SHORT_SETTINGS" "$SHORT_OUT"
expect_absent  "B3: --only environment, short path — nothing needed eliding" "…" "$SHORT_OUT"

LONG_SETTINGS="$TMP/${LONGSEG}/${LONGSEG}/${LONGSEG}/settings.json"
write_env_fixture "$LONG_SETTINGS"
LONG_OUT="$(run_setup BIONIC_SETTINGS_FILE="$LONG_SETTINGS" -- --only environment)"
expect_all_lines_fit "B4: --only environment, long path — every line still fits 100 columns" "$BIONIC_LINE_WIDTH" "$LONG_OUT"
expect_contains      "B5: --only environment, long path — the field was elided" "…" "$LONG_OUT"
expect_absent  "B6: --only environment, long path — the untruncated path is gone" "$LONG_SETTINGS" "$LONG_OUT"

# ── B7/B8: item()'s third field — the "claude-proxy" idempotence guard
write_rc_fixture() {  # <rc-file>
  mkdir -p "$(dirname "$1")"
  {
    echo '# ─── bionic:rc:start ───'
    bash -c '. "$1"; rc_default claude-proxy' _ "${PAYLOAD}/scripts/lib/env.sh"
    echo '# ─── bionic:rc:end ───'
  } > "$1"
}

SHORT_RC="$TMP/r.zshrc"
write_rc_fixture "$SHORT_RC"
SHORT_RC_OUT="$(run_setup BIONIC_SHELL_RC="$SHORT_RC" -- --only claude-proxy)"
expect_all_lines_fit "B7: --only claude-proxy, short rc path — every line fits 100 columns" "$BIONIC_LINE_WIDTH" "$SHORT_RC_OUT"
expect_contains      "B8: --only claude-proxy, short rc path — full path shown, untouched" "$SHORT_RC" "$SHORT_RC_OUT"

LONG_RC="$TMP/${LONGSEG}/${LONGSEG}/${LONGSEG}/dot.zshrc"
write_rc_fixture "$LONG_RC"
LONG_RC_OUT="$(run_setup BIONIC_SHELL_RC="$LONG_RC" -- --only claude-proxy)"
expect_all_lines_fit "B9: --only claude-proxy, long rc path — every line still fits 100 columns" "$BIONIC_LINE_WIDTH" "$LONG_RC_OUT"
expect_contains      "B10: --only claude-proxy, long rc path — the field was elided" "…" "$LONG_RC_OUT"
expect_absent  "B11: --only claude-proxy, long rc path — the untruncated path is gone" "$LONG_RC" "$LONG_RC_OUT"

# ── B12: the --all plan's verb lines carry the same bound
# Neither file exists, so both items are pending and the verb lines print; stdin is closed, so consent is not asked
# and nothing mutates.
ALL_OUT="$(run_setup BIONIC_SETTINGS_FILE="$TMP/${LONGSEG}/${LONGSEG}/settings.json" \
                     BIONIC_SHELL_RC="$TMP/${LONGSEG}/${LONGSEG}/dot.zshrc" \
                     -- --all)"
expect_contains      "B13: --all plan reaches the environment/claude-proxy verb lines" "bionic would:" "$ALL_OUT"
expect_all_lines_fit "B14: --all plan, long paths pending — every line fits 100 columns" "$BIONIC_LINE_WIDTH" "$ALL_OUT"

# Group C — the cut is a CHARACTER cut, under the locale the product runs in
#
# Group B runs under `env -i` (C locale), where `${#s}` counts bytes, so a truncator that tests length in characters
# and cuts in bytes passes there and splits a glyph under UTF-8. This group sets the locale and moves the cut one
# column per iteration through accented characters, so a byte cut fails on two of three. `iconv -f UTF-8 -t UTF-8`
# is the oracle: it succeeds only for well-formed UTF-8.

# Bash `case` over the locale list, not `grep`: no `producer | grep -q` (the assertion-helper race rule), and the
# shell grep here is ugrep.
have_utf8_locale() {
  local l
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in en_US.UTF-8|en_US.utf8) return 0 ;; esac
  done <<< "$(locale -a 2>/dev/null)"
  return 1
}

if ! command -v iconv >/dev/null 2>&1; then
  no "C: iconv is required to validate encoding and is not on PATH"
elif ! have_utf8_locale; then
  no "C: an en_US.UTF-8 locale is required and this machine has none"
else
# 3-byte characters for the cut to cross, behind a pad that moves the cut one column per iteration.
  UTF8_ACC="$(printf 'é%.0s' $(seq 1 40))"
  UTF8_BAD=0; UTF8_ELIDED=0; UTF8_N=0
  for _pad_n in 0 1 2 3 4 5; do
    UTF8_PAD="$(printf 'x%.0s' $(seq 1 $((20 + _pad_n))))"
    UTF8_DIR="${TMP}/u${_pad_n}/${UTF8_PAD}${UTF8_ACC}"
    mkdir -p "$UTF8_DIR"
    UTF8_SETTINGS="${UTF8_DIR}/s.json"
    write_env_fixture "$UTF8_SETTINGS"
    UTF8_OUT="$(run_setup LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 \
                          BIONIC_SETTINGS_FILE="$UTF8_SETTINGS" -- --only environment)"
    UTF8_N=$((UTF8_N + 1))
    printf '%s' "$UTF8_OUT" | iconv -f UTF-8 -t UTF-8 >/dev/null 2>&1 || UTF8_BAD=$((UTF8_BAD + 1))
    case "$UTF8_OUT" in *…*) UTF8_ELIDED=$((UTF8_ELIDED + 1)) ;; esac
  done

# The positive the encoding arm needs: every run reached the truncator.
  expect_eq "C1: every UTF-8 offset drove a line that needed eliding" \
    "$UTF8_N" "$UTF8_ELIDED"
  expect_eq "C2: and every one of them is well-formed UTF-8" "0" "$UTF8_BAD"

# The cut is a cut: the untruncated path is gone and the budget holds where a glyph is one column.
  expect_absent "C3: the untruncated accented path is gone" "$UTF8_DIR" "$UTF8_OUT"
  expect_all_lines_fit "C4: and every line still fits the budget under UTF-8" \
    "$BIONIC_LINE_WIDTH" "$UTF8_OUT"
fi

finish
