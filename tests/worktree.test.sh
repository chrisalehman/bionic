#!/bin/bash
# tests/worktree.test.sh — payload/scripts/lib/worktree.sh, the lease: the tree's checks, legacy links, overruns.
# It is a library and not the script: the landing line (`ready`, the hand landing) and the Patrol tick's lease-overrun
# line need the same answers, and a copy in each is two definitions of "a suite is running". The verbs in
# spawn-worktree.sh are call sites; the behaviour is here.
# Hermetic: no network, no `claude` CLI; every git command is `-C <fixture>` or in a subshell cd'd into one, with global
# and system git config pointed at /dev/null. Session files some arms plant go to a fixture claude-home through
# BIONIC_CLAUDE_HOME, the knob payload/scripts/lib/patrol.sh already uses.
# The suite-running arms start a stand-in `<dir>/tests/run.sh` that only sleeps, so the real runner (outside every
# fixture) never answers for one. Both arms, always: every refusal is asserted against the matching acceptance.
# Usage: bash tests/worktree.test.sh

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/wait.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/seal-fixture.sh"
. "$(dirname "$0")/lib/run-log.sh"
. "$(dirname "$0")/lib/own-pid.sh"

REPO="${BIONIC_SCRIPTS_DIR}"
LIB="${REPO}/payload/scripts/lib/worktree.sh"
SPAWN="${REPO}/payload/scripts/spawn-worktree.sh"

TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

git_reads_no_machine

# An empty fixture claude-home by default; no stand-in runner works inside any fixture outside §HOLDS and Group 7, so
# every other landing sees "no suite running".
CLAUDE_HOME="$TMP/claude-home"; mkdir -p "$CLAUDE_HOME/sessions"
export BIONIC_CLAUDE_HOME="$CLAUDE_HOME"

# The fixture HAS a `main` but is not sitting on it: a wave's main checkout sits on the wave branch, the only state in
# which a land is allowed, and a fixture left on `main` would make every landing assertion pass for the wrong reason.
new_repo() {  # <dir> -> echoes the physical absolute path
  local d="$1"
  mkdir -p "$d"
  git -C "$d" init --quiet 2>/dev/null
  git -C "$d" symbolic-ref HEAD refs/heads/main
  mkdir -p "$d/.bionic/docs"
  echo "state" > "$d/.bionic/docs/note.md"
  printf '.bionic\n.bionic/\n.worktrees/\n' > "$d/.gitignore"
  echo "one" > "$d/file.txt"
  git -C "$d" add .gitignore file.txt
  git -C "$d" commit --quiet -m "c1"
  git -C "$d" checkout --quiet -b wave/fixture
  ( cd "$d" && pwd -P )
}

new_tree() {  # <repo> <branch> [content] -> echoes the worktree path
  local r="$1" b="$2" c="${3:-work}"
  git -C "$r" worktree add --quiet -b "$b" "$r/.worktrees/${b##*/}" HEAD >/dev/null 2>&1
  echo "$c" > "$r/.worktrees/${b##*/}/${b##*/}.txt"
  git -C "$r/.worktrees/${b##*/}" add -A >/dev/null 2>&1
  git -C "$r/.worktrees/${b##*/}" commit --quiet -m "$b work"
  printf '%s' "$r/.worktrees/${b##*/}"
}

bind_plan() {  # <repo> <sid> <working-branch or empty> -> echoes the plan path
  local r="$1" sid="$2" wb="$3" p
  p="$r/.bionic/docs/plans/epic-x/wave-x.plan.md"
  mkdir -p "${p%/*}" "$r/.bionic/tmp" "$r/.bionic/docs/record/wave-x"
  printf -- '---\ncanonical_sdlc_version: 15\n%s---\n# fixture plan\n' "${wb:+working-branch: $wb$'\n'}" > "$p"
  printf 'run/v1|ev=step|n=4|at=2026-09-23T00:00:00Z\n' >> "$(run_log "$p")"
  printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$p" > "$r/.bionic/tmp/engaged-${sid}.state"
  printf '%s' "$p"
}

refs_of() { git -C "$1" for-each-ref --format='%(refname) %(objectname)'; }

# shellcheck source=/dev/null
. "$LIB" 2>/dev/null || { echo "FAIL: the library does not source ($LIB)"; exit 1; }
LINE_LIB="${REPO}/payload/scripts/lib/line.sh"
# shellcheck source=/dev/null
[ -r "$LINE_LIB" ] && . "$LINE_LIB" 2>/dev/null
export BIONIC_GATE_DIR="$TMP/gate"

section "Group 2: worktree_legacy_links — D7: only a MIS-POINTED link is listed"

L1="$(new_repo "$TMP/legacy")"
T1="$(new_tree "$L1" alpha)"
T2="$(new_tree "$L1" beta)"
expect_eq "a tree farm with no links lists nothing" "" "$(worktree_legacy_links "$L1")"

ln -s "${L1}/.bionic" "${T1}/.bionic"
expect_eq "a link resolving to the main root's .bionic is not listed" \
  "" "$(worktree_legacy_links "$L1")"

MISDIR="$TMP/elsewhere-legacy"; mkdir -p "$MISDIR"
ln -s "$MISDIR" "${T2}/.bionic"
expect_eq "a link pointing elsewhere is listed by absolute path" \
  "${T2}/.bionic" "$(worktree_legacy_links "$L1")"

T3="$(new_tree "$L1" gamma)"
ln -s "${L1}/.bionic-does-not-exist" "${T3}/.bionic"
expect_eq "the correctly-pointing alias plus two stale/broken links: two listed" \
  "2" "$(worktree_legacy_links "$L1" | grep -c .)"

# A real `.bionic` directory is not a legacy link and must never be offered up for deletion.
mkdir -p "${L1}/.worktrees/beta-dir/.bionic"
expect_eq "a real .bionic directory is not listed as a legacy link" \
  "2" "$(worktree_legacy_links "$L1" | grep -c .)"
expect_eq "a repo with no .worktrees at all lists nothing" "" \
  "$(worktree_legacy_links "$(new_repo "$TMP/nofarm")")"

section "§HOLDS: what holds a publish in the checkout that holds the branch, as the line reads it"
# The line's predicate (`_line_live_run` over `_wt_busy_suite`): an admitted, unended gate request whose tree is the
# checkout and whose holder lives, or a process that RUNS a `tests/run.sh` with its script or cwd there. Each arm starts
# a stand-in runner that only sleeps; the real runner is never started.
S="$(new_repo "$TMP/land-busy")"
held() { _line_live_run "$1" "$1"; }
RUNNER_PID=""
start_runner_argv() {  # <cwd> <glob> <argv>... -> RUNNER_PID, once ps shows a command matching <glob>
  local d="$1" g="$2"; shift 2
  ( cd "$d" && exec "$@" ) >/dev/null 2>&1 &
  RUNNER_PID=$!; RUNNER_REC="$(own_pid $RUNNER_PID)"
  runner_matches() { [[ "$(ps -o command= -p "$RUNNER_PID" 2>/dev/null)" == $g ]]; }
  wait_ticks 100 0.05 runner_matches
}
start_runner() { start_runner_argv "$1" "*tests/run.sh*" bash "$2"; }
stop_runner() { [ -n "$RUNNER_PID" ] || return 0; own_end -TERM "$RUNNER_REC"; wait "$RUNNER_PID" 2>/dev/null; RUNNER_PID=""; }
make_runner() {
  mkdir -p "$1/tests"
  printf '#!/bin/bash\nwhile :; do sleep 1; done\n' > "$1/tests/run.sh"; chmod +x "$1/tests/run.sh"
}
MENTION_PID=""
start_mention() {  # <cwd> <-c text> -> MENTION_PID, once ps shows the text
  ( cd "$1" && exec bash -c "$2" ) >/dev/null 2>&1 &
  MENTION_PID=$!; MENTION_REC="$(own_pid $MENTION_PID)"
  mention_shows_run_sh() { case "$(ps -o command= -p "$MENTION_PID" 2>/dev/null)" in *tests/run.sh*) return 0 ;; esac; return 1; }
  wait_ticks 100 0.05 mention_shows_run_sh
}
stop_mention() { [ -n "$MENTION_PID" ] || return 0; own_end -TERM "$MENTION_REC"; wait "$MENTION_PID" 2>/dev/null; MENTION_PID=""; }
GB_HOLD=""; GB_REC=""
gb_clear() { rm -rf "$BIONIC_GATE_DIR"; [ -z "$GB_HOLD" ] || own_end -TERM "$GB_REC"; GB_HOLD=""; }
trap 'gb_clear; stop_runner; stop_mention; rm -rf "$TMP"' EXIT
ELSE="$TMP/elsewhere"; make_runner "$ELSE"
OTHER="$(new_repo "$TMP/other-repo")"; make_runner "$OTHER"
make_runner "$S"

expect_true "a stand-in runner started (script in the checkout, cwd elsewhere)" start_runner "$ELSE" "$S/tests/run.sh"
OUTB="$(held "$S")"; RCB=$?
expect_match "a runner whose script is in the checkout holds it, naming the process and the script" "pid=${RUNNER_PID} *script=${S}/tests/run.sh" "$OUTB"
expect_eq "…rc 0" "0" "$RCB"
stop_runner
expect_false "once the runner is gone nothing holds it (the arm discriminates)" held "$S"
expect_true "a stand-in runner started (relative, cwd the checkout)" start_runner "$S" "tests/run.sh"
expect_match "a relative runner whose working directory is the checkout holds it" "pid=${RUNNER_PID} cwd=${S} *" "$(held "$S")"
stop_runner
expect_true "a stand-in runner started (relative, in another repository)" start_runner "$OTHER" "tests/run.sh"
expect_false "a runner in another repository holds nothing" held "$S"
stop_runner
expect_true "a stand-in runner started (absolute, another repository's script, cwd elsewhere)" start_runner "$ELSE" "$OTHER/tests/run.sh"
expect_false "…nor one invoked by its absolute path" held "$S"
stop_runner

# A command that only mentions the runner is not the runner: the harness runs every Bash call as `zsh -c '… <the whole
# command text>'`, so a wait loop naming `tests/run.sh` holds that text; only a process that RUNS the script counts.
expect_true "a shell started in the checkout whose -c text names the runner bare" start_mention "$S" 'while :; do sleep 1; done # bash tests/run.sh'
expect_false "a shell whose -c text names tests/run.sh holds nothing" held "$S"
stop_mention
expect_true "a shell whose -c text quotes the runner, as the harness's wait loops do" \
  start_mention "$S" "while :; do sleep 1; done; until ! pgrep -f 'tests/run.sh'; do sleep 30; done"
expect_false "a quoted mention holds nothing either" held "$S"
expect_true "a stand-in runner started beside the mention (relative, cwd the checkout)" start_runner "$S" "tests/run.sh"
expect_eq "the real runner beside it holds, naming the runner, not the mention" "pid=${RUNNER_PID} cwd=${S} script=${S}/tests/run.sh" "$(held "$S")"
stop_runner; stop_mention
mkdir -p "$S/sub/tests"; printf 'not a runner\n' > "$S/sub/tests/run.sh"
expect_true "a shell whose -c string opens with a tests/run.sh that resolves in the checkout" \
  start_mention "$S/sub" 'tests/run.sh 2>/dev/null; while :; do sleep 1; done'
expect_false "a -c string is never a script, whatever its first word" held "$S"
stop_mention; rm -rf "$S/sub"
expect_true "a process started with the checkout's tests/run.sh as its argv[0]" \
  start_runner_argv "$ELSE" "$S/tests/run.sh 30" bash -c "exec -a '$S/tests/run.sh' sleep 30"
expect_match "a process whose argv[0] is the runner's script holds it" "pid=${RUNNER_PID} *script=${S}/tests/run.sh" "$(held "$S")"
stop_runner
mkdir -p "$S/empty/tests"
expect_true "a process started with a missing tests/run.sh in the checkout as its argv[0]" \
  start_runner_argv "$ELSE" "$S/empty/tests/run.sh 30" bash -c "exec -a '$S/empty/tests/run.sh' sleep 30"
expect_false "a runner path that resolves to no file holds nothing" held "$S"
stop_runner; rmdir "$S/empty/tests" "$S/empty"
for argv in "bash tests/run.sh" "bash -e tests/run.sh" "bash -o pipefail tests/run.sh" \
            "bash -euo pipefail tests/run.sh" "bash -eo pipefail tests/run.sh" \
            "bash +euo pipefail tests/run.sh" "bash -oo pipefail errexit tests/run.sh" \
            "bash -eO extglob tests/run.sh" "bash - tests/run.sh" "bash -- tests/run.sh" \
            "bash + tests/run.sh" "bash --rcfile /dev/null tests/run.sh" "zsh -euo pipefail tests/run.sh"; do
  # shellcheck disable=SC2086  # one argv word per word, as ps prints it
  expect_eq "the walk finds the runner in: ${argv}" "tests/run.sh" "$(_wt_runner_script $argv)"
done
for argv in "bash -c tests/run.sh" "bash -ec tests/run.sh" "bash -euo pipefail -c tests/run.sh" \
            "bash -co pipefail tests/run.sh" "bash +c tests/run.sh" "bash -s tests/run.sh" \
            "bash -o pipefail" "bash -euo"; do
  # shellcheck disable=SC2086
  expect_false "the walk finds no runner in: ${argv}" _wt_runner_script $argv
done
# A run the gate admitted is a run: its request records the tree it runs in (`tree=`); an admitted, unended request whose
# holder lives holds that checkout, a waiting, ended or killed one holds nothing. The store is this suite's own.
gb_holder() {  # -> GB_HOLD, a live process that is not this shell's child (no zombie)
  GB_HOLD="$( ( sleep 60 >/dev/null 2>&1 & printf '%s' "$!" ) )"; GB_REC="$(own_pid $GB_HOLD)"
}
gb_plant() {
  local st
  st="$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$3" 2>/dev/null | awk '{ $1 = $1; print }')"
  mkdir -p "$BIONIC_GATE_DIR/requests"
  { printf 'key=x.test.sh\nkind=work\nwho=fixture:w\ntree=%s\nasked=1000\nholder=%s:%s\n' "$2" "$3" "$st"
    case "${4:-admitted}" in
      admitted) printf 'admitted=1001\npromise=1:0.5:10\n' ;;
      ended) printf 'admitted=1001\npromise=1:0.5:10\nended=1002\nrc=0\n' ;;
    esac
  } > "$BIONIC_GATE_DIR/requests/$1"
}
holder_gone() { ! kill -0 "${1:-}" 2>/dev/null; }
GB="$(new_repo "$TMP/busy-gate")"; GBO="$(new_repo "$TMP/busy-gate-other")"
gb_holder; gb_plant 7 "$GB" "$GB_HOLD"
expect_match "an admitted run in the checkout holds it, naming the request, its key and its tree" "request*7 key=x.test.sh tree=${GB}*" "$(held "$GB")"
gb_plant 7 "$GB" "$GB_HOLD" waiting
expect_false "a request that is only waiting has run nothing: nothing holds it" held "$GB"
gb_plant 7 "$GB" "$GB_HOLD" ended
expect_false "an ended request holds nothing" held "$GB"
gb_plant 7 "$GBO" "$GB_HOLD"
expect_false "a run in another repository holds nothing" held "$GB"
gb_plant 7 "$GB" "$GB_HOLD"; kill "$GB_HOLD" 2>/dev/null; wait_ticks 100 0.05 holder_gone "$GB_HOLD"; GB_HOLD=""
expect_false "an admitted request whose holder is dead (killed) holds nothing" held "$GB"
gb_clear

# These rows drive payload/scripts/booked.sh itself from the main checkout: hand-written request files never saw the shim
# name its own cwd as the tree (`--stamp-dir <row tree>` wrote `tree=<main checkout>` and held every landing).
GB_SHIM="${REPO}/payload/scripts/booked.sh"
gb_shim_bg() {  # <stamp dir or ""> <command> — the real shim, started in the main checkout; GB_SHIM_PID
  ( cd "$GB" && BIONIC_PROBE_USED_PCT=10 BIONIC_PROBE_BUSY_CORES=0 BIONIC_PROBE_BUSY_CORES_5M=0 \
      BIONIC_PROBE_CORES=8 BIONIC_PROBE_TOTAL_MB=8192 BIONIC_GATE_POLL=0.1 \
      bash "$GB_SHIM" --agent w-own --max-wait 60 ${1:+--stamp-dir "$1"} --suites x.test.sh -- "$2" \
      >/dev/null 2>&1 ) &
  GB_SHIM_PID=$!
}
gb_has_admitted() { grep -qs '^admitted=' "$BIONIC_GATE_DIR"/requests/*; }
gb_shim_end() { touch "$1"; wait "$GB_SHIM_PID" 2>/dev/null; GB_SHIM_PID=""; gb_clear; }
GBW7="$(new_tree "$GB" gate-shim-own)"
gb_shim_bg "" "while [ ! -f '$TMP/gb7a.go' ]; do sleep 0.05; done"
expect_true "the real shim, run in the main checkout, is admitted" wait_ticks 200 0.05 gb_has_admitted
expect_match "…and its run holds the main checkout (the positive for the row below)" "request*tree=${GB}*" "$(held "$GB")"
gb_shim_end "$TMP/gb7a.go"
gb_shim_bg "$GBW7" "cd '$GBW7' || exit 1; while [ ! -f '$TMP/gb7b.go' ]; do sleep 0.05; done"
expect_true "a writer's suite run from the main checkout (cd <tree>, --stamp-dir <tree>) is admitted" wait_ticks 200 0.05 gb_has_admitted
expect_eq "…its request names the writer's tree, the stamp's tree" "$(cd "$GBW7" && pwd -P)" \
  "$(sed -n 's/^tree=//p' "$BIONIC_GATE_DIR"/requests/* 2>/dev/null | tail -n 1)"
expect_false "…and it does not hold the main checkout" held "$GB"
gb_shim_end "$TMP/gb7b.go"

section "Group 7: the land VERB — spawn-worktree.sh land <path> --by-hand --reason <why>"
# The verb is a call site, not a second implementation: asserted here are the wiring and the exit codes; a person lands
# a row with `--by-hand --reason`, and a bare `land` refuses (§BY-HAND).

V="$(new_repo "$TMP/verb")"
VSID="verb-session-0001"
bind_plan "$V" "$VSID" wave/fixture >/dev/null
vland() { ( cd "$V" && CLAUDE_CODE_SESSION_ID="$VSID" bash "$SPAWN" land "$1" --by-hand --reason r 2>/dev/null ); }
VT="$(new_tree "$V" verb-arm)"
ln -s "${V}/.bionic" "${VT}/.bionic"
OUTV="$(vland "$VT")"
expect_match "the verb lands onto the bound plan's working branch, its .bionic link the tree's only untracked entry" \
  "spawn-worktree: LANDED branch=verb-arm onto=wave/fixture checkout=${V} *" "$OUTV"
expect_false "the tree is gone" test -d "$VT"
expect_eq "…its branch stays, the state its link pointed at stands, and git's entries name the landing tree, not it" "yes yes 1 0" \
  "$(git -C "$V" show-ref -q --verify refs/heads/verb-arm && echo yes) $([ -f "$V/.bionic/docs/note.md" ] && echo yes) $(cat "$V"/.git/worktrees/*/gitdir 2>/dev/null | grep -c /landing/) $(cat "$V"/.git/worktrees/*/gitdir 2>/dev/null | grep -c /verb-arm/)"

VD="$(new_tree "$V" verb-dirty)"; echo x >> "${VD}/file.txt"
VU="$(new_tree "$V" verb-untracked)"; echo scratch > "${VU}/notes.txt"
VN="$(new_tree "$V" verb-nothing)"; git -C "$V" merge --quiet --no-ff -m "already merged" verb-nothing
VX="$TMP/verb-outside/stranger"; git -C "$V" worktree add --quiet -b stranger "$VX" HEAD >/dev/null 2>&1
VX="$(cd "$VX" && pwd -P)"; echo w > "$VX/w.txt"; git -C "$VX" add -A; git -C "$VX" commit -qm w; ln -s "${V}/.bionic" "$VX/.bionic"
VY="${V}/.worktrees-decoy/decoy"; git -C "$V" worktree add --quiet -b decoy "$VY" HEAD >/dev/null 2>&1
echo d > "$VY/d.txt"; git -C "$VY" add -A; git -C "$VY" commit -qm d
VREFS1="$(refs_of "$V")"
for c in "$VD dirty-tree" "$VU dirty-tree" "$VN nothing-to-land" "$V not-a-linked-worktree" \
         "$V/.worktrees/never-existed no-such-worktree" "$VX outside-worktrees" "$VY outside-worktrees"; do
  set -- $c; OUTC="$(vland "$1")"; RCC=$?
  expect_eq "a hand landing of ${1##*/} is refused ${2} (exit 2)" "spawn-worktree: REFUSED reason=${2} rc=2" "$(printf %s "$OUTC" | cut -d" " -f1-3) rc=$RCC"
done
expect_eq "no ref moved, and the refused tree outside the farm keeps its .bionic link" "$VREFS1 yes" \
  "$(refs_of "$V") $([ -L "$VX/.bionic" ] && echo yes)"

git -C "$VD" checkout --quiet -- file.txt
VBEFORE="$(refs_of "$V")"
OUTVN="$( cd "$V" && env -u CLAUDE_CODE_SESSION_ID bash "$SPAWN" land "$VD" --by-hand --reason r 2>/dev/null )"; RCVN=$?
expect_match "the verb with no session id is refused, naming why" \
  "spawn-worktree: REFUSED reason=no-session*" "$OUTVN"
expect_eq   "that refusal exits 2" "2" "$RCVN"
OUTVU="$( cd "$V" && CLAUDE_CODE_SESSION_ID="verb-unbound-0002" bash "$SPAWN" land "$VD" --by-hand --reason r 2>/dev/null )"
expect_match "the verb from an unbound session is refused, naming the fallback" \
  "spawn-worktree: REFUSED reason=no-bound-plan state=fallback*" "$OUTVU"
expect_eq   "no ref moved" "$VBEFORE" "$(refs_of "$V")"
git -C "$V" worktree add -q -b verb-stale "$V/.worktrees/verb-stale" HEAD; rm -rf "$V/.worktrees/verb-stale"
expect_match "the same tree lands from the bound session (the arm discriminates)" \
  "spawn-worktree: LANDED branch=verb-dirty onto=wave/fixture *" \
  "$( cd "$V" && CLAUDE_CODE_SESSION_ID="$VSID" bash "$SPAWN" land "$VD" --by-hand --reason r 2>/dev/null )"
expect_eq "…and git keeps no entry for the stale tree (pruned), but one for the landing tree" "0 1" \
  "$(cat "$V"/.git/worktrees/*/gitdir 2>/dev/null | grep -c /verb-stale/) $(cat "$V"/.git/worktrees/*/gitdir 2>/dev/null | grep -c /landing/)"

# The verb reads its session id off CLAUDE_CODE_SESSION_ID (`cmd_land`) for one thing, the target branch; the
# orchestrator's shape is one busy session file at the root, the floor it dispatched running in the checkout the land merges into.
VELSE="$TMP/verb-else"; make_runner "$VELSE"
VOTHERREPO="$(new_repo "$TMP/verb-other-repo")"; make_runner "$VOTHERREPO"
VSELF="$(new_tree "$V" verb-self-busy)"
printf '{"pid":%s,"sessionId":"%s","cwd":"%s","status":"busy","name":"self"}\n' \
  "$$" "$VSID" "$V" > "$CLAUDE_HOME/sessions/$$.json"
expect_true "a stand-in runner started (cwd the verb's target checkout)" \
  start_runner "$V" "$VELSE/tests/run.sh"
VREFS0="$(refs_of "$V")"
OUTVS="$( cd "$V" && CLAUDE_CODE_SESSION_ID="$VSID" bash "$SPAWN" land "$VSELF" --by-hand --reason r 2>/dev/null )"; RCVS=$?
expect_match "(T8c: was \"the verb's own busy suite does not refuse its own land\") the verb's own session's floor in the target checkout holds its own landing (wave-28 T3: HELD, D6)" \
  "*HELD verb-self-busy — pid=*cwd=${V} *" "$OUTVS"
expect_eq   "that refusal exits 2" "2" "$RCVS"
expect_eq   "no ref moved" "$VREFS0" "$(refs_of "$V")"
stop_runner

expect_true "a stand-in runner started (relative, in another repository)" \
  start_runner "$VOTHERREPO" "tests/run.sh"
expect_match "a runner in another repository does not refuse the verb's land" \
  "spawn-worktree: LANDED branch=verb-self-busy onto=wave/fixture *" \
  "$( cd "$V" && CLAUDE_CODE_SESSION_ID="$VSID" bash "$SPAWN" land "$VSELF" --by-hand --reason r 2>/dev/null )"
stop_runner

rm -f "$CLAUDE_HOME/sessions/$$.json"
VOTHER="$(new_tree "$V" verb-other-busy)"
expect_true "a stand-in runner started (cwd the root)" start_runner "$V" "$VELSE/tests/run.sh"
OUTVB="$( cd "$V" && CLAUDE_CODE_SESSION_ID="$VSID" bash "$SPAWN" land "$VOTHER" --by-hand --reason r 2>/dev/null )"; RCVB=$?
expect_match "a suite in the checkout that holds the branch, with no session file at all, still holds it" \
  "*HELD verb-other-busy — pid=*" "$OUTVB"
expect_eq   "that refusal exits 2" "2" "$RCVB"
stop_runner
# A plan whose working branch is protected lands nothing there: hooks/protect-main.sh reads `git push` argv and never
# sees a landing, so this check is the one wall in the path.
bind_plan "$V" "$VSID" main >/dev/null; VP="$(new_tree "$V" verb-onto-main)"; VREFS2="$(refs_of "$V")"
expect_match "a landing onto main is refused, naming the branch" "spawn-worktree: REFUSED reason=protected-branch branch=main *" "$(vland "$VP")"
expect_eq "…and no ref moved" "$VREFS2" "$(refs_of "$V")"

section "§BY-HAND: a hand landing records who, when and why; a bare land names both ways (wave-28 T3; REQ-5 AC-5.1, D9)"
# `land <tree> --by-hand --reason '<why>'` builds the candidate, runs nothing, and publishes under the line's one lock;
# the `published kind=hand` event carries the git user, the time and the reason, and the row's `- T<n>:` line gains the
# same through the plan's one transaction. No reason is refused before anything is read.
BH="$(new_repo "$TMP/by-hand")"
BHSID="by-hand-session-01"
BHT="$(new_tree "$BH" wt/bh-T1)"
BHP="$BH/.bionic/docs/plans/epic-x/wave-x.plan.md"; mkdir -p "${BHP%/*}" "$BH/.bionic/tmp"
{ printf -- '---\nworking-branch: wave/fixture\ncanonical_sdlc_version: 15\n---\n# fixture plan (§BY-HAND)\n\n## Tasks\n\n'
  printf '| id | step | kind | task | deps | size | serves | Files | artifact |\n|---|---|---|---|---|---|---|---|---|\n'; } > "$BHP"
BHLOG="$(run_log "$BHP")"; mkdir -p "${BHLOG%/*}"
bh_row() {  # <n> -> row T<n> on the plan, dispatched to bh-T<n> on its tree in the run's log
  printf '| T%s | 4 | build | row %s | — | 10 | REQ-1 | bh-T%s.txt | — |\n' "$1" "$1" "$1" >> "$BHP"
  printf 'run/v1|ev=%s|at=2026-10-04T00:0%s:0%sZ\n' "dispatch|row=T$1|name=bh-T$1" "$1" 1 "tree|row=T$1|path=.worktrees/bh-T$1" "$1" 2 >> "$BHLOG"
}
printf 'run/v1|ev=%s|at=2026-10-04T00:00:0%sZ\n' 'step|n=4' 1 'approval|key=step3|by=fixture|said=approved' 2 > "$BHLOG"; bh_row 1
printf 'plan=%s\nengaged_at=2026-09-23T00:00:00Z\n' "$BHP" > "$BH/.bionic/tmp/engaged-${BHSID}.state"
bh_all() { cat "$BHLOG" 2>/dev/null | log_untag; }
BH_SUM="$(cksum < "$BHP")|$(cksum < "$BHLOG")"
BH_REFS0="$(refs_of "$BH")"
# The person's own terminal, which carries no CLAUDECODE: under Claude Code a hand landing is the orchestrator's.
bh_land() { ( cd "$BH" && CLAUDE_CODE_SESSION_ID="$BHSID" env -u CLAUDECODE bash "$SPAWN" land "$@" 2>&1 ); }
OUTBH0="$(bh_land "$BHT" --by-hand)"; RCBH0=$?
expect_eq    "(h1) a hand landing with no --reason is refused (exit 2)" "2" "$RCBH0"
expect_match "(h1) …naming why" "spawn-worktree: REFUSED reason=no-reason *" "$OUTBH0"
expect_eq    "(h1) …and nothing is recorded: the plan and its log are as they were" "$BH_SUM" "$(cksum < "$BHP")|$(cksum < "$BHLOG")"
OUTBHB="$(bh_land "$BHT")"; RCBHB=$?
expect_ne    "(h2) a bare land exits non-zero" "0" "$RCBHB"
expect_eq    "(h2) …and no ref moved" "$BH_REFS0" "$(refs_of "$BH")"
OUTBH="$(bh_land "$BHT" --by-hand --reason "the person's why")"; RCBH=$?
expect_eq    "(h3) a hand landing with a reason exits 0" "0" "$RCBH"
expect_match "(h3) …on land's own LANDED line" "*spawn-worktree: LANDED branch=wt/bh-T1 onto=wave/fixture checkout=${BH} merge=* removed=${BHT} proofs=$(run_address "$BHP")*" "$OUTBH"
BH_PUB="$(grep '^run/v1|ev=published|' "$BHLOG" 2>/dev/null | log_untag)"
expect_regex "(h4) the log's published line carries the user, the time and the reason" \
  "^run/v1\\|ev=published\\|row=T1\\|commit=$(git -C "$BH" rev-parse wave/fixture)\\|kind=hand\\|by=$GIT_AUTHOR_NAME\\|why=the person's why\\|branch=wt/bh-T1\\|head=[0-9a-f]{40}\\|suites=none\\|at=[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$" "$BH_PUB"
BH_AT="${BH_PUB##*|at=}"
expect_eq    "(h5) the plan is the landing's to leave: its bytes stand as they were, the who, when and why on the event" \
  "${BH_SUM%|*}|$GIT_AUTHOR_NAME|the person's why" "$(cksum < "$BHP")|$(printf '%s' "$BH_PUB" | tr '|' '\n' | sed -n 's/^by=//p')|$(printf '%s' "$BH_PUB" | tr '|' '\n' | sed -n 's/^why=//p')"

section "§HAND: a hand landing lands a row whose suite is red, writes the person's words on its line, and runs nothing"
# A second row's suite fails and its launch line names it as the one it lands on: the hand landing merges it all the same,
# since running a suite is no part of it; what the person says of the writer's run is recorded as verdicts.
bh_row 2; seal_fixture "$BHP" "$BHLOG"
BHT2="$(new_tree "$BH" wt/bh-T2)"; mkdir -p "$BHT2/tests"
printf '#!/bin/bash\necho run >> "%s"\necho "FAIL: planted"; echo; echo "r.test.sh: 0/1 passed, 1 failed  sections=1 setup=0"; exit 1\n' \
  "$TMP/hand-runs" > "$BHT2/tests/r.test.sh"
git -C "$BHT2" add tests && git -C "$BHT2" commit -qm "T2: a red suite"
printf '%s|row=T2\n' "$(roster_row_fixture status=intended session="$BHSID" name=bh-T2 agent_id=b00T2 plan="$BHP")" \
  >> "$BH/.bionic/tmp/roster-${BHSID}.state"
expect_eq    "(hd0-pre) the planted suite fails, and its run is logged" "1 1" \
  "$( cd "$BHT2" && bash tests/r.test.sh >/dev/null; echo "$? $(awk 'END { print NR }' "$TMP/hand-runs")" )"
: > "$TMP/hand-runs"
BHC2="$(git -C "$BHT2" rev-parse HEAD)"; BH_REFS2="$(refs_of "$BH")"
OUTHD0="$(bh_land "$BHT2" --by-hand --reason "landed on the report" --suites r.test.sh)"; RCHD0=$?
OUTHD="$(bh_land "$BHT2" --by-hand --reason "landed on the report" --suites r.test.sh --green-at "$BHC2" --log /logs/T2-green.log)"; RCHD=$?
expect_eq    "(hd1) the hand landing of a row whose suite is red exits 0, the row's commit on the working branch" "0 yes" \
  "$RCHD $(git -C "$BH" merge-base --is-ancestor "$BHC2" wave/fixture && echo yes)"
expect_contains "(hd2) …and its landing carries the person's words" '|why=landed on the report|' \
  "$(grep '^run/v1|ev=published|row=T2|' "$BHLOG" 2>/dev/null)"
expect_eq    "(hd3) …no suite ran, and the record holds the person's verdict, keyed by the commit it was green at" \
  "0|run/v1|ev=verdict|row=T2|commit=${BHC2}|suite=r.test.sh|result=green|log=/logs/T2-green.log|admitted=-|width=-|promised=-|actual=-" \
  "$(awk 'END { print NR }' "$TMP/hand-runs")|$(bh_all | grep '|ev=verdict|' | sed 's/|at=[^|]*$//')"

bh_row 3; seal_fixture "$BHP" "$BHLOG"
BHT3="$(new_tree "$BH" wt/bh-T3)"; printf 'three\n' > "$BHT3/three.txt"; git -C "$BHT3" add three.txt && git -C "$BHT3" commit -qm "T3: a row"
printf '%s|row=T3\n' "$(roster_row_fixture status=intended session="$BHSID" name=bh-T3 agent_id=b00T3 plan="$BHP")" \
  >> "$BH/.bionic/tmp/roster-${BHSID}.state"
BHC3="$(git -C "$BHT3" rev-parse HEAD)"
bh_land "$BHT3" --by-hand --reason "landed on the report" --suites a.test.sh,b.test.sh --green-at "$BHC3" --log /logs/T3-green.log >/dev/null
expect_eq    "(hd4) …and its candidate names the suites the person named, where a landing that named none names no suites" \
  "a.test.sh,b.test.sh|1|0" \
  "$(bh_all | grep '|ev=candidate|row=T3|' | sed 's/.*|suites=\([^|]*\)|.*/\1/')|$(bh_all | grep -c '|ev=candidate|row=T1|')|$(bh_all | grep '|ev=candidate|row=T1|' | grep -c '|suites=')"

BHT4="$(new_tree "$BH" wt/bh-T4)"; mkdir -p "$BHT4/tests"; printf '# the wave-40 run said so\n' > "$BHT4/tests/cited.sh"; git -C "$BHT4" add tests && git -C "$BHT4" commit -qm "T4: a cited comment"; BH_REFS4="$(refs_of "$BH")"
OUTHL="$(bh_land "$BHT4" --by-hand --reason "landed on the report")"; RCHL=$?
expect_eq    "(hl1) a hand landing whose added comment cites the run exits 2 with ready's LINT line, and no ref moved" "2|LINT wt/bh-T4 tests/cited.sh:1 wave|same" "$RCHL|$(printf '%s\n' "$OUTHL" | grep '^LINT ')|$([ "$BH_REFS4" = "$(refs_of "$BH")" ] && echo same)"
BHT5="$(new_tree "$BH" wt/bh-T5)"; BHX="$(git -C "$BH" commit-tree -p wave/fixture -m ahead "$(git -C "$BH" rev-parse 'wave/fixture^{tree}')")"; BHAT="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
printf 'run/v1|ev=ready|row=T9|name=-|commit=%s|branch=-|tree=-|suites=none|debt=-|carrier=%s:|at=%s\nrun/v1|ev=candidate|row=T9|base=%s|commit=%s|tree=-|at=%s\n' "$BHX" "$$" "$BHAT" "$(git -C "$BH" rev-parse wave/fixture)" "$BHX" "$BHAT" >> "$BHLOG"; seal_fixture "$BHP" "$BHLOG"
bh_land "$BHT5" --by-hand --reason "behind an entry" >/dev/null; RCHW=$?
bh5() { bh_all | grep '|ev=candidate|row=wt/bh-T5|' | sed 's/.*|base=\([^|]*\)|.*/\1/' | paste -sd' ' -; }
expect_eq    "(hd3b) a hand landing with an entry open ahead of it waits on none: it lands on one candidate, built on the head, the entry still open" \
  "0|$(git -C "$BH" rev-parse wave/fixture^1)|T9" "$RCHW|$(bh5)|$(line_state "$BHP" | cut -f1 | paste -sd' ' -)"
line_returned_event "$BHP" row=T9 why=red detail=- >/dev/null
section "§CHECK-FILES: what a range changes of the check's files is the declared list met with the range"
CF="$(new_repo "$TMP/check-files")"; mkdir -p "$CF/chk/sub" "$CF/lib"
: > "$CF/chk/a.sh"; : > "$CF/chk/sub/c.sh"; : > "$CF/lib/b.sh"; : > "$CF/lib/d.sh"
git -C "$CF" add chk lib && git -C "$CF" commit -qm "the files"; CF0="$(git -C "$CF" rev-parse HEAD)"
for f in chk/a.sh chk/sub/c.sh lib/b.sh lib/d.sh file.txt; do echo x >> "$CF/$f"; done
git -C "$CF" commit -qam "a range that changes each"; CF1="$(git -C "$CF" rev-parse HEAD)"
printf 'release-check: bash chk/a.sh\nrelease-check-files: chk/*.sh lib/b.sh\n' > "$CF/.bionic/config.yaml"
expect_eq "(cf1) a glob names the files of its own directory, a path itself, and an undeclared file nothing (rc 0)" \
  "0|chk/a.sh,lib/b.sh" "$(o="$(_wt_check_judge "$CF" "$CF0" "$CF1")"; echo "$?|$o")"
printf 'release-check: bash chk/a.sh\nrelease-check-files: docs/*.md\n' > "$CF/.bionic/config.yaml"
expect_eq "(cf2) a declaration the range changes no file of says nothing (rc 1)" "1|" \
  "$(o="$(_wt_check_judge "$CF" "$CF0" "$CF1")"; echo "$?|$o")"
printf 'release-check: bash chk/a.sh\n' > "$CF/.bionic/config.yaml"
expect_eq "(cf3) with no declared list the check has no files, whatever its command names (rc 1)" "1|" \
  "$(o="$(_wt_check_judge "$CF" "$CF0" "$CF1")"; echo "$?|$o")"
section "§SUCCESSOR: a tree spawned under one session lands by ready from another; the tree's own record names its run"
# The tree describes itself: `create --for` gives it its own record (plan, row, worker, spawning session), and `ready`
# reads it before the session's binding, so a conversation cleared between spawn and landing still lands; the launch row
# is found on the spawning session's roster when the asking session's holds none.
# FIXTURE FIDELITY: the landing line's model world (tests/lib/world.sh), built by the landing-line suites' own
# `ll_world`, `ll_launch` and `ll_carrier_env` (tests/lib/landing-world.sh); every row tree here is made by
# `spawn-worktree.sh create --for`, the verb whose record it stands for.
# fails-when: `ready` from a successor session refuses `no-bound-plan` or `no-launch-row`.
# This suite's own `bind_plan` (Group 7) writes a bare marker and prints the plan; the world binds through the real
# one (lib/binding.sh, by tests/lib/bound-marker.sh), so the suite's is put away before the world is built.
unset -f bind_plan
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/world.sh"
LL_HERE="$(cd "$(dirname "$0")" && pwd -P)"
. "$(dirname "$0")/lib/landing-world.sh" || { echo "worktree.test.sh: cannot load lib/landing-world.sh"; exit 1; }
ll_plan() { printf '%s/.bionic/docs/plans/epic-x/wave-x.plan.md' "$1"; }; ll_log() { run_log "$(ll_plan "$1")"; }
ll_carrier_env
sc_spawn() {  # <root> <row> <sid> -> the tree `create --for wx-<row>` made under <sid>, its plan row, its dispatch and one commit of its own
  local r="$1" t="$2" s="$3" p out tree
  p="$(ll_plan "$r")"
  printf '| %s | 4 | build | row %s | — | 10 | REQ-1 | %s.txt | — |\n' "$t" "$t" "$t" >> "$p"
  printf 'run/v1|ev=dispatch|row=%s|name=wx-%s|at=2026-10-04T00:1%s:00Z\n' "$t" "$t" "${t#T}" >> "$(ll_log "$r")"; seal_fixture "$p" "$(ll_log "$r")"
  mkdir -p "$r/.bionic/docs/record/wave-x/briefs"
  printf '<!-- brief: rendered from row %s for %s; sum %064d; render it again to change it, never edit it -->\n' "$t" "wx-$t" 0 > "$r/.bionic/docs/record/wave-x/briefs/wx-$t.md"
  out="$( cd "$r" && CLAUDE_CODE_SESSION_ID="$s" bash "$SPAWN" create "$(git -C "$r" rev-parse wave/x)" "wt/$t" --for "wx-$t" 2>/dev/null )" || return 1
  tree="$(printf '%s\n' "$out" | tr ' ' '\n' | sed -n 's/^path=//p')"
  [ -d "$tree" ] || return 1
  printf '%s work\n' "$t" > "$tree/$t.txt"
  git -C "$tree" add "$t.txt" && git -C "$tree" commit -qm "$t: one commit" || return 1
  printf '%s' "$tree"
}
sc_ready() {  # <tree> <sid> -> SC_OUT, SC_RC: ready from the tree, as <sid>, and the line's carry of it
  case "$1" in "$WORLD_ROOT"/*) [ -d "$1" ] || { SC_OUT="no tree at $1"; SC_RC=99; return; } ;; *) SC_OUT="not a world tree: $1"; SC_RC=99; return ;; esac
  SC_OUT="$( cd "$1" && CLAUDE_CODE_SESSION_ID="$2" carry_call "$(carry_log "$(run_address "$(ll_plan "${1%%/.worktrees/*}")")")" bash "$SPAWN" ready )"; SC_RC=$?
}
sc_head() {
  local l
  l="$(printf '%s\n' "$1" | grep -m1 '^LANDED ')" || l="$(printf '%s\n' "$1" | head -1)"
  printf '%s\n' "$l" | cut -d' ' -f1-2
}
# A landing refuses a fix of a review finding whose record lacks `class:` or `planted:`, so a world whose row is born of
# a finding writes that record before it asks.
sc_fix_record() {  # <root> <row>
  printf 'class: a row that commits wrong content, listed from the one finding of the reading\nplanted: a wrong second line — cat %s.txt\n' \
    "$2" > "$1/.bionic/docs/record/wave-x/$2.md"
}
SUCC="33333333-4444-4555-8666-777777777777"
SUCC2="44444444-5555-4666-8777-888888888888"

SC="$(ll_world)"; SC_P="$(ll_plan "$SC")"
SC_T3="$(sc_spawn "$SC" T3 "$WORLD_SID")"; ll_launch "$SC" T3 a.test.sh
expect_match "(su0) the spawned tree's own record names its plan, its row, its worker and the spawning session" \
  "tree/v1|path=${SC_T3}|plan=${SC_P}|row=T3|worker=wx-T3|spawned-by=${WORLD_SID}|at=*" "$(worktree_tree_record "$SC_T3" 2>/dev/null)"
expect_false "(su0b) …and the successor holds no binding of its own" test -e "$SC/.bionic/tmp/engaged-${SUCC}.state"
sc_ready "$SC_T3" "$SUCC"
expect_eq "(su1) ready from a successor session with no binding lands the tree a predecessor spawned (exit 0)" "0 LANDED T3" \
  "$SC_RC $(sc_head "$SC_OUT")"
[ "$SC_RC" = 0 ] || printf '      ready said: %s\n' "$SC_OUT"
SC_K3="$(git -C "$SC" rev-parse wave/x)"
expect_contains "(su2) …and the landing is marked on the launch row, on the spawning session's roster" "|landed=${SC_K3}|" \
  "$(grep '|name=wx-T3|' "$SC/.bionic/tmp/roster-${WORLD_SID}.state" | tail -1)"
sc_ready "$SC/.worktrees/T1" "$SUCC"
expect_eq "(su3) a tree with no record of its own, from the same successor, is refused by the binding as before (exit 2)" \
  "2 spawn-worktree: REFUSED" "$SC_RC $(sc_head "$SC_OUT")"
expect_contains "(su3b) …naming the fallback" "reason=no-bound-plan state=fallback" "$SC_OUT"
bound_marker "$SC" "$SUCC2" "$SC_P" >/dev/null
SC_T4="$(sc_spawn "$SC" T4 "$WORLD_SID")"; ll_launch "$SC" T4 b.test.sh
sc_ready "$SC_T4" "$SUCC2"
expect_eq "(su4) ready from a rebound successor whose roster holds no row lands on the spawning session's launch row (exit 0)" \
  "0 LANDED T4" "$SC_RC $(sc_head "$SC_OUT")"
[ "$SC_RC" = 0 ] || printf '      ready said: %s\n' "$SC_OUT"
expect_eq "(su4b) …on its quick checks: its candidate names no suite, though its launch line names b" "1|0" \
  "$(grep -c '|ev=candidate|row=T4|' "$(ll_log "$SC")" 2>/dev/null)|$(grep '|ev=candidate|row=T4|' "$(ll_log "$SC")" 2>/dev/null | grep -c '|suites=')"

section "§MISMATCH: a tree whose record names another plan than the binding is refused naming both; close-out's own last landing on a closed plan is admitted"
# The binding is a check on the tree's record: a session bound to a different plan than the tree's is refused, naming
# both; a closed plan is admitted only for the session bound to it, the one close-out lands its last rows from.
# fails-when: a stale tree lands on the wrong plan silently, or close-out's last landing is refused.
SC_Q="$SC/.bionic/docs/plans/epic-x/wave-y.plan.md"
printf -- '---\ncanonical_sdlc_version: 15\nworking-branch: wave/x\n---\n# another run\n' > "$SC_Q"
SC_QL="$(run_log "$SC_Q")"; mkdir -p "${SC_QL%/*}"; printf 'run/v1|ev=step|n=4|at=2026-10-04T00:00:00Z\n' > "$SC_QL"
SQ="55555555-6666-4777-8888-999999999999"
bound_marker "$SC" "$SQ" "$SC_Q" >/dev/null
SC_T5="$(sc_spawn "$SC" T5 "$WORLD_SID")"; ll_launch "$SC" T5 a.test.sh
SC_REFS="$(git -C "$SC" for-each-ref --format='%(refname) %(objectname)')"
sc_ready "$SC_T5" "$SQ"
expect_eq "(mm1) ready from a session bound to another plan is refused (exit 2)" "2 spawn-worktree: REFUSED" "$SC_RC $(sc_head "$SC_OUT")"
expect_contains "(mm1b) …naming the tree's plan and the session's" \
  "reason=plan-mismatch tree-plan=${SC_P} session-plan=${SC_Q}" "$SC_OUT"
expect_eq "(mm1c) …and no ref moved" "$SC_REFS" "$(git -C "$SC" for-each-ref --format='%(refname) %(objectname)')"
sc_ready "$SC_T5" "$WORLD_SID"
expect_eq "(mm2) the same tree from the session bound to its plan lands (exit 0)" "0 LANDED T5" "$SC_RC $(sc_head "$SC_OUT")"
[ "$SC_RC" = 0 ] || printf '      ready said: %s\n' "$SC_OUT"

SD="$(ll_world)"; SD_P="$(ll_plan "$SD")"
SD_T3="$(sc_spawn "$SD" T3 "$WORLD_SID")"; ll_launch "$SD" T3 a.test.sh
# Delivered at current 9, as close-out leaves it; T3 is a fix born of a finding of the review the judge reads failing, the
# one landing a judged run admits, in the shape `proof-add review` and `task-add --born` write.
SD_H="$(git -C "$SD" rev-parse wave/x)"; SD_B="$(git -C "$SD" rev-parse main)"
mkdir -p "$SD/.bionic/docs/record/wave-x"
printf 'reviewed: %s..%s\nquestion: structure\nresult: fail\nscope: piece\n\nfindings: 1\nfinding: 1 S1 off T3.txt:1 the row is wrong\nshown: 1 cat T3.txt\nsentence: 1 the row you read is wrong\n' \
  "$SD_B" "$SD_H" > "$SD/.bionic/docs/record/wave-x/rev.md"
sc_fix_record "$SD" T3
SD_B="$SD_B" awk '/^working-branch: / && !fm { fm = 1; print; print "rigor: single"; print "scale: task"; print "base-sha: " ENVIRON["SD_B"]; next }
  { print }' "$SD_P" > "$SD_P.n" && mv "$SD_P.n" "$SD_P"
printf 'run/v1|ev=%s|at=%s\n' "proof|kind=review|head=$SD_H|evidence=record/wave-x/rev.md|question=structure|reader=w-rev|result=fail|scope=piece" \
  2026-10-20T00:00:00Z 'born|row=T3|reason=review S1 off|finding=record/wave-x/rev.md#1' 2026-10-20T00:00:00Z \
  'step|n=9|delivered=2026-10-24T00:00:00Z' 2026-10-24T00:00:00Z >> "$(ll_log "$SD")"; seal_fixture "$SD_P" "$(ll_log "$SD")"
expect_eq "(mc0) the plan is closed" "closed" "$( . "$REPO/payload/scripts/lib/run.sh" && { run_open "$SD_P" && echo open || echo closed; } )"
SD_REFS="$(git -C "$SD" for-each-ref --format='%(refname) %(objectname)')"
sc_ready "$SD_T3" "$SUCC"
expect_eq "(mc1) ready on a closed plan from a session not bound to it is refused (exit 2)" "2 spawn-worktree: REFUSED" \
  "$SC_RC $(sc_head "$SC_OUT")"
expect_contains "(mc1b) …naming the closed plan" "reason=plan-closed plan=${SD_P}" "$SC_OUT"
expect_eq "(mc1c) …and no ref moved" "$SD_REFS" "$(git -C "$SD" for-each-ref --format='%(refname) %(objectname)')"
sc_ready "$SD_T3" "$WORLD_SID"
expect_eq "(mc2) close-out's own last landing, from the session bound to the closed plan, is admitted (exit 0)" "0 LANDED T3" \
  "$SC_RC $(sc_head "$SC_OUT")"
[ "$SC_RC" = 0 ] || printf '      ready said: %s\n' "$SC_OUT"

section "§HAND: a hand landing writes the person's verdicts before it publishes, and the review's ask waits for a confirming read"
# `land --by-hand` with --suites records what the person says of the writer's run as green verdicts before the publish.
# T3 is born of the one finding of a failing adversarial review that `proof-add review` registered, which opened the
# waiver ask. A fix answers its question only through a passing reading whose head holds its landing, so the landing
# leaves the failed reading standing and the ask open; the passing reading of the fix, registered, closes it.
# fails-when: the verdicts follow the published line, the landing closes the ask over a reading nobody confirmed, or a
# passing reading of the fix leaves it open.
HN="$(ll_world)"; HN_P="$(ll_plan "$HN")"; HN_RD="$HN/.bionic/docs/record/wave-x"; HN_REC="$(run_log "$HN_P")"; mkdir -p "$HN_RD"
HN_T3="$(sc_spawn "$HN" T3 "$WORLD_SID")"
HN_H="$(git -C "$HN" rev-parse wave/x)"; HN_B="$(git -C "$HN" rev-parse main)"
HN_B="$HN_B" awk '/^working-branch: / && !fm { fm = 1; print; print "rigor: single"; print "scale: task"; print "base-sha: " ENVIRON["HN_B"]; next } { print }' \
  "$HN_P" > "$HN_P.n" && mv "$HN_P.n" "$HN_P"; seal_fixture "$HN_P" "$HN_REC"
printf 'reviewed: %s..%s\nquestion: adversarial\nresult: fail\nscope: piece\n\nfindings: 1\nfinding: 1 S1 off T3.txt:1 the row is wrong\nshown: 1 cat T3.txt\nsentence: 1 the row you read is wrong\n' \
  "$HN_B" "$HN_H" > "$HN_RD/rev.md"
printf '%s|questions=adversarial\n' "$(roster_row_fixture session="$WORLD_SID" name=w-rev agent_id=a-w-rev subagent_type=bionic:critic \
  launched_at=2026-10-01T00:00:00Z deliverable="$HN_RD/rev.md")" >> "$HN/.bionic/tmp/roster-$WORLD_SID.state"
HN_PA="$( cd "$HN" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$REPO/hooks/session-poker.sh" proof-add review record/wave-x/rev.md --question adversarial --reader w-rev 2>&1 )"; HN_PARC=$?
printf 'run/v1|ev=born|row=T3|reason=review S1 off|finding=record/wave-x/rev.md#1|at=2026-10-20T00:00:00Z\n' >> "$HN_REC"; seal_fixture "$HN_P" "$HN_REC"
sc_fix_record "$HN" T3
hn_ask() { bash -c '. "$1/roots.sh" && . "$1/owed.sh" && owed_lines "$2" "$3"' _ "$REPO/payload/scripts/lib" "$HN_P" "$HN" 2>/dev/null \
  | awk -F'|' '{ k = s = b = ""; for (i = 2; i <= NF; i++) { if ($i ~ /^key=/) k = substr($i, 5); if ($i ~ /^state=/) s = substr($i, 7); if ($i ~ /^by=/) b = substr($i, 4) } } k == "waive:adversarial" { l = s "|" b } END { print l }'; }
expect_eq "(hn0) proof-add registers the failing review (exit 0) and its waiver ask is open" "0|open|" "$HN_PARC|$(hn_ask)"
[ "$HN_PARC" = 0 ] || printf '      proof-add said: %s\n' "$HN_PA"
HN_C="$(git -C "$HN_T3" rev-parse HEAD)"; printf 'a.test.sh: 1/1 passed\n' > "$HN_RD/T3-green.log"
HN_OUT="$( cd "$HN" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$SPAWN" land "$HN_T3" --by-hand --reason "landed on the report" \
  --suites a.test.sh --green-at "$HN_C" --log "$HN_RD/T3-green.log" 2>&1 )"; HN_RC=$?
expect_eq "(hn1) the hand landing of the born row exits 0" "0" "$HN_RC"
[ "$HN_RC" = 0 ] || printf '      land said: %s\n' "$HN_OUT"
expect_eq "(hn2) the row's verdict is written before its published line" "verdict published" \
  "$(awk -F'|' '$3 == "row=T3" && ($2 == "ev=verdict" || $2 == "ev=published") { sub(/^ev=/, "", $2); printf "%s%s", s, $2; s = " " }' "$HN_REC" 2>/dev/null)"
hn_judged() { bash -c '. "$1/roots.sh" && . "$1/proof.sh" && facts_state "$2" "$3"' _ "$REPO/payload/scripts/lib" "$HN_P" "$(git -C "$HN" rev-parse wave/x)" 2>/dev/null \
  | awk -F'\t' '$1 == "review" && $2 == "adversarial" { print $5 "|" $7 }'; }
expect_eq "(hn3) …the landing leaves the review's waiver ask open" "open|" "$(hn_ask)"
expect_eq "(hn3b) …because the judge reads the failed reading standing, unconfirmed by any passing read of the fix" \
  "failing|unconfirmed" "$(hn_judged)"
HN_L="$(git -C "$HN" rev-parse wave/x)"
printf 'reviewed: %s..%s\nquestion: adversarial\nresult: pass\nscope: piece\nfindings: 0\n\nThe reader read the fix and found nothing.\n' \
  "$HN_B" "$HN_L" > "$HN_RD/rev-2.md"
printf '%s|questions=adversarial\n' "$(roster_row_fixture session="$WORLD_SID" name=w-rev2 agent_id=a-w-rev2 subagent_type=bionic:critic \
  launched_at=2026-10-01T00:00:00Z deliverable="$HN_RD/rev-2.md")" >> "$HN/.bionic/tmp/roster-$WORLD_SID.state"
HN_PA="$( cd "$HN" && CLAUDE_CODE_SESSION_ID="$WORLD_SID" bash "$REPO/hooks/session-poker.sh" proof-add review record/wave-x/rev-2.md --question adversarial --reader w-rev2 2>&1 )"; HN_PARC=$?
expect_eq "(hn4) a passing reading of the fix at a head holding its landing, registered, closes the ask" \
  "0|closed|passing reading" "$HN_PARC|$(hn_ask)"
[ "$HN_PARC" = 0 ] || printf '      proof-add said: %s\n' "$HN_PA"
expect_eq "(hn4b) …and the judge reads the question covered" "covered|" "$(hn_judged)"

finish
