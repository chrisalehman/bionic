#!/bin/bash
# doctor.sh: the read-only diagnosis. Its facts come from detect.sh, deps.sh, env.sh and checks.sh, read through
# their read half only; it never calls `install_dep`, `remove_dep` or `bionic_strip_permission_block`.
# Every shell-out is bounded (`BIONIC_DOCTOR_PROBE_SECONDS`, 15); one that runs out is `unknown`, with its cause,
# as every `unknown` is. Every broken fact carries its fix. Doctor reads the libraries' root knobs and adds none.
# Exit 0 for any diagnosis; 2 for an unknown option or a missing library, before any fact is gathered.
# Executed, never sourced:  bash ${CLAUDE_PLUGIN_ROOT}/scripts/doctor.sh [--updates | --restart-lines]

set -uo pipefail

# == Options
DOCTOR_WANT_UPDATES=no
# --restart-lines: the restart reader's lines alone, for the Patrol tick.
DOCTOR_RESTART_LINES=no
while [ $# -gt 0 ]; do
  case "$1" in
    --updates)          DOCTOR_WANT_UPDATES=yes ;;
    --restart-lines)    DOCTOR_RESTART_LINES=yes ;;
    *)
      echo "doctor.sh: unknown option '$1' — the options are --updates and --restart-lines" >&2
      exit 2 ;;
  esac
  shift
done

# BIONIC_DOCTOR_ONLY, a test seam: a comma list of the sections to gather and print, the rest skipped. PATROL
# (sessions, drift), PROJECT, FIXES (the "→" lines those raise), NATIVE (the BIONIC NATIVE table). A filtered page
# has no verdict, count, tables or RESOURCES; an unknown name exits 2.
DOCTOR_ONLY="${BIONIC_DOCTOR_ONLY:-}"
_doctor_filtering() { [ -n "$DOCTOR_ONLY" ]; }
_doctor_want() {  # <name>... -> 0 when unfiltered, or when any named section is in the filter
  _doctor_filtering || return 0
  local n
  for n in "$@"; do
    case ",${DOCTOR_ONLY}," in *",${n},"*) return 0 ;; esac
  done
  return 1
}
if _doctor_filtering; then
  _doctor_only_rest="$DOCTOR_ONLY"
  while [ -n "$_doctor_only_rest" ]; do
    _doctor_only_one="${_doctor_only_rest%%,*}"
    case "$_doctor_only_rest" in *,*) _doctor_only_rest="${_doctor_only_rest#*,}" ;; *) _doctor_only_rest="" ;; esac
    case "$_doctor_only_one" in
      PATROL|PROJECT|FIXES|NATIVE) ;;
      *) echo "doctor.sh: unknown section '${_doctor_only_one}' in BIONIC_DOCTOR_ONLY — the sections are PATROL, PROJECT, FIXES, NATIVE" >&2
         exit 2 ;;
    esac
  done
fi

# The "→" lines other than the collapsed setup line, for the verdict and a filtered run.
_doctor_print_other_fixes() {
  [ -n "$FIX_LINES_OTHER" ] || return 0
  while IFS= read -r _fix_other; do
    [ -n "$_fix_other" ] || continue
    # The problem takes the cut; the command after the first ` → ` prints whole.
    _fix_head="${_fix_other%% → *}"
    _fix_cmd="${_fix_other#* → }"
    if [ "$_fix_head" = "$_fix_other" ]; then
      printf '%s\n' "$(bionic_line '→ ' "$_fix_other")"
    else
      printf '%s\n' "$(bionic_line '→ ' "$_fix_head" " → ${_fix_cmd}")"
    fi
  done <<< "$FIX_LINES_OTHER"
}

# No `dirname`: a diagnosis needing coreutils dies on the broken machine it is for.
_doctor_self_dir() {
  local self="${BASH_SOURCE[0]}"
  case "$self" in */*) echo "${self%/*}" ;; *) echo "." ;; esac
}
DOCTOR_LIB="$(cd "$(_doctor_self_dir)" && pwd -P)/lib"

# The repo root this script lives in, from its own path, never BIONIC_PLUGIN_ROOT: a marketplace `source.path`
# names a repo root.
DOCTOR_REPO_ROOT="$(cd "${DOCTOR_LIB}/../../.." && pwd -P)"

# A missing library exits 2 with the reinstall route.
for _doctor_lib in detect.sh env.sh patrol.sh width.sh loader.sh root.sh run.sh \
                   resources.sh checks.sh deps.sh shell.sh worktree.sh markers.sh english.sh; do
  if [ ! -f "${DOCTOR_LIB}/${_doctor_lib}" ]; then
    echo "doctor.sh: cannot find ${DOCTOR_LIB}/${_doctor_lib} — the payload looks incomplete." >&2
    echo "           reinstall with: claude plugin install bionic@bionic" >&2
    exit 2
  fi
done

# shellcheck source=/dev/null
. "${DOCTOR_LIB}/detect.sh"
# env.sh, read half only: `env_get` (settings.json) and `env_live` (this process).
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/env.sh"
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/markers.sh"
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/patrol.sh"
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/width.sh"
# loader.sh: the `walls` row runs each wall hook's own stub.
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/loader.sh"
bionic_need fields.sh line_field_v
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/root.sh"
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/english.sh"
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/run.sh"
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/resources.sh"
# gate.sh, sourced softly: without it the rest is still diagnosed.
# shellcheck source=/dev/null
[ -r "${DOCTOR_LIB}/gate.sh" ] && . "${DOCTOR_LIB}/gate.sh"
# checks.sh: the table of checks setup.sh renders too; its detectors are read-only.
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/checks.sh"
# shellcheck source=/dev/null
. "${DOCTOR_LIB}/worktree.sh"

# == The project root, as the hooks resolve it.
DOCTOR_ROOT="$(project_root "$PWD" 2>/dev/null)"
[ -n "$DOCTOR_ROOT" ] || DOCTOR_ROOT="$PWD"

# Through `project_root`: a session's cwd may be a subdirectory or a /tmp spelling. Memoised: it runs git twice.
_DOCTOR_HERE_MEMO=""
_doctor_session_here() {  # <session cwd> -> 0 when it resolves onto DOCTOR_ROOT
  local cwd="${1:-}" line root
  [ -n "$cwd" ] || return 1
  while IFS= read -r line; do
    case "$line" in
      "${cwd}"$'\t'*) [ "${line#*$'\t'}" = "$DOCTOR_ROOT" ] && return 0; return 1 ;;
    esac
  done <<EOF
$_DOCTOR_HERE_MEMO
EOF
  root="$(project_root "$cwd" 2>/dev/null)" || root=""
  _DOCTOR_HERE_MEMO="${_DOCTOR_HERE_MEMO}${cwd}"$'\t'"${root}"$'\n'
  [ -n "$root" ] && [ "$root" = "$DOCTOR_ROOT" ]
}



# == Restart staleness. hooks/session-start.sh records what a session loaded (`.bionic/tmp/loaded-<sid>.state`);
# this re-hashes those paths in the tree a restart would load and names each class whose content moved. A
# checkout (`commit=`) restarts into itself; an installed version into the one the registry names now. A registry
# install newer than the record rides on the line. One reader: RESTART NEEDED and `--restart-lines`.
_doctor_resolve_install_path() {  # -> sets DOCTOR_INSTALL_PATH, the version row's tree
  DOCTOR_INSTALL_PATH="$(detect_plugin_install_path bionic 2>/dev/null)" || DOCTOR_INSTALL_PATH=""
  if [ -z "$DOCTOR_INSTALL_PATH" ] || ! is_repo "$DOCTOR_INSTALL_PATH"; then
    _doctor_root_alt="$(plugin_root)"
    if is_repo "$_doctor_root_alt"; then DOCTOR_INSTALL_PATH="$_doctor_root_alt"; fi
    [ -n "$DOCTOR_INSTALL_PATH" ] || DOCTOR_INSTALL_PATH="$_doctor_root_alt"
  fi
}

# _doctor_restart_tree <record> -> the tree a restart of that session loads.
_doctor_restart_tree() {
  local root commit reg
  root="$(detect_loaded_field "$1" root)"
  commit="$(detect_loaded_field "$1" commit)"
  if [ -z "$commit" ] && [ -n "$root" ]; then
    reg="$(detect_plugin_install_path bionic 2>/dev/null)" || reg=""
    [ -z "$reg" ] || reg="$(cd "$reg" 2>/dev/null && pwd -P)" || reg=""
    if [ -n "$reg" ] && [ "${reg%/*}" = "${root%/*}" ]; then root="$reg"; fi
  fi
  printf '%s' "$root"
}

# _doctor_loaded_classes <record> <tree> -> the classes whose recorded content moved in the
# tree, ", "-joined in the order hooks, skills, agents, commands; nothing when none moved.
_doctor_loaded_classes() {
  local rec="${1:-}" tree="${2:-}" p
  local -a paths=()
  [ -f "$rec" ] && [ -n "$tree" ] && [ -d "$tree" ] || return 0
  while IFS= read -r p; do
    [ -n "$p" ] && [ -f "$tree/$p" ] && paths[${#paths[@]}]="$p"
  done <<EOF
$(sed -nE 's/^[0-9a-f]{64} (.+)$/\1/p' "$rec")
EOF
  {
    sed -nE 's/^([0-9a-f]{64}) (.+)$/W \1 \2/p' "$rec"
    if [ "${#paths[@]}" -gt 0 ]; then
      ( cd "$tree" && if command -v shasum >/dev/null 2>&1; then shasum -a 256 -- "${paths[@]}"; else sha256sum -- "${paths[@]}"; fi ) 2>/dev/null \
        | sed -nE 's/^([0-9a-f]{64}) [ *](.+)$/G \1 \2/p'
    fi
  } | awk '
    { p = substr($0, length($1) + length($2) + 3) }
    $1 == "W" { want[p] = $2; order[++n] = p; next }
    $1 == "G" { got[p] = $2 }
    END {
      for (i = 1; i <= n; i++) if (got[order[i]] != want[order[i]]) { split(order[i], c, "/"); moved[c[1]] = 1 }
      k = split("hooks skills agents commands", cls, " ")
      for (i = 1; i <= k; i++) if (cls[i] in moved) { printf "%s%s", (out++ ? ", " : ""), cls[i] }
      if (out) print ""
    }'
}

# _doctor_registry_installed_at -> the registry's install instant for bionic as YYYY-MM-DDTHH:MM:SSZ, the record's
# `started=` shape, so the two compare as strings; nothing when it names none.
_doctor_registry_installed_at() {
  local reg at
  reg="$(_detect_installed_plugins_file)"
  [ -f "$reg" ] && command -v jq >/dev/null 2>&1 || return 0
  at="$(jq -r '.plugins // {} | to_entries[] | select(.key | split("@")[0] == "bionic")
               | .value[0] | (.lastUpdated // .installedAt // empty)' "$reg" 2>/dev/null | head -1)"
  case "$at" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9]*) printf '%sZ' "${at:0:19}" ;;
  esac
}

# _doctor_restart_stale -> one line per live CLI session in this project whose loaded
# content moved:
#   <pid>\t<session id>\t<record started ISO>\t<classes, ", "-joined>\t<reloaded-since ISO, or ->
# Reads DOCTOR_ROOT; silent for a session with no record or nothing moved.
_doctor_restart_stale() {
  local line cwd pid sid rec tree moved started at reload
  at="$(_doctor_registry_installed_at)"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    cwd="$(line_field "$line" cwd)"
    _doctor_session_here "$cwd" || continue
    pid="$(line_field "$line" pid)"; sid="$(line_field "$line" session)"
    [ -n "$sid" ] || continue
    rec="$DOCTOR_ROOT/.bionic/tmp/loaded-${sid}.state"
    [ -f "$rec" ] && [ ! -L "$rec" ] || continue
    tree="$(_doctor_restart_tree "$rec")"
    moved="$(_doctor_loaded_classes "$rec" "$tree")"
    [ -n "$moved" ] || continue
    started="$(detect_loaded_field "$rec" started)"
    reload=-
    if [ -n "$at" ] && [ -n "$started" ] && [[ "$at" > "$started" ]]; then reload="$at"; fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$pid" "$sid" "${started:--}" "$moved" "$reload"
  done <<EOF
$(patrol_live_sessions 2>/dev/null)
EOF
}

if [ "$DOCTOR_RESTART_LINES" = yes ]; then
  _doctor_restart_stale
  exit 0
fi

# The standalone remover: it does not depend on what it removes.
BIONIC_REMOVE_RAW_URL="https://raw.githubusercontent.com/chrisalehman/bionic/main/payload/scripts/remove.sh"

# The id the CLI knows this plugin by, `<name>@<catalog>`.
BIONIC_PLUGIN_ID="$(dep_plugin_id)"


# == Small renderers. One line per item, its symbol first, no prose when healthy, within `BIONIC_LINE_WIDTH`.

# ✗ prints if and only if the same run puts a line in FIX; true but not actionable is `–`.
DOCTOR_OK='✓'
DOCTOR_BAD='✗'
DOCTOR_NIL='–'

# Trimmed: a padded empty column is trailing whitespace.
_doctor_rtrim() {  # <line>
  local s="${1}"
  printf '%s' "${s%"${s##*[! ]}"}"
}

# printf pads bytes and each symbol is three, so the symbol is never padded. 30 fits the longest label.
_doctor_item() {  # <symbol> <label> <value>
  local prefix
  printf -v prefix '  %s %-30s ' "$1" "$2"
  printf '%s\n' "$(_doctor_rtrim "$(bionic_line "$prefix" "${3:-}")")"
}

# FIX lines, each `<problem> → <command>`: setup-repairable problems by name for one collapsed line, the rest whole.
FIX_NAMES_SETUP=""
FIX_LINES_OTHER=""
DOCTOR_SETUP_ROUTE="$(bionic_check_route setup)"
# fix's third argument is the ✗ rows its line stands for, so the count equals the ✗ rows.
N_FIX=0
fix() {  # <problem> → <command> [<✗ rows this line stands for; default 1>]
  local line="${1}" name="${1%% → *}"
  N_FIX=$(( N_FIX + ${2:-1} ))
  case "$line" in
    *"$DOCTOR_SETUP_ROUTE") FIX_NAMES_SETUP="${FIX_NAMES_SETUP}${FIX_NAMES_SETUP:+; }${name}" ;;
    *)                FIX_LINES_OTHER="${FIX_LINES_OTHER}${line}"$'\n' ;;
  esac
}

_doctor_tilde() {  # <path>
  local p="${1:-}"
  case "$p" in
    "${HOME:-/nonexistent}"/*) printf '~%s' "${p#"${HOME}"}" ;;
    *)                         printf '%s' "$p" ;;
  esac
}

# An unreadable age says so, never zero.
_doctor_file_age() {  # <file> -> "12m old" | "3h old" | "2d old" | "age unknown"
  local mt now delta
  mt="$(_patrol_mtime "${1:-}")" || mt=""
  case "$mt" in ''|*[!0-9]*) echo "age unknown"; return 0 ;; esac
  now="$(date -u +%s 2>/dev/null)"
  case "$now" in ''|*[!0-9]*) echo "age unknown"; return 0 ;; esac
  delta=$(( now - mt ))
  [ "$delta" -ge 0 ] || delta=0
  if   [ "$delta" -lt 3600 ];  then echo "$(( delta / 60 ))m old"
  elif [ "$delta" -lt 86400 ]; then echo "$(( delta / 3600 ))h old"
  else                              echo "$(( delta / 86400 ))d old"
  fi
}

# Why a value is `unknown`, short enough to end the row. pnpm's follows `_dep_check_pnpm_store`'s order; memoised.
_DOCTOR_PNPM_CAUSE=""
_doctor_pnpm_cause() {
  [ -z "$_DOCTOR_PNPM_CAUSE" ] || { printf '%s' "$_DOCTOR_PNPM_CAUSE"; return 0; }
  local store idx
  if ! command -v pnpm >/dev/null 2>&1; then
    _DOCTOR_PNPM_CAUSE="pnpm is not on PATH"
  else
    store="${BIONIC_PNPM_STORE:-}"
    [ -n "$store" ] || store="$(detect_bounded "$(detect_probe_seconds)" pnpm store path 2>/dev/null)"
    store="${store%/}"
    idx="${store}/index.db"
    if [ -z "$store" ]; then
      _DOCTOR_PNPM_CAUSE="pnpm store path did not answer"
    elif [ ! -f "$idx" ]; then
      _DOCTOR_PNPM_CAUSE="no store index at ${idx}"
    elif [ ! -r "$idx" ]; then
      _DOCTOR_PNPM_CAUSE="the store index at ${idx} is unreadable"
    else
      _DOCTOR_PNPM_CAUSE="the store index could not be searched"
    fi
  fi
  printf '%s' "$_DOCTOR_PNPM_CAUSE"
}

_doctor_unknown_cause() {  # <kind> — the install mechanism the table names
  case "${1:-}" in
    pnpm-store) _doctor_pnpm_cause; echo ;;
    native)
      if command -v jq >/dev/null 2>&1; then echo "the plugin registry could not be parsed"
      else echo "jq is not on PATH"; fi ;;
    npm-global) echo "npm is not on PATH" ;;
    mcp-server) echo "the claude CLI is not on PATH" ;;
    statusline)
      if command -v jq >/dev/null 2>&1; then echo "settings.json could not be parsed"
      else echo "jq is not on PATH"; fi ;;
    *)          echo "no presence surface" ;;
  esac
}

# == The three tables. Cells pad by columns (`bionic_cols`), not bytes: ✓ ✗ – — … are three bytes, one column.

_doctor_cell() {  # <string> <width>
  local s="${1:-}" w="${2:-0}" n
  n=$(( w - $(bionic_cols "$s") ))
  if [ "$n" -gt 0 ]; then printf '%s%*s' "$s" "$n" ""; else printf '%s' "$s"; fi
}

_doctor_native_row() {  # <symbol> <component> <count> <detail>
  local prefix
  prefix="  $1 $(_doctor_cell "$2" 10) $(_doctor_cell "$3" 8) "
  printf '%s\n' "$(_doctor_rtrim "$(bionic_line "$prefix" "${4:-}" "${5:-}")")"
}

# `name  version  source  state [instruction]`, the instruction never cut.
_doctor_third_row() {  # <symbol> <name> <version> <source> <state> [<instruction>]
  local prefix
  prefix="  $1 $(_doctor_cell "$2" 21) $(_doctor_cell "$3" 11) $(_doctor_cell "$4" 17) "
  printf '%s\n' "$(_doctor_rtrim "$(bionic_line "$prefix" "${5:-}" "${6:-}")")"
}

# `KEY=value  state [instruction]`.
_doctor_env_row() {  # <symbol> <key=value or label> <state> [<instruction>]
  local prefix
  prefix="  $1 $(_doctor_cell "$2" 42) "
  printf '%s\n' "$(_doctor_rtrim "$(bionic_line "$prefix" "${3:-}" "${4:-}")")"
}

# The machinery that installed a dependency, by `kind`; `native` came through a marketplace.
_doctor_source_of() {  # <name> -> one of the source words
  local name="${1:-}" kind mech owner_repo
  kind="$(dep_field "$name" kind)"
  mech="$(dep_field "$name" source_url)"
  case "$kind" in
    native)             echo "marketplace" ;;
    brew-dep|brew-cask) echo "brew" ;;
    npm-global)         echo "npm -g" ;;
    uv-tool)            echo "uv tool" ;;
    mcp-server)         echo "MCP" ;;
    statusline)         echo "npm -g" ;;
    playwright-browser) echo "playwright cache" ;;
    pnpm-store)         echo "pnpm" ;;
    *)
      case "$mech" in
        https://github.com/*|http://github.com/*)
          owner_repo="${mech#*github.com/}"; owner_repo="${owner_repo%.git}"
          echo "github ${owner_repo}" ;;
        *:*) echo "${mech%%:*}" ;;
        *)   echo "${mech:-unknown}" ;;
      esac ;;
  esac
}

_doctor_no_version_reason() {  # <kind>
  case "${1:-}" in
    mcp-server) echo "an MCP registration records no version" ;;
    statusline) echo "npm has no global record of it" ;;
    pnpm-store) echo "a content-addressable cache, no version surface" ;;
    *)          echo "this mechanism records no version" ;;
  esac
}

# == Facts, gathered once

PLUGIN_FACT="$(detect_plugin_integrity)"
PLUGIN_VERSION="${PLUGIN_FACT#plugin: version=}"; PLUGIN_VERSION="${PLUGIN_VERSION%% *}"
PLUGIN_HOOKS="${PLUGIN_FACT##*hooks=}"

AGENT_FACT="$(detect_agent_integrity)"
AGENT_STATE="${AGENT_FACT#*state=}";       AGENT_STATE="${AGENT_STATE%% *}"
AGENT_TOTAL="${AGENT_FACT#*total=}";       AGENT_TOTAL="${AGENT_TOTAL%% *}"
AGENT_MODIFIED="${AGENT_FACT#*modified=}"; AGENT_MODIFIED="${AGENT_MODIFIED%% *}"
AGENT_NAMES="${AGENT_FACT#*names=}";       AGENT_NAMES="${AGENT_NAMES%% *}"
AGENT_CAUSE="${AGENT_FACT##*cause=}"

RC_PROXY_FACT="$(detect_rc_claude_proxy)";   RC_PROXY_STATE="${RC_PROXY_FACT##*present=}"
PRINCIPLES_FACT="$(detect_working_principles)"; PRINCIPLES_STATE="${PRINCIPLES_FACT##*state=}"
LEGACY_ALIAS_FACT="$(detect_zshrc_legacy_block)"; LEGACY_ALIAS_STATE="${LEGACY_ALIAS_FACT##*present=}"
LEGACY_HOOK_FACT="$(detect_legacy_channel_hooks)"; LEGACY_HOOK_COUNT="${LEGACY_HOOK_FACT##*count=}"
SKILL_COPY_FACT="$(detect_legacy_skill_copy)"
SKILL_COPY_PATH="${SKILL_COPY_FACT##*path=}"
# The auto-memory override is kept for the unreadable-settings answer.
AUTO_MEMORY_FACT="$(bionic_check_auto_memory_fact)"
AUTO_MEMORY_OVERRIDE="${AUTO_MEMORY_FACT#*override=}"; AUTO_MEMORY_OVERRIDE="${AUTO_MEMORY_OVERRIDE%% dir=*}"
HOOK_FILES_FACT="$(detect_legacy_hook_files)"
HOOK_FILES_COUNT="${HOOK_FILES_FACT#*count=}"; HOOK_FILES_COUNT="${HOOK_FILES_COUNT%% *}"
HOOK_FILES_PATH="${HOOK_FILES_FACT#*path=}";   HOOK_FILES_PATH="${HOOK_FILES_PATH%% *}"
HOOK_FILES_CAUSE="${HOOK_FILES_FACT##*cause=}"
# `cause=` is on the unknown line only.
case "$HOOK_FILES_FACT" in *" cause="*) ;; *) HOOK_FILES_CAUSE="" ;; esac
STATUSLINE_NPX_FACT="$(detect_statusline_npx_command)"
STATUSLINE_NPX_STATE="${STATUSLINE_NPX_FACT##*present=}"
# The tree the registry names, never the cwd: its installPath, else `plugin_root`, the first that is a git repo. A
# directory feed records a cache the CLI never reads.
_doctor_resolve_install_path   # defined with the restart reader above, which reads the same tree
REG_SHA_FACT="$(detect_registry_sha_lag "$DOCTOR_INSTALL_PATH")"
REG_SHA_STATE="${REG_SHA_FACT#*state=}"; REG_SHA_STATE="${REG_SHA_STATE%% *}"
REG_SHA_REG="${REG_SHA_FACT#*registry=}"; REG_SHA_REG="${REG_SHA_REG%% *}"
REG_SHA_REPO="${REG_SHA_FACT#*repo=}";    REG_SHA_REPO="${REG_SHA_REPO%% *}"
REG_SHA_CAUSE="${REG_SHA_FACT##*cause=}"

FEED_KIND="$(detect_marketplace_feed_kind)"

MP_SOURCE_PATH="$(detect_marketplace_source_path)"; MP_SOURCE_STATE=$?

# The header's commit is the one the CLI runs: a directory feed runs the tree, so a lag resolves to its HEAD.
_doctor_sha8() { printf '%.8s' "${1:-}"; }
case "$REG_SHA_STATE" in
  match)       PAYLOAD_SHA="$(_doctor_sha8 "$REG_SHA_REG")" ;;
  lag)
    if [ "$FEED_KIND" = "directory" ]; then
      PAYLOAD_SHA="$(_doctor_sha8 "$REG_SHA_REPO")"
    else
      PAYLOAD_SHA="$(_doctor_sha8 "$REG_SHA_REG")"
    fi ;;
  not-in-repo|registry-only) PAYLOAD_SHA="$(_doctor_sha8 "$REG_SHA_REG")" ;;
  *)           PAYLOAD_SHA="unknown" ;;
esac
[ -n "$PAYLOAD_SHA" ] || PAYLOAD_SHA="unknown"

# Only a git feed compares installed against latest.
if [ "$FEED_KIND" = "git" ]; then
  LATEST_FACT="$(detect_plugin_latest)"
  LATEST_STATE="${LATEST_FACT#*state=}";         LATEST_STATE="${LATEST_STATE%% *}"
  LATEST_INSTALLED="${LATEST_FACT#*installed=}"; LATEST_INSTALLED="${LATEST_INSTALLED%% *}"
  LATEST_LATEST="${LATEST_FACT#*latest=}";       LATEST_LATEST="${LATEST_LATEST%% *}"
  LATEST_CAUSE="${LATEST_FACT##*cause=}"
fi

HOOK_WIRING_FACT="$(detect_hook_wiring)"
HOOK_TOTAL="${HOOK_WIRING_FACT#*total=}";     HOOK_TOTAL="${HOOK_TOTAL%% *}"
HOOK_RESOLVING="${HOOK_WIRING_FACT##*resolving=}"

# == The payload's skills and commands, `<usable>/<present>`: no manifest says how many there ought to be.
_doctor_payload_root="$(plugin_root)"
SKILLS_TOTAL=0; SKILLS_OK=0; SKILL_NAMES=""
for _sk in "$_doctor_payload_root"/skills/*/; do
  [ -d "$_sk" ] || continue
  SKILLS_TOTAL=$((SKILLS_TOTAL + 1))
  _sk_name="${_sk%/}"; _sk_name="${_sk_name##*/}"
  SKILL_NAMES="${SKILL_NAMES}${SKILL_NAMES:+, }${_sk_name}"
  [ -s "${_sk}SKILL.md" ] && SKILLS_OK=$((SKILLS_OK + 1))
done
COMMANDS_TOTAL=0; COMMANDS_OK=0; COMMAND_NAMES=""
for _cm in "$_doctor_payload_root"/commands/*.md; do
  [ -f "$_cm" ] || continue
  COMMANDS_TOTAL=$((COMMANDS_TOTAL + 1))
  _cm_name="${_cm##*/}"; _cm_name="${_cm_name%.md}"
  COMMAND_NAMES="${COMMAND_NAMES}${COMMAND_NAMES:+, }${_cm_name}"
  [ -s "$_cm" ] && COMMANDS_OK=$((COMMANDS_OK + 1))
done

# == The walls. A wall that cannot load its library refuses everything, its repair included.
# `bionic_check_wall_state` (lib/checks.sh) runs each hook's own loader stub, so the row looks where the hook looks.

WALLS_TOTAL=0; WALLS_OK=0; WALL_ROWS=""
for _wall in $BIONIC_WALL_HOOKS; do
  WALLS_TOTAL=$((WALLS_TOTAL + 1))
  _wall_state="$(bionic_check_wall_state "$_wall")"
  case "$_wall_state" in
    (ok)
      WALLS_OK=$((WALLS_OK + 1))
      ;;
    (missing)
      WALL_ROWS="${WALL_ROWS}$(_doctor_native_row "$DOCTOR_BAD" "wall" "—" \
        "${_wall} is not in this payload — reinstall the plugin")"$'\n'
      fix "the ${_wall} wall is missing from the payload → $(bionic_check_hint wall-payload)"
      ;;
    (unloadable=*)
      _wall_missing="${_wall_state#unloadable=}"
      WALL_ROWS="${WALL_ROWS}$(_doctor_native_row "$DOCTOR_BAD" "wall" "—" \
        "${_wall} cannot load ${_wall_missing}")"$'\n'
      fix "the ${_wall} wall cannot load ${_wall_missing} → $(bionic_check_hint wall-library)"
      ;;
  esac
done

# The timed hooks whose program starts, at this machine's cost, pass their deadline (lib/ceilings.sh). Measured once.
START_COST_US="$(bionic_check_start_cost_us)"
START_COST_TEN=""; START_ROWS=""; START_SLOW=0
if [ -n "$START_COST_US" ]; then
  START_COST_TEN="$(( (START_COST_US + 50) / 100 ))"; START_COST_TEN="$(( START_COST_TEN / 10 )).$(( START_COST_TEN % 10 ))"
  while IFS='|' read -r _sw_name _sw_starts _sw_limit _sw_secs _sw_left; do
    [ -n "$_sw_name" ] || continue
    START_SLOW=$((START_SLOW + 1))
    START_ROWS="${START_ROWS}$(_doctor_native_row "$DOCTOR_BAD" "slow-wall" "—" \
      "${_sw_name}: ${_sw_starts} starts take ${_sw_secs} s, its ${_sw_limit} s limit leaves ${_sw_left} s")"$'\n'
    fix "${_sw_name} would overrun its ${_sw_limit} s limit at ${START_COST_TEN} ms a start → find what taxes starts here and exclude it"
  done <<<"$(bionic_check_slow_walls "$START_COST_US")"
fi

INST_AGENT_FACT="$(detect_installed_agent_copies)"
INST_AGENT_STATE="${INST_AGENT_FACT#*state=}"; INST_AGENT_STATE="${INST_AGENT_STATE%% *}"
INST_AGENT_TOTAL="${INST_AGENT_FACT#*total=}"; INST_AGENT_TOTAL="${INST_AGENT_TOTAL%% *}"
INST_AGENT_DRIFT="${INST_AGENT_FACT#*drift=}"; INST_AGENT_DRIFT="${INST_AGENT_DRIFT%% *}"
INST_AGENT_NAMES="${INST_AGENT_FACT#*names=}"; INST_AGENT_NAMES="${INST_AGENT_NAMES%% *}"
INST_AGENT_CAUSE="${INST_AGENT_FACT##*cause=}"
HALF_FACT="$(detect_half_uninstalled)";      HALF_STATE="${HALF_FACT##*half-uninstalled=}"

HAVE_JQ=yes; command -v jq >/dev/null 2>&1 || HAVE_JQ=no

if _doctor_want NATIVE; then
# == Facts from outside this machine's files. LOAD STATE is the CLI's listing, bounded. `error` may hold spaces,
# so it runs to the line's end, a ` cause=` cut off after.
LOAD_FACT="$(detect_bounded "$(detect_probe_seconds)" detect_plugin_load_state "$BIONIC_PLUGIN_ID")"
LOAD_RC=$?
if [ "$LOAD_RC" = "124" ] || [ -z "$LOAD_FACT" ]; then
  LOAD_STATE="unknown"
  LOAD_ERROR="-"
  LOAD_CAUSE="the plugin listing did not answer within $(detect_probe_seconds) seconds"
else
  LOAD_STATE="${LOAD_FACT#load-state=}"; LOAD_STATE="${LOAD_STATE%% *}"
  LOAD_ERROR="${LOAD_FACT#*error=}"
  case "$LOAD_FACT" in
    *" cause="*) LOAD_CAUSE="${LOAD_FACT##* cause=}"; LOAD_ERROR="${LOAD_ERROR%% cause=*}" ;;
    *)           LOAD_CAUSE="" ;;
  esac
fi

# DUPLICATES: a line per duplicate with its consolidation command; an unreadable registry is `dup=unknown`.
DUP_LINES="$(bionic_check_duplicate_lines)"

# Rows are built here and printed later: every `fix` is raised before the page prints.
DUP_ROWS=""
while IFS= read -r _dup_line; do
  [ -n "$_dup_line" ] || continue
  _dup_bare="${_dup_line#dup=}";  _dup_bare="${_dup_bare%% *}"
  if [ "$_dup_bare" = "unknown" ]; then
    _dup_cause="${_dup_line##*cause=}"
    DUP_ROWS="${DUP_ROWS}$(_doctor_native_row "$DOCTOR_NIL" "duplicates" "?" \
      "unknown — ${_dup_cause}")"$'\n'
  else
    _dup_ids="${_dup_line#*ids=}";  _dup_ids="${_dup_ids%% *}"
    _dup_fix="${_dup_line#*fix=}"
    DUP_ROWS="${DUP_ROWS}$(_doctor_native_row "$DOCTOR_BAD" "duplicates" "$_dup_bare" \
      "registered twice: ${_dup_ids//,/, }")"$'\n'
    fix "${_dup_bare} is registered twice → ${_dup_fix}"
  fi
done <<EOF
$DUP_LINES
EOF
fi  # _doctor_want NATIVE

if ! _doctor_filtering; then
# == The dependency sweep: one pass builds THIRD PARTY and the degradation map.
THIRD_ROWS=""
DEP_VERSIONS=""
N_ABSENT_ACTIONABLE=0; N_ABSENT_CORE=0
ABSENT_NAMES=""
ABSENT_CORE_NAMES=""

while IFS= read -r dep_name; do
  [ -n "$dep_name" ] || continue
  fact="$(detect_dep "$dep_name")" || continue

  present="${fact#*present=}";     present="${present%% *}"
  dep_version="${fact#*version=}"; dep_version="${dep_version%% *}"
  constraint="${fact#*constraint=}"; constraint="${constraint%% *}"
  verdict="${fact##*verdict=}"
  dep_class="$(dep_field "$dep_name" class)"
  kind="$(dep_field "$dep_name" kind)"

  DEP_VERSIONS="${DEP_VERSIONS}${dep_name}	${dep_version}"$'\n'

  case "$present" in
    yes) if [ "$verdict" = "violation" ]; then dep_sym="$DOCTOR_BAD"
         else dep_sym="$DOCTOR_OK"; fi ;;
    no)  if [ "$dep_class" = "when-needed" ]; then dep_sym="$DOCTOR_NIL"
         else dep_sym="$DOCTOR_BAD"; fi ;;
    # Stale is a repair.
    stale) dep_sym="$DOCTOR_BAD" ;;
    *)   # A cache with no presence surface is never a ✗, or doctor could never
         # say there is nothing to do.
         case "${dep_class}/${kind}" in
           when-needed/*|*/pnpm-store) dep_sym="$DOCTOR_NIL" ;;
           *)                          dep_sym="$DOCTOR_BAD" ;;
         esac ;;
  esac
  [ "$present" = "no" ] && dep_version="-"

  # The THIRD PARTY row: a literal version where one exists, a `—` always with its reason.
  third_version="$dep_version"
  third_state=""
  third_keep=""
  # Who repairs it is lib/checks.sh's.
  _doctor_dep_hint="$(bionic_check_dep_hint "$dep_name" 2>/dev/null)" || _doctor_dep_hint=""
  # A two-half probe's version slot holds a status word, so the version is read where the mechanism keeps it.
  if [ "$present" = "yes" ]; then
    case "$kind" in
      statusline)
        third_version="$(_dep_check_npm_global "$dep_name")"; third_version="${third_version##*|}"
        third_state="command set, layout file in place" ;;
      mcp-server)
        [ "$third_version" = "unknown" ] && \
          third_version="$(dep_npx_version "$(_dep_locator_target "$(dep_field "$dep_name" source_url)")")" ;;
      github-skill)
        third_version="$(git -C "$(_dep_skills_dir)/${dep_name}" rev-parse --short=12 HEAD 2>/dev/null || echo unknown)"
        ;;
      uv-tool)
        [ "$dep_name" = "notebooklm" ] && third_state="tool and Claude skill both installed" ;;
    esac
  fi
  case "$present" in
    yes)
      if [ "$verdict" = "violation" ]; then
        third_state="violates ${constraint}${_doctor_dep_hint:+ → ${_doctor_dep_hint}}"
      elif [ "$third_version" = "unknown" ] && [ -z "$third_state" ]; then
        third_state="$(_doctor_no_version_reason "$kind")"
      fi ;;
    no)
      # A `core` row is the CLI's to restore, its route in the instruction slot so no cut reaches it.
      if   [ "$dep_class" = "when-needed" ]; then third_state="installs on demand"
      elif [ "$dep_class" = "core" ]; then third_state="absent"; third_keep="${_doctor_dep_hint:+ → ${_doctor_dep_hint}}"
      else third_state="not installed${_doctor_dep_hint:+ → ${_doctor_dep_hint}}"; fi ;;
    stale)
      third_state="stale against uv.lock${_doctor_dep_hint:+ — re-sync with ${_doctor_dep_hint}}" ;;
    *)
      third_state="$(_doctor_unknown_cause "$kind")"
      case "${dep_class}/${kind}" in
        when-needed/*) ;;
        # The cause is an unbounded path, so the route rides in the instruction slot.
        */pnpm-store)  third_state="${third_state} — setup pre-warms it"
                       third_keep="${_doctor_dep_hint:+ → ${_doctor_dep_hint}}" ;;
        *)             third_state="${third_state}${_doctor_dep_hint:+ → ${_doctor_dep_hint}}" ;;
      esac ;;
  esac
  case "$third_version" in unknown|-|"") third_version="—" ;; esac
  THIRD_ROWS="${THIRD_ROWS}$(_doctor_third_row "$dep_sym" "$dep_name" "$third_version" \
    "$(_doctor_source_of "$dep_name")" "$third_state" "$third_keep")"$'\n'

  # The degradation map. An absent when-needed tool is its normal state, and a no-action line is never a fix.
  case "$present" in
    yes)
      if [ "$verdict" = "violation" ]; then
        case "$dep_class" in
          when-needed)
            fix "${dep_name} ${dep_version} violates constraint ${constraint} → the next route that needs it reinstalls it" ;;
          *)
            fix "${dep_name} ${dep_version} violates constraint ${constraint}${_doctor_dep_hint:+ → run ${_doctor_dep_hint}}" ;;
        esac
      fi
      ;;
    stale)
      fix "${dep_name} is stale against the shipped uv.lock${_doctor_dep_hint:+ → run ${_doctor_dep_hint}}" ;;
    no)
      case "$dep_class" in
        when-needed) : ;;
        # Counted apart: setup cannot install a core dependency.
        core)
          N_ABSENT_CORE=$((N_ABSENT_CORE + 1))
          ABSENT_CORE_NAMES="${ABSENT_CORE_NAMES}${ABSENT_CORE_NAMES:+, }${dep_name}" ;;
        *)
          N_ABSENT_ACTIONABLE=$((N_ABSENT_ACTIONABLE + 1))
          ABSENT_NAMES="${ABSENT_NAMES}${ABSENT_NAMES:+, }${dep_name}" ;;
      esac
      ;;
    *)
      # Neither a when-needed unknown nor a pnpm store's unreadable index has a repair to name.
      case "${dep_class}/${kind}" in
        when-needed/*) ;;
        */pnpm-store)  ;;
        *) fix "${dep_name} presence is unknown → resolve $(_doctor_unknown_cause "$kind"), then re-run /bionic:doctor" ;;
      esac
      ;;
  esac
done < <(dep_names)
fi  # ! _doctor_filtering

# == The Patrol: each session of this project, its watch row, then its roster row.
if _doctor_want PATROL FIXES; then
PATROL_ROWS=""
_patrol_add() { PATROL_ROWS="${PATROL_ROWS}$1"$'\n'; }

PATROL_LINES="$(patrol_report 2>/dev/null)"

_p_sid=""; _p_open=0; _p_present=""; _p_blind=""
_p_here=""

# A live or rested watch is a row; a watcher that died, or a turn ended with no watch, is a fix.
_doctor_watch_row() {  # <sid>
  local sid="$1" short="${1%%-*}" mark at v
  engaged_session "$DOCTOR_ROOT" "$sid" || return 0
  declare -F watch_verdict >/dev/null 2>&1 || return 0
  mark="$(engaged_marker_path "$DOCTOR_ROOT" "$sid" 2>/dev/null)" || mark=""
  at=""; [ -n "$mark" ] && at="$(sed -n 's/^engaged_at=//p' "$mark" 2>/dev/null | head -1 | tr -d '\r')"
  v="$(watch_verdict "$DOCTOR_ROOT" "$sid" "$at" "$(patrol_transcript "$sid" 2>/dev/null)")"
  case "$v" in
    watching\ *) _patrol_add "  ${DOCTOR_OK} session ${short} · watch: watching (pid $(printf '%s' "${v#watching }" | cut -d' ' -f1))" ;;
    resting\ *)  _patrol_add "  ${DOCTOR_NIL} session ${short} · watch: resting (${v#resting }) — the next turn end starts it" ;;
    unstarted)   _patrol_add "  ${DOCTOR_NIL} session ${short} · watch: none yet — this turn's end starts it" ;;
    stopped\ *)  fix "session ${short}: the watch died (pid ${v#stopped }) → end a turn; its end starts another" ;;
    *)           fix "session ${short}: no watch has started → exit claude and start it again" ;;
  esac
}

_patrol_flush() {
  [ -n "$_p_sid" ] || return 0
  # This project's sessions only: lib/patrol.sh walks the whole machine.
  [ "$_p_here" = "yes" ] || return 0
  _doctor_watch_row "$_p_sid"
  local short="${_p_sid%%-*}" open=0 blind="${_p_blind}"
  case "$blind" in ''|*[!0-9]*) blind=0 ;; esac
  local _p_engaged="not engaged"
  engaged_session "$DOCTOR_ROOT" "$_p_sid" && _p_engaged="engaged"
  # An absent roster is not a zero when launches went unseen (`blind`).
  if [ "$_p_present" = "yes" ] || [ "$blind" -eq 0 ]; then
    open="$_p_open"
    _patrol_add "  ${DOCTOR_OK} session ${short} · ${open} open $(english_noun "$open" dispatch dispatches) · ${_p_engaged}"
  else
    _patrol_add "  ${DOCTOR_OK} session ${short} · roster absent — launches unrecorded · ${_p_engaged}"
  fi
  if [ "$blind" -gt 0 ]; then
    fix "session ${short}: ${blind} $(english_noun "$blind" launch launches) unrostered → re-invoke /bionic:canonical-sdlc"
  fi
}

while IFS= read -r _p_line; do
  [ -n "$_p_line" ] || continue
  case "$_p_line" in
    "patrol-session/v1|"*)
      _patrol_flush
      _p_sid="$(line_field "$_p_line" session)"
      _p_open=0; _p_present=""; _p_blind=""
      _p_here=no
      if _doctor_session_here "$(line_field "$_p_line" cwd)"; then _p_here=yes; fi ;;
    "patrol-roster/v1|"*)
      _p_open="$(line_field "$_p_line" open)"
      _p_present="$(line_field "$_p_line" present)" ;;
    "patrol-wall/v1|"*)
      # Launches the roster never saw; empty when the transcript is unreadable, read as zero.
      _p_blind="$(line_field "$_p_line" blind)" ;;
  esac
done <<EOF
$PATROL_LINES
EOF
_patrol_flush
fi  # _doctor_want PATROL FIXES

# == This project: the run, its predecessors, and the machine.

if _doctor_want PROJECT FIXES; then
RUN_ROWS=""
_run_add() { RUN_ROWS="${RUN_ROWS}$1"$'\n'; }

_doctor_run_plan="$(active_run "$DOCTOR_ROOT" 2>/dev/null)" || _doctor_run_plan=""
if [ -n "$_doctor_run_plan" ]; then
  _doctor_run_step="$(run_step "$_doctor_run_plan" 2>/dev/null | sed -n 's/^n=//p')"
  _doctor_run_age="$(_doctor_file_age "$_doctor_run_plan")"
  # Project-relative: the segment naming the run is at the end.
  _doctor_run_rel="${_doctor_run_plan#"${DOCTOR_ROOT}/"}"
  _run_add "$(_doctor_rtrim "$(bionic_line \
    "$(printf '  %s %-30s ' "$DOCTOR_OK" "active run")" \
    "$_doctor_run_rel" " · current: ${_doctor_run_step:-?} · ${_doctor_run_age}")")"
else
  _run_add "$(_doctor_item "$DOCTOR_NIL" "active run" "none — no open plan under this root")"
fi

# The permission answers: on unless `.bionic/config.yaml` says `permission-answers: false`, read as the hook reads
# it, and the log at `answers_path`, never created. Off is a choice: `–`.
_doctor_pa_state="on"; _doctor_pa_sym="$DOCTOR_OK"
[ "$(config_value "$DOCTOR_ROOT" permission-answers true 2>/dev/null)" = "false" ] \
  && { _doctor_pa_state="off"; _doctor_pa_sym="$DOCTOR_NIL"; }
if _doctor_pa_log="$(answers_path "$DOCTOR_ROOT" 2>/dev/null)" && [ -n "$_doctor_pa_log" ]; then
  _run_add "$(_doctor_rtrim "$(bionic_line \
    "$(printf '  %s %-30s ' "$_doctor_pa_sym" "permission answers")" \
    "${_doctor_pa_state} · log " "$(_doctor_tilde "$_doctor_pa_log")")")"
else
  _run_add "$(_doctor_item "$DOCTOR_NIL" "permission answers" \
    "${_doctor_pa_state} · no log path — HOME is not set")"
fi

# Predecessors: each dead session with any state (`patrol_dead_sessions`, the walk the sweep deletes with), one
# line each; RESOURCES drops the same sessions.
_doctor_dead_sids=""
_doctor_dead_n=0
while IFS= read -r _dead_sid; do
  [ -n "$_dead_sid" ] || continue
  _doctor_dead_sids="${_doctor_dead_sids} ${_dead_sid} "
  _doctor_dead_n=$((_doctor_dead_n + 1))
  _dead_files=0
  while IFS= read -r _dead_f; do
    [ -n "$_dead_f" ] && _dead_files=$((_dead_files + 1))
  done <<EOF2
$(patrol_session_state_files "$DOCTOR_ROOT" "$_dead_sid")
EOF2
  _dead_state="$(patrol_roster_state "$DOCTOR_ROOT" "$_dead_sid" 2>/dev/null)"
  _dead_open="$(line_field "$_dead_state" open)"
  case "$_dead_open" in ''|*[!0-9]*) _dead_open=0 ;; esac
  # `–`: hooks/session-start.sh sweeps these; only a failed sweep is a fix.
  if [ "$_dead_open" -gt 0 ]; then
    _run_add "$(_doctor_item "$DOCTOR_NIL" "predecessor ${_dead_sid%%-*}" \
      "${_dead_files} leftover $(english_noun "$_dead_files" file files) · ${_dead_open} open $(english_noun "$_dead_open" row rows) — a /clear left them unclosed")"
  else
    _run_add "$(_doctor_item "$DOCTOR_NIL" "predecessor ${_dead_sid%%-*}" \
      "${_dead_files} leftover $(english_noun "$_dead_files" file files) — nothing open; the session is gone")"
  fi
done <<EOF
$(patrol_dead_sessions "$DOCTOR_ROOT" "${CLAUDE_CODE_SESSION_ID:-}")
EOF

if bionic_check_fires dead-session-state; then
  _doctor_sweep_rc="$(bionic_check_sweep_failed_rc)"
  fix "the automatic dead-session sweep failed (rc=${_doctor_sweep_rc:-?}) → $(bionic_check_hint dead-session-state)"
fi

# Auto memory: this project's settings turning it on, or memory files written before it. Party `user`; the ✗ row
# prints whole, since its path and key are the instruction.
AUTO_MEMORY_FIRES=no; bionic_check_fires auto-memory && AUTO_MEMORY_FIRES=yes
if [ "$AUTO_MEMORY_FIRES" = "yes" ]; then
  _run_add "$(_doctor_rtrim "$(printf '  %s %-30s %s' "$DOCTOR_BAD" "$(bionic_check_label auto-memory)" "$(bionic_check_hint auto-memory)")")"
  fix "auto memory is on for this project → $(bionic_check_hint auto-memory)"
elif [ "$AUTO_MEMORY_OVERRIDE" = "unknown" ]; then
  _run_add "$(_doctor_item "$DOCTOR_NIL" "$(bionic_check_label auto-memory)" "project settings unreadable (jq missing, or a file does not parse)")"
else
  # Printed whole: `_doctor_item`'s cut would end the claim.
  _run_add "$(_doctor_rtrim "$(printf '  %s %-30s %s' "$DOCTOR_OK" "$(bionic_check_label auto-memory)" "no override in project settings, no memory files under its slug")")"
fi

# `.bionic` links under .worktrees/ that resolve elsewhere; `worktree_legacy_links` tells them from the alias.
_doctor_links=""; _doctor_link_n=0
while IFS= read -r _wt_link; do
  [ -n "$_wt_link" ] || continue
  _doctor_link_n=$((_doctor_link_n + 1))
  _wt_name="${_wt_link%/.bionic}"; _wt_name="${_wt_name##*/}"
  _doctor_links="${_doctor_links}${_doctor_links:+, }${_wt_name}"
done < <(worktree_legacy_links "${DOCTOR_ROOT}")
if [ "$_doctor_link_n" -gt 0 ]; then
  _run_add "$(_doctor_item "$DOCTOR_BAD" "legacy .bionic symlinks" \
    "${_doctor_link_n} under .worktrees/ (${_doctor_links})")"
  # The names stay on the row: a fix line is bounded.
  fix "${_doctor_link_n} legacy .bionic $(english_noun "$_doctor_link_n" symlink symlinks) under .worktrees/ → spawn-worktree.sh remove"
fi

# RESTART NEEDED: the classes on the row, the load moment on the fix line.

# A clock time, not an age: which side of a load a moment falls is the fact.
_doctor_iso_short() {  # <YYYY-MM-DDTHH:MM:SSZ> -> "2026-09-03 02:06Z", or the input as it came
  case "${1:-}" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]*) printf '%s %sZ' "${1:0:10}" "${1:11:5}" ;;
    *) printf '%s' "${1:-?}" ;;
  esac
}

while IFS=$'\t' read -r _rs_pid _rs_sid _rs_started _rs_classes _rs_reload; do
  [ -n "$_rs_pid" ] || continue
  _run_add "$(_doctor_item "$DOCTOR_BAD" "restart needed" "pid ${_rs_pid} — ${_rs_classes} changed since load")"
  if [ "${_rs_reload:--}" != - ]; then
    fix "pid ${_rs_pid} loaded ${_rs_classes}, or reloaded since $(_doctor_iso_short "$_rs_reload") → exit claude and start it again"
  else
    fix "pid ${_rs_pid} loaded ${_rs_classes} at $(_doctor_iso_short "$_rs_started") → exit claude and start it again"
  fi
done <<EOF
$(_doctor_restart_stale)
EOF
fi  # _doctor_want PROJECT FIXES

if ! _doctor_filtering; then
# == The machine, and the budget each live session recorded on it.
RESOURCES_ROWS=""
_res_add() { RESOURCES_ROWS="${RESOURCES_ROWS}$1"$'\n'; }

_doctor_probe_line="$(resources_probe 2>/dev/null)"
if [ -n "$_doctor_probe_line" ]; then
  _p_get() { printf '%s' "$_doctor_probe_line" | tr ' ' '\n' | grep "^$1=" | head -1 | cut -d= -f2-; }
  _res_add "$(_doctor_item "$DOCTOR_NIL" "machine" \
    "$(_p_get cores) cores · $(_p_get mem_gb) GB · $(_p_get disk_free_gb) GB free · load $(_p_get load_1m) · $(_p_get os)")"
else
  _res_add "$(_doctor_item "$DOCTOR_NIL" "machine" "unknown — the resources probe did not answer")"
fi

# A store nothing has asked yet is not made.
if declare -F gate_share >/dev/null 2>&1; then
  _g_share="$(gate_share)"
  case "$(detect_share)" in *"state=file "*) _g_from="set in bionic/share" ;; *) _g_from="the default; no share file" ;; esac
  _res_add "$(_doctor_item "$DOCTOR_NIL" "share" "${_g_share}% of this machine (${_g_from})")"
  if [ -d "$(gate_dir)/requests" ]; then
    _g_st="$(gate_state 2>/dev/null)"
    _g_f() { printf '%s' "$_g_st" | tr ' ' '\n' | sed -n "s/^$1=//p" | head -1; }
    if [ -n "$_g_st" ]; then
      _res_add "$(_doctor_item "$DOCTOR_NIL" "gate" "used $(_g_f used)% · admitted $(_g_f admitted) · waiting $(_g_f waiting) · load $(_g_f load) · promised $(_g_f promised)")"
    else
      _res_add "$(_doctor_item "$DOCTOR_NIL" "gate" "unreadable — its lock could not be had")"
    fi
  else
    _res_add "$(_doctor_item "$DOCTOR_NIL" "gate" "no store yet — nothing has asked the gate")"
  fi
fi

# The attestations are this project's files, live writer or not: a `/clear` re-keys the session. Each is read by
# the schema's owner, `preflight-probe.sh --read`.
_doctor_probe_sh="${_doctor_payload_root}/hooks/preflight-probe.sh"
_doctor_budgets=0
_doctor_att_dead=0
for _l_att in "${DOCTOR_ROOT}/.bionic/tmp/"preflight-*.state; do
  [ -f "$_l_att" ] || continue
  _l_sid="${_l_att##*/preflight-}"; _l_sid="${_l_sid%.state}"
  [ -n "$_l_sid" ] || continue
  # A dead session's attestation is its predecessor line.
  case "$_doctor_dead_sids" in
    *" ${_l_sid} "*) _doctor_att_dead=$((_doctor_att_dead + 1)); continue ;;
  esac
  _doctor_budgets=$((_doctor_budgets + 1))
  if ! _l_rec="$(bash "$_doctor_probe_sh" --read "$_l_att" 2>/dev/null)"; then
    _res_add "$(_doctor_item "$DOCTOR_NIL" "session ${_l_sid%%-*}" \
      "its attestation is not one this build can read")"
    continue
  fi
  _l_budget="$(printf '%s\n' "$_l_rec" | grep -m1 '^budget=' | cut -d= -f2-)"
  if [ -n "$_l_budget" ]; then
    _res_add "$(_doctor_item "$DOCTOR_OK" "session ${_l_sid%%-*}" "$_l_budget")"
  else
    _res_add "$(_doctor_item "$DOCTOR_NIL" "session ${_l_sid%%-*}" "no budget recorded")"
  fi
done
# When every attestation is a dead session's, the line says so.
if [ "$_doctor_budgets" -eq 0 ] && [ "$_doctor_att_dead" -gt 0 ]; then
  _res_add "$(_doctor_item "$DOCTOR_NIL" "no live session" \
    "${_doctor_att_dead} $(english_noun "$_doctor_att_dead" attestation attestations) here, every one from a session that is gone — see PATROL")"
elif [ "$_doctor_budgets" -eq 0 ]; then
  _res_add "$(_doctor_item "$DOCTOR_NIL" "no session" "none has taken an attestation in this project")"
fi

# == What is left to fix, raised before anything prints.

# Load state first: where the plugin did not load, every other line is moot.
case "$LOAD_STATE" in
  failed)
    fix "bionic is installed but the CLI refused to load it → install what LOAD STATE names" ;;
  absent)
    fix "bionic is not installed for this CLI → claude plugin install ${BIONIC_PLUGIN_ID}" ;;
esac

# Half-uninstalled: setup cannot repair it; the curl door, printed by the verdict, is the fix.
if [ "$HALF_STATE" = "yes" ]; then
  fix "this machine is half-uninstalled — the CLI no longer knows bionic. Finish with:"
fi
# The `set -o pipefail` wrapper: bash given an empty stream exits 0, so a failed fetch would look like success.

# Whether each leftover fires is asked once, of the table; the lines and the ENVIRONMENT rows read the answer.
HOOK_FILES_FIRES=no;   bionic_check_fires legacy-hook-files   && HOOK_FILES_FIRES=yes
AGENT_COPIES_FIRES=no; bionic_check_fires legacy-agent-copies && AGENT_COPIES_FIRES=yes
LEGACY_ALIAS_FIRES=no; bionic_check_fires legacy-alias        && LEGACY_ALIAS_FIRES=yes
LEGACY_HOOKS_FIRES=no; bionic_check_fires legacy-hooks        && LEGACY_HOOKS_FIRES=yes
SKILL_COPY_FIRES=no;   bionic_check_fires legacy-skill-copy   && SKILL_COPY_FIRES=yes

if [ "$HOOK_FILES_FIRES" = "yes" ]; then
  fix "${HOOK_FILES_COUNT} legacy hook $(english_noun "$HOOK_FILES_COUNT" file files) in the claude-home → run $(bionic_check_hint legacy-hook-files)"
fi
if [ "$AGENT_COPIES_FIRES" = "yes" ]; then
  fix "${INST_AGENT_DRIFT} installed agent $(english_noun "$INST_AGENT_DRIFT" copy copies) differ from the payload → run $(bionic_check_hint legacy-agent-copies)"
fi

if [ "$HAVE_JQ" = "no" ]; then
  fix "several facts below read unknown without it → install jq ($(bionic_check_hint tool:jq) does)"
fi

# The actionable absences as one named line.
if [ -n "$ABSENT_NAMES" ]; then
  _doctor_absent_list="$(bionic_trunc "$ABSENT_NAMES" 44)"
  fix "${N_ABSENT_ACTIONABLE} $(english_noun "$N_ABSENT_ACTIONABLE" dependency dependencies) absent (${_doctor_absent_list}) → run $(bionic_check_route setup)" \
      "$N_ABSENT_ACTIONABLE"
fi

# The core absences on their own line, routed to the CLI.
if [ -n "$ABSENT_CORE_NAMES" ]; then
  _doctor_core_route="$(bionic_check_route cli)"
  _doctor_core_head="${N_ABSENT_CORE} core $(english_noun "$N_ABSENT_CORE" dependency dependencies) absent ("
  # The names get the width the sentence and route leave: the route grows with the catalog name.
  _doctor_absent_core="$(bionic_trunc "$ABSENT_CORE_NAMES" \
    "$(( BIONIC_LINE_WIDTH - $(bionic_cols "→ ${_doctor_core_head}) → ${_doctor_core_route}") ))")"
  fix "${_doctor_core_head}${_doctor_absent_core}) → ${_doctor_core_route}" "$N_ABSENT_CORE"
fi

# Whether an environment name fires is the table's: its value is not bionic's. Set but not live is a restart.
ENV_MISSING=0
for _env_key in $ENV_KEYS; do
  bionic_check_fires "env:${_env_key}" && ENV_MISSING=$((ENV_MISSING + 1))
done
if [ "$ENV_MISSING" -gt 0 ]; then
  fix "${ENV_MISSING} of bionic's environment settings $(english_noun "$ENV_MISSING" is are) not what bionic sets → run $(bionic_check_route setup)" \
      "$ENV_MISSING"
fi

# A stale proxy block: the `claude-proxy` row fires on absent, an offer, so this line is not the table's.
[ "$RC_PROXY_STATE" = "stale" ] && fix "the claude() shell proxy is an older line → run $(bionic_check_hint claude-proxy)"
# Malformed markers, here and below: every writer refuses them, so the fix is by hand.
[ "$PRINCIPLES_STATE" = "malformed" ] && \
  fix "bionic's working-principles markers in $(_doctor_tilde "$(principles_file)") do not pair up → fix them by hand"
[ "$RC_PROXY_STATE" = "malformed" ] && \
  fix "bionic's claude() markers do not pair up in $(_doctor_tilde "$(rc_file)") → fix them by hand"
[ "$RC_PROXY_STATE" = "not-a-file" ] && \
  fix "$(_doctor_tilde "$(rc_file)") is $(markers_regular "$(rc_file)") → fix it by hand"
[ "$PRINCIPLES_STATE" = "not-a-file" ] && \
  fix "$(_doctor_tilde "$(principles_file)") is $(markers_regular "$(principles_file)") → fix it by hand"
[ "$LEGACY_ALIAS_STATE" = "malformed" ] && \
  fix "the retired alias block's markers do not pair up in $(_doctor_tilde "$(_detect_shell_rc)") → fix them by hand"

[ "$LEGACY_ALIAS_FIRES" = "yes" ] && fix "the legacy .zshrc alias block is still there → run $(bionic_check_hint legacy-alias)"
if [ "$LEGACY_HOOKS_FIRES" = "yes" ]; then
  fix "${LEGACY_HOOK_COUNT} legacy-channel managed-hook $(english_noun "$LEGACY_HOOK_COUNT" entry entries) in settings.json → run $(bionic_check_hint legacy-hooks)"
fi
[ "$SKILL_COPY_FIRES" = "yes" ] && fix "a legacy skill copy is installed, arming the same walls twice → run $(bionic_check_hint legacy-skill-copy)"

# Setup's rows for the retired permission block and the mode, asked once for ENVIRONMENT too.
PERM_BLOCK_STATE=no; bionic_check_fires legacy-permission-block && PERM_BLOCK_STATE=yes
PERM_MODE_STATE=no;  bionic_check_fires permission-mode         && PERM_MODE_STATE=yes
[ "$PERM_BLOCK_STATE" = "yes" ] && \
  fix "bionic's retired permission block is still in settings.json → run $(bionic_check_hint legacy-permission-block)"
[ "$PERM_MODE_STATE" = "yes" ] && \
  fix "the default permission mode is not ${BIONIC_DEFAULT_PERMISSION_MODE} → run $(bionic_check_hint permission-mode)"

# A native plugin the registry lost while its files stayed, which the dependency row cannot tell apart. Setup
# restores it with no download; a `core` row's CLI route does fetch.
for _rr_name in $(dep_names_kind native); do
  bionic_check_fires "registry-row:${_rr_name}" || continue
  _rr_hint="$(bionic_check_hint "registry-row:${_rr_name}")"
  if [ "$_rr_hint" = "$DOCTOR_SETUP_ROUTE" ]; then
    fix "${_rr_name} lost its entry but its files are still on disk → ${_rr_hint} restores it, no download"
  else
    fix "${_rr_name} lost its entry but its files are still on disk → ${_rr_hint}"
  fi
done

if [ "$PLUGIN_HOOKS" = "degraded" ] || [ "$PLUGIN_HOOKS" = "absent" ]; then
  # Terse: the hint is long.
  fix "hooks ${PLUGIN_HOOKS} → $(detect_reconverge_hint hooks)"
fi

# A directory feed's lag is nominal: the CLI runs the tree.
if [ "$FEED_KIND" = "git" ] && [ "$LATEST_STATE" = "lag" ]; then
  fix "bionic ${LATEST_INSTALLED} installed, ${LATEST_LATEST} available → claude plugin update bionic@bionic"
fi


# == The report. The header names the payload that answered: a checkout run in place, else the install.
if [ "$(detect_checkout_verdict "$DOCTOR_REPO_ROOT" "$DOCTOR_ROOT")" = "in place" ]; then
  DOCTOR_IN_PLACE="$(detect_loaded_line "$DOCTOR_ROOT")"
else
  DOCTOR_IN_PLACE=""
fi
if [ -n "$DOCTOR_IN_PLACE" ]; then
  echo "Bionic Doctor — ${DOCTOR_IN_PLACE}"
else
  echo "Bionic Doctor — payload ${PLUGIN_VERSION} @ ${PAYLOAD_SHA}"
fi

# Which checkout the CLI loads the plugin from (`detect_checkout_verdict`): the bracket is the protected tail.
if [ "$MP_SOURCE_STATE" -eq 0 ] && [ -n "$MP_SOURCE_PATH" ]; then
  _doctor_checkout_verdict="$(detect_checkout_verdict "$DOCTOR_REPO_ROOT")"
  # In place, the install is named without claiming it runs.
  if [ -n "$DOCTOR_IN_PLACE" ]; then
    printf '%s\n' "$(_doctor_rtrim "$(bionic_line "plugin source: " "$MP_SOURCE_PATH" \
      " [${_doctor_checkout_verdict}, installed — not what this session runs]")")"
  elif [ "$_doctor_checkout_verdict" = "this checkout" ]; then
    printf '%s\n' "$(_doctor_rtrim "$(bionic_line "plugin source: " "$MP_SOURCE_PATH" " [this checkout]")")"
  elif [ "$_doctor_checkout_verdict" = "github feed" ]; then
    printf '%s\n' "$(_doctor_rtrim "$(bionic_line "plugin source: " "$MP_SOURCE_PATH" " [github feed]")")"
  else
    printf '%s\n' "$(_doctor_rtrim "$(bionic_line "plugin source: " "$MP_SOURCE_PATH" \
      " [${_doctor_checkout_verdict} — the CLI loads the plugin from THERE]")")"
  fi
else
  echo "plugin source: unregistered"
fi

# == The verdict. Setup-fixable problems collapse into one line; each other problem gets its own.
if [ "$N_FIX" = "0" ]; then
  echo "→ Nothing to do. This machine is fully set up."
else
  _doctor_verdict="→ ${N_FIX} $(english_noun "$N_FIX" problem problems)."
  if [ -n "$FIX_NAMES_SETUP" ]; then
    _doctor_verdict="${_doctor_verdict} Run ${DOCTOR_SETUP_ROUTE} to fix: ${FIX_NAMES_SETUP}"
    # Cut, never wrapped; the count stays exact.
    _doctor_verdict="$(bionic_trunc "$_doctor_verdict" "$BIONIC_LINE_WIDTH")"
  fi
  printf '%s\n' "$_doctor_verdict"
  if [ -n "$FIX_LINES_OTHER" ]; then
    _doctor_print_other_fixes
    [ "$HALF_STATE" = "yes" ] && \
      echo "   bash -c 'set -o pipefail; curl -fsSL ${BIONIC_REMOVE_RAW_URL} | bash'"
  fi
fi

# == Table 1, what ships inside the plugin: a reinstall repairs it.
fi  # the whole-page gate, closed so a filtered run can print this table alone
if _doctor_want NATIVE; then
echo ""
echo "BIONIC NATIVE — ships inside the plugin"
_doctor_native_row " " "component" "count" "detail"
# A git feed compares against the marketplace clone; a directory feed reads the tree against the registered cache.
case "$FEED_KIND" in
  git)
    case "$LATEST_STATE" in
      current)
        _doctor_native_row "$DOCTOR_OK" "version" "$LATEST_INSTALLED" "up to date" ;;
      lag)
        _doctor_native_row "$DOCTOR_BAD" "version" "$LATEST_INSTALLED" \
          "${LATEST_LATEST} available" " → claude plugin update bionic@bionic" ;;
      ahead)
        # Newer than an update would fetch: not actionable.
        _doctor_native_row "$DOCTOR_NIL" "version" "$LATEST_INSTALLED" \
          "newer than the marketplace copy (${LATEST_LATEST}) — no action" ;;
      *)
        _doctor_native_row "$DOCTOR_NIL" "version" "?" "unknown — ${LATEST_CAUSE}" ;;
    esac ;;
  directory)
    case "$REG_SHA_STATE" in
      match)
        _doctor_native_row "$DOCTOR_OK" "version" "$PLUGIN_VERSION" "tree matches the registered cache" ;;
      lag)
        _doctor_native_row "$DOCTOR_NIL" "version" "$PLUGIN_VERSION" \
          "cache lags this tree — $(detect_reconverge_hint lag)" ;;
      not-in-repo)
        _doctor_native_row "$DOCTOR_NIL" "version" "$PLUGIN_VERSION" \
          "registered build not in this tree — $(detect_reconverge_hint lag)" ;;
      *)
        _doctor_native_row "$DOCTOR_NIL" "version" "?" "unknown — ${REG_SHA_CAUSE}" ;;
    esac ;;
  *)
    _doctor_native_row "$DOCTOR_NIL" "version" "?" \
      "unknown — the marketplace feed kind could not be determined" ;;
esac
if [ "$SKILLS_OK" = "$SKILLS_TOTAL" ] && [ "$SKILLS_TOTAL" -gt 0 ]; then
  _doctor_native_row "$DOCTOR_OK" "skills" "${SKILLS_OK}/${SKILLS_TOTAL}" "$SKILL_NAMES"
else
  _doctor_native_row "$DOCTOR_BAD" "skills" "${SKILLS_OK}/${SKILLS_TOTAL}" \
    "a skill directory carries no SKILL.md → reinstall the plugin"
fi
case "$AGENT_STATE" in
  stock)
    _doctor_native_row "$DOCTOR_OK" "agents" "${AGENT_TOTAL}/${AGENT_TOTAL}" "stock" ;;
  modified)
    # `–`: editing installed role files is allowed.
    _doctor_native_row "$DOCTOR_NIL" "agents" \
      "$((AGENT_TOTAL - AGENT_MODIFIED))/${AGENT_TOTAL}" \
      "${AGENT_MODIFIED} edited locally (${AGENT_NAMES//,/, }) — reinstall restores stock" ;;
  *)
    _doctor_native_row "$DOCTOR_NIL" "agents" "?/${AGENT_TOTAL}" "unknown — ${AGENT_CAUSE}" ;;
esac
case "$PLUGIN_HOOKS" in
  ok)
    _doctor_native_row "$DOCTOR_OK" "hooks" "${HOOK_RESOLVING}/${HOOK_TOTAL}" "" ;;
  absent)
    _doctor_native_row "$DOCTOR_BAD" "hooks" "0/0" \
      "the payload carries no hooks/hooks.json → reinstall the plugin" ;;
  *)
    _doctor_native_row "$DOCTOR_BAD" "hooks" "${HOOK_RESOLVING}/${HOOK_TOTAL}" \
      "$(detect_reconverge_hint hooks)" ;;
esac
if [ "$WALLS_OK" = "$WALLS_TOTAL" ] && [ "$WALLS_TOTAL" -gt 0 ]; then
  _doctor_native_row "$DOCTOR_OK" "walls" "${WALLS_OK}/${WALLS_TOTAL}" \
    "every wall resolves its library"
else
  _doctor_native_row "$DOCTOR_BAD" "walls" "${WALLS_OK}/${WALLS_TOTAL}" \
    "a wall that cannot read a command refuses it"
  printf '%s' "$WALL_ROWS"
fi
if [ -z "$START_COST_US" ]; then
  _doctor_native_row "$DOCTOR_NIL" "starts" "—" "not measured: no program to start"
elif [ "$START_SLOW" -eq 0 ]; then
  _doctor_native_row "$DOCTOR_OK" "starts" "${START_COST_TEN} ms" "every timed wall fits its limit at this cost"
else
  _doctor_native_row "$DOCTOR_BAD" "starts" "${START_COST_TEN} ms" "${START_SLOW} timed wall(s) would overrun at this cost"
  printf '%s' "$START_ROWS"
fi
if [ "$COMMANDS_OK" = "$COMMANDS_TOTAL" ] && [ "$COMMANDS_TOTAL" -gt 0 ]; then
  _doctor_native_row "$DOCTOR_OK" "commands" "${COMMANDS_OK}/${COMMANDS_TOTAL}" "$COMMAND_NAMES"
else
  _doctor_native_row "$DOCTOR_BAD" "commands" "${COMMANDS_OK}/${COMMANDS_TOTAL}" \
    "a command file is empty → reinstall the plugin"
fi
# Printed only when true: a payload on disk this session is not running.
case "$LOAD_STATE" in
  loaded) ;;
  failed)
    _doctor_native_row "$DOCTOR_BAD" "plugin" "—" "the CLI refused to load it: ${LOAD_ERROR}" ;;
  absent)
    _doctor_native_row "$DOCTOR_BAD" "plugin" "—" \
      "not installed for this CLI → claude plugin install ${BIONIC_PLUGIN_ID}" ;;
  *)
    _doctor_native_row "$DOCTOR_NIL" "plugin" "—" "load state unknown — ${LOAD_CAUSE}" ;;
esac
[ "$HALF_STATE" = "yes" ] && \
  _doctor_native_row "$DOCTOR_BAD" "install" "—" "half-uninstalled — the CLI no longer knows bionic"
printf '%s' "$DUP_ROWS"
fi  # _doctor_want NATIVE
if ! _doctor_filtering; then

# == Table 2, the tools and plugins bionic depends on.
echo ""
# The doctor suites read the heading's text.
echo "THIRD PARTY — tools and plugins bionic depends on"
_doctor_third_row " " "name" "version" "source" "state"
printf '%s' "$THIRD_ROWS"

# == The install record: what `remove` may act on, one row per name; a name the table lacks is `unknown`.
echo ""
echo "INSTALL RECORD — what bionic installed; remove acts on these and on registry-proven plugins"
INSTALL_RECORD_ROWS="$(dep_record_rows)"
if [ -z "$INSTALL_RECORD_ROWS" ]; then
  echo "  none recorded"
else
  while IFS=$'\t' read -r _rec_name _rec_kind _rec_at _rec_ver; do
    [ -n "$_rec_name" ] || continue
    if dep_row "$_rec_name" >/dev/null 2>&1; then
      printf '  %s %-19s %s  bionic %s\n' "$(_doctor_cell "$_rec_name" 21)" "$_rec_kind" "$_rec_at" "$_rec_ver"
    else
      printf '  %s unknown — bionic'\''s table no longer holds it; remove never acts on it\n' \
        "$(_doctor_cell "$_rec_name" 21)"
    fi
  done <<< "$INSTALL_RECORD_ROWS"
fi

# == Table 3, the environment: `env_get` (what a new session gets) and `env_live` (this process). Written and not
# live is a restart, `–`; unwritten is ✗.
echo ""
echo "ENVIRONMENT"
# The instruction the cut may not eat: an rc row names a path of unbounded length.
_doctor_env3() {  # <symbol> <setting> <value> <state> [<instruction>]
  printf '%s\n' "$(_doctor_rtrim \
    "$(bionic_line "  $1 $(_doctor_cell "$2" 36) $(_doctor_cell "$3" 13) " "${4:-}" "${5:-}")")"
}
printf '    %-36s %-13s %s\n' "setting" "value" "state"
for _env_key in $ENV_KEYS; do
  _env_hint="$(bionic_check_hint "env:${_env_key}" 2>/dev/null)" || _env_hint=""
  _env_configured="$(env_get "$_env_key" 2>/dev/null)" || _env_configured=""
  if bionic_check_fires "env:${_env_key}"; then _env_fires=yes; else _env_fires=no; fi
  if _env_live_value="$(env_live "$_env_key" 2>/dev/null)"; then _env_is_live=yes; else _env_is_live=no; fi
  if [ "$_env_fires" = "no" ]; then
    if [ "$_env_is_live" = "yes" ]; then
      _doctor_env3 "$DOCTOR_OK" "$_env_key" "${_env_configured:-—}" "live in session"
    else
      _doctor_env3 "$DOCTOR_NIL" "$_env_key" "${_env_configured:-—}" "written, restart to pick it up"
    fi
  elif [ -n "$_env_configured" ]; then
    _doctor_env3 "$DOCTOR_BAD" "$_env_key" "$_env_configured" "not the value bionic sets${_env_hint:+ → ${_env_hint}}"
  elif [ "$_env_is_live" = "yes" ]; then
    # Live and not written: it dies with this session.
    _doctor_env3 "$DOCTOR_BAD" "$_env_key" "$_env_live_value" "live in session, not written${_env_hint:+ → ${_env_hint}}"
  else
    _doctor_env3 "$DOCTOR_BAD" "$_env_key" "—" "not set${_env_hint:+ → ${_env_hint}}"
  fi
done
# The claude() proxy is an offer: absent is `–` with the route. Its state is env.sh's `rc_state`, so a claude()
# outside bionic's markers is not bionic's. `stale` is ✗ with its fix; `changed` is the user's to edit.
_rc_proxy_label="$(bionic_check_label claude-proxy)"
_rc_proxy_hint="$(bionic_check_hint claude-proxy)"
if [ "$RC_PROXY_STATE" = "yes" ]; then
  _doctor_env3 "$DOCTOR_OK" "$_rc_proxy_label" "on" \
    "in $(_detect_shell_rc)" " — new shells pick it up"
elif [ "$RC_PROXY_STATE" = "stale" ]; then
  _doctor_env3 "$DOCTOR_BAD" "$_rc_proxy_label" "stale" \
    "in $(_detect_shell_rc)" " — ${_rc_proxy_hint} rewrites it"
elif [ "$RC_PROXY_STATE" = "changed" ]; then
  _rc_proxy_range="$(rc_block_range)"
  _doctor_env3 "$DOCTOR_NIL" "$_rc_proxy_label" "changed" \
    "lines ${_rc_proxy_range% *} to ${_rc_proxy_range#* } of $(_doctor_tilde "$(rc_file)")" " — edit it by hand"
elif [ "$RC_PROXY_STATE" = "malformed" ]; then
  _rc_proxy_where="$(markers_check "$(rc_file)" "$RC_START" "$RC_END")"
  _doctor_env3 "$DOCTOR_BAD" "$_rc_proxy_label" "malformed" "${_rc_proxy_where%%$'\n'*}"
elif [ "$RC_PROXY_STATE" = "not-a-file" ]; then
  _rc_proxy_what="$(markers_regular "$(rc_file)")"
  _doctor_env3 "$DOCTOR_BAD" "$_rc_proxy_label" "$(markers_regular_cell "$_rc_proxy_what")" "$(_doctor_tilde "$(rc_file)") is ${_rc_proxy_what}"
else
  _doctor_env3 "$DOCTOR_NIL" "$_rc_proxy_label" "—" "not set — ${_rc_proxy_hint} offers it"
fi
# The working principles, an offer too: edited is a state setup brings up to date; malformed is the fault.
_principles_label="$(bionic_check_label working-principles)"
_principles_hint="$(bionic_check_hint working-principles)"
case "$PRINCIPLES_STATE" in
  present)   _doctor_env3 "$DOCTOR_OK"  "$_principles_label" "on"     "in $(_doctor_tilde "$(principles_file)")" ;;
  edited)    _doctor_env3 "$DOCTOR_NIL" "$_principles_label" "edited" "differs from bionic's text — setup brings it up to date" ;;
  malformed) _principles_where="$(principles_where)"
             _doctor_env3 "$DOCTOR_BAD" "$_principles_label" "malformed" "${_principles_where%%$'\n'*}" ;;
  not-a-file) _principles_what="$(markers_regular "$(principles_file)")"
              _doctor_env3 "$DOCTOR_BAD" "$_principles_label" "$(markers_regular_cell "$_principles_what")" \
               "$(_doctor_tilde "$(principles_file)") is ${_principles_what}" ;;
  *)         _doctor_env3 "$DOCTOR_NIL" "$_principles_label" "—"      "not set — ${_principles_hint} offers it" ;;
esac
# The notification channel, read only, no send. A topic with no channel file means nothing is sent.
_notify_label="$(bionic_check_label notify)"
_notify_hint="$(bionic_check_hint notify)"
case "$(bionic_check_notify_state)" in
  declared) _notify_reads="$(bionic_check_notify_reads)"
            if [ -n "$_notify_reads" ]; then
              _doctor_env3 "$DOCTOR_OK" "$_notify_label" "on" "reads ${_notify_reads%% *} from ${_notify_reads#* }"
            else
              _doctor_env3 "$DOCTOR_NIL" "$_notify_label" "on" "$(_doctor_tilde "$(bionic_check_notify_file)") names no topic-from= line, so no notification can go"
            fi ;;
  offered)  _doctor_env3 "$DOCTOR_NIL" "$_notify_label" "—" "not set — " "${_notify_hint}'s notify item"
            printf '%s\n' "$(bionic_line "      " "${BIONIC_NOTIFY_TOPIC_FROM#*:} is in ${BIONIC_NOTIFY_TOPIC_FROM%%:*} but no channel file exists, so nothing is sent")" ;;
  *)        _doctor_env3 "$DOCTOR_NIL" "$_notify_label" "—" "not set — set ${BIONIC_NOTIFY_TOPIC_FROM#*:} in ${BIONIC_NOTIFY_TOPIC_FROM%%:*}, then ${_notify_hint} offers it" ;;
esac
# The leftovers print only when they fire.

[ "$LEGACY_ALIAS_FIRES" = "yes" ] && \
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label legacy-alias)" \
    "present → $(bionic_check_hint legacy-alias)"
# An rc that is no file is the claude() row's to say.
if [ "$LEGACY_ALIAS_STATE" = "malformed" ]; then
  _legacy_alias_where="$(markers_check "$(_detect_shell_rc)" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END")"
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label legacy-alias)" "malformed — ${_legacy_alias_where%%$'\n'*}"
fi
# A retired alias in a form bionic never wrote: named by line number, the user's to edit.
if [ "$LEGACY_ALIAS_STATE" != "not-a-file" ]; then
  _legacy_alias_scan="$(bionic_legacy_alias_lines "$(_detect_shell_rc)")"
  _legacy_alias_theirs="${_legacy_alias_scan#* theirs=}"
  _legacy_alias_bound="${_legacy_alias_scan#* bound=}"; _legacy_alias_bound="${_legacy_alias_bound%% *}"
  _legacy_alias_why="${_legacy_alias_scan#* why=}"; _legacy_alias_why="${_legacy_alias_why%% *}"
  [ -n "$_legacy_alias_theirs" ] && \
    _doctor_env_row "$DOCTOR_NIL" "retired alias, not in a form bionic wrote" \
      "$(bionic_line_numbers_words "$_legacy_alias_theirs") of $(_doctor_tilde "$(_detect_shell_rc)")" " → edit it by hand"
  # Bionic's own line where removing it would change the user's code, or its shell cannot say: the user's.
  if [ -n "$_legacy_alias_bound" ]; then
    case "$_legacy_alias_why" in
      hand)     _legacy_alias_label="retired alias, bionic's old line"; _legacy_alias_tail=" → delete it by hand" ;;
      ok)       _legacy_alias_label="retired alias, bionic's, in your own code"; _legacy_alias_tail=" → edit it by hand" ;;
      no-shell) _legacy_alias_label="retired alias, $(bionic_rc_shell "$(_detect_shell_rc)") is not installed"; _legacy_alias_tail=" → edit it by hand" ;;
      no-parse) _legacy_alias_label="retired alias, the rc does not parse"; _legacy_alias_tail=" → edit it by hand" ;;
      *)        _legacy_alias_label="retired alias, bionic cannot check it"; _legacy_alias_tail=" → edit it by hand" ;;
    esac
    _doctor_env_row "$DOCTOR_NIL" "$_legacy_alias_label" \
      "$(bionic_line_numbers_words "$_legacy_alias_bound") of $(_doctor_tilde "$(_detect_shell_rc)")" "$_legacy_alias_tail"
  fi
  # The block where taking it out would change the user's code: the user's.
  if [ "$LEGACY_ALIAS_STATE" = "yes" ]; then
    _legacy_alias_block="$(markers_block_alone "$(_detect_shell_rc)" "$BIONIC_ALIAS_START" "$BIONIC_ALIAS_END")"
    case "$_legacy_alias_block" in
      alone=yes*) ;;
      *) _legacy_alias_why="${_legacy_alias_block#* why=}"; _legacy_alias_why="${_legacy_alias_why%% *}"
         _legacy_alias_first="${_legacy_alias_block#* first=}"; _legacy_alias_first="${_legacy_alias_first%% *}"
         case "$_legacy_alias_why" in
           ok) _legacy_alias_label="retired alias, bionic's, in your own code"; _legacy_alias_tail=" → edit it by hand" ;;
           changed) _legacy_alias_label="retired alias block, changed since written"; _legacy_alias_tail=" → edit it by hand" ;;
           no-shell) _legacy_alias_label="retired alias, $(bionic_rc_shell "$(_detect_shell_rc)") is not installed"; _legacy_alias_tail=" → edit it by hand" ;;
           no-parse) _legacy_alias_label="retired alias, the rc does not parse"; _legacy_alias_tail=" → edit it by hand" ;;
           *)  _legacy_alias_label="retired alias, bionic cannot check it"; _legacy_alias_tail=" → edit it by hand" ;;
         esac
         _doctor_env_row "$DOCTOR_NIL" "$_legacy_alias_label" \
           "lines ${_legacy_alias_first} to ${_legacy_alias_block##* last=} of $(_doctor_tilde "$(_detect_shell_rc)")" "$_legacy_alias_tail" ;;
    esac
  fi
  if [ "$LEGACY_ALIAS_STATE" = "yes" ] && ! markers_writable "$(_detect_shell_rc)"; then
    _doctor_env_row "$DOCTOR_NIL" "$(bionic_check_label legacy-alias)" \
      "read-only: $(_doctor_tilde "$(_detect_shell_rc)")" " → make it writable to let bionic remove it"
  fi
fi
if [ "$LEGACY_HOOKS_FIRES" = "yes" ]; then
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label legacy-hooks)" \
    "${LEGACY_HOOK_COUNT} in settings.json → $(bionic_check_hint legacy-hooks)"
fi
# Hook scripts the retired installer copied into the claude-home.
if [ "$HOOK_FILES_FIRES" = "yes" ]; then
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label legacy-hook-files)" \
    "${HOOK_FILES_COUNT} in $(_doctor_tilde "$HOOK_FILES_PATH")" " → $(bionic_check_hint legacy-hook-files)"
elif [ "$HOOK_FILES_COUNT" = "unknown" ]; then
  _doctor_env_row "$DOCTOR_NIL" "$(bionic_check_label legacy-hook-files)" "unknown — ${HOOK_FILES_CAUSE}"
fi
# Installed role files that differ from the payload's: a session reads them instead.
if [ "$AGENT_COPIES_FIRES" = "yes" ]; then
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label legacy-agent-copies)" \
    "${INST_AGENT_DRIFT}/${INST_AGENT_TOTAL} differ (${INST_AGENT_NAMES//,/, })" " → $(bionic_check_hint legacy-agent-copies)"
elif [ "$INST_AGENT_STATE" = "unknown" ]; then
  _doctor_env_row "$DOCTOR_NIL" "$(bionic_check_label legacy-agent-copies)" \
    "unknown — ${INST_AGENT_CAUSE}"
fi
[ "$SKILL_COPY_FIRES" = "yes" ] && \
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label legacy-skill-copy)" \
    "$(_doctor_tilde "$SKILL_COPY_PATH")" " → $(bionic_check_hint legacy-skill-copy)"
# A statusline still recorded as `npx ccstatusline@latest`.
[ "$STATUSLINE_NPX_STATE" = "yes" ] && \
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label statusline-npx)" \
    "still uses npx — blocks on a network lookup every render" " → $(bionic_check_hint statusline-npx)"
[ "$PERM_BLOCK_STATE" = "yes" ] && \
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label legacy-permission-block)" \
    "present in $(_doctor_tilde "$(_dep_settings_file)")" " → $(bionic_check_hint legacy-permission-block)"
[ "$PERM_MODE_STATE" = "yes" ] && \
  _doctor_env_row "$DOCTOR_BAD" "$(bionic_check_label permission-mode)" \
    "not ${BIONIC_DEFAULT_PERMISSION_MODE}" " → $(bionic_check_hint permission-mode)"


# == RESOURCES: the machine probed now, then each session's budget, quoted from its attestation.
echo ""
echo "RESOURCES"
printf '%s' "$RESOURCES_ROWS"

fi  # the whole-page gate opened above, at "The machine, and the budget"

if _doctor_filtering && _doctor_want FIXES; then
  _doctor_print_other_fixes
fi

# == The Patrol stays the last section: callers read it from its header to the end.
if _doctor_want PATROL; then
echo ""
echo "PATROL"
if [ -n "$PATROL_ROWS" ]; then
  printf '%s' "$PATROL_ROWS"
else
  _doctor_item "$DOCTOR_NIL" "none running" ""
fi
# Plugin-root drift: the registry's root and this script's own hold different session-poker.sh bytes. Identical
# copies, no registry entry, or no poker there (cmp exits 2) print nothing.
_drift_reg="$(detect_plugin_root 2>/dev/null)" || _drift_reg=""
_drift_run="$(cd "${DOCTOR_LIB}/../.." && pwd -P)"
if [ -n "$_drift_reg" ]; then
  _drift_reg="$(cd "$_drift_reg" 2>/dev/null && pwd -P)" || _drift_reg=""
fi
if [ -n "$_drift_reg" ] && [ "$_drift_reg" != "$_drift_run" ]; then
  cmp -s "${_drift_reg}/hooks/session-poker.sh" "${_drift_run}/hooks/session-poker.sh" 2>/dev/null
  if [ "$?" -eq 1 ]; then
    echo "  plugin-root drift: registry=${_drift_reg} running=${_drift_run} — the session's hooks run a poker the registry does not hold"
  fi
fi
fi
# PROJECT is headed after the Patrol's rows, so the Patrol block keeps every row it holds.
if _doctor_want PROJECT; then
echo ""
echo "PROJECT"
printf '%s' "$RUN_ROWS"
fi

# The version the sweep probed, for a manager that does not say what is installed.
_doctor_row_version() {  # <name>
  local want="${1:-}" n v
  while IFS="$(printf '\t')" read -r n v; do
    [ "$n" = "$want" ] || continue
    printf '%s' "${v:-unknown}"
    return 0
  done <<< "$DEP_VERSIONS"
  printf '%s' "unknown"
}

# Bionic reports only on the rows it manages.
_doctor_updates_brew() {
  local out rc name target line cur latest
  if ! command -v brew >/dev/null 2>&1; then
    printf '  %-22s %s\n' "not checked" "— Homebrew is not on this machine"
    return 0
  fi
  # HOMEBREW_NO_AUTO_UPDATE: else `brew outdated` first updates Homebrew, a slow write.
  out="$(detect_bounded "$(detect_probe_seconds)" env HOMEBREW_NO_AUTO_UPDATE=1 brew outdated --verbose 2>/dev/null)"
  rc=$?
  if [ "$rc" = "124" ] || { [ "$rc" -ne 0 ] && [ -z "$out" ]; }; then
    printf '  %-22s %s\n' "not checked" "— Homebrew offline or timed out"
    return 0
  fi
  [ -n "$out" ] || return 0
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    target="$(_dep_locator_target "$(dep_field "$name" mechanism)")"
    line="$(printf '%s\n' "$out" | awk -v t="$target" '$1 == t { print; exit }')"
    [ -n "$line" ] || continue
    # The verbose shape; a bare name still gets a row.
    case "$line" in
      *" < "*)
        cur="${line%% <*}"; cur="${cur#* (}"; cur="${cur%)*}"
        latest="${line##*< }" ;;
      *)
        cur="$(_doctor_row_version "$name")"; latest="a newer version" ;;
    esac
    printf '  %-22s %-11s → %-13s %s\n' "$name" "$cur" "$latest" "brew upgrade ${target}"
  done < <(dep_names_kind brew-dep)
  return 0
}

_doctor_updates_npm() {
  local out rc parsed name target line cur latest
  if ! command -v npm >/dev/null 2>&1; then
    printf '  %-22s %s\n' "not checked" "— npm is not on this machine"
    return 0
  fi
  out="$(detect_bounded "$(detect_probe_seconds)" npm outdated -g --json 2>/dev/null)"
  rc=$?
  # npm exits 1 when it finds something outdated.
  if [ "$rc" = "124" ] || { [ "$rc" -ne 0 ] && [ -z "$out" ]; }; then
    printf '  %-22s %s\n' "not checked" "— npm offline or timed out"
    return 0
  fi
  [ -n "$out" ] || return 0
  if [ "$HAVE_JQ" = "no" ]; then
    printf '  %-22s %s\n' "not checked" "— npm answers in JSON and jq is not on PATH"
    return 0
  fi
  parsed="$(printf '%s' "$out" | jq -r 'to_entries[] | [.key, (.value.current // "unknown"), (.value.latest // "unknown")] | @tsv' 2>/dev/null)"
  if [ -z "$parsed" ]; then
    printf '  %-22s %s\n' "not checked" "— npm's report could not be read"
    return 0
  fi
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    target="$(_dep_locator_target "$(dep_field "$name" mechanism)")"
    line="$(printf '%s\n' "$parsed" | awk -F'\t' -v t="$target" '$1 == t { print; exit }')"
    [ -n "$line" ] || continue
    cur="$(printf '%s' "$line" | awk -F'\t' '{print $2}')"
    latest="$(printf '%s' "$line" | awk -F'\t' '{print $3}')"
    [ "$cur" != "unknown" ] || cur="$(_doctor_row_version "$name")"
    printf '  %-22s %-11s → %-13s %s\n' "$name" "$cur" "$latest" "npm install -g ${target}@latest"
  done < <(dep_names_kind npm-global)
  return 0
}

_doctor_render_updates() {
  local UPDATES_BREW UPDATES_NPM
  UPDATES_BREW="$(_doctor_updates_brew)"
  UPDATES_NPM="$(_doctor_updates_npm)"
  echo "=== UPDATES ==="
  echo "  Nothing is installed or upgraded here — each row is the command to run."
  echo ""
  if [ -z "$UPDATES_BREW" ] && [ -z "$UPDATES_NPM" ]; then
    echo "  Every managed tool is at its latest version."
  else
    # Command substitution ate the trailing newline.
    [ -n "$UPDATES_BREW" ] && printf '%s\n' "$UPDATES_BREW"
    [ -n "$UPDATES_NPM" ] && printf '%s\n' "$UPDATES_NPM"
  fi
  return 0
}

# `--updates` opts in to the Homebrew and npm check; it prints each upgrade command and runs none.
if [ "$DOCTOR_WANT_UPDATES" = "yes" ]; then
  echo ""
  _doctor_render_updates
fi

exit 0
