# payload/scripts/lib/root.sh — the one reader of a cwd's project root: the nearest ancestor with a real `.bionic/`
# directory, below `$HOME`. The rules, in order:
#   1. A linked worktree walks from its main checkout's root, so both read one roster; any other cwd from itself.
#   2. The nearest real `.bionic` wins, a nested one over the repo root above it.
#   3. A symlinked `.bionic` is stepped past and tagged `skipped-symlink`; `-L` is tested before `-d`.
#   4. `$HOME` and above are never candidates. No hit: the start's git toplevel, else the cwd.
#
#   project_root [cwd]             -> one absolute path on stdout, exit 0 always
#   project_root_candidates [cwd]  -> <path>TAB<tag> per considered path
#
# One walk sets, in the caller's shell, _BIONIC_ROOT_REPORT, _BIONIC_ROOT_ANSWER and BIONIC_WORKTREE (the worktree
# rule 1 mapped, else empty). Tags: candidate, skipped-symlink, above-home, then one terminal: chosen,
# git-toplevel-fallback or cwd-fallback. bash 3.2. Sourcing runs nothing: a PreToolUse hook's stdout is protocol.

# The loader, for `docs_path`'s call-time load of roots.sh.
declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
# time.sh, soft: a copy away from its directory still loads.
bionic_need time.sh _time_epoch || :

# Skips `pwd -P` only when it could change nothing: no `.`, `..` or `//` part, no symlink on any prefix.
_bionic_root_phys() {  # <absolute path> -> 0 when `pwd -P` could not change it
  local p="$1" rest comp acc
  case "$p" in
    /*) ;;
    *) return 1 ;;
  esac
  case "$p" in
    */|*/./*|*/../*|*/.|*/..|*//*) return 1 ;;
  esac
  acc=""
  rest="${p#/}"
  while [ -n "$rest" ]; do
    comp="${rest%%/*}"
    acc="$acc/$comp"
    [ -L "$acc" ] && return 1
    case "$rest" in
      */*) rest="${rest#*/}" ;;
      *)   rest="" ;;
    esac
  done
  return 0
}

# _bionic_root_abs <path> -> absolute and symlink-resolved; a missing path resolves through its nearest ancestor.
_bionic_root_abs() {
  local p="$1"
  [ -n "$p" ] || p="$PWD"
  case "$p" in
    /*) ;;
    *) p="$PWD/$p" ;;
  esac
  while [ -n "$p" ] && [ "$p" != "/" ] && [ ! -d "$p" ]; do
    p="$(dirname "$p")"
  done
  if _bionic_root_phys "$p"; then
    printf '%s\n' "$p"
    return 0
  fi
  ( cd "$p" 2>/dev/null && pwd -P ) || printf '%s\n' "$p"
}

# path_normal <absolute path> -> PATH_NORMAL: `.`, `..` and `//` folded lexically (`<link>/..` is the link's parent),
# `/` when none is left; globbing is off for the split, the caller's setting kept.
PATH_NORMAL=""
path_normal() {
  local part had_f=0
  case "$-" in *f*) had_f=1 ;; esac
  set -f
  PATH_NORMAL=""
  local IFS=/
  for part in $1; do
    case "$part" in
      ''|.) ;;
      ..)   PATH_NORMAL="${PATH_NORMAL%/*}" ;;
      *)    PATH_NORMAL="$PATH_NORMAL/$part" ;;
    esac
  done
  [ "$had_f" -eq 1 ] || set +f
  PATH_NORMAL="${PATH_NORMAL:-/}"
}

# _bionic_root_is_home_or_above <path> <home> -> 0 when <path> is <home> or its ancestor, compared literally.
_bionic_root_is_home_or_above() {
  [ -n "${2:-}" ] || return 1
  [ "$1" = "$2" ] && return 0
  case "$2/" in
    "$1/"*) return 0 ;;
  esac
  return 1
}

# _bionic_root_start <abs cwd> -> sets _BIONIC_ROOT_START (rule 1's start) and BIONIC_WORKTREE in the caller's
# shell. A bare repository's worktree is not mapped: its common directory's parent is no checkout.
_bionic_root_start() {
  local cwd="$1" both common gitdir

  _BIONIC_ROOT_START="$cwd"
  BIONIC_WORKTREE=""
  _BIONIC_ROOT_GIT=""

  # One `rev-parse` for both; fewer than two lines is no answer, and the arm below asks again.
  git_common_dir_and "$cwd" --git-dir
  common="$BIONIC_GIT_COMMON"
  gitdir="$BIONIC_GIT_ALSO"

  if [ -z "$common" ] || [ -z "$gitdir" ]; then
    # git < 2.31 has no `--path-format`; these answers may be relative.
    both="$(git -C "$cwd" rev-parse --git-common-dir --git-dir 2>/dev/null)" || both=""
    common="${both%%$'\n'*}"
    gitdir="${both#*$'\n'}"
    [ "$common" = "$both" ] && { common=""; gitdir=""; }
    case "$common" in ""|/*) ;; *) common="$cwd/$common" ;; esac
    case "$gitdir" in ""|/*) ;; *) gitdir="$cwd/$gitdir" ;; esac
  fi

  [ -n "$common" ] && [ -n "$gitdir" ] || return 0
  common="$(_bionic_root_abs "$common")"
  # `<cwd> GS <common dir>`, for lib/seal.sh to read rather than ask git again.
  _BIONIC_ROOT_GIT="$cwd"$'\035'"$common"
  gitdir="$(_bionic_root_abs "$gitdir")"
  [ "$common" != "$gitdir" ] || return 0
  [ "$(git -C "$common" rev-parse --is-bare-repository 2>/dev/null)" != "true" ] || return 0

  # `--git-dir` here is `<main>/.git/worktrees/<name>`.
  BIONIC_WORKTREE="${gitdir##*/}"
  _BIONIC_ROOT_START="$(dirname "$common")"
  return 0
}

# _bionic_root_report [cwd] -> the walk, one `<path>TAB<tag>` a line, the last terminal; built rather than streamed,
# so it sets the three values with no subshell.
_bionic_root_report() {
  local cwd start home p top out="" tab=$'\t' nl=$'\n'

  _BIONIC_ROOT_REPORT=""
  _BIONIC_ROOT_ANSWER=""

  cwd="$(_bionic_root_abs "${1:-$PWD}")"
  _bionic_root_start "$cwd"          # sets _BIONIC_ROOT_START and BIONIC_WORKTREE
  start="$_BIONIC_ROOT_START"
  home=""
  [ -n "${HOME:-}" ] && home="$(_bionic_root_abs "$HOME")"

  p="$start"
  while [ -n "$p" ] && [ "$p" != "/" ]; do
    if _bionic_root_is_home_or_above "$p" "$home"; then
      out="$out$p$tab""above-home$nl"
    elif [ -L "$p/.bionic" ]; then
      out="$out$p$tab""skipped-symlink$nl"
    elif [ -d "$p/.bionic" ]; then
      out="$out$p$tab""chosen$nl"
      _BIONIC_ROOT_REPORT="$out"
      _BIONIC_ROOT_ANSWER="$p"
      printf '%s' "$out"
      return 0
    else
      out="$out$p$tab""candidate$nl"
    fi
    # dirname by expansion: trailing slashes, the last part, its slashes off; `/` at the top.
    p="${p%"${p##*[!/]}"}"; p="${p%/*}"; p="${p%"${p##*[!/]}"}"; p="${p:-/}"
  done

  top="$(git -C "$start" rev-parse --show-toplevel 2>/dev/null)" || top=""
  if [ -n "$top" ]; then
    top="$(_bionic_root_abs "$top")"
    out="$out$top$tab""git-toplevel-fallback$nl"
    _BIONIC_ROOT_ANSWER="$top"
  else
    out="$out$cwd$tab""cwd-fallback$nl"
    _BIONIC_ROOT_ANSWER="$cwd"
  fi
  _BIONIC_ROOT_REPORT="$out"
  printf '%s' "$out"
  return 0
}

# project_root_candidates [cwd] -> every considered path with its tag, for doctor, the tick and SessionStart.
project_root_candidates() {
  _bionic_root_report "${1:-$PWD}"
}

# project_root [cwd] -> the report's terminal path, exit 0; read with no pipeline, so BIONIC_WORKTREE survives.
project_root() {
  _bionic_root_report "${1:-$PWD}" >/dev/null
  [ -n "$_BIONIC_ROOT_ANSWER" ] && printf '%s\n' "$_BIONIC_ROOT_ANSWER"
  return 0
}

# project_root_or_refuse [cwd] -> the physical project root, rc 0; rc 2 and nothing printed when it cannot be entered,
# after one refusal through the caller's `die` (else stderr). The caller exits:
#     REPO_REAL="$(project_root_or_refuse "$PWD")" || exit 2
project_root_or_refuse() {
  local r
  r="$(cd "$(project_root "${1:-$PWD}")" 2>/dev/null && pwd -P)"
  [ -n "$r" ] && { printf '%s\n' "$r"; return 0; }
  set -- "REFUSED — cannot resolve the working directory."
  if declare -F die >/dev/null 2>&1; then die "$1"; else printf '%s\n' "$1" >&2; fi
  return 2
}

# git_common_dir [dir] -> the common git directory every worktree shares, physical; rc 1 when in no repository. A
# missing <dir> asks its nearest ancestor; git < 2.31 gets a second ask without `--path-format`.
git_common_dir() {
  local d c
  d="$(_bionic_root_abs "${1:-$PWD}")"
  case "$_BIONIC_GIT_HELD" in "$d"$'\035'*) c="${_BIONIC_GIT_HELD#*$'\035'}"; _bionic_root_abs "${c%%$'\035'*}"; return ;; esac
  c="$(git -C "$d" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || c=""
  case "$c" in *$'\n'*) c="" ;; esac
  if [ -z "$c" ]; then
    c="$(git -C "$d" rev-parse --git-common-dir 2>/dev/null)" || return 1
    case "$c" in ''|*$'\n'*) return 1 ;; /*) ;; *) c="$d/$c" ;; esac
  fi
  _bionic_root_abs "$c"
}

# git_common_dir_and <dir> <path option> -> rc 0, BIONIC_GIT_COMMON and BIONIC_GIT_ALSO set to git's absolute
# answers from one `rev-parse`; rc 1 and both blank unless git gave two non-empty lines.
git_common_dir_and() {
  local both
  BIONIC_GIT_COMMON=""; BIONIC_GIT_ALSO=""
  case "$_BIONIC_GIT_HELD" in "$1"$'\035'*)
    both="${_BIONIC_GIT_HELD#*$'\035'}"; BIONIC_GIT_COMMON="${both%%$'\035'*}"; both="${both#*$'\035'}"
    case "$2" in --git-dir) BIONIC_GIT_ALSO="${both%$'\035'*}"; return 0 ;; --show-toplevel) BIONIC_GIT_ALSO="${both#*$'\035'}"; return 0 ;; esac ;;
  esac
  both="$(git -C "$1" rev-parse --path-format=absolute --git-common-dir "$2" 2>/dev/null)" || return 1
  case "$both" in *$'\n'*) ;; *) return 1 ;; esac
  [ -n "${both%%$'\n'*}" ] && [ -n "${both#*$'\n'}" ] || return 1
  BIONIC_GIT_COMMON="${both%%$'\n'*}"; BIONIC_GIT_ALSO="${both#*$'\n'}"
}

# git_hold <dir> -> 0 when later asks of <dir>'s common and git directory and top level, in this shell and its subshells, are
# answered from this one `rev-parse`. Only a command that makes, moves and removes no repository holds one; a hold
# handed in by the environment is dropped, so none is taken from outside the command.
[ -z "${_BIONIC_GIT_HELD:-}" ] || case "$(declare -p _BIONIC_GIT_HELD 2>/dev/null)" in 'declare -x'*|'declare -'?'x'*|'declare -'??'x'*) unset _BIONIC_GIT_HELD ;; esac
_BIONIC_GIT_HELD="${_BIONIC_GIT_HELD:-}"
git_hold() {
  local a
  _BIONIC_GIT_HELD=""
  a="$(git -C "$1" rev-parse --path-format=absolute --git-common-dir --git-dir --show-toplevel 2>/dev/null)" || return 1
  case "$a" in ?*$'\n'?*$'\n'?*) ;; *) return 1 ;; esac
  case "$a" in *$'\n'*$'\n'*$'\n'*|*$'\035'*) return 1 ;; esac
  _BIONIC_GIT_HELD="$1"$'\035'"${a//$'\n'/$'\035'}"
}

# git_tree_lease <dir> [<root>] -> rc 0 with BIONIC_LEASE_TOP and BIONIC_LEASE_MAIN (physical) when <dir> is in a
# linked worktree, not <root>, of another main checkout; rc 1 and both blank otherwise.
git_tree_lease() {
  local top common main
  BIONIC_LEASE_TOP=""; BIONIC_LEASE_MAIN=""
  top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" && [ -n "$top" ] && [ -f "$top/.git" ] || return 1
  top="$(cd "$top" 2>/dev/null && pwd -P)" && [ -n "$top" ] || return 1
  [ "$top" != "${2:-}" ] || return 1
  common="$(git_common_dir "$top")" || return 1
  main="$(cd "$common/.." 2>/dev/null && pwd -P)" && [ -n "$main" ] || return 1
  [ "$main" != "$top" ] || return 1
  BIONIC_LEASE_TOP="$top"; BIONIC_LEASE_MAIN="$main"
}

# git_linked_dir [dir] -> the tree's own git directory; rc 1 no directory or repository, rc 2 the main checkout.
git_linked_dir() {
  local d gd common
  [ -d "${1:-$PWD}" ] || return 1
  d="$(_bionic_root_abs "${1:-$PWD}")"
  gd="$(git -C "$d" rev-parse --absolute-git-dir 2>/dev/null)" && [ -d "$gd" ] || return 1
  common="$(git_common_dir "$d")" || return 1
  [ "$gd" != "$common" ] || return 2
  printf '%s\n' "$gd"
}

# is_repo <dir> -> rc 0 when <dir> is a directory in a git repository; the caller's directory is kept.
is_repo() {
  case "$_BIONIC_GIT_HELD" in "${1:-/nonexistent}"$'\035'*) return 0 ;; esac
  ( cd "${1:-/nonexistent}" 2>/dev/null && git rev-parse --git-dir >/dev/null 2>&1 )
}

# docs_heads -> the directories a docs-root path starts with.
docs_heads() { printf '%s\n' record specs adrs plans; }

# docs_path <root> <path> -> <path> made absolute: the project root's when there, else the docs root's when there,
# else the docs root's when it starts with a docs head, else the project root's.
docs_path() {
  local root="$1" p="${2#./}" d h
  case "$p" in '') return 1 ;; /*) printf '%s\n' "$p"; return 0 ;; esac
  bionic_need roots.sh docs_root
  d="$(docs_root "$root")"
  if [ ! -e "$root/$p" ]; then
    [ -e "$d/$p" ] && { printf '%s/%s\n' "$d" "$p"; return 0; }
    for h in $(docs_heads); do case "$p" in "$h"/*) printf '%s/%s\n' "$d" "$p"; return 0 ;; esac; done
  fi
  printf '%s/%s\n' "$root" "$p"
}

# Under $HOME, where no project can commit it; the slug is <basename>-<cksum of the path>.
# [INSTRUMENT]
audit_path() {  # $1=project root → absolute audit-file path; rc 1 if no $HOME
  [ -n "${HOME:-}" ] || return 1
  local base="${1%"${1##*[!/]}"}" sum
  base="${base##*/}"; base="${base:-${1:0:1}}"
  sum=$(printf '%s' "$1" | cksum)
  printf '%s/.claude/logs/%s-%s/sdlc-audit.md' "$HOME" "${base//[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._-]/-}" "${sum%% *}"
}

# Appends to the audit file and echoes to stderr, failing open with no fallback into the project's tree. The caller
# declares BIONIC_FINDING_CHANNEL, BIONIC_FINDING_SUBJECT and `bionic_finding_root`, read through `:-` for `set -u`.
# [INSTRUMENT]
log_finding() {  # $1=check-id  $2=detail — never blocks, always returns 0
  local f
  if f=$(audit_path "$(bionic_finding_root)"); then
    local line="- $(iso_now) ${BIONIC_FINDING_CHANNEL:-} $1: $2 (${BIONIC_FINDING_SUBJECT:-})"
    mkdir -p "$(dirname "$f")" 2>/dev/null && printf '%s\n' "$line" >> "$f" 2>/dev/null
  fi
  echo "canonical-sdlc [$1]: $2" >&2
  return 0
}

# Beside the audit file, by audit_path's slug.
# [INSTRUMENT]
answers_path() {  # $1=project root → absolute permission-answers log path; rc 1 if no $HOME
  local a
  a=$(audit_path "$1") || return 1
  printf '%s/permission-answers.log' "${a%/*}"
}

# Echoes nothing, since the caller's stdout is the platform's; the caller denies an allow it could not record.
# [INSTRUMENT]
log_answer() {  # $1=project root  $2=the answer line — appends it; rc 1 when it could not
  local f
  f=$(answers_path "$1") || return 1
  mkdir -p "$(dirname "$f")" 2>/dev/null || return 1
  printf '%s\n' "$2" >> "$f" 2>/dev/null
}

# A subshell shares $$, bash 3.2 subshells draw one $RANDOM and a fork copies a counter, so no name is made from
# those alone.

# bionic_new <prefix> [dir] -> 0, BIONIC_NEW the empty file (or directory) made, <prefix>.<$$>.<draw>.<try>, by an
# exclusive create, the caller's noclobber kept; 1 and BIONIC_NEW empty when the folder is missing or 32 tries fail.
bionic_new() {
  local p n=0 c=1
  BIONIC_NEW=""
  case "$1" in */*) [ -d "${1%/*}" ] || return 1 ;; esac
  case "$-" in *C*) c=0 ;; esac
  while [ "$n" -lt 32 ]; do
    p="$1.$$.$RANDOM.$n"
    if [ "${2:-}" = dir ]; then
      if mkdir "$p" 2>/dev/null; then BIONIC_NEW="$p"; return 0; fi
    else
      set -C
      if { : > "$p"; } 2>/dev/null; then [ "$c" = 0 ] || set +C; BIONIC_NEW="$p"; return 0; fi
      [ "$c" = 0 ] || set +C
    fi
    n=$((n + 1))
  done
  return 1
}

# bionic_id -> 0, BIONIC_ID <pid>.<draw>.<count>; the pid is the parent of a `$( )` exec, bash 3.2 having no
# $BASHPID. 1 and BIONIC_ID empty when it cannot be read.
bionic_id() {
  local p=""
  BIONIC_ID=""
  [ "${BASH_VERSINFO[0]:-0}" -lt 4 ] || p="${BASHPID:-}"
  [ -n "$p" ] || p="$(exec /bin/sh -c 'echo "$PPID"')"
  case "$p" in ''|*[!0-9]*) return 1 ;; esac
  _BIONIC_ID_N=$(( ${_BIONIC_ID_N:-0} + 1 ))
  BIONIC_ID="$p.$RANDOM.$_BIONIC_ID_N"
}
