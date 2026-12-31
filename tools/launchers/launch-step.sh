# tools/launchers/launch-step.sh — what every launcher shares: it finds bionic's program, has it built, runs it under
# one deadline, and gives the script's own answer to a broken install when the program gives none. It ships as
# scripts/lib/loader.sh, where a launcher and its script's own lines look for it. Sourced, never executed. Bash 3.2.
#
# A launcher sets, before it calls `launch "$@"`:
#   _launch_script  the script's path in the plugin   _launch_dir  the folder it was run from
#   _launch_limit   the seconds its registration gives, or `-` for a call that has none
#   _launch_codes, _launch_after   those columns of tools/launchers/doors.tsv
#   _launch_search  `yes` where its script searches the marketplace and the cache
#   _launch_lib     the folder of this file           _launch_why  empty
# and defines launch_door, its script's lines up to the first use of the library. Every name here begins with _launch:
# another could be one the caller exported, and would reach the program changed.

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

# What the launcher's own answer has of the host's limit: it starts a dozen programs, two seconds' work on a busy machine.
_LAUNCH_MARGIN_S=3

# The script's lines load this file again once the program has failed: an older library is then named, never used.
if [ -n "${_launch_why:-}" ]; then
  _bl_try() { [ -z "${1:-}" ] || BIONIC_LIB_CANDS="${BIONIC_LIB_CANDS:+$BIONIC_LIB_CANDS, }$1"; return 1; }
fi

# Called in a `$( )`, since finding and building set names a caller may have exported.
_launch_ready() {  # -> the program's path; or why there is none, and rc 1
  local plugin
  BIONIC_LIB="$_launch_lib"
  if [ "$_launch_search" = yes ]; then
    BIONIC_LIB_WANT="build.sh ../../ts/main.ts ../../ts/BUN ../../.claude-plugin/plugin.json"; _bl_dir="$_launch_dir"
    bionic_load
    [ -n "$BIONIC_LIB" ] || { printf 'its source is in none of %s' "$BIONIC_LIB_CANDS"; return 1; }
  fi
  plugin="$(CDPATH="" cd -P -- "$BIONIC_LIB/../.." 2>/dev/null && pwd -P)"
  # shellcheck source=/dev/null
  . "$BIONIC_LIB/build.sh" 2>/dev/null && build_program "$plugin" 2>/dev/null ||
    { printf '%s' "${BUILD_WHY:-$BIONIC_LIB/build.sh cannot be read}"; return 1; }
  _launch_whole "$BUILD_PLACE" || { printf '%s is cut short' "$BUILD_PLACE"; return 1; }
  printf '%s' "$BUILD_PLACE"
}

# Bash runs a file with no NUL byte near its start as a script, and an empty one ends 0.
_launch_whole() { IFS= read -r -d '' _ 2>/dev/null < "$1"; }

_launch_say() {
  local rc=$?
  [ "$rc" -eq 0 ] && [ -z "${BIONIC_LIB_MISSING:-}" ] || printf 'bionic: %s was answered without its program: %s\n' "$_launch_script" "$_launch_why" >&2
}

# The script's own answer, in this process, so that a signal ends it as it ended the script. After it, what is wrong is
# said where it failed or came as far as its library.
_launch_broken() {  # <why> [argument …] -> ends the process
  _launch_why="$1"; shift
  trap - HUP INT QUIT TERM
  unset BIONIC_LIB_MISSING
  trap _launch_say EXIT
  [ -z "$_launch_kept" ] || exec < <(printf '%s' "$_launch_in")
  launch_door "$@"
  exit "$_launch_after"
}

_launch_start() {  # [argument …] -> becomes the program
  trap - HUP INT QUIT TERM
  _launch_place="$(_launch_ready)" || _launch_broken "$_launch_place (run /bionic:setup)" "$@"
  # Either would run the program as Bun, or the caller's code first.
  unset BUN_BE_BUN BUN_OPTIONS
  if [ -n "$_launch_end" ]; then
    # A second less, so a program that is only late answers in its own words.
    BIONIC_DEADLINE_S=$((_launch_end - SECONDS - 1))
    [ "$BIONIC_DEADLINE_S" -ge 1 ] || BIONIC_DEADLINE_S=1
    export BIONIC_DEADLINE_S
  fi
  set -- "$_launch_place" "$_launch_script" "$0" "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}" "$PPID" "$@"
  shopt -s execfail
  # Bash has a command behind `&` ignore INT and QUIT, and before version 5 its `trap -` does not undo that.
  [ -z "$_launch_deaf" ] || exec perl -e '$SIG{$_} = "DEFAULT" for qw(INT QUIT); exec { $ARGV[0] } @ARGV; exit 99' -- "$@"
  exec "$@"
  exit 99
}

_launch_heard() {  # <signal>; a terminal sends INT and QUIT to the program itself
  _launch_got="$1"
  [ -n "$_launch_pid" ] || return 0
  case "$1$_launch_end" in INT|QUIT) return 0 ;; esac
  kill -"$1" "$_launch_pid" 2>/dev/null
}

# The system can refuse `set -m` its group: then the job and all below it are ended one by one.
_launch_kill() {  # <pid>
  # shellcheck disable=SC2046
  kill -KILL -- "-$1" || kill -KILL "$1" $(ps -Ao pid=,ppid= | awk -v top="$1" '{ up[$1] = $2 }
    END { for (p in up) { q = up[p]; for (n = 0; q in up && q != top && n < 99; n++) q = up[q]; if (q == top) print p } }')
} 2>/dev/null

# Under a deadline the program has its own process group, so that nothing it started outlives it and holds the host's
# output. Else it stays in the caller's, and may read the terminal.
_launch_child() {  # [argument …] -> _launch_pid, _launch_clock
  if [ -z "$_launch_end" ]; then
    if { : <&0; } 2>/dev/null; then _launch_start "$@" <&0 & else _launch_start "$@" & fi
    _launch_pid=$!
    return
  fi
  _launch_left=$((_launch_end - SECONDS)); [ "$_launch_left" -ge 0 ] || _launch_left=0
  {
    set -m
    _launch_start "$@" < <(printf '%s' "$_launch_in") 2>&9 9>&- &
    _launch_pid=$!
    ( sleep "$_launch_left"; _launch_kill "$_launch_pid" ) </dev/null >/dev/null 2>&1 9>&- &
    _launch_clock=$!
    set +m
  } 9>&2 2>/dev/null
}

_launch_answered() {  # <code> -> rc 0 when the program chose it
  case "$_launch_codes" in
    any) [ "$1" -lt 126 ] && [ "$1" -ne 99 ] || [ "$1" -eq 127 ] || [ "$1" -eq 141 ] ;;
    command)
      [ "$1" -lt 126 ] && [ "$1" -ne 99 ] && return 0
      # A sound program ends with 99 when it is given no name.
      ( unset BUN_BE_BUN BUN_OPTIONS; at="$(_launch_ready)" && "$at" ) </dev/null >/dev/null 2>&1
      [ $? -eq 99 ] ;;
    *) case " $_launch_codes " in *" $1 "*) ;; *) return 1 ;; esac ;;
  esac
}

launch() {  # [argument …] -> ends the process
  _launch_sent=""; _launch_end=""; _launch_in=""; _launch_kept=""; _launch_got=""; _launch_pid=""; _launch_clock=""; _launch_deaf=""
  # A person at a terminal is no host.
  [ ! -t 0 ] || _launch_limit=-
  if [ "$_launch_limit" != - ]; then
    _launch_end=$((SECONDS + _launch_limit - _LAUNCH_MARGIN_S))
    case "${BIONIC_DEADLINE_S:-}" in
      ''|*[!0-9]*|??????*) ;;
      *) [ "$BIONIC_DEADLINE_S" -lt 1 ] || [ "$BIONIC_DEADLINE_S" -ge $((_launch_limit - _LAUNCH_MARGIN_S)) ] ||
           _launch_end=$((SECONDS + 10#$BIONIC_DEADLINE_S + 1)) ;;
    esac
    # Kept for the script's own answer. The mark keeps the newlines at its end.
    _launch_in="$(cat 2>/dev/null; printf x)"; _launch_in="${_launch_in%x}"; _launch_kept=yes
  fi
  trap '_launch_heard HUP' HUP; trap '_launch_heard INT' INT; trap '_launch_heard QUIT' QUIT; trap '_launch_heard TERM' TERM
  # A signal the caller had ignored takes no trap and stays so.
  [ -n "$_launch_end" ] || [ "${BASH_VERSINFO[0]}" -ge 5 ] || ! command -v perl >/dev/null 2>&1 ||
    case "$(trap -p INT)" in *_launch_heard*) _launch_deaf=yes ;; esac
  _launch_child "$@"
  [ -z "$_launch_got" ] || _launch_heard "$_launch_got"
  while :; do
    _launch_got=""
    { wait "$_launch_pid"; } 2>/dev/null; _launch_rc=$?
    [ -n "$_launch_got" ] || break
    _launch_sent="$_launch_got"
  done
  [ -z "$_launch_clock" ] || { _launch_kill "$_launch_clock"; wait "$_launch_clock"; } 2>/dev/null
  if [ -n "$_launch_sent" ]; then
    trap - HUP INT QUIT TERM
    [ "$_launch_rc" -le 128 ] || [ "$_launch_codes" = command ] || kill -"$_launch_sent" $$
    exit "$_launch_rc"
  fi
  ! _launch_answered "$_launch_rc" || exit "$_launch_rc"
  [ -z "$_launch_end" ] || [ "$SECONDS" -lt "$_launch_end" ] ||
    _launch_broken "it had not answered when the time was up; the machine may be overloaded" "$@"
  _launch_broken "it ended with $_launch_rc, which is no answer of this script's (run /bionic:setup)" "$@"
}
