#!/bin/bash
# payload/scripts/lib/seal.sh — the tool's home, `<common git dir>/bionic-seal/`, the same from every worktree and
# outside every tree: it holds each run's copy of its log (lib/log.sh) and each session's binding. Bash 3.2.

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need root.sh git_common_dir

SEAL_HOME_NAME=bionic-seal

_seal_canon() {  # <path> -> absolute, its directory symlink-resolved when that directory exists
  local p="$1" d
  case "$p" in /*) ;; *) p="$PWD/$p" ;; esac
  d="${p%/*}"
  if [ -n "$d" ] && [ -d "$d" ] && ! _bionic_root_phys "$d"; then
    d="$(cd "$d" 2>/dev/null && pwd -P)" || d="${p%/*}"
  fi
  printf '%s/%s' "${d%/}" "${p##*/}"
}

# A plan's name in the home is `<plan name>.<cksum of its path>`, taken whole as _SEAL_FILE with `.seal` after it.
_seal_place() {  # <plan> -> _SEAL_PLAN, _SEAL_HOME, _SEAL_FILE; rc 1 when the plan has no home
  local c sum
  _SEAL_PLAN="$(_seal_canon "$1")"
  c="$(git_common_dir "${_SEAL_PLAN%/*}")" || return 1
  _SEAL_HOME="$c/$SEAL_HOME_NAME"
  sum="$(printf '%s' "$_SEAL_PLAN" | cksum)"
  _SEAL_FILE="$_SEAL_HOME/${_SEAL_PLAN##*/}.${sum// /-}.seal"
}

# ─── The binding: a session's plan, kept in the seal's home ───
#
# Any tool can rewrite the engaged file, so lib/run.sh `session_plan` believes this record over it; lib/binding.sh
# `bind_plan` is its one writer. One file a session and state folder, `<home>/<sid>.<cksum of the folder>.binding`:
#
#   binding/v1
#   session=<sid>
#   state=<the root's .bionic, symlinks resolved>
#   plan=<canonical plan path | none>
#
# Keyed by the resolved state folder, so every linked tree, and an agent carrying its parent's session id, reads one
# record. Out of shape, or another session's or folder's, it is no record. No lock: one writer, moved in whole.

seal_binding_warm() {  # <root> -> 0 when it has a home; _SB_* keep the answer in the caller's shell, as git forks
  local root="${1:-}" c s sum=""
  [ -n "$root" ] || return 1
  # Only a home that still stands is kept.
  [ "${_SB_ROOT:-}" = "$root" ] && [ -n "${_SB_COMMON:-}" ] && [ -d "$_SB_COMMON" ] && return 0
  # lib/root.sh `_bionic_root_start` may have asked git already.
  case "${_BIONIC_ROOT_GIT:-}" in "$root"$'\035'?*) c="${_BIONIC_ROOT_GIT#*$'\035'}"; [ -d "$c" ] || c="" ;; *) c="" ;; esac
  [ -n "$c" ] || c="$(git_common_dir "$root")" || c=""
  s="$(cd "$root/.bionic" 2>/dev/null && pwd -P)" \
    || s="$(cd "$root" 2>/dev/null && pwd -P)/.bionic" || s="$root/.bionic"
  [ -z "$c" ] || sum="$(printf '%s' "$s" | cksum)"
  _SB_ROOT="$root" _SB_COMMON="$c" _SB_STATE="$s" _SB_SUM="${sum// /-}"
  [ -n "$c" ]
}

_seal_binding_place() {  # <root> <sid> -> _SB_FILE (and the warm cache); 1 no home, 64 a sid out of shape
  case "${2:-}" in ''|unknown|*[!A-Za-z0-9_-]*) return 64 ;; esac
  seal_binding_warm "$1" || return 1
  _SB_FILE="$_SB_COMMON/$SEAL_HOME_NAME/$2.$_SB_SUM.binding"
}

seal_binding_put() {  # <root> <sid> <plan|none> -> 0 written, 1 not, 2 no home, 64 out of shape
  local value="${3:-}" tmp rc=0
  case "$value" in ''|*$'\n'*|*$'\r'*) return 64 ;; none|/*) ;; *) return 64 ;; esac
  _seal_binding_place "$1" "${2:-}" || { rc=$?; [ "$rc" -eq 64 ] && return 64; return 2; }
  mkdir -p "${_SB_FILE%/*}" 2>/dev/null || return 1
  bionic_need root.sh bionic_new && bionic_new "${_SB_FILE%/*}/.new" || return 1
  tmp="$BIONIC_NEW"
  if ! printf 'binding/v1\nsession=%s\nstate=%s\nplan=%s\n' "$2" "$_SB_STATE" "$value" >| "$tmp" 2>/dev/null \
     || ! mv -f "$tmp" "$_SB_FILE" 2>/dev/null; then
    rm -f "$tmp" 2>/dev/null; return 1
  fi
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

seal_binding_drop() {  # <root> <sid> -> 0 removed or none stood, 1 not removed, 2 no home
  _seal_binding_place "${1:-}" "${2:-}" || return 2
  [ -e "$_SB_FILE" ] || [ -L "$_SB_FILE" ] || return 0
  rm -f "$_SB_FILE" 2>/dev/null
}
