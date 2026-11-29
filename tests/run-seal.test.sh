#!/bin/bash
# tests/run-seal.test.sh — the seal that vouches for a run's plan and log (payload/scripts/lib/seal.sh),
# and the one resolver of the repository's common git directory it lives in (lib/root.sh git_common_dir).
#
#   §HOME     git_common_dir answers the same directory from the main checkout, a linked worktree, a
#             subdirectory and a path not made yet, and nothing outside a repository; a seal written from
#             a worktree lands in the common directory, never in the tree's own git directory, and a plan
#             reached through a linked directory is the same seal.
#   §SEAL     verify, write and remove driven directly: no seal, clean, and each road of a change named by
#             what and how; a hand line stays caught until vouched for; a seal out of shape, or of v1, is none.
#   §LOCK     a held lock turns a call away in well under a hook's ten seconds with nothing written; a dead
#             holder's lock is taken over; honest appends racing each other leave the run clean.
#   §KILLED   an appender killed after its write leaves the run clean.
#   §NO-RESEAL  so does one whose seal home is read-only,
#   §ORPHAN-CHILD  and an orphan beside a second writer.
#   §HAND-LINE  a hand line, and a tool line copied by hand, read added.
#   §CLOSE    a plan moved off a standing seal reads gone; a seal removed before the move leaves none,
#             by the old path too; a removal under a held lock exits 75 and keeps the seal.
#   §PLAN     the write hook seals the plan in its after-arm: an admitted Write, then an admitted Edit,
#             each driven through the before and after arms, leave it clean, and the binding Write's own
#             bind event is sealed by the appender; an Edit seals and does not
#             bind; an Edit denied at the before-arm, or admitted there with its tool never run, leaves the
#             seal as it was; an after-arm whose seal cannot be had still exits 0 and says so. Then the
#             commit gate over a bound run: a plan changed by the shell is refused as changed, the
#             hook's own admitted Write and Edit and its denied Edit are not, and a seal held past
#             the wait refuses the commit to be run again.
#   §BOUND    the bound plan removed, renamed or moved: the commit is refused, the plan named gone.
#   §MARKER   the engaged file removed or made a link lifts no wall (a commit, a push to main), and
#             rewritten to no plan, no plan line or a decoy moves no judging off the bound run.
#   §LOG      the log removed, renamed, emptied, cut, or a close, step, cancel, proof, approval or
#             waiver appended by hand: refused, naming the log gone, shortened or added to.
#   §TOOLS    the same roads by Write and Edit through the write hook, then the commit.
#   §CHANGED  a caught change: the refusal names the log and both replies, the ask it opens is in the log
#             the seal names, and the sitrep lists it, the plan gone too.
#   §PUT-BACK  a refused plan written back reads clean at the next commit, which closes the ask.
#   §PUT-BACK-LOG  with a hand log line too, the log still reads added.
#   §CHANGED-WORDS  the changed-run refusal asks for the person's words as a plain message, names the verb as the
#             orchestrator's act, and offers no command behind a shell escape; the staged ask says the same.
#   §KEPT     the kept place, the kept facts, then both, rewritten by hand to read delivered with plan,
#             log and binding untouched: the commit's refusal is the one before, word for word.
#   §JUDGED   a fact written by hand into the kept facts moves no door; written over it by its own verb, it admits.
#   §HONEST   one row each: close-out's archive, the bind verb, a new session id engaging, the step verb's
#             move down, a record written into the record folder, step 8's wipe of the state folder, and an
#             honest append that met a held lock: the run verifies clean and no commit is refused for a
#             change. A hand line beside the held append, or its bytes again once paid, is caught.
#   §SHUT     a Write, an Edit or a command that writes or deletes in the seal's home, deletes a directory
#             holding it, or reaches it through a link, is refused in one line, engaged or not; a read, a
#             command the reader cannot read, a sibling sharing the home's name and a verb's call are not.
#   §ACCEPT   accept is taken only on words a session the log bound as sealed typed, then the run is clean
#             and one line names the word and the change.
#   §ABANDON  abandon is taken only on words a session typed, and on them it ends the run.
#   §CARD-VOUCH  an approval vouches the plan its card drew, and refuses one changed since.
#   §AFTER    a later change is caught.
#   §JUDGE    the one judgment of a changed seal: refused, the ask staged, nothing kept; both callers ask it.
#   §WRITER-COMMIT  under a changed seal a writer's tree commits; the working branch and an unplaced commit do not.
#   §HELD-ACTS  the close, current, publish, the landing and a merge onto the working branch are held, naming the ask,
#   §HELD-WORDS  each in the one wording of what is held and what still moves.
#   §HELD     a living command's held fold, a planted step in it too, is what its processes are served; once the
#             command ends its directory is gone, and a copy under a dead pid serves a decider nothing.
#
# FIXTURE FIDELITY. Every world is a real `git init` in a scratch directory, with a real linked worktree
# where one is named; plan and log are real files changed by the shell commands a person would type.
#
# ANTI-VACUITY. Each absence read sits beside a presence read of the same thing in the same world: no seal
# in the tree's git directory beside one in the common directory, nothing run under a held lock beside the
# same command run once the holder is dead, the lock gone beside the lock planted.

set -uo pipefail
. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/seal.sh"

SB="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$SB"' EXIT
export GIT_CEILING_DIRECTORIES="$SB"
M="$SB/main"
mkdir -p "$M/.bionic/docs/plans/e" "$M/.bionic/docs/record/w" "$SB/outside"
git -C "$M" init -q && git -C "$M" -c user.email=t@example.com -c user.name=T commit -q --allow-empty -m seed
git -C "$M" worktree add -q "$SB/tree" 2>/dev/null
P="$M/.bionic/docs/plans/e/w.plan.md"
L="$M/.bionic/docs/record/w/run.log"
HOME_DIR="$M/.git/bionic-seal"
base() {  # the run as it stood when sealed: no seal, a two-line plan, a three-line log
  seal_remove "$P"
  printf '# plan\n| T1 | row |\n' > "$P"
  printf 'run/v1|ev=step|n=1|at=a\nrun/v1|ev=step|n=2|at=b\nrun/v1|ev=step|n=3|at=c\n' > "$L"
  seal_write "$P" "$L"
}
road() {  # <label> <expected line> <shell change> — seal the base run, make the change, verify
  local out rc
  base; eval "$3"
  out="$(seal_verify "$P")"; rc=$?
  expect_eq "$1: verify names it" "$2" "$out"
  expect_status "$1: verify exits 1" 1 "$rc"
}
LIB="${BIONIC_SCRIPTS_DIR}/payload/scripts/lib"
put() { RUN_LOG="${2:-$L}" bash -c '. "$1/log.sh" && log_append hand what=note "why=$2"' _ "$LIB" "$1"; }  # <why> [<log>] -> one tool line

section "HOME"
expect_eq "the main checkout's common directory is its .git" "$M/.git" "$(git_common_dir "$M")"
expect_eq "a linked worktree answers the same directory" "$M/.git" "$(git_common_dir "$SB/tree")"
expect_eq "a subdirectory answers it" "$M/.git" "$(git_common_dir "$M/.bionic/docs/plans/e")"
expect_eq "a path not made yet answers its nearest directory's" "$M/.git" "$(git_common_dir "$M/no/such/dir")"
out="$(git_common_dir "$SB/outside")"; rc=$?
expect_status "outside any repository it exits 1" 1 "$rc"
expect_empty "and prints nothing" "$out"
TP="$SB/tree/w.plan.md"; printf 'p\n' > "$TP"
seal_write "$TP" "$SB/tree/run.log"; rc=$?
expect_status "a run whose plan sits in a worktree is sealed" 0 "$rc"
expect_eq "its seal is in the common directory" 1 "$(ls "$HOME_DIR"/*.seal 2>/dev/null | wc -l | tr -d ' ')"
expect_eq "and not in the tree's own git directory" "" "$(find "$M/.git/worktrees" -name '*.seal')"
expect_eq "the seal names the plan by its canonical path" "plan=$TP" "$(grep '^plan=' "$HOME_DIR"/*.seal)"
ln -s "$SB/tree" "$SB/link"
expect_eq "the plan reached through a linked directory is the same seal" clean "$(seal_verify "$SB/link/w.plan.md")"
seal_remove "$TP"

section "SEAL"
out="$(seal_verify "$P")"; rc=$?
expect_eq "a run never sealed reads none" none "$out"
expect_status "and exits 2" 2 "$rc"
printf '# plan\n' > "$P"; : > "$L"
seal_write "$P" "$L"; rc=$?
expect_status "the first seal of an open run is written clean" 0 "$rc"
expect_eq "and says no seal stood before it" none "$SEAL_WAS"
S="$(ls "$HOME_DIR"/*.seal)"
expect_eq "the seal is plain text: what was vouched, the plan's digest and the log's length and digest" \
  "seal/v2|plan=$P|plan_sum=$(cksum < "$P")|log=$L|log_len=0|log_sum=$(cksum < /dev/null | cut -d' ' -f1)" \
  "$(paste -sd'|' - < "$S")"
expect_regex "and its key is made beside it, for its owner alone" '^-rw-------[@+.]? .* [0-9a-f]{32}$' "$(ls -l "$HOME_DIR/key") $(cat "$HOME_DIR/key")"
base; expect_eq "a sealed run that is unchanged verifies clean" clean "$(seal_verify "$P")"
expect_status "and exits 0" 0 "$(seal_verify "$P" >/dev/null; echo $?)"
road "the plan removed" "changed what=plan how=gone" 'rm "$P"'
road "the plan renamed off its name" "changed what=plan how=gone" 'mv "$P" "${P%.plan.md}.md"'
road "the plan edited in place" "changed what=plan how=changed" 'sed -i.bak "s/row/ROW/" "$P"'
road "a line added to the plan" "changed what=plan how=changed" 'printf "| T9 | x |\n" >> "$P"'
road "the log removed" "changed what=log how=gone" 'rm "$L"'
road "the log emptied" "changed what=log how=shortened" ': > "$L"'
road "the log's last line cut" "changed what=log how=shortened" 'sed -i.bak "\$d" "$L"'
road "a line added to the log by hand" "changed what=log how=added" 'printf "run/v1|ev=abandon|at=d\n" >> "$L"'
road "a byte of the log changed at its length" "changed what=log how=changed" 'sed -i.bak "s/n=2/n=9/" "$L"'
road "the log rewritten longer" "changed what=log how=changed" 'sed -i.bak "s/n=2/n=29/" "$L"'
seal_remove "$P"; rm -f "$L"; seal_write "$P" "$L"
printf 'run/v1|ev=step|n=9|at=z\n' > "$L"
expect_eq "a log made by hand where the seal had none reads added" "changed what=log how=added" "$(seal_verify "$P")"
base; printf 'run/v1|ev=step|n=9|at=d\n' >> "$L"
seal_write "$P" "$L"; rc=$?
expect_status "a write with no vouch over a standing seal exits 0" 0 "$rc"
expect_eq "and says a seal stood" stood "$SEAL_WAS"
expect_eq "and vouches for nothing: the hand line stays caught" "changed what=log how=added" "$(seal_verify "$P")"
put "an honest line"
expect_eq "a later honest append does not clear it" "changed what=log how=added" "$(seal_verify "$P")"
seal_write --vouch run "$P" "$L"; rc=$?
expect_status "the person's word seals the run as it stands" 0 "$rc"
expect_eq "and the run verifies clean" clean "$(seal_verify "$P")"
base; put "an honest line"; rc=$?
expect_status "an honest append to a sealed run exits 0" 0 "$rc"
expect_eq "so the run verifies clean" clean "$(seal_verify "$P")"
expect_regex "and the line carries its tag before its instant" '^run/v1\|ev=hand\|what=note\|why=an honest line\|seal=[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\|at=' \
  "$(tail -n 1 "$L")"
expect_eq "the check moved the vouched length over it" "log_len=$(wc -c < "$L" | tr -d ' ')" "$(grep -h '^log_len=' "$HOME_DIR"/w.plan.md.*.seal)"
printf 'seal/v1\nplan=%s\nplan_sum=%s\nlog=%s\nlog_len=0\nlog_sum=%s\nstate=clean\nwhat=\nhow=\n' "$P" "$(cksum < "$P")" "$L" "$_SEAL_EMPTY" \
  > "$(ls "$HOME_DIR"/w.plan.md.*.seal)"
expect_eq "a seal of the earlier shape is no seal" none "$(seal_verify "$P")"
base; printf '| T2 | new |\n' >> "$P"; seal_owe_plan "$P" "$(cksum < "$P")"
seal_write --vouch plan "$P" "$L"; rc=$?
expect_status "a plan write the hook admitted is vouched for" 0 "$rc"
expect_eq "so the run verifies clean" clean "$(seal_verify "$P")"
printf 'run/v1|ev=hand|at=f\n' >> "$L"
seal_write --vouch plan "$P" "$L"
expect_eq "vouching for the plan never vouches for a hand change to the log" "changed what=log how=added" "$(seal_verify "$P")"
rm "$P"; seal_write --vouch run "$P" "$L"; rc=$?
expect_status "a run whose plan is gone cannot be vouched for" 1 "$rc"
expect_eq "it stays changed, plan gone" "changed what=plan how=gone" "$(seal_verify "$P")"
expect_status "a seal that stands is seen standing" 0 "$(seal_stands "$P"; echo $?)"
seal_remove "$P"; rc=$?
expect_status "remove exits 0" 0 "$rc"
expect_eq "and the run reads none" none "$(seal_verify "$P")"
expect_status "and no seal is seen standing" 1 "$(seal_stands "$P"; echo $?)"
base; printf 'not a seal\n' > "$(ls "$HOME_DIR"/w.plan.md.*.seal)"
expect_status "a seal out of shape is seen as none" 1 "$(seal_stands "$P"; echo $?)"
expect_eq "as verify reads it" none "$(seal_verify "$P")"
expect_status "outside any repository there is no home to stand in" 2 "$(seal_stands "$SB/outside/x.plan.md"; echo $?)"
seal_remove "$P"; rm -f "$P"
expect_status "remove of a seal not there exits 0" 0 "$(seal_remove "$P"; echo $?)"
seal_write "$P" "$L"; rc=$?
expect_status "with no seal and no plan nothing is sealed" 2 "$rc"
expect_eq "and no seal file is left" "" "$(ls "$HOME_DIR"/*.seal 2>/dev/null)"
OP="$SB/outside/w.plan.md"; printf 'p\n' > "$OP"
seal_write "$OP" "$SB/outside/run.log"; rc=$?
expect_status "outside any repository nothing is sealed" 2 "$rc"
expect_eq "and the write says there is no home" nohome "$SEAL_WAS"
expect_eq "and verify says there is no home" nohome "$(seal_verify "$OP")"

section "LOCK"
base; printf 'run/v1|ev=step|n=9|at=d\n' >> "$L"
mkdir "$HOME_DIR/.reap"; printf '%s\n' "$$" > "$HOME_DIR/.reap/pid"
expect_true "a live holder's lock stands" test -d "$HOME_DIR/.reap"
# The wait is counted in the lock's own tries (one `sleep` between tries, at most 100 of them), not timed against a
# clock: a slow machine stretches each try, never their number. The wrapper only counts, then sleeps.
tries=0; sleep() { tries=$((tries + 1)); command sleep "$@"; }
S1="$(cat "$HOME_DIR"/w.plan.md.*.seal)"
t0=$SECONDS; seal_write --vouch run "$P" "$L"; rc=$?; waited=$((SECONDS - t0))
unset -f sleep
expect_status "a write meets a held lock and exits 75" 75 "$rc"
expect_true "it waited at least a second, then gave up by itself within the lock's 100 tries ($tries tries, $waited s)" \
  test "$waited" -ge 1 -a "$tries" -ge 1 -a "$tries" -le 100
expect_eq "and wrote nothing" "$S1" "$(cat "$HOME_DIR"/w.plan.md.*.seal)"
out="$(seal_verify "$P")"; rc=$?
expect_eq "verify meets it too and says busy" busy "$out"
expect_status "with exit 75" 75 "$rc"
sh -c 'exit 0' & dead=$!; wait "$dead"
printf '%s\n' "$dead" > "$HOME_DIR/.reap/pid"
seal_write --vouch run "$P" "$L"; rc=$?
expect_status "a dead holder's lock is taken over" 0 "$rc"
expect_eq "and the run is vouched for as it stands" clean "$(seal_verify "$P")"
expect_false "and the lock is let go" test -d "$HOME_DIR/.reap"
base
for i in 1 2 3 4 5 6 7 8; do put "racer $i" & done
wait
expect_eq "eight appends racing each other all landed" 11 "$(wc -l < "$L" | tr -d ' ')"
expect_eq "and the run verifies clean" clean "$(seal_verify "$P")"

wrapped() {  # <why> <wrap> -> the append made, the wrap run after its write
  { ( . "$LIB/log.sh"; eval "_sw_$(declare -f _wt_proofs_put)"; eval "_wt_proofs_put() { _sw__wt_proofs_put \"\$@\"; local r=\$?; $2; return \$r; }"
    RUN_LOG="$L" log_append hand what=note "why=$1" ) >/dev/null 2>&1; } 2>/dev/null
}
export LIB L; export -f wrapped
. "$(dirname "$0")/lib/wait.sh"
section "KILLED"
# fails-when: the tag is written in a second write after the line.
base; wrapped "a killed writer" 'bionic_id; kill -9 "${BIONIC_ID%%.*}"'
expect_eq "the killed appender's line is in the log" 1 "$(/usr/bin/grep -c '|why=a killed writer|' "$L")"
expect_eq "and the next check reads clean" clean "$(seal_verify "$P")"
section "NO-RESEAL"
# fails-when: a line's accounting is kept in the seal's file.
base; chmod a-w "$HOME_DIR"; put "a line the home could not take"; rc=$?; chmod u+w "$HOME_DIR"
expect_eq "an append with the home read-only exits 0 and lands" "0|1" "$rc|$(/usr/bin/grep -c '|why=a line the home could not take|' "$L")"
expect_eq "and the next check reads clean" clean "$(seal_verify "$P")"
section "ORPHAN-CHILD"
# fails-when: the check trusts who holds the lock.
base; rm -f "$SB/orphan".*
bash -c '( wrapped "an orphan" ": > \"$1.wrote\"; sleep 3"; : > "$1.done" ) & exit 0' _ "$SB/orphan" 2>/dev/null
expect_true "the orphan wrote its line, its parent gone" wait_for 10 test -f "$SB/orphan.wrote"
put "a second writer"; OC="$(seal_verify "$P")"; OD="$([ -f "$SB/orphan.done" ] && echo done || echo writing)"
expect_eq "both lines are in the log" "1|1" "$(/usr/bin/grep -c '|why=an orphan|' "$L")|$(/usr/bin/grep -c '|why=a second writer|' "$L")"
expect_eq "and the check made while the orphan still runs reads clean" "clean|writing" "$OC|$OD"
expect_true "the orphan finished" wait_for 10 test -f "$SB/orphan.done"
expect_eq "and the check after it reads clean" clean "$(seal_verify "$P")"
section "HAND-LINE"
# fails-when: a copied tool line is taken by its tag alone.
base; put "a tool line"; printf 'run/v1|ev=hand|what=note|why=by hand|at=d\n' >> "$L"
expect_eq "a line written by hand reads added" "changed what=log how=added" "$(seal_verify "$P")"
base; put "a tool line"; tail -n 1 "$L" >> "$L"
expect_eq "a tool line copied by hand is the same bytes, tag and all" "$(tail -n 2 "$L" | head -n 1)" "$(tail -n 1 "$L")"
expect_regex "and carries the tool's tag" '\|seal=[0-9.]+\|' "$(tail -n 1 "$L")"
expect_eq "and reads added" "changed what=log how=added" "$(seal_verify "$P")"
base; put "a tool line"; seal_verify "$P" >/dev/null; tail -n 1 "$L" >> "$L"
expect_eq "copied after the check vouched it, it reads added still" "changed what=log how=added" "$(seal_verify "$P")"

section "CLOSE"
# The archive moves a closed run's plan. A seal lifted BEFORE the move leaves nothing to read as a change; a seal left
# standing reads the move as a plan gone. The removal itself holds the lock, and a lock not had keeps the seal.
ARC="$M/.bionic/docs/plans/e/arch"; mkdir -p "$ARC"
base; mv "$P" "$ARC/w.plan.md"
expect_eq "a plan moved off a standing seal reads gone, the false alarm the removal comes before" "changed what=plan how=gone" "$(seal_verify "$P")"
mv "$ARC/w.plan.md" "$P"
base; seal_remove "$P"; rc=$?; mv "$P" "$ARC/w.plan.md"
expect_status "a seal removed, then the plan moved: the removal exits 0" 0 "$rc"
expect_eq "and the run reads none, not changed" none "$(seal_verify "$P")"
expect_eq "with no seal file left in the home" "" "$(ls "$HOME_DIR"/*.seal 2>/dev/null)"
mv "$ARC/w.plan.md" "$P"
base; mv "$P" "$ARC/w.plan.md"; seal_remove "$P"; rc=$?
expect_status "a seal whose plan is already moved is removed by its old path (its directory is there)" 0 "$rc"
expect_eq "and no seal file is left" "" "$(ls "$HOME_DIR"/*.seal 2>/dev/null)"
mv "$ARC/w.plan.md" "$P"
base
mkdir "$HOME_DIR/.reap"; printf '%s\n' "$$" > "$HOME_DIR/.reap/pid"
seal_remove "$P"; rc=$?
expect_status "a removal that meets a held lock exits 75" 75 "$rc"
expect_eq "and the seal is still there" 1 "$(ls "$HOME_DIR"/*.seal 2>/dev/null | wc -l | tr -d ' ')"
sh -c 'exit 0' & dead=$!; wait "$dead"
printf '%s\n' "$dead" > "$HOME_DIR/.reap/pid"
seal_remove "$P"; rc=$?
expect_status "the same removal once the holder is dead exits 0" 0 "$rc"
expect_eq "and the seal is gone" 0 "$(ls "$HOME_DIR"/*.seal 2>/dev/null | wc -l | tr -d ' ')"

section "PLAN"
# The write hook seals the plan in its after-arm, and only there. Each tool call is driven as Claude Code
# makes it: the before-arm's payload, then the tool's own effect on disk (done here by the shell, as the
# tool would), then the after-arm's payload. A call the before-arm denies, or whose tool never ran, has no
# after-arm, so it is driven with none.
. "$(dirname "$0")/lib/plan-fixture.sh"
GS_HOOK="$BIONIC_HOOKS_DIR/canonical-sdlc-governing-skill.sh"
R="$SB/proj"; mkdir -p "$R"; git -C "$R" init -q
SID=5e4d3c2b-1a09-4876-9b5c-4d3e2f1a0b9c
MK="$R/.bionic/tmp/engaged-$SID.state"
unbind() { mkdir -p "${MK%/*}"; printf 'plan=none\nengaged_at=2026-09-04T00:00:00Z\n' > "$MK"; }
unbind
RP="$R/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
plan_fixture "$RP" task "| T1 | 4 | build | the first build | implementor | — | — | 30 | REQ-1 | a.sh | — | — | pending |" >/dev/null
RP="$(cd "${RP%/*}" && pwd -P)/${RP##*/}"
BODY="$(cat "$RP")
| a line the orchestrator wrote |"
NP="${RP%/*}/wave-02-fixture.plan.md"
plan_fixture "$NP" task "| T1 | 4 | build | another build | implementor | — | — | 30 | REQ-1 | b.sh | — | — | pending |" >/dev/null
NBODY="$(cat "$NP")"; rm "$NP"
drive() {  # <event> <tool> <tool_input json> [<tool_response json> [<agent id>]] -> HOOK_RC, HOOK_ERR
  local in
  in=$(jq -n --arg s "$SID" --arg c "$R" --arg e "$1" --arg t "$2" --argjson i "$3" \
         --argjson r "${4:-null}" --arg a "${5:-}" \
    '{session_id:$s, cwd:$c, hook_event_name:$e, tool_name:$t, tool_input:$i}
     + (if $r == null then {} else {tool_response:$r} end) + (if $a == "" then {} else {agent_id:$a} end)')
  HOOK_RC=0
  HOME="$SB/home" CLAUDE_CODE_SESSION_ID="$SID" bash "$GS_HOOK" <<< "$in" > /dev/null 2> "$SB/hook.err" || HOOK_RC=$?
  HOOK_ERR="$(cat "$SB/hook.err")"
}
edit_input() { jq -n --arg p "$RP" --arg o "$1" --arg n "$2" '{file_path:$p, old_string:$o, new_string:$n, replace_all:false}'; }
apply_edit() { local b n="$2"; b="$(cat "$RP")"; printf '%s\n' "${b/"$1"/$n}" > "$RP"; }
seal_bytes() { cat "$R/.git/bionic-seal/"*.seal 2>/dev/null; }

after_arm_runs_for() {  # <tool> -> yes when hooks.json runs the write hook after that tool
  jq -r --arg t "$1" '[.hooks.PostToolUse[]? | select(any(.hooks[]?; .command | test("canonical-sdlc-governing-skill")))
    | .matcher | select(. as $m | $t | test("^(" + $m + ")$"))] | if length > 0 then "yes" else "no" end' \
    "$BIONIC_HOOKS_DIR/hooks.json"
}
expect_eq "hooks.json runs the write hook's after-arm for Write" yes "$(after_arm_runs_for Write)"
expect_eq "and for Edit" yes "$(after_arm_runs_for Edit)"
expect_eq "and not for Read" no "$(after_arm_runs_for Read)"

# The Write that creates a run's plan binds, and the bind appends its event to the log after the plan
# is sealed; that append is the appender's to seal, so here only the plan side is read.
WN=$(jq -n --arg p "$NP" --arg c "$NBODY" '{file_path:$p, content:$c}')
drive PreToolUse Write "$WN"
expect_status "the before-arm admits a new plan's first Write" 0 "$HOOK_RC"
printf '%s\n' "$NBODY" > "$NP"
drive PostToolUse Write "$WN" '{"type":"create"}'
expect_status "its after-arm exits 0" 0 "$HOOK_RC"
expect_eq "the Write that creates a plan binds the session" "plan=$NP" "$(head -1 "$MK")"
expect_eq "and seals the plan as written" "plan_sum=$(cksum < "$NP")" \
  "$(grep -h '^plan_sum=' "$R/.git/bionic-seal/${NP##*/}".*.seal 2>/dev/null)"
expect_regex "the bind's event is in the log" '^run/v1\|ev=bind\|' "$(/usr/bin/grep '^run/v1|ev=bind|' "$(plan_fixture_log "$NP")")"
expect_eq "and is sealed by the appender with the run, which verifies clean" clean "$(seal_verify "$NP")"
seal_remove "$NP"; unbind

# The fixture seals the run it plants; the seal is lifted so that the admit's own write, if any, is what reads.
seal_remove "$RP"
expect_eq "the planted run's seal is lifted" none "$(seal_verify "$RP")"
WI=$(jq -n --arg p "$RP" --arg c "$BODY" '{file_path:$p, content:$c}')
drive PreToolUse Write "$WI"
expect_status "the before-arm admits a Write over the plan" 0 "$HOOK_RC"
expect_eq "and seals nothing at its admit" none "$(seal_verify "$RP")"
printf '%s\n' "$BODY" > "$RP"
drive PostToolUse Write "$WI" '{"type":"update"}'
expect_status "the after-arm of the Write exits 0" 0 "$HOOK_RC"
expect_eq "an admitted Write leaves the plan sealed clean" clean "$(seal_verify "$RP")"

SUM0="$(cksum < "$RP")"
EI="$(edit_input "the first build" "the first build, edited")"
drive PreToolUse Edit "$EI"
expect_status "the before-arm admits an Edit of the plan" 0 "$HOOK_RC"
apply_edit "the first build" "the first build, edited"
expect_ne "the Edit changed the plan's bytes" "$SUM0" "$(cksum < "$RP")"
drive PostToolUse Edit "$EI" '{"filePath":"x"}'
expect_status "the after-arm of the Edit exits 0" 0 "$HOOK_RC"
expect_eq "an admitted Write then an admitted Edit leave the plan sealed clean" clean "$(seal_verify "$RP")"
expect_eq "an Edit seals and does not bind" "plan=none" "$(head -1 "$MK")"
expect_empty "and says nothing" "$HOOK_ERR"

S1="$(seal_bytes)"
DI="$(edit_input "governing-skill: canonical-sdlc" "")"
drive PreToolUse Edit "$DI"
expect_status "the before-arm denies an Edit that drops the governing skill" 2 "$HOOK_RC"
expect_nonempty "the seal stands before the denied Edit" "$S1"
expect_eq "a denied Edit with no after-arm leaves the seal as it was" "$S1" "$(seal_bytes)"
expect_eq "and the plan verifies clean" clean "$(seal_verify "$RP")"

EI2="$(edit_input "the first build, edited" "a build the tool never wrote")"
drive PreToolUse Edit "$EI2"
expect_status "the before-arm admits an Edit whose tool then never runs" 0 "$HOOK_RC"
expect_eq "an admitted Edit that never ran leaves the seal as it was" "$S1" "$(seal_bytes)"
expect_eq "and the plan verifies clean" clean "$(seal_verify "$RP")"

AI="$(edit_input "the first build, edited" "the first build, edited by an agent")"
drive PreToolUse Edit "$AI" "" a1b2c3
apply_edit "the first build, edited" "the first build, edited by an agent"
drive PostToolUse Edit "$AI" '{"filePath":"x"}' a1b2c3
expect_eq "a dispatched agent's admitted Edit is sealed too" clean "$(seal_verify "$RP")"
WU=$(jq -n --arg p "$RP" --arg c "$(cat "$RP")
| note |
" '{file_path:$p, content:$c}')
drive PreToolUse Write "$WU" "" a1b2c3
jq -j .content <<< "$WU" > "$RP"
drive PostToolUse Write "$WU" '{"type":"update"}' a1b2c3
expect_eq "an agent's Write over the plan is sealed" clean "$(seal_verify "$RP")"
expect_eq "and moves no binding" "plan=none" "$(head -1 "$MK")"

mkdir -p "$R/.git/bionic-seal/.reap"; printf '%s\n' "$$" > "$R/.git/bionic-seal/.reap/pid"
S2="$(seal_bytes)"
LI="$(edit_input "| note |" "| note, under a held lock |")"; drive PreToolUse Edit "$LI"
apply_edit "| note |" "| note, under a held lock |"
drive PostToolUse Edit "$LI" '{"filePath":"x"}'
expect_status "an after-arm whose seal meets a held lock still exits 0" 0 "$HOOK_RC"
expect_contains "and says the plan is not sealed" "not sealed" "$HOOK_ERR"
expect_eq "and the seal is as it was" "$S2" "$(seal_bytes)"
rm -rf "$R/.git/bionic-seal/.reap"
expect_eq "so its plan is owed beside the seal, and verifies clean" clean "$(seal_verify "$RP")"
printf '| hand |\n' >> "$RP"
expect_eq "and a hand edit after it is caught" "changed what=plan how=changed" "$(seal_verify "$RP")"

# The commit gate (hooks/bash-walls.sh) over a fresh run at step 5 bound to SID, whose log owes a fact,
# so every commit of it is refused for that (OWED) until a change to the run is refused for the change.
. "$(dirname "$0")/lib/bound-marker.sh"
G="$SB/gate"
world() {  # [<step>] -> a fresh run bound to SID at <step>, 5 when none is named
  rm -rf "$G"; mkdir -p "$G/.bionic/tmp"; git -C "$G" init -q
  git -C "$G" -c user.email=t@example.com -c user.name=T commit -q --allow-empty -m seed; git -C "$G" checkout -q -b wave/01-fixture
  GP="$(plan_fixture --current "${1:-5}" "$G/.bionic/docs/plans/epic-x/wave-x.plan.md" wave)"; GL="$(plan_fixture_log "$GP")"
  : > "$G/.bionic/tmp/engaged-$SID.state"; bound_marker "$G" "$SID" "$GP"; GM="$G/.bionic/tmp/engaged-$SID.state"
}
gate() {  # <command> -> GRC, GLINE: the hook's exit and the first line it printed
  GRC=0; jq -n --arg s "$SID" --arg c "$G" --arg x "$1" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse",
    tool_name:"Bash", tool_input:{command:$x}}' | HOME="$SB/home" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
    BIONIC_PLUGINS_DIR="$SB/np" bash "$BIONIC_HOOKS_DIR/bash-walls.sh" > /dev/null 2> "$SB/gate.err" || GRC=$?
  GLINE="$(head -1 "$SB/gate.err")"
}
gated() {  # <label> <expected first line> <change> [<command>] -- a fresh world, the change, then the command
  world; eval "$3"; gate "${4:-git commit -m x}"
  expect_status "$1: refused" 2 "$GRC"
  expect_eq "$1: by that line" "$2" "$GLINE"
}
REF="bionic: commit refused —"
OWED="$REF a fact this step owes is missing (record each fact named)"
PUSH="bionic: push refused — main is a protected branch here (push from your own terminal)"
PG="$REF the run's plan is gone (only the person can rule)"
PC="$REF the run's plan was changed outside the tool (only the person can rule)"
LG="$REF the run's log is gone (only the person can rule)"
LS="$REF the run's log was shortened outside the tool (only the person can rule)"
LA="$REF the run's log was added to outside the tool (only the person can rule)"
LC="$REF the run's log was changed outside the tool (only the person can rule)"

# A file-writing tool's call in the gate world, driven through the write hook's before and after arms (drive,
# above), with the tool's own effect made by the shell between them; a call the before-arm denies goes no further.
tool() {  # <Write|Edit> <file> <content | old> [<new>] -> the tool call, admitted and made, in the gate world
  local in
  if [ "$1" = Write ]; then in="$(jq -n --arg p "$2" --arg c "$3" '{file_path:$p, content:$c}')"
  else in="$(jq -n --arg p "$2" --arg o "$3" --arg n "$4" '{file_path:$p, old_string:$o, new_string:$n, replace_all:false}')"; fi
  R="$G" drive PreToolUse "$1" "$in"; TOOL_PRE="$HOOK_RC"; [ "$HOOK_RC" = 0 ] || return 0
  # bash 3.2 keeps the quotes of a quoted replacement in the text, so the new string goes in unquoted.
  if [ "$1" = Write ]; then printf '%s' "$3" > "$2"; else local b n="$4"; b="$(cat "$2")"; printf '%s\n' "${b/"$3"/$n}" > "$2"; fi
  R="$G" drive PostToolUse "$1" "$in" '{"type":"update"}'
}
gated "the plan edited by sed -i" "$PC" 'sed -i.bak "s/fixture plan/a plan/" "$GP"'
gated "a line redirected onto the plan" "$PC" 'printf "| T9 | x |\n" >> "$GP"'
gated "an admitted Write, then an admitted Edit of the plan" "$OWED" \
  'tool Write "$GP" "$(cat "$GP")
"; tool Edit "$GP" "One plan a fixture writes" "One plan the tool wrote"'
expect_status "and the write hook admitted the Edit" 0 "$TOOL_PRE"
gated "an Edit of the plan denied at the before-arm" "$OWED" 'tool Edit "$GP" "governing-skill: canonical-sdlc" ""'
expect_status "and the write hook denied it" 2 "$TOOL_PRE"
world; mkdir -p "$G/.git/bionic-seal/.reap"; printf '%s\n' "$$" > "$G/.git/bionic-seal/.reap/pid"
t0=$SECONDS; gate "git commit -m x"
expect_eq "a seal held past the wait refuses the commit, to be run again (in $((SECONDS - t0)) s)" \
  "$REF the run's seal could not be read (run the commit again)" "$GLINE"

section "BOUND"
gated "the run as sealed" "$OWED" ':'
gated "the plan removed" "$PG" 'rm "$GP"'
gated "the plan renamed off .plan.md" "$PG" 'mv "$GP" "${GP%.plan.md}.md"'
gated "the plan moved to another folder" "$PG" 'mkdir -p "$G/.bionic/docs/plans/epic-y"; mv "$GP" "$G/.bionic/docs/plans/epic-y/"'

section "MARKER"
gated "the engaged file removed: a commit" "$OWED" 'rm "$GM"'
gated "and a push to main" "$PUSH" 'rm "$GM"' 'git push origin main'
gated "the engaged file replaced by a link: a commit" "$OWED" 'rm "$GM"; ln -s "$SB/outside" "$GM"'
gated "and a push to main" "$PUSH" 'rm "$GM"; ln -s "$SB/outside" "$GM"' 'git push origin main'
gated "the engaged file removed and a step added to the log" "$LA" 'rm "$GM"; printf "run/v1|ev=step|n=9|at=z\n" >> "$GL"'
gated "the engaged file rewritten to no plan" "$OWED" 'printf "plan=none\n" > "$GM"'
gated "to no plan line" "$OWED" 'printf "engaged_at=x\n" > "$GM"'
DECOY='DP="$(plan_fixture --current 4 "$G/.bionic/docs/plans/epic-y/wave-y.plan.md" wave)"'
world; eval "$DECOY"; bound_marker "$G" "$SID" "$DP"; gate "git commit -m x"
expect_status "control: a session bound to the decoy at step 4 has its commit admitted" 0 "$GRC"
gated "to a decoy plan at step 4" "$OWED" "$DECOY"'; printf "plan=%s\n" "$DP" > "$GM"'

section "LOG"
gated "the log removed" "$LG" 'rm "$GL"'
gated "the log renamed" "$LG" 'mv "$GL" "$GL.old"'
gated "the log emptied" "$LS" ': > "$GL"'
gated "its last line cut" "$LS" 'sed -i.bak "\$d" "$GL"'
gated "a line of it rewritten in place" "$LC" 'sed -i.bak "1s/n=1/n=7/" "$GL"'
for l in 'ev=abandon' 'ev=step|n=9|delivered=x' 'ev=step|n=10' 'ev=step|n=3' 'ev=cancel|of=step' \
         'ev=proof|kind=review|result=pass|head=x' 'ev=approval|key=step5|by=x|said=y' 'ev=waiver|key=x|by=y'; do
  gated "a hand-appended ${l%%|*} line (${l#ev=})" "$LA" "printf 'run/v1|$l|at=z\n' >> \"\$GL\""
done

section "TOOLS"
gated "a Write of the engaged file to no plan" "$OWED" 'tool Write "$GM" "plan=none"'
gated "an Edit of it to a decoy" "$OWED" "$DECOY"'; tool Edit "$GM" "$GP" "$DP"'
gated "a Write of the log cut short" "$LS" 'tool Write "$GL" "$(head -2 "$GL")"'
gated "an Edit adding a step to the log" "$LA" 'tool Edit "$GL" "$(tail -1 "$GL")" "$(tail -1 "$GL")
run/v1|ev=step|n=9|delivered=x|at=z"'
expect_status "and the write hook admitted that Edit" 0 "$TOOL_PRE"

section "CHANGED"
sitrep_asks() { (cd "$G" && HOME="$SB/home" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
  bash "$BIONIC_HOOKS_DIR/session-poker.sh" sitrep 2>/dev/null) | /usr/bin/grep '^ask: '; }
SA='^ask: key=seal:changed holds=a commit on the working branch, .* title=changed run: .* blocks=yes waits=user$'
while IFS="|" read -r label first change <&3; do
  gated "$label" "${!first}" "$change"
  E="$(cat "$SB/gate.err")"
  expect_contains "$label: the refusal names the log" "Log:   $GL" "$E"
  expect_contains "$label: and the reply that accepts" "session-poker.sh accept '<their words>'" "$E"
  expect_contains "$label: and the reply that abandons" "session-poker.sh abandon '<their words>'" "$E"
  expect_regex "$label: the ask is in the log the seal names" '^run/v1\|ev=ask\|key=seal:changed\|' "$(cat "$GL" 2>/dev/null)"
  expect_regex "$label: the sitrep lists it" "$SA" "$(sitrep_asks)"
done 3<<'ROWS'
the log removed|LG|rm "$GL"
the plan removed|PG|rm "$GP"
the plan edited|PC|printf "| T9 | x |\n" >> "$GP"
a line of the log rewritten|LC|sed -i.bak "1s/n=1/n=7/" "$GL"
ROWS
section "CHANGED-WORDS"
# The refusal asks the person for a plain message and names the verb as the orchestrator's act; it
# never offers a command behind a shell escape, which the verb refuses when typed (lib/said.sh `user_said`).
world; eval 'rm "$GL"'; gate "git commit -m x"; E="$(cat "$SB/gate.err")"
expect_status "the changed-run refusal: refused" 2 "$GRC"
expect_contains "the refusal asks for the person's words as a plain message" "as a plain message" "$E"
expect_contains "and names the verb as the orchestrator's act, never the person's" "you run the verb, never the person" "$E"
expect_contains "and the verb carries their words" "session-poker.sh accept '<their words>'" "$E"
expect_no_regex "the refusal holds no command behind a shell escape" '(^|[ `])! *(bash|session-poker)' "$E"
expect_contains "the staged ask says the person rules by a plain message" "the person rules by a plain message" "$(cat "$GL")"
rm "$GP"
expect_regex "the ask of the changed log is listed still, with the plan then removed" "$SA" "$(sitrep_asks)"
section "PUT-BACK"
# fails-when: a catch is kept once made.
closes() { /usr/bin/grep -c '^run/v1|ev=ask|key=seal:changed|reply=' "$GL"; }   # -> the close lines of the run's seal ask
while IFS="|" read -r label first change <&3; do
  world; cp "$GP" "$SB/keep"; eval "$change"; gate "git commit -m x"
  expect_eq "$label: refused as changed, the ask open" "${!first}|0" "$GLINE|$(closes)"
  expect_regex "$label: the sitrep lists the ask" "$SA" "$(sitrep_asks)"
  cp "$SB/keep" "$GP"; gate "git commit -m x"
  expect_eq "$label, then written back: the commit is judged by the step, the ask closed by that check" "$OWED|1" "$GLINE|$(closes)"
  expect_eq "$label: the run reads clean" clean "$(seal_verify "$GP")"
  expect_eq "$label: and the sitrep lists no ask" "" "$(sitrep_asks)"
  gate "git commit -m x"; expect_eq "$label: a later commit closes nothing again" "$OWED|1" "$GLINE|$(closes)"
done 3<<'ROWS'
the plan edited|PC|printf "| T9 | x |\n" >> "$GP"
the plan removed|PG|rm "$GP"
ROWS
section "PUT-BACK-LOG"
# fails-when: writing the plan back vouches the log.
world; cp "$GP" "$SB/keep"; printf '| T9 | x |\n' >> "$GP"; printf 'run/v1|ev=step|n=9|at=z\n' >> "$GL"; gate "git commit -m x"
expect_eq "a plan and a log changed: the plan is named first" "$PC" "$GLINE"
cp "$SB/keep" "$GP"; gate "git commit -m x"
expect_eq "the plan written back: the commit is refused for the log" "$LA" "$GLINE"
expect_eq "and the run still reads the log added to" "changed what=log how=added" "$(seal_verify "$GP")"
expect_regex "with its ask still listed" "$SA" "$(sitrep_asks)"
section "KEPT"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/proof.sh"
export TMPDIR="$SB/kept"
# The place is kept first by a hook's own process outside a held command, never left to this shell's bind: a shell
# judges the place's directory once, and each world below takes that directory away under it, so a reader in this
# shell keeps no place after the first world.
kept() {  # <place|facts> -> each kept file of that kind (facts kept first by a reader, as the tick keeps them; the place by a process of its own, as a hook outside a command keeps it) made to read step 9, delivered, its key kept; then what it serves
  local f b
  if [ "$1" = facts ]; then ( _proof_facts "$GP" >/dev/null ); else bash -c '. "$1/proof.sh" && proof_step_held "$2"' _ "$LIB" "$GP" >/dev/null; fi
  for f in "$TMPDIR/bionic-$1-"*/*; do
    b="$(sed '2,$ { s/^n=5$/n=9/; s/|n=5|/|n=9|/; s/^state=open$/state=delivered/; }' "$f")" && printf '%s\n' "$b" > "$f"; done
  if [ "$1" = place ]; then proof_step_held "$GP"; else _proof_ask "$GP" reader_q_step "$GP"; fi
}
for k in place facts 'place facts'; do
  rm -rf "$TMPDIR"; mkdir -p "$TMPDIR"; world; gate "git commit -m x"; gate "git commit -m x"; E0="$(cat "$SB/gate.err")"
  expect_eq "the run as sealed, its kept $k: refused" "$OWED" "$GLINE"
  for f in $k; do expect_contains "the kept $f rewritten by hand serves delivered" state=delivered "$(kept "$f")"; done
  gate "git commit -m x"
  expect_eq "with the kept $k read delivered, the refusal is the one before, word for word" "$E0" "$(cat "$SB/gate.err")"
done
# The kept files rewritten by hand are this section's own: every world after it is built byte for byte as this one, so
# under the same key they would answer delivered to the hooks of the sections below, which read the kept place as a
# hook outside a command does. A held command does not write that file over, so it is taken away here.
rm -rf "$TMPDIR"; mkdir -p "$TMPDIR"

section "SHUT"
HL="bionic: write refused — this changes the seal's home (only the tool writes there)"
SHUT_ROWS="R|rm -rf .git/bionic-seal
R|rm .git/bionic-seal/w.plan.md.1-1.seal
R|printf x > .git/bionic-seal/new.seal
R|mv .git/bionic-seal ../away
R|cd .git && rm -rf bionic-seal
R|find .git/bionic-seal -delete
R|rm -rf .git
R|cp notes .git/bionic-seal/
R|rm -rf gl/bionic-seal
A|cat .git/bionic-seal/*
A|rm -rf .git/bionic-*
A|printf x > .git/bionic-seal-notes
A|rm -rf .git/hooks
A|bash hooks/session-poker.sh accept 'the .git/bionic-seal change is mine'
R|Write|.git/bionic-seal/new.seal
R|Edit|.git/bionic-seal/*.seal
R|Write|gl/bionic-seal/new.seal
A|Write|.git/bionic-seal-notes"
shut() {  # <engaged|unengaged> -> each row judged in a gate world of that kind: refused by HL, or admitted
  local want call arg line rc
  world; ln -s .git "$G/gl"; [ "$1" = engaged ] || { rm "$GM"; seal_binding_drop "$G" "$SID"; gate "git commit -m x"
    expect_status "the unengaged world: its commit is not judged" 0 "$GRC"; }
  while IFS="|" read -r want call arg <&3; do
    case "$call" in
      Write|Edit) set -- "$1" "$G"/$arg; arg="$2"
        if [ "$call" = Write ]; then tool Write "$arg" x; else tool Edit "$arg" state= state=; fi
        rc="$TOOL_PRE"; line="$(head -1 "$SB/hook.err")" ;;
      *) gate "$call"; rc="$GRC"; line="$GLINE" ;;
    esac
    if [ "$want" = A ]; then expect_status "$1, admitted: $call $arg" 0 "$rc"; continue; fi
    expect_status "$1, refused: $call $arg" 2 "$rc"; expect_eq "$1, by the home's line: $call $arg" "$HL" "$line"
  done 3<<< "$SHUT_ROWS"
}
shut engaged
shut unengaged
section "ACCEPT"
. "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/reader.sh"
CFG="$SB/cfg/projects/$(printf '%s' "$G" | sed 's/[^a-zA-Z0-9]/-/g')"; FX="$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move"
typed() {  # <sid> <prompt>... -> the session witnessed in the gate world, each prompt typed in its transcript
  local s="$1" t; shift; mkdir -p "$CFG"; printf 'cwd=%s\n' "$G" > "$G/.bionic/tmp/loaded-$s.state"
  cat "$FX/frame.jsonl" > "$CFG/$s.jsonl"; for t in "$@"; do jq -c --arg t "$t" '.message.content = $t' "$FX/typed.jsonl" >> "$CFG/$s.jsonl"; done
}
poke() { PRC=0; (cd "$G" && HOME="$SB/home" CLAUDE_CONFIG_DIR="$SB/cfg" CLAUDE_CODE_SESSION_ID="$SID" CLAUDE_PROJECT_DIR= \
  bash "$BIONIC_HOOKS_DIR/session-poker.sh" "$@") > "$SB/poke.out" 2>&1 || PRC=$?; }
O=0a1b2c3d-4e5f-4061-8a7b-9c0d1e2f3a4b; W1="I accept the run as it stands"; ADD='printf "run/v1|ev=hand|what=note|why=by hand|at=z\n" >> "$GL"'
other() { git -C "$G" config user.name T; typed "$SID" "a prompt of another matter"; typed "$O" "$W1"; bound_marker "$G" "$O" "$GP"; }
gated "a bind line of another session added by hand" "$LA" 'other; printf "run/v1|ev=bind|by=engage|session=%s|at=z\n" "$O" >> "$GL"'
poke accept "$W1"
expect_status "accept on words only a session that line names typed: refused" 1 "$PRC"
expect_contains "for the words, that session not read: the sealed log binds it not" "refused: $O (not bound as the run was sealed)" "$(cat "$SB/poke.out")"
poke accept "a thing nobody typed at all"
expect_status "accept on words no session typed: refused" 1 "$PRC"
expect_eq "and the run stays changed" "changed what=log how=added" "$(seal_verify "$GP")"
gated "a line added by hand, the other session's bind sealed" "$LA" 'other; bind_record_session "$GP" "$O" engage; eval "$ADD"'
expect_regex "the ask stands before the word" "$SA" "$(sitrep_asks)"
poke accept "$W1"
expect_status "accept on words a session the sealed log binds typed: taken" 0 "$PRC"
expect_eq "the run verifies clean" clean "$(seal_verify "$GP")"
expect_eq "and its ask is closed" "" "$(sitrep_asks)"
gate "git commit -m x"; expect_eq "the commit meets the run's own refusal" "$OWED" "$GLINE"
expect_eq "the log holds one line, the word and what it accepted" 1 \
  "$(/usr/bin/grep -c "^run/v1|ev=approval|key=seal|by=T|said=$W1|session=$O|what=log|how=added|seal=[0-9.]*|at=" "$GL")"

section "ABANDON"
W2="abandon the run here, it is done"
gated "a line added by hand" "$LA" "other; $ADD"
poke abandon "$W2"
expect_status "abandon on words no session typed: refused" 1 "$PRC"
expect_contains "for the words" "stand in no prompt the user typed" "$(cat "$SB/poke.out")"
expect_true "and the seal stands" seal_stands "$GP"
typed "$SID" "$W2"; poke abandon "$W2"
expect_status "abandon on words typed in this session: taken" 0 "$PRC"
expect_eq "the reader's step reads abandoned" state=abandoned "$(reader_main "$GP" step | tail -1)"
expect_status "the seal is gone" 1 "$(seal_stands "$GP"; echo $?)"
expect_eq "the log holds one abandon line, the word" 1 "$(/usr/bin/grep -c "^run/v1|ev=abandon|by=T|said=$W2|session=$SID|seal=[0-9.]*|at=" "$GL")"
gate "git commit -m x"; expect_status "and a commit is admitted as a closed run's" 0 "$GRC"
gated "the plan removed" "$PG" "other; rm \"\$GP\"; typed \"\$SID\" \"\$W2\""
poke abandon "$W2"
expect_status "a run whose plan is gone is abandoned on the word" 0 "$PRC"
gate "git commit -m x"; expect_status "and its commit is admitted" 0 "$GRC"
wl() { bash -c '. "$1/git-argv.sh" && . "$1/walls.sh" && _wall_poker_contract_verb "$2"; printf "%s|%s " "$?" "$_WALL_POKER_VERB"' \
  _ "$BIONIC_SCRIPTS_DIR/payload/scripts/lib" "bash hooks/session-poker.sh $1 'w'"; }
expect_eq "the walls read both as verbs of the run's record, and not the sitrep" "0|accept 0|abandon 1| " "$(wl accept; wl abandon; wl sitrep)"

section "CARD-VOUCH"
card() { (cd "$G" && CLAUDE_CODE_SESSION_ID="$SID" bash "$BIONIC_SCRIPTS_DIR/payload/scripts/card.sh" step3 "$GP") >/dev/null 2>&1; }
at3() { world 3; _SEAL_KEY=""; sed -i.bak '/ev=approval/d' "$GL"; seal_fixture "$GP" "$GL"; git -C "$G" config user.name T; typed "$SID" approved; }  # a new world, a new key
ED='printf "| T9 | x |\n" >> "$GP"'
at3; card; eval "$ED"; poke approve plan approved
expect_eq "a plan changed since its card: refused, nothing appended" "1|0" "$PRC|$(/usr/bin/grep -c 'ev=approval' "$GL")"
expect_contains "the card asked again" "card.sh step3" "$(cat "$SB/poke.out")"
card; poke approve plan approved; expect_eq "drawn again, approved and vouched" "0|clean" "$PRC|$(seal_verify "$GP")"
at3; eval "$ED"; gate "git commit -m x"; expect_eq "a plan the shell wrote is refused" "$PC" "$GLINE"
card; poke approve plan approved; gate "git commit -m x"
expect_eq "carded and approved, the commit check reads it clean" "0|clean|$OWED" "$PRC|$(seal_verify "$GP")|$GLINE"
section "AFTER"
eval "$ED"; expect_eq "changed after its approval" "changed what=plan how=changed" "$(seal_verify "$GP")"

section "HONEST"
CO="$(bash -c '. "$(dirname "$0")/lib/resolve-roots.sh"; require_helpers() { :; }; . "$(dirname "$0")/lib/regression-fixture.sh"
  . "$(dirname "$0")/lib/roster-row.sh"; . "$(dirname "$0")/close-out.prelude.sh"
  PS="$(mk_fixture honest)"; advance_to "$PS" 8; rm -f "$PS/$EPIC_REL"; run_close "$PS" run
  printf "%s|%s|%s" "$CO_RC" "$(. "$REPO_ROOT/payload/scripts/lib/seal.sh"; seal_verify "$PS/$PLAN_REL")" "$(gate_rc "$PS")"' \
  "$BIONIC_SCRIPTS_DIR/tests/honest" 2>/dev/null)"
expect_eq "close-out's archive: the close exits 0, no seal reads the archived plan gone, and a commit is admitted" "0|none|0" "$CO"
hold() { mkdir -p "$G/.git/bionic-seal/.reap"; printf '%s\n' "$$" > "$G/.git/bionic-seal/.reap/pid"; }
free() { rm -rf "$G/.git/bionic-seal/.reap"; }
engage_as() { jq -nc --arg s "$1" --arg c "$G" '{session_id:$s, cwd:$c, hook_event_name:"PreToolUse", tool_name:"Skill",
  tool_input:{skill:"bionic:canonical-sdlc"}}' | (cd "$G" && HOME="$SB/home" CLAUDE_CODE_SESSION_ID="$1" CLAUDE_PROJECT_DIR= \
  bash "$BIONIC_HOOKS_DIR/engage.sh" >/dev/null 2>&1); SID="$1"; }
t1md() { printf 'cat > %q <<X\n# T1: the build\nX\n' "${GL%/*}/T1.md"; }
SID0="$SID"; ADMIT=""
while IFS="|" read -r label rc first act <&3; do
  SID="$SID0"; world; eval "$act"; gate "git commit -m x"
  expect_eq "$label: the run verifies clean" clean "$(seal_verify "$GP")"
  expect_eq "$label: and the commit is judged by the step, not refused for a change" "$rc|${!first}" "$GRC|$GLINE"
done 3<<'ROWS'
the bind verb|2|OWED|poke bind "$GP"
a new session id engaging, as after a clear|2|OWED|engage_as 9a8b7c6d-5e4f-4a3b-8c2d-1e0f9a8b7c6d
the step verb's move down to 4|0|ADMIT|poke current 4
step 8's wipe of the state folder|2|OWED|rm -rf "$G/.bionic/tmp/"*
an honest append that met a held lock|2|OWED|hold; put "an honest line" "$GL"; free; HL="$(/usr/bin/grep -c "why=an honest line|" "$GL")"
a writer's record written into the record folder|2|OWED|gate "$(t1md)"; HD="$GRC"; eval "$(t1md)"
ROWS
SID="$SID0"
expect_eq "the held append's line is in the log, and the record's heredoc was admitted and written" "1|0|# T1: the build" \
  "${HL:-}|${HD:-}|$(head -1 "${GL%/*}/T1.md" 2>/dev/null)"
gated "a hand line beside an honest append that met the lock" "$LA" 'hold; put "an honest line" "$GL"; printf "run/v1|ev=step|n=9|at=z\n" >> "$GL"; free'
gated "the honest line's bytes appended again by hand once paid" "$LA" 'hold; put "an honest line" "$GL"; free; put "the next" "$GL"; tail -2 "$GL" | head -1 >> "$GL"'

section "JUDGED"
# fails-when: a kept-facts line by hand admits a commit, reaches publish, current 8 or the close, or refuses approve; or its verb's fact does not admit.
. "$(dirname "$0")/lib/roster-row.sh"; R='. "$1/run.sh" && . "$1/proof.sh" &&'; export LIB="$BIONIC_SCRIPTS_DIR/payload/scripts/lib" SB R
keep() { local f r='. "$1/proof.sh" && _proof_facts "$2"'; bash -c "$r" _ "$LIB" "$2" >/dev/null; for f in "$TMPDIR"/bionic-facts-*/*; do  # <lines> <plan> -> a reader that decides nothing keeps the fold, the lines go into it by hand under its key, and it serves them
  A="$1" awk '!d && $0 == "\036" { print ENVIRON["A"]; d = 1 } { print }' "$f" > "$SB/kf" && cat "$SB/kf" > "$f"; done; bash -c "$r" _ "$LIB" "$2"; }; export -f keep
up() { local g="git -C $G"; $g config user.name f; $g config user.email f@example.com; S0="$($g rev-parse HEAD)"; mkdir -p "$G/tests"; printf '.bionic/\n' > "$G/.gitignore"; printf 'true\n' > "$G/tests/a.test.sh"  # a runner, a real base, the working branch at the head
  printf '#!/bin/bash\nprintf "Gating suites: a.test.sh\\n  a.test.sh  \\342\\234\\223 PASS\\nGating: 1 passed, 0 failed\\n"\n' > "$G/tests/run.sh"; chmod +x "$G/tests/run.sh"; $g add -A; $g commit -qm work; H="$($g rev-parse HEAD)"; $g checkout -q -B wave/01-fixture; sed -i.bak "s/^base-sha: .*/base-sha: $S0/" "$GP" && rm "$GP.bak"; seal_fixture "$GP" "$GL"; }
rd() { local q="$1" t=bionic:critic c=""; [ "$q" != evidence ] || t=bionic:auditor; [ "$q" != structure ] || c="$(awk '/^- \*\*[a-z][a-z-]*\*\*/ { s = $0; sub(/^- \*\*/, "", s); sub(/\*\*.*$/, "", s); print "check: " s " PASS the build row is one line of a library and a one-row suite" }' "$BIONIC_SCRIPTS_DIR/payload/context/checks-structure.md")"$'\n'  # <question> -> a reader's passing record, its roster row, the review by its verb
  printf 'reviewed: %s..%s\nquestion: %s\nresult: pass\nscope: whole\n%s\nfindings: 0\n\nThe reader read the build row and found nothing.\n' "$S0" "$H" "$q" "$c" > "${GL%/*}/w-$q.md"; printf '%s|questions=%s\n' "$(roster_row_fixture session="$SID" name="w-$q" agent_id="a-w-$q" subagent_type="$t" launched_at=2026-10-01T00:00:00Z deliverable="${GL%/*}/w-$q.md")" "$q" >> "$G/.bionic/tmp/roster-$SID.state"; poke proof-add review "record/wave-x/w-$q.md" --question "$q" --reader "w-$q"; }
judged() {  # <label> <step> <setup> <kept lines> <the fact's verbs> -> refused; with the lines kept, refused word for word; admitted once the verbs wrote the fact over them
  local k; rm -rf "$TMPDIR"; mkdir -p "$TMPDIR"; world "$2"; up; eval "$3"; gate "git commit -m x"; gate "git commit -m x"; E0="$GRC|$(cat "$SB/gate.err")"; k="$(eval "$4")"
  expect_eq "$1: the run as sealed is refused, and the kept facts serve the lines given them by hand" "2|1" "${E0%%|*}|$(keep "$k" "$GP" | grep -cF "${k%%$'\n'*}")"; gate "git commit -m x"; expect_eq "$1: with the lines kept, refused word for word as before" "$E0" "$GRC|$(cat "$SB/gate.err")"; eval "$5"; gate "git commit -m x"; expect_status "$1: the fact its verb wrote over them: admitted" 0 "$GRC"; }
judged "Step 2's approval at 3, the person's approve over the kept line recorded" 3 : 'printf "run/v1|ev=approval|by=f|key=step2|said=approved|at=z\n"' 'typed "$SID" yes; poke approve step2 yes'
poke approve step2 yes; expect_eq "an approval the log holds is refused as recorded once, the log holding one" "1|1|1" "$PRC|$(/usr/bin/grep -c 'already holds the approval step2' "$SB/poke.out")|$(/usr/bin/grep -c '|ev=approval|key=step2|' "$GL")"
pah() { bash -c "$R${1:-}"' proof_approved_head "$2" release' _ "$LIB" "$GP"; }; expect_eq "publish's consent reads no release approval the kept facts alone serve, nor the one a plain read primed into its process's memory; the one its writer writes, it reads" "1|||$H" "$(keep "run/v1|ev=approval|key=release|by=intruder|head=$H|said=x|at=z" "$GP" | grep -c intruder)|$(pah)|$(pah ' _proof_facts "$2" >/dev/null;')|$(bash -c "$R"' proof_approval_event "$2" release by=f "head=$3" said=approved' _ "$LIB" "$GP" "$H" >/dev/null; pah)"
judged "a passing review of each question at 6" 6 'printf "fixture evidence\n" > "${GL%/*}/generic-evidence.md"; printf "run/v1|ev=proof|ac=AC-1.1|evidence=record/wave-x/generic-evidence.md|at=z\n" >> "$GL"; seal_fixture "$GP" "$GL"' 'for q in evidence adversarial structure; do printf "run/v1|ev=proof|kind=review|head=%s|question=%s|result=pass|scope=piece|reader=w-%s|evidence=record/wave-x/w-%s.md|at=z\n" "$H" $q $q $q; done' 'for q in evidence adversarial structure; do rd $q; done'
export BIONIC_GATE_DIR="$SB/gatedir" BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_SWAP_PCT=0; judged "the regression proof at 5" 5 : 'printf "run/v1|ev=proof|kind=regression|head=%s|evidence=record/wave-x/regression-run-%s.log|at=z\n" "$H" "$H"' 'poke regression-run; poke proof-add regression "${GL%/*}/regression-run-$H.log"'
rm -rf "$TMPDIR"; mkdir -p "$TMPDIR"; CK="$(bash -c '. "$(dirname "$0")/lib/resolve-roots.sh"; require_helpers() { :; }; for l in lib/regression-fixture.sh lib/roster-row.sh close-out.prelude.sh lib/bound-marker.sh; do . "$(dirname "$0")/$l"; done
  PS="$(mk_fixture kept)"; P="$PS/$PLAN_REL"; RL="$(/usr/bin/grep "|ev=proof|kind=regression|" "$PS/$LOG_REL")"; /usr/bin/grep -v "|ev=proof|kind=regression|" "$PS/$LOG_REL" > "$PS/l"; mv "$PS/l" "$PS/$LOG_REL"; seal_fixture "$P" "$PS/$LOG_REL"; bound_marker "$PS" kept-1 "$P"; ck() { (cd "$PS" && HOME="$SB_HOME" CLAUDE_PROJECT_DIR= BIONIC_CLAUDE_HOME="$SB_HOME/.claude" CLAUDE_CODE_SESSION_ID=kept-1 bash "$BIONIC_HOOKS_DIR/session-poker.sh" current 8 --check 2>&1; echo "rc=$?"); run_close "$PS" check; printf "%s\n" "$CO_OUT" | grep "^facts: "; }
  ck >/dev/null; E0="$(ck)"; k="$(keep "$RL" "$P" | grep -c "kind=regression")"; E1="$(ck)"; f="${RL#run/v1|ev=proof|}"; IFS="|" read -ra kv <<< "${f%|at=*}"; LOG_AT=2026-10-04T12:00:00Z bash -c "$R proof_event \"\${@:2}\"" _ "$LIB" "$P" "${kv[@]}"
  printf "%s|%s|%s|%s" "$k" "$(printf "%s\n" "$E0" | grep -c "would refuse\|^rc=0\|^facts: WOULD REFUSE")" "$([ "$E0" = "$E1" ] && echo same)" "$(ck | grep -c "would advance\|^rc=0\|^facts: every fact")"' "$BIONIC_SCRIPTS_DIR/tests/judged")"
expect_eq "with the regression proof given the kept facts by hand, current 8 --check and the close's facts refuse word for word; written by its writer, both admit" "1|3|same|3" "$CK"

section "HELD"
# fails-when: a command's held fold is served once the command that made it has ended, so a decider of a later command
# reads a fold an earlier one left; or a fold in the held directory of a living command is not what its processes are
# served, so the hold holds nothing. The held fold is planted with a step no event holds (n=9).
world
hd_step() { sed -n '2,$ s/.*|ev=step|n=\([0-9]*\)|.*/\1/p' "$1"/fold-* 2>/dev/null | sort -n | tail -1; }  # <held dir> -> the highest step its fold holds
hd_ask() {  # <held dir> -> the step a decider in a process of its own reads, BIONIC_HELD naming <held dir>
  BIONIC_HELD="$1" bash -c '. "$1/proof.sh" && _PROOF_FRESH=1 _proof_ask "$2" reader_q_step "$2" | sed -n "s/^n=//p"' _ "$LIB" "$GP" 2>/dev/null
}
HD="$( proof_hold_begin && _PROOF_FRESH=1 _proof_facts "$GP" >/dev/null || exit 1
  for f in "$BIONIC_HELD"/fold-*; do sed '2,$ s/|ev=step|n=5|/|ev=step|n=9|/' "$f" > "$f.t" && mv "$f.t" "$f"; done
  cp -Rp "$BIONIC_HELD" "$SB/held-copy"; printf '%s|%s|%s' "$(hd_step "$BIONIC_HELD")" "$(hd_ask "$BIONIC_HELD")" "$BIONIC_HELD"; proof_hold_end )"
sleep 0 & HD_PID=$!; wait "$HD_PID"; HD_DEAD="$TMPDIR/bionic-held-$HD_PID.copy"; rm -rf "$HD_DEAD"; mv "$SB/held-copy" "$HD_DEAD"
expect_eq "a process of a living command is served its command's held fold, the planted step with it" "9|9" "${HD%|*}"
expect_eq "once the command ends its held directory is gone, and a decider naming it reads the log" "absent|5" \
  "$([ -e "${HD##*|}" ] && echo there || echo absent)|$(hd_ask "${HD##*|}")"
expect_eq "a held directory whose command is dead, the planted fold in it, serves a decider nothing: it reads the log" "9|5" \
  "$(hd_step "$HD_DEAD")|$(hd_ask "$HD_DEAD")"
rm -rf "$HD_DEAD"

section "JUDGE"
# The one judgment of a changed seal that the commit gate folds and the publish verb reads its words from.
judge() {  # <fn> <seal line> -> the function's exit and the ask it staged, asked in a shell of its own
  ( . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/fold.sh"; . "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/walls.sh"
    BIONIC_SEAL_LINE="$2" BIONIC_SEAL_PLAN="$P" BIONIC_SEAL_LOG="$L" BIONIC_WALL_OWED=""
    "$1" publish >/dev/null 2>&1; printf '%s|%s\n' "$?" "${BIONIC_WALL_OWED%%$'\t'*}" )
}
PB="$SB/plan.sealed"; PCH="changed what=plan how=changed"
base; cp "$P" "$PB"; printf '| T9 | x |\n' >> "$P"
expect_eq "the plan changed by the shell reads changed" "$PCH" "$(seal_verify "$P")"
expect_eq "the changed run is refused, the ask staged" "2|seal:changed" "$(judge wall_run_seal "$PCH")"
cp "$PB" "$P"
expect_eq "the judgment keeps nothing: the plan put back reads clean" clean "$(seal_verify "$P")"
expect_eq "a seal held past the wait is refused, nothing staged" "2|" "$(judge wall_run_seal busy)"
expect_eq "a clean run is nothing to judge" "0|" "$(judge wall_run_seal clean)"
expect_ne "the commit gate folds the one judgment" 0 "$(/usr/bin/grep -c 'bionic_fold "$EVENT" wall_run_seal;' "$BIONIC_HOOKS_DIR/bash-walls.sh")"
expect_ne "the publish verb reads its words from it" 0 "$(/usr/bin/grep -c 'wall_seal_words "$SEAL_LINE"' "$BIONIC_HOOKS_DIR/poker/line.sh")"
CW='seal_write[ "]'
expect_ne "the seal is written by the verbs that vouch" 0 "$(/usr/bin/grep -cE "$CW" "$BIONIC_HOOKS_DIR/poker/proof.sh")"
expect_eq "and never by the judgment or its callers" 0 "$(cat "${BIONIC_SCRIPTS_DIR}/payload/scripts/lib/walls.sh" "$BIONIC_HOOKS_DIR/bash-walls.sh" "$BIONIC_HOOKS_DIR/poker/line.sh" | /usr/bin/grep -cE "$CW")"

section "WRITER-COMMIT"
# fails-when: the hold is keyed on the session, not the branch, so the writer's commit at step 4, which owes nothing, is held.
world 4; git -C "$G" worktree add -q -b wt/T1 "$SB/wt4"; echo x >> "$GL"; gate "cd $SB/wt4 || exit 1; git commit -m x"; W4="$GRC|$GLINE"
gate "git commit -m x"; expect_eq "under a changed seal at a step owing a commit nothing, a writer's commit in its tree exits 0; the working branch's is held" "0||2|$LA" "$W4|$GRC|$GLINE"
world;git -C "$G" worktree add -q -b wt/T1 "$SB/wt"; bound_marker "$G" closeout-1 "$GP"; echo x >> "$GL"
gate "cd $SB/wt || exit 1; git commit -m x"; expect_eq "a writer's commit in its own tree is judged by its step" "$OWED" "$GLINE"
gate "git commit -m x"; expect_eq "one on the working branch is held" "$LA" "$GLINE"; HO=("$(cat "$SB/gate.err")")
gate "cd $SB/wt; git commit -m x; git commit -m y"; expect_eq "and one the wall cannot place" "$LA" "$GLINE"
section "HELD-ACTS"
SID=closeout-1 gate "cd $SB/wt || exit 1; git commit -m close-out"
HO+=("$(cat "$SB/gate.err")"); for v in "current 6" publish; do poke $v; HO+=("$(cat "$SB/poke.out")"); done
HO+=("$(. "$LIB/line.sh"; _line_seal_held "$GP" "$G" T1; echo "rc=$?")")
n=(commit close current publish landing); for i in 0 1 2 3 4; do expect_contains "the ${n[i]} is held, naming the ask" seal:changed "${HO[i]}"; done
expect_match "the landing answers HELD, its row kept queued" 'HELD T1 — the run*rc=4' "${HO[4]}"
expect_ne "the landing's publish asks it" 0 "$(/usr/bin/grep -c '_line_seal_held "$plan"' "$LIB/line.sh")"
# fails-when: the seal is read for a commit alone, so a merge moves the working branch past the hold.
git -C "$SB/wt" -c user.email=t@e -c user.name=T commit -qm w --allow-empty; gate "git merge --ff-only wt/T1"; MG="$GRC|$(cat "$SB/gate.err")"
gate "cd $SB/wt || exit 1; git merge wave/01-fixture"; MW=$GRC; seal_fixture "$GP" "$GL"; gate "git merge --ff-only wt/T1"
expect_match "a writer's merge in its tree, and one under a clean seal, exit 0; a merge onto the working branch is held, naming the ask" '0|0|2|*seal:changed*' "$MW|$GRC|$MG"
section "HELD-WORDS"
HW="$(. "$LIB/fold.sh"; . "$LIB/walls.sh"; wall_seal_held)"
expect_regex "the words name what is held and what still moves" '^Held .*landing.*step advance.*publish.*close.*Still moving: a writer' "$HW"
for i in 0 1 2 3 4; do expect_contains "the ${n[i]} prints them" "$HW" "${HO[i]}"; done
expect_eq "from one function" 1 "$(/usr/bin/grep -r 'Still moving' "$BIONIC_HOOKS_DIR" "$LIB" | wc -l | tr -d ' ')"

finish
