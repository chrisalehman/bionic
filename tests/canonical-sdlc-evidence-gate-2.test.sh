#!/bin/bash
# The evidence gate, shard 2; helpers: tests/canonical-sdlc-evidence-gate.prelude.sh.

set -euo pipefail

. "$(dirname "$0")/lib/resolve-roots.sh"
. "$(dirname "$0")/canonical-sdlc-evidence-gate.prelude.sh"
. "$(dirname "$0")/lib/assert.sh"
. "$(dirname "$0")/lib/regression-fixture.sh"
. "$(dirname "$0")/lib/bound-marker.sh"
. "$(dirname "$0")/lib/roster-row.sh"
. "$(dirname "$0")/lib/run-log.sh"

HOOK="${BIONIC_HOOKS_DIR}/bash-walls.sh"

# fails-when: a Step 9 with no delivery (29b), or a target's missing trio (29d), is admitted.
section "Section 29: Step 9's delivery, and the trio a named target owes"

s29_home() {  # <deploy_target> -> S29_H, a run at 15 at Step 9 whose step event holds no delivery
  local q p; S29_H=$(make_home); eg_head_repo "$S29_H"
  p=$(eg_page "$S29_H" 9 "run/v1|ev=proof|kind=regression|head=$EG_HEAD|evidence=record/floor.log|at=2026-10-04T01:00:00Z" \
    $(for q in evidence adversarial structure; do printf 'run/v1|ev=proof|kind=review|head=%s|question=%s|result=pass|scope=piece|reader=w-read|evidence=record/generic-evidence.md|at=2026-10-04T01:00:01Z\n' "$EG_HEAD" "$q"; done) \
    "run/v1|ev=proof|ac=AC-1.1|evidence=record/generic-evidence.md|at=2026-10-04T01:00:02Z")
  awk -v t="$1" '/^deploy_target: /{ $0 = "deploy_target: " t } { print }' "$p" > "$p.t" && mv "$p.t" "$p"
  seal_fixture "$p"
}
s29_home none
expect_block "29b Step 9 without its delivery → block naming it" "$S29_H" 'git commit -m "x"' "Step 9's delivery"
s29_home local-harness
expect_block "29d Step 9, deploy_target named, the trio missing → block naming it" "$S29_H" 'git commit -m "x"' "deployed"

# The gate reads the plan as the call starts, so an edit then commit is judged on the old plan.

section "Section 31: refusal names the edit-then-commit split"

# s31_home -> S31_H: Step 6, readings and floor proved, criterion 1 proved, 2 pending; P31, its page.
s31_home() {
  local q; S31_H=$(make_home); eg_head_repo "$S31_H"
  P31=$(eg_page "$S31_H" 6 "run/v1|ev=proof|kind=regression|head=$EG_HEAD|evidence=record/floor.log|at=2026-10-04T01:00:00Z" \
    $(for q in evidence adversarial structure; do printf 'run/v1|ev=proof|kind=review|head=%s|question=%s|result=pass|scope=piece|reader=w-read|evidence=record/generic-evidence.md|at=2026-10-04T01:01:00Z\n' "$EG_HEAD" "$q"; done) \
    "run/v1|ev=proof|ac=AC-1.1|evidence=record/generic-evidence.md|at=2026-10-04T01:02:00Z")
  awk '{ print } /^\| REQ-1 \| fixture \| AC-1\.1 /{ print "| REQ-1 | fixture | AC-2 | hermetic | `tests/b.test.sh` | the second is wrong |" }' "$P31" > "$P31.t" && mv "$P31.t" "$P31"
  seal_fixture "$P31"
}
s31_home; h31a="$S31_H"; p31a="$P31"
cmd31a=$(printf 'python3 - <<%s\nopen("%s","a").write("\\nAC-2:\\n  tier-run: x\\n")\nEOF\ngit commit -m "discharge AC-2"' "'EOF'" "$p31a")

expect_block "31a the split line does not displace the original refusal" "$h31a" "$cmd31a" "AC-2"

s31_home; h31b="$S31_H"

run_hook "$h31a" 'git commit -m "x"'
if [ "$HOOK_EXIT" -eq 2 ] \
   && grep -q "AC-2" <<<"$HOOK_VSTDERR" \
   && ! grep -q "also writes the plan" <<<"$HOOK_STDERR"; then
  ok "31c plain commit refusal carries no split line"
else
  no "31c plain commit refusal carries no split line" "expected a block naming AC-2 with NO split line; exit=$HOOK_EXIT stderr='$HOOK_STDERR'"
fi

s31_home; h31d="$S31_H"; p31d="$P31"
printf 'run/v1|ev=proof|ac=AC-2|evidence=record/generic-evidence.md|at=2026-10-04T01:03:00Z\n' >> "$(plan_fixture_log "$p31d")"
seal_fixture "$p31d"
expect_allow "31d naming the plan in an otherwise-clean commit → allow, silent" "$h31d" "python3 -c \"open('$p31d','a')\" && git commit -m \"x\""

# fails-when: single reads as auditor-required (m32-single), or an unknown rigor as not (m32-norigor); an empty cell
# passes at 6 (m32-6v), a REFUTED one at 8 (m32-8r), or a T4 row the auditor refuted (m32-t4r).

section "Section 32b: the auditor and the confirmation, read from the run"

m32_home() {  # <step> <rigor, or - for none> <eval type> <evidence review: pass|fail|none, waived unless pass> [<log line>...]
  local q; M32_H=$(make_home); eg_head_repo "$M32_H"; git -C "$M32_H" branch wave/01-fixture 2>/dev/null
  P32=$(eg_page "$M32_H" "$1" "run/v1|ev=proof|kind=regression|head=$EG_HEAD|evidence=record/floor.log|at=2026-10-04T01:00:00Z" \
    $(for q in adversarial structure; do printf 'run/v1|ev=proof|kind=review|head=%s|question=%s|result=pass|scope=piece|reader=w-read|evidence=record/generic-evidence.md|at=2026-10-04T01:00:01Z\n' "$EG_HEAD" "$q"; done))
  case "$2" in -) awk '!/^rigor: /' "$P32" ;; *) awk -v r="$2" '/^rigor: /{ $0 = "rigor: " r } { print }' "$P32" ;; esac \
    | awk -v t="$3" '{ sub(/\| AC-1\.1 \| hermetic \|/, "| AC-1.1 | " t " |"); print }' > "$P32.t" && mv "$P32.t" "$P32"
  case "$4" in
    pass|fail) printf 'run/v1|ev=proof|kind=review|head=%s|question=evidence|result=%s|scope=piece|reader=w-read|evidence=record/generic-evidence.md|at=2026-10-04T01:00:03Z\n' "$EG_HEAD" "$4" >> "$(plan_fixture_log "$P32")" ;;
  esac
  [ "$4" = pass ] || printf 'run/v1|ev=waiver|question=evidence|head=%s|by='"$GIT_AUTHOR_NAME"'|said=ship it|at=2026-10-04T01:00:04Z\n' "$EG_HEAD" >> "$(plan_fixture_log "$P32")"
  [ "$1" != 8 ] || printf 'run/v1|ev=step|n=8|cleanup=n/a|at=2026-10-04T01:00:05Z\n' >> "$(plan_fixture_log "$P32")"
  printf 'run/v1|ev=proof|ac=AC-1.1|evidence=record/generic-evidence.md|at=2026-10-04T01:00:09Z\n' >> "$(plan_fixture_log "$P32")"
  shift 4; [ "$#" -eq 0 ] || printf '%s\n' "$@" >> "$(plan_fixture_log "$P32")"
  seal_fixture "$P32"
}
m32_ap='run/v1|ev=approval|key=AC-1.1|by='"$GIT_AUTHOR_NAME"'|said=I watched it hold|at=2026-10-04T01:00:10Z'
m32_home 6 double hermetic none
expect_block "m32-6v double rigor at 6, the evidence question waived with no review: the criterion owes the auditor's verdict" "$M32_H" 'git commit -m "x"' "get the auditor's verdict"
m32_home 6 double hermetic fail
expect_allow "m32-6r …and a REFUTED verdict, its review waived, is a verdict at 6: admitted" "$M32_H" 'git commit -m "x"'
m32_home 8 double hermetic fail
expect_block "m32-8r at 8 the same REFUTED row owes a ruling, naming the verdict" "$M32_H" 'git commit -m "x"' "verdict is 'REFUTED', not CONFIRMED"
m32_home 8 double hermetic pass
expect_allow "m32-8c at 8 a CONFIRMED row is ruled: admitted" "$M32_H" 'git commit -m "x"'
m32_home 8 double hermetic pass 'run/v1|ev=step|n=8b|cleanup=n/a|at=2026-10-04T01:00:11Z'
expect_allow "m32-8b …and at 8b, a step whose letter the gate reads off, the same row is admitted" "$M32_H" 'git commit -m "x"'
m32_home 8 single hermetic fail
expect_allow "m32-single at single rigor the column is unread: the REFUTED row is admitted at 8" "$M32_H" 'git commit -m "x"'
m32_home 8 - hermetic fail
expect_block "m32-norigor with no rigor the strict reading holds: the REFUTED row is refused at 8" "$M32_H" 'git commit -m "x"' "not CONFIRMED"
m32_home 8 double human pass "$m32_ap"
expect_allow "m32-t4c a T4 row CONFIRMED and confirmed by its approval is admitted at 8" "$M32_H" 'git commit -m "x"'
m32_home 8 double human pass
expect_block "m32-t4n …and with no approval naming it, awaits its person's confirmation" "$M32_H" 'git commit -m "x"' "AC-1.1 awaits its person's confirmation"
m32_home 6 reviewed hermetic pass
expect_block "m32-enum a rigor that names no level is refused on its rigor, ahead of the matrix" "$M32_H" 'git commit -m "x"' "rigor is not single or double"
m32_home 6 double hermetic pass
printf 'run/v1|ev=proof|ac=AC-1.1|evidence=TBD|at=2026-10-04T01:00:10Z\n' >> "$(plan_fixture_log "$P32")"
seal_fixture "$P32"
expect_block "m32-ph a criterion whose proof names a placeholder for its evidence is refused as one" "$M32_H" 'git commit -m "x"' "AC-1.1 has placeholder evidence evidence"
m32_home 8 double human fail "$m32_ap"
expect_block "m32-t4r a T4 row its approval confirms is refused while the auditor's REFUTED stands" "$M32_H" 'git commit -m "x"' "finding on AC-1.1 stands"

# No engagement marker: exit 0, both streams empty; each arm is refused with the marker back.

section "Section 34: no engagement marker — the gate is not there at all"

run_hook_full() {  # <home> <command> -> S34_EXIT / S34_OUT / S34_ERR
  local home_dir="$1" command="$2" input tmp_err tmp_out
  input=$(jq -n --arg c "$command" --arg cwd "$home_dir" --arg s "$EG_SID" \
            '{session_id: $s, tool_input: {command: $c}, cwd: $cwd}')
  tmp_err=$(mktemp); tmp_out=$(mktemp)
  eg_autobind "$home_dir"
  if HOME="$home_dir" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$EG_SID" \
       bash "$HOOK" <<< "$input" >"$tmp_out" 2>"$tmp_err"; then
    S34_EXIT=0
  else
    S34_EXIT=$?
  fi
  S34_OUT=$(cat "$tmp_out"); S34_ERR=$(cat "$tmp_err")
  rm -f "$tmp_err" "$tmp_out"
}

expect_silent() {  # <label> — asserts on the last run_hook_full
  if [ "$S34_EXIT" -eq 0 ] && [ -z "$S34_OUT" ] && [ -z "$S34_ERR" ]; then
    ok "$1"
  else
    no "$1" "expected exit 0 and total silence; got exit=$S34_EXIT stdout='$S34_OUT' stderr='$S34_ERR'"
  fi
}

expect_refused() {  # <label> — the control: the SAME fixture, marker restored
  expect_eq "$1" 2 "$S34_EXIT"
}

h34a=$(make_home)
eg_page "$h34a" 5 > /dev/null
unengage "$h34a"
run_hook_full "$h34a" 'git commit -m "x"'
expect_silent "34a a Step 5 with no regression proof passes an unengaged session"
engage "$h34a"
run_hook_full "$h34a" 'git commit -m "x"'
expect_refused "34a control: the same commit, marker restored, is REFUSED"

h34b=$(make_home)
eg_page "$h34b" 5 'run/v1|ev=step|n=banana|at=2026-10-04T01:00:00Z' > /dev/null
unengage "$h34b"
run_hook_full "$h34b" 'git commit -m "x"'
expect_silent "34b a step that is not a number passes an unengaged session"
engage "$h34b"
run_hook_full "$h34b" 'git commit -m "x"'
expect_refused "34b control: plan hygiene still refuses the ENGAGED session"

h34c=$(make_home)
p34c=$(mktemp -d); cleanup_dirs+=("$p34c")
mkdir -p "$p34c/docs/bionic/plans/epic-01-demo"
plan_fixture --current 3 "$p34c/docs/bionic/plans/epic-01-demo/wave-01-x.plan.md" task > /dev/null
run_hook_with_project "$h34c" "$p34c" 'git commit -m "x"'
if [ "$HOOK_EXIT" -eq 0 ] && [ -z "$HOOK_STDERR" ]; then
  ok "34c the misplacement sweep does not fire in an unengaged session"
else
  no "34c the misplacement sweep does not fire in an unengaged session" "expected allow; exit=$HOOK_EXIT stderr='$HOOK_STDERR'"
fi
engage "$p34c"
run_hook_with_project "$h34c" "$p34c" 'git commit -m "x"'
if [ "$HOOK_EXIT" -eq 2 ] && grep -q "misplaced" <<<"$HOOK_VSTDERR"; then
  ok "34c control: the same tree, marker planted, is REFUSED as misplaced"
else
  no "34c control: the same tree, marker planted, is REFUSED as misplaced" "expected block; exit=$HOOK_EXIT stderr='$HOOK_STDERR'"
fi

h34d=$(make_home)
eg_page "$h34d" 5 > /dev/null

# A symlink at the marker is refused before it is followed.
unengage "$h34d"
ln -s "$h34a/.bionic/tmp/engaged-$EG_SID.state" "$h34d/.bionic/tmp/engaged-$EG_SID.state"
run_hook_full "$h34d" 'git commit -m "x"'
expect_silent "34d a SYMLINK at the marker path is not engagement"
rm -f "$h34d/.bionic/tmp/engaged-$EG_SID.state"

: > "$h34d/.bionic/tmp/engaged-99999999-8888-7777-6666-555555555555.state"
run_hook_full "$h34d" 'git commit -m "x"'
expect_silent "34d another session's marker is not engagement"

mkdir -p "$h34d/.bionic/tmp/engaged-$EG_SID.state"
run_hook_full "$h34d" 'git commit -m "x"'
expect_silent "34d a DIRECTORY at the marker path is not engagement"
rmdir "$h34d/.bionic/tmp/engaged-$EG_SID.state"

# Two open plans per root, so the newest and the session's disagree; 35b's evidence is on the older.

section "§ORDER-VERB, §WHOLE-RUN, §FIX-ROW, §APPROVED-HEAD — build, regression, review, release, approval, merge, through the verbs"
# tests/run.sh here prints the runner's verdict lines; a suite is green unless tests/red names it.
# fails-when: a regression runs beside an open build row or twice at one head; a fixed red asks a second run; current 8
# passes at a head not approved; a run naming no planned run starts, or its line carries no answers=.
OD_SID="6e7f8091-2a3b-4c4d-9e0f-1a2b3c4d5e6f"; OD_LIB="${BIONIC_HOOKS_DIR}/../payload/scripts/lib"
OD_ROOT="$(mktemp -d)"; cleanup_dirs+=("$OD_ROOT"); OD_RL="record/wave-01-fixture"
od_git() { git -C "$OD" "$@"; }
od_home() {  # <name> -> OD, a new repository under OD_ROOT at its base commit OD_B, engaged, with no plan yet
OD="$(cd "$OD_ROOT" && pwd -P)/$1"; OD_LOG=""
OD_REC="$OD/.bionic/docs/$OD_RL"; OD_PLAN="$OD/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md"
mkdir -p "$OD/.bionic/tmp" "$OD_REC" "${OD_PLAN%/*}" "$OD/.bionic/docs/specs/epic-99-fixture" "$OD/tests" "$OD/lib"
od_git init -q; od_git checkout -q -b wave/01-fixture
printf '.bionic/\n' > "$OD/.gitignore"; printf 'one\n' > "$OD/lib/b.sh"; : > "$OD/tests/red"
printf 'true\n' > "$OD/tests/a.test.sh"; printf 'true\n' > "$OD/tests/b.test.sh"
cat > "$OD/tests/run.sh" <<'OD_RUN'
#!/bin/bash
cd "$(dirname "$0")" || exit 1
p=0; f=0; bad=""; printf 'Gating suites: a.test.sh b.test.sh\n'
for s in a.test.sh b.test.sh; do
  if grep -qx "$s" red; then printf '  %s  ✗ FAIL\n' "$s"; f=$((f + 1)); bad="$bad    - $s"$'\n'; else printf '  %s  ✓ PASS\n' "$s"; p=$((p + 1)); fi
done
printf 'Gating: %s passed, %s failed\n' "$p" "$f"; [ "$f" -eq 0 ] && exit 0; printf 'Failed:\n%s' "$bad"; exit 1
OD_RUN
od_git add -A; od_git commit -qm base; OD_B="$(od_git rev-parse HEAD)"
: > "$OD/.bionic/tmp/engaged-$OD_SID.state"
printf '# r\n' > "$OD/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.requirements.md"
printf '# s\n' > "$OD/.bionic/docs/specs/epic-99-fixture/wave-01-fixture.spec.md"
for od_f in dispatch audit review docs generic-evidence; do printf 'fixture evidence\n' > "$OD_REC/$od_f.md"; done
}
od_home repo
od_row() { printf '| %s | %s | %s | %s | %s | %s | — | 30 | REQ-1 | %s | — | — | %s |\n' "$1" "$2" "$3" "$4" "$5" "$8" "$6" "$7"; }  # id step kind task agent Files status deps
od_plan() {  # <current> <log lines> <row>... -> OD_PLAN at 15, bound to this session: the fixture's page and events, the
  # run's own runs and verdicts kept, then each line given. The lines planted are the run's whole proof state.
  local cur="$1" sd="$2" keep=""; shift 2
  # The page's own events are dropped; a published line naming a commit is a landing of the run's, so it is kept.
  [ ! -f "${OD_LOG:-}" ] || keep="$(awk '!/^run\/v1\|ev=(step|approval|proof|dispatch|tree)\|/ && !(/^run\/v1\|ev=published\|/ && !/\|commit=/)' "$OD_LOG")"
  plan_fixture --current "$cur" "$OD_PLAN" wave "$@" > /dev/null; OD_LOG="$(run_log "$OD_PLAN")"
  awk -v b="$OD_B" '/^rigor: single$/ { $0 = "rigor: double" } /^use_worktree: true$/ { $0 = "use_worktree: false" }
    /^base-sha: / { print "base-sha: " b; print "integration-branch: main"; print "adrs: none — no decision this run"; next } { print }' "$OD_PLAN" > "$OD_PLAN.t" && mv "$OD_PLAN.t" "$OD_PLAN"
  { [ -z "$keep" ] || printf '%s\n' "$keep"; printf 'run/v1|ev=proof|ac=AC-1.1|evidence=%s/generic-evidence.md|at=2026-10-04T01:00:00Z\n' "$OD_RL"
    [ -z "$sd" ] || printf '%s\n' "$sd"; } >> "$OD_LOG"
  seal_fixture "$OD_PLAN" "$OD_LOG"
  bound_marker "$OD" "$OD_SID" "$OD_PLAN" >/dev/null 2>&1 || :
}
od_rows() {  # <T1 status> <T2 status> <T3 and T4 status> -> the order's rows: build, regression, review, release, integrate
  od_row T1 4 build 'the lib writer' implementor lib/b.sh "$1" 'approval:plan'
  od_row T2 5 test 'the whole regression' test-runner — "$2" 'approval:plan'
  od_row T3 6 review 'the critic' critic .bionic/docs/record/w/T3.md "$3" 'approval:plan'
  od_row T4 7 doc 'the release' implementor README.md "$3" 'approval:plan'
  od_row T5 8 integrate 'merge into main' orchestrator — pending 'approval:release, approval:merge'
}
od_poke() {  # <args...> -> OD_OUT, OD_RC: session-poker.sh as this session, in the repository, on a pinned machine
  OD_RC=0   # the gate is the fixture's own store, so its readers are the fixture's: regression-run asks it for a whole run
  OD_OUT="$(cd "$OD" && env CLAUDE_CODE_SESSION_ID="$OD_SID" HOME="$OD_ROOT/home" CLAUDE_CONFIG_DIR="$OD_ROOT/config" BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_FREE_MB=8192 BIONIC_PROBE_SWAP_PCT=0 \
    BIONIC_GATE_DIR="$OD_ROOT/gate" bash "${BIONIC_HOOKS_DIR}/session-poker.sh" "$@" 2>&1)" || OD_RC=$?
}
# ck_said <rc> <output> -> <rc>:<advance|refuse>, read from its words as the check exits 0 either way.
ck_said() {
  printf '%s:%s' "$1" "$(printf '%s\n' "$2" | awk 'index($0, "--check: would advance") { print "advance"; exit }
    index($0, "--check: would refuse") { print "refuse"; exit }')"
}
od_logs() { find "$OD_REC" -name 'regression-run-*.log' | wc -l | tr -d ' '; }
od_lrec() { run_log "$OD_PLAN" || printf '%s/none' "$OD_ROOT"; }
od_lall() { cat "$(od_lrec)" 2>/dev/null; }   # the record's lines: the run's log
od_state() { bash -c '. "$1/roots.sh" 2>/dev/null; . "$1/proof.sh" && proof_state "$2" "$3"' _ "$OD_LIB" "$OD_PLAN" "$OD" 2>/dev/null | cut -f1; }

od_plan 4 '' "$(od_rows pending pending pending; od_row T9 7 test 'a second regression. The suite runs again after the release.' test-runner .bionic/docs/record/w/T9.md pending 'approval:plan')"
printf '\n## T9 — a second regression\n\ncause: the suite runs again · removed by: the row\n' >> "$OD_PLAN"
cp "$OD_PLAN" "$OD_ROOT/before"; od_poke task-add T9
expect_eq "OV-1 AC-7.1 task-add of a regression row after the review and the release is refused (exit 1)" "1" "$OD_RC"
expect_eq "OV-1b …and the refusal is the validator's one line for T9, naming T3, the review row it follows" \
  'T9: the regression row comes after the review row T3; the order is build, regression, review, release: put T9 at step 5, ahead of T3' \
  "$(printf '%s\n' "$OD_OUT" | grep '^T9:' || :)"
expect_true "OV-1c …and the plan is byte-identical" cmp -s "$OD_ROOT/before" "$OD_PLAN"

od_plan 5 '' "$(od_rows pending pending pending)"
od_poke regression-run
expect_eq "WR-0 AC-2.4 a regression-run that names no run is refused (exit 1), nothing ran, naming each way to name one" "1|0|yes" \
  "$OD_RC|$(od_logs)|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -F -- '--for <row>' | /usr/bin/grep -F -- '--unplanned' | /usr/bin/grep -qF -- '--starter person' && echo yes)"
od_poke regression-run --for T1
expect_eq "WR-0b AC-2.4 …and --for a row that is no planned whole run is refused (exit 1), naming the plan's one, T2" "1|yes" \
  "$OD_RC|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q 'T1 is no planned whole run .* names T2' && echo yes)"
od_poke regression-run --for T2
expect_eq "WR-1 AC-6.1 a build row open: regression-run refuses (exit 1), and nothing ran" "1|0" "$OD_RC|$(od_logs)"
expect_contains "WR-1b …naming the open row" "T1 (step 4, pending)" "$OD_OUT"
od_plan 5 '' "$(od_rows landed pending pending)"
od_poke regression-run --for T2
expect_eq "WR-2 AC-6.1 every build row landed: one whole run at the head (exit 0, one log)" "0|1" "$OD_RC|$(od_logs)"
expect_eq "WR-2a AC-2.4 …its run line names the planned run it answers" "1" \
  "$(od_lall | /usr/bin/grep -c "^run/v1|ev=run|log=$OD_RL/regression-run-$OD_B.log|.*|answers=T2|")"
expect_eq "WR-2b …recording one verdict per suite at that commit" "2" "$(od_lall | /usr/bin/grep -c "^run/v1|ev=verdict|row=regression|commit=$OD_B|")"
od_poke regression-run --for T2
expect_eq "WR-3 AC-6.1 a second whole run at the same green head: refused (exit 1), no second log" "1|1" "$OD_RC|$(od_logs)"
expect_contains "WR-3b …saying the head has its whole run" "runs once at a head" "$OD_OUT"
od_poke proof-add regression "$OD_RL/regression-run-$OD_B.log"; printf 'notes\n' > "$OD/README.md"; od_git add README.md; od_git commit -qm 'docs only'; OD_D="$(od_git rev-parse HEAD)"
od_poke regression-run --for T2
expect_eq "WR-3c AC-1.4 one docs commit past the green whole run: refused (exit 1), no log written for the head" "1|1" "$OD_RC|$(od_logs)"
expect_contains "WR-3d …naming the docs head as proved" "the full pass already proves ${OD_D:0:12}, its log" "$OD_OUT"
expect_contains "WR-3e …and the full pass's log" "$OD_RL/regression-run-$OD_B.log" "$OD_OUT"
expect_contains "WR-3f …and the exit that lands code" "spawn-worktree.sh ready" "$OD_OUT"

printf 'b.test.sh\n' > "$OD/tests/red"; od_git commit -qam 'b breaks'; OD_H="$(od_git rev-parse HEAD)"
# Only the dirty tree stops the verb, the last refusal before the runner.
printf 'dirt\n' >> "$OD/lib/b.sh"
od_poke regression-run --for T2
od_git checkout -q -- lib/b.sh
expect_eq "FX-1 a new head H past the one whole run: regression-run is not refused as a second whole run; it reaches the dirty-tree check before the runner (exit 1, no log)" "1|1" "$OD_RC|$(od_logs)"
expect_contains "FX-1b …the refusal is the dirty tree's, the last one before the runner" "is dirty (dirty=1)" "$OD_OUT"
expect_absent "FX-1d …and no refusal names the whole run's head as having the run" "${OD_B:0:12} has it" "$OD_OUT"
expect_absent "FX-1e …nor the full pass: the code commit past B put the head out of its reach (the mutant of WR-3c)" "the full pass already proves" "$OD_OUT"
OD_PLANT=0
(cd "$OD" && { bash tests/run.sh 2>&1 || :; }) | regression_fixture "$OD_PLAN" "$OD_REC/regression-run-$OD_H.log" "$OD_H" 0 1 || OD_PLANT=$?
bash -c '. "$1/proof.sh" && proof_regression_fold "$2" "$3" "$4" "$5" "$6"' _ "$OD_LIB" "$OD_PLAN" "$OD" "$OD_H" \
  "$OD_REC/regression-run-$OD_H.log" "$OD_RL/regression-run-$OD_H.log" || OD_PLANT=$((OD_PLANT + 10))
expect_eq "FX-1c precondition: the red run is left at H (both writers exit 0), its run line and its one red verdict in the record" "0|1|1" \
  "$OD_PLANT|$(od_lall | /usr/bin/grep -c "^run/v1|ev=run|log=$OD_RL/regression-run-$OD_H.log|head=$OD_H|")|$(od_lall | /usr/bin/grep -c "^run/v1|ev=verdict|row=regression|commit=$OD_H|suite=b.test.sh|result=red|")"
OD_FL="run/v1|ev=proof|kind=regression|head=$OD_H|evidence=$OD_RL/regression-run-$OD_H.log|owed=b.test.sh|at=2026-10-12T11:00:00Z"
od_plan 5 "$OD_FL" "$(od_rows landed landed pending)"
expect_eq "FX-1b precondition: the regression at H owes the red suite" "owed" "$(od_state)"
: > "$OD/tests/red"; printf 'two\n' > "$OD/lib/b.sh"; od_git commit -qam 'T6: the fix'; OD_C="$(od_git rev-parse HEAD)"
OD_S2="$(od_state)"
expect_true "FX-2 the fix commit C with no run of its own is not covered (FX-1b and FX-3 read the same extractor)" test -n "$OD_S2" -a "$OD_S2" != covered
{ printf 'run/v1|ev=ready|row=T6|suites=tests/a.test.sh,tests/b.test.sh|at=2026-10-12T12:00:00Z\n'
  printf 'run/v1|ev=published|row=T6|commit=%s|at=2026-10-12T12:10:00Z\n' "$OD_C"
  for od_s in a.test.sh b.test.sh; do
    printf 'run/v1|ev=verdict|row=T6|commit=%s|suite=%s|result=green|log=/fixture/T6.log|at=2026-10-12T12:05:00Z\n' "$OD_C" "$od_s"
  done; } >> "$(od_lrec)"
seal_fixture "$OD_PLAN" "$(od_lrec)"
expect_eq "FX-3 AC-6.2 the fix row green on its own suite and the red one closes the red, and leaves the head uncovered: a merge of code is covered only by a whole run at or past it" \
  "uncovered" "$(od_state)"
printf 'head=%s dirty=0\nGating: 2 passed, 0 failed\nrc=0\n' "$OD_C" > "$OD_REC/whole-$OD_C.log"
od_plan 5 "$OD_FL"$'\n'"run/v1|ev=proof|kind=regression|head=$OD_C|evidence=$OD_RL/whole-$OD_C.log|at=2026-10-12T12:20:00Z" "$(od_rows landed landed pending)"
expect_eq "FX-3b …and a green whole run at C covers it" "covered" "$(od_state)"
od_poke regression-run --for T2
expect_eq "FX-4 AC-9.1 …and a covered head C is refused as proved: exit 1, nothing run, no log" "1|2" "$OD_RC|$(od_logs)"
expect_contains "FX-4b …naming C as proved" "the full pass already proves ${OD_C:0:12}, its log" "$OD_OUT"
expect_eq "FX-4c …and no run line at C (FX-1c reads the same extractor at H)" "0" \
  "$(od_lall | /usr/bin/grep -c "^run/v1|ev=run|log=[^|]*|head=$OD_C|" || :)"
od_git checkout -q -b row/T7; printf 'three\n' > "$OD/lib/b.sh"; od_git commit -qam 'T7: a second fix'; OD_R="$(od_git rev-parse HEAD)"
od_git checkout -q wave/01-fixture; od_git merge -q --no-ff -m 'land T7 by hand' row/T7; OD_M="$(od_git rev-parse HEAD)"
OD_S3="$(od_state)"
expect_true "HL-1 a hand landing M of code past the whole run at C is not covered (FX-3b reads the same extractor covered)" test -n "$OD_S3" -a "$OD_S3" != covered
printf 'run/v1|ev=verdict|row=T7|commit=%s|suite=b.test.sh|result=green|log=/fixture/T7.log|at=2026-10-12T12:20:00Z\n' "$OD_R" >> "$(od_lrec)"
seal_fixture "$OD_PLAN" "$(od_lrec)"
expect_eq "HL-2 AC-6.2 …and a green verdict of the row keyed by the row head M brought in leaves it as it was" "$OD_S3" "$(od_state)"
od_git checkout -q -b row/T8; printf 'eight\n' > "$OD/lib/b.sh"; od_git commit -qam 'T8: a third fix'; OD_R2="$(od_git rev-parse HEAD)"
od_git checkout -q wave/01-fixture; od_git merge -q --no-ff -m 'land T8 by hand' row/T8; OD_M2="$(od_git rev-parse HEAD)"
{ printf 'run/v1|ev=ready|row=T8|commit=%s|suites=none|at=2026-10-12T12:30:00Z\n' "$OD_R2"
  printf 'run/v1|ev=published|row=T8|commit=%s|kind=hand|by=Fixture|at=2026-10-12T12:31:00Z\n' "$OD_M2"; } >> "$(od_lrec)"
seal_fixture "$OD_PLAN" "$(od_lrec)"
OD_S4="$(od_state)"
expect_true "HL-3 a hand landing whose ready says none is not covered (FX-3b reads the same extractor covered)" test -n "$OD_S4" -a "$OD_S4" != covered
printf 'run/v1|ev=verdict|row=T8|commit=%s|suite=b.test.sh|result=green|log=/fixture/T8.log|at=2026-10-12T12:32:00Z\n' "$OD_R2" >> "$(od_lrec)"
seal_fixture "$OD_PLAN" "$(od_lrec)"
expect_eq "HL-4 …and a green verdict the row recorded at the row head leaves it as it was" "$OD_S4" "$(od_state)"
# With a hook's roots set, the command sees neither; run at a head of its own.
OD_EH="$(od_git rev-parse HEAD)"; od_git commit -q --allow-empty -m 'a head for the command that prints its environment'
printf 'env > %q\n' "$OD_ROOT/env.out" > "$OD_ROOT/env.sh"; printf 'regression-command: bash %s\n' "$OD_ROOT/env.sh" > "$OD/.bionic/config.yaml"
CLAUDE_PROJECT_DIR="$OD" CLAUDE_PLUGIN_ROOT="${BIONIC_HOOKS_DIR%/*}" CLAUDE_PLUGIN_DATA="$OD_ROOT" BIONIC_SCRIPTS_DIR="${BIONIC_HOOKS_DIR%/*}" od_poke regression-run --for T2
rm -f "$OD/.bionic/config.yaml"; od_git reset -q --hard "$OD_EH"
expect_eq "ENV-1 AC-1.3 the command ran (exit 0) and saw the note the verb hands it" "0|1" "$OD_RC|$(/usr/bin/grep -c '^BIONIC_NOT_ADMITTED=' "$OD_ROOT/env.out" 2>/dev/null || :)"
expect_eq "ENV-1b AC-1.3 …and none of the hook's roots" "0" \
  "$(/usr/bin/grep -cE '^(CLAUDE_PROJECT_DIR|CLAUDE_PLUGIN_ROOT|CLAUDE_PLUGIN_DATA|BIONIC_SCRIPTS_DIR|BIONIC_HOOKS_DIR)=' "$OD_ROOT/env.out" 2>/dev/null || :)"

section "§POINT-PROOF — a point's run is a proof of its own kind: run beside a later open row, it never proves the head"
# fails-when: the point's run is refused for the later open row, or written or read as the head's whole run.
OD_PH="$(od_git rev-parse HEAD)"
od_prows() {  # <regression row status> -> the point's page: T1 landed, the point T3 after it, T7 a later build, the
  # regression row, the integrate row
  od_row T1 4 build 'the lib writer' implementor lib/b.sh landed 'approval:plan'
  od_row T3 4 test 'the whole run after T1 · point' test-runner .bionic/docs/record/w/T3.md pending 'T1'
  od_row T7 4 build 'a later build' implementor lib/c.sh pending 'T3'
  od_row T2 5 test 'the whole regression' test-runner — "$1" 'approval:plan'
  od_row T4 7 doc 'the release' implementor README.md pending 'approval:plan'
  od_row T5 8 integrate 'merge into main' orchestrator — pending 'approval:release, approval:merge'
}
od_plan 5 '' "$(od_prows pending)"
od_poke regression-run --for T2
expect_eq "PP-0 control: the whole run beside the open later row T7 is refused (exit 1), naming it" "1|yes" \
  "$OD_RC|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q 'T7 (step 4, pending)' && echo yes)"
od_poke regression-run --for T3
expect_eq "PP-1 the point's run beside the same open row runs (exit 0) and keeps its own log, no whole run's" "0|yes|0" \
  "$OD_RC|$([ -f "$OD_REC/point-run-T3-$OD_PH.log" ] && echo yes)|$(find "$OD_REC" -name "regression-run-$OD_PH*.log" | wc -l | tr -d ' ')"
[ "$OD_RC" = 0 ] || printf '      the verb said: %s\n' "$OD_OUT"
od_poke proof-add point "$OD_RL/point-run-T3-$OD_PH.log"
OD_PPL="$(bash -c '. "$1/roots.sh" 2>/dev/null; . "$1/proof.sh" && proof_lines "$2"' _ "$OD_LIB" "$OD_PLAN" 2>/dev/null | /usr/bin/grep '^proved: kind=point ' || :)"
expect_eq "PP-2 …and proof-add point records it as a point's proof naming its row, at the head it ran (exit 0)" "0|yes" \
  "$OD_RC|$(printf '%s\n' "$OD_PPL" | /usr/bin/grep -q "head=$OD_PH .*point=T3" && echo yes)"
printf 'four\n' > "$OD/lib/c.sh"; od_git add lib/c.sh; od_git commit -qm 'T7: the later build'; OD_PC="$(od_git rev-parse HEAD)"
{ printf 'run/v1|ev=ready|row=T7|suites=tests/a.test.sh,tests/b.test.sh|at=2026-10-13T12:00:00Z\n'
  printf 'run/v1|ev=published|row=T7|commit=%s|at=2026-10-13T12:10:00Z\n' "$OD_PC"
  for od_s in a.test.sh b.test.sh; do
    printf 'run/v1|ev=verdict|row=T7|commit=%s|suite=%s|result=green|log=/fixture/T7.log|at=2026-10-13T12:05:00Z\n' "$OD_PC" "$od_s"
  done; } >> "$(od_lrec)"
printf 'run/v1|ev=published|row=T2|at=2026-10-13T12:20:00Z\n' >> "$OD_LOG"; seal_fixture "$OD_PLAN" "$OD_LOG"
od_regw() { bash -c '. "$1/roots.sh" 2>/dev/null; . "$1/proof.sh" && . "$1/units.sh" && units_waiting "$2" 8' _ "$OD_LIB" "$OD_PLAN" 2>/dev/null | awk -F'\t' '$1 == "T5" && $2 == "proof:regression" { print "unmet"; exit }'; }
od_whole() { bash -c '. "$1/roots.sh" 2>/dev/null; . "$1/proof.sh" && proof_whole_text "$2" "$3"' _ "$OD_LIB" "$OD_PLAN" "$OD" 2>/dev/null; }
expect_eq "PP-3 a green point run and a landing past it: the integrate row's regression wait is unmet, the judge owes a whole run" \
  "unmet|uncovered|none" "$(od_regw)|$(od_state)|$(od_whole)"
od_plan 5 "run/v1|ev=proof|kind=regression|head=$OD_PH|evidence=$OD_RL/point-run-T3-$OD_PH.log|at=2026-10-13T11:00:00Z" "$(od_prows landed)"
expect_eq "PP-4 control: the same run recorded as a regression proof meets the regression wait, so PP-3 reads the kind; the landing past it stays uncovered" \
  "|uncovered" "$(od_regw)|$(od_state)"

section "§HL — a ready line's none is no suite at every landing kind, so a hand and a queue landing of one row read alike"
# fails-when: the fold keeps none as a queue landing's suite, so only the queue's judge line names none.
hl_judge() { bash -c '. "$1/roots.sh" 2>/dev/null; . "$1/proof.sh" && proof_state "$2" "$3"' _ "$OD_LIB" "$OD_PLAN" "$OD" 2>/dev/null | tr '\t' ' '; }
hl_land() {  # <hand|queue> -> the record holds T9's ready (suites=none) and one published line of that kind at M3
  /usr/bin/grep -v '^run/v1|ev=published|row=T9|' "$OD_ROOT/hl-record" > "$(od_lrec)"
  printf 'run/v1|ev=published|row=T9|commit=%s|kind=%s|by=Fixture|at=2026-10-12T12:41:00Z\n' "$OD_M3" "$1" >> "$(od_lrec)"
  seal_fixture "$OD_PLAN" "$(od_lrec)"
}
od_git checkout -q -b row/T9; printf 'nine\n' > "$OD/lib/b.sh"; od_git commit -qam 'T9: a fourth fix'; OD_R3="$(od_git rev-parse HEAD)"
od_git checkout -q wave/01-fixture; od_git merge -q --no-ff -m 'land T9' row/T9; OD_M3="$(od_git rev-parse HEAD)"
printf 'run/v1|ev=ready|row=T9|commit=%s|suites=none|at=2026-10-12T12:40:00Z\n' "$OD_R3" >> "$(od_lrec)"
seal_fixture "$OD_PLAN" "$(od_lrec)"
cp "$(od_lrec)" "$OD_ROOT/hl-record"
hl_land hand; HL_HAND="$(hl_judge)"
hl_land queue; HL_QUEUE="$(hl_judge)"
expect_contains "HL-5 precondition: a hand landing recording none is judged as code past the last whole run" "is not proved: it changes code past the last whole run" "$HL_HAND"
expect_eq "HL-5b AC-2.2 a hand landing and a queue landing of the same row at the same commit print the same judge line" "$HL_HAND" "$HL_QUEUE"
expect_absent "HL-5c AC-2.1 …and the queue's line does not name none as a suite" "none has no run recorded at it" "$HL_QUEUE"
hl_s8() {  # the plan at current 8, approved at the working head, every row but integrate landed, T9's landing in the record
  od_plan 8 "run/v1|ev=approval|key=release|by=$GIT_AUTHOR_NAME|head=$OD_M3|said=Ship it.|at=2026-10-12T14:00:00Z"$'\n'"$OD_FL" \
    "$(od_rows landed landed landed)"
  od_poke current 8 --check
}
hl_s8
expect_contains "HL-5d precondition: current 8 --check refuses on the regression, unproved (HL-5e reads the same output)" "$(printf 'regression\tunproved\t')" "$OD_OUT"
expect_absent "HL-5e AC-2.1 …and prints no none as a suite that has no run recorded" "none has no run recorded at it" "$OD_OUT"
HL_S6="$(od_state)"
expect_true "HL-6 AC-2.1 a queue landing whose ready recorded none is not covered past the whole run (FX-3b reads the same extractor covered)" \
  test -n "$HL_S6" -a "$HL_S6" != covered
printf 'run/v1|ev=verdict|row=T9|commit=%s|suite=b.test.sh|result=green|log=/fixture/T9.log|at=2026-10-12T12:42:00Z\n' "$OD_R3" >> "$(od_lrec)"
seal_fixture "$OD_PLAN" "$(od_lrec)"
expect_eq "HL-6b …and a green verdict at the row head leaves it as it was" "$HL_S6" "$(od_state)"

printf '# fixture\n' > "$OD/README.md"; od_git add README.md; od_git commit -qm 'T4: the release'; OD_A="$(od_git rev-parse HEAD)"
od_reads() {  # the five readings a double wave plan is dealt, at A
  local q
  for q in evidence adversarial structure; do
    printf 'question: %s\nresult: pass\nscope: piece\nreviewed: %s..%s\nfindings: 0\n' "$q" "${OD_B:0:10}" "${OD_A:0:10}" > "$OD_REC/$q.md"
    printf 'run/v1|ev=proof|kind=review|head=%s|evidence=%s|question=%s|reader=w-read|result=pass|scope=piece|at=2026-10-12T13:00:00Z\n' "$OD_A" "$OD_RL/$q.md" "$q"
  done
  for q in adversarial structure; do
    printf 'question: %s\nresult: pass\nscope: whole\nreviewed: %s..%s\nfindings: 0\n' "$q" "${OD_B:0:10}" "${OD_A:0:10}" > "$OD_REC/$q-whole.md"
    printf 'run/v1|ev=proof|kind=review|head=%s|evidence=%s|question=%s|reader=w-read|result=pass|scope=whole|at=2026-10-12T13:00:00Z\n' "$OD_A" "$OD_RL/$q-whole.md" "$q"
  done
}
od_appr() { printf 'run/v1|ev=approval|key=release|by='"$GIT_AUTHOR_NAME"'|head=%s|said=Ship it.|at=2026-10-12T14:00:00Z' "$1"; }
od_s8() {  # <approval line> -> the plan at current: ${OD_S:-8}, every row but integrate landed
  od_plan "${OD_S:-8}" "${1:+$1$'\n'}$OD_FL"$'\n'"$(od_reads)" "$(od_rows landed landed landed)"$'\n'"$(od_row T6 5 build 'the fix' implementor lib/b.sh landed 'approval:plan')"$'\n'
}
od_s8 "$(od_appr "$OD_A")"
expect_eq "AH-0 precondition: the plan is in the order, the regression row named" "T2" \
  "$(bash -c '. "$1/units.sh" && units_order "$2"' _ "$OD_LIB" "$OD_PLAN" 2>/dev/null || :)"
od_poke current 8 --check
expect_eq "AH-1 approved head A, the working head A, the whole run at H with C fixed on its suites: refused as regression unproved, naming the follower" "0:refuse|yes" \
  "$(ck_said "$OD_RC" "$OD_OUT")|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q 'regression.*unproved.*needs: the follower — .*the follower not started' && echo yes || echo no)"
od_pa() { printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=%s/regression-run-%s.log|at=2026-10-12T11:30:00Z' "$OD_A" "$OD_RL" "$OD_H"; }  # the whole run proving head A
# fails-when: current 7 over a covered head wants a word, over an uncovered one names a reply or card; 8 stops naming
# the reply; or a docs commit past the run is refused at 7.
OD_N7='needs: the follower — newest H · proven H · the follower not started; the next tick starts it; ask again once it has run'
od_x7() { OD_FL="$2" OD_S=$(($1 - 1)) od_s8 "$(od_appr "$OD_A")"; od_poke current "$1" --check; }  # <step> <floor line> -> the plan one step before it, asked for <step>
od_rg() { printf '%s\n' "$OD_OUT" | /usr/bin/grep 'regression.*unproved' | awk -F'\t' '{ print $NF }' | sed -E 's/[0-9a-f]{8}/H/g'; }
od_x7 7 "$OD_FL"
expect_eq "X7-1 AC-4.2 current 7 over head A, past the whole run at H with the fix C green on its suites: refused, the exit is the follower, as when the run is at B" \
  "0:refuse|needs: the follower — newest H · proven none · the follower not started; the next tick starts it; ask again once it has run" "$(ck_said "$OD_RC" "$OD_OUT")|$(od_rg)"
od_x7 7 "run/v1|ev=proof|kind=regression|head=$OD_B|evidence=$OD_RL/regression-run-$OD_B.log|at=2026-10-12T11:30:00Z"
expect_eq "X7-1b control: the whole run at B, so H past it has no landing and A is not covered: refused, the exit is the follower and names no reply and no release card" \
  "0:refuse|$OD_N7|0" "$(ck_said "$OD_RC" "$OD_OUT")|$(od_rg)|$(od_rg | /usr/bin/grep -ciE 'reply|release card' || :)"
od_x7 8 "$OD_FL"
expect_eq "X7-2 AC-2.2 current 8 at the same head: refused, the exit is the follower's, as at 7" \
  "0:refuse|needs: the follower — newest H · proven none · the follower not started; the next tick starts it; ask again once it has run" "$(ck_said "$OD_RC" "$OD_OUT")|$(od_rg)"
printf 'notes\n' >> "$OD/README.md"; od_git commit -qam 'a docs commit past the pass'
od_x7 7 "run/v1|ev=proof|kind=regression|head=$OD_A|evidence=$OD_RL/regression-run-$OD_H.log|at=2026-10-12T11:30:00Z"
expect_eq "X7-3 AC-2.3 the pass at A and one docs commit past it: current 7 admitted (exit 0), no regression unproved" "0:advance|" "$(ck_said "$OD_RC" "$OD_OUT")|$(od_rg)"
od_git reset -q --hard "$OD_A"

od_s8 "$(od_appr "$OD_C")"
od_poke current 8 --check
expect_eq "AH-2 AC-7.2 approved head C, the working head A: current 8 --check refuses (exit 0: would refuse)" "0:refuse" "$(ck_said "$OD_RC" "$OD_OUT")"
OD_FL="$(od_pa)" od_s8 'run/v1|ev=approval|key=release|by='"$GIT_AUTHOR_NAME"'|said=Ship it.|at=2026-10-12T14:00:00Z'
od_poke current 8 --check
expect_eq "AH-3 an approval line that names no head: refused (exit 0: would refuse), saying so" "0:refuse|yes" \
  "$(ck_said "$OD_RC" "$OD_OUT")|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q "names no head" && echo yes || echo no)"
od_s8 ''
od_poke current 8 --check
expect_eq "AH-4a no approved: release line and the regression unproved: refused (exit 0: would refuse) on the regression, the approval asked last" "0:refuse|yes|no" \
  "$(ck_said "$OD_RC" "$OD_OUT")|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q 'regression.*unproved' && echo yes || echo no)|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q "approve release" && echo yes || echo no)"
OD_FL="$(od_pa)" od_s8 ''
od_poke current 8 --check
expect_eq "AH-4 no approved: release line, every other fact holding: refused (exit 0: would refuse), naming the verb that writes it" "0:refuse|yes" \
  "$(ck_said "$OD_RC" "$OD_OUT")|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q "approve release" && echo yes || echo no)"

od_plan 5 '' "$(od_rows landed landed pending)"
od_poke proof-add regression "$OD_RL/regression-run-$OD_H.log"
expect_eq "PA-1 a whole run at ancestor H with code landed past it: proof-add refuses it (exit 1), naming C, the first commit of code past H" \
  "1|yes" "$OD_RC|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q "commit ${OD_C:0:12} .*is not proved: it changes code past the last whole run" && echo yes || echo no)"
printf 'four\n' > "$OD/lib/b.sh"; od_git commit -qam 'a change no run proves'; OD_D="$(od_git rev-parse HEAD)"
od_plan 5 '' "$(od_rows landed landed pending)"
od_poke proof-add regression "$OD_RL/regression-run-$OD_H.log"
expect_eq "PA-2 …and one commit of code later: refused the same way (exit 1), the walk stopping at C, D not named" "1|yes|no" \
  "$OD_RC|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q "commit ${OD_C:0:12} .*is not proved" && echo yes || echo no)|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q "commit ${OD_D:0:12}" && echo yes || echo no)"
expect_contains "PA-2b …and the refusal names its way out: a whole run there" "run the whole suite there and cite that log" "$OD_OUT"

section "§STRAY-BYTE — a run's log holding a byte that is no character is still read whole by the floor's readers, in a UTF-8 locale"
# In a UTF-8 locale awk stops at a byte that is no character, and the readers hide its error.
# fails-when: a log reader reads in the caller's locale, so its owed suites or ends are empty.
SB_LOG="$OD_ROOT/stray-byte.log"
{ printf 'head=%s dirty=0\n' "$OD_B"; printf 'a suite printed \377 here\n'; printf 'Gating: 1 passed, 1 failed\nFailed:\n    - a.test.sh\nrc=1\n'; } > "$SB_LOG"
sb_read() {  # <locale> <function> -> what that library function prints for the log, read in that locale
  LC_ALL="$1" bash -c '. "$1/roots.sh" 2>/dev/null; . "$1/proof.sh" && "$3" "$2"' _ "$OD_LIB" "$SB_LOG" "$2" 2>/dev/null || :
}
expect_eq "SB-1 a red log with the byte before its Failed: block: the owed suites are read in the C locale (the positive beside SB-1b)" "a.test.sh" "$(sb_read C proof_floor_owed)"
expect_eq "SB-1b …and the same log names the same suite in a UTF-8 locale" "a.test.sh" "$(sb_read en_US.UTF-8 proof_floor_owed)"
expect_eq "SB-3 the log's header and close read in a UTF-8 locale as they do in the C locale" "$(sb_read C _proof_floor_ends | paste -sd'|' -)" "$(sb_read en_US.UTF-8 _proof_floor_ends | paste -sd'|' -)"

section "§UNPLANNED — an unplanned run and its budget, a merged run, and a red traced to its landing, through regression-run"
# fails-when: the run line drops reason= or its count; a budget of 1 admits two; --why goes unasked for two rows; or a
# red is recorded with no bisect verdict.
od_suites() {  # -> a.test.sh and b.test.sh print their verdict, red when tests/red names them; committed
  local s
  for s in a b; do printf 'cd "$(dirname "$0")"; grep -qx %s.test.sh red && { echo "%s.test.sh: 0/1 passed, 1 failed"; exit 1; }; echo "%s.test.sh: 1/1 passed, 0 failed"\n' $s $s $s > "$OD/tests/$s.test.sh"; done
  od_git commit -qam 'suites that print their verdict'
}
od_suites
od_plan 5 '' "$(od_rows landed pending pending; od_row T9 4 test 'the whole run after T1 · point' test-runner — pending T1)"
od_run() { od_lall | /usr/bin/grep -F "|ev=run|log=$OD_RL/regression-run-$(od_git rev-parse HEAD).log|" || :; }
od_probes() { od_lall | /usr/bin/grep -c '|ev=verdict|.*|suite=b.test.sh|.*|probe=b.test.sh' || :; }   # the bisect's runs of b
od_said() {  # <words> [<at>] -> typed by the person in this session's transcript, at <at>, as a message of its own
  local fx="$BIONIC_SCRIPTS_DIR/tests/fixtures/transcript-move" d
  d="$OD_ROOT/config/projects/$(bash -c '. "$1/detect.sh" >/dev/null 2>&1; project_slug "$2"' _ "$OD_LIB" "$OD")"; mkdir -p "$d"
  [ -f "$OD/.bionic/tmp/loaded-$OD_SID.state" ] || printf 'root=%s\nstarted=2026-10-14T00:00:00Z\ncwd=%s\n' "${BIONIC_HOOKS_DIR%/*}" "$OD" > "$OD/.bionic/tmp/loaded-$OD_SID.state"
  OD_N=$((${OD_N:-0} + 1))
  { [ -s "$d/$OD_SID.jsonl" ] || cat "$fx/frame.jsonl"; jq -c --arg t "$1" --arg at "${2:-}" --arg u "$(printf '70000000-0000-4000-8000-%012d' "$OD_N")" \
    '.message.content = $t | .uuid = $u | if $at != "" then .timestamp = $at else . end' "$fx/typed.jsonl"; } >> "$d/$OD_SID.jsonl"
}
od_poke regression-run --unplanned ''
expect_eq "UN-1 AC-3.1 an unplanned run with no reason is refused (exit 1), naming the reason" "1|yes" \
  "$OD_RC|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -qF -- '--unplanned needs its reason' && echo yes)"
od_poke regression-run --unplanned 'T7 changed tests/run.sh'
expect_eq "UN-2 AC-3.1 inside the budget it runs (exit 0), its run line holding the reason and the count" "0|yes" \
  "$OD_RC|$(od_run | /usr/bin/grep -qF '|reason=T7 changed tests/run.sh|answers=unplanned|unplanned=1/1|' && echo yes)"
od_git commit -q --allow-empty -m 'a second head'
od_poke regression-run --unplanned 'a second look'
expect_eq "UN-3 AC-3.2 a second unplanned run, budget 1, no rule: refused (exit 1), no run, one ask budget:runs, both naming budget, number and rule" "1||1|1" \
  "$OD_RC|$(od_run)|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -c 'budget runs: 1 of 1 ran.*rule of 0' || :)|$(od_lall | /usr/bin/grep -c '^run/v1|ev=ask|key=budget:runs|.*budget runs: 1 of 1 ran.*rule of 0' || :)"
od_said 'run the whole suite once more'; od_poke regression-run --starter person
expect_eq "UN-4 AC-3.2 past the budget the person's start waits on their answer to budget:runs: on a message that answers none, refused (exit 1), no run, the ask put again" "1||yes" \
  "$OD_RC|$(od_run)|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q 'so the ask budget:runs is the person' && echo yes)"
od_said yes 2099-01-01T00:00:00.000Z; od_poke regression-run --starter person
expect_eq "UN-4b …and on their yes it starts past the budget (exit 0), the person its starter, the message's id and session beside it, counted as unplanned" "0|yes" \
  "$OD_RC|$(od_run | /usr/bin/grep -qE "\|starter=person\|by=[^|]*\|message=[0-9a-f-]{36}\|session=$OD_SID\|latest=yes\|undo=[^|]*\|answers=unplanned\|unplanned=2/1\|" && echo yes)"
od_git commit -q --allow-empty -m 'a head inside the rule'
awk '{ print } /^base-sha: / { print "overrun-runs: 2" }' "$OD_PLAN" > "$OD_PLAN.t" && mv "$OD_PLAN.t" "$OD_PLAN" && seal_fixture "$OD_PLAN"
od_poke regression-run --unplanned 'inside the rule'
expect_eq "UN-5 AC-1.2 with overrun-runs: 2 the third unplanned run, the person's among them, starts (exit 0) with its overrun line" "0|1|1" \
  "$OD_RC|$(od_run | /usr/bin/grep -c '|answers=unplanned|unplanned=3/1|' || :)|$(od_lall | /usr/bin/grep -c '^run/v1|ev=overrun|budget=runs|n=3|amount=1|row=-|' || :)"
awk '/^overrun-runs: / { print "unplanned-runs: 4"; print "overrun-runs: 0"; next } { print }' "$OD_PLAN" > "$OD_PLAN.t" && mv "$OD_PLAN.t" "$OD_PLAN" && seal_fixture "$OD_PLAN"
od_git commit -q --allow-empty -m 'a head inside the raised budget'
od_poke regression-run --starter person
expect_eq "UN-6 a person's start with no row to answer, inside the budget, runs with no question (exit 0) and is counted: unplanned=4/4" "0|0|yes" \
  "$OD_RC|$(od_lall | /usr/bin/grep -c '^run/v1|ev=ask|key=budget:runs|.*budget runs: 4 of 4' || :)|$(od_run | /usr/bin/grep -qF '|starter=person|' && od_run | /usr/bin/grep -qF '|answers=unplanned|unplanned=4/4|' && echo yes)"
od_git commit -q --allow-empty -m 'a head past the spent budget'
od_poke regression-run --starter person
expect_eq "UN-6b …and the next person's start, at a budget their own runs spent, asks (exit 1): no run, one ask budget:runs naming 4 of 4" "1||1" \
  "$OD_RC|$(od_run)|$(od_lall | /usr/bin/grep -c '^run/v1|ev=ask|key=budget:runs|.*budget runs: 4 of 4' || :)"
od_poke regression-run --starter person --for T2
expect_eq "UN-6c a person's run answering a planned row, at a budget their own runs spent, starts (exit 0) with no question and counts nothing" "0|1|no" \
  "$OD_RC|$(od_lall | /usr/bin/grep -c '^run/v1|ev=ask|key=budget:runs|.*budget runs: 4 of 4' || :)|$(od_run | /usr/bin/grep -qF '|answers=unplanned|' && echo yes || echo no)"
od_git commit -q --allow-empty -m 'a third head'
od_poke regression-run --for T2,T9
expect_eq "MV-1 AC-3.4 one run for two planned rows with no --why is refused (exit 1), naming --why" "1|yes" \
  "$OD_RC|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -qF -- "--for T2,T9 --why" && echo yes)"
od_poke regression-run --for T2,T9 --why 'one run serves both'
expect_eq "MV-2 AC-3.4 …and with --why it runs (exit 0), its run line naming both rows and why" "0|yes" \
  "$OD_RC|$(od_run | /usr/bin/grep -qF '|answers=T2,T9|why=one run serves both|' && echo yes)"
OD_F="$(od_git rev-parse HEAD)"; od_poke proof-add regression "$OD_RL/regression-run-$OD_F.log"
printf 'b.test.sh\n' > "$OD/tests/red"; od_git commit -qam 'T6: b breaks'; OD_L="$(od_git rev-parse HEAD)"
printf 'run/v1|ev=published|row=T6|commit=%s|at=2026-10-12T13:00:00Z\n' "$OD_L" >> "$(od_lrec)"; seal_fixture "$OD_PLAN" "$(od_lrec)"
OD_P0="$(od_probes)"; od_poke regression-run --for T2
expect_eq "BI-1 AC-19.1 red over the green whole run with one landing between (exit 1): the record's verdict names its row, and the verb says so" \
  "1|1|yes" "$OD_RC|$(od_lall | /usr/bin/grep -c "|ev=verdict|row=T6|commit=$OD_L|suite=b.test.sh|result=red|.*|whole=$OD_L|" || :)|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -qF "regression-run — b.test.sh red at T6 ${OD_L:0:12}, green at the whole run at ${OD_F:0:12}" && echo yes)"
[ "$OD_RC" = 1 ] || printf '      the verb said: %s\n' "$OD_OUT" | tail -5
expect_eq "BI-2 …and one landing since the green run costs two runs of b: one at the run, one at the landing" "2" "$(($(od_probes) - OD_P0))"

section "§WHOLE-NAMES — a red at a point run, or at a wave's first regression run, names the landing that broke it"
# Green point run at H0; T1 clean; T2 breaks b; red point run at H2; T3 clean; first regression run red at H3.
# fails-when: the floor is read from regression proofs alone, so the point run and the first regression run name no
# landing (wnm); or the trace runs at a regression run only (wn1).
od_home wn; od_suites; WN_H0="$(od_git rev-parse HEAD)"
wn_rows() {
  od_row T8 4 test 'the whole run at the base · point' test-runner — pending 'approval:plan'
  od_row T1 4 build 'a clean build' implementor lib/c.sh landed 'T8'
  od_row T2 4 build 'the build that breaks b' implementor lib/d.sh landed 'T1'
  od_row T9 4 test 'the whole run after T2 · point' test-runner — pending 'T2'
  od_row T3 4 build 'a later clean build' implementor lib/e.sh landed 'T9'
  od_row T5 5 test 'the whole regression' test-runner — pending 'T3'
  od_row T7 8 integrate 'merge into main' orchestrator — pending 'approval:release, approval:merge'
}
wn_land() {  # <row> <file> [<red suite>] -> a commit of <row> writing <file> (and naming <red suite> red), published
  printf '%s\n' "$1" > "$OD/$2"; [ -z "${3:-}" ] || printf '%s\n' "$3" > "$OD/tests/red"
  od_git add -A; od_git commit -qm "$1: a landing"; WN_C="$(od_git rev-parse HEAD)"
  printf 'run/v1|ev=published|row=%s|commit=%s|at=2026-10-12T13:00:00Z\n' "$1" "$WN_C" >> "$(od_lrec)"; seal_fixture "$OD_PLAN" "$(od_lrec)"
}
wn_said() { printf '%s\n' "$OD_OUT" | /usr/bin/grep -F "regression-run — $1" || :; }
WN_M="$OD_ROOT/wn-mutant"; mkdir -p "$WN_M/payload"; cp -R "$OD_LIB/.." "$WN_M/payload/scripts"
sed '/^proof_green_floor()/,/^}/s/PROOF_KIND == "point" || //' "$OD_LIB/proof.sh" > "$WN_M/payload/scripts/lib/proof.sh"
wn_mutant() {  # <head> -> what the mutant's bisect prints for b.test.sh at <head>
  (cd "$OD" && env -u BIONIC_LIB CLAUDE_CODE_SESSION_ID="$OD_SID" HOME="$OD_ROOT/home" CLAUDE_CONFIG_DIR="$OD_ROOT/config" \
    bash -c '. "$1/roots.sh" 2>/dev/null; . "$1/line.sh" && line_whole_red "$2" b.test.sh "$3"' _ "$WN_M/payload/scripts/lib" "$OD_PLAN" "$1" 2>&1) || :
}
od_plan 5 '' "$(wn_rows)"
od_poke regression-run --for T8
WN_P0="$OD_RC"; od_poke proof-add point "$OD_RL/point-run-T8-$WN_H0.log"
expect_eq "wn0 precondition: the point run at H0 is green (exit 0) and proof-add point records it (exit 0)" "0|0" "$WN_P0|$OD_RC"
wn_land T1 lib/c.sh; wn_land T2 lib/d.sh b.test.sh; WN_L2="$WN_C"
od_poke regression-run --for T9
WN_WANT="b.test.sh red at T2 ${WN_L2:0:12}, green at the whole run at ${WN_H0:0:12}"
expect_eq "(wn1) a checkpoint run red in b.test.sh names b.test.sh red at T2 <L2>, over the green point at H0 (exit 1)" \
  "1|poker: regression-run — $WN_WANT" "$OD_RC|$(wn_said "b.test.sh red")"
expect_eq "wn1b …and the record's verdict names T2 at its landing, the red run's head beside it" "1" \
  "$(od_lall | /usr/bin/grep -c "|ev=verdict|row=T2|commit=$WN_L2|suite=b.test.sh|result=red|.*|whole=$WN_L2|" || :)"
WN_MUT1="$(wn_mutant "$WN_L2")"
expect_eq "(wnm) the floor read from regression proofs alone: the plant changed the copy, and at H2 it names no landing" \
  "1|b.test.sh red with no earlier whole run it was green in; no landing can be named" \
  "$(cmp -s "$OD_LIB/proof.sh" "$WN_M/payload/scripts/lib/proof.sh" && echo 0 || echo 1)|$WN_MUT1"
od_poke proof-add point "$OD_RL/point-run-T9-$WN_L2.log"
wn_land T3 lib/e.sh; WN_H3="$WN_C"
od_poke regression-run --for T5
expect_eq "(wn2) a first regression run names its landing over the point run's floor: H2's red point is passed over (exit 1)" \
  "1|poker: regression-run — $WN_WANT" "$OD_RC|$(wn_said "b.test.sh red")"
expect_eq "(wnm) …and the same mutant at H3, the wave's first regression run, names no landing" \
  "b.test.sh red with no earlier whole run it was green in; no landing can be named" "$(wn_mutant "$WN_H3")"
# Ten landings past the green point, the third breaking b: at most four halvings and one confirming run.
od_home wn10; od_suites; WN_H0="$(od_git rev-parse HEAD)"
od_plan 5 '' "$(od_row T8 4 test 'the whole run at the base · point' test-runner — pending 'approval:plan'
  for i in 11 12 13 14 15 16 17 18 19 20; do od_row "T$i" 4 build "build $i" implementor "lib/t$i.sh" landed 'T8'; done
  od_row T5 5 test 'the whole regression' test-runner — pending 'T20'
  od_row T7 8 integrate 'merge into main' orchestrator — pending 'approval:release, approval:merge')"
od_poke regression-run --for T8; od_poke proof-add point "$OD_RL/point-run-T8-$WN_H0.log"
for i in 11 12 13 14 15 16 17 18 19 20; do wn_land "T$i" "lib/t$i.sh" "$([ "$i" = 13 ] && echo b.test.sh)"; [ "$i" != 13 ] || WN_L13="$WN_C"; done
od_poke regression-run --for T5; WN_RUNS="$(od_probes)"
expect_eq "wn3 ten landings since the green run: the third is named, over the point at H0 (exit 1)" \
  "1|poker: regression-run — b.test.sh red at T13 ${WN_L13:0:12}, green at the whole run at ${WN_H0:0:12}" "$OD_RC|$(wn_said "b.test.sh red")"
expect_eq "wn3b …in at most six runs of b, one at the run, four halvings and one to confirm (it took $WN_RUNS)" "yes" \
  "$([ "$WN_RUNS" -ge 2 ] && [ "$WN_RUNS" -le 6 ] && echo yes)"

section "§REPEAT — one more full run once code has landed past the last one, its reason recorded; a further one is the person's"
# Green whole run at B; a docs commit; T6's code landed past it; the repeat at C; T7 past it.
# fails-when: the repeat is refused at a proved head code moved, or runs with no event; a second starts on the
# orchestrator's call; typed words start none; one starts past prose alone, or with no minutes; the person's next
# command, as the refusal prints it, is refused.
od_home rp
rp_land() {  # <row> <text> -> a commit of <row> writing lib/b.sh, published, green on both suites at it: RP_X
  printf '%s\n' "$2" > "$OD/lib/b.sh"; od_git commit -qam "$1: a landing"; RP_X="$(od_git rev-parse HEAD)"
  { printf 'run/v1|ev=ready|row=%s|suites=tests/a.test.sh,tests/b.test.sh|at=2026-10-12T12:00:00Z\n' "$1"
    printf 'run/v1|ev=published|row=%s|commit=%s|at=2026-10-12T12:10:00Z\n' "$1" "$RP_X"
    for od_s in a.test.sh b.test.sh; do
      printf 'run/v1|ev=verdict|row=%s|commit=%s|suite=%s|result=green|log=/fixture/%s.log|at=2026-10-12T12:05:00Z\n' "$1" "$RP_X" "$od_s" "$1"
    done; } >> "$(od_lrec)"
  seal_fixture "$OD_PLAN" "$(od_lrec)"
}
rp_repeats() { od_lall | /usr/bin/grep '^run/v1|ev=repeat|' || :; }
rp_n() { rp_repeats | awk 'END { print NR + 0 }'; }
od_plan 5 '' "$(od_rows landed pending pending)"
od_poke regression-run --for T2; od_poke proof-add regression "$OD_RL/regression-run-$OD_B.log"
printf 'notes\n' > "$OD/README.md"; od_git add README.md; od_git commit -qm 'docs only'; RP_D="$(od_git rev-parse HEAD)"
od_poke regression-run --repeat --why 'a look after the docs'
expect_eq "RP-1 past prose alone a repeat is refused (exit 1): no log, no repeat event" "1|1|0" "$OD_RC|$(od_logs)|$(rp_n)"
expect_contains "RP-1b …saying nothing a suite runs moved past the full run" "no code has landed past the full run at ${OD_B:0:12}" "$OD_OUT"
rp_land T6 two; RP_C="$RP_X"
expect_eq "RP-2 precondition: code landed past B, and the judge reads C uncovered: a landing's own green is no proof of it" "uncovered" "$(od_state)"
od_poke regression-run --repeat
expect_eq "RP-3 a repeat with no reason is refused (exit 1), naming --why, and nothing ran" "1|1|0" "$OD_RC|$(od_logs)|$(rp_n)"
expect_contains "RP-3b …naming the reason it lacks" "--repeat needs --why '<reason>'" "$OD_OUT"
od_poke regression-run --repeat --for T2 --why 'both'
expect_eq "RP-3c a repeat that also names a planned run is refused (exit 1): name one act" "1|1" "$OD_RC|$(od_logs)"
rp_size() {  # <from> <to> -> the regression row T2's size cell set from <from> to <to>, resealed
  awk -v f="| $1 | REQ-1 |" -v t="| $2 | REQ-1 |" 'index($0, "| T2 | ") == 1 && (i = index($0, f)) { $0 = substr($0, 1, i - 1) t substr($0, i + length(f)) } { print }' \
    "$OD_PLAN" > "$OD_PLAN.t" && mv "$OD_PLAN.t" "$OD_PLAN"; seal_fixture "$OD_PLAN" "$(od_lrec)"
}
rp_size 30 —
expect_eq "RP-3d precondition: the regression row's size cell now states no minutes" "1" "$(/usr/bin/grep -c '^| T2 | .* | — | REQ-1 |' "$OD_PLAN" || :)"
od_poke regression-run --repeat --why 'T6 changed lib/b.sh'
expect_eq "RP-3e a repeat whose regression row states no minutes, given no --adds, is refused (exit 1) and nothing ran" "1|1|0" "$OD_RC|$(od_logs)|$(rp_n)"
expect_contains "RP-3f …naming the size cell and the run again with its minutes stated" \
  "the size cell of T2 gives none; run again with them stated: regression-run --repeat --why T6\\ changed\\ lib/b.sh --adds <minutes>" "$OD_OUT"
rp_size — 30
od_poke regression-run --repeat --why 'T6 changed lib/b.sh'
expect_eq "RP-4 AC-17.1 code past the last full run: the repeat runs at C (exit 0, a second log)" "0|2|yes" \
  "$OD_RC|$(od_logs)|$([ -f "$OD_REC/regression-run-$RP_C.log" ] && echo yes)"
expect_eq "RP-4b AC-17.1 …recorded by one repeat event naming the head, the full run it repeats, its starter and its reason" \
  "run/v1|ev=repeat|head=$RP_C|from=$OD_B|by=orchestrator|why=T6 changed lib/b.sh|adds=30|" "$(rp_repeats | sed 's/at=.*$//')"
expect_eq "RP-4c …written before the run line, which carries the same reason" "yes" \
  "$(od_lall | awk -v c="$RP_C" 'index($0, "run/v1|ev=repeat|head=" c "|") == 1 { r = NR } index($0, "run/v1|ev=run|") == 1 && index($0, "|head=" c "|") && index($0, "|why=T6 changed lib/b.sh|") { l = NR } END { if (r && l > r) print "yes" }')"
od_poke proof-add regression "$OD_RL/regression-run-$RP_C.log"; rp_land T7 three; RP_E="$RP_X"
od_poke regression-run --repeat --why 'T7 landed too'
expect_eq "RP-5 AC-17.2 a second repeat on the orchestrator's call is refused (exit 1): no third log, still one repeat" "1|2|1" "$OD_RC|$(od_logs)|$(rp_n)"
expect_contains "RP-5b …naming the repeat it already had" "the full run was repeated once already, at ${RP_C:0:12}" "$OD_OUT"
expect_contains "RP-5c …and the person's word as the way past, the call's own reason kept" "run regression-run --repeat --why T7\\ landed\\ too --starter person. Nothing" "$OD_OUT"
rp_size 30 —
od_poke regression-run --repeat --why 'T7 landed too'
expect_eq "RP-5d with no minutes stated, the further repeat is refused for them first (exit 1), asking the person nothing" "1|1|0" \
  "$OD_RC|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -c 'a repeat records the minutes it adds')|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -c 'budget:runs')"
od_poke regression-run --repeat --why 'T7 landed too' --adds 20
expect_contains "RP-5e …and with them, the person's next command carries them" "run regression-run --repeat --why T7\\ landed\\ too --adds 20 --starter person. Nothing" "$OD_OUT"
RP_NEXT="$(printf '%s\n' "$OD_OUT" | sed -n 's/^.*on their reply run regression-run \(.*\)\. Nothing was run\.$/\1/p' | tail -n 1)"
expect_eq "RP-5f …read back from the refusal as printed" "--repeat --why T7\\ landed\\ too --adds 20 --starter person" "$RP_NEXT"
od_poke regression-run --repeat --starter person --reason 'one more on my word'
expect_eq "RP-6 AC-17.2 a person's repeat passed words is the usage error (exit 2), nothing ran" "2|2|1" "$OD_RC|$(od_logs)|$(rp_n)"
od_said 'one more on my word'; eval "od_poke regression-run $RP_NEXT"
expect_eq "RP-7a …on a message that answers no budget:runs it is refused (exit 1), asking it: nothing ran, no repeat" "1|1|2|1" \
  "$OD_RC|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -c 'so the ask budget:runs is the person')|$(od_logs)|$(rp_n)"
od_said yes 2099-01-01T00:00:00.000Z; eval "od_poke regression-run $RP_NEXT"
expect_eq "RP-7 AC-17.2 …and on their yes the command the refusal printed runs at E (exit 0), its event the person's with the call's reason" \
  "0|3|2|run/v1|ev=repeat|head=$RP_E|from=$RP_C|by=person|why=T7 landed too|adds=20|" \
  "$OD_RC|$(od_logs)|$(rp_n)|$(rp_repeats | tail -n 1 | sed 's/at=.*$//')"
od_home rq; od_plan 5 '' "$(od_rows landed pending pending)"
od_poke regression-run --for T2; od_poke proof-add regression "$OD_RL/regression-run-$OD_B.log"
rp_land T6 two; RP_C="$RP_X"
printf 'run/v1|ev=repeat|head=%s|from=%s|by=orchestrator|why=cut short|at=2026-10-12T12:30:00Z\n' "$RP_C" "$OD_B" >> "$(od_lrec)"; seal_fixture "$OD_PLAN" "$(od_lrec)"
expect_eq "RQ-0 precondition: the cut-short repeat at C is on record, read through the extractor RP-4b reads" "1" "$(rp_n)"
od_poke regression-run --repeat --why 'cut short'
expect_eq "RQ-1 its repeat at C runs again (exit 0, its log beside B's), and writes no second event" "0|2|1" "$OD_RC|$(od_logs)|$(rp_n)"

section "§CORRECTION-ROW — after the merge, a correction row's tree is made off the merged integration branch, and the commit check lets it stand"
# fails-when: the validator refuses kind correction; start makes the tree at the working head or before the merge; its
# commit is refused; or Step 8's trees ask names it as standing.
# FIXTURE FIDELITY: release W merged into main by merge commit M, each fact Step 8 reads planted at W; the dispatch
# event is the dispatch wall's at the Agent call.
od_home corr; od_git commit -q --allow-empty -m 'the release'; CR_W="$(od_git rev-parse HEAD)"; od_git branch main "$OD_B"
CR_F="run/v1|ev=published|row=T5|commit=$CR_W|at=2026-10-04T02:00:00Z"
for cr_q in evidence adversarial structure; do
  CR_F="$CR_F"$'\n'"run/v1|ev=proof|evidence=$OD_RL/generic-evidence.md|head=$CR_W|kind=review|question=$cr_q|reader=r|result=pass|scope=piece|at=2026-10-04T02:01:00Z"
done
CR_F="$CR_F"$'\n'"run/v1|ev=proof|kind=regression|head=$CR_W|evidence=$OD_RL/generic-evidence.md|at=2026-10-04T02:02:00Z"
CR_F="$CR_F"$'\n'"run/v1|ev=proof|kind=walk|head=$CR_W|evidence=$OD_RL/generic-evidence.md|at=2026-10-04T02:02:00Z"
CR_F="$CR_F"$'\n'"run/v1|ev=approval|key=release|by=f|head=$CR_W|said=approved|at=2026-10-04T02:03:00Z"
od_plan 8 "$CR_F" "$(od_rows landed landed landed; od_row T6 8 correction 'a correction. One line. · complexity: standard' implementor lib/b.sh pending T5)"
printf '\n## T6 — a correction\n\ncause: the person asked for one line more after the merge · belongs: lib/b.sh · removed by: the row\n' >> "$OD_PLAN"
seal_fixture "$OD_PLAN" "$OD_LOG"
cr_wall() {  # <dir> -> CR_RC and CR_SAID: the commit wall's answer on `git commit` run from <dir>
  local in; in="$(jq -n --arg c "git commit -m fix" --arg cwd "$1" --arg s "$OD_SID" '{session_id: $s, tool_input: {command: $c}, cwd: $cwd}')"
  CR_RC=0; CR_SAID="$(cd "$1" && HOME="$OD_ROOT/home" CLAUDE_PROJECT_DIR="" CLAUDE_CODE_SESSION_ID="$OD_SID" BIONIC_WALL_VERBOSE=1 bash "$HOOK" <<< "$in" 2>&1 >/dev/null)" || CR_RC=$?
}
cr_trees() { git -C "$OD" worktree list --porcelain | /usr/bin/grep -c '^worktree ' | tr -d ' '; }
od_poke start T6
expect_eq "CR-1 AC-16.1 before the merge, start of a correction row is refused (exit 1) and makes no tree" "1|1" "$OD_RC|$(cr_trees)"
expect_contains "CR-1b …naming the correction verb, the way before the merge" "session-poker.sh correction" "$OD_OUT"
od_git checkout -q main; od_git merge -q --no-ff -m 'merge the release' wave/01-fixture; CR_M="$(od_git rev-parse HEAD)"; od_git checkout -q wave/01-fixture
od_poke start T6
CR_T="$OD/.worktrees/01-T6"
expect_eq "CR-2 AC-16.1 once merged, start exits 0 and the row's tree stands at the merge commit M, not the working head W" \
  "0|$CR_M|yes" "$OD_RC|$(git -C "$CR_T" rev-parse HEAD 2>/dev/null)|$([ "$CR_M" != "$CR_W" ] && echo yes)"
printf 'run/v1|ev=dispatch|row=T6|name=T6|at=2026-10-04T03:00:00Z\n' >> "$OD_LOG"; seal_fixture "$OD_PLAN" "$OD_LOG"
printf 'fix\n' >> "$CR_T/lib/b.sh"; git -C "$CR_T" add lib/b.sh
cr_wall "$CR_T"
expect_eq "CR-3 AC-16.1 at Step 8, the merge seen, the commit in the correction's tree is admitted (exit 0)" "0" "$CR_RC"
[ "$CR_RC" = 0 ] || printf '%s\n' "$CR_SAID" | tail -6 | sed 's/^/    | /'
cr_wall "$OD"
expect_eq "CR-4 a commit in the main checkout is still asked Step 8's cleanup (exit 2)" "2|1" \
  "$CR_RC|$(printf '%s\n' "$CR_SAID" | /usr/bin/grep -c "owed at 15: Step 8's cleanup")"
expect_absent "CR-4b …and Step 8's trees does not name the correction's tree" "Step 8's trees" "$CR_SAID"
sed -i.k 's/^| T6 | 8 | correction |/| T6 | 8 | build |/' "$OD_PLAN"; rm -f "$OD_PLAN.k"; seal_fixture "$OD_PLAN" "$OD_LOG"
cr_wall "$OD"
expect_contains "CR-4c …while the same tree of a build row is named as standing (the extractor CR-4b reads)" \
  "owed at 15: Step 8's trees: .worktrees/01-T6 still stands" "$CR_SAID"

finish
