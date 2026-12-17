#!/bin/bash
# payload/scripts/lib/loader.sh — the one loader: how a hook finds the bionic library.
#
# Every hook carries the stub `bionic_loader_pin` prints, under its BIONIC_LIB_WANT line, and calls
# `loader_fail_closed` or `loader_fail_open` when nothing was found. Sourcing this file defines functions
# and notes its own folder, nothing more, so doctor and the check table source it and drive the stub
# against a hook's own path instead of re-deriving where a hook looks.
#
# THE CANDIDATES, each tried only when the earlier ones fail, so a healthy hook pays for no jq:
#  (1) beside the hook: ../scripts/lib (an install) or ../payload/scripts/lib (the repository, where
#      payload/hooks links to hooks/ and "$0" is textual);
#  (2) the marketplace source tree: installed_plugins.json names the marketplace (a fork installs under
#      its own name) and known_marketplaces.json gives its source.path; jq runs with stderr closed;
#  (3) the newest version in that marketplace's cache, by a three-integer compare (1.10.0 beats 1.3.2).
# BIONIC_PLUGINS_DIR (default "$HOME/.claude/plugins") is the only door to the registry and the cache.
#
# THE CONTRACT. BIONIC_LIB_WANT names the basenames wanted. Afterwards exactly one is non-empty:
# BIONIC_LIB, a directory holding every wanted name, or BIONIC_LIB_MISSING, the first wanted name.
# BIONIC_LIB_CANDS lists every location tried, in order.
#
# THE TWO POLICIES. A wall over an action that cannot be taken back calls `loader_fail_closed` and
# refuses; every other hook calls `loader_fail_open`, prints one line and steps aside. The refusal is
# spelled by hand and the name bounded to 25 columns in pure bash, since refuse.sh is in the library
# this refusal reports missing.

# --- bionic-loader/v2 BEGIN
_bl_try() {
  [ -n "${1:-}" ] || return 1
  if [ -z "$BIONIC_LIB_CANDS" ]; then BIONIC_LIB_CANDS="$1"; else BIONIC_LIB_CANDS="$BIONIC_LIB_CANDS, $1"; fi
  [ -d "$1" ] || return 1
  for _bl_f in $_bl_want; do [ -r "$1/$_bl_f" ] || return 1; done
  BIONIC_LIB="$1"
}
bionic_load() {
  BIONIC_LIB=""; BIONIC_LIB_MISSING=""; BIONIC_LIB_CANDS=""
  _bl_dir="${_bl_dir:-$(dirname "$0")}"; _bl_want="${BIONIC_LIB_WANT:-}"
  if ! _bl_try "$_bl_dir/../scripts/lib" && ! _bl_try "$_bl_dir/../payload/scripts/lib"; then
    _bl_pd="${BIONIC_PLUGINS_DIR:-${HOME:-/nonexistent}/.claude/plugins}"; _bl_mk=""
    if [ -r "$_bl_pd/installed_plugins.json" ]; then
      _bl_keys="$(jq -r '(.plugins // {}) | keys[] | select(startswith("bionic@"))' "$_bl_pd/installed_plugins.json" 2>/dev/null)"
      _bl_mk="${_bl_keys%%
*}"
      _bl_mk="${_bl_mk#bionic@}"
    fi
    if [ -n "$_bl_mk" ]; then
      _bl_src=""
      if [ -r "$_bl_pd/known_marketplaces.json" ]; then
        _bl_src="$(jq -r --arg mk "$_bl_mk" '.[$mk].source.path // empty' "$_bl_pd/known_marketplaces.json" 2>/dev/null)"
      fi
      if [ -n "$_bl_src" ]; then _bl_try "$_bl_src/payload/scripts/lib" || :; fi
      if [ -z "$BIONIC_LIB" ]; then
        _bl_best=""; _bl_bestk=""
        for _bl_v in "$_bl_pd/cache/$_bl_mk/bionic"/*; do
          [ -d "$_bl_v" ] || continue
          _bl_n="${_bl_v##*/}"
          case "$_bl_n" in ''|*[!0-9.]*) continue ;; esac
          _bl_x1=""; _bl_x2=""; _bl_x3=""
          IFS=. read -r _bl_x1 _bl_x2 _bl_x3 _bl_rest <<BIONIC_LOADER_VER
$_bl_n
BIONIC_LOADER_VER
          _bl_k="$(printf '%05d%05d%05d' "$((10#${_bl_x1:-0}))" "$((10#${_bl_x2:-0}))" "$((10#${_bl_x3:-0}))" 2>/dev/null)" || continue
          if [ -z "$_bl_bestk" ] || [ "$_bl_k" \> "$_bl_bestk" ]; then _bl_bestk="$_bl_k"; _bl_best="$_bl_n"; fi
        done
        if [ -n "$_bl_best" ]; then _bl_try "$_bl_pd/cache/$_bl_mk/bionic/$_bl_best/scripts/lib" || :; fi
      fi
    fi
  fi
  if [ -z "$BIONIC_LIB" ]; then
    BIONIC_LIB_MISSING="${_bl_want%% *}"
    [ -n "$BIONIC_LIB_MISSING" ] || BIONIC_LIB_MISSING="scripts/lib"
  fi
  return 0
}
loader_fail_open() {
  echo "$1: library ${BIONIC_LIB_MISSING:-the bionic library} not found at ${BIONIC_LIB_CANDS:-(no candidate)} — hook stepping aside; run /bionic:doctor" >&2
  exit 0
}
loader_fail_closed() {
  _bl_root="$(cd "$(dirname "$0")/.." 2>/dev/null && pwd -P)" || _bl_root=""
  [ -n "$_bl_root" ] || _bl_root="$(dirname "$0")/.."
  _bl_who="${1:-a bionic hook}"
  if [ "${#_bl_who}" -gt 25 ]; then _bl_who="${_bl_who:0:24}…"; fi
  printf 'bionic: load refused — %s cannot load the bionic library (run /bionic:doctor)\n' "$_bl_who" >&2
  if [ "${BIONIC_WALL_VERBOSE:-}" = "1" ]; then
    cat >&2 <<BIONIC_LOADER_REFUSE
A wall that cannot read a command refuses it rather than waving it through.

Wanted: ${BIONIC_LIB_MISSING:-the bionic library}
Looked in: ${BIONIC_LIB_CANDS:-(no candidate)}

Until the plugin is whole again this wall permits exactly four commands, each matched
as a whole string:

    claude plugin update bionic@bionic
    claude plugin install bionic@bionic
    bash $_bl_root/scripts/doctor.sh
    bash $_bl_root/scripts/setup.sh

Anything else is refused, including one of those four with another command chained
after it. Run one of them, or act from your own terminal.
BIONIC_LOADER_REFUSE
  fi
  exit 2
}
# --- bionic-loader/v2 END

# This file's own folder, absolute, noted on every source with builtins only (a caller's PATH may lack
# dirname) and never inherited, since another copy's value names another copy. Empty when it cannot be entered.
case "${BASH_SOURCE[0]:-}" in
  ('') _bionic_loader_dir="" ;;
  (*/*) _bionic_loader_dir="$(CDPATH='' cd -P -- "${BASH_SOURCE[0]%/*}/" >/dev/null 2>&1 && pwd -P)" || _bionic_loader_dir="" ;;
  (*) _bionic_loader_dir="$(pwd -P)" || _bionic_loader_dir="" ;;
esac

# bionic_need <lib> <marker> -> 0 once the function <marker> is defined, sourcing <lib> if it is not, from
# BIONIC_LIB first and this file's own folder second. Prints nothing; each caller keeps its own way of failing.
bionic_need() {
  local _bn_d
  declare -F "$2" >/dev/null 2>&1 && return 0
  for _bn_d in "${BIONIC_LIB:-}" "${_bionic_loader_dir:-}"; do
    [ -n "$_bn_d" ] && [ -f "$_bn_d/$1" ] || continue
    # shellcheck source=/dev/null
    . "$_bn_d/$1" >/dev/null 2>&1
    declare -F "$2" >/dev/null 2>&1 && return 0
  done
  return 1
}

# A failed read, a failed write and a library that did not load read the same in every script and the poker: each
# names what failed, and the caller says, in its own form, what follows from it.
bionic_unread() { printf '%s could not be read' "$1"; }  # <what>
bionic_unwritten() { printf '%s could not be written' "$1"; }  # <what>
bionic_unloaded() {  # <the library or libraries>
  printf '%s could not be loaded from %s; reinstall the plugin (claude plugin install bionic@bionic)' "$1" "${BIONIC_LIB:-${_bionic_loader_dir:-the plugin lib/}}"
}

# The stub, printed for a hook to carry and for a probe to run with "$0" set to a hook's path. Without
# this file beside the hook it defines the two calls in the loader's own words.
bionic_loader_pin() {
  cat <<'BIONIC_LOADER_PIN_EOF'
# Find the library through lib/loader.sh beside this hook; payload/scripts/lib/loader.sh says how.
_bl_dir="$(dirname "$0")"; _bl_l="$_bl_dir/../scripts/lib/loader.sh"; [ -r "$_bl_l" ] || _bl_l="$_bl_dir/../payload/scripts/lib/loader.sh"
# shellcheck source=/dev/null
if [ -r "$_bl_l" ]; then . "$_bl_l"; bionic_load; else
  BIONIC_LIB=""; BIONIC_LIB_MISSING="${BIONIC_LIB_WANT%% *}"; BIONIC_LIB_CANDS="$_bl_dir/../scripts/lib, $_bl_dir/../payload/scripts/lib"
  loader_fail_open() { echo "$1: library $BIONIC_LIB_MISSING not found at $BIONIC_LIB_CANDS — hook stepping aside; run /bionic:doctor" >&2; exit 0; }
  loader_fail_closed() { set -- "$1"; [ "${#1}" -le 25 ] || set -- "${1:0:24}…"; echo "bionic: load refused — $1 cannot load the bionic library (run /bionic:doctor)" >&2; exit 2; }
fi
BIONIC_LOADER_PIN_EOF
}
