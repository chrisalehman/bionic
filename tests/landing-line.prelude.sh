# tests/landing-line.prelude.sh — THE HALF OF THE LANDING-LINE SUITE EVERY PART SHARES.
# Sourced by the two landing-line parts after resolve-roots.sh and assert.sh. It is not a suite and sits beside the parts so the reads
# index follows it from each `source` line. The suite is cut at a section boundary into two parts of equal cost (§OWED stays with
# part 1 because it reads what §ROW's ready run printed); this file holds the model world, the pins, the helpers every section uses,
# and each helper a section of part 1 defined that part 2 calls, never a fixture. `ll_carrier_env` is the one piece of state: the
# carrier's environment, set where the carrier section begins in part 1 and at the top of part 2.
# The model world (tests/lib/world.sh): a throwaway repository with the working branch `wave/x`, a bound plan and two row trees, T1
# and T2. An entry `ready` wrote is present while it is open; one whose event names a carrier is present while that process lives,
# and the fixtures' carrier is a sleeping process (`ll_carrier`). Mutants run in their own process (`LL_MUTANT`, a sed over
# `declare -f <function>`), never on the tracked file.

REPO="${BIONIC_SCRIPTS_DIR}"
LINE="${REPO}/payload/scripts/lib/line.sh"
SPAWN="${REPO}/payload/scripts/spawn-worktree.sh"

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0

ll_cleanup() {
  local p
  [ -n "${WORLD_ROOT:-}" ] || return 0
  for p in "$WORLD_ROOT"/lw.*/repo.*/.bionic/docs/record/wave-x/line/drain.log.pid; do
    [ -f "$p" ] && kill "$(cat "$p")" 2>/dev/null
  done
  [ -f "$WORLD_ROOT/pids" ] || return 0
  while IFS= read -r p; do kill "$p" 2>/dev/null; done < "$WORLD_ROOT/pids"
}
trap ll_cleanup EXIT
# A helper is found beside this file, wherever the suite that sources it stands; one that does not load stops the suite.
LL_HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
for LL_HELPER in world wait landing-world; do
  [ -r "$LL_HERE/lib/$LL_HELPER.sh" ] && . "$LL_HERE/lib/$LL_HELPER.sh" \
    || { echo "landing-line.prelude.sh: cannot load $LL_HERE/lib/$LL_HELPER.sh" >&2; exit 1; }
done

LL_LOADED=0
if [ -r "$LINE" ] && . "$LINE" 2>/dev/null; then LL_LOADED=1; fi

ll_plan() { printf '%s/.bionic/docs/plans/epic-x/wave-x.plan.md' "$1"; }
ll_carrier() {
  local p
  sleep 900 >/dev/null 2>&1 &
  p=$!
  printf '%s\n' "$p" >> "$WORLD_ROOT/pids"
  printf '%s:%s' "$p" "$(_slots_since "$p")"
}
ll_dead() {
  local p s
  sleep 30 >/dev/null 2>&1 &
  p=$!; s="$(_slots_since "$p")"
  kill "$p" 2>/dev/null; wait "$p" 2>/dev/null
  printf '%s:%s' "$p" "$s"
}
ll_ready() {
  local t="$1/.worktrees/$2"
  line_event "$(ll_plan "$1")" ready "row=$2" "name=wx-$2" "commit=$(git -C "$t" rev-parse HEAD)" \
    "branch=wt/$2" "tree=$t" "suites=${4:-a.test.sh}" "debt=-" "carrier=$3"
}
ll_cand() {
  local t lt c
  t="$1/.worktrees/$2"
  lt="$(landing_tree_take "$1")" || return 1
  c="$(line_build "$lt" "$3" "$(git -C "$t" rev-parse HEAD)" "wt/$2")" || { landing_tree_free "$lt"; return 1; }
  landing_tree_free "$lt"
  line_event "$(ll_plan "$1")" candidate "row=$2" "base=$3" "commit=$c" "tree=$lt" >/dev/null || return 1
  printf '%s' "$c"
}
ll_green() {
  line_event "$(ll_plan "$1")" verdict "row=$2" "commit=$3" "suite=${4:-a.test.sh}" result=green "log=-" >/dev/null
}
LL_PUB="$WORLD_ROOT/pub.sh"
cat > "$LL_PUB" <<'PUB'
#!/bin/bash
# <line.sh> <plan> <row>: one publisher, in a process of its own; LL_MUTANT is a sed over line_publish.
. "$1" || exit 99
if [ -n "${LL_MUTANT:-}" ]; then eval "$(declare -f line_publish | sed "$LL_MUTANT")"; fi
line_publish "$2" "$3"
PUB
ll_pub() {
  LL_OUT="$( cd "$1" && bash "$LL_PUB" "$LINE" "$(ll_plan "$1")" "$2" 2>&1 )"; LL_RC=$?
}
ll_pub_bg() {
  ( cd "$1" && bash "$LL_PUB" "$LINE" "$(ll_plan "$1")" "$2" > "$3" 2>&1; echo $? > "$3.rc" ) &
  printf '%s' "$!"
}
ll_wait_file() {
  local i=0 n="${2:-100}"
  while [ "$i" -lt "$n" ]; do [ -e "$1" ] && return 0; i=$((i + 1)); sleep 0.1; done
  return 1
}
ll_ev() {
  ll_all "$1" | grep -E "^run/v1[|]ev=$2[|]"
}
ll_log() { printf '%s/.bionic/docs/record/wave-x/run.log' "$1"; }
ll_acts() { /usr/bin/grep -v '|at=2026-10-04T00:0[1-9]:00Z$' "$(ll_log "$1")" 2>/dev/null; }
ll_all() { cat "$(ll_log "$1")" 2>/dev/null; }
ll_head() { git -C "$1" rev-parse --verify -q refs/heads/wave/x; }

if [ "$LL_LOADED" != 1 ]; then
  no "line.sh is present and sources ($LINE)" "it is missing or fails to source"
fi

LL_RUNNER="$WORLD_ROOT/runner"; mkdir -p "$LL_RUNNER/tests"
printf '#!/bin/bash\nwhile :; do sleep 1; done\n' > "$LL_RUNNER/tests/run.sh"
ll_runner() {
  ( cd "$1" && exec bash "$LL_RUNNER/tests/run.sh" ) >/dev/null 2>&1 &
  printf '%s\n' "$!" >> "$WORLD_ROOT/pids"; LL_RUNNER_PID=$!
  local i=0; while [ "$i" -lt 50 ]; do
    case "$(ps -o command= -p "$LL_RUNNER_PID" 2>/dev/null)" in *tests/run.sh*) return 0 ;; esac
    i=$((i + 1)); sleep 0.1; done; return 1
}

ll_rworld() {
  local r
  r="$(ll_world)" || return 1
  ll_launch "$r" T1 a.test.sh; ll_launch "$r" T2 b.test.sh
  printf '%s' "$r"
}
ll_commit_suite() {
  local t="$1/.worktrees/$2"
  printf '#!/bin/bash\n%s\n' "$4" > "$t/tests/$3.test.sh"
  git -C "$t" add "tests/$3.test.sh" && git -C "$t" commit -qm "$2: $3 as planted"
}
ll_redsuite() {
  ( cd "$1/.worktrees/$2" && world_suite "$3" red >/dev/null ) \
    && git -C "$1/.worktrees/$2" commit -qam "$2: $3 red"
}
ll_block_body() {
  local end
  if [ "$3" = red ]; then end="echo 'FAIL: $1 red'; echo; echo '$2.test.sh: 0/1 passed, 1 failed  sections=1 setup=0'; exit 1"
  else end="echo 'PASS: $1'; echo; echo '$2.test.sh: 1/1 passed, 0 failed  sections=1 setup=0'; exit 0"; fi
  printf 'git rev-parse HEAD >> "$LL_SIG/%s.runs"\ni=0; while [ ! -e "$LL_SIG/%s.go" ] && [ "$i" -lt 300 ]; do sleep 0.1; i=$((i + 1)); done\n%s' \
    "$1" "$1" "$end"
}
# A drive reads the call's words into LL_READY and LL_READY_RC, and its answer, the carry's or the call's, into LL_OUT and LL_RC.
ll_drain_log() { carry_log "$(ll_log "$1")"; }
ll_drain_at() { carry_at "$(ll_drain_log "$1")"; }
ll_answer() {
  carry_answer "$(ll_drain_log "$1")" "$2" "$3" "$LL_READY" "$LL_READY_RC"; local rc=$?
  LL_OUT="$CARRY_OUT"; LL_RC="$CARRY_RC"; return "$rc"
}
ll_verb() {
  local r="$1" t="$2" from
  shift 2
  printf 'ready\n' >> "$(world_verbs)"
  from="$(ll_drain_at "$r")"
  LL_READY="$( cd "$r/.worktrees/$t" && bash "$SPAWN" ready "$@" 2>&1 )"; LL_READY_RC=$?
  ll_answer "$r" "$t" "$from"
}
ll_verb_bg() {
  local r="$1" t="$2" o="$3"
  shift 3
  ( ll_verb "$r" "$t" "$@"; printf '%s\n' "$LL_OUT" > "$o"; echo "$LL_RC" > "$o.rc" ) &
}
LL_RD="$WORLD_ROOT/ready-driver.sh"
cat > "$LL_RD" <<'RD'
#!/bin/bash
# <lib dir> [drain <plan>]: `ready` as spawn-worktree.sh calls it, or the drainer it starts, in a process of its own;
# LL_MUTANT is a sed over the function LL_MUTANT_FN, in both. A function line.sh loads on first use (anchors.sh's
# reads_hashes) is loaded first, so the mutant replaces it and line.sh finds it declared.
. "$1/worktree.sh" && . "$1/session.sh" && . "$1/line.sh" || exit 99
if [ -n "${LL_MUTANT:-}" ]; then
  declare -F "$LL_MUTANT_FN" >/dev/null 2>&1 || . "$1/anchors.sh" || exit 99
  eval "$(declare -f "$LL_MUTANT_FN" | sed "$LL_MUTANT")"
fi
me="bash $(printf '%q' "$0") $(printf '%q' "$1") drain"
if [ "${2:-}" = drain ]; then line_drain "$3" "$me $(printf '%q' "$3")"; exit $?; fi
tree="$(git rev-parse --show-toplevel)"
line_ready "$tree" "$(worktree_root "$tree")" "$(session_id)" "" "$me"
RD
ll_drive() {
  local from
  from="$(ll_drain_at "$1")"
  ( LL_READY="$( cd "$1/.worktrees/$2" && bash "$LL_RD" "${LL_LIB:-$REPO/payload/scripts/lib}" 2>&1 )"; LL_READY_RC=$?
    ll_answer "$1" "$2" "$from"; printf '%s\n' "$LL_OUT" > "$3"; echo "$LL_RC" > "$3.rc" ) &
}
ll_drainer() { cat "$1/.bionic/docs/record/wave-x/line/drain.log.pid" 2>/dev/null; }
ll_kill_drain() { local p; p="$(ll_drainer "$1")"; [ -z "$p" ] || { _line_kill_tree "$p" 2>/dev/null; kill "$p" 2>/dev/null; }; }
ll_lines() { if [ -f "$1" ]; then awk 'END { print NR }' "$1"; else echo 0; fi; }
ll_wait_lines() {
  local i=0
  while [ "$i" -lt "${3:-300}" ]; do [ "$(ll_lines "$1")" -ge "$2" ] && return 0; i=$((i + 1)); sleep 0.1; done
  return 1
}
ll_field() { printf '%s\n' "$1" | tr '|' '\n' | sed -n "s/^$2=//p" | head -1; }

ll_nth_cand() { ll_field "$(ll_ev "$1" candidate | awk -F'|' -v r="row=$2" '$3 == r' | sed -n "${3:-1}p")" commit; }
ll_has_cand() { [ "$(ll_ev "$1" candidate | awk -F'|' -v r="row=$2" '$3 == r { n++ } END { print n + 0 }')" -ge "${3:-1}" ]; }
ll_wait_cand() { wait_ticks 300 0.1 ll_has_cand "$@"; }
ll_has_ready() { ll_ev "$1" ready | grep -qF "|row=$2|"; }
ll_wait_ready() { wait_ticks 300 0.1 ll_has_ready "$@"; }
ll_has_lines() { [ "$(ll_lines "$1")" -ge "$2" ]; }
ll_width_ask() { ( . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && gate_width_ask "$1" 2>/dev/null ); }
ll_lease() { printf '%s/leases/%s.lease' "$BIONIC_GATE_DIR" "$(printf '%s' "$1" | tr / %)"; }
ll_lease_field() { sed -n "s/^$2=//p" "$(ll_lease "$1")" 2>/dev/null | tail -n 1; }
ll_lease_carried() { local c; c="$(ll_lease_field "$1" carrier)"; [ -n "$c" ] && [ "$c" != - ]; }
ll_lease_has() { if [ -e "$(ll_lease "$1")" ]; then echo yes; else echo no; fi; }
ll_lease_gate() { ( . "$REPO/payload/scripts/lib/gate.sh" 2>/dev/null && "$@" >/dev/null 2>&1; printf '%s' "$?" ); }
ll_open_landing() {
  local f
  for f in "$BIONIC_GATE_DIR"/requests/*; do
    grep -q '^admitted=' "$f" && ! grep -q '^ended=' "$f" && grep -q '^kind=landing$' "$f" && sed -n 's/^landing=//p' "$f"
  done | head -1
}

# promised= is the seconds the gate promised the run at its admission, actual= the gate's own measure, ended less admitted.
ll_req_last() {
  local f="" i
  for i in $(ls "$BIONIC_GATE_DIR/requests" 2>/dev/null | grep -E '^[0-9]+$' | sort -n); do
    grep -q "^key=$1\$" "$BIONIC_GATE_DIR/requests/$i" && f="$BIONIC_GATE_DIR/requests/$i"
  done
  [ -n "$f" ] || return 0
  case "$2" in
    actual) awk -F= '$1 == "admitted" { a = $2 } $1 == "ended" { e = $2 } END { if (a != "" && e != "") print e - a }' "$f" ;;
    promise) sed -n 's/^promise=//p' "$f" | tail -n 1 | awk -F: '{ print $NF }' ;;
  esac
}

ll_results() {
  ll_ev "$1" verdict | awk -F'|' -v r="row=$2" -v c="commit=$3" '$3 == r && $4 == c' \
    | sed 's/.*|result=\([^|]*\)|.*/\1/' | tr '\n' ' ' | sed 's/ $//'
}
ll_last_cand() { ll_field "$(ll_ev "$1" candidate | awk -F'|' -v r="row=$2" '$3 == r' | tail -1)" commit; }
ll_kill_bg() {
  _line_kill_tree "$1" 2>/dev/null; kill "$1" 2>/dev/null; wait "$1" 2>/dev/null
  [ -z "${2:-}" ] || ll_kill_drain "$2"
}
