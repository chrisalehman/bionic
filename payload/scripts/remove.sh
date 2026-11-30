#!/bin/bash
# remove.sh: consented teardown of what bionic put on a machine, one item at a time, each
# named before it is asked about. Never removed: .bionic/ trees, shared binaries, the pnpm store.
#
# Runs standalone, fetched to a machine whose plugin is gone, so it carries copies of the
# library functions it needs (tests/principles-item.test.sh holds them to the originals);
# with lib/ beside it the owner does the work. Only an explicit yes on stdin counts.
#   --list          print every item name this machine can be asked about, and exit.
#   --only <name>   ask about that one item; its yes consents to that item alone.
#   --all           print the plan of every item, and ask once over it.
#
# Roots, read at call time:
#   BIONIC_CLAUDE_HOME       ${CLAUDE_CONFIG_DIR:-~/.claude}
#   BIONIC_SETTINGS_FILE     <claude-home>/settings.json
#   BIONIC_SHELL_RC          ~/.zshrc or ~/.bashrc, per SHELL
#   BIONIC_PLUGIN_DATA_DIR   <claude-home>/plugins/data
#
# No grep, awk, sed, dirname or basename: a missing or shadowed tool must not report a dirty
# machine clean. jq is the one exception, and its absence is reported.

set -uo pipefail

# An unset HOME would root every default at /.
: "${HOME:?remove.sh: HOME is not set — cannot locate the configuration for this machine}"

# --- Roots

_rm_self_dir() {
  local self="${BASH_SOURCE[0]:-$0}"
  case "$self" in */*) echo "${self%/*}" ;; *) echo "." ;; esac
}

_rm_claude_home()      { echo "${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}"; }
_rm_settings_file()    { echo "${BIONIC_SETTINGS_FILE:-$(_rm_claude_home)/settings.json}"; }
_rm_plugin_data_dir()  { echo "${BIONIC_PLUGIN_DATA_DIR:-$(_rm_claude_home)/plugins/data}"; }

# Delegates to shell.sh shell_rc_file in payload mode; standalone carries its own copy.
_rm_shell_rc() {
  if declare -F shell_rc_file >/dev/null 2>&1; then
    shell_rc_file
    return
  fi
  if [ -n "${BIONIC_SHELL_RC:-}" ]; then echo "$BIONIC_SHELL_RC"; return; fi
  local shell_name="${SHELL:-/bin/bash}"
  case "${shell_name##*/}" in
    zsh) echo "$HOME/.zshrc" ;;
    *)   echo "$HOME/.bashrc" ;;
  esac
}

_rm_have() { command -v "${1:-}" >/dev/null 2>&1; }

# --- The route a declined item names
# The path is resolved, not composed: piped from curl there is no file to name, and then
# no route line is printed.

RM_SELF_CMD=""
_rm_resolve_self() {
  local self="${BASH_SOURCE[0]:-$0}" dir
  case "$self" in */*) ;; *) return 1 ;; esac
  dir="$(cd "${self%/*}" 2>/dev/null && pwd -P)" || return 1
  [ -f "${dir}/${self##*/}" ] || return 1
  RM_SELF_CMD="bash ${dir}/${self##*/}"
  return 0
}
_rm_resolve_self || RM_SELF_CMD=""

RM_YES_PIPE="printf 'y\\n' | "

_rm_answer_yes() {  # <name> — the route, or nothing when there is no path to name
  [ -n "$RM_SELF_CMD" ] || return 0
  printf 'answer yes to %s with: %s%s --only %s' "$1" "$RM_YES_PIPE" "$RM_SELF_CMD" "$1"
}

# --- The one item a --only run does; empty means every item. Items not done stay silent.

RM_ONLY=""
_rm_wants() { [ -z "$RM_ONLY" ] || [ "$RM_ONLY" = "$1" ]; }

# 1 once the user said yes to the plan --all printed: that page is the consent.
RM_ALL=0
# _dep_consent grants on SETUP_ALL or RM_ALL: both are zeroed so only this script sets them.
SETUP_ALL=0

# --- Copies of payload constants, for the standalone door

# detect.sh: the retired alias block markers.
RM_ALIAS_START='# ─── bionic:start ───'
RM_ALIAS_END='# ─── bionic:end ───'
BIONIC_ALIAS_START="$RM_ALIAS_START"
BIONIC_ALIAS_END="$RM_ALIAS_END"
# env.sh: the live rc block markers, byte-equal to RC_START / RC_END (tests/rc-item-1.test.sh).
RM_RC_START='# ─── bionic:rc:start ───'
RM_RC_END='# ─── bionic:rc:end ───'
# env.sh: every body bionic wrote in that block. In payload mode env.sh replaces these.
rc_default() {  # <item> — prints the body, one line per line, exit 1 if the item is not bionic's
  case "${1:-}" in
    claude-proxy) printf '%s\n' \
      'unalias claude 2>/dev/null || true' \
      'claude() {' \
      '  local r; r="$(git rev-parse --show-toplevel 2>/dev/null)" || r=""' \
      "  if [ -n \"\$r\" ] && grep -Eqs '\"name\" *: *\"bionic\"' \"\$r/payload/.claude-plugin/plugin.json\"" \
      '  then set -- --plugin-dir "$r/payload" "$@"; fi' \
      '  command claude --allow-dangerously-skip-permissions "$@"' \
      '}' ;;
    *)            return 1 ;;
  esac
  return 0
}

rc_earlier() {  # <item> <n> — prints the nth earlier body, rc 1 when there is none
  case "${1:-}:${2:-}" in
    # 48b37383 (2026-08-22) until 40be1c30: the flag that started the session in bypass.
    claude-proxy:1) printf '%s\n' 'claude() { command claude --dangerously-skip-permissions "$@"; }' ;;
    # 40be1c30 (2026-08-27) until 484afee2 (wave-27 T75), which put `unalias` above it.
    claude-proxy:2) printf '%s\n' 'claude() { command claude --allow-dangerously-skip-permissions "$@"; }' ;;
    # 484afee2 (wave-27 T75) until wave-36 T1, which put the checkout's --plugin-dir in front.
    claude-proxy:3) printf '%s\n' 'unalias claude 2>/dev/null || true' 'claude() { command claude --allow-dangerously-skip-permissions "$@"; }' ;;
    *) return 1 ;;
  esac
  return 0
}
# env.sh: the working-principles markers, byte-equal to PRINCIPLES_START / PRINCIPLES_END.
RM_PRINCIPLES_START='<!-- bionic:principles:start -->'
RM_PRINCIPLES_END='<!-- bionic:principles:end -->'
# The retired env block markers: setup no longer writes it, so only this script spells them.
RM_ENV_START='# ─── bionic:env:start ───'
RM_ENV_END='# ─── bionic:env:end ───'
BIONIC_ENV_START="$RM_ENV_START"
BIONIC_ENV_END="$RM_ENV_END"
# env.sh: the names bionic owns in settings.json env (tests/env.test.sh holds them to ENV_KEYS),
# and the jq program that deletes one.
RM_ENV_KEYS='CLAUDE_CODE_ENABLE_TODO_TOOLS BASH_MAX_TIMEOUT_MS CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS CLAUDE_CODE_DISABLE_AUTO_MEMORY'
RM_ENV_UNSET_JQ='if has("env") then (.env |= del(.[$k])) | (if (.env | length) == 0 then del(.env) else . end) else . end'
# detect.sh: a line that mentions the retired alias; bionic_legacy_alias_ours says which is ours.
BIONIC_LEGACY_ALIAS_PATTERN='alias claude=.*dangerously-skip-permissions'
# detect.sh: a line that mentions the export; bionic_todo_export_ours says which is ours.
BIONIC_TODO_EXPORT_PATTERN='export[[:space:]]+CLAUDE_CODE_ENABLE_TODO_TOOLS'
# from detect.sh: the substring that puts a managed-hook entry on the legacy channel
RM_LEGACY_HOOK_SUBSTR='.claude/hooks/'
# detect.sh: the one skill the retired installer rendered. One name, never a wildcard: a
# wildcard would delete directories no one decided about.
RM_LEGACY_SKILL_NAME='canonical-sdlc'
# deps.sh: the default permission mode; payload mode reads the owner value at call time.
_rm_default_mode() { echo "${BIONIC_DEFAULT_PERMISSION_MODE:-auto}"; }

# deps.sh: the retired permission block sentinels, verbatim: they are what the files hold.
RM_PERMISSION_BLOCK_BEGIN_PREFIX='Bash(: bionic-profile-begin version='
RM_PERMISSION_BLOCK_END='Bash(: bionic-profile-end)'

# --- Mode

RM_LIB_DIR="$(_rm_self_dir)/lib"
RM_MODE=standalone
if [ -f "${RM_LIB_DIR}/deps.sh" ]; then
  # shellcheck source=/dev/null
  . "${RM_LIB_DIR}/deps.sh" && RM_MODE=payload
fi
# env.sh owns the names and the delete; standalone falls back to its own jq copy.
if [ "$RM_MODE" = "payload" ] && [ -f "${RM_LIB_DIR}/env.sh" ]; then
  # shellcheck source=/dev/null
  . "${RM_LIB_DIR}/env.sh"
  # markers.sh: the walk rc_unset and principles_unset strip through.
  # shellcheck source=/dev/null
  . "${RM_LIB_DIR}/markers.sh"
fi
# detect.sh. A hook or agent copy is bionic leftover only when this payload ships one by that
# name, so those items are payload-only and silent standalone.
if [ "$RM_MODE" = "payload" ] && [ -f "${RM_LIB_DIR}/detect.sh" ]; then
  # shellcheck source=/dev/null
  . "${RM_LIB_DIR}/detect.sh"
fi
if [ "$RM_MODE" = "payload" ] && [ -f "${RM_LIB_DIR}/shell.sh" ]; then
  # shellcheck source=/dev/null
  . "${RM_LIB_DIR}/shell.sh"
fi

# --- Outcome records

RM_REMOVED=0
RM_CLEAN=0
RM_SKIPPED=0
RM_SKIPPED_LIST=""
RM_NOT_CHECKED=0
RM_NOT_CHECKED_LIST=""
RM_LEFTOVERS=""
# Tool rows left for the user: counted in no tally that decides the exit or the finisher.
RM_BYHAND_LIST=""

_rm_removed() { RM_REMOVED=$((RM_REMOVED + 1)); echo "  ✓ ${1}"; }
_rm_clean()   { RM_CLEAN=$((RM_CLEAN + 1));     echo "  ✓ ${1} — already clean"; }
# <rc> is the caller $? from _rm_consent: 1 an explicit no, 2 EOF. Both land in Skipped,
# under different leading words.
_rm_skipped() {  # <rc> <name> <what was left>
  local rc="$1" name="$2" what="$3" route verb
  route="$(_rm_answer_yes "$name")"
  RM_SKIPPED=$((RM_SKIPPED + 1))
  if [ -n "$route" ]; then
    RM_SKIPPED_LIST="${RM_SKIPPED_LIST}    ⚠ ${what} — ${route}"$'\n'
  else
    RM_SKIPPED_LIST="${RM_SKIPPED_LIST}    ⚠ ${what}"$'\n'
  fi
  if [ "$rc" = "2" ]; then verb="not asked"; else verb="declined"; fi
  echo "  ${verb} — ${what} left in place."
  [ -n "$route" ] && echo "  ${route}"
  return 0
}
# Not clean, not declined: the check never ran. Its own tally and list, so the summary books
# no choice nobody made.
_rm_not_checked() {  # <what was not checked> <why, in the user's terms>
  RM_NOT_CHECKED=$((RM_NOT_CHECKED + 1))
  RM_NOT_CHECKED_LIST="${RM_NOT_CHECKED_LIST}    ⚠ ${1} — not checked: ${2}"$'\n'
  echo "  not checked — ${2}"
  return 0
}
_rm_leftover() { RM_LEFTOVERS="${RM_LEFTOVERS}    ✗ ${1}"$'\n'; echo "  ⚠ ${1}"; }
_rm_print_byhand() {
  [ -n "$RM_BYHAND_LIST" ] || return 0
  echo "  left for you to remove by hand:"
  printf '%s' "$RM_BYHAND_LIST"
  echo ""
}

# --- Consent
# Shaped as deps.sh _dep_consent: only an explicit yes counts; EOF counts as no.

_rm_consent() {  # <prompt> -> 0 yes, 1 an explicit no, 2 EOF (nobody there to ask)
  local prompt="$1" answer=""
  [ "$RM_ALL" = "1" ] && return 0
  printf '  %s [y/N] ' "$prompt"
  IFS= read -r answer || { echo ""; return 2; }
  echo ""
  case "$answer" in y|Y|yes|YES|Yes) return 0 ;; *) return 1 ;; esac
}

# --- File helpers

# Whole-file read that keeps the trailing newline a rewrite must reproduce.
_rm_slurp_into() {  # <varname> <file>
  local __rm_var="$1" __rm_file="$2" __rm_text
  [ -f "$__rm_file" ] || return 1
  IFS= read -r -d '' __rm_text < "$__rm_file" || true
  printf -v "$__rm_var" '%s' "$__rm_text"
}

# --- Writing through a symlink
# mv would replace a symlink, leaving a dotfiles copy holding what this run removed, so every
# writer writes the final target. One hop at a time, as macOS has no readlink -f; a hop cap
# ends a loop. With no readlink the path is written as given. The same bytes as deps.sh.
bionic_link_target() {  # <path> — the final target of a symlink chain, else <path>
  local p="${1:-}" link dir n=0
  while [ -L "$p" ] && [ "$n" -lt 40 ]; do
    link="$(readlink "$p" 2>/dev/null)" || break
    [ -n "$link" ] || break
    case "$link" in
      /*) p="$link" ;;
      *)  dir="${p%/*}"; [ "$dir" = "$p" ] && dir="."; p="${dir}/${link}" ;;
    esac
    n=$((n + 1))
  done
  printf '%s\n' "$p"
}

# Writes settings.json through its link at its own mode: umask 077 and the chmod come before
# the mv. stat is spelled BSD and GNU; no stat writes without chmod. [ -e ] catches a dangling
# link, where BSD stat -L reports 755. A stale tmp is removed, not truncated.
_rm_write() {  # <file> <content> <trailing-newline 0|1>
  local file content="$2" nl="$3" tmp mode
  file="$(bionic_link_target "$1")"
  tmp="${file}.bionic.tmp"
  mode="$(stat -L -f '%Lp' "$file" 2>/dev/null || stat -L -c '%a' "$file" 2>/dev/null)"
  [ -e "$file" ] || mode=""
  rm -f "$tmp"
  if [ "$nl" = "1" ]; then (umask 077; printf '%s\n' "$content" > "$tmp"); else (umask 077; printf '%s' "$content" > "$tmp"); fi
  [ -n "$mode" ] && chmod "$mode" "$tmp"
  mv "$tmp" "$file" || return 1
  return 0
}

# Matches and rewrites are bash [[ =~ ]] and case, never grep, awk or sed.

_rm_file_has_literal() {  # <file> <string>
  local file="$1" needle="$2" text
  [ -f "$file" ] || return 1
  _rm_slurp_into text "$file" || return 1
  case "$text" in *"$needle"*) return 0 ;; *) return 1 ;; esac
}

# A whole line: a marker quoted inside prose is not one.
_rm_file_has_line() {  # <file> <line>
  local file="$1" want="$2" line
  [ -f "$file" ] || return 1
  while IFS= read -r line || [ -n "$line" ]; do
    [ "$line" = "$want" ] && return 0
  done < "$file"
  return 1
}

# A whole start or end line, so unpaired markers still reach their item.
_rm_file_has_marker() {  # <file> <start> <end>
  _rm_file_has_line "$1" "$2" || _rm_file_has_line "$1" "$3"
}

# Copies, line for line, of detect.sh, markers.sh and shell.sh functions of the same names:
# which rc line is bionic and whether it may go. tests/principles-item.test.sh and
# tests/rc-item-1.test.sh hold them.
bionic_rc_line_bare() {  # <line> — sets BIONIC_RC_BARE: blanks at either end and one trailing CR dropped
  local LC_ALL=C l="$1"
  l="${l#"${l%%[![:blank:]]*}"}"
  l="${l%"${l##*[![:blank:]]}"}"
  l="${l%$'\r'}"
  l="${l%"${l##*[![:blank:]]}"}"
  BIONIC_RC_BARE="$l"
}

bionic_legacy_alias_ours() {  # <line> — rc 0 when bionic wrote it
  case "$1" in *"--dangerously-skip-permissions'"*) ;; *) return 1 ;; esac
  local LC_ALL=C l p hi=$'\200'-$'\377'
  bionic_rc_line_bare "$1"; l="$BIONIC_RC_BARE"
  case "$l" in
    # claude-bootstrap.sh 6e953055 (2026-03-22), bare, `printf '\n%s\n' "$ALIAS_LINE"`,
    # until e012f966 (2026-03-28) wrote the same line inside the markers.
    "alias claude='claude --dangerously-skip-permissions'") return 0 ;;
    # claude-bootstrap.sh e178aecc (2026-03-14) until 6e953055, the same append with
    # `CLAUDE_BIN="$(command -v claude)"` as <P>: that machine's path to claude, or
    # empty where none was on PATH. One template (A-orch-93, amended by A-orch-117):
    # P empty, or absolute with `claude` as its last component, every character a
    # letter, a digit or one of `/ . _ - + @ % , : = ~`. A byte above 0x7f counts as
    # a letter (no shell metacharacter is one); a pipe, `&`, `<`, `>`, a parenthesis,
    # white space, a quote, `$`, a backquote or `;` is not a path bionic wrote.
    "alias claude='"*" --dangerously-skip-permissions'")
      p="${l#"alias claude='"}"; p="${p%" --dangerously-skip-permissions'"}"
      [ -z "$p" ] && return 0
      case "$p" in /claude|/*/claude) ;; *) return 1 ;; esac
      case "$p" in *[!A-Za-z0-9/._+@%,:=~${hi}-]*) return 1 ;; esac
      return 0 ;;
  esac
  return 1
}

bionic_block_body() {  # <start marker> — the body bionic wrote after it, empty for any other
  case "$1" in
    "$BIONIC_ALIAS_START") printf '%s\n' "alias claude='claude --dangerously-skip-permissions'" ;;
    "$BIONIC_ENV_START")   printf '%s\n' "export CLAUDE_CODE_ENABLE_TODO_TOOLS=1" ;;
  esac
}

bionic_todo_export_ours() {  # <line> — rc 0 when it is the text bionic wrote
  case "$1" in *CLAUDE_CODE_ENABLE_TODO_TOOLS*) ;; *) return 1 ;; esac
  local LC_ALL=C
  bionic_rc_line_bare "$1"
  [ "$BIONIC_RC_BARE" = "export CLAUDE_CODE_ENABLE_TODO_TOOLS=1" ]
}

bionic_legacy_alias_lines() {  # <file>
  bionic_rc_lines "$1" bionic_legacy_alias_ours "$BIONIC_LEGACY_ALIAS_PATTERN" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END"
}

bionic_todo_export_lines() {  # <file>
  bionic_rc_candidates "$1" bionic_todo_export_ours "$BIONIC_TODO_EXPORT_PATTERN"
}

bionic_rc_left_reason() {  # <why> <rc>
  case "$1" in
    ok)       printf "where removing it would change your own code\n" ;;
    no-shell) printf "left: %s, the shell that reads that file, is not installed, so bionic cannot check\n" "$(bionic_rc_shell "$2")" ;;
    no-parse) printf "left: the file does not parse as it is (%s -n), so bionic cannot check\n" "$(bionic_rc_shell "$2")" ;;
    hand)     printf "outside bionic's markers, and bionic takes out only what stands between them\n" ;;
    changed)  printf "changed since bionic wrote it\n" ;;
    *)        printf "left: bionic could not stage a copy to check\n" ;;
  esac
}

bionic_line_numbers_words() {  # <n>,<n>…
  case "$1" in
    *,*) printf 'lines %s\n' "${1//,/, }" ;;
    *)   printf 'line %s\n' "$1" ;;
  esac
}

bionic_rc_shell() {  # <rc> — zsh or bash
  local shell_name="${SHELL:-/bin/bash}"
  case "${1##*/}" in
    .zshrc)  echo zsh ;;
    .bashrc) echo bash ;;
    *) case "${shell_name##*/}" in zsh) echo zsh ;; *) echo bash ;; esac ;;
  esac
}

bionic_rc_candidates() {  # <file> <predicate> <ere> [<start> <end>] — `cand=<n>,<n> theirs=<n>,<n>`
  local LC_ALL=C file="$1" pred="$2" ere="$3" start="${4:-}" end="${5:-}" line n=0 cand="" theirs="" inside=0
  if [ -f "$file" ]; then
    while IFS= read -r line || [ -n "$line" ]; do
      n=$((n + 1))
      if [ -n "$start" ]; then
        if [ "$line" = "$start" ]; then inside=1; continue; fi
        if [ "$line" = "$end" ]; then inside=0; continue; fi
        [ "$inside" = "1" ] && continue
      fi
      if "$pred" "$line"; then cand="${cand}${cand:+,}${n}"
      elif [ -n "$ere" ] && [[ "$line" =~ $ere ]]; then theirs="${theirs}${theirs:+,}${n}"; fi
    done < "$file"
  fi
  printf 'cand=%s theirs=%s\n' "$cand" "$theirs"
}

bionic_rc_lines() {  # <file> <predicate> <ere> [<start> <end>] — `ours= bound=<n>,<n> why=hand theirs=<n>,<n>`
  local scan cand
  scan="$(bionic_rc_candidates "$1" "$2" "$3" "${4:-}" "${5:-}")"
  cand="${scan#cand=}"; cand="${cand%% *}"
  printf 'ours= bound=%s why=hand theirs=%s\n' "$cand" "${scan#* theirs=}"
}

# The staged copies live in a fresh 0700 directory of 0600 files, removed on return, EXIT,
# HUP, INT and TERM. rc 3, <command> not run, when no directory can be made.
bionic_rc_staged() {  # <command...>
  (
    umask 077
    BIONIC_RC_DIR="$(mktemp -d "${TMPDIR:-/tmp}/bionic-rc.XXXXXX" 2>/dev/null)" || exit 3
    [ -n "$BIONIC_RC_DIR" ] && [ -d "$BIONIC_RC_DIR" ] || exit 3
    trap 'rm -rf "$BIONIC_RC_DIR"' EXIT
    trap 'exit 129' HUP; trap 'exit 130' INT; trap 'exit 143' TERM
    "$@"
  )
}

bionic_rc_block_alone() {  # <file> <first> <last> — `alone=<yes|no> why=<ok|no-shell|no-parse|no-stage>`
  local file="$1" bin
  bin="$(command -v "$(bionic_rc_shell "$file")" 2>/dev/null)" || bin=""
  if [ -z "$bin" ]; then printf 'alone=no why=no-shell\n'; return 0; fi
  bionic_rc_staged bionic_rc_block_staged "$bin" "$file" "$2" "$3" \
    || printf 'alone=no why=no-stage\n'
}

bionic_rc_block_staged() {  # <shell> <file> <first> <last> — bionic_rc_block_alone's decision, inside bionic_rc_staged
  local bin="$1" file="$2" st="$BIONIC_RC_DIR/rc" n="$3" lines="" alone=no
  if ! bionic_rc_try "$bin" "$file" "$st" ""; then printf 'alone=no why=no-parse\n'; return 0; fi
  while [ "$n" -le "$4" ]; do lines="${lines}${lines:+,}${n}"; n=$((n + 1)); done
  bionic_rc_try "$bin" "$file" "$st" "$lines" && alone=yes
  printf 'alone=%s why=ok\n' "$alone"
}

# One staged copy of <file>, the lines <drop> names left out, and whether <shell>
# parses it. Never the user's file, never run.
bionic_rc_try() {  # <shell> <file> <staged> <drop n,n> — rc 0 when the copy parses
  LC_ALL=C awk -v drop=",$4," '
    index(drop, "," NR ",") { next }
    { print }' "$2" > "$3" 2>/dev/null || return 2
  bionic_rc_parses "$1" "$3"
}

# Parses when -n writes nothing to stderr and exits 0; for zsh 0 or 1, since zsh -n leaves 1
# after a negated last pipeline.
bionic_rc_parses() {  # <shell> <staged>
  local err rc
  case "${1##*/}" in
    zsh) err="$(BASH_ENV= ENV= "$1" -f -n "$2" 2>&1 >/dev/null </dev/null)"; rc=$?; [ "$rc" -le 1 ] || return 1 ;;
    *)   err="$(BASH_ENV= ENV= "$1" -n "$2" 2>&1 >/dev/null </dev/null)" || return 1 ;;
  esac
  [ -z "$err" ]
}

# The mode of the resolved target, for the rewriters below: mv replaces the inode, and an rc
# kept at 0600 can hold secrets. -L reads the target, not the link 755; [ -e ] turns a
# dangling link into empty. Empty when stat is absent: write, do not chmod.
_rm_mode_of() {  # <file> — the mode of what <file> RESOLVES to, empty if unknowable
  local mode
  mode="$(stat -L -f '%Lp' "$1" 2>/dev/null || stat -L -c '%a' "$1" 2>/dev/null)"
  [ -e "$1" ] || mode=""
  printf '%s' "$mode"
}

# Creates the tmp at 0600 under umask 077, removing any stale one first; the caller writes
# it, and _rm_publish_tmp widens it only at the rename.
_rm_stage_tmp() {  # <tmp> — created empty at 0600; the caller writes, then publishes
  local tmp="$1"
  rm -f "$tmp"
  (umask 077; : > "$tmp") || return 1
  return 0
}

# Widens <tmp> to the mode of <file> (the resolved target) and renames it over <file>.
_rm_publish_tmp() {  # <tmp> <file>
  local tmp="$1" file="$2" mode
  mode="$(_rm_mode_of "$file")"
  [ -n "$mode" ] && chmod "$mode" "$tmp"
  mv "$tmp" "$file"
}

# Copies of markers.sh markers_check and _markers_rewrite. The strip drops a marked block and
# the one blank line above it (keep holds that line). Exit 0 stripped, 1 a write failed, 2 the
# markers do not pair, 3 read-only; on non-zero the file is unchanged.
_rm_marker_faults() {  # <file> <start> <end> — the copy of markers.sh `markers_check`
  local file="$1" start="$2" end="$3" line n=0 open=0 first=0 bad=0
  [ -f "$file" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    if [ "$line" = "$start" ]; then
      if [ "$open" != "0" ]; then
        printf 'line %s: a second start marker inside the block opened at line %s\n' "$n" "$open"; bad=1; continue
      fi
      if [ "$first" != "0" ]; then
        printf 'line %s: a second block (the first starts at line %s)\n' "$n" "$first"; bad=1
      else
        first="$n"
      fi
      open="$n"
    elif [ "$line" = "$end" ]; then
      if [ "$open" = "0" ]; then
        printf 'line %s: an end marker with no start marker before it\n' "$n"; bad=1; continue
      fi
      open=0
    fi
  done < "$file"
  if [ "$open" != "0" ]; then
    printf 'line %s: a start marker with no end marker after it\n' "$open"; bad=1
  fi
  [ "$bad" = "0" ] || return 2
  return 0
}

_rm_strip_walk() {  # <file> <start> <end> <keep> — the lines that stay, to stdout; rc 1 on a failed write
  local file="$1" start="$2" end="$3" keep="$4" line skip=0 pending=0 nl
  # Each line keeps its own terminator: a last line with no newline gets none added.
  while :; do
    nl=1
    IFS= read -r line || { [ -n "$line" ] || break; nl=0; }
    if [ "$line" = "$start" ]; then
      skip=1
      if [ "$pending" = "1" ] && [ "$keep" = "keep" ]; then printf '\n' || return 1; fi
      pending=0; continue
    fi
    if [ "$line" = "$end" ];   then skip=0; continue; fi
    [ "$skip" = "1" ] && continue
    if [ "$pending" = "1" ]; then printf '\n' || return 1; pending=0; fi
    if [ -z "$line" ]; then pending=1; continue; fi
    printf '%s' "$line" || return 1
    if [ "$nl" = "1" ]; then printf '\n' || return 1; fi
  done < "$file"
  if [ "$pending" = "1" ]; then printf '\n' || return 1; fi
  return 0
}

# Copy of markers.sh markers_regular: rc 4, and what the path is, when it is not a readable
# regular text file, a link to one, or nothing.
_rm_regular() {  # <file>
  if [ -L "$1" ] && [ ! -e "$1" ]; then printf 'a link to %s, which does not exist\n' "$(bionic_link_target "$1")"; return 4; fi
  [ -e "$1" ] || return 0
  if [ -f "$1" ]; then
    if [ ! -r "$1" ]; then printf 'unreadable: bionic has no permission to read it\n'; return 4; fi
    if ! LC_ALL=C tr -d '\000' < "$1" | cmp -s - "$1"; then printf 'not text: it holds a NUL byte\n'; return 4; fi
    return 0
  fi
  if [ -d "$1" ] && [ -L "$1" ]; then printf 'a link to a directory\n'
  elif [ -d "$1" ]; then printf 'a directory\n'
  else printf 'not a regular file\n'; fi
  return 4
}

_rm_strip_marker_block() {  # <file> <start-line> <end-line> [keep]
  local file="$1" start="$2" end="$3" keep="${4:-}" target
  _rm_regular "$file" >/dev/null || return 4
  target="$(bionic_link_target "$file")"
  local tmp="${target}.bionic.tmp"
  [ -r "$file" ] || return 1
  if [ -e "$target" ] && [ ! -w "$target" ]; then return 3; fi
  _rm_marker_faults "$file" "$start" "$end" >/dev/null || return 2
  _rm_stage_tmp "$tmp" || return 1
  _rm_strip_walk "$file" "$start" "$end" "$keep" >> "$tmp" || { rm -f "$tmp"; return 1; }
  _rm_publish_tmp "$tmp" "$target" || { rm -f "$tmp"; return 1; }
  return 0
}

# The lines of <rc> that mention <what> and stay, named by number: lines bionic wrote whose removal
# would change the user code or could not be checked (bound), and lines bionic did not write
# (theirs). rc 1 when there is none.
_rm_rc_lines_left() {  # <rc> <scan> <what it mentions>
  local bound why theirs words verb said=1
  bound="${2#* bound=}"; bound="${bound%% *}"
  why="${2#* why=}"; why="${why%% *}"
  theirs="${2#* theirs=}"
  if [ -n "$bound" ]; then
    words="$(bionic_line_numbers_words "$bound")"
    case "$words" in lines*) verb=are ;; *) verb=is ;; esac
    echo "  ${words} of ${1} ${verb} bionic's line, $(bionic_rc_left_reason "$why" "$1"): it is left as it is — edit it by hand"
    said=0
  fi
  if [ -n "$theirs" ]; then
    words="$(bionic_line_numbers_words "$theirs")"
    case "$words" in lines*) verb=are ;; *) verb=is ;; esac
    echo "  ${words} of ${1} ${verb} not in a form bionic wrote: it mentions ${3} and is left as it is — edit it by hand if you want it gone"
    said=0
  fi
  return "$said"
}

# Copy of markers.sh markers_block_alone: a retired block goes only when, as a unit, it stands
# as commands of its own.
_rm_block_alone() {  # <file> <start> <end>
  local line n=0 first="" last="" body="" want=""
  if declare -F bionic_block_body >/dev/null 2>&1; then want="$(bionic_block_body "$2")"; fi
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    if [ -z "$first" ] && [ "$line" = "$2" ]; then first="$n"
    elif [ -n "$first" ] && [ -z "$last" ] && [ "$line" = "$3" ]; then last="$n"
    elif [ -n "$first" ] && [ -z "$last" ]; then body="${body}${line}"$'\n'; fi
  done < "$1"
  if [ -z "$first" ] || [ -z "$last" ]; then printf 'alone=no why=ok first= last=\n'; return 0; fi
  if [ -z "$want" ] || [ "$body" != "${want}"$'\n' ]; then
    printf 'alone=no why=changed first=%s last=%s\n' "$first" "$last"; return 0
  fi
  printf '%s first=%s last=%s\n' "$(bionic_rc_block_alone "$1" "$first" "$last")" "$first" "$last"
}

_rm_block_left() {  # <rc> <answer> <what the block is>
  local why words
  why="${2#* why=}"; why="${why%% *}"
  words="${2#* first=}"; words="lines ${words%% *} to ${2##* last=}"
  echo "  ${words} of ${1} are ${3}, $(bionic_rc_left_reason "$why" "$1"): it is left as it is — edit it by hand"
}

# What the environment item leaves in the rc, by number: a block whose removal would change
# user code; with no markers, any line that mentions the export. rc 1 when there is none.
_rm_env_left() {  # <rc>
  local scan cand theirs words verb said=1 alone
  [ -f "$1" ] || return 1
  if _rm_file_has_marker "$1" "$RM_ENV_START" "$RM_ENV_END"; then
    _rm_marker_faults "$1" "$RM_ENV_START" "$RM_ENV_END" >/dev/null || return 1
    alone="$(_rm_block_alone "$1" "$RM_ENV_START" "$RM_ENV_END")"
    case "$alone" in alone=yes*) return 1 ;; esac
    _rm_block_left "$1" "$alone" "bionic's retired environment block"
    return 0
  fi
  scan="$(bionic_todo_export_lines "$1")"
  cand="${scan#cand=}"; cand="${cand%% *}"; theirs="${scan#* theirs=}"
  if [ -n "$cand" ]; then
    words="$(bionic_line_numbers_words "$cand")"
    case "$words" in lines*) verb=are ;; *) verb=is ;; esac
    echo "  ${words} of ${1} ${verb} the CLAUDE_CODE_ENABLE_TODO_TOOLS export outside bionic's markers: bionic wrote it only between them, so it is left as it is — edit it by hand if you want it gone"
    said=0
  fi
  if [ -n "$theirs" ]; then
    words="$(bionic_line_numbers_words "$theirs")"
    case "$words" in lines*) verb=are ;; *) verb=is ;; esac
    echo "  ${words} of ${1} ${verb} not in a form bionic wrote: it mentions CLAUDE_CODE_ENABLE_TODO_TOOLS and is left as it is — edit it by hand if you want it gone"
    said=0
  fi
  return "$said"
}

# The bare alias lines and the mentions, by number: never taken out.
_rm_alias_bare_left() {
  _rm_rc_lines_left "$RC_FILE" "$(bionic_legacy_alias_lines "$RC_FILE")" "the retired alias"
}

_rm_legacy_alias_not_ours() {  # <rc>
  local alone
  if _rm_file_has_marker "$1" "$RM_ALIAS_START" "$RM_ALIAS_END" \
     && _rm_marker_faults "$1" "$RM_ALIAS_START" "$RM_ALIAS_END" >/dev/null; then
    alone="$(_rm_block_alone "$1" "$RM_ALIAS_START" "$RM_ALIAS_END")"
    case "$alone" in alone=yes*) ;; *) _rm_block_left "$1" "$alone" "bionic's legacy alias block" ;; esac
  fi
  _rm_rc_lines_left "$1" "$(bionic_legacy_alias_lines "$1")" "the retired alias"
}

# rc 0 when the alias block or the line bionic wrote is there and the rc is read-only.
_rm_legacy_alias_read_only() {  # <rc>
  local target
  [ -f "$1" ] || return 1
  target="$(bionic_link_target "$1")"
  [ -e "$target" ] && [ ! -w "$target" ] || return 1
  if _rm_file_has_marker "$1" "$RM_ALIAS_START" "$RM_ALIAS_END"; then
    _rm_marker_faults "$1" "$RM_ALIAS_START" "$RM_ALIAS_END" >/dev/null
    return
  fi
  return 1
}

# Why a marker strip refused; the file is as it was.
_rm_strip_why() {  # <rc> <file>
  case "${1:-}" in
    2) echo "bionic's markers in ${2} do not pair up, so bionic cannot tell which lines are its own — fix them by hand" ;;
    3) echo "${2} is read-only, and bionic leaves a file you made read-only alone" ;;
    4) echo "${2} is $(_rm_regular "$2"); bionic reads and writes only a regular text file it can read" ;;
    *) echo "could not rewrite ${2}" ;;
  esac
}

_rm_say_faults() {  # <file> <start> <end>
  local f
  while IFS= read -r f; do
    [ -n "$f" ] && echo "    ${f}"
  done < <(_rm_marker_faults "$1" "$2" "$3")
  return 0
}

_rm_indent() {  # <text> — four spaces on every line, no sed
  local line
  while IFS= read -r line || [ -n "$line" ]; do
    printf '    %s\n' "$line"
  done <<< "$1"
}

# Refuses any .bionic path, whatever it was handed.
_rm_purge_dir() {  # <dir>
  local target="${1:-}"
  [ -n "$target" ] || return 1
  case "$target" in
    */.bionic|*/.bionic/*) echo "  refusing to remove a .bionic path: ${target}" >&2; return 1 ;;
    /|"$HOME") echo "  refusing to remove ${target}" >&2; return 1 ;;
  esac
  rm -rf "$target"
}

# Each hidden-glob candidate is tested for existence: bash 3.2 cannot glob dotfiles.
_rm_dir_is_empty() {  # <dir> — true when nothing is inside
  local d="${1:-}" entry
  [ -d "$d" ] || return 1
  for entry in "$d"/* "$d"/.[!.]* "$d"/..?*; do
    if [ -e "$entry" ] || [ -L "$entry" ]; then return 1; fi
  done
  return 0
}

# --- The roots every item reads, resolved once

RC_FILE="$(_rm_shell_rc)"
RM_PRINCIPLES_FILE="$(_rm_claude_home)/CLAUDE.md"
# The share file, spelled as gate.sh gate_share spells it: under CLAUDE_CONFIG_DIR, not
# BIONIC_CLAUDE_HOME.
RM_SHARE_FILE="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/bionic/share"
# The notification channel file, as notify.sh notify_file spells it.
RM_NOTIFY_FILE="$(_rm_claude_home)/bionic/notify"
RM_SETTINGS="$(_rm_settings_file)"
RM_LEGACY_SKILL_DIR="$(_rm_claude_home)/skills/${RM_LEGACY_SKILL_NAME}"
RM_DATA_ROOT="$(_rm_plugin_data_dir)"
RM_DATA_DECLINED=0
# The orphan question has two callers; the first one asked closes it.
RM_ORPHANS_OFFERED=0
# Set by the plugin item when its uninstall was owed and did not land; the orphan entry reads it.
RM_PLUGIN_STILL_INSTALLED=0

# --- The roster: every item, in the order the teardown asks. Tool rows are read from the
# dependency table, payload mode only.

# Both detectors present; one question, so roster, plan and item agree.
_rm_have_detectors() {
  [ "$RM_MODE" = "payload" ] || return 1
  declare -F detect_legacy_hook_files      >/dev/null 2>&1 || return 1
  declare -F detect_installed_agent_copies >/dev/null 2>&1 || return 1
  return 0
}

# The agents directory under the claude home, as setup.sh spells it.
_rm_agent_copies_dir() { printf '%s/agents' "$(_rm_claude_home)"; }

_rm_item_ids() {
  local n
  echo "legacy-alias"
  echo "environment"
  echo "claude-proxy"
  echo "legacy-hooks"
  echo "legacy-skill-copy"
  if _rm_have_detectors; then
    echo "legacy-hook-files"
    echo "legacy-agent-copies"
  fi
  echo "legacy-permission-block"
  echo "permission-mode"
  echo "working-principles"
  echo "share"
  echo "notify"
  if [ "$RM_MODE" = "payload" ]; then
    # fd 3: stdin belongs to the questions.
    while IFS= read -r n <&3; do
      [ -n "$n" ] && echo "tool:${n}"
    done 3<<< "$( { dep_names_class basic; dep_names_class when-needed; dep_names_class extra; } )"
  fi
  echo "plugin-data"
  echo "plugin"
  echo "orphaned-dependencies"
  return 0
}

# --- The plan --all prints
# One question over a page of every item that would be asked, built from the roster and
# predicate the items use; nothing runs that was not on it. A follow-on is printed by its act
# under its parent, and skipped when the parent did not land.

# What one item changes, in the words its question uses.
_rm_item_verb() {  # <id>
  case "${1:-}" in
    legacy-alias)
      # Only the block is offered; a bare line is named, never taken out.
      echo "remove the retired shell alias block from ${RC_FILE}" ;;
    environment)           echo "delete bionic's environment settings from ${RM_SETTINGS}" ;;
    legacy-hooks)          echo "remove the retired hook entries from ${RM_SETTINGS}" ;;
    legacy-skill-copy)     echo "remove the pre-plugin skill copy at ${RM_LEGACY_SKILL_DIR}" ;;
    legacy-hook-files)
      local hf_line hf_count hf_dir
      hf_line="$(detect_legacy_hook_files)"
      hf_count="${hf_line#*count=}"; hf_count="${hf_count%% *}"
      hf_dir="${hf_line#*path=}";    hf_dir="${hf_dir%% *}"
      echo "remove ${hf_count} pre-plugin hook file(s) from ${hf_dir}" ;;
    legacy-agent-copies)
      local ac_line ac_drift
      ac_line="$(detect_installed_agent_copies)"
      ac_drift="${ac_line#*drift=}"; ac_drift="${ac_drift%% *}"
      echo "remove ${ac_drift} installed agent role file(s) that no longer match this payload, from $(_rm_agent_copies_dir)" ;;
    legacy-permission-block) echo "remove bionic's retired permission block from ${RM_SETTINGS}" ;;
    permission-mode)       echo "reset Claude Code's default permission mode" ;;
    claude-proxy)          echo "remove bionic's claude() shell function from ${RC_FILE}" ;;
    working-principles)
      if [ "$RM_MODE" = "payload" ] && declare -F principles_unset_deletes >/dev/null 2>&1 \
         && principles_unset_deletes; then
        echo "remove bionic's working principles and delete the file ${RM_PRINCIPLES_FILE}, which holds nothing else"
      else
        echo "remove bionic's working principles from ${RM_PRINCIPLES_FILE}"
      fi ;;
    share)                 echo "delete bionic's share file ${RM_SHARE_FILE}" ;;
    notify)                echo "delete bionic's notification channel file ${RM_NOTIFY_FILE}" ;;
    plugin-data)           echo "delete bionic's plugin data under ${RM_DATA_ROOT}" ;;
    plugin)                echo "remove the plugin $(_rm_registered_plugin_id) (claude plugin uninstall)" ;;
    orphaned-dependencies) echo "remove the dependencies nothing needs any more (claude plugin prune)" ;;
    # Only a plugin the registry records as bionic or a tool the install record names is offered.
    tool:*)                echo "remove ${1#tool:}" ;;
    *)                     return 1 ;;
  esac
  return 0
}

# Whether this item would ask a question here: the test each item runs first. Read-only.
_rm_item_pending() {  # <id> -> 0 when the item has something to ask about
  local id="${1:-}" count keys present behavior
  case "$id" in
    # An rc or CLAUDE.md that is not a readable text file, or a retired block whose markers do not
    # pair, is off the page; its item says why. An unmarked line is on it only when bionic wrote it.
    legacy-alias)
      [ -f "$RC_FILE" ] || return 1
      _rm_regular "$RC_FILE" >/dev/null || return 1
      # A read-only rc is off the page: the item would only refuse.
      _rm_legacy_alias_read_only "$RC_FILE" && return 1
      if _rm_file_has_marker "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END"; then
        _rm_marker_faults "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END" >/dev/null || return 1
        case "$(_rm_block_alone "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END")" in alone=yes*) return 0 ;; esac
        return 1
      fi
      return 1 ;;
    environment)
      keys="$(_rm_env_keys_present)" || keys=""
      [ -n "$keys" ] && return 0
      _rm_regular "$RC_FILE" >/dev/null || return 1
      _rm_file_has_marker "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END" || return 1
      present="$(bionic_link_target "$RC_FILE")"
      [ -e "$present" ] && [ ! -w "$present" ] && return 1
      # A block left as a unit is off the page; an unpaired one stays, and its item says why.
      _rm_marker_faults "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END" >/dev/null || return 0
      case "$(_rm_block_alone "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END")" in alone=yes*) return 0 ;; esac
      return 1 ;;
    claude-proxy)
      _rm_regular "$RC_FILE" >/dev/null || return 1
      _rm_file_has_marker "$RC_FILE" "$RM_RC_START" "$RM_RC_END" || return 1
      # Only a block wholly bionic is asked about; a changed one is named after the page.
      case "$(_rm_rc_block)" in ours*) return 0 ;; esac
      return 1 ;;
    working-principles)
      _rm_regular "$RM_PRINCIPLES_FILE" >/dev/null || return 1
      _rm_file_has_marker "$RM_PRINCIPLES_FILE" "$RM_PRINCIPLES_START" "$RM_PRINCIPLES_END" ;;
    # A share file that is a readable regular file; anything else is off the page, and its item
    # says what it found.
    share)
      [ -f "$RM_SHARE_FILE" ] || return 1
      _rm_regular "$RM_SHARE_FILE" >/dev/null ;;
    notify)
      [ -f "$RM_NOTIFY_FILE" ] || return 1
      _rm_regular "$RM_NOTIFY_FILE" >/dev/null ;;
    legacy-hooks)
      [ -f "$RM_SETTINGS" ] || return 1
      _rm_have jq || return 1
      count="$(jq "$RM_LEGACY_HOOK_COUNT_JQ" "$RM_SETTINGS" 2>/dev/null)"
      case "$count" in ''|*[!0-9]*|0) return 1 ;; esac
      return 0 ;;
    legacy-skill-copy)
      [ -d "$RM_LEGACY_SKILL_DIR" ] && [ -f "${RM_LEGACY_SKILL_DIR}/SKILL.md" ] ;;
    legacy-hook-files)
      _rm_have_detectors || return 1
      count="$(detect_legacy_hook_files)"
      count="${count#*count=}"; count="${count%% *}"
      case "$count" in ''|*[!0-9]*|0) return 1 ;; esac
      return 0 ;;
    legacy-agent-copies)
      _rm_have_detectors || return 1
      count="$(detect_installed_agent_copies)"
      count="${count#*drift=}"; count="${count%% *}"
      case "$count" in ''|*[!0-9]*|0) return 1 ;; esac
      return 0 ;;
    legacy-permission-block)
      _rm_file_has_literal "$RM_SETTINGS" "$RM_PERMISSION_BLOCK_BEGIN_PREFIX" ;;
    permission-mode)
      _rm_have jq || return 1
      [ -f "$RM_SETTINGS" ] || return 1
      [ "$(jq -r '.permissions.defaultMode // ""' "$RM_SETTINGS" 2>/dev/null)" = "$(_rm_default_mode)" ] ;;
    tool:*)
      # On the page only when remove_dep would ask: dep_teardown_state says whether the machine
      # carries anything bionic wrote.
      [ "$RM_MODE" = "payload" ] || return 1
      dep_named_only "${id#tool:}" && return 1
      present="$(dep_teardown_state "${id#tool:}")"
      [ "$present" = "yes" ] || return 1
      behavior="$(dep_field "${id#tool:}" removal_behavior)"
      case "$behavior" in
        keep-shared) return 1 ;;
        native-uninstall-offer)
          [ "$(dep_field "${id#tool:}" class)" = "core" ] && return 1
          [ "$(_dep_native_registry_state "${id#tool:}")" = "ours" ] || return 1
          return 0 ;;
      esac
      return 0 ;;
    plugin-data)
      local dir
      for dir in "$RM_DATA_ROOT"/bionic-*; do
        [ -d "$dir" ] && return 0
      done
      return 1 ;;
    plugin)
      [ -n "$(_rm_registered_plugin_id)" ] ;;
    orphaned-dependencies)
      # On the page when the CLI names orphans now, which is when the plugin is already gone; while
      # it is installed the plan prints the conditional line under the plugin instead.
      _rm_have claude || return 1
      case "$(claude plugin prune --dry-run 2>/dev/null)" in
        *@*) return 0 ;;
      esac
      return 1 ;;
    *)
      return 1 ;;
  esac
}

# The whole page; non-zero means nothing was left to print.
_rm_print_plan() {
  local id verb lines="" plugin_pending=""
  # The prune is on the page under the plugin, by its act: its orphans are unknowable until the
  # uninstall lands, and an act missing from the page would run on no answer.
  _rm_item_pending plugin && plugin_pending=1
  # fd 3: stdin belongs to the question.
  while IFS= read -r id <&3; do
    [ -n "$id" ] || continue
    if [ "$id" = "orphaned-dependencies" ] && [ -n "$plugin_pending" ]; then
      lines="${lines}  • remove any dependencies the uninstall leaves orphaned (checked after the plugin is removed)"$'\n'
      continue
    fi
    _rm_item_pending "$id" || continue
    verb="$(_rm_item_verb "$id")" || continue
    lines="${lines}  • ${verb}"$'\n'
  done 3< <(_rm_item_ids)
  [ -n "$lines" ] || return 1
  echo "bionic would:"
  printf '%s' "$lines"
  echo ""
  return 0
}

# --- Arguments. An unknown name stops the run before anything is printed: a narrowed run
# that did nothing would read as a clean machine.

rm_list=0
rm_all=0
while [ $# -gt 0 ]; do
  case "$1" in
    --list)
      rm_list=1; shift ;;
    --all)
      rm_all=1; shift ;;
    --only|--only=)
      # --only= with no value names no item.
      if [ "$1" = "--only=" ] || [ $# -lt 2 ] || [ -z "${2:-}" ]; then
        echo "remove: --only needs the name of the one item to remove."
        echo "        run ${RM_SELF_CMD:-this script} --list to see the names."
        exit 2
      fi
      RM_ONLY="$2"; shift 2 ;;
    --only=*)
      RM_ONLY="${1#--only=}"; shift ;;
    *)
      echo "remove: ${1} is not something this command takes."
      echo "        run ${RM_SELF_CMD:-this script} --list to see what can be removed one item at a time."
      exit 2 ;;
  esac
done

if [ "$rm_all" = "1" ] && [ -n "$RM_ONLY" ]; then
  echo "remove: --all and --only cannot be combined — --all does every item, --only does exactly one."
  echo "        run ${RM_SELF_CMD:-this script} --list to see the names --only takes."
  exit 2
fi

if [ "$rm_list" = "1" ]; then
  _rm_item_ids
  exit 0
fi

if [ -n "$RM_ONLY" ]; then
  rm_known=""
  while IFS= read -r rm_id <&3; do
    [ "$rm_id" = "$RM_ONLY" ] && { rm_known=1; break; }
  done 3< <(_rm_item_ids)
  if [ -z "$rm_known" ]; then
    echo "remove: there is nothing called ${RM_ONLY} to remove on this machine."
    echo "        run ${RM_SELF_CMD:-this script} --list to see the names."
    exit 2
  fi
fi

echo ""
echo "bionic remove — consented teardown of the machine footprint"
# Says whether this is the whole teardown.
if [ "$RM_MODE" = "payload" ]; then
  echo "running from the plugin — the full teardown is available."
else
  echo "running standalone — bionic's own files are not beside this script, so a few items can only be reported."
fi
echo ""

# --- Item: the legacy alias block in the shell rc: the marked block, and an older bare line.
# The rc file is never deleted, even when emptied.

_rm_item_legacy_alias() {
  _rm_wants legacy-alias || return 0
  rc_variant=none
  # An unreadable rc was not looked inside, so it is not called clean.
  if ! _rm_regular "$RC_FILE" >/dev/null; then
    echo "legacy shell alias block:"
    _rm_not_checked "legacy alias block in ${RC_FILE}" "${RC_FILE} is $(_rm_regular "$RC_FILE")"
    echo ""
    return 0
  fi
  if [ -f "$RC_FILE" ] && _rm_file_has_marker "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END"; then
    rc_variant=marked
  fi

  echo "legacy shell alias block:"
  case "$rc_variant" in
    none)
      # A bionic bare line is named for the user, and the item is not clean while it is there.
      _rm_legacy_alias_not_ours "$RC_FILE" || _rm_clean "legacy alias block in ${RC_FILE}"
      ;;
    marked)
      # Bare lines beside the block are named, by number as each exit leaves the file; only the
      # block is taken out. A block whose edges cannot be found is reported before the question.
      if ! _rm_marker_faults "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END" >/dev/null; then
        echo "  ${RC_FILE}: the legacy alias block's markers do not pair up:"
        _rm_say_faults "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END"
        _rm_leftover "$(_rm_strip_why 2 "$RC_FILE") — nothing was changed"
        _rm_alias_bare_left
        echo ""
        return 0
      fi
      # A read-only rc is not asked about.
      if _rm_legacy_alias_read_only "$RC_FILE"; then
        _rm_leftover "$(_rm_strip_why 3 "$RC_FILE") — the alias block is still there"
        _rm_alias_bare_left
        echo ""
        return 0
      fi
      # A block whose removal would change user code is named and not asked about.
      rm_alias_alone="$(_rm_block_alone "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END")"
      case "$rm_alias_alone" in
        alone=yes*) ;;
        *) _rm_block_left "$RC_FILE" "$rm_alias_alone" "bionic's legacy alias block"
           _rm_alias_bare_left
           echo ""
           return 0 ;;
      esac
      echo "  ${RC_FILE} carries the bionic marker block; bionic would delete the block and everything between its markers."
      if _rm_consent "Remove the marker block from ${RC_FILE}?"; then
        rm_alias_rc=0
        if _rm_marker_faults "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END" >/dev/null; then
          case "$(_rm_block_alone "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END")" in alone=yes*) ;; *) rm_alias_rc=5 ;; esac
        fi
        if [ "$rm_alias_rc" = "5" ]; then
          _rm_leftover "changed while remove ran, so nothing was written: ${RC_FILE} is as you left it, and the alias block is still there"
        else
        _rm_strip_marker_block "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END"; rm_alias_rc=$?
        if [ "$rm_alias_rc" = "0" ]; then
          _rm_removed "legacy alias block in ${RC_FILE}"
        else
          # A failed strip removes its own staged copy; a file of that name it did not stage is the user.
          [ "$rm_alias_rc" = "2" ] && _rm_say_faults "$RC_FILE" "$RM_ALIAS_START" "$RM_ALIAS_END"
          _rm_leftover "$(_rm_strip_why "$rm_alias_rc" "$RC_FILE") — the alias block is still there"
        fi
        fi
      else
        _rm_skipped "$?" legacy-alias "legacy alias block in ${RC_FILE}"
      fi
      _rm_alias_bare_left
      ;;
  esac
  echo ""
}

# --- Item: the bionic environment: settings.json env and the retired rc env block, one
# question. The block goes whole with its separator line; an export outside it is named, never
# removed.

# Deletes one name from settings.json env. Absent is success.
_rm_env_unset() {  # <key>
  local key="${1:-}" stripped nl rm_env_text
  if [ "$RM_MODE" = "payload" ] && declare -F env_unset >/dev/null 2>&1; then
    env_unset "$key"
    return $?
  fi
  [ -f "$RM_SETTINGS" ] || return 0
  _rm_have jq || return 1
  nl=0
  _rm_slurp_into rm_env_text "$RM_SETTINGS" && case "$rm_env_text" in *$'\n') nl=1 ;; esac
  stripped="$(jq --arg k "$key" "$RM_ENV_UNSET_JQ" "$RM_SETTINGS" 2>/dev/null)" || return 1
  _rm_write "$RM_SETTINGS" "$stripped" "$nl"
}

# The bionic names this machine carries, read by jq: no jq says cannot tell, not clean.
_rm_env_keys_present() {
  local key found=""
  _rm_have jq || return 1
  [ -f "$RM_SETTINGS" ] || return 0
  for key in $RM_ENV_KEYS; do
    if [ "$(jq -r --arg k "$key" '.env[$k] // empty' "$RM_SETTINGS" 2>/dev/null)" != "" ]; then
      found="${found}${found:+ }${key}"
    fi
  done
  echo "$found"
  return 0
}

_rm_item_environment() {
  _rm_wants environment || return 0
  echo "bionic's environment settings:"

  local keys block=no question="" jq_missing=no consent_rc=0
  if ! keys="$(_rm_env_keys_present)"; then jq_missing=yes; keys=""; fi
  # An unreadable rc is said once; the settings half still runs.
  if ! _rm_regular "$RC_FILE" >/dev/null; then
    _rm_not_checked "the retired environment block in ${RC_FILE}" "${RC_FILE} is $(_rm_regular "$RC_FILE")"
    block=unchecked
  fi
  [ "$block" = "no" ] && _rm_file_has_marker "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END" && block=yes
  # A block whose markers do not pair is reported and left out of the question.
  if [ "$block" = "yes" ] && ! _rm_marker_faults "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END" >/dev/null; then
    echo "  ${RC_FILE}: the retired environment block's markers do not pair up:"
    _rm_say_faults "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END"
    _rm_leftover "$(_rm_strip_why 2 "$RC_FILE") — nothing in it was changed"
    block=malformed
  fi
  # The block goes as a unit when it stands as commands of its own; bionic wrote the export only
  # inside its markers, so a line outside is the user and is named by number and left.
  if [ "$block" = "yes" ]; then
    case "$(_rm_block_alone "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END")" in alone=yes*) ;; *) block=bound ;; esac
  fi

  if [ "$jq_missing" = "yes" ] && [ "$block" != "yes" ]; then
    _rm_leftover "cannot read ${RM_SETTINGS} without jq — bionic's environment settings were left as they are"
    echo ""
    return 0
  fi

  if [ -z "$keys" ] && [ "$block" != "yes" ]; then
    [ "$block" = "no" ] && _rm_clean "bionic's environment settings"
    case "$block" in no|bound) _rm_env_left "$RC_FILE" ;; esac
    echo ""
    return 0
  fi

  # Every surface is stated, then one question that names the files.
  if [ -n "$keys" ]; then
    echo "  ${RM_SETTINGS} carries ${keys}; bionic would delete those names and leave the rest of the file alone."
  fi
  if [ "$block" = "yes" ]; then
    echo "  ${RC_FILE} carries a retired bionic environment block; bionic would delete the block and everything between its markers."
  fi

  question="Remove bionic's environment settings?"
  # The rc is captured from the call itself: an if ! test would turn EOF (2) into a decline.
  _rm_consent "$question"; consent_rc=$?
  if [ "$consent_rc" -ne 0 ]; then
    _rm_skipped "$consent_rc" environment "bionic's environment settings"
    echo ""
    return 0
  fi

  local key failed=""
  for key in $keys; do
    if _rm_env_unset "$key"; then
      _rm_removed "${key} in ${RM_SETTINGS}"
    else
      rm -f "$(bionic_link_target "$RM_SETTINGS").bionic.tmp"
      failed="${failed}${failed:+ }${key}"
    fi
  done
  [ -n "$failed" ] && _rm_leftover "could not rewrite ${RM_SETTINGS} — ${failed} is still there"

  # Decided again on the file as it is now: an rc changed under the question is not written.
  if [ "$block" = "yes" ] && ! _rm_marker_faults "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END" >/dev/null; then
    rm_env_rc=2
  elif [ "$block" = "yes" ]; then
    case "$(_rm_block_alone "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END")" in alone=yes*) rm_env_rc=0 ;; *) rm_env_rc=5 ;; esac
  fi
  if [ "$block" = "yes" ] && [ "$rm_env_rc" = "5" ]; then
    _rm_leftover "changed while remove ran, so nothing was written: ${RC_FILE} is as you left it, and the environment block is still there"
  elif [ "$block" = "yes" ]; then
    _rm_strip_marker_block "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END"; rm_env_rc=$?
    if [ "$rm_env_rc" = "0" ]; then
      _rm_removed "retired environment block in ${RC_FILE}"
    else
      [ "$rm_env_rc" = "2" ] && _rm_say_faults "$RC_FILE" "$RM_ENV_START" "$RM_ENV_END"
      _rm_leftover "$(_rm_strip_why "$rm_env_rc" "$RC_FILE") — the environment block is still there"
    fi
  fi
  case "$block" in no|bound) _rm_env_left "$RC_FILE" ;; esac
  echo ""
}

# --- Item: the bionic claude() function, the live rc block setup writes. Its markers are the
# whole predicate: a claude() the user wrote outside them is never seen. Payload mode goes
# through env.sh rc_unset; standalone through the copied markers and this script strip.
# tests/rc-item-1.test.sh and tests/rc-item-2.test.sh drive both doors.

# Prints <state> <first> <last>, the range empty with no block. ours: the body is a body
# bionic wrote, or empty; it goes on a yes. changed: anything else, named by its range, never
# asked. malformed: unpaired markers, named by their faults. Payload mode asks env.sh.
_rm_rc_block() {
  local state="" range line n=0 first="" last="" body="" want k=1
  if [ "$RM_MODE" = "payload" ] && declare -F rc_removable >/dev/null 2>&1; then
    state="$(rc_state claude-proxy 2>/dev/null)"
    case "$state" in
      written|stale|changed)
        if rc_removable claude-proxy; then state=ours; else state=changed; fi
        range="$(rc_block_range)"; printf '%s %s\n' "$state" "${range:- }"; return 0 ;;
      no|malformed|not-a-file) printf '%s  \n' "$state"; return 0 ;;
    esac
  fi
  _rm_regular "$RC_FILE" >/dev/null || { printf 'not-a-file  \n'; return 0; }
  if [ ! -f "$RC_FILE" ] || ! _rm_file_has_marker "$RC_FILE" "$RM_RC_START" "$RM_RC_END"; then
    printf 'no  \n'; return 0
  fi
  _rm_marker_faults "$RC_FILE" "$RM_RC_START" "$RM_RC_END" >/dev/null || { printf 'malformed  \n'; return 0; }
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n + 1))
    if [ -z "$first" ] && [ "$line" = "$RM_RC_START" ]; then first="$n"
    elif [ -n "$first" ] && [ -z "$last" ] && [ "$line" = "$RM_RC_END" ]; then last="$n"
    elif [ -n "$first" ] && [ -z "$last" ]; then body="${body}${line}"$'\n'; fi
  done < "$RC_FILE"
  state=changed
  if [ -z "$body" ]; then state=ours
  elif want="$(rc_default claude-proxy)" && [ "$body" = "${want}"$'\n' ]; then state=ours
  else
    while want="$(rc_earlier claude-proxy "$k")"; do
      if [ "$body" = "${want}"$'\n' ]; then state=ours; break; fi
      k=$((k + 1))
    done
  fi
  printf '%s %s %s\n' "$state" "$first" "$last"
}

# ~/ for a path under HOME, as doctor.sh _doctor_tilde prints it.
_rm_tilde() {  # <path>
  case "$1" in
    "${HOME}"/*) printf '~%s' "${1#"${HOME}"}" ;;
    *)           printf '%s' "$1" ;;
  esac
}

# The claude() block this run leaves, for the user: changed by its line range, malformed by
# its faults. rc 1 when there is nothing to name.
_rm_rc_block_left() {
  local answer state first last
  answer="$(_rm_rc_block)"
  state="${answer%% *}"; first="${answer#* }"; last="${first#* }"; first="${first%% *}"
  case "$state" in
    changed)
      echo "  lines ${first} to ${last} of $(_rm_tilde "$RC_FILE") are bionic's claude() block, $(bionic_rc_left_reason changed "$RC_FILE"):"
      echo "    it is left as it is — edit it by hand"
      return 0 ;;
    malformed)
      echo "  ${RC_FILE}: bionic's claude() block's markers do not pair up:"
      _rm_say_faults "$RC_FILE" "$RM_RC_START" "$RM_RC_END"
      return 0 ;;
  esac
  return 1
}

# keep: markers_set wrote no separator above this block, so a blank line there is the user.
# A changed block is refused by the strip itself on both doors, rc 5, the rc unchanged.
_rm_rc_unset() {  # <item>
  if [ "$RM_MODE" = "payload" ] && declare -F rc_unset >/dev/null 2>&1; then
    rc_unset "$1"
    return $?
  fi
  case "$(_rm_rc_block)" in changed*) return 5 ;; esac  # guard: a changed claude() block is never stripped
  _rm_strip_marker_block "$RC_FILE" "$RM_RC_START" "$RM_RC_END" keep
}

_rm_item_claude_proxy() {
  _rm_wants claude-proxy || return 0
  echo "bionic's claude() shell function:"

  if _rm_say_not_a_file "$RC_FILE"; then echo ""; return 0; fi
  # Changed or malformed is named before any question: no answer could take either out.
  case "$(_rm_rc_block)" in
    changed*)
      _rm_rc_block_left
      echo ""
      return 0 ;;
    malformed*)
      _rm_rc_block_left
      _rm_leftover "$(_rm_strip_why 2 "$RC_FILE") — nothing was changed"
      echo ""
      return 0 ;;
  esac
  if ! _rm_item_pending claude-proxy; then
    _rm_clean "bionic's claude() shell function in ${RC_FILE}"
    echo ""
    return 0
  fi

  echo "  bionic's claude() block in $(_rm_tilde "$RC_FILE") holds only bionic's lines; bionic would delete it."
  _rm_consent "Remove bionic's claude() shell function from ${RC_FILE}?"; rm_rc_consent_rc=$?
  if [ "$rm_rc_consent_rc" -ne 0 ]; then
    _rm_skipped "$rm_rc_consent_rc" claude-proxy "bionic's claude() shell function in ${RC_FILE}"
    echo ""
    return 0
  fi

  _rm_rc_unset claude-proxy; rm_rc_unset_rc=$?
  if [ "$rm_rc_unset_rc" = "0" ]; then
    _rm_removed "bionic's claude() shell function in ${RC_FILE}"
  elif [ "$rm_rc_unset_rc" = "5" ]; then
    _rm_leftover "changed while remove ran, so nothing was written: ${RC_FILE} is as you left it, and bionic's claude() block is still there"
  else
    # A failed strip removes its own staged copy; a file of that name it did not stage is the user.
    [ "$rm_rc_unset_rc" = "2" ] && _rm_say_faults "$RC_FILE" "$RM_RC_START" "$RM_RC_END"
    _rm_leftover "$(_rm_strip_why "$rm_rc_unset_rc" "$RC_FILE") — bionic's claude() block is still there"
  fi
  echo ""
}

# --- Item: legacy-channel managed-hook entries in settings, whose command names the
# pre-plugin ~/.claude/hooks/ copies. The filter works inside each matcher group, so a foreign
# hook in the same group stays; emptied groups, then an emptied hooks object, are deleted.

# detect.sh DETECT_LEGACY_HOOK_COUNT_JQ, byte for byte apart from its variable name.
RM_LEGACY_HOOK_COUNT_JQ='
  [ (.hooks // {}) | to_entries[] | .value[]? | .hooks[]?
    | .command? // empty
    | select(contains("'"${RM_LEGACY_HOOK_SUBSTR}"'")) ] | length
'

RM_LEGACY_HOOK_STRIP_JQ='
  if (.hooks | type) != "object" then .
  else
      .hooks |= with_entries(
        .value |= ( map( .hooks |= map(select(((.command? // "") | contains("'"${RM_LEGACY_HOOK_SUBSTR}"'")) | not)) )
                    | map(select((.hooks | length) > 0)) )
      )
    | .hooks |= with_entries(select((.value | length) > 0))
    | if (.hooks | length) == 0 then del(.hooks) else . end
  end
'

_rm_item_legacy_hooks() {
  _rm_wants legacy-hooks || return 0
  echo "legacy-channel managed-hook entries in settings.json:"
  legacy_hook_count=0
  if [ -f "$RM_SETTINGS" ]; then
    if _rm_have jq; then
      legacy_hook_count="$(jq "$RM_LEGACY_HOOK_COUNT_JQ" "$RM_SETTINGS" 2>/dev/null)"
      case "$legacy_hook_count" in ''|*[!0-9]*) legacy_hook_count=unknown ;; esac
    else
      legacy_hook_count=unknown
    fi
  fi

  if [ "$legacy_hook_count" = "unknown" ]; then
    _rm_leftover "cannot read ${RM_SETTINGS} without jq — managed-hook entries left as they are"
  elif [ "$legacy_hook_count" = "0" ]; then
    _rm_clean "legacy-channel managed-hook entries in ${RM_SETTINGS}"
  else
    echo "  ${RM_SETTINGS} carries ${legacy_hook_count} hook entr(y/ies) still pointing at ${RM_LEGACY_HOOK_SUBSTR}; bionic would delete those entries and nothing else."
    if _rm_consent "Remove ${legacy_hook_count} legacy-channel managed-hook entr(y/ies) from ${RM_SETTINGS}?"; then
      rm_settings_nl=0
      # shellcheck disable=SC2154  # set by printf -v inside _rm_slurp_into
      _rm_slurp_into rm_settings_text "$RM_SETTINGS" && case "$rm_settings_text" in *$'\n') rm_settings_nl=1 ;; esac
      if rm_stripped="$(jq "$RM_LEGACY_HOOK_STRIP_JQ" "$RM_SETTINGS" 2>/dev/null)"; then
        _rm_write "$RM_SETTINGS" "$rm_stripped" "$rm_settings_nl"
        _rm_removed "${legacy_hook_count} legacy-channel managed-hook entr(y/ies) in ${RM_SETTINGS}"
      else
        _rm_leftover "${RM_SETTINGS} is not valid JSON — refusing to write; the legacy-channel entries are still there"
      fi
    else
      _rm_skipped "$?" legacy-hooks "legacy-channel managed-hook entries in ${RM_SETTINGS}"
    fi
  fi
  echo ""
}

# --- Item: the legacy installed skill copy, a second canonical-sdlc in the CLI skills
# directory whose hooks fire for the pre-plugin path. Inline, for the standalone door. The
# directory counts only with its SKILL.md, checked again at delete time: a recursive delete.
_rm_item_legacy_skill_copy() {
  _rm_wants legacy-skill-copy || return 0
  echo "legacy installed skill copy:"
  if [ -d "$RM_LEGACY_SKILL_DIR" ] && [ -f "${RM_LEGACY_SKILL_DIR}/SKILL.md" ]; then
    echo "  ${RM_LEGACY_SKILL_DIR} is a pre-plugin rendered copy of a skill the payload also ships."
    echo "  Its frontmatter registers hooks through the pre-plugin channel, so a session that loads"
    echo "  it arms the same walls twice — once from the plugin, once from this copy."
    if _rm_consent "Remove ${RM_LEGACY_SKILL_DIR} and everything under it?"; then
      if [ -d "$RM_LEGACY_SKILL_DIR" ] && [ -f "${RM_LEGACY_SKILL_DIR}/SKILL.md" ]; then
        rm -rf "$RM_LEGACY_SKILL_DIR" 2>/dev/null
      fi
      if [ ! -e "$RM_LEGACY_SKILL_DIR" ]; then
        _rm_removed "legacy installed skill copy at ${RM_LEGACY_SKILL_DIR}"
      else
        _rm_leftover "could not remove ${RM_LEGACY_SKILL_DIR} — the legacy skill copy is still there"
      fi
    else
      _rm_skipped "$?" legacy-skill-copy "legacy installed skill copy at ${RM_LEGACY_SKILL_DIR}"
    fi
  else
    _rm_clean "legacy installed skill copy"
  fi
  echo ""
}

# --- Item: the pre-plugin hook files, the same items setup removes. By name, from the
# payload hooks/ directory through the detector, never by wildcard, so an owner hook is never
# touched. The detector is asked again after the deletes: a file that stayed gets a by-hand line.

_rm_item_legacy_hook_files() {
  _rm_wants legacy-hook-files || return 0
  _rm_have_detectors || return 0
  echo "legacy installed hook files:"
  local line count dir names left removed=0
  line="$(detect_legacy_hook_files)"
  count="${line#*count=}"; count="${count%% *}"
  dir="${line#*path=}";    dir="${dir%% *}"
  names="${line##*names=}"

  case "$count" in
    unknown)
      _rm_not_checked "legacy installed hook files" "${line##*cause=}"
      echo ""; return 0 ;;
    0)
      _rm_clean "legacy installed hook files under ${dir}"
      echo ""; return 0 ;;
  esac

  echo "  ${count} file(s) in ${dir} are pre-plugin copies of hooks this payload ships."
  echo "  They fire nothing while the plugin channel is live, and they are an older build of"
  echo "  every wall bionic ships, under a path the retired installer told people to invoke."
  if _rm_consent "Remove those ${count} file(s) from ${dir}?"; then
    # deps.sh _dep_rm_named_files splits the list under set -f, so a glob in a name cannot expand.
    removed="$(_dep_rm_named_files "$dir" "$names")"
    line="$(detect_legacy_hook_files)"; left="${line#*count=}"; left="${left%% *}"
    if [ "$left" = "0" ]; then
      _rm_removed "${removed} legacy hook file(s) from ${dir}"
    else
      _rm_leftover "${left} of ${count} legacy hook file(s) are still in ${dir}"
    fi
  else
    _rm_skipped "$?" legacy-hook-files "${count} legacy hook file(s) in ${dir}"
  fi
  echo ""
}

# --- Item: the drifted installed agent role copies: instructions a dispatched subagent obeys,
# which no plugin update reaches. Only the drifted ones, as doctor counts and setup offers.

_rm_item_legacy_agent_copies() {
  _rm_wants legacy-agent-copies || return 0
  _rm_have_detectors || return 0
  echo "legacy installed agent copies:"
  local line state total drift names dir left removed=0
  line="$(detect_installed_agent_copies)"
  state="${line#*state=}"; state="${state%% *}"
  total="${line#*total=}"; total="${total%% *}"
  drift="${line#*drift=}"; drift="${drift%% *}"
  names="${line#*names=}"; names="${names%% *}"
  dir="$(_rm_agent_copies_dir)"

  case "$state" in
    unknown)
      _rm_not_checked "legacy installed agent copies" "${line##*cause=}"
      echo ""; return 0 ;;
    absent)
      _rm_clean "legacy installed agent copies under ${dir}"
      echo ""; return 0 ;;
  esac
  if [ "$drift" = "0" ]; then
    _rm_clean "legacy installed agent copies under ${dir} (${total} installed, all matching this payload)"
    echo ""; return 0
  fi

  echo "  ${drift} of the ${total} role file(s) in ${dir} no longer match the ones this payload"
  echo "  ships. A dispatched agent reads the installed copy, so the stale one is what runs."
  if _rm_consent "Remove those ${drift} file(s) from ${dir}?"; then
    removed="$(_dep_rm_named_files "$dir" "$names")"
    line="$(detect_installed_agent_copies)"; left="${line#*drift=}"; left="${left%% *}"
    if [ "$left" = "0" ]; then
      _rm_removed "${removed} drifted agent role file(s) from ${dir}"
    else
      _rm_leftover "${left} of ${drift} drifted agent role file(s) are still in ${dir}"
    fi
  else
    _rm_skipped "$?" legacy-agent-copies "${drift} drifted agent role file(s) in ${dir}"
  fi
  echo ""
}

# --- Item: the retired permission block. Bionic no longer renders one, so this is a leftover
# cleaned by one program on both doors; deps.sh carries the same program for setup.

RM_PERMISSION_BLOCK_STRIP_JQ='
  if (.permissions | type) != "object" then .
  elif (.permissions.allow | type) != "array" then .
  else
    .permissions.allow as $a
    | ($a | map(type == "string" and startswith("'"${RM_PERMISSION_BLOCK_BEGIN_PREFIX}"'")) | index(true)) as $b
    | ($a | map(. == "'"${RM_PERMISSION_BLOCK_END}"'") | index(true)) as $e
    | if $b == null or $e == null or $e < $b then .
      else .permissions.allow = ($a[0:$b] + $a[$e+1:]) end
  end
  | if (.permissions | type) == "object"
       and (.permissions.allow | type) == "array"
       and (.permissions.allow | length) == 0
    then del(.permissions.allow) else . end
  | if (.permissions | type) == "object" and (.permissions | length) == 0
    then del(.permissions) else . end
'

_rm_item_permission_block() {
  _rm_wants legacy-permission-block || return 0
  echo "retired permission block:"
  if _rm_file_has_literal "$RM_SETTINGS" "$RM_PERMISSION_BLOCK_BEGIN_PREFIX"; then
    echo "  ${RM_SETTINGS} carries bionic's retired permission block; bionic would remove the block and leave every rule outside it."
    if _rm_consent "Remove bionic's retired permission block from ${RM_SETTINGS}?"; then
      if ! _rm_have jq; then
        _rm_leftover "jq is required to edit ${RM_SETTINGS} safely — the permission block is still applied"
      else
        rm_block_nl=0
        # shellcheck disable=SC2154  # set by printf -v inside _rm_slurp_into
        _rm_slurp_into rm_block_text "$RM_SETTINGS" && case "$rm_block_text" in *$'\n') rm_block_nl=1 ;; esac
        if rm_block_stripped="$(jq "$RM_PERMISSION_BLOCK_STRIP_JQ" "$RM_SETTINGS" 2>/dev/null)"; then
          _rm_write "$RM_SETTINGS" "$rm_block_stripped" "$rm_block_nl"
          _rm_removed "retired permission block in ${RM_SETTINGS}"
        else
          _rm_leftover "${RM_SETTINGS} is not valid JSON — refusing to write; the permission block is still applied"
        fi
      fi
    else
      _rm_skipped "$?" legacy-permission-block "retired permission block in ${RM_SETTINGS}"
    fi
  else
    _rm_clean "retired permission block in ${RM_SETTINGS}"
  fi
  echo ""
}

# --- Item: the default permission mode setup can write. Reset only while it holds the value
# deps.sh offers; any other value is the user setting. Without jq it says it cannot tell.

_rm_item_permission_mode() {
  _rm_wants permission-mode || return 0
  echo "default permission mode:"
  rm_mode_value="$(_rm_default_mode)"
  if ! _rm_have jq; then
    _rm_leftover "jq is required to read ${RM_SETTINGS} — the default permission mode was not checked"
  elif [ -f "$RM_SETTINGS" ] && [ "$(jq -r '.permissions.defaultMode // ""' "$RM_SETTINGS" 2>/dev/null)" = "$rm_mode_value" ]; then
    if _rm_consent "Reset Claude Code's default permission mode? bionic set it to ${rm_mode_value} at setup."; then
      rm_mode_nl=0
      # shellcheck disable=SC2154  # set by printf -v inside _rm_slurp_into
      _rm_slurp_into rm_mode_text "$RM_SETTINGS" && case "$rm_mode_text" in *$'\n') rm_mode_nl=1 ;; esac
      if rm_mode_stripped="$(jq 'del(.permissions.defaultMode)' "$RM_SETTINGS" 2>/dev/null)"; then
        _rm_write "$RM_SETTINGS" "$rm_mode_stripped" "$rm_mode_nl"
        _rm_removed "default permission mode in ${RM_SETTINGS}"
      else
        _rm_leftover "${RM_SETTINGS} is not valid JSON — refusing to write; the default permission mode is unchanged"
      fi
    else
      _rm_skipped "$?" permission-mode "default permission mode in ${RM_SETTINGS}"
    fi
  else
    _rm_clean "default permission mode in ${RM_SETTINGS}"
  fi
  echo ""
}

# --- Item: the working principles block in the user CLAUDE.md. Malformed, read-only or not a
# file: said, nothing written. Edited: the difference is shown and asked, under --all too.
# Present: the block goes, and the file only when nothing else is in it and it is no symlink.
# Nothing is written unless the block on disk after the answer is the one shown. Standalone
# cannot tell present from edited: it shows the block, asks, and never deletes the file.

_rm_principles_unset() {
  if [ "$RM_MODE" = "payload" ] && declare -F principles_unset >/dev/null 2>&1; then
    principles_unset
    return $?
  fi
  _rm_strip_marker_block "$RM_PRINCIPLES_FILE" "$RM_PRINCIPLES_START" "$RM_PRINCIPLES_END" keep
}

_rm_item_working_principles() {
  _rm_wants working-principles || return 0
  echo "bionic's working principles:"

  if _rm_say_not_a_file "$RM_PRINCIPLES_FILE"; then echo ""; return 0; fi
  if ! _rm_item_pending working-principles; then
    _rm_clean "bionic's working principles in ${RM_PRINCIPLES_FILE}"
    echo ""
    return 0
  fi

  if ! _rm_marker_faults "$RM_PRINCIPLES_FILE" "$RM_PRINCIPLES_START" "$RM_PRINCIPLES_END" >/dev/null; then
    echo "  ${RM_PRINCIPLES_FILE}: bionic's working-principles markers do not pair up:"
    _rm_say_faults "$RM_PRINCIPLES_FILE" "$RM_PRINCIPLES_START" "$RM_PRINCIPLES_END"
    _rm_leftover "$(_rm_strip_why 2 "$RM_PRINCIPLES_FILE") — nothing was changed"
    echo ""
    return 0
  fi
  local target state=unknown deletes=no line shown verb=would
  [ "$RM_ALL" = "1" ] && verb=will
  target="$(bionic_link_target "$RM_PRINCIPLES_FILE")"
  if [ -e "$target" ] && [ ! -w "$target" ]; then
    _rm_leftover "$(_rm_strip_why 3 "$RM_PRINCIPLES_FILE") — bionic's working principles are still there"
    echo ""
    return 0
  fi
  if [ "$RM_MODE" = "payload" ] && declare -F principles_state >/dev/null 2>&1; then
    state="$(principles_state)"
    principles_unset_deletes && deletes=yes
  fi

  shown="$(_rm_block_now "$RM_PRINCIPLES_FILE" "$RM_PRINCIPLES_START" "$RM_PRINCIPLES_END")"
  case "$state" in
    present)
      if [ "$deletes" = "yes" ]; then
        echo "  ${RM_PRINCIPLES_FILE} holds bionic's working principles and nothing else."
        echo "  bionic ${verb} delete the block and the file ${RM_PRINCIPLES_FILE}, which holds nothing else."
        _rm_consent "Remove bionic's working principles and delete the file ${RM_PRINCIPLES_FILE}?"; rm_wp_consent_rc=$?
      else
        echo "  ${RM_PRINCIPLES_FILE} carries bionic's working principles; bionic ${verb} delete that block and leave the rest of the file as it is."
        _rm_consent "Remove bionic's working principles from ${RM_PRINCIPLES_FILE}?"; rm_wp_consent_rc=$?
      fi ;;
    edited)
      echo "  ${RM_PRINCIPLES_FILE} carries bionic's working principles, changed from bionic's text:"
      while IFS= read -r line || [ -n "$line" ]; do echo "    ${line}"; done < <(principles_diff)
      echo "  Removing the block takes those changed lines with it; the rest of the file stays as it is."
      RM_ALL=0 SETUP_ALL=0 _rm_consent "Remove the changed block from ${RM_PRINCIPLES_FILE}?"; rm_wp_consent_rc=$? ;;
    *)
      echo "  ${RM_PRINCIPLES_FILE} carries a block between bionic's working-principles markers. Without the"
      echo "  plugin's files bionic cannot compare it with its own text, so these are the lines that would go:"
      _rm_say_block "$RM_PRINCIPLES_FILE" "$RM_PRINCIPLES_START" "$RM_PRINCIPLES_END"
      echo "  The rest of the file stays as it is, and so does the file, even if nothing else is in it."
      RM_ALL=0 SETUP_ALL=0 _rm_consent "Remove that block from ${RM_PRINCIPLES_FILE}?"; rm_wp_consent_rc=$? ;;
  esac
  if [ "$rm_wp_consent_rc" -ne 0 ]; then
    _rm_skipped "$rm_wp_consent_rc" working-principles "bionic's working principles in ${RM_PRINCIPLES_FILE}"
    echo ""
    return 0
  fi
  if [ "$(_rm_block_now "$RM_PRINCIPLES_FILE" "$RM_PRINCIPLES_START" "$RM_PRINCIPLES_END")" != "$shown" ]; then
    _rm_leftover "${RM_PRINCIPLES_FILE} changed since it was shown — nothing was written; run remove again to see it as it is now"
    echo ""
    return 0
  fi

  _rm_principles_unset; rm_wp_unset_rc=$?
  if [ "$rm_wp_unset_rc" = "0" ]; then
    if [ "$deletes" = "yes" ] && [ ! -e "$RM_PRINCIPLES_FILE" ]; then
      _rm_removed "deleted ${RM_PRINCIPLES_FILE} — it held bionic's working principles and nothing else"
    else
      _rm_removed "bionic's working principles in ${RM_PRINCIPLES_FILE}"
    fi
  else
    rm -f "$(bionic_link_target "$RM_PRINCIPLES_FILE").bionic.tmp"
    [ "$rm_wp_unset_rc" = "2" ] && _rm_say_faults "$RM_PRINCIPLES_FILE" "$RM_PRINCIPLES_START" "$RM_PRINCIPLES_END"
    _rm_leftover "$(_rm_strip_why "$rm_wp_unset_rc" "$RM_PRINCIPLES_FILE") — bionic's working principles are still there"
  fi
  echo ""
}

# The block on disk now, markers included; the trailing dot keeps trailing blank lines.
_rm_block_now() {  # <file> <start> <end>
  local line inside=0
  [ -f "$1" ] || { printf 'no file.'; return 0; }
  while IFS= read -r line || [ -n "$line" ]; do
    [ "$line" = "$2" ] && inside=1
    [ "$inside" = "1" ] && printf '%s\n' "$line"
    [ "$line" = "$3" ] && inside=0
  done < "$1"
  printf '.'
}

# rc 0, said, when the path is no file; rc 1, silent, for a regular file or none.
_rm_say_not_a_file() {  # <file>
  _rm_regular "$1" >/dev/null && return 1
  _rm_leftover "$(_rm_strip_why 4 "$1") — nothing was changed"
  return 0
}

# The lines inside a well-formed block, indented: what standalone shows in place of a diff.
_rm_say_block() {  # <file> <start> <end>
  local line inside=0
  while IFS= read -r line || [ -n "$line" ]; do
    if [ "$line" = "$2" ]; then inside=1; continue; fi
    if [ "$line" = "$3" ]; then inside=0; continue; fi
    [ "$inside" = "1" ] && echo "    ${line}"
  done < "$1"
  return 0
}

# --- Item: the tools bionic installed, payload mode only. Every class but core, which the
# finishers take. remove_dep decides each row: only what bionic can prove it installed (the
# registry id, the install record) is offered; every other row is named with its by-hand
# command. Names are read on fd 3, so remove_dep reads its answer from stdin.

# Whether the tools item would name a row here; read-only.
_rm_tools_named_present() {
  local n
  [ "$RM_MODE" = "payload" ] || return 1
  while IFS= read -r n <&3; do
    [ -n "$n" ] || continue
    dep_named_only "$n" && [ "$(dep_teardown_state "$n")" = "yes" ] && return 0
  done 3<<< "$( { dep_names_class basic; dep_names_class when-needed; dep_names_class extra; } )"
  return 1
}

_rm_item_tools() {
  # Each table row is its own name, so the gate is per row.
  case "$RM_ONLY" in ''|tool:*) ;; *) return 0 ;; esac
  echo "tools bionic installed:"
  if [ "$RM_MODE" != "payload" ]; then
    echo "  the dependency table ships with the payload — not available standalone."
    echo "  (reinstall bionic and run /bionic:remove for the dependency pass, or remove them by hand)"
    _rm_leftover "tool teardown was not attempted (standalone mode)"
  else
    dep_lines="$( { dep_names_class basic; dep_names_class when-needed; dep_names_class extra; } )"
    while IFS= read -r dep_name <&3; do
      [ -n "$dep_name" ] || continue
      _rm_wants "tool:${dep_name}" || continue
      dep_behavior="$(dep_field "$dep_name" removal_behavior)"
      # dep_teardown_state, the question the plan asked: what is here, not what is healthy.
      dep_present="$(dep_teardown_state "$dep_name")"

      case "$dep_present" in
        yes)
          # remove_dep: 0 done by policy; 2 left by policy, nothing asked (counted clean, or by-hand
          # when the row is only named); other non-zero not done.
          remove_dep "$dep_name"; dep_rc=$?
          case "$dep_rc" in
            0)
              if [ "$dep_behavior" = "keep-shared" ]; then
                RM_CLEAN=$((RM_CLEAN + 1))
              else
                RM_REMOVED=$((RM_REMOVED + 1))
              fi
              ;;
            2)
              if dep_named_only "$dep_name"; then
                RM_BYHAND_LIST="${RM_BYHAND_LIST}    • ${dep_name}"$'\n'
              else
                RM_CLEAN=$((RM_CLEAN + 1))
              fi
              ;;
            *)
              RM_SKIPPED=$((RM_SKIPPED + 1))
              RM_SKIPPED_LIST="${RM_SKIPPED_LIST}    ⚠ dependency ${dep_name} — $(_rm_answer_yes "tool:${dep_name}")"$'\n'
              ;;
          esac
          ;;
        no)
          _rm_clean "dependency ${dep_name} (not installed)"
          ;;
        *)
          echo "  ${dep_name}: presence is not knowable on this machine — left in place."
          ;;
      esac
    done 3<<< "$dep_lines"
  fi
  echo ""
}

# --- Item: the plugin data directory. The uninstall deletes it unless --keep-data, so this
# answer binds the finisher. The bionic-* glob is listed entry by entry before the question,
# since another plugin named bionic-something matches it too.

# --- Item: the machine share: one integer, written by setup or session-poker.sh share <n>.
# Only this file goes; with it gone the gate default, 80, stands. A path that is no regular
# file is named and left.
_rm_item_share() {
  _rm_wants share || return 0
  echo "the machine's share:"
  if _rm_say_not_a_file "$RM_SHARE_FILE"; then echo ""; return 0; fi
  if ! _rm_item_pending share; then
    _rm_clean "bionic's share file ${RM_SHARE_FILE}"
    echo ""
    return 0
  fi
  if _rm_consent "Delete bionic's share file ${RM_SHARE_FILE}? The share goes back to its default, 80%."; then
    if rm -f "$RM_SHARE_FILE" 2>/dev/null && [ ! -e "$RM_SHARE_FILE" ]; then
      _rm_removed "bionic's share file ${RM_SHARE_FILE}"
    else
      _rm_leftover "${RM_SHARE_FILE} could not be deleted — the share is as it was"
    fi
  else
    _rm_skipped "$?" share "bionic's share file ${RM_SHARE_FILE}"
  fi
  echo ""
}

# --- Item: the notification channel: two lines naming where the topic is read and a title
# prefix. The topic lives in a file of the user, never here. A path that is no regular file is
# named and left.
_rm_item_notify() {
  _rm_wants notify || return 0
  echo "the notification channel:"
  if _rm_say_not_a_file "$RM_NOTIFY_FILE"; then echo ""; return 0; fi
  if ! _rm_item_pending notify; then
    _rm_clean "bionic's notification channel file ${RM_NOTIFY_FILE}"
    echo ""
    return 0
  fi
  if _rm_consent "Delete bionic's notification channel file ${RM_NOTIFY_FILE}? Nothing is sent to you any more."; then
    if rm -f "$RM_NOTIFY_FILE" 2>/dev/null && [ ! -e "$RM_NOTIFY_FILE" ]; then
      _rm_removed "bionic's notification channel file ${RM_NOTIFY_FILE}"
    else
      _rm_leftover "${RM_NOTIFY_FILE} could not be deleted — the channel is as it was"
    fi
  else
    _rm_skipped "$?" notify "bionic's notification channel file ${RM_NOTIFY_FILE}"
  fi
  echo ""
}

_rm_item_plugin_data() {
  _rm_wants plugin-data || return 0
  echo "plugin data:"
  rm_data_found=""
  for rm_data_dir in "$RM_DATA_ROOT"/bionic-*; do
    [ -d "$rm_data_dir" ] || continue
    rm_data_found="${rm_data_found}${rm_data_dir}"$'\n'
  done

  if [ -z "$rm_data_found" ]; then
    _rm_clean "plugin data under ${RM_DATA_ROOT}"
  else
    echo "  bionic would delete these plugin data directories:"
    printf '%s' "$rm_data_found" | while IFS= read -r rm_line; do
      [ -n "$rm_line" ] && echo "    ${rm_line}"
    done
    if _rm_consent "Remove bionic's plugin data?"; then
      rm_data_failed=0
      while IFS= read -r rm_data_dir <&3; do
        [ -n "$rm_data_dir" ] || continue
        _rm_purge_dir "$rm_data_dir" || rm_data_failed=1
      done 3<<< "$rm_data_found"
      if [ "$rm_data_failed" = "0" ]; then
        _rm_removed "plugin data under ${RM_DATA_ROOT}"
      else
        _rm_leftover "some plugin data under ${RM_DATA_ROOT} could not be removed"
      fi
    else
      # Captured before the assignment, whose own status is 0.
      rm_data_consent_rc=$?
      RM_DATA_DECLINED=1
      _rm_skipped "$rm_data_consent_rc" plugin-data "plugin data under ${RM_DATA_ROOT}"
    fi
  fi
  echo ""
}

# --- Finisher: the native plugin uninstall, run in this process; it takes effect at once.

# The id the registry holds, asked of the CLI: the plan and the uninstall name the same one.
_rm_registered_plugin_id() {
  local listing id=""
  _rm_have claude || return 0
  listing="$(claude plugin list --json 2>/dev/null)" || listing=""
  [ -n "$listing" ] || return 0
  if _rm_have jq; then
    id="$(printf '%s' "$listing" \
      | jq -r '[ .[]? | select((.id? // "" | split("@")[0]) == "bionic") | .id ][0] // empty' 2>/dev/null)"
  else
    # No jq: the id comes out of the listing by bash regex.
    if [[ "$listing" =~ \"(bionic@[^\"]+)\" ]]; then id="${BASH_REMATCH[1]}"; fi
  fi
  printf '%s' "$id"
  return 0
}

_rm_item_plugin() {
  _rm_wants plugin || return 0
  # A run narrowed to the uninstall never asked the data question, so it keeps the data.
  _rm_wants plugin-data || RM_DATA_DECLINED=1
  echo "native plugin uninstall:"
  rm_plugin_id=""
  rm_uninstall_ok=0
  if ! _rm_have claude; then
    _rm_leftover "the claude CLI is not on PATH — the native plugin uninstall cannot be invoked here"
  else
    rm_plugin_id="$(_rm_registered_plugin_id)"

    if [ -z "$rm_plugin_id" ]; then
      _rm_clean "the bionic plugin (not registered with the CLI)"
    else
      # The plan prints this argv, so what ran is what was consented to.
      rm_uninstall_argv=(claude plugin uninstall "$rm_plugin_id" --yes)
      [ "$RM_DATA_DECLINED" = "1" ] && rm_uninstall_argv+=(--keep-data)
      echo "  bionic would run: ${rm_uninstall_argv[*]}"
      # The directories present before, so the re-check below removes only what the uninstall left.
      rm_data_before=""
      for rm_data_dir in "$RM_DATA_ROOT"/bionic-*; do
        [ -d "$rm_data_dir" ] || continue
        rm_data_before="${rm_data_before}${rm_data_dir}"$'\n'
      done
      if _rm_consent "Uninstall ${rm_plugin_id} now?"; then
        if "${rm_uninstall_argv[@]}"; then
          rm_uninstall_ok=1
          _rm_removed "plugin ${rm_plugin_id}"
          # --- Re-check: the uninstall can recreate plugins/data/bionic-* as an empty directory. A
          # directory the uninstall left goes when it is empty, or when the user consented to the data;
          # one present before this run is not touched. Nothing is asked again.
          rm_data_recheck=""
          for rm_data_dir in "$RM_DATA_ROOT"/bionic-*; do
            [ -d "$rm_data_dir" ] || continue
            if [ "$RM_DATA_DECLINED" = "1" ]; then
              case $'\n'"${rm_data_before}" in
                *$'\n'"${rm_data_dir}"$'\n'*) continue ;;
              esac
              _rm_dir_is_empty "$rm_data_dir" || continue
            fi
            rm_data_recheck="${rm_data_recheck}${rm_data_dir}"$'\n'
          done
          if [ -n "$rm_data_recheck" ]; then
            rm_data_recheck_failed=0
            while IFS= read -r rm_data_dir <&3; do
              [ -n "$rm_data_dir" ] || continue
              _rm_purge_dir "$rm_data_dir" || rm_data_recheck_failed=1
            done 3<<< "$rm_data_recheck"
            if [ "$rm_data_recheck_failed" = "0" ]; then
              if [ "$RM_DATA_DECLINED" = "1" ]; then
                _rm_removed "an empty plugin data directory the uninstall left under ${RM_DATA_ROOT} — it held nothing of yours"
              else
                _rm_removed "plugin data under ${RM_DATA_ROOT} — recreated by the uninstall, removed again"
              fi
            else
              _rm_leftover "some plugin data under ${RM_DATA_ROOT} could not be removed after the uninstall recreated it"
            fi
          fi
        else
          _rm_leftover "claude plugin uninstall ${rm_plugin_id} failed — the plugin is still registered"
        fi
      else
        _rm_skipped "$?" plugin "plugin ${rm_plugin_id}"
      fi
    fi
  fi
  echo ""
  # A narrowed run asks the orphan question here, after a real uninstall: before it the dry run
  # names nothing. An owed uninstall that did not land sets RM_PLUGIN_STILL_INSTALLED.
  if [ -n "$rm_plugin_id" ] && [ "$rm_uninstall_ok" != "1" ]; then
    RM_PLUGIN_STILL_INSTALLED=1
  fi
  if [ "$RM_ONLY" = "plugin" ] && [ "$rm_uninstall_ok" = "1" ]; then
    _rm_offer_orphans
  fi
}

# --- Finisher: orphaned dependencies. They survive the uninstall; the offer is the listing of
# claude plugin prune --dry-run, verbatim.

_rm_item_orphans() {
  _rm_wants orphaned-dependencies || return 0
  # Under --all the page promised a prune of what the uninstall leaves; with the plugin still
  # installed nothing is pruned, and the row is not checked rather than clean.
  if [ "$RM_ALL" = "1" ] && [ "$RM_PLUGIN_STILL_INSTALLED" = "1" ]; then
    echo "orphaned dependencies:"
    _rm_not_checked "orphaned dependencies" \
      "the plugin uninstall did not land, so orphaned dependencies were not looked at"
    echo "  re-run the removal once the uninstall succeeds and this item will be checked."
    echo ""
    return 0
  fi
  _rm_offer_orphans
}

# The offer, called by the plugin item or the roster entry, whichever comes first.
_rm_offer_orphans() {
  [ "$RM_ORPHANS_OFFERED" = "1" ] && return 0
  RM_ORPHANS_OFFERED=1
  echo "orphaned dependencies:"
  if ! _rm_have claude; then
    _rm_clean "orphaned dependencies (no claude CLI to ask)"
  else
    rm_prune_dry="$(claude plugin prune --dry-run 2>/dev/null)" || rm_prune_dry=""
    case "$rm_prune_dry" in
      *@*)
        echo "  the CLI reports these auto-installed dependencies are no longer needed:"
        _rm_indent "$rm_prune_dry"
        if _rm_consent "Run claude plugin prune to remove them?"; then
          if claude plugin prune --yes; then
            _rm_removed "orphaned dependencies (claude plugin prune)"
          else
            _rm_leftover "claude plugin prune failed — the orphaned dependencies are still installed"
          fi
        else
          _rm_skipped "$?" orphaned-dependencies "orphaned dependencies"
        fi
        ;;
      *)
        _rm_clean "orphaned dependencies (the CLI names none)"
        ;;
    esac
  fi
  echo ""
}

# --- Run

# Under --all the page is printed and answered here. A no, or EOF, changes nothing.
if [ "$rm_all" = "1" ]; then
  # Built with stdin closed: a child reading it would eat the one answer.
  rm_page=0; _rm_print_plan < /dev/null && rm_page=1
  # A read-only rc keeps the alias off the page, and the page says why.
  rm_named=0
  if [ -f "$RC_FILE" ] && _rm_regular "$RC_FILE" >/dev/null && _rm_legacy_alias_read_only "$RC_FILE"; then
    echo "  $(_rm_strip_why 3 "$RC_FILE") — the alias block is still there"
    rm_named=1
  fi
  # A claude() block not wholly bionic is named after the items, page or no page.
  _rm_rc_block_left && rm_named=1
  if [ "$rm_page" = "0" ] && ! _rm_tools_named_present < /dev/null; then
    # No item runs, so their leftover lines are named here.
    if [ -f "$RC_FILE" ] && _rm_regular "$RC_FILE" >/dev/null; then
      rm_said="$(_rm_legacy_alias_not_ours "$RC_FILE"; _rm_env_left "$RC_FILE")"
      [ -n "$rm_said" ] && { printf '%s\n' "$rm_said"; rm_named=1; }
    fi
    # A run that named something never says clean.
    if [ "$rm_named" = "1" ]; then
      echo "  nothing for bionic to remove — what is named above is yours to edit by hand."
      echo ""
      exit 0
    fi
    echo "  nothing to remove — this machine is already clean."
    echo ""
    exit 0
  fi
  if [ "$rm_page" = "0" ]; then
    # An empty page is not a clean machine: every item runs with stdin closed, says what it found,
    # and the tools item names its rows.
    echo "  nothing for bionic to remove — each item below says what it found."
    echo ""
    exec < /dev/null
  else
    _rm_consent "Do all of the above?"; rm_all_rc=$?
    if [ "$rm_all_rc" -ne 0 ]; then
      echo "  nothing changed."
      echo ""
      exit 0
    fi
    RM_ALL=1
  fi
fi

_rm_item_legacy_alias
_rm_item_environment
_rm_item_claude_proxy
_rm_item_legacy_hooks
_rm_item_legacy_skill_copy
_rm_item_legacy_hook_files
_rm_item_legacy_agent_copies
_rm_item_permission_block
_rm_item_permission_mode
_rm_item_working_principles
_rm_item_share
_rm_item_notify
_rm_item_tools
_rm_item_plugin_data
_rm_item_plugin
_rm_item_orphans

# --- End summary. A narrowed run prints its counts and what it could not finish; the banner,
# never-list and next steps belong to a whole teardown.

if [ -n "$RM_ONLY" ]; then
  # No not-checked count here: it is only set under --all, which excludes --only.
  printf '  %d removed · %d already clean · %d skipped by you\n' \
    "$RM_REMOVED" "$RM_CLEAN" "$RM_SKIPPED"
  echo ""
  _rm_print_byhand
  if [ -n "$RM_LEFTOVERS" ]; then
    echo "  Leftovers (bionic could not finish these)"
    printf '%s' "$RM_LEFTOVERS"
    echo ""
  fi
  exit 0
fi

if [ -z "$RM_LEFTOVERS" ]; then
  echo "# ─── remove complete ───────────────────────────────────────────"
else
  echo "# ─── remove finished — leftovers present ──────────────────────"
fi
echo ""
printf '  %d removed · %d already clean · %d skipped by you · %d not checked\n' \
  "$RM_REMOVED" "$RM_CLEAN" "$RM_SKIPPED" "$RM_NOT_CHECKED"
echo ""

if [ -n "$RM_SKIPPED_LIST" ]; then
  echo "  Skipped (your choice — still on this machine)"
  printf '%s' "$RM_SKIPPED_LIST"
  echo ""
fi

_rm_print_byhand

if [ -n "$RM_NOT_CHECKED_LIST" ]; then
  echo "  Not checked (bionic couldn't verify — still on this machine)"
  printf '%s' "$RM_NOT_CHECKED_LIST"
  echo ""
fi

if [ -n "$RM_LEFTOVERS" ]; then
  echo "  Leftovers (bionic could not finish these)"
  printf '%s' "$RM_LEFTOVERS"
  echo ""
fi

echo "  Left in place by design"
echo "    • .bionic/ trees — plans, specs and the record are your work, not bionic's footprint"
echo "    • shared binaries bionic ensured but does not own (git, node, jq, docker, ...)"
echo "    • the pnpm store — a shared cache other projects hard-link from (reclaim with: pnpm store prune)"
echo ""
echo "  Next steps"
echo "    • Restart your shell if the rc file changed"
# The unqualified sentence is the clean run alone. No not-checked clause: that count is set
# only alongside a skip or a leftover, which the other two clauses already catch.
if [ "$RM_SKIPPED" -eq 0 ] && [ -z "$RM_LEFTOVERS" ]; then
  echo "    • Claude Code still works, without bionic's skills, hooks and agents"
else
  echo "    • Claude Code still works — but the items listed above are still on this machine"
fi
echo "    • Reinstall anytime: claude plugin install bionic@bionic"
echo ""

exit 0
