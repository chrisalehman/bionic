#!/bin/bash
# payload/scripts/lib/prose.sh — the one answer to "is this path prose"; its callers keep no list.
#   prose_list <tree>         the built-in paths, the docs homes as `dir/`, then config `prose:` entries
#   prose_path <path> <list>  0 when <path>, from the root, is prose by <list>, 1 otherwise; forks nothing
# [WALL: tests/bash-walls-egd.test.sh]
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac

prose_list() {
  local tree="${1:-.}" raw e top h p
  printf '%s\n' CHANGELOG.md README.md CLAUDE.md '.bionic/*' '.claude/rules/*' tests/timing.tsv
  bionic_need roots.sh config_value
  top="$(git -C "$tree" rev-parse --show-toplevel 2>/dev/null)" || top="$tree"
  if declare -F docs_root >/dev/null 2>&1; then
    h="$(docs_root "$tree" 2>/dev/null)"
    _prose_home "$h" "$top" "$tree"
  fi
  if declare -F docs_tracked >/dev/null 2>&1; then
    h="$(docs_tracked "$top" 2>/dev/null)"
    _prose_home "$h" "$top" "$tree"
  else
    printf 'docs/\n'
  fi
  declare -F config_value >/dev/null 2>&1 || return 0
  raw="$(config_value "$tree" prose "")"
  while [ -n "$raw" ]; do
    e="${raw%%,*}"
    if [ "$e" = "$raw" ]; then raw=""; else raw="${raw#*,}"; fi
    e="${e#"${e%%[![:space:]]*}"}"; e="${e%"${e##*[![:space:]]}"}"
    [ -z "$e" ] || printf '%s\n' "$e"
  done
}

# _prose_home <home> <top> <tree> -> <home> as a `dir/` entry relative to the top or the tree, or nothing
_prose_home() {
  local h="$1" p
  for p in "$2" "$3"; do
    case "$h" in "$p"/?*) h="${h#"$p"/}"; printf '%s/\n' "${h%/}"; return 0 ;; esac
  done
}

# An entry ending in `/` is a prefix; any other is an exact path, and one holding a glob character also a pattern.
prose_path() {
  local p="$1" rest="${2:-}" e
  [ -n "$p" ] || return 1
  while [ -n "$rest" ]; do
    e="${rest%%$'\n'*}"
    if [ "$e" = "$rest" ]; then rest=""; else rest="${rest#*$'\n'}"; fi
    case "$e" in
      '') ;;
      */) [ "${p#"$e"}" = "$p" ] || return 0 ;;
      *)
        [ "$p" != "$e" ] || return 0
        case "$e" in
          *[*?[]*)
            # shellcheck disable=SC2254
            case "$p" in $e) return 0 ;; esac ;;
        esac ;;
    esac
  done
  return 1
}
