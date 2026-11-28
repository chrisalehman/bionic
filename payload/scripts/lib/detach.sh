#!/bin/bash
# payload/scripts/lib/detach.sh — the one way a process is started free of its caller.
#
#   detach_able                   rc 0 when a detached start can be made here (perl is on PATH)
#   detach_start <log> <argv...>  starts <argv> detached, its stdout and stderr appended to <log>;
#                                 sets DETACH_PID to its pid, read back from <log>.pid; rc 1 when
#                                 no pid was written within ten seconds
#
# THE START. perl forks; the parent returns at once; the child leaves the caller's session
# (`POSIX::setsid`), so nothing that kills the caller's process group or its terminal reaches it.
# macOS ships no `setsid`, and perl is the one tool a stock machine has for it. HUP, INT and QUIT are
# put back at their defaults: a caller started with them ignored (a nohup, a background job) would
# hand the ignored state down, where no bash can un-ignore it. Stdin is /dev/null and every other
# descriptor the child inherited is closed, since one held open keeps a harness waiting on the call
# that started it. The pid file is written last, just before the exec, so a pid read back names a
# process that got that far; whether it is still alive is the caller's question.
#
# THE SCRUB. DETACH_SCRUB names what the started process does not inherit. CLAUDE_PROJECT_DIR and
# CLAUDE_PLUGIN_ROOT are the starter's project and plugin copy, as a hook's environment sets them:
# handed down, they reach a project's own commands, which then judge the hook's roots and not the
# tree they run in. BIONIC_HELD names the held reads of the command that started it (lib/proof.sh
# `proof_hold_begin`), which that command removes when it ends; a process that outlives it opens a
# hold of its own. Everything else is inherited, the working directory with it.

DETACH_SCRUB="CLAUDE_PROJECT_DIR CLAUDE_PLUGIN_ROOT BIONIC_HELD"
DETACH_PID=""

detach_able() { command -v perl >/dev/null 2>&1; }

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
    delete @ENV{split " ", $scrub};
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
