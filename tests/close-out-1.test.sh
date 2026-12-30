#!/bin/bash
# tests/close-out-1.test.sh — payload/scripts/close-out.sh, part 1: 0 to E2E. Helpers: tests/close-out.prelude.sh.

set -uo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/close-out.prelude.sh"

co_hold_state() {  # <project> -> open|closed, the state of the run's latest hold:merge round; nothing when none
  bash -c '. "$1/run.sh" && . "$1/owed.sh" && owed_rounds hold:merge "$2" "$3"' _ "$REPO_ROOT/payload/scripts/lib" "$1/$PLAN_REL" "$1" 2>/dev/null \
    | tail -1 | cut -f3
}
lk_sum() {  # <project> -> one sum of every file under the project's .bionic and of the run's log, the close's lock left out
  { find "$1/.bionic" -type f ! -path '*/close.lock/*' 2>/dev/null | LC_ALL=C sort | while IFS= read -r f; do printf '%s ' "$f"; cksum < "$f"; done
    cksum < "$(co_log "$1")"; } | cksum | tr -d ' '
}
dp_close() {  # <project> <verb> [<option> <value>]... -> CO_OUT and CO_RC, as run_close with the options after the verb
  local proj="$1" verb="$2" f="$SANDBOX/co-out"; shift 2
  ( in_fixture "$proj" || exit 9
    HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO_ROOT/payload" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" \
      bash "$SCRIPT" "$proj/$PLAN_REL" "$verb" "$@" ) > "$f" 2>&1
  CO_RC=$?; CO_OUT="$(cat "$f")"; rm -f "$f"
}
seal_count() { ls "$1"/.git/bionic-seal/*.copy 2>/dev/null | wc -l | tr -d ' '; }
co_approve_release() {  # <project> <version> -> the person's yes to the release of <version>, in the run's log at the working branch's head
  local p="$1" h
  h="$(fixture_git "$p" rev-parse --verify -q "refs/heads/$(sed -n 's/^working-branch: //p' "$p/$PLAN_REL" | head -1)^{commit}")" || return 1
  bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_approval_event "$2" release by=fixture "head=$3" said=approved "version=$4"' \
    _ "$REPO_ROOT/payload/scripts/lib" "$p/$PLAN_REL" "$h" "$2" && seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
}
co_has() { [ -e "$1" ] && echo yes || echo no; }

setup_section "the closes several sections read, each run once"
# A check of a project at step 8, a close that delivers in an open epic over a dead holder's lock, a close that archives,
# run through a copy of the scripts whose two spies call the real functions on, and a close refused its release and then
# delivered with it. Sections read what each printed, its exit code and what it left; nothing after this section writes
# to the four projects, and a section that goes on from one copies it, so the sections run in any order.
CK="$(co_fixture co-check)"; advance_to "$CK" 8
mkdir -p "$CK/.bionic/docs/record/wave-01-fixture/briefs"; printf 'a brief\n' > "$CK/.bionic/docs/record/wave-01-fixture/briefs/T1.md"
CK_SUM="$(sha_of "$CK/$PLAN_REL")"
run_close "$CK" check; CK_RC="$CO_RC"; CK_OUT="$CO_OUT"

# The delivering close runs under a session bound to no run, whose scratch it must leave, after a close given the
# deploy's words on a run that names no target was refused, and over the lock a dead holder left.
DL="$(co_fixture co-done)"; advance_to "$DL" 8
dp_close "$DL" run --deployed "build 7"
DL_DP7="$CO_RC|$(contains "$CO_OUT" "names no deploy target")|$(branch_exists "$DL" wt/01-x)|$(co_step_answer "$DL" | sed -n 1p)"
DL_LOCK="$DL/.bionic/docs/record/wave-01-fixture/close.lock"; mkdir -p "$DL_LOCK"; printf '999999\n' > "$DL_LOCK/pid"
DL_H="$SANDBOX/co-done-tmp/bionic-scratch-$UID"; mkdir -p "$DL_H/ses-none/gone" "$DL_H/ses-none/open"
roster_row_fixture session=ses-none name=open agent_id=a1 >> "$DL/.bionic/tmp/roster-ses-none.state"
expect_eq "SEAL5: precondition: a copy stands" "1" "$(seal_count "$DL")"
TMPDIR="$SANDBOX/co-done-tmp" run_close_as ses-none "$DL" run; DL_RC="$CO_RC"; DL_OUT="$CO_OUT"

SPY_DIR="$SANDBOX/scripts-spy"; AR_SPY="$SANDBOX/seal-spy.log"
rm -rf "$SPY_DIR"; cp -R "$REPO_ROOT/payload/scripts" "$SPY_DIR"
cat >> "$SPY_DIR/lib/log.sh" <<'SPY'
eval "_spy_$(declare -f log_copy_drop)"
log_copy_drop() {
  printf 'remove: delivered-lines=%s\n' "$(grep -c '|ev=step|n=9|.*delivered=' "$SPY_LOGFILE" 2>/dev/null)" >> "$SPY_LOG"
  [ -e "$SPY_LOG.home" ] || cp "$SPY_LOGFILE" "$SPY_LOG.home" 2>/dev/null
  if [ -n "${SPY_HOLD:-}" ] && log_copy_of "$1"; then mkdir -p "${LOG_COPY_REC%/*}/.reap"; printf '%s\n' "$SPY_HOLD" > "${LOG_COPY_REC%/*}/.reap/pid"; fi
  _spy_log_copy_drop "$@"
}
SPY
cat >> "$SPY_DIR/lib/archive.sh" <<'SPY'
eval "_spy_$(declare -f archive_run)"
archive_run() {
  printf 'archive: seals=%s plan-present=%s\n' "$(ls "$(git -C "${1%/*}" rev-parse --absolute-git-dir)"/bionic-seal/*.copy 2>/dev/null | wc -l | tr -d ' ')" \
    "$(ls "${1%/*}"/*.plan.md 2>/dev/null | wc -l | tr -d ' ')" >> "$SPY_LOG"
  _spy_archive_run "$@"
}
SPY
SCRIPT_REAL="$SCRIPT"

# The archiving close: no epic keeps its plan, a working record stands, the plan's approved text is in the home, and a
# dead holder's lock stands on the copy of its log.
AR="$(co_fixture co-arch)"; advance_to "$AR" 8; rm -f "$AR/$EPIC_REL"; AR_ARCH="$SANDBOX/co-arch-archive"
mkdir -p "$AR/.bionic/docs/record/wave-01-fixture/briefs"; printf 'a brief\n' > "$AR/.bionic/docs/record/wave-01-fixture/briefs/T1.md"
expect_eq "SEAL0: precondition: the fixture's run has a copy of its log, one in its repository's common git directory" "1" "$(seal_count "$AR")"
approved_of() { bash -c '. "$1/seal.sh" && _seal_place "$2" && printf "%s" "${_SEAL_FILE%.seal}.approved"' _ "$REPO_ROOT/payload/scripts/lib" "$1"; }
SEAL_APP="$(approved_of "$AR/$PLAN_REL")"; cp "$AR/$PLAN_REL" "$SEAL_APP"
expect_true "SEAL0b: precondition: the plan's approved text stands in the home" test -f "$SEAL_APP"
sh -c 'exit 0' & SEAL_DEAD=$!; wait "$SEAL_DEAD"
mkdir "$AR/.git/bionic-seal/.reap"; printf '%s\n' "$SEAL_DEAD" > "$AR/.git/bionic-seal/.reap/pid"
run_close "$AR" check; AR_CK="$CO_OUT"
export SPY_LOG="$AR_SPY" SPY_LOGFILE="$(co_log "$AR")"; SCRIPT="$SPY_DIR/close-out.sh"
run_close "$AR" run; AR_RC="$CO_RC"
SCRIPT="$SCRIPT_REAL"; unset SPY_LOGFILE

# The releasing close: refused on a release holding a |, then run again on the release written plainly.
RL="$(co_fixture e2e-pipe)"; advance_to "$RL" 8
sed 's/^archive-root: /release: 1.2|3\narchive-root: /' "$RL/$PLAN_REL" > "$RL/$PLAN_REL.n" && mv "$RL/$PLAN_REL.n" "$RL/$PLAN_REL"
seal_fixture "$RL/$PLAN_REL" "$RL/$LOG_REL"
RL_SHA="$(sha_of "$RL/$PLAN_REL")"
run_close "$RL" run; RL_PIPE_RC="$CO_RC"; RL_PIPE_LEFT="$(sha_of "$RL/$PLAN_REL")/$(branch_exists "$RL" wt/01-x)"; RL_PIPE_HOLD="$(co_hold_state "$RL")"
sed 's/^release: 1\.2|3$/release: 1.2.3/' "$RL/$PLAN_REL" > "$RL/$PLAN_REL.n" && mv "$RL/$PLAN_REL.n" "$RL/$PLAN_REL"
seal_fixture "$RL/$PLAN_REL" "$RL/$LOG_REL"
RL_PLAIN_SHA="$(sha_of "$RL/$PLAN_REL")"
rl_read() { echo "$CO_RC|$(sha_of "$RL/$PLAN_REL")/$(branch_exists "$RL" wt/01-x)|$(co_hold_state "$RL")|$(co_step_answer "$RL" | sed -n 1p)|$(git -C "$RL" tag -l v1.2.3)"; }
run_close "$RL" run; RL_NONE="$(rl_read)"; RL_NONE_OUT="$CO_OUT"
co_approve_release "$RL" 1.2.2
run_close "$RL" run; RL_OTHER="$(rl_read)"; RL_OTHER_OUT="$CO_OUT"
co_approve_release "$RL" 1.2.3
run_close "$RL" run; RL_RC="$CO_RC"; RL_OUT="$CO_OUT"; RL_HOLD="$(co_hold_state "$RL")"; RL_DONE="$(rl_read)"

section "0 — the script refuses an unusable call"

P0="$(co_fixture p0)"; advance_to "$P0" 8
run_close "$P0" "fly"
expect_eq "0c: an unknown verb exits 2" "2" "$CO_RC"

ROWS04="| T1 | 4 | build | fixture writer one | implementor | — | 10 | AC-1 | file.txt | active | 04-T1 |
| T2 | 4 | build | fixture writer two | implementor | — | 10 | AC-1 | file.txt | active | 04-T2 |"

P0H="$(mk_census_fixture p0h "w51/04-fixit" "$ROWS04")"; advance_to "$P0H" 8
mk_census_branch "$P0H" wt/04-T1
mk_census_branch "$P0H" wt/04-T2
mk_census_branch "$P0H" wt/99-x   # a foreign branch — no row of this plan names it
mk_census_branch "$P0H" w51/04-fixit   # the working branch, holding both task branches
run_close "$P0H" check
expect_eq "0h: a w51-shaped working-branch is no longer refused in preflight" "0" "$CO_RC"
expect_eq "0i: …the census names exactly the registered trees, in table order" "yes" \
  "$(contains "$CO_OUT" "worktree-removed: wt/04-T1 wt/04-T2 (2 registered trees)")"
expect_eq "0j: …never the foreign, unregistered wt/99-x" "no" "$(contains "$CO_OUT" "wt/99-x")"

P0K="$(mk_census_fixture p0k "main" "$ROWS04")"; advance_to "$P0K" 8
mk_census_branch "$P0K" wt/04-T1
mk_census_branch "$P0K" wt/04-T2
run_close "$P0K" check
expect_eq "0k: working-branch: main is accepted, not refused" "0" "$CO_RC"
expect_eq "0k2: …and still censuses its registered trees" "yes" \
  "$(contains "$CO_OUT" "worktree-removed: wt/04-T1 wt/04-T2 (2 registered trees)")"

ROWS_EMPTY="| T1 | 4 | build | fixture writer one | implementor | — | 10 | AC-1 | file.txt | active | — |"
P0L="$(mk_census_fixture p0l "wave/01-fixture" "$ROWS_EMPTY")"; advance_to "$P0L" 8
run_close "$P0L" check
expect_eq "0l: a plan with no filled worktree cell does not refuse" "0" "$CO_RC"
expect_eq "0m: …and says so by name, not silently" "yes" \
  "$(contains "$CO_OUT" "census: no registered trees")"

ROWS_WT_SHAPED="| T1 | 4 | build | fixture writer one | implementor | — | 10 | AC-1 | file.txt | active | 01-T1 |"
P0S="$(mk_census_fixture p0s "topic/not-a-wave-branch" "$ROWS_WT_SHAPED")"; advance_to "$P0S" 8
run_close "$P0S" check
expect_eq "0s1: a registered table with the same branch shape is never refused for it" "0" "$CO_RC"

section "ANY-BRANCH — T11 (AC-9.2): a column-less TASK-scale plan closes on any working-branch"
# The fixture has no remote, so the integration branch read is the local main.
# fails-when: a working branch of no wave's shape is refused at task scale; run closes, or a row is landed as merged,
# while fix/x is not reachable from main; or close-out moves main.
PPR="$(mk_task_pr_fixture ppr "fix/x")"
PPR_MAIN="$(git -C "$PPR" rev-parse main)"
expect_eq "AB0: the fixture really is task-scale (so a pass here is not the wave refusal's absence)" "yes" \
  "$(grep -q '^scale: task$' "$PPR/$PLAN_REL" && echo yes || echo no)"
expect_eq "PR0: the fixture's fix/x is not reachable from main (so the hold is what is read)" "no" \
  "$(git -C "$PPR" merge-base --is-ancestor fix/x main && echo yes || echo no)"
run_close "$PPR" check
expect_eq "AB1: check on fix/x is not refused" "0" "$CO_RC"
expect_eq "AB2: …prints no shape refusal" "no" "$(contains "$CO_OUT" "shaped")"
expect_eq "AB3: …and says its census is empty by name" "yes" "$(contains "$CO_OUT" "census: no registered trees")"
expect_eq "PR1: check on an unmerged task-scale fix/x says the merge would refuse, naming no request" "0|yes" \
  "$CO_RC|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -q '^merge: WOULD REFUSE — fix/x @ [0-9a-f]* is not reachable from main (no pull request of fix/x against main is recorded)' && echo yes)"
run_close "$PPR" run
expect_eq "PR3: run holds (exit 0), saying fix/x is not reachable from main" "0|yes" \
  "$CO_RC|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -q 'fix/x @ [0-9a-f]* is not reachable from main' && echo yes)"
expect_eq "PR4: …and writes no continuation, the run's step still 8" "no|n=8" \
  "$([ -f "$PPR/$CONT_REL" ] && echo yes || echo no)|$(co_step_answer "$PPR" | sed -n 1p)"
expect_eq "PR6: …and merges nothing: main is where it was" "$PPR_MAIN" "$(git -C "$PPR" rev-parse main)"
git -C "$PPR" merge -q --no-ff -m "the pull request's merge" fix/x >/dev/null 2>&1
run_close "$PPR" run
expect_eq "PR7: once main holds fix/x the same run closes, its merge line the readback, its continuation written" "0|yes|yes" \
  "$CO_RC|$(contains "$CO_OUT" "merge: fix/x @ ")|$([ -f "$PPR/$CONT_REL" ] && echo yes || echo no)"
expect_eq "AB4: run on fix/x closes with rc 0" "0" "$CO_RC"
expect_eq "AB5: …prints no shape refusal" "no" "$(contains "$CO_OUT" "shaped")"

section "1 — AC-4.1: run performs the tail and the gate allows the commit"

P1="$(co_fixture p1)"; advance_to "$P1" 8
# The run's close row, whose record is the continuation the close itself writes.
awk '{ print } index($0, "| T2 | 4 | build |") == 1 { print "| T3 | 9 | close | the close | — | 10 | AC-1 | .bionic/docs/record/wave-01-fixture/continuation.md | record/wave-01-fixture/continuation.md |" }' \
  "$P1/$PLAN_REL" > "$P1/$PLAN_REL.c" && mv "$P1/$PLAN_REL.c" "$P1/$PLAN_REL" && seal_fixture "$P1/$PLAN_REL" "$P1/$LOG_REL"
co_landed() { bash "$REPO_ROOT/payload/scripts/reader.sh" "$1/$PLAN_REL" landed "$2" 2>/dev/null | /usr/bin/grep -c 'kind=close'; }  # <project> <row> -> its close landings
expect_eq "1.0c: the fixture's close row stands in the plan, not landed, its record not yet written" "1|0|no" \
  "$(/usr/bin/grep -c '^| T3 | 9 | close |' "$P1/$PLAN_REL")|$(co_landed "$P1" T3)|$([ -e "$P1/$CONT_REL" ] && echo yes || echo no)"
expect_eq "1.0: the fixture starts with three entries under .bionic/tmp/" "3" "$(tmp_entries "$P1")"
P1_SUM0="$(sha_of "$P1/$PLAN_REL")"
P1_H="$SANDBOX/p1-tmp/bionic-scratch-$UID"; mkdir -p "$P1_H/fixture/gone" "$P1_H/fixture/open" "$P1_H/ses-2/x"
roster_row_fixture session=fixture name=open agent_id=a1 >> "$P1/.bionic/tmp/roster-fixture.state"
( in_fixture "$P1" || exit 1; . "$CO_HERE/lib/bound-marker.sh" || exit 1; bound_marker "$P1" fixture "$P1/$PLAN_REL" ) >/dev/null 2>&1
# Both task branches landed, their trees removed: each standing tree fact names its branch and holds no path.
fixture_git "$P1" branch wt/01-y wave/01-fixture
printf 'run/v1|ev=tree|row=%s|path=|branch=wt/%s|base=|by=%s|why=removed|at=2026-09-14T00:30:00Z\n' T1 01-x T1 T2 01-y T2 >> "$(co_log "$P1")"
# Sessions this project knows: ses-dead by its roster here, ses-bound and ses-live by their binds in the run's log;
# ses-live's stand-in CLI file names this suite's own process, so it reads live. ses-2 the project never knew.
: > "$P1/.bionic/tmp/roster-ses-dead.state"
printf 'run/v1|ev=bind|session=%s|by=write|at=2026-09-14T00:31:00Z\n' ses-bound ses-live >> "$(co_log "$P1")"
seal_fixture "$P1/$PLAN_REL" "$P1/$LOG_REL"
mkdir -p "$P1_H/ses-dead/x" "$P1_H/ses-bound/x" "$P1_H/ses-live/x" "$SB_HOME/.claude/sessions"
jq -n --argjson p "$$" --arg t "$(LC_ALL=C TZ=UTC0 ps -o lstart= -p "$$" | awk '{ $1 = $1; print }')" --arg c "$P1" \
  '{pid: $p, sessionId: "ses-live", procStart: $t, cwd: $c}' > "$SB_HOME/.claude/sessions/$$.json"
# A worktree whose folder was removed by hand leaves an entry git lists as prunable.
fixture_git "$P1" worktree add -q --detach "$SANDBOX/p1-hand-tree" >/dev/null 2>&1; rm -rf "$SANDBOX/p1-hand-tree"
p1_prunable() { fixture_git "$P1" worktree list --porcelain 2>/dev/null | /usr/bin/grep -c '^prunable' | tr -d ' '; }
expect_eq "1.1: before the close both task branches stand and one worktree entry is prunable" "yes|yes|1" \
  "$(branch_exists "$P1" wt/01-x)|$(branch_exists "$P1" wt/01-y)|$(p1_prunable)"
P1_BX="$(fixture_git "$P1" rev-parse wt/01-x)"; P1_BY="$(fixture_git "$P1" rev-parse wt/01-y)"
TMPDIR="$SANDBOX/p1-tmp" run_close_as fixture "$P1" run
rm -f "$SB_HOME/.claude/sessions/$$.json"

expect_eq "1a: run exits 0" "0" "$CO_RC"
# fails-when: the close row is landed before the continuation is written, where its record does not yet stand.
expect_eq "1b: AC-30.1 — the close lands its own row once the continuation, its record, is written: one landing, named on a rows-landed line" "1|yes" \
  "$(co_landed "$P1" T3)|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -q '^rows-landed: T3 at ' && echo yes || echo no)"
expect_eq "1c: …written after the continuation's line and before step 9's" "continuation rows-landed step9" \
  "$(printf '%s\n' "$CO_OUT" | awk '/^continuation: / { o = o " continuation" } /^rows-landed: T3 / { o = o " rows-landed" } /^step9: / { o = o " step9" } END { print substr(o, 2) }')"
expect_eq "1e: …and no task branch of the run remains, each read from a tree fact that holds no path" "" \
  "$(fixture_git "$P1" for-each-ref --format='%(refname)' refs/heads/wt/)"
expect_eq "1e2: …the close names both as deleted, in one line" "yes" "$(contains "$CO_OUT" "worktree-removed: wt/01-x, wt/01-y")"
# fails-when: the close deletes task branches and prints no way back, one a branch cannot run alone, a commit other than the branch
# stood at, or a command that does not put the branch back as printed.
P1_UNDO="$(printf '%s\n' "$CO_OUT" | sed -n 's/^close-out: undo: //p')"
p1_undoes() { printf '%s\n' "$P1_UNDO" | /usr/bin/grep -qxF "$1" && echo yes; }
expect_eq "1e3: …and prints its way back: a line of words, then a command a deleted branch, with the commit it stood at" "3|0|yes|yes" \
  "$(printf '%s\n' "$P1_UNDO" | /usr/bin/grep -c .)|$(printf '%s\n' "$P1_UNDO" | sed -n 1p | /usr/bin/grep -c 'git ')|$(p1_undoes "git branch wt/01-x $P1_BX")|$(p1_undoes "git branch wt/01-y $P1_BY")"
P1_BACK="$SANDBOX/p1-back"; rm -rf "$P1_BACK"; cp -R "$P1" "$P1_BACK"
P1_GONE="$(branch_exists "$P1_BACK" wt/01-x)|$(branch_exists "$P1_BACK" wt/01-y)"
while IFS= read -r p1_cmd; do ( cd "$P1_BACK" && eval "$p1_cmd" ) >/dev/null 2>&1; done <<< "$(printf '%s\n' "$P1_UNDO" | /usr/bin/grep '^git branch ')"
expect_eq "1e4: …and each command, run alone as printed in a copy of the world, puts its branch back at its commit" "no|no|$P1_BX|$P1_BY" \
  "$P1_GONE|$(fixture_git "$P1_BACK" rev-parse wt/01-x 2>/dev/null)|$(fixture_git "$P1_BACK" rev-parse wt/01-y 2>/dev/null)"
expect_eq "1f: …and git lists no prunable worktree entry, the close naming what it pruned" "0|yes" \
  "$(p1_prunable)|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -q '^worktrees-pruned: [1-9][0-9]* dead worktree entr' && echo yes)"
expect_eq "1g: …and .bionic/tmp/ is empty afterwards (REQ-1: this fixture's ids read as dead, so nothing is spared — §tmp-spares below covers a live one)" "0" "$(tmp_entries "$P1")"
p1_has() { [ -e "$P1_H/$1" ] && echo yes || echo no; }
expect_eq "1h: …and the closing session's closed agent's scratch folder is gone, its open agent's stays, and a session the project never knew is untouched" "no|yes|yes" "$(p1_has fixture/gone)|$(p1_has fixture/open)|$(p1_has ses-2/x)"
expect_eq "1h1: …the scratch of the dead sessions it knows, by its roster and by the run's binds, is gone, and the live one's is kept" "no|no|yes" \
  "$(p1_has ses-dead)|$(p1_has ses-bound)|$(p1_has ses-live/x)"
expect_eq "1h1b: …and the wipe's line counts the two dead sessions' scratch" "yes" "$(contains "$CO_OUT" "the scratch of 2 dead session(s) deleted under ")"
expect_eq "1j: …and the file is there, non-empty" "yes" \
  "$([ -s "$P1/$CONT_REL" ] && echo yes || echo no)"
expect_eq "1l: …and it leaves the orchestrator's unknowns marked" "yes" \
  "$(contains "$(cat "$P1/$CONT_REL")" "<fill")"
HO_REL="$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$P1/$PLAN_REL" handoff 2>/dev/null | sed -n 's/^path=//p')"
expect_eq "1r2: …under the file's kind line" "bionic-handoff/v1" "$(sed -n 1p "$P1/$HO_REL" 2>/dev/null)"
expect_eq "1r3: …whose last line is the one door, naming the file" "/bionic:canonical-sdlc $HO_REL" "$(tail -1 "$P1/$HO_REL" 2>/dev/null)"
expect_eq "1r4: …and the run's log names the run's file in the handoffs folder" "yes" \
  "$([[ "$HO_REL" == .bionic/docs/record/handoffs/*-wave-01-fixture.md ]] && echo yes || echo "no: $HO_REL")"
expect_eq "1ae: run_open now reads the plan as CLOSED" "1" "$(run_open_rc "$P1/$PLAN_REL")"
expect_eq "1ag: AC-4.1 — the real bash-walls.sh allows the close-out commit" "0" "$(gate_rc "$P1")"
expect_eq "1ai: …and the run directory stayed, the epic being open" "yes" \
  "$([ -f "$P1/$PLAN_REL" ] && echo yes || echo no)"

expect_eq "1aj: the close writes nothing into the plan: its sum is the same before and after" "$P1_SUM0" "$(sha_of "$P1/$PLAN_REL")"
P1_S8="$(co_step_answer "$P1" 8)"
expect_eq "1ak: the step answer at the close's step 8 carries what it cleaned" "n=8|done|yes|yes|state=open" \
  "$(printf '%s\n' "$P1_S8" | sed -n 1p)|$(printf '%s\n' "$P1_S8" | sed -n 's/^cleanup=//p')|$(contains "$P1_S8" "tmp-wiped=4 entries under ")|$(contains "$P1_S8" "tasks-completed=$TASKS_WORDS")|$(printf '%s\n' "$P1_S8" | tail -1)"
P1_S9="$(co_step_answer "$P1")"
expect_eq "1al: …and after the close it carries the delivery and the archive's line, the run delivered" "n=9|yes|yes|state=delivered" \
  "$(printf '%s\n' "$P1_S9" | sed -n 1p)|$(contains "$P1_S9" "delivered=")|$(contains "$P1_S9" "archived=bionic: archive")|$(printf '%s\n' "$P1_S9" | tail -1)"
expect_eq "1al2: …the archive's line naming the plan kept, its open epic the reason" "yes" \
  "$(contains "$P1_S9" "archived=bionic: archive kept $(cd "$P1" && pwd -P)/$PLAN_REL — the epic epic-fx is open (epic.plan.md)")"

# A close run under a session bound to no run, or to another run's plan, sweeps none of that session's scratch.
expect_eq "1h2-none: a close under a session bound to no run reaches the wipe and leaves that session's folders, closed-looking or not" "0|yes|yes|yes" \
  "$DL_RC|$(contains "$DL_OUT" "tmp-wiped: ")|$(co_has "$DL_H/ses-none/gone")|$(co_has "$DL_H/ses-none/open")"
PS="$(co_fixture p1-other)"; advance_to "$PS" 8
PS_H="$SANDBOX/p1-other-tmp/bionic-scratch-$UID"; mkdir -p "$PS_H/ses-other/gone" "$PS_H/ses-other/open"
roster_row_fixture session=ses-other name=open agent_id=a1 >> "$PS/.bionic/tmp/roster-ses-other.state"
( in_fixture "$PS" || exit 1; . "$CO_HERE/lib/bound-marker.sh" || exit 1
  bound_marker "$PS" ses-other "$PS/.bionic/docs/plans/epic-fx/epic.plan.md" ) >/dev/null 2>&1
TMPDIR="$SANDBOX/p1-other-tmp" run_close_as ses-other "$PS" run
expect_eq "1h2-other: …and so does a close under a session bound to another run's plan" "0|yes|yes|yes" \
  "$CO_RC|$(contains "$CO_OUT" "tmp-wiped: ")|$(co_has "$PS_H/ses-other/gone")|$(co_has "$PS_H/ses-other/open")"

PA_TO="$(printf '%s\n' "$AR_CK" | awk -v r="/$PLAN_REL -> " 'index($0, "archived: would move ") == 1 && index($0, r) { print substr($0, index($0, r) + length(r)) }')"
PA_MOVED="$(find "$AR_ARCH" -name "${PLAN_REL##*/}" -type f 2>/dev/null | head -1)"
expect_eq "1am0: the preview named the plan's place in the archive, and the close put it there" "yes|yes" \
  "$([ -n "$PA_TO" ] && echo yes || echo no)|$(co_has "$PA_TO")"
expect_eq "1am: the close archives: rc 0, the plan in the archive and gone from the project" "0|yes|no" \
  "$AR_RC|$([ -n "$PA_MOVED" ] && echo yes || echo no)|$(co_has "$AR/$PLAN_REL")"
expect_eq "1an: the project's log holds the archive's field on the delivery's step; the archive holds the run's working records and the project its log" "yes|yes|yes|no|yes" \
  "$(contains "$(co_step_answer "$AR" 9)" "archived=bionic: archived ")|$(contains "$(co_step_answer "$AR" 9)" "delivered=")|$(co_has "$AR_ARCH/${AR##*/}/.bionic/docs/record/wave-01-fixture/briefs/T1.md")|$(co_has "$AR/.bionic/docs/record/wave-01-fixture/briefs")|$(co_has "$AR/$LOG_REL")"
# closed-form and the landing report read the plan at its place, so the archived plan stands there while they read, and
# then goes again.
mkdir -p "$AR/${PLAN_REL%/*}"; cp "$PA_MOVED" "$AR/$PLAN_REL"
PA_HO="$(sed -n 's/^resume point: NONE — DELIVERED at \([^;]*\);.*/\1/p' "$AR"/.bionic/docs/record/handoffs/*-wave-01-fixture.md 2>/dev/null | head -1)"
run_close "$AR" closed-form
PA_CF="$(printf '%s\n' "$CO_OUT" | sed -n 's/^resume point: NONE — DELIVERED at \([^;]*\);.*/\1/p')"
PA_HH="$(hh_report "$AR" --hand-holds | sed -n 's/^hand-holds window: .*until \([^ ]*\) (delivered:).*/\1/p')"
rm -f "$AR/$PLAN_REL"
expect_regex "1ao: the handoff file names the delivery's instant to the second" '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$PA_HO"
expect_eq "1ap: …and closed-form and the landing report's window read that one instant" "$PA_HO|$PA_HO" \
  "$PA_CF|$(printf '%s' "$PA_HH" | sed -E 's/^([0-9-]+T[0-9]{2}:[0-9]{2})Z$/\1:00Z/')"
pa_step() { bash -c '. "$1/run.sh" && . "$1/proof.sh" && proof_step_event "$2" 9 delivered=x' _ "$REPO_ROOT/payload/scripts/lib" "$1" >/dev/null 2>&1; echo $?; }
PA_LOG="$SANDBOX/p-log/.bionic/docs/record/wave-01-fixture/run.log"; mkdir -p "${PA_LOG%/*}"; cp "$(co_log "$AR")" "$PA_LOG"
expect_eq "1ar: the step's writer takes a run's log that is there, and refuses one that is not, making no directory" "0|2|no" \
  "$(pa_step "$PA_LOG")|$(pa_step "$SANDBOX/p-none/record/w/run.log")|$(co_has "$SANDBOX/p-none")"

PS="$(co_fixture p-again)"
printf 'run/v1|ev=step|n=8|cleanup=done|tmp-wiped=7 entries under the first close|tasks-completed=%s|at=2026-10-04T12:30:00Z\n' "$TASKS_WORDS" >> "$(co_log "$PS")"
seal_fixture "$PS/$PLAN_REL" "$PS/$LOG_REL"
run_close "$PS" run
expect_eq "1aq: the second close delivers on the step 8 that stood, its wipe kept: one step 8 in the log" "0|yes|1|n=9" \
  "$CO_RC|$(contains "$(co_step_answer "$PS" 8)" "tmp-wiped=7 entries under the first close")|$(grep -c '|ev=step|n=8|' "$(co_log "$PS")")|$(co_step_answer "$PS" | sed -n 1p)"

# co_close_archived is read out of the script and run over the test's log, its step writer a stub.
ca_run() {  # <the lines the writer appends> -> the function's exit
  mkdir -p "$SANDBOX/ca"; : > "$SANDBOX/ca/run.log"
  CA_LINES="$1" bash -c 'eval "$(awk "index(\$0, \"co_close_archived() {\") == 1 { p = 1 } p { print } p && /^}/ { exit }" "$1/close-out.sh")"
    . "$1/lib/reader.sh" || exit 9
    _co_refuse() { exit 2; }; proof_step_event() { printf "%s\n" "$CA_LINES" >> "$1"; }
    PLAN="${2%/*}/plans/x.plan.md"; CO_DELIVERED_AT=""; CO_DELIVERED=x; ARCHIVED_LINE=y
    co_close_archived "$2"' _ "$REPO_ROOT/payload/scripts" "$SANDBOX/ca/run.log" >/dev/null 2>&1; echo $?
}
CA_ARCH='run/v1|ev=step|n=9|delivered=x|archived=bionic: archived|at=2026-10-04T12:05:00Z'
expect_eq "1as: the archive's step passes alone, after a line of another family carrying ev=step, and with its fields in another order; another step written after it refuses" "0|0|0|2" \
  "$(ca_run "$CA_ARCH")|$(ca_run "$CA_ARCH"$'\n''note|ev=step|n=7|x=1')|$(ca_run 'run/v1|n=9|delivered=x|archived=bionic: archived|at=2026-10-04T12:05:00Z|ev=step')|$(ca_run "$CA_ARCH"$'\n''run/v1|ev=step|n=8|cleanup=done|at=2026-10-04T12:06:00Z')"

section "2 — an unmerged task branch is kept and named, and the close goes on"
# fails-when: the unmerged branch is passed to `branch -D` with the merged one, or an unmerged branch refuses the close;
# a foreign wave's unreached wt/07-z is named, judged or deleted.
P2="$(co_fixture p2)"; advance_to "$P2" 8
add_unreached_branch "$P2"; add_foreign_unreached_branch "$P2"
run_close "$P2" check
expect_eq "2a: check names the merged branch run deletes and the unmerged one it keeps" "0|yes" \
  "$CO_RC|$(contains "$CO_OUT" "worktree-removed: wt/01-x (2 registered trees); kept, not merged into wave/01-fixture: wt/01-y")"
expect_eq "2l: …never naming the foreign wt/07-z" "no" "$(contains "$CO_OUT" "wt/07-z")"
expect_eq "2k: with no wt/01-y, the census line names exactly the one registered tree in reach" "yes" \
  "$(contains "$CK_OUT" "worktree-removed: wt/01-x (1 registered tree)")"
run_close "$P2" run
expect_eq "2b: run delivers over the unmerged branch and the foreign one" "0|yes" "$CO_RC|$(contains "$CO_OUT" "step9: delivered: ")"
expect_eq "2c: …wt/01-y, holding a commit the working branch lacks, survives, wt/07-z survives, and wt/01-x is deleted" "yes|yes|no" \
  "$(branch_exists "$P2" "wt/01-y")|$(branch_exists "$P2" "wt/07-z")|$(branch_exists "$P2" "wt/01-x")"
expect_eq "2d: …and the close's line names it as kept" "yes" \
  "$(contains "$CO_OUT" "worktree-removed: wt/01-x; kept, not merged into wave/01-fixture: wt/01-y")"

section "4 — check is a diagnosis: it reports and changes nothing"

expect_eq "4a: check exits 0" "0" "$CK_RC"
expect_eq "4d: …reports what the tmp wipe would take" "yes" \
  "$(contains "$CK_OUT" "tmp-wiped: 3 entries")"
expect_eq "4f: the plan is untouched" "$CK_SUM" "$(sha_of "$CK/$PLAN_REL")"
expect_eq "4h: no continuation was written" "no" "$(co_has "$CK/$CONT_REL")"
expect_eq "4i: .bionic/tmp/ still holds its three entries" "3" "$(tmp_entries "$CK")"
expect_eq "4j: wt/01-x still exists" "yes" "$(branch_exists "$CK" "wt/01-x")"
CO4_KEEP="$(printf '%s\n' "$CK_OUT" | /usr/bin/grep -F "archived: would keep ")"
expect_eq "4k: the preview names the plan kept while its epic is open" "yes" \
  "$(printf '%s\n' "$CO4_KEEP" | /usr/bin/grep -qF "/$PLAN_REL — the epic epic-fx is open (epic.plan.md)" && echo yes || echo no)"
expect_regex "4k2: …and the run's working records in one line, with their number and size" \
  "^archived: would move the run's working records, [0-9]+ files?, [0-9.]+ (B|KB): [^ ]*/record/wave-01-fixture/ -> [^ ]*/record/wave-01-fixture/$" "$CK_OUT"
expect_eq "4k3: …a working record not said alone, and still in place" "0|yes" \
  "$(printf '%s\n' "$CK_OUT" | /usr/bin/grep -c 'briefs/T1\.md')|$(co_has "$CK/.bionic/docs/record/wave-01-fixture/briefs/T1.md")"

section "4d — critic3 P-3 (T17): run refuses unless the plan reads current: 8"
for _co_cur in 7 4; do
  P20="$(co_fixture "p20-$_co_cur")"
  advance_to "$P20" "$_co_cur"
  PLAN20_SHA="$(sha_of "$P20/$PLAN_REL")"
  run_close "$P20" run
  expect_eq "4aj.$_co_cur: run at current $_co_cur refuses rc 2" "2" "$CO_RC"
  expect_eq "4al.$_co_cur: …wt/01-x is still there" "yes" "$(branch_exists "$P20" "wt/01-x")"
  expect_eq "4am.$_co_cur: ….bionic/tmp/ still holds its three entries" "3" "$(tmp_entries "$P20")"
  expect_eq "4an.$_co_cur: …no continuation was written" "no" \
    "$([ -f "$P20/$CONT_REL" ] && echo yes || echo no)"
  expect_eq "4ap.$_co_cur: …and the plan is unchanged (no Step-8 block written)" "$PLAN20_SHA" \
    "$(sha_of "$P20/$PLAN_REL")"
done

section "VER — wave-27 T4 (AC-7.2, D14, B3): the released version is the run's, never the tool's"
TOOLV="$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$REPO_ROOT/payload/.claude-plugin/plugin.json" | head -1)"
RELV="1.2.3"
expect_nonempty "VER0: the tool's version reads from its manifest" "$TOOLV"

# epic_version_cell <close output> -> the version cell of the `| 01 |` row it printed, trimmed.
epic_version_cell() { printf '%s\n' "$1" | sed -n 's/^shipped-row: | 01 | *\([^|]*[^| ]\) *|.*/\1/p' | head -1; }
delivered_line() { co_step_answer "$1" | sed -n 's/^delivered=//p'; }

# The release's close is the first section's, which delivered the plan's release: 1.2.3.
expect_eq "VER2: run with release: closes rc 0" "0" "$RL_RC"
DL1="$(delivered_line "$RL")"
expect_nonempty "VER3: the delivered line is there to read" "$DL1"
expect_eq "VER4: …it carries the plan's release after the slug" "yes" "$(contains "$DL1" "wave-01-fixture $RELV — ")"
expect_eq "VER5: …and not the tool's version" "no" "$(contains "$DL1" "$TOOLV")"
expect_eq "VER6: the epic row's version cell is the plan's release" "$RELV" "$(epic_version_cell "$RL_OUT")"
expect_eq "VER7: the continuation header carries the release" "yes" "$(contains "$(head -1 "$RL/$CONT_REL")" "$RELV")"
expect_eq "VER8: …and not the tool's version" "no" "$(contains "$(head -1 "$RL/$CONT_REL")" "$TOOLV")"

expect_eq "VER11: run with no release: closes rc 0" "0" "$DL_RC"
DL2="$(delivered_line "$DL")"
expect_nonempty "VER12: the delivered line is there to read" "$DL2"
expect_eq "VER13: …it writes no version: the slug runs straight into the dash" "yes" "$(contains "$DL2" "wave-01-fixture — ")"
expect_eq "VER14: …and never the tool's" "no" "$(contains "$DL2" "$TOOLV")"
expect_eq "VER15: the epic row is there, with no version in its cell" "—" "$(epic_version_cell "$DL_OUT")"
expect_eq "VER16: the continuation header names the wave" "yes" "$(contains "$(head -1 "$DL/$CONT_REL")" "wave-01-fixture")"
expect_eq "VER17: …with no version in it" "no" "$(contains "$(head -1 "$DL/$CONT_REL")" "$TOOLV")"

section "TAG — the close of a release delivers only once the person approved that release's version"
# fails-when: a close whose release no approval names, or one of another version, delivers, tags or leaves the merge
# unheld; or the close with the approval of its version does not deliver and tag.
# The release's world is the first section's: approvals of nothing, of 1.2.2, then of 1.2.3, the close run after each.
RL_HELD="2|$RL_PLAIN_SHA/yes|open|n=8|"
expect_eq "TAG-1: no approval of the release: the close is refused, nothing delivered, no tag, the merge held" "$RL_HELD" "$RL_NONE"
expect_eq "TAG-2: …and the one line names the command that approves the release" "yes" \
  "$(contains "$RL_NONE_OUT" "the run's log holds no release approval, so v1.2.3 is not made; the person approves the release of 1.2.3 by: session-poker.sh release 1.2.3")"
expect_eq "TAG-3: an approval of another version: held the same way" "$RL_HELD" "$RL_OTHER"
expect_eq "TAG-4: …naming the version it approves, and the command for this one" "yes" \
  "$(contains "$RL_OTHER_OUT" "the release approval names 1.2.2, so v1.2.3 is not made; the person approves the release of 1.2.3 by: session-poker.sh release 1.2.3")"
expect_eq "TAG-5: the version approved: the close delivers, tags the release and lets the merge go" "0|$RL_PLAIN_SHA/no|closed|n=9|v1.2.3" "$RL_DONE"

section "TAG-YES — the close pushes the release's tag only on the person's yes to that merge, else it prints the push and waits"
# fails-when: the release's approval alone pushes the tag, or the wait does not name the command (TY-1, TY-1b); a yes for
# another commit pushes it (TY-2); the screen off passes as a yes (TY-5); the yes for the merge the host took does not (TY-3); or the close still waits once
# the printed command put the tag there (TY-4).
# The host is a stand-in: gh answers the request as merged, its head from a file.
ty_world() {  # <name> [<step>] -> TY, its remote TY.git, the release approved, its request merged by the fixture's merge, or by <step>'s
  TY="$(co_fixture "$1")"; advance_to "$TY" 8
  sed 's/^archive-root: /release: 1.2.3\n&/' "$TY/$PLAN_REL" > "$TY.p" && cat "$TY.p" > "$TY/$PLAN_REL"; seal_fixture "$TY/$PLAN_REL" "$TY/$LOG_REL"
  ${2:-:}; TY_H="$(git -C "$TY" rev-parse wave/01-fixture)"; TY_M="$(git -C "$TY" rev-parse main)"
  git init -q --bare "$TY.git" && git -C "$TY.git" fetch -q "$TY" main:main wave/01-fixture:wave/01-fixture && git -C "$TY" remote add origin "$TY.git"
  mkdir "$TY.bin"; echo "$TY_H" > "$TY.bin/head"
  printf '#!/bin/sh\ncase "$*" in *headRefOid*) cat "%s/head" ;; "pr view "*) echo "MERGED %s ready" ;; *) exit 1 ;; esac\n' "$TY.bin" "$TY_M" > "$TY.bin/gh"; chmod +x "$TY.bin/gh"
  co_approve_release "$TY" 1.2.3
  bash -c '. "$1/loader.sh"; . "$1/line.sh"; line_published_event "$2" part=pr url=https://example.invalid/pull/1 branch=wave/01-fixture commit="$3" base=main by=publish' _ "$REPO_ROOT/payload/scripts/lib" "$TY/$PLAN_REL" "$TY_H" >/dev/null
}
ty_yes() { ( . "$CO_HERE/lib/bound-marker.sh"; . "$CO_HERE/lib/rehearsal.sh"; bound_marker "$TY" ses-ty "$TY/$PLAN_REL"; rh_yes "$TY" ses-ty 1 "$1" ) >/dev/null 2>&1; }  # <commit>
ty_close() { PATH="$TY.bin:$PATH" run_close "$TY" "${1:-run}"; }
ty_read() { echo "$CO_RC|$(co_step_answer "$TY" | sed -n 1p)|$(git -C "$TY.git" rev-parse -q --verify refs/tags/v1.2.3)"; }
require_helpers ty_world ty_yes ty_close ty_read
ty_world ty-yes; TY_CMD="git push origin $TY_M:refs/tags/v1.2.3"; ty_close check
expect_contains "TY-1b: check says the close would wait, and for which command" "tag: WOULD REFUSE — no yes" "$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -F "$TY_CMD")"
ty_close; expect_eq "TY-1: the release approved and merged, with no yes: held, no tag on the host, the push printed" "2|n=8|/open/1" \
  "$(ty_read)/$(co_hold_state "$TY")/$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -c "^bionic: .*finishes: $TY_CMD\$")"
cp "$TY/.bionic/config.yaml" "$TY.c"; echo 'permission-screen: off' >> "$TY/.bionic/config.yaml"; seal_screen_yes "$TY"; ty_yes "$TY_H"; ty_close
expect_eq "TY-5: with the screen off no yes is kept: held the same" "2|n=8|/1" "$(ty_read)/$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -c "^bionic: .*finishes: $TY_CMD\$")"
cp "$TY.c" "$TY/.bionic/config.yaml"
ty_yes "$TY_H"; echo "$TY_M" > "$TY.bin/head"; ty_close
expect_eq "TY-2: a yes whose merge failed inside a longer command, and the host merged another commit: held the same" "2|n=8|" "$(ty_read)"
echo "$TY_H" > "$TY.bin/head"; ty_close; expect_eq "TY-3: the yes for the merge the host made: the close pushes the tag and delivers" "0|n=9|$TY_M" "$(ty_read)"
ty_world ty-hand; (cd "$TY" && git push -q origin "$TY_M:refs/tags/v1.2.3"); ty_close
expect_eq "TY-4: merged on the host, the printed push run by hand: the close finds the tag and delivers" "0|n=9|$TY_M" "$(ty_read)"

section "RULED — a release over a red whole run goes the ordinary way to delivered: the request, the reviews, step 8, the tag and step 9"
# fails-when: the step, the release, the merge or the close asks for a green whole run of a version whose red one the person
# released over (RU-2 to RU-5), or one nobody released over passes (RU-1).
# FIXTURE FIDELITY: the request suites' world at Step 7, its remote a bare repository and its host the stand-in gh, every other
# fact the steps owe held at the head; each act is the shipped verb, and the merge is on the person's yes to that commit.
ru_ran() (  # -> what each act of the run left, one `<act>=<result>` line each
  unset WORLD_ROOT; . "$CO_HERE/pr-route.prelude.sh" >/dev/null
  ru_said() { [ "$DOOR_RC" = 0 ] || printf '%s\n' "$DOOR_OUT" | tail -4 | sed 's/^/    | /' >&2; }
  prr_case8 ruled; printf '# Changelog\n\n## %s — 2026-12-15\n\nThe work.\n' "$DOOR_VERSION" > "$R/CHANGELOG.md"; git -C "$R" commit -qam entry
  h="$(prr_head)"; f="record/wave-x/follow-$h.log"; prr_owed
  sed -e '/|kind=regression|/d' -e '/|ev=step|n=8|/d' "$L" > "$L.n"; cat "$L.n" > "$L"; rm "$L.n"
  printf 'head=%s dirty=0\nGating: 1 passed, 1 failed\nFailed:\n    - b.test.sh\nrc=1\n' "$h" > "$R/.bionic/docs/$f"
  printf 'run/v1|ev=follow|head=%s|result=red|log=%s|red=b.test.sh|at=2026-10-04T12:02:00Z\n' "$h" "$f" >> "$L"; seal_fixture "$P" "$L"
  prr_publish; echo "red=$DOOR_RC/$(prr_pr_events)"
  printf 'run/v1|ev=decision|d=D7|verb=put|over1=whole the whole run is red at %s on b.test.sh|at=2026-10-04T12:03:00Z\n' "${h:0:8}" >> "$L"
  printf 'run/v1|ev=waiver|ground=whole|head=%s|by=Pat|why=b waits on a vendor|via=D7|at=2026-10-04T12:04:00Z\n' "$h" >> "$L"; seal_fixture "$P" "$L"
  prr_publish; ru_said; echo "request=$DOOR_RC/$(prr_pr_events)/$(prr_gh_log | /usr/bin/grep -c '^pr create')"
  echo "entry=$(git -C "$B" show "refs/heads/$DOOR_BRANCH:CHANGELOG.md" | /usr/bin/grep -c '^- .* review.*: pass at')/$(git -C "$B" show "refs/heads/$DOOR_BRANCH:CHANGELOG.md" | sed -n 's/^- Released over: .* — //p')"
  door_run "$R" bash "$DOOR_POKER" current 8; ru_said; echo "step=$DOOR_RC/$(prr_log_step)"
  prr_gh pr merge 1 --merge; ru_said; prr_close run; ru_said
  echo "close=$DOOR_RC/$(prr_log_step)/$([ "$(git -C "$B" rev-parse "v$DOOR_VERSION^{commit}")" = "$(prr_bare_main)" ] && echo tag at the merge)"
  echo "words=$(find "$R" "${R%/project}/home" -name continuation.md -exec sed -n 's/.*; the regression: .* red at/red at/p' {} + | head -1 | sed "s/${h:0:8}/<head>/")"
)
RU="$(ru_ran)"; ru_is() { printf '%s\n' "$RU" | sed -n "s/^$1=//p"; }
expect_eq "RU-1 the whole run red and nobody ruling, release is refused and opens no request" "1/0" "$(ru_is red)"
expect_eq "RU-2 released over, release approves, pushes and opens the request: exit 0, one opened" "0/1/1" "$(ru_is request)"
expect_eq "RU-3 …its entry listing the run's reviews, and the bad result with the person's reason" "5/b waits on a vendor" "$(ru_is entry)"
expect_eq "RU-4 …step 8 is recorded over the red run" "0/n=8 state=open" "$(ru_is step)"
expect_eq "RU-5 merged on the person's yes, the close pushes the tag, records step 9 and delivers" "0/n=9 state=delivered/tag at the merge" "$(ru_is close)"
expect_eq "RU-6 …and its continuation says the run was red, and who released over it" "red at <head>, 1 landing since, released over by Pat." "$(ru_is words)"

section "LATE-REVIEW — a review registered after the merge is counted and kept in the continuation, and the close moves no branch"
# fails-when: the close commits the entry's reviews and holds itself on that commit, or moves the working branch parked or
# merged (LR-2, LR-6); it counts a line the merged entry lists, or none (LR-1, LR-3); or the continuation lacks the line (LR-4, LR-5).
lr_lib() { bash -c '. "$1/run.sh" && . "$1/proof.sh" && . "$1/line.sh" && "${@:2}"' _ "$REPO_ROOT/payload/scripts/lib" "$@"; }
lr_commit() { cat > "$TY-wave/CHANGELOG.md" && git -C "$TY-wave" add CHANGELOG.md && git -C "$TY-wave" commit -qm "$1"; }
lr_entry() {  # -> the 1.2.3 entry on the working branch, the run's facts at it, then its reviews rendered
  printf '# Changelog\n\n## 1.2.3 — 2026-10-04\n\nThe work.\n' | lr_commit entry && plant_facts "$TY" && seal_fixture "$TY/$PLAN_REL" "$TY/$LOG_REL" \
    && lr_lib line_reviews_state "$TY/$PLAN_REL" "$TY" "$(git -C "$TY-wave" rev-parse HEAD)" wave "$TY.cl" && lr_commit part < "$TY.cl"
}
lr_merged() { lr_entry && git -C "$TY" merge -q --no-ff -m "merge the release" wave/01-fixture; }
lr_late() { lr_lib proof_event "$TY/$PLAN_REL" kind=review "head=$TY_H" evidence=record/wave-01-fixture/late.md question=evidence reader=w-late result=pass scope=piece; seal_fixture "$TY/$PLAN_REL" "$TY/$LOG_REL"; }
lr_said() { printf '%s\n' "$CO_OUT" | sed -n 's/^reviews: //p'; }
lr_refs() { git -C "$TY" for-each-ref --format='%(refname) %(objectname)' refs/heads/main refs/heads/wave; }
lr_kept() { awk '/^## / { s = ($0 == "## Reviews the release entry does not list"); next } s && NF' "$TY/$CONT_REL" | sed 's/, 20[0-9TZ:-]* / /'; }
lr_line() { printf -- '- evidence review, piece: pass at %s by w-late (`late.md`)' "${TY_H:0:8}"; }
require_helpers lr_lib lr_commit lr_entry lr_merged lr_late lr_said lr_refs lr_kept lr_line
ty_world lr-late lr_merged; ty_yes "$TY_H"; LR_REFS="$(lr_refs)"; LR_N="$(git -C "$TY" show "main:CHANGELOG.md" | /usr/bin/grep -c '^- .* review')"
ty_close check; LR_SAID="$(lr_said)"; lr_late; ty_close check
expect_eq "LR-1 check counts none while the entry lists every line, and one once a review is registered after the merge" \
  "none — the merged 1.2.3 entry lists the run's $LR_N review and waiver lines|not in the merged 1.2.3 entry, so for the continuation: 1 of the run's $((LR_N + 1)) review and waiver lines" "$LR_SAID|$(lr_said)"
ty_close; expect_eq "LR-2 the close delivers, and every branch is where the merge left it" "0|n=9|$LR_REFS" "$CO_RC|$(co_step_answer "$TY" | sed -n 1p)|$(lr_refs)"
expect_eq "LR-3 …saying the same count" "not in the merged 1.2.3 entry, so for the continuation: 1 of the run's $((LR_N + 1)) review and waiver lines" "$(lr_said)"
expect_eq "LR-4 …and the continuation holds that review's line and no other" "$(lr_line)" "$(lr_kept)"
ty_world lr-kept lr_merged; ty_yes "$TY_H"; lr_late; printf '# mine\n\n## Deferrals\n\nnone\n' > "$TY/$CONT_REL"; ty_close
expect_eq "LR-5 a continuation already written gains the line, its own words kept" "0|$(lr_line)|# mine" "$CO_RC|$(lr_kept)|$(sed -n 1p "$TY/$CONT_REL")"
ty_world lr-parked lr_entry; lr_late; printf '\n## Wake Note\n\nParked: the person waits on a vendor.\n' >> "$TY/$PLAN_REL"; seal_fixture "$TY/$PLAN_REL" "$TY/$LOG_REL"
LR_REFS="$(lr_refs)"; ty_close
expect_eq "LR-6 a parked run closes with a review its entry lacks, and its branch does not move" "0|yes|$LR_REFS" \
  "$CO_RC|$(contains "$CO_OUT" "step9: delivered: parked on wave/01-fixture")|$(lr_refs)"

section "E2E — wave-27 T4 (AC-7.1 close-out half, D14, B1): from Step 7 with no Step 9 line, the tools close the run"
PE="$(co_fixture e2e)"
bash -c '. "$1/run.sh" && . "$1/proof.sh" && LOG_AT=2099-01-01T00:00:59Z proof_step_event "$2" 8' _ "$REPO_ROOT/payload/scripts/lib" "$PE/$PLAN_REL"
run_close "$PE" run
expect_eq "E2E6: a run whose step 8 is stamped later than the close's lines closes and reads delivered at step 9" "0|1|n=9" \
  "$CO_RC|$(run_open_rc "$PE/$PLAN_REL")|$(bash "$REPO_ROOT/payload/scripts/reader.sh" "$PE/$PLAN_REL" step | head -1)"

# The release holding a | is the first section's releasing close.
expect_eq "E2E14: A-orch-28 run refuses a release holding a | (rc 2)" "2" "$RL_PIPE_RC"
expect_eq "E2E16: …the plan untouched and wt/01-x still standing" "$RL_SHA/yes" "$RL_PIPE_LEFT"
expect_eq "E2E17: the refused close holds the merge on the run's register" "open" "$RL_PIPE_HOLD"
expect_eq "E2E18: …and the close that delivers releases it" "0|closed" "$RL_RC|$RL_HOLD"

section "BRANCH-AGREE — wave-39 T16 (D18; AC-12.1): one reader of the integration branch; close-out's check and closed-form name one branch"
# FIXTURE FIDELITY: co_fixture's page at 15 at Step 7, so check reads it as a diagnosis.
# fails-when: a door names a branch the header does not, or refuses a plan whose header names it.
ba_doors() {  # <project> -> BA_CHECK, BA_CLOSED: the branch close-out's check and closed-form name
  run_close "$1" check
  BA_CHECK="$(printf '%s\n' "$CO_OUT" | sed -n 's/^merge: .* from \([^ ]*\) @ .*$/\1/p')"
  run_close "$1" closed-form
  BA_CLOSED="$(printf '%s\n' "$CO_OUT" | sed -n 's/^branch: .* into \([^ ]*\)\.$/\1/p')"
}
# fails-when: the reader answers from the body, or a refusal names a state section, which the write hook refuses.
ba_keys() { bash -c '. "$1/run.sh" && . "$1/plan.sh" && printf "%s|%s" "$(plan_integration_branch "$2")" "$(plan_scale "$2")"' _ "$REPO_ROOT/payload/scripts/lib" "$1/$PLAN_REL"; }
PBA="$(co_fixture branch-agree)"
expect_eq "BH0 precondition: the page's header names the branch and the scale, and the reader answers them" "main|wave" "$(ba_keys "$PBA")"
/usr/bin/grep -v -E '^(integration-branch|scale):' "$PBA/$PLAN_REL" > "$PBA/$PLAN_REL.b"
printf '\n## SDLC State\n\nintegration-branch: main\nscale: wave\n' >> "$PBA/$PLAN_REL.b"; mv "$PBA/$PLAN_REL.b" "$PBA/$PLAN_REL"
expect_eq "BH0b …the same keys under a heading of its body, its header neither: no branch, no scale" "|" "$(ba_keys "$PBA")"
run_close "$PBA" check; BA_REF="$(printf '%s\n' "$CO_OUT" | /usr/bin/grep 'close-out refused')"
expect_contains "BH1 …so the close refuses it, naming integration-branch:" "integration-branch:" "$BA_REF"
expect_absent "BH1b …and no state section" "SDLC State" "$BA_REF"
PBW="$(co_fixture branch-agree-wb)"; /usr/bin/grep -v '^working-branch:' "$PBW/$PLAN_REL" > "$PBW/$PLAN_REL.b" && mv "$PBW/$PLAN_REL.b" "$PBW/$PLAN_REL"
run_close "$PBW" check; BA_REF="$(printf '%s\n' "$CO_OUT" | /usr/bin/grep 'close-out refused')"
expect_contains "BH2 a page whose header names no working-branch: refused, naming working-branch:" "working-branch:" "$BA_REF"
expect_absent "BH2b …and no state section" "SDLC State" "$BA_REF"
ba_card() {  # <project> -> the integration branch the Step 0 facts print for the plan
  bash "$REPO_ROOT/payload/scripts/reader.sh" "$1/$PLAN_REL" facts step0 2>/dev/null | sed -n 's/^integration-branch: \([^ ]*\) .*/\1/p'
}

PBF="$(co_fixture branch-agree-fm)"   # a page at 15 names its branch in its header alone
ba_doors "$PBF"
expect_eq "BA2b check and closed-form both name the header's branch (check prints its merge verdict only past its refusal)" \
  "main|main" "$BA_CHECK|$BA_CLOSED"
expect_eq "BA4 the Step 0 facts read the header's branch too" "main" "$(ba_card "$PBF")"
BAT="$SANDBOX/ba-tree"; mkdir -p "$BAT/payload"; cp -R "$BIONIC_HOOKS_DIR" "$BAT/hooks"; cp -R "$REPO_ROOT/payload/scripts" "$BAT/payload/scripts"
printf '%s\n' 'v="$(plan_frontmatter_get "$p" integration-branch)"' > "$BAT/hooks/planted.sh"
expect_eq "BA5 the grep finds the planted reader, lib/plan.sh's and the name in lib/reader.sh's list of settings, nothing else" "hooks/planted.sh:1 payload/scripts/lib/plan.sh:2 payload/scripts/lib/reader.sh:1" \
  "$( (cd "$BAT" && /usr/bin/grep -rn 'integration-branch' hooks payload) | /usr/bin/grep -vE '^[^:]+:[0-9]+:[[:space:]]*#|(die|usage|_co_refuse|log_finding)( [a-z-]+)? "' \
     | cut -d: -f1 | uniq -c | awk '{ print $2 ":" $1 }' | LC_ALL=C sort | paste -sd' ' -)"

section "DEPLOY — a run that names a deploy target is delivered only with what was deployed, verified and monitored"
dp_fixture() {  # <name> <deploy target> -> a fixture at step 8 whose plan names that target
  local p; p="$(co_fixture "$1")"; advance_to "$p" 8
  sed "s|^deploy_target: n/a\$|deploy_target: $2|" "$p/$PLAN_REL" > "$p/$PLAN_REL.d" && mv "$p/$PLAN_REL.d" "$p/$PLAN_REL"
  seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
  printf '%s\n' "$p"
}
dp_events() { awk -F'|' '{ print $2 }' "$(co_log "$1")" | LC_ALL=C sort -u | paste -sd' ' -; }
DP_GIVE=(--deployed "build 7 to vercel production" --verified "the smoke walk passed on the live URL" --monitored "uptime pages on a 5xx")
PDN="$(dp_fixture dp-none "vercel production")"
expect_eq "DP0: the fixture's plan names its target" "vercel production" "$(sed -n 's/^deploy_target: //p' "$PDN/$PLAN_REL")"
PDN_SUM="$(sha_of "$PDN/$PLAN_REL")"
dp_close "$PDN" check
expect_eq "DP3: check says the close would refuse, naming the three options, and changes nothing" "0|yes|yes|yes|yes|$PDN_SUM|3" \
  "$CO_RC|$(contains "$CO_OUT" "deploy: WOULD REFUSE")|$(contains "$CO_OUT" "--deployed '<")|$(contains "$CO_OUT" "--verified '<")|$(contains "$CO_OUT" "--monitored '<")|$(sha_of "$PDN/$PLAN_REL")|$(tmp_entries "$PDN")"
run_close "$PDN" run
expect_eq "DP1: given none of the three, the close refuses and the run stays open at 8" "2|n=8|state=open" \
  "$CO_RC|$(co_step_answer "$PDN" | sed -n 1p)|$(co_step_answer "$PDN" | tail -1)"
expect_eq "DP2: …before its first act, naming each option: no merge line, wt/01-x and the tmp entries stand" "yes|yes|yes|no|yes|3" \
  "$(contains "$CO_OUT" "--deployed '<")|$(contains "$CO_OUT" "--verified '<")|$(contains "$CO_OUT" "--monitored '<")|$(contains "$CO_OUT" "merge: ")|$(branch_exists "$PDN" wt/01-x)|$(tmp_entries "$PDN")"
dp_close "$PDN" run --deployed TBD --verified " " --monitored "uptime pages on a 5xx"
expect_eq "DP4: a placeholder the gate bans and an empty word are refused by name, the given one is not" "2|yes|yes|no" \
  "$CO_RC|$(contains "$CO_OUT" "deployed, whose 'TBD' is a placeholder")|$(contains "$CO_OUT" "verified (--verified")|$(contains "$CO_OUT" "monitored (--monitored")"
dp_close "$PDN" run "${DP_GIVE[@]}"
DP_A="$(co_step_answer "$PDN")"
expect_eq "DP5: given, the three stand on the delivery's step after the whole close, the archive's restatement kept them" "0|yes|yes|yes|yes|state=delivered" \
  "$CO_RC|$(contains "$DP_A" "deployed=build 7 to vercel production")|$(contains "$DP_A" "verified=the smoke walk passed on the live URL")|$(contains "$DP_A" "monitored=uptime pages on a 5xx")|$(contains "$DP_A" "archived=bionic: archive")|$(printf '%s\n' "$DP_A" | tail -1)"
expect_eq "DP6: …and both of the delivery's events carry them, the first the one that delivers" "2|2" \
  "$(grep -c '|ev=step|n=9|' "$(co_log "$PDN")")|$(grep '|ev=step|n=9|' "$(co_log "$PDN")" | grep -c '|deployed=build 7 to vercel production|verified=the smoke walk passed on the live URL|monitored=uptime pages on a 5xx|')"
expect_eq "DP7: a run naming no target is refused the words, with nothing done" "2|yes|yes|n=8" "$DL_DP7"
expect_eq "DP8: …given none, check owes none and run closes as before, no deploy on its step" "yes|0|yes|no" \
  "$(contains "$CK_OUT" "deploy: none owed")|$DL_RC|$(contains "$(co_step_answer "$DL")" "delivered=")|$(contains "$(co_step_answer "$DL")" "deployed=")"
expect_eq "DP9: the deploy writes no new event type: both closes leave the same set" "$(dp_events "$DL")" "$(dp_events "$PDN")"
expect_nonempty "DP9b: …and the set is read" "$(dp_events "$PDN")"

section "SEAL — close-out drops the run's copy of its log after the delivery is logged and before the archive moves the plan"
# The order is read from the archiving close, run through the copy of the scripts whose spies call the real functions on.
expect_eq "SEAL1: the close that archives exits 0, the plan gone from the project and in the archive" "0|no|yes" \
  "$AR_RC|$(co_has "$AR/$PLAN_REL")|$([ -n "$(find "$AR_ARCH" -name "${PLAN_REL##*/}" -type f 2>/dev/null | head -1)" ] && echo yes || echo no)"
expect_eq "SEAL2: …and no copy, nor the plan's approved text, stands for the run afterwards" "0|no" \
  "$(seal_count "$AR")|$(co_has "$SEAL_APP")"
expect_eq "SEAL3: the copy was dropped once, with the delivery already in the log" "remove: delivered-lines=1" "$(grep '^remove:' "$AR_SPY" 2>/dev/null)"
expect_eq "SEAL4: …and no copy stood when the archive was entered, the plan still in place" "archive: seals=0 plan-present=1" "$(grep '^archive:' "$AR_SPY" 2>/dev/null)"
expect_eq "SEAL4b: …the copy's drop before the archive's entry, in the order the spies wrote them" "remove|archive" \
  "$(sed -n 's/^\([a-z]*\):.*/\1/p' "$AR_SPY" | paste -sd'|' -)"
expect_eq "SEAL10: …the lock a dead holder left on the copy taken over and let go" "0|no" "$AR_RC|$(co_has "$AR/.git/bionic-seal/.reap")"

expect_eq "SEAL6: a close whose plan stays in an open epic drops the copy too, the plan in place" "0|0|yes" \
  "$DL_RC|$(seal_count "$DL")|$(co_has "$DL/$PLAN_REL")"

# The spy takes the lock as the drop begins: held from the start, it would turn the close away at its gate.
PS3="$(co_fixture seal-held)"; advance_to "$PS3" 8; rm -f "$PS3/$EPIC_REL"
expect_eq "SEAL7: precondition: the run's copy stands, and no lock is held before the close" "1|no" \
  "$(seal_count "$PS3")|$(co_has "$PS3/.git/bionic-seal/.reap")"
export SPY_LOG="$SANDBOX/seal-held-spy.log" SPY_LOGFILE="$(co_log "$PS3")" SPY_HOLD="$$"; SCRIPT="$SPY_DIR/close-out.sh"
run_close "$PS3" run
SCRIPT="$SCRIPT_REAL"; unset SPY_LOGFILE SPY_HOLD
expect_eq "SEAL8: the lock not had refuses the close (rc 2), naming the copy" "2|yes" \
  "$CO_RC|$(contains "$CO_OUT" "the run's copy of its log could not be dropped")"
expect_eq "SEAL9: …the copy still stands and the plan was not moved" "1|yes" "$(seal_count "$PS3")|$(co_has "$PS3/$PLAN_REL")"

bind_read() {  # <project> <sid> -> "<session_plan rc>|<its answer>|<seal_binding_get rc>"
  bash -c '. "$1/run.sh" && . "$1/seal.sh" || exit 9; v=$(session_plan "$2" "$3"); a=$?; seal_binding_warm "$2"; seal_binding_get "$2" "$3" >/dev/null; printf "%s|%s|%s" "$a" "$v" "$?"' \
    _ "$REPO_ROOT/payload/scripts/lib" "$1" "$2" 2>/dev/null
}
for BS_ROAD in marker nomarker; do
  PB="$(co_fixture "seal-bind-$BS_ROAD")"; advance_to "$PB" 8; rm -f "$PB/$EPIC_REL"; BS_SID="closeout-bind-$BS_ROAD"
  ( in_fixture "$PB" || exit 1; . "$REPO_ROOT/tests/lib/bound-marker.sh"; bound_marker "$PB" "$BS_SID" "$PB/$PLAN_REL" )
  [ "$BS_ROAD" = marker ] || rm -f "$PB"/.bionic/tmp/engaged-"$BS_SID".state
  expect_eq "SEAL11-$BS_ROAD: precondition: the session is bound, its record standing" "0|$PB/$PLAN_REL|0" "$(bind_read "$PB" "$BS_SID")"
  run_close_as "$BS_SID" "$PB" run
  expect_eq "SEAL12-$BS_ROAD: the close exits 0 and the session's record is gone: unbound, as before the record existed" "0|1||1" "$CO_RC|$(bind_read "$PB" "$BS_SID")"
done

section "PUBLISH — the close copies the run's log from the tool's home into its record before it drops the home's"
# fails-when: the close drops the home's log before it publishes it, so the record holds no log, or not the home's; the
# archive's restated step 9 follows the published bytes.
PB_N="$(wc -c < "$AR_SPY.home" 2>/dev/null | tr -d ' ')"
expect_eq "P-1 control: the home's log, as the drop found it, holds the delivery" 1 "$(grep -c '|ev=step|n=9|.*delivered=' "$AR_SPY.home" 2>/dev/null)"
expect_eq "P-1 after the close the record's run.log is byte for byte the home's log" same \
  "$(head -c "${PB_N:-0}" "$AR/$LOG_REL" 2>/dev/null | cmp -s - "$AR_SPY.home" && echo same)"

section "INSTRUCTED — REQ-6 AC-6.3: the close refuses to deliver while a standing instruction has no disposal"
# fails-when: the close's pre-flight skips the instruction reader, so the run is delivered with I1 standing; a disposal
# is not read; a disposal to the person's file is written on words passed to the verb, or with no one named.
PI="$(co_fixture p-instructed)"; advance_to "$PI" 8
printf 'run/v1|ev=instruct|act=given|id=I1|said=push as the named account only|at=2026-10-04T12:10:00Z\nrun/v1|ev=instruct|act=given|id=I2|said=keep each reply under ten lines|at=2026-10-04T12:11:00Z\n' >> "$(co_log "$PI")"
seal_fixture "$PI/$PLAN_REL" "$PI/$LOG_REL"
PI_SID="c105e0a1-0000-4000-8000-0000000000c6"
( in_fixture "$PI" || exit 1; . "$CO_HERE/lib/bound-marker.sh" || exit 1; bound_marker "$PI" "$PI_SID" "$PI/$PLAN_REL" ) >/dev/null 2>&1
pi_poke() { PI_OUT="$(cd "$PI" && HOME="$SB_HOME" CLAUDE_CONFIG_DIR="$SB_HOME/.claude" CLAUDE_CODE_SESSION_ID="$PI_SID" CLAUDE_PROJECT_DIR= \
  bash "$REPO_ROOT/hooks/session-poker.sh" instruct "$@" 2>&1)"; PI_RC=$?; }
pi_delivered() { /usr/bin/grep -q '|ev=step|n=9|.*delivered=' "$(co_log "$PI")" && echo yes || echo no; }
run_close "$PI" run
expect_eq "IX-1 with I1 and I2 given and not disposed, the close is held (exit non-zero), naming each, and nothing is delivered" "yes|yes|yes|no" \
  "$([ "$CO_RC" -ne 0 ] && echo yes || echo no)|$(contains "$CO_OUT" "I1")|$(contains "$CO_OUT" "I2")|$(pi_delivered)"
pi_poke dispose I1 requirement REQ-6
expect_eq "IX-2 instruct dispose I1 requirement REQ-6 exits 0, one disposal in the run's log" "0|1" \
  "$PI_RC|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I1|to=requirement|ref=REQ-6|' "$(co_log "$PI")")"
pi_poke dispose I2 file 'words never typed here'
expect_eq "IX-3 a disposal to the person's file passed words is its usage error (exit 2), writing no disposal" "2|0" \
  "$PI_RC|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I2|' "$(co_log "$PI")")"
run_close "$PI" run
expect_eq "IX-4 …so the close is still held, naming I2 and no longer I1" "yes|yes|no|no" \
  "$([ "$CO_RC" -ne 0 ] && echo yes || echo no)|$(contains "$CO_OUT" "I2 ")|$(contains "$CO_OUT" "I1 ")|$(pi_delivered)"
pi_poke dispose I2 file
expect_eq "IX-5 filing it to the person's own file is easy to undo: done at once (exit 0), asking nothing, its one disposal naming who filed it and its undo" "0|0|1|1" \
  "$PI_RC|$(contains "$PI_OUT" "Ask them" | /usr/bin/grep -c yes)|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I2|to=file|' "$(co_log "$PI")")|$(/usr/bin/grep -c '|ev=instruct|act=disposed|id=I2|.*|by=[^|]*|undo=' "$(co_log "$PI")")"
run_close "$PI" run
expect_eq "IX-6 every instruction disposed, the close delivers (exit 0)" "0|yes" "$CO_RC|$(pi_delivered)"

# fails-when: an instruction carried by reference is refused as a disposal; the close still names it; the continuation's
# carry-over list (co_carried) leaves out an instruction disposed as carried.
PC="$(co_fixture p-carried)"; advance_to "$PC" 8
printf 'run/v1|ev=instruct|act=given|id=I1|said=push as the named account only|at=2026-10-04T12:10:00Z\n' >> "$(co_log "$PC")"
seal_fixture "$PC/$PLAN_REL" "$PC/$LOG_REL"
PC_SID="c105e0a1-0000-4000-8000-0000000000c7"; PC_TO=".bionic/docs/plans/next-wave.requirements.md"
( in_fixture "$PC" || exit 1; . "$CO_HERE/lib/bound-marker.sh" || exit 1; bound_marker "$PC" "$PC_SID" "$PC/$PLAN_REL" ) >/dev/null 2>&1
PC_OUT="$(cd "$PC" && HOME="$SB_HOME" CLAUDE_CONFIG_DIR="$SB_HOME/.claude" CLAUDE_CODE_SESSION_ID="$PC_SID" CLAUDE_PROJECT_DIR= \
  bash "$REPO_ROOT/hooks/session-poker.sh" instruct dispose I1 carried "$PC_TO" 2>&1)"; PC_RC=$?
expect_eq "IX-CARRIED-1 instruct dispose I1 carried <path>, the orchestrator's call on no typed words, exits 0: one disposal naming the path" "0|1" \
  "$PC_RC|$(/usr/bin/grep -c "|ev=instruct|act=disposed|id=I1|to=carried|ref=$PC_TO|" "$(co_log "$PC")")"
[ "$PC_RC" = 0 ] || printf '%s\n' "$PC_OUT" | tail -4 | sed 's/^/    | /'
run_close "$PC" check
expect_eq "IX-CARRIED-2 …then the close's check exits 0, its instructions line standing and naming no I1" "0|instructions: none stands with no home" \
  "$CO_RC|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -o 'instructions: .*' | /usr/bin/grep -v 'I1')"
run_close "$PC" run
expect_eq "IX-CARRIED-3 …and the close delivers, its continuation naming I1, its words and the path it was carried to" "0|1" \
  "$CO_RC|$(/usr/bin/grep -cF "instruction I1 — push as the named account only → $PC_TO" "$PC/$CONT_REL" 2>/dev/null)"

section "LOCK — of two closes at once one runs; the other says the run is closing or closed, writes nothing and opens no ask"
# FIXTURE FIDELITY: the first close is held after its wipe (close-out.sh `co_pause_after_wipe`), where a lock kept
# under .bionic/tmp would be gone; the second runs to its end meanwhile.
# fails-when: the lock is kept where the wipe removes it, or the second close writes to the run's record or opens an ask.
PL="$(co_fixture p-lock)"; advance_to "$PL" 8
PL_PAUSE="$SANDBOX/p-lock-pause"; mkdir -p "$PL_PAUSE"
( in_fixture "$PL" || exit 9
  HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO_ROOT/payload" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" \
    TMPDIR="$SANDBOX/tmp" BIONIC_CO_PAUSE_AFTER_WIPE="$PL_PAUSE" bash "$SCRIPT" "$PL/$PLAN_REL" run ) > "$SANDBOX/p-lock-first.out" 2>&1 &
PL_FIRST=$!; TS_LIVE_PIDS="$TS_LIVE_PIDS $PL_FIRST"
i=0; while [ ! -e "$PL_PAUSE/close.after-wipe" ] && [ "$i" -lt 1200 ] && kill -0 "$PL_FIRST" 2>/dev/null; do sleep 0.1; i=$((i + 1)); done
expect_eq "LOCK0: precondition: the first close is held after its wipe, its lock standing in the run's record folder" "yes|yes|yes" \
  "$([ -e "$PL_PAUSE/close.after-wipe" ] && echo yes || echo no)|$(contains "$(cat "$SANDBOX/p-lock-first.out")" "tmp-wiped: ")|$([ -d "$PL/.bionic/docs/record/wave-01-fixture/close.lock" ] && echo yes || echo no)"
PL_SUM="$(lk_sum "$PL")"; PL_HOLD="$(co_hold_state "$PL")"
run_close "$PL" run
expect_eq "LOCK1: the second close says the run is closing and exits 0" "0|yes" "$CO_RC|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -q '^closing — another close of wave-01-fixture holds ' && echo yes || echo no)"
expect_eq "LOCK2: …writing nothing: the project's .bionic and the run's log are as they were, no hold:merge ask opened, the step still 8" "$PL_SUM||n=8" \
  "$(lk_sum "$PL")|$(co_hold_state "$PL")|$(co_step_answer "$PL" | sed -n 1p)"
expect_eq "LOCK2b: …and before it no ask stood either" "" "$PL_HOLD"
: > "$PL_PAUSE/close.go"; wait "$PL_FIRST"; PL_RC=$?
expect_eq "LOCK3: the first close, let go, delivers, and the sum reads its writes" "0|state=delivered|yes" \
  "$PL_RC|$(co_step_answer "$PL" | tail -1)|$([ "$(lk_sum "$PL")" != "$PL_SUM" ] && echo yes || echo no)"
expect_eq "LOCK4: …and releases its lock" "no" "$([ -e "$PL/.bionic/docs/record/wave-01-fixture/close.lock" ] && echo yes || echo no)"
PL_SUM="$(lk_sum "$PL")"
run_close "$PL" run
expect_eq "LOCK5: a close after it says already closed, exits 0 and writes nothing" "0|already closed|$PL_SUM" "$CO_RC|$CO_OUT|$(lk_sum "$PL")"
# The first section's delivering close met a lock whose holder is dead.
expect_eq "LOCK6: a lock whose holder is dead is taken over: the close delivers and lets it go" "0|state=delivered|no" "$DL_RC|$(co_step_answer "$DL" | tail -1)|$(co_has "$DL_LOCK")"

# co_hold is read out of the script and run with the state its re-read finds; the ledger's opener is a spy.
# fails-when: a refusal opens its ask before reading the run's state again, so a delivery that overtook it is held.
rh_hold() {  # <state the re-read finds> -> `opened` when the ask is opened, else nothing
  : > "$SANDBOX/rh-opened"
  RH_F="$SANDBOX/rh-opened" RH_STATE="$1" bash -c 'eval "$(awk "index(\$0, \"co_hold() {\") == 1 || index(\$0, \"co_delivered_now() {\") == 1 { p = 1 } p { print } p && /^}/ { p = 0 }" "$1")"
    owed_open() { echo opened >> "$RH_F"; }; owed_list() { :; }; owed_close() { :; }; co_hold_sid() { CO_HOLD_SID=x; }
    proof_hold_end() { :; }; co_ask() { printf "n=9\nstate=%s\n" "$RH_STATE"; }
    CO_HOLD=yes; ROOT=r; PLAN=p; co_hold "held" "bionic: close-out refused — x"' _ "$SCRIPT" 2>/dev/null
  cat "$SANDBOX/rh-opened"
}
expect_eq "LOCK7: a refusal opens its ask on a run that reads open, and none on a run its re-read finds delivered" "opened|" \
  "$(rh_hold open)|$(rh_hold delivered)"

section "ISSUES — REQ-29: the close lists the issues its requirements name and closes the delivered ones as the project's account"
# fails-when: the reader takes an issue from a requirement's provenance text; a waived or unproved criterion counts as
# delivered, or a named issue is on neither list; the close closes an issue on the left list, closes one before the run
# reads delivered, or calls the host outside the account's token; a host that fails holds the merge, opens an ask or
# undoes the delivery; an issues: line out of its place is read rather than refused.
IS_REQ_REL=".bionic/docs/plans/epic-fx/wave-01-fixture.requirements.md"
is_requirements() {  # -> a requirements file of four: the first names 7, the second 9 and issue 8 in its provenance alone, the third 10, the last none
  printf '%s\n' '# fixture wave · requirements' '' '## Goal' '' 'Close the fixture'"'"'s issues.' '' '## Theme 1 — issues' '' \
    '### REQ-1 — One proved' '' 'The first is proved.' '' 'provenance: the fixture' 'issues: 7' '' '- AC-1.1 It is proved. Fails when: never.' '' \
    '### REQ-2 — One waived' '' 'The second is waived.' '' 'provenance: issue 8; named in the text alone' 'issues: 9' '' '- AC-2.1 It is waived. Fails when: never.' '' \
    '### REQ-3 — One unproved' '' 'The third is left unproved.' '' 'provenance: the fixture' 'issues: 10' '' '- AC-3.1 It is not proved. Fails when: never.' '' \
    '### REQ-4 — No issue' '' 'The fourth names none.' '' 'provenance: the fixture' '' '- AC-4.1 It names no issue. Fails when: never.'
}
is_fixture() {  # <name> -> IS_P, a project at step 8 released as 9.9.9: the first requirement's criterion proved, the second's
  # waived, the third's in the requirements (is_requirements') alone, since the gate refuses a close over a pending
  # criterion of the plan's; its config naming acct-own; IS_GH, the PATH of its stand-in host at <project>-host
  local p
  p="$(co_fixture "$1")"; IS_P="$p"; advance_to "$p" 8
  awk '{ print } /^walk:/ { print "release: 9.9.9" }
    /^\| — \| fixture \| AC-1 \|/ { for (i = 1; i <= 2; i++) printf "| REQ-%d | fixture | AC-%d.1 | T1 | `bash tests/close-out-1.test.sh` | the issue is closed or left wrongly |\n", i, i }' \
    "$p/$PLAN_REL" > "$p/$PLAN_REL.n" && mv "$p/$PLAN_REL.n" "$p/$PLAN_REL"
  printf '%s\n' 'run/v1|ev=proof|ac=AC-1.1|evidence=record/generic-evidence.md|auditor=CONFIRMED|at=2026-10-04T12:20:00Z' \
    'run/v1|ev=waiver|ac=AC-2.1|by=fixture|said=I waive AC-2.1 for the fixture|at=2026-10-04T12:21:00Z' >> "$(co_log "$p")"
  seal_fixture "$p/$PLAN_REL" "$p/$LOG_REL"
  co_approve_release "$p" 9.9.9
  is_requirements > "$p/$IS_REQ_REL"
  printf 'host-account: acct-own\n' >> "$p/.bionic/config.yaml"
  # The suite's world is named first, so the rehearsal's library makes none of its own whose exit would run this suite's
  # cleanup inside the substitution.
  IS_GH="$( { trap - EXIT; WORLD_ROOT="$SANDBOX"; . "$CO_HERE/lib/rehearsal.sh" >/dev/null && rh_host "$p-host" >/dev/null \
    && printf '%s' "$RH_GHPATH"; } 2> "$SANDBOX/is-host.err")" && [ -x "$p-host/bin/gh" ] \
    || { cat "$SANDBOX/is-host.err" >&2; maker_stop is_fixture "no stand-in host at $p-host"; }
  printf 'acct-own tok-own\n' > "$p-host/bin/gh.accounts"
  printf '%s\n' '7|OPEN' '8|OPEN' '9|OPEN' '10|OPEN' > "$p-host/bin/gh.issues"
}
is_line() { printf '%s\n' "$CO_OUT" | /usr/bin/grep "^$1" | head -1; }  # <prefix> -> the close's first line opening with it
is_state() { awk -F'|' -v n="$2" '$1 == n { print $2 }' "$1-host/bin/gh.issues"; }  # <project> <issue> -> its state on the stand-in

is_fixture p-issues; PIS="$IS_P"
PATH="$IS_GH" run_close "$PIS" check
expect_eq "IS-0 check names the issues it would close and those it leaves, and calls no host" \
  "0|issues: would close 7 on the host as acct-own; left 9 (AC-2.1 waived), 10 (AC-3.1 not proved)|no" \
  "$CO_RC|$(is_line 'issues: ')|$([ -s "$PIS-host/bin/gh.log" ] && echo yes || echo no)"
PATH="$IS_GH" run_close "$PIS" run
expect_eq "IS-1 run delivers, listing 7 delivered and 9 and 10 left with each criterion and reason: issue 8, named in provenance alone, on neither list" \
  "0|issues: delivered 7; left 9 (AC-2.1 waived), 10 (AC-3.1 not proved)" "$CO_RC|$(is_line 'issues: ')"
[ "$CO_RC" = 0 ] || printf '%s\n' "$CO_OUT" | tail -6 | sed 's/^/    | /'
expect_eq "IS-2 …closes issue 7 alone on the host, once, its comment naming the release" "1|yes" \
  "$(/usr/bin/grep -c '^issue close ' "$PIS-host/bin/gh.log" | tr -d ' ')|$(/usr/bin/grep '^issue close ' "$PIS-host/bin/gh.log" | /usr/bin/grep -q '^issue close 7 --comment .*9\.9\.9' && echo yes)"
expect_eq "IS-3 …as acct-own: every issue call the host logged carries its token" "yes|0" \
  "$(/usr/bin/grep -q '^tok-own issue close$' "$PIS-host/bin/gh.token" && echo yes)|$(awk '$2 == "issue" && $1 != "tok-own"' "$PIS-host/bin/gh.token" | wc -l | tr -d ' ')"
expect_eq "IS-4 …so the host holds 7 closed and 8, 9 and 10 open, and the close says 7 is closed after the delivery" "CLOSED|OPEN|OPEN|OPEN|yes" \
  "$(is_state "$PIS" 7)|$(is_state "$PIS" 8)|$(is_state "$PIS" 9)|$(is_state "$PIS" 10)|$(printf '%s\n' "$CO_OUT" | awk '/^step9: delivered: / { d = 1 } d && /^issue 7: closed on the host as acct-own$/ { f = 1 } END { print (f ? "yes" : "no") }')"

# With no account named the first host call is the issue's own, so its failure is what the close reports.
is_fixture p-issues-fail; PIF="$IS_P"
awk '!/^host-account:/' "$PIF/.bionic/config.yaml" > "$PIF/.bionic/config.yaml.n" && mv "$PIF/.bionic/config.yaml.n" "$PIF/.bionic/config.yaml"
printf 'HTTP 502: the host is down\n' > "$PIF-host/bin/gh.fail"
PATH="$IS_GH" run_close "$PIF" run
expect_eq "IS-5 with the host failing the run still delivers, the close naming 7 as still open with the host's words, and holds nothing" \
  "0|n=9|yes|" "$CO_RC|$(co_step_answer "$PIF" | sed -n 1p)|$(contains "$(is_line 'issue 7: ')" 'issue 7: still open — HTTP 502: the host is down')|$(co_hold_state "$PIF" | /usr/bin/grep -x open)"

IS_CARD="$SANDBOX/is-card.requirements.md"
is_card() { bash -c '. "$1/run.sh" && . "$1/plan-read.sh" && plan_read_issues "$2"' _ "$REPO_ROOT/payload/scripts/lib" "$IS_CARD" 2>&1; echo "rc=$?"; }
is_requirements > "$IS_CARD"
expect_eq "IS-6 plan_read_issues reads each requirement's field with its criteria, and no number from provenance" \
  "REQ-1	7	AC-1.1|REQ-2	9	AC-2.1|REQ-3	10	AC-3.1|rc=0" "$(is_card | paste -sd'|' -)"
awk '{ if ($0 == "issues: 9") print "issues: 9, 12"; else print }' "$IS_CARD" > "$IS_CARD.n" && mv "$IS_CARD.n" "$IS_CARD"
expect_eq "IS-7 …two issues on the line are both read" "REQ-2	9 12	AC-2.1" "$(is_card | /usr/bin/grep '^REQ-2')"
for IS_BAD in after-criterion before-provenance no-number near-mark; do
  is_requirements | awk -v k="$IS_BAD" '
    k == "after-criterion" && $0 == "issues: 10" { next }
    k == "after-criterion" && /^- AC-3\.1 / { print; print "issues: 10"; next }
    k == "before-provenance" && $0 == "issues: 7" { next }
    k == "before-provenance" && $0 == "The first is proved." { print; print "issues: 7"; next }
    k == "no-number" && $0 == "issues: 7" { print "issues: #7"; next }
    k == "near-mark" && $0 == "issues: 7" { print $0 " in parts"; next }
    { print }' > "$IS_CARD"
  expect_regex "IS-8-$IS_BAD an issues: line out of its place, or holding no number, is refused by name" \
    '^issues refused — REQ-[13]: .*issues:.*rc=2$' "$(is_card | paste -sd' ' -)"
done

section "IN-PART — an issue marked in part stays open at the close, with one comment on what shipped"
# fails-when: the mark is ignored on its own line (11) or on another requirement's (12); a requirement not proved is said to
# have shipped (12), or an issue none answered gets a comment (9); a comment the host refused is not said (13).
is_fixture p-in-part; PIP="$IS_P"; IP_LOG="$PIP-host/bin/gh.log"
printf '%s\n' '11|OPEN' '12|OPEN' >> "$PIP-host/bin/gh.issues"
is_requirements | sed 's/^issues: 7$/&, 11 in part, 12, 13 in part/; s/^issues: 9$/& in part/; s/^issues: 10$/&, 12 in part/' > "$PIP/$IS_REQ_REL"
IP_LEFT="left 9 (AC-2.1 waived), 10 (AC-3.1 not proved)"
PATH="$IS_GH" run_close "$PIP" check
expect_eq "IP-1 check says which would get a comment and stay open, calling no host" \
  "issues: would close 7 on the host as acct-own; would leave open with a comment 11, 12, 13; $IP_LEFT|no" "$(is_line 'issues: ')|$(co_has "$IP_LOG")"
PATH="$IS_GH" run_close "$PIP" run
expect_eq "IP-2 run delivers, says a comment the host refused, and leaves 11 open" "0|issues: delivered 7; in part 11, 12, 13; $IP_LEFT|yes|OPEN" \
  "$CO_RC|$(is_line 'issues: ')|$(contains "$CO_OUT" "issue 13: no comment made — GraphQL: ")|$(is_state "$PIP" 11)"
IP_SAYS="--body 9.9.9 (wave-01-fixture) answers this issue in part: REQ-1 — One proved. The rest stays open."
expect_eq "IP-3 …7 alone closed, and one comment each on 11 and 12, naming the release and the proved requirement" \
  "issue close 7|issue comment 11 $IP_SAYS|issue comment 12 $IP_SAYS" "$(sed -n 's/ --comment .*//; /^issue c/p' "$IP_LOG" | paste -sd'|' -)"

section "DRY-CHECK — the dry check opens no question and prints its whole refusal"
# fails-when: check holds the merge, the gate it asks opens its waiver, or run no longer opens both (DC-1); a refusal is cut
# to its first line (DC-2); run asks the gate after its first acts (4x to 4ac).
PDC="$(co_fixture p-dry)"; advance_to "$PDC" 8; DC_LOG="$(co_log "$PDC")"
sed 's/^| — | fixture | AC-1 |.*/&\
| REQ-1 | x | AC-1.1 | T3 | x | x |/' "$PDC/$PLAN_REL" > "$SANDBOX/dc" && cat "$SANDBOX/dc" > "$PDC/$PLAN_REL"
echo 'run/v1|ev=proof|ac=AC-1.1|evidence=n/a|at=2026-10-04T12:20:00Z' >> "$DC_LOG"; seal_fixture "$PDC/$PLAN_REL" "$PDC/$LOG_REL"
dc_asks() { sed -n 's/.*|ev=ask|key=\([^|]*\)|.*/\1/p' "$DC_LOG" | sort | paste -sd' ' -; }
DC_SUM="$(sha_of "$PDC/$PLAN_REL")"
run_close "$PDC" check; DC_ASKS="$(dc_asks)"; DC_OUT="$CO_OUT"
run_close "$PDC" run
expect_eq "DC-1 of a run the gate refuses, check leaves no question; run leaves the held merge and the gate's waiver" \
  "|hold:merge waive:AC-1.1" "$DC_ASKS|$(dc_asks)"
DC_SAID="$(printf '%s\n' "$CO_OUT" | sed -n '/^bionic: commit refused/,/^Fix: /p')"
expect_eq "DC-2 …check prints that refusal whole, as run does, and the whole one of the plan as it stands" "yes|yes|yes" \
  "$(contains "$DC_SAID" "a user decision.")|$(contains "$DC_OUT" "$DC_SAID")|$(contains "$DC_OUT" "- owed at 15: Step 8's cleanup")"

expect_eq "4v: run refuses rc 2" "2" "$CO_RC"
expect_eq "4x: …before the first act: no merge: line was reported" "no" "$(contains "$CO_OUT" "merge: ")"
expect_eq "4y: …wt/01-x is still there" "yes" "$(branch_exists "$PDC" "wt/01-x")"
expect_eq "4z: ….bionic/tmp/ still holds its three entries" "3" "$(tmp_entries "$PDC")"
expect_eq "4aa: …no continuation was written" "no" "$(co_has "$PDC/$CONT_REL")"
expect_eq "4ac: …the plan is byte-for-byte what it was" "$DC_SUM" "$(sha_of "$PDC/$PLAN_REL")"
expect_eq "4af: …and run on a plan whose evidence stands exits 0" "0" "$DL_RC"
expect_eq "4ah: …and the attestation after step 8's event, as before" "yes" "$(contains "$DL_OUT" "gate: ok")"

section "ARCHIVE-AGAIN — AC-31.2: the close run again finishes the archive a delivered run left unfinished"
# FIXTURE FIDELITY: the first close delivers and its archive refuses on a file of other bytes at the plan's place in
# the archive, the state a real refusal leaves: step 9 standing with no archived= and the plan still under plans/.
# fails-when: the second close answers `already closed` and moves nothing, needs a file moved by hand, or writes a
# step 9 that drops the delivery's words; a close after the archive's line stands moves or writes anything.
PG="$(co_fixture p-again-arch)"; advance_to "$PG" 8; rm -f "$PG/$EPIC_REL"
PG_AT="$SANDBOX/p-again-arch-archive/${PG##*/}/$PLAN_REL"; mkdir -p "${PG_AT%/*}"; printf 'another run\n' > "$PG_AT"
run_close "$PG" run
PG_S9="$(co_step_answer "$PG")"
expect_eq "AG0: precondition: the first close delivers, its archive refused, step 9 with no archived= and the plan in place" "2|state=delivered|no|yes" \
  "$CO_RC|$(printf '%s\n' "$PG_S9" | tail -1)|$(contains "$PG_S9" "archived=")|$([ -f "$PG/$PLAN_REL" ] && echo yes || echo no)"
run_close "$PG" check
expect_eq "AG1: check on it names what run would finish, and moves nothing" "0|yes|yes" \
  "$CO_RC|$(contains "$CO_OUT" "already closed, its archive unfinished")|$([ -f "$PG/$PLAN_REL" ] && echo yes || echo no)"
rm -f "$PG_AT"
run_close "$PG" run
PG_S9B="$(co_step_answer "$PG" 9)"
expect_eq "AG2: the same close again moves the plan and writes the archive's line on the delivery's step" "0|no|yes|yes|$(printf '%s\n' "$PG_S9" | sed -n 's/^delivered=//p')" \
  "$CO_RC|$([ -f "$PG/$PLAN_REL" ] && echo yes || echo no)|$([ -f "$PG_AT" ] && echo yes || echo no)|$(contains "$PG_S9B" "archived=bionic: archived ")|$(printf '%s\n' "$PG_S9B" | sed -n 's/^delivered=//p')"
expect_eq "AG3: …its archived: line printed, and no second delivery said" "yes|no" \
  "$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -q '^archived: bionic: archived ' && echo yes || echo no)|$(printf '%s\n' "$CO_OUT" | /usr/bin/grep -q '^step9: ' && echo yes || echo no)"
mkdir -p "$PG/${PLAN_REL%/*}"; cp "$PG_AT" "$PG/$PLAN_REL"; PG_SUM="$(lk_sum "$PG")"
run_close "$PG" run
expect_eq "AG4: once the archive's line stands, the close says already closed and writes nothing" "0|already closed|$PG_SUM" "$CO_RC|$CO_OUT|$(lk_sum "$PG")"

section "BULK-AGAIN — closing again a run delivered or abandoned earlier clears its working records the same way"
# FIXTURE FIDELITY: the delivered run is a copy of the first section's delivering close, records then planted in its
# record, the state an older close leaves;
# the abandoned run's log carries the abandon event a stop writes. Both sit in an open epic.
# fails-when: only the run in hand can be cleared, so the second close answers `already closed` and moves nothing; the
# run's log or continuation moves; an abandoned run is written delivered; a close after the clearing moves or writes.
ba_in() { [ -f "$1" ] && echo yes || echo no; }
PB="$SANDBOX/p-bulk-again"; co_clone "$DL" "$PB" || maker_stop co_clone "no copy of $DL at $PB"
PB_R="$PB/.bionic/docs/record/wave-01-fixture"; PB_A="$SANDBOX/p-bulk-again-archive/${PB##*/}/.bionic/docs/record/wave-01-fixture"
expect_eq "BA0: precondition: the first close delivers, its archive's line standing, the plan kept by the open epic" "0|state=delivered|yes|yes" \
  "$DL_RC|$(co_step_answer "$PB" | tail -1)|$(contains "$(co_step_answer "$PB")" "archived=")|$(ba_in "$PB/$PLAN_REL")"
mkdir -p "$PB_R/older"; printf 'an older brief\n' > "$PB_R/older/T1.md"; printf 'left\n' > "$PB_R/left.md"
run_close "$PB" check
expect_eq "BA1: check on it says run finishes it, and moves nothing" "0|yes|yes" \
  "$CO_RC|$(contains "$CO_OUT" "already closed, its archive unfinished")|$(ba_in "$PB_R/left.md")"
run_close "$PB" run
expect_eq "BA2: closing the delivered run again moves its working records, its log and continuation stay, and it reads delivered" \
  "0|yes|yes|no|no|yes|yes|state=delivered" \
  "$CO_RC|$(ba_in "$PB_A/older/T1.md")|$(ba_in "$PB_A/left.md")|$(ba_in "$PB_R/older/T1.md")|$(ba_in "$PB_R/left.md")|$(ba_in "$PB/$LOG_REL")|$(ba_in "$PB/$CONT_REL")|$(co_step_answer "$PB" | tail -1)"
expect_eq "BA3: …the moved records said in the archive's line, with their size" "yes" "$(contains "$CO_OUT" "bionic: archived the run's working records, 2 files, 20 B: $(cd "$PB" && pwd -P)/.bionic/docs/record/wave-01-fixture/ -> ")"
PB_SUM="$(lk_sum "$PB")"; run_close "$PB" run
expect_eq "BA4: a close after it says already closed and writes nothing" "0|already closed|$PB_SUM" "$CO_RC|$CO_OUT|$(lk_sum "$PB")"

PD="$(co_fixture p-bulk-gone)"; advance_to "$PD" 6
printf 'run/v1|ev=abandon|why=superseded|at=2026-10-04T12:30:00Z\n' >> "$(co_log "$PD")"
PD_R="$PD/.bionic/docs/record/wave-01-fixture"; PD_A="$SANDBOX/p-bulk-gone-archive/${PD##*/}/.bionic/docs/record/wave-01-fixture"
mkdir -p "$PD_R/briefs"; printf 'a brief\n' > "$PD_R/briefs/T1.md"
run_close "$PD" run
expect_eq "BA5: closing an abandoned run moves its working records; its log stays and it reads abandoned at its own step" \
  "0|yes|no|yes|n=6|state=abandoned" \
  "$CO_RC|$(ba_in "$PD_A/briefs/T1.md")|$(ba_in "$PD_R/briefs/T1.md")|$(ba_in "$PD/$LOG_REL")|$(co_step_answer "$PD" | sed -n 1p)|$(co_step_answer "$PD" | tail -1)"
PD_SUM="$(lk_sum "$PD")"; run_close "$PD" run
expect_eq "BA6: a close after it says already closed and writes nothing" "0|already closed|$PD_SUM" "$CO_RC|$CO_OUT|$(lk_sum "$PD")"

section "ROWS-OUT — AC-31.3: the close's refusal for a writer still out names the command that stops it"
# The refusal is read out of its script and run over the real lib/patrol.sh, its roster reader a stub.
# fails-when: the refusal names no command, or names it in words of its own rather than the clause.
RO_ROW="$(printf 'T4\tw-T4\tabcdef0123456789')"
ro_close() {
  RO_ROW="$RO_ROW" bash -c '. "$1/lib/loader.sh" && . "$1/lib/patrol.sh" || exit 9
    eval "$(awk "index(\$0, \"co_rows_out() {\") == 1 { p = 1 } p { print } p && /^}/ { exit }" "$1/close-out.sh")"
    patrol_rows_out() { printf "%s\n" "$RO_ROW"; }; plugin_root() { printf /PR; }; _co_held() { printf "%s\n" "$2"; exit 2; }
    PLAN=p; co_rows_out' _ "$REPO_ROOT/payload/scripts" 2>&1
}
RO_STOP="$(bash -c '. "$1/lib/loader.sh" && . "$1/lib/patrol.sh" && patrol_rows_out_stop /PR/hooks/stop-orders.sh' _ "$REPO_ROOT/payload/scripts" 2>&1)"
expect_eq "RO0: the clause names the stop order's command" "yes" "$(contains "$RO_STOP" "bash /PR/hooks/stop-orders.sh order <name>")"
RO_C="$(ro_close)"
expect_eq "RO1: the close's refusal names the row, its writer and the clause" "yes|yes" \
  "$(contains "$RO_C" "rows out: T4 (w-T4 on roster abcdef01)")|$(contains "$RO_C" "$RO_STOP")"

section "ROWS-LANDED — AC-3.1: a landed row's writer, still open on the roster, does not hold the close; a row not landed still does"
# The real patrol_rows_out runs over a fixture plan and its log, with the roster the close reads; nothing in it is stubbed.
# fails-when: the roster is asked about a landed (or dropped) row, so its idle writer is named in `rows out:`; or the question
# is dropped for every row, so a writer of a row not landed is no longer named.
RL="$(co_fixture rows-landed)"; advance_to "$RL" 8
awk '{ print } index($0, "| T2 | 4 | build |") == 1 { print "| T3 | 9 | close | the close | — | 10 | AC-1 | .bionic/docs/record/wave-01-fixture/continuation.md | record/wave-01-fixture/continuation.md |" }' \
  "$RL/$PLAN_REL" > "$RL/$PLAN_REL.c" && mv "$RL/$PLAN_REL.c" "$RL/$PLAN_REL" && seal_fixture "$RL/$PLAN_REL" "$RL/$LOG_REL"
RL_PLAN="$RL/$PLAN_REL"
RL_RF="$RL/.bionic/tmp/roster-rows-landed.state"; roster_header > "$RL_RF"
for RL_ROW in T1 T3; do
  roster_row_fixture session=rows-landed name="w-$RL_ROW" row="$RL_ROW" agent_id="a-$RL_ROW-1111111111111111" plan="$RL_PLAN" >> "$RL_RF"
done
rl_out() {  # <plan> -> patrol_rows_out's answer, in the project, as the session that holds the roster
  ( in_fixture "$RL" || exit 9
    HOME="$SB_HOME" CLAUDE_PROJECT_DIR="" BIONIC_PLUGIN_ROOT="$REPO_ROOT/payload" BIONIC_CLAUDE_HOME="$SB_HOME/.claude" CLAUDE_CODE_SESSION_ID=rows-landed \
      bash -c '. "$1/lib/loader.sh" && . "$1/lib/patrol.sh" && patrol_rows_out "$2"' _ "$REPO_ROOT/payload/scripts" "$1" ) 2>&1
}
RL_STATES="$(bash -c '. "$1/lib/loader.sh" && bionic_need units.sh units_rows && units_rows "$2"' _ "$REPO_ROOT/payload/scripts" "$RL_PLAN" 2>/dev/null \
  | awk -F'\t' '$1 == "T1" || $1 == "T3" { print $1 "=" $10 }' | paste -sd' ' -)"
expect_eq "RL0: precondition: T1 is landed and the close row is not" "T1=landed T3=pending" "$RL_STATES"
RL_HELD="$(rl_out "$RL_PLAN")"
expect_eq "RL1: the writer of the row not landed holds the close, named with its row" "T3|w-T3|rows-landed" "$(printf '%s\n' "$RL_HELD" | awk -F'\t' '$1 == "T3" { print $1 "|" $2 "|" $3 }')"
expect_eq "RL2: …and the idle writer of the landed row is not named" "1" "$(printf '%s\n' "$RL_HELD" | grep -c .)"

section "WORLD — the close-out project is built once a run, and each copy reads as a build from nothing"
# fails-when: a suite's project is built from nothing under the run's store, or its copy keeps the build's paths in its worktree, its archive root or its run's copy of the log.
wd_read() {  # <project> -> close-out's check, the worktrees, the log the seal's copy names, config and plan; paths and heads folded
  run_close "$1" check
  { printf 'rc=%s\n%s\n' "$CO_RC" "$CO_OUT"; fixture_git "$1" worktree list --porcelain
    bash -c '. "$1/log.sh" && log_copy_of "$2" && printf "copy=%s\n" "$LOG_COPY_LOG"' _ "$REPO_ROOT/payload/scripts/lib" "$1/$PLAN_REL"
    cat "$1/.bionic/config.yaml" "$1/$PLAN_REL"; } 2>&1 | sed -e "s#$1#<P>#g" -E -e 's/[0-9a-f]{40}/<H>/g' -e 's/ @ [0-9a-f]{7}/ @ <h>/g'
}
WD_S="$SANDBOX/wd-store"; mkdir -p "$WD_S"; (cd "$BIONIC_SCRIPTS_DIR" && pwd -P) > "$WD_S/tree"
WD_A="$(BIONIC_TEST_WORLDS="$WD_S" co_fixture wd-a)"; WD_B="$(BIONIC_TEST_WORLDS="$WD_S" co_fixture wd-b)"
expect_eq "WORLD1: two asks under one store make one build, and each project stands at its own name" \
  "1|1|$SANDBOX/wd-a|$SANDBOX/wd-b" \
  "$(ls -d "$WD_S"/co-fixture.* 2>/dev/null | wc -l | tr -d ' ')|$(ls "$WD_S"/co-fixture.*/ready 2>/dev/null | wc -l | tr -d ' ')|$WD_A|$WD_B"
WD_F="$(unset BIONIC_TEST_WORLDS; WORLD_ROOT="$SANDBOX" world_get co-fixture co_world)/fx"; WD_FR="$(wd_read "$WD_F")"
expect_contains "WORLD2: precondition: the build read in place reads its wave tree" "worktree <P>-wave" "$WD_FR"
expect_contains "WORLD2b: …its log's copy" "copy=<P>/$LOG_REL" "$WD_FR"
expect_contains "WORLD2c: …and its archive root" "archive-root: <P>-archive" "$WD_FR"
expect_eq "WORLD3: a copy from the store reads as the build" "$WD_FR" "$(wd_read "$WD_B")"
WD_C="$(unset BIONIC_TEST_WORLDS; co_fixture wd-c)"
expect_eq "WORLD4: …and so does a copy made with no store" "$SANDBOX/wd-c|$WD_FR" "$WD_C|$(wd_read "$WD_C")"
advance_to "$WD_A" 8
expect_eq "WORLD5: a copy takes the suite's writes" "n=8" "$(co_step_answer "$WD_A" | grep -x 'n=8')"

finish
