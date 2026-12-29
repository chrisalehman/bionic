#!/bin/bash
# The tool's home, `<common git dir>/bionic-seal/`, outside every tree: run log copies, session bindings and the person's
# yes to a screen that is off. Bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need root.sh git_common_dir

SEAL_HOME_NAME=bionic-seal

_seal_canon() {  # <path> -> absolute, its directory symlink-resolved if it exists
  local p="$1" d
  case "$p" in /*) ;; *) p="$PWD/$p" ;; esac
  d="${p%/*}"
  if [ -n "$d" ] && [ -d "$d" ] && ! _bionic_root_phys "$d"; then
    d="$(cd "$d" 2>/dev/null && pwd -P)" || d="${p%/*}"
  fi
  printf '%s/%s' "${d%/}" "${p##*/}"
}

_seal_place() {  # <plan> -> _SEAL_PLAN, _SEAL_HOME, _SEAL_FILE; rc 1 when the plan has no home
  local c sum
  _SEAL_PLAN="$(_seal_canon "$1")"
  c="$(git_common_dir "${_SEAL_PLAN%/*}")" || return 1
  _SEAL_HOME="$c/$SEAL_HOME_NAME"
  sum="$(printf '%s' "$_SEAL_PLAN" | cksum)"
  _SEAL_FILE="$_SEAL_HOME/${_SEAL_PLAN##*/}.${sum// /-}.seal"
}

_seal_put() {  # <file> <line>... -> 0 written whole, by a rename; 1 not
  mkdir -p "${1%/*}" 2>/dev/null && bionic_need root.sh bionic_new && bionic_new "${1%/*}/.new" || return 1
  ! printf '%s\n' "${@:2}" 2>/dev/null >| "$BIONIC_NEW" || ! mv -f "$BIONIC_NEW" "$1" 2>/dev/null || return 0
  rm -f "$BIONIC_NEW" 2>/dev/null; return 1
}

# `<home>/<sid>.<cksum of the state folder>.binding`, written whole by `bind_plan` alone: `binding/v1`, `session=`,
# `state=` (.bionic resolved), `plan=`. `session_plan` believes it over the engaged file any tool can rewrite; out of
# shape, or another session's or folder's, it is no record.

seal_binding_warm() {  # <root> -> 0 when it has a home; _SB_* cache it in the caller's shell, as git forks
  local root="${1:-}" c s sum=""
  [ -n "$root" ] || return 1
  [ "${_SB_ROOT:-}" = "$root" ] && [ -n "${_SB_COMMON:-}" ] && [ -d "$_SB_COMMON" ] && return 0
  # root.sh may have asked git already.
  case "${_BIONIC_ROOT_GIT:-}" in "$root"$'\035'?*) c="${_BIONIC_ROOT_GIT#*$'\035'}"; [ -d "$c" ] || c="" ;; *) c="" ;; esac
  [ -n "$c" ] || c="$(git_common_dir "$root")" || c=""
  s="$(cd "$root/.bionic" 2>/dev/null && pwd -P)" \
    || s="$(cd "$root" 2>/dev/null && pwd -P)/.bionic" || s="$root/.bionic"
  [ -z "$c" ] || sum="$(printf '%s' "$s" | cksum)"
  _SB_ROOT="$root" _SB_COMMON="$c" _SB_STATE="$s" _SB_SUM="${sum// /-}"
  [ -n "$c" ]
}

_seal_binding_place() {  # <root> <sid> -> _SB_FILE and the warm cache; 1 no home, 64 a sid out of shape
  case "${2:-}" in ''|unknown|*[!A-Za-z0-9_-]*) return 64 ;; esac
  seal_binding_warm "$1" || return 1
  _SB_FILE="$_SB_COMMON/$SEAL_HOME_NAME/$2.$_SB_SUM.binding"
}

seal_binding_put() {  # <root> <sid> <plan|none> -> 0 written, 1 not, 2 no home, 64 out of shape
  local value="${3:-}" rc=0
  case "$value" in ''|*$'\n'*|*$'\r'*) return 64 ;; none|/*) ;; *) return 64 ;; esac
  _seal_binding_place "$1" "${2:-}" || { rc=$?; [ "$rc" -eq 64 ] && return 64; return 2; }
  _seal_put "$_SB_FILE" binding/v1 "session=$2" "state=$_SB_STATE" "plan=$value"
}

seal_binding_get() {  # <root> <sid> -> the plan or `none`, 0; 1 when no record stands
  local l head="" ses="" st="" plan="" have=""
  _seal_binding_place "${1:-}" "${2:-}" || return 1
  [ -f "$_SB_FILE" ] && [ ! -L "$_SB_FILE" ] || return 1
  while IFS= read -r l || [ -n "$l" ]; do
    case "$l" in
      binding/v1) head=1 ;;
      session=*)  ses="${l#session=}" ;;
      state=*)    st="${l#state=}" ;;
      plan=*)     plan="${l#plan=}"; have=1 ;;
    esac
  done < "$_SB_FILE"
  [ -n "$head" ] && [ -n "$have" ] && [ "$ses" = "$2" ] && [ "$st" = "$_SB_STATE" ] || return 1
  case "$plan" in none|/*) ;; *) return 1 ;; esac
  case "$plan" in *$'\r'*) return 1 ;; esac
  printf '%s\n' "$plan"
}

seal_binding_drop() {  # <root> <sid> -> 0 removed or none stood, 1 not, 2 no home
  _seal_binding_place "${1:-}" "${2:-}" || return 2
  [ -e "$_SB_FILE" ] || [ -L "$_SB_FILE" ] || return 0
  rm -f "$_SB_FILE" 2>/dev/null
}

# `<home>/<cksum of the state folder>.screen`: the person's yes to `permission-screen: off`, for this folder in every
# session, so a copy of the project brings none. lib/acts.sh acts_screen_ran writes it once the change they approved ran;
# it goes when the screen is on again, or it would confirm a later off nobody approved.
_seal_screen_place() {  # <root> -> _SB_SCREEN and _SB_YES, what it holds; 1 no home
  seal_binding_warm "$1" || return 1
  _SB_SCREEN="$_SB_COMMON/$SEAL_HOME_NAME/$_SB_SUM.screen" _SB_YES="screen/v1"$'\n'"state=$_SB_STATE"
}
seal_screen_put() { _seal_screen_place "$1" && _seal_put "$_SB_SCREEN" "$_SB_YES"; }
seal_screen_drop() {
  ! _seal_screen_place "$1" || { [ ! -e "$_SB_SCREEN" ] && [ ! -L "$_SB_SCREEN" ]; } || rm -f "$_SB_SCREEN" 2>/dev/null
}

# screen_state <root> -> SCREEN_STATE, the one reading of the switch: `off` by the settings' word and the person's yes,
# `unconfirmed` by the word alone, else `on`. 0 for off alone, so a caller that cannot load it has the screen on.
screen_state() {
  local CONFIG_VALUE=""
  SCREEN_STATE=on
  bionic_need roots.sh config_read && config_read permission-screen "$1/.bionic/config.yaml" && [ "$CONFIG_VALUE" = off ] || return 1
  SCREEN_STATE=unconfirmed
  _seal_screen_place "$1" && [ -f "$_SB_SCREEN" ] && [ ! -L "$_SB_SCREEN" ] && [ "$(cat "$_SB_SCREEN" 2>/dev/null)" = "$_SB_YES" ] || return 1
  SCREEN_STATE=off
}
