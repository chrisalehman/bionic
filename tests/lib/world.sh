# tests/lib/world.sh — the model world: a planted machine, a movable clock, a planted cost record, a fixture repository
# with row trees, suites that end as told, and a verb log. The gate and the landing line are proved in it.
#     . "$(dirname "$0")/lib/resolve-roots.sh"      # first, so BIONIC_SCRIPTS_DIR is set
#     trap cleanup EXIT                              # the suite's own trap, if it has one
#     . "$(dirname "$0")/lib/world.sh"               # after it: the world chains onto it
# WORLD_ROOT is a `mktemp -d` outside every checkout, made at source time (the verbs print paths from inside `$( )`,
# where a trap would die with the subshell) and removed on EXIT; the trap is chained onto the suite's own. Sourcing
# exports BIONIC_GATE_DIR, BIONIC_VERB_LOG and WORLD_SID. bash 3.2.

if [ -z "${BIONIC_SCRIPTS_DIR:-}" ]; then
  echo "world.sh: BIONIC_SCRIPTS_DIR is unset — source tests/lib/resolve-roots.sh first" >&2
  return 1 2>/dev/null || exit 1
fi
if ! type -t _res_now >/dev/null 2>&1; then
  # shellcheck source=/dev/null
  . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/resources.sh" || return 1
fi

WORLD_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/world.XXXXXX" 2>/dev/null)" \
  && WORLD_ROOT="$(cd "$WORLD_ROOT" && pwd -P)" || WORLD_ROOT=''
if [ -z "$WORLD_ROOT" ] || [ ! -d "$WORLD_ROOT" ]; then
  echo "world.sh: could not make the world's directory under ${TMPDIR:-/tmp}" >&2
  exit 1
fi
# A world inside a checkout would let a fixture's git act on a real repository; an empty -C path acts on the cwd.
if git -C "$WORLD_ROOT" rev-parse --show-toplevel >/dev/null 2>&1; then
  echo "world.sh: $WORLD_ROOT lies inside a git checkout — set TMPDIR outside every checkout" >&2
  rm -rf "$WORLD_ROOT"
  exit 1
fi
[ -r "${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" ] && . "${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" \
  || { echo "world.sh: cannot load ${BIONIC_SCRIPTS_DIR}/tests/lib/maker-stop.sh" >&2; return 1 2>/dev/null || exit 1; }
export WORLD_ROOT
export WORLD_SID="11111111-2222-4333-8444-555555555555"
export BIONIC_GATE_DIR="$WORLD_ROOT/gate"
export BIONIC_VERB_LOG="$WORLD_ROOT/verbs.log"

_world_cleanup() {
  [ -n "${WORLD_ROOT:-}" ] || return 0
  case "$WORLD_ROOT" in
    */world.*)  # what it started ends first, in any order of traps
      [ ! -f "$WORLD_ROOT/pids" ] || own_end -TERM $(cat "$WORLD_ROOT/pids")
      world_end_followers "$WORLD_ROOT"; chmod -R u+rwX "$WORLD_ROOT" 2>/dev/null; rm -rf "$WORLD_ROOT" ;;
  esac
}

# Chain onto the suite's EXIT trap (`trap -p` read through a file, not `$( )`), restoring `$?` for the suite's trap.
_world_chain_trap() {
  local f="$WORLD_ROOT/.trap" prev=''
  trap -p EXIT > "$f" 2>/dev/null
  if [ -s "$f" ]; then
    eval "set -- $(cat "$f")"
    prev="${3:-}"
  fi
  rm -f "$f"
  if [ -n "$prev" ]; then
    # shellcheck disable=SC2064  # the previous trap is expanded now, on purpose
    trap "_world_rc=\$?; _world_cleanup; (exit \$_world_rc); $prev" EXIT
  else
    trap _world_cleanup EXIT
  fi
}
_world_chain_trap

_world_is_num() {  # a non-negative decimal: 3, 1.5
  case "${1:-}" in
    ''|.|*.*.*|*[!0-9.]*) return 1 ;;
    *) return 0 ;;
  esac
}

_world_refuse() {  # <verb> <message> -> rc 2
  printf '%s: %s\n' "$1" "$2" >&2
  return 2
}

# world_machine <cores> <total_mb> <used_pct> <busy_cores> [<busy_5m>] — plants the machine resources.sh readers answer
# for: free % = 100 − used, free MB = that share of total, load = busy cores (also the default 5m), swap 0.
world_machine() {
  local cores="${1:-}" total="${2:-}" used="${3:-}" busy="${4:-}" busy5="${5:-${4:-}}"
  _res_is_uint "$cores" && [ "$cores" -ge 1 ] \
    || { _world_refuse world_machine "cores must be a whole number ≥ 1, got '$cores'"; return 2; }
  _res_is_uint "$total" && [ "$total" -ge 1 ] \
    || { _world_refuse world_machine "total_mb must be a whole number ≥ 1, got '$total'"; return 2; }
  _res_is_uint "$used" && [ "$used" -le 100 ] \
    || { _world_refuse world_machine "used_pct must be 0 to 100, got '$used'"; return 2; }
  _world_is_num "$busy" \
    || { _world_refuse world_machine "busy_cores must be a decimal ≥ 0, got '$busy'"; return 2; }
  _world_is_num "$busy5" \
    || { _world_refuse world_machine "busy_5m must be a decimal ≥ 0, got '$busy5'"; return 2; }
  export BIONIC_PROBE_CORES="$cores" BIONIC_PROBE_TOTAL_MB="$total"
  export BIONIC_PROBE_USED_PCT="$used" BIONIC_PROBE_BUSY_CORES="$busy" BIONIC_PROBE_BUSY_CORES_5M="$busy5"
  export BIONIC_PROBE_FREE_PCT="$(( 100 - used ))"
  export BIONIC_PROBE_FREE_MB="$(( total * (100 - used) / 100 ))"
  export BIONIC_PROBE_LOAD_1M="$busy" BIONIC_PROBE_SWAP_PCT=0
}

# _world_put_clock <file> <epoch> — renames a temporary file onto the clock file: `_res_now` reads an empty file as no epoch.
_world_put_clock() {
  local f="$1" dir=. tmp
  case "$f" in */*) dir="${f%/*}" ;; esac
  tmp="$(mktemp "$dir/.clock.XXXXXX")" || return 1
  printf '%s\n' "$2" > "$tmp" && mv -f "$tmp" "$f" || { rm -f "$tmp"; return 1; }
}

world_clock() {
  _res_is_uint "${1:-}" || { _world_refuse world_clock "epoch must be a whole number, got '${1:-}'"; return 2; }
  _world_put_clock "$WORLD_ROOT/clock" "$1" || return 1
  export BIONIC_NOW_FILE="$WORLD_ROOT/clock"
}

# world_tick <seconds> — moves the planted clock forward. Refused with no clock planted.
world_tick() {
  local now
  _res_is_uint "${1:-}" || { _world_refuse world_tick "seconds must be a whole number, got '${1:-}'"; return 2; }
  now="$(awk 'NR == 1 { print $1; exit }' "${BIONIC_NOW_FILE:-/nonexistent}" 2>/dev/null)"
  _res_is_uint "$now" || { _world_refuse world_tick "no clock is planted — call world_clock first"; return 2; }
  _world_put_clock "$BIONIC_NOW_FILE" "$(( now + $1 ))"
}

# world_cost <key> <seconds> — appends `<seconds>:<epoch>` to `cost/<project>%<key>` for the CURRENT directory's project,
# keeping the newest three lines. The older `<key> <mem_pct> <cores> <seconds>` form is taken, mem_pct and cores unrecorded.
world_cost() {
  local key="${1:-}" secs f pk
  case "$key" in
    ''|*/*) _world_refuse world_cost "key must be a file name, got '$key'"; return 2 ;;
  esac
  case "$#" in
    2) secs="$2" ;;
    4) _world_is_num "$2" && _world_is_num "$3" \
         || { _world_refuse world_cost "mem_pct and cores must be decimals ≥ 0"; return 2; }
       secs="$4" ;;
    *) _world_refuse world_cost "takes <key> <seconds>, or <key> <mem_pct> <cores> <seconds>"; return 2 ;;
  esac
  _world_is_num "$secs" || { _world_refuse world_cost "seconds must be a decimal ≥ 0, got '$secs'"; return 2; }
  pk="$( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/gate.sh" 2>/dev/null && _gate_project )"
  [ -n "$pk" ] || { _world_refuse world_cost "no project key: payload/scripts/lib/gate.sh did not load"; return 1; }
  mkdir -p "$BIONIC_GATE_DIR/cost" || return 1
  f="$BIONIC_GATE_DIR/cost/${pk}%${key}"; _WORLD_COST_F="$f"
  printf '%s:%s\n' "$secs" "$(_res_now)" >> "$f"
  tail -n 3 "$f" > "$f.tmp" && mv "$f.tmp" "$f"
}

# world_cost_cores <key> <seconds> <cores>... — one `<seconds>:<epoch>::<cores>` line per <cores>, as gate_end writes it.
world_cost_cores() {
  local key="${1:-}" secs="${2:-}" c
  shift 2 2>/dev/null || { _world_refuse world_cost_cores "takes <key> <seconds> <cores>..."; return 2; }
  for c in "$@"; do world_cost "$key" "$secs" || return
    sed '$ s/$/::'"$c"'/' "$_WORLD_COST_F" > "$_WORLD_COST_F.tmp" && mv "$_WORLD_COST_F.tmp" "$_WORLD_COST_F"; done
}

# world_suite <name> <green|red|none|kill> — writes `tests/<name>.test.sh` under the CURRENT directory (refused unless it
# lies inside WORLD_ROOT) and prints its path. It prints a PASS line, then ends as told: green rc 0 with the verdict
# line, red a FAIL line and rc 1, none exit 0 before the verdict line, kill `kill -9` on itself.
world_suite() (
  here="$(pwd -P)"; root="$(cd "${WORLD_ROOT:-/nonexistent}" 2>/dev/null && pwd -P)"
  case "$here/" in
    "${root:-/nonexistent}"/*) ;;
    *) _world_refuse world_suite "the current directory lies outside WORLD_ROOT; cd into the world first"
       exit 2 ;;
  esac
  name="${1:-}"; name="${name%.test.sh}"; ending="${2:-}"
  case "$name" in
    ''|*/*) _world_refuse world_suite "name must be a bare suite name, got '${1:-}'"; exit 2 ;;
  esac
  file="$name.test.sh"
  case "$ending" in
    green) tail="echo; echo \"$file: 1/1 passed, 0 failed  sections=1 setup=0\"; exit 0" ;;
    red)   tail="echo \"FAIL: $name planted red\"; echo; echo \"$file: 1/2 passed, 1 failed  sections=1 setup=0\"; exit 1" ;;
    none)  tail="exit 0" ;;
    kill)  tail="kill -9 \$\$" ;;
    *) _world_refuse world_suite "ending must be green, red, none or kill, got '$ending'"; exit 2 ;;
  esac
  mkdir -p tests || exit 1
  printf '#!/bin/bash\n# world suite: ends %s (tests/lib/world.sh)\necho "PASS: %s ran"\n%s\n' \
    "$ending" "$name" "$tail" > "tests/$file" || exit 1
  chmod +x "tests/$file"
  printf '%s/tests/%s' "$(pwd -P)" "$file"
)

# world_followers <root> — prints the pid of each follower (a `follow_run` process) whose command line names a path under
# <root>: the plan it follows, in its command line, ties it to the world. The pattern is two words so the awk
# process listing itself is not read as one.
world_followers() {
  local r
  r="$(cd "${1:-/nonexistent}" 2>/dev/null && pwd -P)" || return 0
  ps -axo pid=,command= 2>/dev/null | awk -v r="$r/" 'index($0, "follow" "_run") && index($0, r) { print $1 }'
}

# world_cwds <root> — the pid of each process standing under <root>; world_gone <root> — none does.
world_cwds() {
  local r
  r="$(cd "${1:-/nonexistent}" 2>/dev/null && pwd -P)" || return 0
  lsof -a -d cwd -Fpn 2>/dev/null | awk -v r="$r/" '/^p/ { p = substr($0, 2) } /^n/ && index(substr($0, 2) "/", r) == 1 { print p }'
}
world_gone() { [ -z "$(world_cwds "$1")" ]; }

# world_end_followers <root> — ends every follower of <root> and returns once none is alive: TERM first, which the follower
# answers by ending its run and dropping its lock and queue place, KILL for one still up after five seconds.
world_end_followers() {
  local pids i=0
  pids="$(world_followers "${1:-}")"
  [ -n "$pids" ] || return 0
  # shellcheck disable=SC2086
  kill -TERM $pids 2>/dev/null
  while [ -n "$(world_followers "$1")" ] && [ "$i" -lt 100 ]; do i=$((i + 1)); sleep 0.05; done
  pids="$(world_followers "$1")"
  # shellcheck disable=SC2086
  [ -z "$pids" ] || kill -KILL $pids 2>/dev/null
  return 0
}

# world_fix_record <root> <row> — <row>'s record with the two lines a landing asks of a fix of a review finding; a
# world whose row is born of a finding writes it before the row says ready.
world_fix_record() {
  printf '# %s\n\nclass: a finding of the fixture\nplanted: a second case of it — a.test.sh caught it\n' "$2" \
    > "$1/.bionic/docs/record/wave-x/$2.md"
}

world_verbs() {
  : >> "$BIONIC_VERB_LOG" || return 1
  printf '%s' "$BIONIC_VERB_LOG"
}

# world_repo — prints the root of a new fixture repository under WORLD_ROOT: `main` with tests/a.test.sh and
# tests/b.test.sh, `wave/x` checked out, a bound sealed plan (rows T1, T2) with its log, WORLD_SID's engaged marker, a
# roster (wx-T1, wx-T2), and row trees .worktrees/T1 and T2 on `wt/T1`, `wt/T2`. A world that cannot be built stops the suite.
world_repo() { _world_repo || maker_stop world_repo "no fixture repository under $WORLD_ROOT"; }
_world_repo() (
  unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
  root="$(mktemp -d "$WORLD_ROOT/repo.XXXXXX")" && root="$(cd "$root" && pwd -P)" || exit 1
  [ -n "$root" ] || exit 1
  git -C "$root" init --quiet || exit 1
  # Nothing writes until git agrees the repository is the one just made.
  [ "$(git -C "$root" rev-parse --show-toplevel 2>/dev/null)" = "$root" ] \
    || maker_stop world_repo "git's toplevel is not $root"
  git -C "$root" symbolic-ref HEAD refs/heads/main
  git -C "$root" config commit.gpgsign false
  printf '.bionic\n.bionic/\n.worktrees/\n' > "$root/.gitignore"
  ( cd "$root" && world_suite a green >/dev/null && world_suite b green >/dev/null ) || exit 1
  git -C "$root" add .gitignore tests/a.test.sh tests/b.test.sh
  git -C "$root" commit --quiet -m "world: base" || exit 1
  git -C "$root" checkout --quiet -b wave/x || exit 1

  plan="$root/.bionic/docs/plans/epic-x/wave-x.plan.md"
  mkdir -p "${plan%/*}" "$root/.bionic/tmp"
  cat > "$plan" <<'PLAN'
---
working-branch: wave/x
canonical_sdlc_version: 15
---
# fixture plan (tests/lib/world.sh)

## Tasks

| id | step | kind | task | deps | size | serves | Files | artifact |
|---|---|---|---|---|---|---|---|---|
| T1 | 4 | build | row one | — | 10 | REQ-1 | T1.txt | — |
| T2 | 4 | build | row two | — | 10 | REQ-1 | T2.txt | — |
PLAN
  type -t run_log >/dev/null 2>&1 || . "${BIONIC_SCRIPTS_DIR}/tests/lib/run-log.sh" || exit 1
  log="$(run_log "$plan")" && mkdir -p "${log%/*}" && printf 'run/v1|ev=%s|at=2026-10-04T00:0%s:00Z\n' 'step|n=1' 1 'step|n=2' 2 'step|n=3' 3 'step|n=4' 4 \
    'approval|key=step3|by=fixture|said=approved' 5 'dispatch|row=T1|name=wx-T1' 6 'tree|row=T1|path=.worktrees/T1' 7 \
    'dispatch|row=T2|name=wx-T2' 8 'tree|row=T2|path=.worktrees/T2' 9 > "$log" || exit 1
  if ! type -t bound_marker >/dev/null 2>&1; then
    # shellcheck source=/dev/null
    . "${BIONIC_SCRIPTS_DIR}/tests/lib/bound-marker.sh" || exit 1
  fi
  seal_fixture "$plan" "$log"
  bound_marker "$root" "$WORLD_SID" "$plan" || exit 1
  if ! type -t roster_row_fixture >/dev/null 2>&1; then
    # shellcheck source=/dev/null
    . "${BIONIC_SCRIPTS_DIR}/tests/lib/roster-row.sh" || exit 1
  fi
  for t in T1 T2; do
    git -C "$root" worktree add --quiet -b "wt/$t" "$root/.worktrees/$t" wave/x >/dev/null 2>&1 || exit 1
    ln -s "$root/.bionic" "$root/.worktrees/$t/.bionic"
    printf '%s\n' "$t work" > "$root/.worktrees/$t/$t.txt"
    git -C "$root/.worktrees/$t" add "$t.txt"
    git -C "$root/.worktrees/$t" commit --quiet -m "$t: one commit" || exit 1
    roster_row_fixture session="$WORLD_SID" name="wx-$t" agent_id="a00$t" plan="$plan" \
      >> "$(roster_path "$root" "$WORLD_SID")" || exit 1
  done
  printf '%s' "$root"
)
