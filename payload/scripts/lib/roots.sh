#!/bin/bash
# payload/scripts/lib/roots.sh — one resolver per root, each defined once: the state, docs, tmp, archive and tracked
# homes, the plugin root, the CLI's home and transcripts, the main checkout, and the config reader. project_root is
# lib/root.sh's, sourced softly. Sourced, never executed; bash 3.2, and no `dirname` or
# `basename` in the self-locator, so it loads without coreutils.

_roots_self_dir() {
  local self="${BASH_SOURCE[0]}"
  case "$self" in */*) echo "${self%/*}" ;; *) echo "." ;; esac
}

# Resolved at source time, since a relative `${BASH_SOURCE[0]}` would answer against a later `cd`.
_ROOTS_LIB_DIR="$(cd "$(_roots_self_dir)" && pwd -P)"
_ROOTS_PAYLOAD_DIR="$(cd "$_ROOTS_LIB_DIR/../.." && pwd -P)"

# root.sh, soft: guarded on the function, so a caller that already sourced it pays nothing.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need root.sh project_root

# config_value <root> <key> <default> -> the first `<key>:` value in <root>/.bionic/config.yaml, else
# <default>, as for an empty one. config_read <key> <file> -> CONFIG_VALUE; 1: no key. A quote at each end goes, but
# `"v" ` keeps its last.
config_value() {
  local CONFIG_VALUE
  config_read "$2" "$1/.bionic/config.yaml"
  printf '%s\n' "${CONFIG_VALUE:-$3}"
}
config_read() {
  local l
  CONFIG_VALUE=""
  [ -r "$2" ] || return 1
  while IFS= read -r l || [ -n "$l" ]; do
    l="${l#"${l%%[![:space:]]*}"}"
    case "$l" in "$1"*) l="${l#"$1"}" ;; *) continue ;; esac
    l="${l#"${l%%[![:space:]]*}"}"
    case "$l" in :*) l="${l#:}" ;; *) continue ;; esac
    l="${l#"${l%%[![:space:]]*}"}"
    case "$l" in [\'\"]*) l="${l#?}" ;; esac
    case "$l" in *[\'\"]) l="${l%?}" ;; esac
    CONFIG_VALUE="${l%"${l##*[![:space:]]}"}"
    return 0
  done 2>/dev/null < "$2"
  return 1
}

landing_command() { config_value "$1" landing-command ""; }   # <root> -> what a landing runs, or empty
landing_fail() { config_value "$1" landing-fail ""; }
landing_generated() { config_value "$1" "generated $2" ""; }
test_command() { config_value "$1" test-command ""; }   # <root> -> words running one file, named last
heavy_commands() { config_value "$1" heavy-commands ""; }
decision_line() {
  local v; v="$(config_value "$1" decision-line 160)"
  case "$v" in ''|0*|*[!0-9]*) v=160 ;; esac
  printf '%s\n' "$v"
}
test_files() { config_value "$1" test-files ""; }
size_files() { config_value "$1" size-files ""; }   # <root> -> the patterns of the files a landing counts, or empty

# pr_template <root> -> the pr-template: file, ~/ read from home; empty if unnamed
pr_template() {
  local v
  v="$(config_value "$1" pr-template "")"
  case "$v" in
    "") return 0 ;;
    "~") v="$HOME" ;;
    "~/"*) v="$HOME/${v#"~/"}" ;;
  esac
  _roots_join "$1" "$v"
}

pr_draft() {  # <root> -> 0 true, 1 false or unset, 2 any other, printed: a typo is not off
  local v
  v="$(config_value "$1" pr-draft "")"
  case "$v" in true) return 0 ;; ""|false) return 1 ;; esac
  printf '%s' "$v"; return 2
}

# _roots_join <root> <value> -> <value> if absolute, else <root>/<value>: the rule every configurable root shares.
_roots_join() {
  case "${2:-}" in
    /*) printf '%s\n' "$2" ;;
    *)  printf '%s\n' "$1/$2" ;;
  esac
}

bionic_root() {
  printf '%s\n' "$1/.bionic"
}

# docs_root <root> -> <root>/.bionic/docs, whatever config.yaml says.
docs_root() {
  printf '%s/.bionic/docs\n' "$1"
}

# docs_root_retired <root> -> the other folder an old `docs-root:` line names, so engage can say where; rc 1 if none.
docs_root_retired() {
  local v d
  v="$(config_value "$1" docs-root "")"
  [ -n "$v" ] || return 1
  path_normal "$(_roots_join "$1" "$v")"; v="$PATH_NORMAL"
  path_normal "$(docs_root "$1")"; d="$PATH_NORMAL"
  [ "$v" != "$d" ] || return 1
  printf '%s\n' "$v"
}

tmp_root() {
  printf '%s\n' "$(bionic_root "$1")/tmp"
}

# scratch_home [<session>] -> SCRATCH_HOME and its SCRATCH_SESSION folder; no subshell.
SCRATCH_HOME=""
SCRATCH_SESSION=""
scratch_home() {
  SCRATCH_HOME="${TMPDIR:-/tmp}"
  SCRATCH_HOME="${SCRATCH_HOME%/}/bionic-scratch-$UID"
  SCRATCH_SESSION="${1:+$SCRATCH_HOME/$1}"
}

# scratch_home_ours -> rc 0 for the user's own home, with no link.
scratch_home_ours() {
  [ ! -L "$SCRATCH_HOME" ] && [ ! -L "$SCRATCH_SESSION" ] && [ -O "$SCRATCH_HOME" ]
}

# archive_root <root> -> where a closed run is moved: `archive-root:`, else $HOME/bionic-archive.
archive_root() {
  local root="$1" override
  override="$(config_value "$root" "archive-root" "")"
  if [ -n "$override" ]; then
    _roots_join "$root" "$override"
    return 0
  fi
  printf '%s\n' "${HOME:-/nonexistent}/bionic-archive"
}

# docs_tracked <root> -> the tracked home for durable records: `docs-tracked:`, else <root>/docs.
docs_tracked() {
  local root="$1" override
  override="$(config_value "$root" "docs-tracked" "")"
  if [ -n "$override" ]; then
    _roots_join "$root" "$override"
    return 0
  fi
  printf '%s\n' "$1/docs"
}

# promote_target <root> <kind> <source> -> where a durable record of <kind> (adr, design or requirement) is copied:
# <tracked>/<kind>s/<name>. Nothing and rc 1, the reason on stderr, for another kind, a plan, a log, a run's record,
# a source not named as its kind is, or a tracked home inside the state directory. Reads and writes no file. <name>
# is the source's file name less a leading `wave-<n>-` or `epic-<n>-`, an `epic.<ext>` named after its folder, so
# the same record always lands at the same path.
promote_target() {
  local root="$1" kind="$2" src="$3" dir name rel home docs parent
  case "$kind" in
    adr) dir=adrs ;;
    design) dir=designs ;;
    requirement) dir=requirements ;;
    *) printf "promote: '%s' is not a durable kind: an adr, a design or a requirement is promoted; a plan, a log or a handoff is operational and stays where it is\n" "$kind" >&2
       return 1 ;;
  esac
  name="${src##*/}"
  docs="$(docs_root "$root")"
  rel=""
  case "$src" in "$docs"/*) rel="${src#"$docs"/}" ;; esac
  case "$name" in
    *.plan.md) printf 'promote: %s is a plan, which is operational and is never promoted\n' "$src" >&2; return 1 ;;
    *.md) ;;
    *) printf 'promote: %s is not a markdown record (a log is operational and is never promoted)\n' "$src" >&2; return 1 ;;
  esac
  case "$rel" in
    plans/*|record/*) printf "promote: %s is a run's operational record, which is never promoted\n" "$src" >&2; return 1 ;;
  esac
  case "$kind:$name" in
    adr:adr-*.md|requirement:*.requirements.md) ;;
    adr:*|requirement:*|design:adr-*|design:*.requirements.md)
      printf "promote: %s is not named as a %s is (an adr is adr-<n>-<title>.md, a requirement <name>.requirements.md, a design anything else)\n" "$src" "$kind" >&2
      return 1 ;;
  esac
  case "$name" in
    epic.*) parent="${src%/*}"; parent="${parent##*/}"; name="$parent.${name#epic.}" ;;
  esac
  if [[ "$name" =~ ^(wave|epic)-[0-9]+-(.+)$ ]]; then name="${BASH_REMATCH[2]}"; fi
  home="$(docs_tracked "$root")"
  case "/$home/" in
    */.bionic/*) printf 'promote: the tracked home %s is inside the state directory; set docs-tracked: to a folder the project tracks\n' "$home" >&2; return 1 ;;
  esac
  printf '%s\n' "$home/$dir/$name"
}

# claude_home -> the CLI's config directory, through the override chain.
claude_home() {
  printf '%s\n' "${BIONIC_CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-${HOME:-}/.claude}}"
}

# transcripts_dir -> where the CLI writes session transcripts. The slug rule is the CLI's: callers scan, never derive.
transcripts_dir() {
  printf '%s\n' "$(claude_home)/projects"
}

# plugin_root -> this payload's own root, the override if set, else two levels above this library: the copy that is
# running, not lib/detect.sh `detect_plugin_root`'s registry answer, which on a developer machine may differ.
plugin_root() {
  if [ -n "${BIONIC_PLUGIN_ROOT:-}" ]; then printf '%s\n' "$BIONIC_PLUGIN_ROOT"; return; fi
  if [ -n "${CLAUDE_PLUGIN_ROOT:-}" ]; then printf '%s\n' "$CLAUDE_PLUGIN_ROOT"; return; fi
  printf '%s\n' "$_ROOTS_PAYLOAD_DIR"
}

# plugin_version [<root>] -> its manifest version, without jq; else `unknown`.
plugin_version() {
  local l v="" re='"version"[[:space:]]*:[[:space:]]*"([^"]+)"' f="${1:-}"
  [ -n "$f" ] || f="$(plugin_root)"
  f="$f/.claude-plugin/plugin.json"
  [ -f "$f" ] && [ -r "$f" ] && while IFS= read -r l || [ -n "$l" ]; do
    [[ $l =~ $re ]] && { v="${BASH_REMATCH[1]}"; break; }
  done < "$f"
  printf '%s\n' "${v:-unknown}"
}

# worktree_root [dir] -> the main checkout's root from anywhere in the repository, a linked worktree included: the
# parent of lib/root.sh `git_common_dir`.
worktree_root() {
  local d="${1:-.}" common
  [ -d "$d" ] || return 1
  common="$(git_common_dir "$d")" || return 1
  ( cd "$common/.." 2>/dev/null && pwd -P )
}
