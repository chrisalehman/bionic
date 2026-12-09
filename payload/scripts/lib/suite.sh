#!/bin/bash
# payload/scripts/lib/suite.sh — how a suite runs: one primitive, so a suite proved at a landing starts as the whole run
# starts it: `bash <suite> [args...]` in <tree>, BIONIC_SUITE_SCRUB names unset, stdin /dev/null, and `--admit <id>`
# setting BIONIC_GATE_ADMIT so a nested ask is placed under the caller's admission (an empty <id> exits 2).
#
# A job is started under `set -m` around its one spawn: otherwise bash starts a background command with SIGINT and
# SIGQUIT ignored, which a suite that traps them cannot reset. It leads its own process group. bash 3.2.

# The one grammar of a suite named to a hand landing's `--suites` or a roster's `suites_allowed=`, an awk function
# pasted before each program that reads one: `suite_name(t)` is "" for no suite, else its canonical spelling. A name is
# `[A-Za-z0-9_][A-Za-z0-9_-]*`, `.test.sh` optional; a path keeps plain directories, never `..` or absolute.
BIONIC_SUITE_NAME_AWK='
function suite_name(t,   n, P, i) {
  while (t ~ /^\.\/.*\//) t = substr(t, 3)
  n = split(t, P, "/")
  for (i = 1; i < n; i++) if (P[i] !~ /^[A-Za-z0-9_.-]+$/ || P[i] == ".." || (P[i] == "." && i > 1)) return ""
  if (P[n] !~ /^[A-Za-z0-9_][A-Za-z0-9_-]*(\.test\.sh)?$/) return ""
  sub(/\.test\.sh$/, "", t)
  return t ".test.sh"
}
'

# Under load `set -m` can print `child setpgid … Operation not permitted`, so the spawn's stderr is /dev/null and the
# job gets the caller's on fd 9.
bionic_job() {  # <command> [args...] -> BIONIC_JOB_PID
  local had_m=""
  case $- in *m*) had_m=1 ;; esac
  BIONIC_JOB_PID=""
  {
    set -m
    "$@" 2>&9 9>&- &
    BIONIC_JOB_PID=$!
    [ -n "$had_m" ] || set +m
  } 9>&2 2>/dev/null
}

# The names a suite does not inherit: the gate's store and lib/detach.sh's.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/detach.sh"
BIONIC_SUITE_SCRUB="BIONIC_GATE_DIR $DETACH_SCRUB"

# The suite's own process: the environment above, then the suite in place of this shell.
_bionic_suite_env() {  # <admission | empty> <tree>
  cd -- "$2" || exit 126
  local n
  for n in $BIONIC_SUITE_SCRUB; do unset -v "$n" 2>/dev/null || export -n "$n"; done  # a read-only name (SHELLOPTS) loses its export
  [ -z "$1" ] || export BIONIC_GATE_ADMIT="$1"
}
_bionic_suite_run() {  # <admission | empty> <tree> <suite> [args...]
  local suite="$3"
  _bionic_suite_env "$1" "$2"
  shift 3
  exec bash "$suite" "$@" < /dev/null
}
# The arguments, read once per entry point: sets _BIONIC_SUITE_ADMIT and _BIONIC_SUITE_SHIFT; rc 2 when unreadable.
_bionic_suite_args() {  # <caller's name> [--admit <id>] <tree> <suite> ...
  local me="$1"
  shift
  _BIONIC_SUITE_ADMIT=""; _BIONIC_SUITE_SHIFT=0
  if [ "${1:-}" = --admit ]; then
    [ -n "${2:-}" ] || { echo "${me}: --admit needs an admission id, got an empty value" >&2; return 2; }
    _BIONIC_SUITE_ADMIT="$2"; _BIONIC_SUITE_SHIFT=2
    shift 2
  fi
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || { echo "${me}: usage: ${me} [--admit <id>] <tree> <suite> [args...]" >&2; return 2; }
  [ -d "$1" ] || { echo "${me}: no tree at $1" >&2; return 2; }
}

bionic_suite_start() {  # [--admit <id>] <tree> <suite> [args...] -> BIONIC_SUITE_PID
  BIONIC_SUITE_PID=""
  _bionic_suite_args bionic_suite_start "$@" || return 2
  shift "$_BIONIC_SUITE_SHIFT"
  bionic_job _bionic_suite_run "$_BIONIC_SUITE_ADMIT" "$@"
  BIONIC_SUITE_PID="$BIONIC_JOB_PID"
}

bionic_suite_exec() {  # [--admit <id>] <tree> <suite> [args...] -> the suite's rc
  _bionic_suite_args bionic_suite_exec "$@" || return 2
  shift "$_BIONIC_SUITE_SHIFT"
  ( _bionic_suite_run "$_BIONIC_SUITE_ADMIT" "$@" )
}

# A run the machine refused a fork did not run: tests/run.sh reports it not run (75), line.sh `_line_verdict` gives
# `none`. Only a whole line counts (bash 3.2 `<script>: fork: Resource temporarily unavailable`, bash 5 adds `retry: `).
bionic_fork_refused() {  # <log> -> 0 when a line of it is the shell's own refusal of a process
  LC_ALL=C grep -Eq '^[^ ]+: fork: (retry: )?Resource temporarily unavailable$' "$1" 2>/dev/null
}
