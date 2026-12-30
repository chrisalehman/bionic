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

section "§RETIRED-SETTINGS: a commit is judged alike whatever its plan says of a worktree, and an old document that says it is written again"
# fails-when: the commit check reads use_worktree, so a plan that says true is judged on more than one that says false;
# or the write hook refuses a document for a setting nothing reads.
# rs_judged <step> <a header line, or none> -> RS_J, `<exit>|<its words>` of a commit in the main checkout, over a double run
# at that step whose T1 was dispatched to a name on no roster
rs_judged() {
  local h p; h=$(make_home); eg_head_repo "$h"
  p="$(plan_fixture --current "$1" "$h/.bionic/docs/plans/epic-99-fixture/wave-01-fixture.plan.md" wave "$(eg_pf_row T1 w-ghost active)")"
  awk -v l="$2" '/^rigor: /{ $0 = "rigor: double" } /^multi_agent: /{ $0 = "multi_agent: true"; if (l != "") $0 = $0 "\n" l } { print }' "$p" > "$p.t" && mv "$p.t" "$p"
  roster_row_fixture session="$EG_SID" agent_id=another name=w-another > "$h/.bionic/tmp/roster-$EG_SID.state"
  seal_fixture "$p"; run_hook "$h" 'git commit -m "x"'
  RS_J="$HOOK_EXIT|$HOOK_STDERR"
}
rs_judged 5 ''
expect_eq "RS-3 precondition: the task is unlaunched, for at Step 5 the commit is refused for it" \
  "2|bionic: commit refused — 1 active task names no launched agent (write the roster name as agent)" "${RS_J%%$'\n'*}"
rs_judged 4 'use_worktree: true'; RS_T="$RS_J"; rs_judged 4 'use_worktree: false'; RS_F="$RS_J"; rs_judged 4 ''
expect_eq "RS-4 AC-32.2 at Step 4 the commit is admitted with no word, under use_worktree: true, under false and under no line" "0|;0|;0|" "$RS_T;$RS_F;$RS_J"
rs_written() {  # <file under the docs root> <document> -> the write hook's exit for a Write of it
  printf '%s' "$2" | jq -Rs --arg p "$RS_H/.bionic/docs/$1" --arg s "$EG_SID" '{session_id: $s, tool_name: "Write", tool_input: {file_path: $p, content: .}}' \
    | HOME="$RS_H" CLAUDE_CODE_SESSION_ID="$EG_SID" bash "${BIONIC_HOOKS_DIR}/canonical-sdlc-governing-skill.sh" >/dev/null 2>&1 && printf 0 || printf '%s' "$?"
}
RS_H=$(make_home); eg_head_repo "$RS_H"
RS_OLD="$(awk '/^surface_type: /{ print "cleanup_on_finish: true"; print "use_worktree: true" } /^walk: /{ print "design-waived: fixture 2026-11-01 one line" } { print }' "$(eg_page "$RS_H" 4)")"
RS_DOC="$(printf '%s\n' "$RS_OLD" | awk '/^## Tasks/{ exit } { print }')"
expect_eq "RS-5 AC-32.2 an old plan, design and requirements file, each carrying both lines, are written again (exit 0); the plan without its language is refused" \
  "2|000|2" "$(printf '%s\n' "$RS_DOC" | /usr/bin/grep -cE '^(use_worktree|cleanup_on_finish): true$')|$(rs_written plans/epic-99-fixture/wave-01-fixture.plan.md "$RS_OLD")$(rs_written specs/epic-99-fixture/wave-01-fixture.spec.md "$RS_DOC")$(rs_written specs/epic-99-fixture/wave-01-fixture.requirements.md "$RS_DOC")|$(rs_written plans/epic-99-fixture/wave-01-fixture.plan.md "$(printf '%s\n' "$RS_OLD" | /usr/bin/grep -v '^language: ')")"

section "§SCHEDULE-WALL: the commit refused for want of a regression proof says when the plan's setting has the whole suite run, in the one clause (AC-20.4)"
# fails-when: the Fix line words the schedule of its own, so a refusal at end says the whole suite follows the merges.
sw_fix() {  # <setting> -> SW_FIX, the clause the Fix line opens with, at 7 with no regression proof
  local l; m32_home 7 single hermetic pass; l="$(plan_fixture_log "$P32")"
  /usr/bin/grep -v 'kind=regression' "$l" > "$l.t" && mv "$l.t" "$l"
  awk -v v="$1" 'NR == 1 { print; print "regression: " v; next } { print }' "$P32" > "$P32.t" && mv "$P32.t" "$P32"; seal_fixture "$P32"
  run_hook_full "$M32_H" 'git commit -m "x"'
  SW_FIX="$(printf '%s\n' "$S34_ERR" | sed -n 's/^Fix: \(.*\), and the follower records its green run as the regression proof;.*/\1/p')"
}
sw_fix yes; SW_Y="$SW_FIX"; sw_fix no; SW_N="$SW_FIX"; sw_fix end; SW_E="$SW_FIX"
expect_eq "SW1 AC-20.4 at yes and at end the Fix line opens with the one clause, and at no, where no proof is owed, no such Fix line stands" \
  "the whole suite runs alone on a quiet machine: at 10 unproven merges no new task starts until it has run; sooner, when no agent is open and no task can start;;the whole suite runs alone on a quiet machine once the last build task has merged and no agent is open" "$SW_Y;$SW_N;$SW_E"

section "§ORDER-VERB, §WHOLE-RUN, §FIX-ROW, §APPROVED-HEAD — build, regression, review, release, approval, merge, through the verbs"
# tests/run.sh here prints the runner's verdict lines; a suite is green unless tests/red names it.
# fails-when: a fixed red covers the head with no whole run at or past it; a hand landing's green verdict covers it;
# current 8 passes at a head not approved.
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
  awk -v b="$OD_B" '/^rigor: single$/ { $0 = "rigor: double" }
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
  OD_RC=0   # the gate is the fixture's own store, so its readers are the fixture's
  OD_OUT="$(cd "$OD" && env CLAUDE_CODE_SESSION_ID="$OD_SID" HOME="$OD_ROOT/home" CLAUDE_CONFIG_DIR="$OD_ROOT/config" BIONIC_PROBE_CORES=8 BIONIC_PROBE_USED_PCT=30 BIONIC_PROBE_BUSY_CORES=1.0 BIONIC_PROBE_BUSY_CORES_5M=1.0 BIONIC_PROBE_LOAD_1M=1.0 BIONIC_PROBE_FREE_PCT=60 BIONIC_PROBE_FREE_MB=8192 \
    BIONIC_GATE_DIR="$OD_ROOT/gate" bash "${BIONIC_HOOKS_DIR}/session-poker.sh" "$@" 2>&1)" || OD_RC=$?
}
# ck_said <rc> <output> -> <rc>:<advance|refuse>, read from its words as the check exits 0 either way.
ck_said() {
  printf '%s:%s' "$1" "$(printf '%s\n' "$2" | awk 'index($0, "--check: would advance") { print "advance"; exit }
    index($0, "--check: would refuse") { print "refuse"; exit }')"
}
od_lrec() { run_log "$OD_PLAN" || printf '%s/none' "$OD_ROOT"; }
od_lall() { cat "$(od_lrec)" 2>/dev/null; }   # the record's lines: the run's log
od_state() { bash -c '. "$1/roots.sh" 2>/dev/null; . "$1/proof.sh" && proof_state "$2" "$3"' _ "$OD_LIB" "$OD_PLAN" "$OD" 2>/dev/null | cut -f1; }

od_plan 4 '' "$(od_rows pending pending pending; od_row T9 7 test 'a second regression. The suite runs again after the release.' test-runner .bionic/docs/record/w/T9.md pending 'approval:plan')"
printf '\n## T9 — a second regression\n\ncause: the suite runs again · removed by: the row\n' | plan_fixture_add "$OD_PLAN"
cp "$OD_PLAN" "$OD_ROOT/before"; od_poke task-add T9
expect_eq "OV-1 AC-7.1 task-add of a regression row after the review and the release is refused (exit 1)" "1" "$OD_RC"
expect_eq "OV-1b …and the refusal is the validator's one line for T9, naming T3, the review row it follows" \
  'T9: the regression row comes after the review row T3; the order is build, regression, review, release: put T9 at step 5, ahead of T3' \
  "$(printf '%s\n' "$OD_OUT" | grep '^T9:' || :)"
expect_true "OV-1c …and the plan is byte-identical" cmp -s "$OD_ROOT/before" "$OD_PLAN"

od_plan 5 '' "$(od_rows landed pending pending)"
(cd "$OD" && { bash tests/run.sh 2>&1 || :; }) | regression_fixture "$OD_PLAN" "$OD_REC/regression-run-$OD_B.log" "$OD_B" 0 0
od_poke proof-add regression "$OD_RL/regression-run-$OD_B.log"
expect_eq "WR-2 precondition: a green whole run at the base B, its log as the follower writes one, is registered (exit 0)" "0" "$OD_RC"

printf 'b.test.sh\n' > "$OD/tests/red"; od_git commit -qam 'b breaks'; OD_H="$(od_git rev-parse HEAD)"
OD_PLANT=0
(cd "$OD" && { bash tests/run.sh 2>&1 || :; }) | regression_fixture "$OD_PLAN" "$OD_REC/regression-run-$OD_H.log" "$OD_H" 0 1 || OD_PLANT=$?
expect_eq "FX-1c precondition: the red run is left at H (the writer exits 0), its one run line in the record" "0|1" \
  "$OD_PLANT|$(od_lall | /usr/bin/grep -c "^run/v1|ev=run|log=$OD_RL/regression-run-$OD_H.log|head=$OD_H|")"
OD_FL="run/v1|ev=proof|kind=regression|head=$OD_H|evidence=$OD_RL/regression-run-$OD_H.log|owed=b.test.sh|at=2026-10-12T11:00:00Z"
od_plan 5 "$OD_FL" "$(od_rows landed landed pending)"
expect_eq "FX-1b precondition: the regression at H owes the red suite" "owed" "$(od_state)"
: > "$OD/tests/red"; printf 'two\n' > "$OD/lib/b.sh"; od_git commit -qam 'T6: the fix'; OD_C="$(od_git rev-parse HEAD)"
OD_S2="$(od_state)"
expect_true "FX-2 the fix commit C with no run of its own is not covered (FX-1b and FX-3 read the same extractor)" test -n "$OD_S2" -a "$OD_S2" != covered
printf 'run/v1|ev=verdict|row=T6|commit=%s|suite=b.test.sh|result=green|log=/fixture/probe-b.log|admitted=1792000000|width=-|promised=-|actual=5|probe=b.test.sh|at=2026-10-12T11:30:00Z\n' "$OD_C" >> "$(od_lrec)"
seal_fixture "$OD_PLAN" "$(od_lrec)"
expect_eq "FX-2b AC-6.2 a break search's green probe of the red suite at C past the red whole run leaves it owed: one file's run closes no whole run's red" \
  "owed" "$(od_state)"
{ printf 'run/v1|ev=ready|row=T6|suites=tests/a.test.sh,tests/b.test.sh|at=2026-10-12T12:00:00Z\n'
  printf 'run/v1|ev=published|row=T6|commit=%s|at=2026-10-12T12:10:00Z\n' "$OD_C"
  for od_s in a.test.sh b.test.sh; do
    printf 'run/v1|ev=verdict|row=T6|commit=%s|suite=%s|result=green|log=/fixture/T6.log|at=2026-10-12T12:05:00Z\n' "$OD_C" "$od_s"
  done; } >> "$(od_lrec)"
seal_fixture "$OD_PLAN" "$(od_lrec)"
expect_eq "FX-3 AC-6.2 the fix row green on its own suite and the red one leaves the red owed: a whole run's red is closed only by a later whole run" \
  "owed" "$(od_state)"
printf 'head=%s dirty=0\nGating: 2 passed, 0 failed\nrc=0\n' "$OD_C" > "$OD_REC/whole-$OD_C.log"
# From here the run holds both whole runs: the red at H, and the green at C that closes it.
OD_FL="$OD_FL"$'\n'"run/v1|ev=proof|kind=regression|head=$OD_C|evidence=$OD_RL/whole-$OD_C.log|at=2026-10-12T12:20:00Z"
od_plan 5 "$OD_FL" "$(od_rows landed landed pending)"
expect_eq "FX-3b …and a green whole run at C covers it" "covered" "$(od_state)"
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
expect_eq "AH-1 approved head A, the working head A, code landed past the green whole run at C: refused as regression unproved, naming the follower" "0:refuse|yes" \
  "$(ck_said "$OD_RC" "$OD_OUT")|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q 'regression.*unproved.*needs: the follower — .*the follower not started' && echo yes || echo no)"
od_pa() { printf 'run/v1|ev=proof|kind=regression|head=%s|evidence=%s/regression-run-%s.log|at=2026-10-12T11:30:00Z' "$OD_A" "$OD_RL" "$OD_H"; }  # the whole run proving head A
# fails-when: current 7 over a covered head wants a word, over an uncovered one names a reply or card; 8 stops naming
# the reply; or a docs commit past the run is refused at 7.
OD_N7='needs: the follower — newest H · proven H · the follower not started; the next tick starts it once no agent is open and the machine is quiet; ask again once it has run'
od_x7() { OD_FL="$2" OD_S=$(($1 - 1)) od_s8 "$(od_appr "$OD_A")"; od_poke current "$1" --check; }  # <step> <floor line> -> the plan one step before it, asked for <step>
od_rg() { printf '%s\n' "$OD_OUT" | /usr/bin/grep 'regression.*unproved' | awk -F'\t' '{ print $NF }' | sed -E 's/[0-9a-f]{8}/H/g'; }
od_x7 7 "$OD_FL"
expect_eq "X7-1 AC-4.2 current 7 over head A, code landed past the green whole run at C: refused, the exit is the follower, as when the run is at B" \
  "0:refuse|$OD_N7" "$(ck_said "$OD_RC" "$OD_OUT")|$(od_rg)"
od_x7 7 "run/v1|ev=proof|kind=regression|head=$OD_B|evidence=$OD_RL/regression-run-$OD_B.log|at=2026-10-12T11:30:00Z"
expect_eq "X7-1b control: the whole run at B, so H past it has no landing and A is not covered: refused, the exit is the follower and names no reply and no release card" \
  "0:refuse|$OD_N7|0" "$(ck_said "$OD_RC" "$OD_OUT")|$(od_rg)|$(od_rg | /usr/bin/grep -ciE 'reply|release card' || :)"
od_x7 8 "$OD_FL"
expect_eq "X7-2 AC-2.2 current 8 at the same head: refused, the exit is the follower's, as at 7" \
  "0:refuse|$OD_N7" "$(ck_said "$OD_RC" "$OD_OUT")|$(od_rg)"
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
  "$(ck_said "$OD_RC" "$OD_OUT")|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q 'regression.*unproved' && echo yes || echo no)|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q "by release <version>" && echo yes || echo no)"
OD_FL="$(od_pa)" od_s8 ''
od_poke current 8 --check
expect_eq "AH-4 no approved: release line, every other fact holding: refused (exit 0: would refuse), naming the verb that approves it, release <version>" "0:refuse|yes" \
  "$(ck_said "$OD_RC" "$OD_OUT")|$(printf '%s\n' "$OD_OUT" | /usr/bin/grep -q "by release <version>" && echo yes || echo no)"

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
printf 'head=%s dirty=0\nGating: 1 passed, 5 failed\nFailed:\n' "$OD_B" > "$SB_LOG.4"; printf '    - %s\n' tests/a ./tests/b t/x ./x /d/tests/c >> "$SB_LOG.4"
expect_eq "SB-4 a red is kept by its path, bare for tests/ or from outside" "a,b,t/x,./x,c" "$(SB_LOG="$SB_LOG.4"; sb_read C proof_floor_owed)"
expect_eq "SB-3 the log's header and close read in a UTF-8 locale as they do in the C locale" "$(sb_read C _proof_floor_ends | paste -sd'|' -)" "$(sb_read en_US.UTF-8 _proof_floor_ends | paste -sd'|' -)"

# fails-when: a measure row is judged as live, so a recorded miss owes a waiver at 8 (MZ-1); every row with a record is
# settled, so a live row (MZ-2) or a measure record with no measured line (MZ-3) is admitted; or the release facts print
# the result word alone, without the target and the measured number (MZ-4).
section "§MEASURE — a measured target is settled by its record, met or missed; every other type still owes its proof or a waiver"

mz_home() {  # <type> <record lines...> -> M32_H at 8 under double rigor, the evidence review failed, its proof naming the record
  local t="$1"; shift
  m32_home 8 double "$t" fail 'run/v1|ev=proof|ac=AC-1.1|evidence=record/measure-record.md|at=2026-10-04T01:00:12Z'
  printf '%s\n' "$@" > "$M32_H/.bionic/docs/record/measure-record.md"
}
mz_facts() {  # -> the release facts of the measure rows, over M32_H's plan
  bash -c '. "$1/run.sh" && . "$1/units.sh" && . "$1/proof.sh" && . "$1/walls.sh" && DOCS_ROOT="$3" && matrix_load "$2" && matrix_measure_facts' \
    _ "${BIONIC_HOOKS_DIR}/../payload/scripts/lib" "$P32" "$M32_H/.bionic/docs" 2>/dev/null
}
mz_home measure 'target: whole run under 10 minutes' 'measured: 14 minutes' 'result: missed'
expect_allow "MZ-1 a measure row whose record holds its target and its measured number, a miss, is settled at 8 with no waiver" "$M32_H" 'git commit -m "x"'
expect_eq "MZ-4 AC-5.1 the release facts print the row, its target, its measured number and the word missed" \
  "$(printf 'measure\tAC-1.1\twhole run under 10 minutes\t14 minutes\tmissed')" "$(mz_facts)"
mz_home live 'target: whole run under 10 minutes' 'measured: 14 minutes' 'result: missed'
expect_block "MZ-2 AC-5.2 a live row with the same record and no confirmation still owes its ruling at 8" "$M32_H" 'git commit -m "x"' "not CONFIRMED"
expect_eq "MZ-2b …and the release facts name no row of it" "" "$(mz_facts)"
mz_home measure 'target: whole run under 10 minutes' 'result: missed'
expect_block "MZ-3 a measure row whose record holds no measured line still owes its ruling at 8" "$M32_H" 'git commit -m "x"' "not CONFIRMED"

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
od_plan 8 "$CR_F" "$(od_rows landed landed landed; od_row T6 8 correction 'a correction. One line. · complexity: standard' implementor 'lib/b.sh, record/w/T6.md' pending T5)"
printf '\n## T6 — a correction\n\ncause: the person asked for one line more after the merge · belongs: lib/b.sh · removed by: the row\n' | plan_fixture_add "$OD_PLAN"
plan_fixture_reuse "$OD_PLAN" T6; seal_fixture "$OD_PLAN" "$OD_LOG"; watch_rested "$OD" "$OD_SID"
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
CR_T="$OD/.worktrees/99-01-T6"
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
  "owed at 15: Step 8's trees: .worktrees/99-01-T6 still stands" "$CR_SAID"

finish
