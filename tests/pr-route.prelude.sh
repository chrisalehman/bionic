# tests/pr-route.prelude.sh — the fixture and the helpers pr-route.test.sh, pr-route-2.test.sh and pr-route-3.test.sh call, sourced
# by each after tests/lib/assert.sh, with the rehearsal and world libraries they build on. Not a suite.
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0
. "$(dirname "$0")/lib/rehearsal.sh" || { echo "pr-route.prelude.sh: cannot load tests/lib/rehearsal.sh" >&2; exit 1; }
[ -n "${WORLD_ROOT:-}" ] || . "$(dirname "$0")/lib/world.sh" || { echo "pr-route.prelude.sh: cannot load tests/lib/world.sh" >&2; exit 1; }
# A caller that set the root loaded no world.sh, so no store: a verb's asks go to the world's, never the machine's.
export BIONIC_GATE_DIR="$WORLD_ROOT/gate"
. "$(dirname "$0")/lib/run-log.sh" || { echo "pr-route.prelude.sh: cannot load tests/lib/run-log.sh" >&2; exit 1; }
. "$(dirname "$0")/lib/maker-stop.sh" || { echo "pr-route.prelude.sh: cannot load tests/lib/maker-stop.sh" >&2; exit 1; }
PRR_LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
PRR_READER="${BIONIC_SCRIPTS_DIR}/payload/scripts/reader.sh"
PRR_URL1="https://example.invalid/pull/1"
PRR_BASE="$(door_get)";PRR_BASE="${PRR_BASE% *}"
awk 'NR == 1 { print; print "integration-branch: main"; next } { print }' "$PRR_BASE/$DOOR_PLAN_REL" > "$PRR_BASE/p.n" \
  && mv "$PRR_BASE/p.n" "$PRR_BASE/$DOOR_PLAN_REL"
# The row's work adds to english.sh and keeps what it holds: a function it is the one home of stays there for the landing's lint.
printf 'rehearsal_landed() { return 0; }\n' >> "$PRR_BASE/payload/scripts/lib/english.sh" \
  && git -C "$PRR_BASE" add -A && git -C "$PRR_BASE" commit --quiet -m "the row's work"

# The summary's first line is the request's title.
PRR_TITLE="The fixture answers from english.sh"
printf '# %s\n\n## Summary\n\nThe fixture'"'"'s one change.\n\n## What changed\n\n- english.sh answers.\n\n## Upgrade notes\n\nNone.\n' "$PRR_TITLE" \
  > "$PRR_BASE/.bionic/docs/record/wave-x/pr-summary.md"

# prr_set <base> <dir> -> <dir>/project a copy of <base>, <dir>/project.git its bare remote, <dir>/h the stand-in host: built once
# for every case that starts from <base>; PRR_GHREST the PATH entries holding no gh that follow the host's.
prr_set() {
  local r
  mkdir -p "$2" && r="$(door_copy "$1" "$2/project")" && rh_remote "${r% *}" "$2/project.git" && rh_host "$2/h" \
    && PRR_GHREST="${RH_GHPATH#"$(cd "$2" && pwd -P)/h/bin"}"
}
PRR_SET="$WORLD_ROOT/set"; prr_set "$PRR_BASE" "$PRR_SET"
# prr_case <name> [<from>] -> a copy of <from> (PRR_SET) under WORLD_ROOT/<name>, its remote and host its own; sets R, B
# (bare remote), HD (host dir), P (plan), L (run's log)
prr_case() {
  door_relocate "${2:-$PRR_SET}" "$WORLD_ROOT/$1" || return 1
  R="$(cd "$WORLD_ROOT/$1" && pwd -P)/project"; B="$R.git"; HD="${R%/project}/h"; RH_GHPATH="$HD/bin$PRR_GHREST"
  P="$R/$DOOR_PLAN_REL"; L="$(run_log "$P")"; LA="$(run_address "$P")"
  bound_marker "$R" "$WORLD_SID" "$P"
}
prr_head() { git -C "$R" rev-parse --verify -q "refs/heads/$DOOR_BRANCH"; }
# prr_read <head> -> each review question never read, or with commits unread before <head>, read there by a reviewer dealt it,
# its record registered through `proof-add` (`_rh_review`): from the plan's base when never read, else from its last reading.
# A question whose reading failed is left as its case set it.
prr_read() {
  local RH_PLAN="$P" RH_ROOT="$R" RH_REC="$R/.bionic/docs/record/wave-x" RH_PLUGIN="$BIONIC_SCRIPTS_DIR/payload" RH_CWD="" RH_STATE=read
  local RH_DIR="${R%/project}/read" RH_LOG q sc a; RH_LOG="$RH_DIR/log"
  mkdir -p "$RH_DIR/logs"
  while read -r q sc a; do
    [ -z "$q" ] || _rh_review "w-$q-${1:0:8}" "$q" "$sc" "$a" "$1" pass < /dev/null || maker_stop prr_read "no $q reading registered at $1 of '$P'"
  done <<< "$(bash -c '. "$1/run.sh" && . "$1/proof.sh" && facts_state "$2" "$3"' _ "$PRR_LIB" "$P" "$1" | awk -F'\t' -v b="$(sed -n 's/^base-sha: //p' "$P")" '
    $1 == "review" && $5 == "failing" { s[$2] = 1 }
    $1 != "review" || $5 == "covered" || $7 == "check" || s[$2]++ { next }
    $5 == "uncovered" { sub(/\.\..*/, "", $6); print $2, "piece", $6; next } { print $2, "whole", b }')"
}
# prr_approve <head> [<version>] -> <head> proven (`rh_prove`: the world's branch carries no suite), every question read at it
# (`prr_read`) and the release of <version>, the world's by default, approved there, as release records it: release approves
# and leaves the machine only on a proven, read version, and the approval names the version whose tag it lets the close make.
prr_approve() {
  rh_prove "$P" "$1" && prr_read "$1" && bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approval_event "$2" release by=fixture "head=$3" said=approved "version=$4"' \
    _ "$PRR_LIB" "$P" "$1" "${2:-$DOOR_VERSION}"
}
prr_code() {  # -> one commit of code on the working branch: past an approval, it is no prose
  printf 'rehearsal_landed() { return 0; }\n# %s\n' "$RANDOM" >> "$R/payload/scripts/lib/english.sh"
  git -C "$R" add -A && git -C "$R" commit --quiet -m "a library change"
}
prr_publish() { door_run "$R" env PATH="$RH_GHPATH" bash "$BIONIC_SCRIPTS_DIR/tests/lib/typed.sh" "$DOOR_POKER" release "$DOOR_VERSION"; }
prr_remote_heads() { git -C "$B" for-each-ref --format='%(refname:short)' refs/heads | paste -sd' ' -; }
prr_gh_log() { cat "$HD/bin/gh.log" 2>/dev/null; }
prr_pr_events() { /usr/bin/grep -c '|ev=published|part=pr|' "$L" 2>/dev/null | tr -d ' '; }
prr_gh() {  # <gh's words> -> its answer; a merge is on the person's yes
  [ "$1 $2" != "pr merge" ] || rh_yes "$R" "$WORLD_SID" "$3" "$(git -C "$B" rev-parse "refs/heads/$DOOR_BRANCH")"
  door_run "$R" env PATH="$RH_GHPATH" gh "$@"
}
prr_seen() {
  door_run "$R" env PATH="$RH_GHPATH" bash -c '. "$1/line.sh" && line_merge_seen "$2" "$3" ${4:-}' _ "$PRR_LIB" "$P" "$R" "${1:-}"
}
prr_main() { git -C "$R" rev-parse --verify -q refs/heads/main; }
prr_origin() { git -C "$R" rev-parse --verify -q refs/remotes/origin/main; }
prr_close() {
  door_run "$R" env PATH="$RH_GHPATH" HOME="${R%/project}/home" BIONIC_CLAUDE_HOME="${R%/project}/home/.claude" \
    bash "$R/payload/scripts/close-out.sh" "$P" "$1"; L="$(run_log "$P")" || L="$LA"
}
prr_landed() { /usr/bin/grep -c '|ev=published|row=T3|' "$L" 2>/dev/null | tr -d ' '; }
prr_ask() { bash "$PRR_READER" "$P" asks | /usr/bin/grep "|key=$1|"; }
prr_copy() { [ -f "$L" ] && case "$L" in (*/.git/bionic-seal/*) [ ! -e "$(run_address "$P")" ] && echo one ;; esac; }  # the log is one file in the home
# prr_strays -> the pid of each live process naming a world of this suite and a regression run (the pattern goes through the environment, so the reading's own awk never matches it).
prr_strays() {
  PRR_W="$WORLD_ROOT/" ps -axo pid=,command= \
    | PRR_W="$WORLD_ROOT/" awk -v me="$$" 'index($0, ENVIRON["PRR_W"]) && index($0, "regression" "-run") && $1 != me { print $1 }'
}
prr_tree() { local p; for p in "$@"; do printf '%s\n' "$p"; prr_tree $(pgrep -P "$p" 2>/dev/null); done; }   # <pid>... -> each, and all below it
prr_ended() { ! kill -0 "$1" 2>/dev/null; }  # <pid> -> 0 once it has ended
# prr_reap ends what a world's tick started detached (booked.sh outlives the pass and the suite): each stray and all below it is asked to end, and what stands after five seconds is killed.
prr_reap() {
  local pids p i=0
  pids="$(prr_tree $(prr_strays))"; [ -n "$pids" ] || return 0
  kill $pids 2>/dev/null
  while [ "$i" -lt 50 ] && [ -n "$(prr_strays)" ]; do sleep 0.1; i=$((i + 1)); done
  for p in $pids; do kill -0 "$p" 2>/dev/null && kill -9 "$p" 2>/dev/null; done
  return 0
}
trap 'prr_reap; ! declare -F _world_cleanup >/dev/null || _world_cleanup' EXIT

# The door fixture carried to Step 8, its plan gaining the integrate row.
PRR_BASE8="$(door_copy "$PRR_BASE" "$WORLD_ROOT/base8")"; PRR_BASE8="${PRR_BASE8% *}"
awk '{ print } /^\| T2 \|/ { print "| T3 | 8 | integrate | the pull request | T1, T2 | 10 | REQ-1 | — | — |" }' "$PRR_BASE8/$DOOR_PLAN_REL" > "$PRR_BASE8/p.n" \
  && mv "$PRR_BASE8/p.n" "$PRR_BASE8/$DOOR_PLAN_REL"
printf 'run/v1|ev=step|n=%s|at=2026-10-04T01:0%s:00Z\n' 5 1 6 2 7 3 8 4 >> "$(run_log "$PRR_BASE8/$DOOR_PLAN_REL")"
PRR_SET8="$WORLD_ROOT/set8"; prr_set "$PRR_BASE8" "$PRR_SET8"
prr_case8() { prr_case "$1" "$PRR_SET8"; }
# prr_sent <name> [8|owed] -> a case whose release is approved at its head and whose request is published: of the set, of
# the Step-8 set, or of the Step-8 set holding every fact the steps owe (`prr_owed`). Each is built once a suite and copied,
# so a case that starts from a published request makes no publish of its own.
prr_sent() {
  local s="$WORLD_ROOT/sent-${2:-4}"
  if [ ! -d "$s" ]; then
    case "${2:-4}" in
      owed) prr_sent "${s##*/}" 8 && prr_owed ;;
      8) prr_case8 "${s##*/}" && prr_approve "$(prr_head)" && prr_publish ;;
      *) prr_case "${s##*/}" && prr_approve "$(prr_head)" && prr_publish ;;
    esac || return 1
  fi
  prr_case "$1" "$s"
}

# The watcher's pass over a run waiting on its merge: §OPEN-ONLY's Step-8 fixture, request published, earlier facts held (`prr_owed`); the pass is the shipped `session-poker.sh tick --watch`.
prr_watch_rc() { bash -c '. "$1/patrol.sh" >/dev/null 2>&1 && eval "printf %s \"\${$2:-}\""' _ "$PRR_LIB" "$1"; }
PRR_QUIET="$(prr_watch_rc WATCH_RC_QUIET)"; PRR_OWED="$(prr_watch_rc WATCH_RC_OWED)"; PRR_REST="$(prr_watch_rc WATCH_RC_REST)"
prr_owed() {  # -> every fact the run owes at the working head, each a passing proof with its evidence on disk
  local rec="$R/.bionic/docs/record/wave-x" h
  h="$(prr_head)"
  bash -c '. "$1/run.sh" && . "$1/proof.sh" || exit 1
    facts_owed "$(plan_frontmatter_get "$2" rigor)" "$(plan_frontmatter_get "$2" scale)" "$4" \
      | while IFS="	" read -r k q role scope; do
          case "$k" in
            regression) printf "whole\n" > "$5/reg.log"; l="$(proof_line regression "$3" 2026-10-04T12:00:00Z record/wave-x/reg.log)" ;;
            review) : > "$5/$q-$scope.md"; l="$(proof_line review "$3" 2026-10-04T12:00:00Z "record/wave-x/$q-$scope.md" "$q" r pass "$scope")" ;;
            check) printf "ok\n" > "$5/check.log"; l="$(proof_line check "$3" 2026-10-04T12:00:00Z record/wave-x/check.log)" ;;
            *) echo "prr_owed: no proof planted for $k" >&2; exit 1 ;;
          esac
          f="${l#proved: }"; LOG_AT=2026-10-04T12:00:00Z proof_event "$2" ${f/ at=2026-10-04T12:00:00Z/}
        done' _ "$PRR_LIB" "$P" "$h" "$R" "$rec"
  printf 'the walk\n' > "$rec/walk.md"
  printf 'run/v1|ev=proof|%s|at=2026-10-04T12:01:00Z\n' "ac=AC-1.1|evidence=record/wave-x/walk.md|auditor=a" \
    "kind=walk|head=$h|evidence=record/wave-x/walk.md" >> "$L"
  seal_fixture "$P" "$L"
}
prr_watch_world() {  # <name> [bare] -> §OPEN-ONLY's fixture armed and published; with `bare`, nothing the steps owe
  if [ "${2:-}" = bare ]; then prr_sent "$1" 8; else prr_sent "$1" owed; fi
  : > "$R/.bionic/tmp/roster-$WORLD_SID.state"
}
prr_pass() {
  door_run "$R" env PATH="$RH_GHPATH" HOME="${R%/project}/home" BIONIC_CLAUDE_HOME="${R%/project}/home/.claude" "$@" \
    bash -c 'bash "$1" tick --watch 2>/dev/null; echo "rc=$?"' _ "$DOOR_POKER"
  PASS_RC="$(printf '%s\n' "$DOOR_OUT" | sed -n '$s/^rc=//p')"; PASS_OUT="$(printf '%s\n' "$DOOR_OUT" | sed '$d')"; L="$(run_log "$P")" || L="$LA"
}
prr_side() {  # <name> -> one commit of someone else's on the bare remote's main, pushed from a clone of its own
  local c="$WORLD_ROOT/side-$1"
  git clone --quiet "$B" "$c" && printf '%s\n' "$1" > "$c/side-$1.txt" && git -C "$c" add -A \
    && git -C "$c" commit --quiet -m "someone else's change" \
    && git -C "$c" push --quiet origin HEAD:main
}
prr_bare_main() { git -C "$B" rev-parse --verify -q refs/heads/main; }
prr_log_step() {
  bash -c '. "$1/reader.sh" || exit 9; f="$(cat "$2")"; reader_facts() { printf "%s\n" "$f"; }; reader_q_step - | /usr/bin/grep -E "^(n|state)=" | paste -sd" " -' \
    _ "$PRR_LIB" "$L" 2>/dev/null
}
