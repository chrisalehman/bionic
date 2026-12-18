#!/bin/bash
# payload/scripts/lib/detach.sh — the one way a process is started free of its caller, by perl (macOS has no setsid).
#   detach_able                   rc 0 when perl is on PATH
#   detach_scrub_names <list>     each name of the environment <list> drops, one a line: its names, and every exported
#                                 name a family (a name's head, then *) begins
#   detach_start <log> <argv...>  runs <argv> in its own session, output appended to <log>, HUP INT QUIT at default,
#                                 no inherited descriptor (a held one keeps a harness waiting); DETACH_PID from
#                                 <log>.pid; rc 1 when none came within ten seconds

# Not inherited: the hook's roots, the starter's held reads, all the watch hands its tick and a counter's environment.
# The watch is a family so a name it adds later is dropped too.
DETACH_SCRUB="CLAUDE_PROJECT_DIR CLAUDE_PLUGIN_ROOT BIONIC_HELD BIONIC_WATCH_* BIONIC_COUNT BASH_XTRACEFD SHELLOPTS BASH_ENV"
DETACH_PID=""

detach_able() { command -v perl >/dev/null 2>&1; }

detach_scrub_names() {
  local e n entries
  read -r -a entries <<< "${1-}"
  for e in ${entries[@]+"${entries[@]}"}; do
    case "$e" in
      *\*) for n in $(compgen -e -- "${e%\*}"); do printf '%s\n' "$n"; done ;;
      *) printf '%s\n' "$e" ;;
    esac
  done
}

detach_start() {
  local log="$1" i=0 pid
  shift
  DETACH_PID=""
  # shellcheck disable=SC2016  # perl's own variables, not the shell's
  perl -MPOSIX -e '
    my ($log, $scrub) = splice(@ARGV, 0, 2);
    my $pid = fork;
    exit 1 unless defined $pid;
    exit 0 if $pid;
    POSIX::setsid() or POSIX::_exit(3);
    $SIG{$_} = "DEFAULT" for qw(HUP INT QUIT);
    for my $e (split " ", $scrub) {
      if ($e =~ /^(.*)\*$/) { my $h = $1; delete @ENV{grep { index($_, $h) == 0 } keys %ENV}; } else { delete $ENV{$e}; }
    }
    open(STDIN, "<", "/dev/null") or POSIX::_exit(4);
    open(STDOUT, ">>", $log) or POSIX::_exit(4);
    open(STDERR, ">&", \*STDOUT) or POSIX::_exit(4);
    POSIX::close($_) for 3 .. 255;
    my $p;
    open($p, ">", "$log.pid") or POSIX::_exit(5);
    print $p "$$\n";
    close($p);
    exec { $ARGV[0] } @ARGV;
    POSIX::_exit(6);
  ' "$log" "$DETACH_SCRUB" "$@" < /dev/null > /dev/null 2>&1
  while [ "$i" -lt 100 ]; do
    pid=""
    { read -r pid < "$log.pid"; } 2>/dev/null
    case "$pid" in ''|*[!0-9]*) : ;; *) DETACH_PID="$pid"; return 0 ;; esac
    i=$((i + 1)); sleep 0.1
  done
  return 1
}
