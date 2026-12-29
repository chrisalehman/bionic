#!/usr/bin/env bash
# tests/run.sh — one-command test runner for bionic.
# `bash tests/run.sh`. Every gating suite is hermetic and runs on every invocation: every `tests/*.test.sh`, sorted, read at run time. There is no skip list: a skip is green over nothing.
# Safe to run at once: every suite writes only under its own `mktemp -d`, and the one place many read concurrently (this checkout, via tests/lib/resolve-roots.sh) has no writer. A suite that writes outside it breaks this.
# The width is bounded because seven full suites at once took free memory to ~188 MB and the kernel SIGKILLed a suite.
# A signal death is not a failed assertion: a kill reported as a plain ✗ FAIL sends the reader hunting a defect that is not there, so a suite that dies by signal names the signal (it still fails the run).
set -uo pipefail
# The launcher resets HUP, INT and QUIT: a shell started with a signal ignored (nohup, backgrounded) can neither trap it nor be ended by it, every process below inherits that, and bash cannot un-ignore it; perl can. So the runner execs itself once through perl; the sentinel marks the second pass and is unset at once. No perl: the run goes on as started.
if [ -z "${_BIONIC_RUN_SIGDFL:-}" ] && command -v perl >/dev/null 2>&1; then
  _BIONIC_RUN_SIGDFL=1 exec perl -e '$SIG{$_} = "DEFAULT" for qw(HUP INT QUIT); exec { $ARGV[0] } @ARGV; exit($!{ENOENT} ? 127 : 126)' -- "$BASH" "${BASH_SOURCE[0]}" "$@"
fi
unset _BIONIC_RUN_SIGDFL
SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
REPO="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO"
# No git maintenance or gc in a suite's repository: a detached repack races a copy.
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=maintenance.auto GIT_CONFIG_VALUE_0=false GIT_CONFIG_KEY_1=gc.auto GIT_CONFIG_VALUE_1=0
# A test file reaches no host: git moves local repositories only, no host token is inherited, and a refusing gh sits behind the pin (a stand-in a test puts ahead on its PATH wins).
export GIT_ALLOW_PROTOCOL=file
unset GH_TOKEN GITHUB_TOKEN GH_ENTERPRISE_TOKEN

# THE GATE. Every suite asks the machine's one gate (lib/gate.sh) for itself, as work, and the runner holds nothing. The follower (lib/follow.sh) asks once for its whole run, alone on the machine, and starts this runner under that admission: each suite then finds it and files no request. A tree without the library runs its suites without asking; a store that cannot be written runs them unadmitted, the gate's line saying so.
# The word BIONIC_TEST_FOLLOW marks this file as the tool's own runner: lib/line.sh reads it to know the runner's grammar and its door.
_GATE_LOADED=""; _GATE_ID=""; _GATE_OWN=0
_gate_load() {
  if [ -z "$_GATE_LOADED" ]; then
    _GATE_LOADED=no
    if [ -r "$REPO/payload/scripts/lib/gate.sh" ]; then
      # shellcheck source=/dev/null
      . "$REPO/payload/scripts/lib/gate.sh" && declare -F gate_ask_here >/dev/null 2>&1 && _GATE_LOADED=yes
    fi
  fi
  [ "$_GATE_LOADED" = yes ]
}
# _gate_ask_for <work|whole> <suite label> — asks and waits until admitted; sets _GATE_ID (empty when nothing was asked) and _GATE_OWN (1 when this shell holds the request, 0 when it believed an ancestor's admission). It asks in this shell (`gate_ask_here`) because the gate's cpu0= baseline and gate_end read this shell's `times`; end the request from the same shell.
# rc 75: the gate refused it, an admission carried and not confirmed (lib/gate.sh THE ADMISSION CARRIED): the suite is not started and _GATE_REFUSAL holds the gate's line. Any other failure to ask runs unadmitted.
_GATE_REFUSAL=""
_gate_ask_for() {
  local _rc
  _GATE_ID=""; _GATE_OWN=0; _GATE_REFUSAL=""
  _gate_load || return 0
  gate_ask_here gate-id "$1" "$2"; _rc=$?
  _GATE_ID="$GATE_ASK_ID"
  if [ "$_rc" -eq 75 ]; then
    _GATE_ID=""
    _GATE_REFUSAL="$(gate_refusal "$1" "$2")"
    [ -n "$_GATE_REFUSAL" ] || _GATE_REFUSAL="bionic: $2 refused at the gate (75); nothing ran"
    return 75
  fi
  [ "$_rc" -eq 0 ] || { _GATE_ID=""; return 0; }
  case "$(sed -n 's/^holder=//p' "$(gate_dir)/requests/$_GATE_ID" 2>/dev/null | tail -n 1)" in
    "$$:"*) _GATE_OWN=1 ;;
  esac
  return 0
}
_SUITE_LOADED=""
_suite_load() {
  if [ -z "$_SUITE_LOADED" ]; then
    _SUITE_LOADED=no
    if [ -r "$REPO/payload/scripts/lib/suite.sh" ]; then
      # shellcheck source=/dev/null
      . "$REPO/payload/scripts/lib/suite.sh" && declare -F bionic_suite_exec >/dev/null 2>&1 && _SUITE_LOADED=yes
    fi
  fi
  [ "$_SUITE_LOADED" = yes ]
}
# _scrub_env sets _SCRUB_ENV: `env`, a `-u` per name lib/suite.sh's list drops; a tree without it scrubs nothing.
_SCRUB_ENV=()
_scrub_env() {
  local _n
  _SCRUB_ENV=(env)
  _suite_load || return 0
  for _n in $(detach_scrub_names "$BIONIC_SUITE_SCRUB"); do _SCRUB_ENV+=(-u "$_n"); done
}
_gate_end_for() {
  [ "$_GATE_OWN" -eq 1 ] || return 0
  _GATE_OWN=0
  gate_end "$_GATE_ID" "$1" >/dev/null
}

# `run.sh --one <label>` is what xargs forks per queued suite: it captures output to <label>.out and leaves the status in <label>.rc and the seconds in <label>.sec. It always exits 0: xargs abandons a queue when a child exits nonzero.
if [ "${1:-}" = "--one" ]; then
  _one_label="${2:?run.sh --one needs a suite label}"
  _one_queue="${BIONIC_TEST_QUEUE:?run.sh --one is an internal mode}"
  _one_work="${BIONIC_TEST_WORK:?run.sh --one is an internal mode}"
  _one_cmd="$(awk -F'\t' -v l="$_one_label" '$1 == l { print $2; exit }' "$_one_queue")"
  if ! _gate_ask_for work "$_one_label"; then
    printf '%s\n' "$_GATE_REFUSAL" | tee "$_one_work/${_one_label}.gate" >"$_one_work/${_one_label}.out"
    printf '75\n' >"$_one_work/${_one_label}.rc"
    printf '%s\n' "$_one_label" >>"$_one_work/landed"
    exit 0
  fi
  _one_start="$(date +%s)"
  # The worker keeps BIONIC_GATE_DIR for its own ask and end; the suite runs without it and lib/suite.sh's list, so it reads neither the run's store, the hook's project, a command's hold nor the watch's. A suite that wants one sets it; --serial too.
  # With the plugin library present the suite runs through lib/suite.sh `bionic_suite_exec`, the one way a landing starts a suite too; the queued string is a roster line's own words, `bash tests/<name>`.
  _one_suite="${_one_cmd#bash }"
  if [ "$_one_suite" != "$_one_cmd" ] && [ -n "$_one_suite" ] && [ "${_one_suite#* }" = "$_one_suite" ] && _suite_load; then
    bionic_suite_exec ${_GATE_ID:+--admit "$_GATE_ID"} "$REPO" "$_one_suite" >"$_one_work/${_one_label}.out" 2>&1
  else
    [ -z "$_GATE_ID" ] || export BIONIC_GATE_ADMIT="$_GATE_ID"
    # shellcheck disable=SC2086
    _scrub_env
    "${_SCRUB_ENV[@]}" $_one_cmd >"$_one_work/${_one_label}.out" 2>&1
  fi
  _one_rc=$?
  _gate_end_for "$_one_rc"
  printf '%s\n' "$_one_rc" >"$_one_work/${_one_label}.rc"
  printf '%s\n' "$_one_label" >>"$_one_work/landed"
  # The progress line, where the verdict first exists: a suite whose worker dies before it has no line. One short printf on purpose: up to $JOBS workers append at once, and one short write to an O_APPEND file does not interleave.
  [ -n "${_BIONIC_TEST_PROGRESS_FILE:-}" ] && \
    printf '%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$_one_label" "$_one_rc" \
      >>"$_BIONIC_TEST_PROGRESS_FILE"
  printf '%s\n' "$(( $(date +%s) - _one_start ))" >"$_one_work/${_one_label}.sec"
  exit 0
fi

# The progress knob is opt-in because a gating run's output must not change for someone watching it. The public name is traded for a private one: four suites drive a nested `bash tests/run.sh` over a scratch tree, whose fixture labels would land in the file a human watches. Read once here, in the parent: a nested run finds no public knob and clears the private name it inherited, which is why this sits below the `--one` branch.
if [ -n "${BIONIC_TEST_PROGRESS:-}" ]; then
  export _BIONIC_TEST_PROGRESS_FILE="$BIONIC_TEST_PROGRESS"
else
  unset _BIONIC_TEST_PROGRESS_FILE
fi
unset BIONIC_TEST_PROGRESS

# The not-admitted note: a run the gate did not admit ran nothing and exits 0; a caller that must tell it from green (the shim, the poker's regression verb) names a file in BIONIC_NOT_ADMITTED and the runner appends one line, and one more for each file not measured. Read once and unset, as the progress knob is.
_NOT_ADMITTED_NOTE="${BIONIC_NOT_ADMITTED:-}"
unset BIONIC_NOT_ADMITTED
_not_admitted() {
  [ -z "$_NOT_ADMITTED_NOTE" ] || printf 'tests/run.sh: not admitted: %s\n' "$1" >>"$_NOT_ADMITTED_NOTE" 2>/dev/null
  return 0
}

# The timing knob, same trade: a nested run would write fixture labels into the real run's file. Only this process writes a timing row (the default mode from the workers' .sec files), so the private name is an unexported shell variable.
_TEST_TIMING_FILE="${BIONIC_TEST_TIMING:-}"

_RUN_T0="$(date +%s)"
unset BIONIC_TEST_TIMING

# THE DOOR: `--only <suite>[ <suite>…]`. A dispatched agent runs a suite through this runner, never by `bash tests/<suite>.test.sh` (the Bash wall refuses it), so it gets a full run's world: the interpreter pin, the roster and adoption walls and one gate ask per suite. Names are file names, in roster order; a name the roster does not hold, or a path, refuses the whole call before anything runs, because a skipped name would read as that suite's proof.
SERIAL=0
DRY_RUN=0
TIMED=0
ONLY=0; _only_names=(); _pairs=()
WRITE_TIMING=0
_usage="usage: bash tests/run.sh [--serial] [--dry-run] [--write-timing] [--timed [--pairs <commit> <limit>…] | --only <suite> [<suite>…]]"
while [ $# -gt 0 ]; do
  case "$1" in
    --serial) SERIAL=1 ;;
    --dry-run) DRY_RUN=1 ;;
    --write-timing) WRITE_TIMING=1 ;;
    --timed) TIMED=1 ;;
    --pairs)
      _pairs=("$1")
      while [ $# -gt 1 ]; do case "$2" in -*) break ;; esac; _pairs+=("$2"); shift; done ;;
    --only)
      ONLY=1
      while [ $# -gt 1 ]; do
        case "$2" in -*) break ;; esac
        _only_names+=("$2"); shift
      done
      if [ "${#_only_names[@]}" -eq 0 ]; then
        echo "tests/run.sh: --only needs at least one suite file name" >&2
        echo "$_usage" >&2
        exit 2
      fi
      ;;
    -h|--help)
      echo "$_usage"
      echo "  --serial            one suite at a time, in roster order"
      echo "  --dry-run           print the job width and the run order (tests/timing.tsv); run nothing"
      echo "  --write-timing      after a full run, rewrite tests/timing.tsv from the seconds it measured"
      echo "                      (off by default: the run leaves the tree clean; refused with --only or --dry-run)"
      echo "  --only <suite>…     run only the named suites (file names, e.g. a.test.sh)"
      echo "  --timed             run only the files whose header says timed, one at a time, each alone at the gate"
      echo "  --pairs <commit> <limit>…  with --timed: only these limits, each read in turn on <commit> and on this version"
      echo "  BIONIC_TEST_JOBS_CEILING  a cap under the width the pressure rung reads against"
      echo "                            (the width: the gate's share of the cores, gate_width; memory alone cuts it)"
      echo "  BIONIC_TEST_TIMING  a file to append <label>TAB<seconds> to"
      echo "  BIONIC_TEST_PROGRESS  a file to append to, one <UTC>TAB<label>TAB<rc>"
      echo "                        line per suite as it lands"
      echo "  BIONIC_NOT_ADMITTED   a file to append one line to when the gate admitted"
      echo "                        nothing (the run exits 0 then, having run nothing), or no"
      echo "                        file it ran has a result, a timed one not being measured"
      exit 0
      ;;
    *)
      echo "tests/run.sh: unknown option: $1" >&2
      echo "$_usage" >&2
      exit 2
      ;;
  esac
  shift
done

if [ "$WRITE_TIMING" -eq 1 ] && { [ "$ONLY" -eq 1 ] || [ "$DRY_RUN" -eq 1 ]; }; then
  echo "tests/run.sh: --write-timing needs a full run; it is refused with --only and with --dry-run" >&2
  exit 2
fi
if [ "$TIMED" -eq 1 ] && { [ "$ONLY" -eq 1 ] || [ "$WRITE_TIMING" -eq 1 ]; }; then
  echo "tests/run.sh: --timed runs every timed file and only those; it is refused with --only and with --write-timing" >&2
  echo "$_usage" >&2
  exit 2
fi
if [ "${#_pairs[@]}" -gt 0 ] && { [ "$TIMED" -eq 0 ] || [ "${#_pairs[@]}" -lt 3 ]; }; then
  echo "tests/run.sh: --pairs needs --timed, a commit and a limit by its key, as a timed run's \`timed:\` line names it; nothing was run." >&2
  echo "$_usage" >&2
  exit 2
fi
# A timed run inside another test run is never alone: the run above it is its neighbour, and a copy of this tree that a suite starts would start the copy's timed files again, without end. Every process below a runner inherits its BIONIC_TEST_WORK, so its presence says a runner is above this one.
if [ "$TIMED" -eq 1 ] && [ "$DRY_RUN" -eq 0 ] && [ -n "${BIONIC_TEST_WORK:-}" ]; then
  echo "tests/run.sh: --timed is refused inside another test run (BIONIC_TEST_WORK is set): a timed file runs alone or not at all. Nothing was run." >&2
  exit 2
fi

# THE USER'S ORDER: while it stands (lib/gate.sh `gate_order`), no suite starts, in any mode and whoever runs this; the refusal prints the user's words and only the user lifts it. A dry run starts nothing and is not refused.
if [ "$DRY_RUN" -eq 0 ] && _gate_load && declare -F gate_order >/dev/null 2>&1 && _order="$(gate_order "$REPO")"; then
  _order_words="${_order#*\"}"; _order_words="${_order_words%\"}"
  _order_at="${_order#given }"; _order_at="${_order_at%% *}"
  echo "tests/run.sh: refused — the user's order stands: \"${_order_words}\" (given ${_order_at}). Nothing was run."
  echo "tests/run.sh: only the user lifts it, in their own words; ask the user."
  exit 1
fi
# A SETTLED HEAD (lib/gate.sh `gate_settled`): in the working checkout a run nothing owes is the person's to ask for.
if [ "$DRY_RUN" -eq 0 ] && declare -F gate_settled >/dev/null 2>&1 && _settled="$(gate_settled "$REPO")"; then
  echo "tests/run.sh: refused — the proof of ${_settled:0:8} is settled (${_settled#* }); a run nothing owes is the person's: session-poker.sh decisions put, by its parts."
  # The clause is lib/run.sh's one wording; where it does not load, the refusal leaves it out.
  _clause=""; if _gate_plan "$REPO" && [ -n "$_G_PLAN" ] && bionic_need run.sh plan_regression_clause; then _clause="$(plan_regression_clause "$(plan_regression_at "$_G_PLAN")" "$REPO")"; fi
  echo "tests/run.sh: owed, and run: the follower's whole run (session-poker.sh regression-run prints its state${_clause:+; $_clause}), any run in a row's own tree. Nothing was run."
  exit 1
fi

# One producer of "gating": the glob is expanded here and nowhere else, and every reader (the wall, the count, both schedulers, --dry-run) reads the positional parameters, because two producers is how a census disagrees with itself.
# Location is the declaration: there is no opt-out list, skip variable or retraction input (tests/lib/impact.sh globs the same directory and would have to learn it). Something meant to be run by hand belongs in `.bionic/tests/`.
# THE ROSTER WALL. `tests/*.test.sh` is a pattern, not a promise: a helper or half-written file would be launched as a suite and reported as a failure that is really a misplaced file. Each match is asked: is its name spelled in [A-Za-z0-9._-], is it a regular file, is its first line `#!/bin/bash` (ADR-001), does it source tests/lib/assert.sh. A failing match is refused: the run stops here, non-zero, naming the file, before any suite launches, because the roster itself cannot be trusted.
# No framework, no framework half: a tree with no framework can ask nothing about adopting it, so that half goes inert, announced on stderr (the runner-mechanics suites drive their scratch trees so); the shebang half still binds.
# An empty tests/ is refused, not run: it would print `Gating: 0 passed, 0 failed` and exit 0, a green verdict over nothing.
set -- "$REPO"/tests/*.test.sh
if [ "$#" -eq 1 ] && [ ! -e "$1" ]; then set --; fi
if [ "$#" -eq 0 ]; then
  echo "tests/run.sh: no suites under tests/ — the roster is that directory, and nothing in it matches tests/*.test.sh" >&2
  exit 2
fi

ROSTER_FRAMEWORK=yes
if [ ! -r "$REPO/tests/lib/assert.sh" ]; then
  ROSTER_FRAMEWORK=no
  echo "tests/run.sh: no framework at tests/lib/assert.sh — the roster wall's framework half is inert for this run" >&2
fi

_roster_refusals=""
for _roster_file in "$@"; do
  _roster_base="${_roster_file##*/}"
  # The name is asked first: the queue is `label<TAB>bash tests/<name>` and xargs splits on whitespace and honours quotes, so a name with a space or a quote would pass both shape halves and break the queue (default mode: every suite KILLED, `--serial`: green). The pattern opens with `(` because bash 3.2 mis-parses a `)` that closes a case pattern when this file is read inside a command substitution.
  case "$_roster_base" in
    (*[!A-Za-z0-9._-]*)
      _roster_refusals="${_roster_refusals}  tests/${_roster_base}: the file name is outside [A-Za-z0-9._-] — the queue and the parallel launcher both re-split it"$'\n'
      continue ;;
  esac
  # Then whether it is a file at all: `read` and `grep` follow a link, so the target's shebang would pass while the body that runs lives outside the tree, and a directory would be read before anyone asked.
  if [ ! -f "$_roster_file" ] || [ -L "$_roster_file" ]; then
    _roster_refusals="${_roster_refusals}  tests/${_roster_base}: not a regular file — a suite is a file in this tree, not a link to one or a directory named like one"$'\n'
    continue
  fi
  _roster_first=""
  IFS= read -r _roster_first <"$_roster_file" || :
  if [ "$_roster_first" != '#!/bin/bash' ]; then
    _roster_refusals="${_roster_refusals}  tests/${_roster_base}: first line is not #!/bin/bash"$'\n'
    continue
  fi
  [ "$ROSTER_FRAMEWORK" = yes ] || continue
  if ! grep -qE '^[[:space:]]*(\.|source)[[:space:]].*assert\.sh' "$_roster_file"; then
    _roster_refusals="${_roster_refusals}  tests/${_roster_base} does not source the framework at tests/lib/assert.sh"$'\n'
  fi
done
if [ -n "$_roster_refusals" ]; then
  echo "tests/run.sh: the roster wall refuses — tests/*.test.sh matched a file that is not a suite:" >&2
  printf '%s' "$_roster_refusals" >&2
  echo "tests/run.sh: nothing was run. Every gating suite is a regular file named in [A-Za-z0-9._-], starts with #!/bin/bash and sources tests/lib/assert.sh; a protocol meant to be run by hand belongs in .bionic/tests/." >&2
  exit 2
fi

# THE TIMED FILES. A file that holds a clock against a limit says so with a line `# timed` in its opening comment block, as a file says what it pins; only the header declares, so a body line quoting the shape is none. Such a file cannot share a busy machine fairly, so a whole run leaves it out and names it, and `--timed` runs those files and only those, one at a time, each asking the gate as kind whole, which admits it alone. The door runs a timed file named to it: an agent's run of one file is its own.
_TIMED_FILES="$(LC_ALL=C awk 'FNR == 1 { h = 1 } !h { next } /^[ \t]*$/ { next }
  /^#/ { if ($0 ~ /^# timed[ \t]*$/) { print FILENAME; h = 0 } next } { h = 0 }' "$@" 2>/dev/null)"
if [ "$ONLY" -eq 0 ]; then
  _timed_keep=(); _timed_left=""
  for _roster_file in "$@"; do
    case $'\n'"$_TIMED_FILES"$'\n' in
      *$'\n'"$_roster_file"$'\n'*) [ "$TIMED" -eq 0 ] || _timed_keep+=("$_roster_file"); _timed_left="${_timed_left} ${_roster_file##*/}" ;;
      *) [ "$TIMED" -eq 1 ] || _timed_keep+=("$_roster_file") ;;
    esac
  done
  if [ "$TIMED" -eq 1 ] && [ "${#_timed_keep[@]}" -eq 0 ]; then
    echo "tests/run.sh: --timed: no suite under tests/ says timed in its header (a line \`# timed\` in its opening comments); nothing was run." >&2
    exit 2
  fi
  set -- ${_timed_keep+"${_timed_keep[@]}"}
fi
_RUN_ASK=work; if [ "$TIMED" -eq 1 ]; then SERIAL=1; _RUN_ASK=whole; fi

# The door narrows the roster after the wall: the named suites are the roster, in roster order, each once; every name is checked first, so one bad name runs nothing.
if [ "$ONLY" -eq 1 ]; then
  _only_bad=""
  for _only_name in "${_only_names[@]}"; do
    case "$_only_name" in
      */*) _only_bad="${_only_bad}tests/run.sh: --only names ${_only_name}, a path — name a suite by its file name (a.test.sh)"$'\n'; continue ;;
    esac
    _only_hit=0
    for _roster_file in "$@"; do [ "${_roster_file##*/}" = "$_only_name" ] && _only_hit=1; done
    [ "$_only_hit" -eq 1 ] || \
      _only_bad="${_only_bad}tests/run.sh: --only names ${_only_name}, which is not a suite under tests/"$'\n'
  done
  if [ -n "$_only_bad" ]; then
    printf '%s' "$_only_bad" >&2
    echo "tests/run.sh: nothing was run." >&2
    exit 2
  fi
  _only_files=()
  for _roster_file in "$@"; do
    for _only_name in "${_only_names[@]}"; do
      if [ "${_roster_file##*/}" = "$_only_name" ]; then _only_files+=("$_roster_file"); break; fi
    done
  done
  set -- ${_only_files+"${_only_files[@]}"}
fi

# BIONIC_TEST_JOBS is retired: a caller who still sets it is told once, on stderr. A dry run samples nothing and writes nothing (it reads the rung the ring carries); every other path samples once before it reads, a whole run after its admission is granted.
if [ -n "${BIONIC_TEST_JOBS:-}" ]; then
  echo "tests/run.sh: BIONIC_TEST_JOBS is retired — width now comes from the machine's pressure rung; set BIONIC_TEST_JOBS_CEILING to change the ceiling it reads against. The value you set (${BIONIC_TEST_JOBS}) is ignored." >&2
fi
# shellcheck source=/dev/null
. "$REPO/payload/scripts/lib/resources.sh"
# A tree where that source failed would print `pressure_level: command not found` on the runner's own stderr, take JOBS from the fallback and finish `All gating suites green ✓`: nothing reads that stderr, so it stops here.
if ! declare -F pressure_level >/dev/null 2>&1; then
  echo "tests/run.sh: no width oracle — payload/scripts/lib/resources.sh did not load, so pressure_level is not defined. Nothing was run." >&2
  exit 2
fi
# _runner_width [sample] — sets JOBS (and _WIDTH, _ceiling): with `sample`, takes one reading into the ring first, then reads the rung against the ceiling. The one width read and sample site.
# The width is the share's room, `gate_width`, cut only by the memory bands: how many files start is the queue's answer. BIONIC_TEST_JOBS_CEILING is a cap under it, never a raise; a tree without the gate library reads against 8.
# --dry-run samples nothing; every other mode samples once here, and each suite then waits at the gate for its own room.
_runner_width() {
  if [ "${1:-}" = sample ]; then
    pressure_sample >/dev/null 2>&1 || :
  fi
  _WIDTH=8
  if _gate_load && declare -F gate_width >/dev/null 2>&1; then _WIDTH="$(gate_width)"; fi
  case "$_WIDTH" in ''|*[!0-9]*|0) _WIDTH=8 ;; esac
  _ceiling="${BIONIC_TEST_JOBS_CEILING:-$_WIDTH}"
  if _res_is_uint "$_ceiling" && [ "$_ceiling" -gt "$_WIDTH" ]; then _ceiling="$_WIDTH"; fi
  JOBS="$(pressure_level "$_ceiling")"
  # A garbage ceiling falls back, it does not kill the run: `pressure_level` refuses one that is not a positive integer with exit 2 and no stdout, which would leave JOBS empty and abort `xargs -P ""`.
  case "$JOBS" in ''|*[!0-9]*) JOBS=$_WIDTH ;; esac
}
JOBS=""
if [ "$DRY_RUN" -eq 1 ]; then
  _runner_width
else
  _runner_width sample
fi

# `tests/timing.tsv` — committed, `<label>TAB<integer seconds>`, sorted by label — says how long each suite took when a full run last measured it. A parallel drain's critical path is its longest suite, so known suites launch first, longest first (ties by label), then unknown ones in roster order.
TIMING_TABLE="$REPO/tests/timing.tsv"
TAB="$(printf '\t')"
_order_labels() {
  local in; in="$(cat)"
  [ -n "$in" ] || return 0
  printf '%s\n' "$in" | LC_ALL=C awk -F'\t' -v tbl="$TIMING_TABLE" '
    BEGIN { while ((getline row < tbl) > 0) { split(row, f, "\t"); if (f[1] != "" && f[2] ~ /^[0-9]+$/) sec[f[1]] = f[2] } }
    $1 != "" && ($1 in sec) { print $1 "\t" sec[$1] }' | LC_ALL=C sort -t"$TAB" -k2,2nr -k1,1
  printf '%s\n' "$in" | LC_ALL=C awk -F'\t' -v tbl="$TIMING_TABLE" '
    BEGIN { while ((getline row < tbl) > 0) { split(row, f, "\t"); if (f[1] != "" && f[2] ~ /^[0-9]+$/) sec[f[1]] = f[2] } }
    $1 != "" && !($1 in sec) { print $1 "\t-" }'
}

if [ "$DRY_RUN" -eq 1 ]; then
  echo "JOBS=$JOBS"
  _dry_all=""
  for _dry_file in "$@"; do
    _dry_all="${_dry_all}${_dry_file##*/}"$'\n'
  done
  printf '%s' "$_dry_all" | _order_labels
  exit 0
fi

TMP="$(mktemp -d)"; trap 'chmod -R u+w "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT

# The interpreter pin: hooks run by path under the shebang's `/bin/bash` (bash 3.2 on a Mac), but `bash tests/x.test.sh` takes the first `bash` on PATH (5.3 with Homebrew), so a green run would prove the payload under an interpreter it never runs with. One directory with one entry, first on PATH, makes `bash` resolve to `/bin/bash` for every child. The seam (tests/lib/resolve-roots.sh) builds it, for a hand-run suite too, so this file keeps no pin code. Call it "the interpreter pin", never "the PATH shim".
if [ ! -x /bin/bash ]; then
  echo "tests/run.sh: /bin/bash is not executable — the interpreter every payload script's shebang names is unrunnable on this host" >&2
  exit 2
fi
# shellcheck source=/dev/null
if ! . "$REPO/tests/lib/resolve-roots.sh" || ! declare -F bionic_interpreter_pin >/dev/null 2>&1 \
   || ! bionic_interpreter_pin "$TMP"; then
  echo "tests/run.sh: no interpreter pin — tests/lib/resolve-roots.sh did not build it. Nothing was run." >&2
  exit 2
fi
PIN="${PATH%%:*}"
mkdir "$TMP/door-bin" && printf '#!/bin/sh\necho "gh: refused; a test run by tests/run.sh has no host program" >&2\nexit 1\n' >"$TMP/door-bin/gh" \
  && chmod +x "$TMP/door-bin/gh" || { echo "tests/run.sh: no refusing gh under $TMP" >&2; exit 2; }
export PATH="$PIN:$TMP/door-bin:${PATH#*:}"

# A verdict is a claim about an environment, so the run says which (OS, the interpreter the suites got, locale, launch directory), in the header and beside `Gating:`, because a captured log is read from one end or the other.
ENV_STAMP="$(printf 'env: os=%s bash=%s locale=%s path=%s' \
  "$(uname -s | tr '[:upper:]' '[:lower:]')" \
  "$("$PIN/bash" -c 'echo "$BASH_VERSION"' 2>/dev/null)" \
  "${LC_ALL:-${LANG:-unset}}" \
  "$PIN")"
echo "$ENV_STAMP"

# The commit under test and how many porcelain lines it differs by: Step-5 evidence copies the head into `head:` and the commit gate refuses a block without one. Taken once, before any suite runs. A tree that is no repository says so.
if HEAD_SHA="$(git rev-parse --verify -q 'HEAD^{commit}' 2>/dev/null)" && [ -n "$HEAD_SHA" ]; then
  echo "head=${HEAD_SHA} dirty=$(git status --porcelain 2>/dev/null | awk 'END { print NR+0 }')"
else
  echo "head=none dirty=none"
fi

printf 'Roots: hooks=%s skills=%s scripts=%s\n\n' \
  "$BIONIC_HOOKS_DIR" "$BIONIC_SKILLS_DIR" "$BIONIC_SCRIPTS_DIR"

QUEUE="$TMP/queue"; : >"$QUEUE"
export BIONIC_TEST_QUEUE="$QUEUE" BIONIC_TEST_WORK="$TMP"
# tests/lib/worlds.sh's store for this tree; the exit trap makes its read-only worlds removable.
mkdir "$TMP/worlds" && (cd "$BIONIC_SCRIPTS_DIR" && pwd -P) > "$TMP/worlds/tree" && export BIONIC_TEST_WORLDS="$TMP/worlds"

# THE ADOPTION WALL refuses a suite that shadows a name tests/lib/assert.sh owns or never adopts the framework: a private `ok()` would replace the framework's and with it the section floor and one true tally. A refusal is a failed suite (in the tally, under `Failed:`, exit 1). The rule lives in the framework (`_tf_adoption_wall`), so this file carries no second scanner; with no framework the wall is inert, announced on stderr, since a wall that is off and quiet looks like one that passes everything.
TF_LIB="$REPO/tests/lib/assert.sh"
if [ -r "$TF_LIB" ]; then
  # shellcheck source=/dev/null
  . "$TF_LIB"
else
  echo "tests/run.sh: no framework at tests/lib/assert.sh — the adoption wall is inert for this run" >&2
  _tf_adoption_wall() { :; }
fi

_wall_suite() {
  local a suite=""
  for a in "$@"; do [ -f "$a" ] && suite="$a"; done
  printf '%s' "$suite"
}

pass=0; fail=0; failed=""; unjudged=0; unmeasured=""

_timing() {
  [ "${3:-}" = "0" ] && printf '%s\t%s\n' "$1" "$2" >>"$TMP/measured"
  [ -n "$_TEST_TIMING_FILE" ] || return 0
  printf '%s\t%s\n' "$1" "$2" >>"$_TEST_TIMING_FILE"
}

_label() { printf '  %-36s ' "$1"; }

# _lost_command <captured-output-file> -> the interpreter's own "command not found" diagnostic, if the suite's output carries one. A suite runs without `-e`, so a call to a deleted helper is one stderr line and the suite prints ✓ PASS. It matches the diagnostic's structure, never the bare phrase, which suites legitimately print in assertion labels; awk rather than `grep | head`, so a long capture cannot raise SIGPIPE under pipefail.
_lost_command() {
  [ -f "$1" ] || return 0
  LC_ALL=C awk '/[^ \t]+: (line [0-9]+: )?[^ \t]+: command not found/ { print; exit }' "$1" 2>/dev/null
}

_verdict() {
  local label="$1" rc="$2" out="$3" sig="" lost=""
  # Refused at the gate's ask, or by the adoption wall: never run, so no exit status; counted as failed, a refusal at the gate being one the exit code tells apart.
  if [ -f "$TMP/${label}.gate" ]; then
    echo "✗ REFUSED (at the gate's ask; never run)"
    fail=$((fail+1)); unjudged=$((unjudged+1))
    failed="${failed}\n    - ${label} (refused at the gate's ask, never run)"
    cat "$TMP/${label}.gate"
    return
  fi
  if [ -f "$TMP/${label}.refused" ]; then
    echo "✗ REFUSED (the adoption wall)"
    fail=$((fail+1))
    failed="${failed}\n    - ${label} (refused by the adoption wall, never run)"
    echo "───── ${label}: the adoption wall ─────"
    cat "$TMP/${label}.refused"
    echo "───── end ${label} ─────"
    return
  fi
  # One run, one verdict: a suite's verdict is its exit code; nothing is VOID or re-run, since a suite that passes or fails by the clock is the suite's defect, save one red: the machine refused it a process (bionic_fork_refused).
  lost="$(_lost_command "$out")"
  if [ "$rc" = "0" ] && [ -z "$lost" ]; then
    echo "✓ PASS"; pass=$((pass+1)); sed -n '/^timed: /p' "$out"; return  # a green file's readings are still its result
  fi
  fail=$((fail+1))
  if [ "$rc" = "0" ]; then
    echo "✗ FAIL (exited 0; a command it called was not found)"
    failed="${failed}\n    - ${label} (exited 0, but: ${lost})"
  elif _suite_load && bionic_fork_refused "$out"; then unjudged=$((unjudged+1))
    echo "✗ REFUSED (the machine refused it a process; nothing was judged, run it again)"; failed="${failed}\n    - ${label} (refused a process by the machine, never judged)"
  elif [ "$rc" = 75 ] && sig="$(sed -n 's/^not measured: //p' "$out" | tail -n 1)" && [ -n "$sig" ]; then unjudged=$((unjudged+1))
    # A timed file the machine was too busy for (tests/time-target.prelude.sh tt_quiet): neither green nor red.
    echo "✗ NOT MEASURED ($sig)"; failed="${failed}\n    - ${label} (not measured, the machine was busy)"; unmeasured="${unmeasured}tests/run.sh: not measured: ${label}: ${sig}"$'\n'
  elif [ -z "$rc" ]; then
    echo "✗ KILLED (no exit status recorded)"
    failed="${failed}\n    - ${label} (killed, no exit status)"
  elif [ "$rc" -gt 128 ] 2>/dev/null && sig="$(kill -l $((rc - 128)) 2>/dev/null)" && [ -n "$sig" ]; then
    echo "✗ KILLED (SIG${sig})"
    failed="${failed}\n    - ${label} (killed by SIG${sig})"
  else
    echo "✗ FAIL"
    failed="${failed}\n    - ${label}"
  fi
  echo "───── ${label}: captured output ─────"
  [ -f "$out" ] && cat "$out"
  echo "───── end ${label} ─────"
}

run() {
  local label="$1"; shift
  # The wall is asked before the suite is launched: a refused suite is not run, and _verdict reads the refusal where it reads every other verdict, so it prints in roster order in both modes.
  local _suite _refusal
  _suite="$(_wall_suite "$@")"
  if [ -n "$_suite" ]; then
    _refusal="$(_tf_adoption_wall "$_suite")"
    if [ -n "$_refusal" ]; then
      printf '%s\n' "$_refusal" >"$TMP/${label}.refused"
      if [ "$SERIAL" -eq 1 ]; then
        _label "$label"
        _verdict "$label" "" "$TMP/${label}.out"
      else
        printf '%s\t%s\n' "$label" "$*" >>"$QUEUE"
      fi
      return
    fi
  fi
  if [ "$SERIAL" -eq 1 ]; then
    local start rc
    _label "$label"
    start="$(date +%s)"
    # Asked per suite here too, in a subshell: its `$$` is this runner's, which stays alive for the suite, and its `times` hold that suite's children only, which gate_end writes as the cost line's fourth field.
    ( _gate_ask_for "$_RUN_ASK" "$label" \
        || { printf '%s\n' "$_GATE_REFUSAL" | tee "$TMP/${label}.gate" >"$TMP/${label}.out"; exit 75; }
      [ -z "$_GATE_ID" ] || export BIONIC_GATE_ADMIT="$_GATE_ID"
      _scrub_env
      "${_SCRUB_ENV[@]}" "$@" >"$TMP/${label}.out" 2>&1
      _sr=$?
      _gate_end_for "$_sr"
      exit "$_sr" )
    rc=$?
    _timing "$label" "$(( $(date +%s) - start ))" "$rc"
    _verdict "$label" "$rc" "$TMP/${label}.out"
  else
    printf '%s\t%s\n' "$label" "$*" >>"$QUEUE"
  fi
}
[ "$TIMED" -eq 1 ] || [ -z "${_timed_left:-}" ] || echo "Timed, left to tests/run.sh --timed:${_timed_left}"
echo "Gating suites:"
for _suite_file in "$@"; do
  _suite="${_suite_file##*/}"
  printf '%s\n' "$_suite" >>"$TMP/roster.labels"
done
if [ "$SERIAL" -eq 1 ]; then
  _run_order="$(_order_labels <"$TMP/roster.labels" | cut -f1)"
else
  _run_order="$(cat "$TMP/roster.labels")"
fi
while IFS= read -r _suite; do
  [ -n "$_suite" ] || continue
  run "$_suite" bash "tests/$_suite" ${_pairs[@]+"${_pairs[@]}"}
done <<EOF_ORDER
$_run_order
EOF_ORDER

if [ "$SERIAL" -eq 0 ]; then
  LAUNCH="$TMP/launch"; : >"$LAUNCH"
  while IFS="$(printf '\t')" read -r label _queued_cmd; do
    [ -n "$label" ] || continue
    [ -f "$TMP/${label}.refused" ] && continue
    printf '%s\n' "$label" >>"$LAUNCH"
  done <"$QUEUE"
  _order_labels <"$LAUNCH" | cut -f1 >"$LAUNCH.ordered" && mv "$LAUNCH.ordered" "$LAUNCH"
  [ -s "$LAUNCH" ] && xargs -P "$JOBS" -n1 bash "$SELF" --one <"$LAUNCH"
  _RUN_T1="$(date +%s)"
  while IFS="$(printf '\t')" read -r label _queued_cmd; do
    [ -n "$label" ] || continue
    _label "$label"
    rc=""
    [ -f "$TMP/${label}.rc" ] && rc="$(cat "$TMP/${label}.rc")"
    [ -f "$TMP/${label}.sec" ] && _timing "$label" "$(cat "$TMP/${label}.sec")" "$rc"
    _verdict "$label" "$rc" "$TMP/${label}.out"
  done <"$QUEUE"
fi

# A full run given `--write-timing` rewrites tests/timing.tsv from the seconds it measured; a default run writes nothing, so its stamp reads dirty=0, which a proof requires. A row comes only from a suite that exited 0; a suite without one keeps its old row, and one that left the roster goes. A table that cannot be written is said once on stderr and changes no verdict.
if [ "$WRITE_TIMING" -eq 1 ] && [ "$ONLY" -eq 0 ] && [ -s "$TMP/measured" ]; then
  _tt_tmp="${TIMING_TABLE}.tmp.$$"; _tt_old="$TIMING_TABLE"
  [ -r "$_tt_old" ] || _tt_old=/dev/null
  if LC_ALL=C awk -F'\t' '
       FILENAME == ARGV[1] { if ($1 != "") roster[$1] = 1; next }
       ($1 in roster) && $2 ~ /^[0-9]+$/ { val[$1] = $2 }
       END { for (k in val) printf "%s\t%s\n", k, val[k] }
     ' "$TMP/roster.labels" "$_tt_old" "$TMP/measured" 2>/dev/null | LC_ALL=C sort >"$_tt_tmp" 2>/dev/null \
     && [ -s "$_tt_tmp" ] && mv -f "$_tt_tmp" "$TIMING_TABLE" 2>/dev/null; then
    :
  else
    rm -f "$_tt_tmp" 2>/dev/null
    echo "tests/run.sh: the timing table ${TIMING_TABLE} could not be rewritten; it is left as it was" >&2
  fi
fi

# An advisory row is a reading, not a verdict: it moves no counter and the runner echoes a capture only when it fails, so without this line a reading is reported nowhere on a green run. It is a separate line, never folded into `Gating: N passed, M failed`, which nine rows pin verbatim. awk, not `grep | head`, so SIGPIPE under pipefail cannot make a 141.
_advisory=""
_adv_seen=0
for _adv_out in "$TMP"/*.out; do
  [ -f "$_adv_out" ] && { _adv_seen=1; break; }
done
if [ "$_adv_seen" -eq 1 ]; then
  _advisory="$(LC_ALL=C awk '
    /^ADVISORY: / { n++ }
    /^ADVISORY: exceeded / { m++ }
    END { if (n+0 > 0) printf "Advisory: %d readings, %d exceeded\n", n+0, m+0 }
  ' "$TMP"/*.out)"
fi

echo "──────────────────────────────────────────────"
echo "Gating: ${pass} passed, ${fail} failed"
[ -n "$_advisory" ] && echo "$_advisory"
# The wall line: the wall from the runner's start to the end of its batch, the suite-seconds its workers measured, the width, and the suite whose verdict landed last. `Gating:` keeps its shape (proof.sh reads it).
if [ "$SERIAL" -eq 0 ] && [ "$ONLY" -eq 0 ]; then
  _wall_work="$(cat "$TMP"/*.sec 2>/dev/null | LC_ALL=C awk '$1 ~ /^[0-9]+$/ { s += $1 } END { print s + 0 }')"
  _wall_last="$(LC_ALL=C awk 'NF { l = $0 } END { print (l == "" ? "none" : l) }' "$TMP/landed" 2>/dev/null)"
  [ -n "$_wall_last" ] || _wall_last=none
  echo "Wall: $(( ${_RUN_T1:-$(date +%s)} - _RUN_T0 ))s · work ${_wall_work}s · width ${JOBS} · last ${_wall_last}"
fi
echo "$ENV_STAMP"
if [ "$fail" -ne 0 ]; then
  echo -e "Failed:${failed}"
  # Every failure a refusal that judged nothing: an ordinary answer (exit 0), and a caller tells "not run" from green by its note, never by the exit. A suite that failed is still exit 1.
  if [ "$unjudged" -eq "$fail" ]; then _not_admitted "$(printf '%b' "$failed" | awk 'NF { printf "%s%s", (n++ ? " " : ""), $2 }')"; [ -z "$_NOT_ADMITTED_NOTE" ] || printf '%s' "$unmeasured" >>"$_NOT_ADMITTED_NOTE"; exit 0; fi
  exit 1
fi
echo "All gating suites green ✓"
