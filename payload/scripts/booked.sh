#!/bin/bash
# booked.sh — run a command the gate admitted: stamp, ask, run, end, record rc
#
# The Bash wall wraps a suite command in this shim so it asks the gate (lib/gate.sh) first. The
# command is one word, run as given in the shim's child shell: a `cd` in it does not outlive it.
# The synopsis is `booked_usage`'s.
#
# THE STAMP, from the head and dirty count read before the command, appended at every end but usage
# to the tree's git dir `bionic-stamps`:
#   stamp/v1|head=<40-hex>|dirty=<count>|rc=<n>|at=<ISO-UTC>[|suites=<names>]|cmd=<first 120 chars>
# cmd= has `|`, newline, CR and tab as spaces. A `.bionic` symlink's `?? .bionic` is not dirty.
#
#   --shell <path>     run as `<path> -c "eval '<command>'"`, the harness's own shell
#   --stamp-dir <dir>  the stamp and the ask's tree= are <dir>'s; the command runs where the shim is
#   --unplaced         no stamp at any end; a line says the run did not count
#   --suites <names>   basenames, comma-joined, `?` for one unnamed; one name is the gate's key
#   --agent <name>     exported as BIONIC_GATE_AGENT
#   --runner           (or --suites run.sh) ask nothing: each suite asks for itself
#   --allowed <names>  the writer's suites, comma-joined: one run alone after another prints a line
#   --expect red       the console gets 0 for a failure, 1 for a pass; a code that is no verdict
#                      (2 70 71 75 124 126 127, 128+) passes as it is; records keep the real code
#   --kill-after <s>   past <s> seconds from the shim's start, wait included: group killed, 124
#   --max-wait <s>     bounds the wait at the gate only
#   --detach           the tail runs in its own session (lib/detach.sh) and outlives the caller;
#                      --no-wait prints the start line and exits 0
#
# THE ASK: `gate_ask work <key> --within <smaller of --kill-after, --max-wait>`. Admitted, it exports
# BIONIC_GATE_ADMIT, samples `gate_state` every BIONIC_GATE_POLL seconds, and `gate_end`s the code.
# Not admitted in time: one line to run it again, records 75, exit 0, the turn kept. A nested shim
# runs under its ancestor's admission. An unwritable store: it runs unadmitted, with one line.
# A command that exits 0 with a line in the BIONIC_NOT_ADMITTED file the shim names is recorded 75.
#
# A command that exits 0 after a suite of it exited n (the runner's line in BIONIC_TEST_PROGRESS) is recorded n,
# save a suite the runner's not-admitted line names: it was never judged, so the run is recorded 75.
#
# --detach prints one line and copies the log every BIONIC_RUN_POLL seconds:
#   booked: started pid=<pid> log=<path> run=<id>
#   booked: attached pid=<pid> log=<path> run=<id>     (a live run of the same id, tree and command)
#   booked: progress <UTC> <suite> <rc|§section>       (stderr)
#   booked: LOST run=<id> last-written=<UTC>           (stderr: pid dead, no end written)
# The log: `<project>/.bionic/tmp/runs/<agent>-<suites>[-<n>].log` (else `${TMPDIR:-/tmp}/bionic-runs`),
# last line `rc=<n>`, beside .key, .pid, .progress.tsv and .rc (written last: the end a waiter
# reads). The --agent roster row gets run_pid= run_log= run_head= run_cmd= run_started_at=, then
# run_rc= run_ended_at=. A detached ask waits at most BIONIC_SETTLE_MAX_WAIT (1200 s).
#
# EXIT CODES. The command's own (under --detach, the run's), except:
#   2      usage, `--quiet` among the unknown options
#   0      not admitted; the records say 75 (EX_TEMPFAIL)
#   70     --detach: the run was LOST
#   71     --detach: the run could not be started
#   124    --kill-after fired
#   128+n  the shim was stopped by signal n
#
# BASH 3.2.
#
# [WALL: tests/slots.test.sh]
# [WALL: tests/gate.test.sh]

BOOKED_SELF_DIR="$(cd "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)"
case "${BASH_SOURCE[0]}" in */*) : ;; *) BOOKED_SELF_DIR="$(pwd -P)" ;; esac
# shellcheck disable=SC1091
. "$BOOKED_SELF_DIR/lib/roots.sh" 2>/dev/null
# shellcheck disable=SC1091
. "$BOOKED_SELF_DIR/lib/resources.sh" || exit 2
# shellcheck disable=SC1091
. "$BOOKED_SELF_DIR/lib/gate.sh" || exit 2
# shellcheck disable=SC1091
. "$BOOKED_SELF_DIR/lib/detach.sh" || exit 2
# shellcheck disable=SC1091
. "$BOOKED_SELF_DIR/lib/loader.sh" 2>/dev/null
bionic_need time.sh _time_epoch

BOOKED_WAITED_RC=75
BOOKED_KILLED_RC=124

booked_usage() {
  printf 'booked: usage: bash booked.sh [--agent <name>] [--kill-after <seconds>] [--max-wait <seconds>] [--shell <path>] [--stamp-dir <dir>] [--suites <names>] [--class <heavy class>] [--runner] [--allowed <names>] [--unplaced] [--detach [--no-wait]] [--expect red] -- <command>\n' >&2
  exit 2
}

kill_after=""; max_wait=""; sep=0; run_shell=""; stamp_dir=""; suites=""; cls=""; agent=""; runner=0; unplaced=0
allowed=""
detach=0; run_log=""; no_wait=0; expect=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --agent)        [ "$#" -ge 2 ] && [ -n "$2" ] || booked_usage; agent="$2"; shift 2 ;;
    --agent=*)      agent="${1#--agent=}"; [ -n "$agent" ] || booked_usage; shift ;;
    --kill-after)   [ "$#" -ge 2 ] || booked_usage; kill_after="$2"; shift 2 ;;
    --kill-after=*) kill_after="${1#--kill-after=}"; shift ;;
    --max-wait)     [ "$#" -ge 2 ] || booked_usage; max_wait="$2"; shift 2 ;;
    --max-wait=*)   max_wait="${1#--max-wait=}"; shift ;;
    --shell)        [ "$#" -ge 2 ] && [ -n "$2" ] || booked_usage; run_shell="$2"; shift 2 ;;
    --shell=*)      run_shell="${1#--shell=}"; [ -n "$run_shell" ] || booked_usage; shift ;;
    --stamp-dir)    [ "$#" -ge 2 ] && [ -n "$2" ] || booked_usage; stamp_dir="$2"; shift 2 ;;
    --stamp-dir=*)  stamp_dir="${1#--stamp-dir=}"; [ -n "$stamp_dir" ] || booked_usage; shift ;;
    --suites)       [ "$#" -ge 2 ] && [ -n "$2" ] || booked_usage; suites="$2"; shift 2 ;;
    --suites=*)     suites="${1#--suites=}"; [ -n "$suites" ] || booked_usage; shift ;;
    --class)        [ "$#" -ge 2 ] && [ -n "$2" ] || booked_usage; cls="$2"; shift 2 ;;
    --class=*)      cls="${1#--class=}"; [ -n "$cls" ] || booked_usage; shift ;;
    --runner)       runner=1; shift ;;
    --allowed)      [ "$#" -ge 2 ] && [ -n "$2" ] || booked_usage; allowed="$2"; shift 2 ;;
    --allowed=*)    allowed="${1#--allowed=}"; [ -n "$allowed" ] || booked_usage; shift ;;
    --unplaced)     unplaced=1; shift ;;
    --detach)       detach=1; shift ;;
    --no-wait)      no_wait=1; shift ;;
    --expect)       [ "$#" -ge 2 ] && [ "$2" = red ] || booked_usage; expect=red; shift 2 ;;
    --expect=*)     [ "${1#--expect=}" = red ] || booked_usage; expect=red; shift ;;
    # The detached side (internal): the caller of --detach starts this shim again with its log.
    --run-log)      [ "$#" -ge 2 ] && [ -n "$2" ] || booked_usage; run_log="$2"; shift 2 ;;
    --)             sep=1; shift; break ;;
    *)              booked_usage ;;
  esac
done
[ "$sep" -eq 1 ] && [ "$#" -ge 1 ] || booked_usage
[ -z "$cls" ] || _gate_class_heavy "$cls" || booked_usage
[ "$no_wait" -eq 0 ] || [ "$detach" -eq 1 ] || booked_usage
if [ "$#" -gt 1 ]; then
  printf 'booked: %s words after --, and each would be parsed again as shell — pass the command as one word: booked.sh -- '\''<the whole command line>'\''\n' "$#" >&2
  exit 2
fi
for _n in "$kill_after" "$max_wait"; do
  case "$_n" in
    '') : ;;
    *[!0-9]*|0) booked_usage ;;
  esac
done
cmd="$*"
[ -z "$agent" ] || export BIONIC_GATE_AGENT="${agent//[!A-Za-z0-9._+-]/_}"

stamp_file=""; stamp_head=""; stamp_dirty=""
stamp_git=(git)
[ -z "$stamp_dir" ] || stamp_git=(git -C "$stamp_dir")
if [ "$("${stamp_git[@]}" rev-parse --is-inside-work-tree 2>/dev/null)" = "true" ] &&
   stamp_head="$("${stamp_git[@]}" rev-parse --verify -q HEAD 2>/dev/null)" && [ -n "$stamp_head" ]; then
  stamp_file="$("${stamp_git[@]}" rev-parse --absolute-git-dir 2>/dev/null)/bionic-stamps"
  # Only the tree's own `.bionic` link is skipped, and only when the link is there.
  stamp_top="$("${stamp_git[@]}" rev-parse --show-toplevel 2>/dev/null)"
  if [ -n "$stamp_top" ] && [ -L "$stamp_top/.bionic" ]; then
    stamp_dirty="$("${stamp_git[@]}" status --porcelain 2>/dev/null | grep -cvxF -- '?? .bionic')"
  else
    stamp_dirty="$("${stamp_git[@]}" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  fi
  case "$stamp_dirty" in ''|*[!0-9]*) stamp_dirty=0 ;; esac
fi

booked_one_line() {  # <text> <n> — pipes and line breaks made spaces, then the first <n> chars
  local s="$1"
  s="${s//|/ }"; s="${s//$'\n'/ }"; s="${s//$'\r'/ }"; s="${s//$'\t'/ }"
  printf '%s' "${s:0:$2}"
}

booked_stamp() {  # <rc>
  if [ "$unplaced" -eq 1 ]; then
    printf 'bionic: not counted — the wall could not tell which tree this run ran in, so it left no stamp and proves nothing; for a run that counts, open the command with a literal cd <tree> || exit 1;\n' >&2
    return 0
  fi
  [ -n "$stamp_file" ] || return 0
  local c s=""
  c="$(booked_one_line "$cmd" 120)"
  [ -z "$suites" ] || s="|suites=${suites//[!A-Za-z0-9._+,?-]/?}"
  printf 'stamp/v1|head=%s|dirty=%s|rc=%s|at=%s%s|cmd=%s\n' \
    "$stamp_head" "${stamp_dirty:-0}" "$1" "$(iso_now)" "$s" "$c" \
    >> "$stamp_file" 2>/dev/null
  return 0
}

# booked_exit <rc> — the console's code, the one place --expect red inverts; records are written first.
booked_exit() {
  local rc="$1"
  if [ "$expect" = red ]; then
    case "$rc" in
      0)
        printf 'booked: declared meant to fail, and it passed (rc=0, kept in the record) — exit 1\n' >&2
        rc=1 ;;
      2|70|71|75|124|126|127)
        printf 'booked: declared meant to fail, but rc=%s is no verdict on the suite — exit %s\n' "$rc" "$rc" >&2 ;;
      *)
        if [ "$rc" -ge 128 ]; then
          printf 'booked: declared meant to fail, but rc=%s is a signal, no verdict on the suite — exit %s\n' "$rc" "$rc" >&2
        else
          printf 'booked: failed as declared (rc=%s, kept in the record) — exit 0\n' "$rc" >&2
          rc=0
        fi ;;
    esac
  fi
  exit "$rc"
}

CHILD=""; RUN_RC=0
# BOOKED_OWN=1: this shim holds the request; only a holder samples and ends it.
BOOKED_ID=""; BOOKED_OWN=0; BOOKED_SAMPLE_TICKS=10

booked_tree() {  # <pid> — the pid and its descendants, each stopped so none can fork
  local c
  kill -STOP "$1" 2>/dev/null
  printf '%s ' "$1"
  for c in $(pgrep -P "$1" 2>/dev/null); do booked_tree "$c"; done
}

booked_kill_tree() {  # <pid> — TERM the whole tree, then KILL whatever outlives two seconds
  local all p i=0 any
  # The group too: an orphan has left the tree `pgrep -P` walks, not the group.
  kill -STOP -- "-$1" 2>/dev/null
  all="$(booked_tree "$1")"
  for p in $all; do kill -TERM "$p" 2>/dev/null; kill -CONT "$p" 2>/dev/null; done
  kill -TERM -- "-$1" 2>/dev/null; kill -CONT -- "-$1" 2>/dev/null
  while [ "$i" -lt 20 ]; do
    any=0
    for p in $all; do kill -0 "$p" 2>/dev/null && any=1; done
    [ "$any" -eq 1 ] || break
    i=$((i + 1)); sleep 0.1
  done
  [ "$any" -eq 0 ] || for p in $all; do kill -KILL "$p" 2>/dev/null; done
  kill -KILL -- "-$1" 2>/dev/null
  return 0
}

booked_over_limit() {  # the one line a command stopped at its short limit gets
  printf 'booked: stopped after %ss — over the short limit; a longer command belongs in a subagent: dispatch it with the Agent tool, do not raise the timeout\n' \
    "$kill_after" >&2
}

booked_run() {  # runs $cmd; sets RUN_RC
  local killed=0 q tick=0
  # Its own process group, never the shim's; HUP INT QUIT TERM go on to it, and what is left two seconds later gets
  # TERM, then KILL. Stderr is /dev/null for the fork alone: a lost setpgid race prints `child setpgid …` on it.
  exec 9>&2 2>/dev/null
  set -m
  if [ -n "$run_shell" ]; then
    # `eval '<cmd>'`, a `'` written `'\''`; unquoted, since bash 3.2 reads `\'` in a quoted ${//} otherwise.
    q="'\\''"; q=${cmd//\'/$q}; q="'$q'"
    "$run_shell" -c "eval $q" 0<&0 2>&9 9>&- &
  else
    bash -c "$cmd" 0<&0 2>&9 9>&- &
  fi
  CHILD=$!
  set +m
  exec 2>&9 9>&-
  if [ -n "$kill_after" ] || [ "$BOOKED_OWN" -eq 1 ]; then
    # The kill is timed from the shim's start. `gate_state` runs in a subshell, so a trap taken inside it cannot
    # run gate_end while this shell holds the lock.
    while kill -0 "$CHILD" 2>/dev/null; do
      if [ -n "$kill_after" ] && [ $((SECONDS - BOOKED_T0)) -gt "$kill_after" ]; then
        booked_kill_tree "$CHILD"
        killed=1
        break
      fi
      if [ "$BOOKED_OWN" -eq 1 ]; then
        tick=$((tick + 1))
        if [ "$tick" -ge "$BOOKED_SAMPLE_TICKS" ]; then
          ( gate_state ) >/dev/null 2>&1
          tick=0
        fi
      fi
      sleep 0.2
    done
  fi
  # Closed stderr: a killed `set -m` job draws a `Terminated: 15` notice.
  { wait "$CHILD"; } 2>/dev/null; RUN_RC=$?
  CHILD=""
  if [ "$killed" -eq 1 ]; then
    RUN_RC=$BOOKED_KILLED_RC
    booked_over_limit
  fi
}

booked_end() {  # the request this shim holds is over: the gate records it with the run's code
  [ "$BOOKED_OWN" -eq 1 ] || return 0
  BOOKED_OWN=0
  gate_end "$BOOKED_ID" "$RUN_RC" >/dev/null
}

booked_on_signal() {  # <signal number>
  local i=0
  if [ -n "$CHILD" ]; then
    kill -"$1" -- "-$CHILD" 2>/dev/null
    while [ "$i" -lt 20 ] && kill -0 "$CHILD" 2>/dev/null; do i=$((i + 1)); sleep 0.1; done
    booked_kill_tree "$CHILD"
  fi
  CHILD=""
  RUN_RC=$((128 + $1))
  booked_end
  booked_stamp "$RUN_RC"
  exit "$RUN_RC"
}
trap 'booked_on_signal 1' HUP
trap 'booked_on_signal 2' INT
trap 'booked_on_signal 3' QUIT
trap 'booked_on_signal 15' TERM
trap 'rm -f ${GATE_ASK_FILE:+"$GATE_ASK_FILE"} ${BOOKED_NOTE:+"$BOOKED_NOTE"} ${BOOKED_PROG_TMP:+"$BOOKED_PROG_TMP"}' EXIT

# booked_req_field <id> <field> — the request's last <field>= line.
booked_req_field() {
  sed -n "s/^$2=//p" "$(gate_dir)/requests/$1" 2>/dev/null | tail -n 1
}

booked_not_admitted() {  # the gate did not admit the command within the call's limit; nothing ran
  printf 'booked: the gate did not admit this command within %ss; request %s keeps its turn — run again: %s\n' \
    "$BOOKED_WITHIN" "${BOOKED_ID:-?}" "$cmd" >&2
  booked_stamp "$BOOKED_WAITED_RC"
  booked_not_run_end
}

# booked_not_run_end — the end of a run that never ran, its records written with 75: the detached
# side exits 75 for its caller to map; anywhere else the caller's note gets a line and the exit is 0.
booked_not_run_end() {
  [ -z "$run_log" ] || exit "$BOOKED_WAITED_RC"
  [ -z "$BOOKED_OUTER_NOTE" ] || printf 'booked.sh: not admitted: %s\n' "$(booked_one_line "$cmd" 120)" >> "$BOOKED_OUTER_NOTE" 2>/dev/null
  exit 0
}

# booked_cd_dir — where the command's first suite segment runs (lib/placement.sh `cmd_place`), or nothing.
booked_cd_dir() {
  local d
  [ -r "$BOOKED_SELF_DIR/lib/placement.sh" ] || return 0
  # shellcheck source=/dev/null
  . "$BOOKED_SELF_DIR/lib/placement.sh" 2>/dev/null || return 0
  d="$(cmd_place "$cmd" "$PWD" suite 2>/dev/null)" || return 0
  printf '%s' "$d"
}
BOOKED_ASK_DIR="$stamp_dir"
[ -n "$BOOKED_ASK_DIR" ] || BOOKED_ASK_DIR="$(booked_cd_dir)"

# booked_ask <work> — asks in this shell, never in `$( )`, so a signal reaches the trap. Sets
# BOOKED_ID and BOOKED_OWN; exits on a wait that ran out.
booked_ask() {
  local rc here="$PWD" moved=0
  if [ -n "$BOOKED_ASK_DIR" ] && cd "$BOOKED_ASK_DIR" 2>/dev/null; then moved=1; fi
  gate_ask_here booked-id "$1" "$BOOKED_KEY" ${BOOKED_WITHIN:+--within "$BOOKED_WITHIN"} ${cls:+--class "$cls"}; rc=$?
  BOOKED_ID="$GATE_ASK_ID"
  [ "$moved" -eq 0 ] || cd "$here" 2>/dev/null
  case "$rc" in
    0)
      case "$(booked_req_field "$BOOKED_ID" holder)" in
        "$$:"*) BOOKED_OWN=1 ;;
        *) BOOKED_OWN=0 ;;
      esac
      export BIONIC_GATE_ADMIT="$BOOKED_ID" ;;
    75) booked_not_admitted ;;
    *)
      BOOKED_ID=""
      printf 'booked: cannot write the gate'\''s store %s — this command runs unadmitted, beside whatever else runs; fix: make it writable, or point BIONIC_GATE_DIR at a directory you can write\n' \
        "$(gate_dir)" >&2 ;;
  esac
}

# booked_project_root — the checkout git's common dir belongs to: a row tree's is the main checkout.
booked_project_root() {
  local d="${BOOKED_ASK_DIR:-.}" c
  c="$(_gate_common_dir "$d")" || return 0
  case "$c" in
    */.git) printf '%s' "${c%/.git}" ;;
    *) git -C "$d" rev-parse --show-toplevel 2>/dev/null ;;
  esac
}

booked_runs_dir() {  # where a detached run's log goes
  local r
  r="$(booked_project_root)"
  if [ -n "$r" ] && [ -d "$r/.bionic" ]; then
    printf '%s/.bionic/tmp/runs' "$r"
  else
    printf '%s/bionic-runs' "${TMPDIR:-/tmp}"
  fi
}

booked_run_id() {  # <agent>-<suites>, one plain word
  local s="${suites:-cmd}" w
  s="${s//,/+}"; s="${s//\?/_}"
  w="${agent:-main}-$s"
  w="${w//[!A-Za-z0-9._+-]/_}"
  printf '%s' "${w:0:120}"
}

# booked_claim_log <dir> <id> — sets BOOKED_CLAIM to a new <id>.log or <id>-<n>.log (noclobber); rc 1 when none.
BOOKED_CLAIM=""
booked_claim_log() {
  local n=1 p
  while [ "$n" -le 999 ]; do
    if [ "$n" -eq 1 ]; then p="$1/$2.log"; else p="$1/$2-$n.log"; fi
    if ( set -C; : > "$p" ) 2>/dev/null; then BOOKED_CLAIM="$p"; return 0; fi
    [ -e "$p" ] || return 1
    n=$((n + 1))
  done
  return 1
}

# booked_rc_of <log> — the run's code from `<log>.rc`; rc 1 while there is none. Never the log's
# last line: a command's own output may end `rc=<n>`.
booked_rc_of() {
  local l=""
  { read -r l < "$1.rc"; } 2>/dev/null
  case "$l" in ''|*[!0-9]*) return 1 ;; esac
  printf '%s' "$l"
}

booked_key() {  # the attach's comparison: this caller's tree and its command
  printf '%s\n%s' "$(pwd -P)" "$cmd"
}

# booked_find_live <dir> <id> — sets BOOKED_CLAIM and BOOKED_LIVE_PID to the newest attempt of <id>
# whose pid is alive and its own, with no `<log>.rc` and this caller's key; rc 1 when none is.
BOOKED_LIVE_PID=""
booked_find_live() {
  local n=1 p pid key found="" fpid=""
  key="$(booked_key)"
  while [ "$n" -le 999 ]; do
    if [ "$n" -eq 1 ]; then p="$1/$2.log"; else p="$1/$2-$n.log"; fi
    [ -e "$p" ] || break
    pid=""; { read -r pid < "$p.pid"; } 2>/dev/null
    if [ -n "$pid" ] && ! booked_rc_of "$p" >/dev/null && alive_shim "$pid" "$p" \
       && [ "$(cat "$p.key" 2>/dev/null)" = "$key" ]; then
      found="$p"; fpid="$pid"
    fi
    n=$((n + 1))
  done
  [ -n "$found" ] || return 1
  BOOKED_CLAIM="$found"; BOOKED_LIVE_PID="$fpid"
}

booked_mtime_utc() {  # <file> — its last write, UTC ISO-8601
  local m
  m="$(file_mtime "$1")" || { printf 'unknown'; return 0; }
  epoch_iso "$m" || printf 'unknown'
}

# booked_follow <log> <pid> — copies the log's new whole lines and progress, then exits with the
# code in `<log>.rc`, or 70 when the pid is dead with no end written.
booked_follow() {
  local log="$1" pid="$2" poll="${BIONIC_RUN_POLL:-1}" done_n=0 total rc prog last_prog="" id dead=0
  case "$poll" in ''|*[!0-9.]*|.|*.*.*) poll=1 ;; esac
  id="${log##*/}"; id="${id%.log}"
  while :; do
    rc="$(booked_rc_of "$log")" && {
      total="$(wc -l < "$log" | tr -d ' ')"
      [ "$((total - 1))" -le "$done_n" ] || sed -n "$((done_n + 1)),$((total - 1))p" "$log"
      [ "$rc" != "$BOOKED_WAITED_RC" ] || booked_not_run_end
      booked_exit "$rc"
    }
    total="$(wc -l < "$log" 2>/dev/null | tr -d ' ')"
    case "$total" in ''|*[!0-9]*) total=$done_n ;; esac
    # A last line `rc=<n>` is held back: it may be the shim's own rc line, which is never copied.
    if [ "$total" -gt "$done_n" ]; then
      prog="$(sed -n "${total}p" "$log")"
      case "$prog" in rc=[0-9]*) case "${prog#rc=}" in *[!0-9]*) : ;; *) total=$((total - 1)) ;; esac ;; esac
    fi
    if [ "$total" -gt "$done_n" ]; then sed -n "$((done_n + 1)),${total}p" "$log"; done_n=$total; fi
    prog="$(tail -n 1 "$log.progress.tsv" 2>/dev/null)"
    if [ -n "$prog" ] && [ "$prog" != "$last_prog" ]; then
      printf 'booked: progress %s\n' "${prog//$'\t'/ }" >&2
      last_prog="$prog"
    fi
    if [ "$dead" -eq 1 ]; then
      total="$(wc -l < "$log" 2>/dev/null | tr -d ' ')"
      case "$total" in ''|*[!0-9]*) total=$done_n ;; esac
      [ "$total" -le "$done_n" ] || sed -n "$((done_n + 1)),${total}p" "$log"
      printf 'booked: LOST run=%s last-written=%s\n' "$id" "$(booked_mtime_utc "$log")" >&2
      exit 70
    fi
    alive_shim "$pid" "$log" || { dead=1; continue; }
    sleep "$poll"
  done
}

booked_detach() {  # the caller's whole part: attach or claim and start, report, then wait
  local runs child pid id
  trap - HUP INT QUIT TERM
  if ! detach_able; then
    printf 'booked: --detach needs perl (POSIX::setsid) and none is on PATH — the run was not started\n' >&2
    exit 71
  fi
  runs="$(booked_runs_dir)"
  mkdir -p "$runs" 2>/dev/null
  if booked_find_live "$runs" "$(booked_run_id)"; then
    id="${BOOKED_CLAIM##*/}"; id="${id%.log}"
    printf 'booked: attached pid=%s log=%s run=%s\n' "$BOOKED_LIVE_PID" "$BOOKED_CLAIM" "$id"
    [ "$no_wait" -eq 0 ] || exit 0
    booked_follow "$BOOKED_CLAIM" "$BOOKED_LIVE_PID"
  fi
  if ! booked_claim_log "$runs" "$(booked_run_id)"; then
    printf 'booked: cannot claim a run log under %s — the run was not started\n' "$runs" >&2
    exit 71
  fi
  booked_key > "$BOOKED_CLAIM.key" 2>/dev/null
  # The detached side: this shim again, with the claimed log and every option but --max-wait.
  child=(bash "$BOOKED_SELF_DIR/booked.sh" --run-log "$BOOKED_CLAIM")
  [ -z "$agent" ] || child+=(--agent "$agent")
  [ -z "$kill_after" ] || child+=(--kill-after "$kill_after")
  [ -z "$run_shell" ] || child+=(--shell "$run_shell")
  [ -z "$stamp_dir" ] || child+=(--stamp-dir "$stamp_dir")
  [ -z "$suites" ] || child+=(--suites "$suites")
  [ -z "$cls" ] || child+=(--class "$cls")
  [ "$runner" -eq 0 ] || child+=(--runner)
  [ "$unplaced" -eq 0 ] || child+=(--unplaced)
  child+=(-- "$cmd")
  detach_start "$BOOKED_CLAIM" "${child[@]}"; pid="$DETACH_PID"
  if [ -z "$pid" ] || { ! kill -0 "$pid" 2>/dev/null && ! booked_rc_of "$BOOKED_CLAIM" >/dev/null; }; then
    printf 'booked: the detached run did not start (pid %s) — see %s\n' "${pid:-none}" "$BOOKED_CLAIM" >&2
    exit 71
  fi
  id="${BOOKED_CLAIM##*/}"; id="${id%.log}"
  printf 'booked: started pid=%s log=%s run=%s\n' "$pid" "$BOOKED_CLAIM" "$id"
  [ "$no_wait" -eq 0 ] || exit 0
  booked_follow "$BOOKED_CLAIM" "$pid"
}

BOOKED_ROSTER=""
booked_run_open() {  # at the start of the tail, in the detached side
  local r sid="${CLAUDE_CODE_SESSION_ID:-}"
  export BIONIC_TEST_PROGRESS="$run_log.progress.tsv"
  export BIONIC_GATE_RUN="$$:$run_log"
  : >> "$BIONIC_TEST_PROGRESS" 2>/dev/null
  # The exit trap writes the rc line on every exit.
  trap 'booked_run_close $?' EXIT
  [ -n "$agent" ] || return 0
  case "$sid" in ''|*[!A-Za-z0-9_-]*) return 0 ;; esac
  r="$(booked_project_root)"
  [ -n "$r" ] || return 0
  # shellcheck disable=SC1091
  . "$BOOKED_SELF_DIR/lib/roster.sh" 2>/dev/null || { BOOKED_ROSTER=""; return 0; }
  BOOKED_ROSTER="$(roster_path "$r" "$sid")"
  if [ ! -f "$BOOKED_ROSTER" ] || [ -L "$BOOKED_ROSTER" ]; then BOOKED_ROSTER=""; return 0; fi
  roster_mark_run "$BOOKED_ROSTER" "$agent" "$run_log" "run_pid=$$" "run_head=$stamp_head" \
    "run_cmd=$(booked_one_line "$cmd" 120)" "run_started_at=$(iso_now)" || BOOKED_ROSTER=""
}

# booked_run_line <rc> — after the log's rc line and before `<log>.rc`, one line in the run log of
# the plan this session is bound to, which lib/proof.sh reads:
#   run/v1|ev=run|log=<the log from the project root>|head=<40-hex>|dirty=<n>|rc=<n>|sha256=<log hash>|starter=<who>[|card=<before-card name>][|agent=][|asked=[|admitted=]|ended=]|at=<ISO>
# starter is the command's own `--starter orchestrator|person`, else orchestrator. The times are
# BIONIC_GATE_RUN's at the gate, and the close. No head, session or bound plan: nothing is written.
booked_starter() {  # -> the run line's starter
  local v=" $cmd "
  case "$v" in *" --starter "*) v="${v#* --starter }"; v="${v%%[!a-z]*}" ;; *) v="" ;; esac
  case "$v" in orchestrator|person) printf '%s' "$v" ;; *) printf 'orchestrator' ;; esac
}

booked_run_line() {
  local r sid="${CLAUDE_CODE_SESSION_ID:-}" plan sha n card="" t=()
  case "$stamp_head" in ''|*[!0-9a-f]*) return 0 ;; esac
  [ "${#stamp_head}" -eq 40 ] || return 0
  case "$sid" in ''|*[!A-Za-z0-9_-]*) return 0 ;; esac
  r="$(booked_project_root)"
  [ -n "$r" ] && [ -f "$run_log" ] || return 0
  bionic_need run.sh session_plan && bionic_need line.sh line_event && bionic_need detect.sh _detect_sha256 || return 0
  plan="$(session_plan "$r" "$sid" 2>/dev/null)" || return 0
  [ -n "$plan" ] && [ -f "$plan" ] || return 0
  sha="$(_detect_sha256 "$run_log")" || return 0
  for n in $(bionic_need plan-read.sh plan_before_card && plan_before_card "$plan" 2>/dev/null); do
    case "${run_log%.log}" in *-"$n"|*-"$n"-[0-9]*) card="card=$n"; break ;; esac; done
  [ -z "${BIONIC_GATE_RUN:-}" ] || read -r -a t <<< "$(gate_run_times "$BIONIC_GATE_RUN") ended=$(_res_now)"
  [ "${#t[@]}" -gt 1 ] || t=()
  line_run_event "$(line_log "$plan")" "log=${run_log#"$r"/}" "head=$stamp_head" "dirty=${stamp_dirty:-0}" "rc=$1" "sha256=$sha" \
    "starter=$(booked_starter)" ${card:+"$card"} ${agent:+"agent=$BIONIC_GATE_AGENT"} ${t[@]+"${t[@]}"} 2>/dev/null
  return 0
}

booked_run_close() {  # <rc> — the exit trap of the detached side
  rm -f ${GATE_ASK_FILE:+"$GATE_ASK_FILE"} ${BOOKED_NOTE:+"$BOOKED_NOTE"}
  if [ -n "$BOOKED_ROSTER" ]; then
    roster_mark_run "$BOOKED_ROSTER" "$agent" "$run_log" "run_rc=$1" \
      "run_ended_at=$(iso_now)" 2>/dev/null
  fi
  [ -z "$(tail -c 1 "$run_log" 2>/dev/null)" ] || printf '\n' >> "$run_log"
  printf 'rc=%s\n' "$1" >> "$run_log"
  booked_run_line "$1"
  # `<log>.rc` last, and by nothing else: the end a waiter reads.
  printf '%s\n' "$1" > "$run_log.rc"
}

# booked_nudge -> the --allowed line, on stderr from the caller; each call waits its own turn at the gate.
booked_nudge() {
  local l s
  [ "$runner" -eq 1 ] && [ -n "$stamp_file" ] && [ -f "$stamp_file" ] || return 0
  case "$allowed" in *,*) : ;; *) return 0 ;; esac
  case "$suites" in ''|*,*|*'?'*|run.sh) return 0 ;; esac
  while IFS= read -r l; do
    case "$l" in *'|suites='*) s="${l#*|suites=}"; s="${s%%|*}" ;; *) continue ;; esac
    case "$s" in "$suites"|*,*) continue ;; esac
    case ",$allowed," in
      *",$s,"*) printf 'bionic: put several suites in one call: tests/run.sh --only %s\n' "${allowed//,/ }" >&2; return 0 ;;
    esac
  done < "$stamp_file"
}
[ -n "$run_log" ] || booked_nudge

# The caller's note gets the not-admitted line; a detached side's caller tells it instead.
BOOKED_OUTER_NOTE="${BIONIC_NOT_ADMITTED:-}"; [ -z "$run_log" ] || BOOKED_OUTER_NOTE=""
[ "$detach" -eq 0 ] || [ -n "$run_log" ] || booked_detach
BOOKED_NOTE="$(mktemp "${TMPDIR:-/tmp}/booked-note.XXXXXX" 2>/dev/null)" || BOOKED_NOTE=""
if [ -n "$BOOKED_NOTE" ]; then export BIONIC_NOT_ADMITTED="$BOOKED_NOTE"; else unset BIONIC_NOT_ADMITTED; fi
BOOKED_NOT_RUN=0
[ -z "$run_log" ] || booked_run_open
BOOKED_PROG_TMP=""; BOOKED_PROG_AT=0
if [ -n "$run_log" ]; then :
elif [ -n "${BIONIC_TEST_PROGRESS:-}" ]; then
  BOOKED_PROG_AT="$(wc -c < "$BIONIC_TEST_PROGRESS" 2>/dev/null | tr -d ' ')"
  case "$BOOKED_PROG_AT" in ''|*[!0-9]*) BOOKED_PROG_AT=0 ;; esac
elif BOOKED_PROG_TMP="$(mktemp "${TMPDIR:-/tmp}/booked-progress.XXXXXX" 2>/dev/null)"; then
  export BIONIC_TEST_PROGRESS="$BOOKED_PROG_TMP"
else
  BOOKED_PROG_TMP=""
fi
BOOKED_PROG="${BIONIC_TEST_PROGRESS:-}"

# booked_suite_rc — a 0 over a suite that exited otherwise: RUN_RC becomes the first such suite's exit. A suite the
# runner's note names as not admitted is skipped: its line holds the suite's own exit, but the runner judged it never
# run, so it is no failure and the note makes the run 75.
booked_suite_rc() {
  local rc
  [ "$RUN_RC" -eq 0 ] && [ -n "$BOOKED_PROG" ] && [ -s "$BOOKED_PROG" ] || return 0
  rc="$(tail -c +"$((BOOKED_PROG_AT + 1))" "$BOOKED_PROG" 2>/dev/null \
    | awk -F'\t' -v note="$BOOKED_NOTE" '
        BEGIN {
          if (note != "") while ((getline l < note) > 0)
            if (sub(/^tests\/run\.sh: not admitted: /, "", l)) { n = split(l, w, " "); for (i = 1; i <= n; i++) skip[w[i]] = 1 }
        }
        $3 ~ /^[0-9]+$/ && $3 + 0 != 0 && !($2 in skip) { print $3 + 0; exit }')"
  [ -z "$rc" ] || RUN_RC="$rc"
}
BOOKED_T0=$SECONDS
BOOKED_WITHIN="$kill_after"
if [ -n "$max_wait" ] && { [ -z "$BOOKED_WITHIN" ] || [ "$max_wait" -lt "$BOOKED_WITHIN" ]; }; then
  BOOKED_WITHIN="$max_wait"
fi
case "${BIONIC_SETTLE_MAX_WAIT:-}" in ''|*[!0-9]*) BOOKED_ASK_MAX=1200 ;; *) BOOKED_ASK_MAX=$BIONIC_SETTLE_MAX_WAIT ;; esac
[ -z "$run_log" ] || [ -n "$BOOKED_WITHIN" ] || BOOKED_WITHIN="$BOOKED_ASK_MAX"
case "$suites" in
  ''|*,*|*'?'*) bionic_need line.sh line_cmd_key || exit 2; BOOKED_KEY="$(line_cmd_key "$cmd")" ;;
  *) BOOKED_KEY="${suites//[!A-Za-z0-9._+-]/?}" ;;
esac
BOOKED_SAMPLE_TICKS="$(awk -v p="${BIONIC_GATE_POLL:-2}" 'BEGIN { t = int(p / 0.2 + 0.5); print (t >= 1 ? t : 1) }' 2>/dev/null)"
case "$BOOKED_SAMPLE_TICKS" in ''|*[!0-9]*|0) BOOKED_SAMPLE_TICKS=10 ;; esac

if [ "$suites" != run.sh ] && [ "$runner" -eq 0 ]; then
  booked_ask work
fi
booked_run
booked_suite_rc
if [ "$RUN_RC" -eq 0 ] && [ -n "$BOOKED_NOTE" ] && [ -s "$BOOKED_NOTE" ]; then RUN_RC=$BOOKED_WAITED_RC; BOOKED_NOT_RUN=1; fi
booked_end

booked_stamp "$RUN_RC"
[ "$BOOKED_NOT_RUN" -eq 0 ] || booked_not_run_end
booked_exit "$RUN_RC"
