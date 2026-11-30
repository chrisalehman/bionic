#!/bin/bash
# payload/scripts/lib/suite.sh — how a suite runs: one primitive, so a suite proved at a landing starts in the
# environment the whole run starts it in. The suite runs in <tree> as `bash <suite> [args...]`, with the names in
# BIONIC_SUITE_SCRUB unset, stdin /dev/null, and with `--admit <id>` BIONIC_GATE_ADMIT set, so a nested ask is placed
# under the caller's admission (an empty <id> exits 2).
#
# A job is started with job control on around its one spawn (`set -m`): without it bash starts a background command
# with SIGINT and SIGQUIT ignored, which no shell below can reset, and a suite that traps them goes red. A job leads
# its own process group, so a caller that stops it walks its tree (line.sh `_line_kill_tree`) or signals its group.
# bionic_suite_exec runs in the foreground and needs none of this. bash 3.2.

# The one grammar of a suite named in `Lands-on:` or a roster's `lands_on=` / `suites_allowed=`, an awk function
# pasted before each program that reads one: `suite_name(t)` is "" for no suite, else its canonical spelling. A name is
# `[A-Za-z0-9_][A-Za-z0-9_-]*`, `.test.sh` optional; a path keeps plain directories, never `..` or absolute, and a
# leading `./` is dropped. So `run.sh`, `a.b` and `../x.test.sh` are no suite.
BIONIC_SUITE_NAME_AWK='
function suite_name(t,   n, P, i) {
  while (t ~ /^\.\/.*\//) t = substr(t, 3)
  n = split(t, P, "/")
  for (i = 1; i < n; i++) if (P[i] !~ /^[A-Za-z0-9_.-]+$/ || P[i] == ".." || (P[i] == "." && i > 1)) return ""
  if (P[n] !~ /^[A-Za-z0-9_][A-Za-z0-9_-]*(\.test\.sh)?$/) return ""
  sub(/\.test\.sh$/, "", t)
  return t ".test.sh"
}
# A Lands-on command is one entry for readers that split lands_on= on commas and blanks and cut to `${s##*/}`: its
# text in backticks with `%`, blank, tab, `,`, `|`, `/`, `*`, `?` and `[` percent-encoded, `%` first, a bijection.
# `lands_cmd(c)` writes it, `lands_cmd_entry(t)` is 1 for one, `bionic_lands_cmd` reads it back.
function lands_cmd(c,   o, i, ch) {
  o = ""
  for (i = 1; i <= length(c); i++) {
    ch = substr(c, i, 1)
    if (ch == "%") ch = "%25"; else if (ch == " ") ch = "%20"; else if (ch == "\t") ch = "%09"
    else if (ch == ",") ch = "%2C"; else if (ch == "|") ch = "%7C"; else if (ch == "/") ch = "%2F"
    else if (ch == "*") ch = "%2A"; else if (ch == "?") ch = "%3F"; else if (ch == "[") ch = "%5B"
    o = o ch
  }
  return "`" o "`"
}
function lands_cmd_entry(t) { return (t ~ /^`[^` \t,|\/*?[]+`$/) }
'

# bionic_lands_cmd <lands_on entry> -> the command it names, as its brief declared it; 1 when the entry is no command.
bionic_lands_cmd() {
  local v="${1:-}" sl=/   # `/` through a variable: bash 3.2 keeps the backslash of a `\/` replacement
  case "$v" in '`'?*'`') ;; *) return 1 ;; esac
  v="${v#\`}"; v="${v%\`}"
  case "$v" in *'`'*|*[[:space:],\|/*?[]*) return 1 ;; esac
  v="${v//\%20/ }"; v="${v//\%09/	}"; v="${v//\%2C/,}"; v="${v//\%7C/|}"; v="${v//\%2F/$sl}"
  v="${v//\%2A/*}"; v="${v//\%3F/?}"; v="${v//\%5B/[}"
  printf '%s' "${v//\%25/%}"
}
# Under load `set -m` can print `child setpgid … Operation not permitted`, so the spawn's stderr is /dev/null and the
# job gets the caller's back on fd 9. Job control is left as the caller had it.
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

# The names a suite does not inherit: the gate's store and lib/detach.sh's. tests/run.sh spells them again only for a
# tree with no copy of this library.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/detach.sh"
BIONIC_SUITE_SCRUB="BIONIC_GATE_DIR $DETACH_SCRUB"

# The suite's own process: the environment above, then the suite in place of this shell.
_bionic_suite_env() {  # <admission | empty> <tree>
  cd -- "$2" || exit 126
  # shellcheck disable=SC2086
  unset $BIONIC_SUITE_SCRUB
  [ -z "$1" ] || export BIONIC_GATE_ADMIT="$1"
}
_bionic_suite_run() {  # <admission | empty> <tree> <suite> [args...]
  local suite="$3"
  _bionic_suite_env "$1" "$2"
  shift 3
  exec bash "$suite" "$@" < /dev/null
}
# A Lands-on command's own process: the same environment, then `bash -c <command>` as typed under Re-executes:.
_bionic_command_run() {  # <admission | empty> <tree> <command>
  _bionic_suite_env "$1" "$2"
  exec bash -c "$3" < /dev/null
}

# The arguments, read once for each entry point: sets _BIONIC_SUITE_ADMIT and _BIONIC_SUITE_SHIFT; rc 2 with one
# line on stderr when they cannot be read.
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

bionic_command_start() {  # [--admit <id>] <tree> <command> -> BIONIC_SUITE_PID
  BIONIC_SUITE_PID=""
  _bionic_suite_args bionic_command_start "$@" || return 2
  shift "$_BIONIC_SUITE_SHIFT"
  bionic_job _bionic_command_run "$_BIONIC_SUITE_ADMIT" "$1" "$2"
  BIONIC_SUITE_PID="$BIONIC_JOB_PID"
}

bionic_suite_exec() {  # [--admit <id>] <tree> <suite> [args...] -> the suite's rc
  _bionic_suite_args bionic_suite_exec "$@" || return 2
  shift "$_BIONIC_SUITE_SHIFT"
  ( _bionic_suite_run "$_BIONIC_SUITE_ADMIT" "$@" )
}

# A run the machine refused a fork did not run: bash 3.2 prints `<script>: fork: Resource temporarily unavailable`
# (bash 5 `fork: retry: `). Read only for a failed run: tests/run.sh reports it not run (75), line.sh `_line_verdict`
# gives `none`. The line must be whole, so a test quoting it stays red.
bionic_fork_refused() {  # <log> -> 0 when a line of it is the shell's own refusal of a process
  LC_ALL=C grep -Eq '^[^ ]+: fork: (retry: )?Resource temporarily unavailable$' "$1" 2>/dev/null
}
