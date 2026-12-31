# tools/launchers/launch-step.sh — what every launcher shares, shipped as scripts/lib/loader.sh: it runs bionic's program
# under one deadline, or gives the script's own answer. tools/ts/launchers.ts fills it in, and says what a launcher sets.
# Sourced, never executed. Bash 3.2. Each name begins with _launch: another could be a caller's.

# --- the recorded loader stands here

# Seconds for the launcher's own answer: a dozen programs.
_LAUNCH_MARGIN_S=3

# Loaded again once the program has failed: an older library is then named, never used.
if [ -n "${_launch_why:-}" ]; then
  _bl_try() { [ -z "${1:-}" ] || BIONIC_LIB_CANDS="${BIONIC_LIB_CANDS:+$BIONIC_LIB_CANDS, }$1"; return 1; }
fi

# In a `$( )`: it sets names a caller may have exported.
_launch_ready() {  # -> the program's path, or why none and rc 1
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

# Bash runs a file with no early NUL byte as a script, and an empty one ends 0.
_launch_whole() { IFS= read -r -d '' _ 2>/dev/null < "$1"; }

_launch_say() {
  local rc=$?
  [ "$rc" -eq 0 ] && [ -z "${BIONIC_LIB_MISSING:-}" ] || printf 'bionic: %s was answered without its program: %s\n' "$_launch_script" "$_launch_why" >&2
}

# The script's own answer, in this process, so that a signal ends it as it ended the script.
_launch_broken() {  # <why> … -> ends the process
  _launch_why="$1"; shift
  trap - HUP INT QUIT TERM
  unset BIONIC_LIB_MISSING
  trap _launch_say EXIT
  [ -z "$_launch_kept" ] || exec < <(printf '%s' "$_launch_in")
  launch_door "$@"
  exit "$_launch_after"
}

_launch_start() {  # -> becomes the program
  trap - HUP INT QUIT TERM
  _launch_place="$(_launch_ready)" || _launch_broken "$_launch_place (run /bionic:setup)" "$@"
  # Either would run it as Bun, or the caller's code first.
  unset BUN_BE_BUN BUN_OPTIONS
  if [ -n "$_launch_end" ]; then
    # A second less: a late program answers in its own words.
    BIONIC_DEADLINE_S=$((_launch_end - SECONDS - 1))
    [ "$BIONIC_DEADLINE_S" -ge 1 ] || BIONIC_DEADLINE_S=1
    export BIONIC_DEADLINE_S
  fi
  set -- "$_launch_place" "$_launch_script" "$0" "${BASH_VERSINFO[0]}.${BASH_VERSINFO[1]}" "$PPID" "$@"
  shopt -s execfail
  # Behind `&` INT and QUIT are ignored, and only bash 5's `trap -` undoes it.
  [ -z "$_launch_deaf" ] || exec perl -e '$SIG{$_} = "DEFAULT" for qw(INT QUIT); exec { $ARGV[0] } @ARGV; exit 99' -- "$@"
  exec "$@"
  exit 99
}

_launch_heard() {  # <signal>; a terminal's INT and QUIT reach the program
  _launch_got="$1"
  [ -n "$_launch_pid" ] || return 0
  case "$1$_launch_end" in INT|QUIT) return 0 ;; esac
  kill -"$1" "$_launch_pid" 2>/dev/null
}

# Where the system refused it a group, the job and all below it are ended singly.
_launch_kill() {  # <pid>
  # shellcheck disable=SC2046
  kill -KILL -- "-$1" || kill -KILL "$1" $(ps -Ao pid=,ppid= | awk -v top="$1" '{ up[$1] = $2 }
    END { for (p in up) { q = up[p]; for (n = 0; q in up && q != top && n < 99; n++) q = up[q]; if (q == top) print p } }')
} 2>/dev/null

# Under a deadline the program has its own group, so nothing it started outlives it and holds the host's output.
_launch_child() {  # -> _launch_pid, _launch_clock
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

launch() {  # -> ends the process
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
    # For the script's own answer. The x keeps its last newlines.
    _launch_in="$(cat 2>/dev/null; printf x)"; _launch_in="${_launch_in%x}"; _launch_kept=yes
  fi
  trap '_launch_heard HUP' HUP; trap '_launch_heard INT' INT; trap '_launch_heard QUIT' QUIT; trap '_launch_heard TERM' TERM
  # One the caller had ignored takes no trap.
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
