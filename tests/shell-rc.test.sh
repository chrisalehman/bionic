#!/bin/bash
# SHELL RC RESOLVER — `shell_rc_file` (lib/shell.sh) is the one answer to which rc file bionic writes to; `_detect_shell_rc`
# (detect.sh) and `_rm_shell_rc` (remove.sh) must stay thin wrappers over it and agree with it for every $SHELL.
# Hermetic: HOME is a fixture directory. remove.sh runs roster code when sourced, so its function is extracted with awk.
# Usage: bash tests/shell-rc.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
SHELL_SH="${REPO}/payload/scripts/lib/shell.sh"
DETECT_SH="${REPO}/payload/scripts/lib/detect.sh"
REMOVE_SH="${REPO}/payload/scripts/remove.sh"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
FIXHOME="$TMP/home"
mkdir -p "$FIXHOME"

expect_true "payload/scripts/lib/shell.sh exists" test -f "$SHELL_SH"
expect_true "shell.sh passes bash -n" bash -n "$SHELL_SH"

section "Section 1: shell_rc_file itself, one resolver"

run_shell_rc_file() {  # <shell-basename-or-path> [BIONIC_SHELL_RC]
  HOME="$FIXHOME" SHELL="$1" BIONIC_SHELL_RC="${2:-}" \
    bash -c '. "$1"; shift; shell_rc_file' _ "$SHELL_SH" 2>/dev/null
}

expect_eq "1: zsh resolves to ~/.zshrc"          "$FIXHOME/.zshrc"  "$(run_shell_rc_file /bin/zsh)"
expect_eq "2: bash resolves to ~/.bashrc"        "$FIXHOME/.bashrc" "$(run_shell_rc_file /bin/bash)"
expect_eq "3: fish falls back to ~/.bashrc"      "$FIXHOME/.bashrc" "$(run_shell_rc_file /usr/bin/fish)"
expect_eq "4: an unrecognized shell falls back"  "$FIXHOME/.bashrc" "$(run_shell_rc_file /opt/weird/shell)"
expect_eq "5: BIONIC_SHELL_RC overrides everything" \
  "$TMP/override.rc" "$(run_shell_rc_file /bin/zsh "$TMP/override.rc")"

section "Section 2: both callers are THIN — they delegate, they do not reimplement"

# A caller that reimplemented the case split would still pass Sections 1 and 3, so the body is checked.
_extract_fn() {  # <file> <fn-name> -> the function's body, verbatim
  awk -v fn="$2" '
    $0 ~ "^" fn "\\(\\) \\{" { grab=1 }
    grab { print }
    grab && /^}/ { exit }
  ' "$1"
}

DETECT_FN_BODY="$(_extract_fn "$DETECT_SH" "_detect_shell_rc")"
REMOVE_FN_BODY="$(_extract_fn "$REMOVE_SH" "_rm_shell_rc")"

# The loader form is anchored to a line start so a comment that mentions the call is not a load.
expect_true "6: detect.sh sources lib/shell.sh" \
  grep -qE '/lib/shell\.sh"?$|shell\.sh"|^[[:space:]]*bionic_need[[:space:]]+shell\.sh[[:space:]]' "$DETECT_SH"
expect_true "7: remove.sh sources lib/shell.sh" \
  grep -qE '/lib/shell\.sh"?$|shell\.sh"' "$REMOVE_SH"

case "$DETECT_FN_BODY" in
  *shell_rc_file*) ok "8: _detect_shell_rc's body calls shell_rc_file" ;;
  *) no "8: _detect_shell_rc's body calls shell_rc_file" "body: $DETECT_FN_BODY" ;;
esac
case "$REMOVE_FN_BODY" in
  *shell_rc_file*) ok "9: _rm_shell_rc's body calls shell_rc_file" ;;
  *) no "9: _rm_shell_rc's body calls shell_rc_file" "body: $REMOVE_FN_BODY" ;;
esac

# detect.sh has no standalone door, so its caller is a pure delegate.
case "$DETECT_FN_BODY" in
  *'.zshrc'*|*'.bashrc'*) no "10: _detect_shell_rc no longer hand-rolls the zsh/bashrc split" "body: $DETECT_FN_BODY" ;;
  *) ok "10: _detect_shell_rc no longer hand-rolls the zsh/bashrc split" ;;
esac

# remove.sh has a standalone door and keeps its own fallback copy: the delegation must come before the fallback.
case "$REMOVE_FN_BODY" in
  *'declare -F shell_rc_file'*'.zshrc'*) ok "11: _rm_shell_rc tries the delegate before its standalone fallback" ;;
  *) no "11: _rm_shell_rc tries the delegate before its standalone fallback" "body: $REMOVE_FN_BODY" ;;
esac

section "Section 3: the two callers AGREE, for every shell shell_rc_file resolves"

run_detect_shell_rc() {  # <shell>
  HOME="$FIXHOME" SHELL="$1" BIONIC_SHELL_RC="" \
    bash -c '. "$1"; shift; _detect_shell_rc' _ "$DETECT_SH" 2>/dev/null
}

# remove.sh runs roster code when sourced, so its one function is extracted and evaluated alone.
run_rm_shell_rc() {  # <shell>
  HOME="$FIXHOME" SHELL="$1" BIONIC_SHELL_RC="" \
    bash -c '. "$1"; eval "$2"; _rm_shell_rc' _ "$SHELL_SH" "$REMOVE_FN_BODY" 2>/dev/null
}

for shell_path in /bin/zsh /bin/bash /usr/bin/fish /opt/weird/shell; do
  d="$(run_detect_shell_rc "$shell_path")"
  r="$(run_rm_shell_rc "$shell_path")"
  expect_eq "12/${shell_path##*/}: _detect_shell_rc and _rm_shell_rc agree" "$d" "$r"
done

finish
